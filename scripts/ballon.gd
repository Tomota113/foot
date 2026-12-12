class_name Ballon
extends CharacterBody2D
# Le ballon : physique maison (frottement + rebonds) et conduite de balle.
# Quand un joueur le touche, il devient le « porteur » : le ballon reste collé devant ses pieds.

const RAYON := 5.0
const FROTTEMENT := 0.8  # part de la vitesse perdue par seconde (environ 80 %)
const FROTTEMENT_FILET := 6.0  # dans le but, le ballon s'arrête presque aussitôt
const VITESSE_ARRET := 8.0  # en dessous de cette vitesse (px/s), le ballon s'arrête net
const COEF_REBOND := 0.7  # part de la vitesse gardée après un rebond sur un mur (70 %)
const COEF_REBOND_FILET := 0.1  # le filet amortit presque tout
const VITESSE_MAX_CONTROLE := 450.0  # au-dessus, le ballon va trop vite pour être contrôlé
const DISTANCE_CONTROLE := Joueur.RAYON + RAYON + 4.0  # distance à laquelle on prend le ballon
const DISTANCE_CONDUITE := Joueur.RAYON + RAYON + 3.0  # écart joueur-ballon pendant la conduite
const DISTANCE_PERTE := 40.0  # si le ballon est bloqué loin du porteur (mur), il le perd
const DELAI_REPRISE := 0.3  # secondes pendant lesquelles le frappeur ne peut pas reprendre le ballon
const PORTEE_EN_PLUS_GARDIEN := 12.0  # le gardien attrape le ballon de plus loin (il plonge)
const TEXTURE_BALLON := preload("res://assets/sprites/ballon.png")  # 4 images de 8×8 en ligne
const TEXTURE_OMBRE := preload("res://assets/sprites/ombre_ballon.png")
const PIXELS_PAR_IMAGE := 6.0  # le ballon change d'image tous les 6 px parcourus (il « roule »)

var porteur: Joueur = null  # joueur qui a le ballon (null = ballon libre)
var dernier_frappeur: Joueur = null
var dernier_touche: Joueur = null  # dernier joueur qui a eu le ballon (pour savoir qui a marqué)
var temps_depuis_frappe := 0.0
var distance_roulee := 0.0  # sert à choisir l'image de l'animation
var temps_depuis_prise := 0.0  # depuis quand le porteur actuel a le ballon (protège des tacles)
var _porteur_precedent: Joueur = null
var gardien_deja_essaye: Joueur = null  # gardien qui a déjà tenté d'arrêter le tir en cours


func _physics_process(delta: float) -> void:
	temps_depuis_frappe += delta
	distance_roulee += velocity.length() * delta
	temps_depuis_prise += delta
	if porteur != _porteur_precedent:
		temps_depuis_prise = 0.0
		_porteur_precedent = porteur
	queue_redraw()
	if porteur != null:
		dernier_touche = porteur
		_suivre_porteur()
	else:
		_rouler(delta)
		if not est_dans_un_but():  # un ballon déjà dans le filet ne peut plus être pris (ni arrêté)
			_chercher_porteur()


# Ballon libre : il ralentit et rebondit sur les murs.
func _rouler(delta: float) -> void:
	var frottement := FROTTEMENT_FILET if est_dans_un_but() else FROTTEMENT
	velocity *= maxf(0.0, 1.0 - frottement * delta)
	if velocity.length() < VITESSE_ARRET:
		velocity = Vector2.ZERO

	# move_and_collide avance et s'arrête au premier obstacle touché (sinon renvoie null).
	var collision := move_and_collide(velocity * delta)
	if collision:
		# Rebond « miroir » par rapport au mur, avec une perte de vitesse.
		var coef := COEF_REBOND_FILET if est_dans_un_but() else COEF_REBOND
		if velocity.length() > 80.0 and not est_dans_un_but():
			Sons.jouer("rebond", -4.0)
		velocity = velocity.bounce(collision.get_normal()) * coef


# Vrai si le ballon est derrière une ligne de but (donc dans un des deux buts).
func est_dans_un_but() -> bool:
	return absf(position.x) > Terrain.DEMI_LONGUEUR


# Conduite de balle : le ballon rejoint vite un point juste devant le porteur.
func _suivre_porteur() -> void:
	var cible := porteur.position + porteur.orientation * DISTANCE_CONDUITE
	# On parcourt 60 % du chemin à chaque image : le ballon suit sans téléporter.
	# move_and_collide l'empêche de rentrer dans un mur ; s'il en touche un,
	# on fait glisser le reste du déplacement le long du mur (sinon il resterait bloqué).
	var collision := move_and_collide((cible - position) * 0.6)
	if collision:
		move_and_collide(collision.get_remainder().slide(collision.get_normal()))
	velocity = porteur.velocity
	if position.distance_to(porteur.position) > DISTANCE_PERTE:
		porteur = null


# Le joueur le plus proche d'un ballon assez lent en prend le contrôle.
# Un gardien atteint aussi les ballons rapides (tirs), plus loin, mais il n'a qu'un essai
# par tir : il l'arrête avec une chance qui baisse quand le tir est fort (voir _chance_arret).
func _chercher_porteur() -> void:
	var vitesse := velocity.length()
	var meilleure_distance := INF
	for joueur: Joueur in get_tree().get_nodes_in_group("joueurs"):
		if joueur == dernier_frappeur and temps_depuis_frappe < DELAI_REPRISE:
			continue  # le frappeur ne reprend pas tout de suite son propre ballon
		var distance := position.distance_to(joueur.position)
		if joueur.poste == "GB" and vitesse > VITESSE_MAX_CONTROLE:
			# Tir : un seul essai par gardien et par tir.
			if distance < DISTANCE_CONTROLE + PORTEE_EN_PLUS_GARDIEN and joueur != gardien_deja_essaye:
				gardien_deja_essaye = joueur
				if randf() < _chance_arret(joueur, vitesse):
					_donner_au_joueur(joueur)
					joueur.plonger(position)
					Sons.jouer("arret")
					return
			continue
		var portee := DISTANCE_CONTROLE
		if joueur.poste == "GB":
			portee += PORTEE_EN_PLUS_GARDIEN
		if vitesse <= VITESSE_MAX_CONTROLE and distance < portee and distance < meilleure_distance:
			meilleure_distance = distance
			porteur = joueur
	if porteur != null:
		_donner_au_joueur(porteur)


# Le joueur prend le ballon. Un gardien se tourne vers le terrain : sinon le ballon, tenu devant
# lui, pourrait franchir sa propre ligne de but.
func _donner_au_joueur(joueur: Joueur) -> void:
	porteur = joueur
	dernier_touche = joueur
	if joueur.poste == "GB":
		joueur.orientation = Vector2(joueur.sens, 0)


# Chance d'arrêt : 95 % pour un tir lent ; elle baisse de 1 % tous les 6 px/s au-dessus du seuil
# du gardien (400 + 3 × stat_gardien), sans descendre sous 15 %.
func _chance_arret(gardien: Joueur, vitesse: float) -> float:
	var seuil := 400.0 + 3.0 * gardien.stat_gardien
	return clampf(0.95 - (vitesse - seuil) / 600.0, 0.15, 0.95)


# Dernier joueur à avoir touché le ballon : le porteur, sinon le dernier qui l'a eu (ou null).
func dernier_joueur() -> Joueur:
	return porteur if porteur != null else dernier_touche


# Pose le ballon arrêté à un endroit (coup d'envoi), sans porteur.
func replacer(endroit: Vector2) -> void:
	position = endroit
	velocity = Vector2.ZERO
	porteur = null
	dernier_frappeur = null
	dernier_touche = null
	gardien_deja_essaye = null


# Change de porteur tout de suite (tacle) : la protection contre les tacles démarre à cet instant,
# même pour les joueurs traités plus tard dans la même image.
func changer_porteur(nouveau: Joueur) -> void:
	porteur = nouveau
	dernier_touche = nouveau
	_porteur_precedent = nouveau
	temps_depuis_prise = 0.0


# Appelée par un joueur pour tirer ou passer : le ballon part dans la direction donnée.
func frapper(direction: Vector2, vitesse: float) -> void:
	dernier_frappeur = porteur
	porteur = null
	gardien_deja_essaye = null
	temps_depuis_frappe = 0.0
	velocity = direction.normalized() * vitesse


# Ombre au sol, puis le ballon posé dessus (2 px du monde = 1 pixel d'art).
func _draw() -> void:
	draw_texture_rect(TEXTURE_OMBRE, Rect2(-8, -4, 16, 8), false)
	var image := int(distance_roulee / PIXELS_PAR_IMAGE) % 4
	# draw_texture_rect_region dessine seulement une partie de la texture (l'image n° « image »).
	draw_texture_rect_region(TEXTURE_BALLON, Rect2(-8, -14, 16, 16), Rect2(image * 8, 0, 8, 8))
