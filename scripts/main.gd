extends Node2D
class_name Main
# Scène principale = le match style Blue Lock :
# - Caméra dynamique qui suit l'action + zoom d'impact + secousses
# - Hit-stop sur les Ego Shots et les buts
# - Jauge d'Égo et mode FLOW par équipe (touche F/E pour l'humain, auto pour l'IA rivale)

const SCENE_JOUEUR := preload("res://scenes/joueur.tscn")
const EQUIPE_HUMAINE := 0

const FORMATION := [
	{"poste": "GB", "place": Vector2(-19.0, 0.0)},
	{"poste": "FIX", "place": Vector2(-12.0, 0.0)},
	{"poste": "ALA", "place": Vector2(-7.0, -6.0)},
	{"poste": "ALA", "place": Vector2(-7.0, 6.0)},
	{"poste": "PIV", "place": Vector2(-3.5, 0.0)},
]
const CHEMIN_LIGUE := "res://data/ligue_zemoria.json"
const COULEURS_MAILLOTS := [Color("00a8ff"), Color("e62249")]
const COULEURS_SHORTS := [Color("081426"), Color("ffffff")]
const COULEURS_GARDIENS := [Color("f2c230"), Color("39d98a"), Color("ff4fa3"), Color("8a4fff"), Color("15151a")]
const COULEURS_SECOURS := [Color("00a8ff"), Color("e62249"), Color("f2c230"), Color("15151a"), Color("ffffff")]
const COULEUR_PELOUSE := Color("134736")
const ECART_COULEUR_MIN := 0.45
const BONUS_DIFFICULTE := [-15, 0, 10]
const COULEURS_PEAU := [Color("8d5524"), Color("5c3a1e"), Color("c68642"), Color("3d2314"), Color("a0662f")]

enum Etat { ENGAGEMENT, JEU, BUT, MI_TEMPS, FIN }
const DUREE_MI_TEMPS := 180.0
const PAUSE_ENGAGEMENT := 1.0
const PAUSE_BUT := 2.5
const PAUSE_MI_TEMPS := 3.0
const DUREE_SECOUSSE := 0.5
const ZOOM_BASE := 0.68
const ZOOM_ACTION := 0.78
const MAX_LIGNES_BUTEURS := 4

@onready var terrain: Terrain = $Terrain
@onready var ballon: Ballon = $Objets/Ballon
@onready var objets: Node2D = $Objets
@onready var conteneur_joueurs: Node2D = $Objets/Joueurs
@onready var hud: Hud = $Hud
@onready var ambiance: AudioStreamPlayer = $Ambiance
@onready var camera: Camera2D = $Camera2D

@export var humain_joue := true

var joueur_controle: Joueur = null
var etat := Etat.ENGAGEMENT
var minuteur := 0.0
var periode := 1
var temps_restant := DUREE_MI_TEMPS
var score: Array[int] = [0, 0]
var secousse := 0.0
var intensite_secousse := 1.0
var hit_stop := 0.0
var en_pause := false
var message_avant_pause: Array[String] = ["", ""]
var equipe_au_ballon_avant := -1
var noms_equipes: Array[String] = ["BL", "RIV"]
var tirs: Array[int] = [0, 0]
var tirs_cadres: Array[int] = [0, 0]
var possession: Array[float] = [0.0, 0.0]
var buteurs := [[], []]
var maillots := COULEURS_MAILLOTS.duplicate()
var shorts := COULEURS_SHORTS.duplicate()

# Égo / Flow par équipe
var ego: Array[float] = [35.0, 25.0]
var flow_actif: Array[float] = [0.0, 0.0]


func _ready() -> void:
	var donnees_equipes: Array = [{}, {}]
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

	ballon.arret_gardien.connect(_sur_arret_gardien)
	hud.regler_equipes(noms_equipes, maillots)
	hud.afficher_score(score)
	hud.afficher_chrono(periode, temps_restant)
	hud.afficher_ego(ego[EQUIPE_HUMAINE], false)
	_preparer_engagement(0)
	hud.afficher_message("LOCK OFF !!")
	ambiance.finished.connect(ambiance.play)
	ambiance.play()


func _choisir_couleurs(donnees_equipes: Array) -> void:
	for equipe in 2:
		var club: Dictionary = donnees_equipes[equipe]
		noms_equipes[equipe] = str(club["abreviation"])
		var principale := Color(club["couleurs"]["principale"])
		var secondaire := Color(club["couleurs"]["secondaire"])
		var interdites := [COULEUR_PELOUSE]
		if equipe == 1:
			interdites.append(maillots[0])
		maillots[equipe] = _premiere_couleur_libre([principale, secondaire] + COULEURS_SECOURS, interdites)
		shorts[equipe] = principale if maillots[equipe] == secondaire else secondaire


func _ecart(a: Color, b: Color) -> float:
	return Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length()


func _premiere_couleur_libre(candidates: Array, interdites: Array) -> Color:
	for couleur: Color in candidates:
		var libre := true
		for autre: Color in interdites:
			if _ecart(couleur, autre) < ECART_COULEUR_MIN:
				libre = false
		if libre:
			return couleur
	return candidates[0]


func _creer_equipe(equipe: int, club: Dictionary) -> void:
	var postes := []
	for case in FORMATION:
		postes.append(case["poste"])
	var fiches: Array = Ligue.titulaires(club, postes) if not club.is_empty() else []
	for i in FORMATION.size():
		var case: Dictionary = FORMATION[i]
		var joueur: Joueur = SCENE_JOUEUR.instantiate()
		joueur.equipe = equipe
		joueur.poste = case["poste"]
		joueur.sens = 1.0 if equipe == 0 else -1.0
		var place: Vector2 = case["place"] * Terrain.PX_PAR_METRE
		place.x *= joueur.sens
		joueur.position_base = place
		if not fiches.is_empty():
			_appliquer_fiche(joueur, fiches[i])
		elif joueur.poste == "GB":
			joueur.stat_gardien = 75
		if humain_joue and equipe != EQUIPE_HUMAINE:
			_ajuster_difficulte(joueur, BONUS_DIFFICULTE[Partie.difficulte])
		if joueur.poste == "GB":
			var prises := maillots.duplicate()
			if equipe == 1:
				var gb_gauche := _joueur_au_poste(0, "GB")
				if gb_gauche != null:
					prises.append(gb_gauche.couleur_maillot)
			joueur.couleur_maillot = _premiere_couleur_libre(COULEURS_GARDIENS, prises)
			joueur.couleur_short = Color("15151a")
		else:
			joueur.couleur_maillot = maillots[equipe]
			joueur.couleur_short = shorts[equipe]
		joueur.couleur_peau = COULEURS_PEAU[(i + equipe * 2) % COULEURS_PEAU.size()]
		joueur.a_tire.connect(_sur_tir)
		joueur.action_anime.connect(_sur_action_anime)
		joueur.ego_gagne.connect(_sur_ego_gagne)
		joueur.ego_tir_lance.connect(_sur_ego_tir)
		joueur.direct_shot_lance.connect(_sur_direct_shot)
		conteneur_joueurs.add_child(joueur)


func _process(delta: float) -> void:
	if en_pause:
		return

	# Hit-stop (court gel d'impact anime sur Ego Shot ou But)
	if hit_stop > 0.0:
		hit_stop = maxf(hit_stop - delta, 0.0)
		if hit_stop <= 0.0 and etat == Etat.JEU:
			objets.process_mode = Node.PROCESS_MODE_INHERIT

	# Suivi fluide de la caméra + zoom d'action + secousse (légèrement relevée pour cadrer les tribunes LED)
	var cible := Vector2(ballon.position.x * 0.55, ballon.position.y * 0.55 - 42.0)
	if ballon.porteur != null:
		cible += ballon.porteur.orientation * 36.0
	cible.x = clampf(cible.x, -170.0, 170.0)
	cible.y = clampf(cible.y, -155.0, 18.0)
	camera.position = camera.position.lerp(cible, minf(delta * 5.5, 1.0))

	var action_forte: bool = ballon.est_ego_shot or flow_actif[EQUIPE_HUMAINE] > 0.0 or etat == Etat.BUT
	var zoom_voulu := ZOOM_ACTION if action_forte else ZOOM_BASE
	var zoom_actuel := lerpf(camera.zoom.x, zoom_voulu, minf(delta * 4.5, 1.0))

	if secousse > 0.0:
		secousse = maxf(secousse - delta, 0.0)
		var force := (secousse / DUREE_SECOUSSE) * intensite_secousse
		camera.zoom = Vector2.ONE * (zoom_actuel + 0.03 * force)
		camera.offset = Vector2(randf_range(-6, 6), randf_range(-5, 5)) * force
	else:
		camera.zoom = Vector2.ONE * zoom_actuel
		camera.offset = Vector2.ZERO


func _physics_process(delta: float) -> void:
	if en_pause:
		return
	_alterner_ordre_des_equipes()
	match etat:
		Etat.JEU:
			if hit_stop > 0.0:
				return
			temps_restant -= delta
			hud.afficher_chrono(periode, maxf(temps_restant, 0.0))
			_maj_ego_et_flow(delta)
			if ballon.porteur != null:
				possession[ballon.porteur.equipe] += delta
			if ballon.est_dans_un_but():
				_but()
			elif temps_restant <= 0.0:
				_fin_de_periode()
			elif humain_joue:
				_gerer_controle()
			if joueur_controle != null:
				hud.afficher_dash(joueur_controle.ratio_dash())
		Etat.ENGAGEMENT, Etat.BUT, Etat.MI_TEMPS:
			minuteur -= delta
			if minuteur <= 0.0:
				_fin_de_pause()
		Etat.FIN:
			if Input.is_action_just_pressed("ui_accept") and not Input.is_action_just_pressed("changer_joueur"):
				get_tree().reload_current_scene()
			elif Input.is_action_just_pressed("ui_cancel"):
				_aller_au_menu()


func _maj_ego_et_flow(delta: float) -> void:
	# La jauge monte doucement en possession + actions, et se vide pendant Flow
	if ballon.porteur != null and flow_actif[ballon.porteur.equipe] <= 0.0:
		var eq := ballon.porteur.equipe
		ego[eq] = minf(ego[eq] + delta * 3.5, 100.0)

	for eq in 2:
		if flow_actif[eq] > 0.0:
			flow_actif[eq] = maxf(flow_actif[eq] - delta, 0.0)
			ego[eq] = (flow_actif[eq] / Joueur.DUREE_FLOW) * 100.0

	for joueur: Joueur in conteneur_joueurs.get_children():
		joueur.ego_disponible = ego[joueur.equipe] >= 100.0 and flow_actif[joueur.equipe] <= 0.0
		if joueur.demander_flow and joueur.ego_disponible:
			_activer_flow_equipe(joueur.equipe, joueur)

	if humain_joue and Input.is_action_just_pressed("flow") and ego[EQUIPE_HUMAINE] >= 100.0 and flow_actif[EQUIPE_HUMAINE] <= 0.0:
		if joueur_controle != null:
			_activer_flow_equipe(EQUIPE_HUMAINE, joueur_controle)

	hud.afficher_ego(ego[EQUIPE_HUMAINE], flow_actif[EQUIPE_HUMAINE] > 0.0)


func _activer_flow_equipe(eq: int, joueur: Joueur) -> void:
	flow_actif[eq] = Joueur.DUREE_FLOW
	ego[eq] = 100.0
	joueur.activer_flow(Joueur.DUREE_FLOW)
	var coul := Color("00f0ff") if eq == EQUIPE_HUMAINE else Color("ff2e63")
	var msg := "FLOW AWAKENED !!" if eq == EQUIPE_HUMAINE else "RIVAL FLOW !!"
	hud.afficher_callout(msg, coul)
	hud.flash_ecran(coul, 0.35)
	_declencher_secousse(0.28, 1.1)
	Sons.jouer("but", -8.0)


func _declencher_secousse(duree: float, intensite: float) -> void:
	secousse = maxf(secousse, duree)
	intensite_secousse = maxf(intensite_secousse, intensite)
	if secousse <= duree:
		intensite_secousse = intensite


func _sur_action_anime(texte: String, couleur: Color, _equipe_source: int) -> void:
	hud.afficher_callout(texte, couleur)


func _sur_ego_gagne(equipe_source: int, montant: float) -> void:
	if flow_actif[equipe_source] <= 0.0:
		ego[equipe_source] = minf(ego[equipe_source] + montant, 100.0)


func _sur_ego_tir(frappeur: Joueur) -> void:
	hit_stop = 0.06
	objets.process_mode = Node.PROCESS_MODE_DISABLED
	hud.flash_ecran(frappeur.couleur_aura(), 0.28)
	_declencher_secousse(0.30, 1.3)


func _sur_direct_shot(frappeur: Joueur) -> void:
	hit_stop = maxf(hit_stop, 0.04)
	objets.process_mode = Node.PROCESS_MODE_DISABLED
	hud.flash_ecran(frappeur.couleur_aura(), 0.20)
	_declencher_secousse(0.20, 0.9)


func _sur_arret_gardien(gardien: Joueur, etait_ego: bool) -> void:
	var txt := "FLOW SAVE !!" if etait_ego else "SUPER SAVE !"
	hud.afficher_callout(txt, gardien.couleur_aura())
	_sur_ego_gagne(gardien.equipe, 20.0 if etait_ego else 12.0)
	_declencher_secousse(0.22, 1.1 if etait_ego else 0.7)


func _appliquer_fiche(joueur: Joueur, fiche: Dictionary) -> void:
	joueur.prenom = str(fiche["prenom"])
	joueur.nom = str(fiche["nom"])
	joueur.numero = int(fiche["numero"])
	var stats: Dictionary = fiche["stats"]
	joueur.stat_vitesse = clampi(int(stats["vitesse"]), 1, 99)
	joueur.stat_passe = clampi(int(stats["passe"]), 1, 99)
	joueur.stat_tir = clampi(int(stats["tir"]), 1, 99)
	joueur.stat_defense = clampi(int(stats["defense"]), 1, 99)
	joueur.stat_gardien = clampi(int(stats["gardien"]), 1, 99)


func _ajuster_difficulte(joueur: Joueur, bonus: int) -> void:
	joueur.stat_vitesse = clampi(joueur.stat_vitesse + bonus, 1, 99)
	joueur.stat_passe = clampi(joueur.stat_passe + bonus, 1, 99)
	joueur.stat_tir = clampi(joueur.stat_tir + bonus, 1, 99)
	joueur.stat_defense = clampi(joueur.stat_defense + bonus, 1, 99)
	joueur.stat_gardien = clampi(joueur.stat_gardien + bonus, 1, 99)


func _preparer_engagement(equipe: int) -> void:
	for joueur: Joueur in conteneur_joueurs.get_children():
		joueur.replacer()
	flow_actif[0] = 0.0
	flow_actif[1] = 0.0
	ballon.replacer(Vector2.ZERO)
	var pivot := _joueur_au_poste(equipe, "PIV")
	pivot.position = Vector2(-pivot.sens * (Joueur.RAYON + Ballon.RAYON + 3.0), 0)
	ballon.changer_porteur(pivot)
	if humain_joue:
		_controler(_joueur_le_plus_proche_du_ballon(null))
	_changer_etat(Etat.ENGAGEMENT, PAUSE_ENGAGEMENT)


func _but() -> void:
	var sens_du_but := signf(ballon.position.x)
	var marqueur := 0 if _joueur_au_poste(0, "PIV").sens == sens_du_but else 1
	score[marqueur] += 1
	hud.afficher_score(score)
	Sons.jouer("but")
	Sons.jouer("foule_but")
	terrain.declencher_flash_but(int(sens_du_but))
	var coul_but := Color("00f0ff") if marqueur == 0 else Color("ff2e63")
	hud.flash_ecran(coul_but, 0.50)
	_declencher_secousse(DUREE_SECOUSSE, 1.8)
	_sur_ego_gagne(marqueur, 25.0)

	var buteur := ballon.dernier_joueur()
	var nom_buteur: String = noms_equipes[marqueur]
	if buteur != null:
		nom_buteur = buteur.nom if buteur.nom != "" else buteur.poste
		if buteur.equipe != marqueur:
			nom_buteur += " (c.s.c.)"
	_noter_but(marqueur, nom_buteur)
	hud.afficher_message("GOAL !!", "%s   ·   %s  %d - %d  %s" \
			% [nom_buteur, noms_equipes[0], score[0], score[1], noms_equipes[1]])
	_changer_etat(Etat.BUT, PAUSE_BUT)


func _fin_de_periode() -> void:
	if periode == 1:
		hud.afficher_message("MI-TEMPS", "On change de côté")
		Sons.siffler(1)
		_changer_etat(Etat.MI_TEMPS, PAUSE_MI_TEMPS)
	else:
		var resultat: String = "MATCH NUL"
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
				_fin_de_periode()
			else:
				var a_encaisse := 1 if signf(ballon.position.x) == _joueur_au_poste(0, "PIV").sens else 0
				_preparer_engagement(a_encaisse)
		Etat.MI_TEMPS:
			for joueur: Joueur in conteneur_joueurs.get_children():
				joueur.sens = -joueur.sens
				joueur.position_base.x = -joueur.position_base.x
			periode = 2
			temps_restant = DUREE_MI_TEMPS
			hud.afficher_chrono(periode, temps_restant)
			hud.afficher_message("")
			_preparer_engagement(1)


func _noter_but(equipe: int, nom_buteur: String) -> void:
	for ligne in buteurs[equipe]:
		if ligne[0] == nom_buteur:
			ligne[1] += " %d'" % _minute()
			return
	buteurs[equipe].append([nom_buteur, "%d'" % _minute()])


func _sur_tir(joueur: Joueur, cadre: bool) -> void:
	tirs[joueur.equipe] += 1
	if cadre:
		tirs_cadres[joueur.equipe] += 1


func _minute() -> int:
	var minutes_par_periode := int(DUREE_MI_TEMPS / 60.0)
	var ecoule := DUREE_MI_TEMPS - maxf(temps_restant, 0.0)
	return (periode - 1) * minutes_par_periode + mini(int(ecoule / 60.0) + 1, minutes_par_periode)


func _lignes_stats() -> Array:
	var total := maxf(possession[0] + possession[1], 0.001)
	var pourcent_gauche := roundi(100.0 * possession[0] / total)
	var lignes := [
		[str(tirs[0]), "Tirs", str(tirs[1])],
		[str(tirs_cadres[0]), "Tirs cadrés", str(tirs_cadres[1])],
		["%d %%" % pourcent_gauche, "Possession", "%d %%" % (100 - pourcent_gauche)],
	]
	var nb_lignes := mini(maxi(buteurs[0].size(), buteurs[1].size()), MAX_LIGNES_BUTEURS)
	for i in nb_lignes:
		var trop := i == MAX_LIGNES_BUTEURS - 1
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


func _unhandled_input(event: InputEvent) -> void:
	if etat == Etat.FIN:
		return
	if event.is_action_pressed("ui_cancel"):
		_basculer_pause()
	elif en_pause and event is InputEventKey and event.pressed and event.keycode == KEY_M:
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
		_changer_etat(etat, minuteur)


func _changer_etat(nouvel_etat: Etat, duree: float) -> void:
	etat = nouvel_etat
	minuteur = duree
	hit_stop = 0.0
	objets.process_mode = Node.PROCESS_MODE_INHERIT if etat == Etat.JEU else Node.PROCESS_MODE_DISABLED
	if etat != Etat.JEU:
		_annuler_charges_tir()


func _annuler_charges_tir() -> void:
	for joueur: Joueur in conteneur_joueurs.get_children():
		joueur.charge_tir = -1.0
		joueur.courbe_tir = 0.0
		joueur.queue_redraw()


func _aller_au_menu() -> void:
	Sons.arreter_tout()
	get_tree().change_scene_to_file("res://scenes/menu.tscn")


func _gerer_controle() -> void:
	var porteur := ballon.porteur
	if porteur != null and porteur.equipe == EQUIPE_HUMAINE and porteur.poste != "GB" \
			and porteur != joueur_controle:
		_controler(porteur)
	var equipe_au_ballon := porteur.equipe if porteur != null else -1
	if equipe_au_ballon != EQUIPE_HUMAINE and equipe_au_ballon != -1 \
			and equipe_au_ballon != equipe_au_ballon_avant:
		_controler(_joueur_le_plus_proche_du_ballon(null))
	if equipe_au_ballon != -1:
		equipe_au_ballon_avant = equipe_au_ballon

	if Input.is_action_just_pressed("changer_joueur") and joueur_controle != null and not joueur_controle.a_le_ballon():
		var suivant := _joueur_le_plus_proche_du_ballon(joueur_controle)
		if suivant != null:
			_controler(suivant)


func _joueur_au_poste(equipe: int, poste: String) -> Joueur:
	for joueur: Joueur in conteneur_joueurs.get_children():
		if joueur.equipe == equipe and joueur.poste == poste:
			return joueur
	return null


func _alterner_ordre_des_equipes() -> void:
	var equipe_en_premier := Engine.get_physics_frames() % 2
	for joueur: Joueur in conteneur_joueurs.get_children():
		joueur.process_physics_priority = 1 if joueur.equipe == equipe_en_premier else 2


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
	if joueur == null:
		return
	var etait_en_flow := joueur_controle != null and joueur_controle.en_flow
	var reste_flow := joueur_controle.temps_flow if joueur_controle != null else 0.0
	if joueur_controle != null:
		joueur_controle.est_controle = false
		if etait_en_flow:
			joueur_controle.en_flow = false
			joueur_controle.temps_flow = 0.0
	joueur_controle = joueur
	joueur_controle.est_controle = true
	if etait_en_flow and flow_actif[EQUIPE_HUMAINE] > 0.0:
		joueur_controle.activer_flow(reste_flow)
	hud.afficher_joueur(joueur)
