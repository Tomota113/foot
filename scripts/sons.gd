extends Node
# Bruitages du jeu (fichiers .wav d'agy dans assets/sons/).
# Ce script est un « autoload » (Projet > Paramètres > Globals) : Godot crée ce nœud au
# lancement et le garde d'une scène à l'autre ; n'importe quel script l'appelle avec Sons.jouer("tir").

const DOSSIER := "res://assets/sons/"
const NOMS := ["passe", "tir", "rebond", "arret", "sifflet_court", "sifflet_long", "but",
		"foule_but", "menu_deplacer", "menu_valider"]
const NB_LECTEURS := 8  # 8 sons peuvent se superposer

var sons := {}  # nom → AudioStream
var lecteurs: Array[AudioStreamPlayer] = []
var prochain := 0  # lecteur à utiliser pour le prochain son (chacun son tour)


func _ready() -> void:
	for nom in NOMS:
		sons[nom] = load(DOSSIER + nom + ".wav")
	# Un AudioStreamPlayer joue un son à la fois : on en crée plusieurs.
	for i in NB_LECTEURS:
		var lecteur := AudioStreamPlayer.new()
		add_child(lecteur)
		lecteurs.append(lecteur)


# volume_db : 0 = volume du fichier, -6 = environ deux fois moins fort.
func jouer(nom: String, volume_db: float = 0.0) -> void:
	var lecteur := lecteurs[prochain]
	prochain = (prochain + 1) % NB_LECTEURS
	lecteur.stream = sons[nom]
	lecteur.volume_db = volume_db
	lecteur.play()


# Sifflet long répété (1 fois à la mi-temps, 3 fois à la fin du match).
func siffler(fois: int) -> void:
	for i in fois:
		jouer("sifflet_long", -3.0)
		# create_timer crée un minuteur ; « await » attend qu'il sonne sans bloquer le jeu.
		await get_tree().create_timer(1.0).timeout


# Pause du match : les sons en cours s'arrêtent net et reprennent à la reprise.
func mettre_en_pause(pause: bool) -> void:
	for lecteur in lecteurs:
		lecteur.stream_paused = pause


# Retour au menu : on coupe tous les sons du match.
func arreter_tout() -> void:
	for lecteur in lecteurs:
		lecteur.stream_paused = false
		lecteur.stop()
