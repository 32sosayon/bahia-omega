extends SceneTree
const Inventory := preload("res://scripts/kit/voxel_inventory.gd")
const O := Blocks.MCPY_OFFSET

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var city: Node = load("res://main.tscn").instantiate()
	root.add_child(city)
	for i in 360:
		if city._started:
			break
		await physics_frame
	if not city._started:
		printerr("No inició ciudad")
		quit(1)
		return
	var realm: Node = city.mcpy_realm
	realm.enter()
	for i in 400:
		if realm._spawned:
			break
		await physics_frame
	if not realm._spawned:
		printerr("No inició MCPY")
		quit(1)
		return
	var w: VoxelWorld = realm._world
	var cell := Vector3i(realm._spawn_cell.x + 2, 43, realm._spawn_cell.y + 2)
	var old: int = w.get_block(cell)
	var old_above: int = w.get_block(cell + Vector3i.UP)
	w.set_block(cell, O + 17)
	w.set_block(cell + Vector3i.UP, Blocks.AIR)
	realm._target_hit = {"block": cell, "normal": Vector3.UP}
	var logs := Inventory.count(O + 17)
	var planks := Inventory.count(O + 5)
	realm._edit(false)
	var harvested := Inventory.count(O + 17) == logs + 1 and w.get_block(cell) == Blocks.AIR
	realm._craft(0)
	var crafted: bool = Inventory.count(O + 17) == logs and Inventory.count(O + 5) == planks + 4 and realm._palette[realm._selection] == O + 5
	var sand := Inventory.count(O + 12)
	var glass := Inventory.count(O + 20)
	var refused := Inventory.craft(3) == Blocks.AIR and Inventory.count(O + 12) == sand and Inventory.count(O + 20) == glass
	w.set_block(cell, O + 1)
	realm._edit(true)
	var placed := w.get_block(cell + Vector3i.UP) == O + 5 and Inventory.count(O + 5) == planks + 3
	w.set_block(cell, old)
	w.set_block(cell + Vector3i.UP, old_above)
	realm._on_creature_damage(14.0, realm._avatar.position + Vector3.RIGHT, "Sierpe de basalto")
	realm._on_creature_damage(14.0, realm._avatar.position + Vector3.RIGHT, "Sierpe de basalto")
	var health: bool = realm._realm_hp == 86.0
	realm.leave()
	Inventory._loaded = false
	var persisted := Inventory.count(O + 5) == planks + 3
	var ok := harvested and crafted and refused and placed and health and persisted and not paused
	print("SURVIVAL_OK=", ok, " harvest=",harvested," craft=",crafted," unpaid_refused=",refused," place=",placed," health=",health," saved=",persisted)
	quit(0 if ok else 1)
