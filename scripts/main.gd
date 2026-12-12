extends Node2D
# Scène principale = le match : crée les deux équipes, gère le joueur contrôlé au clavier,
# le chrono, le score, les coups d'envoi, la mi-temps et la fin du match.
# Arbre : Camera2D, Terrain, Objets (tri par profondeur) → Joueurs (les 10, créés ici) et Ballon, Hud.

const SCENE_JOUEUR := preload("res://scenes/joueur.tscn")
const EQUIPE_HUMAINE := 0  # l'humain joue l'équipe de gauche

# Losange 1-2-1 + gardien, pour une équipe qui attaque vers la droite, en mètres (centre = (0, 0)).
# L'équipe qui attaque vers la gauche prend les mêmes places avec x inversé.
const FORMATION := [
	{"poste": "GB", "place": Vector2(-19.0, 0.0)},
	{"poste": "FIX", "place": Vector2(-12.0, 0.0)},
	{"poste": "ALA", "place": Vector2(-7.0, -6.0)},
	{"poste": "ALA", "place": Vector2(-7.0, 6.0)},
	{"poste": "PIV", "place": Vector2(-3.5, 0.0)},
]
# Couleurs provisoires (les vraies couleurs des clubs viendront du JSON à l'étape 8).
const COULEURS_MAILLOTS := [Color("c8102e"), Color("0047ab")]
const COULEURS_SHORTS := [Color("ffffff"), Color("ffd700")]
const COULEURS_GARDIENS := [Color("f2c230"), Color("39d98a")]
const COULEURS_PEAU := [Color("8d5524"), Color("5c3a1e"), Color("c68642"), Color("3d2314"), Color("a0662f")]

# Déroulement du match. Un « enum » donne des noms à des nombres : Etat.JEU vaut 1, etc.
enum Etat { ENGAGEMENT, JEU, BUT, MI_TEMPS, FIN }
const DUREE_MI_TEMPS := 180.0  # secondes de jeu par mi-temps (2 × 3 min)
const PAUSE_ENGAGEMENT := 1.0  # tout est figé un instant avant le coup d'envoi
const PAUSE_BUT := 2.5
const PAUSE_MI_TEMPS := 3.0
const NOMS_EQUIPES := ["ROU", "BLE"]  # provisoire : le JSON donnera les vrais noms (étape 8)

# @onready : la variable est remplie juste avant _ready(), quand les nœuds enfants existent.
@onready var ballon: Ballon = $Objets/Ballon
@onready var objets: Node2D = $Objets
@onready var conteneur_joueurs: Node2D = $Objets/Joueurs
@onready var hud: Hud = $Hud

# false = mode « regarder » : les deux équipes sont jouées par l'IA.
@export var humain_joue := true

var joueur_controle: Joueur = null
var etat := Etat.ENGAGEMENT
var minuteur := 0.0  # temps restant de la pause en cours (engagement, but, mi-temps)
var periode := 1  # 1re ou 2e mi-temps
var temps_restant := DUREE_MI_TEMPS  # le chrono s'arrête pendant les pauses, comme en futsal
var score := [0, 0]


func _ready() -> void:
	for equipe in 2:
		_creer_equipe(equipe)
	hud.regler_equipes(NOMS_EQUIPES, COULEURS_MAILLOTS)
	hud.afficher_score(score)
	hud.afficher_chrono(periode, temps_restant)
	_preparer_engagement(0)
	hud.afficher_message("COUP D'ENVOI")


func _creer_equipe(equipe: int) -> void:
	for i in FORMATION.size():
		var case: Dictionary = FORMATION[i]
		# instantiate() crée une copie de la scène joueur.tscn, qu'on règle puis qu'on ajoute à l'arbre.
		var joueur: Joueur = SCENE_JOUEUR.instantiate()
		joueur.equipe = equipe
		joueur.poste = case["poste"]
		joueur.sens = 1.0 if equipe == 0 else -1.0
		var place: Vector2 = case["place"] * Terrain.PX_PAR_METRE
		place.x *= joueur.sens  # l'équipe de droite prend les places en miroir
		joueur.position_base = place
		if joueur.poste == "GB":
			joueur.stat_gardien = 75
			joueur.couleur_maillot = COULEURS_GARDIENS[equipe]
			joueur.couleur_short = Color("15151a")
		else:
			joueur.couleur_maillot = COULEURS_MAILLOTS[equipe]
			joueur.couleur_short = COULEURS_SHORTS[equipe]
		joueur.couleur_peau = COULEURS_PEAU[(i + equipe * 2) % COULEURS_PEAU.size()]
		conteneur_joueurs.add_child(joueur)


func _physics_process(delta: float) -> void:
	_alterner_ordre_des_equipes()
	match etat:
		Etat.JEU:
			temps_restant -= delta
			hud.afficher_chrono(periode, maxf(temps_restant, 0.0))
			if ballon.est_dans_un_but():
				_but()
			elif temps_restant <= 0.0:
				_fin_de_periode()
			elif humain_joue:
				_gerer_controle()
		Etat.ENGAGEMENT, Etat.BUT, Etat.MI_TEMPS:
			minuteur -= delta
			if minuteur <= 0.0:
				_fin_de_pause()
		Etat.FIN:
			# ui_accept = Entrée ou Espace (action fournie par Godot). On recharge la scène = nouveau match.
			if Input.is_action_just_pressed("ui_accept"):
				get_tree().reload_current_scene()


# Tout le monde à sa place, ballon au centre, et le pivot de « equipe » prêt à engager.
func _preparer_engagement(equipe: int) -> void:
	for joueur: Joueur in conteneur_joueurs.get_children():
		joueur.replacer()
	ballon.replacer(Vector2.ZERO)
	var pivot := _joueur_au_poste(equipe, "PIV")
	pivot.position = Vector2(-pivot.sens * (Joueur.RAYON + Ballon.RAYON + 3.0), 0)
	ballon.changer_porteur(pivot)
	if humain_joue:
		_controler(_joueur_le_plus_proche_du_ballon(null))
	_changer_etat(Etat.ENGAGEMENT, PAUSE_ENGAGEMENT)


func _but() -> void:
	# Le ballon est dans le but de droite (x > 0) : l'équipe qui attaque vers la droite a marqué.
	var sens_du_but := signf(ballon.position.x)
	var marqueur := 0 if _joueur_au_poste(0, "PIV").sens == sens_du_but else 1
	score[marqueur] += 1
	hud.afficher_score(score)
	hud.afficher_message("BUT !", "%s  %d - %d  %s" % [NOMS_EQUIPES[0], score[0], score[1], NOMS_EQUIPES[1]])
	_changer_etat(Etat.BUT, PAUSE_BUT)


func _fin_de_periode() -> void:
	if periode == 1:
		hud.afficher_message("MI-TEMPS", "On change de côté")
		_changer_etat(Etat.MI_TEMPS, PAUSE_MI_TEMPS)
	else:
		var resultat := "MATCH NUL"
		if score[0] != score[1]:
			resultat = "VICTOIRE " + NOMS_EQUIPES[0 if score[0] > score[1] else 1]
		hud.afficher_message("FIN DU MATCH", "%s  %d - %d  %s   ·   %s   ·   Entrée : rejouer" \
				% [NOMS_EQUIPES[0], score[0], score[1], NOMS_EQUIPES[1], resultat])
		_changer_etat(Etat.FIN, 0.0)


func _fin_de_pause() -> void:
	match etat:
		Etat.ENGAGEMENT:
			hud.afficher_message("")
			_changer_etat(Etat.JEU, 0.0)
		Etat.BUT:
			# L'équipe qui a encaissé engage.
			var a_encaisse := 1 if signf(ballon.position.x) == _joueur_au_poste(0, "PIV").sens else 0
			hud.afficher_message("")
			_preparer_engagement(a_encaisse)
		Etat.MI_TEMPS:
			# Changement de côté : chaque joueur attaque dans l'autre sens, formation en miroir.
			for joueur: Joueur in conteneur_joueurs.get_children():
				joueur.sens = -joueur.sens
				joueur.position_base.x = -joueur.position_base.x
			periode = 2
			temps_restant = DUREE_MI_TEMPS
			hud.afficher_chrono(periode, temps_restant)
			hud.afficher_message("")
			_preparer_engagement(1)


# Les joueurs et le ballon ne bougent que pendant le jeu. process_mode DISABLED arrête les
# _physics_process du nœud Objets et de tous ses enfants (ils restent affichés).
func _changer_etat(nouvel_etat: Etat, duree: float) -> void:
	etat = nouvel_etat
	minuteur = duree
	objets.process_mode = Node.PROCESS_MODE_INHERIT if etat == Etat.JEU else Node.PROCESS_MODE_DISABLED


func _gerer_controle() -> void:
	# Quand un coéquipier de champ reçoit le ballon, on prend automatiquement son contrôle.
	# (Le gardien reste à l'IA : il relance lui-même.)
	var porteur := ballon.porteur
	if porteur != null and porteur.equipe == EQUIPE_HUMAINE and porteur.poste != "GB" \
			and porteur != joueur_controle:
		_controler(porteur)

	# Espace : on passe au joueur de champ le plus proche du ballon (autre que l'actuel).
	# Ignoré si on a le ballon : on garde le porteur.
	if Input.is_action_just_pressed("changer_joueur") and not joueur_controle.a_le_ballon():
		var suivant := _joueur_le_plus_proche_du_ballon(joueur_controle)
		if suivant != null:
			_controler(suivant)


func _joueur_au_poste(equipe: int, poste: String) -> Joueur:
	for joueur: Joueur in conteneur_joueurs.get_children():
		if joueur.equipe == equipe and joueur.poste == poste:
			return joueur
	return null


# Godot traite les nœuds l'un après l'autre : l'équipe traitée en second voit déjà les nouvelles
# positions de l'autre, ce qui l'avantage. On alterne donc l'équipe qui passe en premier à chaque
# image. process_physics_priority : plus petit = traité plus tôt (le ballon a 10 : toujours après).
func _alterner_ordre_des_equipes() -> void:
	var equipe_en_premier := Engine.get_physics_frames() % 2
	for joueur: Joueur in conteneur_joueurs.get_children():
		joueur.process_physics_priority = 1 if joueur.equipe == equipe_en_premier else 2


# Joueur de champ de l'équipe humaine le plus proche du ballon, sans compter « a_exclure ».
func _joueur_le_plus_proche_du_ballon(a_exclure: Joueur) -> Joueur:
	var meilleur: Joueur = null
	var distance_min := INF
	for joueur: Joueur in conteneur_joueurs.get_children():
		if joueur.equipe != EQUIPE_HUMAINE or joueur.poste == "GB" or joueur == a_exclure:
			continue
		var distance := joueur.position.distance_to(ballon.position)
		if distance < distance_min:
			distance_min = distance
			meilleur = joueur
	return meilleur


func _controler(joueur: Joueur) -> void:
	if joueur_controle != null:
		joueur_controle.est_controle = false
	joueur_controle = joueur
	joueur_controle.est_controle = true
