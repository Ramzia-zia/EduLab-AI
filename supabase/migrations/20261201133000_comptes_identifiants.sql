begin;

alter table public.profil
  add column if not exists identifiant text;

alter table public.profil
  add column if not exists doit_changer_mot_de_passe boolean not null default false;

update public.profil
   set identifiant = 'EDU-' || upper(replace(id::text, '-', ''))
 where identifiant is null;

alter table public.profil
  alter column identifiant set not null;

create unique index if not exists profil_identifiant_unique
  on public.profil (lower(identifiant));

create table if not exists public.profil_telephone (
  profil_id uuid primary key references public.profil(id) on delete cascade,
  telephone text not null unique
    check (telephone ~ '^\+228[0-9]{8}$')
);

create or replace function public.verifier_telephone_profil()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  role_profil text;
begin
  select role into role_profil
    from public.profil
   where id = new.profil_id;

  if role_profil not in ('enseignant', 'etablissement', 'ministere') then
    raise exception using
      errcode = '23514',
      message = 'Un numéro de téléphone est réservé aux enseignants, établissements et au ministère.';
  end if;

  return new;
end;
$$;

drop trigger if exists verifier_telephone_profil on public.profil_telephone;
create trigger verifier_telephone_profil
  before insert or update of profil_id, telephone on public.profil_telephone
  for each row execute function public.verifier_telephone_profil();

create or replace function public.empecher_telephone_eleve()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  if new.role = 'eleve' and exists (
    select 1 from public.profil_telephone t where t.profil_id = new.id
  ) then
    raise exception using
      errcode = '23514',
      message = 'Un compte élève ne peut pas avoir de numéro de téléphone.';
  end if;

  return new;
end;
$$;

drop trigger if exists empecher_telephone_eleve on public.profil;
create trigger empecher_telephone_eleve
  before update of role on public.profil
  for each row execute function public.empecher_telephone_eleve();

alter table public.profil_telephone enable row level security;
revoke all on public.profil_telephone from anon, authenticated;
grant select on public.profil_telephone to authenticated;

drop policy if exists telephone_lire_autorise on public.profil_telephone;
create policy telephone_lire_autorise on public.profil_telephone
  for select to authenticated
  using (
    public.role_courant() = 'ministere'
    or (
      public.role_courant() = 'etablissement'
      and exists (
        select 1
          from public.profil p
         where p.id = profil_telephone.profil_id
           and p.etablissement_id = public.etablissement_courant()
      )
    )
  );

create or replace function public.resoudre_identifiant(p_identifiant text)
returns text
language sql
stable
security definer
set search_path = public, auth, pg_temp
as $$
  select u.email
    from public.profil p
    join auth.users u on u.id = p.id
   where lower(p.identifiant) = lower(trim(p_identifiant))
     and u.email is not null
   limit 1
$$;

revoke all on function public.resoudre_identifiant(text)
  from public, anon, authenticated;
grant execute on function public.resoudre_identifiant(text) to service_role;

commit;
