class_name IA
extends RefCounted
# Intelligence artificielle simple des joueurs qui ne sont pas contrôlés au clavier.
# Ce fichier ne contient que des fonctions « static » : on les appelle avec IA.direction(joueur, delta)
# sans créer d'objet. Chaque fonction renvoie la direction où le joueur veut courir
# (longueur de 0 à 1) et peut déclencher une passe ou un tir.

const DISTANCE_TIR := 9.0 * Terrain.PX_PAR_METRE  # on tente le tir à moins de 9 m du but adverse
const DISTANCE_DANGER := 2.2 * Terrain.PX_PAR_METRE  # adversaire plus près = il faut passer
const TEMPS_REFLEXION := 0.35  # le porteur prend une décision toutes les 0,35 s
const AVANCEE_EN_ATTAQUE := 3.0 * Terrain.PX_PAR_METRE  # le bloc monte quand l'équipe a le ballon
const MARGE_BORD := 20.0  # les places visées restent à 20 px des bords
const ECART_LIGNE_DE_PASSE := 26.0  # un adversaire plus près de la trajectoire coupe la passe
const DELAI_RELANCE_GARDIEN := 0.8  # le gardien garde le ballon un instant avant de relancer
const DISTANCE_SORTIE_GARDIEN := 4.0 * Terrain.PX_PAR_METRE  # il sort chercher un ballon libre proche


static func direction(j: Joueur, delta: float) -> Vector2:
	if j.poste == "GB":
		return _gardien(j, delta)
	if j.a_le_ballon():
		return _porteur(j, delta)
	if _doit_aller_au_ballon(j):
		# On vise un peu devant le ballon, là où il va être.
		var ballon := j.ballon
		return _aller_vers(j, ballon.position + ballon.velocity * 0.25)
	return _aller_vers(j, _place_dans_le_bloc(j))


# --- Sans ballon ---------------------------------------------------------------

# Le joueur de champ le plus proche du ballon de chaque équipe va au ballon (pressing ou ballon
# libre). Dans l'équipe humaine, les coéquipiers ne vont qu'aux ballons libres : presser le
# porteur adverse, c'est le travail de l'humain.
static func _doit_aller_au_ballon(j: Joueur) -> bool:
	var ballon := j.ballon
	if ballon.porteur != null and ballon.porteur.equipe == j.equipe:
		return false  # c'est nous qui avons le ballon
	if ballon.porteur != null and ballon.porteur.poste == "GB":
		return false  # on ne presse pas un gardien qui a le ballon en main : on se replace
	var humain_dans_equipe := false
	for autre: Joueur in j.get_tree().get_nodes_in_group("joueurs"):
		if autre.equipe == j.equipe and autre.est_controle:
			humain_dans_equipe = true
	if humain_dans_equipe and ballon.porteur != null:
		return false
	return _le_plus_proche_du_ballon(j)


static func _le_plus_proche_du_ballon(j: Joueur) -> bool:
	var ma_distance := j.position.distance_to(j.ballon.position)
	for autre: Joueur in j.get_tree().get_nodes_in_group("joueurs"):
		if autre == j or autre.equipe != j.equipe or autre.poste == "GB":
			continue
		if autre.position.distance_to(j.ballon.position) < ma_distance:
			return false
	return true


# Place dans le bloc : la place de départ, décalée vers le ballon, et plus haute en attaque.
static func _place_dans_le_bloc(j: Joueur) -> Vector2:
	var ballon := j.ballon
	var place := j.position_base
	place.x += ballon.position.x * 0.6
	place.y = j.position_base.y * 0.8 + ballon.position.y * 0.4
	if ballon.porteur != null and ballon.porteur.equipe == j.equipe:
		place.x += j.sens_attaque() * AVANCEE_EN_ATTAQUE
	place.x = clampf(place.x, -Terrain.DEMI_LONGUEUR + MARGE_BORD, Terrain.DEMI_LONGUEUR - MARGE_BORD)
	place.y = clampf(place.y, -Terrain.DEMI_LARGEUR + MARGE_BORD, Terrain.DEMI_LARGEUR - MARGE_BORD)
	return place


# Direction vers une cible, en ralentissant à l'approche (évite de trembler autour du point).
static func _aller_vers(j: Joueur, cible: Vector2) -> Vector2:
	var vers := cible - j.position
	if vers.length() < 6.0:
		return Vector2.ZERO
	return vers.normalized() * clampf(vers.length() / 40.0, 0.3, 1.0)


# --- Avec le ballon ------------------------------------------------------------

static func _porteur(j: Joueur, delta: float) -> Vector2:
	var but_adverse := Vector2(j.sens_attaque() * Terrain.DEMI_LONGUEUR, 0)
	var adversaire := _adversaire_le_plus_proche(j)
	var distance_adversaire := INF
	if adversaire != null:
		distance_adversaire = j.position.distance_to(adversaire.position)

	j.temps_reflexion -= delta
	if j.temps_reflexion <= 0.0:
		j.temps_reflexion = TEMPS_REFLEXION
		# 1) Assez près du but : on tire entre les poteaux, à un endroit au hasard.
		if j.position.distance_to(but_adverse) < DISTANCE_TIR:
			var cible := but_adverse + Vector2(0, randf_range(-0.8, 0.8) * Terrain.LARGEUR_BUT / 2)
			j.orientation = (cible - j.position).normalized()
			j.tirer()
			return Vector2.ZERO
		# 2) Un adversaire nous presse : on passe à un coéquipier démarqué, s'il y en a un.
		if distance_adversaire < DISTANCE_DANGER:
			var receveur := meilleur_receveur(j)
			if receveur != null:
				j.passer(receveur)
				return Vector2.ZERO

	# 3) Sinon on avance vers le but en s'écartant de l'adversaire le plus proche.
	var dir := (but_adverse - j.position).normalized()
	if adversaire != null and distance_adversaire < 100.0:
		dir += (j.position - adversaire.position).normalized() * 0.7
	return dir.normalized()


# Coéquipier de champ démarqué : ligne de passe libre, plutôt vers l'avant et pas trop loin.
static func meilleur_receveur(j: Joueur) -> Joueur:
	var meilleur: Joueur = null
	var meilleur_score := -INF
	for autre: Joueur in j.get_tree().get_nodes_in_group("joueurs"):
		if autre == j or autre.equipe != j.equipe or autre.poste == "GB":
			continue
		if not _ligne_de_passe_libre(j, autre):
			continue
		var gain_vers_avant := (autre.position.x - j.position.x) * j.sens_attaque()
		var liberte := minf(_distance_adversaire_le_plus_proche(autre), 150.0)
		var score := liberte + 0.5 * gain_vers_avant - 0.2 * j.position.distance_to(autre.position)
		if score > meilleur_score:
			meilleur_score = score
			meilleur = autre
	return meilleur


static func _ligne_de_passe_libre(de: Joueur, vers: Joueur) -> bool:
	# La trajectoire commence un peu devant le passeur : un adversaire collé derrière lui
	# ne bloque pas la passe.
	var depart := de.position.move_toward(vers.position, Joueur.RAYON * 2.0)
	for autre: Joueur in de.get_tree().get_nodes_in_group("joueurs"):
		if autre.equipe == de.equipe:
			continue
		# Point de la trajectoire le plus proche de l'adversaire
		var point := Geometry2D.get_closest_point_to_segment(autre.position, depart, vers.position)
		if autre.position.distance_to(point) < ECART_LIGNE_DE_PASSE:
			return false
	return true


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
	var sens := j.sens_attaque()
	var mon_but := Vector2(-sens * Terrain.DEMI_LONGUEUR, 0)

	# Avec le ballon : il attend un instant puis relance vers un coéquipier démarqué.
	if j.a_le_ballon():
		j.temps_reflexion -= delta
		if j.temps_reflexion <= 0.0:
			j.temps_reflexion = DELAI_RELANCE_GARDIEN
			var receveur := meilleur_receveur(j)
			if receveur != null:
				j.passer(receveur)
			else:
				# Personne n'est démarqué : il dégage loin devant, vers un côté au hasard.
				j.orientation = Vector2(sens, randf_range(-0.5, 0.5)).normalized()
				j.tirer()
		return Vector2.ZERO
	j.temps_reflexion = DELAI_RELANCE_GARDIEN

	# Ballon libre et lent tout près de son but : il sort le chercher (un tir, lui, s'anticipe).
	if ballon.porteur == null and ballon.velocity.length() <= Ballon.VITESSE_MAX_CONTROLE \
			and ballon.position.distance_to(mon_but) < DISTANCE_SORTIE_GARDIEN:
		return _aller_vers(j, ballon.position)

	# Sinon il se place 1,2 m devant sa ligne, entre le ballon et le centre du but.
	var place := Vector2(mon_but.x + sens * 1.2 * Terrain.PX_PAR_METRE, ballon.position.y * 0.35)
	# Tir vers son but : il va là où le ballon va croiser sa ligne.
	var vers_mon_but := -ballon.velocity.x * sens
	if ballon.porteur == null and vers_mon_but > 200.0:
		var temps := (place.x - ballon.position.x) / ballon.velocity.x
		if temps > 0.0:
			place.y = ballon.position.y + ballon.velocity.y * temps
	var limite := Terrain.LARGEUR_BUT / 2 + 12.0
	place.y = clampf(place.y, -limite, limite)
	return _aller_vers(j, place)
