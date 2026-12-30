-- DomVibe / Envies secrètes — Correction : contraintes nommées de position précise
-- À exécuter dans une NOUVELLE requête du SQL Editor du projet
-- Supabase Envies-secretes, après distance-exacte.sql.
--
-- Pourquoi : la vérification du 2026-12-29 (124 lignes) affichait
-- « ❌ MANQUANT » pour Latitude précise bornée, Longitude précise bornée
-- et Précision GPS bornée. Les bornes existaient déjà dans
-- distance-exacte.sql, mais comme contraintes de colonne sans nom, et le
-- motif de recherche de verification.sql ne tolérait pas les parenthèses
-- que PostgreSQL ajoute autour des constantes numeric
-- (ex. precise_lat >= ('-90'::numeric)). Faux positif de vérification.
--
-- Cette correction ajoute des contraintes NOMMÉES explicites, faciles à
-- vérifier. Elle est autonome et idempotente : relançable sans danger.
-- Les données existantes respectent déjà ces bornes (contraintes sans nom
-- d'origine), donc l'ajout ne peut pas échouer sur les données.
-- Aucune coordonnée, aucun courriel n'est lu ni retourné.

do $$
begin
  if to_regclass('public.member_precise_locations') is null then
    raise exception 'Table member_precise_locations introuvable : exécuter d''abord distance-exacte.sql';
  end if;

  if not exists (
    select 1 from pg_catalog.pg_constraint
    where conrelid = 'public.member_precise_locations'::regclass
      and conname = 'member_precise_locations_precise_lat_range'
  ) then
    alter table public.member_precise_locations
      add constraint member_precise_locations_precise_lat_range
      check (precise_lat is null or precise_lat between -90 and 90);
  end if;

  if not exists (
    select 1 from pg_catalog.pg_constraint
    where conrelid = 'public.member_precise_locations'::regclass
      and conname = 'member_precise_locations_precise_lng_range'
  ) then
    alter table public.member_precise_locations
      add constraint member_precise_locations_precise_lng_range
      check (precise_lng is null or precise_lng between -180 and 180);
  end if;

  if not exists (
    select 1 from pg_catalog.pg_constraint
    where conrelid = 'public.member_precise_locations'::regclass
      and conname = 'member_precise_locations_accuracy_m_range'
  ) then
    alter table public.member_precise_locations
      add constraint member_precise_locations_accuracy_m_range
      check (accuracy_m is null or accuracy_m between 0 and 1000);
  end if;
end
$$;

-- Confirmation lisible : les 3 contraintes nommées et leur définition.
select conname as contrainte, pg_get_constraintdef(oid) as definition
from pg_catalog.pg_constraint
where conrelid = 'public.member_precise_locations'::regclass
  and conname in (
    'member_precise_locations_precise_lat_range',
    'member_precise_locations_precise_lng_range',
    'member_precise_locations_accuracy_m_range'
  )
order by conname;

select 'DomVibe correction contraintes position precise prete' as resultat;
