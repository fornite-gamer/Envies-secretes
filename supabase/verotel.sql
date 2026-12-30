-- DomVibe / Envies secrètes — Préparation Verotel Premium
-- À exécuter une fois dans une NOUVELLE requête du SQL Editor Supabase,
-- après phase5.sql et ccbill.sql. Script idempotent.
--
-- IMPORTANT : ce script prépare seulement le modèle de données.
-- Il n'active aucun paiement, ne contient aucun shopID Verotel,
-- aucune clé de signature FlexPay et aucune clé Supabase secrète.
-- Verotel ET CCBill restent désactivés tant que le compte marchand,
-- FlexPay, les Edge Functions, leurs secrets et les tests ne sont
-- pas terminés et validés.
--
-- Prix préparé : 1499 cents / 30 jours. La devise CAD est une valeur
-- de configuration à confirmer avec Verotel, ainsi que les taxes
-- (incluses ou ajoutées), le descripteur bancaire, les frais Basic,
-- la réserve, les versements et les remboursements.
--
-- Réexécuter ce script remet Verotel à enabled=false (fermeture
-- sécuritaire). Il ne touche pas à l'état enabled de CCBill.
-- Ne pas réexécuter ccbill.sql après ce script sans relancer ensuite
-- verotel.sql, car ccbill.sql remplace my_subscription().

create extension if not exists pgcrypto;

-- Le modèle de paiement partagé vient de ccbill.sql. On le généralise
-- à deux fournisseurs au lieu de dupliquer les tables : mêmes sessions,
-- abonnements, transactions et journal webhook idempotent, distingués
-- par la colonne provider.
do $$
declare
  v_table text;
  v_constraint record;
begin
  foreach v_table in array array[
    'member_subscriptions',
    'payment_provider_config',
    'payment_checkout_sessions',
    'payment_subscriptions',
    'payment_transactions',
    'payment_webhook_events'
  ]
  loop
    if to_regclass('public.' || v_table) is null then
      raise exception '% introuvable : exécuter phase5.sql puis ccbill.sql avant verotel.sql', v_table;
    end if;
  end loop;

  -- Retirer les anciennes contraintes qui ne connaissaient que CCBill.
  for v_constraint in
    select c.conrelid::regclass::text as table_name, c.conname
    from pg_catalog.pg_constraint c
    where c.contype = 'c'
      and (
        (
          c.conrelid = 'public.member_subscriptions'::regclass
          and pg_get_constraintdef(c.oid) ilike '%source%'
          and pg_get_constraintdef(c.oid) ilike '%manual%'
          and pg_get_constraintdef(c.oid) ilike '%payment_provider%'
        )
        or (
          c.conrelid in (
            'public.payment_provider_config'::regclass,
            'public.payment_checkout_sessions'::regclass,
            'public.payment_subscriptions'::regclass,
            'public.payment_transactions'::regclass,
            'public.payment_webhook_events'::regclass
          )
          and pg_get_constraintdef(c.oid) ilike '%provider%'
          and pg_get_constraintdef(c.oid) ilike '%ccbill%'
          and pg_get_constraintdef(c.oid) not ilike '%preserved%'
        )
        or (
          c.conrelid = 'public.payment_subscriptions'::regclass
          and pg_get_constraintdef(c.oid) ilike '%preserved_entitlement_source%'
        )
      )
  loop
    execute format(
      'alter table %s drop constraint if exists %I',
      v_constraint.table_name,
      v_constraint.conname
    );
  end loop;
end;
$$;

alter table public.member_subscriptions
  drop constraint if exists member_subscriptions_source_check;
alter table public.member_subscriptions
  add constraint member_subscriptions_source_check
  check (source in ('manual', 'payment_provider', 'ccbill', 'verotel'));

alter table public.payment_provider_config
  drop constraint if exists payment_provider_config_provider_check;
alter table public.payment_provider_config
  add constraint payment_provider_config_provider_check
  check (provider in ('ccbill', 'verotel'));

alter table public.payment_checkout_sessions
  drop constraint if exists payment_checkout_sessions_provider_check;
alter table public.payment_checkout_sessions
  add constraint payment_checkout_sessions_provider_check
  check (provider in ('ccbill', 'verotel'));

alter table public.payment_subscriptions
  drop constraint if exists payment_subscriptions_provider_check;
alter table public.payment_subscriptions
  add constraint payment_subscriptions_provider_check
  check (provider in ('ccbill', 'verotel'));

alter table public.payment_subscriptions
  drop constraint if exists payment_subscriptions_preserved_source_check;
alter table public.payment_subscriptions
  add constraint payment_subscriptions_preserved_source_check
  check (
    preserved_entitlement_source is null
    or preserved_entitlement_source in (
      'manual', 'payment_provider', 'ccbill', 'verotel'
    )
  );

alter table public.payment_transactions
  drop constraint if exists payment_transactions_provider_check;
alter table public.payment_transactions
  add constraint payment_transactions_provider_check
  check (provider in ('ccbill', 'verotel'));

alter table public.payment_webhook_events
  drop constraint if exists payment_webhook_events_provider_check;
alter table public.payment_webhook_events
  add constraint payment_webhook_events_provider_check
  check (provider in ('ccbill', 'verotel'));

-- Un même numéro d'abonnement peut exister chez CCBill et chez Verotel :
-- l'unicité doit donc inclure la source.
drop index if exists public.member_subscriptions_provider_subscription_idx;
create unique index if not exists member_subscriptions_source_provider_subscription_idx
  on public.member_subscriptions (source, provider_subscription_id)
  where provider_subscription_id is not null;

-- Configuration Verotel désactivée. enabled=false est la protection
-- principale côté base : aucune session ne peut être créée tant que
-- l'activation documentée n'est pas terminée.
insert into public.payment_provider_config (
  provider, enabled, price_cents, currency, period_days,
  checkout_function_name, webhook_function_name
) values (
  'verotel', false, 1499, 'CAD', 30,
  'verotel-checkout', 'verotel-postback'
)
on conflict (provider) do update set
  enabled = false,
  price_cents = excluded.price_cents,
  period_days = excluded.period_days,
  checkout_function_name = excluded.checkout_function_name,
  webhook_function_name = excluded.webhook_function_name,
  updated_at = now();

alter table public.payment_provider_config enable row level security;
alter table public.payment_checkout_sessions enable row level security;
alter table public.payment_subscriptions enable row level security;
alter table public.payment_transactions enable row level security;
alter table public.payment_webhook_events enable row level security;

revoke all on public.payment_provider_config from public, anon, authenticated;
revoke all on public.payment_checkout_sessions from public, anon, authenticated;
revoke all on public.payment_subscriptions from public, anon, authenticated;
revoke all on public.payment_transactions from public, anon, authenticated;
revoke all on public.payment_webhook_events from public, anon, authenticated;

-- État public de préparation d'un fournisseur, sans identifiant
-- marchand ni secret.
create or replace function public.payment_provider_status(
  p_provider text
)
returns table (
  provider text,
  payment_enabled boolean,
  price_cents integer,
  currency text,
  period_days integer,
  checkout_function_name text
)
language sql
stable
security definer
set search_path = ''
as $$
  select
    config.provider,
    config.enabled,
    config.price_cents,
    config.currency,
    config.period_days,
    config.checkout_function_name
  from public.payment_provider_config as config
  where config.provider = p_provider
    and config.provider in ('ccbill', 'verotel')
    and auth.uid() is not null;
$$;

revoke all on function public.payment_provider_status(text)
  from public, anon;
grant execute on function public.payment_provider_status(text)
  to authenticated;

create or replace function public.ccbill_payment_status()
returns table (
  provider text,
  payment_enabled boolean,
  price_cents integer,
  currency text,
  period_days integer,
  checkout_function_name text
)
language sql
stable
security definer
set search_path = ''
as $$
  select * from public.payment_provider_status('ccbill');
$$;

revoke all on function public.ccbill_payment_status()
  from public, anon;
grant execute on function public.ccbill_payment_status()
  to authenticated;

create or replace function public.verotel_payment_status()
returns table (
  provider text,
  payment_enabled boolean,
  price_cents integer,
  currency text,
  period_days integer,
  checkout_function_name text
)
language sql
stable
security definer
set search_path = ''
as $$
  select * from public.payment_provider_status('verotel');
$$;

revoke all on function public.verotel_payment_status()
  from public, anon;
grant execute on function public.verotel_payment_status()
  to authenticated;

-- Création de session appelée seulement par une Edge Function après
-- validation du JWT du membre. Le navigateur ne peut pas l'appeler.
create or replace function public.create_payment_checkout_session(
  p_provider text,
  p_member_id uuid
)
returns table (
  checkout_session_id uuid,
  price_cents integer,
  currency text,
  period_days integer,
  expires_at timestamptz
)
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_config public.payment_provider_config%rowtype;
  v_session public.payment_checkout_sessions%rowtype;
  v_label text := case p_provider
    when 'verotel' then 'Verotel'
    when 'ccbill' then 'CCBill'
    else null
  end;
begin
  if v_label is null then
    raise exception 'Fournisseur de paiement non pris en charge'
      using errcode = '22023';
  end if;

  select * into v_config
  from public.payment_provider_config
  where provider = p_provider
  for share;

  if not found or not v_config.enabled then
    raise exception 'Paiement % pas encore activé', v_label
      using errcode = '55000';
  end if;

  if not exists (
    select 1
    from public.member_profiles as profile
    where profile.id = p_member_id
      and profile.status = 'approved'
  ) then
    raise exception 'Profil approuvé requis pour Premium'
      using errcode = '42501';
  end if;

  update public.payment_checkout_sessions
  set status = 'expired', updated_at = now()
  where member_id = p_member_id
    and provider = p_provider
    and status = 'pending'
    and expires_at <= now();

  select * into v_session
  from public.payment_checkout_sessions
  where member_id = p_member_id
    and provider = p_provider
    and status = 'pending'
    and expires_at > now()
  order by created_at desc
  limit 1
  for update;

  if found then
    return query select
      v_session.id, v_session.price_cents, v_session.currency,
      v_session.period_days, v_session.expires_at;
    return;
  end if;

  insert into public.payment_checkout_sessions (
    member_id, provider, price_cents, currency, period_days
  ) values (
    p_member_id, p_provider, v_config.price_cents,
    v_config.currency, v_config.period_days
  )
  returning * into v_session;

  return query select
    v_session.id, v_session.price_cents, v_session.currency,
    v_session.period_days, v_session.expires_at;
end;
$$;

revoke all on function public.create_payment_checkout_session(text, uuid)
  from public, anon, authenticated;
grant execute on function public.create_payment_checkout_session(text, uuid)
  to service_role;

create or replace function public.create_ccbill_checkout_session(
  p_member_id uuid
)
returns table (
  checkout_session_id uuid,
  price_cents integer,
  currency text,
  period_days integer,
  expires_at timestamptz
)
language sql
security definer
set search_path = ''
as $$
  select * from public.create_payment_checkout_session('ccbill', p_member_id);
$$;

revoke all on function public.create_ccbill_checkout_session(uuid)
  from public, anon, authenticated;
grant execute on function public.create_ccbill_checkout_session(uuid)
  to service_role;

create or replace function public.create_verotel_checkout_session(
  p_member_id uuid
)
returns table (
  checkout_session_id uuid,
  price_cents integer,
  currency text,
  period_days integer,
  expires_at timestamptz
)
language sql
security definer
set search_path = ''
as $$
  select * from public.create_payment_checkout_session('verotel', p_member_id);
$$;

revoke all on function public.create_verotel_checkout_session(uuid)
  from public, anon, authenticated;
grant execute on function public.create_verotel_checkout_session(uuid)
  to service_role;

-- Application transactionnelle d'un événement déjà authentifié et
-- normalisé par une Edge Function. Types normalisés :
-- sale_success, sale_failure, renewal_success, renewal_failure,
-- extend, cancellation, uncancel, expiration, refund, chargeback,
-- void, return, downgrade, upgrade.
-- Cette fonction n'est jamais exposée au navigateur. Elle revérifie
-- prix, devise, session, membre et abonnement avant tout accès.
create or replace function public.apply_payment_provider_event(
  p_provider text,
  p_event_type text,
  p_event_key text,
  p_payload_hash text,
  p_event_at timestamptz default null,
  p_checkout_session_id uuid default null,
  p_provider_subscription_id text default null,
  p_provider_transaction_id text default null,
  p_amount_cents integer default null,
  p_currency text default null,
  p_period_start timestamptz default null,
  p_period_end timestamptz default null,
  p_subscription_phase text default null
)
returns table (
  processing_status text,
  member_id uuid,
  subscription_status text,
  current_period_end timestamptz,
  detail text
)
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_config public.payment_provider_config%rowtype;
  v_event public.payment_webhook_events%rowtype;
  v_checkout public.payment_checkout_sessions%rowtype;
  v_payment public.payment_subscriptions%rowtype;
  v_best public.payment_subscriptions%rowtype;
  v_entitlement public.member_subscriptions%rowtype;
  v_member_id uuid;
  v_pseudo text;
  v_label text := case p_provider
    when 'verotel' then 'Verotel'
    when 'ccbill' then 'CCBill'
    else null
  end;
  v_event_at timestamptz := coalesce(p_event_at, now());
  v_period_start timestamptz;
  v_period_end timestamptz;
  v_preserved_end timestamptz;
  v_preserved_source text;
  v_status text;
  v_detail text;
  v_transaction_type text;
  v_transaction_status text;
begin
  if v_label is null then
    raise exception 'Fournisseur de paiement non pris en charge'
      using errcode = '22023';
  end if;
  if p_event_key is null or length(trim(p_event_key)) < 8 then
    raise exception 'Clé d’événement % invalide', v_label
      using errcode = '22023';
  end if;
  if p_payload_hash is null or p_payload_hash !~ '^[0-9a-f]{64}$' then
    raise exception 'Empreinte de payload % invalide', v_label
      using errcode = '22023';
  end if;
  if p_event_type not in (
    'sale_success', 'sale_failure', 'renewal_success',
    'renewal_failure', 'extend', 'cancellation', 'uncancel',
    'expiration', 'refund', 'chargeback', 'void', 'return',
    'downgrade', 'upgrade'
  ) then
    raise exception 'Type d’événement % non pris en charge', v_label
      using errcode = '22023';
  end if;

  select * into v_config
  from public.payment_provider_config
  where provider = p_provider
  for share;
  if not found or not v_config.enabled then
    raise exception 'Paiement % pas encore activé', v_label
      using errcode = '55000';
  end if;

  -- Idempotence d'abord : un renvoi exact ne réapplique rien.
  insert into public.payment_webhook_events (
    provider, event_key, event_type, provider_subscription_id,
    provider_transaction_id, checkout_session_id, payload_hash,
    processing_status, event_at
  ) values (
    p_provider, trim(p_event_key), p_event_type,
    nullif(trim(coalesce(p_provider_subscription_id, '')), ''),
    nullif(trim(coalesce(p_provider_transaction_id, '')), ''),
    p_checkout_session_id, p_payload_hash, 'received', v_event_at
  )
  on conflict (provider, event_key) do nothing
  returning * into v_event;

  if not found then
    select * into v_event
    from public.payment_webhook_events
    where provider = p_provider and event_key = trim(p_event_key);

    return query select
      'duplicate'::text,
      v_event.member_id,
      null::text,
      null::timestamptz,
      'Événement déjà reçu; aucune modification réappliquée.'::text;
    return;
  end if;

  if p_checkout_session_id is not null then
    select * into v_checkout
    from public.payment_checkout_sessions
    where id = p_checkout_session_id
      and provider = p_provider
    for update;
    if found then
      v_member_id := v_checkout.member_id;
    end if;
  end if;

  if nullif(trim(coalesce(p_provider_subscription_id, '')), '') is not null then
    select * into v_payment
    from public.payment_subscriptions
    where provider = p_provider
      and provider_subscription_id = trim(p_provider_subscription_id)
    for update;
    if found then
      if v_member_id is not null and v_member_id <> v_payment.member_id then
        update public.payment_webhook_events
        set processing_status = 'rejected',
            processing_detail = 'Session et abonnement ' || v_label || ' de membres différents',
            processed_at = now()
        where id = v_event.id;
        return query select
          'rejected'::text, v_member_id, v_payment.status,
          v_payment.current_period_end,
          'Session et abonnement ' || v_label || ' de membres différents.';
        return;
      end if;
      v_member_id := v_payment.member_id;
      if v_checkout.id is null and v_payment.checkout_session_id is not null then
        select * into v_checkout
        from public.payment_checkout_sessions
        where id = v_payment.checkout_session_id
        for update;
      end if;
    end if;
  end if;

  if v_member_id is null then
    update public.payment_webhook_events
    set processing_status = 'rejected',
        processing_detail = 'Membre introuvable depuis la session ou l’abonnement',
        processed_at = now()
    where id = v_event.id;
    return query select
      'rejected'::text, null::uuid, null::text, null::timestamptz,
      'Membre introuvable depuis la session ou l’abonnement ' || v_label || '.';
    return;
  end if;

  select profile.pseudo into v_pseudo
  from public.member_profiles as profile
  where profile.id = v_member_id;

  -- Les événements qui accordent ou renouvellent l'accès doivent
  -- correspondre exactement au prix et à la devise configurés.
  if p_event_type in ('sale_success', 'renewal_success') then
    if p_amount_cents is distinct from v_config.price_cents
       or upper(coalesce(p_currency, '')) <> v_config.currency then
      update public.payment_webhook_events
      set member_id = v_member_id,
          processing_status = 'rejected',
          processing_detail = 'Prix ou devise différent de la configuration Premium',
          processed_at = now()
      where id = v_event.id;
      return query select
        'rejected'::text, v_member_id,
        coalesce(v_payment.status, 'free'),
        v_payment.current_period_end,
        'Prix ou devise différent de la configuration Premium.'::text;
      return;
    end if;
  end if;

  if p_event_type = 'sale_success'
     and (v_checkout.id is null or v_checkout.member_id <> v_member_id) then
    update public.payment_webhook_events
    set member_id = v_member_id,
        processing_status = 'rejected',
        processing_detail = 'Nouvelle vente sans session de paiement DomVibe valide',
        processed_at = now()
    where id = v_event.id;
    return query select
      'rejected'::text, v_member_id, 'free'::text,
      null::timestamptz,
      'Nouvelle vente sans session de paiement DomVibe valide.'::text;
    return;
  end if;

  if p_event_type not in ('sale_success', 'sale_failure')
     and v_payment.id is null then
    update public.payment_webhook_events
    set member_id = v_member_id,
        processing_status = 'ignored',
        processing_detail = 'Événement sans abonnement ' || v_label || ' connu',
        processed_at = now()
    where id = v_event.id;
    return query select
      'ignored'::text, v_member_id, 'free'::text,
      null::timestamptz,
      'Événement sans abonnement ' || v_label || ' connu.';
    return;
  end if;

  select entitlement.* into v_entitlement
  from public.member_subscriptions as entitlement
  where entitlement.member_id = v_member_id
  for update;

  v_preserved_end := v_payment.preserved_entitlement_end;
  v_preserved_source := v_payment.preserved_entitlement_source;

  -- Un accès manuel/récompense plus long est préservé : un remboursement
  -- ou un chargeback fournisseur ne doit pas le retirer.
  if v_entitlement.member_id is not null
     and v_entitlement.source in ('manual', 'payment_provider')
     and v_entitlement.current_period_end is not null
     and v_entitlement.current_period_end > now()
     and (
       v_preserved_end is null
       or v_entitlement.current_period_end > v_preserved_end
     ) then
    v_preserved_end := v_entitlement.current_period_end;
    v_preserved_source := v_entitlement.source;
  end if;

  if p_event_type in ('sale_success', 'renewal_success') then
    v_period_start := coalesce(p_period_start, v_event_at);
    v_period_end := coalesce(
      p_period_end,
      v_event_at + make_interval(days => v_config.period_days)
    );
    if v_payment.current_period_end is not null
       and v_payment.current_period_end > v_period_end then
      v_period_end := v_payment.current_period_end;
    end if;

    insert into public.payment_subscriptions (
      member_id, provider, provider_subscription_id,
      checkout_session_id, status, price_cents, currency, period_days,
      current_period_start, current_period_end, cancel_at_period_end,
      cancelled_at, last_event_at, preserved_entitlement_end,
      preserved_entitlement_source, updated_at
    ) values (
      v_member_id, p_provider, trim(p_provider_subscription_id),
      v_checkout.id, 'active', v_config.price_cents, v_config.currency,
      v_config.period_days, v_period_start, v_period_end, false,
      null, v_event_at, v_preserved_end, v_preserved_source, now()
    )
    on conflict (provider, provider_subscription_id) do update set
      checkout_session_id = coalesce(
        public.payment_subscriptions.checkout_session_id,
        excluded.checkout_session_id
      ),
      status = 'active',
      price_cents = excluded.price_cents,
      currency = excluded.currency,
      period_days = excluded.period_days,
      current_period_start = excluded.current_period_start,
      current_period_end = excluded.current_period_end,
      cancel_at_period_end = false,
      cancelled_at = null,
      last_event_at = greatest(
        coalesce(public.payment_subscriptions.last_event_at, excluded.last_event_at),
        excluded.last_event_at
      ),
      preserved_entitlement_end = case
        when public.payment_subscriptions.preserved_entitlement_end is null
          then excluded.preserved_entitlement_end
        when excluded.preserved_entitlement_end is null
          then public.payment_subscriptions.preserved_entitlement_end
        else greatest(
          public.payment_subscriptions.preserved_entitlement_end,
          excluded.preserved_entitlement_end
        )
      end,
      preserved_entitlement_source = case
        when excluded.preserved_entitlement_end is not null
         and (
           public.payment_subscriptions.preserved_entitlement_end is null
           or excluded.preserved_entitlement_end
              >= public.payment_subscriptions.preserved_entitlement_end
         )
          then excluded.preserved_entitlement_source
        else public.payment_subscriptions.preserved_entitlement_source
      end,
      updated_at = now()
    returning * into v_payment;

    if v_checkout.id is not null then
      update public.payment_checkout_sessions
      set status = 'completed',
          provider_subscription_id = trim(p_provider_subscription_id),
          provider_transaction_id = nullif(trim(coalesce(p_provider_transaction_id, '')), ''),
          completed_at = coalesce(completed_at, v_event_at),
          updated_at = now()
      where id = v_checkout.id
      returning * into v_checkout;
    end if;

    v_status := 'active';
    v_detail := case
      when p_event_type = 'sale_success'
        then 'Premium ' || v_label || ' activé après confirmation serveur.'
      else 'Premium ' || v_label || ' renouvelé après confirmation serveur.'
    end;
    v_transaction_type := case
      when p_event_type = 'sale_success' then 'sale' else 'renewal'
    end;
    v_transaction_status := 'succeeded';

  elsif p_event_type = 'sale_failure' then
    if v_checkout.id is not null and v_checkout.status = 'pending' then
      update public.payment_checkout_sessions
      set status = 'failed', updated_at = now()
      where id = v_checkout.id;
    end if;
    v_status := coalesce(v_payment.status, 'free');
    v_period_end := v_payment.current_period_end;
    v_detail := 'Paiement ' || v_label || ' refusé; aucun accès Premium accordé.';
    v_transaction_type := 'sale';
    v_transaction_status := 'failed';

  elsif p_event_type = 'renewal_failure' then
    update public.payment_subscriptions
    set status = 'past_due',
        last_event_at = greatest(coalesce(last_event_at, v_event_at), v_event_at),
        updated_at = now()
    where id = v_payment.id
    returning * into v_payment;
    v_status := 'past_due';
    v_period_end := v_payment.current_period_end;
    v_detail := 'Renouvellement ' || v_label || ' en échec; accès conservé seulement jusqu’à la fin déjà payée.';
    v_transaction_type := 'renewal_failure';
    v_transaction_status := 'failed';

  elsif p_event_type = 'extend' then
    -- Verotel : jours ajoutés ou prolongation pendant les retries de
    -- rebill. Ne raccourcit jamais la période déjà connue.
    v_period_end := greatest(
      coalesce(v_payment.current_period_end, v_event_at),
      coalesce(p_period_end, v_payment.current_period_end, v_event_at)
    );
    v_status := case
      when v_payment.status = 'cancelled' then 'cancelled'
      when v_payment.status = 'past_due' then 'past_due'
      else 'active'
    end;
    update public.payment_subscriptions
    set status = v_status,
        current_period_end = v_period_end,
        last_event_at = greatest(coalesce(last_event_at, v_event_at), v_event_at),
        updated_at = now()
    where id = v_payment.id
    returning * into v_payment;
    v_detail := 'Période ' || v_label || ' prolongée jusqu’à la date confirmée par le fournisseur.';
    v_transaction_type := null;
    v_transaction_status := null;

  elsif p_event_type = 'cancellation' then
    update public.payment_subscriptions as payment
    set status = 'cancelled',
        cancel_at_period_end = true,
        cancelled_at = coalesce(payment.cancelled_at, v_event_at),
        current_period_end = coalesce(p_period_end, payment.current_period_end),
        last_event_at = greatest(coalesce(last_event_at, v_event_at), v_event_at),
        updated_at = now()
    where id = v_payment.id
    returning * into v_payment;
    v_status := 'cancelled';
    v_period_end := v_payment.current_period_end;
    v_detail := 'Renouvellement ' || v_label || ' annulé; Premium conservé jusqu’à la fin de la période payée.';
    v_transaction_type := null;
    v_transaction_status := null;

  elsif p_event_type = 'uncancel' then
    v_period_end := greatest(
      coalesce(v_payment.current_period_end, v_event_at),
      coalesce(p_period_end, v_payment.current_period_end, v_event_at)
    );
    update public.payment_subscriptions
    set status = 'active',
        cancel_at_period_end = false,
        cancelled_at = null,
        current_period_end = v_period_end,
        last_event_at = greatest(coalesce(last_event_at, v_event_at), v_event_at),
        updated_at = now()
    where id = v_payment.id
    returning * into v_payment;
    v_status := 'active';
    v_detail := 'Annulation ' || v_label || ' retirée; renouvellement réactivé.';
    v_transaction_type := null;
    v_transaction_status := null;

  elsif p_event_type = 'expiration' then
    update public.payment_subscriptions as payment
    set status = 'expired',
        cancel_at_period_end = false,
        current_period_end = least(
          coalesce(payment.current_period_end, v_event_at), v_event_at
        ),
        last_event_at = greatest(coalesce(last_event_at, v_event_at), v_event_at),
        updated_at = now()
    where id = v_payment.id
    returning * into v_payment;
    v_status := 'expired';
    v_period_end := v_payment.current_period_end;
    v_detail := 'Abonnement ' || v_label || ' expiré.';
    v_transaction_type := null;
    v_transaction_status := null;

  elsif p_event_type in ('refund', 'chargeback', 'void', 'return') then
    v_status := case p_event_type
      when 'refund' then 'refunded'
      when 'chargeback' then 'chargeback'
      when 'void' then 'voided'
      else 'returned'
    end;
    v_transaction_type := case p_event_type
      when 'refund' then 'refund'
      when 'chargeback' then 'chargeback'
      when 'void' then 'void'
      else 'return'
    end;
    v_transaction_status := v_status;

    -- Remboursement partiel : journalisé sans retirer l'accès.
    -- Verotel signale un crédit partiel sans terminaison par
    -- subscriptionPhase = normal; CCBill par un montant inférieur.
    if p_event_type = 'refund'
       and (
         lower(coalesce(p_subscription_phase, '')) = 'normal'
         or (
           p_subscription_phase is null
           and p_amount_cents is not null
           and p_amount_cents < v_config.price_cents
         )
       ) then
      v_status := v_payment.status;
      v_period_end := v_payment.current_period_end;
      v_detail := 'Remboursement ' || v_label || ' partiel journalisé; accès Premium inchangé.';
      update public.payment_subscriptions
      set last_event_at = greatest(coalesce(last_event_at, v_event_at), v_event_at),
          updated_at = now()
      where id = v_payment.id
      returning * into v_payment;
    else
      update public.payment_subscriptions as payment
      set status = v_status,
          cancel_at_period_end = false,
          current_period_end = least(
            coalesce(payment.current_period_end, v_event_at), v_event_at
          ),
          last_event_at = greatest(coalesce(last_event_at, v_event_at), v_event_at),
          updated_at = now()
      where id = v_payment.id
      returning * into v_payment;
      v_period_end := v_payment.current_period_end;
      v_detail := case p_event_type
        when 'refund' then 'Remboursement ' || v_label || ' complet; accès payé retiré immédiatement.'
        when 'chargeback' then 'Chargeback ' || v_label || '; accès payé retiré immédiatement et dossier à vérifier.'
        when 'void' then 'Transaction ' || v_label || ' annulée (void); accès payé retiré immédiatement.'
        else 'Paiement ' || v_label || ' retourné; accès payé retiré immédiatement.'
      end;
    end if;

  elsif p_event_type = 'downgrade' then
    -- Changement de prix de rebill non utilisé par DomVibe : journalisé
    -- sans changer l'accès. Le prochain renouvellement à un autre prix
    -- sera refusé par la vérification prix/devise et devra être revu.
    update public.payment_subscriptions
    set last_event_at = greatest(coalesce(last_event_at, v_event_at), v_event_at),
        updated_at = now()
    where id = v_payment.id
    returning * into v_payment;
    v_status := v_payment.status;
    v_period_end := v_payment.current_period_end;
    v_detail := 'Changement de prix ' || v_label || ' journalisé; accès inchangé, vérification Admin requise.';
    v_transaction_type := null;
    v_transaction_status := null;

  elsif p_event_type = 'upgrade' then
    -- Le changement de plan Verotel n'est pas offert par DomVibe.
    v_status := v_payment.status;
    v_period_end := v_payment.current_period_end;
    v_detail := 'Upgrade ' || v_label || ' non pris en charge par DomVibe; accès inchangé, vérification Admin requise.';
    v_transaction_type := null;
    v_transaction_status := null;
  end if;

  if v_transaction_type is not null then
    insert into public.payment_transactions (
      member_id, payment_subscription_id, checkout_session_id, provider,
      provider_transaction_id, provider_subscription_id,
      transaction_type, status, amount_cents, currency, occurred_at
    ) values (
      v_member_id, v_payment.id, v_checkout.id, p_provider,
      nullif(trim(coalesce(p_provider_transaction_id, '')), ''),
      nullif(trim(coalesce(p_provider_subscription_id, '')), ''),
      v_transaction_type, v_transaction_status, p_amount_cents,
      upper(nullif(trim(coalesce(p_currency, '')), '')), v_event_at
    )
    on conflict (provider, provider_transaction_id, transaction_type)
      where provider_transaction_id is not null
    do nothing;
  end if;

  -- Projection d'accès multi-fournisseurs : la fin la plus longue entre
  -- les abonnements payés encore valides (CCBill et Verotel) et un accès
  -- manuel/récompense préservé gagne.
  if v_payment.id is not null then
    select payment.* into v_best
    from public.payment_subscriptions as payment
    where payment.member_id = v_member_id
      and payment.status in ('active', 'cancelled', 'past_due')
      and payment.current_period_end is not null
      and payment.current_period_end > now()
    order by payment.current_period_end desc, payment.updated_at desc
    limit 1;

    select payment.preserved_entitlement_end,
           payment.preserved_entitlement_source
      into v_preserved_end, v_preserved_source
    from public.payment_subscriptions as payment
    where payment.member_id = v_member_id
      and payment.preserved_entitlement_end is not null
      and payment.preserved_entitlement_end > now()
    order by payment.preserved_entitlement_end desc
    limit 1;

    if v_entitlement.member_id is not null
       and v_entitlement.source in ('manual', 'payment_provider')
       and v_entitlement.current_period_end is not null
       and v_entitlement.current_period_end > now()
       and (
         v_preserved_end is null
         or v_entitlement.current_period_end > v_preserved_end
       ) then
      v_preserved_end := v_entitlement.current_period_end;
      v_preserved_source := v_entitlement.source;
    end if;

    if v_best.id is not null
       and (
         v_preserved_end is null
         or v_best.current_period_end >= v_preserved_end
       ) then
      insert into public.member_subscriptions (
        member_id, plan, status, price_cents, currency, starts_at,
        current_period_end, cancel_at_period_end, source,
        provider_customer_id, provider_subscription_id, updated_at
      ) values (
        v_member_id, 'premium',
        case when v_best.status = 'cancelled' then 'cancelled' else 'active' end,
        v_best.price_cents, v_best.currency,
        coalesce(v_best.current_period_start, v_event_at),
        v_best.current_period_end,
        v_best.cancel_at_period_end, v_best.provider, null,
        v_best.provider_subscription_id, now()
      )
      on conflict (member_id) do update set
        plan = 'premium',
        status = excluded.status,
        price_cents = excluded.price_cents,
        currency = excluded.currency,
        starts_at = excluded.starts_at,
        current_period_end = excluded.current_period_end,
        cancel_at_period_end = excluded.cancel_at_period_end,
        source = excluded.source,
        provider_subscription_id = excluded.provider_subscription_id,
        updated_at = now();
    elsif v_preserved_end is not null and v_preserved_end > now() then
      insert into public.member_subscriptions (
        member_id, plan, status, price_cents, currency, starts_at,
        current_period_end, cancel_at_period_end, source, updated_at
      ) values (
        v_member_id, 'premium', 'active', v_config.price_cents,
        v_config.currency, least(v_event_at, v_preserved_end - interval '1 second'),
        v_preserved_end, false,
        coalesce(v_preserved_source, 'manual'), now()
      )
      on conflict (member_id) do update set
        plan = 'premium',
        status = 'active',
        current_period_end = excluded.current_period_end,
        cancel_at_period_end = false,
        source = excluded.source,
        updated_at = now();
    elsif v_entitlement.member_id is not null
          and v_entitlement.source in ('ccbill', 'verotel') then
      update public.member_subscriptions as entitlement
      set status = case
            when v_payment.status = 'past_due'
             and v_entitlement.source = p_provider then 'past_due'
            else 'expired'
          end,
          current_period_end = least(
            coalesce(entitlement.current_period_end, now()), now()
          ),
          cancel_at_period_end = false,
          updated_at = now()
      where entitlement.member_id = v_member_id;
    end if;
  end if;

  update public.payment_webhook_events
  set member_id = v_member_id,
      checkout_session_id = coalesce(checkout_session_id, v_checkout.id),
      processing_status = 'processed',
      processing_detail = v_detail,
      processed_at = now()
  where id = v_event.id;

  perform public.write_moderation_log(
    'system',
    'Paiement ' || v_label || ' : ' || p_event_type,
    'profile',
    v_member_id,
    coalesce(v_pseudo, ''),
    v_detail
  );

  return query select
    'processed'::text, v_member_id, v_status, v_period_end, v_detail;
end;
$$;

revoke all on function public.apply_payment_provider_event(
  text, text, text, text, timestamptz, uuid, text, text,
  integer, text, timestamptz, timestamptz, text
) from public, anon, authenticated;
grant execute on function public.apply_payment_provider_event(
  text, text, text, text, timestamptz, uuid, text, text,
  integer, text, timestamptz, timestamptz, text
) to service_role;

-- Wrapper CCBill : mêmes signature et événements qu'avant, logique
-- maintenant partagée et compatible multi-fournisseurs.
create or replace function public.apply_ccbill_webhook_event(
  p_event_key text,
  p_event_type text,
  p_payload_hash text,
  p_event_at timestamptz default null,
  p_checkout_session_id uuid default null,
  p_provider_subscription_id text default null,
  p_provider_transaction_id text default null,
  p_amount_cents integer default null,
  p_currency text default null,
  p_period_start timestamptz default null,
  p_period_end timestamptz default null
)
returns table (
  processing_status text,
  member_id uuid,
  subscription_status text,
  current_period_end timestamptz,
  detail text
)
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_normalized text := case p_event_type
    when 'NewSaleSuccess' then 'sale_success'
    when 'NewSaleFailure' then 'sale_failure'
    when 'RenewalSuccess' then 'renewal_success'
    when 'RenewalFailure' then 'renewal_failure'
    when 'Cancellation' then 'cancellation'
    when 'Expiration' then 'expiration'
    when 'Refund' then 'refund'
    when 'Chargeback' then 'chargeback'
    when 'Void' then 'void'
    when 'Return' then 'return'
    else null
  end;
begin
  if v_normalized is null then
    raise exception 'Type d’événement CCBill non pris en charge'
      using errcode = '22023';
  end if;
  return query
  select * from public.apply_payment_provider_event(
    'ccbill', v_normalized, p_event_key, p_payload_hash, p_event_at,
    p_checkout_session_id, p_provider_subscription_id,
    p_provider_transaction_id, p_amount_cents, p_currency,
    p_period_start, p_period_end, null
  );
end;
$$;

revoke all on function public.apply_ccbill_webhook_event(
  text, text, text, timestamptz, uuid, text, text,
  integer, text, timestamptz, timestamptz
) from public, anon, authenticated;
grant execute on function public.apply_ccbill_webhook_event(
  text, text, text, timestamptz, uuid, text, text,
  integer, text, timestamptz, timestamptz
) to service_role;

-- Wrapper Verotel FlexPay : événements postback officiels.
create or replace function public.apply_verotel_postback_event(
  p_event_key text,
  p_event_type text,
  p_payload_hash text,
  p_event_at timestamptz default null,
  p_checkout_session_id uuid default null,
  p_provider_subscription_id text default null,
  p_provider_transaction_id text default null,
  p_amount_cents integer default null,
  p_currency text default null,
  p_period_start timestamptz default null,
  p_period_end timestamptz default null,
  p_subscription_phase text default null
)
returns table (
  processing_status text,
  member_id uuid,
  subscription_status text,
  current_period_end timestamptz,
  detail text
)
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_normalized text := case lower(coalesce(p_event_type, ''))
    when 'initial' then 'sale_success'
    when 'rebill' then 'renewal_success'
    when 'extend' then 'extend'
    when 'cancel' then 'cancellation'
    when 'uncancel' then 'uncancel'
    when 'expiry' then 'expiration'
    when 'credit' then 'refund'
    when 'chargeback' then 'chargeback'
    when 'downgrade' then 'downgrade'
    when 'upgrade' then 'upgrade'
    else null
  end;
begin
  if v_normalized is null then
    raise exception 'Type d’événement Verotel non pris en charge'
      using errcode = '22023';
  end if;
  return query
  select * from public.apply_payment_provider_event(
    'verotel', v_normalized, p_event_key, p_payload_hash, p_event_at,
    p_checkout_session_id, p_provider_subscription_id,
    p_provider_transaction_id, p_amount_cents, p_currency,
    p_period_start, p_period_end, p_subscription_phase
  );
end;
$$;

revoke all on function public.apply_verotel_postback_event(
  text, text, text, timestamptz, uuid, text, text,
  integer, text, timestamptz, timestamptz, text
) from public, anon, authenticated;
grant execute on function public.apply_verotel_postback_event(
  text, text, text, timestamptz, uuid, text, text,
  integer, text, timestamptz, timestamptz, text
) to service_role;

-- Vue Admin sans courriel ni donnée de carte.
create or replace function public.admin_list_payment_payments(
  p_provider text,
  p_limit integer default 100
)
returns table (
  member_id uuid,
  pseudo text,
  provider text,
  provider_subscription_id text,
  subscription_status text,
  current_period_end timestamptz,
  cancel_at_period_end boolean,
  last_event_type text,
  last_event_status text,
  last_event_at timestamptz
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
    payment.member_id,
    profile.pseudo,
    payment.provider,
    payment.provider_subscription_id,
    payment.status,
    payment.current_period_end,
    payment.cancel_at_period_end,
    event.event_type,
    event.processing_status,
    event.received_at
  from public.payment_subscriptions as payment
  join public.member_profiles as profile
    on profile.id = payment.member_id
  left join lateral (
    select e.event_type, e.processing_status, e.received_at
    from public.payment_webhook_events as e
    where e.provider = payment.provider
      and e.provider_subscription_id = payment.provider_subscription_id
    order by e.received_at desc
    limit 1
  ) as event on true
  where payment.provider = p_provider
    and payment.provider in ('ccbill', 'verotel')
  order by payment.updated_at desc
  limit least(greatest(coalesce(p_limit, 100), 1), 200);
end;
$$;

revoke all on function public.admin_list_payment_payments(text, integer)
  from public, anon;
grant execute on function public.admin_list_payment_payments(text, integer)
  to authenticated;

create or replace function public.admin_list_ccbill_payments(
  p_limit integer default 100
)
returns table (
  member_id uuid,
  pseudo text,
  provider_subscription_id text,
  subscription_status text,
  current_period_end timestamptz,
  cancel_at_period_end boolean,
  last_event_type text,
  last_event_status text,
  last_event_at timestamptz
)
language sql
stable
security definer
set search_path = ''
as $$
  select
    payment.member_id, payment.pseudo,
    payment.provider_subscription_id, payment.subscription_status,
    payment.current_period_end, payment.cancel_at_period_end,
    payment.last_event_type, payment.last_event_status,
    payment.last_event_at
  from public.admin_list_payment_payments('ccbill', p_limit) as payment;
$$;

revoke all on function public.admin_list_ccbill_payments(integer)
  from public, anon;
grant execute on function public.admin_list_ccbill_payments(integer)
  to authenticated;

create or replace function public.admin_list_verotel_payments(
  p_limit integer default 100
)
returns table (
  member_id uuid,
  pseudo text,
  provider_subscription_id text,
  subscription_status text,
  current_period_end timestamptz,
  cancel_at_period_end boolean,
  last_event_type text,
  last_event_status text,
  last_event_at timestamptz
)
language sql
stable
security definer
set search_path = ''
as $$
  select
    payment.member_id, payment.pseudo,
    payment.provider_subscription_id, payment.subscription_status,
    payment.current_period_end, payment.cancel_at_period_end,
    payment.last_event_type, payment.last_event_status,
    payment.last_event_at
  from public.admin_list_payment_payments('verotel', p_limit) as payment;
$$;

revoke all on function public.admin_list_verotel_payments(integer)
  from public, anon;
grant execute on function public.admin_list_verotel_payments(integer)
  to authenticated;

-- État membre avec les deux fournisseurs. Les anciens champs sont
-- conservés pour compatibilité; les nouveaux champs permettent le
-- choix CCBill / Verotel dans l'interface.
drop function if exists public.my_subscription();
create function public.my_subscription()
returns table (
  plan text,
  subscription_status text,
  is_premium boolean,
  price_cents integer,
  currency text,
  starts_at timestamptz,
  current_period_end timestamptz,
  cancel_at_period_end boolean,
  source text,
  profile_status text,
  payment_provider text,
  payment_enabled boolean,
  provider_subscription_status text,
  provider_current_period_end timestamptz,
  ccbill_enabled boolean,
  verotel_enabled boolean,
  ccbill_subscription_status text,
  verotel_subscription_status text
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
    coalesce(subscription.plan, 'free'),
    coalesce(subscription.status, 'free'),
    public.is_premium_member(v_user_id),
    coalesce(subscription.price_cents, verotel_config.price_cents, ccbill_config.price_cents, 1499),
    coalesce(subscription.currency, verotel_config.currency, ccbill_config.currency),
    subscription.starts_at,
    subscription.current_period_end,
    coalesce(subscription.cancel_at_period_end, false),
    coalesce(subscription.source, 'manual'),
    profile.status,
    case
      when subscription.source in ('ccbill', 'verotel')
        then subscription.source
      else 'verotel'
    end,
    case
      when subscription.source = 'ccbill'
        then coalesce(ccbill_config.enabled, false)
      else coalesce(verotel_config.enabled, false)
    end,
    payment_any.status,
    payment_any.current_period_end,
    coalesce(ccbill_config.enabled, false),
    coalesce(verotel_config.enabled, false),
    payment_ccbill.status,
    payment_verotel.status
  from public.member_profiles as profile
  left join public.member_subscriptions as subscription
    on subscription.member_id = profile.id
  left join public.payment_provider_config as ccbill_config
    on ccbill_config.provider = 'ccbill'
  left join public.payment_provider_config as verotel_config
    on verotel_config.provider = 'verotel'
  left join lateral (
    select p.status, p.current_period_end
    from public.payment_subscriptions as p
    where p.member_id = profile.id
      and p.provider = 'ccbill'
    order by p.updated_at desc
    limit 1
  ) as payment_ccbill on true
  left join lateral (
    select p.status, p.current_period_end
    from public.payment_subscriptions as p
    where p.member_id = profile.id
      and p.provider = 'verotel'
    order by p.updated_at desc
    limit 1
  ) as payment_verotel on true
  left join lateral (
    select p.status, p.current_period_end
    from public.payment_subscriptions as p
    where p.member_id = profile.id
      and p.provider in ('ccbill', 'verotel')
    order by p.current_period_end desc nulls last, p.updated_at desc
    limit 1
  ) as payment_any on true
  where profile.id = v_user_id;

  if not found then
    return query select
      'free'::text, 'free'::text, false, 1499, 'CAD'::text,
      null::timestamptz, null::timestamptz, false, 'manual'::text,
      null::text, 'verotel'::text, false, null::text,
      null::timestamptz, false, false, null::text, null::text;
  end if;
end;
$$;

revoke all on function public.my_subscription() from public, anon;
grant execute on function public.my_subscription() to authenticated;

select 'DomVibe Verotel prepare paiement desactive' as resultat;
