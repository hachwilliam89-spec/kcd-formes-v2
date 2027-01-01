class_name MouvementReduit
extends RefCounted
## Préférence système « réduire les animations », comme prefers-reduced-motion sur le web.

static var actif: bool = false


## Relue à l’ouverture d’un plateau : la préférence change rarement en pleine partie.
static func relire() -> void:
	if OS.has_feature("web"):
		actif = bool(JavaScriptBridge.eval("matchMedia('(prefers-reduced-motion: reduce)').matches", true))
	else:
		# Le système répond -1 quand il ne connaît pas la préférence.
		actif = DisplayServer.accessibility_should_reduce_animation() == 1
