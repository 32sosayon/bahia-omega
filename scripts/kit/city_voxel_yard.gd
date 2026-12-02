extends Node3D
## Original harvestables over the real city, separate from original terrain and placed-block saves.
const Inventory := preload("res://scripts/kit/voxel_inventory.gd")
const O := Blocks.MCPY_OFFSET
const PATH := "user://bahia_city_yard.cfg"
const HERE := Vector3i(-20, 0, -8)
const LAYOUT := [
	[Vector3i(0,0,0), O+17, 2], [Vector3i(0,1,0), O+17, 2], [Vector3i(0,2,0), O+17, 2],
	[Vector3i(1,0,0), O+17, 2], [Vector3i(1,1,0), O+17, 2],
	[Vector3i(0,0,3), O+1, 3], [Vector3i(1,0,3), O+16, 3], [Vector3i(1,1,3), O+1, 3],
	[Vector3i(0,0,4), O+16, 3], [Vector3i(1,0,4), O+16, 3], [Vector3i(0,1,4), O+1, 3],
	[Vector3i(0,0,6), O+12, 1], [Vector3i(1,0,6), O+12, 1], [Vector3i(1,0,7), O+12, 1],
	[Vector3i(0,0,7), O+12, 1], [Vector3i(0,1,7), O+12, 1]
]
var _nodes: Dictionary = {}
var _spent: PackedStringArray = []
var _checked := false
var _origin := Vector3i.ZERO
var _marker: Label3D
var _gate_position := Vector3.INF

func build(game: Node) -> void:
	if _checked:
		return
	_checked = true
	_origin = HERE if game.world.is_sa else Vector3i(game._spawn_point.floor()) + Vector3i(-6, 0, -6)
	var estimate: float = game._ground_at(_origin.x + 0.5, _origin.z + 0.5)
	if estimate < -18.0:
		return
	_origin.y = roundi(estimate)
	var cfg := ConfigFile.new()
	if not OS.get_cmdline_user_args().has("--fresh") and cfg.load(PATH) == OK:
		var value: Variant = cfg.get_value("yard", "harvested", PackedStringArray())
		if value is PackedStringArray:
			_spent = value
	var marker_pos := Vector3(_origin) + Vector3(.8, 3.45, 2.6)
	_marker = Label3D.new()
	_marker.text = "PATIO DE MATERIALES"
	_marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_marker.pixel_size = 0.0045
	_marker.font_size = 32
	_marker.modulate = Color("#f2edd3")
	_marker.outline_modulate = Color("#303327")
	_marker.outline_size = 8
	_marker.visibility_range_end = 38.0
	add_child(_marker)
	_marker.global_position = marker_pos
	_build_gate(game)
	for i in LAYOUT.size():
		var row: Array = LAYOUT[i]
		var shift: Vector3i = row[0]
		var at := _origin + shift
		if str(i) in _spent or game.world.get_block(at) != Blocks.AIR:
			continue
		var block := Blocks.make_buildable(row[1])
		block.set_meta("block_pos", at)
		block.set_meta("yard_index", i)
		add_child(block)
		block.global_position = Vector3(at) + Vector3.ONE * .5
		_nodes[at] = block

func _build_gate(game: Node) -> void:
	var x := float(_origin.x) + 0.7
	var z := float(_origin.z) + 10.4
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
	return LAYOUT[i][1]

func blows_at(at: Vector3i) -> int:
	if not _nodes.has(at):
		return 0
	var i: int = _nodes[at].get_meta("yard_index")
	return LAYOUT[i][2]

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
