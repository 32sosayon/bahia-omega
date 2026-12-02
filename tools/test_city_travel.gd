extends SceneTree
const City := preload("res://scripts/city_extras.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var game: Node = load("res://main.tscn").instantiate()
	root.add_child(game)
	var okay: bool = game.world.is_sa
	for i in 500:
		if game._started:
			break
		await process_frame
	okay = okay and game._started
	var tour: Node = game.city_extras
	tour.active = true
	for i in City.SITES.size():
		if not okay:
			break
		var site: Dictionary = City.SITES[i]
		if i > 0:
			game._teleport_to_landmark(int(site["map"]) - 1)
			for frame in 500:
				if not game._teleport_pending:
					break
				await process_frame
		for j in 3:
			await physics_frame
		tour.progress = i
		var p: Vector3 = game.player.global_position
		var valid: bool = not game._teleport_pending and game.player.enabled and tour.can_record(p)
		print("CITY_TRAVEL=", site["name"], " pos=", p, " ok=", valid)
		okay = okay and valid
	print("CITY_TRAVEL_OK=", okay)
	game.queue_free()
	quit(0 if okay else 1)
