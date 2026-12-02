extends SceneTree
const IO := preload("res://scripts/mcpy_chunk_io.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var okay := IO.relative_path(Vector2i(-4,-1)) == "1o/1r/c.-4.-1.dat"
	print("MCPY_PATH_OK=",okay)
	var fixture_root := OS.get_environment("MCPY_UPSTREAM_FIXTURE")
	if not fixture_root.is_empty():
		var upstream := IO.read_chunk(fixture_root, Vector2i.ZERO)
		okay = okay and upstream.size() == IO.SIZE and upstream.count(0) > 0 and upstream.count(0) < IO.SIZE
		print("MCPY_UPSTREAM_BYTES=", upstream.size())
	var sample := PackedByteArray()
	sample.resize(IO.SIZE)
	sample[1] = 84
	var target := Vector2i(-4, 1)
	okay = okay and IO.write_chunk("user://mcpy-test", target, sample) == OK
	okay = okay and IO.read_chunk("user://mcpy-test", target) == sample
	print("MCPY_ROUNDTRIP_OK=",okay)
	var city: Node = load("res://main.tscn").instantiate()
	root.add_child(city)
	for i in 220:
		if city._started: break
		await process_frame
	if not city._started or city.mcpy_realm == null:
		print("MCPY_REALM_OK=false: no inició la ciudad")
		quit(1)
		return
	var realm: Node = city.mcpy_realm
	var city_pos: Vector3 = city.player.global_position
	realm.enter()
	for i in 640:
		if realm._spawned: break
		await process_frame
		OS.delay_msec(4)
	print("MCPY_TRANSITION=",realm.inside," ",realm._spawned," paused=",paused," chunks=",realm._world.loaded_count())
	okay = okay and realm.inside and realm._spawned and paused
	var tile := Vector3i(realm._spawn_cell.x + 2, 16, realm._spawn_cell.y + 2)
	var tile_chunk := VoxelWorld.chunk_of(tile)
	var world: VoxelWorld = realm._world
	if realm._spawned:
		var old := world.get_block(tile)
		world.set_block(tile, IO.from_mcpy(44))
		okay = okay and world.get_block(tile) == IO.from_mcpy(44)
		okay = okay and world.export_chunk(tile_chunk,"user://mcpy-test-world") == OK
		var wrote := IO.read_chunk("user://mcpy-test-world", tile_chunk)
		okay = okay and wrote.size() == IO.SIZE
		if wrote.size() == IO.SIZE:
			okay = okay and wrote[posmod(tile.x,16)*2048+posmod(tile.z,16)*128+16] == 44
		world.set_block(tile, old)
		print("MCPY_EDIT_OK=",okay)
	realm.leave()
	okay = okay and not paused and not realm.inside and city.player.global_position.distance_to(city_pos) < 0.5
	print("MCPY_REALM_OK=",okay)
	quit(0 if okay else 1)
