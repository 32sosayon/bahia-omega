extends RefCounted
## One profile shared by the voxel tools and avatar without changing SAMap saves.

const PATH := "user://voxel_profile.cfg"
const SKINS := 9
static var _loaded := false
static var _skin := 0
static var _avatar := false
static var _block := 4

static func _read() -> void:
	if _loaded:
		return
	_loaded = true
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	_skin = posmod(int(cfg.get_value("voxel", "skin", 0)), SKINS)
	_avatar = bool(cfg.get_value("voxel", "city_avatar", false))
	_block = posmod(int(cfg.get_value("voxel", "block", 4)), Blocks.MCPY_COUNT)

static func current_skin() -> int:
	_read()
	return _skin

static func avatar_enabled() -> bool:
	_read()
	return _avatar

static func block_index() -> int:
	_read()
	return _block

static func set_skin(value: int) -> void:
	_read()
	_skin = posmod(value, SKINS)
	_save()

static func set_avatar(value: bool) -> void:
	_read()
	_avatar = value
	_save()

static func set_block_index(value: int) -> void:
	_read()
	var new_index := posmod(value, Blocks.MCPY_COUNT)
	if _block != new_index:
		_block = new_index
		_save()

static func _save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("voxel", "skin", _skin)
	cfg.set_value("voxel", "city_avatar", _avatar)
	cfg.set_value("voxel", "block", _block)
	var next := PATH + ".tmp"
	if cfg.save(next) == OK:
		DirAccess.rename_absolute(ProjectSettings.globalize_path(next), ProjectSettings.globalize_path(PATH))
