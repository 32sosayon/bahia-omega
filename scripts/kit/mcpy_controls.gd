extends RefCounted
## Original Godot implementation of the 0kzh/minicraft forward sprint,
## eased FOV, and nine-slot hotbar conventions.

const TAP_WINDOW_MS := 350
const BASE_FOV := 75.0
const SPRINT_FACTOR := 1.3
const SLOT_COUNT := 9
var _last_tap := -10000
var _latched := false

func press_forward(at_ms: int) -> void:
	_latched = at_ms - _last_tap < TAP_WINDOW_MS
	_last_tap = at_ms

func release_forward() -> void:
	_latched = false

func reset() -> void:
	_latched = false
	_last_tap = -10000

func sprinting(forward: bool, modifier: bool) -> bool:
	return forward and (_latched or modifier)

static func eased_fov(current: float, sprint: bool, glide: bool, dt: float) -> float:
	var target := BASE_FOV * (1.10 if glide else (1.15 if sprint else 1.0))
	return lerpf(current, target, 1.0 - exp(-12.0 * clampf(dt, 0.0, 0.25)))

static func slot_index(selected: int, digit: int, palette_size: int) -> int:
	if digit < 1 or digit > SLOT_COUNT or palette_size < 1:
		return selected
	var page := selected - posmod(selected, SLOT_COUNT)
	var next := page + digit - 1
	return next if next < palette_size else selected
