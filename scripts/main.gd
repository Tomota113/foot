extends Node2D
# Scène principale : point d'entrée du jeu.
# Contient la caméra (centrée sur (0, 0), donc sur le centre du terrain), le terrain, le joueur et le ballon.


func _ready() -> void:
	# Appelée une seule fois, quand la scène et tous ses enfants sont prêts.
	print("Foot : ballon prêt (étape 4)")
