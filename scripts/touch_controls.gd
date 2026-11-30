class_name TouchControls
extends CanvasLayer
## Controles tactiles simples: joystick (izq), camara (arrastrar der), DISPARO, ACCION contextual,
## SALTO/FRENO, TURBO y MENU (abre botones extra y los numeros de las tiendas).

const MAIN := [
	{"t": "DISPARO", "k": -1, "p": Vector2(0.88, 0.60), "r": 74.0},
	{"t": "ACCION", "k": -2, "p": Vector2(0.76, 0.80), "r": 58.0},
	{"t": "SALTO", "k": KEY_SPACE, "p": Vector2(0.93, 0.84), "r": 46.0},
	{"t": "TURBO", "k": KEY_SHIFT, "p": Vector2(0.64, 0.88), "r": 40.0},
	{"t": "MENU", "k": -3, "p": Vector2(0.96, 0.08), "r": 34.0},
]
const EXTRA := [
	{"t": "MOCHILA", "k": KEY_I}, {"t": "DIARIO", "k": KEY_J}, {"t": "MASCOTA", "k": KEY_P},
	{"t": "CAOS", "k": KEY_F3}, {"t": "CRASH", "k": KEY_F2}, {"t": "DMT", "k": KEY_F6},
	{"t": "HORA", "k": KEY_T}, {"t": "MAPA", "k": KEY_M}, {"t": "ARMA", "k": -4},
	{"t": "PESCAR", "k": KEY_Z}, {"t": "ROBAR", "k": KEY_R}, {"t": "MINAR", "k": KEY_Q},
	{"t": "TIENDA", "k": KEY_B}, {"t": "CAMARA", "k": KEY_V},
]

var _draw: Control
var _stick_id: int = -1
var _stick_center := Vector2.ZERO
var _stick_pos := Vector2.ZERO
var _look_id: int = -1
var _touch_btn: Dictionary = {}
var _held: Dictionary = {}
var _menu_on: bool = false
var _btns: Array = []
var _t: float = 0.0

func _ready() -> void:
	layer = 40
	_draw = Control.new()
	_draw.set_anchors_preset(Control.PRESET_FULL_RECT)
	_draw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_draw.draw.connect(_on_draw)
	add_child(_draw)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_rebuild()

func _vp() -> Vector2:
	return get_viewport().get_visible_rect().size

func _life_menu() -> String:
	var g = get_parent()
	if g != null and g.get("life") != null:
		return str(g.life.menu_open())
	return ""

func _rebuild() -> void:
	var vp := _vp()
	_btns.clear()
	for b in MAIN:
		_btns.append({"t": b["t"], "k": b["k"], "pos": (b["p"] as Vector2) * vp, "r": b["r"]})
	if _menu_on:
		for i in EXTRA.size():
			var col: int = i % 7
			var row: int = i / 7
			_btns.append({"t": EXTRA[i]["t"], "k": EXTRA[i]["k"], "pos": Vector2(vp.x * (0.12 + 0.105 * col), vp.y * (0.10 + 0.14 * row)), "r": 36.0})
	if _life_menu() != "":
		for n in 8:
			_btns.append({"t": str(n + 1), "k": KEY_1 + n, "pos": Vector2(vp.x * (0.22 + 0.075 * n), vp.y * 0.52), "r": 32.0})
		_btns.append({"t": "X", "k": KEY_ESCAPE, "pos": Vector2(vp.x * 0.84, vp.y * 0.52), "r": 32.0})

func _process(delta: float) -> void:
	_t += delta
	if _t > 0.25:
		_t = 0.0
		_rebuild()
		_draw.queue_redraw()

func _set_key(k: int, down: bool) -> void:
	if k < 0 or bool(_held.get(k, false)) == down:
		return
	_held[k] = down
	var ev := InputEventKey.new()
	ev.physical_keycode = k as Key
	ev.keycode = k as Key
	ev.pressed = down
	Input.parse_input_event(ev)

func _mouse_btn(idx: int, down: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = idx as MouseButton
	ev.pressed = down
	ev.position = _vp() * 0.5
	ev.global_position = ev.position
	Input.parse_input_event(ev)

func _btn_at(pos: Vector2) -> int:
	for i in range(_btns.size() - 1, -1, -1):
		if pos.distance_to(_btns[i]["pos"]) <= float(_btns[i]["r"]) * 1.2:
			return i
	return -1

func _press(bi: int, idx: int) -> void:
	var b: Dictionary = _btns[bi]
	var k: int = int(b["k"])
	var rec: Dictionary = {"b": bi, "k": k}
	if k == -1:
		_mouse_btn(MOUSE_BUTTON_LEFT, true)
	elif k == -2:
		var g = get_parent()
		var ck: int = KEY_E
		if g != null and g.get("life") != null:
			ck = g.life.context_key()
		rec["k"] = ck
		_set_key(ck, true)
	elif k == -3:
		_menu_on = not _menu_on
		_rebuild()
	elif k == -4:
		_mouse_btn(MOUSE_BUTTON_WHEEL_UP, true)
	else:
		_set_key(k, true)
	_touch_btn[idx] = rec

func _release(idx: int) -> void:
	var rec: Dictionary = _touch_btn[idx]
	var k: int = int(rec["k"])
	if k == -1:
		_mouse_btn(MOUSE_BUTTON_LEFT, false)
	elif k >= 0:
		_set_key(k, false)
	_touch_btn.erase(idx)

func _input(ev: InputEvent) -> void:
	var vp := _vp()
	if ev is InputEventScreenTouch:
		var st := ev as InputEventScreenTouch
		if st.pressed:
			var bi: int = _btn_at(st.position)
			if bi >= 0:
				_press(bi, st.index)
			elif st.position.x < vp.x * 0.45 and _stick_id < 0:
				_stick_id = st.index
				_stick_center = st.position
				_stick_pos = st.position
			elif _look_id < 0:
				_look_id = st.index
		else:
			if st.index == _stick_id:
				_stick_id = -1
				_apply_stick(Vector2.ZERO)
			elif st.index == _look_id:
				_look_id = -1
			elif _touch_btn.has(st.index):
				_release(st.index)
		get_viewport().set_input_as_handled()
		_draw.queue_redraw()
	elif ev is InputEventScreenDrag:
		var sd := ev as InputEventScreenDrag
		if sd.index == _stick_id:
			_stick_pos = sd.position
			var d: Vector2 = _stick_pos - _stick_center
			if d.length() > 90.0:
				_stick_pos = _stick_center + d.normalized() * 90.0
			_apply_stick((_stick_pos - _stick_center) / 90.0)
		elif sd.index == _look_id:
			var mm := InputEventMouseMotion.new()
			mm.relative = sd.relative * 1.6
			mm.position = sd.position
			Input.parse_input_event(mm)
		get_viewport().set_input_as_handled()
		_draw.queue_redraw()

func _apply_stick(v: Vector2) -> void:
	_set_key(KEY_W, v.y < -0.3)
	_set_key(KEY_S, v.y > 0.3)
	_set_key(KEY_A, v.x < -0.3)
	_set_key(KEY_D, v.x > 0.3)

func _on_draw() -> void:
	var font := ThemeDB.fallback_font
	if _stick_id >= 0:
		_draw.draw_circle(_stick_center, 90.0, Color(1, 1, 1, 0.12))
		_draw.draw_circle(_stick_pos, 38.0, Color(1.0, 0.3, 0.7, 0.55))
	else:
		var home := Vector2(_vp().x * 0.12, _vp().y * 0.74)
		_draw.draw_circle(home, 80.0, Color(1, 1, 1, 0.07))
		_draw.draw_string(font, home + Vector2(-26, 6), "MOVER", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 1, 1, 0.5))
	var active: Array = []
	for rec in _touch_btn.values():
		active.append(int(rec["b"]))
	for i in _btns.size():
		var b: Dictionary = _btns[i]
		var p: Vector2 = b["pos"]
		var on: bool = active.has(i)
		_draw.draw_circle(p, float(b["r"]), Color(0.9, 0.2, 0.6, 0.6) if on else Color(0.1, 0.05, 0.2, 0.5))
		_draw.draw_arc(p, float(b["r"]), 0.0, TAU, 28, Color(0.0, 0.9, 1.0, 0.85), 2.0)
		var s: String = b["t"]
		var w: float = font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		_draw.draw_string(font, p + Vector2(-w * 0.5, 5), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)
