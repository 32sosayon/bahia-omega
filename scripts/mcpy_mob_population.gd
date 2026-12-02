class_name McpyMobPopulation
extends Node3D
## Bounded population for the MCPY realm. Neutral characters use procedural
## original pixel art and do not depend on downloaded skins or the city AI.

const MAX_WALKERS := 7
const MAX_CREATURES := 4
const Creature := preload("res://scripts/mcpy_creature.gd")

signal avatar_damaged(amount: float, attacker_position: Vector3, label: String)
signal creature_defeated(label: String, at: Vector3)
const SPAWN_RADIUS := 14.0
const DESPAWN_RADIUS := 41.0
const ROLE_NAMES := ["Guía", "Minera", "Guardabosques"]
const TUNICS := ["#427e8d", "#86564d", "#557045", "#6f6589", "#a48550", "#556f59"]
const PANTS := ["#495566", "#443b38", "#424936", "#5c526b", "#61503c", "#39464d"]
const SKIN := ["#dcae8d", "#a97653", "#543c32", "#be9379", "#8d604c", "#e1bb9a"]
const HAIR := ["#43362d", "#262423", "#5c4534", "#3c2d25", "#665947", "#585055"]

static var _materials: Dictionary = {}
var _terrain: VoxelWorld
var _avatar: CharacterBody3D
var _walkers: Array[Walker] = []
var _creatures: Array[Creature] = []
var _rng := RandomNumberGenerator.new()
var _active: bool = false
var _spawn_wait: float = 0.0
var _serial: int = 0
var _creature_serial: int = 0

func setup(terrain: VoxelWorld, avatar: CharacterBody3D) -> void:
	_terrain = terrain
	_avatar = avatar
	_rng.randomize()

func set_active(enabled: bool) -> void:
	_active = enabled
	set_physics_process(enabled)
	if enabled:
		_spawn_wait = 0.0
	for w in _walkers:
		if is_instance_valid(w):
			w.set_physics_process(enabled)
	for creature in _creatures:
		if is_instance_valid(creature):
			creature.set_physics_process(enabled)

func population_count() -> int:
	return _walkers.size()

func creature_count() -> int:
	return _creatures.size()

func friendly_near() -> String:
	if not is_instance_valid(_avatar):
		return ""
	for creature in _creatures:
		if is_instance_valid(creature) and creature.kind == Creature.Kind.GOLDWING and creature.global_position.distance_squared_to(_avatar.global_position + Vector3.UP) < 16.0:
			return "Alita dorada: no te atacará. Si te acercas mucho, se aleja volando."
	return ""

func _ready() -> void:
	set_physics_process(_active)

func _physics_process(dt: float) -> void:
	if not _active or not is_instance_valid(_terrain) or not is_instance_valid(_avatar):
		return
	_spawn_wait -= dt
	if _spawn_wait > 0.0:
		return
	_spawn_wait = 0.55
	_update_creatures()
	for i in range(_walkers.size() - 1, -1, -1):
		var w := _walkers[i]
		if not is_instance_valid(w):
			_walkers.remove_at(i)
		elif w.global_position.distance_squared_to(_avatar.global_position) > DESPAWN_RADIUS * DESPAWN_RADIUS or w.position.y < -3:
			_walkers.remove_at(i)
			w.queue_free()
	if _walkers.size() >= MAX_WALKERS:
		return
	for trial in 7:
		# The first actor appears in front of the camera; later ones populate
		# adjoining paths without spawning on top of the player.
		var yaw := _rng.randf_range(-0.62, 0.62) if _walkers.is_empty() and trial < 4 else _rng.randf_range(-PI, PI)
		var dir := (-_avatar.global_basis.z).rotated(Vector3.UP, yaw)
		var at := _avatar.global_position + dir * _rng.randf_range(4.5, SPAWN_RADIUS)
		if not _terrain.is_ready_at(at):
			continue
		var floor := surface_near(_terrain, at, 5, 4)
		if floor == Vector3.INF or not _unoccupied(floor):
			continue
		var walker := Walker.new()
		walker.configure(_terrain, _avatar, _serial % ROLE_NAMES.size(), floor, _serial % TUNICS.size())
		_serial += 1
		add_child(walker)
		_walkers.append(walker)
		break

func _unoccupied(at: Vector3) -> bool:
	for w in _walkers:
		if is_instance_valid(w) and w.global_position.distance_squared_to(at) < 6.25:
			return false
	for creature in _creatures:
		if is_instance_valid(creature) and creature.global_position.distance_squared_to(at) < 6.25:
			return false
	return true

func _update_creatures() -> void:
	for i in range(_creatures.size() - 1, -1, -1):
		var actor := _creatures[i]
		if not is_instance_valid(actor) or actor.is_queued_for_deletion():
			_creatures.remove_at(i)
		elif actor.global_position.distance_squared_to(_avatar.global_position) > DESPAWN_RADIUS * DESPAWN_RADIUS or actor.position.y < -3.0:
			_creatures.remove_at(i)
			actor.queue_free()
	if _creatures.size() >= MAX_CREATURES:
		return
	var birds := 0
	for actor in _creatures:
		if actor.kind == Creature.Kind.GOLDWING:
			birds += 1
	var kind := Creature.Kind.GOLDWING if birds * 2 <= _creatures.size() else Creature.Kind.BASALT
	for trial in 6:
		var yaw := _rng.randf_range(-0.86, 0.86) if trial < 3 and _creatures.size() < 2 else _rng.randf_range(-PI, PI)
		var offset := (-_avatar.global_basis.z).rotated(Vector3.UP, yaw) * _rng.randf_range(7.5, SPAWN_RADIUS)
		var p := _avatar.global_position + offset
		if not _terrain.is_ready_at(p):
			continue
		var floor := surface_near(_terrain, p, 5, 3)
		if floor == Vector3.INF or not _unoccupied(floor):
			continue
		if kind == Creature.Kind.GOLDWING:
			floor.y += 1.45
			if _terrain.get_block(Vector3i(floor.floor()) + Vector3i.UP) != Blocks.AIR:
				continue
		var actor := Creature.new()
		actor.configure(kind, _avatar, floor, _creature_serial)
		actor.avatar_damaged.connect(_emit_damage)
		actor.defeated.connect(_emit_defeat)
		_creature_serial += 1
		add_child(actor)
		_creatures.append(actor)
		return

func _emit_damage(amount: float, attacker_position: Vector3, label: String) -> void:
	avatar_damaged.emit(amount, attacker_position, label)

func _emit_defeat(label: String, at: Vector3) -> void:
	creature_defeated.emit(label, at)

static func surface_near(terrain: VoxelWorld, at: Vector3, below: int, above: int) -> Vector3:
	var x := floori(at.x)
	var z := floori(at.z)
	var base := floori(at.y)
	for y in range(mini(WorldGen.H - 3, base + above), maxi(0, base - below) - 1, -1):
		var id := terrain.get_block(Vector3i(x, y, z))
		var shape := Blocks.shape_name(id)
		# Favor stone and full-height cubes instead of fences or half-blocks.
		if not Blocks.valid(id) or id == Blocks.AIR or Blocks.fragile(id) or shape in Blocks.NON_SOLID or shape not in ["cube", "full", ""]:
			continue
		if terrain.get_block(Vector3i(x, y + 1, z)) != Blocks.AIR or terrain.get_block(Vector3i(x, y + 2, z)) != Blocks.AIR:
			continue
		return Vector3(x + 0.5, y + 1.02, z + 0.5)
	return Vector3.INF

static func material(part: String, look: int) -> StandardMaterial3D:
	var key := "%s:%d" % [part, look]
	if _materials.has(key):
		return _materials[key]
	var color := Color(SKIN[look])
	match part:
		"shirt": color = Color(TUNICS[look])
		"pants": color = Color(PANTS[look])
		"hair": color = Color(HAIR[look])
		"pack": color = Color("#71624c")
	var image := Image.create_empty(16, 16, false, Image.FORMAT_RGBA8)
	for y in 16:
		for x in 16:
			var v: int = posmod(x * 11 + y * 7 + x * y * 5 + look * 3, 19)
			var c := color.darkened(0.14) if v < 5 else (color.lightened(0.10) if v > 15 else color)
			if part == "shirt" and (y == 2 or (x > 10 and x < 14 and y > 6 and y < 10)):
				c = c.darkened(0.24)
			if part == "pants" and y < 3:
				c = c.darkened(0.30)
			if part == "face":
				if y < 3 + look % 2 or (x < 2 and y < 6 and look % 2 == 0):
					c = Color(HAIR[look])
				elif y in [7, 8] and x in [3, 4, 11, 12]:
					c = Color("#e7e1d7") if (x == 3 or x == 12) and y == 7 else Color("#33313a")
				elif y == 11 and x > 5 and x < 10:
					c = color.darkened(0.38)
			image.set_pixel(x, y, c)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(image)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.roughness = 0.95
	_materials[key] = mat
	return mat

class Walker extends CharacterBody3D:
	var _terrain: VoxelWorld
	var _focus: CharacterBody3D
	var _look: int
	var role: int
	var _body: Node3D
	var _head: Node3D
	var _arms: Array[Node3D] = []
	var _legs: Array[Node3D] = []
	var _target := Vector3.ZERO
	var _steer_t := 0.0
	var _phase := 0.0
	var _home: Vector3
	var _rng := RandomNumberGenerator.new()

	func configure(terrain: VoxelWorld, focus: CharacterBody3D, job: int, at: Vector3, look_index: int) -> void:
		_terrain = terrain
		_focus = focus
		role = job
		_look = look_index
		position = at
		_home = at
		_target = at
		_rng.randomize()

	func _ready() -> void:
		name = ROLE_NAMES[role]
		add_to_group("mcpy_npc")
		collision_layer = 16
		collision_mask = 1 | 2
		floor_snap_length = 0.24
		var hull := CollisionShape3D.new()
		var capsule := CapsuleShape3D.new()
		capsule.height = 1.56
		capsule.radius = 0.24
		hull.position.y = 0.78
		hull.shape = capsule
		add_child(hull)
		_body = Node3D.new()
		add_child(_body)
		_box(_body, Vector3(0.38, 0.49, 0.21), Vector3(0, 0.86, 0), "shirt")
		_head = Node3D.new()
		_head.position.y = 1.10
		_body.add_child(_head)
		_box(_head, Vector3(0.36, 0.35, 0.34), Vector3(0, 0.19, 0), "skin")
		_box(_head, Vector3(0.368, 0.071, 0.348), Vector3(0, 0.341, 0), "hair")
		var face := MeshInstance3D.new()
		var face_quad := QuadMesh.new()
		face_quad.size = Vector2(0.343, 0.33)
		face.mesh = face_quad
		face.material_override = McpyMobPopulation.material("face", _look)
		face.position = Vector3(0, 0.19, 0.171)
		face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_head.add_child(face)
		for side in [-1.0, 1.0]:
			var arm := Node3D.new()
			arm.position = Vector3(side * 0.25, 1.075, 0)
			_body.add_child(arm)
			_arms.append(arm)
			_box(arm, Vector3(0.115, 0.32, 0.16), Vector3(0, -0.155, 0), "shirt")
			_box(arm, Vector3(0.113, 0.10, 0.15), Vector3(0, -0.35, 0), "skin")
			var leg := Node3D.new()
			leg.position = Vector3(side * 0.104, 0.61, 0)
			_body.add_child(leg)
			_legs.append(leg)
			_box(leg, Vector3(0.18, 0.59, 0.198), Vector3(0, -0.29, 0.015), "pants")
		if role != 0:
			_box(_body, Vector3(0.24, 0.34, 0.094), Vector3(0, 0.84, -0.14), "pack")
		if role == 1:
			_box(_head, Vector3(0.41, 0.065, 0.39), Vector3(0, 0.365, 0.015), "pack")

	func _box(parent: Node3D, size: Vector3, at: Vector3, part: String) -> void:
		var mesh := BoxMesh.new()
		mesh.size = size
		var visual := MeshInstance3D.new()
		visual.mesh = mesh
		visual.material_override = McpyMobPopulation.material(part, _look)
		visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		visual.position = at
		parent.add_child(visual)

	func _physics_process(dt: float) -> void:
		if not is_instance_valid(_terrain) or not is_instance_valid(_focus):
			return
		_steer_t -= dt
		var flat := _target - global_position
		flat.y = 0.0
		if _steer_t <= 0.0 or (flat.length_squared() < 0.18 and get_real_velocity().length_squared() > 0.08):
			_target = _choose_walk_target()
			flat = _target - global_position
			flat.y = 0.0
		var speed: float = 1.45 + float(role) * 0.16
		var direction := flat.normalized()
		if flat.length_squared() < 0.18:
			direction = Vector3.ZERO
		velocity.x = move_toward(velocity.x, direction.x * speed, 8.5 * dt)
		velocity.z = move_toward(velocity.z, direction.z * speed, 8.5 * dt)
		velocity.y = -0.25 if is_on_floor() else maxf(velocity.y - 17.0 * dt, -20.0)
		move_and_slide()
		if is_on_wall():
			_steer_t = 0.0
		var moving := get_real_velocity()
		moving.y = 0.0
		var swing: float = clampf(moving.length() / 1.45, 0.0, 1.0)
		if swing > 0.05:
			_body.rotation.y = lerp_angle(_body.rotation.y, atan2(moving.x, moving.z), 1.0 - exp(-11.0 * dt))
			_phase += moving.length() * 4.1 * dt
		var stride := sin(_phase) * 0.52 * swing
		_legs[0].rotation.x = stride
		_legs[1].rotation.x = -stride
		_arms[0].rotation.x = -stride * 0.75
		_arms[1].rotation.x = stride * 0.75
		_body.position.y = absf(cos(_phase)) * 0.025 * swing

	func _choose_walk_target() -> Vector3:
		_steer_t = _rng.randf_range(1.15, 2.35)
		for _attempt in 5:
			var angle := _rng.randf_range(-PI, PI)
			var offset := Vector3(sin(angle), 0, cos(angle)) * _rng.randf_range(1.4, 2.8)
			var p := global_position + offset
			if p.distance_squared_to(_home) > 42.0 or p.distance_squared_to(_focus.global_position) < 3.0:
				continue
			var mid := McpyMobPopulation.surface_near(_terrain, (p + global_position) * 0.5, 2, 0)
			var goal := McpyMobPopulation.surface_near(_terrain, p, 2, 0)
			if goal == Vector3.INF or mid == Vector3.INF:
				continue
			if absf(goal.y - global_position.y) > 0.55 or absf(mid.y - global_position.y) > 0.55:
				continue
			return goal
		return global_position
