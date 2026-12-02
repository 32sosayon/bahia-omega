class_name TouchControls
extends CanvasLayer
## Controles tactiles v2 (kit comun). Joystick flotante ANALOGICO (zona muerta + curva, la base sigue al pulgar),
## camara por arrastre con aceleracion, esquema distinto A PIE / EN VEHICULO (volante + pedales),
## boton ACCION contextual, menu en rejilla, zurdo, opacidad/tamano/sensibilidad ajustables, haptica,
## zona segura y liberacion de todo al perder el foco.
## Escribe en TouchState (analogico) e inyecta teclas/raton solo para acciones discretas (compatibilidad).

const BASE_H := 720.0
const STICK_R := 92.0
const DEAD := 0.12
const CFG_PATH := "user://touch.cfg"

# Botones: dx/dy desde la esquina inferior derecha en espacio 720p; r = radio.
const FOOT_BTNS := [
	{"id": "fire", "dx": 150.0, "dy": 165.0, "r": 72.0},
	{"id": "jump", "dx": 292.0, "dy": 80.0, "r": 46.0},
	{"id": "aim", "dx": 302.0, "dy": 232.0, "r": 40.0},
	{"id": "act", "dx": 140.0, "dy": 335.0, "r": 50.0},
	{"id": "weapon", "dx": 48.0, "dy": 470.0, "r": 32.0},
	{"id": "menu", "dx": 48.0, "dy": 548.0, "r": 32.0},
]
const CAR_BTNS := [
	{"id": "gas", "dx": 150.0, "dy": 170.0, "r": 78.0},
	{"id": "brake", "dx": 305.0, "dy": 105.0, "r": 56.0},
	{"id": "hand", "dx": 310.0, "dy": 262.0, "r": 42.0},
	{"id": "nitro", "dx": 150.0, "dy": 335.0, "r": 46.0},
	{"id": "act", "dx": 48.0, "dy": 400.0, "r": 36.0},
	{"id": "cam", "dx": 48.0, "dy": 474.0, "r": 32.0},
	{"id": "menu", "dx": 48.0, "dy": 548.0, "r": 32.0},
]
# k >= 0: tecla a pulsar; k < 0: accion interna.
const MENU_ITEMS := [
	{"t": "MOCHILA", "k": KEY_I}, {"t": "DIARIO", "k": KEY_J}, {"t": "MASCOTA", "k": KEY_P}, {"t": "MAPA", "k": KEY_M},
	{"t": "CAMARA", "k": KEY_V}, {"t": "HORA", "k": KEY_T}, {"t": "HUD", "k": KEY_F9}, {"t": "VIDEO", "k": KEY_F10}, {"t": "FPS", "k": KEY_F11},
	{"t": "CAOS", "k": KEY_F3}, {"t": "CRASH", "k": KEY_F2}, {"t": "PORTAL", "k": KEY_F6}, {"t": "DRAGÓN", "k": KEY_F4}, {"t": "ESPECTRO", "k": KEY_F12}, {"t": "ZURDO", "k": -10},
	{"t": "SENS -", "k": -11}, {"t": "SENS +", "k": -12}, {"t": "OPACIDAD", "k": -13}, {"t": "TAMANO", "k": -14},
]

var _canvas: Control
var _vp := Vector2(1280.0, 720.0)
var _ps: float = 1.0                  # escala de posiciones (alto / 720)
var _s: float = 1.0                   # escala de tamanos (ps * size_mul)
var _btns: Array = []                 # [{id, pos, r}]
var _fingers: Dictionary = {}         # indice de dedo -> {kind, id}
var _stick_idx: int = -1
var _stick_c := Vector2.ZERO
var _stick_p := Vector2.ZERO
var _look_idx: int = -1
var _held_keys: Dictionary = {}
var _held_btn: Dictionary = {}
var _held_mouse: Dictionary = {}
var _aim_on: bool = false
var _menu_open: bool = false
var _shop_open: bool = false
var _veh: bool = false
var _act_key: int = KEY_E
var _act_label: String = "ENTRAR"
var _ctx_t: float = 0.0
var _redraw_t: float = 0.0
var _inset_l: float = 0.0
var _inset_r: float = 0.0
var _inset_b: float = 0.0

var mirror: bool = false              # modo zurdo
var alpha: float = 0.45               # opacidad en reposo
var size_mul: float = 1.0             # tamano de los botones
var sens: float = 1.0                 # sensibilidad de camara

func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_canvas = Control.new()
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_on_draw)
	add_child(_canvas)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	TouchState.active = true
	_load_cfg()
	_update_insets()
	_layout()

func _exit_tree() -> void:
	_release_all()
	TouchState.active = false

# ------------------------------------------------------------------ ajustes
func _load_cfg() -> void:
	var cf := ConfigFile.new()
	if cf.load(CFG_PATH) != OK:
		return
	mirror = bool(cf.get_value("touch", "mirror", false))
	alpha = clampf(float(cf.get_value("touch", "alpha", 0.45)), 0.2, 0.9)
	size_mul = clampf(float(cf.get_value("touch", "size", 1.0)), 0.8, 1.3)
	sens = clampf(float(cf.get_value("touch", "sens", 1.0)), 0.4, 2.5)
	TouchState.look_scale = sens

func _save_cfg() -> void:
	var cf := ConfigFile.new()
	cf.set_value("touch", "mirror", mirror)
	cf.set_value("touch", "alpha", alpha)
	cf.set_value("touch", "size", size_mul)
	cf.set_value("touch", "sens", sens)
	cf.save(CFG_PATH)

func _toast(t: String) -> void:
	var g := get_parent()
	if g != null and g.has_method("toast"):
		g.toast(t)

# ------------------------------------------------------------------ layout
func _update_insets() -> void:
	_inset_l = 0.0
	_inset_r = 0.0
	_inset_b = 0.0
	if not OS.has_feature("android"):
		return
	var win := DisplayServer.window_get_size()
	var safe: Rect2i = DisplayServer.get_display_safe_area()
	if win.x <= 0 or win.y <= 0 or safe.size.x <= 0:
		return
	var k := _vp.x / float(win.x)
	_inset_l = clampf(float(safe.position.x) * k, 0.0, 90.0)
	_inset_r = clampf(float(win.x - safe.end.x) * k, 0.0, 90.0)
	_inset_b = clampf(float(win.y - safe.end.y) * k, 0.0, 60.0)

func _layout() -> void:
	_vp = get_viewport().get_visible_rect().size
	_ps = _vp.y / BASE_H
	_s = _ps * size_mul
	_btns.clear()
	var list: Array = CAR_BTNS if _veh else FOOT_BTNS
	for b in list:
		var x: float = _vp.x - _inset_r - float(b["dx"]) * _ps
		var y: float = _vp.y - _inset_b - float(b["dy"]) * _ps
		if mirror:
			x = _vp.x - x
		_btns.append({"id": str(b["id"]), "pos": Vector2(x, y), "r": float(b["r"]) * _s})
	if _shop_open:
		for n in 8:
			_btns.append({"id": "n%d" % (n + 1), "pos": Vector2(_vp.x * (0.22 + 0.075 * n), _vp.y * 0.52), "r": 34.0 * _s})
		_btns.append({"id": "nx", "pos": Vector2(_vp.x * 0.84, _vp.y * 0.52), "r": 34.0 * _s})

func _menu_cell(i: int) -> Rect2:
	var cols := 4
	var rows := (MENU_ITEMS.size() + cols - 1) / cols
	var cw: float = 158.0 * _ps
	var ch: float = 66.0 * _ps
	var gap: float = 10.0 * _ps
	var total := Vector2(cols * cw + (cols - 1) * gap, rows * ch + (rows - 1) * gap)
	var origin: Vector2 = (_vp - total) * 0.5
	var c: int = i % cols
	var r: int = i / cols
	return Rect2(origin + Vector2(c * (cw + gap), r * (ch + gap)), Vector2(cw, ch))

# ------------------------------------------------------------------ estado del juego
func _game_player() -> Node:
	var g := get_parent()
	if g != null and g.get("player") != null:
		return g.get("player")
	return null

func _player_in_vehicle() -> bool:
	var pl := _game_player()
	return pl != null and pl.get("car") != null

func _life() -> Object:
	var g := get_parent()
	if g != null and g.get("life") != null:
		return g.get("life")
	return null

func _life_menu() -> String:
	var l := _life()
	if l != null and l.has_method("menu_open"):
		return str(l.menu_open())
	return ""

func _context_key() -> int:
	if _veh:
		return KEY_E
	var l := _life()
	if l != null and l.has_method("context_key"):
		return int(l.context_key())
	return KEY_E

func _label_for_key(k: int) -> String:
	if _veh:
		return "SALIR"
	match k:
		KEY_B:
			return "TIENDA"
		KEY_R:
			return "ROBAR"
		KEY_Z:
			return "PESCAR"
		KEY_Q:
			return "MINAR"
	return "ENTRAR"

func _process(delta: float) -> void:
	var veh := _player_in_vehicle()
	var shop: bool = _life_menu() != ""
	var changed: bool = false
	if veh != _veh:
		_veh = veh
		TouchState.in_vehicle = veh
		_release_all()
		changed = true
	if shop != _shop_open:
		_shop_open = shop
		changed = true
	if get_viewport().get_visible_rect().size != _vp:
		_update_insets()
		changed = true
	if changed:
		_layout()
	_ctx_t -= delta
	if _ctx_t <= 0.0:
		_ctx_t = 0.15
		var k := _context_key()
		var lbl := _label_for_key(k)
		if lbl != _act_label:
			_act_label = lbl
			_redraw_t = 0.0
	_redraw_t -= delta
	if _redraw_t <= 0.0 or not _fingers.is_empty() or changed:
		_redraw_t = 0.12
		_canvas.queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_release_all()

# ------------------------------------------------------------------ inyeccion de entrada
func _haptic(ms: int) -> void:
	if OS.has_feature("android") or OS.has_feature("ios"):
		Input.vibrate_handheld(ms)

func _key(k: int, down: bool) -> void:
	if k < 0 or bool(_held_keys.get(k, false)) == down:
		return
	_held_keys[k] = down
	var ev := InputEventKey.new()
	ev.physical_keycode = k as Key
	ev.keycode = k as Key
	ev.pressed = down
	Input.parse_input_event(ev)

func _tap(k: int) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = k as Key
	ev.keycode = k as Key
	ev.pressed = true
	Input.parse_input_event(ev)
	var ev2 := InputEventKey.new()
	ev2.physical_keycode = k as Key
	ev2.keycode = k as Key
	ev2.pressed = false
	Input.parse_input_event(ev2)

func _mouse(btn: int, down: bool) -> void:
	if bool(_held_mouse.get(btn, false)) == down and btn <= MOUSE_BUTTON_RIGHT:
		return
	_held_mouse[btn] = down
	var ev := InputEventMouseButton.new()
	ev.button_index = btn as MouseButton
	ev.pressed = down
	ev.position = _vp * 0.5
	ev.global_position = ev.position
	Input.parse_input_event(ev)

func _wheel(btn: int) -> void:
	_mouse(btn, true)
	_mouse(btn, false)

func _release_all() -> void:
	for k in _held_keys.keys():
		if bool(_held_keys[k]):
			var ev := InputEventKey.new()
			ev.physical_keycode = int(k) as Key
			ev.keycode = int(k) as Key
			ev.pressed = false
			Input.parse_input_event(ev)
	_held_keys.clear()
	for b in _held_mouse.keys():
		if bool(_held_mouse[b]) and int(b) <= MOUSE_BUTTON_RIGHT:
			var mv := InputEventMouseButton.new()
			mv.button_index = int(b) as MouseButton
			mv.pressed = false
			mv.position = _vp * 0.5
			Input.parse_input_event(mv)
	_held_mouse.clear()
	_held_btn.clear()
	_fingers.clear()
	_stick_idx = -1
	_look_idx = -1
	_aim_on = false
	TouchState.clear()

# ------------------------------------------------------------------ toques
func _input(ev: InputEvent) -> void:
	if ev is InputEventScreenTouch:
		var t := ev as InputEventScreenTouch
		if t.pressed:
			_touch_down(t.index, t.position)
		else:
			_touch_up(t.index)
		get_viewport().set_input_as_handled()
	elif ev is InputEventScreenDrag:
		var d := ev as InputEventScreenDrag
		_touch_move(d.index, d.position, d.relative)
		get_viewport().set_input_as_handled()

func _btn_at(pos: Vector2) -> String:
	for i in range(_btns.size() - 1, -1, -1):
		var b: Dictionary = _btns[i]
		if pos.distance_to(b["pos"]) <= float(b["r"]) * 1.18:
			return str(b["id"])
	return ""

func _stick_zone(pos: Vector2) -> bool:
	if mirror:
		return pos.x > _vp.x * 0.55
	return pos.x < _vp.x * 0.45

func _touch_down(idx: int, pos: Vector2) -> void:
	if _menu_open:
		for i in MENU_ITEMS.size():
			if _menu_cell(i).has_point(pos):
				_menu_press(i)
				return
		_menu_open = false
		return
	var id := _btn_at(pos)
	if id != "":
		_press_btn(idx, id)
		return
	if _stick_zone(pos) and _stick_idx < 0 and pos.y > _vp.y * 0.18:
		_stick_idx = idx
		var minx: float = STICK_R * _s * 0.9
		_stick_c = Vector2(clampf(pos.x, minx, _vp.x - minx), clampf(pos.y, _vp.y * 0.30, _vp.y - minx))
		_stick_p = pos
		_fingers[idx] = {"kind": "stick"}
		_apply_stick(Vector2.ZERO)
	elif _look_idx < 0 and not _stick_zone(pos):
		_look_idx = idx
		_fingers[idx] = {"kind": "look"}

func _touch_up(idx: int) -> void:
	if not _fingers.has(idx):
		return
	var f: Dictionary = _fingers[idx]
	_fingers.erase(idx)
	match str(f["kind"]):
		"stick":
			_stick_idx = -1
			_apply_stick(Vector2.ZERO)
		"look":
			_look_idx = -1
		"btn":
			_release_btn(str(f["id"]))

func _touch_move(idx: int, pos: Vector2, rel: Vector2) -> void:
	if not _fingers.has(idx):
		return
	var f: Dictionary = _fingers[idx]
	match str(f["kind"]):
		"stick":
			_stick_p = pos
			var d: Vector2 = _stick_p - _stick_c
			var lim: float = STICK_R * _s * 1.35
			if d.length() > lim:
				_stick_c += d.normalized() * (d.length() - lim)   # la base sigue al pulgar
				d = _stick_p - _stick_c
			_apply_stick(d)
		"look":
			_add_look(rel)
		"btn":
			if str(f["id"]) == "fire":
				_add_look(rel)   # disparar y apuntar con el mismo pulgar

func _add_look(rel: Vector2) -> void:
	var sp: float = rel.length()
	var gain: float = 1.0 + clampf((sp - 4.0) / 28.0, 0.0, 1.0) * 0.85   # gestos rapidos giran mas
	TouchState.look += rel * gain * sens

func _apply_stick(d: Vector2) -> void:
	var r: float = STICK_R * _s
	var raw := d / r
	var ln: float = minf(raw.length(), 1.0)
	if _veh:
		var sx: float = clampf(raw.x, -1.0, 1.0)
		var a: float = absf(sx)
		TouchState.steer = 0.0 if a < 0.06 else signf(sx) * pow((a - 0.06) / 0.94, 1.25)
		TouchState.move = Vector2.ZERO
		TouchState.sprint = false
	else:
		var m: float = 0.0 if ln < DEAD else pow((ln - DEAD) / (1.0 - DEAD), 1.35)
		var dir: Vector2 = raw.normalized() if raw.length() > 0.001 else Vector2.ZERO
		TouchState.move = Vector2(dir.x, -dir.y) * m
		TouchState.sprint = ln > 0.96
		_key(KEY_SHIFT, TouchState.sprint)
		TouchState.steer = 0.0

func _press_btn(idx: int, id: String) -> void:
	_fingers[idx] = {"kind": "btn", "id": id}
	_held_btn[id] = true
	match id:
		"fire":
			TouchState.fire = true
			_mouse(MOUSE_BUTTON_LEFT, true)
			_haptic(8)
		"aim":
			_aim_on = not _aim_on
			TouchState.aim = _aim_on
			_mouse(MOUSE_BUTTON_RIGHT, _aim_on)
			_haptic(10)
		"jump":
			_key(KEY_SPACE, true)
			_haptic(10)
		"hand":
			TouchState.handbrake = true
			_key(KEY_SPACE, true)
			_haptic(10)
		"nitro":
			TouchState.nitro = true
			_key(KEY_SHIFT, true)
			_haptic(12)
		"gas", "brake":
			_update_pedals()
			_haptic(6)
		"act":
			_act_key = _context_key()
			_key(_act_key, true)
			_haptic(14)
		"weapon":
			_wheel(MOUSE_BUTTON_WHEEL_DOWN)
			_haptic(8)
		"cam":
			_tap(KEY_V)
		"menu":
			_menu_open = not _menu_open
			_haptic(8)
		"nx":
			_tap(KEY_ESCAPE)
		_:
			if id.length() == 2 and id.begins_with("n"):
				_tap(KEY_1 + int(id.substr(1)) - 1)
	_canvas.queue_redraw()

func _release_btn(id: String) -> void:
	_held_btn.erase(id)
	match id:
		"fire":
			TouchState.fire = false
			_mouse(MOUSE_BUTTON_LEFT, false)
		"jump":
			_key(KEY_SPACE, false)
		"hand":
			TouchState.handbrake = false
			_key(KEY_SPACE, false)
		"nitro":
			TouchState.nitro = false
			_key(KEY_SHIFT, false)
		"gas", "brake":
			_update_pedals()
		"act":
			_key(_act_key, false)
	_canvas.queue_redraw()

func _update_pedals() -> void:
	TouchState.throttle = (1.0 if bool(_held_btn.get("gas", false)) else 0.0) - (1.0 if bool(_held_btn.get("brake", false)) else 0.0)

func _menu_press(i: int) -> void:
	var k: int = int(MENU_ITEMS[i]["k"])
	_haptic(8)
	match k:
		-10:
			mirror = not mirror
			_toast("Modo zurdo: " + ("SI" if mirror else "NO"))
			_save_cfg()
			_layout()
		-11:
			sens = clampf(sens - 0.15, 0.4, 2.5)
			TouchState.look_scale = sens
			_toast("Sensibilidad de camara: %d%%" % int(sens * 100.0))
			_save_cfg()
		-12:
			sens = clampf(sens + 0.15, 0.4, 2.5)
			TouchState.look_scale = sens
			_toast("Sensibilidad de camara: %d%%" % int(sens * 100.0))
			_save_cfg()
		-13:
			alpha = 0.3 if alpha > 0.7 else (alpha + 0.15 if alpha < 0.7 else 0.9)
			if alpha > 0.9:
				alpha = 0.3
			_toast("Opacidad de botones: %d%%" % int(alpha * 100.0))
			_save_cfg()
		-14:
			size_mul = 0.85 if size_mul >= 1.2 else (size_mul + 0.15)
			_toast("Tamano de botones: %d%%" % int(size_mul * 100.0))
			_save_cfg()
			_layout()
		_:
			_tap(k)
			_menu_open = false
	_canvas.queue_redraw()

# ------------------------------------------------------------------ dibujo
func _on_draw() -> void:
	var font := ThemeDB.fallback_font
	var fsz: int = int(round(14.0 * _s))
	var idle_col := Color(0.04, 0.03, 0.12, alpha)
	var ring := Color(0.0, 0.9, 1.0, minf(1.0, alpha + 0.4))
	# zona del joystick / volante
	var home := Vector2(_vp.x * (0.86 if mirror else 0.14), _vp.y * 0.72)
	if _stick_idx >= 0:
		var r: float = STICK_R * _s
		_canvas.draw_circle(_stick_c, r, Color(1, 1, 1, 0.10))
		_canvas.draw_arc(_stick_c, r, 0.0, TAU, 40, Color(1, 1, 1, 0.35), 2.0)
		var kp: Vector2 = _stick_p - _stick_c
		if kp.length() > r:
			kp = kp.normalized() * r
		if _veh:
			_draw_wheel(_stick_c + Vector2(kp.x, 0.0), 40.0 * _s, TouchState.steer * 1.4)
		else:
			var hot: bool = TouchState.sprint
			_canvas.draw_circle(_stick_c + kp, 38.0 * _s, Color(1.0, 0.3, 0.7, 0.75) if hot else Color(0.2, 0.9, 1.0, 0.6))
			_canvas.draw_arc(_stick_c + kp, 38.0 * _s, 0.0, TAU, 28, Color(1, 1, 1, 0.8), 2.0)
	else:
		_canvas.draw_circle(home, STICK_R * _s * 0.9, Color(1, 1, 1, 0.05))
		_canvas.draw_arc(home, STICK_R * _s * 0.9, 0.0, TAU, 40, Color(1, 1, 1, 0.20), 2.0)
		var hint := "VOLANTE" if _veh else "MOVER"
		var hw: float = font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x
		_canvas.draw_string(font, home + Vector2(-hw * 0.5, 5.0 * _s), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, Color(1, 1, 1, 0.45))
	# botones
	for b in _btns:
		var id: String = b["id"]
		var p: Vector2 = b["pos"]
		var r2: float = b["r"]
		var on: bool = bool(_held_btn.get(id, false)) or (id == "aim" and _aim_on)
		_canvas.draw_circle(p, r2, Color(0.95, 0.25, 0.65, 0.78) if on else idle_col)
		_canvas.draw_arc(p, r2, 0.0, TAU, 32, Color(1, 1, 1, 0.9) if on else ring, 2.5 * _s)
		var col := Color(1, 1, 1, 0.95 if on else 0.85)
		_draw_icon(id, p, r2, col)
		var label := _label_for(id)
		if label != "":
			var lw: float = font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x
			_canvas.draw_string(font, p + Vector2(-lw * 0.5, r2 * 0.78), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, col)
	if _menu_open:
		_draw_menu(font)

func _label_for(id: String) -> String:
	match id:
		"fire":
			return "FUEGO"
		"jump":
			return "SALTO"
		"aim":
			return "APUNTAR"
		"act":
			return _act_label
		"gas":
			return "ACELERAR"
		"brake":
			return "FRENO"
		"hand":
			return "DRIFT"
		"nitro":
			return "NITRO"
		"weapon":
			return "ARMA"
		"cam":
			return "CAM"
		"menu":
			return "MENU"
	if id.length() == 2 and id.begins_with("n"):
		return id.substr(1)
	if id == "nx":
		return "X"
	return ""

func _draw_wheel(c: Vector2, r: float, ang: float) -> void:
	_canvas.draw_arc(c, r, 0.0, TAU, 30, Color(1, 1, 1, 0.9), 5.0 * _s)
	for a in [0.0, 2.2, 4.1]:
		var d := Vector2.from_angle(ang + float(a) - PI * 0.5)
		_canvas.draw_line(c, c + d * r, Color(1, 1, 1, 0.9), 4.0 * _s)
	_canvas.draw_circle(c, r * 0.22, Color(0.2, 0.9, 1.0, 0.95))

func _draw_icon(id: String, p: Vector2, r: float, col: Color) -> void:
	var k: float = r * 0.36
	var w: float = 3.0 * _s
	match id:
		"fire":
			_canvas.draw_arc(p + Vector2(0, -k * 0.25), k, 0.0, TAU, 24, col, w)
			_canvas.draw_circle(p + Vector2(0, -k * 0.25), k * 0.22, col)
			for a in 4:
				var d := Vector2.from_angle(a * PI * 0.5)
				_canvas.draw_line(p + Vector2(0, -k * 0.25) + d * k * 1.1, p + Vector2(0, -k * 0.25) + d * k * 1.6, col, w)
		"jump":
			for i in 2:
				var o := Vector2(0.0, -k * 0.6 + i * k * 0.8)
				_canvas.draw_polyline(PackedVector2Array([p + o + Vector2(-k, k * 0.5), p + o + Vector2(0.0, -k * 0.3), p + o + Vector2(k, k * 0.5)]), col, w + 1.0)
		"aim":
			_canvas.draw_arc(p + Vector2(0, -k * 0.2), k, 0.0, TAU, 24, col, w)
			_canvas.draw_line(p + Vector2(-k * 1.5, -k * 0.2), p + Vector2(-k * 0.5, -k * 0.2), col, w)
			_canvas.draw_line(p + Vector2(k * 0.5, -k * 0.2), p + Vector2(k * 1.5, -k * 0.2), col, w)
		"weapon":
			_canvas.draw_rect(Rect2(p + Vector2(-k * 1.1, -k * 0.7), Vector2(k * 2.2, k * 0.7)), col)
			_canvas.draw_rect(Rect2(p + Vector2(-k * 0.5, -k * 0.1), Vector2(k * 0.7, k * 1.1)), col)
		"menu":
			for i in 3:
				_canvas.draw_line(p + Vector2(-k, (i - 1) * k * 0.7), p + Vector2(k, (i - 1) * k * 0.7), col, w + 1.0)
		"gas":
			_canvas.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -k * 1.3), p + Vector2(k * 1.1, k * 0.2), p + Vector2(-k * 1.1, k * 0.2)]), col)
			_canvas.draw_rect(Rect2(p + Vector2(-k * 0.45, k * 0.2), Vector2(k * 0.9, k * 0.6)), col)
		"brake":
			_canvas.draw_rect(Rect2(p + Vector2(-k * 0.9, -k * 0.9), Vector2(k * 1.8, k * 1.4)), col)
		"hand":
			_canvas.draw_arc(p + Vector2(0, -k * 0.3), k, 0.0, TAU, 24, col, w)
			_canvas.draw_line(p + Vector2(0, -k * 0.9), p + Vector2(0, -k * 0.1), col, w)
			_canvas.draw_circle(p + Vector2(0, k * 0.35), w * 0.7, col)
		"nitro":
			_canvas.draw_colored_polygon(PackedVector2Array([p + Vector2(k * 0.2, -k * 1.3), p + Vector2(-k * 0.8, k * 0.15), p + Vector2(-k * 0.05, k * 0.15), p + Vector2(-k * 0.3, k * 1.0), p + Vector2(k * 0.9, -k * 0.35), p + Vector2(k * 0.1, -k * 0.35)]), col)
		"cam":
			_canvas.draw_rect(Rect2(p + Vector2(-k, -k * 0.6), Vector2(k * 2.0, k * 1.3)), col, false, w)
			_canvas.draw_circle(p + Vector2(0, 0.05), k * 0.4, col)
		"act":
			_canvas.draw_arc(p + Vector2(0, -k * 0.3), k * 0.9, 0.0, TAU, 24, col, w)
			_canvas.draw_circle(p + Vector2(0, -k * 0.3), k * 0.28, col)

func _draw_menu(font: Font) -> void:
	_canvas.draw_rect(Rect2(Vector2.ZERO, _vp), Color(0, 0, 0, 0.55))
	var fsz: int = int(round(16.0 * _ps))
	for i in MENU_ITEMS.size():
		var rc: Rect2 = _menu_cell(i)
		_canvas.draw_rect(rc, Color(0.08, 0.05, 0.2, 0.92))
		_canvas.draw_rect(rc, Color(0.0, 0.9, 1.0, 0.9), false, 2.0)
		var t: String = str(MENU_ITEMS[i]["t"])
		var tw: float = font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x
		_canvas.draw_string(font, rc.position + Vector2((rc.size.x - tw) * 0.5, rc.size.y * 0.62), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, Color.WHITE)
