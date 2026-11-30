extends Node3D

const BASE := "res://radio_city/mareas/"
const STEP := 32.0
const RANGE := 3
var driver: Node3D
var port := false
var core := 2
var tiles := {}
var atlas: Dictionary
var samples: Array
var center := Vector2i(99999999, 99999999)
var materials := {}
var cabinet: Label3D

func _ready() -> void:
	atlas = JSON.parse_string(FileAccess.get_file_as_string(BASE + "atlas.json"))
	samples = atlas.values()
	for kind in ["road", "house", "building", "shop", "skyscraper", "grass"]:
		var m := StandardMaterial3D.new()
		var img := Image.new()
		img.load_png_from_buffer(FileAccess.get_file_as_bytes(BASE + "gtasa_" + kind + ".png"))
		if img != null and not img.is_empty():
			m.albedo_texture = ImageTexture.create_from_image(img)
		materials[kind] = m
	var neon := StandardMaterial3D.new()
	neon.albedo_color = Color("#ffae64") if not port else Color("#ffa555")
	neon.emission_enabled = true
	neon.emission = neon.albedo_color
	materials["signal"] = neon
	_box(self, Vector3(4,1,-12), Vector3(1.5,2,1), "shop", true)
	_box(self, Vector3(4,1.5,-11.46), Vector3(1.05,0.65,0.1), "signal", false)
	cabinet = Label3D.new()
	cabinet.position = Vector3(4,2.8,-12)
	cabinet.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	cabinet.font_size = 40
	cabinet.text = "98.3 FM"
	add_child(cabinet)

func _physics_process(_delta: float) -> void:
	if not is_instance_valid(driver):
		return
	var loc := to_local(driver.global_position)
	var next := Vector2i(roundi(loc.x / STEP), roundi(loc.z / STEP))
	var near := Vector2(loc.x - 4, loc.z + 12).length() < 8
	cabinet.text = "RADIO 98 · [F8] Sintonizar" if near else "98.3 FM"
	if next == center:
		return
	center = next
	for key: Vector2i in tiles.keys():
		if absi(key.x-center.x)>RANGE or absi(key.y-center.y)>RANGE:
			tiles[key].queue_free()
			tiles.erase(key)
	for x in range(center.x-RANGE,center.x+RANGE+1):
		for z in range(center.y-RANGE,center.y+RANGE+1):
			var key := Vector2i(x,z)
			var is_outer := maxi(absi(x),absi(z)) > core
			if port:
				is_outer = Vector2(x,z).length() * STEP > 208.0
			if not tiles.has(key) and is_outer:
				if port and absf(global_position.x + x*STEP)<3200 and absf(global_position.z + z*STEP)<3200:
					continue
				_make_tile(key)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F8 and is_instance_valid(driver):
		if driver.global_position.distance_to(to_global(Vector3(4,1,-12))) < 9:
			abrir_radio()
			get_viewport().set_input_as_handled()

func _make_tile(key: Vector2i) -> void:
	var tile := Node3D.new()
	tile.position = Vector3(key.x*STEP,0,key.y*STEP)
	add_child(tile)
	tiles[key] = tile
	var seed_id := posmod(hash(key),samples.size())
	var block: Dictionary = atlas.get("%d,%d" % [key.x,key.y], samples[seed_id])
	_box(tile,Vector3(0,-0.32,0),Vector3(STEP,0.6,STEP),"road",true)
	_box(tile,Vector3(0,0.05,0),Vector3(25,0.1,25),"grass",false)
	var style: String = {"country":"house","LA":"building","SF":"skyscraper","vegas":"shop"}[block.area]
	_box(tile,Vector3(12,2.25,12),Vector3(0.18,4.5,0.18),"building",false)
	_box(tile,Vector3(12,4.52,12.5),Vector3(0.45,0.16,1.2),"signal",false)
	for offset in [-8,8]:
		_box(tile,Vector3(offset,0.005,15.8),Vector3(4,0.025,0.14),"signal",false)
	for lot: Array in block.lots:
		var height := float(lot[2]) * (1.35 if port else 0.72)
		_box(tile,Vector3(lot[0],height/2,lot[1]),Vector3(6,height,6),style,true)
		_box(tile,Vector3(lot[0],height,lot[1]),Vector3(6.16,0.13,6.16),"signal",false)

func _box(parent: Node3D, at: Vector3, size: Vector3, kind: String, solid: bool) -> void:
	var instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	instance.mesh = mesh
	instance.material_override = materials[kind]
	instance.position = at
	parent.add_child(instance)
	if solid:
		var body := StaticBody3D.new()
		var collider := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		collider.shape = shape
		body.add_child(collider)
		instance.add_child(body)

func abrir_radio() -> void:
	var dir := ProjectSettings.globalize_path("user://arcade98")
	DirAccess.make_dir_recursive_absolute(dir)
	for file in ["Radio98.html","atlas.js","radio.js","gtasa_roof.png"]:
		var target := FileAccess.open(dir.path_join(file), FileAccess.WRITE)
		if target == null:
			return
		target.store_buffer(FileAccess.get_file_as_bytes(BASE + file))
		target.close()
	OS.shell_open(dir.path_join("Radio98.html"))
