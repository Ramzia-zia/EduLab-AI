-- À exécuter après avoir créé l'utilisateur exemple dans Supabase Authentication
-- et appliqué la migration 20261201133000_comptes_identifiants.sql.
-- Remplacer les valeurs d'exemple par celles de l'utilisateur de test.
-- Ne jamais inscrire ici de mot de passe ni de donnée réelle.
do $$
declare
  utilisateur_id uuid;
  telephone_auth text;
begin
  select id, phone
    into utilisateur_id, telephone_auth
    from auth.users
   where email = 'REMPLACER_PAR_EMAIL_EXEMPLE@example.invalid';

  if utilisateur_id is null then
    raise exception 'Utilisateur Auth introuvable : remplacez l''adresse exemple.';
  end if;

  insert into public.profil (
    id, role, etablissement_id, nom_complet, identifiant,
    doit_changer_mot_de_passe
  )
  values (
    utilisateur_id, 'ministere', null, 'MINISTÈRE EXEMPLE À REMPLACER',
    'EDU-' || upper(replace(utilisateur_id::text, '-', '')),
    false
  )
  on conflict (id) do update
    set role = excluded.role,
        etablissement_id = null,
        nom_complet = excluded.nom_complet,
        identifiant = excluded.identifiant,
        doit_changer_mot_de_passe = false;

  if telephone_auth is not null then
    insert into public.profil_telephone (profil_id, telephone)
    values (utilisateur_id, telephone_auth)
    on conflict (profil_id) do update
      set telephone = excluded.telephone;
  end if;
end
$$;
