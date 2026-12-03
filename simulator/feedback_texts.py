"""Phrases types des retours simulés, chacune rattachée à un thème et un sentiment connus.

Le thème et le sentiment sont écrits dans la table `feedback_labels` : c'est la vérité terrain
qui servira à évaluer la classification LLM du jalon 6. La variété est volontairement limitée :
le jalon 6 complétera ce jeu par des retours annotés à la main.
"""

# champ du questionnaire → thème → liste de (texte, sentiment)
TEXTS: dict[str, dict[str, list[tuple[str, str]]]] = {
    "comment_optim": {
        "qualite_optimisation": [
            ("Les tournées sont bien plus courtes qu'avant, on gagne une bonne demi-heure.", "positif"),
            ("L'ordre proposé est logique, je ne retouche presque rien.", "positif"),
            ("Parfois il me fait traverser la ville deux fois, je dois corriger à la main.", "negatif"),
        ],
        "creneaux": [
            ("Les créneaux sont bien respectés, les clients sont prévenus à l'heure.", "positif"),
            ("Quand j'ai beaucoup de créneaux serrés, certains arrêts ne sont pas planifiés.", "negatif"),
            ("Il faudrait pouvoir mettre deux créneaux pour le même client.", "neutre"),
        ],
        "multi_livreurs": [
            ("La répartition entre mes trois livreurs est équilibrée.", "positif"),
            ("Un livreur se retrouve avec beaucoup plus d'arrêts que les autres.", "negatif"),
        ],
    },
    "comment_ui": {
        "mobile": [
            ("Sur téléphone c'est clair, mon livreur s'en sert sans formation.", "positif"),
            ("Sur mobile la carte prend trop de place, on ne voit pas la liste.", "negatif"),
        ],
        "geocodage": [
            ("Certaines adresses de lieux-dits sont mal placées sur la carte.", "negatif"),
            ("Les adresses sont trouvées du premier coup, même les petites rues.", "positif"),
        ],
        "simplicite": [
            ("Très simple à prendre en main, pas besoin de compte pour essayer.", "positif"),
            ("On ne trouve pas tout de suite où ajouter un livreur.", "negatif"),
        ],
    },
    "manque": {
        "export": [
            ("Un export vers mon logiciel de facturation.", "neutre"),
            ("Pouvoir imprimer la feuille de route avec les commentaires clients.", "neutre"),
        ],
        "portail_livreur": [
            ("Que le livreur puisse ajouter une photo de la livraison.", "neutre"),
            ("Une notification au client quand le livreur arrive.", "neutre"),
        ],
        "recurrence": [
            ("Pouvoir enregistrer les tournées qui reviennent chaque semaine.", "neutre"),
            ("Des clients réguliers à reprogrammer automatiquement.", "neutre"),
        ],
    },
}

OUTILS = ["papier", "excel", "google_maps", "logiciel_payant", "aucun"]
OUTILS_WEIGHTS = [0.25, 0.20, 0.35, 0.10, 0.10]
FREQUENCES = ["quotidien", "hebdomadaire", "ponctuel", "test"]
FREQUENCES_WEIGHTS = [0.55, 0.25, 0.12, 0.08]
