# Relecture — Étape 2 : terrain de futsal (`aaba793`)

## 🔴 Bloquant
Rien

## 🟠 Important
Rien

## 🟢 Suggestion
- **Fichier** : `scripts/terrain.gd`, **ligne 122-125**
  - **Problème** : Les murs de ligne de but servent aussi de côtés des filets uniquement parce que `EPAISSEUR_MUR` (`60.0`) est plus grand que `PROFONDEUR_BUT` (`28.0`) ; si `EPAISSEUR_MUR` était réduit sous `28.0`, il y aurait un trou sur les côtés du filet.
  - **Correction** : utiliser `maxf(e, PROFONDEUR_BUT)` pour `x_exterieur` afin que la fermeture des filets reste garantie même si `EPAISSEUR_MUR` change :
    ```gdscript
    var x_exterieur := cote * (DEMI_LONGUEUR + maxf(e, PROFONDEUR_BUT))
    ```
