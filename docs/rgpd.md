# Fiche RGPD du traitement analytique

> Jalon 0. Cette fiche décrit le traitement « mesure et amélioration du service » réalisé dans l'entrepôt analytique. Elle sert de base à l'entrée correspondante du registre des traitements et à la mise à jour de la politique de confidentialité du site (jalon 2).

| Rubrique | Contenu |
| --- | --- |
| Responsable de traitement | Éditeur de Ma Petite Tournée |
| Finalité | Mesurer l'usage et la qualité du service (livraisons, efficacité des tournées, activation, rétention, satisfaction) pour l'améliorer ; démontrer des méthodes d'analyse et d'IA sur ces mesures. |
| Base légale | Intérêt légitime de l'éditeur à améliorer son service, avec des données minimisées et pseudonymisées. Pour l'identifiant d'appareil des utilisateurs sans compte : consentement, recueilli par le bandeau existant (`mpt-consent-v1`, catégorie « mesure d'audience »). |
| Personnes concernées | Utilisateurs avec compte (membres d'espaces entreprise), livreurs (indirectement, via les tournées), utilisateurs sans compte ayant consenti, répondants au questionnaire. |
| Données traitées | Voir `docs/inventaire-donnees.md`. Aucun nom, adresse, coordonnée GPS, e-mail ni téléphone. Identifiants remplacés par un HMAC-SHA256 avec un sel secret conservé côté produit. |
| Destinataires | L'éditeur. Sous-traitants : Google Cloud (BigQuery, région `europe-west9`, Paris), GitHub (exécution du pipeline, aucune donnée réelle stockée), Anthropic (API Claude : texte de retours filtré et chiffres agrégés uniquement). |
| Transferts hors UE | Entrepôt dans l'UE. L'appel à l'API Claude implique un transfert vers les États-Unis : limité à des textes filtrés et à des agrégats, à couvrir par les garanties contractuelles du fournisseur (à vérifier au jalon 9). |
| Durée de conservation | Validé le 3 décembre 2026 : données détaillées 25 mois glissants ; agrégats sans identifiant (au moins 5 espaces par groupe) sans limite. |
| Purge | Un espace supprimé dans le produit (`organizations.deleted_at`) ou un compte supprimé entraîne la suppression de ses lignes dans l'entrepôt au chargement suivant : la liste des clés supprimées est extraite chaque nuit. |
| Sécurité | Rôle Postgres dédié en lecture seule sur le seul schéma `analytics`. Clé de compte de service BigQuery dans les secrets GitHub. Dataset `raw_real` accessible au seul compte de service et à l'éditeur. Aucune donnée réelle dans le dépôt public. |
| Droits des personnes | Exercés auprès de l'éditeur comme pour le reste du service. Un droit d'effacement exercé dans le produit se propage par la purge ci-dessus. |

## Statut juridique de la pseudonymisation

Un HMAC avec sel secret est une **pseudonymisation**, pas une anonymisation : l'éditeur, qui détient le sel, peut relier une clé à un espace. Les données de l'entrepôt restent donc des données personnelles, et toutes les règles ci-dessus s'appliquent. Seuls les agrégats publiés avec le seuil de 5 espaces, et les données simulées, sont considérés comme non personnels.

## Texte libre des retours

Le texte libre peut contenir des données personnelles saisies par l'utilisateur (nom d'un client, numéro). Avant export, il passe par un filtre :

1. expressions régulières : e-mails, numéros de téléphone français, numéros de voie suivis d'un type de voie ;
2. remplacement par des balises (`[EMAIL]`, `[TEL]`, `[ADRESSE]`) ;
3. contrôle manuel d'un échantillon à chaque évolution du filtre.

Le filtre de noms propres par LLM est envisagé au jalon 9 : il implique un envoi à l'API avant filtrage, donc il doit tourner côté produit ou être remplacé par une méthode locale.

## Points à faire au jalon 2

- [ ] Ajouter ce traitement à la politique de confidentialité du site (`/privacy`) : finalité, base légale, durée, sous-traitants.
- [ ] Ajouter l'identifiant d'appareil à la description de la catégorie « mesure d'audience » du bandeau de consentement.
- [ ] Vérifier les garanties de transfert de l'API Claude.
