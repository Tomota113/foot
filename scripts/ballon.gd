class_name Ballon
extends CharacterBody2D
# Le ballon : physique maison (frottement, rebonds, effet Magnus, hauteur) et effets Blue Lock.
# Quand un joueur le touche, il devient le « porteur » : le ballon reste collé devant ses pieds.

signal arret_gardien(gardien: Joueur, etait_ego: bool)

const RAYON := 5.0
const FROTTEMENT := 0.8  # part de la vitesse perdue par seconde
const FROTTEMENT_FILET := 6.0  # dans le but, le ballon s'arrête presque aussitôt
const VITESSE_ARRET := 8.0
const COEF_REBOND := 0.72
const COEF_REBOND_FILET := 0.1
const VITESSE_MAX_CONTROLE := 460.0
const DISTANCE_CONTROLE := Joueur.RAYON + RAYON + 5.0
const DISTANCE_CONDUITE := Joueur.RAYON + RAYON + 3.0
const DISTANCE_PERTE := 42.0
const DELAI_REPRISE := 0.25
const PORTEE_EN_PLUS_GARDIEN := 14.0
const GRAVITE_Z := 620.0
const TEXTURE_BALLON := preload("res://assets/sprites/ballon.png")
const TEXTURE_OMBRE := preload("res://assets/sprites/ombre_ballon.png")
const PIXELS_PAR_IMAGE := 6.0
const MAX_TRAINEE := 14

var porteur: Joueur = null
var dernier_frappeur: Joueur = null
var dernier_touche: Joueur = null
var temps_depuis_frappe := 0.0
var distance_roulee := 0.0
var temps_depuis_prise := 0.0
var _porteur_precedent: Joueur = null
var gardien_deja_essaye: Joueur = null

# Effets physiques et visuels Blue Lock
var effet_courbe := 0.0  # vitesse angulaire latérale (rad/s)
var est_ego_shot := false
var est_direct_shot := false
var couleur_effet := Color("00e5ff")
var hauteur := 0.0
var vitesse_z := 0.0
var vient_de_passe := false
var equipe_passe := -1
var temps_depuis_passe := 99.0
var historique: Array[Vector2] = []
var etincelles: Array[Dictionary] = []


func _physics_process(delta: float) -> void:
	temps_depuis_frappe += delta
	temps_depuis_passe += delta
	distance_roulee += velocity.length() * delta
	temps_depuis_prise += delta
	if porteur != _porteur_precedent:
		temps_depuis_prise = 0.0
		_porteur_precedent = porteur

	_maj_etincelles(delta)
	if porteur != null:
		dernier_touche = porteur
		_suivre_porteur(delta)
	else:
		_rouler(delta)
		if not est_dans_un_but():
			_chercher_porteur()
	queue_redraw()


func _rouler(delta: float) -> void:
	var vitesse_len := velocity.length()
	if absf(effet_courbe) > 0.02 and vitesse_len > 80.0:
		velocity = velocity.rotated(effet_courbe * delta)
		effet_courbe *= maxf(0.0, 1.0 - 1.35 * delta)

	var frottement := FROTTEMENT_FILET if est_dans_un_but() else FROTTEMENT
	velocity *= maxf(0.0, 1.0 - frottement * delta)
	if velocity.length() < VITESSE_ARRET:
		velocity = Vector2.ZERO
		est_ego_shot = false
		est_direct_shot = false
		effet_courbe = 0.0

	# Hauteur visuelle (arc vertical)
	if hauteur > 0.0 or vitesse_z != 0.0:
		vitesse_z -= GRAVITE_Z * delta
		hauteur += vitesse_z * delta
		if hauteur <= 0.0:
			hauteur = 0.0
			if absf(vitesse_z) > 65.0:
				vitesse_z = -vitesse_z * 0.5
			else:
				vitesse_z = 0.0

	# Traînée lumineuse derrière les tirs rapides et Ego Shots
	if est_ego_shot or est_direct_shot or velocity.length() > 210.0:
		historique.append(position)
		if historique.size() > MAX_TRAINEE:
			historique.remove_at(0)
	elif not historique.is_empty():
		historique.remove_at(0)

	var collision := move_and_collide(velocity * delta)
	if collision:
		var coef := COEF_REBOND_FILET if est_dans_un_but() else COEF_REBOND
		if velocity.length() > 90.0 and not est_dans_un_but():
			Sons.jouer("rebond", -4.0)
			ajouter_etincelles(position, couleur_effet if (est_ego_shot or est_direct_shot) else Color("9ef5ff"), 8 if est_ego_shot else 4)
		velocity = velocity.bounce(collision.get_normal()) * coef
		effet_courbe *= 0.35
		if velocity.length() < 380.0:
			est_ego_shot = false
			est_direct_shot = false


func est_dans_un_but() -> bool:
	return absf(position.x) > Terrain.DEMI_LONGUEUR


func _suivre_porteur(delta: float) -> void:
	var cible := porteur.position + porteur.orientation * DISTANCE_CONDUITE
	var collision := move_and_collide((cible - position) * 0.6)
	if collision:
		move_and_collide(collision.get_remainder().slide(collision.get_normal()))
	velocity = porteur.velocity
	hauteur = maxf(hauteur - 240.0 * delta, 0.0)
	vitesse_z = 0.0
	if porteur.dash > 0.0 or porteur.en_flow:
		historique.append(position)
		if historique.size() > 8:
			historique.remove_at(0)
	elif not historique.is_empty():
		historique.remove_at(0)
	if position.distance_to(porteur.position) > DISTANCE_PERTE:
		porteur = null


func _chercher_porteur() -> void:
	var vitesse := velocity.length()
	var meilleure_distance := INF
	var elu: Joueur = null
	for joueur: Joueur in get_tree().get_nodes_in_group("joueurs"):
		if joueur == dernier_frappeur and temps_depuis_frappe < DELAI_REPRISE:
			continue
		if joueur.au_sol > 0.0:
			continue
		var distance := position.distance_to(joueur.position)
		if joueur.poste == "GB" and vitesse > VITESSE_MAX_CONTROLE:
			if distance < DISTANCE_CONTROLE + PORTEE_EN_PLUS_GARDIEN and joueur != gardien_deja_essaye:
				gardien_deja_essaye = joueur
				if randf() < _chance_arret(joueur, vitesse):
					var etait_ego := est_ego_shot
					ajouter_etincelles(position, couleur_effet if etait_ego else Color("ffe66d"), 14 if etait_ego else 8)
					_donner_au_joueur(joueur)
					joueur.plonger(position)
					Sons.jouer("arret")
					arret_gardien.emit(joueur, etait_ego)
					return
			continue
		var portee := DISTANCE_CONTROLE
		if joueur.poste == "GB":
			portee += PORTEE_EN_PLUS_GARDIEN
		if vitesse <= VITESSE_MAX_CONTROLE and distance < portee and distance < meilleure_distance:
			meilleure_distance = distance
			elu = joueur
	if elu != null:
		_donner_au_joueur(elu)


func _donner_au_joueur(joueur: Joueur) -> void:
	porteur = joueur
	dernier_touche = joueur
	if vient_de_passe and joueur.equipe == equipe_passe and joueur.poste != "GB" and temps_depuis_passe < 2.5:
		joueur.fenetre_direct_shot = Joueur.DUREE_DIRECT_SHOT
	vient_de_passe = false
	est_ego_shot = false
	effet_courbe = 0.0
	if joueur.poste == "GB":
		joueur.orientation = Vector2(joueur.sens, 0)


func _chance_arret(gardien: Joueur, vitesse: float) -> float:
	var seuil := 400.0 + 3.0 * gardien.stat_gardien
	var chance := clampf(0.95 - (vitesse - seuil) / 600.0, 0.15, 0.95)
	if est_ego_shot:
		chance = maxf(chance - 0.22, 0.10)
	return chance


func dernier_joueur() -> Joueur:
	return porteur if porteur != null else dernier_touche


func replacer(endroit: Vector2) -> void:
	position = endroit
	velocity = Vector2.ZERO
	porteur = null
	dernier_frappeur = null
	dernier_touche = null
	gardien_deja_essaye = null
	effet_courbe = 0.0
	est_ego_shot = false
	est_direct_shot = false
	hauteur = 0.0
	vitesse_z = 0.0
	vient_de_passe = false
	equipe_passe = -1
	historique.clear()
	etincelles.clear()
	queue_redraw()


func changer_porteur(nouveau: Joueur) -> void:
	porteur = nouveau
	dernier_touche = nouveau
	_porteur_precedent = nouveau
	temps_depuis_prise = 0.0
	vient_de_passe = false
	est_ego_shot = false
	est_direct_shot = false
	effet_courbe = 0.0


func frapper(
	direction: Vector2,
	vitesse: float,
	courbe: float = 0.0,
	ego_shot: bool = false,
	couleur_trainee: Color = Color("00e5ff"),
	est_passe: bool = false,
	equipe_source: int = -1,
	direct_shot: bool = false,
) -> void:
	dernier_frappeur = porteur
	porteur = null
	gardien_deja_essaye = null
	temps_depuis_frappe = 0.0
	velocity = direction.normalized() * vitesse
	effet_courbe = courbe
	est_ego_shot = ego_shot
	est_direct_shot = direct_shot
	couleur_effet = couleur_trainee
	vient_de_passe = est_passe
	equipe_passe = equipe_source
	temps_depuis_passe = 0.0

	if ego_shot:
		vitesse_z = 210.0
		ajouter_etincelles(position, couleur_trainee, 16)
	elif not est_passe and vitesse > 380.0:
		vitesse_z = 140.0
		ajouter_etincelles(position, Color("d0fbff"), 8)
	else:
		vitesse_z = 45.0


func ajouter_etincelles(origine: Vector2, couleur: Color, nombre: int) -> void:
	for i in nombre:
		var angle := randf() * TAU
		var vit := randf_range(70.0, 240.0)
		etincelles.append({
			"pos": origine,
			"vel": Vector2.from_angle(angle) * vit,
			"vie": randf_range(0.18, 0.38),
			"duree": 0.38,
			"couleur": couleur,
			"taille": randf_range(2.0, 5.0),
		})


func _maj_etincelles(delta: float) -> void:
	for i in range(etincelles.size() - 1, -1, -1):
		var e: Dictionary = etincelles[i]
		e["vie"] -= delta
		if e["vie"] <= 0.0:
			etincelles.remove_at(i)
		else:
			e["pos"] += e["vel"] * delta
			e["vel"] *= maxf(0.0, 1.0 - 4.0 * delta)


func _draw() -> void:
	# Traînée lumineuse + double ruban anime sur Ego Shot / Direct Shot / tir rapide
	var nb := historique.size()
	if nb >= 2:
		var ruban_actif := est_ego_shot or est_direct_shot or velocity.length() > 420.0
		for i in range(nb - 1):
			var p1 := historique[i] - position
			var p2 := historique[i + 1] - position
			var ratio := float(i + 1) / float(nb)
			var ep := (14.0 if est_ego_shot else (10.0 if est_direct_shot else 7.0)) * ratio
			var col_halo := Color(couleur_effet.r, couleur_effet.g, couleur_effet.b, 0.55 * ratio)
			draw_line(p1, p2, col_halo, ep)
			if ruban_actif:
				draw_line(p1, p2, Color(1.0, 1.0, 1.0, 0.78 * ratio), maxf(1.5, ep * 0.42))
				var seg := p2 - p1
				if seg.length_squared() > 0.1:
					var perp := seg.normalized().orthogonal()
					var amp := (8.0 if est_ego_shot else 5.5) * (1.0 - ratio * 0.5)
					var off1 := perp * sin(temps_depuis_frappe * 22.0 + float(i) * 0.85) * amp
					var off2 := perp * sin(temps_depuis_frappe * 22.0 + float(i + 1) * 0.85) * amp
					draw_line(p1 + off1, p2 + off2, Color(couleur_effet.r, couleur_effet.g, couleur_effet.b, 0.72 * ratio), 2.5)
					draw_line(p1 - off1 * 0.85, p2 - off2 * 0.85, Color(0.85, 0.98, 1.0, 0.65 * ratio), 2.0)
		var dernier := historique[nb - 1] - position
		var col_fin := Color(couleur_effet.r, couleur_effet.g, couleur_effet.b, 0.65)
		draw_line(dernier, Vector2(0, -hauteur * 0.35), col_fin, 12.0 if est_ego_shot else 6.0)

	# Ombre au sol (rétrécit légèrement en hauteur)
	var echelle_ombre := clampf(1.0 - hauteur / 90.0, 0.55, 1.0)
	var larg_o := 16.0 * echelle_ombre
	var haut_o := 8.0 * echelle_ombre
	draw_texture_rect(TEXTURE_OMBRE, Rect2(-larg_o * 0.5, -haut_o * 0.5, larg_o, haut_o), false)

	# Aura sur Ego Shot
	if est_ego_shot:
		var pulse := 1.0 + 0.15 * sin(temps_depuis_frappe * 35.0)
		draw_circle(Vector2(0, -6.0 - hauteur), 13.0 * pulse, Color(couleur_effet.r, couleur_effet.g, couleur_effet.b, 0.42))

	# Ballon
	var image := int(distance_roulee / PIXELS_PAR_IMAGE) % 4
	draw_texture_rect_region(TEXTURE_BALLON, Rect2(-8, -14 - hauteur, 16, 16), Rect2(image * 8, 0, 8, 8))

	# Étincelles
	for e: Dictionary in etincelles:
		var p: Vector2 = e["pos"] - position
		var alpha: float = clampf(float(e["vie"]) / float(e["duree"]), 0.0, 1.0)
		var c: Color = e["couleur"]
		var t: float = e["taille"]
		draw_rect(Rect2(p.x - t * 0.5, p.y - t * 0.5, t, t), Color(c.r, c.g, c.b, alpha))
