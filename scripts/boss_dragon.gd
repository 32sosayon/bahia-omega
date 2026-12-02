class_name BossDragon
extends AnimatableBody3D
## Encuentro original: órbita, aviso, embestida, aterrizaje vulnerable y despegue.
## El Espectro conserva su bombardeo en vuelo. Ambos desaparecen al vencer o terminar.
## Modelo de cajas original; la referencia Bedrock solo inspira los estados de vuelo y suelo.

const DragonCycle := preload("res://scripts/kit/dragon_cycle.gd")
const DURATION := 60.0
const FIRE_EVERY := 2.2
const BLAST_R := 8.0

var game: Node
var t := 0.0
var fire_cd := 2.0
var wings: Array[Node3D] = []
var balls: Array[Dictionary] = []
var done := false
var shots := 0
var impacts := 0
var health := 320.0
var wither := false
var _damage_scale := 1.0
var flight := DragonCycle.new()
var dives := 0
var _locked_target := Vector3.ZERO
var _flight_start := Vector3.ZERO
var _perch_point := Vector3.ZERO
var _dive_struck := false
var _warning_ring: MeshInstance3D

func _range() -> float:
	return 6.5 if wither else BLAST_R

func _duration() -> float:
	return 36.0 if wither else DURATION

func _title() -> String:
	return "Espectro" if wither else "Dragón"

func setup(g: Node, spectral := false) -> void:
	game = g
	wither = spectral
	health = 260.0 if wither else 320.0
	collision_layer = 16
	add_to_group("voxel_boss")
	collision_mask = 0
	sync_to_physics = false
	var shape := BoxShape3D.new()
	shape.size = Vector3(5, 3, 3) if wither else Vector3(3.4, 3.0, 9.5)
	var collider := CollisionShape3D.new()
	collider.shape = shape
	add_child(collider)
	if wither:
		_build_wither()
	else:
		_build_dragon()
		_make_warning_ring()
	global_position = _target_pos() + Vector3(20, 14, 0)
	game.toast("%s: derrótalo o resiste %d s" % [_title(), int(_duration())])

func _build_wither() -> void:
	var bone := _mat(Color("#35363e"), 0.0)
	var joints := _mat(Color("#686574"), 0.0)
	var eye := _mat(Color("#d1c8ab"), 0.25)
	_box(Vector3(3.7, 0.47, 0.65), Vector3(0, 0.9, 0), bone)
	_box(Vector3(0.62, 2.4, 0.65), Vector3(0, -0.08, 0), joints)
	for i in range(4):
		_box(Vector3(1.65 - 0.24 * i, 0.14, 0.70), Vector3(0, 0.56 - 0.42 * i, 0), bone)
	for i in [-1, 0, 1]:
		var head := Node3D.new()
		head.position = Vector3(i * 1.75, 1.16 if i != 0 else 1.63, 0)
		add_child(head)
		_box(Vector3(0.94, 0.92, 0.92), Vector3.ZERO, bone, head)
		for offset in [-0.23, 0.23]:
			_box(Vector3(0.19, 0.12, 0.05), Vector3(offset, 0.10, -0.47), eye, head)
		wings.append(head)

func _build_dragon() -> void:
	var skin := _mat(Color("#3b4f3e"), 0.0)
	var belly := _mat(Color("#90887c"), 0.0)
	var eye := _mat(Color("#e29b61"), 0.35)
	_box(Vector3(3, 2.5, 8), Vector3.ZERO, skin)
	_box(Vector3(2.6, 0.5, 7), Vector3(0, -1.2, 0), belly)
	_box(Vector3(2, 2, 2.6), Vector3(0, 1.4, -5.2), skin)
	_box(Vector3(0.5, 0.5, 0.2), Vector3(0.7, 2.0, -6.5), eye)
	_box(Vector3(0.5, 0.5, 0.2), Vector3(-0.7, 2.0, -6.5), eye)
	_box(Vector3(1.4, 1.4, 5), Vector3(0, 0.3, 6), skin)
	_box(Vector3(0.9, 0.9, 4), Vector3(0, 0.1, 10), skin)
	for side: float in [-1.0, 1.0]:
		var wing := Node3D.new()
		wing.position = Vector3(side * 1.5, 1.0, -0.5)
		add_child(wing)
		_box(Vector3(7, 0.3, 4), Vector3(side * 3.5, 0, 0), skin, wing)
		wings.append(wing)

func _make_warning_ring() -> void:
	_warning_ring = MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 3.45
	ring.outer_radius = 3.58
	ring.rings = 24
	ring.ring_segments = 8
	_warning_ring.mesh = ring
	var mark := StandardMaterial3D.new()
	mark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mark.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mark.albedo_color = Color(0.67, 0.44, 0.14, 0.73)
	_warning_ring.material_override = mark
	add_child(_warning_ring)
	_warning_ring.top_level = true
	_warning_ring.hide()

func _ground_spot(point: Vector3) -> Vector3:
	var floor: float = game._ground_at(point.x, point.z)
	return Vector3(point.x, floor if floor > -90.0 else point.y, point.z)

func _begin_dragon_phase(c: Vector3) -> void:
	_flight_start = global_position
	match flight.phase:
		DragonCycle.Phase.WARNING:
			_locked_target = _ground_spot(c)
			_dive_struck = false
			if is_instance_valid(_warning_ring):
				_warning_ring.global_position = _locked_target + Vector3.UP * 0.16
				_warning_ring.show()
			game.toast("El Dragón se prepara para embestir. Sal del círculo.")
		DragonCycle.Phase.DIVE:
			dives += 1
		DragonCycle.Phase.PERCHED:
			if is_instance_valid(_warning_ring):
				_warning_ring.hide()
			var flank := Vector3(_flight_start.x - _locked_target.x, 0.0, _flight_start.z - _locked_target.z)
			if flank.is_zero_approx():
				flank = Vector3.RIGHT
			_perch_point = _ground_spot(_locked_target + flank.normalized() * 8.0) + Vector3.UP * 2.85
			game.toast("El Dragón está posado. ¡Ahora es más vulnerable!")
		DragonCycle.Phase.TAKEOFF:
			game.toast("El Dragón vuelve al aire.")

func _dragon_step(dt: float, c: Vector3, orbit_goal: Vector3) -> void:
	if flight.advance(dt):
		_begin_dragon_phase(c)
	var q := flight.progress()
	match flight.phase:
		DragonCycle.Phase.ORBIT:
			global_position = global_position.lerp(orbit_goal, 1.0 - exp(-1.5 * dt))
		DragonCycle.Phase.WARNING:
			# Build height while the destination is visible; never track the dodge.
			global_position = _flight_start + Vector3.UP * (2.2 * smoothstep(0.0, 1.0, q))
		DragonCycle.Phase.DIVE:
			var dest := _locked_target + Vector3.UP * 2.4
			global_position = _flight_start.lerp(dest, smoothstep(0.0, 1.0, q))
			if q >= 0.68 and not _dive_struck:
				_dive_struck = true
				var offset := _target_pos() - _locked_target
				if Vector2(offset.x, offset.z).length() < 3.6 and absf(offset.y) < 3.4:
					game.player.damage(30.0 * _damage_scale, _locked_target.direction_to(_target_pos()))
				if is_instance_valid(game.life):
					game.life._burst(_locked_target + Vector3.UP * 0.4, Color("#bb8b58"), 14, 4.0, 0.5)
		DragonCycle.Phase.PERCHED:
			global_position = _flight_start.lerp(_perch_point, smoothstep(0.0, 0.26, q))
		DragonCycle.Phase.TAKEOFF:
			global_position = _flight_start.lerp(orbit_goal, smoothstep(0.0, 1.0, q))

func _target_pos() -> Vector3:
	var p: Player = game.player
	return p.car.global_position if p.car != null else p.global_position

func _mat(c: Color, glow: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.7
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = glow
	return m

func _box(size: Vector3, at: Vector3, m: Material, parent: Node3D = null) -> void:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.position = at
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(parent if parent != null else self).add_child(mi)

func _process(dt: float) -> void:
	if done or not is_instance_valid(game) or not is_instance_valid(game.player):
		return
	if game.player.dead:
		_finish(false)
		return
	t += dt
	var c := _target_pos()
	var ang := t * (0.61 if wither else 0.45)
	var orbit := 20.0 if wither else 26.0
	var altitude := 9.0 if wither else 16.0
	var goal := c + Vector3(cos(ang) * orbit, altitude + sin(t * 0.9) * 2.5, sin(ang) * orbit)
	if wither:
		global_position = global_position.lerp(goal, 1.0 - exp(-1.5 * dt))
	else:
		_dragon_step(dt, c, goal)
	var point := _locked_target if not wither and flight.phase in [DragonCycle.Phase.WARNING, DragonCycle.Phase.DIVE] else c
	var aim := Vector3(point.x, global_position.y, point.z)
	if aim.distance_squared_to(global_position) > 0.01:
		look_at(aim, Vector3.UP)
	for i in wings.size():
		if wither:
			wings[i].rotation.y = sin(t * 2.1 + i) * 0.16
		else:
			var amplitude := 0.09 if flight.phase == DragonCycle.Phase.PERCHED else (0.18 if flight.phase == DragonCycle.Phase.DIVE else 0.50)
			wings[i].rotation.z = sin(t * 5.0) * amplitude * (1.0 if i == 0 else -1.0)
	var can_shoot := wither or flight.phase == DragonCycle.Phase.ORBIT
	if can_shoot:
		fire_cd -= dt
	# Reserve the end of the encounter for already-in-flight shots.
	if can_shoot and fire_cd <= 0.0 and t < _duration() - 3.0:
		fire_cd = 1.55 if wither else FIRE_EVERY
		_shoot(c)
	_update_balls(dt)
	if t >= _duration() and not done:
		_finish()

func _shoot(at: Vector3) -> void:
	var m := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.38 if wither else 0.62
	sphere.height = sphere.radius * 2.0
	m.mesh = sphere
	m.material_override = _mat(Color("#686677") if wither else Color("#e99b5e"), 0.48)
	add_child(m)
	m.top_level = true
	m.global_position = to_global(Vector3(0, 1 if wither else 1.35, -1.0 if wither else -6.1))
	var spread := 2.4 if wither else 3.0
	var offset := Vector3(randf_range(-spread, spread), 0.0, randf_range(-spread, spread))
	# Extend the trajectory just below center mass so near misses still reach the ground.
	var target := at + offset - Vector3.UP * 1.2
	var v := (target - m.global_position).normalized() * (31.0 if wither else 38.0)
	balls.append({"node": m, "v": v, "ttl": 2.75})
	shots += 1

func _update_balls(dt: float) -> void:
	for i in range(balls.size() - 1, -1, -1):
		var b: Dictionary = balls[i]
		if not is_instance_valid(b["node"]):
			balls.remove_at(i)
			continue
		var n: MeshInstance3D = b["node"]
		var previous := n.global_position
		var p := previous + (b["v"] as Vector3) * dt
		var remaining: float = b["ttl"] - dt
		var collision := false
		if p.distance_squared_to(previous) > 0.00001:
			var world_hit := get_world_3d().direct_space_state.intersect_ray(
				PhysicsRayQueryParameters3D.create(previous, p, 1))
			if not world_hit.is_empty():
				collision = true
				p = world_hit["position"]
			else:
				var body := _target_pos() + Vector3.UP * 0.85
				var nearest := Geometry3D.get_closest_point_to_segment(body, previous, p)
				collision = nearest.distance_to(body) < 1.22
				if collision:
					p = nearest
		var gy: float = game._ground_at(p.x, p.z)
		if collision or (gy > -100.0 and p.y <= gy + 0.45):
			_explode(p)
			n.queue_free()
			balls.remove_at(i)
		elif remaining <= 0.0 or p.y < -48.0:
			# Unloaded terrain or a disappearing target must not leak projectiles.
			n.queue_free()
			balls.remove_at(i)
		else:
			n.global_position = p
			b["ttl"] = remaining

func _explode(p: Vector3) -> void:
	impacts += 1
	var radius := _range()
	if is_instance_valid(game.life):
		game.life._boom(p, radius, 23.0 if wither else 36.0, false)
		game.life._burst(p + Vector3.UP, Color("#8a8897") if wither else Color("#d79561"), 16, 5.0, 0.65)
	# Position of driver/car can differ; count a single, distance-scaled damage event.
	var player_center := _target_pos() + Vector3.UP * 0.6
	var dist := player_center.distance_to(p)
	if dist < radius:
		var max_dmg := 18.0 if wither else 24.0
		game.player.damage(lerpf(4.0, max_dmg, 1.0 - dist / radius) * _damage_scale, p.direction_to(player_center))
	for mob in get_tree().get_nodes_in_group("mob"):
		var nearby := mob as Node3D
		if is_instance_valid(nearby) and nearby.global_position.distance_to(p) < radius and nearby.has_method("damage"):
			nearby.damage(22.0 if wither else 32.0, (p.direction_to(nearby.global_position) + Vector3.UP * 0.6) * 5.0)
	for car in get_tree().get_nodes_in_group("car"):
		var nearby := car as Node3D
		if is_instance_valid(nearby) and nearby.global_position.distance_to(p) < radius and nearby.has_method("damage"):
			nearby.damage((radius - nearby.global_position.distance_to(p)) * 3.75)

func damage(amount: float, _dir: Vector3 = Vector3.ZERO) -> void:
	if done or amount <= 0.0:
		return
	health = maxf(0.0, health - amount * (1.0 if wither else flight.damage_multiplier()))
	if health <= 0.0:
		_finish(true, true)

func _finish(reward := true, defeated := false) -> void:
	if done:
		return
	done = true
	if is_instance_valid(_warning_ring):
		_warning_ring.hide()
	if reward and is_instance_valid(game) and is_instance_valid(game.player) and not game.player.dead:
		var prize := 650 if wither else 800
		game.cash += prize
		var outcome := "Derrotaste al %s" if defeated else "Sobreviviste al %s"
		game.toast((outcome % _title()) + " · Botín +$%d" % prize)
	for b: Dictionary in balls:
		if is_instance_valid(b["node"]):
			b["node"].queue_free()
	balls.clear()
	queue_free()
