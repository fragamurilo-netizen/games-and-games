class_name TvCam
extends Camera3D
## Câmera de transmissão: segue um ponto com suavidade, corta e treme.

var pos := Vector3(0, 5, 10)
var at := Vector3.ZERO
var zoom := 40.0
var k := 5.0
var shake := 0.0
var _p := Vector3(0, 5, 10)
var _a := Vector3.ZERO
var _z := 40.0
var _t := 0.0


func _init() -> void:
	near = 0.08
	far = 2200.0
	fov = 40.0


func to(p: Vector3, look: Vector3, z := 40.0, speed := 5.0) -> void:
	pos = p
	at = look
	zoom = z
	k = speed


func cut(p: Vector3, look: Vector3, z := 40.0) -> void:
	to(p, look, z, k)
	_p = p
	_a = look
	_z = z
	step(0.0)


func step(dt: float) -> void:
	_t += dt
	var w := 1.0 - exp(-k * dt)
	_p = _p.lerp(pos, w)
	_a = _a.lerp(at, w)
	_z = lerpf(_z, zoom, w)
	shake = maxf(0.0, shake - dt * 1.8)
	var s := shake * shake * 0.25
	var o := Vector3(sin(_t * 47.0), sin(_t * 53.0 + 1.0), sin(_t * 41.0 + 2.0)) * s
	o += Vector3(sin(_t * 0.7), sin(_t * 0.9 + 1.0), 0) * 0.006
	position = _p + o
	if _p.distance_squared_to(_a) > 0.0001:
		var up := Vector3.UP if absf((_a - _p).normalized().y) < 0.99 else Vector3.FORWARD
		look_at_from_position(_p + o, _a + o * 0.5, up)
	fov = _z
