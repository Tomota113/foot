# Relecture — Étape 7 : règles du match, score, chrono, mi-temps et fin (`d5f71a4`)

Vérifications prioritaires : les buts sont comptés à la bonne équipe avant et après la mi-temps (y compris les buts contre son camp) grâce à `Joueur.sens` inversé à la mi-temps et au repère `_joueur_au_poste(0, "PIV").sens`, un joueur qui entre dans le but avec le ballon déclenche bien `_but()`, la bonne équipe engage (0 au début, 1 en 2e mi-temps, celle qui encaisse après un but), les joueurs et le ballon sont bien figés pendant les pauses via `Objets.process_mode = DISABLED`, et `reload_current_scene()` réinitialise proprement la scène.

## 🔴 Bloquant
Rien

## 🟠 Important
- **Fichier** : `scripts/main.gd`, **lignes 144-148** (et **lignes 87-90**)
  - **Problème** : Si un but est marqué sur l'image exacte où le chrono atteint zéro (`temps_restant <= 0.0`), `_but()` se déclenche normalement, mais à la fin des `2,5 s` de célébration, `_fin_de_pause()` appelle quand même `_preparer_engagement(a_encaisse)` : les joueurs se replacent au centre avec le chrono bloqué à `0:00` pendant `1 s` avant d'enchaîner aussitôt sur la mi-temps ou la fin du match dès la première image de `Etat.JEU`.
  - **Correction** : dans `_fin_de_pause()`, sous `Etat.BUT`, passer directement à la fin de période si le temps est écoulé :
    ```gdscript
    Etat.BUT:
    	hud.afficher_message("")
    	if temps_restant <= 0.0:
    		_fin_de_periode()
    	else:
    		var a_encaisse := 1 if signf(ballon.position.x) == _joueur_au_poste(0, "PIV").sens else 0
    		_preparer_engagement(a_encaisse)
    ```

- **Fichier** : `scripts/main.gd`, **lignes 97-100**
  - **Problème** : En fin de match (`Etat.FIN`), `Input.is_action_just_pressed("ui_accept")` réagit à **Entrée** mais aussi à **Espace**, qui est la touche `changer_joueur` ; si le joueur appuie sur Espace au moment du coup de sifflet final, la scène se recharge immédiatement sans lui laisser lire le score final (alors que l'aide indique `Entrée : rejouer`).
  - **Correction** : ignorer Espace sur l'écran de fin :
    ```gdscript
    Etat.FIN:
    	if Input.is_action_just_pressed("ui_accept") and not Input.is_action_just_pressed("changer_joueur"):
    		get_tree().reload_current_scene()
    ```

## 🟢 Suggestion
- **Fichier** : `scripts/joueur.gd`, **lignes 190-194** (et `scripts/main.gd`, **lignes 215-219**)
  - **Problème** : Pendant `PAUSE_ENGAGEMENT` (`1 s`), `Objets` est désactivé (`process_mode = DISABLED`), donc `Joueur._physics_process()` ne tourne pas ; comme ni `Joueur.replacer()` ni `Main._controler()` n'appellent `queue_redraw()`, le point blanc d'orientation reste figé dans l'ancienne direction et le triangle blanc de contrôle reste sous l'ancien joueur jusqu'au coup de sifflet.
  - **Correction** : ajouter `queue_redraw()` à la fin de `Joueur.replacer()` et appeler `joueur_controle.queue_redraw()` (avant et après changement) dans `Main._controler()`.

- **Fichier** : `scripts/ballon.gd`, **lignes 114-119**
  - **Problème** : `replacer()` ne réinitialise pas `temps_depuis_frappe`, `temps_depuis_prise` ni `_porteur_precedent` ; cela ne gêne pas aujourd'hui parce que `_preparer_engagement()` appelle `changer_porteur()` juste après, mais laisserait un état résiduel si `replacer()` était appelée seule.
  - **Correction** : remettre ces trois variables à `0.0` / `null` dans `Ballon.replacer()`.
