class_name Terrain
extends Node2D
# Terrain de futsal : dessin (fond, pelouse, buts) et murs invisibles.
# Le centre du terrain est en (0, 0). L'axe x va vers la droite, l'axe y vers le BAS.
# L'équipe de gauche défend le but en x négatif, celle de droite le but en x positif.
# Affichage en 3/4 : la pelouse est vue de dessus, les buts (images d'agy) sont « debout ».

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
# Fond du stade d'agy (640×360 px d'art = tout l'écran) ; la pelouse s'y pose en (40, 60).
const TEXTURE_STADE := preload("res://assets/sprites/stade_fond.png")
const COIN_PELOUSE_DANS_STADE := Vector2(40, 60)
# Buts dessinés par agy (vue 3/4) : on place l'image pour que le pied du poteau du bas
# (point repère donné dans assets/README.md, en pixels d'art) tombe sur le poteau du terrain.
const TEXTURE_BUT_GAUCHE := preload("res://assets/sprites/but_gauche.png")
const TEXTURE_BUT_DROIT := preload("res://assets/sprites/but_droit.png")
const PIED_POTEAU_BAS_GAUCHE := Vector2(17, 68)
const PIED_POTEAU_BAS_DROIT := Vector2(2, 68)
const PIXELS_MONDE_PAR_PIXEL_ART := 2.0

func _ready() -> void:
	_creer_murs()


# _draw() est appelée par Godot pour dessiner le nœud. L'ordre compte : ce qui est dessiné
# en dernier passe par-dessus.
func _draw() -> void:
	_dessiner_decor()
	draw_texture_rect(TEXTURE_PELOUSE, Rect2(-DEMI_LONGUEUR, -DEMI_LARGEUR, LONGUEUR, LARGEUR), false)
	for cote: int in [-1, 1]:
		_dessiner_but(cote)


# Fond du stade : tribunes, piste et panneaux, placé pour que sa zone verte tombe sous la pelouse.
func _dessiner_decor() -> void:
	var coin := Vector2(-DEMI_LONGUEUR, -DEMI_LARGEUR) - COIN_PELOUSE_DANS_STADE * PIXELS_MONDE_PAR_PIXEL_ART
	draw_texture_rect(TEXTURE_STADE, Rect2(coin, TEXTURE_STADE.get_size() * PIXELS_MONDE_PAR_PIXEL_ART), false)


func _dessiner_but(cote: int) -> void:
	var texture := TEXTURE_BUT_GAUCHE if cote < 0 else TEXTURE_BUT_DROIT
	var pied := PIED_POTEAU_BAS_GAUCHE if cote < 0 else PIED_POTEAU_BAS_DROIT
	var poteau_bas := Vector2(cote * DEMI_LONGUEUR, LARGEUR_BUT / 2)  # pied du poteau du bas, sur le terrain
	var coin := poteau_bas - pied * PIXELS_MONDE_PAR_PIXEL_ART
	draw_texture_rect(texture, Rect2(coin, texture.get_size() * PIXELS_MONDE_PAR_PIXEL_ART), false)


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
