extends RefCounted
class_name Ligue
# Lecture d'une ligue au format JSON (format décrit dans data/README.md).

# Renvoie le contenu du fichier sous forme de Dictionary, ou un Dictionary vide en cas d'erreur.
# FileAccess lit un fichier ; « res:// » désigne le dossier du projet. JSON.parse_string
# transforme le texte en Dictionary / Array, ou renvoie null si le texte n'est pas du JSON valide.
static func charger(chemin: String) -> Dictionary:
	var fichier := FileAccess.open(chemin, FileAccess.READ)
	if fichier == null:
		push_error("Ligue introuvable : %s" % chemin)
		return {}
	var donnees = JSON.parse_string(fichier.get_as_text())
	if not donnees is Dictionary or not donnees.has("equipes") or donnees["equipes"].size() < 2:
		push_error("Ligue illisible ou incomplète : %s" % chemin)
		return {}
	return donnees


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
