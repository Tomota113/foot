# Relecture — Étape 3 : joueur contrôlé au clavier (`09d64b1`)

## 🔴 Bloquant
Rien

## 🟠 Important
Rien

## 🟢 Suggestion
- **Fichier** : `scripts/joueur.gd`, **ligne 34**
  - **Problème** : `queue_redraw()` est appelé à chaque image physique même lorsque le joueur est immobile (ce qui redessinera inutilement tous les joueurs immobiles quand il y en aura 10).
  - **Correction** : n'appeler `queue_redraw()` que quand le joueur bouge (ou quand `est_controle` change), en attendant le passage aux sprites :
    ```gdscript
    if direction != Vector2.ZERO or velocity != Vector2.ZERO:
    	queue_redraw()
    ```
