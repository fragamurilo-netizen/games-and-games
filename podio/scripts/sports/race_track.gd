extends Sport
## Corridas rápidas na pista: 100 m, barreiras e revezamento 4x100 m.
## Alternar as teclas no ritmo das passadas dá velocidade; na chegada, projetar o peito.

const H_FIRST := 13.72
const H_GAP := 9.14

var dist := 100.0
var hurdles := 0
var relay := false
var lanes := 8
var rh: Rhythm
var run: Array = []                # estado de cada corredor
var gun := -1.0
var set_t := 0.0
var state := "marcas"              # marcas, prontos, corrida
var vmax := 11.9
var my_q := 0.75
var false_starts := 0
var leg_people: Array = []         # revezamento: 4 atletas por país
var bots_leg: Array = []
var batons: Array = []
var bars: Array = []
var pass_state := 0
var react := 0.0
var fem := false


func _casting() -> Array:
	dist = float(ev["p"]["dist"])
	hurdles = int(ev["p"].get("barreiras", 0))
	relay = bool(ev["p"].get("revezamento", false))
	fem = ev["sexo"] == "f"
	var out: Array = []
	if not relay:
		return super._casting()
	leg_people.clear()
	for p: Dictionary in people:
		var team := Roster.mates(p, 3, "veloz")
		team.push_front(p)
		leg_people.append(team)
	# quatro corredores do jogador e dois corpos por rival (revezam as posições)
	for i in people.size():
		for k in 4:
			out.append([leg_people[i][k], "atletismo"])
	return out


func lane_of(i: int) -> int:
	# o jogador fica na raia 4; os outros completam
	var order := [3, 4, 5, 2, 6, 1, 7, 0]
	return order[(i - me + 8) % 8]


func runner(i: int, leg := -1) -> Athlete:
	if not relay:
		return ath[i]
	return ath[i * 4 + (leg if leg >= 0 else int(run[i]["leg"]))]


func _setup() -> void:
	Venues.athletics(self, str(ev["p"].get("ceu", "dia")))
	vmax = 11.95 if not fem else 10.75
	for i in people.size():
		var L := lane_of(i)
		run.append({"lane": L, "s": 0.0, "v": 0.0, "done": -1.0, "react": rng.randf_range(0.135, 0.19), "leg": 0, "h": 0, "jump": -1.0, "pow": 0.0, "stumble": 0.0, "wait": 0.0})
	_plan_rivals()
	if hurdles > 0:
		_build_hurdles()
	if not relay:
		_blocks()
	for i in people.size():
		if relay:
			for k in 4:
				var a := runner(i, k)
				_place(a, i, k * 100.0 - (0.0 if k == 0 else 12.0))
				a.play("parado")
			var b := Build.new()
			b.color(Color.html(["#ff5a4e", "#ffc83d", "#17c3b2", "#58b6ff", "#ff8ac0", "#ffffff", "#8f6bff", "#9be564"][i]), 0.4)
			b.cyl(Vector3(0, -0.14, 0), Vector3(0, 0.14, 0), 0.019, 10)
			var bn := b.node()
			batons.append(bn)
			runner(i, 0).hold(1, bn)
			runner(i, 0).grip[1] = 1.0
			_marks(runner(i), false)
		else:
			# antes do chamado, cada um espera em pé atrás da linha, do seu jeito
			_place(ath[i], i, -0.45)
			ath[i].play("parado", {"blend": 0.0, "from": rng.randf() * 3.0})
	rh = Rhythm.new(func(i: int) -> Dictionary: return {"b": 1.0 + i, "k": "left" if i % 2 == 0 else "right"}, _judge, 3.0)
	intro_len = 5.0
	hype_base = 0.3


## Desconto da largada escalonada no revezamento: todos correm 400 m na própria raia.
func _pos(i: int, s: float) -> Transform3D:
	var L := int(run[i]["lane"])
	return Venues.track(Venues.track_length(L) * (1.0 if not relay else 1.0) - dist + s, L)


func _place(a: Athlete, i: int, s: float) -> void:
	a.transform = _pos(i, s)


func _blocks() -> void:
	for i in people.size():
		var b := Build.new()
		b.color(Color("#2b3350"), 0.5)
		b.box(Vector3(0, 0.02, -0.45), Vector3(0.09, 0.04, 0.95))
		b.color(Stage.CORAL, 0.6)
		b.box(Vector3(0.12, 0.1, -0.42), Vector3(0.12, 0.17, 0.05), Basis(Vector3.RIGHT, -0.7))
		b.box(Vector3(-0.12, 0.1, -0.74), Vector3(0.12, 0.17, 0.05), Basis(Vector3.RIGHT, -0.7))
		var n := b.node()
		add_child(n)
		n.transform = _pos(i, 0.0)


func _build_hurdles() -> void:
	var hh := 1.067 if not fem else 0.838
	for i in people.size():
		var row: Array = []
		for k in hurdles:
			var b := Build.new()
			b.color(Color("#e8e8ee"), 0.4)
			for s: float in [-1.0, 1.0]:
				b.box(Vector3(s * 0.55, hh * 0.5, 0), Vector3(0.035, hh, 0.035))
				b.box(Vector3(s * 0.55, 0.02, -0.28), Vector3(0.04, 0.04, 0.62))
			for q in 6:
				b.color(Stage.NAVY if q % 2 else Color.WHITE, 0.6)
				b.box(Vector3(-0.5 + q * 0.2, hh - 0.035, 0.01), Vector3(0.2, 0.07, 0.03))
			var n := b.node()
			add_child(n)
			n.transform = _pos(i, H_FIRST + H_GAP * k)
			row.append(n)
		bars.append(row)


## Tempo final sorteado para cada rival e o pico de velocidade que leva a ele.
func _plan_rivals() -> void:
	for i in people.size():
		if i == me:
			continue
		var pw := power(i)
		var best := {100.0: [9.72, 10.62], 110.0: [12.95, 14.1], 400.0: [37.3, 40.2]}
		var bf := {100.0: [10.72, 11.6], 110.0: [12.95, 14.1], 100.5: [12.3, 13.4], 400.0: [41.8, 44.6]}
		var r: Array = (bf if fem else best).get(dist, best[100.0])
		if fem and hurdles > 0:
			r = [12.35, 13.4]
		var tt := lerpf(r[1], r[0], clampf((pw - 0.35) / 0.65, 0, 1.05)) + rng.randfn(0.0, 0.07)
		run[i]["alvo"] = tt - float(run[i]["react"])
		run[i]["tau"] = rng.randf_range(1.15, 1.45)
		run[i]["fade"] = rng.randf_range(0.0, 0.006)
		# acha o pico por busca
		var lo := 6.0
		var hi := 14.0
		for _k in 22:
			var m := (lo + hi) * 0.5
			if _time_with(m, run[i]) > float(run[i]["alvo"]):
				lo = m
			else:
				hi = m
		run[i]["pk"] = hi


func _curve(pk: float, r: Dictionary, tt: float, s: float) -> float:
	var v := pk * (1.0 - exp(-tt / float(r["tau"])))
	if not relay:
		v *= 1.0 - float(r["fade"]) * maxf(0.0, tt - 6.0) * 2.0
	else:
		var d := fposmod(s, 100.0)
		if s > 90.0 and d < 12.0:
			v *= 0.94
	return v


func _time_with(pk: float, r: Dictionary) -> float:
	var s := 0.0
	var tt := 0.0
	while s < dist and tt < 80.0:
		s += _curve(pk, r, tt, s) * 0.02
		tt += 0.02
	return tt


func _marks(a: Athlete, ready: bool) -> void:
	var h := a.hip_h / 0.95
	if relay and a != runner(run_index(a), 0):
		return
	if not ready:
		a.set_rig({"hip": Vector3(0, 0.56 * h, -0.34), "rot": Vector3(62, 0, 0), "spine": Vector3(20, 0, 0), "head": Vector3(-20, 0, 0),
			"hl": Vector3(0.24, 0.06, 0.12), "hr": Vector3(-0.24, 0.06, 0.12), "hlp": Vector3(0.5, 0, -1), "hrp": Vector3(-0.5, 0, -1), "hlf": Vector3(0.9, -0.4, 0.3), "hrf": Vector3(-0.9, -0.4, 0.3), "hln": Vector3(0, -0.6, -1), "hrn": Vector3(0, -0.6, -1),
			"fl": Vector3(0.12, 0.17, -0.5), "fr": Vector3(-0.12, 0.17, -0.82), "flf": Vector3(0, -0.8, 0.6), "frf": Vector3(0, -0.8, 0.6)}, 0.4)
	else:
		a.set_rig({"hip": Vector3(0, 0.88 * h, -0.2), "rot": Vector3(92, 0, 0), "spine": Vector3(14, 0, 0), "head": Vector3(-10, 0, 0),
			"hl": Vector3(0.24, 0.06, 0.12), "hr": Vector3(-0.24, 0.06, 0.12), "hlp": Vector3(0.5, 0, -1), "hrp": Vector3(-0.5, 0, -1), "hlf": Vector3(0.9, -0.4, 0.3), "hrf": Vector3(-0.9, -0.4, 0.3), "hln": Vector3(0, -0.6, -1), "hrn": Vector3(0, -0.6, -1),
			"fl": Vector3(0.12, 0.17, -0.5), "fr": Vector3(-0.12, 0.17, -0.82), "flf": Vector3(0, -0.8, 0.6), "frf": Vector3(0, -0.8, 0.6)}, 0.35)


func run_index(a: Athlete) -> int:
	return ath.find(a) / (4 if relay else 1)


func _intro_cam(u: float) -> void:
	var c := _pos(me, 0.0)
	var f := c.basis.z
	var r := c.basis.x
	cam.to(c.origin + f * lerpf(9.0, 5.0, u) + r * lerpf(-7, 6, u) + Vector3(0, lerpf(2.6, 1.3, u), 0), c.origin + Vector3(0, 0.7, 0), 38, 3.0)


func _play() -> void:
	state = "prontos"
	set_t = rng.randf_range(1.5, 2.6)
	Sfx.crowd(0.1)
	if relay:
		hud.say("PRONTOS", "Espere o tiro", Hud.WHITE, 1.3)
		for i in people.size():
			_marks(runner(i), true)
		return
	# às suas marcas: desce para o bloco; depois, prontos
	set_t += 1.3
	hud.say("ÀS SUAS MARCAS", "", Hud.WHITE, 1.1)
	for i in people.size():
		_place(ath[i], i, 0.0)
		ath[i].hip_offset = Vector3(0, 0, -0.45)
		_marks(ath[i], false)
	after(1.3, func() -> void:
		hud.say("PRONTOS", "Espere o tiro", Hud.WHITE, 1.3)
		for i in people.size():
			_marks(runner(i), true))


func _tick(dt: float) -> void:
	if state == "prontos":
		hype = 0.02
		set_t -= dt
		for a in ath:
			a.hip_offset = a.hip_offset.move_toward(Vector3.ZERO, dt * 0.9)
		if Ctl.hit("a") and set_t > 0.0:
			false_starts += 1
			Sfx.play("tiro")
			hud.say("LARGADA QUEIMADA", "Mais uma e sua largada sai atrasada" if false_starts == 1 else "Largada atrasada por punição", Hud.CORAL, 1.8)
			set_t = rng.randf_range(2.6, 3.6)
			return
		if set_t <= 0.0:
			state = "corrida"
			gun = 0.0
			Sfx.play("tiro")
			hud.say("JÁ!", "", Hud.GOLD, 0.6)
			hype = 0.7
		_cams(dt)
		return
	gun += dt
	hype_base = 0.45 + 0.4 * clampf(float(run[me]["s"]) / dist, 0, 1)
	for i in people.size():
		if i == me:
			_me(dt)
		else:
			_rival(i, dt)
		_animate(i, dt)
	_cams(dt)
	var all := true
	for r: Dictionary in run:
		if float(r["done"]) < 0.0:
			all = false
	if (all or gun > float(run[me]["done"]) + 3.0) and float(run[me]["done"]) > 0.0:
		_end()


func _me(dt: float) -> void:
	var r: Dictionary = run[me]
	if float(r["done"]) > 0.0:
		r["v"] = maxf(1.5 if float(r["s"]) < dist + 19.0 else 0.0, float(r["v"]) - dt * 3.2)
		r["s"] += float(r["v"]) * dt
		return
	if float(r["pow"]) == 0.0:
		# reação ao tiro
		if Ctl.hit("a") or gun > 0.9:
			react = gun + (0.25 if false_starts > 1 else 0.0)
			r["pow"] = 1.0
			var g := "REAÇÃO %s s" % Sport.num(react, 3)
			hud.pop(g, Hud.TEAL if react < 0.2 else (Hud.GOLD if react < 0.32 else Hud.CORAL))
			r["v"] = 1.5 if react < 0.2 else 0.8
			rh.pos = 0.0
			Sfx.play("passo")
		return
	r["stumble"] = maxf(0.0, float(r["stumble"]) - dt)
	var q := my_q
	var tired := clampf((float(r["s"]) if not relay else fposmod(float(r["s"]), 100.0)) / 100.0 - 0.62, 0, 1) * (1.0 - q) * 0.25
	var top := vmax * (0.62 + 0.41 * q) * (0.97 + 0.045 * float(P()["forca"])) * (1.0 - tired) * byd(1.03, 1.0, 0.985)
	if hurdles > 0:
		top *= 0.8
	elif relay:
		top *= 0.925
	if float(r["stumble"]) > 0.0:
		top *= 0.72
	var acc := 1.0 / (1.28 - 0.12 * q)
	r["v"] = lerpf(float(r["v"]), top, 1.0 - exp(-acc * dt)) if float(r["v"]) < top else move_toward(float(r["v"]), top, dt * 4.0)
	r["s"] += float(r["v"]) * dt
	var a := runner(me)
	rh.freq = clampf(float(r["v"]) / (Clips.stride("corrida") * a.hip_h * 0.5), 2.3, 4.7)
	rh.step(dt)
	if hurdles > 0:
		_my_hurdles(r, dt)
	if relay:
		_my_relay(r)
	var left := dist - float(r["s"])
	if left < 4.0 and left > 0.0 and Ctl.hit("a") and hurdles == 0 and not r.has("dip"):
		var g := 1.0 - absf(left - 1.1) / 3.0
		r["dip"] = 0.05 * clampf(g, 0.0, 1.0)
		hud.pop("PEITO!", Hud.GOLD if g > 0.6 else Hud.WHITE)
	if float(r["s"]) >= dist:
		var over := (float(r["s"]) - dist) / maxf(float(r["v"]), 1.0)
		r["done"] = gun - over - float(r.get("dip", 0.0))
		_crossed(me)


func _judge(_n: Dictionary, q: float, g: String) -> void:
	my_q = lerpf(my_q, q, 0.13 if q > 0.0 else 0.09)
	Sfx.play("passo", 0.5, 0.95 if _n["k"] == "left" else 1.05)
	if g == "ruim" or g == "perdeu":
		my_q = maxf(0.2, my_q - 0.02)
	# o corpo se acerta um pouco ao toque do jogador
	if q > 0.0:
		rh.pos += clampf(rh.last_err * rh.freq, -0.3, 0.3) * -0.22


func _my_hurdles(r: Dictionary, _dt: float) -> void:
	var k := int(r["h"])
	if k >= hurdles:
		return
	var hs := H_FIRST + H_GAP * k
	var gap := hs - float(r["s"])
	if float(r["jump"]) < 0.0 and Ctl.hit("a") and gap < 5.5:
		r["jump"] = 0.0
		r["jgap"] = gap
		var e := absf(gap - 2.15)
		if e < 0.45:
			hud.pop("PASSAGEM PERFEITA", Hud.TEAL)
			my_q = minf(1.0, my_q + 0.05)
			r["v"] += 0.12
			Sfx.play("ok", 0.6)
		elif e < 1.1:
			hud.pop("BOA", Hud.GOLD)
		else:
			hud.pop("LONGE DEMAIS" if gap > 2.15 else "PERTO DEMAIS", Hud.CORAL)
			r["v"] *= 0.93
	if gap <= 0.0:
		r["h"] = k + 1
		if float(r["jump"]) < 0.0 or absf(float(r.get("jgap", 0.0)) - 2.15) > 1.45:
			_knock(me, k)
			r["v"] *= 0.8
			r["stumble"] = 0.45
			my_q *= 0.86
			cam.shake = 0.5
			hud.pop("DERRUBOU", Hud.CORAL)


func _knock(i: int, k: int) -> void:
	Sfx.play("barra")
	var n: Node3D = bars[i][k]
	var tw := create_tween()
	tw.tween_property(n, "rotation:x", 1.45, 0.3).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


func _my_relay(r: Dictionary) -> void:
	var leg := int(r["leg"])
	if leg >= 3:
		return
	var z := (leg + 1) * 100.0 + 2.0    # ponto ideal da troca
	var gap := z - float(r["s"])
	var nxt := runner(me, leg + 1)
	if gap < 14.0 and not nxt.has_meta("foi"):
		nxt.set_meta("foi", true)
		nxt.run_at(6.0)
	if gap < 14.0:
		var u := 1.0 - gap / 14.0
		_place(nxt, me, float(r["s"]) + 1.3 + (1.0 - u) * 9.0 * (1.0 - u))
		nxt.run_at(float(r["v"]))
	if gap < 9.0 and (Ctl.hit("a") or gap < -7.0):
		var e := absf(gap)
		if e < 1.3:
			hud.pop("TROCA PERFEITA", Hud.TEAL)
			r["v"] *= 1.02
			Sfx.play("perfeito", 0.7)
		elif e < 3.6:
			hud.pop("BOA TROCA", Hud.GOLD)
			r["v"] *= 0.94
			Sfx.play("ok", 0.7)
		else:
			hud.pop("TROCA RUIM", Hud.CORAL)
			r["v"] *= 0.78
			Sfx.play("erro", 0.7)
		_hand_over(me, leg)


func _hand_over(i: int, leg: int) -> void:
	var old := runner(i, leg)
	var nw := runner(i, leg + 1)
	batons[i].get_parent().remove_child(batons[i])
	nw.hold(1, batons[i])
	nw.grip[1] = 1.0
	old.grip[1] = 0.3
	run[i]["leg"] = leg + 1
	old.set_meta("solta", float(run[i]["v"]))
	old.set_meta("s", float(run[i]["s"]))


func _rival(i: int, dt: float) -> void:
	var r: Dictionary = run[i]
	if float(r["done"]) > 0.0:
		# passa da linha desacelerando, anda um pouco e para: aí cada um reage ao que fez
		var stop := dist + 16.0 + 2.2 * float((i * 5) % 7)
		r["v"] = maxf(1.5 if float(r["s"]) < stop else 0.0, float(r["v"]) - dt * 3.0)
		r["s"] += float(r["v"]) * dt
		return
	var tt := gun - float(r["react"])
	if tt < 0.0:
		return
	r["v"] = _curve(float(r["pk"]), r, tt, float(r["s"]))
	r["s"] += float(r["v"]) * dt
	if hurdles > 0 and int(r["h"]) < hurdles:
		var gap := H_FIRST + H_GAP * int(r["h"]) - float(r["s"])
		if gap < 2.2 and float(r["jump"]) < 0.0:
			r["jump"] = 0.0
		if gap < 0.0:
			r["h"] += 1
			if rng.randf() < 0.05:
				_knock(i, int(r["h"]) - 1)
	if relay and int(r["leg"]) < 3:
		var gap := (int(r["leg"]) + 1) * 100.0 + 2.0 - float(r["s"])
		if gap < 14.0:
			var u := 1.0 - gap / 14.0
			var nxt := runner(i, int(r["leg"]) + 1)
			_place(nxt, i, float(r["s"]) + 1.3 + (1.0 - u) * 9.0 * (1.0 - u))
			nxt.run_at(float(r["v"]))
		if gap <= 0.0:
			_hand_over(i, int(r["leg"]))
	if float(r["s"]) >= dist:
		r["done"] = gun - (float(r["s"]) - dist) / maxf(float(r["v"]), 1.0)
		_crossed(i)


func _crossed(i: int) -> void:
	var pos := 0
	for r: Dictionary in run:
		if float(r["done"]) > 0.0:
			pos += 1
	run[i]["place"] = pos
	var a := runner(i)
	var n := people.size()
	var eff := clampf(0.4 + dist / 1000.0, 0.4, 0.9)
	after(0.35 + 0.1 * float(i % 3), func() -> void: a.celebrate(pos, n, eff))
	if pos == 1:
		cheer(1.0)
		slow = 0.45
		after(0.9, func() -> void: slow = 1.0)
	if i == me:
		var better := 1
		for r: Dictionary in run:
			if float(r["done"]) > 0.0 and float(r["done"]) < float(run[me]["done"]):
				better += 1
		hud.say("%dº LUGAR" % better, Sport.fmt_time(run[me]["done"]) + " s", Hud.GOLD if better <= 3 else Hud.WHITE, 2.4)
		Sfx.play("bipe_fino", 0.5)


func _animate(i: int, dt: float) -> void:
	var r: Dictionary = run[i]
	if relay:
		for k in int(r["leg"]):
			var o := runner(i, k)
			if o.has_meta("solta"):
				var v := maxf(0.0, float(o.get_meta("solta")) - dt * 4.0)
				o.set_meta("solta", v)
				o.set_meta("s", float(o.get_meta("s")) + v * dt)
				_place(o, i, float(o.get_meta("s")))
				o.run_at(v)
	if not Sport.draw_anim and i != me:
		return
	var a := runner(i)
	if gun < float(r["react"]) and i != me:
		return
	if i == me and float(r["pow"]) == 0.0:
		return
	_place(a, i, float(r["s"]))
	var v := float(r["v"])
	if float(r["jump"]) >= 0.0:
		r["jump"] += dt
		if a.clip != "barreira":
			a.play("barreira", {"blend": 0.08, "speed": Clips.length("barreira") / 0.62, "loop": false})
		if float(r["jump"]) > 0.6:
			r["jump"] = -1.0
			a.play("corrida", {"blend": 0.12})
		return
	a.run_at(v)
	if i == me and a.clip == "corrida" and float(r["done"]) < 0.0:
		a.speed = 0.0
		a.clip_t = fposmod(rh.pos * 0.5 + 0.18, 1.0) * Clips.length("corrida")
	# inclinação da saída
	var lean := 34.0 * (1.0 - smoothstep(0.0, 32.0, float(r["s"])))
	a.layers[1] = Vector3(lean * 0.35 + (16.0 if r.has("dip") and float(r["done"]) < 0.0 else 0.0), 0, 0)
	a.hip_turn = Quaternion(Vector3.RIGHT, deg_to_rad(lean * 0.65))


func _cams(_dt: float) -> void:
	var r: Dictionary = run[me]
	var c := _pos(me, float(r["s"]))
	var f := c.basis.z
	var side := c.basis.x                # esquerda do corredor (para dentro do campo)
	var s := float(r["s"])
	if state == "prontos":
		cam.to(c.origin + f * 5.2 - side * 3.4 + Vector3(0, 1.5, 0), c.origin + Vector3(0, 0.6, 0) + side * 0.8, 40, 2.5)
		return
	if float(r["done"]) > 0.0:
		# de frente, com lente longa, recuando junto com quem chegou (do lado do campo, que está sempre livre)
		cam.tripod = false
		cam.to(_pos(me, s + 6.5).origin + side * 1.0 + Vector3(0, 1.75, 0), c.origin + Vector3(0, 1.15, 0), 34, 4.0)
		return
	var u := smoothstep(0.0, 14.0, s)
	if TvCam.mode != 0:
		# nas outras vistas, a câmera de jogo vai atrás do corredor, mostrando o que vem pela frente
		if relay:
			cam.to(c.origin - f * 6.5 - side * 2.6 + Vector3(0, 3.6, 0), c.origin + f * 7.0 + Vector3(0, 0.8, 0), 52, 6.0)
			return
		if hurdles > 0:
			cam.to(c.origin - f * 5.4 - side * 2.4 + Vector3(0, 2.7, 0), c.origin + f * 5.0 + Vector3(0, 0.9, 0), 50, 7.0)
			return
	if relay:
		# a volta inteira é vista de dentro do campo, com a arquibancada ao fundo: nas curvas, o lado de fora é parede
		cam.to(c.origin + f * 5.6 + side * 7.4 + Vector3(0, 2.7, 0), c.origin + f * 1.2 + Vector3(0, 0.95, 0) - side * 0.6, 42, 6.0)
		return
	cam.to(c.origin + f * lerpf(5.0, 6.4, u) - side * lerpf(4.0, 7.6, u) + Vector3(0, lerpf(1.5, 2.9, u), 0), c.origin + f * lerpf(0.0, 1.6, u) + Vector3(0, 0.95, 0) + side * 0.8, 42, 6.0)


func _order() -> Array:
	var rows: Array = []
	for i in people.size():
		var r: Dictionary = run[i]
		var dn := float(r["done"]) > 0.0
		rows.append({"p": people[i], "valor": float(r["done"]) if dn else 1000.0 - float(r["s"]), "txt": Sport.fmt_time(r["done"]) if dn else "", "i": i})
	return Sport.rank(rows, true)


func _end() -> void:
	for i in people.size():
		if float(run[i]["done"]) < 0.0:
			var left := dist - float(run[i]["s"])
			run[i]["done"] = gun + maxf(0.02, left / maxf(6.0, float(run[i]["v"])))
	finish(_order(), 3.2)


func _after(dt: float) -> void:
	for i in people.size():
		var r: Dictionary = run[i]
		r["v"] = maxf(0.0, float(r["v"]) - dt * 3.0)
		r["s"] += float(r["v"]) * dt
		_place(runner(i), i, float(r["s"]))
		runner(i).run_at(float(r["v"]))
	_cams(dt)
	super._after(dt)


func _hud(h: Hud) -> void:
	if phase == "intro":
		return
	h.clock(Sport.fmt_time(maxf(0.0, minf(gun, float(run[me]["done"]) if float(run[me]["done"]) > 0.0 else gun)), 2), str(ev["prova"]))
	if state == "corrida":
		h.board(str(ev["prova"]), _order())
		var s := clampf(float(run[me]["s"]) / dist, 0, 1)
		if float(run[me]["done"]) < 0.0:
			if float(run[me]["pow"]) == 0.0:
				h.hint("{a} LARGAR!", -1, 44)
			else:
				rh.draw(h)
				var next_h := H_FIRST + H_GAP * int(run[me]["h"]) - float(run[me]["s"])
				if hurdles > 0 and int(run[me]["h"]) < hurdles:
					_jump_mark(h, next_h, 2.15)
					h.hint("Alterne {left} {right} no ritmo e {a} para saltar a barreira", h.H - 50, 24)
				elif relay and int(run[me]["leg"]) < 3 and (int(run[me]["leg"]) + 1) * 100.0 + 2.0 - float(run[me]["s"]) < 16.0:
					_jump_mark(h, (int(run[me]["leg"]) + 1) * 100.0 + 2.0 - float(run[me]["s"]), 0.0, "PASSE O BASTÃO")
				else:
					h.hint("Alterne {left} {right} no ritmo das passadas" + ("  ·  {a} projeta o peito na chegada" if not relay else "  ·  {a} passa o bastão"), h.H - 50, 24)
		h.bar(Rect2(h.W - 348, 168, 300, 10), s, Hud.CORAL)
	elif state == "prontos":
		h.hint("Espere o tiro e aperte {a}", -1, 34)


func _jump_mark(h: Hud, gap: float, ideal: float, label := "SALTE") -> void:
	h.ring(1.0 - (gap - ideal) / 9.0, absf(gap - ideal) < (0.55 if ideal > 0 else 1.3), "a", label)


func _bot(_dt: float) -> void:
	if state != "corrida" or float(run[me]["done"]) > 0.0:
		Ctl.bot_btn = {}
		Ctl.bot_dir = Vector2.ZERO
		return
	var r: Dictionary = run[me]
	if float(r["pow"]) == 0.0:
		Ctl.bot_btn["a"] = gun > 0.17
		return
	rh.bot(0.8, rng)
	if hurdles > 0 and int(r["h"]) < hurdles:
		Ctl.bot_btn["a"] = H_FIRST + H_GAP * int(r["h"]) - float(r["s"]) < 2.3 and float(r["jump"]) < 0.0
	elif relay and int(r["leg"]) < 3:
		Ctl.bot_btn["a"] = (int(r["leg"]) + 1) * 100.0 + 2.0 - float(r["s"]) < 0.3
	else:
		Ctl.bot_btn["a"] = dist - float(r["s"]) < 1.2
