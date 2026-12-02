extends SceneTree

const VOICE := preload("res://scripts/npc_dialogue_es_cl.gd")

func _initialize() -> void:
	var voices := [
		{"id":"en-us", "name":"English", "language":"en-US"},
		{"id":"espen", "name":"Spanish (España)", "language":"es-ES"},
		{"id":"esmx", "name":"Spanish (México)", "language":"es-MX"},
		{"id":"eschile", "name":"Español (Chile)", "language":"es_CL"},
	]
	if VOICE.select_voice(voices) != "eschile":
		_fail("es-CL debe ganar sobre cualquier voz")
		return
	voices.pop_back()
	if VOICE.select_voice(voices) != "esmx":
		_fail("sin Chile, priorizar español latinoamericano")
		return
	if VOICE.select_voice([voices[0], voices[1], {"id":"generic", "name":"Spanish", "language":"es"}]) != "":
		_fail("sin voz latina, dejar subtítulos en vez de inglés o castellano genérico")
		return
	if VOICE.select_voice([{"id":"generic", "name":"Spanish", "language":"es"}, {"id":"es-la", "name":"Spanish (Latin America)", "language":"es"}]) != "es-la":
		_fail("identificar voz latina cuando la plataforma sólo informa es")
		return
	if VOICE.line_for("flee").is_empty() or VOICE.line_for("chat", true) not in VOICE.LINES["cop_chat"]:
		_fail("contextos de huida y diálogo policial localizados")
		return
	if VOICE.speak(VOICE.line_for("greet")):
		_fail("sin servidor de audio dejar sólo subtítulos")
		return
	if OS.get_cmdline_user_args().has("--with-voice-bank"):
		for pool: Array in VOICE.LINES.values():
			for phrase: String in pool:
				var clip: AudioStreamWAV = VOICE.personal_clip(phrase)
				if clip == null or clip.get_length() <= 0.2:
					_fail("no se pudo cargar el clip chileno " + phrase)
					return
		print("OK: todos los clips privados se decodifican en Godot.")
	print("OK: es-CL > español latino; sin voces fuera de la región; diálogos por contexto; servidor sin audio seguro.")
	quit()

func _fail(reason: String) -> void:
	push_error(reason)
	quit(1)
