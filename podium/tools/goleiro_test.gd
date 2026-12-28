extends Node
## Mede o goleiro contra chutes de verdade: joga dezenas de finalizações de cada distância e canto e conta defesas, sem tela.
## A taxa real de defesa no alvo em alto nível fica perto de 70% no todo: quase tudo de longe, um terço de dentro da pequena área.
## bash tools/run.sh goleiro_test [--ev=fut_m] [--n=60]
var n := 0
var ruim := 0


func _ready() -> void:
	var a := {"ev": "fut_m", "n": "60"}
	for x in OS.get_cmdline_user_args():
		if "=" in x:
			a[x.trim_prefix("--").get_slice("=", 0)] = x.get_slice("=", 1)
	Sport.draw_anim = false
	Cast.stub = true
	seed(3)
	var ev := Roster.event(str(a["ev"]))
	var hud := Hud.new()
	var s := TeamSport.new()
	add_child(s)
	add_child(hud)
	hud.sport = s
	hud.set_process(false)
	s.setup(ev, Roster.make(ev, "BRA", 3), hud, 80)
	Cast.wait(Cast.start(s.specs()))
	s.build()
	Ctl.clear()
	Ctl.bot_on = true
	while s.st != "jogo" and s.t < 60.0:
		Ctl.poll()
		s.step(1.0 / 60.0)
	var k := s.HL / 52.5
	var soma := 0.0
	var peso := 0.0
	for c: Array in [[6.5, 0.0, 0.10, 0.46], [11.0, 0.35, 0.40, 0.80], [17.0, -0.4, 0.62, 0.92], [24.0, 0.3, 0.72, 0.98]]:
		var r := _serie(s, float(c[0]) * (1.0 if k > 0.9 else 0.62), float(c[1]), int(a["n"]))
		var taxa := float(r.x) / maxf(r.y, 1.0)
		print("%4.1f m · %2d no gol, %2d defesas (%.0f%%), %2d para fora ou na trave" % [c[0], r.y, r.x, taxa * 100.0, int(a["n"]) - r.y])
		_ve(taxa >= float(c[2]) and taxa <= float(c[3]), "defesas de %.0f m em %.0f%%, esperado de %.0f a %.0f" % [c[0], taxa * 100.0, float(c[2]) * 100.0, float(c[3]) * 100.0])
		soma += r.x
		peso += r.y
	_ve(soma / peso > 0.42 and soma / peso < 0.80, "defesas no total %.0f%%" % (100.0 * soma / peso))
	print("Goleiro · %.0f%% de defesa, %d verificações, %d falhas" % [100.0 * soma / peso, n, ruim])
	get_tree().quit(int(ruim > 0))


func _ve(ok: bool, o: String) -> void:
	n += 1
	if not ok:
		ruim += 1
		print("FALHA ", o)


## Devolve (defesas, chutes no alvo).
func _serie(s: TeamSport, d: float, lado: float, vezes: int) -> Vector2:
	var out := Vector2.ZERO
	for i in vezes:
		var at := i % 2
		var def := 1 - at
		var g := s.goal_of(at)
		s.st = "jogo"
		s.pend = {}
		s.kick = {}
		s.fixo = 0.0
		s.shot = {}
		s.own = null
		s.rcv = null
		s.imp = {}
		s.pts = [0, 0]
		s.stats["defesas"] = [0, 0]
		s.stats["chutes"] = [0, 0]
		for o: Mover in s.all:
			o.release()
			o.y = 0.0
			o.v = Vector3.ZERO
			o.data["stun"] = 0.0
			o.data.erase("cut")
			o.data.erase("fora")
			o.p = Vector3(s.HW - 1.0, 0, 0.6 * (int(o.data["i"]) - 5) + (2.0 if int(o.data["s"]) == 0 else -2.0))
			o.go(o.p)
		var m: Mover = s.M[at][s.M[at].size() - 1]
		var gk: Mover = s.M[def][0]
		var ang := lado * (1.0 if i % 4 < 2 else -1.0)
		m.p = g + Vector3(sin(ang), 0, -signf(g.z) * cos(ang)) * d
		m.yaw = atan2(g.x - m.p.x, g.z - m.p.z)
		gk.p = g + (m.p - g).normalized() * 1.2
		gk.p.z = clampf(gk.p.z, -s.HL + 0.4, s.HL - 0.4)
		s.bp = m.p + (g - m.p).normalized() * 0.5 + Vector3.UP * float(s.C["R"])
		s.bv = Vector3.ZERO
		s.bspin = Vector3.ZERO
		s.last = null
		s.gain(m)
		s.ctl = s.M[0][3]
		# o goleiro tem meio segundo para se colocar antes da batida
		for f in 30:
			s._keepers(1.0 / 60.0)
			gk.step(1.0 / 60.0, false)
		s._shoot(m, s._corner(at), s.rng.randf_range(0.2, 0.75))
		var fim := 0
		for f in 260:
			s.t += 1.0 / 60.0
			if not s.pend.is_empty():
				s.pend["t"] = float(s.pend["t"]) - 1.0 / 60.0
				if float(s.pend["t"]) <= 0.0:
					var cb: Callable = s.pend["f"]
					s.pend = {}
					cb.call()
				continue
			if s.own == null and s.st == "jogo":
				s._free_ball(1.0 / 60.0)
			gk.step(1.0 / 60.0, false)
			if s.pts[at] > 0:
				fim = 1
				break
			if s.stats["defesas"][def] > 0:
				fim = 2
				break
			if s.st != "jogo":
				break
		if fim == 1:
			out.y += 1.0
		elif fim == 2:
			out += Vector2.ONE
	return out
