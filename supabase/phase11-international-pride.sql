-- Envies secrètes — Phase 11 : international et badge Pride (opt-in)
-- À exécuter dans une NOUVELLE requête du SQL Editor Supabase, après les
-- phases 1 à 10. Idempotent.
-- Résultat attendu : « Envies secretes phase 11 international pride prete »
--
-- Préférences d'affichage seulement : pays (code ISO), ville d'affichage
-- approximative, fuseau horaire, devise d'affichage du prix Premium
-- (conversion indicative côté interface, aucun paiement branché) et badge
-- Pride arc-en-ciel OPT-IN (désactivé par défaut). Le badge ne révèle
-- jamais une orientation masquée : il n'apparaît que si le membre l'active
-- lui-même, et l'orientation reste régie par l'interrupteur existant.
-- Aucun courriel retourné. Aucune conformité mondiale n'est prétendue :
-- les règles par pays restent à valider avant ouverture dans un pays.

create table if not exists public.member_preferences (
  member_id uuid primary key references public.member_profiles(id) on delete cascade,
  country_code text check (country_code is null or country_code ~ '^[A-Z]{2}$'),
  city_display text check (city_display is null or char_length(trim(city_display)) between 2 and 60),
  timezone text check (timezone is null or char_length(timezone) between 3 and 64),
  currency text not null default 'CAD'
    check (currency in ('CAD','USD','EUR','GBP','AUD','JPY','CHF','MXN','BRL','INR','KRW')),
  pride_badge boolean not null default false,
  pride_theme text not null default 'none'
    check (pride_theme in ('none','rainbow','bi','trans','queer')),
  updated_at timestamptz not null default now()
);
alter table public.member_preferences enable row level security;
revoke all on public.member_preferences from public, anon, authenticated;

create or replace function public.phase11_ready()
returns boolean language sql stable security definer set search_path = ''
as $$ select true $$;

create or replace function public.my_preferences()
returns table (
  country_code text, city_display text, timezone text, currency text,
  pride_badge boolean, pride_theme text
)
language plpgsql stable security definer set search_path = ''
as $$
declare v_uid uuid := public.require_approved_member();
begin
  return query
  select mp.country_code, mp.city_display, mp.timezone,
    coalesce(mp.currency, 'CAD'), coalesce(mp.pride_badge, false),
    coalesce(mp.pride_theme, 'none')
  from (select v_uid as uid) as me
  left join public.member_preferences as mp on mp.member_id = me.uid;
end;
$$;

create or replace function public.set_my_preferences(
  p_country_code text, p_city_display text, p_timezone text,
  p_currency text, p_pride_badge boolean, p_pride_theme text
)
returns boolean
language plpgsql security definer set search_path = ''
as $$
declare
  v_uid uuid := public.require_approved_member();
  v_country text := nullif(upper(trim(coalesce(p_country_code, ''))), '');
  v_city text := nullif(trim(coalesce(p_city_display, '')), '');
  v_tz text := nullif(trim(coalesce(p_timezone, '')), '');
  v_currency text := upper(trim(coalesce(p_currency, 'CAD')));
  v_theme text := coalesce(p_pride_theme, 'none');
begin
  if v_country is not null and v_country !~ '^[A-Z]{2}$' then
    raise exception 'Code de pays invalide (2 lettres, ex. CA, FR, US)' using errcode = '22023';
  end if;
  if v_city is not null and char_length(v_city) not between 2 and 60 then
    raise exception 'Ville d''affichage de 2 à 60 caractères' using errcode = '22023';
  end if;
  if v_tz is not null and not exists (
    select 1 from pg_catalog.pg_timezone_names as tz where tz.name = v_tz
  ) then
    raise exception 'Fuseau horaire invalide' using errcode = '22023';
  end if;
  if v_currency not in ('CAD','USD','EUR','GBP','AUD','JPY','CHF','MXN','BRL','INR','KRW') then
    raise exception 'Devise non offerte pour l''affichage' using errcode = '22023';
  end if;
  if v_theme not in ('none','rainbow','bi','trans','queer') then
    raise exception 'Thème Pride invalide' using errcode = '22023';
  end if;
  insert into public.member_preferences as mp (
    member_id, country_code, city_display, timezone, currency,
    pride_badge, pride_theme, updated_at)
  values (v_uid, v_country, v_city, v_tz, v_currency,
    coalesce(p_pride_badge, false),
    case when coalesce(p_pride_badge, false) then v_theme else 'none' end,
    now())
  on conflict (member_id) do update set
    country_code = excluded.country_code,
    city_display = excluded.city_display,
    timezone = excluded.timezone,
    currency = excluded.currency,
    pride_badge = excluded.pride_badge,
    pride_theme = excluded.pride_theme,
    updated_at = now();
  return true;
end;
$$;

-- Badges Pride des autres membres : seulement ceux qui l'ont activé,
-- profils approuvés, sans blocage. Ne révèle aucune orientation masquée.
create or replace function public.pride_badges(p_member_ids uuid[])
returns table (member_id uuid, pride_theme text)
language plpgsql stable security definer set search_path = ''
as $$
declare v_uid uuid := public.require_approved_member();
begin
  if p_member_ids is null or cardinality(p_member_ids) = 0
     or cardinality(p_member_ids) > 100 then
    return;
  end if;
  return query
  select mp.member_id, mp.pride_theme
  from public.member_preferences as mp
  join public.member_profiles as prof
    on prof.id = mp.member_id and prof.status = 'approved'
  where mp.member_id = any (p_member_ids)
    and mp.pride_badge = true
    and not exists (
      select 1 from public.member_blocks as mb
      where (mb.blocker_id = v_uid and mb.blocked_id = mp.member_id)
         or (mb.blocker_id = mp.member_id and mb.blocked_id = v_uid)
    );
end;
$$;

revoke all on function public.phase11_ready() from public, anon;
revoke all on function public.my_preferences() from public, anon;
revoke all on function public.set_my_preferences(text, text, text, text, boolean, text) from public, anon;
revoke all on function public.pride_badges(uuid[]) from public, anon;
grant execute on function public.phase11_ready() to authenticated;
grant execute on function public.my_preferences() to authenticated;
grant execute on function public.set_my_preferences(text, text, text, text, boolean, text) to authenticated;
grant execute on function public.pride_badges(uuid[]) to authenticated;

select 'Envies secretes phase 11 international pride prete' as resultat;
