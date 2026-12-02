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
const EDGE_KEEP_MARGIN := 30.0
const DISTANCE_HYSTERESIS := 16.0
const MAX_SURFACES_PER_BATCH := 180
const OVERLAP_PREFETCH := 60.0
# v1.4 map: six sectors intersect triangles whose placements are owned by
# non-adjacent sectors. Derived from the original model X/Z triangle bounds.
# Queue only these additional owners, rather than loading a permanent 5×5.
const SA_ORIGINAL_CROSS_BORDER := {
	"-21_-3": ["-21_-5"],
	"-20_-5": ["-18_-5"],
	"-19_-5": ["-21_-5"],
	"-17_-3": ["-16_-1"],
	"-16_-3": ["-16_-1"],
	"-16_0": ["-17_-2"],
}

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
var _stream_focus: Vector3 = Vector3.ZERO
var _pending_cells: Dictionary = {}
var _cross_border: Dictionary = {}
var _cross_border_loaded: Array = []
var _render_dirty := true
var _chunk_queue: Array = []       # chunks waiting to build cells incrementally
var _debris: Array = []
var visible_cells: int = 0
var total_cells: int = 0
var total_objects: int = 0

# Global material batching groups visible cells by unique material across bounded meshes.
# Cuts DC from N_cells×M_mats → M_unique_global_mats (SA reuses textures heavily).
var _cell_geo: Dictionary = {}     # ckey -> {mat_id: {v,n,uv}}
var _render_mi: MeshInstance3D = null
var _render_parts: Array[MeshInstance3D] = []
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
				var origin: Variant = meta.get("origin", [])
				if int(meta.get("totalPlacements", 0)) == 25580 and ids.size() == 781 and is_equal_approx(chunk_size, 200.0) and origin == [2494.0, -1675.0, 13.3]:
					_cross_border = SA_ORIGINAL_CROSS_BORDER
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
	_stream_focus = p
	var cx := floori(p.x / chunk_size)
	var cz := floori(p.z / chunk_size)
	var key := "%d_%d" % [cx, cz]
	var zone_changed := key != _last_key
	_last_key = key
	var want := {}
	for dx in range(-RADIUS, RADIUS + 1):
		for dz in range(-RADIUS, RADIUS + 1):
			want["%d_%d" % [cx + dx, cz + dz]] = true
	var expanded: Array = []
	for region in _cross_border:
		if _distance_to_chunk_edge(region, p) > OVERLAP_PREFETCH:
			continue
		for owner in _cross_border[region]:
			if available.has(owner) and not expanded.has(owner):
				expanded.append(owner)
				want[owner] = true
	var coverage_changed := expanded != _cross_border_loaded
	_cross_border_loaded = expanded
	for k in loaded.keys():
		if not want.has(k) and _distance_to_chunk_edge(k, p) > chunk_size + EDGE_KEEP_MARGIN:
			_unload_chunk(k)
	# A short retention margin outside the demanded nine chunks prevents rebuilding
	# road geometry and its collision every time a player crosses the same boundary.
	if zone_changed or coverage_changed:
		var keys := want.keys()
		keys.sort_custom(func(a, b): return _dist2(a, cx, cz) < _dist2(b, cx, cz))
		for k in keys:
			if not loaded.has(k) and available.has(k):
				_queue_chunk(k)
		_prioritize_jobs()

func _distance_to_chunk_edge(key: String, p: Vector3) -> float:
	var coord := key.split("_")
	var x := float(coord[0]) * chunk_size
	var z := float(coord[1]) * chunk_size
	return maxf(maxf(x - p.x, p.x - x - chunk_size), maxf(z - p.z, p.z - z - chunk_size))

func _unload_chunk(key: String) -> void:
	var holder: Node3D = loaded.get(key)
	if is_instance_valid(holder):
		# Remove old collision now rather than leaving two holders until next frame.
		remove_child(holder)
		holder.queue_free()
	loaded.erase(key)
	chunks.erase(key)
	_pending_cells.erase(key)
	for ck in cells.keys():
		if str(cells[ck]["chunk"]) == key:
			total_objects -= int(cells[ck].get("objects", 0))
			_render_dirty = _render_dirty or _vis_set.has(ck)
			_cell_geo.erase(ck)
			cells.erase(ck)
	_chunk_queue = _chunk_queue.filter(func(job): return job["chunk"] != key)
	total_cells = cells.size()

func _prioritize_jobs() -> void:
	_chunk_queue.sort_custom(func(a, b): return _job_distance(a) < _job_distance(b))

func _job_distance(job: Dictionary) -> float:
	var cx := (float(job["gx"]) + 0.5) * CELL_SIZE
	var cz := (float(job["gz"]) + 0.5) * CELL_SIZE
	return Vector2(cx - _stream_focus.x, cz - _stream_focus.z).length_squared()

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
	var unique_rows := {}
	for e in rows:
		if not (e is Array) or e.size() < 9 or unique_rows.has(e):
			continue
		unique_rows[e] = true
		var px: float = float(e[2])
		var pz: float = float(e[4])
		var gx: int = int(floor(px / CELL_SIZE))
		var gz: int = int(floor(pz / CELL_SIZE))
		var ckey := "%d_%d" % [gx, gz]
		if not by_cell.has(ckey):
			by_cell[ckey] = {"gx": gx, "gz": gz, "rows": []}
		(by_cell[ckey]["rows"] as Array).append(e)

	_pending_cells[key] = by_cell.size()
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
	# Three near cells while a new district loads, otherwise one to limit frame spikes.
	var budget: int = 3 if fast_load else 1
	while budget > 0 and not _chunk_queue.is_empty():
		var job: Dictionary = _chunk_queue.pop_front()
		var holder_v: Variant = job["holder"]
		var chunk_k: String = str(job["chunk"])
		# The same key can be loaded again before its old holder is freed.
		if not is_instance_valid(holder_v) or loaded.get(chunk_k) != holder_v:
			continue
		_build_cell(job)
		_pending_cells[chunk_k] = maxi(0, int(_pending_cells.get(chunk_k, 0)) - 1)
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
	var visual_bounds := AABB()
	var has_bounds := false
	var object_count := 0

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
		object_count += 1
		var placed_bounds: AABB = xf * aabb
		visual_bounds = visual_bounds.merge(placed_bounds) if has_bounds else placed_bounds
		has_bounds = true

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
			geo[mid] = bkt
		_cell_geo[ckey_str] = geo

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
	if not has_bounds:
		visual_bounds = AABB(center - Vector3(CELL_SIZE / 2.0, 0.0, CELL_SIZE / 2.0), Vector3(CELL_SIZE, 0.0, CELL_SIZE))
	cells[ckey_str] = {"node": cell_node, "bounds": visual_bounds, "chunk": str(job["chunk"]), "objects": object_count}
	total_cells = cells.size()
	total_objects += object_count

## Use the actual buildings' horizontal bounds: large bridges, shoreline and
## offset geometry can enter the view even when their placement-cell center doesn't.
static func _bounds_visible(bounds: AABB, cam_pos: Vector3, cam_fwd: Vector3, max_dist: float, previous: bool) -> bool:
	var margin: float = DISTANCE_HYSTERESIS if previous else 0.0
	var lo := Vector2(bounds.position.x, bounds.position.z)
	var hi := Vector2(bounds.end.x, bounds.end.z)
	var eye := Vector2(cam_pos.x, cam_pos.z)
	var near := Vector2(clampf(eye.x, lo.x, hi.x), clampf(eye.y, lo.y, hi.y))
	var distance := eye.distance_to(near)
	if distance <= minf(82.0, max_dist) + margin:
		return true
	if distance > max_dist + margin:
		return false
	var forward := Vector2(cam_fwd.x, cam_fwd.z)
	if forward.length_squared() < 0.04:
		return true  # Camera almost vertical: no reliable horizontal heading.
	# Conservative cone edge, so turning the camera doesn't cut buildings at the edge.
	var direction := forward.normalized()
	var threshold: float = -0.28 if previous else -0.15
	for corner: Vector2 in [lo, Vector2(lo.x, hi.y), Vector2(hi.x, lo.y), hi, near]:
		if (corner - eye).normalized().dot(direction) >= threshold:
			return true
	return false

func cull_for_camera(cam_pos: Vector3, cam_fwd: Vector3, max_dist: float) -> void:
	var new_vis: Array = []
	for k in cells:
		var rec: Dictionary = cells[k]
		var n: Node3D = rec["node"]
		if not is_instance_valid(n):
			continue
		var show := _bounds_visible(rec["bounds"], cam_pos, cam_fwd, max_dist, _vis_set.has(k))
		n.visible = show
		if show:
			new_vis.append(k)
	visible_cells = new_vis.size()
	new_vis.sort()
	if new_vis != _vis_set or _render_dirty:
		_rebuild_render(new_vis)
		_render_dirty = false

## Merge visible geometry by material, then distribute the resulting surfaces over
## bounded ArrayMeshes. Godot refuses surfaces above its per-mesh limit.
func _rebuild_render(vis_ckeys: Array) -> void:
	var global_buckets: Dictionary = {}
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
	var batches: Array[ArrayMesh] = []
	var merged := ArrayMesh.new()
	batches.append(merged)
	for mid in global_buckets:
		var bkt: GeoBucket = global_buckets[mid]
		if bkt.v.is_empty():
			continue
		if merged.get_surface_count() >= MAX_SURFACES_PER_BATCH:
			merged = ArrayMesh.new()
			batches.append(merged)
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = bkt.v
		arrays[Mesh.ARRAY_NORMAL] = bkt.n
		arrays[Mesh.ARRAY_TEX_UV] = bkt.uv
		var index := merged.get_surface_count()
		merged.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		if merged.get_surface_count() > index:
			merged.surface_set_material(index, bkt.mat)
	for i in batches.size():
		if i >= _render_parts.size():
			var part := MeshInstance3D.new()
			part.name = "global_render_mesh" if i == 0 else "global_render_mesh_%d" % i
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(part)
			_render_parts.append(part)
		_render_parts[i].mesh = batches[i]
	while _render_parts.size() > batches.size():
		var part: MeshInstance3D = _render_parts.pop_back()
		remove_child(part)
		part.queue_free()
	_render_mi = _render_parts[0]
	_vis_set = vis_ckeys.duplicate()

func get_render_stats() -> Dictionary:
	var surfaces := 0
	var textured_surfaces := 0
	var bounds := AABB()
	for part in _render_parts:
		if part.mesh == null or part.mesh.get_surface_count() == 0:
			continue
		bounds = bounds.merge(part.mesh.get_aabb()) if surfaces > 0 else part.mesh.get_aabb()
		for i in part.mesh.get_surface_count():
			var mat := part.mesh.surface_get_material(i)
			if mat is StandardMaterial3D and mat.albedo_texture != null:
				textured_surfaces += 1
		surfaces += part.mesh.get_surface_count()
	return {"batches": _render_parts.size(), "surfaces": surfaces, "textured_surfaces": textured_surfaces, "bounds": bounds}

func is_ready_at(p: Vector3) -> bool:
	var key := "%d_%d" % [int(floor(p.x / chunk_size)), int(floor(p.z / chunk_size))]
	for owner in _cross_border.get(key, []):
		if available.has(owner) and not _sector_ready(owner):
			return false
	if not available.has(key):
		return true
	return _sector_ready(key)

func _sector_ready(key: String) -> bool:
	return loaded.has(key) and int(_pending_cells.get(key, 0)) == 0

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
