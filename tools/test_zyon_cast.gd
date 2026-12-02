extends SceneTree
const Profile := preload("res://scripts/kit/voxel_profile.gd")
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	var city: Node = load("res://main.tscn").instantiate()
	root.add_child(city)
	for i in 360:
		if city._started: break
		await physics_frame
	if not city._started: quit(2); return
	var p: Player = city.player
	Profile.set_skin(6)
	p.set_voxel_avatar(true,false)
	var a := p.current_skin_name() == "ZYON · Calle 32"
	var realm: Node = city.mcpy_realm
	realm.enter()
	for i in 460:
		if realm._spawned: break
		await physics_frame
	if not realm._spawned: quit(3); return
	realm._toggle_realm_avatar()
	var b: bool = realm._realm_use_voxel and realm._realm_voxel.skin_name() == "ZYON · Calle 32"
	realm._next_realm_skin()
	var c: bool = realm._realm_voxel.skin_name() == "Pulso Dembow" and Profile.current_skin() == 7
	realm._next_realm_skin()
	var d: bool = realm._realm_voxel.skin_name() == "Umbral Ω" and Profile.current_skin() == 8
	realm.leave()
	var e := p.current_skin_name() == "Umbral Ω"
	var ok := a and b and c and d and e and not paused
	print("ZYON_CAST_OK=",ok," street=",a," portal=",b," pulso=",c," umbral=",d," returns=",e)
	quit(0 if ok else 1)
