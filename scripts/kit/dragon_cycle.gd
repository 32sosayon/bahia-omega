extends RefCounted
## Original state graph for a readable dragon fight: circle, warn, dive, perch, climb.
## Based conceptually on flying/sitting states in the public Bedrock example.
enum Phase { ORBIT, WARNING, DIVE, PERCHED, TAKEOFF }
const DURATIONS := [7.0, 1.25, 0.9, 4.2, 1.45]
var phase := Phase.ORBIT
var time := 0.0
var cycle := 0

func advance(delta: float) -> bool:
	if delta <= 0.0:
		return false
	time += delta
	if time < DURATIONS[phase]:
		return false
	time = minf(time - DURATIONS[phase], 0.05)
	phase = ((int(phase) + 1) % Phase.size()) as Phase
	if phase == Phase.ORBIT:
		cycle += 1
	return true

func progress() -> float:
	return clampf(time / DURATIONS[phase], 0.0, 1.0)

func damage_multiplier() -> float:
	match phase:
		Phase.PERCHED:
			return 1.65
		Phase.DIVE:
			return 0.78
		Phase.TAKEOFF:
			return 0.66
	return 0.70
