extends Control
# Menu d'avant-match style Blue Lock : choix des clubs, mode et difficulté.

const SCENE_MATCH := "res://scenes/main.tscn"
const NOMS_DIFFICULTE := ["Facile", "Normal", "Difficile"]

@onready var labels_lignes: Array[Label] = [$Lignes/Equipe, $Lignes/Adversaire, $Lignes/Mode, $Lignes/Difficulte]
@onready var couleurs: Array[ColorRect] = [$Lignes/Equipe/Couleur, $Lignes/Adversaire/Couleur]
@onready var label_details: Label = $Details

var equipes: Array = []
var choix := [0, 1]
var regarder := false
var ligne := 0


func _ready() -> void:
	var ligue := Ligue.charger(Main.CHEMIN_LIGUE)
	if ligue.is_empty():
		Partie.clubs = []
		set_process_unhandled_input(false)
		get_tree().change_scene_to_file.call_deferred(SCENE_MATCH)
		return
	equipes = ligue["equipes"]
	$Ligue.text = "STRIKER 5v5 · " + ligue.get("nom", "")
	choix[1] = randi_range(1, equipes.size() - 1)
	_mettre_a_jour()


func _unhandled_input(event: InputEvent) -> void:
	var nb_lignes := labels_lignes.size() - 1 if regarder else labels_lignes.size()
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
	labels_lignes[3].visible = not regarder
	if regarder and ligne == 3:
		ligne = 2
	for i in labels_lignes.size():
		labels_lignes[i].self_modulate = Color("00f0ff") if i == ligne else Color.WHITE
	label_details.text = "%s  %d   ·   %s  %d   (note moyenne des titulaires)" % [
		equipes[choix[0]]["abreviation"], _note(equipes[choix[0]]),
		equipes[choix[1]]["abreviation"], _note(equipes[choix[1]])]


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
