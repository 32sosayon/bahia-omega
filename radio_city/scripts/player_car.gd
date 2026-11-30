extends RigidBody3D

const REST_LENGTH := 0.70
const MAX_RAY_LENGTH := 1.02
const SPRING_STIFFNESS := 28500.0
const SPRING_DAMPING := 3300.0
const TIRE_RADIUS := 0.37
const MAX_STEER := 0.48

var ai_enabled := false
var ai_route: PackedVector3Array = PackedVector3Array()
var ai_route_index := 0
var ai_cruise_speed := 11.0
var engine_level := 0
var speed_kmh := 0.0
var _steer_input := 0.0
var _throttle_input := 0.0
var _brake_input := 0.0
var _handbrake := false
var _wheel_pivots: Array[Node3D] = []
var _wheel_meshes: Array[MeshInstance3D] = []
var _wheel_anchors: Array[Vector3] = [
	Vector3(-0.76, -0.12, -1.28),
	Vector3(0.76, -0.12, -1.28),
	Vector3(-0.76, -0.12, 1.28),
	Vector3(0.76, -0.12, 1.28)
]


func _ready() -> void:
	mass = 1180.0
	gravity_scale = 1.0
	linear_damp = 0.08
	angular_damp = 2.0
	can_sleep = false
	continuous_cd = true
	collision_layer = 1
	collision_mask = 1
	var chassis_shape := BoxShape3D.new()
	chassis_shape.size = Vector3(1.95, 0.72, 3.7)
	var collision := CollisionShape3D.new()
	collision.shape = chassis_shape
	collision.position.y = 0.02
	add_child(collision)
	_build_visual()


func _physics_process(delta: float) -> void:
	_read_controls(delta)
	speed_kmh = linear_velocity.length() * 3.6
	var steer_angle := _steer_input * MAX_STEER * clampf(1.0 - speed_kmh / 230.0, 0.58, 1.0)
	var drive_multiplier := 1.0 + float(engine_level) * 0.16
	var motor_force := 7200.0 * drive_multiplier

	apply_central_force(-linear_velocity * (18.0 + linear_velocity.length() * 2.2))
	for i in range(_wheel_anchors.size()):
		var anchor: Vector3 = _wheel_anchors[i]
		var world_anchor := global_transform * anchor
		var ray_start := world_anchor + Vector3.UP * 0.18
		var query := PhysicsRayQueryParameters3D.create(
			ray_start,
			ray_start + Vector3.DOWN * MAX_RAY_LENGTH
		)
		query.exclude = [get_rid()]
		query.collision_mask = 1
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty():
			continue

		var contact_normal: Vector3 = hit["normal"]
		var distance := ray_start.distance_to(hit["position"])
		var compression := REST_LENGTH - distance
		var point_velocity := linear_velocity + angular_velocity.cross(world_anchor - global_position)
		var suspension_speed := point_velocity.dot(contact_normal)
		var spring_force := clampf(
			compression * SPRING_STIFFNESS - suspension_speed * SPRING_DAMPING,
			0.0,
			26000.0
		)
		if spring_force <= 0.0:
			continue
		apply_force(contact_normal * spring_force, anchor)

		var front_wheel := i < 2
		var rear_wheel := i >= 2
		var tire_basis := global_basis
		if front_wheel:
			tire_basis = tire_basis.rotated(global_basis.y, steer_angle)
		var forward := (tire_basis * Vector3.FORWARD).normalized()
		var side := (tire_basis * Vector3.RIGHT).normalized()
		var longitudinal_speed := point_velocity.dot(forward)
		var lateral_speed := point_velocity.dot(side)

		var grip_multiplier := 0.36 if (_handbrake and rear_wheel) else 1.25
		var side_force := clampf(
			-lateral_speed * 3900.0,
			-spring_force * grip_multiplier,
			spring_force * grip_multiplier
		)
		var long_force := 0.0
		if rear_wheel:
			long_force += _throttle_input * motor_force
		if _brake_input > 0.0:
			long_force -= signf(longitudinal_speed) * _brake_input * 5600.0
		if _handbrake and rear_wheel:
			long_force -= signf(longitudinal_speed) * 2400.0
		long_force = clampf(long_force, -spring_force * 1.4, spring_force * 1.4)
		apply_force(forward * long_force + side * side_force, anchor)

	_update_wheels(delta, steer_angle, linear_velocity.dot(-global_basis.z))


func _read_controls(delta: float) -> void:
	if not ai_enabled:
		_steer_input = Input.get_action_strength("steer_left") - Input.get_action_strength("steer_right")
		_throttle_input = Input.get_action_strength("accelerate") - Input.get_action_strength("reverse")
		_brake_input = Input.get_action_strength("brake")
		_handbrake = Input.is_action_pressed("handbrake")
		return
	if ai_route.size() < 2:
		_steer_input = 0.0
		_throttle_input = 0.0
		_brake_input = 1.0
		return
	var target := ai_route[ai_route_index]
	var offset := target - global_position
	offset.y = 0.0
	if offset.length() < 8.0:
		ai_route_index = (ai_route_index + 1) % ai_route.size()
		target = ai_route[ai_route_index]
		offset = target - global_position
		offset.y = 0.0
	var local_direction := global_basis.inverse() * offset.normalized()
	var desired_angle := atan2(-local_direction.x, -local_direction.z)
	var target_steer := clampf(desired_angle / MAX_STEER, -1.0, 1.0)
	_steer_input = move_toward(_steer_input, target_steer, delta * 1.6)
	var forward_speed := linear_velocity.dot(-global_basis.z)
	_throttle_input = 0.72 if forward_speed < ai_cruise_speed else 0.0
	_brake_input = 0.25 if forward_speed > ai_cruise_speed + 3.0 else 0.0
	_handbrake = false


func _build_visual() -> void:
	_add_box("Hull", Vector3(0, 0.10, 0), Vector3(1.9, 0.54, 3.5), Color(0.93, 0.33, 0.12))
	_add_box("Cabin", Vector3(0, 0.56, 0.16), Vector3(1.38, 0.62, 1.62), Color(0.09, 0.29, 0.34))
	_add_box("Bonnet", Vector3(0, 0.38, -1.12), Vector3(1.72, 0.18, 0.72), Color(1.0, 0.53, 0.16))
	_add_box("Roof solar panel", Vector3(0, 0.9, 0.15), Vector3(1.02, 0.07, 0.76), Color(0.08, 0.19, 0.25))
	for side_sign in [-1.0, 1.0]:
		var lamp := MeshInstance3D.new()
		var lamp_mesh := BoxMesh.new()
		lamp_mesh.size = Vector3(0.38, 0.16, 0.08)
		lamp.mesh = lamp_mesh
		lamp.position = Vector3(side_sign * 0.57, 0.3, -1.77)
		lamp.material_override = _material(Color(0.66, 0.98, 0.89), 1.1)
		add_child(lamp)

	for anchor in _wheel_anchors:
		var pivot := Node3D.new()
		pivot.position = anchor
		add_child(pivot)
		var wheel := MeshInstance3D.new()
		var wheel_mesh := CylinderMesh.new()
		wheel_mesh.top_radius = TIRE_RADIUS
		wheel_mesh.bottom_radius = TIRE_RADIUS
		wheel_mesh.height = 0.28
		wheel.mesh = wheel_mesh
		wheel.rotation.z = PI / 2.0
		wheel.material_override = _material(Color(0.045, 0.055, 0.06))
		pivot.add_child(wheel)
		_wheel_pivots.append(pivot)
		_wheel_meshes.append(wheel)


func _add_box(label: String, local_position: Vector3, size: Vector3, color: Color) -> void:
	var part := MeshInstance3D.new()
	part.name = label
	var box := BoxMesh.new()
	box.size = size
	part.mesh = box
	part.position = local_position
	part.material_override = _material(color)
	add_child(part)


func _material(color: Color, emission := 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = 0.14
	mat.roughness = 0.48
	if emission > 0.0:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = emission
	return mat


func _update_wheels(delta: float, steer_angle: float, rolling_speed: float) -> void:
	for i in range(_wheel_pivots.size()):
		if i < 2:
			_wheel_pivots[i].rotation.y = steer_angle
		_wheel_meshes[i].rotate_x(rolling_speed * delta / TIRE_RADIUS)
