class_name SAMap
extends Node3D
## High-FPS 60-FPS-ready San Andreas Map Streamer:
## - Splits each 200m chunk into 100m x 100m spatial cells.
## - Batches all static roads/buildings/trees per cell by material into ONE merged ArrayMesh
##   + ONE StaticBody3D (slashing ~2,200 draw calls down to ~60-110!).
## - Keeps small interactive props (<4.5m) as destructible SAObject nodes.
## - Runs real-time camera frustum + distance sector culling ("solo se renderice donde estoy yo").

var DATA_DIR: String = GameData.sa_dir()
const RADIUS := 1
const CELL_SIZE := 100.0

## Geometria acumulada por material. Es un objeto (no un Dictionary) porque en Godot 4.7
## los PackedArray guardados en un Dictionary se copian al leerlos y los append_array se pierden.
class GeoBucket:
	var mat: Material = null
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()

var is_sa: bool = true
var fast_load: bool = true
var assets: SAAssets
var chunk_size: float = 200.0
var loaded: Dictionary = {}        # "cx_cz" -> Node3D
var cells: Dictionary = {}         # "gx_gz" -> {node: Node3D, center: Vector3, chunk: String}
var available: Dictionary = {}
var chunks: Dictionary = {}
var placed: Dictionary = {}
const PLACED_SAVE := "user://bloques_colocados_v1.json"
const PLACED_LIMIT := 4096
var _placed_save_timer: Timer
var _loading_blocks := false
var glow_mat := ShaderMaterial.new()
var _last_key: String = ""
var _chunk_queue: Array = []       # chunks waiting to build cells incrementally
var _debris: Array = []
var visible_cells: int = 0
var total_cells: int = 0
var total_objects: int = 0

# Global material batching — merges all visible cells into ONE mesh per unique material.
# Cuts DC from N_cells×M_mats → M_unique_global_mats (SA reuses textures heavily).
var _cell_geo: Dictionary = {}     # ckey -> {mat_id: {v,n,uv}}
var _mat_map: Dictionary = {}      # mat_id -> Material
var _render_mi: MeshInstance3D = null
var _vis_set: Array = []           # last rendered visible ckeys (change detection)

func _init() -> void:
	assets = SAAssets.new(DATA_DIR)

var local_coast: Node3D

func _ready() -> void:
	_placed_save_timer = Timer.new()
	_placed_save_timer.one_shot = true
	_placed_save_timer.wait_time = 0.7
	add_child(_placed_save_timer)
	_placed_save_timer.timeout.connect(save_edits)
	_load_placed_blocks()
	var meta_path := DATA_DIR.path_join("world_meta.json")
	var meta: Variant = null
	if FileAccess.file_exists(meta_path):
		var parser := JSON.new()
		if parser.parse(FileAccess.get_file_as_string(meta_path)) == OK:
			meta = parser.data
	if meta is Dictionary:
		var raw_size: Variant = meta.get("chunkSize", 200)
		var ids: Variant = meta.get("chunks", [])
		if (raw_size is float or raw_size is int) and float(raw_size) > 0 and ids is Array:
			chunk_size = float(raw_size)
			for k in ids:
				available[str(k)] = true
			if available.has("0_0") and FileAccess.file_exists(DATA_DIR.path_join("world_chunks/c_0_0.json")):
				return
	available.clear()
	is_sa = false
	local_coast = preload("res://scripts/costa_local.gd").new()
	add_child(local_coast)
	total_objects = local_coast.build()
	print("Bahía Omega: modo Costa Violeta autónomo; sin datos externos de San Andreas.")

func force_reload_around(p: Vector3) -> void:
	_last_key = ""
	fast_load = true
	update_around(p)

func update_around(p: Vector3) -> void:
	if not is_sa:
		return
	var cx: int = int(floor(p.x / chunk_size))
	var cz: int = int(floor(p.z / chunk_size))
	var key := "%d_%d" % [cx, cz]
	if key == _last_key:
		return
	_last_key = key
	var want := {}
	for dx in range(-RADIUS, RADIUS + 1):
		for dz in range(-RADIUS, RADIUS + 1):
			want["%d_%d" % [cx + dx, cz + dz]] = true
	for k in loaded.keys():
		if not want.has(k):
			(loaded[k] as Node).queue_free()
			loaded.erase(k)
			chunks.erase(k)
			for ck in cells.keys():
				if str(cells[ck]["chunk"]) == k:
					_cell_geo.erase(ck)
					cells.erase(ck)
			_vis_set.clear()  # force global mesh rebuild after unload
	var keys := want.keys()
	keys.sort_custom(func(a, b): return _dist2(a, cx, cz) < _dist2(b, cx, cz))
	for k in keys:
		if not loaded.has(k) and available.has(k):
			_queue_chunk(k)

func _dist2(k: String, cx: int, cz: int) -> int:
	var p := k.split("_")
	var dx: int = int(p[0]) - cx
	var dz: int = int(p[1]) - cz
	return dx * dx + dz * dz

func _queue_chunk(key: String) -> void:
	var path := DATA_DIR.path_join("world_chunks").path_join("c_%s.json" % key)
	if not FileAccess.file_exists(path):
		return
	var rows = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (rows is Array):
		return
	var holder := Node3D.new()
	holder.name = "chunk_" + key
	add_child(holder)
	loaded[key] = holder
	chunks[key] = true

	# Group placements into 100m x 100m spatial cells for ultra-fast culling & draw-call batching
	var by_cell: Dictionary = {}
	for e in rows:
		var px: float = float(e[2])
		var pz: float = float(e[4])
		var gx: int = int(floor(px / CELL_SIZE))
		var gz: int = int(floor(pz / CELL_SIZE))
		var ckey := "%d_%d" % [gx, gz]
		if not by_cell.has(ckey):
			by_cell[ckey] = {"gx": gx, "gz": gz, "rows": []}
		(by_cell[ckey]["rows"] as Array).append(e)

	for ckey in by_cell.keys():
		var rec: Dictionary = by_cell[ckey]
		_chunk_queue.append({
			"chunk": key,
			"ckey": "%s|%s" % [key, ckey],
			"holder": holder,
			"gx": int(rec["gx"]),
			"gz": int(rec["gz"]),
			"rows": rec["rows"]
		})

func _process(_dt: float) -> void:
	# Build 2 cells per frame during startup, 1 cell per frame while playing so FPS stays silky smooth
	var budget: int = 3 if fast_load else 1
	while budget > 0 and not _chunk_queue.is_empty():
		var job: Dictionary = _chunk_queue.pop_front()
		var holder_v: Variant = job["holder"]   # sin tipo: si el trozo ya se descargo, el objeto esta liberado
		var chunk_k: String = str(job["chunk"])
		if not is_instance_valid(holder_v) or not loaded.has(chunk_k):
			continue
		_build_cell(job)
		budget -= 1

func _build_cell(job: Dictionary) -> void:
	var holder: Node3D = job["holder"]
	var gx: int = int(job["gx"])
	var gz: int = int(job["gz"])
	var rows: Array = job["rows"]
	var cell_node := Node3D.new()
	cell_node.name = "cell_%d_%d" % [gx, gz]
	holder.add_child(cell_node)

	# Batch all static geometry by material into ONE ArrayMesh + ONE StaticBody3D per cell!
	var mat_buckets: Dictionary = {}     # mat_id -> GeoBucket
	var static_col := PackedVector3Array()
	var dbg_t0: int = Time.get_ticks_usec()
	var dbg_empty: int = 0
	var dbg_brk: int = 0
	var dbg_static: int = 0

	for e in rows:
		var mname := str(e[0])
		var raw := assets.get_raw_surfaces(mname)
		if raw.is_empty():
			dbg_empty += 1
			continue
		var aabb: AABB = raw["aabb"]
		var diag: float = aabb.size.length()
		var low := mname.to_lower()
		var is_breakable: bool = diag < 4.5 and not low.contains("road") and not low.contains("ground") and not low.contains("land") and not low.contains("grass")
		var q := Quaternion(-float(e[5]), -float(e[7]), float(e[6]), float(e[8])).normalized()
		var xf := Transform3D(Basis(q), Vector3(float(e[2]), float(e[3]), float(e[4])))
		total_objects += 1

		if is_breakable:
			dbg_brk += 1
			var model := assets.get_model(mname)
			if not model.is_empty():
				var obj := SAObject.new()
				obj.setup(mname, model)
				cell_node.add_child(obj)
				obj.transform = xf
		else:
			dbg_static += 1
			# Godot 4.7: (dict["v"] as PackedVector3Array).append_array(...) trabaja sobre una COPIA y se pierde.
			# Por eso los buckets son objetos (GeoBucket) y los arrays se modifican como miembros.
			var xf_rot := Transform3D(xf.basis, Vector3.ZERO)
			for s in (raw["surfaces"] as Array):
				var mat: Material = s["mat"]
				var mid: int = mat.get_instance_id()
				var bkt: GeoBucket = mat_buckets.get(mid)
				if bkt == null:
					bkt = GeoBucket.new()
					bkt.mat = mat
					mat_buckets[mid] = bkt
				# Transform3D * PackedVector3Array se hace en nativo (mucho mas rapido que el bucle en GDScript)
				bkt.v.append_array(xf * (s["v"] as PackedVector3Array))
				bkt.n.append_array(xf_rot * (s["n"] as PackedVector3Array))
				bkt.uv.append_array(s["uv"] as PackedVector2Array)
			static_col.append_array(xf * (raw["col_faces"] as PackedVector3Array))

	# Store geometry per cell for global batching (no per-cell MeshInstance3D)
	var ckey_str: String = str(job["ckey"])
	if not mat_buckets.is_empty():
		var geo: Dictionary = {}
		for mid in mat_buckets.keys():
			var bkt: GeoBucket = mat_buckets[mid]
			if bkt.v.is_empty():
				continue
			_mat_map[mid] = bkt.mat
			geo[mid] = bkt
		_cell_geo[ckey_str] = geo
		_vis_set.clear()  # force rebuild on next cull

	if not static_col.is_empty():
		var sb := StaticBody3D.new()
		sb.collision_layer = 1
		sb.collision_mask = 0
		var cs := CollisionShape3D.new()
		var shape := ConcavePolygonShape3D.new()
		shape.backface_collision = true
		shape.set_faces(static_col)
		cs.shape = shape
		sb.add_child(cs)
		cell_node.add_child(sb)

	if OS.get_cmdline_user_args().has("--mapdbg"):
		var gv: int = 0
		var geo_dbg: Dictionary = _cell_geo.get(ckey_str, {})
		for mid2 in geo_dbg.keys():
			gv += (geo_dbg[mid2] as GeoBucket).v.size()
		print("CELL ", ckey_str, " rows=", rows.size(), " rawempty=", dbg_empty, " breakable=", dbg_brk, " static=", dbg_static, " mats=", mat_buckets.size(), " verts=", gv, " col=", static_col.size(), " ms=", (Time.get_ticks_usec() - dbg_t0) / 1000)
	var center := Vector3((float(gx) + 0.5) * CELL_SIZE, 0.0, (float(gz) + 0.5) * CELL_SIZE)
	cells[str(job["ckey"])] = {"node": cell_node, "center": center, "chunk": str(job["chunk"])}
	total_cells = cells.size()

## Renders ONLY cells near the player and inside the forward camera cone ("solo donde estoy yo").
func cull_for_camera(cam_pos: Vector3, cam_fwd: Vector3, max_dist: float) -> void:
	var fwd2 := Vector2(cam_fwd.x, cam_fwd.z).normalized()
	var cp2 := Vector2(cam_pos.x, cam_pos.z)
	var vis: int = 0
	var max_r: float = max_dist + CELL_SIZE * 0.72
	var new_vis: Array = []
	for k in cells.keys():
		var rec: Dictionary = cells[k]
		var n: Node3D = rec["node"]
		if not is_instance_valid(n):
			continue
		var c: Vector3 = rec["center"]
		var to := Vector2(c.x, c.z) - cp2
		var d: float = to.length()
		var show: bool = false
		if d < 88.0:
			show = true
		elif d < max_r:
			var dot_v: float = to.normalized().dot(fwd2)
			show = dot_v > -0.18
		n.visible = show
		if show:
			new_vis.append(k)
			vis += 1
	visible_cells = vis
	# Rebuild global render mesh only when visible set actually changes
	new_vis.sort()
	if new_vis != _vis_set:
		_rebuild_render(new_vis)

## Rebuilds ONE global MeshInstance3D with surfaces per unique material from all visible cells.
## Replaces per-cell MeshInstances — DC drops from N_cells×M_mats to M_unique_global_mats.
func _rebuild_render(vis_ckeys: Array) -> void:
	var global_buckets: Dictionary = {}   # mat_id -> GeoBucket
	for ckey in vis_ckeys:
		var geo: Dictionary = _cell_geo.get(ckey, {})
		for mid in geo:
			var src: GeoBucket = geo[mid]
			var dst: GeoBucket = global_buckets.get(mid)
			if dst == null:
				dst = GeoBucket.new()
				dst.mat = src.mat
				global_buckets[mid] = dst
			dst.v.append_array(src.v)
			dst.n.append_array(src.n)
			dst.uv.append_array(src.uv)
	var merged := ArrayMesh.new()
	for mid in global_buckets:
		var bkt: GeoBucket = global_buckets[mid]
		if bkt.v.is_empty():
			continue
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = bkt.v
		arrays[Mesh.ARRAY_NORMAL] = bkt.n
		arrays[Mesh.ARRAY_TEX_UV] = bkt.uv
		merged.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		merged.surface_set_material(merged.get_surface_count() - 1, bkt.mat)
	if _render_mi == null:
		_render_mi = MeshInstance3D.new()
		_render_mi.name = "global_render_mesh"
		_render_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_render_mi)
	_render_mi.mesh = merged
	_vis_set = vis_ckeys.duplicate()

func is_ready_at(p: Vector3) -> bool:
	var key := "%d_%d" % [int(floor(p.x / chunk_size)), int(floor(p.z / chunk_size))]
	if not available.has(key):
		return true
	if not loaded.has(key):
		return false
	for j in _chunk_queue:
		if str(j["chunk"]) == key:
			return false
	return true

func loaded_count() -> int:
	return loaded.size()

func save_edits() -> void:
	var rows: Array = []
	for tile: Vector3i in placed:
		rows.append([tile.x, tile.y, tile.z, get_block(tile)])
	var pending := PLACED_SAVE + ".tmp"
	var stream := FileAccess.open(pending, FileAccess.WRITE)
	if stream == null:
		push_warning("No se pudieron guardar los bloques colocados")
		return
	stream.store_string(JSON.stringify({"version": 1, "bloques": rows}))
	stream.close()
	var err := DirAccess.rename_absolute(ProjectSettings.globalize_path(pending), ProjectSettings.globalize_path(PLACED_SAVE))
	if err != OK:
		push_warning("No se pudo actualizar el guardado de bloques: " + error_string(err))

func _load_placed_blocks() -> void:
	if OS.get_cmdline_user_args().has("--fresh") or not FileAccess.file_exists(PLACED_SAVE):
		return
	var f := FileAccess.open(PLACED_SAVE, FileAccess.READ)
	if f == null or f.get_length() > 512000:
		return
	var parser := JSON.new()
	if parser.parse(f.get_as_text()) != OK or not (parser.data is Dictionary):
		return
	var data: Dictionary = parser.data
	if data.get("version", 0) != 1 or not (data.get("bloques") is Array):
		return
	_loading_blocks = true
	for r: Variant in data["bloques"]:
		if placed.size() >= PLACED_LIMIT:
			break
		if not (r is Array) or r.size() != 4 or r.any(func(v: Variant) -> bool: return not (v is float or v is int)):
			continue
		set_block(Vector3i(int(r[0]), int(r[1]), int(r[2])), int(r[3]))
	_loading_blocks = false

func _block_edited() -> void:
	if not _loading_blocks and not OS.get_cmdline_user_args().has("--fresh") and is_instance_valid(_placed_save_timer):
		_placed_save_timer.start()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and is_instance_valid(_placed_save_timer) and not _placed_save_timer.is_stopped():
		save_edits()

func zone_name(p: Vector3) -> String:
	return assets.get_zone_name_at(p) if is_sa else "COSTA VIOLETA"

func get_block(p: Vector3i) -> int:
	return int((placed[p] as Node).get_meta("block_id", Blocks.AIR)) if placed.has(p) else Blocks.AIR

func set_block(p: Vector3i, id: int) -> void:
	if not Blocks.valid(id) or absi(p.x) > 12000 or absi(p.y) > 12000 or absi(p.z) > 12000:
		return
	if id == Blocks.AIR:
		if placed.has(p):
			var existing := placed[p] as CollisionObject3D
			existing.collision_layer = 0
			existing.queue_free()
			placed.erase(p)
			_block_edited()
		return
	if placed.has(p) or placed.size() >= PLACED_LIMIT:
		return
	var b := Blocks.make_buildable(id)
	b.set_meta("block_id", id)
	b.set_meta("block_pos", p)
	b.add_to_group("placed_block")
	add_child(b)
	b.global_position = Vector3(p) + Vector3(0.5, 0.5, 0.5)
	placed[p] = b
	_block_edited()

func break_block(p: Vector3i, impulse: Vector3 = Vector3.ZERO, make_debris: bool = true) -> int:
	var id := get_block(p)
	if not Blocks.breakable(id):
		return Blocks.AIR
	set_block(p, Blocks.AIR)
	if make_debris and not Blocks.shape_name(id) in Blocks.NON_SOLID:
		spawn_debris(Vector3(p) + Vector3(0.5, 0.5, 0.5), id, impulse)
	return id

func check_collapse(_seeds: Array) -> void:
	pass

func hit_object(collider: Object, dir: Vector3) -> bool:
	if collider is SAObject:
		return (collider as SAObject).destroy(false, dir)
	if collider is RigidBody3D and (collider as Node).has_method("on_hit_impulse"):
		collider.on_hit_impulse(dir * 16.0)
		return true
	if collider is CollisionObject3D and (collider as Node).is_in_group("placed_block"):
		var p: Vector3i = collider.get_meta("block_pos")
		return placed.get(p) == collider and break_block(p, dir) != Blocks.AIR
	return false

func spawn_debris(pos: Vector3, id: int, vel: Vector3, size: float = 0.85) -> RigidBody3D:
	var rb := RigidBody3D.new()
	rb.collision_layer = 2
	rb.collision_mask = 1 | 2 | 8 | 16
	rb.mass = maxf(float(Blocks.MASS[id]) * size * size * size, 2.0)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE * size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Blocks.COLORS[id]
	bm.material = mat
	mi.mesh = bm
	rb.add_child(mi)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3.ONE * size
	cs.shape = bs
	rb.add_child(cs)
	add_child(rb)
	rb.global_position = pos
	rb.linear_velocity = vel
	rb.angular_velocity = Vector3(randf_range(-5, 5), randf_range(-5, 5), randf_range(-5, 5))
	_debris.append(rb)
	while _debris.size() > 48:
		var old = _debris.pop_front()
		if is_instance_valid(old):
			old.queue_free()
	get_tree().create_timer(randf_range(8.0, 14.0)).timeout.connect(func():
		if is_instance_valid(rb):
			_debris.erase(rb)
			rb.queue_free())
	return rb

func explode(center_pos: Vector3, radius: float, power: float) -> int:
	var n: int = 0
	for o in get_tree().get_nodes_in_group("sa_object"):
		var so := o as SAObject
		if so == null or so.broken or so.terrain:
			continue
		var w: AABB = so.global_transform * so.aabb
		var d: float = w.get_center().distance_to(center_pos) - w.size.length() * 0.5
		if d < radius:
			if so.destroy(false, (w.get_center() - center_pos).normalized()):
				n += 1
	for tile: Vector3i in placed.keys():
		var b := placed[tile] as Node3D
		if b.global_position.distance_to(center_pos) < radius * 1.4:
			if break_block(tile, (b.global_position - center_pos).normalized() * power * 0.4) != Blocks.AIR:
				n += 1
	_push_bodies(center_pos, radius * 2.5, power)
	get_tree().call_group("creature", "on_explosion", center_pos, radius * 2.2, power)
	return n

func _push_bodies(center_pos: Vector3, radius: float, power: float) -> void:
	var q := PhysicsShapeQueryParameters3D.new()
	var sph := SphereShape3D.new()
	sph.radius = radius
	q.shape = sph
	q.transform = Transform3D(Basis(), center_pos)
	q.collision_mask = 2 | 8 | 32
	for hit in get_world_3d().direct_space_state.intersect_shape(q, 64):
		var body = hit["collider"]
		if body is RigidBody3D:
			var off: Vector3 = (body as RigidBody3D).global_position - center_pos
			var falloff: float = clampf(1.0 - off.length() / radius, 0.0, 1.0)
			var imp: Vector3 = (off.normalized() + Vector3(0, 0.65, 0)).normalized() * power * falloff * (body as RigidBody3D).mass
			(body as RigidBody3D).apply_impulse(imp, Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * 0.5)
			if body.has_method("damage"):
				body.damage(power * falloff * 4.0)
			elif body.has_method("on_hit_impulse"):
				body.on_hit_impulse(imp / maxf(1.0, (body as RigidBody3D).mass))
