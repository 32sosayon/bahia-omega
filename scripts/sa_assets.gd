class_name SAAssets
extends RefCounted
## Loads extracted San Andreas model JSON + PNG textures + Skinned Peds (SkinPLG 0x0116)
## + Vehicles (with carcols.dat clearcoat paint) + Weapons + sa_port_data.json.
## Upgraded for 60 FPS static cell batching, wet-road weather PBR toggles, and contact shadows.

var data_dir: String
var port_data: Dictionary = {}
var world_origin := Vector3(2494.0, -1675.0, 13.3)
var landmarks: Array = []
var _models: Dictionary = {}
var _raw_surfaces: Dictionary = {}   # model_key -> {surfaces: [{verts, norms, uvs, mat}], col_faces, aabb, color}
var _ped_models: Dictionary = {}
var _ped_built_cache: Dictionary = {}
var _wep_models: Dictionary = {}
var _car_cache: Dictionary = {}
var _textures: Dictionary = {}
var _texture_alpha: Dictionary = {}
var _materials: Dictionary = {}
var _road_materials: Array[StandardMaterial3D] = []
var _avg: Dictionary = {}
var _shadow_mat: StandardMaterial3D = null
var wet_roads: bool = false

func _init(dir: String) -> void:
	data_dir = dir
	var pd_path := data_dir.path_join("sa_port_data.json")
	if FileAccess.file_exists(pd_path):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(pd_path))
		if parsed is Dictionary:
			port_data = parsed
	var wm_path := data_dir.path_join("world_meta.json")
	if FileAccess.file_exists(wm_path):
		var wm = JSON.parse_string(FileAccess.get_file_as_string(wm_path))
		if wm is Dictionary:
			var orig: Array = wm.get("origin", [2494.0, -1675.0, 13.3])
			if orig.size() >= 3:
				world_origin = Vector3(float(orig[0]), float(orig[1]), float(orig[2]))
			landmarks = wm.get("landmarks", [])

func set_wet_roads(is_wet: bool) -> void:
	wet_roads = is_wet
	for m in _road_materials:
		if m != null:
			m.roughness = 0.16 if is_wet else 0.58
			m.metallic = 0.24 if is_wet else 0.05
			m.metallic_specular = 0.85 if is_wet else 0.45

func create_contact_shadow(rx: float, rz: float, alpha: float = 0.52) -> MeshInstance3D:
	if _shadow_mat == null:
		var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
		for y in 32:
			for x in 32:
				var dx: float = (float(x) + 0.5) / 16.0 - 1.0
				var dy: float = (float(y) + 0.5) / 16.0 - 1.0
				var d: float = sqrt(dx * dx + dy * dy)
				var a: float = clampf((1.0 - d) * (1.0 - d), 0.0, 1.0) * 0.72
				img.set_pixel(x, y, Color(0.02, 0.02, 0.04, a))
		var tex := ImageTexture.create_from_image(img)
		_shadow_mat = StandardMaterial3D.new()
		_shadow_mat.albedo_texture = tex
		_shadow_mat.albedo_color = Color(1.0, 1.0, 1.0, alpha)
		_shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_shadow_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(rx * 2.0, rz * 2.0)
	qm.orientation = PlaneMesh.FACE_Y
	qm.material = _shadow_mat
	mi.mesh = qm
	mi.position.y = 0.04
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

func get_zone_name_at(godot_pos: Vector3) -> String:
	var gx: float = godot_pos.x + world_origin.x
	var gy: float = world_origin.y - godot_pos.z
	var zones: Array = port_data.get("zones", [])
	var best_name := ""
	var best_area: float = 1e18
	for z in zones:
		if z is Array and z.size() >= 6:
			var x1: float = float(z[2])
			var y1: float = float(z[3])
			var x2: float = float(z[4])
			var y2: float = float(z[5])
			if gx >= x1 and gx <= x2 and gy >= y1 and gy <= y2:
				var area: float = (x2 - x1) * (y2 - y1)
				if area > 1.0 and area < best_area:
					best_area = area
					best_name = str(z[0])
	if best_name != "":
		return best_name.to_upper()
	if godot_pos.distance_to(Vector3.ZERO) < 160.0:
		return "GROVE STREET 2026 (GANTON)"
	return "SAN ANDREAS"

func get_texture(tex_name: String) -> Texture2D:
	var key := tex_name.to_lower().strip_edges()
	if key == "":
		return null
	if _textures.has(key):
		return _textures[key]
	var tex: Texture2D = null
	var path := data_dir.path_join("textures").path_join(key + ".png")
	if FileAccess.file_exists(path):
		var img := Image.new()
		var bytes := FileAccess.get_file_as_bytes(path)
		var perr: int = img.load_png_from_buffer(bytes) if bytes.size() > 8 else ERR_FILE_CORRUPT
		if perr != OK:
			img = Image.load_from_file(path)
		if img != null and not img.is_empty():
			if OS.has_feature("mobile") and maxi(img.get_width(), img.get_height()) > 256:
				var sc: float = 256.0 / float(maxi(img.get_width(), img.get_height()))
				img.resize(maxi(1, int(img.get_width() * sc)), maxi(1, int(img.get_height() * sc)), Image.INTERPOLATE_BILINEAR)
			var w: int = img.get_width()
			var h: int = img.get_height()
			var acc := Color(0, 0, 0, 1)
			for yy in 4:
				var py: int = clampi(int((yy + 0.5) * h / 4.0), 0, h - 1)
				for xx in 4:
					var px: int = clampi(int((xx + 0.5) * w / 4.0), 0, w - 1)
					var c := img.get_pixel(px, py)
					acc += Color(c.r, c.g, c.b, 0.0)
			_avg[key] = Color(acc.r / 16.0, acc.g / 16.0, acc.b / 16.0, 1.0)
			_texture_alpha[key] = img.detect_alpha() != Image.ALPHA_NONE
			img.generate_mipmaps()
			tex = ImageTexture.create_from_image(img)
	_textures[key] = tex
	_trim(_textures, 220)
	return tex

func get_material(tex_name: String, color: Color, metallic_val: float = 0.0, rough_val: float = 0.86, is_glass: bool = false, double_sided: bool = false, clearcoat: bool = false) -> StandardMaterial3D:
	var low := tex_name.to_lower()
	var is_road: bool = (not clearcoat and not is_glass and metallic_val == 0.0) and (low.contains("road") or low.contains("tar") or low.contains("asph") or low.contains("street") or low.contains("freeway") or low.contains("crossing") or low.contains("pave"))
	var r_eff: float = rough_val
	var m_eff: float = metallic_val
	if is_road:
		r_eff = 0.16 if wet_roads else 0.58
		m_eff = 0.24 if wet_roads else 0.05
	elif not clearcoat and not is_glass and metallic_val == 0.0:
		if low.contains("win") or low.contains("glass") or low.contains("shop"):
			r_eff = 0.22
			m_eff = 0.24
		elif low.contains("metal") or low.contains("iron") or low.contains("chrome") or low.contains("steel"):
			r_eff = 0.34
			m_eff = 0.45
	var key := "%s|%s|%.2f|%.2f|%d|%d|%d" % [low, color.to_html(), m_eff, r_eff, 1 if is_glass else 0, 1 if double_sided else 0, 1 if clearcoat else 0]
	if _materials.has(key):
		return _materials[key]
	var m := StandardMaterial3D.new()
	var needs_cutout: bool = low.contains("tree") or low.contains("palm") or low.contains("bush") or low.contains("fence") or low.contains("wire") or low.contains("veg") or low.contains("leaf") or low.contains("plant") or low.contains("branch") or low.contains("rail") or low.contains("alpha") or low.contains("grate")
	m.cull_mode = BaseMaterial3D.CULL_DISABLED if (double_sided or is_glass or needs_cutout) else BaseMaterial3D.CULL_BACK
	m.roughness = r_eff
	m.metallic = m_eff
	m.metallic_specular = 0.72 if (m_eff > 0.1 or clearcoat) else 0.42
	if clearcoat:
		m.clearcoat_enabled = true
		m.clearcoat = 0.85
		m.clearcoat_roughness = 0.12
	if is_glass:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(0.06, 0.11, 0.16, 0.56)
		m.roughness = 0.10
		m.metallic = 0.32
		_materials[key] = m
		return m
	var tex := get_texture(tex_name) if tex_name != "" else null
	if tex != null:
		var image_alpha := bool(_texture_alpha.get(low.strip_edges(), false))
		# Trees and signage don't always have vegetation in their material name.
		# Detect cutouts from the original PNG, not by its name alone.
		if image_alpha and not clearcoat:
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.albedo_texture = tex
		m.albedo_color = color
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if OS.has_feature("mobile") else BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		if image_alpha and not clearcoat:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			m.alpha_scissor_threshold = 0.42
	else:
		m.albedo_color = Color(color.r, color.g, color.b, 1.0)
	_materials[key] = m
	if is_road:
		_road_materials.append(m)
	return m

func get_vehicle_info(model_name: String) -> Dictionary:
	var vehicles: Dictionary = port_data.get("vehicles", {})
	var k := model_name.to_lower()
	if vehicles.has(k):
		return vehicles[k]
	return {
		"model": k, "gameName": k.to_upper(), "mass": 1450.0, "maxVelKmh": 190.0,
		"maxSpeed": 42.0, "accel": 26.0, "brake": 24.0, "traction": 0.82,
		"steerLock": 0.58, "suspForce": 1.3, "suspDamp": 0.16, "colors": [[0x1e88e5, 0xeeeeee]]
	}

func get_vehicle_mods(model_name: String) -> Dictionary:
	var carmods: Dictionary = port_data.get("carmods", {})
	var k := model_name.to_lower()
	if carmods.has(k):
		return carmods[k]
	return {"nitro": true, "hydraulics": true, "spoiler": false}

func _hex_to_color(hex_val: int) -> Color:
	return Color(float((hex_val >> 16) & 0xFF) / 255.0, float((hex_val >> 8) & 0xFF) / 255.0, float(hex_val & 0xFF) / 255.0, 1.0)

## Returns parsed surface geometry for static cell mesh batching (60 FPS!).
func get_raw_surfaces(model_name: String) -> Dictionary:
	var key := model_name.to_lower()
	if _raw_surfaces.has(key):
		return _raw_surfaces[key]
	var out := {}
	var path := data_dir.path_join("models").path_join(key + ".json")
	if FileAccess.file_exists(path):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
		if parsed is Dictionary:
			out = _extract_raw(parsed)
	_raw_surfaces[key] = out
	_trim(_raw_surfaces, 420)
	return out

func _extract_raw(data: Dictionary) -> Dictionary:
	var surfaces: Array = []
	var col_faces := PackedVector3Array()
	var aabb := AABB()
	var has_pt := false
	var main_color := Color(0.6, 0.6, 0.6)
	var got_color := false
	for geom in data.get("geometries", []):
		var pos_f: Array = geom.get("positions", [])
		var uv_f: Array = geom.get("uvs", [])
		var vcount: int = pos_f.size() / 3
		if vcount == 0:
			continue
		var verts := PackedVector3Array()
		verts.resize(vcount)
		for i in vcount:
			var pt := Vector3(float(pos_f[i * 3]), float(pos_f[i * 3 + 1]), float(pos_f[i * 3 + 2]))
			verts[i] = pt
			if not has_pt:
				aabb = AABB(pt, Vector3.ZERO)
				has_pt = true
			else:
				aabb = aabb.expand(pt)
		var has_uv: bool = uv_f.size() >= vcount * 2
		for grp in geom.get("groups", []):
			var idx: Array = grp.get("indices", [])
			var tri_count: int = idx.size() / 3
			if tri_count == 0:
				continue
			var v := PackedVector3Array()
			var n := PackedVector3Array()
			var uv := PackedVector2Array()
			for t in tri_count:
				var ia: int = int(idx[t * 3])
				var ib: int = int(idx[t * 3 + 1])
				var ic: int = int(idx[t * 3 + 2])
				if ia < 0 or ib < 0 or ic < 0 or ia >= vcount or ib >= vcount or ic >= vcount:
					continue
				var a := verts[ia]
				var b := verts[ib]
				var c := verts[ic]
				var nrm := (b - a).cross(c - a)
				if nrm.length_squared() < 1e-12:
					continue
				nrm = nrm.normalized()
				v.append_array([a, c, b])
				n.append_array([nrm, nrm, nrm])
				col_faces.append_array([a, b, c])
				if has_uv:
					for k in [ia, ic, ib]:
						uv.append(Vector2(float(uv_f[k * 2]), float(uv_f[k * 2 + 1])))
				else:
					uv.append_array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
			if v.is_empty():
				continue
			var c_arr: Array = grp.get("color", [255, 255, 255, 255])
			var col := Color(int(c_arr[0]) / 255.0, int(c_arr[1]) / 255.0, int(c_arr[2]) / 255.0, 1.0)
			var tex_name := str(grp.get("tex", "")) if grp.get("tex", null) != null else ""
			if tex_name != "":
				col = Color.WHITE
			var mat := get_material(tex_name, col, 0.0, 0.86, false, false, false)
			surfaces.append({"v": v, "n": n, "uv": uv, "mat": mat})
			if not got_color:
				main_color = _avg.get(tex_name.to_lower(), col)
				got_color = true
	if surfaces.is_empty():
		return {}
	return {"surfaces": surfaces, "col_faces": col_faces, "aabb": aabb, "color": main_color}

func get_model(model_name: String) -> Dictionary:
	var key := model_name.to_lower()
	if _models.has(key):
		return _models[key]
	var raw := get_raw_surfaces(key)
	if raw.is_empty():
		_models[key] = {}
		return {}
	var mesh := ArrayMesh.new()
	for s in (raw["surfaces"] as Array):
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = s["v"]
		arrays[Mesh.ARRAY_NORMAL] = s["n"]
		arrays[Mesh.ARRAY_TEX_UV] = s["uv"]
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(mesh.get_surface_count() - 1, s["mat"])
	var aabb: AABB = raw["aabb"]
	var shape: Shape3D
	var is_small: bool = aabb.size.length() < 4.5 and not key.contains("road") and not key.contains("ground")
	if is_small:
		var bs := BoxShape3D.new()
		bs.size = Vector3(maxf(0.28, aabb.size.x), maxf(0.28, aabb.size.y), maxf(0.28, aabb.size.z))
		shape = bs
	else:
		var cs := ConcavePolygonShape3D.new()
		cs.backface_collision = true
		cs.set_faces(raw["col_faces"])
		shape = cs
	var res := {"mesh": mesh, "shape": shape, "aabb": aabb, "color": raw["color"]}
	_models[key] = res
	_trim(_models, 260)
	return res

## Limita las cachas para no quedarse sin RAM (movil y PC con poca memoria): suelta las entradas mas viejas.
## Los recursos que siguen en escena no se liberan porque conservan su propia referencia.
func _trim(d: Dictionary, max_n: int) -> void:
	if d.size() <= max_n:
		return
	var ks := d.keys()
	for i in range(ks.size() - max_n + max_n / 4):
		d.erase(ks[i])

func get_car(model_name: String, color_variant: int = -1) -> Dictionary:
	var key := model_name.to_lower()
	var vinfo := get_vehicle_info(key)
	var col_pairs: Array = vinfo.get("colors", [[0x2e7d32, 0xe0e0e0]])
	if col_pairs.is_empty():
		col_pairs = [[0x2e7d32, 0xe0e0e0]]
	var pair_idx: int = (absi(color_variant) if color_variant >= 0 else randi()) % col_pairs.size()
	var ckey := "%s|%d" % [key, pair_idx]
	if _car_cache.has(ckey):
		return _car_cache[ckey]
	var path := data_dir.path_join("models").path_join(key + ".json")
	if not FileAccess.file_exists(path):
		return {}
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (data is Dictionary):
		return {}
	var pair: Array = col_pairs[pair_idx]
	var prim_col := _hex_to_color(int(pair[0])) if pair.size() > 0 else Color(0.18, 0.5, 0.22)
	var sec_col := _hex_to_color(int(pair[1])) if pair.size() > 1 else Color(0.88, 0.88, 0.9)
	if key == "copcarla":
		prim_col = Color(0.06, 0.07, 0.09); sec_col = Color(0.95, 0.96, 0.98)
	elif key == "greenwoo" and color_variant == 0:
		prim_col = Color(0.18, 0.44, 0.26); sec_col = Color(0.82, 0.86, 0.88)
	elif key == "infernus" and color_variant == 0:
		prim_col = Color(0.92, 0.14, 0.18); sec_col = Color(0.95, 0.95, 0.97)
	elif key == "banshee" and color_variant == 0:
		prim_col = Color(0.12, 0.48, 0.96); sec_col = Color(0.96, 0.96, 0.98)

	var frames: Array = data.get("frames", [])
	var body := {}
	var wheel := {}
	for at in data.get("atomics", []):
		var fi: int = int(at["frameIdx"])
		var fname := str(frames[fi]["name"]).to_lower()
		if fname.contains("_dam") or fname.contains("vlo") or fname.contains("_dummy") or fname.begins_with("ug_"):
			continue
		var off := _frame_offset(frames, fi)
		if fname == "wheel":
			wheel[int(at["geomIdx"])] = Vector3.ZERO
		else:
			body[int(at["geomIdx"])] = off
	var res := _build_car_mesh(data, body, {"primary": prim_col, "secondary": sec_col})
	if res.is_empty():
		return {}
	var wheels := []
	for i in frames.size():
		var n := str(frames[i]["name"]).to_lower()
		if n.begins_with("wheel_") and n.ends_with("_dummy"):
			wheels.append({"pos": _frame_offset(frames, i), "front": n.contains("f_"), "left": n.contains("_l")})
	var wm := _build_car_mesh(data, wheel, {})
	res["wheel_mesh"] = wm.get("mesh", null)
	res["wheels"] = wheels
	res["primary_color"] = prim_col
	res["secondary_color"] = sec_col
	res["info"] = vinfo
	res["mods"] = get_vehicle_mods(key)
	_car_cache[ckey] = res
	_trim(_car_cache, 36)
	return res

func get_weapon_mesh(wep_name: String) -> ArrayMesh:
	var key := wep_name.to_lower()
	if _wep_models.has(key):
		return _wep_models[key]
	var path := data_dir.path_join("models").path_join("wep_" + key + ".json")
	if not FileAccess.file_exists(path):
		_wep_models[key] = null
		return null
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (data is Dictionary):
		_wep_models[key] = null
		return null
	var built := _build_car_mesh(data, {}, {})
	var m: ArrayMesh = built.get("mesh", null)
	_wep_models[key] = m
	return m

func create_skinned_ped(model_name: String, _tint: Color = Color.WHITE) -> Dictionary:
	var key := model_name.to_lower()
	var bp: Dictionary
	if _ped_built_cache.has(key):
		bp = _ped_built_cache[key]
	else:
		bp = _build_ped_blueprint(key)
		_ped_built_cache[key] = bp
	if bp.is_empty():
		return {}
	var root := Node3D.new()
	root.name = "Ped_" + key
	var skel := Skeleton3D.new()
	skel.name = "Skeleton3D"
	root.add_child(skel)
	var mi := MeshInstance3D.new()
	mi.name = "PedMesh"
	mi.mesh = bp["mesh"]
	mi.visibility_range_end = 78.0
	skel.add_child(mi)
	var has_skin: bool = bool(bp["has_skin"])
	if has_skin:
		var parents: Array = bp["parents"]
		var world_pivots: Array = bp["world_pivots"]
		for i in 13:
			skel.add_bone("b_%d" % i)
		for i in 13:
			var p_idx: int = int(parents[i])
			if p_idx >= 0:
				skel.set_bone_parent(i, p_idx)
			var local_pos: Vector3 = world_pivots[i] if p_idx < 0 else (world_pivots[i] - world_pivots[p_idx])
			skel.set_bone_rest(i, Transform3D(Basis.IDENTITY, local_pos))
			skel.set_bone_pose_position(i, local_pos)
			skel.set_bone_pose_rotation(i, Quaternion.IDENTITY)
		mi.skin = bp["skin"]
		mi.skeleton = NodePath("..")
	return {
		"root": root,
		"skeleton": skel if has_skin else null,
		"mesh": mi,
		"side_sign": float(bp["side_sign"]),
		"base_pelvis_y": float(bp["base_pelvis_y"])
	}

func _build_ped_blueprint(key: String) -> Dictionary:
	if not _ped_models.has(key):
		var path := data_dir.path_join("models").path_join("ped_" + key + ".json")
		_ped_models[key] = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	var data = _ped_models[key]
	if not (data is Dictionary) or data.get("geometries", []).is_empty():
		return {}
	var geom: Dictionary = data["geometries"][0]
	var pos_f: Array = geom.get("positions", [])
	var norm_f: Array = geom.get("normals", [])
	var uv_f: Array = geom.get("uvs", [])
	var skin_i: Array = geom.get("skinIndices", [])
	var skin_w: Array = geom.get("skinWeights", [])
	var rig: Dictionary = data.get("pedRig", {})
	var vcount: int = pos_f.size() / 3
	if vcount == 0:
		return {}
	var has_skin: bool = skin_i.size() == vcount * 4 and skin_w.size() == vcount * 4 and not rig.is_empty()
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	verts.resize(vcount)
	norms.resize(vcount)
	var has_norm: bool = norm_f.size() == pos_f.size()
	for i in vcount:
		verts[i] = Vector3(float(pos_f[i * 3]), float(pos_f[i * 3 + 1]), float(pos_f[i * 3 + 2]))
		norms[i] = Vector3(float(norm_f[i * 3]), float(norm_f[i * 3 + 1]), float(norm_f[i * 3 + 2])).normalized() if has_norm else Vector3.UP
	var has_uv: bool = uv_f.size() >= vcount * 2
	var mesh := ArrayMesh.new()
	for grp in geom.get("groups", []):
		var idx: Array = grp.get("indices", [])
		var tri_count: int = idx.size() / 3
		if tri_count == 0:
			continue
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		var uv := PackedVector2Array()
		var bones := PackedInt32Array()
		var weights := PackedFloat32Array()
		for t in tri_count:
			var ia: int = int(idx[t * 3])
			var ib: int = int(idx[t * 3 + 1])
			var ic: int = int(idx[t * 3 + 2])
			if ia >= vcount or ib >= vcount or ic >= vcount:
				continue
			var face_n := (verts[ib] - verts[ia]).cross(verts[ic] - verts[ia])
			if face_n.length_squared() < 1e-12:
				continue
			face_n = face_n.normalized()
			for cid in [ia, ic, ib]:
				v.append(verts[cid])
				n.append(norms[cid] if has_norm else face_n)
				uv.append(Vector2(float(uv_f[cid * 2]), float(uv_f[cid * 2 + 1])) if has_uv else Vector2.ZERO)
				if has_skin:
					var b0: int = clampi(int(skin_i[cid * 4]), 0, 12)
					var b1: int = clampi(int(skin_i[cid * 4 + 1]), 0, 12)
					var b2: int = clampi(int(skin_i[cid * 4 + 2]), 0, 12)
					var b3: int = clampi(int(skin_i[cid * 4 + 3]), 0, 12)
					var w0: float = float(skin_w[cid * 4])
					var w1: float = float(skin_w[cid * 4 + 1])
					var w2: float = float(skin_w[cid * 4 + 2])
					var w3: float = float(skin_w[cid * 4 + 3])
					var wsum: float = w0 + w1 + w2 + w3
					if wsum > 0.0001:
						w0 /= wsum; w1 /= wsum; w2 /= wsum; w3 /= wsum
					else:
						w0 = 1.0; w1 = 0.0; w2 = 0.0; w3 = 0.0
					bones.append_array([b0, b1, b2, b3])
					weights.append_array([w0, w1, w2, w3])
		if v.is_empty():
			continue
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = v
		arrays[Mesh.ARRAY_NORMAL] = n
		arrays[Mesh.ARRAY_TEX_UV] = uv
		if has_skin:
			arrays[Mesh.ARRAY_BONES] = bones
			arrays[Mesh.ARRAY_WEIGHTS] = weights
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(mesh.get_surface_count() - 1, get_material(str(grp.get("tex", key)), Color.WHITE, 0.0, 0.78, false))
	if mesh.get_surface_count() == 0:
		return {}
	var side_sign: float = float(rig.get("sideSign", 1.0))
	var base_pelvis_y: float = 0.94
	var parents: Array = rig.get("parents", [-1, 0, 1, 1, 3, 1, 5, 0, 7, 8, 0, 10, 11])
	var world_pivots: Array[Vector3] = []
	var skin: Skin = null
	if has_skin:
		var wp_raw: Array = rig.get("worldPivots", [])
		for i in 13:
			var p_arr: Array = wp_raw[i] if i < wp_raw.size() else [0, 0.95, 0]
			world_pivots.append(Vector3(float(p_arr[0]), float(p_arr[1]), float(p_arr[2])))
		base_pelvis_y = world_pivots[0].y
		skin = Skin.new()
		for i in 13:
			skin.add_bind(i, Transform3D(Basis.IDENTITY, -world_pivots[i]))
	_ped_models[key] = null
	return {"mesh": mesh, "has_skin": has_skin, "parents": parents, "world_pivots": world_pivots, "skin": skin, "side_sign": side_sign, "base_pelvis_y": base_pelvis_y}

func _frame_offset(frames: Array, idx: int) -> Vector3:
	var total := Vector3.ZERO
	var i: int = idx
	var guard: int = 0
	while i >= 0 and guard < 16:
		var m: Array = frames[i]["m"]
		total += Vector3(float(m[9]), float(m[11]), -float(m[10]))
		i = int(frames[i]["parent"])
		guard += 1
	return total

func _build_car_mesh(data: Dictionary, only: Dictionary, paint_opts: Dictionary) -> Dictionary:
	var mesh := ArrayMesh.new()
	var has_paint := not paint_opts.is_empty()
	var gi: int = -1
	for geom in data.get("geometries", []):
		gi += 1
		var goff := Vector3.ZERO
		if not only.is_empty():
			if not only.has(gi):
				continue
			goff = only[gi]
		var pos_f: Array = geom.get("positions", [])
		var uv_f: Array = geom.get("uvs", [])
		var vcount: int = pos_f.size() / 3
		if vcount == 0:
			continue
		var verts := PackedVector3Array()
		verts.resize(vcount)
		for i in vcount:
			verts[i] = Vector3(float(pos_f[i * 3]), float(pos_f[i * 3 + 1]), float(pos_f[i * 3 + 2])) + goff
		var has_uv: bool = uv_f.size() >= vcount * 2
		for grp in geom.get("groups", []):
			var idx: Array = grp.get("indices", [])
			var tri_count: int = idx.size() / 3
			if tri_count == 0:
				continue
			var v := PackedVector3Array()
			var n := PackedVector3Array()
			var uv := PackedVector2Array()
			for t in tri_count:
				var ia: int = int(idx[t * 3])
				var ib: int = int(idx[t * 3 + 1])
				var ic: int = int(idx[t * 3 + 2])
				if ia >= vcount or ib >= vcount or ic >= vcount:
					continue
				var nrm := (verts[ib] - verts[ia]).cross(verts[ic] - verts[ia])
				if nrm.length_squared() < 1e-12:
					continue
				nrm = nrm.normalized()
				v.append_array([verts[ia], verts[ic], verts[ib]])
				n.append_array([nrm, nrm, nrm])
				if has_uv:
					for k in [ia, ic, ib]:
						uv.append(Vector2(float(uv_f[k * 2]), float(uv_f[k * 2 + 1])))
				else:
					uv.append_array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
			if v.is_empty():
				continue
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = v
			arrays[Mesh.ARRAY_NORMAL] = n
			arrays[Mesh.ARRAY_TEX_UV] = uv
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			var c_arr: Array = grp.get("color", [255, 255, 255, 255])
			var r_i: int = int(c_arr[0])
			var g_i: int = int(c_arr[1])
			var b_i: int = int(c_arr[2])
			var a_i: int = int(c_arr[3]) if c_arr.size() > 3 else 255
			var col := Color(r_i / 255.0, g_i / 255.0, b_i / 255.0, 1.0)
			var tex_name := str(grp.get("tex", "")) if grp.get("tex", null) != null else ""
			var is_car_paint := false
			var is_glass := false
			if has_paint:
				if r_i == 60 and g_i == 255 and b_i == 0:
					col = paint_opts["primary"]; is_car_paint = true
				elif r_i == 255 and g_i == 0 and b_i == 175:
					col = paint_opts["secondary"]; is_car_paint = true
				elif a_i < 235 or tex_name.to_lower().contains("shatter"):
					is_glass = true
				elif tex_name != "":
					col = Color.WHITE
			elif tex_name != "":
				col = Color.WHITE
			var met: float = 0.54 if is_car_paint else (0.20 if has_paint else 0.0)
			var rgh: float = 0.16 if is_car_paint else (0.42 if has_paint else 0.86)
			mesh.surface_set_material(mesh.get_surface_count() - 1, get_material(tex_name, col, met, rgh, is_glass, has_paint, is_car_paint))
	if mesh.get_surface_count() == 0:
		return {}
	return {"mesh": mesh, "aabb": mesh.get_aabb()}
