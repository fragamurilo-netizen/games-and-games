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
	# A coxa desce primeiro e o joelho dobra no começo dessa descida. O calcanhar chega à superfície sem saltar dela.
	var desce := cos(TAU * ph * 3.0)
	r["tl"] = Vector3(9 + 11 * kf * kick, 3, 0)
	r["tr"] = Vector3(9 - 11 * kf * kick, 3, 0)
	r["kl"] = 6.0 + 16.0 * maxf(0.0, desce) * kick
	r["kr"] = 6.0 + 16.0 * maxf(0.0, -desce) * kick
	# O tornozelo cede à água depois de a coxa mudar de direção.
	# As duas pernas alternam sem quebrar o ciclo nem perder a extensão.
	var fin := 8.0 * clampf(kick, 0.0, 1.0) * _s(ph * 3.0 - 0.12)
	r["alk"] = 46.0 + fin
	r["ark"] = 46.0 - fin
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
## O cabo do remo anda num arco em volta do pino e as mãos vão com ele: devolve o rig e, para cada bordo, o giro (rad), a inclinação e
## a virada da pá. pa_y = altura do meio da pá (a água fica em 0,08); vira = 0 pá em pé, 1 deitada para voltar.
const PINO := Vector3(0.80, 0.375, 0.35)      # no espaço do remador, bordo esquerdo dele
const CABO := 0.75                            # do pino ao meio da mão
const PA := 1.83                              # do pino ao meio da pá
static func remo(a: Athlete, ph: float, pa_y := -0.02, vira := 0.0) -> Dictionary:
	var hs := a.hip_h / 0.95
	var drive := smoothstep(0.0, 1.0, clampf(ph / 0.4, 0, 1)) if ph < 0.4 else 1.0 - smoothstep(0.0, 1.0, clampf((ph - 0.47) / 0.5, 0, 1))
	# pernas, tronco e braços entram nessa ordem na puxada e voltam na ordem inversa
	var legs := clampf(drive * 1.5, 0, 1)
	var back := clampf(drive * 1.7 - 0.55, 0, 1)
	var arms := clampf(drive * 2.6 - 1.6, 0, 1)
	var hz := lerpf(0.33, -0.22, legs) * hs
	var maos := hz + lerpf(lerpf(0.72, 0.42, back), 0.075, arms) * hs
	var sen := clampf((maos - PINO.z) / CABO, -0.80, 0.93)
	var giro := asin(sen)
	var inc := asin(clampf((PINO.y - pa_y) / PA, -0.5, 0.5))
	var r := {"hip": Vector3(0, 0.27, hz), "rot": Vector3(lerpf(21, -22, back), 0, 0), "spine": Vector3(lerpf(15, 2, back), 0, 0), "head": Vector3(lerpf(-14, -4, back), 0, 0),
		"hlp": Vector3(0.8, -0.5, -0.6), "hrp": Vector3(-0.8, -0.5, -0.6), "hlf": Vector3(-0.25, -0.1 + 0.30 * vira, 1), "hrf": Vector3(0.25, -0.1 + 0.30 * vira, 1), "hln": Vector3(0, -1, 0.35 * vira), "hrn": Vector3(0, -1, 0.35 * vira),
		"fl": Vector3(0.062, 0.150, 0.63 * hs), "fr": Vector3(-0.062, 0.150, 0.63 * hs), "flf": Vector3(0, 0.75, 0.6), "frf": Vector3(0, 0.75, 0.6), "flp": Vector3(0.12, 1, 0), "frp": Vector3(-0.12, 1, 0), "drive": drive,
		"vira": vira}
	for sg: float in [1.0, -1.0]:
		# os cabos se cruzam no meio: a mão esquerda passa por cima e um pouco à frente
		var perto := cos(giro) ** 4.0
		var i2 := inc + 0.030 * sg * perto / CABO
		var g2 := giro + 0.040 * sg * perto
		var h := Vector3(sg * (PINO.x - CABO * cos(g2) * cos(i2)), PINO.y + CABO * sin(i2), PINO.z + CABO * sin(g2))
		r["hl" if sg > 0.0 else "hr"] = h + Vector3(0, 0.012, 0)
		r["inc_l" if sg > 0.0 else "inc_r"] = i2
		r["giro_l" if sg > 0.0 else "giro_r"] = g2
	return r


## Remo de um bordo no espaço do barco (proa em +Z), a partir do rig de `remo`. sg: +1 é o bordo de +X.
static func remo_no_pino(r: Dictionary, sg: float) -> Transform3D:
	# o remador está de costas: a esquerda dele é o bordo de -X
	var inc: float = r["inc_r" if sg > 0.0 else "inc_l"]
	var g: float = r["giro_r" if sg > 0.0 else "giro_l"]
	var b := Basis(Vector3.UP, (0.0 if sg > 0.0 else PI) - g * sg) * Basis(Vector3.BACK, -inc) * Basis(Vector3.RIGHT, float(r["vira"]) * 1.45 * sg)
	return Transform3D(b, Vector3(PINO.x * sg, PINO.y, -PINO.z))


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
		"fl": Vector3(0.054, 0.215, 0.665 * hs), "fr": Vector3(-0.054, 0.215, 0.665 * hs), "flf": Vector3(0, 0.36, 0.93), "frf": Vector3(0, 0.36, 0.93), "flp": Vector3(0.25, 1, 0), "frp": Vector3(-0.25, 1, 0),
		"pad_c": center, "pad_x": axis}


## Em pé na água, com a origem do atleta na superfície: pernas em batedeira, mãos remando por baixo e o corpo subindo e descendo.
## t: segundos desde que parou; ele passa a mão no rosto e só depois reage. nota: de -1 (decepção) a 1 (vitória). k: porte (hip_h / 0,95).
static func boia(t: float, nota: float, k := 1.0, fase := 0.0) -> Dictionary:
	var w := TAU * (t * 0.82 + fase)
	# vitória: dois socos no ar que tiram o peito da água, depois o braço erguido para a torcida
	var alto := 0.0
	var soco := 0.0
	if nota >= 0.7:
		var u := t - 1.35
		alto = smoothstep(0.0, 0.3, u) * (1.0 - smoothstep(3.4, 4.2, u))
		soco = maxf(0.0, sin(clampf(u, 0.0, 1.5) / 0.75 * TAU * 0.5 + 0.0)) * smoothstep(0.0, 0.2, u) * (1.0 - smoothstep(1.4, 1.7, u))
	elif nota >= 0.25:
		var u := t - 1.5
		alto = smoothstep(0.0, 0.35, u) * (1.0 - smoothstep(0.9, 1.4, u)) * 0.55
	# decepção: cada um demora um tanto, e só alguns levam as duas mãos à cabeça
	var tarda := fposmod(fase * 1.7, 0.9)
	var ruim := smoothstep(1.3 + tarda, 1.8 + tarda, t) * (1.0 - smoothstep(2.9 + tarda * 1.4, 3.8 + tarda * 1.4, t)) if nota <= -0.3 else 0.0
	var duas := fposmod(fase * 2.3, 1.0) < 0.45
	var y := -0.60 + 0.018 * sin(w * 2.0) + 0.13 * soco + 0.03 * alto - 0.03 * ruim
	var r := {"hip": Vector3(0.012 * sin(w), y, 0) * k, "rot": Vector3(-5.0 + 7.0 * ruim, 0, 3.0 * sin(w)), "spine": Vector3(3.0 - 7.0 * alto + 8.0 * ruim, 5.0 * sin(w), 0),
		"head": Vector3(-2.0 - 9.0 * alto + 16.0 * ruim, 10.0 * sin(w * 0.31 + fase * 5.0) * (1.0 - ruim), 0)}
	for sg: float in [1.0, -1.0]:
		var c := w + (0.0 if sg > 0.0 else PI)
		var l := "l" if sg > 0.0 else "r"
		r["t" + l] = Vector3(48.0 + 14.0 * sin(c), 24.0 + 10.0 * cos(c), 0)
		r["k" + l] = 78.0 + 34.0 * cos(c)
		# a mão varre por baixo da superfície, com a palma para o fundo
		var varre := Vector3(sg * (0.43 + 0.10 * sin(w * 1.3)), -0.17 + 0.025 * cos(w * 1.3 * 2.0), 0.25 + 0.04 * cos(w * 1.3))
		var pol := Vector3(sg * 0.7, -0.7, -0.4)
		var ded := Vector3(sg * 0.35, 0.05, 1.0)
		var nor := Vector3(0, -1, 0.1)
		if sg < 0.0 or nota <= -0.3 and duas:
			# enxuga o rosto: da testa para cima do cabelo
			var u := clampf((t - 0.25) / 1.0, 0.0, 1.0)
			var e := smoothstep(0.0, 0.22, u) * (1.0 - smoothstep(0.80, 1.0, u))
			var passa := smoothstep(0.22, 0.8, u)
			e = maxf(e, ruim)
			passa = lerpf(passa, 0.16, ruim)
			var rosto := Vector3(sg * lerpf(0.045, 0.075, passa), lerpf(0.06, 0.25, passa) + y + 0.60, lerpf(0.165, 0.015, passa))
			varre = varre.lerp(rosto, e)
			pol = pol.lerp(Vector3(sg, -0.25, 0.45), e)
			ded = ded.lerp(Vector3(-sg * 0.35, 1.0, -0.35), e)
			nor = nor.lerp(Vector3(0, -0.15, -1), e)
		if sg < 0.0 and alto > 0.0:
			var topo := Vector3(-0.20, 0.42 + 0.22 * alto + 0.10 * soco, 0.10 + 0.10 * soco)
			varre = varre.lerp(topo, minf(alto * 1.3, 1.0))
			pol = pol.lerp(Vector3(-0.8, -0.3, 0.3), alto)
			ded = ded.lerp(Vector3(0, 1, 0.1), alto)
			nor = nor.lerp(Vector3(0.3, 0, 1), alto)
		r["h" + l] = varre * k
		r["h" + l + "p"] = pol
		r["h" + l + "f"] = ded
		r["h" + l + "n"] = nor
	return r


## Depois da chegada, ainda sentado no barco. Quem vence ergue os braços (no caiaque, o remo inteiro); os outros largam o peso do corpo
## sobre os joelhos e respiram fundo. t: segundos desde a linha. nota: de -1 a 1.
static func fim_barco(a: Athlete, t: float, nota: float, caiaque_: bool) -> Dictionary:
	var hs := a.hip_h / 0.95
	var base := caiaque(a, 0.25, 0.35) if caiaque_ else remo(a, 0.52, 0.10, 0.9)
	var ar := sin(t * TAU * 0.55)
	var festa := smoothstep(0.55, 0.95, t) * (1.0 - smoothstep(4.2, 5.2, t)) if nota >= 0.7 else (smoothstep(0.7, 1.1, t) * (1.0 - smoothstep(1.7, 2.3, t)) * 0.8 if nota >= 0.4 else 0.0)
	var murcha := smoothstep(0.6, 1.7, t) * (1.0 - festa) * (1.0 if nota < 0.4 else 0.55)
	var caido := base.duplicate()
	caido["rot"] = (base["rot"] as Vector3).lerp(Vector3(20, 0, 0), 0.8)
	caido["spine"] = Vector3(40.0 + 4.0 * ar, 0, 0)
	caido["head"] = Vector3(24.0 - 3.0 * ar, 0, 0)
	var alegre := base.duplicate()
	var soco := maxf(0.0, sin((t - 0.7) * 6.2)) * (1.0 - smoothstep(2.4, 3.0, t))
	alegre["rot"] = Vector3(-10, 0, 0)
	alegre["spine"] = Vector3(-8, 0, 0)
	alegre["head"] = Vector3(-14, 0, 0)
	if caiaque_:
		var c0 := Vector3(0, 0.46 * hs + 0.02, 0.44 * hs)
		var c1 := Vector3(0, (1.02 + 0.10 * soco) * hs, 0.14 * hs)
		var eixo := Vector3(1, 0.10 * sin(t * 3.1) * festa, 0).normalized()
		for q: Array in [[caido, c0, Vector3.RIGHT], [alegre, c1, eixo]]:
			q[0]["pad_c"] = q[1]
			q[0]["pad_x"] = q[2]
			q[0]["hl"] = (q[1] as Vector3) + (q[2] as Vector3) * 0.36
			q[0]["hr"] = (q[1] as Vector3) - (q[2] as Vector3) * 0.36
		alegre["hlf"] = Vector3(0, 1, 0.3)
		alegre["hrf"] = Vector3(0, 1, 0.3)
		alegre["hln"] = Vector3(0, -0.2, 1)
		alegre["hrn"] = Vector3(0, -0.2, 1)
	else:
		for sg: float in [1.0, -1.0]:
			var l := "hl" if sg > 0.0 else "hr"
			alegre[l] = Vector3(sg * 0.36, (1.10 + 0.13 * soco) * hs, (base["hip"] as Vector3).z + 0.10)
			alegre[l + "p"] = Vector3(sg, -0.2, 0.2)
			alegre[l + "f"] = Vector3(-sg * 0.1, 1, 0)
			alegre[l + "n"] = Vector3(0, 0, 1)
	var r := mix(base, caido, murcha)
	r = mix(r, alegre, festa)
	r["festa"] = festa
	return r


## Lugar do remo de caiaque. Remando, as mãos vão ao remo; erguido na comemoração, o remo é que vai às mãos: o braço de quem é
## mais baixo não alcança a altura pedida, e o cabo ficava flutuando acima dos dedos.
static func lugar_do_remo(a: Athlete, r: Dictionary) -> Transform3D:
	var x: Vector3 = r["pad_x"]
	var c: Vector3 = r["pad_c"]
	var w := smoothstep(0.15, 0.7, float(r.get("festa", 0.0)))
	if w > 0.0 and a.is_inside_tree():
		var e := a.to_local(a.palm(0))
		var d := a.to_local(a.palm(1))
		if e.distance_to(d) > 0.2:
			c = c.lerp((e + d) * 0.5, w)
			x = x.lerp((e - d).normalized(), w).normalized()
	var y := Vector3(0, 0, 1).cross(x).normalized()
	# o remo é irmão do atleta no barco: leva junto a altura do assento
	return a.transform * Transform3D(Basis(x, y, x.cross(y)), c)


## Mistura dois rigs com as mesmas chaves.
static func mix(a: Dictionary, b: Dictionary, w: float) -> Dictionary:
	return Athlete.sample_keys([[0.0, a], [1.0, b]], w) if w > 0.0 and w < 1.0 else (a if w <= 0.0 else b).duplicate()
