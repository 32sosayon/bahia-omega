extends SceneTree
## Run: godot --headless --path . --script tools/test_mcpy_city_buggy.gd

const Buggy := preload("res://scripts/kit/mcpy_city_buggy.gd")
var _fail := 0

func _initialize() -> void:
	Engine.physics_ticks_per_second = 60
	_run.call_deferred()

func _check(ok: bool, message: String) -> void:
	if ok:
		print("PASS: ", message)
	else:
		_fail += 1
		push_error(message)

func _box(owner: Node3D, at: Vector3, dimensions: Vector3) -> StaticBody3D:
	var floor_body := StaticBody3D.new()
	var box := BoxShape3D.new()
	box.size = dimensions
	var shape := CollisionShape3D.new()
	shape.shape = box
	floor_body.add_child(shape)
	owner.add_child(floor_body)
	floor_body.position = at
	return floor_body

func _frames(n: int) -> void:
	for i in n:
		await physics_frame

func _run() -> void:
	var arena := Node3D.new()
	root.add_child(arena)
	var terrain := _box(arena, Vector3(0,-0.5,0), Vector3(40,1,40))
	var avatar := CharacterBody3D.new()
	avatar.collision_layer = 2
	avatar.collision_mask = 1
	var cap := CapsuleShape3D.new()
	cap.height = 1.7
	cap.radius = 0.30
	var collider := CollisionShape3D.new()
	collider.shape = cap
	collider.position.y = 0.85
	avatar.add_child(collider)
	arena.add_child(avatar)
	avatar.position = Vector3(0, 0.05, 4.2)
	var buggy := Buggy.new()
	arena.add_child(buggy)
	buggy.position = Vector3(0,3,0)
	await _frames(4)
	_check(buggy.park_near(avatar), "finds a level four-corner spawn")
	await _frames(4)
	_check(not buggy.mount(avatar), "won't board from too far away")
	avatar.position = buggy.position + Vector3(2.5,-0.17,0)
	var divider := _box(arena, buggy.position + Vector3(1.4,0.65,0), Vector3(0.12,2,1.0))
	await _frames(3)
	_check(not buggy.mount(avatar), "won't board through a wall")
	divider.queue_free()
	await _frames(3)
	_check(buggy.mount(avatar) and avatar.collision_layer == 0 and avatar.collision_mask == 0,
		"boards and suspends avatar collisions")
	_check(not buggy.mount(avatar) and buggy.driver_active(), "no double board")
	var wall := _box(arena, Vector3(0,0.85,-6), Vector3(8,2,0.30))
	await _frames(2)
	buggy.drive_axes(1.0,0.0)
	await _frames(45)
	_check(buggy.position.z < -0.25 and buggy.speed_kmh() > 7.92, "forward acceleration moves the car")
	_check(avatar.global_position.distance_to(buggy.camera_anchor().origin) < 0.1, "camera and rider follow the moving car")
	_check(not buggy.dismount(), "won't eject at speed")
	await _frames(88)
	_check(buggy.position.z >= -4.8 and buggy.position.z < -3.6 and buggy.speed_kmh() < 4.0,
		"terrain wall blocks and slows the vehicle instead of tunneling")
	wall.queue_free()
	var z0 := buggy.position.z
	buggy.drive_axes(-1.0,0.0)
	await _frames(46)
	_check(buggy.position.z > z0 + 0.3, "reverse moves away from the wall")
	var yaw := buggy.rotation.y
	buggy.drive_axes(1.0,1.0)
	await _frames(36)
	_check(absf(angle_difference(yaw, buggy.rotation.y)) > 0.12, "steering changes heading while moving")
	buggy.drive_axes(0.0,0.0,true)
	await _frames(20)
	_check(buggy.speed_kmh() < 0.5, "parking brake brings buggy to rest")
	_check(buggy.dismount() and avatar.collision_layer == 2 and avatar.collision_mask == 1
		and avatar.global_position.distance_to(buggy.global_position) > 1.3, "safe side exit restores collisions")
	_check(buggy.mount(avatar), "can board again after exiting")
	buggy.abort_drive(Vector3(7,0.05,4))
	_check(not buggy.driver_active() and avatar.collision_layer == 2 and avatar.position.is_equal_approx(Vector3(7,0.05,4)),
		"transition restores valid feet position and collisions")
	await _frames(3)
	var parked_at := buggy.position
	terrain.queue_free()
	await _frames(10)
	_check(parked_at.is_equal_approx(buggy.position), "an empty buggy stays parked when its terrain chunk unloads")
	arena.queue_free()
	print("MCPY_CITY_BUGGY_OK=", _fail == 0)
	quit(_fail)
