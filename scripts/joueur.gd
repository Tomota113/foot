class_name Joueur
extends CharacterBody2D
# Un joueur de futsal, dessiné en 3/4 avec les sprites d'agy (formes simples s'ils manquent).
# Sa position (0, 0) est celle de ses PIEDS : la collision (un cercle) est au sol.
# S'il est contrôlé, il obéit aux flèches, passe avec X et tire avec C ;
# sinon c'est l'IA qui le dirige (voir ia.gd). Tout joueur proche du porteur adverse tente un tacle.

const RAYON := 10.0  # rayon du joueur en pixels (environ 0,35 m)
const ACCELERATION := 1400.0  # vitesse gagnée par seconde quand on appuie (px/s²)
const FREINAGE := 1800.0  # vitesse perdue par seconde quand on relâche (px/s²)
const RALENTI_AVEC_BALLON := 0.9  # on court à 90 % de sa vitesse en conduisant le ballon
const ANGLE_MAX_PASSE := PI / 3  # on cherche un receveur à 60° maximum de son orientation
const VITESSE_ARRIVEE_PASSE := 180.0  # vitesse du ballon en arrivant au receveur (px/s)
const VITESSE_MAX_PASSE := 650.0
const DISTANCE_PASSE_DANS_LE_VIDE := 200.0  # si personne n'est dans la bonne direction
const DISTANCE_TACLE := 24.0  # on peut prendre le ballon au porteur adverse à moins de 24 px
const DELAI_ENTRE_TACLES := 1.0  # secondes entre deux tentatives de tacle d'un même joueur
const PROTECTION_APRES_PRISE := 0.5  # on ne peut pas tacler un joueur qui vient d'avoir le ballon
# Tacle glissé (joueur contrôlé, touche X sans le ballon) : élan, portée et chance en plus,
# mais on reste au sol un moment si on rate.
const DUREE_GLISSADE := 0.3
const ELAN_GLISSADE := 1.7  # vitesse de la glissade = 1,7 × vitesse de pointe
const PORTEE_GLISSADE := 36.0
const BONUS_GLISSADE := 0.25
const DUREE_AU_SOL := 0.45
const TEXTURE_OMBRE := preload("res://assets/sprites/ombre_joueur.png")
const COULEUR_CHEVEUX := Color("1c1410")
const COULEUR_CHAUSSURES := Color("15151a")
const DUREE_FRAPPE := 0.24  # durée de l'animation de frappe (passe ou tir)
const DUREE_CHARGE_TIR := 0.5  # temps pour charger un tir à fond en gardant C enfoncé
const FORCE_TIR_MIN := 0.6  # un tir non chargé part à 60 % de la puissance maximale
const DUREE_PLONGEON := 0.45  # durée de l'animation de plongeon du gardien (sur un arrêt)
const ART := 2.0  # 1 pixel d'art = 2 pixels du monde

# Sprites d'agy, chargés une seule fois pour tous les joueurs (variable « static » = partagée).
# Clé "joueur" ou "gardien" → Dictionary (vide si les fichiers n'existent pas encore).
static var _sprites := {}

# Signal émis à chaque tir (main.gd s'y connecte pour les statistiques du match).
# cadre = true si le ballon part entre les poteaux du but adverse.
signal a_tire(joueur: Joueur, cadre: bool)

# Variables réglables dans l'Inspecteur de Godot, pour chaque joueur.
@export var couleur_maillot := Color("d23c3c")
@export var couleur_short := Color.WHITE
@export var couleur_peau := Color("8d5524")
@export var est_controle := false  # true = ce joueur obéit au clavier
@export_range(1, 99) var stat_vitesse := 70
@export_range(1, 99) var stat_tir := 70
@export_range(1, 99) var stat_passe := 70
@export_range(1, 99) var stat_defense := 70
@export_range(1, 99) var stat_gardien := 20

var prenom := ""
var nom := ""
var numero := 0
var equipe := 0  # 0 = équipe de l'humain (à gauche en 1re mi-temps), 1 = l'autre équipe
var sens := 1.0  # sens d'attaque : +1 vers la droite, -1 vers la gauche
var poste := "ALA"  # GB, FIX, ALA ou PIV (voir data/README.md)
var orientation := Vector2.RIGHT  # direction dans laquelle le joueur regarde
var ballon: Ballon  # le ballon du match, retrouvé grâce à son groupe
var position_base := Vector2.ZERO  # place dans la formation (donnée par main.gd)
var temps_reflexion := randf() * IA.TEMPS_REFLEXION  # minuteur des décisions de l'IA
var delai_tacle := 0.0
var glissade := 0.0  # temps restant de la glissade en cours
var au_sol := 0.0  # temps restant au sol après une glissade (on ne bouge pas)
var variante_corps := randi() % 3  # 0, 1 ou 2 : teinte de peau et coiffure (joueur_corps_1 à 3)
var temps_anim := 0.0  # horloge des animations
var frappe := 0.0  # temps restant de l'animation de frappe
var charge_tir := -1.0  # 0 à 1 pendant qu'on charge un tir (C enfoncé), -1 sinon
var plongeon := 0.0  # temps restant de l'animation de plongeon (gardien)
var cote_plongeon := 1.0  # +1 = plongeon vers la droite de l'écran, -1 = vers la gauche


func _ready() -> void:
	ballon = get_tree().get_first_node_in_group("ballon")


# Appelée à chaque pas de physique (60 fois par seconde). delta = durée du pas en secondes.
func _physics_process(delta: float) -> void:
	temps_anim += delta
	frappe = maxf(frappe - delta, 0.0)
	plongeon = maxf(plongeon - delta, 0.0)
	if glissade > 0.0 or au_sol > 0.0:
		_glisser(delta)
		return
	if est_controle and not a_le_ballon() and Input.is_action_just_pressed("passer"):
		# X sans le ballon : tacle glissé droit devant.
		glissade = DUREE_GLISSADE
		velocity = orientation * vitesse_max() * ELAN_GLISSADE
		return

	var direction := Vector2.ZERO
	if est_controle:
		# Vecteur de longueur 0 à 1 selon les flèches enfoncées (diagonales comprises).
		direction = Input.get_vector("gauche", "droite", "haut", "bas")
	else:
		direction = IA.direction(self, delta)

	if direction != Vector2.ZERO:
		orientation = direction.normalized()
		# On rapproche la vitesse actuelle de la vitesse voulue, sans à-coup.
		velocity = velocity.move_toward(direction * vitesse_max(), ACCELERATION * delta)
	else:
		velocity = velocity.move_toward(Vector2.ZERO, FREINAGE * delta)
		# À l'arrêt, un joueur de l'IA regarde le ballon (utile pour recevoir une passe).
		if not est_controle and not a_le_ballon() and position.distance_to(ballon.position) > 1.0:
			orientation = (ballon.position - position).normalized()

	# Déplace le joueur selon velocity et le fait glisser le long des murs.
	move_and_slide()
	queue_redraw()  # redemande un appel à _draw() pour mettre le dessin à jour

	# is_action_just_pressed : vrai seulement au moment où la touche est enfoncée ;
	# is_action_pressed : vrai tant qu'elle reste enfoncée.
	if est_controle and a_le_ballon():
		if Input.is_action_just_pressed("tirer"):
			charge_tir = 0.0  # on commence à charger le tir
		elif charge_tir >= 0.0:
			charge_tir = minf(charge_tir + delta / DUREE_CHARGE_TIR, 1.0)
			# Le tir part quand on relâche C, ou tout seul quand la jauge est pleine.
			if not Input.is_action_pressed("tirer") or charge_tir >= 1.0:
				tirer(lerpf(FORCE_TIR_MIN, 1.0, charge_tir))
		elif Input.is_action_just_pressed("passer"):
			passer()
	else:
		charge_tir = -1.0  # ballon perdu : le tir en préparation est annulé

	_tenter_tacle(delta)


# Vitesse de pointe selon la stat : 1 → 141 px/s (5 m/s), 99 → 279 px/s (10 m/s).
func vitesse_max() -> float:
	var vitesse := 140.0 + 1.4 * stat_vitesse
	if a_le_ballon():
		vitesse *= RALENTI_AVEC_BALLON
	return vitesse


func a_le_ballon() -> bool:
	return ballon != null and ballon.porteur == self


# +1 si le joueur attaque vers la droite, -1 vers la gauche (main.gd l'inverse à la mi-temps).
func sens_attaque() -> float:
	return sens


# Près du porteur adverse, on tente de lui prendre le ballon (automatique, pour tout le monde).
func _tenter_tacle(delta: float) -> void:
	delai_tacle -= delta
	var porteur := _porteur_taclable(DISTANCE_TACLE)
	if porteur == null or delai_tacle > 0.0:
		return
	delai_tacle = DELAI_ENTRE_TACLES
	_tacler(porteur, 0.0)


# Porteur adverse à moins de « portee » qu'on a le droit de tacler, sinon null
# (pas le gardien qui a le ballon en main, ni un joueur qui vient de le recevoir).
func _porteur_taclable(portee: float) -> Joueur:
	var porteur := ballon.porteur
	if porteur == null or porteur.equipe == equipe or porteur.poste == "GB":
		return null
	if ballon.temps_depuis_prise < PROTECTION_APRES_PRISE:
		return null
	if position.distance_to(porteur.position) > portee:
		return null
	return porteur


# Chance de réussite : 25 % de base (+ bonus), + 1 % tous les 3 points de défense au-dessus
# de la vitesse du porteur (entre 5 et 70 %, 95 % au plus avec le bonus).
func _tacler(porteur: Joueur, bonus: float) -> void:
	var chance := clampf(0.25 + bonus + (stat_defense - porteur.stat_vitesse) / 300.0, 0.05, 0.7 + bonus)
	if randf() < chance:
		ballon.changer_porteur(self)
		porteur.delai_tacle = DELAI_ENTRE_TACLES  # le joueur taclé ne peut pas retacler tout de suite


# Pendant la glissade : on file sur l'élan et on prend le ballon si on atteint le porteur.
# Ensuite on reste au sol un instant (le prix d'une glissade ratée).
func _glisser(delta: float) -> void:
	if glissade > 0.0:
		glissade -= delta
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


# Tir dans la direction où regarde le joueur.
# force : de FORCE_TIR_MIN à 1 (tir chargé à fond ; l'IA tire toujours à fond).
func tirer(force: float = 1.0) -> void:
	charge_tir = -1.0
	# Puissance maximale selon la stat : 1 → 454 px/s (16 m/s), 99 → 846 px/s (30 m/s).
	var puissance := (450.0 + 4.0 * stat_tir) * force
	# Imprécision : petit écart d'angle au hasard, de 12° (stat 1) à 2° (stat 99).
	var ecart_max := deg_to_rad(lerpf(12.0, 2.0, stat_tir / 99.0))
	var direction := orientation.rotated(randf_range(-ecart_max, ecart_max))
	frappe = DUREE_FRAPPE
	Sons.jouer("tir", 0.0)
	if poste != "GB":  # un dégagement du gardien ne compte pas comme un tir
		a_tire.emit(self, _tir_cadre(ballon.position, direction))
	ballon.frapper(direction, puissance)


# Vrai si un ballon parti de « depart » dans « direction » franchit la ligne de but adverse
# entre les poteaux (sans tenir compte des rebonds ni du gardien).
func _tir_cadre(depart: Vector2, direction: Vector2) -> bool:
	if direction.x * sens <= 0.0:
		return false  # le tir ne part pas vers le but adverse
	var x_but := sens * Terrain.DEMI_LONGUEUR
	if (x_but - depart.x) * sens <= 0.0:
		return false  # le ballon est déjà derrière la ligne
	var y_arrivee := depart.y + direction.y * (x_but - depart.x) / direction.x
	return absf(y_arrivee) < Terrain.LARGEUR_BUT / 2.0


# Animation de plongeon du gardien vers l'endroit où il a capté le ballon (simple dessin).
func plonger(vers: Vector2) -> void:
	plongeon = DUREE_PLONGEON
	cote_plongeon = 1.0 if vers.x >= position.x else -1.0
	queue_redraw()


# Passe vers « receveur » s'il est donné (IA), sinon vers le coéquipier visé avec l'orientation
# (humain), ou dans le vide si personne n'est dans la bonne direction.
func passer(receveur: Joueur = null) -> void:
	if receveur == null:
		receveur = _choisir_receveur()
	var direction := orientation
	var distance := DISTANCE_PASSE_DANS_LE_VIDE
	if receveur != null:
		direction = receveur.position - ballon.position
		distance = direction.length()
	# Avec notre frottement, le ballon perd FROTTEMENT px/s par pixel parcouru :
	# on le lance juste assez fort pour qu'il arrive à VITESSE_ARRIVEE_PASSE.
	var vitesse := minf(distance * Ballon.FROTTEMENT + VITESSE_ARRIVEE_PASSE, VITESSE_MAX_PASSE)
	# Imprécision : de 8° (stat 1) à 1° (stat 99).
	var ecart_max := deg_to_rad(lerpf(8.0, 1.0, stat_passe / 99.0))
	frappe = DUREE_FRAPPE
	Sons.jouer("passe", -6.0)
	ballon.frapper(direction.rotated(randf_range(-ecart_max, ecart_max)), vitesse)


# Coéquipier le mieux placé dans la direction où l'on regarde : petit angle d'abord, puis proche.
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
		var score := angle + vers.length() / 400.0  # 400 px de plus « coûtent » 1 radian (57°)
		if score < meilleur_score:
			meilleur_score = score
			meilleur = joueur
	return meilleur


# Dessin du joueur, pieds en (0, 0) : ombre, repère de contrôle, puis le corps.
func _draw() -> void:
	draw_texture_rect(TEXTURE_OMBRE, Rect2(-16, -6, 32, 12), false)
	# Repère de contrôle : un triangle blanc sous les pieds, comme dans les jeux rétro
	if est_controle:
		draw_colored_polygon(PackedVector2Array([Vector2(0, 8), Vector2(-6, 17), Vector2(6, 17)]), Color.BLACK)
		draw_colored_polygon(PackedVector2Array([Vector2(0, 10), Vector2(-4, 16), Vector2(4, 16)]), Color.WHITE)
	var sprites := _sprites_du_poste()
	if sprites.is_empty():
		_dessiner_silhouette()
	else:
		_dessiner_sprite(sprites)
	if charge_tir >= 0.0:
		_dessiner_jauge_tir()


# Jauge au-dessus de la tête pendant qu'on charge un tir : du jaune (faible) au rouge (à fond).
func _dessiner_jauge_tir() -> void:
	draw_rect(Rect2(-14, -58, 28, 6), Color.BLACK)
	draw_rect(Rect2(-13, -57, 26 * charge_tir, 4), Color("f2c230").lerp(Color("e63a2e"), charge_tir))


# Charge (une seule fois) les calques « prefixe »_corps_1..3, _maillot et _short.
# Renvoie un Dictionary vide si un fichier manque.
func _sprites_du_poste() -> Dictionary:
	var prefixe := "gardien" if poste == "GB" else "joueur"
	if not _sprites.has(prefixe):
		var dossier := "res://assets/sprites/" + prefixe
		var noms := [dossier + "_corps_1.png", dossier + "_corps_2.png", dossier + "_corps_3.png",
				dossier + "_maillot.png", dossier + "_short.png"]
		var textures := []
		for chemin in noms:
			var texture: Texture2D = load(chemin) as Texture2D if ResourceLoader.exists(chemin) else null
			if texture == null:
				_sprites[prefixe] = {}
				return {}
			textures.append(texture)
		# Taille d'une case et point d'appui (pieds) dans la case : voir docs/direction_visuelle.md.
		var gardien := prefixe == "gardien"
		_sprites[prefixe] = {
			"corps": textures.slice(0, 3),
			"maillot": textures[3],
			"short": textures[4],
			"taille": 32.0 if gardien else 24.0,
			"appui": Vector2(16, 29) if gardien else Vector2(12, 22),
		}
	return _sprites[prefixe]


# Dessine la bonne case de la planche : ligne = animation × vue, colonne = image de l'animation.
# Les calques maillot et short sont en gris clair : « modulate » les teinte à la couleur d'équipe.
func _dessiner_sprite(sprites: Dictionary) -> void:
	# Vue : 0 = face (regarde vers le bas), 1 = dos, 2 = profil droit (retourné pour la gauche).
	var vue := 2
	if absf(orientation.y) > absf(orientation.x):
		vue = 0 if orientation.y > 0.0 else 1
	var ligne := vue  # repos
	var colonne := int(temps_anim * 3.0) % 2
	var couche := glissade > 0.0 or au_sol > 0.0
	var orientation_dessin_x := orientation.x
	if couche:
		vue = 2
		ligne = 5  # course de profil, une seule image, dessinée couchée
		colonne = 1
	elif plongeon > 0.0 and poste == "GB":
		# Ligne 9 de la planche du gardien : plongeon vers la droite (retourné pour la gauche).
		vue = 2
		orientation_dessin_x = cote_plongeon
		ligne = 9
		colonne = mini(int((1.0 - plongeon / DUREE_PLONGEON) * 3.0), 2)
	elif frappe > 0.0:
		ligne = 6 + vue
		colonne = mini(int((1.0 - frappe / DUREE_FRAPPE) * 3.0), 2)
	elif velocity.length() > 30.0:
		ligne = 3 + vue
		colonne = int(temps_anim * 10.0) % 4
	var cote := -1.0 if orientation_dessin_x < 0.0 else 1.0
	if couche:
		# Tacle glissé : retourné selon le côté puis couché, les pieds vers l'avant.
		draw_set_transform(Vector2(0, -2), -cote * PI / 2, Vector2(cote, 1))
	elif vue == 2 and cote < 0.0:
		# Profil gauche = profil droit retourné (échelle -1 en x).
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(-1, 1))
	var taille: float = sprites["taille"]
	var case := Rect2(colonne * taille, ligne * taille, taille, taille)
	var cible := Rect2(-sprites["appui"] * ART, Vector2(taille, taille) * ART)
	draw_texture_rect_region(sprites["corps"][variante_corps], cible, case)
	draw_texture_rect_region(sprites["maillot"], cible, case, couleur_maillot)
	draw_texture_rect_region(sprites["short"], cible, case, couleur_short)
	draw_set_transform(Vector2.ZERO)  # on remet le repère normal


# Silhouette de secours en formes simples (si les sprites d'agy manquent).
func _dessiner_silhouette() -> void:
	if glissade > 0.0 or au_sol > 0.0:
		# Tacle glissé : tout le corps est dessiné couché (draw_set_transform fait pivoter
		# les dessins qui suivent autour des pieds), les pieds vers l'avant.
		var cote := 1.0 if orientation.x >= 0.0 else -1.0
		draw_set_transform(Vector2(0, -2), -cote * PI / 2)
	# Jambes et chaussures
	draw_rect(Rect2(-5, -10, 4, 9), couleur_peau)
	draw_rect(Rect2(1, -10, 4, 9), couleur_peau)
	draw_rect(Rect2(-6, -2, 5, 2), COULEUR_CHAUSSURES)
	draw_rect(Rect2(1, -2, 5, 2), COULEUR_CHAUSSURES)
	# Short, maillot et bras
	draw_rect(Rect2(-6, -16, 12, 7), couleur_short)
	draw_rect(Rect2(-7, -28, 14, 13), couleur_maillot)
	draw_rect(Rect2(-10, -27, 3, 9), couleur_peau)
	draw_rect(Rect2(7, -27, 3, 9), couleur_peau)
	# Tête : vue de dos (on regarde vers le haut de l'écran), on ne voit que les cheveux
	if orientation.y < -0.5:
		draw_circle(Vector2(0, -33), 6, COULEUR_CHEVEUX)
	else:
		draw_circle(Vector2(0, -33), 6, couleur_peau)
		draw_rect(Rect2(-6, -39, 12, 3), COULEUR_CHEVEUX)
	# Petit point blanc au sol qui montre où le joueur regarde
	draw_circle(orientation * 14, 2, Color.WHITE)
	draw_set_transform(Vector2.ZERO)  # on remet le repère normal


# Remet le joueur à sa place dans la formation, à l'arrêt, tourné vers le but adverse.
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
	queue_redraw()  # le jeu est figé pendant la pause : on redessine la nouvelle pose nous-mêmes
