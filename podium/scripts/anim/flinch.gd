class_name Flinch
extends RefCounted
## Resposta do corpo a uma pancada, por cima de qualquer movimento: molas no tronco, na cabeça, nos braços e na coluna
## baixa. O golpe dá velocidade às molas; a cabeça fica para trás do tronco (chicote) e os braços abrem para equilibrar.

const Bn := preload("res://scripts/athlete/bones.gd")
## osso, rigidez (1/s²), amortecimento (1/s), quanto pega do golpe alto e do baixo
const S := [
	[Bn.COLUNA, 130.0, 15.0, 0.55, 1.0],
	[Bn.PEITO, 170.0, 17.0, 1.0, 0.5],
	[Bn.PESCOCO, 210.0, 16.0, 0.9, -0.45],
	[Bn.CABECA, 240.0, 17.0, 1.25, -0.5],
	[Bn.BRACO_E, 90.0, 13.0, -0.7, -0.5],
	[Bn.BRACO_D, 90.0, 13.0, -0.7, -0.5],
]
var on := false
var _x: Array[Vector3] = []
var _v: Array[Vector3] = []


func _init() -> void:
	_x.resize(S.size())
	_v.resize(S.size())


## dir: para onde o golpe empurra (espaço do atleta); k: força (1 = um soco forte); high: 1 na cabeça, 0 no quadril;
## spin: torção no eixo do corpo (soco cruzado, ombro que passa).
func hit(dir: Vector3, k: float, high := 0.7, spin := 0.0) -> void:
	var d := Vector3(dir.x, 0, dir.z)
	if d.length() < 1e-3:
		return
	var ax := Vector3.UP.cross(d.normalized())
	for i in S.size():
		var g := lerpf(float(S[i][4]), float(S[i][3]), clampf(high, 0.0, 1.0))
		var tw := spin * (0.5 if i < 2 else (0.9 if i < 4 else 0.0))
		_v[i] += (ax * g + Vector3.UP * tw) * k * 5.5
		_v[i] = _v[i].limit_length(11.0)
	on = true


func step(p: Pose, dt: float) -> void:
	var e := 0.0
	var n := maxi(1, ceili(dt / 0.012))
	var h := dt / n
	for i in S.size():
		var x := _x[i]
		var v := _v[i]
		for j in n:
			v += (-x * float(S[i][1]) - v * float(S[i][2])) * h
			x += v * h
		_x[i] = x.limit_length(0.75)
		_v[i] = v
		var a := _x[i].length()
		e += a + v.length() * 0.05
		if a > 1e-4:
			var b: int = S[i][0]
			p.q[b] = p.q[b] * Quaternion(_x[i] / a, a)
	if e < 0.004:
		on = false
