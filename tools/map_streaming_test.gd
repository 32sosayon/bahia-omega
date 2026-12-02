extends SceneTree
## Use BAHIA_GAMEDATA with the original pack, not fallback.

var failures: int = 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, label: String) -> void:
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func _run() -> void:
	var world := SAMap.new()
	root.add_child(world)
	world.set_process(false)
	_check(world.is_sa, "original San Andreas resources in use")
	if not world.is_sa:
		world.free()
		quit(1)
		return

	var start := Vector3(2, 3, 2)
	var remote := Vector3(-2122, -3, 385) # Santa Maria from the pack's original landmarks.
	world.update_around(start)
	_check(not world.is_ready_at(start), "initial chunk not ready with cells pending")
	var holder_before: Node3D = world.loaded["0_0"]
	var queue_before: Dictionary = {}
	for job in world._chunk_queue:
		if job["chunk"] == "0_0":
			queue_before = job
			break
	_check(not queue_before.is_empty(), "real start chunk has pending jobs")
	world.force_reload_around(remote)
	_check(not world.loaded.has("0_0"), "unloaded old district on long-distance travel")
	_check(not world.is_ready_at(remote), "target waits while its geometry is pending")
	var travel_turns := 0
	while not world._chunk_queue.is_empty() and travel_turns < 100:
		world._process(0.016)
		travel_turns += 1
	world.cull_for_camera(remote, Vector3.FORWARD, 270.0)
	var travel_render := world.get_render_stats()
	_check(world.is_ready_at(remote) and travel_render["surfaces"] > 50 and travel_render["textured_surfaces"] > 10, "Santa Maria travel loads original textured geometry")
	_check(not world._chunk_queue.any(func(j): return j["chunk"] == "0_0"), "old jobs immediately pruned")
	world.force_reload_around(start)
	_check(world.loaded["0_0"] != holder_before, "returned to a fresh chunk holder")
	# Simulate an old async callback/job arriving after the same key is already loaded.
	if not queue_before.is_empty():
		world._chunk_queue.push_front(queue_before)
	var turns := 0
	while not world._chunk_queue.is_empty() and turns < 100:
		world._process(0.016)
		turns += 1
	_check(world.is_ready_at(start) and world.total_cells > 10 and world.total_objects > 100, "real geometry completes and stale same-key callback is ignored")
	_check(not world.cells.values().any(func(c): return c["node"].get_parent() == holder_before), "no cell owned by obsolete holder")
	_check(world.total_objects == _count(world), "object count equals active built districts")
	var adjacent_holder: Node3D = world.loaded["-1_0"]
	world.update_around(Vector3(202, 3, 2))
	_check(world.loaded.get("-1_0") == adjacent_holder, "a 2 m border crossing retains adjacent geometry")
	world.update_around(Vector3(238, 3, 2))
	_check(not world.loaded.has("-1_0"), "old chunk releases after the margin, without unbounded retention")
	_check(world.total_objects == _count(world), "unload updates object statistics")
	_check(SAMap._bounds_visible(AABB(Vector3(30, 0, -110), Vector3(450, 15, 10)), Vector3.ZERO, Vector3.FORWARD, 125.0, false), "a long structure stays visible when its closest side is in view")
	_check(not SAMap._bounds_visible(AABB(Vector3(80, 0, 110), Vector3(5, 5, 5)), Vector3.ZERO, Vector3.FORWARD, 150.0, false), "a distant structure behind the camera remains culled")
	var raw_tex := world.assets.get_material("cypress1", Color.WHITE)
	_check(raw_tex.albedo_texture != null and raw_tex.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR, "actual cypress texture has a cutout even without a tree-name hint")
	world.cull_for_camera(Vector3(22, 6, 20), Vector3.FORWARD, 155.0)
	_check(world.visible_cells > 0 and world._render_mi != null and world._render_mi.mesh.get_surface_count() > 0, "actual textured map still has a render mesh after crossing")
	var crowded := {}
	for i in 370:
		var bkt := SAMap.GeoBucket.new()
		bkt.mat = StandardMaterial3D.new()
		bkt.v = PackedVector3Array([Vector3.ZERO, Vector3.RIGHT, Vector3.FORWARD])
		bkt.n = PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP])
		bkt.uv = PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.UP])
		crowded[bkt.mat.get_instance_id()] = bkt
	world._cell_geo["test_many_materials"] = crowded
	world._rebuild_render(["test_many_materials"])
	var cap := world.get_render_stats()
	_check(cap["surfaces"] == 370 and cap["batches"] == 3, "all 370 distinct materials survive the Godot per-mesh surface limit")
	_check(world._render_parts.all(func(m): return m.mesh.get_surface_count() <= SAMap.MAX_SURFACES_PER_BATCH), "all render batches stay below the surface cap")
	world._rebuild_render([])
	_check(world.get_render_stats()["batches"] == 1 and world.get_render_stats()["surfaces"] == 0, "empty view releases extra render parts")
	world.free()
	print("MAP_STREAMING_OK failures=" + str(failures))
	quit(0 if failures == 0 else 1)

func _count(world: SAMap) -> int:
	var count := 0
	for cell in world.cells.values():
		count += int(cell["objects"])
	return count
