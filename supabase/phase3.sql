-- Envies secrètes — Phase 3 : administration, modération, signalements et journal
-- À exécuter une fois dans le SQL Editor du projet Supabase Envies-secretes,
-- après phase1.sql et phase2.sql.
-- Script idempotent : il peut être relancé sans recréer les données existantes.

create extension if not exists pgcrypto;

-- ---------------------------------------------------------------------------
-- Signalements et journal de modération
-- ---------------------------------------------------------------------------
create table if not exists public.member_reports (
  id uuid primary key default gen_random_uuid(),
  reporter_id uuid not null references public.member_profiles(id) on delete cascade,
  reported_id uuid not null references public.member_profiles(id) on delete cascade,
  reason text not null check (reason in (
    'faux-profil',
    'harcelement',
    'media-interdit',
    'mineur-soupconne',
    'prostitution-escorte',
    'spam-arnaque',
    'autre'
  )),
  detail text not null default '' check (char_length(detail) <= 500),
  status text not null default 'open' check (status in ('open', 'resolved', 'dismissed')),
  reviewed_by uuid references public.member_profiles(id) on delete set null,
  reviewed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (reporter_id <> reported_id)
);

create index if not exists member_reports_status_created_idx
  on public.member_reports (status, created_at desc);
create index if not exists member_reports_reporter_created_idx
  on public.member_reports (reporter_id, created_at desc);
create index if not exists member_reports_reported_status_idx
  on public.member_reports (reported_id, status, created_at desc);
create unique index if not exists member_reports_one_open_per_reason_idx
  on public.member_reports (reporter_id, reported_id, reason)
  where status = 'open';

-- Si la table existait déjà, met aussi à jour la contrainte des raisons.
do $$
declare
  v_constraint record;
begin
  for v_constraint in
    select conname
    from pg_constraint
    where conrelid = 'public.member_reports'::regclass
      and contype = 'c'
      and pg_get_constraintdef(oid) like '%faux-profil%'
  loop
    execute format(
      'alter table public.member_reports drop constraint %I',
      v_constraint.conname
    );
  end loop;
end;
$$;

alter table public.member_reports
  add constraint member_reports_reason_check check (reason in (
    'faux-profil',
    'harcelement',
    'media-interdit',
    'mineur-soupconne',
    'prostitution-escorte',
    'spam-arnaque',
    'autre'
  ));

create table if not exists public.moderation_log (
  id uuid primary key default gen_random_uuid(),
  actor_id uuid references public.member_profiles(id) on delete set null,
  actor_role text not null check (actor_role in ('admin', 'moderator', 'system')),
  action text not null check (char_length(action) between 2 and 80),
  target_type text not null check (target_type in ('profile', 'media', 'report', 'role')),
  target_id uuid,
  target_pseudo text not null default '' check (char_length(target_pseudo) <= 30),
  note text not null default '' check (char_length(note) <= 500),
  created_at timestamptz not null default now()
);

create index if not exists moderation_log_created_idx
  on public.moderation_log (created_at desc);

-- Suivi serveur des profils mis en sourdine automatiquement après un
-- signalement escorte/prostitution. Il distingue cette sourdine temporaire
-- d'une suspension manuelle, pour ne jamais réactiver la mauvaise suspension.
create table if not exists public.member_auto_mutes (
  profile_id uuid primary key references public.member_profiles(id) on delete cascade,
  report_id uuid references public.member_reports(id) on delete set null,
  reason text not null default 'prostitution-escorte'
    check (reason = 'prostitution-escorte'),
  created_at timestamptz not null default now()
);

-- Si le journal existait déjà, autorise aussi l'acteur « system » pour
-- l'action automatique de mise en sourdine.
do $$
declare
  v_constraint record;
begin
  for v_constraint in
    select conname
    from pg_constraint
    where conrelid = 'public.moderation_log'::regclass
      and contype = 'c'
      and pg_get_constraintdef(oid) like '%actor_role%'
  loop
    execute format(
      'alter table public.moderation_log drop constraint %I',
      v_constraint.conname
    );
  end loop;
end;
$$;

alter table public.moderation_log
  add constraint moderation_log_actor_role_check
  check (actor_role in ('admin', 'moderator', 'system'));

alter table public.member_reports enable row level security;
alter table public.moderation_log enable row level security;
alter table public.member_auto_mutes enable row level security;

-- Aucun accès direct depuis le navigateur : tout passe par les RPC ci-dessous.
revoke all on public.member_reports from public, anon, authenticated;
revoke all on public.moderation_log from public, anon, authenticated;
revoke all on public.member_auto_mutes from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- Helpers internes de rôle et de journal
-- ---------------------------------------------------------------------------
create or replace function public.current_team_role()
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select profile.role
  from public.member_profiles as profile
  where profile.id = auth.uid()
    and profile.status = 'approved'
    and profile.role in ('admin', 'moderator')
$$;

create or replace function public.require_team_role()
returns text
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_role text := public.current_team_role();
begin
  if auth.uid() is null or v_role is null then
    raise exception 'Accès réservé à l’administration et à la modération'
      using errcode = '42501';
  end if;
  return v_role;
end;
$$;

create or replace function public.require_admin_role()
returns text
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_role text := public.require_team_role();
begin
  if v_role <> 'admin' then
    raise exception 'Accès réservé à l’administrateur'
      using errcode = '42501';
  end if;
  return v_role;
end;
$$;

create or replace function public.write_moderation_log(
  p_actor_role text,
  p_action text,
  p_target_type text,
  p_target_id uuid,
  p_target_pseudo text,
  p_note text default ''
)
returns void
language sql
security definer
set search_path = ''
as $$
  insert into public.moderation_log (
    actor_id, actor_role, action, target_type, target_id, target_pseudo, note
  ) values (
    auth.uid(),
    p_actor_role,
    left(coalesce(p_action, ''), 80),
    p_target_type,
    p_target_id,
    left(coalesce(p_target_pseudo, ''), 30),
    left(coalesce(p_note, ''), 500)
  )
$$;

revoke all on function public.current_team_role() from public, anon, authenticated;
revoke all on function public.require_team_role() from public, anon, authenticated;
revoke all on function public.require_admin_role() from public, anon, authenticated;
revoke all on function public.write_moderation_log(text, text, text, uuid, text, text)
  from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- Renforcement des triggers existants
-- - Un membre ne peut jamais changer son rôle ni son statut, même en appelant
--   directement l’API. Cela corrige aussi l’auto-approbation possible avant.
-- - Une modification directe du profil d’une autre personne est refusée :
--   l’équipe doit passer par les RPC admin, qui vérifient les protections
--   (dernier admin, modérateur contre équipe, etc.) et écrivent le journal.
-- - Même principe pour le statut d’un média.
-- Les RPC admin posent un drapeau transactionnel après leurs validations.
-- Le navigateur ne peut pas poser ce drapeau dans la même transaction via
-- PostgREST, donc un appel direct à la table ne contourne pas les RPC.
-- ---------------------------------------------------------------------------
create or replace function public.protect_member_profile()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  new.updated_at = now();

  if auth.uid() is null
     or coalesce(current_setting('envies.admin_rpc', true), '') = '1' then
    return new;
  end if;

  if old.id = auth.uid() then
    new.role = old.role;
    new.status = old.status;
    return new;
  end if;

  raise exception 'Utilise la section Administration pour modérer un autre profil'
    using errcode = '42501';
end;
$$;

drop trigger if exists protect_member_profile_trigger on public.member_profiles;
create trigger protect_member_profile_trigger
before update on public.member_profiles
for each row execute function public.protect_member_profile();

create or replace function public.protect_member_media()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  new.updated_at = now();

  if auth.uid() is null
     or coalesce(current_setting('envies.admin_rpc', true), '') = '1' then
    if new.status is distinct from old.status then
      new.reviewed_by = auth.uid();
      new.reviewed_at = now();
    end if;
    return new;
  end if;

  -- Depuis le navigateur, personne ne change les champs de modération ni
  -- l’identité du média. L’équipe passe par admin_review_media().
  new.owner_id = old.owner_id;
  new.media_type = old.media_type;
  new.visibility = old.visibility;
  new.storage_path = old.storage_path;
  new.duration_seconds = old.duration_seconds;
  new.status = old.status;
  new.reviewed_by = old.reviewed_by;
  new.reviewed_at = old.reviewed_at;
  return new;
end;
$$;

drop trigger if exists protect_member_media_trigger on public.member_media;
create trigger protect_member_media_trigger
before update on public.member_media
for each row execute function public.protect_member_media();

-- Fonctions de trigger internes : pas des RPC du navigateur.
revoke all on function public.protect_member_profile()
  from public, anon, authenticated;
revoke all on function public.protect_member_media()
  from public, anon, authenticated;

-- L’équipe ne voit les médias (y compris pending, pour modération) que si son
-- propre profil est approuvé. Le reste de la règle phase 2 est inchangé.
create or replace function public.can_view_member_media(p_storage_path text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.member_media as photo
    join public.member_profiles as owner_profile
      on owner_profile.id = photo.owner_id
    where photo.storage_path = p_storage_path
      and auth.uid() is not null
      and (
        photo.owner_id = auth.uid()
        or public.current_team_role() in ('admin', 'moderator')
        or (
          owner_profile.status = 'approved'
          and photo.status = 'approved'
          and exists (
            select 1 from public.member_profiles as viewer
            where viewer.id = auth.uid() and viewer.status = 'approved'
          )
          and not exists (
            select 1 from public.member_blocks as block_row
            where (block_row.blocker_id = auth.uid() and block_row.blocked_id = photo.owner_id)
               or (block_row.blocker_id = photo.owner_id and block_row.blocked_id = auth.uid())
          )
          and (
            photo.visibility = 'public'
            or (
              photo.visibility = 'private'
              and (
                (
                  owner_profile.private_unlock_on_match
                  and exists (
                    select 1 from public.member_matches as match_row
                    where match_row.user_low_id = least(auth.uid(), photo.owner_id)
                      and match_row.user_high_id = greatest(auth.uid(), photo.owner_id)
                  )
                )
                or (
                  owner_profile.private_requests_enabled
                  and exists (
                    select 1 from public.private_access_requests as access_request
                    where access_request.requester_id = auth.uid()
                      and access_request.owner_id = photo.owner_id
                      and access_request.status = 'approved'
                  )
                )
              )
            )
          )
        )
      )
  );
$$;

revoke all on function public.can_view_member_media(text) from public, anon;
grant execute on function public.can_view_member_media(text) to authenticated;

-- ---------------------------------------------------------------------------
-- Signalement par un membre approuvé
-- ---------------------------------------------------------------------------
create or replace function public.phase3_ready()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select auth.uid() is not null;
$$;

drop function if exists public.report_member(uuid, text, text);
create function public.report_member(
  p_target_id uuid,
  p_reason text,
  p_detail text default ''
)
returns table (report_id uuid, report_status text, profile_muted boolean)
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_reporter_id uuid := auth.uid();
  v_existing public.member_reports%rowtype;
  v_report public.member_reports%rowtype;
  v_target public.member_profiles%rowtype;
  v_profile_muted boolean := false;
begin
  if v_reporter_id is null then
    raise exception 'Connexion requise' using errcode = '42501';
  end if;
  if p_target_id is null or p_target_id = v_reporter_id then
    raise exception 'Tu ne peux pas te signaler toi-même' using errcode = '22023';
  end if;
  if p_reason not in (
    'faux-profil', 'harcelement', 'media-interdit',
    'mineur-soupconne', 'prostitution-escorte',
    'spam-arnaque', 'autre'
  ) then
    raise exception 'Choisis une raison de signalement' using errcode = '22023';
  end if;
  if char_length(coalesce(p_detail, '')) > 500 then
    raise exception 'Le détail est trop long (500 caractères maximum)'
      using errcode = '22023';
  end if;
  if not exists (
    select 1 from public.member_profiles
    where id = v_reporter_id and status = 'approved'
  ) then
    raise exception 'Ton profil doit être approuvé pour signaler un membre'
      using errcode = '42501';
  end if;

  select * into v_target
  from public.member_profiles
  where id = p_target_id
  for update;
  if not found then
    raise exception 'Profil introuvable' using errcode = '22023';
  end if;

  -- Même signalement déjà ouvert : on le retourne sans créer de doublon.
  select * into v_existing
  from public.member_reports as existing_report
  where existing_report.reporter_id = v_reporter_id
    and existing_report.reported_id = p_target_id
    and existing_report.reason = p_reason
    and existing_report.status = 'open'
  limit 1;
  if found then
    v_profile_muted := p_reason = 'prostitution-escorte' and (
      v_target.status = 'suspended'
      or exists (
        select 1 from public.member_auto_mutes as mute
        where mute.profile_id = v_target.id
      )
    );
    return query select v_existing.id, v_existing.status, v_profile_muted;
    return;
  end if;

  -- Anti-spam raisonnable : 5 signalements par 24 heures.
  if (
    select count(*) from public.member_reports
    where reporter_id = v_reporter_id
      and created_at > now() - interval '24 hours'
  ) >= 5 then
    raise exception 'Tu as envoyé plusieurs signalements récemment. Réessaie plus tard.'
      using errcode = '54000';
  end if;

  insert into public.member_reports (reporter_id, reported_id, reason, detail)
  values (v_reporter_id, p_target_id, p_reason, trim(coalesce(p_detail, '')))
  returning * into v_report;

  -- Signalement escorte/prostitution : un membre ordinaire approuvé est mis
  -- en sourdine immédiatement (statut suspended, qui coupe Découverte,
  -- matchs, albums privés et chat) en attendant l'évaluation de l'équipe.
  -- Un admin/modérateur n'est jamais mis en sourdine automatiquement.
  if p_reason = 'prostitution-escorte' then
    if v_target.role = 'member' and v_target.status = 'approved' then
      perform set_config('envies.admin_rpc', '1', true);
      update public.member_profiles
      set status = 'suspended'
      where id = v_target.id;
      insert into public.member_auto_mutes (profile_id, report_id, reason)
      values (v_target.id, v_report.id, 'prostitution-escorte')
      on conflict (profile_id) do nothing;
      insert into public.moderation_log (
        actor_id, actor_role, action, target_type, target_id, target_pseudo, note
      ) values (
        null, 'system', 'profil mis en sourdine automatiquement',
        'profile', v_target.id, left(v_target.pseudo, 30),
        'Signalement escorte/prostitution en attente d’évaluation'
      );
      v_profile_muted := true;
    elsif v_target.status = 'suspended' or exists (
      select 1 from public.member_auto_mutes as mute where mute.profile_id = v_target.id
    ) then
      v_profile_muted := true;
    end if;
  end if;

  return query select v_report.id, v_report.status, v_profile_muted;
end;
$$;

-- ---------------------------------------------------------------------------
-- Tableau de bord et listes admin
-- ---------------------------------------------------------------------------
create or replace function public.admin_dashboard()
returns table (
  pending_profiles bigint,
  pending_media bigint,
  open_reports bigint,
  approved_members bigint,
  suspended_members bigint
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
    (select count(*) from public.member_profiles where status = 'suspended');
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
  updated_at timestamptz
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
    profile.id,
    profile.pseudo,
    profile.age,
    profile.city,
    profile.bio,
    profile.intention,
    profile.desires,
    profile.limits_text,
    profile.discretion,
    profile.desires_visibility,
    profile.status,
    profile.role,
    profile.private_unlock_on_match,
    profile.private_requests_enabled,
    profile.created_at,
    profile.updated_at
  from public.member_profiles as profile
  where (p_status = 'all' or profile.status = p_status)
    and (v_search = '' or profile.pseudo ilike '%' || v_search || '%')
  order by
    case when profile.status = 'pending' then 0 else 1 end,
    profile.created_at asc
  limit v_limit;
end;
$$;

drop function if exists public.admin_list_pending_media(integer);
create function public.admin_list_pending_media(p_limit integer default 50)
returns table (
  media_id uuid,
  owner_id uuid,
  owner_pseudo text,
  owner_status text,
  media_type text,
  visibility text,
  status text,
  storage_path text,
  duration_seconds integer,
  created_at timestamptz
)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_limit integer := least(greatest(coalesce(p_limit, 50), 1), 100);
begin
  perform public.require_team_role();
  return query
  select
    media.id,
    media.owner_id,
    owner_profile.pseudo,
    owner_profile.status,
    media.media_type,
    media.visibility,
    media.status,
    media.storage_path,
    media.duration_seconds,
    media.created_at
  from public.member_media as media
  join public.member_profiles as owner_profile
    on owner_profile.id = media.owner_id
  where media.status = 'pending'
  order by media.created_at asc
  limit v_limit;
end;
$$;

drop function if exists public.admin_list_reports(text, integer);
create function public.admin_list_reports(
  p_status text default 'open',
  p_limit integer default 50
)
returns table (
  report_id uuid,
  reporter_id uuid,
  reporter_pseudo text,
  reported_id uuid,
  reported_pseudo text,
  reported_status text,
  reported_role text,
  reason text,
  detail text,
  status text,
  created_at timestamptz,
  reviewed_at timestamptz,
  reported_auto_muted boolean,
  open_escorte_reports bigint
)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_limit integer := least(greatest(coalesce(p_limit, 50), 1), 100);
begin
  perform public.require_team_role();
  if p_status not in ('all', 'open', 'resolved', 'dismissed') then
    raise exception 'Statut de signalement inconnu' using errcode = '22023';
  end if;

  return query
  select
    report.id,
    report.reporter_id,
    reporter.pseudo,
    report.reported_id,
    reported.pseudo,
    reported.status,
    reported.role,
    report.reason,
    report.detail,
    report.status,
    report.created_at,
    report.reviewed_at,
    exists (
      select 1 from public.member_auto_mutes as auto_mute
      where auto_mute.profile_id = reported.id
    ),
    (
      select count(*) from public.member_reports as escorte_report
      where escorte_report.reported_id = reported.id
        and escorte_report.reason = 'prostitution-escorte'
        and escorte_report.status = 'open'
    )
  from public.member_reports as report
  join public.member_profiles as reporter on reporter.id = report.reporter_id
  join public.member_profiles as reported on reported.id = report.reported_id
  where p_status = 'all' or report.status = p_status
  order by
    case when report.status = 'open' then 0 else 1 end,
    report.created_at asc
  limit v_limit;
end;
$$;

drop function if exists public.admin_list_moderation_log(integer);
create function public.admin_list_moderation_log(p_limit integer default 50)
returns table (
  log_id uuid,
  actor_id uuid,
  actor_pseudo text,
  actor_role text,
  action text,
  target_type text,
  target_id uuid,
  target_pseudo text,
  note text,
  created_at timestamptz
)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_limit integer := least(greatest(coalesce(p_limit, 50), 1), 100);
begin
  perform public.require_team_role();
  return query
  select
    log.id,
    log.actor_id,
    case when log.actor_role = 'system' then 'Système' else coalesce(actor.pseudo, 'Compte supprimé') end,
    log.actor_role,
    log.action,
    log.target_type,
    log.target_id,
    log.target_pseudo,
    log.note,
    log.created_at
  from public.moderation_log as log
  left join public.member_profiles as actor on actor.id = log.actor_id
  order by log.created_at desc
  limit v_limit;
end;
$$;

-- ---------------------------------------------------------------------------
-- Actions admin : profils, rôles, médias, signalements
-- ---------------------------------------------------------------------------
create or replace function public.admin_set_profile_status(
  p_profile_id uuid,
  p_status text,
  p_note text default ''
)
returns table (profile_id uuid, status text)
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor_role text := public.require_team_role();
  v_target public.member_profiles%rowtype;
  v_action text;
begin
  if p_status not in ('approved', 'rejected', 'suspended') then
    raise exception 'Statut demandé inconnu' using errcode = '22023';
  end if;

  select * into v_target
  from public.member_profiles
  where id = p_profile_id
  for update;
  if not found then
    raise exception 'Profil introuvable' using errcode = '22023';
  end if;

  if v_target.id = auth.uid() and p_status in ('rejected', 'suspended') then
    raise exception 'Tu ne peux pas te refuser ou te suspendre toi-même'
      using errcode = '42501';
  end if;
  if v_actor_role = 'moderator' and v_target.role in ('admin', 'moderator') then
    raise exception 'Un modérateur ne peut pas modérer un administrateur ou un autre modérateur'
      using errcode = '42501';
  end if;
  if p_status = 'suspended'
     and v_target.role = 'admin'
     and v_target.status = 'approved'
     and (
       select count(*) from public.member_profiles as admin_profile
       where admin_profile.role = 'admin' and admin_profile.status = 'approved'
     ) <= 1 then
    raise exception 'Impossible de suspendre le dernier administrateur approuvé'
      using errcode = '42501';
  end if;

  if v_target.status = p_status then
    -- Une décision manuelle de l'équipe remplace la sourdine automatique :
    -- le rejet ultérieur d'un signalement ne réactivera pas ce profil.
    delete from public.member_auto_mutes as mute where mute.profile_id = v_target.id;
    return query select v_target.id, v_target.status;
    return;
  end if;

  perform set_config('envies.admin_rpc', '1', true);
  update public.member_profiles
  set status = p_status
  where id = v_target.id
  returning * into v_target;
  delete from public.member_auto_mutes as mute where mute.profile_id = v_target.id;

  v_action := case p_status
    when 'approved' then 'profil approuvé'
    when 'rejected' then 'profil refusé'
    when 'suspended' then 'profil suspendu'
  end;
  perform public.write_moderation_log(
    v_actor_role, v_action, 'profile', v_target.id, v_target.pseudo,
    coalesce(p_note, '')
  );

  return query select v_target.id, v_target.status;
end;
$$;

create or replace function public.admin_set_member_role(
  p_profile_id uuid,
  p_role text
)
returns table (profile_id uuid, role text)
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor_role text := public.require_admin_role();
  v_target public.member_profiles%rowtype;
  v_action text;
begin
  if p_role not in ('member', 'moderator') then
    raise exception 'Rôle demandé inconnu' using errcode = '22023';
  end if;
  if p_profile_id = auth.uid() then
    raise exception 'Tu ne peux pas changer ton propre rôle'
      using errcode = '42501';
  end if;

  select * into v_target
  from public.member_profiles
  where id = p_profile_id
  for update;
  if not found then
    raise exception 'Profil introuvable' using errcode = '22023';
  end if;
  if v_target.role = 'admin' then
    raise exception 'Le rôle d’un administrateur ne peut pas être retiré ici'
      using errcode = '42501';
  end if;
  if p_role = 'moderator' and v_target.status <> 'approved' then
    raise exception 'Seul un membre approuvé peut devenir modérateur'
      using errcode = '22023';
  end if;
  if v_target.role = p_role then
    return query select v_target.id, v_target.role;
    return;
  end if;

  perform set_config('envies.admin_rpc', '1', true);
  update public.member_profiles
  set role = p_role
  where id = v_target.id
  returning * into v_target;

  v_action := case p_role
    when 'moderator' then 'promu modérateur'
    else 'modérateur retiré'
  end;
  perform public.write_moderation_log(
    v_actor_role, v_action, 'role', v_target.id, v_target.pseudo, ''
  );

  return query select v_target.id, v_target.role;
end;
$$;

create or replace function public.admin_review_media(
  p_media_id uuid,
  p_status text,
  p_note text default ''
)
returns table (media_id uuid, status text)
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor_role text := public.require_team_role();
  v_media public.member_media%rowtype;
  v_owner_pseudo text;
  v_action text;
begin
  if p_status not in ('approved', 'rejected') then
    raise exception 'Décision média inconnue' using errcode = '22023';
  end if;

  select * into v_media
  from public.member_media
  where id = p_media_id
  for update;
  if not found then
    raise exception 'Média introuvable' using errcode = '22023';
  end if;
  if v_media.status <> 'pending' then
    raise exception 'Ce média a déjà été modéré' using errcode = '22023';
  end if;

  select pseudo into v_owner_pseudo
  from public.member_profiles
  where id = v_media.owner_id;

  perform set_config('envies.admin_rpc', '1', true);
  update public.member_media
  set status = p_status,
      reviewed_by = auth.uid(),
      reviewed_at = now()
  where id = v_media.id
  returning * into v_media;

  v_action := case
    when v_media.media_type = 'video' and p_status = 'approved' then 'vidéo privée approuvée'
    when v_media.media_type = 'video' then 'vidéo privée refusée'
    when v_media.visibility = 'public' and p_status = 'approved' then 'photo publique approuvée'
    when v_media.visibility = 'public' then 'photo publique refusée'
    when p_status = 'approved' then 'photo privée approuvée'
    else 'photo privée refusée'
  end;
  perform public.write_moderation_log(
    v_actor_role, v_action, 'media', v_media.id,
    coalesce(v_owner_pseudo, ''), coalesce(p_note, '')
  );

  return query select v_media.id, v_media.status;
end;
$$;

drop function if exists public.admin_review_report(uuid, text, text);
create function public.admin_review_report(
  p_report_id uuid,
  p_action text,
  p_note text default ''
)
returns table (
  report_id uuid,
  status text,
  profile_status text,
  profile_reactivated boolean
)
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor_role text := public.require_team_role();
  v_report public.member_reports%rowtype;
  v_reported public.member_profiles%rowtype;
  v_new_status text;
  v_log_action text;
  v_auto_muted boolean := false;
  v_other_open_escorte bigint := 0;
  v_reactivated boolean := false;
begin
  if p_action not in ('resolved', 'dismissed', 'suspend') then
    raise exception 'Action de signalement inconnue' using errcode = '22023';
  end if;

  select * into v_report
  from public.member_reports
  where id = p_report_id
  for update;
  if not found then
    raise exception 'Signalement introuvable' using errcode = '22023';
  end if;
  if v_report.status <> 'open' then
    raise exception 'Ce signalement a déjà été traité' using errcode = '22023';
  end if;

  select * into v_reported
  from public.member_profiles
  where id = v_report.reported_id
  for update;
  if not found then
    raise exception 'Membre signalé introuvable' using errcode = '22023';
  end if;

  select exists (
    select 1 from public.member_auto_mutes as mute
    where mute.profile_id = v_reported.id
  ) into v_auto_muted;

  if p_action = 'suspend' then
    if v_reported.id = auth.uid() then
      raise exception 'Tu ne peux pas te suspendre toi-même'
        using errcode = '42501';
    end if;
    if v_actor_role = 'moderator' and v_reported.role in ('admin', 'moderator') then
      raise exception 'Un modérateur ne peut pas suspendre un administrateur ou un autre modérateur'
        using errcode = '42501';
    end if;
    if v_reported.role = 'admin'
       and v_reported.status = 'approved'
       and (
         select count(*) from public.member_profiles as admin_profile
         where admin_profile.role = 'admin' and admin_profile.status = 'approved'
       ) <= 1 then
      raise exception 'Impossible de suspendre le dernier administrateur approuvé'
        using errcode = '42501';
    end if;

    perform set_config('envies.admin_rpc', '1', true);
    update public.member_profiles
    set status = 'suspended'
    where id = v_reported.id
    returning * into v_reported;
    delete from public.member_auto_mutes as mute where mute.profile_id = v_reported.id;
    perform public.write_moderation_log(
      v_actor_role,
      case when v_report.reason = 'prostitution-escorte'
        then 'exclusion confirmée après signalement escorte'
        else 'profil suspendu après signalement' end,
      'profile', v_reported.id, v_reported.pseudo, coalesce(p_note, '')
    );
    v_new_status := 'resolved';
    v_log_action := case when v_report.reason = 'prostitution-escorte'
      then 'signalement escorte traité avec exclusion'
      else 'signalement traité avec suspension' end;
  elsif p_action = 'resolved' then
    -- Marquer traité un signalement escorte qui a mis le profil en sourdine
    -- confirme l'exclusion : le profil reste suspendu.
    if v_report.reason = 'prostitution-escorte' and v_auto_muted then
      perform set_config('envies.admin_rpc', '1', true);
      update public.member_profiles
      set status = 'suspended'
      where id = v_reported.id
      returning * into v_reported;
      delete from public.member_auto_mutes as mute where mute.profile_id = v_reported.id;
      perform public.write_moderation_log(
        v_actor_role, 'exclusion confirmée après signalement escorte',
        'profile', v_reported.id, v_reported.pseudo, coalesce(p_note, '')
      );
      v_log_action := 'signalement escorte traité avec exclusion';
    else
      v_log_action := 'signalement marqué traité';
    end if;
    v_new_status := 'resolved';
  else
    v_new_status := 'dismissed';
    v_log_action := 'signalement rejeté';
    if v_report.reason = 'prostitution-escorte' and v_auto_muted then
      select count(*) into v_other_open_escorte
      from public.member_reports as other_report
      where other_report.reported_id = v_reported.id
        and other_report.reason = 'prostitution-escorte'
        and other_report.status = 'open'
        and other_report.id <> v_report.id;
      if v_other_open_escorte = 0
         and v_reported.role = 'member'
         and v_reported.status = 'suspended' then
        perform set_config('envies.admin_rpc', '1', true);
        update public.member_profiles
        set status = 'approved'
        where id = v_reported.id
        returning * into v_reported;
        delete from public.member_auto_mutes as mute where mute.profile_id = v_reported.id;
        v_reactivated := true;
        perform public.write_moderation_log(
          v_actor_role, 'profil réactivé après rejet du signalement escorte',
          'profile', v_reported.id, v_reported.pseudo, coalesce(p_note, '')
        );
        v_log_action := 'signalement escorte rejeté et profil réactivé';
      elsif v_other_open_escorte > 0 then
        v_log_action := 'signalement escorte rejeté, profil encore en sourdine';
      else
        delete from public.member_auto_mutes as mute where mute.profile_id = v_reported.id;
      end if;
    end if;
  end if;

  update public.member_reports
  set status = v_new_status,
      reviewed_by = auth.uid(),
      reviewed_at = now(),
      updated_at = now()
  where id = v_report.id
  returning * into v_report;

  perform public.write_moderation_log(
    v_actor_role, v_log_action, 'report', v_report.id,
    v_reported.pseudo, coalesce(p_note, '')
  );

  return query select
    v_report.id, v_report.status, v_reported.status, v_reactivated;
end;
$$;

-- ---------------------------------------------------------------------------
-- Droits d’exécution minimaux
-- ---------------------------------------------------------------------------
revoke all on function public.phase3_ready() from public, anon;
revoke all on function public.report_member(uuid, text, text) from public, anon;
revoke all on function public.admin_dashboard() from public, anon;
revoke all on function public.admin_list_profiles(text, text, integer) from public, anon;
revoke all on function public.admin_list_pending_media(integer) from public, anon;
revoke all on function public.admin_list_reports(text, integer) from public, anon;
revoke all on function public.admin_list_moderation_log(integer) from public, anon;
revoke all on function public.admin_set_profile_status(uuid, text, text) from public, anon;
revoke all on function public.admin_set_member_role(uuid, text) from public, anon;
revoke all on function public.admin_review_media(uuid, text, text) from public, anon;
revoke all on function public.admin_review_report(uuid, text, text) from public, anon;

grant execute on function public.phase3_ready() to authenticated;
grant execute on function public.report_member(uuid, text, text) to authenticated;
grant execute on function public.admin_dashboard() to authenticated;
grant execute on function public.admin_list_profiles(text, text, integer) to authenticated;
grant execute on function public.admin_list_pending_media(integer) to authenticated;
grant execute on function public.admin_list_reports(text, integer) to authenticated;
grant execute on function public.admin_list_moderation_log(integer) to authenticated;
grant execute on function public.admin_set_profile_status(uuid, text, text) to authenticated;
grant execute on function public.admin_set_member_role(uuid, text) to authenticated;
grant execute on function public.admin_review_media(uuid, text, text) to authenticated;
grant execute on function public.admin_review_report(uuid, text, text) to authenticated;

select 'Envies secretes phase 3 prete' as resultat;
