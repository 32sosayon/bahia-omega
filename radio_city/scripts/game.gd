extends Node3D

const PlayerCar = preload("res://radio_city/scripts/player_car.gd")
const Pedestrian = preload("res://radio_city/scripts/pedestrian.gd")
const MissionManager = preload("res://radio_city/scripts/mission_manager.gd")

var car: RigidBody3D
var mission_manager: Node
var city_root: Node3D
var environment: Environment
var sun: DirectionalLight3D
var camera: Camera3D
var objective_label: Label
var stats_label: Label
var hint_label: Label
var toast_label: Label
var toast_timer := 0.0
var cycle_time := 0.18
var elapsed := 0.0
var marker: MeshInstance3D
var garage_position := Vector3(4.0, 0.0, 4.0)


func _ready() -> void:
	_setup_input()
	_build_lighting()
	_build_city()
	_spawn_player()
	var barrios := preload("res://radio_city/mareas/barrios.gd").new()
	barrios.driver = car
	add_child(barrios)
	_spawn_pedestrians()
	_spawn_traffic()
	_build_hud()
	_build_marker()
	print("Costa Nácar listo · W/S conducir · E encargo · U taller")
	if OS.get_cmdline_user_args().has("--selftest"):
		_run_selftest()


func _process(delta: float) -> void:
	elapsed += delta
	_update_day_cycle(delta)
	_update_camera(delta)
	_update_hud(delta)
	if Input.is_action_just_pressed("interact"):
		mission_manager.interact(car.global_position)
	if Input.is_action_just_pressed("upgrade") and car.global_position.distance_to(garage_position) < 7.0:
		mission_manager.buy_engine_upgrade(car)
	if Input.is_action_just_pressed("reset_car"):
		_reset_car()
	if is_instance_valid(marker):
		var target: Vector3 = mission_manager.target_position()
		marker.global_position = Vector3(target.x, 0.28 + sin(elapsed * 2.3) * 0.08, target.z)
		marker.rotate_y(delta * 0.8)


func _setup_input() -> void:
	_add_key_action("accelerate", KEY_W)
	_add_key_action("reverse", KEY_S)
	_add_key_action("steer_left", KEY_A)
	_add_key_action("steer_right", KEY_D)
	_add_key_action("brake", KEY_SPACE)
	_add_key_action("handbrake", KEY_SHIFT)
	_add_key_action("interact", KEY_E, true)
	_add_key_action("upgrade", KEY_U, true)
	_add_key_action("reset_car", KEY_R, true)


func _add_key_action(action_name: String, key: Key, just_pressed := false) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	InputMap.action_add_event(action_name, event)


func _build_lighting() -> void:
	var world := WorldEnvironment.new()
	environment = Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.025, 0.12, 0.17)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.35, 0.53, 0.56)
	environment.ambient_light_energy = 0.8
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.fog_enabled = true
	environment.fog_light_color = Color(0.21, 0.39, 0.42)
	environment.fog_density = 0.003
	world.environment = environment
	add_child(world)

	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -28, 0)
	sun.light_color = Color(1.0, 0.79, 0.56)
	sun.light_energy = 1.0
	sun.shadow_enabled = true
	add_child(sun)


func _build_city() -> void:
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	var import_error := document.append_from_file("res://radio_city/assets/costa_nacar.glb", state)
	if import_error == OK:
		city_root = document.generate_scene(state) as Node3D
		city_root.name = "CostaNacar_BlendScene"
		add_child(city_root)
	else:
		push_warning("No se encontró assets/costa_nacar.glb; se mantiene el suelo de respaldo.")

	var floor_body := StaticBody3D.new()
	floor_body.name = "Island ground collision"
	floor_body.collision_layer = 1
	floor_body.collision_mask = 1
	var floor_shape := BoxShape3D.new()
	floor_shape.size = Vector3(160, 0.8, 160)
	var floor_collision := CollisionShape3D.new()
	floor_collision.shape = floor_shape
	floor_collision.position.y = -0.42
	floor_body.add_child(floor_collision)
	add_child(floor_body)

	_add_building_colliders()
	_add_water_visual()


func _add_building_colliders() -> void:
	var file := FileAccess.open("res://radio_city/assets/buildings.json", FileAccess.READ)
	if file == null:
		return
	var records: Variant = JSON.parse_string(file.get_as_text())
	if not records is Array:
		return
	for record in records:
		if not record is Dictionary:
			continue
		var p: Array = record.get("position", [0, 0, 0])
		var s: Array = record.get("size", [8, 10, 8])
		if p.size() < 3 or s.size() < 3:
			continue
		var body := StaticBody3D.new()
		body.name = str(record.get("name", "Building")) + "_collision"
		var shape := BoxShape3D.new()
		shape.size = Vector3(float(s[0]), float(s[1]), float(s[2]))
		var collision := CollisionShape3D.new()
		collision.shape = shape
		body.position = Vector3(float(p[0]), float(p[1]), float(p[2]))
		body.add_child(collision)
		add_child(body)


func _add_water_visual() -> void:
	for center_z in [-54.0, 76.0]:
		var water := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(160, 0.16, 8)
		water.mesh = mesh
		water.position = Vector3(0, 0.03, center_z)
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(0.02, 0.34, 0.39)
		material.metallic = 0.23
		material.roughness = 0.24
		water.material_override = material
		add_child(water)


func _spawn_player() -> void:
	car = RigidBody3D.new()
	car.name = "Player electric utility coupe"
	car.set_script(PlayerCar)
	car.position = Vector3(0, 1.25, 0)
	add_child(car)
	mission_manager = MissionManager.new()
	mission_manager.name = "Career and missions"
	add_child(mission_manager)
	mission_manager.apply_engine_level(car)
	mission_manager.toast.connect(_show_toast)

	camera = Camera3D.new()
	camera.name = "Chase camera"
	camera.current = true
	camera.fov = 72.0
	add_child(camera)
	camera.global_position = Vector3(0, 5.2, 9.0)
	camera.look_at(Vector3(0, 0.8, 0), Vector3.UP)


func _spawn_pedestrians() -> void:
	var routes: Array[PackedVector3Array] = [
		PackedVector3Array([Vector3(-7, 0, 3), Vector3(-7, 0, 27), Vector3(-13, 0, 27), Vector3(-13, 0, 3)]),
		PackedVector3Array([Vector3(8, 0, -4), Vector3(27, 0, -4), Vector3(27, 0, 4), Vector3(8, 0, 4)]),
		PackedVector3Array([Vector3(-60, 0, -27), Vector3(-37, 0, -27), Vector3(-37, 0, -37), Vector3(-60, 0, -37)]),
		PackedVector3Array([Vector3(35, 0, 27), Vector3(60, 0, 27), Vector3(60, 0, 37), Vector3(35, 0, 37)]),
		PackedVector3Array([Vector3(-28, 0, 5), Vector3(-5, 0, 5), Vector3(-5, 0, 12), Vector3(-28, 0, 12)]),
		PackedVector3Array([Vector3(35, 0, -60), Vector3(35, 0, -38), Vector3(41, 0, -38), Vector3(41, 0, -60)])
	]
	var palette := [
		Color(0.95, 0.48, 0.23), Color(0.2, 0.72, 0.67),
		Color(0.79, 0.72, 0.35), Color(0.53, 0.44, 0.77),
		Color(0.83, 0.82, 0.7), Color(0.31, 0.55, 0.82)
	]
	for i in range(routes.size()):
		var pedestrian := CharacterBody3D.new()
		pedestrian.name = "Resident_%02d" % i
		pedestrian.set_script(Pedestrian)
		pedestrian.route = routes[i]
		pedestrian.route_index = i % routes[i].size()
		pedestrian.walk_speed = 1.45 + float(i % 3) * 0.34
		pedestrian.shirt_color = palette[i % palette.size()]
		pedestrian.position = routes[i][pedestrian.route_index]
		add_child(pedestrian)


func _spawn_traffic() -> void:
	var route := PackedVector3Array([
		Vector3(-64, 0, -64), Vector3(64, 0, -64),
		Vector3(64, 0, 64), Vector3(-64, 0, 64)
	])
	for i in range(4):
		var traffic_car := RigidBody3D.new()
		traffic_car.name = "Autonomous_taxi_%02d" % i
		traffic_car.set_script(PlayerCar)
		traffic_car.ai_enabled = true
		traffic_car.ai_route = route
		traffic_car.ai_route_index = i
		traffic_car.ai_cruise_speed = 8.5 + float(i % 2) * 1.2
		traffic_car.position = route[i] + Vector3(0, 1.25, 0)
		add_child(traffic_car)


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.name = "Driving HUD"
	add_child(layer)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(root)

	var panel := PanelContainer.new()
	panel.position = Vector2(22, 20)
	panel.custom_minimum_size = Vector2(390, 116)
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.018, 0.055, 0.075, 0.82)
	panel_style.border_color = Color(0.15, 0.69, 0.67, 0.85)
	panel_style.set_border_width_all(1)
	panel_style.set_corner_radius_all(10)
	panel.add_theme_stylebox_override("panel", panel_style)
	root.add_child(panel)

	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 4)
	panel.add_child(stack)
	objective_label = _new_label(19, Color(0.57, 0.95, 0.87))
	stats_label = _new_label(15, Color(0.93, 0.91, 0.79))
	stack.add_child(objective_label)
	stack.add_child(stats_label)

	hint_label = _new_label(17, Color(1.0, 0.78, 0.36))
	hint_label.position = Vector2(22, 152)
	root.add_child(hint_label)
	toast_label = _new_label(18, Color(1.0, 0.9, 0.62))
	toast_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	toast_label.position = Vector2(-360, -92)
	toast_label.custom_minimum_size = Vector2(720, 42)
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(toast_label)

	var controls := _new_label(13, Color(0.83, 0.89, 0.86, 0.8))
	controls.text = "WASD conducir   ·   ESPACIO frenar   ·   MAYÚS derrapar   ·   E encargo   ·   U motor   ·   R recolocar"
	controls.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	controls.position = Vector2(20, -34)
	root.add_child(controls)


func _new_label(font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0.015, 0.025, 0.03, 0.95))
	label.add_theme_constant_override("outline_size", 4)
	return label


func _build_marker() -> void:
	marker = MeshInstance3D.new()
	marker.name = "Delivery beacon"
	var ring := TorusMesh.new()
	ring.inner_radius = 1.9
	ring.outer_radius = 2.25
	ring.rings = 24
	ring.ring_segments = 10
	marker.mesh = ring
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.15, 0.94, 0.73, 0.9)
	mat.emission_enabled = true
	mat.emission = Color(0.06, 0.85, 0.67)
	mat.emission_energy_multiplier = 1.5
	marker.material_override = mat
	marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(marker)


func _update_camera(delta: float) -> void:
	if not is_instance_valid(car) or not is_instance_valid(camera):
		return
	var target := car.global_position + Vector3.UP * 1.0
	var behind := car.global_basis.z * 8.5
	var desired := car.global_position + behind + Vector3.UP * 4.2
	camera.global_position = camera.global_position.lerp(desired, 1.0 - exp(-delta * 4.2))
	camera.look_at(target, Vector3.UP)


func _update_day_cycle(delta: float) -> void:
	cycle_time = fposmod(cycle_time + delta / 300.0, 1.0)
	var daylight := 0.17 + 0.83 * maxf(0.0, sin(cycle_time * TAU))
	sun.light_energy = lerpf(0.08, 1.2, daylight)
	sun.rotation_degrees.x = -18.0 - daylight * 48.0
	environment.background_color = Color(0.018, 0.065, 0.12).lerp(Color(0.64, 0.36, 0.20), daylight)
	environment.ambient_light_color = Color(0.08, 0.16, 0.23).lerp(Color(0.69, 0.72, 0.62), daylight)


func _update_hud(delta: float) -> void:
	if not is_instance_valid(car) or not is_instance_valid(mission_manager):
		return
	objective_label.text = mission_manager.objective_text()
	stats_label.text = "%03d km/h     %d CR     ENTREGAS %02d     MOTOR %d" % [
		int(car.speed_kmh), mission_manager.credits, mission_manager.completed, mission_manager.engine_level
	]
	hint_label.text = mission_manager.interaction_hint(car.global_position)
	if toast_timer > 0.0:
		toast_timer -= delta
		if toast_timer <= 0.0:
			toast_label.text = ""


func _show_toast(message: String) -> void:
	toast_label.text = message
	toast_timer = 4.0


func _reset_car() -> void:
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	car.global_position = Vector3(0, 1.25, 0)
	car.global_rotation = Vector3.ZERO


func _run_selftest() -> void:
	var residents := 0
	var taxis := 0
	for child in get_children():
		if child.name.begins_with("Resident_"):
			residents += 1
		elif child.name.begins_with("Autonomous_taxi_"):
			taxis += 1
	var checks_ok: bool = (
		city_root != null
		and city_root.get_child_count() >= 8
		and mission_manager.contracts.size() >= 5
		and residents >= 6
		and taxis >= 4
		and car.global_position.y > 0.2
		and car.global_position.y < 5.0
	)
	if checks_ok:
		mission_manager.interact(Vector3.ZERO)
		checks_ok = mission_manager.active
		mission_manager.active = false
	if checks_ok:
		print("SELFTEST OK · escenario, coche, peatones, tráfico, encargos y mod JSON")
		get_tree().quit(0)
	else:
		push_error("SELFTEST FAIL · revisa GLB, suspensión, población o encargos.")
		get_tree().quit(1)
