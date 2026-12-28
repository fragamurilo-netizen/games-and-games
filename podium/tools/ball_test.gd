extends Node
## Colisões e regras independentes da renderização. bash tools/run.sh ball_test

const Keeper := preload("res://scripts/sports/keeper.gd")
const Racket := preload("res://scripts/sports/racket.gd")
const DT := 1.0 / 60.0

var bad := 0
var checks := 0


func _ready() -> void:
	_keeper()
	_physical_carry()
	_live_ball()
	_reach()
	_distribution()
	_goal()
	_high_pass()
	_hoop()
	_jump_pass()
	_scorebook()
	_racket()
	_volley()
	_cloth()
	print("Física da bola · %d verificações · %d falhas" % [checks, bad])
	get_tree().quit(1 if bad > 0 else 0)


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		print("FALHA ", label)
		bad += 1


func _keeper() -> void:
	var goal := Vector3(0, 0, -42)
	var p := Vector3(5, 0, -36)
	var base := Keeper.position(goal, p, 3.66, false)
	var rush := Keeper.position(goal, p, 3.66, true)
	_check(base.x > 0.0 and base.x < 3.66 and rush.distance_to(p) < base.distance_to(p), "saída fecha o ângulo")
	var central := Keeper.aim(0.0, 1.0, 0.42, 0.8, 0.0, Vector2.ZERO, 2)
	var plan := {"origin": goal, "look": Vector3.BACK, "aim": central}
	var a := goal + Vector3(0, 1.0, 0.42)
	var b := a - Vector3.BACK * 0.60
	_check(Keeper.contact(a, b, plan, 0.42).is_equal_approx(goal + Vector3.UP), "chute forte cruza o goleiro entre dois quadros")
	_check(not Keeper.contact(b, a, plan, 0.42).is_finite(), "sem nova defesa na volta")
	var shift := Vector3(1.9, 0.3, 0)
	plan.aim = Keeper.aim(1.9, 1.3, 0.14, 0.95, 0.0, Vector2.ZERO, 2)
	_check(not Keeper.contact(a + shift, b + shift, plan, 0.14).is_finite(), "chute à queima-roupa")
	for guess in [-1, 0, 1, 2]:
		plan.aim = Keeper.aim(1.9, 1.3, 0.55, 0.95, 0.0, Vector2.ZERO, guess)
		_check(Keeper.contact(a + shift, b + shift, plan, 0.55).is_finite() == (guess > 0), "lado do mergulho %d" % guess)
	for s: float in [-1, 1]:
		var out := Keeper.parry(Vector3(0, 0, -26), s, 1.0, 0.78)
		_check(out.x * s > 0.0 and out.length() < 26.0, "espalmada para a lateral")
		for y: float in [0.18, 1.0, 2.25]:
			var keys := Plays.dive(s * 0.15, y)
			var fly: Dictionary = keys[2][1]
			_check(absf(fly.hl.y - y) < 0.04 and fly.fl.y >= 0.08, "altura da defesa central")
			_check((fly.hip.y < 0.55 if y < 0.3 else fly.hip.y > 0.62), "flexão para a defesa")


	var dive := {"origin":Vector3.ZERO, "look":Vector3.BACK, "aim":Vector3(1.9,1.45,0.14),
			"pose":Plays.dive(1.9,1.45), "moving":true, "started":0.1, "rate":1.0, "scale":1.0}
	var crossbar := Vector3(1.9,1.45,0.5)
	_check(not Keeper.contact(crossbar, crossbar+Vector3.FORWARD, dive, 0.13, DT).is_finite(), "sem defesa antes do salto")
	var low := Vector3(0,0.11,0.5)
	_check(not Keeper.contact(low, low+Vector3.FORWARD, dive, 0.08, DT).is_finite(), "bola entre as pernas antes de fechar a base")
	var body := Vector3(0,0.98,0.5)
	_check(Keeper.contact(body, body+Vector3.FORWARD, dive, 0.08, DT).is_finite() and not dive.glove, "bloqueio pelo corpo não é encaixe")
	_check(Keeper.contact(crossbar, crossbar+Vector3.FORWARD, dive, 0.45+DT*0.5, DT).is_finite() and dive.glove, "luva chega pela pose no instante do cruzamento")


func _goal() -> void:
	var t := TeamSport.new()
	for kind: String in TeamSport.CFG:
		t.kind = kind
		t._rules()
		t.HL = t.C.HL
		for s: float in [-1, 1]:
			for side: float in [-0.90, 0, 0.90]:
				for h: float in [0.18, 0.86]:
					t.bp = Vector3(t.C.gw * side, t.C.gh * h, t.HL * s)
					t.bv = Vector3(side * 7.0, h * 2.5, s * 29.0)
					var far := 0.0
					var wide := 0.0
					for k in 75:
						var q := [t.bp, t.bv]
						t._advance_ball(q, DT)
						t.bp = q[0]
						t.bv = q[1]
						t._in_net()
						far = maxf(far, absf(t.bp.z) - t.HL)
						wide = maxf(wide, absf(t.bp.x))
					_check(far <= float(t.C.gd) * 1.23 and wide <= t.C.gw + 0.43, "contenção na rede de %s" % kind)
					_check(t.bp.is_finite() and t.bv.length() < 6.0, "dissipação na rede de %s" % kind)
	t.free()


func _high_pass() -> void:
	var t := TeamSport.new()
	for kind: String in ["hoquei", "futebol"]:
		t.kind = kind
		t.C = TeamSport.CFG[kind]
		# Passe de 68 m do hóquei feminino, semente 2, aos 133 s.
		var start := Vector3(10.245, t.C.R, -37.058)
		for distance: float in [0.0, 12.0, 34.0, 68.0, 88.0]:
			var end := start + Vector3(0, 0.6 - start.y, distance)
			var time := distance / (float(t.C.passe) * 0.68)
			var v := t._field_lob(start, end, time, false)
			_check(v.is_finite() and v.length() < 34.01, "saída do passe alto de %s" % kind)
			var q := [start, v]
			var high := start.y
			for k in 240:
				t._advance_ball(q, DT)
				high = maxf(high, q[0].y)
				if q[1].y < 0.0 and q[0].y <= 0.65:
					break
			_check(high < (11.0 if kind == "hoquei" else 15.0), "altura do passe longo de %s" % kind)
			if distance >= 12.0 and distance <= 34.0:
				_check(absf(q[0].z - end.z) < 0.75, "alcance do passe de %s" % kind)
	_check(t._field_lob(Vector3.UP * 2, Vector3.FORWARD * 55, 4.6, true).length() < 18.51, "limite da cobrança lateral")
	t.free()


## Um passe em corrida pode trocar só o tronco quando os pés ainda
## estão no ar. Sem a aterrissagem o atleta não consegue frear nem repor.
func _jump_pass() -> void:
	for captured: bool in [false, true]:
		var m := Mover.new(Athlete.new(), Vector3.ZERO)
		m.v = Vector3.LEFT * 4.5
		if captured:
			m.y = 0.03625
			m._gesto_y = true
		else:
			m.leap(0.25, 0.23)
			m.step(0.12, false)
		var h := m.y
		m.gesto("passe_peito", {"tronco": true, "em": 0.20})
		m.go(Vector3.RIGHT)
		m.step(DT, false)
		_check(m.y > 0.0 and (captured or m.y > h), "passe preserva o salto")
		for i in 120:
			m.step(DT, false)
		_check(is_zero_approx(m.y) and m.at_goal(), "aterrissa e volta ao ponto de reposição")
		m.a.free()


func _hoop() -> void:
	for kind: String in ["basquete", "3x3"]:
		var b := Basket.new()
		b.kind = kind
		b._rules()
		b.HL = b.C.HL
		b.shot = {"s": 0}
		var g := b.goal_of(0) + Vector3.UP * Basket.RIM
		b.bp = g - Vector3.UP * 0.11
		_check(b._scored(g + Vector3.UP * 0.10), "cesta limpa")
		_check(not b._scored(g - Vector3.UP * 0.25), "bola de baixo para cima")
		b.bp.x = 0.15
		_check(not b._scored(b.bp + Vector3.UP * 0.2), "centro dentro do aro, esfera fora")
		var rim := g + Vector3(Basket.RIM_R, 0.13, 0)
		var hit := b._hit_hoop(rim, Vector3.DOWN * 6, 0.12)
		_check(hit[1].y > 0.0 and hit[0].y > rim.y, "aro desvia o arremesso")
		var corner := Vector3(0.98, 4.01, -b.HL + 1.25)
		hit = b._hit_hoop(corner, Vector3.FORWARD * 7, 0.12)
		_check(hit[1].x > 0.0 and hit[1].y > 0.0, "quina da tabela")
		for s: float in [-1, 1]:
			b.bspin = Vector3.RIGHT * s * 12
			var v := b._impact(Vector3.FORWARD * 6, Vector3.BACK, 0.12, 0.68, 0.19)
			var e := v.length_squared() + 0.12 * 0.12 * (2.0 / 3.0) * b.bspin.length_squared()
			_check(v.y * s < 0.0 and v.z > 0.0 and e < 36.0, "tabela reage ao giro sem criar energia")
		var start := Vector3(0.18, 2.18, 0.49)
		var end := Vector3(0.18, 2.18, 0.06)
		_check(b._block_contact(start, end, Vector3.ZERO, 0, 0.3, 1).is_finite(), "toco no alto")
		_check(not b._block_contact(start, end, Vector3.ZERO, 0, 0, 1).is_finite(), "toco atrasado")
		_check(not b._block_contact(start, end, Vector3.RIGHT, 0, 0.3, 1).is_finite(), "fora do alcance do toco")
		b.rng.seed = 744
		var baskets := [0, 0]
		for i in 2:
			for attempt in 120:
				b.bp = g + Vector3(0.12, 0.22, 0)
				var aim := b._dunk_target(b.goal_of(0), 0.5 if i == 0 else 0.96)
				var v := b._launch_v(b.bp, aim, 0.10)
				b.bspin *= 0.24
				var q := [b.bp, v]
				for k in 30:
					var from := b.bp
					b._advance_ball(q, DT)
					b.bp = q[0]
					if b._scored(from):
						baskets[i] += 1
						break
		_check(baskets[0] > 0 and baskets[1] > baskets[0] + 10 and baskets[1] >= 95, "enterrada sob pressão %s" % [baskets])
		b.free()


func _scorebook() -> void:
	var b := Basket.new()
	b.kind = "basquete"
	b._rules()
	var shooter := Mover.new(Athlete.new(), Vector3.ZERO)
	var rival := Mover.new(Athlete.new(), Vector3.RIGHT)
	shooter.data = {"s": 1, "i": 0}
	rival.data = {"s": 0, "i": 0}
	b.M = [[rival], [shooter]]
	b.all = [rival, shooter]
	b.last = rival
	b.st_t = 2.0
	b.kick = {"m": shooter, "pos": Vector3.ZERO, "tipo": "saida", "s": 1}
	b._dead_ball(DT)
	_check(b.own == shooter and not b.stats.has("roubos"), "reposição não é roubo")
	b.st = "ll"
	b.ft = {"s": 1, "m": shooter, "k": 0, "n": 1, "t": 0.5, "fase": "voo"}
	b.bp = Vector3(0, 1.4, 0)
	b.own = null
	b.shot = {"s": 1}
	b._ft_tick(DT)
	b.gain(rival)
	_check(b.stats.get("rebotes") == [1, 0] and not b.stats.has("roubos"), "rebote após lance livre perdido")
	b.gain(shooter)
	_check(b.stats.get("roubos") == [0, 1], "roubo com bola viva")
	shooter.a.free()
	rival.a.free()
	b.free()


func _racket() -> void:
	var r := Racket.new()
	r.hud = Hud.new()
	r.mark = MeshInstance3D.new()
	r.spot = MeshInstance3D.new()
	r.kind = "tenis"
	r.c = Racket.D.tenis
	_check(is_equal_approx(r._net_height(0.0), 0.914) and is_equal_approx(r._net_height(6.4), 1.07), "altura da fita")
	for x: float in [0.0, 4.0]:
		r._launch_begin(0)
		r._fly(Vector3(x, 0.970, 0.27), Vector3.FORWARD * 20.0, 9.8, 0, 0.76, 0.8, 0)
		_check((r._net_at >= 0) == (x > 0.0), "a mesma bola passa no meio e pega na fita do lado")
	for kind: String in ["tenis", "mesa", "badminton"]:
		r.kind = kind
		r.c = Racket.D[kind]
		r.TY = 0.76 if kind == "mesa" else 0.0
		var top := Vector3.UP * r._net_height(0.0)
		for s: float in [-1, 1]:
			r._launch_begin(0)
			var v := Vector3.BACK * s * 13
			var out := r._net_contact(top + Vector3.UP * 0.012, v)
			_check(r._cord and r.fate.is_empty() and out.z * s > 0.0 and out.length() < 13, "raspada %s" % kind)
			r._launch_begin(0)
			out = r._net_contact(top - Vector3.UP * 0.05, v)
			_check(not r._cord and r.fate == "rede" and out.z * s < 0.0, "rede devolve %s" % kind)
		# Primeiro quique dentro da área de saque. Fita repete o mesmo
		# serviço no tênis e na mesa. No badminton o saque continua.
		r._launch_begin(0)
		r.st = "rali"
		r.stat = {"let": 0}
		r.rally = 1
		r.srv_n = 2
		r._cord = true
		r.bn = [0]
		r.tr = PackedVector3Array([Vector3(0.4, r.TY + 0.02, -0.9 if kind == "mesa" else -2.6)])
		r._bounce1()
		var replay := kind != "badminton"
		_check(r.srv_n == 2 and (r.st == "pausa") == replay and r.stat["let"] == int(replay), "saque na fita %s" % kind)
	r.hud.free()
	r.mark.free()
	r.spot.free()
	r.free()


func _volley() -> void:
	var v := Volley.new()
	for s: float in [-1, 1]:
		var speed := Vector3(2, -3.4, s * 16)
		var cord := v._after_net(speed, 0.035)
		var full := v._after_net(speed, -0.15)
		_check(cord.z * s > 0.0 and cord.length() < speed.length(), "vôlei na fita")
		_check(full.z * s < 0.0 and full.length() < cord.length(), "vôlei na rede")
		v._loose(Vector3(0, v.NET + 0.46, -s * 1.6), speed, 0.6, 9.8, 0.0, 1.0)
		_check(v._tape(0, 0.30, 0.32) and v.nx.gap > 0.0 and v.nx.gap < 0.11, "ataque na fita")
	v.free()


func _cloth() -> void:
	var root := Node3D.new()
	add_child(root)
	var n := NetCloth.make(root, Vector3(-6.4, 1.07, 0), Vector3(6.4, 1.07, 0), Vector3(6.4, 0, 0), Vector3(-6.4, 0, 0), {"folga": 0.3, "barriga": 0.156, "presa": "ced"})
	n.step_ball(Vector3(0, 1, -0.3), Vector3.FORWARD * 40, 0.034, DT, false)
	_check(n.awake <= 0.0, "bola que passa acima não mexe na rede")
	n.step_ball(Vector3(0, 0.8, -0.3), Vector3.FORWARD * 40, 0.034, DT, false)
	_check(n.awake > 0.0 and n.P != n.H, "a rede sente uma bola rápida")
	for i in n.P.size():
		if n.pin[i]:
			_check(n.P[i] == n.H[i], "fixação do fio")
	for k in 112:
		n.step_ball(Vector3.ZERO, Vector3.ZERO, 0.034, DT, false)
	_check(n.P == n.H and n.awake <= 0.0, "retorno ao repouso")
	var hoop := HoopNet.new()
	root.add_child(hoop)
	hoop.build()
	hoop.strike(Vector3.ZERO, Vector3(2, -5, 0), 1.0)
	for panel: NetCloth in hoop.panels:
		_check(panel.Q[0] == panel.H[0] and panel.Q[-1] != panel.H[-1], "ganchos presos, funil livre")
	hoop.src = func() -> Vector3: return Vector3(0, -0.25, 0)
	hoop._process(DT)
	for i in hoop.panels.size():
		var a: NetCloth = hoop.panels[i]
		var b: NetCloth = hoop.panels[(i + 1) % hoop.panels.size()]
		_check(a.P[-1] == b.P[-b.NU] and a.Q[-1] == b.Q[-b.NU], "costura da rede da cesta")
	root.free()

class Possession extends TeamSport:
	func skill(_m: Mover) -> float:
		return 0.85


func _distribution() -> void:
	var s := Possession.new()
	s._rules()
	s.hud = Hud.new()
	var gk := Mover.new(Athlete.new(),Vector3(0,0,39),PI)
	var partner := Mover.new(Athlete.new(),Vector3(2,0,24))
	var opponent := Mover.new(Athlete.new(),Vector3(1,0,35))
	gk.data = {"gk":true,"s":0}
	partner.data = {"gk":false,"s":0}
	opponent.data = {"gk":false,"s":1}
	s.M = [[gk,partner],[opponent]]
	s.st = "jogo"
	s.bp = Vector3(0,1.12,38.47)
	s.last = partner
	_check(not s._collect(gk) and not s._protected_keeper(gk),"recuo sem agarrar")
	for rain: float in [0.0,0.43,1.0]:
		s.rain = rain
		for high in [false,true]:
			gk.release()
			gk.yaw = PI
			s.last = opponent
			s.bp = Vector3(0,1.12,38.47)
			s.bv = Vector3(0,-1.2,8.0)
			_check(s._collect(gk) and s._protected_keeper(gk),"interceptação na área")
			s._pass(gk,partner,high)
			_check(s.pend.tipo==("lancamento" if high else "rolada"),"reposição pela mão")
			var release: Callable = s.pend.f
			s.pend.clear()
			release.call()
			_check(s.bv.z<0.0 and s.own==null and s.rcv==partner and not s._protected_keeper(gk),"soltura")
			_check((s.bp.y>1.8 and s.bv.y>0.1) if high else (s.bp.y<0.2 and s.bv.y<0),"altura de saída")
	for point in [Vector3(0,2.9,0.24),Vector3(1.3,1.27,0.2),Vector3(0,1,-0.48)]:
		_check(not Keeper.can_collect(point,7.0,1.86,0.0),"bola fora de alcance")
	_check(Keeper.can_collect(Vector3(0,1,0.3),18.3,1.86,0.0) and not Keeper.can_collect(Vector3(0,1,0.3),18.3,1.86,1.0),"luva molhada")
	var shield := TeamSport._contain(partner,opponent,Vector3.ZERO,s.goal_of(1))
	_check(shield.distance_to(s.goal_of(1))<opponent.dist(s.goal_of(1)),"contenção entre bola e gol")
	s.last = null
	s.own = partner
	s.rcv = null
	s.bp = partner.p+Vector3(0,0.11,-0.31)
	s._knock(partner,Vector3.FORWARD)
	_check(s.bv.z< -7.0 and s.own==null and s.rcv==partner,"bola adiantada livre")
	s.gain(partner)
	_check(not s.stats.has("completos"),"toque longo não conta como passe")
	for m: Mover in [partner,gk,opponent]:
		m.a.free()
	s.hud.free()
	s.free()


class Defense extends TeamSport:
	var hits := 0
	func _challenge(_m: Mover, _slide: bool, touched := true) -> void:
		if touched:
			hits += 1


func _reach() -> void:
	_check(TeamSport.reach_hit(Vector3.LEFT, Vector3.RIGHT, 0.2), "contato relativo entre quadros")
	_check(not TeamSport.reach_hit(Vector3.LEFT+Vector3.UP, Vector3.RIGHT+Vector3.UP, 0.2), "bola passa por cima do bote")
	for kind: String in ["futebol", "basquete", "3x3"]:
		for dodge in [false,true]:
			for side: float in [-1,1]:
				var s := Defense.new()
				s.kind = kind
				s.C = TeamSport.CFG.futebol if kind == "futebol" else Basket.RULES[kind]
				var m := Mover.new(Athlete.new(), Vector3.ZERO)
				m.data = {"s":0, "gk":false}
				s.own = Mover.new(Athlete.new(), Vector3(0,0,1.32))
				s.own.data = {"s":1,"gk":false}
				s.st = "jogo"
				s.bp = Vector3(side*0.16, 0.11 if kind == "futebol" else 0.75, 0.83)
				s._tackle(m)
				_check(s.hits == 0 and m.data.has("reach_play"),"o bote não muda a posse instantaneamente")
				for frame in 18:
					if dodge and frame==1:
						s.bp.x += side*0.95
					m.step(DT,false)
					if m.data.has("reach_play"):
						s._reach_hit(m)
				_check(s.hits == (0 if dodge else 1), "bote %s lado %s finta %s" % [kind,side,dodge])
				s.own.a.free()
				m.a.free()
				s.free()


func _physical_carry() -> void:
	var court := Basket.new()
	court.C = Basket.RULES.basquete
	var grama := TeamSport.new()
	grama._rules()
	var m := Mover.new(Athlete.new(),Vector3.ZERO)
	for fps: int in [30,60,120]:
		var dt := 1.0/fps
		# entre dois toques a bola rola sozinha, na mesma distância em qualquer taxa de quadros
		grama.bp = Vector3(0,0.11,0.42)
		grama.turf_drag = 1.25
		m.p = Vector3.ZERO
		m.v = Vector3.BACK*7.5
		m.data = {"s":0,"leva":Conducao.rolando(Vector3.BACK*7.5,0.4)}
		for i in int(0.1*fps):
			m.p += m.v*dt
			_check(Conducao.passo(grama,m,dt),"a bola acompanha a passada")
		var travel := TeamSport.FootballTouch.roll(7.5,1.25,int(0.1*fps)*dt)
		_check(absf(grama.bp.z-0.42-travel.x)<0.0001,"rolagem a %d Hz" % fps)
		var pos := Vector3.ZERO
		m.data.clear()
		pos = Vector3(0,0.53,0)
		var velocity := Vector3(1.2,-4.0,0)
		var next := court._floor_dribble(m,pos,pos+velocity*dt,dt)
		var rising := false
		for i in roundi(0.126*fps)-1:
			pos = next
			next = court._floor_dribble(m,pos,Vector3(-0.2,0.5,0),dt)
			rising = rising or next.y > pos.y
			_check(next.y >= 0.12 and next.x > pos.x,"quique livre conserva o impulso a %d Hz" % fps)
		_check(rising,"rebote no piso a %d Hz" % fps)
	m.a.free()
	grama.free()
	court.free()


class Lines extends TeamSport:
	var restart := ""
	func _restart(side: int, _position: Vector3, action: String) -> void:
		restart = "%s%d" % [action, side]


func _live_ball() -> void:
	var s := Lines.new()
	s._rules()
	s.HW = 27.0
	s.HL = 42.0
	s.st = "jogo"
	var m := Mover.new(Athlete.new(), Vector3.ZERO)
	m.data = {"s":0,"gk":false}
	var rival := Mover.new(Athlete.new(),Vector3.ZERO)
	rival.data = {"s":1,"gk":false}
	s.gain(rival)
	s.last = m
	s.bp = Vector3(0,0.11,-20)
	s.gain(m)
	s.gain(m)
	_check(s.stats.get("pressao_alta",[]) == [1,0],"só o domínio após o desvio confirma a pressão alta")
	s.bp = Vector3(0,0.11,1.62)
	m.data.leva = Conducao.rolando(Vector3.BACK*6.5)
	s._leva(m,s.bp,DT)
	_check(s.own == null and s.bv.z > 5.5 and s.lock > 0.0,"bola livre após freada brusca")
	s.gain(m)
	var corner := Vector3(s.HW,0.11,-s.HL)
	s.bp = corner + Vector3(0.05,0,-0.02)
	s._carried_line(m,corner)
	_check(s.restart.is_empty(),"parte da bola sobre a linha continua em jogo")
	s.bp = corner + Vector3(0.31,0,-0.16)
	s._carried_line(m,corner)
	_check(s.restart == "lateral1","na diagonal sai primeiro pela lateral")
	s.bp = corner + Vector3(0.16,0,-0.31)
	s._carried_line(m,corner)
	_check(s.restart == "tiro1","na diagonal sai primeiro pela linha de fundo")
	s.gain(rival)
	s._carried_line(rival,corner)
	_check(s.restart == "escanteio0","desvio defensivo pela linha de fundo")
	m.a.info = {"spec":{"altura":1.78}}
	rival.a.info = {"spec":{"altura":2.15}}
	_check(TeamSport.standing_reach(rival) > TeamSport.standing_reach(m)+0.39,"altura individual no rebote")
	m.a.free()
	rival.a.free()
	s.free()
