-- DomVibe / Envies secrètes — Phase 13 : social large
-- À exécuter une fois dans une NOUVELLE requête du SQL Editor du projet
-- Supabase Envies-secretes, après les phases 1 à 12, distance-exacte.sql,
-- position-profil.sql et correction-jaime.sql. Script idempotent : il peut
-- être relancé sans recréer les données. Ne pas relancer ensuite un ancien
-- script qui remplace Découverte, les proches, Qui m'a aimé ou J'aime sans
-- relancer aussi cette phase 13.
--
-- Contenu :
--   * identités choisies élargies : gay, bi, trans, queer, hetero, homme,
--     femme-trans, non-binaire, pour l'identité et pour les identités
--     recherchées; l'identité reste masquée par défaut et n'est affichée
--     que si identity_visible est vrai;
--   * mode incognito : exclu de Découverte (sauf match déjà existant),
--     exclu de la carte des proches, aucune visite de profil enregistrée
--     quand le visiteur est incognito, et identité retirée de la liste des
--     visiteurs tant que le mode est actif (sauf match déjà existant);
--     les matchs et conversations déjà existants ne sont pas touchés;
--   * ville à explorer : centre approximatif temporaire pour Découverte,
--     sans changer la ville du profil et sans distance exacte pendant
--     l'exploration;
--   * visiteurs du profil : compteur pour tous, identités seulement pour
--     Premium;
--   * annulation du dernier Passer de moins de 24 heures;
--   * boost Premium de 30 minutes, une activation par 24 heures, placé
--     après la compatibilité dans Découverte;
--   * photo_verified dérivé seulement de l'existence d'une photo publique
--     approuvée par la modération (visage modéré) : aucune vérification
--     biométrique nouvelle;
--   * Super J'aime : action distincte 'superlike', comptée comme un
--     J'aime pour la limite gratuite et pour les matchs, avec un maximum
--     de 3 Super J'aime par 24 heures pour tous les membres.
--
-- Aucun courriel n'est retourné. Les nouvelles tables sont en RLS sans
-- accès direct depuis le navigateur : seules les RPC membres ci-dessous,
-- en security definer avec search_path = '', y accèdent.

create extension if not exists pgcrypto;

-- ---------------------------------------------------------------------
-- 1. Identités élargies dans member_search_profiles
-- ---------------------------------------------------------------------
-- Remplacement prudent et atomique des seules contraintes qui mentionnent
-- identity_tags / sought_identity_tags. À la première installation, les
-- membres qui recherchaient exactement les 5 anciennes valeurs (donc
-- « toutes » à l'époque) passent aux 8 valeurs pour conserver ce sens.
-- Les sous-ensembles choisis ne sont pas élargis. Lors d'une relance, la
-- migration n'est pas répétée : un membre peut donc choisir ensuite
-- exactement les 5 anciennes valeurs sans être réélargi.
do $$
declare
  v_constraint record;
  v_first_install boolean;
begin
  if to_regclass('public.member_search_profiles') is null then
    raise exception 'Table member_search_profiles introuvable : exécuter d''abord phase6-recherche.sql';
  end if;

  v_first_install := not exists (
    select 1
    from pg_catalog.pg_constraint as constraint_row
    where constraint_row.conrelid = 'public.member_search_profiles'::regclass
      and constraint_row.conname =
        'member_search_profiles_identity_tags_phase13_check'
  ) or not exists (
    select 1
    from pg_catalog.pg_constraint as constraint_row
    where constraint_row.conrelid = 'public.member_search_profiles'::regclass
      and constraint_row.conname =
        'member_search_profiles_sought_identity_tags_phase13_check'
  );

  for v_constraint in
    select constraint_row.conname
    from pg_catalog.pg_constraint as constraint_row
    where constraint_row.conrelid = 'public.member_search_profiles'::regclass
      and constraint_row.contype = 'c'
      and (
        pg_get_constraintdef(constraint_row.oid) ~ '\midentity_tags\M'
        or pg_get_constraintdef(constraint_row.oid)
             ~ '\msought_identity_tags\M'
      )
  loop
    execute format(
      'alter table public.member_search_profiles drop constraint %I',
      v_constraint.conname
    );
  end loop;

  alter table public.member_search_profiles
    add constraint member_search_profiles_identity_tags_phase13_check
    check (
      identity_tags <@ array[
        'gay','bi','trans','queer','hetero',
        'homme','femme-trans','non-binaire'
      ]::text[]
      and cardinality(identity_tags) <= 8
    );

  alter table public.member_search_profiles
    add constraint member_search_profiles_sought_identity_tags_phase13_check
    check (
      sought_identity_tags <@ array[
        'gay','bi','trans','queer','hetero',
        'homme','femme-trans','non-binaire'
      ]::text[]
      and cardinality(sought_identity_tags) between 1 and 8
    );

  alter table public.member_search_profiles
    alter column sought_identity_tags
    set default array[
      'gay','bi','trans','queer','hetero',
      'homme','femme-trans','non-binaire'
    ]::text[];

  if v_first_install then
    update public.member_search_profiles as search_profile
    set sought_identity_tags = array[
      'gay','bi','trans','queer','hetero',
      'homme','femme-trans','non-binaire'
    ]::text[]
    where search_profile.sought_identity_tags
            <@ array['gay','bi','trans','queer','hetero']::text[]
      and array['gay','bi','trans','queer','hetero']::text[]
            <@ search_profile.sought_identity_tags;
  end if;
end;
$$;

-- ---------------------------------------------------------------------
-- 2. Super J'aime dans member_swipes
-- ---------------------------------------------------------------------
do $$
declare
  v_constraint record;
begin
  if to_regclass('public.member_swipes') is null then
    raise exception 'Table member_swipes introuvable : exécuter d''abord phase2.sql';
  end if;

  for v_constraint in
    select constraint_row.conname
    from pg_catalog.pg_constraint as constraint_row
    where constraint_row.conrelid = 'public.member_swipes'::regclass
      and constraint_row.contype = 'c'
      and pg_get_constraintdef(constraint_row.oid) ~ '\maction\M'
      and pg_get_constraintdef(constraint_row.oid) ~ '''pass'''
      and pg_get_constraintdef(constraint_row.oid) ~ '''like'''
  loop
    execute format(
      'alter table public.member_swipes drop constraint %I',
      v_constraint.conname
    );
  end loop;

  alter table public.member_swipes
    add constraint member_swipes_action_phase13_check
    check (action in ('pass', 'like', 'superlike'));
end;
$$;

-- ---------------------------------------------------------------------
-- 3. Réglages sociaux et visites de profil
-- ---------------------------------------------------------------------
create table if not exists public.member_social_settings (
  member_id uuid primary key
    references public.member_profiles(id) on delete cascade,
  incognito boolean not null default false,
  explore_city text
    check (
      explore_city is null
      or char_length(trim(explore_city)) between 2 and 60
    ),
  boost_until timestamptz,
  boost_last_activated_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (boost_until is null or boost_last_activated_at is not null)
);

alter table public.member_social_settings
  add column if not exists incognito boolean not null default false,
  add column if not exists explore_city text,
  add column if not exists boost_until timestamptz,
  add column if not exists boost_last_activated_at timestamptz,
  add column if not exists created_at timestamptz not null default now(),
  add column if not exists updated_at timestamptz not null default now();

create index if not exists member_social_settings_boost_until_idx
  on public.member_social_settings (boost_until)
  where boost_until is not null;

alter table public.member_social_settings enable row level security;
revoke all on public.member_social_settings
  from public, anon, authenticated;

create table if not exists public.profile_views (
  viewer_id uuid not null
    references public.member_profiles(id) on delete cascade,
  target_id uuid not null
    references public.member_profiles(id) on delete cascade,
  viewed_at timestamptz not null default now(),
  primary key (viewer_id, target_id),
  check (viewer_id <> target_id)
);

alter table public.profile_views
  add column if not exists viewed_at timestamptz not null default now();

create index if not exists profile_views_target_viewed_idx
  on public.profile_views (target_id, viewed_at desc);
create index if not exists profile_views_viewer_viewed_idx
  on public.profile_views (viewer_id, viewed_at desc);

alter table public.profile_views enable row level security;
revoke all on public.profile_views from public, anon, authenticated;

-- Photo vérifiée = photo publique approuvée par la modération. La règle
-- produit exige déjà un visage visible et aucune nudité sur ces photos;
-- ce booléen ne prétend pas à une comparaison biométrique d'identité.
create or replace function public.domvibe_photo_verified(p_member_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.member_media as media
    where media.owner_id = p_member_id
      and media.media_type = 'photo'
      and media.visibility = 'public'
      and media.status = 'approved'
  );
$$;
revoke all on function public.domvibe_photo_verified(uuid)
  from public, anon, authenticated;

create or replace function public.phase13_ready()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select auth.uid() is not null;
$$;

-- ---------------------------------------------------------------------
-- 4. Réglages sociaux : lecture, écriture partielle et boost
-- ---------------------------------------------------------------------
create or replace function public.my_social_settings()
returns table (
  incognito boolean,
  explore_city text,
  boost_until timestamptz,
  is_boosted boolean,
  boost_last_activated_at timestamptz,
  boost_available_at timestamptz,
  is_premium boolean,
  updated_at timestamptz
)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := public.require_approved_member();
  v_is_premium boolean := public.is_premium_member(v_user_id);
begin
  return query
  select
    coalesce(settings.incognito, false),
    settings.explore_city,
    settings.boost_until,
    coalesce(settings.boost_until > now() and v_is_premium, false),
    settings.boost_last_activated_at,
    case
      when settings.boost_last_activated_at is null
        or settings.boost_last_activated_at + interval '24 hours' <= now()
        then null
      else settings.boost_last_activated_at + interval '24 hours'
    end,
    v_is_premium,
    settings.updated_at
  from public.member_profiles as profile
  left join public.member_social_settings as settings
    on settings.member_id = profile.id
  where profile.id = v_user_id;
end;
$$;

-- Écriture partielle : p_incognito null = inchangé; p_explore_city null =
-- inchangée; p_explore_city '' ou p_clear_explore_city true = effacée.
create or replace function public.set_my_social_settings(
  p_incognito boolean default null,
  p_explore_city text default null,
  p_clear_explore_city boolean default false
)
returns table (
  incognito boolean,
  explore_city text,
  boost_until timestamptz,
  is_boosted boolean,
  boost_last_activated_at timestamptz,
  boost_available_at timestamptz,
  is_premium boolean,
  updated_at timestamptz
)
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := public.require_approved_member();
  v_explore_city text := nullif(trim(coalesce(p_explore_city, '')), '');
begin
  if p_explore_city is not null
     and v_explore_city is not null
     and (
       char_length(v_explore_city) not between 2 and 60
       or char_length(public.normalize_location_text(v_explore_city)) < 2
     ) then
    raise exception 'Ville à explorer invalide' using errcode = '22023';
  end if;

  perform pg_advisory_xact_lock(
    hashtextextended('social-settings:' || v_user_id::text, 0)
  );

  insert into public.member_social_settings as settings (
    member_id, incognito, explore_city, updated_at
  ) values (
    v_user_id,
    coalesce(p_incognito, false),
    case
      when coalesce(p_clear_explore_city, false) then null
      else v_explore_city
    end,
    now()
  )
  on conflict (member_id) do update
  set incognito = coalesce(
        p_incognito,
        settings.incognito
      ),
      explore_city = case
        when coalesce(p_clear_explore_city, false) then null
        when p_explore_city is not null then v_explore_city
        else settings.explore_city
      end,
      updated_at = now();

  return query select * from public.my_social_settings();
end;
$$;

-- Boost : Premium seulement, 30 minutes, une activation par 24 heures.
-- Refusé en mode incognito pour ne pas gaspiller le boost. Si le membre
-- active l'incognito pendant un boost, le temps continue de s'écouler et
-- Découverte continue de le cacher.
create or replace function public.activate_my_boost()
returns table (
  boost_until timestamptz,
  is_boosted boolean,
  boost_available_at timestamptz,
  is_premium boolean
)
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := public.require_approved_member();
  v_settings public.member_social_settings%rowtype;
  v_now timestamptz := now();
  v_boost_until timestamptz;
begin
  if not public.is_premium_member(v_user_id) then
    raise exception 'Premium requis pour activer un boost'
      using errcode = '42501';
  end if;

  perform pg_advisory_xact_lock(
    hashtextextended('social-settings:' || v_user_id::text, 0)
  );

  insert into public.member_social_settings (member_id)
  values (v_user_id)
  on conflict (member_id) do nothing;

  select settings.* into v_settings
  from public.member_social_settings as settings
  where settings.member_id = v_user_id
  for update;

  if coalesce(v_settings.incognito, false) then
    raise exception 'Désactive le mode incognito avant d''activer un boost'
      using errcode = '42501';
  end if;
  if v_settings.boost_last_activated_at is not null
     and v_settings.boost_last_activated_at > v_now - interval '24 hours' then
    raise exception 'Boost déjà utilisé : prochaine activation possible après 24 heures'
      using errcode = '54000';
  end if;

  update public.member_social_settings as settings
  set boost_until = v_now + interval '30 minutes',
      boost_last_activated_at = v_now,
      updated_at = v_now
  where settings.member_id = v_user_id
  returning settings.boost_until into v_boost_until;

  return query select
    v_boost_until,
    true,
    v_now + interval '24 hours',
    true;
end;
$$;

-- ---------------------------------------------------------------------
-- 5. Visiteurs du profil
-- ---------------------------------------------------------------------
-- Retourne false sans rien enregistrer si le visiteur est incognito, si
-- la cible n'est pas approuvée, si un blocage existe, ou si la cible est
-- incognito sans match déjà existant avec le visiteur.
create or replace function public.record_profile_view(p_target_id uuid)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := public.require_approved_member();
begin
  if p_target_id is null or p_target_id = v_user_id then
    return false;
  end if;
  if coalesce((
    select settings.incognito
    from public.member_social_settings as settings
    where settings.member_id = v_user_id
  ), false) then
    return false;
  end if;
  if not exists (
    select 1
    from public.member_profiles as target
    where target.id = p_target_id and target.status = 'approved'
  ) then
    return false;
  end if;
  if exists (
    select 1
    from public.member_blocks as block_row
    where (block_row.blocker_id = v_user_id
           and block_row.blocked_id = p_target_id)
       or (block_row.blocker_id = p_target_id
           and block_row.blocked_id = v_user_id)
  ) then
    return false;
  end if;
  if coalesce((
    select settings.incognito
    from public.member_social_settings as settings
    where settings.member_id = p_target_id
  ), false)
  and not exists (
    select 1
    from public.member_matches as match_row
    where match_row.user_low_id = least(v_user_id, p_target_id)
      and match_row.user_high_id = greatest(v_user_id, p_target_id)
  ) then
    return false;
  end if;

  insert into public.profile_views as view_row (
    viewer_id, target_id, viewed_at
  ) values (
    v_user_id, p_target_id, now()
  )
  on conflict (viewer_id, target_id) do update
  set viewed_at = excluded.viewed_at;

  return true;
end;
$$;

-- Gratuit : une seule ligne avec le compteur, sans aucune identité.
-- Premium : jusqu'à 100 visiteurs récents éligibles. Un visiteur devenu
-- incognito est retiré du compteur et de la liste, sauf match existant.
create or replace function public.my_profile_visitors()
returns table (
  is_premium boolean,
  visitors_count bigint,
  profile_id uuid,
  pseudo text,
  age integer,
  city text,
  public_photo_path text,
  identity_display text[],
  identity_visible boolean,
  visitor_is_premium boolean,
  photo_verified boolean,
  viewed_at timestamptz
)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := public.require_approved_member();
  v_is_premium boolean := public.is_premium_member(v_user_id);
  v_count bigint;
begin
  select count(*) into v_count
  from public.profile_views as view_row
  join public.member_profiles as visitor
    on visitor.id = view_row.viewer_id
  left join public.member_social_settings as visitor_settings
    on visitor_settings.member_id = visitor.id
  where view_row.target_id = v_user_id
    and visitor.status = 'approved'
    and not exists (
      select 1
      from public.member_blocks as block_row
      where (block_row.blocker_id = v_user_id
             and block_row.blocked_id = visitor.id)
         or (block_row.blocker_id = visitor.id
             and block_row.blocked_id = v_user_id)
    )
    and (
      not coalesce(visitor_settings.incognito, false)
      or exists (
        select 1
        from public.member_matches as match_row
        where match_row.user_low_id = least(v_user_id, visitor.id)
          and match_row.user_high_id = greatest(v_user_id, visitor.id)
      )
    );

  if not v_is_premium then
    return query select
      false, coalesce(v_count, 0), null::uuid, null::text, null::integer,
      null::text, null::text, '{}'::text[], false, false, false,
      null::timestamptz;
    return;
  end if;

  if coalesce(v_count, 0) = 0 then
    return query select
      true, 0::bigint, null::uuid, null::text, null::integer,
      null::text, null::text, '{}'::text[], false, false, false,
      null::timestamptz;
    return;
  end if;

  return query
  select
    true,
    v_count,
    visitor.id,
    visitor.pseudo,
    visitor.age,
    visitor.city,
    public_photo.path,
    case
      when coalesce(visitor_prefs.identity_visible, false)
        then coalesce(visitor_prefs.identity_tags, '{}'::text[])
      else '{}'::text[]
    end,
    coalesce(visitor_prefs.identity_visible, false)
      and coalesce(cardinality(visitor_prefs.identity_tags), 0) > 0,
    public.is_premium_member(visitor.id),
    public.domvibe_photo_verified(visitor.id),
    view_row.viewed_at
  from public.profile_views as view_row
  join public.member_profiles as visitor
    on visitor.id = view_row.viewer_id
  left join public.member_social_settings as visitor_settings
    on visitor_settings.member_id = visitor.id
  left join public.member_search_profiles as visitor_prefs
    on visitor_prefs.member_id = visitor.id
  left join lateral (
    select media.storage_path as path
    from public.member_media as media
    where media.owner_id = visitor.id
      and media.media_type = 'photo'
      and media.visibility = 'public'
      and media.status = 'approved'
    order by media.created_at asc
    limit 1
  ) as public_photo on true
  where view_row.target_id = v_user_id
    and visitor.status = 'approved'
    and not exists (
      select 1
      from public.member_blocks as block_row
      where (block_row.blocker_id = v_user_id
             and block_row.blocked_id = visitor.id)
         or (block_row.blocker_id = visitor.id
             and block_row.blocked_id = v_user_id)
    )
    and (
      not coalesce(visitor_settings.incognito, false)
      or exists (
        select 1
        from public.member_matches as match_row
        where match_row.user_low_id = least(v_user_id, visitor.id)
          and match_row.user_high_id = greatest(v_user_id, visitor.id)
      )
    )
  order by view_row.viewed_at desc, visitor.id asc
  limit 100;
end;
$$;

-- ---------------------------------------------------------------------
-- 6. Annuler le dernier Passer
-- ---------------------------------------------------------------------
-- Supprime seulement le Passer le plus récent s'il date de moins de
-- 24 heures, si la cible est toujours approuvée et s'il n'y a ni match ni
-- blocage. Ne restaure jamais un ancien J'aime ni un ancien match.
-- Aucune ligne retournée = rien à annuler.
create or replace function public.undo_last_pass()
returns table (target_id uuid)
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := public.require_approved_member();
  v_target_id uuid;
  v_target_status text;
  v_pass_updated_at timestamptz;
begin
  perform pg_advisory_xact_lock(
    hashtextextended('likes:' || v_user_id::text, 0)
  );

  select swipe.target_id, target.status, swipe.updated_at
    into v_target_id, v_target_status, v_pass_updated_at
  from public.member_swipes as swipe
  join public.member_profiles as target
    on target.id = swipe.target_id
  where swipe.swiper_id = v_user_id
    and swipe.action = 'pass'
    and swipe.updated_at > now() - interval '24 hours'
  order by swipe.updated_at desc, swipe.target_id asc
  limit 1;

  if v_target_id is null or v_target_status <> 'approved' then
    return;
  end if;
  if exists (
    select 1
    from public.member_blocks as block_row
    where (block_row.blocker_id = v_user_id
           and block_row.blocked_id = v_target_id)
       or (block_row.blocker_id = v_target_id
           and block_row.blocked_id = v_user_id)
  ) then
    return;
  end if;
  if exists (
    select 1
    from public.member_matches as match_row
    where match_row.user_low_id = least(v_user_id, v_target_id)
      and match_row.user_high_id = greatest(v_user_id, v_target_id)
  ) then
    return;
  end if;

  delete from public.member_swipes as swipe
  where swipe.swiper_id = v_user_id
    and swipe.target_id = v_target_id
    and swipe.action = 'pass'
    and swipe.updated_at = v_pass_updated_at;

  if found then
    return query select v_target_id;
  end if;
end;
$$;

-- ---------------------------------------------------------------------
-- 7. Découverte phase 13
-- ---------------------------------------------------------------------
-- Basée sur position-profil.sql : mêmes paramètres existants, mêmes
-- filtres d'âge, d'identité, de position, de rôle, de pratique, de
-- distance approximative/exacte consentie, de rayon de déplacement, de
-- blocages, de swipes déjà faits et de filtres Premium ville/envie.
-- Ajouts : p_explore_city en dernier paramètre, identités élargies,
-- exclusion incognito, boost après compatibilité, photo_verified,
-- is_boosted et identity_display en dernières colonnes.
--
-- Ville à explorer : p_explore_city non vide a priorité; sinon la ville
-- enregistrée dans member_social_settings est utilisée. Pour arrêter
-- l'exploration, effacer explore_city avec set_my_social_settings.
-- Si la ville est dans la table locale approximative, elle devient le
-- centre de distance. Sinon, seuls les profils dont la ville normalisée
-- contient ce texte sont montrés, sans distance inventée et sans appliquer
-- le rayon de déplacement ni p_max_distance_km. Pendant l'exploration,
-- exact_distance_m est toujours null pour ne pas révéler la distance
-- depuis le vrai lieu du membre.
drop function if exists public.discovery_profiles(
  boolean, integer, text, text, text[], integer, integer, integer,
  text[], text[], text[]
);
drop function if exists public.discovery_profiles(
  boolean, integer, text, text, text[], integer, integer, integer,
  text[], text[], text[], text
);
create function public.discovery_profiles(
  p_same_desires boolean default false,
  p_limit integer default 20,
  p_city text default '',
  p_desire text default '',
  p_identity_tags text[] default array[
    'gay','bi','trans','queer','hetero',
    'homme','femme-trans','non-binaire'
  ]::text[],
  p_age_min integer default 18,
  p_age_max integer default 99,
  p_max_distance_km integer default null,
  p_position_tags text[] default array['top','versatile','bottom']::text[],
  p_domination_tags text[] default array['dom','soumis','switch']::text[],
  p_practice_tags text[] default array['safe','bareback','both']::text[],
  p_explore_city text default ''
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
  private_requests_enabled boolean,
  is_premium boolean,
  identity_tags text[],
  identity_visible boolean,
  sexual_position text,
  position_visible boolean,
  domination_role text,
  domination_visible boolean,
  sexual_practice text,
  practice_visible boolean,
  approx_distance_km integer,
  exact_distance_m integer,
  travel_radius_km integer,
  sought_age_min integer,
  sought_age_max integer,
  photo_verified boolean,
  is_boosted boolean,
  identity_display text[]
)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_me public.member_profiles%rowtype;
  v_my_identity text[] := '{}'::text[];
  v_my_lat numeric;
  v_my_lng numeric;
  v_city text := trim(coalesce(p_city, ''));
  v_desire text := trim(coalesce(p_desire, ''));
  v_explore_city text := trim(coalesce(p_explore_city, ''));
  v_explore_lat numeric;
  v_explore_lng numeric;
  v_explore_known boolean := false;
  v_identity_tags text[] := coalesce(p_identity_tags, '{}'::text[]);
  v_position_tags text[] := coalesce(p_position_tags, '{}'::text[]);
  v_domination_tags text[] := coalesce(p_domination_tags, '{}'::text[]);
  v_practice_tags text[] := coalesce(p_practice_tags, '{}'::text[]);
  v_my_position text;
  v_my_domination text;
  v_my_practice text;
  v_age_min integer := coalesce(p_age_min, 18);
  v_age_max integer := coalesce(p_age_max, 99);
begin
  if v_user_id is null then
    raise exception 'Connexion requise' using errcode = '42501';
  end if;
  if v_age_min not between 18 and 99
     or v_age_max not between 18 and 99
     or v_age_min > v_age_max then
    raise exception 'Tranche d''âge invalide' using errcode = '22023';
  end if;
  if p_max_distance_km is not null
     and p_max_distance_km not between 5 and 500 then
    raise exception 'Distance invalide' using errcode = '22023';
  end if;
  if not (v_identity_tags <@ array[
    'gay','bi','trans','queer','hetero',
    'homme','femme-trans','non-binaire'
  ]::text[]) then
    raise exception 'Identité recherchée invalide' using errcode = '22023';
  end if;
  if not (v_position_tags <@ array['top','versatile','bottom']::text[]) then
    raise exception 'Position recherchée invalide' using errcode = '22023';
  end if;
  if not (v_domination_tags <@ array['dom','soumis','switch']::text[]) then
    raise exception 'Rôle recherché invalide' using errcode = '22023';
  end if;
  if not (v_practice_tags <@ array['safe','bareback','both']::text[]) then
    raise exception 'Pratique recherchée invalide' using errcode = '22023';
  end if;

  select me.* into v_me
  from public.member_profiles as me
  where me.id = v_user_id and me.status = 'approved';
  if not found then
    return;
  end if;

  select coalesce(prefs.identity_tags, '{}'::text[])
    into v_my_identity
  from public.member_profiles as me
  left join public.member_search_profiles as prefs
    on prefs.member_id = me.id
  where me.id = v_user_id;

  if v_explore_city = '' then
    select coalesce(settings.explore_city, '')
      into v_explore_city
    from public.member_profiles as me
    left join public.member_social_settings as settings
      on settings.member_id = me.id
    where me.id = v_user_id;
    v_explore_city := trim(coalesce(v_explore_city, ''));
  end if;

  if v_explore_city <> ''
     and (
       char_length(v_explore_city) not between 2 and 60
       or char_length(public.normalize_location_text(v_explore_city)) < 2
     ) then
    raise exception 'Ville à explorer invalide' using errcode = '22023';
  end if;

  if v_explore_city <> '' then
    select point.lat, point.lng
      into v_explore_lat, v_explore_lng
    from public.city_approx_point(v_explore_city) as point;
    v_explore_known :=
      v_explore_lat is not null and v_explore_lng is not null;
    if v_explore_known then
      v_my_lat := v_explore_lat;
      v_my_lng := v_explore_lng;
    end if;
  else
    select point.lat, point.lng into v_my_lat, v_my_lng
    from public.profile_search_point(v_user_id) as point;
  end if;

  select position_pref.sexual_position,
         position_pref.domination_role,
         position_pref.sexual_practice
    into v_my_position, v_my_domination, v_my_practice
  from public.member_position_preferences as position_pref
  where position_pref.member_id = v_user_id;

  if (v_city <> '' or v_desire <> '')
     and not public.is_premium_member(v_user_id) then
    raise exception 'Premium requis pour les filtres avancés par ville et par envie'
      using errcode = '42501';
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
    case when candidate.desires_visibility = 'profil'
      then candidate.desires else '{}'::text[] end,
    case when candidate.desires_visibility = 'profil'
      then coalesce(common.values, '{}'::text[]) else '{}'::text[] end,
    case
      when candidate.desires_visibility <> 'profil' then null
      when coalesce(cardinality(v_me.desires), 0) = 0
        or coalesce(cardinality(candidate.desires), 0) = 0 then null
      else round(
        100.0 * coalesce(cardinality(common.values), 0)
        / nullif(cardinality(v_me.desires) + cardinality(candidate.desires)
          - coalesce(cardinality(common.values), 0), 0)
      )::integer
    end,
    public_photo.path,
    case
      when candidate.private_requests_enabled then coalesce((
        select access_request.status
        from public.private_access_requests as access_request
        where access_request.requester_id = v_user_id
          and access_request.owner_id = candidate.id
      ), 'none')
      else 'none'
    end,
    candidate.private_requests_enabled,
    public.is_premium_member(candidate.id),
    case when coalesce(candidate_prefs.identity_visible, false)
      then coalesce(candidate_prefs.identity_tags, '{}'::text[])
      else '{}'::text[] end,
    coalesce(candidate_prefs.identity_visible, false),
    case when coalesce(candidate_position.position_visible, false)
      then candidate_position.sexual_position else null end,
    coalesce(candidate_position.position_visible, false)
      and candidate_position.sexual_position is not null,
    case when coalesce(candidate_position.domination_visible, false)
      then candidate_position.domination_role else null end,
    coalesce(candidate_position.domination_visible, false)
      and candidate_position.domination_role is not null,
    case when coalesce(candidate_position.practice_visible, false)
      then candidate_position.sexual_practice else null end,
    coalesce(candidate_position.practice_visible, false)
      and candidate_position.sexual_practice is not null,
    case
      when distance.km is null then null
      when distance.km <= 5 then 5
      else (round(distance.km / 5.0) * 5)::integer
    end,
    exact_distance.meters,
    case when candidate_prefs.member_id is null then 50
         else candidate_prefs.travel_radius_km end,
    coalesce(candidate_prefs.sought_age_min, 18),
    coalesce(candidate_prefs.sought_age_max, 99),
    public.domvibe_photo_verified(candidate.id),
    coalesce(
      candidate_social.boost_until > now()
        and public.is_premium_member(candidate.id),
      false
    ),
    case when coalesce(candidate_prefs.identity_visible, false)
      then coalesce(candidate_prefs.identity_tags, '{}'::text[])
      else '{}'::text[] end
  from public.member_profiles as candidate
  left join public.member_search_profiles as candidate_prefs
    on candidate_prefs.member_id = candidate.id
  left join public.member_position_preferences as candidate_position
    on candidate_position.member_id = candidate.id
  left join public.member_social_settings as candidate_social
    on candidate_social.member_id = candidate.id
  left join lateral (
    select media.storage_path as path
    from public.member_media as media
    where media.owner_id = candidate.id
      and media.media_type = 'photo'
      and media.visibility = 'public'
      and media.status = 'approved'
    order by media.created_at asc
    limit 1
  ) as public_photo on true
  left join lateral (
    select array_agg(shared.desire order by shared.desire) as values
    from (
      select distinct unnest(v_me.desires) as desire
      intersect
      select distinct unnest(candidate.desires) as desire
    ) as shared
  ) as common on true
  left join lateral public.profile_search_point(candidate.id)
    as candidate_point on true
  left join lateral (
    select public.approx_distance_km(
      v_my_lat, v_my_lng, candidate_point.lat, candidate_point.lng
    ) as km
  ) as distance on true
  left join lateral (
    select case
      when v_explore_city = ''
        then public.exact_distance_m_between(v_user_id, candidate.id)
      else null
    end as meters
  ) as exact_distance on true
  left join lateral (
    select coalesce(exact_distance.meters / 1000.0, distance.km) as km
  ) as effective_distance on true
  where candidate.status = 'approved'
    and candidate.id <> v_user_id
    and candidate.age between v_age_min and v_age_max
    and v_me.age between coalesce(candidate_prefs.sought_age_min, 18)
                     and coalesce(candidate_prefs.sought_age_max, 99)
    -- Incognito : caché de Découverte, sauf match déjà existant. En
    -- pratique un match a déjà un swipe et reste donc hors Découverte.
    and (
      not coalesce(candidate_social.incognito, false)
      or exists (
        select 1
        from public.member_matches as match_row
        where match_row.user_low_id = least(v_user_id, candidate.id)
          and match_row.user_high_id = greatest(v_user_id, candidate.id)
      )
    )
    -- Filtre d'identité restreint : aucun profil masqué, donc aucune fuite.
    and (
      coalesce(cardinality(v_identity_tags), 0) = 0
      or cardinality(v_identity_tags) >= 8
      or (
        coalesce(candidate_prefs.identity_visible, false)
        and coalesce(candidate_prefs.identity_tags, '{}'::text[])
              && v_identity_tags
      )
    )
    -- Préférence du candidat : s'il cherche un sous-ensemble, l'identité
    -- déclarée du membre qui cherche doit en faire partie.
    and (
      cardinality(coalesce(candidate_prefs.sought_identity_tags, array[
        'gay','bi','trans','queer','hetero',
        'homme','femme-trans','non-binaire'
      ]::text[])) >= 8
      or coalesce(candidate_prefs.sought_identity_tags, array[
        'gay','bi','trans','queer','hetero',
        'homme','femme-trans','non-binaire'
      ]::text[]) && v_my_identity
    )
    -- Filtre de position restreint : aucun profil masqué, donc aucune fuite.
    and (
      coalesce(cardinality(v_position_tags), 0) = 0
      or cardinality(v_position_tags) >= 3
      or (
        coalesce(candidate_position.position_visible, false)
        and candidate_position.sexual_position = any(v_position_tags)
      )
    )
    and (
      cardinality(coalesce(candidate_position.sought_positions,
        array['top','versatile','bottom']::text[])) >= 3
      or v_my_position = any(coalesce(candidate_position.sought_positions,
        array['top','versatile','bottom']::text[]))
    )
    -- Filtre Dom/Soumis/Switch restreint : aucun profil masqué.
    and (
      coalesce(cardinality(v_domination_tags), 0) = 0
      or cardinality(v_domination_tags) >= 3
      or (
        coalesce(candidate_position.domination_visible, false)
        and candidate_position.domination_role = any(v_domination_tags)
      )
    )
    and (
      cardinality(coalesce(candidate_position.sought_domination_roles,
        array['dom','soumis','switch']::text[])) >= 3
      or v_my_domination = any(coalesce(
        candidate_position.sought_domination_roles,
        array['dom','soumis','switch']::text[]))
    )
    -- Pratique : « Les deux » est compatible avec Safe et Bareback.
    -- Un filtre restreint exclut toujours les profils masqués.
    and (
      coalesce(cardinality(v_practice_tags), 0) = 0
      or cardinality(v_practice_tags) >= 3
      or (
        coalesce(candidate_position.practice_visible, false)
        and (
          candidate_position.sexual_practice = any(v_practice_tags)
          or (
            candidate_position.sexual_practice = 'both'
            and v_practice_tags && array['safe','bareback']::text[]
          )
        )
      )
    )
    and (
      cardinality(coalesce(candidate_position.sought_practices,
        array['safe','bareback','both']::text[])) >= 3
      or v_my_practice = any(coalesce(candidate_position.sought_practices,
        array['safe','bareback','both']::text[]))
      or (
        v_my_practice = 'both'
        and coalesce(candidate_position.sought_practices,
          array['safe','bareback','both']::text[])
          && array['safe','bareback']::text[]
      )
    )
    -- Ville à explorer inconnue de la table locale : correspondance de
    -- ville normalisée seulement, sans distance inventée.
    and (
      v_explore_city = ''
      or v_explore_known
      or public.normalize_location_text(candidate.city)
           like '%' || public.normalize_location_text(v_explore_city) || '%'
    )
    and (
      p_max_distance_km is null
      or (v_explore_city <> '' and not v_explore_known)
      or (effective_distance.km is not null
          and effective_distance.km <= p_max_distance_km)
    )
    -- Rayon de déplacement du candidat (null = illimité). Si la distance
    -- est inconnue et que son rayon est fini, on ne le montre pas, sauf
    -- correspondance de ville à explorer décrite ci-dessus.
    and (
      (v_explore_city <> '' and not v_explore_known)
      or (
        candidate_prefs.member_id is not null
          and candidate_prefs.travel_radius_km is null
      )
      or (
        effective_distance.km is not null
        and effective_distance.km
              <= coalesce(candidate_prefs.travel_radius_km, 50)
      )
    )
    and not exists (
      select 1 from public.member_swipes as swipe
      where swipe.swiper_id = v_user_id and swipe.target_id = candidate.id
    )
    and not exists (
      select 1 from public.member_blocks as block_row
      where (block_row.blocker_id = v_user_id
             and block_row.blocked_id = candidate.id)
         or (block_row.blocker_id = candidate.id
             and block_row.blocked_id = v_user_id)
    )
    and (
      not coalesce(p_same_desires, false)
      or (candidate.desires_visibility = 'profil'
          and coalesce(cardinality(common.values), 0) > 0)
    )
    and (v_city = '' or candidate.city ilike '%' || v_city || '%')
    and (
      v_desire = ''
      or (candidate.desires_visibility = 'profil'
          and candidate.desires @> array[v_desire])
    )
  order by
    case when candidate.desires_visibility = 'profil'
      then coalesce(cardinality(common.values), 0) else 0 end desc,
    coalesce(
      candidate_social.boost_until > now()
        and public.is_premium_member(candidate.id),
      false
    ) desc,
    public.is_premium_member(candidate.id) desc,
    effective_distance.km asc nulls last,
    candidate.created_at asc,
    candidate.id asc
  limit least(greatest(coalesce(p_limit, 20), 1), 50);
end;
$$;

-- ---------------------------------------------------------------------
-- 8. Carte des proches : l'incognito remplace la visibilité carte
-- ---------------------------------------------------------------------
-- Même signature et même retour que phase7-carte-proches.sql. Un membre
-- incognito n'apparaît pas, même s'il avait activé la carte, et ne peut
-- pas utiliser la carte sans désactiver l'incognito : la réciprocité de
-- la carte est ainsi conservée. Aucune coordonnée n'est retournée.
drop function if exists public.nearby_members(integer, integer, integer, text[]);
create function public.nearby_members(
  p_radius_km integer default 50,
  p_age_min integer default 18,
  p_age_max integer default 99,
  p_identity_tags text[] default null
)
returns table (
  profile_id uuid,
  pseudo text,
  age integer,
  city text,
  identity_tags text[],
  is_premium boolean,
  approx_distance_km numeric,
  exact_distance_m integer,
  sector text,
  public_photo_path text
)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_uid uuid := public.require_approved_member();
  v_radius integer := least(greatest(coalesce(p_radius_km, 50), 1), 500);
  v_age_min integer := least(greatest(coalesce(p_age_min, 18), 18), 99);
  v_age_max integer := least(greatest(coalesce(p_age_max, 99), 18), 99);
  v_my_lat numeric;
  v_my_lng numeric;
begin
  if p_identity_tags is not null
     and not (p_identity_tags <@ array[
       'gay','bi','trans','queer','hetero',
       'homme','femme-trans','non-binaire'
     ]::text[]) then
    raise exception 'Identité recherchée invalide' using errcode = '22023';
  end if;
  if coalesce((
    select settings.incognito
    from public.member_social_settings as settings
    where settings.member_id = v_uid
  ), false) then
    raise exception 'Désactive le mode incognito pour utiliser la carte des proches. La carte est réciproque : pour voir les zones des autres, tu dois aussi apparaître en zone approximative.'
      using errcode = '42501';
  end if;
  if not coalesce((
    select mv.visible_on_map
    from public.member_map_visibility as mv
    where mv.member_id = v_uid
  ), false) then
    raise exception 'Active « Apparaître sur la carte des proches » pour voir les membres proches. C''est réciproque : tu apparais aussi, en zone approximative seulement.'
      using errcode = '42501';
  end if;

  select pt.lat, pt.lng into v_my_lat, v_my_lng
  from public.profile_search_point(v_uid) as pt;
  if v_my_lat is null or v_my_lng is null then
    raise exception 'Ajoute ta ville approximative, ton secteur postal de 3 caractères ou ta position de téléphone arrondie dans Mon profil pour utiliser la carte.'
      using errcode = '22023';
  end if;

  return query
  select
    mp.id,
    mp.pseudo,
    mp.age,
    mp.city,
    case when coalesce(sp.identity_visible, false)
      then coalesce(sp.identity_tags, '{}'::text[])
      else '{}'::text[] end,
    public.is_premium_member(mp.id),
    public.approx_distance_km(v_my_lat, v_my_lng, pt.lat, pt.lng),
    public.exact_distance_m_between(v_uid, mp.id),
    public.approx_sector(v_my_lat, v_my_lng, pt.lat, pt.lng),
    (
      select mm.storage_path
      from public.member_media as mm
      where mm.owner_id = mp.id
        and mm.media_type = 'photo'
        and mm.visibility = 'public'
        and mm.status = 'approved'
      order by mm.created_at asc
      limit 1
    )
  from public.member_profiles as mp
  join public.member_map_visibility as mv
    on mv.member_id = mp.id and mv.visible_on_map = true
  left join public.member_search_profiles as sp
    on sp.member_id = mp.id
  left join public.member_social_settings as social_settings
    on social_settings.member_id = mp.id
  cross join lateral public.profile_search_point(mp.id) as pt
  where mp.id <> v_uid
    and mp.status = 'approved'
    and not coalesce(social_settings.incognito, false)
    and mp.age between v_age_min and v_age_max
    and pt.lat is not null and pt.lng is not null
    and public.approx_distance_km(v_my_lat, v_my_lng, pt.lat, pt.lng)
          <= v_radius
    and (
      p_identity_tags is null or cardinality(p_identity_tags) = 0
      or (
        coalesce(sp.identity_visible, false)
        and coalesce(sp.identity_tags, '{}'::text[]) && p_identity_tags
      )
    )
    and not exists (
      select 1
      from public.member_blocks as mb
      where (mb.blocker_id = v_uid and mb.blocked_id = mp.id)
         or (mb.blocker_id = mp.id and mb.blocked_id = v_uid)
    )
  order by
    public.approx_distance_km(v_my_lat, v_my_lng, pt.lat, pt.lng) asc,
    mp.id asc
  limit 100;
end;
$$;

-- ---------------------------------------------------------------------
-- 9. J'aime / Super J'aime / Passer
-- ---------------------------------------------------------------------
-- Basée sur correction-jaime.sql, sans ON CONFLICT ambigu avec la colonne
-- de sortie target_id. Gratuit : 20 J'aime ou Super J'aime par 24 heures.
-- Premium : J'aime illimités. Tous : maximum 3 Super J'aime par 24 heures.
-- Un Super J'aime crée un match exactement comme un J'aime si l'autre
-- membre a fait J'aime ou Super J'aime. Passer supprime le match existant,
-- comme avant. Un membre incognito peut aimer explicitement : ce geste
-- volontaire reste visible dans Qui m'a aimé et dans les matchs.
create or replace function public.swipe_profile(
  p_target_id uuid,
  p_action text
)
returns table (matched boolean, target_id uuid)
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
  v_existing_action text;
begin
  if v_user_id is null then
    raise exception 'Connexion requise' using errcode = '42501';
  end if;
  if p_target_id is null or p_target_id = v_user_id then
    raise exception 'Profil invalide' using errcode = '22023';
  end if;
  if p_action not in ('pass', 'like', 'superlike') then
    raise exception 'Action invalide' using errcode = '22023';
  end if;

  v_low_id := least(v_user_id, p_target_id);
  v_high_id := greatest(v_user_id, p_target_id);

  perform pg_advisory_xact_lock(
    hashtextextended(v_low_id::text || ':' || v_high_id::text, 0)
  );
  perform pg_advisory_xact_lock(
    hashtextextended('likes:' || v_user_id::text, 0)
  );

  if not exists (
    select 1
    from public.member_profiles as me
    where me.id = v_user_id and me.status = 'approved'
  ) then
    raise exception 'Ton profil doit être approuvé' using errcode = '42501';
  end if;
  if not exists (
    select 1
    from public.member_profiles as target
    where target.id = p_target_id and target.status = 'approved'
  ) then
    raise exception 'Ce profil n’est pas disponible' using errcode = '42501';
  end if;
  if exists (
    select 1
    from public.member_blocks as block_row
    where (block_row.blocker_id = v_user_id
           and block_row.blocked_id = p_target_id)
       or (block_row.blocker_id = p_target_id
           and block_row.blocked_id = v_user_id)
  ) then
    raise exception 'Ce profil n’est pas disponible' using errcode = '42501';
  end if;

  select swipe.action into v_existing_action
  from public.member_swipes as swipe
  where swipe.swiper_id = v_user_id and swipe.target_id = p_target_id;

  if p_action in ('like', 'superlike')
     and coalesce(v_existing_action, '') not in ('like', 'superlike')
     and not public.is_premium_member(v_user_id)
     and (
       select count(*)
       from public.member_swipes as recent
       where recent.swiper_id = v_user_id
         and recent.action in ('like', 'superlike')
         and recent.updated_at > now() - interval '24 hours'
     ) >= 20 then
    raise exception 'Limite gratuite atteinte : 20 J’aime par 24 heures. Premium donne des J’aime illimités.'
      using errcode = '54000';
  end if;

  if p_action = 'superlike'
     and coalesce(v_existing_action, '') <> 'superlike'
     and (
       select count(*)
       from public.member_swipes as recent
       where recent.swiper_id = v_user_id
         and recent.action = 'superlike'
         and recent.updated_at > now() - interval '24 hours'
     ) >= 3 then
    raise exception 'Limite Super J’aime atteinte : 3 par 24 heures.'
      using errcode = '54000';
  end if;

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
      and reciprocal.action in ('like', 'superlike')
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

-- ---------------------------------------------------------------------
-- 10. Qui m'a aimé : Super J'aime compté et signalé
-- ---------------------------------------------------------------------
-- Basée sur position-profil.sql. Colonnes ajoutées à la fin seulement :
-- is_superlike et photo_verified. Gratuit : compteur seulement.
drop function if exists public.who_liked_me();
create function public.who_liked_me()
returns table (
  is_premium boolean,
  likes_count bigint,
  profile_id uuid,
  pseudo text,
  age integer,
  city text,
  bio text,
  intention text,
  discretion text,
  public_photo_path text,
  liked_at timestamptz,
  liker_is_premium boolean,
  approx_distance_km integer,
  exact_distance_m integer,
  sexual_position text,
  position_visible boolean,
  domination_role text,
  domination_visible boolean,
  sexual_practice text,
  practice_visible boolean,
  is_superlike boolean,
  photo_verified boolean
)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_is_premium boolean;
  v_count bigint;
begin
  if v_user_id is null then
    raise exception 'Connexion requise' using errcode = '42501';
  end if;
  if not exists (
    select 1
    from public.member_profiles as me
    where me.id = v_user_id and me.status = 'approved'
  ) then
    return;
  end if;

  v_is_premium := public.is_premium_member(v_user_id);

  select count(*) into v_count
  from public.member_swipes as swipe
  join public.member_profiles as liker
    on liker.id = swipe.swiper_id
  where swipe.target_id = v_user_id
    and swipe.action in ('like', 'superlike')
    and liker.status = 'approved'
    and not exists (
      select 1
      from public.member_swipes as mine
      where mine.swiper_id = v_user_id and mine.target_id = liker.id
    )
    and not exists (
      select 1
      from public.member_matches as match_row
      where match_row.user_low_id = least(v_user_id, liker.id)
        and match_row.user_high_id = greatest(v_user_id, liker.id)
    )
    and not exists (
      select 1
      from public.member_blocks as block_row
      where (block_row.blocker_id = v_user_id
             and block_row.blocked_id = liker.id)
         or (block_row.blocker_id = liker.id
             and block_row.blocked_id = v_user_id)
    );

  if not v_is_premium then
    return query select
      false, coalesce(v_count, 0), null::uuid, null::text, null::integer,
      null::text, null::text, null::text, null::text, null::text,
      null::timestamptz, false, null::integer, null::integer, null::text,
      false, null::text, false, null::text, false, false, false;
    return;
  end if;

  if coalesce(v_count, 0) = 0 then
    return query select
      true, 0::bigint, null::uuid, null::text, null::integer,
      null::text, null::text, null::text, null::text, null::text,
      null::timestamptz, false, null::integer, null::integer, null::text,
      false, null::text, false, null::text, false, false, false;
    return;
  end if;

  return query
  select
    true,
    v_count,
    liker.id,
    liker.pseudo,
    liker.age,
    liker.city,
    liker.bio,
    liker.intention,
    liker.discretion,
    (
      select media.storage_path
      from public.member_media as media
      where media.owner_id = liker.id
        and media.media_type = 'photo'
        and media.visibility = 'public'
        and media.status = 'approved'
      order by media.created_at asc
      limit 1
    ),
    swipe.updated_at,
    public.is_premium_member(liker.id),
    case
      when approx_distance.km is null then null
      when approx_distance.km <= 5 then 5
      else (round(approx_distance.km / 5.0) * 5)::integer
    end,
    public.exact_distance_m_between(v_user_id, liker.id),
    case when coalesce(liker_position.position_visible, false)
      then liker_position.sexual_position else null end,
    coalesce(liker_position.position_visible, false)
      and liker_position.sexual_position is not null,
    case when coalesce(liker_position.domination_visible, false)
      then liker_position.domination_role else null end,
    coalesce(liker_position.domination_visible, false)
      and liker_position.domination_role is not null,
    case when coalesce(liker_position.practice_visible, false)
      then liker_position.sexual_practice else null end,
    coalesce(liker_position.practice_visible, false)
      and liker_position.sexual_practice is not null,
    swipe.action = 'superlike',
    public.domvibe_photo_verified(liker.id)
  from public.member_swipes as swipe
  join public.member_profiles as liker
    on liker.id = swipe.swiper_id
  left join public.member_position_preferences as liker_position
    on liker_position.member_id = liker.id
  left join lateral public.profile_search_point(v_user_id)
    as my_point on true
  left join lateral public.profile_search_point(liker.id)
    as liker_point on true
  left join lateral (
    select public.approx_distance_km(
      my_point.lat, my_point.lng, liker_point.lat, liker_point.lng
    ) as km
  ) as approx_distance on true
  where swipe.target_id = v_user_id
    and swipe.action in ('like', 'superlike')
    and liker.status = 'approved'
    and not exists (
      select 1
      from public.member_swipes as mine
      where mine.swiper_id = v_user_id and mine.target_id = liker.id
    )
    and not exists (
      select 1
      from public.member_matches as match_row
      where match_row.user_low_id = least(v_user_id, liker.id)
        and match_row.user_high_id = greatest(v_user_id, liker.id)
    )
    and not exists (
      select 1
      from public.member_blocks as block_row
      where (block_row.blocker_id = v_user_id
             and block_row.blocked_id = liker.id)
         or (block_row.blocker_id = liker.id
             and block_row.blocked_id = v_user_id)
    )
  order by
    (swipe.action = 'superlike') desc,
    swipe.updated_at desc,
    liker.id asc;
end;
$$;

-- ---------------------------------------------------------------------
-- 11. Admin : valeur par défaut des identités recherchées élargie
-- ---------------------------------------------------------------------
-- Même signature et mêmes colonnes que position-profil.sql. L'identité
-- reste montrée à l'équipe seulement si le membre choisit de l'afficher.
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
  updated_at timestamptz,
  is_premium boolean,
  subscription_status text,
  premium_until timestamptz,
  identity_tags text[],
  identity_visible boolean,
  sought_identity_tags text[],
  sought_age_min integer,
  sought_age_max integer,
  travel_radius_km integer,
  sexual_position text,
  position_visible boolean,
  sought_positions text[],
  domination_role text,
  domination_visible boolean,
  sought_domination_roles text[],
  sexual_practice text,
  practice_visible boolean,
  sought_practices text[]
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
    profile.id, profile.pseudo, profile.age, profile.city, profile.bio,
    profile.intention, profile.desires, profile.limits_text,
    profile.discretion, profile.desires_visibility, profile.status,
    profile.role, profile.private_unlock_on_match,
    profile.private_requests_enabled, profile.created_at, profile.updated_at,
    public.is_premium_member(profile.id),
    coalesce(subscription.status, 'free'),
    subscription.current_period_end,
    case when coalesce(prefs.identity_visible, false)
      then coalesce(prefs.identity_tags, '{}'::text[])
      else '{}'::text[] end,
    coalesce(prefs.identity_visible, false),
    coalesce(prefs.sought_identity_tags, array[
      'gay','bi','trans','queer','hetero',
      'homme','femme-trans','non-binaire'
    ]::text[]),
    coalesce(prefs.sought_age_min, 18),
    coalesce(prefs.sought_age_max, 99),
    case when prefs.member_id is null then 50
         else prefs.travel_radius_km end,
    case when coalesce(position_pref.position_visible, false)
      then position_pref.sexual_position else null end,
    coalesce(position_pref.position_visible, false)
      and position_pref.sexual_position is not null,
    coalesce(position_pref.sought_positions,
      array['top','versatile','bottom']::text[]),
    case when coalesce(position_pref.domination_visible, false)
      then position_pref.domination_role else null end,
    coalesce(position_pref.domination_visible, false)
      and position_pref.domination_role is not null,
    coalesce(position_pref.sought_domination_roles,
      array['dom','soumis','switch']::text[]),
    case when coalesce(position_pref.practice_visible, false)
      then position_pref.sexual_practice else null end,
    coalesce(position_pref.practice_visible, false)
      and position_pref.sexual_practice is not null,
    coalesce(position_pref.sought_practices,
      array['safe','bareback','both']::text[])
  from public.member_profiles as profile
  left join public.member_subscriptions as subscription
    on subscription.member_id = profile.id
  left join public.member_search_profiles as prefs
    on prefs.member_id = profile.id
  left join public.member_position_preferences as position_pref
    on position_pref.member_id = profile.id
  where (p_status = 'all' or profile.status = p_status)
    and (v_search = '' or profile.pseudo ilike '%' || v_search || '%')
  order by
    case when profile.status = 'pending' then 0 else 1 end,
    profile.created_at asc
  limit v_limit;
end;
$$;

-- ---------------------------------------------------------------------
-- 12. Droits : RPC membres seulement, jamais anon ni public
-- ---------------------------------------------------------------------
revoke all on function public.phase13_ready() from public, anon;
revoke all on function public.my_social_settings() from public, anon;
revoke all on function public.set_my_social_settings(boolean, text, boolean)
  from public, anon;
revoke all on function public.activate_my_boost() from public, anon;
revoke all on function public.record_profile_view(uuid) from public, anon;
revoke all on function public.my_profile_visitors() from public, anon;
revoke all on function public.undo_last_pass() from public, anon;
revoke all on function public.discovery_profiles(
  boolean, integer, text, text, text[], integer, integer, integer,
  text[], text[], text[], text
) from public, anon;
revoke all on function public.nearby_members(integer, integer, integer, text[])
  from public, anon;
revoke all on function public.swipe_profile(uuid, text) from public, anon;
revoke all on function public.who_liked_me() from public, anon;
revoke all on function public.admin_list_profiles(text, text, integer)
  from public, anon;

grant execute on function public.phase13_ready() to authenticated;
grant execute on function public.my_social_settings() to authenticated;
grant execute on function public.set_my_social_settings(boolean, text, boolean)
  to authenticated;
grant execute on function public.activate_my_boost() to authenticated;
grant execute on function public.record_profile_view(uuid) to authenticated;
grant execute on function public.my_profile_visitors() to authenticated;
grant execute on function public.undo_last_pass() to authenticated;
grant execute on function public.discovery_profiles(
  boolean, integer, text, text, text[], integer, integer, integer,
  text[], text[], text[], text
) to authenticated;
grant execute on function public.nearby_members(integer, integer, integer, text[])
  to authenticated;
grant execute on function public.swipe_profile(uuid, text) to authenticated;
grant execute on function public.who_liked_me() to authenticated;
grant execute on function public.admin_list_profiles(text, text, integer)
  to authenticated;

select 'DomVibe phase 13 social large prete' as resultat;
