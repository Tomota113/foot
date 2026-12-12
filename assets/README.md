# Assets graphiques — Foot (Vue 3/4 pixel art 16-bit)

Documentation des sprites au format `docs/direction_visuelle.md`, de l'archive de l'ancien lot vue de dessus et des scripts associés dans `tools/`.

> **État actuel (blocage quota Nano Banana 3 — erreur 429 `RESOURCE_EXHAUSTED`)** :
> Le quota Nano Banana 3 reste épuisé lors de la reprise de la mission (`2026-12-12T01:33:35Z`, réinitialisation annoncée dans `3h12m49s`).
> Les 6 assets réalisables sans nouvelle génération Nano Banana (`terrain.png`, `ballon.png`, `ombre_ballon.png`, `ombre_joueur.png`, `but_gauche.png`, `but_droit.png`) sont prêts et validés par `tools/verifier_assets.py`.
> Les sprites nécessitant Nano Banana 3 (joueurs, gardiens, `stade_fond.png`) ainsi que l'aperçu final (`apercu_3-4.png`) restent en attente de réinitialisation du quota.

## Fichiers prêts dans `assets/sprites/`

| Fichier | Taille | Grille / Frames | Point d'appui / repères | Fond / Alpha | Script producteur |
|---|---|---|---|---|---|
| `terrain.png` | `560×280` | 1 image | Origine haut-gauche `(0, 0)` | Opaque (RGB, 5 couleurs) | `tools/generer_terrain_et_base.py` |
| `ballon.png` | `32×8` | 1 ligne × 4 frames (`8×8`), rotation continue | Centre bas / sol | Transparent (RGBA, alpha `0`/`255`, 3 couleurs) | `tools/generer_terrain_et_base.py` (depuis `assets/raw/ball_f0..f3.png`) |
| `ombre_ballon.png` | `8×4` | 1 image | Centre `(4, 2)` | Noir `(0, 0, 0)` à `40 %` (`alpha = 102/255`) | `tools/generer_terrain_et_base.py` |
| `ombre_joueur.png` | `16×6` | 1 image | Centre `(8, 3)` | Noir `(0, 0, 0)` à `40 %` (`alpha = 102/255`) | `tools/generer_terrain_et_base.py` |
| `but_gauche.png` | `20×72` | 1 image (vue 3/4, filet à gauche) | Pied poteau haut `(17, 26)`, pied poteau bas `(17, 68)` | Transparent (RGBA, alpha `0`/`255`, 6 couleurs) | `tools/generer_buts.py` |
| `but_droit.png` | `20×72` | 1 image (vue 3/4, filet à droite) | Pied poteau haut `(2, 26)`, pied poteau bas `(2, 68)` | Transparent (RGBA, alpha `0`/`255`, 6 couleurs) | `tools/generer_buts.py` |

### Repères de `but_gauche.png` et `but_droit.png` (`20×72`, 14 px d'art = 1 m)

- **Largeur le long de la ligne de but** : `42 px` (`3 m`), soit exactement l'écart entre `y = 119` et `y = 161` sur `terrain.png`.
- **Profondeur du filet** : `14 px` (`1 m`, filet en maillage pixel art opaque sans semi-transparence).
- **Hauteur apparente en vue 3/4** : `24 px` (barre transversale au-dessus des poteaux).
- **Position du pied de chaque poteau dans l'image** :
  - `but_gauche.png` : poteau haut à **`(17, 26)`**, poteau bas à **`(17, 68)`** (aligner `x = 17` sur la ligne de but gauche `x = 0` du terrain).
  - `but_droit.png` : poteau haut à **`(2, 26)`**, poteau bas à **`(2, 68)`** (aligner `x = 2` sur la ligne de but droite `x = 559` du terrain).

### Repères de `terrain.png` (`560×280`, 14 px d'art = 1 m)

- **10 bandes verticales** de `56 px` avec grain subtil, lignes blanches chaudes de `2 px`.
- **Centre** : `(280, 140)`, rond central de rayon `42 px`.
- **Poteaux** : en `y = 119` et `y = 161` sur `x = 0` (gauche) et `x = 559` (droite).
- **Surfaces en D** : arcs de rayon `84 px` centrés sur les poteaux, reliés par un segment vertical à `84 px` des lignes de but.
- **Points de penalty** : à `84 px` et `140 px` des lignes de but (`y = 140`).
- **Corners** : quarts de cercle de rayon `10 px` aux 4 coins.
- **Intégration Godot** : `scale = Vector2(2, 2)` dans le monde (`1 px d'art = 2 px du monde`), placé entre `x = 40..600` et `y = 60..340` de la vue `640×360`.

## Fichiers manquants (en attente de reset du quota Nano Banana 3)

Selon `docs/direction_visuelle.md` :

1. **Joueurs de champ** (`96×216`, grille `4×9` de `24×24`, point d'appui `(12, 22)`, lignes 0–8 = repos/course/frappe × face/dos/profil droit) :
   - `joueur_corps_1.png`, `joueur_corps_2.png`, `joueur_corps_3.png`
   - `joueur_maillot.png`, `joueur_short.png`
2. **Gardiens** (`128×320`, grille `4×10` de `32×32`, point d'appui `(16, 29)`, lignes 0–8 + ligne 9 = plongeon droit 3 frames) :
   - `gardien_corps_1.png`, `gardien_corps_2.png`, `gardien_corps_3.png`
   - `gardien_maillot.png`, `gardien_short.png`
3. **Décor et aperçu** :
   - `stade_fond.png` (`640×360`, zone terrain `x 40..600, y 60..340` vert uni, tribunes aux couleurs de `data/ligue_zemoria.json`)
   - `assets/apercu/apercu_3-4.png` (`1280×720`, capture assemblée `×2` en nearest neighbor)

## Archive de l'ancien lot vue de dessus (`assets/archive/vue_dessus/`)

Contient un `.gdignore` et les 18 anciens PNG archivés :
- `player_red_idle.png`, `player_red_run.png`, `player_blue_idle.png`, `player_blue_run.png`
- `player_body_idle.png`, `player_body_run.png`, `player_kit_idle.png`, `player_kit_run.png`
- `goalkeeper_idle.png`, `goalkeeper_run.png`, `goalkeeper_body_idle.png`, `goalkeeper_body_run.png`, `goalkeeper_kit_idle.png`, `goalkeeper_kit_run.png`
- `ball.png`, `pitch.png`, `goal_left.png`, `goal_right.png`

## Sons (`assets/sons/`)

Bruitages rétro 8/16-bit générés par `tools/generer_sons.py` (WAV PCM mono, 16 bits, `22050 Hz`, fondus d'entrée/sortie, crête à `-3 dBFS` sauf l'ambiance en boucle à `-12 dBFS`).

| Fichier | Durée | Usage |
|---|---|---|
| `passe.wav` | `0.080 s` | Passe du ballon (« toc » sec de pied) |
| `tir.wav` | `0.150 s` | Frappe de tir (plus grave et plus forte) |
| `rebond.wav` | `0.060 s` | Rebond du ballon contre la balustrade |
| `arret.wav` | `0.120 s` | Ballon capté par le gardien (« pouf » étouffé) |
| `sifflet_court.wav` | `0.400 s` | Coup d'envoi (sifflet court avec trille légère) |
| `sifflet_long.wav` | `0.900 s` | Mi-temps / fin de match (à jouer 1 ou 3 fois) |
| `but.wav` | `1.000 s` | Jingle joyeux de but (4 notes carrées montantes) |
| `foule_but.wav` | `2.000 s` | Clameur de foule après un but |
| `foule_ambiance.wav` | `4.000 s` | Murmure de foule en boucle sans clic (`-12 dBFS`) |
| `menu_deplacer.wav` | `0.050 s` | Déplacement dans le menu |
| `menu_valider.wav` | `0.150 s` | Validation dans le menu |

## Validation (`tools/verifier_assets.py`)

```bash
python3 tools/verifier_assets.py
```

Contrôle pour chaque fichier : taille exacte, grille, alpha (`0`/`255` sauf ombres à ~40 %), absence de chevauchement et identité de grille entre calques, niveaux de gris pour maillot/short, nombre de couleurs (`<= 32`), repères du terrain et zone verte du fond stade.
