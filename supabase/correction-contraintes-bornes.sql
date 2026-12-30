-- DomVibe / Envies secrètes — Correction : contraintes nommées des bornes
-- À exécuter dans une NOUVELLE requête du SQL Editor du projet
-- Supabase Envies-secretes, après distance-exacte.sql et
-- phase12-differenciation-domvibe.sql, puis relancer verification.sql.
--
-- Pourquoi : PostgreSQL développe BETWEEN en >= / <= dans
-- pg_get_constraintdef() et ajoute parenthèses, apostrophes et casts
-- autour des constantes numeric. L'ancienne vérification cherchait
-- littéralement « capacity between 2 and 500 » et des formes trop
-- étroites pour precise_lat / precise_lng / accuracy_m, d'où de faux
-- « ❌ MANQUANT » même quand les bornes existaient.
--
-- Cette correction ajoute, seulement si elles sont absentes, les
-- contraintes NOMMÉES canoniques des quatre bornes. Elle est autonome
-- et idempotente : relançable sans danger. Les bornes équivalentes
-- sans nom existent déjà (distance exacte et phase 12), donc les
-- données respectent déjà ces limites et l'ajout ne peut pas échouer
-- sur les données. Aucune coordonnée, aucune adresse de soirée et
-- aucun courriel ne sont lus ni retournés.

do $$
begin
  if to_regclass('public.member_precise_locations') is null then
    raise exception 'Table member_precise_locations introuvable : exécuter d''abord distance-exacte.sql';
  end if;
  if to_regclass('public.domvibe_events') is null then
    raise exception 'Table domvibe_events introuvable : exécuter d''abord phase12-differenciation-domvibe.sql';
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

  if not exists (
    select 1 from pg_catalog.pg_constraint
    where conrelid = 'public.domvibe_events'::regclass
      and conname = 'domvibe_events_capacity_range'
  ) then
    alter table public.domvibe_events
      add constraint domvibe_events_capacity_range
      check (capacity between 2 and 500);
  end if;
end
$$;

-- Confirmation lisible : les 4 contraintes nommées et leur définition
-- telle que PostgreSQL la restitue (BETWEEN développé en >= / <=).
select c.conrelid::regclass::text as table_name,
       c.conname as contrainte,
       pg_get_constraintdef(c.oid) as definition
from pg_catalog.pg_constraint c
where (c.conrelid = 'public.member_precise_locations'::regclass
       and c.conname in (
         'member_precise_locations_precise_lat_range',
         'member_precise_locations_precise_lng_range',
         'member_precise_locations_accuracy_m_range'
       ))
   or (c.conrelid = 'public.domvibe_events'::regclass
       and c.conname = 'domvibe_events_capacity_range')
order by table_name, contrainte;

select 'DomVibe correction contraintes bornes prete' as resultat;
