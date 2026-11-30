extends CanvasLayer

const CITY := "res://radio_city/main.tscn"
var previous := ""
var switcher := Button.new()

func _ready() -> void:
	layer = 90
	add_child(switcher)
	switcher.text = "Astilleros Ámbar  [F7]"
	switcher.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	switcher.offset_left = -152
	switcher.offset_right = -12
	switcher.pressed.connect(travel)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F7:
		travel()
		get_viewport().set_input_as_handled()

func travel() -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	if scene.scene_file_path == CITY:
		if get_tree().change_scene_to_file(previous) == OK:
			switcher.text = "Astilleros Ámbar  [F7]"
	else:
		previous = scene.scene_file_path
		if get_tree().change_scene_to_file(CITY) == OK:
			switcher.text = "Volver  [F7]"
