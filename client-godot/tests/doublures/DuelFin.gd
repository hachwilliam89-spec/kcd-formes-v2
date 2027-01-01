extends "res://game/multi/Versus.gd"


func _ready() -> void:
	add_child(_gardien)
	add_child(_jauge)
	%Entete.construire(_battle.catalog, "Versus", "Essai")
	_replay.pressed.connect(_on_replay)
