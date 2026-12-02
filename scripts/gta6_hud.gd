extends Control
## Crisp GTA 6 / San Andreas HUD:
## Bottom-left rotating radar with live PathNet roads, faction NPC blips, vehicle icons,
## active street-event beacon, sleek health/armor/stamina bars, top-right wanted stars/cash/clock,
## crosshair NPC Mind inspector, speedometer, hotbar, Fast Travel [M] & Controls [F1].

var game: Node3D
var toast_text: String = ""
var toast_timer: float = 0.0
var _redraw_t: float = 0.0
var _road_cache_t: float = 0.0
var _road_cache_pos := Vector3(99999, 0, 99999)
var _cached_segments: Array = []   # [[Vector3, Vector3], ...]

var _interface_button: Button
var _settings: PanelContainer
var _settings_summary: Label
var _window_button: Button
var _fps_buttons: ButtonGroup
var _scale_buttons: ButtonGroup
var _saved_paused: bool = false
var _saved_pointer: Input.MouseMode = Input.MOUSE_MODE_CAPTURED
var _mode_fallback: int = QualityManager.HudMode.COMPLETE

const HEART_PIXELS := [
	"0110110", "1111111", "1111111", "0111110", "0011100", "0001000"
]

const STATE_LABELS := {
	MobBrain.S.WANDER: "CAMINANDO",
	MobBrain.S.IDLE: "DESCANSANDO",
	MobBrain.S.FLEE: "HUYENDO",
	MobBrain.S.HANDS_UP: "RENDIDO",
	MobBrain.S.PHONE: "LLAMANDO AL 911",
	MobBrain.S.FILM: "GRABANDO CON MOVIL",
	MobBrain.S.FIGHT: "EN COMBATE",
	MobBrain.S.CHASE: "PERSIGUIENDO",
	MobBrain.S.INVESTIGATE: "INVESTIGANDO",
	MobBrain.S.DANCE: "BAILANDO",
	MobBrain.S.CHAT: "CHARLANDO",
	MobBrain.S.FOLLOW: "ESCOLTA GROVE"
}

func _ready() -> void:
	# The HUD sits immediately under a CanvasLayer, not a Control. Its
	# explicit logical size keeps anchored children on-screen there.
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	size = get_viewport_rect().size
	get_viewport().size_changed.connect(_sync_layout)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_interface_controls()

func _sync_layout() -> void:
	size = get_viewport_rect().size
	if is_instance_valid(_settings):
		_center_settings()

func _quality() -> QualityManager:
	return game.get("perf_mgr") as QualityManager if is_instance_valid(game) else null

func interface_mode() -> int:
	var q := _quality()
	return q.hud_mode if q != null else _mode_fallback

func is_minimal() -> bool:
	return interface_mode() == QualityManager.HudMode.MINIMAL

func is_voxel() -> bool:
	return interface_mode() == QualityManager.HudMode.VOXEL

func set_interface(mode: int, notify: bool = true) -> void:
	if mode < 0 or mode >= QualityManager.HUD_NAMES.size():
		return
	_mode_fallback = mode
	var q := _quality()
	if q != null and q.hud_mode != mode:
		q.set_hud_mode(mode)
	if _interface_button != null:
		_interface_button.text = "HUD %s · F9" % QualityManager.HUD_NAMES[mode]
	if notify:
		show_toast("Interfaz: " + QualityManager.HUD_NAMES[mode], 1.4)
	_refresh_settings()
	queue_redraw()

func _toggle_interface() -> void:
	set_interface(posmod(interface_mode() + 1, QualityManager.HUD_NAMES.size()))

func handle_interface_input(ev: InputEvent) -> bool:
	if not ev is InputEventKey or not ev.pressed or ev.echo or ev.ctrl_pressed or ev.alt_pressed or ev.meta_pressed:
		return false
	# Touch shortcuts may be sent as keycode rather than physical_keycode.
	var key: Key = ev.physical_keycode if ev.physical_keycode != KEY_NONE else ev.keycode
	match key:
		KEY_F9:
			_toggle_interface()
		KEY_F10:
			_toggle_settings()
		KEY_F11:
			var q := _quality()
			if q != null:
				show_toast("Límite: " + q.cycle_fps(), 2.0)
				_refresh_settings()
		KEY_ESCAPE:
			if not _settings.visible:
				return false
			_toggle_settings()
		_:
			return false
	get_viewport().set_input_as_handled()
	return true

func _input(ev: InputEvent) -> void:
	# During the settings pause the player's handler is intentionally inactive.
	if is_instance_valid(_settings) and _settings.visible:
		handle_interface_input(ev)

func _toggle_settings() -> void:
	if _settings.visible:
		_settings.hide()
		get_tree().paused = _saved_paused
		Input.mouse_mode = _saved_pointer
	else:
		_saved_paused = get_tree().paused
		_saved_pointer = Input.mouse_mode
		get_tree().paused = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_refresh_settings()
		_settings.show()
	_refresh_pointer_mode()

func _refresh_pointer_mode() -> void:
	if _interface_button != null:
		_interface_button.mouse_filter = Control.MOUSE_FILTER_STOP if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED else Control.MOUSE_FILTER_IGNORE

func _refresh_settings() -> void:
	var q := _quality()
	if q == null or _settings_summary == null:
		return
	_settings_summary.text = "%s · Render 3D %d%% · Efectos %s" % [q.fps_label(), int(round(q.render_scale * 100.0)), q.mode_text()]
	_window_button.text = "Volver a ventana" if q.fullscreen else "Pantalla completa"
	for btn in _fps_buttons.get_buttons():
		btn.set_pressed_no_signal(int(btn.get_meta("fps")) == q.fps_limit)
	for btn in _scale_buttons.get_buttons():
		btn.set_pressed_no_signal(is_equal_approx(float(btn.get_meta("scale")), q.render_scale))

func _add_setting_label(v: VBoxContainer, value: String) -> void:
	var label := Label.new()
	label.text = value
	v.add_child(label)

func _make_option_button(row: HBoxContainer, title: String, group: ButtonGroup = null) -> Button:
	var btn := Button.new()
	btn.text = title
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = Vector2(70.0, 34.0)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if group != null:
		btn.toggle_mode = true
		btn.button_group = group
	row.add_child(btn)
	return btn

func _build_interface_controls() -> void:
	_interface_button = Button.new()
	_interface_button.text = "HUD %s · F9" % QualityManager.HUD_NAMES[interface_mode()]
	_interface_button.tooltip_text = "Cambiar HUD: completo, mínimo y voxel"
	_interface_button.focus_mode = Control.FOCUS_NONE
	add_child(_interface_button)
	_interface_button.anchor_left = 1.0
	_interface_button.anchor_right = 1.0
	_interface_button.offset_left = -157.0
	_interface_button.offset_right = -14.0
	_interface_button.offset_top = 130.0
	_interface_button.offset_bottom = 161.0
	_interface_button.pressed.connect(_toggle_interface)

	_settings = PanelContainer.new()
	_settings.custom_minimum_size = Vector2(510.0, 0.0)
	add_child(_settings)
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color(0.045, 0.067, 0.10, 0.98)
	frame.border_color = Color(0.40, 0.67, 0.66)
	frame.set_border_width_all(1)
	frame.set_corner_radius_all(9)
	frame.content_margin_left = 22.0
	frame.content_margin_right = 22.0
	frame.content_margin_top = 17.0
	frame.content_margin_bottom = 17.0
	_settings.add_theme_stylebox_override("panel", frame)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	_settings.add_child(v)
	_add_setting_label(v, "VIDEO E INTERFAZ · F10")
	_settings_summary = Label.new()
	v.add_child(_settings_summary)
	_add_setting_label(v, "Límite de cuadros · no cambia la nitidez")
	var fps_row := HBoxContainer.new()
	v.add_child(fps_row)
	_fps_buttons = ButtonGroup.new()
	for value: int in QualityManager.FPS_OPTIONS:
		var btn := _make_option_button(fps_row, str(value) if value > 0 else "Sin límite", _fps_buttons)
		btn.set_meta("fps", value)
		btn.pressed.connect(func():
			var q := _quality()
			if q != null:
				q.set_fps_limit(value)
				_refresh_settings()
		)
	_add_setting_label(v, "Escala fija de render 3D · 100% = nativa")
	var scale_row := HBoxContainer.new()
	v.add_child(scale_row)
	_scale_buttons = ButtonGroup.new()
	for value: float in QualityManager.SCALE_OPTIONS:
		var btn := _make_option_button(scale_row, "%d%%" % int(round(value * 100.0)), _scale_buttons)
		btn.set_meta("scale", value)
		btn.pressed.connect(func():
			var q := _quality()
			if q != null:
				q.set_render_scale(value)
				_refresh_settings()
		)
	var display_row := HBoxContainer.new()
	v.add_child(display_row)
	_window_button = _make_option_button(display_row, "Pantalla completa")
	_window_button.pressed.connect(func():
		var q := _quality()
		if q != null:
			q.set_fullscreen(not q.fullscreen)
			_refresh_settings()
	)
	var actions := HBoxContainer.new()
	v.add_child(actions)
	_make_option_button(actions, "Cambiar HUD").pressed.connect(_toggle_interface)
	_make_option_button(actions, "Perfil de efectos").pressed.connect(func():
		var q := _quality()
		if q != null:
			q.cycle_mode()
			_refresh_settings()
	)
	_make_option_button(actions, "Volver al juego").pressed.connect(_toggle_settings)
	_settings.hide()
	_center_settings.call_deferred()
	resized.connect(_center_settings)
	_refresh_pointer_mode()

func _center_settings() -> void:
	if _settings != null:
		var needed := _settings.get_combined_minimum_size()
		_settings.size = needed
		_settings.position = (get_viewport_rect().size - needed) * 0.5

func show_toast(msg: String, dur: float = 5.0) -> void:
	toast_text = msg
	toast_timer = dur
	queue_redraw()

func _process(delta: float) -> void:
	_refresh_pointer_mode()
	if toast_timer > 0.0:
		toast_timer = maxf(0.0, toast_timer - delta)
	_redraw_t += delta
	if _redraw_t >= 0.033:
		_redraw_t = 0.0
		queue_redraw()

func _draw_star(center: Vector2, r_out: float, col: Color) -> void:
	var pts := PackedVector2Array()
	var r_in: float = r_out * 0.44
	for i in 10:
		var a: float = -PI * 0.5 + float(i) * PI * 0.2
		var r: float = r_out if (i % 2 == 0) else r_in
		pts.append(center + Vector2(cos(a) * r, sin(a) * r))
	draw_colored_polygon(pts, col)

func _draw() -> void:
	if game == null:
		return
	var player: Player = game.get("player")
	if player == null:
		return
	var vp := get_viewport_rect().size
	var font := ThemeDB.fallback_font
	if is_minimal() or is_voxel():
		if is_voxel():
			_draw_voxel(player, font, vp)
		else:
			_draw_minimal(player, font, vp)
		_draw_overlays(font, vp)
		return

	# 1. Center Crosshair
	var center := vp * 0.5
	var aim_col := Color(0.22, 1.0, 0.52, 0.95) if player.aiming else Color(1.0, 1.0, 1.0, 0.85)
	if player.aiming:
		draw_arc(center, 12.0, 0.0, TAU, 24, aim_col, 1.6)
	draw_line(center + Vector2(-8, 0), center + Vector2(-3, 0), aim_col, 1.8)
	draw_line(center + Vector2(3, 0), center + Vector2(8, 0), aim_col, 1.8)
	draw_line(center + Vector2(0, -8), center + Vector2(0, -3), aim_col, 1.8)
	draw_line(center + Vector2(0, 3), center + Vector2(0, 8), aim_col, 1.8)
	draw_circle(center, 1.6, aim_col)

	# 2. Top-Left Minimal GTA 6 Telemetry + 60 FPS Monitor
	var tl_rect := Rect2(14, 12, 540, 52)
	draw_rect(tl_rect, Color(0.03, 0.05, 0.09, 0.74), true)
	draw_rect(tl_rect, Color(1.0, 0.56, 0.26, 0.82), false, 1.6)
	var preset_name: String = str(game.get("visual_preset_name"))
	var mob_cnt: int = get_tree().get_nodes_in_group("mob").size()
	var car_cnt: int = get_tree().get_nodes_in_group("car").size()
	var perf_n = game.get("perf_mgr")
	var dc: int = int(perf_n.cur_draw_calls) if perf_n != null else 0
	var pmode: String = str(perf_n.mode_label()) if perf_n != null else "AUTO"
	draw_string(font, Vector2(24, 31), "SAN ANDREAS 2026  x  LEONIDA IA (GTA 6)  |  %s" % preset_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1.0, 0.84, 0.36))
	draw_string(font, Vector2(24, 51), "FPS: %d  |  DC: %d  |  %s · %s  |  NPCs: %d  |  Autos: %d" % [Engine.get_frames_per_second(), dc, pmode, perf_n.fps_label() if perf_n != null else "", mob_cnt, car_cnt], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.45, 0.96, 0.72))

	# 3. Top-Right Clock, Weapon, Money & Wanted Stars
	var tr_x: float = vp.x - 252.0
	var tr_rect := Rect2(tr_x, 12, 238, 112)
	draw_rect(tr_rect, Color(0.03, 0.05, 0.09, 0.74), true)
	draw_rect(tr_rect, Color(0.22, 0.88, 0.48, 0.82), false, 1.6)
	var clock_str: String = game.clock_text() if game.has_method("clock_text") else "17:30"
	var wep: Dictionary = player.current_weapon()
	draw_string(font, Vector2(tr_x + 12, 33), "%s   |   [%d] %s" % [clock_str, player.slot + 1, str(wep.get("name", ""))], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1.0, 0.94, 0.80))
	var cash_val: int = int(game.get("cash"))
	draw_string(font, Vector2(tr_x + 12, 64), "$%08d" % cash_val, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.24, 0.92, 0.40))
	var stars: int = int(game.wanted()) if game.has_method("wanted") else 0
	for i in 5:
		var scol := Color(1.0, 0.84, 0.16) if i < stars else Color(0.28, 0.32, 0.38, 0.65)
		_draw_star(Vector2(tr_x + 26 + i * 36, 94), 11.5, scol)

	# 4. Bottom-Left GTA 6 Minimap Radar + Health/Armor/Stamina Bars
	var r_rect := Rect2(14, vp.y - 208, 198, 138)
	var r_center := r_rect.position + r_rect.size * 0.5
	draw_rect(r_rect, Color(0.05, 0.08, 0.11, 0.86), true)
	draw_rect(r_rect, Color(0.24, 0.86, 0.50, 0.85), false, 2.0)

	var ppos := player.global_position
	var pyaw: float = player.yaw
	var scale_m: float = 0.78
	var half_x: float = r_rect.size.x * 0.5 - 6.0
	var half_y: float = r_rect.size.y * 0.5 - 6.0

	# Draw cached San Andreas road network segments (recomputed only when player moves >7m!)
	var vnet: PathNet = game.get("veh_net")
	if vnet != null and not vnet.is_empty():
		var now_s: float = Time.get_ticks_msec() / 1000.0
		if ppos.distance_to(_road_cache_pos) > 7.0 or now_s - _road_cache_t > 1.2:
			_road_cache_pos = ppos
			_road_cache_t = now_s
			_cached_segments.clear()
			var near_nodes := vnet.nodes_in_ring(ppos, 0.0, 125.0)
			var step: int = maxi(1, near_nodes.size() / 65)
			var idx: int = 0
			while idx < near_nodes.size():
				var ni: int = near_nodes[idx]
				for nb in vnet.neighbors(ni):
					if nb > ni:
						_cached_segments.append([vnet.pos[ni], vnet.pos[nb]])
				idx += step
		var road_col := Color(0.36, 0.44, 0.48, 0.68)
		for seg in _cached_segments:
			var a := _world_to_rect(seg[0], ppos, pyaw, scale_m, half_x, half_y)
			var b := _world_to_rect(seg[1], ppos, pyaw, scale_m, half_x, half_y)
			if a.distance_to(b) < 70.0:
				draw_line(r_center + a, r_center + b, road_col, 2.0)

	# Active street event pulsing marker
	if float(game.get("event_blip_ttl")) > 0.0:
		var ep: Vector3 = game.get("event_blip_pos")
		var er := _world_to_rect(ep, ppos, pyaw, scale_m, half_x, half_y)
		var pulse: float = 5.0 + sin(Time.get_ticks_msec() * 0.01) * 2.5
		draw_circle(r_center + er, pulse, Color(1.0, 0.35, 0.15, 0.9))

	# Vehicles on radar
	for c in get_tree().get_nodes_in_group("car"):
		var cv := c as Car
		if cv != null and cv != player.car and not cv.wrecked:
			var vr := _world_to_rect(cv.global_position, ppos, pyaw, scale_m, half_x, half_y)
			var vcol := Color(0.25, 0.62, 1.0) if cv.driver == Car.Driver.COP else Color(0.0, 0.92, 0.98)
			draw_rect(Rect2(r_center + vr - Vector2(3.5, 2.5), Vector2(7, 5)), vcol, true)

	# NPCs colored by faction on radar
	for n in get_tree().get_nodes_in_group("mob"):
		var m := n as Mob
		if m != null and not m.dead_flag():
			var nr := _world_to_rect(m.global_position, ppos, pyaw, scale_m, half_x, half_y)
			var ncol: Color = Mob.FACTION_COLOR.get(m.kind, Color.WHITE)
			draw_circle(r_center + nr, 2.8, ncol)

	# North indicator on radar top edge
	var north := Vector2(-sin(-pyaw), -cos(-pyaw))
	var n_pos := r_center + Vector2(clampf(north.x * half_x, -half_x, half_x), clampf(north.y * half_y, -half_y, half_y))
	draw_circle(n_pos, 8.5, Color(0.04, 0.06, 0.10, 0.92))
	draw_string(font, n_pos + Vector2(-4, 4), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1.0, 0.86, 0.25))

	# Player center arrow
	var arrow := PackedVector2Array([
		r_center + Vector2(0, -6.5),
		r_center + Vector2(5.0, 5.5),
		r_center + Vector2(-5.0, 5.5)
	])
	draw_colored_polygon(arrow, Color.WHITE)

	# Health / Armor / Stamina bars right under radar (GTA V/VI layout)
	var by: float = r_rect.end.y + 4.0
	_draw_bar(font, Vector2(14, by), Vector2(96, 11), player.health / 100.0, Color(0.22, 0.86, 0.36), "")
	_draw_bar(font, Vector2(114, by), Vector2(47, 11), player.armor / 100.0, Color(0.24, 0.68, 0.98), "")
	_draw_bar(font, Vector2(165, by), Vector2(47, 11), player.stamina / 100.0, Color(1.0, 0.82, 0.18), "")

	# District Zone Banner
	var z_name: String = game.current_zone_name() if game.has_method("current_zone_name") else "SAN ANDREAS"
	var z_rect := Rect2(14, by + 15, 198, 20)
	draw_rect(z_rect, Color(0.03, 0.05, 0.09, 0.84), true)
	draw_string(font, Vector2(20, by + 29), z_name.substr(0, 26), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1.0, 0.85, 0.32))

	# 5. Crosshair NPC Mind / AI Card (GTA 6 interactive social prompt)
	var target_mob: Mob = game.get("crosshair_mob")
	if target_mob != null and is_instance_valid(target_mob) and not target_mob.dead_flag() and target_mob.mind != null:
		var mi := target_mob.mind
		var st_lbl: String = STATE_LABELS.get(target_mob.brain.state, "ACTIVO") if target_mob.brain != null else "ACTIVO"
		var cw: float = 410.0
		var cr := Rect2((vp.x - cw) * 0.5, vp.y - 146, cw, 74)
		draw_rect(cr, Color(0.03, 0.05, 0.10, 0.86), true)
		draw_rect(cr, Mob.FACTION_COLOR.get(target_mob.kind, Color.WHITE), false, 1.6)
		draw_string(font, cr.position + Vector2(12, 20), "%s  -  %s   [%s]" % [mi.npc_name, mi.job, st_lbl], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1.0, 0.94, 0.72))
		draw_string(font, cr.position + Vector2(12, 39), "Animo: %s  |  Relacion: %s  |  \"%s\"" % [mi.mood(), mi.opinion_text(), mi.thought], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.86, 0.94, 1.0))
		var act_hint := "[G] Saludar  |  [H] Provocar  |  [X] Propina $50" + ("  |  [Y] Reclutar" if target_mob.kind == Mob.Kind.GROVE else "")
		draw_string(font, cr.position + Vector2(12, 59), act_hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.32, 0.96, 0.62))

	# 6. Bottom-Right Vehicle Speedometer + Nitro
	if player.car != null and is_instance_valid(player.car):
		var c := player.car
		var vr := Rect2(vp.x - 246, vp.y - 122, 232, 74)
		draw_rect(vr, Color(0.03, 0.05, 0.09, 0.84), true)
		draw_rect(vr, Color(0.0, 0.88, 1.0, 0.86), false, 1.6)
		draw_string(font, vr.position + Vector2(12, 26), "%3d KM/H  -  %s" % [int(round(c.speed_kmh())), str(c.spec.get("name", "AUTO"))], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.22, 0.95, 1.0))
		_draw_bar(font, vr.position + Vector2(12, 38), Vector2(208, 12), c.nitro_charge / 100.0, Color(0.0, 0.78, 1.0), "NITRO [SHIFT]")
		draw_string(font, vr.position + Vector2(12, 66), "Motor: %d%%  |  [SPACE] Drift  [H] Hidraulica" % int(maxf(c.health, 0.0)), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.92, 0.92, 0.95))

	# 7. Compact Weapon / Tool Hotbar + Footer
	var hb_w: float = 690.0
	var hb_x: float = (vp.x - hb_w) * 0.5
	var hb_y: float = vp.y - 54.0
	draw_rect(Rect2(hb_x, hb_y, hb_w, 24), Color(0.03, 0.05, 0.09, 0.76), true)
	for i in Player.SLOTS.size():
		var sx: float = hb_x + 8.0 + float(i) * 76.0
		var active: bool = (i == player.slot)
		if active:
			draw_rect(Rect2(sx - 3, hb_y + 2, 72, 20), Color(0.18, 0.78, 0.42, 0.40), true)
			draw_rect(Rect2(sx - 3, hb_y + 2, 72, 20), Color(0.32, 1.0, 0.56, 0.90), false, 1.2)
		var col := Color(1.0, 0.94, 0.42) if active else Color(0.84, 0.88, 0.92, 0.80)
		draw_string(font, Vector2(sx, hb_y + 16), "%d:%s" % [i + 1, Player.SLOTS[i].substr(0, 7)], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, col)

	var foot := Rect2(14, vp.y - 24, vp.x - 28, 18)
	draw_rect(foot, Color(0.02, 0.03, 0.06, 0.78), true)
	draw_string(font, Vector2(22, vp.y - 11), "[WASD] Mover | [RMB] Apuntar | [E] Auto | [U] 15 Autos | [G/H/X] Hablar/Provocar/Propina | [M] Mapa | [F6] MCPY | [F9] HUD | [F10] Video | [F11] FPS | [F1] Ayuda", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.84, 0.90, 0.96))

	_draw_overlays(font, vp)

func _draw_minimal(player: Player, font: Font, vp: Vector2) -> void:
	if player.aiming:
		draw_arc(vp * 0.5, 9.0, 0.0, TAU, 22, Color(1, 1, 1, 0.88), 1.5)
	if player.health < 99.5 or player.armor > 0.5:
		var base := Vector2(18, vp.y - 25)
		_draw_bar(font, base, Vector2(125, 10), player.health / 100.0, Color(0.28, 0.78, 0.43), "")
		if player.armor > 0.5:
			_draw_bar(font, base + Vector2(0, -12), Vector2(125, 6), player.armor / 100.0, Color(0.36, 0.64, 0.85), "")
	if player.car != null and is_instance_valid(player.car):
		draw_string_outline(font, Vector2(vp.x - 142, vp.y - 20), "%d km/h" % int(round(player.car.speed_kmh())), HORIZONTAL_ALIGNMENT_LEFT, -1, 21, 4, Color(0.04, 0.06, 0.08))
		draw_string(font, Vector2(vp.x - 142, vp.y - 20), "%d km/h" % int(round(player.car.speed_kmh())), HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Color.WHITE)
	var near: Mob = game.get("crosshair_mob")
	if is_instance_valid(near) and not near.dead_flag():
		var msg := "[G] Hablar  ·  [Y] Reclutar" if near.kind == Mob.Kind.GROVE else "[G] Hablar"
		var x := (vp.x - font.get_string_size(msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x) * 0.5
		draw_string_outline(font, Vector2(x, vp.y - 36), msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 4, Color(0.04, 0.06, 0.08))
		draw_string(font, Vector2(x, vp.y - 36), msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)

func _draw_voxel(player: Player, font: Font, vp: Vector2) -> void:
	var center := (vp * 0.5).round()
	var bright := Color(1.0, 1.0, 0.97, 0.96)
	var dark := Color(0.04, 0.045, 0.038, 0.94)
	draw_rect(Rect2(center - Vector2(8, 2), Vector2(16, 4)), dark)
	draw_rect(Rect2(center - Vector2(2, 8), Vector2(4, 16)), dark)
	draw_rect(Rect2(center - Vector2(7, 1), Vector2(14, 2)), bright)
	draw_rect(Rect2(center - Vector2(1, 7), Vector2(2, 14)), bright)

	var total := Player.SLOTS.size()
	var slot_px := clampf(floorf((vp.x - 28.0) / float(total)), 18.0, 49.0)
	var strip_w := slot_px * float(total)
	var strip := Vector2(floorf((vp.x - strip_w) * 0.5), floorf(vp.y - slot_px - 19.0))
	draw_rect(Rect2(strip - Vector2(3, 3), Vector2(strip_w + 6.0, slot_px + 6.0)), dark)
	var palette: PackedInt32Array = player._block_palette
	var block_id: int = palette[posmod(player._block_selection, palette.size())] if not palette.is_empty() else Blocks.STONE
	var block_color := Blocks.color(block_id)
	var cell_font := 11 if slot_px >= 38.0 else 8
	for i in total:
		var b := Rect2(strip + Vector2(slot_px * float(i), 0), Vector2(slot_px, slot_px))
		var selected := i == player.slot
		draw_rect(b.grow(-1), Color(0.35, 0.41, 0.31, 0.94) if selected else Color(0.17, 0.21, 0.16, 0.89))
		draw_rect(b.grow(-1), Color(0.93, 0.98, 0.76) if selected else Color(0.41, 0.45, 0.37, 0.85), false, 2.0 if selected else 1.0)
		draw_string(font, b.position + Vector2(5, 13), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, cell_font, bright)
		if i == total - 1:
			var px := b.position + Vector2(slot_px * 0.33, slot_px * 0.37)
			var sz := floorf(slot_px * 0.36)
			draw_rect(Rect2(px + Vector2(3, 3), Vector2(sz, sz)), block_color.darkened(0.38))
			draw_rect(Rect2(px, Vector2(sz, sz)), block_color)
			draw_rect(Rect2(px, Vector2(sz, maxf(2.0, sz * 0.23))), block_color.lightened(0.28))
		else:
			var label: String = Player.SLOTS[i].substr(0, 5 if slot_px >= 40.0 else 3)
			var label_pos := b.position + Vector2(3, slot_px - 6.0)
			draw_string(font, label_pos, label, HORIZONTAL_ALIGNMENT_CENTER, int(slot_px - 6.0), cell_font, bright)

	var unit := 2.0 if slot_px >= 38.0 else 1.0
	var heart_gap := 8.0 * unit
	var heart_pos := strip + Vector2(0, -19.0)
	for i in 10:
		var level := clampf((player.health / 10.0) - float(i), 0.0, 1.0)
		_draw_pixel_heart(heart_pos + Vector2(float(i) * heart_gap, 0), level, unit)
	var st_w := minf(strip_w * 0.30, 104.0)
	_draw_bar(font, strip + Vector2(strip_w - st_w, -17.0), Vector2(st_w, 9.0), player.stamina / 100.0, Color(0.66, 0.79, 0.35), "")
	if player.armor > 0.0:
		_draw_bar(font, strip + Vector2(strip_w - st_w, -27.0), Vector2(st_w, 5.0), player.armor / 100.0, Color(0.43, 0.72, 0.86), "")

	var equipped := str(player.current_weapon().get("name", ""))
	var line := equipped
	if player.slot == total - 1:
		line += "   [Tab] Catálogo · [Clic der.] Colocar"
	if player.car != null and is_instance_valid(player.car):
		line = "%s   %d km/h" % [line, int(round(player.car.speed_kmh()))]
	var xpos := (vp.x - font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x) * 0.5
	draw_string_outline(font, Vector2(xpos, strip.y - 32.0), line, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, dark)
	draw_string(font, Vector2(xpos, strip.y - 32.0), line, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, bright)
	var near: Mob = game.get("crosshair_mob")
	if is_instance_valid(near) and not near.dead_flag():
		var prompt := "[G] Hablar · [Y] Reclutar" if near.kind == Mob.Kind.GROVE else "[G] Hablar"
		var w := font.get_string_size(prompt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		draw_string_outline(font, Vector2((vp.x - w) * 0.5, strip.y - 51.0), prompt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, dark)
		draw_string(font, Vector2((vp.x - w) * 0.5, strip.y - 51.0), prompt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, bright)

func _draw_pixel_heart(at: Vector2, fill: float, unit: float) -> void:
	for y in HEART_PIXELS.size():
		var row: String = HEART_PIXELS[y]
		for x in row.length():
			if row.substr(x, 1) != "1":
				continue
			var col := Color(0.32, 0.21, 0.20, 0.94)
			if (float(x) + 0.5) / float(row.length()) <= fill:
				col = Color(0.91, 0.31, 0.25) if y < 3 else Color(0.73, 0.20, 0.19)
			draw_rect(Rect2(at + Vector2(float(x), float(y)) * unit, Vector2.ONE * unit), col)

func _draw_overlays(font: Font, vp: Vector2) -> void:
	var p: Player = game.player
	if p.is_voxel_avatar() and p.slot == 8 and p.car == null and not p.dead:
		var inventory := preload("res://scripts/kit/voxel_inventory.gd")
		var block_id: int = p._block_palette[p._block_selection]
		var at := Vector2(14, 112)
		var panel := Rect2(at, Vector2(325, 52))
		var ink := Color("#f8efd0")
		draw_rect(panel, Color(0.055,0.09,0.09,0.9))
		draw_rect(panel, Color(0.45,0.57,0.39), false, 1.0)
		draw_string(font, at + Vector2(10,20), "%s  ×%d · Inventario compartido" % [Blocks.NAMES[block_id], inventory.count(block_id)], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, ink)
		var line: String = p._mining_status if not p._mining_status.is_empty() else "Clic izq. minar / der. colocar  ·  [I] recetas"
		draw_string(font, at + Vector2(10,41), line, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, ink)
		if p._recipe_until > Time.get_ticks_msec():
			var lines := inventory.instructions().split("\n")
			var recipe_card := Rect2(at + Vector2(0,58), Vector2(430, 20 + 23 * lines.size()))
			draw_rect(recipe_card, Color(0.055,0.09,0.09,0.92))
			for i in lines.size():
				draw_string(font, recipe_card.position + Vector2(10,22 + 23 * i), lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, ink)
	var tr_x: float = vp.x - 252.0
	# 8. Toast Notification Banner (cleanly centered inside safe gap, zero overlap)
	if toast_timer > 0.0 and toast_text != "":
		var safe_max_w: float = maxf(320.0, tr_x - 32.0)
		var tw: float = minf(safe_max_w, float(toast_text.length()) * 7.2 + 30.0)
		var tx: float = clampf((vp.x - tw) * 0.5, 16.0, tr_x - tw - 14.0)
		var tr := Rect2(tx, 70, tw, 28)
		draw_rect(tr, Color(0.03, 0.06, 0.11, 0.88), true)
		draw_rect(tr, Color(1.0, 0.80, 0.24, 0.88), false, 1.4)
		draw_string(font, tr.position + Vector2(14, 19), toast_text, HORIZONTAL_ALIGNMENT_LEFT, int(tw - 24.0), 12, Color(1.0, 0.95, 0.70))

	# 9. Fast Travel Map Menu [M]
	if bool(game.get("show_map_menu")):
		var mw: float = 470.0
		var mh: float = 315.0
		var mr := Rect2((vp.x - mw) * 0.5, (vp.y - mh) * 0.5, mw, mh)
		draw_rect(mr, Color(0.03, 0.05, 0.10, 0.94), true)
		draw_rect(mr, Color(0.24, 0.88, 0.45, 0.95), false, 2.0)
		draw_string(font, mr.position + Vector2(18, 28), "SAN ANDREAS - VIAJE RAPIDO (Pulsa 1-9 o M para cerrar)", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1.0, 0.86, 0.28))
		var lms: Array = game.world.assets.landmarks
		for i in mini(9, lms.size()):
			var lm: Dictionary = lms[i]
			draw_string(font, mr.position + Vector2(22, 58 + i * 26), "[%d]  %s  (%s)" % [i + 1, str(lm.get("name", "")), str(lm.get("region", ""))], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.92, 0.96, 1.0))

	# 10. Controls Help Overlay [F1]
	if bool(game.get("show_help_menu")):
		var hw: float = 540.0
		var hh: float = 310.0
		var hr := Rect2((vp.x - hw) * 0.5, (vp.y - hh) * 0.5, hw, hh)
		draw_rect(hr, Color(0.03, 0.05, 0.10, 0.94), true)
		draw_rect(hr, Color(0.0, 0.88, 1.0, 0.95), false, 2.0)
		draw_string(font, hr.position + Vector2(18, 28), "CONTROLES - GTA SAN ANDREAS x LEONIDA IA (F1 cerrar)", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1.0, 0.86, 0.28))
		var lines := [
			"MOVIMIENTO: WASD | Shift Sprint | Espacio Saltar | C Agacharse | Alt Rodar | Ctrl+F4 Vuelo",
			"COMBATE: 1-9 Armas reales GTA SA (Bate, Katana, Colt45, Uzi, Escopeta, AK-47, Granada, RPG)",
			"APUNTAR: Clic Derecho (Zoom GTA 6) | Clic Izquierdo Disparar / Golpear / Romper props",
			"IA SOCIAL GTA 6: Apunta a un NPC -> [G] Saludar | [H] Provocar | [Y] Reclutar Grove Street",
			"VEHICULOS: [E/F] Subir/Bajar | [U] Spawnear 15 autos reales | [Shift] Nitro | [Space] Drift | [H] Hidraulica",
			"MUNDO: [M] Viaje Rapido (9 lugares) | [K] Cambiar Skin (27 peds) | [V] Camara | [F8] Look GTA 6 | [T] Hora",
			"VOXEL: [Ctrl+K] Avatar cúbico | [K] Apariencia | [N] Despegue | [Mayús+Espacio] Cohete",
			"VIDEO: [F9] HUD | [F10] Video | [F11] FPS | [M→5] Avión | [F6] Mundo MCPY"
		]
		for i in lines.size():
			draw_string(font, hr.position + Vector2(18, 60 + i * 32), lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.90, 0.95, 1.0))

func _draw_bar(font: Font, pos: Vector2, size: Vector2, ratio: float, col: Color, label: String) -> void:
	var r: float = clampf(ratio, 0.0, 1.0)
	draw_rect(Rect2(pos, size), Color(0.10, 0.12, 0.16, 0.90), true)
	if r > 0.0:
		draw_rect(Rect2(pos, Vector2(size.x * r, size.y)), col, true)
	draw_rect(Rect2(pos, size), Color(0.0, 0.0, 0.0, 0.72), false, 1.0)
	if label != "":
		draw_string(font, pos + Vector2(5, size.y - 2), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color.WHITE)

func _world_to_rect(wpos: Vector3, ppos: Vector3, pyaw: float, scale_m: float, max_x: float, max_y: float) -> Vector2:
	var dx: float = (wpos.x - ppos.x) * scale_m
	var dz: float = (wpos.z - ppos.z) * scale_m
	var c: float = cos(-pyaw)
	var s: float = sin(-pyaw)
	var rx: float = dx * c - dz * s
	var ry: float = dx * s + dz * c
	return Vector2(clampf(rx, -max_x, max_x), clampf(ry, -max_y, max_y))
