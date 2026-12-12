extends Node2D
# Scène principale = le match : crée les deux équipes et gère le joueur contrôlé au clavier.
# Arbre : Camera2D, Terrain, Joueurs (les 10 joueurs, créés ici), Ballon.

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
const COULEURS_EQUIPES := [Color("d23c3c"), Color("2f6fd6")]
const COULEURS_GARDIENS := [Color("f2c230"), Color("ff8c1a")]

# @onready : la variable est remplie juste avant _ready(), quand les nœuds enfants existent.
@onready var ballon: Ballon = $Ballon
@onready var conteneur_joueurs: Node2D = $Joueurs

var joueur_controle: Joueur = null


func _ready() -> void:
	for equipe in 2:
		_creer_equipe(equipe)
	# Au coup d'envoi, on contrôle le joueur de champ le plus proche du ballon (le pivot).
	_controler(_joueur_le_plus_proche_du_ballon(null))
	print("Foot : 5 contre 5 prêt (étape 5)")


func _creer_equipe(equipe: int) -> void:
	for case in FORMATION:
		# instantiate() crée une copie de la scène joueur.tscn, qu'on règle puis qu'on ajoute à l'arbre.
		var joueur: Joueur = SCENE_JOUEUR.instantiate()
		joueur.equipe = equipe
		joueur.poste = case["poste"]
		var place: Vector2 = case["place"] * Terrain.PX_PAR_METRE
		if equipe == 1:
			place.x = -place.x
			joueur.orientation = Vector2.LEFT
		joueur.position = place
		if joueur.poste == "GB":
			joueur.couleur_maillot = COULEURS_GARDIENS[equipe]
		else:
			joueur.couleur_maillot = COULEURS_EQUIPES[equipe]
		conteneur_joueurs.add_child(joueur)


func _physics_process(_delta: float) -> void:
	# Quand un coéquipier reçoit le ballon (une passe), on prend automatiquement son contrôle.
	var porteur := ballon.porteur
	if porteur != null and porteur.equipe == EQUIPE_HUMAINE and porteur != joueur_controle:
		_controler(porteur)

	# Espace : on passe au joueur de champ le plus proche du ballon (autre que l'actuel).
	# Ignoré si on a le ballon : on garde le porteur.
	if Input.is_action_just_pressed("changer_joueur") and not joueur_controle.a_le_ballon():
		var suivant := _joueur_le_plus_proche_du_ballon(joueur_controle)
		if suivant != null:
			_controler(suivant)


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
