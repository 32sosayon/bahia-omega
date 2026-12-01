class_name CinemaMode
extends CanvasLayer
## Modo CINE: 24 fps + look de pelicula. Letterbox 2.39:1, vineta, grano a 24 Hz, aberracion cromatica minima,
## grading teal/naranja y desenfoque de movimiento aproximado (obturador 180 grados) segun el movimiento de la camara.
## Se usa junto a QualityManager (que fija Engine.max_fps = 24). Kit comun para todos los juegos Godot.

const SHADER_CODE := """
shader_type canvas_item;
render_mode unshaded;
uniform sampler2D scr : hint_screen_texture, filter_linear, repeat_disable;
uniform float aspect = 1.7778;
uniform float bars_aspect = 2.39;
uniform float vignette : hint_range(0.0, 1.0) = 0.45;
uniform float grain : hint_range(0.0, 0.2) = 0.045;
uniform float grain_t = 0.0;
uniform float aberration = 0.0012;
uniform float grade : hint_range(0.0, 1.0) = 0.6;
uniform vec2 blur_vec = vec2(0.0);
uniform float radial_blur = 0.0;

float hash(vec2 p) {
	p = fract(p * vec2(443.897, 441.423));
	p += dot(p, p.yx + 19.19);
	return fract((p.x + p.y) * p.x);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	float bar = max(0.0, (1.0 - aspect / bars_aspect) * 0.5);
	if (uv.y < bar || uv.y > 1.0 - bar) {
		COLOR = vec4(0.0, 0.0, 0.0, 1.0);
	} else {
		vec2 q = uv - vec2(0.5);
		vec2 dir = blur_vec - q * radial_blur;
		vec3 col = vec3(0.0);
		const int N = 7;
		for (int i = 0; i < N; i++) {
			float t = float(i) / float(N - 1) - 0.5;
			vec2 o = dir * t;
			float ab = aberration * (0.4 + 2.0 * dot(q, q));
			col.r += texture(scr, uv + o + q * ab).r;
			col.g += texture(scr, uv + o).g;
			col.b += texture(scr, uv + o - q * ab).b;
		}
		col /= float(N);
		float lum = dot(col, vec3(0.299, 0.587, 0.114));
		vec3 teal = vec3(0.92, 1.0, 1.06);
		vec3 warm = vec3(1.06, 1.0, 0.92);
		vec3 graded = col * mix(teal, warm, smoothstep(0.15, 0.85, lum));
		graded = mix(graded, graded * graded * (3.0 - 2.0 * graded), 0.35);
		col = mix(col, graded, grade);
		float v = smoothstep(0.95, 0.30, length(q * vec2(aspect, 1.0) * 0.82));
		col *= mix(1.0, v, vignette);
		float g = hash(uv * vec2(1280.0, 720.0) + vec2(grain_t * 37.0, grain_t * 91.0)) - 0.5;
		col += g * grain * (1.0 - lum * 0.6);
		COLOR = vec4(col, 1.0);
	}
}
"""

var _rect: ColorRect
var _mat: ShaderMaterial
var _prev_basis := Basis.IDENTITY
var _have_prev: bool = false
var _blur := Vector2.ZERO
var _radial: float = 0.0
var enabled: bool = false

func _ready() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	var sh := Shader.new()
	sh.code = SHADER_CODE
	_mat = ShaderMaterial.new()
	_mat.shader = sh
	_rect = ColorRect.new()
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.material = _mat
	add_child(_rect)
	set_enabled(false)

func set_enabled(on: bool) -> void:
	enabled = on
	visible = on
	set_process(on)
	_have_prev = false
	_blur = Vector2.ZERO
	_radial = 0.0

func _process(delta: float) -> void:
	var vp := get_viewport()
	var size := vp.get_visible_rect().size
	_mat.set_shader_parameter("aspect", size.x / maxf(1.0, size.y))
	# grano cuantizado a 24 Hz (como el de la pelicula)
	_mat.set_shader_parameter("grain_t", floorf(Time.get_ticks_msec() / 1000.0 * 24.0))
	var cam := vp.get_camera_3d()
	if cam == null:
		return
	var b := cam.global_transform.basis
	if _have_prev:
		var f0 := -_prev_basis.z
		var f1 := -b.z
		var hfov: float = deg_to_rad(cam.fov) * (size.x / maxf(1.0, size.y)) * 0.6
		var vfov: float = deg_to_rad(cam.fov)
		var yaw0: float = atan2(f0.x, f0.z)
		var yaw1: float = atan2(f1.x, f1.z)
		var dyaw: float = wrapf(yaw1 - yaw0, -PI, PI)
		var dpitch: float = asin(clampf(f1.y, -1.0, 1.0)) - asin(clampf(f0.y, -1.0, 1.0))
		# obturador 180 grados: la mitad del movimiento entre fotogramas
		var want := Vector2(dyaw / maxf(0.1, hfov), -dpitch / maxf(0.1, vfov)) * 0.5
		want = want.limit_length(0.06)
		_blur = _blur.lerp(want, minf(1.0, delta * 14.0))
	_prev_basis = b
	_have_prev = true
	# desenfoque radial por velocidad del coche
	var speed: float = 0.0
	var sc := get_tree().current_scene
	if sc != null and sc.get("player") != null:
		var pl = sc.get("player")
		if pl != null and pl.get("car") != null and is_instance_valid(pl.car):
			speed = (pl.car as RigidBody3D).linear_velocity.length()
	_radial = lerpf(_radial, clampf(speed / 55.0, 0.0, 1.0) * 0.035, minf(1.0, delta * 4.0))
	_mat.set_shader_parameter("blur_vec", _blur)
	_mat.set_shader_parameter("radial_blur", _radial)
