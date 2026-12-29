class_name Voo
extends RefCounted
## Voo inteiro de uma bola, já calculado: arrasto com a queda brusca da bola rápida, efeito Magnus e a deriva da bola
## que vai sem giro. Quem joga consulta a posição e a velocidade em qualquer instante; a previsão e o desenho leem a
## mesma curva, então ninguém corre para um lugar e a bola cai em outro.
##
##   Voo.para("volei", p0, alvo, T, giro, flutua)     sai de p0 e passa pelo alvo em T segundos
##   Voo.solto("volei", p0, v0, T, giro)              sai com a velocidade dada (rebote na fita ou no bloqueio)
##
## flutua: m/s² de lado na bola sem giro. A costura troca o descolamento do ar de um lado para o outro e a bola serpenteia.

const H := 1.0 / 120.0

var P := PackedVector3Array()
var V := PackedVector3Array()
var T := 1.0
var giro := Vector3.ZERO
var _h := H
var _kd := 0.0                     # ½ rho A / m
var _spin_drag := 0.0
var _b: Dictionary
var _amp := 0.0
var _fase := 0.0


static func _novo(tipo: String, tempo: float, w: Vector3, flutua: float) -> Voo:
	var v := Voo.new()
	v.T = maxf(tempo, 0.01)
	v.giro = w
	v._b = Bola.K[tipo]
	v._kd = Bola.fator(v._b) * Ar.rho
	v._spin_drag = Bola.spin_drag(tipo, Ar.rho)
	v._amp = flutua
	v._fase = fposmod(flutua * 37.7, TAU)
	v._h = v.T / maxi(4, ceili(v.T / H))
	return v


static func para(tipo: String, de: Vector3, ate: Vector3, tempo: float, w := Vector3.ZERO, flutua := 0.0) -> Voo:
	var v := _novo(tipo, tempo, w, flutua)
	var u := (ate - de) / v.T + Vector3.UP * (0.5 * Bola.G * v.T)
	for i in 7:
		var falta := ate - v._corre(de, u, false)
		u += falta / v.T
		if falta.length_squared() < 1e-8:
			break
	v._corre(de, u, true)
	# o resto do acerto (décimos de milímetro) entra espalhado no caminho
	var resto := ate - v.P[-1]
	var n := v.P.size() - 1
	for i in n + 1:
		v.P[i] += resto * (float(i) / n)
		v.V[i] += resto / v.T
	return v


static func solto(tipo: String, de: Vector3, vel: Vector3, tempo: float, w := Vector3.ZERO, flutua := 0.0) -> Voo:
	var v := _novo(tipo, tempo, w, flutua)
	v._corre(de, vel, true)
	return v


## Anda até o fim por ponto médio. Devolve o último ponto; com `grava`, guarda o caminho.
func _corre(p: Vector3, v: Vector3, grava: bool) -> Vector3:
	var n := roundi(T / _h)
	var passo := _h
	if grava:
		P.resize(n + 1)
		V.resize(n + 1)
		P[0] = p
		V[0] = v
	elif n > 48:
		# na busca da saída basta metade dos passos
		n = ceili(n * 0.5)
		passo = T / n
	var t := 0.0
	var spin := giro
	var spinning := not giro.is_zero_approx()
	for i in n:
		var a := _acel(v, spin, t)
		var mid := v + a * (passo * 0.5)
		var decay := exp(-_spin_drag * mid.length() * passo * 0.5) if spinning else 1.0
		var m := _acel(mid, spin * decay, t + passo * 0.5)
		spin *= decay * decay
		p += v * passo + m * (passo * passo * 0.5)
		v += m * passo
		t += passo
		if grava:
			P[i + 1] = p
			V[i + 1] = v
	return p


func _acel(v: Vector3, spin: Vector3, t: float) -> Vector3:
	var a := Bola.air_acceleration(_b, v, spin, _kd)
	if _amp != 0.0:
		var s := v.length()
		# dois períodos que não casam; a força cresce onde o arrasto cai (10 a 18 m/s)
		var lado := Vector3(-v.z, 0.0, v.x) / maxf(Vector2(v.x, v.z).length(), 0.1)
		var k := _amp * smoothstep(5.0, 11.0, s)
		a += lado * (k * (sin(t * 7.9 + _fase) + 0.55 * sin(t * 12.7 + _fase * 2.3)))
		a.y += absf(k) * 0.45 * sin(t * 9.3 + _fase * 1.7)
	return a


func _lugar(u: float) -> Vector2:
	var x := clampf(u, 0.0, T) / _h
	var i := mini(int(x), P.size() - 2)
	return Vector2(i, x - i)


## Curva de Hermite entre os pontos: lisa em câmera lenta.
func pos(u: float) -> Vector3:
	var c := _lugar(u)
	var i := int(c.x)
	var k := c.y
	var k2 := k * k
	var k3 := k2 * k
	return P[i] * (2.0 * k3 - 3.0 * k2 + 1.0) + V[i] * ((k3 - 2.0 * k2 + k) * _h) + P[i + 1] * (3.0 * k2 - 2.0 * k3) + V[i + 1] * ((k3 - k2) * _h)


func vel(u: float) -> Vector3:
	var c := _lugar(u)
	var i := int(c.x)
	# Derivada da mesma curva usada para a posição no instante do contato.
	var k := c.y
	var k2 := k * k
	return (P[i + 1] - P[i]) * (6.0 * (k - k2) / _h) + V[i] * (3.0 * k2 - 4.0 * k + 1.0) + V[i + 1] * (3.0 * k2 - 2.0 * k)
