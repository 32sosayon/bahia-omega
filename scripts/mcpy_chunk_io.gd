extends RefCounted
## MCPY community/save.py compatible: gzip, NBT Level.Blocks (16×128×16),
## legacy signed base36 filenames and layout. Copyright (c) 2020 Obiwac.
## Port details and upstream notice: docs/MCPY.md and docs/third_party/MCPY-MIT.txt.

const SIZE := 32768
const MAX_NBT := 262144
const ALPHABET := "0123456789abcdefghijklmnopqrstuvwxyz"
const LEGACY_TO_MCPY := [0, 2, 3, 1, 12, 1, 5, 4, 5, 4, 45, 24, 20, 17, 18, 5, 45, 50, 50, 50, 7, 42]

static func base36(value: int) -> String:
	if value == 0:
		return "0"
	var n := absi(value)
	var out := ""
	while n > 0:
		out = ALPHABET.substr(n % 36, 1) + out
		n = floori(float(n) / 36.0)
	return ("-" if value < 0 else "") + out

static func relative_path(k: Vector2i) -> String:
	return "%s/%s/c.%s.%s.dat" % [base36(posmod(k.x, 64)), base36(posmod(k.y, 64)), base36(k.x), base36(k.y)]

static func from_mcpy(id: int) -> int:
	return Blocks.MCPY_OFFSET + id if id > 0 and id <= Blocks.MCPY_COUNT else Blocks.AIR

static func to_mcpy(id: int) -> int:
	if id >= 0 and id < LEGACY_TO_MCPY.size():
		return LEGACY_TO_MCPY[id]
	return id - Blocks.MCPY_OFFSET if Blocks.valid(id) else 0

static func decode_raw(data: PackedByteArray) -> PackedByteArray:
	if data.size() < 12 or data.size() > MAX_NBT:
		return PackedByteArray()
	var s := StreamPeerBuffer.new()
	s.big_endian = true
	s.data_array = data
	if s.get_u8() != 10 or not _skip_string(s):
		return PackedByteArray()
	while s.get_available_bytes() > 0:
		var kind := s.get_u8()
		if kind == 0:
			break
		var name := _read_string(s)
		if name == "Level" and kind == 10:
			return _read_level(s)
		if not _skip_tag(s, kind, 0):
			break
	return PackedByteArray()

static func _read_level(s: StreamPeerBuffer) -> PackedByteArray:
	while s.get_available_bytes() > 0:
		var kind := s.get_u8()
		if kind == 0:
			break
		var name := _read_string(s)
		if name == "Blocks" and kind == 7:
			if s.get_available_bytes() < SIZE + 4 or s.get_32() != SIZE:
				break
			return s.get_data(SIZE)[1]
		if not _skip_tag(s, kind, 0):
			break
	return PackedByteArray()

static func _read_string(s: StreamPeerBuffer) -> String:
	if s.get_available_bytes() < 2:
		return ""
	var n := s.get_u16()
	if n > s.get_available_bytes():
		s.seek(s.get_size())
		return ""
	return (s.get_data(n)[1] as PackedByteArray).get_string_from_utf8()

static func _skip_string(s: StreamPeerBuffer) -> bool:
	if s.get_available_bytes() < 2:
		return false
	var n := s.get_u16()
	return _skip_bytes(s, n)

static func _skip_bytes(s: StreamPeerBuffer, n: int) -> bool:
	if n < 0 or n > s.get_available_bytes():
		return false
	s.seek(s.get_position() + n)
	return true

static func _skip_tag(s: StreamPeerBuffer, kind: int, depth: int) -> bool:
	if depth > 16:
		return false
	match kind:
		1, 2, 3, 4, 5, 6:
			return _skip_bytes(s, [1, 2, 4, 8, 4, 8][kind - 1])
		7, 11, 12:
			if s.get_available_bytes() < 4:
				return false
			var n := s.get_32()
			return n >= 0 and _skip_bytes(s, n * (1 if kind == 7 else (4 if kind == 11 else 8)))
		8:
			return _skip_string(s)
		9:
			if s.get_available_bytes() < 5:
				return false
			var subtype := s.get_u8()
			var count := s.get_32()
			if count < 0 or count > SIZE or (subtype == 0 and count > 0):
				return false
			for i in count:
				if not _skip_tag(s, subtype, depth + 1):
					return false
			return true
		10:
			while s.get_available_bytes() > 0:
				var part := s.get_u8()
				if part == 0:
					return true
				if not _skip_string(s) or not _skip_tag(s, part, depth + 1):
					return false
	return false

static func read_chunk(root: String, k: Vector2i) -> PackedByteArray:
	var f := FileAccess.open(root.path_join(relative_path(k)), FileAccess.READ)
	if f == null or f.get_length() > MAX_NBT:
		return PackedByteArray()
	var raw := f.get_buffer(f.get_length())
	if raw.size() > 2 and raw[0] == 31 and raw[1] == 139:
		raw = raw.decompress_dynamic(MAX_NBT, FileAccess.COMPRESSION_GZIP)
	return decode_raw(raw)

static func _named(s: StreamPeerBuffer, kind: int, name: String) -> void:
	var text := name.to_utf8_buffer()
	s.put_u8(kind)
	s.put_u16(text.size())
	s.put_data(text)

static func write_chunk(root: String, k: Vector2i, blocks: PackedByteArray) -> Error:
	if blocks.size() != SIZE:
		return ERR_INVALID_PARAMETER
	var s := StreamPeerBuffer.new()
	s.big_endian = true
	_named(s, 10, "")
	_named(s, 10, "Level")
	_named(s, 3, "xPos")
	s.put_32(k.x)
	_named(s, 3, "zPos")
	s.put_32(k.y)
	_named(s, 7, "Blocks")
	s.put_32(SIZE)
	s.put_data(blocks)
	s.put_u8(0)
	s.put_u8(0)
	var path := ProjectSettings.globalize_path(root.path_join(relative_path(k)))
	var err := DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	if err != OK:
		return err
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	if not f.store_buffer(s.data_array.compress(FileAccess.COMPRESSION_GZIP)):
		f.close()
		return ERR_CANT_CREATE
	f.close()
	return DirAccess.rename_absolute(tmp, path)
