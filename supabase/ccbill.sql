-- DomVibe / Envies secrètes — Préparation CCBill Premium
-- À exécuter une fois dans une NOUVELLE requête du SQL Editor Supabase,
-- après phase5.sql et les phases déjà activées.
-- Script idempotent.
--
-- IMPORTANT : ce script prépare seulement le modèle de données.
-- Il n'active aucun paiement, ne contient aucun identifiant CCBill,
-- aucun salt, aucun secret webhook et aucune clé Supabase secrète.
-- Le paiement reste désactivé tant que le compte marchand CCBill,
-- FlexForms, les Edge Functions, leurs secrets et les tests ne sont
-- pas terminés et validés.
--
-- Prix préparé : 1499 cents / 30 jours. La devise CAD est une valeur
-- de configuration à confirmer avec CCBill, ainsi que les taxes
-- (incluses ou ajoutées), le descripteur bancaire et les remboursements.
--
-- Verotel est aussi préparé, désactivé, dans verotel.sql. Ordre :
-- ccbill.sql d'abord, puis verotel.sql. Si ccbill.sql est réexécuté
-- après verotel.sql, relancer ensuite verotel.sql pour restaurer les
-- fonctions multi-fournisseurs et my_subscription() complète.

create extension if not exists pgcrypto;

-- La projection d'accès existante doit reconnaître la source CCBill.
-- On remplace seulement la contrainte de source, sans toucher aux
-- abonnements manuels, récompenses Défis ou périodes déjà accordées.
do $$
declare
  v_constraint record;
begin
  if to_regclass('public.member_subscriptions') is null then
    raise exception 'member_subscriptions introuvable : exécuter phase5.sql avant ccbill.sql';
  end if;

  for v_constraint in
    select c.conname
    from pg_catalog.pg_constraint c
    where c.conrelid = 'public.member_subscriptions'::regclass
      and c.contype = 'c'
      and pg_get_constraintdef(c.oid) ilike '%source%'
      and pg_get_constraintdef(c.oid) ilike '%manual%'
      and pg_get_constraintdef(c.oid) ilike '%payment_provider%'
  loop
    execute format(
      'alter table public.member_subscriptions drop constraint if exists %I',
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

-- Configuration publique non secrète. enabled=false est la protection
-- principale côté base : même si l'interface était modifiée par erreur,
-- aucune session de paiement ne peut être créée tant qu'un administrateur
-- n'a pas terminé l'activation documentée.
create table if not exists public.payment_provider_config (
  provider text primary key check (provider in ('ccbill', 'verotel')),
  enabled boolean not null default false,
  price_cents integer not null default 1499 check (price_cents = 1499),
  currency text not null default 'CAD' check (currency ~ '^[A-Z]{3}$'),
  period_days integer not null default 30 check (period_days = 30),
  checkout_function_name text not null default 'ccbill-checkout',
  webhook_function_name text not null default 'ccbill-webhook',
  updated_at timestamptz not null default now()
);

insert into public.payment_provider_config (
  provider, enabled, price_cents, currency, period_days
) values ('ccbill', false, 1499, 'CAD', 30)
on conflict (provider) do update set
  -- Une réexécution ne doit jamais réactiver le paiement par accident.
  enabled = false,
  price_cents = excluded.price_cents,
  period_days = excluded.period_days,
  updated_at = now();

-- Une session relie un membre approuvé à un futur paiement CCBill.
-- Elle ne contient ni courriel, ni carte, ni adresse.
create table if not exists public.payment_checkout_sessions (
  id uuid primary key default gen_random_uuid(),
  member_id uuid not null references public.member_profiles(id) on delete cascade,
  provider text not null default 'ccbill' check (provider in ('ccbill', 'verotel')),
  status text not null default 'pending'
    check (status in ('pending', 'completed', 'failed', 'expired', 'cancelled')),
  price_cents integer not null default 1499 check (price_cents = 1499),
  currency text not null default 'CAD' check (currency ~ '^[A-Z]{3}$'),
  period_days integer not null default 30 check (period_days = 30),
  provider_subscription_id text,
  provider_transaction_id text,
  expires_at timestamptz not null default (now() + interval '2 hours'),
  completed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (expires_at > created_at),
  check (
    (status = 'completed' and completed_at is not null)
    or status <> 'completed'
  )
);

create index if not exists payment_checkout_sessions_member_idx
  on public.payment_checkout_sessions (member_id, created_at desc);
create index if not exists payment_checkout_sessions_status_idx
  on public.payment_checkout_sessions (status, expires_at);

-- État fournisseur séparé de la projection Premium. preserved_* garde
-- une période manuelle/récompense plus longue pour qu'un remboursement
-- ou un chargeback CCBill ne retire pas un accès non payé déjà accordé.
create table if not exists public.payment_subscriptions (
  id uuid primary key default gen_random_uuid(),
  member_id uuid not null references public.member_profiles(id) on delete cascade,
  provider text not null default 'ccbill' check (provider in ('ccbill', 'verotel')),
  provider_subscription_id text not null,
  checkout_session_id uuid references public.payment_checkout_sessions(id) on delete set null,
  status text not null default 'active'
    check (status in (
      'active', 'cancelled', 'expired', 'past_due',
      'refunded', 'chargeback', 'voided', 'returned'
    )),
  price_cents integer not null default 1499 check (price_cents = 1499),
  currency text not null default 'CAD' check (currency ~ '^[A-Z]{3}$'),
  period_days integer not null default 30 check (period_days = 30),
  current_period_start timestamptz,
  current_period_end timestamptz,
  cancel_at_period_end boolean not null default false,
  cancelled_at timestamptz,
  last_event_at timestamptz,
  preserved_entitlement_end timestamptz,
  preserved_entitlement_source text
    check (
      preserved_entitlement_source is null
      or preserved_entitlement_source in ('manual', 'payment_provider', 'ccbill', 'verotel')
    ),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (provider, provider_subscription_id),
  check (
    current_period_start is null
    or current_period_end is null
    or current_period_end > current_period_start
  )
);

create index if not exists payment_subscriptions_member_idx
  on public.payment_subscriptions (member_id, status, current_period_end desc);

-- Transactions financières normalisées. Aucun numéro de carte, BIN,
-- dernier chiffre, adresse de facturation ou courriel n'est conservé.
create table if not exists public.payment_transactions (
  id uuid primary key default gen_random_uuid(),
  member_id uuid references public.member_profiles(id) on delete set null,
  payment_subscription_id uuid references public.payment_subscriptions(id) on delete set null,
  checkout_session_id uuid references public.payment_checkout_sessions(id) on delete set null,
  provider text not null default 'ccbill' check (provider in ('ccbill', 'verotel')),
  provider_transaction_id text,
  provider_subscription_id text,
  transaction_type text not null
    check (transaction_type in (
      'sale', 'renewal', 'renewal_failure', 'refund',
      'chargeback', 'void', 'return'
    )),
  status text not null
    check (status in ('succeeded', 'failed', 'refunded', 'chargeback', 'voided', 'returned')),
  amount_cents integer check (amount_cents is null or amount_cents >= 0),
  currency text check (currency is null or currency ~ '^[A-Z]{3}$'),
  occurred_at timestamptz not null default now(),
  created_at timestamptz not null default now()
);

create unique index if not exists payment_transactions_provider_txn_type_idx
  on public.payment_transactions (provider, provider_transaction_id, transaction_type)
  where provider_transaction_id is not null;
create index if not exists payment_transactions_member_idx
  on public.payment_transactions (member_id, occurred_at desc);

-- Journal d'idempotence des webhooks. payload_hash permet de reconnaître
-- un doublon sans conserver le payload brut, qui peut contenir des
-- informations personnelles de facturation.
create table if not exists public.payment_webhook_events (
  id uuid primary key default gen_random_uuid(),
  provider text not null default 'ccbill' check (provider in ('ccbill', 'verotel')),
  event_key text not null,
  event_type text not null,
  provider_subscription_id text,
  provider_transaction_id text,
  checkout_session_id uuid references public.payment_checkout_sessions(id) on delete set null,
  member_id uuid references public.member_profiles(id) on delete set null,
  payload_hash text not null check (payload_hash ~ '^[0-9a-f]{64}$'),
  processing_status text not null default 'received'
    check (processing_status in (
      'received', 'processed', 'duplicate', 'ignored', 'rejected', 'failed'
    )),
  processing_detail text,
  event_at timestamptz,
  received_at timestamptz not null default now(),
  processed_at timestamptz,
  unique (provider, event_key)
);

create index if not exists payment_webhook_events_received_idx
  on public.payment_webhook_events (received_at desc);
create index if not exists payment_webhook_events_subscription_idx
  on public.payment_webhook_events (provider_subscription_id, event_at desc);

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

-- État public de préparation, sans identifiant marchand ni secret.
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
  select
    config.provider,
    config.enabled,
    config.price_cents,
    config.currency,
    config.period_days,
    config.checkout_function_name
  from public.payment_provider_config as config
  where config.provider = 'ccbill'
    and auth.uid() is not null;
$$;

revoke all on function public.ccbill_payment_status()
  from public, anon;
grant execute on function public.ccbill_payment_status()
  to authenticated;

-- Création de session appelée seulement par l'Edge Function après
-- validation du JWT du membre. Le navigateur ne peut pas l'appeler.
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
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_config public.payment_provider_config%rowtype;
  v_session public.payment_checkout_sessions%rowtype;
begin
  select * into v_config
  from public.payment_provider_config
  where provider = 'ccbill'
  for share;

  if not found or not v_config.enabled then
    raise exception 'Paiement CCBill pas encore activé'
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

  -- Une seule session pendante récente par membre évite les liens
  -- concurrents; les anciennes sessions sont expirées proprement.
  update public.payment_checkout_sessions
  set status = 'expired', updated_at = now()
  where member_id = p_member_id
    and provider = 'ccbill'
    and status = 'pending'
    and expires_at <= now();

  select * into v_session
  from public.payment_checkout_sessions
  where member_id = p_member_id
    and provider = 'ccbill'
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
    p_member_id, 'ccbill', v_config.price_cents,
    v_config.currency, v_config.period_days
  )
  returning * into v_session;

  return query select
    v_session.id, v_session.price_cents, v_session.currency,
    v_session.period_days, v_session.expires_at;
end;
$$;

revoke all on function public.create_ccbill_checkout_session(uuid)
  from public, anon, authenticated;
grant execute on function public.create_ccbill_checkout_session(uuid)
  to service_role;

-- Application transactionnelle d'un événement déjà authentifié et
-- normalisé par l'Edge Function. Cette fonction n'est jamais exposée
-- au navigateur. Elle revérifie néanmoins prix, devise, session,
-- membre et abonnement avant de modifier l'accès Premium.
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
  v_config public.payment_provider_config%rowtype;
  v_event public.payment_webhook_events%rowtype;
  v_checkout public.payment_checkout_sessions%rowtype;
  v_payment public.payment_subscriptions%rowtype;
  v_entitlement public.member_subscriptions%rowtype;
  v_member_id uuid;
  v_pseudo text;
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
  if p_event_key is null or length(trim(p_event_key)) < 8 then
    raise exception 'Clé d’événement CCBill invalide' using errcode = '22023';
  end if;
  if p_payload_hash is null or p_payload_hash !~ '^[0-9a-f]{64}$' then
    raise exception 'Empreinte de payload CCBill invalide' using errcode = '22023';
  end if;
  if p_event_type not in (
    'NewSaleSuccess', 'NewSaleFailure', 'RenewalSuccess',
    'RenewalFailure', 'Cancellation', 'Expiration',
    'Refund', 'Chargeback', 'Void', 'Return'
  ) then
    raise exception 'Type d’événement CCBill non pris en charge'
      using errcode = '22023';
  end if;

  select * into v_config
  from public.payment_provider_config
  where provider = 'ccbill'
  for share;
  if not found or not v_config.enabled then
    raise exception 'Paiement CCBill pas encore activé'
      using errcode = '55000';
  end if;

  -- Idempotence d'abord : un renvoi exact ne réapplique rien.
  insert into public.payment_webhook_events (
    provider, event_key, event_type, provider_subscription_id,
    provider_transaction_id, checkout_session_id, payload_hash,
    processing_status, event_at
  ) values (
    'ccbill', trim(p_event_key), p_event_type,
    nullif(trim(coalesce(p_provider_subscription_id, '')), ''),
    nullif(trim(coalesce(p_provider_transaction_id, '')), ''),
    p_checkout_session_id, p_payload_hash, 'received', v_event_at
  )
  on conflict (provider, event_key) do nothing
  returning * into v_event;

  if not found then
    select * into v_event
    from public.payment_webhook_events
    where provider = 'ccbill' and event_key = trim(p_event_key);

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
      and provider = 'ccbill'
    for update;
    if found then
      v_member_id := v_checkout.member_id;
    end if;
  end if;

  if nullif(trim(coalesce(p_provider_subscription_id, '')), '') is not null then
    select * into v_payment
    from public.payment_subscriptions
    where provider = 'ccbill'
      and provider_subscription_id = trim(p_provider_subscription_id)
    for update;
    if found then
      if v_member_id is not null and v_member_id <> v_payment.member_id then
        update public.payment_webhook_events
        set processing_status = 'rejected',
            processing_detail = 'Session et abonnement CCBill de membres différents',
            processed_at = now()
        where id = v_event.id;
        return query select
          'rejected'::text, v_member_id, v_payment.status,
          v_payment.current_period_end,
          'Session et abonnement CCBill de membres différents.'::text;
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
      'Membre introuvable depuis la session ou l’abonnement CCBill.'::text;
    return;
  end if;

  select profile.pseudo into v_pseudo
  from public.member_profiles as profile
  where profile.id = v_member_id;

  -- Les événements qui accordent ou renouvellent l'accès doivent
  -- correspondre exactement au prix et à la devise configurés.
  if p_event_type in ('NewSaleSuccess', 'RenewalSuccess') then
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

  if p_event_type = 'NewSaleSuccess'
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

  if p_event_type <> 'NewSaleSuccess' and v_payment.id is null then
    update public.payment_webhook_events
    set member_id = v_member_id,
        processing_status = 'ignored',
        processing_detail = 'Événement sans abonnement CCBill connu',
        processed_at = now()
    where id = v_event.id;
    return query select
      'ignored'::text, v_member_id, 'free'::text,
      null::timestamptz,
      'Événement sans abonnement CCBill connu.'::text;
    return;
  end if;

  select * into v_entitlement
  from public.member_subscriptions
  where member_id = v_member_id
  for update;

  v_preserved_end := v_payment.preserved_entitlement_end;
  v_preserved_source := v_payment.preserved_entitlement_source;

  if p_event_type in ('NewSaleSuccess', 'RenewalSuccess') then
    v_period_start := coalesce(p_period_start, v_event_at);
    v_period_end := coalesce(
      p_period_end,
      v_event_at + make_interval(days => v_config.period_days)
    );
    if v_payment.current_period_end is not null
       and v_payment.current_period_end > v_period_end
       and p_event_type = 'RenewalSuccess' then
      v_period_end := v_payment.current_period_end;
    end if;

    -- Préserve un accès manuel/récompense plus long déjà présent.
    if v_entitlement.member_id is not null
       and v_entitlement.source in ('manual', 'payment_provider')
       and v_entitlement.current_period_end is not null
       and v_entitlement.current_period_end > v_period_end then
      v_preserved_end := greatest(
        coalesce(v_preserved_end, v_entitlement.current_period_end),
        v_entitlement.current_period_end
      );
      v_preserved_source := v_entitlement.source;
    end if;

    insert into public.payment_subscriptions (
      member_id, provider, provider_subscription_id,
      checkout_session_id, status, price_cents, currency, period_days,
      current_period_start, current_period_end, cancel_at_period_end,
      cancelled_at, last_event_at, preserved_entitlement_end,
      preserved_entitlement_source, updated_at
    ) values (
      v_member_id, 'ccbill', trim(p_provider_subscription_id),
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
      preserved_entitlement_end = excluded.preserved_entitlement_end,
      preserved_entitlement_source = excluded.preserved_entitlement_source,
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
      when p_event_type = 'NewSaleSuccess'
        then 'Premium CCBill activé après confirmation serveur.'
      else 'Premium CCBill renouvelé après confirmation serveur.'
    end;
    v_transaction_type := case
      when p_event_type = 'NewSaleSuccess' then 'sale' else 'renewal'
    end;
    v_transaction_status := 'succeeded';

  elsif p_event_type = 'NewSaleFailure' then
    if v_checkout.id is not null and v_checkout.status = 'pending' then
      update public.payment_checkout_sessions
      set status = 'failed', updated_at = now()
      where id = v_checkout.id;
    end if;
    v_status := coalesce(v_payment.status, 'free');
    v_period_end := v_payment.current_period_end;
    v_detail := 'Paiement CCBill refusé; aucun accès Premium accordé.';
    v_transaction_type := 'sale';
    v_transaction_status := 'failed';

  elsif p_event_type = 'RenewalFailure' then
    update public.payment_subscriptions
    set status = 'past_due',
        last_event_at = greatest(coalesce(last_event_at, v_event_at), v_event_at),
        updated_at = now()
    where id = v_payment.id
    returning * into v_payment;
    v_status := 'past_due';
    v_period_end := v_payment.current_period_end;
    v_detail := 'Renouvellement CCBill en échec; accès conservé seulement jusqu’à la fin déjà payée.';
    v_transaction_type := 'renewal_failure';
    v_transaction_status := 'failed';

  elsif p_event_type = 'Cancellation' then
    update public.payment_subscriptions
    set status = 'cancelled',
        cancel_at_period_end = true,
        cancelled_at = coalesce(cancelled_at, v_event_at),
        last_event_at = greatest(coalesce(last_event_at, v_event_at), v_event_at),
        updated_at = now()
    where id = v_payment.id
    returning * into v_payment;
    v_status := 'cancelled';
    v_period_end := v_payment.current_period_end;
    v_detail := 'Renouvellement CCBill annulé; Premium conservé jusqu’à la fin de la période payée.';
    v_transaction_type := null;
    v_transaction_status := null;

  elsif p_event_type = 'Expiration' then
    update public.payment_subscriptions
    set status = 'expired',
        cancel_at_period_end = false,
        current_period_end = least(
          coalesce(current_period_end, v_event_at), v_event_at
        ),
        last_event_at = greatest(coalesce(last_event_at, v_event_at), v_event_at),
        updated_at = now()
    where id = v_payment.id
    returning * into v_payment;
    v_status := 'expired';
    v_period_end := v_payment.current_period_end;
    v_detail := 'Abonnement CCBill expiré.';
    v_transaction_type := null;
    v_transaction_status := null;

  elsif p_event_type in ('Refund', 'Chargeback', 'Void', 'Return') then
    v_status := case p_event_type
      when 'Refund' then 'refunded'
      when 'Chargeback' then 'chargeback'
      when 'Void' then 'voided'
      else 'returned'
    end;
    v_transaction_type := case p_event_type
      when 'Refund' then 'refund'
      when 'Chargeback' then 'chargeback'
      when 'Void' then 'void'
      else 'return'
    end;
    v_transaction_status := v_status;

    -- Un remboursement partiel est journalisé sans retirer l'accès.
    -- Remboursement complet, chargeback, void et return retirent
    -- immédiatement la portion payée, sans toucher un accès préservé.
    if p_event_type = 'Refund'
       and p_amount_cents is not null
       and p_amount_cents < v_config.price_cents then
      v_status := v_payment.status;
      v_period_end := v_payment.current_period_end;
      v_detail := 'Remboursement CCBill partiel journalisé; accès Premium inchangé.';
      update public.payment_subscriptions
      set last_event_at = greatest(coalesce(last_event_at, v_event_at), v_event_at),
          updated_at = now()
      where id = v_payment.id
      returning * into v_payment;
    else
      update public.payment_subscriptions
      set status = v_status,
          cancel_at_period_end = false,
          current_period_end = least(
            coalesce(current_period_end, v_event_at), v_event_at
          ),
          last_event_at = greatest(coalesce(last_event_at, v_event_at), v_event_at),
          updated_at = now()
      where id = v_payment.id
      returning * into v_payment;
      v_period_end := v_payment.current_period_end;
      v_detail := case p_event_type
        when 'Refund' then 'Remboursement CCBill complet; accès payé retiré immédiatement.'
        when 'Chargeback' then 'Chargeback CCBill; accès payé retiré immédiatement et dossier à vérifier.'
        when 'Void' then 'Transaction CCBill annulée (void); accès payé retiré immédiatement.'
        else 'Paiement CCBill retourné; accès payé retiré immédiatement.'
      end;
    end if;
  end if;

  if v_transaction_type is not null then
    insert into public.payment_transactions (
      member_id, payment_subscription_id, checkout_session_id, provider,
      provider_transaction_id, provider_subscription_id,
      transaction_type, status, amount_cents, currency, occurred_at
    ) values (
      v_member_id, v_payment.id, v_checkout.id, 'ccbill',
      nullif(trim(coalesce(p_provider_transaction_id, '')), ''),
      nullif(trim(coalesce(p_provider_subscription_id, '')), ''),
      v_transaction_type, v_transaction_status, p_amount_cents,
      upper(nullif(trim(coalesce(p_currency, '')), '')), v_event_at
    )
    on conflict (provider, provider_transaction_id, transaction_type)
      where provider_transaction_id is not null
    do nothing;
  end if;

  -- Projection d'accès : la fin la plus longue entre la période payée
  -- encore valide et un accès manuel/récompense préservé gagne.
  if v_payment.id is not null then
    v_preserved_end := v_payment.preserved_entitlement_end;
    v_preserved_source := v_payment.preserved_entitlement_source;

    if v_payment.status in ('active', 'cancelled', 'past_due')
       and v_payment.current_period_end is not null
       and v_payment.current_period_end > now()
       and (
         v_preserved_end is null
         or v_payment.current_period_end >= v_preserved_end
       ) then
      insert into public.member_subscriptions (
        member_id, plan, status, price_cents, currency, starts_at,
        current_period_end, cancel_at_period_end, source,
        provider_customer_id, provider_subscription_id, updated_at
      ) values (
        v_member_id, 'premium',
        case when v_payment.status = 'cancelled' then 'cancelled' else 'active' end,
        v_config.price_cents, v_config.currency,
        coalesce(v_payment.current_period_start, v_event_at),
        v_payment.current_period_end,
        v_payment.cancel_at_period_end, 'ccbill', null,
        v_payment.provider_subscription_id, now()
      )
      on conflict (member_id) do update set
        plan = 'premium',
        status = excluded.status,
        price_cents = excluded.price_cents,
        currency = excluded.currency,
        starts_at = excluded.starts_at,
        current_period_end = excluded.current_period_end,
        cancel_at_period_end = excluded.cancel_at_period_end,
        source = 'ccbill',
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
          and v_entitlement.source = 'ccbill' then
      update public.member_subscriptions
      set status = case
            when v_payment.status = 'past_due' then 'past_due'
            else 'expired'
          end,
          current_period_end = least(
            coalesce(current_period_end, now()), now()
          ),
          cancel_at_period_end = false,
          updated_at = now()
      where member_id = v_member_id;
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
    'Paiement CCBill : ' || p_event_type,
    'profile',
    v_member_id,
    coalesce(v_pseudo, ''),
    v_detail
  );

  return query select
    'processed'::text, v_member_id, v_status, v_period_end, v_detail;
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

-- Vue Admin sans courriel ni donnée de carte.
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
    where e.provider = 'ccbill'
      and e.provider_subscription_id = payment.provider_subscription_id
    order by e.received_at desc
    limit 1
  ) as event on true
  order by payment.updated_at desc
  limit least(greatest(coalesce(p_limit, 100), 1), 200);
end;
$$;

revoke all on function public.admin_list_ccbill_payments(integer)
  from public, anon;
grant execute on function public.admin_list_ccbill_payments(integer)
  to authenticated;

-- Étend l'état membre avec la configuration désactivée et l'état CCBill.
-- Les anciens champs sont conservés pour ne pas casser l'interface.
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
  provider_current_period_end timestamptz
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
    coalesce(subscription.price_cents, config.price_cents, 1499),
    coalesce(subscription.currency, config.currency),
    subscription.starts_at,
    subscription.current_period_end,
    coalesce(subscription.cancel_at_period_end, false),
    coalesce(subscription.source, 'manual'),
    profile.status,
    'ccbill'::text,
    coalesce(config.enabled, false),
    payment.status,
    payment.current_period_end
  from public.member_profiles as profile
  left join public.member_subscriptions as subscription
    on subscription.member_id = profile.id
  left join public.payment_provider_config as config
    on config.provider = 'ccbill'
  left join lateral (
    select p.status, p.current_period_end
    from public.payment_subscriptions as p
    where p.member_id = profile.id
      and p.provider = 'ccbill'
    order by p.updated_at desc
    limit 1
  ) as payment on true
  where profile.id = v_user_id;

  if not found then
    return query select
      'free'::text, 'free'::text, false, 1499, 'CAD'::text,
      null::timestamptz, null::timestamptz, false, 'manual'::text,
      null::text, 'ccbill'::text, false, null::text, null::timestamptz;
  end if;
end;
$$;

revoke all on function public.my_subscription() from public, anon;
grant execute on function public.my_subscription() to authenticated;

select 'DomVibe CCBill prepare paiement desactive' as resultat;
