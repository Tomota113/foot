# Relecture — Intégration des sprites 3/4 (`70a3c07`)

Vérifications effectuées par rapport à `docs/direction_visuelle.md` et `assets/README.md` :
- **Tailles, points d'appui, lignes et colonnes** : `24×24` / `(12, 22)` pour les joueurs et `32×32` / `(16, 29)` pour les gardiens ; lignes `0–2` (repos, 2 frames), `3–5` (course, 4 frames), `6–8` (frappe, 3 frames), `9` (plongeon du gardien, 3 frames) et case `(5, 1)` pour le tacle glissé sont toutes conformes.
- **Retournement du profil gauche** : `vue == 2` avec `cote < 0.0` applique `Vector2(-1, 1)` autour de `appui.x` (centre exact de la case), puis `draw_set_transform(Vector2.ZERO)` restaure le repère.
- **Tacle glissé couché** : `draw_set_transform(Vector2(0, -2), -cote * PI / 2, Vector2(cote, 1))` retourne d'abord le profil puis pivote de `∓90°`, plaçant les pieds en avant et la tête derrière dans les deux sens.
- **Plongeon du gardien** : `ballon.gd` appelle `joueur.plonger(position)` uniquement sur un arrêt de tir (`vitesse > VITESSE_MAX_CONTROLE`), et `_dessiner_sprite` force la ligne `9` orientée selon `cote_plongeon`.
- **Position de `stade_fond.png`** : posé en `(-560, -280) - (40, 60) * 2 = (-640, -400)` en taille `1280×720`, ce qui correspond exactement au cadre visible de la caméra (`position = (0, -40)`, `zoom = 0.5`, viewport `640×360`) et aligne sa zone verte sous `terrain.png`.
- **Repli sur la silhouette** : `_sprites_du_poste()` vérifie les 5 fichiers via `ResourceLoader.exists()`, met `{}` en cache si l'un manque et `_draw()` bascule sur `_dessiner_silhouette()`.

## 🔴 Bloquant
Rien

## 🟠 Important
- **Fichier** : `scripts/joueur.gd`, **lignes 352-356** (avec `plongeon` ajouté ligne 64 et `frappe` ligne 63)
  - **Problème** : `replacer()` ne remet pas à zéro `plongeon`, `frappe`, `glissade` ni `au_sol`, et n'appelle pas `queue_redraw()` : si un but ou la mi-temps survient juste après un plongeon du gardien, une frappe ou un tacle glissé, le joueur est replacé à sa position d'engagement figé dans cette pose pendant toute la pause d'engagement (et un joueur encore en `glissade`/`au_sol` reste immobilisé au coup d'envoi ; à la mi-temps, sans `queue_redraw()`, les joueurs gardent aussi visuellement leur ancienne orientation pendant la pause).
  - **Correction** : réinitialiser ces compteurs et redemander un dessin dans `replacer()` :
    ```gdscript
    func replacer() -> void:
    	position = position_base
    	velocity = Vector2.ZERO
    	orientation = Vector2(sens, 0)
    	delai_tacle = 0.0
    	glissade = 0.0
    	au_sol = 0.0
    	frappe = 0.0
    	plongeon = 0.0
    	queue_redraw()
    ```

## 🟢 Suggestion
- **Fichier** : `scripts/terrain.gd`, **ligne 29**
  - **Problème** : le commentaire obsolète `# Décor provisoire, en attendant le fond du stade d'agy (stade_fond.png).` est resté au-dessus de `TEXTURE_STADE`.
  - **Correction** : supprimer cette ligne.

- **Fichier** : `scripts/joueur.gd`, **ligne 268**
  - **Problème** : `_sprites_du_poste()` vérifie `ResourceLoader.exists(chemin)` mais pas que `load(chemin)` renvoie bien une `Texture2D` non nulle (cas d'un fichier corrompu ou non importé).
  - **Correction** : vérifier `var tex := load(chemin) as Texture2D` et renvoyer `{}` (en le mémorisant dans `_sprites[prefixe]`) si `tex == null`.

- **Fichier** : `scripts/joueur.gd`, **lignes 325-349**
  - **Problème** : `_dessiner_silhouette()` applique `draw_set_transform(Vector2(0, -2), -cote * PI / 2)` lors d'un tacle glissé sans remettre `draw_set_transform(Vector2.ZERO)` à la fin (sans conséquence aujourd'hui car rien n'est dessiné ensuite, mais moins sûr si du dessin est ajouté après dans `_draw()`).
  - **Correction** : ajouter `draw_set_transform(Vector2.ZERO)` à la fin de `_dessiner_silhouette()`, par symétrie avec `_dessiner_sprite()`.
