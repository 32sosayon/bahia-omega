extends SceneTree
const Atlas := preload("res://scripts/kit/voxel_skin_atlas.gd")
const Avatar := preload("res://scripts/kit/voxel_avatar.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var source := Image.create_empty(64,64,false,Image.FORMAT_RGBA8)
	source.fill(Color.TRANSPARENT)
	source.fill_rect(Rect2i(8,8,8,8),Color.DODGER_BLUE)
	source.fill_rect(Rect2i(20,8,8,8),Color.ORANGE)
	var temp := "user://test_skin_texture.png"
	var okay := source.save_png(temp) == OK
	var texture := Atlas.read_skin(temp)
	var person := Avatar.new()
	root.add_child(person)
	person.setup(0, texture)
	var head: Node3D = person.get_node("PilotPivot/Head")
	okay = okay and texture != null and Atlas.read_skin("user://not-found.png") == null
	okay = okay and person.skin_name() == "Aspecto local" and head.get_child_count() == 2
	if texture != null and head.get_child_count() == 2:
		var main: MeshInstance3D = head.get_child(0)
		var uv: PackedVector2Array = main.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
		okay = okay and uv.size() == 36 and uv[0].is_equal_approx(Vector2(8.01,8.01) / 64.0)
		var coat: MeshInstance3D = head.get_child(1)
		var mat: StandardMaterial3D = coat.material_override
		okay = okay and mat.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	person.setup(0)
	okay = okay and person.skin_name() == "Medianoche azul" and person.right_hand_socket.get_parent().name == "Elbow"
	var wrong := Image.create_empty(32,64,false,Image.FORMAT_RGBA8)
	wrong.save_png(temp)
	okay = okay and Atlas.read_skin(temp) == null
	DirAccess.remove_absolute(temp)
	print("VOXEL_SKIN_ATLAS_OK=",okay)
	quit(0 if okay else 1)
