# Serveur EduLab AI (FastAPI)

## Lancer
    cd backend
    pip install -r requirements-dev.txt
    cp .env.example .env      # puis remplir (ne jamais commiter .env)
    export $(grep -v '^#' .env | xargs)
    python -m uvicorn app.main:app --reload
Documentation interactive : http://localhost:8000/docs

## Assistant Gemini
Créer une clé API dans [Google AI Studio](https://aistudio.google.com/apikey),
puis la définir dans `GEMINI_API_KEY` dans le `.env` du backend. Le modèle par
défaut est `gemini-3.5-flash-lite`, accessible dans le niveau gratuit selon les
quotas et les disponibilités de Google ; `GEMINI_MODEL` permet de le remplacer.
La clé doit rester côté serveur et ne jamais être ajoutée au frontend.
Le niveau gratuit peut utiliser les contenus soumis pour améliorer les produits
Google : ne transmettez pas de données personnelles ou sensibles d'élèves.

## Préparer Supabase
Dans le SQL Editor de Supabase, exécuter une seule fois
[`20261125140000_schema_rls.sql`](../supabase/migrations/20261125140000_schema_rls.sql).
Le script crée les tables, les règles RLS et les vues statistiques utilisées par l'API.
Il publie aussi les dix définitions de `Simulations/packages/labo_core` dans
`public.experience`, avec leurs règles de sécurité et conseils, et réserve
`tentative.resultat` aux comptes rendus des simulations.
Appliquer ensuite, dans l'ordre, la migration
[`20261201133000_comptes_identifiants.sql`](../supabase/migrations/20261201133000_comptes_identifiants.sql).
Appliquer également
[`20261202140000_vue_stats_ministere.sql`](../supabase/migrations/20261202140000_vue_stats_ministere.sql)
pour (re)créer explicitement la vue agrégée utilisée par le tableau de bord du
ministère. L'ordre est important : exécuter d'abord le schéma initial, puis les
migrations horodatées suivantes. Puis appliquer
[`20261202150000_ministere_lit_etablissements.sql`](../supabase/migrations/20261202150000_ministere_lit_etablissements.sql)
pour autoriser le ministère à lire la liste des établissements via son jeton
utilisateur; les créations de comptes restent réservées au backend avec la clé
service. La vue ne lit que les tentatives agrégées par établissement et matière
et n'expose aucun nom d'élève.
Créer le premier utilisateur du ministère dans Supabase Authentication, puis
exécuter [`seed_ministere.sql`](../supabase/seed_ministere.sql) dans le SQL Editor en
remplaçant les valeurs d'exemple. Les comptes d'établissement, d'enseignant et
d'élève sont ensuite créés par les routes sécurisées de l'API.

Dans Render, définir `SUPABASE_CLE_SERVICE` avec la clé secrète Supabase. Elle
n'est utilisée que par le backend pour les opérations privilégiées de gestion
des comptes et la résolution de l'identifiant lors de la connexion; elle ne
doit jamais être ajoutée au client Flutter. Son absence n'empêche pas le
démarrage de l'API ni les routes qui fonctionnent avec `SUPABASE_CLE_ANON` et le
jeton de l'utilisateur. Les rôles sont `eleve`, `enseignant`, `etablissement`
et `ministere`; `ministere` est le sommet de la hiérarchie et a
`etablissement_id = null`.
Les e-mails sont facultatifs pour les comptes `eleve` et `enseignant`; sans
adresse fournie, l'API génère un e-mail Auth technique sous
`comptes.edulab.invalid`, sans jamais le renvoyer au client. Vérifier que
Supabase Auth accepte ce domaine avant de créer ces comptes.
En production, définir `CORS_ORIGINES` dans `.env` avec les origines exactes du
back-office et du mobile web (séparées par des virgules).

## Vérifier : une seule commande
    make check
Lance les tests et vérifie que `openapi.json` est à jour (sinon : `make openapi`).

## Tester les règles RLS (obligatoire avant de livrer une migration)
Il faut un PostgreSQL de test (superutilisateur) et le programme `psql` :
    RLS_DATABASE_URL=postgresql://postgres:motdepasse@127.0.0.1:5432/postgres make check
Une base jetable est créée puis supprimée. Sans cette variable, `make check` affiche un avertissement.
