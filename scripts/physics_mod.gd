extends Node
## GTA 6 / Euphoria Physics & Destruction Mod:
## - Camera trauma shake on explosions, crashes & heavy gunfire
## - Shockwave ring + flash light + fiery particle bursts on explosions
## - Bullet/crash spark bursts & fire hydrant water geysers
## - Rear-tire drift smoke helper for vehicles
## - Interactive physics props (explosive fuel barrels, cones, crates)

var game: Node3D = null
var shake_trauma: float = 0.0
var _active_fx: int = 0
const MAX_FX := 14

# Camera feedback changes lens only, never the aim ray or player input.
func _process(delta: float) -> void:
	shake_trauma = move_toward(shake_trauma, 0.0, delta * 1.7)

func add_shake(amount: float) -> void:
	shake_trauma = maxf(shake_trauma, clampf(amount, 0.0, 1.0))

func camera_lens_pulse() -> float:
	var strength := smoothstep(0.0, 1.0, shake_trauma)
	return -1.6 * strength

func spawn_explosion_fx(pos: Vector3, radius: float = 4.5) -> void:
	var pl: Node3D = game.get("player") if game != null else null
	if pl != null:
		var d: float = pl.global_position.distance_to(pos)
		add_shake(clampf(1.0 - d / 25.0, 0.0, 1.0) * 0.82)
	if _active_fx >= MAX_FX:
		return
	_active_fx += 1
	var root := Node3D.new()
	add_child(root)
	root.global_position = pos

	# Expanding fireball & shockwave sphere
	var sphere := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.65
	sm.height = 1.3
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.52, 0.10, 0.85)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.45, 0.06)
	mat.emission_energy_multiplier = 1.5
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.material = mat
	sphere.mesh = sm
	sphere.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(sphere)

	# Brief bright explosion flash
	var fl := OmniLight3D.new()
	fl.light_color = Color(1.0, 0.62, 0.22)
	fl.light_energy = 2.3
	fl.omni_range = radius * 2.7
	fl.shadow_enabled = false
	root.add_child(fl)

	# Fiery ember burst
	var cp := CPUParticles3D.new()
	cp.one_shot = true
	cp.explosiveness = 0.92
	cp.amount = 24
	cp.lifetime = 0.95
	cp.direction = Vector3.UP
	cp.spread = 85.0
	cp.initial_velocity_min = 4.5
	cp.initial_velocity_max = 12.0
	cp.gravity = Vector3(0, -14.0, 0)
	var bm := BoxMesh.new()
	bm.size = Vector3(0.18, 0.18, 0.18)
	bm.material = mat
	cp.mesh = bm
	cp.emitting = true
	root.add_child(cp)

	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(sphere, "scale", Vector3.ONE * (radius * 1.1), 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.36)
	tw.tween_property(fl, "light_energy", 0.0, 0.34)
	get_tree().create_timer(1.1).timeout.connect(func():
		_active_fx = maxi(0, _active_fx - 1)
		if is_instance_valid(root):
			root.queue_free())

func spawn_impact_sparks(pos: Vector3, col: Color = Color(1.0, 0.78, 0.28)) -> void:
	if _active_fx >= MAX_FX:
		return
	_active_fx += 1
	var cp := CPUParticles3D.new()
	cp.one_shot = true
	cp.explosiveness = 0.95
	cp.amount = 10
	cp.lifetime = 0.35
	cp.direction = Vector3.UP
	cp.spread = 75.0
	cp.initial_velocity_min = 3.0
	cp.initial_velocity_max = 2.3
	cp.gravity = Vector3(0, -16.0, 0)
	var bm := BoxMesh.new()
	bm.size = Vector3(0.08, 0.08, 0.08)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 3.0
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.material = mat
	cp.mesh = bm
	add_child(cp)
	cp.global_position = pos
	cp.emitting = true
	get_tree().create_timer(0.45).timeout.connect(func():
		_active_fx = maxi(0, _active_fx - 1)
		if is_instance_valid(cp):
			cp.queue_free())

func spawn_water_geyser(pos: Vector3) -> void:
	if _active_fx >= MAX_FX:
		return
	_active_fx += 1
	var cp := CPUParticles3D.new()
	cp.amount = 26
	cp.lifetime = 1.15
	cp.direction = Vector3.UP
	cp.spread = 14.0
	cp.initial_velocity_min = 2.3
	cp.initial_velocity_max = 11.0
	cp.gravity = Vector3(0, -15.0, 0)
	var sm := SphereMesh.new()
	sm.radius = 0.14
	sm.height = 0.28
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.68, 0.90, 1.0, 0.72)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.material = mat
	cp.mesh = sm
	add_child(cp)
	cp.global_position = pos + Vector3(0, 0.25, 0)
	cp.emitting = true
	get_tree().create_timer(9.0).timeout.connect(func():
		_active_fx = maxi(0, _active_fx - 1)
		if is_instance_valid(cp):
			cp.queue_free())

func create_drift_smoke() -> CPUParticles3D:
	var cp := CPUParticles3D.new()
	cp.emitting = false
	cp.amount = 18
	cp.lifetime = 0.65
	cp.direction = Vector3(0, 0.4, -1.0)
	cp.spread = 28.0
	cp.initial_velocity_min = 1.2
	cp.initial_velocity_max = 3.0
	cp.gravity = Vector3(0, 1.4, 0)
	cp.scale_amount_min = 0.35
	cp.scale_amount_max = 0.95
	var sm := SphereMesh.new()
	sm.radius = 0.22
	sm.height = 0.44
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.86, 0.88, 0.92, 0.48)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.material = mat
	cp.mesh = sm
	return cp

## Spawns an interactive physics explosive barrel that detonates when shot or rammed hard!
func spawn_explosive_barrel(parent: Node, pos: Vector3) -> RigidBody3D:
	var rb := RigidBody3D.new()
	rb.collision_layer = 2
	rb.collision_mask = 1 | 2 | 4 | 8 | 16
	rb.mass = 24.0
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.32
	cyl.bottom_radius = 0.32
	cyl.height = 0.96
	cyl.radial_segments = 12
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.88, 0.14, 0.12)
	mat.roughness = 0.35
	mat.metallic = 0.45
	cyl.material = mat
	mi.mesh = cyl
	mi.visibility_range_end = 65.0
	rb.add_child(mi)
	# Yellow hazard stripe
	var st := MeshInstance3D.new()
	var scyl := CylinderMesh.new()
	scyl.top_radius = 0.33
	scyl.bottom_radius = 0.33
	scyl.height = 0.18
	scyl.radial_segments = 12
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.98, 0.82, 0.10)
	scyl.material = smat
	st.mesh = scyl
	rb.add_child(st)
	var cs := CollisionShape3D.new()
	var csh := CylinderShape3D.new()
	csh.radius = 0.32
	csh.height = 0.96
	cs.shape = csh
	rb.add_child(cs)
	rb.set_meta("explosive_barrel", true)
	rb.set_meta("hp", 26.0)
	parent.add_child(rb)
	rb.global_position = pos + Vector3(0, 0.5, 0)
	return rb

func damage_barrel(rb: RigidBody3D, dmg: float) -> void:
	if rb == null or not is_instance_valid(rb) or not bool(rb.get_meta("explosive_barrel", false)):
		return
	var hp: float = float(rb.get_meta("hp", 26.0)) - dmg
	rb.set_meta("hp", hp)
	spawn_impact_sparks(rb.global_position + Vector3(0, 0.2, 0), Color(1.0, 0.65, 0.15))
	if hp <= 0.0:
		rb.set_meta("explosive_barrel", false)
		var pos := rb.global_position
		rb.queue_free()
		if game != null and game.get("world") != null:
			game.world.explode(pos, 5.2, 24.0)
		if game != null and game.has_method("on_explosion"):
			game.on_explosion(pos, 5.2)
		else:
			spawn_explosion_fx(pos, 5.2)

func spawn_physics_prop(parent: Node, pos: Vector3, kind: String) -> RigidBody3D:
	var rb := RigidBody3D.new()
	rb.collision_layer = 2
	rb.collision_mask = 1 | 2 | 4 | 8 | 16
	var mi := MeshInstance3D.new()
	mi.visibility_range_end = 55.0
	var cs := CollisionShape3D.new()
	if kind == "cone":
		rb.mass = 3.5
		var c := CylinderMesh.new()
		c.top_radius = 0.05; c.bottom_radius = 0.24; c.height = 0.68; c.radial_segments = 8
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(1.0, 0.36, 0.04)
		m.roughness = 0.45
		c.material = m
		mi.mesh = c
		var b := BoxShape3D.new()
		b.size = Vector3(0.42, 0.68, 0.42)
		cs.shape = b
	else:
		rb.mass = 12.0
		var bm := BoxMesh.new()
		bm.size = Vector3(0.85, 0.85, 0.85)
		var m2 := StandardMaterial3D.new()
		m2.albedo_color = Color(0.62, 0.44, 0.24)
		m2.roughness = 0.88
		bm.material = m2
		mi.mesh = bm
		var b2 := BoxShape3D.new()
		b2.size = Vector3(0.85, 0.85, 0.85)
		cs.shape = b2
	rb.add_child(mi)
	rb.add_child(cs)
	parent.add_child(rb)
	rb.global_position = pos + Vector3(0, 0.45, 0)
	return rb
