class_name Joueur
extends CharacterBody2D
# Un joueur en vue 3/4 style Blue Lock :
# - Dash explosif (Shift/V) avec fantômes rémanents et esquive de tacle
# - Mode FLOW (F/E) avec aura électrique, boost vitesse et EGO SHOT
# - Direct Shot (frappe instantanée sur réception de passe) + tir courbé (C + direction)
# - Metavision (ligne de passe et arc de trajectoire pour le joueur contrôlé)

const RAYON := 10.0
const ACCELERATION := 1650.0
const FREINAGE := 2000.0
const RALENTI_AVEC_BALLON := 0.92
const ANGLE_MAX_PASSE := PI / 3
const VITESSE_ARRIVEE_PASSE := 210.0
const VITESSE_MAX_PASSE := 680.0
const DISTANCE_PASSE_DANS_LE_VIDE := 210.0
const DISTANCE_TACLE := 24.0
const DELAI_ENTRE_TACLES := 0.45
const PROTECTION_APRES_PRISE := 0.28

# Tacle glissé actif (X sans ballon)
const DUREE_GLISSADE := 0.28
const ELAN_GLISSADE := 1.95
const PORTEE_GLISSADE := 44.0
const BONUS_GLISSADE := 0.55
const DUREE_AU_SOL := 0.30

# Dash / Dribble explosif (Shift / V)
const DUREE_DASH := 0.22
const COOLDOWN_DASH := 1.1
const ELAN_DASH := 1.85

# Flow / Ego Shot / Direct Shot
const DUREE_FLOW := 7.0
const DUREE_DIRECT_SHOT := 0.38
const DUREE_FRAPPE := 0.24
const DUREE_CHARGE_TIR := 0.46
const FORCE_TIR_MIN := 0.65
const DUREE_PLONGEON := 0.45
const ART := 1.15

const TEXTURE_OMBRE := preload("res://assets/sprites/ombre_joueur.png")
const SPRITES_JOUEUR := {
	"corps": [
		preload("res://assets/sprites/joueur_hd_corps_1.png"),
		preload("res://assets/sprites/joueur_hd_corps_2.png"),
		preload("res://assets/sprites/joueur_hd_corps_3.png"),
	],
	"maillot": preload("res://assets/sprites/joueur_hd_maillot.png"),
	"short": preload("res://assets/sprites/joueur_hd_short.png"),
	"taille": 64.0,
	"appui": Vector2(32.0, 58.0),
}
const SPRITES_GARDIEN := {
	"corps": [
		preload("res://assets/sprites/gardien_hd_corps_1.png"),
		preload("res://assets/sprites/gardien_hd_corps_2.png"),
		preload("res://assets/sprites/gardien_hd_corps_3.png"),
	],
	"maillot": preload("res://assets/sprites/gardien_hd_maillot.png"),
	"short": preload("res://assets/sprites/gardien_hd_short.png"),
	"taille": 64.0,
	"appui": Vector2(32.0, 58.0),
}
const COULEUR_CHEVEUX := Color("1c1410")
const COULEUR_CHAUSSURES := Color("15151a")

signal a_tire(joueur: Joueur, cadre: bool)
signal action_anime(texte: String, couleur: Color, equipe_source: int)
signal ego_gagne(equipe_source: int, montant: float)
signal ego_tir_lance(joueur: Joueur)
signal direct_shot_lance(joueur: Joueur)

@export var couleur_maillot := Color("d23c3c")
@export var couleur_short := Color.WHITE
@export var couleur_peau := Color("8d5524")
@export var est_controle := false
@export_range(1, 99) var stat_vitesse := 70
@export_range(1, 99) var stat_tir := 70
@export_range(1, 99) var stat_passe := 70
@export_range(1, 99) var stat_defense := 70
@export_range(1, 99) var stat_gardien := 20

var prenom := ""
var nom := ""
var numero := 0
var equipe := 0
var sens := 1.0
var poste := "ALA"
var orientation := Vector2.RIGHT
var ballon: Ballon
var position_base := Vector2.ZERO
var temps_reflexion := randf() * IA.TEMPS_REFLEXION
var delai_tacle := 0.0
var glissade := 0.0
var au_sol := 0.0
var variante_corps := randi() % 3
var temps_anim := 0.0
var frappe := 0.0
var charge_tir := -1.0
var orientation_tir := Vector2.RIGHT
var courbe_tir := 0.0
var plongeon := 0.0
var cote_plongeon := 1.0

# État Blue Lock
var dash := 0.0
var cooldown_dash := 0.0
var dash_a_dribble := false
var en_flow := false
var temps_flow := 0.0
var demander_flow := false  # utilisé par l'IA pour demander l'activation du Flow à Main
var ego_disponible := false  # vrai quand la jauge d'équipe atteint 100 %
var fenetre_direct_shot := 0.0
var fantomes: Array[Dictionary] = []
var poussieres: Array[Dictionary] = []
var dernier_cote_x := 1.0


func _ready() -> void:
	ballon = get_tree().get_first_node_in_group("ballon")
	dernier_cote_x = sens


func couleur_aura() -> Color:
	return Color("00f0ff") if equipe == 0 else Color("ff2e63")


func activer_flow(duree: float = DUREE_FLOW) -> void:
	en_flow = true
	temps_flow = duree
	demander_flow = false
	queue_redraw()


func lancer_dash(dir: Vector2) -> void:
	var direction := dir.normalized() if dir != Vector2.ZERO else orientation
	orientation = direction
	dash = DUREE_DASH
	cooldown_dash = COOLDOWN_DASH * (0.5 if en_flow else 1.0)
	dash_a_dribble = false
	velocity = direction * vitesse_max() * ELAN_DASH
	_ajouter_poussiere(-direction, 6, Color("8ef5ff"))
	Sons.jouer("passe", -10.0)


func lancer_tacle_glisse(dir: Vector2) -> void:
	if dir != Vector2.ZERO:
		orientation = dir.normalized()
	glissade = DUREE_GLISSADE
	velocity = orientation * vitesse_max() * ELAN_GLISSADE
	_ajouter_poussiere(-orientation, 7, Color("5fb878"))


func ratio_dash() -> float:
	return 1.0 - clampf(cooldown_dash / COOLDOWN_DASH, 0.0, 1.0)


func _physics_process(delta: float) -> void:
	temps_anim += delta
	frappe = maxf(frappe - delta, 0.0)
	plongeon = maxf(plongeon - delta, 0.0)
	cooldown_dash = maxf(cooldown_dash - delta, 0.0)
	fenetre_direct_shot = maxf(fenetre_direct_shot - delta, 0.0)
	if en_flow:
		temps_flow -= delta
		if temps_flow <= 0.0:
			en_flow = false
			temps_flow = 0.0
	if absf(orientation.x) >= 0.08:
		dernier_cote_x = 1.0 if orientation.x >= 0.0 else -1.0
	_maj_fantomes(delta)
	_maj_poussieres(delta)
	if en_flow and velocity.length() > 130.0 and dash <= 0.0:
		if fantomes.is_empty() or float(fantomes[-1]["vie"]) < 0.11:
			var anim := _etat_anim()
			fantomes.append({
				"pos": position,
				"ligne": int(anim[0]),
				"col": int(anim[1]),
				"cote": float(anim[2]),
				"vie": 0.16,
				"duree": 0.16,
				"col_aura": couleur_aura(),
			})

	if glissade > 0.0 or au_sol > 0.0:
		_glisser(delta)
		return
	if dash > 0.0:
		_avancer_dash(delta)
		return

	if est_controle:
		if Input.is_action_just_pressed("dash") and cooldown_dash <= 0.0:
			var dir_dash := Input.get_vector("gauche", "droite", "haut", "bas")
			lancer_dash(dir_dash)
			return
		if not a_le_ballon() and Input.is_action_just_pressed("passer"):
			lancer_tacle_glisse(orientation)
			return

	var direction := Vector2.ZERO
	if est_controle:
		direction = Input.get_vector("gauche", "droite", "haut", "bas")
	else:
		direction = IA.direction(self, delta)

	if charge_tir >= 0.0:
		# Pendant la charge du tir : on garde le mouvement à 70 % et la direction perpendiculaire met de l'effet !
		if direction != Vector2.ZERO:
			var perp := orientation_tir.cross(direction.normalized())
			courbe_tir = clampf(courbe_tir + perp * delta * 5.4, -2.6, 2.6)
			velocity = velocity.move_toward(direction * vitesse_max() * 0.72, ACCELERATION * delta)
		else:
			velocity = velocity.move_toward(Vector2.ZERO, FREINAGE * delta)
		orientation = orientation_tir
	elif direction != Vector2.ZERO:
		orientation = direction.normalized()
		var accel := ACCELERATION * (1.35 if en_flow else 1.0)
		velocity = velocity.move_toward(direction * vitesse_max(), accel * delta)
	else:
		velocity = velocity.move_toward(Vector2.ZERO, FREINAGE * delta)
		if not est_controle and not a_le_ballon() and ballon != null and position.distance_to(ballon.position) > 1.0:
			orientation = (ballon.position - position).normalized()

	move_and_slide()
	queue_redraw()

	if est_controle and a_le_ballon():
		if Input.is_action_just_pressed("tirer"):
			if fenetre_direct_shot > 0.0:
				var but_adv := Vector2(sens * Terrain.DEMI_LONGUEUR, 0)
				if direction != Vector2.ZERO:
					orientation = direction.normalized()
				else:
					orientation = (but_adv - position).normalized()
				var courbe_auto := clampf((position.y - but_adv.y) * 0.004, -1.2, 1.2)
				tirer(1.18, courbe_auto, en_flow, true)
			else:
				charge_tir = 0.0
				courbe_tir = 0.0
				orientation_tir = orientation
		elif charge_tir >= 0.0:
			charge_tir = minf(charge_tir + delta / DUREE_CHARGE_TIR, 1.0)
			if not Input.is_action_pressed("tirer") or charge_tir >= 1.0:
				var ego := en_flow and charge_tir >= 0.70
				var force := lerpf(FORCE_TIR_MIN, 1.0, charge_tir)
				tirer(force, courbe_tir, ego, false)
		elif Input.is_action_just_pressed("passer"):
			passer()
	else:
		charge_tir = -1.0
		courbe_tir = 0.0

	_tenter_tacle(delta)


func vitesse_max() -> float:
	var vitesse := 155.0 + 1.45 * stat_vitesse
	if en_flow:
		vitesse *= 1.28
	if a_le_ballon():
		vitesse *= RALENTI_AVEC_BALLON
	return vitesse


func a_le_ballon() -> bool:
	return ballon != null and ballon.porteur == self


func sens_attaque() -> float:
	return sens


func _avancer_dash(delta: float) -> void:
	dash -= delta
	# Enregistre un fantôme rémanent du vrai sprite toutes les ~2 images
	if fantomes.is_empty() or float(fantomes[-1]["vie"]) < 0.14:
		var anim := _etat_anim()
		fantomes.append({
			"pos": position,
			"ligne": int(anim[0]),
			"col": int(anim[1]),
			"cote": float(anim[2]),
			"vie": 0.20,
			"duree": 0.20,
			"col_aura": couleur_aura(),
		})
	# Vérifie si on dribble un adversaire de près pendant le dash
	if a_le_ballon() and not dash_a_dribble:
		for autre: Joueur in get_tree().get_nodes_in_group("joueurs"):
			if autre.equipe != equipe and autre.poste != "GB" and position.distance_to(autre.position) < 42.0:
				dash_a_dribble = true
				ego_gagne.emit(equipe, 14.0)
				action_anime.emit("DRIBBLE !", couleur_aura(), equipe)
				break
	move_and_slide()
	queue_redraw()


func _maj_fantomes(delta: float) -> void:
	for i in range(fantomes.size() - 1, -1, -1):
		fantomes[i]["vie"] -= delta
		if float(fantomes[i]["vie"]) <= 0.0:
			fantomes.remove_at(i)


func _ajouter_poussiere(dir_base: Vector2, nombre: int, couleur_base: Color) -> void:
	var base := dir_base.normalized() if dir_base != Vector2.ZERO else Vector2.LEFT
	for i in nombre:
		var v := base.rotated(randf_range(-0.9, 0.9)) * randf_range(25.0, 85.0)
		poussieres.append({
			"pos": position + Vector2(randf_range(-6.0, 6.0), randf_range(-3.0, 3.0)),
			"vel": v,
			"vie": randf_range(0.18, 0.36),
			"duree": 0.36,
			"col": couleur_base if randf() < 0.7 else Color("d8f3dc"),
			"taille": randf_range(2.0, 4.5),
		})


func _maj_poussieres(delta: float) -> void:
	for i in range(poussieres.size() - 1, -1, -1):
		var p: Dictionary = poussieres[i]
		p["vie"] = float(p["vie"]) - delta
		if float(p["vie"]) <= 0.0:
			poussieres.remove_at(i)
		else:
			p["pos"] = Vector2(p["pos"]) + Vector2(p["vel"]) * delta
			p["vel"] = Vector2(p["vel"]) * maxf(0.0, 1.0 - 5.0 * delta)


func _tenter_tacle(delta: float) -> void:
	delai_tacle -= delta
	var porteur := _porteur_taclable(DISTANCE_TACLE)
	if porteur == null or delai_tacle > 0.0:
		return
	delai_tacle = DELAI_ENTRE_TACLES
	_tacler(porteur, 0.0)


func _porteur_taclable(portee: float) -> Joueur:
	if ballon == null:
		return null
	var porteur := ballon.porteur
	if porteur == null or porteur.equipe == equipe or porteur.poste == "GB":
		return null
	if porteur.dash > 0.0:
		return null  # le dash esquive les tacles passifs !
	if ballon.temps_depuis_prise < PROTECTION_APRES_PRISE:
		return null
	if position.distance_to(porteur.position) > portee:
		return null
	return porteur


func _tacler(porteur: Joueur, bonus: float) -> void:
	var chance := clampf(0.30 + bonus + (stat_defense - porteur.stat_vitesse) / 280.0, 0.10, 0.75 + bonus)
	if randf() < chance:
		var recul := (porteur.position - position).normalized()
		if recul == Vector2.ZERO:
			recul = orientation
		porteur.velocity = recul * 180.0
		porteur.delai_tacle = DELAI_ENTRE_TACLES * 1.4
		ballon.changer_porteur(self)
		ballon.ajouter_etincelles(ballon.position, couleur_aura(), 10)
		ego_gagne.emit(equipe, 18.0 if bonus > 0.0 else 10.0)
		if bonus > 0.0:
			action_anime.emit("DEVOUR !", couleur_aura(), equipe)
	else:
		# Petit écartement pour éviter que deux joueurs restent collés face à face
		var ecart := (position - porteur.position).normalized()
		if ecart != Vector2.ZERO:
			velocity += ecart * 95.0


func _glisser(delta: float) -> void:
	if glissade > 0.0:
		glissade -= delta
		if randf() < 0.65:
			_ajouter_poussiere(-orientation, 2, Color("4da86b"))
		var porteur := _porteur_taclable(PORTEE_GLISSADE)
		if porteur != null:
			_tacler(porteur, BONUS_GLISSADE)
			glissade = 0.0
		if glissade <= 0.0:
			au_sol = DUREE_AU_SOL
	else:
		au_sol -= delta
	velocity = velocity.move_toward(Vector2.ZERO, FREINAGE * delta)
	move_and_slide()
	queue_redraw()


func tirer(
	force: float = 1.0,
	courbe: float = 0.0,
	est_ego: bool = false,
	est_direct: bool = false,
) -> void:
	charge_tir = -1.0
	courbe_tir = 0.0
	fenetre_direct_shot = 0.0

	var ego_actif := est_ego or (en_flow and force >= 0.90)
	var mult_puissance := 1.42 if ego_actif else (1.16 if est_direct else 1.0)
	var puissance := (460.0 + 4.2 * stat_tir) * force * mult_puissance
	var ecart_max := deg_to_rad(lerpf(10.0, 1.5, stat_tir / 99.0))
	if ego_actif or est_direct:
		ecart_max *= 0.45
	var direction := orientation.rotated(randf_range(-ecart_max, ecart_max))
	var courbe_finale := courbe * (1.35 if ego_actif else 1.0)

	frappe = DUREE_FRAPPE
	Sons.jouer("tir", 2.0 if ego_actif else 0.0)
	if poste != "GB":
		a_tire.emit(self, _tir_cadre(ballon.position, direction))
		ego_gagne.emit(equipe, 16.0 if est_direct else 8.0)

	if ego_actif and est_direct:
		action_anime.emit("DIRECT EGO SHOT !!", couleur_aura(), equipe)
		ego_tir_lance.emit(self)
	elif ego_actif:
		action_anime.emit("EGO SHOT !!", couleur_aura(), equipe)
		ego_tir_lance.emit(self)
	elif est_direct:
		action_anime.emit("DIRECT SHOT !", couleur_aura(), equipe)
		direct_shot_lance.emit(self)

	ballon.frapper(direction, puissance, courbe_finale, ego_actif, couleur_aura(), false, equipe, est_direct)


func _tir_cadre(depart: Vector2, direction: Vector2) -> bool:
	if direction.x * sens <= 0.0 or is_zero_approx(direction.x):
		return false
	var x_but := sens * Terrain.DEMI_LONGUEUR
	if (x_but - depart.x) * sens <= 0.0:
		return false
	var y_arrivee := depart.y + direction.y * (x_but - depart.x) / direction.x
	return absf(y_arrivee) < Terrain.LARGEUR_BUT / 2.0


func plonger(vers: Vector2) -> void:
	plongeon = DUREE_PLONGEON
	cote_plongeon = 1.0 if vers.x >= position.x else -1.0
	queue_redraw()


func passer(receveur: Joueur = null) -> void:
	if receveur == null:
		receveur = _choisir_receveur()
	var direction := orientation
	var distance := DISTANCE_PASSE_DANS_LE_VIDE
	if receveur != null:
		direction = receveur.position - ballon.position
		distance = direction.length()
	var vitesse := minf(distance * Ballon.FROTTEMENT + VITESSE_ARRIVEE_PASSE, VITESSE_MAX_PASSE)
	var ecart_max := deg_to_rad(lerpf(7.0, 1.0, stat_passe / 99.0))
	frappe = DUREE_FRAPPE
	Sons.jouer("passe", -6.0)
	if poste != "GB":
		ego_gagne.emit(equipe, 5.0)
	ballon.frapper(direction.rotated(randf_range(-ecart_max, ecart_max)), vitesse, 0.0, false, couleur_aura(), true, equipe)


func _choisir_receveur() -> Joueur:
	var meilleur: Joueur = null
	var meilleur_score := INF
	for joueur: Joueur in get_tree().get_nodes_in_group("joueurs"):
		if joueur == self or joueur.equipe != equipe:
			continue
		var vers := joueur.position - position
		var angle := absf(orientation.angle_to(vers))
		if angle > ANGLE_MAX_PASSE:
			continue
		var score := angle + vers.length() / 420.0
		if score < meilleur_score:
			meilleur_score = score
			meilleur = joueur
	return meilleur


func _draw() -> void:
	var sprites := _sprites_du_poste()

	# Fantômes rémanents du dash / Flow (vrais sprites translucides)
	for f: Dictionary in fantomes:
		var p: Vector2 = f["pos"] - position
		var alpha: float = clampf(float(f["vie"]) / float(f["duree"]), 0.0, 1.0) * 0.50
		var c: Color = f["col_aura"]
		if not sprites.is_empty():
			var taille_f: float = sprites["taille"]
			var ligne_f: int = int(f["ligne"])
			var col_f: int = int(f["col"])
			var cote_f: float = float(f["cote"])
			var case_f := Rect2(col_f * taille_f, ligne_f * taille_f, taille_f, taille_f)
			var cible_f := Rect2(-sprites["appui"] * ART, Vector2(taille_f, taille_f) * ART)
			draw_set_transform(p, 0.0, Vector2(cote_f, 1.0))
			draw_texture_rect_region(sprites["corps"][variante_corps], cible_f, case_f, Color(c.r, c.g, c.b, alpha))
			draw_set_transform(Vector2.ZERO)
		else:
			draw_circle(p + Vector2(0, -18), 10.0, Color(c.r, c.g, c.b, alpha))

	# Metavision : ligne de passe + badge PASS! sur le coéquipier visé
	if est_controle and a_le_ballon():
		var cible_passe := _choisir_receveur()
		if cible_passe != null:
			var p_cible := cible_passe.position - position
			var pas := 14.0
			var dist := p_cible.length()
			var d := 14.0
			var col_meta := Color(0.0, 0.94, 1.0, 0.78 if en_flow else 0.52)
			while d < dist - 10.0:
				var a := p_cible.normalized() * d
				var b := p_cible.normalized() * minf(d + 7.0, dist - 8.0)
				draw_line(a, b, col_meta, 2.0)
				d += pas
			draw_arc(p_cible, 13.0, 0, TAU, 16, col_meta, 2.0)
			var badge_pos := p_cible + Vector2(0, -72.0)
			draw_rect(Rect2(badge_pos.x - 18.0, badge_pos.y - 11.0, 36.0, 14.0), Color(0.03, 0.08, 0.18, 0.92))
			draw_rect(Rect2(badge_pos.x - 18.0, badge_pos.y - 11.0, 36.0, 14.0), col_meta, false, 1.5)
			draw_string(ThemeDB.fallback_font, badge_pos + Vector2(-18.0, 0.0), "PASS!", HORIZONTAL_ALIGNMENT_CENTER, 36.0, 9, Color("e8fbff"))

	# Aura Flow façon Blue Lock (flammes + éclairs + halo)
	var aura := couleur_aura()
	if en_flow:
		_dessiner_aura_flow(aura)
	elif fenetre_direct_shot > 0.0 and est_controle:
		draw_arc(Vector2.ZERO, 18.0, 0, TAU, 20, Color("ffe66d"), 2.5)

	# Poussière / mottes d'herbe au sol (tacles et dash)
	for pt: Dictionary in poussieres:
		var pos_loc: Vector2 = Vector2(pt["pos"]) - position
		var alpha_p: float = clampf(float(pt["vie"]) / float(pt["duree"]), 0.0, 1.0)
		var col_p: Color = pt["col"]
		var t_p: float = float(pt["taille"])
		draw_rect(Rect2(pos_loc.x - t_p * 0.5, pos_loc.y - t_p * 0.5, t_p, t_p), Color(col_p.r, col_p.g, col_p.b, alpha_p))

	draw_texture_rect(TEXTURE_OMBRE, Rect2(-18, -6, 36, 12), false)

	# Repère de contrôle : anneau cyan pulsant + triangle directionnel + flèche au-dessus de la tête
	if est_controle:
		var col_ctrl := Color("00f0ff") if not en_flow else Color.WHITE
		draw_arc(Vector2.ZERO, 15.0, 0, TAU, 18, col_ctrl, 2.0)
		var pointe := orientation * 21.0
		var perp := orientation.orthogonal() * 4.5
		draw_colored_polygon(
			PackedVector2Array([pointe, orientation * 13.0 + perp, orientation * 13.0 - perp]),
			col_ctrl
		)
		var bob := 2.0 * sin(temps_anim * 7.0)
		draw_colored_polygon(
			PackedVector2Array([Vector2(-5, -75 + bob), Vector2(5, -75 + bob), Vector2(0, -68 + bob)]),
			col_ctrl
		)

	if charge_tir >= 0.0:
		_dessiner_visee_courbe()

	if sprites.is_empty():
		_dessiner_silhouette()
	else:
		_dessiner_sprite(sprites)

	if charge_tir >= 0.0:
		_dessiner_jauge_tir()
	elif est_controle and cooldown_dash > 0.0:
		var ratio := 1.0 - clampf(cooldown_dash / COOLDOWN_DASH, 0.0, 1.0)
		draw_rect(Rect2(-12, 13, 24, 3), Color(0.05, 0.1, 0.2, 0.85))
		draw_rect(Rect2(-12, 13, 24 * ratio, 3), Color("00e5ff"))


func _dessiner_aura_flow(aura: Color) -> void:
	var pulse := 1.0 + 0.12 * sin(temps_anim * 18.0)
	draw_circle(Vector2.ZERO, 20.0 * pulse, Color(aura.r, aura.g, aura.b, 0.28))
	draw_arc(Vector2.ZERO, 18.0 * pulse, 0, TAU, 20, Color(aura.r, aura.g, aura.b, 0.90), 2.5)
	# Flammes anime derrière le joueur (côté opposé à son regard)
	var sens_flamme := -dernier_cote_x
	for i in 6:
		var phase := temps_anim * 12.0 + i * 1.15
		var y_base := -10.0 - i * 8.0
		var x_rec := sens_flamme * (14.0 + 18.0 * absf(sin(phase)))
		var y_ond := y_base - 6.0 * sin(phase * 1.3)
		var p_base := Vector2(sens_flamme * 4.0, y_base)
		var p_haut := Vector2(sens_flamme * 8.0, y_base - 9.0)
		var p_pointe := Vector2(x_rec, y_ond - 4.0)
		draw_colored_polygon(
			PackedVector2Array([p_base, p_haut, p_pointe]),
			Color(aura.r, aura.g, aura.b, 0.45)
		)
		draw_line(p_base, p_pointe, Color(0.85, 0.98, 1.0, 0.55), 1.5)


func _dessiner_visee_courbe() -> void:
	var dir := orientation_tir
	var pt := Vector2.ZERO
	var col := couleur_aura() if (en_flow and charge_tir >= 0.70) else Color("ffe66d")
	for i in 6:
		var suivant := pt + dir * 16.0
		if i % 2 == 0:
			draw_line(pt, suivant, Color(col.r, col.g, col.b, 0.8), 2.5)
		pt = suivant
		dir = dir.rotated(courbe_tir * 0.07)


func _dessiner_jauge_tir() -> void:
	draw_rect(Rect2(-15, -83, 30, 7), Color("050a18"))
	var coul_debut := Color("00e5ff")
	var coul_fin := Color("ff2e63") if en_flow else Color("ffd700")
	draw_rect(Rect2(-14, -82, 28 * charge_tir, 5), coul_debut.lerp(coul_fin, charge_tir))


func _sprites_du_poste() -> Dictionary:
	return SPRITES_GARDIEN if poste == "GB" else SPRITES_JOUEUR


func _etat_anim() -> Array:
	var ligne := 0
	var colonne := int(temps_anim * 3.0) % 2
	var cote := dernier_cote_x
	if plongeon > 0.0 and poste == "GB":
		ligne = 5
		colonne = mini(int((1.0 - plongeon / DUREE_PLONGEON) * 3.0), 2)
		cote = cote_plongeon
	elif glissade > 0.0 or au_sol > 0.0:
		ligne = 3
		colonne = 0 if glissade > DUREE_GLISSADE * 0.45 else 1
	elif frappe > 0.0:
		ligne = 2
		colonne = mini(int((1.0 - frappe / DUREE_FRAPPE) * 3.0), 2)
	elif dash > 0.0:
		ligne = 4
		colonne = int(temps_anim * 16.0) % 2
	elif velocity.length() > 25.0:
		ligne = 1
		colonne = int(temps_anim * (15.0 if en_flow else 11.0)) % 4
	return [ligne, colonne, cote]


func _dessiner_sprite(sprites: Dictionary) -> void:
	var anim := _etat_anim()
	var ligne: int = int(anim[0])
	var colonne: int = int(anim[1])
	var cote: float = float(anim[2])
	if cote < 0.0:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(-1.0, 1.0))
	var taille: float = sprites["taille"]
	var case := Rect2(colonne * taille, ligne * taille, taille, taille)
	var cible := Rect2(-sprites["appui"] * ART, Vector2(taille, taille) * ART)
	var teinte_corps := Color(1.12, 1.24, 1.35) if en_flow else Color.WHITE
	draw_texture_rect_region(sprites["corps"][variante_corps], cible, case, teinte_corps)
	draw_texture_rect_region(sprites["maillot"], cible, case, couleur_maillot)
	draw_texture_rect_region(sprites["short"], cible, case, couleur_short)
	draw_set_transform(Vector2.ZERO)


func _dessiner_silhouette() -> void:
	if glissade > 0.0 or au_sol > 0.0:
		var cote := 1.0 if orientation.x >= 0.0 else -1.0
		draw_set_transform(Vector2(0, -2), -cote * PI / 2)
	draw_rect(Rect2(-5, -10, 4, 9), couleur_peau)
	draw_rect(Rect2(1, -10, 4, 9), couleur_peau)
	draw_rect(Rect2(-6, -2, 5, 2), COULEUR_CHAUSSURES)
	draw_rect(Rect2(1, -2, 5, 2), COULEUR_CHAUSSURES)
	draw_rect(Rect2(-6, -16, 12, 7), couleur_short)
	draw_rect(Rect2(-7, -28, 14, 13), couleur_maillot)
	draw_rect(Rect2(-10, -27, 3, 9), couleur_peau)
	draw_rect(Rect2(7, -27, 3, 9), couleur_peau)
	if orientation.y < -0.5:
		draw_circle(Vector2(0, -33), 6, COULEUR_CHEVEUX)
	else:
		draw_circle(Vector2(0, -33), 6, couleur_peau)
		draw_rect(Rect2(-6, -39, 12, 3), COULEUR_CHEVEUX)
	draw_circle(orientation * 14, 2, Color.WHITE)
	draw_set_transform(Vector2.ZERO)


func replacer() -> void:
	position = position_base
	velocity = Vector2.ZERO
	orientation = Vector2(sens, 0)
	delai_tacle = 0.0
	glissade = 0.0
	au_sol = 0.0
	frappe = 0.0
	plongeon = 0.0
	charge_tir = -1.0
	courbe_tir = 0.0
	dash = 0.0
	cooldown_dash = 0.0
	dash_a_dribble = false
	en_flow = false
	temps_flow = 0.0
	demander_flow = false
	fenetre_direct_shot = 0.0
	fantomes.clear()
	poussieres.clear()
	dernier_cote_x = sens
	queue_redraw()
