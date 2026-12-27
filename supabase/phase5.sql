-- Envies secrètes — Phase 5 : section membre payant Premium
-- À exécuter une fois dans le SQL Editor du projet Supabase Envies-secretes,
-- après phase1.sql, phase2.sql, phase3.sql et phase4.sql.
-- Script idempotent : il peut être relancé sans recréer les données existantes.
--
-- IMPORTANT : aucun paiement réel n’est branché par ce script. Aucune carte
-- n’est collectée. Le statut Premium peut seulement être donné/retiré par
-- l’administrateur pour les tests, jusqu’au choix d’un fournisseur adapté
-- aux rencontres adultes au Canada et à l’ajout de webhooks côté serveur.
-- Prix choisi : 14,99 $/mois. Devise, taxes et conditions restent à confirmer
-- avant l’ouverture des paiements; currency reste donc nullable.

create extension if not exists pgcrypto;

create table if not exists public.member_subscriptions (
  member_id uuid primary key references public.member_profiles(id) on delete cascade,
  plan text not null default 'premium' check (plan in ('free', 'premium')),
  status text not null default 'free'
    check (status in ('free', 'active', 'cancelled', 'expired', 'past_due')),
  price_cents integer not null default 1499 check (price_cents >= 0),
  currency text check (currency is null or char_length(currency) = 3),
  starts_at timestamptz,
  current_period_end timestamptz,
  cancel_at_period_end boolean not null default false,
  source text not null default 'manual'
    check (source in ('manual', 'payment_provider')),
  provider_customer_id text,
  provider_subscription_id text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (
    status = 'free'
    or (starts_at is not null and current_period_end is not null
        and current_period_end > starts_at)
  )
);

create index if not exists member_subscriptions_status_end_idx
  on public.member_subscriptions (status, current_period_end);
create unique index if not exists member_subscriptions_provider_subscription_idx
  on public.member_subscriptions (provider_subscription_id)
  where provider_subscription_id is not null;

alter table public.member_subscriptions enable row level security;
revoke all on public.member_subscriptions from public, anon, authenticated;

-- Premium actif seulement si le profil est approuvé et si la période payée
-- ou donnée manuellement n’est pas terminée. Un abonnement annulé garde ses
-- avantages jusqu’à la fin de la période déjà accordée.
create or replace function public.is_premium_member(p_member_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.member_profiles as profile
    join public.member_subscriptions as subscription
      on subscription.member_id = profile.id
    where profile.id = p_member_id
      and profile.status = 'approved'
      and subscription.plan = 'premium'
      and subscription.status in ('active', 'cancelled')
      and subscription.starts_at <= now()
      and subscription.current_period_end > now()
  );
$$;

revoke all on function public.is_premium_member(uuid)
  from public, anon, authenticated;

create or replace function public.phase5_ready()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select auth.uid() is not null;
$$;

drop function if exists public.my_subscription();
create function public.my_subscription()
returns table (
  plan text,
  subscription_status text,
  is_premium boolean,
  price_cents integer,
  currency text,
  starts_at timestamptz,
  current_period_end timestamptz,
  cancel_at_period_end boolean,
  source text,
  profile_status text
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
    coalesce(subscription.plan, 'free'),
    coalesce(subscription.status, 'free'),
    public.is_premium_member(v_user_id),
    coalesce(subscription.price_cents, 1499),
    subscription.currency,
    subscription.starts_at,
    subscription.current_period_end,
    coalesce(subscription.cancel_at_period_end, false),
    coalesce(subscription.source, 'manual'),
    profile.status
  from public.member_profiles as profile
  left join public.member_subscriptions as subscription
    on subscription.member_id = profile.id
  where profile.id = v_user_id;

  if not found then
    return query select
      'free'::text, 'free'::text, false, 1499, null::text,
      null::timestamptz, null::timestamptz, false, 'manual'::text, null::text;
  end if;
end;
$$;

-- Qui m’a aimé : un membre gratuit reçoit seulement le compteur, sans aucune
-- identité. Un membre Premium voit les profils approuvés concernés.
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
  liker_is_premium boolean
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
      null::timestamptz, false;
    return;
  end if;

  if coalesce(v_count, 0) = 0 then
    return query select
      true, 0::bigint, null::uuid, null::text, null::integer,
      null::text, null::text, null::text, null::text, null::text,
      null::timestamptz, false;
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
    public.is_premium_member(liker.id)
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
    )
  order by swipe.updated_at desc, liker.id asc;
end;
$$;

-- Activation manuelle réservée à l’administrateur. p_days > 0 donne ou
-- prolonge Premium; p_days = 0 retire Premium immédiatement.
drop function if exists public.admin_set_premium(uuid, integer, text);
create function public.admin_set_premium(
  p_profile_id uuid,
  p_days integer default 30,
  p_note text default ''
)
returns table (
  profile_id uuid,
  subscription_status text,
  is_premium boolean,
  current_period_end timestamptz
)
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_role text := public.require_admin_role();
  v_pseudo text;
  v_existing public.member_subscriptions%rowtype;
  v_start timestamptz;
  v_end timestamptz;
begin
  if p_profile_id is null then
    raise exception 'Profil invalide' using errcode = '22023';
  end if;
  if p_days is null or p_days < 0 or p_days > 366 then
    raise exception 'Durée Premium invalide' using errcode = '22023';
  end if;

  select profile.pseudo into v_pseudo
  from public.member_profiles as profile
  where profile.id = p_profile_id;
  if not found then
    raise exception 'Profil introuvable' using errcode = '22023';
  end if;

  select * into v_existing
  from public.member_subscriptions
  where member_id = p_profile_id
  for update;

  if p_days = 0 then
    insert into public.member_subscriptions (
      member_id, plan, status, price_cents, starts_at, current_period_end,
      cancel_at_period_end, source, updated_at
    ) values (
      p_profile_id, 'premium', 'expired', 1499,
      coalesce(v_existing.starts_at, now() - interval '1 second'), now(),
      false, 'manual', now()
    )
    on conflict (member_id) do update set
      plan = 'premium',
      status = 'expired',
      current_period_end = now(),
      cancel_at_period_end = false,
      source = 'manual',
      updated_at = now()
    returning member_subscriptions.current_period_end into v_end;

    perform public.write_moderation_log(
      v_role, 'Premium retiré', 'profile', p_profile_id, v_pseudo,
      coalesce(nullif(trim(p_note), ''), 'Retrait manuel par l’administrateur')
    );
    return query select p_profile_id, 'expired'::text,
      public.is_premium_member(p_profile_id), v_end;
    return;
  end if;

  v_start := coalesce(v_existing.starts_at, now());
  if v_existing.current_period_end is not null
     and v_existing.current_period_end > now()
     and v_existing.status in ('active', 'cancelled') then
    v_end := v_existing.current_period_end + make_interval(days => p_days);
  else
    v_start := now();
    v_end := now() + make_interval(days => p_days);
  end if;

  insert into public.member_subscriptions (
    member_id, plan, status, price_cents, starts_at, current_period_end,
    cancel_at_period_end, source, updated_at
  ) values (
    p_profile_id, 'premium', 'active', 1499, v_start, v_end,
    false, 'manual', now()
  )
  on conflict (member_id) do update set
    plan = 'premium',
    status = 'active',
    price_cents = 1499,
    starts_at = excluded.starts_at,
    current_period_end = excluded.current_period_end,
    cancel_at_period_end = false,
    source = 'manual',
    updated_at = now();

  perform public.write_moderation_log(
    v_role, 'Premium donné', 'profile', p_profile_id, v_pseudo,
    coalesce(nullif(trim(p_note), ''),
      'Activation manuelle de ' || p_days::text || ' jours par l’administrateur')
  );

  return query select p_profile_id, 'active'::text,
    public.is_premium_member(p_profile_id), v_end;
end;
$$;

drop function if exists public.admin_list_premium(integer);
create function public.admin_list_premium(p_limit integer default 100)
returns table (
  profile_id uuid,
  pseudo text,
  profile_status text,
  subscription_status text,
  is_premium boolean,
  current_period_end timestamptz,
  source text
)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform public.require_team_role();
  return query
  select
    profile.id,
    profile.pseudo,
    profile.status,
    coalesce(subscription.status, 'free'),
    public.is_premium_member(profile.id),
    subscription.current_period_end,
    coalesce(subscription.source, 'manual')
  from public.member_profiles as profile
  left join public.member_subscriptions as subscription
    on subscription.member_id = profile.id
  order by public.is_premium_member(profile.id) desc, profile.created_at asc
  limit least(greatest(coalesce(p_limit, 100), 1), 200);
end;
$$;

-- Limites médias augmentées pour Premium, toujours raisonnables et modérées :
-- gratuit 1 photo publique, 3 privées, 3 vidéos privées;
-- Premium 12 photos publiques, 12 privées, 6 vidéos privées.
create or replace function public.can_upload_member_media(p_storage_path text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select auth.uid() is not null
    and exists (
      select 1 from public.member_profiles as me where me.id = auth.uid()
    )
    and (
      (
        p_storage_path ~ (
          '^' || auth.uid()::text || '/(public|private)/[0-9a-fA-F-]{36}\.jpg$'
        )
        and (
          select count(*)
          from public.member_media as media
          where media.owner_id = auth.uid()
            and media.media_type = 'photo'
            and media.visibility = split_part(p_storage_path, '/', 2)
        ) < case
          when public.is_premium_member(auth.uid()) then 12
          when split_part(p_storage_path, '/', 2) = 'public' then 1
          else 3
        end
      )
      or (
        p_storage_path ~ (
          '^' || auth.uid()::text || '/private/[0-9a-fA-F-]{36}\.(mp4|webm|mov)$'
        )
        and (
          select count(*)
          from public.member_media as media
          where media.owner_id = auth.uid()
            and media.media_type = 'video'
            and media.visibility = 'private'
        ) < case when public.is_premium_member(auth.uid()) then 6 else 3 end
      )
    );
$$;

-- Découverte phase 5 : badge Premium, profils Premium mis en avant à
-- compatibilité égale, filtres Premium ville approximative et envie publique.
-- L’ancienne fonction à 2 arguments reste disponible pour la transition.
drop function if exists public.discovery_profiles(boolean, integer, text, text);
create function public.discovery_profiles(
  p_same_desires boolean default false,
  p_limit integer default 20,
  p_city text default '',
  p_desire text default ''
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
  is_premium boolean
)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_own_desires text[];
  v_city text := trim(coalesce(p_city, ''));
  v_desire text := trim(coalesce(p_desire, ''));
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
      when coalesce(cardinality(v_own_desires), 0) = 0
        or coalesce(cardinality(candidate.desires), 0) = 0 then null
      else round(
        100.0 * coalesce(cardinality(common.values), 0)
        / nullif(cardinality(v_own_desires) + cardinality(candidate.desires)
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
    public.is_premium_member(candidate.id)
  from public.member_profiles as candidate
  left join lateral (
    select array_agg(shared.desire order by shared.desire) as values
    from (
      select distinct unnest(v_own_desires) as desire
      intersect
      select distinct unnest(candidate.desires) as desire
    ) as shared
  ) as common on true
  where candidate.status = 'approved'
    and candidate.id <> v_user_id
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
    candidate.created_at asc,
    candidate.id asc
  limit least(greatest(coalesce(p_limit, 20), 1), 50);
end;
$$;

-- J’aime : gratuit 20 par 24 heures, Premium illimité. Passer illimité.
create or replace function public.swipe_profile(
  p_target_id uuid,
  p_action text
)
returns table (matched boolean, target_id uuid)
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_low_id uuid;
  v_high_id uuid;
  v_reciprocal_like boolean := false;
  v_matched boolean := false;
  v_existing_action text;
begin
  if v_user_id is null then
    raise exception 'Connexion requise' using errcode = '42501';
  end if;
  if p_target_id is null or p_target_id = v_user_id then
    raise exception 'Profil invalide' using errcode = '22023';
  end if;
  if p_action not in ('pass', 'like') then
    raise exception 'Action invalide' using errcode = '22023';
  end if;

  v_low_id := least(v_user_id, p_target_id);
  v_high_id := greatest(v_user_id, p_target_id);

  perform pg_advisory_xact_lock(
    hashtextextended(v_low_id::text || ':' || v_high_id::text, 0)
  );
  -- Sérialise aussi le compteur de J’aime du membre gratuit.
  perform pg_advisory_xact_lock(
    hashtextextended('likes:' || v_user_id::text, 0)
  );

  if not exists (
    select 1 from public.member_profiles as me
    where me.id = v_user_id and me.status = 'approved'
  ) then
    raise exception 'Ton profil doit être approuvé' using errcode = '42501';
  end if;
  if not exists (
    select 1 from public.member_profiles as target
    where target.id = p_target_id and target.status = 'approved'
  ) then
    raise exception 'Ce profil n’est pas disponible' using errcode = '42501';
  end if;
  if exists (
    select 1 from public.member_blocks as block_row
    where (block_row.blocker_id = v_user_id and block_row.blocked_id = p_target_id)
       or (block_row.blocker_id = p_target_id and block_row.blocked_id = v_user_id)
  ) then
    raise exception 'Ce profil n’est pas disponible' using errcode = '42501';
  end if;

  select swipe.action into v_existing_action
  from public.member_swipes as swipe
  where swipe.swiper_id = v_user_id and swipe.target_id = p_target_id;

  if p_action = 'like'
     and coalesce(v_existing_action, '') <> 'like'
     and not public.is_premium_member(v_user_id)
     and (
       select count(*)
       from public.member_swipes as recent
       where recent.swiper_id = v_user_id
         and recent.action = 'like'
         and recent.updated_at > now() - interval '24 hours'
     ) >= 20 then
    raise exception 'Limite gratuite atteinte : 20 J’aime par 24 heures. Premium donne des J’aime illimités.'
      using errcode = '54000';
  end if;

  -- Ne pas utiliser ON CONFLICT sur swiper_id et target_id ici : target_id est
  -- aussi une colonne de sortie de RETURNS TABLE, ce qui rend la référence
  -- ambiguë en PL/pgSQL (erreur 42702 au premier J’aime/Passer).
  update public.member_swipes as swipe
  set action = p_action, updated_at = now()
  where swipe.swiper_id = v_user_id
    and swipe.target_id = p_target_id;
  if not found then
    insert into public.member_swipes (swiper_id, target_id, action)
    values (v_user_id, p_target_id, p_action);
  end if;

  if p_action = 'pass' then
    delete from public.member_matches as match_row
    where match_row.user_low_id = v_low_id
      and match_row.user_high_id = v_high_id;
    return query select false, p_target_id;
    return;
  end if;

  select exists (
    select 1 from public.member_swipes as reciprocal
    where reciprocal.swiper_id = p_target_id
      and reciprocal.target_id = v_user_id
      and reciprocal.action = 'like'
  ) into v_reciprocal_like;

  if v_reciprocal_like then
    insert into public.member_matches (user_low_id, user_high_id)
    values (v_low_id, v_high_id)
    on conflict (user_low_id, user_high_id) do nothing;
  end if;

  select exists (
    select 1 from public.member_matches as match_row
    where match_row.user_low_id = v_low_id
      and match_row.user_high_id = v_high_id
  ) into v_matched;

  return query select v_matched, p_target_id;
end;
$$;

-- Badge Premium dans les matchs.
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
  is_premium boolean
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
    public.is_premium_member(other.id)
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

-- Demandes d’accès privé : badge Premium et demandes Premium en premier.
drop function if exists public.list_private_access_requests();
create function public.list_private_access_requests()
returns table (
  requester_id uuid,
  pseudo text,
  age integer,
  city text,
  public_photo_path text,
  status text,
  requested_at timestamptz,
  responded_at timestamptz,
  requester_is_premium boolean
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
    requester.id, requester.pseudo, requester.age, requester.city,
    (
      select media.storage_path from public.member_media as media
      where media.owner_id = requester.id and media.media_type = 'photo'
        and media.visibility = 'public' and media.status = 'approved'
      order by media.created_at asc limit 1
    ),
    access_request.status,
    access_request.created_at,
    access_request.responded_at,
    public.is_premium_member(requester.id)
  from public.private_access_requests as access_request
  join public.member_profiles as requester
    on requester.id = access_request.requester_id
  where access_request.owner_id = v_user_id
    and requester.status = 'approved'
    and not exists (
      select 1 from public.member_blocks as block_row
      where (block_row.blocker_id = v_user_id and block_row.blocked_id = requester.id)
         or (block_row.blocker_id = requester.id and block_row.blocked_id = v_user_id)
    )
  order by
    case access_request.status when 'pending' then 0 when 'approved' then 1 else 2 end,
    public.is_premium_member(requester.id) desc,
    access_request.created_at desc;
end;
$$;

-- Badge Premium dans les albums privés débloqués.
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
  is_premium boolean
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
    public.is_premium_member(owner_profile.id)
  from public.private_access_requests as access_request
  join public.member_profiles as owner_profile
    on owner_profile.id = access_request.owner_id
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

-- Badge Premium dans les conversations privées.
drop function if exists public.list_conversations();
create function public.list_conversations()
returns table (
  profile_id uuid,
  pseudo text,
  age integer,
  city text,
  limits_text text,
  matched_at timestamptz,
  public_photo_path text,
  last_message_body text,
  last_message_at timestamptz,
  last_message_sender_id uuid,
  unread_count bigint,
  is_premium boolean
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
    other.id, other.pseudo, other.age, other.city, other.limits_text,
    match_row.created_at,
    (
      select photo.storage_path from public.member_media as photo
      where photo.owner_id = other.id and photo.media_type = 'photo'
        and photo.visibility = 'public' and photo.status = 'approved'
      order by photo.created_at asc limit 1
    ),
    last_message.body,
    last_message.created_at,
    last_message.sender_id,
    coalesce(unread.total, 0),
    public.is_premium_member(other.id)
  from public.member_matches as match_row
  join public.member_profiles as other
    on other.id = case when match_row.user_low_id = v_user_id
      then match_row.user_high_id else match_row.user_low_id end
  left join lateral (
    select message_row.body, message_row.created_at, message_row.sender_id
    from public.member_messages as message_row
    where message_row.user_low_id = match_row.user_low_id
      and message_row.user_high_id = match_row.user_high_id
    order by message_row.created_at desc, message_row.id desc
    limit 1
  ) as last_message on true
  left join lateral (
    select count(*) as total
    from public.member_messages as message_row
    where message_row.user_low_id = match_row.user_low_id
      and message_row.user_high_id = match_row.user_high_id
      and message_row.sender_id = other.id
      and message_row.read_at is null
  ) as unread on true
  where (match_row.user_low_id = v_user_id or match_row.user_high_id = v_user_id)
    and public.chat_can_access(v_user_id, other.id)
  order by coalesce(last_message.created_at, match_row.created_at) desc,
           match_row.created_at desc,
           other.id asc;
end;
$$;

-- Admin : statut Premium visible dans la liste des membres.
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
  premium_until timestamptz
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
    subscription.current_period_end
  from public.member_profiles as profile
  left join public.member_subscriptions as subscription
    on subscription.member_id = profile.id
  where (p_status = 'all' or profile.status = p_status)
    and (v_search = '' or profile.pseudo ilike '%' || v_search || '%')
  order by
    case when profile.status = 'pending' then 0 else 1 end,
    profile.created_at asc
  limit v_limit;
end;
$$;

-- Tableau de bord admin avec compteur Premium.
drop function if exists public.admin_dashboard();
create function public.admin_dashboard()
returns table (
  pending_profiles bigint,
  pending_media bigint,
  open_reports bigint,
  approved_members bigint,
  suspended_members bigint,
  premium_members bigint
)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform public.require_team_role();
  return query
  select
    (select count(*) from public.member_profiles where status = 'pending'),
    (select count(*) from public.member_media where status = 'pending'),
    (select count(*) from public.member_reports where status = 'open'),
    (select count(*) from public.member_profiles where status = 'approved'),
    (select count(*) from public.member_profiles where status = 'suspended'),
    (select count(*) from public.member_profiles as profile
      where public.is_premium_member(profile.id));
end;
$$;

revoke all on function public.admin_dashboard() from public, anon;
revoke all on function public.phase5_ready() from public, anon;
revoke all on function public.my_subscription() from public, anon;
revoke all on function public.who_liked_me() from public, anon;
revoke all on function public.admin_set_premium(uuid, integer, text) from public, anon;
revoke all on function public.admin_list_premium(integer) from public, anon;
revoke all on function public.can_upload_member_media(text) from public, anon;
revoke all on function public.discovery_profiles(boolean, integer, text, text) from public, anon;
revoke all on function public.swipe_profile(uuid, text) from public, anon;
revoke all on function public.list_matches() from public, anon;
revoke all on function public.list_private_access_requests() from public, anon;
revoke all on function public.list_private_albums() from public, anon;
revoke all on function public.list_conversations() from public, anon;
revoke all on function public.admin_list_profiles(text, text, integer) from public, anon;

grant execute on function public.admin_dashboard() to authenticated;
grant execute on function public.phase5_ready() to authenticated;
grant execute on function public.my_subscription() to authenticated;
grant execute on function public.who_liked_me() to authenticated;
grant execute on function public.admin_set_premium(uuid, integer, text) to authenticated;
grant execute on function public.admin_list_premium(integer) to authenticated;
grant execute on function public.can_upload_member_media(text) to authenticated;
grant execute on function public.discovery_profiles(boolean, integer, text, text) to authenticated;
grant execute on function public.swipe_profile(uuid, text) to authenticated;
grant execute on function public.list_matches() to authenticated;
grant execute on function public.list_private_access_requests() to authenticated;
grant execute on function public.list_private_albums() to authenticated;
grant execute on function public.list_conversations() to authenticated;
grant execute on function public.admin_list_profiles(text, text, integer) to authenticated;

select 'Envies secretes phase 5 prete' as resultat;
