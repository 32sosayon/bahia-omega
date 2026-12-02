extends Node3D
## Visual-only city character for the block realm. Assets come from the local
## installation; this script ships no proprietary model, textures or sounds.

const PedPose := preload("res://scripts/ped_animator.gd")
var model_id := ""
var _animator: RefCounted
var _fallback: Humanoid
var _flight := 0.0

func setup(assets: SAAssets) -> void:
	if assets != null:
		for id in ["player", "cj", "fam1"]:
			var built: Dictionary = assets.create_skinned_ped(id)
			var model := built.get("root") as Node3D
			var skeleton := built.get("skeleton") as Skeleton3D
			if model != null and skeleton != null:
				model_id = id
				# Native city models already face -Z, matching the realm.
				add_child(model)
				_animator = PedPose.new(skeleton, float(built.get("side_sign", 1.0)), float(built.get("base_pelvis_y", 0.93)))
				return
			if model != null:
				model.free()
	_fallback = Humanoid.new()
	_fallback.rotation.y = PI
	var look := Humanoid.player_look()
	look.merge({
		"top": Color("#e0dbcb"), "bottom": Color("#26394a"), "shoes": Color("#e2ddd0"),
		"skin": Color("#714b37"), "hair": Color("#191513"), "height": 1.72,
		"short_sleeves": true, "mask": false, "hat": false, "glasses": false,
	}, true)
	add_child(_fallback)
	_fallback.build_from(look)

func animate(delta: float, local_velocity: Vector3, grounded: bool, sprint: bool, gliding: bool, pitch: float, driving := false, car_turn := 0.0) -> void:
	var flat := Vector2(local_velocity.x, local_velocity.z)
	var speed := flat.length()
	var travel := flat / maxf(speed, 0.01)
	var gait := "run" if sprint else ("walk" if speed > 0.35 else "idle")
	_flight = lerpf(_flight, 1.0 if gliding else 0.0, 1.0 - exp(-9.0 * delta))
	# Counter the feet pivot so the torso remains centered under the camera.
	var tilt := (-1.15 + clampf(pitch, -0.45, 0.45)) * _flight
	rotation.x = tilt
	rotation.y = car_turn if driving else 0.0
	position = Vector3(0, 0.96, 0) - Basis(Vector3.RIGHT, tilt) * Vector3(0, 0.96, 0)
	if driving:
		position.y -= 0.34
	if _animator != null:
		_animator.update(delta, {
			"speed": speed if not gliding else 0.0,
			"sprint": sprint, "grounded": grounded or driving, "vertical_speed": local_velocity.y,
			"crouching": driving, "travel_forward": -travel.y, "travel_side": travel.x, "head_pitch": -pitch * 0.2,
			"mode": gait
		})
	elif _fallback != null:
		_fallback.animate(delta, speed if not gliding else 0.0, "crouch" if driving else gait, {
			"air": not grounded and not driving, "vertical_speed": local_velocity.y,
			"travel_forward": -travel.y, "travel_side": travel.x, "pitch": pitch,
		})
