begin;

drop policy if exists etablissement_lire_par_ministere on public.etablissement;
create policy etablissement_lire_par_ministere on public.etablissement
  for select to authenticated
  using (public.role_courant() = 'ministere');

commit;
