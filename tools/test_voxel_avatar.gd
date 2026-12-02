extends SceneTree

const Profile := preload("res://scripts/kit/voxel_profile.gd")
const VoxelAvatar := preload("res://scripts/kit/voxel_avatar.gd")
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var actor := VoxelAvatar.new()
	root.add_child(actor)
	var names: Dictionary = {}
	var faces: Dictionary = {}
	for i in VoxelAvatar.SKINS.size():
		actor.setup(i)
		names[actor.skin_name()] = true
		var face := actor.get_node("PilotPivot/Head/FacePixels") as MeshInstance3D
		var texture := (face.material_override as StandardMaterial3D).albedo_texture.get_image()
		faces[texture.get_data().hex_encode()] = true
		_check(texture.get_size() == Vector2i(32, 32) and face.position.z > 0.0, "cara pixelada mira hacia +Z")
	_check(names.size() == 9 and faces.size() == 9 and Profile.SKINS == 9 and actor.get_child_count() == 1, "nueve estilos originales sin duplicar el esqueleto")
	actor.setup(-1)
	_check(actor.skin_name() == "Umbral Ω", "el índice se ajusta al catálogo en ambos sentidos")
	for index in [6,7,8]:
		actor.setup(index)
		var rig := actor.get_node("PilotPivot") as Node3D
		_check(rig.get_child_count() > 12, "atuendo temático %s añade geometría" % actor.skin_name())
	actor.setup(5)
	var pivot := actor.get_node("PilotPivot") as Node3D
	var head := actor.get_node("PilotPivot/Head") as Node3D
	var left := actor.get_node("PilotPivot/LeftLeg") as Node3D
	var right := actor.get_node("PilotPivot/RightLeg") as Node3D
	for _i in 30:
		actor.animate(1.0 / 60.0, 4.5, false, true, false)
	_check(absf(left.rotation.x - right.rotation.x) > 0.08, "la marcha mueve las piernas de forma opuesta")
	var elbow := actor.get_node("PilotPivot/RightArm/Elbow") as Node3D
	var knee := actor.get_node("PilotPivot/LeftLeg/Knee") as Node3D
	var shoe := actor.get_node("PilotPivot/LeftLeg/Knee/Ankle") as Node3D
	_check(actor.right_hand_socket.get_parent() == elbow, "arma y mano siguen el antebrazo articulado")
	_check(shoe != null and actor.get_node_or_null("PilotPivot/TailoredFront") != null, "conserva calzado articulado y panel de chaqueta")
	var land_z := left.global_position.z
	for _i in 60:
		actor.animate(1.0 / 60.0, 22.0, true, false, false)
	_check(pivot.rotation.x > 1.20 and pivot.rotation.x < 1.53, "despliega postura de planeo casi horizontal")
	_check(left.global_position.z < land_z - 0.55 and head.global_position.z > 0.035, "los pies quedan atrás y la cabeza adelante")
	_check(elbow.rotation.x < -0.30 and knee.rotation.x > 0.08, "planeo articula codos y rodillas además de inclinar el torso")
	_check(actor.right_hand_socket != null and actor.right_hand_socket.global_transform.is_finite(), "mano modular conserva transform válido")
	for _i in 75:
		actor.animate(1.0 / 60.0, 0.0, false, true, false)
	_check(absf(pivot.rotation.x) < 0.03, "la postura regresa a vertical al aterrizar")
	for _i in 30:
		actor.animate(1.0 / 60.0, 0.0, false, true, true)
	_check(pivot.position.y < 1.22 and pivot.rotation.x > 0.17, "proyecta una postura agachada")
	_check(knee.rotation.x > 0.38, "agacharse flexiona la rodilla")
	actor.free()
	if failures == 0:
		print("VOXEL_AVATAR_TEST_OK")
	quit(1 if failures else 0)

func _check(result: bool, message: String) -> void:
	if result:
		print("PASS: ", message)
	else:
		failures += 1
		push_error(message)
