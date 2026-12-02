extends SceneTree
## godot --headless --path . --script tools/boss_test.gd

class ProbePlayer extends Player:
	func _ready() -> void:
		set_process(false)
		set_physics_process(false)
		set_process_unhandled_input(false)

class ProbeGame extends Node3D:
	var player: Player
	var life: Node
	var cash := 0
	var ground := 0.0
	func toast(_text: String) -> void:
		pass
	func on_player_died() -> void:
		pass
	func _ground_at(_x: float, _z: float) -> float:
		return ground

var _failures: Array[String] = []

func _initialize() -> void:
	call_deferred("_run")

func _expect(ok: bool, message: String) -> void:
	if not ok:
		_failures.append(message)
		push_error(message)

func _run() -> void:
	seed(166)
	var scene := ProbeGame.new()
	root.add_child(scene)
	var p := ProbePlayer.new()
	scene.add_child(p)
	p.enabled = true
	p.armor = 0.0
	scene.player = p
	for variant: bool in [false, true]:
		var boss := BossDragon.new()
		scene.add_child(boss)
		boss.setup(scene, variant)
		boss.set_process(false)
		var label := "Espectro" if variant else "Dragón"
		p.health = 100.0
		var cash_before := scene.cash
		for _i in 135:
			boss._process(0.05)
		_expect(boss.shots >= 2 and boss.impacts >= 1, label + " no produce impactos")
		_expect(p.health < 100.0 and p.health > 0.0, label + " no reduce la salud de forma gradual")
		boss.damage(500)
		boss.damage(500)
		_expect(boss.done and boss.balls.is_empty(), label + " no limpia sus proyectiles")
		_expect(scene.cash - cash_before == (650 if variant else 800), label + " premio incorrecto o duplicado")
		print(label, ": ", boss.shots, " proyectiles, ", boss.impacts, " impactos, salud ", p.health)
		await process_frame

	# A shot that crosses unloaded terrain must expire instead of staying in the map.
	scene.ground = -999.0
	p.health = 100.0
	var boss := BossDragon.new()
	scene.add_child(boss)
	boss.setup(scene)
	boss.set_process(false)
	boss._shoot(Vector3(0, 0, 120))
	_expect(boss.balls.size() == 1, "No se generó el proyectil de prueba")
	boss._update_balls(3.0)
	_expect(boss.balls.is_empty(), "Un proyectil sin suelo no expiró")
	var cash_before := scene.cash
	p.dead = true
	boss._process(0.05)
	_expect(boss.done and scene.cash == cash_before, "Se premió al jugador tras morir")
	await process_frame
	p.dead = false
	scene.ground = 0.0
	var life := LifeSystems.new()
	life.game = scene
	scene.add_child(life)
	life.set_process(false)
	life.set_process_unhandled_input(false)
	life._add_marker(Vector3.ZERO, "store", "Almacén  [B]", Color.GREEN)
	var marker: Node3D = life._markers[0]["node"]
	_expect(marker.find_children("*", "OmniLight3D", true, false).is_empty(), "El local vuelve a iluminar el barrio")
	for mesh: MeshInstance3D in marker.find_children("*", "MeshInstance3D", false, false):
		var mat := mesh.mesh.surface_get_material(0) as StandardMaterial3D
		_expect(mat == null or not mat.emission_enabled, "El local tiene un material neón")
	var label := marker.find_children("*", "Label3D", true, false)[0] as Label3D
	_expect(label.text == "Almacén" and not label.no_depth_test and label.visibility_range_end == 28.0, "El letrero no es discreto")
	life._add_portal(Vector3.ZERO)
	var portal: Node3D = life._portals[0]["node"]
	_expect(portal.find_children("*", "OmniLight3D", true, false).is_empty(), "El portal vuelve a iluminar el barrio")
	life._add_ore(Vector3.ZERO)
	_expect(life._ores.size() == 1, "No se pudo colocar un mineral visible")
	life.summon_dragon()
	var active := life._dragon as BossDragon
	_expect(is_instance_valid(active) and active.is_in_group("voxel_boss"), "Invocación pública del dragón o su grupo de colisión no funciona")
	life.summon_wither()
	_expect(not is_instance_valid(life._wither), "Dos jefes coexistieron durante un encuentro")
	if is_instance_valid(active):
		active.damage(500)
	await process_frame
	life.summon_wither()
	active = life._wither as BossDragon
	_expect(is_instance_valid(active) and active.wither, "No se pudo invocar Espectro tras limpiar el dragón")
	if is_instance_valid(active):
		active.damage(500)
	scene.queue_free()
	await process_frame
	if _failures.is_empty():
		print("PASS: dragón, espectro, daño real, premio único y limpieza.")
	quit(0 if _failures.is_empty() else 1)
