extends SceneTree
## Geometry regression using the shipped San Andreas v1.4 assets.

var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, message: String) -> void:
	if ok:
		print("PASS: " + message)
	else:
		failures += 1
		push_error("FAIL: " + message)

func _run() -> void:
	var world := SAMap.new()
	root.add_child(world)
	world.set_process(false)
	_check(world.is_sa and world._cross_border.size() == 6, "recognized original-v1.4 cross-border map index")
	if not world.is_sa:
		world.queue_free()
		quit(1)
		return

	# Each is an interior triangle point from a model two owner sectors away.
	var samples := [
		{"ground": Vector3(-3809.164, 58.796, -884.495), "owner": "-18_-5"},
		{"ground": Vector3(-3212.183, 51.787, -405.306), "owner": "-16_-1"},
	]
	for sample: Dictionary in samples:
		var point: Vector3 = sample.ground
		var owner: String = sample.owner
		# The entry approach is still the adjacent sector, not the hole's sector.
		var approach := Vector3(-4006, point.y, point.z) if owner == "-18_-5" else Vector3(point.x, point.y, -606)
		world.force_reload_around(approach)
		_check(world.loaded.has(owner), "wide terrain prefetches " + owner + " before arrival")
		world.update_around(point)
		_check(not world.is_ready_at(point), "travel isn't ready until the distant support is built")
		for i in 60:
			if world._chunk_queue.is_empty():
				break
			world._process(0.016)
		await physics_frame
		await physics_frame
		var ray := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 8.0, point + Vector3.DOWN * 8.0, 1)
		var hit := world.get_world_3d().direct_space_state.intersect_ray(ray)
		var supported := not hit.is_empty() and absf((hit.position as Vector3).y - point.y) < 0.3
		_check(world.is_ready_at(point) and supported, "the original terrain is physically solid at " + str(point))
		world.cull_for_camera(point + Vector3.UP * 3.0, Vector3.FORWARD, 155.0)
		_check(world._vis_set.any(func(k): return str(k).begins_with(owner + "|")), "supporting wide terrain is also rendered")
	world.force_reload_around(Vector3(2, 2, 2))
	_check(not world.loaded.has("-18_-5") and not world.loaded.has("-16_-1"), "leaving the region releases the extra terrain chunks")

	world.force_reload_around(Vector3(-1164.42, 24.54, -770.27))
	var originals := 0
	for job: Dictionary in world._chunk_queue:
		if job.chunk != "-6_-4":
			continue
		for placement: Array in job.rows:
			if placement[0] == "sm_bevhiltree" and is_equal_approx(float(placement[2]), -1164.42) and is_equal_approx(float(placement[4]), -770.27):
				originals += 1
	_check(originals == 1, "exact duplicate original props build only once")
	world.queue_free()
	await process_frame
	await _check_main_scene(samples[0].ground)
	print("MAP_CROSS_BORDER_OK failures=", failures)
	quit(0 if failures == 0 else 1)

func _check_main_scene(point: Vector3) -> void:
	var game: Node = load("res://main.tscn").instantiate()
	root.add_child(game)
	for i in 500:
		if game._started:
			break
		await process_frame
	if not game._started:
		_check(false, "streamed main scene starts")
		game.queue_free()
		return
	# Temporary test waypoint feeds the same travel path as the real map menu.
	var landmarks: Array = game.world.assets.landmarks
	landmarks.append({"name": "Prueba de solape", "region": "San Andreas", "pos": [point.x, point.y, point.z]})
	game._teleport_to_landmark(landmarks.size() - 1)
	for i in 500:
		if not game._teleport_pending:
			break
		await process_frame
	var p: Vector3 = game.player.global_position
	_check(not game._teleport_pending and game.player.enabled and Vector2(p.x,p.z).distance_to(Vector2(point.x,point.z)) < 12.0 and absf(p.y - point.y) < 5.0, "real main scene fast-travels onto wide terrain: " + str(p))
	game.queue_free()
