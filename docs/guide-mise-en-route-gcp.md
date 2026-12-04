# Mise en route de Google Cloud et BigQuery

> Guide pas à pas du jalon 3, écrit pour quelqu'un qui découvre Google Cloud. Compter 30 à 45 minutes. Chaque étape dit **quoi faire**, puis **pourquoi**.

## Vocabulaire en 6 mots

- **Projet Google Cloud** : le conteneur de tout ce qu'on crée (bases, comptes, factures). Il a un **nom** libre et un **identifiant** unique (par exemple `mpt-analytics-481207`), que les commandes utilisent.
- **BigQuery** : l'entrepôt de données de Google. On y range des tables et on les interroge en SQL.
- **Dataset** : un dossier de tables dans BigQuery (l'équivalent d'un schéma Postgres).
- **Compte de service** : un compte technique, sans humain derrière, utilisé par un programme (dbt, GitHub Actions, Claude). On lui donne seulement les droits nécessaires.
- **IAM** (Identity and Access Management) : le système de droits de Google Cloud : *qui* (un compte) a *quel rôle* (un paquet de permissions) sur *quoi* (le projet ou un dataset).
- **Cloud Shell** : un terminal Linux dans le navigateur, déjà connecté à ton compte, avec `gcloud`, `bq`, `git` et Python installés. Rien à installer sur ton PC Windows.

## Étape 1 : créer le projet

1. Ouvrir [console.cloud.google.com](https://console.cloud.google.com) avec ton compte Google.
2. En haut à gauche, cliquer sur le sélecteur de projet, puis **Nouveau projet**.
3. Nom : `mpt-analytics`. Laisser « Aucune organisation ». Créer.
4. **Noter l'identifiant du projet** affiché sous le nom (il peut avoir un suffixe en chiffres). Il servira partout ci-dessous, noté `ID_DU_PROJET`.

*Pourquoi* : un projet dédié isole les coûts et les droits du portfolio de tout le reste.

## Étape 2 : facturation et alerte de budget

1. Menu ☰ → **Facturation** → associer le projet à un compte de facturation (en créer un avec une carte si besoin ; Google propose souvent un crédit d'essai).
2. Toujours dans Facturation : **Budgets et alertes** → **Créer un budget**.
   - Portée : le projet `mpt-analytics` uniquement.
   - Montant : 5 € par mois.
   - Seuils d'alerte : 50 %, 90 %, 100 %. Les e-mails partent vers ton adresse.

*Pourquoi* : sans facturation, BigQuery fonctionne en « bac à sable » et **efface les tables après 60 jours**, incompatible avec nos 25 mois de conservation. À nos volumes (quelques centaines de milliers de lignes), on reste dans la gratuité mensuelle : 10 Go stockés et 1 To de données lues. L'alerte prévient si quelque chose dérape, elle ne coupe rien.

## Étape 3 : tout créer d'un coup avec le script

1. En haut à droite de la console, cliquer sur l'icône **Activer Cloud Shell** (`>_`). Un terminal s'ouvre en bas.
2. Copier ces lignes (en remplaçant `ID_DU_PROJET`) :

```bash
git clone https://github.com/LPL934/mpt-analytics.git
cd mpt-analytics
git checkout claude/project-thread-yqfzx1
bash scripts/bq_setup.sh ID_DU_PROJET
```

Si Cloud Shell demande d'autoriser l'accès, accepter. Le script affiche 5 étapes et se termine par la liste des datasets.

*Ce que fait le script* ([scripts/bq_setup.sh](../scripts/bq_setup.sh), à lire, il est commenté) :

| Étape | Effet |
| --- | --- |
| 1 | active les API BigQuery et IAM |
| 2 | crée 10 datasets à Paris (`europe-west9`) : `raw_real`, `raw_simulated`, `hypotheses`, `staging`, `marts`, `marts_public`, et leurs copies `dev_*` pour le développement |
| 3 | crée deux comptes de service, `dbt-runner` (production, jalon 4) et `claude-dev` (moi), avec le droit de lancer des requêtes |
| 4 | donne à chacun l'accès à ses datasets seulement ; `claude-dev` n'a **aucun** accès à `raw_real` ni à la production |
| 5 | crée les tables brutes vides, à partir de `contracts/raw_tables.yaml` |

Le script peut être relancé sans risque : il ne recrée pas ce qui existe.

## Étape 4 : me donner la clé de `claude-dev`

Une **clé** est un fichier qui permet à un programme de se connecter avec un compte de service. Celle-ci ne donne accès qu'au simulé et aux datasets de développement.

Toujours dans Cloud Shell :

```bash
gcloud iam service-accounts keys create /tmp/claude-dev.json \
  --iam-account=claude-dev@ID_DU_PROJET.iam.gserviceaccount.com
base64 -w0 /tmp/claude-dev.json; echo
```

La deuxième commande affiche une longue ligne de caractères : c'est la clé, encodée sur une seule ligne (le format **base64**) pour pouvoir la coller dans un champ de texte sans abîmer les guillemets du fichier JSON.

1. Copier cette ligne.
2. Dans Claude : **Project settings** → **Cloud environment** → roue dentée de l'environnement → **Environment variables**, ajouter :

```
GCP_PROJECT_ID=ID_DU_PROJET
GCP_SA_KEY_B64=la-ligne-copiée
```

3. Effacer la clé de Cloud Shell : `rm /tmp/claude-dev.json`.
4. **Ne jamais coller la clé dans le chat**, ni dans un fichier du dépôt.

Si Google refuse la création de la clé (« la création de clés de compte de service est désactivée »), c'est une règle de sécurité du compte : on fera sans, tu lanceras les commandes de l'étape 5 et tu me renverras la sortie.

Pour révoquer la clé plus tard : IAM et administration → Comptes de service → `claude-dev` → Clés → supprimer.

## Étape 5 (facultative) : lancer le pipeline toi-même

Dans Cloud Shell, depuis le dossier `mpt-analytics` :

```bash
python3 -m venv .venv && source .venv/bin/activate
pip install -r requirements.txt
export GCP_PROJECT_ID=ID_DU_PROJET

# 1. Générer onze mois simulés et les charger dans raw_simulated (environ une minute)
python scripts/load_simulated.py --project $GCP_PROJECT_ID --start 2026-01-01

# 2. Construire et tester l'entrepôt (cible dev : datasets dev_*, simulé seulement)
cd dbt
dbt build --profiles-dir .
```

`dbt build` enchaîne, dans l'ordre des dépendances : chargement des seeds, création des vues et tables, et tests. À la fin, il affiche le nombre de modèles créés, de tests réussis, d'avertissements (WARN) et d'erreurs (ERROR). Des avertissements sont attendus : ils signalent les anomalies que le simulateur injecte exprès (doublons et statuts orphelins).

Pour voir la documentation et le graphe de lignage :

```bash
dbt docs generate --profiles-dir .
dbt docs serve --profiles-dir . --port 8080
```

puis, dans Cloud Shell, bouton **Aperçu sur le Web** → port 8080.

## Et après ?

- Jalon 4 : le pipeline quotidien (GitHub Actions) utilisera `dbt-runner`, avec la cible `prod`, et remplira `raw_real` depuis le produit.
- Jalon 5 : Power BI se connectera à BigQuery avec ton propre compte Google (connecteur « Google BigQuery » de Power BI Desktop).
