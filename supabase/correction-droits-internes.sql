-- Envies secrètes — Correction des droits des fonctions internes
-- À exécuter dans une nouvelle requête du SQL Editor du projet
-- Envies-secretes, après les phases 1 à 6, puis relancer verification.sql.
--
-- La vérification du 2026-12-27 a montré que les deux fonctions de
-- protection utilisées par les triggers gardaient le droit d'exécution
-- PUBLIC accordé par défaut à la création d'une fonction PostgreSQL.
-- Elles ne sont pas des RPC du navigateur : on retire donc ce droit à
-- public, anon et authenticated. Les triggers continuent de les appeler
-- normalement lors des mises à jour des profils et des médias.
--
-- current_member_role() est différente : les policies RLS l'appellent
-- pour un membre connecté. On retire seulement public et anon, puis on
-- conserve explicitement le droit pour authenticated.
--
-- Script idempotent : il peut être relancé sans danger.

revoke all on function public.protect_member_profile()
  from public, anon, authenticated;
revoke all on function public.protect_member_media()
  from public, anon, authenticated;

revoke all on function public.current_member_role()
  from public, anon;
grant execute on function public.current_member_role()
  to authenticated;

select 'Envies secretes correction droits internes prete' as resultat;
