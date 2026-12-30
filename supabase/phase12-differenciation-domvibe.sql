-- DomVibe / Envies secrètes — Phase 12 : différenciation
-- Compatibilité Dom/Soumis %, sécurité (limites, mot de sécurité,
-- check-in, consentement), événements/soirées modérés, défis/badges
-- non explicites.
-- À exécuter dans une NOUVELLE requête du SQL Editor Supabase, APRÈS
-- distance-exacte.sql, les phases 7 à 11 et position-profil.sql.
-- Script autonome et idempotent.
-- Résultat attendu : « DomVibe phase 12 differenciation prete »
--
-- Règles :
--   * compatibilité calculée seulement depuis des préférences que les
--     deux membres ont choisi d'afficher; un rôle en mode Discrétion
--     donne aucun pourcentage et ne peut pas être déduit;
--   * carte de sécurité privée par défaut, partagée seulement avec un
--     match réciproque si le propriétaire active le partage;
--   * check-in sans position GPS et sans adresse exacte; partage
--     seulement avec le match choisi, si le membre l'active;
--   * soirées/événements organisés seulement par un membre VIP/Premium,
--     proposés en attente et visibles après approbation de l'équipe;
--     ville/quartier publics, adresse exacte seulement pour
--     l'organisateur et les invités approuvés par lui; photo publique
--     approuvée obligatoire (visage visible, aucune nudité) pour
--     organiser et pour s'inscrire; aucun prix,
--     aucune prostitution/escorte ni paiement pour services sexuels;
--   * défis/badges non explicites, fondés sur consentement, sécurité
--     et participation communautaire; badges masqués par défaut;
--   * aucun courriel retourné par les RPC; blocages respectés.

create extension if not exists pgcrypto;

-- ---------------------------------------------------------------------
-- Sécurité : carte, check-ins, confirmations de consentement
-- ---------------------------------------------------------------------
create table if not exists public.member_safety_cards (
  member_id uuid primary key
    references public.member_profiles(id) on delete cascade,
  hard_limits text not null default ''
    check (char_length(hard_limits) <= 800),
  soft_limits text not null default ''
    check (char_length(soft_limits) <= 800),
  safe_word text not null default ''
    check (char_length(safe_word) <= 60),
  safe_signal text not null default ''
    check (char_length(safe_signal) <= 160),
  aftercare text not null default ''
    check (char_length(aftercare) <= 500),
  share_with_matches boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.safety_checkins (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null
    references public.member_profiles(id) on delete cascade,
  match_id uuid
    references public.member_profiles(id) on delete set null,
  title text not null check (char_length(trim(title)) between 2 and 80),
  place_label text not null default ''
    check (char_length(place_label) <= 100),
  starts_at timestamptz not null,
  expected_end_at timestamptz not null,
  note text not null default '' check (char_length(note) <= 500),
  share_with_match boolean not null default false,
  status text not null default 'planned'
    check (status in ('planned','active','completed','cancelled')),
  completed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (expected_end_at > starts_at),
  check (expected_end_at <= starts_at + interval '24 hours'),
  check (match_id is null or match_id <> owner_id),
  check (not share_with_match or match_id is not null)
);
create index if not exists safety_checkins_owner_idx
  on public.safety_checkins (owner_id, starts_at desc);
create index if not exists safety_checkins_match_idx
  on public.safety_checkins (match_id, share_with_match, starts_at desc);

create table if not exists public.safety_acknowledgements (
  actor_id uuid not null
    references public.member_profiles(id) on delete cascade,
  target_id uuid not null
    references public.member_profiles(id) on delete cascade,
  limits_read boolean not null default false,
  safe_word_agreed boolean not null default false,
  checkin_agreed boolean not null default false,
  updated_at timestamptz not null default now(),
  primary key (actor_id, target_id),
  check (actor_id <> target_id)
);

-- ---------------------------------------------------------------------
-- Événements / soirées modérés
-- ---------------------------------------------------------------------
create table if not exists public.domvibe_events (
  id uuid primary key default gen_random_uuid(),
  organizer_id uuid not null
    references public.member_profiles(id) on delete cascade,
  title text not null check (char_length(trim(title)) between 3 and 90),
  description text not null default ''
    check (char_length(description) <= 1200),
  category text not null default 'rencontre'
    check (category in ('rencontre','atelier','soiree','communaute','premium','autre')),
  city text not null check (char_length(trim(city)) between 2 and 80),
  neighborhood text not null default ''
    check (char_length(neighborhood) <= 100),
  venue_label text not null default ''
    check (char_length(venue_label) <= 100),
  exact_address text not null default ''
    check (char_length(exact_address) <= 240),
  starts_at timestamptz not null,
  ends_at timestamptz not null,
  capacity integer not null default 30
    constraint domvibe_events_capacity_range
    check (capacity between 2 and 500),
  rules_text text not null default ''
    check (char_length(rules_text) <= 800),
  status text not null default 'pending'
    check (status in ('pending','approved','rejected','hidden','cancelled')),
  reviewed_by uuid references public.member_profiles(id) on delete set null,
  reviewed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (ends_at > starts_at),
  check (ends_at <= starts_at + interval '24 hours')
);
alter table public.domvibe_events
  add column if not exists neighborhood text not null default ''
    check (char_length(neighborhood) <= 100),
  add column if not exists exact_address text not null default ''
    check (char_length(exact_address) <= 240);
create index if not exists domvibe_events_status_start_idx
  on public.domvibe_events (status, starts_at asc);
create index if not exists domvibe_events_organizer_idx
  on public.domvibe_events (organizer_id, created_at desc);

create table if not exists public.domvibe_event_rsvps (
  event_id uuid not null
    references public.domvibe_events(id) on delete cascade,
  member_id uuid not null
    references public.member_profiles(id) on delete cascade,
  status text not null default 'going'
    check (status in ('pending','approved','rejected','going','cancelled')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  primary key (event_id, member_id)
);
alter table public.domvibe_event_rsvps
  drop constraint if exists domvibe_event_rsvps_status_check;
alter table public.domvibe_event_rsvps
  add constraint domvibe_event_rsvps_status_check
  check (status in ('pending','approved','rejected','going','cancelled'));
create index if not exists domvibe_event_rsvps_member_idx
  on public.domvibe_event_rsvps (member_id, status);

create table if not exists public.domvibe_event_reports (
  id uuid primary key default gen_random_uuid(),
  reporter_id uuid not null
    references public.member_profiles(id) on delete cascade,
  event_id uuid not null
    references public.domvibe_events(id) on delete cascade,
  reason text not null check (reason in (
    'faux-profil','harcelement','media-interdit','mineur-soupconne',
    'prostitution-escorte','spam-arnaque','autre')),
  detail text not null default '' check (char_length(detail) <= 500),
  status text not null default 'open'
    check (status in ('open','resolved','dismissed')),
  reviewed_by uuid references public.member_profiles(id) on delete set null,
  reviewed_at timestamptz,
  created_at timestamptz not null default now()
);
create index if not exists domvibe_event_reports_status_idx
  on public.domvibe_event_reports (status, created_at asc);

-- ---------------------------------------------------------------------
-- Défis et badges non explicites
-- ---------------------------------------------------------------------
create table if not exists public.domvibe_challenges (
  code text primary key check (code ~ '^[a-z0-9_]{3,50}$'),
  icon text not null default '🏆' check (char_length(icon) <= 8),
  title_fr text not null check (char_length(title_fr) between 2 and 90),
  title_en text not null check (char_length(title_en) between 2 and 90),
  description_fr text not null default ''
    check (char_length(description_fr) <= 300),
  description_en text not null default ''
    check (char_length(description_en) <= 300),
  points integer not null default 10 check (points between 1 and 100),
  active boolean not null default true,
  sort_order integer not null default 0
);

insert into public.domvibe_challenges
  (code, icon, title_fr, title_en, description_fr, description_en, points, sort_order)
values
  ('safety_card','🛡️','Carte de sécurité','Safety card',
   'Remplis tes limites strictes et ton mot de sécurité.',
   'Fill in your hard limits and safe word.',20,1),
  ('consent_ack','✅','Consentement confirmé','Consent confirmed',
   'Confirme limites, mot de sécurité et check-in avec un match.',
   'Confirm limits, safe word and check-in with a match.',20,2),
  ('checkin_done','📍','Check-in terminé','Check-in completed',
   'Termine un check-in de sécurité planifié.',
   'Complete a planned safety check-in.',15,3),
  ('role_visible','👑','Rôle affiché','Role shown',
   'Affiche ton rôle Dom, Soumis ou Switch pour la compatibilité.',
   'Show your Dom, Sub or Switch role for compatibility.',10,4),
  ('first_match','❤️','Premier match','First match',
   'Obtiens un match réciproque.',
   'Get a reciprocal match.',10,5),
  ('group_member','👥','Esprit de groupe','Group spirit',
   'Rejoins un groupe communautaire approuvé.',
   'Join an approved community group.',10,6),
  ('social_post','📸','Voix communautaire','Community voice',
   'Publie un message ou une story approuvé par la modération.',
   'Publish a post or story approved by moderation.',15,7),
  ('event_rsvp','🎭','Sortie DomVibe','DomVibe outing',
   'Inscris-toi à un événement approuvé.',
   'RSVP to an approved event.',15,8),
  ('event_host','🎉','Hôte DomVibe','DomVibe host',
   'Propose un événement qui est approuvé par l’équipe.',
   'Propose an event approved by the team.',25,9)
on conflict (code) do update set
  icon = excluded.icon,
  title_fr = excluded.title_fr,
  title_en = excluded.title_en,
  description_fr = excluded.description_fr,
  description_en = excluded.description_en,
  points = excluded.points,
  active = true,
  sort_order = excluded.sort_order;

create table if not exists public.member_badges (
  member_id uuid not null
    references public.member_profiles(id) on delete cascade,
  challenge_code text not null
    references public.domvibe_challenges(code) on delete cascade,
  earned_at timestamptz not null default now(),
  primary key (member_id, challenge_code)
);

create table if not exists public.member_badge_visibility (
  member_id uuid primary key
    references public.member_profiles(id) on delete cascade,
  badges_visible boolean not null default false,
  updated_at timestamptz not null default now()
);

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

alter table public.member_safety_cards enable row level security;
alter table public.safety_checkins enable row level security;
alter table public.safety_acknowledgements enable row level security;
alter table public.domvibe_events enable row level security;
alter table public.domvibe_event_rsvps enable row level security;
alter table public.domvibe_event_reports enable row level security;
alter table public.domvibe_challenges enable row level security;
alter table public.member_badges enable row level security;
alter table public.member_badge_visibility enable row level security;

revoke all on public.member_safety_cards from public, anon, authenticated;
revoke all on public.safety_checkins from public, anon, authenticated;
revoke all on public.safety_acknowledgements from public, anon, authenticated;
revoke all on public.domvibe_events from public, anon, authenticated;
revoke all on public.domvibe_event_rsvps from public, anon, authenticated;
revoke all on public.domvibe_event_reports from public, anon, authenticated;
revoke all on public.domvibe_challenges from public, anon, authenticated;
revoke all on public.member_badges from public, anon, authenticated;
revoke all on public.member_badge_visibility from public, anon, authenticated;

alter table public.moderation_log
  drop constraint if exists moderation_log_target_type_check;
alter table public.moderation_log
  add constraint moderation_log_target_type_check
  check (target_type in (
    'profile','media','report','role','post','comment','group',
    'group_message','call','event','event_report'));

-- ---------------------------------------------------------------------
-- Helpers internes
-- ---------------------------------------------------------------------
create or replace function public.phase12_ready()
returns boolean language sql stable security definer set search_path = ''
as $$ select true $$;

create or replace function public.domvibe_is_match(p_a uuid, p_b uuid)
returns boolean language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1 from public.member_matches as mm
    where (mm.user_low_id = least(p_a, p_b)
       and mm.user_high_id = greatest(p_a, p_b))
  )
$$;

create or replace function public.domvibe_blocked_between(p_a uuid, p_b uuid)
returns boolean language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1 from public.member_blocks as mb
    where (mb.blocker_id = p_a and mb.blocked_id = p_b)
       or (mb.blocker_id = p_b and mb.blocked_id = p_a)
  )
$$;

revoke all on function public.domvibe_is_match(uuid, uuid)
  from public, anon, authenticated;
revoke all on function public.domvibe_blocked_between(uuid, uuid)
  from public, anon, authenticated;

create or replace function public.domvibe_has_approved_public_photo(
  p_member_id uuid
)
returns boolean language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1 from public.member_media as media
    where media.owner_id = p_member_id
      and media.media_type = 'photo'
      and media.visibility = 'public'
      and media.status = 'approved'
  )
$$;
revoke all on function public.domvibe_has_approved_public_photo(uuid)
  from public, anon, authenticated;

create or replace function public.my_domvibe_event_eligibility()
returns table (
  is_vip boolean, has_approved_public_photo boolean,
  can_organize boolean, can_register boolean
)
language plpgsql stable security definer set search_path = ''
as $$
declare
  v_uid uuid := public.require_approved_member();
  v_vip boolean := public.is_premium_member(v_uid)
    or public.current_team_role() is not null;
  v_photo boolean := public.domvibe_has_approved_public_photo(v_uid);
begin
  return query select v_vip, v_photo, v_vip and v_photo, v_photo;
end;
$$;

-- ---------------------------------------------------------------------
-- Compatibilité Dom/Soumis %
-- ---------------------------------------------------------------------
create or replace function public.list_domvibe_compatibility(
  p_limit integer default 30
)
returns table (
  profile_id uuid,
  pseudo text,
  age integer,
  city text,
  is_match boolean,
  compatibility_percent integer,
  compatibility_label text,
  reasons text[]
)
language plpgsql stable security definer set search_path = ''
as $$
declare
  v_uid uuid := public.require_approved_member();
begin
  return query
  with me as (
    select mp.id, mp.desires, mp.desires_visibility,
      pref.domination_role as my_role,
      coalesce(pref.domination_visible, false) as my_role_visible,
      pref.sexual_position as my_position,
      coalesce(pref.position_visible, false) as my_position_visible,
      pref.sexual_practice as my_practice,
      coalesce(pref.practice_visible, false) as my_practice_visible
    from public.member_profiles as mp
    left join public.member_position_preferences as pref
      on pref.member_id = mp.id
    where mp.id = v_uid
  ),
  scored as (
    select
      cand.id as cand_id,
      cand.pseudo as cand_pseudo,
      cand.age as cand_age,
      cand.city as cand_city,
      public.domvibe_is_match(v_uid, cand.id) as cand_is_match,
      case
        when not me.my_role_visible or me.my_role is null
          or not coalesce(cpref.domination_visible, false)
          or cpref.domination_role is null then null
        else round(
          100.0 * (
            (case
              when (me.my_role = 'dom' and cpref.domination_role = 'soumis')
                or (me.my_role = 'soumis' and cpref.domination_role = 'dom')
                then 40
              when me.my_role = 'switch' and cpref.domination_role = 'switch'
                then 30
              when me.my_role = 'switch' or cpref.domination_role = 'switch'
                then 32
              else 12 end)
            + (case
              when not me.my_position_visible or me.my_position is null
                or not coalesce(cpref.position_visible, false)
                or cpref.sexual_position is null then 0
              when (me.my_position = 'top' and cpref.sexual_position = 'bottom')
                or (me.my_position = 'bottom' and cpref.sexual_position = 'top')
                then 25
              when me.my_position = 'versatile'
                or cpref.sexual_position = 'versatile' then 20
              else 8 end)
            + (case
              when not me.my_practice_visible or me.my_practice is null
                or not coalesce(cpref.practice_visible, false)
                or cpref.sexual_practice is null then 0
              when me.my_practice = cpref.sexual_practice then 15
              when me.my_practice = 'both' or cpref.sexual_practice = 'both'
                then 13
              else 0 end)
            + (case
              when me.desires_visibility <> 'profil'
                or cand.desires_visibility <> 'profil'
                or coalesce(cardinality(me.desires), 0) = 0
                or coalesce(cardinality(cand.desires), 0) = 0 then 0
              else 20.0 * coalesce((
                select count(*) from (
                  select distinct unnest(me.desires) as desire
                  intersect
                  select distinct unnest(cand.desires) as desire
                ) as shared
              ), 0) / nullif(
                cardinality(me.desires) + cardinality(cand.desires) - coalesce((
                  select count(*) from (
                    select distinct unnest(me.desires) as desire
                    intersect
                    select distinct unnest(cand.desires) as desire
                  ) as shared2
                ), 0), 0)
              end)
          ) / (
            40
            + (case when me.my_position_visible and me.my_position is not null
                and coalesce(cpref.position_visible, false)
                and cpref.sexual_position is not null then 25 else 0 end)
            + (case when me.my_practice_visible and me.my_practice is not null
                and coalesce(cpref.practice_visible, false)
                and cpref.sexual_practice is not null then 15 else 0 end)
            + (case when me.desires_visibility = 'profil'
                and cand.desires_visibility = 'profil'
                and coalesce(cardinality(me.desires), 0) > 0
                and coalesce(cardinality(cand.desires), 0) > 0
                then 20 else 0 end)
          )
        )::integer
      end as score,
      array_remove(array[
        case when me.my_role_visible and me.my_role is not null
          and coalesce(cpref.domination_visible, false)
          and cpref.domination_role is not null
          then 'roles' end,
        case when me.my_position_visible and me.my_position is not null
          and coalesce(cpref.position_visible, false)
          and cpref.sexual_position is not null
          then 'positions' end,
        case when me.my_practice_visible and me.my_practice is not null
          and coalesce(cpref.practice_visible, false)
          and cpref.sexual_practice is not null
          then 'practice' end,
        case when me.desires_visibility = 'profil'
          and cand.desires_visibility = 'profil'
          and coalesce(cardinality(me.desires), 0) > 0
          and coalesce(cardinality(cand.desires), 0) > 0
          then 'desires' end
      ], null) as reason_codes
    from me
    join public.member_profiles as cand
      on cand.id <> v_uid and cand.status = 'approved'
    left join public.member_position_preferences as cpref
      on cpref.member_id = cand.id
    where not public.domvibe_blocked_between(v_uid, cand.id)
      and not exists (
        select 1 from public.member_swipes as sw
        where sw.swiper_id = v_uid and sw.target_id = cand.id
          and sw.action = 'pass'
      )
  )
  select
    scored.cand_id,
    scored.cand_pseudo,
    scored.cand_age,
    scored.cand_city,
    scored.cand_is_match,
    scored.score,
    case
      when scored.score is null then 'discreet'
      when scored.score >= 85 then 'excellent'
      when scored.score >= 70 then 'strong'
      when scored.score >= 50 then 'possible'
      else 'low'
    end,
    scored.reason_codes
  from scored
  order by scored.score desc nulls last,
    scored.cand_is_match desc, scored.cand_pseudo asc
  limit least(greatest(coalesce(p_limit, 30), 1), 50);
end;
$$;

-- ---------------------------------------------------------------------
-- Carte de sécurité et consentement
-- ---------------------------------------------------------------------
create or replace function public.my_safety_card()
returns table (
  hard_limits text, soft_limits text, safe_word text,
  safe_signal text, aftercare text, share_with_matches boolean
)
language plpgsql stable security definer set search_path = ''
as $$
declare v_uid uuid := public.require_approved_member();
begin
  return query
  select coalesce(card.hard_limits, ''), coalesce(card.soft_limits, ''),
    coalesce(card.safe_word, ''), coalesce(card.safe_signal, ''),
    coalesce(card.aftercare, ''),
    coalesce(card.share_with_matches, false)
  from public.member_profiles as mp
  left join public.member_safety_cards as card on card.member_id = mp.id
  where mp.id = v_uid;
end;
$$;

create or replace function public.set_my_safety_card(
  p_hard_limits text default '',
  p_soft_limits text default '',
  p_safe_word text default '',
  p_safe_signal text default '',
  p_aftercare text default '',
  p_share_with_matches boolean default false
)
returns boolean
language plpgsql security definer set search_path = ''
as $$
declare v_uid uuid := public.require_approved_member();
begin
  if char_length(coalesce(p_hard_limits, '')) > 800
     or char_length(coalesce(p_soft_limits, '')) > 800
     or char_length(coalesce(p_safe_word, '')) > 60
     or char_length(coalesce(p_safe_signal, '')) > 160
     or char_length(coalesce(p_aftercare, '')) > 500 then
    raise exception 'Carte de sécurité trop longue' using errcode = '22023';
  end if;
  insert into public.member_safety_cards as card (
    member_id, hard_limits, soft_limits, safe_word, safe_signal,
    aftercare, share_with_matches, updated_at
  ) values (
    v_uid, trim(coalesce(p_hard_limits, '')),
    trim(coalesce(p_soft_limits, '')), trim(coalesce(p_safe_word, '')),
    trim(coalesce(p_safe_signal, '')), trim(coalesce(p_aftercare, '')),
    coalesce(p_share_with_matches, false), now()
  )
  on conflict (member_id) do update set
    hard_limits = excluded.hard_limits,
    soft_limits = excluded.soft_limits,
    safe_word = excluded.safe_word,
    safe_signal = excluded.safe_signal,
    aftercare = excluded.aftercare,
    share_with_matches = excluded.share_with_matches,
    updated_at = now();
  return true;
end;
$$;

create or replace function public.list_match_safety_cards()
returns table (
  profile_id uuid, pseudo text, hard_limits text, soft_limits text,
  safe_word text, safe_signal text, aftercare text,
  my_limits_read boolean, my_safe_word_agreed boolean,
  my_checkin_agreed boolean, their_limits_read boolean,
  their_safe_word_agreed boolean, their_checkin_agreed boolean
)
language plpgsql stable security definer set search_path = ''
as $$
declare v_uid uuid := public.require_approved_member();
begin
  return query
  select
    other.id, other.pseudo,
    case when coalesce(card.share_with_matches, false)
      then coalesce(card.hard_limits, '') else '' end,
    case when coalesce(card.share_with_matches, false)
      then coalesce(card.soft_limits, '') else '' end,
    case when coalesce(card.share_with_matches, false)
      then coalesce(card.safe_word, '') else '' end,
    case when coalesce(card.share_with_matches, false)
      then coalesce(card.safe_signal, '') else '' end,
    case when coalesce(card.share_with_matches, false)
      then coalesce(card.aftercare, '') else '' end,
    coalesce(mine.limits_read, false),
    coalesce(mine.safe_word_agreed, false),
    coalesce(mine.checkin_agreed, false),
    coalesce(theirs.limits_read, false),
    coalesce(theirs.safe_word_agreed, false),
    coalesce(theirs.checkin_agreed, false)
  from public.member_matches as mm
  join public.member_profiles as other
    on other.id = case when mm.user_low_id = v_uid
      then mm.user_high_id else mm.user_low_id end
    and other.status = 'approved'
  left join public.member_safety_cards as card
    on card.member_id = other.id
  left join public.safety_acknowledgements as mine
    on mine.actor_id = v_uid and mine.target_id = other.id
  left join public.safety_acknowledgements as theirs
    on theirs.actor_id = other.id and theirs.target_id = v_uid
  where (mm.user_low_id = v_uid or mm.user_high_id = v_uid)
    and not public.domvibe_blocked_between(v_uid, other.id)
  order by other.pseudo asc
  limit 100;
end;
$$;

create or replace function public.set_safety_acknowledgement(
  p_target_id uuid,
  p_limits_read boolean default false,
  p_safe_word_agreed boolean default false,
  p_checkin_agreed boolean default false
)
returns boolean
language plpgsql security definer set search_path = ''
as $$
declare v_uid uuid := public.require_approved_member();
begin
  if p_target_id is null or p_target_id = v_uid
     or not public.domvibe_is_match(v_uid, p_target_id)
     or public.domvibe_blocked_between(v_uid, p_target_id) then
    raise exception 'Confirmation réservée à un match réciproque'
      using errcode = '42501';
  end if;
  insert into public.safety_acknowledgements as ack (
    actor_id, target_id, limits_read, safe_word_agreed,
    checkin_agreed, updated_at
  ) values (
    v_uid, p_target_id, coalesce(p_limits_read, false),
    coalesce(p_safe_word_agreed, false),
    coalesce(p_checkin_agreed, false), now()
  )
  on conflict (actor_id, target_id) do update set
    limits_read = excluded.limits_read,
    safe_word_agreed = excluded.safe_word_agreed,
    checkin_agreed = excluded.checkin_agreed,
    updated_at = now();
  return true;
end;
$$;

-- ---------------------------------------------------------------------
-- Check-ins
-- ---------------------------------------------------------------------
create or replace function public.create_safety_checkin(
  p_title text,
  p_place_label text,
  p_starts_at timestamptz,
  p_expected_end_at timestamptz,
  p_match_id uuid default null,
  p_share_with_match boolean default false,
  p_note text default ''
)
returns table (checkin_id uuid, checkin_status text)
language plpgsql security definer set search_path = ''
as $$
declare
  v_uid uuid := public.require_approved_member();
  v_id uuid;
begin
  if char_length(trim(coalesce(p_title, ''))) not between 2 and 80 then
    raise exception 'Titre de check-in de 2 à 80 caractères'
      using errcode = '22023';
  end if;
  if p_starts_at is null or p_expected_end_at is null
     or p_expected_end_at <= p_starts_at
     or p_expected_end_at > p_starts_at + interval '24 hours' then
    raise exception 'Heures de check-in invalides (maximum 24 heures)'
      using errcode = '22023';
  end if;
  if p_starts_at < now() - interval '1 day'
     or p_starts_at > now() + interval '90 days' then
    raise exception 'Date de check-in trop éloignée' using errcode = '22023';
  end if;
  if char_length(coalesce(p_place_label, '')) > 100
     or char_length(coalesce(p_note, '')) > 500 then
    raise exception 'Check-in trop long' using errcode = '22023';
  end if;
  if p_match_id is not null
     and (not public.domvibe_is_match(v_uid, p_match_id)
       or public.domvibe_blocked_between(v_uid, p_match_id)) then
    raise exception 'Check-in partageable seulement avec un match'
      using errcode = '42501';
  end if;
  if coalesce(p_share_with_match, false) and p_match_id is null then
    raise exception 'Choisis un match pour partager le check-in'
      using errcode = '22023';
  end if;
  if (select count(*) from public.safety_checkins as ci
      where ci.owner_id = v_uid
        and ci.created_at > now() - interval '24 hours') >= 10 then
    raise exception 'Plusieurs check-ins créés récemment. Réessaie plus tard.'
      using errcode = '54000';
  end if;
  insert into public.safety_checkins as ci (
    owner_id, match_id, title, place_label, starts_at,
    expected_end_at, note, share_with_match
  ) values (
    v_uid, p_match_id, trim(p_title), trim(coalesce(p_place_label, '')),
    p_starts_at, p_expected_end_at, trim(coalesce(p_note, '')),
    coalesce(p_share_with_match, false)
  ) returning ci.id into v_id;
  return query select v_id, 'planned'::text;
end;
$$;

create or replace function public.list_safety_checkins()
returns table (
  checkin_id uuid, owner_id uuid, owner_pseudo text,
  match_id uuid, match_pseudo text, title text, place_label text,
  starts_at timestamptz, expected_end_at timestamptz, note text,
  share_with_match boolean, checkin_status text, is_mine boolean,
  is_overdue boolean
)
language plpgsql stable security definer set search_path = ''
as $$
declare v_uid uuid := public.require_approved_member();
begin
  return query
  select ci.id, ci.owner_id, owner.pseudo, ci.match_id,
    coalesce(match_profile.pseudo, ''), ci.title, ci.place_label,
    ci.starts_at, ci.expected_end_at, ci.note, ci.share_with_match,
    ci.status, ci.owner_id = v_uid,
    ci.status in ('planned','active') and ci.expected_end_at < now()
  from public.safety_checkins as ci
  join public.member_profiles as owner on owner.id = ci.owner_id
  left join public.member_profiles as match_profile
    on match_profile.id = ci.match_id
  where (
      ci.owner_id = v_uid
      or (ci.match_id = v_uid and ci.share_with_match
        and public.domvibe_is_match(ci.owner_id, v_uid))
    )
    and not public.domvibe_blocked_between(v_uid, ci.owner_id)
    and ci.starts_at > now() - interval '30 days'
  order by ci.starts_at asc
  limit 100;
end;
$$;

create or replace function public.update_safety_checkin_status(
  p_checkin_id uuid, p_status text
)
returns boolean
language plpgsql security definer set search_path = ''
as $$
declare v_uid uuid := public.require_approved_member();
begin
  if p_status not in ('planned','active','completed','cancelled') then
    raise exception 'Statut de check-in invalide' using errcode = '22023';
  end if;
  update public.safety_checkins as ci
  set status = p_status,
      completed_at = case when p_status = 'completed' then now() else null end,
      updated_at = now()
  where ci.id = p_checkin_id and ci.owner_id = v_uid;
  if not found then
    raise exception 'Check-in introuvable' using errcode = '22023';
  end if;
  return true;
end;
$$;

-- ---------------------------------------------------------------------
-- Événements
-- ---------------------------------------------------------------------
create or replace function public.list_domvibe_events(
  p_limit integer default 50
)
returns table (
  event_id uuid, organizer_id uuid, organizer_pseudo text,
  title text, description text, category text, city text,
  neighborhood text, venue_label text, exact_address text,
  starts_at timestamptz, ends_at timestamptz,
  capacity integer, going_count bigint, places_left integer,
  rules_text text, event_status text, is_mine boolean, my_rsvp text,
  pending_count bigint, organizer_photo_path text
)
language plpgsql stable security definer set search_path = ''
as $$
declare v_uid uuid := public.require_approved_member();
begin
  return query
  select ev.id, ev.organizer_id, organizer.pseudo, ev.title,
    ev.description, ev.category, ev.city, ev.neighborhood,
    ev.venue_label,
    case when ev.organizer_id = v_uid or exists (
      select 1 from public.domvibe_event_rsvps as mine
      where mine.event_id = ev.id and mine.member_id = v_uid
        and mine.status in ('approved','going')
    ) then ev.exact_address else '' end,
    ev.starts_at, ev.ends_at, ev.capacity,
    (select count(*) from public.domvibe_event_rsvps as rsvp
      where rsvp.event_id = ev.id and rsvp.status in ('approved','going')),
    greatest(ev.capacity - (
      select count(*)::integer from public.domvibe_event_rsvps as rsvp2
      where rsvp2.event_id = ev.id
        and rsvp2.status in ('approved','going')), 0),
    ev.rules_text, ev.status, ev.organizer_id = v_uid,
    (select rsvp3.status from public.domvibe_event_rsvps as rsvp3
      where rsvp3.event_id = ev.id and rsvp3.member_id = v_uid),
    case when ev.organizer_id = v_uid then (
      select count(*) from public.domvibe_event_rsvps as pending_rsvp
      where pending_rsvp.event_id = ev.id
        and pending_rsvp.status = 'pending')
    else 0::bigint end,
    (select media.storage_path from public.member_media as media
      where media.owner_id = ev.organizer_id
        and media.media_type = 'photo' and media.visibility = 'public'
        and media.status = 'approved'
      order by media.created_at asc limit 1)
  from public.domvibe_events as ev
  join public.member_profiles as organizer
    on organizer.id = ev.organizer_id and organizer.status = 'approved'
  where (
      (ev.status = 'approved' and ev.ends_at > now())
      or ev.organizer_id = v_uid
    )
    and not public.domvibe_blocked_between(v_uid, ev.organizer_id)
  order by ev.starts_at asc
  limit least(greatest(coalesce(p_limit, 50), 1), 100);
end;
$$;

drop function if exists public.propose_domvibe_event(
  text,text,text,text,text,timestamptz,timestamptz,integer,text);
create or replace function public.propose_domvibe_event(
  p_title text,
  p_description text,
  p_category text,
  p_city text,
  p_neighborhood text,
  p_venue_label text,
  p_exact_address text,
  p_starts_at timestamptz,
  p_ends_at timestamptz,
  p_capacity integer default 30,
  p_rules_text text default ''
)
returns table (event_id uuid, event_status text)
language plpgsql security definer set search_path = ''
as $$
declare
  v_uid uuid := public.require_approved_member();
  v_id uuid;
  v_all_text text := lower(coalesce(p_title, '') || ' '
    || coalesce(p_description, '') || ' ' || coalesce(p_rules_text, ''));
begin
  if not public.is_premium_member(v_uid)
     and public.current_team_role() is null then
    raise exception 'Seuls les membres VIP/Premium peuvent organiser une soirée'
      using errcode = '42501';
  end if;
  if not public.domvibe_has_approved_public_photo(v_uid) then
    raise exception 'Photo publique approuvée obligatoire pour organiser : visage visible, aucune nudité'
      using errcode = '42501';
  end if;
  if char_length(trim(coalesce(p_title, ''))) not between 3 and 90
     or char_length(trim(coalesce(p_city, ''))) not between 2 and 80
     or char_length(trim(coalesce(p_exact_address, ''))) not between 5 and 240 then
    raise exception 'Titre, ville ou adresse exacte invalide'
      using errcode = '22023';
  end if;
  if coalesce(p_category, 'soiree') not in
      ('rencontre','atelier','soiree','communaute','premium','autre') then
    raise exception 'Catégorie invalide' using errcode = '22023';
  end if;
  if p_starts_at is null or p_ends_at is null
     or p_starts_at <= now() + interval '1 hour'
     or p_starts_at > now() + interval '180 days'
     or p_ends_at <= p_starts_at
     or p_ends_at > p_starts_at + interval '24 hours' then
    raise exception 'Date ou heures de début/fin invalides'
      using errcode = '22023';
  end if;
  if coalesce(p_capacity, 30) not between 2 and 500
     or char_length(coalesce(p_description, '')) > 1200
     or char_length(coalesce(p_neighborhood, '')) > 100
     or char_length(coalesce(p_venue_label, '')) > 100
     or char_length(coalesce(p_rules_text, '')) > 800 then
    raise exception 'Événement trop long ou capacité invalide'
      using errcode = '22023';
  end if;
  if v_all_text ~ '(escorte|escort|prostitution|service sexuel payant|paid sex|money for sex|payer pour du sexe|tarif sexuel)' then
    raise exception 'Aucune prostitution, escorte ni paiement pour services sexuels ne sera accepté'
      using errcode = '22023';
  end if;
  if (select count(*) from public.domvibe_events as ev
      where ev.organizer_id = v_uid
        and ev.created_at > now() - interval '7 days') >= 3 then
    raise exception 'Plusieurs soirées proposées récemment. Réessaie plus tard.'
      using errcode = '54000';
  end if;
  insert into public.domvibe_events as ev (
    organizer_id, title, description, category, city, neighborhood,
    venue_label, exact_address, starts_at, ends_at, capacity, rules_text
  ) values (
    v_uid, trim(p_title), trim(coalesce(p_description, '')),
    coalesce(p_category, 'soiree'), trim(p_city),
    trim(coalesce(p_neighborhood, '')),
    trim(coalesce(p_venue_label, '')), trim(p_exact_address),
    p_starts_at, p_ends_at, coalesce(p_capacity, 30),
    trim(coalesce(p_rules_text, ''))
  ) returning ev.id into v_id;
  return query select v_id, 'pending'::text;
end;
$$;

create or replace function public.set_domvibe_event_rsvp(
  p_event_id uuid, p_going boolean default true
)
returns text
language plpgsql security definer set search_path = ''
as $$
declare
  v_uid uuid := public.require_approved_member();
  v_organizer uuid;
  v_current text;
begin
  if coalesce(p_going, true)
     and not public.domvibe_has_approved_public_photo(v_uid) then
    raise exception 'Photo publique approuvée obligatoire pour t’inscrire : visage visible, aucune nudité'
      using errcode = '42501';
  end if;
  select ev.organizer_id into v_organizer
  from public.domvibe_events as ev
  where ev.id = p_event_id and ev.status = 'approved'
    and ev.ends_at > now()
  for update;
  if v_organizer is null then
    raise exception 'Événement introuvable ou terminé' using errcode = '22023';
  end if;
  if v_organizer = v_uid then
    raise exception 'Tu es l’organisateur de cette soirée' using errcode = '22023';
  end if;
  if public.domvibe_blocked_between(v_uid, v_organizer) then
    raise exception 'Événement indisponible' using errcode = '42501';
  end if;
  select rsvp.status into v_current
  from public.domvibe_event_rsvps as rsvp
  where rsvp.event_id = p_event_id and rsvp.member_id = v_uid;
  if coalesce(p_going, true) then
    if v_current in ('approved','going') then
      return v_current;
    end if;
    insert into public.domvibe_event_rsvps as rsvp
      (event_id, member_id, status, updated_at)
    values (p_event_id, v_uid, 'pending', now())
    on conflict (event_id, member_id) do update
      set status = 'pending', updated_at = now();
    return 'pending';
  else
    insert into public.domvibe_event_rsvps as rsvp
      (event_id, member_id, status, updated_at)
    values (p_event_id, v_uid, 'cancelled', now())
    on conflict (event_id, member_id) do update
      set status = 'cancelled', updated_at = now();
    return 'cancelled';
  end if;
end;
$$;

create or replace function public.list_my_event_registrations(
  p_event_id uuid
)
returns table (
  member_id uuid, pseudo text, age integer, city text,
  rsvp_status text, created_at timestamptz, public_photo_path text
)
language plpgsql stable security definer set search_path = ''
as $$
declare v_uid uuid := public.require_approved_member();
begin
  if not exists (
    select 1 from public.domvibe_events as ev
    where ev.id = p_event_id and ev.organizer_id = v_uid
  ) and public.current_team_role() is null then
    raise exception 'Réservé à l’organisateur' using errcode = '42501';
  end if;
  return query
  select rsvp.member_id, mp.pseudo, mp.age, mp.city,
    rsvp.status, rsvp.created_at,
    (select media.storage_path from public.member_media as media
      where media.owner_id = rsvp.member_id
        and media.media_type = 'photo' and media.visibility = 'public'
        and media.status = 'approved'
      order by media.created_at asc limit 1)
  from public.domvibe_event_rsvps as rsvp
  join public.member_profiles as mp
    on mp.id = rsvp.member_id and mp.status = 'approved'
  where rsvp.event_id = p_event_id
    and rsvp.status in ('pending','approved','going','rejected')
    and not public.domvibe_blocked_between(v_uid, rsvp.member_id)
  order by case rsvp.status when 'pending' then 0 else 1 end,
    rsvp.created_at asc
  limit 500;
end;
$$;

create or replace function public.review_domvibe_event_registration(
  p_event_id uuid, p_member_id uuid, p_decision text
)
returns boolean
language plpgsql security definer set search_path = ''
as $$
declare
  v_uid uuid := public.require_approved_member();
  v_capacity integer;
  v_approved bigint;
begin
  if p_decision not in ('approved','rejected') then
    raise exception 'Décision invalide' using errcode = '22023';
  end if;
  select ev.capacity into v_capacity
  from public.domvibe_events as ev
  where ev.id = p_event_id and ev.organizer_id = v_uid
    and ev.status = 'approved' and ev.ends_at > now()
  for update;
  if v_capacity is null and public.current_team_role() is null then
    raise exception 'Réservé à l’organisateur' using errcode = '42501';
  end if;
  if v_capacity is null then
    select ev.capacity into v_capacity
    from public.domvibe_events as ev where ev.id = p_event_id;
  end if;
  if p_decision = 'approved'
     and not public.domvibe_has_approved_public_photo(p_member_id) then
    raise exception 'Invité sans photo publique approuvée : approbation impossible'
      using errcode = '42501';
  end if;
  if p_decision = 'approved' then
    select count(*) into v_approved
    from public.domvibe_event_rsvps as rsvp
    where rsvp.event_id = p_event_id
      and rsvp.status in ('approved','going')
      and rsvp.member_id <> p_member_id;
    if v_approved >= v_capacity then
      raise exception 'Capacité atteinte' using errcode = '54000';
    end if;
  end if;
  update public.domvibe_event_rsvps as rsvp
  set status = p_decision, updated_at = now()
  where rsvp.event_id = p_event_id and rsvp.member_id = p_member_id
    and rsvp.status in ('pending','approved','going','rejected');
  if not found then
    raise exception 'Inscription introuvable' using errcode = '22023';
  end if;
  return true;
end;
$$;

create or replace function public.cancel_my_domvibe_event(
  p_event_id uuid
)
returns boolean
language plpgsql security definer set search_path = ''
as $$
declare v_uid uuid := public.require_approved_member();
begin
  update public.domvibe_events as ev
  set status = 'cancelled', updated_at = now()
  where ev.id = p_event_id and ev.organizer_id = v_uid
    and ev.status in ('pending','approved','hidden');
  if not found then
    raise exception 'Événement introuvable' using errcode = '22023';
  end if;
  return true;
end;
$$;

create or replace function public.report_domvibe_event(
  p_event_id uuid, p_reason text, p_detail text default ''
)
returns boolean
language plpgsql security definer set search_path = ''
as $$
declare
  v_uid uuid := public.require_approved_member();
  v_organizer uuid;
begin
  if p_reason not in ('faux-profil','harcelement','media-interdit',
      'mineur-soupconne','prostitution-escorte','spam-arnaque','autre') then
    raise exception 'Choisis une raison de signalement' using errcode = '22023';
  end if;
  select ev.organizer_id into v_organizer
  from public.domvibe_events as ev where ev.id = p_event_id;
  if v_organizer is null or v_organizer = v_uid then
    raise exception 'Tu ne peux pas signaler ton propre événement'
      using errcode = '22023';
  end if;
  if (select count(*) from public.domvibe_event_reports as rep
      where rep.reporter_id = v_uid
        and rep.created_at > now() - interval '24 hours') >= 10 then
    raise exception 'Plusieurs signalements envoyés récemment. Réessaie plus tard.'
      using errcode = '54000';
  end if;
  insert into public.domvibe_event_reports as rep
    (reporter_id, event_id, reason, detail)
  values (v_uid, p_event_id, p_reason, left(coalesce(p_detail, ''), 500));
  if p_reason = 'prostitution-escorte' then
    update public.domvibe_events as ev
    set status = 'hidden', updated_at = now()
    where ev.id = p_event_id and ev.status = 'approved';
  end if;
  return true;
end;
$$;

-- ---------------------------------------------------------------------
-- Défis / badges
-- ---------------------------------------------------------------------
create or replace function public.domvibe_challenge_done(
  p_member_id uuid, p_code text
)
returns boolean
language plpgsql stable security definer set search_path = ''
as $$
begin
  return case p_code
    when 'safety_card' then exists (
      select 1 from public.member_safety_cards as card
      where card.member_id = p_member_id
        and trim(card.hard_limits) <> '' and trim(card.safe_word) <> '')
    when 'consent_ack' then exists (
      select 1 from public.safety_acknowledgements as ack
      where ack.actor_id = p_member_id and ack.limits_read
        and ack.safe_word_agreed and ack.checkin_agreed)
    when 'checkin_done' then exists (
      select 1 from public.safety_checkins as ci
      where ci.owner_id = p_member_id and ci.status = 'completed')
    when 'role_visible' then exists (
      select 1 from public.member_position_preferences as pref
      where pref.member_id = p_member_id and pref.domination_visible
        and pref.domination_role is not null)
    when 'first_match' then exists (
      select 1 from public.member_matches as mm
      where mm.user_low_id = p_member_id or mm.user_high_id = p_member_id)
    when 'group_member' then exists (
      select 1 from public.group_members as gm
      where gm.member_id = p_member_id and gm.status = 'active')
    when 'social_post' then exists (
      select 1 from public.social_posts as post
      where post.author_id = p_member_id and post.status = 'approved')
    when 'event_rsvp' then exists (
      select 1 from public.domvibe_event_rsvps as rsvp
      join public.domvibe_events as ev on ev.id = rsvp.event_id
      where rsvp.member_id = p_member_id and rsvp.status in ('approved','going')
        and ev.status = 'approved')
    when 'event_host' then exists (
      select 1 from public.domvibe_events as ev
      where ev.organizer_id = p_member_id and ev.status = 'approved')
    else false
  end;
end;
$$;
revoke all on function public.domvibe_challenge_done(uuid, text)
  from public, anon, authenticated;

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

create or replace function public.set_my_badge_visibility(
  p_visible boolean default false
)
returns boolean
language plpgsql security definer set search_path = ''
as $$
declare v_uid uuid := public.require_approved_member();
begin
  insert into public.member_badge_visibility as visibility
    (member_id, badges_visible, updated_at)
  values (v_uid, coalesce(p_visible, false), now())
  on conflict (member_id) do update
    set badges_visible = excluded.badges_visible, updated_at = now();
  return coalesce(p_visible, false);
end;
$$;

create or replace function public.domvibe_badges_for_members(
  p_member_ids uuid[]
)
returns table (
  member_id uuid, challenge_code text, icon text,
  title_fr text, title_en text, points integer
)
language plpgsql stable security definer set search_path = ''
as $$
#variable_conflict use_column
declare v_uid uuid := public.require_approved_member();
begin
  return query
  select badge.member_id, challenge.code, challenge.icon,
    challenge.title_fr, challenge.title_en, challenge.points
  from public.member_badges as badge
  join public.domvibe_challenges as challenge
    on challenge.code = badge.challenge_code and challenge.active
  join public.member_badge_visibility as visibility
    on visibility.member_id = badge.member_id
    and visibility.badges_visible
  join public.member_profiles as mp
    on mp.id = badge.member_id and mp.status = 'approved'
  where badge.member_id = any(coalesce(p_member_ids, '{}'::uuid[]))
    and not public.domvibe_blocked_between(v_uid, badge.member_id)
  order by badge.member_id, challenge.sort_order
  limit 200;
end;
$$;

-- ---------------------------------------------------------------------
-- Admin événements
-- ---------------------------------------------------------------------
create or replace function public.admin_list_pending_domvibe_events(
  p_limit integer default 50
)
returns table (
  event_id uuid, organizer_id uuid, organizer_pseudo text,
  title text, description text, category text, city text,
  neighborhood text, venue_label text, exact_address text,
  starts_at timestamptz, ends_at timestamptz,
  capacity integer, rules_text text, event_status text,
  created_at timestamptz
)
language plpgsql stable security definer set search_path = ''
as $$
begin
  perform public.require_team_role();
  return query
  select ev.id, ev.organizer_id, organizer.pseudo, ev.title,
    ev.description, ev.category, ev.city, ev.neighborhood,
    ev.venue_label, ev.exact_address,
    ev.starts_at, ev.ends_at, ev.capacity, ev.rules_text,
    ev.status, ev.created_at
  from public.domvibe_events as ev
  join public.member_profiles as organizer on organizer.id = ev.organizer_id
  where ev.status in ('pending','hidden')
  order by ev.created_at asc
  limit least(greatest(coalesce(p_limit, 50), 1), 100);
end;
$$;

create or replace function public.admin_review_domvibe_event(
  p_event_id uuid, p_decision text, p_note text default ''
)
returns boolean
language plpgsql security definer set search_path = ''
as $$
declare
  v_role text := public.require_team_role();
  v_pseudo text;
begin
  if p_decision not in ('approved','rejected','hidden','cancelled') then
    raise exception 'Décision invalide' using errcode = '22023';
  end if;
  select organizer.pseudo into v_pseudo
  from public.domvibe_events as ev
  join public.member_profiles as organizer on organizer.id = ev.organizer_id
  where ev.id = p_event_id;
  if v_pseudo is null then
    raise exception 'Événement introuvable' using errcode = '22023';
  end if;
  update public.domvibe_events as ev
  set status = p_decision, reviewed_by = auth.uid(),
      reviewed_at = now(), updated_at = now()
  where ev.id = p_event_id;
  perform public.write_moderation_log(v_role, 'event_' || p_decision,
    'event', p_event_id, v_pseudo, left(coalesce(p_note, ''), 500));
  return true;
end;
$$;

create or replace function public.admin_list_domvibe_event_reports(
  p_limit integer default 50
)
returns table (
  report_id uuid, reason text, detail text, event_id uuid,
  event_title text, organizer_id uuid, organizer_pseudo text,
  created_at timestamptz
)
language plpgsql stable security definer set search_path = ''
as $$
begin
  perform public.require_team_role();
  return query
  select rep.id, rep.reason, rep.detail, ev.id, ev.title,
    ev.organizer_id, organizer.pseudo, rep.created_at
  from public.domvibe_event_reports as rep
  join public.domvibe_events as ev on ev.id = rep.event_id
  join public.member_profiles as organizer on organizer.id = ev.organizer_id
  where rep.status = 'open'
  order by rep.created_at asc
  limit least(greatest(coalesce(p_limit, 50), 1), 100);
end;
$$;

create or replace function public.admin_review_domvibe_event_report(
  p_report_id uuid, p_decision text, p_note text default ''
)
returns boolean
language plpgsql security definer set search_path = ''
as $$
declare v_role text := public.require_team_role();
begin
  if p_decision not in ('resolved','dismissed') then
    raise exception 'Décision invalide' using errcode = '22023';
  end if;
  update public.domvibe_event_reports as rep
  set status = p_decision, reviewed_by = auth.uid(), reviewed_at = now()
  where rep.id = p_report_id and rep.status = 'open';
  if not found then
    raise exception 'Signalement introuvable' using errcode = '22023';
  end if;
  perform public.write_moderation_log(v_role,
    'event_report_' || p_decision, 'event_report', p_report_id, '',
    left(coalesce(p_note, ''), 500));
  return true;
end;
$$;

-- ---------------------------------------------------------------------
-- Droits RPC : membres connectés seulement, helpers internes privés
-- ---------------------------------------------------------------------
revoke all on function public.phase12_ready() from public, anon;
revoke all on function public.my_domvibe_event_eligibility() from public, anon;
revoke all on function public.list_domvibe_compatibility(integer) from public, anon;
revoke all on function public.my_safety_card() from public, anon;
revoke all on function public.set_my_safety_card(text,text,text,text,text,boolean) from public, anon;
revoke all on function public.list_match_safety_cards() from public, anon;
revoke all on function public.set_safety_acknowledgement(uuid,boolean,boolean,boolean) from public, anon;
revoke all on function public.create_safety_checkin(text,text,timestamptz,timestamptz,uuid,boolean,text) from public, anon;
revoke all on function public.list_safety_checkins() from public, anon;
revoke all on function public.update_safety_checkin_status(uuid,text) from public, anon;
revoke all on function public.list_domvibe_events(integer) from public, anon;
revoke all on function public.propose_domvibe_event(text,text,text,text,text,text,text,timestamptz,timestamptz,integer,text) from public, anon;
revoke all on function public.set_domvibe_event_rsvp(uuid,boolean) from public, anon;
revoke all on function public.report_domvibe_event(uuid,text,text) from public, anon;
revoke all on function public.list_my_event_registrations(uuid) from public, anon;
revoke all on function public.review_domvibe_event_registration(uuid,uuid,text) from public, anon;
revoke all on function public.cancel_my_domvibe_event(uuid) from public, anon;
revoke all on function public.refresh_my_domvibe_badges() from public, anon;
revoke all on function public.set_my_badge_visibility(boolean) from public, anon;
revoke all on function public.domvibe_badges_for_members(uuid[]) from public, anon;
revoke all on function public.admin_list_pending_domvibe_events(integer) from public, anon;
revoke all on function public.admin_review_domvibe_event(uuid,text,text) from public, anon;
revoke all on function public.admin_list_domvibe_event_reports(integer) from public, anon;
revoke all on function public.admin_review_domvibe_event_report(uuid,text,text) from public, anon;

grant execute on function public.phase12_ready() to authenticated;
grant execute on function public.my_domvibe_event_eligibility() to authenticated;
grant execute on function public.list_domvibe_compatibility(integer) to authenticated;
grant execute on function public.my_safety_card() to authenticated;
grant execute on function public.set_my_safety_card(text,text,text,text,text,boolean) to authenticated;
grant execute on function public.list_match_safety_cards() to authenticated;
grant execute on function public.set_safety_acknowledgement(uuid,boolean,boolean,boolean) to authenticated;
grant execute on function public.create_safety_checkin(text,text,timestamptz,timestamptz,uuid,boolean,text) to authenticated;
grant execute on function public.list_safety_checkins() to authenticated;
grant execute on function public.update_safety_checkin_status(uuid,text) to authenticated;
grant execute on function public.list_domvibe_events(integer) to authenticated;
grant execute on function public.propose_domvibe_event(text,text,text,text,text,text,text,timestamptz,timestamptz,integer,text) to authenticated;
grant execute on function public.set_domvibe_event_rsvp(uuid,boolean) to authenticated;
grant execute on function public.report_domvibe_event(uuid,text,text) to authenticated;
grant execute on function public.list_my_event_registrations(uuid) to authenticated;
grant execute on function public.review_domvibe_event_registration(uuid,uuid,text) to authenticated;
grant execute on function public.cancel_my_domvibe_event(uuid) to authenticated;
grant execute on function public.refresh_my_domvibe_badges() to authenticated;
grant execute on function public.set_my_badge_visibility(boolean) to authenticated;
grant execute on function public.domvibe_badges_for_members(uuid[]) to authenticated;
grant execute on function public.admin_list_pending_domvibe_events(integer) to authenticated;
grant execute on function public.admin_review_domvibe_event(uuid,text,text) to authenticated;
grant execute on function public.admin_list_domvibe_event_reports(integer) to authenticated;
grant execute on function public.admin_review_domvibe_event_report(uuid,text,text) to authenticated;

select 'DomVibe phase 12 differenciation prete' as resultat;
