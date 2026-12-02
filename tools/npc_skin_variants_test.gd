extends SceneTree

class BareMob extends Mob:
	func _ready() -> void:
		add_to_group("mob")

var fails := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var assets := SAAssets.new(GameData.sa_dir())
	var options := Mob.available_model_names(Mob.Kind.CIVIL, assets)
	_check(options.size() >= 10 and options.has("bfyri") and options.has("wmybmx"), "usa los modelos civiles originales instalados")
	var uniforms := Mob.available_model_names(Mob.Kind.COP, assets)
	_check(uniforms.has("lapd1") and not uniforms.has("wmybmx"), "los policías conservan su selección de uniformes")
	_check(Mob.available_model_names(Mob.Kind.CIVIL, SAAssets.new("res://gamedata_missing_123")).is_empty(), "no intenta cargar modelos inexistentes")
	var rng := RandomNumberGenerator.new()
	rng.seed = 14028
	var selected := BareMob.new()
	root.add_child(selected)
	var duplicate := BareMob.new()
	duplicate.model_name = "skin_common"
	root.add_child(duplicate)
	for _i in 24:
		_check(selected._pick_urban_model(PackedStringArray(["skin_common", "skin_unused"]), rng) == "skin_unused", "prioriza modelos que no están presentes cerca")
	var colorways: Dictionary = {}
	for _i in 84:
		var style := Mob._street_look(Mob.Kind.CIVIL, rng)
		colorways[(style["top"] as Color).to_html()] = true
	_check(colorways.size() >= 10, "variedad de vestuario procedural")
	root.remove_child(selected)
	selected.free()
	root.remove_child(duplicate)
	duplicate.free()
	if fails == 0:
		print("URBAN_SKIN_VARIANTS_OK")
	quit(1 if fails > 0 else 0)

func _check(ok: bool, line: String) -> void:
	if ok:
		print("PASS: ", line)
	else:
		fails += 1
		push_error(line)
