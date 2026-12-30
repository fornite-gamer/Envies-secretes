-- Envies secrètes — Phase 7 : carte des membres proches (zones seulement)
-- À exécuter dans une NOUVELLE requête du SQL Editor Supabase, APRÈS
-- phase6-recherche.sql ET distance-exacte.sql. Idempotent.
-- Résultat attendu : « Envies secretes phase 7 carte proches prete »
--
-- Protection de la position : aucune coordonnée (exacte ou approximative)
-- n'est retournée au navigateur. Le serveur retourne seulement une bande
-- de distance approximative, un secteur cardinal grossier (N, NE, E…)
-- calculé depuis les points approximatifs déjà consentis (ville, secteur
-- postal de 3 caractères ou position de téléphone arrondie), et la
-- distance exacte en mètres seulement si les deux membres ont déjà
-- consenti à la distance exacte (distance-exacte.sql). Aucun service de
-- carte externe n'est appelé : l'interface dessine des zones en anneaux.
-- Visibilité réciproque et opt-in : il faut activer « Apparaître sur la
-- carte des proches » (désactivé par défaut) pour voir et être vu.
-- Aucun courriel n'est retourné. Les blocages sont respectés des deux côtés.

create table if not exists public.member_map_visibility (
  member_id uuid primary key references public.member_profiles(id) on delete cascade,
  visible_on_map boolean not null default false,
  updated_at timestamptz not null default now()
);
alter table public.member_map_visibility enable row level security;
revoke all on public.member_map_visibility from public, anon, authenticated;

create or replace function public.phase7_ready()
returns boolean language sql stable security definer set search_path = ''
as $$ select true $$;

create or replace function public.require_approved_member()
returns uuid
language plpgsql stable security definer set search_path = ''
as $$
declare v_uid uuid := auth.uid();
begin
  if v_uid is null then
    raise exception 'Connexion requise' using errcode = '42501';
  end if;
  if not exists (
    select 1 from public.member_profiles as mp
    where mp.id = v_uid and mp.status = 'approved'
  ) then
    raise exception 'Ton profil doit être approuvé pour utiliser cette fonction'
      using errcode = '42501';
  end if;
  return v_uid;
end;
$$;
revoke all on function public.require_approved_member() from public, anon, authenticated;

create or replace function public.my_map_visibility()
returns boolean
language plpgsql stable security definer set search_path = ''
as $$
declare v_uid uuid := public.require_approved_member();
begin
  return coalesce((
    select mv.visible_on_map from public.member_map_visibility as mv
    where mv.member_id = v_uid
  ), false);
end;
$$;

create or replace function public.set_map_visibility(p_visible boolean)
returns boolean
language plpgsql security definer set search_path = ''
as $$
declare v_uid uuid := public.require_approved_member();
begin
  insert into public.member_map_visibility as mv (member_id, visible_on_map, updated_at)
  values (v_uid, coalesce(p_visible, false), now())
  on conflict (member_id) do update
    set visible_on_map = excluded.visible_on_map, updated_at = now();
  return coalesce(p_visible, false);
end;
$$;

-- Secteur cardinal grossier depuis deux points approximatifs.
-- Fonction interne : jamais appelable par le navigateur.
create or replace function public.approx_sector(
  p_lat1 numeric, p_lng1 numeric, p_lat2 numeric, p_lng2 numeric
)
returns text
language sql immutable set search_path = ''
as $$
  select case
    when p_lat1 is null or p_lng1 is null or p_lat2 is null or p_lng2 is null then null
    when abs(p_lat2 - p_lat1) < 0.05 and abs(p_lng2 - p_lng1) < 0.05 then 'ici'
    else (array['N','NE','E','SE','S','SO','O','NO'])[
      1 + mod(round((degrees(atan2(
        (p_lng2 - p_lng1) * cos(radians((p_lat1 + p_lat2) / 2)),
        p_lat2 - p_lat1
      )) + 360)::numeric / 45)::integer, 8)
    ]
  end
$$;
revoke all on function public.approx_sector(numeric, numeric, numeric, numeric)
  from public, anon, authenticated;

drop function if exists public.nearby_members(integer, integer, integer, text[]);
create function public.nearby_members(
  p_radius_km integer default 50,
  p_age_min integer default 18,
  p_age_max integer default 99,
  p_identity_tags text[] default null
)
returns table (
  profile_id uuid,
  pseudo text,
  age integer,
  city text,
  identity_tags text[],
  is_premium boolean,
  approx_distance_km numeric,
  exact_distance_m integer,
  sector text,
  public_photo_path text
)
language plpgsql stable security definer set search_path = ''
as $$
declare
  v_uid uuid := public.require_approved_member();
  v_radius integer := least(greatest(coalesce(p_radius_km, 50), 1), 500);
  v_age_min integer := least(greatest(coalesce(p_age_min, 18), 18), 99);
  v_age_max integer := least(greatest(coalesce(p_age_max, 99), 18), 99);
  v_my_lat numeric;
  v_my_lng numeric;
begin
  if not coalesce((
    select mv.visible_on_map from public.member_map_visibility as mv
    where mv.member_id = v_uid
  ), false) then
    raise exception 'Active « Apparaître sur la carte des proches » pour voir les membres proches. C''est réciproque : tu apparais aussi, en zone approximative seulement.'
      using errcode = '42501';
  end if;
  select pt.lat, pt.lng into v_my_lat, v_my_lng
  from public.profile_search_point(v_uid) as pt;
  if v_my_lat is null or v_my_lng is null then
    raise exception 'Ajoute ta ville approximative, ton secteur postal de 3 caractères ou ta position de téléphone arrondie dans Mon profil pour utiliser la carte.'
      using errcode = '22023';
  end if;
  return query
  select
    mp.id,
    mp.pseudo,
    mp.age,
    mp.city,
    case when coalesce(sp.identity_visible, false)
      then coalesce(sp.identity_tags, '{}'::text[]) else '{}'::text[] end,
    public.is_premium_member(mp.id),
    public.approx_distance_km(v_my_lat, v_my_lng, pt.lat, pt.lng),
    public.exact_distance_m_between(v_uid, mp.id),
    public.approx_sector(v_my_lat, v_my_lng, pt.lat, pt.lng),
    (
      select mm.storage_path from public.member_media as mm
      where mm.owner_id = mp.id
        and mm.media_type = 'photo' and mm.visibility = 'public'
        and mm.status = 'approved'
      order by mm.created_at asc limit 1
    )
  from public.member_profiles as mp
  join public.member_map_visibility as mv
    on mv.member_id = mp.id and mv.visible_on_map = true
  left join public.member_search_profiles as sp on sp.member_id = mp.id
  cross join lateral public.profile_search_point(mp.id) as pt
  where mp.id <> v_uid
    and mp.status = 'approved'
    and mp.age between v_age_min and v_age_max
    and pt.lat is not null and pt.lng is not null
    and public.approx_distance_km(v_my_lat, v_my_lng, pt.lat, pt.lng) <= v_radius
    and (
      p_identity_tags is null or cardinality(p_identity_tags) = 0
      or (
        coalesce(sp.identity_visible, false)
        and coalesce(sp.identity_tags, '{}'::text[]) && p_identity_tags
      )
    )
    and not exists (
      select 1 from public.member_blocks as mb
      where (mb.blocker_id = v_uid and mb.blocked_id = mp.id)
         or (mb.blocker_id = mp.id and mb.blocked_id = v_uid)
    )
  order by public.approx_distance_km(v_my_lat, v_my_lng, pt.lat, pt.lng) asc
  limit 100;
end;
$$;

revoke all on function public.phase7_ready() from public, anon;
revoke all on function public.my_map_visibility() from public, anon;
revoke all on function public.set_map_visibility(boolean) from public, anon;
revoke all on function public.nearby_members(integer, integer, integer, text[]) from public, anon;
grant execute on function public.phase7_ready() to authenticated;
grant execute on function public.my_map_visibility() to authenticated;
grant execute on function public.set_map_visibility(boolean) to authenticated;
grant execute on function public.nearby_members(integer, integer, integer, text[]) to authenticated;

select 'Envies secretes phase 7 carte proches prete' as resultat;
