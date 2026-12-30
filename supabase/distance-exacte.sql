-- Envies secrètes — Distance exacte avec consentement
-- À exécuter une fois dans une NOUVELLE requête du SQL Editor du projet
-- Supabase Envies-secretes, après les phases 1 à 6 et les scripts correctifs.
-- Script autonome et idempotent : il peut être relancé sans recréer les données.
--
-- Règles de sécurité :
--   * interrupteur désactivé par défaut pour tous les membres;
--   * position précise envoyée seulement après activation explicite ET toucher
--     du bouton de partage dans Mon profil;
--   * coordonnées précises jamais retournées aux autres membres ni à l'Admin;
--   * calcul de la distance côté serveur seulement;
--   * distance exacte affichée seulement si LES DEUX membres ont activé
--     l'interrupteur et partagé une position récente (1 heure maximum);
--   * sinon, la distance approximative existante continue d'être utilisée;
--   * désactiver, retirer, expirer ou perdre le statut approuvé efface la
--     position précise utilisable; aucun historique de positions n'est gardé.
--
-- Avertissement : même sans coordonnées, une distance exacte répétée depuis
-- plusieurs endroits peut aider à trianguler une adresse. Le membre doit
-- activer cette fonction en connaissance de cause.

create table if not exists public.member_precise_locations (
  member_id uuid primary key
    references public.member_profiles(id) on delete cascade,
  enabled boolean not null default false,
  precise_lat numeric(8,5)
    constraint member_precise_locations_precise_lat_range
      check (precise_lat is null or precise_lat between -90 and 90),
  precise_lng numeric(9,5)
    constraint member_precise_locations_precise_lng_range
      check (precise_lng is null or precise_lng between -180 and 180),
  accuracy_m numeric(7,1)
    constraint member_precise_locations_accuracy_m_range
      check (accuracy_m is null or accuracy_m between 0 and 1000),
  shared_at timestamptz,
  expires_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check ((precise_lat is null) = (precise_lng is null)),
  check (
    precise_lat is null
    or (precise_lat = round(precise_lat, 5)
        and precise_lng = round(precise_lng, 5))
  ),
  check (
    (precise_lat is null
      and accuracy_m is null
      and shared_at is null
      and expires_at is null)
    or
    (enabled
      and precise_lat is not null
      and shared_at is not null
      and expires_at is not null
      and expires_at > shared_at
      and expires_at <= shared_at + interval '1 hour')
  )
);

alter table public.member_precise_locations enable row level security;
revoke all on public.member_precise_locations from public, anon, authenticated;

-- Normalisation défensive : désactivé = aucune coordonnée conservée.
create or replace function public.normalize_member_precise_location()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not coalesce(new.enabled, false) then
    new.enabled := false;
    new.precise_lat := null;
    new.precise_lng := null;
    new.accuracy_m := null;
    new.shared_at := null;
    new.expires_at := null;
  elsif new.precise_lat is not null and new.precise_lng is not null then
    new.precise_lat := round(new.precise_lat, 5);
    new.precise_lng := round(new.precise_lng, 5);
  else
    new.precise_lat := null;
    new.precise_lng := null;
    new.accuracy_m := null;
    new.shared_at := null;
    new.expires_at := null;
  end if;
  new.updated_at := now();
  return new;
end;
$$;

revoke all on function public.normalize_member_precise_location()
  from public, anon, authenticated;

drop trigger if exists normalize_member_precise_location_trigger
  on public.member_precise_locations;
create trigger normalize_member_precise_location_trigger
before insert or update on public.member_precise_locations
for each row execute function public.normalize_member_precise_location();

-- Si le profil n'est plus approuvé (suspension, refus, suppression demandée),
-- la position précise est immédiatement retirée et l'interrupteur désactivé.
create or replace function public.clear_precise_position_on_profile_change()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.status <> 'approved' then
    update public.member_precise_locations as precise
    set enabled = false,
        precise_lat = null,
        precise_lng = null,
        accuracy_m = null,
        shared_at = null,
        expires_at = null
    where precise.member_id = new.id;
  end if;
  return new;
end;
$$;

revoke all on function public.clear_precise_position_on_profile_change()
  from public, anon, authenticated;

drop trigger if exists clear_precise_position_on_profile_change_trigger
  on public.member_profiles;
create trigger clear_precise_position_on_profile_change_trigger
after update of status on public.member_profiles
for each row execute function public.clear_precise_position_on_profile_change();

-- Nettoyage opportuniste des positions expirées. L'expiration est aussi
-- vérifiée dans chaque calcul : une position expirée n'est jamais utilisée,
-- même avant ce nettoyage.
create or replace function public.cleanup_expired_precise_positions()
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.member_precise_locations as precise
  set precise_lat = null,
      precise_lng = null,
      accuracy_m = null,
      shared_at = null,
      expires_at = null
  where precise.expires_at is not null
    and precise.expires_at <= now();
end;
$$;

revoke all on function public.cleanup_expired_precise_positions()
  from public, anon, authenticated;

create or replace function public.precise_distance_ready()
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null then
    return false;
  end if;
  perform public.cleanup_expired_precise_positions();
  return true;
end;
$$;

-- État du membre connecté seulement. Aucune coordonnée n'est retournée,
-- même au propriétaire.
create or replace function public.my_precise_distance_status()
returns table (
  enabled boolean,
  has_recent_position boolean,
  expires_at timestamptz,
  accuracy_m numeric
)
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
begin
  if v_user_id is null then
    raise exception 'Connexion requise' using errcode = '42501';
  end if;
  perform public.cleanup_expired_precise_positions();
  return query
  select
    coalesce(precise.enabled, false),
    coalesce(
      precise.enabled
      and precise.precise_lat is not null
      and precise.expires_at > now(),
      false
    ),
    case when precise.expires_at > now() then precise.expires_at else null end,
    case when precise.expires_at > now() then precise.accuracy_m else null end
  from public.member_profiles as profile
  left join public.member_precise_locations as precise
    on precise.member_id = profile.id
  where profile.id = v_user_id;
end;
$$;

-- Active ou désactive le consentement. Désactiver efface immédiatement
-- la position précise. Activer seul n'envoie aucune position.
create or replace function public.set_precise_distance_consent(p_enabled boolean)
returns table (
  enabled boolean,
  has_recent_position boolean,
  expires_at timestamptz,
  accuracy_m numeric
)
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
begin
  if v_user_id is null then
    raise exception 'Connexion requise' using errcode = '42501';
  end if;
  if p_enabled is null then
    raise exception 'Choix de distance exacte invalide' using errcode = '22023';
  end if;
  if not exists (
    select 1 from public.member_profiles as profile
    where profile.id = v_user_id
  ) then
    raise exception 'Complète d''abord ton profil' using errcode = '22023';
  end if;
  perform public.cleanup_expired_precise_positions();

  insert into public.member_precise_locations as precise (member_id, enabled)
  values (v_user_id, p_enabled)
  on conflict (member_id) do update
  set enabled = excluded.enabled,
      precise_lat = case when excluded.enabled then precise.precise_lat else null end,
      precise_lng = case when excluded.enabled then precise.precise_lng else null end,
      accuracy_m = case when excluded.enabled then precise.accuracy_m else null end,
      shared_at = case when excluded.enabled then precise.shared_at else null end,
      expires_at = case when excluded.enabled then precise.expires_at else null end;

  return query select * from public.my_precise_distance_status();
end;
$$;

-- Partage ponctuel de la position précise, seulement si le consentement
-- est déjà activé et le profil approuvé. Expire après 1 heure.
create or replace function public.share_precise_position(
  p_lat numeric,
  p_lng numeric,
  p_accuracy_m numeric default null
)
returns table (
  enabled boolean,
  has_recent_position boolean,
  expires_at timestamptz,
  accuracy_m numeric
)
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_enabled boolean;
  v_shared_at timestamptz;
begin
  if v_user_id is null then
    raise exception 'Connexion requise' using errcode = '42501';
  end if;
  if p_lat is null or p_lng is null
     or p_lat not between -90 and 90
     or p_lng not between -180 and 180
     or (p_accuracy_m is not null and p_accuracy_m not between 0 and 1000) then
    raise exception 'Position précise invalide' using errcode = '22023';
  end if;
  if not exists (
    select 1 from public.member_profiles as profile
    where profile.id = v_user_id and profile.status = 'approved'
  ) then
    raise exception 'Profil approuvé requis pour partager une position précise'
      using errcode = '42501';
  end if;
  perform public.cleanup_expired_precise_positions();

  select precise.enabled, precise.shared_at
    into v_enabled, v_shared_at
  from public.member_precise_locations as precise
  where precise.member_id = v_user_id
  for update;

  if not coalesce(v_enabled, false) then
    raise exception 'Active d''abord « Montrer ma distance exacte »'
      using errcode = '42501';
  end if;
  if v_shared_at is not null and v_shared_at > now() - interval '5 seconds' then
    raise exception 'Attends quelques secondes avant de repartager ta position'
      using errcode = '22023';
  end if;

  update public.member_precise_locations as precise
  set precise_lat = round(p_lat, 5),
      precise_lng = round(p_lng, 5),
      accuracy_m = p_accuracy_m,
      shared_at = now(),
      expires_at = now() + interval '1 hour'
  where precise.member_id = v_user_id;

  return query select * from public.my_precise_distance_status();
end;
$$;

-- Retrait immédiat : désactive l'interrupteur et efface la position.
create or replace function public.clear_precise_position()
returns table (
  enabled boolean,
  has_recent_position boolean,
  expires_at timestamptz,
  accuracy_m numeric
)
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
begin
  if v_user_id is null then
    raise exception 'Connexion requise' using errcode = '42501';
  end if;
  perform public.cleanup_expired_precise_positions();
  insert into public.member_precise_locations as precise (member_id, enabled)
  values (v_user_id, false)
  on conflict (member_id) do update
  set enabled = false,
      precise_lat = null,
      precise_lng = null,
      accuracy_m = null,
      shared_at = null,
      expires_at = null;
  return query select * from public.my_precise_distance_status();
end;
$$;

-- Calcul interne seulement. Retourne des mètres, jamais des coordonnées.
-- Exige consentement + position récente des deux côtés, profils approuvés
-- et aucun blocage dans un sens ou l'autre.
create or replace function public.exact_distance_m_between(
  p_member_a uuid,
  p_member_b uuid
)
returns integer
language sql
stable
security definer
set search_path = ''
as $$
  select round(
    6371000.0 * 2 * asin(least(1.0, sqrt(
      power(sin(radians((b.precise_lat - a.precise_lat) / 2)), 2)
      + cos(radians(a.precise_lat)) * cos(radians(b.precise_lat))
        * power(sin(radians((b.precise_lng - a.precise_lng) / 2)), 2)
    )))
  )::integer
  from public.member_precise_locations as a
  join public.member_precise_locations as b
    on b.member_id = p_member_b
  join public.member_profiles as profile_a
    on profile_a.id = a.member_id and profile_a.status = 'approved'
  join public.member_profiles as profile_b
    on profile_b.id = b.member_id and profile_b.status = 'approved'
  where a.member_id = p_member_a
    and p_member_a <> p_member_b
    and a.enabled and b.enabled
    and a.precise_lat is not null and b.precise_lat is not null
    and a.expires_at > now() and b.expires_at > now()
    and not exists (
      select 1 from public.member_blocks as block_row
      where (block_row.blocker_id = p_member_a and block_row.blocked_id = p_member_b)
         or (block_row.blocker_id = p_member_b and block_row.blocked_id = p_member_a)
    );
$$;

revoke all on function public.exact_distance_m_between(uuid, uuid)
  from public, anon, authenticated;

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
    exact_distance.meters,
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
  exact_distance_m integer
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
      null::timestamptz, false, null::integer, null::integer;
    return;
  end if;

  if coalesce(v_count, 0) = 0 then
    return query select
      true, 0::bigint, null::uuid, null::text, null::integer,
      null::text, null::text, null::text, null::text, null::text,
      null::timestamptz, false, null::integer, null::integer;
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
    public.exact_distance_m_between(v_user_id, liker.id)
  from public.member_swipes as swipe
  join public.member_profiles as liker on liker.id = swipe.swiper_id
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
  exact_distance_m integer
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
    public.exact_distance_m_between(v_user_id, other.id)
  from public.member_matches as match_row
  join public.member_profiles as other
    on other.id = case when match_row.user_low_id = v_user_id
      then match_row.user_high_id else match_row.user_low_id end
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
  exact_distance_m integer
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
    public.exact_distance_m_between(v_user_id, owner_profile.id)
  from public.private_access_requests as access_request
  join public.member_profiles as owner_profile
    on owner_profile.id = access_request.owner_id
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

revoke all on function public.precise_distance_ready() from public, anon;
revoke all on function public.my_precise_distance_status() from public, anon;
revoke all on function public.set_precise_distance_consent(boolean) from public, anon;
revoke all on function public.share_precise_position(numeric, numeric, numeric)
  from public, anon;
revoke all on function public.clear_precise_position() from public, anon;
revoke all on function public.discovery_profiles(
  boolean, integer, text, text, text[], integer, integer, integer
) from public, anon;
revoke all on function public.who_liked_me() from public, anon;
revoke all on function public.list_matches() from public, anon;
revoke all on function public.list_private_albums() from public, anon;

grant execute on function public.precise_distance_ready() to authenticated;
grant execute on function public.my_precise_distance_status() to authenticated;
grant execute on function public.set_precise_distance_consent(boolean)
  to authenticated;
grant execute on function public.share_precise_position(numeric, numeric, numeric)
  to authenticated;
grant execute on function public.clear_precise_position() to authenticated;
grant execute on function public.discovery_profiles(
  boolean, integer, text, text, text[], integer, integer, integer
) to authenticated;
grant execute on function public.who_liked_me() to authenticated;
grant execute on function public.list_matches() to authenticated;
grant execute on function public.list_private_albums() to authenticated;

select 'Envies secretes distance exacte prete' as resultat;
