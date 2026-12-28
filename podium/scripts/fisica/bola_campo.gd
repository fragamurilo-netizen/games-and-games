class_name BolaCampo
extends RefCounted
## A bola do futebol em jogo, no gramado, na quadra e na areia. Voo e quique vêm de `Bola`; aqui entra o que acontece rente ao
## chão: a bola que cai escorrega, agarra e passa a rolar, e a que rola perde velocidade por causa do piso e do ar.
## Um estado é [posição, velocidade, giro em rad/s]. Partida, previsão, mira do passe e goleiro usam a mesma conta.
##
## Rolagem: freio = a + b v. Na grama seca a = 0,62 m/s² e b = 0,28 1/s: solta a 3,4 m/s (rampa do teste da FIFA) ela anda uns
## 5 m, no meio da faixa de 4 a 10 m, e a 10 m/s perde 3,4 m/s por segundo, já com o ar. `freio` é o do campo (0,42 = grama seca).

const FREIO := 0.42
const A := 0.62
const B := 0.28
const PARADA := 0.05
const AGARRA := 0.38            # atrito de quem escorrega antes de rolar
const GIRA := 0.35              # quanto o giro de lado morre por segundo no chão


## Distância rolada em dt e a velocidade na saída. Não depende do tamanho do passo.
static func rola(v: float, freio: float, dt: float) -> Vector2:
	if v <= 0.0:
		return Vector2.ZERO
	var b := B * freio / FREIO
	var w := A / B
	var anda := minf(dt, log(1.0 + v / w) / b)
	var d := exp(-b * anda)
	return Vector2((v + w) * (1.0 - d) / b - w * anda, maxf(0.0, (v + w) * d - w))


## Velocidade de saída para chegar a d metros ainda a `fim` m/s.
static func saida(d: float, fim: float, freio: float) -> float:
	var b := B * freio / FREIO
	var w := A / B
	var v := fim + d * b + 0.5
	for i in 6:
		var falta := (v - fim) / b - w * log((v + w) / (fim + w)) / b - d
		v = maxf(fim, v - falta * b * (v + w) / maxf(v, 0.5))
	return v


## Tempo para rolar d metros saindo a v. Se ela para antes, o tempo até parar.
static func demora(d: float, v: float, freio: float) -> float:
	var b := B * freio / FREIO
	var w := A / B
	var para := log(1.0 + v / w) / b
	if rola(v, freio, para).x <= d:
		return para
	var t := d / maxf(v, 0.1)
	for i in 8:
		var q := rola(v, freio, t)
		t = minf(para, t + (d - q.x) / maxf(q.y, 0.2))
	return t


## Um passo de dt segundos. q ganha o novo estado; sem o giro (dois itens), a bola no chão já vem rolando.
static func passo(q: Array, tipo: String, r: float, freio: float, pula: float, atrito: float, dt: float) -> void:
	var p: Vector3 = q[0]
	var v: Vector3 = q[1]
	var tem := q.size() > 2
	var w: Vector3 = q[2] if tem else Vector3.ZERO
	if p.y <= r + 0.0001 and absf(v.y) < 0.10:
		v.y = 0.0
		var s := v.length()
		if s < PARADA and w.length() * r < 0.2:
			q[1] = Vector3.ZERO
			if tem:
				q[2] = Vector3.ZERO
			q[0] = Vector3(p.x, r, p.z)
			return
		# velocidade do ponto que toca o chão: enquanto não zera, a bola escorrega e o atrito a põe para rolar
		var solto := v - w.cross(Vector3.UP) * r if tem else Vector3.ZERO
		solto.y = 0.0
		var ds := solto.length()
		if ds > 0.05:
			var i := float(Bola.K[tipo]["i"])
			var dv := minf(AGARRA * atrito * Bola.G * dt, ds * i / (1.0 + i))
			var n := solto / ds
			v -= n * dv
			w += Vector3.UP.cross(n) * (dv / (i * r))
			s = v.length()
		var m := rola(s, freio, dt)
		var rumo := v / s if s > 0.0001 else Vector3.ZERO
		# o giro de lado entorta um pouco a rolagem, como no passe de três dedos
		if tem and s > 0.5:
			rumo = rumo.rotated(Vector3.UP, clampf(w.y * r / s, -1.0, 1.0) * 0.055 * dt * minf(s, 12.0))
		q[0] = Vector3(p.x, r, p.z) + rumo * m.x
		q[1] = rumo * m.y
		if tem:
			var lado := w.y * exp(-dt / GIRA)
			if ds <= 0.05:
				w = Vector3.UP.cross(rumo) * (m.y / r)
			w.y = lado
			q[2] = w
		return
	var o := Bola.passo(tipo,p,v,w,Vector3.ZERO,dt)
	if o[0].y < r and o[1].y < 0.0:
		# Integra até a raiz da parábola, usa velocidade e rotação de
		# impacto e aplica o tempo restante ao movimento já rebatido.
		var gravity := maxf(0.01,(v.y-float(o[1].y))/maxf(dt,0.000001))
		var touch := clampf((v.y+sqrt(v.y*v.y+2.0*gravity*maxf(0.0,p.y-r)))/gravity,0.0,dt)
		var hit := Bola.passo(tipo,p,v,w,Vector3.ZERO,touch)
		var left := dt-touch
		p = hit[0]
		p.y = r
		v = hit[1]
		w = hit[2]
		if v.y < -0.55:
			var b := Bola.quica(tipo,v,w,Vector3.UP,{"e":pula,"mu":0.55*atrito,"cede":0.0})
			v = b[0]
			w = b[1]
		if v.y < 0.45:
			v.y = 0.0
			p += v * left
		elif left > 0.0:
			o = Bola.passo(tipo,p,v,w,Vector3.ZERO,left)
			p = o[0]
			v = o[1]
			w = o[2]
			if p.y < r:
				p.y = r
				v.y = 0.0
	else:
		p = o[0]
		v = o[1]
		w = o[2]
	q[0] = p
	q[1] = v
	if tem:
		q[2] = w


## Giro (rad/s) de quem rola sem escorregar.
static func rolando(v: Vector3, r: float) -> Vector3:
	return Vector3.UP.cross(v) / r


## Velocidade de saída para ir de `de` a `ate` pelo ar em T segundos, com o giro dado.
static func mira(tipo: String, de: Vector3, ate: Vector3, T: float, giro: Vector3) -> Vector3:
	return Bola.mira(tipo, de, ate, T, giro)
