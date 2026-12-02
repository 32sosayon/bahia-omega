extends Node3D
## Original, skin-selectable voxel pilot. Purely visual: the city player
## retains its collision body, weapons, vehicle and flight physics.
## Facing convention is local +Z, matching Player.body_root.

const SKINS := [
	["Marea", "#ab7659", "#3a302b", "#417b87", "#334c59", "#b3aaa0"],
	["Cedro", "#dfb497", "#54433b", "#678358", "#454750", "#ae9e75"],
	["Maqui", "#6e4938", "#302829", "#716184", "#444055", "#bcb0bb"],
	["Cobre", "#c18d65", "#5e3f31", "#947047", "#465453", "#a9a29b"],
	["Pizarra", "#8a5a48", "#372f32", "#567089", "#3c4357", "#c49a70"],
	["Caleta", "#e4bfa0", "#61564d", "#a1685d", "#554840", "#a9aaa3"],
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
var _walk_phase: float = 0.0
var _fly_phase: float = 0.0
var _speed_blend: float = 0.0
var _glide_blend: float = 0.0
var _breathe: float = 0.0
var right_hand_socket: Node3D

func setup(skin_index: int) -> void:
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
	right_hand_socket = _pivot(_right_arm, Vector3(0, -0.53, 0.064), "RightHandSocket")

	_box(_rig, Vector3(0.422, 0.697, 0.235), Vector3(0, 1.048, 0) - PILOT_PIVOT, "shirt")
	_box(_rig, Vector3(0.426, 0.075, 0.24), Vector3(0, 0.748, 0) - PILOT_PIVOT, "pants")
	_box(_rig, Vector3(0.31, 0.26, 0.078), Vector3(0, 1.285, -0.140) - PILOT_PIVOT, "harness")
	_box(_head, Vector3(0.385, 0.367, 0.343), Vector3(0, 0.179, 0), "skin")
	_box(_head, Vector3(0.394, 0.081, 0.348), Vector3(0, 0.321, -0.001), "hair")
	if _skin in [1, 4]:
		_box(_head, Vector3(0.405, 0.040, 0.151), Vector3(0, 0.310, 0.139), "shirt")
	elif _skin in [2, 5]:
		_box(_head, Vector3(0.050, 0.206, 0.315), Vector3(-0.166, 0.211, -0.032), "hair")
		_box(_head, Vector3(0.05, 0.145, 0.211), Vector3(0.167, 0.235, -0.067), "hair")
	var face := MeshInstance3D.new()
	face.name = "FacePixels"
	var quad := QuadMesh.new()
	quad.size = Vector2(0.360, 0.331)
	face.mesh = quad
	face.material_override = _material("face", _skin)
	face.position = Vector3(0, 0.178, 0.1725)
	face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_head.add_child(face)
	for arm in [_left_arm, _right_arm]:
		_box(arm, Vector3(0.118, 0.374, 0.177), Vector3(0, -0.178, 0), "shirt")
		_box(arm, Vector3(0.114, 0.18, 0.162), Vector3(0, -0.454, 0), "skin")
	for leg in [_left_leg, _right_leg]:
		_box(leg, Vector3(0.191, 0.572, 0.193), Vector3(0, -0.277, 0), "pants")
		_box(leg, Vector3(0.198, 0.124, 0.253), Vector3(0, -0.632, 0.031), "boot")
	_walk_phase = 0.0
	_fly_phase = 0.0
	_speed_blend = 0.0
	_glide_blend = 0.0
	_breathe = 0.0

func skin_name() -> String:
	return SKINS[_skin][0]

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
		"shirt": base = Color(row[3])
		"pants": base = Color(row[4])
		"boot": base = Color(row[4]).darkened(0.34)
		"harness": base = Color("#3a3833")
	var texture := Image.create_empty(16, 16, false, Image.FORMAT_RGB8)
	for y in 16:
		for x in 16:
			var noise := posmod(17 * x + 11 * y + 7 * x * y + 13 * idx, 37)
			var px := base.darkened(0.14) if noise < 7 else (base.lightened(0.09) if noise > 27 else base)
			match part:
				"face":
					if y < (3 if idx % 2 == 0 else 2) or (x in [0, 1, 15] and y < 7):
						px = Color(row[2])
					elif y in [7, 8] and x in [3, 4, 5, 10, 11, 12]:
						px = Color("#ddd7c6") if x in [3, 12] else Color("#282927")
					elif y in [9, 10] and x in [7, 8]:
						px = base.darkened(0.14)
					elif y == 12 and x > 5 and x < 10:
						px = base.darkened(0.32)
					elif idx in [1, 4] and y == 6 and x > 1 and x < 14:
						px = detail.darkened(0.4)
				"shirt":
					if y in [2, 3, 14] or (x in [3, 12] and y < 14):
						px = base.darkened(0.20)
					if x in [6, 7, 8, 9] and y in [5, 6]:
						px = detail
				"pants":
					if x in [2, 13] or y == 13:
						px = base.darkened(0.16)
				"boot":
					if y in [2, 3] or x == 1:
						px = detail.darkened(0.47)
				"harness":
					if y in [3, 11] and x > 3 and x < 12:
						px = detail.darkened(0.18)
			texture.set_pixel(x, y, px)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(texture)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.roughness = 0.91
	_material_cache[key] = mat
	return mat
