extends Node
## Adaptive 60 FPS Performance Controller for Intel UHD / low-end GPUs.
## Dynamically manages viewport 3D resolution scaling (DRS), camera far clip,
## frustum+distance sector culling radius, and post-processing budget.

enum Mode { AUTO_60, TURBO_MAX, QUALITY }

const MODE_NAMES := ["AUTO 60 FPS", "TURBO MAX FPS", "CALIDAD ALTA"]

var mode: int = Mode.AUTO_60
var target_fps: float = 58.0
var cur_scale: float = 0.72
var cur_cull_dist: float = 128.0
var cur_draw_calls: int = 0
var _sample_t: float = 0.0
var _cull_t: float = 0.0
var _fps_smooth: float = 45.0

var game: Node3D = null

func _ready() -> void:
	_apply_mode_defaults()

func cycle_mode() -> String:
	mode = (mode + 1) % 3
	_apply_mode_defaults()
	return MODE_NAMES[mode]

func mode_label() -> String:
	return "%s (%d%%)" % [MODE_NAMES[mode], int(round(cur_scale * 100.0))]

func _apply_mode_defaults() -> void:
	match mode:
		Mode.AUTO_60:
			cur_scale = 0.72
			cur_cull_dist = 132.0
		Mode.TURBO_MAX:
			cur_scale = 0.58
			cur_cull_dist = 96.0
		Mode.QUALITY:
			cur_scale = 0.92
			cur_cull_dist = 175.0
	_push_viewport_scale()

func _push_viewport_scale() -> void:
	var vp := get_viewport()
	if vp != null:
		vp.scaling_3d_scale = clampf(cur_scale, 0.50, 1.0)

func _process(delta: float) -> void:
	if game == null:
		return
	var fps_now: float = float(Engine.get_frames_per_second())
	if fps_now > 1.0:
		_fps_smooth = lerpf(_fps_smooth, fps_now, minf(1.0, delta * 3.0))

	# Fast camera-based sector culling ("solo se renderice donde estoy yo") every 0.09s
	_cull_t -= delta
	if _cull_t <= 0.0:
		_cull_t = 0.09
		var pl: Player = game.get("player")
		var world_ref = game.get("world")
		if pl != null and pl.cam != null and world_ref != null and world_ref.has_method("cull_for_camera"):
			var cam_pos := pl.cam.global_position
			var cam_fwd := -pl.cam.global_transform.basis.z
			world_ref.cull_for_camera(cam_pos, cam_fwd, cur_cull_dist)
			pl.cam.far = clampf(cur_cull_dist + 85.0, 165.0, 320.0)

	# Adaptive DRS & draw-call monitor every 0.45s
	_sample_t -= delta
	if _sample_t <= 0.0:
		_sample_t = 0.45
		cur_draw_calls = int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		if mode == Mode.AUTO_60:
			if _fps_smooth < 42.0:
				cur_scale = maxf(0.40, cur_scale - 0.05)
				cur_cull_dist = maxf(80.0, cur_cull_dist - 10.0)
			elif _fps_smooth < 54.0:
				cur_scale = maxf(0.52, cur_scale - 0.02)
				cur_cull_dist = maxf(90.0, cur_cull_dist - 4.0)
			elif _fps_smooth > 58.0:
				cur_scale = minf(0.95, cur_scale + 0.02)
				cur_cull_dist = minf(165.0, cur_cull_dist + 5.0)
			_push_viewport_scale()
			var env_ref: Environment = game.get("env")
			if env_ref != null and _fps_smooth < 40.0 and env_ref.glow_enabled:
				env_ref.glow_enabled = false
