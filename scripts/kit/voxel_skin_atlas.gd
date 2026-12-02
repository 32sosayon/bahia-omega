extends RefCounted
## Local classic Java skin atlas. Nothing is downloaded or uploaded.
const LOCAL_PATH := "user://skin.png"
const MAX_PNG := 256_000

static func read_skin(path: String = LOCAL_PATH) -> ImageTexture:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() < 33 or file.get_length() > MAX_PNG:
		return null
	var raw := file.get_buffer(file.get_length())
	var png_signature := PackedByteArray([137,80,78,71,13,10,26,10])
	if raw.slice(0,8) != png_signature or raw.slice(12,16).get_string_from_ascii() != "IHDR":
		return null
	if raw.slice(16,24) != PackedByteArray([0,0,0,64,0,0,0,64]):
		return null
	var image := Image.new()
	if image.load_png_from_buffer(raw) != OK or image.get_size() != Vector2i(64,64):
		return null
	return ImageTexture.create_from_image(image)

static func cover(parent: Node3D, texture: Texture2D, size: Vector3, origin: Vector3, uv: Vector2i, pixels: Vector3i, overlay: bool = false, segment: int = -1) -> MeshInstance3D:
	var inst := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = texture
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.roughness = .86
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if overlay:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		mat.alpha_scissor_threshold = .45
	inst.material_override = mat
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := pixels.x
	var h := pixels.y
	var d := pixels.z
	var seg_h := h if segment < 0 else h / 2
	var start_y: int = uv.y + d + (seg_h if segment == 1 else 0)
	var half := size * .5
	_face(surface,Vector3(0,0,half.z),Vector3.RIGHT*half.x,Vector3.UP*half.y,Vector3.BACK,Rect2(uv.x+d,start_y,w,seg_h))
	_face(surface,Vector3(0,0,-half.z),Vector3.LEFT*half.x,Vector3.UP*half.y,Vector3.FORWARD,Rect2(uv.x+2*d+w,start_y,w,seg_h))
	_face(surface,Vector3(-half.x,0,0),Vector3.BACK*half.z,Vector3.UP*half.y,Vector3.LEFT,Rect2(uv.x,start_y,d,seg_h))
	_face(surface,Vector3(half.x,0,0),Vector3.FORWARD*half.z,Vector3.UP*half.y,Vector3.RIGHT,Rect2(uv.x+d+w,start_y,d,seg_h))
	_face(surface,Vector3(0,half.y,0),Vector3.RIGHT*half.x,Vector3.FORWARD*half.z,Vector3.UP,Rect2(uv.x+d,uv.y,w,d))
	_face(surface,Vector3(0,-half.y,0),Vector3.RIGHT*half.x,Vector3.BACK*half.z,Vector3.DOWN,Rect2(uv.x+d+w,uv.y,w,d))
	inst.mesh = surface.commit()
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	inst.position = origin
	parent.add_child(inst)
	return inst

static func _face(surface: SurfaceTool, p: Vector3, x: Vector3, y: Vector3, normal: Vector3, uv: Rect2) -> void:
	var points := [p - x + y, p + x + y, p + x - y, p - x - y]
	var p_min := uv.position + Vector2.ONE * .01
	var p_max := uv.end - Vector2.ONE * .01
	var texels := [p_min,Vector2(p_max.x,p_min.y),p_max,Vector2(p_min.x,p_max.y)]
	for i in [0, 1, 2, 0, 2, 3]:
		surface.set_normal(normal)
		surface.set_uv(texels[i] / 64.0)
		surface.add_vertex(points[i])
