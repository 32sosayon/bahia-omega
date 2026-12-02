extends CharacterBody3D
## Original voxel runabout. Local -Z is forward, matching the realm camera.
## The avatar retains its own camera. Driving intent comes from the realm.

const BOARD_DISTANCE := 3.4
const MAX_FORWARD := 12.5
const MAX_REVERSE := 4.0
const EXIT_SPEED := 2.2
const GROUND_MASK := 1
const HULL := Vector3(1.55, 0.68, 2.24)
const HULL_OFFSET := Vector3(0.0, 0.10, 0.0)
const FLOOR_CLEARANCE := 0.28

var _driver: CharacterBody3D
var _driver_layer: int
var _driver_mask: int
var _speed := 0.0
var _throttle := 0.0
var _steer := 0.0
var _brake := false
var _wheel_spin := 0.0
var _parked_on_ground := false
var _wheel_mounts: Array[Node3D] = []
var _wheels: Array[MeshInstance3D] = []
var _seat := Node3D.new()

func _ready() -> void:
	name = "CooperativaBuggy"
	add_to_group("mcpy_buggy")
	collision_layer = GROUND_MASK
	collision_mask = GROUND_MASK
	floor_snap_length = 0.24
	var collider := CollisionShape3D.new()
	var hull := BoxShape3D.new()
	hull.size = HULL
	collider.shape = hull
	collider.position = HULL_OFFSET
	add_child(collider)
	_seat.position = Vector3(0.0, 0.63, 0.10)
	add_child(_seat)
	_build()

func is_driven_by(body: CharacterBody3D) -> bool:
	return is_instance_valid(_driver) and body == _driver

func driver_active() -> bool:
	return is_instance_valid(_driver)

func speed_kmh() -> float:
	return absf(_speed) * 3.6

func camera_anchor() -> Transform3D:
	return _seat.global_transform

func toggle_driver(body: CharacterBody3D) -> bool:
	if is_driven_by(body):
		return dismount()
	return mount(body)

func park_near(body: CharacterBody3D) -> bool:
	# Check all corners: placing the car on a single voxel pillar would make
	# the rest hang in the air and is a bad starting position.
	var space := get_world_3d().direct_space_state
	var exclude := [body.get_rid(), get_rid()]
	for offset: Vector3 in [Vector3(0, 0, -4.2), Vector3(4.2, 0, 0), Vector3(-4.2, 0, 0), Vector3(0, 0, 4.2), Vector3(4, 0, 4), Vector3(-4, 0, -4)]:
		var probe := body.global_position + body.global_basis * offset
		var grounds: Array[float] = []
		for edge: Vector3 in [Vector3(-0.62,0,-0.95), Vector3(0.62,0,-0.95), Vector3(-0.62,0,0.95), Vector3(0.62,0,0.95)]:
			var at := probe + edge
			var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.40, at + Vector3.DOWN * 1.40, GROUND_MASK, exclude)
			var sample := space.intersect_ray(ray)
			if sample.is_empty() or Vector3(sample["normal"]).y < 0.7:
				break
			grounds.append(Vector3(sample["position"]).y)
		if grounds.size() != 4 or float(grounds.max()) - float(grounds.min()) > 0.35:
			continue
		var center := Vector3(probe.x, float(grounds.max()) + FLOOR_CLEARANCE, probe.z)
		var box := BoxShape3D.new()
		box.size = HULL
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = box
		q.transform = Transform3D(Basis.IDENTITY, center + HULL_OFFSET)
		q.collision_mask = GROUND_MASK
		q.exclude = exclude
		if space.intersect_shape(q, 1).is_empty():
			rotation.y = 0.0
			global_position = center
			velocity = Vector3.ZERO
			_parked_on_ground = false
			reset_physics_interpolation()
			return true
	return false

func mount(body: CharacterBody3D) -> bool:
	if not is_instance_valid(body) or driver_active() or not is_inside_tree() or not body.is_inside_tree() or not is_on_floor():
		return false
	if body.get_world_3d() != get_world_3d() or body.global_position.distance_to(global_position) > BOARD_DISTANCE:
		return false
	var query := PhysicsRayQueryParameters3D.create(body.global_position + Vector3.UP * 0.75, global_position + Vector3.UP * 0.55, GROUND_MASK, [body.get_rid(), get_rid()])
	if not get_world_3d().direct_space_state.intersect_ray(query).is_empty():
		return false
	_driver = body
	_parked_on_ground = false
	_driver_layer = body.collision_layer
	_driver_mask = body.collision_mask
	body.collision_layer = 0
	body.collision_mask = 0
	sync_driver(true)
	return true

func drive_axes(throttle: float, steer: float, brake: bool = false) -> void:
	_throttle = clampf(throttle, -1.0, 1.0)
	_steer = clampf(steer, -1.0, 1.0)
	_brake = brake

func sync_driver(teleport: bool = false) -> void:
	if driver_active():
		_driver.global_position = _seat.global_position
		_driver.velocity = Vector3.ZERO
		if teleport:
			_driver.reset_physics_interpolation()

func dismount() -> bool:
	if not driver_active() or absf(_speed) > EXIT_SPEED or not is_on_floor():
		return false
	var target: Variant = _find_exit()
	if target == null:
		return false
	_driver.global_position = target
	_driver.reset_physics_interpolation()
	_release_collision()
	return true

func abort_drive(safe_feet: Vector3) -> void:
	# Leave-world / respawn path. The realm supplies its known safe spawn.
	if driver_active():
		_driver.global_position = safe_feet
		_driver.reset_physics_interpolation()
	_release_collision()

func _release_collision() -> void:
	if driver_active():
		_driver.velocity = Vector3.ZERO
		_driver.collision_layer = _driver_layer
		_driver.collision_mask = _driver_mask
	_driver = null
	drive_axes(0.0, 0.0)
	_speed = 0.0

func _exit_tree() -> void:
	_release_collision()

func _find_exit() -> Variant:
	var space := get_world_3d().direct_space_state
	var who := [_driver.get_rid(), get_rid()]
	var capsule := CapsuleShape3D.new()
	capsule.height = 1.72
	capsule.radius = 0.32
	for offset: Vector3 in [Vector3(1.50, 0, 0), Vector3(-1.50, 0, 0), Vector3(0, 0, 1.88), Vector3(0, 0, -1.88)]:
		var at := global_transform * offset
		var ground_q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.75, at + Vector3.DOWN * 1.4, GROUND_MASK, who)
		var ground := space.intersect_ray(ground_q)
		if ground.is_empty() or Vector3(ground["normal"]).y < 0.65:
			continue
		var feet := Vector3(ground["position"]) + Vector3.UP * 0.06
		var shape_q := PhysicsShapeQueryParameters3D.new()
		shape_q.shape = capsule
		shape_q.transform = Transform3D(Basis.IDENTITY, feet + Vector3.UP * 0.86)
		shape_q.collision_mask = GROUND_MASK
		shape_q.exclude = who
		if space.intersect_shape(shape_q, 1).is_empty():
			return feet
	return null

func _physics_process(delta: float) -> void:
	var active := driver_active()
	# The terrain underneath an abandoned buggy may stream out. Keep
	# the parked pose until it's occupied again, rather than losing it.
	if not active and _parked_on_ground:
		return
	var on_ground := is_on_floor()
	var power := _throttle if active and on_ground and not _brake else 0.0
	var target := power * (MAX_FORWARD if power >= 0.0 else MAX_REVERSE)
	var reversing := _speed * power < 0.0
	var rate := 22.0 if _brake else (10.0 if reversing else (7.0 if absf(power) > 0.02 else 4.0))
	if on_ground:
		_speed = move_toward(_speed, target, rate * delta)
	elif active and _brake:
		_speed = move_toward(_speed, 0.0, 2.0 * delta)
	if active and on_ground and absf(_speed) > 0.08:
		var turn := -_steer * signf(_speed) * lerpf(0.85, 1.35, clampf(absf(_speed) / 7.0, 0.0, 1.0))
		# Try new heading with an overlap query before rotating a non-square hull.
		var next := wrapf(rotation.y + turn * delta, -PI, PI)
		if _heading_clear(next):
			rotation.y = next
	var forward := -global_basis.z
	velocity.x = forward.x * _speed
	velocity.z = forward.z * _speed
	velocity.y = -0.7 if on_ground else maxf(velocity.y - 16.0 * delta, -28.0)
	move_and_slide()
	if not active and is_on_floor():
		_parked_on_ground = true
	if is_on_wall():
		_speed = 0.0
	sync_driver()
	_wheel_spin = fposmod(_wheel_spin + _speed * delta * 2.5, TAU)
	for i in _wheels.size():
		_wheels[i].rotation.x = _wheel_spin
		_wheel_mounts[i].rotation.y = -_steer * 0.32 if i < 2 and active else 0.0

func _heading_clear(yaw: float) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var test := BoxShape3D.new()
	test.size = HULL - Vector3(0.04, 0.06, 0.04)
	q.shape = test
	q.transform = Transform3D(Basis(Vector3.UP, yaw), global_position + HULL_OFFSET)
	q.collision_mask = GROUND_MASK
	q.exclude = [get_rid(), _driver.get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()

func _build() -> void:
	var shell := Color("#a94b34")
	var metal := Color("#4c5050")
	var trim := Color("#d0a475")
	_box(self, Vector3(1.40, 0.33, 2.06), Vector3(0.0, 0.19, 0.0), shell)
	_box(self, Vector3(1.23, 0.23, 0.70), Vector3(0, 0.42, -0.64), shell.lightened(0.24))
	_box(self, Vector3(1.45, 0.20, 0.12), Vector3(0, 0.14, -1.07), metal)
	_box(self, Vector3(1.45, 0.20, 0.12), Vector3(0, 0.14, 1.07), metal)
	_box(self, Vector3(1.44, 0.11, 0.12), Vector3(0, 1.10, 0.47), metal)
	for side: float in [-1.0, 1.0]:
		_box(self, Vector3(0.11, 0.82, 0.12), Vector3(side * 0.66, 0.72, 0.47), metal)
		_box(self, Vector3(0.11, 0.34, 1.39), Vector3(side * 0.65, 0.42, 0.10), shell.darkened(0.18))
		_box(self, Vector3(0.26, 0.12, 0.08), Vector3(side * 0.47, 0.41, -1.06), Color("#ebdfad"))
		_box(self, Vector3(0.21, 0.10, 0.08), Vector3(side * 0.47, 0.37, 1.06), Color("#9b4334"))
	_box(self, Vector3(0.58, 0.21, 0.62), Vector3(0, 0.44, 0.20), trim)
	_box(self, Vector3(0.61, 0.45, 0.18), Vector3(0, 0.68, 0.51), trim.darkened(0.22))
	_box(self, Vector3(0.25, 0.26, 0.10), Vector3(0, 0.75, -0.47), Color("#323438"))
	for z: float in [-0.73, 0.72]:
		for side: float in [-1.0, 1.0]:
			var swivel := Node3D.new()
			swivel.position = Vector3(side * 0.74, 0.05, z)
			add_child(swivel)
			var wheel := _box(swivel, Vector3(0.28, 0.59, 0.59), Vector3.ZERO, Color("#343536"))
			var hub := _box(wheel, Vector3(0.014, 0.26, 0.26), Vector3(side * 0.15, 0, 0), Color("#828682"))
			hub.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_wheel_mounts.append(swivel)
			_wheels.append(wheel)

func _box(parent: Node3D, dimensions: Vector3, pivot: Vector3, hue: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var model := BoxMesh.new()
	model.size = dimensions
	var material := StandardMaterial3D.new()
	material.albedo_color = hue
	material.roughness = 0.83
	model.material = material
	node.mesh = model
	node.position = pivot
	parent.add_child(node)
	return node
