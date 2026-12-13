# Foot — Jeu de foot 2D pixel art rétro

Jeu de football 2D en vue 3/4 style 16-bit (futsal 5 contre 5), développé avec **Godot 4.7.2** et **GDScript**, inspiré de *Hoop Land*. Jouez des matchs rapides, observez des rencontres IA contre IA, et explorez la **Ligue Nationale de Zémoria** (`data/ligue_zemoria.json`).

## Fonctionnalités

- **Rendu pixel art 3/4** : résolution interne `640×360` (fenêtre `1280×720`, filtrage *Nearest*), stade complet et sprites multicouches (corps, maillot et short teintés dynamiquement selon les couleurs des clubs).
- **Gameplay arcade complet** : passes, conduite de balle, **tir chargé** avec jauge de puissance, **tacle glissé** (et tacles automatiques selon la stat de défense), plongeons et sorties du gardien.
- **IA & niveaux de difficulté** : mode *Jouer* (3 niveaux : Facile, Normal, Difficile) et mode *Regarder* (IA contre IA).
- **Ligue Nationale de Zémoria** : 8 clubs avec statistiques individuelles (vitesse, passe, tir, défense, gardien), détection automatique des conflits de maillots et couleurs de gardien dédiées.
- **Ambiance & interface** : menu de sélection des clubs, bruitages et ambiance de stade, pause, secousse de caméra sur les buts, liste des buteurs et statistiques de fin de match (tirs, tirs cadrés, possession).

## Prérequis et lancement

- **Godot 4.7+** (exécutable `godot4` en ligne de commande).

```bash
# Lancer le jeu depuis le dossier du projet
godot4 --path .

# Vérifier le chargement en mode headless
godot4 --headless --path . --quit-after 60
```

Vous pouvez aussi ouvrir `project.godot` dans l'éditeur Godot et appuyer sur `F5`.

## Commandes

| Touche | Action |
|---|---|
| Flèches directionnelles | Déplacer le joueur |
| `X` | Passer (avec le ballon) / Tacle glissé (sans le ballon) |
| `C` | Tirer (maintenir pour charger la puissance) |
| `Espace` | Changer de joueur |
| `Échap` | Pause / Reprendre (`M` en pause pour retourner au menu) |
| `Entrée` / `Échap` (fin de match) | Revanche / Retour au menu |

## Structure du projet

```text
.
├── project.godot       # Configuration Godot (rendu, entrées, autoloads)
├── scenes/             # Scènes Godot (.tscn : menu, match, terrain, HUD…)
├── scripts/            # Scripts GDScript (.gd)
├── assets/             # Sprites 3/4, buts, stade et sons (.wav)
├── data/               # Données des ligues au format JSON
├── docs/               # Direction visuelle et documentation interne
└── tools/              # Scripts Python utilitaires (validation, génération)
```

## Licence

Ce projet est distribué sous licence [MIT](LICENSE).
