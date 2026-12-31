-- Envies secrètes — Vérification Supabase en lecture seule
-- À exécuter dans une nouvelle requête du SQL Editor du projet
-- Envies-secretes, après les phases 1 à 13, la distance exacte, les préférences DomVibe, le social large, les préparations CCBill et Verotel désactivées et les scripts correctifs.
--
-- IMPORTANT : ce script vérifie les objets réellement installés dans la
-- base (tables, colonnes, fonctions, protections et droits). Il ne peut pas
-- relire le texte historique des requêtes enregistrées dans le dashboard.
-- Il contient une seule requête de lecture : aucune donnée de membre,
-- aucun courriel, aucune adresse IP, aucun code postal et aucune
-- coordonnée ne sont retournés.
--
-- Résultat attendu : une ligne par vérification, puis le résumé final
-- « Envies secretes verification terminee ». Un statut MANQUANT ou
-- À VÉRIFIER doit être envoyé en capture pour diagnostic.

with expected_tables(ord, table_name, label) as (
  values
    (1, 'member_profiles', 'Profils'),
    (2, 'member_swipes', 'J’aime / Passer'),
    (3, 'member_matches', 'Matchs'),
    (4, 'member_blocks', 'Blocages'),
    (5, 'private_access_requests', 'Demandes d’accès privé'),
    (6, 'member_media', 'Photos et vidéos'),
    (7, 'member_reports', 'Signalements'),
    (8, 'moderation_log', 'Journal de modération'),
    (9, 'member_auto_mutes', 'Sourdines automatiques'),
    (10, 'member_messages', 'Messages privés'),
    (11, 'member_subscriptions', 'Abonnements Premium'),
    (12, 'member_search_profiles', 'Recherche et distance'),
    (13, 'member_precise_locations', 'Distance exacte avec consentement'),
    (14, 'member_map_visibility', 'Carte des proches (zones)'),
    (15, 'social_posts', 'Stories et fil'),
    (16, 'social_likes', 'J’aime du fil'),
    (17, 'social_comments', 'Commentaires du fil'),
    (18, 'social_reports', 'Signalements du fil'),
    (19, 'community_groups', 'Groupes'),
    (20, 'group_members', 'Membres des groupes'),
    (21, 'group_messages', 'Messages de groupe'),
    (22, 'group_reports', 'Signalements de groupes'),
    (23, 'video_calls', 'Appels caméra Premium'),
    (24, 'call_signals', 'Signalisation des appels'),
    (25, 'member_preferences', 'International et Pride'),
    (26, 'member_position_preferences', 'Préférences DomVibe du profil'),
    (27, 'member_safety_cards', 'Cartes de sécurité DomVibe+'),
    (28, 'safety_checkins', 'Check-ins de sécurité'),
    (29, 'safety_acknowledgements', 'Confirmations de consentement'),
    (30, 'domvibe_events', 'Soirées VIP DomVibe'),
    (31, 'domvibe_event_rsvps', 'Inscriptions aux soirées'),
    (32, 'domvibe_event_reports', 'Signalements de soirées'),
    (33, 'domvibe_challenges', 'Défis DomVibe'),
    (34, 'member_badges', 'Badges des membres'),
    (35, 'member_badge_visibility', 'Visibilité des badges'),
    (36, 'member_challenge_rewards', 'Récompense défis VIP 7 jours'),
    (37, 'payment_provider_config', 'Configuration CCBill/Verotel désactivée'),
    (38, 'payment_checkout_sessions', 'Sessions de paiement CCBill/Verotel'),
    (39, 'payment_subscriptions', 'Abonnements CCBill/Verotel'),
    (40, 'payment_transactions', 'Transactions CCBill/Verotel'),
    (41, 'payment_webhook_events', 'Webhooks/postbacks CCBill/Verotel idempotents'),
    (42, 'member_social_settings', 'Incognito, ville à explorer et boost'),
    (43, 'profile_views', 'Visiteurs du profil')
),
table_checks as (
  select
    e.ord,
    'Table ' || e.label as verification,
    case
      when c.oid is null then '❌ MANQUANT'
      when not c.relrowsecurity then '⚠️ À VÉRIFIER'
      else '✅ OK'
    end as statut,
    case
      when c.oid is null then 'public.' || e.table_name || ' introuvable'
      when not c.relrowsecurity then 'public.' || e.table_name || ' existe, mais RLS est désactivée'
      else 'public.' || e.table_name || ' existe et RLS est activée'
    end as detail
  from expected_tables e
  left join pg_catalog.pg_namespace n on n.nspname = 'public'
  left join pg_catalog.pg_class c
    on c.relnamespace = n.oid
   and c.relname = e.table_name
   and c.relkind in ('r', 'p')
),
expected_columns(table_name, column_name) as (
  values
    ('member_profiles', 'id'),
    ('member_profiles', 'pseudo'),
    ('member_profiles', 'age'),
    ('member_profiles', 'city'),
    ('member_profiles', 'bio'),
    ('member_profiles', 'intention'),
    ('member_profiles', 'desires'),
    ('member_profiles', 'limits_text'),
    ('member_profiles', 'discretion'),
    ('member_profiles', 'desires_visibility'),
    ('member_profiles', 'status'),
    ('member_profiles', 'role'),
    ('member_profiles', 'private_unlock_on_match'),
    ('member_profiles', 'private_requests_enabled'),
    ('member_profiles', 'created_at'),
    ('member_profiles', 'updated_at'),
    ('member_swipes', 'swiper_id'),
    ('member_swipes', 'target_id'),
    ('member_swipes', 'action'),
    ('member_swipes', 'created_at'),
    ('member_swipes', 'updated_at'),
    ('member_matches', 'user_low_id'),
    ('member_matches', 'user_high_id'),
    ('member_matches', 'created_at'),
    ('member_blocks', 'blocker_id'),
    ('member_blocks', 'blocked_id'),
    ('member_blocks', 'created_at'),
    ('private_access_requests', 'requester_id'),
    ('private_access_requests', 'owner_id'),
    ('private_access_requests', 'status'),
    ('private_access_requests', 'created_at'),
    ('private_access_requests', 'updated_at'),
    ('private_access_requests', 'responded_at'),
    ('member_media', 'id'),
    ('member_media', 'owner_id'),
    ('member_media', 'media_type'),
    ('member_media', 'visibility'),
    ('member_media', 'status'),
    ('member_media', 'duration_seconds'),
    ('member_media', 'storage_path'),
    ('member_media', 'reviewed_by'),
    ('member_media', 'reviewed_at'),
    ('member_media', 'created_at'),
    ('member_media', 'updated_at'),
    ('member_reports', 'id'),
    ('member_reports', 'reporter_id'),
    ('member_reports', 'reported_id'),
    ('member_reports', 'reason'),
    ('member_reports', 'detail'),
    ('member_reports', 'status'),
    ('member_reports', 'reviewed_by'),
    ('member_reports', 'reviewed_at'),
    ('member_reports', 'created_at'),
    ('member_reports', 'updated_at'),
    ('moderation_log', 'id'),
    ('moderation_log', 'actor_id'),
    ('moderation_log', 'actor_role'),
    ('moderation_log', 'action'),
    ('moderation_log', 'target_type'),
    ('moderation_log', 'target_id'),
    ('moderation_log', 'target_pseudo'),
    ('moderation_log', 'note'),
    ('moderation_log', 'created_at'),
    ('member_auto_mutes', 'profile_id'),
    ('member_auto_mutes', 'report_id'),
    ('member_auto_mutes', 'reason'),
    ('member_auto_mutes', 'created_at'),
    ('member_messages', 'id'),
    ('member_messages', 'user_low_id'),
    ('member_messages', 'user_high_id'),
    ('member_messages', 'sender_id'),
    ('member_messages', 'body'),
    ('member_messages', 'created_at'),
    ('member_messages', 'read_at'),
    ('member_subscriptions', 'member_id'),
    ('member_subscriptions', 'plan'),
    ('member_subscriptions', 'status'),
    ('member_subscriptions', 'price_cents'),
    ('member_subscriptions', 'currency'),
    ('member_subscriptions', 'starts_at'),
    ('member_subscriptions', 'current_period_end'),
    ('member_subscriptions', 'cancel_at_period_end'),
    ('member_subscriptions', 'source'),
    ('member_subscriptions', 'provider_customer_id'),
    ('member_subscriptions', 'provider_subscription_id'),
    ('member_subscriptions', 'created_at'),
    ('member_subscriptions', 'updated_at'),
    ('member_search_profiles', 'member_id'),
    ('member_search_profiles', 'identity_tags'),
    ('member_search_profiles', 'identity_visible'),
    ('member_search_profiles', 'sought_identity_tags'),
    ('member_search_profiles', 'sought_age_min'),
    ('member_search_profiles', 'sought_age_max'),
    ('member_search_profiles', 'travel_radius_km'),
    ('member_search_profiles', 'postal_prefix'),
    ('member_search_profiles', 'approx_lat'),
    ('member_search_profiles', 'approx_lng'),
    ('member_search_profiles', 'created_at'),
    ('member_search_profiles', 'updated_at'),
    ('member_precise_locations', 'member_id'),
    ('member_precise_locations', 'enabled'),
    ('member_precise_locations', 'precise_lat'),
    ('member_precise_locations', 'precise_lng'),
    ('member_precise_locations', 'accuracy_m'),
    ('member_precise_locations', 'shared_at'),
    ('member_precise_locations', 'expires_at'),
    ('member_precise_locations', 'created_at'),
    ('member_precise_locations', 'updated_at'),
    ('member_map_visibility', 'member_id'),
    ('member_map_visibility', 'visible_on_map'),
    ('social_posts', 'id'), ('social_posts', 'author_id'),
    ('social_posts', 'kind'), ('social_posts', 'body'),
    ('social_posts', 'media_id'), ('social_posts', 'status'),
    ('social_posts', 'expires_at'),
    ('social_likes', 'post_id'), ('social_likes', 'member_id'),
    ('social_comments', 'id'), ('social_comments', 'post_id'),
    ('social_comments', 'author_id'), ('social_comments', 'status'),
    ('social_reports', 'id'), ('social_reports', 'reporter_id'),
    ('social_reports', 'reason'), ('social_reports', 'status'),
    ('community_groups', 'id'), ('community_groups', 'name'),
    ('community_groups', 'theme'), ('community_groups', 'status'),
    ('community_groups', 'created_by'),
    ('group_members', 'group_id'), ('group_members', 'member_id'),
    ('group_members', 'role'), ('group_members', 'status'),
    ('group_messages', 'id'), ('group_messages', 'group_id'),
    ('group_messages', 'author_id'), ('group_messages', 'status'),
    ('group_reports', 'id'), ('group_reports', 'reporter_id'),
    ('group_reports', 'reason'), ('group_reports', 'status'),
    ('video_calls', 'id'), ('video_calls', 'caller_id'),
    ('video_calls', 'callee_id'), ('video_calls', 'status'),
    ('video_calls', 'expires_at'),
    ('call_signals', 'id'), ('call_signals', 'call_id'),
    ('call_signals', 'sender_id'), ('call_signals', 'kind'),
    ('call_signals', 'payload'),
    ('member_preferences', 'member_id'),
    ('member_preferences', 'country_code'),
    ('member_preferences', 'timezone'),
    ('member_preferences', 'currency'),
    ('member_preferences', 'pride_badge'),
    ('member_preferences', 'pride_theme'),
    ('member_position_preferences', 'member_id'),
    ('member_position_preferences', 'sexual_position'),
    ('member_position_preferences', 'position_visible'),
    ('member_position_preferences', 'sought_positions'),
    ('member_position_preferences', 'domination_role'),
    ('member_position_preferences', 'domination_visible'),
    ('member_position_preferences', 'sought_domination_roles'),
    ('member_position_preferences', 'sexual_practice'),
    ('member_position_preferences', 'practice_visible'),
    ('member_position_preferences', 'sought_practices'),
    ('member_safety_cards', 'member_id'),
    ('member_safety_cards', 'hard_limits'),
    ('member_safety_cards', 'soft_limits'),
    ('member_safety_cards', 'safe_word'),
    ('member_safety_cards', 'safe_signal'),
    ('member_safety_cards', 'aftercare'),
    ('member_safety_cards', 'share_with_matches'),
    ('safety_checkins', 'id'), ('safety_checkins', 'owner_id'),
    ('safety_checkins', 'match_id'), ('safety_checkins', 'starts_at'),
    ('safety_checkins', 'expected_end_at'),
    ('safety_checkins', 'share_with_match'),
    ('safety_checkins', 'status'),
    ('safety_acknowledgements', 'actor_id'),
    ('safety_acknowledgements', 'target_id'),
    ('safety_acknowledgements', 'limits_read'),
    ('safety_acknowledgements', 'safe_word_agreed'),
    ('safety_acknowledgements', 'checkin_agreed'),
    ('domvibe_events', 'id'), ('domvibe_events', 'organizer_id'),
    ('domvibe_events', 'title'), ('domvibe_events', 'city'),
    ('domvibe_events', 'neighborhood'),
    ('domvibe_events', 'exact_address'),
    ('domvibe_events', 'starts_at'), ('domvibe_events', 'ends_at'),
    ('domvibe_events', 'capacity'), ('domvibe_events', 'rules_text'),
    ('domvibe_events', 'status'),
    ('domvibe_event_rsvps', 'event_id'),
    ('domvibe_event_rsvps', 'member_id'),
    ('domvibe_event_rsvps', 'status'),
    ('domvibe_event_reports', 'id'),
    ('domvibe_event_reports', 'reporter_id'),
    ('domvibe_event_reports', 'event_id'),
    ('domvibe_event_reports', 'reason'),
    ('domvibe_event_reports', 'status'),
    ('domvibe_challenges', 'code'), ('domvibe_challenges', 'points'),
    ('domvibe_challenges', 'active'),
    ('member_badges', 'member_id'),
    ('member_badges', 'challenge_code'),
    ('member_badge_visibility', 'member_id'),
    ('member_badge_visibility', 'badges_visible'),
    ('member_challenge_rewards', 'member_id'),
    ('member_challenge_rewards', 'reward_code'),
    ('member_challenge_rewards', 'cycle'),
    ('member_challenge_rewards', 'granted_at'),
    ('member_challenge_rewards', 'premium_starts_at'),
    ('member_challenge_rewards', 'premium_ends_at'),
    ('member_challenge_rewards', 'challenge_count'),
    ('member_challenge_rewards', 'total_points'),
    ('payment_provider_config', 'provider'),
    ('payment_provider_config', 'enabled'),
    ('payment_provider_config', 'price_cents'),
    ('payment_provider_config', 'currency'),
    ('payment_provider_config', 'period_days'),
    ('payment_checkout_sessions', 'id'),
    ('payment_checkout_sessions', 'member_id'),
    ('payment_checkout_sessions', 'status'),
    ('payment_checkout_sessions', 'price_cents'),
    ('payment_checkout_sessions', 'currency'),
    ('payment_checkout_sessions', 'expires_at'),
    ('payment_subscriptions', 'member_id'),
    ('payment_subscriptions', 'provider_subscription_id'),
    ('payment_subscriptions', 'status'),
    ('payment_subscriptions', 'current_period_end'),
    ('payment_subscriptions', 'cancel_at_period_end'),
    ('payment_subscriptions', 'preserved_entitlement_end'),
    ('payment_transactions', 'member_id'),
    ('payment_transactions', 'provider_transaction_id'),
    ('payment_transactions', 'transaction_type'),
    ('payment_transactions', 'status'),
    ('payment_transactions', 'amount_cents'),
    ('payment_transactions', 'currency'),
    ('payment_webhook_events', 'event_key'),
    ('payment_webhook_events', 'event_type'),
    ('payment_webhook_events', 'payload_hash'),
    ('payment_webhook_events', 'processing_status'),
    ('payment_webhook_events', 'received_at'),
    ('member_social_settings', 'member_id'),
    ('member_social_settings', 'incognito'),
    ('member_social_settings', 'explore_city'),
    ('member_social_settings', 'boost_until'),
    ('member_social_settings', 'boost_last_activated_at'),
    ('member_social_settings', 'created_at'),
    ('member_social_settings', 'updated_at'),
    ('profile_views', 'viewer_id'),
    ('profile_views', 'target_id'),
    ('profile_views', 'viewed_at')
),
column_checks as (
  select
    100 + e.ord as ord,
    'Colonnes ' || e.label as verification,
    case
      when to_regclass('public.' || e.table_name) is null then '❌ MANQUANT'
      when count(*) filter (where a.attname is null) > 0 then '❌ MANQUANT'
      else '✅ OK'
    end as statut,
    case
      when to_regclass('public.' || e.table_name) is null then 'Table absente, colonnes non vérifiables'
      when count(*) filter (where a.attname is null) > 0 then
        'Manquantes : ' || string_agg(ec.column_name, ', ' order by ec.column_name)
          filter (where a.attname is null)
      else count(*)::text || ' colonnes clés présentes'
    end as detail
  from expected_tables e
  join expected_columns ec on ec.table_name = e.table_name
  left join pg_catalog.pg_attribute a
    on a.attrelid = to_regclass('public.' || e.table_name)
   and a.attname = ec.column_name
   and a.attnum > 0
   and not a.attisdropped
  group by e.ord, e.label, e.table_name
),
default_checks as (
  select
    190 as ord,
    'Valeurs par défaut sensibles' as verification,
    case when count(*) filter (where not ok) = 0 then '✅ OK' else '⚠️ À VÉRIFIER' end as statut,
    case when count(*) filter (where not ok) = 0
      then 'Profil en attente/membre, privé, incognito, distance exacte et paiements CCBill/Verotel désactivés, Premium 1499, recherche 18-99 et rayon 50'
      else 'À revoir : ' || string_agg(label, ', ' order by label) filter (where not ok)
    end as detail
  from (
    select 'statut profil' as label,
      coalesce((select pg_get_expr(d.adbin, d.adrelid) from pg_catalog.pg_attrdef d
        where d.adrelid = to_regclass('public.member_profiles')
          and d.adnum = (select attnum from pg_catalog.pg_attribute
            where attrelid = to_regclass('public.member_profiles') and attname = 'status')), '')
        like '%pending%' as ok
    union all select 'rôle profil',
      coalesce((select pg_get_expr(d.adbin, d.adrelid) from pg_catalog.pg_attrdef d
        where d.adrelid = to_regclass('public.member_profiles')
          and d.adnum = (select attnum from pg_catalog.pg_attribute
            where attrelid = to_regclass('public.member_profiles') and attname = 'role')), '')
        like '%member%'
    union all select 'privé après match désactivé',
      coalesce((select pg_get_expr(d.adbin, d.adrelid) from pg_catalog.pg_attrdef d
        where d.adrelid = to_regclass('public.member_profiles')
          and d.adnum = (select attnum from pg_catalog.pg_attribute
            where attrelid = to_regclass('public.member_profiles') and attname = 'private_unlock_on_match')), '')
        like '%false%'
    union all select 'demandes privées désactivées',
      coalesce((select pg_get_expr(d.adbin, d.adrelid) from pg_catalog.pg_attrdef d
        where d.adrelid = to_regclass('public.member_profiles')
          and d.adnum = (select attnum from pg_catalog.pg_attribute
            where attrelid = to_regclass('public.member_profiles') and attname = 'private_requests_enabled')), '')
        like '%false%'
    union all select 'prix Premium',
      coalesce((select pg_get_expr(d.adbin, d.adrelid) from pg_catalog.pg_attrdef d
        where d.adrelid = to_regclass('public.member_subscriptions')
          and d.adnum = (select attnum from pg_catalog.pg_attribute
            where attrelid = to_regclass('public.member_subscriptions') and attname = 'price_cents')), '')
        like '%1499%'
    union all select 'âge recherché minimum',
      coalesce((select pg_get_expr(d.adbin, d.adrelid) from pg_catalog.pg_attrdef d
        where d.adrelid = to_regclass('public.member_search_profiles')
          and d.adnum = (select attnum from pg_catalog.pg_attribute
            where attrelid = to_regclass('public.member_search_profiles') and attname = 'sought_age_min')), '')
        like '%18%'
    union all select 'âge recherché maximum',
      coalesce((select pg_get_expr(d.adbin, d.adrelid) from pg_catalog.pg_attrdef d
        where d.adrelid = to_regclass('public.member_search_profiles')
          and d.adnum = (select attnum from pg_catalog.pg_attribute
            where attrelid = to_regclass('public.member_search_profiles') and attname = 'sought_age_max')), '')
        like '%99%'
    union all select 'distance exacte désactivée par défaut',
      coalesce((select pg_get_expr(d.adbin, d.adrelid) from pg_catalog.pg_attrdef d
        where d.adrelid = to_regclass('public.member_precise_locations')
          and d.adnum = (select attnum from pg_catalog.pg_attribute
            where attrelid = to_regclass('public.member_precise_locations') and attname = 'enabled')), '')
        like '%false%'
    union all select 'Paiements désactivés par défaut',
      coalesce((select pg_get_expr(d.adbin, d.adrelid) from pg_catalog.pg_attrdef d
        where d.adrelid = to_regclass('public.payment_provider_config')
          and d.adnum = (select attnum from pg_catalog.pg_attribute
            where attrelid = to_regclass('public.payment_provider_config') and attname = 'enabled')), '')
        like '%false%'
    union all select 'prix paiement préparé',
      coalesce((select pg_get_expr(d.adbin, d.adrelid) from pg_catalog.pg_attrdef d
        where d.adrelid = to_regclass('public.payment_provider_config')
          and d.adnum = (select attnum from pg_catalog.pg_attribute
            where attrelid = to_regclass('public.payment_provider_config') and attname = 'price_cents')), '')
        like '%1499%'
    union all select 'incognito désactivé par défaut',
      coalesce((select pg_get_expr(d.adbin, d.adrelid) from pg_catalog.pg_attrdef d
        where d.adrelid = to_regclass('public.member_social_settings')
          and d.adnum = (select attnum from pg_catalog.pg_attribute
            where attrelid = to_regclass('public.member_social_settings') and attname = 'incognito')), '')
        like '%false%'
    union all select 'boost absent par défaut',
      coalesce((select pg_get_expr(d.adbin, d.adrelid) from pg_catalog.pg_attrdef d
        where d.adrelid = to_regclass('public.member_social_settings')
          and d.adnum = (select attnum from pg_catalog.pg_attribute
            where attrelid = to_regclass('public.member_social_settings') and attname = 'boost_until')), 'null')
        ilike '%null%'
    union all select 'rayon par défaut',
      coalesce((select pg_get_expr(d.adbin, d.adrelid) from pg_catalog.pg_attrdef d
        where d.adrelid = to_regclass('public.member_search_profiles')
          and d.adnum = (select attnum from pg_catalog.pg_attribute
            where attrelid = to_regclass('public.member_search_profiles') and attname = 'travel_radius_km')), '')
        like '%50%'
  ) d
),
expected_functions(category, signature, security_definer_expected) as (
  values
    ('RPC membres', 'public.phase2_ready()', true),
    ('RPC membres', 'public.discovery_profiles(boolean,integer,text,text,text[],integer,integer,integer,text[],text[],text[],text)', true),
    ('RPC membres', 'public.swipe_profile(uuid,text)', true),
    ('RPC membres', 'public.list_matches()', true),
    ('RPC membres', 'public.block_profile(uuid)', true),
    ('RPC membres', 'public.request_private_access(uuid)', true),
    ('RPC membres', 'public.list_private_access_requests()', true),
    ('RPC membres', 'public.respond_private_access(uuid,text)', true),
    ('RPC membres', 'public.list_private_albums()', true),
    ('RPC membres', 'public.can_view_member_media(text)', true),
    ('RPC membres', 'public.can_upload_member_media(text)', true),
    ('RPC membres', 'public.phase3_ready()', true),
    ('RPC membres', 'public.report_member(uuid,text,text)', true),
    ('RPC membres', 'public.phase4_ready()', true),
    ('RPC membres', 'public.unread_messages_count()', true),
    ('RPC membres', 'public.list_conversations()', true),
    ('RPC membres', 'public.list_messages(uuid,integer)', true),
    ('RPC membres', 'public.send_message(uuid,text)', true),
    ('RPC membres', 'public.mark_conversation_read(uuid)', true),
    ('RPC membres', 'public.unmatch_profile(uuid)', true),
    ('RPC membres', 'public.phase5_ready()', true),
    ('RPC membres', 'public.my_subscription()', true),
    ('RPC membres', 'public.who_liked_me()', true),
    ('RPC membres', 'public.phase6_ready()', true),
    ('RPC membres', 'public.precise_distance_ready()', true),
    ('RPC membres', 'public.my_precise_distance_status()', true),
    ('RPC membres', 'public.set_precise_distance_consent(boolean)', true),
    ('RPC membres', 'public.share_precise_position(numeric,numeric,numeric)', true),
    ('RPC membres', 'public.clear_precise_position()', true),
    ('RPC Admin', 'public.admin_dashboard()', true),
    ('RPC Admin', 'public.admin_list_profiles(text,text,integer)', true),
    ('RPC Admin', 'public.admin_list_pending_media(integer)', true),
    ('RPC Admin', 'public.admin_list_reports(text,integer)', true),
    ('RPC Admin', 'public.admin_list_moderation_log(integer)', true),
    ('RPC Admin', 'public.admin_set_profile_status(uuid,text,text)', true),
    ('RPC Admin', 'public.admin_set_member_role(uuid,text)', true),
    ('RPC Admin', 'public.admin_review_media(uuid,text,text)', true),
    ('RPC Admin', 'public.admin_review_report(uuid,text,text)', true),
    ('RPC Admin', 'public.admin_set_premium(uuid,integer,text)', true),
    ('RPC Admin', 'public.admin_list_premium(integer)', true),
    ('Fonctions internes', 'public.current_team_role()', true),
    ('Fonctions internes', 'public.require_team_role()', true),
    ('Fonctions internes', 'public.require_admin_role()', true),
    ('Fonctions internes', 'public.write_moderation_log(text,text,text,uuid,text,text)', true),
    ('Fonctions internes', 'public.chat_can_access(uuid,uuid)', true),
    ('Fonctions internes', 'public.is_premium_member(uuid)', true),
    ('Fonctions internes', 'public.protect_member_profile()', true),
    ('Fonctions internes', 'public.protect_member_media()', true),
    ('Fonctions internes', 'public.normalize_member_search_profile()', true),
    ('Fonctions internes', 'public.normalize_location_text(text)', false),
    ('Fonctions internes', 'public.city_approx_point(text)', false),
    ('Fonctions internes', 'public.postal_approx_point(text)', false),
    ('Fonctions internes', 'public.profile_search_point(uuid)', true),
    ('Fonctions internes', 'public.approx_distance_km(numeric,numeric,numeric,numeric)', false),
    ('Fonctions internes', 'public.normalize_member_precise_location()', true),
    ('Fonctions internes', 'public.clear_precise_position_on_profile_change()', true),
    ('Fonctions internes', 'public.cleanup_expired_precise_positions()', true),
    ('Fonctions internes', 'public.exact_distance_m_between(uuid,uuid)', true),
    ('Fonction de rôle des policies', 'public.current_member_role()', true),
    ('RPC membres', 'public.phase7_ready()', true),
    ('RPC membres', 'public.my_map_visibility()', true),
    ('RPC membres', 'public.set_map_visibility(boolean)', true),
    ('RPC membres', 'public.nearby_members(integer,integer,integer,text[])', true),
    ('RPC membres', 'public.phase8_ready()', true),
    ('RPC membres', 'public.create_social_post(text,text,uuid)', true),
    ('RPC membres', 'public.list_social_feed(text,integer)', true),
    ('RPC membres', 'public.my_social_posts()', true),
    ('RPC membres', 'public.delete_my_social_post(uuid)', true),
    ('RPC membres', 'public.toggle_social_like(uuid)', true),
    ('RPC membres', 'public.create_social_comment(uuid,text)', true),
    ('RPC membres', 'public.list_social_comments(uuid)', true),
    ('RPC membres', 'public.report_social_content(uuid,uuid,text,text)', true),
    ('RPC Admin', 'public.admin_list_pending_social(integer)', true),
    ('RPC Admin', 'public.admin_review_social(uuid,text,text,text)', true),
    ('RPC Admin', 'public.admin_list_social_reports(integer)', true),
    ('RPC Admin', 'public.admin_review_social_report(uuid,text,text)', true),
    ('RPC membres', 'public.phase9_ready()', true),
    ('RPC membres', 'public.list_groups()', true),
    ('RPC membres', 'public.propose_group(text,text,text)', true),
    ('RPC membres', 'public.join_group(uuid)', true),
    ('RPC membres', 'public.leave_group(uuid)', true),
    ('RPC membres', 'public.list_group_messages(uuid,integer)', true),
    ('RPC membres', 'public.send_group_message(uuid,text)', true),
    ('RPC membres', 'public.review_group_message(uuid,text,text)', true),
    ('RPC membres', 'public.set_group_member_role(uuid,uuid,text)', true),
    ('RPC membres', 'public.report_group_content(uuid,uuid,text,text)', true),
    ('RPC Admin', 'public.admin_list_pending_groups(integer)', true),
    ('RPC Admin', 'public.admin_review_group(uuid,text,text)', true),
    ('RPC Admin', 'public.admin_list_group_reports(integer)', true),
    ('RPC Admin', 'public.admin_review_group_report(uuid,text,text)', true),
    ('RPC membres', 'public.phase10_ready()', true),
    ('RPC membres', 'public.start_video_call(uuid)', true),
    ('RPC membres', 'public.respond_video_call(uuid,boolean)', true),
    ('RPC membres', 'public.end_video_call(uuid)', true),
    ('RPC membres', 'public.poll_video_calls()', true),
    ('RPC membres', 'public.send_call_signal(uuid,text,jsonb)', true),
    ('RPC membres', 'public.poll_call_signals(uuid,bigint)', true),
    ('RPC membres', 'public.phase11_ready()', true),
    ('RPC membres', 'public.my_preferences()', true),
    ('RPC membres', 'public.set_my_preferences(text,text,text,text,boolean,text)', true),
    ('RPC membres', 'public.pride_badges(uuid[])', true),
    ('RPC membres', 'public.position_profile_ready()', true),
    ('RPC membres', 'public.my_position_preferences()', true),
    ('RPC membres', 'public.set_my_position_preferences(text,boolean,text[],text,boolean,text[],text,boolean,text[])', true),
    ('Fonctions internes', 'public.require_approved_member()', true),
    ('Fonctions internes', 'public.approx_sector(numeric,numeric,numeric,numeric)', false),
    ('Fonctions internes', 'public.can_video_call(uuid,uuid)', true),
    ('Fonctions internes', 'public.cleanup_video_calls()', true),
    ('RPC membres', 'public.phase12_ready()', true),
    ('RPC membres', 'public.my_domvibe_event_eligibility()', true),
    ('RPC membres', 'public.list_domvibe_compatibility(integer)', true),
    ('RPC membres', 'public.my_safety_card()', true),
    ('RPC membres', 'public.set_my_safety_card(text,text,text,text,text,boolean)', true),
    ('RPC membres', 'public.list_match_safety_cards()', true),
    ('RPC membres', 'public.set_safety_acknowledgement(uuid,boolean,boolean,boolean)', true),
    ('RPC membres', 'public.create_safety_checkin(text,text,timestamptz,timestamptz,uuid,boolean,text)', true),
    ('RPC membres', 'public.list_safety_checkins()', true),
    ('RPC membres', 'public.update_safety_checkin_status(uuid,text)', true),
    ('RPC membres', 'public.list_domvibe_events(integer)', true),
    ('RPC membres', 'public.propose_domvibe_event(text,text,text,text,text,text,text,timestamptz,timestamptz,integer,text)', true),
    ('RPC membres', 'public.set_domvibe_event_rsvp(uuid,boolean)', true),
    ('RPC membres', 'public.list_my_event_registrations(uuid)', true),
    ('RPC membres', 'public.review_domvibe_event_registration(uuid,uuid,text)', true),
    ('RPC membres', 'public.cancel_my_domvibe_event(uuid)', true),
    ('RPC membres', 'public.report_domvibe_event(uuid,text,text)', true),
    ('RPC membres', 'public.refresh_my_domvibe_badges()', true),
    ('RPC membres', 'public.set_my_badge_visibility(boolean)', true),
    ('RPC membres', 'public.domvibe_badges_for_members(uuid[])', true),
    ('RPC Admin', 'public.admin_list_pending_domvibe_events(integer)', true),
    ('RPC Admin', 'public.admin_review_domvibe_event(uuid,text,text)', true),
    ('RPC Admin', 'public.admin_list_domvibe_event_reports(integer)', true),
    ('RPC Admin', 'public.admin_review_domvibe_event_report(uuid,text,text)', true),
    ('Fonctions internes', 'public.domvibe_is_match(uuid,uuid)', true),
    ('Fonctions internes', 'public.domvibe_blocked_between(uuid,uuid)', true),
    ('Fonctions internes', 'public.domvibe_has_approved_public_photo(uuid)', true),
    ('Fonctions internes', 'public.domvibe_challenge_done(uuid,text)', true),
    ('Fonctions internes', 'public.grant_domvibe_challenge_reward(uuid)', true),
    ('RPC membres', 'public.phase13_ready()', true),
    ('RPC membres', 'public.my_social_settings()', true),
    ('RPC membres', 'public.set_my_social_settings(boolean,text,boolean)', true),
    ('RPC membres', 'public.activate_my_boost()', true),
    ('RPC membres', 'public.record_profile_view(uuid)', true),
    ('RPC membres', 'public.my_profile_visitors()', true),
    ('RPC membres', 'public.undo_last_pass()', true),
    ('Fonctions internes', 'public.domvibe_photo_verified(uuid)', true),
    ('RPC membres', 'public.ccbill_payment_status()', true),
    ('RPC membres', 'public.verotel_payment_status()', true),
    ('RPC membres', 'public.payment_provider_status(text)', true),
    ('RPC Admin', 'public.admin_list_ccbill_payments(integer)', true),
    ('RPC Admin', 'public.admin_list_verotel_payments(integer)', true),
    ('RPC Admin', 'public.admin_list_payment_payments(text,integer)', true),
    ('Fonctions internes', 'public.create_ccbill_checkout_session(uuid)', true),
    ('Fonctions internes', 'public.create_verotel_checkout_session(uuid)', true),
    ('Fonctions internes', 'public.create_payment_checkout_session(text,uuid)', true),
    ('Fonctions internes', 'public.apply_ccbill_webhook_event(text,text,text,timestamptz,uuid,text,text,integer,text,timestamptz,timestamptz)', true),
    ('Fonctions internes', 'public.apply_verotel_postback_event(text,text,text,timestamptz,uuid,text,text,integer,text,timestamptz,timestamptz,text)', true),
    ('Fonctions internes', 'public.apply_payment_provider_event(text,text,text,text,timestamptz,uuid,text,text,integer,text,timestamptz,timestamptz,text)', true)
),
function_rows as (
  select
    e.category,
    e.signature,
    e.security_definer_expected,
    to_regprocedure(e.signature) as oid,
    p.prosecdef,
    p.proconfig,
    case when to_regprocedure(e.signature) is null then null
      else has_function_privilege('anon', to_regprocedure(e.signature), 'execute') end as anon_execute,
    case when to_regprocedure(e.signature) is null then null
      else has_function_privilege('authenticated', to_regprocedure(e.signature), 'execute') end as authenticated_execute
  from expected_functions e
  left join pg_catalog.pg_proc p on p.oid = to_regprocedure(e.signature)
),
function_problems as (
  select
    category,
    signature,
    case
      when oid is null then 'fonction absente'
      when security_definer_expected and not prosecdef then 'pas en security definer'
      when not exists (
        select 1 from unnest(coalesce(proconfig, array[]::text[])) cfg
        where cfg like 'search_path=%'
      ) then 'search_path non fixé'
      when category in ('RPC membres', 'RPC Admin')
       and (anon_execute or not authenticated_execute)
        then 'droits anon/authenticated incorrects'
      when category = 'Fonctions internes'
       and (anon_execute or authenticated_execute)
        then 'fonction interne exécutable par le navigateur'
      when category = 'Fonction de rôle des policies'
       and (anon_execute or not authenticated_execute)
        then 'droits anon/authenticated incorrects'
      else null
    end as problem
  from function_rows
),
function_checks as (
  select
    200 + row_number() over (order by category) as ord,
    category || ' : signatures, sécurité et droits' as verification,
    case
      when count(*) filter (where problem = 'fonction absente') > 0 then '❌ MANQUANT'
      when count(*) filter (where problem is not null) > 0 then '⚠️ À VÉRIFIER'
      else '✅ OK'
    end as statut,
    case
      when count(*) filter (where problem is not null) = 0 then
        count(*)::text || ' fonctions exactes, sécurité attendue, search_path fixé et droits attendus'
      else string_agg(signature || ' (' || problem || ')', '; ' order by signature)
        filter (where problem is not null)
    end as detail
  from function_problems
  group by category
),
email_check as (
  select
    220 as ord,
    'Aucun courriel retourné par les RPC' as verification,
    case
      when count(*) filter (where oid is null) > 0 then '⚠️ À VÉRIFIER'
      when count(*) filter (where suspicious) > 0 then '⚠️ À VÉRIFIER'
      else '✅ OK'
    end as statut,
    case
      when count(*) filter (where oid is null) > 0 then
        'Certaines RPC sont absentes; contrôle courriel incomplet'
      when count(*) filter (where suspicious) > 0 then
        'Référence possible à un courriel dans : ' ||
        string_agg(signature, ', ' order by signature) filter (where suspicious)
      else 'Aucun champ courriel dans les résultats et aucune lecture .email détectée'
    end as detail
  from (
    select
      e.signature,
      to_regprocedure(e.signature) as oid,
      case when to_regprocedure(e.signature) is null then false
        else pg_get_function_result(to_regprocedure(e.signature)) ~* '\memail\M'
          or pg_get_functiondef(to_regprocedure(e.signature)) ~* '\.email\M'
      end as suspicious
    from expected_functions e
    where e.category in ('RPC membres', 'RPC Admin')
  ) x
),
expected_policies(schema_name, table_name, policy_name, cmd) as (
  values
    ('public', 'member_profiles', 'Je vois mon profil', 'SELECT'),
    ('public', 'member_profiles', 'Equipe voit les profils', 'SELECT'),
    ('public', 'member_profiles', 'Je cree mon profil en attente', 'INSERT'),
    ('public', 'member_profiles', 'Je modifie mon profil', 'UPDATE'),
    ('public', 'member_profiles', 'Equipe modere les profils', 'UPDATE'),
    ('public', 'member_media', 'Medias visibles selon les regles', 'SELECT'),
    ('public', 'member_media', 'Je cree mes medias en attente', 'INSERT'),
    ('public', 'member_media', 'Je supprime mes medias', 'DELETE'),
    ('public', 'member_media', 'Equipe modere les medias', 'UPDATE'),
    ('storage', 'objects', 'Envies secretes medias lecture', 'SELECT'),
    ('storage', 'objects', 'Envies secretes medias envoi', 'INSERT'),
    ('storage', 'objects', 'Envies secretes medias suppression', 'DELETE'),
    ('public', 'member_search_profiles', 'Je vois mes preferences de recherche', 'SELECT'),
    ('public', 'member_search_profiles', 'Je cree mes preferences de recherche', 'INSERT'),
    ('public', 'member_search_profiles', 'Je modifie mes preferences de recherche', 'UPDATE'),
    ('public', 'member_search_profiles', 'Je supprime mes preferences de recherche', 'DELETE'),
    ('public', 'member_position_preferences', 'Je vois mes preferences DomVibe', 'SELECT'),
    ('public', 'member_position_preferences', 'Je cree mes preferences DomVibe', 'INSERT'),
    ('public', 'member_position_preferences', 'Je modifie mes preferences DomVibe', 'UPDATE'),
    ('public', 'member_position_preferences', 'Je supprime mes preferences DomVibe', 'DELETE')
),
policy_checks as (
  select
    300 as ord,
    'Policies profils, médias, Storage et recherche' as verification,
    case when count(*) filter (where p.policyname is null) = 0 then '✅ OK' else '❌ MANQUANT' end as statut,
    case when count(*) filter (where p.policyname is null) = 0
      then count(*)::text || ' policies attendues présentes pour authenticated'
      else 'Manquantes : ' || string_agg(
        e.schema_name || '.' || e.table_name || ' / ' || e.policy_name || ' / ' || e.cmd,
        '; ' order by e.schema_name, e.table_name, e.policy_name)
        filter (where p.policyname is null)
    end as detail
  from expected_policies e
  left join pg_catalog.pg_policies p
    on p.schemaname = e.schema_name
   and p.tablename = e.table_name
   and p.policyname = e.policy_name
   and p.cmd = e.cmd
   and 'authenticated' = any(p.roles)
),
expected_triggers(table_name, trigger_name, function_name) as (
  values
    ('member_profiles', 'protect_member_profile_trigger', 'protect_member_profile'),
    ('member_media', 'protect_member_media_trigger', 'protect_member_media'),
    ('member_search_profiles', 'normalize_member_search_profile_trigger', 'normalize_member_search_profile'),
    ('member_position_preferences', 'normalize_member_position_preferences_trigger', 'normalize_member_position_preferences'),
    ('member_precise_locations', 'normalize_member_precise_location_trigger', 'normalize_member_precise_location'),
    ('member_profiles', 'clear_precise_position_on_profile_change_trigger', 'clear_precise_position_on_profile_change')
),
trigger_checks as (
  select
    310 as ord,
    'Triggers de protection' as verification,
    case when count(*) filter (where t.oid is null) = 0 then '✅ OK' else '❌ MANQUANT' end as statut,
    case when count(*) filter (where t.oid is null) = 0
      then 'Profil, média, recherche, préférences DomVibe et distance exacte protégés par leurs triggers'
      else 'Manquants : ' || string_agg(e.trigger_name, ', ' order by e.trigger_name)
        filter (where t.oid is null)
    end as detail
  from expected_triggers e
  left join pg_catalog.pg_trigger t
    on t.tgrelid = to_regclass('public.' || e.table_name)
   and t.tgname = e.trigger_name
   and not t.tgisinternal
   and t.tgfoid = to_regprocedure('public.' || e.function_name || '()')
),
bucket_check as (
  select
    320 as ord,
    'Bucket Storage member-media' as verification,
    case
      when b.id is null then '❌ MANQUANT'
      when b.public or b.file_size_limit is distinct from 26214400
        or not (b.allowed_mime_types @> array['image/jpeg','video/mp4','video/webm','video/quicktime']::text[])
        or cardinality(b.allowed_mime_types) <> 4
      then '⚠️ À VÉRIFIER'
      else '✅ OK'
    end as statut,
    case
      when b.id is null then 'Bucket member-media introuvable'
      when b.public then 'Le bucket est public, il doit être privé'
      when b.file_size_limit is distinct from 26214400 then 'Limite de taille différente de 25 Mo'
      when not (b.allowed_mime_types @> array['image/jpeg','video/mp4','video/webm','video/quicktime']::text[])
        or cardinality(b.allowed_mime_types) <> 4
      then 'Types de fichiers autorisés différents de JPEG, MP4, WebM et MOV'
      else 'Bucket privé, 25 Mo maximum, JPEG/MP4/WebM/MOV seulement'
    end as detail
  from (select 1 as one) seed
  left join storage.buckets b on b.id = 'member-media'
),
swipe_check as (
  select
    330 as ord,
    'J’aime / Super J’aime / Passer sans ambiguïté target_id' as verification,
    case
      when to_regprocedure('public.swipe_profile(uuid,text)') is null then '❌ MANQUANT'
      when pg_get_functiondef(to_regprocedure('public.swipe_profile(uuid,text)'))
        ~* 'on\s+conflict\s*\(\s*swiper_id\s*,\s*target_id\s*\)'
        then '❌ MANQUANT'
      else '✅ OK'
    end as statut,
    case
      when to_regprocedure('public.swipe_profile(uuid,text)') is null
        then 'swipe_profile introuvable'
      when pg_get_functiondef(to_regprocedure('public.swipe_profile(uuid,text)'))
        ~* 'on\s+conflict\s*\(\s*swiper_id\s*,\s*target_id\s*\)'
        then 'Ancien ON CONFLICT ambigu présent; exécuter correction-jaime.sql'
      else 'Aucun ON CONFLICT ambigu avec la colonne de sortie target_id'
    end as detail
),
expected_constraints(label, table_name, pattern1, pattern2) as (
  values
    ('Âge du profil 18 à 99', 'member_profiles', '(age\s*>=\s*\(?18\)?\s+and\s+\(?age\s*<=\s*\(?99\)?|age\s+between\s+18\s+and\s+99)', ''),
    ('Statuts du profil', 'member_profiles', 'pending.*approved.*rejected.*suspended', ''),
    ('Rôles du profil', 'member_profiles', 'member.*moderator.*admin', ''),
    ('Actions J’aime / Super J’aime / Passer', 'member_swipes', 'pass.*like.*superlike', ''),
    ('Statuts des demandes privées', 'private_access_requests', 'pending.*approved.*declined.*revoked', ''),
    ('Types et visibilités des médias', 'member_media', 'photo.*video', 'public.*private'),
    ('Statuts des médias', 'member_media', 'pending.*approved.*rejected', ''),
    ('Vidéo toujours privée', 'member_media', 'media_type = ''video''.*visibility = ''private''', ''),
    ('Durée vidéo 1 à 60 secondes', 'member_media', '(duration_seconds\s*>=\s*\(?1\)?\s+and\s+\(?duration_seconds\s*<=\s*\(?60\)?|duration_seconds\s+between\s+1\s+and\s+60)', ''),
    ('Raisons de signalement avec escorte', 'member_reports', 'prostitution-escorte', 'faux-profil'),
    ('Statuts des signalements', 'member_reports', 'open.*resolved.*dismissed', ''),
    ('Acteur système du journal', 'moderation_log', 'admin.*moderator.*system', ''),
    ('Raison de sourdine automatique', 'member_auto_mutes', 'prostitution-escorte', ''),
    ('Longueur des messages', 'member_messages', '((char_length|length)\(\s*(trim\(\s*(both\s+from\s+)?body|btrim\(\s*body)\M[^)]*\)\s*(::text)?\s*\)\s*>=\s*\(?\s*1\M|(char_length|length)\(\s*(trim\(\s*(both\s+from\s+)?body|btrim\(\s*body)\M[^)]*\)\s*(::text)?\s*\)\s+between\s+\(?\s*1\M\s+and\s+\(?\s*1000\M)', '((char_length|length)\(\s*(trim\(\s*(both\s+from\s+)?body|btrim\(\s*body)\M[^)]*\)\s*(::text)?\s*\)\s*<=\s*\(?\s*1000\M|(char_length|length)\(\s*(trim\(\s*(both\s+from\s+)?body|btrim\(\s*body)\M[^)]*\)\s*(::text)?\s*\)\s+between\s+\(?\s*1\M\s+and\s+\(?\s*1000\M)'),
    ('Expéditeur membre de la paire', 'member_messages', 'sender_id = user_low_id', 'sender_id = user_high_id'),
    ('Statuts Premium', 'member_subscriptions', 'free.*active.*cancelled.*expired.*past_due', ''),
    ('Prix Premium non négatif', 'member_subscriptions', 'price_cents\s*>=\s*\(?0\)?', ''),
    ('Orientation / identité permises phase 13', 'member_search_profiles', 'gay.*bi.*trans.*queer.*hetero.*homme.*femme-trans.*non-binaire', ''),
    ('Ville à explorer bornée', 'member_social_settings', 'explore_city', 'char_length.*explore_city.*2.*60'),
    ('Visite jamais sur soi-même', 'profile_views', 'viewer_id <> target_id', ''),
    ('Âge recherché minimum 18 à 99 et ordre', 'member_search_profiles', '(sought_age_min\s*>=\s*\(?18\)?\s+and\s+\(?sought_age_min\s*<=\s*\(?99\)?|sought_age_min\s+between\s+18\s+and\s+99)', 'sought_age_min\s*<=\s*sought_age_max'),
    ('Âge recherché maximum 18 à 99', 'member_search_profiles', '(sought_age_max\s*>=\s*\(?18\)?\s+and\s+\(?sought_age_max\s*<=\s*\(?99\)?|sought_age_max\s+between\s+18\s+and\s+99)', ''),
    ('Rayon de déplacement 5 à 500 km', 'member_search_profiles', '(travel_radius_km\s*>=\s*\(?5\)?\s+and\s+\(?travel_radius_km\s*<=\s*\(?500\)?|travel_radius_km\s+between\s+5\s+and\s+500)', ''),
    ('Préfixe postal de 3 caractères', 'member_search_profiles', '\[A-Z\]\[0-9\]\[A-Z\]', ''),
    ('Latitude approximative bornée', 'member_search_profiles', '(approx_lat\s*>=\s*\(?''?41(\.0+)?''?\)?(::numeric)?\)?\s+and\s+\(?approx_lat\s*<=\s*\(?''?84(\.0+)?''?\)?(::numeric)?|approx_lat\s+between\s+\(?''?41(\.0+)?''?\)?(::numeric)?\)?\s+and\s+\(?''?84(\.0+)?''?\)?(::numeric)?\)?)', ''),
    ('Longitude approximative bornée', 'member_search_profiles', '(approx_lng\s*>=\s*\(?''?-142(\.0+)?''?\)?(::numeric)?\)?\s+and\s+\(?approx_lng\s*<=\s*\(?''?-52(\.0+)?''?\)?(::numeric)?|approx_lng\s+between\s+\(?''?-142(\.0+)?''?\)?(::numeric)?\)?\s+and\s+\(?''?-52(\.0+)?''?\)?(::numeric)?\)?)', ''),
    ('Coordonnées arrondies à 1 décimale', 'member_search_profiles', 'round\(\s*approx_lat\s*,\s*1\s*\)', 'round\(\s*approx_lng\s*,\s*1\s*\)'),
    ('Position précise seulement avec consentement', 'member_precise_locations', 'enabled', 'precise_lat is not null'),
    ('Expiration position précise 1 heure maximum', 'member_precise_locations', 'expires_at > shared_at', 'expires_at <= \(?shared_at \+ ''01:00:00''::interval\)?'),
    ('Position DomVibe permise', 'member_position_preferences', 'top.*versatile.*bottom', ''),
    ('Rôle DomVibe permis', 'member_position_preferences', 'dom.*soumis.*switch', ''),
    ('Pratique DomVibe permise', 'member_position_preferences', 'safe.*bareback.*both', ''),
    ('Affichage position exige un choix', 'member_position_preferences', 'position_visible.*sexual_position is not null', ''),
    ('Affichage rôle exige un choix', 'member_position_preferences', 'domination_visible.*domination_role is not null', ''),
    ('Affichage pratique exige un choix', 'member_position_preferences', 'practice_visible.*sexual_practice is not null', ''),
    ('Statuts des check-ins', 'safety_checkins', 'planned.*active.*completed.*cancelled', ''),
    ('Check-in partagé exige un match', 'safety_checkins', 'share_with_match', 'match_id is not null'),
    ('Statuts des soirées VIP', 'domvibe_events', 'pending.*approved.*rejected.*hidden.*cancelled', ''),
    ('Statuts des inscriptions aux soirées', 'domvibe_event_rsvps', 'pending.*approved.*rejected.*going.*cancelled', ''),
    ('Raisons de signalement de soirée', 'domvibe_event_reports', 'prostitution-escorte', 'faux-profil'),
    ('Récompense défis unique cycle 1', 'member_challenge_rewards', 'all_challenges_vip_7d', 'cycle\s*=\s*\(?1\)?'),
    ('Récompense défis dates ordonnées', 'member_challenge_rewards', 'premium_ends_at\s*>\s*premium_starts_at', ''),
    ('Source Premium CCBill/Verotel permise', 'member_subscriptions', 'manual.*payment_provider.*ccbill.*verotel', ''),
    ('Fournisseurs config CCBill/Verotel', 'payment_provider_config', 'ccbill.*verotel', ''),
    ('Fournisseurs sessions CCBill/Verotel', 'payment_checkout_sessions', 'ccbill.*verotel', ''),
    ('Fournisseurs abonnements CCBill/Verotel', 'payment_subscriptions', 'ccbill.*verotel', ''),
    ('Fournisseurs transactions CCBill/Verotel', 'payment_transactions', 'ccbill.*verotel', ''),
    ('Fournisseurs webhooks CCBill/Verotel', 'payment_webhook_events', 'ccbill.*verotel', ''),
    ('Paiement prix préparé 1499', 'payment_provider_config', 'price_cents\s*=\s*\(?1499\)?', ''),
    ('Paiement période préparée 30 jours', 'payment_provider_config', 'period_days\s*=\s*\(?30\)?', ''),
    ('Statuts sessions paiement', 'payment_checkout_sessions', 'pending.*completed.*failed.*expired.*cancelled', ''),
    ('Statuts abonnements paiement', 'payment_subscriptions', 'active.*cancelled.*expired.*past_due.*refunded.*chargeback.*voided.*returned', ''),
    ('Types transactions paiement', 'payment_transactions', 'sale.*renewal.*renewal_failure.*refund.*chargeback.*void.*return', ''),
    ('Empreinte webhook/postback SHA-256', 'payment_webhook_events', 'payload_hash', '0-9a-f')
),
constraint_checks as (
  select
    400 + row_number() over (order by e.label) as ord,
    'Contrainte : ' || e.label as verification,
    case when exists (
      select 1 from pg_catalog.pg_constraint c
      where c.conrelid = to_regclass('public.' || e.table_name)
        and c.contype = 'c'
        and pg_get_constraintdef(c.oid) ~* e.pattern1
    ) and (e.pattern2 = '' or exists (
      select 1 from pg_catalog.pg_constraint c2
      where c2.conrelid = to_regclass('public.' || e.table_name)
        and c2.contype = 'c'
        and pg_get_constraintdef(c2.oid) ~* e.pattern2
    )) then '✅ OK' else '❌ MANQUANT' end as statut,
    case when exists (
      select 1 from pg_catalog.pg_constraint c
      where c.conrelid = to_regclass('public.' || e.table_name)
        and c.contype = 'c'
        and pg_get_constraintdef(c.oid) ~* e.pattern1
    ) and (e.pattern2 = '' or exists (
      select 1 from pg_catalog.pg_constraint c2
      where c2.conrelid = to_regclass('public.' || e.table_name)
        and c2.contype = 'c'
        and pg_get_constraintdef(c2.oid) ~* e.pattern2
    )) then 'Présente sur public.' || e.table_name
    else 'Introuvable ou différente sur public.' || e.table_name end as detail
  from expected_constraints e
),
expected_range_constraints(label, table_name, column_name, constraint_name, low_value, high_value) as (
  values
    ('Latitude précise bornée', 'member_precise_locations', 'precise_lat', 'member_precise_locations_precise_lat_range', '-90', '90'),
    ('Longitude précise bornée', 'member_precise_locations', 'precise_lng', 'member_precise_locations_precise_lng_range', '-180', '180'),
    ('Précision GPS bornée', 'member_precise_locations', 'accuracy_m', 'member_precise_locations_accuracy_m_range', '0', '1000'),
    ('Capacité des soirées bornée', 'domvibe_events', 'capacity', 'domvibe_events_capacity_range', '2', '500')
),
range_constraint_checks as (
  select
    430 + row_number() over (order by e.label) as ord,
    'Contrainte : ' || e.label as verification,
    case when exists (
      select 1
      from pg_catalog.pg_constraint c
      join pg_catalog.pg_attribute a
        on a.attrelid = c.conrelid
       and a.attname = e.column_name
       and a.attnum = any (c.conkey)
      where c.conrelid = to_regclass('public.' || e.table_name)
        and c.contype = 'c'
        and c.convalidated
        and (
          -- Forme canonique attendue après correction/installation neuve.
          c.conname = e.constraint_name
          -- Repli robuste pour une contrainte équivalente sans nom :
          -- pg_get_constraintdef() développe BETWEEN en >= / <= et peut
          -- ajouter parenthèses, apostrophes et casts numeric/integer.
          -- On normalise donc la définition avant de comparer colonne+bornes.
          or regexp_replace(
               regexp_replace(lower(pg_get_constraintdef(c.oid)), '::(numeric|integer|bigint|smallint|double precision|real)(\([0-9, ]+\))?', '', 'g'),
               '[\s()''"]', '', 'g'
             ) ~ (
               '(^|check|or|and|[^a-z0-9_])' || e.column_name ||
               '(>=' || e.low_value || '(\.0+)?and' || e.column_name || '<=' || e.high_value || '(\.0+)?' ||
               '|between' || e.low_value || '(\.0+)?and' || e.high_value || '(\.0+)?)([^0-9.]|$)'
             )
        )
    ) then '✅ OK' else '❌ MANQUANT' end as statut,
    case when exists (
      select 1
      from pg_catalog.pg_constraint c
      join pg_catalog.pg_attribute a
        on a.attrelid = c.conrelid
       and a.attname = e.column_name
       and a.attnum = any (c.conkey)
      where c.conrelid = to_regclass('public.' || e.table_name)
        and c.contype = 'c'
        and c.convalidated
        and (
          c.conname = e.constraint_name
          or regexp_replace(
               regexp_replace(lower(pg_get_constraintdef(c.oid)), '::(numeric|integer|bigint|smallint|double precision|real)(\([0-9, ]+\))?', '', 'g'),
               '[\s()''"]', '', 'g'
             ) ~ (
               '(^|check|or|and|[^a-z0-9_])' || e.column_name ||
               '(>=' || e.low_value || '(\.0+)?and' || e.column_name || '<=' || e.high_value || '(\.0+)?' ||
               '|between' || e.low_value || '(\.0+)?and' || e.high_value || '(\.0+)?)([^0-9.]|$)'
             )
        )
    ) then 'Présente sur public.' || e.table_name || '.' || e.column_name ||
           ' (' || e.low_value || ' à ' || e.high_value || ')'
    else 'Introuvable sur public.' || e.table_name || '.' || e.column_name ||
         '; exécuter correction-contraintes-bornes.sql' end as detail
  from expected_range_constraints e
),
precise_privacy_check as (
  select
    340 as ord,
    'Distance exacte : coordonnées jamais retournées' as verification,
    case
      when to_regclass('public.member_precise_locations') is null then '❌ MANQUANT'
      when has_table_privilege('anon', 'public.member_precise_locations', 'select')
        or has_table_privilege('authenticated', 'public.member_precise_locations', 'select')
        or has_table_privilege('authenticated', 'public.member_precise_locations', 'insert')
        or has_table_privilege('authenticated', 'public.member_precise_locations', 'update')
        or has_table_privilege('authenticated', 'public.member_precise_locations', 'delete')
        or exists (
          select 1 from pg_catalog.pg_policies policy_row
          where policy_row.schemaname = 'public'
            and policy_row.tablename = 'member_precise_locations'
        )
        or exists (
          select 1
          from (values
            ('public.precise_distance_ready()'),
            ('public.my_precise_distance_status()'),
            ('public.set_precise_distance_consent(boolean)'),
            ('public.share_precise_position(numeric,numeric,numeric)'),
            ('public.clear_precise_position()'),
            ('public.discovery_profiles(boolean,integer,text,text,text[],integer,integer,integer,text[],text[],text[],text)'),
            ('public.who_liked_me()'),
            ('public.list_matches()'),
            ('public.list_private_albums()')
          ) as rpc(signature)
          where to_regprocedure(rpc.signature) is null
             or pg_get_function_result(to_regprocedure(rpc.signature))
                  ~* '\mprecise_(lat|lng)\M'
        )
      then '⚠️ À VÉRIFIER'
      else '✅ OK'
    end as statut,
    case
      when to_regclass('public.member_precise_locations') is null
        then 'Table member_precise_locations introuvable; exécuter distance-exacte.sql'
      else 'Aucun accès direct navigateur, aucune policy et aucun champ de coordonnée précise dans les résultats RPC'
    end as detail
),
phase13_checks as (
  select
    350 as ord,
    'Phase 13 social large : incognito, explore, visiteurs, boost, superlike' as verification,
    case
      when to_regclass('public.member_social_settings') is null
        or to_regclass('public.profile_views') is null
        or to_regprocedure('public.discovery_profiles(boolean,integer,text,text,text[],integer,integer,integer,text[],text[],text[],text)') is null
        or to_regprocedure('public.nearby_members(integer,integer,integer,text[])') is null
        or to_regprocedure('public.record_profile_view(uuid)') is null
        or to_regprocedure('public.my_profile_visitors()') is null
        or to_regprocedure('public.swipe_profile(uuid,text)') is null
        or to_regprocedure('public.who_liked_me()') is null
        then '❌ MANQUANT'
      when has_table_privilege('anon', 'public.member_social_settings', 'select')
        or has_table_privilege('authenticated', 'public.member_social_settings', 'select')
        or has_table_privilege('authenticated', 'public.member_social_settings', 'insert')
        or has_table_privilege('authenticated', 'public.member_social_settings', 'update')
        or has_table_privilege('authenticated', 'public.member_social_settings', 'delete')
        or has_table_privilege('anon', 'public.profile_views', 'select')
        or has_table_privilege('authenticated', 'public.profile_views', 'select')
        or has_table_privilege('authenticated', 'public.profile_views', 'insert')
        or has_table_privilege('authenticated', 'public.profile_views', 'update')
        or has_table_privilege('authenticated', 'public.profile_views', 'delete')
        or exists (
          select 1 from pg_catalog.pg_policies policy_row
          where policy_row.schemaname = 'public'
            and policy_row.tablename in ('member_social_settings', 'profile_views')
        )
        or pg_get_function_arguments(to_regprocedure('public.discovery_profiles(boolean,integer,text,text,text[],integer,integer,integer,text[],text[],text[],text)'))
             not ilike '%p_explore_city%'
        or pg_get_function_result(to_regprocedure('public.discovery_profiles(boolean,integer,text,text,text[],integer,integer,integer,text[],text[],text[],text)'))
             not ilike '%photo_verified boolean%'
        or pg_get_function_result(to_regprocedure('public.discovery_profiles(boolean,integer,text,text,text[],integer,integer,integer,text[],text[],text[],text)'))
             not ilike '%is_boosted boolean%'
        or pg_get_function_result(to_regprocedure('public.discovery_profiles(boolean,integer,text,text,text[],integer,integer,integer,text[],text[],text[],text)'))
             not ilike '%identity_display text[]%'
        or pg_get_functiondef(to_regprocedure('public.discovery_profiles(boolean,integer,text,text,text[],integer,integer,integer,text[],text[],text[],text)'))
             not ilike '%incognito%'
        or pg_get_functiondef(to_regprocedure('public.nearby_members(integer,integer,integer,text[])'))
             not ilike '%incognito%'
        or pg_get_functiondef(to_regprocedure('public.record_profile_view(uuid)'))
             not ilike '%incognito%'
        or pg_get_function_result(to_regprocedure('public.my_profile_visitors()'))
             not ilike '%identity_display text[]%'
        or pg_get_function_result(to_regprocedure('public.my_profile_visitors()'))
             not ilike '%photo_verified boolean%'
        or pg_get_functiondef(to_regprocedure('public.swipe_profile(uuid,text)'))
             not ilike '%superlike%'
        or pg_get_function_result(to_regprocedure('public.who_liked_me()'))
             not ilike '%is_superlike boolean%'
        then '⚠️ À VÉRIFIER'
      else '✅ OK'
    end as statut,
    case
      when to_regclass('public.member_social_settings') is null
        or to_regclass('public.profile_views') is null
        then 'Tables phase 13 introuvables; exécuter phase13-social-large.sql'
      else 'Aucun accès direct navigateur aux réglages/visites, Découverte expose explore/photo_verified/is_boosted/identity_display, incognito présent dans Découverte/proches/visites, Super J’aime présent dans swipe et Qui m’a aimé'
    end as detail
),
all_checks as (
  select ord, verification, statut, detail from table_checks
  union all select ord, verification, statut, detail from column_checks
  union all select ord, verification, statut, detail from default_checks
  union all select ord, verification, statut, detail from function_checks
  union all select ord, verification, statut, detail from email_check
  union all select ord, verification, statut, detail from policy_checks
  union all select ord, verification, statut, detail from trigger_checks
  union all select ord, verification, statut, detail from bucket_check
  union all select ord, verification, statut, detail from swipe_check
  union all select ord, verification, statut, detail from precise_privacy_check
  union all select ord, verification, statut, detail from phase13_checks
  union all select ord, verification, statut, detail from constraint_checks
  union all select ord, verification, statut, detail from range_constraint_checks
),
summary as (
  select
    9999 as ord,
    'Envies secretes verification terminee' as verification,
    case
      when count(*) filter (where statut like '❌%') > 0 then '❌ MANQUANT'
      when count(*) filter (where statut like '⚠️%') > 0 then '⚠️ À VÉRIFIER'
      else '✅ OK'
    end as statut,
    count(*) filter (where statut like '✅%')::text || ' OK, ' ||
    count(*) filter (where statut like '⚠️%')::text || ' à vérifier, ' ||
    count(*) filter (where statut like '❌%')::text || ' manquant(s), sur ' ||
    count(*)::text || ' vérifications' as detail
  from all_checks
)
select verification, statut, detail
from (
  select ord, verification, statut, detail from all_checks
  union all select ord, verification, statut, detail from summary
) result
order by ord, verification;
