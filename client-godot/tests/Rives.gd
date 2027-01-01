extends SceneTree
## Une case absente du snapshot reste sèche, même dans le creux d’un coude.

func _initialize() -> void:
	var vue: SeasonView = SeasonView.new()
	var coude: Array[Vector2i] = [Vector2i(1,1), Vector2i(2,1), Vector2i(2,2)]
	var lac: Array[Vector2i] = [Vector2i(1,2)]
	var erreurs: int = 0
	for eau: Array[Vector2i] in [lac, [] as Array[Vector2i]]:
		var masque: Image = vue.call("masque_humide", Vector2i(4,4), coude, eau)
		if masque == null:
			push_error("Le sol doit délimiter les cases du snapshot")
			quit(1)
			return
		for x: int in 4:
			for y: int in 4:
				if (masque.get_pixel(x,y).r > 0.5) != coude.has(Vector2i(x,y)):
					push_error("Le contour déborde de la zone humide")
					erreurs += 1
		if not eau.is_empty() and (masque.get_pixel(1,1).b < 0.9 or masque.get_pixel(2,2).g > 0.1):
			push_error("La crue doit partir du lac situé en bas puis à gauche")
			erreurs += 1
	vue.free()
	quit(1 if erreurs else 0)
