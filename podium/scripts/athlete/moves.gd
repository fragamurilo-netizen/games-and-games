class_name Moves
extends RefCounted
## Movimentos por marionete que dependem de equipamento ou de água: braçadas, pedalada, remada.
## Cada função devolve um rig (ver Athlete.solve_rig) para a fase ph (0..1 = um ciclo).


static func _s(x: float) -> float:
	return sin(TAU * x)


## Nado crawl. Corpo de bruços, cabeça para +Z, superfície em y = 0.
static func crawl(ph: float, kick := 1.0, breathe := 0.0) -> Dictionary:
	var r := {"hip": Vector3(0, -0.06, 0), "rot": Vector3(86, 0, 0), "roll": 34.0 * _s(ph), "spine": Vector3(-4, 0, 0)}
	r["head"] = Vector3(-14, 62.0 * breathe, 0)
	for side: Array in [["al", "el", 0.0], ["ar", "er", 0.5]]:
		var u := fposmod(ph + float(side[2]), 1.0)
		# 0..0.62 puxada por baixo, 0.62..1 recuperação por cima
		var a: float
		var bend: float
		var ab := 6.0
		if u < 0.62:
			var k := u / 0.62
			a = lerpf(176.0, 8.0, smoothstep(0.0, 1.0, k))
			bend = 8.0 + 62.0 * sin(PI * k)
		else:
			var k := (u - 0.62) / 0.38
			a = lerpf(8.0, -184.0, smoothstep(0.0, 1.0, k))
			bend = 8.0 + 78.0 * sin(PI * minf(k * 1.1, 1.0))
			ab = 6.0 + 30.0 * sin(PI * k)
		r[side[0]] = Vector3(a, ab, 0)
		r[side[1]] = bend
	var kf := _s(ph * 3.0)
	r["tl"] = Vector3(4 + 13 * kf * kick, 3, 0)
	r["tr"] = Vector3(4 - 13 * kf * kick, 3, 0)
	r["kl"] = 12.0 + 14.0 * maxf(0.0, -kf) * kick
	r["kr"] = 12.0 + 14.0 * maxf(0.0, kf) * kick
	r["alk"] = 50.0
	r["ark"] = 50.0
	return r


static func costas(ph: float) -> Dictionary:
	var r := {"hip": Vector3(0, -0.08, 0), "rot": Vector3(-86, 180, 0), "roll": 28.0 * _s(ph), "spine": Vector3(4, 0, 0), "head": Vector3(10, 0, 0)}
	for side: Array in [["al", "el", 0.0], ["ar", "er", 0.5]]:
		var u := fposmod(ph + float(side[2]), 1.0)
		if u < 0.5:
			r[side[0]] = Vector3(lerpf(0.0, 180.0, u / 0.5), 6, 0)
			r[side[1]] = 3.0
		else:
			var k := (u - 0.5) / 0.5
			r[side[0]] = Vector3(-12.0 * sin(PI * k), lerpf(178.0, 4.0, k), 0)
			r[side[1]] = 60.0 * sin(PI * k)
	var kf := _s(ph * 3.0)
	r["tl"] = Vector3(6 + 14 * kf, 3, 0)
	r["tr"] = Vector3(6 - 14 * kf, 3, 0)
	r["kl"] = 14.0 + 16.0 * maxf(0.0, kf)
	r["kr"] = 14.0 + 16.0 * maxf(0.0, -kf)
	r["alk"] = 50.0
	r["ark"] = 50.0
	return r


static func peito(ph: float) -> Dictionary:
	# 0..0.35 abre e puxa, 0.35..0.5 junta e respira, 0.5..0.65 lança, 0.65..1 desliza
	var out := smoothstep(0.0, 0.25, ph) * (1.0 - smoothstep(0.32, 0.5, ph))
	var tuck := smoothstep(0.2, 0.42, ph) * (1.0 - smoothstep(0.46, 0.64, ph))
	var legs := smoothstep(0.3, 0.52, ph) * (1.0 - smoothstep(0.54, 0.7, ph))
	var wide := smoothstep(0.5, 0.57, ph) * (1.0 - smoothstep(0.6, 0.72, ph))
	var up := sin(PI * clampf((ph - 0.12) / 0.5, 0, 1))
	var r := {"hip": Vector3(0, -0.12 - 0.04 * up, 0), "rot": Vector3(88 - 34 * up, 0, 0), "spine": Vector3(-14 * up, 0, 0), "head": Vector3(-16 - 6 * up, 0, 0)}
	var a := Vector3(178 - 70 * tuck - 18 * out, 4 + 46 * out * (1.0 - tuck), 0)
	r["al"] = a
	r["ar"] = a
	r["el"] = 4.0 + 55.0 * out * 0.6 + 105.0 * tuck
	r["er"] = r["el"]
	var th := Vector3(-2 + 58 * legs, 4 + 36 * maxf(legs * 0.7, wide), 30 * legs)
	r["tl"] = th
	r["tr"] = th
	r["kl"] = 4.0 + 118.0 * legs * (1.0 - wide * 0.4)
	r["kr"] = r["kl"]
	r["alk"] = 50.0 - 70.0 * legs
	r["ark"] = r["alk"]
	return r


static func borboleta(ph: float) -> Dictionary:
	var w := _s(ph)
	var k2 := _s(ph * 2.0 + 0.1)
	var up := sin(PI * clampf((ph - 0.3) / 0.45, 0, 1))
	var r := {"hip": Vector3(0, -0.09 + 0.06 * _s(ph + 0.35), 0), "rot": Vector3(88 - 24 * up + 8 * w, 0, 0), "spine": Vector3(-14 * up + 10 * k2, 0, 0), "head": Vector3(-20 * up, 0, 0)}
	var a: Vector3
	var e := 6.0
	if ph < 0.5:
		var k := ph / 0.5
		a = Vector3(lerpf(178, 6, smoothstep(0, 1, k)), 8 + 22 * sin(PI * k), 0)
		e = 6.0 + 60.0 * sin(PI * k)
	else:
		var k := (ph - 0.5) / 0.5
		a = Vector3(-14.0 * sin(PI * k), lerpf(8.0, 176.0, smoothstep(0, 1, k)), 0)
	r["al"] = a
	r["ar"] = a
	r["el"] = e
	r["er"] = e
	var th := Vector3(4 + 20 * k2, 2, 0)
	r["tl"] = th
	r["tr"] = th
	r["kl"] = 16.0 + 30.0 * maxf(0.0, -_s(ph * 2.0 + 0.22))
	r["kr"] = r["kl"]
	r["alk"] = 55.0
	r["ark"] = 55.0
	return r


## Submerso, braços colados à cabeça, ondulando.
static func golfinho(ph: float, back := false) -> Dictionary:
	var w := _s(ph)
	var r := {"hip": Vector3(0, 0, 0), "rot": Vector3(-90 + 5 * w, 180, 0) if back else Vector3(90 + 5 * w, 0, 0), "spine": Vector3(9 * w, 0, 0), "head": Vector3(4, 0, 0), "al": Vector3(178, -7, 0), "ar": Vector3(178, -7, 0), "el": 4.0, "er": 4.0}
	r["tl"] = Vector3(4 + 18 * _s(ph + 0.2), 1, 0)
	r["tr"] = r["tl"]
	r["kl"] = 14.0 + 26.0 * maxf(0.0, _s(ph - 0.1))
	r["kr"] = r["kl"]
	r["alk"] = 55.0
	r["ark"] = 55.0
	return r


## Pedalada. b = Gear.BIKES[tipo]; stand 0..1 em pé nos pedais; lean graus para a curva.
static func bike(a: Athlete, ph: float, b: Dictionary, stand := 0.0, aero := 0.0) -> Dictionary:
	var leg := a.hip_h - 0.08
	var hs := a.hip_h / 0.95
	var bb: float = b["bb"]
	var cr: float = b["crank"]
	var sit := Vector3(0, bb - cr + 0.1 + leg * float(b.get("sela", 0.94)), -0.2 * hs)
	var up := Vector3(0.05 * _s(ph) * stand, bb - cr + 0.1 + leg * 0.96, 0.1)
	var hip := sit.lerp(up, stand)
	var bar: Vector3 = b["bar"]
	var r := {"hip": hip, "rot": Vector3(lerpf(float(b["tronco"]), float(b["tronco"]) + 14.0, aero) - 12.0 * stand, 0, 3.0 * _s(ph) * stand), "spine": Vector3(18 + 6 * aero, 0, 0), "head": Vector3(-34 - 8 * aero, 0, 0),
		"hl": bar + Vector3(0, 0.02 - 0.08 * aero, 0.0), "hr": Vector3(-bar.x, bar.y + 0.02 - 0.08 * aero, bar.z), "hlp": Vector3(0.7, -0.5, -0.6), "hrp": Vector3(-0.7, -0.5, -0.6),
		"hlf": Vector3(-0.1, -0.35, 1), "hrf": Vector3(0.1, -0.35, 1), "hln": Vector3(-0.3, -1, -0.3), "hrn": Vector3(0.3, -1, -0.3)}
	for sd: Array in [["fl", 0.0, 1.0], ["fr", 0.5, -1.0]]:
		var t := TAU * (ph + float(sd[1]))
		var toe := 0.25 + 0.2 * cos(t + 0.6)
		r[sd[0]] = Vector3(0.115 * float(sd[2]), bb + cr * cos(t) + 0.095 + 0.03 * toe, cr * sin(t) - 0.1)
		r[str(sd[0]) + "f"] = Vector3(0.04 * float(sd[2]), -toe, 1)
		r[str(sd[0]) + "p"] = Vector3(0.12 * float(sd[2]), 0.4, 1)
	return r


## Remo olímpico (de costas para a frente do barco). ph 0 = entrada da pá, 0.4 = fim da puxada.
## Devolve o rig e o ângulo dos remos e a altura do cabo.
static func remo(a: Athlete, ph: float) -> Dictionary:
	var hs := a.hip_h / 0.95
	var drive := smoothstep(0.0, 1.0, clampf(ph / 0.4, 0, 1)) if ph < 0.4 else 1.0 - smoothstep(0.0, 1.0, clampf((ph - 0.47) / 0.5, 0, 1))
	var legs := clampf(drive * 1.5, 0, 1)
	var back := clampf(drive * 1.7 - 0.55, 0, 1)
	var arms := clampf(drive * 2.6 - 1.6, 0, 1)
	var hz := lerpf(0.33, -0.22, legs) * hs
	var lift := 0.05 if ph < 0.42 else -0.04 * sin(PI * clampf((ph - 0.42) / 0.5, 0, 1))
	var hx := lerpf(0.5, 0.12, sin(PI * clampf(drive, 0, 1)) * 0.9 + arms * 0.1)
	var h := Vector3(hx * 0.8, 0.5 + lift, lerpf(hz + 0.72 * hs, hz + 0.2, arms) if legs > 0.98 or arms > 0 else hz + lerpf(0.78, 0.72, back) * hs)
	return {"hip": Vector3(0, 0.27, hz), "rot": Vector3(lerpf(28, -22, back), 0, 0), "spine": Vector3(lerpf(18, 2, back), 0, 0), "head": Vector3(-8, 0, 0),
		"hl": h, "hr": Vector3(-h.x, h.y, h.z), "hlp": Vector3(0.8, -0.5, -0.6), "hrp": Vector3(-0.8, -0.5, -0.6), "hlf": Vector3(-0.2, -0.1, 1), "hrf": Vector3(0.2, -0.1, 1), "hln": Vector3(0, -1, 0), "hrn": Vector3(0, -1, 0),
		"fl": Vector3(0.1, 0.2, 0.62 * hs), "fr": Vector3(-0.1, 0.2, 0.62 * hs), "flf": Vector3(0, 0.75, 0.6), "frf": Vector3(0, 0.75, 0.6), "flp": Vector3(0.12, 1, 0), "frp": Vector3(-0.12, 1, 0), "drive": drive}


## Caiaque: ph 0..0.5 pá esquerda, 0.5..1 direita. Devolve o rig e a pose do remo em "pad" (Transform3D).
static func caiaque(a: Athlete, ph: float, amp := 1.0) -> Dictionary:
	var hs := a.hip_h / 0.95
	var s := _s(ph)                    # + esquerda na água
	var c := cos(TAU * ph)
	var center := Vector3(0.04 * s, 0.62 * hs + 0.04, 0.46 * hs - 0.05 * absf(s))
	var axis := Vector3(1.0, -0.62 * s * amp, 0.55 * c * amp).normalized()
	var hl := center + axis * 0.36
	var hr := center - axis * 0.36
	return {"hip": Vector3(0, 0.16, 0), "rot": Vector3(8, 0, 0), "spine": Vector3(6, 24.0 * c * amp, 5.0 * -s * amp), "head": Vector3(-4, -20.0 * c * amp, 0),
		"hl": hl, "hr": hr, "hlp": Vector3(0.7, -0.6, -0.4), "hrp": Vector3(-0.7, -0.6, -0.4), "hlf": Vector3(0, 0.4, 1), "hrf": Vector3(0, 0.4, 1), "hln": Vector3(0, -1, 0.3), "hrn": Vector3(0, -1, 0.3),
		"fl": Vector3(0.1, 0.13, 0.72 * hs), "fr": Vector3(-0.1, 0.13, 0.72 * hs), "flf": Vector3(0, 0.9, 0.4), "frf": Vector3(0, 0.9, 0.4), "flp": Vector3(0.25, 1, 0), "frp": Vector3(-0.25, 1, 0),
		"pad_c": center, "pad_x": axis}


## Mistura dois rigs com as mesmas chaves.
static func mix(a: Dictionary, b: Dictionary, w: float) -> Dictionary:
	return Athlete.sample_keys([[0.0, a], [1.0, b]], w) if w > 0.0 and w < 1.0 else (a if w <= 0.0 else b).duplicate()
