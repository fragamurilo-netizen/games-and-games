extends RefCounted
## Corpo de quem usa as coisas da casa: cozinhar em etapas (mexe, prova, pica, tempera), fuçar a geladeira, conferir a
## despensa, servir café, jogar sinuca, escolher roupa e tomar ar na varanda. Mesmo contrato de avatar_acts.gd.

const B = preload("res://scripts/actors/human_builder.gd")
const Acts = preload("res://scripts/reality/view/avatar_acts.gd")
const POSES := ["cozinhar", "petiscar", "prateleira", "cafe", "cabide", "sinuca", "respirar"]
## etapas da panela, em ordem; cada pessoa começa num ponto diferente
const ETAPAS := ["mexer", "provar", "mexer", "picar", "temperar", "picar"]
const ETAPA_S := 9.0


static func compute(a: Object, r: Array, p: String) -> Vector3:
	var P: Script = a.Poses
	var G: Dictionary = P.G
	var H: float = a.H
	var v: float = a._var
	var t: float = a.t
	var pt: float = a.pose_t
	var hand: int = int(a.style.get("mao", -1))
	var root := Acts.stand(a, r)
	match p:
		"cozinhar":
			if a.drink == "lanche":
				P.Actions.slice(a, r, root, hand)
			else:
				_cook(a, r, root, hand, t, v, P)
		"petiscar":
			var find := Acts.hold(clampf(pt / 4.2, 0.0, 1.0), 0.16, 0.78) if pt < 4.2 else 0.0
			var u := fposmod((pt - 4.2) / (3.0 + v), 1.0) if pt > 4.2 else 0.0
			var up := Acts.hold(clampf((u - 0.12) / 0.5, 0.0, 1.0), 0.45, 0.62)
			# primeiro procura, dobrado, com uma mão na porta; depois come em pé do pote
			r[B.COLUNA] *= a.qx(17.0 * find) * a.qy(6.0 * sin(t * 0.9) * find)
			r[B.PEITO] *= a.qx(7.0 * find)
			r[B.CABECA] *= a.qx(10.0 * find + 7.0 * (1.0 - find) * (1.0 - up)) * a.qy(11.0 * sin(t * 1.4) * find)
			P.put(a, r, root, -hand, G["junta"], 1.0 - find, Vector3(0.05, 0.10 * H, 0.05))
			P.put(a, r, root, hand, G["solta"])
			a.reach(r, root, -hand, Vector3(-0.30 * hand, 0.76 * H, 0.34), Vector3(0, 0.9, 0.35), Vector3(hand, 0, 0.3), Vector3(-hand, -0.7, -0.2), find, false)
			a.reach(r, root, hand, Vector3(0.10 * hand + 0.07 * sin(t * 1.1), 0.62 * H + 0.05 * sin(t * 0.7), 0.44), Vector3(-0.1 * hand, 0.0, 1), Vector3(-0.6 * hand, -0.6, 0), Vector3(hand, -0.8, -0.3), find, false)
			if pt > 4.0:
				var on := Acts.seg(pt, 4.0, 4.6)
				var pot := Vector3(-0.055 * hand, 0.685 * H, 0.215)
				a.reach(r, root, -hand, pot + Vector3(-0.03 * hand, -0.035, 0.0), Vector3(0.75 * hand, 0.15, 0.55), Vector3(0.1 * hand, 1, 0), Vector3(-hand, -0.8, -0.2), on, false)
				a.items.append(["pote", Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * maxf(0.02, on)), pot)])
				var m: Vector3 = a.mouth_at(r, root)
				var at := (pot + Vector3(0.012 * hand, 0.05, 0.0)).lerp(m + Vector3(0.012 * hand, -0.006, 0.022), up)
				a.reach(r, root, hand, at, Vector3(-0.55 * hand, -0.65, 0.3).lerp(Vector3(-0.55 * hand, 0.35, -0.75), up), Vector3(-0.5 * hand, -0.4, -0.7), Vector3(hand, -0.75, 0.1), on, false)
				if u > 0.12 and u < 0.46:
					a.items.append(["comida", Transform3D(Basis.IDENTITY, at)])
				a.jaw_open = 6.0 * Acts.hold(clampf((u - 0.26) / 0.16, 0.0, 1.0), 0.4, 0.7) + (1.6 * maxf(0.0, sin(t * 8.6)) if u > 0.45 and u < 0.95 else 0.0)
				Acts.curls(a, 0.62 if hand == 1 else 0.42, 0.62 if hand == -1 else 0.42)
		"prateleira":
			var n := int(floor(pt / 8.5 + v * 3.0))
			var u := fposmod(pt / 8.5 + v * 3.0, 1.0)
			var high: bool = n % 2 == 0
			var up := Acts.hold(clampf(u / 0.42, 0.0, 1.0), 0.42, 0.72)
			var read := Acts.hold(clampf((u - 0.30) / 0.42, 0.0, 1.0), 0.22, 0.80)
			var back := Acts.hold(clampf((u - 0.66) / 0.34, 0.0, 1.0), 0.35, 0.68)
			var shelf := Vector3(0.15 * hand, (1.02 if high else 0.44) * H, 0.44)
			var away := Vector3(0.05 * hand, 0.72 * H, 0.48)
			var see := Vector3(0.02 * hand, 0.735 * H, 0.25)
			var bend := 0.0 if high else up
			r[B.COLUNA] *= a.qx(-5.0 * up if high else 26.0 * bend) * a.qy(-6.0 * up * hand)
			r[B.PEITO] *= a.qx(10.0 * bend)
			r[B.CABECA] *= a.qx((-20.0 if high else 6.0) * up + 17.0 * read) * a.qz(3.0 * sin(t * 0.8) * read)
			if high:                        # na ponta do pé para alcançar
				root.y += 0.030 * up
				a.foot(r, root, hand, 0.062 * H * hand, 0.03, 0.0, 20.0 * up)
				a.foot(r, root, -hand, -0.062 * H * hand, -0.02, 0.0, 16.0 * up)
			var rest := Vector3(0.15 * hand, 0.50 * H, 0.09)
			var at := rest.lerp(shelf, up).lerp(see, read).lerp(away, back)
			var free := clampf(maxf(up, maxf(read, back)) * 1.4, 0.0, 1.0)
			P.put(a, r, root, hand, G["solta"], 1.0 - free)
			a.reach(r, root, hand, at, Vector3(-0.15 * hand, 0.45 * up, 1).lerp(Vector3(-0.8 * hand, 0.25, 0.5), read), Vector3(-hand, 0, 0.1).lerp(Vector3(-0.3 * hand, 0, -1), read), Vector3(hand, -0.8, -0.2), free, false)
			P.put(a, r, root, -hand, G["quadril"] if n % 3 != 1 else G["queixo"], 1.0 - 0.6 * bend)
			var c := lerpf(0.2, 0.62, Acts.seg(u, 0.20, 0.25) * (1.0 - Acts.seg(u, 0.86, 0.92)))
			Acts.curls(a, c if hand == 1 else a.curl.x, c if hand == -1 else a.curl.y)
			if u > 0.20 and u < 0.88:
				a.items.append(["conserva%d" % (n % 3), Transform3D(Basis(Vector3.UP, 0.6 * sin(t * 0.8) * read), at + Vector3(-0.030 * hand, 0.012, 0.018))])
		"cafe":
			var pour := Acts.hold(clampf(pt / 6.0, 0.0, 1.0), 0.16, 0.84) if pt < 6.0 else 0.0
			var u := fposmod((pt - 6.0) / (6.5 + 3.0 * v), 1.0) if pt > 6.0 else 0.0
			var sip := Acts.hold(clampf((u - 0.22) / 0.36, 0.0, 1.0), 0.30, 0.66)
			r[B.COLUNA] *= a.qx(7.0 * pour)
			var m0: Vector3 = a.mouth_at(r, root)
			r[B.CABECA] *= a.qx(18.0 * pour - 9.0 * sip)
			var mug := Vector3(-0.075 * hand, 0.98, 0.33).lerp(Vector3(-0.07 * hand, 0.665 * H, 0.22), Acts.seg(pt, 5.0, 6.2))
			mug = mug.lerp(m0 + Vector3(0.0, -0.045, 0.047), sip)
			var tip := -0.9 * sip
			a.items.append(["caneca", Transform3D(Basis(Vector3.RIGHT, tip) * Basis(Vector3.UP, PI if hand == 1 else 0.0), mug)])
			a.reach(r, root, -hand, mug + Vector3(-0.047 * hand, 0.0, 0.0), Vector3(0.45 * hand, 0.1, 0.9), Vector3(hand, 0, -0.1), Vector3(-hand, -0.75, 0.0), 1.0, false)
			P.put(a, r, root, hand, G["quadril"] if v < 0.5 else G["barriga"], 1.0 - pour)
			if pour > 0.02:
				var jar := Vector3(0.10 * hand, 1.115, 0.33)
				var lean := 1.15 * Acts.hold(clampf((pt - 1.0) / 4.0, 0.0, 1.0), 0.2, 0.8)
				a.reach(r, root, hand, jar + Vector3(0.045 * hand, 0, -0.01), Vector3(-0.2 * hand, 0.1, 1), Vector3(-hand, 0, 0), Vector3(hand, -0.7, -0.1), pour, false)
				if pt > 0.9 and pt < 5.2:
					a.items.append(["garrafa_cafe", Transform3D(Basis(Vector3.BACK, lean * hand), jar)])
			Acts.curls(a, 0.66, 0.66)
		"cabide":
			var u := fposmod(pt / 5.2 + v, 1.0)
			var n := int(floor(pt / 5.2 + v))
			var drag := smoothstep(0.18, 0.52, u)
			var on := Acts.hold(u, 0.16, 0.80)
			var look := Acts.hold(clampf((u - 0.5) / 0.5, 0.0, 1.0), 0.2, 0.85)
			var y := 0.93 * H
			var x := lerpf(-0.12, 0.20, drag) * hand
			r[B.PEITO] *= a.qy(9.0 * (drag - 0.5) * hand)
			r[B.CABECA] *= a.qx(5.0 + 8.0 * look) * a.qz((5.0 if n % 2 == 0 else -5.0) * look) * a.qy(8.0 * (drag - 0.4) * hand)
			P.put(a, r, root, hand, G["solta"])
			a.reach(r, root, hand, Vector3(x, y, 0.42), Vector3(-0.2 * hand, 0.35, 1), Vector3(-hand, -0.1, 0), Vector3(hand, -0.8, -0.1), on, false)
			# a outra mão sente o pano, ou vai ao queixo quando nada agrada
			if n % 3 == 2:
				P.put(a, r, root, -hand, G["queixo"], look)
			else:
				P.put(a, r, root, -hand, G["solta"], 1.0 - look)
				a.reach(r, root, -hand, Vector3(-0.02 * hand, 0.70 * H + 0.05 * sin(t * 1.7), 0.40), Vector3(0.35 * hand, -0.5, 0.8), Vector3(0.4 * hand, 0, -1), Vector3(-hand, -0.8, -0.2), look, false)
			Acts.curls(a, 0.55 if hand == 1 else 0.25, 0.55 if hand == -1 else 0.25)
		"sinuca":
			_pool(a, r, root, hand, pt, v, P)
		"respirar":
			var bank := [["costas", "costas"], ["quadril", "solta"], ["ombro_opp", "ombro_opp"], ["solta", "solta"], ["quadril", "quadril"]]
			P.cycle(a, r, root, bank, 13.0 + 4.0 * v)
			var deep := pow(0.5 + 0.5 * sin(t * 0.75), 2.0) * Acts.seg(sin(t * 0.11 + v * 6.0), -0.2, 0.3)
			r[B.PEITO] *= a.qx(-6.5 * deep)
			r[B.CABECA] *= a.qx(-7.0 - 6.0 * deep) * a.qy(17.0 * sin(t * 0.21 + v * 5.0))
			a.eyes_shut = maxf(a.eyes_shut, 0.85 * Acts.seg(deep, 0.55, 0.9))
	return root


## Etapa do preparo neste instante e quanto dela já passou (0..1).
static func cook_step(t: float, v: float) -> Array:
	var clock := t / ETAPA_S + v * ETAPAS.size()
	return [ETAPAS[posmod(int(floor(clock)), ETAPAS.size())], fposmod(clock, 1.0)]


static func _cook(a: Object, r: Array, root: Vector3, hand: int, t: float, v: float, P: Script) -> void:
	var now := cook_step(t, v)
	var k: String = now[0]
	var u: float = now[1]
	var e := Acts.hold(u, 0.09, 0.91)
	var chop := e if k == "picar" else 0.0
	var pan := Vector3(-0.07 * hand, 0.955, 0.43)
	var board := Vector3(0.20 * hand, 0.945, 0.39)
	a.items.append(["frigideira", Transform3D(Basis(Vector3.UP, deg_to_rad(62.0 * hand)), pan)])
	a.items.append(["tabua", Transform3D(Basis(Vector3.UP, 0.12 * hand), board)])
	r[B.COLUNA] *= a.qx(6.0 + 3.0 * chop) * a.qy((7.0 * chop - 3.0 * (e if chop == 0.0 else 0.0)) * hand)
	# mãos descansam na beira da bancada entre uma etapa e outra
	for s: int in [1, -1]:
		a.reach(r, root, s, Vector3(0.17 * s, 0.965, 0.30), Vector3(-0.15 * s, -0.1, 1), Vector3(0, -1, 0), Vector3(s, -0.8, -0.4), 1.0, false)
	Acts.curls(a, 0.3, 0.3)
	match k:
		"mexer", "provar":
			var c := t * 3.4
			var tip := pan + Vector3(0.055 * cos(c), 0.03, 0.05 * sin(c))
			var grip := tip + Vector3(0.07 * hand, 0.19, -0.13)
			var taste := 0.0
			if k == "provar":
				taste = Acts.hold(clampf((u - 0.22) / 0.52, 0.0, 1.0), 0.20, 0.74)
				a._head(r, lerpf(20.0, 3.0, taste))
				var m: Vector3 = a.mouth_at(r, root)
				var sup := Vector3(0.45 * hand, -0.28, 0.85).normalized()        # a colher entra pela frente, de lado
				tip = tip.lerp(m + Vector3(0.004 * hand, -0.004, 0.022), taste)
				grip = grip.lerp(tip + sup * 0.20, taste)
				a.jaw_open = 5.0 * Acts.hold(clampf((u - 0.40) / 0.14, 0.0, 1.0), 0.4, 0.6)
				# gostou ou faltou sal: aprova com a cabeça ou torce o nariz
				var after := Acts.hold(clampf((u - 0.66) / 0.22, 0.0, 1.0), 0.3, 0.7)
				r[B.CABECA] *= a.qx(7.0 * after * sin(t * 6.0)) if v > 0.35 else a.qz(9.0 * after)
			else:
				a._head(r, 20)
			a.reach(r, root, hand, grip, Vector3(-0.55 * hand, -0.45, 0.75).lerp(Vector3(-0.75 * hand, 0.45, -0.35), taste), Vector3(-hand, 0.2, 0.2), Vector3(hand, -0.8, -0.4), e)
			a.items.append(["espatula" if k == "mexer" else "colher_pau", P._stick(grip, tip) if e > 0.3 else P._stick(pan + Vector3(0.12 * hand, 0.10, -0.05), pan + Vector3(0.02 * hand, 0.03, 0.02))])
			a.reach(r, root, -hand, pan + Vector3(-0.21 * hand, 0.035, -0.11), Vector3(0.8 * hand, -0.1, 0.6), Vector3(0, -1, 0), Vector3(-hand, -0.8, -0.4), e)
			P._curls(a, hand, 0.8, 0.8)
		"picar":
			a._head(r, 24)
			r[B.CABECA] *= a.qy(9.0 * hand)
			# a ponta da faca fica na tábua e o cabo sobe e desce; de tempo em tempo ela junta o que picou
			var go := 1.0 if fposmod(t, 4.6) < 3.6 else 0.0
			var beat := absf(sin(t * 8.4)) * go
			var along := 0.035 * sin(t * 1.4)
			var tip := board + Vector3(-0.055 * hand + along, 0.016 + 0.004 * beat, 0.085)
			var grip := board + Vector3(0.045 * hand + along, 0.030 + 0.046 * beat, -0.115)
			a.reach(r, root, hand, grip, Vector3(-0.45 * hand, -0.15, 0.85), Vector3(-hand, -0.35, 0.1), Vector3(hand, -0.7, -0.4), e)
			a.reach(r, root, -hand, board + Vector3(-0.095 * hand + along, 0.045, 0.015), Vector3(0.75 * hand, -0.55, 0.35), Vector3(0.1 * hand, -0.9, -0.3), Vector3(-hand, -0.8, -0.3), e)
			if e > 0.25:
				a.items.append(["faca", P._stick(grip, tip)])
			P._curls(a, hand, 0.85, 0.52)
		"temperar":
			a._head(r, 21)
			var rub := Vector3(0.012 * sin(t * 13.0), 0.008 * sin(t * 9.0), 0.0)
			var at := pan + Vector3(0.03 * sin(t * 1.9), 0.27, -0.02) + rub
			a.reach(r, root, hand, at, Vector3(-0.45 * hand, -0.75, 0.5), Vector3(-0.3 * hand, -0.4, -0.9), Vector3(hand, -0.5, -0.2), e, false)
			a.reach(r, root, -hand, pan + Vector3(-0.21 * hand, 0.035, -0.11), Vector3(0.8 * hand, -0.1, 0.6), Vector3(0, -1, 0), Vector3(-hand, -0.8, -0.4), e)
			P._curls(a, hand, 0.45, 0.8)


static func _pool(a: Object, r: Array, root: Vector3, hand: int, pt: float, v: float, P: Script) -> void:
	var G: Dictionary = P.G
	var H: float = a.H
	var u := fposmod(pt / 14.0 + v, 1.0)
	var down := Acts.hold(clampf(u / 0.58, 0.0, 1.0), 0.20, 0.86)
	var hit := clampf((u - 0.40) / 0.035, 0.0, 1.0)
	# em pé: taco no chão, olha a mesa e escolhe a próxima
	r[B.COLUNA] *= a.qx(36.0 * down) * a.qy(10.0 * down * hand)
	r[B.PEITO] *= a.qx(24.0 * down)
	r[B.CABECA] *= a.qx(-44.0 * down + 9.0 * (1.0 - down)) * a.qy((1.0 - down) * 16.0 * sin(pt * 0.8 + v * 4.0))
	if down > 0.01:
		a.foot(r, root, -hand, -0.075 * H * hand, 0.17 * down, 0.0, 0.0, 4.0)
		a.foot(r, root, hand, 0.075 * H * hand, -0.15 * down, 0.0, 14.0 * down, 24.0)
	var saw := 0.055 * sin(pt * 3.6) * (1.0 - hit) * Acts.seg(u, 0.12, 0.20) + 0.16 * hit
	var bridge := Vector3(-0.035 * hand, 0.875, 0.66)
	var line := Vector3(-0.16 * hand, -0.03, 1.0).normalized()
	var butt := bridge - line * (0.66 - saw)
	var held := Vector3(0.185 * hand, 0.70 * H, 0.17)
	var grip := held.lerp(butt, down)
	a.reach(r, root, hand, grip, Vector3(-0.35 * hand, 0.35, 0.85).lerp(Vector3(-0.1 * hand, -0.9, 0.3), down), Vector3(-hand, 0, 0.1), Vector3(hand, -0.6, -0.4).lerp(Vector3(hand * 0.5, 0.9, -0.8), down), 1.0, false)
	P.put(a, r, root, -hand, G["quadril"] if v < 0.6 else G["solta"], 1.0 - down)
	a.reach(r, root, -hand, bridge - Vector3(0, 0.022, 0.0), Vector3(0.15 * hand, -0.12, 1), Vector3(0, -1, 0.1), Vector3(-hand, -0.4, -0.2), down, false)
	# o taco vai de vertical, com a ponta para cima, até apontado para a bola
	var dir := Vector3(0.03 * hand, 1.0, 0.05).normalized().slerp(line, down).normalized()
	a.items.append(["taco", P._stick(grip - dir * lerpf(0.80 * H / 1.2, 0.30, down), grip + dir)])
	Acts.curls(a, 0.82 if hand == 1 else lerpf(0.3, 0.12, down), 0.82 if hand == -1 else lerpf(0.3, 0.12, down))
