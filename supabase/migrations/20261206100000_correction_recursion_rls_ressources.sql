-- Correction de la récursion RLS (code 42P17) sur ressource_pedagogique.
-- Principe : les vérifications croisées passent par des fonctions security definer
-- (qui ne redéclenchent pas les règles). Les droits restent EXACTEMENT ceux d'avant :
--   enseignant : ses propres ressources / dossiers ; élève : ceux de ses classes.
--   Aucun droit nouveau pour le rôle etablissement.
-- Règles recréées : ressource_pedagogique_lire, ressource_classe_lire, ressource_classe_ecrire,
--                   dossier_pedagogique_lire. (les règles *_ecrire des ressources et dossiers
--                   sont inchangées et ne sont pas touchées)

begin;

create or replace function public.est_eleve_a_acces_ressource(p_ressource_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select exists (
    select 1
      from public.ressource_classe rc
      join public.inscription i on i.classe_id = rc.classe_id
     where rc.ressource_id = p_ressource_id
       and i.eleve_id = auth.uid()
  )
$$;
revoke all on function public.est_eleve_a_acces_ressource(uuid) from public, anon;
grant execute on function public.est_eleve_a_acces_ressource(uuid) to authenticated;

create or replace function public.est_eleve_a_acces_dossier(p_dossier_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select exists (
    select 1
      from public.ressource_pedagogique r
      join public.ressource_classe rc on rc.ressource_id = r.id
      join public.inscription i on i.classe_id = rc.classe_id
     where r.dossier_id = p_dossier_id
       and i.eleve_id = auth.uid()
  )
$$;
revoke all on function public.est_eleve_a_acces_dossier(uuid) from public, anon;
grant execute on function public.est_eleve_a_acces_dossier(uuid) to authenticated;

create or replace function public.est_enseignant_proprietaire_ressource(p_ressource_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select exists (
    select 1
      from public.ressource_pedagogique r
     where r.id = p_ressource_id
       and r.enseignant_id = auth.uid()
       and r.etablissement_id = public.etablissement_courant()
  )
$$;
revoke all on function public.est_enseignant_proprietaire_ressource(uuid) from public, anon;
grant execute on function public.est_enseignant_proprietaire_ressource(uuid) to authenticated;

-- ressource_pedagogique_lire : même logique qu'avant, l'accès élève passe par la fonction
drop policy if exists ressource_pedagogique_lire on public.ressource_pedagogique;
create policy ressource_pedagogique_lire on public.ressource_pedagogique
  for select to authenticated
  using (
    public.compte_actif()
    and etablissement_id = public.etablissement_courant()
    and (
      (public.role_courant() = 'enseignant' and enseignant_id = auth.uid())
      or (public.role_courant() = 'eleve' and public.est_eleve_a_acces_ressource(id))
    )
  );

-- ressource_classe_lire : même logique qu'avant, sans lecture directe de ressource_pedagogique
drop policy if exists ressource_classe_lire on public.ressource_classe;
create policy ressource_classe_lire on public.ressource_classe
  for select to authenticated
  using (
    public.compte_actif()
    and (
      (public.role_courant() = 'enseignant' and public.est_enseignant_proprietaire_ressource(ressource_id))
      or (public.role_courant() = 'eleve' and public.est_inscrit_dans(classe_id))
    )
  );

-- ressource_classe_ecrire : même logique qu'avant, propriété vérifiée par la fonction
drop policy if exists ressource_classe_ecrire on public.ressource_classe;
create policy ressource_classe_ecrire on public.ressource_classe
  for all to authenticated
  using (
    public.compte_actif()
    and public.role_courant() = 'enseignant'
    and public.enseigne_classe(classe_id)
    and public.est_enseignant_proprietaire_ressource(ressource_id)
  )
  with check (
    public.compte_actif()
    and public.role_courant() = 'enseignant'
    and public.enseigne_classe(classe_id)
    and public.est_enseignant_proprietaire_ressource(ressource_id)
  );

-- dossier_pedagogique_lire : même logique qu'avant, l'accès élève passe par la fonction
drop policy if exists dossier_pedagogique_lire on public.dossier_pedagogique;
create policy dossier_pedagogique_lire on public.dossier_pedagogique
  for select to authenticated
  using (
    public.compte_actif()
    and etablissement_id = public.etablissement_courant()
    and (
      (public.role_courant() = 'enseignant' and enseignant_id = auth.uid())
      or (public.role_courant() = 'eleve' and public.est_eleve_a_acces_dossier(id))
    )
  );

commit;