extends SceneTree

const AircraftScript := preload("res://scripts/kit/bahia_aircraft.gd")

class GameMock:
	extends Node3D
	var world: SAMap
	var player: Player
	var messages: PackedStringArray = []
	func toast(message: String) -> void:
		messages.append(message)

var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, label: String) -> void:
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func _key() -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_E
	ev.pressed = true
	return ev

func _run() -> void:
	var game := GameMock.new()
	root.add_child(game)
	var world := SAMap.new()
	game.add_child(world)
	game.world = world
	world.set_process(false)
	world.force_reload_around(AircraftScript.RUNWAY)
	for i in 100:
		if world._chunk_queue.is_empty():
			break
		world._process(0.016)
	_check(world.is_sa and world.is_ready_at(AircraftScript.RUNWAY), "original airport sectors loaded")
	var player := Player.new()
	player.world = world
	# This harness exercises the real Player class, but separately from the main world scripts.
	game.add_child(player)
	game.player = player
	player.set_physics_process(false)
	player.enabled = true
	player.global_position = AircraftScript.ENTRANCE + Vector3.UP * 0.3
	var vehicle: Node = AircraftScript.new()
	game.add_child(vehicle)
	vehicle.setup(game)
	vehicle.set_physics_process(false)
	await physics_frame
	await physics_frame
	_check(vehicle._try_park(), "plane parked on the original LSIA runway collision")
	if not vehicle._parked:
		game.queue_free()
		quit(1)
		return
	var entrance: Dictionary = vehicle._ground_at(AircraftScript.ENTRANCE, 2.0, 5.0)
	_check(not entrance.is_empty() and entrance.normal.y > 0.95, "player arrival has flat original runway ground")
	var layer := player.collision_layer
	var mask := player.collision_mask
	_check(vehicle.handle_input(_key()) and vehicle.is_piloting(), "E boards the aircraft from the arrival point")
	_check(not player.enabled and not player.body_root.visible and player.collision_layer == 0 and vehicle._camera.current, "boarding switches camera and hides the seated avatar")
	var parked: Vector3 = vehicle._plane.global_position
	for i in 85:
		vehicle._step(1.0 / 45.0, 1.0, 0.0, 1.0)
	_check(vehicle.is_piloting() and not vehicle._grounded and vehicle._plane.global_position.y > parked.y + 0.05, "accelerating and climbing takes off without a teleport")
	var pre_turn: float = vehicle._bearing
	for i in 12:
		vehicle._step(1.0 / 45.0, 0.0, 1.0, 0.7)
	_check(vehicle._bearing > pre_turn and player.global_position.distance_to(vehicle._plane.global_position) < 0.02, "steering turns and streams from the plane position")
	_check(vehicle.handle_input(_key()) and vehicle.is_piloting(), "cannot accidentally step out mid-air")
	# Turn back towards the runway, then reduce speed and lower the plane at a shallow rate.
	for i in 12:
		vehicle._step(1.0 / 45.0, 0.0, -1.0, 0.0)
	for i in 140:
		if vehicle._grounded or not vehicle.is_piloting():
			break
		vehicle._step(1.0 / 45.0, -1.0, 0.0, -0.35)
	_check(vehicle.is_piloting() and vehicle._grounded, "descending slowly settles on the original runway")
	for i in 45:
		vehicle._step(1.0 / 45.0, -1.0, 0.0, 0.0)
	_check(vehicle.handle_input(_key()) and not vehicle.is_piloting(), "E exits after stopping")
	_check(player.enabled and player.body_root.visible and player.cam.current and player.collision_layer == layer and player.collision_mask == mask, "leaving restores player controls, camera, appearance and collision")
	game.queue_free()
	print("AIRCRAFT_TEST_OK failures=", failures)
	quit(0 if failures == 0 else 1)
