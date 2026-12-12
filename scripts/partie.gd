extends RefCounted
class_name Partie
# Choix faits dans le menu, gardés quand on passe du menu au match.
# Une variable « static » appartient à la classe elle-même, pas à un nœud : elle survit
# au changement de scène (les nœuds du menu, eux, sont détruits).

static var clubs: Array = []  # [club de gauche, club de droite] tels que dans le JSON ; vide = au hasard
static var humain_joue := true  # false = mode « regarder » (IA contre IA)
static var difficulte := 1  # 0 = facile, 1 = normal, 2 = difficile (voir Main.BONUS_DIFFICULTE)
