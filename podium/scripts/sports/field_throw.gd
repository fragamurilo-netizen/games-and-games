extends FieldEvent
## Arremesso de peso e lançamentos de disco, martelo e dardo.
## Cada prova tem a sua técnica; o voo é física (FieldFly) e as faltas são as do regulamento:
## pisar fora do círculo ou da linha, cair fora do setor, bater na gaiola, dardo que cai chapado.
## Formato: 3 tentativas para os 8, os 4 melhores fazem mais 3 em ordem invertida (final encurtada).

const C := {
	# ângulo de referência, origem x, arcos do setor, raio de medição, meio ângulo do setor, altura da soltura
	"peso": {"ang": 39.0, "x": -22.0, "marks": [10, 15, 20, 25], "r": 1.0675, "half": 17.46, "h": 2.15},
	"disco": {"ang": 31.0, "x": -48.0, "marks": [40, 50, 60, 70], "r": 1.25, "half": 17.46, "h": 1.7},
	"martelo": {"ang": 42.0, "x": -48.0, "marks": [50, 60, 70, 80], "r": 1.0675, "half": 17.46, "h": 1.8},
	"dardo": {"ang": 35.0, "x": -48.0, "marks": [60, 70, 80, 90], "r": 8.0, "half": 14.48, "h": 2.0},
}
## Jeitos de tentar: o primeiro garante marca, o segundo arrisca.
## beats/f0/f1: ritmo; turns: voltas; vk: velocidade de soltura; dir: quanto o erro de ritmo abre a direção;
## bal: folga para ficar no círculo; om: giro do martelo na soltura; run/rate: corrida e subida do braço no dardo.
const MODES := {
	"peso": [
		{"n": "DESLIZE", "d": "Técnica linear: três apoios calmos. Segura, com um pouco menos de força.", "beats": 3, "f0": 1.5, "f1": 2.3, "vk": 0.968, "dir": 0.7, "bal": 1.7},
		{"n": "GIRO", "d": "Técnica rotacional: mais força, ritmo que acelera e pouco espaço para frear.", "beats": 6, "f0": 1.9, "f1": 3.4, "vk": 1.0, "dir": 1.25, "bal": 1.0}],
	"disco": [
		{"n": "CONTROLADO", "d": "Giro mais lento: sai reto e é fácil ficar no círculo.", "beats": 6, "f0": 1.8, "f1": 2.9, "vk": 0.972, "dir": 0.7, "bal": 1.7},
		{"n": "FORTE", "d": "Giro rápido: mais velocidade, mas qualquer erro manda para a rede.", "beats": 6, "f0": 2.0, "f1": 3.9, "vk": 1.0, "dir": 1.25, "bal": 1.0}],
	"martelo": [
		{"n": "3 VOLTAS", "d": "Menos velocidade, órbita mais lenta: a janela de soltura é maior.", "beats": 6, "f0": 1.5, "f1": 2.9, "turns": 3.0, "vk": 0.972, "om": 5.0},
		{"n": "4 VOLTAS", "d": "Velocidade máxima. A bola passa pela boca da gaiola num instante.", "beats": 8, "f0": 1.5, "f1": 3.6, "turns": 4.0, "vk": 1.0, "om": 6.6}],
	"dardo": [
		{"n": "CONTROLADA", "d": "Corrida mais curta e braço mais lento: fácil acertar ângulo e linha.", "beats": 99, "f0": 2.3, "f1": 3.3, "vk": 0.972, "dir": 0.7, "run": 0.88, "rate": 42.0},
		{"n": "CHEIA", "d": "Corrida a toda: mais velocidade, o braço sobe depressa e a linha chega logo.", "beats": 99, "f0": 2.4, "f1": 3.8, "vk": 1.0, "dir": 1.25, "run": 1.0, "rate": 54.0}],
}
const TILT := 8.0                  # graus de inclinação extra do disco ou da ponta do dardo
const BAL_T := 0.42                # instante de firmar os pés depois de soltar

var kind := "peso"
var c: Dictionary
var md: Dictionary                 # jeito escolhido nesta tentativa
var mode_i := 0
var fem := false
var O := Vector3.ZERO              # centro do círculo (ou ponto do arco do dardo)
var Cn := Vector3.ZERO             # centro de medição
var st := ""
var q := 0.7
var beat := 0
var rh: Rhythm
var ang := 0.0
var ideal := 38.0
var charging := false
var st_t := 0.0
var dir_err := 0.0
var errs: Array = []               # erros de tempo das últimas batidas
var item: Node3D
var item_r: Node3D                 # implemento dos rivais
var chain: MeshInstance3D
var fly := 0.0
var from := Vector3.ZERO
var dist := 0.0                    # distância do implemento até a borda de medição
var turn := 0.0
var giro_p := 0.0                  # avanço do giro quando o ritmo acabou
var rx := 0.0                      # corrida do dardo
var rv := 0.0
var trail := Trail.new(0.09, Color(1, 1, 1, 0.7), 40)
var vmax := 20.0
var wind := Vector3.ZERO
var wind0 := Vector3.ZERO
var sock: Node3D
var tilt := 0
var fs: Dictionary = {}            # estado do voo
var facc := 0.0
var fault := ""                    # falta já cometida nesta tentativa
var bal := 0                       # 0 esperando, 1 firmou, -1 perdeu
var bal_w := 0.15
var cage_lim := PI
var hit_cage := false
var landed := false
var ump: Athlete
var ump_t := 0.0
var ump_side := 0
var lead_arc: MeshInstance3D
var my_arc: MeshInstance3D
var rv_i := -1                     # rival em cena
var rv_s: Dictionary = {}
var rv_t := 0.0
var rv_mark := -1.0
var rv_note := ""
var home: Array = []               # lugar de espera de cada atleta
var last_az := 0.0
var last_info := ""
var bot_e := 0.0                   # erro sorteado do robô


func _setup() -> void:
	kind = str(ev["p"]["tipo"])
	c = C[kind]
	fem = ev["sexo"] == "f"
	span = ev["p"]["faixa"]
	final_fmt = true
	wait_len = 2.4
	Venues.athletics(self, str(ev["p"].get("ceu", "dia")))
	O = Vector3(float(c["x"]), 0, 0)
	Cn = O - Vector3(float(c["r"]), 0, 0) if kind == "dardo" else O
	var r0 := float(c["r"])
	var L := float(c["marks"][-1]) + 8.0
	PropsCampo.sector(self, Cn, r0, float(c["half"]), c["marks"], L, kind != "peso")
	if kind == "dardo":
		# corredor de 30 m com arco de falta de raio 8 m e as abas de 75 cm
		Stage.ground(self, "tartan", Vector2(30, 4), O + Vector3(-15, 0.02, 0))
		Stage.lines(self, [["l", O.x - 30, -2, O.x - 0.25, -2], ["l", O.x - 30, 2, O.x - 0.25, 2], ["c", Cn.x, 0.0, 8.0, -14.48, 14.48],
			["l", O.x - 0.25, -2.75, O.x - 0.25, -2.0], ["l", O.x - 0.25, 2.0, O.x - 0.25, 2.75]], 0.07, Color.WHITE, 0.03)
		Stage.lines(self, [["l", O.x - 4.0, -2.2, O.x - 4.0, -1.8], ["l", O.x - 4.0, 1.8, O.x - 4.0, 2.2]], 0.05, Color.WHITE, 0.03)
	else:
		PropsCampo.circle(self, O, r0, kind == "peso")
		if kind in ["disco", "martelo"]:
			cage_lim = PropsCampo.cage(self, O, kind == "martelo")
	md = MODES[kind][0]
	_furniture()
	item = _make_item()
	item_r = _make_item()
	item_r.visible = false
	if kind == "martelo":
		chain = MeshInstance3D.new()
		chain.material_override = Build.material()
		add_child(chain)
	add_child(trail)
	var hm := float(c["ang"])
	vmax = FieldFly.speed_for(kind, fem, float(ev["p"]["max"]) + r0 - _lead(), hm, float(c["h"]), hm) * ({"dardo": 0.982, "martelo": 0.994, "disco": 0.986}.get(kind, 1.0) as float)
	var wa := rng.randf() * TAU
	wind0 = Vector3(cos(wa), 0, sin(wa)) * rng.randf_range(0.6, 3.4)
	wind = wind0
	for i in people.size():
		var p := _bench_base() + Vector3(-1.2 + (i % 4) * 0.85, 0, 1.3 + (i / 4) * 0.8)
		home.append(p)
		_send_home(i)
	item.visible = false
	if chain != null:
		chain.visible = false
	intro_len = 6.0


## Distância do centro de medição até o ponto de soltura, no eixo.
func _lead() -> float:
	return 1.3 if kind != "dardo" else 8.0 - 1.6


func _bench_base() -> Vector3:
	return O + (Vector3(-9.0, 0, -7.5) if kind in ["disco", "martelo"] else (Vector3(-12.0, 0, -6.5) if kind == "dardo" else Vector3(-5.5, 0, -6.5)))


func _send_home(i: int) -> void:
	var a := ath[i]
	var yaw := PI * 0.5 + 0.5 - 0.25 * (i % 3)
	if phase != "intro":
		leave_mark(i, home[i], yaw, _door(0.4))
		return
	a.ik = {}
	a.layers = {}
	a.position = home[i]
	a.rotation.y = yaw
	a.play(["parado", "falando", "parado"][i % 3], {"blend": 0.0})


## Mobília da prova: juízes, bandeiras, medidor, placar de campo, suporte de implementos, banco, biruta e câmeras.
func _furniture() -> void:
	var b := Build.new()
	var cg := kind in ["disco", "martelo"]
	var half := deg_to_rad(float(c["half"]))
	var far := float(c["marks"][-2])
	var bb := _bench_base()
	Props.people(self, PropsCampo.athletes_area(b, Props.facing(bb, bb + Vector3(0.4, 0, 1)), 4.4).slice(0, 2), true, 31)
	# juiz de círculo sentado, do lado oposto à câmera
	var jc := O + (Vector3(1.2, 0, -6.6) if cg else (Vector3(-2.0, 0, -4.2) if kind == "dardo" else Vector3(0.4, 0, -3.4)))
	Props.people(self, [PropsCampo.judge_seat(b, Props.facing(jc, O))], true, 12)
	PropsCampo.rack(b, Props.facing(O + (Vector3(-7.0, 0, -3.2) if cg else (Vector3(-14.0, 0, -3.6) if kind == "dardo" else Vector3(-3.4, 0, -2.6))), O + Vector3(0, 0, 4)), kind)
	if kind != "dardo":
		PropsCampo.chalk(b, Props.xf(O + (Vector3(-6.2, 0, 2.6) if cg else Vector3(-2.6, 0, 1.9))))
	# medidor eletrônico e o operador, fora do setor
	var ep := Cn + Vector3(cos(half + 0.42), 0, -sin(half + 0.42)) * (9.0 + float(c["r"]) if kind != "peso" else 6.5)
	Props.people(self, [PropsCampo.edm(b, Props.facing(ep, Cn + Vector3(far, 0, 0)))], false, 4)
	# juízes de queda com a haste do prisma, perto de onde os implementos caem
	for sg: float in [-1.0, 1.0]:
		var jp := Cn + Vector3(cos(half + 0.07), 0, sg * sin(half + 0.07)) * (far + float(c["r"]) - 2.0)
		Props.people(self, [Props.facing(jp, Cn + Vector3(far, 0, 0))], false, 40 + int(sg))
		PropsCampo.prism_pole(b, jp + Vector3(0.6, 0, sg * 0.3))
		PropsCampo.cone(b, jp + Vector3(-3.0, 0, sg * 0.5))
	# mesa de oficiais e câmeras
	var tp := O + (Vector3(4.5, 0, -9.5) if cg else (Vector3(4.0, 0, -7.0) if kind == "dardo" else Vector3(5.0, 0, -6.2)))
	Props.people(self, Props.table(b, Props.facing(tp, O + Vector3(2, 0, 4)), 2.6, {"mon": 1}), true, 17)
	Props.people(self, [Props.tv_cam(b, Props.facing(O + (Vector3(8.5, 0, 6.5) if cg else Vector3(5.0, 0, 4.6)), O))], false, 6)
	Props.people(self, [Props.cam_tower(b, Props.facing(Cn + Vector3(far * 0.55, 0, -(far * 0.55 * tan(half) + 7.0)), Cn + Vector3(far * 0.7, 0, 0)), 2.0)], false, 8)
	for k in 4:
		PropsCampo.cone(b, O + Vector3(-1.5 - k * 1.2, 0, 5.2 if cg else 3.6))
	add_child(b.node())
	# placar de campo giratório: quem lança, tentativa e marca
	var sp := O + (Vector3(9.5, 0, -7.2) if cg else (Vector3(7.5, 0, -5.2) if kind == "dardo" else Vector3(6.2, 0, -4.2)))
	telas = PainelLed.placar_campo(self, Props.facing(sp, O + Vector3(-3.5, 0, 4.5)))
	_field_board(-1, "")
	sock = PropsCampo.windsock(self, O + (Vector3(12.0, 0, -9.0) if cg else Vector3(9.0, 0, -6.4)), 4.2)
	# recorde mundial marcado no setor
	if ev.has("rm"):
		var R := float(ev["rm"]) + float(c["r"])
		PropsCampo.record_tape(self, Cn + Vector3(cos(half) * R, 0, -sin(half) * R), Cn + Vector3(cos(half * 0.72) * R, 0, -sin(half * 0.72) * R), "RM " + Sport.num(float(ev["rm"])))
	# árbitro com as duas bandeiras
	var rr := RandomNumberGenerator.new()
	rr.seed = 91
	var fiscal := Person.create("USA", "f" if fem else "m", "tecnico", rr)
	fiscal["juiz"] = "campo"
	ump = Cast.make(fiscal, "arbitro")
	add_child(ump)
	ump.position = O + (Vector3(6.6, 0, -3.4) if cg else (Vector3(1.0, 0, -3.3) if kind == "dardo" else Vector3(2.4, 0, -2.3)))
	ump.rotation.y = atan2(O.x - 1.5 - ump.position.x, 2.5 - ump.position.z)
	ump.hold(0, PropsCampo.flag(PropsCampo.WHITE))
	ump.hold(1, PropsCampo.flag(PropsCampo.RED))
	ump.grip = [1.0, 1.0]
	ump.set_process(false)
	_ump_pose(0)


func _field_board(i: int, mark: String, good := true) -> void:
	mostra_campo(i, mark, good)


func _ump_pose(side: int) -> void:
	ump_side = side
	ump_t = 0.0
	var rig := {"al": Vector3(8, 10, 0), "el": 12.0, "ar": Vector3(8, 10, 0), "er": 12.0}
	if side > 0:
		rig["al"] = Vector3(172, 12, 0)
		rig["el"] = 4.0
	elif side < 0:
		rig["ar"] = Vector3(172, 12, 0)
		rig["er"] = 4.0
	ump.set_rig(rig, 0.3)


func _make_item() -> Node3D:
	var b := Build.new()
	match kind:
		"peso":
			b.color(Color("#c8a23a"), 0.3)
			b.ball(Vector3.ZERO, 0.062, 16)
		"disco":
			b.color(Color("#d8b050"), 0.4)
			b.lathe(Vector3.ZERO, [[0.0, -0.022], [0.06, -0.022], [0.1, -0.006], [0.11, 0.0], [0.1, 0.006], [0.06, 0.022], [0.0, 0.022]], 24)
			b.color(Color("#8a8f9a"), 0.25)
			b.ring(Vector3.ZERO, 0.107, 0.006, Vector3.UP, 24, 6)
		"martelo":
			b.color(Color("#9aa0ac"), 0.25)
			b.ball(Vector3.ZERO, 0.065, 16)
		"dardo":
			b.color(Hud.CORAL, 0.4)
			b.tube([Vector3(0, 0, -1.3), Vector3(0, 0, -0.6), Vector3(0, 0, 0.6), Vector3(0, 0, 1.3)], [0.004, 0.013, 0.014, 0.003], 8)
			b.color(Color.WHITE, 0.8)
			b.cyl(Vector3(0, 0, -0.09), Vector3(0, 0, 0.09), 0.019, 8)
	var n := b.node()
	add_child(n)
	return n


func _intro_cam(u: float) -> void:
	var p := A().position
	cam.to(p + Vector3(lerpf(4.0, 3.2, u), 1.6, lerpf(3.4, 1.6, u)), p + Vector3(0, 1.15, 0), 38, 3.0)


# ------------------------------------------------------------------ tentativa do jogador

func _door(side: float) -> Vector3:
	return O + Vector3(-5.0, 0, side) if kind in ["martelo", "disco"] else Vector3.INF


func _begin(_n: int) -> void:
	st = "entrada"
	var x := -23.0 if kind == "dardo" else (-0.72 if kind == "disco" else -0.62)
	entra(me, O + Vector3(x, 0, 0), PI / 2 if kind == "dardo" else PI * 1.5, _ready_throw, _door(-0.4))


func _ready_throw() -> void:
	st = "escolhe"
	st_t = 0.0
	trail.clear()
	item.scale = Vector3.ONE
	item.visible = true
	if chain != null:
		chain.visible = true
	beat = 0
	q = 0.65
	ang = 0.0
	charging = false
	dir_err = 0.0
	errs = []
	turn = 0.0
	rx = -23.0
	rv = 0.0
	slow = 1.0
	tilt = 0
	fault = ""
	bal = 0
	hit_cage = false
	landed = false
	rh = null
	md = MODES[kind][mode_i]
	_new_wind()
	_field_board(me, "")
	_ump_pose(0)
	hype = 0.3
	_stance(0.0)
	var b := best(me)
	var lead: Dictionary = standings()[0]
	var tt := "TENTATIVA %d DE %d" % [round_n + 1, tries]
	if b >= 0.0:
		tt += "  ·  SUA MARCA %s" % Sport.num(b)
	if float(lead["valor"]) > 0.0 and int(lead["i"]) != me:
		tt += "  ·  LÍDER %s" % Sport.num(float(lead["valor"]))
	var names: Array = []
	var descs: Array = []
	for m: Dictionary in MODES[kind]:
		names.append(m["n"])
		descs.append(m["d"])
	if ev["p"].has("tent") and b > 0.0:
		names.append("PASSAR")
		descs.append("Fica com %s m e guarda as forças para a próxima prova." % Sport.num(b))
	menu_open([{"t": "TÉCNICA" if kind != "dardo" else "CORRIDA", "o": names, "s": mode_i, "d": descs}], _chosen, tt)


func _new_wind() -> void:
	var a := atan2(wind0.z, wind0.x) + rng.randfn(0.0, 0.35)
	wind = Vector3(cos(a), 0, sin(a)) * maxf(0.0, wind0.length() + rng.randfn(0.0, 0.7))
	if sock != null:
		sock.rotation.y = -a
		sock.rotation.z = -deg_to_rad(clampf(70.0 - wind.length() * 22.0, 0.0, 70.0))
	# melhor ângulo para este vento, com o implemento alinhado
	ideal = float(c["ang"])
	if kind in ["disco", "dardo"]:
		var bd := 0.0
		for a2 in range(24, 46, 2):
			var d := float(FieldFly.throw(kind, fem, vmax * 0.95, a2, 0.0, float(c["h"]), a2, wind)["x"])
			if d > bd:
				bd = d
				ideal = float(a2)


func _chosen(sel: Array) -> void:
	if int(sel[0]) >= (MODES[kind] as Array).size():
		st = "voa"
		passa_tentativa()
		return
	mode_i = int(sel[0])
	md = MODES[kind][mode_i]
	st = "gira"
	st_t = 0.0
	var n := int(md["beats"])
	var ks := ["down", "up"] if kind == "martelo" else ["left", "right"]
	rh = Rhythm.new(func(i: int) -> Dictionary: return {} if i >= n else {"b": 2.0 + i, "k": ks[i % 2]}, _judge, float(md["f0"]))
	rh.single_allowed = kind != "martelo"
	note("gira " + str(md["n"]))


func _judge(_n: Dictionary, qq: float, g: String) -> void:
	beat += 1
	q = lerpf(q, qq * qq, 0.3)
	errs.append(rh.last_err if g in ["bom", "perfeito"] else rng.randf_range(-0.16, 0.16))
	if g in ["bom", "perfeito"]:
		Sfx.play("passo", 0.8)
	if OS.has_environment("RITMO"):
		print("   batida %d %s q=%.2f err=%.3f f=%.2f" % [beat, g, q, rh.last_err, rh.freq])


## Avanço do giro de 0 a 1 pelas batidas.
func prog() -> float:
	if rh == null:
		return 0.0
	return clampf((rh.pos - 1.0) / (float(md["beats"]) + 1.0), 0.0, 1.0)


func _stance(p: float) -> void:
	var a := A()
	a.layers = {}
	a.hip_offset = Vector3.ZERO
	var h := a.hip_h
	if kind == "dardo":
		a.position = O + Vector3(rx, 0, 0)
		a.rotation.y = PI / 2
		var back := smoothstep(0.45, 0.8, clampf((rx + 23.0) / 16.0, 0.0, 1.0))
		a.ik = {"mao_d": {"pos": Vector3(lerpf(-0.24, -0.42, back), lerpf(1.62, 1.55, back), lerpf(0.12, -0.52, back)), "polo": Vector3(-0.6, -0.5, 0)}}
		if st == "escolhe":
			a.ik["mao_d"]["w"] = smoothstep(0.0, 0.24, st_t)
		a.grip[1] = 0.9
		if back > 0.01:
			a.layers[2] = Vector3(-6, -38, 0) * back
		if rv > 0.3 and rh != null:
			a.run_at(rv)
			if a.clip == "corrida" or a.clip == "corrida_leve":
				a.speed = 0.0
				a.clip_t = fposmod(rh.pos * 0.5 + 0.18, 1.0) * Clips.length(a.clip)
		else:
			a.run_at(0.0)
		return
	# giro: começa de costas para o setor
	if kind != "martelo":
		if st == "gira":
			giro_p = p
		var g := Arremessos.giro(kind, kind == "peso" and mode_i == 0, p, 0.72 if kind == "disco" else 0.62, h)
		turn = PI * 0.5 + deg_to_rad(float(g["giro"]))
		a.rotation.y = turn
		a.position = O + Vector3((g["pos"] as Vector2).y, 0, -(g["pos"] as Vector2).x)
		a.grip[1] = 0.25 if kind == "disco" else 0.35
		a.set_rig(g["rig"], 0.25)
		return
	if st != "orbita":
		turn = PI * 1.5 + smoothstep(0.0, 1.0, p) * p * TAU * float(md["turns"])
	a.rotation.y = turn
	var r := 0.62
	a.position = O + Vector3(lerpf(-r, r * 0.55, p), 0, 0)
	# apoio duplo com a bola na frente do corpo; o pé direito sai uma vez por volta e o esquerdo gira no lugar
	var volta := fposmod(turn - PI * 1.5, TAU)
	var sobe := maxf(0.0, sin((volta - 0.8) * 0.75)) if volta > 0.8 and volta < 4.95 and p > 0.05 else 0.0
	var up := 0.95 + 0.35 * sin(turn)
	a.grip = [1.0, 1.0]
	a.set_rig({"hip": Vector3(0.05 * sobe, h * (0.8 + 0.05 * sobe), -0.05), "rot": Vector3(-10, 0, -3.0 * sobe), "spine": Vector3(-4, 0, 0),
		"fl": Vector3(0.24 - 0.10 * sobe, 0.085 + 0.02 * sobe, 0.0), "fr": Vector3(-0.24 + 0.14 * sobe, 0.085 + 0.17 * sobe, -0.10 * sobe), "flf": Vector3(0.28, 0, 1), "frf": Vector3(-0.28, 0, 1),
		"hl": Vector3(0.035, up, 0.62), "hr": Vector3(-0.035, up, 0.62), "hlp": Vector3(1, -0.3, 0), "hrp": Vector3(-1, -0.3, 0)}, 0.25)


func _tick(dt: float) -> void:
	st_t += dt
	if Sport.draw_anim and ump != null:
		ump_t += dt
		if ump_side != 0 and ump_t > 2.2:
			_ump_pose(0)
		ump.advance(dt)
	match st:
		"escolhe":
			if kind == "dardo" and st_t <= 0.30:
				_stance(0.0)
			menu_step(dt)
		"gira":
			var p := prog()
			rh.freq = lerpf(float(md["f0"]), float(md["f1"]), p if kind != "dardo" else clampf((rx + 23.0) / 16.0, 0.0, 1.0)) * (1.0 + 0.1 * (q - 0.6))
			if kind == "dardo" and rx > -11.0 and Ctl.hit("a"):
				st = "angulo"
				st_t = 0.0
				note("angulo")
				return
			rh.step(dt)
			if kind == "dardo":
				rv = lerpf(rv, (5.0 + 2.2 * q) * (0.88 if fem else 1.0) * float(md["run"]), 1.0 - exp(-dt * 1.4))
				rx += rv * dt
				if rx > 0.0:
					_line_foul()
					return
			_stance(p)
			if kind != "dardo" and beat >= int(md["beats"]):
				st_t = 0.0
				if kind == "martelo":
					st = "orbita"
					slow = 0.5
					# o plano da órbita sobe com o ritmo: giro ruim solta baixo
					ang = float(c["ang"]) - (1.0 - clampf(q, 0.0, 1.0)) * 16.0
					note("orbita")
				else:
					st = "angulo"
					slow = 0.55
					note("angulo")
		"angulo":
			_angle(dt)
		"orbita":
			_orbit(dt)
		"solta":
			_follow(dt)
		"rival":
			_rival_fly(dt)
	_cams()


func _line_foul() -> void:
	rv = 0.0
	_ump_pose(-1)
	_foul("PASSOU DA LINHA")


func _angle(dt: float) -> void:
	if kind == "dardo":
		rx += rv * dt
		rh.pos += rh.freq * dt
		_stance(1.0)
		if rx > 0.0:
			_line_foul()
			return
	else:
		# termina de chegar à posição de força e espera o ângulo com o corpo armado
		_stance(lerpf(prog(), 1.0, smoothstep(0.0, 0.22, st_t)))
	if kind in ["disco", "dardo"]:
		tilt = int(Ctl.held("up")) - int(Ctl.held("down"))
	if not charging and Ctl.held("a"):
		charging = true
	if charging:
		ang += dt * (float(md["rate"]) if kind == "dardo" else 95.0)
		if not Ctl.held("a") or ang > 68.0:
			_release()
	elif st_t > 1.4 and kind != "dardo":
		_release()


## Martelo: a bola gira e o botão solta. A direção sai de onde a bola está na órbita.
func _orbit(dt: float) -> void:
	turn += dt * float(md["om"])
	_stance(1.0)
	var th := wrapf(turn, -PI, PI)
	if Ctl.hit("a") and st_t > 0.12:
		dir_err = -th / Sport.ease_k()
		_release()
	elif st_t > TAU * 2.6 / float(md["om"]):
		dir_err = -th
		_release()


## Quanto o lançador de dardo ainda anda depois de soltar.
func _stop_dist() -> float:
	return 0.16 * rv + 0.35


func _release() -> void:
	var a := A()
	if ang < 5.0:
		ang = 12.0
	var e := absf(ang - ideal)
	var k := clampf(q, 0.0, 1.0)
	var v := vmax * float(md["vk"]) * (0.82 + 0.16 * k) * (0.99 + 0.01 * (dom(me, "explosao") + dom(me, "forca" if kind != "dardo" else "corrida_salto"))) * byd(1.012, 1.0, 0.994)
	if kind == "dardo":
		v *= 0.93 + 0.07 * clampf(rv / (7.2 * (0.88 if fem else 1.0)), 0.0, 1.0)
		if rx + _stop_dist() > 0.0:
			fault = "PASSOU DA LINHA"
	if kind != "martelo":
		var ae := 0.0
		for i in range(maxi(0, errs.size() - 2), errs.size()):
			ae += float(errs[i]) * 0.5
		dir_err = (-ae * 2.1 + rng.randfn(0.0, (0.015 + 0.09 * (1.0 - k)) * (1.4 - 0.6 * dom(me, "soltura")))) * float(md["dir"]) / Sport.ease_k()
		hud.pop("%d° " % int(ang) + ("PERFEITO" if e < 2.5 else ("BOM" if e < 6.0 else ("ALTO DEMAIS" if ang > ideal else "BAIXO DEMAIS"))), Hud.TEAL if e < 2.5 else (Hud.GOLD if e < 6 else Hud.CORAL))
	else:
		var de := absf(rad_to_deg(dir_err * (1.0 + 0.32 * game_plan)))
		hud.pop("SOLTURA " + ("PERFEITA" if de < 6.0 else ("BOA" if de < float(c["half"]) else ("TARDIA" if dir_err < 0 else "ADIANTADA"))), Hud.TEAL if de < 6.0 else (Hud.GOLD if de < float(c["half"]) else Hud.CORAL))
	v *= 1.0 + 0.025 * game_plan
	dir_err *= 1.0 + 0.32 * game_plan
	st = "solta"
	st_t = 0.0
	slow = 0.5
	Sfx.play("vento_passa", 0.9)
	if kind != "dardo":
		a.ik = {}
		a.layers.erase(2)
	# a soltura começa na pose em que o giro termina: virar o corpo do jogo para o setor não pode aparecer
	a.rotation.y = PI / 2 + (wrapf(turn, -PI, PI) if kind == "martelo" else 0.0)
	a.play_keys(_release_keys(a), {"blend": 0.08 if kind == "dardo" else 0.0})
	# a marca sai do ponto do círculo que o ritmo alcançou, não de onde o corpo foi desenhado
	var raio := 0.72 if kind == "disco" else 0.62
	var pe := a.position if kind in ["dardo", "martelo"] else O + Vector3(lerpf(-raio, raio * 0.55, giro_p), 0, 0)
	from = pe + Vector3(0.7, float(c["h"]) + (0.1 if kind == "dardo" else 0.0), 0)
	var att := ang + tilt * TILT
	fs = FieldFly.start(from, v, clampf(ang, 8.0, 68.0), dir_err, att)
	facc = 0.0
	fly = -_hand_time()
	dist = 0.0
	last_az = dir_err
	bal = 0
	bal_w = (0.13 if kind == "peso" else 0.15) * float(md.get("bal", 1.0)) * Sport.ease_k() * (0.75 + 0.5 * k) * (0.85 + 0.22 * dom(me, "base"))
	item.reparent(self)
	if chain != null and is_instance_valid(chain):
		chain.visible = true
	note("solta %.1f graus az %.1f v %.1f q %.2f" % [ang, rad_to_deg(dir_err), v, q])


## A palma acompanha o pescoço durante a flexão e a rotação.
## Usa a mesma composição de quadril e coluna de Athlete.solve_rig.
static func _shot_rack(a: Athlete, rig: Dictionary) -> void:
	var q := Athlete._eul(rig.rot)
	var neck: Vector3 = rig.hip
	for j in range(1,4):
		neck += q * ((a.gp[j] as Vector3) - (a.gp[j-1] as Vector3))
		if j < 3:
			q *= Athlete._eul(rig.spine * (0.55 if j == 1 else 0.45))
	var scale := a.height() / 1.75
	rig.hr = neck + q * Vector3(-0.143,0.046,0.048) * scale
	rig.hrp = q * Vector3(-1.0,0.04,-0.32)
	rig.hrf = q * Vector3(-0.27,0.95,-0.12)
	rig.hrn = q * Vector3(0.91,0.29,0.25)


## Primeiro abrem quadril e ombro, depois estende o braço. O bloqueio
## do lado esquerdo termina com troca de apoio após a saída do peso.
static func shot_keys(a: Athlete, spin: bool) -> Array:
	var scale := a.hip_h / 0.95
	var twist := 12.0 if spin else 0.0
	var frames := []
	# Tempo, altura e avanço do quadril, giro, rotação do peito,
	# inclinação, extensão da palma, altura do braço de bloqueio.
	for f: Array in [
		[0.0,0.84,0.0,-28.0-twist,-30.0, 5.0,0.0,87.0],
		[0.056,0.89,0.045,-11.0,-36.0-0.5*twist, 1.0,0.0,99.0],
		[0.103,0.95,0.117,6.0,-21.0,-6.0,0.105,77.0],
		[0.134,0.987,0.155,17.0,-5.0,-10.0,0.51,49.0],
		[0.160,1.00,0.182,24.0,6.0,-12.0,1.0,25.0],
		[0.207,0.984,0.204,31.0,10.0,-5.0,1.0,9.0],
		[0.38,0.87,0.272,45.0,16.0,14.0,0.75,-18.0],
		[0.70,0.93,0.254,40.0,17.0,12.0,0.49,-12.0]]:
		var t := float(f[0])
		var push := float(f[6])
		var recover := smoothstep(0.18,0.66,t)
		var exchange := smoothstep(0.185,0.39,t)
		var left := Vector3(0.17,0.0,0.36-0.45*exchange) * scale
		var right := Vector3(-0.15,0.0,-0.245+0.65*exchange) * scale
		left.y = (a.gp[Athlete.Bn.PE_E] as Vector3).y + 0.16 * smoothstep(0.25,0.44,t) * (1.0 - smoothstep(0.44,0.70,t))
		right.y = (a.gp[Athlete.Bn.PE_D] as Vector3).y + 0.132 * smoothstep(0.082,0.21,t) * (1.0 - exchange)
		var rig := {"hip":Vector3(0,a.hip_h * float(f[1]),scale * float(f[2])), "rot":Vector3(f[5],f[3],0),
			"spine":Vector3(float(f[5])*0.52,f[4],0), "head":Vector3(-6,-float(f[3])*0.66,0),
			"fl":left,"fr":right,"flf":Vector3(0.22,0,1),"frf":Vector3(-0.21,-0.60*smoothstep(0.085,0.17,t)*(1.0-exchange),1.0),
			"al":Vector3(f[7],42,0),"el":lerpf(28.0,74.0,push)}
		_shot_rack(a,rig)
		var drive := Vector3(-0.065,2.025,0.708).lerp(Vector3(-0.36,1.01,0.68),recover) * scale
		rig.hr = (rig.hr as Vector3).lerp(drive,push)
		rig.hrp = (rig.hrp as Vector3).lerp(Vector3(-0.90,-0.62,-0.14),push)
		rig.hrf = (rig.hrf as Vector3).lerp(Vector3(0.05,0.82,-0.57),push)
		rig.hrn = (rig.hrn as Vector3).lerp(Vector3(0.08,0.60,0.80),push)
		frames.append([t,rig])
	return frames


static func shot_center(a: Athlete) -> Vector3:
	return a.palm(1) + a.bone_xf(Athlete.Bn.MAO_D).basis.x.normalized() * 0.057


## Poses da soltura (servem para o jogador e para os rivais).
func _release_keys(a: Athlete) -> Array:
	if kind == "dardo":
		return Gestos.do_corpo(a, "dardo")      # captado: arco, perna esquerda que trava, chicote e recuperação
	return Arremessos.do_corpo(a, kind)


func _after_pose(_dt: float) -> void:
	if rv_i >= 0 and rv_t < 0.0:
		_rival_hand(ath[rv_i])
	if st in ["escolhe", "gira", "angulo", "orbita"] or (st == "solta" and fly < 0.0):
		_place_item()


func _hold_item() -> void:
	A().repose()
	_place_item()


func _place_item() -> void:
	var a := A()
	var p := a.palm(1)
	match kind:
		"peso":
			item.global_position = shot_center(a)
		"disco":
			item.global_position = p + Vector3(0, -0.03, 0)
			item.rotation = Vector3(0.2, turn, 0.2)
		"dardo":
			item.global_position = p + Vector3(0, 0.02, 0)
			item.rotation = Vector3(-0.32 - deg_to_rad(ang + tilt * TILT) * 0.3, PI / 2 + 0.12, 0)
		"martelo":
			var m := (a.palm(0) + p) * 0.5
			var d := (a.global_basis.z + Vector3(0, -0.12 + 0.42 * sin(turn), 0)).normalized()
			if st == "solta":
				d = (m - a.bone_pos(Athlete.Bn.PEITO)).normalized()      # o cabo estica no rumo dos braços
				item.global_position = m + d * 1.15
				_chain(m, item.global_position)
				return
			var sp := prog()
			d = d.lerp(Vector3(d.x, -0.9, d.z), (1.0 - smoothstep(0.0, 0.25, sp)) * 0.8).normalized()
			item.global_position = m + d * 1.15
			_chain(m, item.global_position)


func _chain(p: Vector3, e: Vector3) -> void:
	var b := Build.new()
	b.color(Color("#dfe3ea"), 0.3)
	b.tube([p, e], 0.006, 5)
	var x := (e - p).normalized().cross(Vector3.UP).normalized() * 0.055
	b.tube([p - x, p + x], 0.008, 5)
	chain.mesh = b.mesh()


## Instante da extensão máxima na sequência de cada implemento.
func _hand_time() -> float:
	return 0.15 if kind == "dardo" else (0.16 if kind == "peso" else 0.17)


## Corrige a distância entre a mão real (varia por envergadura) e
## a referência da prova. A correção termina antes da medição do voo.
static func detach(state: Dictionary, hand: Vector3) -> void:
	var delta := hand - (state["p"] as Vector3)
	if delta.is_finite() and delta.length_squared() < 12.25:
		state["grip_offset"] = delta


static func implement_position(state: Dictionary, elapsed: float) -> Vector3:
	var start: Vector3 = state.get("grip_offset", Vector3.ZERO)
	return (state["p"] as Vector3) + start * (1.0 - smoothstep(0.0, 0.16, elapsed))


func _opening(a: Athlete, prop: Node3D, state: Dictionary) -> void:
	a.grip = [0.23, 0.06]
	if draw_anim:
		detach(state, prop.global_position)


## Coloca o implemento conforme o estado do voo.
func _pose_item(n: Node3D, s: Dictionary, tt: float) -> void:
	var v: Vector3 = s["v"]
	n.global_position = implement_position(s, tt)
	var yaw := atan2(v.x, v.z)
	if kind == "disco":
		n.global_basis = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -float(s["att"])) * Basis(Vector3.UP, tt * 30.0)
	elif kind == "dardo":
		n.global_basis = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -float(s["att"]))


func _follow(dt: float) -> void:
	var held := fly < 0.0
	fly += dt
	if held:
		if kind == "dardo" and A().ik.has("mao_d"):
			# Passa da empunhadura ao arco do braço antes de abrir os dedos.
			var weight := 1.0 - smoothstep(0.0, 0.115, st_t)
			A().ik["mao_d"]["w"] = weight
			A().layers[2] = Vector3(-6, -38, 0) * weight
			if weight < 0.001:
				A().ik.erase("mao_d")
				A().layers.erase(2)
		if draw_anim:
			_hold_item()
		if fly < 0.0:
			return
		_opening(A(), item, fs)
		dt = fly
	if slow < 1.0 and fly > 0.12:
		slow = 1.0
	# ficar no círculo: um toque logo depois de soltar troca os pés e freia o corpo
	if kind in ["peso", "disco"] and bal == 0 and not landed:
		if Ctl.hit("a") and fly > 0.1:
			bal = 1 if absf(fly - BAL_T) <= bal_w else -1
		elif fly > BAL_T + bal_w:
			bal = -1
		if bal == 1:
			hud.pop("FIRME NO CÍRCULO", Hud.TEAL)
			Sfx.play("passo", 0.9, 0.8)
		elif bal == -1:
			fault = "PISOU FORA DO CÍRCULO" if kind == "disco" else "PISOU NO ANTEPARO"
			hud.pop("PERDEU O EQUILÍBRIO", Hud.CORAL)
			var a := A()
			a.play_keys([[0.0, {"hip": Vector3(0, a.hip_h * 0.9, 0.3), "rot": Vector3(25, 40, 0), "spine": Vector3(15, 0, 0)}], [0.5, {"hip": Vector3(0, a.hip_h * 0.86, 1.15), "rot": Vector3(30, 20, 0), "spine": Vector3(20, 0, 0), "tl": Vector3(40, 5, 0), "kl": 30.0, "al": Vector3(60, 40, 0), "ar": Vector3(40, 40, 0)}], [1.0, {"hip": Vector3(0, a.hip_h * 0.97, 1.4), "rot": Vector3(5, 10, 0)}]], {"blend": 0.15})
			Sfx.aww(0.4)
	if landed:
		return
	var spd := 1.0 if kind == "peso" else 1.3
	facc += dt * spd
	while facc >= FieldFly.DT and not landed:
		facc -= FieldFly.DT
		FieldFly.step(fs, kind, fem, wind)
		var p: Vector3 = fs["p"]
		if cage_lim < PI and not hit_cage and absf(last_az) > cage_lim and Vector2(p.x - O.x, p.z).length() > 4.3:
			# bateu na rede da gaiola: o implemento morre ali
			hit_cage = true
			fs["v"] = Vector3(0, minf(0.0, (fs["v"] as Vector3).y), 0)
			Sfx.play("rede", 0.9)
			cam.shake = 0.25
		if p.y <= (0.03 if kind == "dardo" else 0.07):
			landed = true
	var pp: Vector3 = fs["p"]
	_pose_item(item, fs, float(fs["t"]))
	trail.push(item.global_position, cam.position)
	if kind == "martelo":
		pp = item.global_position
		var vv: Vector3 = fs["v"]
		var back := -vv.normalized() if vv.length() > 0.5 else Vector3.DOWN
		_chain(pp + (back + Vector3(sin(fly * 9), cos(fly * 9), 0) * 0.3).normalized() * 1.1, pp)
	pp = fs["p"]
	dist = maxf(0.0, Vector2(pp.x - Cn.x, pp.z).length() - float(c["r"]))
	if landed:
		_land()


## O implemento chegou ao chão: confere as faltas, marca e mede.
func _land() -> void:
	var p: Vector3 = fs["p"]
	p.y = 0.0
	st = "voa"
	st_t = 0.0
	Sfx.play("queda", 0.6, 1.3)
	cam.shake = 0.2
	var m := floorf(dist * 100.0) / 100.0
	var az := atan2(p.z, p.x - Cn.x)
	var flat := false
	if hit_cage:
		fault = "BATEU NA GAIOLA"
	elif fault == "" and absf(az) > deg_to_rad(float(c["half"])):
		fault = "FORA DO SETOR"
	elif fault == "" and kind == "dardo" and rad_to_deg(float(fs["att"])) > (-13.0 if not ev["p"].has("tent") else -4.0):
		fault = "O DARDO CAIU CHAPADO"
		flat = true
	if kind == "dardo":
		# fica cravado (ou deitado) no gramado
		var vv: Vector3 = fs["v"]
		item.global_position = p + Vector3(0, 0.02 if flat else 0.3, 0)
		if flat:
			item.global_basis = Basis(Vector3.UP, atan2(vv.x, vv.z))
	var deg := int(absf(rad_to_deg(last_az)))
	last_info = "%d° · saiu %s" % [int(ang), ("%d° à %s" % [deg, "esquerda" if last_az < 0 else "direita"]) if deg >= 1 else "reto"]
	if kind in ["disco", "dardo"] and tilt != 0:
		last_info += " · " + _tilt_name(tilt).to_lower()
	note("queda %.2f %s" % [m, fault])
	if fault != "":
		_ump_pose(-1)
		_peg(p, PropsCampo.RED)
		after(0.5, func() -> void: _foul(fault))
	else:
		_ump_pose(1)
		_peg(p, Props.GOLD)
		_field_board(me, Sport.num(m))
		after(0.5, func() -> void:
			done(m, last_info)
			_arcs()
			reacao(me, m))


func _peg(p: Vector3, col: Color) -> void:
	var b := Build.new()
	PropsCampo.peg(b, p, col, 0.3 if kind == "peso" else 0.5)
	add_child(b.node())


## Arcos no setor com a marca do líder e a melhor do jogador.
func _arcs() -> void:
	if lead_arc != null:
		lead_arc.queue_free()
	if my_arc != null:
		my_arc.queue_free()
	lead_arc = null
	my_arc = null
	var stn := standings()
	if float(stn[0]["valor"]) > 0.0:
		lead_arc = PropsCampo.arc_line(self, Cn, float(stn[0]["valor"]) + float(c["r"]), float(c["half"]), Color("#17c3b2"))
	var b := best(me)
	if b > 0.0 and int(stn[0]["i"]) != me:
		my_arc = PropsCampo.arc_line(self, Cn, b + float(c["r"]), float(c["half"]) * 0.5, Color("#ffc83d"))


func _foul(n: String) -> void:
	st = "voa"
	slow = 1.0
	menu = []
	A().ik = {}
	A().layers = {}
	if A().mode != 2 or A().is_done():
		A().play("parado", {"blend": 0.4})
	_field_board(me, "X", false)
	done(-1.0, n)
	after(0.35, func() -> void: reacao(me, -1.0))


# ------------------------------------------------------------------ rivais em cena

func _rival_turn(i: int) -> void:
	if fora_de_cena(i):
		rival_done(i, rival_mark(i), 0.0)
		return
	st = "entrada"
	_send_home(me)
	item.visible = false
	if chain != null:
		chain.visible = false
	var x := 0.4 if kind != "dardo" else _lead() - float(c["r"]) - 0.70
	entra(i, O + Vector3(x, 0, 0), PI / 2, _ready_rival.bind(i), _door(-0.4))


func _ready_rival(i: int) -> void:
	st = "rival"
	rv_i = i
	rv_t = -_hand_time()
	_new_wind()
	var m := rival_mark(i)
	rv_note = ""
	var half := deg_to_rad(float(c["half"]))
	var az := clampf(rng.randfn(0.0, half * 0.38), -half * 0.9, half * 0.9)
	if m < 0.0:
		# queimou: metade cai fora do setor (ou na rede), metade pisa fora
		m = lerpf(float(span[0]), float(span[1]), rng.randf_range(0.1, 0.7))
		if rng.randf() < 0.5:
			az = (half + rng.randf_range(0.03, 0.2)) * (1.0 if rng.randf() < 0.5 else -1.0)
			rv_note = "FORA DO SETOR"
		else:
			rv_note = "PASSOU DA LINHA" if kind == "dardo" else "PISOU FORA"
	var a_deg := float(c["ang"]) + rng.randfn(0.0, 2.5)
	var h := float(c["h"])
	var v := FieldFly.speed_for(kind, fem, m + float(c["r"]) - _lead(), a_deg, h, a_deg)
	var a := ath[i]
	a.play_keys(_release_keys(a), {"blend": 0.15})
	var p0 := Cn + Vector3(_lead(), h, 0)
	rv_s = FieldFly.start(p0, v, a_deg, az, a_deg)
	rv_s["az"] = az
	rv_mark = -1.0
	facc = 0.0
	item_r.visible = true
	item_r.global_position = p0
	a.grip = [1.0,1.0] if kind == "martelo" else [0.18,0.84]
	if draw_anim:
		_rival_hand(a)
	trail.clear()
	_field_board(i, "")
	_ump_pose(0)
	note("rival %s" % people[i]["pais"])


func _rival_hand(a: Athlete) -> void:
	var palm := a.palm(1)
	if kind == "martelo":
		var grip := 0.5 * (palm + a.palm(0))
		palm = grip + (grip - a.bone_pos(Athlete.Bn.PEITO)).normalized() * 1.15
	item_r.global_position = shot_center(a) if kind == "peso" else palm + Vector3.UP * (-0.03 if kind == "disco" else 0.02)
	if kind == "dardo":
		item_r.global_basis = Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.RIGHT, -float(rv_s["att"]))


func _rival_fly(dt: float) -> void:
	if rv_i < 0:
		return
	var fast := Ctl.held("a")
	var k := 4.0 if fast else 1.0
	if rv_t < 0.0:
		var thrower := ath[rv_i]
		thrower.key_speed = 3.0 if fast else 1.0
		rv_t += dt * thrower.key_speed
		if rv_t < 0.0:
			return
		if draw_anim:
			thrower.repose()
			_rival_hand(thrower)
		dt = rv_t / thrower.key_speed
		thrower.key_speed = 1.0
		_opening(thrower, item_r, rv_s)
		rv_t = 0.0
	rv_t += dt * k
	facc += dt * k
	var down := false
	while facc >= FieldFly.DT and not down:
		facc -= FieldFly.DT
		FieldFly.step(rv_s, kind, fem, wind)
		var p: Vector3 = rv_s["p"]
		if cage_lim < PI and absf(float(rv_s["az"])) > cage_lim and Vector2(p.x - O.x, p.z).length() > 4.3 and not rv_s.has("rede"):
			rv_s["rede"] = true
			rv_s["v"] = Vector3(0, minf(0.0, (rv_s["v"] as Vector3).y), 0)
			rv_note = "BATEU NA GAIOLA"
		down = p.y <= 0.05
	_pose_item(item_r, rv_s, float(rv_s["t"]))
	trail.push(item_r.global_position, cam.position)
	if not down:
		return
	var lp: Vector3 = rv_s["p"]
	lp.y = 0.0
	var i := rv_i
	rv_i = -1
	var m := floorf(maxf(0.0, Vector2(lp.x - Cn.x, lp.z).length() - float(c["r"])) * 100.0) / 100.0
	if rv_note == "" and absf(atan2(lp.z, lp.x - Cn.x)) > deg_to_rad(float(c["half"])):
		rv_note = "FORA DO SETOR"
	var okk := rv_note == ""
	Sfx.play("queda", 0.4, 1.3)
	_ump_pose(1 if okk else -1)
	_peg(lp, Color("#f4f4f2") if okk else PropsCampo.RED)
	_field_board(i, Sport.num(m) if okk else "X", okk)
	var was := float(standings()[0]["valor"])
	rv_mark = m if okk else -1.0
	var nm := "%s %s" % [people[i]["pais"], people[i]["sobrenome"]]
	if okk and m > was and round_n > 0:
		hud.pop("%s  %s  ·  NOVO LÍDER" % [nm, Sport.num(m)], Hud.GOLD)
		cheer(0.6)
	else:
		hud.pop("%s  %s" % [nm, Sport.num(m) if okk else "X  " + rv_note.to_lower()], Hud.WHITE if okk else Hud.CORAL)
	if kind == "dardo":
		item_r.global_position = lp + Vector3(0, 0.3, 0)
	rival_done(i, rv_mark, 0.15 if fast else 0.4)
	var marca := rv_mark
	after(0.12 if fast else 0.36, func() -> void:
		_send_home(i)
		reacao(i, marca)
		_arcs())


# ------------------------------------------------------------------ câmera e grafismo

func _cams() -> void:
	var a := A()
	var p := a.position
	if st == "rival":
		var ip := item_r.global_position
		var fx := maxf(ip.x, O.x + 2.0) - O.x
		cam.to(Vector3(O.x - (11.5 if kind == "dardo" else 8.5) + fx * 0.14, 4.4 + fx * 0.09, 8.5 + fx * 0.16), Vector3(O.x + 1.5 + fx * 0.5, 1.0 + ip.y * 0.25, ip.z * 0.5), 50, 3.5)
	elif st == "escolhe":
		if kind == "dardo":
			cam.to(p + Vector3(-4.6, 2.3, 2.0), p + Vector3(3.0, 1.25, 0), 48, 3.0)
		else:
			cam.to(O + Vector3(-5.6, 2.9, 3.6), O + Vector3(1.2, 0.0, -0.4), 46, 3.0)
	elif st == "gira" or st == "angulo" or st == "orbita":
		if kind == "dardo":
			var u := smoothstep(-14.0, -5.0, rx)
			cam.to(p + Vector3(lerpf(-4.6, -3.2, u), lerpf(2.3, 1.8, u), lerpf(2.0, 3.6, u)), p + Vector3(3.0, 1.25, 0), 48, 4.0)
		else:
			cam.to(O + Vector3(-4.3, 2.1, 2.3), O + Vector3(0.6, 1.05, 0), 44, 3.0)
	elif st == "solta":
		var ip := item.global_position
		if fly < 0.25 or (kind in ["peso", "disco"] and fly < 0.62):
			cam.to((O + Vector3(-3.6, 1.9, 2.6)) if kind != "dardo" else (p + Vector3(-3.0, 1.8, 3.4)), p + Vector3(1.0, 1.5, 0), 46, 4.0)
		else:
			var back := clampf(dist * 0.16, 5.0, 10.0)
			cam.to(Vector3(ip.x - back, maxf(2.2, ip.y * 0.75 + 1.2), ip.z + back * 0.45), ip + Vector3(1.5, -0.4, 0), 48, 5.0)
	elif st == "voa" and landed and st_t < 1.5:
		var ip := item.global_position
		cam.to(Vector3(ip.x - 5.5, 2.2, ip.z + 3.4), ip + Vector3(0, 0.3, 0), 40, 3.0)
	elif st == "voa" and not acting and marks[me].size() > 0 and pt > 0:
		cam.to(p + Vector3(3.4, 1.7, 2.0), p + Vector3(0, 1.25, 0), 38, 1.6)


func _tilt_name(tl: int) -> String:
	if kind == "disco":
		return ["DISCO FECHADO", "DISCO ALINHADO", "DISCO ABERTO"][tl + 1]
	return ["PONTA BAIXA", "PONTA ALINHADA", "PONTA ALTA"][tl + 1]


func _wind_hud(h: Hud) -> void:
	var sp := wind.length()
	var word := "CALMO"
	if sp > 0.5:
		word = "A FAVOR" if wind.x > absf(wind.z) else ("CONTRA" if -wind.x > absf(wind.z) else ("DA ESQUERDA" if wind.z > 0 else "DA DIREITA"))
	var cx := h.W * 0.5
	h.slab(Rect2(cx - 190, 44, 380, 50), Color(Hud.NAVY, 0.88), 12)
	# seta vista de cima: direita da tela = sentido do lançamento
	var d := Vector2(wind.x, wind.z).normalized() if sp > 0.05 else Vector2.RIGHT
	var o := Vector2(cx - 150, 69)
	h.draw_circle(o, 19, Color(1, 1, 1, 0.12), true, -1, true)
	if sp > 0.5:
		h.draw_line(o - d * 14, o + d * 10, Hud.GOLD, 4, true)
		h.draw_colored_polygon(PackedVector2Array([o + d * 18, o + d * 6 + d.orthogonal() * 8, o + d * 6 - d.orthogonal() * 8]), Hud.GOLD)
	h.text(Vector2(cx + 20, 69), "VENTO %s m/s  ·  %s" % [Sport.num(sp, 1), word], 23, Hud.WHITE, "texto_forte")


func _hud(h: Hud) -> void:
	if phase == "fim":
		h.board(str(ev["prova"]), results)
	if phase != "play":
		return
	draw_board(h)
	if kind in ["disco", "dardo"] or st in ["escolhe", "rival"]:
		_wind_hud(h)
	if st == "entrada":
		h.hint("Segure {a} para acelerar a entrada", h.H - 50, 22)
	elif st == "escolhe":
		menu_draw(h)
		if kind in ["disco", "dardo"] and wind.length() > 1.0:
			var tip := ""
			if kind == "disco":
				tip = "Vento contra sustenta o disco: solte mais baixo, com ele fechado ({down})." if wind.x < -0.8 else ("Vento a favor: solte mais alto e abra o disco ({up})." if wind.x > 0.8 else "Vento de lado empurra o disco para fora do setor.")
			else:
				tip = "Vento de lado carrega o dardo: capriche no ritmo para sair reto." if absf(wind.z) > absf(wind.x) else "A faixa verde do ângulo já considera o vento."
			h.hint(tip, 122, 22)
	elif st == "rival" and rv_i >= 0:
		var rp: Vector3 = rv_s["p"]
		h.name_card(people[rv_i], Sport.num(maxf(0.0, Vector2(rp.x - Cn.x, rp.z).length() - float(c["r"])), 1) if rv_t > 0.0 else "", "Tentativa %d · %dº lugar" % [round_n + 1, place_of(rv_i)])
		h.hint("Segure {a} para acelerar os rivais", h.H - 50, 22)
	elif st == "gira":
		rh.draw(h, h.H - 128)
		match kind:
			"dardo":
				h.hint(rh.cue() + " na corrida  ·  segure {a} antes da linha e solte no ângulo", h.H - 50, 24)
				h.bar(Rect2(h.W * 0.5 - 200, h.H - 200, 400, 14), clampf(1.0 + rx / 23.0, 0, 1), Hud.CORAL, Vector2(1.0 - 11.0 / 23.0, 1.0), Vector2(1.0 - 7.5 / 23.0, 1.0 - 5.0 / 23.0), "Linha  ·  comece a segurar na faixa verde")
			"martelo":
				h.hint("{down} com a bola embaixo, {up} com ela no alto  ·  depois {a} solta", h.H - 50, 24)
			_:
				h.hint(rh.cue() + " no ritmo  ·  depois segure {a} e solte no ângulo", h.H - 50, 24)
	elif st == "angulo":
		h.dial(Vector2(h.W * 0.5, h.H - 90), 150, ang / 70.0, Vector2((ideal - 3.5) / 70.0, (ideal + 3.5) / 70.0), "%d°" % int(ang))
		if kind in ["disco", "dardo"]:
			h.text(Vector2(h.W * 0.5, h.H - 262), _tilt_name(tilt), 26, Hud.GOLD if tilt != 0 else Hud.WHITE, "destaque", 0, 6)
			h.hint("Solte {a} na faixa verde  ·  {up} {down} inclina o " + ("disco" if kind == "disco" else "dardo"), h.H - 50, 24)
			if kind == "dardo":
				h.bar(Rect2(h.W * 0.5 + 220, h.H - 150, 260, 14), clampf(1.0 + rx / 11.0, 0, 1), Hud.CORAL, Vector2(0.0, 1.0 - _stop_dist() / 11.0), Vector2(1.0 - 4.0 / 11.0, 1.0 - _stop_dist() / 11.0), "Linha")
		else:
			h.hint("Segure {a} e solte na faixa verde", h.H - 50, 26)
	elif st == "orbita":
		_orbit_hud(h)
	elif st == "solta" and fly > 0:
		h.text(Vector2(h.W * 0.5, h.H - 120), Sport.num(dist, 1) + " m", 76, Hud.WHITE, "numero", 0, 10)
		if kind in ["peso", "disco"] and bal == 0:
			h.ring(fly / BAL_T, absf(fly - BAL_T) <= bal_w, "a", "FIRME OS PÉS")


## Martelo visto de cima: a bola dá a volta e a faixa verde é a boca do setor.
func _orbit_hud(h: Hud) -> void:
	var cc := Vector2(h.W * 0.5, h.H - 190)
	var R := 96.0
	h.draw_circle(cc, R + 22, Color(Hud.NAVY, 0.85), true, -1, true)
	h.draw_arc(cc, R, 0, TAU, 48, Color(1, 1, 1, 0.2), 14, true)
	var half := deg_to_rad(float(c["half"])) * Sport.ease_k()
	# a bola está em (sen, cos) do giro: embaixo do mostrador quando o lançamento sai reto
	h.draw_arc(cc, R, PI / 2 - cage_lim, PI / 2 + cage_lim, 24, Color(Hud.GOLD, 0.7), 14, true)
	h.draw_arc(cc, R, PI / 2 - half, PI / 2 + half, 16, Hud.TEAL, 16, true)
	var th := wrapf(turn, -PI, PI)
	var bp := cc + Vector2(sin(th), cos(th)) * R
	h.draw_line(cc, bp, Color(1, 1, 1, 0.5), 3, true)
	h.draw_circle(bp, 13, Hud.WHITE, true, -1, true)
	# setor: sai para a direita
	h.draw_line(cc + Vector2(R + 26, 0), cc + Vector2(R + 90, -20), Color(1, 1, 1, 0.6), 3, true)
	h.draw_line(cc + Vector2(R + 26, 0), cc + Vector2(R + 90, 20), Color(1, 1, 1, 0.6), 3, true)
	h.text(cc + Vector2(0, -8), "%d°" % int(ang), 34, Hud.WHITE, "numero")
	h.text(cc + Vector2(0, 22), "plano", 18, Hud.DIM, "texto_forte")
	h.hint("{a} solta quando a bola passar pela faixa verde", h.H - 50, 26)


func _bot(_dt: float) -> void:
	Ctl.bot_btn["a"] = false
	Ctl.bot_dir = Vector2.ZERO
	match st:
		"escolhe":
			# garante uma marca primeiro; com marca na mão, arrisca
			if st_t > 0.5:
				menu_pick([1 if best(me) > 0.0 else 0])
		"gira":
			rh.bot(0.68, rng)
			if kind == "dardo" and rx > -(_stop_dist() + 0.8 + rv * (ideal + bot_e * 3.0) / float(md["rate"])):
				Ctl.bot_btn["a"] = true
			elif kind != "dardo" or rx < -20.0:
				bot_e = rng.randfn(0.0, 1.0)
		"angulo":
			Ctl.bot_btn["a"] = ang < ideal - 1.0 + bot_e * 3.0
			if kind == "disco":
				Ctl.bot_dir.y = -1.0 if wind.x < -1.0 else (1.0 if wind.x > 1.4 else 0.0)
		"orbita":
			var th := wrapf(turn, -PI, PI)
			var e := bot_e * 0.17
			Ctl.bot_btn["a"] = st_t > 0.3 and th > e - 0.06 and th < e + 0.25
		"solta":
			if kind in ["peso", "disco"] and bal == 0:
				Ctl.bot_btn["a"] = fly >= BAL_T + bot_e * 0.06
