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
]

const NAMES := ["Aire", "Cesped", "Tierra", "Piedra", "Arena", "Asfalto", "Linea", "Acera",
	"Muro crema", "Muro azul", "Muro terracota", "Muro blanco", "Vidrio", "Madera", "Hojas",
	"Techo", "Ladrillo", "Neon rosa", "Neon cian", "Farola", "Roca base", "Metal"]

## Approximate mass (kg) of a 1 m debris cube (scaled down from real density for playability).
const MASS := [0, 60, 70, 140, 60, 120, 120, 120, 110, 110, 110, 110, 40, 45, 8, 90, 130, 30, 30, 30, 400, 160]

static func color(id: int) -> Color:
	return COLORS[id]

static func emissive(id: int) -> bool:
	return id == GLASS or id == NEON_PINK or id == NEON_CYAN or id == LAMP

static func breakable(id: int) -> bool:
	return id != AIR and id != BEDROCK

## Blocks a pistol bullet can shatter.
static func fragile(id: int) -> bool:
	return id == GLASS or id == LEAVES or id == LAMP or id == NEON_PINK or id == NEON_CYAN
