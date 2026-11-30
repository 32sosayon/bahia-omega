class_name TouchControls
extends CanvasLayer
## Controles tactiles: joystick izquierdo (WASD), arrastre derecho (camara), botones de accion.

const BUTTONS := [
	{"t": "DISPARO", "k": -1, "p": Vector2(0.86, 0.62), "r": 70.0},
	{"t": "SALTO", "k": KEY_SPACE, "p": Vector2(0.74, 0.80), "r": 52.0},
	{"t": "COCHE", "k": KEY_E, "p": Vector2(0.93, 0.80), "r": 52.0},
	{"t": "CORRER", "k": KEY_SHIFT, "p": Vector2(0.62, 0.86), "r": 42.0},
	{"t": "TIENDA", "k": KEY_B, "p": Vector2(0.50, 0.12), "r": 36.0},
	{"t": "ATRACAR", "k": KEY_R, "p": Vector2(0.58, 0.12), "r": 36.0},
	{"t": "MINAR", "k": KEY_Q, "p": Vector2(0.66, 0.12), "r": 36.0},
	{"t": "PESCAR", "k": KEY_Z, "p": Vector2(0.74, 0.12), "r": 36.0},
	{"t": "MOCHILA", "k": KEY_I, "p": Vector2(0.82, 0.12), "r": 36.0},
	{"t": "DIARIO", "k": KEY_J, "p": Vector2(0.90, 0.12), "r": 36.0},
	{"t": "PET", "k": KEY_P, "p": Vector2(0.96, 0.30), "r": 32.0},
	{"t": "ARMA+", "k": KEY_PAGEUP, "p": Vector2(0.96, 0.42), "r": 32.0},
	{"t": "HORA", "k": KEY_T, "p": Vector2(0.50, 0.26), "r": 30.0},
	{"t": "MAPA", "k": KEY_M, "p": Vector2(0.58, 0.26), "r": 30.0},
]

var _draw: Control
var _stick_id: int = -1
var _stick_center := Vector2.ZERO
var _stick_pos := Vector2.ZERO
var _look_id: int = -1
var _btn_touch: Dictionary = {}
var _held: Dictionary = {}

func _ready() -> void:
	layer = 40
	_draw = Control.new()
	_draw.set_anchors_preset(Control.PRESET_FULL_RECT)
	_draw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_draw.draw.connect(_on_draw)
	add_child(_draw)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _vp() -> Vector2:
	return get_viewport().get_visible_rect().size

func _btn_pos(b: Dictionary) -> Vector2:
	return (b["p"] as Vector2) * _vp()

func _set_key(k: int, down: bool) -> void:
	if k < 0 or bool(_held.get(k, false)) == down:
		return
	_held[k] = down
	var ev := InputEventKey.new()
	ev.physical_keycode = k as Key
	ev.keycode = k as Key
	ev.pressed = down
	Input.parse_input_event(ev)

func _fire(down: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = down
	ev.position = _vp() * 0.5
	ev.global_position = ev.position
	Input.parse_input_event(ev)

func _btn_at(pos: Vector2) -> int:
	for i in BUTTONS.size():
		if pos.distance_to(_btn_pos(BUTTONS[i])) <= float(BUTTONS[i]["r"]) * 1.15:
			return i
	return -1

func _input(ev: InputEvent) -> void:
	var vp := _vp()
	if ev is InputEventScreenTouch:
		var st := ev as InputEventScreenTouch
		if st.pressed:
			var bi: int = _btn_at(st.position)
			if bi >= 0:
				_btn_touch[st.index] = bi
				var b: Dictionary = BUTTONS[bi]
				if int(b["k"]) < 0:
					_fire(true)
				elif int(b["k"]) == KEY_PAGEUP:
					var w := InputEventMouseButton.new()
					w.button_index = MOUSE_BUTTON_WHEEL_UP
					w.pressed = true
					Input.parse_input_event(w)
				else:
					_set_key(int(b["k"]), true)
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
			elif _btn_touch.has(st.index):
				var b2: Dictionary = BUTTONS[int(_btn_touch[st.index])]
				if int(b2["k"]) < 0:
					_fire(false)
				else:
					_set_key(int(b2["k"]), false)
				_btn_touch.erase(st.index)
		get_viewport().set_input_as_handled()
		_draw.queue_redraw()
	elif ev is InputEventScreenDrag:
		var sd := ev as InputEventScreenDrag
		if sd.index == _stick_id:
			_stick_pos = sd.position
			var d: Vector2 = (_stick_pos - _stick_center)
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
	for i in BUTTONS.size():
		var b: Dictionary = BUTTONS[i]
		var p: Vector2 = _btn_pos(b)
		var on: bool = _btn_touch.values().has(i)
		_draw.draw_circle(p, float(b["r"]), Color(0.9, 0.2, 0.6, 0.55) if on else Color(0.1, 0.05, 0.2, 0.45))
		_draw.draw_arc(p, float(b["r"]), 0.0, TAU, 28, Color(0.0, 0.9, 1.0, 0.8), 2.0)
		var s: String = b["t"]
		var w: float = font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		_draw.draw_string(font, p + Vector2(-w * 0.5, 5), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)
