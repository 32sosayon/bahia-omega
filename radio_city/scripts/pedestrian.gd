extends CharacterBody3D

var route: PackedVector3Array = PackedVector3Array()
var walk_speed := 2.0
var route_index := 0
var phase := 0.0
var shirt_color := Color(0.92, 0.56, 0.26)


func _ready() -> void:
	phase = randf() * TAU
	floor_snap_length = 0.25
	collision_layer = 1
	collision_mask = 1
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.3
	capsule.height = 1.55
	var collision := CollisionShape3D.new()
	collision.shape = capsule
	collision.position.y = 0.8
	add_child(collision)

	var body := MeshInstance3D.new()
	var body_mesh := CapsuleMesh.new()
	body_mesh.radius = 0.29
	body_mesh.height = 1.15
	body.mesh = body_mesh
	body.position.y = 0.82
	body.material_override = _mat(shirt_color)
	add_child(body)

	var head := MeshInstance3D.new()
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.19
	head.mesh = head_mesh
	head.position.y = 1.52
	head.material_override = _mat(Color(0.72, 0.48, 0.33))
	add_child(head)


func _physics_process(delta: float) -> void:
	phase += delta * 7.0
	if route.is_empty():
		velocity.x = 0
		velocity.z = 0
	else:
		var target := route[route_index]
		var offset := target - global_position
		offset.y = 0
		if offset.length() < 1.4:
			route_index = (route_index + 1) % route.size()
			target = route[route_index]
			offset = target - global_position
			offset.y = 0
		var direction := offset.normalized()
		velocity.x = direction.x * walk_speed
		velocity.z = direction.z * walk_speed
		if direction.length_squared() > 0.01:
			rotation.y = lerp_angle(rotation.y, atan2(-direction.x, -direction.z), delta * 4.0)
	if not is_on_floor():
		velocity.y -= 20.0 * delta
	else:
		velocity.y = 0.0
	move_and_slide()


func _mat(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.86
	return mat
