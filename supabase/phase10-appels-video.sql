-- Envies secrètes — Phase 10 : appels caméra VIP/Premium (WebRTC 1-à-1)
-- À exécuter dans une NOUVELLE requête du SQL Editor Supabase, après les
-- phases 1 à 9. Idempotent.
-- Résultat attendu : « Envies secretes phase 10 appels video prete »
--
-- Règles : appel seulement entre matchs réciproques, seulement si les DEUX
-- membres sont Premium/VIP, consentement explicite de la personne appelée
-- (sonnerie 60 secondes, accepter/refuser), aucun enregistrement par
-- l'application, blocage/signalement disponibles. La signalisation WebRTC
-- (offer/answer/ICE) passe par des lignes éphémères lues par polling,
-- supprimées à la fin de l'appel. Aucun secret dans le navigateur : STUN
-- public seulement, aucun TURN configuré pour le moment — certains réseaux
-- (NAT strict, certains Wi-Fi/4G) empêcheront la connexion directe.
-- Aucun courriel retourné.

create table if not exists public.video_calls (
  id uuid primary key default gen_random_uuid(),
  caller_id uuid not null references public.member_profiles(id) on delete cascade,
  callee_id uuid not null references public.member_profiles(id) on delete cascade,
  status text not null default 'ringing'
    check (status in ('ringing','accepted','declined','ended','expired','cancelled')),
  created_at timestamptz not null default now(),
  answered_at timestamptz,
  ended_at timestamptz,
  expires_at timestamptz not null default (now() + interval '60 seconds'),
  check (caller_id <> callee_id)
);
create index if not exists video_calls_callee_idx
  on public.video_calls (callee_id, status, created_at desc);
create index if not exists video_calls_caller_idx
  on public.video_calls (caller_id, status, created_at desc);

create table if not exists public.call_signals (
  id bigint generated always as identity primary key,
  call_id uuid not null references public.video_calls(id) on delete cascade,
  sender_id uuid not null references public.member_profiles(id) on delete cascade,
  kind text not null check (kind in ('offer','answer','ice')),
  payload jsonb not null check (pg_column_size(payload) <= 16384),
  created_at timestamptz not null default now()
);
create index if not exists call_signals_call_idx
  on public.call_signals (call_id, id asc);

alter table public.video_calls enable row level security;
alter table public.call_signals enable row level security;
revoke all on public.video_calls from public, anon, authenticated;
revoke all on public.call_signals from public, anon, authenticated;

create or replace function public.phase10_ready()
returns boolean language sql stable security definer set search_path = ''
as $$ select true $$;

-- Interne : les deux membres peuvent-ils s'appeler maintenant ?
create or replace function public.can_video_call(p_a uuid, p_b uuid)
returns boolean
language sql stable security definer set search_path = ''
as $$
  select
    exists (select 1 from public.member_profiles as mp
      where mp.id = p_a and mp.status = 'approved')
    and exists (select 1 from public.member_profiles as mp2
      where mp2.id = p_b and mp2.status = 'approved')
    and public.is_premium_member(p_a)
    and public.is_premium_member(p_b)
    and exists (
      select 1 from public.member_matches as mm
      where mm.user_low_id = least(p_a, p_b)
        and mm.user_high_id = greatest(p_a, p_b)
    )
    and not exists (
      select 1 from public.member_blocks as mb
      where (mb.blocker_id = p_a and mb.blocked_id = p_b)
         or (mb.blocker_id = p_b and mb.blocked_id = p_a)
    )
$$;
revoke all on function public.can_video_call(uuid, uuid) from public, anon, authenticated;

create or replace function public.cleanup_video_calls()
returns void
language plpgsql security definer set search_path = ''
as $$
begin
  update public.video_calls as vc
  set status = 'expired', ended_at = now()
  where vc.status = 'ringing' and vc.expires_at < now();
  delete from public.call_signals as cs
  using public.video_calls as vc
  where cs.call_id = vc.id
    and vc.status in ('declined','ended','expired','cancelled')
    and coalesce(vc.ended_at, vc.created_at) < now() - interval '1 hour';
  delete from public.video_calls as vc
  where vc.status in ('declined','ended','expired','cancelled')
    and coalesce(vc.ended_at, vc.created_at) < now() - interval '30 days';
end;
$$;
revoke all on function public.cleanup_video_calls() from public, anon, authenticated;

create or replace function public.start_video_call(p_callee_id uuid)
returns table (call_id uuid, call_status text)
language plpgsql security definer set search_path = ''
as $$
declare v_uid uuid := public.require_approved_member(); v_id uuid;
begin
  perform public.cleanup_video_calls();
  if p_callee_id is null or p_callee_id = v_uid then
    raise exception 'Membre invalide' using errcode = '22023';
  end if;
  if not public.is_premium_member(v_uid) then
    raise exception 'Les appels caméra sont réservés aux membres Premium/VIP.'
      using errcode = '42501';
  end if;
  if not public.is_premium_member(p_callee_id) then
    raise exception 'Cette personne doit aussi être Premium/VIP pour un appel caméra.'
      using errcode = '42501';
  end if;
  if not public.can_video_call(v_uid, p_callee_id) then
    raise exception 'Appel possible seulement avec un match réciproque, sans blocage.'
      using errcode = '42501';
  end if;
  if (select count(*) from public.video_calls as vc
      where vc.caller_id = v_uid and vc.created_at > now() - interval '1 hour') >= 10 then
    raise exception 'Tu as lancé plusieurs appels récemment. Réessaie plus tard.'
      using errcode = '54000';
  end if;
  if exists (
    select 1 from public.video_calls as vc
    where vc.status in ('ringing','accepted')
      and ((vc.caller_id = v_uid and vc.callee_id = p_callee_id)
        or (vc.caller_id = p_callee_id and vc.callee_id = v_uid))
  ) then
    raise exception 'Un appel est déjà en cours avec cette personne.' using errcode = '54000';
  end if;
  insert into public.video_calls as vc (caller_id, callee_id)
  values (v_uid, p_callee_id) returning vc.id into v_id;
  return query select v_id, 'ringing'::text;
end;
$$;

create or replace function public.respond_video_call(p_call_id uuid, p_accept boolean)
returns text
language plpgsql security definer set search_path = ''
as $$
declare v_uid uuid := public.require_approved_member(); v_call public.video_calls%rowtype;
begin
  perform public.cleanup_video_calls();
  select vc.* into v_call from public.video_calls as vc
  where vc.id = p_call_id for update;
  if not found or v_call.callee_id <> v_uid or v_call.status <> 'ringing' then
    raise exception 'Appel introuvable ou déjà terminé' using errcode = '22023';
  end if;
  if coalesce(p_accept, false) then
    if not public.can_video_call(v_call.caller_id, v_call.callee_id) then
      update public.video_calls as vc set status = 'ended', ended_at = now()
      where vc.id = p_call_id;
      raise exception 'Cet appel n''est plus permis (match ou Premium requis des deux côtés).'
        using errcode = '42501';
    end if;
    update public.video_calls as vc
    set status = 'accepted', answered_at = now()
    where vc.id = p_call_id;
    return 'accepted';
  end if;
  update public.video_calls as vc
  set status = 'declined', ended_at = now() where vc.id = p_call_id;
  return 'declined';
end;
$$;

create or replace function public.end_video_call(p_call_id uuid)
returns text
language plpgsql security definer set search_path = ''
as $$
declare v_uid uuid := public.require_approved_member(); v_status text;
begin
  update public.video_calls as vc
  set status = case when vc.status = 'ringing' and vc.caller_id = v_uid
                    then 'cancelled' else 'ended' end,
      ended_at = now()
  where vc.id = p_call_id
    and (vc.caller_id = v_uid or vc.callee_id = v_uid)
    and vc.status in ('ringing','accepted')
  returning vc.status into v_status;
  delete from public.call_signals as cs
  where cs.call_id = p_call_id
    and exists (select 1 from public.video_calls as vc2
      where vc2.id = p_call_id
        and (vc2.caller_id = v_uid or vc2.callee_id = v_uid)
        and vc2.status in ('ended','cancelled','declined','expired'));
  return coalesce(v_status, 'ended');
end;
$$;

create or replace function public.poll_video_calls()
returns table (
  call_id uuid, caller_id uuid, callee_id uuid, caller_pseudo text,
  callee_pseudo text, call_status text, i_am_caller boolean,
  created_at timestamptz, expires_at timestamptz
)
language plpgsql security definer set search_path = ''
as $$
declare v_uid uuid := public.require_approved_member();
begin
  perform public.cleanup_video_calls();
  return query
  select vc.id, vc.caller_id, vc.callee_id, mp1.pseudo, mp2.pseudo,
    vc.status, vc.caller_id = v_uid, vc.created_at, vc.expires_at
  from public.video_calls as vc
  join public.member_profiles as mp1 on mp1.id = vc.caller_id
  join public.member_profiles as mp2 on mp2.id = vc.callee_id
  where (vc.caller_id = v_uid or vc.callee_id = v_uid)
    and (
      vc.status in ('ringing','accepted')
      or coalesce(vc.ended_at, vc.created_at) > now() - interval '2 minutes'
    )
  order by vc.created_at desc limit 5;
end;
$$;

create or replace function public.send_call_signal(
  p_call_id uuid, p_kind text, p_payload jsonb
)
returns bigint
language plpgsql security definer set search_path = ''
as $$
declare v_uid uuid := public.require_approved_member(); v_id bigint;
begin
  if p_kind not in ('offer','answer','ice') then
    raise exception 'Signal invalide' using errcode = '22023';
  end if;
  if p_payload is null or pg_column_size(p_payload) > 16384 then
    raise exception 'Signal trop gros' using errcode = '22023';
  end if;
  if not exists (
    select 1 from public.video_calls as vc
    where vc.id = p_call_id
      and (vc.caller_id = v_uid or vc.callee_id = v_uid)
      and vc.status in ('ringing','accepted')
  ) then
    raise exception 'Appel introuvable ou terminé' using errcode = '22023';
  end if;
  if (select count(*) from public.call_signals as cs
      where cs.call_id = p_call_id and cs.sender_id = v_uid) >= 200 then
    raise exception 'Trop de signaux pour cet appel' using errcode = '54000';
  end if;
  insert into public.call_signals as cs (call_id, sender_id, kind, payload)
  values (p_call_id, v_uid, p_kind, p_payload) returning cs.id into v_id;
  return v_id;
end;
$$;

create or replace function public.poll_call_signals(
  p_call_id uuid, p_after_id bigint default 0
)
returns table (signal_id bigint, sender_id uuid, kind text, payload jsonb)
language plpgsql stable security definer set search_path = ''
as $$
declare v_uid uuid := public.require_approved_member();
begin
  if not exists (
    select 1 from public.video_calls as vc
    where vc.id = p_call_id
      and (vc.caller_id = v_uid or vc.callee_id = v_uid)
  ) then
    raise exception 'Appel introuvable' using errcode = '22023';
  end if;
  return query
  select cs.id, cs.sender_id, cs.kind, cs.payload
  from public.call_signals as cs
  where cs.call_id = p_call_id
    and cs.sender_id <> v_uid
    and cs.id > coalesce(p_after_id, 0)
  order by cs.id asc limit 50;
end;
$$;

revoke all on function public.phase10_ready() from public, anon;
revoke all on function public.start_video_call(uuid) from public, anon;
revoke all on function public.respond_video_call(uuid, boolean) from public, anon;
revoke all on function public.end_video_call(uuid) from public, anon;
revoke all on function public.poll_video_calls() from public, anon;
revoke all on function public.send_call_signal(uuid, text, jsonb) from public, anon;
revoke all on function public.poll_call_signals(uuid, bigint) from public, anon;
grant execute on function public.phase10_ready() to authenticated;
grant execute on function public.start_video_call(uuid) to authenticated;
grant execute on function public.respond_video_call(uuid, boolean) to authenticated;
grant execute on function public.end_video_call(uuid) to authenticated;
grant execute on function public.poll_video_calls() to authenticated;
grant execute on function public.send_call_signal(uuid, text, jsonb) to authenticated;
grant execute on function public.poll_call_signals(uuid, bigint) to authenticated;

select 'Envies secretes phase 10 appels video prete' as resultat;
