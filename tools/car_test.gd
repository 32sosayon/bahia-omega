extends SceneTree
## Medidor de manejo de coches (sin gráficos): godot --headless --path . --script tools/car_test.gd
## Mide aceleración, frenada, giro y daño por choque con el coche del juego sobre suelo plano.

var car: Car
var t: float = 0.0
var phase: int = 0
var log_lines: Array[String] = []
var start_pos := Vector3.ZERO
var phase_t: float = 0.0
var wall: StaticBody3D

func _initialize() -> void:
	var ground := StaticBody3D.new()
	var gs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2000, 2, 2000)
	gs.shape = box
	gs.position = Vector3(0, -1, 0)
	ground.add_child(gs)
	ground.collision_layer = 1
	root.add_child(ground)
	_spawn_car()

func _spawn_car() -> void:
	if car != null:
		car.queue_free()
	var id: String = OS.get_environment("CAR") if OS.get_environment("CAR") != "" else "SULTAN"
	car = Car.new()
	car.setup(Handling.get_spec(id), null)
	car.driver = Car.Driver.PLAYER
	if OS.get_environment("BRK") != "":
		car._brake_n = float(OS.get_environment("BRK"))
	if OS.get_environment("SLIP") != "":
		car._slip = float(OS.get_environment("SLIP"))
		for w in car.wheels:
			w.wheel_friction_slip = car._slip
	root.add_child(car)
	car.global_position = Vector3(0, 0.8, 0)
	car.linear_velocity = Vector3.ZERO
	TouchState.active = true
	TouchState.in_vehicle = true
	TouchState.throttle = 0.0
	TouchState.steer = 0.0
	TouchState.handbrake = false
	phase_t = 0.0

func _physics_process(delta: float) -> bool:
	t += delta
	phase_t += delta
	var fs: float = car.forward_speed()
	match phase:
		0: # acelerar hasta 25 m/s
			TouchState.throttle = 1.0
			if fs >= 25.0 or phase_t > 20.0:
				log_lines.append("ACEL 0->25 m/s: %.2f s (max_kmh spec %s)" % [phase_t, str(car.spec.get("max_kmh"))])
				phase = 1
				phase_t = 0.0
				start_pos = car.global_position
		1: # frenar con S (marcha atras = freno)
			TouchState.throttle = -1.0
			if int(phase_t * 4.0) != int((phase_t - delta) * 4.0):
				log_lines.append("   frenando t=%.2f v=%.1f brake=%.0f" % [phase_t, fs, car.brake])
			if fs <= 0.5 or phase_t > 15.0:
				log_lines.append("FRENO 25->0: %.2f s, %.1f m" % [phase_t, car.global_position.distance_to(start_pos)])
				phase = 2
				phase_t = 0.0
		2: # acelerar otra vez a 15 y girar
			TouchState.throttle = 0.6 if fs < 15.0 else 0.15
			if phase_t > 5.0:
				phase = 3
				phase_t = 0.0
				start_pos = car.global_position
		3:
			TouchState.throttle = 0.35 if fs < 15.0 else 0.1
			TouchState.steer = 1.0
			if phase_t > 3.0:
				var yr: float = absf(car.angular_velocity.y)
				var lat: float = absf((car.global_transform.basis.inverse() * car.linear_velocity).x)
				log_lines.append("GIRO a %.1f m/s: yaw %.2f rad/s, deslizamiento lateral %.1f m/s, radio %.1f m" % [fs, yr, lat, (fs / maxf(0.01, yr))])
				phase = 4
				phase_t = 0.0
		4: # choque contra pared a ~20 m/s
			TouchState.steer = 0.0
			TouchState.throttle = 0.0
			_spawn_car()
			wall = StaticBody3D.new()
			var cs := CollisionShape3D.new()
			var b := BoxShape3D.new()
			b.size = Vector3(20, 4, 1)
			cs.shape = b
			wall.add_child(cs)
			wall.collision_layer = 1
			wall.position = Vector3(0, 2, 60)
			root.add_child(wall)
			phase = 5
		5:
			TouchState.throttle = 1.0
			if phase_t > 14.0 or car.wrecked:
				log_lines.append("CHOQUE de frente a pared (acelerando 60 m): salud %.0f%%, destruido=%s, vel_max=%.1f" % [car.health, str(car.wrecked), car._prev_vel.length()])
				phase = 6
		6:
			for l in log_lines:
				print("[car_test] ", l)
			quit()
	return false
