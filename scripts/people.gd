class_name People
extends RefCounted
## Personajes procedurales: piel con textura (ruido + poros + pecas), ojos, cejas, nariz, boca,
## pelo de MECHONES reales (cintas finas con gradiente raiz->punta), barba, ropa con tela, y
## CRECIMIENTO del pelo por etapas. Todo generado en codigo (sin assets de terceros).

const SKINS := ["#f3d2b8", "#e0ac84", "#c68863", "#a5694a", "#7a4a33", "#523222"]
const HAIRS := ["#17120f", "#3b2416", "#6b4423", "#a8742f", "#d8b66a", "#b8321f", "#6e6e78", "#2c4a9a"]
const SHIRTS := ["#56cbbf", "#ff58b6", "#ffd23a", "#f0f0f0", "#9a7bff", "#ff7a5a", "#43d69a", "#2c2f44"]
const PANTS := ["#26293d", "#3a4a6b", "#6b4f3a", "#2b2b2b", "#4d3a6b", "#7a7f8c"]
const STYLES := ["corto", "largo", "mono", "cresta", "rapado", "rizado"]
const STAGES := 8

static var _skin_cache: Dictionary = {}
static var _fabric_normal: NoiseTexture2D

static func random_spec(rng: RandomNumberGenerator) -> Dictionary:
	return {
		"skin": Color(SKINS[rng.randi() % SKINS.size()]),
		"hair_col": Color(HAIRS[rng.randi() % HAIRS.size()]),
		"style": STYLES[rng.randi() % STYLES.size()],
		"hair_len": rng.randf_range(0.2, 1.0),
		"shirt": Color(SHIRTS[rng.randi() % SHIRTS.size()]),
		"pants": Color(PANTS[rng.randi() % PANTS.size()]),
		"beard": rng.randf() < 0.3,
		"seed": rng.randi(),
	}

static func skin_material(c: Color) -> StandardMaterial3D:
	var key := c.to_html(false)
	if _skin_cache.has(key):
		return _skin_cache[key]
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = 0.08
	n.fractal_octaves = 4
	var g := Gradient.new()
	g.set_color(0, c.darkened(0.12))
	g.set_color(1, c.lightened(0.1).lerp(Color("#ff9a8a"), 0.08))
	var tex := NoiseTexture2D.new()
	tex.noise = n
	tex.color_ramp = g
	tex.width = 256
	tex.height = 256
	tex.seamless = true
	var pn := FastNoiseLite.new()
	pn.noise_type = FastNoiseLite.TYPE_CELLULAR
	pn.frequency = 0.35
	var pores := NoiseTexture2D.new()
	pores.noise = pn
	pores.as_normal_map = true
	pores.bump_strength = 1.0
	pores.width = 256
	pores.height = 256
	pores.seamless = true
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.roughness = 0.62
	m.normal_enabled = true
	m.normal_texture = pores
	m.normal_scale = 0.1
	m.rim_enabled = true
	m.rim = 0.35
	m.rim_tint = 0.6
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(1.6, 1.6, 1.6)
	_skin_cache[key] = m
	return m

static func cloth_material(c: Color) -> StandardMaterial3D:
	if _fabric_normal == null:
		var n := FastNoiseLite.new()
		n.noise_type = FastNoiseLite.TYPE_VALUE
		n.frequency = 0.5
		_fabric_normal = NoiseTexture2D.new()
		_fabric_normal.noise = n
		_fabric_normal.as_normal_map = true
		_fabric_normal.bump_strength = 3.0
		_fabric_normal.width = 128
		_fabric_normal.height = 128
		_fabric_normal.seamless = true
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.88
	m.normal_enabled = true
	m.normal_texture = _fabric_normal
	m.normal_scale = 0.5
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(3, 3, 3)
	return m

static func _flat(c: Color, rough := 0.5) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m

static func _box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi

static func _ball(parent: Node3D, pos: Vector3, r: float, mat: Material, squash := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 20
	s.rings = 10
	mi.mesh = s
	mi.position = pos
	mi.scale = squash
	mi.material_override = mat
	parent.add_child(mi)
	return mi

## Construye el personaje bajo `root` (mira hacia -Z). Devuelve partes para animar y pelo.
static func build(root: Node3D, spec: Dictionary) -> Dictionary:
	for c in root.get_children():
		c.queue_free()
	var skin := skin_material(spec["skin"])
	var shirt := cloth_material(spec["shirt"])
	var pants := cloth_material(spec["pants"])
	var parts := {"spec": spec}
	_box(root, Vector3(0, 0.22, 0), Vector3(0.58, 0.66, 0.3), shirt)
	_box(root, Vector3(0, 0.55, 0), Vector3(0.62, 0.1, 0.34), cloth_material((spec["shirt"] as Color).darkened(0.25)))
	_box(root, Vector3(0, -0.12, 0), Vector3(0.6, 0.08, 0.32), _flat(Color("#2b2d3a"), 0.4))
	_box(root, Vector3(0, 0.62, 0), Vector3(0.12, 0.12, 0.12), skin)
	for side_k: float in [-1.0, 1.0]:
		var leg := Node3D.new()
		leg.position = Vector3(side_k * 0.15, -0.05, 0.0)
		root.add_child(leg)
		_box(leg, Vector3(0, -0.38, 0), Vector3(0.25, 0.72, 0.27), pants)
		_box(leg, Vector3(0, -0.77, -0.04), Vector3(0.27, 0.12, 0.38), _flat(Color("#f0f0f0"), 0.6))
		var arm := Node3D.new()
		arm.position = Vector3(side_k * 0.4, 0.5, 0.0)
		root.add_child(arm)
		_box(arm, Vector3(0, -0.2, 0), Vector3(0.18, 0.4, 0.2), shirt)
		_box(arm, Vector3(0, -0.5, 0), Vector3(0.14, 0.24, 0.16), skin)
		_ball(arm, Vector3(0, -0.64, 0), 0.085, skin)
		if side_k < 0.0:
			parts["leg_l"] = leg
			parts["arm_l"] = arm
		else:
			parts["leg_r"] = leg
			parts["arm_r"] = arm
	var head := Node3D.new()
	head.position = Vector3(0, 0.8, 0)
	root.add_child(head)
	_ball(head, Vector3.ZERO, 0.22, skin, Vector3(0.95, 1.08, 1.0))
	_ball(head, Vector3(0, -0.12, -0.12), 0.1, skin, Vector3(1.2, 0.9, 0.9))
	_ball(head, Vector3(0, -0.02, -0.215), 0.04, skin)
	for sx: float in [-1.0, 1.0]:
		_ball(head, Vector3(sx * 0.085, 0.03, -0.185), 0.036, _flat(Color("#fbfbfb"), 0.2), Vector3(1.0, 0.8, 0.5))
		_ball(head, Vector3(sx * 0.085, 0.03, -0.205), 0.02, _flat(Color("#2a1a12"), 0.15), Vector3(1.0, 1.0, 0.4))
		_box(head, Vector3(sx * 0.085, 0.085, -0.19), Vector3(0.09, 0.016, 0.02), _flat((spec["hair_col"] as Color).darkened(0.15), 0.9))
		_ball(head, Vector3(sx * 0.215, -0.01, 0.0), 0.045, skin, Vector3(0.4, 1.0, 0.7))
	_box(head, Vector3(0, -0.09, -0.2), Vector3(0.09, 0.016, 0.02), _flat((spec["skin"] as Color).darkened(0.35), 0.5))
	parts["head"] = head
	var hair := Node3D.new()
	head.add_child(hair)
	parts["hair"] = hair
	parts["stage"] = -1
	set_hair_len(parts, float(spec["hair_len"]))
	return parts

## Reconstruye el pelo solo si cambia la etapa (0..STAGES) -> crecimiento visible.
static func set_hair_len(parts: Dictionary, len01: float) -> void:
	var stage := clampi(int(round(len01 * STAGES)), 0, STAGES)
	if stage == int(parts["stage"]):
		return
	parts["stage"] = stage
	var spec: Dictionary = parts["spec"]
	spec["hair_len"] = len01
	var hair: Node3D = parts["hair"]
	for c in hair.get_children():
		c.free()
	var mi := MeshInstance3D.new()
	# cache: misma combinacion estilo/color/etapa/semilla(0..7) = misma malla compartida (evita picos al generar peatones)
	var ckey := "%s|%s|%d|%d|%d" % [spec["style"], (spec["hair_col"] as Color).to_html(false), stage, int(spec["beard"]), int(spec["seed"]) & 7]
	if not _hair_cache.has(ckey):
		var sp2: Dictionary = spec.duplicate()
		sp2["seed"] = int(spec["seed"]) & 7
		_hair_cache[ckey] = _hair_mesh(sp2, float(stage) / float(STAGES))
	mi.mesh = _hair_cache[ckey]
	mi.material_override = _hair_material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hair.add_child(mi)

static var _hair_mat: StandardMaterial3D
static var _hair_cache: Dictionary = {}

static func _hair_material() -> StandardMaterial3D:
	if _hair_mat == null:
		var n := FastNoiseLite.new()
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		n.frequency = 0.9
		var t := NoiseTexture2D.new()
		t.noise = n
		t.width = 64
		t.height = 64
		t.seamless = true
		_hair_mat = StandardMaterial3D.new()
		_hair_mat.vertex_color_use_as_albedo = true
		_hair_mat.albedo_texture = t
		_hair_mat.roughness = 0.35
		_hair_mat.metallic_specular = 0.9
		_hair_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_hair_mat.rim_enabled = true
		_hair_mat.rim = 0.2
	return _hair_mat

static func _hair_mesh(spec: Dictionary, g: float) -> ArrayMesh:
	var style: String = spec["style"]
	var col: Color = spec["hair_col"]
	var rng := RandomNumberGenerator.new()
	rng.seed = int(spec["seed"])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var strands := 650
	var max_len := 0.55
	var grav := 0.9
	var curl := 0.0
	match style:
		"corto":
			max_len = 0.16
			grav = 0.4
		"largo":
			max_len = 0.62
			grav = 1.0
		"mono":
			max_len = 0.45
			grav = 0.3
		"cresta":
			max_len = 0.22
			grav = 0.0
		"rapado":
			max_len = 0.05
			grav = 0.0
		"rizado":
			max_len = 0.2
			grav = 0.35
			curl = 0.05
	var length := 0.012 + g * (max_len - 0.012)
	if length < 0.02:
		strands = 160
	for i in strands:
		var theta := acos(rng.randf_range(0.05, 1.0))
		var phi := rng.randf() * TAU
		if style == "cresta":
			phi = PI * 0.5 if rng.randf() < 0.5 else PI * 1.5
			theta = rng.randf_range(0.05, 1.1)
		var d := Vector3(sin(theta) * cos(phi), cos(theta), sin(theta) * sin(phi))
		if d.y < 0.12 and length < 0.3:
			continue
		if d.z < -0.55 and d.y < 0.55 and style != "largo":
			continue
		var root := Vector3(d.x * 0.95, d.y * 1.08, d.z) * 0.215
		var len_i := length * rng.randf_range(0.75, 1.15)
		if style == "mono" and d.y < 0.75:
			len_i *= 0.35
		if style == "cresta":
			len_i = length * (1.6 if absf(d.x) < 0.3 else 0.7)
			d = Vector3(d.x * 0.2, 1.0, d.z * 0.3).normalized()
		var side := d.cross(Vector3.UP)
		if side.length() < 0.05:
			side = Vector3.RIGHT
		side = side.normalized()
		var segs := 4
		var pos := root
		var w0 := 0.03 if length > 0.04 else 0.02
		var tone := rng.randf_range(0.82, 1.12)
		for s in segs:
			var t0 := float(s) / float(segs)
			var t1 := float(s + 1) / float(segs)
			var gr := grav * t1
			var dir := (d * (1.0 - gr) + Vector3.DOWN * gr + side * sin(t1 * 6.0 + float(i)) * curl * 6.0).normalized()
			var nxt := pos + dir * (len_i / float(segs))
			var wa := w0 * (1.0 - t0 * 0.8)
			var wb := w0 * (1.0 - t1 * 0.8)
			var ca := col.darkened(0.3 * (1.0 - t0)) * tone
			var cb := col.lightened(0.12 * t1) * tone
			ca.a = 1.0
			cb.a = 1.0
			var a1 := pos - side * wa
			var a2 := pos + side * wa
			var b1 := nxt - side * wb
			var b2 := nxt + side * wb
			st.set_color(ca)
			st.add_vertex(a1)
			st.set_color(ca)
			st.add_vertex(a2)
			st.set_color(cb)
			st.add_vertex(b2)
			st.set_color(ca)
			st.add_vertex(a1)
			st.set_color(cb)
			st.add_vertex(b2)
			st.set_color(cb)
			st.add_vertex(b1)
			pos = nxt
	if bool(spec["beard"]):
		var bl := 0.01 + g * 0.05
		for i in 70:
			var ang := rng.randf_range(-1.1, 1.1)
			var rp := Vector3(sin(ang) * 0.16, -0.17 + rng.randf_range(-0.04, 0.05), -cos(ang) * 0.17)
			var out := Vector3(rp.x, 0, rp.z).normalized()
			var side2 := out.cross(Vector3.UP).normalized()
			var tip := rp + (out * 0.4 + Vector3.DOWN).normalized() * bl
			var cc := col.darkened(0.1)
			for v: Vector3 in [rp - side2 * 0.01, rp + side2 * 0.01, tip, rp - side2 * 0.01, tip, tip - side2 * 0.004]:
				st.set_color(cc)
				st.add_vertex(v)
	st.generate_normals()
	return st.commit()

static func animate(parts: Dictionary, walk_t: float, amp: float) -> void:
	if not parts.has("leg_l"):
		return
	var sw := sin(walk_t * 3.2) * amp
	(parts["leg_l"] as Node3D).rotation.x = sw
	(parts["leg_r"] as Node3D).rotation.x = -sw
	(parts["arm_l"] as Node3D).rotation.x = -sw
	(parts["arm_r"] as Node3D).rotation.x = sw
