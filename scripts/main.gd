extends Node2D
# Scène principale = le match : crée les deux équipes et gère le joueur contrôlé au clavier.
# Arbre : Camera2D, Terrain, Objets (tri par profondeur) → Joueurs (les 10, créés ici) et Ballon.

const SCENE_JOUEUR := preload("res://scenes/joueur.tscn")
const EQUIPE_HUMAINE := 0  # l'humain joue l'équipe de gauche

# Losange 1-2-1 + gardien, pour l'équipe de GAUCHE, en mètres (centre du terrain = (0, 0)).
# L'équipe de droite prend les mêmes places avec x inversé.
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

# @onready : la variable est remplie juste avant _ready(), quand les nœuds enfants existent.
@onready var ballon: Ballon = $Objets/Ballon
@onready var conteneur_joueurs: Node2D = $Objets/Joueurs

# false = mode « regarder » : les deux équipes sont jouées par l'IA.
@export var humain_joue := true

var joueur_controle: Joueur = null


func _ready() -> void:
	for equipe in 2:
		_creer_equipe(equipe)
	# Au coup d'envoi, on contrôle le joueur de champ le plus proche du ballon (le pivot).
	if humain_joue:
		_controler(_joueur_le_plus_proche_du_ballon(null))
	print("Foot : 5 contre 5 prêt (étape 5)")


func _creer_equipe(equipe: int) -> void:
	for i in FORMATION.size():
		var case: Dictionary = FORMATION[i]
		# instantiate() crée une copie de la scène joueur.tscn, qu'on règle puis qu'on ajoute à l'arbre.
		var joueur: Joueur = SCENE_JOUEUR.instantiate()
		joueur.equipe = equipe
		joueur.poste = case["poste"]
		var place: Vector2 = case["place"] * Terrain.PX_PAR_METRE
		if equipe == 1:
			place.x = -place.x
			joueur.orientation = Vector2.LEFT
		joueur.position = place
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


func _physics_process(_delta: float) -> void:
	_alterner_ordre_des_equipes()
	if not humain_joue:
		return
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
