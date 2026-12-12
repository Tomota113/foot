class_name Terrain
extends Node2D
# Terrain de futsal : dessin (fond, pelouse, buts) et murs invisibles.
# Le centre du terrain est en (0, 0). L'axe x va vers la droite, l'axe y vers le BAS.
# L'équipe de gauche défend le but en x négatif, celle de droite le but en x positif.
# Affichage en 3/4 : la pelouse est vue de dessus, les buts sont dessinés « debout ».

# Échelle : nombre de pixels du monde pour 1 mètre (1 pixel d'art = 2 pixels du monde).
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

# Pelouse dessinée par agy (560×280 px d'art, affichée ×2).
const TEXTURE_PELOUSE := preload("res://assets/sprites/terrain.png")

# Décor provisoire, en attendant le fond du stade d'agy (stade_fond.png).
const COULEUR_CIEL := Color("f08c5a")
const COULEUR_TRIBUNE := Color("8a7f74")
const COULEUR_SABLE := Color("b98a5a")
const COULEUR_PANNEAUX := Color("2b2d42")
# Buts provisoires vus en 3/4 : la barre est dessinée au-dessus de la ligne de but.
const HAUTEUR_BUT := 40.0  # hauteur apparente des poteaux (2 m, un peu écrasés par la vue 3/4)
const COULEUR_POTEAU := Color("f4f1e6")
const COULEUR_FILET := Color(1, 1, 1, 0.25)


func _ready() -> void:
	_creer_murs()


# _draw() est appelée par Godot pour dessiner le nœud. L'ordre compte : ce qui est dessiné
# en dernier passe par-dessus.
func _draw() -> void:
	_dessiner_decor()
	draw_texture_rect(TEXTURE_PELOUSE, Rect2(-DEMI_LONGUEUR, -DEMI_LARGEUR, LONGUEUR, LARGEUR), false)
	for cote: int in [-1, 1]:
		_dessiner_but(cote)


# Fond provisoire : sable autour, ciel et tribune en haut, panneaux en bas.
func _dessiner_decor() -> void:
	draw_rect(Rect2(-700, -450, 1400, 850), COULEUR_SABLE)
	draw_rect(Rect2(-700, -450, 1400, 60), COULEUR_CIEL)
	draw_rect(Rect2(-700, -390, 1400, 90), COULEUR_TRIBUNE)
	draw_rect(Rect2(-700, DEMI_LARGEUR + 10, 1400, 30), COULEUR_PANNEAUX)


func _dessiner_but(cote: int) -> void:
	var x_ligne := cote * DEMI_LONGUEUR
	var x_fond := x_ligne + cote * PROFONDEUR_BUT
	var haut := -LARGEUR_BUT / 2  # y du poteau du haut
	var bas := LARGEUR_BUT / 2  # y du poteau du bas
	var h := HAUTEUR_BUT

	# Filet : du haut de la barre jusqu'au fond du but, au sol
	draw_colored_polygon(PackedVector2Array([
		Vector2(x_ligne, haut - h), Vector2(x_ligne, bas - h),
		Vector2(x_fond, bas), Vector2(x_fond, haut),
	]), COULEUR_FILET)
	for i in range(1, 6):
		var t := i / 6.0
		draw_line(Vector2(x_ligne, lerpf(haut, bas, t) - h), Vector2(x_fond, lerpf(haut, bas, t)), COULEUR_FILET, 1)

	# Poteaux (verticaux à l'écran) et barre transversale : contour sombre puis blanc
	for couleur_et_largeur in [[Color("2a2a2a"), 8.0], [COULEUR_POTEAU, 4.0]]:
		var couleur: Color = couleur_et_largeur[0]
		var largeur: float = couleur_et_largeur[1]
		draw_line(Vector2(x_ligne, haut), Vector2(x_ligne, haut - h), couleur, largeur)
		draw_line(Vector2(x_ligne, bas), Vector2(x_ligne, bas - h), couleur, largeur)
		draw_line(Vector2(x_ligne, haut - h), Vector2(x_ligne, bas - h), couleur, largeur)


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
