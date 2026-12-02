extends Node3D
## Original, skin-selectable voxel pilot. Purely visual: the city player
## retains its collision body, weapons, vehicle and flight physics.
## Facing convention is local +Z, matching Player.body_root.

const SkinAtlas := preload("res://scripts/kit/voxel_skin_atlas.gd")
const SKINS := [
	["Medianoche azul", "#ae7859", "#2e5797", "#323d58", "#313444", "#d1d5df"],
	["Terracota", "#d7ab8b", "#382621", "#a05245", "#383641", "#f1c697"],
	["Maqui", "#6e4938", "#302829", "#716184", "#444055", "#bcb0bb"],
	["Cobre", "#c18d65", "#5e3f31", "#947047", "#465453", "#a9a29b"],
	["Pizarra", "#8a5a48", "#372f32", "#567089", "#3c4357", "#c49a70"],
	["Caleta", "#e4bfa0", "#61564d", "#a1685d", "#554840", "#a9aaa3"],
	["ZYON · Calle 32", "#b88361", "#282438", "#26282f", "#292a34", "#caac76"],
	["Pulso Dembow", "#93604c", "#432c27", "#b78651", "#414447", "#e8d0a4"],
	["Umbral Ω", "#a67962", "#454977", "#4f4566", "#252539", "#cdc8ee"],
]
const PILOT_PIVOT := Vector3(0.0, 1.38, 0.0)

static var _material_cache: Dictionary = {}
static var _mesh_cache: Dictionary = {}

var _skin: int = 0
var _rig: Node3D
var _head: Node3D
var _left_arm: Node3D
var _right_arm: Node3D
var _left_leg: Node3D
var _right_leg: Node3D
var _left_elbow: Node3D
var _right_elbow: Node3D
var _left_knee: Node3D
var _right_knee: Node3D
var _left_ankle: Node3D
var _right_ankle: Node3D
var _walk_phase: float = 0.0
var _fly_phase: float = 0.0
var _speed_blend: float = 0.0
var _glide_blend: float = 0.0
var _breathe: float = 0.0
var right_hand_socket: Node3D
var _local_skin: ImageTexture

func setup(skin_index: int, local_skin: ImageTexture = null) -> void:
	_local_skin = local_skin
	_skin = posmod(skin_index, SKINS.size())
	if is_instance_valid(_rig):
		remove_child(_rig)
		_rig.queue_free()
	_rig = _pivot(self, PILOT_PIVOT, "PilotPivot")
	_head = _pivot(_rig, Vector3(0, 1.43, 0) - PILOT_PIVOT, "Head")
	_left_arm = _pivot(_rig, Vector3(-0.272, 1.34, 0) - PILOT_PIVOT, "LeftArm")
	_right_arm = _pivot(_rig, Vector3(0.272, 1.34, 0) - PILOT_PIVOT, "RightArm")
	_left_leg = _pivot(_rig, Vector3(-0.113, 0.695, 0) - PILOT_PIVOT, "LeftLeg")
	_right_leg = _pivot(_rig, Vector3(0.113, 0.695, 0) - PILOT_PIVOT, "RightLeg")
	_left_elbow = _pivot(_left_arm, Vector3(0.0, -0.242, 0.0), "Elbow")
	_right_elbow = _pivot(_right_arm, Vector3(0.0, -0.242, 0.0), "Elbow")
	_left_knee = _pivot(_left_leg, Vector3(0.0, -0.289, 0.0), "Knee")
	_right_knee = _pivot(_right_leg, Vector3(0.0, -0.289, 0.0), "Knee")
	_left_ankle = _pivot(_left_knee, Vector3(0.0, -0.296, 0.015), "Ankle")
	_right_ankle = _pivot(_right_knee, Vector3(0.0, -0.296, 0.015), "Ankle")
	right_hand_socket = _pivot(_right_elbow, Vector3(0, -0.267, 0.065), "RightHandSocket")

	if _local_skin != null:
		_build_atlas()
		_reset_pose()
		return
	_head.scale = Vector3(1.12, 1.09, 1.12)
	# Urban windbreaker: tapered lower torso, raised collar, stitched panels.
	_box(_rig, Vector3(0.414, 0.446, 0.243), Vector3(0, 1.173, 0.0) - PILOT_PIVOT, "shirt")
	_box(_rig, Vector3(0.389, 0.239, 0.229), Vector3(0, 0.832, 0.0) - PILOT_PIVOT, "shirt")
	_box(_rig, Vector3(0.414, 0.071, 0.237), Vector3(0, 0.724, 0.0) - PILOT_PIVOT, "pants")
	_box(_rig, Vector3(0.306, 0.080, 0.227), Vector3(0, 1.400, 0.009) - PILOT_PIVOT, "collar")
	_box(_rig, Vector3(0.330, 0.223, 0.131), Vector3(0, 1.300, -0.147) - PILOT_PIVOT, "collar")
	_box(_rig, Vector3(0.270, 0.208, 0.064), Vector3(0, 1.215, -0.210) - PILOT_PIVOT, "harness")
	_front_panel(_rig, Vector2(0.389, 0.522), Vector3(0, 1.109, 0.123) - PILOT_PIVOT, "jacket", "TailoredFront")
	if _skin == 0:
		for side in [-1.0, 1.0]:
			_box(_rig, Vector3(.026,.103,.022), Vector3(side * .064,1.326,.130) - PILOT_PIVOT, "silver")
		_box(_rig, Vector3(.127,.024,.026), Vector3(0,1.277,.135) - PILOT_PIVOT, "silver")
		_box(_rig, Vector3(.034,.035,.029), Vector3(0,1.257,.136) - PILOT_PIVOT, "silver")

	# Staggered hair and cheeks keep the voxel silhouette without a flat cube face.
	_box(_head, Vector3(0.344, 0.310, 0.309), Vector3(0, 0.167, 0.0), "skin")
	_box(_head, Vector3(0.298, 0.084, 0.277), Vector3(0, 0.053, 0.010), "skin")
	for side in [-1.0, 1.0]:
		_box(_head, Vector3(0.043, 0.089, 0.079), Vector3(side * 0.177, 0.147, 0.019), "skin")
	_box(_head, Vector3(0.354, 0.102, 0.318), Vector3(0, 0.294, -0.005), "hair")
	_box(_head, Vector3(0.315, 0.057, 0.287), Vector3(-0.012, 0.348, -0.010), "hair")
	if _skin in [1, 4]:
		_box(_head, Vector3(0.366, 0.044, 0.180), Vector3(0, 0.308, 0.139), "collar")
	elif _skin in [2, 5]:
		_box(_head, Vector3(0.058, 0.217, 0.275), Vector3(-0.155, 0.201, -0.023), "hair")
		_box(_head, Vector3(0.059, 0.157, 0.184), Vector3(0.155, 0.231, -0.052), "hair")
	else:
		_box(_head, Vector3(0.244, 0.047, 0.085), Vector3(0.028, 0.289, 0.132), "hair")
	_front_panel(_head, Vector2(0.328, 0.294), Vector3(0, 0.167, 0.1555), "face", "FacePixels")
	for arm in [_left_arm, _right_arm]:
		_box(arm, Vector3(0.151, 0.254, 0.194), Vector3(0, -0.115, 0), "shirt")
	for elbow in [_left_elbow, _right_elbow]:
		_box(elbow, Vector3(0.138, 0.228, 0.170), Vector3(0, -0.105, 0), "sleeve")
		_box(elbow, Vector3(0.132, 0.05, 0.172), Vector3(0, -0.213, 0.007), "collar")
		_box(elbow, Vector3(0.111, 0.106, 0.138), Vector3(0, -0.272, 0.011), "skin")
	for leg in [_left_leg, _right_leg]:
		_box(leg, Vector3(0.190, 0.337, 0.207), Vector3(0, -0.131, 0.0), "pants")
		_box(leg, Vector3(0.101, 0.144, 0.024), Vector3(0, -0.137, 0.106), "pocket")
	for knee in [_left_knee, _right_knee]:
		_box(knee, Vector3(0.167, 0.310, 0.176), Vector3(0, -0.143, 0.0), "pants")
	for ankle in [_left_ankle, _right_ankle]:
		_box(ankle, Vector3(0.185, 0.084, 0.252), Vector3(0, -0.055, 0.038), "boot")
		_box(ankle, Vector3(0.191, 0.034, 0.256), Vector3(0, -0.081, 0.038), "sole")
	if _skin >= 6:
		_build_zyon_details()
	_reset_pose()

# Channel-inspired originals. Geometry and text are made for this project:
# no screenshots, faces, brand art, or motifs extracted from third-party games.
func _build_zyon_details() -> void:
	match _skin:
		6:
			# Tapered streetwear with a colored racing stripe and two necklaces.
			_head.scale = Vector3(1.05,1.10,1.02)
			for arm in [_left_arm, _right_arm]:
				_box(arm, Vector3(.17,.069,.205), Vector3(0,-.068,0), "sage")
				_box(arm, Vector3(.173,.036,.210), Vector3(0,-.122,0), "wine")
			for side in [-1.0,1.0]:
				_box(_rig, Vector3(.017,.116,.018), Vector3(.075*side,1.315,.139) - PILOT_PIVOT, "gold")
				_box(_rig, Vector3(.018,.143,.018), Vector3(.095*side,1.31,.138) - PILOT_PIVOT, "gold")
			_box(_rig, Vector3(.15,.020,.020), Vector3(0,1.258,.14) - PILOT_PIVOT, "gold")
			_box(_rig, Vector3(.192,.021,.020), Vector3(0,1.239,.138) - PILOT_PIVOT, "gold")
		7:
			# Producer's headset, stacked pads and clipped belt gear.
			_head.scale = Vector3(1.10,1.03,1.12)
			_box(_head, Vector3(.354,.043,.055), Vector3(0,.383,0),"harness")
			for side in [-1.0,1.0]:
				_box(_head, Vector3(.073,.174,.155), Vector3(side*.187,.215,0),"harness")
				_box(_head, Vector3(.025,.107,.102), Vector3(side*.232,.213,0),"sage")
			_box(_rig, Vector3(.126,.157,.048), Vector3(.109,1.089,.144)-PILOT_PIVOT,"harness")
			for i in 4:
				var height := [.035,.067,.051,.089][i] as float
				_box(_rig, Vector3(.017,height,.012), Vector3(.074+i*.023,1.046+height*.5,.173)-PILOT_PIVOT,"gold")
			_box(_right_leg, Vector3(.071,.145,.115), Vector3(.115,-.159,.031),"sage")
		8:
			# Geometric coat: asymmetric shoulders and etched portal compartment.
			_head.scale = Vector3(.98,1.11,1.10)
			_box(_left_arm, Vector3(.222,.119,.233), Vector3(-.024,-.024,0),"orbit")
			_box(_right_arm, Vector3(.186,.097,.211), Vector3(.018,-.028,0),"wine")
			_box(_rig, Vector3(.380,.207,.081), Vector3(0,1.188,-.193)-PILOT_PIVOT,"orbit")
			_box(_rig, Vector3(.033,.373,.029), Vector3(.116,1.131,.139)-PILOT_PIVOT,"gold")
			_box(_rig, Vector3(.033,.373,.029), Vector3(-.116,1.131,.139)-PILOT_PIVOT,"gold")
			_box(_rig, Vector3(.231,.030,.030), Vector3(0,1.319,.140)-PILOT_PIVOT,"gold")
			_box(_rig, Vector3(.184,.025,.030), Vector3(0,.961,.140)-PILOT_PIVOT,"gold")
			_box(_left_leg, Vector3(.208,.241,.227), Vector3(-.01,-.08,0),"orbit")

func _reset_pose() -> void:
	_walk_phase = 0.0
	_fly_phase = 0.0
	_speed_blend = 0.0
	_glide_blend = 0.0
	_breathe = 0.0

func _build_atlas() -> void:
	_atlas_pair(_head, Vector3(.402,.388,.385), Vector3(0,.187,0), Vector2i(0,0), Vector2i(32,0), Vector3i(8,8,8))
	_atlas_pair(_rig, Vector3(.423,.710,.252), Vector3(0,1.07,0) - PILOT_PIVOT, Vector2i(16,16), Vector2i(16,32), Vector3i(8,12,4))
	_atlas_pair(_right_arm,Vector3(.168,.252,.196),Vector3(0,-.118,0),Vector2i(40,16),Vector2i(40,32),Vector3i(4,12,4),0)
	_atlas_pair(_right_elbow,Vector3(.156,.298,.18),Vector3(0,-.138,0),Vector2i(40,16),Vector2i(40,32),Vector3i(4,12,4),1)
	_atlas_pair(_left_arm,Vector3(.168,.252,.196),Vector3(0,-.118,0),Vector2i(32,48),Vector2i(48,48),Vector3i(4,12,4),0)
	_atlas_pair(_left_elbow,Vector3(.156,.298,.18),Vector3(0,-.138,0),Vector2i(32,48),Vector2i(48,48),Vector3i(4,12,4),1)
	_atlas_pair(_right_leg,Vector3(.194,.326,.212),Vector3(0,-.141,0),Vector2i(0,16),Vector2i(0,32),Vector3i(4,12,4),0)
	_atlas_pair(_right_knee,Vector3(.179,.352,.196),Vector3(0,-.174,.008),Vector2i(0,16),Vector2i(0,32),Vector3i(4,12,4),1)
	_atlas_pair(_left_leg,Vector3(.194,.326,.212),Vector3(0,-.141,0),Vector2i(16,48),Vector2i(0,48),Vector3i(4,12,4),0)
	_atlas_pair(_left_knee,Vector3(.179,.352,.196),Vector3(0,-.174,.008),Vector2i(16,48),Vector2i(0,48),Vector3i(4,12,4),1)

func _atlas_pair(parent: Node3D, size: Vector3, pos: Vector3, base_uv: Vector2i, top_uv: Vector2i, pixels: Vector3i, segment: int = -1) -> void:
	SkinAtlas.cover(parent,_local_skin,size,pos,base_uv,pixels,false,segment)
	SkinAtlas.cover(parent,_local_skin,size + Vector3.ONE * .018,pos,top_uv,pixels,true,segment)

func skin_name() -> String:
	return "Aspecto local" if _local_skin != null else SKINS[_skin][0]

func animate(delta: float, speed: float, gliding: bool, grounded: bool, crouch: bool) -> void:
	if not is_instance_valid(_rig):
		return
	var dt := clampf(delta, 0.0, 0.10)
	var motion := clampf(speed, 0.0, 35.0)
	var alpha := 1.0 - exp(-14.0 * dt)
	_speed_blend = lerpf(_speed_blend, smoothstep(0.10, 2.8, motion), alpha)
	_glide_blend = lerpf(_glide_blend, 1.0 if gliding else 0.0, 1.0 - exp(-9.5 * dt))
	_walk_phase = fposmod(_walk_phase + dt * minf(motion * 3.2, 16.2), TAU)
	_fly_phase = fposmod(_fly_phase + dt * 3.8, TAU)
	_breathe = fposmod(_breathe + dt * 1.8, TAU)
	var walk := sin(_walk_phase) * (0.62 if motion < 6.0 else 0.88) * _speed_blend
	var air_tuck := 0.29 if not grounded else 0.0
	var crouch_drop := 0.22 if crouch and grounded else 0.0
	var wave := sin(_fly_phase)
	var flight_lean := lerpf(1.16, 1.46, smoothstep(10.0, 29.0, motion))

	_rig.rotation.x = lerpf(_rig.rotation.x, lerpf(0.22 if crouch else 0.06 * _speed_blend, flight_lean, _glide_blend), alpha)
	_rig.rotation.z = lerpf(_rig.rotation.z, lerpf(walk * 0.045, wave * 0.065, _glide_blend), alpha)
	_rig.position.y = lerpf(_rig.position.y, PILOT_PIVOT.y + lerpf(absf(walk) * 0.035 - crouch_drop + sin(_breathe) * 0.009, wave * 0.045, _glide_blend), alpha)
	_head.rotation.x = lerpf(_head.rotation.x, lerpf(-0.08 if crouch else 0.0, -0.97 + wave * 0.025, _glide_blend), alpha)
	_head.rotation.y = lerpf(_head.rotation.y, -wave * 0.055 * _glide_blend, alpha)
	_left_leg.rotation.x = lerpf(_left_leg.rotation.x, lerpf(walk - air_tuck - crouch_drop, -0.16 + wave * 0.07, _glide_blend), alpha)
	_right_leg.rotation.x = lerpf(_right_leg.rotation.x, lerpf(-walk - air_tuck * 0.75 - crouch_drop, -0.22 - wave * 0.065, _glide_blend), alpha)
	_left_arm.rotation.x = lerpf(_left_arm.rotation.x, lerpf(-walk * 0.72 - air_tuck, -0.35 + wave * 0.045, _glide_blend), alpha)
	_right_arm.rotation.x = lerpf(_right_arm.rotation.x, lerpf(walk * 0.72 - air_tuck, -0.36 - wave * 0.045, _glide_blend), alpha)
	_left_arm.rotation.z = lerpf(_left_arm.rotation.z, lerpf(-0.10, -0.35, _glide_blend), alpha)
	_right_arm.rotation.z = lerpf(_right_arm.rotation.z, lerpf(0.10, 0.35, _glide_blend), alpha)

	var knee_gate_left: float = maxf(0.0, sin(_walk_phase + 0.60)) * _speed_blend
	var knee_gate_right: float = maxf(0.0, -sin(_walk_phase + 0.60)) * _speed_blend
	var bent: float = (0.44 if crouch and grounded else 0.0) + air_tuck * 0.95
	_left_knee.rotation.x = lerpf(_left_knee.rotation.x, lerpf(bent + knee_gate_left * 0.44, 0.16 + wave * 0.040, _glide_blend), alpha)
	_right_knee.rotation.x = lerpf(_right_knee.rotation.x, lerpf(bent + knee_gate_right * 0.44, 0.20 - wave * 0.045, _glide_blend), alpha)
	_left_ankle.rotation.x = lerpf(_left_ankle.rotation.x, lerpf(-_left_leg.rotation.x - _left_knee.rotation.x * 0.52, 0.11, _glide_blend), alpha)
	_right_ankle.rotation.x = lerpf(_right_ankle.rotation.x, lerpf(-_right_leg.rotation.x - _right_knee.rotation.x * 0.52, 0.11, _glide_blend), alpha)
	_left_elbow.rotation.x = lerpf(_left_elbow.rotation.x, lerpf(-0.12 - maxf(0.0, walk) * 0.28 - air_tuck, -0.47 + wave * 0.06, _glide_blend), alpha)
	_right_elbow.rotation.x = lerpf(_right_elbow.rotation.x, lerpf(-0.12 - maxf(0.0, -walk) * 0.28 - air_tuck, -0.43 - wave * 0.06, _glide_blend), alpha)

func _front_panel(parent: Node3D, dimensions: Vector2, where: Vector3, part: String, node_name: String) -> void:
	var face := MeshInstance3D.new()
	face.name = node_name
	var quad := QuadMesh.new()
	quad.size = dimensions
	face.mesh = quad
	face.material_override = _material(part, _skin)
	face.position = where
	face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(face)

func _pivot(parent: Node3D, where: Vector3, pivot_name: String) -> Node3D:
	var n := Node3D.new()
	n.name = pivot_name
	n.position = where
	parent.add_child(n)
	return n

func _box(parent: Node3D, dimensions: Vector3, where: Vector3, part: String) -> void:
	if not _mesh_cache.has(dimensions):
		var box := BoxMesh.new()
		box.size = dimensions
		_mesh_cache[dimensions] = box
	var vis := MeshInstance3D.new()
	vis.mesh = _mesh_cache[dimensions]
	vis.material_override = _material(part, _skin)
	vis.position = where
	parent.add_child(vis)

static func _material(part: String, idx: int) -> StandardMaterial3D:
	var key := "%s:%d" % [part, idx]
	if _material_cache.has(key):
		return _material_cache[key]
	var row: Array = SKINS[idx]
	var base := Color(row[1])
	var detail := Color(row[5])
	match part:
		"hair": base = Color(row[2])
		"shirt", "jacket": base = Color(row[3])
		"sleeve": base = Color(row[3]).darkened(0.10)
		"collar": base = Color(row[3]).darkened(0.30)
		"pants": base = Color(row[4])
		"pocket": base = Color(row[4]).lightened(0.10)
		"boot": base = Color(row[4]).darkened(0.32)
		"sole": base = Color("#726a5e")
		"harness": base = Color("#2d303c")
		"silver": base = Color("#adb8cc")
		"gold": base = Color("#c3a06b")
		"sage": base = Color("#7faca5")
		"wine": base = Color("#813d51")
		"orbit": base = Color("#65627f")
	var texture := Image.create_empty(32, 32, false, Image.FORMAT_RGB8)
	for y in 32:
		for x in 32:
			var noise := posmod(17 * x + 11 * y + (x >> 1) * (y >> 1) * 7 + 13 * idx, 37)
			var px := base
			if noise < 6:
				px = base.darkened(0.065)
			elif noise > 31:
				px = base.lightened(0.055)
			match part:
				"face":
					if y < 7 - idx % 2 - int(x / 5.0) % 2 or (x in [0, 1, 30, 31] and y < 19):
						px = Color(row[2])
					elif y > 22 and (x < 5 or x > 26):
						px = base.darkened(0.16)
					elif y in [13, 14] and (x in [7, 8, 9, 10, 11] or x in [20, 21, 22, 23, 24]):
						px = Color(row[2]).darkened(0.27)
					elif y in [16, 17, 18] and (x in [7, 8, 9, 10, 11] or x in [20, 21, 22, 23, 24]):
						px = Color("#a99c84") if y == 18 else Color("#d3cabc")
						if x in [9, 10, 21, 22]:
							px = Color("#3b302a")
					elif y in [19, 20, 21] and x in [15, 16, 17]:
						px = base.darkened(0.23) if x == 17 else base.lightened(0.09)
					elif y == 25 + idx % 2 and x > 11 and x < 21:
						px = base.darkened(0.37)
					elif idx in [2, 4] and y > 23 and (x < 8 or x > 24):
						px = base.lerp(Color(row[2]), 0.35)
				"jacket":
					if x in [15, 16]:
						px = base.darkened(0.50) if x == 15 else detail.darkened(0.26)
					elif y in [2, 3] or (x in [2, 29] and y > 5):
						px = base.darkened(0.31)
					elif y > 28:
						px = base.darkened(0.25)
					elif y in [20, 21, 22] and ((x > 4 and x < 13) or (x > 19 and x < 27)):
						px = base.darkened(0.32)
					elif y in [7, 8, 9, 10] and x in [21, 22, 23, 24, 25, 26]:
						# Original coastal trail badge; no copied brand.
						px = Color("#e3b599") if y == 7 else (Color("#234958") if y == 10 else detail.darkened(0.14))
					elif y + x < 12 or y + (31 - x) < 12:
						px = base.darkened(0.18)
				"shirt", "sleeve":
					if x in [6, 7] or y in [27, 28]:
						px = base.darkened(0.18)
				"pants", "pocket":
					if y in [6, 7, 28] or x in [4, 27]:
						px = base.darkened(0.17)
					elif part == "pocket" and y == 10 and x in [15, 16, 17]:
						px = detail.darkened(0.36)
				"boot":
					if y in [7, 10, 13] and x > 8 and x < 24:
						px = detail.darkened(0.15)
				"sole":
					if y in [3, 5, 24] or (x % 6 < 2 and y > 21):
						px = base.darkened(0.32)
				"harness":
					if y in [6, 26] and x > 5 and x < 26:
						px = detail.darkened(0.18)
			texture.set_pixel(x, y, px)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(texture)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.roughness = 0.91
	_material_cache[key] = mat
	return mat
