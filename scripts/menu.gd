extends Control
# Menu d'avant-match : choix de son équipe, de l'adversaire, du mode (jouer ou regarder)
# et de la difficulté.
# Flèches haut/bas = choisir la ligne, gauche/droite = changer, Entrée = coup d'envoi.

const SCENE_MATCH := "res://scenes/main.tscn"
const LIGNES := ["Ton équipe", "Adversaire", "Mode", "Difficulté"]
const NOMS_DIFFICULTE := ["Facile", "Normal", "Difficile"]

@onready var labels_lignes: Array[Label] = [$Lignes/Equipe, $Lignes/Adversaire, $Lignes/Mode, $Lignes/Difficulte]
@onready var couleurs: Array[ColorRect] = [$Lignes/Equipe/Couleur, $Lignes/Adversaire/Couleur]
@onready var label_details: Label = $Details

var equipes: Array = []  # clubs de la ligue
var choix := [0, 1]  # indice du club de gauche et de droite dans « equipes »
var regarder := false
var ligne := 0  # ligne sélectionnée (0 à 3)


func _ready() -> void:
	var ligue := Ligue.charger(Main.CHEMIN_LIGUE)
	if ligue.is_empty():
		# Pas de ligue lisible : on lance directement un match avec les équipes par défaut.
		Partie.clubs = []
		set_process_unhandled_input(false)  # plus de touches : il n'y a aucun club à afficher
		get_tree().change_scene_to_file.call_deferred(SCENE_MATCH)
		return
	equipes = ligue["equipes"]
	$Ligue.text = ligue.get("nom", "")
	choix[1] = randi_range(1, equipes.size() - 1)
	_mettre_a_jour()


# _unhandled_input reçoit les touches une à une (event = la touche qui vient d'être enfoncée).
func _unhandled_input(event: InputEvent) -> void:
	var nb_lignes := LIGNES.size() - 1 if regarder else LIGNES.size()
	if event.is_action_pressed("haut"):
		ligne = posmod(ligne - 1, nb_lignes)
	elif event.is_action_pressed("bas"):
		ligne = posmod(ligne + 1, nb_lignes)
	elif event.is_action_pressed("gauche"):
		_changer(-1)
	elif event.is_action_pressed("droite"):
		_changer(1)
	elif event.is_action_pressed("ui_accept") and not event.is_action_pressed("changer_joueur"):
		Partie.clubs = [equipes[choix[0]], equipes[choix[1]]]
		Partie.humain_joue = not regarder
		Sons.jouer("menu_valider")
		get_tree().change_scene_to_file(SCENE_MATCH)
		return
	else:
		return
	Sons.jouer("menu_deplacer")
	_mettre_a_jour()


func _changer(pas: int) -> void:
	if ligne == 2:
		regarder = not regarder
		return
	if ligne == 3:
		Partie.difficulte = clampi(Partie.difficulte + pas, 0, NOMS_DIFFICULTE.size() - 1)
		return
	# On saute le club déjà choisi de l'autre côté : une équipe ne joue pas contre elle-même.
	var autre: int = choix[1 - ligne]
	var nouveau: int = choix[ligne]
	while true:
		nouveau = posmod(nouveau + pas, equipes.size())
		if nouveau != autre:
			break
	choix[ligne] = nouveau


func _mettre_a_jour() -> void:
	var titres := ["Ton équipe" if not regarder else "Équipe 1", "Adversaire" if not regarder else "Équipe 2"]
	for i in 2:
		var club: Dictionary = equipes[choix[i]]
		labels_lignes[i].text = "%s :  ◀ %s ▶" % [titres[i], club["nom"]]
		couleurs[i].color = Color(club["couleurs"]["principale"])
	labels_lignes[2].text = "Mode :  ◀ %s ▶" % ("Regarder (IA contre IA)" if regarder else "Jouer")
	labels_lignes[3].text = "Difficulté :  ◀ %s ▶" % NOMS_DIFFICULTE[Partie.difficulte]
	labels_lignes[3].visible = not regarder  # sans effet quand l'IA joue des deux côtés
	if regarder and ligne == 3:
		ligne = 2
	for i in labels_lignes.size():
		# La ligne sélectionnée est en jaune.
		labels_lignes[i].self_modulate = Color("ffd84d") if i == ligne else Color.WHITE
	label_details.text = "%s  %d   ·   %s  %d   (note moyenne des titulaires)" % [
		equipes[choix[0]]["abreviation"], _note(equipes[choix[0]]),
		equipes[choix[1]]["abreviation"], _note(equipes[choix[1]])]


# Note d'une équipe = moyenne des stats de ses 5 titulaires (stat de gardien pour le GB).
func _note(club: Dictionary) -> int:
	var total := 0.0
	var titulaires := Ligue.titulaires(club, ["GB", "FIX", "ALA", "ALA", "PIV"])
	for fiche in titulaires:
		var s: Dictionary = fiche["stats"]
		if fiche["poste"] == "GB":
			total += s["gardien"]
		else:
			total += (s["vitesse"] + s["passe"] + s["tir"] + s["defense"]) / 4.0
	return roundi(total / titulaires.size())
