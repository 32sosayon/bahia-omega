class_name Interiors
extends Node3D
## Interiores caminables para tiendas 24/7, banco y Ammu-Nation. [T] junto al local = ENTRAR / SALIR.
## Dentro: mantener [R] cerca del dependiente = atracar (misma recompensa y búsqueda que fuera).
## El cuarto se construye lejos del mapa (y = 900) con colisión propia y se destruye al salir.

const BASE := Vector3(0.0, 900.0, 0.0)
const ROOM := Vector3(12.0, 4.0, 10.0)   # ancho, alto, fondo

var game: Node = null
var life: Node = null
var inside: bool = false
var room: Node3D = null
var _marker: Dictionary = {}
var _return_pos := Vector3.ZERO
var _clerk: Node3D = null
var _clerk_base := Vector3.ZERO
var _hold: float = 0.0
var _label: Label = null
var _bar: ProgressBar = null
var _t: float = 0.0
var _scared: bool = false

func setup(p_game: Node, p_life: Node) -> void:
	game = p_game
	life = p_life
	var layer := CanvasLayer.new()
	layer.layer = 40
	add_child(layer)
	_label = Label.new()
	_label.position = Vector2(0, 130)
	_label.size = Vector2(1280, 40)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 22)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 8)
	layer.add_child(_label)
	_bar = ProgressBar.new()
	_bar.position = Vector2(540, 180)
	_bar.size = Vector2(200, 14)
	_bar.show_percentage = false
	_bar.visible = false
	layer.add_child(_bar)

func _unhandled_input(ev: InputEvent) -> void:
	if not (ev is InputEventKey) or not ev.pressed or ev.echo:
		return
	if (ev as InputEventKey).physical_keycode != KEY_T:
		return
	if inside:
		if game.player.global_position.distance_to(BASE + Vector3(0, 0, ROOM.z * 0.5 - 1.0)) < 3.5:
			leave()
		else:
			game.toast("La salida está junto a la puerta (zona azul)")
	elif game.player.car == null and not game.player.dead:
		var m: Dictionary = life._nearest_marker(6.5)
		if not m.is_empty() and str(m["type"]) in ["store", "bank", "gun"]:
			enter(m)

# ---------------------------------------------------------------- construir
func _box(parent: Node3D, size: Vector3, pos: Vector3, col: Color, emit: float = 0.0, solid: bool = false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.7
	if emit > 0.0:
		mat.emission_enabled = true
		mat.emission = col
		mat.emission_energy_multiplier = emit
	bm.material = mat
	mi.mesh = bm
	mi.position = pos
	parent.add_child(mi)
	if solid:
		var sb := StaticBody3D.new()
		sb.collision_layer = 1
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		cs.shape = bs
		sb.add_child(cs)
		sb.position = pos
		parent.add_child(sb)
	return mi

func _build(kind: String, col: Color) -> void:
	room = Node3D.new()
	room.position = BASE
	add_child(room)
	var w := ROOM.x
	var h := ROOM.y
	var d := ROOM.z
	var wall := col.darkened(0.55)
	# suelo (ajedrez neón), techo, 4 paredes
	_box(room, Vector3(w, 0.4, d), Vector3(0, -0.2, 0), Color(0.08, 0.08, 0.12), 0.0, true)
	for ix in 6:
		for iz in 5:
			if (ix + iz) % 2 == 0:
				_box(room, Vector3(w / 6.0 - 0.04, 0.02, d / 5.0 - 0.04), Vector3(-w * 0.5 + w / 12.0 + ix * w / 6.0, 0.01, -d * 0.5 + d / 10.0 + iz * d / 5.0), col.darkened(0.7), 0.4)
	_box(room, Vector3(w, 0.3, d), Vector3(0, h + 0.15, 0), Color(0.12, 0.12, 0.16), 0.0, true)
	_box(room, Vector3(w, h, 0.3), Vector3(0, h * 0.5, -d * 0.5), wall, 0.0, true)
	_box(room, Vector3(w, h, 0.3), Vector3(0, h * 0.5, d * 0.5), wall, 0.0, true)
	_box(room, Vector3(0.3, h, d), Vector3(-w * 0.5, h * 0.5, 0), wall, 0.0, true)
	_box(room, Vector3(0.3, h, d), Vector3(w * 0.5, h * 0.5, 0), wall, 0.0, true)
	# rótulo de neón en la pared del fondo
	_box(room, Vector3(w * 0.6, 0.18, 0.1), Vector3(0, h - 0.55, -d * 0.5 + 0.2), col, 3.0)
	# salida (puerta azul brillante) junto a la pared de entrada
	_box(room, Vector3(2.0, 2.4, 0.12), Vector3(0, 1.2, d * 0.5 - 0.2), Color(0.2, 0.6, 1.0), 1.6)
	var lbl := Label3D.new()
	lbl.text = "SALIDA  [T]"
	lbl.font_size = 48
	lbl.pixel_size = 0.01
	lbl.modulate = Color(0.5, 0.85, 1.0)
	lbl.position = Vector3(0, 2.8, d * 0.5 - 0.3)
	lbl.rotation.y = PI
	room.add_child(lbl)
	# luces
	for lx in [-3.5, 0.0, 3.5]:
		var lt := OmniLight3D.new()
		lt.position = Vector3(lx, h - 0.4, 0)
		lt.light_color = Color(1.0, 0.92, 0.85) if kind != "gun" else Color(1.0, 0.7, 0.45)
		lt.light_energy = 1.6
		lt.omni_range = 9.0
		room.add_child(lt)
	# mostrador y dependiente
	_box(room, Vector3(5.0, 1.05, 1.0), Vector3(0, 0.525, -2.0), Color(0.45, 0.3, 0.2), 0.0, true)
	_box(room, Vector3(0.5, 0.35, 0.4), Vector3(1.5, 1.2, -2.0), Color(0.2, 0.9, 0.5), 1.4)   # caja registradora
	_clerk = life._make_figure(Color(0.9, 0.72, 0.58), col)
	_clerk.position = Vector3(0, 0, -3.1)
	_clerk.rotation.y = 0.0
	room.add_child(_clerk)
	_clerk_base = _clerk.position
	match kind:
		"store":
			for sx in [-4.4, 4.4]:
				for row in 3:
					_box(room, Vector3(0.7, 0.08, 6.0), Vector3(sx, 0.5 + row * 0.7, 0.5), Color(0.7, 0.7, 0.75), 0.0, row == 0)
					for k in 9:
						_box(room, Vector3(0.4, 0.4, 0.4), Vector3(sx, 0.76 + row * 0.7, -2.2 + k * 0.62), [Color(1, 0.3, 0.4), Color(0.3, 0.8, 1), Color(1, 0.85, 0.2), Color(0.5, 1, 0.5)][(k + row) % 4], 0.3)
			_box(room, Vector3(1.6, 2.0, 0.7), Vector3(-2.6, 1.0, -4.5), Color(0.8, 0.9, 1.0), 0.8, true)   # nevera
		"bank":
			_box(room, Vector3(3.2, 3.0, 0.5), Vector3(3.2, 1.5, -4.5), Color(0.55, 0.58, 0.62), 0.0, true)   # caja fuerte
			_box(room, Vector3(0.9, 0.9, 0.1), Vector3(3.2, 1.5, -4.2), Color(1.0, 0.85, 0.2), 1.2)
			for i in 5:
				_box(room, Vector3(0.7, 0.35, 0.45), Vector3(-4.5 + i * 0.5, 0.2 + (i % 2) * 0.35, -4.4), Color(0.2, 0.7, 0.35), 0.4)   # fajos
			for sx in [-3.5, 3.5]:
				_box(room, Vector3(1.2, 0.9, 0.5), Vector3(sx, 0.45, 2.0), Color(0.3, 0.25, 0.2), 0.0, true)   # bancos
		"gun":
			for i in 7:
				_box(room, Vector3(1.0, 0.12, 0.1), Vector3(-5.5 + 0.0, 1.0 + (i % 3) * 0.7, -3.0 + i * 1.0), Color(0.15, 0.15, 0.17), 0.0)
				_box(room, Vector3(0.9, 0.1, 0.18), Vector3(-5.4, 1.12 + (i % 3) * 0.7, -3.0 + i * 1.0), Color(1.0, 0.45, 0.1), 0.8)
			_box(room, Vector3(0.12, 2.4, 9.0), Vector3(-5.8, 1.4, 0.0), Color(0.12, 0.12, 0.14), 0.0)

# ---------------------------------------------------------------- entrar / salir
func enter(m: Dictionary) -> void:
	if inside:
		return
	_marker = m
	_return_pos = game.player.global_position
	var cols := {"store": Color(0.0, 1.0, 0.55), "bank": Color(1.0, 0.85, 0.2), "gun": Color(1.0, 0.45, 0.1)}
	_build(str(m["type"]), cols.get(str(m["type"]), Color(0.0, 1.0, 0.55)))
	inside = true
	_hold = 0.0
	_scared = float(m["cool"]) > 0.0
	game.player.global_position = BASE + Vector3(0, 0.6, ROOM.z * 0.5 - 2.2)
	game.player.velocity = Vector3.ZERO
	game.player.yaw = 0.0
	var greet: String = "El dependiente te mira con miedo..." if _scared else ("«Bienvenido, ¿qué te pongo?»" if m["type"] != "bank" else "«Buenos días. ¿En qué puedo ayudarle?»")
	game.toast(greet)

func leave() -> void:
	if not inside:
		return
	inside = false
	_hold = 0.0
	_bar.visible = false
	game.player.global_position = _return_pos + Vector3(0, 0.4, 0)
	game.player.velocity = Vector3.ZERO
	if room != null:
		room.queue_free()
		room = null
	_clerk = null
	_label.text = ""

func _process(delta: float) -> void:
	_t += delta
	if game == null or life == null or game.player == null:
		return
	if not inside:
		# aviso al acercarse a un local
		var m: Dictionary = life._nearest_marker(6.5)
		if not m.is_empty() and str(m["type"]) in ["store", "bank", "gun"] and game.player.car == null:
			_label.text = "[T] ENTRAR al local"
		else:
			_label.text = ""
		return
	# la pared invisible protege contra caídas: si algo falla, vuelve
	if game.player.global_position.y < BASE.y - 20.0:
		leave()
		return
	var pl: Node3D = game.player
	var clerk_d: float = INF
	if _clerk != null:
		clerk_d = pl.global_position.distance_to(_clerk.global_position)
		# el dependiente mira al jugador; si hay amenaza se pone nervioso
		var dir: Vector3 = pl.global_position - _clerk.global_position
		_clerk.rotation.y = lerp_angle(_clerk.rotation.y, atan2(dir.x, dir.z), minf(1.0, delta * 4.0))
		if _scared or _hold > 0.0:
			_clerk.position = _clerk_base + Vector3(sin(_t * 30.0) * 0.015, 0, 0)
	var can_rob: bool = str(_marker["type"]) in ["store", "bank"]
	var robbing: bool = can_rob and clerk_d < 3.8 and Input.is_physical_key_pressed(KEY_R)
	if robbing:
		if float(_marker["cool"]) > 0.0:
			_label.text = "No tiene nada: ya lo atracaron (%d s)" % int(_marker["cool"])
			_bar.visible = false
			return
		if pl.slot == 8:
			_label.text = "Necesitas un arma en mano para amenazar"
			return
		var need: float = 8.0 if _marker["type"] == "bank" else 3.5   # dentro es más rápido que fuera
		if _hold <= 0.0:
			game.add_heat(40.0 if _marker["type"] == "store" else 110.0)
			game.toast("¡MANOS ARRIBA! No te muevas... mantén [R]")
			game.play_sfx("horn", -10.0, 1.5)
		_hold += delta
		_bar.visible = true
		_bar.value = _hold / need
		if _hold >= need:
			life._finish_robbery(_marker)
			_hold = 0.0
			_bar.visible = false
			_scared = true
	else:
		_hold = 0.0
		_bar.visible = false
		if can_rob:
			_label.text = "Acércate al mostrador y mantén [R] para atracar   |   [T] cerca de la puerta: salir"
		elif str(_marker["type"]) == "gun":
			_label.text = "[B] comprar armas   |   [T] cerca de la puerta: salir"
