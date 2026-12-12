# Relecture — Menu d'avant-match et changement de joueur automatique (`c808ecd`)

Vérifications effectuées : passage des choix via `Partie` (`scripts/partie.gd`), mode « Regarder (IA contre IA) », repli si la ligue est illisible, revanche (`Entrée`) et retour au menu (`Échap`) en fin de match, sélection de deux clubs toujours distincts, et changement automatique de joueur sur perte/récupération de balle (`_gerer_controle()` dans `scripts/main.gd`).

## 🔴 Bloquant
Rien.

## 🟠 Important
- **Fichier** : `scripts/menu.gd`, **ligne 69** (avec `scripts/ligue.gd`, **ligne 39**)
  - **Problème** : `_mettre_a_jour()` lit `club["nom"]` directement sans `.get()`, alors que `Ligue._equipe_valide()` vérifie `abreviation`, `couleurs` et `joueurs` mais pas `nom` ; si un JSON externe omet la clé `"nom"` sur un club, il passe `Ligue.charger()` puis fait planter le menu (`Invalid get index 'nom'`).
  - **Correction** : utiliser `club.get("nom", club["abreviation"])` dans `scripts/menu.gd` (et/ou ajouter `not equipe.get("nom") is String` dans `Ligue._equipe_valide()`).

## 🟢 Suggestion
- **Fichier** : `scripts/menu.gd`, **lignes 20-24 et 32**
  - **Problème** : quand la ligue est vide, `change_scene_to_file.call_deferred(SCENE_MATCH)` attend la fin de l'image ; si une touche arrive pendant cette image, `_unhandled_input()` lit `equipes[choix[0]]` sur un tableau vide et plante.
  - **Correction** : appeler `set_process_unhandled_input(false)` avant `return` dans le bloc `if ligue.is_empty():` (ou ajouter `if equipes.is_empty(): return` au début de `_unhandled_input()`).
