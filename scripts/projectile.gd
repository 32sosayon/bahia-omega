class_name Projectile
extends RigidBody3D
## Grenade (bouncing, fused) or rocket (straight, explodes on impact).

var rocket := false
var world
var game: Node
var _t := 0.0
var _done := false

func _ready() -> void:
	collision_layer = 0
	collision_mask = 1 | 2 | 8 | 16
	continuous_cd = true
	contact_monitor = true
	max_contacts_reported = 2
	body_entered.connect(_on_hit)
	var mi := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	var cs := CollisionShape3D.new()
	if rocket:
		var bm := BoxMesh.new()
		bm.size = Vector3(0.18, 0.18, 0.7)
		mat.albedo_color = Color(0.3, 0.35, 0.3)
		bm.material = mat
		mi.mesh = bm
		var bs := BoxShape3D.new()
		bs.size = Vector3(0.18, 0.18, 0.5)
		cs.shape = bs
		gravity_scale = 0.05
		mass = 3.0
		var fl := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.14
		sm.height = 0.28
		var fm := StandardMaterial3D.new()
		fm.albedo_color = Color(1, 0.6, 0.1)
		fm.emission_enabled = true
		fm.emission = Color(1, 0.5, 0.1)
		fm.emission_energy_multiplier = 3.0
		sm.material = fm
		fl.mesh = sm
		fl.position = Vector3(0, 0, 0.4)
		add_child(fl)
	else:
		var sm2 := SphereMesh.new()
		sm2.radius = 0.12
		sm2.height = 0.24
		mat.albedo_color = Color(0.2, 0.3, 0.15)
		sm2.material = mat
		mi.mesh = sm2
		var ss := SphereShape3D.new()
		ss.radius = 0.12
		cs.shape = ss
		mass = 0.4
		var pm := PhysicsMaterial.new()
		pm.bounce = 0.45
		pm.friction = 0.6
		physics_material_override = pm
	add_child(mi)
	add_child(cs)

func launch(dir: Vector3) -> void:
	if rocket:
		look_at(global_position + dir, Vector3.UP)
		rotate_object_local(Vector3.UP, PI)
		linear_velocity = dir * 48.0
	else:
		linear_velocity = dir * 17.0 + Vector3(0, 4.0, 0)
		angular_velocity = Vector3(randf() * 8, randf() * 8, 0)

func _physics_process(delta: float) -> void:
	_t += delta
	if (not rocket and _t > 2.3) or (rocket and _t > 6.0):
		_boom()

func _on_hit(_b: Node) -> void:
	if rocket and _t > 0.05:
		_boom()

func _boom() -> void:
	if _done:
		return
	_done = true
	var r := 4.6 if rocket else 3.6
	var p := 22.0 if rocket else 16.0
	if world:
		world.explode(global_position, r, p)
	if game:
		game.on_explosion(global_position, r)
	queue_free()
