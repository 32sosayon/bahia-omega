extends Node
## Procedural 16-bit WAV sound synthesizer for GTA San Andreas x GTA 6 Edition.
## Zero external dependencies; generates punchy gunshots, explosions, horns, sirens,
## phone chimes, crashes, and melee impacts in memory at startup.

const MIX_RATE := 22050
var _streams: Dictionary = {}
var _pool: Array[AudioStreamPlayer] = []
var _pool_idx: int = 0
var muted: bool = false

func _ready() -> void:
	for i in 12:
		var p := AudioStreamPlayer.new()
		p.volume_db = -8.0
		add_child(p)
		_pool.append(p)
	_build_all_sfx()

func _make_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		var v: int = int(clampf(samples[i], -1.0, 1.0) * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.stereo = false
	wav.data = data
	return wav

func _build_all_sfx() -> void:
	_streams["pistol"] = _gen_shot(0.14, 195.0, 0.85)
	_streams["smg"] = _gen_shot(0.08, 295.0, 0.72)
	_streams["rifle"] = _gen_shot(0.13, 155.0, 0.92)
	_streams["shotgun"] = _gen_shot(0.25, 92.0, 1.0)
	_streams["explosion"] = _gen_explosion(0.72)
	_streams["melee"] = _gen_sweep(0.14, 480.0, 140.0, 0.45, true)
	_streams["hit"] = _gen_shot(0.07, 130.0, 0.55)
	_streams["cash"] = _gen_chime(784.0, 1174.6, 0.18)
	_streams["phone"] = _gen_chime(980.0, 1320.0, 0.14)
	_streams["horn"] = _gen_horn(0.32)
	_streams["siren"] = _gen_sweep(0.45, 620.0, 1180.0, 0.35, false)
	_streams["hydraulics"] = _gen_sweep(0.22, 160.0, 420.0, 0.5, false)
	_streams["crash"] = _gen_explosion(0.26)
	_streams["ui"] = _gen_chime(520.0, 680.0, 0.09)

func _gen_shot(dur: float, base_hz: float, gain: float) -> AudioStreamWAV:
	var n: int = int(dur * MIX_RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(base_hz * 100.0)
	for i in n:
		var t: float = float(i) / MIX_RATE
		var env: float = exp(-t * (28.0 / maxf(0.08, dur * 4.0)))
		var punch: float = sin(TAU * base_hz * exp(-t * 14.0) * t)
		var noise: float = rng.randf_range(-1.0, 1.0)
		s[i] = (noise * 0.68 + punch * 0.55) * env * gain
	return _make_wav(s)

func _gen_explosion(dur: float) -> AudioStreamWAV:
	var n: int = int(dur * MIX_RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var lp: float = 0.0
	for i in n:
		var t: float = float(i) / MIX_RATE
		var env: float = exp(-t * (4.5 / maxf(0.2, dur)))
		var raw: float = rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, raw, 0.14)
		var sub: float = sin(TAU * 50.0 * t * exp(-t * 2.4))
		s[i] = (lp * 0.85 + sub * 0.6) * env * 0.95
	return _make_wav(s)

func _gen_sweep(dur: float, f0: float, f1: float, gain: float, noisy: bool) -> AudioStreamWAV:
	var n: int = int(dur * MIX_RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9001
	var ph: float = 0.0
	for i in n:
		var u: float = float(i) / float(maxi(1, n - 1))
		var freq: float = lerpf(f0, f1, u)
		ph += TAU * freq / MIX_RATE
		var env: float = sin(u * PI)
		var sig: float = sin(ph) * (0.55 if noisy else 0.9)
		if noisy:
			sig += rng.randf_range(-0.45, 0.45)
		s[i] = sig * env * gain
	return _make_wav(s)

func _gen_chime(f1: float, f2: float, dur: float) -> AudioStreamWAV:
	var n: int = int(dur * MIX_RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var u: float = float(i) / float(maxi(1, n - 1))
		var t: float = float(i) / MIX_RATE
		var f: float = f1 if u < 0.45 else f2
		var env: float = exp(-t * 10.0)
		s[i] = (sin(TAU * f * t) * 0.7 + sin(TAU * f * 2.0 * t) * 0.2) * env * 0.50
	return _make_wav(s)

func _gen_horn(dur: float) -> AudioStreamWAV:
	var n: int = int(dur * MIX_RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var u: float = float(i) / float(maxi(1, n - 1))
		var t: float = float(i) / MIX_RATE
		var env: float = minf(1.0, u * 12.0) * minf(1.0, (1.0 - u) * 10.0)
		var sig: float = sin(TAU * 370.0 * t) * 0.5 + sin(TAU * 466.0 * t) * 0.45
		s[i] = clampf(sig * 1.4, -0.8, 0.8) * env * 0.48
	return _make_wav(s)

func play(sfx_name: String, vol_db: float = -7.0, pitch: float = 1.0) -> void:
	if muted or not _streams.has(sfx_name) or _pool.is_empty():
		return
	var p: AudioStreamPlayer = _pool[_pool_idx]
	_pool_idx = (_pool_idx + 1) % _pool.size()
	p.stream = _streams[sfx_name]
	p.volume_db = vol_db
	p.pitch_scale = pitch
	p.play()
