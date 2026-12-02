extends RefCounted
## Localized speech: choose only Spanish voices, with Chile first.
## If the OS only has other languages, keep the in-game subtitles.

const LINES := {
	"greet": ["¡Hola! ¿Cómo va?", "¡Buenas! ¿Todo bien?", "¿Qué tal por acá?"],
	"greet_pos": ["Todo bien, gracias. ¡Que estés bien!", "Bien, por suerte. ¿Y tú?", "¡Buena! Que te vaya bien."],
	"greet_cold": ["Sigue no más.", "No quiero problemas contigo.", "Déjame tranquilo."],
	"grove_greet": ["¡Buena! Por acá está todo tranquilo.", "Qué bueno verte por Grove Street.", "Si necesitas apoyo, avísame."],
	"recruit": ["Ya, voy contigo.", "Dale, yo te cubro.", "Vamos. Te sigo de cerca."],
	"chat": ["¿Viste el atardecer que hubo hoy?", "Los Ballas llevan rato dando vueltas.", "Está todo carísimo en el centro.", "Escuché sirenas por Idlewood.", "Qué bien suena ese auto.", "En este barrio siempre pasa algo."],
	"cop_chat": ["Central, el sector Ganton está despejado.", "La calle está tranquila por ahora.", "Central, sigo patrullando."],
	"gossip": ["¿Escuchaste los disparos de hace un rato?", "Dicen que hay alguien armado por Ganton.", "Anda con cuidado por esta calle."],
	"panic": ["¡Corran! ¡Están disparando!", "¡Hay que salir de aquí!", "¡Auxilio!", "¡Agáchense!"],
	"phone": ["¿Aló? Hay disparos en Ganton.", "¡Policía! Vengan rápido, por favor.", "Hay una persona armada en esta calle."],
	"film": ["Estoy grabando todo.", "No puedo creer lo que acaba de pasar.", "Voy a subir este video."],
	"admire_car": ["¡Está filete ese auto!", "¿Le puedo sacar una foto a ese auto?", "Debe costar una fortuna."],
	"cancel_911": ["Ya, ya. Corté la llamada.", "Tranquilo, voy a guardar el celu.", "Por favor, no dispares. Ya colgué."],
	"tip_thanks": ["¡Muchas gracias! Me salvaste.", "¿De verdad? Qué amable.", "¡Gracias! No me lo esperaba."],
	"dodge_car": ["¡Oye, cuidado!", "¡Fíjate por dónde manejas!", "¡Casi me atropellas!"],
	"hands": ["¡No dispares! Me rindo.", "Tranquilo, no quiero problemas.", "¡Ya! Tengo las manos arriba."],
	"recognize": ["¡Es quien estaba disparando!", "¡Llamen a la policía!", "¡Aléjate de mí!"],
	"cop_warn": ["¡Alto! ¡Policía de Los Santos!", "Suelte el arma de inmediato.", "¡Quédese donde está!"],
	"cop_inspect": ["Central, estoy revisando el aviso.", "Voy a revisar el lugar.", "¿Qué pasó aquí?"],
	"gang": ["¡Este barrio es nuestro!", "¡Vamos por ellos!", "¡Ojo, vienen los Ballas!"],
	"thief": ["¡Dame lo que tienes!", "¡No me van a pillar!", "¡Corre!"],
	"party": ["¡Sube la música!", "¡Hay fiesta en Grove Street!", "¡Así se pasa bien en Los Santos!"],
	"hit": ["¡Oye! ¿Qué te pasa?", "¡Ay! ¿Por qué me pegaste?", "¡Ya, para!"],
	"angry": ["¡Me las vas a pagar!", "¡Te metiste con la persona equivocada!", "¡Ya vas a ver!"],
	"shop": ["Estoy mirando no más, gracias.", "Ya, me llevo esto."],
	"flee": ["¡Me voy de aquí!", "¡No me sigas!", "¡Déjame tranquilo!"],
}

const PERSONAL_BANK := "user://npc-voices-es-cl"

static var _clip_player: AudioStreamPlayer
static var _clip_cache: Dictionary = {}
static var _voice: String = ""
static var _next_scan_ms: int = -1

static func line_for(context: String, cop: bool = false) -> String:
	var key := "cop_chat" if cop and context == "chat" else context
	var lines: Array = LINES.get(key, [])
	return str(lines.pick_random()) if not lines.is_empty() else ""

static func _voice_score(voice: Dictionary) -> int:
	var lang := str(voice.get("language", "")).to_lower().replace("_", "-")
	var label := (str(voice.get("name", "")) + " " + str(voice.get("id", ""))).to_lower().replace("_", "-")
	# Reject an explicit foreign locale even if the marketing name happens to include "Spanish".
	if lang != "es" and not lang.begins_with("es-"):
		return -1
	var segments := lang.split("-")
	var region := ""
	if segments.size() > 1:
		region = segments[1]
		if region.length() == 4 and segments.size() > 2: # e.g. es-Latn-CL
			region = segments[2]
	if region == "cl" or (region.is_empty() and ("chile" in label or "es-cl" in label)):
		return 400
	if region in ["419", "005", "013", "029", "la", "xl", "mx", "ar", "pe", "co", "uy", "py", "bo", "ec", "ve", "pa", "cr", "ni", "hn", "sv", "gt", "do", "cu", "pr", "bz"]:
		return 300
	if region.is_empty():
		for tag in ["latin", "latam", "es-419", "es-la", "es-xl", "es-mx", "es-ar", "es-pe", "es-co", "méxico", "mexico", "argentin", "perú", "peru", "colomb", "uruguay", "paraguay", "bolivia", "ecuador", "venezuela", "panamá", "costa rica", "guatemala"]:
			if tag in label:
				return 300
	# An unknown generic Spanish voice can be Castilian; no out-of-region dubbing.
	return -1

static func select_voice(voices: Array) -> String:
	var best := ""
	var best_score := -1
	for entry: Variant in voices:
		if not (entry is Dictionary):
			continue
		var id := str(entry.get("id", "")).strip_edges()
		var score := _voice_score(entry)
		if not id.is_empty() and score > best_score:
			best = id
			best_score = score
	return best

static func personal_clip(text: String) -> AudioStreamWAV:
	var stamp := text.md5_text()
	if _clip_cache.has(stamp):
		return _clip_cache[stamp]
	var path := PERSONAL_BANK.path_join(stamp + ".wav")
	if not FileAccess.file_exists(path):
		return null
	var wav := AudioStreamWAV.load_from_file(path)
	if wav != null:
		if _clip_cache.size() >= 64:
			_clip_cache.erase(_clip_cache.keys()[0])
		_clip_cache[stamp] = wav
	return wav

static func speak(text: String, volume: int = 75, pitch: float = 1.0, rate: float = 0.96, priority: bool = false, host: Node = null) -> bool:
	if text.is_empty() or DisplayServer.get_name() == "headless":
		return false
	var clip_playing := is_instance_valid(_clip_player) and _clip_player.playing
	var system_speaking := not _voice.is_empty() and DisplayServer.tts_is_speaking()
	if not priority and (clip_playing or system_speaking):
		return false
	if is_instance_valid(host):
		var wav := personal_clip(text)
		if wav != null:
			if system_speaking:
				DisplayServer.tts_stop()
			if not is_instance_valid(_clip_player):
				_clip_player = AudioStreamPlayer.new()
				_clip_player.name = "VozNpc"
				host.add_child(_clip_player)
			_clip_player.stream = wav
			_clip_player.volume_db = linear_to_db(clampf(float(volume) / 100.0, 0.01, 1.0))
			_clip_player.pitch_scale = pitch
			_clip_player.play()
			return true
	var now := Time.get_ticks_msec()
	if _next_scan_ms <= now:
		_voice = select_voice(DisplayServer.tts_get_voices())
		_next_scan_ms = now + (30000 if _voice.is_empty() else 300000)
	if _voice.is_empty():
		return false
	if clip_playing:
		_clip_player.stop()
	DisplayServer.tts_speak(text, _voice, volume, pitch, rate, 0, priority)
	return true
