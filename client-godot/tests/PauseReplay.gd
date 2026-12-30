extends SceneTree
## Parcours hors ligne avec une pause demandée pendant la notification d'un tick.


func _initialize() -> void:
	var lecteur: TickPlayer = TickPlayer.new()
	var premier: TickDto = TickDto.new()
	var dernier: TickDto = TickDto.new()
	var ticks: Array[TickDto] = [premier, dernier]
	var joues: Array[TickDto] = []
	var fins: Array[bool] = []
	lecteur.tick_played.connect(func(tick: TickDto) -> void:
		joues.append(tick)
		lecteur.pause()
	)
	lecteur.finished.connect(func() -> void: fins.append(true))

	lecteur.play(ticks)
	# Une image lente aurait normalement consommé plusieurs ticks.
	lecteur._process(TickPlayer.TICK_SECONDS * 3)
	lecteur._process(2.0)
	var debut_fige: bool = lecteur.playing and lecteur.current == premier and joues == [premier] and fins.is_empty()

	lecteur.reprendre()
	lecteur._process(TickPlayer.TICK_SECONDS)
	var fin_figee: bool = lecteur.playing and lecteur.current == dernier and joues == ticks and fins.is_empty()

	lecteur.reprendre()
	lecteur._process(TickPlayer.TICK_SECONDS)
	var fin_unique: bool = not lecteur.playing and joues == ticks and fins.size() == 1

	lecteur.play(ticks)
	lecteur._process(0.0)
	lecteur.reset()
	lecteur.play(ticks)
	lecteur._process(0.0)
	var relance: bool = lecteur.playing and lecteur.current == premier and joues.size() == 4
	lecteur.free()
	if not (debut_fige and fin_figee and fin_unique and relance):
		push_error("La pause doit conserver le tick affiché, différer la fin et laisser repartir un nouveau replay.")
		quit(1)
		return
	print("Pause du replay validée")
	quit()
