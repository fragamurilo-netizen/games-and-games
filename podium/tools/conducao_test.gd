extends Node
## Condução no futebol, no futsal e na areia, com o atleta guiado como por uma pessoa: reta, viradas de 45, 90, 135 e 180 graus,
## freada e volta em círculo. Mede quanto o corpo demora a virar, a que distância a bola anda, se ela muda de rumo sem pé perto,
## se entra no corpo e quantas vezes escapa.
## bash tools/run.sh conducao_test [--ev=fut_m,futsal_m] [--sd=1] [--ver]
const DT := 1.0 / 60.0
const ROTA := [["reta", 0.0, 2.2, true], ["45", 45.0, 1.4, false], ["90", 135.0, 1.6, false], ["135", 0.0, 1.7, false], ["180", 180.0, 1.8, false],
	["reta", 180.0, 1.2, true], ["90 correndo", 90.0, 1.7, true], ["180 correndo", -90.0, 2.0, true], ["para", INF, 1.0, false], ["volta", 1e6, 4.0, false]]
var n := 0
var ruim := 0


func _ve(ok: bool, o: String) -> void:
	n += 1
	if not ok:
		ruim += 1
		print("FALHA ", o)


func _ready() -> void:
	var a := {}
	for q in OS.get_cmdline_user_args():
		a[q.trim_prefix("--").get_slice("=", 0)] = q.get_slice("=", 1) if "=" in q else "1"
	Save.dry = true
	Cast.stub = true
	Sport.draw_anim = true
	for id: String in str(a.get("ev", "fut_m,futsal_m,areia_m")).split(","):
		_prova(id, a)
	print("Condução · %d verificações, %d falhas" % [n, ruim])
	get_tree().quit(int(ruim > 0))


func _prova(id: String, a: Dictionary) -> void:
	seed(int(a.get("sd", 1)))
	var ev := Roster.event(id)
	var s: TeamSport = (load("res://scripts/sports/%s.gd" % ev["script"]) as Script).new()
	var hud := Hud.new()
	add_child(s)
	add_child(hud)
	hud.sport = s
	hud.set_process(false)
	s.setup(ev, Roster.make(ev, "BRA", 42), hud, 119)
	Cast.wait(Cast.start(s.specs()))
	s.build()
	Ctl.clear()
	Ctl.bot_on = false
	s.phase = "play"
	s.live = true
	s._match()
	var t := {"dist": [] as Array[float], "fantasma": 0, "corpo": 0, "quadros": 0, "perdeu": 0, "vira": {}, "salto": 0.0}
	for vez in 4:
		_rota(s, vez, t, a.has("ver"))
	(t["dist"] as Array).sort()
	var d: Array = t["dist"]
	var minutos: float = t["quadros"] * DT / 60.0
	print("== %s   bola a %.2f m do corpo (95%% até %.2f)   muda de rumo sem pé: %.0f por minuto   dentro do corpo: %.1f%%   escapou %d vezes" % [id, d[d.size() / 2], d[int(d.size() * 0.95)], t["fantasma"] / minutos, 100.0 * t["corpo"] / t["quadros"], t["perdeu"]])
	_ve(t["perdeu"] <= 1, id + ": a bola escapa de quem conduz")
	_ve(t["fantasma"] / minutos < 15.0, id + ": a bola muda de rumo longe do pé")
	_ve(100.0 * t["corpo"] / t["quadros"] < 0.5, id + ": a bola entra no corpo")
	for k: String in t["vira"]:
		var l: Array = t["vira"][k]
		var soma := 0.0
		for x: Array in l:
			soma += x[0]
		var abre := 0.0
		for x: Array in l:
			abre = maxf(abre, x[1])
		_ve(soma / l.size() < 1.0, "%s: demora a virar em %s" % [id, k])
		_ve(abre < 1.15, "%s: a bola abre demais em %s" % [id, k])
		print("   %-13s vira em %.2f s   bola abre até %.2f m" % [k, soma / l.size(), abre])
	s.free()
	hud.free()


func _rota(s: TeamSport, vez: int, t: Dictionary, ver: bool) -> void:
	var m: Mover = s.M[0][(3 + vez) if s.M[0].size() > 7 else 1 + vez % 4]
	s._kickoff(0)
	s.st = "jogo"
	s.fixo = 0.0
	s.shot = {}
	s.pend = {}
	s.lock = 0.0
	var i := 0
	for q: Mover in s.all:
		q.release()
		q.data["stun"] = 0.0
		if q != m:
			q.p = Vector3(-s.HW + 1.0 + i * 0.9, 0, s.HL - 1.0)
			q.v = Vector3.ZERO
			q.go(q.p)
			i += 1
	m.p = Vector3(0, 0, s.HL * 0.20)
	m.yaw = PI
	m.v = Vector3.ZERO
	s.bp = m.p + Vector3(0, float(s.C["R"]), -0.4)
	s.bv = Vector3.ZERO
	s.last = m
	s.gain(m)
	s.ctl = m
	s.stam = 1.0
	var gira := 1.0 if vez % 2 == 0 else -1.0
	var bv0 := Vector3.ZERO
	var b0 := s.bp
	for e: Array in ROTA:
		var dur: float = e[2]
		var feito := -1.0
		var abre := 0.0
		var alvo := Vector3.ZERO
		for f in roundi(dur / DT):
			var ang: float = e[1]
			if ang >= 1e6 and ang < INF:
				ang = f * DT * 120.0
			alvo = Vector3.ZERO if ang == INF else Vector3(sin(deg_to_rad(ang * gira)), 0, -cos(deg_to_rad(ang * gira)))
			Ctl.dir = _alavanca(s, alvo)
			Ctl.pes = Vector2.ZERO
			s.t += DT
			s.own_t += DT
			if s.own == m:
				s._user(DT)
				s._step_cut(DT)
				if e[3] and alvo != Vector3.ZERO:
					m.top = float(s.C["sprint"]) * 0.93
			else:
				t["perdeu"] += 1
				s.bp = m.p + m.v.normalized() * 0.4 + Vector3.UP * float(s.C["R"])
				s.bv = Vector3.ZERO
				s.gain(m)
				b0 = s.bp
			m.data["cool"] = maxf(0.0, float(m.data["cool"]) - DT)
			s._step_one(m, DT)
			s._place_ball(DT)
			m.a.tick(DT)
			if absf(m.p.x) > s.HW * 0.8 or absf(m.p.z) > s.HL * 0.8:
				var volta := -m.p * 0.7
				volta.y = 0.0
				m.p += volta
				s.bp += volta
				b0 += volta
				m.a.position = m.p
			t["quadros"] += 1
			var bv := (s.bp - b0) / DT
			b0 = s.bp
			var pd := 9.0
			for o in [Athlete.Bn.PE_E, Athlete.Bn.PE_D, Athlete.Bn.DEDOS_PE_E, Athlete.Bn.DEDOS_PE_D]:
				pd = minf(pd, m.a.bone_pos(o).distance_to(s.bp) - float(s.C["R"]))
			var muda := (bv - bv0).slide(Vector3.UP).length()
			if f > 1 and muda > 0.9 and pd > 0.20:
				t["fantasma"] += 1
				if ver:
					print("     %s %.2f s: bola muda %.1f m/s com o pé a %.2f m, corpo a %.1f m/s" % [e[0], f * DT, muda, pd, m.v.length()])
			bv0 = bv
			var db := m.dist(s.bp)
			if db < 0.14:
				t["corpo"] += 1
			t["dist"].append(db)
			abre = maxf(abre, db)
			if feito < 0.0 and alvo != Vector3.ZERO and m.v.length() > 2.6 and m.v.normalized().dot(alvo) > 0.94:
				feito = f * DT
		if e[0] in ["reta", "volta", "para"]:
			continue
		if not t["vira"].has(e[0]):
			t["vira"][e[0]] = []
		t["vira"][e[0]].append([feito if feito >= 0.0 else dur, abre])


## A posição da alavanca que, com a câmera de agora, manda correr para d.
func _alavanca(s: TeamSport, d: Vector3) -> Vector2:
	if d.length() < 0.1:
		return Vector2.ZERO
	var b := Vector2.ZERO
	var nota := -2.0
	for i in 72:
		var v := Vector2.from_angle(TAU * i / 72.0)
		var q := s.cam.field_dir(v)
		var k := q.normalized().dot(d)
		if k > nota:
			nota = k
			b = v
	return b
