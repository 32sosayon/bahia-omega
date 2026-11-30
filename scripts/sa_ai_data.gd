extends RefCounted
## Parses authentic GTA San Andreas AI data (Decision/Allowed/*.ped, pedstats.dat,
## GTA6_Leonida_ReShade_Preset.ini) directly from the user's GT4-SAN_ANDREAS install
## and combines them with REA-inspected metadata and extracted sa_port_data.json.

var GTA_DIR: String = GameData.gta_dir()
var DECISION_DIR: String = GameData.gta_dir() + "/Decision/Allowed"
var RESHADE_INI: String = GameData.gta_dir() + "/GTA6_Leonida_ReShade_Preset.ini"

# REA evidence IDs from inspecting C:\Users\Admin\Downloads\GT4-SAN_ANDREAS\GT4_SAN_ANDREAS.exe
const REA_HARDENING_ID := "ev_3769666d43c95c25f431a4a04e5a0f6f59d1c66aa241d2c11851f24220834473"
const REA_IMPORTS_ID := "ev_28d57b394c448e8dd5e4132ee8baa5d32af9dcea64690d794eebb40a37c56742"

var decision_profiles: Dictionary = {}   # "cop", "gang", "norm", "tough", "weak" -> {flee_bias, fight_bias, witness_bias, rule_count}
var reshade: Dictionary = {
	"saturation": 1.24,
	"contrast": 1.10,
	"bloom_amount": 0.42,
	"bloom_threshold": 0.72,
	"vibrance": 0.25
}
var ped_stats: Dictionary = {}
var loaded_files: int = 0

func load_all(port_data: Dictionary = {}) -> void:
	ped_stats = port_data.get("pedStats", {}) if port_data.get("pedStats") is Dictionary else {}
	_parse_reshade()
	var files := {
		"cop": "Cop.ped",
		"gang": "GangMbr.ped",
		"norm": "R_Norm.ped",
		"tough": "R_Tough.ped",
		"weak": "R_Weak.ped"
	}
	for key in files.keys():
		decision_profiles[key] = _parse_decision(DECISION_DIR.path_join(str(files[key])), key)

func _parse_reshade() -> void:
	if not FileAccess.file_exists(RESHADE_INI):
		return
	var f := FileAccess.open(RESHADE_INI, FileAccess.READ)
	if f == null:
		return
	loaded_files += 1
	while not f.eof_reached():
		var line := f.get_line().strip_edges()
		if line.begins_with("Saturation="):
			reshade["saturation"] = clampf(float(line.substr(11)), 1.0, 1.45)
		elif line.begins_with("Contrast="):
			reshade["contrast"] = clampf(float(line.substr(9)), 0.95, 1.30)
		elif line.begins_with("fBloomAmount="):
			reshade["bloom_amount"] = clampf(float(line.substr(13)), 0.0, 1.0)
		elif line.begins_with("fBloomThreshold="):
			reshade["bloom_threshold"] = clampf(float(line.substr(16)), 0.3, 1.2)
		elif line.begins_with("Vibrance="):
			reshade["vibrance"] = clampf(float(line.substr(9)), 0.0, 0.6)

func _parse_decision(path: String, fallback_key: String) -> Dictionary:
	var out := {
		"flee_bias": 0.65 if fallback_key == "weak" else (0.15 if fallback_key in ["cop", "gang"] else 0.45),
		"fight_bias": 0.90 if fallback_key in ["cop", "gang"] else (0.55 if fallback_key == "tough" else 0.12),
		"witness_bias": 0.55 if fallback_key in ["norm", "weak"] else 0.20,
		"rule_count": 0
	}
	if not FileAccess.file_exists(path):
		return out
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return out
	loaded_files += 1
	var rules: int = 0
	var combat_tasks: float = 0.0
	var flee_tasks: float = 0.0
	var watch_tasks: float = 0.0
	while not f.eof_reached():
		var line := f.get_line().strip_edges()
		if line == "" or line.begins_with("#") or line.begins_with("data"):
			continue
		var cols := line.split(",")
		if cols.size() < 7:
			continue
		rules += 1
		var task_id: int = int(cols[2])
		var prob: float = (float(cols[3]) + float(cols[4]) + float(cols[5]) + float(cols[6])) * 0.25
		# GTA SA Decision task ranges: 1000-1299 combat/arrest/gang fight, 200-499 flee/evade, 500-999 react/look/investigate
		if task_id >= 1000 and task_id < 1300:
			combat_tasks += prob
		elif task_id >= 200 and task_id < 500:
			flee_tasks += prob
		elif task_id >= 500 and task_id < 1000:
			watch_tasks += prob
	var total: float = maxf(1.0, combat_tasks + flee_tasks + watch_tasks)
	out["rule_count"] = rules
	if rules > 0:
		out["fight_bias"] = clampf(combat_tasks / total, 0.05, 0.96)
		out["flee_bias"] = clampf(flee_tasks / total, 0.05, 0.95)
		out["witness_bias"] = clampf(watch_tasks / total, 0.10, 0.85)
	return out

func profile_for_role(role: String) -> Dictionary:
	var stat_key := "STAT_STREET_GUY"
	var dec_key := "norm"
	match role:
		"cop":
			stat_key = "STAT_COP"
			dec_key = "cop"
		"grove", "ballas", "vagos", "aztecas", "triads":
			stat_key = "STAT_GANG1"
			dec_key = "gang"
		"thief":
			stat_key = "STAT_CRIMINAL"
			dec_key = "tough"
		"tough":
			stat_key = "STAT_TOUGH_GUY"
			dec_key = "tough"
		"weak":
			stat_key = "STAT_SENSIBLE_GUY"
			dec_key = "weak"
		"dancer":
			stat_key = "STAT_BEACH_GUY"
			dec_key = "norm"
	var st: Dictionary = ped_stats.get(stat_key, {}) if ped_stats.get(stat_key) is Dictionary else {}
	var dec: Dictionary = decision_profiles.get(dec_key, {"flee_bias": 0.45, "fight_bias": 0.2, "witness_bias": 0.45})
	return {
		"fear": clampf(float(st.get("fear", 45.0)) / 100.0, 0.05, 0.98),
		"temper": clampf(float(st.get("temper", 35.0)) / 100.0, 0.05, 0.98),
		"lawfulness": clampf(float(st.get("lawfulness", 55.0)) / 100.0, 0.05, 1.0),
		"shoot_rate": clampf(float(st.get("shootRate", 40.0)) / 100.0, 0.2, 0.95),
		"flee_bias": float(dec.get("flee_bias", 0.45)),
		"fight_bias": float(dec.get("fight_bias", 0.2)),
		"witness_bias": float(dec.get("witness_bias", 0.45))
	}
