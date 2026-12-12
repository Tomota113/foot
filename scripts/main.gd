extends Node2D
# Scène principale : point d'entrée du jeu.
# Contient la caméra (centrée sur (0, 0), donc sur le centre du terrain), le terrain et le joueur.


func _ready() -> void:
	# Appelée une seule fois, quand la scène et tous ses enfants sont prêts.
	print("Foot : joueur prêt (étape 3)")
