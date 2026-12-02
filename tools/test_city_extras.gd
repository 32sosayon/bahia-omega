extends SceneTree
const City := preload("res://scripts/city_extras.gd")

func _initialize() -> void:
	var c := City.new()
	var ok: bool = not c.can_record(Vector3.ZERO)
	c.active = true
	for i in City.SITES.size():
		var point: Vector3 = City.SITES[i]["pos"]
		ok = ok and c.progress == i and c.can_record(point)
		ok = ok and not c.can_record(point + Vector3.UP * 30) and not c.can_record(point + Vector3.RIGHT * 80)
		var reward: int = c._record_saved_photo()
		ok = ok and reward == (City.REWARD if i == 2 else 0)
	ok = ok and c.done and not c.active and c._record_saved_photo() == 0
	ok = ok and City.bulletin("Ganton", "21:05", "LLUVIA", 0).contains("mojado")
	ok = ok and City.bulletin("Ganton", "21:05", "LLUVIA", 3).contains("operativo")
	ok = ok and City.bulletin("Ganton", "21:05", "NEBLINA COSTERA", 0).contains("Neblina")
	c.free()
	print("CITY_EXTRAS_OK=", ok)
	quit(0 if ok else 1)
