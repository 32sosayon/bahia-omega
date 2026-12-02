extends CanvasLayer
## A self-contained world in its own viewport. The city is paused, not reloaded.

const CityBuggy := preload("res://scripts/kit/mcpy_city_buggy.gd")
const VoxelLook := preload("res://scripts/kit/voxel_avatar.gd")
const SkinAtlas := preload("res://scripts/kit/voxel_skin_atlas.gd")
const CityAvatar := preload("res://scripts/kit/mcpy_city_avatar.gd")
const Elytra := preload("res://scripts/kit/elytra_flight.gd")
const Controls := preload("res://scripts/kit/mcpy_controls.gd")
const Inventory := preload("res://scripts/kit/voxel_inventory.gd")
const Profile := preload("res://scripts/kit/voxel_profile.gd")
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
var _city_avatar: Node3D
var _realm_voxel: Node3D
var _realm_use_voxel := false
var _third_person := true
var _buggy: CharacterBody3D
var _buggy_parked := false
var _park_retry := 0.0
var _interact_pending := false
var _safe_feet := Vector3.ZERO
const EYE_HEIGHT := 1.53
const CAMERA_ARM := Vector3(0.62, 0.24, 3.85)
var _info: Label
var _note: Label
var _leave: Button
var _palette := Blocks.build_palette()
var _selection := 4
var _spawned := false
var _spawn_cell := Vector2i(7, 7)
var _note_until := 0
var _save_t := 0.0
var _controls := Controls.new()
var _hotbar: HBoxContainer
var _slots: Array[PanelContainer] = []
var _slot_labels: Array[Label] = []
var _target_outline: MeshInstance3D
var _target_hit: Dictionary = {}
var _outline_bounds: Dictionary = {}
var _pending_edit := 0
var _wall_blocked := false
var _jump_until := -1
var _realm_hp := 100.0
var _hurt_cooldown := 0.0
var _craft_help := false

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
	_avatar.floor_snap_length = .22
	_avatar.position = Vector3(_spawn_cell.x + 0.5, 90, _spawn_cell.y + 0.5)
	var hull := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.30
	capsule.height = 1.70
	hull.shape = capsule
	hull.position.y = 0.85
	_avatar.add_child(hull)
	_eye = Camera3D.new()
	_eye.position.y = EYE_HEIGHT
	_eye.fov = Controls.BASE_FOV
	_eye.near = 0.08
	_eye.far = 120
	_avatar.add_child(_eye)
	_view.add_child(_avatar)
	_eye.current = true
	_city_avatar = CityAvatar.new()
	_avatar.add_child(_city_avatar)
	_city_avatar.setup(city.player.assets if city.get("player") != null else null)
	_city_avatar.visible = _third_person
	_buggy = CityBuggy.new()
	_buggy.position = Vector3(0, -80, 0)
	_view.add_child(_buggy)
	_buggy.hide()
	_buggy.set_physics_process(false)
	_build_target_outline()
	_population = preload("res://scripts/mcpy_mob_population.gd").new()
	_population.setup(_world, _avatar)
	_view.add_child(_population)
	_population.avatar_damaged.connect(_on_creature_damage)
	_population.creature_defeated.connect(_on_creature_defeated)

	_info = Label.new()
	_info.position = Vector2(24, 16)
	_info.add_theme_font_size_override("font_size", 17)
	_style(_info)
	_info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_info)
	_note = Label.new()
	_note.position = Vector2(24, 128)
	_note.add_theme_font_size_override("font_size", 17)
	_style(_note)
	_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_note)
	var aim := Label.new()
	add_child(aim)
	aim.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	aim.text = "+"
	aim.offset_left = -16
	aim.offset_top = -16
	aim.offset_right = 16
	aim.offset_bottom = 16
	aim.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	aim.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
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
	_build_hotbar()

func _build_hotbar() -> void:
	var layout := CenterContainer.new()
	add_child(layout)
	layout.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	layout.offset_top = -73
	layout.offset_bottom = -12
	layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hotbar = HBoxContainer.new()
	_hotbar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout.add_child(_hotbar)
	for i in Controls.SLOT_COUNT:
		var card := PanelContainer.new()
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.custom_minimum_size = Vector2(54, 62)
		_hotbar.add_child(card)
		_slots.append(card)
		var label := Label.new()
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", 12)
		_style(label)
		card.add_child(label)
		_slot_labels.append(label)

func _redraw_hotbar() -> void:
	var start := _selection - posmod(_selection, Controls.SLOT_COUNT)
	for i in _slots.size():
		var n := start + i
		var valid := n < _palette.size()
		var selected := n == _selection
		var color := Blocks.color(_palette[n]) if valid else Color("#20282a")
		var fill := StyleBoxFlat.new()
		fill.bg_color = color.darkened(0.58)
		fill.border_color = Color("#fff2b1") if selected else Color("#405052")
		fill.set_border_width_all(3 if selected else 1)
		_slots[i].add_theme_stylebox_override("panel", fill)
		var caption := String(Blocks.NAMES[_palette[n]]).get_slice(" ", 0) if valid else "—"
		_slot_labels[i].text = "%d  ×%d\n%s" % [i + 1, Inventory.count(_palette[n]) if valid else 0, caption.left(8)]
		_slots[i].tooltip_text = Blocks.NAMES[_palette[n]] if valid else ""

func _build_target_outline() -> void:
	var wire := ImmediateMesh.new()
	var outline_mat := StandardMaterial3D.new()
	outline_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	outline_mat.albedo_color = Color("#ffefad")
	outline_mat.disable_fog = true
	var vertices := [Vector3(0,0,0), Vector3(1,0,0), Vector3(0,1,0), Vector3(1,1,0),
		Vector3(0,0,1), Vector3(1,0,1), Vector3(0,1,1), Vector3(1,1,1)]
	const EDGES := [0,1, 0,2, 0,4, 1,3, 1,5, 2,3, 2,6, 3,7, 4,5, 4,6, 5,7, 6,7]
	wire.surface_begin(Mesh.PRIMITIVE_LINES, outline_mat)
	for index in EDGES:
		wire.surface_add_vertex(vertices[index] * 1.016 - Vector3.ONE * .008)
	wire.surface_end()
	_target_outline = MeshInstance3D.new()
	_target_outline.mesh = wire
	_target_outline.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_target_outline.hide()
	_view.add_child(_target_outline)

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
	_selection = Profile.block_index()
	if _realm_use_voxel and is_instance_valid(_realm_voxel):
		var skin := Profile.current_skin()
		_realm_voxel.setup(skin, SkinAtlas.read_skin() if skin == 0 else null)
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
	if _is_driving():
		_buggy.abort_drive(_safe_feet)
	_interact_pending = false
	_elytra.cancel()
	_controls.reset()
	_pending_edit = 0
	_wall_blocked = false
	_jump_until = -1
	_target_outline.hide()
	_craft_help = false
	_note.hide()
	_population.set_active(false)
	inside = false
	hide()
	_container.process_mode = Node.PROCESS_MODE_DISABLED
	get_tree().paused = _previous_pause
	if is_instance_valid(city.player):
		city.player.sync_voxel_skin_from_profile()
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
	# With the cursor free, both press and release must reach the HUD buttons.
	if event is InputEventMouse and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	if event is InputEventKey and event.physical_keycode == KEY_W and not event.echo:
		if not event.pressed:
			_controls.release_forward()
			_wall_blocked = false
		elif _controls_captured():
			_controls.press_forward(Time.get_ticks_msec())
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_avatar.rotate_y(-event.relative.x * 0.0023)
		_eye.rotation.x = clampf(_eye.rotation.x - event.relative.y * 0.0023, -1.45, 1.45)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_pending_edit = -1
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			_pending_edit = 1
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_cycle(1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_cycle(-1)
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.shift_pressed and event.physical_keycode >= KEY_1 and event.physical_keycode <= KEY_5 and _controls_captured():
			_craft(event.physical_keycode - KEY_1)
			get_viewport().set_input_as_handled()
			return
		if event.physical_keycode >= KEY_1 and event.physical_keycode <= KEY_9 and _controls_captured():
			_selection = Controls.slot_index(_selection, event.physical_keycode - KEY_1 + 1, _palette.size())
			Profile.set_block_index(_selection)
			_refresh()
			get_viewport().set_input_as_handled()
			return
		match event.physical_keycode:
			KEY_ESCAPE:
				_controls.reset()
				_pending_edit = 0
				_jump_until = -1
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else Input.MOUSE_MODE_CAPTURED
			KEY_BRACKETLEFT, KEY_PAGEUP:
				_cycle(-9 if event.shift_pressed else -1)
			KEY_BRACKETRIGHT, KEY_PAGEDOWN:
				_cycle(9 if event.shift_pressed else 1)
			KEY_I:
				_craft_help = not _craft_help
				if _craft_help:
					_notify(Inventory.instructions())
				else:
					_note.hide()
			KEY_E:
				_interact_pending = _controls_captured()
			KEY_K:
				if event.shift_pressed:
					_next_realm_skin()
				else:
					_toggle_realm_avatar()
			KEY_V:
				_third_person = not _third_person
				_refresh()
			KEY_N:
				if _is_driving():
					return
				_elytra.toggle(_avatar.is_on_floor(), _avatar.velocity.y)
				_refresh()
			KEY_SPACE:
				if not _controls_captured() or _is_driving():
					pass
				elif event.shift_pressed and _elytra.active:
					_elytra.request_boost()
					_refresh()
				elif not _elytra.active:
					_jump_until = Time.get_ticks_msec() + 110
			KEY_F7:
				var k := VoxelWorld.chunk_of(Vector3i(_avatar.position.floor()))
				_notify("Sector exportado a mcpy_export/" if _world.export_chunk(k, EXPORT) == OK else "El sector aún no se pudo exportar.")
	get_viewport().set_input_as_handled()

func _cycle(dir: int) -> void:
	_selection = posmod(_selection + dir, _palette.size())
	Profile.set_block_index(_selection)
	_refresh()

func _controls_captured() -> bool:
	return Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or DisplayServer.get_name() == "headless"

func _physics_process(delta: float) -> void:
	if not inside:
		return
	_hurt_cooldown = maxf(0.0, _hurt_cooldown - delta)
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
	var captured := _controls_captured()
	if not captured:
		move = Vector2.ZERO
	_park_retry -= delta
	if not _buggy_parked and _park_retry <= 0.0:
		_park_retry = 0.85
		if _buggy.park_near(_avatar):
			_buggy_parked = true
			_buggy.show()
			_buggy.set_physics_process(true)
	if _interact_pending:
		_interact_pending = false
		_interact()
	if not _craft_help and _note.visible and Time.get_ticks_msec() > _note_until:
		_note.hide()
	if _is_driving():
		_buggy.drive_axes(-move.y, move.x, captured and Input.is_physical_key_pressed(KEY_SPACE))
		_pending_edit = 0
		_target_hit = {}
		_target_outline.hide()
		_eye.fov = Controls.eased_fov(_eye.fov, false, false, delta)
		_follow_camera()
		_animate_city_avatar(delta, false)
		if _avatar.position.y < -8.0:
			_buggy.abort_drive(_safe_feet)
			_buggy.hide()
			_buggy.set_physics_process(false)
			_buggy_parked = false
			_reset_spawn()
		return
	var sprint := not _wall_blocked and not _elytra.active and _controls.sprinting(move.y < -0.1, Input.is_physical_key_pressed(KEY_SHIFT))
	_eye.fov = Controls.eased_fov(_eye.fov, sprint, _elytra.active, delta)
	_follow_camera()
	_update_target(captured)
	if _pending_edit != 0:
		if captured and (_pending_edit > 0 or not _attack_creature()):
			_edit(_pending_edit > 0)
		_pending_edit = 0
	var dir := _avatar.basis * Vector3(move.x, 0, move.y)
	var speed := 4.5 * (Controls.SPRINT_FACTOR if sprint else 1.0)
	if _elytra.active:
		_avatar.velocity = _elytra.step(_avatar.velocity, -_eye.global_basis.z, delta)
		_avatar.move_and_slide()
		if _avatar.is_on_floor():
			_elytra.land()
			_refresh()
		if _avatar.position.y < -8:
			_elytra.land()
			_reset_spawn()
		_animate_city_avatar(delta, false)
		return
	var grounded := _avatar.is_on_floor()
	var accel := 25.0 if grounded else 8.0
	_avatar.velocity.x = move_toward(_avatar.velocity.x, dir.x * speed, delta * accel)
	_avatar.velocity.z = move_toward(_avatar.velocity.z, dir.z * speed, delta * accel)
	if not grounded:
		_avatar.velocity.y -= 17 * delta
	elif captured and _jump_until >= Time.get_ticks_msec():
		_avatar.velocity.y = 5.8
		_jump_until = -1
	_avatar.move_and_slide()
	var hit_wall := false
	for i in _avatar.get_slide_collision_count():
		if absf(_avatar.get_slide_collision(i).get_normal().y) < 0.2:
			hit_wall = true
			break
	_animate_city_avatar(delta, sprint)
	_wall_blocked = hit_wall
	if hit_wall:
		_controls.release_forward()
	if _avatar.position.y < -8:
		_reset_spawn()
	_save_t += delta
	if _save_t > 2.0:
		_save_t = 0.0
		_world.save_edits()

func _reset_spawn() -> void:
	for y in range(127, 0, -1):
		var id := _world.get_block(Vector3i(_spawn_cell.x, y, _spawn_cell.y))
		if id != Blocks.AIR and Blocks.shape_name(id) not in Blocks.NON_SOLID:
			_avatar.position = Vector3(_spawn_cell.x + 0.5, y + 1.08, _spawn_cell.y + 0.5)
			_avatar.velocity = Vector3.ZERO
			return
	_avatar.position = Vector3(_spawn_cell.x + 0.5, 25, _spawn_cell.y + 0.5)
	_avatar.velocity = Vector3.ZERO

func _is_driving() -> bool:
	return _buggy_parked and _buggy.is_driven_by(_avatar)

func _interact() -> void:
	if _buggy_parked and (_is_driving() or _avatar.global_position.distance_to(_buggy.global_position) <= CityBuggy.BOARD_DISTANCE):
		var was_driving := _is_driving()
		if not was_driving and (_elytra.active or not _avatar.is_on_floor()):
			_notify("Aterriza antes de subir al buggy.")
			return
		var prev := _avatar.global_position
		if _buggy.toggle_driver(_avatar):
			if not was_driving:
				_safe_feet = prev
			_controls.reset()
			_pending_edit = 0
			_jump_until = -1
			_notify("Buggy: [WASD] conducir · [Espacio] frenar · [E] bajar" if not was_driving else "Bajaste del buggy.")
			_refresh()
		else:
			_notify("Frena y deja espacio al lado para bajar." if was_driving else "Acércate al buggy por un lado despejado.")
	else:
		var hint: String = _population.friendly_near()
		if not hint.is_empty():
			_notify(hint)

func _toggle_realm_avatar() -> void:
	if _is_driving():
		_notify("Bájate del buggy para cambiar el personaje.")
		return
	_realm_use_voxel = not _realm_use_voxel
	if _realm_use_voxel:
		if not is_instance_valid(_realm_voxel):
			_realm_voxel = VoxelLook.new()
			_realm_voxel.rotation.y = PI
			_avatar.add_child(_realm_voxel)
		var skin := Profile.current_skin()
		_realm_voxel.setup(skin, SkinAtlas.read_skin() if skin == 0 else null)
	_notify(_realm_voxel.skin_name() if _realm_use_voxel else "Personaje de la ciudad")
	_follow_avatar_visibility(_third_person and _eye.global_position.distance_to(_avatar_eye()) > 1.05)

func _next_realm_skin() -> void:
	if _is_driving():
		_notify("Bájate del buggy para cambiar el aspecto.")
		return
	if not _realm_use_voxel:
		_toggle_realm_avatar()
		return
	var skin := posmod(Profile.current_skin() + 1, Profile.SKINS)
	Profile.set_skin(skin)
	_realm_voxel.setup(skin, SkinAtlas.read_skin() if skin == 0 else null)
	_notify(_realm_voxel.skin_name())

func _follow_avatar_visibility(show_avatar: bool) -> void:
	_city_avatar.visible = show_avatar and not _realm_use_voxel
	if is_instance_valid(_realm_voxel):
		_realm_voxel.visible = show_avatar and _realm_use_voxel

func _animate_city_avatar(delta: float, sprint: bool) -> void:
	if _realm_use_voxel and is_instance_valid(_realm_voxel):
		var vel := _avatar.get_real_velocity()
		_realm_voxel.animate(delta, Vector2(vel.x,vel.z).length(), _elytra.active, _avatar.is_on_floor(), _is_driving())
		return
	_city_avatar.animate(delta, _avatar.basis.inverse() * _avatar.get_real_velocity(),
		_avatar.is_on_floor(), sprint, _elytra.active, _eye.rotation.x, _is_driving(), _buggy.rotation.y - _avatar.rotation.y)

func _avatar_eye() -> Vector3:
	return _avatar.global_position + Vector3.UP * (1.15 if _is_driving() else EYE_HEIGHT)

func _follow_camera() -> void:
	var anchor := _avatar_eye()
	var offset := _eye.global_basis * CAMERA_ARM if _third_person else Vector3.ZERO
	var safe_length := offset.length()
	if safe_length > 0.01:
		# Center and edge probes keep the near plane clear when close to voxel walls.
		var state := _avatar.get_world_3d().direct_space_state
		var excluded: Array[RID] = [_avatar.get_rid()]
		if _is_driving():
			excluded.append(_buggy.get_rid())
		for edge in [Vector3.ZERO, _eye.global_basis.x * 0.14, -_eye.global_basis.x * 0.14, _eye.global_basis.y * 0.14, -_eye.global_basis.y * 0.14]:
			var ray_origin: Vector3 = anchor + edge
			var rq := PhysicsRayQueryParameters3D.create(ray_origin, ray_origin + offset, 1, excluded)
			var hit := state.intersect_ray(rq)
			if not hit.is_empty():
				safe_length = minf(safe_length, maxf(0.0, ray_origin.distance_to(hit["position"]) - 0.20))
	_eye.global_position = anchor + offset.normalized() * safe_length
	_follow_avatar_visibility(_third_person and safe_length > 1.05)

func _aim_hit(reach: float, mask: int, include_areas := false) -> Dictionary:
	var origin := _avatar_eye()
	var from := _eye.global_position
	var dir := -_eye.global_basis.z.normalized()
	var toward := origin - from
	# Ray from the exact reticle; intersect the reach sphere centered on the actor,
	# so stepping the camera back cannot change how far the actor can interact.
	var projected := toward.dot(dir)
	var disc := reach * reach - (toward.length_squared() - projected * projected)
	if disc < 0.0:
		return {}
	var to := from + dir * (projected + sqrt(disc))
	var ignore: Array[RID] = [_avatar.get_rid()]
	var state := _avatar.get_world_3d().direct_space_state
	var rq := PhysicsRayQueryParameters3D.create(from, to, mask, ignore)
	rq.collide_with_areas = include_areas
	var hit := state.intersect_ray(rq)
	if hit.is_empty():
		return {}
	var point: Vector3 = hit["position"]
	if point.distance_squared_to(origin) > reach * reach + 0.0001:
		return {}
	# A shoulder view is not permission to reach through a closer wall.
	var verify := PhysicsRayQueryParameters3D.create(origin, point + (point - origin).normalized() * 0.02, 1, ignore)
	var obstruction := state.intersect_ray(verify)
	if not obstruction.is_empty() and Vector3(obstruction["position"]).distance_to(point) > 0.06:
		# A block's near face can differ between the two ray angles; use object and
		# tile coordinates together because a whole chunk can share one body.
		var normal: Vector3 = hit["normal"]
		var wall_normal: Vector3 = obstruction["normal"]
		if obstruction["collider"] != hit["collider"] or (Vector3(obstruction["position"]) - wall_normal * 0.03).floor() != (point - normal * 0.03).floor():
			return {}
	return hit

func _update_target(captured: bool) -> void:
	_target_hit = {}
	_target_outline.hide()
	if not captured or not _spawned:
		return
	var hit := _aim_hit(6.0, 1 | Blocks.PICK_LAYER, true)
	if hit.is_empty():
		return
	var point: Vector3 = hit["position"]
	var normal: Vector3 = hit["normal"]
	var collider: Variant = hit["collider"]
	var block := Vector3i((point - normal * 0.03).floor())
	if is_instance_valid(collider) and collider.has_meta("mcpy_tile"):
		block = collider.get_meta("mcpy_tile")
	var id: int = _world.get_block(block)
	if id == Blocks.AIR:
		return
	_target_hit = {"block": block, "normal": normal}
	if not _outline_bounds.has(id):
		var bounds := AABB()
		var first := true
		for part: Array in Blocks.parts(id):
			var size: Vector3 = part[0]
			var transform := Transform3D(Basis(Vector3.UP, float(part[3])), Vector3.ONE * .5 + Vector3(part[1]))
			var shape := transform * AABB(-size * .5, size)
			bounds = shape if first else bounds.merge(shape)
			first = false
		_outline_bounds[id] = bounds.grow(.015)
	var outline: AABB = _outline_bounds[id]
	_target_outline.position = Vector3(block) + outline.position
	_target_outline.scale = outline.size
	_target_outline.show()

func _attack_creature() -> bool:
	var hit := _aim_hit(3.4, 1 | 32)
	var target: Node = hit.get("collider") as Node
	if target == null or not target.is_in_group("mcpy_hostile"):
		return false
	target.damage(12.0)
	return true

func _on_creature_defeated(label: String, _at: Vector3) -> void:
	var collected := Inventory.add(Blocks.MCPY_OFFSET + 16)
	_notify("%s derrotada · recogiste carbón." % label if collected else "%s derrotada." % label)
	_refresh()

func _edit(place: bool) -> void:
	if _target_hit.is_empty():
		return
	var block: Vector3i = _target_hit["block"]
	var normal: Vector3 = _target_hit["normal"]
	if place:
		var axes := normal.abs()
		var face := Vector3i.ZERO
		if axes.x >= axes.y and axes.x >= axes.z:
			face.x = 1 if normal.x > 0 else -1
		elif axes.y >= axes.z:
			face.y = 1 if normal.y > 0 else -1
		else:
			face.z = 1 if normal.z > 0 else -1
		var out := block + face
		if _world.get_block(out) != Blocks.AIR:
			return
		var body := AABB(_avatar.position - Vector3(0.31,0,0.31), Vector3(0.62,1.72,0.62))
		if body.intersects(AABB(Vector3(out), Vector3.ONE)):
			return
		var id: int = _palette[_selection]
		if not _world.is_ready_at(Vector3(out)) or out.y < 1 or out.y >= WorldGen.H - 1:
			return
		if not Inventory.spend(id):
			_notify("No te queda %s. Pica bloques o craftea con I." % Blocks.NAMES[id])
			return
		_world.set_block(out, id)
	else:
		var id := _world.get_block(block)
		if block.y < 1 or block.y >= WorldGen.H - 1 or not Blocks.breakable(id):
			return
		if not Inventory.add(id):
			_notify("No hay espacio para recoger este bloque.")
			return
		_world.set_block(block, Blocks.AIR)
	_refresh()

func _craft(recipe: int) -> void:
	var id := Inventory.craft(recipe)
	if id == Blocks.AIR:
		_notify("Te faltan materiales o espacio. Pulsa I para ver las recetas.")
		return
	_selection = _palette.find(id)
	Profile.set_block_index(_selection)
	_craft_help = false
	_notify("Fabricaste %s." % Blocks.NAMES[id])
	_refresh()

func _on_creature_damage(amount: float, attacker_position: Vector3, label: String) -> void:
	if not inside or not _spawned or _hurt_cooldown > 0.0:
		return
	_hurt_cooldown = 0.75
	_realm_hp = maxf(0.0, _realm_hp - amount)
	if _realm_hp == 0.0:
		_elytra.cancel()
		if _is_driving():
			_buggy.abort_drive(_safe_feet)
		_reset_spawn()
		_realm_hp = 100.0
		_hurt_cooldown = 2.0
		_notify("Volviste al inicio. Conservaste tus materiales.")
	else:
		var away := _avatar.position - attacker_position
		away.y = 0.0
		_avatar.velocity += away.normalized() * 2.5
		_notify("%s te golpeó." % label)
	_refresh()

func _refresh() -> void:
	if _info == null:
		return
	var id: int = _palette[_selection]
	_info.text = "MUNDO MCPY %s  |  Salud %d/100\nBloque %02d/%02d · %s ×%d\n[WASD] caminar · [2×W] correr · [1–9 / rueda] elegir · [Clic izq./der.] picar/colocar\n[V] %s · [K] personaje · [I] recetas · [E] buggy · [N] élitras · [Mayús+Espacio] cohete (%d) · [F6] volver" % ["· CARGANDO" if not _spawned else ("· PLANEANDO" if _elytra.active else ""), _realm_hp, _selection + 1, _palette.size(), Blocks.NAMES[id], Inventory.count(id), "3ª persona" if _third_person else "1ª persona", _elytra.rockets]
	_redraw_hotbar()

func _notify(text: String) -> void:
	if text != Inventory.instructions():
		_craft_help = false
	_note.text = text
	_note.show()
	_note_until = Time.get_ticks_msec() + 3500
