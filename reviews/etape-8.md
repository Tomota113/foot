# Relecture — Étape 8 : ligue JSON, couleurs et stats (`41f2957`)

Vérifications prioritaires :
- **JSON absent ou syntaxe invalide** : `Ligue.charger()` renvoie `{}` et `main.gd` poursuit avec les équipes et couleurs par défaut (en revanche, un JSON valide mais structurellement mal formé peut planter — voir ci-dessous).
- **Équipe sans titulaire à un poste** : `Ligue.titulaires()` trie les titulaires en tête puis prend un remplaçant du poste demandé ou, à défaut, le premier joueur restant (tant qu'il y a au moins 5 joueurs).
- **Conflits de couleurs dans `data/ligue_zemoria.json`** (seuil `ECART_COULEUR_MIN = 0.45`, pelouse `#4f9a3a`) :
  - Contre la pelouse `#4f9a3a` : `NKO` (`#007A3D`, écart `0.334`) et `MAR` (`#008B8B`, écart `0.448`) sont `< 0.45` et passent à leur secondaire ; `DAB` (`#2B2D42`, `0.451`) et les 5 autres clubs (`0.631` à `0.750`) restent `>= 0.45`.
  - Deux à deux (principales) : `BEL` (`#FF6B00`) vs `KAS` (`#F2C230`) vaut `0.393` et `SOV` (`#6A1B9A`) vs `DAB` (`#2B2D42`) vaut `0.430` (résolus par l'échange de l'équipe 1 vers sa secondaire) ; les autres paires proches sont `>= 0.45` (`BEL`/`KOM` `0.454`, `TAD`/`SOV` `0.455`, `TAD`/`DAB` `0.456`). En revanche, **`NKO` vs `MAR`** pose un conflit bloquant après échange (voir 🔴).

## 🔴 Bloquant
- **Fichier** : `scripts/main.gd`, **lignes 75-87** (avec `data/ligue_zemoria.json`, **lignes 196-199 et 472-475**)
  - **Problème** : Lors d'un match `NKO` contre `MAR`, les deux clubs ont une couleur principale trop proche de la pelouse `#4f9a3a` (`0.334` et `0.448 < 0.45`) et échangent donc tous les deux vers leur couleur secondaire (`#F5F5F5` et `#FFF8E7`), dont l'écart RVB n'est que de `0.068` : `equipe == 1` ne vérifie pas l'écart *après* échange, et les 8 joueurs de champ portent deux maillots blancs quasi identiques.
  - **Correction** : après l'échange éventuel, si `maillots[1]` reste à moins de `ECART_COULEUR_MIN` de `maillots[0]` ou de `COULEUR_PELOUSE`, choisir une couleur contrastée dans une petite liste de secours (par ex. rouge, bleu, jaune, noir, blanc) différente de `maillots[0]` et de `COULEUR_PELOUSE`.

- **Fichier** : `scripts/ligue.gd`, **lignes 14 et 23-35**
  - **Problème** : Si un fichier JSON est syntaxiquement valide mais mal formé sur `"equipes"` (ex. `"equipes": null`, `"equipes": 123` ou `"equipes": "ab"`) ou si une équipe a moins de 5 joueurs / pas de liste `"joueurs"`, `donnees["equipes"].size()` ou `restants[0]` plante à l'exécution au lieu de continuer avec les équipes par défaut.
  - **Correction** : vérifier les types et tailles minimales dans `Ligue.charger()` (`donnees["equipes"] is Array`, et pour chaque équipe retenue dans `main.gd` : `is Dictionary` et `joueurs` est un `Array` d'au moins `FORMATION.size()` éléments) avant de lancer `_choisir_couleurs()` et `Ligue.titulaires()`.

## 🟠 Important
- **Fichier** : `scripts/main.gd`, **lignes 163-172** (et `scripts/ligue.gd`, **ligne 30**)
  - **Problème** : `_appliquer_fiche()` et `Ligue.titulaires()` accèdent directement aux clés `fiche["prenom"]`, `fiche["nom"]`, `fiche["numero"]`, `fiche["stats"]`, `stats[...]` et `joueur["poste"]` sans `.get()`, donc la moindre clé manquante (ou un `stats` absent) dans une fiche joueur fait planter le jeu au chargement.
  - **Correction** : utiliser `.get()` avec valeurs par défaut (en gardant `75` pour un `GB` si `gardien` manque) et borner les stats entre `1` et `99` :
    ```gdscript
    func _appliquer_fiche(joueur: Joueur, fiche: Dictionary) -> void:
    	joueur.prenom = str(fiche.get("prenom", ""))
    	joueur.nom = str(fiche.get("nom", ""))
    	joueur.numero = int(fiche.get("numero", 0))
    	var stats: Dictionary = fiche.get("stats", {}) if fiche.get("stats") is Dictionary else {}
    	joueur.stat_vitesse = clampi(int(stats.get("vitesse", joueur.stat_vitesse)), 1, 99)
    	joueur.stat_passe = clampi(int(stats.get("passe", joueur.stat_passe)), 1, 99)
    	joueur.stat_tir = clampi(int(stats.get("tir", joueur.stat_tir)), 1, 99)
    	joueur.stat_defense = clampi(int(stats.get("defense", joueur.stat_defense)), 1, 99)
    	joueur.stat_gardien = clampi(int(stats.get("gardien", 75 if joueur.poste == "GB" else joueur.stat_gardien)), 1, 99)
    ```
    Et dans `ligue.gd` ligne 30 : `if joueur is Dictionary and joueur.get("poste", "") == poste:`.

- **Fichier** : `scripts/main.gd`, **lignes 78-80**
  - **Problème** : `_choisir_couleurs()` suppose que chaque club contient `"abreviation"` et `"couleurs"` avec `"principale"` et `"secondaire"` valides, et plante si un JSON externe omet une de ces clés.
  - **Correction** : lire avec `.get()` et `Color.from_string(..., Color(...))` (ou valider ces clés dans `Ligue.charger()` pour retomber sur les équipes par défaut si le JSON est incomplet).

## 🟢 Suggestion
- **Fichier** : `scripts/main.gd`, **lignes 95-103 et 128-131**
  - **Problème** : `COULEURS_GARDIENS[0]` (`#39d98a`) a un écart de `0.409` (< `0.45`) avec `COULEUR_PELOUSE` (`#4f9a3a`) et la pelouse n'est pas ajoutée à `prises`, si bien que le gardien de l'équipe 0 joue presque toujours en vert menthe sur herbe verte.
  - **Correction** : inclure `COULEUR_PELOUSE` dans `prises` avant d'appeler `_couleur_gardien(prises)` (ou placer `#f2c230` en premier dans `COULEURS_GARDIENS`).

- **Fichier** : `scripts/hud.gd`, **lignes 42-46**
  - **Problème** : Si un joueur a un `nom` renseigné mais un `prenom` vide (clé absente), `afficher_joueur()` affiche `"#7 . Sankolo · ALA"` avec un point isolé.
  - **Correction** : n'ajouter `"%s. " % joueur.prenom.left(1)` que si `joueur.prenom != ""`.
