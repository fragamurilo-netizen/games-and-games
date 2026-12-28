class_name Arremessos
extends RefCounted
## Peso, disco e martelo: soltura e giro, na ordem em que o corpo de um lançador trabalha. Não há captação livre destes gestos,
## então eles são escritos pela biomecânica: a bacia abre antes do tronco, o tronco antes do braço, a perna esquerda trava,
## e depois da soltura os pés trocam para o corpo não sair do círculo. Destro; +Z é o setor; medidas para o quadril a 0,95 m.
## As mãos são dadas a partir do ombro, no referencial do peito, e viram alvo no referencial do atleta.

static var _k := {}


static func keys(nome: String) -> Array:
	if not _k.has(nome):
		_k[nome] = _peso() if nome == "peso" else (_disco() if nome == "disco" else _martelo())
	return _k[nome]


static func do_corpo(a: Athlete, nome: String) -> Array:
	return Gestos.escala(a, keys(nome))


## Um quadro: bacia, tronco (giro e inclinação em graus) e pés; a cabeça gira o quanto `olho` pede em relação ao setor.
static func _q(hip: Vector3, rot: Vector3, spine: Vector3, fl: Vector3, fr: Vector3, pe_e: float, pe_d: float, olho: Variant = null) -> Dictionary:
	var r := {"hip": hip, "rot": rot, "spine": spine, "fl": fl, "fr": fr, "flf": _rumo(pe_e), "frf": _rumo(pe_d)}
	var y := 0.0 if olho == null else clampf(float(olho) - rot.y - spine.y, -72.0, 72.0)
	r["head"] = Vector3(-0.5 * (rot.x + spine.x), y, 0)
	return r


static func _rumo(graus: float) -> Vector3:
	return Vector3(sin(deg_to_rad(graus)), 0, cos(deg_to_rad(graus)))


static func _peito(r: Dictionary) -> Quaternion:
	var sp: Vector3 = r["spine"]
	return Athlete._eul(r["rot"]) * Athlete._eul(sp * 0.55) * Athlete._eul(sp * 0.45)


static func ombro(r: Dictionary, lado: float) -> Vector3:
	var q0 := Athlete._eul(r["rot"])
	var q1 := q0 * Athlete._eul((r["spine"] as Vector3) * 0.55)
	return (r["hip"] as Vector3) + q0 * Vector3(0, 0.10, 0) + q1 * Vector3(0, 0.16, 0) + _peito(r) * Vector3(0.17 * lado, 0.22, 0)


## Mão a `alcance` do ombro, no rumo `d` (no peito, ou no mundo com `solto`); `polo` é para onde aponta o cotovelo, no peito.
static func _mao(r: Dictionary, k: String, d: Vector3, alcance: float, polo: Vector3, solto := false) -> void:
	var q := _peito(r)
	var v := d.normalized() if solto else q * d.normalized()
	r[k] = ombro(r, 1.0 if k == "hl" else -1.0) + v * alcance
	r[k + "p"] = q * polo


static func _peso() -> Array:
	var a := []
	var empurra := Vector3(0.04, 0.62, 0.78)
	var f := Vector3(0.16, 0.085, 0.42)
	# apoio duplo: de costas, peso na perna direita dobrada, o ferro preso ao pescoço
	var r := _q(Vector3(-0.05, 0.79, -0.14), Vector3(10, -88, -12), Vector3(8, -18, -8), f, Vector3(-0.10, 0.10, -0.30), -25, -70)
	_mao(r, "hr", Vector3(0.10, 0.12, 0.13), 0.20, Vector3(-1, -0.35, 0.2))
	_mao(r, "hl", Vector3(0.45, 0.05, 0.85), 0.50, Vector3(1, -0.4, 0))
	a.append([0.0, r])
	# a bacia abre primeiro
	r = _q(Vector3(-0.02, 0.86, 0.0), Vector3(3, -34, -8), Vector3(2, -34, -6), f, Vector3(-0.10, 0.125, -0.28), -15, -25)
	_mao(r, "hr", Vector3(0.10, 0.13, 0.13), 0.20, Vector3(-1, -0.2, 0.1))
	_mao(r, "hl", Vector3(0.95, 0.35, 0.45), 0.56, Vector3(0.4, -1, -0.2))
	a.append([0.07, r])
	# o peito chega, o braço só agora empurra
	r = _q(Vector3(0.0, 0.94, 0.09), Vector3(-5, 2, -3), Vector3(-9, -6, -2), f, Vector3(-0.10, 0.145, -0.26), -10, 0, 0)
	_mao(r, "hr", empurra, 0.32, Vector3(-1, 0.1, 0.0), true)
	_mao(r, "hl", Vector3(0.9, -0.1, -0.1), 0.42, Vector3(0.3, -1, -0.5))
	a.append([0.12, r])
	r = _q(Vector3(0.03, 0.985, 0.16), Vector3(-3, 20, 3), Vector3(-6, 18, 4), f, Vector3(-0.10, 0.16, -0.22), -10, 12, 4)
	_mao(r, "hr", empurra, 0.68, Vector3(-1, 0.2, 0.0), true)
	_mao(r, "hl", Vector3(0.55, -0.7, -0.2), 0.36, Vector3(0.3, -0.6, -1))
	a.append([0.16, r])
	r = _q(Vector3(0.02, 0.97, 0.22), Vector3(8, 36, 5), Vector3(6, 24, 4), f + Vector3(0, 0.03, -0.03), Vector3(-0.09, 0.20, -0.05), -5, 25, 6)
	_mao(r, "hr", Vector3(0.30, 0.42, 0.85), 0.62, Vector3(-1, -0.2, 0.0), true)
	_mao(r, "hl", Vector3(0.6, -0.6, -0.5), 0.42, Vector3(0.3, -0.5, -1))
	a.append([0.26, r])
	# troca dos pés: o direito cai no anteparo, a perna esquerda sobe atrás e segura o corpo
	r = _q(Vector3(-0.01, 0.86, 0.26), Vector3(20, 52, 3), Vector3(14, 16, 0), Vector3(0.14, 0.42, -0.30), Vector3(-0.03, 0.085, 0.40), 40, 48, 8)
	_mao(r, "hr", Vector3(0.45, -0.15, 0.88), 0.56, Vector3(-1, -0.6, 0.0), true)
	_mao(r, "hl", Vector3(0.85, 0.0, -0.5), 0.50, Vector3(0.2, -0.6, -1))
	a.append([0.42, r])
	r = _q(Vector3(-0.01, 0.84, 0.20), Vector3(17, 62, 0), Vector3(12, 10, 0), Vector3(0.10, 0.33, -0.34), Vector3(-0.03, 0.085, 0.40), 50, 55, 10)
	_mao(r, "hr", Vector3(-0.5, -0.45, 0.65), 0.52, Vector3(-0.6, -0.6, -0.4))
	_mao(r, "hl", Vector3(0.95, -0.15, -0.2), 0.54, Vector3(0.1, -0.6, -1))
	a.append([0.72, r])
	r = _q(Vector3(0.0, 0.92, 0.13), Vector3(6, 50, 0), Vector3(4, 0, 0), Vector3(0.12, 0.085, -0.06), Vector3(-0.05, 0.085, 0.34), 55, 50, 8)
	_mao(r, "hr", Vector3(-0.35, -0.9, 0.2), 0.55, Vector3(-0.3, 0, -1))
	_mao(r, "hl", Vector3(0.35, -0.9, 0.2), 0.55, Vector3(0.3, 0, -1))
	a.append([1.25, r])
	return a


static func _disco() -> Array:
	var a := []
	var f := Vector3(0.16, 0.085, 0.42)
	var baixo := Vector3(-0.2, -1, -0.3)
	# apoio duplo: a bacia já virou, o braço fica o mais longe possível atrás
	var r := _q(Vector3(-0.04, 0.81, -0.13), Vector3(4, -92, -9), Vector3(5, -44, -4), f, Vector3(-0.10, 0.10, -0.30), -30, -80)
	_mao(r, "hr", Vector3(-1, -0.10, -0.40), 0.62, baixo)
	_mao(r, "hl", Vector3(0.75, 0.15, 0.65), 0.54, Vector3(0.6, -1, 0))
	a.append([0.0, r])
	r = _q(Vector3(-0.01, 0.86, -0.02), Vector3(1, -46, -7), Vector3(0, -50, -3), f, Vector3(-0.10, 0.125, -0.28), -15, -38)
	_mao(r, "hr", Vector3(-1, -0.18, -0.45), 0.63, baixo)
	_mao(r, "hl", Vector3(0.95, 0.30, 0.35), 0.58, Vector3(0.4, -1, 0))
	a.append([0.07, r])
	r = _q(Vector3(0.02, 0.93, 0.07), Vector3(-4, -10, -4), Vector3(-7, -26, 0), f, Vector3(-0.10, 0.145, -0.26), -10, -8, 0)
	_mao(r, "hr", Vector3(-1, -0.05, -0.22), 0.64, baixo)
	_mao(r, "hl", Vector3(0.95, 0.0, 0.0), 0.46, Vector3(0.2, -1, -0.5))
	a.append([0.12, r])
	# solta com o braço esticado na altura do ombro, a perna esquerda travada
	r = _q(Vector3(0.04, 0.985, 0.14), Vector3(-3, 12, 1), Vector3(-6, 8, 3), f, Vector3(-0.10, 0.16, -0.22), -8, 10, 4)
	_mao(r, "hr", Vector3(-0.92, 0.14, 0.36), 0.64, baixo)
	_mao(r, "hl", Vector3(0.6, -0.6, -0.2), 0.36, Vector3(0.3, -0.6, -1))
	a.append([0.17, r])
	r = _q(Vector3(0.03, 0.96, 0.20), Vector3(5, 46, 4), Vector3(4, 30, 3), f + Vector3(0, 0.03, -0.04), Vector3(-0.09, 0.20, -0.02), 10, 38, 8)
	_mao(r, "hr", Vector3(-0.30, 0.28, 0.90), 0.60, Vector3(-0.8, -0.7, 0))
	_mao(r, "hl", Vector3(0.8, -0.35, -0.55), 0.46, Vector3(0.3, -0.5, -1))
	a.append([0.27, r])
	r = _q(Vector3(0.0, 0.86, 0.24), Vector3(12, 88, 2), Vector3(9, 26, 0), Vector3(-0.04, 0.38, -0.24), Vector3(0.0, 0.085, 0.38), 85, 78, 40)
	_mao(r, "hr", Vector3(0.45, 0.10, 0.80), 0.52, Vector3(-0.7, -0.8, 0))
	_mao(r, "hl", Vector3(0.9, 0.0, -0.45), 0.54, Vector3(0.2, -0.6, -1))
	a.append([0.44, r])
	# o corpo ainda gira por cima do pé direito até a sobra acabar
	r = _q(Vector3(0.02, 0.85, 0.24), Vector3(10, 126, 0), Vector3(7, 12, 0), Vector3(-0.20, 0.27, -0.10), Vector3(0.0, 0.085, 0.38), 120, 112, 60)
	_mao(r, "hr", Vector3(-0.35, -0.2, 0.85), 0.52, Vector3(-0.7, -0.8, 0))
	_mao(r, "hl", Vector3(0.98, -0.05, -0.15), 0.56, Vector3(0.1, -0.6, -1))
	a.append([0.78, r])
	r = _q(Vector3(0.0, 0.92, 0.17), Vector3(4, 104, 0), Vector3(3, -8, 0), Vector3(0.02, 0.085, -0.06), Vector3(0.0, 0.085, 0.38), 105, 100, 20)
	_mao(r, "hr", Vector3(-0.35, -0.9, 0.2), 0.55, Vector3(-0.3, 0, -1))
	_mao(r, "hl", Vector3(0.35, -0.9, 0.2), 0.55, Vector3(0.3, 0, -1))
	a.append([1.35, r])
	return a


static func _martelo() -> Array:
	var a := []
	var fe := Vector3(0.05, 0.085, 0.25)
	var fd := Vector3(0.05, 0.085, -0.25)
	var pe := Vector3(1, -0.4, 0)
	var pd := Vector3(-1, -0.4, 0)
	# [tempo, bacia, giro, tronco, mãos (do meio dos ombros), pés, rumo dos pés, olhar]
	for k: Array in [
			[0.0, Vector3(0.0, 0.80, 0), Vector3(-10, -90, 0), Vector3(-4, 0, 0), Vector3(0, -0.45, 0.9), fe, fd, -74, -106, null],
			[0.08, Vector3(0.04, 0.88, 0.01), Vector3(-11, -84, 0), Vector3(-6, 4, 0), Vector3(0, -0.15, 1), fe, fd, -72, -96, null],
			[0.17, Vector3(0.07, 0.975, 0.03), Vector3(-12, -72, 0), Vector3(-15, 10, 0), Vector3(0.05, 0.52, 0.86), fe + Vector3(0, 0.02, 0), fd + Vector3(0, 0.05, 0), -66, -76, -60],
			[0.27, Vector3(0.05, 0.985, 0.05), Vector3(-9, -58, 0), Vector3(-14, 16, 0), Vector3(0.18, 0.95, 0.42), fe + Vector3(0, 0.02, 0), fd + Vector3(0, 0.07, 0.01), -56, -58, -20]]:
		var r := _q(k[1], k[2], k[3], k[5], k[6], k[7], k[8], k[9])
		var meio := (ombro(r, 1.0) + ombro(r, -1.0)) * 0.5 + _peito(r) * (k[4] as Vector3).normalized() * 0.56
		var x := _peito(r) * Vector3(0.035, 0, 0)
		r["hl"] = meio + x
		r["hr"] = meio - x
		r["hlp"] = _peito(r) * pe
		r["hrp"] = _peito(r) * pd
		a.append([k[0], r])
	var r := _q(Vector3(0.03, 0.95, 0.07), Vector3(-1, -28, 0), Vector3(-4, 14, 0), Vector3(0.08, 0.10, 0.27), Vector3(-0.02, 0.16, -0.16), -38, -34, 0)
	_mao(r, "hl", Vector3(0.62, 0.70, 0.35), 0.52, Vector3(1, -0.5, -0.4))
	_mao(r, "hr", Vector3(-0.35, 0.80, 0.50), 0.50, Vector3(-1, -0.5, -0.4))
	a.append([0.45, r])
	r = _q(Vector3(-0.02, 0.90, 0.10), Vector3(4, 14, 0), Vector3(3, 4, 0), Vector3(0.14, 0.085, 0.24), Vector3(-0.17, 0.085, 0.02), -6, 8, 0)
	_mao(r, "hl", Vector3(0.75, -0.35, 0.40), 0.50, Vector3(0.5, -0.6, -1))
	_mao(r, "hr", Vector3(-0.75, -0.30, 0.45), 0.50, Vector3(-0.5, -0.6, -1))
	a.append([0.82, r])
	r = _q(Vector3(-0.01, 0.935, 0.11), Vector3(1, 6, 0), Vector3(1, 0, 0), Vector3(0.14, 0.085, 0.20), Vector3(-0.17, 0.085, 0.02), 12, -14, 0)
	_mao(r, "hl", Vector3(0.30, -0.92, 0.18), 0.55, Vector3(0.3, 0, -1))
	_mao(r, "hr", Vector3(-0.30, -0.92, 0.18), 0.55, Vector3(-0.3, 0, -1))
	a.append([1.4, r])
	return a


# ------------------------------------------------------------------ giro e deslize
const GIRO_Y := [[0.0, 0.0], [0.18, 42.0], [0.40, 190.0], [0.58, 330.0], [0.85, 428.0], [1.0, 452.0]]
const GIRO_Z := [[0.0, 0.0], [0.20, 0.0], [0.40, 0.30], [0.58, 0.62], [0.85, 0.96], [1.0, 1.0]]


static func _curva(t: Array, p: float) -> float:
	var i := 0
	while i < t.size() - 2 and p >= float(t[i + 1][0]):
		i += 1
	var a: Array = t[maxi(i - 1, 0)]
	var b: Array = t[i]
	var c: Array = t[i + 1]
	var d: Array = t[mini(i + 2, t.size() - 1)]
	var u := clampf((p - float(b[0])) / (float(c[0]) - float(b[0])), 0.0, 1.0)
	return cubic_interpolate_in_time(b[1], c[1], a[1], d[1], u, float(c[0]) - float(b[0]), minf(float(a[0]) - float(b[0]), -1e-3), maxf(float(d[0]) - float(b[0]), float(c[0]) - float(b[0]) + 1e-3))


## O corpo do lançador entre a saída, de costas para o setor, e a posição de força (p de 0 a 1), com cada pé preso ao chão
## enquanto apoia. `linear` é o deslize do peso. Volta {pos: (lado, frente) a partir do centro do círculo, giro: graus desde o
## setor, rig}, em metros do atleta, com o rig já no referencial do corpo girado.
static func giro(kind: String, linear: bool, p: float, raio: float, quadril: float) -> Dictionary:
	var s := quadril / 0.95
	var r := raio / s
	var fim := r * 0.55
	var yaw: float
	var pos: Vector2                 # x para a esquerda do setor, y para dentro dele
	var q := {}
	var e0: Vector2
	var d0: Vector2
	var e1 := Vector2(0.16, fim + 0.42)
	var d1 := Vector2(-0.10, fim - 0.30)
	var e: Vector2
	var d: Vector2
	var eh := 0.085
	var dh := 0.085
	var pe_e: float
	var pe_d: float
	if linear:
		yaw = 180.0 + 92.0 * smoothstep(0.62, 1.0, p)
		pos = Vector2(0, lerpf(-r, fim, smoothstep(0.34, 0.86, p)))
		e0 = Vector2(-0.12, -r + 0.26)
		d0 = Vector2(0.06, -r)
		var arma := smoothstep(0.06, 0.28, p) * (1.0 - smoothstep(0.34, 0.46, p))
		var chuta := smoothstep(0.36, 0.78, p)
		e = e0.lerp(e1, chuta) + Vector2(0, 0.22) * arma
		eh += 0.30 * arma + 0.16 * sin(PI * chuta)
		var puxa := smoothstep(0.50, 0.84, p)
		d = d0.lerp(d1, puxa)
		dh += 0.045 * sin(PI * puxa)
		pe_e = 180.0 + 150.0 * smoothstep(0.55, 0.85, p)
		pe_d = 180.0 + 105.0 * puxa
		var fundo := smoothstep(0.08, 0.34, p)
		q = {"hip": Vector3(0, 0.90 - 0.13 * fundo, 0), "rot": Vector3(12 + 34 * fundo - 26 * smoothstep(0.5, 0.95, p), yaw, 0), "spine": Vector3(10 + 12 * fundo, -6, 0)}
	else:
		yaw = 180.0 + _curva(GIRO_Y, p)
		var sobre := smoothstep(0.02, 0.20, p) * (1.0 - smoothstep(0.42, 0.9, p))
		pos = Vector2(-0.13 * sobre, lerpf(-r, fim, _curva(GIRO_Z, p)))
		e0 = Vector2(-0.21, -r)
		d0 = Vector2(0.21, -r)
		# a perna direita varre por fora, em volta do pé esquerdo, e cai no centro
		var va := smoothstep(0.17, 0.58, p)
		var raiz := d1 - e0
		var th := lerpf(0.0, atan2(-raiz.y, raiz.x) + TAU, va)
		d = e0 + Vector2(cos(th), -sin(th)) * (lerpf(0.42, raiz.length(), va) + 0.10 * sin(PI * va))
		dh += 0.20 * sin(PI * va) + 0.03 * float(va >= 1.0)
		# a esquerda empurra, recolhe e corre para o anteparo
		var vb := smoothstep(0.46, 0.84, p)
		e = e0.lerp(e1, vb) + Vector2(-0.20, 0) * sin(PI * vb)
		eh += 0.22 * sin(PI * vb) + 0.035 * smoothstep(0.08, 0.2, p) * float(vb <= 0.0)
		pe_e = lerpf(minf(yaw + 12.0, 430.0) if p > 0.06 else 192.0, 690.0, vb)
		pe_d = lerpf(168.0, yaw - 4.0, smoothstep(0.15, 0.35, p))
		var voa := sin(PI * smoothstep(0.42, 0.62, p))
		var arma := smoothstep(0.0, 0.09, p) * (1.0 - smoothstep(0.10, 0.30, p))
		q = {"hip": Vector3(0, 0.83 + 0.06 * voa, 0), "rot": Vector3(9, yaw, 5.0 * sobre), "spine": Vector3(7, -24.0 - 34.0 * arma - 14.0 * smoothstep(0.4, 0.8, p), 0)}
	q["fl"] = Vector3(e.x - pos.x, eh, e.y - pos.y)
	q["fr"] = Vector3(d.x - pos.x, dh, d.y - pos.y)
	q["flf"] = _rumo(pe_e)
	q["frf"] = _rumo(pe_d)
	q["head"] = Vector3(-14 if linear else -5, 0, 0)
	if kind == "disco":
		_mao(q, "hr", Vector3(-1, -0.12, -0.42), 0.62, Vector3(-0.2, -1, -0.3))
		_mao(q, "hl", Vector3(0.88, 0.12, 0.42), 0.56, Vector3(0.6, -1, 0))
	else:
		_mao(q, "hr", Vector3(0.10, 0.12, 0.13), 0.20, Vector3(-1, -0.35, 0.2))
		_mao(q, "hl", Vector3(0.35, -0.35, 0.9) if linear else Vector3(0.85, 0.05, 0.5), 0.54, Vector3(1, -0.6, 0))
	# chega na posição de força, que é o primeiro quadro da soltura
	var w := smoothstep(0.74, 1.0, p)
	if w > 0.0:
		var k: Dictionary = keys(kind)[0][1]
		for c: String in q:
			var alvo: Vector3 = k[c]
			if c == "rot":
				alvo.y += 360.0 * roundf((yaw - alvo.y) / 360.0)
			q[c] = (q[c] as Vector3).lerp(alvo, w)
	# o corpo do jogo gira com o atleta: tudo volta para o referencial dele
	var volta := Quaternion(Vector3.UP, -deg_to_rad(yaw))
	for c: String in q:
		if c == "rot":
			q[c] = (q[c] as Vector3) - Vector3(0, yaw, 0)
		elif c not in ["spine", "head"]:
			q[c] = volta * (q[c] as Vector3)
	for c: String in ["hip", "hl", "hr", "fl", "fr"]:
		q[c] = (q[c] as Vector3) * s
	return {"pos": pos * s, "giro": yaw, "rig": q}
