extends RefCounted
class_name Ligue
# Lecture d'une ligue au format JSON (format décrit dans data/README.md).

const CLES_JOUEUR := ["prenom", "nom", "numero", "poste", "stats"]
const CLES_STATS := ["vitesse", "passe", "tir", "defense", "gardien"]
const JOUEURS_MIN := 5  # il faut au moins 5 joueurs pour aligner une équipe de futsal


# Renvoie le contenu du fichier sous forme de Dictionary, ou un Dictionary vide en cas d'erreur.
# FileAccess lit un fichier ; « res:// » désigne le dossier du projet. JSON.parse_string
# transforme le texte en Dictionary / Array, ou renvoie null si le texte n'est pas du JSON valide.
# Les équipes mal formées sont écartées : il en faut au moins 2 correctes.
static func charger(chemin: String) -> Dictionary:
	var fichier := FileAccess.open(chemin, FileAccess.READ)
	if fichier == null:
		push_error("Ligue introuvable : %s" % chemin)
		return {}
	var donnees = JSON.parse_string(fichier.get_as_text())
	if not donnees is Dictionary or not donnees.get("equipes") is Array:
		push_error("Ligue illisible : %s" % chemin)
		return {}
	var equipes_valides := []
	for equipe in donnees["equipes"]:
		if _equipe_valide(equipe):
			equipes_valides.append(equipe)
		else:
			push_error("Équipe ignorée (champ manquant ou faux) : %s" % str(equipe).left(60))
	if equipes_valides.size() < 2:
		push_error("Moins de 2 équipes correctes dans %s" % chemin)
		return {}
	donnees["equipes"] = equipes_valides
	return donnees


# Vrai si l'équipe a tout ce que le jeu lit : nom, abréviation, deux couleurs valides,
# et au moins 5 joueurs complets (format dans data/README.md).
static func _equipe_valide(equipe) -> bool:
	if not equipe is Dictionary or not equipe.get("abreviation") is String or not equipe.get("nom") is String:
		return false
	var couleurs = equipe.get("couleurs")
	if not couleurs is Dictionary:
		return false
	for cle in ["principale", "secondaire"]:
		if not couleurs.get(cle) is String or not Color.html_is_valid(couleurs[cle]):
			return false
	var joueurs = equipe.get("joueurs")
	if not joueurs is Array or joueurs.size() < JOUEURS_MIN:
		return false
	for joueur in joueurs:
		if not joueur is Dictionary or not joueur.get("stats") is Dictionary:
			return false
		for cle in CLES_JOUEUR:
			if not joueur.has(cle):
				return false
		for cle in CLES_STATS:
			if not (joueur["stats"].get(cle) is float or joueur["stats"].get(cle) is int):
				return false
	return true


# Les 5 titulaires d'une équipe, rangés dans l'ordre des postes demandés (ex. GB, FIX, ALA, ALA, PIV).
# S'il manque un titulaire à un poste, on prend un remplaçant de ce poste, sinon n'importe qui.
static func titulaires(equipe: Dictionary, postes: Array) -> Array:
	var restants: Array = equipe["joueurs"].duplicate()
	# sort_custom trie avec notre propre règle : les titulaires d'abord.
	restants.sort_custom(func(a, b): return a.get("titulaire", false) and not b.get("titulaire", false))
	var choisis := []
	for poste in postes:
		var trouve = null
		for joueur in restants:
			if joueur["poste"] == poste:
				trouve = joueur
				break
		if trouve == null:
			trouve = restants[0]
		restants.erase(trouve)
		choisis.append(trouve)
	return choisis
