-- Envies secrètes — Signalement escorte / prostitution
-- À exécuter une fois dans le SQL Editor du projet Supabase Envies-secretes,
-- après phase3.sql (et après les autres phases déjà installées).
-- Script idempotent : il peut être relancé sans danger.
--
-- Ajoute la vraie raison de signalement « prostitution-escorte » utilisée par
-- le bouton « 🚨 Signaler escorte / prostitution ». Toutes les protections
-- existantes sont conservées : membre approuvé seulement, anti-auto-
-- signalement, un seul signalement ouvert par raison, limite de
-- 5 signalements par 24 heures, détail de 500 caractères maximum,
-- confidentialité et aucun accès direct à la table depuis le navigateur.
-- Aucune détection automatique : la modération traite le signalement.

alter table public.member_reports enable row level security;
revoke all on public.member_reports from public, anon, authenticated;

-- Met à jour la contrainte des raisons, quel que soit son ancien nom.
do $$
declare
  v_constraint record;
begin
  for v_constraint in
    select conname
    from pg_constraint
    where conrelid = 'public.member_reports'::regclass
      and contype = 'c'
      and pg_get_constraintdef(oid) like '%faux-profil%'
  loop
    execute format(
      'alter table public.member_reports drop constraint %I',
      v_constraint.conname
    );
  end loop;
end;
$$;

alter table public.member_reports
  add constraint member_reports_reason_check check (reason in (
    'faux-profil',
    'harcelement',
    'media-interdit',
    'mineur-soupconne',
    'prostitution-escorte',
    'spam-arnaque',
    'autre'
  ));

create or replace function public.report_member(
  p_target_id uuid,
  p_reason text,
  p_detail text default ''
)
returns table (report_id uuid, report_status text)
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_reporter_id uuid := auth.uid();
  v_existing public.member_reports%rowtype;
  v_report public.member_reports%rowtype;
begin
  if v_reporter_id is null then
    raise exception 'Connexion requise' using errcode = '42501';
  end if;
  if p_target_id is null or p_target_id = v_reporter_id then
    raise exception 'Tu ne peux pas te signaler toi-même' using errcode = '22023';
  end if;
  if p_reason not in (
    'faux-profil', 'harcelement', 'media-interdit',
    'mineur-soupconne', 'prostitution-escorte',
    'spam-arnaque', 'autre'
  ) then
    raise exception 'Choisis une raison de signalement' using errcode = '22023';
  end if;
  if char_length(coalesce(p_detail, '')) > 500 then
    raise exception 'Le détail est trop long (500 caractères maximum)'
      using errcode = '22023';
  end if;
  if not exists (
    select 1 from public.member_profiles
    where id = v_reporter_id and status = 'approved'
  ) then
    raise exception 'Ton profil doit être approuvé pour signaler un membre'
      using errcode = '42501';
  end if;
  if not exists (
    select 1 from public.member_profiles where id = p_target_id
  ) then
    raise exception 'Profil introuvable' using errcode = '22023';
  end if;

  -- Même signalement déjà ouvert : on le retourne sans créer de doublon.
  select * into v_existing
  from public.member_reports
  where reporter_id = v_reporter_id
    and reported_id = p_target_id
    and reason = p_reason
    and status = 'open'
  limit 1;
  if found then
    return query select v_existing.id, v_existing.status;
    return;
  end if;

  -- Anti-spam raisonnable : 5 signalements par 24 heures.
  if (
    select count(*) from public.member_reports
    where reporter_id = v_reporter_id
      and created_at > now() - interval '24 hours'
  ) >= 5 then
    raise exception 'Tu as envoyé plusieurs signalements récemment. Réessaie plus tard.'
      using errcode = '54000';
  end if;

  insert into public.member_reports (reporter_id, reported_id, reason, detail)
  values (v_reporter_id, p_target_id, p_reason, trim(coalesce(p_detail, '')))
  returning * into v_report;

  return query select v_report.id, v_report.status;
end;
$$;

revoke all on function public.report_member(uuid, text, text) from public, anon;
grant execute on function public.report_member(uuid, text, text) to authenticated;

select 'Envies secretes signalement escorte pret' as resultat;
