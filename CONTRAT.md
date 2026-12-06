# CONTRAT.md : contrat technique d'EduLab AI

Version du contrat : 0.9 (identifiants lisibles et mots de passe courts, correction de récursion RLS ressources)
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

## 2. Base de données (alignée au schéma SQL)

Les colonnes ci-dessous sont celles des migrations du dépôt. La migration
`20261202211300_gestion_etablissements_et_journal.sql` est à appliquer pour
obtenir les colonnes d'état et le journal ajoutés en v0.5.

### `profil`
| Colonne | Type | Règle |
|---|---|---|
| `id` | uuid | Clé primaire, égale à l'identifiant de connexion Supabase |
| `nom_complet` | text | Obligatoire |
| `role` | text | `eleve`, `enseignant`, `etablissement`, `ministere` |
| `etablissement_id` | uuid | Clé étrangère vers `etablissement`, vide pour `ministere` |
| `identifiant` | text | Obligatoire, unique, généré par le serveur |
| `doit_changer_mot_de_passe` | boolean | Vrai pour un mot de passe provisoire, faux sinon |
| `actif` | boolean | Par défaut vrai; un compte inactif ne peut ni se connecter par identifiant ni appeler l'API |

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
| `actif` | boolean | Par défaut vrai; un établissement inactif bloque l'authentification et toutes les routes de ses comptes |
| `motif_desactivation` | text | Motif libre facultatif; vidé lors de la réactivation |
| `cree_le` | timestamptz | |
Le contact du responsable n'est pas stocké dans `etablissement`: il provient du
profil `etablissement`, de Supabase Auth et de `profil_telephone`.

### `classe`
| Colonne | Type | Règle |
|---|---|---|
| `id` | uuid | Clé primaire |
| `etablissement_id` | uuid | Clé étrangère, obligatoire |
| `enseignant_id` | uuid | Un seul enseignant par classe |
| `nom` | text | Par exemple `Terminale D` |
| `niveau` | text | Niveau libre |
| `cree_le` | timestamptz | |
Il n'y a pas de champ série ou année scolaire, ni d'affectation de plusieurs
enseignants à une classe.

### `inscription`
| Colonne | Type | Règle |
|---|---|---|
| `classe_id` | uuid | Clé étrangère |
| `eleve_id` | uuid | Clé étrangère |
| `cree_le` | timestamptz | |
Clé primaire composite (`classe_id`, `eleve_id`).

### `experience`
| Colonne | Type | Règle |
|---|---|---|
| `id` | text | Clé primaire lisible, par exemple `titrage_acide_base` |
| `matiere` | text | `physique`, `chimie`, `svt`, `genie_civil` |
| `titre` | text | |
| `niveau` | text | Texte libre |
| `version` | integer | |
| `parametres` | jsonb | Définition des simulations livrées |
| `cree_le` | timestamptz | |

### `tentative`
| Colonne | Type | Règle |
|---|---|---|
| `id` | uuid | Créé **dans le téléphone** (clé primaire) |
| `eleve_id` | uuid | Clé étrangère vers `profil` |
| `experience_id` | text | Clé étrangère |
| `classe_id` | uuid | Facultatif |
| `debut_le` | timestamptz | |
| `fin_le` | timestamptz | Vide tant que non terminée |
| `score` | numeric(5,2) | Facultatif |
| `resultat` | jsonb | Résultats calculés (par exemple volume équivalent) |
| `cree_le` | timestamptz | |

### `evenement_tentative` (journal non modifiable)
| Colonne | Type | Règle |
|---|---|---|
| `id` | uuid | Créé dans le téléphone |
| `tentative_id` | uuid | Clé étrangère |
| `type` | text | Identifiant d'action |
| `charge` | jsonb | Données de l'action |
| `survenu_le` | timestamptz | |

### `journal_acces_eleve`
| Colonne | Type | Règle |
|---|---|---|
| `id` | bigint | Clé générée |
| `ministere_id` | uuid | Profil ministère qui a consulté |
| `eleve_id` | uuid | Profil élève consulté |
| `consulte_le` | timestamptz | Généré par la base |
Les lignes sont écrites par le backend avec la clé service et lisibles en RLS
uniquement par le ministère. Une consultation de résultats individuels n'est
jamais renvoyée si l'écriture au journal échoue.

### Vues pour les statistiques
`vue_stats_etablissement` et `vue_stats_ministere` produisent des statistiques
agrégées par matière. Les nouvelles routes du ministère lisent les agrégats
au travers du backend. Le rôle `ministere` ne peut pas lire directement les
tables individuelles d'élèves via PostgREST; l'exception de consultation passe
par une route backend qui écrit d'abord dans `journal_acces_eleve`.
Les routes privilégiées v0.5 utilisent le backend avec la clé service après
vérification du rôle et de la portée. Les résultats d'un élève ne sont renvoyés
qu'après écriture de sa consultation dans `journal_acces_eleve`.

### Règles RLS
- Un `eleve` voit seulement ses propres lignes.
- Un `enseignant` voit les lignes des élèves de ses classes.
- Un `etablissement` voit les lignes de son établissement.
- Un `ministere` lit les vues agrégées et la liste des établissements. Il ne
  lit pas directement les tentatives, profils d'élèves ou inscriptions.
- Les données individuelles consultées par le ministère sont accessibles
  uniquement via les routes backend auditées; le ministère ne peut pas les
  modifier.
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
| `POST /assistant/quiz` | eleve | `QuizDemande` | `QuizReponse` |
| `GET /classes` | enseignant, etablissement | rien | liste de `Classe` |
| `GET /classes/{id}/resultats` | enseignant, etablissement | rien | `ResultatsClasse` |
| `GET /stats/etablissement` | etablissement | rien | statistiques agrégées de son établissement |
| `GET /stats/ministere` | ministere | rien | statistiques agrégées par établissement et matière |
| `GET /ministere/tableau-de-bord` | ministere | rien | indicateurs nationaux, activité hebdomadaire, matières, classement et simulations |
| `GET /ministere/simulations` | ministere | rien | catalogue avec tentatives et score moyen |
| `GET /ministere/rapports` | ministere | `date_debut?`, `date_fin?` | lignes agrégées par établissement et matière pour la période (fin incluse) |
| `GET /ministere/eleves?recherche=...` | ministere | nom d'au moins deux caractères, `etablissement_id?`, pagination | liste nominative de recherche journalisée, sans résultat de simulation |
| `GET /ministere/eleves/{id}/resultats` | ministere | pagination | fiche de résultats en lecture seule; journalise l'accès avant de renvoyer les résultats |
| `GET /ministere/journal-acces` | ministere | pagination | consultations individuelles enregistrées (recherche et résultats) |
| `GET /etablissements/{id}/fiche` | ministere | rien | informations et statistiques, classes et enseignants; les élèves sont seulement agrégés |
| `GET /etablissements/{id}/eleves` | ministere | `recherche?`, `classe_id?`, `tri?` (`nom`, `simulations`, `activite`), pagination | élèves de cet établissement avec compteurs de tentatives; pas de journal d'accès |
| `GET /etablissements/{id}/enseignants` | ministere | `recherche?`, pagination | enseignants de cet établissement; l'activité individuelle est nulle si elle n'est pas mesurée |
| `GET /etablissements/{id}/usage` | ministere | `granularity` (`jour`, `semaine`, `mois`), `jours` (`7`, `30` ou `90`) | tentatives par jour de semaine (UTC), dans le temps, par matière, par classe et simulations les plus commencées |
| `PATCH /etablissements/{id}` | ministere | `nom?`, `commune?`, `region?`, `nom_complet?`, `email?`, `telephone?` | informations modifiées |
| `PATCH /etablissements/{id}/etat` | ministere | `{ actif, motif? }` | désactivation/réactivation; jamais de suppression |
| `POST /etablissements/{id}/reinitialiser-mot-de-passe` | ministere | rien | identifiant et mot de passe provisoire du responsable |
| `GET /mon-etablissement` | etablissement | rien | même fiche que `GET /etablissements/{id}/fiche`, limitée à l'établissement du profil |
| `GET /mon-etablissement/eleves` | etablissement | mêmes filtres que la liste ministère | élèves de son établissement uniquement |
| `GET /mon-etablissement/enseignants` | etablissement | `recherche?`, pagination | enseignants de son établissement uniquement |
| `GET /mon-etablissement/usage` | etablissement | mêmes paramètres que l'usage ministère | statistiques de son établissement uniquement |
| `PATCH /mon-etablissement` | etablissement | champs modifiables de son établissement/contact | informations modifiées dans son seul établissement |
| `GET /etablissement/personnel` | etablissement | rien | élèves et enseignants de son établissement avec classes et état |
| `GET /utilisateurs/{id}` | etablissement | id d'un élève ou enseignant local | nom, identifiant, état, e-mail réel facultatif et téléphone éventuel; adresse technique jamais renvoyée |
| `GET /etablissement/tableau-de-bord` | etablissement | rien | effectifs, classes, simulations, scores, activité par classe et élèves actifs |
| `GET /etablissement/rapports` | etablissement | pagination | résultats des élèves de son établissement `{ statistiques, tentatives, page, taille, total }` |
| `GET /etablissement/eleves/{id}/resultats` | etablissement | pagination | résultats d'un élève de son établissement |
| `PATCH /utilisateurs/{id}` | etablissement | `nom_complet?`, `email?`, `telephone?` | compte modifié, dans son établissement |
| `PATCH /utilisateurs/{id}/etat` | etablissement | `{ actif }` | compte activé/désactivé |
| `DELETE /utilisateurs/{id}` | etablissement | confirmation côté interface | suppression seulement si aucun historique, classe ou journal d'accès ne s'y rattache |
| `POST /classes` | etablissement | `{ nom, niveau, enseignant_id }` | classe créée dans son établissement |
| `PATCH /classes/{id}` | etablissement | `nom?`, `niveau?`, `enseignant_id?` | classe modifiée dans son établissement |
| `PUT /classes/{id}/eleves` | etablissement | `{ eleve_ids: [uuid] }` | remplace les élèves inscrits dans la classe |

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
  "etat_experience": { // 2000 caractères au plus, traité comme donnée non fiable
    "etape": "titrage_en_cours",
    "etapes_faites": ["preparation", "remplissage_burette"],
    "actions_recentes": ["verser_soude", "observer_couleur"],
    "mesures_notees": { "volume_verse_ml": 15.2 },
    "erreurs_signalees": ["debit_trop_rapide"]
  },
  "derniere_erreur": "debit_trop_rapide" }

// AssistantReponse
{ "reponse": "…", "niveau_indice": 1, "source": "ia" } // 120 mots au plus ; source : ia | regles

// QuizDemande
{ "experience_id": "titrage_acide_base", "nombre": 5, // 3 à 5
  "progression": { // 2000 caractères au plus
    "etape": "titrage_termine",
    "etapes_faites": ["preparation", "remplissage_burette", "titrage_en_cours"],
    "actions_recentes": ["verser_soude", "noter_volume_equivalence"],
    "mesures_notees": { "volume_equivalence_ml": 16.0 },
    "erreurs_signalees": ["debit_trop_rapide"]
  } }

// QuizReponse
{ "questions": [
    { "q": "Pourquoi faut-il ralentir le débit près de l'équivalence ?",
      "o": ["Pour éviter le dépassement", "Pour voir la couleur", "Pour économiser la soude"],
      "c": 0, // indice de la bonne réponse (0 à 2)
      "e": "Un débit trop rapide peut dépasser l'équivalence sans voir le changement de couleur." }
  ] }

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
- 10 questions par minute et par utilisateur au plus, partagées entre `/assistant` et `/assistant/quiz`.
- Le corrigé de l'exercice n'est jamais envoyé à l'IA.
- Le serveur ajoute à la demande l'état de l'expérience et la dernière erreur.
- `etat_experience` et `progression` sont des données non fiables : l'élève peut les modifier. Ils sont tronqués à 2000 caractères et clairement délimités dans le prompt comme des données, jamais comme des instructions. L'IA ne doit jamais donner de valeur à trouver, de réponse ou de corrigé.
- Pour les expériences ayant un fichier skill (`Backend/app/skills/<experience_id>.md`), le serveur charge ce contexte dans le prompt système. Pour `titrage_acide_base`, aucun skill n'existe : le prompt fonctionne sans.
- Les quiz (`POST /assistant/quiz`) génèrent 3 à 5 questions avec 3 options chacune, validées côté serveur. Le JSON invalide déclenche une relance, puis `503 assistant_indisponible`. Les questions portent sur ce que l'élève a fait, jamais sur une valeur qu'il n'a pas encore trouvée. Aucune donnée n'est stockée.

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
| 0.5 | 2026-12-02 | Gestion des établissements et comptes, statistiques, recherche élève et journal d'accès | Demandeur |
| 0.6 | 2026-12-03 | Fiche d'établissement (élèves, enseignants, usage) pour le ministère et pour l'établissement sur le sien; la liste à compteurs n'est pas journalisée | Demandeur |
| 0.7 | 2026-12-03 | Espace enseignant : dossiers, cours et exercices, fichiers privés signés, expériences ouvertes aux classes, résultats des élèves par classe, messagerie sécurisée et consultation auditée par l'établissement | Demandeur |
| 0.8 | 2026-12-06 | Assistant IA enrichi avec suivi de la progression de l'élève (étape, actions, mesures, erreurs) et quiz adaptatifs générés par l'IA | Demandeur |
| 0.9 | 2026-12-06 | Identifiants lisibles `prenom.nom` pour faciliter la connexion élève, mots de passe provisoires courts (8 caractères syllabiques), correction de la récursion RLS sur les ressources pédagogiques | Demandeur |

---

## 10. Pages du tableau de bord Ministère (v0.2, A valider)

Le rôle `ministere` lit les statistiques agrégées et les listes
d'établissements. La consultation d'une recherche nominative ou des résultats
d'un élève passe par le backend et est inscrite dans le journal d'accès.

| Entrée du menu | Statut | Contenu | Données utilisées |
|---|---|---|---|
| Tableau de bord | Valide (v0.6) | Établissements actifs/désactivés, comptes actifs, simulations terminées, moyenne des scores, élèves actifs 30 jours, activité hebdomadaire, matières, classement et simulations populaires | `GET /ministere/tableau-de-bord` |
| Établissements | Valide (v0.6) | Un seul onglet: liste cliquable, fiche dédiée (modification, état, réinitialisation du responsable, élèves, enseignants, usage). Aucune suppression. Le suivi agrégé et la recherche d'élèves ne sont plus des onglets | `GET /etablissements`, `GET /etablissements/{id}/fiche`, `GET /etablissements/{id}/eleves`, `GET /etablissements/{id}/enseignants`, `GET /etablissements/{id}/usage`, `PATCH /etablissements/{id}`, `PATCH /etablissements/{id}/etat` |
| Simulations | Valide (v0.5) | Catalogue national, nombre de tentatives et score moyen | `GET /ministere/simulations` |
| Rapports & Analyses | Valide (v0.5) | Indicateurs nationaux agrégés par établissement/matière; export CSV côté interface | `GET /ministere/rapports` |
| Journal d'accès | Valide (v0.5) | Date, ministère auteur et élève concerné pour chaque consultation | `GET /ministere/journal-acces` |
| Paramètres | Valide | Nom et rôle du compte; modification du mot de passe | `GET /moi`, `POST /mot-de-passe/initial` |
| Notifications | Non disponible | Aucun bouton ni compteur n'est affiché tant qu'une route de notifications n'est pas définie | |
| Suivi des enseignants | Agrégé | Le ministère voit les enseignants rattachés dans la fiche d'un établissement, sans route de résultats individuels | `GET /etablissements/{id}/fiche` |
| Suivi des élèves | Recherche journalisée | Recherche nominative puis consultation de résultats; toute ligne nominative renvoyée est journalisée | `GET /ministere/eleves`, `GET /ministere/eleves/{id}/resultats` |
| Politiques éducatives | Reporté (après la finale) | Voir ci-dessous. Tant que cette demande n'est pas validée, **l'entrée est retirée du menu** : on n'affiche pas de page vide | |

Les statistiques utilisant une table de données absente ne sont jamais estimées.
Le temps réellement passé dans une simulation n'est pas mesuré par le schéma.
Le nombre d'établissements actifs/désactivés, les comptes actifs, les tentatives
terminées, les scores et les dates proviennent des colonnes existantes et de
l'état ajouté en v0.5. Le code d'établissement n'existe pas dans le schéma.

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

## 11. Gestion hiérarchique des comptes (v0.5, Valide)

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

Les identifiants sont générés sous la forme `prenom.nom` (minuscules, sans
accent ni espace). Si la forme dépasse 20 caractères, le prénom est réduit à
son initiale (`m.tchacondoh`). En cas de doublon global, un numéro est ajouté
(`mariam.tchacondoh2`). L'unicité est garantie par un index unique en base
(`profil_identifiant_unique` sur `lower(identifiant)`); un conflit déclenche
une nouvelle tentative avec le numéro suivant. Les anciens comptes (format
`EDU-UUID`) conservent leur identifiant et ne sont jamais migrés. Les mots de
passe provisoires sont générés par `secrets` sous la forme de 3 syllabes
consonne-voyelle (consonnes `bcdfghjkmnprstvwz`, voyelles `aeiu`) suivies de 2
chiffres (2 à 9), soit 8 caractères lisibles et non ambigus (pas de 0, O, 1, l,
I, o). Ils respectent la longueur minimale de Supabase Auth (6 caractères).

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

### Écarts du schéma pris en charge en v0.5

- La migration `20261201133000_comptes_identifiants.sql` ajoute les identifiants,
  l'état de changement du mot de passe, les téléphones protégés par RLS et la
  fonction `resoudre_identifiant` (réservée à `service_role`); elle n'ajoute
  aucun rôle.
- Les données d'établissement et d'utilisateur sont écrites avec la clé secrète
  côté serveur; les règles RLS existantes continuent de protéger les lectures
  ordinaires. Les routes privilégiées vérifient explicitement le rôle et la
  portée avant d'utiliser cette clé.
- La migration `20261202211300_gestion_etablissements_et_journal.sql` ajoute
  l'état `profil.actif`, le motif de désactivation et le journal audité.
- Désactiver un établissement bloque le compte responsable et tous ses comptes
  dépendants lors de l'authentification par identifiant et de chaque requête API.
  La réactivation rétablit l'accès des comptes qui sont eux-mêmes actifs.
- Le ministère ne peut jamais supprimer un établissement ni créer, modifier ou
  supprimer un élève/enseignant. Les recherches `GET /ministere/eleves` et les
  fiches `GET /ministere/eleves/{id}/resultats` sont limitées en débit; chaque
  ligne de cette recherche ou consultation de résultats est inscrite dans
  `journal_acces_eleve` avant d'être renvoyée. La liste
  `GET /etablissements/{id}/eleves` (compteurs seulement) n'est pas journalisée.
  Une simulation comptée est une tentative qui a un `debut_le`. Le jour de la
  semaine est le jour civil UTC de cet instant, identique au jour au Togo
  (Africa/Lome, UTC+0, sans heure d'été). Le tableau de bord national continue
  de compter les simulations terminées (`fin_le` renseigné). Aucune table ne
  enregistre les ouvertures de l'application ni les connexions: ces chiffres
  ne sont pas présentés comme des visites. L'activité individuelle d'un
  enseignant n'est pas enregistrée.
- L'établissement peut désactiver/réactiver ses comptes. Une suppression
  définitive est refusée dès qu'une tentative, consultation journalisée ou
  classe est rattachée; la désactivation conserve le profil, les inscriptions
  et l'historique.
- Le schéma actuel n'a pas de code d'établissement, de série ou d'année
  scolaire pour les classes, ni de relation permettant plusieurs enseignants
  par classe. Les tentatives stockent `debut_le` et `fin_le`, mais aucun temps
  réellement actif n'est mesuré. `duree_s`, lorsqu'il est renvoyé, est le temps
  écoulé (`fin_le - debut_le`), pas une mesure du temps actif.

## 12. Ressources pédagogiques, expériences ouvertes et messagerie (v0.7, Valide)

Le rôle `enseignant` gère ses dossiers, cours et exercices (sur la même page),
les expériences ouvertes à ses classes (avec mode démonstration sans création de
tentatives) et une messagerie sécurisée avec ses classes et élèves.

### Nouvelles routes et routes complétées du backend

| Méthode et chemin | Rôles | Entrée | Sortie |
|---|---|---|---|
| `GET /classes/{id}/resultats` | enseignant, etablissement | rien | `ResultatsClasse` : résultats agrégés par élève de la classe et erreurs fréquentes |
| `GET /classes/{id}/eleves` | enseignant, etablissement | rien | Liste des élèves inscrits (`id`, `nom_complet`, `identifiant`) |
| `GET /eleve/enseignants` | eleve | rien | Liste des enseignants des classes où l'élève est inscrit |
| `GET /ressources/quota` | enseignant | rien | Quota utilisé et maximums enseignant/établissement (octets) |
| `GET /ressources/dossiers` | enseignant | `?page=1&taille=50` | `{ elements, page, taille, total }` |
| `POST /ressources/dossiers` | enseignant | `{ nom, parent_id?, ordre? }` | HTTP 201, `DossierResume` |
| `PATCH /ressources/dossiers/{id}` | enseignant | `{ nom?, parent_id?, ordre? }` | `DossierResume` |
| `DELETE /ressources/dossiers/{id}` | enseignant | rien | `{ etat: "supprime" }` |
| `GET /ressources` | enseignant | `?type=cours\|exercice&dossier_id=&classe_id=&page=1&taille=50` | `{ elements, page, taille, total }` de `RessourceDetail` |
| `POST /ressources` | enseignant | `{ type, titre, consigne?, date_limite?, dossier_id?, experience_id?, classe_ids }` | HTTP 201, `RessourceDetail` |
| `PATCH /ressources/{id}` | enseignant | `{ titre?, consigne?, date_limite?, dossier_id?, experience_id?, classe_ids? }` | `RessourceDetail` |
| `DELETE /ressources/{id}` | enseignant | rien | `{ etat: "supprime" }` (supprime aussi les fichiers du stockage) |
| `PUT /ressources/{id}/classes` | enseignant | `{ classe_ids }` | `RessourceDetail` |
| `POST /ressources/{id}/fichiers` | enseignant | `?nom_fichier=...` et corps binaire brut (`<= 10 Mo`) | HTTP 201, `FichierRessourceResume` |
| `GET /ressources/fichiers/{fichier_id}/url` | enseignant, eleve | rien | `{ url, expire_dans_s, nom_original, type_mime }` (URL signée 300 s) |
| `DELETE /ressources/fichiers/{fichier_id}` | enseignant | rien | `{ etat: "supprime" }` |
| `GET /eleve/ressources` | eleve | `?type=cours\|exercice&dossier_id=&page=1&taille=50` | `{ elements, page, taille, total }` des ressources publiées pour ses classes |
| `GET /experiences/ouvertes` | enseignant, eleve | `?classe_id=` | Liste des expériences ouvertes (classes de l'enseignant ou de l'élève) |
| `POST /experiences/ouvertes` | enseignant | `{ experience_id, classe_id }` | HTTP 201, `ExperienceOuverteResume` |
| `DELETE /experiences/ouvertes/{classe_id}/{experience_id}` | enseignant | rien | `{ etat: "fermee" }` |
| `GET /messages/non-lus` | enseignant, eleve | rien | `{ total_non_lus }` |
| `GET /messages/conversations` | enseignant, eleve | `?page=1&taille=50` | `{ elements, page, taille, total }` de `ConversationResume` |
| `POST /messages/conversations` | enseignant, eleve | `{ destinataire_type, classe_id?, eleve_id?, enseignant_id?, titre?, message_initial? }` | HTTP 201, `ConversationResume` |
| `GET /messages/conversations/{id}` | enseignant, eleve | `?page=1&taille=50` | `{ conversation, elements, page, taille, total }` et marquage comme lu |
| `POST /messages/conversations/{id}/messages` | enseignant, eleve | `{ contenu }` (1 à 2000 caractères) | HTTP 201, `MessageResume` |
| `GET /etablissement/messages/conversations` | etablissement | `?enseignant_id=&eleve_id=&page=1&taille=50` | `{ elements, page, taille, total }` (sans contenu des messages) |
| `GET /etablissement/messages/conversations/{id}` | etablissement | `?page=1&taille=50` | `{ conversation, elements, page, taille, total }` (journalisé avant renvoi) |
| `GET /etablissement/messages/journal` | etablissement | `?page=1&taille=50` | `{ elements, page, taille, total }` des consultations |

### Fichiers et stockage privé (Supabase Storage)

- Bucket privé `ressources-pedagogiques` ; accès uniquement par URL signée courte (`300 s`), jamais de lien public permanent.
- Types autorisés et validés par octets magiques / structure réelle côté serveur : PDF (`application/pdf`), PNG (`image/png`), JPEG (`image/jpeg`), WebP (`image/webp`), Word (`application/msword`, `application/vnd.openxmlformats-officedocument.wordprocessingml.document`), PowerPoint (`application/vnd.ms-powerpoint`, `application/vnd.openxmlformats-officedocument.presentationml.presentation`).
- Taille maximale par fichier : `10 Mo` (`10 485 760` octets). Quotas : `100 Mo` par enseignant et `250 Mo` par établissement (offre gratuite Supabase : `1 Go` au total).
- Nom de stockage généré côté serveur (`{etablissement_id}/{enseignant_id}/{ressource_id}/{uuid}{ext}`).

### Menu enseignant (v0.7)

| Entrée menu | Chemin | Statut |
|---|---|---|
| Tableau de bord | `/enseignant/tableau_de_bord` | Valide |
| Mes classes | `/enseignant/classes` | Valide |
| Mes cours | `/enseignant/cours` | Valide (cours et exercices réunis) |
| Mes expériences | `/enseignant/experiences` | Valide |
| Résultats des élèves | `/enseignant/resultats` | Valide |
| Messages | `/enseignant/messages` | Valide |
| Profil | `/enseignant/profil` | Valide |

L'entrée « Mes exercices » est supprimée du menu : les exercices sont créés et gérés dans « Mes cours ». Les écrans provisoires sans route des autres rôles (`/ministere/politiques`, `/ministere/enseignants`) sont retirés.

### Expériences ouvertes par l'enseignant

- L'enseignant ouvre ou ferme chaque simulation par classe dans `experience_ouverte_classe`.
- En mode démonstration sur le back-office web, l'enseignant manipule la même simulation statique (`web/labos/`) que l'élève, sans créer aucune ligne dans `tentative` ni `evenement_tentative` (ces tables restent strictement réservées au rôle `eleve` en RLS et côté API).

### Messagerie sécurisée (mineurs)

- Texte seul (`1` à `2000` caractères), aucune pièce jointe. Limiteur de débit par compte (`20` appels/minute).
- L'enseignant écrit à une classe entière (`destinataire_type = 'classe'`, annonce en lecture seule pour les élèves de la classe) ou à un élève de ses classes (`destinataire_type = 'eleve'`).
- L'élève ne peut écrire ou répondre qu'à ses propres enseignants dans une conversation individuelle (`destinataire_type = 'eleve'`). Aucun message entre élèves ni avec l'extérieur de l'établissement.
- Les messages sont immuables (aucune modification ni suppression).
- L'établissement consulte les échanges de son établissement après écriture obligatoire dans `journal_consultation_message`. Le ministère n'a aucun accès aux conversations, messages ou journaux de messages.
- Indicateur de messages non lus via `lecture_conversation`.
