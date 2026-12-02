extends SceneTree
const Controls := preload("res://scripts/kit/mcpy_controls.gd")
const Profile := preload("res://scripts/kit/voxel_profile.gd")
const Realm := preload("res://scripts/mcpy_realm.gd")
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, description: String) -> void:
	if not ok:
		failures += 1
		push_error(description)

func _key(code: Key, pressed: bool = true) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	return event

func _run() -> void:
	var input := Controls.new()
	input.press_forward(1000)
	_check(not input.sprinting(true, false), "Un toque no activa carrera")
	input.release_forward()
	input.press_forward(1330)
	_check(input.sprinting(true, false) and not input.sprinting(false, false), "Dos toques dentro de 350 ms activan solo avance")
	input.release_forward()
	_check(not input.sprinting(true, false), "Soltar avance corta carrera")
	input.press_forward(1800)
	_check(not input.sprinting(true, false), "Dos toques fuera de plazo no activan carrera")
	var fov := Controls.eased_fov(75, true, false, 1.0 / 60.0)
	_check(fov > 75 and fov < 86.25, "La aceleración de FOV es gradual")
	_check(Controls.eased_fov(fov, false, false, 1.0 / 60.0) < fov, "La vuelta de FOV es gradual")
	_check(Controls.slot_index(10, 4, 84) == 12 and Controls.slot_index(83, 9, 84) == 83, "Página y ranuras no disponibles")
	var city: Node = load("res://main.tscn").instantiate()
	root.add_child(city)
	for i in 300:
		if city._started: break
		await process_frame
	if not city._started:
		push_error("No inició el juego base")
		quit(2)
		return
	var realm: Node = city.mcpy_realm
	Profile.set_block_index(9)
	realm.enter()
	for i in 700:
		if realm._spawned: break
		await process_frame
		OS.delay_msec(3)
	_check(realm._spawned and paused, "F6 abre el mundo aislado")
	if not realm._spawned:
		quit(3)
		return
	_check(realm._slots.size() == 9 and realm._selection == 9, "HUD de 9 ranuras respeta selección de ciudad")
	realm._input(_key(KEY_4))
	_check(realm._selection == 12 and Profile.block_index() == 12, "Tecla física cambia la ranura compartida")
	realm.set_physics_process(false)
	var position: Vector3 = realm._avatar.global_position
	var cell := Vector3i(position.floor()) + Vector3i(1, 3, 0)
	realm._world.set_block(cell, Blocks.MCPY_OFFSET + 44)
	await physics_frame
	await physics_frame
	realm._eye.global_transform = Transform3D(Basis.IDENTITY, Vector3(cell) + Vector3(.5, .3, 3.5))
	realm._update_target(true)
	_check(realm._target_outline.visible and realm._target_hit.get("block") == cell and realm._target_outline.scale.y < .6, "Contorno sigue el volumen real de la losa")
	realm._update_target(false)
	_check(not realm._target_outline.visible and realm._target_hit.is_empty(), "Sin cursor capturado no enfoca ni edita")
	realm.leave()
	_check(not paused and not realm.inside, "F6 vuelve al mundo urbano")
	print("MCPY_CONTROLS_OK=", failures == 0, " failures=", failures)
	quit(1 if failures else 0)
