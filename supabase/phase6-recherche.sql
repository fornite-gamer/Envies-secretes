-- Envies secrètes — Phase 6 : recherche des membres
-- À exécuter une fois dans le SQL Editor du projet Supabase Envies-secretes,
-- après phase1.sql, phase2.sql, phase3.sql, phase4.sql, phase5.sql,
-- limites-gratuit.sql, signalement-escorte.sql et correction-approbation.sql.
-- Script idempotent : il peut être relancé sans recréer les données existantes.
--
-- Recherche par orientation/identité (Gay, Bi, Trans, Queer, Hétéro),
-- tranche d'âge recherchée et distance maximale de déplacement.
-- Les 3 méthodes de localisation approximative sont combinables :
--   1. ville approximative déjà présente dans le profil;
--   2. position du téléphone arrondie à 1 décimale avant enregistrement;
--   3. 3 premiers caractères du code postal canadien seulement.
-- Aucun service externe de géocodage n'est appelé. Les coordonnées
-- approximatives de ville/code postal viennent de petites tables locales
-- ci-dessous; si la ville ou le secteur est inconnu, la distance reste
-- inconnue plutôt qu'inventée.
--
-- Vie privée : les préférences sensibles sont dans une table séparée,
-- lisible seulement par le membre concerné. Les RPC membres/Admin ne
-- retournent jamais le courriel, le code postal ni les coordonnées.
-- L'orientation masquée n'est ni affichée ni révélée par un filtre :
-- un filtre d'orientation restreint exclut les profils qui la masquent.

create extension if not exists pgcrypto;

create table if not exists public.member_search_profiles (
  member_id uuid primary key references public.member_profiles(id) on delete cascade,
  identity_tags text[] not null default '{}'::text[]
    check (
      identity_tags <@ array['gay','bi','trans','queer','hetero']::text[]
      and cardinality(identity_tags) <= 5
    ),
  identity_visible boolean not null default false,
  sought_identity_tags text[] not null
    default array['gay','bi','trans','queer','hetero']::text[]
    check (
      sought_identity_tags <@ array['gay','bi','trans','queer','hetero']::text[]
      and cardinality(sought_identity_tags) between 1 and 5
    ),
  sought_age_min integer not null default 18 check (sought_age_min between 18 and 99),
  sought_age_max integer not null default 99 check (sought_age_max between 18 and 99),
  travel_radius_km integer default 50
    check (travel_radius_km is null or travel_radius_km between 5 and 500),
  postal_prefix text
    check (postal_prefix is null or postal_prefix ~ '^[A-Z][0-9][A-Z]$'),
  approx_lat numeric(4,1)
    check (approx_lat is null or approx_lat between 41.0 and 84.0),
  approx_lng numeric(5,1)
    check (approx_lng is null or approx_lng between -142.0 and -52.0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (sought_age_min <= sought_age_max),
  check ((approx_lat is null) = (approx_lng is null)),
  check (
    approx_lat is null
    or (approx_lat = round(approx_lat, 1) and approx_lng = round(approx_lng, 1))
  )
);

alter table public.member_search_profiles enable row level security;

create or replace function public.normalize_member_search_profile()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  -- Déduplique en gardant seulement les valeurs permises par les contraintes.
  select coalesce(array_agg(distinct tag), '{}'::text[])
    into new.identity_tags
  from unnest(coalesce(new.identity_tags, '{}'::text[])) as tag;
  select coalesce(array_agg(distinct tag), '{}'::text[])
    into new.sought_identity_tags
  from unnest(coalesce(new.sought_identity_tags, '{}'::text[])) as tag;

  if coalesce(cardinality(new.identity_tags), 0) = 0 then
    new.identity_visible := false;
  end if;
  if new.postal_prefix is not null then
    new.postal_prefix := upper(trim(new.postal_prefix));
    if new.postal_prefix = '' then
      new.postal_prefix := null;
    end if;
  end if;
  if new.approx_lat is not null and new.approx_lng is not null then
    -- Défense côté serveur : jamais de coordonnées exactes en base.
    new.approx_lat := round(new.approx_lat, 1);
    new.approx_lng := round(new.approx_lng, 1);
  end if;
  new.updated_at := now();
  return new;
end;
$$;

revoke all on function public.normalize_member_search_profile()
  from public, anon, authenticated;

drop trigger if exists normalize_member_search_profile_trigger
  on public.member_search_profiles;
create trigger normalize_member_search_profile_trigger
before insert or update on public.member_search_profiles
for each row execute function public.normalize_member_search_profile();

drop policy if exists "Je vois mes preferences de recherche"
  on public.member_search_profiles;
create policy "Je vois mes preferences de recherche"
on public.member_search_profiles
for select to authenticated
using (member_id = auth.uid());

drop policy if exists "Je cree mes preferences de recherche"
  on public.member_search_profiles;
create policy "Je cree mes preferences de recherche"
on public.member_search_profiles
for insert to authenticated
with check (member_id = auth.uid());

drop policy if exists "Je modifie mes preferences de recherche"
  on public.member_search_profiles;
create policy "Je modifie mes preferences de recherche"
on public.member_search_profiles
for update to authenticated
using (member_id = auth.uid())
with check (member_id = auth.uid());

drop policy if exists "Je supprime mes preferences de recherche"
  on public.member_search_profiles;
create policy "Je supprime mes preferences de recherche"
on public.member_search_profiles
for delete to authenticated
using (member_id = auth.uid());

revoke all on public.member_search_profiles from public, anon;
grant select, insert, update, delete
  on public.member_search_profiles to authenticated;

create or replace function public.phase6_ready()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select auth.uid() is not null;
$$;

-- Normalisation locale pour reconnaître les villes avec ou sans accents.
create or replace function public.normalize_location_text(p_value text)
returns text
language sql
immutable
set search_path = ''
as $$
  select trim(regexp_replace(
    translate(
      lower(coalesce(p_value, '')),
      'àáâäèéêëìíîïòóôöùúûüÿçñ',
      'aaaaeeeeiiiioooouuuuycn'
    ),
    '[^a-z0-9]+', ' ', 'g'
  ));
$$;

-- Petite table locale de villes approximatives (Québec et Canada).
-- Coordonnées volontairement arrondies à 1 décimale.
create or replace function public.city_approx_point(p_city text)
returns table (lat numeric, lng numeric)
language sql
immutable
set search_path = ''
as $$
  select point.lat, point.lng
  from (values
    ('montreal',45.5,-73.6),('laval',45.6,-73.7),('longueuil',45.5,-73.5),
    ('quebec',46.8,-71.2),('ville de quebec',46.8,-71.2),('gatineau',45.5,-75.7),
    ('sherbrooke',45.4,-71.9),('trois rivieres',46.3,-72.5),('saguenay',48.4,-71.1),
    ('levis',46.7,-71.2),('terrebonne',45.7,-73.6),('saint jean sur richelieu',45.3,-73.3),
    ('repentigny',45.7,-73.5),('brossard',45.5,-73.5),('drummondville',45.9,-72.5),
    ('saint jerome',45.8,-74.0),('granby',45.4,-72.7),('blainville',45.7,-73.9),
    ('saint hyacinthe',45.6,-72.9),('shawinigan',46.5,-72.8),('dollard des ormeaux',45.5,-73.8),
    ('rimouski',48.4,-68.5),('victoriaville',46.1,-71.9),('mirabel',45.7,-74.1),
    ('mascouche',45.8,-73.6),('chateauguay',45.4,-73.8),('rouyn noranda',48.2,-79.0),
    ('val d or',48.1,-77.8),('sept iles',50.2,-66.4),('baie comeau',49.2,-68.1),
    ('joliette',46.0,-73.4),('sorel tracy',46.0,-73.1),('riviere du loup',47.8,-69.5),
    ('alma',48.6,-71.6),('thetford mines',46.1,-71.3),('cowansville',45.2,-72.7),
    ('magog',45.3,-72.2),('saint sauveur',45.9,-74.2),('mont tremblant',46.1,-74.6),
    ('sainte agathe des monts',46.0,-74.3),('lachute',45.7,-74.3),('salaberry de valleyfield',45.3,-74.1),
    ('vaudreuil dorion',45.4,-74.0),('saint eustache',45.6,-73.9),('boisbriand',45.6,-73.8),
    ('sainte therese',45.6,-73.9),('rosemere',45.6,-73.8),('boucherville',45.6,-73.4),
    ('saint bruno de montarville',45.5,-73.3),('sainte julie',45.6,-73.3),('beloeil',45.6,-73.2),
    ('chambly',45.4,-73.3),('saint constant',45.4,-73.6),('la prairie',45.4,-73.5),
    ('candiac',45.4,-73.5),('saint lambert',45.5,-73.5),('westmount',45.5,-73.6),
    ('pointe claire',45.4,-73.8),('dorval',45.4,-73.7),('kirkland',45.4,-73.9),
    ('beaconsfield',45.4,-73.9),('sainte anne de bellevue',45.4,-73.9),
    ('ottawa',45.4,-75.7),('toronto',43.7,-79.4),('vancouver',49.3,-123.1),
    ('calgary',51.0,-114.1),('edmonton',53.5,-113.5),('winnipeg',49.9,-97.1),
    ('halifax',44.6,-63.6),('moncton',46.1,-64.8),('fredericton',45.9,-66.6),
    ('saint john',45.3,-66.1),('charlottetown',46.2,-63.1),('st john s',47.6,-52.7),
    ('saint john s',47.6,-52.7),('regina',50.4,-104.6),('saskatoon',52.1,-106.7),
    ('victoria',48.4,-123.4),('kelowna',49.9,-119.5),('london',43.0,-81.2),
    ('hamilton',43.3,-79.9),('kitchener',43.5,-80.5),('waterloo',43.5,-80.5),
    ('windsor',42.3,-83.0),('kingston',44.2,-76.5),('barrie',44.4,-79.7),
    ('guelph',43.5,-80.2),('mississauga',43.6,-79.6),('brampton',43.7,-79.8),
    ('markham',43.9,-79.3),('vaughan',43.8,-79.5),('richmond hill',43.9,-79.4),
    ('oakville',43.5,-79.7),('burlington',43.3,-79.8),('oshawa',43.9,-78.9),
    ('st catharines',43.2,-79.2),('niagara falls',43.1,-79.1),('peterborough',44.3,-78.3),
    ('sudbury',46.5,-81.0),('thunder bay',48.4,-89.2),('sault ste marie',46.5,-84.3),
    ('north bay',46.3,-79.5),('timmins',48.5,-81.3),('surrey',49.2,-122.8),
    ('burnaby',49.2,-122.9),('richmond',49.2,-123.1),('abbotsford',49.0,-122.3),
    ('nanaimo',49.2,-123.9),('kamloops',50.7,-120.3),('prince george',53.9,-122.7),
    ('red deer',52.3,-113.8),('lethbridge',49.7,-112.8),('medicine hat',50.0,-110.7),
    ('grande prairie',55.2,-118.8),('fort mcmurray',56.7,-111.4),('yellowknife',62.5,-114.4),
    ('whitehorse',60.7,-135.1),('iqaluit',63.7,-68.5)
  ) as point(city_key, lat, lng)
  where point.city_key = public.normalize_location_text(p_city)
  limit 1;
$$;

-- Secteurs postaux (3 premiers caractères) approximatifs, table locale.
-- On ne garde jamais le code postal complet et on ne retourne jamais ce préfixe.
create or replace function public.postal_approx_point(p_prefix text)
returns table (lat numeric, lng numeric)
language sql
immutable
set search_path = ''
as $$
  select point.lat, point.lng
  from (values
    ('H1',45.6,-73.5),('H2',45.5,-73.6),('H3',45.5,-73.6),('H4',45.5,-73.7),
    ('H5',45.5,-73.6),('H7',45.6,-73.7),('H8',45.5,-73.8),('H9',45.4,-73.9),
    ('J0',45.7,-73.5),('J1',45.4,-71.9),('J2',45.7,-72.7),('J3',45.4,-73.2),
    ('J4',45.5,-73.5),('J5',45.7,-73.8),('J6',45.8,-73.5),('J7',45.8,-74.0),
    ('J8',45.5,-75.7),('J9',45.5,-75.8),('G0',46.8,-71.2),('G1',46.8,-71.2),
    ('G2',46.9,-71.4),('G3',46.7,-71.2),('G4',48.4,-68.5),('G5',47.8,-69.5),
    ('G6',46.1,-71.7),('G7',48.4,-71.1),('G8',46.5,-72.7),('G9',46.3,-72.5),
    ('K0',45.4,-75.7),('K1',45.4,-75.7),('K2',45.4,-75.7),('K4',45.0,-76.0),
    ('K6',45.0,-75.0),('K7',44.2,-76.5),('K8',44.2,-77.4),('K9',44.3,-78.3),
    ('L0',43.9,-79.5),('L1',43.9,-78.9),('L2',43.2,-79.2),('L3',44.4,-79.7),
    ('L4',43.9,-79.4),('L5',43.6,-79.6),('L6',43.7,-79.8),('L7',43.3,-79.8),
    ('L8',43.3,-79.9),('L9',43.3,-79.9),('M1',43.8,-79.2),('M2',43.8,-79.4),
    ('M3',43.8,-79.5),('M4',43.7,-79.4),('M5',43.7,-79.4),('M6',43.7,-79.5),
    ('M7',43.7,-79.4),('M8',43.7,-79.5),('M9',43.7,-79.6),('N0',43.5,-80.5),
    ('N1',43.5,-80.2),('N2',43.5,-80.5),('N3',43.1,-80.3),('N4',43.1,-80.8),
    ('N5',43.0,-81.2),('N6',43.0,-81.2),('N7',43.0,-82.4),('N8',42.3,-83.0),
    ('N9',42.3,-83.0),('P0',46.5,-81.0),('P1',46.3,-79.5),('P2',46.5,-80.9),
    ('P3',46.5,-81.0),('P4',48.5,-81.3),('P6',46.5,-84.3),('P7',48.4,-89.2),
    ('P8',48.4,-89.2),('P9',49.0,-92.0),('V0',49.3,-123.1),('V1',49.9,-119.5),
    ('V2',49.0,-122.3),('V3',49.2,-122.8),('V4',49.2,-123.1),('V5',49.2,-123.1),
    ('V6',49.3,-123.1),('V7',49.3,-123.1),('V8',48.4,-123.4),('V9',49.2,-123.9),
    ('T0',51.0,-114.1),('T1',49.7,-112.8),('T2',51.0,-114.1),('T3',51.0,-114.1),
    ('T4',52.3,-113.8),('T5',53.5,-113.5),('T6',53.5,-113.5),('T7',53.5,-113.5),
    ('T8',55.2,-118.8),('T9',56.7,-111.4),('R0',49.9,-97.1),('R1',49.9,-97.1),
    ('R2',49.9,-97.1),('R3',49.9,-97.1),('R4',49.9,-97.1),('R5',49.9,-97.1),
    ('R6',49.9,-97.1),('R7',49.9,-97.1),('R8',53.8,-101.3),('R9',55.7,-97.9),
    ('S0',52.1,-106.7),('S4',50.4,-104.6),('S6',50.4,-104.6),('S7',52.1,-106.7),
    ('E0',46.1,-64.8),('E1',46.1,-64.8),('E2',45.3,-66.1),('E3',45.9,-66.6),
    ('E4',46.1,-64.8),('E5',47.6,-68.3),('E6',45.9,-66.6),('E7',45.9,-66.6),
    ('E8',47.6,-68.3),('E9',45.3,-66.1),('B0',44.6,-63.6),('B1',46.1,-60.2),
    ('B2',44.6,-63.6),('B3',44.6,-63.6),('B4',44.6,-63.6),('B5',45.1,-64.5),
    ('B6',45.4,-63.3),('B8',45.4,-63.3),('B9',45.6,-61.9),('C0',46.2,-63.1),
    ('C1',46.2,-63.1),('A0',47.6,-52.7),('A1',47.6,-52.7),('A2',48.9,-57.9),
    ('A5',48.9,-57.9),('A8',49.2,-58.0),('X0',62.5,-114.4),('X1',62.5,-114.4),
    ('Y0',60.7,-135.1),('Y1',60.7,-135.1)
  ) as point(sector, lat, lng)
  where point.sector = left(upper(coalesce(p_prefix, '')), 2)
  limit 1;
$$;

create or replace function public.profile_search_point(p_member_id uuid)
returns table (lat numeric, lng numeric)
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(prefs.approx_lat, postal.lat, city.lat),
         coalesce(prefs.approx_lng, postal.lng, city.lng)
  from public.member_profiles as profile
  left join public.member_search_profiles as prefs
    on prefs.member_id = profile.id
  left join lateral public.postal_approx_point(prefs.postal_prefix) as postal on true
  left join lateral public.city_approx_point(profile.city) as city on true
  where profile.id = p_member_id;
$$;

create or replace function public.approx_distance_km(
  p_lat1 numeric, p_lng1 numeric, p_lat2 numeric, p_lng2 numeric
)
returns numeric
language sql
immutable
set search_path = ''
as $$
  select case
    when p_lat1 is null or p_lng1 is null or p_lat2 is null or p_lng2 is null
      then null
    else 6371.0 * 2 * asin(sqrt(
      power(sin(radians((p_lat2 - p_lat1) / 2)), 2)
      + cos(radians(p_lat1)) * cos(radians(p_lat2))
        * power(sin(radians((p_lng2 - p_lng1) / 2)), 2)
    ))
  end;
$$;

revoke all on function public.normalize_location_text(text) from public, anon, authenticated;
revoke all on function public.city_approx_point(text) from public, anon, authenticated;
revoke all on function public.postal_approx_point(text) from public, anon, authenticated;
revoke all on function public.profile_search_point(uuid) from public, anon, authenticated;
revoke all on function public.approx_distance_km(numeric, numeric, numeric, numeric)
  from public, anon, authenticated;

-- Découverte phase 6 : recherche gratuite pour membres approuvés.
-- Les filtres Premium ville/envie de la phase 5 restent inchangés.
drop function if exists public.discovery_profiles(
  boolean, integer, text, text, text[], integer, integer, integer
);
create function public.discovery_profiles(
  p_same_desires boolean default false,
  p_limit integer default 20,
  p_city text default '',
  p_desire text default '',
  p_identity_tags text[] default array['gay','bi','trans','queer','hetero']::text[],
  p_age_min integer default 18,
  p_age_max integer default 99,
  p_max_distance_km integer default null
)
returns table (
  profile_id uuid,
  pseudo text,
  age integer,
  city text,
  bio text,
  intention text,
  discretion text,
  desires_visibility text,
  visible_desires text[],
  common_desires text[],
  compatibility_percent integer,
  public_photo_path text,
  private_access_status text,
  private_requests_enabled boolean,
  is_premium boolean,
  identity_tags text[],
  identity_visible boolean,
  approx_distance_km integer,
  travel_radius_km integer,
  sought_age_min integer,
  sought_age_max integer
)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_me public.member_profiles%rowtype;
  v_my_identity text[] := '{}'::text[];
  v_my_lat numeric;
  v_my_lng numeric;
  v_city text := trim(coalesce(p_city, ''));
  v_desire text := trim(coalesce(p_desire, ''));
  v_identity_tags text[] := coalesce(p_identity_tags, '{}'::text[]);
  v_age_min integer := coalesce(p_age_min, 18);
  v_age_max integer := coalesce(p_age_max, 99);
begin
  if v_user_id is null then
    raise exception 'Connexion requise' using errcode = '42501';
  end if;
  if v_age_min not between 18 and 99
     or v_age_max not between 18 and 99
     or v_age_min > v_age_max then
    raise exception 'Tranche d''âge invalide' using errcode = '22023';
  end if;
  if p_max_distance_km is not null
     and p_max_distance_km not between 5 and 500 then
    raise exception 'Distance invalide' using errcode = '22023';
  end if;
  if not (v_identity_tags <@ array['gay','bi','trans','queer','hetero']::text[]) then
    raise exception 'Orientation recherchée invalide' using errcode = '22023';
  end if;

  select me.* into v_me
  from public.member_profiles as me
  where me.id = v_user_id and me.status = 'approved';
  if not found then
    return;
  end if;

  select coalesce(prefs.identity_tags, '{}'::text[])
    into v_my_identity
  from public.member_profiles as me
  left join public.member_search_profiles as prefs on prefs.member_id = me.id
  where me.id = v_user_id;

  select point.lat, point.lng into v_my_lat, v_my_lng
  from public.profile_search_point(v_user_id) as point;

  if (v_city <> '' or v_desire <> '')
     and not public.is_premium_member(v_user_id) then
    raise exception 'Premium requis pour les filtres avancés par ville et par envie'
      using errcode = '42501';
  end if;

  return query
  select
    candidate.id,
    candidate.pseudo,
    candidate.age,
    candidate.city,
    candidate.bio,
    candidate.intention,
    candidate.discretion,
    candidate.desires_visibility,
    case when candidate.desires_visibility = 'profil'
      then candidate.desires else '{}'::text[] end,
    case when candidate.desires_visibility = 'profil'
      then coalesce(common.values, '{}'::text[]) else '{}'::text[] end,
    case
      when candidate.desires_visibility <> 'profil' then null
      when coalesce(cardinality(v_me.desires), 0) = 0
        or coalesce(cardinality(candidate.desires), 0) = 0 then null
      else round(
        100.0 * coalesce(cardinality(common.values), 0)
        / nullif(cardinality(v_me.desires) + cardinality(candidate.desires)
          - coalesce(cardinality(common.values), 0), 0)
      )::integer
    end,
    (
      select photo.storage_path
      from public.member_media as photo
      where photo.owner_id = candidate.id
        and photo.media_type = 'photo'
        and photo.visibility = 'public'
        and photo.status = 'approved'
      order by photo.created_at asc
      limit 1
    ),
    case
      when candidate.private_requests_enabled then coalesce((
        select access_request.status
        from public.private_access_requests as access_request
        where access_request.requester_id = v_user_id
          and access_request.owner_id = candidate.id
      ), 'none')
      else 'none'
    end,
    candidate.private_requests_enabled,
    public.is_premium_member(candidate.id),
    case when coalesce(candidate_prefs.identity_visible, false)
      then coalesce(candidate_prefs.identity_tags, '{}'::text[])
      else '{}'::text[] end,
    coalesce(candidate_prefs.identity_visible, false),
    case
      when distance.km is null then null
      when distance.km <= 5 then 5
      else (round(distance.km / 5.0) * 5)::integer
    end,
    case when candidate_prefs.member_id is null then 50
         else candidate_prefs.travel_radius_km end,
    coalesce(candidate_prefs.sought_age_min, 18),
    coalesce(candidate_prefs.sought_age_max, 99)
  from public.member_profiles as candidate
  left join public.member_search_profiles as candidate_prefs
    on candidate_prefs.member_id = candidate.id
  left join lateral (
    select array_agg(shared.desire order by shared.desire) as values
    from (
      select distinct unnest(v_me.desires) as desire
      intersect
      select distinct unnest(candidate.desires) as desire
    ) as shared
  ) as common on true
  left join lateral public.profile_search_point(candidate.id) as candidate_point on true
  left join lateral (
    select public.approx_distance_km(
      v_my_lat, v_my_lng, candidate_point.lat, candidate_point.lng
    ) as km
  ) as distance on true
  where candidate.status = 'approved'
    and candidate.id <> v_user_id
    and candidate.age between v_age_min and v_age_max
    and v_me.age between coalesce(candidate_prefs.sought_age_min, 18)
                     and coalesce(candidate_prefs.sought_age_max, 99)
    -- Filtre d'orientation restreint : aucun profil masqué, donc aucune fuite.
    and (
      coalesce(cardinality(v_identity_tags), 0) = 0
      or cardinality(v_identity_tags) >= 5
      or (
        coalesce(candidate_prefs.identity_visible, false)
        and coalesce(candidate_prefs.identity_tags, '{}'::text[]) && v_identity_tags
      )
    )
    -- Préférence du candidat : s'il cherche un sous-ensemble, il faut
    -- que l'identité déclarée du membre qui cherche en fasse partie.
    and (
      cardinality(coalesce(candidate_prefs.sought_identity_tags,
        array['gay','bi','trans','queer','hetero']::text[])) >= 5
      or coalesce(candidate_prefs.sought_identity_tags,
        array['gay','bi','trans','queer','hetero']::text[]) && v_my_identity
    )
    and (
      p_max_distance_km is null
      or (distance.km is not null and distance.km <= p_max_distance_km)
    )
    -- Rayon de déplacement du candidat (null = illimité). Si la distance
    -- est inconnue et que son rayon est fini, on ne le montre pas.
    and (
      candidate_prefs.member_id is not null
        and candidate_prefs.travel_radius_km is null
      or (
        distance.km is not null
        and distance.km <= coalesce(candidate_prefs.travel_radius_km, 50)
      )
    )
    and not exists (
      select 1 from public.member_swipes as swipe
      where swipe.swiper_id = v_user_id and swipe.target_id = candidate.id
    )
    and not exists (
      select 1 from public.member_blocks as block_row
      where (block_row.blocker_id = v_user_id and block_row.blocked_id = candidate.id)
         or (block_row.blocker_id = candidate.id and block_row.blocked_id = v_user_id)
    )
    and (
      not coalesce(p_same_desires, false)
      or (candidate.desires_visibility = 'profil'
          and coalesce(cardinality(common.values), 0) > 0)
    )
    and (v_city = '' or candidate.city ilike '%' || v_city || '%')
    and (
      v_desire = ''
      or (candidate.desires_visibility = 'profil'
          and candidate.desires @> array[v_desire])
    )
  order by
    case when candidate.desires_visibility = 'profil'
      then coalesce(cardinality(common.values), 0) else 0 end desc,
    public.is_premium_member(candidate.id) desc,
    distance.km asc nulls last,
    candidate.created_at asc,
    candidate.id asc
  limit least(greatest(coalesce(p_limit, 20), 1), 50);
end;
$$;

-- Admin : orientation seulement si le membre choisit de l'afficher,
-- âge recherché et rayon de déplacement. Jamais courriel, code postal
-- ni coordonnées, même pour l'équipe, via cette RPC.
drop function if exists public.admin_list_profiles(text, text, integer);
create function public.admin_list_profiles(
  p_status text default 'pending',
  p_search text default '',
  p_limit integer default 50
)
returns table (
  profile_id uuid,
  pseudo text,
  age integer,
  city text,
  bio text,
  intention text,
  desires text[],
  limits_text text,
  discretion text,
  desires_visibility text,
  status text,
  role text,
  private_unlock_on_match boolean,
  private_requests_enabled boolean,
  created_at timestamptz,
  updated_at timestamptz,
  is_premium boolean,
  subscription_status text,
  premium_until timestamptz,
  identity_tags text[],
  identity_visible boolean,
  sought_identity_tags text[],
  sought_age_min integer,
  sought_age_max integer,
  travel_radius_km integer
)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_limit integer := least(greatest(coalesce(p_limit, 50), 1), 100);
  v_search text := trim(coalesce(p_search, ''));
begin
  perform public.require_team_role();
  if p_status not in ('all', 'pending', 'approved', 'rejected', 'suspended') then
    raise exception 'Statut inconnu' using errcode = '22023';
  end if;

  return query
  select
    profile.id, profile.pseudo, profile.age, profile.city, profile.bio,
    profile.intention, profile.desires, profile.limits_text,
    profile.discretion, profile.desires_visibility, profile.status,
    profile.role, profile.private_unlock_on_match,
    profile.private_requests_enabled, profile.created_at, profile.updated_at,
    public.is_premium_member(profile.id),
    coalesce(subscription.status, 'free'),
    subscription.current_period_end,
    case when coalesce(prefs.identity_visible, false)
      then coalesce(prefs.identity_tags, '{}'::text[])
      else '{}'::text[] end,
    coalesce(prefs.identity_visible, false),
    coalesce(prefs.sought_identity_tags,
      array['gay','bi','trans','queer','hetero']::text[]),
    coalesce(prefs.sought_age_min, 18),
    coalesce(prefs.sought_age_max, 99),
    case when prefs.member_id is null then 50 else prefs.travel_radius_km end
  from public.member_profiles as profile
  left join public.member_subscriptions as subscription
    on subscription.member_id = profile.id
  left join public.member_search_profiles as prefs
    on prefs.member_id = profile.id
  where (p_status = 'all' or profile.status = p_status)
    and (v_search = '' or profile.pseudo ilike '%' || v_search || '%')
  order by
    case when profile.status = 'pending' then 0 else 1 end,
    profile.created_at asc
  limit v_limit;
end;
$$;

revoke all on function public.phase6_ready() from public, anon;
revoke all on function public.discovery_profiles(
  boolean, integer, text, text, text[], integer, integer, integer
) from public, anon;
revoke all on function public.admin_list_profiles(text, text, integer)
  from public, anon;

grant execute on function public.phase6_ready() to authenticated;
grant execute on function public.discovery_profiles(
  boolean, integer, text, text, text[], integer, integer, integer
) to authenticated;
grant execute on function public.admin_list_profiles(text, text, integer)
  to authenticated;

select 'Envies secretes phase 6 recherche prete' as resultat;
