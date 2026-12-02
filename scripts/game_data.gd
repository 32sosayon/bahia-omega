class_name GameData
extends RefCounted
## El modo Costa Violeta no requiere archivos externos.
## BAHIA_GAMEDATA puede señalar una carpeta con la estructura de res://gamedata.

static func root() -> String:
	var custom := OS.get_environment("BAHIA_GAMEDATA").strip_edges()
	return custom if not custom.is_empty() else "res://gamedata"

static func sa_dir() -> String:
	return root().path_join("sa")

static func paths_file() -> String:
	return root().path_join("sa_paths.json")

static func gta_dir() -> String:
	return root().path_join("gta")

static func gta_data_dir() -> String:
	var gta := gta_dir()
	return gta.path_join("data") if DirAccess.dir_exists_absolute(gta.path_join("data")) else gta
