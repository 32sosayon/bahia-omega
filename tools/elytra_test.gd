extends SceneTree
const Flight := preload("res://scripts/kit/elytra_flight.gd")

func _initialize() -> void:
	var f := Flight.new()
	assert(not f.toggle(true, 0.0), "No despega del suelo")
	assert(not f.toggle(false, 3.0), "No se abre durante el ascenso")
	assert(f.toggle(false, -2.0) and f.active, "Se abre en el aire")
	var v := Vector3(0.0, -2.0, -5.0)
	for i in 60:
		v = f.step(v, Vector3.FORWARD, 1.0 / 60.0)
	assert(v.z < -12.0 and v.y > -4.0 and v.y < -1.0, "Planeo hacia adelante con descenso")
	var base := v.length()
	assert(f.request_boost() and f.rockets == 2, "Consume un cohete")
	assert(not f.request_boost(), "No deja repetir sin espera")
	for i in 38:
		v = f.step(v, Vector3(0.0, 0.5, -1.0), 1.0 / 60.0)
	assert(v.length() > base * 1.5 and v.y > 4.0, "Impulso acelera y sube")
	f.cancel()
	assert(f.rockets == 2 and not f.active, "Cerrar no repone carga")
	assert(f.toggle(false, -2.0))
	v = f.step(v, Vector3.RIGHT, 0.08)
	assert(v.x > 0.0 and Vector2(v.x, v.z).length() <= Flight.MAX_SPEED + 0.001, "Dirección y velocidad tope")
	for i in 90:
		v = f.step(v, Vector3.RIGHT, 1.0 / 60.0)
	assert(f.request_boost() and f.rockets == 1)
	for i in 90:
		v = f.step(v, Vector3.RIGHT, 1.0 / 60.0)
	assert(f.request_boost() and f.rockets == 0)
	for i in 90:
		v = f.step(v, Vector3.RIGHT, 1.0 / 60.0)
	assert(not f.request_boost(), "Imposible volar con cohetes infinitos")
	f.land()
	assert(not f.active and f.rockets == Flight.MAX_ROCKETS and f.cooldown == 0.0)
	print("PASS: planeo, descenso, dirección, 3 impulsos, enfriamiento y aterrizaje.")
	_city.call_deferred()

func _city() -> void:
	var floor := StaticBody3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(256.0, 1.0, 256.0)
	var shape := CollisionShape3D.new()
	shape.shape = box
	floor.add_child(shape)
	floor.position.y = -0.5
	root.add_child(floor)
	var p := Player.new()
	p.position = Vector3(0.0, 6.0, 0.0)
	root.add_child(p)
	p.enabled = true
	p.velocity.y = -2.0
	p._toggle_elytra()
	assert(p.elytra.active and p._elytra_mesh.visible, "Élitro de ciudad equipado y visible")
	var before := p.position
	for i in 20:
		await physics_frame
	p._boost_elytra()
	assert(p.elytra.rockets == 2, "Jugador de ciudad consumió un cohete")
	for i in 240:
		await physics_frame
		if p.is_on_floor():
			break
	assert(p.position.distance_to(before) >= 3.0, "Se desplazó de verdad utilizando move_and_slide")
	assert(p.is_on_floor() and not p.elytra.active and p.elytra.rockets == Flight.MAX_ROCKETS,
			"Aterrizaje de ciudad cierra y recarga")
	assert(not p._elytra_mesh.visible and is_equal_approx(p.floor_snap_length, 0.55))
	print("PASS: jugador de ciudad se desplaza, recibe impulso y aterriza con alas ocultas.")
	quit()
