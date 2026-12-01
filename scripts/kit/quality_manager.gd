class_name QualityManager
extends Node
## Calidad adaptativa del kit comun: niveles BAJO / MEDIO / ALTO / CINE 24 + resolucion dinamica (DRS).
## Objetivo: 60 fps en cualquier dispositivo (24 fps en CINE, que se siente cinematografico).
## Modos del selector (F10 / menu CALIDAD): AUTO -> BAJO -> MEDIO -> ALTO -> CINE 24 -> AUTO.
## F11 / menu CINE 24: alterna el modo cine.

enum Tier { BAJO, MEDIO, ALTO, CINE }
const NAMES := ["BAJO", "MEDIO", "ALTO", "CINE 24"]
const CFG_PATH := "user://quality.cfg"
# scale/smin/smax: escala 3D inicial/minima/maxima; cull: distancia de dibujo del mapa; prop: visibilidad de props (m);
# shadow/msaa/glow: efectos; fps: objetivo; phys: ticks de fisica; dens: densidad de NPC y trafico.
const TIERS := [
	{"scale": 0.60, "smin": 0.40, "smax": 0.75, "cull": 96.0, "prop": 45.0, "shadow": false, "msaa": 0, "glow": false, "fps": 60, "phys": 30, "dens": 0.5},
	{"scale": 0.75, "smin": 0.50, "smax": 0.90, "cull": 132.0, "prop": 70.0, "shadow": false, "msaa": 0, "glow": true, "fps": 60, "phys": 45, "dens": 0.8},
	{"scale": 0.90, "smin": 0.60, "smax": 1.00, "cull": 170.0, "prop": 110.0, "shadow": true, "msaa": 2, "glow": true, "fps": 60, "phys": 60, "dens": 1.0},
	{"scale": 1.00, "smin": 0.60, "smax": 1.00, "cull": 170.0, "prop": 110.0, "shadow": true, "msaa": 2, "glow": true, "fps": 24, "phys": 60, "dens": 1.0},
]

var game: Node3D = null
var tier: int = Tier.MEDIO
var auto_mode: bool = true              # true: el nivel se elige solo con un mini benchmark
var glow_ok: bool = true                # el juego consulta esto antes de activar el glow
var cur_scale: float = 0.75
var cur_cull_dist: float = 132.0
var cur_draw_calls: int = 0
var cinema: CinemaMode = null

var _prev_tier: int = Tier.MEDIO
var _sample_t: float = 0.0
var _cull_t: float = 0.0
var _acc_t: float = 0.0
var _acc_n: int = 0
var _fps_smooth: float = 45.0
var _good_t: float = 0.0
var _bad_t: float = 0.0
var _bench_t: float = 0.0
var _bench_n: int = 0
var _bench_done: bool = false
var _since_change: float = 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	cinema = CinemaMode.new()
	add_child(cinema)
	_load_cfg()
	# el motor interpola la fisica entre ticks (suavidad visual con ticks bajos)
	get_tree().physics_interpolation = true
	Engine.max_physics_steps_per_frame = 4
	if OS.has_feature("mobile"):
		tier = Tier.MEDIO
	for a in OS.get_cmdline_user_args():
		if a == "--cine":
			tier = Tier.CINE
			auto_mode = false
		elif a.begins_with("--tier="):
			tier = clampi(int(a.substr(7)), 0, 3)
			auto_mode = false
	_apply(true)

func _load_cfg() -> void:
	var cf := ConfigFile.new()
	if cf.load(CFG_PATH) != OK:
		return
	auto_mode = bool(cf.get_value("quality", "auto", true))
	tier = clampi(int(cf.get_value("quality", "tier", Tier.MEDIO)), 0, 3)
	_prev_tier = clampi(int(cf.get_value("quality", "prev", Tier.MEDIO)), 0, 2)
	_bench_done = not auto_mode

func _save_cfg() -> void:
	var cf := ConfigFile.new()
	cf.set_value("quality", "auto", auto_mode)
	cf.set_value("quality", "tier", tier)
	cf.set_value("quality", "prev", _prev_tier)
	cf.save(CFG_PATH)

# ------------------------------------------------------------------ API publica (compatible con el antiguo PerfManager)
func cycle_mode() -> String:
	if auto_mode:
		auto_mode = false
		tier = Tier.BAJO
	elif tier == Tier.CINE:
		auto_mode = true
		_bench_done = false
		_bench_t = 0.0
		_bench_n = 0
		tier = Tier.MEDIO
	else:
		tier += 1
	_save_cfg()
	_apply(true)
	return mode_text()

func toggle_cine() -> String:
	if tier == Tier.CINE:
		tier = _prev_tier
	else:
		_prev_tier = tier
		tier = Tier.CINE
		auto_mode = false
	_save_cfg()
	_apply(true)
	return mode_text()

func mode_text() -> String:
	return ("AUTO (%s)" % NAMES[tier]) if auto_mode else NAMES[tier]

func mode_label() -> String:
	return "%s %d%%" % [mode_text(), int(round(cur_scale * 100.0))]

func target_fps() -> float:
	return float(TIERS[tier]["fps"])

# ------------------------------------------------------------------ aplicar nivel
func _apply(reset_scale: bool) -> void:
	var t: Dictionary = TIERS[tier]
	if reset_scale:
		cur_scale = float(t["scale"])
		cur_cull_dist = float(t["cull"])
	cur_scale = clampf(cur_scale, float(t["smin"]), float(t["smax"]))
	Engine.max_fps = int(t["fps"])
	Engine.physics_ticks_per_second = int(t["phys"])
	var vp := get_viewport()
	vp.scaling_3d_scale = cur_scale
	vp.msaa_3d = Viewport.MSAA_2X if int(t["msaa"]) >= 2 else Viewport.MSAA_DISABLED
	glow_ok = bool(t["glow"])
	if cinema != null:
		cinema.set_enabled(tier == Tier.CINE)
	if game != null:
		var sun = game.get("sun")
		if sun != null:
			sun.shadow_enabled = bool(t["shadow"])
			sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
			sun.directional_shadow_max_distance = 90.0 if tier <= Tier.MEDIO else 130.0
			sun.shadow_blur = 1.2
		var env = game.get("env")
		if env != null and not glow_ok:
			env.glow_enabled = false
		if game.has_method("set_density"):
			game.set_density(float(t["dens"]), float(t["prop"]))
	_since_change = 0.0
	_good_t = 0.0
	_bad_t = 0.0
	_fps_smooth = float(t["fps"]) * 0.8

# ------------------------------------------------------------------ bucle
func _process(delta: float) -> void:
	if game == null:
		return
	_since_change += delta
	_acc_t += delta
	_acc_n += 1
	# culling por sectores ("solo se dibuja donde estoy yo") cada 0.09 s
	_cull_t -= delta
	if _cull_t <= 0.0:
		_cull_t = 0.09
		var pl = game.get("player")
		var world_ref = game.get("world")
		if pl != null and pl.get("cam") != null and world_ref != null and world_ref.has_method("cull_for_camera"):
			var cam: Camera3D = pl.cam
			world_ref.cull_for_camera(cam.global_position, -cam.global_transform.basis.z, cur_cull_dist)
			cam.far = clampf(cur_cull_dist + 85.0, 165.0, 320.0)
	# muestreo de fps cada 0.5 s (con los delta reales, independiente del vsync)
	_sample_t -= delta
	if _sample_t > 0.0:
		return
	_sample_t = 0.5
	var fps: float = float(_acc_n) / maxf(_acc_t, 0.001)
	_acc_t = 0.0
	_acc_n = 0
	_fps_smooth = lerpf(_fps_smooth, fps, 0.6)
	cur_draw_calls = int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	# benchmark inicial: cuando el mapa termina de cargar, medir 4 s y elegir nivel
	if auto_mode and not _bench_done:
		var w = game.get("world")
		if game.get("_started") == true and w != null and w._chunk_queue.is_empty():
			_bench_t += 0.5
			_bench_n += 1
			if _bench_t >= 4.5:
				_bench_done = true
				_choose_tier_from_bench()
		return
	if _since_change < 2.0:
		return
	_drs_step()

func _choose_tier_from_bench() -> void:
	var f: float = _fps_smooth
	var mobile: bool = OS.has_feature("mobile")
	var pick: int = Tier.BAJO
	if f >= 52.0:
		pick = Tier.MEDIO if mobile else Tier.ALTO
	elif f >= 34.0:
		pick = Tier.MEDIO
	tier = pick
	_save_cfg()
	_apply(true)
	if game != null and game.has_method("toast"):
		game.toast("Calidad automatica: %s (%d fps medidos)" % [NAMES[tier], int(f)])

func _drs_step() -> void:
	var t: Dictionary = TIERS[tier]
	var target: float = float(t["fps"])
	if _fps_smooth < target * 0.88:
		_good_t = 0.0
		_bad_t += 0.5
		cur_scale = maxf(float(t["smin"]), cur_scale - 0.05)
		cur_cull_dist = maxf(70.0, cur_cull_dist - 8.0)
		get_viewport().scaling_3d_scale = cur_scale
		# si ya estamos en el minimo y sigue mal, bajar de nivel (solo en AUTO)
		if auto_mode and cur_scale <= float(t["smin"]) + 0.001 and _bad_t >= 6.0 and tier > Tier.BAJO:
			tier -= 1
			_apply(true)
	elif _fps_smooth > target * 0.96:
		_bad_t = 0.0
		_good_t += 0.5
		if _good_t >= 3.0:
			_good_t = 0.0
			cur_scale = minf(float(t["smax"]), cur_scale + 0.025)
			cur_cull_dist = minf(float(t["cull"]), cur_cull_dist + 6.0)
			get_viewport().scaling_3d_scale = cur_scale
	else:
		_good_t = 0.0
