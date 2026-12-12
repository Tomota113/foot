class_name Joueur
extends CharacterBody2D
# Un joueur de futsal, dessiné comme un rond de couleur (en attendant les sprites).
# S'il est contrôlé, il obéit aux flèches et tire avec C ; sinon il reste immobile (IA à l'étape 6).

const RAYON := 10.0  # rayon du joueur en pixels (environ 0,35 m)
const ACCELERATION := 1400.0  # vitesse gagnée par seconde quand on appuie (px/s²)
const FREINAGE := 1800.0  # vitesse perdue par seconde quand on relâche (px/s²)
const RALENTI_AVEC_BALLON := 0.9  # on court à 90 % de sa vitesse en conduisant le ballon

# Variables réglables dans l'Inspecteur de Godot, pour chaque joueur.
@export var couleur_maillot := Color("d23c3c")
@export var est_controle := false  # true = ce joueur obéit au clavier
@export_range(1, 99) var stat_vitesse := 70
@export_range(1, 99) var stat_tir := 70

var orientation := Vector2.RIGHT  # direction dans laquelle le joueur regarde
var ballon: Ballon  # le ballon du match, retrouvé grâce à son groupe


func _ready() -> void:
	ballon = get_tree().get_first_node_in_group("ballon")


# Appelée à chaque pas de physique (60 fois par seconde). delta = durée du pas en secondes.
func _physics_process(delta: float) -> void:
	var direction := Vector2.ZERO
	if est_controle:
		# Vecteur de longueur 0 à 1 selon les flèches enfoncées (diagonales comprises).
		direction = Input.get_vector("gauche", "droite", "haut", "bas")

	if direction != Vector2.ZERO:
		orientation = direction.normalized()
		# On rapproche la vitesse actuelle de la vitesse voulue, sans à-coup.
		velocity = velocity.move_toward(direction * vitesse_max(), ACCELERATION * delta)
	else:
		velocity = velocity.move_toward(Vector2.ZERO, FREINAGE * delta)

	# Déplace le joueur selon velocity et le fait glisser le long des murs.
	move_and_slide()
	queue_redraw()  # redemande un appel à _draw() pour mettre le dessin à jour

	# is_action_just_pressed : vrai seulement au moment où la touche est enfoncée.
	if est_controle and Input.is_action_just_pressed("tirer") and a_le_ballon():
		tirer()


# Vitesse de pointe selon la stat : 1 → 141 px/s (5 m/s), 99 → 279 px/s (10 m/s).
func vitesse_max() -> float:
	var vitesse := 140.0 + 1.4 * stat_vitesse
	if a_le_ballon():
		vitesse *= RALENTI_AVEC_BALLON
	return vitesse


func a_le_ballon() -> bool:
	return ballon != null and ballon.porteur == self


# Tir dans la direction où regarde le joueur.
func tirer() -> void:
	# Puissance selon la stat : 1 → 454 px/s (16 m/s), 99 → 846 px/s (30 m/s).
	var puissance := 450.0 + 4.0 * stat_tir
	# Imprécision : petit écart d'angle au hasard, de 12° (stat 1) à 2° (stat 99).
	var ecart_max := deg_to_rad(lerpf(12.0, 2.0, stat_tir / 99.0))
	var direction := orientation.rotated(randf_range(-ecart_max, ecart_max))
	ballon.frapper(direction, puissance)


func _draw() -> void:
	# Ombre, corps, contour
	draw_circle(Vector2(2, 3), RAYON, Color(0, 0, 0, 0.3))
	draw_circle(Vector2.ZERO, RAYON, couleur_maillot)
	draw_arc(Vector2.ZERO, RAYON, 0, TAU, 24, Color.BLACK, 2)
	# Petit point blanc qui montre où le joueur regarde
	draw_circle(orientation * (RAYON - 4), 3, Color.WHITE)
	# Anneau jaune autour du joueur contrôlé
	if est_controle:
		draw_arc(Vector2.ZERO, RAYON + 5, 0, TAU, 32, Color("ffe14d"), 2)
