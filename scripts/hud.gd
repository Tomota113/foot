extends CanvasLayer
class_name Hud
# Interface style Blue Lock EGO ARENA :
# - Scoreboard cyber en haut à gauche
# - Callouts avec éclairs en haut à droite
# - Jauge EGO / FLOW segmentée en bas à gauche
# - Pastille centrale (rappel touches / FLOW READY / FLOW ACTIVE)
# - Carte joueur + jauge Dash en bas à droite

const LARG_BARRE_EGO := 172.0
const LARG_BARRE_DASH := 164.0

@onready var effets: Control = $Effets
@onready var flash: ColorRect = $Flash
@onready var label_score: Label = $Bandeau/Score
@onready var label_chrono: Label = $Bandeau/Chrono
@onready var couleur_gauche: ColorRect = $Bandeau/CouleurGauche
@onready var couleur_droite: ColorRect = $Bandeau/CouleurDroite
@onready var callout_fond: ColorRect = $CalloutFond
@onready var bordure_callout: ColorRect = $CalloutFond/BordureCallout
@onready var label_callout: Label = $CalloutFond/Callout
@onready var label_message: Label = $Message
@onready var label_aide: Label = $Aide
@onready var barre_ego_remplissage: ColorRect = $BarreEgoFond/BarreEgoRemplissage
@onready var label_ego: Label = $BarreEgoFond/LabelEgo
@onready var label_centre: Label = $PastilleCentre/LabelCentre
@onready var label_joueur: Label = $CarteJoueur/JoueurControle
@onready var barre_dash_remplissage: ColorRect = $CarteJoueur/BarreDashRemplissage
@onready var panneau_stats: ColorRect = $Stats
@onready var stats_gauche: Label = $Stats/Gauche
@onready var stats_intitules: Label = $Stats/Intitules
@onready var stats_droite: Label = $Stats/Droite

var noms: Array[String] = ["BL", "RIV"]
var texte_message := ""
var texte_aide := ""
var temps_callout := 0.0
var couleur_callout := Color("00f0ff")
var flash_alpha := 0.0
var flash_couleur := Color("00e5ff")
var flow_visuel := false
var temps_hud := 0.0


func _ready() -> void:
	effets.draw.connect(_dessiner_effets_hud)


func _process(delta: float) -> void:
	temps_hud += delta
	if temps_callout > 0.0:
		temps_callout -= delta
		if temps_callout <= 0.0:
			callout_fond.visible = false
	if flash_alpha > 0.0:
		flash_alpha = maxf(flash_alpha - delta * 1.9, 0.0)
		flash.color = Color(flash_couleur.r, flash_couleur.g, flash_couleur.b, flash_alpha)
	effets.queue_redraw()


func _dessiner_effets_hud() -> void:
	# 1) Lignes de vitesse manga sur les bords en FLOW / flash
	if flow_visuel or flash_alpha > 0.05:
		var intensite := 0.40 if flow_visuel else flash_alpha
		var centre := Vector2(320.0, 180.0)
		var nb_lignes := 26
		for i in nb_lignes:
			var ang := i * (TAU / nb_lignes) + sin(temps_hud * 14.0 + i) * 0.04
			var dir := Vector2.from_angle(ang)
			var r_deb := 260.0 + 30.0 * sin(temps_hud * 20.0 + i * 1.7)
			var r_fin := 410.0
			var col := Color(flash_couleur.r, flash_couleur.g, flash_couleur.b, intensite * 0.65)
			effets.draw_line(centre + dir * r_deb, centre + dir * r_fin, col, 2.0)

	# 2) Séparateurs de segments sur la jauge EGO / FLOW (10 segments)
	for i in range(1, 10):
		var sx := 14.0 + float(i) * (LARG_BARRE_EGO / 10.0)
		effets.draw_line(Vector2(sx, 337.0), Vector2(sx, 347.0), Color("050a18"), 2.0)

	# 3) Petits éclairs autour du callout actif
	if temps_callout > 0.0:
		var c := couleur_callout
		effets.draw_polyline(
			PackedVector2Array([Vector2(280, 14), Vector2(289, 21), Vector2(282, 26), Vector2(291, 35)]),
			c, 2.0
		)
		effets.draw_polyline(
			PackedVector2Array([Vector2(548, 12), Vector2(540, 20), Vector2(546, 26), Vector2(538, 36)]),
			c, 2.0
		)


func regler_equipes(noms_equipes: Array, couleurs: Array) -> void:
	noms = [str(noms_equipes[0]), str(noms_equipes[1])]
	couleur_gauche.color = couleurs[0]
	couleur_droite.color = couleurs[1]


func afficher_score(score: Array) -> void:
	label_score.text = "%s  %d - %d  %s" % [noms[0], int(score[0]), int(score[1]), noms[1]]


func afficher_chrono(periode: int, secondes: float) -> void:
	var s := ceili(secondes)
	label_chrono.text = "%s MT  %d:%02d" % ["1re" if periode == 1 else "2e", s / 60, s % 60]


func afficher_ego(valeur: float, en_flow: bool) -> void:
	flow_visuel = en_flow
	var ratio := clampf(valeur / 100.0, 0.0, 1.0)
	barre_ego_remplissage.size.x = LARG_BARRE_EGO * ratio
	if en_flow:
		barre_ego_remplissage.color = Color("ff2e63") if int(temps_hud * 12.0) % 2 == 0 else Color("00f0ff")
		label_ego.text = "EGO / FLOW  ACTIVE !!"
		label_centre.text = "FLOW ACTIVE !!"
		label_centre.add_theme_color_override("font_color", Color("00f0ff"))
	elif valeur >= 100.0:
		barre_ego_remplissage.color = Color("00f0ff") if int(temps_hud * 8.0) % 2 == 0 else Color("ff5ce6")
		label_ego.text = "EGO / FLOW  100%"
		label_centre.text = "FLOW: READY [F]"
		label_centre.add_theme_color_override("font_color", Color("00f0ff"))
	else:
		barre_ego_remplissage.color = Color("00a8ff").lerp(Color("ff44cc"), maxf(0.0, (ratio - 0.5) * 2.0))
		label_ego.text = "EGO / FLOW  %d%%" % roundi(valeur)
		label_centre.text = "X:Passe/Tacle · C:Tir · Shift:Dash"
		label_centre.add_theme_color_override("font_color", Color(0.75, 0.9, 1.0))


func afficher_dash(ratio: float) -> void:
	var r := clampf(ratio, 0.0, 1.0)
	barre_dash_remplissage.size.x = LARG_BARRE_DASH * r
	barre_dash_remplissage.color = Color("00f0ff") if r >= 0.99 else Color(0.15, 0.45, 0.65)


func afficher_callout(texte: String, couleur: Color) -> void:
	couleur_callout = couleur
	label_callout.text = texte
	label_callout.add_theme_color_override("font_color", couleur)
	bordure_callout.color = couleur
	callout_fond.visible = true
	temps_callout = 1.25


func flash_ecran(couleur: Color, intensite: float = 0.35) -> void:
	flash_couleur = couleur
	flash_alpha = maxf(flash_alpha, intensite)
	flash.color = Color(couleur.r, couleur.g, couleur.b, flash_alpha)


func afficher_message(texte: String, aide: String = "") -> void:
	texte_message = texte
	texte_aide = aide
	label_message.text = texte
	label_message.visible = texte != ""
	label_aide.text = aide
	label_aide.visible = aide != ""


func afficher_joueur(joueur: Joueur) -> void:
	if joueur.nom == "":
		label_joueur.text = "P1: %s" % joueur.poste
	else:
		label_joueur.text = "P1: %s #%d [%s]" % [joueur.nom.to_upper(), joueur.numero, joueur.poste]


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
	panneau_stats.size.y = stats_intitules.get_line_height() * lignes.size() + 12
	panneau_stats.visible = true
