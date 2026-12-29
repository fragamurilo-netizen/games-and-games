extends Node
## A mão encosta mesmo na bola? Joga pontos inteiros com o corpo de verdade e mede, no instante de cada toque, quanto
## sobra (ou falta) entre a superfície da bola e a mão, o antebraço ou o bloqueio.
## bash tools/run.sh volei_toque_test [--ev=volei_m] [--seg=60] [--diz=1]
const Bn := preload("res://scripts/athlete/bones.gd")
const DT := 1.0 / 60.0
const R := 0.105
var checks := 0
var failures := 0


func _ready() -> void:
	var a := {"ev": "volei_m,praia_f", "seg": "45", "diz": "0"}
	for x in OS.get_cmdline_user_args():
		if "=" in x:
			a[x.trim_prefix("--").get_slice("=", 0)] = x.get_slice("=", 1)
	Sport.draw_anim = true
	for id: String in str(a["ev"]).split(","):
		if str(a.get("parte", "toque")) != "ida":
			_joga(id, float(a["seg"]), str(a["diz"]) == "1")
		if str(a.get("parte", "ida")) != "toque":
			_ida(id, str(a["diz"]) == "1")
	Sport.draw_anim = false
	Ctl.bot_on = false
	print("Toques do vôlei · %d verificações, %d falhas" % [checks, failures])
	get_tree().quit(int(failures > 0))


func _check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		print("FALHA ", label)
		failures += 1


func _joga(id: String, seg: float, diz: bool) -> void:
	seed(11)
	var ev := Roster.event(id)
	var v := Volley.new()
	var hud := Hud.new()
	add_child(v)
	v.add_child(hud)
	hud.sport = v
	hud.set_process(false)
	v.set_process(false)
	v.setup(ev, Roster.make(ev, "BRA", 11), hud, 31)
	Cast.wait(Cast.start(v.specs()))
	v.build()
	v.cine.cala = true
	Ctl.clear()
	Ctl.bot_on = true
	v.phase = "play"
	v.live = true
	var folga := {"dig": [], "set": [], "atk": [], "bloqueio": [], "saque": []}
	var tempo := 0.0
	var salto := 0.0
	var trocas := 0
	while tempo < seg and v.st != "fim":
		var kd := str(v.nx.get("kind", "")) if v.st == "jogo" else ("saque" if v.st == "saque" else "")
		var m: Mover = null
		if kd in ["dig", "set", "atk"]:
			m = v.M[v.nx["s"]][v.nx["i"]]
		elif kd == "bloqueio":
			m = v.nx["m"]
		elif kd == "saque":
			m = v.M[v.server][v.srv]
		var antes := v.nx
		var onde := v.bp
		var salva := bool(v.nx.get("salva", false))
		var st0 := v.st
		var toque0 := v.touch
		Ctl.poll()
		v._bot(DT)
		v.t += DT
		v._tick(DT)
		for x: Mover in v.M[0] + v.M[1]:
			if x == m or x.a.global_position.distance_to(v.bp) < 3.0:
				x.a.tick(DT)
		if v.has_method("_after_pose"):
			v._after_pose(DT)
		tempo += DT
		if st0 == v.st and v.st == "saque":
			salto = maxf(salto, onde.distance_to(v.ball.position) / DT)
		var tocou := m != null and (kd == "saque" and v.st == "jogo" or kd != "saque" and not is_same(antes, v.nx) and v.st == "jogo" and (kd != "dig" or v.touch == 1 and not v.nx.is_empty()))
		if not tocou or kd == "dig" and v.last_i != int(m.data["i"]):
			continue
		var c: Vector3 = v.ball.position if v.has_method("_after_pose") else v.bp
		var g := _folga(m.a, c, kd if not salva else "dig")
		folga[kd].append(g)
		if diz:
			print("%s %.2f s · folga %.3f m · bola %.2v palmas %.2v %.2v" % [kd, tempo, g, c, m.a.palm(0), m.a.palm(1)])
	for k: String in folga:
		var l: Array = folga[k]
		if l.is_empty():
			continue
		l.sort()
		var pior: float = l[int(l.size() * 0.9)] if l.size() > 1 else l[0]
		print("%s %s · %d toques, folga mediana %.1f cm, 90%% até %.1f cm, menor %.1f cm" % [id, k, l.size(), float(l[l.size() / 2]) * 100.0, pior * 100.0, float(l[0]) * 100.0])
		_check(float(l[l.size() / 2]) < 0.035, "%s %s · mediana %.1f cm" % [id, k, float(l[l.size() / 2]) * 100.0])
		_check(pior < 0.10, "%s %s · 90%% até %.1f cm" % [id, k, pior * 100.0])
	print("%s · bola até %.1f m/s antes do saque" % [id, salto])
	v.free()


## Do ponto ao saque com alguém assistindo: a bola nunca voa sozinha, está na mão quando é levada e ninguém corre.
func _ida(id: String, diz: bool) -> void:
	seed(5)
	Reposicao.force = true
	var ev := Roster.event(id)
	var v := Volley.new()
	var hud := Hud.new()
	add_child(v)
	v.add_child(hud)
	hud.sport = v
	hud.set_process(false)
	v.set_process(false)
	v.setup(ev, Roster.make(ev, "BRA", 5), hud, 9)
	Cast.wait(Cast.start(v.specs()))
	v.build()
	v.cine.cala = true
	Ctl.clear()
	Ctl.bot_on = true
	v.phase = "play"
	v.live = true
	v._match()
	for ponto in 3:
		v.st = "jogo"
		v.nx = {}
		v.last = ponto % 2
		v.last_i = 1
		v.rally = 3
		v.touch = 0
		v.out = false
		v.bp = Vector3(1.0, 2.8, 0.5 if ponto % 2 == 0 else -0.5)
		v._launch(v.bp, v.W(1 - ponto % 2, Vector2(-1.0, 5.0), 0.11), 0.5)
		var tempo := 0.0
		var saque := 0.0
		var pico := 0.0
		var solta := 0.0
		var corre := 0.0
		while tempo < 25.0:
			var antes := v.ball.position
			var era := v.st
			v.t += DT
			v._tick(DT)
			var m: Mover = v.M[v.server][v.srv]
			m.a.tick(DT)
			v._after_pose(DT)
			tempo += DT
			if v.st == "saque" and era == "saque":
				saque += DT
				if v.st_t > 0.72:
					break
				if diz and v.ida.fase in ["leva", "quica"] and v.ball.position.distance_to(antes) / DT > 7.0:
					print("  salto %s k=%.2f t=%.2f %.2v para %.2v" % [v.ida.fase, v.ida._k, v.ida._t, antes, v.ball.position])
				pico = maxf(pico, v.ball.position.distance_to(antes) / DT if v.ida.fase in ["leva", "quica"] else 0.0)
				if v.ida.fase == "leva" and v.ida._k >= 1.0:
					solta = maxf(solta, _folga(m.a, v.ball.position, "set"))
				for q: Mover in v.M[0] + v.M[1]:
					corre = maxf(corre, q.v.length())
		if diz:
			print("%s ponto %d · %.1f s até o saque (%.1f com a bola), bola até %.1f m/s, folga da mão %.1f cm, corrida %.1f m/s" % [id, ponto, tempo, saque, pico, solta * 100.0, corre])
		_check(tempo < 14.0 and tempo > 4.0, "%s · %.1f s do ponto ao saque" % [id, tempo])
		_check(pico < 7.5, "%s · bola voou a %.1f m/s fora de jogo" % [id, pico])
		_check(solta < 0.03, "%s · bola solta da mão %.1f cm" % [id, solta * 100.0])
		_check(corre < 5.5, "%s · corrida de %.1f m/s com o jogo parado" % [id, corre])
	Reposicao.force = false
	v.free()


## Distância da superfície da bola à parte do corpo que toca nela.
func _folga(a: Athlete, c: Vector3, kd: String) -> float:
	var d := INF
	for s in 2:
		var punho := a.bone_pos(Bn.MAO_E if s == 0 else Bn.MAO_D)
		var palma := a.palm(s)
		var cot := a.bone_pos(Bn.ANTEBRACO_E if s == 0 else Bn.ANTEBRACO_D)
		var ponta := punho + (palma - punho) * 2.0
		d = minf(d, Geometry3D.get_closest_point_to_segment(c, punho, ponta).distance_to(c) - 0.018)
		if kd in ["dig", "bloqueio"]:
			d = minf(d, Geometry3D.get_closest_point_to_segment(c, cot, punho).distance_to(c) - 0.035)
	return d - R
