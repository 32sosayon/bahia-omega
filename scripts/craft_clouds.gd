class_name CraftClouds
extends Node3D
## Nubes de cubos al estilo Craft (fogleman/craft, MIT): rejilla de celdas con ruido, losa de una celda de alto.
## Implementacion propia: una sola malla (caras fusionadas), sin colision, que se desplaza con el viento y sigue al jugador.

const CELL := 14.0          # tamano de celda (m)
const HEIGHT := 7.0         # grosor de la nube (m)
const RADIUS := 17          # celdas alrededor del jugador
const Y := 150.0
const WIND := Vector2(1.6, 0.5)   # m/s

var noise := FastNoiseLite.new()
var mi := MeshInstance3D.new()
var mat := StandardMaterial3D.new()
var _drift := Vector2.ZERO
var _built_drift := Vector2.ZERO
var _t_rebuild: float = 0.0
var _last_cell := Vector2i(1 << 20, 1 << 20)
var game: Node = null

func _ready() -> void:
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = 0.045
	noise.fractal_octaves = 2
	noise.seed = 4242
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1, 1, 1, 0.86)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	top_level = true

func _process(delta: float) -> void:
	_drift += WIND * delta
	var pl := get_tree().get_first_node_in_group("player") as Node3D
	if pl == null:
		return
	var cell := Vector2i(floori((pl.global_position.x + _drift.x) / CELL), floori((pl.global_position.z + _drift.y) / CELL))
	_t_rebuild -= delta
	if cell != _last_cell or _t_rebuild <= 0.0:
		_last_cell = cell
		_t_rebuild = 6.0
		_rebuild(pl.global_position)
		_tint()
	# desplazamiento suave entre reconstrucciones (la malla se construyo con la deriva de ese momento)
	mi.position = Vector3(-(_drift.x - _built_drift.x), 0, -(_drift.y - _built_drift.y))

func _tint() -> void:
	var night := false
	if game != null and game.has_method("is_night_or_dusk"):
		night = bool(game.is_night_or_dusk())
	var target := Color(0.33, 0.28, 0.5, 0.8) if night else Color(1.0, 0.96, 0.98, 0.86)
	mat.albedo_color = mat.albedo_color.lerp(target, 0.6)

func _rebuild(center: Vector3) -> void:
	_built_drift = _drift
	var cx: int = floori((center.x + _drift.x) / CELL)
	var cz: int = floori((center.z + _drift.y) / CELL)
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var idx := PackedInt32Array()
	for gx in range(cx - RADIUS, cx + RADIUS + 1):
		for gz in range(cz - RADIUS, cz + RADIUS + 1):
			if noise.get_noise_2d(gx, gz) < 0.18:
				continue
			# posicion mundo de la celda = celda * CELL - deriva (las nubes viajan con el viento)
			var x0: float = float(gx) * CELL - _drift.x
			var z0: float = float(gz) * CELL - _drift.y
			var x1: float = x0 + CELL
			var z1: float = z0 + CELL
			var y0: float = Y
			var y1: float = Y + HEIGHT
			_quad(verts, norms, idx, Vector3(x0, y1, z0), Vector3(x1, y1, z0), Vector3(x1, y1, z1), Vector3(x0, y1, z1), Vector3.UP)
			_quad(verts, norms, idx, Vector3(x0, y0, z1), Vector3(x1, y0, z1), Vector3(x1, y0, z0), Vector3(x0, y0, z0), Vector3.DOWN)
			if noise.get_noise_2d(gx + 1, gz) < 0.18:
				_quad(verts, norms, idx, Vector3(x1, y0, z0), Vector3(x1, y0, z1), Vector3(x1, y1, z1), Vector3(x1, y1, z0), Vector3.RIGHT)
			if noise.get_noise_2d(gx - 1, gz) < 0.18:
				_quad(verts, norms, idx, Vector3(x0, y0, z1), Vector3(x0, y0, z0), Vector3(x0, y1, z0), Vector3(x0, y1, z1), Vector3.LEFT)
			if noise.get_noise_2d(gx, gz + 1) < 0.18:
				_quad(verts, norms, idx, Vector3(x1, y0, z1), Vector3(x0, y0, z1), Vector3(x0, y1, z1), Vector3(x1, y1, z1), Vector3.BACK)
			if noise.get_noise_2d(gx, gz - 1) < 0.18:
				_quad(verts, norms, idx, Vector3(x0, y0, z0), Vector3(x1, y0, z0), Vector3(x1, y1, z0), Vector3(x0, y1, z0), Vector3.FORWARD)
	if verts.is_empty():
		mi.mesh = null
		return
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mi.mesh = am

func _quad(v: PackedVector3Array, n: PackedVector3Array, ix: PackedInt32Array, a: Vector3, b: Vector3, c: Vector3, d: Vector3, nrm: Vector3) -> void:
	var o: int = v.size()
	v.append_array([a, b, c, d])
	n.append_array([nrm, nrm, nrm, nrm])
	ix.append_array([o, o + 1, o + 2, o, o + 2, o + 3])
