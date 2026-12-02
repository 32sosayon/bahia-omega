extends Node3D
## Original optional activities, inspired by the postcard/gallery and local
## radio presentation in Rockstar's official GTA VI site. No imported assets.

const SITES := [
	{"name": "La cuadra de Grove Street", "map": 1, "pos": Vector3(-2, 0.2, -6)},
	{"name": "El centro de Los Santos", "map": 2, "pos": Vector3(-985, -0.4, -322)},
	{"name": "El paseo de Santa Maria", "map": 4, "pos": Vector3(-2122, -5.3, 385)},
]
const RADIUS := 22.0
const PHOTO_DIR := "user://postales"
const REWARD := 600

var game: Node3D
var progress := 0
var active := false
var done := false
var _pending := false
var _timer := 0.0
var _label: Label
var _layer: CanvasLayer
var _marker: Label3D

func setup(owner_game: Node3D) -> void:
	game = owner_game
	_layer = CanvasLayer.new()
	_layer.layer = 15
	add_child(_layer)
	_label = Label.new()
	_layer.add_child(_label)
	_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_label.offset_left = -345
	_label.offset_right = -12
	_label.offset_top = -112
	_label.offset_bottom = -47
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_label.add_theme_font_size_override("font_size", 16)
	_label.add_theme_constant_override("outline_size", 8)
	_label.add_theme_color_override("font_outline_color", Color("#161c24"))
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.hide()
	_marker = Label3D.new()
	_marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_marker.outline_size = 9
	_marker.font_size = 46
	_marker.pixel_size = 0.0075
	_marker.modulate = Color("#f2daac")
	_marker.text = "◇ POSTAL"
	_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_marker)
	_marker.hide()

func toggle_tour() -> void:
	if _pending:
		return
	if done:
		game.toast("Postales de Los Santos: ya completaste la ruta en esta partida.")
		return
	if game.world == null or not game.world.is_sa:
		game.toast("Las postales requieren el mapa original de San Andreas.")
		return
	active = not active
	game.toast("Ruta de postales activa. Acércate al punto y pulsa O." if active else "Ruta de postales en pausa. F5 para continuar.")
	_refresh()

static func distance_to_site(index: int, pos: Vector3) -> float:
	if index < 0 or index >= SITES.size():
		return INF
	var dest: Vector3 = SITES[index]["pos"]
	return Vector2(pos.x, pos.z).distance_to(Vector2(dest.x, dest.z))

func can_record(pos: Vector3) -> bool:
	if not active or done or progress < 0 or progress >= SITES.size():
		return false
	var dest: Vector3 = SITES[progress]["pos"]
	return absf(pos.y - dest.y) <= 8.0 and distance_to_site(progress, pos) <= RADIUS

func _record_saved_photo() -> int:
	if not active or done or progress >= SITES.size():
		return 0
	progress += 1
	if progress == SITES.size():
		active = false
		done = true
		return REWARD
	return 0

func take_photo() -> void:
	if not active or done or _pending:
		return
	if not can_record(game.player.global_position):
		game.toast("Acércate un poco más al punto de la postal.")
		return
	if DisplayServer.get_name() == "headless":
		return
	_pending = true
	var prior_hud: bool = game.hud.visible
	game.hud.hide()
	_label.hide()
	_marker.hide()
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	game.hud.visible = prior_hud
	_pending = false
	if img == null or img.is_empty():
		game.toast("No pude guardar esa postal. Intenta otra vez.")
		return
	var err := DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(PHOTO_DIR))
	if err == OK:
		err = img.save_png(PHOTO_DIR.path_join("postal_%s_%d.png" % [Time.get_datetime_string_from_system().replace(":", "-"), progress + 1]))
	if err != OK:
		game.toast("No pude escribir la postal en la carpeta de datos.")
		return
	var reward := _record_saved_photo()
	if reward > 0:
		game.cash += reward
		game.toast("Ruta completa. Álbum local guardado · +$%d" % reward)
	else:
		game.toast("Postal guardada · %d/%d" % [progress, SITES.size()])
	_refresh()

static func bulletin(zone: String, clock: String, weather: String, alert: int) -> String:
	var item := "Sin avisos de tránsito."
	if alert >= 3:
		item = "Hay un operativo activo. Busca una vía alternativa."
	elif alert > 0:
		item = "Patrullas en el sector. Maneja con cuidado."
	elif weather.contains("LLUVIA"):
		item = "Pavimento mojado. Reduce la velocidad."
	elif weather.contains("NEBLINA"):
		item = "Neblina en la zona. Cuida la distancia."
	return "RADIO BAHÍA %s · %s. %s" % [clock, zone, item]

func tune_bulletin() -> void:
	if game.player == null or game.player.car == null:
		game.toast("El boletín de Radio Bahía se escucha desde un auto.")
		return
	var weather: String = ""
	if game.remaster != null:
		weather = game.remaster.WEATHER_NAMES[game.remaster.weather]
	game.play_sfx("ui", -14.0, 0.9)
	game.toast(bulletin(game.current_zone_name(), game.clock_text(), weather, game.wanted()))

func _process(delta: float) -> void:
	if not active or _pending:
		return
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = 0.2
	_refresh()

func _refresh() -> void:
	if _label == null or _marker == null:
		return
	var show := active and not _pending and game != null and game.player != null and progress < SITES.size()
	_label.visible = show
	_marker.hide()
	if not show:
		return
	var pp: Vector3 = game.player.global_position
	var site: Dictionary = SITES[progress]
	var distance := distance_to_site(progress, pp)
	var hint := "[O] Tomar postal" if can_record(pp) else "Viaje rápido: [M], luego [%d]" % int(site["map"])
	_label.text = "POSTALES %d/%d · %s\n%d m · %s" % [progress + 1, SITES.size(), str(site["name"]), roundi(distance), hint]
	if distance <= 100.0:
		var point: Vector3 = site["pos"]
		point.y += 2.3
		_marker.global_position = point
		_marker.show()
