# CONTRAT.md : contrat technique d'EduLab AI

Version du contrat : 0.4 (identifiants, téléphones et hiérarchie des comptes)
Ce fichier est la référence commune du front-end (Flutter), du backend (FastAPI) et des simulations (Dart). Il résume le schéma de la base (`supabase/migrations/*.sql`), l'API (`openapi.json`) et les calculs (`packages/labo_core`, `reference_values.json`).

**Règle d'or : si le code et ce fichier se contredisent, on s'arrête et on corrige l'un des deux avant de continuer. On n'invente jamais une table, une colonne, une route ou un champ qui n'est pas écrit ici.**

Statuts utilisés ci-dessous : `A valider` (proposé, pas encore accepté par la personne concernée), `Valide` (accepté, on peut coder).

---

## 1. Conventions

| Sujet | Règle |
|---|---|
| Noms | snake_case, en français sans accents, partout (base, API, Python, Dart). Exemples : `etablissement`, `tentative`, `evenement_tentative` |
| Identifiants | UUID (texte), sauf `experience.id` qui est un texte lisible (`titrage_acide_base`) |
| Dates | ISO 8601 en UTC, par exemple `2026-11-08T07:30:00Z` |
| Nombres | point décimal dans les données. La virgule est réservée à l'affichage |
| Unités | toujours dans le nom du champ : `volume_ml`, `concentration_mol_l`, `duree_s`, `angle_deg`, `affaissement_mm` |
| Préfixe API | `/api/v1` est la convention prévue par les chapitres historiques; le backend déployé n'ajoute actuellement aucun préfixe. Le chapitre 11 décrit les routes de comptes avec leurs chemins réellement exposés. |
| Authentification | `Authorization: Bearer <jeton Supabase>` |
| Rôle | lu dans le profil en base après vérification du jeton Supabase |
| Listes | `?page=1&taille=50`, réponse `{ "elements": [], "page": 1, "taille": 50, "total": 0 }` |
| Texte | UTF-8. Les messages affichés à l'élève sont en français simple |

### Rôles

| Valeur | Qui | Application |
|---|---|---|
| `eleve` | Élève | Mobile |
| `enseignant` | Enseignant | Web |
| `etablissement` | Responsable d'établissement | Web |
| `ministere` | Ministère, premier rôle de la hiérarchie | Web (gestion des établissements et indicateurs agrégés) |

### Format des erreurs (toutes les routes)

```json
{ "code": "donnees_invalides", "message": "Le champ volume_ml doit être positif.", "details": { "champ": "volume_ml" } }
```

| Code | HTTP | Quand |
|---|---|---|
| `non_authentifie` | 401 | Jeton absent ou invalide |
| `acces_refuse` | 403 | Rôle non autorisé ou ligne d'un autre établissement |
| `introuvable` | 404 | Ressource inexistante |
| `conflit` | 409 | Doublon (par exemple un identifiant déjà utilisé) |
| `donnees_invalides` | 422 | Champ manquant ou mauvais format |
| `limite_depassee` | 429 | Plus de 10 questions par minute à l'assistant |
| `erreur_serveur` | 500 | Erreur imprévue |

---

## 2. Base de données (A valider)

> À aligner avec les 11 tables qui existent déjà. Avant d'écrire la première migration, la personne du backend compare cette liste avec la base actuelle et note ici les différences.

### `profil` (existant, à aligner)
| Colonne | Type | Règle |
|---|---|---|
| `id` | uuid | Clé primaire, égale à l'identifiant de connexion Supabase |
| `nom_complet` | text | Obligatoire |
| `role` | text | `eleve`, `enseignant`, `etablissement`, `ministere` |
| `etablissement_id` | uuid | Clé étrangère vers `etablissement`, vide pour `ministere` |
| `identifiant` | text | Obligatoire, unique, généré par le serveur |
| `doit_changer_mot_de_passe` | boolean | Vrai pour un mot de passe provisoire, faux sinon |

### `profil_telephone`
| Colonne | Type | Règle |
|---|---|---|
| `profil_id` | uuid | Clé primaire et étrangère vers `profil` |
| `telephone` | text | Facultatif par compte, unique, format `+228` suivi de 8 chiffres |

Le numéro est conservé dans une table distincte pour que la RLS puisse limiter sa
lecture aux comptes `etablissement` de la même structure et au `ministere`.
Un compte `eleve` ne peut jamais avoir de ligne dans `profil_telephone`.
L'identifiant est résolu en adresse Auth uniquement par le backend, via la
fonction SQL `resoudre_identifiant`, dont l'exécution est réservée à
`service_role`. L'adresse réelle n'est jamais renvoyée au client.

### `etablissement`
| Colonne | Type | Règle |
|---|---|---|
| `id` | uuid | Clé primaire |
| `nom` | text | Obligatoire |
| `commune` | text | |
| `region` | text | Présente dans le schéma SQL actuel |
| `responsable_id` | uuid | Clé étrangère vers `profil` |
| `actif` | boolean | Par défaut vrai |
| `cree_le` | timestamptz | |

### `classe`
| Colonne | Type | Règle |
|---|---|---|
| `id` | uuid | Clé primaire |
| `etablissement_id` | uuid | Clé étrangère, obligatoire |
| `niveau` | text | `seconde`, `premiere`, `terminale` |
| `serie` | text | `c`, `d`, `f4`... peut être vide |
| `nom` | text | Par exemple `Terminale D` |
| `annee_scolaire` | text | Par exemple `2026-2027` |

### `inscription`
| Colonne | Type | Règle |
|---|---|---|
| `id` | uuid | Clé primaire |
| `classe_id` | uuid | Clé étrangère |
| `profil_id` | uuid | Clé étrangère |
| `role_classe` | text | `eleve` ou `enseignant` |
| | | Unique sur (`classe_id`, `profil_id`) |

### `experience`
| Colonne | Type | Règle |
|---|---|---|
| `id` | text | Clé primaire lisible : `titrage_acide_base`, `pendule_simple`, `essai_affaissement`, `mesure_ph` |
| `matiere` | text | `physique`, `chimie`, `svt`, `genie_civil` |
| `niveau` | text | `seconde`, `premiere`, `terminale` |
| `titre` | text | |
| `duree_min` | integer | |
| `difficulte` | text | `facile`, `moyen`, `difficile` |
| `version` | integer | Augmente à chaque changement de la définition |
| `definition` | jsonb | Le fichier de définition de l'expérience (voir chapitre 6) |
| `publie` | boolean | |

### `tentative`
| Colonne | Type | Règle |
|---|---|---|
| `id` | uuid | Créé **dans le téléphone** (clé primaire) |
| `profil_id` | uuid | Clé étrangère |
| `experience_id` | text | Clé étrangère |
| `version_experience` | integer | Version utilisée par l'élève |
| `debut` | timestamptz | |
| `fin` | timestamptz | Vide tant que non terminée |
| `statut` | text | `en_cours`, `terminee`, `abandonnee` |
| `score` | integer | 0 à 100, vide tant que non terminée |
| `resultat` | jsonb | Résultats calculés (par exemple volume équivalent) |

### `evenement_tentative` (journal non modifiable)
| Colonne | Type | Règle |
|---|---|---|
| `id` | uuid | Créé dans le téléphone |
| `tentative_id` | uuid | Clé étrangère |
| `rang` | integer | Numéro d'ordre dans la tentative, à partir de 1 |
| `horodatage` | timestamptz | |
| `action` | text | Voir chapitre 5 |
| `valeurs` | jsonb | Valeurs de l'action, unités dans les noms |
| | | Unique sur (`tentative_id`, `rang`). Jamais de modification ni de suppression |

### `bilan`
| Colonne | Type | Règle |
|---|---|---|
| `id` | uuid | |
| `tentative_id` | uuid | Unique |
| `erreurs` | jsonb | Liste de codes d'erreur (voir chapitre 5) |
| `quiz` | jsonb | Questions, réponses de l'élève, score |
| `exercice` | jsonb | Exercice adapté proposé |

### Vue pour le ministère
`vue_stats_etablissement` : `etablissement_id`, `nom`, `commune`, `nb_eleves_actifs`, `taux_reussite`, `progression_moyenne`. Le rôle `ministere` lit seulement cette vue, jamais les tables des élèves.
Exception de gestion (v0.3) : les routes d'établissement du chapitre 11 sont
servies par le backend avec la clé secrète et vérifient le rôle `ministere`;
elles lisent les seules colonnes de `etablissement` listées dans le contrat et
ne donnent accès à aucune donnée individuelle des élèves.

### Règles RLS
- Un `eleve` voit seulement ses propres lignes.
- Un `enseignant` voit les lignes des élèves de ses classes.
- Un `etablissement` voit les lignes de son établissement.
- Un `ministere` ne lit que `vue_stats_etablissement`.
- Pour `profil_telephone`, un `etablissement` ne lit que les numéros des profils
  de son établissement; le `ministere` peut lire les numéros de toutes les structures.
- Aucun rôle applicatif ne peut lire les numéros des élèves, car ces numéros sont refusés à l'écriture.

---

## 3. API `/api/v1` (A valider)

| Méthode et chemin | Rôles | Entrée | Sortie |
|---|---|---|---|
| `POST /connexion/identifiant` | tous, sans jeton | `{ identifiant, mot_de_passe }` | `{ jeton_renouvellement }`, sans adresse e-mail; `Cache-Control: no-store` |
| `GET /sante` | tous, sans jeton | rien | `{ "etat": "ok" }` |
| `GET /moi` | tous | rien | `{ id, nom, role, etablissement_id, identifiant, doit_changer_mot_de_passe }` |
| `GET /experiences` | eleve | `?matiere=&niveau=` | liste d'`ExperienceResume` |
| `GET /experiences/{id}/pack` | eleve | rien | `ExperiencePack` |
| `POST /tentatives/sync` | eleve | `SyncLot` (50 éléments au plus) | `SyncReponse` |
| `GET /tentatives` | eleve | `?page=&taille=` | liste de `Tentative` (les siennes) |
| `POST /assistant` | eleve | `AssistantDemande` | `AssistantReponse` |
| `GET /classes` | enseignant, etablissement | rien | liste de `Classe` |
| `GET /classes/{id}/resultats` | enseignant, etablissement | rien | `ResultatsClasse` |
| `POST /etablissements/{id}/import` | etablissement | fichier CSV | `ImportReponse` |
| `GET /stats/etablissements` | ministere | rien | liste de `StatEtablissement` |

Les connexions par identifiant passent par `POST /connexion/identifiant`. Le
backend résout l'adresse Auth avec `resoudre_identifiant`, vérifie le mot de
passe auprès de Supabase Auth, puis ne renvoie que le jeton de renouvellement.
Un identifiant inconnu et un mot de passe incorrect produisent la même erreur.
Les tentatives sont limitées à 30 par minute et par adresse IP, et à 5 par
minute et par identifiant (compteurs en mémoire, par processus). Les connexions
du back-office peuvent aussi utiliser directement l'adresse e-mail ou le
téléphone E.164. L'application élève n'accepte que l'identifiant.

### Modèles

```jsonc
// ExperienceResume
{ "id": "titrage_acide_base", "matiere": "chimie", "niveau": "terminale", "titre": "Dosage acide-base",
  "duree_min": 15, "difficulte": "moyen", "version": 1, "etat": "a_commencer" } // etat : a_commencer | en_cours | termine

// ExperiencePack
{ "id": "titrage_acide_base", "version": 1, "definition": { /* fichier de définition, chapitre 6 */ } }

// SyncLot
{ "tentatives": [ { "id": "uuid", "experience_id": "titrage_acide_base", "version_experience": 1,
                    "debut": "2026-11-08T07:30:00Z", "fin": null, "statut": "en_cours", "score": null, "resultat": null } ],
  "evenements": [ { "id": "uuid", "tentative_id": "uuid", "rang": 1, "horodatage": "2026-11-08T07:30:05Z",
                    "action": "placer_materiel", "valeurs": { "materiel_id": "lunettes" } } ] }

// SyncReponse : une réponse par élément reçu
{ "resultats": [ { "id": "uuid", "statut": "accepte" } ] } // statut : accepte | refuse | deja_recu ; si refuse, ajouter "code"

// AssistantDemande
{ "experience_id": "titrage_acide_base", "tentative_id": "uuid", "niveau_indice": 1,
  "message": "Pourquoi je dois ralentir ?", // 1000 caractères au plus
  "historique": [ { "role": "eleve", "contenu": "..." } ], // 6 messages au plus
  "etat_experience": { "volume_verse_ml": 15.2 }, "derniere_erreur": null }

// AssistantReponse
{ "reponse": "…", "niveau_indice": 1, "source": "ia" } // 120 mots au plus ; source : ia | regles

// ResultatsClasse
{ "classe": { "id": "uuid", "nom": "Terminale D" },
  "eleves": [ { "profil_id": "uuid", "nom": "…", "experiences_faites": 3, "score_moyen": 72, "derniere_activite": "2026-11-08T07:30:00Z" } ],
  "erreurs_frequentes": [ { "code": "debit_trop_rapide", "nb": 12 } ] }

// ImportReponse
{ "crees": 40, "ignores": 2, "erreurs": [ { "ligne": 7, "code": "donnees_invalides" } ] }
// CSV UTF-8 : en-tête nom, role, classe; email facultatif pour eleve/enseignant

// StatEtablissement
{ "etablissement_id": "uuid", "nom": "…", "commune": "Lomé", "nb_eleves_actifs": 128, "taux_reussite": 0.78, "progression_moyenne": 0.12 }
```

### Règles de l'assistant (serveur)
- 10 questions par minute et par utilisateur au plus.
- Le corrigé de l'exercice n'est jamais envoyé à l'IA.
- Le serveur ajoute à la demande l'état de l'expérience et la dernière erreur.

---

## 4. Synchronisation hors-ligne

- Le téléphone crée les identifiants (`tentative.id`, `evenement_tentative.id`).
- Envoi par lots de 50 éléments au plus, dans l'ordre des `rang`.
- Un élément déjà reçu est renvoyé avec le statut `deja_recu` et n'est pas écrit une deuxième fois.
- Un événement n'est jamais modifié après l'envoi.

---

## 5. Événements et codes d'erreur des simulations (A valider, à compléter par expérience)

### Actions (champ `action`)

| Action | Valeurs |
|---|---|
| `placer_materiel` | `materiel_id` |
| `action_bloquee` | `regle_id` |
| `tourner_robinet` | `niveau` (0 fermé à 1 jet) |
| `verser` | `solution`, `volume_ml` |
| `regler_angle` | `angle_deg` |
| `lancer_chrono`, `arreter_chrono` | `duree_s` (à l'arrêt) |
| `remplir_couche` | `couche` (1 à 3) |
| `piquer` | `coups` |
| `soulever_cone` | rien |
| `mesurer` | `valeur`, `unite` |
| `terminer` | rien |

### Codes d'erreur du bilan

`depassement_equivalence`, `erreur_volume_acide`, `lecture_burette`, `debit_trop_rapide`, `angle_trop_grand`, `pince_non_serree`, `gants_oublies`, `lunettes_oubliees`.

---

## 6. Définition d'une expérience (fichier JSON dans `experience.definition`)

```json
{
  "id": "titrage_acide_base",
  "matiere": "chimie",
  "niveau": "terminale",
  "materiel": ["lunettes", "burette", "soude", "erlenmeyer", "pipette", "phenolphtaleine"],
  "securite": [
    { "regle_id": "lunettes_avant_soude", "avant": "verser_soude", "exige": "lunettes",
      "message": "La soude peut abîmer les yeux. Mets d'abord tes lunettes." }
  ],
  "conseils": [
    { "quand": "volume_proche_equivalence", "niveau": "avertissement",
      "message": "Tu approches de l'équivalence. Ralentis : goutte à goutte." }
  ],
  "calcul": "titrage"
}
```

---

## 7. Valeurs de référence

Le fichier `reference_values.json` contient les résultats que le calcul doit retrouver : dosage (équivalence à 16,0 mL, pH 7,0 à 16,0 mL, pH 10,14 à 16,05 mL), pendule (T = 2,01 s, g = 9,77 m/s²), essai d'affaissement (80 mm, classe S2), mesure du pH. `pytest` et `flutter test` lisent le même fichier. **En cas de désaccord, ce fichier arbitre.**

---

## 8. Comment changer ce contrat

1. La personne qui a besoin d'un changement écrit une **demande de changement** (modèle ci-dessous) et la met dans le dépôt ou dans le groupe.
2. Les personnes concernées répondent `ok` ou proposent une variante.
3. Après accord : migration SQL (si la base change), mise à jour de ce fichier, nouvelle ligne dans l'historique, puis seulement le code.
4. Les deux autres personnes sont prévenues avant la fusion de la branche.

**Modèle de demande de changement**

```
Demandeur :
Date :
Ce que je veux changer (table, colonne, route, champ, nom) :
Pourquoi :
Ce qui casse (qui doit adapter son code) :
Proposition exacte (noms, types, exemple de JSON) :
Réponses : backend ... / front-end ... / simulations ...
```

---

## 9. Historique

| Version | Date | Changement | Validé par |
|---|---|---|---|
| 0.1 | 2026-11-08 | Brouillon de départ | A valider |
| 0.2 | 2026-11-21 | Ajout du chapitre 10 (pages du tableau de bord ministère, demande « Politiques éducatives ») | A valider |
| 0.3 | 2026-12-01 | Comptes hiérarchiques et routes de gestion sécurisées | Demandeur |
| 0.4 | 2026-12-02 | Ministère au sommet de la hiérarchie; identifiants, téléphone et changement initial du mot de passe | Demandeur |

---

## 10. Pages du tableau de bord Ministère (v0.2, A valider)

Le rôle `ministere` ne lit que des indicateurs agrégés pour le suivi des résultats
(chapitre 2, règles RLS). Les pages de suivi s'appuient sur `GET /stats/etablissements`
et `StatEtablissement`. La gestion des comptes d'établissement est l'exception
documentée au chapitre 11; elle n'expose aucune donnée d'élève.

| Entrée du menu | Statut | Contenu | Données utilisées |
|---|---|---|---|
| Tableau de bord | Valide | 4 tuiles : nombre d'établissements, élèves actifs (somme de `nb_eleves_actifs`), taux de réussite moyen pondéré par `nb_eleves_actifs`, progression moyenne. Un graphique en barres du `taux_reussite` par établissement | `GET /stats/etablissements` |
| Suivi des établissements | Valide | Tableau : nom, commune, élèves actifs, taux de réussite, progression. Recherche par nom, filtre par commune, tri par colonne. Pas de détail par élève | `GET /stats/etablissements` |
| Établissements | Valide (v0.4) | Liste et création d'un établissement avec son responsable; aucune donnée d'élève | `GET /etablissements`, `POST /etablissements` |
| Rapports & Analyses | Valide | Regroupement par commune (calculé dans l'application) : élèves actifs, taux de réussite moyen. Bouton « Exporter en CSV » du tableau affiché | `GET /stats/etablissements` |
| Paramètres | Valide | Nom et rôle de la personne connectée (`GET /moi`), bouton « Se déconnecter ». Rien d'autre | `GET /moi` |
| Suivi des enseignants | Retiré du menu Ministère | Le ministère ne voit pas les lignes des enseignants (RLS). Cette page existe seulement pour les rôles `etablissement` et `enseignant` | |
| Suivi des élèves | Retiré du menu Ministère | Le ministère ne voit jamais les données individuelles des élèves (RLS). Même remarque | |
| Politiques éducatives | Reporté (après la finale) | Voir ci-dessous. Tant que cette demande n'est pas validée, **l'entrée est retirée du menu** : on n'affiche pas de page vide | |

### Demande de changement : « Politiques éducatives » (A valider, optionnelle)

```
Demandeur : Ramzia (simulations / coordination)
Date : 2026-11-21
Ce que je veux changer : ajouter une table politique_educative et deux routes
Pourquoi : permettre au ministère de suivre des objectifs (par exemple « 70 % de réussite en série F4 d'ici juin 2027 ») face aux résultats réels
Ce qui casse : rien d'existant (ajout seulement). Backend : 1 migration et 2 routes. Front-end : 1 page
Proposition exacte :
  Table politique_educative : id (uuid), titre (text), description (text), matiere (text, peut être vide),
    objectif_taux_reussite (numeric entre 0 et 1), date_debut (date), date_fin (date),
    statut (text : en_preparation | en_cours | terminee), cree_le (timestamptz)
  GET  /politiques      rôle ministere   -> liste (même format de liste que le chapitre 1)
  POST /politiques      rôle ministere   -> crée une politique, renvoie la politique créée
  Exemple : { "titre": "Renforcer les travaux pratiques en F4", "matiere": "physique",
              "objectif_taux_reussite": 0.7, "date_debut": "2026-12-01", "date_fin": "2027-06-30", "statut": "en_preparation" }
  Écran : liste des politiques, avec l'objectif et le taux de réussite actuel (tiré de vue_stats_etablissement)
Réponses : backend ... / front-end ... / simulations ...
```

Pour la finale, la page n'est pas nécessaire : le contrat reste utilisable sans elle.

## 11. Gestion hiérarchique des comptes (v0.4, Valide)

Le premier compte `ministere` est créé dans Supabase Auth puis rattaché à `profil`
par `supabase/seed_ministere.sql`. Les comptes suivants sont créés par un appel
authentifié au backend. Le rôle autorisé est toujours lu dans `profil`, jamais accepté depuis
les métadonnées envoyées par le client. Les routes ci-dessous n'ont pas le préfixe
`/api/v1` : le backend actuellement déployé n'emploie pas ce préfixe.

La clé secrète Supabase est uniquement disponible dans l'environnement du backend
sous le nom `SUPABASE_CLE_SERVICE`. Elle sert à créer les utilisateurs Auth et à
écrire les profils/établissements côté serveur; elle n'est jamais transmise aux
applications.

| Méthode et chemin | Rôles | Entrée | Sortie |
|---|---|---|---|
| `GET /etablissements` | ministere | `?page=1&taille=50` | `{ elements: [EtablissementResume], page, taille, total }` |
| `POST /etablissements` | ministere | `{ nom, commune, region, nom_complet, email, telephone? }` (`commune`, `region`, `telephone` facultatifs) | HTTP 201, `EtablissementCree`, identifiant et mot de passe provisoire retournés une seule fois |
| `GET /utilisateurs` | etablissement | `?page=1&taille=50` | `{ elements: [UtilisateurResume], page, taille, total }`, uniquement son établissement |
| `POST /utilisateurs` | etablissement | `{ nom_complet, email?, role, telephone? }`, rôle `eleve` ou `enseignant` | HTTP 201, `UtilisateurCree`, identifiant et mot de passe provisoire retournés une seule fois |
| `POST /utilisateurs/{id}/reinitialiser-mot-de-passe` | etablissement | aucun | `{ id, nom_complet, email?, identifiant, mot_de_passe_provisoire }`, uniquement un compte de son établissement |
| `POST /mot-de-passe/initial` | tous les rôles authentifiés | `{ nouveau_mot_de_passe }` (12 à 128 caractères) | `{ etat: "ok" }`, change le mot de passe courant et retire l'indicateur de changement obligatoire |

Les paramètres de liste exigent `page >= 1` et `1 <= taille <= 100`.
`EtablissementResume` contient `id`, `nom`, `commune`, `region`, `actif`.
`UtilisateurResume` contient `id`, `nom_complet`, `email` (facultatif),
`identifiant`,
`telephone` (facultatif), `role`, `etablissement_id`. `EtablissementCree` contient `id`, `nom`, `commune`, `region`,
`actif`, `email`, `identifiant`, `telephone`, `mot_de_passe_provisoire`.
`UtilisateurCree` contient `id`, `nom_complet`, `email` (facultatif),
`identifiant`, `role`,
`etablissement_id`, `telephone`, `mot_de_passe_provisoire`.

Les e-mails restent obligatoires pour la création d'un établissement et du
premier compte `ministere`. Pour `eleve` et `enseignant`, ils sont facultatifs.
En leur absence, le backend crée une adresse Auth technique à partir de
l'identifiant. Le domaine unique configuré côté backend est
`comptes.edulab.invalid`; cette adresse n'est jamais journalisée, affichée ni
renvoyée dans les réponses API, et ne sert qu'à la connexion par identifiant.
Vérifier que Supabase Auth accepte ce domaine à la création des comptes.

Les numéros ne sont jamais journalisés et ne sont lisibles que par le ministère
ou l'établissement auquel appartient le compte. Les mots de passe provisoires
sont générés côté serveur et ne sont ni journalisés
ni relus ensuite. Les comptes sont marqués dans les métadonnées Auth pour inviter
à changer le mot de passe lors de la première connexion. Un courriel fourni mais mal formé renvoie `422 donnees_invalides`; un courriel
réel déjà utilisé renvoie `409 conflit`;
un rôle non autorisé renvoie `403 acces_refuse`. La région, la commune et le
téléphone sont facultatifs. Le téléphone doit respecter `^\+228[0-9]{8}$`;
un numéro élève est refusé avec `422 donnees_invalides`. Aucun identifiant
d'établissement n'est accepté dans la demande de création d'un utilisateur :
son établissement provient du profil de l'appelant.

Le CSV reste une saisie côté interface qui appelle `POST /utilisateurs` pour
chaque ligne valide; il n'existe pas de route d'import en lot. Le CSV des élèves
ne comporte pas de colonne `telephone`. La colonne `email` est facultative pour
les élèves et enseignants. Celui des enseignants peut aussi comporter une
colonne `telephone` facultative. Les champs de classe ne sont pas persistés,
car le schéma actuel ne définit pas de rattachement de compte à une classe.

### Écarts du schéma pris en charge en v0.4

- La migration `20261201133000_comptes_identifiants.sql` ajoute les identifiants,
  l'état de changement du mot de passe, les téléphones protégés par RLS et la
  fonction `resoudre_identifiant` (réservée à `service_role`); elle n'ajoute
  aucun rôle.
- Les données d'établissement et d'utilisateur sont écrites avec la clé secrète
  côté serveur; les règles RLS existantes continuent de protéger les lectures
  ordinaires. Les routes privilégiées vérifient explicitement le rôle et la
  portée avant d'utiliser cette clé.

