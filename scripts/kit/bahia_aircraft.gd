extends Node3D
## Original small arcade plane. Uses the loaded San Andreas sectors for collision.
## RUNWAY references the real in-game LSIA mesh lasrnway2_las, not geographic data.

const RUNWAY := Vector3(-978.59, -0.75, 927.51)
const ENTRANCE := Vector3(-974.0, -0.75, 927.51)
const BOARD_DISTANCE := 5.5
const SHOW_DISTANCE := 190.0
const CLEARANCE := 1.10
const MAX_SPEED := 58.0
const LIFT_SPEED := 16.0
const LAND_SPEED := 29.0

var _game: Node
var _plane: CharacterBody3D
var _shape: Node3D
var _propeller: Node3D
var _camera: Camera3D
var _pilot: Player
var _parked := false
var _flying := false
var _grounded := true
var _bearing := 0.0
var _speed := 0.0
var _climb := 0.0
var _old_layer := 0
var _old_mask := 0
var _was_enabled := true
var _was_visible := true
var _said_board := false
var _prop_phase := 0.0
var _start_pose := Vector3.ZERO
var _pending_repark := false
var _recovering := false

func setup(game: Node) -> void:
	_game = game
	_build()

func is_piloting() -> bool:
	return _flying

func handle_input(event: InputEvent) -> bool:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return false
	if event.physical_keycode != KEY_E:
		return false
	if _flying:
		if _recovering or not _grounded or _speed > 3.0:
			_game.toast("Primero aterriza y frena para bajarte.")
		else:
			_leave()
		return true
	if not _parked or _game == null:
		return false
	var candidate: Player = _game.get("player")
	if candidate == null or candidate.car != null or candidate.dead or not candidate.enabled:
		return false
	if candidate.global_position.distance_to(_plane.global_position) > BOARD_DISTANCE:
		return false
	_board(candidate)
	return true

func _physics_process(delta: float) -> void:
	if not is_instance_valid(_game) or _plane == null:
		return
	var player: Player = _game.get("player")
	if not is_instance_valid(player):
		return
	if _flying:
		if not is_instance_valid(_pilot) or _pilot.dead:
			_leave(false)
			return
		if _recovering:
			var world: Node = _game.get("world")
			if world != null and world.is_ready_at(RUNWAY):
				var ground := _ground_at(RUNWAY, 2.0, 5.0)
				if not ground.is_empty():
					_plane.global_position = (ground.position as Vector3) + Vector3.UP * CLEARANCE
					_bearing = 0.0
					_plane.rotation.y = _bearing
					_grounded = true
					_leave()
			return
		var power := float(Input.is_physical_key_pressed(KEY_W)) - float(Input.is_physical_key_pressed(KEY_S))
		var steer := float(Input.is_physical_key_pressed(KEY_A)) - float(Input.is_physical_key_pressed(KEY_D))
		var lift := float(Input.is_physical_key_pressed(KEY_SPACE)) - float(Input.is_physical_key_pressed(KEY_CTRL))
		_step(delta, power, steer, lift)
		return
	if _pending_repark:
		# A failed landing does not relocate the player to an unloaded district.
		# The aircraft comes back to the original strip on a later visit.
		_parked = false
		_pending_repark = false
		_plane.hide()
	if _parked and player.global_position.distance_to(_plane.global_position) > 460.0:
		_parked = false
		_plane.hide()
	if not _parked and player.global_position.distance_to(RUNWAY) <= SHOW_DISTANCE:
		_try_park()
	if _parked:
		var can_board := not player.dead and player.car == null and player.enabled and player.global_position.distance_to(_plane.global_position) <= BOARD_DISTANCE
		if can_board and not _said_board:
			_game.toast("[E] Subir al avión")
		_said_board = can_board

func _ground_at(at: Vector3, above: float, below: float) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * above, at + Vector3.DOWN * below, 1)
	q.exclude = [_plane.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(q)

func _try_park() -> bool:
	var world: Node = _game.get("world")
	if world == null or not bool(world.get("is_sa")) or not world.is_ready_at(RUNWAY):
		return false
	var hit := _ground_at(RUNWAY, 2.0, 5.0)
	if hit.is_empty() or (hit.normal as Vector3).y < 0.78:
		return false
	var point: Vector3 = hit.position
	if absf(point.y - RUNWAY.y) > 1.7:
		return false
	_bearing = 0.0
	_climb = 0.0
	_speed = 0.0
	_grounded = true
	_plane.global_position = point + Vector3.UP * CLEARANCE
	_plane.rotation.y = _bearing
	_shape.rotation = Vector3.ZERO
	_plane.show()
	_start_pose = _plane.global_position
	_parked = true
	_said_board = false
	return true

func _board(player: Player) -> void:
	_pilot = player
	_was_enabled = player.enabled
	_was_visible = player.body_root.visible
	_old_layer = player.collision_layer
	_old_mask = player.collision_mask
	player.velocity = Vector3.ZERO
	player.enabled = false
	player.collision_layer = 0
	player.collision_mask = 0
	player.body_root.hide()
	_flying = true
	_camera.make_current()
	_update_follow(1.0, true)
	_game.toast("Avión · W/S acelera o frena · A/D gira · ESPACIO sube · CTRL baja · E sale en tierra")

func _leave(place_pilot: bool = true) -> void:
	_flying = false
	_recovering = false
	_speed = 0.0
	_climb = 0.0
	if not is_instance_valid(_pilot):
		return
	if place_pilot:
		var side := Basis(Vector3.UP, _bearing).x
		var exit_target := _plane.global_position + side * 4.7
		var exit_ground := _ground_at(exit_target, 0.5, 5.0)
		if exit_ground.is_empty():
			exit_target = _plane.global_position - side * 4.7
			exit_ground = _ground_at(exit_target, 0.5, 5.0)
		if not exit_ground.is_empty():
			exit_target.y = (exit_ground.position as Vector3).y + 0.30
		else:
			exit_target = _plane.global_position
		_pilot.global_position = exit_target
	_pilot.velocity = Vector3.ZERO
	_pilot.collision_layer = _old_layer
	_pilot.collision_mask = _old_mask
	_pilot.body_root.visible = _was_visible
	_pilot.enabled = _was_enabled
	if is_instance_valid(_pilot.cam):
		_pilot.cam.make_current()
	_pilot = null

func _step(delta: float, power: float, steer: float, lift: float) -> void:
	var min_speed := 0.0 if _grounded else 15.0
	_speed = clampf(_speed + (power * (12.0 if power > 0 else 17.0) - (2.5 if _grounded else 0.65)) * delta, min_speed, MAX_SPEED)
	var turn_factor := clampf(_speed * 0.08, 0.0, 1.0) if _grounded else 1.0
	_bearing = wrapf(_bearing + steer * (0.94 if _grounded else 0.76) * turn_factor * delta, -PI, PI)
	_plane.rotation.y = _bearing
	var direction := Basis(Vector3.UP, _bearing) * Vector3.FORWARD
	var current := _plane.global_position
	var next := current + direction * _speed * delta
	var terrain := _ground_at(next, 0.25, 4.0 if _grounded else 3.0)
	if _grounded:
		if lift > 0.4 and _speed >= LIFT_SPEED:
			_grounded = false
			_climb = 5.5
		elif not terrain.is_empty():
			var y: float = (terrain.position as Vector3).y + CLEARANCE
			if absf(y - current.y) <= 1.0:
				next.y = y
			else:
				_speed = 0.0
				next = current
		else:
			_speed = 0.0
			next = current
	else:
		_climb = move_toward(_climb, lift * 8.0, delta * 15.0)
		next.y = minf(current.y + _climb * delta, 480.0)
		if not terrain.is_empty():
			var ground_y: float = (terrain.position as Vector3).y + CLEARANCE
			if next.y <= ground_y and _climb <= 0.0:
				if _speed > LAND_SPEED or (terrain.normal as Vector3).y < 0.75:
					_abort_flight()
					return
				next.y = ground_y
				_grounded = true
				_climb = 0.0
	if not _grounded and next.y < -13.2 and terrain.is_empty():
		_abort_flight()
		return
	var bump := _plane.move_and_collide(next - current, false, 0.002)
	if bump != null:
		if _grounded:
			_speed = 0.0
		else:
			_abort_flight()
			return
	_shape.rotation.x = lerpf(_shape.rotation.x, 0.0 if _grounded else _climb * 0.024, minf(1.0, delta * 5.0))
	_shape.rotation.z = lerpf(_shape.rotation.z, 0.0 if _grounded else steer * 0.38, minf(1.0, delta * 4.0))
	_prop_phase = fmod(_prop_phase + (22.0 + _speed * 0.33) * delta, TAU)
	_propeller.rotation.z = _prop_phase
	_update_follow(delta)

func _abort_flight() -> void:
	_game.toast("Aterrizaje interrumpido. El avión volverá al aeropuerto.")
	# Prefer a safe nearby landing if terrain is available. Otherwise put the
	# player at the aircraft's runway origin; Game's streamer follows immediately.
	var ground := _ground_at(_plane.global_position, 1.0, 100.0)
	if not ground.is_empty() and (ground.normal as Vector3).y > 0.74:
		_plane.global_position = (ground.position as Vector3) + Vector3.UP * CLEARANCE
		_grounded = true
		_leave()
		_pending_repark = true
		return
	_recovering = true
	_plane.global_position = _start_pose
	_update_follow(1.0, true)
	var world: Node = _game.get("world")
	if world != null:
		world.force_reload_around(RUNWAY)

func _update_follow(delta: float, snap: bool = false) -> void:
	if not is_instance_valid(_pilot):
		return
	_pilot.global_position = _plane.global_position
	var forward := Basis(Vector3.UP, _bearing) * Vector3.FORWARD
	var eye := _plane.global_position - forward * 11.5 + Vector3.UP * 4.5
	_camera.global_position = eye if snap else _camera.global_position.lerp(eye, clampf(delta * 7.5, 0.0, 1.0))
	if _camera.global_position.distance_squared_to(_plane.global_position) > 0.01:
		_camera.look_at(_plane.global_position + Vector3.UP * 0.8, Vector3.UP)

func _build() -> void:
	_plane = CharacterBody3D.new()
	_plane.name = "AvionLSIA"
	_plane.collision_layer = 0
	_plane.collision_mask = 1
	_plane.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	add_child(_plane)
	_plane.hide()
	var collision := CollisionShape3D.new()
	var hull := BoxShape3D.new()
	hull.size = Vector3(1.13, 0.87, 4.35)
	collision.shape = hull
	_plane.add_child(collision)
	_shape = Node3D.new()
	_plane.add_child(_shape)
	var paint := Color("#e3ded0")
	var stripe := Color("#a73931")
	var rubber := Color("#242327")
	var canopy := Color("#486472")
	_box(_shape, Vector3(0, 0.12, -0.15), Vector3(1.10, 0.97, 3.72), paint)
	_box(_shape, Vector3(0, -0.04, 1.71), Vector3(0.67, 0.57, 1.40), paint)
	_box(_shape, Vector3(0, 0.50, -0.44), Vector3(0.91, 0.54, 1.04), canopy)
	_box(_shape, Vector3(0, -0.11, 0.22), Vector3(8.20, 0.16, 1.17), paint)
	_box(_shape, Vector3(0, -0.10, -0.28), Vector3(7.97, 0.12, 0.15), stripe)
	_box(_shape, Vector3(0, 0.03, 2.10), Vector3(2.94, 0.13, 0.63), paint)
	_box(_shape, Vector3(0, 0.55, 2.03), Vector3(0.13, 1.14, 0.76), stripe)
	_box(_shape, Vector3(0, 0.0, -2.09), Vector3(0.70, 0.66, 0.48), stripe)
	for side in [-1.0, 1.0]:
		_box(_shape, Vector3(side * 0.56, 0.06, 0.01), Vector3(0.06, 0.16, 3.23), stripe)
		var tire := CylinderMesh.new()
		tire.top_radius = 0.29
		tire.bottom_radius = 0.29
		tire.height = 0.20
		tire.radial_segments = 9
		var wheel := _mesh(_shape, Vector3(side * 0.82, -0.78, 0.32), tire, rubber)
		wheel.rotation.z = PI / 2.0
	_box(_shape, Vector3(0, -0.67, -1.52), Vector3(0.17, 0.48, 0.28), rubber)
	_propeller = Node3D.new()
	_propeller.position = Vector3(0, 0.06, -2.39)
	_shape.add_child(_propeller)
	_box(_propeller, Vector3.ZERO, Vector3(0.10, 1.42, 0.07), rubber)
	_box(_propeller, Vector3.ZERO, Vector3(1.23, 0.085, 0.07), rubber)
	_camera = Camera3D.new()
	_camera.fov = 68.0
	_camera.far = 780.0
	add_child(_camera)
	_camera.top_level = true

func _box(parent: Node3D, at: Vector3, dimensions: Vector3, color: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	return _mesh(parent, at, mesh, color)

func _mesh(parent: Node3D, at: Vector3, mesh: PrimitiveMesh, color: Color) -> MeshInstance3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.65
	mesh.material = mat
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	parent.add_child(part)
	return part
