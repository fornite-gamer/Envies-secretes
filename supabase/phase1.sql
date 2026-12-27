-- Envies secrètes — Phase 1 : comptes et profils
create extension if not exists pgcrypto;

create table if not exists public.member_profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  pseudo text not null check (char_length(trim(pseudo)) between 2 and 30),
  age integer not null check (age between 18 and 99),
  city text not null check (char_length(trim(city)) between 2 and 60),
  bio text not null default '' check (char_length(bio) <= 500),
  intention text not null default 'discuter' check (intention in ('discuter','rencontre','fantasme','relation')),
  desires text[] not null default '{}',
  limits_text text not null default '' check (char_length(limits_text) <= 500),
  discretion text not null default 'discret' check (discretion in ('discret','tres-discret','ouvert')),
  desires_visibility text not null default 'apres-match' check (desires_visibility in ('profil','apres-match')),
  photo_url text,
  status text not null default 'pending' check (status in ('pending','approved','rejected','suspended')),
  role text not null default 'member' check (role in ('member','moderator','admin')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create unique index if not exists member_profiles_pseudo_unique
  on public.member_profiles (lower(pseudo));

alter table public.member_profiles enable row level security;

create or replace function public.current_member_role()
returns text language sql stable security definer set search_path = public
as $$ select role from public.member_profiles where id = auth.uid() $$;

-- Les policies RLS appellent cette fonction pour un membre connecté :
-- authenticated seulement, jamais public ni anon.
revoke all on function public.current_member_role() from public, anon;
grant execute on function public.current_member_role() to authenticated;

create or replace function public.protect_member_profile()
returns trigger language plpgsql security definer set search_path = public
as $$
begin
  new.updated_at = now();
  if coalesce(public.current_member_role(), 'member') not in ('admin','moderator') then
    new.role = old.role;
    if old.status in ('suspended','rejected') then
      new.status = old.status;
    elsif new.status not in ('pending','approved') then
      new.status = 'pending';
    end if;
  end if;
  return new;
end $$;

drop trigger if exists protect_member_profile_trigger on public.member_profiles;
create trigger protect_member_profile_trigger
before update on public.member_profiles
for each row execute function public.protect_member_profile();

-- Fonction de trigger interne : pas une RPC du navigateur.
revoke all on function public.protect_member_profile()
  from public, anon, authenticated;

drop policy if exists "Je vois mon profil" on public.member_profiles;
create policy "Je vois mon profil" on public.member_profiles
for select to authenticated using (id = auth.uid());

drop policy if exists "Equipe voit les profils" on public.member_profiles;
create policy "Equipe voit les profils" on public.member_profiles
for select to authenticated
using (public.current_member_role() in ('admin','moderator'));

drop policy if exists "Je cree mon profil en attente" on public.member_profiles;
create policy "Je cree mon profil en attente" on public.member_profiles
for insert to authenticated
with check (id = auth.uid() and status = 'pending' and role = 'member');

drop policy if exists "Je modifie mon profil" on public.member_profiles;
create policy "Je modifie mon profil" on public.member_profiles
for update to authenticated
using (id = auth.uid()) with check (id = auth.uid());

drop policy if exists "Equipe modere les profils" on public.member_profiles;
create policy "Equipe modere les profils" on public.member_profiles
for update to authenticated
using (public.current_member_role() in ('admin','moderator'))
with check (public.current_member_role() in ('admin','moderator'));

grant select, insert, update on public.member_profiles to authenticated;
revoke all on public.member_profiles from anon;

select 'Envies secretes phase 1 prete' as resultat;
