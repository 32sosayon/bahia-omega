class_name LifeSystems
extends Node
## Capa de vida estilo GTA 6 / Sims: tiendas, atracos, banco, mineria, crafteo, pesca, mascotas,
## portales DMT, arena de choques, misiones con lore, ayudas de dificultad y gaviotas.
## Teclas: B tienda | R atracar (mantener) | Q minar (mantener) | Z pescar | I inventario/crafteo
##         J diario | P mascota | F6 viaje DMT | F2 arena de choques

var game: Node3D

const WEAPON_SHOP := [
	{"name": "Katana", "slot": 1, "price": 700},
	{"name": "Micro Uzi", "slot": 3, "price": 600},
	{"name": "Escopeta", "slot": 4, "price": 900},
	{"name": "AK-47", "slot": 5, "price": 1800},
	{"name": "Granada", "slot": 6, "price": 400},
	{"name": "RPG", "slot": 7, "price": 4500},
]
const SELL_PRICES := {
	"Sardina": 25, "Atun": 70, "Pargo": 110, "Pez espada": 320, "Tiburon": 900,
	"Hierro": 30, "Carbon": 15, "Oro": 120, "Diamante": 400, "Lingote": 110, "Joya": 1500,
}
const RECIPES := [
	{"name": "Lingote", "need": {"Hierro": 3}, "give": "Lingote"},
	{"name": "Botiquin", "need": {"Pescado": 2, "Carbon": 1}, "give": "Botiquin"},
	{"name": "Chaleco", "need": {"Lingote": 2, "Carbon": 1}, "give": "Chaleco"},
	{"name": "Joya", "need": {"Oro": 2, "Diamante": 1}, "give": "Joya"},
	{"name": "Cana mejorada", "need": {"Lingote": 1, "Sardina": 2}, "give": "Cana mejorada"},
]
const FISH_TABLE := [
	["Sardina", 0.42], ["Atun", 0.28], ["Pargo", 0.18], ["Pez espada", 0.09], ["Tiburon", 0.03],
]
const CHAPTERS := [
	{"t": "Cap. 1 - Apagon en Bahia Omega", "goal": "Compra un arma en Ammu-Nation [B]", "key": "bought",
	 "lore": "1986. Una noche el apagon se comio la bahia. Tu tio 'Vice' desaparecio dejando solo una llave y una deuda."},
	{"t": "Cap. 2 - La deuda", "goal": "Atraca una tienda 24/7 [R mantenido, con arma]", "key": "robbed",
	 "lore": "El prestamista Don Leonida quiere 20.000 dolares antes del amanecer. Empieza por el efectivo de las tiendas."},
	{"t": "Cap. 3 - Bajo tierra", "goal": "Mina 6 minerales [Q mantenido en las rocas]", "key": "mined",
	 "lore": "En las cuevas bajo Grove hay oro que tu tio escondio. Un pico y paciencia."},
	{"t": "Cap. 4 - Taller", "goal": "Craftea algo [I -> numero]", "key": "crafted",
	 "lore": "Con lingotes y carbon se hace de todo: chalecos, joyas, canas. Los viejos del muelle lo saben."},
	{"t": "Cap. 5 - El muelle", "goal": "Pesca 3 peces [Z cerca del mar]", "key": "fished",
	 "lore": "'El mar guarda lo que la tierra olvida', decia tu tio. Algo grande rondaba la bahia."},
	{"t": "Cap. 6 - La Entidad", "goal": "Cruza un portal [anillo violeta o F6]", "key": "tripped",
	 "lore": "Un anillo aparecio tras el apagon. Dentro, una voz: 'No eres el primero. Tu tio tampoco volvio igual.'"},
	{"t": "Cap. 7 - Compania", "goal": "Adopta una mascota [P]", "key": "pet",
	 "lore": "Nadie sobrevive solo en Omega. Un amigo de cuatro patas te cuidara la espalda."},
	{"t": "Cap. 8 - El golpe", "goal": "Atraca el Banco Omega [R mantenido 12 s]", "key": "bank",
	 "lore": "La boveda guarda la llave de tu tio. Tres estrellas de policia y una sola oportunidad."},
	{"t": "Epilogo - Rey de Omega", "goal": "Reune 20.000 dolares", "key": "rich",
	 "lore": "Pagas la deuda, abres la caja y dentro hay una foto: tu tio, sonriendo, en un portal. Continuara..."},
]
const ENTITY_LINES := [
	"No eres el primero en llegar aqui.",
	"El tiempo es una puerta. Todas las puertas se abren por dentro.",
	"Tu tio dejo algo para ti. Sigue la luz violeta.",
	"Respira. Todo esto ya ocurrio, y volvera a ocurrir.",
]

var inv: Dictionary = {"Botiquin": 1}
var owned_slots: Dictionary = {0: true, 2: true, 8: true}
var flags: Dictionary = {}
var chapter: int = 0
var mined_count: int = 0
var fish_count: int = 0

var _layer: CanvasLayer
var _prompt: Label
var _panel: PanelContainer
var _panel_label: Label
var _bar: ProgressBar
var _menu: String = ""
var _shop_type: String = ""
var _spawned: bool = false
var _markers: Array = []
var interiors: Node = null   # interiors.gd (entrar a tiendas/banco)
var _ores: Array = []
var _portals: Array = []
var _rng := RandomNumberGenerator.new()
var _hold_t: float = 0.0
var _hold_target: Dictionary = {}
var _fish_state: int = 0
var _fish_t: float = 0.0
var _last_health: float = 100.0
var _since_hurt: float = 99.0
var _pet: Node3D = null
var _pet_kind: int = 0
var _pet_loyal: int = 0
var _pet_legs: Array = []
var _pet_bark_t: float = 0.0
var _gulls: Array = []
var _trip_t: float = -1.0
var _trip_len: float = 22.0
var _trip_mat: ShaderMaterial
var _trip_rect: ColorRect
var _trip_audio: AudioStreamPlayer
var _trip_line_i: int = 0
var _trip_dest: int = -1
var _crash_nodes: Array = []
var _tick: float = 0.0
var _spd_prev: float = 0.0
var _spd_t: float = 0.0
var _ccam_t: float = -1.0
var _ccam_pos := Vector3.ZERO
var _death_t: float = -1.0
var _death_style: int = 0
var _death_pos := Vector3.ZERO
var _body_rest := Vector3.ZERO
var _chaos_t: float = 0.0
var _chaos_kind: int = -1
var _chaos_acc: float = 0.0
var _meteors: Array = []
const CHAOS_NAMES := ["LLUVIA DE METEORITOS", "LLUVIA DE CAJAS GIGANTES", "GRAVEDAD LUNAR"]
var _clock: float = 0.0

func _ready() -> void:
	_rng.seed = 1986
	_build_ui()
	_build_trip()

# ------------------------------------------------------------------ UI
func _build_ui() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 30
	add_child(_layer)
	_prompt = Label.new()
	_prompt.add_theme_font_size_override("font_size", 22)
	_prompt.add_theme_color_override("font_color", Color(1, 0.95, 0.5))
	_prompt.add_theme_color_override("font_outline_color", Color.BLACK)
	_prompt.add_theme_constant_override("outline_size", 8)
	_prompt.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt.position = Vector2(-340, -150)
	_prompt.size = Vector2(680, 40)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_layer.add_child(_prompt)
	_bar = ProgressBar.new()
	_bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_bar.position = Vector2(-150, -112)
	_bar.size = Vector2(300, 18)
	_bar.max_value = 1.0
	_bar.show_percentage = false
	_bar.visible = false
	_layer.add_child(_bar)
	_panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.02, 0.12, 0.88)
	sb.border_color = Color(1.0, 0.18, 0.56)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(16)
	_panel.add_theme_stylebox_override("panel", sb)
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.position = Vector2(-300, -220)
	_panel.visible = false
	_panel_label = Label.new()
	_panel_label.add_theme_font_size_override("font_size", 20)
	_panel_label.custom_minimum_size = Vector2(600, 0)
	_panel_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_panel.add_child(_panel_label)
	_layer.add_child(_panel)

func _build_trip() -> void:
	var sh := Shader.new()
	sh.code = """
shader_type canvas_item;
uniform sampler2D scr : hint_screen_texture, filter_linear;
uniform float k = 0.0;
uniform float t = 0.0;
vec3 hue(vec3 c, float h) {
	float cs = cos(h); float sn = sin(h);
	mat3 m = mat3(
		vec3(0.299 + 0.701*cs + 0.168*sn, 0.587 - 0.587*cs + 0.330*sn, 0.114 - 0.114*cs - 0.497*sn),
		vec3(0.299 - 0.299*cs - 0.328*sn, 0.587 + 0.413*cs + 0.035*sn, 0.114 - 0.114*cs + 0.292*sn),
		vec3(0.299 - 0.300*cs + 1.250*sn, 0.587 - 0.588*cs - 1.050*sn, 0.114 + 0.886*cs - 0.203*sn));
	return clamp(m * c, 0.0, 1.0);
}
void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 p = uv - 0.5;
	float r = length(p);
	float a = atan(p.y, p.x);
	float seg = 6.0 + floor(k * 6.0);
	float aa = abs(mod(a + t * 0.15, 6.2831853 / seg) - 3.14159265 / seg);
	vec2 kp = vec2(cos(aa), sin(aa)) * r * (1.0 + 0.25 * sin(t * 0.7));
	vec2 w = uv + (vec2(sin(uv.y * 18.0 + t * 2.0), cos(uv.x * 16.0 - t * 1.7)) * 0.014 + (kp - p) * 0.85) * k;
	vec3 c = vec3(texture(scr, w + vec2(0.006 * k, 0.0)).r, texture(scr, w).g, texture(scr, w - vec2(0.006 * k, 0.0)).b);
	float f = sin(r * 34.0 - t * 3.0 + a * seg) * 0.5 + 0.5;
	vec3 col = mix(c, c * vec3(0.7, 0.3, 1.0) + vec3(f * 0.5, 0.2 * f, 0.7 * (1.0 - f)), k * 0.75);
	col = hue(col, t * 0.5 * k);
	col += (0.18 * k) * vec3(sin(t + r * 22.0), sin(t * 1.3 + r * 19.0), sin(t * 0.7 + r * 25.0));
	COLOR = vec4(col, 1.0);
}
"""
	_trip_mat = ShaderMaterial.new()
	_trip_mat.shader = sh
	_trip_rect = ColorRect.new()
	_trip_rect.material = _trip_mat
	_trip_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_trip_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_trip_rect.visible = false
	_layer.add_child(_trip_rect)
	_trip_audio = AudioStreamPlayer.new()
	_trip_audio.stream = _make_drone()
	_trip_audio.volume_db = -80.0
	add_child(_trip_audio)

func _make_drone() -> AudioStreamWAV:
	var rate := 22050
	var n := rate * 6
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var tt: float = float(i) / float(rate)
		var s: float = sin(TAU * 98.0 * tt) * 0.35 + sin(TAU * 99.7 * tt) * 0.35 \
			+ sin(TAU * 196.0 * tt + sin(tt * TAU / 6.0 * 3.0) * 2.0) * 0.18 \
			+ sin(TAU * 523.0 * tt) * 0.05 * (0.5 + 0.5 * sin(TAU * tt / 6.0 * 2.0))
		data.encode_s16(i * 2, int(clampf(s * 0.8, -1.0, 1.0) * 30000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = data
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_begin = 0
	w.loop_end = n
	return w

func _show_panel(txt: String) -> void:
	_panel_label.text = txt
	_panel.visible = true

func _close_menu() -> void:
	_menu = ""
	_panel.visible = false

# ------------------------------------------------------------------ world spawn
func _find_spot(base: Vector3, rmin: float, rmax: float, avoid: Array) -> Vector3:
	for i in 60:
		var a: float = _rng.randf() * TAU
		var d: float = _rng.randf_range(rmin, rmax)
		var x: float = base.x + cos(a) * d
		var z: float = base.z + sin(a) * d
		var gy: float = game._ground_at(x, z)
		if gy < -12.0 or absf(gy - base.y) > 2.2:
			continue
		var ok := true
		for q in avoid:
			if Vector2(x - q.x, z - q.z).length() < 16.0:
				ok = false
				break
		if ok:
			return Vector3(x, gy, z)
	return Vector3(base.x + rmin, base.y, base.z + rmin)

func _spawn_world() -> void:
	_spawned = true
	var base: Vector3 = game.player.global_position
	var used: Array = []
	var defs := [
		{"type": "gun", "name": "AMMU-NATION", "col": Color(1.0, 0.45, 0.1), "r": [18.0, 40.0]},
		{"type": "store", "name": "24/7  [R] atracar  [B] vender", "col": Color(0.0, 1.0, 0.55), "r": [26.0, 60.0]},
		{"type": "store", "name": "24/7  [R] atracar  [B] vender", "col": Color(0.0, 1.0, 0.55), "r": [70.0, 130.0]},
		{"type": "bank", "name": "BANCO OMEGA  [R] 12s", "col": Color(1.0, 0.85, 0.2), "r": [60.0, 110.0]},
		{"type": "dock", "name": "MUELLE / PESCA  [Z]", "col": Color(0.1, 0.8, 1.0), "r": [40.0, 100.0]},
	]
	for d in defs:
		var p: Vector3 = _find_spot(base, d["r"][0], d["r"][1], used)
		used.append(p)
		_add_marker(p, d["type"], d["name"], d["col"])
	for i in 12:
		var op: Vector3 = _find_spot(base, 20.0, 150.0, [])
		_add_ore(op)
	var pp: Vector3 = _find_spot(base, 14.0, 30.0, used)
	used.append(pp)
	_add_portal(pp)
	var pp2: Vector3 = _find_spot(base, 90.0, 160.0, used)
	_add_portal(pp2)
	for i in 5:
		var g := _make_gull()
		add_child(g)
		_gulls.append({"n": g, "a": _rng.randf() * TAU, "r": _rng.randf_range(18.0, 34.0), "h": _rng.randf_range(11.0, 20.0), "s": _rng.randf_range(0.25, 0.5)})
	game.toast("Nuevo: [B] tienda  [R] atracar  [Q] minar  [Z] pescar  [I] craft  [J] diario  [P] mascota  [F6] portal  [F2] crash")

func _emissive(col: Color, e: float = 2.2) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col.darkened(0.3)
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = e
	return m

func _add_marker(p: Vector3, type: String, label: String, col: Color) -> void:
	var root := Node3D.new()
	add_child(root)
	root.global_position = p
	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(5.0, 3.2, 3.6)
	bm.material = _emissive(col, 0.9)
	body.mesh = bm
	body.position.y = 1.6
	root.add_child(body)
	var roof := MeshInstance3D.new()
	var rm := BoxMesh.new()
	rm.size = Vector3(5.4, 0.3, 4.0)
	rm.material = _emissive(col, 3.0)
	roof.mesh = rm
	roof.position.y = 3.3
	root.add_child(roof)
	var beam := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.25
	cm.bottom_radius = 0.25
	cm.height = 60.0
	var bmat := StandardMaterial3D.new()
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.albedo_color = Color(col.r, col.g, col.b, 0.35)
	cm.material = bmat
	beam.mesh = cm
	beam.position.y = 30.0
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(beam)
	var lbl := Label3D.new()
	lbl.text = label
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 56
	lbl.pixel_size = 0.012
	lbl.modulate = col
	lbl.outline_size = 12
	lbl.no_depth_test = true
	lbl.position.y = 5.2
	root.add_child(lbl)
	var lt := OmniLight3D.new()
	lt.light_color = col
	lt.light_energy = 2.5
	lt.omni_range = 16.0
	lt.position.y = 4.0
	root.add_child(lt)
	var clerk := _make_figure(Color(0.9, 0.7, 0.55), col)
	clerk.position = Vector3(0, 0, 2.6)
	root.add_child(clerk)
	_markers.append({"pos": p, "type": type, "name": label, "cool": 0.0, "node": root})

func _make_figure(skin: Color, shirt: Color) -> Node3D:
	var n := Node3D.new()
	var b := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.28
	cap.height = 1.2
	var sm := StandardMaterial3D.new()
	sm.albedo_color = shirt
	cap.material = sm
	b.mesh = cap
	b.position.y = 0.95
	n.add_child(b)
	var h := MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = 0.22
	sp.height = 0.44
	var hm := StandardMaterial3D.new()
	hm.albedo_color = skin
	sp.material = hm
	h.mesh = sp
	h.position.y = 1.78
	n.add_child(h)
	return n

func _add_ore(p: Vector3) -> void:
	var kinds := [["Hierro", Color(0.62, 0.62, 0.68), 0.5], ["Carbon", Color(0.12, 0.12, 0.14), 0.3], ["Oro", Color(1.0, 0.8, 0.15), 0.15], ["Diamante", Color(0.3, 0.95, 1.0), 0.05]]
	var roll: float = _rng.randf()
	var acc: float = 0.0
	var kind: Array = kinds[0]
	for k in kinds:
		acc += float(k[2])
		if roll <= acc:
			kind = k
			break
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.4, 1.2, 1.3)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.32, 0.3, 0.3)
	bm.material = m
	mi.mesh = bm
	add_child(mi)
	mi.global_position = p + Vector3(0, 0.55, 0)
	mi.rotation.y = _rng.randf() * TAU
	for i in 5:
		var c := MeshInstance3D.new()
		var cm := BoxMesh.new()
		cm.size = Vector3.ONE * _rng.randf_range(0.22, 0.38)
		cm.material = _emissive(kind[1], 1.2)
		c.mesh = cm
		c.position = Vector3(_rng.randf_range(-0.6, 0.6), _rng.randf_range(-0.2, 0.6), 0.66)
		c.rotation = Vector3(_rng.randf() * 3, _rng.randf() * 3, 0)
		mi.add_child(c)
	_ores.append({"node": mi, "pos": p, "kind": str(kind[0]), "alive": true, "respawn": 0.0})

func _add_portal(p: Vector3) -> void:
	var root := Node3D.new()
	add_child(root)
	root.global_position = p + Vector3(0, 1.9, 0)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 1.5
	tm.outer_radius = 1.85
	tm.material = _emissive(Color(0.7, 0.2, 1.0), 4.0)
	ring.mesh = tm
	ring.rotation.x = PI / 2.0
	root.add_child(ring)
	var disc := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(3.1, 3.1)
	var sm := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add;
void fragment() {
	vec2 p = UV - 0.5;
	float r = length(p) * 2.0;
	float a = atan(p.y, p.x);
	float s = sin(a * 5.0 + r * 12.0 - TIME * 3.0) * 0.5 + 0.5;
	float m = smoothstep(1.0, 0.85, r);
	ALBEDO = mix(vec3(0.5, 0.05, 1.0), vec3(0.0, 1.0, 0.9), s) * (1.2 - r * 0.5);
	ALPHA = m * (0.55 + 0.35 * s);
}
"""
	sm.shader = sh
	qm.material = sm
	disc.mesh = qm
	root.add_child(disc)
	var lt := OmniLight3D.new()
	lt.light_color = Color(0.7, 0.2, 1.0)
	lt.light_energy = 4.0
	lt.omni_range = 18.0
	root.add_child(lt)
	var lbl := Label3D.new()
	lbl.text = "PORTAL"
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.pixel_size = 0.012
	lbl.font_size = 56
	lbl.modulate = Color(0.85, 0.5, 1.0)
	lbl.no_depth_test = true
	lbl.position.y = 2.7
	root.add_child(lbl)
	_portals.append({"node": root, "pos": p})

func _make_gull() -> Node3D:
	var n := Node3D.new()
	var body := MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = 0.2
	sp.height = 0.55
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.96, 0.96, 0.98)
	sp.material = m
	body.mesh = sp
	n.add_child(body)
	for sgn in [-1.0, 1.0]:
		var w := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.9, 0.04, 0.3)
		bm.material = m
		w.mesh = bm
		w.position.x = sgn * 0.5
		w.set_meta("side", sgn)
		n.add_child(w)
	return n

# ------------------------------------------------------------------ pets
func _spawn_pet() -> void:
	if _pet != null:
		_pet.queue_free()
	_pet_legs.clear()
	var dog: bool = _pet_kind == 0
	var col: Color = Color(0.65, 0.42, 0.22) if dog else Color(0.3, 0.3, 0.34)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	var n := Node3D.new()
	var sc: float = 1.0 if dog else 0.7
	var body := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.2 * sc
	cap.height = 0.9 * sc
	cap.material = mat
	body.mesh = cap
	body.rotation.x = PI / 2.0
	body.position.y = 0.5 * sc
	n.add_child(body)
	var head := MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = 0.19 * sc
	sp.height = 0.38 * sc
	sp.material = mat
	head.mesh = sp
	head.position = Vector3(0, 0.72 * sc, 0.5 * sc)
	n.add_child(head)
	for sx in [-0.09, 0.09]:
		var ear := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.0
		cm.bottom_radius = 0.07 * sc
		cm.height = (0.18 if dog else 0.22) * sc
		cm.material = mat
		ear.mesh = cm
		ear.position = Vector3(sx * sc * 1.3, 0.92 * sc, 0.5 * sc)
		n.add_child(ear)
	var tail := MeshInstance3D.new()
	var tc := CylinderMesh.new()
	tc.top_radius = 0.03 * sc
	tc.bottom_radius = 0.05 * sc
	tc.height = 0.45 * sc
	tc.material = mat
	tail.mesh = tc
	tail.position = Vector3(0, 0.62 * sc, -0.55 * sc)
	tail.rotation.x = -0.9
	n.add_child(tail)
	n.set_meta("tail", tail)
	for lx in [-0.12, 0.12]:
		for lz in [-0.3, 0.3]:
			var leg := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.08, 0.34, 0.08) * sc
			bm.material = mat
			leg.mesh = bm
			leg.position = Vector3(lx * sc, 0.17 * sc, lz * sc)
			n.add_child(leg)
			_pet_legs.append(leg)
	add_child(n)
	_pet = n
	var pp: Vector3 = game.player.global_position
	_pet.global_position = pp + Vector3(1.5, 0, 1.5)

func _update_pet(delta: float) -> void:
	if _pet == null or not is_instance_valid(_pet):
		return
	var pl: Node3D = game.player
	var to: Vector3 = pl.global_position - _pet.global_position
	to.y = 0.0
	var d: float = to.length()
	var moving := false
	if d > 3.2:
		var sp: float = minf(8.5, 2.0 + d * 1.4)
		var step: Vector3 = to.normalized() * sp * delta
		_pet.global_position += step
		_pet.rotation.y = lerp_angle(_pet.rotation.y, atan2(to.x, to.z), minf(1.0, delta * 8.0))
		moving = true
	if d > 40.0:
		_pet.global_position = pl.global_position + Vector3(1.5, 0, 1.5)
	var gy: float = game._ground_at(_pet.global_position.x, _pet.global_position.z)
	if gy > -12.0:
		_pet.global_position.y = lerpf(_pet.global_position.y, gy, minf(1.0, delta * 12.0))
	var ph: float = _clock * 12.0
	for i in _pet_legs.size():
		var leg: Node3D = _pet_legs[i]
		leg.rotation.x = sin(ph + float(i % 2) * PI) * 0.7 if moving else 0.0
	var tail: Node3D = _pet.get_meta("tail")
	tail.rotation.z = sin(_clock * (14.0 if _pet_loyal > 0 else 6.0)) * 0.5
	_pet_bark_t -= delta
	if _pet_kind == 0 and game.wanted() >= 1 and _pet_bark_t <= 0.0:
		_pet_bark_t = 6.0
		game.toast("Tu perro ladra: ¡la policia te busca!")
		game.play_sfx("horn", -16.0, 1.9)

# ------------------------------------------------------------------ input
func _unhandled_input(ev: InputEvent) -> void:
	if not (ev is InputEventKey) or not ev.pressed or ev.echo or not _spawned:
		return
	var k: int = ev.physical_keycode
	if _menu != "" and (k >= KEY_1 and k <= KEY_9):
		_menu_choice(k - KEY_1)
		get_viewport().set_input_as_handled()
		return
	match k:
		KEY_ESCAPE:
			if _menu != "":
				_close_menu()
				get_viewport().set_input_as_handled()
		KEY_B:
			var m: Dictionary = _nearest_marker(7.0)
			if m.is_empty() and interiors != null and interiors.inside:
				m = interiors._marker   # dentro del local también se compra/vende
			if m.is_empty():
				game.toast("Acercate a una tienda para comprar o vender [B]")
			elif _menu == "shop":
				_close_menu()
			else:
				_shop_type = str(m["type"])
				_menu = "shop"
				_refresh_shop()
		KEY_I:
			if _menu == "inv":
				_close_menu()
			else:
				_menu = "inv"
				_refresh_inv()
		KEY_J:
			if _menu == "diary":
				_close_menu()
			else:
				_menu = "diary"
				_refresh_diary()
		KEY_Z:
			_fish_press()
		KEY_P:
			_pet_press()
		KEY_F6:
			_start_trip(-1)
		KEY_F2:
			_spawn_crash_arena()
		KEY_F3:
			_start_chaos(-1)
		KEY_F4:
			summon_dragon()

func _nearest_marker(r: float) -> Dictionary:
	var pp: Vector3 = game.player.global_position
	var best: Dictionary = {}
	var bd: float = r
	for m in _markers:
		var d: float = Vector2(pp.x - m["pos"].x, pp.z - m["pos"].z).length()
		if d < bd:
			bd = d
			best = m
	return best

func _menu_choice(i: int) -> void:
	if _menu == "shop":
		_shop_choice(i)
	elif _menu == "inv":
		_inv_choice(i)

# ------------------------------------------------------------------ shops
func _refresh_shop() -> void:
	var t := "=== %s ===   Dinero: $%d\n\n" % ["AMMU-NATION" if _shop_type == "gun" else "TIENDA 24/7", game.cash]
	if _shop_type == "gun":
		for i in WEAPON_SHOP.size():
			var w: Dictionary = WEAPON_SHOP[i]
			var own: bool = owned_slots.has(int(w["slot"]))
			t += "[%d] %s  %s\n" % [i + 1, w["name"], "(TUYA)" if own else "$%d" % int(w["price"])]
		t += "[7] Chaleco antibalas $300\n[8] Botiquin $150\n"
	else:
		t += "[1] Vender todo (peces, minerales, joyas)\n[2] Comprar botiquin $150\n[3] Comprar pescado cebo (3x Sardina) $60\n"
	t += "\n[Esc] salir"
	_show_panel(t)

func _shop_choice(i: int) -> void:
	if _shop_type == "gun":
		if i < WEAPON_SHOP.size():
			var w: Dictionary = WEAPON_SHOP[i]
			var s: int = int(w["slot"])
			if owned_slots.has(s):
				game.toast("Ya tienes " + str(w["name"]))
			elif game.cash >= int(w["price"]):
				game.cash -= int(w["price"])
				owned_slots[s] = true
				flags["bought"] = true
				game.play_sfx("cash", -7.0, 1.0)
				game.toast("Compraste " + str(w["name"]))
			else:
				game.toast("No te alcanza el dinero")
		elif i == 6:
			_buy_item("Chaleco", 300)
		elif i == 7:
			_buy_item("Botiquin", 150)
	else:
		if i == 0:
			var total := 0
			for item in inv.keys().duplicate():
				if SELL_PRICES.has(item):
					total += int(SELL_PRICES[item]) * int(inv[item])
					inv.erase(item)
			if inv.has("Pescado"):
				total += 40 * int(inv["Pescado"])
				inv.erase("Pescado")
			if total > 0:
				game.cash += total
				game.play_sfx("cash", -6.0, 1.1)
				game.toast("Vendiste todo por $%d" % total)
			else:
				game.toast("No tienes nada que vender")
		elif i == 1:
			_buy_item("Botiquin", 150)
		elif i == 2:
			if game.cash >= 60:
				game.cash -= 60
				inv["Sardina"] = int(inv.get("Sardina", 0)) + 3
				game.toast("+3 Sardina")
	_refresh_shop()

func _buy_item(item: String, price: int) -> void:
	if game.cash < price:
		game.toast("No te alcanza el dinero")
		return
	game.cash -= price
	game.play_sfx("cash", -7.0, 1.0)
	if item == "Chaleco":
		game.player.armor = 100.0
		game.toast("Chaleco al 100%")
	else:
		inv[item] = int(inv.get(item, 0)) + 1
		game.toast("+1 " + item)

# ------------------------------------------------------------------ inventory / crafting
func _can_craft(r: Dictionary) -> bool:
	for k in r["need"]:
		var have: int = int(inv.get(k, 0))
		if k == "Pescado":
			have = _fish_total()
		if have < int(r["need"][k]):
			return false
	return true

func _fish_total() -> int:
	var n := 0
	for f in FISH_TABLE:
		n += int(inv.get(f[0], 0))
	return n

func _refresh_inv() -> void:
	var t := "=== INVENTARIO ===   $%d\n" % game.cash
	var any := false
	for k in inv.keys():
		t += "%s x%d   " % [k, inv[k]]
		any = true
	if not any:
		t += "(vacio)"
	t += "\n\n=== CRAFTEO ===\n"
	for i in RECIPES.size():
		var r: Dictionary = RECIPES[i]
		var need := ""
		for k in r["need"]:
			need += "%dx %s " % [r["need"][k], k]
		t += "[%d] %s  <-  %s%s\n" % [i + 1, r["name"], need, "" if _can_craft(r) else " (faltan)"]
	t += "[6] Usar Botiquin (+60 vida)\n[7] Usar Chaleco (si tienes)\n\n[Esc] cerrar"
	_show_panel(t)

func _inv_choice(i: int) -> void:
	if i < RECIPES.size():
		var r: Dictionary = RECIPES[i]
		if _can_craft(r):
			for k in r["need"]:
				var left: int = int(r["need"][k])
				if k == "Pescado":
					for f in FISH_TABLE:
						var h: int = int(inv.get(f[0], 0))
						var take: int = mini(h, left)
						if take > 0:
							inv[f[0]] = h - take
							left -= take
				else:
					inv[k] = int(inv.get(k, 0)) - left
					if int(inv[k]) <= 0:
						inv.erase(k)
			inv[r["give"]] = int(inv.get(r["give"], 0)) + 1
			flags["crafted"] = true
			game.play_sfx("ui", -6.0, 1.2)
			game.toast("Crafteaste: " + str(r["give"]))
		else:
			game.toast("Te faltan materiales")
	elif i == 5:
		if int(inv.get("Botiquin", 0)) > 0:
			inv["Botiquin"] = int(inv["Botiquin"]) - 1
			game.player.health = minf(100.0, game.player.health + 60.0)
			game.toast("Botiquin usado")
	elif i == 6:
		if int(inv.get("Chaleco", 0)) > 0:
			inv["Chaleco"] = int(inv["Chaleco"]) - 1
			game.player.armor = 100.0
			game.toast("Chaleco puesto")
	_refresh_inv()

func _refresh_diary() -> void:
	var t := "=== DIARIO ===\n"
	for i in mini(chapter + 1, CHAPTERS.size()):
		var c: Dictionary = CHAPTERS[i]
		t += "\n%s%s\n%s\n" % [c["t"], "  [HECHO]" if i < chapter else "", c["lore"]]
		if i == chapter:
			t += ">> OBJETIVO: %s\n" % c["goal"]
	_show_panel(t + "\n[J] cerrar")

# ------------------------------------------------------------------ fishing
func _near_water() -> bool:
	var pp: Vector3 = game.player.global_position
	for d in [8.0, 16.0, 26.0]:
		for i in 8:
			var a: float = float(i) * TAU / 8.0
			if game._ground_at(pp.x + cos(a) * d, pp.z + sin(a) * d) < -12.5:
				return true
	return false

func _fish_press() -> void:
	if game.player.car != null:
		return
	if _fish_state == 0:
		if not _near_water():
			game.toast("Necesitas estar cerca del mar para pescar")
			return
		_fish_state = 1
		_fish_t = _rng.randf_range(2.0, 5.0) * (0.6 if inv.has("Cana mejorada") else 1.0)
		game.toast("Lanzaste la cana... espera")
	elif _fish_state == 1:
		_fish_state = 0
		game.toast("Tiraste muy pronto, se escapo")
	elif _fish_state == 2:
		_fish_state = 0
		var roll: float = _rng.randf()
		var acc := 0.0
		var got := "Sardina"
		for f in FISH_TABLE:
			acc += float(f[1])
			if roll <= acc:
				got = str(f[0])
				break
		inv[got] = int(inv.get(got, 0)) + 1
		fish_count += 1
		if fish_count >= 3:
			flags["fished"] = true
		game.play_sfx("ui", -6.0, 0.9)
		game.toast("Pescaste: %s (vendelo en una 24/7)" % got)

func _update_fish(delta: float) -> void:
	if _fish_state == 1:
		_fish_t -= delta
		if _fish_t <= 0.0:
			_fish_state = 2
			_fish_t = 1.3
			game.toast("¡PICO! Pulsa Z ya")
			game.play_sfx("ui", -4.0, 1.6)
	elif _fish_state == 2:
		_fish_t -= delta
		if _fish_t <= 0.0:
			_fish_state = 0
			game.toast("Se escapo el pez")

func _pet_press() -> void:
	if _pet == null:
		_pet_kind = 0
		_spawn_pet()
		flags["pet"] = true
		game.toast("Adoptaste un perro. [P] otra vez: alimentar (pescado) / cambiar a gato")
	else:
		if _fish_total() > 0:
			for f in FISH_TABLE:
				if int(inv.get(f[0], 0)) > 0:
					inv[f[0]] = int(inv[f[0]]) - 1
					break
			_pet_loyal += 1
			game.toast("Alimentaste a tu mascota (lealtad %d)" % _pet_loyal)
		else:
			_pet_kind = 1 - _pet_kind
			_spawn_pet()
			game.toast("Mascota cambiada: " + ("perro" if _pet_kind == 0 else "gato"))

# ------------------------------------------------------------------ DMT trip
func _start_trip(dest: int) -> void:
	# El efecto psicodelico (shader/audio/viaje) fue retirado a peticion del usuario: el portal ahora solo teletransporta.
	if _trip_t >= 0.0:
		return
	flags["tripped"] = true
	var d2: int = dest if dest >= 0 else _rng.randi_range(0, 8)
	if game.world != null and d2 < game.world.assets.landmarks.size():
		game._teleport_to_landmark(d2)
	game.toast("Portal: viaje rapido")
	return
	_trip_t = 0.0
	_trip_dest = dest
	_trip_line_i = 0
	_trip_rect.visible = true
	_trip_audio.volume_db = -40.0
	_trip_audio.play()
	game.toast("Cruzas el portal... respira")

func _end_trip() -> void:
	_trip_t = -1.0
	_trip_rect.visible = false
	_trip_audio.stop()
	flags["tripped"] = true
	game.cash += 500
	game.toast("Despiertas. La Entidad te dejo $500 y una direccion...")
	var dest: int = _trip_dest
	if dest < 0:
		dest = _rng.randi_range(0, 8)
	if dest >= 0 and game.world != null and dest < game.world.assets.landmarks.size():
		game._teleport_to_landmark(dest)

func _update_trip(delta: float) -> void:
	if _trip_t < 0.0:
		return
	_trip_t += delta
	var u: float = _trip_t / _trip_len
	var env: float = smoothstep(0.0, 0.18, u) * (1.0 - smoothstep(0.82, 1.0, u))
	_trip_mat.set_shader_parameter("k", env)
	_trip_mat.set_shader_parameter("t", _trip_t)
	_trip_audio.volume_db = lerpf(-40.0, -8.0, env)
	_trip_audio.pitch_scale = 0.9 + 0.25 * sin(_trip_t * 0.35)
	var cam: Camera3D = game.player.cam
	if cam != null:
		cam.fov += sin(_trip_t * 1.1) * 14.0 * env
	game.player.health = 100.0
	if _trip_t > 4.0 + float(_trip_line_i) * 4.8 and _trip_line_i < ENTITY_LINES.size():
		var line: String = ENTITY_LINES[_trip_line_i]
		game.toast("ENTIDAD: " + line)
		_say_tts(line, 0.55)
		_trip_line_i += 1
	if _trip_t >= _trip_len:
		_end_trip()

func _say_tts(text: String, pitch: float = 1.0) -> void:
	var voices: PackedStringArray = DisplayServer.tts_get_voices_for_language("es")
	if voices.is_empty():
		voices = DisplayServer.tts_get_voices_for_language("en")
	if voices.is_empty():
		return
	DisplayServer.tts_speak(text, voices[0], 80, pitch, 0.85)

# ------------------------------------------------------------------ crash arena
func _spawn_crash_arena() -> void:
	for n in _crash_nodes:
		if is_instance_valid(n):
			n.queue_free()
	_crash_nodes.clear()
	var pl: Node3D = game.player
	var yaw: float = pl.get("yaw") if pl.get("yaw") != null else 0.0
	var fwd := Vector3(-sin(yaw), 0, -cos(yaw))
	var origin: Vector3 = pl.global_position + fwd * 26.0
	var gy: float = game._ground_at(origin.x, origin.z)
	if gy > -12.0:
		origin.y = gy
	var root := Node3D.new()
	add_child(root)
	root.global_position = origin
	root.rotation.y = atan2(fwd.x, fwd.z)
	_crash_nodes.append(root)
	var ramp := StaticBody3D.new()
	var rm := MeshInstance3D.new()
	var rb := BoxMesh.new()
	rb.size = Vector3(7.0, 0.5, 14.0)
	rb.material = _emissive(Color(1.0, 0.9, 0.1), 0.8)
	rm.mesh = rb
	ramp.add_child(rm)
	var rc := CollisionShape3D.new()
	var rs := BoxShape3D.new()
	rs.size = rb.size
	rc.shape = rs
	ramp.add_child(rc)
	ramp.position = Vector3(0, 1.3, 0)
	ramp.rotation.x = deg_to_rad(-16.0)
	root.add_child(ramp)
	for ix in 6:
		for iy in 4:
			var rbdy := RigidBody3D.new()
			rbdy.mass = 35.0
			var mi := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(1.2, 1.2, 1.2)
			bm.material = _emissive(Color.from_hsv(float(ix) / 6.0, 0.85, 1.0), 0.5)
			mi.mesh = bm
			rbdy.add_child(mi)
			var cs := CollisionShape3D.new()
			var bs := BoxShape3D.new()
			bs.size = Vector3(1.2, 1.2, 1.2)
			cs.shape = bs
			rbdy.add_child(cs)
			rbdy.position = Vector3((float(ix) - 2.5) * 1.25, 0.65 + float(iy) * 1.22, 32.0)
			root.add_child(rbdy)
	var lbl := Label3D.new()
	lbl.text = "ZONA CRASH TEST - ¡Acelera por la rampa!"
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.pixel_size = 0.012
	lbl.font_size = 56
	lbl.modulate = Color(1, 0.9, 0.2)
	lbl.no_depth_test = true
	lbl.position = Vector3(0, 7, 4)
	root.add_child(lbl)
	if game.has_method("_spawn_next_vehicle"):
		game._spawn_next_vehicle()
	game.toast("Arena de choques creada: sube un coche, rampa y muro de cajas (se borra en 3 min)")
	get_tree().create_timer(180.0).timeout.connect(func():
		if is_instance_valid(root):
			root.queue_free())

# ------------------------------------------------------------------ per-frame
func _process(delta: float) -> void:
	if game == null or game.player == null:
		return
	_clock += delta
	if not _spawned:
		if game.get("_started") == true:
			_spawn_world()
		return
	_update_pet(delta)
	_update_fish(delta)
	_update_trip(delta)
	_update_crash_cam(delta)
	_update_death(delta)
	_update_chaos(delta)
	_update_gulls(delta)
	_assist(delta)
	_enforce_weapons()
	_prompt_and_hold(delta)
	_update_ores(delta)
	_check_portals()
	_tick -= delta
	if _tick <= 0.0:
		_tick = 0.5
		_check_chapter()
		if _menu == "inv":
			_refresh_inv()

func _update_gulls(delta: float) -> void:
	var pp: Vector3 = game.player.global_position
	for g in _gulls:
		g["a"] = float(g["a"]) + delta * float(g["s"])
		var n: Node3D = g["n"]
		var a: float = g["a"]
		n.global_position = pp + Vector3(cos(a) * float(g["r"]), float(g["h"]) + sin(a * 3.0), sin(a) * float(g["r"]))
		n.rotation.y = -a
		n.visible = not game.is_night_or_dusk()
		for c in n.get_children():
			if c.has_meta("side"):
				c.rotation.z = sin(_clock * 9.0) * 0.5 * float(c.get_meta("side"))

func _assist(delta: float) -> void:
	var pl = game.player
	if pl.dead:
		return
	if pl.health < _last_health:
		var lost: float = _last_health - pl.health
		pl.health = minf(100.0, pl.health + lost * 0.45)
		_since_hurt = 0.0
	_since_hurt += delta
	if _since_hurt > 5.0 and pl.health < 100.0:
		pl.health = minf(100.0, pl.health + 3.0 * delta)
	_last_health = pl.health
	if game.heat > 0.0 and not game._cop_near(pl.global_position, 30.0):
		game.heat = maxf(0.0, game.heat - 14.0 * delta)

func _enforce_weapons() -> void:
	var pl = game.player
	if not owned_slots.has(pl.slot):
		pl.slot = 2
		pl._refresh_weapon_mesh()
		game.toast("No tienes esa arma. Compra en Ammu-Nation [B]")

func _prompt_and_hold(delta: float) -> void:
	var pl = game.player
	var txt := ""
	_bar.visible = false
	if _trip_t >= 0.0 or pl.car != null:
		_prompt.text = ""
		_hold_t = 0.0
		return
	var m: Dictionary = _nearest_marker(6.5)
	var ore: Dictionary = _nearest_ore(3.2)
	if not m.is_empty():
		match str(m["type"]):
			"gun":
				txt = "AMMU-NATION: [B] comprar armas"
			"store":
				txt = "24/7: [B] vender/comprar   [R] mantener para ATRACAR"
			"bank":
				txt = "BANCO: mantén [R] 12 s para el GOLPE"
			"dock":
				txt = "MUELLE: [Z] lanzar cana (cerca del agua)"
	elif not ore.is_empty():
		txt = "Roca de %s: mantén [Q] para minar" % ore["kind"]
	if _fish_state == 1:
		txt = "Esperando que piquen..."
	elif _fish_state == 2:
		txt = "¡PICO! Pulsa [Z]"
	_prompt.text = txt
	var robbing: bool = not m.is_empty() and (m["type"] == "store" or m["type"] == "bank") and Input.is_physical_key_pressed(KEY_R)
	var mining: bool = m.is_empty() and not ore.is_empty() and Input.is_physical_key_pressed(KEY_Q)
	if robbing:
		if float(m["cool"]) > 0.0:
			_prompt.text = "Ya fue atracado, vuelve en %d s" % int(m["cool"])
			_hold_t = 0.0
			return
		if pl.slot == 8:
			_prompt.text = "Necesitas un arma en mano para amenazar"
			return
		var need: float = 12.0 if m["type"] == "bank" else 5.0
		if _hold_target != m:
			_hold_target = m
			_hold_t = 0.0
			game.add_heat(30.0 if m["type"] == "store" else 90.0)
			game.toast("¡MANOS ARRIBA! Mantén [R]... la policia vendra")
			game.play_sfx("horn", -10.0, 1.5)
		_hold_t += delta
		_bar.visible = true
		_bar.value = _hold_t / need
		if _hold_t >= need:
			_finish_robbery(m)
	elif mining:
		if _hold_target != ore:
			_hold_target = ore
			_hold_t = 0.0
		_hold_t += delta
		_bar.visible = true
		_bar.value = _hold_t / 1.6
		if _hold_t >= 1.6:
			_mine(ore)
	else:
		_hold_t = 0.0
		_hold_target = {}

func _finish_robbery(m: Dictionary) -> void:
	var loot: int
	if m["type"] == "bank":
		loot = _rng.randi_range(9000, 16000)
		game.add_heat(260.0)
		flags["bank"] = true
		game.toast("¡GOLPE AL BANCO! +$%d  — ¡HUYE, 3 estrellas!" % loot)
		m["cool"] = 400.0
	else:
		loot = _rng.randi_range(300, 900)
		game.add_heat(60.0)
		flags["robbed"] = true
		game.toast("Atraco: +$%d  ¡corre!" % loot)
		m["cool"] = 150.0
	game.cash += loot
	game.play_sfx("cash", -4.0, 0.9)
	_hold_t = 0.0
	_hold_target = {}

func _nearest_ore(r: float) -> Dictionary:
	var pp: Vector3 = game.player.global_position
	for o in _ores:
		if o["alive"] and Vector2(pp.x - o["pos"].x, pp.z - o["pos"].z).length() < r:
			return o
	return {}

func _mine(o: Dictionary) -> void:
	o["alive"] = false
	o["respawn"] = 90.0
	(o["node"] as Node3D).visible = false
	var amt: int = _rng.randi_range(1, 3)
	inv[o["kind"]] = int(inv.get(o["kind"], 0)) + amt
	mined_count += amt
	if mined_count >= 6:
		flags["mined"] = true
	game.play_sfx("ui", -5.0, 0.7)
	game.toast("+%d %s" % [amt, o["kind"]])
	_hold_t = 0.0
	_hold_target = {}

func _update_ores(delta: float) -> void:
	for o in _ores:
		if not o["alive"]:
			o["respawn"] = float(o["respawn"]) - delta
			if float(o["respawn"]) <= 0.0:
				o["alive"] = true
				(o["node"] as Node3D).visible = true
	for m in _markers:
		if float(m["cool"]) > 0.0:
			m["cool"] = float(m["cool"]) - delta

func _check_portals() -> void:
	if _trip_t >= 0.0:
		return
	var pp: Vector3 = game.player.global_position
	for p in _portals:
		var node: Node3D = p["node"]
		node.rotation.y += 0.01
		if Vector2(pp.x - p["pos"].x, pp.z - p["pos"].z).length() < 1.7 and absf(pp.y - p["pos"].y) < 3.0:
			_start_trip(-1)
			return

func _check_chapter() -> void:
	if chapter >= CHAPTERS.size():
		return
	var key: String = CHAPTERS[chapter]["key"]
	var done: bool = bool(flags.get(key, false))
	if key == "rich":
		done = game.cash >= 20000
	if done:
		game.cash += 1000
		game.toast("CAPITULO COMPLETADO: %s (+$1000)  — mira el diario [J]" % CHAPTERS[chapter]["t"])
		game.play_sfx("cash", -5.0, 1.2)
		chapter += 1
		if chapter < CHAPTERS.size():
			get_tree().create_timer(3.5).timeout.connect(func():
				game.toast(CHAPTERS[chapter]["t"] + " — " + CHAPTERS[chapter]["goal"]))


# ------------------------------------------------------------------ contexto tactil
func context_key() -> int:
	var pl = game.player
	if pl.car != null:
		return KEY_E
	var m: Dictionary = _nearest_marker(6.5)
	if not m.is_empty():
		match str(m["type"]):
			"gun":
				return KEY_B
			"store":
				return KEY_R
			"bank":
				return KEY_R
			"dock":
				return KEY_Z
	if not _nearest_ore(3.2).is_empty():
		return KEY_Q
	if _fish_state != 0:
		return KEY_Z
	if _near_water():
		return KEY_Z
	return KEY_E

func menu_open() -> String:
	return _menu

# ------------------------------------------------------------------ efectos
func _real_dt(delta: float) -> float:
	return delta / maxf(Engine.time_scale, 0.05)

func _burst(pos: Vector3, col: Color, count: int, speed: float, life: float = 1.6) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = true
	p.amount = count
	p.lifetime = life
	p.explosiveness = 1.0
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = speed * 0.5
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, -6.0, 0)
	var sm := SphereMesh.new()
	sm.radius = 0.09
	sm.height = 0.18
	sm.radial_segments = 6
	sm.rings = 3
	sm.material = _emissive(col, 3.5)
	p.mesh = sm
	add_child(p)
	p.global_position = pos
	get_tree().create_timer(life + 0.5, true, false, true).timeout.connect(p.queue_free)

func _boom(pos: Vector3, radius: float = 5.0, power: float = 40.0) -> void:
	if game.physics_mod != null:
		game.physics_mod.spawn_explosion_fx(pos, radius)
	if game.world != null and game.world.has_method("explode"):
		game.world.explode(pos, radius, power)
	game.player.on_explosion(pos, radius, power * 0.6)
	game.play_sfx("explosion", -4.0, randf_range(0.8, 1.2))

# ------------------------------------------------------------------ camara de choque
func _update_crash_cam(delta: float) -> void:
	var pl = game.player
	var rdt: float = _real_dt(delta)
	if pl.car != null and _ccam_t < 0.0 and _death_t < 0.0:
		_spd_t += rdt
		var spd: float = pl.car.linear_velocity.length()
		if _spd_t >= 0.08:
			_spd_t = 0.0
			if _spd_prev > 13.0 and _spd_prev - spd > 8.5:
				_ccam_t = 0.0
				_ccam_pos = pl.car.global_position
				game.toast("¡CRASH CAM!")
				game.play_sfx("explosion", -9.0, 0.6)
				_burst(_ccam_pos + Vector3(0, 1, 0), Color(1, 0.7, 0.1), 80, 9.0, 1.0)
			_spd_prev = spd
	elif pl.car == null:
		_spd_prev = 0.0
	if _ccam_t >= 0.0:
		_ccam_t += rdt
		var cam: Camera3D = pl.cam
		var tgt: Vector3 = _ccam_pos
		if pl.car != null and is_instance_valid(pl.car):
			tgt = pl.car.global_position
		var a: float = _ccam_t * 1.5 + 0.6
		cam.global_position = tgt + Vector3(cos(a) * 6.5, 2.2 + _ccam_t * 0.6, sin(a) * 6.5)
		cam.look_at(tgt + Vector3(0, 0.8, 0))
		cam.fov = 58.0 - minf(_ccam_t, 1.5) * 8.0
		Engine.time_scale = 0.28 if _ccam_t < 1.5 else lerpf(0.28, 1.0, clampf((_ccam_t - 1.5) / 0.6, 0.0, 1.0))
		if _ccam_t > 2.1:
			_ccam_t = -1.0
			if _death_t < 0.0:
				Engine.time_scale = 1.0

# ------------------------------------------------------------------ muerte espectacular
func _update_death(delta: float) -> void:
	var pl = game.player
	var rdt: float = _real_dt(delta)
	if pl.dead and _death_t < 0.0:
		_death_t = 0.0
		_death_style = _rng.randi_range(0, 2)
		_death_pos = pl.global_position
		_body_rest = pl.body_root.position if pl.body_root != null else Vector3.ZERO
		match _death_style:
			0:
				game.toast("MUERTE NEON: ¡fuegos artificiales!")
			1:
				game.toast("LA ENTIDAD TE RECLAMA...")
				_say_tts("Todavia no es tu hora.", 0.55)
				_add_portal(_death_pos + Vector3(0, 0.1, 0))
			2:
				game.toast("BIG BANG")
				_boom(_death_pos + Vector3(2, 0, 0), 7.0, 30.0)
	if _death_t >= 0.0:
		_death_t += rdt
		var t: float = _death_t
		var cam: Camera3D = pl.cam
		var up: float = 0.0
		match _death_style:
			0:
				up = t * 2.2
				_chaos_acc += rdt
				if _chaos_acc > 0.3:
					_chaos_acc = 0.0
					_burst(_death_pos + Vector3(_rng.randf_range(-4, 4), 4.0 + _rng.randf_range(0, 5), _rng.randf_range(-4, 4)), Color.from_hsv(_rng.randf(), 0.9, 1.0), 90, 9.0, 1.5)
			1:
				up = t * t * 1.3
			2:
				up = t * 1.2
				_chaos_acc += rdt
				if _chaos_acc > 0.35:
					_chaos_acc = 0.0
					_boom(_death_pos + Vector3(_rng.randf_range(-6, 6), 0, _rng.randf_range(-6, 6)), 4.5, 12.0)
		if pl.body_root != null:
			pl.body_root.position = _body_rest + Vector3(0, up, 0)
			pl.body_root.rotation.y += rdt * (6.0 if _death_style == 1 else 2.0)
			if _death_style == 1:
				pl.body_root.scale = Vector3.ONE * maxf(0.05, 1.0 - t * 0.28)
			pl.body_root.visible = true
		var a: float = t * 0.9 + 1.0
		cam.global_position = _death_pos + Vector3(cos(a) * (6.0 + t * 1.5), 2.0 + t * 1.2 + up * 0.5, sin(a) * (6.0 + t * 1.5))
		cam.look_at(_death_pos + Vector3(0, 1.0 + up * 0.6, 0))
		Engine.time_scale = 0.3 if t < 2.6 else lerpf(0.3, 1.0, clampf((t - 2.6) / 0.8, 0.0, 1.0))
		if not pl.dead or t > 4.5:
			_death_t = -1.0
			Engine.time_scale = 1.0
			if pl.body_root != null:
				pl.body_root.position = _body_rest
				pl.body_root.scale = Vector3.ONE
				pl.body_root.rotation.y = 0.0

# ------------------------------------------------------------------ eventos de caos
const BossDragonScript := preload("res://scripts/boss_dragon.gd")
var _dragon: Node = null

## Invoca el dragon (F4 o menu DRAGON). Una sola instancia a la vez.
func summon_dragon() -> void:
	if _dragon != null and is_instance_valid(_dragon):
		game.toast("El dragon ya esta aqui")
		return
	_dragon = BossDragonScript.new()
	game.add_child(_dragon)
	_dragon.setup(game)
	game.add_heat(30.0)

func _start_chaos(kind: int) -> void:
	if _chaos_t > 0.0:
		_chaos_t = 0.0
		game.toast("Caos detenido")
		return
	_chaos_kind = kind if kind >= 0 else _rng.randi_range(0, CHAOS_NAMES.size() - 1)
	_chaos_t = 18.0
	_chaos_acc = 0.0
	game.toast("¡CAOS!: " + CHAOS_NAMES[_chaos_kind] + " (F3 para parar)")
	game.add_heat(40.0)

func _update_chaos(delta: float) -> void:
	for m in _meteors.duplicate():
		var n: Node3D = m["n"]
		if not is_instance_valid(n):
			_meteors.erase(m)
			continue
		m["v"] = (m["v"] as Vector3) + Vector3(0, -28.0, 0) * delta
		n.global_position += (m["v"] as Vector3) * delta
		var gy: float = game._ground_at(n.global_position.x, n.global_position.z)
		if n.global_position.y <= gy + 0.8 or n.global_position.y < -10.0:
			_boom(n.global_position, 6.0, 38.0)
			_burst(n.global_position, Color(1.0, 0.5, 0.1), 60, 8.0, 1.0)
			n.queue_free()
			_meteors.erase(m)
	if _chaos_t <= 0.0:
		return
	_chaos_t -= delta
	var pp: Vector3 = game.player.global_position
	_chaos_acc -= delta
	match _chaos_kind:
		0:
			if _chaos_acc <= 0.0:
				_chaos_acc = 0.4
				var mi := MeshInstance3D.new()
				var sm := SphereMesh.new()
				sm.radius = 0.9
				sm.height = 1.8
				sm.material = _emissive(Color(1.0, 0.45, 0.1), 4.0)
				mi.mesh = sm
				var lt := OmniLight3D.new()
				lt.light_color = Color(1.0, 0.5, 0.1)
				lt.omni_range = 14.0
				mi.add_child(lt)
				add_child(mi)
				mi.global_position = pp + Vector3(_rng.randf_range(-45, 45), 70.0, _rng.randf_range(-45, 45))
				_meteors.append({"n": mi, "v": Vector3(_rng.randf_range(-4, 4), -10.0, _rng.randf_range(-4, 4))})
		1:
			if _chaos_acc <= 0.0:
				_chaos_acc = 0.5
				var rb := RigidBody3D.new()
				rb.mass = 400.0
				var mi2 := MeshInstance3D.new()
				var bm := BoxMesh.new()
				bm.size = Vector3(2.2, 2.2, 2.2)
				bm.material = _emissive(Color.from_hsv(_rng.randf(), 0.8, 1.0), 1.0)
				mi2.mesh = bm
				rb.add_child(mi2)
				var cs := CollisionShape3D.new()
				var bs := BoxShape3D.new()
				bs.size = bm.size
				cs.shape = bs
				rb.add_child(cs)
				add_child(rb)
				rb.global_position = pp + Vector3(_rng.randf_range(-30, 30), 40.0, _rng.randf_range(-30, 30))
				get_tree().create_timer(25.0).timeout.connect(rb.queue_free)
		2:
			var pl = game.player
			if not pl.is_on_floor() and pl.velocity.y < 2.0:
				pl.velocity.y += 7.2 * delta
			if pl.car != null:
				pl.car.apply_central_force(Vector3(0, pl.car.mass * 5.0, 0))
	if _chaos_t <= 0.0:
		game.toast("El caos termino")
