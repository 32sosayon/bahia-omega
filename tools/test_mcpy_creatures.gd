extends SceneTree
const Creature := preload("res://scripts/mcpy_creature.gd")
const Population := preload("res://scripts/mcpy_mob_population.gd")
var checks := 0
var failures := 0
var hits := 0
var amount_taken := 0.0
var defeats := 0

class FlatTerrain extends VoxelWorld:
	func _ready() -> void:
		set_physics_process(false)
	func is_ready_at(_p: Vector3) -> bool:
		return true
	func get_block(p: Vector3i) -> int:
		return Blocks.STONE if p.y == 2 else Blocks.AIR

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, detail: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(detail)

func _solid(parent: Node, at: Vector3, dimensions: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var hitbox := CollisionShape3D.new()
	var box := BoxShape3D.new()
	body.position = at
	box.size = dimensions
	hitbox.shape = box
	body.add_child(hitbox)
	parent.add_child(body)
	return body

func _run() -> void:
	var level := Node3D.new()
	root.add_child(level)
	_solid(level, Vector3(0, 2, 0), Vector3(200, 2, 200))
	var avatar := CharacterBody3D.new()
	avatar.position = Vector3(5, 3.02, 5)
	level.add_child(avatar)
	var terrain := FlatTerrain.new()
	level.add_child(terrain)
	var pop := Population.new()
	pop.setup(terrain, avatar)
	level.add_child(pop)
	pop._rng.seed = 60533
	pop.set_active(true)
	for i: int in 36:
		pop._physics_process(.56)
	_check(pop.creature_count() == 4, "Aparecen cuatro criaturas como máximo")
	var counts := [0, 0]
	for actor in pop._creatures:
		counts[actor.kind] += 1
	_check(counts == [2, 2], "Hay dos especies")
	pop.queue_free()
	await process_frame

	var hostile := Creature.new()
	hostile.configure(Creature.Kind.BASALT, avatar, avatar.position + Vector3(0, 0, 1), 4)
	level.add_child(hostile)
	hostile.set_physics_process(false)
	hostile.avatar_damaged.connect(func(value: float, _at: Vector3, label: String) -> void:
		hits += 1
		amount_taken += value
		_check(label == "Sierpe de basalto", "El HUD recibe el origen"))
	hostile.defeated.connect(func(_label: String, _at: Vector3) -> void: defeats += 1)
	var bird := Creature.new()
	bird.configure(Creature.Kind.GOLDWING, avatar, Vector3(5, 5, 9), 3)
	level.add_child(bird)
	bird.avatar_damaged.connect(func(_value: float, _at: Vector3, _label: String) -> void: push_error("El ave no debe atacar"))
	var wall := _solid(level, Vector3(5, 4, 5.5), Vector3(3, 2.1, .18))
	await physics_frame
	hostile._physics_process(.016)
	_check(hostile._state != Creature.Attack.WINDUP and hits == 0, "No prepara ataques a través de muros")
	wall.queue_free()
	await physics_frame
	await physics_frame
	hostile.position = avatar.position + Vector3(0, 0, .84)
	hostile.velocity = Vector3.ZERO
	hostile._physics_process(.016)
	_check(hostile._state == Creature.Attack.WINDUP and hostile._indicator.visible and hits == 0, "Advierte antes de causar daño")
	hostile._physics_process(.30)
	_check(hits == 0, "El aviso deja tiempo para esquivar")
	hostile._physics_process(.30)
	for i in 5:
		hostile._physics_process(.016)
	_check(hits == 1 and is_equal_approx(amount_taken, 14.0), "Un ataque a contacto causa un solo impacto")
	hostile._physics_process(.35)
	hostile._physics_process(.25)
	_check(hits == 1 and hostile._state == Creature.Attack.RECOVER, "Respeta recuperación")
	_check(hostile.damage(100) and defeats == 1 and hostile.is_queued_for_deletion(), "La criatura hostil acepta golpes y puede morir")
	var before := bird.position
	for i in 26:
		await physics_frame
	_check(bird.position.distance_to(before) > .4 and bird.kind == Creature.Kind.GOLDWING and not bird.damage(100), "El ave vuela y no forma parte del combate")
	level.queue_free()
	await process_frame
	print("MCPY_CREATURES_OK=", failures == 0, " checks=", checks)
	quit(1 if failures else 0)
