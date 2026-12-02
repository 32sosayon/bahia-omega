extends Node3D
## GTA: San Andreas x GTA 6 Leonida Edition (Godot 4.7 + Jolt Physics)
## Full streamed San Andreas map (25,580+ placements, 781 chunks), 11,160 road nodes &
## 15,053 sidewalk nodes, 27 GPU-skinned 3D GTA SA peds, 15 real 3D GTA SA vehicles,
## GTA SA Decision/*.ped + pedstats.dat + GTA 6 living social AI, Leonida ReShade lighting,
## procedural audio, rotating PathNet radar HUD, and fast travel across San Andreas.

const SAAudioScript := preload("res://scripts/sa_audio.gd")
const SAAIDataScript := preload("res://scripts/sa_ai_data.gd")
const GTA6HudScript := preload("res://scripts/gta6_hud.gd")
# calidad adaptativa: scripts/kit/quality_manager.gd (class QualityManager)
const PhysicsModScript := preload("res://scripts/physics_mod.gd")
const SARemasterScript := preload("res://scripts/sa_remaster.gd")
const LifeScript := preload("res://scripts/life_systems.gd")
const BAHIAAircraftScript := preload("res://scripts/kit/bahia_aircraft.gd")
const MCPYRealmScript := preload("res://scripts/mcpy_realm.gd")
const CityYardScript := preload("res://scripts/kit/city_voxel_yard.gd")
const CityExtrasScript := preload("res://scripts/city_extras.gd")

const DAY_LENGTH := 420.0
const SPAWN := Vector3(0.0, 2.5, 2.0)      # Grove Street (cul-de-sac origin)
var _spawn_point := SPAWN
var MAX_TRAFFIC: int = 4
var MAX_CIVIL: int = 5
var MAX_GROVE: int = 2
var MAX_DOGS: int = 1

const VISUAL_PRESETS := [
	{
		"name": "GTA 6 LEONIDA SUNSET",
		"dynamic": false,
		"hour": 17.55,
		"sky_top": Color(0.11, 0.31, 0.72),
		"sky_hor": Color(0.98, 0.60, 0.42),
		"gnd_hor": Color(0.42, 0.28, 0.28),
		"sun_col": Color(1.0, 0.84, 0.62),
		"sun_energy": 1.48,
		"sun_rot": Vector3(-28, 42, 0),
		"bounce_col": Color(0.45, 0.62, 0.92),
		"bounce_energy": 0.32,
		"amb_energy": 0.82,
		"fog_col": Color(0.92, 0.66, 0.54),
		"fog_dens": 0.00046,
		"sat": 1.24,
		"con": 1.10,
		"glow": false
	},
	{
		"name": "CICLO 24H DINAMICO",
		"dynamic": true
	},
	{
		"name": "NOCHE NATURAL",
		"dynamic": false,
		"hour": 21.5,
		"sky_top": Color(0.08, 0.11, 0.19),
		"sky_hor": Color(0.22, 0.26, 0.34),
		"gnd_hor": Color(0.15, 0.17, 0.22),
		"sun_col": Color(0.79, 0.84, 0.94),
		"sun_energy": 0.32,
		"sun_rot": Vector3(-36, -48, 0),
		"bounce_col": Color(0.68, 0.72, 0.81),
		"bounce_energy": 0.18,
		"amb_energy": 0.48,
		"fog_col": Color(0.22, 0.26, 0.34),
		"fog_dens": 0.00035,
		"sat": 0.94,
		"con": 1.00,
		"glow": false
	},
	{
		"name": "CALIFORNIA MEDIODIA",
		"dynamic": false,
		"hour": 13.0,
		"sky_top": Color(0.16, 0.46, 0.92),
		"sky_hor": Color(0.72, 0.86, 0.98),
		"gnd_hor": Color(0.40, 0.46, 0.42),
		"sun_col": Color(1.0, 0.97, 0.90),
		"sun_energy": 1.38,
		"sun_rot": Vector3(-56, 35, 0),
		"bounce_col": Color(0.70, 0.82, 0.96),
		"bounce_energy": 0.28,
		"amb_energy": 0.88,
		"fog_col": Color(0.74, 0.86, 0.96),
		"fog_dens": 0.00034,
		"sat": 1.18,
		"con": 1.07,
		"glow": false
	}
]

var world: SAMap
var veh_net: PathNet
var ped_net: PathNet
var sa_mode: bool = true
var ai_data: RefCounted
var audio_engine: Node
var perf_mgr: Node
var physics_mod: Node
var remaster: Node3D
var player: Player
var hud: Control

var sun: DirectionalLight3D
var bounce_light: DirectionalLight3D
var life: Node = null
var env: Environment
var sky_mat: ProceduralSkyMaterial
var water: MeshInstance3D

var visual_preset_idx: int = 1
var visual_preset_name: String = "GTA 6 LEONIDA SUNSET"
var tod: float = 17.55 / 24.0
var heat: float = 0.0
var chaos: int = 0
var cash: int = 3500
var minds: Array = []
var crosshair_mob: Mob = null
var event_blip_pos := Vector3.ZERO
var event_blip_ttl: float = 0.0

var aircraft: Node3D
var mcpy_realm: CanvasLayer
var city_yard: Node3D
var city_extras: Node3D
var show_map_menu: bool = false
var show_help_menu: bool = false
var _spawn_car_idx: int = 0
var _teleport_pending: bool = false
var _teleport_target := Vector3.ZERO
var _teleport_origin := Vector3.ZERO
var _teleport_wait := 0.0
var _teleport_retries := 0
var _checkpoint_safe := Vector3.ZERO
var _checkpoint_clock := 0.0
var _spawn_t: float = 0.0
var _crosshair_t: float = 0.0
var _respawn_t: float = -1.0
var _event_t: float = 32.0
var _started: bool = false
var _args: PackedStringArray
var _shot_path: String = ""
var _has_camera_override := false
var _frames: int = 0
var _post_frames: int = 0
var _selftest_done: bool = false
var _perf_n: int = 0
var _steady_from: int = -1
var _perf_proc: float = 0.0
var _perf_phys: float = 0.0
var _perf_cpu: float = 0.0
var _perf_gpu: float = 0.0
var _perf_prim: float = 0.0

func _ready() -> void:
	add_to_group("game")
	_args = OS.get_cmdline_user_args()
	var start_weather: int = 0
	for a in _args:
		if a.begins_with("--time="):
			tod = float(a.substr(7))
			visual_preset_idx = 1
		elif a.begins_with("--preset="):
			visual_preset_idx = int(a.substr(9))
		elif a.begins_with("--weather="):
			start_weather = int(a.substr(10))
		elif a.begins_with("--shot="):
			_shot_path = a.substr(7)

	world = SAMap.new()
	add_child(world)
	if world.local_coast != null:
		_spawn_point = world.local_coast.spawn
	var clouds = preload("res://scripts/craft_clouds.gd").new()   # nubes de cubos estilo Craft (fogleman/craft, MIT)
	clouds.game = self
	add_child(clouds)

	ai_data = SAAIDataScript.new()
	ai_data.load_all(world.assets.port_data)

	audio_engine = SAAudioScript.new()
	add_child(audio_engine)

	physics_mod = PhysicsModScript.new()
	physics_mod.game = self
	add_child(physics_mod)

	perf_mgr = QualityManager.new()
	perf_mgr.game = self
	add_child(perf_mgr)

	remaster = SARemasterScript.new()
	add_child(remaster)
	remaster.setup(self)

	veh_net = PathNet.vehicles()
	ped_net = PathNet.pedestrians()

	_build_env()

	if start_weather > 0:
		remaster.set_weather(start_weather)

	player = Player.new()
	player.game = self
	player.world = world
	player.yaw = 0.20
	player.pitch = -0.14
	add_child(player)
	player.global_position = _spawn_point + Vector3(0, 6.0, 0)

	for a in _args:
		if a.begins_with("--cam="):
			var v := a.substr(6).split(",")
			if v.size() != 5:
				continue
			_has_camera_override = true
			player.global_position = Vector3(float(v[0]), float(v[1]), float(v[2]))
			player.yaw = deg_to_rad(float(v[3]))
			player.pitch = float(v[4])

	var layer := CanvasLayer.new()
	add_child(layer)
	hud = GTA6HudScript.new()
	hud.game = self
	layer.add_child(hud)

	_apply_visual_preset(visual_preset_idx)
	if OS.has_feature("android") or DisplayServer.is_touchscreen_available() or _args.has("--touch"):
		add_child(preload("res://scripts/kit/touch_controls.gd").new())
	life = LifeScript.new()
	life.game = self
	add_child(life)
	var interiors_node = preload("res://scripts/interiors.gd").new()   # interiores: [T] entrar/salir de tiendas y banco
	add_child(interiors_node)
	interiors_node.setup(self, life)
	life.interiors = interiors_node
	city_yard = CityYardScript.new()
	add_child(city_yard)
	city_extras = CityExtrasScript.new()
	add_child(city_extras)
	city_extras.setup(self)
	mcpy_realm = MCPYRealmScript.new()
	add_child(mcpy_realm)
	mcpy_realm.setup(self)
	aircraft = BAHIAAircraftScript.new()
	add_child(aircraft)
	aircraft.setup(self)
	toast("🌴 GTA: Vice City x Leonida IA | [WASD] Mover | [E] Auto | [G/H] Hablar | [M] Mapa | [F8] Cambiar Look | [U] Spawn Auto")

# ---------------------------------------------------------------- environment & GTA 6 look
func _build_env() -> void:
	env = Environment.new()
	sky_mat = ProceduralSkyMaterial.new()
	sky_mat.sky_curve = 0.18
	sky_mat.sun_angle_max = 26.0
	sky_mat.sun_curve = 0.14
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_sky_contribution = 0.0
	env.ambient_light_color = Color(0.88, 0.89, 0.91)
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.12
	env.fog_enabled = true
	env.fog_density = 0.00046
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.0
	env.adjustment_contrast = 1.02
	env.glow_intensity = 0.55
	env.glow_bloom = 0.18
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT

	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	sun = DirectionalLight3D.new()
	sun.shadow_enabled = false
	add_child(sun)

	# Secondary atmospheric bounce fill light (zero shadow cost, adds 3D depth to shadows)
	bounce_light = DirectionalLight3D.new()
	bounce_light.shadow_enabled = false
	bounce_light.rotation_degrees = Vector3(45, -135, 0)
	bounce_light.light_energy = 0.30
	bounce_light.light_color = Color(0.48, 0.65, 0.95)
	add_child(bounce_light)

	# Realistic animated coastal water shader
	water = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(3600, 3600)
	var wm := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode blend_mix, cull_back;
uniform vec3 deep_col : source_color = vec3(0.02, 0.22, 0.44);
uniform vec3 shallow_col : source_color = vec3(0.04, 0.78, 0.88);
void fragment() {
	vec2 uv1 = UV * 95.0 + vec2(TIME * 0.06, TIME * 0.04);
	vec2 uv2 = UV * 145.0 - vec2(TIME * 0.05, -TIME * 0.07);
	float w = sin(uv1.x * 6.2831) * cos(uv1.y * 6.2831) * 0.5 + sin(uv2.x * 6.2831 + uv2.y * 4.0) * 0.5;
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = mix(deep_col, shallow_col, clamp(0.35 + w * 0.25 + fres * 0.55, 0.0, 1.0));
	ROUGHNESS = 0.08 + abs(w) * 0.06;
	METALLIC = 0.28;
	ALPHA = 0.86;
}
"""
	wm.shader = sh
	pm.material = wm
	water.mesh = pm
	water.position.y = -13.6
	add_child(water)

	var safety := StaticBody3D.new()
	var sc := CollisionShape3D.new()
	sc.shape = WorldBoundaryShape3D.new()
	safety.add_child(sc)
	safety.position.y = -38.0
	add_child(safety)

func _apply_visual_preset(idx: int) -> void:
	visual_preset_idx = posmod(idx, VISUAL_PRESETS.size())
	var p: Dictionary = VISUAL_PRESETS[visual_preset_idx]
	visual_preset_name = str(p["name"])
	if bool(p.get("dynamic", false)):
		_update_dynamic_daynight(0.0)
		return
	tod = float(p.get("hour", 17.55)) / 24.0
	sky_mat.sky_top_color = p["sky_top"]
	sky_mat.sky_horizon_color = p["sky_hor"]
	sky_mat.ground_horizon_color = p["gnd_hor"]
	sky_mat.ground_bottom_color = (p["gnd_hor"] as Color).darkened(0.5)
	sun.light_color = p["sun_col"]
	sun.light_energy = float(p["sun_energy"])
	sun.rotation_degrees = p["sun_rot"]
	bounce_light.light_color = p["bounce_col"]
	bounce_light.light_energy = float(p["bounce_energy"])
	env.ambient_light_energy = float(p["amb_energy"])
	env.ambient_light_color = Color(0.79, 0.83, 0.90) if is_night_or_dusk() else Color(0.88, 0.89, 0.91)
	env.fog_light_color = p["fog_col"]
	env.fog_density = float(p["fog_dens"])
	env.adjustment_saturation = minf(float(p["sat"]), 1.06)
	env.adjustment_contrast = minf(float(p["con"]), 1.06)
	env.glow_enabled = false
	var dark_now: bool = is_night_or_dusk()
	if remaster != null:
		remaster.set_night_lights(dark_now)

func _update_dynamic_daynight(delta: float) -> void:
	tod = fmod(tod + delta / DAY_LENGTH, 1.0)
	var ang: float = tod * TAU - PI * 0.5
	var day: float = clampf(sin(ang) * 1.55 + 0.25, 0.0, 1.0)
	var sunset: float = clampf(1.0 - absf(sin(ang)) * 2.4, 0.0, 1.0) * clampf(sin(ang) + 0.45, 0.0, 1.0)
	# When the sun is below the horizon the moon stays above it, so surfaces lit
	# from above keep their detail instead of the directional light shining upward.
	sun.rotation = Vector3(-lerpf(0.62, maxf(0.34, sin(ang) * 1.15 + 0.18), day), 0.72, 0.0)
	sun.light_energy = lerpf(0.25, 1.32, day)
	sun.light_color = Color(0.79, 0.84, 0.94).lerp(Color(1.0, 0.95, 0.86), day).lerp(Color(1.0, 0.76, 0.52), sunset * 0.45)
	bounce_light.light_energy = lerpf(0.13, 0.24, day)
	bounce_light.light_color = Color(0.70, 0.73, 0.80).lerp(Color(0.78, 0.85, 0.94), day)
	env.ambient_light_color = Color(0.77, 0.82, 0.89).lerp(Color(0.90, 0.91, 0.93), day)
	env.ambient_light_energy = lerpf(0.47, 0.73, day)
	env.adjustment_saturation = lerpf(0.94, 1.02, day)
	env.adjustment_contrast = 1.02
	sky_mat.sky_top_color = Color(0.07, 0.10, 0.17).lerp(Color(0.16, 0.44, 0.88), day)
	sky_mat.sky_horizon_color = Color(0.18, 0.22, 0.30).lerp(Color(0.72, 0.84, 0.96), day).lerp(Color(0.92, 0.62, 0.43), sunset * 0.67)
	sky_mat.ground_horizon_color = sky_mat.sky_horizon_color.darkened(0.30)
	sky_mat.ground_bottom_color = sky_mat.ground_horizon_color.darkened(0.45)
	env.fog_light_color = sky_mat.sky_horizon_color
	env.fog_density = lerpf(0.00032, 0.00038, day)
	env.glow_enabled = false
	var dark_dyn: bool = is_night_or_dusk()
	if remaster != null:
		remaster.set_night_lights(dark_dyn)

func is_night_or_dusk() -> bool:
	var h: float = tod * 24.0
	return h >= 18.2 or h < 6.2

func clock_text() -> String:
	var mins: int = int(tod * 24.0 * 60.0)
	return "%02d:%02d" % [(mins / 60) % 24, mins % 60]

func current_zone_name() -> String:
	return world.zone_name(player.global_position) if world != null else "SAN ANDREAS"

func play_sfx(sfx_name: String, vol: float = -7.5, pitch_s: float = 1.0) -> void:
	if audio_engine != null:
		audio_engine.play(sfx_name, vol, pitch_s)

func advance_time() -> void:
	visual_preset_idx = 1
	visual_preset_name = "CICLO 24H DINAMICO"
	tod = fmod(tod + 3.0 / 24.0, 1.0)
	_update_dynamic_daynight(0.0)
	toast("Hora avanzada a " + clock_text())

# ---------------------------------------------------------------- menus & shortcuts
func handle_menu_input(ev: InputEvent) -> bool:
	if not (ev is InputEventKey) or not ev.pressed or ev.echo:
		return false
	if ev.physical_keycode == KEY_F9 and ev.ctrl_pressed:
		if audio_engine != null:
			audio_engine.muted = not audio_engine.muted
			toast("Audio: " + ("SILENCIADO" if audio_engine.muted else "ACTIVO"))
		return true
	if hud != null and hud.has_method("handle_interface_input") and hud.handle_interface_input(ev):
		return true
	if aircraft != null and aircraft.handle_input(ev):
		get_viewport().set_input_as_handled()
		return true
	match ev.physical_keycode:
		KEY_F1:
			show_help_menu = not show_help_menu
			if show_help_menu: show_map_menu = false
			return true
		KEY_M:
			show_map_menu = not show_map_menu
			if show_map_menu: show_help_menu = false
			return true
		KEY_F7:
			if remaster != null:
				toast("Clima GTA 6: " + remaster.cycle_weather())
			return true
		KEY_F8:
			_apply_visual_preset(visual_preset_idx + 1)
			toast("Look Visual GTA 6: " + visual_preset_name)
			return true
		KEY_U:
			_spawn_next_vehicle()
			return true
		KEY_F5:
			if city_extras != null and _started:
				city_extras.toggle_tour()
			return true
		KEY_O:
			if city_extras != null and _started:
				city_extras.take_photo()
			return true
		KEY_L:
			if city_extras != null and _started:
				city_extras.tune_bulletin()
			return true
	if show_map_menu:
		var idx: int = -1
		if ev.physical_keycode >= KEY_1 and ev.physical_keycode <= KEY_9:
			idx = ev.physical_keycode - KEY_1
		elif ev.physical_keycode == KEY_ESCAPE:
			show_map_menu = false
			return true
		if idx >= 0 and idx < world.assets.landmarks.size():
			_teleport_to_landmark(idx)
			show_map_menu = false
			return true
	return false

func _teleport_to_landmark(idx: int) -> void:
	var lm: Dictionary = world.assets.landmarks[idx]
	var p: Array = lm.get("pos", [0, 2, 0])
	var dst := Vector3(float(p[0]), float(p[1]) + 2.5, float(p[2]))
	# The legacy downtown anchor sits inside a building. Use its measured street.
	if idx == 1 and world.is_sa:
		dst = CityExtrasScript.SITES[1]["pos"]
	elif idx == 4 and world.is_sa:
		dst = BAHIAAircraftScript.ENTRANCE
	if aircraft != null and aircraft.is_piloting():
		toast("Aterriza antes de usar el viaje rápido.")
		return
	if not _started or _teleport_pending:
		return
	if player.car != null:
		player.force_exit_car(false)
	_teleport_origin = player.global_position
	player.global_position = dst + Vector3(0, 14.0, 0)
	player.velocity = Vector3.ZERO
	player.enabled = false
	_teleport_target = dst
	_teleport_pending = true
	_teleport_wait = 0.0
	_teleport_retries = 0
	world.force_reload_around(dst)
	play_sfx("ui", -7.0, 1.15)
	toast("Viaje rapido -> %s (%s)..." % [str(lm.get("name", "San Andreas")), str(lm.get("region", ""))])

func _spawn_next_vehicle() -> void:
	var list := ["INFERNUS", "CHEETAH", "BANSHEE", "TURISMO", "STINGER", "BULLET", "COMET", "ELEGY", "SULTAN", "ZR350", "SAVANNA", "VOODOO", "SABRE", "COPCARLA", "GREENWOO"]
	var vid: String = list[_spawn_car_idx % list.size()]
	_spawn_car_idx += 1
	var fwd := -Basis(Vector3.UP, player.yaw).z
	var sp := player.global_position + fwd * 5.8
	var sy: float = _ground_at(sp.x, sp.z)
	if sy < -20.0:
		sy = player.global_position.y
	var c := spawn_car(vid, Vector3(sp.x, sy + 0.75, sp.z), player.yaw + PI * 0.5, Car.Driver.NONE)
	play_sfx("horn", -8.0, 1.05)
	toast("Auto %d/%d: %s [Pulsa E para subir]" % [(_spawn_car_idx - 1) % list.size() + 1, list.size(), str(c.spec.get("name", vid))])

# ---------------------------------------------------------------- main loop
func _process(delta: float) -> void:
	var focus := player.global_position
	world.update_around(_teleport_target if _teleport_pending else focus)
	if bool(VISUAL_PRESETS[visual_preset_idx].get("dynamic", false)):
		_update_dynamic_daynight(delta)
	water.global_position = Vector3(focus.x, -13.6, focus.z)

	if event_blip_ttl > 0.0:
		event_blip_ttl = maxf(0.0, event_blip_ttl - delta)

	if _teleport_pending:
		_teleport_wait += delta
		if world.is_ready_at(_teleport_target):
			var ground := _find_nearby_ground(_teleport_target)
			if ground.is_finite():
				player.global_position = ground + Vector3.UP * 0.4
				player.velocity = Vector3.ZERO
				player.enabled = true
				_checkpoint_safe = player.global_position
				world.fast_load = false
				_teleport_pending = false
		if _teleport_pending and _teleport_wait > 12.0:
			_teleport_wait = 0.0
			_teleport_retries += 1
			if _teleport_retries <= 2:
				_teleport_target = _teleport_origin if _teleport_retries == 1 else _spawn_point
				world.force_reload_around(_teleport_target)
				toast("No encontré suelo seguro en el destino; volvemos a un punto conocido.")
			else:
				# No infinite retry loop if the user's map files are incomplete.
				player.global_position = _spawn_point + Vector3.UP
				player.velocity = Vector3.ZERO
				player.enabled = true
				world.fast_load = false
				_teleport_pending = false
				toast("El mapa no encontró la colisión esperada cerca del destino.")

	if not _started and world.is_ready_at(_spawn_point):
		var gy0: float = _ground_at(_spawn_point.x, _spawn_point.z)
		if gy0 > -15.0:
			_started = true
			world.fast_load = false
			if not _has_camera_override:
				player.global_position = Vector3(_spawn_point.x, gy0 + 0.25, _spawn_point.z)
				player.velocity = Vector3.ZERO
			player.enabled = true
			_checkpoint_safe = player.global_position
			if remaster != null and world.is_sa:
				remaster.build_grove_2026(Callable(self, "_ground_at"))
				remaster.set_night_lights(is_night_or_dusk())
			_spawn_initial_grove()
			if city_yard.build(self) and not _args.has("--city-classic"):
				player.start_city_voxel()
				var p: Vector3 = city_yard.landmark()
				if not _has_camera_override and p.is_finite():
					var direction := p - player.global_position
					player.yaw = atan2(-direction.x, -direction.z)
					player.pitch = -.14
				toast("BARRIO DEL CRUCE · 9 bloques · clic izq. minar · clic der. colocar · I recetas · E auto/portal")


	if _started and (aircraft == null or not aircraft.is_piloting()):
		_street_event(delta)
		_spawn_t -= delta
		if _spawn_t <= 0.0:
			_spawn_t = 0.65
			_maintain_population()
		_update_heat(delta)
		_crosshair_t -= delta
		if _crosshair_t <= 0.0:
			_crosshair_t = 0.12
			_update_crosshair_mob()

	if _respawn_t >= 0.0:
		_respawn_t -= delta
		if _respawn_t < 0.0:
			var gy_r: float = _ground_at(_spawn_point.x, _spawn_point.z)
			player.respawn(Vector3(_spawn_point.x, maxf(gy_r, 0.0) + 0.3, _spawn_point.z))
			heat = 0.0

	if _started and not _teleport_pending and player.car == null and not player.dead and (aircraft == null or not aircraft.is_piloting()):
		_checkpoint_clock -= delta
		if _checkpoint_clock <= 0.0:
			_checkpoint_clock = 0.5
			if player.is_on_floor() and player.global_position.y > -16.0:
				_checkpoint_safe = player.global_position
		if player.global_position.y < -25.0:
			_teleport_target = _checkpoint_safe
			_teleport_origin = _spawn_point
			_teleport_pending = true
			_teleport_wait = 0.0
			_teleport_retries = 0
			player.enabled = false
			player.velocity = Vector3.ZERO
			world.force_reload_around(_teleport_target)
			toast("Volviste al último punto con suelo.")

	_debug_hooks()

func _update_crosshair_mob() -> void:
	crosshair_mob = null
	if player.dead or player.car != null:
		return
	var th := player._aim(22.0, 16 | 1)
	if not th.is_empty() and th["collider"] is Mob:
		crosshair_mob = th["collider"] as Mob

# ---------------------------------------------------------------- spawning
# A short local ray avoids picking distant rooftops or the global safety plane.
func _find_nearby_ground(dst: Vector3) -> Vector3:
	for radius: float in [0.0, 3.0, 7.0, 14.0, 24.0, 36.0]:
		for i in (1 if radius == 0.0 else 8):
			var off := Vector2.from_angle(float(i) * TAU / 8.0) * radius
			var p := dst + Vector3(off.x, 0, off.y)
			var ray := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 8.0, p - Vector3.UP * 18.0, 1)
			var hit := get_world_3d().direct_space_state.intersect_ray(ray)
			if not hit.is_empty():
				var floor_pos: Vector3 = hit["position"]
				var floor_normal: Vector3 = hit["normal"]
				if floor_normal.y > 0.60 and floor_pos.y > -17.0:
					return floor_pos
	return Vector3.INF

func _ground_at(x: float, z: float) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, 420.0, z), Vector3(x, -30.0, z), 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return -999.0 if hit.is_empty() else (hit["position"] as Vector3).y

func _net_node(net: PathNet, rmin: float, rmax: float) -> int:
	if net == null or net.is_empty():
		return -1
	for i in 6:
		var n: int = net.random_in_ring(player.global_position, rmin, rmax)
		if n >= 0 and world.is_ready_at(net.pos[n]):
			return n
	return -1

func spawn_car(id: String, pos: Vector3, yaw_rad: float, drv: int, col_var: int = -1) -> Car:
	var c := Car.new()
	c.setup(Handling.get_spec(id), world, col_var)
	c.driver = drv
	c.add_to_group("car")
	add_child(c)
	c.global_transform = Transform3D(Basis(Vector3.UP, yaw_rad), pos)
	return c

func _spawn_initial_grove() -> void:
	# Iconic Grove Street parked cars (authentic 3D GTA SA models!)
	var parked := [
		{"id": "INFERNUS", "pos": Vector2(-3.8, -5.5),  "yaw": 0.48,  "var": 0},
		{"id": "GREENWOO", "pos": Vector2(-11.2, -8.5), "yaw": 1.15,  "var": 0},
		{"id": "BANSHEE",  "pos": Vector2(5.2, -7.2),   "yaw": -0.45, "var": 0},
		{"id": "SAVANNA",  "pos": Vector2(13.5, 3.0),   "yaw": -1.10, "var": 0}
	]
	for sp in parked:
		var p2: Vector2 = sp["pos"]
		var y: float = _ground_at(p2.x, p2.y)
		if y > -15.0:
			spawn_car(str(sp["id"]), Vector3(p2.x, y + 0.65, p2.y), float(sp["yaw"]), Car.Driver.NONE, int(sp["var"]))

	# Living Grove Street initial cast (Grove homies, locals, nearby LSPD & rival scout)
	var cast := [
		{"kind": Mob.Kind.GROVE,  "pos": Vector2(-2.2, -3.5)},
		{"kind": Mob.Kind.GROVE,  "pos": Vector2(3.4, -4.2)},
		{"kind": Mob.Kind.GROVE,  "pos": Vector2(-7.5, -3.0)},
		{"kind": Mob.Kind.CIVIL,  "pos": Vector2(4.5, -1.5)},
		{"kind": Mob.Kind.CIVIL,  "pos": Vector2(-5.0, 4.5)},
		{"kind": Mob.Kind.COP,    "pos": Vector2(-13.5, 4.2)},
		{"kind": Mob.Kind.BALLAS, "pos": Vector2(44.0, -6.0)}
	]
	for entry in cast:
		var p2: Vector2 = entry["pos"]
		var y: float = _ground_at(p2.x, p2.y)
		if y > -15.0:
			_mk(int(entry["kind"]), Vector3(p2.x, y + 0.2, p2.y))

	if _args.has("--drive"):
		var cars := get_tree().get_nodes_in_group("car")
		if not cars.is_empty():
			var first := cars[0] as Car
			player.global_position = first.global_position + Vector3(1.5, 0.2, 0)
			player.toggle_car()

## Densidad de poblacion segun el nivel de calidad (QualityManager).
func set_density(dens: float, _prop_dist: float) -> void:
	MAX_TRAFFIC = maxi(1, int(round(4.0 * dens)))
	MAX_CIVIL = maxi(2, int(round(8.0 * dens)))
	MAX_GROVE = maxi(0, int(round(3.0 * dens)))
	MAX_DOGS = 1 if dens >= 0.8 else 0

func _maintain_population() -> void:
	var p := player.global_position
	for n in get_tree().get_nodes_in_group("car"):
		var c := n as Car
		if c != player.car and c.global_position.distance_to(p) > 165.0:
			c.queue_free()
	for n in get_tree().get_nodes_in_group("mob"):
		var m := n as Mob
		if m.global_position.distance_to(p) > 115.0 and (m.brain == null or m.brain.state != MobBrain.S.FOLLOW):
			m.queue_free()

	var cars: int = 0
	var cops_cars: int = 0
	for n in get_tree().get_nodes_in_group("car"):
		var c := n as Car
		if c.driver == Car.Driver.AI:
			cars += 1
		elif c.driver == Car.Driver.COP:
			cops_cars += 1
	if cars < MAX_TRAFFIC:
		_spawn_traffic(Car.Driver.AI)
	var stars: int = wanted()
	if stars >= 2 and cops_cars < mini(stars - 1, 3):
		var cc := _spawn_traffic(Car.Driver.COP)
		if cc != null:
			cc.chase_target = player

	var civ: int = 0
	var grove: int = 0
	var dogs: int = 0
	var cops: int = 0
	for n in get_tree().get_nodes_in_group("mob"):
		var m := n as Mob
		if m.dead_flag():
			continue
		match m.kind:
			Mob.Kind.CIVIL: civ += 1
			Mob.Kind.GROVE: grove += 1
			Mob.Kind.DOG: dogs += 1
			Mob.Kind.COP: cops += 1
	if civ < MAX_CIVIL:
		_spawn_mob(Mob.Kind.CIVIL)
	if grove < MAX_GROVE and current_zone_name().contains("GANTON"):
		_spawn_mob(Mob.Kind.GROVE)
	if dogs < MAX_DOGS:
		_spawn_mob(Mob.Kind.DOG)
	var want_cops: int = 2 + stars * 2
	if cops < mini(want_cops, 8):
		_spawn_mob(Mob.Kind.COP, stars > 0)

func _spawn_traffic(drv: int) -> Car:
	var node: int = _net_node(veh_net, 58.0, 145.0)
	if node < 0:
		return null
	var np: Vector3 = veh_net.pos[node]
	var y: float = _ground_at(np.x, np.z)
	if y < -20.0:
		return null
	var pos := Vector3(np.x, y + 0.75, np.z)
	for n in get_tree().get_nodes_in_group("car"):
		if (n as Node3D).global_position.distance_to(pos) < 11.0:
			return null
	var nxt: int = veh_net.pick_next(node, -1, Vector3.ZERO)
	if nxt < 0:
		return null
	var dvec: Vector3 = veh_net.pos[nxt] - np
	dvec.y = 0.0
	if dvec.length() < 0.5:
		return null
	var id: String = "COPCARLA" if drv == Car.Driver.COP else str(Handling.TRAFFIC_IDS[randi() % Handling.TRAFFIC_IDS.size()])
	var c := spawn_car(id, pos, atan2(-dvec.x, -dvec.z) + PI, drv)
	c.net = veh_net
	c.route_prev = node
	c.route_next = nxt
	return c

func _spawn_mob(kind: int, near: bool = false) -> void:
	var rmin: float = 15.0 if near else 22.0
	var rmax: float = 40.0 if near else 78.0
	var node: int = _net_node(ped_net, rmin, rmax)
	if node < 0:
		return
	var np: Vector3 = ped_net.pos[node]
	var y: float = _ground_at(np.x, np.z)
	if y < -20.0:
		return
	var m := Mob.new()
	m.setup(kind, self)
	add_child(m)
	m.global_position = Vector3(np.x, y + 0.25, np.z)
	if m.brain != null:
		m.brain.start_on_net(node)

# ---------------------------------------------------------------- wanted level & crimes
func wanted() -> int:
	var t := [40.0, 120.0, 260.0, 450.0, 700.0]
	var s: int = 0
	for v in t:
		if heat >= float(v):
			s += 1
	return s

func add_heat(v: float) -> void:
	heat = clampf(heat + v, 0.0, 900.0)

func _update_heat(delta: float) -> void:
	var seen: bool = false
	for c in get_tree().get_nodes_in_group("cop"):
		if (c as Node3D).global_position.distance_to(player.global_position) < 48.0:
			seen = true
			break
	if not seen:
		heat = maxf(heat - 10.0 * delta, 0.0)

func _cop_near(pos: Vector3, d: float) -> bool:
	for c in get_tree().get_nodes_in_group("cop"):
		if (c as Node3D).global_position.distance_to(pos) < d:
			return true
	return false

func player_hostile_recent() -> bool:
	return Time.get_ticks_msec() / 1000.0 - player.last_hostile < 2.8

func on_mob_killed(m: Mob) -> void:
	var mine: bool = player_hostile_recent()
	match m.kind:
		Mob.Kind.CIVIL, Mob.Kind.DANCER:
			if mine:
				add_heat(45.0)
				chaos += 10
		Mob.Kind.COP:
			if mine:
				add_heat(95.0)
				chaos += 25
		Mob.Kind.DOG:
			if mine:
				add_heat(15.0)
				chaos += 3
		Mob.Kind.THIEF:
			if mine:
				cash += 250
				play_sfx("cash", -7.0, 1.0)
				toast("Atracador abatido: +$250 recuperados!")
		Mob.Kind.BALLAS, Mob.Kind.GANG_A, Mob.Kind.VAGOS, Mob.Kind.GANG_B:
			if mine:
				cash += 85
				play_sfx("cash", -8.0, 1.08)
				chaos += 8
	broadcast_crime(m.global_position, 3 if mine else 2, player if mine else null)

func broadcast_crime(pos: Vector3, severity: int, perp: Node3D) -> void:
	for n in get_tree().get_nodes_in_group("brain"):
		var m := n as Mob
		if m != null and m.brain != null and m.global_position.distance_to(pos) < 88.0:
			m.brain.notice(pos, severity, perp)
	if severity >= 2:
		for c in get_tree().get_nodes_in_group("car"):
			var cv := c as Car
			if cv != null and cv.driver == Car.Driver.AI and cv.global_position.distance_to(pos) < 42.0:
				cv.panic_away(pos)

func on_witness_call(pos: Vector3) -> void:
	play_sfx("phone", -12.0, 1.0)
	if player_hostile_recent():
		add_heat(20.0)
		toast("Un testigo llamo al 911! LSPD en camino")
	elif pos.distance_to(player.global_position) < 65.0:
		toast("Un civil reporto disparos al 911")
		for n in get_tree().get_nodes_in_group("cop"):
			var c := n as Mob
			if c != null and c.brain != null and c.global_position.distance_to(pos) < 120.0:
				c.brain.notice(pos, 2, player)

func on_block_broken(pos: Vector3) -> void:
	chaos += 1
	if _cop_near(pos, 30.0):
		add_heat(4.0)

func on_gunshot(pos: Vector3) -> void:
	player.last_hostile = Time.get_ticks_msec() / 1000.0
	broadcast_crime(pos, 1, player)
	if _cop_near(pos, 42.0):
		add_heat(4.0)

func on_explosion(pos: Vector3, r: float) -> void:
	play_sfx("explosion", -5.0, randf_range(0.9, 1.08))
	if physics_mod != null:
		physics_mod.spawn_explosion_fx(pos, r)
	chaos += 15
	if player_hostile_recent():
		add_heat(28.0)
	broadcast_crime(pos, 3, player if player_hostile_recent() else null)

func on_car_exploded(_c: Car) -> void:
	play_sfx("explosion", -5.0, 0.92)
	chaos += 20
	add_heat(35.0)

func on_carjack(c: Car) -> void:
	add_heat(32.0 if c.driver == Car.Driver.COP else 14.0)
	var m := Mob.new()
	m.setup(Mob.Kind.COP if c.driver == Car.Driver.COP else Mob.Kind.CIVIL, self)
	add_child(m)
	m.global_position = c.global_position + c.global_transform.basis.x * -2.4 + Vector3(0, 0.4, 0)
	m.panic(c.global_position)

func on_player_died() -> void:
	toast("HAS CAIDO - Reapareces en Grove Street en 4s")
	_respawn_t = 4.0

# ---------------------------------------------------------------- dynamic street events
func _street_event(delta: float) -> void:
	_event_t -= delta
	if _event_t > 0.0 or player.dead or (player.car != null and player.car.speed_kmh() > 95.0):
		return
	_event_t = randf_range(16.0, 34.0)   # la ciudad "respira": algo pasa cada ~25 s
	var pick: int = randi() % 10
	match pick:
		0: _ev_robbery()
		1: _ev_gang_fight()
		2: _ev_pursuit()
		3: _ev_party()
		4: _ev_crash()
		5: _ev_busker()
		6: _ev_dog_walk()
		7: _ev_breakdown()
		8: _ev_fireworks()
		9: _ev_cop_stop()

## Musico callejero con publico: un circulo de bailarines y una luz de neon que pulsa.
func _ev_busker() -> void:
	var p = _event_pos(24.0, 52.0)
	if p == null: return
	var center: Vector3 = p
	_mark_event(center)
	var star := _mk(Mob.Kind.DANCER, center)
	star.brain.look_pos = player.global_position
	for i in 6:
		var a: float = TAU * float(i) / 6.0 + randf() * 0.4
		_mk(Mob.Kind.CIVIL if i % 2 == 0 else Mob.Kind.DANCER, center + Vector3(cos(a), 0, sin(a)) * randf_range(2.6, 3.6))
	if is_night_or_dusk():
		var lamp := OmniLight3D.new()
		lamp.light_color = Color(1.0, 0.88, 0.72)
		lamp.light_energy = 0.9
		lamp.omni_range = 8.0
		lamp.position = center + Vector3(0, 2.8, 0)
		add_child(lamp)
		get_tree().create_timer(26.0).timeout.connect(lamp.queue_free)
	toast("MUSICO CALLEJERO con publico - %s" % _dir_hint(center))

## Alguien pasea al perro; el perro corre alrededor.
func _ev_dog_walk() -> void:
	var p = _event_pos(22.0, 50.0)
	if p == null: return
	var pos: Vector3 = p
	var owner_m := _mk(Mob.Kind.CIVIL, pos)
	var dog := _mk(Mob.Kind.DOG, pos + Vector3(1.0, 0, 0.6))
	if dog.brain != null and owner_m != null:
		dog.brain.target = owner_m

## Coche averiado con humo y su dueño mirando el motor.
func _ev_breakdown() -> void:
	var p = _event_pos(24.0, 52.0)
	if p == null: return
	var pos: Vector3 = p
	_mark_event(pos)
	var ids := ["SULTAN", "SAVANNA", "TAHOMA", "VOODOO"]
	var c := spawn_car(ids[randi() % ids.size()], pos + Vector3(0, 0.8, 0), randf() * TAU, Car.Driver.NONE)
	c.damage(62.0)
	var driver_m := _mk(Mob.Kind.CIVIL, pos + c.global_transform.basis.z * 3.2 + c.global_transform.basis.x * 1.8)
	if driver_m.brain != null:
		driver_m.brain.look_pos = c.global_position
	toast("COCHE AVERIADO - %s" % _dir_hint(pos))

## Fuegos artificiales sobre la ciudad (mejor de noche, pero siempre hay).
func _ev_fireworks() -> void:
	var p = _event_pos(40.0, 70.0)
	if p == null: return
	var pos: Vector3 = p
	_mark_event(pos)
	toast("FUEGOS ARTIFICIALES - %s" % _dir_hint(pos))
	var cols := [Color(1.0, 0.2, 0.7), Color(0.2, 0.95, 1.0), Color(1.0, 0.85, 0.2), Color(0.5, 1.0, 0.4)]
	for i in 7:
		get_tree().create_timer(0.8 + float(i) * 1.1).timeout.connect(func():
			if life != null and is_instance_valid(life):
				var bp := pos + Vector3(randf_range(-14, 14), randf_range(38, 62), randf_range(-14, 14))
				life._burst(bp, cols[randi() % cols.size()], 90, 15.0, 2.2))

## Control de policia: patrulla parada detras de un coche con un civil con las manos arriba.
func _ev_cop_stop() -> void:
	var p = _event_pos(26.0, 54.0)
	if p == null: return
	var pos: Vector3 = p
	_mark_event(pos)
	var yaw: float = randf() * TAU
	var civ_car := spawn_car("GREENWOO", pos + Vector3(0, 0.8, 0), yaw, Car.Driver.NONE)
	var cop_car := spawn_car("COPCARLA", pos - civ_car.global_transform.basis.z * 6.5 + Vector3(0, 0.8, 0), yaw, Car.Driver.NONE)
	cop_car.force_siren = true
	var civ := _mk(Mob.Kind.CIVIL, pos + civ_car.global_transform.basis.x * 2.4)
	var cop := _mk(Mob.Kind.COP, pos + civ_car.global_transform.basis.x * 3.6 - civ_car.global_transform.basis.z * 2.0)
	if civ.brain != null:
		civ.brain.look_pos = cop.global_position
	toast("CONTROL POLICIAL - %s" % _dir_hint(pos))

func _event_pos(dmin: float = 26.0, dmax: float = 54.0) -> Variant:
	var n: int = _net_node(ped_net, dmin, dmax)
	if n < 0:
		return null
	var np: Vector3 = ped_net.pos[n]
	var y: float = _ground_at(np.x, np.z)
	if y < -20.0:
		return null
	return Vector3(np.x, y + 0.25, np.z)

func _mk(kind: int, pos: Vector3) -> Mob:
	var m := Mob.new()
	m.setup(kind, self)
	add_child(m)
	m.global_position = pos
	return m

func _dir_hint(p: Vector3) -> String:
	var d := p - player.global_position
	var names := ["Este", "Sur", "Oeste", "Norte"]
	var ang: float = atan2(d.z, d.x)
	return "%s (%d m)" % [names[int(round(ang / (PI * 0.5))) & 3], int(d.length())]

func _mark_event(p: Vector3) -> void:
	event_blip_pos = p
	event_blip_ttl = 26.0

func _ev_robbery() -> void:
	var p = _event_pos()
	if p == null: return
	var pos: Vector3 = p
	_mark_event(pos)
	var victim := _mk(Mob.Kind.CIVIL, pos)
	var thief := _mk(Mob.Kind.THIEF, pos + Vector3(1.2, 0, 0.4))
	thief.brain.target = victim
	victim.brain.state = MobBrain.S.FLEE
	victim.brain.t = 6.0
	victim.brain.look_pos = thief.global_position
	toast("EVENTO ATRACO: un ladron huye - %s (+$250 si lo detienes)" % _dir_hint(pos))

func _ev_gang_fight() -> void:
	var p = _event_pos(30.0, 58.0)
	if p == null: return
	var pos: Vector3 = p
	_mark_event(pos)
	for i in 3:
		_mk(Mob.Kind.BALLAS, pos + Vector3(-6.0 + float(i) * 1.4, 0, 0))
		_mk(Mob.Kind.VAGOS, pos + Vector3(6.0 - float(i) * 1.4, 0, 1.5))
	chaos += 5
	toast("GUERRA DE BANDAS: Ballas vs Vagos - %s!" % _dir_hint(pos))
	get_tree().create_timer(16.0).timeout.connect(func():
		for n in get_tree().get_nodes_in_group("cop"):
			var c := n as Mob
			if c != null and c.brain != null:
				c.brain.notice(pos, 2, null))

func _ev_pursuit() -> void:
	var fleeing := _spawn_traffic(Car.Driver.AI)
	if fleeing == null: return
	_mark_event(fleeing.global_position)
	fleeing.panic_t = 22.0
	var cop := spawn_car("COPCARLA", fleeing.global_position - fleeing.global_transform.basis.z * 14.0, fleeing.rotation.y, Car.Driver.COP)
	cop.chase_target = fleeing
	toast("PERSECUCION LSPD en curso - %s!" % _dir_hint(fleeing.global_position))

func _ev_party() -> void:
	var p = _event_pos(28.0, 56.0)
	if p == null: return
	var center: Vector3 = p
	_mark_event(center)
	for i in 5:
		var a: float = TAU * float(i) / 5.0
		_mk(Mob.Kind.DANCER, center + Vector3(cos(a), 0, sin(a)) * 2.4)
	toast("FIESTA CALLEJERA en el barrio - %s!" % _dir_hint(center))

func _ev_crash() -> void:
	var p = _event_pos(28.0, 55.0)
	if p == null: return
	var pos: Vector3 = p
	_mark_event(pos)
	var c1 := spawn_car("SULTAN", pos + Vector3(0, 0.8, 0), randf() * TAU, Car.Driver.NONE)
	var c2 := spawn_car("BANSHEE", pos + Vector3(2.8, 0.8, 1.5), randf() * TAU, Car.Driver.NONE)
	c1.damage(68.0)
	c2.damage(75.0)
	toast("ACCIDENTE DE TRAFICO - %s" % _dir_hint(pos))

func tracer(a: Vector3, b: Vector3, col: Color) -> void:
	var mi := MeshInstance3D.new()
	var im := ImmediateMesh.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	im.surface_begin(Mesh.PRIMITIVE_LINES, mat)
	im.surface_add_vertex(a)
	im.surface_add_vertex(b)
	im.surface_end()
	mi.mesh = im
	add_child(mi)
	get_tree().create_timer(0.05).timeout.connect(mi.queue_free)

func register_mind(m: NPCMind) -> void:
	minds.append(m)

func toast(t: String) -> void:
	if hud != null and hud.has_method("show_toast"):
		hud.show_toast(t)

# ---------------------------------------------------------------- debug & verification
func _debug_hooks() -> void:
	_frames += 1
	if _started:
		_post_frames += 1
	var is_test: bool = _args.has("--selftest")
	if _args.has("--interior") and _post_frames == 5 and life != null and life.interiors != null:
		# prueba: entra al primer local, atraca y sale (comprueba posicion y dinero)
		var im: Dictionary = {}
		for mk in life._markers:
			if str(mk["type"]) == "store":
				im = mk
				break
		if not im.is_empty():
			var ret: Vector3 = player.global_position
			var cash0: int = cash
			life.interiors.enter(im)
			print("[interior] dentro=", life.interiors.inside, " y=", snappedf(player.global_position.y, 0.1))
			_interior_probe = {"ret": ret, "cash0": cash0, "frame": _post_frames}
	if not _interior_probe.is_empty():
		var fr: int = _post_frames - int(_interior_probe["frame"])
		if fr == 20:
			print("[interior] suelo ok y=", snappedf(player.global_position.y, 0.2), " (debe ser ~900.6)")
			life._finish_robbery(life.interiors._marker)
		if fr == 40 and not _args.has("--interior-stay"):
			life.interiors.leave()
		if fr == 60:
			var back: float = player.global_position.distance_to(_interior_probe["ret"])
			print("[interior] vuelta a %.1f m del origen, dinero +%d, dentro=%s" % [back, cash - int(_interior_probe["cash0"]), str(life.interiors.inside)])
			_interior_probe = {}
	if _args.has("--events") and _post_frames == 60:
		var before: int = get_tree().get_nodes_in_group("mob").size()
		var cars_before: int = get_tree().get_nodes_in_group("car").size()
		_ev_busker()
		_ev_dog_walk()
		_ev_breakdown()
		_ev_fireworks()
		_ev_cop_stop()
		_ev_robbery()
		_ev_crash()
		print("[events] mobs %d -> %d, coches %d -> %d" % [before, get_tree().get_nodes_in_group("mob").size(), cars_before, get_tree().get_nodes_in_group("car").size()])
	if _args.has("--dragon") and _post_frames == 40 and life != null:
		life.summon_dragon()
	if _args.has("--dragon") and _post_frames == 240 and life != null and life._dragon != null:
		print("[dragon] disparos=", life._dragon.shots, " t=", snappedf(life._dragon.t, 0.1))
	if is_test and not _selftest_done:
		var vrid: RID = get_viewport().get_viewport_rid()
		if _post_frames == 5:
			RenderingServer.viewport_set_measure_render_time(vrid, true)
		# medir en regimen estable: cuando el mapa termino de cargar (cola vacia) + 12 frames
		if _steady_from < 0 and _started and world._chunk_queue.is_empty():
			_steady_from = _post_frames
		if _steady_from >= 0 and _post_frames > _steady_from + 12:
			_perf_n += 1
			_perf_proc += Performance.get_monitor(Performance.TIME_PROCESS)
			_perf_phys += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
			_perf_cpu += RenderingServer.viewport_get_measured_render_time_cpu(vrid)
			_perf_gpu += RenderingServer.viewport_get_measured_render_time_gpu(vrid)
			_perf_prim += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	if is_test and _args.has("--touchtest") and _started and not _touch_started:
		_touch_started = true
		_touch_done = false
		_touch_selftest()
	var trigger: bool = false
	if is_test:
		trigger = (_perf_n >= 40 and _touch_done) or _frames >= 1500
	else:
		trigger = (_started and _post_frames >= 75) or _frames >= 420
	if not _selftest_done and trigger:
		_selftest_done = true
		if _shot_path != "":
			get_viewport().get_texture().get_image().save_png(_shot_path)
		if _args.has("--selftest"):
			_run_selftest()
			return
		if _shot_path != "":
			get_tree().quit()

var _interior_probe: Dictionary = {}
var _touch_started: bool = false
var _touch_done: bool = true
var touch_report: Dictionary = {}

func _fake_touch(idx: int, pos: Vector2, pressed: bool) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = idx
	ev.position = pos
	ev.pressed = pressed
	Input.parse_input_event(ev)

func _fake_drag(idx: int, pos: Vector2, rel: Vector2) -> void:
	var ev := InputEventScreenDrag.new()
	ev.index = idx
	ev.position = pos
	ev.relative = rel
	Input.parse_input_event(ev)

func _real_wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout

func _shot_to(name: String) -> void:
	if _shot_path == "":
		return
	await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(_shot_path.get_base_dir().path_join(name))

## Prueba automatica de controles tactiles: inyecta toques reales y comprueba el resultado.
func _touch_selftest() -> void:
	var tc: Node = null
	for c in get_children():
		if c is TouchControls:
			tc = c
	if tc == null:
		touch_report["error"] = "no hay TouchControls (usa --touch)"
		_touch_done = true
		return
	while not world._chunk_queue.is_empty():
		await get_tree().process_frame
	await _real_wait(0.6)
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var ps: float = vp.y / 720.0
	# 1) joystick flotante: arrastrar arriba-derecha
	var p0: Vector3 = player.global_position
	var sc := Vector2(vp.x * 0.15, vp.y * 0.7)
	_fake_touch(0, sc, true)
	await get_tree().process_frame
	_fake_drag(0, sc + Vector2(45, -45), Vector2(45, -45))
	await get_tree().process_frame
	touch_report["stick_move_med"] = str(TouchState.move)
	_fake_drag(0, sc + Vector2(120, -120), Vector2(75, -75))
	await get_tree().process_frame
	touch_report["stick_move_full"] = str(TouchState.move)
	touch_report["sprint_en_borde"] = TouchState.sprint
	await _shot_to("touch_a_pie.png")
	await _real_wait(1.2)
	touch_report["camino_m"] = snappedf(player.global_position.distance_to(p0), 0.1)
	_fake_touch(0, sc, false)
	await get_tree().process_frame
	touch_report["stick_suelto"] = str(TouchState.move)
	touch_report["shift_atascado"] = Input.is_physical_key_pressed(KEY_SHIFT)
	# 2) disparo + mirar con el mismo pulgar
	var fire_pos := Vector2(vp.x - 150.0 * ps, vp.y - 165.0 * ps)
	_fake_touch(1, fire_pos, true)
	await get_tree().process_frame
	touch_report["fuego_pulsado"] = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and TouchState.fire
	var yaw0: float = player.yaw
	_fake_drag(1, fire_pos + Vector2(80, 0), Vector2(80, 0))
	await get_tree().process_frame
	await get_tree().process_frame
	touch_report["giro_yaw_rad"] = snappedf(player.yaw - yaw0, 0.001)
	_fake_touch(1, fire_pos, false)
	await get_tree().process_frame
	touch_report["fuego_suelto"] = (not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)) and (not TouchState.fire)
	# 3) menu: abrir, pulsar CALIDAD (F10) y cerrar
	_fake_touch(2, Vector2(vp.x - 48.0 * ps, vp.y - 548.0 * ps), true)
	await get_tree().process_frame
	_fake_touch(2, Vector2.ZERO, false)
	await get_tree().process_frame
	touch_report["menu_abierto"] = tc._menu_open
	await _shot_to("touch_menu.png")
	_fake_touch(3, vp * 0.5, true)   # toque fuera de las celdas no; centro cae en una celda
	await get_tree().process_frame
	_fake_touch(3, Vector2.ZERO, false)
	await get_tree().process_frame
	touch_report["menu_tras_elegir"] = tc._menu_open
	# 4) coche: subir al mas cercano, acelerar y girar
	var cars := get_tree().get_nodes_in_group("car")
	if cars.size() > 0:
		var car0 := cars[0] as Car
		player.global_position = car0.global_position + Vector3(1.8, 1.0, 0.0)
		await _real_wait(0.3)
		player.toggle_car()
		await _real_wait(0.5)
		touch_report["en_coche"] = player.car != null and TouchState.in_vehicle
		var gas := Vector2(vp.x - 150.0 * ps, vp.y - 170.0 * ps)
		var wheel := Vector2(vp.x * 0.15, vp.y * 0.7)
		_fake_touch(4, gas, true)
		_fake_touch(5, wheel, true)
		await get_tree().process_frame
		_fake_drag(5, wheel + Vector2(80, 0), Vector2(80, 0))
		await get_tree().process_frame
		touch_report["acelerador"] = TouchState.throttle
		touch_report["volante"] = snappedf(TouchState.steer, 0.01)
		await _real_wait(2.0)
		touch_report["velocidad_kmh"] = snappedf(car0.speed_kmh(), 0.1)
		await _shot_to("touch_coche.png")
		_fake_touch(4, gas, false)
		_fake_touch(5, wheel, false)
		await get_tree().process_frame
		touch_report["pedal_suelto"] = TouchState.throttle
		touch_report["volante_suelto"] = TouchState.steer
		player.force_exit_car(false)
	_touch_done = true

## Cuenta superficies (≈ draw calls) de las mallas visibles, agrupadas por tipo de objeto.
func _count_surfaces(root: Node, acc: Dictionary, cat: String) -> void:
	for c in root.get_children():
		var k: String = cat
		if c is Car:
			k = "coches"
		elif c is Mob:
			k = "npcs"
		elif c is SAObject:
			k = "props"
		elif c == world._render_mi:
			k = "mapa"
		elif c is Player:
			k = "jugador"
		if c is MeshInstance3D:
			var mi := c as MeshInstance3D
			if mi.mesh != null and mi.is_visible_in_tree():
				acc[k] = int(acc.get(k, 0)) + mi.mesh.get_surface_count()
		_count_surfaces(c, acc, k)

const MapaCompartidoLib := preload("res://mapa_compartido/mapa_compartido.gd")

func _run_selftest() -> void:
	var cars := get_tree().get_nodes_in_group("car")
	var mobs := get_tree().get_nodes_in_group("mob")
	var objs := get_tree().get_nodes_in_group("sa_object")
	var skinned_mobs: int = 0
	var real_cars: int = 0
	var sunk_cars: int = 0
	for m in mobs:
		if (m as Mob).animator != null:
			skinned_mobs += 1
	for c in cars:
		var cv := c as Car
		if cv._body_mesh != null:
			real_cars += 1
		if cv.global_position.y < -14.5:
			sunk_cars += 1
	var dc_now: int = int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	var report := {
		"ok": world.total_objects > 80 and (player.human != null or player.animator != null) and mobs.size() >= 5 and real_cars >= 4 and sunk_cars == 0 and ai_data.loaded_files >= 5,
		"fps": Engine.get_frames_per_second(),
		"draw_calls": dc_now,
		"drs_scale": perf_mgr.cur_scale if perf_mgr != null else 1.0,
		"visible_cells": world.visible_cells,
		"total_cells": world.total_cells,
		"chunks": world.loaded_count(),
		"objects": world.total_objects,
		"breakable_props": objs.size(),
		"player_skinned": player.animator != null,
		"mobs_total": mobs.size(),
		"mobs_skinned": skinned_mobs,
		"cars_total": cars.size(),
		"cars_real_3d": real_cars,
		"cars_sunk": sunk_cars,
		"veh_nodes": veh_net.count,
		"ped_nodes": ped_net.count,
		"ai_decision_files_loaded": ai_data.loaded_files,
		"rea_hardening_id": SAAIDataScript.REA_HARDENING_ID,
		"rea_imports_id": SAAIDataScript.REA_IMPORTS_ID,
		"visual_preset": visual_preset_name,
		"weather": SARemasterScript.WEATHER_NAMES[remaster.weather] if remaster != null else "CLEAR",
		"zone": current_zone_name()
	}
	# Boss flight, damage and cleanup have an isolated test (tools/boss_test.gd).
	# Don't manually tick a live boss against the real player in the startup test.
	var shared := MapaCompartidoLib.selftest("res://mapa_compartido/mapa_compartido.json", "bahia-omega")
	report["mapa_compartido_huella"] = shared
	# Diagnostico del mapa: ¿hay malla fusionada, donde esta y que hay bajo el jugador?
	var rmi: MeshInstance3D = world._render_mi
	report["render_mi"] = rmi != null
	if rmi != null and rmi.mesh != null and world.has_method("get_render_stats"):
		var render_stats: Dictionary = world.get_render_stats()
		report["render_batches"] = render_stats.get("batches", 0)
		report["render_surfaces"] = render_stats.get("surfaces", 0)
		report["textured_surfaces"] = render_stats.get("textured_surfaces", 0)
		var ab: AABB = render_stats.get("bounds", AABB())
		report["render_aabb_pos"] = str(ab.position)
		report["render_aabb_size"] = str(ab.size)
		report["render_visible"] = rmi.is_visible_in_tree()
	report["cell_geo"] = world._cell_geo.size()
	report["vis_set"] = world._vis_set.size()
	report["player_pos"] = str(player.global_position)
	report["cam_pos"] = str(player.cam.global_position)
	var rq := PhysicsRayQueryParameters3D.create(player.global_position + Vector3(0, 30, 0), player.global_position + Vector3(0, -200, 0), 1)
	var rh: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(rq)
	report["ground_hit"] = str(rh.get("position", "none"))
	if _perf_n > 0:
		var nn: float = float(_perf_n)
		report["perf_process_ms"] = snappedf(_perf_proc / nn * 1000.0, 0.1)
		report["perf_physics_ms"] = snappedf(_perf_phys / nn * 1000.0, 0.1)
		report["perf_render_cpu_ms"] = snappedf(_perf_cpu / nn, 0.1)
		report["perf_render_gpu_ms"] = snappedf(_perf_gpu / nn, 0.1)
		report["perf_primitives"] = int(_perf_prim / nn)
		report["perf_samples"] = _perf_n
	if not touch_report.is_empty():
		report["touch"] = touch_report
	var by_cat: Dictionary = {}
	_count_surfaces(self, by_cat, "otros")
	report["surfaces_visibles_por_tipo"] = by_cat
	report["nodes"] = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	report["phys_ticks"] = Engine.physics_ticks_per_second
	report["modo"] = "san_andreas" if world.is_sa else "costa_violeta"
	report["inicio_jugable"] = _started and player.enabled
	if not world.is_sa:
		report["ok"] = report["inicio_jugable"] and report["ground_hit"] != "none" and world.total_objects > 80 and mobs.size() >= 5 and cars.size() >= 4 and not shared.is_empty()
	var txt := JSON.stringify(report, "\t")
	var f := FileAccess.open("user://selftest_report.json", FileAccess.WRITE)
	if f != null:
		f.store_string(txt)
		f.close()
	print("SELFTEST_JSON=", txt)
	get_tree().quit(0 if report["ok"] else 1)
