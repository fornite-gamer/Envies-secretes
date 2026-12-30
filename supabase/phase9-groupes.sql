-- Envies secrètes — Phase 9 : groupes communautaires modérés
-- À exécuter dans une NOUVELLE requête du SQL Editor Supabase, après les
-- phases 1 à 8. Idempotent.
-- Résultat attendu : « Envies secretes phase 9 groupes prete »
--
-- Les groupes sont SÉPARÉS du chat privé 1-à-1 (qui reste entre matchs,
-- sans lecture de routine par l'équipe). Ici, tout est modéré : un groupe
-- proposé démarre « pending » et n'apparaît qu'après approbation de
-- l'équipe; chaque message de groupe démarre « pending » et n'apparaît
-- qu'après approbation du propriétaire/modérateur du groupe ou de
-- l'équipe. Aucune prostitution/escorte (signalement dédié = message
-- masqué immédiatement + signalement membre enchaîné par l'interface).
-- Aucun courriel retourné. Blocages respectés dans l'affichage.

create table if not exists public.community_groups (
  id uuid primary key default gen_random_uuid(),
  name text not null check (char_length(trim(name)) between 3 and 60),
  description text not null default '' check (char_length(description) <= 500),
  theme text not null default 'general'
    check (theme in ('general','rencontres','fantasmes','lgbtq','ville','premium','autre')),
  status text not null default 'pending'
    check (status in ('pending','approved','rejected','hidden')),
  created_by uuid not null references public.member_profiles(id) on delete cascade,
  reviewed_by uuid references public.member_profiles(id) on delete set null,
  reviewed_at timestamptz,
  created_at timestamptz not null default now()
);
create unique index if not exists community_groups_name_unique
  on public.community_groups (lower(trim(name)))
  where status in ('pending','approved');
create index if not exists community_groups_status_idx
  on public.community_groups (status, created_at desc);

create table if not exists public.group_members (
  group_id uuid not null references public.community_groups(id) on delete cascade,
  member_id uuid not null references public.member_profiles(id) on delete cascade,
  role text not null default 'member' check (role in ('owner','moderator','member')),
  status text not null default 'active' check (status in ('active','banned')),
  joined_at timestamptz not null default now(),
  primary key (group_id, member_id)
);
create index if not exists group_members_member_idx
  on public.group_members (member_id, status);

create table if not exists public.group_messages (
  id uuid primary key default gen_random_uuid(),
  group_id uuid not null references public.community_groups(id) on delete cascade,
  author_id uuid not null references public.member_profiles(id) on delete cascade,
  body text not null check (char_length(trim(body)) between 1 and 500),
  status text not null default 'pending'
    check (status in ('pending','approved','rejected','hidden')),
  reviewed_by uuid references public.member_profiles(id) on delete set null,
  reviewed_at timestamptz,
  created_at timestamptz not null default now()
);
create index if not exists group_messages_group_idx
  on public.group_messages (group_id, status, created_at asc);

create table if not exists public.group_reports (
  id uuid primary key default gen_random_uuid(),
  reporter_id uuid not null references public.member_profiles(id) on delete cascade,
  group_id uuid references public.community_groups(id) on delete cascade,
  message_id uuid references public.group_messages(id) on delete cascade,
  reason text not null check (reason in (
    'faux-profil','harcelement','media-interdit','mineur-soupconne',
    'prostitution-escorte','spam-arnaque','autre')),
  detail text not null default '' check (char_length(detail) <= 500),
  status text not null default 'open' check (status in ('open','resolved','dismissed')),
  reviewed_by uuid references public.member_profiles(id) on delete set null,
  reviewed_at timestamptz,
  created_at timestamptz not null default now(),
  check ((group_id is null) <> (message_id is null))
);

alter table public.community_groups enable row level security;
alter table public.group_members enable row level security;
alter table public.group_messages enable row level security;
alter table public.group_reports enable row level security;
revoke all on public.community_groups from public, anon, authenticated;
revoke all on public.group_members from public, anon, authenticated;
revoke all on public.group_messages from public, anon, authenticated;
revoke all on public.group_reports from public, anon, authenticated;

alter table public.moderation_log
  drop constraint if exists moderation_log_target_type_check;
alter table public.moderation_log
  add constraint moderation_log_target_type_check
  check (target_type in ('profile','media','report','role','post','comment','group','group_message','call'));

create or replace function public.phase9_ready()
returns boolean language sql stable security definer set search_path = ''
as $$ select true $$;

create or replace function public.list_groups()
returns table (
  group_id uuid, name text, description text, theme text,
  member_count bigint, my_role text, is_member boolean, created_at timestamptz
)
language plpgsql stable security definer set search_path = ''
as $$
declare v_uid uuid := public.require_approved_member();
begin
  return query
  select cg.id, cg.name, cg.description, cg.theme,
    (select count(*) from public.group_members as gm
      where gm.group_id = cg.id and gm.status = 'active'),
    (select gm2.role from public.group_members as gm2
      where gm2.group_id = cg.id and gm2.member_id = v_uid and gm2.status = 'active'),
    exists (select 1 from public.group_members as gm3
      where gm3.group_id = cg.id and gm3.member_id = v_uid and gm3.status = 'active'),
    cg.created_at
  from public.community_groups as cg
  where cg.status = 'approved'
  order by cg.created_at desc limit 100;
end;
$$;

create or replace function public.propose_group(
  p_name text, p_description text, p_theme text default 'general'
)
returns table (group_id uuid, group_status text)
language plpgsql security definer set search_path = ''
as $$
declare
  v_uid uuid := public.require_approved_member();
  v_name text := trim(coalesce(p_name, ''));
  v_id uuid;
begin
  if char_length(v_name) not between 3 and 60 then
    raise exception 'Nom de groupe de 3 à 60 caractères' using errcode = '22023';
  end if;
  if char_length(coalesce(p_description, '')) > 500 then
    raise exception 'Description trop longue (500 caractères maximum)' using errcode = '22023';
  end if;
  if coalesce(p_theme, 'general') not in
      ('general','rencontres','fantasmes','lgbtq','ville','premium','autre') then
    raise exception 'Thème invalide' using errcode = '22023';
  end if;
  if (select count(*) from public.community_groups as cg
      where cg.created_by = v_uid and cg.created_at > now() - interval '24 hours') >= 2 then
    raise exception 'Tu as proposé plusieurs groupes récemment. Réessaie plus tard.'
      using errcode = '54000';
  end if;
  insert into public.community_groups as cg (name, description, theme, created_by)
  values (v_name, trim(coalesce(p_description, '')), coalesce(p_theme, 'general'), v_uid)
  returning cg.id into v_id;
  insert into public.group_members as gm (group_id, member_id, role)
  values (v_id, v_uid, 'owner');
  return query select v_id, 'pending'::text;
exception when unique_violation then
  raise exception 'Un groupe avec ce nom existe déjà ou est en attente' using errcode = '22023';
end;
$$;

create or replace function public.join_group(p_group_id uuid)
returns boolean
language plpgsql security definer set search_path = ''
as $$
declare v_uid uuid := public.require_approved_member();
begin
  if not exists (select 1 from public.community_groups as cg
                 where cg.id = p_group_id and cg.status = 'approved') then
    raise exception 'Groupe introuvable' using errcode = '22023';
  end if;
  if exists (select 1 from public.group_members as gm
             where gm.group_id = p_group_id and gm.member_id = v_uid
               and gm.status = 'banned') then
    raise exception 'Tu ne peux pas rejoindre ce groupe' using errcode = '42501';
  end if;
  insert into public.group_members as gm (group_id, member_id, role, status)
  values (p_group_id, v_uid, 'member', 'active')
  on conflict (group_id, member_id) do update set status = 'active';
  return true;
end;
$$;

create or replace function public.leave_group(p_group_id uuid)
returns boolean
language plpgsql security definer set search_path = ''
as $$
declare v_uid uuid := public.require_approved_member();
begin
  delete from public.group_members as gm
  where gm.group_id = p_group_id and gm.member_id = v_uid and gm.role <> 'owner';
  return found;
end;
$$;

create or replace function public.list_group_messages(p_group_id uuid, p_limit integer default 50)
returns table (
  message_id uuid, author_id uuid, pseudo text, body text,
  message_status text, created_at timestamptz
)
language plpgsql stable security definer set search_path = ''
as $$
declare
  v_uid uuid := public.require_approved_member();
  v_my_role text;
  v_team boolean := public.current_team_role() is not null;
begin
  select gm.role into v_my_role from public.group_members as gm
  where gm.group_id = p_group_id and gm.member_id = v_uid and gm.status = 'active';
  if v_my_role is null and not v_team then
    raise exception 'Rejoins le groupe pour lire ses messages' using errcode = '42501';
  end if;
  return query
  select gmsg.id, gmsg.author_id, mp.pseudo, gmsg.body, gmsg.status, gmsg.created_at
  from public.group_messages as gmsg
  join public.member_profiles as mp on mp.id = gmsg.author_id and mp.status = 'approved'
  where gmsg.group_id = p_group_id
    and (
      gmsg.status = 'approved'
      or gmsg.author_id = v_uid
      or v_my_role in ('owner', 'moderator')
      or v_team
    )
    and not exists (
      select 1 from public.member_blocks as mb
      where (mb.blocker_id = v_uid and mb.blocked_id = gmsg.author_id)
         or (mb.blocker_id = gmsg.author_id and mb.blocked_id = v_uid)
    )
  order by gmsg.created_at desc
  limit least(greatest(coalesce(p_limit, 50), 1), 100);
end;
$$;

create or replace function public.send_group_message(p_group_id uuid, p_body text)
returns table (message_id uuid, message_status text)
language plpgsql security definer set search_path = ''
as $$
declare
  v_uid uuid := public.require_approved_member();
  v_body text := trim(coalesce(p_body, ''));
  v_id uuid;
begin
  if char_length(v_body) not between 1 and 500 then
    raise exception 'Message de 1 à 500 caractères' using errcode = '22023';
  end if;
  if not exists (
    select 1 from public.group_members as gm
    join public.community_groups as cg on cg.id = gm.group_id and cg.status = 'approved'
    where gm.group_id = p_group_id and gm.member_id = v_uid and gm.status = 'active'
  ) then
    raise exception 'Rejoins le groupe pour écrire' using errcode = '42501';
  end if;
  if (select count(*) from public.group_messages as gmsg
      where gmsg.author_id = v_uid and gmsg.created_at > now() - interval '1 hour') >= 30 then
    raise exception 'Tu as écrit plusieurs messages récemment. Réessaie plus tard.'
      using errcode = '54000';
  end if;
  insert into public.group_messages as gmsg (group_id, author_id, body)
  values (p_group_id, v_uid, v_body) returning gmsg.id into v_id;
  return query select v_id, 'pending'::text;
end;
$$;

create or replace function public.review_group_message(
  p_message_id uuid, p_decision text, p_note text default ''
)
returns boolean
language plpgsql security definer set search_path = ''
as $$
declare
  v_uid uuid := public.require_approved_member();
  v_group_id uuid; v_pseudo text; v_my_role text;
  v_team_role text := public.current_team_role();
begin
  if p_decision not in ('approved','rejected','hidden') then
    raise exception 'Décision invalide' using errcode = '22023';
  end if;
  select gmsg.group_id, mp.pseudo into v_group_id, v_pseudo
  from public.group_messages as gmsg
  join public.member_profiles as mp on mp.id = gmsg.author_id
  where gmsg.id = p_message_id;
  if v_group_id is null then raise exception 'Message introuvable' using errcode = '22023'; end if;
  select gm.role into v_my_role from public.group_members as gm
  where gm.group_id = v_group_id and gm.member_id = v_uid and gm.status = 'active';
  if v_my_role not in ('owner','moderator') and v_team_role is null then
    raise exception 'Réservé au propriétaire/modérateur du groupe ou à l''équipe'
      using errcode = '42501';
  end if;
  update public.group_messages as gmsg
  set status = p_decision, reviewed_by = v_uid, reviewed_at = now()
  where gmsg.id = p_message_id;
  if v_team_role is not null then
    perform public.write_moderation_log(v_team_role,
      'group_message_' || p_decision, 'group_message', p_message_id,
      coalesce(v_pseudo, ''), left(coalesce(p_note, ''), 500));
  end if;
  return true;
end;
$$;

create or replace function public.set_group_member_role(
  p_group_id uuid, p_member_id uuid, p_role text
)
returns boolean
language plpgsql security definer set search_path = ''
as $$
declare v_uid uuid := public.require_approved_member(); v_my_role text;
begin
  if p_role not in ('moderator','member') then
    raise exception 'Rôle invalide' using errcode = '22023';
  end if;
  select gm.role into v_my_role from public.group_members as gm
  where gm.group_id = p_group_id and gm.member_id = v_uid and gm.status = 'active';
  if v_my_role <> 'owner' and public.current_team_role() is null then
    raise exception 'Réservé au propriétaire du groupe' using errcode = '42501';
  end if;
  update public.group_members as gm set role = p_role
  where gm.group_id = p_group_id and gm.member_id = p_member_id and gm.role <> 'owner';
  return found;
end;
$$;

create or replace function public.report_group_content(
  p_group_id uuid, p_message_id uuid, p_reason text, p_detail text default ''
)
returns boolean
language plpgsql security definer set search_path = ''
as $$
declare v_uid uuid := public.require_approved_member(); v_author uuid;
begin
  if p_reason not in ('faux-profil','harcelement','media-interdit',
      'mineur-soupconne','prostitution-escorte','spam-arnaque','autre') then
    raise exception 'Choisis une raison de signalement' using errcode = '22023';
  end if;
  if (p_group_id is null) = (p_message_id is null) then
    raise exception 'Contenu à signaler invalide' using errcode = '22023';
  end if;
  if p_message_id is not null then
    select gmsg.author_id into v_author from public.group_messages as gmsg
    where gmsg.id = p_message_id;
    if v_author is null or v_author = v_uid then
      raise exception 'Tu ne peux pas signaler ton propre message' using errcode = '22023';
    end if;
  end if;
  if (select count(*) from public.group_reports as gr
      where gr.reporter_id = v_uid and gr.created_at > now() - interval '24 hours') >= 10 then
    raise exception 'Tu as envoyé plusieurs signalements récemment. Réessaie plus tard.'
      using errcode = '54000';
  end if;
  insert into public.group_reports as gr (reporter_id, group_id, message_id, reason, detail)
  values (v_uid, p_group_id, p_message_id, p_reason, left(coalesce(p_detail, ''), 500));
  if p_reason = 'prostitution-escorte' and p_message_id is not null then
    update public.group_messages as gmsg set status = 'hidden'
    where gmsg.id = p_message_id and gmsg.status = 'approved';
  end if;
  return true;
end;
$$;

-- Admin --------------------------------------------------------------------
create or replace function public.admin_list_pending_groups(p_limit integer default 50)
returns table (
  group_id uuid, name text, description text, theme text,
  creator_id uuid, creator_pseudo text, group_status text, created_at timestamptz
)
language plpgsql stable security definer set search_path = ''
as $$
begin
  perform public.require_team_role();
  return query
  select cg.id, cg.name, cg.description, cg.theme, cg.created_by,
    mp.pseudo, cg.status, cg.created_at
  from public.community_groups as cg
  join public.member_profiles as mp on mp.id = cg.created_by
  where cg.status in ('pending','hidden')
  order by cg.created_at asc
  limit least(greatest(coalesce(p_limit, 50), 1), 100);
end;
$$;

create or replace function public.admin_review_group(
  p_group_id uuid, p_decision text, p_note text default ''
)
returns boolean
language plpgsql security definer set search_path = ''
as $$
declare v_role text := public.require_team_role(); v_name text; v_pseudo text;
begin
  if p_decision not in ('approved','rejected','hidden') then
    raise exception 'Décision invalide' using errcode = '22023';
  end if;
  select cg.name, mp.pseudo into v_name, v_pseudo
  from public.community_groups as cg
  join public.member_profiles as mp on mp.id = cg.created_by
  where cg.id = p_group_id;
  if v_name is null then raise exception 'Groupe introuvable' using errcode = '22023'; end if;
  update public.community_groups as cg
  set status = p_decision, reviewed_by = auth.uid(), reviewed_at = now()
  where cg.id = p_group_id;
  perform public.write_moderation_log(v_role, 'group_' || p_decision, 'group',
    p_group_id, coalesce(v_pseudo, ''), left(coalesce(p_note, ''), 500));
  return true;
end;
$$;

create or replace function public.admin_list_group_reports(p_limit integer default 50)
returns table (
  report_id uuid, reason text, detail text, group_id uuid, message_id uuid,
  author_id uuid, author_pseudo text, content_body text, created_at timestamptz
)
language plpgsql stable security definer set search_path = ''
as $$
begin
  perform public.require_team_role();
  return query
  select gr.id, gr.reason, gr.detail, gr.group_id, gr.message_id,
    coalesce(gmsg.author_id, cg.created_by),
    coalesce(mp.pseudo, ''),
    coalesce(gmsg.body, cg.name, ''),
    gr.created_at
  from public.group_reports as gr
  left join public.group_messages as gmsg on gmsg.id = gr.message_id
  left join public.community_groups as cg on cg.id = gr.group_id
  left join public.member_profiles as mp
    on mp.id = coalesce(gmsg.author_id, cg.created_by)
  where gr.status = 'open'
  order by gr.created_at asc
  limit least(greatest(coalesce(p_limit, 50), 1), 100);
end;
$$;

create or replace function public.admin_review_group_report(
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
  update public.group_reports as gr
  set status = p_decision, reviewed_by = auth.uid(), reviewed_at = now()
  where gr.id = p_report_id and gr.status = 'open';
  if not found then raise exception 'Signalement introuvable' using errcode = '22023'; end if;
  perform public.write_moderation_log(v_role, 'group_report_' || p_decision,
    'report', p_report_id, '', left(coalesce(p_note, ''), 500));
  return true;
end;
$$;

revoke all on function public.phase9_ready() from public, anon;
revoke all on function public.list_groups() from public, anon;
revoke all on function public.propose_group(text, text, text) from public, anon;
revoke all on function public.join_group(uuid) from public, anon;
revoke all on function public.leave_group(uuid) from public, anon;
revoke all on function public.list_group_messages(uuid, integer) from public, anon;
revoke all on function public.send_group_message(uuid, text) from public, anon;
revoke all on function public.review_group_message(uuid, text, text) from public, anon;
revoke all on function public.set_group_member_role(uuid, uuid, text) from public, anon;
revoke all on function public.report_group_content(uuid, uuid, text, text) from public, anon;
revoke all on function public.admin_list_pending_groups(integer) from public, anon;
revoke all on function public.admin_review_group(uuid, text, text) from public, anon;
revoke all on function public.admin_list_group_reports(integer) from public, anon;
revoke all on function public.admin_review_group_report(uuid, text, text) from public, anon;
grant execute on function public.phase9_ready() to authenticated;
grant execute on function public.list_groups() to authenticated;
grant execute on function public.propose_group(text, text, text) to authenticated;
grant execute on function public.join_group(uuid) to authenticated;
grant execute on function public.leave_group(uuid) to authenticated;
grant execute on function public.list_group_messages(uuid, integer) to authenticated;
grant execute on function public.send_group_message(uuid, text) to authenticated;
grant execute on function public.review_group_message(uuid, text, text) to authenticated;
grant execute on function public.set_group_member_role(uuid, uuid, text) to authenticated;
grant execute on function public.report_group_content(uuid, uuid, text, text) to authenticated;
grant execute on function public.admin_list_pending_groups(integer) to authenticated;
grant execute on function public.admin_review_group(uuid, text, text) to authenticated;
grant execute on function public.admin_list_group_reports(integer) to authenticated;
grant execute on function public.admin_review_group_report(uuid, text, text) to authenticated;

select 'Envies secretes phase 9 groupes prete' as resultat;
