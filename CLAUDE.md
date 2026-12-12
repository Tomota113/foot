# Foot — jeu de foot 2D pixel art rétro

Jeu de foot 2D vu de dessus, style 8/16-bit, inspiré de Hoop Land (basket) : matchs jouables,
regardables (IA contre IA) ou simulés, et gestion de saisons poussée.

## Contexte du développeur
- Étudiant en L3 IA : à l'aise en Python, un peu de Java, **débutant sur Godot**.
- Teste lui-même dans l'éditeur Godot (F5) et fait un retour : on ne voit pas la fenêtre du jeu.
- Toujours répondre en **français**. Expliquer en 2-3 phrases chaque nouvelle notion Godot.

## Technique
- Moteur : **Godot 4.7.2 stable**, langage **GDScript** uniquement (pas de C#).
- En ligne de commande, l'exécutable s'appelle `godot4` (pas `godot`).
  - Vérifier que le projet se charge : `godot4 --headless --path . --quit-after 60`
- Rendu : « GL Compatibility », fenêtre 1280×720, filtrage des textures « nearest » (pixel art net).
- Éditeur de code : Antigravity. GDScript s'indente avec des **tabulations**.

## Arborescence
```
project.godot   configuration du projet (scène de départ, fenêtre, rendu)
scenes/         scènes Godot (.tscn)
scripts/        scripts GDScript (.gd)
assets/raw/      images brutes générées            → agy
assets/sprites/  sprites finaux + assets/README.md → agy
data/           ligues en JSON (data/ligue_<id>.json) → agy ; format dans data/README.md → Claude
reviews/        relectures du code (reviews/etape-X.md) → agy
tools/          scripts Python (Pillow, validation des données) → agy
AGY.md          rôle permanent d'agy → Claude
docs/           direction visuelle et image de référence → Claude
```

## Organisation à deux agents
- **Claude** (Claude Code) pilote le projet : il code dans `scripts/` et `scenes/`, décide du
  travail d'**agy** (agent d'Antigravity) et écrit ses prompts. L'utilisateur fait le facteur.
- Rôle permanent d'agy : voir `AGY.md`. agy ne touche **jamais** `scripts/` ni `scenes/` ;
  il écrit seulement dans `reviews/`, `assets/`, `data/`, `tools/`. Il ne commite pas.
- Claude ne modifie pas `reviews/`, `assets/`, `data/`, `tools/` sans demander à l'utilisateur.
  Exception : `data/README.md` (format des données), écrit par Claude.
- **Chacun son tour (relais strict)** : un seul agent travaille à la fois. Tant qu'agy n'a pas
  fini sa mission, Claude n'envoie **aucun nouveau prompt agy**. Quand l'utilisateur dit
  qu'agy a fini, Claude vérifie son résultat, fait sa propre partie, puis seulement donne le
  prompt suivant d'agy. Un seul prompt agy à la fois.
- Quand l'utilisateur dort, Claude pilote agy lui-même avec la ligne de commande `agy`
  (`agy -p "<prompt>"` depuis le dossier du projet), en gardant le même relais.
- Quand il y a du travail pour agy, Claude termine sa réponse par un bloc
  **« 👉 PROMPT POUR AGY »** prêt à copier, qui commence toujours par « Lis CLAUDE.md et AGY.md ».
- À la fin de chaque étape validée (après le commit) : prompt de relecture
  (agy écrit `reviews/etape-X.md`, points 🔴 bloquant / 🟠 important / 🟢 suggestion).
- Relecture reçue : Claude corrige les 🔴 et 🟠, et explique s'il n'est pas d'accord avec un point.
- Sprites prêts dans `assets/sprites/` : c'est Claude qui décide quand remplacer les formes simples.
- Commits : Claude ne commite que ses propres fichiers (`git add` ciblé, jamais `git add -A`
  quand agy a du travail en cours). Le travail d'agy est commité à part, une fois validé.

### Piloter agy en ligne de commande
- Commande : `agy -p "<prompt>" --mode auto --print-timeout 0` lancée depuis la racine du projet
  (mode auto validé par l'utilisateur le 12/12/2026 : agy écrit et lance ses commandes seul).
- Nano Banana est accessible via le sous-agent `image-generator` d'agy, mais soumis à un quota
  (erreur 429 `RESOURCE_EXHAUSTED`). Si le quota est épuisé : faire faire à agy le travail sans
  génération (Pillow, données) et reporter la génération.
- Après chaque mission d'agy : `git status` + vérification (validateur, aperçu des sprites)
  avant de commiter son travail dans un commit séparé.

### État du travail d'agy
- Mission 2, premier lot (12/12) : sprites vus de dessus, **une seule orientation (vers +X)**,
  à faire pivoter avec `rotation = direction.angle()` ; idle 2 frames, run 4 frames de 24×24,
  une ligne par fichier. Couleurs d'équipe intégrées (rouge, bleu, gardien jaune) : il manque un
  calque de maillot en niveaux de gris pour colorer selon l'équipe. Ballon en 12×12 (4 frames).
  `pitch.png` et `goal_*.png` existent mais le terrain reste dessiné en code pour l'instant.
  Claude accepte ce choix « rotation » (plus simple que 3 orientations en vue de dessus).
- Mission 3 (données) : faite la nuit du 12/12 → `data/ligue_zemoria.json` (Ligue Nationale de
  Zémoria, 8 équipes), validée par `tools/valider_donnees.py`.
- Calques de maillot (12/12) : `assets/sprites/{player,goalkeeper}_{body,kit}_{idle,run}.png`.
  Dans Godot : deux Sprite2D superposés, `kit.modulate = couleur de l'équipe`. Vérifié par Claude.
- Relectures des étapes 2, 3, 4 (`reviews/etape-2.md` à `etape-4.md`) : un seul 🟠 (ballon bloqué
  contre un mur pendant la conduite) → corrigé. 🟢 non appliqués : `maxf` sur l'épaisseur des murs
  (constantes fixes, inutile) et `queue_redraw()` conditionnel (le dessin sera remplacé par des
  sprites) ; « joueur le plus proche » pour la prise de balle → fait à l'étape 5.

### Nuit du 12/12 (utilisateur absent)
- Autorisé : piloter agy, coder les étapes 4 et 5 avec tests headless, commiter chaque étape
  avec la mention « à tester » ; l'utilisateur teste tout au réveil.
- Bilan : étapes 4 et 5 codées, testées en headless et commitées ; données de la ligue, calques de
  maillot et relectures 2 à 5 faits par agy et commités à part. Relecture 5 : aucun point.
  agy n'a pas `godot4` dans son environnement : ses relectures sont statiques (lecture du code).
- Prochaine étape : l'utilisateur teste les étapes 3, 4 et 5 dans Godot, puis étape 6 (IA).

### Nuit du 12 au 13/12 (utilisateur absent)
- Retour de l'utilisateur après avoir joué : « c'est grave nul pour l'instant », « je veux meilleur ».
- Autorisé : continuer sans s'arrêter (étapes 6, 7, 8, intégration des sprites, finition), piloter
  agy, commiter chaque étape « à tester ». Doser l'effort pour que les quotas (Claude : 5 h et
  hebdo ; agy : Nano Banana) tiennent jusqu'à leur prochaine réinitialisation (vérifier avec
  l'outil d'usage avant chaque gros morceau).
- Prompts d'agy prêts dans `docs/prompts_agy/` (lancer avec
  `agy -p "$(cat docs/prompts_agy/<fichier>)" --mode auto --print-timeout 0` en arrière-plan).
- Bilan de la nuit (tout commité « à tester », relu par agy, 🔴/🟠 corrigés) : étapes 6, 7, 8, menu,
  sons, buts et sprites 3/4 d'agy (joueurs, gardiens, stade), tacle glissé, tir chargé, buteurs et
  statistiques de fin de match, pause, difficulté, secousse au but (seule nouveauté pas encore relue).
- Prochaine étape : l'utilisateur joue et donne son avis ; selon son retour, réglages du gameplay
  ou suite (touches et corners, ballon en l'air / lob, modes de saison de la vision long terme).

## Conventions
- Fichiers et dossiers en `snake_case` (`ball.gd`, `main.tscn`), un script par scène en général.
- Variables et fonctions en `snake_case`, constantes en `MAJUSCULES`, `class_name` en `PascalCase`.
- Typage statique quand c'est simple (`var vitesse: float = 200.0`, `-> void`).
- Commentaires en français, courts et clairs. Code simple, lisible par un débutant Godot :
  pas d'architecture compliquée.
- Une étape à la fois. À la fin d'une étape : mettre à jour ce fichier, commit git avec un
  message clair (sans mention de Claude/IA).
- **Tests : c'est Claude qui les fait** (tests headless + captures). L'utilisateur ne veut pas de
  liste de vérifications : il veut juste jouer. Claude lance le jeu pour lui
  (`godot4 --path .` en arrière-plan) et lui donne seulement les touches et ce qui est nouveau.

## Direction visuelle (décidée le 12/12)
- Cible : `docs/reference_visuelle_3-4.jpg` (vue 3/4, pixel art 16-bit, tribunes, couleurs chaudes).
  Cahier des charges complet : `docs/direction_visuelle.md` (fait foi pour agy et Claude).
- Rendu en 640×360 agrandi ×2 ; caméra fixe `zoom = 0.5` ; 1 px d'art = 2 px du monde (28 px/m
  inchangé pour le gameplay) ; sprites en `scale = 2` ; tri par profondeur des joueurs et du ballon.
- La logique du jeu (positions, physique, passes) reste en 2D vue de dessus : seul l'affichage change.
- Les sprites « vue de dessus » du premier lot sont abandonnés (à archiver par agy).
- L'utilisateur a choisi : look 3/4 AVANT l'IA (étape 6).

## Vision long terme (ne pas coder maintenant)
- Modes : Carrière, Franchise (mercato, jeunes, contrats), Commissioner (toute la ligue).
- Équipes et joueurs fictifs, ligues africaines fictives par défaut, ligues modifiables
  importables/exportables en JSON.
- Passage au foot à 11 après le prototype futsal.

## Phase 1 : prototype de match futsal 5 contre 5
Touches : flèches = bouger, **X** = passer (sans le ballon : tacle glissé), **C** = tirer (garder
enfoncé pour charger),
**Espace** = changer de joueur ;
**Échap** = pause (en pause : Échap = reprendre, M = menu) ;
menu : flèches + Entrée ; fin de match : Entrée = revanche, Échap = menu.
Le ballon rebondit sur les bords (pas de touches ni de corners pour l'instant).
Physique du ballon maison (vitesse + frottement + rebond), pas de RigidBody2D.

| # | Étape | État |
|---|---|---|
| 1 | Mise en place du projet (dossiers, .gitignore, CLAUDE.md, scène vide) | ✅ validé |
| 2 | Terrain futsal 40×20 m, lignes, buts, murs | ✅ validé |
| 3 | Joueur contrôlé au clavier | ✅ commité, à tester par l'utilisateur |
| 4 | Ballon : frottement, rebonds, conduite, tir | ✅ commité, à tester par l'utilisateur |
| 5 | Équipes 5v5 (losange 1-2-1 + gardien), passe, changement de joueur | ✅ commité, à tester par l'utilisateur |
| 5b | Look 3/4 : sprites d'agy (3/4) + intégration (résolution 640×360, tri par profondeur) | ✅ commité, à tester par l'utilisateur |
| 6 | IA de base (zones, pressing, porteur, gardien) | ✅ commité, à tester par l'utilisateur |
| 7 | Règles : buts, score, engagement, chrono 2×3 min, fin de match | ✅ commité, à tester par l'utilisateur |
| 8 | Stats JSON (`data/ligue_<id>.json`, produit par agy) qui influencent le jeu | ✅ commité, à tester par l'utilisateur |

## Journal d'avancement
- **Étape 1** : projet créé. Scène principale `scenes/main.tscn` (Node2D + Label de test),
  script `scripts/main.gd`.
- **Étape 2** : `scenes/terrain.tscn` + `scripts/terrain.gd` (`class_name Terrain`).
  Dessin par `_draw()` (bandes d'herbe, lignes, surfaces en D, points 6 m et 10 m, buts).
  Murs invisibles créés en code (`StaticBody2D` « Murs ») : bords + côtés et fond des filets,
  ouvertures des buts libres. `main.tscn` = Camera2D (centrée en 0,0) + Terrain ; le Label de
  test est supprimé.
- **Étape 3** : actions clavier dans `project.godot` (section `[input]`, touches *physiques* :
  `gauche`, `droite`, `haut`, `bas`, `passer` = X, `tirer` = C, `changer_joueur` = Espace).
  `scenes/joueur.tscn` + `scripts/joueur.gd` (`class_name Joueur`) : `CharacterBody2D` en
  `motion_mode` flottant (vue de dessus), cercle de collision de rayon 10. Accélération/freinage
  avec `move_toward`, `move_and_slide()`. `@export` : `couleur_maillot`, `est_controle`,
  `stat_vitesse` (1-99 → vitesse max 140 + 1,4 × stat px/s, soit 5 à 10 m/s).
  Dessin : ombre, rond, point d'orientation, anneau jaune si contrôlé.
  Un joueur contrôlé est placé dans `main.tscn` en (-120, 0). Il peut entrer dans les buts.
- **Étape 4** : `scenes/ballon.tscn` + `scripts/ballon.gd` (`class_name Ballon`), placé au
  centre dans `main.tscn` (après le joueur : il est traité et dessiné après lui).
  Physique maison avec `move_and_collide` : frottement `velocity *= 1 - 0.8 × delta`, arrêt sous
  8 px/s, rebond `velocity.bounce(normale) × 0.7`. Dans un but (|x| > `DEMI_LONGUEUR`) : rebond × 0.1
  et frottement 6 → le ballon reste dans le filet.
  Pendant la conduite, si le ballon touche un mur, il glisse le long (`get_remainder().slide()`).
  Conduite : `porteur` (Joueur ou null). Prise de balle si ballon < 450 px/s et joueur à moins de
  19 px ; le ballon suit un point 18 px devant le porteur (60 % du chemin par image), perdu si
  bloqué à plus de 40 px. Le frappeur ne peut pas reprendre le ballon pendant 0,3 s.
  Tir (C) dans `joueur.gd` : puissance 450 + 4 × `stat_tir` px/s, écart d'angle aléatoire de 12°
  (stat 1) à 2° (stat 99). Course à 90 % avec le ballon.
  Groupes (définis dans les .tscn) : `joueurs`, `ballon`.
- **Étape 5** : `main.gd` = le match. Il crée les 10 joueurs en code (`preload` de joueur.tscn +
  `instantiate()`) dans le nœud `Joueurs` (placé AVANT `Ballon` dans l'arbre : le ballon est traité
  après les joueurs). Formation `FORMATION` en mètres pour l'équipe de gauche (GB -19, FIX -12,
  ALA -7/±6, PIV -3,5), x inversé pour l'équipe de droite. Couleurs en dur pour l'instant
  (rouge/bleu, gardiens jaune/orange) : les couleurs JSON viendront à l'étape 8.
  `Joueur` : `equipe` (0 = gauche = humain), `poste`, `stat_passe`. Passe (X) : receveur = coéquipier
  à moins de 60° de l'orientation (score = angle + distance/400), sinon passe dans le vide de 200 px.
  Vitesse de passe = distance × FROTTEMENT + 180 (arrive à ~180 px/s, donc contrôlable), max 650.
  Imprécision 8° → 1° selon `stat_passe`. Prise de balle : le joueur le plus proche (relecture 4).
  Contrôle : à la réception d'une passe, le contrôle passe au receveur ; Espace = joueur de champ le
  plus proche du ballon (jamais le GB), ignoré si on a le ballon. L'équipe de droite est immobile.
- **Étape 5b (partie 1)** : `project.godot` en 640×360, `stretch/mode = "viewport"`,
  `scale_mode = "integer"`, fenêtre 1280×720. Camera2D `zoom = 0.5`, position (0, -40).
  `main.tscn` : `Objets` (`y_sort_enabled`) contient `Joueurs` (`y_sort_enabled`) et `Ballon` →
  tri par profondeur. `terrain.gd` dessine : décor provisoire (ciel, tribune, sable, panneaux),
  pelouse `assets/sprites/terrain.png` (×2), buts provisoires « debout » (filet + poteaux).
  `joueur.gd` : silhouette provisoire en 3/4 (ombre d'agy, jambes, short, maillot, tête), pieds en
  (0, 0), triangle blanc sous le joueur contrôlé ; `couleur_short`, `couleur_peau`.
  `ballon.gd` : sprite d'agy animé selon la distance roulée + ombre. `docs/.gdignore` : Godot
  n'importe pas les images de docs/.
- **Étape 6** : `scripts/ia.gd` (`class_name IA`, fonctions `static`) appelé par `joueur.gd` pour
  tout joueur non contrôlé. Sans ballon : le joueur de champ le plus proche du ballon y va (presse
  ou ballon libre) — dans l'équipe humaine seulement pour les ballons libres ; personne ne presse
  un gardien qui a le ballon ; les autres vont à leur place dans le bloc (`position_base` décalée
  de 60 % du x du ballon, y = 0,8 × base + 0,4 × ballon, +3 m quand l'équipe a le ballon).
  Porteur (décision toutes les 0,35 s) : tir à moins de 9 m (point au hasard entre les poteaux),
  passe au démarqué si un adversaire est à moins de 2,2 m (`meilleur_receveur` : ligne de passe libre,
  vers l'avant), sinon il avance en s'écartant de l'adversaire. Gardien : 1,2 m devant sa ligne,
  suit le ballon (y × 0,35), anticipe les tirs, sort sur les ballons libres à moins de 4 m, relance
  après 0,8 s (ou dégage s'il n'y a personne).
  Tacles (`joueur.gd`, humain compris, automatiques) : à moins de 24 px du porteur adverse, toutes
  les 1 s, chance 25 % + (défense − vitesse du porteur)/300 (5 à 70 %) ; porteur protégé 0,5 s
  après une prise ; le taclé ne peut pas retacler tout de suite. Le gardien n'est pas taclable.
  Arrêts (`ballon.gd`) : un seul essai par gardien et par tir, chance 95 % − (vitesse − (400 +
  3 × stat_gardien))/600 (15 à 95 %), portée +12 px. Nouvelles stats : `stat_defense`,
  `stat_gardien` (GB à 75 en attendant le JSON). `main.gd` : `humain_joue` (false = IA contre IA),
  le contrôle ne passe jamais au gardien, et **l'équipe traitée en premier alterne à chaque image**
  (`process_physics_priority` 1/2, ballon à 10) : sinon l'équipe traitée en second gagnait 2 fois
  plus de matchs.
  Banc d'essai : match IA contre IA de 6 min simulé en 2 s (`godot4 --headless --fixed-fps 60`).
  Résultat : ~2 à 3 buts par match, ~30 tirs, possession équilibrée, équité vérifiée en miroir.
  Relecture 5b + 6 (agy) : 3 🟠 corrigés — `Ballon.changer_porteur()` démarre la protection au moment
  du tacle ; le gardien ne « sort » pas sur un tir (il l'anticipe) ; une ligne de passe part 20 px
  devant le passeur (un presseur derrière lui ne bloque plus toutes les passes).
- **Étape 7** : `main.gd` = déroulement du match avec `enum Etat { ENGAGEMENT, JEU, BUT, MI_TEMPS, FIN }`.
  Pendant les pauses (1 s avant l'engagement, 2,5 s après un but, 3 s à la mi-temps) le nœud `Objets`
  passe en `process_mode = DISABLED` (joueurs et ballon figés) et le chrono s'arrête. But = ballon
  derrière une ligne de but (`ballon.est_dans_un_but()`) ; l'équipe qui encaisse engage (son pivot
  placé derrière le ballon au centre, avec le ballon). Chrono 2 × 3 min décompté par mi-temps.
  Mi-temps : changement de côté (`Joueur.sens` inversé, `position_base.x` en miroir) ;
  `sens_attaque()` renvoie `sens`. Fin : écran de résultat, Entrée = `reload_current_scene()`.
  `Joueur.replacer()`, `Ballon.replacer(endroit)`. HUD : `scenes/hud.tscn` + `scripts/hud.gd`
  (`class_name Hud`, CanvasLayer) : bandeau score + chrono + pastilles de couleur, gros message
  central + ligne d'aide. Noms provisoires « ROU » / « BLE ». `project.godot` :
  `gui/theme/default_font_antialiasing = 0` (texte net, pixel art).
- **Étape 8** : `scripts/ligue.gd` (`class_name Ligue`, `static`) : `charger(chemin)` (FileAccess +
  `JSON.parse_string`, Dictionary vide + `push_error` si erreur) et `titulaires(equipe, postes)`.
  `main.gd` tire au hasard 2 équipes de `data/ligue_zemoria.json` (l'humain joue la première) :
  abréviations dans le HUD, stats des 5 titulaires (vitesse, passe, tir, défense, gardien), prénom,
  nom, numéro (`Joueur.prenom/nom/numero`). Maillot = couleur principale, short = secondaire,
  inversés si la principale se confond avec la pelouse ou avec le maillot adverse (écart RVB < 0,45).
  Gardiens : première couleur de `COULEURS_GARDIENS` assez différente des deux maillots et de
  l'autre gardien. HUD : nom du joueur contrôlé en bas à gauche. Sans ligue : couleurs et stats
  par défaut. Réglages après essais (stats très étagées dans la ligue, KOM 82 de moyenne → DAB 57) :
  arrêts du gardien et tacles moins sensibles aux stats. Banc d'essai (10 matchs IA) : ~3,5 buts
  par match, l'équipe la plus forte gagne le plus souvent, surprises possibles.
  Relecture 7 + 8 (agy) : 2 🔴 et 4 🟠 corrigés — maillots : principale, sinon secondaire, sinon
  `COULEURS_SECOURS` (NKO contre MAR finissaient tous deux en blanc ; écart minimal vérifié sur les
  56 paires = 0,45) ; `Ligue.charger()` écarte les équipes mal formées (`_equipe_valide`) et renvoie
  vide s'il en reste moins de 2 (repli sur les équipes par défaut) ; stats bornées 1-99 ; but sur le
  gong → fin de période directe ; Espace ne relance pas le match sur l'écran de fin.
- **Menu et confort** : `scenes/menu.tscn` + `scripts/menu.gd` = scène de départ (`run/main_scene`).
  Choix de son club, de l'adversaire (jamais le même) et du mode Jouer / Regarder (IA contre IA),
  note moyenne des titulaires affichée. Les choix passent au match par `scripts/partie.gd`
  (`class_name Partie`, variables `static` qui survivent au changement de scène). `main.gd`
  (`class_name Main`) lit `Partie.clubs` ; sans menu (F6 sur main.tscn) : deux clubs au hasard.
  Fin de match : Entrée = revanche (`reload_current_scene`), Échap = menu. Contrôle automatique :
  quand l'adversaire récupère le ballon, on prend le joueur de champ le plus proche du ballon.
  Relecture du menu (agy) : 1 🟠 corrigé (`nom` du club vérifié dans `Ligue._equipe_valide`).
- **Sons** : `scripts/sons.gd` = **autoload** `Sons` (section `[autoload]` de `project.godot`),
  8 `AudioStreamPlayer` utilisés chacun son tour ; `Sons.jouer(nom, volume_db)`, `Sons.siffler(fois)`.
  Fichiers d'agy `assets/sons/*.wav` (`tools/generer_sons.py`). Branchés : passe, tir (joueur.gd),
  rebond > 80 px/s et arrêt du gardien (ballon.gd), sifflet au coup d'envoi, 1 sifflet long à la
  mi-temps et 3 à la fin, jingle + clameur au but (main.gd), bips du menu. Murmure de foule :
  nœud `Ambiance` (AudioStreamPlayer) de main.tscn relancé par son signal `finished`.
  (Dans les scripts de test, « resources still in use at exit » est normal : la scène est encore
  là quand le test quitte.)
- **Buts d'agy** (12/12, 1h40) : `terrain.gd` dessine `but_gauche.png` / `but_droit.png` (×2) en
  plaçant le pied du poteau du bas (repère d'`assets/README.md`) sur (±560, 42). Le reste des sprites
  3/4 (joueurs, gardiens, stade) attend le quota Nano Banana (réinitialisation annoncée vers 04h46).
- **Sprites 3/4 d'agy** (12/12, ~5h30) : `joueur.gd` dessine les planches `assets/sprites/{joueur,gardien}_
  {corps_1..3,maillot,short}.png` (chargées une fois dans `static var _sprites`) avec
  `draw_texture_rect_region` : corps (variante de peau au hasard), puis maillot et short en gris clair
  teintés par le paramètre `modulate` (couleurs du club). Ligne de la planche = animation (repos /
  course / frappe 0,24 s après une passe ou un tir) × vue (face / dos / profil droit, retourné avec
  `draw_set_transform` pour la gauche). Gardien : case 32×32, ligne 9 = plongeon (0,45 s) sur un arrêt
  (`Joueur.plonger()` appelé par `ballon.gd`). Tacle glissé = image de course couchée. Si un fichier
  manque : silhouette en formes simples (`_dessiner_silhouette`). `terrain.gd` : fond `stade_fond.png`
  (640×360, zone verte en (40, 60) sous la pelouse) à la place du décor provisoire.
  Relecture (agy) : 1 🟠 corrigé — `replacer()` remet à zéro glissade, au sol, frappe, plongeon et
  redessine (sinon pose figée pendant la pause d'engagement) ; 🟢 appliqués (texture nulle → silhouette,
  repère remis à la fin de la silhouette, commentaire obsolète).
- **Tacle glissé** (`joueur.gd`) : X sans le ballon = glissade droit devant (0,3 s, élan 1,7 × la
  vitesse de pointe), prise du ballon si on passe à moins de 36 px du porteur avec +25 % de chance,
  puis 0,45 s au sol (on ne bouge plus). Le joueur est dessiné couché (`draw_set_transform`).
  Le tacle automatique reste actif pour tout le monde. Essai : ~45 % de réussite à portée.

- **Tir chargé** (`joueur.gd`) : C enfoncé remplit `charge_tir` de 0 à 1 en 0,5 s (jauge jaune → rouge
  au-dessus de la tête) ; le tir part au relâchement ou quand la jauge est pleine, à
  `lerpf(FORCE_TIR_MIN = 0.6, 1, charge)` × la puissance maximale. `tirer(force = 1.0)` : l'IA tire à fond.
  Charge annulée si on perd le ballon.

- **Buteurs et statistiques** : `Joueur` émet le **signal** `a_tire(joueur, cadre)` à chaque tir
  (`cadre` = trajectoire entre les poteaux adverses, `_tir_cadre`) ; `main.gd` le connecte dans
  `_creer_equipe` et compte `tirs` / `tirs_cadres`, plus `possession` (secondes avec le ballon).
  Buteur = `Ballon.dernier_joueur()` (porteur, sinon dernier frappeur ; autre équipe = « c.s.c. »),
  affiché sous « BUT ! » et noté avec la minute (1 à 6). Fin de match : `Hud.afficher_stats(lignes)`,
  panneau `Stats` (3 Labels : gauche, intitulés, droite) avec tirs, tirs cadrés, possession, buteurs.
  Relecture (agy) : 2 🔴 et 3 🟠 corrigés — pas de prise ni d'arrêt quand le ballon est déjà dans le
  filet (faux c.s.c. du gardien) ; un gardien qui prend le ballon se tourne vers le terrain
  (`Ballon._donner_au_joueur`) ; charge du tir annulée dans `replacer()` et à chaque pause ;
  `Ballon.dernier_touche` (mis à jour à chaque prise, tacle, conduite) pour le buteur ; tableau plus
  large, buts groupés par joueur (« Mohlomi 1' 4' »), 4 lignes de buteurs au plus, hauteur adaptée.
  🟢 appliqués : minute bornée par mi-temps, dégagements du gardien non comptés comme tirs.

- **Pause** (`main.gd`) : Échap pendant le match (`_unhandled_input`, sauf écran de fin) → `en_pause`,
  `Objets` figé, chrono arrêté, murmure de foule en pause (`stream_paused`), message « PAUSE » ;
  Échap reprend (message précédent remis, `_changer_etat(etat, minuteur)`), M = menu.
  Relecture (agy) : 3 🟠 corrigés — charge du tir annulée à la mise en pause (`_annuler_charges_tir`) ;
  M testé avec `keycode` (la lettre de la touche, AZERTY compris) et non `physical_keycode` ;
  bruitages en pause avec le match (`Sons.mettre_en_pause`) et coupés en allant au menu
  (`Sons.arreter_tout`, `_aller_au_menu`).

- **Difficulté** (menu, ligne « Difficulté », cachée en mode Regarder) : `Partie.difficulte` (0 facile,
  1 normal, 2 difficile, gardée d'un match à l'autre) ; `Main.BONUS_DIFFICULTE` = −15 / 0 / +10 ajoutés
  à toutes les stats des joueurs de l'IA (`_ajuster_difficulte`, bornes 1-99) quand un humain joue.

- **Secousse au but** (`main.gd`, `_process`) : 0,5 s de secousse de la caméra (`offset` ±5 px) avec un
  léger zoom (+3 %) qui cache les bords du décor ; s'éteint progressivement, figée pendant la pause.

## Couches de collision (physique 2D)
- Couche 1 = murs (StaticBody2D du terrain, valeur par défaut).
- Couche 2 = joueurs : `collision_layer = 2`, `collision_mask = 3` (murs + autres joueurs).
- Couche 3 = ballon : `collision_layer = 4`, `collision_mask = 1` (murs seulement ; il traverse
  les joueurs, la prise de balle est gérée par distance dans `ballon.gd`).

## Tester sans fenêtre (Claude)
- Scripts de test temporaires (`extends SceneTree`, lancés avec `godot4 --headless --path . -s <script>`)
  rangés dans le scratchpad, pas dans le projet. Simuler les touches avec `Input.action_press()`.
- `--fixed-fps 60` fait tourner la simulation aussi vite que possible (6 min de match en 2 s).
- Dans un script `-s`, les nœuds créés dans `_ready()` n'existent qu'après `await physics_frame`.
- Si l'éditeur est ouvert, le cache des `class_name` peut ne pas être à jour en ligne de commande :
  dans ces scripts de test, ne pas typer avec les `class_name` du projet.

## Repères du terrain (constantes de `Terrain`, en pixels)
- Échelle : `Terrain.PX_PAR_METRE` = 28 px pour 1 m. Centre du terrain = (0, 0), y vers le bas.
- `DEMI_LONGUEUR` = 560 (lignes de but en x = ±560), `DEMI_LARGEUR` = 280 (touches en y = ±280).
- Buts : `LARGEUR_BUT` = 84 (poteaux en y = ±42), `PROFONDEUR_BUT` = 28.
- Équipe de gauche défend le but en x négatif, équipe de droite le but en x positif.
- Toujours réutiliser ces constantes plutôt que des nombres en dur.
