# Relecture — Tir chargé (`31799cb`) et buteurs + statistiques (`24c1412`)

Vérifications effectuées :
- **Tir chargé** (`scripts/joueur.gd`) : chargement sur `0,5 s`, déclenchement au relâchement de `C` ou à jauge pleine (`lerpf(0.6, 1.0, charge_tir)`), annulation si le ballon est perdu en jeu, jauge centrée au-dessus de la tête après réinitialisation du repère (`draw_set_transform`). Reste un oubli sur les pauses et `replacer()`.
- **Tir cadré** (`scripts/joueur.gd`, `_tir_cadre`) : fonctionne dans les deux sens (`sens = +1` et `-1`) et après inversion de `sens` à la mi-temps.
- **Buteur et c.s.c.** (`scripts/ballon.gd`, `scripts/main.gd`) : le but marqué en conduisant le ballon dans le filet attribue bien le but au porteur (ou c.s.c. si c'est son propre but), mais deux bugs affectent l'arrêt du gardien et la perte de balle avant la ligne.
- **Lisibilité débutant Godot** : code simple, bien typé et commenté en français (`connect()`, `signal`, `lerpf`, `PackedStringArray`), conforme à `CLAUDE.md`.

## 🔴 Bloquant

- **Fichier** : `scripts/ballon.gd`, **lignes 42-43 et 92-100**
  - **Problème** : `_chercher_porteur()` est appelé juste après `_rouler(delta)` sans vérifier si le ballon est déjà entré dans un but. Si un tir franchit `±DEMI_LONGUEUR` et que le gardien réussit son test d'arrêt sur cette même image (`porteur = joueur`), le gardien plonge et joue le son d'arrêt, puis `main.gd` détecte le but à l'image suivante et attribue un faux « c.s.c. » au gardien (car `dernier_joueur()` renvoie `porteur`).
  - **Correction** : ne chercher un porteur que tant que le ballon est sur le terrain :
    ```gdscript
    	else:
    		_rouler(delta)
    		if not est_dans_un_but():
    			_chercher_porteur()
    ```

- **Fichier** : `scripts/ballon.gd`, **lignes 70-74 et 96-107**
  - **Problème** : lorsqu'un gardien capte ou arrête un ballon près de sa ligne de but alors qu'il regarde vers son propre filet (par exemple s'il reculait vers le ballon ou à l'arrêt via `joueur.gd:108` quand le ballon l'a dépassé), `_suivre_porteur()` place le ballon à `porteur.position + porteur.orientation * 18`, ce qui peut faire franchir la ligne de but au ballon pendant que le gardien le tient et compter un « c.s.c. » juste après l'arrêt.
  - **Correction** : orienter le gardien vers l'avant du terrain dès qu'il prend le ballon (lignes 97 et 107) :
    ```gdscript
    if joueur.poste == "GB":
    	joueur.orientation = Vector2(joueur.sens, 0)
    ```

## 🟠 Important

- **Fichier** : `scripts/joueur.gd`, **lignes 390-399** (et `scripts/main.gd`, **lignes 310-313**)
  - **Problème** : si le joueur garde `C` enfoncé au moment d'une pause (`BUT`, `MI_TEMPS`, `FIN`), `Objets` est mis en `PROCESS_MODE_DISABLED` sans remettre `charge_tir` à `-1.0` : la jauge reste figée au-dessus du joueur pendant toute la pause. De plus, `replacer()` ne remet pas `charge_tir = -1.0` : si l'équipe humaine engage après un but (ex. c.s.c. en conduisant dans son propre but), le pivot reprend avec `charge_tir >= 0.0` et tire dès la première image si `C` a été relâché pendant la pause.
  - **Correction** : ajouter `charge_tir = -1.0` dans `Joueur.replacer()`, et annuler la charge du joueur contrôlé dans `Main._changer_etat()` quand l'état n'est pas `Etat.JEU` :
    ```gdscript
    if etat != Etat.JEU and joueur_controle != null:
    	joueur_controle.charge_tir = -1.0
    	joueur_controle.queue_redraw()
    ```

- **Fichier** : `scripts/ballon.gd`, **lignes 23, 78-79, 107, 118-119 et 133-136**
  - **Problème** : `dernier_frappeur` n'est mis à jour que dans `frapper()`, pas lors d'une prise de balle (`_chercher_porteur`) ni d'un tacle (`changer_porteur`). Si un joueur récupère le ballon ou tacle, le conduit jusqu'au but puis le perd contre le poteau (`DISTANCE_PERTE` → `porteur = null`) juste avant que le ballon franchisse la ligne, `dernier_joueur()` renvoie l'ancien `dernier_frappeur` (potentiellement un adversaire → faux « c.s.c. », ou `null`).
  - **Correction** : ajouter `var dernier_touche: Joueur = null` (mis à jour dans `_chercher_porteur`, `changer_porteur` et `frapper`, et remis à `null` dans `replacer()`) sans toucher à `dernier_frappeur` (qui sert à `DELAI_REPRISE`), puis renvoyer `porteur if porteur != null else dernier_touche` dans `dernier_joueur()`.

- **Fichier** : `scenes/hud.tscn`, **lignes 89-122** (et `scripts/hud.gd`, **lignes 55-66**)
  - **Problème** : le panneau `Stats` a une hauteur fixe de `116 px` (`216` à `332`, `Label` de `104 px` en `font_size = 10`, soit ~6 à 7 lignes). Avec 3 lignes de stats (`Tirs`, `Tirs cadrés`, `Possession`), dès qu'une équipe marque 4 buts ou plus, les buteurs débordent hors du cadre sombre, peuvent recouvrir `JoueurControle` (`340..356`) ou sortir de l'écran (`360 px`). De plus, les colonnes latérales (`120 px`) sont justes pour un nom long avec `(c.s.c.)` (ex. `Bambaraou (c.s.c.) 6'`).
  - **Correction** : élargir `Stats` (ex. `110..530`, colonnes latérales à `160 px`) et soit regrouper les buts par joueur dans `_lignes_stats()` (`"Mohlomi 1', 4'"`) en bornant la liste (ex. 4 lignes max + `…`), soit adapter la hauteur/position de `panneau_stats` dans `afficher_stats()` selon `lignes.size()`.

## 🟢 Suggestion

- **Fichier** : `scripts/main.gd`, **lignes 285-287**
  - **Problème** : `_minute()` borne bien la 2e mi-temps à `6'`, mais en 1re mi-temps un but marqué à la toute dernière image quand `temps_restant <= 0.0` (`ecoule = 180.0`) affiche `4'` au lieu de `3'`.
  - **Correction** : borner la minute par mi-temps :
    ```gdscript
    func _minute() -> int:
    	var min_par_periode := int(DUREE_MI_TEMPS / 60.0)
    	var ecoule_periode := DUREE_MI_TEMPS - maxf(temps_restant, 0.0)
    	var min_periode := mini(int(ecoule_periode / 60.0) + 1, min_par_periode)
    	return (periode - 1) * min_par_periode + min_periode
    ```

- **Fichier** : `scripts/ia.gd`, **ligne 181** (et `scripts/joueur.gd`, **lignes 201-210**)
  - **Problème** : quand le gardien dégage sans receveur démarqué, il appelle `j.tirer()`, ce qui émet `a_tire` et compte ses dégagements dans `Tirs` (et parfois `Tirs cadrés` s'ils partent dans l'axe du but opposé).
  - **Correction** : ajouter un paramètre optionnel `compter := true` à `tirer(force: float = 1.0, compter := true)` et passer `false` dans `IA._gardien` (ou ne pas émettre `a_tire` quand `poste == "GB"`).

- **Fichier** : `scripts/joueur.gd`, **lignes 216-221**
  - **Problème** : dans `_tir_cadre()`, si `depart.x` a déjà atteint ou dépassé `x_but` (cas limite), `(x_but - depart.x) / direction.x` est négatif ou nul.
  - **Correction** : ajouter `if (x_but - depart.x) * sens <= 0.0: return false` après `var x_but := ...`.
