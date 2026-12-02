extends SceneTree

const PedAnim := preload("res://scripts/ped_animator.gd")

class MockGame extends Node3D:
	var player: Player
	var ai_data: RefCounted = null
	var world: Node = null
	var sa_mode := false
	func register_mind(_mind: Node) -> void: pass
	func tracer(_from: Vector3, _to: Vector3, _color: Color) -> void: pass
	func broadcast_crime(_pos: Vector3, _severity: int, _source: Node) -> void: pass
	func wanted() -> int: return 1

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var level := MockGame.new()
	root.add_child(level)
	var hero := Player.new()
	level.add_child(hero)
	hero.set_physics_process(false)
	hero.armor = 0.0
	level.player = hero
	var cop := Mob.new()
	cop.kind = Mob.Kind.COP
	cop.game = level
	level.add_child(cop)
	cop.brain.set_physics_process(false)
	cop.position = Vector3(0.0, 0.0, -2.0)
	var wall := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.4, 2.0, 0.2)
	col.shape = box
	wall.add_child(col)
	wall.position = Vector3(0.0, 1.0, -1.0)
	level.add_child(wall)
	await physics_frame
	await physics_frame

	var before := hero.health
	_check(not cop.shoot_target(hero) and not cop.strike_target(hero, 2.05) and hero.health == before, "la pared protege de disparos y golpes")
	wall.queue_free()
	await physics_frame
	await physics_frame
	_check(cop.shoot_target(hero) and hero.health == before - 7.0, "el NPC causa daño real con línea de visión")
	cop.brain.state = MobBrain.S.CHASE
	cop.brain.target = hero
	cop.brain._melee_or_shoot(2.0)
	before = hero.health
	cop.brain._update_melee(0.08)
	_check(hero.health == before, "el golpe primero tiene preparación")
	cop.brain._update_melee(0.07)
	_check(hero.health == before - 9.0, "el golpe conecta después de la animación")
	cop.brain._update_melee(1.0)
	_check(hero.health == before - 9.0, "el mismo golpe no aplica daño dos veces")
	cop.brain.shoot_cd = 0.0
	cop.brain._melee_or_shoot(2.0)
	hero.position.x = 4.0
	await physics_frame
	await physics_frame
	cop.brain._update_melee(0.15)
	_check(hero.health == before - 9.0, "moverse fuera del alcance evita el golpe")

	var skel := Skeleton3D.new()
	level.add_child(skel)
	for i in 13:
		skel.add_bone("test_%d" % i)
		var pos := Vector3.ZERO
		if i == 4:
			pos = Vector3(0.22, -0.18, 0.0)
		elif i == 6:
			pos = Vector3(-0.19, -0.24, 0.0)
		skel.set_bone_rest(i, Transform3D(Basis.IDENTITY, pos))
	var a := PedAnim.new(skel)
	for _tick in 30:
		a.update(1.0 / 60.0, {"speed": 0.1})
	var rest_angle := skel.get_bone_pose_rotation(7).get_angle()
	for _tick in 60:
		a.update(1.0 / 60.0, {"speed": 2.3})
	var walking_pose := skel.get_bone_pose_rotation(7)
	_check(rest_angle < 0.15 and walking_pose.is_finite(), "reposo estable y marcha finita")
	_check(absf(a._left_arm_drop_adjust) > 0.05 and absf(a._right_arm_drop_adjust) > 0.05, "la caída de cada brazo usa el reposo de su rig")
	var started := a.phase
	a.update(0.10, {"speed": 2.3})
	var walk_phase := fposmod(a.phase - started, TAU * 32.0)
	started = a.phase
	a.update(0.10, {"speed": 5.0})
	var run_phase := fposmod(a.phase - started, TAU * 32.0)
	_check(run_phase > walk_phase, "la cadencia sigue la velocidad")
	if OS.get_cmdline_user_args().has("--original-rigs"):
		var assets := SAAssets.new(GameData.sa_dir())
		for model in ["fam1", "ballas1", "lapd1"]:
			var built := assets.create_skinned_ped(model)
			var rig: Skeleton3D = built.get("skeleton", null)
			_check(rig != null, "carga del esqueleto original: " + model)
			if rig == null:
				if built.has("root"):
					(built["root"] as Node).free()
				continue
			level.add_child(built["root"])
			var anim := PedAnim.new(rig, float(built["side_sign"]), float(built["base_pelvis_y"]))
			for _tick in 30:
				anim.update(1.0 / 60.0, {"speed": 2.10, "travel_forward": 0.8, "travel_side": 0.6})
			var valid := true
			for bone in 13:
				valid = valid and rig.get_bone_global_pose(bone).is_finite()
			_check(valid, "marcha lateral finita con rig y piel originales: " + model)
	level.free()
	if _failures == 0:
		print("NPC_ANIMATION_AND_COMBAT_OK")
	quit(1 if _failures else 0)

var _failures := 0
func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)
	else:
		print("PASS: ", message)
