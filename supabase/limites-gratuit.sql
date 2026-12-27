-- Envies secrètes — Limites médias des membres gratuits
-- À exécuter une fois dans le SQL Editor du projet Supabase Envies-secretes,
-- après phase1.sql, phase2.sql, phase3.sql, phase4.sql et phase5.sql.
-- Script idempotent : il peut être relancé sans danger.
--
-- Limites finales :
--   Gratuit : 1 photo publique, 3 photos privées, 3 vidéos privées.
--   Premium : 12 photos publiques, 12 photos privées, 6 vidéos privées.
--
-- Ce script remplace seulement la fonction can_upload_member_media(), déjà
-- utilisée par les policies d'insertion de public.member_media et du bucket
-- privé member-media. Il ne supprime aucun média existant : un membre
-- gratuit déjà au-dessus de la nouvelle limite garde ses photos et vidéos,
-- mais ne peut plus en ajouter avant de repasser sous la limite ou de
-- devenir Premium. La suppression par le propriétaire et la modération par
-- l'équipe ne passent pas par cette fonction et restent inchangées.
-- Les nouvelles photos et vidéos restent toujours en attente de modération
-- (status = 'pending', imposé par la policy d'insertion existante).

create or replace function public.can_upload_member_media(p_storage_path text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select auth.uid() is not null
    and exists (
      select 1 from public.member_profiles as me where me.id = auth.uid()
    )
    and (
      (
        p_storage_path ~ (
          '^' || auth.uid()::text || '/(public|private)/[0-9a-fA-F-]{36}\.jpg$'
        )
        and (
          select count(*)
          from public.member_media as media
          where media.owner_id = auth.uid()
            and media.media_type = 'photo'
            and media.visibility = split_part(p_storage_path, '/', 2)
        ) < case
          when public.is_premium_member(auth.uid()) then 12
          when split_part(p_storage_path, '/', 2) = 'public' then 1
          else 3
        end
      )
      or (
        p_storage_path ~ (
          '^' || auth.uid()::text || '/private/[0-9a-fA-F-]{36}\.(mp4|webm|mov)$'
        )
        and (
          select count(*)
          from public.member_media as media
          where media.owner_id = auth.uid()
            and media.media_type = 'video'
            and media.visibility = 'private'
        ) < case when public.is_premium_member(auth.uid()) then 6 else 3 end
      )
    );
$$;

revoke all on function public.can_upload_member_media(text) from public, anon;
grant execute on function public.can_upload_member_media(text) to authenticated;

select 'Envies secretes limites gratuit pretes' as resultat;
