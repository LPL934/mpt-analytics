# Mise en route du pipeline quotidien

> Guide pas à pas du jalon 4, pour Lucas. Compter 30 minutes. Chaque étape dit **quoi faire**, puis **pourquoi**. Le fonctionnement est décrit dans [pipeline.md](pipeline.md).

**Règle d'or : aucun mot de passe dans le chat, ni dans un fichier du dépôt.** Il va directement de Supabase aux secrets GitHub.

## Vocabulaire en 6 mots

- **Rôle PostgreSQL** : un utilisateur de la base. `analytics_reader` existe déjà, il ne peut lire que les vues pseudonymisées du schéma `analytics`. Il lui manque un mot de passe pour pouvoir se connecter.
- **Pooler** : un intermédiaire qui gère les connexions à la base. Celui de Supabase accepte les connexions IPv4, celles qu'utilise GitHub.
- **DSN** : l'adresse de connexion complète à la base, sur une ligne : `postgresql://utilisateur:motdepasse@serveur:port/base`.
- **Environnement GitHub** : un coffre de secrets et de variables, réservé à certaines branches.
- **Secret / variable** : un secret est masqué partout (même dans les journaux) ; une variable est visible, pour les valeurs non sensibles.
- **Fédération d'identité** : Google fait confiance aux jetons que GitHub signe pour ce dépôt. Pas de clé à stocker.

## Étape 1 : donner un mot de passe à `analytics_reader` (Supabase)

1. Ouvrir [supabase.com/dashboard](https://supabase.com/dashboard), projet **Mapetitetournée** (la production), puis **SQL Editor**.
2. Générer un mot de passe aléatoire : lancer
   ```sql
   select encode(extensions.gen_random_bytes(24), 'hex') as mot_de_passe;
   ```
   Copier la valeur (48 caractères, chiffres et lettres a à f). Garde-la dans un endroit sûr le temps de l'étape 3 (un gestionnaire de mots de passe, pas un fichier texte).
3. Nouvelle requête, en collant la valeur à la place de `COLLER_ICI` :
   ```sql
   alter role analytics_reader with login password 'COLLER_ICI' connection limit 2;
   ```
4. Effacer cette requête de l'éditeur (le SQL Editor garde un historique).

*Pourquoi* : le rôle existait sans pouvoir se connecter (`NOLOGIN`), par sécurité, en attendant ce jalon. `connection limit 2` empêche qu'il ouvre plus de deux connexions, même en cas d'abus. Le mot de passe est en hexadécimal pour ne contenir aucun caractère spécial à échapper dans une adresse.

## Étape 2 : construire l'adresse de connexion (DSN)

1. Dans Supabase, bouton **Connect** en haut de la page du projet → onglet **Connection String** → **Session pooler**.
2. L'adresse affichée ressemble à :
   ```
   postgresql://postgres.vpdkqzdrmduktrntcrzl:[YOUR-PASSWORD]@aws-0-eu-west-1.pooler.supabase.com:5432/postgres
   ```
3. Remplacer **`postgres.`** au début par **`analytics_reader.`** (garder le point et l'identifiant du projet), et `[YOUR-PASSWORD]` par le mot de passe de l'étape 1. Ajouter `?sslmode=require` à la fin :
   ```
   postgresql://analytics_reader.vpdkqzdrmduktrntcrzl:MOTDEPASSE@aws-0-eu-west-1.pooler.supabase.com:5432/postgres?sslmode=require
   ```
   Garder le nom de serveur affiché chez toi (il peut commencer par `aws-1-`).

*Pourquoi* : le **session pooler** fonctionne en IPv4 (la connexion directe de Supabase est en IPv6, que GitHub Actions ne sait pas joindre). Le suffixe `.vpdkqzdrmduktrntcrzl` dit au pooler à quel projet s'adresser. `sslmode=require` chiffre la connexion.

## Étape 3 : créer l'environnement `production` dans GitHub

1. Ouvrir le dépôt [github.com/LPL934/mpt-analytics](https://github.com/LPL934/mpt-analytics) → **Settings** → **Environments** → **New environment**, nom : `production`.
2. **Deployment branches and tags** → **Selected branches and tags** → **Add deployment branch or tag rule** → `main`.
3. **Environment secrets** → **Add environment secret** : nom `SUPABASE_ANALYTICS_DSN`, valeur : l'adresse complète de l'étape 2.
4. Tu peux maintenant effacer le mot de passe de ton gestionnaire : s'il faut le changer un jour, on en génère un nouveau (étape 1).

*Pourquoi* : un secret d'**environnement** limité à `main` ne peut pas être lu par une PR ni par un fork, alors qu'un secret de dépôt est accessible à tout workflow du dépôt.

## Étape 4 : relier GitHub à Google Cloud (Cloud Shell)

1. [console.cloud.google.com](https://console.cloud.google.com), projet `mpt-analytics`, icône **Activer Cloud Shell** (`>_`).
2. Copier (en remplaçant `ID_DU_PROJET`) :
   ```bash
   [ -d mpt-analytics ] || git clone https://github.com/LPL934/mpt-analytics.git
   cd mpt-analytics
   git fetch origin && git checkout main && git pull
   bash scripts/gcp_pipeline_setup.sh ID_DU_PROJET
   ```
3. Le script affiche 4 étapes puis trois valeurs. Les recopier dans GitHub : **Settings → Environments → production → Environment variables → Add environment variable** :
   - `GCP_PROJECT_ID`
   - `GCP_WIF_PROVIDER`
   - `GCP_SERVICE_ACCOUNT`

*Ce que fait le script* ([scripts/gcp_pipeline_setup.sh](../scripts/gcp_pipeline_setup.sh), commenté) :

| Étape | Effet |
| --- | --- |
| 1 | active deux API Google (échange de jetons) |
| 2 | crée un **pool d'identités** `github` et un **fournisseur** qui accepte les jetons GitHub de ce dépôt seulement, sur `main` et dans l'environnement `production` |
| 3 | autorise ce dépôt à emprunter l'identité de `dbt-runner` |
| 4 | donne à `dbt-runner` le droit d'écrire dans `raw_real` (il ne pouvait que lire) |

Le script fonctionne une fois la PR du jalon 4 fusionnée (il est sur `main`). Il peut être relancé sans risque.

## Étape 5 : premier lancement

1. Onglet **Actions** du dépôt → **Pipeline quotidien** → **Run workflow** → cocher **Essai** → **Run workflow**.
   L'essai se connecte à Supabase et à Google, extrait et contrôle, sans rien écrire. En fin de run, le résumé affiche un tableau de comptages.
2. Si l'essai est vert : relancer **sans** cocher Essai. Compter 3 à 5 minutes. Le run charge `raw_real` puis construit la production.
3. M'envoyer le lien du run (ou une capture du résumé) : je vérifie les comptages et les avertissements. Le journal ne contient aucune donnée, seulement des nombres.

Ensuite, le pipeline tourne seul chaque nuit vers 5 h 20 (heure de Paris, 6 h 20 en été). Un e-mail de GitHub te prévient en cas d'échec.

## Revenir en arrière

- Couper le pipeline : **Actions → Pipeline quotidien → ⋯ → Disable workflow**.
- Couper l'accès à Supabase : `alter role analytics_reader nologin;` dans le SQL Editor.
- Couper l'accès à Google : IAM et administration → Fédération d'identité de charge de travail → pool `github` → désactiver.
