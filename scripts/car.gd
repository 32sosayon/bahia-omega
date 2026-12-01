class_name Car
extends VehicleBody3D
## Real 3D GTA San Andreas vehicle powered by extracted DFF/TXD meshes, carcols.dat metallic
## clearcoat paint, authentic handling.cfg physics, rotating 3D wheels, headlights/brake lights,
## police strobes, nitro, handbrake drift, and PathNet traffic/pursuit AI.
## Forward is local +Z, steering + turns left.

enum Driver { NONE, PLAYER, AI, COP }

var spec: Dictionary = {}
var model_key: String = "sultan"
var driver: int = Driver.NONE
var health: float = 100.0
var wrecked: bool = false
var world
var net: PathNet
var route_prev: int = -1
var route_next: int = -1
var wheels: Array[VehicleWheel3D] = []
var rear: Array[VehicleWheel3D] = []
var _prev_vel := Vector3.ZERO
var _engine_n: float = 8500.0
var _ntrac: int = 2
var _steer_in: float = 0.0
var force_siren: bool = false   # patrulla aparcada con las luces encendidas (eventos)
var burning: bool = false
var burn_t: float = 0.0
var _fire: CPUParticles3D = null
var _vmax: float = 48.0
var _lock: float = 0.52
var _brake_n: float = 34.0
var _slip: float = 3.2
var _smoke: CPUParticles3D
var _drift_smoke: CPUParticles3D = null
var _lightbar: Array[MeshInstance3D] = []
var _siren_light: OmniLight3D = null
var _headlights: Array[MeshInstance3D] = []
var _headlight_spot: SpotLight3D = null
var _brake_lights: Array[MeshInstance3D] = []
var _nitro_flames: Array[MeshInstance3D] = []
var _body_mesh: MeshInstance3D = null
var _flash: float = 0.0
var _horn_cd: float = 0.0
var _siren_cd: float = 0.0
var nitro_charge: float = 100.0
var nitro_active: bool = false
var hyd_cd: float = 0.0
var panic_t: float = 0.0
var panic_from := Vector3.ZERO

# AI state
var ai_dir := Vector3i(0, 0, 1)
var ai_lane: float = 0.0
var ai_turned_at := Vector2i(99999, 99999)
var ai_target := Vector3.ZERO
var ai_stuck: float = 0.0
var ai_reverse: float = 0.0
var chase_target: Node3D = null

static var _mats: Dictionary = {}

func setup(p_spec: Dictionary, p_world, color_variant: int = -1) -> void:
	spec = p_spec
	world = p_world
	model_key = str(spec.get("model", "sultan")).to_lower()
	var style: String = str(spec.get("style", "sedan"))
	mass = clampf(float(spec.get("mass", 1450.0)), 850.0, 3200.0)
	_vmax = clampf(float(spec.get("max_kmh", 180.0)) / 3.6, 26.0, 68.0)
	_engine_n = mass * clampf(float(spec.get("accel", 24.0)) * 0.30, 6.0, 11.5)   # fuerza TOTAL (N); se reparte entre las ruedas motrices
	_lock = deg_to_rad(clampf(float(spec.get("steer_deg", 32.0)), 24.0, 48.0)) * 0.92  # VC: wider lock
	_brake_n = clampf(mass * 0.19 * clampf(float(spec.get("brake", 9.0)) / 9.0, 0.85, 1.25), 150.0, 620.0)   # frenada fuerte, proporcional a la masa (medido ~9 m/s2)
	_slip = clampf(1.2 + float(spec.get("traction", 0.78)) * 2.2, 2.0, 4.0)             # VC: slightly looser traction

	collision_layer = 8
	collision_mask = 1 | 2 | 4 | 8 | 16
	continuous_cd = true
	angular_damp = 0.9
	linear_damp = 0.02
	contact_monitor = true
	max_contacts_reported = 6
	body_entered.connect(_on_body_entered)

	var pm := PhysicsMaterial.new()
	pm.friction = 0.18
	pm.bounce = 0.0
	physics_material_override = pm

	var assets: SAAssets = world.assets if (world != null and world.get("assets") != null) else null
	var car_data: Dictionary = assets.get_car(model_key, color_variant) if assets != null else {}

	if not car_data.is_empty():
		_build_real_car(car_data, style, assets)
	else:
		_build_fallback_car(style)
	_ntrac = 0
	for wh in wheels:
		if wh.use_as_traction:
			_ntrac += 1
	_ntrac = maxi(1, _ntrac)
	_build_smoke()

func _build_real_car(car_data: Dictionary, style: String, assets: SAAssets) -> void:
	var aabb: AABB = car_data["aabb"]
	# Extracted GTA cars face -Z; rotate body visual 180 deg so local +Z is the car's nose.
	_body_mesh = MeshInstance3D.new()
	_body_mesh.mesh = car_data["mesh"]
	_body_mesh.rotation.y = PI
	_body_mesh.visibility_range_end = 115.0
	_body_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_body_mesh)

	var wheel_list: Array = car_data.get("wheels", [])
	if wheel_list.is_empty():
		var wx: float = aabb.size.x * 0.5 - 0.14
		var wz: float = aabb.size.z * 0.5 * 0.62
		for sx in [-1, 1]:
			for sz in [-1, 1]:
				wheel_list.append({"pos": Vector3(sx * wx, aabb.position.y + 0.36, sz * wz), "front": sz < 0, "left": sx < 0})

	var avg_wheel_y: float = 0.0
	for wd in wheel_list:
		avg_wheel_y += (wd["pos"] as Vector3).y
	avg_wheel_y /= maxf(1.0, float(wheel_list.size()))

	# Mirror Z & X because the mesh is rotated 180 deg around Y
	var cx: float = -aabb.get_center().x
	var cz: float = -aabb.get_center().z

	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0.0, avg_wheel_y - 0.08, cz)  # VC: lower CoM = flatter, sportier cornering

	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	var box_h: float = maxf(0.58, aabb.size.y * 0.52)
	bs.size = Vector3(maxf(1.3, aabb.size.x * 0.88), box_h, maxf(2.4, aabb.size.z * 0.92))
	cs.shape = bs
	cs.position = Vector3(cx, maxf(avg_wheel_y + box_h * 0.5 + 0.08, aabb.position.y + aabb.size.y * 0.55), cz)
	add_child(cs)

	var drive: String = str(spec.get("drive", "R"))
	var wheel_mesh: Variant = car_data.get("wheel_mesh", null)
	for wd in wheel_list:
		var wp_raw: Vector3 = wd["pos"]
		# Rotate wheel offset 180 deg around Y to match rotated car body (+Z front)
		var wp := Vector3(-wp_raw.x, wp_raw.y + 0.17, -wp_raw.z)
		var is_front: bool = bool(wd["front"])
		var is_left_after_rot: bool = not bool(wd["left"])
		var w := VehicleWheel3D.new()
		w.position = wp
		w.wheel_radius = 0.36
		w.wheel_rest_length = 0.19
		w.suspension_travel = 0.28
		w.suspension_stiffness = 62.0
		w.suspension_max_force = mass * 18.0
		w.damping_compression = 4.2
		w.damping_relaxation = 5.2
		w.wheel_friction_slip = _slip
		w.wheel_roll_influence = 0.08  # VC: low roll = more sideways drift feel
		w.use_as_steering = is_front
		w.use_as_traction = (drive == "4") or (drive == "R" and not is_front) or (drive == "F" and is_front)
		add_child(w)
		wheels.append(w)
		if not is_front:
			rear.append(w)
		if wheel_mesh != null:
			var wm := MeshInstance3D.new()
			wm.mesh = wheel_mesh
			if is_left_after_rot:
				wm.rotation.y = PI
			w.add_child(wm)

	if assets != null:
		var shad := assets.create_contact_shadow(aabb.size.x * 0.56, aabb.size.z * 0.54, 0.58)
		shad.position = Vector3(cx, avg_wheel_y - 0.30, cz)
		add_child(shad)

	# Front is at +Z (was aabb.position.z when facing -Z -> mirrored = -aabb.position.z)
	var front_z: float = -aabb.position.z + 0.02
	var rear_z: float = -(aabb.position.z + aabb.size.z) - 0.02
	var light_y: float = avg_wheel_y + 0.44
	var half_w: float = aabb.size.x * 0.34

	# Headlights (+Z front)
	var hmat := _mat(Color(1.0, 0.96, 0.84), true, 2.6)
	for sx in [-half_w, half_w]:
		_headlights.append(_box(Vector3(0.26, 0.12, 0.06), Vector3(sx, light_y, front_z), hmat))

	# Dynamic spotlight beam (enabled when driven or at night)
	_headlight_spot = SpotLight3D.new()
	_headlight_spot.light_color = Color(1.0, 0.94, 0.80)
	_headlight_spot.light_energy = 3.2
	_headlight_spot.spot_range = 34.0
	_headlight_spot.spot_angle = 42.0
	_headlight_spot.shadow_enabled = false
	_headlight_spot.position = Vector3(0.0, light_y + 0.08, front_z + 0.1)
	_headlight_spot.rotation_degrees = Vector3(-8.0, 180.0, 0.0) # SpotLight points -Z, rotate 180 to point +Z
	_headlight_spot.visible = false
	add_child(_headlight_spot)

	# Rear brake/tail lights (-Z rear)
	var bmat := _mat(Color(1.0, 0.08, 0.06), true, 2.8)
	for sx in [-half_w, half_w]:
		var bl := _box(Vector3(0.28, 0.12, 0.06), Vector3(sx, light_y + 0.04, rear_z), bmat)
		bl.visible = false
		_brake_lights.append(bl)

	# Nitro exhaust flames (-Z rear)
	var fmat := _mat(Color(0.08, 0.85, 1.0), true, 3.6)
	for sx in [-0.40, 0.40]:
		var fm := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.02
		cyl.bottom_radius = 0.09
		cyl.height = 0.65
		cyl.material = fmat
		fm.mesh = cyl
		fm.rotation.x = -PI * 0.5
		fm.position = Vector3(sx, avg_wheel_y + 0.14, rear_z - 0.30)
		fm.visible = false
		add_child(fm)
		_nitro_flames.append(fm)

	# Police lightbar + strobe OmniLight
	if style == "police" or model_key == "copcarla":
		var top_y: float = aabb.position.y + aabb.size.y + 0.06
		_lightbar.append(_box(Vector3(0.32, 0.11, 0.18), Vector3(-0.24, top_y, cz), _mat(Color(1.0, 0.08, 0.08), true, 3.5)))
		_lightbar.append(_box(Vector3(0.32, 0.11, 0.18), Vector3(0.24, top_y, cz), _mat(Color(0.08, 0.38, 1.0), true, 3.5)))
		_siren_light = OmniLight3D.new()
		_siren_light.omni_range = 14.0
		_siren_light.light_energy = 2.4
		_siren_light.shadow_enabled = false
		_siren_light.position = Vector3(0.0, top_y + 0.25, cz)
		_siren_light.visible = false
		add_child(_siren_light)

func _build_fallback_car(style: String) -> void:
	var sz := Vector3(1.95, 1.35, 4.5)
	var col := Color(0.95, 0.95, 0.97) if style == "police" else Color(0.85, 0.18, 0.18)
	_box(Vector3(sz.x, sz.y * 0.48, sz.z), Vector3(0, 0.55, 0), _mat(col, false), true)
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, -0.1, 0)
	for sx in [-1, 1]:
		for fz in [1, -1]:
			var w := VehicleWheel3D.new()
			w.position = Vector3(sx * 0.85, 0.42, fz * 1.45)
			w.wheel_radius = 0.36
			w.wheel_rest_length = 0.22
			w.suspension_travel = 0.28
			w.suspension_stiffness = 48.0
			w.damping_compression = 3.5
			w.damping_relaxation = 4.5
			w.suspension_max_force = mass * 16.0
			w.wheel_friction_slip = _slip
			w.use_as_steering = fz > 0
			w.use_as_traction = true
			add_child(w)
			wheels.append(w)
			if fz < 0:
				rear.append(w)

func _mat(c: Color, emit: bool = false, emit_energy: float = 1.8) -> StandardMaterial3D:
	var key := "%s|%d|%.1f" % [c.to_html(), 1 if emit else 0, emit_energy]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.28 if not emit else 0.4
	m.metallic = 0.42 if not emit else 0.0
	if emit:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emit_energy
	_mats[key] = m
	return m

func _box(size: Vector3, pos: Vector3, mat: Material, collide: bool = false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = mat
	mi.mesh = bm
	mi.position = pos
	add_child(mi)
	if collide:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		cs.shape = bs
		cs.position = pos
		add_child(cs)
	return mi

func _build_smoke() -> void:
	_smoke = CPUParticles3D.new()
	_smoke.emitting = false
	_smoke.amount = 28
	_smoke.lifetime = 1.4
	_smoke.direction = Vector3.UP
	_smoke.spread = 22.0
	_smoke.initial_velocity_min = 1.0
	_smoke.initial_velocity_max = 2.4
	_smoke.gravity = Vector3(0, 0.7, 0)
	_smoke.scale_amount_min = 0.35
	_smoke.scale_amount_max = 0.95
	var sm := SphereMesh.new()
	sm.radius = 0.28
	sm.height = 0.56
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.16, 0.16, 0.18, 0.58)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.material = mat
	_smoke.mesh = sm
	_smoke.position = Vector3(0, 0.85, 1.45)
	add_child(_smoke)
	call_deferred("_attach_drift_smoke")

func _attach_drift_smoke() -> void:
	if get_tree() == null:
		return
	var sc := get_tree().current_scene
	if sc != null and sc.get("physics_mod") != null:
		_drift_smoke = sc.physics_mod.create_drift_smoke()
		_drift_smoke.position = Vector3(0, 0.28, -1.65)
		add_child(_drift_smoke)

func speed_kmh() -> float:
	return linear_velocity.length() * 3.6

func forward_speed() -> float:
	return (global_transform.basis.inverse() * linear_velocity).z

func panic_away(from_pos: Vector3) -> void:
	if driver == Driver.AI and not wrecked:
		panic_t = randf_range(6.0, 10.0)
		panic_from = from_pos

func trigger_hydraulics() -> void:
	if hyd_cd > 0.0 or wrecked:
		return
	hyd_cd = 0.55
	apply_central_impulse(Vector3(0, mass * 4.4, 0))
	apply_torque_impulse(global_transform.basis.x * mass * 1.2)
	var sc := get_tree().current_scene
	if sc != null and sc.has_method("play_sfx"):
		sc.play_sfx("hydraulics", -8.0, 1.0)

func _physics_process(delta: float) -> void:
	if hyd_cd > 0.0:
		hyd_cd = maxf(0.0, hyd_cd - delta)
	if _horn_cd > 0.0:
		_horn_cd = maxf(0.0, _horn_cd - delta)
	if _siren_cd > 0.0:
		_siren_cd = maxf(0.0, _siren_cd - delta)
	if panic_t > 0.0:
		panic_t = maxf(0.0, panic_t - delta)
	if burning and not wrecked:
		burn_t -= delta
		if burn_t <= 0.0:
			_explode()

	var throttle: float = 0.0
	var steer: float = 0.0
	var brake_in: float = 0.0
	var handbrake: bool = false
	nitro_active = false

	if not wrecked:
		match driver:
			Driver.PLAYER:
				if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP): throttle += 1.0
				if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN): throttle -= 1.0
				if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT): steer += 1.0
				if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT): steer -= 1.0
				handbrake = Input.is_physical_key_pressed(KEY_SPACE)
				if TouchState.active and TouchState.in_vehicle:
					# volante analogico + pedales tactiles (se suman al teclado)
					throttle = clampf(throttle + TouchState.throttle, -1.0, 1.0)
					steer = clampf(steer - TouchState.steer, -1.0, 1.0)   # en el coche, izquierda = +
					handbrake = handbrake or TouchState.handbrake
				if throttle > 0.1 and (Input.is_physical_key_pressed(KEY_SHIFT) or TouchState.nitro) and nitro_charge > 4.0:
					nitro_active = true
					nitro_charge = maxf(0.0, nitro_charge - 28.0 * delta)
				else:
					nitro_charge = minf(100.0, nitro_charge + 14.0 * delta)
			Driver.AI:
				var r := _ai_traffic(delta)
				throttle = r.x
				steer = r.y
				brake_in = r.z
			Driver.COP:
				var r2 := _ai_chase(delta)
				throttle = r2.x
				steer = r2.y
				brake_in = r2.z

	var fs: float = forward_speed()
	var spd: float = linear_velocity.length()
	if throttle < 0.0 and fs > 1.5:
		brake_in = maxf(brake_in, -throttle)
		throttle = 0.0
	elif throttle > 0.0 and fs < -1.5:
		brake_in = maxf(brake_in, throttle)
		throttle = 0.0

	var eff_vmax: float = _vmax * (1.35 if nitro_active else 1.0)
	var limiter: float = clampf(1.0 - pow(spd / eff_vmax, 3.0), 0.0, 1.0)
	var eng_mult: float = 1.85 if nitro_active else 1.0
	engine_force = throttle * (_engine_n / float(_ntrac)) * eng_mult * (limiter if throttle > 0.0 else 0.45)

	var lock_now: float = _lock / (1.0 + spd * 0.038)  # VC: steering stays wider at speed
	if driver == Driver.PLAYER:
		# entrada suavizada: el teclado no es todo-o-nada, y al soltar el volante vuelve rapido al centro
		_steer_in = move_toward(_steer_in, steer, delta * (4.5 if absf(steer) > 0.01 else 9.0))
		steer = _steer_in
	steering = move_toward(steering, steer * lock_now, delta * 5.0)

	var parked: bool = driver == Driver.NONE or wrecked
	brake = brake_in * _brake_n + (_brake_n * 0.45 if parked else 0.0) + (0.8 if absf(throttle) < 0.05 else 0.0)
	for w in rear:
		w.brake = _brake_n * 1.6 if handbrake else 0.0   # VC: stronger handbrake lock
		w.wheel_friction_slip = _slip * (0.28 if handbrake else 1.0)  # VC: more wheel spin on handbrake
	if _drift_smoke != null:
		var lat_v: float = absf((global_transform.basis.inverse() * linear_velocity).x)
		_drift_smoke.emitting = (not wrecked) and spd > 5.0 and (handbrake or lat_v > 4.2)

	# Aerodynamic drag + gentle anti-roll stabilization
	var drag_f := -linear_velocity * spd * float(spec.get("drag", 2.0)) * 0.20 - linear_velocity * 10.0
	apply_central_force(drag_f)
	if driver == Driver.PLAYER and not handbrake and spd > 3.0 and not wrecked:
		var lat: float = (global_transform.basis.inverse() * linear_velocity).x
		apply_central_force(-global_transform.basis.x * lat * mass * 3.2)
		if absf(steer) < 0.1:
			apply_torque(-Vector3.UP * angular_velocity.y * mass * 0.9)
	var up_dot: float = global_transform.basis.y.dot(Vector3.UP)
	if up_dot > 0.42 and up_dot < 0.99:
		apply_torque(global_transform.basis.y.cross(Vector3.UP) * mass * 6.0)

	# Visual feedback: nitro flames, brake lights
	for fm in _nitro_flames:
		fm.visible = nitro_active
		if nitro_active:
			fm.scale = Vector3(1.0, randf_range(0.85, 1.35), 1.0)
	var braking_vis: bool = (brake_in > 0.1 or handbrake or (driver != Driver.NONE and throttle < -0.1)) and not wrecked
	for bl in _brake_lights:
		bl.visible = braking_vis

	var dv: float = (linear_velocity - _prev_vel).length()
	if dv > 9.5 and not wrecked:
		damage(dv * float(spec.get("dmg_mult", 0.5)) * 1.5)
		var sc := get_tree().current_scene
		if sc != null and sc.get("physics_mod") != null:
			sc.physics_mod.spawn_impact_sparks(global_position + Vector3(0, 0.5, 0) + global_transform.basis.z * 1.6, Color(1.0, 0.78, 0.25))
			if driver == Driver.PLAYER:
				sc.physics_mod.add_shake(clampf(dv / 26.0, 0.15, 0.65))
		if driver == Driver.PLAYER and sc != null and sc.has_method("play_sfx"):
			sc.play_sfx("crash", -9.0, randf_range(0.85, 1.15))
	_prev_vel = linear_velocity
	if global_position.y < -30.0:
		queue_free()

func _process(delta: float) -> void:
	var sc := get_tree().current_scene
	var is_dark: bool = false
	if sc != null and sc.has_method("is_night_or_dusk"):
		is_dark = bool(sc.is_night_or_dusk())
	var hl_on: bool = (driver != Driver.NONE) and (is_dark or driver == Driver.PLAYER) and not wrecked
	for hl in _headlights:
		hl.visible = hl_on
	if _headlight_spot != null:
		_headlight_spot.visible = (driver == Driver.PLAYER and is_dark and not wrecked)

	if not _lightbar.is_empty():
		var active_siren: bool = (driver == Driver.COP) or force_siren or (sc != null and sc.has_method("wanted") and int(sc.wanted()) > 0 and driver != Driver.NONE)
		if active_siren and not wrecked:
			_flash += delta
			var on: bool = int(_flash * 7.5) % 2 == 0
			_lightbar[0].visible = on
			_lightbar[1].visible = not on
			if _siren_light != null:
				_siren_light.visible = true
				_siren_light.light_color = Color(1.0, 0.12, 0.12) if on else Color(0.12, 0.42, 1.0)
			if _siren_cd <= 0.0 and sc != null and sc.has_method("play_sfx"):
				var pl: Node3D = sc.get("player")
				if pl != null and pl.global_position.distance_to(global_position) < 42.0:
					_siren_cd = 1.65
					sc.play_sfx("siren", -15.0, randf_range(0.95, 1.08))
		else:
			_lightbar[0].visible = false
			_lightbar[1].visible = false
			if _siren_light != null:
				_siren_light.visible = false

func damage(amount: float) -> void:
	if wrecked:
		return
	health -= amount
	if health < 40.0:
		_smoke.emitting = true
	if health <= 0.0 and not burning:
		# primero se incendia: hay unos segundos para salir antes de que explote
		burning = true
		burn_t = 4.5 if driver != Driver.NONE else 2.5
		var sc := get_tree().current_scene
		if driver == Driver.PLAYER and sc != null and sc.has_method("toast"):
			sc.toast("¡EL COCHE ARDE! SAL (E) ANTES DE QUE EXPLOTE")
		_attach_fire()

func _attach_fire() -> void:
	if _fire != null:
		return
	_fire = CPUParticles3D.new()
	_fire.amount = 24
	_fire.lifetime = 0.7
	_fire.direction = Vector3.UP
	_fire.spread = 18.0
	_fire.initial_velocity_min = 1.5
	_fire.initial_velocity_max = 3.2
	_fire.gravity = Vector3(0, 1.5, 0)
	var sm := SphereMesh.new()
	sm.radius = 0.2
	sm.height = 0.4
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.45, 0.08, 0.85)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.4, 0.05)
	mat.emission_energy_multiplier = 3.0
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.material = mat
	_fire.mesh = sm
	_fire.position = Vector3(0, 0.9, 1.4)
	add_child(_fire)
	_fire.emitting = true

func _explode() -> void:
	wrecked = true
	if _body_mesh != null:
		_body_mesh.material_override = _mat(Color(0.08, 0.07, 0.07), false)
	_smoke.emitting = true
	apply_central_impulse(Vector3(randf_range(-1, 1), 5.5, randf_range(-1, 1)) * mass)
	if world != null:
		world.explode(global_position + Vector3(0, 0.5, 0), 3.6, 15.0)
	get_tree().call_group("game", "on_car_exploded", self)
	if driver == Driver.PLAYER:
		get_tree().call_group("player", "force_exit_car", true)

func _on_body_entered(body: Node) -> void:
	var rel: float = linear_velocity.length()
	if body is Mob and rel > 4.2:
		(body as Mob).hit_by_vehicle(linear_velocity, self)
	elif body is Player and rel > 6.5:
		(body as Player).hit_by_vehicle(linear_velocity, self)
	elif body is RigidBody3D and rel > 7.0 and bool((body as Node).get_meta("explosive_barrel", false)):
		var sc := get_tree().current_scene
		if sc != null and sc.get("physics_mod") != null:
			sc.physics_mod.damage_barrel(body as RigidBody3D, 35.0)

# ---------------------------------------------------------------- traffic AI
const LANE_SPEED := 12.0

func _ai_net(delta: float) -> Vector3:
	var p := global_position
	if route_next < 0 or route_next >= net.count:
		route_next = net.nearest(p, 80.0)
		route_prev = -1
		if route_next < 0:
			return Vector3(0, 0, 1.0)
	var tgt: Vector3 = net.pos[route_next]
	var to := tgt - p
	to.y = 0.0
	if to.length() < 8.5:
		var heading := global_transform.basis.z
		heading.y = 0.0
		var nxt: int = net.pick_next(route_next, route_prev, heading)
		route_prev = route_next
		route_next = nxt if nxt >= 0 else net.nearest(p, 80.0)
		tgt = net.pos[route_next]
	var seg := tgt - net.pos[route_prev] if route_prev >= 0 else (tgt - p)
	seg.y = 0.0
	var aim := tgt
	if seg.length() > 1.0:
		var right := seg.normalized().cross(Vector3.UP)
		aim = tgt + right * 2.1
	var desired: float = 24.0 if panic_t > 0.0 else (LANE_SPEED + 2.5)
	var local := global_transform.affine_inverse() * aim
	var turn: float = absf(atan2(local.x, local.z))
	if turn > 0.7 and panic_t <= 0.0:
		desired = 5.5
	if panic_t <= 0.0 and _obstacle_ahead(12.5):
		desired = 0.0
		if _horn_cd <= 0.0:
			_horn_cd = randf_range(3.5, 6.5)
			var sc := get_tree().current_scene
			if sc != null and sc.has_method("play_sfx"):
				var pl: Node3D = sc.get("player")
				if pl != null and pl.global_position.distance_to(p) < 28.0:
					sc.play_sfx("horn", -13.0, randf_range(0.92, 1.10))
	return _drive_to(aim, desired, delta)

func _ai_traffic(delta: float) -> Vector3:
	if net != null and not net.is_empty():
		return _ai_net(delta)
	return Vector3(0, 0, 1.0)

func _ai_chase(delta: float) -> Vector3:
	if chase_target == null or not is_instance_valid(chase_target):
		return _ai_traffic(delta)
	var tgt := chase_target.global_position
	var d: float = global_position.distance_to(tgt)
	var desired: float = 26.0 if d > 22.0 else (10.0 if d > 7.5 else 0.0)
	return _drive_to(tgt, desired, delta)

func _drive_to(target: Vector3, desired: float, delta: float) -> Vector3:
	var local := global_transform.affine_inverse() * target
	var ang: float = atan2(local.x, local.z)
	var steer: float = clampf(ang * 1.65, -1.0, 1.0)
	var fs: float = forward_speed()
	var thr: float = 0.0
	var brk: float = 0.0
	if ai_reverse > 0.0:
		ai_reverse -= delta
		return Vector3(-0.6, -steer, 0.0)
	if fs < desired - 1.0:
		thr = 0.78 if panic_t <= 0.0 else 1.0
	elif fs > desired + 2.0:
		brk = 0.65
	if absf(ang) > 0.9 and fs > 6.5:
		brk = maxf(brk, 0.55)
		thr = 0.0
	if thr > 0.0 and linear_velocity.length() < 0.6:
		ai_stuck += delta
		if ai_stuck > 2.4:
			ai_stuck = 0.0
			ai_reverse = 1.35
	else:
		ai_stuck = 0.0
	if desired == 0.0:
		brk = 1.0
		thr = 0.0
	return Vector3(thr, steer, brk)

func _obstacle_ahead(dist: float) -> bool:
	var from := global_position + Vector3(0, 0.85, 0) + global_transform.basis.z * 2.5
	var to := from + global_transform.basis.z * dist
	var q := PhysicsRayQueryParameters3D.create(from, to, 4 | 8 | 16, [get_rid()])
	return not get_world_3d().direct_space_state.intersect_ray(q).is_empty()
