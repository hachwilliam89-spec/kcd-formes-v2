extends "res://game/multi/Versus.gd"


func _ready() -> void:
	%Entete.construire(_battle.catalog, "Versus", "Essai")
	_replay.pressed.connect(_on_replay)
