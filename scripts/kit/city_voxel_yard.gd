extends Node3D
## Original harvestables over the real city, separate from original terrain and placed-block saves.
const Inventory := preload("res://scripts/kit/voxel_inventory.gd")
const O := Blocks.MCPY_OFFSET
const PATH := "user://bahia_city_crossing_v2.cfg"
const PLANK := O + 5
const OAK := O + 17
const LEAF := O + 18
const ROCK := O + 4
const CAP := O + 2
const SOIL := O + 3
const ORE := O + 15
const PLOT := Vector3i(8, 0, 9)
const REACHABLE := [
	[Vector3i(1,0,8), OAK, 2], [Vector3i(1,1,8), OAK, 2], [Vector3i(2,0,8), OAK, 2],
	[Vector3i(1,0,4), OAK, 2], [Vector3i(2,0,4), OAK, 2], [Vector3i(1,1,4), OAK, 2],
	[Vector3i(6,0,7), ROCK, 3], [Vector3i(7,0,7), ORE, 3], [Vector3i(7,1,7), ROCK, 3],
	[Vector3i(7,0,8), ORE, 3], [Vector3i(8,0,6), ROCK, 3], [Vector3i(8,1,6), ORE, 3],
	[Vector3i(5,0,5), O+12, 1], [Vector3i(5,0,6), O+12, 1]
]
var _nodes: Dictionary = {}
var _spent: PackedStringArray = []
var _checked := false
var _origin := Vector3i.ZERO
var _marker: Label3D
var _batches: Dictionary = {}
var _decor_count := 0
var _built := false
var _gate_position := Vector3.INF

func build(game: Node) -> bool:
	if _checked:
		return _built
	_checked = true
	var origin := _find_plot(game)
	if not origin.is_finite():
		return false
	_origin = Vector3i(origin)
	_built = true
	var cfg := ConfigFile.new()
	if not OS.get_cmdline_user_args().has("--fresh") and cfg.load(PATH) == OK:
		var value: Variant = cfg.get_value("yard", "harvested", PackedStringArray())
		if value is PackedStringArray:
			_spent = value
	_build_village()
	_build_gate(game)
	_marker = _sign("BARRIO DEL CRUCE", Vector3(_origin) + Vector3(4.5, 4.45, 7.7), Color("#efe9d1"), 54)
	_sign("MADERA    •    CONSTRUCCIÓN    •    PIEDRA", Vector3(_origin) + Vector3(4.5, 1.44, 11.0), Color("#f2ffe1"), 34)
	for i in REACHABLE.size():
		var row: Array = REACHABLE[i]
		var at: Vector3i = _origin + row[0]
		if str(i) in _spent or game.world.get_block(at) != Blocks.AIR:
			continue
		var block := Blocks.make_buildable(row[1])
		block.set_meta("block_pos", at)
		block.set_meta("yard_index", i)
		add_child(block)
		block.global_position = Vector3(at) + Vector3.ONE * .5
		_nodes[at] = block
	return true

func _find_plot(game: Node) -> Vector3:
	var candidates: Array = [PLOT] if not game.world.is_sa else [
		Vector3i(-20, 0, -8), Vector3i(8, 0, -12), Vector3i(-12, 0, 11)]
	for p: Vector3i in candidates:
		var floor_y: float = game._ground_at(p.x + 4.5, p.z + 6.5)
		if floor_y < -17:
			continue
		var valid := true
		for off: Vector2 in [Vector2(.4,.4),Vector2(8.5,.4),Vector2(.4,11.5),Vector2(8.5,11.5)]:
			var y: float = game._ground_at(p.x + off.x, p.z + off.y)
			if absf(y - floor_y) > 1.05:
				valid = false
				break
		if valid:
			return Vector3(p.x, roundf(floor_y), p.z)
	return Vector3.INF

func landmark() -> Vector3:
	return Vector3(_origin) + Vector3(4.5, 0.2, 8.1) if _built else Vector3.INF

func decor_count() -> int:
	return _decor_count

func active_tiles() -> int:
	return _nodes.size()

func _sign(line: String, pos: Vector3, tint: Color, size: int) -> Label3D:
	var label := Label3D.new()
	label.text = line
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.pixel_size = 0.0052
	label.font_size = size
	label.modulate = tint
	label.outline_modulate = Color("#262719")
	label.outline_size = 11
	label.visibility_range_end = 58.0
	label.position = pos
	add_child(label)
	return label

func _cell(id: int, x: int, y: int, z: int) -> void:
	_cuboid(id, Vector3(x + .5, y + .5, z + .5), Vector3.ONE)

func _cuboid(id: int, p: Vector3, size: Vector3) -> void:
	if not _batches.has(id):
		_batches[id] = []
	var transform := Transform3D(Basis.from_scale(size), Vector3(_origin) + p)
	_batches[id].append(transform)

func _build_village() -> void:
	# Flat garden pad and inset paver path sit beside the street, not across it.
	_cuboid(SOIL, Vector3(4.5, -.035, 6.0), Vector3(9.0,.14,12.0))
	for z in range(12):
		for x in range(9):
			var is_path := x in [3,4] or (z in [8,9] and x in [2,5])
			var tint := 0.008 if (x + 2 * z) % 3 == 0 else .001
			_cuboid(ROCK if is_path else CAP, Vector3(x+.5,.026+tint,z+.5),Vector3(1.0,.08,1.0))
	# One cabin with real walls, an open doorway, windows and a stepped block roof.
	for x in range(3, 8):
		for z in range(0, 4):
			_cell(ROCK, x, 0, z)
			if x in [3,7] or z in [0,3]:
				for y in range(1, 4):
					if z == 3 and x == 5 and y < 3:
						continue
					var corner := x in [3,7] and z in [0,3]
					_cell(OAK if corner else (O+20 if y == 2 and x in [4,6] else PLANK), x,y,z)
			_cell(OAK, x, 4, z)
		for z in [1,2]:
			_cell(PLANK, x,5,z)
	_cuboid(ROCK, Vector3(5.5, .22, 4.5), Vector3(1.0,.44,1.0))
	_collider(Vector3(5.5,.5,2.0), Vector3(5,1,4))
	_collider(Vector3(3.5,2.0,2.0), Vector3(1,3,4))
	_collider(Vector3(7.5,2.0,2.0), Vector3(1,3,4))
	_collider(Vector3(5.5,2.1,.5), Vector3(4,3.0,1))
	_collider(Vector3(4,2.0,3.5), Vector3(2,3,1))
	_collider(Vector3(7,2.0,3.5), Vector3(2,3,1))
	_collider(Vector3(5.5,3.5,2.0),Vector3(1,1,4))
	_collider(Vector3(5.5,.22,4.5),Vector3(1,.44,1))
	_tree(Vector2i(1, 2), 4)
	_tree(Vector2i(8, 10), 4)
	# Four cube planters and low retaining edges make the pixel garden clear from the road.
	for p: Vector2i in [Vector2i(0,5),Vector2i(0,6),Vector2i(6,10),Vector2i(7,10)]:
		_cell(CAP,p.x,0,p.y)
		_cuboid(LEAF,Vector3(p.x+.5,1.19,p.y+.5), Vector3(.74,.42,.74))
		_collider(Vector3(p.x+.5,.5,p.y+.5), Vector3.ONE)
	for z in [1,2,3]:
		_cell(ROCK, 8, 0, z)
	for id: int in _batches:
		var group: Array = _batches[id]
		var mesh := BoxMesh.new()
		mesh.size = Vector3.ONE
		mesh.material = Blocks._surface(id,0)
		var instances := MultiMesh.new()
		instances.transform_format = MultiMesh.TRANSFORM_3D
		instances.mesh = mesh
		instances.instance_count = group.size()
		for i in group.size():
			instances.set_instance_transform(i,group[i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = instances
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_decor_count += group.size()

func _tree(p: Vector2i, height: int) -> void:
	for y in range(height):
		_cell(OAK,p.x,y,p.y)
	_collider(Vector3(p.x+.5,height*.5,p.y+.5),Vector3(1,height,1))
	for y in range(height - 1, height + 2):
		for x in range(-1,2):
			for z in range(-1,2):
				if (x == 0 and z == 0 and y == height - 1) or (y == height+1 and absi(x)+absi(z)>1):
					continue
				_cell(LEAF,p.x+x,y,p.y+z)

func _collider(p: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = Vector3(_origin) + p
	var hit := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	hit.shape = box
	body.add_child(hit)
	add_child(body)

func _build_gate(game: Node) -> void:
	var x := float(_origin.x) + 4.25
	var z := float(_origin.z) + 13.02
	var ground: float = game._ground_at(x,z)
	if ground < -17.0 or absf(ground - _origin.y) > 1.1:
		return
	_gate_position = Vector3(x, ground, z)
	var frame := StandardMaterial3D.new()
	frame.albedo_color = Color("#524b50")
	frame.roughness = 0.82
	var edge := StandardMaterial3D.new()
	edge.albedo_color = Color("#837c62")
	edge.roughness = 0.87
	var inset := StandardMaterial3D.new()
	inset.albedo_color = Color(0.34,0.42,0.47,0.38)
	inset.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	inset.cull_mode = BaseMaterial3D.CULL_DISABLED
	for level in 4:
		for row in range(-2, 3):
			var pillar: bool = absi(row) == 2
			if not pillar and level != 3:
				continue
			_gate_piece(Vector3(x + row * .68, ground + .34 + level * .68, z), Vector3(.67,.67,.52), edge if level == 0 or (level == 3 and row == 0) else frame)
	_gate_piece(Vector3(x, ground + 1.05, z), Vector3(2.04,2.05,.045), inset)
	var sign := Label3D.new()
	sign.text = "PORTAL AL MUNDO DE BLOQUES · E"
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.font_size = 30
	sign.outline_size = 10
	sign.pixel_size = 0.0048
	sign.visibility_range_end = 26.0
	add_child(sign)
	sign.global_position = _gate_position + Vector3.UP * 3.15

func _gate_piece(at: Vector3, dim: Vector3, mat: Material) -> void:
	var part := MeshInstance3D.new()
	var cube := BoxMesh.new()
	cube.size = dim
	cube.material = mat
	part.mesh = cube
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part)
	part.global_position = at

func try_portal(game: Node) -> bool:
	if not _gate_position.is_finite() or game.player.car != null or game.player.dead:
		return false
	if _gate_position.distance_squared_to(game.player.global_position) > 3.0 * 3.0:
		return false
	game.mcpy_realm.enter()
	return game.mcpy_realm.inside

func id_at(at: Vector3i) -> int:
	if not _nodes.has(at):
		return Blocks.AIR
	var i: int = _nodes[at].get_meta("yard_index")
	return REACHABLE[i][1]

func blows_at(at: Vector3i) -> int:
	if not _nodes.has(at):
		return 0
	var i: int = _nodes[at].get_meta("yard_index")
	return REACHABLE[i][2]

func harvest(at: Vector3i) -> int:
	var id := id_at(at)
	if id == Blocks.AIR or not Inventory.add(id):
		return Blocks.AIR
	var block: CollisionObject3D = _nodes[at]
	var indexed := str(block.get_meta("yard_index"))
	var next := _spent.duplicate()
	next.append(indexed)
	if not OS.get_cmdline_user_args().has("--fresh"):
		var cfg := ConfigFile.new()
		cfg.set_value("yard", "harvested", next)
		if cfg.save(PATH + ".tmp") != OK or DirAccess.rename_absolute(PATH + ".tmp", PATH) != OK:
			Inventory.spend(id)
			return Blocks.AIR
	_spent = next
	block.collision_layer = 0
	block.queue_free()
	_nodes.erase(at)
	return id
