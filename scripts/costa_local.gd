extends Node3D
## Distrito original, sin recursos del juego comercial. Datos en mapa_compartido/1.

const MAP := preload("res://mapa_compartido/mapa_compartido.gd")
var district: Dictionary = {}
var spawn := Vector3(4, 1, 26.5)
var _materials: Dictionary = {}
var _boxes := 0

func build() -> int:
	var data := MAP.cargar("res://mapa_compartido/mapa_compartido.json")
	if not data.is_empty():
		district = data["distritos"]["costa_violeta"]
	var s: Array = district.get("spawns", {}).get("jugador", [4, 1, 26.5])
	spawn = Vector3(s[0], s[1], s[2])
	# Solidez bajo el jugador incluso con un archivo de mapa ausente.
	_box(Vector3(-45, -0.55, -3), Vector3(136, 1, 162), Color("#666376"), true)
	_box(Vector3(19, -0.58, -3), Vector3(24, 1, 162), Color("#d6b489"), true)
	_box(Vector3(98, -0.7, -3), Vector3(134, 0.9, 294), Color("#28758d"))
	for r: Dictionary in district.get("calles", []):
		var a: Array = r["a"]
		var b: Array = r["b"]
		var start := Vector2(a[0], a[1])
		var end := Vector2(b[0], b[1])
		var dir := end - start
		var mid := (start + end) * 0.5
		var road := _box(Vector3(mid.x, -0.024, mid.y), Vector3(dir.length(), 0.05, float(r["ancho"])), Color("#323340") if r["tipo"] != "peatonal" else Color("#b2907e"))
		road.rotation.y = -dir.angle()
	for e: Dictionary in district.get("edificios", []):
		var x: float = e["x"]
		var z: float = e["z"]
		var w: float = e["w"]
		var d: float = e["d"]
		var h: float = e["alto"]
		var tint := Color.from_string(str(e["tono"]), Color("#dc9cb5"))
		_box(Vector3(x, h * 0.5, z), Vector3(w, h, d), tint, true)
		_box(Vector3(x, h + 0.45, z), Vector3(w * 0.84, 0.9, d * 0.83), tint.lightened(0.22))
		var glow := Color("#ff59b6") if tint.r > 0.7 else Color("#49dcee")
		_box(Vector3(x + w * 0.5 + 0.10, h - 0.5, z), Vector3(0.18, 0.16, d), glow, false, true)
		for y in range(3, int(h) - 1, 3):
			for z_window in [-0.3, 0.0, 0.3]:
				_box(Vector3(x + w * 0.5 + 0.05, y, z + d * z_window), Vector3(0.1, 1.1, 1.75), Color("#f3d886") if (y + int(z)) % 2 == 0 else Color("#41475e"))
		if e.has("letrero"):
			var label := Label3D.new()
			label.text = str(e["letrero"])
			label.pixel_size = 0.025
			label.font_size = 48
			label.position = Vector3(x + w * 0.5 + 0.16, 3.7, z)
			label.rotation.y = PI * 0.5
			label.modulate = glow
			add_child(label)
	for p: Dictionary in district.get("palmeras", []):
		var pos := Vector3(float(p["x"]), 0.0, float(p["z"]))
		var h: float = p["alto"]
		_box(pos + Vector3.UP * h * 0.5, Vector3(0.37, h, 0.37), Color("#886953"))
		for i in 5:
			var a := TAU * float(i) / 5.0
			var leaf := _box(pos + Vector3(cos(a) * 1.15, h, sin(a) * 1.15), Vector3(2.8, 0.18, 0.7), Color("#347753"))
			leaf.rotation.y = -a
	for l: Dictionary in district.get("farolas", []):
		var pos := Vector3(float(l["x"]), 0.0, float(l["z"]))
		_box(pos + Vector3.UP * 2.0, Vector3(0.17, 4, 0.17), Color("#4b4358"))
		_box(pos + Vector3.UP * 4.0, Vector3(0.5, 0.28, 0.5), Color.from_string(str(l["color"]), Color.WHITE), false, true)
	for x in [-111.0, 30.0]:
		_wall(Vector3(x, 1.0, -3.0), Vector3(0.5, 2.0, 162.0))
	for z in [-84.0, 78.0]:
		_wall(Vector3(-40.5, 1.0, z), Vector3(142.0, 2.0, 0.5))
	return _boxes

func _box(at: Vector3, size: Vector3, color: Color, solid := false, glow := false) -> MeshInstance3D:
	var key := str(color) + str(glow)
	if not _materials.has(key):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.roughness = 0.79
		if glow:
			mat.emission_enabled = true
			mat.emission = color
			mat.emission_energy_multiplier = 1.5
		_materials[key] = mat
	var mesh := BoxMesh.new()
	mesh.size = size
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.material_override = _materials[key]
	visual.position = at
	add_child(visual)
	if solid:
		_wall(at, size)
	_boxes += 1
	return visual

func _wall(at: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.position = at
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	add_child(body)
