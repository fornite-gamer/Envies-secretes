-- Envies secrètes — Phase 4 : chat privé après un match
-- À exécuter une fois dans le SQL Editor du projet Supabase Envies-secretes,
-- après phase1.sql, phase2.sql et phase3.sql.
-- Script idempotent : il peut être relancé sans recréer les données existantes.
--
-- Confidentialité : aucun accès direct à la table depuis le navigateur et
-- aucune fonction d’administration pour lire les conversations. Seuls les
-- deux participants d’un match actif peuvent passer par les RPC ci-dessous.

create extension if not exists pgcrypto;

create table if not exists public.member_messages (
  id uuid primary key default gen_random_uuid(),
  user_low_id uuid not null references public.member_profiles(id) on delete cascade,
  user_high_id uuid not null references public.member_profiles(id) on delete cascade,
  sender_id uuid not null references public.member_profiles(id) on delete cascade,
  body text not null check (char_length(trim(body)) between 1 and 1000),
  created_at timestamptz not null default now(),
  read_at timestamptz,
  check (user_low_id < user_high_id),
  check (sender_id = user_low_id or sender_id = user_high_id),
  check (read_at is null or read_at >= created_at)
);

create index if not exists member_messages_pair_created_idx
  on public.member_messages (user_low_id, user_high_id, created_at desc);
create index if not exists member_messages_sender_created_idx
  on public.member_messages (sender_id, created_at desc);
create index if not exists member_messages_unread_low_idx
  on public.member_messages (user_low_id, created_at desc)
  where read_at is null;
create index if not exists member_messages_unread_high_idx
  on public.member_messages (user_high_id, created_at desc)
  where read_at is null;

alter table public.member_messages enable row level security;
revoke all on public.member_messages from public, anon, authenticated;

-- Vérifie, côté serveur, qu’un chat peut exister entre les deux membres :
-- profils approuvés, match réciproque actif et aucun blocage dans les deux sens.
create or replace function public.chat_can_access(
  p_user_id uuid,
  p_other_id uuid
)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select
    p_user_id is not null
    and p_other_id is not null
    and p_user_id <> p_other_id
    and exists (
      select 1
      from public.member_profiles as me
      where me.id = p_user_id
        and me.status = 'approved'
    )
    and exists (
      select 1
      from public.member_profiles as other
      where other.id = p_other_id
        and other.status = 'approved'
    )
    and exists (
      select 1
      from public.member_matches as match_row
      where match_row.user_low_id = least(p_user_id, p_other_id)
        and match_row.user_high_id = greatest(p_user_id, p_other_id)
    )
    and not exists (
      select 1
      from public.member_blocks as block_row
      where (block_row.blocker_id = p_user_id and block_row.blocked_id = p_other_id)
         or (block_row.blocker_id = p_other_id and block_row.blocked_id = p_user_id)
    );
$$;

revoke all on function public.chat_can_access(uuid, uuid)
  from public, anon, authenticated;

create or replace function public.phase4_ready()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select auth.uid() is not null;
$$;

create or replace function public.unread_messages_count()
returns bigint
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_count bigint := 0;
begin
  if v_user_id is null then
    raise exception 'Connexion requise' using errcode = '42501';
  end if;

  select count(*)
    into v_count
  from public.member_messages as message_row
  where (message_row.user_low_id = v_user_id or message_row.user_high_id = v_user_id)
    and message_row.sender_id <> v_user_id
    and message_row.read_at is null
    and public.chat_can_access(
      v_user_id,
      case
        when message_row.user_low_id = v_user_id then message_row.user_high_id
        else message_row.user_low_id
      end
    );

  return coalesce(v_count, 0);
end;
$$;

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
  unread_count bigint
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
    other.id,
    other.pseudo,
    other.age,
    other.city,
    other.limits_text,
    match_row.created_at,
    (
      select photo.storage_path
      from public.member_media as photo
      where photo.owner_id = other.id
        and photo.media_type = 'photo'
        and photo.visibility = 'public'
        and photo.status = 'approved'
      order by photo.created_at asc
      limit 1
    ),
    last_message.body,
    last_message.created_at,
    last_message.sender_id,
    coalesce(unread.total, 0)
  from public.member_matches as match_row
  join public.member_profiles as other
    on other.id = case
      when match_row.user_low_id = v_user_id then match_row.user_high_id
      else match_row.user_low_id
    end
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

drop function if exists public.list_messages(uuid, integer);
create function public.list_messages(
  p_other_id uuid,
  p_limit integer default 100
)
returns table (
  message_id uuid,
  sender_id uuid,
  body text,
  created_at timestamptz,
  read_at timestamptz,
  is_mine boolean
)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_low_id uuid;
  v_high_id uuid;
begin
  if v_user_id is null then
    raise exception 'Connexion requise' using errcode = '42501';
  end if;
  if p_other_id is null or p_other_id = v_user_id then
    raise exception 'Conversation invalide' using errcode = '22023';
  end if;
  if not public.chat_can_access(v_user_id, p_other_id) then
    raise exception 'Cette conversation n’est plus disponible'
      using errcode = '42501';
  end if;

  v_low_id := least(v_user_id, p_other_id);
  v_high_id := greatest(v_user_id, p_other_id);

  return query
  select
    recent.id,
    recent.sender_id,
    recent.body,
    recent.created_at,
    recent.read_at,
    recent.sender_id = v_user_id
  from (
    select message_row.*
    from public.member_messages as message_row
    where message_row.user_low_id = v_low_id
      and message_row.user_high_id = v_high_id
    order by message_row.created_at desc, message_row.id desc
    limit least(greatest(coalesce(p_limit, 100), 1), 200)
  ) as recent
  order by recent.created_at asc, recent.id asc;
end;
$$;

drop function if exists public.send_message(uuid, text);
create function public.send_message(
  p_other_id uuid,
  p_body text
)
returns table (
  message_id uuid,
  sender_id uuid,
  body text,
  created_at timestamptz,
  read_at timestamptz,
  is_mine boolean
)
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_low_id uuid;
  v_high_id uuid;
  v_body text := trim(coalesce(p_body, ''));
  v_message public.member_messages%rowtype;
begin
  if v_user_id is null then
    raise exception 'Connexion requise' using errcode = '42501';
  end if;
  if p_other_id is null or p_other_id = v_user_id then
    raise exception 'Conversation invalide' using errcode = '22023';
  end if;
  if char_length(v_body) < 1 then
    raise exception 'Écris un message avant de l’envoyer' using errcode = '22023';
  end if;
  if char_length(v_body) > 1000 then
    raise exception 'Ton message est trop long (1000 caractères maximum)'
      using errcode = '22023';
  end if;

  v_low_id := least(v_user_id, p_other_id);
  v_high_id := greatest(v_user_id, p_other_id);

  -- Sérialise les actions simultanées sur la même paire (envoi, retrait,
  -- blocage) afin qu’un message ne passe pas après la coupure du match.
  perform pg_advisory_xact_lock(
    hashtextextended(v_low_id::text || ':' || v_high_id::text, 0)
  );

  if not public.chat_can_access(v_user_id, p_other_id) then
    raise exception 'Cette conversation n’est plus disponible'
      using errcode = '42501';
  end if;

  -- Anti-abus : maximum 20 messages par minute et par membre.
  if (
    select count(*)
    from public.member_messages as message_row
    where message_row.sender_id = v_user_id
      and message_row.created_at > now() - interval '1 minute'
  ) >= 20 then
    raise exception 'Tu envoies des messages trop vite. Attends un petit moment.'
      using errcode = '54000';
  end if;

  insert into public.member_messages (
    user_low_id, user_high_id, sender_id, body
  )
  values (v_low_id, v_high_id, v_user_id, v_body)
  returning * into v_message;

  return query select
    v_message.id,
    v_message.sender_id,
    v_message.body,
    v_message.created_at,
    v_message.read_at,
    true;
end;
$$;

create or replace function public.mark_conversation_read(p_other_id uuid)
returns bigint
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_low_id uuid;
  v_high_id uuid;
  v_updated bigint := 0;
begin
  if v_user_id is null then
    raise exception 'Connexion requise' using errcode = '42501';
  end if;
  if p_other_id is null or p_other_id = v_user_id then
    raise exception 'Conversation invalide' using errcode = '22023';
  end if;
  if not public.chat_can_access(v_user_id, p_other_id) then
    raise exception 'Cette conversation n’est plus disponible'
      using errcode = '42501';
  end if;

  v_low_id := least(v_user_id, p_other_id);
  v_high_id := greatest(v_user_id, p_other_id);

  update public.member_messages as message_row
  set read_at = now()
  where message_row.user_low_id = v_low_id
    and message_row.user_high_id = v_high_id
    and message_row.sender_id = p_other_id
    and message_row.read_at is null;

  get diagnostics v_updated = row_count;
  return v_updated;
end;
$$;

-- Retirer le match sans bloquer : le chat et l’accès privé lié au match se
-- coupent immédiatement. L’historique n’est pas détruit physiquement, mais
-- les RPC le rendent inaccessible aux deux membres. Le « J’aime » de celui
-- qui retire devient « Passer » pour empêcher une recréation immédiate du
-- match par l’autre membre; une demande d’accès privé déjà acceptée, elle,
-- reste gouvernée par les choix du propriétaire.
create or replace function public.unmatch_profile(p_other_id uuid)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_low_id uuid;
  v_high_id uuid;
  v_deleted bigint := 0;
begin
  if v_user_id is null then
    raise exception 'Connexion requise' using errcode = '42501';
  end if;
  if p_other_id is null or p_other_id = v_user_id then
    raise exception 'Profil invalide' using errcode = '22023';
  end if;

  v_low_id := least(v_user_id, p_other_id);
  v_high_id := greatest(v_user_id, p_other_id);

  perform pg_advisory_xact_lock(
    hashtextextended(v_low_id::text || ':' || v_high_id::text, 0)
  );

  if not exists (
    select 1
    from public.member_profiles as me
    where me.id = v_user_id
      and me.status = 'approved'
  ) then
    raise exception 'Ton profil doit être approuvé' using errcode = '42501';
  end if;

  if not exists (
    select 1
    from public.member_profiles as other
    where other.id = p_other_id
  ) then
    raise exception 'Ce profil n’est pas disponible' using errcode = '42501';
  end if;

  delete from public.member_matches as match_row
  where match_row.user_low_id = v_low_id
    and match_row.user_high_id = v_high_id;

  get diagnostics v_deleted = row_count;

  insert into public.member_swipes (swiper_id, target_id, action)
  values (v_user_id, p_other_id, 'pass')
  on conflict (swiper_id, target_id)
  do update set action = 'pass', updated_at = now();

  return v_deleted > 0;
end;
$$;

revoke all on function public.phase4_ready() from public, anon;
revoke all on function public.unread_messages_count() from public, anon;
revoke all on function public.list_conversations() from public, anon;
revoke all on function public.list_messages(uuid, integer) from public, anon;
revoke all on function public.send_message(uuid, text) from public, anon;
revoke all on function public.mark_conversation_read(uuid) from public, anon;
revoke all on function public.unmatch_profile(uuid) from public, anon;

grant execute on function public.phase4_ready() to authenticated;
grant execute on function public.unread_messages_count() to authenticated;
grant execute on function public.list_conversations() to authenticated;
grant execute on function public.list_messages(uuid, integer) to authenticated;
grant execute on function public.send_message(uuid, text) to authenticated;
grant execute on function public.mark_conversation_read(uuid) to authenticated;
grant execute on function public.unmatch_profile(uuid) to authenticated;

select 'Envies secretes phase 4 prete' as resultat;
