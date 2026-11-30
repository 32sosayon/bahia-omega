class_name Handling
extends RefCounted
## Reads real vehicle tuning (mass, drag, traction, engine, brakes, suspension) from the
## user's San Andreas install (data/handling.cfg) and maps it to Godot VehicleBody3D values.

static var CFG: String = GameData.gta_data_dir() + "/handling.cfg"

## id -> [display name, body style, extracted 3D model key]
const CATALOG := {
	"INFERNUS": ["Infernus", "super", "infernus"],
	"BANSHEE":  ["Banshee", "super", "banshee"],
	"CHEETAH":  ["Cheetah", "super", "cheetah"],
	"TURISMO":  ["Turismo", "super", "turismo"],
	"BULLET":   ["Bullet", "super", "bullet"],
	"ZR350":    ["ZR-350", "super", "zr350"],
	"ELEGY":    ["Elegy", "super", "elegy"],
	"SULTAN":   ["Sultan", "sedan", "sultan"],
	"GREENWOO": ["Greenwood", "sedan", "greenwoo"],
	"SAVANNA":  ["Savanna", "sedan", "savanna"],
	"VOODOO":   ["Voodoo", "sedan", "voodoo"],
	"SABRE":    ["Sabre", "sedan", "sabre"],
	"TAHOMA":   ["Tahoma", "sedan", "tahoma"],
	"REMINGTN": ["Remington", "sedan", "remingtn"],
	"COPCARLA": ["LSPD Cruiser", "police", "copcarla"],
	"SENTINEL": ["Sultan", "sedan", "sultan"],
	"PATRIOT":  ["Savanna", "sedan", "savanna"]
}

const TRAFFIC_IDS := [
	"SULTAN", "GREENWOO", "SAVANNA", "VOODOO", "SABRE", "TAHOMA",
	"REMINGTN", "ELEGY", "BANSHEE", "ZR350", "CHEETAH", "INFERNUS", "TURISMO", "BULLET"
]

static var _cache: Dictionary = {}

static func _defaults() -> Dictionary:
	return {
		"mass": 1450.0, "drag": 2.0, "com_z": 0.0, "traction": 0.78, "loss": 0.8, "bias": 0.5,
		"max_kmh": 180.0, "accel": 24.0, "drive": "R", "brake": 9.0, "steer_deg": 32.0,
		"susp_force": 1.3, "susp_damp": 0.14, "susp_upper": 0.28, "susp_lower": -0.14, "dmg_mult": 0.5
	}

static func load_all() -> Dictionary:
	if not _cache.is_empty():
		return _cache
	var f := FileAccess.open(CFG, FileAccess.READ)
	if f != null:
		while not f.eof_reached():
			var line := f.get_line().strip_edges()
			if line == "" or line.begins_with(";") or line.begins_with("!") or line.begins_with("$") or line.begins_with("%") or line.begins_with("^"):
				continue
			var t := line.split(" ", false)
			var parts: Array = []
			for s in t:
				for s2 in s.split("\t", false):
					parts.append(s2)
			if parts.size() < 30 or not CATALOG.has(parts[0]):
				continue
			_cache[parts[0]] = {
				"mass": float(parts[1]), "drag": float(parts[3]), "com_z": float(parts[6]),
				"traction": float(parts[8]), "loss": float(parts[9]), "bias": float(parts[10]),
				"max_kmh": float(parts[12]), "accel": float(parts[13]), "drive": str(parts[15]),
				"brake": float(parts[17]), "steer_deg": float(parts[20]),
				"susp_force": float(parts[21]), "susp_damp": float(parts[22]),
				"susp_upper": float(parts[24]), "susp_lower": float(parts[25]), "dmg_mult": float(parts[29])
			}
	for id in CATALOG:
		if not _cache.has(id):
			_cache[id] = _defaults()
	return _cache

static func get_spec(id: String) -> Dictionary:
	var all := load_all()
	var key := id.to_upper()
	var spec: Dictionary = (all.get(key, _defaults()) as Dictionary).duplicate()
	var entry: Array = CATALOG.get(key, ["Sultan", "sedan", "sultan"])
	spec["id"] = key
	spec["name"] = str(entry[0])
	spec["style"] = str(entry[1])
	spec["model"] = str(entry[2])
	return spec

static func from_file() -> bool:
	return FileAccess.file_exists(CFG)
