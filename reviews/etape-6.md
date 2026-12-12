# Relecture — Étape 6 : IA, tacles et arrêts du gardien (`8149bb6`)

Vérifications prioritaires : aucune division par zéro dans l'anticipation du gardien (`vers_mon_but > 200.0` garantit `|velocity.x| > 200`), le gardien relance toujours après `0,8 s` (passe ou dégagement), l'alternance de `process_physics_priority` garantit l'équité entre les deux équipes, et la structure `class_name IA` + fonctions `static` est claire pour un débutant Godot.

## 🔴 Bloquant
Rien

## 🟠 Important
- **Fichier** : `scripts/joueur.gd`, **ligne 111** (et `scripts/ballon.gd`, **lignes 34-37**)
  - **Problème** : Lors d'un tacle réussi (`ballon.porteur = self`), `ballon.temps_depuis_prise` n'est pas remis à `0.0` immédiatement (il n'est réinitialisé qu'en fin de frame dans `ballon._physics_process` à priorité `10`), donc un autre joueur adverse à moins de `24 px` traité plus tard dans la même frame voit encore `temps_depuis_prise >= 0.5` et peut reprendre le ballon dans la foulée en contournant `PROTECTION_APRES_PRISE`.
  - **Correction** : ajouter une méthode simple sur `Ballon` et l'appeler lors du tacle :
    ```gdscript
    # dans ballon.gd
    func changer_porteur(nouveau: Joueur) -> void:
    	porteur = nouveau
    	_porteur_precedent = nouveau
    	temps_depuis_prise = 0.0
    ```
    ```gdscript
    # dans joueur.gd (_tenter_tacle)
    if randf() < chance:
    	ballon.changer_porteur(self)
    	porteur.delai_tacle = DELAI_ENTRE_TACLES
    ```

- **Fichier** : `scripts/ia.gd`, **lignes 183-193**
  - **Problème** : Dans `_gardien`, la sortie sur ballon libre (`ballon.position.distance_to(mon_but) < DISTANCE_SORTIE_GARDIEN`) est évaluée avant l'anticipation du tir (`vers_mon_but > 200.0`), si bien qu'un tir rapide entrant dans les `4 m` devant le but fait quitter sa ligne au gardien vers la position actuelle du ballon au lieu d'aller au point d'interception.
  - **Correction** : ne sortir chercher un ballon libre que s'il ne s'agit pas d'un tir rapide vers le but :
    ```gdscript
    if ballon.porteur == null and ballon.velocity.length() <= Ballon.VITESSE_MAX_CONTROLE \
    		and ballon.position.distance_to(mon_but) < DISTANCE_SORTIE_GARDIEN:
    	return _aller_vers(j, ballon.position)
    ```

- **Fichier** : `scripts/ia.gd`, **lignes 131-139**
  - **Problème** : Dans `_ligne_de_passe_libre`, le segment part de `de.position` avec un écart `ECART_LIGNE_DE_PASSE = 26.0`, donc dès qu'un adversaire s'approche à portée de tacle (`<= 24 px`) même *derrière* le porteur, la distance au début du segment est `< 26 px` et toutes les passes vers l'avant sont jugées bloquées.
  - **Correction** : faire partir le segment devant le porteur en direction du receveur pour ne pas compter un presseur situé derrière la passe :
    ```gdscript
    var depart := de.position.move_toward(vers.position, Joueur.RAYON * 2.0)
    var point := Geometry2D.get_closest_point_to_segment(autre.position, depart, vers.position)
    ```

## 🟢 Suggestion
- **Fichier** : `scripts/ia.gd`, **lignes 103 et 174**
  - **Problème** : Contrairement aux tirs (lignes 96 et 177), l'IA ne met pas à jour `j.orientation` vers `receveur.position` avant `j.passer(receveur)`, ce qui laisse le point blanc d'orientation (et le futur sprite) tourné dans l'ancienne direction au moment de la passe.
  - **Correction** : ajouter `j.orientation = (receveur.position - j.position).normalized()` juste avant `j.passer(receveur)`.

- **Fichier** : `scripts/joueur.gd`, **ligne 100**
  - **Problème** : `delai_tacle -= delta` décrémente en continu vers les valeurs négatives tant qu'aucun tacle n'est tenté.
  - **Correction** : borner à zéro avec `delai_tacle = maxf(0.0, delai_tacle - delta)`.
