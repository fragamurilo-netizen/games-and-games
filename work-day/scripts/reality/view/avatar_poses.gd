extends RefCounted
## Poses da casa que o HumanAnimator não tem. `compute` devolve [giros, quadril] ou [] (o animador
## usa a pose antiga). As mãos são colocadas por alvo (IK), então valem para qualquer altura.

const B = preload("res://scripts/actors/human_builder.gd")
const Actions := preload("res://scripts/reality/view/prop_actions.gd")
const Dance = preload("res://scripts/reality/view/dance.gd")
const Acts = preload("res://scripts/reality/view/avatar_acts.gd")
const Use = preload("res://scripts/reality/view/avatar_use.gd")

## Gestos: por mão, [x para fora, y, z] em frações da altura; dedos; palma; fechamento da mão
## (negativo = indicador esticado). Escritos para a esquerda; a direita é o espelho.
const G := {
	"solta": [0.135, 0.475, 0.035, 0, -1, 0.15, -1, 0, 0, 0.26],
	"quadril": [0.115, 0.565, 0.045, -0.35, -0.5, 0.6, -0.8, 0, -0.5, 0.22],
	"aberta": [0.17, 0.635, 0.19, 0.45, 0.1, 0.9, -0.25, 1, 0, 0.12],
	"aponta": [0.075, 0.715, 0.29, -0.1, 0.05, 1, -0.5, -0.8, 0, -0.85],
	"corta": [0.09, 0.66, 0.24, -0.1, 0.1, 1, -1, -0.1, 0, 0.06],
	"peito": [0.03, 0.725, 0.105, -0.9, 0.25, 0.05, -0.1, 0, -1, 0.16],
	"pare": [0.12, 0.76, 0.25, 0.05, 1, 0.12, -0.1, 0, 1, 0.05],
	"cima": [0.15, 1.04, 0.06, 0.05, 1, 0.1, -0.3, 0, 1, 0.1],
	"punho": [0.13, 1.0, 0.07, 0, 1, 0.1, -1, 0, 0.1, 0.95],
	"barriga": [0.025, 0.62, 0.115, -0.95, -0.1, 0.05, 0, 0, -1, 0.2],
	"queixo": [0.03, 0.835, 0.085, -0.45, 0.75, -0.1, -0.4, 0.2, -0.9, 0.5],
	"junta": [0.012, 0.565, 0.125, -0.75, -0.3, 0.3, 0, 0.3, -1, 0.35],
	"costas": [0.03, 0.545, -0.085, -0.8, -0.4, -0.1, 0, 0, 1, 0.3],
	"ombro_opp": [-0.07, 0.775, 0.085, -0.75, 0.5, -0.1, 0.1, -0.2, -1, 0.2],
	"palma": [0.02, 0.70, 0.20, -0.1, 0.75, 0.6, -1, 0, 0, 0.05],
}


const IDLES := [["ombro_opp", "ombro_opp", 0], ["quadril", "solta", 1], ["junta", "junta", 2], ["quadril", "quadril", 3], ["costas", "costas", 4], ["solta", "solta", 5], ["solta", "solta", 5], ["solta", "solta", 5], ["solta", "solta", 5]]


static func compute(a: Object, p: String) -> Array:
	var r: Array = a._base()
	match p:
		"fornada", "servir_bolo", "cafe_passado", "repor", "sinuca", "arrumar_mala", "secar_roupa", "recolher_roupa", "regar":
			_reset(a)
			var base := _planted(a, r)
			Actions.home(a, r, base, p)
			return [r, base]
		"dancar":
			_reset(a)
			return [r, Dance.apply(a, r, a.dance_style, a.beat)]
		"em_pe":
			_reset(a)
			var root := _idle(a, r)
			if a.drink == "beliscar":
				Actions.snack(a, r, root, int(a.style.get("mao", -1)))
			elif a.drink in ["testa", "abano"]: Actions.cool_off(a, r, root)
			return [r, root]
		"conversar":
			if not a.talking:
				_reset(a)
				return [r, _standing(a, r, "ouvir")]
		"ouvir", "discutir", "chorar", "rir", "lavar_louca", "escovar", "espelho", "banho", "dj", "limpar", "lavar_roupa", "apontar", "treinar", "fumar":
			_reset(a)
			return [r, _standing(a, r, p)]
		"esteira", "celebrar", "prova_equilibrio", "prova_segurar", "saco", "bicicleta", "vomitar":
			_reset(a)
			return [r, _effort(a, r, p)]
		"sentado", "sentado_falando", "sentado_triste", "sentado_borda", "jogar_cartas", "relaxar", "sentado_rindo":
			_reset(a)
			var origin := _seat(a, r, p)
			if a.drink in ["sessao", "roda_fogo", "descanso_rede"]:
				Actions.home(a, r, origin, a.drink)
			elif a.drink == "protetor": Actions.sunscreen(a, r, origin)
			elif a.drink == "toalha": Actions.towel(a, r, origin)
			elif a.drink in ["testa", "abano"]: Actions.cool_off(a, r, origin)
			return [r, origin]
		"dormir", "deitado", "sol", "deitado_junto", "abdominal", "supino":
			_reset(a)
			var on_bed := _lie(a, r, p)
			if p == "sol" and a._var < 0.65 and a.drink in ["testa", "abano"]:
				Actions.cool_off(a, r, on_bed, true)
			return [r, on_bed]
		"nadar", "boiar":
			_reset(a)
			return [r, _water(a, r, p)]
		"comer", "beber":
			if p == "comer":
				a.meal.table_height = 0.775
			var base: Array = a.super_pose(p)
			_table(a, base, p)
			if p == "beber":
				Actions.drink(a, base[0], base[1])
			else:
				Actions.meal(a, base[0], base[1])
			return base
	if p in Acts.POSES:
		_reset(a)
		return [r, Acts.compute(a, r, p)]
	if p in Use.POSES:
		_reset(a)
		return [r, Use.compute(a, r, p)]
	return []


## Quem come e bebe não é só braço direito: a mão livre, as pernas e o peso do corpo são de cada um.
static func _table(a: Object, base: Array, p: String) -> void:
	var r: Array = base[0]
	var sv := int(a.style.get("var", 0))
	if p == "beber":
		if a.pair.is_empty():
			var i := int(floor(a.t / (11.0 * float(a.style.get("troca", 1.0))) + a._var * 5.0))
			var g: String = taste(a, [["quadril", "solta"], ["solta", "solta"], ["barriga", "solta"], ["costas", "solta"]], i)[0]
			put(a, r, base[1], 1, G[g])
		return
	match sv % 4:                    # sob a mesa: pés para trás, tornozelos cruzados, um pé à frente, plantados
		0:
			for s: int in [1, -1]:
				a._leg(r, s, 84, 104, 26, 4)
		1:
			a._leg(r, 1, 84, 74, 8, -4)
			a._leg(r, -1, 85, 82, 14, -5)
		2:
			a._leg(r, 1 if sv % 8 < 4 else -1, 82, 62, 0, 5)


static func _reset(a: Object) -> void:
	a.prop = ""
	a.finger_tap = 0.0
	a._eye_lead = Vector2.ZERO
	a._accent = 0.0
	a._stand_off = Vector3.ZERO


# ------------------------------------------------------------------ mãos por gesto

static func put(a: Object, r: Array, root: Vector3, side: int, g: Array, w := 1.0, shift := Vector3.ZERO) -> void:
	if w <= 0.001:
		return
	var m := Vector3(side, 1, 1)
	var H: float = a.H
	var fat := maxf(0.0, float(a.j.get("wt", 0.4)) - 0.4)
	var at := Vector3(g[0], g[1], g[2]) * H
	if g[2] > 0.17:
		# gesto solto no ar: quem é expansivo abre e sobe, quem é contido fica perto do corpo
		var big := clampf(float(a.style.get("gesto", 1.0)), 0.5, 1.5) - 1.0
		at = Vector3(at.x * (1.0 + 0.32 * big), at.y + 0.030 * H * big, at.z * (1.0 + 0.16 * big))
	# corpo mais largo ou mais fundo empurra a mão para fora
	var vg: Dictionary = a.j.get("vg", {})
	if g[2] > 0.0 and g[2] < 0.16 and g[1] > 0.5 and g[1] < 0.78:
		at.z = maxf(at.z, float(vg.get("ventre" if g[1] < 0.66 else "torax", 0.1 * H + fat * 0.12)) + 0.012)
	if g[0] > 0.1:
		at.x = maxf(at.x, float(vg.get("largura", 0.1 * H + fat * 0.1)) + 0.012)
	var pole := Vector3(0.75 * side, -0.85, -0.55)
	a.reach(r, root, side, (at + shift) * m, Vector3(g[3], g[4], g[5]) * m, Vector3(g[6], g[7], g[8]) * m, pole, w, false)
	var c := lerpf(a.curl.x if side == 1 else a.curl.y, g[9], w)
	if side == 1:
		a.curl.x = c
	else:
		a.curl.y = c


## Dois sorteios e fica o que combina mais com a pessoa: tímido cruza os braços e junta as mãos, expansivo abre.
static func taste(a: Object, bank: Array, i: int) -> Array:
	var sv := int(a.style.get("var", 0))
	var x: Array = bank[posmod(hash(i * 7919 + sv), bank.size())]
	var y: Array = bank[posmod(hash(i * 6151 + sv * 3 + 17), bank.size())]
	var g: Dictionary = a.style.get("gosto", {})
	return x if float(g.get(x[0], 0.0)) + float(g.get(x[1], 0.0)) >= float(g.get(y[0], 0.0)) + float(g.get(y[1], 0.0)) else y


## Vai de um par de gestos a outro no ritmo da pessoa. bank: [[esquerda, direita], ...].
static func cycle(a: Object, r: Array, root: Vector3, bank: Array, period: float, amp := 1.0, live := Vector3.ZERO) -> void:
	var clock: float = a.t / (period * float(a.style.get("troca", 1.0))) + a._var * 31.0
	var i := int(floor(clock))
	var k := smoothstep(0.0, 0.32, clock - i)
	var now: Array = taste(a, bank, i)
	var old: Array = taste(a, bank, i - 1)
	if now[0] == "ombro_opp" and now[1] == "ombro_opp" or old[0] == "ombro_opp" and old[1] == "ombro_opp":
		# braços cruzados têm montagem própria: entra e sai por cima do outro gesto
		var free: Array = old if now[0] == "ombro_opp" and now[1] == "ombro_opp" else now
		var into: float = k if free == old else 1.0 - k
		if not (free[0] == "ombro_opp" and free[1] == "ombro_opp"):
			for side: int in [1, -1]:
				var q: int = 0 if (side == 1) == (int(a.style.get("mao", -1)) == -1) else 1
				put(a, r, root, side, G[free[q]], amp)
		else:
			into = 1.0
		_crossed(a, r, root, into * amp)
		return
	for side: int in [1, -1]:
		var q: int = 0 if (side == 1) == (int(a.style.get("mao", -1)) == -1) else 1
		var g0: Array = G[old[q]]
		var g1: Array = G[now[q]]
		var g: Array = []
		for n in 10:
			g.append(lerpf(float(g0[n]), float(g1[n]), k))
		if (float(g0[9]) < 0.0) != (float(g1[9]) < 0.0):
			g[9] = g1[9] if k > 0.5 else g0[9]
		var bob := Vector3(0, sin(a.t * 5.3 + side) * live.y, sin(a.t * 6.1 + side * 2.0) * live.z) * float(g[2] > 0.17)
		put(a, r, root, side, g, amp, bob)


## Parado: respiração e balanço do clipe com os braços soltos; de vez em quando muda de jeito
## (mão na cintura, braços cruzados, mãos juntas) e volta.
static func _idle(a: Object, r: Array) -> Vector3:
	a._stand(r)
	if a._mocap_ok():
		a._mocap_upper(r, "parado")
	a._loosen(r, "em_pe")
	a.support_motion.standing(a, r)
	var root: Vector3 = a._stand_off
	a._stand_off = Vector3.ZERO
	a._body_language(r, "em_pe")
	var width: float = a.j.get("vg", {}).get("largura", 0.105 * a.H)
	var apart := clampf((width / a.H - 0.103) * 92.0, -1.5, 4.0)
	for side: int in [1, -1]:
		var b: int = B.BRACO_E if side == 1 else B.BRACO_D
		var phase: float = a._recovery_phase + side * a._var * 3.4
		var drop: float = 1.0 - a.energy
		var upper: Quaternion = a.qz(side * (0.6 + apart + 0.9 * sin(phase))) * a.qx(5.8 + 1.5 * side + 1.8 * drop) * a.qy(6.0 * side)
		r[b] = (r[b] as Quaternion).slerp(upper, 0.83)
		r[b + 1] = (r[b + 1] as Quaternion).slerp(a.qx(-12.0 - 2.5 * side - 1.8 * sin(phase - 0.45)), 0.86)
		r[b + 2] = (r[b + 2] as Quaternion).slerp(a.qz(-side * 2.4) * a.qx(-1.0), 0.87)
	a.curl = Vector2(0.315, 0.33)
	var span: float = (6.8 + 3.8 * a._var) * float(a.style.get("troca", 1.0))
	var clock: float = a.t / span + a._var * 17.0
	var i := int(floor(clock))
	var u := clock - floorf(clock)
	var w := smoothstep(0.0, 0.10, u) * (1.0 - smoothstep(0.88, 1.0, u))
	var pick: int = taste(a, IDLES, i)[2]
	var hand := int(a.style.get("mao", -1))
	match pick:
		0:
			_crossed(a, r, root, w)
		1:
			put(a, r, root, hand, G["quadril"], w)
		2:
			for s: int in [1, -1]:
				put(a, r, root, s, G["junta"], w)
		3:
			for s: int in [1, -1]:
				put(a, r, root, s, G["quadril"], w)
		4:
			for s: int in [1, -1]:
				put(a, r, root, s, G["costas"], w)
	return root


## Braços cruzados: um antebraço por cima do outro, cada mão no braço oposto.
static func _crossed(a: Object, r: Array, root: Vector3, w: float) -> void:
	var H: float = a.H
	var vg: Dictionary = a.j.get("vg", {})
	var z := maxf(float(vg.get("torax", 0.085 * H)), float(vg.get("ventre", 0.08 * H)) * 0.92) + 0.025
	var top := int(a.style.get("mao", -1))
	for s: int in [-top, top]:
		var over := 0.022 if s == top else 0.0
		a.reach(r, root, s, Vector3(-0.058 * H * s, (0.665 + (0.012 if s == top else -0.01)) * H, z + over), Vector3(-0.95 * s, 0.12 if s == top else 0.2, -0.25), Vector3(0.1 * s, -0.2, -1), Vector3(0.75 * s, -0.9, 0.55), w, false)
	a.curl = (a.curl as Vector2).lerp(Vector2(0.22, 0.22), w)


static func _planted(a: Object, r: Array) -> Vector3:
	a._stand(r)
	a.support_motion.standing(a, r)
	var off: Vector3 = a._stand_off
	a._stand_off = Vector3.ZERO
	return off


# ------------------------------------------------------------------ de pé

static func _standing(a: Object, r: Array, p: String) -> Vector3:
	var H: float = a.H
	var t: float = a.t
	var root := _planted(a, r)
	var hand := int(a.style.get("mao", -1))          # mão boa
	var other := -hand
	match p:
		"ouvir":
			a._head(r, 3.0 + 5.0 * maxf(0.0, sin(t * 5.2)) * smoothstep(0.7, 1.0, sin(t * 0.7 + a._var * 9.0)))
			a._body_language(r, "conversar")
			cycle(a, r, root, [["ombro_opp", "ombro_opp"], ["quadril", "solta"], ["junta", "junta"], ["ombro_opp", "queixo"], ["solta", "solta"], ["costas", "costas"], ["quadril", "quadril"]], 8.5)
		"discutir":
			var push: float = 0.5 + 0.5 * sin(t * 2.3 + a._var * 5.0)
			var hot: float = 1.0 if a.talking else 0.45
			r[B.COLUNA] *= a.qx((3.0 + 6.0 * push) * hot) * a.qy(5.0 * sin(t * 1.1))
			r[B.PEITO] *= a.qx(3.0 * hot)
			r[B.CABECA] *= a.qx(-6.0 * hot + 4.0 * push) * a.qz(3.0 * sin(t * 1.9)) * a.qy(7.0 * sin(t * 6.5) * smoothstep(0.75, 1.0, sin(t * 0.8)))
			a._body_language(r, "conversar")
			if a.talking:
				cycle(a, r, root, [["solta", "aponta"], ["aberta", "aberta"], ["quadril", "corta"], ["peito", "aberta"], ["aberta", "aponta"], ["corta", "corta"]], 1.7, 1.0, Vector3(0, 0.035, 0.03))
			else:
				cycle(a, r, root, [["ombro_opp", "ombro_opp"], ["quadril", "quadril"], ["aberta", "aberta"], ["quadril", "pare"]], 3.4)
		"chorar":
			a.cry = maxf(a.cry, 0.8)
			r[B.COLUNA] *= a.qx(11)
			r[B.PEITO] *= a.qx(7)
			r[B.PESCOCO] *= a.qx(8)
			r[B.CABECA] *= a.qx(9)
			var both := sin(t * 0.35 + a._var * 6.0) > -0.35
			_hands_face(a, r, root, hand, 1.0)
			if both:
				_hands_face(a, r, root, other, 1.0)
			else:
				put(a, r, root, other, G["barriga"])
			a.eyes_shut = 0.85
		"rir":
			a.laugh = maxf(a.laugh, 0.9)
			var fold: float = 0.5 + 0.5 * sin(t * 0.9 + a._var * 5.0)
			r[B.COLUNA] *= a.qx(lerpf(-9.0, 17.0, fold))
			r[B.PEITO] *= a.qx(lerpf(-5.0, 7.0, fold))
			r[B.CABECA] *= a.qx(lerpf(-15.0, 2.0, fold)) * a.qz(5.0 * sin(t * 0.6))
			put(a, r, root, hand, G["barriga"])
			put(a, r, root, other, G["barriga"] if a._var < 0.4 else (G["peito"] if a._var < 0.7 else G["quadril"]))
		"lavar_louca":
			r[B.COLUNA] *= a.qx(9)
			a._head(r, 24)
			Actions.wash(a, r, root, hand)
		"escovar":
			r[B.COLUNA] *= a.qx(5)
			a._head(r, 4 + 2 * sin(t * 1.3))
			var m: Vector3 = a.mouth_at(r, root)
			var rub := sin(t * 19.0) * 0.011
			var dir := Vector3(0.93 * hand, -0.12, 0.35).normalized()
			var tip := m + Vector3(rub, 0.0, 0.004)
			var grip := tip + dir * 0.135
			a.reach(r, root, hand, grip, Vector3(-0.35 * hand, 0.75, -0.35), Vector3(-0.8 * hand, 0, -0.6), Vector3(hand, -0.6, 0.35))
			Actions.held(a, r, root, hand, "escova", _stick(grip, tip), 0.29)
			put(a, r, root, other, G["quadril"])
			_curls(a, hand, 0.8, 0.22)
			a.jaw_open = 3.5
		"espelho":
			if a.drink in ["figurino", "cabelo"]:
				r[B.CABECA] *= a.qy(8.0 * hand + sin(t) * 4.0) * a.qx(-5.0)
				Actions.beauty(a, r, root, hand)
				return root
			var mode := posmod(int(floor(t / 5.0 + a._var * 7.0)), 3)
			r[B.CABECA] *= a.qy(14.0 * sin(t * 0.9)) * a.qx(-4.0) * a.qz(5.0 * sin(t * 0.55))
			r[B.PEITO] *= a.qy(7.0 * sin(t * 0.45))
			var w := smoothstep(0.0, 0.18, fposmod(t / 5.0 + a._var * 7.0, 1.0)) * (1.0 - smoothstep(0.84, 1.0, fposmod(t / 5.0 + a._var * 7.0, 1.0)))
			put(a, r, root, other, G["quadril"])
			var hd: Transform3D = a.fk(r, root, B.CABECA)
			match mode:
				0:      # ajeita o cabelo com as duas mãos
					for s: int in [1, -1]:
						var pt := hd * Vector3((0.052 + 0.01 * sin(t * 3.0)) * s, 0.075 + 0.012 * sin(t * 2.3 + s), 0.02) * 1.0
						a.reach(r, root, s, pt + Vector3(0.028 * s, 0, 0), Vector3(-0.3 * s, 0.85, -0.45), Vector3(-s, 0, -0.1), Vector3(s, -0.45, 0.35), w)
				1:      # passa a mão no rosto
					var pt := hd * Vector3(0.05 * hand, 0.02 + 0.015 * sin(t * 2.0), 0.075)
					a.reach(r, root, hand, pt, Vector3(-0.1 * hand, 0.95, -0.25), Vector3(-0.75 * hand, 0, -0.7), Vector3(hand, -0.8, 0.2), w)
				_:
					put(a, r, root, hand, G["quadril"], w)
		"banho":
			var cyc: float = a.wash if a.wash >= 0.0 else fposmod(t / 34.0 + a._var * 0.9, 1.0)
			var hd: Transform3D = a.fk(r, root, B.CABECA)
			var win := func(from: float, to: float) -> float: return smoothstep(from, from + 0.03, cyc) * (1.0 - smoothstep(to - 0.03, to, cyc))
			var face: float = win.call(0.0, 0.16)
			var hair: float = win.call(0.14, 0.42)
			var arm: float = maxf(win.call(0.4, 0.5), win.call(0.5, 0.6))
			var body: float = win.call(0.58, 0.80)
			var rinse: float = win.call(0.78, 1.0)
			a.foam = 0.0 if a.quick else clampf(smoothstep(0.18, 0.32, cyc) * (1.0 - smoothstep(0.82, 0.95, cyc)), 0.0, 1.0)
			r[B.CABECA] *= a.qx(-20.0 * face + 12.0 * hair + 6.0 * body - 22.0 * rinse)
			r[B.PEITO] *= a.qx(-5.0 * face - 6.0 * rinse) * a.qy(8.0 * sin(t * 0.9) * body)
			r[B.COLUNA] *= a.qz(2.5 * sin(t * 0.8)) * a.qx(7.0 * body)
			a.eyes_shut = maxf(0.95 * hair, maxf(0.9 * face, 0.85 * rinse))
			hd = a.fk(r, root, B.CABECA)
			var rub := sin(t * 7.5)
			for s: int in [1, -1]:
				# rosto: as duas mãos passam da testa ao queixo
				var fy := lerpf(0.055, -0.045, 0.5 - 0.5 * cos(t * 2.4))
				a.reach(r, root, s, hd * Vector3(0.036 * s, fy, 0.098), hd.basis * Vector3(-0.2 * s, 0.95, -0.2), hd.basis * Vector3(-0.2 * s, 0, -1), Vector3(0.8 * s, -1.0, 0.1), maxf(face, rinse * 0.9))
				a.reach(r, root, s, hd * Vector3(s * (0.062 + 0.008 * rub), 0.125 + 0.014 * rub * s, -0.015), Vector3(-0.55 * s, 0.75, -0.4), Vector3(-s, -0.45, 0), Vector3(s, -0.15, 0.5), hair)
			if arm > 0.01:
				# um braço estendido, a outra mão desliza do pulso ao ombro
				var sd := 1 if cyc < 0.50 else -1
				a._arm(r, sd, 62.0 * arm, 14.0 * arm, 22.0 * arm)
				var up: Transform3D = a.fk(r, root, B.BRACO_E if sd == 1 else B.BRACO_D)
				var wr: Transform3D = a.fk(r, root, B.MAO_E if sd == 1 else B.MAO_D)
				var on := up.origin.lerp(wr.origin, 0.52 + 0.40 * sin(t * 2.7)) + Vector3(-0.030 * sd, 0.022, 0.030)
				a.reach(r, root, -sd, on, (wr.origin - up.origin).normalized().lerp(Vector3(sd, 0, 0), 0.6), Vector3(sd * 0.4, -0.7, -0.4), Vector3(-sd, -0.7, 0.2), arm)
			put(a, r, root, hand, G["ombro_opp"], body, Vector3(0, 0.06 * sin(t * 2.6), 0.0))
			put(a, r, root, other, G["ombro_opp"], rinse * 0.24, Vector3(0, 0.03 * sin(t * 2.2), 0))
			_curls(a, 1, 0.28, 0.28)
		"dj":
			var b: float = a.beat
			var hit := pow(absf(cos(PI * b)), 2.0)
			root.y -= 0.018 * H * hit
			root.x += 0.014 * H * sin(PI * b * 0.5)
			r[B.COLUNA] *= a.qx(7.0 + 2.0 * hit)
			r[B.CABECA] *= a.qx(6.0 + 9.0 * hit) * a.qz(4.0 * hand)
			for s: int in [1, -1]:
				a.foot(r, root, s, 0.085 * H * s, 0.0, 0.0, 9.0 * hit if s == hand else 0.0)
			var phase := posmod(int(floor(b / 8.0 + a._var * 3.0)), 3)
			var hd: Transform3D = a.fk(r, root, B.CABECA)
			var ear := hd * Vector3(0.088 * other, 0.055, 0.005)
			a.reach(r, root, hand, Vector3(0.17 * hand + 0.035 * sin(TAU * b), 1.0, 0.42), Vector3(-0.1 * hand, -0.15, 1), Vector3(0, -1, 0), Vector3(hand, -0.8, -0.5))
			if phase == 0:
				put(a, r, root, other, G["cima"], 1.0, Vector3(0.04 * sin(PI * b), -0.05 * hit, 0) * H)
			elif phase == 1:
				a.reach(r, root, other, ear, Vector3(-0.1 * other, 0.9, -0.3), Vector3(-other, 0, 0), Vector3(other, -0.7, 0.2))
			else:
				a.reach(r, root, other, Vector3(0.2 * other, 1.0, 0.42 + 0.02 * sin(TAU * b * 2.0)), Vector3(-0.1 * other, -0.15, 1), Vector3(0, -1, 0), Vector3(other, -0.8, -0.5))
			a.items.append(["fone", hd])
		"limpar":
			if a.drink == "arrumar_cama":
				var reach := 0.5 + 0.5 * sin(a.pose_t * 1.8)
				r[B.COLUNA] *= a.qx(22 + reach * 14)
				r[B.PEITO] *= a.qx(11)
				var cloth := Vector3(0, 0.79 + 0.1 * reach, 0.32 + 0.16 * reach)
				for side in [-1, 1]:
					a.reach(r, root, side, cloth + Vector3.RIGHT * side * 0.11, Vector3(-side, -0.3, 0.4), Vector3.DOWN, Vector3(side, -0.7, -0.3))
				a.items.append(["roupa", Transform3D(Basis(Vector3.RIGHT, -0.23 * reach), cloth)])
				_curls(a, 1, 0.53, 0.53)
				return root
			var s := sin(t * 2.4)
			r[B.COLUNA] *= a.qx(13) * a.qy(9.0 * s * hand)
			a._head(r, 17)
			root.z += 0.02 * s
			for q: int in [1, -1]:
				a.foot(r, root, q, 0.095 * q, 0.13 if q == hand else -0.09, 0.0, 0.0 if q == hand else 10.0)
			var low := Vector3(0.05 * hand + 0.09 * s, 0.60 * H, 0.30)
			var high := Vector3(0.07 * other - 0.03 * s, 0.75 * H, 0.20)
			var dir := (low - high).normalized()
			a.reach(r, root, hand, low, Vector3(-hand, -0.05, 0.3), Vector3(0, -0.5, 0.85), Vector3(hand, -0.6, -0.4))
			a.reach(r, root, other, high, Vector3(-other, 0.05, 0.3), Vector3(0, -0.4, -0.9), Vector3(other, -0.6, -0.4))
			var floor_at := low + dir * (low.y / maxf(-dir.y, 0.15))
			a.items.append(["vassoura", _stick(high - dir * 0.10, floor_at)])
			_curls(a, 1, 0.85, 0.85)
		"lavar_roupa":
			var u: float = fposmod(t / 4.6 + a._var, 1.0)
			var down := smoothstep(0.05, 0.4, u) * (1.0 - smoothstep(0.55, 0.9, u))
			r[B.COLUNA] *= a.qx(10 + 20 * down)
			r[B.PEITO] *= a.qx(8 * down)
			a._head(r, 16 - 8 * down)
			root += Vector3(0, -0.05 * H * down, -0.05 * H * down)
			for q: int in [1, -1]:
				a.foot(r, root, q, 0.085 * q, 0.0)
			var at := Vector3(0.10 * hand * (1.0 - down), lerpf(1.02, 0.84, down), lerpf(0.27, 0.46, down))
			if a.drink == "guardar_roupa":
				at.y += 0.16 + 0.13 * down
			var fold := Transform3D(Basis(Vector3.UP, 0.22 * sin(t)) * Basis(Vector3.RIGHT, 0.11 * cos(t)), at)
			for q: int in [1, -1]:
				a.reach(r, root, q, fold * Vector3(0.1 * q, -0.01, 0), Vector3(-0.35 * q, -0.3, 0.9), Vector3(-q, 0.3, 0), Vector3(q, -0.8, -0.4))
			a.items.append(["roupa", fold])
			_curls(a, 1, 0.5, 0.5)
		"fumar":
			# leva à boca, puxa, segura, solta a fumaça para o lado e descansa a mão
			var cyc: float = fposmod(t + a._var * 7.0, 9.0)
			var up := smoothstep(0.0, 1.0, cyc) * (1.0 - smoothstep(2.5, 3.5, cyc))
			var out := smoothstep(3.3, 3.8, cyc) * (1.0 - smoothstep(5.0, 5.8, cyc))
			var m: Vector3 = a.mouth_at(r, root)
			var low := Vector3(0.17 * hand, 0.62 * H, 0.16)
			r[B.CABECA] *= a.qx(4.0 * up - 9.0 * out) * a.qy(-16.0 * hand * out)
			r[B.COLUNA] *= a.qx(-2.0 + 2.0 * up)
			put(a, r, root, other, G["barriga"])
			a.reach(r, root, hand, low.lerp(m + Vector3(0.052 * hand, -0.050, 0.052), up), Vector3(-0.25 * hand, 0.35, 0.9).lerp(Vector3(-0.55 * hand, 0.80, 0.05), up), Vector3(-hand, -0.2, 0.0).lerp(Vector3(-0.15 * hand, 0, -1), up), Vector3(0.8 * hand, -1.0, 0.0))
			_curls(a, hand, 0.30, 0.35)
			a.items.append(["cigarro" if hand == 1 else "cigarro_d", hand])
			if out > 0.05:
				var hx: Transform3D = a.fk(r, root, B.CABECA)
				a.items.append(["baforada", Transform3D(hx.basis.orthonormalized(), a.mouth_at(r, root) + Vector3(0, 0, 0.02))])
				a.jaw_open = 3.5 * out
		"apontar":
			var w := smoothstep(0.0, 0.45, a.pose_t)
			var yaw := clampf(a.look_target.x * a.look_w, -1.2, 1.2)
			var side := hand if absf(yaw) < 0.5 else (1 if yaw > 0.0 else -1)
			r[B.PEITO] *= a.qy(rad_to_deg(yaw) * 0.3)
			var sh: Transform3D = a.fk(r, root, B.OMBRO_E if side == 1 else B.OMBRO_D)
			var dir := Vector3(sin(yaw), clampf(-a.look_target.y * a.look_w, -0.5, 0.5), cos(yaw)).normalized()
			var at := sh.origin + Vector3(0.09 * side, 0, 0) + dir * (0.37 * H)
			a.reach(r, root, side, at, dir, Vector3(-0.6 * side, -0.8, 0), Vector3(side, -0.7, 0), w)
			put(a, r, root, -side, G["quadril"])
			_curls(a, side, -0.9, 0.22)
		"treinar":
			if a.drink == "alongar":
				Actions.stretch(a, r, root)
				return root
			root = _train(a, r, root)
	return root


static func _curls(a: Object, side: int, c: float, other: float) -> void:
	a.curl = Vector2(c, other) if side == 1 else Vector2(other, c)


## Mão tapando o rosto (choro).
static func _hands_face(a: Object, r: Array, root: Vector3, s: int, w: float) -> void:
	var hd: Transform3D = a.fk(r, root, B.CABECA)
	var m: Vector3 = a.j.get("mouth_anchor", Vector3(0, -0.022, 0.055) * a.H)
	var at := hd * (m + Vector3(0.036 * s, 0.030, -0.002))
	var f := hd.basis * Vector3(-0.22 * s, 0.95, -0.18)
	var n := hd.basis * Vector3(-0.28 * s, 0.0, -1.0)
	a.reach(r, root, s, at, f, n, Vector3(0.75 * s, -1.0, 0.15), w)
	if s == 1:
		a.curl.x = 0.16
	else:
		a.curl.y = 0.16


## Objeto comprido entre dois pontos: a origem na pegada, o eixo +Z aponta para a ponta.
static func _stick(from: Vector3, to: Vector3) -> Transform3D:
	var d := (to - from).normalized()
	var up := Vector3.UP if absf(d.y) < 0.95 else Vector3.BACK
	return Transform3D(Basis.looking_at(d, up, true), from)


static func _train(a: Object, r: Array, root: Vector3) -> Vector3:
	var H: float = a.H
	var kind := posmod(int(a.style.get("var", 0)) + int(a.pose_t / 24.0), 6)
	# quem está cansado encurta o movimento; no fim da série a repetição pesa
	var deep := float(a.style.get("fundo", 1.0)) * lerpf(0.68, 1.0, clampf(float(a.energy) * 1.4, 0.0, 1.0)) * (1.0 - 0.16 * smoothstep(14.0, 24.0, fposmod(a.pose_t, 24.0)))
	var u: float = (0.5 - 0.5 * cos(a.t * (1.62 + 0.48 * float(a.energy) + 0.28 * float(a._var)))) * deep
	a.jaw_open = 2.0 + 2.0 * u
	match kind:
		0:      # rosca alternada com halteres
			for s: int in [1, -1]:
				var k := u if s == 1 else 1.0 - u
				var at := Vector3(0.135 * H * s, lerpf(0.45, 0.745, k) * H, lerpf(0.05, 0.11, k) * H + 0.09 * sin(PI * k))
				var f := Vector3(0, -cos(PI * k * 0.86), sin(PI * k * 0.86) * 0.9 + 0.05)
				var n := Vector3(-1.0 * s * (1.0 - k), sin(PI * k * 0.86) * k, -k)
				a.reach(r, root, s, at, f, n, Vector3(0.3 * s, -1, -0.8))
				a.items.append(["halter", s])
		1:      # agachamento com halteres nos ombros
			root += Vector3(0, -0.21 * H * u, -0.10 * H * u)
			r[B.COLUNA] *= a.qx(25.0 * u)
			r[B.CABECA] *= a.qx(-17.0 * u)
			for s: int in [1, -1]:
				a.foot(r, root, s, 0.125 * H * s, 0.0, 0.0, 0.0, 16.0)
			var ch: Transform3D = a.fk(r, root, B.PEITO)
			for s: int in [1, -1]:
				a.reach(r, root, s, ch * (Vector3(0.115 * s, 0.10, 0.10) * H), ch.basis * Vector3(-0.3 * s, 0.9, 0.1), ch.basis * Vector3(-s, 0, -0.2), Vector3(0.5 * s, -1, 0.4))
				a.items.append(["halter", s])
		2:      # polichinelo
			var k := absf(sin(a.t * 3.6))
			var hop: float = 0.045 * H * sin(PI * fposmod(a.t * 3.6 / PI * 2.0, 1.0))
			root = Vector3(0, hop - 0.015 * H, 0)
			for s: int in [1, -1]:
				a.foot(r, root, s, lerpf(0.05, 0.17, k) * H * s, 0.0, hop, 14.0)
				a._arm(r, s, 0, lerpf(12.0, 158.0, k), lerpf(12.0, 26.0, k))
		4:      # elevação lateral
			for s: int in [1, -1]:
				a._arm(r, s, 6, lerpf(9.0, 84.0, u), lerpf(16.0, 9.0, u))
				a.items.append(["halter", s])
			r[B.CABECA] *= a.qx(-3.0 * u)
		5:      # remada curvada
			root += Vector3(0, -0.03 * H, -0.06 * H)
			r[B.COLUNA] *= a.qx(38.0)
			r[B.PEITO] *= a.qx(8.0)
			r[B.CABECA] *= a.qx(-24.0)
			for s: int in [1, -1]:
				a.foot(r, root, s, 0.085 * H * s, 0.0, 0.0, 0.0, 10.0)
			for s: int in [1, -1]:
				a.reach(r, root, s, Vector3(0.12 * s, lerpf(0.40, 0.575, u), lerpf(0.20, 0.13, u)) * H, Vector3(0, -1, 0.1), Vector3(-s, 0, 0), Vector3(0.5 * s, 0.6, -1.0))
				a.items.append(["halter", s])
		_:      # desenvolvimento acima da cabeça
			for s: int in [1, -1]:
				var at := Vector3(lerpf(0.175, 0.09, u) * s, lerpf(0.86, 1.15, u), 0.035) * H
				a.reach(r, root, s, at, Vector3(-0.12 * s, 0.9, 0.2), Vector3(0, 0, 1), Vector3(s, -0.7, 0.1))
				a.items.append(["halter", s])
	_curls(a, 1, 0.92 if kind != 2 else 0.1, 0.92 if kind != 2 else 0.1)
	return root


static func _effort(a: Object, r: Array, p: String) -> Vector3:
	var H: float = a.H
	var t: float = a.t
	var root := Vector3.ZERO
	match p:
		"vomitar":
			# de joelhos no vaso: mãos na borda, o corpo contrai em ondas
			var thigh := float(a.j.get("hip", 0.9)) - float(a.j.get("knee", 0.48))
			var wave: float = fposmod(t, 5.2)
			var heave := pow(sin(PI * clampf(wave / 1.3, 0.0, 1.0)), 2.0)
			root = Vector3(0, thigh + 0.055 - float(a.j.get("hip", 0.9)), 0)
			r[B.COLUNA] = a.qx(38.0 + 9.0 * heave)
			r[B.PEITO] = a.qx(16.0 + 7.0 * heave)
			r[B.PESCOCO] = a.qx(6.0)
			r[B.CABECA] = a.qx(10.0 + 8.0 * heave)
			for s: int in [1, -1]:
				a._leg(r, s, 4, 96, 34, 5)
				a.reach(r, root, s, Vector3(0.175 * s, 0.43, 0.44), Vector3(-0.2 * s, -0.1, 1), Vector3(0, -1, 0), Vector3(s, -0.3, -0.5))
			_curls(a, 1, 0.55, 0.55)
			a.eyes_shut = 0.5 + 0.5 * heave
			a.jaw_open = 3.0 + 13.0 * heave
			if heave > 0.45:
				var hx: Transform3D = a.fk(r, root, B.CABECA)
				a.items.append(["jato", Transform3D(hx.basis.orthonormalized(), a.mouth_at(r, root))])
			a.stress = maxf(a.stress, 0.6)
		"bicicleta":
			var ph: float = t * 7.4
			root = Vector3(0, float(a.seat_h) + 0.05 * H - float(a.j.get("hip", 0.9)) + 0.006 * sin(ph * 2.0), 0)
			r[B.COLUNA] = a.qx(23) * a.qz(2.2 * sin(ph))
			r[B.PEITO] = a.qx(9)
			r[B.CABECA] = a.qx(-21)
			for s: int in [1, -1]:
				var k: float = ph + (0.0 if s == 1 else PI)
				a.foot(r, root, s, 0.095 * s, 0.23 + 0.155 * cos(k), 0.20 + 0.155 * sin(k), 10.0 + 12.0 * sin(k), 0.0)
				a.reach(r, root, s, Vector3(0.235 * s, 1.135, 0.66), Vector3(0, -0.15, 1), Vector3(0, -1, 0), Vector3(s, -0.7, -0.3))
			_curls(a, 1, 0.78, 0.78)
			a._breath(r, 1.6)
			a.jaw_open = 3.0
		"saco":
			# sequência de quem sabe: dois diretos, cruzado, gancho e um respiro na guarda
			var beat: float = fposmod(t * 2.1, 6.0)
			var n := int(beat)
			var f: float = beat - n
			var side: int = [1, 1, -1, 1, 0, 0][n]
			var hit := pow(sin(PI * clampf(f / 0.62, 0.0, 1.0)), 1.6) if side != 0 else 0.0
			var hook := n == 3
			root = Vector3(0.012 * sin(t * 4.2), -0.045 * H + 0.012 * absf(sin(t * 4.2)), 0.05 * hit)
			r[B.COLUNA] = a.qx(8.0 + 4.0 * hit) * a.qy(-15.0 * side * hit)
			r[B.PEITO] = a.qx(4.0) * a.qy(-15.0 * side * hit)
			r[B.CABECA] = a.qx(5.0) * a.qy(22.0 * side * hit)
			a.foot(r, root, 1, 0.085 * H, 0.13, 0.0, 0.0, 12.0)
			a.foot(r, root, -1, -0.095 * H, -0.17, 0.0, 16.0 + 8.0 * hit, 26.0)
			for s: int in [1, -1]:
				var guard := Vector3(0.075 * s, 0.845 * H, 0.21 + 0.03 * s)
				var to := Vector3(0.015 * s, 0.80 * H, 0.50) if not hook else Vector3(0.10 * s, 0.76 * H, 0.42)
				var w := hit if s == side else 0.0
				a.reach(r, root, s, guard.lerp(to, w), Vector3(-0.15 * s, 0.75, 0.6).lerp(Vector3(-0.9 * s if hook else 0.0, 0.0, 1.0), w), Vector3(-s, 0, 0).lerp(Vector3(0, -1, 0), w), Vector3(0.6 * s, -1.0, -0.2).lerp(Vector3(s, 0.1, -0.4), w if hook else 0.0))
			_curls(a, 1, 0.96, 0.96)
			a.jaw_open = 4.0 * hit
		"esteira":
			var keep: float = a.speed
			a.speed = 2.8
			root = a._locomotion(r, "correr")
			a.speed = keep
			a._breath(r, 1.8)
			a.jaw_open = 2.5
			_curls(a, 1, 0.6, 0.6)
		"celebrar":
			a.laugh = maxf(a.laugh, 0.25)
			var c: float = fposmod(t * 1.55 + a._var, 1.0)
			var air := clampf((c - 0.32) / 0.5, 0.0, 1.0)
			var hop := 4.0 * air * (1.0 - air) * 0.13 * H
			var crouch := (1.0 - smoothstep(0.12, 0.34, c)) + smoothstep(0.82, 1.0, c)
			root = Vector3(0, hop - 0.055 * H * crouch - 0.008 * H, -0.01 * H)
			r[B.COLUNA] = a.qx(7.0 * crouch - 6.0 * air)
			r[B.CABECA] = a.qx(-10.0)
			for s: int in [1, -1]:
				a.foot(r, root, s, 0.085 * H * s, -0.05 * hop, hop * 0.95, 30.0 * smoothstep(0.0, 0.05, hop))
			var first := -1 if a._var < 0.5 else 1
			for s: int in [1, -1]:
				var rhythm := t * 8.1 + (0.65 if s != first else 0.0)
				var lift := 0.5 + 0.5 * sin(rhythm)
				var hand := Vector3(s * (0.213 + 0.048 * lift), 1.018 + 0.053 * lift, 0.088 + 0.019 * cos(rhythm)) * H
				hand.y += hop
				var tip := Vector3(s * (0.19 + 0.25 * lift), 1.0, -0.04)
				var palm := Vector3(-0.36 * s, 0.02, 1.0)
				a.reach(r, root, s, hand, tip, palm, Vector3(0.94 * s, -0.46, -0.27), 1.0, false)
			_curls(a, first, 0.067, 0.1)
			a.jaw_open = 9.0
		"prova_equilibrio":
			var s: int = 1 if a._var < 0.5 else -1
			var wob := sin(t * 1.7 + a._var * 5.0) + 0.45 * sin(t * 3.9) + 0.2 * sin(t * 7.3)
			var tired: float = 1.0 + 1.3 * (1.0 - a.energy)
			root = Vector3(0.052 * H * s + 0.008 * wob * tired, -0.012 * H, 0)
			r[B.RAIZ] = a.qz(2.4 * wob * tired)
			r[B.COLUNA] = a.qz(-4.0 * wob * tired) * a.qx(3)
			a._leg(r, -s, 62 + 4 * wob, 98 + 5 * wob, 24, 7)
			a.foot(r, root, s, 0.02 * H * s, 0.0, 0.0, 0.0, 8.0)
			for q: int in [1, -1]:
				a._arm(r, q, 8, 84 - 13.0 * wob * q * tired, 10, 0)
				r[B.MAO_E if q == 1 else B.MAO_D] = a.qz(12.0 * q)
			r[B.CABECA] = a.qx(3) * a.qz(-2.0 * wob)
			_curls(a, 1, 0.08, 0.08)
		"prova_segurar":
			root = _planted(a, r)
			var tired := clampf(1.15 - a.energy, 0.1, 1.0)
			var tr := sin(t * 27.0) * 0.004 * tired
			var sag := 0.03 * tired * (0.5 + 0.5 * sin(t * 0.7))
			r[B.PEITO] *= a.qx(-4)
			r[B.CABECA] *= a.qx(-7)
			var c := Vector3(tr, 1.20 * H - sag, 0.05)
			for s: int in [1, -1]:
				a.reach(r, root, s, c + Vector3(0.165 * s, -0.03, 0), Vector3(-0.08 * s, 0.97, 0.12), Vector3(-s, 0.1, 0), Vector3(s, -0.5, 0.45))
			a.items.append(["caixa", Transform3D(Basis(Vector3.BACK, 0.03 * sin(t * 1.1)), c)])
			_curls(a, 1, 0.12, 0.12)
	return root


# ------------------------------------------------------------------ sentado

## 0 mãos nas coxas, 1 e 3 perna cruzada, 2 braço no encosto, 4 debruçado, 5 tornozelos cruzados à frente, 6 queixo na mão,
## 7 pernas abertas. O corpo e o temperamento escolhem.
static func _sit_kind(a: Object) -> int:
	var sv := int(a.style.get("var", 0))
	var turn := int(a.t / (21.0 * float(a.style.get("troca", 1.0))))
	var per: Dictionary = a.persona
	var conf := float(per.get("conf", 0.5))
	var ext := float(per.get("ext", 0.5))
	var fem := float(a.j.get("fem", 0.0))
	var best := 0
	var top := -9.0
	var want := posmod(hash(sv + turn * 131), 3)
	var like := [0.1, 0.25 + 0.3 * fem, 0.9 * (conf - 0.4) + 0.4 * ext, 0.25 + 0.3 * fem, 0.35 - 0.4 * fem, 0.2 + 0.2 * (1.0 - conf), 0.55 * (1.0 - ext), 0.75 * conf - 0.8 * fem]
	for n in like.size():
		like[n] = float(like[n]) + 0.9 * (posmod(hash(sv * 7 + n * 1009), 1000) / 1000.0)
	for n in want + 1:
		top = -9.0
		for q in like.size():
			if like[q] > top:
				top = like[q]
				best = q
		if n < want:
			like[best] = -10.0
	return best


static func _seat(a: Object, r: Array, p: String) -> Vector3:
	var H: float = a.H
	var t: float = a.t
	var hip := float(a.j.get("hip", 0.9))
	var hand := int(a.style.get("mao", -1))
	if p == "sentado_borda":
		var rb := Vector3(0, a.seat_h + 0.055 * H - hip, 0)
		for s: int in [1, -1]:
			var k := sin(t * 1.5 + (0.0 if s == 1 else 2.2) + a._var * 4.0)
			a._leg(r, s, 82, 72 + 13 * k, 18, 5)
		r[B.COLUNA] = a.qx(5)
		r[B.PEITO] = a.qx(-3)
		for s: int in [1, -1]:
			a.reach(r, rb, s, Vector3(0.21 * s, a.seat_h + 0.004, -0.09), Vector3(0.5 * s, -0.08, 0.85), Vector3(0, -1, 0), Vector3(s, 0.1, -0.9))
		_curls(a, 1, 0.06, 0.06)
		a._breath(r)
		return rb
	var root: Vector3 = a._sit(r, "sentado", hip)
	var lap: float = a.seat_h + 0.105 * H
	var thigh: float = hip - float(a.j.get("knee", 0.5))
	# cada um tem três jeitos de sentar e vai de um a outro no seu tempo
	var kind := _sit_kind(a)
	match p:
		"sentado", "sentado_falando":
			# perna cruzada, mãos no colo, braço no encosto... cada um senta de um jeito
			if kind in [1, 3] and float(a.j.get("wt", 0.4)) < 0.62:
				var s: int = 1 if a._var < 0.5 else -1
				a._leg(r, s, 101, 74, 26, -13)
				root.x -= 0.008 * s
			elif kind == 5:      # pernas esticadas, tornozelo sobre tornozelo
				var top := 1 if a._var < 0.5 else -1
				a.foot(r, root, top, -0.020 * top, thigh * 1.42, 0.045, -14.0, 6.0)
				a.foot(r, root, -top, -0.012 * top, thigh * 1.36, 0.0, -10.0, 8.0)
			elif kind == 7:      # pernas abertas, dono do lugar
				for s: int in [1, -1]:
					a.foot(r, root, s, 0.20 * s, thigh * 0.98, 0.0, 0.0, 22.0)
			r[B.COLUNA] = a.qx({4: 9.0, 5: -9.0, 6: 11.0, 7: -7.0}.get(kind, -5.0) + 0.6 * float(a.style["coluna"]))
			a._head(r, 2)
			for s: int in [1, -1]:
				match kind:
					4:      # debruçado, antebraços nas coxas
						a.reach(r, root, s, Vector3(0.05 * s, lap + 0.045, thigh * 0.93), Vector3(-0.6 * s, -0.35, 0.7), Vector3(-0.5 * s, -0.8, 0), Vector3(s, -0.35, -0.3), 1.0, false)
					6:      # queixo na mão, cotovelo na coxa; a outra atravessa o colo
						if s == hand and not a.talking:
							var hd: Transform3D = a.fk(r, root, B.CABECA)
							a.reach(r, root, s, hd * Vector3(0.018 * s, -0.050, 0.070), Vector3(-0.45 * s, 0.75, -0.1), Vector3(-0.2 * s, 0.4, -0.9), Vector3(0.35 * s, -1.0, 0.45), 1.0, false)
							_curls(a, s, 0.60, 0.3)
						else:
							a.reach(r, root, s, Vector3(0.0, lap + 0.04, thigh * 0.60), Vector3(-0.9 * s, -0.1, 0.35), Vector3(0, -1, -0.1), Vector3(s, -0.3, -0.6), 1.0, false)
					7:
						a.reach(r, root, s, Vector3(0.155 * s, lap + 0.02, thigh * 0.74), Vector3(-0.25 * s, -0.2, 0.9), Vector3(0, -1, 0), Vector3(s, -0.1, -0.6), 1.0, false)
					2:      # um braço aberto no encosto
						if s == hand:
							a._arm(r, s, 4, 66, 42, 0, 0)
						else:
							a.reach(r, root, s, Vector3(0.10 * s, lap + 0.02, thigh * 0.62), Vector3(-0.35 * s, -0.12, 0.9), Vector3(0, -1, 0), Vector3(s, -0.3, -0.7), 1.0, false)
					_:
						a.reach(r, root, s, Vector3((0.10 if kind == 0 else 0.035) * s, lap + (0.02 if kind == 0 else 0.05), thigh * (0.68 if kind == 0 else 0.42 + 0.06 * s)),
							Vector3((-0.3 if kind == 0 else -0.9) * s, -0.12, 0.9 if kind == 0 else 0.35), Vector3(0, -1, 0 if kind == 0 else -0.2), Vector3(s, -0.3, -0.7), 1.0, false)
			if p == "sentado_falando" and a.talking:
				var live: float = 0.6 + 0.4 * smoothstep(-0.4, 0.4, sin(t * 0.9 + a._var * 8.0))
				var bk := [["baixa", "conta"], ["conta", "conta"], ["baixa", "abre"], ["abre", "abre"]]
				_seat_talk(a, r, root, bk, live)
				r[B.PEITO] *= a.qx(2.0 * sin(t * 2.1)) * a.qy(3.0 * sin(t * 1.2))
				r[B.CABECA] *= a.qx(3.0 * sin(t * 3.1)) * a.qz(3.0 * sin(t * 1.3))
		"sentado_triste":
			r[B.COLUNA] = a.qx(25)
			r[B.PEITO] = a.qx(9)
			r[B.PESCOCO] = a.qx(9)
			r[B.CABECA] = a.qx(17 + 3 * sin(t * 0.5))
			if a._var < 0.5:
				for s: int in [1, -1]:
					a.reach(r, root, s, Vector3(0.03 * s, lap - 0.02, thigh * 1.0), Vector3(-0.35 * s, -0.8, 0.4), Vector3(-0.9 * s, 0, -0.3), Vector3(s, 0.1, -0.5), 1.0, false)
			else:
				_hands_face(a, r, root, hand, 1.0)
				a.reach(r, root, -hand, Vector3(-0.05 * hand, lap + 0.03, thigh * 0.55), Vector3(0.85 * hand, -0.1, 0.4), Vector3(0, -1, 0), Vector3(-hand, -0.2, -0.5), 1.0, false)
		"sentado_rindo":
			a.laugh = maxf(a.laugh, 0.9)
			r[B.COLUNA] = a.qx(8.0 * sin(t * 0.9))
			r[B.CABECA] = a.qx(-10.0)
			for s: int in [1, -1]:
				put(a, r, root, s, _low(G["barriga"], a.seat_h + 0.055 * H - hip, H))
		"relaxar":
			r[B.COLUNA] = a.qx(-14)
			r[B.PEITO] = a.qx(4)
			r[B.CABECA] = a.qx(6 + 3 * sin(t * 0.3))
			root.z += 0.05
			a.foot(r, root, 1, 0.11, thigh * 1.45, 0.0, -9.0, 9.0)
			a.foot(r, root, -1, -0.075, thigh * 1.36, 0.0, -9.0, 9.0)
			var both: bool = a._var < 0.45
			var hd: Transform3D = a.fk(r, root, B.CABECA)
			for s: int in [1, -1]:
				if both:
					a.reach(r, root, s, hd * Vector3(0.035 * s, 0.05, -0.085), Vector3(-0.85 * s, 0.35, 0), Vector3(0, 0, 1), Vector3(s, 0.1, 0.15))
				elif s == hand:
					a._arm(r, s, 2, 68, 38)
				else:
					put(a, r, root, s, _low(G["barriga"], root.y, H))
			a.eyes_shut = 0.35
		"jogar_cartas":
			r[B.COLUNA] = a.qx(8)
			var cyc: float = fposmod(t / 5.5 + a._var, 1.0)
			var play := smoothstep(0.55, 0.68, cyc) * (1.0 - smoothstep(0.8, 0.95, cyc))
			a._head(r, 17 - 9 * play)
			var other := -hand
			var fan := Vector3(0.085 * other, a.seat_h + 0.30 * H, 0.29)
			a.reach(r, root, other, fan, Vector3(-0.35 * other, 0.8, 0.35), Vector3(-0.5 * other, 0.1, -0.85), Vector3(other, -0.9, -0.2))
			a.items.append(["cartas", Transform3D(Basis(Vector3.UP, 0.25 * other) * Basis(Vector3.RIGHT, -0.35), fan + Vector3(-0.012 * other, 0.055, 0.0))])
			var pick := fan + Vector3(-0.055 * other, 0.05, -0.035)
			var table := Vector3(0.05 * hand, a.seat_h + 0.32, 0.46)
			a.reach(r, root, hand, pick.lerp(table, play) + Vector3(0, 0.08 * sin(PI * play), 0), Vector3(-0.5 * hand, lerpf(0.4, -0.3, play), 0.75), Vector3(-0.6 * hand, -0.6, 0.2), Vector3(hand, -0.9, -0.2))
			_curls(a, other, 0.62, 0.5)
	a._breath(r)
	return root


static func _low(g: Array, dy: float, H: float) -> Array:
	var q := g.duplicate()
	q[1] = float(q[1]) + dy / H
	return q


static func _seat_talk(a: Object, r: Array, root: Vector3, bank: Array, live: float) -> void:
	var H: float = a.H
	var y0: float = a.seat_h
	var set_ := {
		"baixa": [0.09, 0.0, 0.0, 0, 0, 0, 0, 0, 0, 0.0],
		"conta": [0.075, y0 / H + 0.29, 0.20, -0.45, 0.45, 0.75, -0.7, 0.55, 0, 0.22],
		"abre": [0.17, y0 / H + 0.255, 0.18, 0.4, 0.15, 0.9, -0.2, 1, 0, 0.12],
	}
	var clock: float = a.t / (1.9 * float(a.style.get("troca", 1.0))) + a._var * 31.0
	var i := int(floor(clock))
	var k := smoothstep(0.0, 0.4, clock - i)
	var now: Array = taste(a, bank, i)
	var old: Array = taste(a, bank, i - 1)
	for side: int in [1, -1]:
		var q := 0 if side == 1 else 1
		var bob := Vector3(0, 0.018 * sin(a.t * 4.7 + side), 0.012 * sin(a.t * 3.9))
		if old[q] != "baixa":
			put(a, r, root, side, set_[old[q]], live * (1.0 - k) if now[q] != old[q] else live, bob)
		if now[q] != "baixa" and now[q] != old[q]:
			put(a, r, root, side, set_[now[q]], live * k, bob)


# ------------------------------------------------------------------ deitado e água

## Deitado: o corpo fica com o quadril em cima do ponto da vaga, a cabeça para trás (-Z) e os pés
## para a frente. lie_h é a altura do colchão.
static func _lie(a: Object, r: Array, p: String) -> Vector3:
	var H: float = a.H
	var t: float = a.t
	var hip := float(a.j.get("hip", 0.9))
	var vg: Dictionary = a.j.get("vg", {})
	var back := float(vg.get("costas", 0.075 * H))
	var br := sin(t * 1.15 + a._var * 4.0)
	var lift: float = a.lie_h - hip - 0.02 * H
	var kind := posmod(int(a.style.get("var", 0)) + int(a.t / 40.0), 4)
	if p == "sol":
		kind = 4 if a._var < 0.65 else 5
	elif p == "deitado":
		kind = 6
	elif p == "abdominal":
		return _crunch(a, r, lift, back)
	elif p == "supino":
		return _press(a, r, lift, back)
	elif p == "deitado_junto":
		return _lie_together(a, r, lift, br, vg)
	match kind:
		0, 6, 4:      # de costas
			r[B.RAIZ] = a.qx(-90)
			var root := Vector3(0, lift + back, 0)
			a._leg(r, 1, 3, 7, 24, 6)
			a._leg(r, -1, 2, 5, 24, 5)
			if kind != 0:
				a._leg(r, -1, 48, 88, 30, 3)          # um joelho dobrado
				r[B.CABECA] = a.qx(16 if kind == 6 else 9)
				for s: int in [1, -1]:
					if kind == 6 or s == 1:
						var hd: Transform3D = a.fk(r, root, B.CABECA)
						a.reach(r, root, s, hd * Vector3(0.035 * s, 0.05, -0.082), hd.basis * Vector3(-0.9 * s, 0.3, 0), hd.basis * Vector3(0, 0, 1), Vector3(s, 0.05, 0.1))
					else:
						a._arm(r, s, 3, 22, 5)
			else:
				r[B.CABECA] = a.qy(24.0 if a._var > 0.5 else -24.0) * a.qx(4)
				var top := 1 if a._var > 0.5 else -1
				a._arm(r, -top, 4, 20, 9)
				var belly: Transform3D = a.fk(r, root, B.COLUNA)
				a.reach(r, root, top, belly * Vector3(-0.02 * top, 0.03, float(vg.get("ventre", 0.08 * H)) + 0.012), belly.basis * Vector3(-0.9 * top, 0.3, 0), belly.basis * Vector3(0, 0, -1), belly.basis * Vector3(top, -0.3, -0.3))
			r[B.PEITO] = a.qx(-1.6 * br)
			a.eyes_shut = 1.0 if p == "dormir" else (0.9 if p == "sol" else 0.1)
			return root
		1, 2:      # de lado, encolhido
			var s := 1 if kind == 1 else -1
			r[B.RAIZ] = a.qx(-90) * a.qy(82.0 * s)
			r[B.COLUNA] = a.qx(9)
			r[B.PEITO] = a.qx(8 + 1.4 * br)
			r[B.CABECA] = a.qx(9) * a.qz(-9.0 * s)
			var snug := lerpf(0.45, 1.45, fposmod(a._var * 7.3, 1.0))      # uns dormem em novelo, outros quase retos
			a._leg(r, -s, 46.0 * snug, 70.0 * snug, 20, 0)              # a de cima fica na frente
			a._leg(r, s, 24.0 * snug, 46.0 * snug, 20, 0)
			r[B.COLUNA] = a.qx(4.0 + 8.0 * (snug - 0.45))
			a._arm(r, -s, 50, -4, 58, 0, 12)
			a._arm(r, s, 82, 4, 112, 0, 0)
			a.eyes_shut = 1.0
			return Vector3(0, lift + minf(float(vg.get("largura", 0.105 * H)), 0.108 * H) + 0.008, 0)
		_:      # de bruços, rosto virado
			r[B.RAIZ] = a.qx(-90) * a.qy(180)
			var root := Vector3(0, lift + float(vg.get("torax", 0.085 * H)) + 0.005, 0)
			r[B.COLUNA] = a.qx(-3)
			r[B.PEITO] = a.qx(-3 - 1.2 * br)
			r[B.PESCOCO] = a.qy(22) * a.qx(-6)
			r[B.CABECA] = a.qy(44) * a.qx(-4)
			a._leg(r, 1, -3, 8, 50, 8)
			a._leg(r, -1, 2, 14, 50, 5)
			for s: int in [1, -1]:
				a._arm(r, s, 12, 128 if s == 1 or p == "sol" else 28, 74 if s == 1 or p == "sol" else 20)
			a.eyes_shut = 1.0 if p == "dormir" else 0.85
			return root
	return Vector3.ZERO


## Abdominal no colchonete: joelhos dobrados, mãos na nuca, o tronco enrola e volta devagar.
static func _crunch(a: Object, r: Array, lift: float, back: float) -> Vector3:
	var u := pow(0.5 - 0.5 * cos(a.t * 2.6), 0.8)
	r[B.RAIZ] = a.qx(-90)
	r[B.COLUNA] = a.qx(27.0 * u)
	r[B.PEITO] = a.qx(20.0 * u)
	r[B.PESCOCO] = a.qx(8.0 * u)
	r[B.CABECA] = a.qx(6.0 + 6.0 * u)
	var root := Vector3(0, lift + back, 0)
	for s: int in [1, -1]:
		a._leg(r, s, 52, 98, 32, 4)
		var hd: Transform3D = a.fk(r, root, B.CABECA)
		a.reach(r, root, s, hd * Vector3(0.062 * s, 0.035, -0.055), hd.basis * Vector3(-0.8 * s, 0.4, -0.2), hd.basis * Vector3(0, 0, 1), Vector3(s, 0.05, 0.1))
	a.jaw_open = 3.0 * u
	a.eyes_shut = 0.35 * u
	return root


## Supino com halteres: costas no banco, pés no chão. Desce contando e sobe com força.
static func _press(a: Object, r: Array, lift: float, back: float) -> Vector3:
	var H: float = a.H
	var c := fposmod(a.t * 0.36, 1.0)
	var u := smoothstep(0.0, 0.34, c) * (1.0 - smoothstep(0.44, 1.0, c))
	r[B.RAIZ] = a.qx(-90)
	r[B.PEITO] = a.qx(-4.0)
	r[B.CABECA] = a.qx(5.0)
	var root := Vector3(0, lift + back, 0)
	var shake: float = 0.004 * sin(a.t * 23.0) * u * clampf(a.pose_t / 20.0, 0.0, 1.0)
	for s: int in [1, -1]:
		a._leg(r, s, -3, 84, 6, 11)
	var ch: Transform3D = a.fk(r, root, B.PEITO)
	for s: int in [1, -1]:
		var at := Vector3(lerpf(0.205, 0.085, u) * s, lerpf(0.015, 0.06, u), lerpf(0.105, 0.375, u) + shake) * H
		a.reach(r, root, s, ch * at, ch.basis * Vector3(-0.1 * s, 0.12, 1.0), ch.basis * Vector3(0, -1, 0.1), ch.basis * Vector3(s, -0.45, -0.7))
		a.items.append(["halter", s])
	_curls(a, 1, 0.92, 0.92)
	a.jaw_open = 1.0 + 4.0 * smoothstep(0.02, 0.2, c) * (1.0 - smoothstep(0.3, 0.45, c))
	a.eyes_shut = 0.3 * u
	return root


## Casal deitado de frente um para o outro, um braço por cima do par. Parados: só a respiração.
static func _lie_together(a: Object, r: Array, lift: float, br: float, vg: Dictionary) -> Vector3:
	var s := 1 if float(a.lie_side) > 0.0 else -1
	r[B.RAIZ] = a.qx(-90) * a.qy(84.0 * s)
	r[B.COLUNA] = a.qx(5)
	r[B.PEITO] = a.qx(4 + 1.2 * br)
	r[B.CABECA] = a.qx(7) * a.qz(-8.0 * s)
	a._leg(r, -s, 20, 34, 20, 0)
	a._leg(r, s, 12, 22, 20, 0)
	a._arm(r, -s, 76, 2, 24, 0, 10)
	a._arm(r, s, 70, 4, 118, 0, 0)
	a.eyes_shut = 1.0
	return Vector3(0, lift + minf(float(vg.get("largura", 0.1)), 0.108 * float(a.H)) + 0.008, 0)


## Na água o ponto da vaga é a lâmina d'água.
static func _water(a: Object, r: Array, p: String) -> Vector3:
	var H: float = a.H
	var t: float = a.t
	var hip := float(a.j.get("hip", 0.9))
	var bob := sin(t * 1.3 + a._var * 5.0)
	if p == "boiar":
		r[B.RAIZ] = a.qx(-86 + 2 * bob) * a.qy(4.0 * sin(t * 0.75 + a._var * TAU))
		r[B.CABECA] = a.qx(-6)
		r[B.PEITO] = a.qx(-5)
		for s: int in [1, -1]:
			a._arm(r, s, 2, 74 + 9 * sin(t * 0.8 + s), 14)
			a._leg(r, s, 6 + 5 * sin(t * 1.1 + s), 14, 34, 13)
		a.eyes_shut = 0.5
		return Vector3(0.048 * sin(t * 0.71), -hip - 0.02 * H + 0.012 * bob, 0.063 * sin(t * 0.53))
	var c: float = t * 0.62 + a._var
	var roll := sin(c * TAU)
	r[B.RAIZ] = a.qx(86) * a.qy(24.0 * roll)
	r[B.COLUNA] = a.qx(-4)
	for s: int in [1, -1]:
		var u := fposmod(c + (0.0 if s == 1 else 0.5), 1.0)
		if u < 0.55:       # puxada por baixo: da frente até a coxa
			var k := u / 0.55
			a._arm(r, s, lerpf(172.0, -8.0, smoothstep(0.0, 1.0, k)), 8, 62.0 * sin(PI * k))
		else:              # volta por cima da água, cotovelo alto
			var k := (u - 0.55) / 0.45
			a._arm(r, s, lerpf(-8.0, 172.0, smoothstep(0.35, 1.0, k)), 8.0 + 84.0 * sin(PI * minf(k * 1.05, 1.0)), 70.0 * sin(PI * k))
		var kick := sin(t * 13.0 + (0.0 if s == 1 else PI))
		a._leg(r, s, 7 * kick, 9 + 9 * maxf(-kick, 0.0), 48)
	var stroke := floori(c * 2.0)
	var side := 1.0 if roll > 0.0 else -1.0
	var breathe := smoothstep(0.36, 0.94, absf(roll)) if posmod(stroke + int(a._var * 3), 3) == 0 else 0.0
	r[B.PESCOCO] = a.qx(-13 - 4 * breathe) * a.qy(side * 18.0 * breathe)
	r[B.CABECA] = a.qx(-10 - 3 * breathe) * a.qy(side * 46.0 * breathe)
	r[B.PEITO] *= a.qy(4.8 * roll)
	a.jaw_open = 8.0 * breathe
	_curls(a, 1, 0.06, 0.06)
	return Vector3(0, -hip - 0.035 * H, 0)
