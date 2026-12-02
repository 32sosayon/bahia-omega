extends CharacterBody3D
## Original creatures for the blocks realm; no externally supplied models or sounds.

signal avatar_damaged(amount: float, attack_position: Vector3, label: String)
signal defeated(label: String, at: Vector3)

enum Kind { GOLDWING, BASALT }
enum Attack { READY, WINDUP, LUNGE, RECOVER }

const LABELS := ["Alita dorada", "Sierpe de basalto"]
const DETECTION := 7.0
const WINDUP_TIME := 0.56
const LUNGE_TIME := 0.24
const RECOVERY_TIME := 1.20
const DAMAGE := 14.0
const COLLISION_LAYER := 32

static var _materials: Dictionary = {}
var kind: Kind
var _avatar: CharacterBody3D
var _body: Node3D
var _limbs: Array[Node3D] = []
var _indicator: MeshInstance3D
var _home: Vector3
var _wander_yaw := 0.0
var _phase := 0.0
var _state := Attack.READY
var _timer := 0.0
var _charge_dir := Vector3.ZERO
var _did_hit := false
var health := 36.0

func configure(variant: Kind, target: CharacterBody3D, at: Vector3, serial: int) -> void:
	kind = variant
	_avatar = target
	position = at
	_home = at
	_phase = fmod(float(serial) * 1.27, TAU)
	_wander_yaw = _phase

func _ready() -> void:
	name = LABELS[kind]
	add_to_group("mcpy_creature")
	add_to_group("mcpy_passive" if kind == Kind.GOLDWING else "mcpy_hostile")
	collision_layer = COLLISION_LAYER
	collision_mask = 1
	floor_snap_length = .20
	if kind == Kind.GOLDWING:
		motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	var hull := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = .30 if kind == Kind.BASALT else .20
	shape.height = .74 if kind == Kind.BASALT else .42
	hull.shape = shape
	hull.position.y = .37 if kind == Kind.BASALT else .08
	add_child(hull)
	_body = Node3D.new()
	add_child(_body)
	if kind == Kind.GOLDWING:
		_make_goldwing()
	else:
		_make_basalt()

func _box(parent: Node3D, at: Vector3, size: Vector3, hue: Color) -> MeshInstance3D:
	var visual := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	visual.mesh = mesh
	visual.position = at
	visual.material_override = _pixel_material(hue)
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(visual)
	return visual

static func _pixel_material(hue: Color) -> StandardMaterial3D:
	var key := hue.to_html(false)
	if _materials.has(key):
		return _materials[key]
	var image := Image.create_empty(8, 8, false, Image.FORMAT_RGB8)
	for y in 8:
		for x in 8:
			var noise := float(posmod(x * 7 + y * 5 + x * y * 3, 13)) / 65.0 - .09
			image.set_pixel(x, y, hue.lightened(noise) if noise > 0.0 else hue.darkened(-noise))
	var out := StandardMaterial3D.new()
	out.albedo_texture = ImageTexture.create_from_image(image)
	out.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	out.roughness = .93
	_materials[key] = out
	return out

func _append_joint(at: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = at
	_body.add_child(n)
	_limbs.append(n)
	return n

func _make_goldwing() -> void:
	_box(_body, Vector3.ZERO, Vector3(.29, .26, .49), Color("#e1ad54"))
	_box(_body, Vector3(0, .09, .25), Vector3(.26, .25, .23), Color("#ffe1a0"))
	_box(_body, Vector3(0, .037, .40), Vector3(.12, .08, .14), Color("#ab642f"))
	_box(_body, Vector3(0, .01, -.31), Vector3(.20, .06, .27), Color("#779bab"))
	for side: float in [-1.0, 1.0]:
		var wing := _append_joint(Vector3(.13 * side, .02, 0))
		_box(wing, Vector3(.25 * side, 0, -.04), Vector3(.50, .056, .27), Color("#ebbf68"))
		_box(wing, Vector3(.54 * side, 0, -.07), Vector3(.16, .05, .21), Color("#fff1bd"))
		_box(_body, Vector3(.093 * side, .14, .369), Vector3(.042, .045, .016), Color("#26343d"))

func _make_basalt() -> void:
	_box(_body, Vector3(0, .42, -.08), Vector3(.54, .45, .77), Color("#3b5149"))
	_box(_body, Vector3(0, .45, .41), Vector3(.48, .39, .40), Color("#656c4d"))
	_box(_body, Vector3(0, .33, -.55), Vector3(.26, .15, .37), Color("#4e5b3c"))
	for z: float in [-.31, -.13, .08]:
		_box(_body, Vector3(0, .68, z), Vector3(.18, .14, .15), Color("#777e53"))
	for side: float in [-1.0, 1.0]:
		_box(_body, Vector3(.132 * side, .52, .616), Vector3(.075, .07, .01), Color("#f1c75e"))
		for z: float in [-.30, .23]:
			var leg := _append_joint(Vector3(.29 * side, .33, z))
			_box(leg, Vector3(.045 * side, -.16, .025), Vector3(.19, .30, .17), Color("#2b3934"))
	_indicator = _box(_body, Vector3(0, .89, 0), Vector3(.18, .16, .18), Color("#d89c32"))
	_indicator.hide()
	var warning := StandardMaterial3D.new()
	warning.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	warning.albedo_color = Color("#ffae53")
	_indicator.material_override = warning

func _physics_process(dt: float) -> void:
	if not is_instance_valid(_avatar) or health <= 0.0:
		return
	_phase += dt
	if kind == Kind.GOLDWING:
		_fly(dt)
	else:
		_ground(dt)

func _fly(dt: float) -> void:
	_wander_yaw += .58 * dt
	var target := _home + Vector3(cos(_wander_yaw) * 3.2, 1.2 + sin(_phase * 2.1) * .31, sin(_wander_yaw) * 3.2)
	var away := global_position - (_avatar.global_position + Vector3.UP)
	if away.length_squared() < 4.0:
		target = global_position + Vector3(away.x, .8, away.z).normalized() * 4.0
	var dir := (target - global_position).limit_length(1.0)
	velocity = velocity.move_toward(dir * 2.6, 8.0 * dt)
	move_and_slide()
	if is_on_wall():
		_wander_yaw += dt * 4.4
		_home.y = maxf(_home.y, global_position.y - .55)
	_update_heading(velocity, dt)
	var flap := sin(_phase * 17.0) * .55
	_limbs[0].rotation.z = flap
	_limbs[1].rotation.z = -flap

func _ground(dt: float) -> void:
	var offset := _avatar.global_position - global_position
	var direct := Vector3(offset.x, 0, offset.z)
	var in_view := direct.length_squared() <= DETECTION * DETECTION and absf(offset.y) <= 1.25
	var steer := Vector3.ZERO
	var speed := 1.16
	_timer = maxf(_timer - dt, 0.0)
	match _state:
		Attack.READY:
			if in_view and direct.length_squared() > .001:
				steer = direct.normalized()
				if direct.length_squared() < 2.50 and _can_reach():
					_state = Attack.WINDUP
					_timer = WINDUP_TIME
					_charge_dir = steer
					steer = Vector3.ZERO
					_indicator.show()
				else:
					speed = 2.30
			elif in_view and _can_reach():
				_state = Attack.WINDUP
				_timer = WINDUP_TIME
				_charge_dir = -global_basis.z
				_indicator.show()
			else:
				_wander_yaw += .22 * dt
				var goal := _home + Vector3(sin(_wander_yaw) * 2.1, 0, cos(_wander_yaw) * 2.1)
				var toward := goal - global_position
				steer = Vector3(toward.x, 0, toward.z).limit_length()
		Attack.WINDUP:
			_indicator.position.y = .90 + sin(_phase * 18.0) * .06
			_update_heading(_charge_dir, dt)
			if _timer <= 0.0:
				_state = Attack.LUNGE
				_timer = LUNGE_TIME
				_did_hit = false
				_indicator.hide()
		Attack.LUNGE:
			steer = _charge_dir
			speed = 5.2
			if not _did_hit and direct.length_squared() <= 1.0 and absf(offset.y) <= .95 and _can_reach():
				_did_hit = true
				avatar_damaged.emit(DAMAGE, global_position, LABELS[kind])
			if _timer <= 0.0:
				_state = Attack.RECOVER
				_timer = RECOVERY_TIME
		Attack.RECOVER:
			if _timer <= 0.0:
				_state = Attack.READY
	velocity.x = move_toward(velocity.x, steer.x * speed, dt * 15.0)
	velocity.z = move_toward(velocity.z, steer.z * speed, dt * 15.0)
	velocity.y = -.25 if is_on_floor() else maxf(velocity.y - 18.0 * dt, -20.0)
	move_and_slide()
	if is_on_wall() and _state == Attack.LUNGE:
		_state = Attack.RECOVER
		_timer = RECOVERY_TIME
	elif is_on_wall() and not in_view:
		_wander_yaw += 1.15
	var moving := get_real_velocity()
	_update_heading(moving, dt)
	var step := sin(_phase * 9.0) * .38 * clampf(Vector2(moving.x, moving.z).length() / 2.4, 0, 1)
	for i in _limbs.size():
		_limbs[i].rotation.x = step * (1 if i in [0, 3] else -1)

func _update_heading(direction: Vector3, dt: float) -> void:
	if Vector2(direction.x, direction.z).length_squared() > .012:
		_body.rotation.y = lerp_angle(_body.rotation.y, atan2(direction.x, direction.z), 1.0 - exp(-11.0 * dt))

func _can_reach() -> bool:
	var from := global_position + Vector3.UP * .42
	var to := _avatar.global_position + Vector3.UP * .88
	if from.distance_squared_to(to) < .002:
		return true
	var ray := PhysicsRayQueryParameters3D.create(from, to, 1, [get_rid(), _avatar.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func damage(amount: float) -> bool:
	if kind != Kind.BASALT or amount <= 0.0 or health <= 0.0:
		return false
	health = maxf(0.0, health - amount)
	if health <= 0.0:
		collision_layer = 0
		defeated.emit(LABELS[kind], global_position)
		queue_free()
	return true
