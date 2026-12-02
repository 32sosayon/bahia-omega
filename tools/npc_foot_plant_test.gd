extends SceneTree
## Run against locally installed map assets:
## godot --headless --path . --script res://tools/npc_foot_plant_test.gd

const Animator := preload("res://scripts/ped_animator.gd")
const DT := 1.0 / 60.0
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var assets := SAAssets.new(GameData.sa_dir())
	var baseline: GDScript = null
	if ResourceLoader.exists("res://tools/ped_motion_baseline.gd"):
		baseline = load("res://tools/ped_motion_baseline.gd") as GDScript
	for model in ["fam1", "ballas1", "lapd1"]:
		for heading in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1)]:
			for speed: float in [2.0, 9.8]:
				var drift := _stance_drift(assets, model, Animator, heading, speed)
				var prior := _stance_drift(assets, model, baseline, heading, speed) if baseline != null else INF
				print("foot world sliding model=", model, " heading=", heading, " speed=", speed, " m/frame=", drift, " previous=", prior)
				_check(drift < 0.014 and drift < prior, "apoyo reduce el deslizamiento: " + model + " " + str(heading) + " " + str(speed))
		var built := assets.create_skinned_ped(model)
		if built.get("skeleton") == null:
			_check(false, "esqueleto original no disponible")
			continue
		root.add_child(built["root"])
		var animator := Animator.new(built["skeleton"], float(built["side_sign"]), float(built["base_pelvis_y"]))
		for _i in 30:
			animator.update(DT, {"grounded": true})
		animator.update(DT, {"grounded": false, "vertical_speed": -0.7})
		_check(not animator._was_airborne and animator._foot_blend > 0.9, "un borde corto no lanza la animación de salto")
		animator.update(DT, {"grounded": false, "vertical_speed": 5.0})
		_check(animator._was_airborne, "el salto real suelta el apoyo de los pies")
		animator.update(DT, {"grounded": true})
		_check(animator._landing_t > 0.1, "se activa la transición de aterrizaje")
		(built["root"] as Node).free()
	quit(1 if failures else 0)

func _stance_drift(assets: SAAssets, model: String, script: GDScript, heading: Vector2, speed: float) -> float:
	var built := assets.create_skinned_ped(model)
	var rig: Skeleton3D = built.get("skeleton")
	if rig == null:
		return INF
	root.add_child(built["root"])
	var a = script.new(rig, float(built["side_sign"]), float(built["base_pelvis_y"]))
	a.phase = 0.0
	var travel := Vector3(-heading.y, 0, -heading.x)
	var sprint := speed > 7.0
	var previous := Vector3.ZERO
	var was_planted := false
	var error := 0.0
	var count := 0
	for i in 150:
		a.update(DT, {"grounded": true, "mode": "walk", "speed": speed, "sprint": sprint, "travel_forward": heading.x, "travel_side": heading.y})
		var p := rig.get_bone_global_pose(9).origin + travel * (speed * i * DT)
		var step: float = fposmod(a.phase / TAU, 1.0)
		var planted := step > 0.06 and step < (0.40 if sprint else 0.50) and i > 25
		if planted and was_planted:
			error += Vector2(p.x - previous.x, p.z - previous.z).length()
			count += 1
		previous = p
		was_planted = planted
	(built["root"] as Node).free()
	return error / float(count) if count > 0 else INF

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
	else:
		print("PASS: ", message)
