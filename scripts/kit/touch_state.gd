class_name TouchState
extends RefCounted
## Estado compartido de los controles tactiles (ANALOGICO).
## TouchControls lo escribe; Player y Car lo leen. Todo se pone a cero al perder el foco.
## Kit comun: copiar scripts/kit/* a otro proyecto Godot y leer TouchState en player/coche.

static var active: bool = false        # hay controles tactiles en pantalla
static var in_vehicle: bool = false    # el esquema cambia a volante + pedales
static var move := Vector2.ZERO        # a pie: x derecha(+), y adelante(+); magnitud 0..1 (ya con zona muerta y curva)
static var sprint: bool = false        # a pie: stick empujado hasta el borde
static var steer: float = 0.0          # coche: derecha(+), -1..1
static var throttle: float = 0.0       # coche: acelerar(+) / frenar-marcha atras(-), -1..1
static var handbrake: bool = false
static var nitro: bool = false
static var fire: bool = false
static var aim: bool = false
static var look := Vector2.ZERO        # pixeles de arrastre acumulados desde la ultima lectura
static var look_scale: float = 1.0     # sensibilidad de camara (ajustable)

## Devuelve y borra el giro de camara acumulado (en pixeles del viewport).
static func take_look() -> Vector2:
	var l := look
	look = Vector2.ZERO
	return l

static func clear() -> void:
	move = Vector2.ZERO
	sprint = false
	steer = 0.0
	throttle = 0.0
	handbrake = false
	nitro = false
	fire = false
	aim = false
	look = Vector2.ZERO
