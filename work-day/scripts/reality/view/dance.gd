extends RefCounted
## Dança solta: oito estilos no compasso da música, com pés plantados e braços por alvo. A semente
## da pessoa muda amplitude, lado, atraso e braços, então dois sambas nunca saem iguais.
## `beat` conta batidas (o Avatar avança pelo BPM). A dança a dois fica em pair_motion.gd.

const B = preload("res://scripts/actors/human_builder.gd")
const STYLES := ["samba", "funk", "forro", "sertanejo", "eletronica", "timido", "animado", "desajeitado", "balanco"]

static var bpm := 112.0


## Estilo que combina com a pessoa: jeito (extroversão 0..1) e gosto musical, se houver.
static func pick(seed_v: int, extro := 0.5, music := "") -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("danca%d" % seed_v)
	for s: String in STYLES:
		if s != "balanco" and music.to_lower().begins_with(s.left(4)) and rng.randf() < 0.75:
			return s
	if rng.randf() < 0.55 - extro * 0.6:
		return "timido"
	if rng.randf() < 0.14:
		return "desajeitado"
	return ["samba", "funk", "forro", "sertanejo", "eletronica", "animado"][rng.randi_range(0, 5)]


static func _pulse(x: float, sharp := 1.6) -> float:
	return pow(0.5 + 0.5 * cos(TAU * x), sharp)       # 1 na batida


## Vai e vem com parada nas pontas (peso assenta no pé).
static func _step(x: float) -> float:
	var s := sin(PI * x)
	return signf(s) * pow(absf(s), 0.6)


static func apply(a: Object, r: Array, style: String, beat: float) -> Vector3:
	var H: float = a.H
	var v := int(a.style.get("var", 0))
	var rng_a := float(posmod(v, 97)) / 97.0
	var rng_b := float(posmod(v / 97, 89)) / 89.0
	var rng_c := float(posmod(v * 7, 83)) / 83.0
	var amp := lerpf(0.7, 1.2, rng_a) * lerpf(0.75, 1.05, float(a.energy))
	var m := 1.0 if rng_b < 0.5 else -1.0
	var b := beat + (rng_c - 0.5) * 0.12
	var root := Vector3(0, -0.02 * H, 0)
	if style not in STYLES:
		style = STYLES[posmod(v, STYLES.size())]
	# mudança de frase: a cada 16 batidas a pessoa troca os braços e às vezes gira
	var phrase := int(floor(b / 16.0 + rng_a * 4.0))
	var alt := posmod(hash(phrase * 131 + v), 3)
	var P = a.Poses
	match style:
		"balanco":
			var phase := b * PI * 0.5
			var side := sin(phase) * m
			var weight := amp * (0.86 + 0.14 * cos(phase * 0.25))
			var wave := sin(phase * 2.0 - 0.42) * weight
			root += Vector3(0.038 * side, -0.026 + 0.011 * cos(phase * 2.0), 0.012 * sin(phase * 2.0)) * H * weight
			r[B.RAIZ] = a.qz(-10.2 * side * weight) * a.qy(13.7 * wave * m) * a.qx(5.2 * cos(phase * 2.0) * weight)
			r[B.COLUNA] = a.qy(-7.8 * wave * m) * a.qz(6.1 * side * weight) * a.qx(-3.5 * sin(phase - 0.8))
			r[B.PEITO] = a.qz(5.0 * sin(phase - 0.57) * m) * a.qy(-11.5 * wave * m) * a.qx(4.0 * sin(phase - 1.1))
			r[B.CABECA] = a.qz(-5.0 * cos(phase * 0.5)) * a.qy(13.0 * m * cos(phase * 0.5)) * a.qx(-4.0 + 2.0 * wave)
			for s: int in [1, -1]:
				var free := smoothstep(0.23, 0.95, -side * s)
				a.foot(r, root, s, 0.092 * H * s, 0.018 * H * s * m, 0.0, 8.0 * free, 14.0)
				var lift := smoothstep(-0.59, 0.96, cos(phase * 0.5 - 0.54) * m * s)
				var path := 0.043 * sin(lift * PI)
				P.put(a, r, root, s, [0.123 + path, 0.54 + 0.435 * lift, 0.058 + 0.036 * cos(phase + s), -0.42, -0.38 + 1.26 * lift, 0.55, -0.58, -0.21, -0.58, 0.28])
		"samba":
			# três passinhos por batida, joelhos soltos, quadril no contratempo
			var q := b * 2.0
			var hip := sin(PI * q)
			root += Vector3(0.022 * hip * m, -0.025 - 0.014 * absf(sin(PI * q * 2.0)), 0.0) * H * amp
			r[B.RAIZ] = a.qz(9.0 * hip * m * amp) * a.qy(12.0 * sin(PI * q + 0.6) * m * amp)
			r[B.COLUNA] = a.qz(-7.0 * hip * m * amp) * a.qx(5)
			r[B.PEITO] = a.qz(-3.5 * hip * m * amp) * a.qy(-10.0 * sin(PI * q + 0.6) * m * amp)
			for s: int in [1, -1]:
				var u := fposmod(q * 0.5 + (0.0 if s == 1 else 0.5), 1.0)
				var lift := sin(PI * clampf(u / 0.4, 0.0, 1.0)) if u < 0.4 else 0.0
				var back := lerpf(-0.055, 0.035, smoothstep(0.0, 0.4, u)) if u < 0.4 else lerpf(0.035, -0.055, smoothstep(0.5, 1.0, u))
				a.foot(r, root, s, 0.062 * H * s, back * H * amp, 0.022 * H * lift, 13.0 * lift + 6.0, 10.0)
			for s: int in [1, -1]:
				var sw := sin(PI * q + (0.0 if s == 1 else PI))
				if alt == 0 and s == int(m):
					P.put(a, r, root, s, P.G["cima"], 1.0, Vector3(0.035 * sw, -0.12 + 0.025 * absf(sw), 0) * H)
				else:
					P.put(a, r, root, s, [0.19, 0.61 + 0.03 * sw, 0.10 + 0.07 * sw * amp, 0.45, 0.25, 0.85, -0.2, -0.9, 0.1, 0.18])
			r[B.CABECA] = a.qz(3.0 * hip * m) * a.qx(-3)
		"funk":
			# base baixa, quadril marca o tamborzão sem exagero
			var hit := _pulse(b * 1.0) + 0.6 * _pulse(b * 2.0 + 0.5, 3.0) * float(posmod(int(floor(b)), 2))
			var down := (0.055 + 0.022 * hit) * lerpf(0.75, 1.2, rng_b)
			root += Vector3(0.018 * _step(b * 0.5) * m, -down, -0.035) * H
			r[B.RAIZ] = a.qx((9.0 - 13.0 * hit) * amp) * a.qy(8.0 * sin(PI * b * 0.5) * m)
			r[B.COLUNA] = a.qx(11.0 + 7.0 * hit * amp)
			r[B.PEITO] = a.qx(-4)
			for s: int in [1, -1]:
				a.foot(r, root, s, (0.115 + 0.012 * hit) * H * s, 0.0, 0.0, 6.0 * hit, 17.0)
			var bounce := Vector3(0, 0.032 * hit, 0.012 * hit) * H
			match alt:
				0:
					P.put(a, r, root, int(m), P.G["cima"], 1.0, Vector3(-0.02, -0.10, 0.02) * H + bounce)
					P.put(a, r, root, -int(m), [0.13, 0.42, 0.13, -0.1, -0.7, 0.6, -0.4, -0.5, -0.6, 0.15])
				1:
					for s: int in [1, -1]:
						P.put(a, r, root, s, [0.12, 0.415, 0.14, -0.2, -0.6, 0.7, -0.4, -0.7, -0.4, 0.12])
				_:
					for s: int in [1, -1]:
						P.put(a, r, root, s, [0.10, 0.66, 0.20, -0.35, 0.35, 0.8, -0.3, -0.9, 0, 0.55], 1.0, bounce * (1.0 if s == 1 else -0.4))
			r[B.CABECA] = a.qx(-9.0 + 7.0 * hit)
		"forro":
			# dois pra lá, dois pra cá, abraçando o ar
			var c := fposmod(b, 4.0)
			var side := (smoothstep(0.0, 1.0, c) - smoothstep(2.0, 3.0, c)) * 2.0 - 1.0
			var sub := sin(PI * b)
			root += Vector3(side * 0.045 * m * amp, -0.018 - 0.012 * absf(sub), 0) * H
			r[B.RAIZ] = a.qz(6.0 * sub * m * amp) * a.qy(9.0 * side * m)
			r[B.COLUNA] = a.qz(-5.0 * sub * m * amp) * a.qx(3)
			for s: int in [1, -1]:
				var lift := maxf(0.0, sin(PI * fposmod(b + (0.0 if s * m > 0 else 1.0), 2.0))) if fposmod(b + (0.0 if s * m > 0 else 1.0), 2.0) < 1.0 else 0.0
				a.foot(r, root, s, (0.07 * s + side * 0.04 * m) * H, 0.012 * H * sub * s, 0.014 * H * lift, 10.0 * lift, 6.0)
				if s == int(m):
					P.put(a, r, root, s, P.G["barriga"], 1.0, Vector3(0, 0.01 * sub, 0) * H)
				else:
					P.put(a, r, root, s, [0.21, 0.745, 0.13, 0.35, 0.65, 0.6, -0.4, 0.6, 0.5, 0.25], 1.0, Vector3(0.012 * side * m * s, 0.016 * sub, 0) * H)
			r[B.CABECA] = a.qz(5.0 * side * m) * a.qx(2)
		"sertanejo":
			# passo marcado: bate calcanhar na frente, polegar no cinto
			var c := fposmod(b, 4.0)
			var fr := c - floorf(c)
			var on := int(floor(c))
			var tap := sin(PI * clampf(fr * 1.35, 0.0, 1.0))
			var lead := 1 if on < 2 else -1
			root += Vector3(-0.026 * lead * m, -0.012 - 0.013 * _pulse(b), 0) * H * amp
			r[B.RAIZ] = a.qy(-9.0 * lead * m * tap) * a.qz(-2.5 * lead * m)
			r[B.COLUNA] = a.qx(4 + 4 * tap)
			for s: int in [1, -1]:
				var active := s == lead * int(m)
				var fwd := on % 2 == 0
				if active:
					a.foot(r, root, s, (0.075 + (0.0 if fwd else 0.05) * tap) * H * s, (0.135 * tap if fwd else 0.015) * H * amp, 0.018 * H * sin(PI * fr), -20.0 * tap if fwd else 14.0 * tap, 12.0)
				else:
					a.foot(r, root, s, 0.068 * H * s, 0.0, 0.0, 0.0, 9.0)
			for s: int in [1, -1]:
				if alt == 2 and s == int(m):
					P.put(a, r, root, s, P.G["cima"], 1.0, Vector3(0.0, -0.07 + 0.02 * _pulse(b), 0) * H)
				elif alt == 1:
					# palmas na batida
					var gap := 0.055 * (1.0 - _pulse(b, 3.0))
					P.put(a, r, root, s, [0.008 + gap, 0.735, 0.20, -0.1, 0.8, 0.55, -1, 0, 0, 0.06])
				else:
					P.put(a, r, root, s, [0.095, 0.565, 0.085, -0.45, -0.75, 0.1, -0.2, 0, -1, 0.55])
			r[B.CABECA] = a.qx(3.0 + 4.0 * _pulse(b))
		"eletronica":
			# pula na batida, braço no ar, cabeça junto
			var k := _pulse(b, 1.0)
			var hop := maxf(0.0, 0.62 - k) * 0.075 * H * amp
			root += Vector3(0.012 * _step(b * 0.5) * m * H, hop - 0.034 * H * k, 0)
			r[B.COLUNA] = a.qx(8.0 * k)
			r[B.PEITO] = a.qx(3.0 * k) * a.qy(6.0 * _step(b * 0.5) * m)
			for s: int in [1, -1]:
				a.foot(r, root, s, 0.085 * H * s, 0.0, hop * 0.8, 12.0 + 16.0 * clampf(hop / (0.03 * H), 0.0, 1.0), 9.0)
			for s: int in [1, -1]:
				var up := alt == 2 or s == int(m)
				if up:
					P.put(a, r, root, s, P.G["punho"] if rng_c < 0.6 else P.G["cima"], 1.0, Vector3(0.01, -0.13 * k + 0.02, 0.10 * k) * H + Vector3(0, hop, 0))
				else:
					P.put(a, r, root, s, [0.12, 0.665, 0.17, -0.3, 0.55, 0.75, -0.8, 0, -0.3, 0.7], 1.0, Vector3(0, 0.03 * k * H, 0))
			r[B.CABECA] = a.qx(-5.0 + 14.0 * k)
		"timido":
			# passinho de um lado para o outro, cotovelo colado, olhando para baixo
			var side := _step(b * 0.5) * m
			root += Vector3(0.024 * side, -0.007 - 0.006 * _pulse(b), 0) * H
			r[B.RAIZ] = a.qz(2.0 * side)
			r[B.COLUNA] = a.qz(-1.5 * side) * a.qx(5)
			r[B.PEITO] = a.qx(4)
			for s: int in [1, -1]:
				var free := maxf(0.0, -side * s)
				a.foot(r, root, s, (0.056 - 0.014 * free) * H * s, 0.0, 0.004 * H * free, 13.0 * free, 4.0)
			match alt:
				0:
					for s: int in [1, -1]:
						P.put(a, r, root, s, P.G["junta"], 1.0, Vector3(0, 0.055 + 0.008 * _pulse(b), 0) * H)
				1:
					P.put(a, r, root, int(m), P.G["ombro_opp"], 1.0, Vector3(0.02, -0.12, 0.01) * H)
					P.put(a, r, root, -int(m), P.G["solta"], 1.0, Vector3(0, 0, 0.02 * side) * H)
				_:
					for s: int in [1, -1]:
						P.put(a, r, root, s, [0.115, 0.615, 0.12, -0.3, 0.1, 0.9, -0.8, -0.4, 0, 0.6], 1.0, Vector3(0.008 * side, 0.014 * _pulse(b), 0) * H)
			r[B.CABECA] = a.qx(11.0 + 3.0 * _pulse(b)) * a.qz(3.0 * side)
		"animado":
			# passo largo, braços para o alto de um lado para o outro, palma no 2 e no 4
			var side := _step(b * 0.5) * m
			root += Vector3(0.065 * side * amp, -0.024 - 0.022 * _pulse(b), 0) * H
			r[B.RAIZ] = a.qz(5.0 * side) * a.qy(-13.0 * side)
			r[B.COLUNA] = a.qz(-8.0 * side * amp) * a.qx(2)
			r[B.PEITO] = a.qz(-4.0 * side) * a.qy(8.0 * side)
			for s: int in [1, -1]:
				var free := maxf(0.0, -side * s)
				a.foot(r, root, s, (0.115 - 0.05 * free) * H * s, -0.03 * H * free, 0.012 * H * free, 24.0 * free, 12.0)
			for s: int in [1, -1]:
				if alt == 1:
					var gap := 0.085 * (1.0 - _pulse(b * 0.5 + 0.5, 3.0))
					P.put(a, r, root, s, [0.008 + gap, 0.99, 0.13, -0.1, 0.95, 0.25, -1, 0, 0, 0.05])
				else:
					P.put(a, r, root, s, P.G["cima"], 1.0, Vector3(0.095 * side * s, -0.025 - 0.02 * _pulse(b), 0.02) * H)
			r[B.CABECA] = a.qz(6.0 * side) * a.qx(-7)
			a.jaw_open = 4.0
		_:
			# desajeitado: fora do tempo, cotovelo duro, joelho trava
			var late := b * 0.93 + 0.22 * sin(b * 0.61 + rng_a * 6.0)
			var side := signf(sin(PI * late * 0.5)) * pow(absf(sin(PI * late * 0.5)), 0.25) * m
			var jerk := _pulse(late + 0.17, 4.0)
			root += Vector3(0.03 * side, -0.004 - 0.034 * jerk, 0) * H
			r[B.RAIZ] = a.qy(10.0 * sin(late * 1.7)) * a.qx(-3)
			r[B.COLUNA] = a.qz(6.0 * side) * a.qx(-4 + 7 * jerk)
			r[B.PEITO] = a.qz(3.0 * side)
			for s: int in [1, -1]:
				var free := maxf(0.0, -side * s)
				a.foot(r, root, s, 0.072 * H * s, 0.02 * H * s, 0.032 * H * free * absf(sin(PI * late)), 18.0 * free, 14.0)
				var w := sin(PI * late + (0.0 if s == 1 else 1.9))
				P.put(a, r, root, s, [0.20, 0.665, 0.13, -0.2, 0.15 + 0.35 * w, 0.9, -0.6, -0.8, 0, 0.42], 1.0, Vector3(0.0, 0.055 * w, 0.05 * w * s) * H)
			r[B.PESCOCO] = a.qx(12.0 * jerk - 4.0)
			r[B.CABECA] = a.qx(-12.0 * jerk) * a.qz(-5.0 * side)
	a._breath(r, 1.3)
	return root
