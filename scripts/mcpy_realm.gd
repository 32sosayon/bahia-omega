extends CanvasLayer
## A self-contained world in its own viewport. The city is paused, not reloaded.

const Elytra := preload("res://scripts/kit/elytra_flight.gd")
const NBT := preload("res://scripts/mcpy_chunk_io.gd")
const EXPORT := "user://mcpy_export"
const IMPORT := "user://mcpy_import"

var city: Node
var inside := false
var _previous_pause := false
var _previous_mouse := Input.MOUSE_MODE_CAPTURED
var _container: SubViewportContainer
var _view: SubViewport
var _world: VoxelWorld
var _population: Node
var _elytra := Elytra.new()
var _avatar: CharacterBody3D
var _eye: Camera3D
var _info: Label
var _note: Label
var _leave: Button
var _palette := Blocks.build_palette()
var _selection := 4
var _spawned := false
var _spawn_cell := Vector2i(7, 7)
var _note_until := 0
var _save_t := 0.0

func setup(owner_city: Node) -> void:
	city = owner_city
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()

func _build() -> void:
	_container = SubViewportContainer.new()
	_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_container.stretch = true
	add_child(_container)
	_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_view = SubViewport.new()
	_view.own_world_3d = true
	_view.gui_disable_input = true
	_view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	_container.add_child(_view)

	_world = VoxelWorld.new()
	_world.source_save = ProjectSettings.globalize_path(IMPORT)
	if not DirAccess.dir_exists_absolute(_world.source_save) and FileAccess.file_exists("res://mcpy_sample/0/0/c.0.0.dat"):
		_world.source_save = ProjectSettings.globalize_path("res://mcpy_sample")
	for opt in OS.get_cmdline_user_args():
		if opt.begins_with("--mcpy-save="):
			_world.source_save = opt.substr(12)
			_world.realm_edits_path = "user://mcpy_edits_%s.json" % _world.source_save.md5_text().substr(0, 10)
	# Never write into the source clone's world when experimenting.
	if _world.realm_edits_path == "user://mcpy_realm_edits.json":
		_world.realm_edits_path = "user://mcpy_edits_default.json"
	if _world.source_save.ends_with("/mcpy_sample") and FileAccess.file_exists(_world.source_save.path_join(NBT.relative_path(Vector2i(1,-1)))):
		_spawn_cell = Vector2i(22, -13)
	_view.add_child(_world)

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#9cbad8")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#eaded0")
	env.ambient_light_energy = 0.53
	env.fog_enabled = true
	env.fog_density = 0.008
	env.fog_light_color = Color("#b5c3ce")
	var wenv := WorldEnvironment.new()
	wenv.environment = env
	_view.add_child(wenv)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -35, 0)
	sun.light_color = Color("#fff0d3")
	sun.light_energy = 1.05
	sun.shadow_enabled = false
	_view.add_child(sun)

	_avatar = CharacterBody3D.new()
	_avatar.collision_layer = 2
	_avatar.collision_mask = 1
	_avatar.position = Vector3(_spawn_cell.x + 0.5, 90, _spawn_cell.y + 0.5)
	var hull := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.30
	capsule.height = 1.70
	hull.shape = capsule
	hull.position.y = 0.85
	_avatar.add_child(hull)
	_eye = Camera3D.new()
	_eye.position.y = 1.53
	_eye.fov = 75
	_eye.near = 0.08
	_eye.far = 120
	_avatar.add_child(_eye)
	_view.add_child(_avatar)
	_eye.current = true
	_population = preload("res://scripts/mcpy_mob_population.gd").new()
	_population.setup(_world, _avatar)
	_view.add_child(_population)

	_info = Label.new()
	_info.position = Vector2(24, 16)
	_info.add_theme_font_size_override("font_size", 17)
	_style(_info)
	_info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_info)
	_note = Label.new()
	_note.position = Vector2(24, 112)
	_note.add_theme_font_size_override("font_size", 17)
	_style(_note)
	_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_note)
	var aim := Label.new()
	add_child(aim)
	aim.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	aim.text = "+"
	aim.position -= Vector2(6, 14)
	aim.add_theme_font_size_override("font_size", 22)
	_style(aim)
	aim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_leave = Button.new()
	_leave.text = "Volver a San Andreas · F6"
	add_child(_leave)
	_leave.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_leave.offset_left = -240
	_leave.offset_right = -18
	_leave.offset_top = 18
	_leave.offset_bottom = 50
	_leave.pressed.connect(leave)

func _style(label: Label) -> void:
	label.add_theme_color_override("font_color", Color("#fff2dc"))
	label.add_theme_color_override("font_outline_color", Color("#172020"))
	label.add_theme_constant_override("outline_size", 8)

func enter() -> void:
	if inside or city == null or not city._started or get_tree().paused:
		return
	if city.aircraft != null and city.aircraft.is_piloting():
		city.toast("Aterriza antes de cambiar de mundo.")
		return
	if _container == null:
		_build()
	inside = true
	_previous_pause = get_tree().paused
	_previous_mouse = Input.mouse_mode
	get_tree().paused = true
	_container.process_mode = Node.PROCESS_MODE_ALWAYS
	show()
	if _spawned:
		_population.set_active(true)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_refresh()

func leave() -> void:
	if not inside:
		return
	_world.save_edits()
	_elytra.cancel()
	_population.set_active(false)
	inside = false
	hide()
	_container.process_mode = Node.PROCESS_MODE_DISABLED
	get_tree().paused = _previous_pause
	Input.mouse_mode = _previous_mouse

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F6 and not event.shift_pressed:
		if inside:
			leave()
		else:
			enter()
		if inside or not get_tree().paused:
			get_viewport().set_input_as_handled()
		return
	if not inside:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_avatar.rotate_y(-event.relative.x * 0.0023)
		_eye.rotation.x = clampf(_eye.rotation.x - event.relative.y * 0.0023, -1.45, 1.45)
	elif event is InputEventMouseButton and event.pressed:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			return
		if event.button_index == MOUSE_BUTTON_LEFT:
			_edit(false)
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			_edit(true)
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_cycle(1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_cycle(-1)
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_ESCAPE:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else Input.MOUSE_MODE_CAPTURED
			KEY_BRACKETLEFT, KEY_PAGEUP:
				_cycle(-10 if event.shift_pressed else -1)
			KEY_BRACKETRIGHT, KEY_PAGEDOWN:
				_cycle(10 if event.shift_pressed else 1)
			KEY_N:
				_elytra.toggle(_avatar.is_on_floor(), _avatar.velocity.y)
				_refresh()
			KEY_SPACE:
				if event.shift_pressed and _elytra.active:
					_elytra.request_boost()
					_refresh()
			KEY_F7:
				var k := VoxelWorld.chunk_of(Vector3i(_avatar.position.floor()))
				_notify("Sector exportado a mcpy_export/" if _world.export_chunk(k, EXPORT) == OK else "El sector aún no se pudo exportar.")
	get_viewport().set_input_as_handled()

func _cycle(dir: int) -> void:
	_selection = posmod(_selection + dir, _palette.size())
	_refresh()

func _physics_process(delta: float) -> void:
	if not inside:
		return
	_world.update_around(_avatar.position)
	if not _spawned:
		if not _world.is_ready_at(_avatar.position):
			return
		_reset_spawn()
		_spawned = true
		_population.set_active(true)
		_refresh()
		return
	var move := Vector2(
		float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
	).limit_length()
	var dir := _avatar.basis * Vector3(move.x, 0, move.y)
	var speed := 6.7 if Input.is_physical_key_pressed(KEY_SHIFT) else 4.5
	if _elytra.active:
		_avatar.velocity = _elytra.step(_avatar.velocity, -_eye.global_basis.z, delta)
		_avatar.move_and_slide()
		if _avatar.is_on_floor():
			_elytra.land()
			_refresh()
		if _avatar.position.y < -8:
			_elytra.land()
			_reset_spawn()
		return
	_avatar.velocity.x = move_toward(_avatar.velocity.x, dir.x * speed, delta * 25)
	_avatar.velocity.z = move_toward(_avatar.velocity.z, dir.z * speed, delta * 25)
	if not _avatar.is_on_floor():
		_avatar.velocity.y -= 17 * delta
	elif Input.is_physical_key_pressed(KEY_SPACE):
		_avatar.velocity.y = 5.8
	_avatar.move_and_slide()
	if _avatar.position.y < -8:
		_reset_spawn()
	_save_t += delta
	if _save_t > 2.0:
		_save_t = 0.0
		_world.save_edits()
	if _note.visible and Time.get_ticks_msec() > _note_until:
		_note.hide()

func _reset_spawn() -> void:
	for y in range(127, 0, -1):
		var id := _world.get_block(Vector3i(_spawn_cell.x, y, _spawn_cell.y))
		if id != Blocks.AIR and Blocks.shape_name(id) not in Blocks.NON_SOLID:
			_avatar.position = Vector3(_spawn_cell.x + 0.5, y + 1.08, _spawn_cell.y + 0.5)
			_avatar.velocity = Vector3.ZERO
			return
	_avatar.position = Vector3(_spawn_cell.x + 0.5, 25, _spawn_cell.y + 0.5)
	_avatar.velocity = Vector3.ZERO

func _edit(place: bool) -> void:
	if not _spawned:
		return
	var from := _eye.global_position
	var to := from - _eye.global_basis.z * 6.0
	var rq := PhysicsRayQueryParameters3D.create(from, to, 1 | Blocks.PICK_LAYER)
	rq.collide_with_areas = true
	rq.exclude = [_avatar.get_rid()]
	var hit := _avatar.get_world_3d().direct_space_state.intersect_ray(rq)
	if hit.is_empty():
		return
	var point: Vector3 = hit["position"]
	var normal: Vector3 = hit["normal"]
	var took: Variant = hit["collider"]
	var offset := point - normal * 0.03
	var block := Vector3i(offset.floor())
	if is_instance_valid(took) and took.has_meta("mcpy_tile"):
		block = took.get_meta("mcpy_tile")
	if place:
		var out := block + Vector3i(normal.round())
		if _world.get_block(out) != Blocks.AIR:
			return
		var body := AABB(_avatar.position - Vector3(0.31,0,0.31), Vector3(0.62,1.72,0.62))
		if body.intersects(AABB(Vector3(out), Vector3.ONE)):
			return
		_world.set_block(out, _palette[_selection])
	elif Blocks.breakable(_world.get_block(block)):
		_world.set_block(block, Blocks.AIR)

func _refresh() -> void:
	if _info == null:
		return
	var name: String = Blocks.NAMES[_palette[_selection]]
	_info.text = "MUNDO MCPY %s\nBloque %02d/%02d · %s\n[WASD] caminar  [Espacio] saltar  [Rueda / RePág] elegir  [Clic] picar / colocar\n[N] élitras  [Mayús+Espacio] cohete (%d)  [F7] exportar  [F6] volver" % ["· CARGANDO" if not _spawned else ("· PLANEANDO" if _elytra.active else ""), _selection + 1, _palette.size(), name, _elytra.rockets]

func _notify(text: String) -> void:
	_note.text = text
	_note.show()
	_note_until = Time.get_ticks_msec() + 3500
