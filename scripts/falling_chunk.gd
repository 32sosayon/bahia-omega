class_name FallingChunk
extends RigidBody3D
## A piece of a structure that lost its support. Falls as one rigid body and shatters on hard impact.

var blocks: Dictionary = {}
var world: VoxelWorld
var _speed := 0.0
var _age := 0.0
var _origin := Vector3i.ZERO

func _ready() -> void:
	add_to_group("falling")
	contact_monitor = true
	max_contacts_reported = 4
	body_entered.connect(_on_hit)
	var mn := Vector3i(1 << 20, 1 << 20, 1 << 20)
	for k in blocks:
		var p: Vector3i = k
		mn = Vector3i(mini(mn.x, p.x), mini(mn.y, p.y), mini(mn.z, p.z))
	_origin = mn

func _physics_process(delta: float) -> void:
	_age += delta
	_speed = linear_velocity.length()
	if global_position.y < -40.0:
		queue_free()

func _on_hit(_body: Node) -> void:
	if _age < 0.25 or _speed < 6.0:
		return
	shatter()

func shatter() -> void:
	if world == null:
		queue_free()
		return
	var keys := blocks.keys()
	keys.shuffle()
	var n := mini(keys.size(), 42)
	for i in n:
		var p: Vector3i = keys[i]
		var local := Vector3(p - _origin) + Vector3(0.5, 0.5, 0.5)
		var pos := global_transform * local
		var v := linear_velocity * 0.4 + Vector3(randf_range(-3, 3), randf_range(1, 5), randf_range(-3, 3))
		world.spawn_debris(pos, blocks[p], v, 0.96 if i % 3 == 0 else 0.5)
	get_tree().call_group("game", "on_shatter", global_position, blocks.size())
	queue_free()

func damage(_amount: float) -> void:
	if _age > 0.2:
		shatter()
