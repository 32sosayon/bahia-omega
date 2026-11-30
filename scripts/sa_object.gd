class_name SAObject
extends StaticBody3D
## Destructible San Andreas street prop (hydrants, bins, fences, signs).
## Tight visibility range for 60 FPS; hydrants burst with a water geyser when smashed!

const RESPAWN_SECONDS := 45.0
const MAX_DEBRIS := 8

var model_name: String = ""
var aabb: AABB
var base_color: Color = Color(0.6, 0.6, 0.6)
var mesh_node: MeshInstance3D
var col_node: CollisionShape3D
var broken: bool = false
var terrain: bool = false

func setup(p_name: String, model: Dictionary) -> void:
	model_name = p_name
	aabb = model["aabb"]
	base_color = model["color"]
	var low := p_name.to_lower()
	terrain = maxf(aabb.size.x, aabb.size.z) > 60.0 or low.contains("ground") or low.contains("road")
	mesh_node = MeshInstance3D.new()
	mesh_node.mesh = model["mesh"]
	mesh_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh_node.visibility_range_end = 56.0
	add_child(mesh_node)
	col_node = CollisionShape3D.new()
	col_node.shape = model["shape"]
	add_child(col_node)
	add_to_group("sa_object")

func destroy(force: bool = false, impulse_dir: Vector3 = Vector3.ZERO) -> bool:
	if broken or (terrain and not force):
		return false
	broken = true
	mesh_node.visible = false
	col_node.set_deferred("disabled", true)
	_spawn_debris(impulse_dir)
	var sc := get_tree().current_scene
	if sc != null and sc.get("physics_mod") != null:
		if model_name.to_lower().contains("hydrant") or model_name.to_lower().contains("fire"):
			sc.physics_mod.spawn_water_geyser(global_position)
		else:
			sc.physics_mod.spawn_impact_sparks(global_position + Vector3(0, 0.6, 0), base_color)
	get_tree().create_timer(RESPAWN_SECONDS).timeout.connect(_respawn)
	return true

func _respawn() -> void:
	if not is_inside_tree():
		return
	broken = false
	mesh_node.visible = true
	col_node.disabled = false

func _spawn_debris(impulse_dir: Vector3) -> void:
	var world_aabb := global_transform * aabb
	var size := world_aabb.size
	var count: int = clampi(int(maxf(size.x * size.y * size.z, 0.1) * 2.0), 3, MAX_DEBRIS)
	var cube: float = clampf(minf(size.x, minf(size.y, size.z)) * 0.35, 0.16, 0.85)
	var parent := get_tree().current_scene
	for i in count:
		var rb := RigidBody3D.new()
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		var s: float = cube * randf_range(0.65, 1.1)
		bm.size = Vector3(s, s, s)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = base_color.darkened(randf() * 0.25)
		bm.material = mat
		mi.mesh = bm
		rb.add_child(mi)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = bm.size
		cs.shape = bs
		rb.add_child(cs)
		rb.mass = 0.6
		rb.collision_layer = 2
		rb.collision_mask = 3
		parent.add_child(rb)
		rb.global_position = world_aabb.position + Vector3(randf() * size.x, randf() * size.y, randf() * size.z)
		rb.linear_velocity = impulse_dir * randf_range(3.0, 8.5) + Vector3(randf_range(-3, 3), randf_range(2, 6), randf_range(-3, 3))
		rb.angular_velocity = Vector3(randf_range(-8, 8), randf_range(-8, 8), randf_range(-8, 8))
		get_tree().create_timer(randf_range(4.0, 7.0)).timeout.connect(rb.queue_free)
