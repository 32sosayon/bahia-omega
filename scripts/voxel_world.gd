class_name VoxelWorld
extends Node3D
## Streams voxel chunks around a target, generated on worker threads.
## Handles block edits (persisted), debris physics, explosions and structural collapse.

const VIEW := 4
const NBT := preload("res://scripts/mcpy_chunk_io.gd")
var source_save := ""
var view_radius := 2
var realm_edits_path := "user://mcpy_realm_edits.json"

const MAX_DEBRIS := 160


var noise := FastNoiseLite.new()
var chunks: Dictionary = {}          # Vector2i -> {node, mesh, shape}
var chunk_data: Dictionary = {}      # Vector2i -> PackedByteArray  (kept OUTSIDE chunks so writes mutate in place)
var pending: Dictionary = {}         # Vector2i -> true
var edits: Dictionary = {}           # Vector2i chunk -> {Vector3i: id}
var center := Vector2i(99999, 99999)
var _mutex := Mutex.new()
var _worker_ids: Array[int] = []
var _results: Array = []
var opaque_mat: ShaderMaterial
var glow_mat: ShaderMaterial
var debris: Array = []
var _debris_mats: Dictionary = {}
var _dirty_save := false

func _ready() -> void:
	noise.seed = 20261127
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.0055
	noise.fractal_octaves = 4
	var pixel_shader := Shader.new()
	pixel_shader.code = """
shader_type spatial;
varying vec3 grid;
void vertex() { grid = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz; }
void fragment() {
	vec3 p = floor(grid * 11.0);
	float speckle = fract(sin(dot(p, vec3(12.9898,78.233,37.719))) * 43758.5453);
	float patch = fract(sin(dot(floor(p * 0.24), vec3(9.37,26.84,14.12))) * 17847.123);
	ALBEDO = COLOR.rgb * (0.81 + speckle * 0.20 + patch * 0.13);
	ROUGHNESS = 0.96;
}
"""
	opaque_mat = ShaderMaterial.new()
	opaque_mat.shader = pixel_shader
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
uniform float glow = 0.0;
void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.3;
	EMISSION = COLOR.rgb * glow;
}
"""
	glow_mat = ShaderMaterial.new()
	glow_mat.shader = sh
	_load_edits()

# ---------------------------------------------------------------- streaming
func update_around(p: Vector3) -> void:
	var c := Vector2i(floori(p.x / WorldGen.CS), floori(p.z / WorldGen.CS))
	if c != center:
		center = c
		for k in chunks.keys():
			var kk: Vector2i = k
			if absi(kk.x - c.x) > view_radius + 1 or absi(kk.y - c.y) > view_radius + 1:
				var ch: Dictionary = chunks[kk]
				(ch["node"] as Node).queue_free()
				chunks.erase(kk)
				chunk_data.erase(kk)
	# queue missing chunks, nearest first, a few in flight at a time
	var budget := maxi(0, 2 - pending.size())
	while budget > 0:
		var best := Vector2i.ZERO
		var best_d := 1 << 30
		for dz in range(-view_radius, view_radius + 1):
			for dx in range(-view_radius, view_radius + 1):
				var k := Vector2i(center.x + dx, center.y + dz)
				if chunks.has(k) or pending.has(k):
					continue
				var d := dx * dx + dz * dz
				if d < best_d:
					best_d = d
					best = k
		if best_d >= (1 << 30):
			return
		pending[best] = true
		_worker_ids.append(WorkerThreadPool.add_task(_gen_task.bind(best, _edits_snapshot(best))))
		budget -= 1

func _edits_snapshot(k: Vector2i) -> Dictionary:
	var out := {}
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var e: Dictionary = edits.get(Vector2i(k.x + dx, k.y + dz), {})
			out.merge(e)
	return out

func _gen_task(k: Vector2i, snap: Dictionary) -> void:
	var data := _generate_with_source(k)
	_apply_edits(data, k, snap)
	var m := _mesh_for(data)
	_mutex.lock()
	_results.append([k, data, m])
	_mutex.unlock()

func _generate_with_source(k: Vector2i) -> PackedByteArray:
	var local := WorldGen.generate(k.x, k.y, noise)
	if source_save.is_empty():
		return local
	var cached := {}
	for x in range(-1, WorldGen.CS + 1):
		for z in range(-1, WorldGen.CS + 1):
			var ck := k + Vector2i(floori(float(x) / 16.0), floori(float(z) / 16.0))
			if not cached.has(ck):
				cached[ck] = NBT.read_chunk(source_save, ck)
			var raw: PackedByteArray = cached[ck]
			if raw.size() != NBT.SIZE:
				continue
			var base := posmod(x, 16) * 2048 + posmod(z, 16) * 128
			for y in 128:
				local[WorldGen.idx(x,y,z)] = NBT.from_mcpy(raw[base + y])
	return local

func export_chunk(k: Vector2i, folder: String) -> Error:
	var world_data: PackedByteArray = chunk_data.get(k, PackedByteArray())
	if world_data.is_empty():
		return ERR_DOES_NOT_EXIST
	var blocks := PackedByteArray()
	blocks.resize(NBT.SIZE)
	for x in 16:
		for z in 16:
			for y in 128:
				blocks[x * 2048 + z * 128 + y] = NBT.to_mcpy(world_data[WorldGen.idx(x,y,z)])
	return NBT.write_chunk(folder, k, blocks)

func _mesh_for(data: PackedByteArray) -> Dictionary:
	var normal := data.duplicate()
	var specials: Array = []
	for i in normal.size():
		var id := normal[i]
		if id <= Blocks.MCPY_OFFSET:
			continue
		var shape := Blocks.shape_name(id)
		if shape in ["cube", "liquid", "glass", "tinted_glass", "leaves"]:
			continue
		normal[i] = 0
		@warning_ignore("integer_division")
		var y := i / WorldGen.PL
		@warning_ignore("integer_division")
		var z := (i % WorldGen.PL) / WorldGen.P - 1
		var x := i % WorldGen.P - 1
		if x >= 0 and x < WorldGen.CS and z >= 0 and z < WorldGen.CS:
			specials.append([Vector3i(x,y,z), id])
	var m := Mesher.build(normal)
	m["specials"] = specials
	return m

func _apply_edits(data: PackedByteArray, k: Vector2i, snap: Dictionary) -> void:
	for key in snap:
		var p: Vector3i = key
		var lx := p.x - k.x * WorldGen.CS
		var lz := p.z - k.y * WorldGen.CS
		if lx < -1 or lx > WorldGen.CS or lz < -1 or lz > WorldGen.CS or p.y < 0 or p.y >= WorldGen.H:
			continue
		data[WorldGen.idx(lx, p.y, lz)] = int(snap[key])

func _exit_tree() -> void:
	# A biome task still owns our mutex/results until it finishes.
	for task in _worker_ids:
		WorkerThreadPool.wait_for_task_completion(task)
	_worker_ids.clear()
	save_edits()

func _process(_dt: float) -> void:
	for i in range(_worker_ids.size() - 1, -1, -1):
		var task := _worker_ids[i]
		if WorkerThreadPool.is_task_completed(task):
			WorkerThreadPool.wait_for_task_completion(task)
			_worker_ids.remove_at(i)
	var batch: Array = []
	_mutex.lock()
	for i in mini(3, _results.size()):
		batch.append(_results.pop_front())
	_mutex.unlock()
	for r in batch:
		var k: Vector2i = r[0]
		pending.erase(k)
		if absi(k.x - center.x) > view_radius + 1 or absi(k.y - center.y) > view_radius + 1:
			continue
		_install_chunk(k, r[1], r[2])

func _install_chunk(k: Vector2i, data: PackedByteArray, m: Dictionary) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = Vector3(k.x * WorldGen.CS, 0, k.y * WorldGen.CS)
	var mi := MeshInstance3D.new()
	body.add_child(mi)
	var cs := CollisionShape3D.new()
	body.add_child(cs)
	add_child(body)
	var decorative := Node3D.new()
	body.add_child(decorative)
	chunks[k] = {"node": body, "mesh": mi, "shape": cs, "specials": decorative}
	chunk_data[k] = data
	_apply_mesh(k, m)

func data_of(k: Vector2i) -> PackedByteArray:
	return chunk_data.get(k, PackedByteArray())

func _apply_mesh(k: Vector2i, m: Dictionary) -> void:
	var ch: Dictionary = chunks[k]
	var am := ArrayMesh.new()
	if (m["ov"] as PackedVector3Array).size() > 0:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = m["ov"]; a[Mesh.ARRAY_NORMAL] = m["on"]; a[Mesh.ARRAY_COLOR] = m["oc"]
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		am.surface_set_material(am.get_surface_count() - 1, opaque_mat)
	if (m["gv"] as PackedVector3Array).size() > 0:
		var g := []
		g.resize(Mesh.ARRAY_MAX)
		g[Mesh.ARRAY_VERTEX] = m["gv"]; g[Mesh.ARRAY_NORMAL] = m["gn"]; g[Mesh.ARRAY_COLOR] = m["gc"]
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, g)
		am.surface_set_material(am.get_surface_count() - 1, glow_mat)
	(ch["mesh"] as MeshInstance3D).mesh = am
	var ornaments: Node3D = ch["specials"]
	for old in ornaments.get_children():
		ornaments.remove_child(old)
		old.queue_free()
	for entry: Array in m.get("specials", []):
		var tile: Vector3i = entry[0]
		var item := Blocks.make_buildable(entry[1])
		item.set_meta("mcpy_tile", Vector3i(k.x * WorldGen.CS, 0, k.y * WorldGen.CS) + tile)
		item.position = Vector3(tile) + Vector3.ONE * 0.5
		ornaments.add_child(item)
	var faces: PackedVector3Array = m["faces"]
	var cs: CollisionShape3D = ch["shape"]
	if faces.size() > 0:
		var shape := ConcavePolygonShape3D.new()
		shape.backface_collision = true
		shape.set_faces(faces)
		cs.shape = shape
	else:
		cs.shape = null

func is_ready_at(p: Vector3) -> bool:
	return chunks.has(Vector2i(floori(p.x / WorldGen.CS), floori(p.z / WorldGen.CS)))

func loaded_count() -> int:
	return chunks.size()

# ---------------------------------------------------------------- block access
static func chunk_of(p: Vector3i) -> Vector2i:
	return Vector2i(floori(p.x / float(WorldGen.CS)), floori(p.z / float(WorldGen.CS)))

func get_block(p: Vector3i) -> int:
	if p.y < 0 or p.y >= WorldGen.H:
		return Blocks.AIR
	var k := chunk_of(p)
	if not chunks.has(k):
		return Blocks.AIR
	return chunk_data[k][WorldGen.idx(p.x - k.x * WorldGen.CS, p.y, p.z - k.y * WorldGen.CS)]

## Writes a block into every loaded chunk whose padded volume contains it. Returns touched chunk keys.
func _write(p: Vector3i, id: int) -> Array:
	var touched: Array = []
	var k := chunk_of(p)
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var kk := Vector2i(k.x + dx, k.y + dz)
			if not chunks.has(kk):
				continue
			var lx := p.x - kk.x * WorldGen.CS
			var lz := p.z - kk.y * WorldGen.CS
			if lx < -1 or lx > WorldGen.CS or lz < -1 or lz > WorldGen.CS:
				continue
			chunk_data[kk][WorldGen.idx(lx, p.y, lz)] = id
			touched.append(kk)
	if not edits.has(k):
		edits[k] = {}
	(edits[k] as Dictionary)[p] = id
	_dirty_save = true
	return touched

func _remesh(keys: Array) -> void:
	var seen := {}
	for kk in keys:
		if seen.has(kk) or not chunks.has(kk):
			continue
		seen[kk] = true
		_apply_mesh(kk, _mesh_for(chunk_data[kk]))

func set_block(p: Vector3i, id: int) -> void:
	if not Blocks.valid(id) or p.y < 1 or p.y >= WorldGen.H - 1:
		return
	_remesh(_write(p, id))

func break_block(p: Vector3i, impulse := Vector3.ZERO, make_debris := true) -> int:
	var old := get_block(p)
	if not Blocks.breakable(old):
		return Blocks.AIR
	set_block(p, Blocks.AIR)
	if make_debris:
		spawn_debris(Vector3(p) + Vector3(0.5, 0.5, 0.5), old, impulse)
	check_collapse([p])
	return old

# ---------------------------------------------------------------- debris & explosions
func _debris_mat(id: int) -> StandardMaterial3D:
	if _debris_mats.has(id):
		return _debris_mats[id]
	var m := StandardMaterial3D.new()
	m.albedo_color = Blocks.COLORS[id]
	if Blocks.emissive(id):
		m.emission_enabled = true
		m.emission = Blocks.COLORS[id] * 0.6
	_debris_mats[id] = m
	return m

func spawn_debris(pos: Vector3, id: int, vel: Vector3, size := 0.96) -> RigidBody3D:
	var rb := RigidBody3D.new()
	rb.collision_layer = 2
	rb.collision_mask = 1 | 2 | 8 | 16
	rb.mass = maxf(float(Blocks.MASS[id]) * size * size * size, 2.0)
	var pm := PhysicsMaterial.new()
	pm.friction = 0.8
	pm.bounce = 0.05
	rb.physics_material_override = pm
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE * size
	bm.material = _debris_mat(id)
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
	rb.angular_velocity = Vector3(randf_range(-4, 4), randf_range(-4, 4), randf_range(-4, 4))
	debris.append(rb)
	while debris.size() > MAX_DEBRIS:
		var old = debris.pop_front()
		if is_instance_valid(old):
			old.queue_free()
	get_tree().create_timer(randf_range(20.0, 30.0)).timeout.connect(func():
		if is_instance_valid(rb):
			debris.erase(rb)
			rb.queue_free())
	return rb

## Removes a sphere of blocks, throws debris, pushes rigid bodies and hurts creatures.
func explode(center_pos: Vector3, radius: float, power: float) -> int:
	var touched: Array = []
	var removed: Array = []
	var c := Vector3i(floori(center_pos.x), floori(center_pos.y), floori(center_pos.z))
	var r := int(ceil(radius))
	for y in range(-r, r + 1):
		for z in range(-r, r + 1):
			for x in range(-r, r + 1):
				var d := Vector3(x, y, z).length()
				if d > radius:
					continue
				var p := c + Vector3i(x, y, z)
				var b := get_block(p)
				if not Blocks.breakable(b) or p.y < 2:
					continue
				if d > radius * 0.7 and randf() < 0.4:
					continue
				touched.append_array(_write(p, Blocks.AIR))
				removed.append([p, b])
	_remesh(touched)
	removed.shuffle()
	for i in mini(removed.size(), 36):
		var p2: Vector3i = removed[i][0]
		var pos := Vector3(p2) + Vector3(0.5, 0.5, 0.5)
		var dir := (pos - center_pos).normalized()
		var sz := 0.5 if i % 2 == 0 else 0.96
		spawn_debris(pos, removed[i][1], dir * power * randf_range(0.4, 1.0) + Vector3(0, power * 0.35, 0), sz)
	_push_bodies(center_pos, radius * 2.2, power)
	get_tree().call_group("creature", "on_explosion", center_pos, radius * 2.0, power)
	var seeds: Array = []
	for e in removed:
		var p3: Vector3i = e[0]
		for d in Mesher.DIRS:
			seeds.append(p3 + d)
	check_collapse(seeds)
	return removed.size()

func _push_bodies(center_pos: Vector3, radius: float, power: float) -> void:
	var q := PhysicsShapeQueryParameters3D.new()
	var sph := SphereShape3D.new()
	sph.radius = radius
	q.shape = sph
	q.transform = Transform3D(Basis(), center_pos)
	q.collision_mask = 2 | 8 | 32
	for hit in get_world_3d().direct_space_state.intersect_shape(q, 96):
		var body = hit["collider"]
		if body is RigidBody3D:
			var off: Vector3 = (body as RigidBody3D).global_position - center_pos
			var falloff := clampf(1.0 - off.length() / radius, 0.0, 1.0)
			var imp := (off.normalized() + Vector3(0, 0.6, 0)).normalized() * power * falloff * (body as RigidBody3D).mass
			(body as RigidBody3D).apply_impulse(imp, Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * 0.5)
			if body.has_method("damage"):
				body.damage(power * falloff * 4.0)

# ---------------------------------------------------------------- structural collapse
const ISLAND_LIMIT := 3000

## Any solid region next to the seeds that no longer connects to the ground breaks loose and falls.
func check_collapse(seeds: Array) -> void:
	var visited := {}
	for s in seeds:
		var sp: Vector3i = s
		if visited.has(sp) or not Blocks.breakable(get_block(sp)):
			continue
		var island := _flood(sp, visited)
		if island.is_empty():
			continue
		_drop_island(island)

## DFS that prefers going down. Returns {} if anchored (reaches bedrock level) or too big.
func _flood(start: Vector3i, visited: Dictionary) -> Dictionary:
	var stack: Array = [start]
	var found := {}
	var order := [Vector3i(0, 1, 0), Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1), Vector3i(0, -1, 0)]
	while not stack.is_empty():
		var p: Vector3i = stack.pop_back()
		if found.has(p):
			continue
		var b := get_block(p)
		if b == Blocks.AIR:
			continue
		if p.y <= 2 or b == Blocks.BEDROCK:
			for k in found:
				visited[k] = true
			return {}
		if not chunks.has(chunk_of(p)):
			return {}   # unknown territory: assume supported
		found[p] = b
		if found.size() > ISLAND_LIMIT:
			for k in found:
				visited[k] = true
			return {}
		for o in order:   # last pushed (down) is explored first
			var n: Vector3i = p + o
			if not found.has(n):
				stack.append(n)
	for k in found:
		visited[k] = true
	return found

func _drop_island(island: Dictionary) -> void:
	var mn := Vector3i(1 << 20, 1 << 20, 1 << 20)
	for k in island:
		var p: Vector3i = k
		mn = Vector3i(mini(mn.x, p.x), mini(mn.y, p.y), mini(mn.z, p.z))
	var touched: Array = []
	for k in island:
		touched.append_array(_write(k, Blocks.AIR))
	_remesh(touched)
	if island.size() <= 3:
		for k in island:
			spawn_debris(Vector3(k) + Vector3(0.5, 0.5, 0.5), island[k], Vector3.ZERO)
		return
	var m := Mesher.build_island(island, mn)
	var rb := FallingChunk.new()
	rb.collision_layer = 2
	rb.collision_mask = 1 | 2 | 8 | 16
	rb.mass = clampf(island.size() * 45.0, 50.0, 60000.0)
	rb.blocks = island
	rb.world = self
	var mi := MeshInstance3D.new()
	var am := ArrayMesh.new()
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = m["v"]; a[Mesh.ARRAY_NORMAL] = m["n"]; a[Mesh.ARRAY_COLOR] = m["c"]
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	am.surface_set_material(0, opaque_mat)
	mi.mesh = am
	rb.add_child(mi)
	var cs := CollisionShape3D.new()
	var conv := ConvexPolygonShape3D.new()
	conv.points = m["pts"]
	cs.shape = conv
	rb.add_child(cs)
	add_child(rb)
	rb.global_position = Vector3(mn)
	rb.angular_velocity = Vector3(randf_range(-0.2, 0.2), 0, randf_range(-0.2, 0.2))
	get_tree().call_group("game", "on_collapse", island.size())

# ---------------------------------------------------------------- persistence
func save_edits() -> void:
	if not _dirty_save:
		return
	var out := {}
	for k in edits:
		for p in edits[k]:
			var v: Vector3i = p
			out["%d,%d,%d" % [v.x, v.y, v.z]] = edits[k][p]
	var tmp := realm_edits_path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(out))
	f.close()
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(realm_edits_path)) == OK:
		_dirty_save = false

func _load_edits() -> void:
	if OS.get_cmdline_user_args().has("--fresh") or not FileAccess.file_exists(realm_edits_path):
		return
	var parser := JSON.new()
	if parser.parse(FileAccess.get_file_as_string(realm_edits_path)) != OK:
		return
	var parsed: Variant = parser.data
	if not (parsed is Dictionary):
		return
	for key in parsed:
		var s := str(key).split(",")
		if s.size() != 3:
			continue
		if not s[0].is_valid_int() or not s[1].is_valid_int() or not s[2].is_valid_int():
			continue
		if not (parsed[key] is int or parsed[key] is float) or not Blocks.valid(int(parsed[key])):
			continue
		var p := Vector3i(int(s[0]), int(s[1]), int(s[2]))
		var k := chunk_of(p)
		if not edits.has(k):
			edits[k] = {}
		(edits[k] as Dictionary)[p] = int(parsed[key])
