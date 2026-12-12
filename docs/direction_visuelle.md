# Direction visuelle — rendu 3/4 pixel art

> Document écrit par Claude. Il fait foi pour les assets (agy) et pour leur intégration (Claude).

## Référence
`docs/reference_visuelle_3-4.jpg` : l'ambiance visée (illustration générée avec Nano Banana).
On reprend : la **vue 3/4** (joueurs vus debout, légèrement de haut), le pixel art 16-bit net,
les couleurs chaudes (coucher de soleil), les tribunes animées en haut, l'herbe tondue en bandes,
les ombres sous les joueurs.
On ne reprend **pas** :
- la perspective qui rétrécit le terrain vers le fond : notre terrain reste un rectangle ;
- les noms et emblèmes réels (« Djoliba », « Kayes », drapeau du Mali) : tout est fictif
  (ligue de Zémoria, voir `data/ligue_zemoria.json`).

## Résolution et échelle (ne pas changer sans Claude)
- Le jeu est rendu en **640×360** puis agrandi ×2 à l'écran (1280×720) : pixels nets et réguliers.
- **1 pixel d'art = 1 pixel de la résolution 640×360 = 2 px du monde du jeu = 2 px à l'écran.**
- Échelle du terrain dans l'art : **14 px d'art par mètre** (le monde du jeu est à 28 px/m).
- Le terrain entier est visible, la caméra ne bouge pas. Il occupe la zone d'art
  **x 40 → 600, y 60 → 340** de l'écran 640×360 : 60 px de tribunes en haut, 20 px en bas,
  40 px sur les côtés.
- Seuls les pixels entièrement opaques ou entièrement transparents sont permis (alpha 0 ou 255),
  **sauf les ombres** : une seule couleur noire à environ 40 % d'opacité.

## Fichiers attendus dans `assets/sprites/` (noms exacts)

### Joueurs de champ — 3 calques superposés
| Fichier | Contenu |
|---|---|
| `joueur_corps_1.png`, `_2`, `_3` | peau, cheveux, bras, jambes, chaussettes, chaussures, contours (3 teintes de peau et coiffures) |
| `joueur_maillot.png` | maillot seul, en **niveaux de gris clairs** (blanc → gris moyen pour les ombres) |
| `joueur_short.png` | short seul, en niveaux de gris clairs |

- Frame **24×24**, joueur debout d'environ 20 px de haut, vu en 3/4.
- **Point d'appui** (milieu des pieds, au sol) : pixel **(12, 22)** de chaque frame, identique partout.
- Grille de **4 colonnes × 9 lignes = 96×216 px**, sans espace ; cases inutilisées transparentes.

| Ligne | Animation | Frames |
|---|---|---|
| 0 | repos, face (regarde vers le bas de l'écran) | 2 |
| 1 | repos, dos (regarde vers le haut) | 2 |
| 2 | repos, profil droit | 2 |
| 3 | course, face | 4 |
| 4 | course, dos | 4 |
| 5 | course, profil droit | 4 |
| 6 | frappe, face | 3 |
| 7 | frappe, dos | 3 |
| 8 | frappe, profil droit | 3 |

Pas de profil gauche : le jeu retourne le profil droit. Les 3 calques ont exactement la même
grille, ne se chevauchent jamais, et leur union donne le joueur complet. Dans le jeu, le maillot est
coloré avec `couleurs.principale` et le short avec `couleurs.secondaire`.

### Gardien — mêmes règles, frame plus grande
- `gardien_corps_1.png` à `_3` (gants compris), `gardien_maillot.png`, `gardien_short.png`.
- Frame **32×32**, point d'appui **(16, 29)**, grille **4 × 10 = 128×320 px** : lignes 0 à 8 comme
  les joueurs, ligne **9 = plongeon vers la droite** (3 frames).

### Ballon et ombres
- `ballon.png` : 4 frames de **8×8** en ligne (32×8), ballon qui roule, blanc et noir.
- `ombre_ballon.png` : ellipse **8×4**. `ombre_joueur.png` : ellipse **16×6** (couleur des ombres).

### Terrain, buts, décor
- `terrain.png` : **560×280**, le terrain vu de dessus, sans perspective, au pixel près :
  bandes de tonte verticales (10 bandes de 56 px) avec un léger grain, lignes blanches de 2 px.
  Repères (en px d'art, origine = coin haut gauche du terrain) : centre (280, 140) ; rond central de
  rayon 42 ; poteaux à y = 119 et y = 161 ; surfaces = arcs de rayon 84 centrés sur les poteaux,
  reliés par un segment à 84 px de la ligne de but ; points de penalty à 84 px et 140 px de la ligne
  de but ; petits quarts de cercle de corner.
- `but_gauche.png` et `but_droit.png` : buts vus en 3/4 (largeur 3 m = 42 px le long de la ligne
  de but, hauteur 2 m, profondeur 1 m = 14 px), filet blanc. Taille libre, mais indique dans
  `assets/README.md` la position, dans l'image, du **pied de chaque poteau**.
- `stade_fond.png` : **640×360**, tout l'écran. Zone du terrain (x 40 → 600, y 60 → 340) en vert uni
  (le terrain est posé dessus). Haut (60 px) : tribunes avec une foule colorée, des drapeaux et des
  banderoles fictifs aux couleurs des clubs de Zémoria, des palmiers et un ciel de coucher de soleil.
  Bas (20 px) : un muret ou des panneaux publicitaires (sans texte ou avec des noms inventés).
  Côtés : piste en terre ou sable.

### Aperçu obligatoire
`assets/apercu/apercu_3-4.png` (1280×720) : une fausse capture de jeu assemblée par script, avec
le fond, le terrain, les buts, 10 joueurs (équipe 1 : maillot `#C8102E` / short `#FFFFFF`, équipe 2 :
maillot `#0047AB` / short `#FFD700`, gardiens différents) et le ballon, le tout agrandi ×2 en
nearest neighbor. Elle sert à comparer avec la référence.

## Intégration dans Godot (Claude)
- `project.godot` : base 640×360, `stretch/mode = "viewport"`, fenêtre 1280×720.
- Camera2D : `zoom = 0.5`, position (0, -40) (le terrain apparaît entre y = 60 et y = 340).
- Chaque Sprite2D d'art a `scale = (2, 2)` dans le monde ; les sprites des joueurs sont placés pour
  que le point d'appui soit sur la position du joueur.
- Joueurs et ballon dans un nœud avec **tri par profondeur** (`y_sort_enabled`) : le plus bas sur
  l'écran est dessiné devant.
