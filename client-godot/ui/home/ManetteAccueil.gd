class_name ManetteAccueil
extends Node
## Boutons de la manette dans les menus : A valide l’élément en surbrillance, B revient en
## arrière. Le stick et la croix déplacent déjà la surbrillance.

signal retour


func _unhandled_input(evenement: InputEvent) -> void:
	var bouton: InputEventJoypadButton = evenement as InputEventJoypadButton
	if bouton == null or not bouton.pressed:
		return
	if bouton.button_index == JOY_BUTTON_B:
		retour.emit()
	elif bouton.button_index == JOY_BUTTON_A:
		_valider(get_viewport().gui_get_focus_owner() as BaseButton)
	else:
		return
	get_viewport().set_input_as_handled()


func _valider(choix: BaseButton) -> void:
	if choix == null or choix.disabled:
		return
	if choix.toggle_mode:
		choix.button_pressed = true
	choix.pressed.emit()
