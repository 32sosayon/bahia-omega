extends SceneTree
const Inventory := preload("res://scripts/kit/voxel_inventory.gd")
const Yard := preload("res://scripts/kit/city_voxel_yard.gd")
const O := Blocks.MCPY_OFFSET

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var g: Node = load("res://main.tscn").instantiate()
	root.add_child(g)
	for i in 420:
		if g._started and g.player.is_on_floor():
			break
		await physics_frame
	if not g._started or not g.world.is_sa:
		printerr("CROSS_CITY requires the installed original map.")
		quit(1)
		return
	var p: Player = g.player
	var y: Node3D = g.city_yard
	var cell: Vector3i = y._origin + Vector3i(0,1,0)
	var state_start: bool = y.id_at(cell) == O+17 and y._nodes.size() >= 12
	var key := InputEventKey.new()
	key.pressed = true
	key.ctrl_pressed = true
	key.physical_keycode = KEY_K
	if not p.is_voxel_avatar():
		p._unhandled_input(key)
	var switch := p.is_voxel_avatar() and p.slot == 8
	p.set_physics_process(false)
	var center := Vector3(cell) + Vector3.ONE * 0.5
	p.global_position = center + Vector3(-3,-1,0)
	p.cam.global_position = center + Vector3(-3,0.1,0)
	p.cam.look_at(center)
	await physics_frame
	await physics_frame
	var hit: bool = p._target_block(false) == cell
	var before := Inventory.count(O+17)
	p._use()
	var progress: bool = y.id_at(cell) == O+17 and not p._mining_status.is_empty()
	p._use()
	var mined: bool = y.id_at(cell) == Blocks.AIR and Inventory.count(O+17) == before + 1
	var cfg := ConfigFile.new()
	var saved: bool = cfg.load(Yard.PATH) == OK and "1" in cfg.get_value("yard","harvested",[])
	var craft := InputEventKey.new()
	craft.pressed = true
	craft.shift_pressed = true
	craft.physical_keycode = KEY_1
	var planks := Inventory.count(O+5)
	p._unhandled_input(craft)
	var crafted: bool = Inventory.count(O+5) == planks + 4 and Inventory.count(O+17) == before
	# Build against side of the remaining trunk with the real viewport aim.
	var base := cell + Vector3i.DOWN
	var out := base + Vector3i(-1,0,0)
	var ground_target := center - Vector3.UP
	p.global_position = ground_target + Vector3(-3.0,-0.3,0)
	p.cam.global_position = ground_target + Vector3(-3.0,0.0,0)
	p.cam.look_at(ground_target)
	await physics_frame
	await physics_frame
	var target_valid: bool = p._target_block(true) == out
	p._place()
	var placed: bool = g.world.get_block(out) == O+5 and Inventory.count(O+5) == planks+3
	var same_world: bool = not paused and not g.mcpy_realm.inside and g.world.is_sa
	var gate: Vector3 = y._gate_position
	p.global_position = gate + Vector3.RIGHT
	var gateway: bool = gate.is_finite() and y.try_portal(g) and paused and g.mcpy_realm.inside
	if gateway:
		g.mcpy_realm.leave()
	var okay: bool = state_start and switch and hit and progress and mined and saved and crafted and target_valid and placed and same_world and gateway
	print("CROSS_CITY_OK=",okay," map=",g.world.zone_name(p.global_position)," sources=",state_start," ctrl_k=",switch," ray=",hit," timed=",progress," harvest=",mined," persists=",saved," craft=",crafted," placed=",placed," same_scene=",same_world," gateway=",gateway)
	quit(0 if okay else 1)
