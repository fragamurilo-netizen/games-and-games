class_name TvCam
extends Camera3D
## Câmera de transmissão: segue um ponto com suavidade, corta e treme. As provas pedem o enquadramento
## com to() e cut(); o jogador escolhe a vista (V ou a alavanca direita) e ela é aplicada por cima.

const MODES := ["TV", "Próxima", "Alta", "No atleta"]
static var mode := 0
static var shake_k := 1.0          # opção de acessibilidade: 0 tira o tremor
var locked := false                # provas de mira mandam na câmera
var follow: Callable               # devolve [posição, giro, distância, altura] do atleta, ou [] se não houver
var _yaw := 0.0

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
	var v := _view()
	_p = v[0]
	_a = v[1]
	_z = v[2]
	step(0.0)


func step(dt: float) -> void:
	_t += dt
	var w := 1.0 - exp(-k * dt)
	var v := _view()
	_p = _p.lerp(v[0], w)
	_a = _a.lerp(v[1], w)
	_z = lerpf(_z, v[2], w)
	shake = maxf(0.0, shake - dt * 1.8)
	var s := shake * shake * 0.25 * shake_k
	var o := Vector3(sin(_t * 47.0), sin(_t * 53.0 + 1.0), sin(_t * 41.0 + 2.0)) * s
	o += Vector3(sin(_t * 0.7), sin(_t * 0.9 + 1.0), 0) * 0.006 * shake_k
	position = _p + o
	if _p.distance_squared_to(_a) > 0.0001:
		var up := Vector3.UP if absf((_a - _p).normalized().y) < 0.99 else Vector3.FORWARD
		look_at_from_position(_p + o, _a + o * 0.5, up)
	fov = _z


## Enquadramento pedido pela prova, visto do jeito que o jogador escolheu.
func _view() -> Array:
	if locked or mode == 0:
		return [pos, at, zoom]
	var d := pos - at
	var L := d.length()
	if mode == 3 and follow.is_valid():
		var f: Array = follow.call()
		if f.size() == 4:
			_yaw = lerp_angle(_yaw, float(f[1]), 0.06)
			var fw := Vector3(sin(_yaw), 0, cos(_yaw))
			var c: Vector3 = f[0]
			return [c - fw * float(f[2]) + Vector3.UP * float(f[3]), c + fw * 5.0 + Vector3.UP * float(f[3]) * 0.42, 52.0]
	if mode == 2:
		return [at + Vector3(d.x * 0.78, maxf(d.y, 0.0) + L * 0.55 + 0.5, d.z * 0.78), at, zoom]
	return [at + d * 0.64 + Vector3(0, 0.15, 0), at, zoom]
