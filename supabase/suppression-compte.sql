-- Envies secrètes — Suppression de compte
-- À exécuter une fois dans le SQL Editor du projet Supabase Envies-secretes,
-- après les phases 1 à 6 et les scripts correctifs.
-- Script idempotent : il peut être relancé sans recréer les données existantes.
--
-- Principe de sécurité :
-- - Le membre demande la suppression depuis Mon profil. Son profil est
--   immédiatement masqué (statut « suspended ») en attendant le traitement.
-- - Seul un administrateur peut terminer la suppression des données
--   applicatives, et seulement s'il existe une demande en attente du membre.
-- - Ce script ne supprime PAS l'utilisateur Auth et ne contient aucune clé
--   secrète : après le traitement dans Admin, il reste deux étapes manuelles
--   dans le Supabase Dashboard (voir README.md) :
--     1. Storage > member-media : supprimer les fichiers du dossier
--        utilisateur (les chemins exacts sont retournés par la RPC Admin et
--        conservés dans la demande terminée jusqu'à la fin de la procédure);
--     2. Authentication > Users : supprimer l'utilisateur Auth concerné.
-- - Aucun courriel n'est lu ni retourné par ces RPC.
-- - Journal de modération : la contrainte existante n'autorise que les
--   acteurs admin/moderator/system. Plutôt que d'élargir cette contrainte
--   (et les libellés de l'interface), les actions du membre sont journalisées
--   avec l'acteur « system » et une note explicite indiquant que la demande
--   vient du membre. C'est l'option la plus sûre.
-- - Signalements : reporter_id et reported_id sont NOT NULL avec suppression
--   en cascade; ils ne peuvent pas être conservés anonymisés sans une
--   migration risquée des clés étrangères. Ils sont donc supprimés avec le
--   compte. Le journal, lui, est conservé anonymisé (pseudo cible et notes
--   effacés pour ce membre).

create extension if not exists pgcrypto;

-- ---------------------------------------------------------------------------
-- Demandes de suppression de compte
-- user_id n'a volontairement aucune clé étrangère : la ligne doit survivre à
-- la suppression du profil pour marquer la demande « completed » et conserver
-- la liste des chemins Storage à effacer manuellement. Une seule ligne par
-- utilisateur (contrainte unique) : une nouvelle demande réutilise la ligne.
-- ---------------------------------------------------------------------------
create table if not exists public.account_deletion_requests (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null unique,
  pseudo text not null default '' check (char_length(pseudo) <= 30),
  status text not null default 'pending'
    check (status in ('pending', 'completed', 'cancelled')),
  requested_at timestamptz not null default now(),
  completed_at timestamptz,
  note text not null default '' check (char_length(note) <= 500),
  storage_paths text[] not null default '{}',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- Si la table existait déjà dans une version partielle, ajoute les colonnes
-- manquantes et remet la contrainte de statut à jour.
alter table public.account_deletion_requests
  add column if not exists pseudo text not null default '',
  add column if not exists completed_at timestamptz,
  add column if not exists note text not null default '',
  add column if not exists storage_paths text[] not null default '{}',
  add column if not exists created_at timestamptz not null default now(),
  add column if not exists updated_at timestamptz not null default now();

do $$
declare
  v_constraint record;
begin
  for v_constraint in
    select conname
    from pg_constraint
    where conrelid = 'public.account_deletion_requests'::regclass
      and contype = 'c'
      and pg_get_constraintdef(oid) like '%pending%'
  loop
    execute format(
      'alter table public.account_deletion_requests drop constraint %I',
      v_constraint.conname
    );
  end loop;
end;
$$;

alter table public.account_deletion_requests
  add constraint account_deletion_requests_status_check
  check (status in ('pending', 'completed', 'cancelled'));

create unique index if not exists account_deletion_requests_user_id_unique
  on public.account_deletion_requests (user_id);

create index if not exists account_deletion_requests_status_requested_idx
  on public.account_deletion_requests (status, requested_at desc);

alter table public.account_deletion_requests enable row level security;

-- Aucun accès direct depuis le navigateur : tout passe par les RPC ci-dessous.
revoke all on public.account_deletion_requests from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- RPC membre : état d'activation, demande, consultation, annulation
-- ---------------------------------------------------------------------------
create or replace function public.suppression_compte_ready()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select auth.uid() is not null;
$$;

drop function if exists public.request_account_deletion();
create function public.request_account_deletion()
returns table (
  deletion_status text,
  deletion_requested_at timestamptz,
  profile_status text
)
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_profile public.member_profiles%rowtype;
  v_request public.account_deletion_requests%rowtype;
begin
  if v_user_id is null then
    raise exception 'Connexion requise' using errcode = '42501';
  end if;

  select * into v_profile
  from public.member_profiles as profile
  where profile.id = v_user_id
  for update;
  if not found then
    raise exception 'Aucun profil à supprimer pour ce compte. Si ton profil a déjà été supprimé, il ne reste que la suppression de ton compte de connexion par l’administration.'
      using errcode = '22023';
  end if;

  if v_profile.role = 'admin'
     and v_profile.status = 'approved'
     and (
       select count(*) from public.member_profiles as admin_profile
       where admin_profile.role = 'admin'
         and admin_profile.status = 'approved'
     ) <= 1 then
    raise exception 'Tu es le dernier administrateur approuvé : ton compte ne peut pas être supprimé. Nomme d’abord un autre administrateur.'
      using errcode = '42501';
  end if;

  select * into v_request
  from public.account_deletion_requests as request
  where request.user_id = v_user_id
  for update;

  if found and v_request.status = 'pending' then
    -- Idempotent : la demande existe déjà. On s'assure seulement que le
    -- profil reste masqué, sans créer de doublon ni de nouveau journal.
    if v_profile.status <> 'suspended' then
      perform set_config('envies.admin_rpc', '1', true);
      update public.member_profiles as profile
      set status = 'suspended'
      where profile.id = v_user_id
      returning * into v_profile;
    end if;
    return query select v_request.status, v_request.requested_at, v_profile.status;
    return;
  end if;

  insert into public.account_deletion_requests as request (
    user_id, pseudo, status, requested_at, completed_at, note, storage_paths
  ) values (
    v_user_id, left(v_profile.pseudo, 30), 'pending', now(), null, '', '{}'
  )
  on conflict (user_id) do update
  set pseudo = excluded.pseudo,
      status = 'pending',
      requested_at = now(),
      completed_at = null,
      note = '',
      storage_paths = '{}',
      updated_at = now()
  returning * into v_request;

  -- Masquage immédiat : le profil disparaît de Découverte, des matchs et du
  -- chat (qui exigent tous un profil approuvé) dès la demande.
  perform set_config('envies.admin_rpc', '1', true);
  update public.member_profiles as profile
  set status = 'suspended'
  where profile.id = v_user_id
  returning * into v_profile;

  perform public.write_moderation_log(
    'system',
    'demande de suppression de compte',
    'profile',
    v_user_id,
    v_profile.pseudo,
    'Demande faite par le membre lui-même depuis Mon profil. Profil masqué (suspendu) en attendant la suppression par l’administration.'
  );

  return query select v_request.status, v_request.requested_at, v_profile.status;
end;
$$;

drop function if exists public.my_account_deletion_request();
create function public.my_account_deletion_request()
returns table (
  deletion_status text,
  deletion_requested_at timestamptz,
  deletion_completed_at timestamptz,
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
    request.status,
    request.requested_at,
    request.completed_at,
    profile.status
  from public.account_deletion_requests as request
  left join public.member_profiles as profile
    on profile.id = request.user_id
  where request.user_id = v_user_id;
end;
$$;

drop function if exists public.cancel_account_deletion();
create function public.cancel_account_deletion()
returns table (
  deletion_status text,
  profile_status text
)
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_profile public.member_profiles%rowtype;
  v_request public.account_deletion_requests%rowtype;
begin
  if v_user_id is null then
    raise exception 'Connexion requise' using errcode = '42501';
  end if;

  select * into v_profile
  from public.member_profiles as profile
  where profile.id = v_user_id
  for update;

  select * into v_request
  from public.account_deletion_requests as request
  where request.user_id = v_user_id
  for update;
  if not found then
    raise exception 'Aucune demande de suppression à annuler'
      using errcode = '22023';
  end if;
  if v_request.status = 'completed' then
    raise exception 'La suppression de tes données est déjà terminée : elle ne peut plus être annulée.'
      using errcode = '22023';
  end if;
  if v_request.status = 'cancelled' then
    return query select v_request.status, v_profile.status;
    return;
  end if;

  update public.account_deletion_requests as request
  set status = 'cancelled',
      note = 'Demande annulée par le membre. Le profil reste suspendu : sa réactivation se fait seulement par l’administration, après vérification.',
      updated_at = now()
  where request.user_id = v_user_id
  returning * into v_request;

  -- Volontairement aucune réactivation automatique : la suspension peut aussi
  -- venir d'une décision de modération, et seul Admin peut la lever après
  -- vérification.
  perform public.write_moderation_log(
    'system',
    'demande de suppression annulée',
    'profile',
    v_user_id,
    coalesce(v_profile.pseudo, v_request.pseudo, ''),
    'Annulation faite par le membre lui-même. Le profil reste suspendu : réactivation seulement par l’administration, après vérification.'
  );

  return query select v_request.status, v_profile.status;
end;
$$;

-- ---------------------------------------------------------------------------
-- RPC équipe : liste des demandes (sans courriel)
-- ---------------------------------------------------------------------------
drop function if exists public.admin_list_account_deletion_requests(integer);
create function public.admin_list_account_deletion_requests(
  p_limit integer default 50
)
returns table (
  request_user_id uuid,
  request_pseudo text,
  request_status text,
  request_requested_at timestamptz,
  request_completed_at timestamptz,
  profile_status text,
  profile_role text,
  storage_paths text[]
)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_limit integer := least(greatest(coalesce(p_limit, 50), 1), 200);
begin
  perform public.require_team_role();

  return query
  select
    request.user_id,
    request.pseudo,
    request.status,
    request.requested_at,
    request.completed_at,
    profile.status,
    profile.role,
    request.storage_paths
  from public.account_deletion_requests as request
  left join public.member_profiles as profile
    on profile.id = request.user_id
  order by
    case request.status when 'pending' then 0 when 'completed' then 1 else 2 end,
    request.requested_at desc
  limit v_limit;
end;
$$;

-- ---------------------------------------------------------------------------
-- RPC admin : terminer la suppression des données applicatives
-- Ne supprime ni les fichiers Storage ni l'utilisateur Auth : retourne les
-- chemins exacts et les étapes manuelles restantes.
-- ---------------------------------------------------------------------------
drop function if exists public.admin_complete_account_deletion(uuid);
create function public.admin_complete_account_deletion(
  p_user_id uuid
)
returns table (
  deleted_user_id uuid,
  deletion_status text,
  storage_paths text[],
  auth_deletion_required boolean,
  storage_deletion_required boolean,
  next_steps text,
  deleted_counts jsonb
)
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_profile public.member_profiles%rowtype;
  v_request public.account_deletion_requests%rowtype;
  v_paths text[] := '{}';
  v_count integer := 0;
  v_counts jsonb := '{}'::jsonb;
  v_next_steps text :=
    'Données applicatives supprimées. Il reste à faire dans le Supabase Dashboard : '
    || '1) Storage > member-media : supprimer les fichiers listés (dossier de l’utilisateur); '
    || '2) Authentication > Users : supprimer l’utilisateur Auth de ce membre. '
    || 'La suppression du compte n’est complète qu’après ces deux étapes.';
begin
  perform public.require_admin_role();

  if p_user_id is null then
    raise exception 'Membre introuvable' using errcode = '22023';
  end if;
  if p_user_id = auth.uid() then
    raise exception 'Tu ne peux pas terminer la suppression de ton propre compte depuis Admin'
      using errcode = '42501';
  end if;

  -- Même ordre de verrouillage que request_account_deletion (profil, puis
  -- demande) pour éviter les interblocages.
  select * into v_profile
  from public.member_profiles as profile
  where profile.id = p_user_id
  for update;

  select * into v_request
  from public.account_deletion_requests as request
  where request.user_id = p_user_id
  for update;
  if not found then
    raise exception 'Aucune demande de suppression pour ce membre : la suppression ne peut pas être terminée sans demande du membre.'
      using errcode = '22023';
  end if;
  if v_request.status = 'cancelled' then
    raise exception 'Cette demande de suppression a été annulée par le membre : rien n’a été supprimé.'
      using errcode = '22023';
  end if;
  if v_request.status = 'completed' then
    -- Idempotent : ne supprime rien de plus (un nouveau profil recréé depuis
    -- exigerait une nouvelle demande), mais retourne encore les chemins
    -- Storage pour finir la procédure manuelle.
    return query select
      p_user_id,
      v_request.status,
      v_request.storage_paths,
      true,
      coalesce(array_length(v_request.storage_paths, 1), 0) > 0,
      'Demande déjà terminée côté données. ' || v_next_steps,
      '{}'::jsonb;
    return;
  end if;

  if v_profile.id is not null
     and v_profile.role = 'admin'
     and v_profile.status = 'approved'
     and (
       select count(*) from public.member_profiles as admin_profile
       where admin_profile.role = 'admin'
         and admin_profile.status = 'approved'
     ) <= 1 then
    raise exception 'Impossible de supprimer le dernier administrateur approuvé'
      using errcode = '42501';
  end if;

  -- Validations terminées : drapeau transactionnel pour que les triggers de
  -- protection laissent passer les déliages ci-dessous (reviewed_by).
  perform set_config('envies.admin_rpc', '1', true);

  -- 1. Capturer les chemins Storage AVANT de supprimer les métadonnées,
  --    pour ne jamais perdre la liste des fichiers à effacer manuellement.
  select coalesce(array_agg(media.storage_path order by media.storage_path), '{}'::text[])
    into v_paths
  from public.member_media as media
  where media.owner_id = p_user_id;

  -- 2. Journal conservé mais anonymisé pour ce membre (pseudo cible, notes
  --    et acteur effacés). L'entrée finale ci-dessous ne contient aucun pseudo.
  update public.moderation_log as log
  set target_pseudo = '', note = ''
  where log.target_id = p_user_id;
  get diagnostics v_count = row_count;
  v_counts := v_counts || jsonb_build_object('journal_anonymise', v_count);

  update public.moderation_log as log
  set actor_id = null
  where log.actor_id = p_user_id;

  -- 3. Données applicatives, dans un ordre explicite. La suppression finale
  --    du profil cascaderait de toute façon, mais chaque table est vidée ici
  --    pour compter et documenter ce qui est effacé.
  delete from public.member_messages as message
  where message.user_low_id = p_user_id
     or message.user_high_id = p_user_id
     or message.sender_id = p_user_id;
  get diagnostics v_count = row_count;
  v_counts := v_counts || jsonb_build_object('messages', v_count);

  delete from public.private_access_requests as access_request
  where access_request.requester_id = p_user_id
     or access_request.owner_id = p_user_id;
  get diagnostics v_count = row_count;
  v_counts := v_counts || jsonb_build_object('demandes_acces_prive', v_count);

  delete from public.member_blocks as block
  where block.blocker_id = p_user_id
     or block.blocked_id = p_user_id;
  get diagnostics v_count = row_count;
  v_counts := v_counts || jsonb_build_object('blocages', v_count);

  delete from public.member_swipes as swipe
  where swipe.swiper_id = p_user_id
     or swipe.target_id = p_user_id;
  get diagnostics v_count = row_count;
  v_counts := v_counts || jsonb_build_object('j_aime_passer', v_count);

  delete from public.member_matches as match_row
  where match_row.user_low_id = p_user_id
     or match_row.user_high_id = p_user_id;
  get diagnostics v_count = row_count;
  v_counts := v_counts || jsonb_build_object('matchs', v_count);

  delete from public.member_auto_mutes as mute
  where mute.profile_id = p_user_id;
  get diagnostics v_count = row_count;
  v_counts := v_counts || jsonb_build_object('sourdines', v_count);

  -- Signalements : clés NOT NULL en cascade, conservation anonymisée
  -- impossible sans migration risquée (voir en-tête). Les signalements
  -- seulement relus par ce membre sont déliés, pas supprimés.
  update public.member_reports as report
  set reviewed_by = null
  where report.reviewed_by = p_user_id
    and report.reporter_id <> p_user_id
    and report.reported_id <> p_user_id;

  delete from public.member_reports as report
  where report.reporter_id = p_user_id
     or report.reported_id = p_user_id;
  get diagnostics v_count = row_count;
  v_counts := v_counts || jsonb_build_object('signalements', v_count);

  update public.member_media as media
  set reviewed_by = null
  where media.reviewed_by = p_user_id
    and media.owner_id <> p_user_id;

  delete from public.member_media as media
  where media.owner_id = p_user_id;
  get diagnostics v_count = row_count;
  v_counts := v_counts || jsonb_build_object('medias_metadonnees', v_count);

  delete from public.member_search_profiles as search_profile
  where search_profile.member_id = p_user_id;
  get diagnostics v_count = row_count;
  v_counts := v_counts || jsonb_build_object('recherche', v_count);

  delete from public.member_subscriptions as subscription
  where subscription.member_id = p_user_id;
  get diagnostics v_count = row_count;
  v_counts := v_counts || jsonb_build_object('abonnement', v_count);

  delete from public.member_profiles as profile
  where profile.id = p_user_id;
  get diagnostics v_count = row_count;
  v_counts := v_counts || jsonb_build_object('profil', v_count);

  -- 4. Marquer la demande terminée et anonymiser le pseudo conservé. Les
  --    chemins Storage restent dans la demande jusqu'à la fin manuelle de la
  --    procédure (ils ne contiennent que l'identifiant technique).
  update public.account_deletion_requests as request
  set status = 'completed',
      completed_at = now(),
      pseudo = '',
      note = 'Données applicatives supprimées par l’administration. Reste : fichiers Storage member-media et utilisateur Auth à supprimer dans le Supabase Dashboard.',
      storage_paths = v_paths,
      updated_at = now()
  where request.user_id = p_user_id
  returning * into v_request;

  perform public.write_moderation_log(
    'admin',
    'suppression de compte terminée (données)',
    'profile',
    p_user_id,
    '',
    'Données applicatives supprimées après demande du membre. Reste à supprimer les fichiers Storage member-media du dossier utilisateur et l’utilisateur Auth dans Supabase Dashboard > Authentication.'
  );

  return query select
    p_user_id,
    v_request.status,
    v_paths,
    true,
    coalesce(array_length(v_paths, 1), 0) > 0,
    v_next_steps,
    v_counts;
end;
$$;

-- ---------------------------------------------------------------------------
-- Droits minimaux : membres connectés seulement, jamais public ni anon.
-- ---------------------------------------------------------------------------
revoke all on function public.suppression_compte_ready() from public, anon;
revoke all on function public.request_account_deletion() from public, anon;
revoke all on function public.my_account_deletion_request() from public, anon;
revoke all on function public.cancel_account_deletion() from public, anon;
revoke all on function public.admin_list_account_deletion_requests(integer) from public, anon;
revoke all on function public.admin_complete_account_deletion(uuid) from public, anon;

grant execute on function public.suppression_compte_ready() to authenticated;
grant execute on function public.request_account_deletion() to authenticated;
grant execute on function public.my_account_deletion_request() to authenticated;
grant execute on function public.cancel_account_deletion() to authenticated;
grant execute on function public.admin_list_account_deletion_requests(integer) to authenticated;
grant execute on function public.admin_complete_account_deletion(uuid) to authenticated;

select 'Envies secretes suppression compte prete' as resultat;
