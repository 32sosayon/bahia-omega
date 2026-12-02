extends SceneTree
## Run in a temporary XDG_DATA_HOME so this test cannot alter a real player's video settings.

class MockGame extends Node3D:
	var perf_mgr: QualityManager
	var player: Player
	var sun: DirectionalLight3D
	var env: Environment

var _failed: int = 0

func _initialize() -> void:
	_run.call_deferred()

func _assert(value: bool, description: String) -> void:
	if value:
		print("PASS: " + description)
	else:
		_failed += 1
		push_error(description)

func _press(hud: Control, key: Key) -> bool:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = true
	return hud.handle_interface_input(event)

func _run() -> void:
	var game := MockGame.new()
	root.add_child(game)
	var quality := QualityManager.new()
	game.perf_mgr = quality
	quality.game = game
	game.add_child(quality)
	_assert(Engine.max_fps == 24 and is_equal_approx(root.scaling_3d_scale, 1.0), "24 FPS limit and native resolution by default")
	quality.set_fps_limit(60)
	_assert(Engine.max_fps == 60 and is_equal_approx(root.scaling_3d_scale, 1.0), "changing FPS does not change render scale")
	quality.set_render_scale(0.8)
	_assert(Engine.max_fps == 60 and is_equal_approx(root.scaling_3d_scale, 0.8), "changing render scale does not change FPS")
	quality.cycle_mode()
	quality._fps_smooth = 8.0
	quality._choose_tier_from_bench()
	for i in 16:
		quality._adjust_effects()
	_assert(Engine.max_fps == 60 and is_equal_approx(root.scaling_3d_scale, 0.8), "effect tuning and the automatic benchmark preserve both settings")
	var hud: Control = load("res://scripts/gta6_hud.gd").new()
	hud.game = game
	game.add_child(hud)
	var switch_rect: Rect2 = hud._interface_button.get_global_rect()
	_assert(hud.get_viewport_rect().encloses(switch_rect), "the clickable interface switch is inside the viewport")

	_assert(hud.interface_mode() == QualityManager.HudMode.COMPLETE, "full HUD by default")
	_assert(_press(hud, KEY_F9) and hud.is_minimal(), "F9 immediately switches to minimal HUD")
	hud._interface_button.pressed.emit()
	_assert(hud.is_voxel() and not hud.is_minimal(), "the visible button switches from minimal to voxel HUD")
	_assert(_press(hud, KEY_F9) and hud.interface_mode() == QualityManager.HudMode.COMPLETE, "F9 wraps from voxel to complete")
	hud.set_interface(QualityManager.HudMode.VOXEL, false)
	_assert(hud.is_voxel() and "Voxel" in hud._interface_button.text, "direct HUD API updates the current button")

	_assert(_press(hud, KEY_F10) and hud._settings.visible and paused, "F10 opens settings and pauses the game")
	for btn: BaseButton in hud._fps_buttons.get_buttons():
		if btn.get_meta("fps") == 24:
			btn.pressed.emit()
	for btn: BaseButton in hud._scale_buttons.get_buttons():
		if is_equal_approx(float(btn.get_meta("scale")), 1.0):
			btn.pressed.emit()
	_assert(Engine.max_fps == 24 and is_equal_approx(root.scaling_3d_scale, 1.0), "clickable controls independently select 24 FPS and native rendering")
	hud._window_button.pressed.emit()
	_assert(quality.fullscreen and Engine.max_fps == 24 and is_equal_approx(root.scaling_3d_scale, 1.0), "window mode does not change render scale or FPS")
	_assert(_press(hud, KEY_ESCAPE) and not hud._settings.visible and not paused, "Escape closes settings and restores the previous pause state")
	quality.set_hud_mode(QualityManager.HudMode.VOXEL)
	var loaded := QualityManager.new()
	game.add_child(loaded)
	_assert(loaded.hud_mode == QualityManager.HudMode.VOXEL and loaded.fullscreen and loaded.fps_limit == 24 and is_equal_approx(loaded.render_scale, 1.0), "FPS, render scale, window mode and HUD mode persist")
	var legacy := ConfigFile.new()
	legacy.set_value("hud", "minimal", true)
	legacy.save(QualityManager.CFG_PATH)
	var old := QualityManager.new()
	game.add_child(old)
	_assert(old.hud_mode == QualityManager.HudMode.MINIMAL, "old boolean HUD settings migrate to minimal mode")

	game.queue_free()
	print("HUD_GRAPHICS_OK=", _failed == 0)
	quit(_failed)
