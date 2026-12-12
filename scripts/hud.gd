extends CanvasLayer
class_name Hud
# Affichage par-dessus le match : bandeau du score, chrono, gros messages (BUT !, MI-TEMPS…).
# Un CanvasLayer est dessiné au-dessus du jeu et ne bouge pas avec la caméra.

@onready var label_score: Label = $Bandeau/Score
@onready var label_chrono: Label = $Bandeau/Chrono
@onready var couleur_gauche: ColorRect = $Bandeau/CouleurGauche
@onready var couleur_droite: ColorRect = $Bandeau/CouleurDroite
@onready var label_message: Label = $Message
@onready var label_aide: Label = $Aide
@onready var label_joueur: Label = $JoueurControle
@onready var panneau_stats: ColorRect = $Stats
@onready var stats_gauche: Label = $Stats/Gauche
@onready var stats_intitules: Label = $Stats/Intitules
@onready var stats_droite: Label = $Stats/Droite

var noms := ["ROU", "BLE"]  # abréviations des deux équipes (données par main.gd)
var texte_message := ""  # message affiché en ce moment (pour le remettre après une pause)
var texte_aide := ""


func regler_equipes(noms_equipes: Array, couleurs: Array) -> void:
	noms = noms_equipes
	couleur_gauche.color = couleurs[0]
	couleur_droite.color = couleurs[1]


func afficher_score(score: Array) -> void:
	label_score.text = "%s  %d - %d  %s" % [noms[0], score[0], score[1], noms[1]]


# periode : 1 ou 2 ; secondes : temps restant dans la mi-temps.
func afficher_chrono(periode: int, secondes: float) -> void:
	var s := ceili(secondes)
	label_chrono.text = "%s MT  %d:%02d" % ["1re" if periode == 1 else "2e", s / 60, s % 60]


# Gros texte au milieu de l'écran ; texte vide = rien. « aide » = petite ligne en dessous.
func afficher_message(texte: String, aide: String = "") -> void:
	texte_message = texte
	texte_aide = aide
	label_message.text = texte
	label_message.visible = texte != ""
	label_aide.text = aide
	label_aide.visible = aide != ""


# Nom du joueur contrôlé, en bas à gauche (« #7 B. Sankolo · ALA »).
func afficher_joueur(joueur: Joueur) -> void:
	if joueur.nom == "":
		label_joueur.text = joueur.poste
	else:
		label_joueur.text = "#%d %s. %s · %s" % [joueur.numero, joueur.prenom.left(1), joueur.nom, joueur.poste]


# Tableau des statistiques de fin de match : chaque ligne = [gauche, intitulé, droite].
# Trois Labels côte à côte (une ligne de texte par statistique) suffisent à faire un tableau.
func afficher_stats(lignes: Array) -> void:
	var gauche := PackedStringArray()
	var intitules := PackedStringArray()
	var droite := PackedStringArray()
	for ligne in lignes:
		gauche.append(ligne[0])
		intitules.append(ligne[1])
		droite.append(ligne[2])
	stats_gauche.text = "\n".join(gauche)
	stats_intitules.text = "\n".join(intitules)
	stats_droite.text = "\n".join(droite)
	# Le panneau grandit avec le nombre de lignes (hauteur d'une ligne de texte × lignes + marges).
	panneau_stats.size.y = stats_intitules.get_line_height() * lignes.size() + 12
	panneau_stats.visible = true
