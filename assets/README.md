# Assets graphiques — Foot (Futsal 2D pixel art)

Documentation des sprites finaux prêts pour Godot 4.7 (`assets/sprites/`), des sources brutes (`assets/raw/`) et des scripts Python (`tools/process_sprites.py`, `tools/separer_maillot.py`).

## Inventaire des sprites finaux (`assets/sprites/`)

Tous les sprites partagent la palette maîtresse commune de 32 couleurs maximum (union globale actuelle : **29 / 32 couleurs**, aucun tramage, redimensionnement exclusivement en `NEAREST`).

| Fichier | Taille totale | Frames | Taille d'une frame | Fond | Orientation | Couleurs |
|---|---:|---:|---:|---|---|---:|
| `player_red_idle.png` | `48×24` | 2 | `24×24` | Transparent (RGBA, alpha 0/255) | Droite (`+X`) | 10 |
| `player_red_run.png` | `96×24` | 4 | `24×24` | Transparent (RGBA, alpha 0/255) | Droite (`+X`) | 18 |
| `player_blue_idle.png` | `48×24` | 2 | `24×24` | Transparent (RGBA, alpha 0/255) | Droite (`+X`) | 9 |
| `player_blue_run.png` | `96×24` | 4 | `24×24` | Transparent (RGBA, alpha 0/255) | Droite (`+X`) | 17 |
| `goalkeeper_idle.png` | `48×24` | 2 | `24×24` | Transparent (RGBA, alpha 0/255) | Droite (`+X`) | 17 |
| `goalkeeper_run.png` | `96×24` | 4 | `24×24` | Transparent (RGBA, alpha 0/255) | Droite (`+X`) | 22 |
| `player_body_idle.png` | `48×24` | 2 | `24×24` | Transparent (RGBA, alpha 0/255) | Droite (`+X`) | 8 |
| `player_kit_idle.png` | `48×24` | 2 | `24×24` | Transparent (RGBA, alpha 0/255) | Droite (`+X`) | 2 (gris clairs) |
| `player_body_run.png` | `96×24` | 4 | `24×24` | Transparent (RGBA, alpha 0/255) | Droite (`+X`) | 14 |
| `player_kit_run.png` | `96×24` | 4 | `24×24` | Transparent (RGBA, alpha 0/255) | Droite (`+X`) | 4 (gris clairs) |
| `goalkeeper_body_idle.png` | `48×24` | 2 | `24×24` | Transparent (RGBA, alpha 0/255) | Droite (`+X`) | 15 |
| `goalkeeper_kit_idle.png` | `48×24` | 2 | `24×24` | Transparent (RGBA, alpha 0/255) | Droite (`+X`) | 2 (gris clairs) |
| `goalkeeper_body_run.png` | `96×24` | 4 | `24×24` | Transparent (RGBA, alpha 0/255) | Droite (`+X`) | 19 |
| `goalkeeper_kit_run.png` | `96×24` | 4 | `24×24` | Transparent (RGBA, alpha 0/255) | Droite (`+X`) | 3 (gris clairs) |
| `ball.png` | `48×12` | 4 | `12×12` | Transparent (RGBA, alpha 0/255) | 4 rotations (vue de dessus) | 6 |
| `pitch.png` | `560×280` | 1 | `560×280` | Opaque (RGB) | Horizontal `2:1` (vue de dessus) | 8 |
| `goal_left.png` | `16×48` | 1 | `16×48` | Transparent (RGBA, alpha 0/255) | Ouvert à droite (`+X`), filet à gauche (`-X`) | 3 |
| `goal_right.png` | `16×48` | 1 | `16×48` | Transparent (RGBA, alpha 0/255) | Ouvert à gauche (`-X`), filet à droite (`+X`) | 3 |

### Organisation des spritesheets

- Toutes les spritesheets multi-frames (`player_*`, `goalkeeper_*`, `ball.png`) sont assemblées sur **une seule ligne horizontale** (`hframes = N`, `vframes = 1`, frames indexées de gauche à droite `0 .. N-1`).
- Les frames `idle` (`f0`, `f1`) ont un `--padding 2` afin de conserver la même échelle apparente de tête et d'épaules que les frames `run` (`--padding 0`).

## Sources brutes (`assets/raw/`)

Le dossier `assets/raw/` contient un fichier `.gdignore` (pour éviter l'importation par Godot) ainsi que les 25 PNG sources :

- Personnages (18) : `{player_red,player_blue,goalkeeper}_{idle_f0,idle_f1,run_f0,run_f1,run_f2,run_f3}.png`
- Ballon (4) : `ball_f0.png` à `ball_f3.png`
- Terrain et buts (3) : `pitch.png`, `goal_left.png`, `goal_right.png`

## Repères du terrain (`scripts/terrain.gd`)

Les sprites du terrain et des buts sont dimensionnés pour correspondre aux constantes de la classe `Terrain` (`scripts/terrain.gd`) avec un affichage en `scale = Vector2(2, 2)` :

- `PX_PAR_METRE = 28.0`
- `LONGUEUR = 1120` (`40.0 * 28.0`, `DEMI_LONGUEUR = 560`)
- `LARGEUR = 560` (`20.0 * 28.0`, `DEMI_LARGEUR = 280`)
- `LARGEUR_BUT = 84` (`3.0 * 28.0`, poteaux en `y = ±42`)
- `PROFONDEUR_BUT = 28` (`1.0 * 28.0`)
- Origine du terrain en `(0, 0)` : axe `+X` vers la droite, axe `+Y` vers le bas.

## Instructions d'intégration Godot 4.7 (pour Claude Code)

### Filtrage pixel art (`NEAREST`)

- Le projet configure déjà `textures/canvas_textures/default_texture_filter=0` (`NEAREST`) dans `project.godot`.
- Par sécurité sur chaque nœud `Sprite2D` ou `AnimatedSprite2D`, garder `texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST` (`1` dans `.tscn` ou défaut hérité `0` tant que `default_texture_filter=0`).

### Terrain et buts (`Sprite2D`)

- **`pitch.png` (`560×280`)** :
  - Utiliser un `Sprite2D` centré en `Vector2(0, 0)` avec `scale = Vector2(2, 2)` (`560×2 = 1120 = LONGUEUR`, `280×2 = 560 = LARGEUR`).
  - L'herbe entoure la zone de jeu ; le fond sombre autour (`Terrain.COULEUR_FOND = #1b2a1b`) reste géré par le nœud `Terrain` ou un `ColorRect` en arrière-plan.
- **`goal_left.png` et `goal_right.png` (`16×48`)** :
  - Utiliser deux `Sprite2D` avec `scale = Vector2(2, 2)` (dimensions affichées `32×96`, qui englobent `PROFONDEUR_BUT = 28` et `LARGEUR_BUT = 84` avec l'épaisseur des poteaux/filet).
  - Placer `goal_left` en `Vector2(-Terrain.DEMI_LONGUEUR - Terrain.PROFONDEUR_BUT / 2.0, 0)` (`x = -574`, ouvert vers `+X`) et `goal_right` en `Vector2(Terrain.DEMI_LONGUEUR + Terrain.PROFONDEUR_BUT / 2.0, 0)` (`x = +574`, ouvert vers `-X`), au-dessus des joueurs/ballon (`z_index` supérieur si le ballon passe sous le filet, ou sous le cadre).

### Joueurs, gardiens et ballon (`AnimatedSprite2D`)

- **Joueurs / Gardiens** (`player_red_*`, `player_blue_*`, `goalkeeper_*`) :
  - Utiliser un `AnimatedSprite2D` avec une ressource `SpriteFrames` contenant deux animations :
    - `"idle"` : 2 `AtlasTexture` de `24×24` (`x = 0` et `x = 24`) extraites de `*_idle.png` (~3–4 FPS, boucle activée).
    - `"run"` : 4 `AtlasTexture` de `24×24` (`x = 0, 24, 48, 72`) extraites de `*_run.png` (~8–10 FPS, boucle activée).
  - Orientation native : tous les sprites regardent vers la **droite (`+X`)**, ce qui correspond à `angle = 0` en Godot 2D (`sprite.rotation = direction.angle()`).
  - Raccourci alternatif avec `Sprite2D` : `hframes = 2` (ou `4`), `vframes = 1`, et incrémentation de `frame`.
- **Coloration dynamique des maillots (`*_body_*` + `*_kit_*`)** :
  - Utiliser deux nœuds `Sprite2D` (ou `AnimatedSprite2D`) superposés à la même position, même rotation et même `frame` : `body` dessous (`*_body_idle.png` / `*_body_run.png`, qui contient peau, cheveux, gants, crampons et contours noirs) et `kit` dessus (`*_kit_idle.png` / `*_kit_run.png`, en niveaux de gris clairs).
  - Appliquer la couleur d'équipe (issue de `data/ligue_zemoria.json`) par modulation : `kit.modulate = couleur_equipe`.
  - Les deux calques ne se chevauchent sur aucun pixel et leur union reconstitue exactement le sprite d'origine.
- **Ballon (`ball.png`, `48×12`)** :
  - Utiliser un `AnimatedSprite2D` (4 `AtlasTexture` de `12×12` : `x = 0, 12, 24, 36`) ou un `Sprite2D` avec `hframes = 4`.
  - Avancer les frames proportionnellement à la vitesse de déplacement du ballon (et figer la frame courante quand le ballon est à l'arrêt).

## Pipeline Python (`tools/process_sprites.py`)

Pour régénérer tous les sprites depuis `assets/raw/` avec les paramètres exacts (tolérance `65` sur les personnages, `padding = 2` sur `*_idle`, `--chroma-key --stretch` sur les buts, `--keep-bg --no-crop` sur le terrain) :

```bash
python3 tools/process_sprites.py batch
python3 tools/process_sprites.py verify
```

### Séparation des calques de maillot (`tools/separer_maillot.py`)

Pour générer les paires `*_body_*` et `*_kit_*` à partir de `player_red_*` et `goalkeeper_*` puis vérifier l'absence de chevauchement, l'union exacte et la recoloration par multiplication :

```bash
python3 tools/separer_maillot.py
```
