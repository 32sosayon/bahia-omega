extends SceneTree
const Profile := preload("res://scripts/kit/voxel_profile.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var city: Node = load("res://main.tscn").instantiate()
	root.add_child(city)
	for i in 350:
		if city._started and city.player.is_on_floor():
			break
		await physics_frame
	var p: Player = city.player
	var before := p.global_position
	Profile.set_skin(3)
	Profile.set_block_index(12)
	assert(Profile.current_skin() == 3 and Profile.block_index() == 12)
	p.set_voxel_avatar(true, false)
	var okay: bool = city._started and city.world.is_sa and p.is_on_floor()
	okay = okay and p.is_voxel_avatar() and p._voxel_actor.visible and not p.ped_holder.visible
	p._toggle_elytra()
	okay = okay and p.elytra.active and p.elytra.rockets == 2 and p._elytra_mesh.visible
	for i in 26:
		await physics_frame
	okay = okay and p.global_position.distance_to(before) > 2.0 and p.global_position.y > before.y + 0.35
	okay = okay and p.world == city.world and not city.mcpy_realm.inside
	p._toggle_elytra()
	p.set_voxel_avatar(false, false)
	okay = okay and not p.elytra.active and p.ped_holder.visible and not p._voxel_actor.visible
	print("VOXEL_CITY_FLIGHT_OK=", okay, " map=", city.world.zone_name(before), " dist=", p.global_position.distance_to(before))
	quit(0 if okay else 1)
