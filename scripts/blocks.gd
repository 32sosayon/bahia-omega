class_name Blocks
extends RefCounted
## Block palette (Craft-style voxel ids). 1 block = 1 metre.

enum {
	AIR, GRASS, DIRT, STONE, SAND, ASPHALT, LINE, SIDEWALK,
	WALL_A, WALL_B, WALL_C, WALL_D, GLASS, WOOD, LEAVES, ROOF,
	BRICK, NEON_PINK, NEON_CYAN, LAMP, BEDROCK, METAL,
}

const COLORS := [
	Color(0, 0, 0, 0),          # AIR
	Color(0.36, 0.62, 0.27),    # GRASS
	Color(0.47, 0.34, 0.22),    # DIRT
	Color(0.5, 0.5, 0.52),      # STONE
	Color(0.9, 0.82, 0.58),     # SAND
	Color(0.17, 0.17, 0.19),    # ASPHALT
	Color(0.95, 0.85, 0.3),     # LINE
	Color(0.68, 0.67, 0.64),    # SIDEWALK
	Color(0.86, 0.8, 0.7),      # WALL_A  (crema)
	Color(0.62, 0.7, 0.78),     # WALL_B  (azul)
	Color(0.85, 0.55, 0.45),    # WALL_C  (terracota)
	Color(0.92, 0.92, 0.9),     # WALL_D  (blanco)
	Color(0.35, 0.6, 0.8),      # GLASS
	Color(0.55, 0.38, 0.22),    # WOOD
	Color(0.2, 0.5, 0.2),       # LEAVES
	Color(0.3, 0.28, 0.3),      # ROOF
	Color(0.62, 0.3, 0.24),     # BRICK
	Color(1.0, 0.25, 0.7),      # NEON_PINK
	Color(0.2, 0.95, 1.0),      # NEON_CYAN
	Color(1.0, 0.92, 0.65),     # LAMP
	Color(0.15, 0.15, 0.15),    # BEDROCK
	Color(0.55, 0.57, 0.6),     # METAL
]+[
	Color("#777c80"), # MCPY 1
	Color("#648844"), # MCPY 2
	Color("#795a43"), # MCPY 3
	Color("#777b77"), # MCPY 4
	Color("#b58c55"), # MCPY 5
	Color("#689449"), # MCPY 6
	Color("#32332f"), # MCPY 7
	Color("#37577c"), # MCPY 8
	Color("#465f87"), # MCPY 9
	Color("#a54f27"), # MCPY 10
	Color("#a45d34"), # MCPY 11
	Color("#c9b287"), # MCPY 12
	Color("#85817b"), # MCPY 13
	Color("#87826d"), # MCPY 14
	Color("#837d74"), # MCPY 15
	Color("#686866"), # MCPY 16
	Color("#815f3a"), # MCPY 17
	Color("#416146"), # MCPY 18
	Color("#b3a35d"), # MCPY 19
	Color("#91b2bf"), # MCPY 20
	Color("#a34746"), # MCPY 21
	Color("#b57241"), # MCPY 22
	Color("#c7ac4f"), # MCPY 23
	Color("#94ad55"), # MCPY 24
	Color("#557a46"), # MCPY 25
	Color("#539d90"), # MCPY 26
	Color("#508793"), # MCPY 27
	Color("#46668f"), # MCPY 28
	Color("#765689"), # MCPY 29
	Color("#595684"), # MCPY 30
	Color("#776684"), # MCPY 31
	Color("#8e5480"), # MCPY 32
	Color("#ba7f90"), # MCPY 33
	Color("#3d3b42"), # MCPY 34
	Color("#77777a"), # MCPY 35
	Color("#c9c7bc"), # MCPY 36
	Color("#bda54a"), # MCPY 37
	Color("#a74d4d"), # MCPY 38
	Color("#7e5d4d"), # MCPY 39
	Color("#a95148"), # MCPY 40
	Color("#bca850"), # MCPY 41
	Color("#a4abae"), # MCPY 42
	Color("#9a9384"), # MCPY 43
	Color("#9a9384"), # MCPY 44
	Color("#a16c5d"), # MCPY 45
	Color("#a5564a"), # MCPY 46
	Color("#805f45"), # MCPY 47
	Color("#677b60"), # MCPY 48
	Color("#4e4861"), # MCPY 49
	Color("#b88c55"), # MCPY 50
	Color("#bd7639"), # MCPY 51
	Color("#52585a"), # MCPY 52
	Color("#b58c55"), # MCPY 53
	Color("#9a723e"), # MCPY 54
	Color("#a45143"), # MCPY 55
	Color("#677d7c"), # MCPY 56
	Color("#71a8a6"), # MCPY 57
	Color("#967047"), # MCPY 58
	Color("#7f8b44"), # MCPY 59
	Color("#73543f"), # MCPY 60
	Color("#696d6a"), # MCPY 61
	Color("#716455"), # MCPY 62
	Color("#977246"), # MCPY 63
	Color("#977246"), # MCPY 64
	Color("#99774e"), # MCPY 65
	Color("#696763"), # MCPY 66
	Color("#777b77"), # MCPY 67
	Color("#9b794c"), # MCPY 68
	Color("#7e7970"), # MCPY 69
	Color("#85817b"), # MCPY 70
	Color("#949d9f"), # MCPY 71
	Color("#a48158"), # MCPY 72
	Color("#835f57"), # MCPY 73
	Color("#946659"), # MCPY 74
	Color("#a86955"), # MCPY 75
	Color("#73564a"), # MCPY 76
	Color("#828587"), # MCPY 77
	Color("#dcdfe1"), # MCPY 78
	Color("#94b4c1"), # MCPY 79
	Color("#dcdfe1"), # MCPY 80
	Color("#5c7649"), # MCPY 81
	Color("#87828b"), # MCPY 82
	Color("#829956"), # MCPY 83
	Color("#775943"), # MCPY 84
]

const NAMES := ["Aire", "Cesped", "Tierra", "Piedra", "Arena", "Asfalto", "Linea", "Acera",
	"Muro crema", "Muro azul", "Muro terracota", "Muro blanco", "Vidrio", "Madera", "Hojas",
	"Techo", "Ladrillo", "Neon rosa", "Neon cian", "Farola", "Roca base", "Metal"] + [
	"Piedra",
	"Pasto",
	"Tierra",
	"Adoquín",
	"Tablones",
	"Brote",
	"Roca madre",
	"Agua",
	"Agua quieta",
	"Lava",
	"Lava quieta",
	"Arena",
	"Grava",
	"Mena de oro",
	"Mena de hierro",
	"Mena de carbón",
	"Tronco",
	"Hojas",
	"Esponja",
	"Vidrio",
	"Lana roja",
	"Lana naranja",
	"Lana amarilla",
	"Lana lima",
	"Lana verde",
	"Lana aguamarina",
	"Lana cian",
	"Lana azul",
	"Lana morada",
	"Lana índigo",
	"Lana violeta",
	"Lana magenta",
	"Lana rosada",
	"Lana negra",
	"Lana gris",
	"Lana blanca",
	"Flor amarilla",
	"Rosa roja",
	"Hongo café",
	"Hongo rojo",
	"Bloque de oro",
	"Bloque de hierro",
	"Losa doble",
	"Losa",
	"Ladrillos",
	"TNT",
	"Estantería",
	"Adoquín con musgo",
	"Obsidiana",
	"Antorcha",
	"Fuego",
	"Generador decorativo",
	"Escalera de madera",
	"Cofre",
	"Polvo de redstone",
	"Mena de diamante",
	"Bloque de diamante",
	"Mesa de trabajo",
	"Cultivo",
	"Tierra labrada",
	"Horno",
	"Horno encendido",
	"Letrero con poste",
	"Puerta de madera",
	"Escala",
	"Rieles",
	"Escalera de adoquín",
	"Letrero",
	"Palanca",
	"Placa de piedra",
	"Puerta de hierro",
	"Placa de madera",
	"Mena de redstone",
	"Mena de redstone activa",
	"Antorcha de redstone",
	"Antorcha de redstone apagada",
	"Botón de piedra",
	"Capa de nieve",
	"Hielo",
	"Bloque de nieve",
	"Cactus",
	"Arcilla",
	"Caña de azúcar",
	"Tocadiscos",
]

## Approximate mass (kg) of a 1 m debris cube (scaled down from real density for playability).
const MASS := [0, 60, 70, 140, 60, 120, 120, 120, 110, 110, 110, 110, 40, 45, 8, 90, 130, 30, 30, 30, 400, 160] + [
80,80,80,80,80,15,80,15,15,15,15,80,80,80,80,80,80,80,80,80,80,80,80,80,80,80,80,80,80,80,80,80,80,80,80,80,15,15,15,15,80,80,80,80,80,80,80,80,80,15,80,80,80,80,15,80,80,80,15,80,80,80,80,80,80,15,80,80,80,15,80,15,80,80,15,15,80,15,80,80,80,80,15,80]

# The old city palette remains 0–21; MCPY IDs 1–84 map to engine IDs 22–105.
const MCPY_OFFSET := 21
const MCPY_COUNT := 84
const MCPY_PLANKS := MCPY_OFFSET + 5
const MCPY_SHAPES := [
	"cube", # 1
	"cube", # 2
	"cube", # 3
	"cube", # 4
	"cube", # 5
	"plant", # 6
	"cube", # 7
	"liquid", # 8
	"liquid", # 9
	"liquid", # 10
	"liquid", # 11
	"cube", # 12
	"cube", # 13
	"cube", # 14
	"cube", # 15
	"cube", # 16
	"cube", # 17
	"leaves", # 18
	"cube", # 19
	"glass", # 20
	"cube", # 21
	"cube", # 22
	"cube", # 23
	"cube", # 24
	"cube", # 25
	"cube", # 26
	"cube", # 27
	"cube", # 28
	"cube", # 29
	"cube", # 30
	"cube", # 31
	"cube", # 32
	"cube", # 33
	"cube", # 34
	"cube", # 35
	"cube", # 36
	"plant", # 37
	"plant", # 38
	"plant", # 39
	"plant", # 40
	"cube", # 41
	"cube", # 42
	"cube", # 43
	"slab", # 44
	"cube", # 45
	"cube", # 46
	"cube", # 47
	"cube", # 48
	"cube", # 49
	"torch", # 50
	"fire", # 51
	"spawner", # 52
	"stairs", # 53
	"cube", # 54
	"flat", # 55
	"cube", # 56
	"cube", # 57
	"cube", # 58
	"crop", # 59
	"soil", # 60
	"cube", # 61
	"cube", # 62
	"sign_post", # 63
	"door", # 64
	"ladder", # 65
	"rails", # 66
	"stairs", # 67
	"sign", # 68
	"lever", # 69
	"pressure_plate", # 70
	"door", # 71
	"pressure_plate", # 72
	"cube", # 73
	"cube", # 74
	"torch", # 75
	"torch", # 76
	"button", # 77
	"snow", # 78
	"tinted_glass", # 79
	"cube", # 80
	"cactus", # 81
	"cube", # 82
	"plant", # 83
	"cube", # 84
]
const NON_SOLID := ["liquid", "plant", "crop", "torch", "fire", "flat", "rails", "pressure_plate", "ladder", "sign", "sign_post", "button", "lever"]
# This bit is used only for aimed block queries. Kinematic bodies do not collide with areas.
const PICK_LAYER := 256
static var _materials: Dictionary = {}

static func valid(id: int) -> bool:
	return id >= AIR and id < COLORS.size()

static func color(id: int) -> Color:
	return COLORS[id] if valid(id) else COLORS[AIR]

static func shape_name(id: int) -> String:
	return MCPY_SHAPES[id - MCPY_OFFSET - 1] if id > MCPY_OFFSET and valid(id) else "cube"

static func build_palette() -> PackedInt32Array:
	var ids := PackedInt32Array()
	for i in range(MCPY_OFFSET + 1, MCPY_OFFSET + MCPY_COUNT + 1):
		ids.append(i)
	return ids

static func emissive(id: int) -> bool:
	# Glass and historic neon remain save-compatible, but no longer light the whole street.
	return id == LAMP or id - MCPY_OFFSET in [10, 11, 50, 51, 62, 75]

static func breakable(id: int) -> bool:
	return valid(id) and id != AIR and id != BEDROCK and id != MCPY_OFFSET + 7

static func fragile(id: int) -> bool:
	return id in [GLASS, LEAVES, LAMP, NEON_PINK, NEON_CYAN] or shape_name(id) in ["glass", "tinted_glass", "leaves", "plant", "crop", "torch", "fire"]

# [size, center, main color/accent index, yaw]; all dimensions in one-metre cell space.
static func parts(id: int) -> Array:
	match shape_name(id):
		"slab": return [[Vector3(1, .5, 1), Vector3(0, -.25, 0), 0, 0.0]]
		"stairs": return [[Vector3(1, .5, 1), Vector3(0, -.25, 0), 0, 0.0], [Vector3(1, .5, .5), Vector3(0, .25, -.25), 1, 0.0]]
		"soil": return [[Vector3(1, .9375, 1), Vector3(0, -.03125, 0), 0, 0.0]]
		"snow": return [[Vector3(1, .0625, 1), Vector3(0, -.46875, 0), 0, 0.0]]
		"cactus": return [[Vector3(.875, 1, .875), Vector3.ZERO, 0, 0.0]]
		"liquid": return [[Vector3(1, .875, 1), Vector3(0, -.0625, 0), 0, 0.0]]
		"door": return [[Vector3(1, 1, .11), Vector3(0, 0, -.44), 0, 0.0], [Vector3(.08, .09, .10), Vector3(.35, 0, -.35), 1, 0.0]]
		"plant", "fire":
			return [[Vector3(.76, .7, .045), Vector3(0, -.15, 0), 0, PI * .25], [Vector3(.76, .7, .045), Vector3(0, -.15, 0), 1, -PI * .25]]
		"crop":
			var p := []
			for x in [-.25, .25]:
				for z in [-.25, .25]:
					p.append([Vector3(.24, .6, .045), Vector3(x, -.2, z), 0, PI * .25])
					p.append([Vector3(.24, .6, .045), Vector3(x, -.2, z), 1, -PI * .25])
			return p
		"torch": return [[Vector3(.09, .58, .09), Vector3(0, -.21, 0), 1, 0.0], [Vector3(.13, .12, .13), Vector3(0, .14, 0), 0, 0.0]]
		"flat": return [[Vector3(.92, .025, .10), Vector3(0, -.478, 0), 0, 0.0], [Vector3(.10, .025, .92), Vector3(0, -.478, 0), 0, 0.0]]
		"rails":
			var p := [[Vector3(.08, .055, 1), Vector3(-.27, -.45, 0), 1, 0.0], [Vector3(.08, .055, 1), Vector3(.27, -.45, 0), 1, 0.0]]
			for z in [-.37, 0.0, .37]: p.append([Vector3(.82, .04, .09), Vector3(0, -.48, z), 0, 0.0])
			return p
		"pressure_plate": return [[Vector3(.875, .055, .875), Vector3(0, -.465, 0), 0, 0.0]]
		"button": return [[Vector3(.25, .12, .12), Vector3(0, -.06, -.43), 0, 0.0]]
		"lever": return [[Vector3(.27, .06, .3), Vector3(0, -.46, 0), 0, 0.0], [Vector3(.07, .4, .07), Vector3(0, -.25, 0), 1, 0.0]]
		"sign": return [[Vector3(.92, .47, .07), Vector3(0, 0, -.43), 0, 0.0]]
		"sign_post": return [[Vector3(.92, .46, .07), Vector3(0, .18, 0), 0, 0.0], [Vector3(.10, .48, .10), Vector3(0, -.26, 0), 1, 0.0]]
		"ladder":
			var p := [[Vector3(.08, 1, .06), Vector3(-.32, 0, -.44), 0, 0.0], [Vector3(.08, 1, .06), Vector3(.32, 0, -.44), 0, 0.0]]
			for y in [-.36, -.12, .12, .36]: p.append([Vector3(.70, .065, .065), Vector3(0, y, -.44), 1, 0.0])
			return p
		"spawner":
			var p := []
			for x in [-.46, .46]:
				for z in [-.46, .46]: p.append([Vector3(.08, 1, .08), Vector3(x, 0, z), 0, 0.0])
			for y in [-.46, 0.0, .46]:
				for s in [-.46, .46]:
					p.append([Vector3(1, .08, .08), Vector3(0, y, s), 0, 0.0])
					p.append([Vector3(.08, .08, 1), Vector3(s, y, 0), 0, 0.0])
			return p
	return [[Vector3.ONE, Vector3.ZERO, 0, 0.0]]

static func _surface(id: int, accent: int) -> StandardMaterial3D:
	var key := Vector2i(id, accent)
	if _materials.has(key):
		return _materials[key]
	var mat := StandardMaterial3D.new()
	var base := color(id)
	if accent != 0:
		base = base.darkened(.21)
	var model := shape_name(id)
	var ordinal := id - MCPY_OFFSET
	mat.roughness = .93
	if model in ["liquid", "glass", "tinted_glass"] or id == GLASS:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.roughness = .32
		base.a = .56 if ordinal in [8, 9, 20, 79] or id == GLASS else .92
	else:
		# Original pixel surfaces; no assets from the separate upstream texture tree.
		var pixels := Image.create(16, 16, false, Image.FORMAT_RGB8)
		var rng := RandomNumberGenerator.new()
		rng.seed = id * 27449 + accent * 79
		for y in 16:
			for x in 16:
				var n := rng.randf_range(-.11, .09)
				if ordinal in [5, 47, 53, 54, 58, 63, 64, 68, 84] and y % 4 == 0: n -= .16
				elif ordinal in [14, 15, 16, 56, 73, 74] and (x * 7 + y * 11) % 19 < 3: n += .22
				elif ordinal == 45 and (y % 4 == 0 or (x + floori(y / 4.0) * 4) % 8 == 0): n += .18
				pixels.set_pixel(x, y, Color(clampf(base.r+n, 0, 1), clampf(base.g+n, 0, 1), clampf(base.b+n, 0, 1)))
		pixels.generate_mipmaps()
		mat.albedo_texture = ImageTexture.create_from_image(pixels)
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		base = Color.WHITE
	mat.albedo_color = base
	if emissive(id) and accent == 0:
		mat.emission_enabled = true
		mat.emission = color(id)
		mat.emission_energy_multiplier = .28
	_materials[key] = mat
	return mat

static func make_buildable(id: int) -> CollisionObject3D:
	assert(valid(id) and id != AIR)
	var body: CollisionObject3D
	if shape_name(id) in NON_SOLID:
		var area := Area3D.new()
		area.monitoring = false
		area.monitorable = false
		body = area
		body.collision_layer = PICK_LAYER
	else:
		body = StaticBody3D.new()
		body.collision_layer = 1
	body.collision_mask = 0
	for p in parts(id):
		var box := BoxMesh.new()
		box.size = p[0]
		box.material = _surface(id, p[2])
		var mesh := MeshInstance3D.new()
		mesh.mesh = box
		mesh.position = p[1]
		mesh.rotation.y = p[3]
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.add_child(mesh)
		# The solid cage is walk-blocking despite its decorative gaps.
		if shape_name(id) == "spawner":
			continue
		var hit := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = p[0]
		hit.shape = shape
		hit.position = p[1]
		hit.rotation.y = p[3]
		body.add_child(hit)
	if shape_name(id) == "spawner":
		var hit := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3.ONE
		hit.shape = shape
		body.add_child(hit)
	return body
