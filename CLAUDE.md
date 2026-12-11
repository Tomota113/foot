# Foot — jeu de foot 2D pixel art rétro

Jeu de foot 2D vu de dessus, style 8/16-bit, inspiré de Hoop Land (basket) : matchs jouables,
regardables (IA contre IA) ou simulés, et gestion de saisons poussée.

## Contexte du développeur
- Étudiant en L3 IA : à l'aise en Python, un peu de Java, **débutant sur Godot**.
- Teste lui-même dans l'éditeur Godot (F5) et fait un retour : on ne voit pas la fenêtre du jeu.
- Toujours répondre en **français**. Expliquer en 2-3 phrases chaque nouvelle notion Godot.

## Technique
- Moteur : **Godot 4.7.2 stable**, langage **GDScript** uniquement (pas de C#).
- En ligne de commande, l'exécutable s'appelle `godot4` (pas `godot`).
  - Vérifier que le projet se charge : `godot4 --headless --path . --quit-after 60`
- Rendu : « GL Compatibility », fenêtre 1280×720, filtrage des textures « nearest » (pixel art net).
- Éditeur de code : Antigravity. GDScript s'indente avec des **tabulations**.

## Arborescence
```
project.godot   configuration du projet (scène de départ, fenêtre, rendu)
scenes/         scènes Godot (.tscn)
scripts/        scripts GDScript (.gd)
assets/raw/      images brutes générées            → agy
assets/sprites/  sprites finaux + assets/README.md → agy
data/           ligues en JSON (data/ligue_<id>.json) → agy ; format dans data/README.md → Claude
reviews/        relectures du code (reviews/etape-X.md) → agy
tools/          scripts Python (Pillow, validation des données) → agy
AGY.md          rôle permanent d'agy → Claude
```

## Organisation à deux agents
- **Claude** (Claude Code) pilote le projet : il code dans `scripts/` et `scenes/`, décide du
  travail d'**agy** (agent d'Antigravity) et écrit ses prompts. L'utilisateur fait le facteur.
- Rôle permanent d'agy : voir `AGY.md`. agy ne touche **jamais** `scripts/` ni `scenes/` ;
  il écrit seulement dans `reviews/`, `assets/`, `data/`, `tools/`. Il ne commite pas.
- Claude ne modifie pas `reviews/`, `assets/`, `data/`, `tools/` sans demander à l'utilisateur.
  Exception : `data/README.md` (format des données), écrit par Claude.
- Quand il y a du travail pour agy, Claude termine sa réponse par un bloc
  **« 👉 PROMPT POUR AGY »** prêt à copier, qui commence toujours par « Lis CLAUDE.md et AGY.md ».
- À la fin de chaque étape validée (après le commit) : prompt de relecture
  (agy écrit `reviews/etape-X.md`, points 🔴 bloquant / 🟠 important / 🟢 suggestion).
- Relecture reçue : Claude corrige les 🔴 et 🟠, et explique s'il n'est pas d'accord avec un point.
- Sprites prêts dans `assets/sprites/` : c'est Claude qui décide quand remplacer les formes simples.
- Commits : Claude ne commite que ses propres fichiers (`git add` ciblé, jamais `git add -A`
  quand agy a du travail en cours). Le travail d'agy est commité à part, une fois validé.

### Missions d'agy en cours
- Mission 3 (données) : ligue fictive de 8 équipes × 8 joueurs → `data/ligue_<id>.json`
  + `tools/valider_donnees.py`. Demandée pendant l'étape 2.
- Mission 2 (assets) : joueur 24×24 en 3 calques (corps, maillot, short) + ballon 8×8.
  Demandée pendant l'étape 2. Disposition exacte : voir le prompt, puis `assets/README.md`.

## Conventions
- Fichiers et dossiers en `snake_case` (`ball.gd`, `main.tscn`), un script par scène en général.
- Variables et fonctions en `snake_case`, constantes en `MAJUSCULES`, `class_name` en `PascalCase`.
- Typage statique quand c'est simple (`var vitesse: float = 200.0`, `-> void`).
- Commentaires en français, courts et clairs. Code simple, lisible par un débutant Godot :
  pas d'architecture compliquée.
- Une étape à la fois. À la fin d'une étape : dire quoi tester, mettre à jour ce fichier,
  attendre le retour, puis commit git avec un message clair (sans mention de Claude/IA).

## Vision long terme (ne pas coder maintenant)
- Modes : Carrière, Franchise (mercato, jeunes, contrats), Commissioner (toute la ligue).
- Équipes et joueurs fictifs, ligues africaines fictives par défaut, ligues modifiables
  importables/exportables en JSON.
- Passage au foot à 11 après le prototype futsal.

## Phase 1 : prototype de match futsal 5 contre 5
Touches prévues : flèches = bouger, **X** = passer, **C** = tirer, **Espace** = changer de joueur.
Le ballon rebondit sur les bords (pas de touches ni de corners pour l'instant).
Physique du ballon maison (vitesse + frottement + rebond), pas de RigidBody2D.

| # | Étape | État |
|---|---|---|
| 1 | Mise en place du projet (dossiers, .gitignore, CLAUDE.md, scène vide) | ✅ validé |
| 2 | Terrain futsal 40×20 m, lignes, buts, murs | ✅ validé |
| 3 | Joueur contrôlé au clavier | à faire |
| 4 | Ballon : frottement, rebonds, conduite, tir | à faire |
| 5 | Équipes 5v5 (losange 1-2-1 + gardien), passe, changement de joueur | à faire |
| 6 | IA de base (zones, pressing, porteur, gardien) | à faire |
| 7 | Règles : buts, score, engagement, chrono 2×3 min, fin de match | à faire |
| 8 | Stats JSON (`data/ligue_<id>.json`, produit par agy) qui influencent le jeu | à faire |

## Journal d'avancement
- **Étape 1** : projet créé. Scène principale `scenes/main.tscn` (Node2D + Label de test),
  script `scripts/main.gd`.
- **Étape 2** : `scenes/terrain.tscn` + `scripts/terrain.gd` (`class_name Terrain`).
  Dessin par `_draw()` (bandes d'herbe, lignes, surfaces en D, points 6 m et 10 m, buts).
  Murs invisibles créés en code (`StaticBody2D` « Murs ») : bords + côtés et fond des filets,
  ouvertures des buts libres. `main.tscn` = Camera2D (centrée en 0,0) + Terrain ; le Label de
  test est supprimé.

## Repères du terrain (constantes de `Terrain`, en pixels)
- Échelle : `Terrain.PX_PAR_METRE` = 28 px pour 1 m. Centre du terrain = (0, 0), y vers le bas.
- `DEMI_LONGUEUR` = 560 (lignes de but en x = ±560), `DEMI_LARGEUR` = 280 (touches en y = ±280).
- Buts : `LARGEUR_BUT` = 84 (poteaux en y = ±42), `PROFONDEUR_BUT` = 28.
- Équipe de gauche défend le but en x négatif, équipe de droite le but en x positif.
- Toujours réutiliser ces constantes plutôt que des nombres en dur.
