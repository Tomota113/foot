extends Node2D
class_name Main
# Scène principale = le match : crée les deux équipes, gère le joueur contrôlé au clavier,
# le chrono, le score, les coups d'envoi, la mi-temps et la fin du match.
# Arbre : Camera2D, Terrain, Objets (tri par profondeur) → Joueurs (les 10, créés ici) et Ballon, Hud.

const SCENE_JOUEUR := preload("res://scenes/joueur.tscn")
const EQUIPE_HUMAINE := 0  # l'humain joue l'équipe de gauche

# Losange 1-2-1 + gardien, pour une équipe qui attaque vers la droite, en mètres (centre = (0, 0)).
# L'équipe qui attaque vers la gauche prend les mêmes places avec x inversé.
const FORMATION := [
	{"poste": "GB", "place": Vector2(-19.0, 0.0)},
	{"poste": "FIX", "place": Vector2(-12.0, 0.0)},
	{"poste": "ALA", "place": Vector2(-7.0, -6.0)},
	{"poste": "ALA", "place": Vector2(-7.0, 6.0)},
	{"poste": "PIV", "place": Vector2(-3.5, 0.0)},
]
const CHEMIN_LIGUE := "res://data/ligue_zemoria.json"
# Couleurs de secours si la ligue ne se charge pas. Gardiens : couleurs vives, on prend pour
# chaque gardien la première assez différente des deux équipes.
const COULEURS_MAILLOTS := [Color("c8102e"), Color("0047ab")]
const COULEURS_SHORTS := [Color("ffffff"), Color("ffd700")]
const COULEURS_GARDIENS := [Color("39d98a"), Color("f2c230"), Color("ff4fa3"), Color("8a4fff"), Color("15151a")]
# Maillots de secours si aucune couleur du club n'est assez visible (ex. NKO contre MAR).
const COULEURS_SECOURS := [Color("d62828"), Color("1d4ed8"), Color("f2c230"), Color("15151a"), Color("ffffff")]
const COULEUR_PELOUSE := Color("4f9a3a")
const ECART_COULEUR_MIN := 0.45  # en dessous, deux couleurs se confondent à l'écran
# Difficulté choisie dans le menu (Partie.difficulte) : points ajoutés aux stats de l'équipe de
# l'IA quand un humain joue (facile, normal, difficile).
const BONUS_DIFFICULTE := [-15, 0, 10]
const COULEURS_PEAU := [Color("8d5524"), Color("5c3a1e"), Color("c68642"), Color("3d2314"), Color("a0662f")]

# Déroulement du match. Un « enum » donne des noms à des nombres : Etat.JEU vaut 1, etc.
enum Etat { ENGAGEMENT, JEU, BUT, MI_TEMPS, FIN }
const DUREE_MI_TEMPS := 180.0  # secondes de jeu par mi-temps (2 × 3 min)
const PAUSE_ENGAGEMENT := 1.0  # tout est figé un instant avant le coup d'envoi
const PAUSE_BUT := 2.5
const PAUSE_MI_TEMPS := 3.0
const DUREE_SECOUSSE := 0.5  # secousse de la caméra après un but (secondes)
const ZOOM_CAMERA := 0.5
const MAX_LIGNES_BUTEURS := 4  # lignes de buteurs dans le tableau de fin de match

# @onready : la variable est remplie juste avant _ready(), quand les nœuds enfants existent.
@onready var ballon: Ballon = $Objets/Ballon
@onready var objets: Node2D = $Objets
@onready var conteneur_joueurs: Node2D = $Objets/Joueurs
@onready var hud: Hud = $Hud
@onready var ambiance: AudioStreamPlayer = $Ambiance
@onready var camera: Camera2D = $Camera2D

# false = mode « regarder » : les deux équipes sont jouées par l'IA.
@export var humain_joue := true

var joueur_controle: Joueur = null
var etat := Etat.ENGAGEMENT
var minuteur := 0.0  # temps restant de la pause en cours (engagement, but, mi-temps)
var periode := 1  # 1re ou 2e mi-temps
var temps_restant := DUREE_MI_TEMPS  # le chrono s'arrête pendant les pauses, comme en futsal
var score := [0, 0]
var secousse := 0.0  # temps restant de la secousse de la caméra
var en_pause := false  # Échap pendant le match : tout est figé
var message_avant_pause := ["", ""]
var equipe_au_ballon_avant := -1  # pour repérer le moment où l'adversaire récupère le ballon
var noms_equipes := ["ROU", "BLE"]  # abréviations, remplacées par celles de la ligue
# Statistiques du match, une case par équipe.
var tirs := [0, 0]
var tirs_cadres := [0, 0]
var possession := [0.0, 0.0]  # secondes passées avec le ballon
var buteurs := [[], []]  # par équipe : [nom, minutes] (c.s.c. = contre son camp)
var maillots := COULEURS_MAILLOTS.duplicate()
var shorts := COULEURS_SHORTS.duplicate()


func _ready() -> void:
	# Les deux clubs choisis dans le menu, sinon (scène lancée seule) deux clubs au hasard.
	# L'humain joue toujours le club de gauche (equipe 0).
	var donnees_equipes := [{}, {}]
	if not Partie.clubs.is_empty():
		donnees_equipes = Partie.clubs
		humain_joue = humain_joue and Partie.humain_joue
	else:
		var ligue := Ligue.charger(CHEMIN_LIGUE)
		if not ligue.is_empty():
			var equipes: Array = ligue["equipes"].duplicate()
			equipes.shuffle()
			donnees_equipes = [equipes[0], equipes[1]]
	if not donnees_equipes[0].is_empty():
		_choisir_couleurs(donnees_equipes)
	for equipe in 2:
		_creer_equipe(equipe, donnees_equipes[equipe])
	hud.regler_equipes(noms_equipes, maillots)
	hud.afficher_score(score)
	hud.afficher_chrono(periode, temps_restant)
	_preparer_engagement(0)
	hud.afficher_message("COUP D'ENVOI")
	# Murmure de la foule en continu : on relance le son dès qu'il se termine (signal « finished »).
	ambiance.finished.connect(ambiance.play)
	ambiance.play()


# Maillot = couleur principale du club, short = secondaire. Si la principale se confond avec
# la pelouse ou avec le maillot adverse, on essaie la secondaire, puis une couleur de secours.
func _choisir_couleurs(donnees_equipes: Array) -> void:
	for equipe in 2:
		var club: Dictionary = donnees_equipes[equipe]
		noms_equipes[equipe] = club["abreviation"]
		var principale := Color(club["couleurs"]["principale"])
		var secondaire := Color(club["couleurs"]["secondaire"])
		var interdites := [COULEUR_PELOUSE]
		if equipe == 1:
			interdites.append(maillots[0])
		maillots[equipe] = _premiere_couleur_libre([principale, secondaire] + COULEURS_SECOURS, interdites)
		shorts[equipe] = principale if maillots[equipe] == secondaire else secondaire


# Écart entre deux couleurs (distance entre leurs composantes rouge, vert, bleu).
func _ecart(a: Color, b: Color) -> float:
	return Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length()


# Première couleur de « candidates » assez différente de toutes les couleurs « interdites ».
func _premiere_couleur_libre(candidates: Array, interdites: Array) -> Color:
	for couleur: Color in candidates:
		var libre := true
		for autre: Color in interdites:
			if _ecart(couleur, autre) < ECART_COULEUR_MIN:
				libre = false
		if libre:
			return couleur
	return candidates[0]


# « club » : les données JSON de l'équipe (vide = joueurs par défaut, stats à 70).
func _creer_equipe(equipe: int, club: Dictionary) -> void:
	var postes := []
	for case in FORMATION:
		postes.append(case["poste"])
	var fiches := Ligue.titulaires(club, postes) if not club.is_empty() else []
	for i in FORMATION.size():
		var case: Dictionary = FORMATION[i]
		# instantiate() crée une copie de la scène joueur.tscn, qu'on règle puis qu'on ajoute à l'arbre.
		var joueur: Joueur = SCENE_JOUEUR.instantiate()
		joueur.equipe = equipe
		joueur.poste = case["poste"]
		joueur.sens = 1.0 if equipe == 0 else -1.0
		var place: Vector2 = case["place"] * Terrain.PX_PAR_METRE
		place.x *= joueur.sens  # l'équipe de droite prend les places en miroir
		joueur.position_base = place
		if not fiches.is_empty():
			_appliquer_fiche(joueur, fiches[i])
		elif joueur.poste == "GB":
			joueur.stat_gardien = 75
		if humain_joue and equipe != EQUIPE_HUMAINE:
			_ajuster_difficulte(joueur, BONUS_DIFFICULTE[Partie.difficulte])
		if joueur.poste == "GB":
			# Gardien : une couleur différente des deux équipes et de l'autre gardien.
			var prises := maillots.duplicate()
			if equipe == 1:
				prises.append(_joueur_au_poste(0, "GB").couleur_maillot)
			joueur.couleur_maillot = _premiere_couleur_libre(COULEURS_GARDIENS, prises)
			joueur.couleur_short = Color("15151a")
		else:
			joueur.couleur_maillot = maillots[equipe]
			joueur.couleur_short = shorts[equipe]
		joueur.couleur_peau = COULEURS_PEAU[(i + equipe * 2) % COULEURS_PEAU.size()]
		# connect() : à chaque émission du signal a_tire de ce joueur, _sur_tir sera appelée.
		joueur.a_tire.connect(_sur_tir)
		conteneur_joueurs.add_child(joueur)


# _process est appelée à chaque image affichée : parfait pour un effet visuel comme la secousse.
# La caméra zoome un peu en même temps, pour que la secousse ne montre jamais le bord du décor.
func _process(delta: float) -> void:
	if en_pause or secousse <= 0.0:
		return
	secousse = maxf(secousse - delta, 0.0)
	var force := secousse / DUREE_SECOUSSE  # de 1 à 0 : la secousse s'éteint peu à peu
	camera.zoom = Vector2.ONE * ZOOM_CAMERA * (1.0 + 0.03 * force)
	camera.offset = Vector2(randf_range(-5, 5), randf_range(-4, 4)) * force


func _physics_process(delta: float) -> void:
	if en_pause:
		return  # rien n'avance, pas même le chrono
	_alterner_ordre_des_equipes()
	match etat:
		Etat.JEU:
			temps_restant -= delta
			hud.afficher_chrono(periode, maxf(temps_restant, 0.0))
			if ballon.porteur != null:
				possession[ballon.porteur.equipe] += delta
			if ballon.est_dans_un_but():
				_but()
			elif temps_restant <= 0.0:
				_fin_de_periode()
			elif humain_joue:
				_gerer_controle()
		Etat.ENGAGEMENT, Etat.BUT, Etat.MI_TEMPS:
			minuteur -= delta
			if minuteur <= 0.0:
				_fin_de_pause()
		Etat.FIN:
			# ui_accept = Entrée ou Espace (action fournie par Godot). Espace sert aussi à changer de
			# joueur : on l'ignore ici pour ne pas relancer par erreur. Recharger la scène = revanche.
			if Input.is_action_just_pressed("ui_accept") and not Input.is_action_just_pressed("changer_joueur"):
				get_tree().reload_current_scene()
			elif Input.is_action_just_pressed("ui_cancel"):  # Échap
				_aller_au_menu()


# Recopie la fiche JSON d'un joueur (nom, numéro, stats 1-99) dans le Joueur.
func _appliquer_fiche(joueur: Joueur, fiche: Dictionary) -> void:
	joueur.prenom = str(fiche["prenom"])
	joueur.nom = str(fiche["nom"])
	joueur.numero = int(fiche["numero"])
	var stats: Dictionary = fiche["stats"]
	# clampi garde la stat entre 1 et 99 même si le fichier contient une valeur hors limites.
	joueur.stat_vitesse = clampi(int(stats["vitesse"]), 1, 99)
	joueur.stat_passe = clampi(int(stats["passe"]), 1, 99)
	joueur.stat_tir = clampi(int(stats["tir"]), 1, 99)
	joueur.stat_defense = clampi(int(stats["defense"]), 1, 99)
	joueur.stat_gardien = clampi(int(stats["gardien"]), 1, 99)


# Ajoute « bonus » à toutes les stats d'un joueur de l'IA, en restant entre 1 et 99.
func _ajuster_difficulte(joueur: Joueur, bonus: int) -> void:
	joueur.stat_vitesse = clampi(joueur.stat_vitesse + bonus, 1, 99)
	joueur.stat_passe = clampi(joueur.stat_passe + bonus, 1, 99)
	joueur.stat_tir = clampi(joueur.stat_tir + bonus, 1, 99)
	joueur.stat_defense = clampi(joueur.stat_defense + bonus, 1, 99)
	joueur.stat_gardien = clampi(joueur.stat_gardien + bonus, 1, 99)


# Tout le monde à sa place, ballon au centre, et le pivot de « equipe » prêt à engager.
func _preparer_engagement(equipe: int) -> void:
	for joueur: Joueur in conteneur_joueurs.get_children():
		joueur.replacer()
	ballon.replacer(Vector2.ZERO)
	var pivot := _joueur_au_poste(equipe, "PIV")
	pivot.position = Vector2(-pivot.sens * (Joueur.RAYON + Ballon.RAYON + 3.0), 0)
	ballon.changer_porteur(pivot)
	if humain_joue:
		_controler(_joueur_le_plus_proche_du_ballon(null))
	_changer_etat(Etat.ENGAGEMENT, PAUSE_ENGAGEMENT)


func _but() -> void:
	# Le ballon est dans le but de droite (x > 0) : l'équipe qui attaque vers la droite a marqué.
	var sens_du_but := signf(ballon.position.x)
	var marqueur := 0 if _joueur_au_poste(0, "PIV").sens == sens_du_but else 1
	score[marqueur] += 1
	hud.afficher_score(score)
	Sons.jouer("but")
	Sons.jouer("foule_but")
	secousse = DUREE_SECOUSSE
	# Buteur = dernier joueur à avoir touché le ballon ; s'il est de l'autre équipe : contre son camp.
	var buteur := ballon.dernier_joueur()
	var nom_buteur: String = noms_equipes[marqueur]
	if buteur != null:
		nom_buteur = buteur.nom if buteur.nom != "" else buteur.poste
		if buteur.equipe != marqueur:
			nom_buteur += " (c.s.c.)"
	_noter_but(marqueur, nom_buteur)
	hud.afficher_message("BUT !", "%s   ·   %s  %d - %d  %s" \
			% [nom_buteur, noms_equipes[0], score[0], score[1], noms_equipes[1]])
	_changer_etat(Etat.BUT, PAUSE_BUT)


func _fin_de_periode() -> void:
	if periode == 1:
		hud.afficher_message("MI-TEMPS", "On change de côté")
		Sons.siffler(1)
		_changer_etat(Etat.MI_TEMPS, PAUSE_MI_TEMPS)
	else:
		var resultat := "MATCH NUL"
		if score[0] != score[1]:
			resultat = "VICTOIRE " + noms_equipes[0 if score[0] > score[1] else 1]
		hud.afficher_message("FIN DU MATCH", "%s  %d - %d  %s   ·   %s   ·   Entrée : revanche   ·   Échap : menu" \
				% [noms_equipes[0], score[0], score[1], noms_equipes[1], resultat])
		hud.afficher_stats(_lignes_stats())
		Sons.siffler(3)
		_changer_etat(Etat.FIN, 0.0)


func _fin_de_pause() -> void:
	match etat:
		Etat.ENGAGEMENT:
			hud.afficher_message("")
			Sons.jouer("sifflet_court", -3.0)
			_changer_etat(Etat.JEU, 0.0)
		Etat.BUT:
			hud.afficher_message("")
			if temps_restant <= 0.0:
				_fin_de_periode()  # but sur le gong : pas d'engagement
			else:
				# L'équipe qui a encaissé engage.
				var a_encaisse := 1 if signf(ballon.position.x) == _joueur_au_poste(0, "PIV").sens else 0
				_preparer_engagement(a_encaisse)
		Etat.MI_TEMPS:
			# Changement de côté : chaque joueur attaque dans l'autre sens, formation en miroir.
			for joueur: Joueur in conteneur_joueurs.get_children():
				joueur.sens = -joueur.sens
				joueur.position_base.x = -joueur.position_base.x
			periode = 2
			temps_restant = DUREE_MI_TEMPS
			hud.afficher_chrono(periode, temps_restant)
			hud.afficher_message("")
			_preparer_engagement(1)


# Ajoute la minute au buteur s'il a déjà marqué (« Mohlomi 1' 4' »), sinon une nouvelle ligne.
# buteurs[equipe] = liste de [nom, texte des minutes].
func _noter_but(equipe: int, nom_buteur: String) -> void:
	for ligne in buteurs[equipe]:
		if ligne[0] == nom_buteur:
			ligne[1] += " %d'" % _minute()
			return
	buteurs[equipe].append([nom_buteur, "%d'" % _minute()])


# Appelée par le signal a_tire de chaque joueur.
func _sur_tir(joueur: Joueur, cadre: bool) -> void:
	tirs[joueur.equipe] += 1
	if cadre:
		tirs_cadres[joueur.equipe] += 1


# Minute de jeu en cours, comptée depuis le coup d'envoi (1 à 3 en 1re mi-temps, 4 à 6 en 2e).
func _minute() -> int:
	var minutes_par_periode := int(DUREE_MI_TEMPS / 60.0)
	var ecoule := DUREE_MI_TEMPS - maxf(temps_restant, 0.0)
	return (periode - 1) * minutes_par_periode + mini(int(ecoule / 60.0) + 1, minutes_par_periode)


# Tableau de fin de match : [valeur équipe de gauche, intitulé, valeur équipe de droite].
func _lignes_stats() -> Array:
	var total := maxf(possession[0] + possession[1], 0.001)
	var pourcent_gauche := roundi(100.0 * possession[0] / total)
	var lignes := [
		[str(tirs[0]), "Tirs", str(tirs[1])],
		[str(tirs_cadres[0]), "Tirs cadrés", str(tirs_cadres[1])],
		["%d %%" % pourcent_gauche, "Possession", "%d %%" % (100 - pourcent_gauche)],
	]
	# Au plus MAX_LIGNES_BUTEURS lignes de buteurs, pour que le tableau tienne à l'écran.
	var nb_lignes := mini(maxi(buteurs[0].size(), buteurs[1].size()), MAX_LIGNES_BUTEURS)
	for i in nb_lignes:
		var trop := i == MAX_LIGNES_BUTEURS - 1  # dernière ligne permise : « … » s'il en reste
		lignes.append([
			_texte_buteur(0, i, trop),
			"Buts" if i == 0 else "",
			_texte_buteur(1, i, trop),
		])
	return lignes


func _texte_buteur(equipe: int, i: int, derniere_ligne: bool) -> String:
	var liste: Array = buteurs[equipe]
	if i >= liste.size():
		return ""
	if derniere_ligne and liste.size() > i + 1:
		return "..."
	return "%s %s" % liste[i]


# _unhandled_input reçoit les touches que l'interface n'a pas déjà utilisées.
# Échap met en pause ou reprend ; en pause, M ramène au menu. (Sur l'écran de fin, Échap = menu.)
func _unhandled_input(event: InputEvent) -> void:
	if etat == Etat.FIN:
		return
	if event.is_action_pressed("ui_cancel"):
		_basculer_pause()
	elif en_pause and event is InputEventKey and event.pressed and event.keycode == KEY_M:
		# keycode = la lettre écrite sur la touche (M est à une autre place en AZERTY et en QWERTY).
		_aller_au_menu()


func _basculer_pause() -> void:
	en_pause = not en_pause
	ambiance.stream_paused = en_pause
	Sons.mettre_en_pause(en_pause)
	if en_pause:
		message_avant_pause = [hud.texte_message, hud.texte_aide]
		objets.process_mode = Node.PROCESS_MODE_DISABLED
		_annuler_charges_tir()
		hud.afficher_message("PAUSE", "Échap : reprendre   ·   M : menu")
	else:
		hud.afficher_message(message_avant_pause[0], message_avant_pause[1])
		_changer_etat(etat, minuteur)  # remet les objets en marche si on était en plein jeu


# Les joueurs et le ballon ne bougent que pendant le jeu. process_mode DISABLED arrête les
# _physics_process du nœud Objets et de tous ses enfants (ils restent affichés).
func _changer_etat(nouvel_etat: Etat, duree: float) -> void:
	etat = nouvel_etat
	minuteur = duree
	objets.process_mode = Node.PROCESS_MODE_INHERIT if etat == Etat.JEU else Node.PROCESS_MODE_DISABLED
	if etat != Etat.JEU:
		_annuler_charges_tir()


# Jeu figé : un tir en cours de charge est annulé (sa jauge ne reste pas affichée, et il ne part
# pas tout seul à la reprise si on a relâché C entre-temps).
func _annuler_charges_tir() -> void:
	for joueur: Joueur in conteneur_joueurs.get_children():
		joueur.charge_tir = -1.0
		joueur.queue_redraw()


func _aller_au_menu() -> void:
	Sons.arreter_tout()
	get_tree().change_scene_to_file("res://scenes/menu.tscn")


func _gerer_controle() -> void:
	# Quand un coéquipier de champ reçoit le ballon, on prend automatiquement son contrôle.
	# (Le gardien reste à l'IA : il relance lui-même.)
	var porteur := ballon.porteur
	if porteur != null and porteur.equipe == EQUIPE_HUMAINE and porteur.poste != "GB" \
			and porteur != joueur_controle:
		_controler(porteur)
	# Quand l'adversaire récupère le ballon, on prend le défenseur le plus proche du ballon.
	var equipe_au_ballon := porteur.equipe if porteur != null else -1
	if equipe_au_ballon != EQUIPE_HUMAINE and equipe_au_ballon != -1 \
			and equipe_au_ballon != equipe_au_ballon_avant:
		_controler(_joueur_le_plus_proche_du_ballon(null))
	if equipe_au_ballon != -1:
		equipe_au_ballon_avant = equipe_au_ballon

	# Espace : on passe au joueur de champ le plus proche du ballon (autre que l'actuel).
	# Ignoré si on a le ballon : on garde le porteur.
	if Input.is_action_just_pressed("changer_joueur") and not joueur_controle.a_le_ballon():
		var suivant := _joueur_le_plus_proche_du_ballon(joueur_controle)
		if suivant != null:
			_controler(suivant)


func _joueur_au_poste(equipe: int, poste: String) -> Joueur:
	for joueur: Joueur in conteneur_joueurs.get_children():
		if joueur.equipe == equipe and joueur.poste == poste:
			return joueur
	return null


# Godot traite les nœuds l'un après l'autre : l'équipe traitée en second voit déjà les nouvelles
# positions de l'autre, ce qui l'avantage. On alterne donc l'équipe qui passe en premier à chaque
# image. process_physics_priority : plus petit = traité plus tôt (le ballon a 10 : toujours après).
func _alterner_ordre_des_equipes() -> void:
	var equipe_en_premier := Engine.get_physics_frames() % 2
	for joueur: Joueur in conteneur_joueurs.get_children():
		joueur.process_physics_priority = 1 if joueur.equipe == equipe_en_premier else 2


# Joueur de champ de l'équipe humaine le plus proche du ballon, sans compter « a_exclure ».
func _joueur_le_plus_proche_du_ballon(a_exclure: Joueur) -> Joueur:
	var meilleur: Joueur = null
	var distance_min := INF
	for joueur: Joueur in conteneur_joueurs.get_children():
		if joueur.equipe != EQUIPE_HUMAINE or joueur.poste == "GB" or joueur == a_exclure:
			continue
		var distance := joueur.position.distance_to(ballon.position)
		if distance < distance_min:
			distance_min = distance
			meilleur = joueur
	return meilleur


func _controler(joueur: Joueur) -> void:
	if joueur_controle != null:
		joueur_controle.est_controle = false
	joueur_controle = joueur
	joueur_controle.est_controle = true
	hud.afficher_joueur(joueur)
