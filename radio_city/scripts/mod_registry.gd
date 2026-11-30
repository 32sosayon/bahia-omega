extends RefCounted

## Loads data-only mission mods. No external script or executable code is evaluated.
static func load_missions() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var directory := DirAccess.open("res://radio_city/mods")
	if directory == null:
		return result
	var files := directory.get_files()
	files.sort()
	for filename in files:
		if not filename.to_lower().ends_with(".json"):
			continue
		var file := FileAccess.open("res://radio_city/mods/" + filename, FileAccess.READ)
		if file == null:
			continue
		var parsed: Variant = JSON.parse_string(file.get_as_text())
		if not parsed is Dictionary:
			push_warning("Mod ignorado (se esperaba un objeto JSON): " + filename)
			continue
		if not parsed.has("id") or not parsed.has("name") or not parsed.has("destination"):
			push_warning("Mod ignorado (faltan id, name o destination): " + filename)
			continue
		var destination: Variant = parsed["destination"]
		if not destination is Array or destination.size() < 2:
			push_warning("Mod ignorado (destination debe ser [x,z]): " + filename)
			continue
		var start: Variant = parsed.get("start", [0, 0])
		if not start is Array or start.size() < 2:
			start = [0, 0]
		result.append({
			"id": str(parsed["id"]),
			"name": str(parsed["name"]),
			"description": str(parsed.get("description", "Encargo especial de la comunidad.")),
			"start": [float(start[0]), float(start[1])],
			"destination": [float(destination[0]), float(destination[1])],
			"reward": maxi(25, int(parsed.get("reward", 100)))
		})
	return result
