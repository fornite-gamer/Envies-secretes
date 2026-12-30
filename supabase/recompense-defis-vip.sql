-- DomVibe / Envies secrètes — Récompense : tous les défis = 1 semaine VIP
-- À exécuter dans une NOUVELLE requête du SQL Editor du projet
-- Supabase Envies-secretes, après phase12-differenciation-domvibe.sql
-- et correction-defis-badges.sql.
--
-- Règle : quand un membre approuvé a réellement complété tous les défis
-- actifs, le serveur lui accorde automatiquement 7 jours VIP/Premium
-- gratuits, une seule fois pour le cycle 1. Si Premium est déjà actif,
-- les 7 jours s'ajoutent après sa date de fin actuelle. Le navigateur ne
-- peut ni forcer la récompense ni la recevoir deux fois : les conditions
-- sont revérifiées côté serveur, un verrou transactionnel sérialise les
-- appels simultanés et la clé primaire empêche tout doublon.
-- Script autonome et idempotent : relançable sans danger, aucun courriel
-- retourné.

do $$
begin
  if to_regclass('public.member_profiles') is null
     or to_regclass('public.member_subscriptions') is null
     or to_regclass('public.domvibe_challenges') is null
     or to_regclass('public.member_badges') is null
     or to_regclass('public.member_badge_visibility') is null
     or to_regclass('public.moderation_log') is null
     or to_regprocedure('public.domvibe_challenge_done(uuid,text)') is null
     or to_regprocedure('public.require_approved_member()') is null
     or to_regprocedure('public.write_moderation_log(text,text,text,uuid,text,text)') is null then
    raise exception 'Prerequis introuvables : executer d''abord les phases precedentes, phase12-differenciation-domvibe.sql et correction-defis-badges.sql';
  end if;
end
$$;

-- REWARD_SCHEMA_START
create table if not exists public.member_challenge_rewards (
  member_id uuid not null
    references public.member_profiles(id) on delete cascade,
  reward_code text not null
    check (reward_code = 'all_challenges_vip_7d'),
  cycle integer not null default 1 check (cycle = 1),
  granted_at timestamptz not null default now(),
  premium_starts_at timestamptz not null,
  premium_ends_at timestamptz not null,
  challenge_count integer not null check (challenge_count > 0),
  total_points integer not null check (total_points >= 0),
  primary key (member_id, reward_code, cycle),
  check (premium_ends_at > premium_starts_at)
);

alter table public.member_challenge_rewards enable row level security;
revoke all on public.member_challenge_rewards
  from public, anon, authenticated;

-- Helper interne : revérifie les conditions réelles (pas seulement les
-- badges déjà gagnés), accorde la récompense une seule fois et prolonge
-- Premium de 7 jours. Aucun accès direct depuis le navigateur.
create or replace function public.grant_domvibe_challenge_reward(
  p_member_id uuid
)
returns table (
  reward_granted boolean,
  reward_granted_now boolean,
  reward_premium_until timestamptz,
  completed_count integer,
  total_count integer,
  completed_points integer
)
language plpgsql security definer set search_path = ''
as $$
#variable_conflict use_column
declare
  v_total integer := 0;
  v_completed integer := 0;
  v_points integer := 0;
  v_existing_reward public.member_challenge_rewards%rowtype;
  v_existing_subscription public.member_subscriptions%rowtype;
  v_pseudo text;
  v_reward_start timestamptz;
  v_reward_end timestamptz;
  v_subscription_start timestamptz;
  v_price_cents integer;
  v_source text;
  v_inserted boolean := false;
begin
  if p_member_id is null then
    raise exception 'Membre invalide' using errcode = '22023';
  end if;

  -- Sérialise les ouvertures simultanées de l'onglet Défis pour ce membre.
  perform pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended(
      'domvibe-challenge-reward:' || p_member_id::text, 0));

  select
    count(*)::integer,
    count(*) filter (
      where public.domvibe_challenge_done(p_member_id, challenge.code)
    )::integer,
    coalesce(sum(challenge.points) filter (
      where public.domvibe_challenge_done(p_member_id, challenge.code)
    ), 0)::integer
  into v_total, v_completed, v_points
  from public.domvibe_challenges as challenge
  where challenge.active;

  select reward.*
  into v_existing_reward
  from public.member_challenge_rewards as reward
  where reward.member_id = p_member_id
    and reward.reward_code = 'all_challenges_vip_7d'
    and reward.cycle = 1;

  if found then
    return query select true, false,
      v_existing_reward.premium_ends_at,
      v_completed, v_total, v_points;
    return;
  end if;

  if v_total = 0 or v_completed < v_total then
    return query select false, false, null::timestamptz,
      v_completed, v_total, v_points;
    return;
  end if;

  select profile.pseudo
  into v_pseudo
  from public.member_profiles as profile
  where profile.id = p_member_id
    and profile.status = 'approved';
  if not found then
    raise exception 'Profil approuve requis' using errcode = '42501';
  end if;

  select subscription.*
  into v_existing_subscription
  from public.member_subscriptions as subscription
  where subscription.member_id = p_member_id
  for update;

  if found
     and v_existing_subscription.plan = 'premium'
     and v_existing_subscription.status in ('active', 'cancelled')
     and v_existing_subscription.current_period_end > now() then
    -- Premium déjà actif : la semaine gratuite commence à la fin actuelle.
    v_reward_start := v_existing_subscription.current_period_end;
    v_reward_end := v_reward_start + interval '7 days';
    v_subscription_start := least(
      coalesce(v_existing_subscription.starts_at, now()), now());
    v_price_cents := v_existing_subscription.price_cents;
    v_source := v_existing_subscription.source;
  else
    v_reward_start := now();
    v_reward_end := now() + interval '7 days';
    v_subscription_start := now();
    v_price_cents := 0;
    v_source := 'manual';
  end if;

  insert into public.member_challenge_rewards (
    member_id, reward_code, cycle, granted_at,
    premium_starts_at, premium_ends_at, challenge_count, total_points
  ) values (
    p_member_id, 'all_challenges_vip_7d', 1, now(),
    v_reward_start, v_reward_end, v_total, v_points
  )
  on conflict do nothing
  returning true into v_inserted;

  if not coalesce(v_inserted, false) then
    select reward.*
    into v_existing_reward
    from public.member_challenge_rewards as reward
    where reward.member_id = p_member_id
      and reward.reward_code = 'all_challenges_vip_7d'
      and reward.cycle = 1;
    return query select true, false,
      v_existing_reward.premium_ends_at,
      v_completed, v_total, v_points;
    return;
  end if;

  insert into public.member_subscriptions (
    member_id, plan, status, price_cents, starts_at, current_period_end,
    cancel_at_period_end, source, updated_at
  ) values (
    p_member_id, 'premium', 'active', v_price_cents,
    v_subscription_start, v_reward_end, false, v_source, now()
  )
  on conflict (member_id) do update set
    plan = 'premium',
    status = 'active',
    price_cents = excluded.price_cents,
    starts_at = excluded.starts_at,
    current_period_end = excluded.current_period_end,
    cancel_at_period_end = false,
    source = excluded.source,
    updated_at = now();

  perform public.write_moderation_log(
    'system',
    'Récompense défis VIP 7 jours',
    'profile',
    p_member_id,
    coalesce(v_pseudo, ''),
    'Tous les défis actifs complétés (' || v_total::text ||
      ' défis, ' || v_points::text ||
      ' points). Semaine VIP/Premium gratuite unique accordée jusqu''au ' ||
      to_char(v_reward_end at time zone 'UTC', 'YYYY-MM-DD HH24:MI') ||
      ' UTC.'
  );

  return query select true, true, v_reward_end,
    v_completed, v_total, v_points;
end;
$$;

revoke all on function public.grant_domvibe_challenge_reward(uuid)
  from public, anon, authenticated;
-- REWARD_SCHEMA_END

-- REWARD_REFRESH_START
drop function if exists public.refresh_my_domvibe_badges();
create function public.refresh_my_domvibe_badges()
returns table (
  challenge_code text, icon text, title_fr text, title_en text,
  description_fr text, description_en text, points integer,
  is_done boolean, earned_at timestamptz, badges_visible boolean,
  total_points integer,
  completed_count integer, total_count integer,
  reward_granted boolean, reward_granted_now boolean,
  reward_premium_until timestamptz
)
language plpgsql security definer set search_path = ''
as $$
#variable_conflict use_column
declare
  v_uid uuid := public.require_approved_member();
  v_reward record;
begin
  insert into public.member_badges as badge (member_id, challenge_code)
  select v_uid, challenge.code
  from public.domvibe_challenges as challenge
  where challenge.active
    and public.domvibe_challenge_done(v_uid, challenge.code)
  on conflict do nothing;

  select reward.*
  into v_reward
  from public.grant_domvibe_challenge_reward(v_uid) as reward;

  return query
  select challenge.code, challenge.icon, challenge.title_fr,
    challenge.title_en, challenge.description_fr,
    challenge.description_en, challenge.points,
    badge.member_id is not null, badge.earned_at,
    coalesce(visibility.badges_visible, false),
    coalesce((
      select sum(earned_challenge.points)::integer
      from public.member_badges as earned
      join public.domvibe_challenges as earned_challenge
        on earned_challenge.code = earned.challenge_code
      where earned.member_id = v_uid
    ), 0),
    v_reward.completed_count,
    v_reward.total_count,
    v_reward.reward_granted,
    v_reward.reward_granted_now,
    v_reward.reward_premium_until
  from public.domvibe_challenges as challenge
  left join public.member_badges as badge
    on badge.member_id = v_uid and badge.challenge_code = challenge.code
  left join public.member_badge_visibility as visibility
    on visibility.member_id = v_uid
  where challenge.active
  order by challenge.sort_order asc, challenge.code asc;
end;
$$;

revoke all on function public.refresh_my_domvibe_badges() from public, anon;
grant execute on function public.refresh_my_domvibe_badges() to authenticated;
-- REWARD_REFRESH_END

select 'DomVibe recompense defis VIP prete' as resultat;
