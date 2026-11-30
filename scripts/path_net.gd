class_name PathNet
extends RefCounted
## Road / sidewalk graph of the San Andreas map (nodes in Godot axes, CSR adjacency).
## Used so traffic follows real streets and pedestrians walk on real sidewalks.

static var FILE: String = GameData.paths_file()
const CELL := 64.0

var count := 0
var pos := PackedVector3Array()
var start := PackedInt32Array()
var edges := PackedInt32Array()
var grid: Dictionary = {}     # Vector2i -> PackedInt32Array

static var _veh: PathNet
static var _ped: PathNet

static func vehicles() -> PathNet:
	if _veh == null:
		_load()
	return _veh

static func pedestrians() -> PathNet:
	if _ped == null:
		_load()
	return _ped

static func _load() -> void:
	_veh = PathNet.new()
	_ped = PathNet.new()
	if not FileAccess.file_exists(FILE):
		return
	var j = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	if not (j is Dictionary):
		return
	_veh._fill(j.get("veh", {}))
	_ped._fill(j.get("ped", {}))

func _fill(d: Dictionary) -> void:
	count = int(d.get("count", 0))
	var p: Array = d.get("pos", [])
	pos.resize(count)
	for i in count:
		pos[i] = Vector3(p[i * 3], p[i * 3 + 1], p[i * 3 + 2])
	start = PackedInt32Array(d.get("start", []))
	edges = PackedInt32Array(d.get("edges", []))
	for i in count:
		var key := Vector2i(floori(pos[i].x / CELL), floori(pos[i].z / CELL))
		if not grid.has(key):
			grid[key] = PackedInt32Array()
		var arr: PackedInt32Array = grid[key]
		arr.append(i)
		grid[key] = arr

func is_empty() -> bool:
	return count == 0

func neighbors(i: int) -> PackedInt32Array:
	return edges.slice(start[i], start[i + 1])

## Nodes whose horizontal distance to `p` is within [rmin, rmax].
func nodes_in_ring(p: Vector3, rmin: float, rmax: float) -> PackedInt32Array:
	var out := PackedInt32Array()
	var c := Vector2i(floori(p.x / CELL), floori(p.z / CELL))
	var rc := int(ceil(rmax / CELL))
	var a := Vector2(p.x, p.z)
	for dz in range(-rc, rc + 1):
		for dx in range(-rc, rc + 1):
			var key := Vector2i(c.x + dx, c.y + dz)
			if not grid.has(key):
				continue
			for i in (grid[key] as PackedInt32Array):
				var d := a.distance_to(Vector2(pos[i].x, pos[i].z))
				if d >= rmin and d <= rmax:
					out.append(i)
	return out

func nearest(p: Vector3, max_r := 120.0) -> int:
	var best := -1
	var bd := max_r * max_r
	var c := Vector2i(floori(p.x / CELL), floori(p.z / CELL))
	var rc := int(ceil(max_r / CELL))
	for dz in range(-rc, rc + 1):
		for dx in range(-rc, rc + 1):
			var key := Vector2i(c.x + dx, c.y + dz)
			if not grid.has(key):
				continue
			for i in (grid[key] as PackedInt32Array):
				var dd := (pos[i].x - p.x) * (pos[i].x - p.x) + (pos[i].z - p.z) * (pos[i].z - p.z)
				if dd < bd:
					bd = dd
					best = i
	return best

func random_in_ring(p: Vector3, rmin: float, rmax: float) -> int:
	var arr := nodes_in_ring(p, rmin, rmax)
	if arr.is_empty():
		return -1
	return arr[randi() % arr.size()]

## A* shortest route between two nodes. Returns [] when no route is found within the budget.
func find_path(from: int, to: int, max_expand := 3000) -> PackedInt32Array:
	if from == to or from < 0 or to < 0:
		return PackedInt32Array()
	var g := {from: 0.0}
	var came := {}
	var open := {from: pos[from].distance_to(pos[to])}
	var closed := {}
	var expanded := 0
	while not open.is_empty() and expanded < max_expand:
		var cur := -1
		var best := INF
		for k in open:
			if open[k] < best:
				best = open[k]
				cur = k
		open.erase(cur)
		if cur == to:
			var out := PackedInt32Array()
			var n := to
			while n != from:
				out.append(n)
				n = came[n]
			out.append(from)
			out.reverse()
			return out
		closed[cur] = true
		expanded += 1
		for nb in neighbors(cur):
			if closed.has(nb):
				continue
			var ng: float = g[cur] + pos[cur].distance_to(pos[nb])
			if not g.has(nb) or ng < g[nb]:
				g[nb] = ng
				came[nb] = cur
				open[nb] = ng + pos[nb].distance_to(pos[to])
	return PackedInt32Array()

## Picks the next node to walk/drive to, avoiding an immediate U-turn when possible and
## preferring to keep going roughly straight (`heading` = current horizontal direction).
func pick_next(cur: int, prev: int, heading: Vector3) -> int:
	var ns := neighbors(cur)
	if ns.is_empty():
		return -1
	var options: Array[int] = []
	var weights: Array[float] = []
	for n in ns:
		if n == prev and ns.size() > 1:
			continue
		var d := pos[n] - pos[cur]
		d.y = 0.0
		var w := 1.0
		if d.length() > 0.1 and heading.length() > 0.1:
			w = 0.4 + maxf(0.0, d.normalized().dot(heading.normalized())) * 2.0
		options.append(n)
		weights.append(w)
	if options.is_empty():
		return ns[randi() % ns.size()]
	var total := 0.0
	for w in weights:
		total += w
	var r := randf() * total
	for i in options.size():
		r -= weights[i]
		if r <= 0.0:
			return options[i]
	return options[options.size() - 1]
