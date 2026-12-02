class_name Mob
extends CharacterBody3D
## Living San Andreas NPC powered by real 3D GPU-skinned GTA SA peds (SkinPLG 0x0116),
## PedAnimator, bone-attached 3D weapons & glowing smartphones, NPCMind consciousness,
## and GTA 6-style MobBrain behavior driven by real GTA SA pedstats.dat & Decision/*.ped.

const PedAnimatorScript := preload("res://scripts/ped_animator.gd")

enum Kind { CIVIL, COP, DOG, THIEF, GANG_A, GANG_B, DANCER, GROVE, BALLAS, VAGOS, AZTECAS, TRIADS }

const FACTION_MODELS := {
	Kind.GROVE:   ["fam1", "fam2", "fam3"],
	Kind.BALLAS:  ["ballas1", "ballas2", "ballas3"],
	Kind.GANG_A:  ["ballas1", "ballas2", "ballas3"],
	Kind.VAGOS:   ["lsv1", "lsv2", "lsv3"],
	Kind.GANG_B:  ["lsv1", "lsv2", "lsv3"],
	Kind.AZTECAS: ["vla1", "vla2", "vla3"],
	Kind.TRIADS:  ["triada", "triadb"],
	Kind.COP:     ["lapd1", "sfpd1", "csher"],
	Kind.THIEF:   ["bmycr", "wmybmx", "sbmyst"],
	Kind.DANCER:  ["bfyri", "hfyst", "bmydj", "hmyst"],
	Kind.CIVIL:   ["bmyri", "omyst", "wmybmx", "bfyri", "hfyst", "bmydj", "wmyst", "hmyst", "bmycr", "sbmyst"]
}

const FEMALE_MODELS := ["bfyri", "hfyst", "hmyst"]
# Extra archetypes are only taken if their exact skinned asset exists locally.
const EXTRA_MODELS := {
	Kind.CIVIL: ["bmybe", "wmybe", "hmybe", "bfybe", "hfybe", "wfybe", "bmybu", "wmybu", "hmybu", "bfybu", "hfybu", "wfybu", "wfypro", "swfyri", "swmyri", "bmybar", "swmotr1", "swmotr2"],
	Kind.COP: ["lvpd1", "lapdm1", "sheriff", "swat"],
	Kind.DANCER: ["vbfycrp", "vbfyst2", "vwfywa2", "wfybe", "bfybe", "hfybe"],
	Kind.THIEF: ["bmypol1", "wmycr", "hmycm", "bmycr"],
}
const STREET_WARDROBE := [
	["#344b65", "#34302c", "#7e756b"], ["#61715c", "#272d33", "#443b34"],
	["#924b3d", "#373740", "#56524b"], ["#a48758", "#293746", "#3f362d"],
	["#5b6270", "#645746", "#373638"], ["#d1c4a5", "#2d4f48", "#67533e"],
	["#4d6366", "#464345", "#47403d"], ["#806777", "#4a4e5a", "#756757"],
	["#5a5141", "#2e414f", "#473e36"], ["#a8aba1", "#4b4644", "#453d39"],
	["#67505a", "#3f454a", "#6e655a"], ["#43594e", "#5b534a", "#454440"],
]
static var _model_candidates_cache: Dictionary = {}


const FACTION_COLOR := {
	Kind.GROVE:   Color(0.18, 0.85, 0.30),
	Kind.BALLAS:  Color(0.74, 0.22, 0.92),
	Kind.GANG_A:  Color(0.74, 0.22, 0.92),
	Kind.VAGOS:   Color(0.98, 0.82, 0.14),
	Kind.GANG_B:  Color(0.98, 0.82, 0.14),
	Kind.AZTECAS: Color(0.14, 0.86, 0.92),
	Kind.TRIADS:  Color(0.92, 0.24, 0.22),
	Kind.COP:     Color(0.22, 0.54, 1.00),
	Kind.THIEF:   Color(1.00, 0.42, 0.14),
	Kind.DANCER:  Color(1.00, 0.36, 0.76),
	Kind.CIVIL:   Color(0.88, 0.90, 0.92),
	Kind.DOG:     Color(0.75, 0.56, 0.34)
}

var kind: int = Kind.CIVIL
var model_name: String = "bmyri"
var health: float = 75.0
var speed: float = 1.8
var has_gun: bool = false
var weapon_name: String = ""
var colors: Array = []
var body_root: Node3D
var ped_holder: Node3D
var animator: RefCounted = null
var gun_node: MeshInstance3D = null
var phone_node: MeshInstance3D = null
var game: Node
var brain: MobBrain
var mind: NPCMind
var human: Humanoid = null
var look: Dictionary = {}
var _dead: bool = false
var _death_t: float = 0.0

static var ragdolls: Array = []

func setup(p_kind: int, p_game: Node) -> void:
	kind = p_kind
	game = p_game

func role_key() -> String:
	match kind:
		Kind.COP: return "cop"
		Kind.GROVE: return "grove"
		Kind.BALLAS, Kind.GANG_A: return "ballas"
		Kind.VAGOS, Kind.GANG_B: return "vagos"
		Kind.AZTECAS: return "aztecas"
		Kind.TRIADS: return "triads"
		Kind.THIEF: return "thief"
		Kind.DANCER: return "dancer"
	return "norm"

func is_gang() -> bool:
	return kind in [Kind.GROVE, Kind.BALLAS, Kind.GANG_A, Kind.VAGOS, Kind.GANG_B, Kind.AZTECAS, Kind.TRIADS]

func is_rival_of(other_kind: int) -> bool:
	if kind == Kind.GROVE:
		return other_kind in [Kind.BALLAS, Kind.GANG_A, Kind.VAGOS, Kind.GANG_B]
	if kind in [Kind.BALLAS, Kind.GANG_A]:
		return other_kind in [Kind.GROVE, Kind.VAGOS, Kind.GANG_B, Kind.AZTECAS]
	if kind in [Kind.VAGOS, Kind.GANG_B]:
		return other_kind in [Kind.GROVE, Kind.BALLAS, Kind.GANG_A, Kind.AZTECAS]
	if kind == Kind.AZTECAS:
		return other_kind in [Kind.BALLAS, Kind.GANG_A, Kind.VAGOS, Kind.GANG_B]
	return false

func _ready() -> void:
	collision_layer = 16
	collision_mask = 1 | 4
	floor_snap_length = 0.45
	floor_max_angle = deg_to_rad(52)
	add_to_group("creature")
	add_to_group("mob")
	if kind == Kind.COP:
		add_to_group("cop")

	var rng := RandomNumberGenerator.new()
	rng.randomize()

	body_root = Node3D.new()
	add_child(body_root)

	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	var assets: SAAssets = game.world.assets if (game != null and game.get("world") != null and game.world.get("assets") != null) else null

	if kind == Kind.DOG:
		health = 45.0
		speed = 2.6
		cap.radius = 0.30
		cap.height = 0.80
		cs.rotation.x = PI * 0.5
		cs.position.y = 0.40
		look = {"female": false, "height": 0.9}
		_build_dog(rng)
	else:
		var mlist := available_model_names(kind, assets)
		# Alternate local, skinned citizens with a bounded street wardrobe that
		# varies haircut, skin tone, cloth, and body. Factions keep their uniform.
		var procedural := mlist.is_empty() or ((kind == Kind.CIVIL or kind == Kind.DANCER) and rng.randf() < 0.28)
		model_name = "" if procedural else _pick_urban_model(mlist, rng)
		var is_fem: bool = model_name in FEMALE_MODELS or model_name.begins_with("wfy") or model_name.begins_with("bfy") or model_name.begins_with("hfy") or model_name.begins_with("swfy") or model_name.begins_with("vbfy") or model_name.begins_with("vwfy")
		var h_scale: float = rng.randf_range(0.95, 1.05)
		var b_scale: float = rng.randf_range(0.95, 1.05)
		look = {"female": is_fem, "height": 1.75 * h_scale}
		cap.radius = 0.34
		cap.height = 1.75 * h_scale
		cs.position.y = cap.height * 0.5

		match kind:
			Kind.COP:
				health = 110.0; speed = 2.0; has_gun = true; weapon_name = "colt45"
			Kind.GROVE, Kind.BALLAS, Kind.GANG_A, Kind.VAGOS, Kind.GANG_B, Kind.AZTECAS, Kind.TRIADS:
				health = 95.0; speed = 2.1; has_gun = true
				weapon_name = "micro_uzi" if rng.randf() < 0.55 else ("ak47" if rng.randf() < 0.35 else "colt45")
			Kind.THIEF:
				health = 65.0; speed = 3.5; has_gun = false
			Kind.DANCER:
				health = 60.0; speed = 1.6; has_gun = false
			_:
				health = 70.0; speed = rng.randf_range(1.45, 2.25); has_gun = false

		ped_holder = Node3D.new()
		ped_holder.rotation.y = PI   # GTA skinned peds face -Z; rotate PI so local +Z is forward
		body_root.add_child(ped_holder)

		var built: Dictionary = {}   # peds reales con piel (modelos y texturas de gamedata/sa); si faltan, Humanoid
		if assets != null and not model_name.is_empty():
			built = assets.create_skinned_ped(model_name)
			if not built.is_empty() and built.get("skeleton") == null:
				(built["root"] as Node).free()
				built.clear()
		if not built.is_empty():
			var ped_node: Node3D = built["root"]
			ped_node.scale = Vector3(b_scale, h_scale, b_scale)
			ped_holder.add_child(ped_node)
			var skel: Skeleton3D = built.get("skeleton", null)
			if skel != null:
				animator = PedAnimatorScript.new(skel, float(built.get("side_sign", 1.0)), float(built.get("base_pelvis_y", 0.93)))
				var hand_att := BoneAttachment3D.new()
				hand_att.bone_name = "b_6"
				skel.add_child(hand_att)
				# Small, softly lit display for witness/filming/calling states
				phone_node = MeshInstance3D.new()
				var pbm := BoxMesh.new()
				pbm.size = Vector3(0.08, 0.15, 0.02)
				var pmat := StandardMaterial3D.new()
				pmat.albedo_color = Color(0.23, 0.26, 0.29)
				pmat.emission_enabled = true
				pmat.emission = Color(0.31, 0.36, 0.42)
				pmat.emission_energy_multiplier = 0.30
				pbm.material = pmat
				phone_node.mesh = pbm
				phone_node.position = Vector3(0.02, -0.22, -0.05)
				phone_node.visible = false
				hand_att.add_child(phone_node)
				# Real 3D GTA SA weapon
				if has_gun and weapon_name != "":
					var wm := assets.get_weapon_mesh(weapon_name)
					if wm != null:
						gun_node = MeshInstance3D.new()
						gun_node.mesh = wm
						gun_node.scale = Vector3(0.68, 0.68, 0.68)
						gun_node.rotation = Vector3(0.0, PI * 0.5, 0.0)
						gun_node.position = Vector3(0.02, -0.22, -0.06)
						gun_node.visible = false
						hand_att.add_child(gun_node)
		else:
			look = _street_look(kind, rng)
			cap.height = float(look["height"])
			cs.position.y = cap.height * 0.5
			human = Humanoid.new()
			body_root.add_child(human)
			human.build_from(look)

		if assets != null:
			body_root.add_child(assets.create_contact_shadow(0.42, 0.42, 0.48))

	cs.shape = cap
	add_child(cs)
	attach_brain()

static func available_model_names(role: int, assets: SAAssets) -> PackedStringArray:
	if assets == null:
		return PackedStringArray()
	var key := "%s:%d" % [assets.data_dir, role]
	if _model_candidates_cache.has(key):
		return _model_candidates_cache[key]
	var base: Array = FACTION_MODELS.get(role, FACTION_MODELS[Kind.CIVIL]).duplicate()
	base.append_array(EXTRA_MODELS.get(role, []))
	var valid := PackedStringArray()
	for name in base:
		if not valid.has(name) and FileAccess.file_exists(assets.data_dir.path_join("models/ped_%s.json" % name)):
			valid.append(name)
	_model_candidates_cache[key] = valid
	return valid

func _pick_urban_model(candidates: PackedStringArray, rng: RandomNumberGenerator) -> String:
	var usage: Dictionary = {}
	for n in get_tree().get_nodes_in_group("mob"):
		if n != self and n is Mob and not n.dead_flag() and not n.model_name.is_empty():
			usage[n.model_name] = int(usage.get(n.model_name, 0)) + 1
	var choices := PackedStringArray()
	var min_used := 1 << 24
	for name in candidates:
		var count: int = int(usage.get(name, 0))
		if count < min_used:
			min_used = count
			choices.clear()
		if count == min_used:
			choices.append(name)
	return choices[rng.randi_range(0, choices.size() - 1)] if not choices.is_empty() else ""

static func _street_look(role: int, rng: RandomNumberGenerator) -> Dictionary:
	var result := Humanoid.random_look(role)
	if role in [Kind.CIVIL, Kind.DANCER, Kind.THIEF]:
		var outfit: Array = STREET_WARDROBE[rng.randi_range(0, STREET_WARDROBE.size() - 1)]
		result["top"] = Color(outfit[0])
		result["bottom"] = Color(outfit[1])
		result["shoes"] = Color(outfit[2])
		result["hat_color"] = Color(outfit[1]).lightened(0.1)
		result["glasses"] = rng.randf() < 0.15
		if role == Kind.THIEF:
			result["top"] = result["top"].darkened(0.32)
			result["bottom"] = result["bottom"].darkened(0.30)
	return result

func _build_dog(rng: RandomNumberGenerator) -> void:
	var furs: Array[Color] = [Color(0.55, 0.38, 0.2), Color(0.18, 0.16, 0.14), Color(0.88, 0.82, 0.72)]
	var fur: Color = furs[rng.randi() % 3]
	colors = [fur, fur.darkened(0.3), fur]
	_part(Vector3(0.36, 0.34, 0.8), Vector3(0, 0.5, 0), fur)
	_part(Vector3(0.3, 0.3, 0.32), Vector3(0, 0.72, 0.48), fur)
	_part(Vector3(0.14, 0.12, 0.18), Vector3(0, 0.66, 0.68), fur.darkened(0.4))
	for sx in [-0.12, 0.12]:
		for sz in [-0.28, 0.28]:
			_part(Vector3(0.1, 0.34, 0.1), Vector3(sx, 0.17, sz), fur.darkened(0.2))
	_part(Vector3(0.06, 0.06, 0.3), Vector3(0, 0.7, -0.5), fur)

func _part(size: Vector3, pos: Vector3, col: Color) -> void:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.88
	b.material = mat
	m.mesh = b
	m.position = pos
	body_root.add_child(m)

func dead_flag() -> bool:
	return _dead

func set_prop_state(show_gun: bool, show_phone: bool) -> void:
	if gun_node != null:
		gun_node.visible = show_gun and not _dead
	elif human != null and human.gun != null:
		human.gun.visible = show_gun and not _dead
	if phone_node != null:
		phone_node.visible = show_phone and not show_gun and not _dead

func attach_brain() -> void:
	mind = NPCMind.new()
	add_child(mind)
	brain = MobBrain.new()
	add_child(brain)
	set_physics_process(false)

func _combat_target(tgt: Node3D) -> Node3D:
	if tgt is Player and is_instance_valid((tgt as Player).car):
		return (tgt as Player).car
	return tgt

func _combat_ray(from: Vector3, to: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to, 1 | 4 | 8 | 16, [get_rid()])
	q.hit_from_inside = true
	return get_world_3d().direct_space_state.intersect_ray(q)

func strike_target(tgt: Node3D, reach: float) -> bool:
	if _dead or not is_instance_valid(tgt):
		return false
	var body := _combat_target(tgt)
	var offset := body.global_position - global_position
	if absf(offset.y) > 1.1 or Vector2(offset.x, offset.z).length() > reach:
		return false
	var from := global_position + Vector3.UP * 0.95
	var to := body.global_position + Vector3.UP * 0.95
	var hit := _combat_ray(from, to)
	if not hit.is_empty() and hit["collider"] != body:
		return false
	var dir := offset.normalized()
	if body is Player:
		(body as Player).damage(9.0, dir)
	elif body is Mob and body != self:
		(body as Mob).damage(10.0, dir * 2.0, self)
	elif body is Car:
		(body as Car).damage(5.0)
	else:
		return false
	return true

func shoot_target(tgt: Node3D) -> bool:
	if _dead or not is_instance_valid(tgt):
		return false
	var body := _combat_target(tgt)
	var from := global_position + Vector3(0, 1.33, 0)
	var center := body.global_position + Vector3.UP * (0.45 if body is Car else 1.10)
	var offset := center - from
	if offset.length_squared() < 0.04:
		return false
	var direct := _combat_ray(from, center)
	if not direct.is_empty() and direct["collider"] != body:
		return false
	if animator != null:
		animator.trigger_recoil()
	# Most shots should connect at close range, but there is still room to
	# evade as distance increases. Spread is perpendicular to the aim line.
	var direction := offset.normalized()
	var right := direction.cross(Vector3.UP).normalized()
	var spread: float = clampf(offset.length() * 0.014, 0.07, 0.44)
	var to := center + right * randf_range(-spread, spread) + Vector3.UP * randf_range(-spread, spread) * 0.52
	var shot := (to - from).normalized()
	var hit := _combat_ray(from, from + shot * 44.0)
	var end := from + shot * 44.0
	if not hit.is_empty():
		end = hit["position"]
		var c = hit["collider"]
		if c is Mob and c != self:
			(c as Mob).damage(15.0, shot * 3.0, self)
		elif c is Player:
			(c as Player).damage(7.0, shot)
		elif c is Car:
			(c as Car).damage(8.0)
	if game != null:
		game.tracer(from, end, Color(1.0, 0.82, 0.32))
		if game.has_method("play_sfx"):
			var pl: Node3D = game.get("player")
			if pl != null and pl.global_position.distance_to(global_position) < 48.0:
				game.play_sfx("smg" if weapon_name == "micro_uzi" else "pistol", -12.0, randf_range(0.90, 1.12))
		game.broadcast_crime(global_position, 1, self)
	return true

func panic(from: Vector3, dur: float = 6.5) -> void:
	if kind == Kind.COP or _dead:
		return
	if brain != null:
		brain.look_pos = from
		brain.state = MobBrain.S.FLEE
		brain.t = dur

func on_explosion(center: Vector3, radius: float, power: float) -> void:
	var off := global_position - center
	var d: float = off.length()
	if d < radius:
		damage((1.0 - d / radius) * power * 9.0, off.normalized() * power * (1.0 - d / radius) + Vector3(0, power * 0.4, 0))
	elif d < radius * 4.5:
		panic(center, 8.0)

func hit_by_vehicle(vel: Vector3, _car: Node) -> void:
	damage(vel.length() * 9.5, vel * 1.15 + Vector3(0, vel.length() * 0.35, 0))

func damage(amount: float, impulse: Vector3 = Vector3.ZERO, source: Node3D = null) -> void:
	if _dead:
		return
	health -= amount
	if animator != null:
		var flat_imp := Vector3(impulse.x, 0.0, impulse.z)
		if flat_imp.length_squared() > 0.25:
			var loc := body_root.global_transform.basis.inverse() * flat_imp.normalized()
			animator.trigger_stagger(Vector2(loc.x, loc.z), 0.55 if amount > 20.0 else 0.35)
		else:
			animator.trigger_flinch()
	elif human != null:
		human.flinch()
	if game != null and game.get("physics_mod") != null:
		game.physics_mod.spawn_impact_sparks(global_position + Vector3(0, 1.15, 0), Color(0.95, 0.20, 0.16))
	if brain != null:
		var flat := Vector3(impulse.x, 0, impulse.z)
		brain.knock = flat.limit_length(7.5) * 0.9
		# Interrupt 911 call if hurt!
		if brain.state == MobBrain.S.PHONE:
			brain.state = MobBrain.S.FLEE
			brain.t = 7.0
	var attacker: Node3D = source if is_instance_valid(source) else (game.player if game != null and game.has_method("player_hostile_recent") and game.player_hostile_recent() else null)
	if mind != null and health > 0.0:
		mind.hurt_by(attacker)
		mind.say(mind.line("hit" if not is_gang() and kind != Kind.COP else "angry"), 2.5)
	if brain != null and health > 0.0 and attacker != null:
		brain.react_to_attacker(attacker)
	else:
		panic(global_position - impulse.normalized() * 3.0)
	if health <= 0.0:
		die(impulse)

func die(impulse: Vector3) -> void:
	if _dead:
		return
	_dead = true
	set_prop_state(false, false)
	if mind != null and mind.speech != null:
		mind.speech.visible = false
	if game != null:
		game.on_mob_killed(self)
	if animator != null:
		# Clean realistic knockdown collapse on the skinned 3D ped!
		for c in get_children():
			if c is CollisionShape3D:
				(c as CollisionShape3D).set_deferred("disabled", true)
		set_physics_process(true)
		_death_t = 7.0
		return
	if human != null:
		var xf := Transform3D(Basis(Vector3.UP, body_root.rotation.y), global_position)
		Mob._register(Humanoid.make_ragdoll(get_parent(), xf, look, impulse))
	queue_free()

func _physics_process(delta: float) -> void:
	if _dead and animator != null:
		animator.update(delta, {"dead": true, "speed": 0.0})
		_death_t -= delta
		if _death_t <= 0.0:
			queue_free()

static func _register(holder: Node3D) -> void:
	ragdolls.append(holder)
	while ragdolls.size() > 4:
		var old = ragdolls.pop_front()
		if is_instance_valid(old):
			old.queue_free()
	holder.get_tree().create_timer(12.0).timeout.connect(func():
		if is_instance_valid(holder):
			ragdolls.erase(holder)
			holder.queue_free())
