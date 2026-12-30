-- DomVibe / Envies secrètes — Correction : défis / badges (42702)
-- À exécuter dans une NOUVELLE requête du SQL Editor du projet
-- Supabase Envies-secretes, après phase12-differenciation-domvibe.sql.
--
-- Pourquoi : refresh_my_domvibe_badges() retourne une colonne nommée
-- challenge_code (paramètre OUT de RETURNS TABLE) et utilisait aussi
-- « on conflict (member_id, challenge_code) ». PostgreSQL ne pouvait
-- pas décider si challenge_code désignait le paramètre OUT ou la
-- colonne de member_badges : erreur 42702 « column reference
-- "challenge_code" is ambiguous » dès l'ouverture de l'onglet Défis.
--
-- Correction : #variable_conflict use_column dans les deux RPC qui
-- retournent member_id / challenge_code, cible ON CONFLICT sans noms de colonnes
-- (« on conflict do nothing »), et toutes les colonnes déjà qualifiées par alias.
-- Script autonome et idempotent (create or replace) : relançable
-- sans danger, aucune donnée modifiée, aucun courriel retourné.

do $$
begin
  if to_regclass('public.domvibe_challenges') is null
     or to_regclass('public.member_badges') is null
     or to_regclass('public.member_badge_visibility') is null then
    raise exception 'Tables des defis introuvables : executer d''abord phase12-differenciation-domvibe.sql';
  end if;
end
$$;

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

create or replace function public.refresh_my_domvibe_badges()
returns table (
  challenge_code text, icon text, title_fr text, title_en text,
  description_fr text, description_en text, points integer,
  is_done boolean, earned_at timestamptz, badges_visible boolean,
  total_points integer
)
language plpgsql security definer set search_path = ''
as $$
#variable_conflict use_column
declare v_uid uuid := public.require_approved_member();
begin
  insert into public.member_badges as badge (member_id, challenge_code)
  select v_uid, challenge.code
  from public.domvibe_challenges as challenge
  where challenge.active
    and public.domvibe_challenge_done(v_uid, challenge.code)
  on conflict do nothing;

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
    ), 0)
  from public.domvibe_challenges as challenge
  left join public.member_badges as badge
    on badge.member_id = v_uid and badge.challenge_code = challenge.code
  left join public.member_badge_visibility as visibility
    on visibility.member_id = v_uid
  where challenge.active
  order by challenge.sort_order asc, challenge.code asc;
end;
$$;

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

revoke all on function public.domvibe_challenge_done(uuid, text)
  from public, anon, authenticated;
revoke all on function public.refresh_my_domvibe_badges() from public, anon;
revoke all on function public.set_my_badge_visibility(boolean) from public, anon;
revoke all on function public.domvibe_badges_for_members(uuid[]) from public, anon;

grant execute on function public.refresh_my_domvibe_badges() to authenticated;
grant execute on function public.set_my_badge_visibility(boolean) to authenticated;
grant execute on function public.domvibe_badges_for_members(uuid[]) to authenticated;

select 'DomVibe correction defis prete' as resultat;
