extends SceneTree
## godot --headless --path . --script tools/night_test.gd

func _initialize() -> void:
	_check.call_deferred()

func _check() -> void:
	var game: Node = load("res://main.tscn").instantiate()
	root.add_child(game)
	# Exercise both the night preset and midnight in the dynamic cycle.
	game._apply_visual_preset(2)
	var env: Environment = game.env
	var ok: bool = (game.visual_preset_name == "NOCHE NATURAL"
		and env.ambient_light_source == Environment.AMBIENT_SOURCE_COLOR
		and env.ambient_light_energy >= 0.42 and not env.glow_enabled)
	game.visual_preset_idx = 1
	game.tod = 0.0
	game._update_dynamic_daynight(0.0)
	ok = ok and game.is_night_or_dusk() and env.ambient_light_energy >= 0.42
	ok = ok and game.sun.rotation.x < 0.0 and not env.glow_enabled
	# Check the daytime transition remains distinct and the noon light is stronger.
	var night_energy: float = game.sun.light_energy
	game.tod = 0.5
	game._update_dynamic_daynight(0.0)
	ok = ok and not game.is_night_or_dusk() and game.sun.light_energy > night_energy
	print("NIGHT_TEST_OK=", ok)
	game.queue_free()
	quit(0 if ok else 1)
