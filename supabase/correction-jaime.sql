-- Envies secrètes — Correction J’aime / Passer
-- À exécuter une fois dans une NOUVELLE requête du SQL Editor du projet
-- Supabase Envies-secretes, après phase5.sql. Script idempotent.
--
-- Cause corrigée : swipe_profile retourne RETURNS TABLE (matched, target_id).
-- En PL/pgSQL, target_id est donc aussi une variable de sortie. L’ancien
-- INSERT ... ON CONFLICT sur swiper_id et target_id rendait target_id ambigu
-- (erreur 42702 : column reference "target_id" is ambiguous), donc J’aime
-- et Passer échouaient même avec deux profils approuvés et Premium actif.
-- Cette version fait un UPDATE qualifié, puis un INSERT si aucune ligne
-- n’existe, sous les mêmes verrous consultatifs que la phase 5.
-- Aucun mot de passe, aucune clé secrète et aucune donnée de membre ici.

-- J’aime : gratuit 20 par 24 heures, Premium illimité. Passer illimité.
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
  if p_action not in ('pass', 'like') then
    raise exception 'Action invalide' using errcode = '22023';
  end if;

  v_low_id := least(v_user_id, p_target_id);
  v_high_id := greatest(v_user_id, p_target_id);

  perform pg_advisory_xact_lock(
    hashtextextended(v_low_id::text || ':' || v_high_id::text, 0)
  );
  -- Sérialise aussi le compteur de J’aime du membre gratuit.
  perform pg_advisory_xact_lock(
    hashtextextended('likes:' || v_user_id::text, 0)
  );

  if not exists (
    select 1 from public.member_profiles as me
    where me.id = v_user_id and me.status = 'approved'
  ) then
    raise exception 'Ton profil doit être approuvé' using errcode = '42501';
  end if;
  if not exists (
    select 1 from public.member_profiles as target
    where target.id = p_target_id and target.status = 'approved'
  ) then
    raise exception 'Ce profil n’est pas disponible' using errcode = '42501';
  end if;
  if exists (
    select 1 from public.member_blocks as block_row
    where (block_row.blocker_id = v_user_id and block_row.blocked_id = p_target_id)
       or (block_row.blocker_id = p_target_id and block_row.blocked_id = v_user_id)
  ) then
    raise exception 'Ce profil n’est pas disponible' using errcode = '42501';
  end if;

  select swipe.action into v_existing_action
  from public.member_swipes as swipe
  where swipe.swiper_id = v_user_id and swipe.target_id = p_target_id;

  if p_action = 'like'
     and coalesce(v_existing_action, '') <> 'like'
     and not public.is_premium_member(v_user_id)
     and (
       select count(*)
       from public.member_swipes as recent
       where recent.swiper_id = v_user_id
         and recent.action = 'like'
         and recent.updated_at > now() - interval '24 hours'
     ) >= 20 then
    raise exception 'Limite gratuite atteinte : 20 J’aime par 24 heures. Premium donne des J’aime illimités.'
      using errcode = '54000';
  end if;

  -- Ne pas utiliser ON CONFLICT sur swiper_id et target_id ici : target_id est
  -- aussi une colonne de sortie de RETURNS TABLE, ce qui rend la référence
  -- ambiguë en PL/pgSQL (erreur 42702 au premier J’aime/Passer).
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
    select 1 from public.member_swipes as reciprocal
    where reciprocal.swiper_id = p_target_id
      and reciprocal.target_id = v_user_id
      and reciprocal.action = 'like'
  ) into v_reciprocal_like;

  if v_reciprocal_like then
    insert into public.member_matches (user_low_id, user_high_id)
    values (v_low_id, v_high_id)
    on conflict (user_low_id, user_high_id) do nothing;
  end if;

  select exists (
    select 1 from public.member_matches as match_row
    where match_row.user_low_id = v_low_id
      and match_row.user_high_id = v_high_id
  ) into v_matched;

  return query select v_matched, p_target_id;
end;
$$;

revoke all on function public.swipe_profile(uuid, text) from public, anon;
grant execute on function public.swipe_profile(uuid, text) to authenticated;

select 'Envies secretes correction Jaime prete' as resultat;
