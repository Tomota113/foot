class_name IA
extends RefCounted
# Intelligence artificielle active et agressive façon Blue Lock :
# - Appels intelligents dans les poches d'espace libres selon le poste
# - Pressing actif, marquage, et tacles glissés DEVOUR à bonne portée
# - Tirs enroulés, Direct Shots, dribble dash et gardien qui lit la courbe Magnus

const DISTANCE_TIR := 13.5 * Terrain.PX_PAR_METRE
const DISTANCE_DANGER := 2.4 * Terrain.PX_PAR_METRE
const TEMPS_REFLEXION := 0.20
const AVANCEE_EN_ATTAQUE := 4.5 * Terrain.PX_PAR_METRE
const MARGE_BORD := 22.0
const ECART_LIGNE_DE_PASSE := 24.0
const DELAI_RELANCE_GARDIEN := 0.55
const DISTANCE_SORTIE_GARDIEN := 5.0 * Terrain.PX_PAR_METRE


static func direction(j: Joueur, delta: float) -> Vector2:
	if j.poste == "GB":
		return _gardien(j, delta)
	if j.a_le_ballon():
		return _porteur(j, delta)
	if _doit_aller_au_ballon(j):
		var ballon := j.ballon
		var cible := ballon.position + ballon.velocity * 0.20
		if ballon.porteur != null and ballon.porteur.equipe != j.equipe and ballon.porteur.poste != "GB":
			var dist := j.position.distance_to(ballon.porteur.position)
			# Tacle glissé DEVOUR à bonne distance
			if dist >= 32.0 and dist <= 58.0 and j.delai_tacle <= 0.0 and j.glissade <= 0.0 \
					and j.au_sol <= 0.0 and ballon.temps_depuis_prise >= Joueur.PROTECTION_APRES_PRISE:
				var chance_glisse := 0.030 + 0.045 * (float(j.stat_defense) / 99.0)
				if randf() < chance_glisse:
					j.lancer_tacle_glisse(ballon.porteur.position - j.position)
					return Vector2.ZERO
			# Dash de pressing
			if j.cooldown_dash <= 0.0 and dist > 56.0 and dist < 96.0 and randf() < 0.045:
				j.lancer_dash(cible - j.position)
				return Vector2.ZERO
		return _aller_vers(j, cible)
	return _aller_vers(j, _place_tactique(j))


# --- Sans ballon ---------------------------------------------------------------

static func _doit_aller_au_ballon(j: Joueur) -> bool:
	var ballon := j.ballon
	if ballon == null:
		return false
	if ballon.porteur != null and ballon.porteur.equipe == j.equipe:
		return false
	if ballon.porteur != null and ballon.porteur.poste == "GB":
		return false

	var controle_humain := _joueur_controle_equipe(j)
	if controle_humain != null and ballon.porteur != null:
		if controle_humain.position.distance_to(ballon.porteur.position) <= 115.0:
			return false
	return _le_plus_proche_du_ballon(j)


static func _joueur_controle_equipe(j: Joueur) -> Joueur:
	for autre: Joueur in j.get_tree().get_nodes_in_group("joueurs"):
		if autre.equipe == j.equipe and autre.est_controle:
			return autre
	return null


static func _le_plus_proche_du_ballon(j: Joueur) -> bool:
	var ma_distance := j.position.distance_to(j.ballon.position)
	for autre: Joueur in j.get_tree().get_nodes_in_group("joueurs"):
		if autre == j or autre.equipe != j.equipe or autre.poste == "GB" or autre.est_controle:
			continue
		if autre.position.distance_to(j.ballon.position) < ma_distance:
			return false
	return true


static func _place_tactique(j: Joueur) -> Vector2:
	var ballon := j.ballon
	var sens := j.sens_attaque()
	var nos_couleurs := ballon.porteur != null and ballon.porteur.equipe == j.equipe
	var place := j.position_base

	if nos_couleurs:
		place = _meilleure_poche_offensive(j, ballon.porteur)
	elif ballon.porteur != null and ballon.porteur.equipe != j.equipe:
		var cible_rivale := _adversaire_a_marquer(j)
		if cible_rivale != null:
			var mon_but := Vector2(-sens * Terrain.DEMI_LONGUEUR, 0)
			place = cible_rivale.position.lerp(mon_but, 0.28)
		else:
			place.x += ballon.position.x * 0.55
			place.y = j.position_base.y * 0.7 + ballon.position.y * 0.35
	else:
		place.x += ballon.position.x * 0.6
		place.y = j.position_base.y * 0.8 + ballon.position.y * 0.4

	for autre: Joueur in j.get_tree().get_nodes_in_group("joueurs"):
		if autre == j or autre.equipe != j.equipe or autre.poste == "GB":
			continue
		var diff := j.position - autre.position
		var dist := diff.length()
		if dist > 1.0 and dist < 85.0:
			place += diff.normalized() * (85.0 - dist) * 0.6

	place.x = clampf(place.x, -Terrain.DEMI_LONGUEUR + MARGE_BORD, Terrain.DEMI_LONGUEUR - MARGE_BORD)
	place.y = clampf(place.y, -Terrain.DEMI_LARGEUR + MARGE_BORD, Terrain.DEMI_LARGEUR - MARGE_BORD)
	return place


# Échantillonne plusieurs poches d'espace en attaque et choisit la plus démarquée et utile.
static func _meilleure_poche_offensive(j: Joueur, porteur: Joueur) -> Vector2:
	var sens := j.sens_attaque()
	var px := porteur.position.x
	var py := porteur.position.y
	var candidats: Array[Vector2] = []

	if j.poste == "FIX":
		candidats = [
			Vector2(px - sens * 135.0, -py * 0.35),
			Vector2(px - sens * 110.0, -130.0),
			Vector2(px - sens * 110.0, 130.0),
			Vector2(j.position_base.x + sens * 90.0, 0.0),
		]
	elif j.poste == "PIV":
		candidats = [
			Vector2(px + sens * 165.0, -py * 0.45),
			Vector2(sens * 380.0, -90.0),
			Vector2(sens * 380.0, 90.0),
			Vector2(sens * 320.0, 0.0),
			Vector2(px + sens * 110.0, -150.0 if py >= 0.0 else 150.0),
		]
	else:  # ALA : ailes larges ou appels diagonaux dans le dos
		var pref_y := -170.0 if j.position_base.y < 0.0 else 170.0
		candidats = [
			Vector2(px + sens * 155.0, pref_y),
			Vector2(px + sens * 175.0, -pref_y),
			Vector2(sens * 360.0, pref_y * 0.7),
			Vector2(px + sens * 95.0, pref_y * 0.9),
			Vector2(px + sens * 210.0, 0.0),
		]

	var meilleur := candidats[0]
	var meilleur_score := -INF
	for cand in candidats:
		var p := Vector2(
			clampf(cand.x, -Terrain.DEMI_LONGUEUR + 55.0, Terrain.DEMI_LONGUEUR - 55.0),
			clampf(cand.y, -Terrain.DEMI_LARGEUR + 40.0, Terrain.DEMI_LARGEUR - 40.0)
		)
		var liberte := minf(_distance_adversaire_au_point(j, p), 160.0)
		var score := liberte - 0.12 * j.position.distance_to(p)
		if _segment_libre(j, porteur.position, p):
			score += 65.0
		var gain := (p.x - px) * sens
		score += (-0.15 if j.poste == "FIX" else 0.25) * gain
		for autre: Joueur in j.get_tree().get_nodes_in_group("joueurs"):
			if autre == j or autre == porteur or autre.equipe != j.equipe or autre.poste == "GB":
				continue
			var d_coeq := p.distance_to(autre.position)
			if d_coeq < 95.0:
				score -= (95.0 - d_coeq) * 1.4
		if score > meilleur_score:
			meilleur_score = score
			meilleur = p
	return meilleur


static func _distance_adversaire_au_point(j: Joueur, pt: Vector2) -> float:
	var dist_min := INF
	for autre: Joueur in j.get_tree().get_nodes_in_group("joueurs"):
		if autre.equipe == j.equipe:
			continue
		dist_min = minf(dist_min, pt.distance_to(autre.position))
	return dist_min


static func _segment_libre(j: Joueur, a: Vector2, b: Vector2) -> bool:
	var depart := a.move_toward(b, Joueur.RAYON * 2.0)
	for autre: Joueur in j.get_tree().get_nodes_in_group("joueurs"):
		if autre.equipe == j.equipe:
			continue
		var proj := Geometry2D.get_closest_point_to_segment(autre.position, depart, b)
		if autre.position.distance_to(proj) < ECART_LIGNE_DE_PASSE:
			return false
	return true


static func _adversaire_a_marquer(j: Joueur) -> Joueur:
	var meilleur: Joueur = null
	var dist_min := INF
	for autre: Joueur in j.get_tree().get_nodes_in_group("joueurs"):
		if autre.equipe == j.equipe or autre.poste == "GB" or autre == j.ballon.porteur:
			continue
		var d := j.position_base.distance_to(autre.position)
		if d < dist_min:
			dist_min = d
			meilleur = autre
	return meilleur


static func _aller_vers(j: Joueur, cible: Vector2) -> Vector2:
	var vers := cible - j.position
	if vers.length() < 6.0:
		return Vector2.ZERO
	return vers.normalized() * clampf(vers.length() / 36.0, 0.35, 1.0)


# --- Avec le ballon ------------------------------------------------------------

static func _porteur(j: Joueur, delta: float) -> Vector2:
	var sens := j.sens_attaque()
	var but_adverse := Vector2(sens * Terrain.DEMI_LONGUEUR, 0)
	var adversaire := _adversaire_le_plus_proche(j)
	var distance_adversaire := INF
	if adversaire != null:
		distance_adversaire = j.position.distance_to(adversaire.position)

	if j.ego_disponible and not j.en_flow and j.position.x * sens > -40.0:
		j.demander_flow = true

	var dist_but := j.position.distance_to(but_adverse)
	if j.fenetre_direct_shot > 0.0 and dist_but < 15.5 * Terrain.PX_PAR_METRE:
		var cible_ds := _cible_but_ouvert(j, but_adverse)
		j.orientation = (cible_ds - j.position).normalized()
		var courbe_ds := -signf(cible_ds.y - j.position.y) * 1.2
		j.tirer(1.15, courbe_ds, j.en_flow, true)
		return Vector2.ZERO

	j.temps_reflexion -= delta
	if j.temps_reflexion <= 0.0:
		j.temps_reflexion = TEMPS_REFLEXION
		var portee_tir := DISTANCE_TIR * (1.22 if j.en_flow else 1.0)
		if dist_but < portee_tir:
			var cible := _cible_but_ouvert(j, but_adverse)
			j.orientation = (cible - j.position).normalized()
			var courbe := -signf(cible.y - j.position.y) * 1.45
			j.tirer(1.0, courbe, j.en_flow, false)
			return Vector2.ZERO

		if distance_adversaire < DISTANCE_DANGER:
			if j.cooldown_dash <= 0.0 and dist_but < 18.0 * Terrain.PX_PAR_METRE and randf() < 0.45:
				var cote_esquive := -signf(adversaire.position.y - j.position.y)
				if cote_esquive == 0.0:
					cote_esquive = 1.0
				var dir_esquive := (but_adverse - j.position).normalized() + Vector2(0, cote_esquive * 0.75)
				j.lancer_dash(dir_esquive)
				return Vector2.ZERO
			var receveur := meilleur_receveur(j)
			if receveur != null:
				j.passer(receveur)
				return Vector2.ZERO

		var receveur_avant := meilleur_receveur(j)
		if receveur_avant != null:
			var gain := (receveur_avant.position.x - j.position.x) * sens
			if gain > 105.0 and randf() < 0.45:
				j.passer(receveur_avant)
				return Vector2.ZERO

	var dir := (but_adverse - j.position).normalized()
	if adversaire != null and distance_adversaire < 110.0:
		var vers_adv := (adversaire.position - j.position).normalized()
		var cote := -signf(dir.cross(vers_adv))
		if cote == 0.0:
			cote = 1.0
		dir += dir.orthogonal() * cote * 0.75
		dir += (j.position - adversaire.position).normalized() * 0.45
	return dir.normalized()


static func _cible_but_ouvert(j: Joueur, but_adverse: Vector2) -> Vector2:
	var demi := Terrain.LARGEUR_BUT * 0.38
	var gb_y := 0.0
	for autre: Joueur in j.get_tree().get_nodes_in_group("joueurs"):
		if autre.equipe != j.equipe and autre.poste == "GB":
			gb_y = autre.position.y
			break
	var cible_y := -demi if gb_y >= 0.0 else demi
	cible_y += randf_range(-8.0, 8.0)
	return but_adverse + Vector2(0, clampf(cible_y, -demi, demi))


static func meilleur_receveur(j: Joueur) -> Joueur:
	var meilleur: Joueur = null
	var meilleur_score := -INF
	for autre: Joueur in j.get_tree().get_nodes_in_group("joueurs"):
		if autre == j or autre.equipe != j.equipe or autre.poste == "GB":
			continue
		if not _ligne_de_passe_libre(j, autre):
			continue
		var gain_vers_avant := (autre.position.x - j.position.x) * j.sens_attaque()
		var liberte := minf(_distance_adversaire_le_plus_proche(autre), 160.0)
		var score := liberte + 0.6 * gain_vers_avant - 0.18 * j.position.distance_to(autre.position)
		if score > meilleur_score:
			meilleur_score = score
			meilleur = autre
	return meilleur


static func _ligne_de_passe_libre(de: Joueur, vers: Joueur) -> bool:
	return _segment_libre(de, de.position, vers.position)


static func _adversaire_le_plus_proche(j: Joueur) -> Joueur:
	var meilleur: Joueur = null
	var distance_min := INF
	for autre: Joueur in j.get_tree().get_nodes_in_group("joueurs"):
		if autre.equipe == j.equipe:
			continue
		var distance := j.position.distance_to(autre.position)
		if distance < distance_min:
			distance_min = distance
			meilleur = autre
	return meilleur


static func _distance_adversaire_le_plus_proche(j: Joueur) -> float:
	var adversaire := _adversaire_le_plus_proche(j)
	return INF if adversaire == null else j.position.distance_to(adversaire.position)


# --- Gardien -------------------------------------------------------------------

static func _gardien(j: Joueur, delta: float) -> Vector2:
	var ballon := j.ballon
	if ballon == null:
		return Vector2.ZERO
	var sens := j.sens_attaque()
	var mon_but := Vector2(-sens * Terrain.DEMI_LONGUEUR, 0)

	if j.a_le_ballon():
		j.temps_reflexion -= delta
		if j.temps_reflexion <= 0.0:
			j.temps_reflexion = DELAI_RELANCE_GARDIEN
			var receveur := meilleur_receveur(j)
			if receveur != null:
				j.passer(receveur)
			else:
				j.orientation = Vector2(sens, randf_range(-0.45, 0.45)).normalized()
				j.tirer()
		return Vector2.ZERO
	j.temps_reflexion = DELAI_RELANCE_GARDIEN

	if ballon.porteur == null and ballon.velocity.length() <= Ballon.VITESSE_MAX_CONTROLE \
			and ballon.position.distance_to(mon_but) < DISTANCE_SORTIE_GARDIEN:
		return _aller_vers(j, ballon.position)

	var place := Vector2(mon_but.x + sens * 1.2 * Terrain.PX_PAR_METRE, ballon.position.y * 0.35)
	var vers_mon_but := -ballon.velocity.x * sens
	if ballon.porteur == null and vers_mon_but > 160.0:
		# Prédiction de trajectoire avec effet Magnus + frottement sur 12 pas
		var sim_pos := ballon.position
		var sim_vel := ballon.velocity
		var sim_courbe := ballon.effet_courbe
		var dt_sim := 0.05
		for step in 12:
			if absf(sim_courbe) > 0.02 and sim_vel.length() > 80.0:
				sim_vel = sim_vel.rotated(sim_courbe * dt_sim)
				sim_courbe *= maxf(0.0, 1.0 - 1.35 * dt_sim)
			sim_vel *= maxf(0.0, 1.0 - Ballon.FROTTEMENT * dt_sim)
			var next_pos := sim_pos + sim_vel * dt_sim
			if (next_pos.x - place.x) * (sim_pos.x - place.x) <= 0.0 or absf(next_pos.x - place.x) < 6.0:
				place.y = lerpf(sim_pos.y, next_pos.y, 0.5)
				break
			sim_pos = next_pos
	var limite := Terrain.LARGEUR_BUT / 2 + 12.0
	place.y = clampf(place.y, -limite, limite)
	return _aller_vers(j, place)
