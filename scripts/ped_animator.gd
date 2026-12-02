extends RefCounted
## Mathematically calibrated 13-bone GPU-skinned PedAnimator for GTA San Andreas rigs:
## [0:Pelvis, 1:Spine, 2:Head, 3:L_UA, 4:L_FA, 5:R_UA, 6:R_FA, 7:L_Th, 8:L_Ca, 9:L_Ft, 10:R_Th, 11:R_Ca, 12:R_Ft]
## Verified bind pose: rest arms angle ~55 deg outward from torso -> DROP_Z = 0.78 rad brings arms
## cleanly down to hips. In model space (-Z forward), +X rotation swings hanging limbs FORWARD (-Z),
## and -X rotation bends knees/swings limbs BACKWARD (+Z).
## Includes Euphoria-style directional hit-stagger, 3-hit melee combo, 1H/2H weapon aim,
## walk-n-text, viral smartphone filming, 911 call, surrender, dance, crouch, roll & realistic fall.

const DROP_Z := 0.78   # Brings 55-deg rest A-pose arms naturally down beside hips!

var skel: Skeleton3D
var side_sign: float = 1.0
var base_pelvis_y: float = 0.93
var phase: float = 0.0
var punch_timer: float = 0.0
var punch_combo: int = 0
var recoil: float = 0.0
var flinch_t: float = 0.0
var stagger_t: float = 0.0
var stagger_dir := Vector2.ZERO
var roll_timer: float = 0.0
var _cur_rot: Array[Vector3] = []
var _cur_pelvis_y: float = 0.93
var _left_arm_drop_adjust: float = 0.0
var _right_arm_drop_adjust: float = 0.0

func _init(p_skel: Skeleton3D, p_side_sign: float = 1.0, p_base_pelvis_y: float = 0.93) -> void:
	skel = p_skel
	side_sign = p_side_sign
	base_pelvis_y = p_base_pelvis_y
	_cur_pelvis_y = p_base_pelvis_y
	phase = randf() * TAU
	for i in 13:
		_cur_rot.append(Vector3.ZERO)
	# Immediately apply natural relaxed arms-down posture on spawn (zero A-pose frame 1!)
	_cur_rot[3] = Vector3(0.06, 0.0, DROP_Z * side_sign)
	_cur_rot[4] = Vector3(0.20, 0.0, 0.0)
	_cur_rot[5] = Vector3(0.06, 0.0, -DROP_Z * side_sign)
	_cur_rot[6] = Vector3(0.20, 0.0, 0.0)
	if skel != null and skel.get_bone_count() >= 13:
		_left_arm_drop_adjust = _calibrated_drop(4, DROP_Z * side_sign) - DROP_Z * side_sign
		_right_arm_drop_adjust = _calibrated_drop(6, -DROP_Z * side_sign) + DROP_Z * side_sign
		_cur_rot[3].z += _left_arm_drop_adjust
		_cur_rot[5].z += _right_arm_drop_adjust
		_apply_immediate()

func _calibrated_drop(forearm: int, fallback: float) -> float:
	# Rigs reset their joint rest bases to identity. Use the actual elbow
	# direction for the upper-arm roll instead of one angle for every model.
	var arm := skel.get_bone_rest(forearm).origin
	if arm.y > -0.03 or absf(arm.x) < 0.03:
		return fallback
	var desired := atan2(-arm.x, -arm.y)
	return clampf(desired, -1.30, 1.30)

func trigger_punch() -> void:
	punch_timer = 0.30
	punch_combo = (punch_combo + 1) % 3

func trigger_recoil() -> void:
	recoil = 1.0

func trigger_flinch() -> void:
	flinch_t = 0.28

func trigger_stagger(local_hit_dir: Vector2, dur: float = 0.58) -> void:
	stagger_t = dur
	stagger_dir = local_hit_dir.normalized() if local_hit_dir.length_squared() > 0.01 else Vector2(0.0, 1.0)
	flinch_t = maxf(flinch_t, 0.25)

func trigger_roll() -> void:
	roll_timer = 0.42

func _apply_immediate() -> void:
	if skel == null or skel.get_bone_count() < 13:
		return
	for i in 13:
		skel.set_bone_pose_rotation(i, Quaternion.from_euler(_cur_rot[i]))

func update(dt: float, state: Dictionary) -> void:
	if skel == null or skel.get_bone_count() < 13:
		return
	var s: float = side_sign
	var spd: float = float(state.get("speed", 0.0))
	var mode: String = str(state.get("mode", "idle"))
	var sprint: bool = bool(state.get("sprint", false)) or mode == "run" or mode == "flee"
	var grounded: bool = bool(state.get("grounded", true))
	var aiming: bool = bool(state.get("aiming", false)) or mode == "aim"
	var holding_gun: bool = bool(state.get("holding_gun", false))
	var two_handed: bool = bool(state.get("two_handed", false))
	var crouching: bool = bool(state.get("crouching", false)) or mode == "crouch"
	var dead_pose: bool = bool(state.get("dead", false)) or mode == "dead"
	var turn_rate: float = float(state.get("turn_rate", 0.0))
	var target_head_yaw: float = clampf(float(state.get("head_yaw", 0.0)), -0.95, 0.95)
	var target_head_pitch: float = clampf(float(state.get("head_pitch", 0.0)), -0.45, 0.45)

	var is_moving: bool = spd > 0.20
	var weight := smoothstep(0.17, 1.25, spd)
	var forward := clampf(float(state.get("travel_forward", 1.0)), -1.0, 1.0)
	var side := clampf(float(state.get("travel_side", 0.0)), -1.0, 1.0)
	var stride := lerpf(1.26, 2.65, smoothstep(2.2, 6.0, spd))
	var rate: float = TAU * spd / stride if is_moving else (5.8 if mode == "dance" else 1.85)
	phase = fposmod(phase + dt * rate, TAU * 32.0)
	if punch_timer > 0.0:
		punch_timer = maxf(0.0, punch_timer - dt)
	if recoil > 0.0:
		recoil = maxf(0.0, recoil - dt * 8.0)
	if flinch_t > 0.0:
		flinch_t = maxf(0.0, flinch_t - dt)
	if stagger_t > 0.0:
		stagger_t = maxf(0.0, stagger_t - dt)
	if roll_timer > 0.0:
		roll_timer = maxf(0.0, roll_timer - dt)

	var pel_y: float = base_pelvis_y
	var pel_rot := Vector3.ZERO
	var spine := Vector3.ZERO
	var head := Vector3(target_head_pitch, target_head_yaw, 0.0)

	# Natural relaxed baseline (arms hanging smoothly alongside body, slight elbow softness)
	var l_ua := Vector3(0.06, 0.0, DROP_Z * s)
	var l_fa := Vector3(0.22, 0.0, 0.0)
	var r_ua := Vector3(0.06, 0.0, -DROP_Z * s)
	var r_fa := Vector3(0.22, 0.0, 0.0)
	var l_th := Vector3.ZERO
	var l_ca := Vector3.ZERO
	var l_ft := Vector3.ZERO
	var r_th := Vector3.ZERO
	var r_ca := Vector3.ZERO
	var r_ft := Vector3.ZERO

	if dead_pose:
		# Natural flat collapse sprawl on asphalt
		pel_y = 0.18
		pel_rot = Vector3(-1.52, 0.0, 0.12)
		spine = Vector3(0.10, 0.08, -0.06)
		head = Vector3(0.18, 0.35, 0.12)
		l_ua = Vector3(0.32, 0.0, 0.25 * s)
		l_fa = Vector3(0.45, 0.0, 0.0)
		r_ua = Vector3(0.22, 0.0, -0.35 * s)
		r_fa = Vector3(0.35, 0.0, 0.0)
		l_th = Vector3(0.14, 0.0, 0.16)
		l_ca = Vector3(-0.22, 0.0, 0.0)
		r_th = Vector3(-0.08, 0.0, -0.18)
		r_ca = Vector3(-0.14, 0.0, 0.0)
	elif roll_timer > 0.0:
		var u: float = 1.0 - (roll_timer / 0.42)
		pel_y = base_pelvis_y - 0.38
		pel_rot.x = u * TAU
		spine.x = 0.55
		l_th.x = 1.05; l_ca.x = -1.25
		r_th.x = 1.05; r_ca.x = -1.25
		l_ua = Vector3(0.95, 0.0, (DROP_Z - 0.1) * s)
		r_ua = Vector3(0.95, 0.0, -(DROP_Z - 0.1) * s)
		l_fa.x = 0.9; r_fa.x = 0.9
	elif not grounded:
		# Athletic airborne tuck
		pel_y = base_pelvis_y - 0.06
		spine.x = 0.14
		l_th.x = 0.62; l_ca.x = -0.82
		r_th.x = 0.24; r_ca.x = -0.45
		l_ua = Vector3(0.55, 0.0, (DROP_Z - 0.22) * s)
		r_ua = Vector3(0.42, 0.0, -(DROP_Z - 0.22) * s)
		l_fa.x = 0.52; r_fa.x = 0.48
	elif mode == "hands_up":
		# Surrender: both hands raised clearly forward & overhead, nervous tremble
		var shiv: float = sin(phase * 3.8) * 0.05
		pel_y = base_pelvis_y - 0.04
		spine.x = -0.06
		head.y += sin(phase * 1.1) * 0.20
		l_ua = Vector3(2.25 + shiv, 0.0, (DROP_Z - 0.48) * s)
		l_fa = Vector3(0.55, 0.0, 0.0)
		r_ua = Vector3(2.25 - shiv, 0.0, -(DROP_Z - 0.48) * s)
		r_fa = Vector3(0.55, 0.0, 0.0)
	elif mode == "phone":
		# Calling 911 / talking on smartphone raised to right ear
		var nod: float = sin(phase * 1.6) * 0.06
		spine.x = 0.05
		head.x += nod
		head.z = 0.08 * s
		r_ua = Vector3(1.18, 0.26 * s, -(DROP_Z - 0.10) * s)
		r_fa = Vector3(1.52, 0.0, 0.0)
		l_ua = Vector3(0.24 + nod * 1.6, 0.0, DROP_Z * s)
		l_fa = Vector3(0.48, 0.0, 0.0)
	elif mode == "film":
		# GTA 6 viral witness / supercar admirer: holding glowing smartphone forward with both hands!
		var sway: float = sin(phase * 1.3) * 0.07
		spine.x = 0.06
		spine.y = sway
		head.x += -0.05
		r_ua = Vector3(1.18, 0.28 * s, -(DROP_Z - 0.08) * s)
		r_fa = Vector3(0.85, 0.0, 0.0)
		l_ua = Vector3(1.14, -0.28 * s, (DROP_Z - 0.08) * s)
		l_fa = Vector3(0.88, 0.0, 0.0)
	elif mode == "dance":
		var b1: float = sin(phase * 1.8)
		var b2: float = cos(phase * 0.9)
		pel_y = base_pelvis_y - 0.05 + absf(b1) * 0.09
		pel_rot.z = b2 * 0.08
		spine.y = b2 * 0.30
		spine.z = b1 * 0.14
		head.x += absf(b1) * 0.14
		l_ua = Vector3(1.45 + b1 * 0.45, 0.0, (DROP_Z - 0.35) * s)
		l_fa = Vector3(0.82 + b2 * 0.24, 0.0, 0.0)
		r_ua = Vector3(1.45 - b1 * 0.45, 0.0, -(DROP_Z - 0.35) * s)
		r_fa = Vector3(0.82 - b2 * 0.24, 0.0, 0.0)
		l_th.x = maxf(0.0, b1) * 0.36
		l_ca.x = -maxf(0.0, b1) * 0.48
		r_th.x = maxf(0.0, -b1) * 0.36
		r_ca.x = -maxf(0.0, -b1) * 0.48
	elif mode == "talk" and not is_moving:
		var g1: float = sin(phase * 1.55)
		var g2: float = cos(phase * 1.05)
		spine.x = g2 * 0.05
		spine.y = g1 * 0.09
		head.x += g1 * 0.09
		r_ua = Vector3(0.55 + g1 * 0.28, 0.12 * s, -(DROP_Z - 0.05) * s)
		r_fa = Vector3(0.78 + g2 * 0.22, 0.0, 0.0)
		l_ua = Vector3(0.28 - g2 * 0.18, -0.08 * s, DROP_Z * s)
		l_fa = Vector3(0.48, 0.0, 0.0)
	elif crouching:
		var cr: float = sin(phase * 0.9) * 0.022
		pel_y = base_pelvis_y - 0.30 + cr
		spine.x = 0.26
		l_th.x = 0.85; r_th.x = 0.85
		l_ca.x = -0.98; r_ca.x = -0.98
		if is_moving:
			var spc: float = sin(phase) * 0.42
			l_th.x += spc; r_th.x -= spc
		l_ua = Vector3(0.42, 0.0, DROP_Z * s)
		r_ua = Vector3(0.42, 0.0, -DROP_Z * s)
		l_fa.x = 0.65; r_fa.x = 0.65
	elif mode == "flee" and is_moving:
		# Panicked sprint with pumping arms and frantic glances
		var sp: float = sin(phase)
		var cp: float = cos(phase)
		pel_y = base_pelvis_y + absf(sp) * 0.085
		l_th.x = -sp * 0.92; r_th.x = sp * 0.92
		l_ca.x = -maxf(0.0, -cp) * 1.08; r_ca.x = -maxf(0.0, cp) * 1.08
		spine.x = 0.26
		head.y += sin(phase * 0.45) * 0.32
		l_ua = Vector3(0.85 + sp * 0.65, 0.0, (DROP_Z - 0.14) * s)
		r_ua = Vector3(0.85 - sp * 0.65, 0.0, -(DROP_Z - 0.14) * s)
		l_fa.x = 1.15; r_fa.x = 1.15
	elif is_moving:
		# Realistic fluid walk / jog / sprint stride!
		var amp: float = lerpf(0.37, 0.74, smoothstep(2.2, 6.0, spd)) * weight
		var sp: float = sin(phase)
		var cp: float = cos(phase)
		pel_y = base_pelvis_y + (absf(sp) - 0.5) * (0.070 if sprint else 0.035) * weight
		pel_rot.z = (sp * 0.035 - side * 0.055) * weight
		l_th.x = -sp * amp * forward
		r_th.x = sp * amp * forward
		l_th.z = sp * amp * 0.60 * side
		r_th.z = -sp * amp * 0.60 * side
		var knee := (0.90 if sprint else 0.52) * weight
		l_ca.x = -maxf(0.0, -cp) * knee
		r_ca.x = -maxf(0.0, cp) * knee
		l_ft.x = maxf(0.0, sp) * 0.22
		r_ft.x = maxf(0.0, -sp) * 0.22
		spine.x = 0.20 if sprint else 0.06
		spine.y = -sp * (0.16 if sprint else 0.08)
		spine.z = clampf(turn_rate * 0.065, -0.15, 0.15)
		if mode == "text":
			# Walk-and-text smartphone pose (GTA 6 sidewalk life!)
			head.x = 0.32
			r_ua = Vector3(0.75, 0.24 * s, -(DROP_Z - 0.05) * s)
			r_fa = Vector3(0.95, 0.0, 0.0)
			l_ua = Vector3(0.72, -0.24 * s, (DROP_Z - 0.05) * s)
			l_fa = Vector3(0.95, 0.0, 0.0)
		else:
			var arm_amp: float = (0.73 if sprint else 0.37) * weight
			l_ua = Vector3(sp * arm_amp + (0.18 if sprint else 0.04), 0.0, (DROP_Z - (0.06 if sprint else 0.0)) * s)
			r_ua = Vector3(-sp * arm_amp + (0.18 if sprint else 0.04), 0.0, -(DROP_Z - (0.06 if sprint else 0.0)) * s)
			l_fa.x = (1.05 if sprint else 0.26) + maxf(0.0, sp) * (0.28 if sprint else 0.22)
			r_fa.x = (1.05 if sprint else 0.26) + maxf(0.0, -sp) * (0.28 if sprint else 0.22)
	else:
		# Living GTA 6 idle: gentle breath, subtle hip weight shift, slight head curiosity
		var br: float = sin(phase)
		var shift: float = sin(phase * 0.5)
		pel_rot.z = shift * 0.03
		spine.x = br * 0.025
		spine.y = shift * 0.04
		head.x -= br * 0.02
		head.y += shift * 0.06
		l_ua = Vector3(0.06 + br * 0.03, 0.0, (DROP_Z + br * 0.02) * s)
		r_ua = Vector3(0.06 - br * 0.03, 0.0, -(DROP_Z + br * 0.02) * s)
		l_fa.x = 0.22
		r_fa.x = 0.22
		l_th.z = 0.03; r_th.z = -0.03

	# Upper-body weapon aim / low-ready carry / 3-hit melee combo (ALL +X FORWARD!)
	if not dead_pose and roll_timer <= 0.0 and mode != "hands_up" and mode != "phone" and mode != "film":
		if aiming or (holding_gun and recoil > 0.05):
			spine.y = -0.22 if two_handed else -0.14
			spine.x = 0.08
			r_ua = Vector3(1.46 + recoil * 0.24, 0.08 * s, -(DROP_Z - 0.04) * s)
			r_fa.x = 0.16 + recoil * 0.14
			if two_handed:
				l_ua = Vector3(1.22 + recoil * 0.12, -0.38 * s, (DROP_Z - 0.10) * s)
				l_fa.x = 0.58
			else:
				l_ua = Vector3(1.28 + recoil * 0.10, -0.28 * s, (DROP_Z - 0.08) * s)
				l_fa.x = 0.34
		elif holding_gun and not sprint:
			# Crisp tactical low-ready carry (weapon angled safely forward-down)
			r_ua = Vector3(0.58, 0.10 * s, -(DROP_Z - 0.04) * s)
			r_fa.x = 0.72
			if two_handed:
				l_ua = Vector3(0.62, -0.26 * s, (DROP_Z - 0.06) * s)
				l_fa.x = 0.78
		elif punch_timer > 0.0 or mode == "punch":
			var p: float = sin((punch_timer / 0.30) * PI) if punch_timer > 0.0 else absf(sin(phase * 1.8))
			if punch_combo == 0:
				# Right cross forward
				r_ua = Vector3(1.62 * p, 0.15 * s, -(DROP_Z - 0.10) * s)
				r_fa.x = 0.25 * (1.0 - p)
				spine.y = 0.42 * p
				l_ua = Vector3(0.65 * p, 0.0, DROP_Z * s); l_fa.x = 0.95 * p
			elif punch_combo == 1:
				# Left jab forward
				l_ua = Vector3(1.58 * p, -0.15 * s, (DROP_Z - 0.10) * s)
				l_fa.x = 0.22 * (1.0 - p)
				spine.y = -0.38 * p
				r_ua = Vector3(0.65 * p, 0.0, -DROP_Z * s); r_fa.x = 0.95 * p
			else:
				# Heavy bat/katana/uppercut diagonal slash
				r_ua = Vector3(1.85 * p, -0.35 * s, -(DROP_Z - 0.28) * s)
				r_fa.x = 0.35 * p
				spine.y = 0.58 * p
				spine.x = 0.16 * p

	# Euphoria procedural hit-stagger & balance recovery overlay!
	if stagger_t > 0.0 and not dead_pose:
		var st: float = clampf(stagger_t / 0.58, 0.0, 1.0)
		var wob: float = sin(st * PI * 3.0) * st
		pel_y -= 0.14 * st
		spine.x += -0.45 * stagger_dir.y * st
		spine.z += 0.38 * stagger_dir.x * st + wob * 0.18
		head.x += -0.38 * st
		l_ua = Vector3(0.95 * st + wob * 0.5, 0.0, (DROP_Z - 0.45 * st) * s)
		r_ua = Vector3(0.85 * st - wob * 0.5, 0.0, -(DROP_Z - 0.45 * st) * s)
		l_th.x += 0.25 * st; l_ca.x -= 0.42 * st
	elif flinch_t > 0.0 and not dead_pose:
		var fl: float = flinch_t / 0.28
		spine.x -= 0.30 * fl
		head.x -= 0.26 * fl

	l_ua.z += _left_arm_drop_adjust
	r_ua.z += _right_arm_drop_adjust
	var targets: Array[Vector3] = [
		pel_rot, spine, head,
		l_ua, l_fa, r_ua, r_fa,
		l_th, l_ca, l_ft, r_th, r_ca, r_ft
	]
	var blend: float = 1.0 - exp(-dt * 17.0)
	_cur_pelvis_y = lerpf(_cur_pelvis_y, pel_y, blend)
	var rest0: Vector3 = skel.get_bone_rest(0).origin
	skel.set_bone_pose_position(0, Vector3(rest0.x, _cur_pelvis_y, rest0.z))
	for i in 13:
		_cur_rot[i] = _cur_rot[i].lerp(targets[i], blend)
		skel.set_bone_pose_rotation(i, Quaternion.from_euler(_cur_rot[i]))
