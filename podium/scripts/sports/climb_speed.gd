class_name ClimbSpeed
extends Duel
## Escalada de velocidade: parede padrão de 15 metros a 5 graus, duas raias com a MESMA via (20 agarras de mão e
## 11 de pé, sempre nos mesmos lugares). A prova é decorar e executar a sequência no ritmo:
## {left} mão esquerda, {right} mão direita, {b} empurra com o pé, {a} salta uma agarra nos três trechos de salto
## e bate na placa. Entrada errada escorrega; três escorregões ou um salto muito fora do tempo derrubam.
## Formato: classificatória (uma subida em cada raia, vale o melhor tempo) e chave de oito em duelos.

const LANE := 1.6
const MAT_H := 0.14                # colchão de saída
const HW := 3.25
const FEET_AT := [6, 11, 16]       # antes destas agarras há um passo alto de pé
const SKIPS := [4, 9, 14]          # agarras que dá para pular com um salto
const TOP_S := 15.0
const RIG_HANG := {"rot": Vector3(-10, 0, 0), "spine": Vector3(12, 0, 0), "al": Vector3(60, 28, 0), "ar": Vector3(55, 30, 0), "el": 70.0, "er": 75.0, "tl": Vector3(62, 12, 0), "tr": Vector3(48, 10, 0), "kl": 75.0, "kr": 60.0}

var wall: ClimbWall
var holds: Array = []              # [{p: Vector2, hand: 0 esquerda / 1 direita}]
var feet: Array[Vector2] = []
var pad_p := Vector2(0.38, TOP_S)
var seq: Array = []                # fichas: {t: "E" / "D" / "P" / "T", h: agarra, skip: pode pular}
var cl: Array = [null, null]       # Climber: eu, rival
var side := -1.0                   # raia do jogador: -1 = A (esquerda), 1 = B (direita)
var st: Array = [{}, {}]           # estado da subida de cada um
var timer := -4.2
var state := "espera"              # espera, luzes, prova, fim
var end_t := 0.0
var qual := true
var qrun := 0
var qt: Array = []                 # por pessoa: melhor tempo da classificatória (99 = sem tempo)
var seed_rows: Array = []
var show_seed := 0.0
var warned := false
var ropes: Array = []
var lamps: Array = []
var clocks: Array = []             # Label3D do cronômetro de cada raia (A, B)
var board := {}
var hang := [0.0, 0.0]             # > 0: pendurado no autoassegurador, descendo; < 0: já no chão
var _bt := 0.0
var _boff := 0.05
var _bdyn := false


func _setup() -> void:
	hype_base = 0.35
	intro_len = 6.0
	Stage.sky(self, "tarde", 20.0)
	wall = ClimbWall.new([[15.6, 5.0]])
	wall.build(self, -HW, HW, Color("#dfe2ea"), Color("#c9ced9"), 1.4, Color("#22262f"))
	Stage.ground(self, "concreto", Vector2(72, 74), Vector3(0, -0.02, 10))
	_route()
	var b := Build.new()
	PropsEscalada.mat(b, Vector3(0, 0, 2.4), 8.4, 4.6, MAT_H)
	# faixa que separa as raias, marcas de altura e moldura lateral da torre
	b.color(Color("#22262f"), 0.7)
	var d0 := wall.at(0, 0.05)
	var d1 := wall.at(0, 15.55)
	b.quad(d0.origin + Vector3(-0.035, 0, 0.004), d1.origin + Vector3(-0.035, 0, 0.004), d1.origin + Vector3(0.035, 0, 0.004), d0.origin + Vector3(0.035, 0, 0.004))
	for m: float in [5.0, 10.0, 15.0]:
		var tm := wall.at(0, m)
		b.box(tm.origin + tm.basis.z * 0.004, Vector3(HW * 2.0, 0.03, 0.004))
		Stage.label(self, "%d m" % int(m), tm.origin + tm.basis.z * 0.02 + Vector3(-HW + 0.45, 0.16, 0), 0.2, Color("#22262f"))
		Stage.label(self, "%d m" % int(m), tm.origin + tm.basis.z * 0.02 + Vector3(HW - 0.45, 0.16, 0), 0.2, Color("#22262f"))
	for sx: float in [-1.0, 1.0]:
		b.color(Color("#2a2f3a"), 0.6)
		b.box(Vector3(sx * (HW + 0.3), 8.1, 0.25), Vector3(0.6, 16.2, 2.2))
		b.color(Hud.CORAL, 0.6)
		b.box(Vector3(sx * (HW + 0.3), 8.1, 1.36), Vector3(0.36, 15.6, 0.02))
	for li in 2:
		var lane := -LANE if li == 0 else LANE
		for q: Dictionary in holds:
			wall.hold(b, lane + q["p"].x, q["p"].y, 4, Color("#d6242c"), (0.5 if int(q["hand"]) == 0 else -0.5), 0.8)
		for q: Vector2 in feet:
			wall.hold(b, lane + q.x, q.y, 5, Color("#d6242c"), 0.0, 1.0)
		var ft := PropsEscalada.finish_pad(b, wall.at(lane + pad_p.x, TOP_S))
		var l := Stage.label(self, "0,00", ft.origin, 0.34, Color("#ffd23a"))
		l.basis = ft.basis
		clocks.append(l)
		var top := wall.at(lane, 15.5).origin + Vector3(0, 0.5, 0.55)
		PropsEscalada.autobelay(b, top)
		PropsEscalada.start_pad(b, Vector3(lane - 0.2, MAT_H, 0.75), Vector3(-6.4, 0, 4.4))
		Stage.label(self, "A" if li == 0 else "B", wall.at(lane - 1.15, 0.75).origin + Vector3(0, 0, 0.03), 0.5, Color("#22262f"))
	add_child(b.node())
	PropsEscalada.frame(self, wall, -HW, HW, 4.6)
	PropsEscalada.canopy(self, wall.at(0, 15.6).origin + Vector3(0, 0.7, 0), HW + 0.6, 2.6, false)
	Stage.label(self, "VELOCIDADE · 15 m", wall.at(0, 15.6).origin + Vector3(0, 0.36, 1.76), 0.42)
	Stage.label(self, "JOGOS MUNDIAIS 2028", Vector3(-HW - 0.3, 8.0, 1.38), 0.26, Color.WHITE, Vector3(0, 0, 90))
	Stage.label(self, "JOGOS MUNDIAIS 2028", Vector3(HW + 0.3, 8.0, 1.38), 0.26, Color.WHITE, Vector3(0, 0, 90))
	lamps = PropsEscalada.start_lights(self, Vector3(0, MAT_H, 1.5))
	# oficiais, juiz de largada, câmeras, fotógrafos e placar físico
	Props.officials(self, Props.xf(Vector3(-6.4, 0, 4.4), 75.0), 3.2, {"txt": "CRONOMETRAGEM", "mon": 2})
	Props.people(self, [Props.facing(Vector3(3.6, 0, 4.4), Vector3(0, 1, 0)), Props.facing(Vector3(-3.3, 0, 5.0), Vector3(0, 1, 0))], false, 31)
	Props.camera_crew(self, Props.facing(Vector3(6.2, 0, 6.8), Vector3(0, 6, 0)))
	Props.camera_crew(self, Props.facing(Vector3(-7.0, 0, 9.4), Vector3(0, 7, 0)), 2.4)
	var pb := Build.new()
	Props.people(self, Props.photo_row(pb, Vector3(-2.6, 0, 8.6), Vector3(2.6, 0, 8.6), 5, Vector3(0, 7, 0)), true, 12)
	PropsEscalada.chalk_bucket(pb, Props.xf(Vector3(-4.6, 0, 2.4)))
	PropsEscalada.chalk_bucket(pb, Props.xf(Vector3(4.7, 0, 2.2), 40.0))
	Props.bench(pb, Props.xf(Vector3(5.6, 0, 3.6), -70.0), 2.6)
	add_child(pb.node())
	board = Props.scoreboard(self, Props.xf(Vector3(6.9, 0, 1.2), -28.0), 3.8, 2.1, 2.2, "VELOCIDADE")
	Stage.stand(self, Vector3(-16, 0, 19), Vector3(16, 0, 19), 18, {})
	Stage.stand(self, Vector3(-10.5, 0, 0), Vector3(-10.5, 0, 14), 14, {})
	Stage.stand(self, Vector3(10.5, 0, 14), Vector3(10.5, 0, 0), 14, {})
	PropsEscalada.plaza(self, 7.6, 14.0, [Vector3(-13.5, 0, 16.8), Vector3(13.5, 0, 16.8)])
	Entorno.cidade(self, Rect2(-36, -27, 72, 74), {"sd": 3, "y": -0.03})
	for i in 2:
		ropes.append(ClimbWall.rope(self, Color("#f4f4f0")))
	_split()
	_swapped()


## A via padrão: as mesmas agarras, nos mesmos lugares, nas duas raias e em todas as subidas.
func _route() -> void:
	var hands := [0, 1, 0, 1, 0, 1, 0, 1, 1, 0, 1, 0, 1, 1, 0, 1, 0, 0, 1, 0]
	for i in 20:
		var s := 1.55 + 0.5 * i if i < 2 else 2.05 + 0.678 * (i - 1)
		var cx := 0.42 * sin(s * 0.45 + 0.4) - 0.05
		holds.append({"p": Vector2(cx + (-0.27 if hands[i] == 0 else 0.27), s), "hand": hands[i]})
	for i in 11:
		var s := 0.55 + 1.27 * i
		var cx := 0.42 * sin(s * 0.45 + 0.4) - 0.05
		feet.append(Vector2(cx + (0.62 if i % 2 else -0.62), s))
	for i in range(2, 20):
		if i in FEET_AT:
			seq.append({"t": "P", "h": i, "skip": false})
		seq.append({"t": "E" if int(holds[i]["hand"]) == 0 else "D", "h": i, "skip": i in SKIPS})
	seq.append({"t": "T", "h": 20, "skip": false})


func _lx(w: int) -> float:
	return side * LANE if w == 0 else -side * LANE


func _swapped() -> void:
	cl[0] = Climber.new(home[0], func(x: float, s: float) -> Transform3D: return wall.at(x + _lx(0), s))
	cl[1] = Climber.new(away[0], func(x: float, s: float) -> Transform3D: return wall.at(x + _lx(1), s))
	for c: Climber in cl:
		c.stiff = 170.0
		c.chao = MAT_H
		for q: Dictionary in holds:
			c.holds.append(q["p"])
		for q: Vector2 in feet:
			c.holds.append(q)
	_ready_pose()


func _ready_pose() -> void:
	hang = [0.0, 0.0]
	for c: Climber in cl:
		c.start(holds[0]["p"], holds[1]["p"])
	_ropes()


func _sexk() -> float:
	return 1.0 if ev["sexo"] == "m" else 1.2


func _rivk() -> float:
	return 0.955 if ev["sexo"] == "m" else 1.2


# ------------------------------------------------------------------ formato

func _play() -> void:
	for i in people.size():
		qt.append(99.0)
	qual = true
	qrun = 0
	hud.say("CLASSIFICATÓRIA", "Uma subida em cada raia. Vale o melhor tempo.", Hud.GOLD, 2.2)
	_start_run()


func _match() -> void:
	side = -1.0
	_start_run()


func _start_run() -> void:
	for w in 2:
		st[w] = {"i": 0, "fin": -1.0, "out": "", "slips": 0, "combo": 0, "ready": 0.1, "span": 0.3, "slip": 0.0, "buf": "", "buf_t": -9.0, "rush": false, "react": -1.0, "boost": 0, "fs": 99.0}
	var L := lv()
	st[1]["ready"] = lerpf(0.30, 0.14, clampf(L, 0, 1)) + rng.randf_range(0.0, 0.06)
	# o rival também pode queimar (raro, e só na chave)
	if not qual and rng.randf() < 0.035:
		st[1]["fs"] = rng.randf_range(-0.5, 0.05)
	timer = -4.2
	state = "luzes"
	end_t = 0.0
	_bt = 0.0
	_boff = 0.06
	for m: MeshInstance3D in lamps:
		PropsEscalada.lamp(m, false)
	_ready_pose()
	_board()


func _press() -> String:
	if Ctl.hit("left") or Ctl.hit("l"):
		return "E"
	if Ctl.hit("right") or Ctl.hit("r"):
		return "D"
	if Ctl.hit("a") or Ctl.hit("up"):
		return "S"
	if Ctl.hit("b") or Ctl.hit("down"):
		return "P"
	return ""


func _tick(dt: float) -> void:
	show_seed = maxf(0.0, show_seed - dt)
	if state == "espera":
		_step_bodies(dt)
		return
	timer += dt
	var pr := _press()
	if state == "luzes":
		for k in 2:
			var at := -2.0 + k
			if timer >= at and timer - dt < at:
				Sfx.play("bipe")
				PropsEscalada.lamp(lamps[k], true)
		if timer >= 0.0:
			state = "prova"
			Sfx.play("bipe_fino")
			PropsEscalada.lamp(lamps[2], true)
			hud.say("JÁ!", "", Hud.GOLD, 0.5)
	if state in ["luzes", "prova"] and timer < 0.1:
		# sensor de largada: sair antes do sinal (ou em menos de um décimo) é saída falsa
		if pr != "" and timer > -1.0 and int(st[0]["i"]) == 0 and str(st[0]["out"]) == "":
			_false_start(0)
		elif timer >= float(st[1]["fs"]) and str(st[1]["out"]) == "":
			_false_start(1)
	if state == "prova":
		_me(pr)
		_foe()
		var all := true
		for w in 2:
			if float(st[w]["fin"]) < 0.0 and str(st[w]["out"]) == "":
				all = false
		if timer > 22.0:
			for w in 2:
				if float(st[w]["fin"]) < 0.0 and str(st[w]["out"]) == "":
					st[w]["out"] = "tempo"
			all = true
		if all:
			end_t += dt
			if end_t > 0.9:
				_run_over()
	for li in 2:
		var w := 0 if (side < 0.0) == (li == 0) else 1
		var f := float(st[w].get("fin", -1.0))
		var o := str(st[w].get("out", ""))
		(clocks[li] as Label3D).text = Sport.num(f, 2) if f > 0.0 else ("QUEDA" if o == "queda" else ("FALSA" if o == "queimou" else Sport.num(clampf(timer, 0.0, 22.0), 2)))
		(clocks[li] as Label3D).modulate = Color("#ff5a4e") if o in ["queda", "queimou"] else (Color("#58e08a") if f > 0.0 else Color("#ffd23a"))
	_step_bodies(dt)


func _step_bodies(dt: float) -> void:
	for w in 2:
		var c: Climber = cl[w]
		var o := str(st[w].get("out", ""))
		var done: bool = not st[w].is_empty() and (float(st[w]["fin"]) > 0.0 and state in ["fim", "espera"] or o in ["queda", "tempo"])
		if hang[w] == 0.0 and done and c.body.y > 1.3:
			# solta a parede e desce pendurado no autoassegurador
			hang[w] = 0.001
			if draw_anim:
				c.a.set_rig(RIG_HANG.merged({"hip": Vector3(0, c.a.hip_h, 0)}), 0.25)
		if hang[w] > 0.0:
			hang[w] += dt
			if draw_anim and _venceu(w) and hang[w] > 0.35:
				# quem bateu primeiro desce socando o ar
				var soco := maxf(0.0, sin(hang[w] * 7.0))
				c.a.set_rig(RIG_HANG.merged({"hip": Vector3(0, c.a.hip_h, 0), "ar": Vector3(lerpf(120.0, 172.0, soco), 16, 0), "er": lerpf(75.0, 8.0, soco), "head": Vector3(-8, 0, 0)}, true), 0.10)
				c.a.grip = [0.9, 1.0]
			var v := 7.0 if hang[w] < 0.22 and o == "queda" else 3.3
			c.body.y = maxf(1.05, c.body.y - dt * v)
			var t := wall.at(c.body.x + _lx(w), c.body.y)
			var sw := sin(hang[w] * 2.6) * 0.12 * exp(-hang[w] * 0.5)
			c.a.transform = Transform3D(Basis(Vector3.UP, PI + sw * 2.0), t.origin + t.basis.z * (0.62 + sw) - Vector3(0, c.a.hip_h - 0.05, 0))
			if c.body.y <= 1.06:
				hang[w] = -1.0
				c.a.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(t.origin.x, MAT_H, 0.8))
				if draw_anim:
					c.a.play("parado", {"blend": 0.3})
					Reage.lance(c.a, 0.95 if _venceu(w) else -0.55)
			continue
		if hang[w] < 0.0:
			continue
		c.step(dt)
		c.place()
	_ropes()
	_cams()


## O corredor w bateu no topo antes do outro (ou o outro caiu, queimou ou estourou o tempo).
func _venceu(w: int) -> bool:
	var f := float(st[w].get("fin", -1.0))
	var g := float(st[1 - w].get("fin", -1.0))
	return f > 0.0 and str(st[w].get("out", "")) == "" and (g < 0.0 or f < g or str(st[1 - w].get("out", "")) != "")


func _false_start(w: int) -> void:
	Sfx.play("apito", 0.8)
	PropsEscalada.lamp(lamps[0], true)
	PropsEscalada.lamp(lamps[1], true)
	PropsEscalada.lamp(lamps[2], false)
	if w == 0 and dif == 0 and not warned:
		# no fácil, a primeira saída falsa é só um aviso
		warned = true
		hud.say("SAÍDA FALSA", "Aviso. Espere o terceiro bipe: a próxima desclassifica.", Hud.CORAL, 2.0)
		state = "espera"
		after(2.2, _start_run)
		return
	st[w]["out"] = "queimou"
	note("saída falsa de %s em %.2f" % ["mim" if w == 0 else "rival", timer])
	hud.pop("SAÍDA FALSA" if w == 0 else "RIVAL QUEIMOU A LARGADA", Hud.CORAL)
	if qual:
		# na classificatória a subida de quem queimou é anulada; a do outro vale (aqui, pela conta)
		var tv := _sim_time(foe)
		if tv < 90.0:
			st[1]["fin"] = tv
		else:
			st[1]["out"] = "tempo"
	timer = maxf(timer, 0.0)
	_run_over()


func _dur(s: Dictionary) -> float:
	var d := (0.30 - 0.011 * minf(int(s["combo"]), 6)) * _sexk()
	if int(s["boost"]) > 0:
		d *= 0.90
	return d * (1.0 - 0.06 * game_plan)


func _me(pr: String) -> void:
	var s: Dictionary = st[0]
	if float(s["fin"]) > 0.0 or str(s["out"]) != "" or int(s["i"]) >= seq.size():
		return
	if float(s["slip"]) > timer:
		return
	if pr != "":
		s["buf"] = pr
		s["buf_t"] = timer
	var early := 0.14 * ease_k() * (1.0 - 0.15 * game_plan)
	if timer < float(s["ready"]):
		if pr != "" and float(s["ready"]) - timer > early and int(s["i"]) > 0:
			s["rush"] = true
		return
	if str(s["buf"]) == "" or timer - float(s["buf_t"]) > 0.32:
		s["buf"] = ""
		return
	var p := str(s["buf"])
	var d := float(s["buf_t"]) - float(s["ready"])      # < 0 adiantado, > 0 atrasado
	s["buf"] = ""
	var i := int(s["i"])
	var tk: Dictionary = seq[i]
	if i == 0 and float(s["react"]) < 0.0:
		s["react"] = timer
		hud.pop("REAÇÃO %s" % Sport.num(timer, 3), Hud.TEAL if timer < 0.22 else Hud.WHITE, Vector2(-1, -1), 0.8)
	var want := "S" if str(tk["t"]) == "T" else str(tk["t"])
	if p == "S" and bool(tk["skip"]):
		# salto: pula esta agarra e pega a de cima. Só vale no tempo certo.
		var win := 0.10 * ease_k() * (1.0 - 0.2 * game_plan) * byd(1.3, 1.0, 0.85)
		if absf(d) <= win and not bool(s["rush"]):
			s["combo"] = int(s["combo"]) + 2
			var du := _dur(s) * 1.12
			_do(0, i + 1, du, true)
			s["i"] = i + 2
			s["span"] = du
			s["ready"] = timer + du
			s["rush"] = false
			hud.pop("SALTO!", Hud.GOLD, Vector2(-1, -1), 0.9)
			cheer(0.55)
			note("salto na agarra %d (erro %.2f)" % [int(tk["h"]), d])
			return
		if absf(d) <= win * 2.2:
			_slip(0, "SALTO CURTO")
			return
		_fall(0, "ERROU O SALTO")
		return
	if p != want:
		note("pedia %s veio %s" % [want, p])
		_slip(0, "ESCORREGOU")
		return
	# ritmo: no tempo soma, afobado zera, atrasado perde embalo
	if i > 0:
		if bool(s["rush"]):
			s["combo"] = 0
		elif d > 0.12 * ease_k() * (1.0 - 0.15 * game_plan):
			s["combo"] = maxi(0, int(s["combo"]) - 2)
		else:
			s["combo"] = int(s["combo"]) + 1
	s["rush"] = false
	var du := _dur(s)
	s["boost"] = maxi(0, int(s["boost"]) - 1)
	if str(tk["t"]) == "P":
		du *= 0.55
		s["boost"] = 2
	_do(0, i, du, false)
	s["i"] = i + 1
	s["span"] = du
	s["ready"] = timer + du


## Executa a ficha k no corpo de quem escala.
func _do(w: int, k: int, dur: float, jump: bool) -> void:
	var c: Climber = cl[w]
	var tk: Dictionary = seq[k]
	match str(tk["t"]):
		"P":
			c.vel += Vector2(0, 2.6)
			Sfx.play("passo", 0.45, 0.8)
		"T":
			c.grab(1, pad_p, dur)
			c.vel += Vector2(0, 2.0)
			after(dur * 0.85, _hit_top.bind(w))
		_:
			var q: Dictionary = holds[int(tk["h"])]
			c.grab(int(q["hand"]), q["p"], dur)
			c.look = (q["p"] as Vector2) + Vector2(0, 0.8)
			if jump:
				c.vel += Vector2(0, 3.2)
			Sfx.play("passo", 0.5, 1.2 if not jump else 0.9)


func _slip(w: int, why: String) -> void:
	var s: Dictionary = st[w]
	s["slips"] = int(s["slips"]) + 1
	s["combo"] = 0
	s["rush"] = false
	s["buf"] = ""
	(cl[w] as Climber).vel += Vector2(0, -2.6)
	if int(s["slips"]) >= 3:
		_fall(w, "TERCEIRO ESCORREGÃO")
		return
	var pen := 0.42 / lerpf(1.0, ease_k(), 0.5) if w == 0 else 0.45
	s["slip"] = timer + pen
	s["ready"] = maxf(float(s["ready"]), timer + pen)
	if w == 0:
		hud.pop("%s  %d/3" % [why, int(s["slips"])], Hud.CORAL)
		Sfx.play("passo", 0.8, 0.7)
		cam.shake = 0.2
		note("escorregão %d (%s)" % [int(s["slips"]), why])


func _fall(w: int, why: String) -> void:
	st[w]["out"] = "queda"
	Sfx.play("vento_passa", 0.6)
	if w == 0:
		hud.pop(why + ": QUEDA", Hud.CORAL)
		Sfx.aww(0.7)
		cam.shake = 0.3
		note("queda: " + why)


func _foe() -> void:
	var s: Dictionary = st[1]
	if float(s["fin"]) > 0.0 or str(s["out"]) != "" or timer < float(s["ready"]) or int(s["i"]) >= seq.size():
		return
	var i := int(s["i"])
	var tk: Dictionary = seq[i]
	var L := lv()
	var per := lerpf(0.40, 0.256, clampf(L, 0, 1.08)) * _rivk() * rng.randf_range(0.93, 1.07) * (1.0 - 0.06 * side_plan(1))
	if rng.randf() < lerpf(0.045, 0.012, clampf(L, 0, 1)) * (1.0 + 0.4 * side_plan(1)):
		_slip(1, "")
		return
	if bool(tk["skip"]) and rng.randf() < lerpf(0.10, 0.80, clampf(L, 0, 1)):
		if rng.randf() < lerpf(0.72, 0.95, clampf(L, 0, 1)):
			_do(1, i + 1, per * 1.12, true)
			s["i"] = i + 2
			s["ready"] = timer + per * 1.12
		elif rng.randf() < 0.25:
			_fall(1, "")
		else:
			_slip(1, "")
		return
	if str(tk["t"]) == "P":
		per *= 0.55
	_do(1, i, per, false)
	s["i"] = i + 1
	s["ready"] = timer + per


func _hit_top(w: int) -> void:
	if float(st[w]["fin"]) > 0.0 or str(st[w]["out"]) != "":
		return
	st[w]["fin"] = maxf(timer, 0.01)
	Sfx.play("sino")
	if w == 0:
		cheer(0.9)
		note("topo em %.2f" % timer)


## Tempo de quem não está em cena (mesma conta do rival em cena: fichas, saltos e escorregões).
func _sim_time(i: int) -> float:
	var L := clampf(power(i) - 0.03, 0.1, 1.08)
	if rng.randf() < lerpf(0.10, 0.03, clampf(L, 0, 1)):
		return 99.0
	var n := 22.0 - 3.0 * 0.45 - (3.0 * lerpf(0.10, 0.80, clampf(L, 0, 1)) * 0.85)
	var tt := lerpf(0.30, 0.14, clampf(L, 0, 1)) + n * lerpf(0.40, 0.256, L) * _rivk() * rng.randf_range(0.97, 1.04) * (1.0 - 0.06 * athlete_plan(i))
	while rng.randf() < lerpf(0.5, 0.2, clampf(L, 0, 1)) * (1.0 + 0.4 * athlete_plan(i)):
		tt += 0.45
	return tt


func _run_over() -> void:
	if state == "fim":
		return
	state = "fim"
	var f0 := float(st[0]["fin"])
	var f1 := float(st[1]["fin"])
	var o0 := str(st[0]["out"])
	var o1 := str(st[1]["out"])
	if qual:
		if f0 > 0.0:
			qt[me] = minf(qt[me], f0)
		for i in people.size():
			if i == me:
				continue
			var tv := _sim_time(i)
			if i == foe:
				tv = f1 if f1 > 0.0 else 99.0
			qt[i] = minf(qt[i], tv)
		var sub := "Tempo %s s" % Sport.num(f0, 2) if f0 > 0.0 else ("Saída falsa: subida anulada" if o0 == "queimou" else "Sem tempo nesta subida")
		hud.say("SUBIDA %d DE 2" % (qrun + 1), sub, Hud.GOLD if f0 > 0.0 else Hud.CORAL, 2.4)
		_board()
		qrun += 1
		if qrun < 2:
			after(3.6, func() -> void:
				side = 1.0
				hud.pop("AGORA NA RAIA B", Hud.WHITE)
				_start_run())
		else:
			after(3.4, _seed)
		return
	# duelo da chave
	var win := false
	var txt := ""
	if o0 == "queimou":
		txt = "Saída falsa: desclassificado"
	elif o1 == "queimou":
		win = true
		txt = "O rival queimou a largada"
	elif f0 > 0.0 and f1 > 0.0:
		win = f0 < f1
		txt = "%s s contra %s s" % [Sport.num(f0, 2), Sport.num(f1, 2)]
	elif f0 > 0.0:
		win = true
		txt = "%s s. O rival %s" % [Sport.num(f0, 2), "caiu" if o1 == "queda" else "não chegou"]
	elif f1 > 0.0:
		txt = "Você %s. Rival: %s s" % ["caiu" if o0 == "queda" else "não chegou", Sport.num(f1, 2)]
	else:
		# os dois sem tempo: passa quem subiu mais; empate, o melhor da classificatória
		var a := int(st[0]["i"])
		var c := int(st[1]["i"])
		win = a > c or a == c and qt[me] <= qt[foe]
		txt = "Os dois sem tempo: passa quem foi mais alto"
	_board()
	over(win, txt)


## Fim da classificatória: ordena os oito e monta a chave (1 x 8, 4 x 5, 2 x 7, 3 x 6).
func _seed() -> void:
	var o: Array = []
	for i in people.size():
		o.append(i)
	o.sort_custom(func(a: int, c: int) -> bool:
		if not is_equal_approx(qt[a], qt[c]):
			return qt[a] < qt[c]
		return float(people[a]["forca"]) > float(people[c]["forca"]))
	seed_rows = []
	if OS.has_environment("RASTRO"):
		print("  tempos da classificatória: ", qt)
	for k in o.size():
		var i: int = o[k]
		seed_rows.append({"p": people[i], "valor": qt[i], "txt": Sport.num(qt[i], 2) if qt[i] < 90.0 else "sem tempo"})
	show_seed = 5.0
	var pos := o.find(me)
	qual = false
	if o.size() >= 8:
		var duel := func(a: int, c: int) -> Array:
			# [vencedor, perdedor] de um duelo que o jogador não vê
			var ta := _sim_time(a)
			var tc := _sim_time(c)
			return [a, c] if ta < tc or ta == tc and qt[a] <= qt[c] else [c, a]
		var mk := mini(pos, 7 - pos)             # meu par: (mk, 7 - mk)
		var halves := [[0, 3], [1, 2]]           # pares que caem na mesma metade da chave
		var mine := 0 if mk in halves[0] else 1
		var ko: int = halves[mine][0] if int(halves[mine][0]) != mk else halves[mine][1]
		var semi: int = duel.call(int(o[ko]), int(o[7 - ko]))[0]
		var k1: int = halves[1 - mine][0]
		var k2: int = halves[1 - mine][1]
		var q1: int = duel.call(int(o[k1]), int(o[7 - k1]))[0]
		var q2: int = duel.call(int(o[k2]), int(o[7 - k2]))[0]
		var fin: Array = duel.call(q1, q2)
		who = {"q": int(o[7 - pos]), "s": semi, "f": int(fin[0]), "b": int(fin[1])}
		stage = "q"
	hud.say("%dº NA CLASSIFICATÓRIA" % (pos + 1), "%s contra %s" % [str(NAMES[stage]).capitalize(), name_of(people[who[stage]])], Hud.GOLD, 3.0)
	note("classificatória: %dº com %.2f" % [pos + 1, qt[me]])
	state = "espera"
	side = -1.0
	if int(who[stage]) == foe:
		after(4.6, func() -> void:
			_ready_pose()
			_open())
		return
	_prepare_round(stage, 4.6)


# ------------------------------------------------------------------ corda, placar, câmera

func _ropes() -> void:
	for w in 2:
		var c: Climber = cl[w]
		var hip: Vector3 = c.world(c.body, 0.18) if hang[w] == 0.0 else c.a.global_transform * Vector3(0, c.a.hip_h + 0.25, 0.1)
		ClimbWall.span(ropes[w], hip, wall.at(_lx(w), 15.5).origin + Vector3(0, 0.26, 0.55))


func _board() -> void:
	if board.is_empty() or st[0].is_empty():
		return
	Props.board_text(board, "titulo", "CLASSIFICATÓRIA %d/2" % mini(qrun + 1, 2) if qual else str(NAMES[stage]), Vector2(0, 0.36), 0.12, Props.GOLD)
	for w in 2:
		var p: Dictionary = P() if w == 0 else foe_p()
		var li := 0 if (side < 0.0) == (w == 0) else 1
		var f := float(st[w]["fin"])
		var o := str(st[w]["out"])
		var y := 0.12 - 0.26 * li
		Props.board_text(board, "r%d" % li, "%s  %s" % ["A" if li == 0 else "B", str(p["pais"])], Vector2(-0.24, y), 0.19, Color.WHITE)
		Props.board_text(board, "t%d" % li, Sport.num(f, 2) if f > 0.0 else ("QUEDA" if o == "queda" else ("FALSA" if o == "queimou" else "-")), Vector2(0.24, y), 0.19, Color("#58e08a") if f > 0.0 else Props.CORAL)
	Props.board_text(board, "q", "MELHOR NA CLASSIF.  %s" % (Sport.num(qt[me], 2) if qt.size() > me and qt[me] < 90.0 else "-"), Vector2(0, -0.38), 0.10, Color("#a9b5d6"))


func _cams() -> void:
	var a: Climber = cl[0]
	var c: Climber = cl[1]
	var y := maxf(1.6, (a.body.y + c.body.y) * 0.5)
	var gap := absf(a.body.y - c.body.y)
	if state in ["luzes", "espera"]:
		cam.to(Vector3(side * 0.2, 2.3, 6.8), Vector3(0, 1.9, 0), 44, 3.0)
	else:
		var m := maxf(a.body.y - 1.6, 1.6)
		cam.to(Vector3(side * LANE * 0.5, m + 0.6, 6.2 + gap * 0.7 + y * 0.09), Vector3(side * LANE * 0.35, lerpf(m, y, 0.35) + 1.9, y * 0.087), 46, 5.0)


func _chase() -> Array:
	return []


func _intro_cam(u: float) -> void:
	cam.to(Vector3(lerpf(9, 2.4, u), lerpf(13.5, 2.2, u), lerpf(15, 8.0, u)), Vector3(0, lerpf(9, 2.4, u), 0), 46, 2.5)


func _hud(h: Hud) -> void:
	if phase == "intro" or st[0].is_empty():
		return
	var f0 := float(st[0]["fin"])
	var f1 := float(st[1]["fin"])
	var o0 := str(st[0]["out"])
	var o1 := str(st[1]["out"])
	var m0 := "%d m" % int(maxf((cl[0] as Climber).h[0].y, (cl[0] as Climber).h[1].y))
	var m1 := "%d m" % int(maxf((cl[1] as Climber).h[0].y, (cl[1] as Climber).h[1].y))
	var sub: String = ("CLASSIFICATÓRIA %d/2 · RAIA %s" % [mini(qrun + 1, 2), "A" if side < 0.0 else "B"]) if qual else str(NAMES[stage])
	h.score(P(), foe_p(), Sport.num(f0, 2) if f0 > 0.0 else ("X" if o0 in ["queda", "queimou"] else m0), Sport.num(f1, 2) if f1 > 0.0 else ("X" if o1 in ["queda", "queimou"] else m1), Sport.num(clampf(timer, 0.0, 22.0), 2), sub)
	if show_seed > 0.0 and not seed_rows.is_empty():
		h.board("CLASSIFICATÓRIA", seed_rows, 48.0, 120.0)
	if phase != "play" or state == "fim" or state == "espera":
		return
	var s: Dictionary = st[0]
	if state == "luzes":
		for i in 3:
			var on := timer > -2.0 + i
			h.draw_circle(Vector2(h.W * 0.5 + (i - 1) * 70, h.H * 0.30), 24, (Hud.CORAL if i < 2 else Hud.TEAL) if on else Color(Hud.NAVY, 0.8))
		h.slab(Rect2(h.W * 0.5 - 290, h.H * 0.30 + 36, 580, 34), Color(Hud.NAVY, 0.9), 10)
		h.text(Vector2(h.W * 0.5, h.H * 0.30 + 53), "Saia no terceiro bipe. Antes dele é saída falsa.", 22, Hud.WHITE, "texto_forte")
	if f0 > 0.0 or o0 != "":
		return
	# sequência: a próxima ficha grande, as seguintes menores; "SALTO" marca onde dá para pular
	var n_show := 6 if dif < 2 else 4
	var x := h.W * 0.5 - 200.0
	var i0 := int(s["i"])
	for k in n_show:
		var i := i0 + k
		if i >= seq.size():
			break
		var tk: Dictionary = seq[i]
		var sz := 70.0 if k == 0 else 42.0
		var bad := float(s["slip"]) > timer and k == 0
		var colr := Hud.CORAL if bad else (Hud.VIOLET if str(tk["t"]) == "P" else Hud.NAVY)
		h.slab(Rect2(x, h.H - 156 - sz * 0.5, sz + 16, sz + 12), Color(colr, 0.92 - 0.1 * k), 10)
		h.glyph(Vector2(x + 8, h.H - 150), Ctl.glyph({"E": "left", "D": "right", "P": "b", "T": "a"}[str(tk["t"])]), sz, k == 0)
		h.text(Vector2(x + sz * 0.5 + 8, h.H - 156 + sz * 0.5 + 26), {"E": "ESQ", "D": "DIR", "P": "PÉ", "T": "PLACA"}[str(tk["t"])], 15 if k > 0 else 19, Hud.WHITE if k == 0 else Hud.DIM, "texto_forte")
		if bool(tk["skip"]):
			h.slab(Rect2(x - 2, h.H - 156 - sz * 0.5 - 30, sz + 20, 26), Hud.GOLD, 8)
			h.text(Vector2(x + sz * 0.5 + 8, h.H - 156 - sz * 0.5 - 17), "SALTO", 15 if k > 0 else 18, Hud.NAVY, "texto_forte")
		x += sz + 28
	# ritmo: a barra enche até a hora da próxima entrada
	if state == "prova" and i0 > 0:
		var span := float(s["span"])
		var tot := span + 0.26
		var v := clampf((timer - (float(s["ready"]) - span)) / tot, 0.0, 1.0)
		h.bar(Rect2(h.W * 0.5 - 200, h.H - 78, 300, 12), v, Hud.GOLD, Vector2((span - 0.14) / tot, (span + 0.12) / tot))
		h.text(Vector2(h.W * 0.5 + 180, h.H - 72), "RITMO x%d" % mini(int(s["combo"]), 6), 22, Hud.TEAL if int(s["combo"]) >= 4 else Hud.WHITE, "texto_forte")
	h.hint("{left} mão esquerda  ·  {right} mão direita  ·  {b} pé  ·  {a} salto e placa", h.H - 40, 22)


func _bot(_dt: float) -> void:
	Ctl.bot_btn = {}
	Ctl.bot_dir = Vector2.ZERO
	if state != "prova" or st[0].is_empty():
		return
	var s: Dictionary = st[0]
	if float(s["fin"]) > 0.0 or str(s["out"]) != "" or float(s["slip"]) > timer or int(s["i"]) >= seq.size():
		return
	var sk := float(P()["forca"])
	if timer < float(s["ready"]) + (_boff if int(s["i"]) > 0 else 0.05 + absf(_boff)) or timer - _bt < 0.10:
		return
	var tk: Dictionary = seq[int(s["i"])]
	var want := "S" if str(tk["t"]) == "T" else str(tk["t"])
	if bool(tk["skip"]) and _bdyn:
		want = "S"
	elif rng.randf() < 0.035 - 0.02 * sk:
		want = ["E", "D", "P"][rng.randi() % 3]
	match want:
		"E": Ctl.bot_dir = Vector2(-1, 0)
		"D": Ctl.bot_dir = Vector2(1, 0)
		"P": Ctl.bot_btn["b"] = true
		_: Ctl.bot_btn["a"] = true
	_bt = timer
	# erro de tempo da próxima entrada; os fortes arriscam mais os saltos
	_boff = clampf(rng.randfn(-0.06, 0.025 + 0.07 * (1.0 - sk)), -0.2, 0.3)
	_bdyn = rng.randf() < 0.25 + 0.5 * sk
