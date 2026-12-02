extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var g: Node = load("res://main.tscn").instantiate()
	root.add_child(g)
	for i in 350:
		if g._started and g.player.is_on_floor():
			break
		await physics_frame
	var p: Player = g.player
	var ready: bool = g._started and p.is_on_floor()
	var stable := true
	var max_pulse := 0.0
	var yaw := p.yaw
	var pitch := p.pitch
	p._update_camera(0.0)
	var axis: Vector3 = p.cam.global_basis.z
	for i in 12:
		g.physics_mod.add_shake(1.0)
		p._update_camera(1.0 / 60.0)
		stable = stable and absf(p.yaw - yaw) < 0.001 and absf(p.pitch - pitch) < 0.001 and p.cam.global_basis.z.is_equal_approx(axis)
		max_pulse = maxf(max_pulse, absf(g.physics_mod.camera_lens_pulse()))
		await physics_frame
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(5,5,0.12)
	shape.shape = box
	wall.add_child(shape)
	g.add_child(wall)
	wall.global_transform = Transform3D(p.cam.global_basis, p.global_position + Vector3.UP * 1.62 + axis * 1.8)
	await physics_frame
	await physics_frame
	p._update_camera(1.0 / 60.0)
	var shortened := p._boom_length < 1.8 and p._boom_length > 0.5
	wall.queue_free()
	await physics_frame
	await physics_frame
	p._update_camera(1.0 / 60.0)
	var eased := p._boom_length < 3.0
	for i in 55:
		await physics_frame
	var back := p._boom_length > 3.0 and is_zero_approx(g.physics_mod.camera_lens_pulse())
	var ok: bool = ready and stable and max_pulse <= 1.601 and shortened and eased and back
	print("DESTRUCTION_CAMERA_OK=",ok," map=",g.world.is_sa," stable_aim=",stable," lens=",max_pulse," wall=",shortened," recovery=",eased and back)
	quit(0 if ok else 1)
