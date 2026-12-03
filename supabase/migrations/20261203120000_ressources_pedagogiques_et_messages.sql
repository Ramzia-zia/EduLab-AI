begin;

-- Dossiers pédagogiques (regroupements logiques créés par l'enseignant)
create table if not exists public.dossier_pedagogique (
  id uuid primary key,
  etablissement_id uuid not null references public.etablissement(id),
  enseignant_id uuid not null references public.profil(id),
  nom text not null,
  parent_id uuid references public.dossier_pedagogique(id) on delete cascade,
  ordre integer not null default 0,
  cree_le timestamptz not null default now(),
  modifie_le timestamptz not null default now(),
  check (char_length(trim(nom)) between 1 and 200),
  check (parent_id is null or parent_id <> id)
);

-- Ressources pédagogiques (cours et exercices sur la même page)
create table if not exists public.ressource_pedagogique (
  id uuid primary key,
  etablissement_id uuid not null references public.etablissement(id),
  dossier_id uuid references public.dossier_pedagogique(id) on delete set null,
  enseignant_id uuid not null references public.profil(id),
  type text not null,
  titre text not null,
  consigne text,
  date_limite timestamptz,
  experience_id text references public.experience(id),
  cree_le timestamptz not null default now(),
  modifie_le timestamptz not null default now(),
  check (type in ('cours', 'exercice')),
  check (char_length(trim(titre)) between 1 and 200)
);

-- Ciblage par classe (une ressource peut viser plusieurs classes de l'enseignant)
create table if not exists public.ressource_classe (
  ressource_id uuid not null references public.ressource_pedagogique(id) on delete cascade,
  classe_id uuid not null references public.classe(id) on delete cascade,
  primary key (ressource_id, classe_id)
);

-- Fichiers joints stockés dans le bucket privé Supabase Storage (nom généré côté serveur)
create table if not exists public.fichier_ressource (
  id uuid primary key,
  ressource_id uuid not null references public.ressource_pedagogique(id) on delete cascade,
  etablissement_id uuid not null references public.etablissement(id),
  enseignant_id uuid not null references public.profil(id),
  nom_stockage text not null unique,
  nom_original text not null,
  type_mime text not null,
  taille_octets integer not null,
  cree_le timestamptz not null default now(),
  check (taille_octets > 0 and taille_octets <= 10485760)
);

-- Expériences ouvertes à une classe par l'enseignant (aucune tentative créée par la démonstration)
create table if not exists public.experience_ouverte_classe (
  id uuid primary key,
  etablissement_id uuid not null references public.etablissement(id),
  experience_id text not null references public.experience(id),
  classe_id uuid not null references public.classe(id) on delete cascade,
  enseignant_id uuid not null references public.profil(id),
  ouvert_le timestamptz not null default now(),
  unique (experience_id, classe_id)
);

-- Conversations (enseignant <-> classe pour annonces, ou enseignant <-> élève en tête-à-tête)
create table if not exists public.conversation (
  id uuid primary key,
  etablissement_id uuid not null references public.etablissement(id),
  enseignant_id uuid not null references public.profil(id),
  destinataire_type text not null,
  classe_id uuid references public.classe(id) on delete cascade,
  eleve_id uuid references public.profil(id) on delete cascade,
  titre text,
  cree_le timestamptz not null default now(),
  modifie_le timestamptz not null default now(),
  check (destinataire_type in ('classe', 'eleve')),
  check (
    (destinataire_type = 'classe' and classe_id is not null and eleve_id is null)
    or (destinataire_type = 'eleve' and eleve_id is not null and classe_id is null)
  )
);

-- Messages texte seul (immuables, sans pièces jointes)
create table if not exists public.message (
  id uuid primary key,
  conversation_id uuid not null references public.conversation(id) on delete cascade,
  auteur_id uuid not null references public.profil(id),
  auteur_role text not null,
  contenu text not null,
  cree_le timestamptz not null default now(),
  check (auteur_role in ('enseignant', 'eleve')),
  check (char_length(trim(contenu)) between 1 and 2000)
);

-- Suivi de lecture par utilisateur pour l'indicateur de messages non lus
create table if not exists public.lecture_conversation (
  conversation_id uuid not null references public.conversation(id) on delete cascade,
  utilisateur_id uuid not null references public.profil(id) on delete cascade,
  dernier_lu_le timestamptz not null default now(),
  primary key (conversation_id, utilisateur_id)
);

-- Journal de consultation des conversations par l'établissement (protection des mineurs)
create table if not exists public.journal_consultation_message (
  id bigint generated always as identity primary key,
  etablissement_id uuid not null references public.etablissement(id),
  conversation_id uuid not null references public.conversation(id) on delete cascade,
  consulte_par uuid not null references public.profil(id),
  consulte_le timestamptz not null default now()
);

-- Index pour les requêtes fréquentes
create index if not exists dossier_pedagogique_etab_idx on public.dossier_pedagogique (etablissement_id);
create index if not exists dossier_pedagogique_enseignant_idx on public.dossier_pedagogique (enseignant_id, ordre);
create index if not exists dossier_pedagogique_parent_idx on public.dossier_pedagogique (parent_id);
create index if not exists ressource_pedagogique_etab_idx on public.ressource_pedagogique (etablissement_id);
create index if not exists ressource_pedagogique_enseignant_idx on public.ressource_pedagogique (enseignant_id, cree_le desc);
create index if not exists ressource_pedagogique_dossier_idx on public.ressource_pedagogique (dossier_id);
create index if not exists ressource_pedagogique_type_idx on public.ressource_pedagogique (type);
create index if not exists ressource_classe_classe_idx on public.ressource_classe (classe_id);
create index if not exists fichier_ressource_ressource_idx on public.fichier_ressource (ressource_id);
create index if not exists fichier_ressource_enseignant_idx on public.fichier_ressource (enseignant_id);
create index if not exists fichier_ressource_etab_idx on public.fichier_ressource (etablissement_id);
create index if not exists experience_ouverte_classe_classe_idx on public.experience_ouverte_classe (classe_id);
create index if not exists experience_ouverte_classe_enseignant_idx on public.experience_ouverte_classe (enseignant_id);
create index if not exists conversation_etab_idx on public.conversation (etablissement_id, modifie_le desc);
create index if not exists conversation_enseignant_idx on public.conversation (enseignant_id, modifie_le desc);
create index if not exists conversation_classe_idx on public.conversation (classe_id);
create index if not exists conversation_eleve_idx on public.conversation (eleve_id);
create index if not exists message_conversation_idx on public.message (conversation_id, cree_le asc);
create index if not exists message_auteur_idx on public.message (auteur_id);
create index if not exists journal_consultation_message_etab_idx on public.journal_consultation_message (etablissement_id, consulte_le desc, id desc);
create index if not exists journal_consultation_message_conv_idx on public.journal_consultation_message (conversation_id);

-- Fonctions utilitaires RLS
create or replace function public.eleve_suit_enseignant(p_enseignant_id uuid, p_eleve_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public, auth, pg_temp
as $$
  select public.compte_actif() and exists (
    select 1
      from public.inscription i
      join public.classe c on c.id = i.classe_id
     where i.eleve_id = p_eleve_id
       and c.enseignant_id = p_enseignant_id
       and c.etablissement_id = public.etablissement_courant()
  )
$$;

revoke all on function public.eleve_suit_enseignant(uuid, uuid) from public, anon;
grant execute on function public.eleve_suit_enseignant(uuid, uuid) to authenticated;

-- RLS sur toutes les nouvelles tables
alter table public.dossier_pedagogique enable row level security;
alter table public.ressource_pedagogique enable row level security;
alter table public.ressource_classe enable row level security;
alter table public.fichier_ressource enable row level security;
alter table public.experience_ouverte_classe enable row level security;
alter table public.conversation enable row level security;
alter table public.message enable row level security;
alter table public.lecture_conversation enable row level security;
alter table public.journal_consultation_message enable row level security;

revoke all on public.dossier_pedagogique, public.ressource_pedagogique,
  public.ressource_classe, public.fichier_ressource,
  public.experience_ouverte_classe, public.conversation,
  public.message, public.lecture_conversation,
  public.journal_consultation_message from public, anon, authenticated;

grant select on public.dossier_pedagogique, public.ressource_pedagogique,
  public.ressource_classe, public.fichier_ressource,
  public.experience_ouverte_classe, public.conversation,
  public.message, public.lecture_conversation,
  public.journal_consultation_message to authenticated;

grant insert (id, etablissement_id, enseignant_id, nom, parent_id, ordre)
  on public.dossier_pedagogique to authenticated;
grant update (nom, parent_id, ordre, modifie_le)
  on public.dossier_pedagogique to authenticated;
grant delete on public.dossier_pedagogique to authenticated;

grant insert (id, etablissement_id, dossier_id, enseignant_id, type, titre, consigne, date_limite, experience_id)
  on public.ressource_pedagogique to authenticated;
grant update (dossier_id, titre, consigne, date_limite, experience_id, modifie_le)
  on public.ressource_pedagogique to authenticated;
grant delete on public.ressource_pedagogique to authenticated;

grant insert (ressource_id, classe_id)
  on public.ressource_classe to authenticated;
grant delete on public.ressource_classe to authenticated;

grant insert (id, ressource_id, etablissement_id, enseignant_id, nom_stockage, nom_original, type_mime, taille_octets)
  on public.fichier_ressource to authenticated;
grant delete on public.fichier_ressource to authenticated;

grant insert (id, etablissement_id, experience_id, classe_id, enseignant_id)
  on public.experience_ouverte_classe to authenticated;
grant delete on public.experience_ouverte_classe to authenticated;

grant insert (id, etablissement_id, enseignant_id, destinataire_type, classe_id, eleve_id, titre)
  on public.conversation to authenticated;
grant update (modifie_le)
  on public.conversation to authenticated;

grant insert (id, conversation_id, auteur_id, auteur_role, contenu)
  on public.message to authenticated;

grant insert (conversation_id, utilisateur_id, dernier_lu_le)
  on public.lecture_conversation to authenticated;
grant update (dernier_lu_le)
  on public.lecture_conversation to authenticated;

grant all on public.dossier_pedagogique, public.ressource_pedagogique,
  public.ressource_classe, public.fichier_ressource,
  public.experience_ouverte_classe, public.conversation,
  public.message, public.lecture_conversation,
  public.journal_consultation_message to service_role;
grant usage, select on sequence public.journal_consultation_message_id_seq to service_role;

-- Politiques RLS : dossier_pedagogique
drop policy if exists dossier_pedagogique_lire on public.dossier_pedagogique;
create policy dossier_pedagogique_lire on public.dossier_pedagogique
  for select to authenticated
  using (
    public.compte_actif()
    and etablissement_id = public.etablissement_courant()
    and (
      (public.role_courant() = 'enseignant' and enseignant_id = auth.uid())
      or (
        public.role_courant() = 'eleve'
        and exists (
          select 1
            from public.ressource_pedagogique r
            join public.ressource_classe rc on rc.ressource_id = r.id
            join public.inscription i on i.classe_id = rc.classe_id
           where r.dossier_id = dossier_pedagogique.id
             and i.eleve_id = auth.uid()
        )
      )
    )
  );

drop policy if exists dossier_pedagogique_ecrire on public.dossier_pedagogique;
create policy dossier_pedagogique_ecrire on public.dossier_pedagogique
  for all to authenticated
  using (
    public.compte_actif()
    and public.role_courant() = 'enseignant'
    and enseignant_id = auth.uid()
    and etablissement_id = public.etablissement_courant()
  )
  with check (
    public.compte_actif()
    and public.role_courant() = 'enseignant'
    and enseignant_id = auth.uid()
    and etablissement_id = public.etablissement_courant()
  );

-- Politiques RLS : ressource_pedagogique
drop policy if exists ressource_pedagogique_lire on public.ressource_pedagogique;
create policy ressource_pedagogique_lire on public.ressource_pedagogique
  for select to authenticated
  using (
    public.compte_actif()
    and etablissement_id = public.etablissement_courant()
    and (
      (public.role_courant() = 'enseignant' and enseignant_id = auth.uid())
      or (
        public.role_courant() = 'eleve'
        and exists (
          select 1
            from public.ressource_classe rc
            join public.inscription i on i.classe_id = rc.classe_id
           where rc.ressource_id = ressource_pedagogique.id
             and i.eleve_id = auth.uid()
        )
      )
    )
  );

drop policy if exists ressource_pedagogique_ecrire on public.ressource_pedagogique;
create policy ressource_pedagogique_ecrire on public.ressource_pedagogique
  for all to authenticated
  using (
    public.compte_actif()
    and public.role_courant() = 'enseignant'
    and enseignant_id = auth.uid()
    and etablissement_id = public.etablissement_courant()
  )
  with check (
    public.compte_actif()
    and public.role_courant() = 'enseignant'
    and enseignant_id = auth.uid()
    and etablissement_id = public.etablissement_courant()
  );

-- Politiques RLS : ressource_classe
drop policy if exists ressource_classe_lire on public.ressource_classe;
create policy ressource_classe_lire on public.ressource_classe
  for select to authenticated
  using (
    public.compte_actif()
    and (
      (
        public.role_courant() = 'enseignant'
        and exists (
          select 1 from public.ressource_pedagogique r
           where r.id = ressource_classe.ressource_id
             and r.enseignant_id = auth.uid()
             and r.etablissement_id = public.etablissement_courant()
        )
      )
      or (
        public.role_courant() = 'eleve'
        and public.est_inscrit_dans(classe_id)
      )
    )
  );

drop policy if exists ressource_classe_ecrire on public.ressource_classe;
create policy ressource_classe_ecrire on public.ressource_classe
  for all to authenticated
  using (
    public.compte_actif()
    and public.role_courant() = 'enseignant'
    and public.enseigne_classe(classe_id)
    and exists (
      select 1 from public.ressource_pedagogique r
       where r.id = ressource_classe.ressource_id
         and r.enseignant_id = auth.uid()
         and r.etablissement_id = public.etablissement_courant()
    )
  )
  with check (
    public.compte_actif()
    and public.role_courant() = 'enseignant'
    and public.enseigne_classe(classe_id)
    and exists (
      select 1 from public.ressource_pedagogique r
       where r.id = ressource_classe.ressource_id
         and r.enseignant_id = auth.uid()
         and r.etablissement_id = public.etablissement_courant()
    )
  );

-- Politiques RLS : fichier_ressource (lecture strictement réservée à l'enseignant auteur et aux élèves ciblés)
drop policy if exists fichier_ressource_lire on public.fichier_ressource;
create policy fichier_ressource_lire on public.fichier_ressource
  for select to authenticated
  using (
    public.compte_actif()
    and etablissement_id = public.etablissement_courant()
    and (
      (public.role_courant() = 'enseignant' and enseignant_id = auth.uid())
      or (
        public.role_courant() = 'eleve'
        and exists (
          select 1
            from public.ressource_classe rc
            join public.inscription i on i.classe_id = rc.classe_id
           where rc.ressource_id = fichier_ressource.ressource_id
             and i.eleve_id = auth.uid()
        )
      )
    )
  );

drop policy if exists fichier_ressource_ecrire on public.fichier_ressource;
create policy fichier_ressource_ecrire on public.fichier_ressource
  for all to authenticated
  using (
    public.compte_actif()
    and public.role_courant() = 'enseignant'
    and enseignant_id = auth.uid()
    and etablissement_id = public.etablissement_courant()
  )
  with check (
    public.compte_actif()
    and public.role_courant() = 'enseignant'
    and enseignant_id = auth.uid()
    and etablissement_id = public.etablissement_courant()
    and exists (
      select 1 from public.ressource_pedagogique r
       where r.id = fichier_ressource.ressource_id
         and r.enseignant_id = auth.uid()
         and r.etablissement_id = public.etablissement_courant()
    )
  );

-- Politiques RLS : experience_ouverte_classe
drop policy if exists experience_ouverte_classe_lire on public.experience_ouverte_classe;
create policy experience_ouverte_classe_lire on public.experience_ouverte_classe
  for select to authenticated
  using (
    public.compte_actif()
    and etablissement_id = public.etablissement_courant()
    and (
      (public.role_courant() = 'enseignant' and enseignant_id = auth.uid())
      or (public.role_courant() = 'eleve' and public.est_inscrit_dans(classe_id))
    )
  );

drop policy if exists experience_ouverte_classe_ecrire on public.experience_ouverte_classe;
create policy experience_ouverte_classe_ecrire on public.experience_ouverte_classe
  for all to authenticated
  using (
    public.compte_actif()
    and public.role_courant() = 'enseignant'
    and enseignant_id = auth.uid()
    and etablissement_id = public.etablissement_courant()
    and public.enseigne_classe(classe_id)
  )
  with check (
    public.compte_actif()
    and public.role_courant() = 'enseignant'
    and enseignant_id = auth.uid()
    and etablissement_id = public.etablissement_courant()
    and public.enseigne_classe(classe_id)
  );

-- Politiques RLS : conversation
drop policy if exists conversation_lire on public.conversation;
create policy conversation_lire on public.conversation
  for select to authenticated
  using (
    public.compte_actif()
    and etablissement_id = public.etablissement_courant()
    and (
      (public.role_courant() = 'enseignant' and enseignant_id = auth.uid())
      or public.role_courant() = 'etablissement'
      or (
        public.role_courant() = 'eleve'
        and (
          (destinataire_type = 'eleve' and eleve_id = auth.uid())
          or (destinataire_type = 'classe' and public.est_inscrit_dans(classe_id))
        )
      )
    )
  );

drop policy if exists conversation_ecrire on public.conversation;
create policy conversation_ecrire on public.conversation
  for insert to authenticated
  with check (
    public.compte_actif()
    and etablissement_id = public.etablissement_courant()
    and (
      (
        public.role_courant() = 'enseignant'
        and enseignant_id = auth.uid()
        and (
          (destinataire_type = 'classe' and public.enseigne_classe(classe_id))
          or (destinataire_type = 'eleve' and public.eleve_suit_enseignant(auth.uid(), eleve_id))
        )
      )
      or (
        public.role_courant() = 'eleve'
        and destinataire_type = 'eleve'
        and eleve_id = auth.uid()
        and public.eleve_suit_enseignant(enseignant_id, auth.uid())
      )
    )
  );

drop policy if exists conversation_maj on public.conversation;
create policy conversation_maj on public.conversation
  for update to authenticated
  using (
    public.compte_actif()
    and etablissement_id = public.etablissement_courant()
    and (
      (public.role_courant() = 'enseignant' and enseignant_id = auth.uid())
      or (
        public.role_courant() = 'eleve'
        and destinataire_type = 'eleve'
        and eleve_id = auth.uid()
      )
    )
  )
  with check (
    public.compte_actif()
    and etablissement_id = public.etablissement_courant()
  );

-- Politiques RLS : message (aucune modification ni suppression ; aucun message entre élèves)
drop policy if exists message_lire on public.message;
create policy message_lire on public.message
  for select to authenticated
  using (
    public.compte_actif()
    and exists (
      select 1 from public.conversation c
       where c.id = message.conversation_id
         and c.etablissement_id = public.etablissement_courant()
         and (
           (public.role_courant() = 'enseignant' and c.enseignant_id = auth.uid())
           or public.role_courant() = 'etablissement'
           or (
             public.role_courant() = 'eleve'
             and (
               (c.destinataire_type = 'eleve' and c.eleve_id = auth.uid())
               or (c.destinataire_type = 'classe' and public.est_inscrit_dans(c.classe_id))
             )
           )
         )
    )
  );

drop policy if exists message_ecrire on public.message;
create policy message_ecrire on public.message
  for insert to authenticated
  with check (
    public.compte_actif()
    and auteur_id = auth.uid()
    and (
      (
        auteur_role = 'enseignant'
        and public.role_courant() = 'enseignant'
        and exists (
          select 1 from public.conversation c
           where c.id = message.conversation_id
             and c.enseignant_id = auth.uid()
             and c.etablissement_id = public.etablissement_courant()
        )
      )
      or (
        auteur_role = 'eleve'
        and public.role_courant() = 'eleve'
        and exists (
          select 1 from public.conversation c
           where c.id = message.conversation_id
             and c.destinataire_type = 'eleve'
             and c.eleve_id = auth.uid()
             and c.etablissement_id = public.etablissement_courant()
             and public.eleve_suit_enseignant(c.enseignant_id, auth.uid())
        )
      )
    )
  );

-- Politiques RLS : lecture_conversation
drop policy if exists lecture_conversation_gerer on public.lecture_conversation;
create policy lecture_conversation_gerer on public.lecture_conversation
  for all to authenticated
  using (
    public.compte_actif()
    and utilisateur_id = auth.uid()
  )
  with check (
    public.compte_actif()
    and utilisateur_id = auth.uid()
  );

-- Politiques RLS : journal_consultation_message (lecture seule établissement, écriture backend service_role)
drop policy if exists journal_consultation_message_lire on public.journal_consultation_message;
create policy journal_consultation_message_lire on public.journal_consultation_message
  for select to authenticated
  using (
    public.compte_actif()
    and public.role_courant() = 'etablissement'
    and etablissement_id = public.etablissement_courant()
  );

commit;
