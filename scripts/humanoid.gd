class_name Humanoid
extends Node3D
## Articulated original human character: skeleton of joints with capsule limbs, varied
## proportions / clothes / hair, procedural animation, and a jointed physics ragdoll.
## Facing direction is local +Z, feet at y = 0.

var look: Dictionary = {}
var s := 1.0                 # scale vs a 1.80 m reference body
var b := 1.0                 # build (width)
var phase := 0.0
var t := 0.0
var flinch_t := 0.0
var anim := "idle"
var pelvis: Node3D
var spine: Node3D
var neck: Node3D
var head: Node3D
var sh_l: Node3D
var sh_r: Node3D
var el_l: Node3D
var el_r: Node3D
var hip_l: Node3D
var hip_r: Node3D
var kn_l: Node3D
var kn_r: Node3D
var gun: MeshInstance3D
var _pelvis_y := 0.94
var _eyes: Array[MeshInstance3D] = []
var _blink_t := 2.5
var recoil_t := 0.0
var _land_t := 0.0
var _was_air := false

static var _mats: Dictionary = {}
static var _pat_cache: Dictionary = {}

## Camisa con estampado (hawaiana: flores claras sobre el color base). Procedural, sin archivos.
static func _pattern_mat(col: Color, kind: String) -> StandardMaterial3D:
	var key := "%s|%s" % [col.to_html(), kind]
	if _pat_cache.has(key):
		return _pat_cache[key]
	var img := Image.create(64, 64, false, Image.FORMAT_RGB8)
	img.fill(col)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var pal := [Color(1.0, 0.95, 0.85), Color(0.2, 0.9, 0.85), Color(1.0, 0.85, 0.25), col.darkened(0.35)]
	var n: int = 14 if kind == "hawaiian" else 0
	for i in n:
		var cx: int = rng.randi_range(0, 63)
		var cy: int = rng.randi_range(0, 63)
		var pc: Color = pal[rng.randi_range(0, pal.size() - 1)]
		for dy in range(-3, 4):
			for dx in range(-3, 4):
				if dx * dx + dy * dy <= 7:
					img.set_pixel((cx + dx + 64) % 64, (cy + dy + 64) % 64, pc)
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.uv1_scale = Vector3(2.0, 2.0, 1.0)
	m.roughness = 0.85
	_pat_cache[key] = m
	return m

# ---------------------------------------------------------------- appearance
## kind: 0 civil, 1 cop, 3 thief, 4 gang A, 5 gang B, 6 dancer (matches Mob.Kind)
static func random_look(kind: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var skins: Array[Color] = [Color(0.93, 0.76, 0.62), Color(0.80, 0.60, 0.45), Color(0.62, 0.43, 0.30), Color(0.42, 0.29, 0.20), Color(0.28, 0.19, 0.14)]
	var hairs: Array[Color] = [Color(0.08, 0.06, 0.05), Color(0.25, 0.15, 0.08), Color(0.5, 0.35, 0.15), Color(0.85, 0.7, 0.35), Color(0.55, 0.55, 0.55), Color(0.6, 0.15, 0.1)]
	var female := rng.randf() < 0.45
	var d := {
		"female": female,
		"height": rng.randf_range(1.58, 1.74) if female else rng.randf_range(1.68, 1.92),
		"build": rng.randf_range(0.85, 1.22),
		"skin": skins[rng.randi() % skins.size()],
		"hair": hairs[rng.randi() % hairs.size()],
		"hair_style": rng.randi() % 4,
		# Vice City vibes: colores neón/brillantes, ropa corta, gafas de sol
		"top": Color.from_hsv(rng.randf(), rng.randf_range(0.55, 1.0), rng.randf_range(0.70, 1.0)),
		"bottom": Color.from_hsv(rng.randf(), rng.randf_range(0.15, 0.65), rng.randf_range(0.20, 0.75)),
		"shoes": Color.from_hsv(rng.randf(), 0.25, rng.randf_range(0.15, 0.95)),
		"short_sleeves": rng.randf() < 0.72,
		"shorts": rng.randf() < 0.42,
		"hat": rng.randf() < 0.14,
		"hat_color": Color.from_hsv(rng.randf(), 0.7, 0.8),
		"glasses": rng.randf() < 0.38,
		"mask": false,
	}
	if female and d["hair_style"] == 0:
		d["hair_style"] = 2
	match kind:
		1:   # police
			d["top"] = Color(0.12, 0.18, 0.38)
			d["bottom"] = Color(0.07, 0.09, 0.18)
			d["shoes"] = Color(0.05, 0.05, 0.05)
			d["short_sleeves"] = false
			d["shorts"] = false
			d["hat"] = true
			d["hat_color"] = Color(0.08, 0.1, 0.22)
			d["height"] = maxf(d["height"], 1.72)
		3:   # thief
			d["top"] = Color(0.08, 0.08, 0.09)
			d["bottom"] = Color(0.1, 0.1, 0.13)
			d["short_sleeves"] = false
			d["shorts"] = false
			d["mask"] = true
			d["hat"] = true
			d["hat_color"] = Color(0.05, 0.05, 0.06)
		4:   # gang A (red)
			d["top"] = Color(0.85, 0.15, 0.15)
			d["bottom"] = Color(0.14, 0.1, 0.1)
			d["short_sleeves"] = true
			d["hat"] = rng.randf() < 0.5
			d["hat_color"] = Color(0.7, 0.1, 0.1)
		5:   # gang B (yellow)
			d["top"] = Color(0.95, 0.75, 0.1)
			d["bottom"] = Color(0.14, 0.12, 0.05)
			d["short_sleeves"] = true
			d["hat"] = rng.randf() < 0.5
			d["hat_color"] = Color(0.9, 0.7, 0.1)
		6:   # dancer
			d["top"] = Color.from_hsv(rng.randf(), 0.9, 1.0)
			d["short_sleeves"] = true
	return d

static func player_look() -> Dictionary:
	# Tommy Vercetti — camisa hawaiana rosa/magenta, pantalon kaki, piel mediterranea
	return {
		"female": false, "height": 1.80, "build": 1.02,
		"skin": Color(0.84, 0.64, 0.50), "hair": Color(0.06, 0.04, 0.03),
		"hair_style": 0,
		"top": Color(0.98, 0.18, 0.56),    # camisa hawaiana magenta
		"bottom": Color(0.82, 0.70, 0.46), # pantalon kaki
		"shoes": Color(0.18, 0.12, 0.08),  # zapatos marron oscuro
		"short_sleeves": true, "shorts": false, "pattern": "hawaiian",
		"hat": false, "hat_color": Color(0.1, 0.1, 0.1),
		"glasses": false, "mask": false,
	}

static func _mat(c: Color, rough := 0.85) -> StandardMaterial3D:
	var key := "%s|%.2f" % [c.to_html(), rough]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	_mats[key] = m
	return m

# ---------------------------------------------------------------- dimensions (shared with the ragdoll)
static func dims(p_look: Dictionary) -> Dictionary:
	var sc: float = float(p_look["height"]) / 1.80
	var bd: float = float(p_look["build"]) * (0.92 if p_look["female"] else 1.0)
	return {"s": sc, "b": bd, "pelvis_y": 0.94 * sc, "torso": 0.5 * sc, "thigh": 0.45 * sc, "shin": 0.43 * sc,
		"uarm": 0.30 * sc, "farm": 0.27 * sc, "hip_x": 0.09 * bd * sc, "sh_x": 0.2 * bd * sc, "sh_y": 0.45 * sc}

# ---------------------------------------------------------------- build
func _joint(parent: Node3D, pos: Vector3) -> Node3D:
	var j := Node3D.new()
	j.position = pos
	parent.add_child(j)
	return j

func _cap(parent: Node3D, radius: float, length: float, col: Color, offset: Vector3, scl := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = radius
	cm.height = maxf(length, radius * 2.0)
	cm.radial_segments = 6
	cm.rings = 1
	cm.material = _mat(col)
	mi.mesh = cm
	mi.position = offset
	mi.scale = scl
	mi.visibility_range_end = 85.0
	parent.add_child(mi)
	return mi

func _sph(parent: Node3D, radius: float, col: Color, offset: Vector3, scl := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	sm.radial_segments = 8
	sm.rings = 4
	sm.material = _mat(col)
	mi.mesh = sm
	mi.position = offset
	mi.scale = scl
	mi.visibility_range_end = 85.0
	parent.add_child(mi)
	return mi

func _box(parent: Node3D, size: Vector3, col: Color, offset: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = _mat(col)
	mi.mesh = bm
	mi.position = offset
	mi.visibility_range_end = 85.0
	parent.add_child(mi)
	return mi

func build_from(p_look: Dictionary) -> void:
	look = p_look
	var d := dims(look)
	s = d["s"]
	b = d["b"]
	_pelvis_y = d["pelvis_y"]
	var skin: Color = look["skin"]
	var top: Color = look["top"]
	var bottom: Color = look["bottom"]
	var female: bool = look["female"]
	pelvis = _joint(self, Vector3(0, _pelvis_y, 0))
	_sph(pelvis, 0.15 * b * s, bottom, Vector3(0, 0.0, 0), Vector3(1.15, 0.8, 0.85))
	spine = _joint(pelvis, Vector3(0, 0.04 * s, 0))
	var torso_scale := Vector3(1.12 if not female else 1.0, 1.0, 0.72)
	var torso_mi := _cap(spine, 0.165 * b * s, d["torso"] + 0.1 * s, top, Vector3(0, d["torso"] * 0.5, 0), torso_scale)
	var pat: String = str(look.get("pattern", ""))
	var top_mat: StandardMaterial3D = _pattern_mat(top, pat) if pat != "" else null
	if top_mat != null:
		torso_mi.material_override = top_mat
	# cinturon y hebilla, y cuello de la camisa
	_box(spine, Vector3(0.33 * b * s, 0.04 * s, 0.2 * s), Color(0.12, 0.08, 0.05), Vector3(0, 0.0, 0))
	_box(spine, Vector3(0.05 * s, 0.035 * s, 0.01 * s), Color(0.85, 0.75, 0.3), Vector3(0, 0.0, 0.103 * s))
	neck = _joint(spine, Vector3(0, d["torso"] + 0.02 * s, 0))
	_cap(neck, 0.045 * s, 0.11 * s, skin, Vector3(0, 0.03 * s, 0))
	head = _joint(neck, Vector3(0, 0.1 * s, 0))
	_sph(head, 0.112 * s, skin, Vector3(0, 0.1 * s, 0), Vector3(0.9, 1.1, 1.0))
	_sph(head, 0.02 * s, skin.darkened(0.12), Vector3(0, 0.09 * s, 0.108 * s))     # nose
	# cara: ojos con iris, cejas, boca y orejas
	_eyes.clear()
	var hcol: Color = look["hair"]
	for sx in [-1, 1]:
		var eye := _sph(head, 0.017 * s, Color(0.96, 0.96, 0.94), Vector3(sx * 0.037 * s, 0.116 * s, 0.097 * s), Vector3(1.25, 0.95, 0.5))
		_eyes.append(eye)
		_sph(head, 0.0095 * s, Color(0.12, 0.08, 0.05), Vector3(sx * 0.037 * s, 0.116 * s, 0.106 * s), Vector3(1.0, 1.0, 0.45))
		var brow := _box(head, Vector3(0.045 * s, 0.009 * s, 0.012 * s), hcol.darkened(0.1), Vector3(sx * 0.037 * s, 0.142 * s, 0.098 * s))
		brow.rotation.z = -sx * 0.12
		_sph(head, 0.02 * s, skin, Vector3(sx * 0.108 * s, 0.1 * s, -0.005 * s), Vector3(0.45, 1.0, 0.8))
	_box(head, Vector3(0.05 * s, 0.008 * s, 0.012 * s), Color(0.42, 0.18, 0.17), Vector3(0, 0.048 * s, 0.098 * s))
	var hair: Color = look["hair"]
	var hstyle: int = int(look["hair_style"])
	if not look["hat"]:
		# base de pelo (volumen) bajo los mechones procedurales
		_sph(head, 0.116 * s, hair, Vector3(0, 0.122 * s, -0.016 * s), Vector3(0.93, 0.62 if hstyle == 0 else 0.78, 1.0))
	if not look["hat"] and _add_people_hair(hair, hstyle):
		hstyle = -1
	match hstyle:
		1:
			_sph(head, 0.118 * s, hair, Vector3(0, 0.125 * s, -0.012 * s), Vector3(0.95, 0.75, 1.05))
		2:
			_sph(head, 0.118 * s, hair, Vector3(0, 0.125 * s, -0.012 * s), Vector3(0.95, 0.75, 1.05))
			_cap(head, 0.07 * s, 0.3 * s, hair, Vector3(0, 0.0, -0.085 * s), Vector3(1.2, 1.0, 0.6))
		3:
			_sph(head, 0.155 * s, hair, Vector3(0, 0.14 * s, -0.01 * s), Vector3(1.0, 0.85, 1.0))
	if look["glasses"]:
		_box(head, Vector3(0.2 * s, 0.035 * s, 0.02 * s), Color(0.05, 0.05, 0.06), Vector3(0, 0.115 * s, 0.105 * s))
	if look["mask"]:
		_box(head, Vector3(0.19 * s, 0.1 * s, 0.05 * s), Color(0.04, 0.04, 0.05), Vector3(0, 0.07 * s, 0.085 * s))
	if look["hat"]:
		var hc: Color = look["hat_color"]
		_cap(head, 0.12 * s, 0.1 * s, hc, Vector3(0, 0.18 * s, 0), Vector3(1.0, 0.55, 1.05))
		_box(head, Vector3(0.2 * s, 0.015 * s, 0.1 * s), hc, Vector3(0, 0.155 * s, 0.12 * s))
	# arms
	var sleeve: bool = not look["short_sleeves"]
	for side in [-1, 1]:
		var sh := _joint(spine, Vector3(side * d["sh_x"], d["sh_y"], 0))
		_sph(sh, 0.055 * b * s, top, Vector3.ZERO)
		var ua := _cap(sh, 0.045 * b * s, d["uarm"] + 0.02 * s, top if true else skin, Vector3(0, -d["uarm"] * 0.5, 0))
		if top_mat != null:
			ua.material_override = top_mat
		var el := _joint(sh, Vector3(0, -d["uarm"], 0))
		_cap(el, 0.04 * b * s, d["farm"] + 0.05 * s, top if sleeve else skin, Vector3(0, -d["farm"] * 0.5, 0))
		_sph(el, 0.042 * s, skin, Vector3(0, -d["farm"] - 0.015 * s, 0))
		if side < 0:
			sh_l = sh
			el_l = el
		else:
			sh_r = sh
			el_r = el
	gun = _box(el_r, Vector3(0.035 * s, 0.075 * s, 0.2 * s), Color(0.08, 0.08, 0.09), Vector3(0, -d["farm"], 0.09 * s))
	gun.visible = false
	# legs
	var leg_col: Color = skin if look["shorts"] else bottom
	for side in [-1, 1]:
		var hip := _joint(pelvis, Vector3(side * d["hip_x"], -0.02 * s, 0))
		_cap(hip, 0.075 * b * s, d["thigh"] + 0.02 * s, bottom, Vector3(0, -d["thigh"] * 0.5, 0))
		var kn := _joint(hip, Vector3(0, -d["thigh"], 0))
		_cap(kn, 0.055 * b * s, d["shin"], leg_col, Vector3(0, -d["shin"] * 0.5 + 0.02 * s, 0))
		_box(kn, Vector3(0.1 * b * s, 0.06 * s, 0.25 * s), look["shoes"], Vector3(0, -d["shin"] + 0.02 * s, 0.05 * s))
		_box(kn, Vector3(0.105 * b * s, 0.02 * s, 0.26 * s), Color(0.88, 0.88, 0.85), Vector3(0, -d["shin"] - 0.012 * s, 0.05 * s))   # suela
		if side < 0:
			hip_l = hip
			kn_l = kn
		else:
			hip_r = hip
			kn_r = kn
	_apply_people_skin(skin)
	position.y = 0.0

const PeopleLib := preload("res://scripts/people.gd")

## Pelo de mechones procedural (people.gd) en lugar de esferas; cuerpo con piel texturada.
func _add_people_hair(hair: Color, style_i: int) -> bool:
	var names := ["rapado", "corto", "largo", "rizado"]
	var holder := Node3D.new()
	head.add_child(holder)
	holder.position = Vector3(0, 0.1 * s, 0)
	holder.scale = Vector3.ONE * (0.56 * s)
	holder.rotation.y = PI   # People mira a -Z, Humanoid a +Z
	var spec := {"hair_col": hair, "style": names[clampi(style_i, 0, 3)], "hair_len": 0.12 if style_i == 0 else 0.5,
		"beard": false, "seed": int(hair.r * 255.0) * 7 + style_i, "skin": look["skin"]}
	var parts := {"spec": spec, "hair": holder, "stage": -1}
	PeopleLib.set_hair_len(parts, float(spec["hair_len"]))
	return true

func _apply_people_skin(skin: Color) -> void:
	var sm: StandardMaterial3D = PeopleLib.skin_material(skin)
	for mi in find_children("*", "MeshInstance3D", true, false):
		var m := (mi as MeshInstance3D).material_override as StandardMaterial3D
		if m != null and (m.albedo_color.is_equal_approx(skin) or m.albedo_color.is_equal_approx(skin.darkened(0.12))):
			(mi as MeshInstance3D).material_override = sm

# ---------------------------------------------------------------- animation
func flinch() -> void:
	flinch_t = 0.4

func _a(j: Node3D, x: float, y: float, z: float, delta: float, k := 14.0) -> void:
	var w := minf(1.0, delta * k)
	j.rotation.x = lerp_angle(j.rotation.x, x, w)
	j.rotation.y = lerp_angle(j.rotation.y, y, w)
	j.rotation.z = lerp_angle(j.rotation.z, z, w)

## speed: horizontal speed in m/s. mode: idle, walk, run, hands_up, phone, aim, punch, dance, talk
func recoil() -> void:
	recoil_t = 0.14

## extra (opcional): air (bool), pitch (mirada vertical, rad), turn (rad/s de giro del cuerpo)
var _without_floor := 0.0
func animate(delta: float, speed: float, mode: String, extra: Dictionary = {}) -> void:
	if pelvis == null:
		return
	t += delta
	recoil_t = maxf(0.0, recoil_t - delta)
	_land_t = maxf(0.0, _land_t - delta)
	# parpadeo
	_blink_t -= delta
	var closed: bool = _blink_t < 0.0
	if _blink_t < -0.12:
		_blink_t = randf_range(2.2, 5.0)
	for e in _eyes:
		e.scale.y = 0.95 * (0.1 if closed else 1.0)
	flinch_t = maxf(0.0, flinch_t - delta)
	anim = mode
	var m := mode
	if m == "flee" or m == "jog": m = "run"
	elif m == "film": m = "phone"
	elif m == "text": m = "walk"
	if (m == "idle" or m == "talk") and speed > 0.4:
		m = "walk"
	if m == "walk" and speed > 3.6:
		m = "run"
	var armed := m == "aim"
	gun.visible = armed
	var py := _pelvis_y
	var lean := 0.04
	var l_hip := 0.0
	var r_hip := 0.0
	var l_kn := 0.0
	var r_kn := 0.0
	var l_sh := Vector3(0, 0, -0.07)
	var r_sh := Vector3(0, 0, 0.07)
	var l_el := Vector3(-0.15, 0, 0)
	var r_el := Vector3(-0.15, 0, 0)
	var head_rot := Vector3.ZERO
	var pelvis_yaw := 0.0
	match m:
		"walk", "run":
			var rate := clampf(speed * 1.9, 2.0, 12.0)
			phase += delta * rate
			var sw := clampf(speed * 0.17, 0.2, 1.05)
			l_hip = -sin(phase) * sw
			r_hip = sin(phase) * sw
			l_kn = maxf(0.0, cos(phase)) * sw * 1.3
			r_kn = maxf(0.0, -cos(phase)) * sw * 1.3
			l_sh = Vector3(sin(phase) * sw * 0.9, 0, -0.07)
			r_sh = Vector3(-sin(phase) * sw * 0.9, 0, 0.07)
			var bend := 0.25 + sw * 0.5 if m == "walk" else 1.25
			l_el = Vector3(-bend, 0, 0)
			r_el = Vector3(-bend, 0, 0)
			lean = 0.04 if m == "walk" else 0.28
			py += absf(cos(phase)) * 0.035 * sw * s
			pelvis_yaw = sin(phase) * 0.12 * sw
			if armed:
				r_sh = Vector3(-1.5, 0, 0.1)
				r_el = Vector3(-0.05, 0, 0)
		"crouch":
			py -= 0.27 * s
			lean = 0.25
			l_hip = -0.44
			r_hip = -0.44
			l_kn = 0.65
			r_kn = 0.65
			l_sh = Vector3(-0.28, 0, -0.08)
			r_sh = Vector3(-0.28, 0, 0.08)
			l_el.x = -0.22
			r_el.x = -0.22
			if speed > 0.2:
				phase += delta * speed * 3.2
				var n := sin(phase) * 0.22 * float(extra.get("travel_forward", 1.0))
				l_hip += n
				r_hip -= n
		"hands_up":
			l_sh = Vector3(-2.75, 0, -0.3)
			r_sh = Vector3(-2.75, 0, 0.3)
			l_el = Vector3(-0.35, 0, 0)
			r_el = Vector3(-0.35, 0, 0)
			head_rot = Vector3(-0.15, 0, 0)
			l_kn = 0.15
			r_kn = 0.15
		"phone":
			r_sh = Vector3(-2.0, 0, 0.35)
			r_el = Vector3(-1.95, 0, 0)
			head_rot = Vector3(0, -0.25, 0.12)
			py += sin(t * 1.5) * 0.004
		"aim":
			r_sh = Vector3(-1.5, 0, 0.08)
			r_el = Vector3(-0.05, 0, 0)
			l_sh = Vector3(-1.3, 0, -0.2)
			l_el = Vector3(-0.5, 0, 0)
			lean = 0.1
			l_hip = -0.15
			r_hip = 0.25
		"punch":
			var p := sin(clampf(float(extra.get("punch_progress", 0.48)), 0.0, 1.0) * PI)
			r_sh = Vector3(-0.6 - 1.0 * p, 0, 0.1)
			r_el = Vector3(-1.3 + 1.2 * p, 0, 0)
			l_sh = Vector3(-0.9, 0, -0.15)
			l_el = Vector3(-1.4, 0, 0)
			lean = 0.15
			l_hip = -0.2
			r_hip = 0.3
		"dance":
			var dt := t * 6.0
			l_sh = Vector3(-1.6 + sin(dt) * 0.8, 0, -0.5)
			r_sh = Vector3(-1.6 - sin(dt) * 0.8, 0, 0.5)
			l_el = Vector3(-0.8, 0, 0)
			r_el = Vector3(-0.8, 0, 0)
			l_hip = sin(dt) * 0.3
			r_hip = -sin(dt) * 0.3
			l_kn = maxf(0.0, sin(dt)) * 0.7
			r_kn = maxf(0.0, -sin(dt)) * 0.7
			py += absf(sin(dt)) * 0.05
			pelvis_yaw = sin(dt * 0.5) * 0.4
			head_rot = Vector3(0, 0, sin(dt) * 0.12)
		"talk":
			var g := sin(t * 3.1)
			r_sh = Vector3(-0.9 + g * 0.35, 0, 0.25)
			r_el = Vector3(-1.1 + g * 0.3, 0, 0)
			l_sh = Vector3(-0.4 + sin(t * 2.3) * 0.2, 0, -0.2)
			l_el = Vector3(-0.8, 0, 0)
			head_rot = Vector3(sin(t * 2.0) * 0.06, sin(t * 1.3) * 0.15, 0)
		_:   # idle
			var br := sin(t * 1.8)
			l_sh = Vector3(br * 0.03, 0, -0.07)
			r_sh = Vector3(-br * 0.03, 0, 0.07)
			lean = 0.02 + br * 0.015
			head_rot = Vector3(0, sin(t * 0.5) * 0.18, 0)
			py += br * 0.004
	if flinch_t > 0.0:
		lean += 0.5 * flinch_t / 0.4
		head_rot.x += -0.4 * flinch_t / 0.4
		l_sh.x = -0.6
		r_sh.x = -0.6
	# --- extras: salto/aterrizaje, mirada vertical, giro, retroceso, respiracion
	var off_floor: bool = bool(extra.get("air", false))
	var vy: float = float(extra.get("vertical_speed", 0.0))
	_without_floor = _without_floor + delta if off_floor else 0.0
	var air: bool = off_floor and (_without_floor > 0.10 or vy > 1.4 or vy < -2.5)
	if air:
		l_hip = -0.5
		r_hip = 0.35
		l_kn = 0.9
		r_kn = 0.4
		l_sh = Vector3(-0.5, 0, -0.8)
		r_sh = Vector3(-0.5, 0, 0.8)
		l_el = Vector3(-0.4, 0, 0)
		r_el = Vector3(-0.4, 0, 0)
		lean = 0.12
	elif _was_air:
		_land_t = 0.18
	_was_air = air
	if _land_t > 0.0:
		var lk: float = _land_t / 0.18
		py -= 0.12 * s * lk
		lean += 0.2 * lk
		l_kn = maxf(l_kn, 0.7 * lk)
		r_kn = maxf(r_kn, 0.7 * lk)
	var look_pitch: float = float(extra.get("pitch", 0.0))
	if m == "aim":
		r_sh.x -= look_pitch * 0.9
		l_sh.x -= look_pitch * 0.9
	head_rot.x += clampf(-look_pitch * 0.45, -0.4, 0.4)
	if recoil_t > 0.0:
		var rk: float = recoil_t / 0.14
		r_sh.x -= 0.4 * rk
		l_sh.x -= 0.15 * rk
		lean -= 0.08 * rk
		head_rot.x -= 0.06 * rk
	var roll: float = clampf(-float(extra.get("turn", 0.0)) * 0.015, -0.14, 0.14)
	spine.scale.y = 1.0 + sin(t * 2.2) * 0.008
	pelvis.position.y = lerpf(pelvis.position.y, py, minf(1.0, delta * 14.0))
	_a(pelvis, 0, pelvis_yaw, 0, delta)
	_a(spine, lean, -pelvis_yaw * 0.7, roll, delta)
	_a(head, head_rot.x, head_rot.y, head_rot.z, delta)
	_a(hip_l, l_hip, 0, 0, delta)
	_a(hip_r, r_hip, 0, 0, delta)
	_a(kn_l, l_kn, 0, 0, delta)
	_a(kn_r, r_kn, 0, 0, delta)
	_a(sh_l, l_sh.x, l_sh.y, l_sh.z, delta)
	_a(sh_r, r_sh.x, r_sh.y, r_sh.z, delta)
	_a(el_l, l_el.x, l_el.y, l_el.z, delta)
	_a(el_r, r_el.x, r_el.y, r_el.z, delta)

# ---------------------------------------------------------------- ragdoll
static func _body(parent: Node, name_: String, size: Vector3, xf: Transform3D, col: Color, mass_kg: float, as_sphere := false) -> RigidBody3D:
	var rb := RigidBody3D.new()
	rb.name = name_
	rb.collision_layer = 2
	rb.collision_mask = 1 | 8
	rb.mass = mass_kg
	rb.linear_damp = 0.12
	rb.angular_damp = 0.7
	rb.can_sleep = true
	var pm := PhysicsMaterial.new()
	pm.friction = 0.9
	pm.bounce = 0.0
	rb.physics_material_override = pm
	var mi := MeshInstance3D.new()
	var cs := CollisionShape3D.new()
	if as_sphere:
		var sm := SphereMesh.new()
		sm.radius = size.x
		sm.height = size.x * 2.0
		sm.material = _mat(col)
		mi.mesh = sm
		var ss := SphereShape3D.new()
		ss.radius = size.x
		cs.shape = ss
	else:
		var cm := CapsuleMesh.new()
		cm.radius = size.x
		cm.height = maxf(size.y, size.x * 2.0)
		cm.radial_segments = 8
		cm.rings = 2
		cm.material = _mat(col)
		mi.mesh = cm
		var capsule := CapsuleShape3D.new()
		capsule.radius = size.x
		capsule.height = maxf(size.y, size.x * 2.0)
		cs.shape = capsule
	rb.add_child(mi)
	rb.add_child(cs)
	parent.add_child(rb)
	rb.global_transform = xf
	return rb

static func _link(parent: Node, a: RigidBody3D, bb: RigidBody3D, at: Vector3, swing_deg: float, twist_deg: float) -> void:
	var j := ConeTwistJoint3D.new()
	parent.add_child(j)
	j.global_position = at
	j.rotation.z = PI * 0.5            # twist axis (local X) along the vertical limb
	j.node_a = a.get_path()
	j.node_b = bb.get_path()
	j.set_param(ConeTwistJoint3D.PARAM_SWING_SPAN, deg_to_rad(swing_deg))
	j.set_param(ConeTwistJoint3D.PARAM_TWIST_SPAN, deg_to_rad(twist_deg))

## xf: transform of the character (origin = feet, +Z = facing). Returns the holder node.
static func make_ragdoll(parent: Node, xf: Transform3D, p_look: Dictionary, impulse: Vector3) -> Node3D:
	var holder := Node3D.new()
	parent.add_child(holder)
	var d := dims(p_look)
	var sc: float = d["s"]
	var bd: float = d["b"]
	var top: Color = p_look["top"]
	var bottom: Color = p_look["bottom"]
	var skin: Color = p_look["skin"]
	var basis := xf.basis
	var o := xf.origin
	var py: float = d["pelvis_y"]
	var torso_len: float = d["torso"]
	var pelvis := _body(holder, "pelvis", Vector3(0.14 * bd * sc, 0.2 * sc, 0), Transform3D(basis, o + basis * Vector3(0, py, 0)), bottom, 12.0)
	pelvis.global_basis = basis * Basis(Vector3.BACK, PI * 0.5)
	var torso := _body(holder, "torso", Vector3(0.15 * bd * sc, torso_len + 0.1 * sc, 0), Transform3D(basis, o + basis * Vector3(0, py + 0.04 * sc + torso_len * 0.5, 0)), top, 28.0)
	var head := _body(holder, "head", Vector3(0.11 * sc, 0, 0), Transform3D(basis, o + basis * Vector3(0, py + 0.04 * sc + torso_len + 0.12 * sc, 0)), skin, 5.0, true)
	var sh_y: float = py + 0.04 * sc + float(d["sh_y"])
	var parts: Array[RigidBody3D] = [pelvis, torso, head]
	for side in [-1, 1]:
		var sx: float = side * d["sh_x"]
		var ua := _body(holder, "uarm", Vector3(0.045 * bd * sc, d["uarm"], 0), Transform3D(basis, o + basis * Vector3(sx, sh_y - d["uarm"] * 0.5, 0)), top, 2.6)
		var fa := _body(holder, "farm", Vector3(0.04 * bd * sc, d["farm"], 0), Transform3D(basis, o + basis * Vector3(sx, sh_y - d["uarm"] - d["farm"] * 0.5, 0)), skin, 2.0)
		var hx: float = side * d["hip_x"]
		var th := _body(holder, "thigh", Vector3(0.075 * bd * sc, d["thigh"], 0), Transform3D(basis, o + basis * Vector3(hx, py - 0.02 * sc - d["thigh"] * 0.5, 0)), bottom, 9.0)
		var sn := _body(holder, "shin", Vector3(0.055 * bd * sc, d["shin"], 0), Transform3D(basis, o + basis * Vector3(hx, py - 0.02 * sc - d["thigh"] - d["shin"] * 0.5, 0)), bottom, 5.0)
		_link(holder, torso, ua, o + basis * Vector3(sx, sh_y, 0), 80.0, 30.0)
		_link(holder, ua, fa, o + basis * Vector3(sx, sh_y - d["uarm"], 0), 55.0, 10.0)
		_link(holder, pelvis, th, o + basis * Vector3(hx, py - 0.02 * sc, 0), 55.0, 20.0)
		_link(holder, th, sn, o + basis * Vector3(hx, py - 0.02 * sc - d["thigh"], 0), 40.0, 5.0)
		parts.append_array([ua, fa, th, sn])
	_link(holder, pelvis, torso, o + basis * Vector3(0, py + 0.04 * sc, 0), 30.0, 20.0)
	_link(holder, torso, head, o + basis * Vector3(0, py + 0.04 * sc + torso_len + 0.02 * sc, 0), 40.0, 30.0)
	for p in parts:
		p.linear_velocity = impulse * randf_range(0.8, 1.1)
		p.angular_velocity = Vector3(randf_range(-2, 2), randf_range(-2, 2), randf_range(-2, 2))
	return holder
