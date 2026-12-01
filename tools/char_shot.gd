extends SceneTree
## Captura del personaje de cerca: godot --path . --script tools/char_shot.gd -- salida.png [modo]
## Genera una imagen con el jugador de frente en varias poses (idle, walk, run, aim).

var h: Array[Humanoid] = []
var frames := 0
var out_path := "char_shot.png"

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_path = args[0]
	root.size = Vector2i(1280, 540)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.55, 0.45, 0.6)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.7, 0.7, 0.75)
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, -30, 0)
	root.add_child(sun)
	var modes := ["idle", "walk", "run", "aim"]
	for i in modes.size():
		var hm := Humanoid.new()
		root.add_child(hm)
		hm.build_from(Humanoid.player_look())
		hm.position = Vector3((i - 1.5) * 1.1, 0, 0)
		hm.rotation.y = 0.35   # casi de frente a la camara (mira a +Z)
		h.append(hm)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 1.55, 2.3)
	cam.fov = 30
	root.add_child(cam)
	cam.look_at_from_position(cam.position, Vector3(0, 1.45, 0))
	cam.make_current()

func _process(delta: float) -> bool:
	frames += 1
	var modes := ["idle", "walk", "run", "aim"]
	var spd := [0.0, 2.6, 6.0, 0.0]
	for i in h.size():
		h[i].animate(delta, spd[i], modes[i], {"pitch": 0.1})
	if frames == 40:
		var img := root.get_texture().get_image()
		img.save_png(out_path)
		print("[char_shot] guardado ", out_path)
		quit()
	return false
