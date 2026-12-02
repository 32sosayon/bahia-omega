class_name MobBrain
extends Node
## Next-gen GTA 6 behaviour brain for every San Andreas NPC:
## Vision cone + hearing + GTA SA Decision/*.ped weights + smartphone witness filming & 911 calls,
## oncoming vehicle dodge reflexes, Grove Street recruitable allies, tactical gang wars,
## LSPD escalation, reactive head tracking, and Intel UHD distance-LOD throttling.

enum S { WANDER, IDLE, FLEE, HANDS_UP, PHONE, FILM, FIGHT, CHASE, INVESTIGATE, DANCE, CHAT, FOLLOW }

var knock := Vector3.ZERO
var chat_partner: Mob = null
var chat_line_t: float = 0.0
var idle_anim: String = "idle"
var warn_cd: float = 0.0
var errand_cd: float = 0.0

var mob: Mob
var game: Node
var state: int = S.WANDER
var t: float = 0.0
var bravery: float = 0.5
var dir := Vector3.FORWARD
var target: Node3D = null
var follow_leader: Node3D = null
var look_pos := Vector3.ZERO
var phone_t: float = 0.0
const MELEE_REACH := 2.05
const MELEE_WINDUP := 0.14
var shoot_cd: float = 0.0
var _melee_t := 0.0
var _melee_pose := 0.0
var _melee_target: Node3D
var _anim_velocity := Vector3.ZERO
var _move_velocity := Vector3.ZERO
var think_cd: float = 0.0
var lane_turn_cd: float = 0.0
var _tick_mod: int = 0
var _turn_rate: float = 0.0
var _walk_style: String = "walk"   # "walk", "text", "jog"
var _admire_cd: float = 0.0
var net_node: int = -1
var net_prev: int = -1

func _ready() -> void:
	mob = get_parent() as Mob
	game = mob.game
	_tick_mod = randi() % 3
	if mob.kind == Mob.Kind.CIVIL:
		var r_st: float = randf()
		if r_st < 0.24:
			_walk_style = "text"
		elif r_st < 0.36:
			_walk_style = "jog"
			mob.speed = randf_range(3.0, 3.6)
	var prof: Dictionary = mob.mind.ai_profile if mob.mind != null else {}
	bravery = clampf(1.0 - float(prof.get("fear", 0.45)) + randf_range(-0.15, 0.15), 0.10, 0.98)
	if mob.kind == Mob.Kind.COP:
		bravery = 1.0
	elif mob.is_gang():
		bravery = 0.94
	elif mob.kind == Mob.Kind.THIEF:
		bravery = 0.30
	if mob.kind == Mob.Kind.DANCER:
		state = S.DANCE
		look_pos = mob.global_position
	else:
		_new_walk()
	mob.add_to_group("brain")

func recruit_follow(leader: Node3D) -> void:
	follow_leader = leader
	state = S.FOLLOW
	t = 999.0
	mob.has_gun = true
	if mob.mind != null:
		mob.mind.say(mob.mind.line("recruit"), 3.5)

func notice(pos: Vector3, severity: int, perp: Node3D) -> void:
	if mob.dead_flag():
		return
	var d: float = mob.global_position.distance_to(pos)
	var prof: Dictionary = mob.mind.ai_profile if mob.mind != null else {}
	var witness_bias: float = float(prof.get("witness_bias", 0.45))
	var flee_bias: float = float(prof.get("flee_bias", 0.45))

	match mob.kind:
		Mob.Kind.COP:
			if d < 95.0 and state != S.CHASE and state != S.FIGHT:
				if game.wanted() > 0 or severity >= 2:
					look_pos = pos
					state = S.INVESTIGATE
					t = 14.0
					if mob.mind != null:
						mob.mind.say(mob.mind.line("cop_inspect"), 3.0)
		Mob.Kind.GROVE:
			if state == S.FOLLOW and perp == follow_leader:
				return
			if perp != null and perp != game.player and d < 32.0:
				target = perp
				state = S.FIGHT
				t = 14.0
		Mob.Kind.BALLAS, Mob.Kind.GANG_A, Mob.Kind.VAGOS, Mob.Kind.GANG_B, Mob.Kind.AZTECAS, Mob.Kind.TRIADS:
			if perp != null and d < 30.0 and state in [S.WANDER, S.IDLE]:
				target = perp
				state = S.FIGHT
				t = 12.0
		Mob.Kind.DOG:
			if d < 40.0:
				state = S.FLEE
				t = 6.0
				look_pos = pos
		_:
			if d > 48.0:
				return
			var in_sight: bool = _can_see(pos)
			var mind := mob.mind
			if mind != null:
				mind.remember("crime", pos, perp, severity)
			if severity >= 3 or d < 11.0:
				if randf() < flee_bias + 0.25 or bravery < 0.65:
					state = S.FLEE
					t = randf_range(5.5, 9.5)
					look_pos = pos
					if mind != null:
						mind.say(mind.line("panic"))
				else:
					state = S.PHONE
					t = 4.5
					phone_t = 2.8
					look_pos = pos
					if mind != null:
						mind.say(mind.line("phone"), 3.5)
			elif in_sight and state in [S.WANDER, S.IDLE, S.DANCE, S.CHAT]:
				var roll: float = randf()
				if roll < witness_bias * 0.55 and d > 8.0:
					# GTA 6 social witness: pulls out smartphone to film the chaos!
					state = S.FILM
					t = randf_range(4.5, 7.5)
					look_pos = pos
					if mind != null:
						mind.say(mind.line("film"), 3.5)
				elif roll < witness_bias + 0.20:
					state = S.PHONE
					phone_t = 2.8
					t = 5.0
					look_pos = pos
					if mind != null:
						mind.say(mind.line("phone"), 3.5)
				else:
					state = S.HANDS_UP
					t = 3.5
					look_pos = pos
					if mind != null:
						mind.say(mind.line("hands"))

func react_to_attacker(attacker: Node3D) -> void:
	var mind := mob.mind
	look_pos = attacker.global_position
	var brave: bool = mind != null and float(mind.traits.get("courage", 0.4)) > 0.65 and float(mind.traits.get("agree", 0.5)) < 0.5
	if mob.kind == Mob.Kind.COP or brave or mob.is_gang():
		target = attacker
		state = S.FIGHT if mob.has_gun else S.CHASE
		t = 14.0
		if mind != null:
			mind.say(mind.line("angry"), 3.0)
	else:
		state = S.FLEE
		t = randf_range(6.0, 10.0)

func _can_see(p: Vector3) -> bool:
	var to := p - mob.global_position
	to.y = 0.0
	if to.length() > 34.0:
		return false
	var fwd := Vector3(sin(mob.body_root.rotation.y), 0, cos(mob.body_root.rotation.y))
	return fwd.dot(to.normalized()) > 0.12 or to.length() < 6.5

func _physics_process(delta: float) -> void:
	if mob.dead_flag():
		return
	var pl: Node3D = game.player if game != null else null
	var dist_p: float = mob.global_position.distance_to(pl.global_position) if pl != null else 0.0
	# AI decisions have a distance budget; collision and gravity must still run
	# every tick. Skipping the full body update slows and jerks distant walkers.
	t -= delta
	shoot_cd -= delta
	think_cd -= delta
	lane_turn_cd -= delta
	warn_cd -= delta
	errand_cd -= delta
	_admire_cd = maxf(0.0, _admire_cd - delta)
	if mob.mind != null:
		mob.mind.update(delta)
	if think_cd <= 0.0 and (dist_p <= 28.0 or state in [S.CHASE, S.FIGHT] or (Engine.get_physics_frames() % 3) == _tick_mod):
		# Distant NPCs think half as often — saves ~50% AI CPU beyond 28m
		think_cd = 0.55 if dist_p > 28.0 else 0.30
		_think()

	var move := Vector3.ZERO
	var face_dir := Vector3.ZERO
	var show_gun: bool = false
	var show_phone: bool = false

	match state:
		S.WANDER:
			if game.sa_mode and mob.kind != Mob.Kind.DOG and game.ped_net != null and not game.ped_net.is_empty():
				_follow_sidewalk()
			move = dir * mob.speed
			face_dir = dir
			show_phone = (_walk_style == "text")
			_avoid_obstacles()
			if t <= 0.0:
				if mob.mind != null and mob.mind.path.size() > 0:
					t = 8.0
				elif randf() < 0.32 and mob.kind != Mob.Kind.DOG:
					state = S.IDLE
					idle_anim = "phone" if randf() < 0.35 else "idle"
					t = randf_range(3.0, 8.0)
				else:
					_new_walk()
		S.IDLE:
			show_phone = (idle_anim == "phone")
			if t <= 0.0:
				_new_walk()
		S.CHAT:
			if chat_partner == null or not is_instance_valid(chat_partner) or chat_partner.dead_flag():
				_new_walk()
			else:
				face_dir = chat_partner.global_position - mob.global_position
				chat_line_t -= delta
				if chat_line_t <= 0.0 and mob.mind != null:
					chat_line_t = randf_range(2.6, 4.0)
					if chat_partner.mind == null or chat_partner.mind.speech_t <= 0.0:
						mob.mind.say(mob.mind.line("chat"), 3.0)
				if t <= 0.0:
					if mob.mind != null and chat_partner.mind != null and randf() < 0.6:
						mob.mind.gossip_to(chat_partner.mind)
					_new_walk()
		S.FOLLOW:
			show_gun = true
			if follow_leader == null or not is_instance_valid(follow_leader):
				_new_walk()
			else:
				var to_l := follow_leader.global_position - mob.global_position
				to_l.y = 0.0
				var dl: float = to_l.length()
				if dl > 0.2:
					dir = to_l.normalized()
					face_dir = dir
				if dl > 7.5:
					move = dir * 6.2
				elif dl > 3.5:
					move = dir * 3.2
		S.FLEE:
			var away := mob.global_position - look_pos
			away.y = 0.0
			dir = away.normalized() if away.length() > 0.1 else dir
			move = dir * (6.2 if mob.kind != Mob.Kind.DOG else 8.0)
			face_dir = dir
			_avoid_obstacles()
			if t <= 0.0:
				_new_walk()
				if mob.kind == Mob.Kind.CIVIL and randf() < 0.45:
					state = S.PHONE
					phone_t = 2.8
					t = 4.2
		S.HANDS_UP:
			face_dir = look_pos - mob.global_position
			if t <= 0.0:
				_new_walk()
		S.PHONE:
			show_phone = true
			face_dir = look_pos - mob.global_position
			phone_t -= delta
			if phone_t <= 0.0 and phone_t > -delta:
				game.on_witness_call(mob.global_position)
			if t <= 0.0:
				_new_walk()
		S.FILM:
			show_phone = true
			face_dir = look_pos - mob.global_position
			if t <= 0.0:
				_new_walk()
		S.INVESTIGATE:
			show_gun = (mob.kind == Mob.Kind.COP)
			var to := look_pos - mob.global_position
			to.y = 0.0
			if to.length() > 3.2:
				move = to.normalized() * 5.2
				face_dir = to
			if t <= 0.0:
				_new_walk()
		S.CHASE:
			show_gun = _can_shoot() and _melee_pose <= 0.0
			if target == null or not is_instance_valid(target):
				_new_walk()
			else:
				var to2 := target.global_position - mob.global_position
				to2.y = 0.0
				var d2: float = to2.length()
				face_dir = to2
				if d2 > (5.0 if _can_shoot() else 1.4):
					move = to2.normalized() * 5.6
				_melee_or_shoot(d2)
				if warn_cd <= 0.0 and mob.mind != null and mob.kind == Mob.Kind.COP and d2 < 26.0:
					warn_cd = 6.0
					mob.mind.say(mob.mind.line("cop_warn"), 2.8)
				if t <= 0.0 or d2 > 62.0:
					_new_walk()
		S.FIGHT:
			show_gun = _can_shoot() and _melee_pose <= 0.0
			if target == null or not is_instance_valid(target) or (target is Mob and (target as Mob).dead_flag()):
				target = null
				if follow_leader != null and is_instance_valid(follow_leader):
					state = S.FOLLOW
					t = 999.0
				else:
					_new_walk()
			else:
				var to3 := target.global_position - mob.global_position
				to3.y = 0.0
				var d3: float = to3.length()
				face_dir = to3
				if not _can_shoot():
					if d3 > 1.4:
						move = to3.normalized() * 4.0
				elif d3 > 15.0:
					move = to3.normalized() * 4.4
				elif d3 > MELEE_REACH and d3 < 5.5:
					move = -to3.normalized() * 2.0
				elif d3 > MELEE_REACH:
					move = to3.normalized().rotated(Vector3.UP, PI * 0.5) * 1.7
				_melee_or_shoot(d3)
				if warn_cd <= 0.0 and mob.mind != null:
					warn_cd = randf_range(4.5, 7.5)
					mob.mind.say(mob.mind.line("gang"), 2.4)
				if t <= 0.0:
					if follow_leader != null and is_instance_valid(follow_leader):
						state = S.FOLLOW
						t = 999.0
					else:
						_new_walk()
		S.DANCE:
			if mob.global_position.distance_to(look_pos) > 3.0:
				move = (look_pos - mob.global_position).normalized() * 1.6

	_update_melee(delta)
	if _melee_pose > 0.0:
		show_gun = false
		move *= 0.35
	mob.set_prop_state(show_gun, show_phone)

	_move_velocity = _move_velocity.move_toward(move, (12.0 if move.length_squared() > 0.01 else 16.0) * delta)
	mob.velocity.x = _move_velocity.x + knock.x
	mob.velocity.z = _move_velocity.z + knock.z
	knock = knock.move_toward(Vector3.ZERO, 16.0 * delta)
	if mob.is_on_floor():
		mob.velocity.y = -0.5
	else:
		mob.velocity.y = maxf(mob.velocity.y - 19.6 * delta, -24.0)
	mob.move_and_slide()

	_turn_rate = 0.0
	if face_dir.length() > 0.1 and state != S.DANCE:
		var prev_y: float = mob.body_root.rotation.y
		mob.body_root.rotation.y = lerp_angle(prev_y, atan2(face_dir.x, face_dir.z), minf(1.0, delta * 9.0))
		_turn_rate = wrapf(mob.body_root.rotation.y - prev_y, -PI, PI) / maxf(0.001, delta)

	# Reactive GTA 6 head tracking + GPU-skinned PedAnimator update (60 FPS LOD!)
	if dist_p < 46.0:
		var head_yaw: float = 0.0
		var head_pitch: float = 0.0
		if pl != null and dist_p < 11.0 and dist_p > 0.4 and state in [S.WANDER, S.IDLE, S.CHAT]:
			var to_p := pl.global_position - mob.global_position
			var wyaw: float = atan2(to_p.x, to_p.z)
			head_yaw = wrapf(wyaw - mob.body_root.rotation.y, -PI, PI)
			head_pitch = clampf(to_p.y * 0.12, -0.35, 0.35)
		var real := mob.get_real_velocity()
		_anim_velocity = _anim_velocity.lerp(Vector3(real.x, 0.0, real.z), 1.0 - exp(-12.0 * delta))
		var hspd: float = _anim_velocity.length()
		var travel := _anim_velocity.normalized()
		var forward := mob.body_root.global_basis.z
		var side := mob.body_root.global_basis.x
		var aname: String = _anim_name()
		var is_2h: bool = mob.weapon_name in ["ak47", "chromegun", "m4"]
		if mob.animator != null:
			mob.animator.update(delta, {
				"speed": hspd,
				"mode": aname,
				"sprint": hspd > 4.5 and state in [S.FLEE, S.FOLLOW, S.WANDER, S.CHASE, S.FIGHT, S.INVESTIGATE],
				"travel_forward": forward.dot(travel),
				"travel_side": side.dot(travel),
				"grounded": mob.is_on_floor(),
				"vertical_speed": mob.velocity.y,
				"aiming": aname == "aim",
				"holding_gun": show_gun,
				"two_handed": is_2h,
				"turn_rate": _turn_rate,
				"head_yaw": head_yaw,
				"head_pitch": head_pitch
			})
		elif mob.human != null:
			mob.human.animate(delta, hspd, aname, {"punch_progress": 1.0 - _melee_pose / 0.30, "air": not mob.is_on_floor(), "vertical_speed": mob.velocity.y, "travel_forward": forward.dot(travel), "travel_side": side.dot(travel), "turn": _turn_rate})

	if mob.global_position.y < -22.0:
		mob.queue_free()

func _anim_name() -> String:
	match state:
		S.WANDER:
			return _walk_style
		S.INVESTIGATE, S.FOLLOW:
			return "walk"
		S.FLEE:
			return "flee"
		S.IDLE:
			return idle_anim
		S.HANDS_UP:
			return "hands_up"
		S.PHONE:
			return "phone"
		S.FILM:
			return "film"
		S.CHAT:
			return "talk"
		S.DANCE:
			return "dance"
		S.CHASE, S.FIGHT:
			if _melee_pose > 0.0:
				return "punch"
			if _can_shoot() and is_instance_valid(target) and mob.global_position.distance_to(target.global_position) < 32.0:
				return "aim"
			return "walk"
	return "idle"

func _start_chat(o: Mob) -> void:
	for pair in [[mob, o], [o, mob]]:
		var a: Mob = pair[0]
		var other: Mob = pair[1]
		a.brain.state = S.CHAT
		a.brain.chat_partner = other
		a.brain.t = randf_range(7.0, 11.0)
		a.brain.chat_line_t = 0.5 if a == mob else 2.5
		a.mind.chat_cd = 42.0
		a.mind.needs["social"] = 0.0
	mob.mind.say(mob.mind.line("greet"), 2.5)

func start_on_net(n: int) -> void:
	net_node = n
	net_prev = -1

func _follow_sidewalk() -> void:
	var net: PathNet = game.ped_net
	var mind := mob.mind
	if mind != null:
		if mind.arrived():
			mind.clear_route()
			state = S.IDLE
			t = randf_range(5.0, 12.0)
			idle_anim = "phone" if randf() < 0.4 else "idle"
			if mind.activity == "tienda" and randf() < 0.5:
				mind.say(mind.line("shop"), 3.0)
			errand_cd = 3.0
			return
		if mind.path.size() > 0:
			var wp: int = mind.next_waypoint()
			if wp >= 0:
				var wto := net.pos[wp] - mob.global_position
				wto.y = 0.0
				if wto.length() < 1.6:
					mind.advance_waypoint()
				elif wto.length() > 0.05:
					dir = wto.normalized()
				return
		elif errand_cd <= 0.0:
			errand_cd = 10.0
			if mind.plan_errand():
				return
	if net_node < 0 or net_node >= net.count:
		net_node = net.nearest(mob.global_position, 60.0)
		net_prev = -1
		if net_node < 0:
			return
	var to := net.pos[net_node] - mob.global_position
	to.y = 0.0
	if to.length() < 1.5:
		var nxt: int = net.pick_next(net_node, net_prev, dir)
		net_prev = net_node
		net_node = nxt if nxt >= 0 else net_node
		to = net.pos[net_node] - mob.global_position
		to.y = 0.0
	if to.length() > 0.05:
		dir = to.normalized()

func _new_walk() -> void:
	state = S.WANDER
	t = randf_range(4.5, 11.0)
	if mob.mind != null:
		mob.mind.clear_route()
		errand_cd = 1.5
	if game.sa_mode and mob.kind != Mob.Kind.DOG and game.ped_net != null:
		net_node = game.ped_net.nearest(mob.global_position, 60.0)
		net_prev = -1
		return
	var dirs := [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]
	dir = dirs[randi() % 4] if mob.kind != Mob.Kind.DOG else Vector3(randf() - 0.5, 0, randf() - 0.5).normalized()

func _avoid_obstacles() -> void:
	if mob.is_on_wall() and lane_turn_cd <= 0.0:
		lane_turn_cd = 0.65
		dir = dir.rotated(Vector3.UP, [PI * 0.5, -PI * 0.5, PI][randi() % 3])

func _think() -> void:
	var pl: Player = game.player
	# GTA 6 oncoming vehicle dodge reflex!
	for v in get_tree().get_nodes_in_group("car"):
		var cv := v as Car
		if cv != null and cv.linear_velocity.length() > 6.0:
			var to_me := mob.global_position - cv.global_position
			to_me.y = 0.0
			if to_me.length() < 7.2 and to_me.normalized().dot(cv.linear_velocity.normalized()) > 0.50:
				var side := Vector3(-cv.linear_velocity.z, 0.0, cv.linear_velocity.x).normalized()
				dir = side if randf() < 0.5 else -side
				if mob.is_on_floor():
					mob.velocity.y = 4.6
				if state != S.FOLLOW:
					state = S.FLEE
					t = 3.5
					look_pos = cv.global_position
				if mob.mind != null:
					mob.mind.say(mob.mind.line("dodge_car"), 2.4)
				return

	match mob.kind:
		Mob.Kind.COP:
			if state in [S.WANDER, S.IDLE, S.INVESTIGATE] and game.wanted() > 0 and not pl.dead:
				if mob.global_position.distance_to(pl.global_position) < 75.0:
					state = S.CHASE
					target = pl
					t = 25.0
			elif state == S.CHASE and game.wanted() == 0:
				_new_walk()
		Mob.Kind.GROVE, Mob.Kind.BALLAS, Mob.Kind.GANG_A, Mob.Kind.VAGOS, Mob.Kind.GANG_B, Mob.Kind.AZTECAS, Mob.Kind.TRIADS:
			if state in [S.WANDER, S.IDLE, S.FOLLOW]:
				var foe := _nearest_enemy(32.0)
				if foe != null:
					target = foe
					state = S.FIGHT
					t = 16.0
		Mob.Kind.THIEF:
			if state != S.FLEE:
				state = S.FLEE
				t = 25.0
				look_pos = target.global_position if target != null and is_instance_valid(target) else pl.global_position
			elif target != null and is_instance_valid(target):
				look_pos = target.global_position
		Mob.Kind.CIVIL:
			# Interruptible 911 call: aiming a gun at a witness calling 911 forces them to hang up!
			if state == S.PHONE and not pl.dead and pl.aiming and mob.global_position.distance_to(pl.global_position) < 15.0:
				state = S.HANDS_UP
				t = 5.0
				phone_t = -99.0
				look_pos = pl.global_position
				if mob.mind != null:
					mob.mind.say(mob.mind.line("cancel_911"), 3.2)
				return
			# GTA 6 supercar admirer: civilians whip out phones to film exotic cars!
			if state in [S.WANDER, S.IDLE] and _admire_cd <= 0.0 and pl.car != null and is_instance_valid(pl.car):
				if str(pl.car.spec.get("style", "")) == "super" and pl.car.speed_kmh() < 35.0:
					if mob.global_position.distance_to(pl.global_position) < 13.0 and _can_see(pl.global_position):
						_admire_cd = 32.0
						state = S.FILM
						t = 5.5
						look_pos = pl.global_position
						if mob.mind != null:
							mob.mind.say(mob.mind.line("admire_car"), 3.4)
						return
			if state == S.WANDER and not pl.dead and pl.car == null and pl.aiming:
				if mob.global_position.distance_to(pl.global_position) < 16.0 and _can_see(pl.global_position):
					state = S.HANDS_UP if bravery < 0.55 else S.PHONE
					phone_t = 2.6
					t = 4.2
					look_pos = pl.global_position
					game.add_heat(0.8)
					if mob.mind != null:
						mob.mind.say(mob.mind.line("hands" if state == S.HANDS_UP else "phone"), 3.0)
			var mind := mob.mind
			if mind != null and state in [S.WANDER, S.IDLE] and not pl.dead and mind.recalls_player_crime():
				if mob.global_position.distance_to(pl.global_position) < 22.0 and _can_see(pl.global_position):
					state = S.FLEE
					t = 8.0
					look_pos = pl.global_position
					mind.say(mind.line("recognize"), 3.0)
			elif mind != null and state in [S.WANDER, S.IDLE] and mind.chat_cd <= 0.0 and float(mind.traits.get("extra", 0.5)) > 0.35:
				for n in get_tree().get_nodes_in_group("brain"):
					var o := n as Mob
					if o == null or o == mob or o.kind != Mob.Kind.CIVIL or o.brain == null or o.mind == null or o.dead_flag():
						continue
					if o.brain.state in [S.WANDER, S.IDLE] and o.mind.chat_cd <= 0.0 and o.global_position.distance_to(mob.global_position) < 3.4:
						_start_chat(o)
						break
			# ── Panic contagion: see a fleeing NPC nearby → catch the panic ──
			if state in [S.WANDER, S.IDLE] and bravery < 0.72:
				for n in get_tree().get_nodes_in_group("mob"):
					var o := n as Mob
					if o == null or o == mob or o.dead_flag() or o.brain == null:
						continue
					if o.brain.state == S.FLEE and o.global_position.distance_to(mob.global_position) < 9.0:
						state = S.FLEE
						t = randf_range(5.0, 9.0)
						look_pos = o.brain.look_pos
						if mind != null:
							mind.say(mind.line("flee"), 2.4)
						break
			# ── High chaos ambiance: when city is on fire civilians get jittery ──
			if state in [S.WANDER, S.IDLE] and game != null and int(game.get("chaos")) > 60 and randf() < 0.08:
				state = S.FLEE
				t = randf_range(4.0, 7.0)
				look_pos = pl.global_position if pl != null else mob.global_position + dir * 10.0

func _nearest_enemy(r: float) -> Node3D:
	var best: Node3D = null
	var bd: float = r
	for n in get_tree().get_nodes_in_group("mob"):
		var m := n as Mob
		if m == null or m == mob or m.dead_flag():
			continue
		if mob.is_rival_of(m.kind):
			var d: float = m.global_position.distance_to(mob.global_position)
			if d < bd:
				bd = d
				best = m
	return best

func _can_shoot() -> bool:
	return mob.has_gun and (mob.is_gang() or (mob.kind == Mob.Kind.COP and game != null and game.wanted() >= 2))

func _melee_or_shoot(d: float) -> void:
	if shoot_cd > 0.0 or not is_instance_valid(target):
		return
	if d <= MELEE_REACH:
		if absf(target.global_position.y - mob.global_position.y) > 1.1:
			return
		shoot_cd = 0.82
		_melee_t = MELEE_WINDUP
		_melee_pose = 0.30
		_melee_target = target
		if mob.animator != null:
			mob.animator.trigger_punch()
	elif d < 32.0 and _can_shoot():
		if mob.shoot_target(target):
			shoot_cd = randf_range(0.80, 1.55)
		else:
			shoot_cd = 0.25

func _update_melee(delta: float) -> void:
	_melee_pose = maxf(_melee_pose - delta, 0.0)
	if _melee_t <= 0.0:
		return
	if state not in [S.CHASE, S.FIGHT] or not is_instance_valid(_melee_target) or _melee_target != target:
		_melee_t = 0.0
		_melee_target = null
		return
	_melee_t = maxf(_melee_t - delta, 0.0)
	if _melee_t <= 0.0:
		mob.strike_target(_melee_target, MELEE_REACH)
		_melee_target = null
