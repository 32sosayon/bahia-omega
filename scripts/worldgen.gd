class_name WorldGen
extends RefCounted
## Deterministic voxel generator: a coastal city grid ("Bahia") surrounded by hills,
## beaches and forest. Chunks are generated with a 1-block border so meshing needs no neighbours.

const CS := 16            # chunk size (x/z)
const H := 130             # world height
const P := CS + 2         # padded size
const PL := P * P         # padded layer
const G := 12             # city ground level (top solid block)
const CITY := 300         # half-size of the city grid
const COAST := 330        # beach starts at this z
const SEA := 8.6          # water level
const LOT := 48
const ROAD := 10

static func idx(lx: int, y: int, lz: int) -> int:
	return (lx + 1) + (lz + 1) * P + y * PL

static func hash3(x: int, z: int, s: int = 0) -> int:
	var n: int = (x * 73856093) ^ (z * 19349663) ^ (s * 83492791)
	n = (n ^ (n >> 13)) * 1274126177
	n = n ^ (n >> 16)
	return absi(n)

static func in_city(wx: int, wz: int) -> bool:
	return absi(wx) < CITY and absi(wz) < CITY and wz < COAST - 24

## Terrain height outside of the city grid.
static func terrain_h(wx: int, wz: int, noise: FastNoiseLite) -> int:
	var d := maxf(maxf(absf(wx) - CITY, absf(wz) - CITY), 0.0)
	var blend := clampf(d / 60.0, 0.0, 1.0)
	var n := noise.get_noise_2d(wx, wz) * 0.5 + 0.5
	var h := float(G) + n * 26.0 * blend
	if wz > COAST - 24:
		h = lerpf(h, 4.0, clampf((wz - (COAST - 24)) / 50.0, 0.0, 1.0))
	return clampi(int(h), 2, H - 12)

## Returns lot info for city columns: {kind: "road"/"walk"/"bld"/"park"/"yard", ...}
static func lot_info(wx: int, wz: int) -> Dictionary:
	var u := posmod(wx, LOT)
	var v := posmod(wz, LOT)
	if u < ROAD or v < ROAD:
		return {"kind": "road", "u": u, "v": v}
	var lx := floori(wx / float(LOT))
	var lz := floori(wz / float(LOT))
	var hs := hash3(lx, lz, 7)
	var d := sqrt(float(lx * lx + lz * lz))
	if u < 12 or u >= LOT - 2 or v < 12 or v >= LOT - 2:
		return {"kind": "walk", "u": u, "v": v, "hs": hs}
	var park := (hs % 9 == 0) or (d >= 4.5 and hs % 4 == 0)
	if park:
		return {"kind": "park", "u": u, "v": v, "hs": hs}
	var a := 12 + 1 + (hs >> 3) % 4
	var b := LOT - 2 - 1 - (hs >> 5) % 4
	var c := 12 + 1 + (hs >> 7) % 4
	var e := LOT - 2 - 1 - (hs >> 9) % 4
	var bh: int
	var style: int
	if d < 2.6:
		bh = 28 + (hs >> 11) % 36
		style = 0
	elif d < 4.6:
		bh = 12 + (hs >> 11) % 16
		style = 1
	else:
		bh = 5 + (hs >> 11) % 5
		style = 2
		# houses are smaller
		a += 6; b -= 6; c += 6; e -= 6
	bh = mini(bh, H - G - 6)
	if u >= a and u < b and v >= c and v < e:
		var edge := u == a or u == b - 1 or v == c or v == e - 1
		var along := v if (u == a or u == b - 1) else u
		return {"kind": "bld", "u": u, "v": v, "hs": hs, "bh": bh, "style": style, "edge": edge, "along": along}
	return {"kind": "yard" if style == 2 else "plaza", "u": u, "v": v, "hs": hs}

static func generate(cx: int, cz: int, noise: FastNoiseLite) -> PackedByteArray:
	var data := PackedByteArray()
	data.resize(P * P * H)
	for lz in range(-1, CS + 1):
		for lx in range(-1, CS + 1):
			var wx := cx * CS + lx
			var wz := cz * CS + lz
			data[idx(lx, 0, lz)] = Blocks.BEDROCK
			if in_city(wx, wz):
				_city_column(data, lx, lz, wx, wz)
			else:
				_nature_column(data, lx, lz, wx, wz, noise)
	_stamp_trees(data, cx, cz, noise)
	return data

static func _fill(data: PackedByteArray, lx: int, lz: int, top: int, top_block: int) -> void:
	for y in range(1, top):
		data[idx(lx, y, lz)] = Blocks.STONE if y < top - 3 else Blocks.DIRT
	data[idx(lx, top, lz)] = top_block

static func _nature_column(data: PackedByteArray, lx: int, lz: int, wx: int, wz: int, noise: FastNoiseLite) -> void:
	var h := terrain_h(wx, wz, noise)
	var top := Blocks.GRASS
	if h <= int(SEA) + 1 or wz > COAST - 6:
		top = Blocks.SAND
	elif h > 34:
		top = Blocks.STONE
	_fill(data, lx, lz, h, top)
	if top == Blocks.SAND:
		for y in range(maxi(1, h - 3), h):
			data[idx(lx, y, lz)] = Blocks.SAND

static func _city_column(data: PackedByteArray, lx: int, lz: int, wx: int, wz: int) -> void:
	var info := lot_info(wx, wz)
	var kind: String = info["kind"]
	var u: int = info["u"]
	var v: int = info["v"]
	_fill(data, lx, lz, G, Blocks.ASPHALT)
	match kind:
		"road":
			if u < ROAD and v >= ROAD and u == 5 and posmod(wz, 6) < 3:
				data[idx(lx, G, lz)] = Blocks.LINE
			elif v < ROAD and u >= ROAD and v == 5 and posmod(wx, 6) < 3:
				data[idx(lx, G, lz)] = Blocks.LINE
			elif u < ROAD and v < ROAD and (u == 0 or u == ROAD - 1 or v == 0 or v == ROAD - 1) and (posmod(wx + wz, 2) == 0):
				data[idx(lx, G, lz)] = Blocks.WALL_D   # crosswalk stripes
		"walk":
			data[idx(lx, G, lz)] = Blocks.STONE
			data[idx(lx, G + 1, lz)] = Blocks.SIDEWALK
			var lamp := (u == 11 or u == LOT - 2) and posmod(v, 16) == 11
			lamp = lamp or ((v == 11 or v == LOT - 2) and posmod(u, 16) == 11)
			if lamp:
				for y in range(G + 2, G + 7):
					data[idx(lx, y, lz)] = Blocks.METAL
				data[idx(lx, G + 7, lz)] = Blocks.LAMP
		"park", "yard":
			data[idx(lx, G, lz)] = Blocks.GRASS
		"plaza":
			data[idx(lx, G, lz)] = Blocks.STONE
			data[idx(lx, G + 1, lz)] = Blocks.SIDEWALK
		"bld":
			_building_column(data, lx, lz, info)

static func _building_column(data: PackedByteArray, lx: int, lz: int, info: Dictionary) -> void:
	var hs: int = info["hs"]
	var bh: int = info["bh"]
	var style: int = info["style"]
	var edge: bool = info["edge"]
	var along: int = info["along"]
	var wall: int
	match style:
		0: wall = [Blocks.WALL_B, Blocks.WALL_D, Blocks.METAL, Blocks.WALL_A][hs % 4]
		1: wall = [Blocks.WALL_A, Blocks.WALL_C, Blocks.BRICK, Blocks.WALL_D][hs % 4]
		_: wall = [Blocks.WALL_A, Blocks.WALL_C, Blocks.WALL_D, Blocks.WOOD][hs % 4]
	data[idx(lx, G, lz)] = Blocks.STONE
	for rel in range(bh):
		var y := G + 1 + rel
		var b := wall
		if edge:
			var floor_row := rel % 4
			var win := floor_row != 0 and floor_row != 3 and posmod(along, 4) != 0
			if style == 2:
				win = (rel == 2) and posmod(along, 3) == 1
			if win:
				b = Blocks.GLASS
			if style == 0 and rel == bh - 3:
				b = Blocks.NEON_PINK if hs % 2 == 0 else Blocks.NEON_CYAN
		data[idx(lx, y, lz)] = b
	data[idx(lx, G + 1 + bh, lz)] = Blocks.ROOF

static func _stamp_trees(data: PackedByteArray, cx: int, cz: int, noise: FastNoiseLite) -> void:
	var cell := 7
	var x0 := cx * CS - 4
	var z0 := cz * CS - 4
	for gz in range(floori(z0 / float(cell)), floori((z0 + CS + 8) / float(cell)) + 1):
		for gx in range(floori(x0 / float(cell)), floori((x0 + CS + 8) / float(cell)) + 1):
			var hs := hash3(gx, gz, 31)
			var tx := gx * cell + 1 + hs % (cell - 2)
			var tz := gz * cell + 1 + (hs >> 4) % (cell - 2)
			var base := -1
			var palm := false
			if in_city(tx, tz):
				var info := lot_info(tx, tz)
				if info["kind"] == "park" and hs % 2 == 0:
					base = G
				elif info["kind"] == "yard" and hs % 5 == 0:
					base = G
				palm = (hs >> 9) % 2 == 0
			else:
				var h := terrain_h(tx, tz, noise)
				if tz > COAST - 30 and tz < COAST + 10 and h > int(SEA) and hs % 4 == 0:
					base = h
					palm = true
				elif h > int(SEA) + 1 and h <= 34 and tz < COAST - 30 and hs % 3 == 0:
					base = h
			if base < 0:
				continue
			_tree(data, tx - cx * CS, base, tz - cz * CS, hs, palm)

static func _put(data: PackedByteArray, lx: int, y: int, lz: int, b: int, only_air := true) -> void:
	if lx < -1 or lx > CS or lz < -1 or lz > CS or y < 1 or y >= H:
		return
	var i := idx(lx, y, lz)
	if only_air and data[i] != Blocks.AIR:
		return
	data[i] = b

static func _tree(data: PackedByteArray, lx: int, base: int, lz: int, hs: int, palm: bool) -> void:
	if palm:
		var th := 7 + hs % 3
		for y in range(base + 1, base + 1 + th):
			_put(data, lx, y, lz, Blocks.WOOD, false)
		var top := base + th
		for d in range(1, 4):
			for dir in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				_put(data, lx + dir.x * d, top - (1 if d == 3 else 0), lz + dir.y * d, Blocks.LEAVES)
		_put(data, lx, top + 1, lz, Blocks.LEAVES)
		return
	var th2 := 4 + hs % 3
	for y in range(base + 1, base + 1 + th2):
		_put(data, lx, y, lz, Blocks.WOOD, false)
	var cy := base + th2
	for dy in range(-1, 3):
		var r := 2 if dy < 1 else 1
		for dz in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if absi(dx) == r and absi(dz) == r and (hs + dx + dz) % 2 == 0:
					continue
				_put(data, lx + dx, cy + dy, lz + dz, Blocks.LEAVES)
