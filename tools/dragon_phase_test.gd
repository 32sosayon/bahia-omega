extends SceneTree
const Cycle := preload("res://scripts/kit/dragon_cycle.gd")

class ProbePlayer extends Player:
	func _ready() -> void:
		set_process(false)
		set_physics_process(false)
		set_process_unhandled_input(false)

class ProbeGame extends Node3D:
	var player: Player
	var life: Node
	var cash := 0
	var notifications: Array[String] = []
	func toast(message: String) -> void:
		notifications.append(message)
	func on_player_died() -> void:
		pass
	func _ground_at(_x: float, _z: float) -> float:
		return 0.0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var world := ProbeGame.new()
	root.add_child(world)
	var p := ProbePlayer.new()
	world.add_child(p)
	p.enabled = true
	p.armor = 0.0
	world.player = p
	for dodge in [false, true]:
		p.global_position = Vector3.ZERO
		p.health = 100.0
		var boss := BossDragon.new()
		world.add_child(boss)
		boss.setup(world)
		boss.set_process(false)
		boss.fire_cd = INF
		var start_hp := boss.health
		boss.damage(20.0)
		var orbit_damage := start_hp - boss.health
		assert(is_equal_approx(orbit_damage, 14.0))
		for i in 150:
			boss._process(0.05)
			if boss.flight.phase == Cycle.Phase.WARNING:
				break
		assert(boss.flight.phase == Cycle.Phase.WARNING and boss._warning_ring.visible)
		assert(not world.notifications.is_empty())
		var marked := boss._locked_target
		if dodge:
			p.global_position = Vector3(10.0, 0.0, 0.0)
		for i in 52:
			boss._process(0.05)
			if boss.flight.phase == Cycle.Phase.PERCHED:
				break
		assert(boss._locked_target == marked, "La embestida no debería seguir al personaje tras marcar")
		assert(boss.flight.phase == Cycle.Phase.PERCHED and boss.dives == 1)
		assert(not boss._warning_ring.visible)
		assert(is_equal_approx(p.health, 100.0 if dodge else 70.0),
				"Embestida con daño único si no esquivas; ninguno al salir")
		start_hp = boss.health
		boss.damage(20.0)
		assert(is_equal_approx(start_hp - boss.health, 33.0), "Ventana vulnerable en el suelo")
		for i in 110:
			boss._process(0.05)
			if boss.flight.phase == Cycle.Phase.TAKEOFF:
				break
		assert(boss.flight.phase == Cycle.Phase.TAKEOFF)
		for i in 40:
			boss._process(0.05)
			if boss.flight.phase == Cycle.Phase.ORBIT:
				break
		assert(boss.flight.phase == Cycle.Phase.ORBIT and boss.flight.cycle == 1)
		boss.damage(900.0)
		assert(boss.done and boss.balls.is_empty() and not boss._warning_ring.visible)
		await process_frame
	assert(world.cash == 1600)
	print("PASS: órbita, aviso visible, esquiva, daño único, percha vulnerable, despegue y limpieza.")
	world.queue_free()
	await process_frame
	quit()
