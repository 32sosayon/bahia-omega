class_name BlockCatalogUI
extends CanvasLayer
## Mouse and keyboard access to the actual build palette. No network or resource import.

signal picked(index: int)
var _last_mouse_mode: Input.MouseMode
var _grid: GridContainer
var _buttons: Array[Button] = []

func _ready() -> void:
	layer = 62
	hide()
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(560, 320)
	center.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	panel.add_child(margin)
	var column := VBoxContainer.new()
	margin.add_child(column)
	var title := Label.new()
	title.text = "Catálogo de construcción · 84 bloques"
	title.add_theme_font_size_override("font_size", 23)
	column.add_child(title)
	var hint := Label.new()
	hint.text = "Elige un bloque. Clic derecho coloca; clic izquierdo quita."
	column.add_child(hint)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(530, 245)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	_grid = GridContainer.new()
	_grid.columns = 3
	scroll.add_child(_grid)
	var ids := Blocks.build_palette()
	for i in ids.size():
		var id := ids[i]
		var button := Button.new()
		button.text = Blocks.NAMES[id]
		button.custom_minimum_size = Vector2(168, 29)
		button.clip_text = true
		button.pressed.connect(_pick.bind(i))
		_grid.add_child(button)
		_buttons.append(button)
	var close_button := Button.new()
	close_button.text = "Volver · Esc"
	close_button.pressed.connect(close)
	column.add_child(close_button)

func toggle(selected: int) -> void:
	if visible:
		close()
	else:
		_last_mouse_mode = Input.mouse_mode
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		show()
		_buttons[clampi(selected, 0, _buttons.size() - 1)].grab_focus()

func close() -> void:
	if visible:
		hide()
		Input.mouse_mode = _last_mouse_mode

func _pick(index: int) -> void:
	picked.emit(index)
	close()
