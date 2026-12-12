# Relecture — Pause (`5af8c0a`) et choix de la difficulté (`04c5737`)

Vérifications effectuées :
- **Pause pendant les 4 états et reprise** (`scripts/main.gd`, `scripts/hud.gd`) : en `ENGAGEMENT`, `JEU`, `BUT` et `MI_TEMPS`, `en_pause` gèle bien `_physics_process` (`temps_restant` et `minuteur`), désactive `Objets`, sauvegarde puis restaure `hud.texte_message` et `hud.texte_aide`, et `_changer_etat(etat, minuteur)` rétablit correctement `objets.process_mode` à la reprise (`INHERIT` en `JEU`, `DISABLED` sur les autres états). Un oubli subsiste sur le tir en charge au moment de la pause, les bruitages `Sons`, et la touche `M` sur clavier AZERTY.
- **Écran de fin (`Etat.FIN`)** (`scripts/main.gd`) : `_unhandled_input()` ignore `Etat.FIN`, donc `Échap` continue de renvoyer au menu via `_physics_process()` sans ouvrir la pause.
- **Menu et difficulté** (`scripts/menu.gd`, `scripts/partie.gd`, `scenes/menu.tscn`, `scripts/main.gd`) : en mode Regarder, la ligne `Difficulté` est cachée et `nb_lignes` est réduit à 3, empêchant de sélectionner la ligne 3 ; `BONUS_DIFFICULTE` (`-15`, `0`, `+10`) n'est appliqué qu'aux joueurs de l'équipe 1 (`equipe != EQUIPE_HUMAINE`) et uniquement quand `humain_joue` est vrai ; `_ajuster_difficulte()` borne bien les 5 stats entre `1` et `99` avec `clampi`.

## 🔴 Bloquant

Rien.

## 🟠 Important

- **Fichier** : `scripts/main.gd`, **lignes 364-367 et 379-383** (avec `scripts/joueur.gd`, **lignes 119-123 et 284-285**)
  - **Problème** : `_basculer_pause()` désactive `objets.process_mode` directement sans annuler `charge_tir` (contrairement à `_changer_etat()`). Si le joueur maintient `C` pour charger un tir au moment où il appuie sur `Échap` en `Etat.JEU`, la jauge de tir reste figée au-dessus de sa tête pendant toute la pause ; pire, s'il relâche `C` pendant la pause, le joueur déclenche involontairement le tir dès la première image de reprise (`not Input.is_action_pressed("tirer")`).
  - **Correction** : extraire la boucle d'annulation dans un petit helper `_annuler_charges_tir()` appelé à la fois lors de la mise en pause et dans `_changer_etat()` :
    ```gdscript
    func _annuler_charges_tir() -> void:
    	for joueur: Joueur in conteneur_joueurs.get_children():
    		joueur.charge_tir = -1.0
    		joueur.queue_redraw()
    ```
    Puis appeler `_annuler_charges_tir()` dans le bloc `if en_pause:` de `_basculer_pause()`.

- **Fichier** : `scripts/main.gd`, **ligne 357**
  - **Problème** : la touche `M` est testée avec `event.physical_keycode == KEY_M`. Or `physical_keycode` vérifie l'emplacement physique QWERTY (qui correspond à la touche `,` / `?` sur un clavier AZERTY), si bien qu'appuyer sur `M` sur un clavier français AZERTY ne ramène pas au menu.
  - **Correction** : tester `keycode` (la touche logique selon la disposition du clavier) plutôt que `physical_keycode` :
    ```gdscript
    	elif en_pause and event is InputEventKey and event.pressed and event.keycode == KEY_M:
    ```

- **Fichier** : `scripts/main.gd`, **lignes 358 et 363** (avec `scripts/sons.gd`, **lignes 12 et 27-32**)
  - **Problème** : `_basculer_pause()` met `ambiance.stream_paused = en_pause`, mais l'autoload `Sons` n'est pas mis en pause ni arrêté au retour au menu. Si l'on met en pause juste après un but (`but` ~1 s, `foule_but` ~2 s) ou à la mi-temps (`sifflet_long` ~0,9 s), ces sons continuent de jouer pendant la pause et même après être revenu au menu via `M`.
  - **Correction** : ajouter deux petites fonctions dans `scripts/sons.gd` pour mettre en pause ou arrêter les lecteurs actifs, et les appeler dans `scripts/main.gd` (`_basculer_pause()` et avant `change_scene_to_file` sur `M`) :
    ```gdscript
    # Dans scripts/sons.gd :
    func mettre_en_pause(pause: bool) -> void:
    	for lecteur in lecteurs:
    		lecteur.stream_paused = pause

    func arreter_tout() -> void:
    	for lecteur in lecteurs:
    		lecteur.stream_paused = false
    		lecteur.stop()
    ```

## 🟢 Suggestion

- **Fichier** : `scripts/menu.gd`, **lignes 7, 36 et 85**
  - **Problème** : la constante `LIGNES` contient les quatre libellés `["Ton équipe", "Adversaire", "Mode", "Difficulté"]`, mais ceux-ci ne sont jamais utilisés (les textes sont construits dans `_mettre_a_jour()`), et la ligne 36 lit `LIGNES.size()` alors que la ligne 85 lit `labels_lignes.size()`.
  - **Correction** : supprimer `LIGNES` et écrire `var nb_lignes := labels_lignes.size() - 1 if regarder else labels_lignes.size()` à la ligne 36.
