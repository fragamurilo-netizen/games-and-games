extends Sport
## Provas de resistência: dosar o esforço, andar no vácuo, escolher a hora do ataque.
## 800 m, maratona, maratona aquática, ciclismo de estrada, keirin e triatlo.

const Rider = preload("res://scripts/sports/rider_pose.gd")
const INFO := {
	# modo: V crítica (m/s, homem), distância mínima atrás de alguém, desconto no vácuo, passo lateral
	"run": {"gap": 1.15, "draft": 0.88, "side": 1.7},
	"bike": {"gap": 2.0, "draft": 0.70, "side": 2.4},
	"swim": {"gap": 1.9, "draft": 0.80, "side": 0.9},
}
var kind := "800"
var stages: Array = []             # {modo, L, V, curva, w, K, nome}
var run: Array = []
var gun := -1.0
var set_t := 0.0
var state := "prontos"
var fem := false
var water: ShaderMaterial
var _sea_dt := 0.0
var sea: Sea                       # mar com ondas de verdade nas águas abertas e no triatlo
var fx: Array = []
var motor: Node3D                  # moto-guia do keirin
var guide: Athlete
var motor_s := 6.0
var T := 100.0                     # duração prevista
var clockK := 1.0
var trans_q := -1.0
var last_place := 0


## O custo de sustentar o ritmo e a potência da arrancada dependem
## de habilidades diferentes. Calculado uma vez por atleta, sem novos
## sorteios nem alteração nas janelas de comando do jogador.
func _pace_profile(i: int) -> Dictionary:
	var p: Dictionary = people[i]
	var long_race := kind not in ["800", "keirin"]
	var endurance := "resist_vel" if kind == "keirin" else ("economia" if kind == "triatlo" else "resistencia")
	var sprint := "sprint" if kind in ["estrada", "keirin"] else ("corrida" if kind == "triatlo" else "arrancada")
	var cover := "vacuo" if kind in ["estrada", "keirin"] else ("esteira" if kind == "aguas" else "posicao")
	var tolerance := Atributos.v(p, "calor") if p.get("atr", {}).has("calor") else 0.6
	# O calor pesa na reserva acima do limiar. Poupar continua a
	# recuperar energia, mesmo em dia abafado. Na água o efeito é menor.
	var exposure := 0.0 if bool(clima.get("coberto", false)) else (1.0 if long_race else 0.10)
	if kind == "aguas":
		exposure *= 0.35
	var extra := clampf((Clima.cansa(exposure, tolerance) - 1.0) * 0.38, 0.0, 0.18)
	return {
		"cost": (1.0 + extra) / dom_k(i, endurance, 0.085),
		"sprint_k": dom_k(i, sprint, 0.085),
		"draft_k": dom_k(i, cover, 0.05),
		"legs": [dom_k(i, "natacao", 0.012), dom_k(i, "ciclismo", 0.012), dom_k(i, "corrida", 0.012)] if kind == "triatlo" else [1.0],
	}


func _setup() -> void:
	kind = str(ev["p"]["tipo"])
	fem = ev["sexo"] == "f"
	var kf := 0.9 if fem else 1.0
	clockK = float(ev["p"].get("relogio", 1.0))
	match kind:
		"800":
			Venues.athletics(self, "tarde")
			stages = [{"modo": "run", "L": 800.0, "V": 7.72 * kf, "pista": true, "w": 5.5, "K": 1.0}]
		"maratona":
			var c := Venues.curve([Vector3(0, 0, 0), Vector3(150, 0, 10), Vector3(290, 0, -30), Vector3(400, 0, 40), Vector3(520, 0, 60), Vector3(660, 0, 0), Vector3(800, 0, 10)])
			_open_world("manha")
			Venues.road(self, c, {"cidade": true, "w": 9.0, "publico": 620.0, "publico_antes": 0.4})
			stages = [{"modo": "run", "L": 640.0, "V": 5.95 * kf, "c": c, "s0": 60.0, "w": 7.0, "K": 42195.0 / 640.0}]
			_gates(c, 60.0, 700.0)
		"estrada":
			var c := Venues.curve([Vector3(0, 0, 0), Vector3(160, 0, 0), Vector3(330, 7, -50), Vector3(500, 22, 10), Vector3(660, 34, 70), Vector3(820, 20, 40), Vector3(980, 5, -30), Vector3(1150, 6, -10), Vector3(1300, 0, 20), Vector3(1480, 0, 0)])
			_open_world("dia")
			Venues.road(self, c, {"w": 9.0, "publico": 1200.0, "publico_antes": 0.12, "sd": 6})
			stages = [{"modo": "bike", "L": 1330.0, "V": 12.4 * kf, "c": c, "s0": 60.0, "w": 7.4, "K": 120.0}]
			_gates(c, 60.0, 1390.0)
		"keirin":
			Venues.velodrome(self)
			stages = [{"modo": "bike", "L": 1250.0, "V": 16.9 * kf, "velo": true, "w": 6.4, "K": 1.0}]
			_derny()
		"aguas":
			_sea()
			var c := Venues.curve([Vector3(0, 0, 0), Vector3(70, 0, 4), Vector3(120, 0, 34), Vector3(110, 0, 84), Vector3(50, 0, 100), Vector3(-10, 0, 84), Vector3(-30, 0, 44), Vector3(-90, 0, 34), Vector3(-140, 0, 40)], 0.22)
			stages = [{"modo": "swim", "L": 0.0, "V": 1.62 * (0.94 if fem else 1.0) * 1.85, "c": c, "s0": 8.0, "w": 8.0, "K": 1.0}]
			stages[0]["L"] = c.get_baked_length() - 30.0
			stages[0]["K"] = 10000.0 / float(stages[0]["L"])
			_buoys(c)
		"triatlo":
			_sea()
			var c1 := Venues.curve([Vector3(-20, 0, 60), Vector3(20, 0, 72), Vector3(48, 0, 60), Vector3(40, 0, 30), Vector3(0, 0, 14), Vector3(-6, 0, -8)], 0.22)
			var c2 := Venues.curve([Vector3(-40, 0.6, -40), Vector3(90, 0.6, -40), Vector3(240, 0.6, -46), Vector3(380, 0.6, -36), Vector3(520, 0.6, -40), Vector3(700, 0.6, -44), Vector3(900, 0.6, -40), Vector3(1020, 0.6, -40)])
			Venues.road(self, c2, {"cidade": true, "mar": true, "w": 9.0, "publico": 880.0, "publico_antes": 0.25})
			stages = [{"modo": "swim", "L": c1.get_baked_length() - 10.0, "V": 2.6 * kf, "c": c1, "s0": 2.0, "w": 7.0, "K": 1500.0 / (c1.get_baked_length() - 10.0), "nome": "NATAÇÃO"},
				{"modo": "bike", "L": 580.0, "V": 12.4 * kf, "c": c2, "s0": 40.0, "w": 7.4, "K": 40000.0 / 580.0, "nome": "CICLISMO"},
				{"modo": "run", "L": 330.0, "V": 6.0 * kf, "c": c2, "s0": 625.0, "w": 7.0, "K": 10000.0 / 330.0, "nome": "CORRIDA"}]
			_buoys(c1)
			_gates(c2, 40.0, 955.0)
	T = 0.0
	for s: Dictionary in stages:
		s["start_time"] = T
		T += float(s["L"]) / float(s["V"])
	for i in people.size():
		var n := Node3D.new()
		add_child(n)
		ath[i].get_parent().remove_child(ath[i])
		n.add_child(ath[i])
		var pw := power(i) if i != me else float(P()["forca"]) * 0.5 + 0.42
		var r := {"n": n, "st": 0, "s": -0.4 - (i / 4) * 1.5, "x": ((i % 4) - 1.5) * 1.2, "v": 0.0, "E": 1.0, "eff": 0.6, "done": -1.0, "c": 0.958 + 0.05 * clampf((pw - 0.35) / 0.65, 0, 1.05) + rng.randfn(0, 0.005), "surge": rng.randf_range(0.72, 0.9), "wx": 0.0, "ph": rng.randf(), "wait": 0.0, "dr": false, "gx": 0.0}
		# O traço define a disposição para atacar. A semente mantém a
		# preferência de roda e a janela de reação nas revanches.
		r.merge(_pace_profile(i))
		var bold := float(r["ph"])
		match str(people[i].get("traco", "")):
			"explosivo", "showman": bold = 0.62 + 0.38 * bold
			"calmo", "frio": bold *= 0.42
		if i != me:
			bold = lerpf(bold, float(decide(i)["risco"]), 0.25)
		r.merge({"i": i, "bold": bold, "decide": 0.0, "target": 0.6, "lane": r["x"],
			"attack": -1.0, "recover": -1.0, "pass": -1.0, "sp": 0.0})
		if kind == "keirin":
			r["s"] = -0.5 - i * 2.1
			r["x"] = 0.6
		if kind in ["800"]:
			r["s"] = 0.0 - (i / 5) * 1.2
			r["x"] = 0.4 + (i % 5) * 1.05
		if _has_bike():
			var bk := "pista" if kind == "keirin" else "estrada"
			var b := Gear.bike(bk, Person.col(people[i]["pais"], 0))
			n.add_child(b)
			r["bike"] = b
			r["bk"] = bk
			var hel := Gear.helmet(ath[i], "bike", Person.col(people[i]["pais"], 0) if i % 2 else Color.WHITE)
			hel.name = "Capacete"
			r["hel"] = hel
			if kind == "triatlo":
				_enxoval(r, ath[i])
		run.append(r)
		if stages.any(func(q: Dictionary) -> bool: return q["modo"] == "swim"):
			var f := Fx.burst(self, "agua", 22)
			f.one_shot = false
			f.explosiveness = 0.1
			f.lifetime = 0.5
			fx.append(f)
		_place(i, 0.0)
	last_place = people.size()
	intro_len = 6.0
	hype_base = 0.3


## O triatleta nada descalço, de touca e óculos de natação. O que ele usa na cabeça nas outras etapas espera na transição.
func _enxoval(r: Dictionary, a: Athlete) -> void:
	var seco: Array[Node3D] = []
	for at: Node in a.sk.get_children():
		if at is BoneAttachment3D and (at as BoneAttachment3D).bone_idx == Athlete.Bn.CABECA and at != (r["hel"] as Node).get_parent():
			seco.append(at)
	r["seco"] = seco
	r["mergulho"] = Gear.goggles(a)
	r["na_agua"] = false


func _troca(r: Dictionary, a: Athlete, agua: bool) -> void:
	if not r.has("na_agua") or r["na_agua"] == agua:
		return
	r["na_agua"] = agua
	AthleteBody.banhista(a.body, agua, a.kit)
	(r["mergulho"] as Node3D).visible = agua
	for n: Node3D in r["seco"]:
		n.visible = not agua


func _has_bike() -> bool:
	return stages.any(func(q: Dictionary) -> bool: return q["modo"] == "bike")


func _open_world(sk: String) -> void:
	Stage.sky(self, sk, 60.0)
	Stage.ground(self, "mato", Vector2(3400, 2000), Vector3(600, -1.0, 0))
	var h := Node3D.new()
	add_child(h)
	h.position = Vector3(600, -2, 0)
	Stage.hills(h, 900.0, 130.0, Color("#6f8f66"), 5, "vale")


func _sea() -> void:
	Stage.sky(self, "manha", 200.0)
	# o mesmo mar da vela: marola baixa que os nadadores sobem e descem, carneirinhos e espuma atrás de cada um.
	# A onda fica abaixo da areia da praia (12 cm) e a malha é cortada na linha da costa.
	sea = Sea.make(self, {"alt": 0.11, "comp": 13.0, "dir": PI, "vento": Vector2(0, -4.0), "carneiros": 0.28, "mexida": 0.9,
		"fundo": Color("#0a4468"), "raso": Color("#1f8fa8"), "raio": 2400.0, "seed": 9})
	sea.mat.set_shader_parameter("costa_z", -8.5)
	Stage.ground(self, "areia", Vector2(2600, 26), Vector3(300, 0.12, -20))
	Stage.ground(self, "mato", Vector2(2600, 700), Vector3(300, 0.1, -380))
	Stage.hills(self, 700.0, 110.0, Color("#6f8f66"), 7, "mar", PI * 0.17)
	if kind == "aguas":
		Stage.stand(self, Vector3(-60, 0.2, -32), Vector3(60, 0.2, -32), 12, {"inv": true})
		var t: Array = []
		for i in 50:
			t.append(Vector3(-250 + i * 11, 0.1, -36 - (i * 7) % 20 if absf(-250 + i * 11) > 66 else -58 - (i * 7) % 20))
		Stage.trees(self, t, "palmeira", 3)
		Stage.skyline(self, Vector3(60, 0, -190), 460, 34, 6)


func _buoys(c: Curve3D) -> void:
	var L := c.get_baked_length()
	var i := 0
	var s := 30.0
	while s < L - 10:
		var t := Venues.road_xf(c, s)
		for sg: float in ([-1.0] if i % 3 else [-1.0, 1.0]):
			var n := Veleiros.boia(Hud.CORAL if i % 2 else Hud.GOLD, 0.72, 1.75)
			add_child(n)
			n.position = t * Vector3(sg * 6.2, -0.28, 0)
			n.rotation = Vector3(0.05 * sin(s), s, 0.05 * cos(s * 1.7))
		s += 24.0
		i += 1
	if kind == "aguas":
		var e := Venues.road_xf(c, L - 22.0)
		var g := Build.new()
		g.color(Hud.CORAL, 0.6)
		for sg: float in [-1.0, 1.0]:
			# colunas infladas em pé nos flutuadores, com as cintas que seguram o pórtico
			g.color(Hud.CORAL, 0.55).mat("vinil")
			g.rbox(Vector3(sg * 5.0, 1.35, 0), Vector3(1.05, 3.4, 1.05), 0.34, Basis.IDENTITY, 6)
			g.color(Color("#e9ecf0"), 0.6).mat("plastico")
			g.rbox(Vector3(sg * 9.0, 0.08, 0), Vector3(8.0, 0.46, 3.0), 0.10, Basis.IDENTITY, 3)
			g.color(Color("#1b2244"), 0.8).mat("borracha")
			for k in 9:
				g.box(Vector3(sg * (5.4 + k * 0.9), 0.315, 0), Vector3(0.03, 0.012, 2.8))
			g.color(Color("#1b1d23"), 0.8).mat("tecido")
			for z: float in [-1.35, 1.35]:
				g.cyl(Vector3(sg * 5.0, 2.7, 0.45 * signf(z)), Vector3(sg * 7.2, 0.31, z), 0.012, 5)
		g.color(Hud.CORAL, 0.55).mat("vinil")
		g.rbox(Vector3(0, 3.2, 0), Vector3(11.05, 1.25, 1.05), 0.34, Basis.IDENTITY, 6)
		var n := g.node()
		n.transform = e
		add_child(n)
		for sg: float in [-1.0, 1.0]:
			Stage.label(n, "CHEGADA", Vector3(0, 3.2, 0.52 * sg), 0.9, Color.WHITE, Vector3(0, 0 if sg > 0 else 180, 0))


func _gates(c: Curve3D, s0: float, s1: float) -> void:
	Venues.arch(self, Venues.road_xf(c, s0), "LARGADA", 11.0, Hud.TEAL)
	Venues.arch(self, Venues.road_xf(c, s1), "CHEGADA", 11.0, Hud.CORAL)


func _derny() -> void:
	motor = Node3D.new()
	add_child(motor)
	var b := Gear.bike("pista", Color("#22252d"))
	motor.add_child(b)
	var g := Build.new()
	g.color(Color("#e8b020"), 0.35)
	g.box(Vector3(0, 0.55, 0.12), Vector3(0.24, 0.3, 0.4))
	motor.add_child(g.node())
	var p := Person.create("USA", "m", "tecnico", rng)
	var a := Cast.make(p, "arbitro")
	motor.add_child(a)
	guide = a
	a.set_rig(Rider.cycle(a, 0.2, "pista", 0.0, 0.34), 0.0)
	Gear.spin(b, "pista", 0.0, 0.2)
	a.set_process(false)
	a.advance(0.0)
	Gear.helmet(a, "bike", Color("#22252d"))


## Caminho: posição a s metros da etapa, x metros para a direita do centro.
func _xf(st: int, s: float, x: float) -> Transform3D:
	var e: Dictionary = stages[st]
	if e.has("pista"):
		# O percurso extra da raia externa já entra em ds. Mudar de
		# raia tem de preservar a posição em relação à linha de chegada.
		var track := Venues.oval_point(s, Venues.TL, (400.0 - 4.0 * Venues.TL) / TAU)
		track.origin -= track.basis.x * x
		return track
	if e.has("velo"):
		return Venues.velo_xf(s, 0.35 + x)
	var t := Venues.road_xf(e["c"], s + float(e["s0"]))
	t.origin -= t.basis.x * x
	return t


func _curv(st: int, s: float) -> float:
	var a := _xf(st, s, 0).basis.z
	var b := _xf(st, s + 3.0, 0).basis.z
	return a.signed_angle_to(b, Vector3.UP) / 3.0


func _intro_cam(u: float) -> void:
	var c := _xf(0, float(run[me]["s"]) if not run.is_empty() else 0.0, 0)
	cam.to(c * Vector3(lerpf(4.5, 2.6, u), lerpf(2.8, 1.6, u), lerpf(9.0, 5.5, u)), c * Vector3(0, 0.9 if stages[0]["modo"] != "swim" else 0.1, 0), 44, 3.0)


func _play() -> void:
	set_t = rng.randf_range(1.2, 2.0)
	hud.say("PREPARAR", "", Hud.WHITE, 1.1)


func total_done(r: Dictionary) -> float:
	var d := 0.0
	for k in int(r["st"]):
		d += float(stages[k]["L"])
	return d + float(r["s"])


func total_len() -> float:
	var d := 0.0
	for s: Dictionary in stages:
		d += float(s["L"])
	return d


func _tick(dt: float) -> void:
	if state == "prontos":
		set_t -= dt
		if set_t <= 0.0:
			state = "prova"
			gun = 0.0
			Sfx.play("tiro" if kind != "aguas" else "buzina")
			hud.say("JÁ!", "", Hud.GOLD, 0.7)
	else:
		gun += dt
		var order := range(people.size())
		order.sort_custom(func(a: int, b: int) -> bool: return total_done(run[a]) > total_done(run[b]))
		# Todos enxergam o mesmo instante do pelotão, mesmo quem está
		# atrás e seria atualizado depois da roda que está seguindo.
		for r: Dictionary in run:
			r["start"] = Vector3(r["s"], r["x"], r["v"])
			r["stage"] = r["st"]
		for i: int in order:
			_move(i, dt)
			_place(i, dt)
		if motor != null:
			_motor(dt)
		var u := clampf(total_done(run[me]) / total_len(), 0, 1)
		hype_base = 0.25 + 0.6 * smoothstep(0.7, 1.0, u)
		var pl: int = order.find(me) + 1
		if pl < last_place and u > 0.75 and pl <= 3:
			cheer(0.5)
		last_place = pl
		_sea_dt = dt
		_water()
		if float(run[me]["done"]) > 0.0 and gun * clockK > float(run[me]["done"]) + 4.0 * clockK:
			Sfx.stop_loops()
			finish(_order(true), 1.2)
		if stages[int(run[me]["st"])]["modo"] == "bike":
			Sfx.loop("roda", 0.08 + 0.02 * float(run[me]["v"]), 0.6 + 0.04 * float(run[me]["v"]))
		else:
			Sfx.loop("roda", 0.0)
	_cams()


## O resultado saiu, o pelotão não some: quem vinha atrás completa e quem chegou perde velocidade e reage.
func _after(dt: float) -> void:
	super._after(dt)
	if state != "prova" or not Sport.draw_anim:
		return
	gun += dt
	for i in people.size():
		var r: Dictionary = run[i]
		if r.has("place"):
			_move(i, dt)
		else:
			r["s"] = minf(float(r["s"]) + float(r["v"]) * dt, float(stages[int(r["st"])]["L"]) + 60.0)
		_place(i, dt)
	_sea_dt = dt
	_water()


## Resposta lateral por modalidade. Ao soltar o direcional o atleta
## freia sem inverter o passo, mesmo com uma leitura a 30 Hz.
static func lateral_step(mode: String, speed: float, target: float, dt: float) -> Vector2:
	var rate := 5.4 if mode == "run" else (3.85 if mode == "bike" else 3.35)
	if is_zero_approx(target):
		rate *= 1.42
	var final_speed := lerpf(speed, target, 1.0 - exp(-rate * dt))
	return Vector2(target * dt + (speed - final_speed) / rate, final_speed)


func _move(i: int, dt: float) -> void:
	var r: Dictionary = run[i]
	if float(r["done"]) > 0.0:
		r["v"] = maxf(1.0 if not r.has("fim_t") or stages[int(r["st"])]["modo"] == "bike" else 0.0, float(r["v"]) - dt * (1.6 if kind != "keirin" else 0.8))
		r["s"] += float(r["v"]) * dt
		return
	if float(r["wait"]) > 0.0:
		r["wait"] -= dt
		r["v"] = 0.0
		if i == me and trans_q < 0.0 and Ctl.hit("a"):
			trans_q = clampf(1.0 - absf(float(r["wait"]) - 0.7) / 0.7, 0, 1)
			hud.pop("TROCA PERFEITA" if trans_q > 0.75 else "BOA TROCA", Hud.TEAL if trans_q > 0.75 else Hud.GOLD)
			r["wait"] = lerpf(float(r["wait"]), 0.0, trans_q)
		return
	var st := int(r["st"])
	var S: Dictionary = stages[st]
	var M: Dictionary = INFO[S["modo"]]
	var Vc := float(S["V"]) * float(r["c"]) * (byd(1.02, 1.0, 0.985) * (1.006 if kind == "keirin" else 1.0) if i == me else 1.0)
	Vc *= float(r["legs"][st])
	var u := _work(r)
	var grade := _xf(st, float(r["s"]), 0).basis.z.y if kind == "estrada" else 0.0
	var gap: float = M["gap"]
	var here: Vector3 = r["start"]
	var ahead := 99.0
	var ahead_v := 0.0
	var ahead_x := 0.0
	var shelter := 0.0
	for other: Dictionary in run:
		if other["stage"] != st or float(other["wait"]) > 0.0 or float(other["done"]) > 0.0:
			continue
		var near: Vector3 = other["start"]
		var g := near.x - here.x
		var side := absf(near.y - here.y)
		if g <= 0.0 or g > gap * 3.4 or side > 1.0:
			continue
		if side < 0.59 and g < ahead:
			ahead = g
			ahead_v = near.z
			ahead_x = near.y
		# Atrás da roda o ar volta aos poucos. Dois líderes não
		# duplicam a proteção e correr lado a lado não dá desconto.
		var wake := smoothstep(0.25, 0.88, g / gap) * (1.0 - smoothstep(1.1, 3.2, g / gap))
		shelter = maxf(shelter, wake * (1.0 - smoothstep(0.16, 0.90, side)))
	var saving := shelter * (1.0 - float(M["draft"])) * smoothstep(0.1, 0.84, here.z / Vc)
	saving *= float(r["draft_k"]) * (1.0 - 0.63 * smoothstep(0.01, 0.09, grade))
	r["saving"] = saving
	r["dr"] = saving > 0.015
	r["grade"] = grade
	var sprint := 0.0
	if i == me:
		r["eff"] = clampf(float(r["eff"]) + Ctl.dir.y * dt * 0.45, 0.0, 1.0)
		r["wx"] = Ctl.dir.x * float(M["side"])
		if Ctl.held("a") and float(r["E"]) > 0.02:
			sprint = 1.0
	else:
		if gun >= float(r["decide"]):
			_brain(r, u, ahead, ahead_v, ahead_x)
		r["eff"] = move_toward(float(r["eff"]), float(r["target"]), dt * 0.45)
		r["wx"] = clampf((float(r["lane"]) - here.y) * 2.0, -float(M["side"]), float(M["side"]))
		sprint = float(r["sp"])
	r["sprint"] = move_toward(float(r.get("sprint", 0.0)), sprint, dt * 1.4)
	var effort := athlete_plan(i)
	var want := Vc * (0.90 + 0.14 * float(r["eff"]) + (0.095 + 0.035 * effort) * float(r["sprint_k"]) * float(r["sprint"]))
	if float(r["E"]) <= 0.02:
		want = minf(want, Vc * 0.9)
	if S["modo"] == "bike":
		want *= clampf(1.0 - grade * (3.6 if grade > 0 else 2.2), 0.45, 1.5)
	if gun < 8.0 and st == 0:
		want *= 1.03
	var paced := kind == "keirin" and motor_s <= 700.0
	if paced:
		want = minf(want, _motor_v() + (motor_s - 2.4 - here.x) * 0.9)
	# não atravessa quem está à frente
	if ahead < gap * 1.45:
		want = minf(want, ahead_v + (ahead - gap) * 1.45)
	var acc := 1.1 if S["modo"] == "run" else (0.75 if S["modo"] == "bike" else 0.8)
	r["v"] = maxf(0.3, lerpf(float(r["v"]), want, 1.0 - exp(-dt * acc)))
	# gasto: cresce com o cubo da velocidade em relação à crítica
	var rel := float(r["v"]) / Vc
	if S["modo"] == "bike":
		rel /= clampf(1.0 - grade * (3.6 if grade > 0 else 2.2), 0.45, 1.5)
	var cost := pow(rel, 3.0) * (1.0 - saving)
	cost *= 1.0 + 0.025 * effort
	if gun > 3.0:
		var burn := (cost - 0.87) * (float(r["cost"]) if cost > 0.87 else 1.0)
		r["E"] = clampf(float(r["E"]) - dt * burn / (0.15 * T), 0.0, 1.0)
		_fad[i] = 1.0 - float(r["E"])
	var lim := float(S["w"]) * 0.5
	var lo := -lim
	var hi := lim
	if S.has("pista") or S.has("velo"):
		lo = 0.0
		hi = float(S["w"])
	var lateral := lateral_step(S["modo"], float(r["gx"]), float(r["wx"]), dt)
	r["gx"] = lateral.y
	r["x"] = clampf(float(r["x"]) + lateral.x, lo, hi)
	# O contato absorve a componente que iria atravessar o vizinho.
	# A correção perde força à medida que os corpos se afastam.
	for j in people.size():
		var neighbor: Vector3 = run[j]["start"]
		if j != i and int(run[j]["stage"]) == st and absf(neighbor.x - here.x) < gap * 0.8:
			var dx := float(r["x"]) - neighbor.y
			if absf(dx) < 0.62:
				var normal := signf(dx) if dx != 0.0 else (1.0 if i > j else -1.0)
				var overlap := 0.62 - absf(dx)
				var correction := minf(0.95 * dt, overlap * 0.5 * (1.0 - exp(-dt * 19.0)))
				r["x"] = clampf(float(r["x"]) + normal * correction, lo, hi)
				if float(r["gx"]) * normal < 0.0:
					r["gx"] *= exp(-dt * 24.0)
	if (float(r["x"]) <= lo and float(r["gx"]) < 0.0) or (float(r["x"]) >= hi and float(r["gx"]) > 0.0):
		r["gx"] = 0.0
	var ds := float(r["v"]) * dt
	if S.has("pista") or S.has("velo"):
		var k := absf(_curv(st, float(r["s"])))
		ds /= 1.0 + k * float(r["x"]) * (1.0 if S.has("pista") else 0.75)
	if paced:
		ds = minf(ds, maxf(0.0, motor_s + _motor_v() * dt - 2.2 - here.x))
	r["s"] += ds
	if float(r["s"]) >= float(S["L"]):
		if st < stages.size() - 1:
			r["st"] = st + 1
			r["s"] = 0.0
			r["wait"] = 1.6
			r["decide"] = 0.0
			r["pass"] = -1.0
			r["attack"] = -1.0
			r["sprint"] = 0.0
			r["gx"] = 0.0
			r["x"] = clampf((i % 4 - 1.5) * 1.3, -3, 3)
			if i == me:
				trans_q = -1.0
				hud.say(str(stages[st + 1]["nome"]), "Aperte {a} quando o anel fechar".replace("{a}", Ctl.label("a")), Hud.GOLD, 1.5)
		else:
			r["done"] = (gun - (float(r["s"]) - float(S["L"])) / maxf(1.0, float(r["v"]))) * clockK
			_crossed(i)


## Reserva pelo tempo de cada trecho. Um metro de nado toma mais
## tempo que um de pedal. No keirin o ataque começa com a saída da moto.
func _work(r: Dictionary) -> float:
	var stage: Dictionary = stages[int(r["st"])]
	if kind == "keirin":
		return clampf((float(r["s"]) - 700.0) / (float(stage["L"]) - 700.0), 0.0, 1.0)
	return clampf((float(stage["start_time"]) + float(r["s"]) / float(stage["V"])) / T, 0.0, 1.0)


## Escolhe o lado da ultrapassagem sem fechar quem vem mais rápido.
func _passing_line(r: Dictionary, center: float, lo: float, hi: float, gap: float) -> float:
	var here: Vector3 = r["start"]
	var best := INF
	var line := here.y
	for sign_x: float in [-1.0, 1.0]:
		var lane := clampf(center + sign_x * 1.03, lo, hi)
		if absf(lane - center) < 0.76:
			continue
		var score := absf(lane - here.y) + (lane * 0.4 if lo >= 0.0 else absf(lane) * 0.10)
		for other: Dictionary in run:
			if other["stage"] != r["stage"] or is_same(other, r):
				continue
			var q: Vector3 = other["start"]
			var delta := q.x - here.x + (q.z - here.z) * 0.75
			if absf(q.y - lane) < 0.78 and absf(delta) < 1.8 * gap:
				score += 5.0 - absf(delta) / gap
		if score < best:
			line = lane
			best = score
	return line


func _brain(r: Dictionary, u: float, ahead: float, ahead_v: float, ahead_x: float) -> void:
	var st := int(r["st"])
	var stage: Dictionary = stages[st]
	var M: Dictionary = INFO[stage["modo"]]
	var gap := float(M["gap"])
	var V := float(stage["V"])
	var here: Vector3 = r["start"]
	var bold := float(r["bold"])
	var energy := float(r["E"])
	var left := 1.0 - u
	var track := stage.has("pista") or stage.has("velo")
	var hi := float(stage["w"]) * (1.0 if track else 0.5)
	var lo := 0.0 if track else -hi
	r["decide"] = gun + (0.39 - 0.17 * bold) * byd(1.18, 1.0, 0.85)
	if kind == "keirin" and motor_s <= 700.0:
		r["target"] = 0.62
		r["lane"] = 0.58
		r["sp"] = 0.0
		return
	# Procura uma roda acessível. A linha de dentro poupa distância
	# nas curvas, mas uma roda logo à frente pode valer o desvio.
	var lane := 0.34 if track else clampf(here.y, -1.6, 1.6)
	var lead := 0.0
	var closing := 0.0
	var best := 4.3
	for other: Dictionary in run:
		if other["stage"] != st or float(other["done"]) > 0.0 or float(other["wait"]) > 0.0:
			continue
		var q: Vector3 = other["start"]
		var delta := q.x - here.x
		if delta < 0.65 * gap:
			continue
		if delta > lead:
			lead = delta
			closing = q.z - here.z
		var lateral := absf(q.y - here.y)
		if delta > 4.5 * gap or lateral > 2.2:
			continue
		var score := delta / gap + lateral * 1.12 + (q.y * 0.46 if track else 0.0) + 3.0 * maxf(0.0, here.z - q.z) / V
		if score < best:
			lane = q.y
			best = score
	# Uma fuga pede resposta mais arriscada quando já falta pouco.
	# Sem roda à frente, o perfil original ainda orienta o ataque.
	var decision := decide(int(r["i"]), {"placar": -minf(1.0, lead / (V * 4.0)), "resta": left})
	bold = clampf(bold + 0.35 * (float(decision["agr"]) - 0.5), 0.0, 1.0)
	var reserve := energy - left
	var effort := 0.565 + reserve * 2.48 + (bold - 0.5) * 0.082
	var climb := smoothstep(0.018, 0.079, float(r["grade"]))
	var descent := smoothstep(0.016, 0.072, -float(r["grade"]))
	var chasing := lead > 2.65 * gap and closing > -0.012 * V
	if chasing:
		effort += clampf(lead / (V * 5.5), 0.0, 0.19) * smoothstep(-0.15, 0.03, reserve)
	effort += climb * (0.035 + 0.16 * bold) - descent * 0.19
	if kind == "triatlo" and st < 2:
		var meters := float(stage["L"]) - here.x
		effort += (0.14 if st == 0 else -0.15) * (1.0 - smoothstep(0.0, 5.0 * V, meters))
	# Fuga no trecho preferido ou resposta a um líder que abriu distância.
	# Os mais pacientes guardam a reserva para os últimos metros.
	var window := 0.62 - 0.32 * bold
	var kick := u >= float(r["surge"]) and energy > left * 1.10 + 0.020
	if kind == "keirin":
		kick = u > 0.55 - 0.27 * bold and energy > 0.06
	var attack := (bold > 0.57 and u > window and u < window + 0.08) or (climb > 0.55 and bold > 0.51)
	var counter := chasing and closing > 0.018 * V and lead < V * 2.0 and u > 0.28
	if (attack or counter) and not kick and reserve > -0.025 and gun > float(r["recover"]) and descent < 0.3:
		r["attack"] = gun + 1.65 + 1.65 * bold
		r["recover"] = gun + 12.0 + 6.0 * (1.0 - bold)
	var move := kick or gun < float(r["attack"])
	r["sp"] = 1.0 if move and energy > 0.025 else 0.0
	if move:
		effort = maxf(effort, 0.85)
	elif bool(r["dr"]) and ahead < 1.4 * gap and not chasing:
		effort = minf(effort, 0.69)
	r["target"] = clampf(effort, 0.13, 1.0)
	# Mantém a linha durante a passagem para não oscilar entre rodas.
	if gun < float(r["pass"]):
		return
	if ahead < 1.95 * gap and (move or here.z > ahead_v + 0.025 * V or (energy > left + 0.12 and u > 0.55)):
		lane = _passing_line(r, ahead_x, lo, hi, gap)
		r["pass"] = gun + 1.15
	r["lane"] = clampf(lane, lo, hi)


func _motor_v() -> float:
	var Vm := float(stages[0]["V"])
	return lerpf(Vm * 0.74, Vm * 0.96, clampf(motor_s / 650.0, 0, 1))


func _motor(dt: float) -> void:
	motor_s += _motor_v() * dt
	if motor_s > 700.0 and motor.visible:
		motor.set_meta("sai", float(motor.get_meta("sai", 0.0)) + dt)
		if float(motor.get_meta("sai")) < 0.05:
			hud.say("PISTA LIVRE", "Duas voltas e meia até o fim", Hud.GOLD, 1.6)
			Sfx.play("sino")
	var off := float(motor.get_meta("sai", 0.0))
	motor.transform = _xf(0, motor_s, 0.4 - minf(off * 1.6, 3.0))
	if off > 3.0:
		motor.visible = false
	elif Sport.draw_anim:
		var phase := motor_s * 0.1
		Gear.spin(motor.get_child(0), "pista", motor_s, phase)
		guide.set_rig(Rider.cycle(guide, phase, "pista", 0.0, 0.34))
		guide.advance(dt)


func _crossed(i: int) -> void:
	var pos := 0
	for r: Dictionary in run:
		if float(r["done"]) > 0.0:
			pos += 1
	run[i]["place"] = pos
	note("chega %d" % pos)
	if pos == 1:
		cheer(1.0)
	if i == me:
		hud.say("%dº LUGAR" % pos, Sport.fmt_time(run[me]["done"], 2 if clockK < 1.5 else 0), Hud.GOLD if pos <= 3 else Hud.WHITE, 2.8)


func _place(i: int, dt: float) -> void:
	var r: Dictionary = run[i]
	var st := int(r["st"])
	var S: Dictionary = stages[st]
	var n: Node3D = r["n"]
	var t := _xf(st, float(r["s"]), float(r["x"]))
	n.visible = st == int(run[me]["st"])
	n.transform = t
	if not Sport.draw_anim or not n.visible:
		return
	var a := ath[i]
	var v := float(r["v"])
	# A água continua na pele e na malha depois da transição do triatlo.
	if str(stages[0]["modo"]) == "swim":
		var wet := 1.0 if st == 0 else float(r.get("water",1.0))*exp(-dt*(0.013+v*0.0024))
		r["water"] = wet
		if absf(wet-float(a.body.get("cloth_water",0.0))) > 0.02:
			a.set_wetness(wet)
	_troca(r, a, str(S["modo"]) == "swim")
	match S["modo"]:
		"run":
			if S.has("c"):
				n.basis = Basis(Vector3.UP, atan2(t.basis.z.x, t.basis.z.z))
			if r.has("bike"):
				(r["bike"] as Node3D).visible = false
				(r["hel"] as Node3D).visible = false
				a.grip = [0.3, 0.3]
			if float(r["done"]) > 0.0 and not a.reacting() and v < 4.5:
				a.celebrate(int(r.get("place", 9)), people.size(), 0.95)
			a.run_at(v)
			a.hip_turn = Quaternion(Vector3.FORWARD, clampf(_curv(st, float(r["s"])) * v * v / 9.8, -0.25, 0.25) * -1.0)
		"bike":
			(r["bike"] as Node3D).visible = true
			(r["hel"] as Node3D).visible = true
			var sp := float(r.get("sprint", 0.0))
			var grade := t.basis.z.y
			r["ph"] += v * dt / (7.2 if kind != "keirin" else 7.9) / clampf(1.0 - grade * 3.0, 0.5, 1.3)
			var stand := clampf(sp + clampf(grade * 8.0 - 0.3, 0, 0.8), 0, 1)
			var pedala := Rider.cycle(a, float(r["ph"]), r["bk"], stand * (0.8 if kind != "keirin" else 0.45), 0.5 + 0.5 * float(r["eff"]))
			if float(r["done"]) > 0.0 and r.has("place"):
				r["fim_t"] = float(r.get("fim_t", 0.0)) + dt
				var pl := int(r["place"])
				Rider.chegada(a, pedala, float(r["fim_t"]), 1.0 if pl == 1 else (0.5 if pl <= 3 else -0.5))
			a.set_rig(pedala, 0.3)
			Gear.spin(r["bike"], r["bk"], float(r["s"]), float(r["ph"]))
			var lean := 0.0
			if not S.has("velo"):
				lean = -clampf(_curv(st, float(r["s"])) * v * v / 9.8, -0.5, 0.5)
			n.basis = t.basis * Basis(Vector3.BACK, lean - float(r["gx"]) * -0.05 + stand * 0.09 * sin(TAU * float(r["ph"])))
		"swim":
			if r.has("bike"):
				(r["bike"] as Node3D).visible = false
				(r["hel"] as Node3D).visible = false
			r["ph"] += dt * (0.62 + 0.22 * float(r["eff"]) + 0.2 * float(r.get("sprint", 0.0)))
			n.position.y = (sea.h(n.position.x, n.position.z) - 0.045 if sea != null else -0.045 + sin(gun * 1.6 + i) * 0.03)
			if sea != null and v > 0.8 and (i == me or i % 2 == 0):
				sea.foam(t * Vector3(0, 0, -0.9), 0.8, 0.5)
			var ph := float(r["ph"])
			if float(r["done"]) > 0.0 and v < 1.4 and r.has("place"):
				# depois do pórtico o nadador para, fica em pé na água e olha em volta
				r["fim_t"] = float(r.get("fim_t", 0.0)) + dt
				r["v"] = maxf(0.0, v - dt)
				var pl := int(r["place"])
				a.set_rig(Moves.boia(float(r["fim_t"]), 1.0 if pl == 1 else (0.6 if pl <= 3 else -0.4), a.hip_h / 0.95, i * 0.37), 0.45 if float(r["fim_t"]) < 0.3 else 0.1)
			else:
				a.set_rig(Moves.crawl(ph, 0.8, maxf(0.0, sin(TAU * ph / 2.0)) if fposmod(ph, 2.0) > 1.0 else 0.0), 0.3)
			var f: GPUParticles3D = fx[i]
			f.emitting = v > 0.8
			f.position = t * Vector3(0, 0.05, -0.75)
	if S["modo"] != "swim" and fx.size() > i:
		(fx[i] as GPUParticles3D).emitting = false


func _water() -> void:
	if sea != null:
		var fp: Vector3 = A().global_position if not ath.is_empty() else Vector3.ZERO
		sea.step(_sea_dt, fp)
		return
	if water == null or not Sport.draw_anim or stages[int(run[me]["st"])]["modo"] != "swim":
		return
	var w := PackedVector4Array()
	for i in people.size():
		if w.size() >= 15:
			break
		var p := _xf(int(run[i]["st"]), float(run[i]["s"]) - 1.0, float(run[i]["x"])).origin
		w.append(Vector4(p.x, p.z, 0.75, 0.7))
	water.set_shader_parameter("wakes", w)
	water.set_shader_parameter("n_wakes", w.size())


func _cams() -> void:
	var r: Dictionary = run[me]
	var st := int(r["st"])
	var S: Dictionary = stages[st]
	var c := _xf(st, float(r["s"]), float(r["x"]))
	if S.has("velo"):
		# A lente usa a curva real do velódromo. Uma tangente fixa
		# atravessava o lado elevado da pista na saída da reta.
		var meters := float(r.s)
		var ready := state == "prontos" or float(r.done) > 0.0
		var ahead := 6.4 if ready else -7.4
		var rail := Venues.velo_xf(meters+ahead,0.10)
		var offset := Vector3(rail.basis.x.x,0,rail.basis.x.z).normalized()
		var eye := rail.origin+offset*(2.8 if ready else 1.0)
		eye.y = maxf(3.65,c.origin.y+2.55)
		var front := Venues.velo_xf(meters+(0.0 if ready else 3.1),0.35+float(r.x))
		var target := front.origin+Vector3.UP*0.96
		var lens := 42.0 if ready else 50.0+4.0*float(r.get("sprint",0.0))
		if state == "prova" and gun <= 0.0001:
			cam.cut(eye,target,lens)
		else:
			cam.to(eye,target,lens,6.8)
		return
	if state == "prontos":
		cam.to(c * Vector3(2.4, 1.7, 5.2), c * Vector3(0, 0.9 if S["modo"] != "swim" else 0.1, 0), 44, 2.5)
		return
	var cb := Transform3D(Basis(Vector3.UP, atan2(c.basis.z.x, c.basis.z.z)), c.origin)
	var bk := {"run": [-5.6, 2.5, 5.0, 1.0], "bike": [-6.4, 2.6, 8.0, 0.9], "swim": [-5.6, 3.0, 4.5, 0.0]}[S["modo"]] as Array
	if float(r["done"]) > 0.0:
		cam.to(cb * Vector3(2.0, 1.7, 5.4), cb * Vector3(0, 1.1 if S["modo"] != "swim" else 0.1, 0), 40, 2.0)
	else:
		var sp := float(r.get("sprint", 0.0))
		cam.to(cb * Vector3(-1.0 if not S.has("pista") else -1.6, float(bk[1]), float(bk[0])), cb * Vector3(0, float(bk[3]), float(bk[2])), 50 + 7 * sp, 6.0)


func _order(final := false) -> Array:
	var rows: Array = []
	var lead := 0.0
	for r: Dictionary in run:
		lead = maxf(lead, total_done(r))
	var best := 1e9
	for i in people.size():
		var r: Dictionary = run[i]
		if final and float(r["done"]) < 0.0:
			r["done"] = (gun + (total_len() - total_done(r)) / maxf(float(stages[-1]["V"]) * 0.8, float(r["v"]))) * clockK
		if float(r["done"]) > 0.0:
			best = minf(best, float(r["done"]))
	for i in people.size():
		var r: Dictionary = run[i]
		var dn := float(r["done"]) > 0.0
		var g := lead - total_done(r)
		rows.append({"p": people[i], "valor": float(r["done"]) if dn else 1e6 - total_done(r), "txt": Sport.fmt_time(r["done"], 2 if clockK < 1.5 else 0) if dn else ("+%s m" % Sport.num(g, 0) if g > 0.6 else "")})
	return Sport.rank(rows, true)


func _hud(h: Hud) -> void:
	if phase == "intro":
		return
	var r: Dictionary = run[me]
	var st := int(r["st"])
	var S: Dictionary = stages[st]
	var d := clampf(float(r["s"]), 0, float(S["L"])) * float(S["K"])
	var Ltot := float(S["L"]) * float(S["K"])
	var sub := ("%s de %s km" % [Sport.num(d / 1000.0, 1), Sport.num(Ltot / 1000.0, 1)]) if Ltot > 1600 else "%d m de %d" % [int(d), int(round(Ltot))]
	h.clock(Sport.fmt_time(maxf(0.0, gun * clockK if float(r["done"]) < 0.0 else float(r["done"])), 1 if clockK < 1.5 else 0), sub)
	if state == "prontos":
		return
	h.board(str(S.get("nome", ev["prova"])), _order(), 48.0, 48.0, 10)
	h.bar(Rect2(h.W - 348, 168, 300, 10), total_done(r) / total_len(), Hud.CORAL)
	if float(r["done"]) > 0.0:
		return
	if float(r["wait"]) > 0.0:
		h.ring(1.0 - (float(r["wait"]) - 0.7) / 0.9, absf(float(r["wait"]) - 0.7) < 0.17, "a", "TROQUE")
		return
	var y := h.H - 150.0
	var x := h.W * 0.5 - 330
	h.slab(Rect2(x - 30, y - 36, 720, 84), Color(Hud.NAVY, 0.84), 20)
	h.bar(Rect2(x, y + 8, 300, 22), float(r["E"]), Hud.TEAL if float(r["E"]) > 0.3 else Hud.CORAL, Vector2(-1, -1), Vector2(-1, -1), "Energia")
	h.bar(Rect2(x + 350, y + 8, 300, 22), float(r["eff"]), Hud.GOLD, Vector2(-1, -1), Vector2(-1, -1), "Esforço")
	# marca de quanto falta: energia ideal
	var ideal := 1.0 - _work(r)
	h.draw_rect(Rect2(x + 300 * ideal - 2, y + 2, 4, 34), Hud.WHITE)
	var tip := "VÁCUO  −%d%%" % roundi(100.0 * float(r.get("saving", 0.0))) if r["dr"] else ""
	var slope := float(r.get("grade", 0.0))
	if absf(slope) >= 0.015:
		tip += ("   ·   " if tip != "" else "") + ("SUBIDA " if slope > 0.0 else "DESCIDA ") + "%d%%" % roundi(100.0 * absf(slope))
	if tip != "":
		h.text(Vector2(h.W * 0.5, y - 62), tip, 28, Hud.TEAL, "destaque", 0, 6)
	h.hint("{up}{down} esforço  ·  {left}{right} muda de linha  ·  segure {a} para atacar", h.H - 50, 24)


func _bot(_dt: float) -> void:
	Ctl.bot_btn = {}
	Ctl.bot_dir = Vector2.ZERO
	if state != "prova" or float(run[me]["done"]) > 0.0:
		return
	var r: Dictionary = run[me]
	if float(r["wait"]) > 0.0:
		Ctl.bot_btn["a"] = float(r["wait"]) < 0.8
		return
	var left := 1.0 - _work(r)
	var want := clampf(0.55 + (float(r["E"]) - left * 0.98 - 0.02) * 3.0, 0.1, 1.0)
	Ctl.bot_dir.y = clampf((want - float(r["eff"])) * 6.0, -1, 1)
	Ctl.bot_btn["a"] = left < 0.13 and float(r["E"]) > 0.03
	var lane := 0.4 if stages[int(r["st"])].has("pista") or stages[int(r["st"])].has("velo") else 0.0
	for j in people.size():
		var g := float(run[j]["s"]) - float(r["s"])
		if j != me and int(run[j]["st"]) == int(r["st"]) and g > 0 and g < 3.0 and left < 0.25 and absf(float(run[j]["x"]) - float(r["x"])) < 0.9:
			lane = float(run[j]["x"]) + 1.2
	Ctl.bot_dir.x = clampf((lane - float(r["x"])) * 1.2, -1, 1)
