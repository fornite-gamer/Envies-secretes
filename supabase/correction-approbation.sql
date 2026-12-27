-- Envies secrètes — Correction approbation des profils
-- À exécuter une fois dans le SQL Editor du projet Supabase Envies-secretes,
-- sur l'installation déjà en place (après phase3.sql et
-- signalement-escorte.sql). Script idempotent : il peut être relancé
-- sans danger. Aucun secret dans ce script.
--
-- Corrige le bug qui empêchait l'approbation d'un profil dans Admin
-- (« Une erreur est arrivée ») : dans admin_set_profile_status, la colonne
-- profile_id de member_auto_mutes entrait en conflit avec le paramètre de
-- sortie du même nom (ambiguïté PL/pgSQL). Les colonnes sont maintenant
-- qualifiées avec un alias (mute.profile_id). Même correction dans
-- admin_review_report pour la colonne status lors du rejet d'un
-- signalement escorte avec réactivation.
-- Protections et droits inchangés : équipe seulement, revérifiés côté
-- serveur, journal de modération, aucun accès direct aux tables.

create or replace function public.admin_set_profile_status(
  p_profile_id uuid,
  p_status text,
  p_note text default ''
)
returns table (profile_id uuid, status text)
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor_role text := public.require_team_role();
  v_target public.member_profiles%rowtype;
  v_action text;
begin
  if p_status not in ('approved', 'rejected', 'suspended') then
    raise exception 'Statut demandé inconnu' using errcode = '22023';
  end if;

  select * into v_target
  from public.member_profiles
  where id = p_profile_id
  for update;
  if not found then
    raise exception 'Profil introuvable' using errcode = '22023';
  end if;

  if v_target.id = auth.uid() and p_status in ('rejected', 'suspended') then
    raise exception 'Tu ne peux pas te refuser ou te suspendre toi-même'
      using errcode = '42501';
  end if;
  if v_actor_role = 'moderator' and v_target.role in ('admin', 'moderator') then
    raise exception 'Un modérateur ne peut pas modérer un administrateur ou un autre modérateur'
      using errcode = '42501';
  end if;
  if p_status = 'suspended'
     and v_target.role = 'admin'
     and v_target.status = 'approved'
     and (
       select count(*) from public.member_profiles as admin_profile
       where admin_profile.role = 'admin' and admin_profile.status = 'approved'
     ) <= 1 then
    raise exception 'Impossible de suspendre le dernier administrateur approuvé'
      using errcode = '42501';
  end if;

  if v_target.status = p_status then
    -- Une décision manuelle de l'équipe remplace la sourdine automatique :
    -- le rejet ultérieur d'un signalement ne réactivera pas ce profil.
    delete from public.member_auto_mutes as mute where mute.profile_id = v_target.id;
    return query select v_target.id, v_target.status;
    return;
  end if;

  perform set_config('envies.admin_rpc', '1', true);
  update public.member_profiles
  set status = p_status
  where id = v_target.id
  returning * into v_target;
  delete from public.member_auto_mutes as mute where mute.profile_id = v_target.id;

  v_action := case p_status
    when 'approved' then 'profil approuvé'
    when 'rejected' then 'profil refusé'
    when 'suspended' then 'profil suspendu'
  end;
  perform public.write_moderation_log(
    v_actor_role, v_action, 'profile', v_target.id, v_target.pseudo,
    coalesce(p_note, '')
  );

  return query select v_target.id, v_target.status;
end;
$$;

drop function if exists public.admin_review_report(uuid, text, text);
create function public.admin_review_report(
  p_report_id uuid,
  p_action text,
  p_note text default ''
)
returns table (
  report_id uuid,
  status text,
  profile_status text,
  profile_reactivated boolean
)
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor_role text := public.require_team_role();
  v_report public.member_reports%rowtype;
  v_reported public.member_profiles%rowtype;
  v_new_status text;
  v_log_action text;
  v_auto_muted boolean := false;
  v_other_open_escorte bigint := 0;
  v_reactivated boolean := false;
begin
  if p_action not in ('resolved', 'dismissed', 'suspend') then
    raise exception 'Action de signalement inconnue' using errcode = '22023';
  end if;

  select * into v_report
  from public.member_reports
  where id = p_report_id
  for update;
  if not found then
    raise exception 'Signalement introuvable' using errcode = '22023';
  end if;
  if v_report.status <> 'open' then
    raise exception 'Ce signalement a déjà été traité' using errcode = '22023';
  end if;

  select * into v_reported
  from public.member_profiles
  where id = v_report.reported_id
  for update;
  if not found then
    raise exception 'Membre signalé introuvable' using errcode = '22023';
  end if;

  select exists (
    select 1 from public.member_auto_mutes as mute
    where mute.profile_id = v_reported.id
  ) into v_auto_muted;

  if p_action = 'suspend' then
    if v_reported.id = auth.uid() then
      raise exception 'Tu ne peux pas te suspendre toi-même'
        using errcode = '42501';
    end if;
    if v_actor_role = 'moderator' and v_reported.role in ('admin', 'moderator') then
      raise exception 'Un modérateur ne peut pas suspendre un administrateur ou un autre modérateur'
        using errcode = '42501';
    end if;
    if v_reported.role = 'admin'
       and v_reported.status = 'approved'
       and (
         select count(*) from public.member_profiles as admin_profile
         where admin_profile.role = 'admin' and admin_profile.status = 'approved'
       ) <= 1 then
      raise exception 'Impossible de suspendre le dernier administrateur approuvé'
        using errcode = '42501';
    end if;

    perform set_config('envies.admin_rpc', '1', true);
    update public.member_profiles
    set status = 'suspended'
    where id = v_reported.id
    returning * into v_reported;
    delete from public.member_auto_mutes as mute where mute.profile_id = v_reported.id;
    perform public.write_moderation_log(
      v_actor_role,
      case when v_report.reason = 'prostitution-escorte'
        then 'exclusion confirmée après signalement escorte'
        else 'profil suspendu après signalement' end,
      'profile', v_reported.id, v_reported.pseudo, coalesce(p_note, '')
    );
    v_new_status := 'resolved';
    v_log_action := case when v_report.reason = 'prostitution-escorte'
      then 'signalement escorte traité avec exclusion'
      else 'signalement traité avec suspension' end;
  elsif p_action = 'resolved' then
    -- Marquer traité un signalement escorte qui a mis le profil en sourdine
    -- confirme l'exclusion : le profil reste suspendu.
    if v_report.reason = 'prostitution-escorte' and v_auto_muted then
      perform set_config('envies.admin_rpc', '1', true);
      update public.member_profiles
      set status = 'suspended'
      where id = v_reported.id
      returning * into v_reported;
      delete from public.member_auto_mutes as mute where mute.profile_id = v_reported.id;
      perform public.write_moderation_log(
        v_actor_role, 'exclusion confirmée après signalement escorte',
        'profile', v_reported.id, v_reported.pseudo, coalesce(p_note, '')
      );
      v_log_action := 'signalement escorte traité avec exclusion';
    else
      v_log_action := 'signalement marqué traité';
    end if;
    v_new_status := 'resolved';
  else
    v_new_status := 'dismissed';
    v_log_action := 'signalement rejeté';
    if v_report.reason = 'prostitution-escorte' and v_auto_muted then
      select count(*) into v_other_open_escorte
      from public.member_reports as other_report
      where other_report.reported_id = v_reported.id
        and other_report.reason = 'prostitution-escorte'
        and other_report.status = 'open'
        and other_report.id <> v_report.id;
      if v_other_open_escorte = 0
         and v_reported.role = 'member'
         and v_reported.status = 'suspended' then
        perform set_config('envies.admin_rpc', '1', true);
        update public.member_profiles
        set status = 'approved'
        where id = v_reported.id
        returning * into v_reported;
        delete from public.member_auto_mutes as mute where mute.profile_id = v_reported.id;
        v_reactivated := true;
        perform public.write_moderation_log(
          v_actor_role, 'profil réactivé après rejet du signalement escorte',
          'profile', v_reported.id, v_reported.pseudo, coalesce(p_note, '')
        );
        v_log_action := 'signalement escorte rejeté et profil réactivé';
      elsif v_other_open_escorte > 0 then
        v_log_action := 'signalement escorte rejeté, profil encore en sourdine';
      else
        delete from public.member_auto_mutes as mute where mute.profile_id = v_reported.id;
      end if;
    end if;
  end if;

  update public.member_reports
  set status = v_new_status,
      reviewed_by = auth.uid(),
      reviewed_at = now(),
      updated_at = now()
  where id = v_report.id
  returning * into v_report;

  perform public.write_moderation_log(
    v_actor_role, v_log_action, 'report', v_report.id,
    v_reported.pseudo, coalesce(p_note, '')
  );

  return query select
    v_report.id, v_report.status, v_reported.status, v_reactivated;
end;
$$;

revoke all on function public.admin_set_profile_status(uuid, text, text) from public, anon;
revoke all on function public.admin_review_report(uuid, text, text) from public, anon;

grant execute on function public.admin_set_profile_status(uuid, text, text) to authenticated;
grant execute on function public.admin_review_report(uuid, text, text) to authenticated;

select 'Envies secretes correction approbation prete' as resultat;
