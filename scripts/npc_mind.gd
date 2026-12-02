class_name NPCMind
extends Node
## GTA 6-style "Consciousness" layer for San Andreas NPCs:
## identity, faction/job, personality calibrated from real GTA SA pedstats.dat & Decision/*.ped,
## emotions, episodic memory, grudges, gossip, daily sidewalk routines, speech bubbles,
## and interactive social replies (Greet / Taunt / Recruit).

const DIALOGUE := preload("res://scripts/npc_dialogue_es_cl.gd")

const FIRST_F := ["Lucía", "Carmen", "Sofía", "Marta", "Elena", "Paula", "Valeria", "Camila", "Rosa", "Alba", "Kendra", "Denise"]
const FIRST_M := ["Diego", "Marcos", "Javier", "Darnell", "Andrés", "Héctor", "Malik", "Raúl", "Tomás", "Mateo", "Bruno", "César"]
const LAST := ["Rivas", "Ortega", "Johnson", "Navarro", "Méndez", "Salas", "Vega", "Woods", "Soto", "Pardo", "Ibarra", "Brooks"]
const JOBS := ["cajero", "mensajero", "estudiante", "mecánico", "garzón", "barbero", "electricista", "diseñador", "taxista", "cocinero", "vendedor", "músico callejero"]

var mob: Mob
var game: Node
var npc_name: String = ""
var job: String = ""
var traits: Dictionary = {}
var ai_profile: Dictionary = {}
var emo: Dictionary = {"fear": 0.0, "anger": 0.0, "joy": 0.35, "stress": 0.1}
var needs: Dictionary = {"social": 0.4, "fun": 0.4}
var opinion_player: float = 0.0
var memories: Array = []
var grudges: Dictionary = {}
var thought: String = ""
var activity: String = "paseo"
var path: PackedInt32Array = PackedInt32Array()
var path_i: int = 0
var goal_text: String = ""
var chat_cd: float = 0.0
var speech: Label3D
var speech_t: float = 0.0
var _tick: float = 0.0
var _last_line: String = ""

func _ready() -> void:
	mob = get_parent() as Mob
	game = mob.game
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var female: bool = bool(mob.look.get("female", false))
	var first: String = (FIRST_F if female else FIRST_M)[rng.randi() % 12]
	npc_name = "%s %s" % [first, LAST[rng.randi() % LAST.size()]]
	job = JOBS[rng.randi() % JOBS.size()]

	# Load authentic GTA SA pedstats.dat + Decision/*.ped behavioral weights
	var role: String = mob.role_key()
	if game != null and game.get("ai_data") != null:
		ai_profile = game.ai_data.profile_for_role(role)
	else:
		ai_profile = {"fear": 0.45, "temper": 0.35, "lawfulness": 0.55, "flee_bias": 0.45, "fight_bias": 0.2, "witness_bias": 0.45}

	traits = {
		"extra": rng.randf(),
		"agree": clampf(1.0 - float(ai_profile.get("temper", 0.35)) + rng.randf_range(-0.2, 0.2), 0.05, 0.95),
		"neuro": clampf(float(ai_profile.get("fear", 0.45)) + rng.randf_range(-0.15, 0.15), 0.05, 0.95),
		"courage": clampf(1.0 - float(ai_profile.get("fear", 0.45)) + rng.randf_range(-0.15, 0.15), 0.05, 0.98),
		"greed": rng.randf()
	}

	match mob.kind:
		Mob.Kind.COP:
			job = "Oficial LSPD"
			traits["courage"] = 0.96
			opinion_player = 0.05
		Mob.Kind.GROVE:
			job = "Grove Street Families"
			traits["courage"] = 0.92
			opinion_player = 0.65
		Mob.Kind.BALLAS, Mob.Kind.GANG_A:
			job = "Ballas (Rival)"
			traits["courage"] = 0.90
			traits["agree"] = 0.08
			opinion_player = -0.45
		Mob.Kind.VAGOS, Mob.Kind.GANG_B:
			job = "Los Santos Vagos"
			traits["courage"] = 0.88
			traits["agree"] = 0.12
			opinion_player = -0.35
		Mob.Kind.AZTECAS:
			job = "Varrios Los Aztecas"
			traits["courage"] = 0.88
			opinion_player = 0.15
		Mob.Kind.TRIADS:
			job = "Triadas"
			traits["courage"] = 0.90
			opinion_player = 0.10
		Mob.Kind.THIEF:
			job = "Atracador"
			traits["greed"] = 1.0
			opinion_player = -0.25
		Mob.Kind.DANCER:
			job = "Fiesta Callejera"
			traits["extra"] = 0.95
			opinion_player = 0.35
		Mob.Kind.DOG:
			npc_name = ["Rex", "Luna", "Toby", "Bruno", "Nala", "Coco"][rng.randi() % 6]
			job = "Perro callejero"
			opinion_player = 0.25
		_:
			opinion_player = rng.randf_range(-0.1, 0.25)

	speech = Label3D.new()
	speech.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	speech.font_size = 34
	speech.pixel_size = 0.0052
	speech.outline_size = 10
	speech.modulate = Color(1.0, 0.98, 0.92)
	speech.outline_modulate = Color(0.02, 0.03, 0.05, 0.92)
	speech.no_depth_test = true
	speech.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	speech.width = 590
	speech.position = Vector3(0, float(mob.look.get("height", 1.75)) + 0.35, 0)
	speech.visible = false
	mob.add_child(speech)
	game.register_mind(self)

func update(delta: float) -> void:
	chat_cd = maxf(0.0, chat_cd - delta)
	for k in emo.keys():
		var rest: float = 0.35 if k == "joy" else (0.1 if k == "stress" else 0.0)
		emo[k] = move_toward(float(emo[k]), rest, delta * (0.04 + float(traits.get("neuro", 0.5)) * 0.04))
	needs["social"] = clampf(float(needs["social"]) + delta * 0.004 * (0.5 + float(traits["extra"])), 0.0, 1.0)
	needs["fun"] = clampf(float(needs["fun"]) + delta * 0.003, 0.0, 1.0)
	if speech_t > 0.0:
		speech_t -= delta
		if speech_t <= 0.0:
			speech.visible = false
	_tick -= delta
	if _tick <= 0.0:
		_tick = 1.2
		activity = _scheduled_activity()
		thought = _make_thought()
		var now: float = Time.get_ticks_msec() / 1000.0
		memories = memories.filter(func(m): return now - float(m["time"]) < 300.0)

func say(text: String, dur: float = 3.2, priority: bool = false) -> void:
	if text.is_empty() or speech == null or (text == _last_line and speech_t > 0.0):
		return
	_last_line = text
	speech.text = text
	# Let longer lines remain legible even when the system has no Spanish voice.
	speech_t = maxf(dur, 1.4 + text.length() * 0.047)
	var p: Node3D = game.player
	var distance := mob.global_position.distance_to(p.global_position) if is_instance_valid(p) else INF
	speech.visible = distance < 24.0
	if distance < 9.0 and mob.kind != Mob.Kind.DOG:
		DIALOGUE.speak(text, 75, 1.0, 0.96, priority, game)

func on_player_greet() -> void:
	opinion_player = clampf(opinion_player + 0.25, -1.0, 1.0)
	emo["joy"] = clampf(float(emo["joy"]) + 0.25, 0.0, 1.0)
	if opinion_player < -0.2:
		say(line("greet_cold"), 3.0, true)
	elif mob.kind == Mob.Kind.GROVE:
		say(line("grove_greet"), 3.2, true)
	else:
		say(line("greet_pos"), 3.0, true)

func on_player_tip() -> void:
	opinion_player = clampf(opinion_player + 0.65, -1.0, 1.0)
	emo["joy"] = 0.95
	emo["fear"] = 0.0
	say(line("tip_thanks"), 3.5, true)

func on_player_taunt() -> void:
	opinion_player = clampf(opinion_player - 0.55, -1.0, 1.0)
	emo["anger"] = clampf(float(emo["anger"]) + 0.65, 0.0, 1.0)
	emo["stress"] = clampf(float(emo["stress"]) + 0.45, 0.0, 1.0)
	if float(traits.get("courage", 0.5)) > 0.60 or mob.is_gang() or mob.kind == Mob.Kind.COP:
		say(line("angry"), 3.2, true)
	else:
		emo["fear"] = clampf(float(emo["fear"]) + 0.6, 0.0, 1.0)
		say(line("hands"), 3.0, true)

func mood() -> String:
	if float(emo["fear"]) > 0.55: return "aterrorizado"
	if float(emo["anger"]) > 0.55: return "furioso"
	if float(emo["stress"]) > 0.5: return "estresado"
	if float(emo["joy"]) > 0.6: return "eufórico"
	if float(emo["joy"]) > 0.3: return "tranquilo"
	return "distraido"

func opinion_text() -> String:
	if opinion_player < -0.55: return "hostil"
	if opinion_player < -0.2: return "desconfía de ti"
	if opinion_player > 0.45: return "aliado"
	if opinion_player > 0.2: return "amigable"
	return "neutral"

func _scheduled_activity() -> String:
	var hour: float = float(game.tod) * 24.0
	if hour < 7.0 or hour >= 23.0: return "casa"
	if hour < 9.5: return "cafe"
	if hour < 13.5: return "trabajo"
	if hour < 15.5: return "comida"
	if hour < 19.5: return "tienda" if float(traits["greed"]) > 0.5 else "parque"
	return "paseo" if float(traits["extra"]) > 0.45 else "casa"

func _make_thought() -> String:
	if mob.brain != null:
		match mob.brain.state:
			MobBrain.S.FILM: return "Grabando esto para redes sociales"
			MobBrain.S.PHONE: return "Llamando al 911 por lo que acaba de pasar"
			MobBrain.S.FOLLOW: return "Cubriendo las espaldas en Grove Street"
			MobBrain.S.FIGHT: return "Defendiendo el territorio"
	if float(emo["fear"]) > 0.5: return "¡Tengo que salir de aquí!"
	if float(emo["anger"]) > 0.5: return "Esto no se va a quedar así"
	match activity:
		"casa": return "Volviendo a casa en Los Santos"
		"cafe": return "Buscando un café rápido"
		"trabajo": return "De camino al turno (%s)" % job
		"comida": return "Buscando algo en Cluckin' Bell"
		"tienda": return "Echando un vistazo por el barrio"
		"parque": return "Dando una vuelta por Ganton"
	return "Caminando por Los Santos"

func remember(kind_s: String, pos: Vector3, who: Node3D, severity: int = 1) -> void:
	memories.append({"kind": kind_s, "pos": pos, "time": Time.get_ticks_msec() / 1000.0, "sev": severity, "who": who.get_instance_id() if who else 0})
	if memories.size() > 12:
		memories.pop_front()
	var d: float = mob.global_position.distance_to(pos)
	var near: float = clampf(1.0 - d / 65.0, 0.2, 1.0)
	var scare: float = near * float(severity) * (0.35 + float(traits["neuro"]) * 0.5) * (1.0 - float(traits["courage"]) * 0.6)
	emo["fear"] = clampf(float(emo["fear"]) + scare, 0.0, 1.0)
	emo["stress"] = clampf(float(emo["stress"]) + near * 0.3 * float(severity), 0.0, 1.0)
	emo["joy"] = clampf(float(emo["joy"]) - 0.2 * float(severity), 0.0, 1.0)
	if who != null and who == game.player:
		opinion_player = clampf(opinion_player - 0.25 * float(severity), -1.0, 1.0)
		grudges[who.get_instance_id()] = clampf(float(grudges.get(who.get_instance_id(), 0.0)) - 0.3 * float(severity), -1.0, 1.0)

func hurt_by(attacker: Node3D) -> void:
	emo["anger"] = clampf(float(emo["anger"]) + 0.55, 0.0, 1.0)
	emo["fear"] = clampf(float(emo["fear"]) + 0.4 * (1.0 - float(traits["courage"])), 0.0, 1.0)
	if attacker != null:
		grudges[attacker.get_instance_id()] = -1.0
		if attacker == game.player:
			opinion_player = -1.0

func recalls_player_crime() -> bool:
	for m in memories:
		if int(m["who"]) == game.player.get_instance_id() and int(m["sev"]) >= 2:
			return true
	return opinion_player < -0.55

func gossip_to(other: NPCMind) -> void:
	var best: Dictionary = {}
	for m in memories:
		if best.is_empty() or int(m["sev"]) > int(best["sev"]):
			best = m
	if best.is_empty():
		return
	other.memories.append(best.duplicate())
	if int(best["who"]) == game.player.get_instance_id():
		other.opinion_player = clampf(other.opinion_player - 0.2 * float(best["sev"]), -1.0, 1.0)
	other.emo["stress"] = clampf(float(other.emo["stress"]) + 0.15, 0.0, 1.0)

func plan_errand() -> bool:
	var net: PathNet = game.ped_net
	if net == null or net.is_empty():
		return false
	var here: int = net.nearest(mob.global_position, 60.0)
	if here < 0:
		return false
	for i in 4:
		var goal: int = net.random_in_ring(mob.global_position, 45.0, 130.0)
		if goal < 0:
			continue
		var p := net.find_path(here, goal)
		if p.size() >= 2:
			path = p
			path_i = 0
			goal_text = activity
			return true
	return false

func next_waypoint() -> int:
	if path_i < path.size():
		return path[path_i]
	return -1

func advance_waypoint() -> void:
	path_i += 1

func arrived() -> bool:
	return path.size() > 0 and path_i >= path.size()

func clear_route() -> void:
	path = PackedInt32Array()
	path_i = 0

func line(ctx: String) -> String:
	return DIALOGUE.line_for(ctx, mob.kind == Mob.Kind.COP)
