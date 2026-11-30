extends Node3D
## "San Andreas 2026: Leonida Remastered" World Enhancement & Weather Layer.
## Keeps the iconic GTA San Andreas map while transforming Grove Street & Los Santos
## with 2026 neon signage, glowing plaza strips, modern streetlamps, interactive physics
## props (explosive barrels, cones, crates), and dynamic GTA 6 Tropical Rain / Wet Asphalt!

enum Weather { CLEAR, RAIN, NEON_HAZE, HEAT_HAZE }
const WEATHER_NAMES := ["DESPEJADO LEONIDA", "LLUVIA TROPICAL (ASFALTO MOJADO)", "NEBLINA VICE NEON", "CALIMA LOS SANTOS"]

var game: Node3D = null
var weather: int = Weather.CLEAR
var _rain_node: CPUParticles3D = null
var _lightning_t: float = 9.0
var _built: bool = false
var _neon_lights: Array[OmniLight3D] = []

func setup(p_game: Node3D) -> void:
	game = p_game
	_build_rain_system()

func build_grove_2026(ground_fn: Callable) -> void:
	if _built:
		return
	_built = true

	# 1. Iconic 2026 Neon Signs layered onto Grove Street ("el mismo mapa pero diferente")
	_add_neon_sign(Vector3(-0.8, ground_fn.call(-0.8, -22.0) + 6.4, -22.0), "GROVE ST. 2026", Color(0.18, 1.0, 0.46), 0.0)
	_add_neon_sign(Vector3(17.5, ground_fn.call(17.5, -14.5) + 4.8, -14.5), "CJ'S CUSTOMS", Color(0.08, 0.92, 1.0), -0.45)
	_add_neon_sign(Vector3(-19.0, ground_fn.call(-19.0, -14.0) + 4.5, -14.0), "LEONIDA LOUNGE", Color(1.0, 0.24, 0.72), 0.55)
	_add_neon_sign(Vector3(-25.0, ground_fn.call(-25.0, 4.0) + 5.2, 4.0), "CLUCKIN' BELL 24H", Color(1.0, 0.78, 0.14), 1.55)

	# 2. Modern Grove Street Cul-de-Sac Neon Curb Ring & Glowing Streetlamps
	var ring_pts := 14
	var ring_r: float = 11.2
	for i in ring_pts:
		var a: float = TAU * float(i) / float(ring_pts)
		var px: float = cos(a) * ring_r - 1.0
		var pz: float = sin(a) * ring_r - 3.5
		var py: float = ground_fn.call(px, pz)
		if py < -15.0:
			continue
		var bollard := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.08; cyl.bottom_radius = 0.10; cyl.height = 0.75; cyl.radial_segments = 8
		var mat := StandardMaterial3D.new()
		var col := Color(0.16, 1.0, 0.48) if (i % 2 == 0) else Color(0.08, 0.88, 1.0)
		mat.albedo_color = col
		mat.emission_enabled = true
		mat.emission = col
		mat.emission_energy_multiplier = 2.0
		cyl.material = mat
		bollard.mesh = cyl
		bollard.visibility_range_end = 62.0
		bollard.position = Vector3(px, py + 0.36, pz)
		add_child(bollard)

	# 3. Sleek Modern Streetlamps around Grove Street
	var lamps := [
		{"pos": Vector2(-8.0, -11.0), "col": Color(1.0, 0.72, 0.36)},
		{"pos": Vector2(10.5, -6.5),  "col": Color(0.24, 0.88, 1.0)},
		{"pos": Vector2(-4.0, 9.0),   "col": Color(1.0, 0.36, 0.78)}
	]
	for lp in lamps:
		var p2: Vector2 = lp["pos"]
		var py: float = ground_fn.call(p2.x, p2.y)
		if py < -15.0:
			continue
		_add_modern_lamp(Vector3(p2.x, py, p2.y), lp["col"])

	# 4. Interactive Physics Props (explosive barrels, cones & crates you can shoot or ram!)
	var phys = game.get("physics_mod") if game != null else null
	if phys != null:
		var barrels := [Vector2(8.5, -13.0), Vector2(9.4, -12.4), Vector2(-14.5, -4.0), Vector2(15.0, 8.0)]
		for bp in barrels:
			var by: float = ground_fn.call(bp.x, bp.y)
			if by > -15.0:
				phys.spawn_explosive_barrel(self, Vector3(bp.x, by, bp.y))
		var cones := [Vector2(-1.5, 6.5), Vector2(0.5, 6.5), Vector2(2.5, 6.5), Vector2(-12.5, 2.0), Vector2(-12.5, 0.0)]
		for cp in cones:
			var cy: float = ground_fn.call(cp.x, cp.y)
			if cy > -15.0:
				phys.spawn_physics_prop(self, Vector3(cp.x, cy, cp.y), "cone")
		var crates := [Vector2(12.0, -11.0), Vector2(13.0, -10.8), Vector2(-15.5, -11.0)]
		for cr in crates:
			var cry: float = ground_fn.call(cr.x, cr.y)
			if cry > -15.0:
				phys.spawn_physics_prop(self, Vector3(cr.x, cry, cr.y), "crate")

func _add_neon_sign(pos: Vector3, text: String, col: Color, yaw_rad: float) -> void:
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation.y = yaw_rad
	add_child(holder)

	var board := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(maxf(3.2, float(text.length()) * 0.30), 0.92, 0.16)
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0.05, 0.06, 0.10)
	bmat.roughness = 0.25
	bmat.metallic = 0.6
	bm.material = bmat
	board.mesh = bm
	board.visibility_range_end = 95.0
	holder.add_child(board)

	# Glowing neon frame strip
	var strip := MeshInstance3D.new()
	var sbm := BoxMesh.new()
	sbm.size = Vector3(bm.size.x + 0.12, 0.10, 0.20)
	var smat := StandardMaterial3D.new()
	smat.albedo_color = col
	smat.emission_enabled = true
	smat.emission = col
	smat.emission_energy_multiplier = 3.2
	sbm.material = smat
	strip.mesh = sbm
	strip.position.y = -0.46
	strip.visibility_range_end = 95.0
	holder.add_child(strip)

	var lbl := Label3D.new()
	lbl.text = text
	lbl.font_size = 76
	lbl.pixel_size = 0.0085
	lbl.modulate = col
	lbl.outline_modulate = Color(0.02, 0.02, 0.04)
	lbl.outline_size = 14
	lbl.position = Vector3(0, 0.02, 0.11)
	lbl.shaded = false
	lbl.double_sided = true
	holder.add_child(lbl)

func _add_modern_lamp(pos: Vector3, col: Color) -> void:
	var pole := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.07; cyl.bottom_radius = 0.11; cyl.height = 5.6; cyl.radial_segments = 8
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.14, 0.16, 0.20)
	pmat.metallic = 0.7; pmat.roughness = 0.3
	cyl.material = pmat
	pole.mesh = cyl
	pole.position = pos + Vector3(0, 2.8, 0)
	pole.visibility_range_end = 85.0
	add_child(pole)

	var head := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.55, 0.14, 0.30)
	var hmat := StandardMaterial3D.new()
	hmat.albedo_color = col
	hmat.emission_enabled = true
	hmat.emission = col
	hmat.emission_energy_multiplier = 3.5
	bm.material = hmat
	head.mesh = bm
	head.position = pos + Vector3(0, 5.65, 0)
	head.visibility_range_end = 85.0
	add_child(head)

	var ol := OmniLight3D.new()
	ol.light_color = col
	ol.light_energy = 2.6
	ol.omni_range = 22.0
	ol.shadow_enabled = false
	ol.position = pos + Vector3(0, 5.2, 0)
	ol.visible = false
	add_child(ol)
	_neon_lights.append(ol)

func set_night_lights(on: bool) -> void:
	for ol in _neon_lights:
		if is_instance_valid(ol):
			ol.visible = on

func _build_rain_system() -> void:
	_rain_node = CPUParticles3D.new()
	_rain_node.emitting = false
	_rain_node.amount = 140
	_rain_node.lifetime = 0.75
	_rain_node.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_rain_node.emission_box_extents = Vector3(18.0, 2.0, 18.0)
	_rain_node.direction = Vector3(0.12, -1.0, 0.08)
	_rain_node.spread = 4.0
	_rain_node.initial_velocity_min = 19.0
	_rain_node.initial_velocity_max = 26.0
	_rain_node.gravity = Vector3.ZERO
	var bm := BoxMesh.new()
	bm.size = Vector3(0.025, 0.72, 0.025)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.76, 0.88, 1.0, 0.42)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.material = mat
	_rain_node.mesh = bm
	add_child(_rain_node)

func cycle_weather() -> String:
	set_weather((weather + 1) % 4)
	return WEATHER_NAMES[weather]

func set_weather(w: int) -> void:
	weather = w
	var is_rain: bool = (weather == Weather.RAIN)
	if _rain_node != null:
		_rain_node.emitting = is_rain
	if game != null and game.get("world") != null and game.world.get("assets") != null:
		game.world.assets.set_wet_roads(is_rain)
	if game != null and game.get("env") != null:
		var env_ref: Environment = game.env
		match weather:
			Weather.CLEAR:
				env_ref.fog_density = 0.00046
			Weather.RAIN:
				env_ref.fog_density = 0.00115
				env_ref.fog_light_color = Color(0.32, 0.38, 0.48)
			Weather.NEON_HAZE:
				env_ref.fog_density = 0.00072
				env_ref.fog_light_color = Color(0.88, 0.38, 0.72)
			Weather.HEAT_HAZE:
				env_ref.fog_density = 0.00068
				env_ref.fog_light_color = Color(0.96, 0.76, 0.46)

func _process(delta: float) -> void:
	if game == null:
		return
	var pl: Node3D = game.get("player")
	if _rain_node != null and pl != null and weather == Weather.RAIN:
		_rain_node.global_position = pl.global_position + Vector3(0, 14.0, 0)
		_lightning_t -= delta
		if _lightning_t <= 0.0:
			_lightning_t = randf_range(9.0, 18.0)
			if game.has_method("play_sfx"):
				game.play_sfx("explosion", -15.0, 0.42)
			var sun_ref: DirectionalLight3D = game.get("sun")
			if sun_ref != null:
				var prev_e: float = sun_ref.light_energy
				sun_ref.light_energy = 3.2
				get_tree().create_timer(0.09).timeout.connect(func():
					if is_instance_valid(sun_ref):
						sun_ref.light_energy = prev_e)
