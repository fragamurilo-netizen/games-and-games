extends Sport
## Natação em piscina de 50 m: livre, costas, peito, borboleta e medley.
## Saída com reação, submerso jogável (ondulação com limite de 15 m ou filipina no peito), braçada no ritmo com três
## ritmos de prova (poupar, cruzeiro, forçar), ácido lático e fôlego, virada e toque de cada nado, desclassificação
## por queimar a saída, passar dos 15 m ou tocar com uma mão só. Eliminatória e final quando `p.series` está ligado.
## Os rivais nadam com as mesmas contas (`_ai_step`), cada um com um plano de prova.

const Bn = preload("res://scripts/athlete/bones.gd")
const LANE := 2.5
const Y := -0.12
const DEPTH := 3.0
const PAT := {
	"livre": ["left", "right"],
	"costas": ["left", "right"],
	"peito": ["down", "up"],
	"borboleta": ["down", "up"],
}
const FREQ := {"livre": 2.05, "costas": 1.75, "peito": 1.75, "borboleta": 1.9}
const FACTOR := {"livre": 1.0, "costas": 0.905, "peito": 0.8, "borboleta": 0.95}
const SUB_GAIN := {"livre": 0.30, "costas": 0.40, "peito": 0.0, "borboleta": 0.40}   # quanto a ondulação rende embaixo d'água
const LANE_PEN := [0.994, 0.9975, 1.0, 1.0, 1.0, 1.0, 0.9975, 0.994]              # marola da parede nas raias de fora
const SEED := [3, 4, 2, 5, 1, 6, 0, 7]                                             # raia de cada colocado na eliminatória
const T_FLIP := 0.62
const T_OPEN := 0.95


## Trilha de ritmo que só ouve as teclas do nado: as outras (respirar, tocar a parede) ficam livres.
class NadoTrilha extends Rhythm:
	var used: Array = []
	func _init(g: Callable, j: Callable, f := 2.0) -> void:
		super(g, j, f)
	func _press(k: String) -> void:
		if k in used:
			super(k)


var strokes: Array = []            # nado de cada 50 m
var laps := 2
var total := 100.0
var run: Array = []
var gun := -1.0
var set_t := 0.0
var state := "prontos"             # prontos, prova, entre, fora
var rounds := 1                    # 2 = eliminatória e final
var round := 0
var heat: Array = []               # resultado da eliminatória
var rh: NadoTrilha
var my_q := 0.7
var water: AguaPiscina
var fx: Array = []
var fem := false
var vbase := 2.2
var cr := 1.0 / 75.0               # ácido lático por segundo no ritmo de cruzeiro
var warned := false
var touch_t := -9.0                # quando a primeira mão tocou (toque de duas mãos)
var kick_t := 9.0                  # tempo desde a última pernada submersa
var splits: Array = []
var ref: Athlete                   # árbitro de partida
var ref_p: Dictionary = {}
var sb: Dictionary = {}            # placar físico
var wr: MeshInstance3D             # linha do recorde
var dolly: Node3D                  # câmera de trilho
var msg := ""
var msg_t := 9.0
var msg_c := Color.WHITE


func _casting() -> Array:
	var out := super()
	if ref_p.is_empty():
		ref_p = Person.create("USA", "f", "tecnico", rng)
		ref_p["juiz"] = "natacao"
	out.append([ref_p, "arbitro"])
	return out


func _setup() -> void:
	fem = ev["sexo"] == "f"
	strokes = ev["p"]["nados"]
	laps = strokes.size()
	total = laps * 50.0
	vbase = float(ev["p"]["vel"])
	rounds = 2 if bool(ev["p"].get("series", false)) and not ev.has("fase") else 1
	var fa: Array = ev["p"]["faixa"]
	cr = 0.8 / maxf(60.0, (float(fa[0]) + float(fa[1])) * 0.5)
	water = Venues.pool(self, 50.0, 8 * LANE + 5.0, DEPTH, {"agua": {"raias": range(9).map(func(k: int) -> float: return (k - 4) * LANE)}})
	water.sozinha = false
	_lanes()
	_deck()
	for i in people.size():
		var f := Fx.burst(self, "agua", 46)
		f.one_shot = false
		f.explosiveness = 0.1
		f.lifetime = 0.55
		fx.append(f)
		Gear.goggles(ath[i])
	ref = ath[people.size()]
	ref.position = Vector3(-24.2, 0.45, -15.6)
	ref.rotation.y = 0.0
	ref.play("parado", {"blend": 0.0})
	var lanes: Array = []
	for i in people.size():
		lanes.append(SEED[(i - me + 8) % 8])
	_new_round(lanes)
	intro_len = 5.0


## Monta (ou remonta, para a final) a prova: raias, estado de cada nadador e plano dos rivais.
func _new_round(lanes: Array) -> void:
	run.clear()
	gun = -1.0
	state = "prontos"
	my_q = 0.7
	splits.clear()
	touch_t = -9.0
	var final := round == rounds - 1
	var kinds := ["regular", "saida", "negativo"]
	for i in people.size():
		var sk := clampf(0.45 + 0.5 * power(i), 0.4, 0.97)
		var r := {"lane": lanes[i], "s": 0.0, "v": 0.0, "done": -1.0, "react": rng.randf_range(0.58, 0.74), "ph": rng.randf(), "mode": "bloco", "mt": 0.0, "lap": 0, "k": 1.0, "q": 0.62 + 0.3 * sk,
			"gear": 0, "L": 0.0, "B": 1.0, "kp": 0.85, "dive": 0.8, "tq": 0.55 + 0.4 * sk * rng.randf_range(0.7, 1.0), "bt": 0.0, "sub_at": 0.0, "skill": sk, "plan": kinds[rng.randi() % 3] if laps > 1 else "tiro",
			"dsq": "", "fault": -1, "q1": 0.7, "q2": 0.7, "pull": -1.0, "sim": false, "era": "bloco",
			"cad": 1.0, "scan": 0.0, "push": -1.0, "wake": 0.0}
		r["stroke_load"] = athlete_plan(i) if i != me else 0.0
		r["turn_skill"] = r["tq"]
		r["sub_at"] = _sub_plan(0, sk)
		if i == me:
			r["q"] = 0.7
			r["plan"] = "regular" if laps > 1 else "tiro"
		# de vez em quando um rival toca errado no peito ou na borboleta e é desclassificado
		if i != me and final and rng.randf() < 0.035:
			var opts: Array = []
			for lp in laps:
				if strokes[lp] in ["peito", "borboleta"]:
					opts.append(lp)
			if not opts.is_empty():
				r["fault"] = opts[rng.randi() % opts.size()]
		run.append(r)
	var fa: Array = ev["p"]["faixa"]
	for i in people.size():
		var r: Dictionary = run[i]
		var pw := 0.62 + 0.25 * float(P()["forca"]) if i == me else power(i)
		var tt := lerpf(float(fa[0]), float(fa[1]), clampf((pw - 0.35) / 0.65, 0, 1.05)) + (0.0 if i == me else rng.randfn(0.0, 0.0022 * total))
		if not final:
			tt *= 1.006 if i != me else 1.0     # na eliminatória os rivais guardam um pouco
		r["tt"] = tt
		var k := 1.0
		for _n in 4:
			k *= _sim(r, k, i == me) / tt
		# o jogador recebe a força de quem cumpriria o plano padrão no tempo da sua seleção
		r["k"] = k * (float(ev["p"].get("eu", 1.0)) * byd(1.02, 1.0, 0.988) if i == me else 1.0)
	for i in people.size():
		(fx[i] as GPUParticles3D).emitting = false
		_block(i, false)
	if sb.size() > 0:
		Props.board_text(sb, "titulo", "%s · %s" % [str(ev["prova"]).to_upper(), fase_txt("FINAL" if final else "ELIMINATÓRIA")], Vector2(0, 0.42), 0.085, Props.GOLD)
		for k in 8:
			Props.board_text(sb, "t%d" % k, "", Vector2(0.4, 0.29 - 0.095 * k), 0.08)
		for i in people.size():
			var ln := int(run[i]["lane"])
			Props.board_text(sb, "n%d" % ln, "%d  %s  %s" % [ln + 1, people[i]["pais"], str(people[i]["sobrenome"]).to_upper().left(14)], Vector2(-0.12, 0.29 - 0.095 * ln), 0.08, Props.GOLD if i == me else Color.WHITE)
	if wr != null:
		wr.visible = false


## Distância em que um rival sobe depois da saída ou da virada.
func _sub_plan(lap: int, sk: float) -> float:
	match strokes[lap]:
		"livre": return rng.randf_range(8.0, 10.5) if lap == 0 else rng.randf_range(5.5, 7.5)
		"peito": return 0.0
		_: return lerpf(10.0, 14.3, sk) - rng.randf_range(0.0, 1.5) - (0.0 if lap == 0 else 2.0)


func _lane_z(i: int) -> float:
	return (float(run[i]["lane"]) - 3.5) * LANE


# ------------------------------------------------------------------ piscina

func _lanes() -> void:
	for k in 9:
		var b := Build.new()
		var z := (k - 4) * LANE
		var n := 125
		for i in n:
			var x := -24.8 + 49.6 * (i + 0.5) / n
			var c := [Color("#2457c8"), Color("#ffffff"), Color("#ffc83d")][0 if k in [0, 8] else (2 if k in [3, 4, 5] else (1 if i % 2 else 0))] as Color
			if absf(x) > 20.0 or absf(absf(x) - 10.0) < 0.25:
				c = Color("#e8332e")      # 5 m de cada parede e marca dos 15 m
			b.color(c, 0.4)
			b.tube([Vector3(x - 0.17, Y + 0.01, z), Vector3(x + 0.17, Y + 0.01, z)], 0.055, 6)
		add_child(b.node(null, false))
	var d := Build.new()
	d.color(Color("#123a78"), 0.6)
	for k in 8:
		var z := (k - 3.5) * LANE
		d.box(Vector3(0, -DEPTH + 0.01, z), Vector3(46, 0.02, 0.25))
		for s: float in [-1.0, 1.0]:
			d.box(Vector3(23.0 * s, -DEPTH + 0.01, z), Vector3(0.25, 0.022, 1.0))
	# borda das cabeceiras, calha e grelha
	d.color(Stage.NAVY, 0.4)
	for s: float in [-1.0, 1.0]:
		d.box(Vector3(s * 25.15, 0.005, 0), Vector3(0.3, 0.03, 8 * LANE + 5.6))
	d.color(Color("#d9dde4"), 0.5)
	for s: float in [-1.0, 1.0]:
		d.box(Vector3(0, 0.006, s * (4 * LANE + 2.95)), Vector3(51.2, 0.02, 0.5))
	for k in 8:
		var z := (k - 3.5) * LANE
		PropsRaias.start_block(d, Props.xf(Vector3(-25.0, 0, z), 90.0))
		PropsRaias.touch_pad(d, Props.xf(Vector3(-24.99, 0, z), 90.0))
		PropsRaias.touch_pad(d, Props.xf(Vector3(24.99, 0, z), -90.0))
		d.color(Color("#f2f4f8"), 0.5)
		d.box(Vector3(-25.42, 0.3, z), Vector3(0.3, 0.3, 0.37))
	# bandeirolas de costas a 5 m de cada parede e corda de saída falsa a 15 m da largada
	var hz := 4 * LANE + 2.5
	for s: float in [-1.0, 1.0]:
		PropsRaias.span_line(d, Vector3(s * 20.0, 0, -hz - 0.6), Vector3(s * 20.0, 0, hz + 0.6), 1.9, true)
	PropsRaias.span_line(d, Vector3(-10.0, 0, -hz - 0.6), Vector3(-10.0, 0, hz + 0.6), 1.3, false)
	# escadas nos cantos
	d.color(Color("#d8dce6"), 0.25)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			for e: float in [-0.25, 0.25]:
				d.tube([Vector3(sx * 22.0 + e, -1.0, sz * (hz - 0.06)), Vector3(sx * 22.0 + e, 0.75, sz * (hz - 0.06)), Vector3(sx * 22.0 + e, 0.85, sz * (hz + 0.3)), Vector3(sx * 22.0 + e, 0.0, sz * (hz + 0.5))], 0.022, 6)
	add_child(d.node())
	for k in 8:
		var z := (k - 3.5) * LANE
		Stage.label(self, str(k + 1), Vector3(-25.42, 0.3, z + 0.19), 0.26, Hud.NAVY, Vector3.ZERO, "numero")
		Stage.label(self, str(k + 1), Vector3(-25.42, 0.3, z - 0.19), 0.26, Hud.NAVY, Vector3(0, 180, 0), "numero")
		Stage.label(self, str(k + 1), Vector3(-25.58, 0.3, z), 0.26, Hud.NAVY, Vector3(0, -90, 0), "numero")


## Gente e mobília em volta: juízes de virada, árbitro, cronometragem, cadeiras e cestos, placar, câmeras.
func _deck() -> void:
	var b := Build.new()
	var standing: Array = []
	var seated: Array = []
	var hz := 4 * LANE + 2.5
	for k in 8:
		var z := (k - 3.5) * LANE
		# cadeira e cesto do nadador atrás do bloco; juiz de virada ao lado de cada raia nas duas cabeceiras
		Props.chair(b, Props.xf(Vector3(-28.3, 0, z - 0.35), 90.0), Props.NAVY)
		PropsRaias.basket(b, Props.xf(Vector3(-28.2, 0, z + 0.45), 90.0), [Color("#2457c8"), Color("#e8332e")][k % 2])
		seated.append(Props.chair(b, Props.xf(Vector3(-26.9, 0, z + 0.95), 90.0), Props.TEAL))
		standing.append(Props.xf(Vector3(25.75, 0, z + 0.7), -90.0))
	# pódio do árbitro de partida e cadeira alta do árbitro geral
	b.color(Color("#30364f"), 0.8)
	b.box(Vector3(-24.2, 0.225, -15.6), Vector3(1.2, 0.45, 1.2))
	b.color(Props.STEEL, 0.4)
	b.cyl(Vector3(-23.75, 0.45, -15.15), Vector3(-23.75, 1.5, -15.15), 0.02, 5)
	b.box(Vector3(-23.75, 1.52, -15.15), Vector3(0.1, 0.16, 0.08))
	seated.append(PropsRaias.high_chair(b, Props.xf(Vector3(-18.0, 0, -15.4), 0.0)))
	seated.append(PropsRaias.high_chair(b, Props.xf(Vector3(18.0, 0, -15.4), 0.0)))
	# mesa de cronometragem na cabeceira de largada e banco dos nadadores da próxima série
	seated.append_array(Props.table(b, Props.xf(Vector3(-31.2, 0, 0), 90.0), 7.0, {"mon": 4}))
	seated.append_array(Props.bench(b, Props.xf(Vector3(-30.6, 0, -11.0), 90.0), 4.4, Props.TEAL))
	Props.barrier(b, Vector3(-29.6, 0, -hz - 1.0), Vector3(-29.6, 0, -6.0))
	Props.barrier(b, Vector3(-29.6, 0, 6.0), Vector3(-29.6, 0, hz + 1.0))
	# câmeras: cabeceiras, torre no meio do lado de lá e trilho na borda
	standing.append(Props.tv_cam(b, Props.facing(Vector3(-27.6, 0, -hz - 3.2), Vector3(-25, 0.7, 0))))
	standing.append(Props.tv_cam(b, Props.facing(Vector3(27.4, 0, hz + 1.2), Vector3(25, 0, 0))))
	standing.append(Props.cam_tower(b, Props.facing(Vector3(15.0, 0, -hz - 5.0), Vector3(5, 0, 0)), 2.0, 2.0))
	seated.append_array(Props.photo_row(b, Vector3(26.6, 0, -8.0), Vector3(26.6, 0, -2.0), 5, Vector3(20, 0, -5)))
	b.color(Props.STEEL, 0.35)
	for e: float in [-0.25, 0.25]:
		b.cyl(Vector3(-25.0, 0.04, -hz - 1.3 + e), Vector3(25.0, 0.04, -hz - 1.3 + e), 0.02, 5)
	add_child(b.node())
	Props.people(self, standing, false, 13)
	Props.people(self, seated, true, 14)
	dolly = Node3D.new()
	var db := Build.new()
	db.color(Props.DARK, 0.5)
	db.box(Vector3(0, 0.12, 0), Vector3(0.7, 0.12, 0.6))
	Props.tv_cam(db, Props.xf(Vector3(0, 0.18, 0), 0.0), 0.9, 0.3)
	dolly.add_child(db.node())
	dolly.position = Vector3(-25.0, 0, -hz - 1.3)
	add_child(dolly)
	sb = Props.scoreboard(self, Props.xf(Vector3(0, 0, -hz - 7.4), 0.0), 12.0, 5.0, 2.4, "")
	# linha do recorde mundial (só aparece na final)
	var wb := Build.new()
	wb.color(Color("#ffe23d"), 0.3)
	wb.glow = 1.6
	wb.box(Vector3(0, Y + 0.03, 0), Vector3(0.07, 0.02, 8 * LANE))
	wr = wb.node(null, false)
	wr.visible = false
	add_child(wr)


# ------------------------------------------------------------------ contas comuns

func _factor(lap: int) -> float:
	var f: float = FACTOR[strokes[mini(lap, laps - 1)]]
	return f if not ev["p"].get("um", true) else 1.0


func _dir(lap: int) -> float:
	return 1.0 if lap % 2 == 0 else -1.0


func _x(s: float) -> float:
	var lap := int(minf(s, total - 0.001) / 50.0)
	var d := s - lap * 50.0
	return (-25.0 + d) if lap % 2 == 0 else (25.0 - d)


## Virada aberta (toque com as duas mãos) depois de peito e borboleta; cambalhota nos outros nados.
func _open_turn(lap: int) -> bool:
	return strokes[lap] in ["peito", "borboleta"] or (strokes[lap] == "costas" and lap + 1 < laps and strokes[lap + 1] != "costas")


## Toque que exige as duas mãos ao mesmo tempo (peito e borboleta).
func _two_hands(lap: int) -> bool:
	return strokes[lap] in ["peito", "borboleta"]


## Velocidade de nado na superfície.
func _top(r: Dictionary, lap: int) -> float:
	var g: float = [0.95, 1.0, 1.045][int(r["gear"]) + 1]
	var v := vbase * float(r["k"]) * _factor(lap) * (0.785 + 0.22 * float(r["q"])) * g
	v *= 1.0 - 0.14 * smoothstep(0.65, 1.0, float(r["L"]))
	v *= 1.0 - 0.09 * (1.0 - smoothstep(0.0, 0.3, float(r["B"])))
	if float(r["bt"]) > 0.0:
		v *= 0.93
	return v * float(LANE_PEN[int(r["lane"])]) * (1.0 - 0.003 * float(r["wake"]))


## Ácido lático: sobe forçando e com técnica ruim, só desce poupando.
func _burn(r: Dictionary, dt: float, k := 1.0) -> void:
	var rate: float = [-1.0, 1.0, 2.7][int(r["gear"]) + 1] * cr
	if rate > 0.0:
		rate *= (1.3 - 0.4 * float(r["q"])) * k
	r["L"] = clampf(float(r["L"]) + rate * dt, 0.0, 1.0)


## Ritmo de prova de um plano no ponto u (0..1) da prova: -1 poupa, 0 cruzeiro, 1 força.
func _plan_gear(plan: String, u: float, lact: float) -> int:
	var g := 0
	match plan:
		"tiro": g = 1
		"saida": g = 1 if u < 0.3 or u > 0.92 else 0
		"negativo": g = -1 if u < 0.3 else (1 if u > 0.72 else 0)
		_: g = 1 if u < 0.08 or u > 0.85 else 0
	if lact > 0.9 and u < 0.9:
		g = mini(g, 0)
	return g


## Cada braçada tem uma fase propulsiva e outra de recuperação. O
## peito desacelera no deslize. O crawl alterna os dois braços.
func _cadence(r: Dictionary, st: String, dt: float) -> float:
	var target := 1.0 + 0.09 * int(r["gear"]) - 0.05 * smoothstep(0.64, 1.0, float(r["L"]))
	# Deslize reduz mais a cadência que a velocidade. Cada braçada
	# cobre mais metros. Tração conserva o ritmo e aumenta a força.
	var load_k := game_plan if r.has("mine") else float(r.get("stroke_load",0.0))
	target *= 1.0 + 0.05 * minf(load_k,0.0)
	r["cad"] = lerpf(float(r["cad"]), target, 1.0 - exp(-dt * 4.5))
	return float(FREQ[st]) * float(r["cad"])


## Impulso relativo à média do ciclo. As fases coincidem com as poses
## de Moves. No peito, a recuperação das pernas precede o chute.
static func drive(st: String, phase: float) -> float:
	match st:
		"peito":
			var u := TAU * (phase + 0.10)
			return 1.0 + 0.53 * cos(2.0 * (u - 0.19 * TAU)) + 0.32 * cos(u - 0.61 * TAU)
		"borboleta":
			var u := TAU * (phase + 0.20)
			return 1.0 + 0.56 * cos(u - 0.35 * TAU) + 0.24 * cos(2.0 * (u - 0.48 * TAU))
		"costas":
			return 1.0 + 0.35 * cos(2.0 * TAU * (phase + 0.40 - 0.76))
		_:
			return 1.0 + 0.39 * cos(2.0 * TAU * (phase + 0.30 - 0.37))


## Solução de dv/dt = arrasto × (alvo² − v²) durante um intervalo de
## impulso constante. A saída rápida perde mais velocidade que o deslize.
static func drag_speed(speed: float, target: float, drag: float, dt: float) -> float:
	if target < 0.0001:
		return speed / (1.0 + drag * dt * speed)
	var q := (speed - target) / (speed + target) * exp(-2.0 * drag * target * dt)
	return target * (1.0 + q) / (1.0 - q)


func _propel(r: Dictionary, st: String, dt: float, load_k: float, cadence: float) -> void:
	var phase := float(r["ph"]) - 0.25 * dt * cadence
	var effort := drive(st, phase)
	var target := _top(r, int(r["lap"])) * (1.0 + 0.018 * load_k)
	var old := float(r["v"])
	var speed := drag_speed(old, target * sqrt(effort), 0.40, dt)
	r["v"] = speed
	r["s"] = float(r["s"]) + (old + speed) * 0.5 * dt


## O custo do respiro depende do ritmo. O rival escolhe uma janela
## entre braçadas e tenta chegar ao toque sem nova tomada de ar.
func _air(r: Dictionary, st: String, dt: float, left: float, mine: bool) -> void:
	r["bt"] = maxf(0.0, float(r["bt"]) - dt)
	if st != "livre":
		r["B"] = minf(1.0, float(r["B"]) + dt * 0.3)
		return
	var drain := 0.10 + 0.012 * int(r["gear"])
	r["B"] = maxf(0.0, float(r["B"]) - dt * drain)
	if float(r["bt"]) > 0.0:
		return
	var inhale := false
	if mine:
		inhale = Ctl.hit("up")
	else:
		var reserve := float(r["B"])
		var remaining := left / maxf(1.0, float(r["v"]))
		var threshold := 0.46 - 0.09 * float(r["skill"])
		inhale = reserve < threshold and reserve < remaining * drain + 0.12 and left > 3.4
		inhale = inhale and (fposmod(float(r["ph"]), 1.0) < 0.27 or reserve < 0.22)
	if inhale:
		# Respiro para o lado que está em recuperação no auge da inspiração.
		var middle := float(r["ph"]) + 0.30 + 0.225 * float(FREQ[st]) * float(r["cad"]) * 0.5
		r["breath_side"] = 1.0 if sin(TAU * middle) >= 0.0 else -1.0
		r["B"] = minf(1.0, float(r["B"]) + 0.5)
		r["bt"] = 0.45
		if mine:
			_tell("RESPIROU", Hud.TEAL)


## A leitura da disputa ocorre antes de atualizar qualquer raia.
## A resposta é uma mudança de ritmo paga com o mesmo esforço do jogador.
func _read_race() -> void:
	for i in run.size():
		var r: Dictionary = run[i]
		if r["mode"] != "nado" or gun < float(r["scan"]):
			continue
		var sk := float(r["skill"])
		r["scan"] = gun + lerpf(1.25, 0.58, sk)
		var left := total - float(r["s"])
		var room := 50.0 - (float(r["s"]) - int(r["lap"]) * 50.0)
		r["wake"] = 0.0
		var sprint := left < (19.0 if round == rounds - 1 else 10.0)
		var chase := sprint or (room < 14.0 and float(r["L"]) < 0.46 and round == rounds - 1)
		chase = chase and i != me and room > 1.4 and (float(r["L"]) < 0.72 or left < 6.5)
		chase = chase and (sprint or gun > float(r["push"]) + 4.0)
		for other: Dictionary in run:
			if absi(int(other["lane"]) - int(r["lane"])) != 1 or other["mode"] != "nado" or other["lap"] != r["lap"]:
				continue
			var gap := float(other["s"]) - float(r["s"])
			# A raia dissipa quase toda a marola. O restante atinge
			# quem está cerca de um corpo atrás, inclusive o jogador.
			var wave := 1.0 - smoothstep(0.0, 1.15, absf(gap - 1.40))
			r["wake"] = maxf(float(r["wake"]), wave)
			if chase and (absf(gap) < 0.85 or (gap > 0.0 and gap < 1.55 and float(other["v"]) < float(r["v"]))):
				r["push"] = gun + 1.05 + sk * 0.7


## A qualidade do apoio muda tanto a duração quanto a saída da parede.
func _turn_time(r: Dictionary, lap: int) -> float:
	return (T_OPEN if _open_turn(lap) else T_FLIP) + (0.75 - float(r["tq"])) * 0.26


## Um passo de um nadador automático, sem desenho. Vale para os rivais e para a simulação que acerta a força deles.
func _ai_step(r: Dictionary, dt: float) -> void:
	r["mt"] = float(r["mt"]) + dt
	var lap := int(r["lap"])
	var st: String = strokes[lap]
	var base := vbase * float(r["k"]) * _factor(lap)
	match r["mode"]:
		"voo":
			r["s"] = 3.2 * minf(float(r["mt"]) / 0.62, 1.0)
			if float(r["mt"]) >= 0.62:
				r["mode"] = "sub"
				r["mt"] = 0.0
				r["v"] = vbase * float(r["k"]) * (1.62 + 0.12 * float(r["dive"]))
			return
		"vira":
			if float(r["mt"]) >= _turn_time(r, lap - 1):
				r["mode"] = "sub"
				r["mt"] = 0.0
				r["v"] = base * (1.12 + 0.36 * float(r["tq"]))
			return
		"sub":
			var d := float(r["s"]) - lap * 50.0
			r["B"] = maxf(0.0, float(r["B"]) - dt / 9.0)
			if st == "peito":
				r["v"] = _breast_sub(r, base, dt)
			else:
				r["v"] = drag_speed(float(r["v"]), base * (0.70 + float(SUB_GAIN[st]) * float(r["kp"])), 0.21, dt)
				r["gear"] = 1
				_burn(r, dt, 0.6)
				if d >= float(r["sub_at"]):
					r["mode"] = "nado"
		"nado":
			r["gear"] = _plan_gear(r["plan"], float(r["s"]) / total, float(r["L"]))
			var left := (lap + 1) * 50.0 - float(r["s"])
			if not bool(r["sim"]) and float(r["push"]) > gun:
				r["gear"] = 1
			_air(r, st, dt, left, false)
			var load_k := float(r["stroke_load"])
			_burn(r, dt, 1.0 + 0.21 * load_k)
			var cadence := _cadence(r, st, dt)
			r["ph"] = float(r["ph"]) + dt * cadence * 0.5
			_propel(r, st, dt, load_k, cadence)
			_wall(r, lap)
			return
	r["s"] = float(r["s"]) + float(r["v"]) * dt
	_wall(r, lap)


## Filipina de um nadador automático: desliza, uma braçada longa até as coxas (q1), desliza de novo e sobe com a
## pernada (q2). O jogador faz o mesmo em `_me_breast`, com as teclas.
func _breast_sub(r: Dictionary, base: float, dt: float) -> float:
	var v := drag_speed(float(r["v"]), base * 0.62, 0.25, dt)
	var mt := float(r["mt"])
	if float(r["pull"]) < 0.0:
		if mt >= 1.0:
			r["pull"] = mt
			v = maxf(v, base * (1.05 + 0.3 * float(r["q1"])))
	elif mt - float(r["pull"]) >= 0.9:
		v = maxf(v, base * (0.8 + 0.25 * float(r["q2"])))
		r["mode"] = "nado"
	return v


## Chegada à parede: virada ou toque final. Devolve true quando acabou a prova.
func _wall(r: Dictionary, lap: int) -> void:
	var d := float(r["s"]) - lap * 50.0
	if d < (49.75 if lap < laps - 1 else 50.0):
		return
	if int(r["fault"]) == lap and r["dsq"] == "":
		r["dsq"] = "toque com uma mão"
	if lap < laps - 1:
		if not r.has("mine"):
			var timing := absf(sin(TAU * float(r["ph"])))
			r["tq"] = clampf(float(r["turn_skill"]) + 0.10 * (timing - 0.5) - 0.12 * float(r["L"]), 0.0, 1.0)
		r["cad"] = 1.0
		r["wake"] = 0.0
		r["bt"] = 0.0
		r["lap"] = lap + 1
		r["s"] = (lap + 1) * 50.0 + 0.3
		r["mode"] = "vira"
		r["mt"] = 0.0
		r["pull"] = -1.0
		if not r.has("mine"):
			r["sub_at"] = _sub_plan(lap + 1, float(r["skill"])) if not bool(r["sim"]) else {"livre": 6.5, "peito": 0.0}.get(strokes[lap + 1], 11.0)
	else:
		r["done"] = float(r["clock"]) - (d - 50.0) / maxf(1.0, float(r["v"]))
		r["mode"] = "fim"


## Tempo que o plano de um nadador dá com a força k, sem sorteios.
func _sim(r: Dictionary, k: float, mine: bool) -> float:
	var b := r.duplicate()
	b["k"] = k
	b["sim"] = true
	b["mode"] = "voo"
	b["mt"] = 0.0
	b["turn_skill"] = 0.75
	b["q"] = 0.9 if mine else float(r["q"])
	b["sub_at"] = {"livre": 9.2, "peito": 0.0}.get(strokes[0], 12.0)
	b.erase("mine")
	b["fault"] = -1
	b["lane"] = 3                  # a marola das raias de fora não entra na conta: é perda de verdade
	var tt := float(r["react"]) - 0.45
	while b["mode"] != "fim" and tt < 600.0:
		tt += 1.0 / 30.0
		b["clock"] = tt
		_ai_step(b, 1.0 / 30.0)
	return float(b["done"])


# ------------------------------------------------------------------ atletas no bloco

func _block(i: int, ready: bool) -> void:
	var a := ath[i]
	var h := a.hip_h / 0.95
	if strokes[0] == "costas":
		# Dentro da água, mãos na barra. A preparação mantém a mesma
		# marionete, então a mudança de postura precisa de impulso próprio.
		if ready and Sport.draw_anim:
			a._snap(0.24)
		a.position = Vector3(-24.65, Y, _lane_z(i))
		a.rotation.y = -PI / 2
		a.set_rig({"hip": Vector3(0, -0.12 if not ready else 0.12, -0.32), "rot": Vector3(-8 if not ready else 6, 0, 0), "spine": Vector3(12, 0, 0), "hl": Vector3(0.22, 0.5, 0.18), "hr": Vector3(-0.22, 0.5, 0.18), "hlp": Vector3(0.6, -1, 0), "hrp": Vector3(-0.6, -1, 0), "hlf": Vector3(0, 0.4, 1), "hrf": Vector3(0, 0.4, 1), "hln": Vector3(0, -1, 0.2), "hrn": Vector3(0, -1, 0.2),
			"fl": Vector3(0.13, -0.32, 0.22), "fr": Vector3(-0.13, -0.32, 0.22), "flf": Vector3(0, 0.8, 0.6), "frf": Vector3(0, 0.8, 0.6), "flp": Vector3(0.3, 1, 0), "frp": Vector3(-0.3, 1, 0)}, 0.35)
		return
	a.position = Vector3(-25.3, 0.76, _lane_z(i))
	a.rotation.y = PI / 2
	if not ready:
		a.play("parado", {"blend": 0.3})
		return
	a.set_rig({"hip": Vector3(0, 0.74 * h, -0.26), "rot": Vector3(100, 0, 0), "spine": Vector3(22, 0, 0), "head": Vector3(10, 0, 0), "hl": Vector3(0.16, 0.03, 0.2), "hr": Vector3(-0.16, 0.03, 0.2), "hlp": Vector3(0.6, 0, -1), "hrp": Vector3(-0.6, 0, -1), "hlf": Vector3(0, -1, 0.4), "hrf": Vector3(0, -1, 0.4), "hln": Vector3(0, -0.2, -1), "hrn": Vector3(0, -0.2, -1),
		"fl": Vector3(0.11, 0.075, 0.08), "fr": Vector3(-0.11, 0.15, -0.36), "flf": Vector3(0, -0.1, 1), "frf": Vector3(0, -0.6, 1)}, 0.4)


func _intro_cam(u: float) -> void:
	var z := _lane_z(me)
	cam.to(Vector3(lerpf(-21.2, -22.2, u), lerpf(3.0, 1.7, u), z + lerpf(8, 3.0, u)), Vector3(-25.2, 1.3, z), 42, 3.0)


func _play() -> void:
	_marks()


func _marks() -> void:
	state = "prontos"
	set_t = rng.randf_range(2.2, 3.3)
	hud.say("ÀS SUAS MARCAS", fase_txt("ELIMINATÓRIA" if round < rounds - 1 else "FINAL") + "  ·  raia %d" % (int(run[me]["lane"]) + 1), Hud.WHITE, 1.5)
	Sfx.crowd(0.1)
	Sfx.play("apito", 0.4, 0.8)
	for i in people.size():
		_block(i, true)
	if ref != null and Sport.draw_anim:
		ref.set_rig({"al": Vector3(165, 12, 0), "el": 8.0}, 0.5)
	_new_rhythm(0)


func _new_rhythm(lap: int) -> void:
	var st: String = strokes[mini(lap, laps - 1)]
	var pat: Array = PAT[st]
	rh = NadoTrilha.new(func(i: int) -> Dictionary: return {"b": 1.0 + i, "k": pat[i % pat.size()]}, _judge, FREQ[st])
	rh.single_allowed = st in ["livre", "costas"]
	rh.used = pat
	rh.window = 0.2 * Sport.ease_k()
	rh.perfect = 0.065 * Sport.ease_k()


func _judge(_n: Dictionary, q: float, g: String) -> void:
	my_q = lerpf(my_q, q, 0.17)
	Sfx.play("bracada", 0.55 if q > 0 else 0.3, rng.randf_range(0.9, 1.1))
	if g in ["ruim", "perdeu"]:
		my_q = maxf(0.15, my_q - 0.02)


func _tell(tx: String, c: Color) -> void:
	msg = tx
	msg_t = 0.0
	msg_c = c


## Desclassifica o jogador e encerra a prova: os rivais ficam com o tempo previsto.
func _dsq(why: String) -> void:
	if run[me]["dsq"] != "":
		return
	run[me]["dsq"] = why
	note("desclassificado: " + why)
	Sfx.play("apito", 0.9)
	hud.say("DESCLASSIFICADO", why.capitalize(), Hud.CORAL, 2.6)
	state = "fora"
	for i in people.size():
		(fx[i] as GPUParticles3D).emitting = false
	after(2.2, func() -> void: finish(_order(true), 1.4))


# ------------------------------------------------------------------ laço

func _tick(dt: float) -> void:
	msg_t += dt
	if state == "fora":
		_cams()
		return
	if state == "entre":
		set_t -= dt
		if set_t <= 0.0:
			round += 1
			var lanes: Array = []
			lanes.resize(people.size())
			for k in heat.size():
				lanes[people.find(heat[k]["p"])] = SEED[k]
			_new_round(lanes)
			_marks()
		_cams()
		return
	if state == "prontos":
		hype = 0.02
		set_t -= dt
		if Ctl.hit("a") and set_t > 0.0 and set_t < 2.0:
			if dif == 0 and not warned:
				warned = true
				Sfx.play("erro")
				hud.say("SAÍDA FALSA", "No fácil, a primeira é só aviso", Hud.CORAL, 1.6)
				set_t = rng.randf_range(2.2, 3.0)
			else:
				_dsq("saída falsa")
		elif set_t <= 0.0:
			state = "prova"
			gun = 0.0
			Sfx.play("bipe_fino")
			hud.say("JÁ!", "", Hud.GOLD, 0.6)
			hype = 0.6
			note("largada")
			if ref != null and Sport.draw_anim:
				ref.set_rig({"al": Vector3(20, 8, 0), "el": 20.0}, 0.3)
	else:
		gun += dt
		_read_race()
		hype_base = 0.4 + 0.45 * clampf(float(run[me]["s"]) / total, 0, 1)
		for i in people.size():
			_swim(i, dt)
			if state == "fora":
				break
		_extras()
		if state == "prova" and float(run[me]["done"]) > 0.0 and gun > float(run[me]["done"]) + 4.2:
			_round_over()
	_cams()


func _round_over() -> void:
	var rows := _order(true)
	if round >= rounds - 1:
		finish(rows, 1.6)
		return
	heat = rows
	state = "entre"
	set_t = 5.5
	var pos := 1
	for k in rows.size():
		if bool(rows[k]["p"].get("eu", false)):
			pos = k + 1
	hud.say("%dº NA ELIMINATÓRIA" % pos, "Na final você nada na raia %d" % (int(SEED[pos - 1]) + 1), Hud.GOLD if pos <= 3 else Hud.WHITE, 3.2)
	note("fim da eliminatoria")


func _swim(i: int, dt: float) -> void:
	var r: Dictionary = run[i]
	var mine := i == me
	if r["mode"] == "fim":
		_place(i, dt)
		return
	if r["mode"] == "bloco":
		r["mt"] = float(r["mt"]) + dt
		var go := false
		if mine:
			go = Ctl.hit("a") or gun > 1.3
			if go:
				r["react"] = gun + 0.45
				r["dive"] = clampf(1.0 - (gun - 0.16) / 0.35, 0, 1)
				r["mine"] = true
				hud.pop("REAÇÃO %s s" % Sport.num(float(r["react"]), 2), Hud.TEAL if float(r["dive"]) > 0.7 else Hud.GOLD)
		else:
			go = gun > float(r["react"]) - 0.45
		if go:
			r["mode"] = "voo"
			r["mt"] = 0.0
			_dive_anim(i)
		return
	r["clock"] = gun
	var before: String = r["mode"]
	var lap0 := int(r["lap"])
	if mine and r["mode"] in ["sub", "nado"]:
		_me(r, dt)
	else:
		_ai_step(r, dt)
	if state == "fora":
		return
	if r["mode"] == "sub" and before == "voo":
		Fx.at(fx[i], Vector3(_x(float(r["s"]))-0.10,Y,_lane_z(i)))
		if mine or absi(int(r["lane"]) - int(run[me]["lane"])) == 1:
			Sfx.play("mergulho", 0.7 if mine else 0.3)
		if mine:
			kick_t = 9.0
	if r["mode"] == "sub" and before == "vira" and mine:
		_new_rhythm(int(r["lap"]))
		my_q = maxf(my_q, 0.6)
		kick_t = 9.0
	if int(r["lap"]) != lap0:
		_split(i, lap0)
	if r["mode"] == "fim":
		if mine:
			r["done"] = float(r["done"]) - float(r.get("toque", 0.0))
		_touch(i)
	if Sport.draw_anim and before != r["mode"] and r["mode"] in ["vira", "sub", "nado", "fim"]:
		# Amortece a troca das braçadas sem atrasar o relógio da prova.
		ath[i]._snap(0.42 if r["mode"] == "fim" else 0.20)
	_place(i, dt)


## Parcial de 50 m.
func _split(i: int, lap: int) -> void:
	if i != me:
		if run[i]["dsq"] != "" and absi(int(run[i]["lane"]) - int(run[me]["lane"])) <= 2 and not run[i].has("told"):
			run[i]["told"] = true
			hud.pop("%s: toque irregular" % str(people[i]["sobrenome"]).to_upper(), Hud.CORAL, Vector2(hud.W * 0.5, hud.H * 0.3), 0.8)
		return
	var pos := 1
	for r: Dictionary in run:
		if float(r["s"]) > float(run[me]["s"]) + 0.01:
			pos += 1
	splits.append(gun)
	Sfx.play("mergulho", 0.4, 1.2)
	hud.pop("%d m  ·  %s  ·  %dº" % [(lap + 1) * 50, Sport.fmt_time(gun), pos], Hud.WHITE, Vector2(hud.W * 0.5, hud.H * 0.24), 0.9)
	note("virada %d" % (lap + 1))


# ------------------------------------------------------------------ jogador

func _me(r: Dictionary, dt: float) -> void:
	var lap := int(r["lap"])
	var st: String = strokes[lap]
	var d := float(r["s"]) - lap * 50.0
	var base := vbase * float(r["k"]) * _factor(lap)
	r["mt"] = float(r["mt"]) + dt
	r["q"] = my_q
	if r["mode"] == "sub":
		r["B"] = maxf(0.0, float(r["B"]) - dt / 9.0)
		if st == "peito":
			_me_breast(r, base, dt)
		else:
			# ondulação: cada pernada no tempo mantém a velocidade; rápido demais não rende
			kick_t += dt
			r["kp"] = float(r["kp"]) * exp(-dt * 1.5)
			if Ctl.hit("down"):
				var good := kick_t >= 0.3
				r["kp"] = minf(1.0, float(r["kp"]) + (0.5 if good else 0.12))
				kick_t = 0.0
				Sfx.play("bracada", 0.3, 1.4)
			r["v"] = drag_speed(float(r["v"]), base * (0.70 + float(SUB_GAIN[st]) * float(r["kp"])), 0.21, dt)
			r["gear"] = 1
			_burn(r, dt, 0.6 * float(r["kp"]))
			if d > 15.0:
				if dif == 0:
					_surface(r)
					hud.pop("SUBIU NO LIMITE", Hud.GOLD)
				else:
					_dsq("passou dos 15 m submerso")
					return
			elif Ctl.hit("a") and float(r["mt"]) > 0.25:
				_surface(r)
			elif float(r["kp"]) < 0.08 and float(r["v"]) < base * 0.78:
				# quem não ondula perde o embalo e o corpo sobe sozinho
				_surface(r)
				_tell("SUBIU SEM EMBALO", Hud.GOLD)
		r["s"] = float(r["s"]) + float(r["v"]) * dt
		return
	# nado na superfície
	r["gear"] = 1 if Ctl.held("x") else (-1 if Ctl.held("b") else 0)
	rh.freq = _cadence(r, st, dt)
	rh.step(dt)
	_air(r, st, dt, 50.0 - d, true)
	_burn(r, dt, 1.0 + 0.21 * game_plan)
	r["ph"] = rh.pos * 0.5
	_propel(r, st, dt, game_plan, rh.freq)
	_me_wall(r, lap, 50.0 - d)
	if state != "fora":
		_wall(r, lap)


func _surface(r: Dictionary) -> void:
	r["mode"] = "nado"
	rh.pos = 0.0
	r["ph"] = 0.0
	Sfx.play("bracada", 0.8, 0.8)
	note("subiu aos %.1f m" % (float(r["s"]) - int(r["lap"]) * 50.0))


## Filipina do jogador: {down} faz a braçada longa, {up} a pernada que sobe. Cada uma tem a sua hora.
func _me_breast(r: Dictionary, base: float, dt: float) -> void:
	var mt := float(r["mt"])
	r["v"] = drag_speed(float(r["v"]), base * 0.62, 0.25, dt)
	if float(r["pull"]) < 0.0:
		if Ctl.hit("down") or mt > 2.0:
			r["q1"] = clampf(1.0 - maxf(0.0, absf(mt - 1.0) - 0.12 * Sport.ease_k()) / 0.6, 0, 1)
			r["pull"] = mt
			r["v"] = maxf(float(r["v"]), base * (1.05 + 0.3 * float(r["q1"])))
			_tell("BRAÇADA NA HORA" if float(r["q1"]) > 0.9 else ("BRAÇADA CEDO" if mt < 1.0 else "BRAÇADA TARDE"), Hud.TEAL if float(r["q1"]) > 0.9 else Hud.GOLD)
			Sfx.play("bracada", 0.7, 0.7)
	else:
		var u := mt - float(r["pull"])
		if (Ctl.hit("up") and u > 0.2) or u > 1.9:
			r["q2"] = clampf(1.0 - maxf(0.0, absf(u - 0.9) - 0.12 * Sport.ease_k()) / 0.6, 0, 1)
			r["v"] = maxf(float(r["v"]), base * (0.8 + 0.25 * float(r["q2"])))
			_tell("SUBIDA NA HORA" if float(r["q2"]) > 0.9 else ("SUBIU CEDO" if u < 0.9 else "SUBIU TARDE"), Hud.TEAL if float(r["q2"]) > 0.9 else Hud.GOLD)
			_surface(r)


## Virada e toque do jogador. left = metros até a parede.
func _me_wall(r: Dictionary, lap: int, left: float) -> void:
	if left > 6.0 or r.has("wall%d" % lap):
		return
	var last := lap == laps - 1
	var ideal := 0.7 if last else (0.55 if _open_turn(lap) else 0.9)
	var q := -1.0
	if _two_hands(lap):
		var l := Ctl.held("l")
		var rr := Ctl.held("r")
		if l and rr:
			q = clampf(1.0 - maxf(0.0, absf(left - ideal) - 0.25) / 1.6, 0, 1)
		elif (l or rr) and left < 2.5:
			if touch_t < 0.0:
				touch_t = gun
			elif gun - touch_t > 0.16 * Sport.ease_k():
				_dsq("toque com uma mão")
				return
		elif touch_t > 0.0:
			_dsq("toque com uma mão")
			return
	elif Ctl.hit("a"):
		q = clampf(1.0 - maxf(0.0, absf(left - ideal) - 0.25) / 1.8, 0, 1)
	if q < 0.0:
		var arrived := (lap + 1) * 50.0 - float(r["s"]) <= (0.0 if last else 0.25)
		if arrived and touch_t >= 0.0:
			_dsq("toque com uma mão")
			return
		if arrived:
			r["wall%d" % lap] = true
			r["tq"] = 0.0
			if last:
				r["toque"] = -0.09
			touch_t = -9.0
			_tell("CHEGOU SEM TOCAR NO TEMPO", Hud.CORAL)
		return
	r["wall%d" % lap] = true
	touch_t = -9.0
	if last:
		r["toque"] = 0.09 * q - 0.03
		hud.pop("TOQUE PERFEITO" if q > 0.95 else ("BOM TOQUE" if q > 0.4 else "DESLIZOU"), Hud.TEAL if q > 0.95 else Hud.GOLD)
	else:
		r["tq"] = q
		hud.pop("VIRADA PERFEITA" if q > 0.95 else ("BOA VIRADA" if q > 0.45 else "VIRADA RUIM"), Hud.TEAL if q > 0.95 else (Hud.GOLD if q > 0.45 else Hud.CORAL))


func _touch(i: int) -> void:
	var pos := 0
	for r: Dictionary in run:
		if float(r["done"]) > 0.0:
			pos += 1
	run[i]["place"] = pos
	if pos == 1:
		cheer(1.0)
	var ln := int(run[i]["lane"])
	if sb.size() > 0:
		Props.board_text(sb, "t%d" % ln, "DESCL." if run[i]["dsq"] != "" else Sport.fmt_time(run[i]["done"]), Vector2(0.4, 0.29 - 0.095 * ln), 0.08, Props.CORAL if run[i]["dsq"] != "" else (Props.GOLD if pos == 1 else Color.WHITE))
	if i == me:
		var better := 1
		for r: Dictionary in run:
			if float(r["done"]) > 0.0 and float(r["done"]) < float(run[me]["done"]) and r["dsq"] == "":
				better += 1
		var rec := round == rounds - 1 and float(run[me]["done"]) < float(ev.get("rm", 0.0))
		hud.say("%dº LUGAR" % better, Sport.fmt_time(run[me]["done"]) + ("  ·  RECORDE MUNDIAL" if rec else ""), Hud.GOLD if better <= 3 else Hud.WHITE, 2.4)
		Sfx.play("recorde" if rec else "bipe_fino", 0.5)
		note("toque")
		if OS.has_environment("DBG"):
			print("PLACAR %s rodada %d fez %.2f alvo %.2f k %.3f lactato %.2f folego %.2f q %.2f parciais %s" % [ev["id"], round, float(run[me]["done"]), float(run[me]["tt"]), float(run[me]["k"]), float(run[me]["L"]), float(run[me]["B"]), my_q, str(splits)])
	elif OS.has_environment("DBG"):
		print("PLACAR   %s rodada %d raia %d %s plano %s alvo %.2f fez %.2f L %.2f %s" % [ev["id"], round, ln + 1, people[i]["pais"], run[i]["plan"], float(run[i]["tt"]), float(run[i]["done"]), float(run[i]["L"]), run[i]["dsq"]])
	if not Sport.draw_anim:
		return
	var a := ath[i]
	a.feel("feliz" if pos <= 3 and run[i]["dsq"] == "" else "exausto", 0.68, 2.1)
	a.arfar = 0.50 + float(run[i]["L"]) * 0.38
	for j in run.size():
		if absi(int(run[j]["lane"]) - ln) == 1 and float(run[j]["done"]) > 0.0:
			a.glance_at(ath[j], 1.15)
			ath[j].glance_at(a, 0.85)
			break
	_toque_fim(run[i], pos)


## Quem tocou a parede vira para a piscina, passa a mão no rosto, procura o placar e só então reage à colocação.
func _toque_fim(r: Dictionary, pos: int) -> void:
	r["fim_t"] = 0.0
	var n := run.size()
	r["nota"] = -0.6 if r["dsq"] != "" else (1.0 if pos == 1 else (0.6 if pos <= 3 else (0.0 if pos <= n / 2 + 1 else -0.5)))
	r["gira"] = PI * 0.86 * (1.0 if int(r["lane"]) % 2 == 0 else -1.0)


func _boia(i: int, dt: float) -> void:
	var r: Dictionary = run[i]
	if not Sport.draw_anim or not r.has("fim_t"):
		return
	var a := ath[i]
	var t0 := float(r["fim_t"]) + dt
	r["fim_t"] = t0
	var dr := _dir(int(r["lap"]))
	a.position = a.position.lerp(Vector3(_x(float(r["s"])) - dr * 0.62, Y, _lane_z(i)), 1.0 - exp(-dt * 4.0))
	a.rotation.y = PI / 2 * dr + float(r["gira"]) * smoothstep(0.35, 1.5, t0)
	var rig := Moves.boia(maxf(0.0, t0 - 0.35), float(r["nota"]), a.hip_h / 0.95, float(i) * 0.37)
	a.set_rig(rig, 0.35 if t0 < 0.4 else 0.1)
	a.grip = [0.2, 0.95 if float(r["nota"]) >= 0.7 and t0 > 1.6 else 0.2]
	if float(r["nota"]) >= 0.7 and water != null and t0 > 1.7 and t0 - dt <= 1.7:
		water.bate(a.position, 0.7, 0.3)


func _after(dt: float) -> void:
	super._after(dt)
	if not Sport.draw_anim or run.is_empty():
		return
	for i in run.size():
		_boia(i, dt)
	if water != null:
		water.avancar(dt)


## A posição do quadril é balística no voo. A ponta dos dedos fura a
## superfície antes do quadril, seguida pelo tronco e pelos pés.
const FLIGHT_TIME := 0.62
static func entry_height(u: float, hips: float, back: bool) -> float:
	var start := Y + 0.12 if back else 0.76 + hips * 0.69
	var end := Y-0.22
	return lerpf(start,end,u)+0.5*9.81*FLIGHT_TIME*FLIGHT_TIME*u*(1.0-u)


func _dive_anim(i: int) -> void:
	if not Sport.draw_anim:
		return
	var a := ath[i]
	if strokes[0] == "costas":
		# As costas já estão voltadas para a raia. A pelve começa
		# no apoio da barra e se alinha ao corpo ao estender os joelhos.
		var support := Vector3(0, 0.12, -0.32)
		a.play_keys([[0.0, {"hip": support, "rot": Vector3(-30, 0, 0), "al": Vector3(60, 30, 0), "ar": Vector3(60, 30, 0), "tl": Vector3(60, 5, 0), "kl": 60.0, "tr": Vector3(60, 5, 0), "kr": 60.0}],
			[0.3, {"hip": support * (1.0 - 0.3 / FLIGHT_TIME), "rot": Vector3(-80, 0, 0), "spine": Vector3(-28, 0, 0), "head": Vector3(-20, 0, 0), "al": Vector3(178, 10, 0), "ar": Vector3(178, 10, 0), "tl": Vector3(-6, 3, 0), "kl": 20.0, "tr": Vector3(-6, 3, 0), "kr": 20.0}],
			[0.62, {"hip": Vector3.ZERO, "rot": Vector3(-108, 0, 0), "spine": Vector3(-10, 0, 0), "al": Vector3(178, -6, 0), "ar": Vector3(178, -6, 0), "tl": Vector3(4, 2, 0), "kl": 6.0, "tr": Vector3(4, 2, 0), "kr": 6.0}]], {"blend": 0.08})
	else:
		a.play_keys([[0.0, {"rot": Vector3(72, 0, 0), "spine": Vector3(5, 0, 0), "al": Vector3(110, 10, 0), "ar": Vector3(110, 10, 0), "tl": Vector3(50, 3, 0), "kl": 60.0, "tr": Vector3(10, 3, 0), "kr": 40.0}],
			[0.13, {"rot":Vector3(69,0,0),"spine":Vector3(-7,0,0),"head":Vector3(7,0,0),"al":Vector3(161,7,0),"ar":Vector3(161,7,0),"tl":Vector3(23,3,0),"kl":25.0,"tr":Vector3(-7,3,0),"kr":13.0}],
			[0.28, {"rot": Vector3(86, 0, 0), "spine": Vector3(-6, 0, 0), "head": Vector3(10, 0, 0), "al": Vector3(176, 2, 0), "ar": Vector3(176, 2, 0), "tl": Vector3(0, 2, 0), "kl": 6.0, "tr": Vector3(-8, 2, 0), "kr": 10.0}],
			[0.48, {"rot":Vector3(113,0,0),"spine":Vector3(4,0,0),"head":Vector3(4,0,0),"al":Vector3(178,-5,0),"ar":Vector3(178,-5,0),"tl":Vector3(4,1,0),"kl":5.0,"tr":Vector3(4,1,0),"kr":5.0}],
			[0.62, {"rot": Vector3(117, 0, 0), "spine": Vector3(-4, 0, 0), "head": Vector3(2, 0, 0), "al": Vector3(178, -6, 0), "ar": Vector3(178, -6, 0), "tl": Vector3(2, 1, 0), "kl": 4.0, "tr": Vector3(2, 1, 0), "kr": 4.0}]], {"blend": 0.08})


# ------------------------------------------------------------------ desenho

func _place(i: int, dt: float) -> void:
	if not Sport.draw_anim:
		return
	var r: Dictionary = run[i]
	var a := ath[i]
	var lap := int(r["lap"])
	var x := _x(float(r["s"]))
	var z := _lane_z(i)
	var st: String = strokes[lap]
	# No nado dorsal a base continua olhando para a parede de saída.
	# O giro longitudinal fica na pose em vez de inverter o nó de uma vez.
	var dorsal := st == "costas"
	var fwd := PI / 2 * _dir(lap) * (-1.0 if dorsal else 1.0)
	match r["mode"]:
		"voo":
			var u := clampf(float(r["mt"]) / 0.62, 0, 1)
			var y := entry_height(u, a.hip_h, dorsal)
			if dorsal:
				a.position = Vector3(x + 0.35 * (1.0 - u), y - 0.12 * (1.0 - u), z)
			else:
				a.position = Vector3(x-0.30*(1.0-smoothstep(0.0,0.78,u)),y-a.hip_h,z)
		"sub":
			var mt := float(r["mt"])
			var d := float(r["s"]) - lap * 50.0
			var up := float(r["sub_at"]) if i != me else 13.0
			var dep := 0.75 * smoothstep(0.0, 0.5, mt) * (1.0 - smoothstep(up - 4.0, up, d))
			if st == "peito":
				dep = 0.7 * smoothstep(0.0, 0.5, mt) * (1.0 - smoothstep(0.3, 1.0, mt - float(r["pull"])) if float(r["pull"]) > 0.0 else 1.0)
			if lap > 0:
				x += _dir(lap) * 0.56 * (1.0 - smoothstep(0.0, 0.85, mt))
			a.position = Vector3(x, Y - 0.22 - dep, z)
			a.rotation.y = fwd
			if st == "peito":
				# desliza em flecha; depois da braçada os braços ficam junto às coxas
				var rig := Moves.golfinho(0.0, false)
				if float(r["pull"]) > 0.0:
					var k := smoothstep(0.0, 0.35, mt - float(r["pull"]))
					rig["al"] = Vector3(lerpf(178, 6, k), lerpf(-7, 14, sin(PI * k)), 0)
					rig["ar"] = rig["al"]
				a.set_rig(rig, 0.2)
			else:
				# A onda passa do tronco ao pé. A amplitude acompanha a
				# qualidade das pernadas, inclusive quando se deixa de bater.
				var amplitude := clampf(float(r["kp"]), 0.0, 1.0)
				var kick := Moves.golfinho(mt * 2.3, dorsal)
				kick.rot.x = lerpf(-90.0 if dorsal else 90.0, kick.rot.x, amplitude)
				kick.spine.x *= amplitude
				kick.head.x *= amplitude
				kick.tl.x *= amplitude
				kick.tr = kick.tl
				kick.kl = lerpf(4.0, float(kick.kl), amplitude)
				kick.kr = kick.kl
				if dorsal:
					kick.rot.y = 0.0
				a.set_rig(kick, 0.2)
			(fx[i] as GPUParticles3D).emitting = false
		"nado":
			# A distância oficial mede o toque. O quadril permanece atrás
			# das mãos e se aproxima da parede ao recolher as pernas.
			var left := float(lap + 1) * 50.0 - float(r["s"])
			var reach := 1.0 - smoothstep(0.25, 1.85, left)
			x -= _dir(lap) * reach * (0.52 if lap + 1 < laps else 0.45)
			var ph := float(r["ph"])
			var lift := 0.025 * (drive(st, ph) - 1.0)
			var side := 0.0
			if st in ["livre","costas"]:
				side = (0.024 + 0.020 * float(r["L"])) * sin(TAU * (ph + 0.13)) * (1.0 - reach)
			var surface := Y - 0.045 + lift - 0.021 * float(r["L"])
			var rise := 1.0 - exp(-dt * 8.0)
			a.position = Vector3(x, lerpf(a.position.y, surface, rise), z + side)
			a.rotation.y = fwd
			var rig: Dictionary
			match st:
				"livre":
					var br := sin(PI * clampf(1.0 - float(r["bt"]) / 0.45, 0, 1))
					var breath := float(r.get("breath_side", 1.0))
					rig = Moves.crawl(ph + 0.3, 1.0 - 0.14 * float(r["L"]), br * breath)
					rig.roll = float(rig.roll) + breath * br * 8.0
					rig.head.x -= br * 4.0
				"costas":
					rig = Moves.costas(ph + 0.4)
					rig.rot.y = 0.0
					# Antes da cambalhota o nadador já rola de bruços.
					if lap + 1 < laps and not _open_turn(lap):
						rig.roll = lerpf(float(rig.roll), 180.0, reach)
				"peito": rig = Moves.peito(fposmod(ph + 0.1, 1.0))
				_: rig = Moves.borboleta(fposmod(ph + 0.2, 1.0))
			a.set_rig(rig, 0.3)
		"vira":
			var open := _open_turn(lap - 1)
			var u := clampf(float(r["mt"]) / _turn_time(r, lap - 1), 0, 1)
			var incoming := _dir(lap - 1)
			var wall := 25.0 * incoming
			var was_back: bool = strokes[lap - 1] == "costas"
			var start_yaw := PI / 2 * incoming * (-1.0 if was_back else 1.0)
			var tuck := sin(PI * u)
			var depth := lerpf(0.07, 0.22, u) + 0.28 * tuck
			var clearance := lerpf(0.77, 0.86, u) - 0.24 * tuck
			a.position = Vector3(wall - incoming * clearance, Y - depth, z)
			var turn := smoothstep(0.18, 0.94, u)
			a.rotation.y = lerp_angle(start_yaw, fwd, turn)
			if open:
				# virada aberta: as duas mãos na parede, joelhos ao peito, gira de lado e empurra
				var tk := sin(PI * smoothstep(0.0, 1.0, u))
				var incline := lerpf(-86.0 if was_back else 86.0, -90.0 if dorsal else 90.0, turn) - 36.0 * tk
				a.set_rig({"hip": Vector3.ZERO, "rot": Vector3(incline, 0, 0), "spine": Vector3(30 * tk, 0, 0), "al": Vector3(lerpf(150, 176, u), 12, 0), "ar": Vector3(lerpf(150, 176, u), 12, 0), "el": 50.0 * tk, "er": 50.0 * tk,
					"tl": Vector3(100 * tk, 6, 0), "kl": 115.0 * tk, "tr": Vector3(100 * tk, 6, 0), "kr": 115.0 * tk}, 0.12)
			else:
				# A cambalhota gira em torno do eixo dos ombros. Compensa
				# o giro da base para manter o corpo alinhado com a raia.
				var k := smoothstep(0.0, 0.85, u)
				var pitch := (-1.0 if was_back else 1.0) * (90.0 + 180.0 * k)
				var yaw := -rad_to_deg(angle_difference(start_yaw, fwd)) * turn
				var roll := 180.0 if was_back else 180.0 * smoothstep(0.55, 1.0, u)
				a.set_rig({"hip": Vector3.ZERO, "rot": Vector3(pitch, yaw, 0), "roll": roll, "spine": Vector3(60 * sin(PI * k), 0, 0), "al": Vector3(lerpf(20, 175, k), 10, 0), "ar": Vector3(lerpf(20, 175, k), 10, 0), "tl": Vector3(110 * sin(PI * minf(k * 1.15, 1)) + 70 * k * (1 - smoothstep(0.75, 1.0, u)), 5, 0), "kl": 100.0 * sin(PI * minf(k, 0.9)), "tr": Vector3(110 * sin(PI * minf(k * 1.15, 1)) + 70 * k * (1 - smoothstep(0.75, 1.0, u)), 5, 0), "kr": 100.0 * sin(PI * minf(k, 0.9))}, 0.1)
			(fx[i] as GPUParticles3D).emitting = u < 0.4
		"fim":
			_boia(i, dt)
			(fx[i] as GPUParticles3D).emitting = false


## Mede a pose final, inclusive rolamento, recuperação do braço e troca
## de estilo. A distância oficial da prova continua medida em "s".
func _stroke_contact(i: int, r: Dictionary, dr: float, dt: float) -> void:
	var a := ath[i]
	var hip := a.bone_pos(Bn.RAIZ)
	var points := PackedVector3Array([a.palm(0), a.palm(1), a.bone_pos(Bn.DEDOS_PE_E), a.bone_pos(Bn.DEDOS_PE_D)])
	var spray: GPUParticles3D = fx[i]
	water.nadador(hip, Vector3(dr * float(r["v"]), 0, 0), 1.0, 0.0)
	var kick := 0.0
	var foot := hip
	if r.has("apoios"):
		var last: PackedVector3Array = r["apoios"]
		for j in 4:
			var power := water.contato(last[j], points[j], dt, j < 2)
			if j >= 2 and power > kick:
				kick = power
				foot = points[j]
	r["apoios"] = points
	spray.emitting = kick > 0.15
	if spray.emitting:
		spray.amount_ratio = clampf(kick, 0.12, 1.0)
		spray.global_position = Vector3(foot.x,Y,foot.z)


func _after_pose(dt: float) -> void:
	if not Sport.draw_anim or water == null or phase != "play" or dt <= 0.0:
		return
	if state != "prova":
		water.avancar(dt)
		return
	for i in people.size():
		var r: Dictionary = run[i]
		var dr := _dir(int(r["lap"]))
		var p := Vector3(_x(float(r["s"])), Y, _lane_z(i))
		var era: String = r["era"]
		if r["mode"] == "voo" and not r.has("punho"):
			var hands := (ath[i].palm(0)+ath[i].palm(1))*0.5
			if float(r.mt)>0.32 and hands.y<=Y+0.02:
				r["punho"] = true
				water.bate(Vector3(hands.x,Y,p.z),0.46,0.13)
		if r["mode"] == "nado":
			_stroke_contact(i, r, dr, dt)
		elif r["mode"] == "sub":
			var tail := ath[i].bone_pos(Bn.RAIZ)
			water.submerged(tail, Vector3(dr * float(r["v"]), 0, 0), float(r["kp"]), dt)
		elif era == "nado":
			r.erase("apoios")
			(fx[i] as GPUParticles3D).amount_ratio = 1.0
		if era != r["mode"]:
			if era == "voo":
				water.bate(p,lerpf(1.66,0.98,float(r.dive)),0.37)
			elif r["mode"] == "vira":
				(fx[i] as GPUParticles3D).global_position = p
				water.bate(p, 0.8)
			elif r["mode"] == "fim":
				water.bate(p, 0.5)
			r["era"] = r["mode"]
	water.avancar(dt)


## Linha do recorde e câmera de trilho.
func _extras() -> void:
	if not Sport.draw_anim:
		return
	var lead := 0.0
	for r: Dictionary in run:
		lead = maxf(lead, float(r["s"]))
	if dolly != null:
		dolly.position.x = lerpf(dolly.position.x, _x(minf(lead, total)), 0.08)
	var rm := float(ev.get("rm", 0.0))
	if wr != null and rm > 0.0 and round == rounds - 1:
		var s := total * gun / rm
		wr.visible = gun > 2.0 and s < total
		wr.position.x = _x(minf(s, total))


func _cams() -> void:
	var r: Dictionary = run[me]
	var z := _lane_z(me)
	var x := _x(float(r["s"]))
	var dr := _dir(int(r["lap"]))
	if state == "entre":
		cam.to(Vector3(1.5, 5.4, -4.5), Vector3(0.0, 4.8, -hz_board()), 42, 1.2)
	elif state == "prontos":
		cam.to(Vector3(-22.3, 1.5, z + 3.7), Vector3(-25.0, 1.05, z), 44, 2.5)
	elif r["mode"] in ["bloco", "voo"]:
		cam.to(Vector3(-21.2, 1.4, z + 5.6), Vector3(-23.4, 0.6, z), 48, 5.0)
	elif r["mode"] == "sub":
		cam.to(Vector3(clampf(x + dr * 2.6, -23.6, 23.6), 3.6, z + 5.2), Vector3(x + dr * 0.8, -0.4, z + 0.4), 44, 6.0)
	elif r["mode"] == "fim":
		cam.to(Vector3(x - dr * 3.6, 1.4, z + 1.8), Vector3(x, 0.0, z), 40, 2.5)
	else:
		var left := total - float(r["s"])
		if left < 12.0:
			cam.to(Vector3(25.0 * dr - dr * 6.0, 4.6, z + 9.0), Vector3(25.0 * dr - dr * 4.5, -0.1, z), 46, 2.2)
		else:
			cam.to(Vector3(clampf(x + dr * 4.4, -23.6, 23.6), 3.0, z + 6.2), Vector3(x + dr * 1.0, -0.1, z + 0.35), 44, 9.0)


func hz_board() -> float:
	return 4 * LANE + 9.9


func _order(final := false) -> Array:
	var rows: Array = []
	for i in people.size():
		var r: Dictionary = run[i]
		if final and float(r["done"]) < 0.0 and r["dsq"] == "":
			r["done"] = gun + (total - float(r["s"])) / maxf(1.4, float(r["v"])) if state != "fora" else float(r["tt"]) + rng.randfn(0.0, 0.1)
		if r["dsq"] != "" and (final or float(r["done"]) > 0.0):
			rows.append({"p": people[i], "valor": 99999.0, "txt": "DESCL."})
			continue
		var dn := float(r["done"]) > 0.0
		rows.append({"p": people[i], "valor": float(r["done"]) if dn else 5000.0 - float(r["s"]), "txt": Sport.fmt_time(r["done"]) if dn else ""})
	return Sport.rank(rows, true)


# ------------------------------------------------------------------ tela

func _hud(h: Hud) -> void:
	if phase == "intro":
		return
	var r: Dictionary = run[me]
	var fase := "Final" if round == rounds - 1 else "Eliminatória"
	if ev.has("fase"):
		fase = str(ev["fase"]["nome"])
	h.clock(Sport.fmt_time(maxf(0.0, gun if float(r["done"]) < 0.0 else float(r["done"]))), "%s  ·  %s  ·  RM %s" % [str(ev["prova"]), fase, Sport.fmt_time(float(ev.get("rm", 0.0)))])
	if state == "entre":
		var rows: Array = []
		for k in heat.size():
			var e: Dictionary = (heat[k] as Dictionary).duplicate()
			e["txt"] = "%s  ·  raia %d" % [e["txt"], int(SEED[k]) + 1]
			rows.append(e)
		h.board("ELIMINATÓRIA · raias da final", rows, 48.0, 48.0, 8, 520.0)
		h.hint("O melhor tempo nada na raia 4; as raias 1 e 8 pegam a marola da parede", -1, 26)
		return
	if state == "prontos":
		var rows: Array = []
		for i in people.size():
			rows.append({"p": people[i], "pos": int(run[i]["lane"]) + 1, "txt": str(people[i]["pais"])})
		rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["pos"]) < int(b["pos"]))
		h.board("%s · raias" % fase.to_upper(), rows)
		h.hint("Espere o bipe e aperte {a}. Sair antes desclassifica", -1, 32)
		return
	h.board(str(ev["prova"]), _order())
	h.bar(Rect2(h.W - 348, 168, 300, 10), float(r["s"]) / total, Hud.CORAL)
	if state == "fora" or float(r["done"]) > 0.0:
		return
	var lap := int(r["lap"])
	var st: String = strokes[lap]
	var d := float(r["s"]) - lap * 50.0
	var lact := float(r["L"])
	h.bar(Rect2(h.W - 348, 226, 300, 16), lact, Hud.TEAL if lact < 0.65 else Hud.CORAL, Vector2(-1, -1), Vector2(-1, -1), "Ácido lático" + ("  ·  TRAVANDO" if lact > 0.65 else ""))
	if st == "livre" or r["mode"] == "sub":
		var br := float(r["B"])
		h.bar(Rect2(h.W - 348, 284, 300, 16), br, Hud.TEAL if br > 0.3 else Hud.CORAL, Vector2(-1, -1), Vector2(-1, -1), "Fôlego" + ("  ·  RESPIRE" if br < 0.3 and r["mode"] == "nado" else ""))
	if msg_t < 1.1:
		h.text(Vector2(h.W * 0.5, h.H - 232), msg, 26, Color(msg_c, 1.0 - maxf(0.0, msg_t - 0.7) * 2.5), "destaque", 0, 6)
	if r["mode"] == "bloco":
		h.hint("{a} SALTAR!", -1, 44)
	elif r["mode"] == "sub":
		if st == "peito":
			var mt := float(r["mt"])
			if float(r["pull"]) < 0.0:
				h.ring(mt / 1.0, absf(mt - 1.0) < 0.14, "down", "BRAÇADA")
			else:
				var u := mt - float(r["pull"])
				h.ring(u / 0.9, absf(u - 0.9) < 0.14, "up", "PERNADA E SOBE")
			h.hint("Filipina: {down} uma braçada longa, depois {up} pernada para subir", h.H - 50, 26)
		else:
			# régua dos 15 m
			var q := Rect2(h.W * 0.5 - 300, h.H - 150, 600, 22)
			h.slab(q.grow_individual(34, 46, 34, 30), Color(Hud.NAVY, 0.82), 20)
			h.rect(q, Color(1, 1, 1, 0.13), 5)
			h.draw_rect(Rect2(q.position.x + q.size.x * 13.5 / 16.0, q.position.y, q.size.x * 1.5 / 16.0, q.size.y), Color(Hud.GOLD, 0.8))
			h.draw_rect(Rect2(q.position.x + q.size.x * 15.0 / 16.0, q.position.y, q.size.x / 16.0, q.size.y), Color(Hud.CORAL, 0.9))
			h.draw_rect(Rect2(q.position.x + q.size.x * clampf(d / 16.0, 0, 1) - 3, q.position.y - 7, 6, q.size.y + 14), Hud.WHITE)
			h.text(Vector2(q.position.x, q.position.y - 24), "SUBMERSO  %s m" % Sport.num(d, 1), 24, Hud.WHITE, "numero", -1)
			h.text(Vector2(q.end.x, q.position.y - 24), "LIMITE 15 m", 22, Hud.CORAL if d > 13.5 else Hud.DIM, "texto_forte", 1)
			h.bar(Rect2(q.position.x, q.end.y + 8, q.size.x, 8), float(r["kp"]), Hud.TEAL)
			h.hint("{down} repetido ondula  ·  {a} sobe antes dos 15 m" + ("  ·  no livre, suba perto dos 10 m" if st == "livre" else ""), h.H - 50, 24)
	elif r["mode"] == "nado":
		rh.draw(h, h.H - 128)
		var gear := int(r["gear"])
		h.text(Vector2(h.W * 0.5 + 400, h.H - 128), ["POUPANDO", "CRUZEIRO", "FORÇANDO"][gear + 1], 26, [Hud.TEAL, Hud.WHITE, Hud.CORAL][gear + 1], "destaque", -1, 6)
		var left := 50.0 - d
		var last := lap == laps - 1
		var idl := 0.7 if last else (0.55 if _open_turn(lap) else 0.9)
		if left < 7.0 and not r.has("wall%d" % lap):
			var two := _two_hands(lap)
			var c := Vector2(h.W * 0.5, h.H - 290)
			h.ring(1.0 - (left - idl) / 6.0, absf(left - idl) < 0.3, "l" if two else "a", ("DUAS MÃOS" if two else ("TOQUE" if last else "VIRE")), c - Vector2(46 if two else 0, 0))
			if two:
				h.ring(1.0 - (left - idl) / 6.0, absf(left - idl) < 0.3, "r", "", c + Vector2(46, 0))
		var wall := "{l}+{r} juntos na parede" if _two_hands(lap) else "{a} na parede"
		h.hint({"livre": rh.cue() + " no ritmo  ·  {up} respira", "costas": rh.cue() + " no ritmo", "peito": "{down} puxa, {up} desliza", "borboleta": "{down} ondula, {up} braçada"}[st] + "  ·  {x} força, {b} poupa  ·  " + wall, h.H - 50, 23)


# ------------------------------------------------------------------ robô de teste

var _bot_k := 0
func _bot(_dt: float) -> void:
	for k: String in ["a", "b", "x", "y", "l", "r"]:
		Ctl.bot_btn[k] = false
	Ctl.bot_dir = Vector2.ZERO
	_bot_k += 1
	var test := OS.get_environment("NADO")      # testes: "queima", "15m", "umamao"
	if state == "prontos" and test == "queima" and set_t < 1.0:
		Ctl.bot_btn["a"] = true
	if state != "prova":
		return
	var r: Dictionary = run[me]
	var lap := int(r["lap"])
	var st: String = strokes[lap]
	var d := float(r["s"]) - lap * 50.0
	match r["mode"]:
		"bloco": Ctl.bot_btn["a"] = gun > 0.2
		"sub":
			if st == "peito":
				if float(r["pull"]) < 0.0:
					Ctl.bot_dir.y = -1.0 if float(r["mt"]) > 0.98 else 0.0
				else:
					Ctl.bot_dir.y = 1.0 if float(r["mt"]) - float(r["pull"]) > 0.88 else 0.0
			else:
				Ctl.bot_dir.y = -1.0 if kick_t > 0.36 and _bot_k % 2 == 0 else 0.0
				Ctl.bot_btn["a"] = d > ({"livre": 9.3 if lap == 0 else 6.5}.get(st, 12.6 if lap == 0 else 10.6) as float) and test != "15m"
		"nado":
			rh.bot(0.6, rng)
			var u := float(r["s"]) / total
			var g := _plan_gear(r["plan"], u, float(r["L"]))
			Ctl.bot_btn["x"] = g > 0
			Ctl.bot_btn["b"] = g < 0
			if st == "livre" and float(r["B"]) < 0.32 and 50.0 - d > 4.0:
				Ctl.bot_dir.y = 1.0
			var left := 50.0 - d
			if _two_hands(lap):
				var on := left < 0.62
				Ctl.bot_btn["l"] = on
				Ctl.bot_btn["r"] = on and test != "umamao"
			else:
				Ctl.bot_btn["a"] = left < (0.8 if lap == laps - 1 else 1.0)
