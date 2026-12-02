extends SceneTree
## Run with isolated XDG_DATA_HOME; the test writes a small temporary build save.

var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func _run() -> void:
	var path := ProjectSettings.globalize_path(SAMap.PLACED_SAVE)
	if FileAccess.file_exists(path):
		push_error("Use XDG_DATA_HOME temporal para no tocar un guardado existente")
		quit(2)
		return
	var palette := Blocks.build_palette()
	_expect(palette.size() == 84 and palette[0] == 22 and palette[83] == 105, "Rango MCPY completo")
	_expect(Blocks.COLORS.size() == Blocks.NAMES.size() and Blocks.NAMES.size() == Blocks.MASS.size(), "Tablas sincronizadas")
	_expect(Blocks.STONE == 3 and Blocks.NEON_CYAN == 18 and Blocks.METAL == 21, "IDs antiguos sin modificación")
	var map := SAMap.new()
	root.add_child(map)
	for i in palette.size():
		var tile := Vector3i(24 + i * 2, 170, 100)
		map.set_block(tile, palette[i])
		_expect(map.get_block(tile) == palette[i], "Se conserva el ID al colocar: " + str(palette[i]))
		var node: CollisionObject3D = map.placed[tile]
		_expect(node.get_child_count() >= 2 and node.get_meta("block_pos") == tile, "Modelo y colisión/selección")
	map.set_block(Vector3i.ZERO, 250)
	_expect(map.get_block(Vector3i.ZERO) == Blocks.AIR, "El catálogo rechaza un ID inválido")
	var bedrock := Vector3i(36, 170, 100)
	_expect(map.break_block(bedrock, Vector3.ZERO, false) == Blocks.AIR, "Roca madre no removible")
	var flowers := Vector3i(96, 170, 100)
	await physics_frame
	var ray := PhysicsRayQueryParameters3D.create(Vector3(flowers) + Vector3(.5, .45, 2), Vector3(flowers) + Vector3(.5, .45, -1), 1 | Blocks.PICK_LAYER)
	ray.collide_with_areas = true
	var hit := map.get_world_3d().direct_space_state.intersect_ray(ray)
	_expect(hit.get("collider") == map.placed[flowers] and map.placed[flowers] is Area3D, "Flor seleccionable sin bloquear físicos")
	_expect(map.break_block(flowers, Vector3.ZERO, false) == Blocks.MCPY_OFFSET + 37, "Quitar devuelve la variante real")
	_expect(map.get_block(flowers) == Blocks.AIR, "Después de quitar queda aire")
	var slab := Vector3i(110, 170, 100)
	_expect(Blocks.shape_name(map.get_block(slab)) == "slab", "La losa usa un modelo distinto")
	var h: BoxShape3D = map.placed[slab].get_child(1).shape
	_expect(is_equal_approx(h.size.y, 0.5), "Colisión de media altura en losa")
	# The actual Player placement and remove entry points, not just SAMap's data layer.
	var anchor := Vector3i(0, 170, 100)
	var target := anchor + Vector3i(0, 0, 1)
	map.set_block(anchor, Blocks.STONE)
	var player := Player.new()
	player.world = map
	root.add_child(player)
	player.set_physics_process(false)
	player.global_position = Vector3(.5, 170, 105)
	player.cam.global_transform = Transform3D(Basis.IDENTITY, Vector3(.5, 170.5, 104))
	player.slot = 8
	player._choose_block(65, false)
	await physics_frame
	player._place()
	_expect(map.get_block(target) == Blocks.MCPY_OFFSET + 66, "El jugador coloca la variante seleccionada")
	player.cam.global_position.y = 170.051
	player.cam.global_position.x = .23
	await physics_frame
	player._use()
	_expect(map.get_block(target) == Blocks.AIR, "El jugador quita un riel que no bloquea al personaje")
	map.set_block(anchor, Blocks.AIR)
	map.set_block(target, Blocks.AIR)
	player.queue_free()
	map.save_edits()
	map.queue_free()
	await process_frame
	var restored := SAMap.new()
	root.add_child(restored)
	_expect(restored.placed.size() == 83, "Guardado recarga las 83 colocaciones restantes")
	_expect(restored.get_block(slab) == Blocks.MCPY_OFFSET + 44 and restored.get_block(flowers) == Blocks.AIR, "Guardado conserva tipo y retirada")
	var menu := BlockCatalogUI.new()
	root.add_child(menu)
	_expect(menu._buttons.size() == 84, "El menú ofrece las 84 definiciones")
	restored.queue_free()
	menu.queue_free()
	await process_frame
	DirAccess.remove_absolute(path)
	print("MCPY_CATALOG_OK count=%d passed=%s" % [palette.size(), failures == 0])
	quit(1 if failures else 0)
