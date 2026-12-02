extends RefCounted
## Shared survival inventory for the city voxel avatar and the MCPY realm.
const PATH := "user://bahia_survival.cfg"
const O := Blocks.MCPY_OFFSET
const MAX_STACK := 999
const RECIPES := [
	{"label": "Tablones", "needs": [[O + 17, Blocks.WOOD]], "out": O + 5, "count": 4},
	{"label": "Mesa", "needs": [[O + 5], [O + 5], [O + 5], [O + 5]], "out": O + 58, "count": 1},
	{"label": "Escaleras", "needs": [[O + 5], [O + 5], [O + 5]], "out": O + 53, "count": 4},
	{"label": "Vidrio", "needs": [[O + 12, Blocks.SAND], [O + 12, Blocks.SAND], [O + 16]], "out": O + 20, "count": 2},
	{"label": "Antorchas", "needs": [[O + 5], [O + 16]], "out": O + 50, "count": 4},
]
static var _items: Dictionary = {}
static var _loaded := false

static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	_items = {O + 5: 8, O + 50: 4}
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	var saved: Variant = cfg.get_value("inventory", "items", null)
	if saved is Dictionary:
		_items.clear()
		for id in saved:
			if id is int and Blocks.breakable(id) and saved[id] is int and saved[id] > 0:
				_items[id] = mini(saved[id], MAX_STACK)

static func _commit(next: Dictionary) -> bool:
	var cfg := ConfigFile.new()
	cfg.set_value("inventory", "items", next)
	var tmp := PATH + ".tmp"
	if cfg.save(tmp) != OK or DirAccess.rename_absolute(tmp, PATH) != OK:
		return false
	_items = next
	return true

static func count(id: int) -> int:
	_load()
	return int(_items.get(id, 0))

static func add(id: int, amount: int = 1) -> bool:
	_load()
	if not Blocks.breakable(id) or amount <= 0 or count(id) + amount > MAX_STACK:
		return false
	var next := _items.duplicate()
	next[id] = count(id) + amount
	return _commit(next)

static func spend(id: int) -> bool:
	_load()
	if count(id) < 1:
		return false
	var next := _items.duplicate()
	next[id] = count(id) - 1
	return _commit(next)

static func craft(recipe: int) -> int:
	_load()
	if recipe < 0 or recipe >= RECIPES.size():
		return Blocks.AIR
	var r: Dictionary = RECIPES[recipe]
	var next := _items.duplicate()
	for options: Array in r["needs"]:
		var paid := false
		for id: int in options:
			if int(next.get(id, 0)) > 0:
				next[id] -= 1
				paid = true
				break
		if not paid:
			return Blocks.AIR
	var out: int = r["out"]
	var qty := int(next.get(out, 0)) + int(r["count"])
	if qty > MAX_STACK:
		return Blocks.AIR
	next[out] = qty
	return out if _commit(next) else Blocks.AIR

static func instructions() -> String:
	return "Crafteo con Mayús + número\n1 Tablones (1 tronco) · 2 Mesa (4 tablones)\n3 Escaleras (3 tablones) · 4 Vidrio (2 arenas + carbón)\n5 Antorchas (1 tablón + carbón)"
