class_name Terrain
extends Node2D
# Terrain de futsal vu de dessus : dessin des lignes et des buts, plus des murs invisibles.
# Le centre du terrain est en (0, 0). L'axe x va vers la droite, l'axe y vers le BAS.
# L'équipe de gauche défend le but en x négatif, celle de droite le but en x positif.

# Échelle : nombre de pixels pour 1 mètre.
const PX_PAR_METRE := 28.0

# Dimensions réelles du futsal (40 m × 20 m), converties en pixels.
const LONGUEUR := 40.0 * PX_PAR_METRE  # 1120 px
const LARGEUR := 20.0 * PX_PAR_METRE  # 560 px
const DEMI_LONGUEUR := LONGUEUR / 2.0
const DEMI_LARGEUR := LARGEUR / 2.0
const LARGEUR_BUT := 3.0 * PX_PAR_METRE  # écart entre les deux poteaux
const PROFONDEUR_BUT := 1.0 * PX_PAR_METRE
const RAYON_ROND_CENTRAL := 3.0 * PX_PAR_METRE
const RAYON_SURFACE := 6.0 * PX_PAR_METRE  # la surface est formée d'arcs de 6 m
const DISTANCE_PENALTY := 6.0 * PX_PAR_METRE
const DISTANCE_DEUXIEME_PENALTY := 10.0 * PX_PAR_METRE

# Murs épais pour qu'un ballon très rapide ne passe jamais au travers.
const EPAISSEUR_MUR := 60.0

# Apparence
const EPAISSEUR_LIGNE := 3.0
const NB_BANDES := 10  # bandes d'herbe claires/foncées
const COULEUR_FOND := Color("1b2a1b")
const COULEUR_HERBE_CLAIRE := Color("3f8f3f")
const COULEUR_HERBE_FONCEE := Color("378037")
const COULEUR_LIGNE := Color("f0f0e8")
const COULEUR_FILET := Color(1, 1, 1, 0.2)


func _ready() -> void:
	_creer_murs()


# _draw() est appelée automatiquement par Godot pour dessiner le nœud.
func _draw() -> void:
	# Fond autour du terrain (plus grand que l'écran)
	draw_rect(Rect2(-800, -450, 1600, 900), COULEUR_FOND)

	# Bandes d'herbe
	var largeur_bande := LONGUEUR / NB_BANDES
	for i in NB_BANDES:
		var couleur := COULEUR_HERBE_CLAIRE if i % 2 == 0 else COULEUR_HERBE_FONCEE
		var x := -DEMI_LONGUEUR + i * largeur_bande
		draw_rect(Rect2(x, -DEMI_LARGEUR, largeur_bande, LARGEUR), couleur)

	# Lignes de touche et de but (rectangle non rempli)
	draw_rect(Rect2(-DEMI_LONGUEUR, -DEMI_LARGEUR, LONGUEUR, LARGEUR), COULEUR_LIGNE, false, EPAISSEUR_LIGNE)

	# Ligne médiane, rond central et point central
	draw_line(Vector2(0, -DEMI_LARGEUR), Vector2(0, DEMI_LARGEUR), COULEUR_LIGNE, EPAISSEUR_LIGNE)
	draw_arc(Vector2.ZERO, RAYON_ROND_CENTRAL, 0, TAU, 48, COULEUR_LIGNE, EPAISSEUR_LIGNE)
	draw_circle(Vector2.ZERO, 4, COULEUR_LIGNE)

	# Chaque moitié : -1 = côté gauche, +1 = côté droit
	for cote: int in [-1, 1]:
		_dessiner_surface(cote)
		_dessiner_but(cote)


func _dessiner_surface(cote: int) -> void:
	var x_ligne := cote * DEMI_LONGUEUR
	var poteau_haut := Vector2(x_ligne, -LARGEUR_BUT / 2)
	var poteau_bas := Vector2(x_ligne, LARGEUR_BUT / 2)

	# Deux quarts de cercle de 6 m centrés sur les poteaux (angles en radians, 0 = vers la droite)
	if cote == -1:
		draw_arc(poteau_haut, RAYON_SURFACE, -PI / 2, 0, 24, COULEUR_LIGNE, EPAISSEUR_LIGNE)
		draw_arc(poteau_bas, RAYON_SURFACE, 0, PI / 2, 24, COULEUR_LIGNE, EPAISSEUR_LIGNE)
	else:
		draw_arc(poteau_haut, RAYON_SURFACE, PI, 1.5 * PI, 24, COULEUR_LIGNE, EPAISSEUR_LIGNE)
		draw_arc(poteau_bas, RAYON_SURFACE, PI / 2, PI, 24, COULEUR_LIGNE, EPAISSEUR_LIGNE)

	# Segment droit qui relie les deux arcs
	var x_surface := x_ligne - cote * RAYON_SURFACE
	draw_line(Vector2(x_surface, poteau_haut.y), Vector2(x_surface, poteau_bas.y), COULEUR_LIGNE, EPAISSEUR_LIGNE)

	# Points de penalty (6 m) et de deuxième penalty (10 m)
	draw_circle(Vector2(x_ligne - cote * DISTANCE_PENALTY, 0), 3, COULEUR_LIGNE)
	draw_circle(Vector2(x_ligne - cote * DISTANCE_DEUXIEME_PENALTY, 0), 3, COULEUR_LIGNE)


func _dessiner_but(cote: int) -> void:
	# Le but est un rectangle derrière la ligne de but
	var x_ligne := cote * DEMI_LONGUEUR
	var x_fond := x_ligne + cote * PROFONDEUR_BUT
	var rect := Rect2(minf(x_ligne, x_fond), -LARGEUR_BUT / 2, PROFONDEUR_BUT, LARGEUR_BUT)

	# Filet : fond transparent et quadrillage
	draw_rect(rect, COULEUR_FILET)
	for i in range(1, 6):
		var y := rect.position.y + i * LARGEUR_BUT / 6
		draw_line(Vector2(rect.position.x, y), Vector2(rect.end.x, y), COULEUR_FILET, 1)
	for i in range(1, 3):
		var x := rect.position.x + i * PROFONDEUR_BUT / 3
		draw_line(Vector2(x, rect.position.y), Vector2(x, rect.end.y), COULEUR_FILET, 1)

	# Cadre du but et poteaux
	draw_rect(rect, COULEUR_LIGNE, false, EPAISSEUR_LIGNE)
	draw_circle(Vector2(x_ligne, -LARGEUR_BUT / 2), 4, COULEUR_LIGNE)
	draw_circle(Vector2(x_ligne, LARGEUR_BUT / 2), 4, COULEUR_LIGNE)


# Crée les murs invisibles : un StaticBody2D avec plusieurs rectangles de collision.
# Les ouvertures des buts restent libres, et chaque but a un fond et des côtés (le filet).
func _creer_murs() -> void:
	var murs := StaticBody2D.new()
	murs.name = "Murs"
	add_child(murs)

	var e := EPAISSEUR_MUR
	# Murs du haut et du bas, sur toute la longueur
	_ajouter_mur(murs, Vector2(-DEMI_LONGUEUR - e, -DEMI_LARGEUR - e), Vector2(DEMI_LONGUEUR + e, -DEMI_LARGEUR))
	_ajouter_mur(murs, Vector2(-DEMI_LONGUEUR - e, DEMI_LARGEUR), Vector2(DEMI_LONGUEUR + e, DEMI_LARGEUR + e))

	for cote: int in [-1, 1]:
		var x_ligne := cote * DEMI_LONGUEUR
		var x_exterieur := cote * (DEMI_LONGUEUR + e)
		# Ligne de but, au-dessus et en dessous du but (sert aussi de côtés du filet)
		_ajouter_mur(murs, Vector2(x_ligne, -DEMI_LARGEUR), Vector2(x_exterieur, -LARGEUR_BUT / 2))
		_ajouter_mur(murs, Vector2(x_ligne, LARGEUR_BUT / 2), Vector2(x_exterieur, DEMI_LARGEUR))
		# Fond du filet
		var x_fond := cote * (DEMI_LONGUEUR + PROFONDEUR_BUT)
		_ajouter_mur(murs, Vector2(x_fond, -LARGEUR_BUT / 2), Vector2(x_fond + cote * e, LARGEUR_BUT / 2))


# Ajoute au corps un rectangle de collision défini par deux coins opposés.
func _ajouter_mur(corps: StaticBody2D, coin_a: Vector2, coin_b: Vector2) -> void:
	var zone := Rect2(coin_a, coin_b - coin_a).abs()  # abs() remet la taille en positif
	var rectangle := RectangleShape2D.new()
	rectangle.size = zone.size
	var forme := CollisionShape2D.new()
	forme.shape = rectangle
	forme.position = zone.get_center()
	corps.add_child(forme)
