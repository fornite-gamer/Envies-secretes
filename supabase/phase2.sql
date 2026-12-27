-- Envies secrètes — Phase 2 : découverte, J’aime, matchs, blocages, photos, vidéos privées et demandes d’accès privé
-- À exécuter une fois dans le SQL Editor du projet Supabase Envies-secretes.
-- Script idempotent : il peut être relancé sans recréer les données existantes.

create extension if not exists pgcrypto;

-- Choix explicites du propriétaire, désactivés par défaut.
alter table public.member_profiles
  add column if not exists private_unlock_on_match boolean not null default false,
  add column if not exists private_requests_enabled boolean not null default false;

create table if not exists public.member_swipes (
  swiper_id uuid not null references public.member_profiles(id) on delete cascade,
  target_id uuid not null references public.member_profiles(id) on delete cascade,
  action text not null check (action in ('pass', 'like')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  primary key (swiper_id, target_id),
  check (swiper_id <> target_id)
);

create table if not exists public.member_matches (
  user_low_id uuid not null references public.member_profiles(id) on delete cascade,
  user_high_id uuid not null references public.member_profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (user_low_id, user_high_id),
  check (user_low_id < user_high_id)
);

create table if not exists public.member_blocks (
  blocker_id uuid not null references public.member_profiles(id) on delete cascade,
  blocked_id uuid not null references public.member_profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (blocker_id, blocked_id),
  check (blocker_id <> blocked_id)
);

create index if not exists member_swipes_target_action_idx
  on public.member_swipes (target_id, action, swiper_id);
create index if not exists member_matches_high_idx
  on public.member_matches (user_high_id, user_low_id);
create index if not exists member_blocks_blocked_idx
  on public.member_blocks (blocked_id, blocker_id);

alter table public.member_swipes enable row level security;
alter table public.member_matches enable row level security;
alter table public.member_blocks enable row level security;

-- Aucun accès direct aux tables depuis le navigateur. Les membres passent
-- uniquement par les fonctions RPC ci-dessous, qui filtrent les champs.
revoke all on public.member_swipes from public, anon, authenticated;
revoke all on public.member_matches from public, anon, authenticated;
revoke all on public.member_blocks from public, anon, authenticated;


create table if not exists public.private_access_requests (
  requester_id uuid not null references public.member_profiles(id) on delete cascade,
  owner_id uuid not null references public.member_profiles(id) on delete cascade,
  status text not null default 'pending' check (status in ('pending', 'approved', 'declined', 'revoked')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  responded_at timestamptz,
  primary key (requester_id, owner_id),
  check (requester_id <> owner_id)
);

create index if not exists private_access_requests_owner_status_idx
  on public.private_access_requests (owner_id, status, created_at desc);
create index if not exists private_access_requests_requester_status_idx
  on public.private_access_requests (requester_id, status, created_at desc);

alter table public.private_access_requests enable row level security;
revoke all on public.private_access_requests from public, anon, authenticated;

create table if not exists public.member_media (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references public.member_profiles(id) on delete cascade,
  media_type text not null check (media_type in ('photo', 'video')),
  visibility text not null check (visibility in ('public', 'private')),
  status text not null default 'pending' check (status in ('pending', 'approved', 'rejected')),
  duration_seconds integer,
  storage_path text not null unique,
  reviewed_by uuid references public.member_profiles(id) on delete set null,
  reviewed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (media_type = 'photo' or visibility = 'private'),
  check (
    (media_type = 'photo' and duration_seconds is null)
    or (media_type = 'video' and duration_seconds between 1 and 60)
  ),
  check (
    (media_type = 'photo' and storage_path like owner_id::text || '/' || visibility || '/%.jpg')
    or (
      media_type = 'video'
      and visibility = 'private'
      and (
        storage_path like owner_id::text || '/private/%.mp4'
        or storage_path like owner_id::text || '/private/%.webm'
        or storage_path like owner_id::text || '/private/%.mov'
      )
    )
  )
);

create index if not exists member_media_owner_type_visibility_status_idx
  on public.member_media (owner_id, media_type, visibility, status, created_at);

alter table public.member_media enable row level security;
revoke all on public.member_media from public, anon;
grant select, insert, delete on public.member_media to authenticated;
grant update on public.member_media to authenticated;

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
        or coalesce(public.current_member_role(), 'member') in ('admin', 'moderator')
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
        ) < 6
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
        ) < 3
      )
    );
$$;

create or replace function public.protect_member_media()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  new.updated_at = now();
  if coalesce(public.current_member_role(), 'member') not in ('admin', 'moderator') then
    new.owner_id = old.owner_id;
    new.media_type = old.media_type;
    new.visibility = old.visibility;
    new.storage_path = old.storage_path;
    new.duration_seconds = old.duration_seconds;
    new.status = old.status;
    new.reviewed_by = old.reviewed_by;
    new.reviewed_at = old.reviewed_at;
  elsif new.status is distinct from old.status then
    new.reviewed_by = auth.uid();
    new.reviewed_at = now();
  end if;
  return new;
end;
$$;

drop trigger if exists protect_member_media_trigger on public.member_media;
create trigger protect_member_media_trigger
before update on public.member_media
for each row execute function public.protect_member_media();

-- Fonction de trigger interne : pas une RPC du navigateur.
revoke all on function public.protect_member_media()
  from public, anon, authenticated;

drop policy if exists "Medias visibles selon les regles" on public.member_media;
create policy "Medias visibles selon les regles" on public.member_media
for select to authenticated
using (public.can_view_member_media(storage_path));

drop policy if exists "Je cree mes medias en attente" on public.member_media;
create policy "Je cree mes medias en attente" on public.member_media
for insert to authenticated
with check (
  owner_id = auth.uid()
  and status = 'pending'
  and reviewed_by is null
  and reviewed_at is null
  and public.can_upload_member_media(storage_path)
);

drop policy if exists "Je supprime mes medias" on public.member_media;
create policy "Je supprime mes medias" on public.member_media
for delete to authenticated
using (owner_id = auth.uid());

drop policy if exists "Equipe modere les medias" on public.member_media;
create policy "Equipe modere les medias" on public.member_media
for update to authenticated
using (coalesce(public.current_member_role(), 'member') in ('admin', 'moderator'))
with check (coalesce(public.current_member_role(), 'member') in ('admin', 'moderator'));

-- Bucket privé : jamais public. Le navigateur reçoit seulement des URLs
-- signées courtes lorsque la policy SELECT ci-dessous l’autorise.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('member-media', 'member-media', false, 26214400, array['image/jpeg', 'video/mp4', 'video/webm', 'video/quicktime'])
on conflict (id) do update
set public = false,
    file_size_limit = excluded.file_size_limit,
    allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists "Envies secretes medias lecture" on storage.objects;
create policy "Envies secretes medias lecture" on storage.objects
for select to authenticated
using (
  bucket_id = 'member-media'
  and public.can_view_member_media(name)
);

drop policy if exists "Envies secretes medias envoi" on storage.objects;
create policy "Envies secretes medias envoi" on storage.objects
for insert to authenticated
with check (
  bucket_id = 'member-media'
  and public.can_upload_member_media(name)
);

drop policy if exists "Envies secretes medias suppression" on storage.objects;
create policy "Envies secretes medias suppression" on storage.objects
for delete to authenticated
using (
  bucket_id = 'member-media'
  and (
    split_part(name, '/', 1) = auth.uid()::text
    or coalesce(public.current_member_role(), 'member') in ('admin', 'moderator')
  )
);

revoke all on function public.can_view_member_media(text) from public, anon;
revoke all on function public.can_upload_member_media(text) from public, anon;
grant execute on function public.can_view_member_media(text) to authenticated;
grant execute on function public.can_upload_member_media(text) to authenticated;

create or replace function public.phase2_ready()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select auth.uid() is not null;
$$;

drop function if exists public.discovery_profiles(boolean, integer);
create function public.discovery_profiles(
  p_same_desires boolean default false,
  p_limit integer default 20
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
  private_requests_enabled boolean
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

  select me.desires
    into v_own_desires
  from public.member_profiles as me
  where me.id = v_user_id
    and me.status = 'approved';

  if not found then
    return;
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
    case
      when candidate.desires_visibility = 'profil' then candidate.desires
      else '{}'::text[]
    end,
    case
      when candidate.desires_visibility = 'profil' then coalesce(common.values, '{}'::text[])
      else '{}'::text[]
    end,
    case
      when candidate.desires_visibility <> 'profil' then null
      when coalesce(cardinality(v_own_desires), 0) = 0
        or coalesce(cardinality(candidate.desires), 0) = 0 then null
      else round(
        100.0 * coalesce(cardinality(common.values), 0)
        / nullif(
            cardinality(v_own_desires) + cardinality(candidate.desires)
            - coalesce(cardinality(common.values), 0),
            0
          )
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
    candidate.private_requests_enabled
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
      select 1
      from public.member_swipes as swipe
      where swipe.swiper_id = v_user_id
        and swipe.target_id = candidate.id
    )
    and not exists (
      select 1
      from public.member_blocks as block_row
      where (block_row.blocker_id = v_user_id and block_row.blocked_id = candidate.id)
         or (block_row.blocker_id = candidate.id and block_row.blocked_id = v_user_id)
    )
    and (
      not coalesce(p_same_desires, false)
      or (
        candidate.desires_visibility = 'profil'
        and coalesce(cardinality(common.values), 0) > 0
      )
    )
  order by
    case when candidate.desires_visibility = 'profil'
      then coalesce(cardinality(common.values), 0) else 0 end desc,
    candidate.created_at asc,
    candidate.id asc
  limit least(greatest(coalesce(p_limit, 20), 1), 50);
end;
$$;

create or replace function public.swipe_profile(
  p_target_id uuid,
  p_action text
)
returns table (
  matched boolean,
  target_id uuid
)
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

  -- Sérialise les actions simultanées sur la même paire de profils.
  perform pg_advisory_xact_lock(
    hashtextextended(v_low_id::text || ':' || v_high_id::text, 0)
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
    select 1
    from public.member_swipes as reciprocal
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
    select 1
    from public.member_matches as match_row
    where match_row.user_low_id = v_low_id
      and match_row.user_high_id = v_high_id
  ) into v_matched;

  return query select v_matched, p_target_id;
end;
$$;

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
  private_unlock_on_match boolean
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

  select me.desires
    into v_own_desires
  from public.member_profiles as me
  where me.id = v_user_id
    and me.status = 'approved';

  if not found then
    return;
  end if;

  return query
  select
    other.id,
    other.pseudo,
    other.age,
    other.city,
    other.bio,
    other.intention,
    other.discretion,
    other.desires,
    other.limits_text,
    coalesce(common.values, '{}'::text[]),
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
    case when other.private_unlock_on_match then coalesce((
      select array_agg(photo.storage_path order by photo.created_at asc)
      from public.member_media as photo
      where photo.owner_id = other.id
        and photo.media_type = 'photo'
        and photo.visibility = 'private'
        and photo.status = 'approved'
    ), '{}'::text[]) else '{}'::text[] end,
    case when other.private_unlock_on_match then coalesce((
      select array_agg(media.storage_path order by media.created_at asc)
      from public.member_media as media
      where media.owner_id = other.id
        and media.media_type = 'video'
        and media.visibility = 'private'
        and media.status = 'approved'
    ), '{}'::text[]) else '{}'::text[] end,
    other.private_unlock_on_match
  from public.member_matches as match_row
  join public.member_profiles as other
    on other.id = case
      when match_row.user_low_id = v_user_id then match_row.user_high_id
      else match_row.user_low_id
    end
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
      select 1
      from public.member_blocks as block_row
      where (block_row.blocker_id = v_user_id and block_row.blocked_id = other.id)
         or (block_row.blocker_id = other.id and block_row.blocked_id = v_user_id)
    )
  order by match_row.created_at desc;
end;
$$;

create or replace function public.block_profile(p_target_id uuid)
returns boolean
language plpgsql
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
  if p_target_id is null or p_target_id = v_user_id then
    raise exception 'Profil invalide' using errcode = '22023';
  end if;

  v_low_id := least(v_user_id, p_target_id);
  v_high_id := greatest(v_user_id, p_target_id);

  perform pg_advisory_xact_lock(
    hashtextextended(v_low_id::text || ':' || v_high_id::text, 0)
  );

  if not exists (
    select 1 from public.member_profiles as me
    where me.id = v_user_id and me.status = 'approved'
  ) then
    raise exception 'Ton profil doit être approuvé' using errcode = '42501';
  end if;

  if not exists (
    select 1 from public.member_profiles as target
    where target.id = p_target_id
  ) then
    raise exception 'Ce profil n’est pas disponible' using errcode = '42501';
  end if;

  insert into public.member_blocks (blocker_id, blocked_id)
  values (v_user_id, p_target_id)
  on conflict (blocker_id, blocked_id) do nothing;

  delete from public.member_matches as match_row
  where match_row.user_low_id = v_low_id
    and match_row.user_high_id = v_high_id;

  delete from public.private_access_requests as access_request
  where (access_request.requester_id = v_user_id and access_request.owner_id = p_target_id)
     or (access_request.requester_id = p_target_id and access_request.owner_id = v_user_id);

  return true;
end;
$$;


create or replace function public.request_private_access(p_owner_id uuid)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_existing public.private_access_requests%rowtype;
begin
  if v_user_id is null then
    raise exception 'Connexion requise' using errcode = '42501';
  end if;
  if p_owner_id is null or p_owner_id = v_user_id then
    raise exception 'Profil invalide' using errcode = '22023';
  end if;

  perform pg_advisory_xact_lock(
    hashtextextended('private-access:' || v_user_id::text || ':' || p_owner_id::text, 0)
  );

  if not exists (
    select 1 from public.member_profiles as me
    where me.id = v_user_id and me.status = 'approved'
  ) or not exists (
    select 1 from public.member_profiles as owner_profile
    where owner_profile.id = p_owner_id and owner_profile.status = 'approved'
  ) then
    raise exception 'Les deux profils doivent être approuvés' using errcode = '42501';
  end if;

  if exists (
    select 1 from public.member_blocks as block_row
    where (block_row.blocker_id = v_user_id and block_row.blocked_id = p_owner_id)
       or (block_row.blocker_id = p_owner_id and block_row.blocked_id = v_user_id)
  ) then
    raise exception 'Ce profil n’est pas disponible' using errcode = '42501';
  end if;

  if not exists (
    select 1 from public.member_profiles as owner_profile
    where owner_profile.id = p_owner_id
      and owner_profile.private_requests_enabled
  ) then
    raise exception 'Ce membre ne reçoit pas de demandes d’accès privé' using errcode = '42501';
  end if;

  select *
    into v_existing
  from public.private_access_requests as access_request
  where access_request.requester_id = v_user_id
    and access_request.owner_id = p_owner_id;

  if found then
    if v_existing.status in ('pending', 'approved') then
      return v_existing.status;
    end if;
    if coalesce(v_existing.responded_at, v_existing.updated_at) > now() - interval '30 days' then
      raise exception 'Demande refusée ou accès retiré récemment. Tu pourras redemander plus tard.' using errcode = '42501';
    end if;
    update public.private_access_requests
    set status = 'pending', responded_at = null, updated_at = now()
    where requester_id = v_user_id and owner_id = p_owner_id;
    return 'pending';
  end if;

  insert into public.private_access_requests (requester_id, owner_id, status)
  values (v_user_id, p_owner_id, 'pending');
  return 'pending';
end;
$$;

create or replace function public.list_private_access_requests()
returns table (
  requester_id uuid,
  pseudo text,
  age integer,
  city text,
  public_photo_path text,
  status text,
  requested_at timestamptz,
  responded_at timestamptz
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
    requester.id,
    requester.pseudo,
    requester.age,
    requester.city,
    (
      select media.storage_path
      from public.member_media as media
      where media.owner_id = requester.id
        and media.media_type = 'photo'
        and media.visibility = 'public'
        and media.status = 'approved'
      order by media.created_at asc
      limit 1
    ),
    access_request.status,
    access_request.created_at,
    access_request.responded_at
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
    access_request.created_at desc;
end;
$$;

create or replace function public.respond_private_access(
  p_requester_id uuid,
  p_action text
)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_status text;
begin
  if v_user_id is null then
    raise exception 'Connexion requise' using errcode = '42501';
  end if;
  if p_requester_id is null or p_requester_id = v_user_id then
    raise exception 'Profil invalide' using errcode = '22023';
  end if;
  if p_action not in ('accept', 'decline', 'revoke', 'reset') then
    raise exception 'Action invalide' using errcode = '22023';
  end if;

  perform pg_advisory_xact_lock(
    hashtextextended('private-access:' || p_requester_id::text || ':' || v_user_id::text, 0)
  );

  if not exists (
    select 1 from public.member_profiles as me
    where me.id = v_user_id and me.status = 'approved'
  ) then
    raise exception 'Ton profil doit être approuvé' using errcode = '42501';
  end if;

  select access_request.status
    into v_status
  from public.private_access_requests as access_request
  where access_request.requester_id = p_requester_id
    and access_request.owner_id = v_user_id
  for update;

  if not found then
    raise exception 'Demande introuvable' using errcode = '42501';
  end if;

  if p_action = 'accept' then
    if v_status <> 'pending' then
      raise exception 'Cette demande ne peut plus être acceptée' using errcode = '42501';
    end if;
    if not exists (
      select 1 from public.member_profiles as me
      where me.id = v_user_id and me.private_requests_enabled
    ) or not exists (
      select 1 from public.member_profiles as requester
      where requester.id = p_requester_id and requester.status = 'approved'
    ) or exists (
      select 1 from public.member_blocks as block_row
      where (block_row.blocker_id = v_user_id and block_row.blocked_id = p_requester_id)
         or (block_row.blocker_id = p_requester_id and block_row.blocked_id = v_user_id)
    ) then
      raise exception 'Ce profil n’est pas disponible' using errcode = '42501';
    end if;
    update public.private_access_requests
    set status = 'approved', responded_at = now(), updated_at = now()
    where requester_id = p_requester_id and owner_id = v_user_id;
    return 'approved';
  elsif p_action = 'decline' then
    if v_status <> 'pending' then
      raise exception 'Cette demande ne peut plus être refusée' using errcode = '42501';
    end if;
    update public.private_access_requests
    set status = 'declined', responded_at = now(), updated_at = now()
    where requester_id = p_requester_id and owner_id = v_user_id;
    return 'declined';
  elsif p_action = 'revoke' then
    if v_status <> 'approved' then
      raise exception 'Cet accès n’est pas actif' using errcode = '42501';
    end if;
    update public.private_access_requests
    set status = 'revoked', responded_at = now(), updated_at = now()
    where requester_id = p_requester_id and owner_id = v_user_id;
    return 'revoked';
  else
    if v_status not in ('declined', 'revoked') then
      raise exception 'Cette demande ne peut pas être réinitialisée' using errcode = '42501';
    end if;
    delete from public.private_access_requests
    where requester_id = p_requester_id and owner_id = v_user_id;
    return 'none';
  end if;
end;
$$;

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
  granted_at timestamptz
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
    owner_profile.id,
    owner_profile.pseudo,
    owner_profile.age,
    owner_profile.city,
    owner_profile.bio,
    owner_profile.intention,
    owner_profile.discretion,
    (
      select media.storage_path
      from public.member_media as media
      where media.owner_id = owner_profile.id
        and media.media_type = 'photo'
        and media.visibility = 'public'
        and media.status = 'approved'
      order by media.created_at asc
      limit 1
    ),
    coalesce((
      select array_agg(media.storage_path order by media.created_at asc)
      from public.member_media as media
      where media.owner_id = owner_profile.id
        and media.media_type = 'photo'
        and media.visibility = 'private'
        and media.status = 'approved'
    ), '{}'::text[]),
    coalesce((
      select array_agg(media.storage_path order by media.created_at asc)
      from public.member_media as media
      where media.owner_id = owner_profile.id
        and media.media_type = 'video'
        and media.visibility = 'private'
        and media.status = 'approved'
    ), '{}'::text[]),
    access_request.responded_at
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

revoke all on function public.phase2_ready() from public, anon;
revoke all on function public.discovery_profiles(boolean, integer) from public, anon;
revoke all on function public.swipe_profile(uuid, text) from public, anon;
revoke all on function public.list_matches() from public, anon;
revoke all on function public.block_profile(uuid) from public, anon;
revoke all on function public.request_private_access(uuid) from public, anon;
revoke all on function public.list_private_access_requests() from public, anon;
revoke all on function public.respond_private_access(uuid, text) from public, anon;
revoke all on function public.list_private_albums() from public, anon;

grant execute on function public.phase2_ready() to authenticated;
grant execute on function public.discovery_profiles(boolean, integer) to authenticated;
grant execute on function public.swipe_profile(uuid, text) to authenticated;
grant execute on function public.list_matches() to authenticated;
grant execute on function public.block_profile(uuid) to authenticated;
grant execute on function public.request_private_access(uuid) to authenticated;
grant execute on function public.list_private_access_requests() to authenticated;
grant execute on function public.respond_private_access(uuid, text) to authenticated;
grant execute on function public.list_private_albums() to authenticated;

select 'Envies secretes phase 2 prete' as resultat;
