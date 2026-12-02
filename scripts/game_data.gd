class_name GameData
extends RefCounted
## Datos del mapa extraídos del paquete de Bahía Omega. Admite copias portables
## y reutiliza los datos ya instalados por el usuario sin redistribuirlos.

static func root() -> String:
	var custom := OS.get_environment("BAHIA_GAMEDATA").strip_edges()
	if not custom.is_empty():
		return custom
	var old_sa_dir := OS.get_environment("BAHIA_GAMEDATA_DIR").strip_edges()
	if not old_sa_dir.is_empty():
		return old_sa_dir.trim_suffix("/").get_base_dir()
	if FileAccess.file_exists("res://gamedata/sa/world_meta.json"):
		return "res://gamedata"
	var installed := OS.get_user_data_dir().path_join("gamedata")
	if FileAccess.file_exists(installed.path_join("sa/world_meta.json")):
		return installed
	return "res://gamedata"

static func sa_dir() -> String:
	var legacy := OS.get_environment("BAHIA_GAMEDATA_DIR").strip_edges()
	if OS.get_environment("BAHIA_GAMEDATA").strip_edges().is_empty() and not legacy.is_empty():
		return legacy
	return root().path_join("sa")

static func paths_file() -> String:
	return root().path_join("sa_paths.json")

static func gta_dir() -> String:
	return root().path_join("gta")

static func gta_data_dir() -> String:
	var gta := gta_dir()
	return gta.path_join("data") if DirAccess.dir_exists_absolute(gta.path_join("data")) else gta
