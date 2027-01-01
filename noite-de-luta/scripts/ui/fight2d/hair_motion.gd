class_name HairMotion
extends RefCounted
## Física do cabelo e da barba da luta 3D. Em volta da cabeça há pontos de apoio presos ao osso; em cada um, duas
## massas em série presas por mola: o meio do fio e a ponta. Como o apoio anda com a cabeça de verdade, o tranco do
## soco, o giro do gancho, a queda e a virada no chão já trazem o balanço, e a gravidade puxa o fio para baixo no
## mundo, não para o queixo. O shader dos fios mistura os seis pontos pela posição da raiz: quando a cabeça gira,
## um lado atrasa para a frente e o outro para trás.
## O tempo é o da luta mostrada. Na reprise lenta o cabelo também vai devagar.

const SIDES := [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]
const GRAVITY := 45.6 ## 9,8 m/s² em unidades da luta (1 U = 21,5 cm)
const STEP := 1.0 / 130.0
const DAMPING := 0.58
const JUMP := 2.6 ## Passo de cabeça que só existe em corte de câmera.

var mid := PackedVector3Array()
var tip := PackedVector3Array()
## Velocidade da ponta mais rápida no mundo, em U/s, e onde ela está: daqui sai a água do cabelo molhado.
var whip := 0.0
var _at: Array[Vector3] = []
var _m: Array[Vector3] = []
var _t: Array[Vector3] = []
var _mv: Array[Vector3] = []
var _tv: Array[Vector3] = []
var _was: Array[Vector3] = []
var _stiff := 0.0
var _damp := 0.0
var _tip_stiff := 0.0
var _tip_damp := 0.0
## O ar segura a ponta: fio curto não passa de um lado ao outro num quadro só.
var _pace := 5.0
var _fresh := true
var _unit := 1.0


## `length` é o comprimento do fio em dm; `hertz`, o ritmo do fio curto. Fio comprido balança devagar e pende. Um fio de
## 4 cm vibra perto de 11 vezes por segundo, e o ar e os vizinhos seguram quase tudo: ele responde ao soco e para.
static func make(center: Vector3, radius: float, length: float, hertz: float, unit: float, points: Array = SIDES) -> HairMotion:
	var h := HairMotion.new()
	h._unit = unit
	var f := lerpf(hertz, 2.3, smoothstep(0.25, 2.2, length)) * TAU
	h._stiff = f * f
	h._damp = 2.0 * DAMPING * f
	var g := f * 0.84
	h._tip_stiff = g * g
	h._tip_damp = 2.0 * DAMPING * g
	h._pace = lerpf(4.5, 20.0, smoothstep(0.25, 2.2, length))
	for p: Vector3 in points:
		h._at.append(center + p * radius)
	for list: Array in [h._m, h._t, h._mv, h._tv, h._was]:
		list.resize(points.size())
		list.fill(Vector3.ZERO)
	h.mid.resize(points.size())
	h.tip.resize(points.size())
	return h


func reset() -> void:
	_fresh = true
	whip = 0.0
	mid.fill(Vector3.ZERO)
	tip.fill(Vector3.ZERO)


## `head` leva do repouso para a pose. Devolve em `mid` e `tip` o atraso de cada ponto, no quadro da cabeça, em dm.
func step(head: Transform3D, dt: float, wet := 0.0) -> void:
	if dt < 0.0:
		reset()
	var n := _at.size()
	if _fresh or (head * _at[0]).distance_squared_to(_was[0]) > JUMP * JUMP:
		for i in n:
			_was[i] = head * _at[i]
			_m[i] = _was[i]
			_t[i] = _was[i]
			_mv[i] = Vector3.ZERO
			_tv[i] = Vector3.ZERO
		_fresh = false
		return
	if dt <= 0.00001:
		return
	dt = minf(dt, 0.05)
	var turn := head.basis.orthonormalized()
	# O corte já foi penteado com a cabeça em pé. Pesa só o que muda quando ela deita.
	var pull := (Vector3.DOWN - turn * Vector3.DOWN) * GRAVITY
	var parts := clampi(ceili(dt / STEP), 1, 6)
	var h := dt / parts
	var heavy := 1.0 - 0.34 * wet # fio molhado pesa mais e balança mais devagar
	var back := turn.transposed()
	var scale := 1.0 / _unit
	whip = 0.0
	for i in n:
		var goal := head * _at[i]
		var drive := (goal - _was[i]) / dt
		var a := _was[i]
		var m := _m[i]
		var t := _t[i]
		var mv := _mv[i]
		var tv := _tv[i]
		for k in parts:
			a += drive * h
			mv += ((a - m) * (_stiff * heavy) + (drive - mv) * _damp + pull) * h
			tv += ((m - t) * (_tip_stiff * heavy) + (mv - tv) * _tip_damp + pull) * h
			m += mv * h
			t += tv * h
		# Ninguém estica o fio, e ele não troca de lado de uma vez.
		m = a + (m - a).limit_length(0.42)
		t = m + (t - m).limit_length(0.52)
		var was := _t[i] - _was[i]
		t = a + was + ((t - a) - was).limit_length(_pace * dt)
		whip = maxf(whip, tv.length())
		_was[i] = goal
		_m[i] = m
		_t[i] = t
		_mv[i] = mv
		_tv[i] = tv
		mid[i] = back * (m - a) * scale
		tip[i] = back * (t - a) * scale
