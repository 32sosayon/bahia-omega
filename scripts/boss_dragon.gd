class_name BossDragon
extends Node3D
## Dragon invocable (F4 / menu DRAGON): vuela en circulos sobre el jugador, lanza bolas de fuego que
## EXPLOTAN (destruyen bloques/escombros via world.explode), tiran a los NPC y danan coches.
## Modelo 100% original (cajas). Dura DURATION s y paga premio.

const DURATION := 45.0
const FIRE_EVERY := 2.2
const BLAST_R := 8.0

var game: Node
var t := 0.0
var fire_cd := 2.0
var wings: Array[Node3D] = []
var balls: Array[Dictionary] = []
var done := false
var shots := 0

func setup(g: Node) -> void:
	game = g
	var skin := _mat(Color("#1f7a2a"), 0.0)
	var belly := _mat(Color("#d8c060"), 0.0)
	var eye := _mat(Color("#ff2020"), 2.5)
	_box(Vector3(3, 2.5, 8), Vector3.ZERO, skin)
	_box(Vector3(2.6, 0.5, 7), Vector3(0, -1.2, 0), belly)
	_box(Vector3(2, 2, 2.6), Vector3(0, 1.4, -5.2), skin)
	_box(Vector3(0.5, 0.5, 0.2), Vector3(0.7, 2.0, -6.5), eye)
	_box(Vector3(0.5, 0.5, 0.2), Vector3(-0.7, 2.0, -6.5), eye)
	_box(Vector3(1.4, 1.4, 5), Vector3(0, 0.3, 6), skin)
	_box(Vector3(0.9, 0.9, 4), Vector3(0, 0.1, 10), skin)
	for s: float in [-1.0, 1.0]:
		var w := Node3D.new()
		w.position = Vector3(s * 1.5, 1.0, -0.5)
		add_child(w)
		_box(Vector3(7, 0.3, 4), Vector3(s * 3.5, 0, 0), skin, w)
		wings.append(w)
	var light := OmniLight3D.new()
	light.light_color = Color("#ff7a30")
	light.light_energy = 2.0
	light.omni_range = 22.0
	light.position = Vector3(0, 1.4, -6.5)
	add_child(light)
	position = _target_pos() + Vector3(30, 24, 0)
	game.toast("¡EL DRAGON HA LLEGADO! Sobrevive %d s" % int(DURATION))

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
	if done:
		return
	t += dt
	var c := _target_pos()
	var ang := t * 0.45
	var goal := c + Vector3(cos(ang) * 32.0, 24.0 + sin(t * 0.9) * 3.0, sin(ang) * 32.0)
	var prev := position
	position = position.lerp(goal, 1.0 - exp(-1.5 * dt))
	var dir := position - prev
	if dir.length() > 0.001:
		look_at(position + Vector3(dir.x, 0, dir.z) * 10.0, Vector3.UP)
	for i in wings.size():
		wings[i].rotation.z = sin(t * 5.0) * 0.5 * (1.0 if i == 0 else -1.0)
	fire_cd -= dt
	if fire_cd <= 0.0 and t < DURATION - 3.0:
		fire_cd = FIRE_EVERY
		_shoot(c)
	_update_balls(dt)
	if t >= DURATION:
		_finish()

func _shoot(at: Vector3) -> void:
	var m := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.9
	s.height = 1.8
	m.mesh = s
	m.material_override = _mat(Color("#ff6a1a"), 4.0)
	game.add_child(m)
	m.global_position = global_position + (-global_transform.basis.z) * 6.0
	var jitter := Vector3(randf_range(-7.0, 7.0), 0.0, randf_range(-7.0, 7.0))
	var tgt := at + jitter
	var v := (tgt - m.global_position).normalized() * 36.0
	balls.append({"node": m, "v": v})
	shots += 1

func _update_balls(dt: float) -> void:
	for i in range(balls.size() - 1, -1, -1):
		var b: Dictionary = balls[i]
		var n: MeshInstance3D = b["node"]
		n.global_position += (b["v"] as Vector3) * dt
		var p := n.global_position
		var gy: float = game._ground_at(p.x, p.z)
		if p.y <= gy + 0.8:
			_explode(p)
			n.queue_free()
			balls.remove_at(i)

func _explode(p: Vector3) -> void:
	if game.life != null:
		game.life._boom(p, BLAST_R, 45.0)
		game.life._burst(p + Vector3.UP, Color(1.0, 0.5, 0.1), 70, 9.0, 1.0)
	for m in get_tree().get_nodes_in_group("mob"):
		var mb := m as Node3D
		if mb != null and mb.global_position.distance_to(p) < BLAST_R + 4.0 and mb.has_method("damage"):
			mb.damage(40.0, ((mb.global_position - p).normalized() + Vector3.UP * 0.6) * 9.0)
	for c in get_tree().get_nodes_in_group("car"):
		var cb := c as Node3D
		if cb != null and cb.global_position.distance_to(p) < BLAST_R and cb.has_method("damage"):
			cb.damage((BLAST_R - cb.global_position.distance_to(p)) * 9.0)
			if cb is RigidBody3D:
				(cb as RigidBody3D).apply_central_impulse(((cb.global_position - p).normalized() + Vector3.UP * 0.7) * (cb as RigidBody3D).mass * 5.0)

func _finish() -> void:
	done = true
	game.cash += 800
	game.toast("El dragon se fue. Botin +$800")
	for b: Dictionary in balls:
		(b["node"] as Node).queue_free()
	balls.clear()
	queue_free()
