extends RefCounted
## Bounded forward glider shared by the city and the voxel realm.
## No hurt, projectile, or explosion: a rocket only gives the rider a timed impulse.

const MAX_ROCKETS := 3
const BASE_SPEED := 14.0
const MAX_SPEED := 31.0
const ROCKET_COOLDOWN := 1.0
const ROCKET_DURATION := 0.70
var rockets := MAX_ROCKETS
var active := false
var cooldown := 0.0
var _thrust := 0.0

func toggle(grounded: bool, vertical_speed: float) -> bool:
	if active:
		cancel()
		return true
	if grounded or vertical_speed > 0.5:
		return false
	active = true
	return true

func request_boost() -> bool:
	if not active or rockets <= 0 or cooldown > 0.001:
		return false
	rockets -= 1
	cooldown = ROCKET_COOLDOWN
	_thrust = ROCKET_DURATION
	return true

func step(velocity: Vector3, camera_forward: Vector3, delta: float) -> Vector3:
	if not active:
		return velocity
	var dt := clampf(delta, 0.0, 0.10)
	var look := camera_forward.normalized()
	var flat := Vector3(look.x, 0.0, look.z)
	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	if flat.length_squared() < 0.001:
		flat = horizontal.normalized() if horizontal.length_squared() > 0.01 else Vector3.FORWARD
	else:
		flat = flat.normalized()
	if look.is_zero_approx():
		look = flat
	var diving := maxf(-look.y, 0.0)
	var climbing := maxf(look.y, 0.0)
	var target_speed := BASE_SPEED + diving * 11.0 - climbing * 6.0
	var sink := -2.7 - diving * 9.0 + climbing * 1.7
	var acceleration := 13.0
	if _thrust > 0.0:
		target_speed = MAX_SPEED - climbing * 4.0
		sink = clampf(look.y * 16.0 + 2.4, -9.0, 12.0)
		acceleration = 36.0
	horizontal = horizontal.move_toward(flat * target_speed, acceleration * dt).limit_length(MAX_SPEED)
	var new_y := move_toward(velocity.y, sink, (28.0 if _thrust > 0.0 else 16.0) * dt)
	cooldown = maxf(0.0, cooldown - dt)
	_thrust = maxf(0.0, _thrust - dt)
	return Vector3(horizontal.x, clampf(new_y, -20.0, 12.0), horizontal.z)

func cancel() -> void:
	active = false
	_thrust = 0.0

func land() -> void:
	cancel()
	rockets = MAX_ROCKETS
	cooldown = 0.0
