extends SceneTree
## Run with a graphical display and an isolated XDG_DATA_HOME.

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		print("CITY_PHOTO_SKIPPED: necesita un renderer.")
		quit(2)
		return
	var game: Node = load("res://main.tscn").instantiate()
	root.add_child(game)
	for i in 240:
		if game._started:
			break
		await process_frame
	if not game._started:
		print("CITY_PHOTO_OK=false: juego sin iniciar.")
		quit(1)
		return
	var tour: Node = game.city_extras
	tour.toggle_tour()
	await tour.take_photo()
	var pngs := DirAccess.get_files_at("user://postales")
	var ok: bool = tour.progress == 1 and pngs.size() == 1
	if ok:
		var img := Image.load_from_file("user://postales".path_join(pngs[0]))
		ok = img != null and img.get_width() > 100 and img.get_height() > 100
	print("CITY_PHOTO_OK=", ok)
	game.queue_free()
	quit(0 if ok else 1)
