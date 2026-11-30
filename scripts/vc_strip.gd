class_name VCStrip
extends Node3D
## Vice City Beach Strip — edificios neón procedurales al estilo Vice City 80s.
## Se instancia en Santa Maria Beach (posición SA: -2122, -5, 385).
## Genera hoteles, letreros neón, palmeras y luces de colores.

const STRIP_CENTER := Vector3(-2122.0, 0.0, 385.0)

var _lights: Array[OmniLight3D] = []
var _t: float = 0.0

func _ready() -> void:
	_build()

func _build() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 42

	# Hoteles y edificios del strip — fila de bloques con colores VC
	var hotel_configs := [
		{"pos": Vector3(0, 0, 0),   "size": Vector3(18, 28, 12), "col": Color(0.95, 0.12, 0.52), "name": "OCEAN VIEW HOTEL"},
		{"pos": Vector3(28, 0, 0),  "size": Vector3(14, 22, 10), "col": Color(0.0, 0.88, 0.95),  "name": "THE MALIBU"},
		{"pos": Vector3(-28, 0, 0), "size": Vector3(16, 20, 11), "col": Color(0.72, 0.0, 1.0),   "name": "ADMIRAL HOTEL"},
		{"pos": Vector3(55, 0, 2),  "size": Vector3(20, 32, 14), "col": Color(1.0, 0.56, 0.0),   "name": "HOTEL STARFISH"},
		{"pos": Vector3(-55, 0, 2), "size": Vector3(18, 25, 12), "col": Color(0.0, 1.0, 0.45),   "name": "VICE PALMS"},
		{"pos": Vector3(85, 0, 4),  "size": Vector3(12, 18, 8),  "col": Color(1.0, 0.18, 0.56),  "name": "POLE POSITION"},
		{"pos": Vector3(-85, 0, 4), "size": Vector3(14, 24, 10), "col": Color(0.0, 0.70, 1.0),   "name": "SKUMOLE SHACK"},
	]

	for cfg in hotel_configs:
		_add_hotel(cfg["pos"], cfg["size"], cfg["col"])

	# Palmeras en la acera del strip
	for i in range(-6, 7):
		if i == 0:
			continue
		var px: float = float(i) * 18.0
		_add_palm(Vector3(px, 0.0, -18.0))
		_add_palm(Vector3(px + 9.0, 0.0, -20.0))

	# Luces neón en postes a lo largo del strip
	var neon_colors := [Color(1.0, 0.18, 0.56), Color(0.0, 0.90, 1.0), Color(0.72, 0.0, 1.0), Color(1.0, 0.56, 0.0), Color(0.0, 1.0, 0.45)]
	for i in range(-10, 11):
		var lx: float = float(i) * 12.0
		var ol := OmniLight3D.new()
		ol.light_color = neon_colors[absi(i) % neon_colors.size()]
		ol.light_energy = 3.5
		ol.omni_range = 18.0
		ol.shadow_enabled = false
		ol.position = Vector3(lx, 4.5, -14.0)
		add_child(ol)
		_lights.append(ol)

	# Acera / suelo del strip (plano plano con material brillante)
	var floor_mi := MeshInstance3D.new()
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(240.0, 36.0)
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color(0.08, 0.08, 0.14)
	floor_mat.roughness = 0.18
	floor_mat.metallic = 0.65
	floor_mesh.material = floor_mat
	floor_mi.mesh = floor_mesh
	floor_mi.position = Vector3(0.0, 0.05, -8.0)
	add_child(floor_mi)

	global_position = STRIP_CENTER

func _add_hotel(offset: Vector3, sz: Vector3, col: Color) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0

	# Mesh principal del edificio
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col.darkened(0.55)
	mat.roughness = 0.6
	mat.metallic = 0.2
	bm.material = mat
	mi.mesh = bm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(mi)

	# Franja neón en la fachada (emissive)
	var sign_mi := MeshInstance3D.new()
	var sign_bm := BoxMesh.new()
	sign_bm.size = Vector3(sz.x * 0.85, 1.4, 0.3)
	var sign_mat := StandardMaterial3D.new()
	sign_mat.albedo_color = col
	sign_mat.emission_enabled = true
	sign_mat.emission = col
	sign_mat.emission_energy_multiplier = 3.5
	sign_bm.material = sign_mat
	sign_mi.mesh = sign_bm
	sign_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sign_mi.position = Vector3(0.0, sz.y * 0.5 - 1.0, sz.z * 0.5 + 0.2)
	body.add_child(sign_mi)

	# Luz neón encima del edificio
	var ol := OmniLight3D.new()
	ol.light_color = col
	ol.light_energy = 4.0
	ol.omni_range = 22.0
	ol.shadow_enabled = false
	ol.position = Vector3(0.0, sz.y * 0.5 + 1.5, 0.0)
	body.add_child(ol)
	_lights.append(ol)

	# Colisión
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = sz
	cs.shape = bs
	body.add_child(cs)

	body.position = offset + Vector3(0.0, sz.y * 0.5, 0.0)
	add_child(body)

func _add_palm(offset: Vector3) -> void:
	# Tronco
	var trunk := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.18
	cm.bottom_radius = 0.28
	cm.height = 7.0
	var tm := StandardMaterial3D.new()
	tm.albedo_color = Color(0.52, 0.34, 0.18)
	tm.roughness = 0.9
	cm.material = tm
	trunk.mesh = cm
	trunk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	trunk.position = offset + Vector3(0.0, 3.5, 0.0)
	add_child(trunk)

	# Copa de la palmera (esfera verde)
	var top := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 2.2
	sm.height = 3.0
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.1, 0.55, 0.15)
	gm.roughness = 0.8
	sm.material = gm
	top.mesh = sm
	top.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	top.position = offset + Vector3(0.0, 7.5, 0.0)
	add_child(top)

func _process(delta: float) -> void:
	_t += delta
	# Pulso de luces neón suave (efecto VC icónico)
	var pulse: float = 0.82 + sin(_t * 2.4) * 0.18
	for ol in _lights:
		if is_instance_valid(ol):
			ol.light_energy = ol.light_energy * 0.94 + (3.5 * pulse) * 0.06
