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
assets/         sprites, sons, polices  → produits par Antigravity
data/           données JSON (stats, ligues) → produites par Antigravity
reviews/        relectures du code → écrites par Antigravity
```

## Collaboration avec Antigravity (autre agent)
- `assets/`, `data/` et `reviews/` appartiennent à Antigravity : **ne pas les modifier sans
  demander à l'utilisateur**. Exception validée : Claude écrit `data/players.json` à l'étape 8.
- Quand l'utilisateur transmet une relecture : corriger les points 🔴 et 🟠.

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
| 2 | Terrain futsal 40×20 m, lignes, buts, murs | à faire |
| 3 | Joueur contrôlé au clavier | à faire |
| 4 | Ballon : frottement, rebonds, conduite, tir | à faire |
| 5 | Équipes 5v5 (losange 1-2-1 + gardien), passe, changement de joueur | à faire |
| 6 | IA de base (zones, pressing, porteur, gardien) | à faire |
| 7 | Règles : buts, score, engagement, chrono 2×3 min, fin de match | à faire |
| 8 | Stats JSON (`data/players.json`) qui influencent le jeu | à faire |

## Journal d'avancement
- **Étape 1** : projet créé. Scène principale `scenes/main.tscn` (Node2D + Label de test),
  script `scripts/main.gd`.
