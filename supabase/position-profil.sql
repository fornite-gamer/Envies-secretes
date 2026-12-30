-- DomVibe / Envies secrètes — Préférences du profil
-- Top / Versatile / Bottom, Dom / Soumis / Switch,
-- Safe / Bareback / Les deux
-- À exécuter une fois dans une NOUVELLE requête du SQL Editor du projet
-- Supabase Envies-secretes, après les phases 1 à 11 et distance-exacte.sql.
-- Script autonome et idempotent : il peut être relancé sans recréer les données.
--
-- Règles de consentement et de vie privée :
--   * choix Top/Versatile/Bottom, Dom/Soumis/Switch et
--     Safe/Bareback/Les deux; chaque catégorie peut rester en mode
--     Discrétion (aucun badge, exclue des filtres précis) et le profil
--     peut quand même être complété. Si l'affichage est activé, un choix
--     est obligatoire dans cette catégorie;
--   * aucun statut médical, diagnostic, traitement ou résultat de test
--     n'est demandé ni enregistré;
--   * chaque badge est masqué par défaut; il s'affiche seulement si le
--     membre coche explicitement son interrupteur d'affichage;
--   * un filtre restreint exclut les profils masqués ou sans choix, pour
--     ne jamais révéler une préférence cachée;
--   * le membre peut aussi choisir ce qu'il recherche pour chaque champ;
--   * les RPC membres/Admin ne retournent jamais le courriel;
--   * Admin voit seulement chaque préférence si le membre a choisi de l'afficher.
--
-- Ce script remplace Découverte, Qui m'a aimé, Matchs, albums privés et
-- Admin par des versions qui conservent la distance exacte consentie et
-- ajoutent seulement les badges de préférences consentis.

create table if not exists public.member_position_preferences (
  member_id uuid primary key
    references public.member_profiles(id) on delete cascade,
  sexual_position text
    check (sexual_position is null
      or sexual_position in ('top', 'versatile', 'bottom')),
  position_visible boolean not null default false,
  sought_positions text[] not null
    default array['top','versatile','bottom']::text[]
    check (
      sought_positions <@ array['top','versatile','bottom']::text[]
      and cardinality(sought_positions) between 1 and 3
    ),
  domination_role text
    check (domination_role is null
      or domination_role in ('dom', 'soumis', 'switch')),
  domination_visible boolean not null default false,
  sought_domination_roles text[] not null
    default array['dom','soumis','switch']::text[]
    check (
      sought_domination_roles <@ array['dom','soumis','switch']::text[]
      and cardinality(sought_domination_roles) between 1 and 3
    ),
  sexual_practice text
    check (sexual_practice is null
      or sexual_practice in ('safe', 'bareback', 'both')),
  practice_visible boolean not null default false,
  sought_practices text[] not null
    default array['safe','bareback','both']::text[]
    check (
      sought_practices <@ array['safe','bareback','both']::text[]
      and cardinality(sought_practices) between 1 and 3
    ),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (not position_visible or sexual_position is not null),
  check (not domination_visible or domination_role is not null),
  check (not practice_visible or sexual_practice is not null)
);

-- Si une première version de cette phase a déjà créé la table, ajoute les
-- nouveaux champs sans perdre les choix existants.
alter table public.member_position_preferences
  add column if not exists domination_role text
    check (domination_role is null
      or domination_role in ('dom', 'soumis', 'switch')),
  add column if not exists domination_visible boolean not null default false,
  add column if not exists sought_domination_roles text[] not null
    default array['dom','soumis','switch']::text[]
    check (
      sought_domination_roles <@ array['dom','soumis','switch']::text[]
      and cardinality(sought_domination_roles) between 1 and 3
    ),
  add column if not exists sexual_practice text
    check (sexual_practice is null
      or sexual_practice in ('safe', 'bareback', 'both')),
  add column if not exists practice_visible boolean not null default false,
  add column if not exists sought_practices text[] not null
    default array['safe','bareback','both']::text[]
    check (
      sought_practices <@ array['safe','bareback','both']::text[]
      and cardinality(sought_practices) between 1 and 3
    );

alter table public.member_position_preferences enable row level security;

create or replace function public.normalize_member_position_preferences()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  select coalesce(array_agg(distinct tag), '{}'::text[])
    into new.sought_positions
  from unnest(coalesce(new.sought_positions, '{}'::text[])) as tag
  where tag in ('top', 'versatile', 'bottom');
  if coalesce(cardinality(new.sought_positions), 0) = 0 then
    new.sought_positions := array['top','versatile','bottom']::text[];
  end if;
  select coalesce(array_agg(distinct tag), '{}'::text[])
    into new.sought_domination_roles
  from unnest(coalesce(new.sought_domination_roles, '{}'::text[])) as tag
  where tag in ('dom', 'soumis', 'switch');
  if coalesce(cardinality(new.sought_domination_roles), 0) = 0 then
    new.sought_domination_roles := array['dom','soumis','switch']::text[];
  end if;
  select coalesce(array_agg(distinct tag), '{}'::text[])
    into new.sought_practices
  from unnest(coalesce(new.sought_practices, '{}'::text[])) as tag
  where tag in ('safe', 'bareback', 'both');
  if coalesce(cardinality(new.sought_practices), 0) = 0 then
    new.sought_practices := array['safe','bareback','both']::text[];
  end if;
  if new.sexual_position is null then
    new.position_visible := false;
  end if;
  if new.domination_role is null then
    new.domination_visible := false;
  end if;
  if new.sexual_practice is null then
    new.practice_visible := false;
  end if;
  new.updated_at := now();
  return new;
end;
$$;

revoke all on function public.normalize_member_position_preferences()
  from public, anon, authenticated;

drop trigger if exists normalize_member_position_preferences_trigger
  on public.member_position_preferences;
create trigger normalize_member_position_preferences_trigger
before insert or update on public.member_position_preferences
for each row execute function public.normalize_member_position_preferences();

drop policy if exists "Je vois ma position de profil"
  on public.member_position_preferences;
drop policy if exists "Je vois mes preferences DomVibe"
  on public.member_position_preferences;
create policy "Je vois mes preferences DomVibe"
on public.member_position_preferences
for select to authenticated
using (member_id = auth.uid());

drop policy if exists "Je cree ma position de profil"
  on public.member_position_preferences;
drop policy if exists "Je cree mes preferences DomVibe"
  on public.member_position_preferences;
create policy "Je cree mes preferences DomVibe"
on public.member_position_preferences
for insert to authenticated
with check (member_id = auth.uid());

drop policy if exists "Je modifie ma position de profil"
  on public.member_position_preferences;
drop policy if exists "Je modifie mes preferences DomVibe"
  on public.member_position_preferences;
create policy "Je modifie mes preferences DomVibe"
on public.member_position_preferences
for update to authenticated
using (member_id = auth.uid())
with check (member_id = auth.uid());

drop policy if exists "Je supprime ma position de profil"
  on public.member_position_preferences;
drop policy if exists "Je supprime mes preferences DomVibe"
  on public.member_position_preferences;
create policy "Je supprime mes preferences DomVibe"
on public.member_position_preferences
for delete to authenticated
using (member_id = auth.uid());

revoke all on public.member_position_preferences from public, anon;
grant select, insert, update, delete
  on public.member_position_preferences to authenticated;

create or replace function public.position_profile_ready()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select auth.uid() is not null;
$$;

create or replace function public.my_position_preferences()
returns table (
  sexual_position text,
  position_visible boolean,
  sought_positions text[],
  domination_role text,
  domination_visible boolean,
  sought_domination_roles text[],
  sexual_practice text,
  practice_visible boolean,
  sought_practices text[]
)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
begin
  if v_user_id is null then
    raise exception 'Connexion requise' using errcode = '42501';
  end if;
  return query
  select
    position_pref.sexual_position,
    coalesce(position_pref.position_visible, false),
    coalesce(position_pref.sought_positions,
      array['top','versatile','bottom']::text[]),
    position_pref.domination_role,
    coalesce(position_pref.domination_visible, false),
    coalesce(position_pref.sought_domination_roles,
      array['dom','soumis','switch']::text[]),
    position_pref.sexual_practice,
    coalesce(position_pref.practice_visible, false),
    coalesce(position_pref.sought_practices,
      array['safe','bareback','both']::text[])
  from public.member_profiles as profile
  left join public.member_position_preferences as position_pref
    on position_pref.member_id = profile.id
  where profile.id = v_user_id;
end;
$$;

drop function if exists public.set_my_position_preferences(text, boolean, text[]);
create function public.set_my_position_preferences(
  p_sexual_position text default null,
  p_position_visible boolean default false,
  p_sought_positions text[] default array['top','versatile','bottom']::text[],
  p_domination_role text default null,
  p_domination_visible boolean default false,
  p_sought_domination_roles text[]
    default array['dom','soumis','switch']::text[],
  p_sexual_practice text default null,
  p_practice_visible boolean default false,
  p_sought_practices text[] default array['safe','bareback','both']::text[]
)
returns table (
  sexual_position text,
  position_visible boolean,
  sought_positions text[],
  domination_role text,
  domination_visible boolean,
  sought_domination_roles text[],
  sexual_practice text,
  practice_visible boolean,
  sought_practices text[]
)
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_position text := nullif(trim(coalesce(p_sexual_position, '')), '');
  v_sought text[] := coalesce(p_sought_positions, '{}'::text[]);
  v_domination text := nullif(trim(coalesce(p_domination_role, '')), '');
  v_sought_domination text[] :=
    coalesce(p_sought_domination_roles, '{}'::text[]);
  v_practice text := nullif(trim(coalesce(p_sexual_practice, '')), '');
  v_sought_practices text[] := coalesce(p_sought_practices, '{}'::text[]);
begin
  if v_user_id is null then
    raise exception 'Connexion requise' using errcode = '42501';
  end if;
  if v_position is not null
     and v_position not in ('top', 'versatile', 'bottom') then
    raise exception 'Position invalide' using errcode = '22023';
  end if;
  if coalesce(p_position_visible, false) and v_position is null then
    raise exception 'Choisis Top, Versatile ou Bottom, ou laisse cette catégorie en mode Discrétion'
      using errcode = '22023';
  end if;
  if not (v_sought <@ array['top','versatile','bottom']::text[])
     or coalesce(cardinality(v_sought), 0) = 0 then
    raise exception 'Choisis au moins une position recherchée'
      using errcode = '22023';
  end if;
  if v_domination is not null
     and v_domination not in ('dom', 'soumis', 'switch') then
    raise exception 'Rôle Dom / Soumis / Switch invalide'
      using errcode = '22023';
  end if;
  if coalesce(p_domination_visible, false) and v_domination is null then
    raise exception 'Choisis Dom, Soumis ou Switch, ou laisse cette catégorie en mode Discrétion'
      using errcode = '22023';
  end if;
  if not (v_sought_domination <@ array['dom','soumis','switch']::text[])
     or coalesce(cardinality(v_sought_domination), 0) = 0 then
    raise exception 'Choisis au moins un rôle recherché'
      using errcode = '22023';
  end if;
  if v_practice is not null
     and v_practice not in ('safe', 'bareback', 'both') then
    raise exception 'Pratique sexuelle invalide' using errcode = '22023';
  end if;
  if coalesce(p_practice_visible, false) and v_practice is null then
    raise exception 'Choisis Safe, Bareback ou Les deux, ou laisse cette catégorie en mode Discrétion'
      using errcode = '22023';
  end if;
  if not (v_sought_practices <@ array['safe','bareback','both']::text[])
     or coalesce(cardinality(v_sought_practices), 0) = 0 then
    raise exception 'Choisis au moins une pratique recherchée'
      using errcode = '22023';
  end if;
  if not exists (
    select 1 from public.member_profiles as profile
    where profile.id = v_user_id
  ) then
    raise exception 'Complète d''abord ton profil' using errcode = '22023';
  end if;

  insert into public.member_position_preferences as position_pref (
    member_id, sexual_position, position_visible, sought_positions,
    domination_role, domination_visible, sought_domination_roles,
    sexual_practice, practice_visible, sought_practices
  ) values (
    v_user_id,
    v_position,
    v_position is not null and coalesce(p_position_visible, false),
    v_sought,
    v_domination,
    v_domination is not null and coalesce(p_domination_visible, false),
    v_sought_domination,
    v_practice,
    v_practice is not null and coalesce(p_practice_visible, false),
    v_sought_practices
  )
  on conflict (member_id) do update
  set sexual_position = excluded.sexual_position,
      position_visible = excluded.position_visible,
      sought_positions = excluded.sought_positions,
      domination_role = excluded.domination_role,
      domination_visible = excluded.domination_visible,
      sought_domination_roles = excluded.sought_domination_roles,
      sexual_practice = excluded.sexual_practice,
      practice_visible = excluded.practice_visible,
      sought_practices = excluded.sought_practices;

  return query select * from public.my_position_preferences();
end;
$$;

drop function if exists public.discovery_profiles(
  boolean, integer, text, text, text[], integer, integer, integer
);
drop function if exists public.discovery_profiles(
  boolean, integer, text, text, text[], integer, integer, integer, text[]
);
drop function if exists public.discovery_profiles(
  boolean, integer, text, text, text[], integer, integer, integer,
  text[], text[], text[]
);
create function public.discovery_profiles(
  p_same_desires boolean default false,
  p_limit integer default 20,
  p_city text default '',
  p_desire text default '',
  p_identity_tags text[] default array['gay','bi','trans','queer','hetero']::text[],
  p_age_min integer default 18,
  p_age_max integer default 99,
  p_max_distance_km integer default null,
  p_position_tags text[] default array['top','versatile','bottom']::text[],
  p_domination_tags text[] default array['dom','soumis','switch']::text[],
  p_practice_tags text[] default array['safe','bareback','both']::text[]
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
  sexual_position text,
  position_visible boolean,
  domination_role text,
  domination_visible boolean,
  sexual_practice text,
  practice_visible boolean,
  approx_distance_km integer,
  exact_distance_m integer,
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
  v_position_tags text[] := coalesce(p_position_tags, '{}'::text[]);
  v_domination_tags text[] := coalesce(p_domination_tags, '{}'::text[]);
  v_practice_tags text[] := coalesce(p_practice_tags, '{}'::text[]);
  v_my_position text;
  v_my_domination text;
  v_my_practice text;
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
  if not (v_position_tags <@ array['top','versatile','bottom']::text[]) then
    raise exception 'Position recherchée invalide' using errcode = '22023';
  end if;
  if not (v_domination_tags <@ array['dom','soumis','switch']::text[]) then
    raise exception 'Rôle recherché invalide' using errcode = '22023';
  end if;
  if not (v_practice_tags <@ array['safe','bareback','both']::text[]) then
    raise exception 'Pratique recherchée invalide' using errcode = '22023';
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

  select position_pref.sexual_position,
         position_pref.domination_role,
         position_pref.sexual_practice
    into v_my_position, v_my_domination, v_my_practice
  from public.member_position_preferences as position_pref
  where position_pref.member_id = v_user_id;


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
    case when coalesce(candidate_position.position_visible, false)
      then candidate_position.sexual_position else null end,
    coalesce(candidate_position.position_visible, false)
      and candidate_position.sexual_position is not null,
    case when coalesce(candidate_position.domination_visible, false)
      then candidate_position.domination_role else null end,
    coalesce(candidate_position.domination_visible, false)
      and candidate_position.domination_role is not null,
    case when coalesce(candidate_position.practice_visible, false)
      then candidate_position.sexual_practice else null end,
    coalesce(candidate_position.practice_visible, false)
      and candidate_position.sexual_practice is not null,
    case
      when distance.km is null then null
      when distance.km <= 5 then 5
      else (round(distance.km / 5.0) * 5)::integer
    end,
    exact_distance.meters,
    case when candidate_prefs.member_id is null then 50
         else candidate_prefs.travel_radius_km end,
    coalesce(candidate_prefs.sought_age_min, 18),
    coalesce(candidate_prefs.sought_age_max, 99)
  from public.member_profiles as candidate
  left join public.member_search_profiles as candidate_prefs
    on candidate_prefs.member_id = candidate.id
  left join public.member_position_preferences as candidate_position
    on candidate_position.member_id = candidate.id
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
  left join lateral (
    select public.exact_distance_m_between(v_user_id, candidate.id) as meters
  ) as exact_distance on true
  left join lateral (
    select coalesce(exact_distance.meters / 1000.0, distance.km) as km
  ) as effective_distance on true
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
    -- Filtre de position restreint : aucun profil masqué, donc aucune fuite.
    and (
      coalesce(cardinality(v_position_tags), 0) = 0
      or cardinality(v_position_tags) >= 3
      or (
        coalesce(candidate_position.position_visible, false)
        and candidate_position.sexual_position = any(v_position_tags)
      )
    )
    -- Préférence du candidat : s'il cherche un sous-ensemble de positions,
    -- la position déclarée du membre qui cherche doit en faire partie.
    and (
      cardinality(coalesce(candidate_position.sought_positions,
        array['top','versatile','bottom']::text[])) >= 3
      or v_my_position = any(coalesce(candidate_position.sought_positions,
        array['top','versatile','bottom']::text[]))
    )
    -- Filtre Dom/Soumis/Switch restreint : aucun profil masqué.
    and (
      coalesce(cardinality(v_domination_tags), 0) = 0
      or cardinality(v_domination_tags) >= 3
      or (
        coalesce(candidate_position.domination_visible, false)
        and candidate_position.domination_role = any(v_domination_tags)
      )
    )
    and (
      cardinality(coalesce(candidate_position.sought_domination_roles,
        array['dom','soumis','switch']::text[])) >= 3
      or v_my_domination = any(coalesce(
        candidate_position.sought_domination_roles,
        array['dom','soumis','switch']::text[]))
    )
    -- Pratique : « Les deux » est compatible avec Safe et Bareback.
    -- Un filtre restreint exclut toujours les profils masqués.
    and (
      coalesce(cardinality(v_practice_tags), 0) = 0
      or cardinality(v_practice_tags) >= 3
      or (
        coalesce(candidate_position.practice_visible, false)
        and (
          candidate_position.sexual_practice = any(v_practice_tags)
          or (
            candidate_position.sexual_practice = 'both'
            and v_practice_tags && array['safe','bareback']::text[]
          )
        )
      )
    )
    and (
      cardinality(coalesce(candidate_position.sought_practices,
        array['safe','bareback','both']::text[])) >= 3
      or v_my_practice = any(coalesce(candidate_position.sought_practices,
        array['safe','bareback','both']::text[]))
      or (
        v_my_practice = 'both'
        and coalesce(candidate_position.sought_practices,
          array['safe','bareback','both']::text[])
          && array['safe','bareback']::text[]
      )
    )
    and (
      p_max_distance_km is null
      or (effective_distance.km is not null and effective_distance.km <= p_max_distance_km)
    )
    -- Rayon de déplacement du candidat (null = illimité). Si la distance
    -- est inconnue et que son rayon est fini, on ne le montre pas.
    and (
      candidate_prefs.member_id is not null
        and candidate_prefs.travel_radius_km is null
      or (
        effective_distance.km is not null
        and effective_distance.km <= coalesce(candidate_prefs.travel_radius_km, 50)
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
    effective_distance.km asc nulls last,
    candidate.created_at asc,
    candidate.id asc
  limit least(greatest(coalesce(p_limit, 20), 1), 50);
end;
$$;

drop function if exists public.who_liked_me();
create function public.who_liked_me()
returns table (
  is_premium boolean,
  likes_count bigint,
  profile_id uuid,
  pseudo text,
  age integer,
  city text,
  bio text,
  intention text,
  discretion text,
  public_photo_path text,
  liked_at timestamptz,
  liker_is_premium boolean,
  approx_distance_km integer,
  exact_distance_m integer,
  sexual_position text,
  position_visible boolean,
  domination_role text,
  domination_visible boolean,
  sexual_practice text,
  practice_visible boolean
)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_is_premium boolean;
  v_count bigint;
begin
  if v_user_id is null then
    raise exception 'Connexion requise' using errcode = '42501';
  end if;
  if not exists (
    select 1 from public.member_profiles
    where id = v_user_id and status = 'approved'
  ) then
    return;
  end if;

  v_is_premium := public.is_premium_member(v_user_id);

  select count(*)
    into v_count
  from public.member_swipes as swipe
  join public.member_profiles as liker on liker.id = swipe.swiper_id
  where swipe.target_id = v_user_id
    and swipe.action = 'like'
    and liker.status = 'approved'
    and not exists (
      select 1 from public.member_swipes as mine
      where mine.swiper_id = v_user_id and mine.target_id = liker.id
    )
    and not exists (
      select 1 from public.member_matches as match_row
      where match_row.user_low_id = least(v_user_id, liker.id)
        and match_row.user_high_id = greatest(v_user_id, liker.id)
    )
    and not exists (
      select 1 from public.member_blocks as block_row
      where (block_row.blocker_id = v_user_id and block_row.blocked_id = liker.id)
         or (block_row.blocker_id = liker.id and block_row.blocked_id = v_user_id)
    );

  if not v_is_premium then
    return query select
      false, coalesce(v_count, 0), null::uuid, null::text, null::integer,
      null::text, null::text, null::text, null::text, null::text,
      null::timestamptz, false, null::integer, null::integer, null::text, false, null::text, false, null::text, false;
    return;
  end if;

  if coalesce(v_count, 0) = 0 then
    return query select
      true, 0::bigint, null::uuid, null::text, null::integer,
      null::text, null::text, null::text, null::text, null::text,
      null::timestamptz, false, null::integer, null::integer, null::text, false, null::text, false, null::text, false;
    return;
  end if;

  return query
  select
    true,
    v_count,
    liker.id,
    liker.pseudo,
    liker.age,
    liker.city,
    liker.bio,
    liker.intention,
    liker.discretion,
    (
      select media.storage_path
      from public.member_media as media
      where media.owner_id = liker.id
        and media.media_type = 'photo'
        and media.visibility = 'public'
        and media.status = 'approved'
      order by media.created_at asc
      limit 1
    ),
    swipe.updated_at,
    public.is_premium_member(liker.id),
    case
      when approx_distance.km is null then null
      when approx_distance.km <= 5 then 5
      else (round(approx_distance.km / 5.0) * 5)::integer
    end,
    public.exact_distance_m_between(v_user_id, liker.id),
    case when coalesce(liker_position.position_visible, false)
      then liker_position.sexual_position else null end,
    coalesce(liker_position.position_visible, false)
      and liker_position.sexual_position is not null,
    case when coalesce(liker_position.domination_visible, false)
      then liker_position.domination_role else null end,
    coalesce(liker_position.domination_visible, false)
      and liker_position.domination_role is not null,
    case when coalesce(liker_position.practice_visible, false)
      then liker_position.sexual_practice else null end,
    coalesce(liker_position.practice_visible, false)
      and liker_position.sexual_practice is not null
  from public.member_swipes as swipe
  join public.member_profiles as liker on liker.id = swipe.swiper_id
  left join public.member_position_preferences as liker_position
    on liker_position.member_id = liker.id
  left join lateral public.profile_search_point(v_user_id) as my_point on true
  left join lateral public.profile_search_point(liker.id) as liker_point on true
  left join lateral (
    select public.approx_distance_km(my_point.lat, my_point.lng, liker_point.lat, liker_point.lng) as km
  ) as approx_distance on true
  where swipe.target_id = v_user_id
    and swipe.action = 'like'
    and liker.status = 'approved'
    and not exists (
      select 1 from public.member_swipes as mine
      where mine.swiper_id = v_user_id and mine.target_id = liker.id
    )
    and not exists (
      select 1 from public.member_matches as match_row
      where match_row.user_low_id = least(v_user_id, liker.id)
        and match_row.user_high_id = greatest(v_user_id, liker.id)
    )
    and not exists (
      select 1 from public.member_blocks as block_row
      where (block_row.blocker_id = v_user_id and block_row.blocked_id = liker.id)
         or (block_row.blocker_id = liker.id and block_row.blocked_id = v_user_id)
    )
  order by swipe.updated_at desc, liker.id asc;
end;
$$;

drop function if exists public.list_matches();
create function public.list_matches()
returns table (
  profile_id uuid,
  pseudo text,
  age integer,
  city text,
  bio text,
  intention text,
  discretion text,
  desires text[],
  limits_text text,
  common_desires text[],
  matched_at timestamptz,
  public_photo_path text,
  private_photo_paths text[],
  private_video_paths text[],
  private_unlock_on_match boolean,
  is_premium boolean,
  approx_distance_km integer,
  exact_distance_m integer,
  sexual_position text,
  position_visible boolean,
  domination_role text,
  domination_visible boolean,
  sexual_practice text,
  practice_visible boolean
)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_own_desires text[];
begin
  if v_user_id is null then
    raise exception 'Connexion requise' using errcode = '42501';
  end if;
  select me.desires into v_own_desires
  from public.member_profiles as me
  where me.id = v_user_id and me.status = 'approved';
  if not found then
    return;
  end if;

  return query
  select
    other.id, other.pseudo, other.age, other.city, other.bio,
    other.intention, other.discretion, other.desires, other.limits_text,
    coalesce(common.values, '{}'::text[]),
    match_row.created_at,
    (
      select photo.storage_path from public.member_media as photo
      where photo.owner_id = other.id and photo.media_type = 'photo'
        and photo.visibility = 'public' and photo.status = 'approved'
      order by photo.created_at asc limit 1
    ),
    case when other.private_unlock_on_match then coalesce((
      select array_agg(photo.storage_path order by photo.created_at asc)
      from public.member_media as photo
      where photo.owner_id = other.id and photo.media_type = 'photo'
        and photo.visibility = 'private' and photo.status = 'approved'
    ), '{}'::text[]) else '{}'::text[] end,
    case when other.private_unlock_on_match then coalesce((
      select array_agg(media.storage_path order by media.created_at asc)
      from public.member_media as media
      where media.owner_id = other.id and media.media_type = 'video'
        and media.visibility = 'private' and media.status = 'approved'
    ), '{}'::text[]) else '{}'::text[] end,
    other.private_unlock_on_match,
    public.is_premium_member(other.id),
    case
      when approx_distance.km is null then null
      when approx_distance.km <= 5 then 5
      else (round(approx_distance.km / 5.0) * 5)::integer
    end,
    public.exact_distance_m_between(v_user_id, other.id),
    case when coalesce(other_position.position_visible, false)
      then other_position.sexual_position else null end,
    coalesce(other_position.position_visible, false)
      and other_position.sexual_position is not null,
    case when coalesce(other_position.domination_visible, false)
      then other_position.domination_role else null end,
    coalesce(other_position.domination_visible, false)
      and other_position.domination_role is not null,
    case when coalesce(other_position.practice_visible, false)
      then other_position.sexual_practice else null end,
    coalesce(other_position.practice_visible, false)
      and other_position.sexual_practice is not null
  from public.member_matches as match_row
  join public.member_profiles as other
    on other.id = case when match_row.user_low_id = v_user_id
      then match_row.user_high_id else match_row.user_low_id end
  left join public.member_position_preferences as other_position
    on other_position.member_id = other.id
  left join lateral (
    select array_agg(shared.desire order by shared.desire) as values
    from (
      select distinct unnest(v_own_desires) as desire
      intersect
      select distinct unnest(other.desires) as desire
    ) as shared
  ) as common on true
  left join lateral public.profile_search_point(v_user_id) as my_point on true
  left join lateral public.profile_search_point(other.id) as other_point on true
  left join lateral (
    select public.approx_distance_km(my_point.lat, my_point.lng, other_point.lat, other_point.lng) as km
  ) as approx_distance on true
  where (match_row.user_low_id = v_user_id or match_row.user_high_id = v_user_id)
    and other.status = 'approved'
    and not exists (
      select 1 from public.member_blocks as block_row
      where (block_row.blocker_id = v_user_id and block_row.blocked_id = other.id)
         or (block_row.blocker_id = other.id and block_row.blocked_id = v_user_id)
    )
  order by match_row.created_at desc;
end;
$$;

drop function if exists public.list_private_albums();
create function public.list_private_albums()
returns table (
  profile_id uuid,
  pseudo text,
  age integer,
  city text,
  bio text,
  intention text,
  discretion text,
  public_photo_path text,
  private_photo_paths text[],
  private_video_paths text[],
  granted_at timestamptz,
  is_premium boolean,
  approx_distance_km integer,
  exact_distance_m integer,
  sexual_position text,
  position_visible boolean,
  domination_role text,
  domination_visible boolean,
  sexual_practice text,
  practice_visible boolean
)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
begin
  if v_user_id is null then
    raise exception 'Connexion requise' using errcode = '42501';
  end if;
  if not exists (
    select 1 from public.member_profiles as me
    where me.id = v_user_id and me.status = 'approved'
  ) then
    return;
  end if;

  return query
  select
    owner_profile.id, owner_profile.pseudo, owner_profile.age,
    owner_profile.city, owner_profile.bio, owner_profile.intention,
    owner_profile.discretion,
    (
      select media.storage_path from public.member_media as media
      where media.owner_id = owner_profile.id and media.media_type = 'photo'
        and media.visibility = 'public' and media.status = 'approved'
      order by media.created_at asc limit 1
    ),
    coalesce((
      select array_agg(media.storage_path order by media.created_at asc)
      from public.member_media as media
      where media.owner_id = owner_profile.id and media.media_type = 'photo'
        and media.visibility = 'private' and media.status = 'approved'
    ), '{}'::text[]),
    coalesce((
      select array_agg(media.storage_path order by media.created_at asc)
      from public.member_media as media
      where media.owner_id = owner_profile.id and media.media_type = 'video'
        and media.visibility = 'private' and media.status = 'approved'
    ), '{}'::text[]),
    access_request.responded_at,
    public.is_premium_member(owner_profile.id),
    case
      when approx_distance.km is null then null
      when approx_distance.km <= 5 then 5
      else (round(approx_distance.km / 5.0) * 5)::integer
    end,
    public.exact_distance_m_between(v_user_id, owner_profile.id),
    case when coalesce(owner_position.position_visible, false)
      then owner_position.sexual_position else null end,
    coalesce(owner_position.position_visible, false)
      and owner_position.sexual_position is not null,
    case when coalesce(owner_position.domination_visible, false)
      then owner_position.domination_role else null end,
    coalesce(owner_position.domination_visible, false)
      and owner_position.domination_role is not null,
    case when coalesce(owner_position.practice_visible, false)
      then owner_position.sexual_practice else null end,
    coalesce(owner_position.practice_visible, false)
      and owner_position.sexual_practice is not null
  from public.private_access_requests as access_request
  join public.member_profiles as owner_profile
    on owner_profile.id = access_request.owner_id
  left join public.member_position_preferences as owner_position
    on owner_position.member_id = owner_profile.id
  left join lateral public.profile_search_point(v_user_id) as my_point on true
  left join lateral public.profile_search_point(owner_profile.id) as owner_point on true
  left join lateral (
    select public.approx_distance_km(my_point.lat, my_point.lng, owner_point.lat, owner_point.lng) as km
  ) as approx_distance on true
  where access_request.requester_id = v_user_id
    and access_request.status = 'approved'
    and owner_profile.status = 'approved'
    and owner_profile.private_requests_enabled
    and not exists (
      select 1 from public.member_blocks as block_row
      where (block_row.blocker_id = v_user_id and block_row.blocked_id = owner_profile.id)
         or (block_row.blocker_id = owner_profile.id and block_row.blocked_id = v_user_id)
    )
    and not exists (
      select 1 from public.member_matches as match_row
      where match_row.user_low_id = least(v_user_id, owner_profile.id)
        and match_row.user_high_id = greatest(v_user_id, owner_profile.id)
    )
  order by access_request.responded_at desc nulls last;
end;
$$;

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
  travel_radius_km integer,
  sexual_position text,
  position_visible boolean,
  sought_positions text[],
  domination_role text,
  domination_visible boolean,
  sought_domination_roles text[],
  sexual_practice text,
  practice_visible boolean,
  sought_practices text[]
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
    case when prefs.member_id is null then 50 else prefs.travel_radius_km end,
    case when coalesce(position_pref.position_visible, false)
      then position_pref.sexual_position else null end,
    coalesce(position_pref.position_visible, false)
      and position_pref.sexual_position is not null,
    coalesce(position_pref.sought_positions,
      array['top','versatile','bottom']::text[]),
    case when coalesce(position_pref.domination_visible, false)
      then position_pref.domination_role else null end,
    coalesce(position_pref.domination_visible, false)
      and position_pref.domination_role is not null,
    coalesce(position_pref.sought_domination_roles,
      array['dom','soumis','switch']::text[]),
    case when coalesce(position_pref.practice_visible, false)
      then position_pref.sexual_practice else null end,
    coalesce(position_pref.practice_visible, false)
      and position_pref.sexual_practice is not null,
    coalesce(position_pref.sought_practices,
      array['safe','bareback','both']::text[])
  from public.member_profiles as profile
  left join public.member_subscriptions as subscription
    on subscription.member_id = profile.id
  left join public.member_search_profiles as prefs
    on prefs.member_id = profile.id
  left join public.member_position_preferences as position_pref
    on position_pref.member_id = profile.id
  where (p_status = 'all' or profile.status = p_status)
    and (v_search = '' or profile.pseudo ilike '%' || v_search || '%')
  order by
    case when profile.status = 'pending' then 0 else 1 end,
    profile.created_at asc
  limit v_limit;
end;
$$;

revoke all on function public.position_profile_ready() from public, anon;
revoke all on function public.my_position_preferences() from public, anon;
revoke all on function public.set_my_position_preferences(
  text, boolean, text[], text, boolean, text[], text, boolean, text[]
)
  from public, anon;
revoke all on function public.discovery_profiles(
  boolean, integer, text, text, text[], integer, integer, integer,
  text[], text[], text[]
) from public, anon;
revoke all on function public.who_liked_me() from public, anon;
revoke all on function public.list_matches() from public, anon;
revoke all on function public.list_private_albums() from public, anon;
revoke all on function public.admin_list_profiles(text, text, integer)
  from public, anon;

grant execute on function public.position_profile_ready() to authenticated;
grant execute on function public.my_position_preferences() to authenticated;
grant execute on function public.set_my_position_preferences(
  text, boolean, text[], text, boolean, text[], text, boolean, text[]
)
  to authenticated;
grant execute on function public.discovery_profiles(
  boolean, integer, text, text, text[], integer, integer, integer,
  text[], text[], text[]
) to authenticated;
grant execute on function public.who_liked_me() to authenticated;
grant execute on function public.list_matches() to authenticated;
grant execute on function public.list_private_albums() to authenticated;
grant execute on function public.admin_list_profiles(text, text, integer)
  to authenticated;

select 'DomVibe preferences profil pretes' as resultat;
