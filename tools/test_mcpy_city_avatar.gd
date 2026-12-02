extends SceneTree

const Avatar := preload("res://scripts/kit/mcpy_city_avatar.gd")
const Realm := preload("res://scripts/mcpy_realm.gd")
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(condition: bool, label: String) -> void:
	print("MCPY_CITY_AVATAR ", "OK " if condition else "FAIL ", label)
	if not condition:
		failures += 1

func _body(parent: Node, at: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	body.add_child(collider)
	body.position = at
	parent.add_child(body)
	return body

func _v(realm: CanvasLayer) -> void:
	var key := InputEventKey.new()
	key.physical_keycode = KEY_V
	key.pressed = true
	realm._input(key)

func _run() -> void:
	var original := Avatar.new()
	root.add_child(original)
	original.setup(null)
	_check(original._fallback is Humanoid and original.model_id.is_empty(), "no city assets builds original character")
	for i in 16:
		original.animate(0.05, Vector3(0,-3,-9), false, false, true, 0)
	_check(original.rotation.x < -0.9 and original.position.z > 0.5, "glide tilts about torso")
	for i in 16:
		original.animate(0.05, Vector3(0,0,-4.5), true, false, false, 0)
	_check(absf(original.rotation.x) < 0.02 and original._fallback.anim == "walk", "landing returns to articulated walk")

	var city: Node = load("res://main.tscn").instantiate()
	root.add_child(city)
	for i in 350:
		if city._started: break
		await process_frame
	_check(city._started, "main scene launched")
	if not city._started:
		quit(1)
		return
	var realm: CanvasLayer = city.mcpy_realm
	realm.enter()
	for i in 700:
		if realm._spawned: break
		await process_frame
		OS.delay_msec(4)
	_check(realm.inside and realm._spawned and paused, "main portal and world spawn")
	if not realm._spawned:
		quit(1)
		return
	var avatar: Node3D = realm._city_avatar
	if FileAccess.file_exists("res://gamedata/sa/models/fam1.json"):
		_check(avatar.model_id in ["player","cj","fam1"] and avatar._animator != null, "installed skinned city model loaded: " + avatar.model_id)
	else:
		_check(avatar._fallback != null, "main scene loads fallback without installation")

	for i in 65:
		await physics_frame
	print("MCPY_CITY_AVATAR starting buggy parked: ", realm._buggy_parked, " at ", realm._buggy.position)

	# Controlled geometry in the realm viewport, above terrain.
	var feet := Vector3(6, 133, 6)
	var floor_body := _body(realm._view, feet + Vector3(0,-0.3,0), Vector3(28,0.6,28))
	realm._avatar.position = feet
	realm._avatar.velocity = Vector3.ZERO
	realm._avatar.rotation = Vector3.ZERO
	realm._eye.rotation = Vector3.ZERO
	for i in 4:
		await physics_frame
	_check(realm._third_person and avatar.visible and realm._eye.global_position.distance_to(realm._avatar_eye()) > 3.5, "default shoulder camera displays city avatar")
	_v(realm)
	await physics_frame
	await physics_frame
	_check(not avatar.visible and realm._eye.global_position.distance_to(realm._avatar_eye()) < 0.001, "V switches to eye and hides own body")
	_v(realm)
	await physics_frame
	await physics_frame

	var aim: Vector3 = realm._avatar_eye()
	var target := _body(realm._view, aim + Vector3(0.62,0.24,-3), Vector3(0.6,0.9,0.6))
	await physics_frame
	await physics_frame
	_check(realm._aim_hit(6,1).get("collider") == target, "camera center ray selects block")
	_check(realm._aim_hit(2.6,1).is_empty(), "shoulder camera does not extend reach")
	var wall := _body(realm._view, aim + Vector3(0.2,0.08,-0.9), Vector3(0.28,0.65,0.3))
	await physics_frame
	await physics_frame
	_check(realm._aim_hit(6,1).is_empty(), "avatar line of sight rejects reaching around cover")
	wall.queue_free()
	target.queue_free()
	var rear := _body(realm._view, aim + Vector3(0.13,0.055,0.86), Vector3(1,1.5,0.25))
	await physics_frame
	await physics_frame
	_check(realm._eye.global_position.distance_to(realm._avatar_eye()) < 1.0 and not avatar.visible, "wall shortens chase arm and hides occluding body")
	rear.queue_free()

	# Drive from a level patch, then verify leaving the portal restores layer/mask.
	if realm._buggy_parked:
		realm._buggy.position = feet + Vector3(0, 1, -3.0)
	else:
		realm._park_retry = 0
		await physics_frame
		await physics_frame
	_check(realm._buggy_parked, "buggy finds and renders on level patch")
	for i in 36:
		await physics_frame
	realm._avatar.position = Vector3(realm._buggy.position.x + 1.5, feet.y + 0.025, realm._buggy.position.z)
	realm._avatar.velocity = Vector3.ZERO
	for i in 16:
		await physics_frame
	realm._interact_pending = true
	await physics_frame
	await physics_frame
	_check(realm._is_driving() and realm._avatar.collision_layer == 0, "grounded E interaction boards buggy")
	realm.leave()
	_check(not paused and not realm._is_driving() and realm._avatar.collision_layer == 2 and realm._avatar.collision_mask == 1, "F6 leave releases vehicle and restores city")
	floor_body.queue_free()
	quit(1 if failures else 0)
