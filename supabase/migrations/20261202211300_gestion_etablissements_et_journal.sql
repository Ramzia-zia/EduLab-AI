begin;

alter table public.etablissement
  add column if not exists motif_desactivation text;

alter table public.profil
  add column if not exists actif boolean not null default true;

create table if not exists public.journal_acces_eleve (
  id bigint generated always as identity primary key,
  ministere_id uuid not null references public.profil(id) on delete restrict,
  eleve_id uuid not null references public.profil(id) on delete restrict,
  consulte_le timestamptz not null default now()
);

create index if not exists journal_acces_eleve_date_idx
  on public.journal_acces_eleve (consulte_le desc, id desc);

create index if not exists journal_acces_eleve_eleve_idx
  on public.journal_acces_eleve (eleve_id, consulte_le desc);

create or replace function public.compte_actif()
returns boolean
language sql
stable
security definer
set search_path = public, auth, pg_temp
as $$
  select coalesce(
    p.actif and (
      p.role = 'ministere'
      or exists (
        select 1
          from public.etablissement e
         where e.id = p.etablissement_id
           and e.actif
      )
    ),
    false
  )
    from public.profil p
   where p.id = auth.uid()
$$;

create or replace function public.role_courant()
returns text
language sql
stable
security definer
set search_path = public, auth, pg_temp
as $$
  select p.role
    from public.profil p
   where p.id = auth.uid()
     and public.compte_actif()
$$;

create or replace function public.etablissement_courant()
returns uuid
language sql
stable
security definer
set search_path = public, auth, pg_temp
as $$
  select p.etablissement_id
    from public.profil p
   where p.id = auth.uid()
     and public.compte_actif()
$$;

create or replace function public.est_inscrit_dans(p_classe_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public, auth, pg_temp
as $$
  select public.compte_actif() and exists (
    select 1
      from public.inscription i
     where i.classe_id = p_classe_id
       and i.eleve_id = auth.uid()
  )
$$;

create or replace function public.enseigne_classe(p_classe_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public, auth, pg_temp
as $$
  select public.compte_actif() and exists (
    select 1
      from public.classe c
     where c.id = p_classe_id
       and c.enseignant_id = auth.uid()
  )
$$;

create or replace function public.est_eleve_tentative(p_tentative_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public, auth, pg_temp
as $$
  select public.compte_actif() and exists (
    select 1
      from public.tentative t
     where t.id = p_tentative_id
       and t.eleve_id = auth.uid()
  )
$$;

revoke all on function public.compte_actif() from public, anon;
grant execute on function public.compte_actif() to authenticated;

drop policy if exists profil_lire_autorise on public.profil;
create policy profil_lire_autorise on public.profil
  for select to authenticated
  using (
    public.compte_actif()
    and (
      id = auth.uid()
      or (
        public.role_courant() = 'etablissement'
        and etablissement_id = public.etablissement_courant()
      )
    )
  );

drop policy if exists experience_lire_connecte on public.experience;
create policy experience_lire_connecte on public.experience
  for select to authenticated
  using (public.compte_actif());

drop policy if exists inscription_lire_autorisee on public.inscription;
create policy inscription_lire_autorisee on public.inscription
  for select to authenticated
  using (
    public.compte_actif()
    and (
      eleve_id = auth.uid()
      or (
        public.role_courant() = 'enseignant'
        and public.enseigne_classe(classe_id)
      )
      or (
        public.role_courant() = 'etablissement'
        and exists (
          select 1
            from public.classe c
           where c.id = inscription.classe_id
             and c.etablissement_id = public.etablissement_courant()
        )
      )
    )
  );

drop policy if exists tentative_lire_autorisee on public.tentative;
create policy tentative_lire_autorisee on public.tentative
  for select to authenticated
  using (
    public.compte_actif()
    and (
      eleve_id = auth.uid()
      or (
        public.role_courant() = 'enseignant'
        and public.enseigne_classe(classe_id)
      )
    )
  );

alter table public.journal_acces_eleve enable row level security;
revoke all on public.journal_acces_eleve from public, anon, authenticated;
grant select on public.journal_acces_eleve to authenticated;
grant usage, select on sequence public.journal_acces_eleve_id_seq to service_role;
grant all on public.journal_acces_eleve to service_role;

drop policy if exists journal_acces_lire_ministere
  on public.journal_acces_eleve;
create policy journal_acces_lire_ministere on public.journal_acces_eleve
  for select to authenticated
  using (public.role_courant() = 'ministere');

drop policy if exists etablissement_lire_par_ministere
  on public.etablissement;
create policy etablissement_lire_par_ministere on public.etablissement
  for select to authenticated
  using (public.role_courant() = 'ministere');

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
    left join public.etablissement et on et.id = p.etablissement_id
   where lower(p.identifiant) = lower(trim(p_identifiant))
     and p.actif
     and (p.role = 'ministere' or coalesce(et.actif, false))
     and u.email is not null
   limit 1
$$;

revoke all on function public.resoudre_identifiant(text)
  from public, anon, authenticated;
grant execute on function public.resoudre_identifiant(text) to service_role;

commit;
