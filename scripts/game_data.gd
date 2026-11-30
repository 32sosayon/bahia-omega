class_name GameData
extends RefCounted
## Resuelve rutas: usa res://gamedata (empaquetado, Android) o las carpetas externas del PC.

static func bundled() -> bool:
	return DirAccess.dir_exists_absolute("res://gamedata/sa") or FileAccess.file_exists("res://gamedata/sa/world_meta.json")

static func sa_dir() -> String:
	return "res://gamedata/sa" if bundled() else "C:/Users/Admin/Documents/saaaaa/godot_sa/data"

static func paths_file() -> String:
	return "res://gamedata/sa_paths.json" if bundled() else "C:/Users/Admin/Documents/saaaaa/assets/sa_paths.json"

static func gta_dir() -> String:
	return "res://gamedata/gta" if bundled() else "C:/Users/Admin/Downloads/GT4-SAN_ANDREAS"

static func gta_data_dir() -> String:
	return "res://gamedata/gta" if bundled() else "C:/Users/Admin/Downloads/GT4-SAN_ANDREAS/data"
