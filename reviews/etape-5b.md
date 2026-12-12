# Relecture — Étape 5b : rendu 3/4, partie 1 (`43c0b2d`)

## 🔴 Bloquant
Rien

## 🟠 Important
Rien

## 🟢 Suggestion
- **Fichier** : `scripts/terrain.gd`, **lignes 49-50 et 61-83** (et `scenes/main.tscn`, **lignes 14-22**)
  - **Problème** : `_dessiner_but` est dessiné dans `Terrain` avant le nœud `Objets`, donc lorsque le ballon entre dans le but ou qu'un joueur passe près du poteau du haut, il s'affiche par-dessus le filet et la barre transversale au lieu d'être derrière.
  - **Correction** : quand les sprites `but_gauche.png` et `but_droit.png` seront intégrés, les placer comme enfants de `Objets` (`y_sort_enabled = true`) pour qu'ils soient triés en profondeur avec les joueurs et le ballon.
