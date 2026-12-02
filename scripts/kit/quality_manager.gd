class_name QualityManager
extends Node
## Perfil de efectos, escala fija y límite de FPS independientes.
enum Tier { BAJO, MEDIO, ALTO, CINE }
enum HudMode { COMPLETE, MINIMAL, VOXEL }
const HUD_NAMES := ["Completo", "Mínimo", "Voxel"]
const NAMES := ["BAJO", "MEDIO", "ALTO", "CINE"]
const CFG_PATH := "user://quality.cfg"
const FPS_OPTIONS := [24, 30, 40, 60, 0]
const SCALE_OPTIONS := [1.0, 0.90, 0.80, 0.67, 0.50]
const TIERS := [
	{"cull": 112.0, "prop": 45.0, "shadow": false, "msaa": 0, "glow": false, "dens": 0.5},
	{"cull": 144.0, "prop": 70.0, "shadow": false, "msaa": 0, "glow": true, "dens": 0.8},
	{"cull": 170.0, "prop": 110.0, "shadow": true, "msaa": 2, "glow": true, "dens": 1.0},
	{"cull": 170.0, "prop": 110.0, "shadow": true, "msaa": 2, "glow": true, "dens": 1.0},
]

var game: Node3D = null
var tier: int = Tier.MEDIO
var auto_mode: bool = true              # true: el nivel se elige solo con un mini benchmark
var glow_ok: bool = true                # el juego consulta esto antes de activar el glow
var cur_scale: float = 1.0
var fps_limit: int = 24
var render_scale: float = 1.0
var hud_mode: int = HudMode.COMPLETE
# Legacy helper used by old scenes/tests; it is a view over the new setting.
var hud_minimal: bool:
	get:
		return hud_mode == HudMode.MINIMAL
var fullscreen: bool = false
var cur_cull_dist: float = 132.0
var cur_draw_calls: int = 0

var _sample_t: float = 0.0
var _cull_t: float = 0.0
var _acc_t: float = 0.0
var _acc_n: int = 0
var _fps_smooth: float = 45.0
var _bad_t: float = 0.0
var _bench_t: float = 0.0
var _bench_done: bool = false
var _since_change: float = 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_cfg()
	# el motor interpola la fisica entre ticks (suavidad visual con ticks bajos)
	get_tree().physics_interpolation = true
	Engine.max_physics_steps_per_frame = 4
	Engine.physics_ticks_per_second = 45 if OS.has_feature("mobile") else 60
	for a in OS.get_cmdline_user_args():
		if a == "--cine":
			fps_limit = 24
		elif a.begins_with("--tier="):
			tier = clampi(int(a.substr(7)), 0, Tier.ALTO)
			auto_mode = false
		elif a.begins_with("--fps=") and a.substr(6).is_valid_int() and int(a.substr(6)) in FPS_OPTIONS:
			fps_limit = int(a.substr(6))
		elif a.begins_with("--render-scale="):
			var scale: float = float(a.substr(15))
			if _scale_index(scale) >= 0:
				render_scale = SCALE_OPTIONS[_scale_index(scale)]
	_apply(true)
	if fullscreen and DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)

func _load_cfg() -> void:
	var cf := ConfigFile.new()
	if cf.load(CFG_PATH) != OK:
		return
	auto_mode = bool(cf.get_value("quality", "auto", true))
	var old_tier := int(cf.get_value("quality", "tier", Tier.MEDIO))
	tier = clampi(old_tier if old_tier != Tier.CINE else Tier.MEDIO, Tier.BAJO, Tier.ALTO)
	fps_limit = int(cf.get_value("video", "fps_limit", 24))
	if not fps_limit in FPS_OPTIONS:
		fps_limit = 24
	var scale_idx := _scale_index(float(cf.get_value("video", "render_scale", 1.0)))
	render_scale = SCALE_OPTIONS[scale_idx] if scale_idx >= 0 else 1.0
	var fallback := HudMode.MINIMAL if bool(cf.get_value("hud", "minimal", false)) else HudMode.COMPLETE
	var value := int(cf.get_value("hud", "mode", fallback))
	hud_mode = value if value >= 0 and value < HUD_NAMES.size() else fallback
	fullscreen = bool(cf.get_value("video", "fullscreen", false))
	_bench_done = not auto_mode

func _save_cfg() -> void:
	var cf := ConfigFile.new()
	cf.set_value("quality", "auto", auto_mode)
	cf.set_value("quality", "tier", tier)
	cf.set_value("video", "fps_limit", fps_limit)
	cf.set_value("video", "render_scale", render_scale)
	cf.set_value("hud", "minimal", hud_minimal)
	cf.set_value("hud", "mode", hud_mode)
	cf.set_value("video", "fullscreen", fullscreen)
	cf.save(CFG_PATH)

# ------------------------------------------------------------------ API publica (compatible con el antiguo PerfManager)
func cycle_mode() -> String:
	if auto_mode:
		auto_mode = false
		tier = Tier.BAJO
	elif tier >= Tier.ALTO:
		auto_mode = true
		_bench_done = false
		_bench_t = 0.0
		tier = Tier.MEDIO
	else:
		tier += 1
	_save_cfg()
	_apply(true)
	return mode_text()

func _scale_index(scale: float) -> int:
	for i in SCALE_OPTIONS.size():
		if is_equal_approx(scale, float(SCALE_OPTIONS[i])):
			return i
	return -1

func set_fps_limit(fps: int) -> void:
	if not fps in FPS_OPTIONS:
		return
	fps_limit = fps
	_reset_sample()
	Engine.max_fps = fps_limit
	# At 24 FPS, 60 Hz VSync can force irregular frame steps. Leave VSync for
	# the 60 FPS preset; the explicitly selected low cap owns pacing.
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if fps_limit == 60 else DisplayServer.VSYNC_DISABLED)
	_save_cfg()

func cycle_fps() -> String:
	var index := FPS_OPTIONS.find(fps_limit)
	set_fps_limit(FPS_OPTIONS[posmod(index + 1, FPS_OPTIONS.size())])
	return fps_label()

func fps_label() -> String:
	return "%d FPS" % fps_limit if fps_limit > 0 else "Sin límite de FPS"

func set_render_scale(scale: float) -> void:
	var index := _scale_index(scale)
	if index < 0:
		return
	render_scale = SCALE_OPTIONS[index]
	_reset_sample()
	cur_scale = render_scale
	get_viewport().scaling_3d_scale = cur_scale
	_save_cfg()

func set_fullscreen(on: bool) -> void:
	fullscreen = on
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if on else DisplayServer.WINDOW_MODE_WINDOWED)
	_save_cfg()

func set_hud_mode(mode: int) -> void:
	if mode < 0 or mode >= HUD_NAMES.size():
		return
	hud_mode = mode
	_save_cfg()

func set_hud_minimal(on: bool) -> void:
	set_hud_mode(HudMode.MINIMAL if on else HudMode.COMPLETE)

func toggle_cine() -> String:
	# Compatibility with previous call sites: no blur or resolution change.
	set_fps_limit(60 if fps_limit == 24 else 24)
	return fps_label()

func mode_text() -> String:
	return ("AUTO (%s)" % NAMES[tier]) if auto_mode else NAMES[tier]

func mode_label() -> String:
	return "%s %d%%" % [mode_text(), int(round(cur_scale * 100.0))]

func target_fps() -> float:
	return float(fps_limit) if fps_limit > 0 else 60.0

# ------------------------------------------------------------------ aplicar nivel
func _apply(reset_scale: bool) -> void:
	var t: Dictionary = TIERS[tier]
	if reset_scale:
		cur_cull_dist = float(t["cull"])
	cur_scale = render_scale
	Engine.max_fps = fps_limit
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if fps_limit == 60 else DisplayServer.VSYNC_DISABLED)
	var vp := get_viewport()
	vp.scaling_3d_scale = cur_scale
	vp.msaa_3d = Viewport.MSAA_2X if int(t["msaa"]) >= 2 else Viewport.MSAA_DISABLED
	glow_ok = bool(t["glow"])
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
	_reset_sample()

func _reset_sample() -> void:
	_since_change = 0.0
	_bad_t = 0.0
	_acc_t = 0.0
	_acc_n = 0
	_sample_t = 0.5
	_fps_smooth = target_fps()

# ------------------------------------------------------------------ bucle
func _process(delta: float) -> void:
	if game == null or get_tree().paused:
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
			var active_cam := get_viewport().get_camera_3d()
			var cam: Camera3D = active_cam if is_instance_valid(active_cam) else pl.cam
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
			if _bench_t >= 4.5:
				_bench_done = true
				_choose_tier_from_bench()
		return
	if auto_mode and _since_change >= 2.0:
		_adjust_effects()

func _choose_tier_from_bench() -> void:
	# A capped benchmark can't measure potential headroom. Don't choose a
	# lower tier just because the player selected 24 FPS instead of 60.
	if _fps_smooth < target_fps() * 0.83:
		tier = maxi(Tier.BAJO, tier - 1)
	elif fps_limit == 0 and _fps_smooth >= 52.0 and not OS.has_feature("mobile"):
		tier = Tier.ALTO
	_apply(true)

func _adjust_effects() -> void:
	if _fps_smooth < target_fps() * 0.81:
		_bad_t += 0.5
		if _bad_t >= 6.0 and tier > Tier.BAJO:
			tier -= 1
			_apply(true)
	else:
		_bad_t = 0.0
