extends SceneTree
## Run after importing Godot: godot --headless --path . --script tools/city_crossing_test.gd -- --fresh
const Inventory = preload("res://scripts/kit/voxel_inventory.gd")

func _initialize() -> void:
	call_deferred("_run")

func require(got: bool, why: String) -> bool:
	if not got:
		printerr("CRUCE FALLO: " + why)
		quit(1)
	return got

func _run() -> void:
	var game = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	for frame in range(150):
		if game._started: break
		await process_frame
	if not require(game._started, "la ciudad debe iniciar"): return
	if OS.get_cmdline_user_args().has("--expect-sa") and not require(game.world.is_sa, "se esperaban los datos de San Andreas"): return
	var yard = game.city_yard
	if not game.world.is_sa and not require(yard._origin == Vector3i(8,0,9), "parcela situada fuera de la avenida"): return
	if not require(yard.landmark().is_finite() and yard.decor_count() >= 220 and yard.active_tiles() >= 10, "barrio visible con bloques editables"): return
	if not require(game.player.is_voxel_avatar() and game.player.slot == 8 and game.player.enabled, "avatar y herramientas activos desde arranque"): return
	if not require(not game.mcpy_realm.inside and game.player.global_position.distance_to(yard.landmark()) < 48.0, "bloques y jugador en la ciudad, sin portal"): return
	await physics_frame
	await physics_frame
	var cell: Vector3i = yard._origin + Vector3i(2, 0, 8)
	var centre := Vector3(cell) + Vector3.ONE * .5
	var ray := PhysicsRayQueryParameters3D.create(centre + Vector3.UP * 3.0, centre - Vector3.UP * .49, 1)
	var hit := (game.get_world_3d() as World3D).direct_space_state.intersect_ray(ray)
	if not require(not hit.is_empty() and hit["collider"].get_meta("block_pos", null) == cell, "bloques minables tienen colisión real"): return
	var wood: int = yard.id_at(cell)
	var count := Inventory.count(wood)
	if not require(game.player._mine_city_yard(cell) and yard.id_at(cell) == wood, "primer golpe conserva tronco"): return
	if not require(game.player._mine_city_yard(cell) and yard.id_at(cell) == Blocks.AIR and Inventory.count(wood) == count + 1, "segundo golpe mina y suma material"): return
	var planks := Blocks.MCPY_OFFSET + 5
	var before := Inventory.count(planks)
	if not require(Inventory.craft(0) == planks and Inventory.count(planks) == before + 4 and Inventory.count(wood) == count, "crafteo consume madera y da cuatro tablones"): return
	var place: Vector3i = yard._origin + Vector3i(4,0,10)
	if not require(game.player._clear_build_space(place), "el sendero permite construir sin superposición"): return
	game.world.set_block(place, planks)
	if not require(game.world.get_block(place) == planks and game.world.break_block(place, Vector3.ZERO, false) == planks and game.world.get_block(place) == Blocks.AIR, "colocación y retirada en el mapa de ciudad"): return
	if not require(yard._gate_position.is_finite(), "portal físicamente en la entrada"): return
	game.player.global_position = yard._gate_position + Vector3.UP * .4
	if not require(yard.try_portal(game) and game.mcpy_realm.inside, "portal entra al mundo de bloques"): return
	game.mcpy_realm.leave()
	if not require(not game.mcpy_realm.inside and game.player.global_position.distance_to(yard._gate_position) < 3.0, "salida conserva cruce en la ciudad"): return
	print("CRUCE OK: SA=%s | %d piezas de entorno, %d bloques minables tras extraer; colisión, inventario, fabricación, colocar/retirar y portal ida/vuelta" % [str(game.world.is_sa), yard.decor_count(), yard.active_tiles()])
	game.queue_free()
	await process_frame
	quit(0)
