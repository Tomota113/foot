class_name Terrain
extends Node2D
# Terrain de futsal style Cyber Blue Lock : arène sombre néon bleu électrique,
# pelouse émeraude haute intensité, lignes lumineuses, buts en vue 3/4 et murs invisibles.

const PX_PAR_METRE := 28.0

const LONGUEUR := 40.0 * PX_PAR_METRE  # 1120 px
const LARGEUR := 20.0 * PX_PAR_METRE  # 560 px
const DEMI_LONGUEUR := LONGUEUR / 2.0
const DEMI_LARGEUR := LARGEUR / 2.0
const LARGEUR_BUT := 3.0 * PX_PAR_METRE
const PROFONDEUR_BUT := 1.0 * PX_PAR_METRE
const RAYON_ROND_CENTRAL := 3.0 * PX_PAR_METRE
const RAYON_SURFACE := 6.0 * PX_PAR_METRE
const DISTANCE_PENALTY := 6.0 * PX_PAR_METRE
const DISTANCE_DEUXIEME_PENALTY := 10.0 * PX_PAR_METRE

const EPAISSEUR_MUR := 60.0

const TEXTURE_BUT_GAUCHE := preload("res://assets/sprites/but_gauche.png")
const TEXTURE_BUT_DROIT := preload("res://assets/sprites/but_droit.png")
const TEXTURE_STADE_BL := preload("res://assets/sprites/stade_bluelock.png")
const PIED_POTEAU_BAS_GAUCHE := Vector2(17, 68)
const PIED_POTEAU_BAS_DROIT := Vector2(2, 68)
const PIXELS_MONDE_PAR_PIXEL_ART := 2.0

# Palette Cyber Blue Lock
const COULEUR_ARENE := Color("050a18")
const COULEUR_MUR_FOND := Color("0a1428")
const COULEUR_PISTE := Color("0c182d")
const COULEUR_HERBE_FONCEE := Color("0f3b2c")
const COULEUR_HERBE_CLAIRE := Color("134736")
const COULEUR_GRILLE_TACTIQUE := Color(0.0, 0.85, 1.0, 0.04)
const COULEUR_HALO_LIGNE := Color(0.0, 0.82, 1.0, 0.22)
const COULEUR_LIGNE := Color("e8fbff")
const COULEUR_NEON := Color("00d4ff")
const NB_BANDES := 10

var temps := 0.0
var flash_but: Array[float] = [0.0, 0.0]  # 0 = but gauche, 1 = but droit


func _ready() -> void:
	_creer_murs()


func _process(delta: float) -> void:
	temps += delta
	for i in 2:
		flash_but[i] = maxf(flash_but[i] - delta * 1.8, 0.0)
	queue_redraw()


# Déclenche un flash lumineux sur le but qui vient d'encaisser (cote < 0 = gauche, > 0 = droit).
func declencher_flash_but(cote: int) -> void:
	var idx := 0 if cote < 0 else 1
	flash_but[idx] = 1.0


func _draw() -> void:
	_dessiner_arene()
	_dessiner_pelouse()
	_dessiner_lignes()
	for cote: int in [-1, 1]:
		_dessiner_but(cote)


# Décor d'arène futuriste : stade cyber Blue Lock + bandeaux LED cyan et projecteurs.
func _dessiner_arene() -> void:
	draw_rect(Rect2(-1100, -760, 2200, 1520), COULEUR_ARENE)
	draw_texture_rect(TEXTURE_STADE_BL, Rect2(-640.0, -640.0, 1280.0, 960.0), false)

	# Bandeaux LED cyan pulsants autour de la zone de jeu
	var rect_led := Rect2(-DEMI_LONGUEUR - 8.0, -DEMI_LARGEUR - 8.0, LONGUEUR + 16.0, LARGEUR + 16.0)
	draw_rect(rect_led, Color(0.0, 0.83, 1.0, 0.14), false, 5.0)
	draw_rect(rect_led, Color(0.0, 0.83, 1.0, 0.45 + 0.2 * sin(temps * 3.2)), false, 2.0)

	# Faisceaux de projecteurs aux 4 coins
	var lueur := Color(0.12, 0.78, 1.0, 0.05)
	for cx: float in [-DEMI_LONGUEUR, DEMI_LONGUEUR]:
		for cy: float in [-DEMI_LARGEUR, DEMI_LARGEUR]:
			draw_circle(Vector2(cx, cy), 120.0, lueur)


func _dessiner_pelouse() -> void:
	var largeur_bande := LONGUEUR / NB_BANDES
	for i in NB_BANDES:
		var couleur := COULEUR_HERBE_CLAIRE if i % 2 == 0 else COULEUR_HERBE_FONCEE
		draw_rect(Rect2(-DEMI_LONGUEUR + i * largeur_bande, -DEMI_LARGEUR, largeur_bande, LARGEUR), couleur)

	# Quadrillage tactique discret façon Metavision
	for i in range(1, 20):
		var gx := -DEMI_LONGUEUR + i * (LONGUEUR / 20.0)
		draw_line(Vector2(gx, -DEMI_LARGEUR), Vector2(gx, DEMI_LARGEUR), COULEUR_GRILLE_TACTIQUE, 1.0)
	for j in range(1, 10):
		var gy := -DEMI_LARGEUR + j * (LARGEUR / 10.0)
		draw_line(Vector2(-DEMI_LONGUEUR, gy), Vector2(DEMI_LONGUEUR, gy), COULEUR_GRILLE_TACTIQUE, 1.0)


func _dessiner_lignes() -> void:
	# Passe 1 : halo néon cyan ; Passe 2 : ligne blanc-glace nette
	for passe in 2:
		var coul := COULEUR_HALO_LIGNE if passe == 0 else COULEUR_LIGNE
		var ep := 8.0 if passe == 0 else 4.0

		draw_rect(Rect2(-DEMI_LONGUEUR, -DEMI_LARGEUR, LONGUEUR, LARGEUR), coul, false, ep)
		draw_line(Vector2(0, -DEMI_LARGEUR), Vector2(0, DEMI_LARGEUR), coul, ep)
		draw_arc(Vector2.ZERO, RAYON_ROND_CENTRAL, 0, TAU, 48, coul, ep)

		for cote: int in [-1, 1]:
			var x_ligne := cote * DEMI_LONGUEUR
			var poteau_haut := Vector2(x_ligne, -LARGEUR_BUT / 2)
			var poteau_bas := Vector2(x_ligne, LARGEUR_BUT / 2)
			if cote == -1:
				draw_arc(poteau_haut, RAYON_SURFACE, -PI / 2, 0, 24, coul, ep)
				draw_arc(poteau_bas, RAYON_SURFACE, 0, PI / 2, 24, coul, ep)
			else:
				draw_arc(poteau_haut, RAYON_SURFACE, PI, 1.5 * PI, 24, coul, ep)
				draw_arc(poteau_bas, RAYON_SURFACE, PI / 2, PI, 24, coul, ep)
			var x_surface := x_ligne - cote * RAYON_SURFACE
			draw_line(Vector2(x_surface, poteau_haut.y), Vector2(x_surface, poteau_bas.y), coul, ep)

	# Points de repère (centre, 6 m, 10 m) et quarts de cercle de corner
	draw_circle(Vector2.ZERO, 6.0, COULEUR_LIGNE)
	for cote: int in [-1, 1]:
		var x_ligne := cote * DEMI_LONGUEUR
		draw_circle(Vector2(x_ligne - cote * DISTANCE_PENALTY, 0), 5.0, COULEUR_LIGNE)
		draw_circle(Vector2(x_ligne - cote * DISTANCE_DEUXIEME_PENALTY, 0), 5.0, COULEUR_LIGNE)
		if cote == -1:
			draw_arc(Vector2(x_ligne, -DEMI_LARGEUR), 20.0, 0, PI / 2, 12, COULEUR_LIGNE, 3.0)
			draw_arc(Vector2(x_ligne, DEMI_LARGEUR), 20.0, -PI / 2, 0, 12, COULEUR_LIGNE, 3.0)
		else:
			draw_arc(Vector2(x_ligne, -DEMI_LARGEUR), 20.0, PI / 2, PI, 12, COULEUR_LIGNE, 3.0)
			draw_arc(Vector2(x_ligne, DEMI_LARGEUR), 20.0, PI, 1.5 * PI, 12, COULEUR_LIGNE, 3.0)


func _dessiner_but(cote: int) -> void:
	var idx := 0 if cote < 0 else 1
	var f: float = flash_but[idx]
	if f > 0.0:
		var rect_flash := Rect2(
			cote * DEMI_LONGUEUR - (PROFONDEUR_BUT if cote < 0 else 0.0),
			-LARGEUR_BUT / 2 - 6.0,
			PROFONDEUR_BUT + 8.0,
			LARGEUR_BUT + 12.0
		)
		draw_rect(rect_flash, Color(0.0, 0.94, 1.0, 0.55 * f))

	var texture: Texture2D = TEXTURE_BUT_GAUCHE if cote < 0 else TEXTURE_BUT_DROIT
	var pied := PIED_POTEAU_BAS_GAUCHE if cote < 0 else PIED_POTEAU_BAS_DROIT
	var poteau_bas := Vector2(cote * DEMI_LONGUEUR, LARGEUR_BUT / 2)
	var coin := poteau_bas - pied * PIXELS_MONDE_PAR_PIXEL_ART
	var teinte := Color(0.9, 0.97, 1.0).lerp(Color("00f0ff"), f)
	draw_texture_rect(texture, Rect2(coin, texture.get_size() * PIXELS_MONDE_PAR_PIXEL_ART), false, teinte)


# Crée les murs invisibles : bords + côtés et fond des filets, ouvertures des buts libres.
func _creer_murs() -> void:
	var murs := StaticBody2D.new()
	murs.name = "Murs"
	add_child(murs)

	var e := EPAISSEUR_MUR
	_ajouter_mur(murs, Vector2(-DEMI_LONGUEUR - e, -DEMI_LARGEUR - e), Vector2(DEMI_LONGUEUR + e, -DEMI_LARGEUR))
	_ajouter_mur(murs, Vector2(-DEMI_LONGUEUR - e, DEMI_LARGEUR), Vector2(DEMI_LONGUEUR + e, DEMI_LARGEUR + e))

	for cote: int in [-1, 1]:
		var x_ligne := cote * DEMI_LONGUEUR
		var x_exterieur := cote * (DEMI_LONGUEUR + e)
		_ajouter_mur(murs, Vector2(x_ligne, -DEMI_LARGEUR), Vector2(x_exterieur, -LARGEUR_BUT / 2))
		_ajouter_mur(murs, Vector2(x_ligne, LARGEUR_BUT / 2), Vector2(x_exterieur, DEMI_LARGEUR))
		var x_fond := cote * (DEMI_LONGUEUR + PROFONDEUR_BUT)
		_ajouter_mur(murs, Vector2(x_fond, -LARGEUR_BUT / 2), Vector2(x_fond + cote * e, LARGEUR_BUT / 2))


func _ajouter_mur(corps: StaticBody2D, coin_a: Vector2, coin_b: Vector2) -> void:
	var zone := Rect2(coin_a, coin_b - coin_a).abs()
	var rectangle := RectangleShape2D.new()
	rectangle.size = zone.size
	var forme := CollisionShape2D.new()
	forme.shape = rectangle
	forme.position = zone.get_center()
	corps.add_child(forme)
