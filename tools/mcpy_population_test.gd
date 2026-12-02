extends SceneTree
## Exercises the population without modifying the player's world or saves.

const Pop := preload("res://scripts/mcpy_mob_population.gd")
var fails := 0

class FlatTerrain extends VoxelWorld:
	func _ready() -> void:
		set_physics_process(false)
	func is_ready_at(_p: Vector3) -> bool:
		return true
	func get_block(p: Vector3i) -> int:
		if p.y == 2:
			return Blocks.AIR if p.x == 70 else Blocks.STONE
		if p.x == 60 and p.y == 4:
			return Blocks.MCPY_PLANKS
		return Blocks.AIR

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var level := Node3D.new()
	root.add_child(level)
	var terrain := FlatTerrain.new()
	level.add_child(terrain)
	var floor_body := StaticBody3D.new()
	var hull := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(180, 2, 180)
	hull.shape = box
	floor_body.position.y = 2.0
	floor_body.add_child(hull)
	level.add_child(floor_body)
	var avatar := CharacterBody3D.new()
	avatar.position = Vector3(5.5, 3.02, 5.5)
	level.add_child(avatar)
	var pop := Pop.new()
	pop.setup(terrain, avatar)
	level.add_child(pop)
	pop._rng.seed = 20261202
	_check(Pop.surface_near(terrain, avatar.position, 2, 0).is_equal_approx(avatar.position), "ubica superficie con espacio suficiente")
	_check(Pop.surface_near(terrain, Vector3(60.5, 3.02, 5.5), 2, 0) == Vector3.INF, "no genera bajo un techo demasiado bajo")
	_check(Pop.surface_near(terrain, Vector3(70.5, 3.02, 5.5), 2, 0) == Vector3.INF, "no genera sobre un vacío")
	pop.set_active(true)
	for _trial in 22:
		pop._physics_process(0.60)
	_check(pop.population_count() == Pop.MAX_WALKERS, "límite de población acotado")
	var seen: Dictionary = {}
	var starting: Array[Vector3] = []
	for w in pop._walkers:
		seen[w.role] = true
		starting.append(w.position)
	_check(seen.size() == 3, "se generan tres roles distintos")
	var img0 := Pop.material("face", 0).albedo_texture.get_image()
	var img1 := Pop.material("face", 1).albedo_texture.get_image()
	_check(img0.get_size() == Vector2i(16, 16) and img0.get_data() != img1.get_data(), "texturas pixeladas originales distinguibles")
	for _frame in 110:
		await physics_frame
	var moved := false
	for i in pop._walkers.size():
		moved = moved or pop._walkers[i].position.distance_to(starting[i]) > 0.25
	_check(moved, "personajes caminan sobre el suelo de prueba")
	pop.set_active(false)
	var frozen: Vector3 = pop._walkers[0].position
	for _frame in 10:
		await physics_frame
	_check(pop._walkers[0].position.is_equal_approx(frozen), "salir pausa la locomoción")
	level.free()
	if fails == 0:
		print("MCPY_POPULATION_OK")
	quit(1 if fails else 0)

func _check(ok: bool, line: String) -> void:
	if ok:
		print("PASS: ", line)
	else:
		fails += 1
		push_error(line)
