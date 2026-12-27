class_name Climbing
extends FieldEvent
## Escalada guiada (uma subida com corda: leitura da via, escolha de sequência, costuras, descanso e magnésio)
## e boulder (quatro problemas de estilos diferentes, com duas zonas, topo e tentativas contadas).
## Base das duas: segure {a} para carregar o impulso e solte dentro da faixa da próxima agarra. Os braços cansam
## conforme o tipo de agarra e a inclinação. Nas bifurcações, {left} e {right} escolhem a agarra.

const COST := [0.55, 1.5, 1.2, 0.95]
const KN := ["agarrão", "abaulada", "reglete", "pinça"]
const COLS := ["#ffc83d", "#17c3b2", "#ff5a4e", "#8f6bff"]
const BAND := [0.17, 0.095, 0.105, 0.13]
const LEAD_N := 30
const LEAD_T := 120.0
const BOUL_T := 60.0
## Estilos do boulder: gasto de braço, largura da faixa e a regra própria de cada um.
const STY := [
	{"n": "PLACA", "d": "Equilíbrio: impulso de menos não sai do lugar; impulso demais derruba.", "drain": 0.40, "band": 0.92},
	{"n": "TETO", "d": "Força: os braços acabam depressa. Não pare no meio.", "drain": 2.0, "band": 1.18},
	{"n": "COORDENAÇÃO", "d": "Salto longo: ao pegar a agarra, aperte {a} de novo para segurar o balanço.", "drain": 1.15, "band": 1.0},
	{"n": "REGLETE", "d": "Técnica: faixas finas. Escovar e passar magnésio no chão ajuda.", "drain": 1.25, "band": 0.80},
]
const RIG_FALL := {"rot": Vector3(-14, 0, 0), "spine": Vector3(16, 0, 0), "al": Vector3(110, 35, 0), "ar": Vector3(95, 40, 0), "el": 35.0, "er": 40.0, "tl": Vector3(55, 14, 0), "tr": Vector3(35, 12, 0), "kl": 60.0, "kr": 45.0}
const RIG_HANG := {"rot": Vector3(-10, 0, 0), "spine": Vector3(12, 0, 0), "al": Vector3(60, 28, 0), "ar": Vector3(55, 30, 0), "el": 70.0, "er": 75.0, "tl": Vector3(62, 12, 0), "tr": Vector3(48, 10, 0), "kl": 75.0, "kr": 60.0}
const MAT_H := 0.4
const MAT_VIA := 0.3

var lead := true
var walls: Array[ClimbWall] = []
var routes: Array = []             # por parede: passos [{o: [{p, k, pula?, t}], def, zona?}]
var clipsets: Array = []           # por parede: costuras [{i, p (mundo), q (na parede), side, ok}]
var zones: Array = []              # por parede: [passo da zona baixa, passo da zona alta]
var wx: Array[float] = []          # centro de cada parede
var wall: ClimbWall
var route: Array = []
var clips: Array = []
var c: Climber
var root: Array[Node3D] = []
var at_i := 1                      # último passo alcançado
var hand := 0                      # mão que faz o próximo movimento
var hk := [0, 0]                   # tipo da agarra em cada mão
var sel := 0                       # opção escolhida para o próximo passo
var force := 0.0
var load_on := false
var stam := 1.0
var clock := 90.0
var tries_n := 0
var prob := 0
var mode := "sobe"                 # ler, chao, sobe, cai, topo
var mt := 0.0
var plus := false                  # caiu indo para a próxima agarra (o "+" da guiada)
var chalk_n := 0                   # agarras ainda com magnésio fresco
var brushed := false
var busy_t := 0.0
var busy_what := ""                # costura, magnesio, escova
var busy_clip := {}
var away := false                  # mão livre fora da parede (descanso, magnésio, costura)
var ret_p := Vector2.ZERO
var swing_t := 0.0                 # > 0: precisa segurar o balanço depois do salto
var best_pts := 0.0
var top_left := 0.0                # tempo que sobrou ao costurar o topo
var got := ""
var stopped := ""
var dyn := false
var fresh := true                  # soltou o botão desde o último alcance
var ropes: Array = []
var bel: Athlete                   # segurador
var chalk: GPUParticles3D
var marks3d: Array = []
var read_marks: Node3D
var boards: Array = []
var tags: Array = []               # etiquetas de zona e topo por parede
# rival em cena (o anterior na guiada; o do problema ao lado no boulder)
var gi := 0
var g: Climber
var g_pts: Array = []
var g_i := 0
var g_end := 0
var g_top := false
var g_state := "fora"
var g_t := 0.0
var g_wall := -1
var _lower_time := 0.0
var _retry: Approach
var _rival_retry: Approach
var _first_hold := Transform3D.IDENTITY
var _mat_start := Transform3D.IDENTITY
var g_rope: MeshInstance3D
var _bt := 0.0
var _bn := 0.0
var _brest := false
var _pf := false
var _slack := 1.5
var _fall_t := 0.0


func _casting() -> Array:
	return [[P(), str(ev["kit"])], [people[(me + 1) % people.size()], str(ev["kit"]), false]]


func A(_i := -1) -> Athlete:
	return ath[0]


func _setup() -> void:
	lead = str(ev["p"]["tipo"]) == "guiada"
	gi = (me + 1) % people.size()
	tries = 1 if lead else 4
	sum_mode = not lead
	unit = "agarras" if lead else "pontos"
	dec = 1
	quiet = true
	foul_chance = 0.0
	wait_len = 3.2
	hype_base = 0.3
	Stage.sky(self, "noite" if lead else "dia", 30.0)
	Stage.ground(self, "concreto", Vector2(76, 76), Vector3(0, -0.02, 10))
	var rg := RandomNumberGenerator.new()
	rg.seed = rng.randi() % 5000
	if lead:
		_wall(rg, [[2.6, 4.0], [4.2, 16.0], [4.8, 30.0], [3.4, 12.0]], 0.0, 4.4, Color("#e6e8ee"), Color("#cfd4e0"), -1)
		_venue_lead()
	else:
		_wall(rg, [[4.7, -8.0]], -8.4, 2.6, Color("#f0d9a8"), Color("#e4c47e"), 0)
		_wall(rg, [[1.3, 10.0], [2.1, 35.0], [1.6, 55.0]], -2.8, 2.6, Color("#bfe0e6"), Color("#9ccfd8"), 1)
		_wall(rg, [[4.7, 12.0]], 2.8, 2.6, Color("#e2c4dc"), Color("#cfa4c8"), 2)
		_wall(rg, [[1.6, 5.0], [3.1, 20.0]], 8.4, 2.6, Color("#d6e2c0"), Color("#bcd09c"), 3)
		_venue_boulder()
	chalk = Fx.burst(self, "magnesio", 26)
	for i in 2:
		var mb := Build.new()
		mb.color(Color.WHITE if i == 0 else Color("#9aa3b8"), 0.5)
		mb.glow = 2.0 if i == 0 else 0.6
		mb.ring(Vector3.ZERO, 0.19 if i == 0 else 0.15, 0.012, Vector3.BACK, 28, 6)
		var mk := mb.node(null, false)
		add_child(mk)
		marks3d.append(mk)
	# rival em cena
	g = null
	g_rope = ClimbWall.rope(self, Color("#3ad0ff"))
	g_rope.visible = false
	ath[1].visible = false
	_load_prob(0)
	if not lead:
		_stand()


# ------------------------------------------------------------------ vias

func _step(x: float, s: float, k: int) -> Dictionary:
	return {"o": [{"p": Vector2(x, s), "k": k, "t": ""}], "def": 0}


## Bifurcação "pula": a opção curta é a agarra ruim deste passo; a longa salta direto para a agarra do passo seguinte.
func _fork_skip(r: Array, j: int, bad: int) -> void:
	if j + 1 >= r.size() - 0:
		return
	var a: Dictionary = r[j]["o"][0]
	var nx: Dictionary = r[j + 1]["o"][0]
	a["k"] = bad
	a["t"] = "curto"
	var far := {"p": nx["p"], "k": nx["k"], "pula": true, "t": "longo"}
	# a curta fica do lado oposto ao da longa, para a escolha por direção ser clara
	var px: float = r[j - 1]["o"][0]["p"].x
	var sd := -1.0 if (nx["p"] as Vector2).x >= px else 1.0
	a["p"] = Vector2(px + sd * 0.42, (a["p"] as Vector2).y)
	r[j]["o"] = [a, far] if sd < 0.0 else [far, a]
	r[j]["def"] = 0 if sd < 0.0 else 1


## Bifurcação lateral: uma agarra ruim perto e uma boa longe, do outro lado. As duas levam ao passo seguinte.
func _fork_side(r: Array, j: int, bad: int, good: int, hw: float) -> void:
	var a: Dictionary = r[j]["o"][0]
	var p: Vector2 = a["p"]
	var sd := -1.0 if p.x > 0.0 else 1.0
	a["k"] = bad
	a["t"] = "perto"
	var far := {"p": Vector2(clampf(p.x + sd * 0.95, -hw + 0.5, hw - 0.5), p.y + 0.12), "k": good, "t": "longe"}
	r[j]["o"] = [far, a] if sd < 0.0 else [a, far]
	r[j]["def"] = 1 if sd < 0.0 else 0


func _gen_lead(rg: RandomNumberGenerator, w: ClimbWall, hw: float) -> Array:
	var r: Array = [_step(-0.2, 1.55, 0), _step(0.22, 1.6, 0)]
	var top := w.top - 0.5
	var gap := (top - 1.6) / LEAD_N
	var px := 0.0
	for i in LEAD_N:
		var last := i == LEAD_N - 1
		var s := 1.6 + gap * (i + 1) + (0.0 if last else rg.randf_range(-0.12, 0.12) * gap)
		var side := 1.0 if i % 2 else -1.0
		px = clampf(px * 0.78 + side * rg.randf_range(0.10, 0.5) + rg.randf_range(-0.22, 0.22), -hw + 1.1, hw - 1.1)
		var hard := i / float(LEAD_N)
		var k := 0
		if not last and i % 5 != 4:
			k = [0, 3, 2, 1][mini(3, int(rg.randf() * (1.5 + 2.9 * hard)))]
		r.append(_step(px, s, k))
	for i in LEAD_N:
		if i % 10 == 8 and i + 3 < r.size():
			_fork_skip(r, i + 2, 2 if i < 15 else 1)
		elif i % 10 == 1:
			_fork_side(r, i + 2, 2, 0 if i < 14 else 3, hw)
	return r


func _gen_boulder(rg: RandomNumberGenerator, w: ClimbWall, hw: float, sty: int) -> Array:
	var n: int = [7, 7, 6, 8][sty]
	var r: Array = [_step(-0.22, 1.55, 0), _step(0.2, 1.6, 0)]
	var top := w.top - 0.42
	var gap := (top - 1.6) / n
	var px := 0.0
	var kinds: Array = [[2, 1, 2, 1, 2, 3, 0], [0, 3, 0, 3, 0, 3, 0], [3, 0, 3, 0, 3, 0], [2, 2, 1, 2, 2, 3, 2, 0]][sty]
	for i in n:
		var side := 1.0 if i % 2 else -1.0
		var spread := 0.75 if sty == 0 else 0.5
		px = clampf(px * 0.7 + side * rg.randf_range(0.25, spread) + rg.randf_range(-0.15, 0.15), -hw + 0.9, hw - 0.9)
		r.append(_step(px, 1.6 + gap * (i + 1) + (0.0 if i == n - 1 else rg.randf_range(-0.06, 0.06)), int(kinds[i])))
	var mid := 2 + n / 2 - 1
	match sty:
		0:
			_fork_side(r, mid, 1, 3, hw)
		1:
			_fork_skip(r, mid, 3)
		2:
			# o salto: a agarra de cima fica longe de propósito
			_fork_skip(r, mid, 2)
			_fork_skip(r, mid + 2, 1)
		3:
			_fork_side(r, mid, 2, 3, hw)
			_fork_skip(r, mid + 2, 1)
	zones.append([2 + int(roundf(n * 0.36)), 2 + int(roundf(n * 0.72))])
	return r


func _wall(rg: RandomNumberGenerator, prof: Array, x: float, hw: float, c1: Color, c2: Color, sty: int) -> void:
	var w := ClimbWall.new(prof, Vector3(x, 0, 0))
	var nd := Node3D.new()
	add_child(nd)
	root.append(nd)
	var idx := walls.size()
	w.build(nd, -hw, hw, c1, c2, 1.6, Color(COLS[idx % 4]) if not lead else Color("#22262f"))
	var r: Array = _gen_lead(rg, w, hw) if lead else _gen_boulder(rg, w, hw, sty)
	if lead:
		zones.append([0, 0])
	var b := Build.new()
	# volumes: alguns debaixo de agarras da via, outros soltos na parede
	var vc := c2.darkened(0.25) if not lead else Color("#3a4152")
	var under: Array = [7, 14, 20, 26, 31] if lead else [3, r.size() - 3]
	for j: int in under:
		if j < r.size():
			var q: Vector2 = r[j]["o"][int(r[j]["def"])]["p"]
			w.volume(b, q.x, q.y - 0.05, rg.randf_range(0.5, 0.75), rg.randf_range(0.4, 0.6), rg.randf_range(0.16, 0.28), vc.lightened(rg.randf() * 0.12), 0.32)
	for i in 5 if lead else 2:
		var q := Vector2(rg.randf_range(0.55, 0.85) * hw * (1.0 if i % 2 else -1.0), rg.randf_range(1.2, w.top - 1.2))
		var free := true
		for st: Dictionary in r:
			for o: Dictionary in st["o"]:
				if absf((o["p"] as Vector2).x - q.x) < 1.2 and absf((o["p"] as Vector2).y - q.y) < 1.0:
					free = false
		if free:
			w.volume(b, q.x, q.y, rg.randf_range(0.45, 0.8), rg.randf_range(0.45, 0.8), rg.randf_range(0.2, 0.4), Color(COLS[(i + idx) % 4]).darkened(0.35), 0.2)
	var col := Color(COLS[idx % 4]) if not lead else Color("#ff5a4e")
	for st: Dictionary in r:
		for o: Dictionary in st["o"]:
			if not o.has("pula"):
				w.hold(b, o["p"].x, o["p"].y, o["k"], col, rg.randf_range(-0.4, 0.4), 1.15)
	# apoios de pé e agarras de outras vias
	var n := r.size()
	for i in n * 2:
		var q := Vector2(rg.randf_range(-hw + 0.3, hw - 0.3), rg.randf_range(0.5, w.top - 0.6))
		w.hold(b, q.x, q.y, 2 if i % 3 else 3, Color("#5a6274") if i % 2 else Color("#7a8294"), rg.randf() * 6.0, 0.7)
	var cs: Array = []
	if lead:
		# costuras: a cada quatro passos e uma no topo
		var k := 4
		while k < n:
			var last := k >= n - 1
			var j := mini(k, n - 1)
			var p: Vector2 = r[j]["o"][int(r[j]["def"])]["p"]
			var sd := 1.0 if (cs.size() % 2) == 0 else -1.0
			var q := Vector2(clampf(p.x + sd * 0.42, -hw + 0.3, hw - 0.3), p.y + (0.32 if last else 0.12))
			var t := w.at(q.x, q.y)
			cs.append({"i": j, "p": PropsEscalada.quickdraw(b, t, Color("#f08a1c") if not last else Color("#58e08a")), "q": q - Vector2(0, 0.25), "side": sd, "ok": false, "top": last})
			if last:
				break
			k = mini(k + 4, n - 1)
		var tt := w.at(r[-1]["o"][0]["p"].x - 0.45, r[-1]["o"][0]["p"].y + 0.05)
		Stage.label(nd, "TOPO", tt.origin + tt.basis.z * 0.03, 0.2, Color("#101426"))
	else:
		# marcas de saída, zonas e topo
		for j in 2:
			PropsEscalada.tape(b, w.at(r[j]["o"][0]["p"].x, r[j]["o"][0]["p"].y), Color("#101218"), 2)
		var z: Array = zones[idx]
		var names := ["ZONA 5", "ZONA 10"]
		for zi in 2:
			var st: Dictionary = r[int(z[zi])]
			for o: Dictionary in st["o"]:
				if not o.has("pula"):
					var zt := w.at(o["p"].x + 0.34, o["p"].y)
					PropsEscalada.tape(b, w.at(o["p"].x, o["p"].y), Color("#1d5fd0"), 1)
					Stage.label(nd, names[zi], zt.origin + zt.basis.z * 0.02, 0.13, Color("#101426"))
		var tt := w.at(r[-1]["o"][0]["p"].x + 0.4, r[-1]["o"][0]["p"].y)
		PropsEscalada.tape(b, w.at(r[-1]["o"][0]["p"].x, r[-1]["o"][0]["p"].y), Color("#d6242c"), 2)
		Stage.label(nd, "TOPO 25", tt.origin + tt.basis.z * 0.03, 0.15, Color("#101426"))
		var hd := w.at(0, w.top).origin
		Stage.label(nd, "%d · %s" % [idx + 1, str(STY[sty]["n"])], hd + Vector3(0, 0.36, 0.2 + maxf(0.0, w.pts[-1].y) * 0.0 + 0.16), 0.3)
	nd.add_child(b.node())
	walls.append(w)
	routes.append(r)
	clipsets.append(cs)
	wx.append(x)


# ------------------------------------------------------------------ cenário

func _venue_lead() -> void:
	var w := walls[0]
	var b := Build.new()
	PropsEscalada.mat(b, Vector3(0, 0, 3.4), 10.4, 7.2, MAT_VIA)
	# rolo de corda e lona no pé da via
	b.color(Color("#30364f"), 0.9).mat("lona")
	b.box(Vector3(2.4, 0.31, 4.6), Vector3(1.3, 0.02, 1.3))
	b.color(Color("#ff7a3a"), 0.8).mat("tecido")
	for i in 5:
		b.ring(Vector3(2.4 + 0.02 * sin(i * 2.1), 0.33 + 0.02 * i, 4.6 + 0.02 * cos(i * 1.7)), 0.3 - 0.03 * i, 0.012, Vector3.UP, 20, 6)
	PropsEscalada.chalk_bucket(b, Props.xf(Vector3(-2.6, 0.3, 2.2)))
	PropsEscalada.brush(b, Props.xf(Vector3(-4.7, 0.0, 0.5), 0.0), 3.2)
	PropsEscalada.brush(b, Props.xf(Vector3(4.75, 0.0, 0.5), 0.0), 2.6)
	for sx: float in [-1.0, 1.0]:
		PropsEscalada.pillar(b, Vector3(sx * 4.7, 0, -0.3), 0.6, 14.2, 1.6, Color("#ff5a4e"))
	Props.bench(b, Props.xf(Vector3(-6.4, 0, 7.4), 55.0), 2.6)
	Props.bag(b, Props.xf(Vector3(-5.2, 0, 6.6), 20.0))
	add_child(b.node())
	PropsEscalada.frame(self, w, -4.4, 4.4, 4.8, 1.6)
	var topc := w.at(0, w.top).origin
	PropsEscalada.canopy(self, topc + Vector3(0, 0.75, 0), 5.0, 3.4, true)
	Stage.label(self, "GUIADA · JOGOS MUNDIAIS 2028", topc + Vector3(0, 0.38, 0.24), 0.36)
	# segurador com a corda
	var rr := RandomNumberGenerator.new()
	rr.seed = 57
	bel = Cast.make(Person.create("USA", "m", "tecnico", rr), "arbitro")
	add_child(bel)
	bel.position = Vector3(1.9, 0.3, 4.9)
	bel.rotation.y = PI
	bel.set_process(false)
	bel.grip = [0.9, 0.9]
	bel.set_rig({"al": Vector3(62, 6, 0), "el": 58.0, "ar": Vector3(28, 8, 0), "er": 84.0, "spine": Vector3(-8, 0, 0)}, 0.0)
	for i in 18:
		ropes.append(ClimbWall.rope(self, Color("#ff7a3a")))
	# juízes, montadores de via, isolamento, câmeras e placar
	Props.officials(self, Props.xf(Vector3(-7.2, 0, 8.6), 60.0), 3.4, {"txt": "JUÍZES", "mon": 2})
	Props.officials(self, Props.xf(Vector3(7.4, 0, 9.4), -60.0), 2.6, {"txt": "MONTADORES DE VIA", "mon": 1, "col": Props.TEAL})
	Props.people(self, PropsEscalada.isolation(self, Props.xf(Vector3(-11.5, 0, -3.5), 20.0)), true, 19)
	Props.camera_crew(self, Props.facing(Vector3(5.6, 0, 9.8), Vector3(0, 7, 2)))
	Props.camera_crew(self, Props.facing(Vector3(-4.4, 0, 12.2), Vector3(0, 8, 2)), 2.6)
	var pb := Build.new()
	Props.people(self, Props.photo_row(pb, Vector3(-2.8, 0, 10.6), Vector3(2.8, 0, 10.6), 5, Vector3(0, 8, 2)), true, 14)
	add_child(pb.node())
	boards.append(Props.scoreboard(self, Props.xf(Vector3(7.6, 0, 3.0), -32.0), 4.0, 2.2, 2.4, "GUIADA"))
	Stage.stand(self, Vector3(-20, 0, 21), Vector3(20, 0, 21), 16, {})
	Stage.stand(self, Vector3(-13.5, 0, 2), Vector3(-13.5, 0, 14), 12, {})
	Stage.stand(self, Vector3(13.5, 0, 14), Vector3(13.5, 0, 2), 12, {})
	PropsEscalada.plaza(self, 9.6, 14.0, [Vector3(-16.5, 0, 18.5), Vector3(16.5, 0, 18.5)])
	Entorno.cidade(self, Rect2(-38, -28, 76, 76), {"sd": 7, "y": -0.03})
	# marcas da leitura da via (só aparecem na observação)
	read_marks = Node3D.new()
	add_child(read_marks)
	var r: Array = routes[0]
	for j in range(2, r.size()):
		var st: Dictionary = r[j]
		var p: Vector2 = st["o"][int(st["def"])]["p"]
		var t := w.at(p.x, p.y)
		if (st["o"] as Array).size() > 1:
			Stage.label(read_marks, "ESCOLHA", t.origin + t.basis.z * 0.2 + Vector3(0, 0.3, 0), 0.2, Color("#ffc83d"))
		elif int(st["o"][0]["k"]) == 0 and j < r.size() - 1:
			Stage.label(read_marks, "DESCANSO", t.origin + t.basis.z * 0.2 + Vector3(0, 0.3, 0), 0.17, Color("#58e08a"))
	for cl: Dictionary in clipsets[0]:
		Stage.label(read_marks, "COSTURA" if not bool(cl["top"]) else "COSTURA DO TOPO", (cl["p"] as Vector3) + Vector3(0.5 * float(cl["side"]), 0, 0.1), 0.13, Color("#ff9d4a"))
	read_marks.visible = false


func _venue_boulder() -> void:
	var b := Build.new()
	PropsEscalada.mat(b, Vector3(0, 0, 3.2), 23.0, 6.6, MAT_H, Color("#2f6f6a"))
	var seats: Array = []
	for i in walls.size():
		var x := wx[i]
		var w := walls[i]
		PropsEscalada.frame(self, w, -2.6, 2.6, 3.6, 1.6)
		# divisória entre os problemas, escova, balde e a cadeira do juiz
		PropsEscalada.pillar(b, Vector3(x - 2.75, MAT_H - 0.02, -0.2), 0.22, 5.0 - MAT_H, 1.8, Color(COLS[i % 4]))
		PropsEscalada.brush(b, Props.xf(Vector3(x + 2.35, MAT_H, 0.45), 0.0), 2.4)
		PropsEscalada.chalk_bucket(b, Props.xf(Vector3(x - 2.1, MAT_H, 1.1), 30.0 * i))
		seats.append(Props.chair(b, Props.facing(Vector3(x + 1.9, 0, 7.4), Vector3(x, 2.0, 0)), Props.CORAL))
		boards.append(Props.scoreboard(self, Props.xf(Vector3(x - 2.75, 4.9, 0.78)), 1.3, 0.7, 0.0, ""))
	PropsEscalada.pillar(b, Vector3(wx[-1] + 2.75, MAT_H - 0.02, -0.2), 0.22, 5.0 - MAT_H, 1.8, Color(COLS[0]))
	Props.people(self, seats, true, 41)
	# cadeiras de espera, de costas para a parede
	var wait: Array = []
	for i in 6:
		wait.append(Props.chair(b, Props.xf(Vector3(-12.6, 0, 8.6 + 0.0) + Vector3(0.7 * i, 0, 0), 0.0)))
	Props.people(self, wait, true, 43)
	Props.cooler(b, Props.xf(Vector3(-13.8, 0, 8.4), 0.0))
	Props.bag(b, Props.xf(Vector3(-8.0, 0, 8.9), 30.0))
	Props.barrier(b, Vector3(-13.5, 0, 10.6), Vector3(13.5, 0, 10.6))
	add_child(b.node())
	PropsEscalada.canopy(self, Vector3(0, 5.0, 0), 11.6, 5.4, false)
	Stage.label(self, "BOULDER · JOGOS MUNDIAIS 2028", Vector3(0, 7.1, 5.0), 0.5)
	Props.officials(self, Props.xf(Vector3(9.5, 0, 9.0), -20.0), 3.4, {"txt": "JUÍZES", "mon": 2})
	Props.officials(self, Props.xf(Vector3(4.6, 0, 9.2), 0.0), 2.4, {"txt": "MONTADORES", "mon": 1, "col": Props.TEAL})
	Props.people(self, PropsEscalada.isolation(self, Props.xf(Vector3(-17.5, 0, -2.0), 35.0)), true, 19)
	Props.camera_crew(self, Props.facing(Vector3(12.6, 0, 8.4), Vector3(0, 2, 0)))
	Props.camera_crew(self, Props.facing(Vector3(-1.0, 0, 12.6), Vector3(0, 2, 0)), 2.2)
	var pb := Build.new()
	Props.people(self, Props.photo_row(pb, Vector3(-4.0, 0, 9.6), Vector3(2.0, 0, 9.6), 6, Vector3(0, 2, 0)), true, 14)
	add_child(pb.node())
	Stage.stand(self, Vector3(-20, 0, 17), Vector3(20, 0, 17), 16, {})
	Stage.stand(self, Vector3(-16.5, 0, 2), Vector3(-16.5, 0, 12), 12, {})
	Stage.stand(self, Vector3(16.5, 0, 12), Vector3(16.5, 0, 2), 12, {})
	PropsEscalada.plaza(self, 13.2, 12.0, [])
	Entorno.cidade(self, Rect2(-38, -28, 76, 76), {"sd": 7, "y": -0.03})


# ------------------------------------------------------------------ começo de cada via

func _load_prob(i: int) -> void:
	prob = i
	wall = walls[i]
	route = routes[i]
	clips = clipsets[i]
	c = Climber.new(A(), func(x: float, s: float) -> Transform3D: return wall.at(x, s))
	c.chao = MAT_VIA if lead else MAT_H
	for st: Dictionary in route:
		for o: Dictionary in st["o"]:
			c.holds.append(o["p"])
	_grab_start()


func _grab_start() -> void:
	c.start(route[0]["o"][0]["p"], route[1]["o"][0]["p"])
	at_i = 1
	hand = 0
	hk = [0, 0]
	force = 0.0
	load_on = false
	plus = false
	away = false
	busy_t = 0.0
	swing_t = 0.0
	mode = "sobe"
	mt = 0.0
	sel = int(route[2]["def"])
	fresh = false


## Em pé no colchão, de frente para o problema.
func _stand() -> void:
	mode = "chao"
	mt = 0.0
	c.free = {}
	var p: Vector2 = route[0]["o"][0]["p"]
	A().transform = Transform3D(Basis(Vector3.UP, PI), Vector3(wx[prob] + p.x + 0.2, MAT_H, 1.25))
	if draw_anim:
		A().play("parado", {"blend": 0.3})


func _nmax() -> int:
	return route.size() - 2


func _begin(i: int) -> void:
	_retry = null
	_rival_retry = null
	_load_prob(i)
	if not lead and i > 0:
		# Outro problema, outra parede. Abre o novo plano com a via inteira.
		cam.cut(Vector3(wx[i] + 1.6, 2.1, 7.6), Vector3(wx[i], 2.25, 0.6), 46)
	tries_n = 0
	best_pts = 0.0
	got = ""
	stopped = ""
	chalk_n = 0
	brushed = false
	stam = 1.0
	if lead:
		clock = LEAD_T
		mode = "ler"
		mt = 0.0
		for cl: Dictionary in clips:
			cl["ok"] = false
		read_marks.visible = true
		# quem já escalou aparece no placar; o anterior ainda está na parede
		for k in people.size():
			if k != me and (k == gi or k % 2 == 0) and (marks[k] as Array).is_empty():
				marks[k].append(_lead_mark(k))
		_ghost_lead()
		hud.say("LEITURA DA VIA", "Veja os descansos, as costuras e as escolhas. {a} começa a subir.".replace("{a}", Ctl.label("a")), Hud.GOLD, 2.6)
	else:
		clock = BOUL_T
		_stand()
		_ghost_boulder()
		hud.say("PROBLEMA %d DE 4 · %s" % [i + 1, str(STY[i]["n"])], str(STY[i]["d"]).replace("{a}", Ctl.label("a")), Hud.GOLD, 3.0)
	_board3d()


func _opt(j: int, k := -1) -> Dictionary:
	var st: Dictionary = route[j]
	return st["o"][int(st["def"]) if k < 0 else mini(k, (st["o"] as Array).size() - 1)]


func _hp() -> Vector2:
	return ret_p if away else c.h[hand]


## Impulso certo para a agarra escolhida (0..1) e meia largura da faixa.
func _need() -> Vector2:
	var q := _opt(at_i + 1, sel)
	var d := (q["p"] as Vector2).distance_to(_hp())
	var want := clampf(0.22 + (d - 0.35) * 0.50, 0.22, 0.92)
	var w: float = BAND[int(q["k"])]
	w *= lerpf(0.72, 1.0, clampf(stam * 1.6, 0, 1)) * byd(1.25, 1.0, 0.82) * ease_k()
	if chalk_n > 0:
		w *= 1.2
	if lead:
		# a via aperta perto do topo
		w *= lerpf(1.0, 0.62, float(at_i) / route.size())
	else:
		w *= 0.74 * float(STY[prob]["band"]) * (0.9 if at_i > route.size() - 4 else 1.0)
		if brushed and int(q["k"]) in [1, 2]:
			w *= 1.22
	if q.has("pula"):
		w *= 0.9
	return Vector2(want, w)


# ------------------------------------------------------------------ laço

func _tick(dt: float) -> void:
	mt += dt
	if bel != null:
		bel.look = A().global_position + Vector3(0, 1.0, 0)
		bel.advance(dt)
	_ghost_step(dt)
	match mode:
		"ler":
			if acting and (mt > 0.8 and Ctl.hit("a") or mt > 16.0):
				mode = "sobe"
				mt = 0.0
				fresh = false
				read_marks.visible = false
				hud.pop("VALENDO: %s" % Sport.fmt_time(clock, 0), Hud.WHITE)
			c.step(dt)
			c.place()
		"chao":
			_ground(dt)
		"sobe":
			if acting:
				clock -= dt
				_climb(dt)
			else:
				c.step(dt)
				c.place()
		"cai":
			if acting and not lead:
				clock -= dt
			_falling(dt)
		"topo":
			if mt > 0.55 and lead and draw_anim:
				_festeja_topo(c.a, wall, mt - 0.55, dt)
			else:
				c.step(dt)
				c.place()
	if acting and clock <= 0.0 and mode in ["sobe", "chao"]:
		hud.pop("TEMPO!", Hud.CORAL)
		if mode == "sobe":
			stopped = "tempo"
		_close()
	if OS.has_environment("DEPURA") and int(t / 4.0) != int((t - dt) / 4.0):
		print("  t=%.1f modo %s stam %.2f away %s busy %.2f %s load %s hk %s hand %d b %s a %s mov %s/%s fresh %s" % [t, mode, stam, away, busy_t, busy_what, load_on, hk, hand, Ctl.held("b"), Ctl.held("a"), c.busy(0), c.busy(1), fresh])
	_rope()
	_cams()
	if int(t * 4.0) != int((t - dt) * 4.0):
		_board3d()


## Topo costurado: senta na corda, afasta-se da parede e soca o ar para a torcida.
func _festeja_topo(a: Athlete, w: ClimbWall, t0: float, dt: float) -> void:
	var n := w.at(0, w.top - 0.6).basis.z
	if t0 < 0.62:
		a.position += n * 0.75 * dt
	a.basis = a.basis.slerp(Basis(Vector3.UP, PI * 0.72), 1.0 - exp(-dt * 3.2))
	var soco := maxf(0.0, sin(t0 * 6.4)) * (1.0 - smoothstep(1.4, 1.9, t0))
	a.set_rig(RIG_HANG.merged({"hip": Vector3(0, a.hip_h, 0), "ar": Vector3(lerpf(118.0, 172.0, soco), 16, 0), "er": lerpf(70.0, 8.0, soco), "head": Vector3(-10, 14, 0), "spine": Vector3(2, 0, 0)}, true), 0.35 if t0 < 0.05 else 0.08)
	a.grip = [0.9, 1.0]


func _anchor() -> Vector3:
	for i in range(clips.size() - 1, -1, -1):
		if bool(clips[i]["ok"]):
			return clips[i]["p"]
	return wall.at(0.4, 2.6).origin + Vector3(0, 0, 0.3)


func _clip_next() -> Dictionary:
	for cl: Dictionary in clips:
		if not bool(cl["ok"]):
			return cl
	return {}


func _hand_away(to: Vector2, dur := 0.3) -> void:
	if not away:
		ret_p = c.h[hand]
		away = true
	c.grab(hand, to, dur)
	c.vel = Vector2.ZERO


func _hand_back(dur := 0.22) -> void:
	if away:
		away = false
		c.grab(hand, ret_p, dur)
		c.vel = Vector2.ZERO


func _climb(dt: float) -> void:
	var over := maxf(0.0, -wall.at(0, c.body.y).basis.z.y)      # quanto a parede avança
	var moving := (c.busy(0) or c.busy(1)) and not away
	var drain := (0.012 + 0.030 * over) * (float(COST[hk[0]]) + float(COST[hk[1]])) * 0.5
	drain *= 2.3 if lead else 2.6 * float(STY[prob]["drain"])
	var resting := false
	var can := not moving and not load_on and swing_t <= 0.0
	var hold_k: int = hk[1 - hand]            # a mão que fica na parede
	if busy_t > 0.0:
		# costurando ou passando magnésio: uma mão só segura o corpo
		busy_t -= dt
		drain = (0.012 + 0.030 * over) * float(COST[hold_k]) * (1.7 if busy_what == "costura" else 1.3)
		if busy_t <= 0.0:
			_busy_done()
	elif can and lead and Ctl.hit("x") and not _clip_next().is_empty():
		_clip_try()
	elif can and Ctl.hit("y"):
		busy_what = "magnesio"
		busy_t = 0.9
		_hand_away(c.body + Vector2(0.26 if hand == 1 else -0.26, -0.12))
	elif can and Ctl.held("b"):
		# descansa: solta um braço e sacode. Só recupera em agarra boa (ou em pé na placa).
		resting = true
		var slab := not lead and prob == 0
		if hold_k == 0 or slab:
			stam = minf(1.0, stam + dt * (0.11 if hold_k == 0 else 0.05))
			drain = 0.0
		elif hold_k == 3:
			stam = minf(1.0, stam + dt * 0.02)
			drain *= 0.5
		else:
			drain *= 0.7
		if not away:
			_hand_away(c.body + Vector2(0.3 if hand == 1 else -0.3, -0.2))
		elif not c.busy(hand) and fmod(mt, 0.5) < dt:
			c.grab(hand, c.body + Vector2(0.3 if hand == 1 else -0.3, -0.2 + 0.08 * sin(mt * 9.0)), 0.2)
			c.vel = Vector2.ZERO
	if away and not resting and busy_t <= 0.0:
		_hand_back()
	stam = maxf(0.0, stam - drain * dt * (1.15 - 0.3 * float(P()["forca"])) * byd(0.75, 1.0, 1.2))
	c.shake = clampf((0.35 - stam) * 3.0, 0.0, 1.0)
	if swing_t > 0.0:
		# salto de coordenação: segurar o balanço
		swing_t -= dt
		if Ctl.hit("a"):
			swing_t = 0.0
			fresh = false
			hud.pop("SEGUROU", Hud.TEAL, Vector2(-1, -1), 0.8)
			c.vel *= 0.3
		elif swing_t <= 0.0:
			_fall("O BALANÇO ARRANCOU DA AGARRA")
			return
	elif at_i < route.size() - 1 and (can or load_on and not moving) and busy_t <= 0.0 and not resting:
		var st: Dictionary = route[at_i + 1]
		if (st["o"] as Array).size() > 1 and not load_on:
			if Ctl.hit("left"):
				sel = 0
			elif Ctl.hit("right"):
				sel = 1
		var need := _need()
		if Ctl.held("a") and not load_on and fresh and not away and not c.busy(hand):
			fresh = false
			load_on = true
			force = 0.0
		if load_on:
			force = minf(1.0, force + dt * (1.15 + 0.22 * game_plan))
			if Ctl.up("a") or not Ctl.held("a") or force >= 1.0:
				load_on = false
				_reach(need)
	if not Ctl.held("a"):
		fresh = true
	c.reach_len = lerpf(c.reach_len, force if load_on else 0.0, 1.0 - exp(-dt * 10.0))
	if stam <= 0.0 and mode == "sobe":
		if load_on:
			plus = true
		_fall("OS BRAÇOS CANSARAM")
		return
	c.step(dt)
	c.place()


func _clip_try() -> void:
	var cl := _clip_next()
	if at_i < int(cl["i"]) - (0 if bool(cl["top"]) else 1):
		hud.pop("A COSTURA AINDA ESTÁ LONGE", Hud.WHITE, Vector2(-1, -1), 0.8)
		return
	busy_what = "costura"
	busy_clip = cl
	var cross := (float(cl["side"]) > 0.0) != (hand == 1)
	busy_t = 0.55 + (0.35 if at_i < int(cl["i"]) else 0.0) + (0.3 if cross else 0.0)
	_hand_away(cl["q"], busy_t * 0.6)
	if cross:
		hud.pop("COSTURA CRUZADA", Hud.WHITE, Vector2(-1, -1), 0.7)


func _busy_done() -> void:
	busy_t = 0.0
	match busy_what:
		"costura":
			busy_clip["ok"] = true
			Sfx.play("ferro", 0.35, 1.6)
			note("costurou no passo %d" % at_i)
			if bool(busy_clip["top"]):
				_top()
				return
			hud.pop("COSTUROU", Hud.TEAL, Vector2(-1, -1), 0.8)
		"magnesio":
			chalk_n = 3
			if draw_anim:
				Fx.at(chalk, c.world(c.h[hand], 0.25))
			hud.pop("MAGNÉSIO", Hud.WHITE, Vector2(-1, -1), 0.7)
	busy_what = ""
	_hand_back()


func _reach(need: Vector2) -> void:
	var q := _opt(at_i + 1, sel)
	var to: Vector2 = q["p"]
	var e := absf(force - need.x)
	var over := force - need.x
	var far := to.distance_to(_hp())
	stam = maxf(0.0, stam - (1.0 + 0.29 * game_plan) * (0.012 + 0.022 * maxf(0.0, far - 0.6) + 0.02 * maxf(0.0, over)))
	note("impulso %.2f pedia %.2f folga %.2f (%s)" % [force, need.x, need.y, KN[int(q["k"])]])
	force = 0.0
	plus = true
	if e > need.y:
		var slab := not lead and prob == 0
		if slab and over < 0.0 and e < need.y * 3.0:
			# na placa, pouco impulso só não sai do lugar
			hud.pop("FALTOU IMPULSO", Hud.WHITE, Vector2(-1, -1), 0.8)
			stam = maxf(0.0, stam - 0.03)
			return
		var lim := 2.3 if lead else 1.5
		if slab and over > 0.0 and e < need.y * 1.45:
			# passou um pouco do ponto: o pé raspa na placa, mas segura
			hud.pop("O PÉ RASPOU", Hud.CORAL, Vector2(-1, -1), 0.8)
			stam = maxf(0.0, stam - 0.08)
			c.vel += Vector2(rng.randf_range(-1, 1), -1.0)
			return
		if slab and over > 0.0 or e > need.y * lim and int(q["k"]) != 0 or e > need.y * (lim + 0.9) or q.has("pula") and e > need.y * 1.5:
			_fall("PERDEU O EQUILÍBRIO" if slab else "ERROU A AGARRA")
			return
		stam = maxf(0.0, stam - 0.10)
		hud.pop("NÃO SEGUROU", Hud.CORAL, Vector2(-1, -1), 0.85)
		c.vel += Vector2(rng.randf_range(-1, 1), -1.8)
		Sfx.play("passo", 0.7, 0.8)
		cam.shake = 0.12
		return
	_hand_back(0.01)
	dyn = far > 1.15
	c.grab(hand, to, 0.26 + 0.12 * far)
	at_i += 2 if q.has("pula") else 1
	hk[hand] = int(q["k"])
	hand = 1 - hand
	plus = false
	chalk_n = maxi(0, chalk_n - 1)
	Sfx.play("passo", 0.6, 1.1)
	if e < need.y * 0.35:
		stam = minf(1.0, stam + 0.025)
		hud.pop("PERFEITO", Hud.TEAL, Vector2(-1, -1), 0.7)
	if draw_anim:
		Fx.at(chalk, c.world(to, 0.05))
	if dyn:
		cheer(0.55)
		if not lead:
			swing_t = 0.75 * ease_k()
			c.vel += Vector2(rng.randf_range(-2.0, 2.0), 0.0)
	if at_i < route.size() - 1:
		sel = int(route[at_i + 1]["def"])
	note("passo %d de %d, energia %.2f" % [at_i - 1, _nmax(), stam])
	if lead:
		hype = maxf(hype, 0.3 + 0.6 * (at_i - 1) / float(_nmax()))
		# o juiz para a tentativa de quem passa duas agarras de uma costura sem costurar
		var cl := _clip_next()
		if not cl.is_empty() and not bool(cl["top"]) and at_i > int(cl["i"]) + 2:
			stopped = "costura"
			at_i = int(cl["i"]) + 2
			hud.pop("COSTURA PULADA: O JUIZ ENCERRA A TENTATIVA", Hud.CORAL)
			Sfx.play("apito", 0.7)
			_fall("")
			return
		if at_i >= route.size() - 1:
			hud.pop("ÚLTIMA AGARRA: COSTURE O TOPO", Hud.GOLD, Vector2(-1, -1), 0.9)
	else:
		_zone_check()
		if at_i >= route.size() - 1:
			_top()


func _zone_check() -> void:
	var z: Array = zones[prob]
	var v := 0.0
	var nm := ""
	if at_i >= route.size() - 1:
		v = 25.0
		nm = "TOPO"
	elif at_i >= int(z[1]):
		v = 10.0
		nm = "ZONA ALTA"
	elif at_i >= int(z[0]):
		v = 5.0
		nm = "ZONA BAIXA"
	if v <= 0.0:
		return
	var pts := v - 0.1 * (tries_n - 1)
	if pts > best_pts + 0.001 and nm != got:
		best_pts = pts
		got = nm
		if nm != "TOPO":
			hud.pop("%s  %s" % [nm, Sport.num(pts, 1)], Hud.GOLD)
			cheer(0.6)
		_board3d()


func _top() -> void:
	mode = "topo"
	top_left = maxf(clock, 0.0)
	mt = 0.0
	busy_what = ""
	away = false
	var to: Vector2 = _opt(route.size() - 1)["p"]
	c.grab(hand, to + Vector2(0.16 if hand == 1 else -0.16, 0.0), 0.35)
	cheer(1.0)
	note("topo")
	after(1.9 if lead else 1.0, _close)


func _fall(why: String) -> void:
	if mode != "sobe":
		return
	mode = "cai"
	mt = 0.0
	_fall_t = 0.0
	load_on = false
	busy_t = 0.0
	busy_what = ""
	away = false
	swing_t = 0.0
	var n: Vector3 = wall.at(0, c.body.y).basis.z
	_slack = maxf(1.2, ((c.a.position + Vector3(0, 1.0, 0)) - _anchor()).length() * 1.05) if lead else 0.0
	c.fall(n * 1.1 + Vector3(0, 0.3, 0))
	if why != "":
		hud.pop(why, Hud.CORAL)
	Sfx.play("vento_passa", 0.6)
	Sfx.aww(0.7)
	cam.shake = 0.3
	note("queda no passo %d%s (%s)" % [at_i - 1, "+" if plus else "", why])
	if draw_anim:
		A().set_rig(RIG_FALL.merged({"hip": Vector3(0, A().hip_h, 0)}), 0.2)
	if lead:
		after(1.9, _close)


func _falling(dt: float) -> void:
	c.step(dt)
	_fall_t += dt
	if c.free.is_empty():
		return
	if lead:
		# a corda segura na última costura, balança e o segurador baixa
		if float(c.free["t"]) > 0.35:
			var v: Vector3 = c.free["v"]
			var anchor := _anchor()
			var d := (c.free["p"] as Vector3) - anchor
			if _fall_t > 1.3 and (c.free["p"] as Vector3).y > 0.9:
				_slack += dt * 2.6
			if d.length() > _slack:
				var n := d.normalized()
				v -= n * maxf(v.dot(n), 0.0) * 1.15
				c.free["p"] = anchor + n * _slack
			c.free["v"] = v * (1.0 - 1.4 * dt)
	else:
		var p: Vector3 = c.free["p"]
		if p.y <= MAT_H:
			c.free["p"] = Vector3(p.x, MAT_H, maxf(p.z, 1.0))
			c.free["v"] = Vector3.ZERO
			mode = "chao"
			mt = 0.0
			brushed = false
			stam = clampf(stam + 0.08, 0.18, 1.0)
			Sfx.play("queda", 0.7)
			if draw_anim:
				A().play("queda" if tries_n % 2 else "agachado", {"blend": 0.12, "from": 0.6})
	c.place()


## No colchão entre as tentativas: descansar, escovar, magnésio ou subir. O relógio não para.
func _ground(dt: float) -> void:
	if not acting:
		return
	clock -= dt
	if busy_t > 0.0:
		busy_t -= dt
		if busy_t <= 0.0:
			if busy_what == "escova":
				brushed = true
				hud.pop("AGARRAS ESCOVADAS", Hud.TEAL, Vector2(-1, -1), 0.8)
			else:
				chalk_n = 4
				hud.pop("MAGNÉSIO", Hud.WHITE, Vector2(-1, -1), 0.7)
			busy_what = ""
			_stand()
		return
	if mt < 0.9 and tries_n > 0:
		return
	if tries_n > 0 and mt < 1.4 and not c.free.is_empty():
		var start: Vector2 = route[0]["o"][0]["p"]
		c.free = {}
		_retry = Approach.new(A(), Vector3(wx[prob] + start.x + 0.2, MAT_H, 1.25), PI, Callable(), Vector3.INF, [])
		Reage.lance(A(), -0.45)
	if _retry != null:
		if not _retry.advance(A(), dt, 1.0):
			return
		_retry = null
		_stand()
		mt = 1.4
	if Ctl.held("b"):
		stam = minf(1.0, stam + dt * 0.11)
	elif Ctl.hit("x") and not brushed:
		busy_what = "escova"
		busy_t = 3.2
		if draw_anim:
			A().set_rig({"hip": Vector3(0, A().hip_h, 0), "al": Vector3(150, 10, 0), "el": 20.0, "ar": Vector3(20, 8, 0), "er": 30.0, "spine": Vector3(-6, 0, 0)}, 0.3)
			Fx.at(chalk, wall.at(_opt(mini(3, route.size() - 1))["p"].x, 2.4).origin + Vector3(0, 0, 0.2))
	elif Ctl.hit("y") and chalk_n < 4:
		busy_what = "magnesio"
		busy_t = 1.2
		if draw_anim:
			Fx.at(chalk, A().global_position + Vector3(0, 1.0, 0.2))
	elif Ctl.hit("a") and clock > 2.0:
		tries_n += 1
		_grab_start()
		if tries_n > 1:
			hud.pop("TENTATIVA %d" % tries_n, Hud.WHITE)
		note("tentativa %d, energia %.2f" % [tries_n, stam])


func score() -> float:
	if not lead:
		return best_pts
	if mode == "topo":
		# topo empatado decide no relógio: quem gastou menos tempo fica na frente
		return _nmax() + 0.6 + 0.3 * clampf(top_left / LEAD_T, 0.0, 1.0)
	return float(at_i - 1) + (0.5 if plus and stopped == "" else 0.0)


func _lead_txt(v: float) -> String:
	if v < 0.0:
		return "sem marca"
	if v > _nmax() + 0.55:
		var sec := int(roundf(LEAD_T * (1.0 - clampf((v - _nmax() - 0.6) / 0.3, 0.0, 1.0))))
		return "TOPO %d:%02d" % [sec / 60, sec % 60]
	return "%d%s" % [int(v), "+" if v - floorf(v) > 0.25 else ""]


func _close() -> void:
	if not acting:
		return
	var v := score()
	if lead:
		hud.say("TOPO" if mode == "topo" else "AGARRA " + _lead_txt(v), "Corda costurada no topo. No empate vale o tempo." if mode == "topo" else ("Tentativa encerrada pelo juiz" if stopped == "costura" else ("Acabou o tempo" if stopped == "tempo" else "O + vale por ter saído para a agarra seguinte" if plus else "")), Hud.GOLD, 2.6)
		cheer(clampf(v / _nmax(), 0.2, 1.0))
		done(v)
	else:
		hud.say("%s pontos" % Sport.num(v, 1), ("Topo" if got == "TOPO" else ("Zona alta" if got == "ZONA ALTA" else ("Zona baixa" if got == "ZONA BAIXA" else "Sem pontos"))) + " · %d tentativa%s" % [maxi(tries_n, 1), "" if tries_n <= 1 else "s"], Hud.GOLD if v > 0.0 else Hud.CORAL, 2.6)
		cheer(clampf(v / 25.0, 0.2, 1.0))
		done(snappedf(v, 0.1))
	_board3d()


func _lead_mark(i: int) -> float:
	var u := clampf((power(i) - 0.35) / 0.65, 0.0, 1.05)
	var n := LEAD_N
	var reach := athlete_plan(i)
	var tg := n * (0.60 + 0.48 * u) + rng.randfn(-0.5 * reach, 3.0 + 0.7 * reach)
	if tg >= n - 0.5 and rng.randf() < 0.5 + 0.3 * u:
		# topo: os fortes sobem mais depressa
		return n + 0.6 + 0.3 * clampf(lerpf(0.28, 0.55, u) + 0.052 * reach + rng.randfn(0.0, 0.08), 0.05, 0.75)
	return clampf(floorf(tg), 6.0, n - 1.0) + (0.5 if rng.randf() < 0.55 else 0.0)


func _rivals_try() -> void:
	for i in people.size():
		if i == me:
			continue
		if lead:
			if (marks[i] as Array).is_empty():
				marks[i].append(_lead_mark(i))
		else:
			marks[i].append(rival_mark(i))


func rival_mark(i: int) -> float:
	var u := clampf((power(i) - 0.35) / 0.65, 0.0, 1.05)
	var hd: float = [0.0, 0.06, 0.14, 0.09][clampi(attempt, 0, 3)]
	# Nos blocos mais difíceis o salto alcança a última agarra,
	# mas a recepção instável pode derrubar antes da zona.
	var reach := athlete_plan(i)
	var ptop := clampf(0.25 + 0.66 * u - hd + (hd - 0.04) * reach, 0.03, 0.93)
	var r := rng.randf()
	var k := mini(rng.randi_range(0, 3), rng.randi_range(0, 5))
	if r < ptop:
		return 25.0 - 0.1 * k
	if r < ptop + (1.0 - ptop) * 0.55:
		return 10.0 - 0.1 * k
	if r < ptop + (1.0 - ptop) * (0.88 - 0.08 * reach):
		return 5.0 - 0.1 * k
	return 0.0


func standings() -> Array:
	if not lead:
		return super.standings()
	var rows: Array = []
	for i in people.size():
		var b := best(i)
		rows.append({"p": people[i], "valor": b, "txt": _lead_txt(b) if b >= 0.0 else "a subir", "i": i})
	return Sport.rank(rows)


# ------------------------------------------------------------------ rival em cena

func _ghost_make(wi: int) -> void:
	g_wall = wi
	var w := walls[wi]
	g = Climber.new(ath[1], func(x: float, s: float) -> Transform3D: return w.at(x, s))
	g.chao = MAT_VIA if lead else MAT_H
	g_pts = []
	for st: Dictionary in routes[wi]:
		g_pts.append(st["o"][int(st["def"])]["p"])
		for o: Dictionary in st["o"]:
			g.holds.append(o["p"])
	ath[1].visible = draw_anim


## O competidor anterior termina a subida dele enquanto o jogador lê a via.
func _ghost_lead() -> void:
	_ghost_make(0)
	var m := float(marks[gi][0])
	g_top = m > _nmax() + 0.55
	g_end = clampi(int(m) + 1, 3, g_pts.size() - 1)
	g_i = maxi(1, g_end - 5)
	var a0: Vector2 = g_pts[g_i - 1]
	var a1: Vector2 = g_pts[g_i]
	if a0.x <= a1.x:
		g.start(a0, a1)
	else:
		g.start(a1, a0)
	g_state = "sobe"
	g_t = 1.0


## No boulder os problemas rodam ao mesmo tempo: um rival tenta o problema ao lado.
func _ghost_boulder() -> void:
	_ghost_make((prob + 1) % walls.size())
	_ghost_try()


func _ghost_try() -> void:
	g.start(g_pts[0], g_pts[1])
	_first_hold = ath[1].transform
	g.free = {}
	g_i = 1
	var u := clampf((power(gi) - 0.35) / 0.65, 0.0, 1.0)
	g_top = rng.randf() < 0.2 + 0.4 * u
	g_end = g_pts.size() - 1 if g_top else rng.randi_range(3, g_pts.size() - 2)
	g_state = "sobe"
	g_t = 1.2


func _ghost_step(dt: float) -> void:
	if g == null or g_state == "fora":
		return
	var a: Athlete = ath[1]
	match g_state:
		"sobe":
			g_t -= dt
			if g_t <= 0.0:
				if g_i >= g_end:
					g_state = "topo" if g_top else "cai"
					_lower_time = 0.0
					g_t = 1.6
					if not g_top:
						if lead:
							if draw_anim:
								a.set_rig(RIG_HANG.merged({"hip": Vector3(0, a.hip_h, 0)}), 0.25)
						else:
							g.fall(walls[g_wall].at(0, g.body.y).basis.z * 1.0 + Vector3(0, 0.3, 0))
							if draw_anim:
								a.set_rig(RIG_FALL.merged({"hip": Vector3(0, a.hip_h, 0)}), 0.2)
				else:
					g_i += 1
					g.grab(g_i % 2, g_pts[g_i], 0.45)
					g_t = rng.randf_range(0.95, 1.5) if lead else rng.randf_range(1.1, 1.9)
			if g_state == "sobe":
				g.step(dt)
				g.place()
		"topo":
			g.step(dt)
			g.place()
			g_t -= dt
			if g_t <= 0.0:
				g_state = "cai"
				if lead:
					if draw_anim:
						a.set_rig(RIG_HANG.merged({"hip": Vector3(0, a.hip_h, 0)}), 0.25)
				else:
					g.fall(Vector3(0, 0, 0.8))
					if draw_anim:
						a.set_rig(RIG_FALL.merged({"hip": Vector3(0, a.hip_h, 0)}), 0.2)
		"cai":
			if lead:
				# baixado na corda pelo segurador dele
				g_t += dt
				_lower_time += dt
				var payout := 3.2 * smoothstep(0.0, 0.24, _lower_time)
				g.body.y = maxf(1.0, g.body.y - dt * payout)
				var tw := walls[0].at(g.body.x, g.body.y)
				var clearance := walls[0].at(0, minf(g.body.y + 3.0, walls[0].top)).origin.z + 0.2
				var target := Vector3(tw.origin.x, maxf(0, tw.origin.y - a.hip_h + 0.1), maxf(tw.origin.z + 0.6, clearance))
				# O cabo recebe o peso sem trocar o atleta de lugar na primeira folga.
				a.position = a.position.move_toward(target, dt * (2.0 + payout))
				a.basis = a.basis.slerp(Basis(Vector3.UP, PI), 1.0 - exp(-dt * 9.0))
				if g.body.y <= 1.01 and a.position.distance_to(target) < 0.02:
					g_state = "fora"
					a.play("parado", {"blend": 0.35})
					Reage.lance(a, 0.9 if g_top else -0.4)
			else:
				g.step(dt)
				var p: Vector3 = g.free["p"]
				if p.y <= MAT_H:
					g.free["p"] = Vector3(p.x, MAT_H, maxf(p.z, 1.0))
					g.free["v"] = Vector3.ZERO
					g_state = "chao"
					g_t = rng.randf_range(4.0, 7.0)
					if draw_anim:
						a.play("agachado", {"blend": 0.15, "from": 0.6})
				g.place()
		"chao":
			g_t -= dt
			if g_t <= 0.0:
				if g_top:
					g_state = "fora"
					if draw_anim:
						a.play("parado", {"blend": 0.3})
						Reage.lance(a, 0.9)
				else:
					var mat := _first_hold.origin
					mat.y = MAT_H
					_rival_retry = Approach.new(a, mat, _first_hold.basis.get_euler().y, Callable(), Vector3.INF, [])
					Reage.lance(a, -0.45)
					g_state = "retorna"
		"retorna":
			a.basis = a.basis.slerp(Basis(Vector3.UP, a.rotation.y), 1.0 - exp(-dt * 10.0))
			if _rival_retry.advance(a, dt, 1.0):
				_rival_retry = null
				_mat_start = a.transform
				g_t = 0.0
				g_state = "apoia"
		"apoia":
			g_t += dt
			a.transform = _mat_start.interpolate_with(_first_hold, smoothstep(0, 0.32, g_t))
			if g_t >= 0.32:
				_ghost_try()
	if lead:
		g_rope.visible = a.visible and g_state != "fora"
		if g_rope.visible:
			ClimbWall.span(g_rope, a.global_transform * Vector3(0, a.hip_h + 0.1, 0.12), walls[0].at(g.body.x * 0.5 - 1.2, walls[0].top - 0.2).origin + Vector3(0, 0, 0.1))


# ------------------------------------------------------------------ corda, câmera, placar e robô

func _rope() -> void:
	if not lead or not draw_anim:
		return
	var pts: Array = [bel.global_transform * Vector3(0.12, 1.12, 0.34)]
	var first := true
	var end := A().global_transform * Vector3(0, A().hip_h, 0.12)
	for cl: Dictionary in clips:
		if not bool(cl["ok"]):
			break
		if first:
			# barriga da corda entre o segurador e a primeira costura
			var a: Vector3 = pts[0]
			var b: Vector3 = cl["p"]
			for k in 3:
				var u := (k + 1) / 4.0
				pts.append(a.lerp(b, u) + Vector3(0, -0.5 * sin(PI * u) * (1.0 - u), 0.25 * sin(PI * u)))
			first = false
		pts.append(cl["p"])
	if first:
		var a: Vector3 = pts[0]
		for k in 3:
			var u := (k + 1) / 4.0
			pts.append(a.lerp(end, u) + Vector3(0, -0.4 * sin(PI * u), 0.1 * sin(PI * u)))
	pts.append(end)
	for i in ropes.size():
		var m: MeshInstance3D = ropes[i]
		m.visible = i < pts.size() - 1
		if m.visible:
			ClimbWall.span(m, pts[i], pts[i + 1])


func _board3d() -> void:
	if boards.is_empty():
		return
	if lead:
		var d: Dictionary = boards[0]
		Props.board_text(d, "n", "%s  %s" % [str(P()["pais"]), str(P()["sobrenome"]).to_upper()], Vector2(0, 0.14), 0.15)
		Props.board_text(d, "t", Sport.fmt_time(maxf(clock, 0.0), 0), Vector2(-0.24, -0.16), 0.3, Props.GOLD)
		Props.board_text(d, "h", ("TOPO" if mode == "topo" else "%d%s" % [maxi(at_i - 1, 0), "+" if plus and mode == "cai" else ""]), Vector2(0.24, -0.16), 0.3, Color("#58e08a"))
		Props.board_text(d, "s", "TEMPO                 AGARRA", Vector2(0, -0.4), 0.08, Color("#a9b5d6"))
		return
	for i in boards.size():
		var d: Dictionary = boards[i]
		var on := i == prob and acting
		var txt := Sport.fmt_time(maxf(clock, 0.0), 0) if on else ("-" if i >= (marks[me] as Array).size() else Sport.num(float(marks[me][i]), 1))
		Props.board_text(d, "t", txt, Vector2(0, -0.08), 0.5, Props.GOLD if on else Color.WHITE)
		Props.board_text(d, "n", "PROBLEMA %d" % (i + 1), Vector2(0, 0.34), 0.16, Color("#a9b5d6"))


func _cams() -> void:
	var p := c.world(c.body, 0.0)
	var show := phase == "play" and acting and mode == "sobe" and at_i < route.size() - 1 and swing_t <= 0.0
	for k in 2:
		(marks3d[k] as MeshInstance3D).visible = false
	if show:
		var st: Dictionary = route[at_i + 1]
		for k in (st["o"] as Array).size():
			var mk: MeshInstance3D = marks3d[0 if k == sel else 1]
			var q: Vector2 = st["o"][k]["p"]
			var tt: Transform3D = wall.at(q.x, q.y)
			mk.visible = true
			mk.transform = Transform3D(tt.basis.scaled(Vector3.ONE * (1.0 + (0.08 * sin(t * 6.0) if k == sel else 0.0))), tt.origin + tt.basis.z * 0.10)
	if mode == "ler":
		# a câmera sobe a via inteira e volta ao pé
		var u := clampf(mt / 11.0, 0.0, 1.0)
		var s := lerpf(2.0, wall.top - 1.5, sin(u * PI) if mt < 11.0 else 0.0)
		var wp := wall.at(0.6, s).origin
		cam.to(wp + Vector3(1.2, -0.6, 8.0), wp + Vector3(0, 0.8, 0), 50, 2.4)
		return
	if mode == "chao" and c.free.is_empty():
		cam.to(Vector3(wx[prob] + 1.6, 2.1, 7.6), Vector3(wx[prob], 2.25, 0.6), 46, 3.0)
		return
	if mode in ["cai", "chao"]:
		var q := A().global_position + Vector3(0, 0.9, 0)
		cam.to(Vector3(q.x + 1.2, maxf(1.6, q.y + 0.2), q.z + (6.4 if lead else 5.2)), q, 44, 3.0)
		return
	var side := 1.6 * sin(t * 0.12 + prob)
	if lead:
		cam.to(Vector3(p.x * 0.6 + side + 1.6, maxf(1.7, p.y - 0.5), p.z + 5.4), p + Vector3(0, 0.75, 0), 46, 3.0)
	else:
		cam.to(Vector3(p.x + side + 0.8, maxf(1.6, p.y * 0.6 + 0.9), p.z * 0.4 + 5.6), Vector3(p.x, p.y + 0.55, p.z), 46, 3.0)


func _chase() -> Array:
	return []


func _intro_cam(u: float) -> void:
	if lead:
		cam.to(Vector3(lerpf(9, 3.0, u), lerpf(13, 2.4, u), lerpf(17, 10, u)), Vector3(0, lerpf(9, 3.0, u), 1), 46, 2.4)
	else:
		cam.to(Vector3(lerpf(12, -9, u), lerpf(5.0, 2.2, u), lerpf(14, 8.5, u)), Vector3(lerpf(3, -8.4, u), 2.2, 0), 46, 2.4)


func _opt_txt(o: Dictionary) -> String:
	var s: String = KN[int(o["k"])]
	if str(o.get("t", "")) != "":
		s += " " + str(o["t"])
	return s


func _hud(h: Hud) -> void:
	if phase == "intro":
		return
	if not marks.is_empty():
		h.board(str(ev["prova"]), standings())
	var x := h.W * 0.5
	if not lead and not marks.is_empty():
		var rx := h.W - 48.0
		h.slab(Rect2(rx - 290, 48 + 110, 290, 40), Hud.CORAL, 12)
		h.text(Vector2(rx - 145, 68 + 110), "PROBLEMA %d/4 · %s" % [mini(prob + 1, 4), str(STY[prob]["n"])], 21, Hud.WHITE, "destaque")
		for k in (marks[me] as Array).size():
			h.slab(Rect2(rx - 290, 204 + k * 36, 290, 33), Color(Hud.NAVY, 0.88), 12)
			h.text(Vector2(rx - 145, 221 + k * 36), "%d · %s" % [k + 1, Sport.num(float(marks[me][k]), 1)], 22, Hud.WHITE, "numero")
	if phase != "play" or not acting:
		return
	if mode == "ler":
		h.clock(Sport.fmt_time(clock, 0), "Leitura da via", h.W - 48.0)
		var y := h.H - 232.0
		h.slab(Rect2(x - 430, y, 860, 150), Color(Hud.NAVY, 0.9), 14)
		var nj := 0
		var nf := 0
		for st: Dictionary in route:
			if (st["o"] as Array).size() > 1:
				nf += 1
			elif int(st["o"][0]["k"]) == 0:
				nj += 1
		h.text(Vector2(x, y + 24), "%d agarras · %d costuras · %d descansos · %d escolhas" % [_nmax(), clips.size(), nj - 3, nf], 24, Hud.GOLD, "texto_forte")
		h.text(Vector2(x, y + 58), "Agarrão: faixa larga e descanso  ·  Pinça: média  ·  Reglete e abaulada: faixa fina e braço caro", 19, Hud.WHITE, "texto")
		h.text(Vector2(x, y + 86), "Cada costura pode ser feita de uma agarra antes até duas depois. Passou disso, o juiz encerra.", 19, Hud.WHITE, "texto")
		h.text(Vector2(x, y + 114), "Quem escalou antes de você ainda está na parede: veja até onde foi.", 19, Hud.DIM, "texto")
		h.hint("{a} começa a subir", h.H - 50, 26)
		return
	var sub := ""
	if lead:
		sub = "Agarra %d de %d" % [maxi(at_i - 1, 0), _nmax()]
	else:
		sub = "Tentativa %d%s" % [maxi(tries_n, 1), "  ·  " + got if got != "" else ""]
	h.clock(Sport.fmt_time(maxf(clock, 0.0), 0), sub, h.W - 48.0, 48.0)
	h.bar(Rect2(x - 160, h.H - 104, 320, 16), stam, Hud.TEAL if stam > 0.35 else Hud.CORAL, Vector2(-1, -1), Vector2(-1, -1), "Força nos braços" + ("  ·  magnésio x%d" % chalk_n if chalk_n > 0 else "") + ("  ·  escovado" if brushed else ""))
	if mode == "chao":
		if busy_t > 0.0:
			h.text(Vector2(x, h.H - 150), "ESCOVANDO AS AGARRAS..." if busy_what == "escova" else "MAGNÉSIO...", 26, Hud.WHITE, "destaque", 0, 6)
		h.hint("{a} tenta  ·  segure {b} para descansar  ·  {x} escova as agarras  ·  {y} magnésio", h.H - 50, 23)
		return
	if mode != "sobe":
		return
	if swing_t > 0.0:
		h.ring(1.0 - swing_t / (0.75 * Sport.ease_k()), true, "a", "SEGURE O BALANÇO")
		return
	if busy_t > 0.0:
		h.text(Vector2(x, h.H - 196), "COSTURANDO..." if busy_what == "costura" else "MAGNÉSIO...", 26, Hud.WHITE, "destaque", 0, 6)
	elif at_i < route.size() - 1:
		var need := _need()
		var st: Dictionary = route[at_i + 1]
		var o := _opt(at_i + 1, sel)
		h.bar(Rect2(x - 160, h.H - 160, 320, 20), force, Hud.GOLD, Vector2(need.x - need.y, need.x + need.y), Vector2(need.x - need.y * 0.35, need.x + need.y * 0.35), "Impulso para %s (mão %s)" % [_opt_txt(o), "direita" if hand == 1 else "esquerda"])
		if (st["o"] as Array).size() > 1:
			# bifurcação: as duas opções, com a escolhida acesa
			for k in 2:
				var ok := k == sel
				var rc := Rect2(x - 330 + k * 340, h.H - 236, 320, 40)
				h.slab(rc, Color(Hud.GOLD if ok else Hud.NAVY, 0.95), 10)
				var gw := h.glyph(rc.position + Vector2(10, 4), Ctl.glyph("left" if k == 0 else "right"), 32, ok)
				h.text(Vector2(rc.position.x + 22 + gw, rc.position.y + 20), _opt_txt(st["o"][k]), 21, Hud.NAVY if ok else Hud.WHITE, "texto_forte", -1, 0, 320 - gw - 30)
	if lead:
		var cl := _clip_next()
		if not cl.is_empty() and busy_t <= 0.0:
			var left := int(cl["i"]) + 2 - at_i
			if at_i >= int(cl["i"]) - (0 if bool(cl["top"]) else 1):
				var cross := (float(cl["side"]) > 0.0) != (hand == 1)
				var urgent := left <= 0
				var msg := "COSTURE O TOPO" if bool(cl["top"]) else ("COSTURA: %s" % ("última chance" if urgent else ("mão certa" if not cross else "cruzada, mais lenta")))
				var rc := Rect2(x + 190, h.H - 168, 300, 40)
				h.slab(rc, Color(Hud.CORAL if urgent else (Hud.TEAL if not cross else Hud.NAVY2), 0.95), 10)
				var gw := h.glyph(rc.position + Vector2(10, 4), Ctl.glyph("x"), 32, true)
				h.text(Vector2(rc.position.x + 22 + gw, rc.position.y + 20), msg, 20, Hud.WHITE, "texto_forte", -1, 0, 300 - gw - 30)
		h.hint("segure {a} e solte na faixa  ·  {left} {right} escolhe  ·  {x} costura  ·  {b} descansa  ·  {y} magnésio", h.H - 50, 21)
	else:
		h.hint("segure {a} e solte na faixa  ·  {left} {right} escolhe  ·  {b} descansa  ·  {y} magnésio", h.H - 50, 22)


func _bot(dt: float) -> void:
	Ctl.bot_btn = {}
	Ctl.bot_dir = Vector2.ZERO
	_bt += dt
	_pf = not _pf
	if not acting:
		return
	var sk := float(P()["forca"])
	if mode == "ler":
		Ctl.bot_btn["a"] = mt > 9.0 and _pf
		return
	if mode == "chao":
		if busy_t > 0.0:
			return
		if stam < 0.72 and clock > 24.0:
			Ctl.bot_btn["b"] = true
		elif tries_n >= 1 and not brushed and prob in [0, 3] and clock > 30.0:
			Ctl.bot_btn["x"] = _pf
		elif tries_n >= 1 and chalk_n == 0 and clock > 30.0:
			Ctl.bot_btn["y"] = _pf
		else:
			Ctl.bot_btn["a"] = _pf and mt > 1.6
		return
	if mode != "sobe" or busy_t > 0.0:
		return
	if swing_t > 0.0:
		# reage ao balanço; os mais fracos às vezes perdem o tempo
		Ctl.bot_btn["a"] = _pf and swing_t < 0.75 - 0.18 - 0.3 * (1.0 - sk) * absf(sin(t * 7.3))
		return
	var hold_k: int = hk[1 - hand]
	if load_on:
		# já está carregando: solta quando o impulso chega no alvo (o erro é sorteado uma vez por lance)
		var nd := _need()
		Ctl.bot_btn["a"] = force < nd.x + _bn * nd.y - 0.02
		return
	if c.busy(0) or c.busy(1):
		if away and not Ctl.held("b"):
			return
		if not away:
			return
	if lead and not load_on:
		var cl := _clip_next()
		if not cl.is_empty():
			var cross := (float(cl["side"]) > 0.0) != (hand == 1)
			if at_i >= int(cl["i"]) and (not cross or at_i >= int(cl["i"]) + 1 or bool(cl["top"])):
				Ctl.bot_btn["x"] = _pf
				return
	if at_i >= route.size() - 1:
		return
	if not load_on:
		# descansa no agarrão: começa quando o braço pesa e só para quando recuperou bem
		if hold_k != 0 or stam > 0.93 or clock < (30.0 if lead else 20.0) or not lead and prob == 1:
			_brest = false
		elif stam < 0.62:
			_brest = true
		if _brest:
			Ctl.bot_btn["b"] = true
			return
		var nk := int(_opt(at_i + 1)["k"])
		if lead and chalk_n == 0 and hold_k == 0 and nk in [1, 2] and stam > 0.5 and sk > 0.45:
			Ctl.bot_btn["y"] = _pf
			return
		var st: Dictionary = route[at_i + 1]
		if (st["o"] as Array).size() > 1:
			# escolhe a longa (ou a boa de longe) quando está inteiro; senão a curta
			var want := int(st["def"])
			if stam > 0.5 and sk > 0.5 and (at_i * 7 + int(sk * 100.0)) % 3 != 0:
				want = 1 - want
			if sel != want:
				Ctl.bot_dir = Vector2(-1 if want == 0 else 1, 0) if _pf else Vector2.ZERO
				return
	# aperta e segura até a carga começar
	Ctl.bot_btn["a"] = true
	_bn = rng.randfn(0.0, 0.58 + 0.7 * (1.0 - sk))
