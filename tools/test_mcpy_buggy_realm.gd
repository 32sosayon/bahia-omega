extends SceneTree
## Integration smoke test against the real MCPY world and realm controller.

func _initialize() -> void:
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n: await physics_frame

func _run() -> void:
	var game: Node3D = load("res://main.tscn").instantiate()
	root.add_child(game)
	for i in 320:
		if game._started:
			break
		await process_frame
	if not game._started:
		print("MCPY_BUGGY_REALM_OK=false city bootstrap")
		quit(1)
		return

	var realm: Node = game.mcpy_realm
	realm.enter()
	for i in 250:
		if realm._buggy_parked:
			break
		await physics_frame
	if not realm._buggy_parked:
		print("MCPY_BUGGY_REALM_OK=false parked spawn")
		quit(1)
		return
	var avatar: CharacterBody3D = realm._avatar
	var buggy: CharacterBody3D = realm._buggy
	var q := PhysicsRayQueryParameters3D.create(
		buggy.position + Vector3(0,1.4,1.95), buggy.position + Vector3(0,-1.4,1.95), 1,
		[buggy.get_rid(), avatar.get_rid()])
	var patch := avatar.get_world_3d().direct_space_state.intersect_ray(q)
	if patch.is_empty():
		print("MCPY_BUGGY_REALM_OK=false safe feet patch")
		quit(1)
		return
	avatar.global_position = Vector3(patch["position"]) + Vector3.UP * 0.05
	avatar.velocity = Vector3.ZERO
	await _frames(8)
	realm._interact()
	await _frames(5)
	var okay: bool = buggy.is_driven_by(avatar) and avatar.collision_layer == 0
	okay = okay and avatar.global_position.distance_to(buggy.camera_anchor().origin) < 0.15
	var camera: Camera3D = realm._eye
	okay = okay and camera.is_current() and camera.global_position.distance_to(avatar.global_position) < 6.0
	realm.leave()
	okay = okay and not buggy.driver_active() and avatar.collision_layer == 2 and avatar.collision_mask == 1 and not paused
	print("MCPY_BUGGY_REALM_OK=", okay)
	quit(0 if okay else 1)
