extends Node
## bash tools/run.sh court_read_test
## Reação a sequências de golpes e contatos que ocorrem entre amostras.

const Racket = preload("res://scripts/sports/racket.gd")
const Volley = preload("res://scripts/sports/volley.gd")
var bad := 0
var checks := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		print("FALHA ", label)
		bad += 1


func _ready() -> void:
	for kind: String in Racket.D:
		_read(kind)
	_contact()
	_volley()
	_block()
	_basket_motion()
	print("Leitura de quadra · %d verificações · %d falhas" % [checks, bad])
	get_tree().quit(1 if bad > 0 else 0)


func _read(kind: String) -> void:
	var r := Racket.new()
	r.kind = kind
	r.c = Racket.D[kind]
	r.TY = 0.76 if kind == "mesa" else 0.0
	var a := Vector3(r.c.hw * 0.83, r.TY + 0.03, -r.c.hl * (0.86 if kind == "squash" else 0.18))
	var b := Vector3(-a.x, a.y, -r.c.hl - a.z)
	for j in 3:
		check(r._observe_shot(a, "curta", 0.8) == 0.0, kind + " sem prever a própria amostra")
	check(r.guard_zone.x > 0.0 and r.guard_zone.y > 0.0, kind + " espera curta na direita")
	var early := r._observe_shot(a, "curta", 0.8)
	var late := r._observe_shot(b, "fundo", 0.8)
	check(early < 0.0 and late > 0.0, kind + " contrapé")
	for j in 6:
		r._observe_shot(b, "fundo", 0.8)
	check(r.guard_zone.x < 0.0 and r.guard_zone.y < 0.0 and r.shot_map.size() == 6, kind + " nova tendência")
	var before := r.shot_map.duplicate()
	r._observe_shot(a * 3.0, "fora", 0.8)
	check(before == r.shot_map, kind + " ignora erro")
	for j in 6:
		r._observe_shot(a if j % 2 == 0 else b, "curta" if j % 2 == 0 else "fundo", 0.8)
	check(r.guard_zone.is_zero_approx() and r.read_hint == "", kind + " variação desfaz a leitura")
	r.free()


func _contact() -> void:
	var r := Racket.new()
	r.kind = "mesa"
	r.c = Racket.D.mesa
	r.TY = 0.76
	for side: float in [-1, 1]:
		r._launch_begin(0)
		r._fly(Vector3(side * 0.76, 0.781, 0.5), Vector3(side * 9, -3, 1), 9.8, 0, 0.76, 0.80, 0)
		var bounce := r.tr[r.bn[0]]
		check(is_equal_approx(bounce.y, 0.78) and absf(bounce.x) < 0.78, "borda da mesa")
	r.kind = "badminton"
	r.c = Racket.D.badminton
	r.TY = 0.0
	for speed: float in [12.0, 32.0, 62.0]:
		r._launch_begin(0)
		var origin := Vector3(0.8, 2.8, 2.2)
		var dir := Vector3(-0.2, 0.0, -1.0).normalized()
		var plan := r._sh_run(origin, dir, speed, 0.1, false)
		var real := r._sh_run(origin, dir, speed, 0.1, true)
		check(absf(real.d - plan.d) < 0.08, "previsão da peteca a %.0f m/s" % speed)
		check(is_equal_approx(r.tr[-1].y, 0.03), "peteca no piso")
	r.kind = "squash"
	r.c = Racket.D.squash
	r._launch_begin(0)
	r._squash(Vector3(0.3, 0.9, -2.0), Vector3(-2.5, 0, -1.8), 1.3, false, 1.0)
	var inside := true
	for p in r.tr:
		inside = inside and absf(p.x) <= 3.171 and p.z >= -9.721 and p.z <= -0.029
	check(inside and not r.snd.is_empty(), "rebote de parede no squash")
	r.free()


func _volley() -> void:
	var v := Volley.new()
	var hit := Vector3(3.1, 3.1, 1.1)
	for i in 3:
		v._remember_attack(hit, Vector3(3.3, 0.11, -6.1), "x")
	check(v._beach_read("recua") == "linha", "fecha a paralela")
	for i in 6:
		v._remember_attack(hit, Vector3(-3.0, 0.11, -6.1), "a")
	check(v._beach_read("recua") == "diag", "fecha a diagonal")
	for i in 5:
		v._remember_attack(hit, Vector3(-1, 0.11, -2.2), "b")
	check(v._beach_read("linha") == "recua", "recua para defender a largada")
	for s: float in [-1, 1]:
		for z: float in [-0.98, 0, 0.98]:
			v.wind = Vector3(0.75, 0, z)
			v.fl = {"p0": Vector3(3, 2.75, -s * 6.0), "v": Vector3(-1, 2, 11.0 * s), "g": 9.8, "wk": 1.6, "T": 1.2}
			var t := v._cross_time()
			check(t > 0.0 and t < 1.2 and absf(v._bpos(t).z) < 0.00001, "cruzamento da rede sob vento")
			check(v._bpos(t).x > 3.0 - t, "deriva lateral")
	check(v._attack_depth("b", 1.0) < v._attack_depth("a", 0.0) and v._attack_depth("y", 0.0) > v._attack_depth("a", 0.0), "profundidade por ataque")
	v.free()


## Com o mesmo lançamento, a bola alta passa acima das mãos. A cortada
## que chega ao alcance só muda de rumo quando chega à rede.
func _block() -> void:
	var v := Volley.new()
	v.N = 1
	v.st = "jogo"
	v.ev = {"sexo": "m"}
	v.people = [{"forca": 0.8}, {"forca": 0.85}]
	v.hud = Hud.new()
	v.trail = Trail.new()
	v.add_child(v.trail)
	var attacker := Mover.new(Athlete.new(), Vector3(0.0, 0, 0.8))
	var blocker := Mover.new(Athlete.new(), Vector3(0.0, 0, -0.55))
	v.M = [[attacker], [blocker]]
	blocker.a.spec = {"altura": 2.02}
	blocker.data = {"i": 0}
	v.blk = [[], [{"m": blocker, "jump": 1.08, "on": true}]]
	for h: float in [3.10, 4.05]:
		var stops := 0
		for k in 24:
			v.rng.seed = 51 + k
			v.bp = Vector3(0.0, h, 0.82)
			v.nx = {"kind": "atk", "s": 0, "i": 0, "q": 1.0}
			v.t = 2.0
			v.tb = 1.0
			v.press_t = 1.82
			v.press_k = "a"
			v._attack()
			if v.nx.kind == "bloqueio":
				stops += 1
				var crossing := float(v.nx.t)
				check(crossing > 0.02 and absf(v._bpos(crossing).z) < 0.00001, "tempo do bloqueio")
				v.tb = crossing * 0.5
				v._play_ball()
				check(v.nx.kind == "bloqueio" and v._bpos(v.tb).z > 0.0, "bola ainda em voo")
		check(stops > 0 if h < 3.5 else stops == 0, "alcance vertical do bloqueio")
	attacker.a.free()
	blocker.a.free()
	v.hud.free()
	v.free()


func _basket_motion() -> void:
	Lance.load_all()
	for nome: String in Lance.meta:
		var fim := Lance.duracao(nome)
		var x := 0.0
		var pior := 0.0
		var era := Lance.ponto(nome, 0.0, 7)
		var p := Pose.new()
		var q := Pose.new()
		while x < fim:
			Lance.sample(nome, x, p)
			Lance.sample(nome, x, q, true)
			check(p.hip.is_equal_approx(q.hip * Vector3(-1, 1, 1)), nome + " canhoto acompanha o quadril")
			var b := Lance.ponto(nome, x, 7)
			check(b.is_equal_approx(Lance.ponto(nome, x, 7, true) * Vector3(-1, 1, 1)), nome + " canhoto acompanha a bola")
			pior = maxf(pior, b.distance_to(era) * 60.0)
			era = b
			x += 1.0 / 60.0
		check(pior < 14.0, "%s sem salto da bola (%.1f)" % [nome, pior])
	for nome: String in ["arremesso", "arremesso_b", "suspensao", "livre", "bandeja"]:
		for rate: float in [30.0, 60.0, 120.0]:
			for esq: bool in [false, true]:
				var m := Mover.new(Athlete.new(), Vector3(0.4, 0, -3.0), 0.9)
				m.a.hip_h = 0.95
				m.v = Vector3(0.6, 0, 1.4)
				var g := Vector3(0, 0, 3.0)
				var para := Vector3(0.1, 0, 2.2) if nome == "bandeja" else Vector3.INF
				var o := {"em": 0.62, "mira": g, "mirror": esq}
				if nome == "bandeja":
					o["em"] = 0.85
					o["para"] = para
				var L := m.gesto(nome, o)
				var passos := 0
				while m.lance != null and L.t < L.marco and passos < 400:
					m.step(1.0 / rate, false)
					passos += 1
				check(absf(passos / rate - float(o["em"])) < 1.5 / rate + 0.001, "%s solta na hora a %d Hz (%.3f)" % [nome, int(rate), passos / rate])
				var frente := Vector3(sin(m.yaw), 0, cos(m.yaw))
				var rumo := (g - (para if nome == "bandeja" else m.p)) * Vector3(1, 0, 1)
				check(frente.dot(rumo.normalized()) > 0.9, "%s de frente para a cesta ao soltar (%.2f)" % [nome, frente.dot(rumo.normalized())])
				check(L.bola(L.marco).y + m.y > 1.75, "%s solta acima da cabeça (%.2f)" % [nome, L.bola(L.marco).y + m.y])
				if nome == "bandeja":
					check(Vector2(m.p.x - para.x, m.p.z - para.z).length() < 0.25, "bandeja chega à cesta (%.2f)" % Vector2(m.p.x - para.x, m.p.z - para.z).length())
				m.a.free()
	var court := Basket.new()
	var runner := Mover.new(Athlete.new(), Vector3.ZERO)
	runner.a.hip_h = 0.95
	for sport: String in ["basquete","3x3"]:
		court.kind = sport
		court._rules()
		for rate: float in [30.0,60.0,120.0]:
			runner.data = {"s":0,"lado":1.0,"mao":1.0}
			var hits := 0
			var worst := 0.0
			var prev := Vector3.ZERO
			for i in int(rate*3.0):
				var q := court._bounce(runner,Vector3.BACK,Vector3.LEFT,4.0,1.0/rate)
				if i>0:
					worst = maxf(worst,q.distance_to(prev)*rate)
				if absf(q.y-court.C.R)<0.0001:
					hits += 1
				prev = q
			check(hits in [5,6] and worst < 9.0,"quique sem atravessar a quadra a %d Hz" % int(rate))
		var prior := 0.0
		for nome: String in ["passe_peito", "passe_alto"]:
			runner.gesto(nome, {"em": 0.2})
			runner.lance.t = runner.lance.marco
			runner.k = 0.3
			var center := court._held_center(runner, "passe")
			check(center.y > prior + 0.2 and absf(center.x) < 0.25 and center.z > 0.35, "%s sai pela frente do corpo (%.2v)" % [nome, center])
			prior = center.y
	court.free()
	runner.a.free()
