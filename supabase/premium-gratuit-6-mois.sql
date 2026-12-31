-- DomVibe / Envies secrètes — Premium GRATUIT 6 mois pour tous
-- Décision de Sylvain le 2026-12-31 : tous les membres APPROUVÉS ont
-- les avantages Premium gratuitement jusqu'au 2027-06-30 inclus
-- (heure America/Toronto). Aucun paiement, aucune carte.
-- Après cette date, seul un abonnement Premium actif (manuel ou payé)
-- donne les avantages, comme avant. Script idempotent, à exécuter
-- une fois dans une NOUVELLE requête du SQL Editor Supabase.
-- Ne réactive aucun paiement (Verotel/CCBill restent désactivés).

create or replace function public.is_premium_member(p_member_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.member_profiles as profile
    left join public.member_subscriptions as subscription
      on subscription.member_id = profile.id
    where profile.id = p_member_id
      and profile.status = 'approved'
      and (
        now() <= timestamptz '2027-06-30 23:59:59 America/Toronto'
        or (
          subscription.plan = 'premium'
          and subscription.status in ('active', 'cancelled')
          and subscription.starts_at <= now()
          and subscription.current_period_end > now()
        )
      )
  );
$$;

revoke all on function public.is_premium_member(uuid)
  from public, anon, authenticated;

select 'Premium gratuit 6 mois actif jusqu au 30 juin 2027' as resultat;
