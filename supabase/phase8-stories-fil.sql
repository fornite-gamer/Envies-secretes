-- Envies secrètes — Phase 8 : stories (24 h) et fil social modérés
-- À exécuter dans une NOUVELLE requête du SQL Editor Supabase, après les
-- phases 1 à 7. Idempotent.
-- Résultat attendu : « Envies secretes phase 8 stories fil prete »
--
-- Règles : rien n'est visible avant approbation de l'équipe (publication,
-- story et commentaire démarrent « pending »). Une story expire 24 h après
-- son approbation. La photo jointe doit être une photo publique DÉJÀ
-- approuvée du membre (visage visible, aucun nu, déjà modérée) : aucun
-- nouveau média public non modéré. Aucune prostitution/escorte : le
-- signalement dédié masque le contenu immédiatement et l'interface
-- enchaîne le signalement membre existant (sourdine immédiate).
-- Anti-spam serveur. Aucun courriel retourné. Blocages respectés.

create table if not exists public.social_posts (
  id uuid primary key default gen_random_uuid(),
  author_id uuid not null references public.member_profiles(id) on delete cascade,
  kind text not null check (kind in ('story', 'post')),
  body text not null default '' check (char_length(body) <= 500),
  media_id uuid references public.member_media(id) on delete set null,
  status text not null default 'pending'
    check (status in ('pending', 'approved', 'rejected', 'hidden')),
  expires_at timestamptz,
  reviewed_by uuid references public.member_profiles(id) on delete set null,
  reviewed_at timestamptz,
  created_at timestamptz not null default now(),
  check (char_length(trim(body)) >= 1 or media_id is not null)
);
create index if not exists social_posts_feed_idx
  on public.social_posts (status, kind, created_at desc);
create index if not exists social_posts_author_idx
  on public.social_posts (author_id, created_at desc);

create table if not exists public.social_likes (
  post_id uuid not null references public.social_posts(id) on delete cascade,
  member_id uuid not null references public.member_profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (post_id, member_id)
);

create table if not exists public.social_comments (
  id uuid primary key default gen_random_uuid(),
  post_id uuid not null references public.social_posts(id) on delete cascade,
  author_id uuid not null references public.member_profiles(id) on delete cascade,
  body text not null check (char_length(trim(body)) between 1 and 300),
  status text not null default 'pending'
    check (status in ('pending', 'approved', 'rejected', 'hidden')),
  reviewed_by uuid references public.member_profiles(id) on delete set null,
  reviewed_at timestamptz,
  created_at timestamptz not null default now()
);
create index if not exists social_comments_post_idx
  on public.social_comments (post_id, status, created_at asc);

create table if not exists public.social_reports (
  id uuid primary key default gen_random_uuid(),
  reporter_id uuid not null references public.member_profiles(id) on delete cascade,
  post_id uuid references public.social_posts(id) on delete cascade,
  comment_id uuid references public.social_comments(id) on delete cascade,
  reason text not null check (reason in (
    'faux-profil','harcelement','media-interdit','mineur-soupconne',
    'prostitution-escorte','spam-arnaque','autre')),
  detail text not null default '' check (char_length(detail) <= 500),
  status text not null default 'open' check (status in ('open','resolved','dismissed')),
  reviewed_by uuid references public.member_profiles(id) on delete set null,
  reviewed_at timestamptz,
  created_at timestamptz not null default now(),
  check ((post_id is null) <> (comment_id is null))
);
create index if not exists social_reports_open_idx
  on public.social_reports (status, created_at desc);

alter table public.social_posts enable row level security;
alter table public.social_likes enable row level security;
alter table public.social_comments enable row level security;
alter table public.social_reports enable row level security;
revoke all on public.social_posts from public, anon, authenticated;
revoke all on public.social_likes from public, anon, authenticated;
revoke all on public.social_comments from public, anon, authenticated;
revoke all on public.social_reports from public, anon, authenticated;

-- Le journal de modération accepte les nouveaux types de cibles.
alter table public.moderation_log
  drop constraint if exists moderation_log_target_type_check;
alter table public.moderation_log
  add constraint moderation_log_target_type_check
  check (target_type in ('profile','media','report','role','post','comment','group','group_message','call'));

create or replace function public.phase8_ready()
returns boolean language sql stable security definer set search_path = ''
as $$ select true $$;

create or replace function public.create_social_post(
  p_kind text, p_body text, p_media_id uuid default null
)
returns table (post_id uuid, post_status text)
language plpgsql security definer set search_path = ''
as $$
declare
  v_uid uuid := public.require_approved_member();
  v_body text := trim(coalesce(p_body, ''));
  v_id uuid;
begin
  if p_kind not in ('story', 'post') then
    raise exception 'Type de publication invalide' using errcode = '22023';
  end if;
  if char_length(v_body) > 500 then
    raise exception 'Texte trop long (500 caractères maximum)' using errcode = '22023';
  end if;
  if char_length(v_body) < 1 and p_media_id is null then
    raise exception 'Écris un texte ou choisis une de tes photos publiques approuvées'
      using errcode = '22023';
  end if;
  if p_media_id is not null and not exists (
    select 1 from public.member_media as mm
    where mm.id = p_media_id and mm.owner_id = v_uid
      and mm.media_type = 'photo' and mm.visibility = 'public'
      and mm.status = 'approved'
  ) then
    raise exception 'La photo doit être une de tes photos publiques déjà approuvées (visage visible, aucun nu)'
      using errcode = '22023';
  end if;
  if (select count(*) from public.social_posts as sp
      where sp.author_id = v_uid and sp.created_at > now() - interval '1 hour') >= 5 then
    raise exception 'Tu as publié plusieurs fois récemment. Réessaie plus tard.'
      using errcode = '54000';
  end if;
  if (select count(*) from public.social_posts as sp
      where sp.author_id = v_uid and sp.status = 'pending') >= 5 then
    raise exception 'Tu as déjà 5 publications en attente de modération.'
      using errcode = '54000';
  end if;
  insert into public.social_posts as sp (author_id, kind, body, media_id)
  values (v_uid, p_kind, v_body, p_media_id)
  returning sp.id into v_id;
  return query select v_id, 'pending'::text;
end;
$$;

drop function if exists public.list_social_feed(text, integer);
create function public.list_social_feed(p_kind text default 'post', p_limit integer default 30)
returns table (
  post_id uuid, author_id uuid, pseudo text, age integer, city text,
  is_premium boolean, kind text, body text, photo_path text,
  like_count bigint, comment_count bigint, liked_by_me boolean,
  created_at timestamptz, expires_at timestamptz
)
language plpgsql stable security definer set search_path = ''
as $$
declare v_uid uuid := public.require_approved_member();
begin
  return query
  select sp.id, sp.author_id, mp.pseudo, mp.age, mp.city,
    public.is_premium_member(mp.id), sp.kind, sp.body, mm.storage_path,
    (select count(*) from public.social_likes as sl where sl.post_id = sp.id),
    (select count(*) from public.social_comments as sc
      where sc.post_id = sp.id and sc.status = 'approved'),
    exists (select 1 from public.social_likes as sl2
      where sl2.post_id = sp.id and sl2.member_id = v_uid),
    sp.created_at, sp.expires_at
  from public.social_posts as sp
  join public.member_profiles as mp on mp.id = sp.author_id and mp.status = 'approved'
  left join public.member_media as mm
    on mm.id = sp.media_id and mm.status = 'approved'
    and mm.visibility = 'public' and mm.media_type = 'photo'
  where sp.status = 'approved'
    and sp.kind = case when p_kind = 'story' then 'story' else 'post' end
    and (sp.kind <> 'story' or sp.expires_at > now())
    and not exists (
      select 1 from public.member_blocks as mb
      where (mb.blocker_id = v_uid and mb.blocked_id = sp.author_id)
         or (mb.blocker_id = sp.author_id and mb.blocked_id = v_uid)
    )
  order by sp.created_at desc
  limit least(greatest(coalesce(p_limit, 30), 1), 50);
end;
$$;

create or replace function public.my_social_posts()
returns table (
  post_id uuid, kind text, body text, post_status text,
  created_at timestamptz, expires_at timestamptz
)
language plpgsql stable security definer set search_path = ''
as $$
declare v_uid uuid := public.require_approved_member();
begin
  return query
  select sp.id, sp.kind, sp.body, sp.status, sp.created_at, sp.expires_at
  from public.social_posts as sp
  where sp.author_id = v_uid
  order by sp.created_at desc limit 30;
end;
$$;

create or replace function public.delete_my_social_post(p_post_id uuid)
returns boolean
language plpgsql security definer set search_path = ''
as $$
declare v_uid uuid := public.require_approved_member();
begin
  delete from public.social_posts as sp
  where sp.id = p_post_id and sp.author_id = v_uid;
  return found;
end;
$$;

create or replace function public.toggle_social_like(p_post_id uuid)
returns boolean
language plpgsql security definer set search_path = ''
as $$
declare v_uid uuid := public.require_approved_member();
begin
  if not exists (
    select 1 from public.social_posts as sp
    join public.member_profiles as mp on mp.id = sp.author_id and mp.status = 'approved'
    where sp.id = p_post_id and sp.status = 'approved'
      and (sp.kind <> 'story' or sp.expires_at > now())
  ) then
    raise exception 'Publication introuvable' using errcode = '22023';
  end if;
  if exists (select 1 from public.social_likes as sl
             where sl.post_id = p_post_id and sl.member_id = v_uid) then
    delete from public.social_likes as sl
    where sl.post_id = p_post_id and sl.member_id = v_uid;
    return false;
  end if;
  insert into public.social_likes as sl (post_id, member_id) values (p_post_id, v_uid);
  return true;
end;
$$;

create or replace function public.create_social_comment(p_post_id uuid, p_body text)
returns table (comment_id uuid, comment_status text)
language plpgsql security definer set search_path = ''
as $$
declare
  v_uid uuid := public.require_approved_member();
  v_body text := trim(coalesce(p_body, ''));
  v_id uuid;
begin
  if char_length(v_body) not between 1 and 300 then
    raise exception 'Commentaire de 1 à 300 caractères' using errcode = '22023';
  end if;
  if not exists (
    select 1 from public.social_posts as sp
    where sp.id = p_post_id and sp.status = 'approved' and sp.kind = 'post'
  ) then
    raise exception 'Publication introuvable' using errcode = '22023';
  end if;
  if (select count(*) from public.social_comments as sc
      where sc.author_id = v_uid and sc.created_at > now() - interval '1 hour') >= 20 then
    raise exception 'Tu as commenté plusieurs fois récemment. Réessaie plus tard.'
      using errcode = '54000';
  end if;
  insert into public.social_comments as sc (post_id, author_id, body)
  values (p_post_id, v_uid, v_body) returning sc.id into v_id;
  return query select v_id, 'pending'::text;
end;
$$;

create or replace function public.list_social_comments(p_post_id uuid)
returns table (
  comment_id uuid, author_id uuid, pseudo text, body text, created_at timestamptz
)
language plpgsql stable security definer set search_path = ''
as $$
declare v_uid uuid := public.require_approved_member();
begin
  return query
  select sc.id, sc.author_id, mp.pseudo, sc.body, sc.created_at
  from public.social_comments as sc
  join public.member_profiles as mp on mp.id = sc.author_id and mp.status = 'approved'
  where sc.post_id = p_post_id and sc.status = 'approved'
    and not exists (
      select 1 from public.member_blocks as mb
      where (mb.blocker_id = v_uid and mb.blocked_id = sc.author_id)
         or (mb.blocker_id = sc.author_id and mb.blocked_id = v_uid)
    )
  order by sc.created_at asc limit 100;
end;
$$;

create or replace function public.report_social_content(
  p_post_id uuid, p_comment_id uuid, p_reason text, p_detail text default ''
)
returns boolean
language plpgsql security definer set search_path = ''
as $$
declare
  v_uid uuid := public.require_approved_member();
  v_author uuid;
begin
  if p_reason not in ('faux-profil','harcelement','media-interdit',
      'mineur-soupconne','prostitution-escorte','spam-arnaque','autre') then
    raise exception 'Choisis une raison de signalement' using errcode = '22023';
  end if;
  if (p_post_id is null) = (p_comment_id is null) then
    raise exception 'Contenu à signaler invalide' using errcode = '22023';
  end if;
  if p_post_id is not null then
    select sp.author_id into v_author from public.social_posts as sp where sp.id = p_post_id;
  else
    select sc.author_id into v_author from public.social_comments as sc where sc.id = p_comment_id;
  end if;
  if v_author is null or v_author = v_uid then
    raise exception 'Tu ne peux pas signaler ton propre contenu' using errcode = '22023';
  end if;
  if (select count(*) from public.social_reports as sr
      where sr.reporter_id = v_uid and sr.created_at > now() - interval '24 hours') >= 10 then
    raise exception 'Tu as envoyé plusieurs signalements récemment. Réessaie plus tard.'
      using errcode = '54000';
  end if;
  insert into public.social_reports as sr (reporter_id, post_id, comment_id, reason, detail)
  values (v_uid, p_post_id, p_comment_id, p_reason, left(coalesce(p_detail, ''), 500));
  -- Escorte/prostitution : contenu masqué immédiatement, en attendant l'équipe.
  if p_reason = 'prostitution-escorte' then
    update public.social_posts as sp set status = 'hidden'
    where sp.id = p_post_id and sp.status = 'approved';
    update public.social_comments as sc set status = 'hidden'
    where sc.id = p_comment_id and sc.status = 'approved';
  end if;
  return true;
end;
$$;

-- Admin / modération -------------------------------------------------------
create or replace function public.admin_list_pending_social(p_limit integer default 50)
returns table (
  item_id uuid, item_type text, author_id uuid, pseudo text, kind text,
  body text, photo_path text, created_at timestamptz
)
language plpgsql stable security definer set search_path = ''
as $$
begin
  perform public.require_team_role();
  return query
  select sp.id, 'post'::text, sp.author_id, mp.pseudo, sp.kind, sp.body,
    mm.storage_path, sp.created_at
  from public.social_posts as sp
  join public.member_profiles as mp on mp.id = sp.author_id
  left join public.member_media as mm on mm.id = sp.media_id
  where sp.status in ('pending', 'hidden')
  union all
  select sc.id, 'comment'::text, sc.author_id, mp2.pseudo, 'comment'::text,
    sc.body, null::text, sc.created_at
  from public.social_comments as sc
  join public.member_profiles as mp2 on mp2.id = sc.author_id
  where sc.status in ('pending', 'hidden')
  order by created_at asc
  limit least(greatest(coalesce(p_limit, 50), 1), 100);
end;
$$;

create or replace function public.admin_review_social(
  p_item_id uuid, p_item_type text, p_decision text, p_note text default ''
)
returns boolean
language plpgsql security definer set search_path = ''
as $$
declare
  v_role text := public.require_team_role();
  v_pseudo text;
  v_kind text;
begin
  if p_decision not in ('approved', 'rejected', 'hidden') then
    raise exception 'Décision invalide' using errcode = '22023';
  end if;
  if p_item_type = 'post' then
    select mp.pseudo, sp.kind into v_pseudo, v_kind
    from public.social_posts as sp
    join public.member_profiles as mp on mp.id = sp.author_id
    where sp.id = p_item_id;
    if v_pseudo is null then raise exception 'Publication introuvable' using errcode = '22023'; end if;
    update public.social_posts as sp
    set status = p_decision, reviewed_by = auth.uid(), reviewed_at = now(),
        expires_at = case
          when p_decision = 'approved' and sp.kind = 'story'
            then now() + interval '24 hours'
          else sp.expires_at end
    where sp.id = p_item_id;
  elsif p_item_type = 'comment' then
    select mp.pseudo into v_pseudo
    from public.social_comments as sc
    join public.member_profiles as mp on mp.id = sc.author_id
    where sc.id = p_item_id;
    if v_pseudo is null then raise exception 'Commentaire introuvable' using errcode = '22023'; end if;
    update public.social_comments as sc
    set status = p_decision, reviewed_by = auth.uid(), reviewed_at = now()
    where sc.id = p_item_id;
    v_kind := 'comment';
  else
    raise exception 'Type invalide' using errcode = '22023';
  end if;
  perform public.write_moderation_log(
    v_role, 'social_' || coalesce(v_kind, p_item_type) || '_' || p_decision,
    case when p_item_type = 'post' then 'post' else 'comment' end,
    p_item_id, coalesce(v_pseudo, ''), left(coalesce(p_note, ''), 500));
  return true;
end;
$$;

create or replace function public.admin_list_social_reports(p_limit integer default 50)
returns table (
  report_id uuid, reason text, detail text, post_id uuid, comment_id uuid,
  author_id uuid, author_pseudo text, content_body text, created_at timestamptz
)
language plpgsql stable security definer set search_path = ''
as $$
begin
  perform public.require_team_role();
  return query
  select sr.id, sr.reason, sr.detail, sr.post_id, sr.comment_id,
    coalesce(sp.author_id, sc.author_id),
    coalesce(mp.pseudo, ''),
    coalesce(sp.body, sc.body, ''),
    sr.created_at
  from public.social_reports as sr
  left join public.social_posts as sp on sp.id = sr.post_id
  left join public.social_comments as sc on sc.id = sr.comment_id
  left join public.member_profiles as mp
    on mp.id = coalesce(sp.author_id, sc.author_id)
  where sr.status = 'open'
  order by sr.created_at asc
  limit least(greatest(coalesce(p_limit, 50), 1), 100);
end;
$$;

create or replace function public.admin_review_social_report(
  p_report_id uuid, p_decision text, p_note text default ''
)
returns boolean
language plpgsql security definer set search_path = ''
as $$
declare v_role text := public.require_team_role(); v_pseudo text;
begin
  if p_decision not in ('resolved', 'dismissed') then
    raise exception 'Décision invalide' using errcode = '22023';
  end if;
  select mp.pseudo into v_pseudo
  from public.social_reports as sr
  left join public.social_posts as sp on sp.id = sr.post_id
  left join public.social_comments as sc on sc.id = sr.comment_id
  left join public.member_profiles as mp
    on mp.id = coalesce(sp.author_id, sc.author_id)
  where sr.id = p_report_id;
  update public.social_reports as sr
  set status = p_decision, reviewed_by = auth.uid(), reviewed_at = now()
  where sr.id = p_report_id and sr.status = 'open';
  if not found then raise exception 'Signalement introuvable' using errcode = '22023'; end if;
  perform public.write_moderation_log(v_role, 'social_report_' || p_decision,
    'report', p_report_id, coalesce(v_pseudo, ''), left(coalesce(p_note, ''), 500));
  return true;
end;
$$;

revoke all on function public.phase8_ready() from public, anon;
revoke all on function public.create_social_post(text, text, uuid) from public, anon;
revoke all on function public.list_social_feed(text, integer) from public, anon;
revoke all on function public.my_social_posts() from public, anon;
revoke all on function public.delete_my_social_post(uuid) from public, anon;
revoke all on function public.toggle_social_like(uuid) from public, anon;
revoke all on function public.create_social_comment(uuid, text) from public, anon;
revoke all on function public.list_social_comments(uuid) from public, anon;
revoke all on function public.report_social_content(uuid, uuid, text, text) from public, anon;
revoke all on function public.admin_list_pending_social(integer) from public, anon;
revoke all on function public.admin_review_social(uuid, text, text, text) from public, anon;
revoke all on function public.admin_list_social_reports(integer) from public, anon;
revoke all on function public.admin_review_social_report(uuid, text, text) from public, anon;
grant execute on function public.phase8_ready() to authenticated;
grant execute on function public.create_social_post(text, text, uuid) to authenticated;
grant execute on function public.list_social_feed(text, integer) to authenticated;
grant execute on function public.my_social_posts() to authenticated;
grant execute on function public.delete_my_social_post(uuid) to authenticated;
grant execute on function public.toggle_social_like(uuid) to authenticated;
grant execute on function public.create_social_comment(uuid, text) to authenticated;
grant execute on function public.list_social_comments(uuid) to authenticated;
grant execute on function public.report_social_content(uuid, uuid, text, text) to authenticated;
grant execute on function public.admin_list_pending_social(integer) to authenticated;
grant execute on function public.admin_review_social(uuid, text, text, text) to authenticated;
grant execute on function public.admin_list_social_reports(integer) to authenticated;
grant execute on function public.admin_review_social_report(uuid, text, text) to authenticated;

select 'Envies secretes phase 8 stories fil prete' as resultat;
