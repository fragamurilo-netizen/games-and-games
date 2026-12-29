extends Duel
## Esgrima nas três armas: distância, linha do ataque (alta, média, baixa), parada na mesma linha, finta e resposta.
## Espada: corpo todo, e o toque duplo vale para os dois. Florete e sabre: só marca quem tem a prioridade (esgrima_frase.gd).
## Quinze toques em três períodos (no sabre, dois, com descanso aos oito); no empate, minuto extra com prioridade sorteada.

var to_win := 15                    # toques para vencer (`p.toques`): 10 no pentatlo, que ainda tem três etapas pela frente
const P_LEN := 40.0                # segundos de jogo por período (o relógio mostra 3:00)
const BASE := {"hip": Vector3(0, 0.80, 0.0), "rot": Vector3(0, 48, 0), "spine": Vector3(4, 0, 0), "head": Vector3(0, -44, 0), "hr": Vector3(-0.06, 1.10, 0.52), "hrp": Vector3(-0.5, -1, 0), "hrf": Vector3(0.1, 0, 1), "hrn": Vector3(1, -0.3, 0), "al": Vector3(-35, 62, 0), "el": 100.0,
	"fr": Vector3(-0.02, 0.085, 0.30), "fl": Vector3(0.06, 0.085, -0.30), "frf": Vector3(0, 0, 1), "flf": Vector3(1, 0, 0.1), "frp": Vector3(0, 0, 1), "flp": Vector3(1, 0, 0.3), "bl": Vector3(0.06, 0.10, 1)}
const EXT := {"hip": Vector3(0, 0.78, 0.10), "rot": Vector3(0, 55, 0), "spine": Vector3(6, 0, 0), "head": Vector3(0, -50, 0), "hr": Vector3(-0.02, 1.32, 0.86), "hrp": Vector3(-0.5, -1, 0), "hrf": Vector3(0, 0, 1), "hrn": Vector3(1, -0.3, 0), "al": Vector3(-35, 62, 0), "el": 90.0,
	"fr": Vector3(-0.02, 0.18, 0.50), "fl": Vector3(0.06, 0.085, -0.30), "frf": Vector3(0, 0.4, 1), "flf": Vector3(1, 0, 0.1), "frp": Vector3(0, 0, 1), "flp": Vector3(1, 0, 0.3), "bl": Vector3(0, 0.0, 1)}
const LUNGE := {"hip": Vector3(0, 0.54, 0.46), "rot": Vector3(0, 62, 0), "spine": Vector3(10, 0, 0), "head": Vector3(0, -56, 0), "hr": Vector3(0.0, 1.16, 1.28), "hrp": Vector3(-0.5, -1, 0), "hrf": Vector3(0, 0, 1), "hrn": Vector3(1, -0.3, 0), "al": Vector3(-50, 40, 0), "el": 8.0,
	"fr": Vector3(-0.02, 0.085, 0.98), "fl": Vector3(0.06, 0.085, -0.30), "frf": Vector3(0, 0, 1), "flf": Vector3(1, 0, 0.1), "frp": Vector3(0, 0, 1), "flp": Vector3(1, 0, 0.3), "bl": Vector3(0, 0.0, 1)}
const PARRY := {"hip": Vector3(0, 0.80, -0.06), "rot": Vector3(0, 46, 0), "spine": Vector3(0, 0, 0), "head": Vector3(0, -42, 0), "hr": Vector3(0.12, 1.12, 0.40), "hrp": Vector3(-0.5, -1, 0), "hrf": Vector3(0.1, 0.3, 1), "hrn": Vector3(1, -0.3, 0), "al": Vector3(-35, 62, 0), "el": 100.0,
	"fr": Vector3(-0.02, 0.085, 0.24), "fl": Vector3(0.06, 0.085, -0.34), "frf": Vector3(0, 0, 1), "flf": Vector3(1, 0, 0.1), "frp": Vector3(0, 0, 1), "flp": Vector3(1, 0, 0.3), "bl": Vector3(0.35, 0.75, 1)}
## Linhas: 1 alta (mão e braço), 0 média (tronco), -1 baixa (perna e pé).
## [nome, alcance a mais, fim da janela do toque, duração do afundo, altura da mão no fim, direção da lâmina]
const LINES := {
	1: ["ALTA", 0.12, 0.32, 0.80, 0.24, Vector3(0, 0.16, 1)],
	0: ["MÉDIA", 0.0, 0.40, 0.80, 0.0, Vector3(0, 0.0, 1)],
	-1: ["BAIXA", 0.08, 0.40, 0.98, -0.52, Vector3(0, -0.42, 1)],
}
## Florete: só o tronco vale. Sabre: da cintura para cima, com corte na cabeça e nos flancos.
const LINHAS := {
	"espada": LINES,
	"florete": {
		1: ["ALTA", 0.02, 0.38, 0.80, 0.10, Vector3(0, 0.05, 1)],
		0: ["MÉDIA", 0.0, 0.40, 0.80, -0.02, Vector3(0, 0.0, 1)],
		-1: ["BAIXA", 0.0, 0.40, 0.84, -0.20, Vector3(0, -0.12, 1)]},
	"sabre": {
		1: ["CABEÇA", 0.04, 0.34, 0.70, 0.40, Vector3(0, 0.10, 1)],
		0: ["PEITO", 0.0, 0.36, 0.70, 0.06, Vector3(0, 0.0, 1)],
		-1: ["FLANCO", 0.0, 0.36, 0.72, -0.12, Vector3(0.10, -0.10, 1)]},
}
## Cada arma no seu ritmo: velocidade ao avançar e ao recuar, tempo que o aparelho espera pela segunda luz (0,30 s no
## florete e 0,17 s no sabre, a regra da federação), folga para dois ataques contarem como simultâneos e períodos.
const ARMAS := {
	"espada": {"nome": "ESPADA", "av": 1.55, "re": 1.35, "trava": 0.045, "junto": 0.0, "periodos": 3, "toque": ["NO PÉ", "NO TRONCO", "NA MÃO"]},
	"florete": {"nome": "FLORETE", "av": 1.70, "re": 1.50, "trava": 0.30, "junto": 0.07, "periodos": 3, "toque": ["NO FLANCO", "NO PEITO", "NO OMBRO"]},
	"sabre": {"nome": "SABRE", "av": 2.35, "re": 2.0, "trava": 0.17, "junto": 0.11, "periodos": 2, "toque": ["NO FLANCO", "NO PEITO", "NA CABEÇA"]},
}
const LAMINA := 0.90
## Afundo curto, para quem já está perto: o braço estica e o pé da frente só avança um palmo.
const CURTO := {"hip": Vector3(0, 0.74, 0.12), "rot": Vector3(0, 56, 0), "spine": Vector3(8, 0, 0), "head": Vector3(0, -50, 0), "hr": Vector3(0.0, 1.27, 0.84), "hrp": Vector3(-0.5, -1, 0), "hrf": Vector3(0, 0, 1), "hrn": Vector3(1, -0.3, 0), "al": Vector3(-46, 50, 0), "el": 40.0,
	"fr": Vector3(-0.02, 0.085, 0.46), "fl": Vector3(0.06, 0.085, -0.30), "frf": Vector3(0, 0, 1), "flf": Vector3(1, 0, 0.1), "frp": Vector3(0, 0, 1), "flp": Vector3(1, 0, 0.3), "bl": Vector3(0, 0.0, 1)}
const ARROW := {1: "▲", 0: "▶", -1: "▼"}

const Reader := preload("res://scripts/sports/rival.gd")
const Frase := preload("res://scripts/sports/esgrima_frase.gd")
var arma := "espada"
var W: Dictionary = ARMAS["espada"]
var LN: Dictionary = LINES
var frase := Frase.new()           # quem tem a prioridade e por quê (florete e sabre)
var luz := ["", ""]                # luzes do toque em curso: "", "cor" ou "branca"
var luz_t := -1.0                  # quanto falta para o aparelho travar
var veredito := ""                 # a frase de armas narrada, em uma linha
var reader := Reader.new()
var pending := Ctl.Command.new()
var windup := 0.0
var F: Array = []
var st := "espera"
var st_t := 0.0
var clock := P_LEN
var period := 1
var extra := false                 # minuto extra
var prio := -1                     # quem tem a prioridade no minuto extra
var lamps: Array = []
var fx: GPUParticles3D
var lit := [0.0, 0.0]
var ref_st := {}
var ref_p := {}
var board := {}
var faces: Array = []
var board_t := 0.0
var wires: Array = []


func _extra() -> Array:
	if ref_p.is_empty():
		ref_p = PropsLutas.ref_person(int(rng.seed % 83), "paleta")
	return [[ref_p, "arbitro"]]


func _setup() -> void:
	to_win = int(ev["p"].get("toques", 15))
	arma = str(ev["p"].get("arma", "espada"))
	if arma != "espada":
		# sem o relógio que encurta a espada, o assalto de quinze passaria de quatro minutos: só na duração longa
		to_win = [8, 10, 15, 15][clampi(int(Save.opt("dur")), 0, 3)]
	W = ARMAS[arma]
	LN = LINHAS[arma]
	hype_base = 0.25
	intro_len = 5.0
	_split()
	Stage.sky(self, "interno", 60)
	Stage.arena(self, 15, 9, 16, {"seat": Color("#3b2a8a"), "seat2": Color("#2457c8"), "fill": 0.85})
	Stage.ground(self, "liso", Vector2(32, 20), Vector3.ZERO, {"col": Color("#1b2244"), "col2": Color("#1b2244")})
	var b := Build.new()
	b.color(Stage.NAVY, 0.6)
	b.box(Vector3(0, 0.14, 0), Vector3(18.6, 0.28, 3.4))
	b.color(Stage.CORAL, 0.5)
	b.box(Vector3(0, 0.284, 0), Vector3(18.6, 0.01, 3.4))
	b.color(Color("#c9ced8"), 0.35)
	b.box(Vector3(0, 0.292, 0), Vector3(14.0, 0.012, 1.7))
	# pista iluminada: filetes de LED nas duas bordas e na frente da plataforma
	b.color(Color("#bfe8ff"), 0.3)
	b.glow = 1.6
	for s: float in [-1.0, 1.0]:
		b.box(Vector3(0, 0.297, s * 0.88), Vector3(14.0, 0.012, 0.035))
		b.box(Vector3(0, 0.20, s * 1.706), Vector3(18.6, 0.03, 0.012))
	b.glow = 0.0
	# enroladeiras nas duas pontas, com o fio que vai até as costas de cada atleta
	for s: float in [-1.0, 1.0]:
		b.color(Color("#2b2f3d"), 0.5)
		b.box(Vector3(s * 8.75, 0.40, -0.6), Vector3(0.34, 0.24, 0.30))
		b.color(Color("#d8dce6"), 0.3)
		b.cyl(Vector3(s * 8.75, 0.40, -0.78), Vector3(s * 8.75, 0.40, -0.42), 0.14, 14)
		b.color(Color("#d83a3a") if s < 0 else Color("#2a9a4a"), 0.5)
		b.cyl(Vector3(s * 8.75, 0.40, -0.80), Vector3(s * 8.75, 0.40, -0.78), 0.10, 12)
		# cadeiras do técnico e do reserva, com saco de armas
		Props.bag(b, Props.xf(Vector3(s * 10.2, 0, 1.6), 70.0), Color("#d83a3a") if s < 0 else Color("#2a9a4a"), 1.2)
	add_child(b.node())
	var L: Array = []
	for x: float in [-7.0, -5.0, -2.0, 0.0, 2.0, 5.0, 7.0]:
		L.append(["l", x, -0.85, x, 0.85])
	Stage.lines(self, L, 0.06, Color("#1b2244"), 0.302)
	# últimos dois metros hachurados (aviso de fim de pista)
	var hz: Array = []
	for s: float in [-1.0, 1.0]:
		for k in 6:
			hz.append(["l", s * (5.15 + k * 0.33), -0.85, s * (5.35 + k * 0.33), 0.85])
	Stage.lines(self, hz, 0.04, Color("#1b2244", 0.45), 0.301)
	Stage.label(self, "PODIUM 2028", Vector3(0, 0.29, 1.3), 0.45, Color.WHITE, Vector3(-90, 0, 0))
	_apparatus()
	var cb := Build.new()
	var seats: Array = []
	for s: float in [-1.0, 1.0]:
		for k in 2:
			seats.append(Props.chair(cb, Props.facing(Vector3(s * (10.4 + k * 0.7), 0, 0.2 - k * 0.9), Vector3(0, 0, 0)), Color("#d83a3a") if s < 0 else Color("#2a9a4a")))
	var ph: Array = Props.photo_row(cb, Vector3(-6.5, 0, -2.6), Vector3(-3.2, 0, -2.6), 3, Vector3(0, 1, 2))
	ph.append_array(Props.photo_row(cb, Vector3(3.2, 0, -2.6), Vector3(6.5, 0, -2.6), 3, Vector3(0, 1, 2)))
	add_child(cb.node())
	Props.people(self, seats, true, 13)
	Props.people(self, ph, true, 29)
	Props.officials(self, Props.xf(Vector3(0, 0, -5.6)), 4.0, {"mon": 3, "txt": "ÁRBITRO DE VÍDEO"})
	faces = Props.arena_kit(self, 15, 9, {"rows": 16})
	fx = Fx.burst(self, "faisca", 24)
	for i in 2:
		_equip(home[0] if i == 0 else away[0], i)
		var w := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.006
		cm.bottom_radius = 0.006
		cm.height = 1.0
		cm.radial_segments = 5
		w.mesh = cm
		var wm := StandardMaterial3D.new()
		wm.albedo_color = Color("#e8e8ee")
		w.material_override = wm
		add_child(w)
		wires.append(w)
	_reset()
	# o árbitro fica em pé ao lado da pista, do lado de lá da câmera
	ref_st = PropsLutas.ref_new(ath[-1], Vector3(0, 0.29, -1.3))
	_board()


## Aparelho de sinalização: torre com placar e relógio e duas luzes grandes (vermelha e verde) que acendem no toque.
func _apparatus() -> void:
	board = Props.scoreboard(self, Props.xf(Vector3(0, 0, -3.3)), 3.0, 1.25, 1.55, "%s INDIVIDUAL" % W["nome"])
	var b := Build.new()
	b.color(Color("#20242f"), 0.5)
	b.box(Vector3(0, 3.22, -3.39), Vector3(3.16, 0.62, 0.18))
	b.cyl(Vector3(0, 0, -3.39), Vector3(0, 1.5, -3.39), 0.07, 10)
	add_child(b.node())
	for i in 2:
		var m := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(1.36, 0.46, 0.06)
		m.mesh = bm
		m.position = Vector3(-0.78 if i == 0 else 0.78, 3.22, -3.29)
		var sm := StandardMaterial3D.new()
		sm.albedo_color = Color("#3a1518") if i == 0 else Color("#15321c")
		sm.emission_enabled = true
		sm.emission = Color("#ff2a2a") if i == 0 else Color("#2aff5a")
		sm.emission_energy_multiplier = 0.0
		m.material_override = sm
		add_child(m)
		lamps.append(sm)
		# repetidor de luz na ponta da pista de cada atleta
		var r := MeshInstance3D.new()
		var rb := BoxMesh.new()
		rb.size = Vector3(0.5, 0.2, 0.2)
		r.mesh = rb
		r.position = Vector3(-8.75 if i == 0 else 8.75, 0.64, -0.6)
		r.material_override = sm
		add_child(r)


func _copo_espada(b: Build, i: int) -> void:
	# copo largo da espada, com a almofada por dentro, o fio que vai para a manga, punho e pomo
	b.at(Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3.ZERO))
	b.color(Color("#d8dce6"), 0.2).mat("cromado")
	b.lathe(Vector3.ZERO, [[0.0675, -0.052], [0.0665, -0.034], [0.057, -0.014], [0.040, -0.003], [0.016, 0.003], [0.0, 0.003]], 28)
	b.at(Transform3D.IDENTITY)
	b.color(Color("#d8dce6"), 0.2).mat("cromado")
	b.ring(Vector3(0, 0, 0.052), 0.0672, 0.0022, Vector3.BACK, 32, 6)
	b.color(Color("#d8303a") if i == 0 else Color("#2a9a4a"), 0.7).mat("tecido")
	b.cyl(Vector3(0, 0, 0.012), Vector3(0, 0, 0.020), 0.046, 20)
	b.color(Color("#1b1d23"), 0.6).mat("borracha")
	b.tube([Vector3(0, 0, 0.012), Vector3(0, -0.004, -0.045), Vector3(0, -0.010, -0.115)], [0.013, 0.0145, 0.0120], 10)
	b.color(Color("#c8ccd6"), 0.3).mat("metal_escovado")
	b.ball(Vector3(0, -0.011, -0.128), 0.0145, 12)
	b.color(Color("#e8eaee"), 0.6).mat("plastico")
	b.tube([Vector3(0.035, -0.02, 0.022), Vector3(0.040, -0.035, -0.02), Vector3(0.020, -0.045, -0.09)], 0.0028, 6)


## Florete: copo raso de 9,5 cm. Sabre: copo que se fecha em arco até o pomo, para proteger os dedos do corte.
func _copo_leve(b: Build, i: int) -> void:
	var cor := Color("#d8303a") if i == 0 else Color("#2a9a4a")
	b.at(Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3.ZERO))
	b.color(Color("#d8dce6"), 0.2).mat("cromado")
	if arma == "florete":
		b.lathe(Vector3.ZERO, [[0.0475, -0.016], [0.046, -0.008], [0.034, -0.002], [0.014, 0.002], [0.0, 0.002]], 26)
	else:
		b.lathe(Vector3.ZERO, [[0.058, -0.036], [0.056, -0.022], [0.043, -0.007], [0.018, 0.002], [0.0, 0.002]], 26)
	b.at(Transform3D.IDENTITY)
	b.color(Color("#d8dce6"), 0.2).mat("cromado")
	if arma == "florete":
		b.ring(Vector3(0, 0, 0.016), 0.0475, 0.0018, Vector3.BACK, 28, 6)
	else:
		# o arco desce do copo, passa na frente dos dedos e volta ao pomo
		for k in 5:
			var x := (k - 2) * 0.0075
			b.tube([Vector3(x, -0.052, 0.030), Vector3(x * 1.1, -0.068, -0.010), Vector3(x, -0.064, -0.065), Vector3(x * 0.6, -0.040, -0.112), Vector3(0, -0.014, -0.126)], 0.0046, 6)
	b.color(cor, 0.7).mat("tecido")
	b.cyl(Vector3(0, 0, 0.006), Vector3(0, 0, 0.012), 0.034, 18)
	b.color(Color("#1b1d23"), 0.6).mat("borracha")
	if arma == "florete":
		# punho anatômico, com os dois esporões que travam os dedos
		b.tube([Vector3(0, 0, 0.008), Vector3(0, -0.004, -0.040), Vector3(0, -0.014, -0.088)], [0.012, 0.0145, 0.0125], 10)
		b.tube([Vector3(0, -0.006, -0.030), Vector3(0, -0.034, -0.040)], [0.007, 0.0055], 8)
		b.tube([Vector3(0, -0.002, -0.050), Vector3(0, 0.026, -0.066)], [0.007, 0.0055], 8)
	else:
		b.tube([Vector3(0, 0, 0.010), Vector3(0, 0.003, -0.050), Vector3(0, -0.010, -0.118)], [0.0125, 0.0140, 0.0115], 10)
	b.color(Color("#c8ccd6"), 0.3).mat("metal_escovado")
	b.ball(Vector3(0, -0.011, -0.128) if arma == "sabre" else Vector3(0, -0.015, -0.094), 0.0125, 12)


func _equip(a: Athlete, i: int) -> void:
	Protecao.mascara_esgrima(a, arma)
	var b := Build.new()
	if arma == "espada":
		_copo_espada(b, i)
	else:
		_copo_leve(b, i)
	var n := Node3D.new()
	var copo := b.node()
	copo.name = "copo"
	n.add_child(copo)
	var lam := MeshInstance3D.new()
	lam.name = "lamina"
	var fio := SurfaceTool.new()
	fio.begin(Mesh.PRIMITIVE_TRIANGLES)
	# seção em Y, que afina até a ponta
	for q in 26:
		for v in 3:
			for w: Array in [[q, v], [q + 1, v], [q + 1, v + 1], [q, v], [q + 1, v + 1], [q, v + 1]]:
				var u: float = w[0] / 26.0
				var an: float = float(w[1]) * TAU / 3.0 + PI * 0.5
				var rr := lerpf(0.0072 if arma == "espada" else 0.0052, 0.0026 if arma == "espada" else 0.0020, pow(u, 0.7)) + (0.0016 if u > 0.985 else 0.0)
				fio.set_normal(Vector3(cos(an), sin(an), 0))
				fio.add_vertex(Vector3(cos(an) * rr, sin(an) * rr, u * LAMINA))
	lam.mesh = fio.commit()
	var lm := ShaderMaterial.new()
	lm.shader = load("res://assets/shaders/lamina.gdshader")
	lm.set_shader_parameter("comp", LAMINA)
	lam.material_override = lm
	lam.extra_cull_margin = 0.3
	n.add_child(lam)
	a.add_child(n)
	a.set_meta("arma", n)
	a.grip = [0.2, 1.0]


func _swapped() -> void:
	_equip(away[0], 1)
	_reset()


func _reset() -> void:
	F = []
	for i in 2:
		F.append({"a": home[0] if i == 0 else away[0], "x": -2.0 if i == 0 else 2.0, "v": 0.0, "st": "livre", "t": 0.0, "ph": 0.0, "hit": false, "mv": 0.0, "k": 0.0, "think": 0.8, "resp": 0.0, "line": 0, "pl": 0, "cool": 0.0, "fooled": 0, "plan": 0.0})
	_pose()


func _match() -> void:
	reader = Reader.new(foe_p(), lv(), rng.seed)
	clock = P_LEN
	period = 1
	extra = false
	prio = -1
	(home[0].get_meta("arma") as Node3D).visible = true
	_reset()
	_engarde()
	_board()


func _engarde() -> void:
	pending.key = ""
	windup = 0.0
	_read_bout()
	st = "guarda"
	st_t = 0.0
	for i in 2:
		var f: Dictionary = F[i]
		f["st"] = "livre"
		f["t"] = 0.0
		f["v"] = 0.0
		f["mv"] = 0.0
		f["k"] = 0.0
		f["cool"] = 0.0
		f["resp"] = 0.0
		f["prep"] = rng.randf_range(0.8, 2.8)
		f.erase("reage")
		f.erase("visto")
	frase.zera()
	luz = ["", ""]
	luz_t = -1.0
	abriu = false
	F[1]["plano"] = _abertura() if arma == "sabre" else ""
	hud.pop("EM GUARDA", Hud.WHITE, Vector2(hud.W * 0.5, hud.H * 0.34), 1.3)


func _tick(dt: float) -> void:
	st_t += dt
	for i in 2:
		lit[i] = maxf(0.0, lit[i] - dt)
		var lamp: StandardMaterial3D = lamps[i]
		lamp.emission_energy_multiplier = 5.0 if lit[i] > 0.0 else 0.0
		lamp.emission = Color.WHITE if luz[i] == "branca" else (Color("#ff2a2a") if i == 0 else Color("#2aff5a"))
	match st:
		"guarda":
			if st_t > (0.8 if arma == "espada" else 0.65):
				st = "luta"
				allez = t
				Sfx.play("apito", 0.3)
				hud.pop("ALLEZ!", Hud.GOLD, Vector2(hud.W * 0.5, hud.H * 0.34), 1.3)
				PropsLutas.ref_sign(ref_st, "frente", 0.6)
		"luta":
			clock -= dt
			_player()
			if arma == "espada":
				_ai(dt)
			else:
				frase.passa(dt)
				_ai_frase(dt)
			for i in 2:
				_move(i, dt)
			if arma == "espada":
				_hits()
			else:
				_hits_frase(dt)
			if clock <= 0.0 and st == "luta":
				_time_up()
		"toque":
			for i in 2:
				_move(i, dt)
			if st_t > 0.35:
				slow = 1.0
			var finished: bool = maxi(pts[0], pts[1]) >= to_win or (extra and pts[0] != pts[1])
			if st_t > (1.35 if arma == "espada" else 1.15) and (finished or _on_marks()):
				if finished:
					st = "fim"
					_finish_m(pts[0] > pts[1], "")
				elif clock <= 0.0 or (arma == "sabre" and period == 1 and maxi(pts[0], pts[1]) >= ceili(to_win * 0.5)):
					_time_up()
				else:
					_engarde()
		"pausa":
			for i in 2:
				_move(i, dt)
			if st_t > 2.6 and _on_marks():
				_engarde()
	_pose()
	_ref(dt)
	_cams()
	board_t -= dt
	if board_t <= 0.0:
		_board()


## A ordem de guarda espera os dois terminarem o passo. Mesmo depois
## de uma flecha até o limite da pista, a posição só muda em _move.
func _on_marks() -> bool:
	for i in 2:
		var f: Dictionary = F[i]
		if f.st != "livre" or absf(float(f.x) - (-2.0 if i == 0 else 2.0)) > 0.04 or absf(float(f.v)) > 0.18:
			return false
	return true


## Fim do tempo: próximo período, vitória de quem está na frente, ou minuto extra com prioridade sorteada.
func _time_up() -> void:
	Sfx.play("buzina", 0.6)
	PropsLutas.ref_sign(ref_st, "frente", 1.0)
	for i in 2:
		F[i]["st"] = "livre"
		F[i]["mv"] = 0.0
	if extra:
		# ninguém tocou no minuto extra: vence quem tinha a prioridade
		st = "fim"
		_finish_m(prio == 0, " · venceu pela prioridade")
		return
	if period < int(W["periodos"]):
		period += 1
		clock = P_LEN
		st = "pausa"
		st_t = 0.0
		hud.say("FIM DO %dº PERÍODO" % (period - 1), "%d a %d · um minuto de descanso" % [pts[0], pts[1]], Hud.WHITE, 2.2)
		return
	if pts[0] != pts[1]:
		st = "fim"
		_finish_m(pts[0] > pts[1], " no tempo")
		return
	extra = true
	prio = 0 if rng.randf() < 0.5 else 1
	clock = P_LEN / 3.0
	st = "pausa"
	st_t = 0.0
	note("prioridade %d" % prio)
	hud.say("MINUTO EXTRA", "Prioridade sorteada: %s. Sem toque, vence quem tem a prioridade." % name_of(P() if prio == 0 else foe_p()), Hud.GOLD if prio == 0 else Hud.CORAL, 2.6)
	PropsLutas.ref_sign(ref_st, "lado_e" if prio == 0 else "lado_d", 2.0)


func _finish_m(win: bool, why: String) -> void:
	for k in 2:
		var a: Athlete = F[k]["a"]
		(a.get_meta("arma") as Node3D).visible = false
		a.grip = [0.24, 0.24]
		a.play("parado", {"blend": 0.35})
		F[k]["st"] = "festa"
		a.celebrate(1 if (k == 0) == win else 2, 2, 0.6)
	_board()
	PropsLutas.ref_sign(ref_st, "lado_e" if win else "lado_d", 2.4)
	over(win, "%d a %d%s" % [pts[0], pts[1], why])


## Começa uma ação. line: 1 alta, 0 média, -1 baixa (linha do ataque ou da parada).
func _act(i: int, k: String, line := 0) -> void:
	var f: Dictionary = F[i]
	if f["st"] != "livre":
		return
	if k == "parada":
		if float(f["cool"]) > 0.0:
			return
		if arma != "espada" and F[1 - i]["st"] == "linha" and _gap() < 2.75:
			# bater a lâmina que está em linha: ela sai do caminho e a vez passa para quem bateu
			F[1 - i]["st"] = "presa"
			F[1 - i]["t"] = 0.25
			frase.parou(i)
			f["resp"] = 0.55
			Sfx.play("esgrima", 0.7)
			report.tally("Lâminas batidas", i)
			hud.pop("BATEU NA LÂMINA!" if i == 0 else "ELE BATEU NA SUA LÂMINA", Hud.TEAL if i == 0 else Hud.CORAL, Vector2(hud.W * 0.5, hud.H * 0.34), 0.9)
			return
		f["pl"] = line
		Sfx.play("vento_passa", 0.3, 1.8)
	elif k == "linha":
		f["line"] = 0
		frase.linha(i, t)
	else:
		f["line"] = line
		Sfx.play("passo", 0.5)
		frase.ataca(i, t, float(W["junto"]))
	report.tally({"afundo":"Afundos","flecha":"Balestras" if arma == "sabre" else "Flechas","parada":"Paradas tentadas","finta":"Fintas","linha":"Pontas em linha"}[k], i)
	f["st"] = k
	f["t"] = 0.0
	f["hit"] = false


static func _line_of(y: float) -> int:
	return 1 if y > 0.5 else (-1 if y < -0.5 else 0)


func _player() -> void:
	var f: Dictionary = F[0]
	f["mv"] = Ctl.dir.x
	if Ctl.hit("a"):
		pending.put("afundo", Ctl.intent_direction(), t)
	elif Ctl.hit("b"):
		pending.put("parada", Ctl.intent_direction(), t)
	elif Ctl.hit("x"):
		pending.put("flecha", Ctl.intent_direction(), t)
	if f["st"] == "afundo" and float(f["t"]) + windup < 0.12 and not Ctl.held("a"):
		# toque curto no botão: só a finta (mostra o ataque e recolhe)
		f["st"] = "finta"
		report.tally("Afundos",0,-1)
		report.tally("Fintas",0)
	if pending.active(t):
		if pending.key == "afundo" and not Ctl.held("a") and t - pending.started < 0.12:
			pending.key = "finta"
		if f["st"] == "livre" and not (pending.key == "parada" and float(f["cool"]) > 0.0):
			var ln := _line_of(pending.direction.y)
			windup = t - pending.started
			_act(0, pending.key, ln)
			if pending.key == "parada" and f["st"] == "parada":
				reader.saw(str(ln), "para")
			pending.key = ""
	if arma != "espada":
		if Ctl.held("l") and f["st"] == "livre" and float(f["cool"]) <= 0.0:
			_act(0, "linha")
		elif f["st"] == "linha" and not Ctl.held("l") and float(f["t"]) > 0.15:
			f["st"] = "livre"
			f["cool"] = 0.15
			frase.acabou(0)
		if not abriu and (f["st"] in ["afundo", "flecha"] or t - allez > 0.9):
			abriu = true
			reader.saw("ataca" if f["st"] in ["afundo", "flecha"] else "segura", "abre")


func _gap() -> float:
	return float(F[1]["x"]) - float(F[0]["x"])


func _read_bout() -> void:
	var left := (P_LEN * (3 - period) + clock) / (3.0 * P_LEN)
	left = minf(left, 1.0 - float(maxi(pts[0], pts[1])) / to_win)
	reader.situation(float(pts[1] - pts[0]), 0.0 if extra else left, extra or maxi(pts[0], pts[1]) == to_win - 1)


## Ao errar a leitura, protege a linha mais procurada até aqui.
## A finta mostra uma linha tão convincente quanto um ataque real.
func _guard_line(line: int, skill: float) -> int:
	var familiar := reader.expects(str(line), "line")
	var clarity := 0.55 + 0.45 * familiar
	if rng.randf() < lerpf(0.35 + 0.55 * skill, reader.read(clarity), 0.5):
		return line
	var roll := rng.randf()
	var high := reader.expects("1", "line")
	var low := reader.expects("-1", "line")
	var mid := reader.expects("0", "line")
	var threshold := (1.0 - 0.75 * (high + low + mid)) / 3.0
	if roll < threshold + 0.75 * high:
		return 1
	return -1 if roll > 1.0 - threshold - 0.75 * low else 0


func _ai(dt: float) -> void:
	var f: Dictionary = F[1]
	var o: Dictionary = F[0]
	var L := lv()
	f["think"] = float(f["think"]) - dt
	var g := _gap()
	# vê o braço do jogador esticar: não sabe se é ataque ou finta
	if o["st"] in ["afundo", "flecha", "finta"] and not o.has("visto"):
		o["visto"] = 1
		_read_bout()
		# quem já caiu em fintas passa a desconfiar do primeiro movimento
		var wary := 1.0 / (1.0 + 0.35 * L * float(f["fooled"]))
		if g < 2.9 and f["st"] == "livre" and rng.randf() < (0.18 + 0.5 * L * byd(0.6, 0.85, 1.05)) * wary:
			f["reage"] = (byd(0.16, 0.10, 0.07) + rng.randf() * 0.04) * lerpf(1.2, 0.8, L)
			# lê a linha conforme o nível
			f["rl"] = _guard_line(int(o["line"]), L)
		reader.saw(str(o["line"]), "line")
	if o["st"] == "livre":
		o.erase("visto")
	if f.has("reage"):
		f["reage"] = float(f["reage"]) - dt
		if float(f["reage"]) <= 0.0:
			f.erase("reage")
			if rng.randf() < 0.6 and float(f["cool"]) <= 0.0:
				_act(1, "parada", int(f.get("rl", 0)))
			else:
				f["mv"] = 1.0
				f["think"] = 0.3
	if float(f["resp"]) > 0.0 and f["st"] == "livre":
		_act(1, "afundo", [1, 0, 0, -1][rng.randi() % 4])
		f["resp"] = 0.0
	# ataque marcado depois da própria finta
	if float(f["plan"]) > 0.0:
		f["plan"] = float(f["plan"]) - dt
		if float(f["plan"]) <= 0.0 and f["st"] == "livre" and g < 2.6:
			_act(1, "afundo", [1, 0, -1][rng.randi() % 3])
	if float(f["think"]) > 0.0 or f["st"] != "livre":
		return
	f["think"] = rng.randf_range(0.12, 0.45) * lerpf(1.5, 0.8, L)
	_read_bout()
	var want := 2.55 - 0.16 * reader.urgency
	# na frente no placar e no fim do período: segura a distância
	if pts[1] > pts[0] and clock < 8.0:
		want = 3.0
	f["prep"] = float(f.get("prep", 0.0)) - 0.30
	var armado := float(f["prep"]) <= 0.0        # já estudou o bastante para atacar
	if not armado:
		want = 2.85 + 0.25 * sin(t * 1.7)
	var ln: int = [0, 0, 1, 1, -1][rng.randi() % 5]
	if (o["st"] == "presa" or float(o["cool"]) > 0.0) and g < 2.5:
		# lâmina presa ou parada no vazio: ataca na hora
		_act(1, "afundo", ln)
	elif g > want + 0.5:
		f["mv"] = -1.0
	elif g < 1.7:
		f["mv"] = 1.0
	else:
		f["mv"] = [-1.0, -0.6, 1.0, 0.0, 0.7][rng.randi() % 5]
	if f["st"] != "livre":
		return
	if not armado:
		# entra e sai da distância, mostra a lâmina, espera o outro errar o passo
		f["mv"] = 1.0 if g < want - 0.25 else (-0.8 if g > want + 0.25 else [-0.7, 0.7, 0.0][rng.randi() % 3])
		if g < 2.75 and rng.randf() < 0.025:
			_act(1, "finta", ln)
		elif g < 2.15 and rng.randf() < 0.35:
			f["prep"] = 0.0
		return
	if g < 2.5 and rng.randf() < 0.06 + 0.12 * L:
		_act(1, "finta", ln)
		f["plan"] = 0.36
	elif g < 2.42 + float(LN[ln][1]) and rng.randf() < 0.13 + 0.20 * L:
		_act(1, "afundo", ln)
		f["prep"] = rng.randf_range(0.7, 2.4)
	elif g < 3.1 and rng.randf() < 0.03 + 0.05 * L + 0.035 * reader.urgency:
		_act(1, "flecha", ln)
	elif g < 2.4 and rng.randf() < 0.06 and float(f["cool"]) <= 0.0:
		_act(1, "parada", 0)


func _move(i: int, dt: float) -> void:
	var f: Dictionary = F[i]
	var s := 1.0 if i == 0 else -1.0
	f["t"] = float(f["t"]) + dt
	f["resp"] = maxf(0.0, float(f["resp"]) - dt)
	f["cool"] = maxf(0.0, float(f["cool"]) - dt)
	var tt: float = f["t"]
	match f["st"]:
		"livre":
			var target := 0.0
			if st in ["toque", "pausa"]:
				# A mesma velocidade desloca o corpo e marca o ritmo dos pés.
				# Antes, o retorno e o comando de luta freavam um ao outro.
				if st == "pausa" or st_t > (0.75 if arma == "espada" else 0.55):
					var distance := -2.0 * s - float(f["x"])
					target = clampf(distance * 3.5, -2.5, 2.5) if arma == "espada" else clampf(distance * 5.0, -3.4, 3.4)
			else:
				var mv: float = f["mv"]
				var sp := float(W["av"] if mv * s > 0.0 else W["re"])
				sp *= 1.0 + 0.15 * side_plan(i) * signf(mv * s)
				target = mv * sp
			f["v"] = lerpf(float(f["v"]), target, 1.0 - exp(-dt * 10.0))
			f["k"] = move_toward(float(f["k"]), 0.0, dt * 6.0)
			f["ph"] = float(f["ph"]) + float(f["v"]) * s * dt * 1.9
		"afundo":
			var dur := float(LN[int(f["line"])][3])
			f["v"] = float(f["v"]) * exp(-8.0 * dt)
			f["k"] = smoothstep(0.0, 0.20, tt) if tt < 0.42 else 1.0 - smoothstep(0.42, dur, tt)
			if tt > dur:
				f["st"] = "livre"
				frase.acabou(i)
			elif tt > 0.44 and frase.dono == i and luz_t < 0.0:
				# o afundo acabou no vazio: a frase fica livre para quem começar agora
				frase.acabou(i)
		"linha":
			f["v"] = lerpf(float(f["v"]), clampf(float(f["mv"]), -1.0, 1.0) * 0.8, 1.0 - exp(-dt * 8.0))
			f["k"] = move_toward(float(f["k"]), 0.4, dt * 3.0)
			f["ph"] = float(f["ph"]) + float(f["v"]) * s * dt * 1.9
			if st != "luta" and luz[i] == "" or st_t > 0.4 and st != "luta":
				f["st"] = "livre"
		"finta":
			f["v"] = float(f["v"]) * exp(-8.0 * dt)
			f["k"] = 0.45 * sin(clampf(tt / 0.30, 0.0, 1.0) * PI)
			if tt > 0.30:
				f["st"] = "livre"
		"flecha" when arma == "sabre":
			# balestra: um salto curto com os dois pés e o afundo em seguida (no sabre, cruzar as pernas é falta)
			f["v"] = s * (3.1 if tt < 0.24 else 0.0)
			f["k"] = smoothstep(0.20, 0.38, tt) if tt < 0.56 else 1.0 - smoothstep(0.56, 0.95, tt)
			if tt > 0.95:
				f["st"] = "livre"
				frase.acabou(i)
		"flecha":
			f["v"] = s * (4.4 if tt > 0.16 and tt < 0.62 else 0.3)
			f["k"] = smoothstep(0.08, 0.26, tt) * 0.62 if tt < 0.7 else 0.62 * (1.0 - smoothstep(0.7, 1.15, tt))
			if tt > 1.15:
				f["st"] = "livre"
				frase.acabou(i)
		"parada":
			f["v"] = lerpf(float(f["v"]), -s * 0.5, 1.0 - exp(-8.0 * dt))
			if tt > 0.42:
				# parada que não achou lâmina: um instante aberto
				f["st"] = "livre"
				f["cool"] = 0.34
				var o: Dictionary = F[1 - i]
				if o["st"] == "finta" or (o["st"] == "livre" and o.has("fez_finta")):
					f["fooled"] = int(f["fooled"]) + 1
					if i == 0:
						hud.pop("CAIU NA FINTA!", Hud.CORAL, Vector2(hud.W * 0.5, hud.H * 0.34), 1.0)
					else:
						hud.pop("ELE CAIU NA FINTA: ATAQUE!", Hud.GOLD, Vector2(hud.W * 0.5, hud.H * 0.34), 1.0)
					note("finta enganou %d" % i)
		"presa":
			f["v"] = float(f["v"]) * exp(-8.0 * dt)
			f["k"] = maxf(0.0, 1.0 - tt / 0.75)
			if tt > 0.75:
				f["st"] = "livre"
	if st == "toque" and float(f["v"]) * s > 0.0 and f["st"] != "livre":
		# tocou: o pé da frente já pousou e segura o corpo. Ninguém continua escorregando para cima do outro.
		f["v"] = float(f["v"]) * exp(-dt * 40.0) if _gap() > 1.9 else 0.0
	if f["st"] == "finta":
		f["fez_finta"] = 0.5
	elif f.has("fez_finta"):
		f["fez_finta"] = float(f["fez_finta"]) - dt
		if float(f["fez_finta"]) <= 0.0:
			f.erase("fez_finta")
	f["x"] = clampf(float(f["x"]) + float(f["v"]) * dt, -7.6, 7.6)
	if _gap() < 1.0:
		var c := (float(F[0]["x"]) + float(F[1]["x"])) * 0.5
		F[0]["x"] = c - 0.5
		F[1]["x"] = c + 0.5
	# recuou para fora da pista
	if st == "luta" and absf(float(f["x"])) > 7.2 and signf(float(f["x"])) == -s:
		_point(1 - i, "SAIU DA PISTA")


func _reach_k(f: Dictionary) -> float:
	return _reach_at(f, float(f["k"]))


func _reach_at(f: Dictionary, extension: float) -> float:
	return 0.62 + LAMINA + 1.05 * extension + float(LN[int(f["line"])][1])


## Janela do aparelho. Só dá o duplo se a outra ponta também alcança
## o alvo nesse intervalo, considerando a linha e o recuo de ambos.
func _simultaneous(f: Dictionary, gap: float, opening: float) -> bool:
	if f["hit"] or not f["st"] in ["afundo", "flecha"]:
		return false
	var lunge: bool = f["st"] == "afundo"
	var limit := float(LN[int(f["line"])][2]) if lunge else 0.66
	var dt := minf(0.040, limit - float(f["t"]))
	var time := float(f["t"]) + dt
	if dt <= 0.0 or time < 0.12:
		return false
	var extended := smoothstep(0.0, 0.20, time) if lunge else smoothstep(0.08, 0.26, time) * 0.62
	return _reach_at(f, extended) - 0.10 >= gap + opening * dt


func _hits() -> void:
	if st != "luta":
		return
	var g := _gap()
	var got := [false, false]
	for i in 2:
		var f: Dictionary = F[i]
		var o: Dictionary = F[1 - i]
		if not f["st"] in ["afundo", "flecha"] or f["hit"]:
			continue
		var tt: float = f["t"]
		if tt < 0.12 or tt > (float(LN[int(f["line"])][2]) if f["st"] == "afundo" else 0.66):
			continue
		if _reach_k(f) - 0.10 >= g:
			f["hit"] = true
			# a parada só pega a lâmina se estiver na mesma linha do ataque
			if o["st"] == "parada" and float(o["t"]) < byd(0.36, 0.30, 0.26) * Sport.ease_k() and int(o["pl"]) == int(f["line"]):
				f["st"] = "presa"
				f["t"] = 0.0
				o["st"] = "livre"
				o["resp"] = 0.55
				Sfx.play("esgrima", 0.8)
				for q: Dictionary in [f, o]:
					# as duas lâminas tremem na batida
					q["solta"] = 0.0
					q["arco"] = 0.10
				Fx.at(fx, Vector3((float(F[0]["x"]) + float(F[1]["x"])) * 0.5, 1.5, 0))
				hud.pop("PAROU!" if 1 - i == 0 else "ELE PAROU!", Hud.TEAL if i == 1 else Hud.CORAL, Vector2(hud.W * 0.5, hud.H * 0.34), 1.1)
				Ctl.rumble(0.34 if i == 1 else 0.08, 0.18, 0.075)
				note("parada %d linha %d" % [1 - i, int(o["pl"])])
			else:
				if o["st"] == "parada" and i == 1:
					hud.pop("PARADA NA LINHA ERRADA", Hud.CORAL, Vector2(hud.W * 0.5, hud.H * 0.40), 1.0)
				got[i] = true
	if got[0] or got[1]:
		# toque duplo se o outro também estava chegando
		for i in 2:
			if not got[i] and _simultaneous(F[i], g, float(F[1]["v"]) - float(F[0]["v"])):
				got[i] = true
		if got[0] and got[1]:
			_point(2, "TOQUE DUPLO")
		else:
			var w := 0 if got[0] else 1
			_point(w, "TOQUE %s!" % ["NO PÉ", "NO TRONCO", "NA MÃO"][int(F[w]["line"]) + 1])


## Florete e sabre: cada toque acende a luz do aparelho, que espera pela segunda até travar. Aí a frase decide.
func _hits_frase(dt: float) -> void:
	if st != "luta":
		return
	var g := _gap()
	for i in 2:
		var f: Dictionary = F[i]
		var o: Dictionary = F[1 - i]
		if luz[i] != "" or f["hit"] or not f["st"] in ["afundo", "flecha", "linha"]:
			continue
		var tt: float = f["t"]
		var fim := float(LN[int(f["line"])][2]) if f["st"] == "afundo" else (0.62 if f["st"] == "flecha" else INF)
		if tt < 0.12 or tt > fim or _reach_k(f) - 0.10 < g:
			continue
		f["hit"] = true
		if f["st"] != "linha" and o["st"] == "parada" and float(o["t"]) < byd(0.36, 0.30, 0.26) * Sport.ease_k() and int(o["pl"]) == int(f["line"]):
			f["st"] = "presa"
			f["t"] = 0.0
			o["st"] = "livre"
			o["resp"] = frase.PRAZO
			frase.parou(1 - i)
			for q: Dictionary in [f, o]:
				q["solta"] = 0.0
				q["arco"] = 0.10
			Sfx.play("esgrima", 0.8)
			report.tally("Paradas certas", 1 - i)
			Fx.at(fx, Vector3((float(F[0]["x"]) + float(F[1]["x"])) * 0.5, 1.5, 0))
			hud.pop("PAROU: A VEZ É SUA!" if i == 1 else "ELE PAROU!", Hud.TEAL if i == 1 else Hud.CORAL, Vector2(hud.W * 0.5, hud.H * 0.34), 1.0)
			note("parada %d linha %d" % [1 - i, int(o["pl"])])
			continue
		luz[i] = _alvo(i, g)
		if luz[i] != "":
			lit[i] = 1.6
			Sfx.play("esgrima", 0.6)
			if luz_t < 0.0:
				luz_t = float(W["trava"])
	if luz_t < 0.0:
		return
	luz_t -= dt
	if luz_t > 0.0 and (luz[0] == "" or luz[1] == ""):
		return
	var res := frase.julga(luz, [name_of(P()), name_of(foe_p())])
	veredito = res[1]
	report.tally("Frases com prioridade", frase.dono) if frase.dono >= 0 else null
	note("%s [%s|%s] %s" % [arma, luz[0], luz[1], veredito])
	var w := int(res[0])
	if w < 0:
		_point(-1, "SIMULTÂNEO" if frase.junto else ("FORA DO ALVO" if "branca" in luz else "SEM PONTO"))
	else:
		_point(w, "TOQUE %s!" % W["toque"][int(F[w]["line"]) + 1])


## Onde a ponta caiu. No limite do alcance, com o outro fugindo ou sem apoio, ela escapa do alvo: no florete acende a
## branca e a frase para; no sabre, abaixo da cintura, nada acende.
func _alvo(i: int, g: float) -> String:
	var f: Dictionary = F[i]
	var folga := clampf((_reach_k(f) - 0.10 - g) / 0.30, 0.0, 1.0)
	var foge := clampf(absf(float(F[1 - i]["v"])) / 2.0, 0.0, 1.0)
	var mao := dom(me if i == 0 else foe, "ataque")
	var erro := absf(rng.randfn(0.0, 0.78 + 0.34 * (1.0 - folga) + 0.18 * foge - 0.42 * mao + (0.10 if f["st"] == "flecha" else 0.0)))
	if erro < 1.0:
		return "cor"
	return "branca" if arma == "florete" else ("" if int(f["line"]) < 0 else "cor")


## Sabre: o primeiro segundo decide quase tudo. O rival escolhe entre atacar, cair fora para retomar ou parar, e ajusta
## a escolha ao que o jogador costuma fazer no "allez".
func _abertura() -> String:
	var a := reader.expects("ataca", "abre")
	var s := reader.expects("segura", "abre")
	var ag := reader.trait_of("agressivo")
	return reader.choose({
		"ataca": 0.42 + 0.35 * ag + 0.55 * s - 0.25 * a,
		"cai": 0.40 + 0.25 * reader.trait_of("paciencia") + 0.50 * a - 0.20 * s,
		"para": 0.34 + 0.25 * reader.trait_of("tecnica") + 0.40 * a,
	}, {"ataca": 0.5})


## Cabeça do rival nas armas de prioridade: ele sabe de quem é a vez. Sem ela, para, faz o ataque cair curto ou
## contra-ataca; com ela, afunda, usa a finta, retoma o ataque que ficou no vazio ou espera com a ponta em linha.
func _ai_frase(dt: float) -> void:
	var f: Dictionary = F[1]
	var o: Dictionary = F[0]
	var g := _gap()
	f["think"] = float(f["think"]) - dt
	if o["st"] == "livre":
		o.erase("visto")
	elif o["st"] in ["afundo", "flecha", "finta"] and not o.has("visto"):
		o["visto"] = 1
		_read_bout()
		if g < 3.2 and f["st"] in ["livre", "linha"] and reader.rng.randf() < reader.read(0.45) / (1.0 + 0.22 * float(f["fooled"])):
			f["reage"] = reader.react(0.10)
			f["rl"] = _guard_line(int(o["line"]), lv())
			f["como"] = reader.choose({
				"parada": 0.62 + 0.20 * reader.trait_of("tecnica") + (0.15 if str(f["plano"]) == "para" else 0.0),
				"recua": (0.50 if g > 2.05 else 0.05) + 0.25 * reader.trait_of("paciencia"),
				"contra": 0.18 + 0.25 * reader.trait_of("agressivo") + (0.15 if o["st"] == "finta" else 0.0),
			}, {"contra": 1.0})
		reader.saw(str(o["line"]), "line")
	if f.has("reage"):
		f["reage"] = float(f["reage"]) - dt
		if float(f["reage"]) <= 0.0:
			f.erase("reage")
			if f["st"] == "linha":
				f["st"] = "livre"
			match str(f["como"]):
				"parada": _act(1, "parada", int(f.get("rl", 0)))
				"contra": _act(1, "afundo", 0)
				_:
					f["mv"] = 1.0
					f["think"] = 0.26
					f["retoma"] = 0.8
	f["retoma"] = maxf(0.0, float(f.get("retoma", 0.0)) - dt)
	if f["st"] == "linha":
		# a ponta em linha só vale parada: se o jogador não vem, ele a desfaz
		f["mv"] = 0.3
		if float(f["t"]) > 1.1 or g < 1.9:
			f["st"] = "livre"
			frase.acabou(1)
		return
	if f["st"] != "livre":
		return
	var ln: int = _linha_aberta()
	if float(f["resp"]) > 0.0:
		_act(1, "afundo", ln)
		f["resp"] = 0.0
		return
	# o ataque do jogador acabou no vazio, ou a lâmina dele ficou presa: retoma na hora
	var vazio: bool = o["st"] in ["afundo", "flecha"] and float(o["t"]) > 0.42 or o["st"] == "presa" or float(o["cool"]) > 0.0
	if vazio and g < 2.60 and not f.has("viu_vazio"):
		f["viu_vazio"] = 1
		if reader.rng.randf() < reader.read(0.7):
			_act(1, "afundo", ln)
			return
	elif not vazio:
		f.erase("viu_vazio")
	if float(f["plan"]) > 0.0:
		f["plan"] = float(f["plan"]) - dt
		if float(f["plan"]) <= 0.0 and g < 2.6:
			_act(1, "afundo", ln)
			return
	if str(f["plano"]) != "" and t - allez < 1.1:
		match str(f["plano"]):
			"ataca":
				f["mv"] = -1.0
				if g < 3.05 and g > 2.45:
					_act(1, "flecha", ln)
				elif g <= 2.45:
					_act(1, "afundo", ln)
			"cai":
				f["mv"] = -1.0 if t - allez < 0.22 else 1.0
			_:
				f["mv"] = -0.8 if g > 2.7 else 0.2
		return
	if float(f["think"]) > 0.0:
		return
	f["think"] = reader.rng.randf_range(0.10, 0.34) * lerpf(1.5, 0.85, reader.level)
	_read_bout()
	var prepara := float(o["v"]) > 0.7                    # o jogador vem andando sem esticar o braço: ataque na preparação
	var perto: bool = g < 2.42 + float(LN[ln][1])
	var op := {
		"espera": 0.50 + 0.18 * reader.trait_of("paciencia"),
		"chega": 0.52 + 0.20 * reader.trait_of("agressivo") if g > 2.35 else 0.10,
		"sai": 0.55 if g < 1.9 else 0.20 + 0.15 * reader.trait_of("paciencia"),
	}
	if perto:
		op["afundo"] = 0.42 + 0.22 * reader.trait_of("agressivo") + (0.30 if prepara else 0.0)
		op["finta"] = 0.36 + 0.20 * reader.trait_of("tecnica")
	elif g < 3.1:
		op["flecha"] = 0.26 + 0.20 * reader.trait_of("risco") + (0.18 if prepara else 0.0)
	if g > 2.6 and g < 3.6 and frase.dono == -1 and float(o["v"]) > 0.3:
		op["linha"] = 0.30 + 0.22 * reader.trait_of("paciencia") + (0.10 if arma == "florete" else 0.0)
	match reader.choose(op, {"afundo": 0.5, "flecha": 1.0}):
		"afundo": _act(1, "afundo", ln)
		"flecha": _act(1, "flecha", ln)
		"linha": _act(1, "linha")
		"finta":
			_act(1, "finta", ln)
			f["plan"] = 0.34
		"chega": f["mv"] = -1.0
		"sai": f["mv"] = 1.0
		_: f["mv"] = [-0.4, 0.0, 0.4][reader.rng.randi() % 3]


## Linha que o jogador menos defende: ele repara nas paradas.
func _linha_aberta() -> int:
	var v := {}
	for k: int in [1, 0, -1]:
		v[str(k)] = 0.5 - 0.5 * reader.expects(str(k), "para")
	return int(reader.choose(v))


var abriu := false                 # a primeira ação do jogador depois do "allez" já foi vista
var allez := 0.0


func _point(i: int, txt: String) -> void:
	st = "toque"
	st_t = 0.0
	slow = 0.35
	if arma == "espada":
		veredito = ""
		luz = ["cor", "cor"]
	elif i in [0, 1] and txt == "SAIU DA PISTA":
		veredito = "%s passou a linha do fundo com os dois pés" % name_of(foe_p() if i == 0 else P())
		luz = ["cor", "cor"]
	if i < 0:
		# a frase parou sem ponto: ninguém comemora
		i = 3
	if i == 2 and (extra or (pts[0] == to_win - 1 and pts[1] == to_win - 1)):
		# duplo que decidiria o assalto não vale: repete
		txt = "TOQUE DUPLO ANULADO"
		for k in 2:
			lit[k] = 1.6
	else:
		for k in 2:
			if i == 2 or i == k:
				pts[k] += 1
				lit[k] = 1.6
	Sfx.play("buzina", 0.6)
	Sfx.play("esgrima", 0.6)
	hud.pop(txt, Hud.WHITE if i == 3 else (Hud.GOLD if i != 1 else Hud.CORAL), Vector2(hud.W * 0.5, hud.H * 0.32), 1.7)
	cheer(0.25 if i == 3 else (0.6 if i != 1 else 0.35))
	tocou = mini(i, 2)
	for k in 2:
		var fa: Athlete = F[k]["a"]
		if i >= 2:
			Reage.leve(fa, 0.0)
		else:
			fa.feel("garra" if k == i else "frustrado", 0.95, 1.8)
	PropsLutas.ref_sign(ref_st, "dupla" if i >= 2 else ("lado_e" if i == 0 else "lado_d"), 1.5)
	note("toque %d (%d a %d)" % [i, pts[0], pts[1]])
	_board()


var tocou := 2                     # quem marcou o último toque (2 = os dois)


## Depois do toque a guarda se desfaz: quem marcou se ergue de punho fechado, quem levou baixa a arma e a cabeça.
func _solta_guarda(i: int, a: Athlete, r: Dictionary, d: Vector3) -> Vector3:
	var u := st_t - 0.30
	var w := smoothstep(0.0, 0.45, u)
	if w <= 0.0:
		return d
	r["hip"] = (r["hip"] as Vector3).lerp(Vector3(0, 0.90, 0.02), w)
	r["rot"] = (r["rot"] as Vector3).lerp(Vector3(0, 26, 0), w)
	r["head"] = (r["head"] as Vector3).lerp(Vector3(0, -24, 0), w)
	r["hr"] = (r["hr"] as Vector3).lerp(Vector3(-0.30, 0.80, 0.30), w)
	r["al"] = (r["al"] as Vector3).lerp(Vector3(6, 16, 0), w)
	r["el"] = lerpf(float(r["el"]), 22.0, w)
	r["fr"] = (r["fr"] as Vector3).lerp(Vector3(-0.10, 0.085, 0.14), w)
	r["fl"] = (r["fl"] as Vector3).lerp(Vector3(0.12, 0.085, -0.10), w)
	if tocou == i:
		var soco := maxf(0.0, sin(u * 9.0)) * (1.0 - smoothstep(0.9, 1.3, u))
		r["spine"] = Vector3(-4.0 * w, 0, 0)
		r["al"] = (r["al"] as Vector3).lerp(Vector3(62.0 + 26.0 * soco, 26, 0), w)
		r["el"] = lerpf(float(r["el"]), 108.0 - 22.0 * soco, w)
		a.grip = [1.0, 0.95]
	elif tocou < 2:
		Reage.desanimo(r, u, 0.0)
	return d.lerp(Vector3(0.10, -0.62, 1).normalized(), w).normalized()


## Quanto a mão precisa avançar para a ponta chegar ao corpo do rival, que também pode estar vindo.
func _falta(i: int) -> float:
	return _gap() - 0.17 - LAMINA - float(F[1 - i].get("hz", 0.0))


## Tamanho do afundo (0 curto, 1 inteiro) conforme a distância. Cresce e encolhe aos poucos, e para quando o pé pousa.
func _medida(i: int) -> float:
	var f: Dictionary = F[i]
	var o := float(F[1 - i].get("hz", 0.0))
	var quer := clampf(minf((_falta(i) - 0.84) / 0.44, (_gap() - 0.98 - o - 0.12) / 0.34), 0.0, 1.0)
	if not f["st"] in ["afundo", "flecha", "finta"] and float(f["k"]) < 0.02 or not f.has("med"):
		f["med"] = quer
	elif float(f["k"]) < 0.97 and f["st"] in ["afundo", "flecha", "finta"] or float(f["med"]) > quer + 0.25:
		f["med"] = move_toward(float(f["med"]), quer, 0.10)
	return float(f["med"])


## Lâmina apoiada no corpo do outro: a ponta fica onde encostou e o aço arqueia. Quando solta, ele chicoteia.
func _verga(i: int, f: Dictionary, a: Athlete, w3: Node3D) -> void:
	var lam := w3.get_node("lamina") as MeshInstance3D
	var copo := w3.get_node("copo") as Node3D
	var m := lam.material_override as ShaderMaterial
	var preso: bool = st == "toque" and (tocou == i or tocou == 2) and st_t < 0.34 and f["st"] in ["afundo", "flecha"]
	if preso:
		var o: Athlete = F[1 - i]["a"]
		var osso: int = {1: Athlete.Bn.ANTEBRACO_D, 0: Athlete.Bn.PEITO, -1: Athlete.Bn.COXA_D}[int(f["line"])]
		if arma != "espada":
			osso = [Athlete.Bn.COLUNA, Athlete.Bn.PEITO, Athlete.Bn.CABECA if arma == "sabre" else Athlete.Bn.PEITO][int(f["line"]) + 1]
		var g := w3.global_position
		var ponta := g + w3.global_basis.z.normalized() * LAMINA
		var c := o.bone_pos(osso)
		var pra_mim := Vector3(signf(g.x - c.x), 0, 0)
		var alvo := c + pra_mim * (0.05 if int(f["line"]) == 1 else (0.135 if int(f["line"]) == 0 else 0.10))
		alvo += Vector3(0, clampf(ponta.y - alvo.y, -0.09, 0.09), clampf(ponta.z - alvo.z, -0.07, 0.07))
		var v := alvo - g
		var corda := clampf(v.length(), 0.55, LAMINA - 0.004)
		var arco := sqrt(maxf(0.0, 3.0 * corda * (LAMINA - corda) / 8.0))
		var z := v.normalized()
		var x := Vector3.UP.cross(z).normalized()
		w3.global_basis = Basis(x, z.cross(x), z)
		copo.rotation.x = -atan(4.0 * arco / corda)
		m.set_shader_parameter("corda", corda)
		m.set_shader_parameter("arco", arco)
		m.set_shader_parameter("vibra", 0.0)
		f["solta"] = 0.0
		f["arco"] = arco
		return
	if not f.has("solta"):
		return
	var u := float(f["solta"]) + 1.0 / 60.0
	f["solta"] = u
	var vib := (0.35 * float(f["arco"]) + 0.02) * exp(-5.5 * u) * cos(u * 52.0)
	copo.rotation.x = 0.0
	m.set_shader_parameter("corda", LAMINA)
	m.set_shader_parameter("arco", 0.0)
	m.set_shader_parameter("vibra", vib)
	if u > 1.0:
		m.set_shader_parameter("vibra", 0.0)
		f.erase("solta")


func _pose() -> void:
	for i in 2:
		var f: Dictionary = F[i]
		var a: Athlete = f["a"]
		var s := 1.0 if i == 0 else -1.0
		a.position = Vector3(f["x"], 0.30, 0)
		a.rotation.y = PI / 2 * s
		_wire(i, a)
		if f["st"] == "festa":
			continue
		var k: float = f["k"]
		var r := Athlete.sample_keys([[0.0, BASE], [0.4, EXT], [1.0, Moves.mix(CURTO, LUNGE, _medida(i))]], k)
		var d := (r["bl"] as Vector3).normalized()
		# linha do ataque: a mão sobe para a mão do rival ou desce para o pé
		if f["st"] in ["afundo", "flecha", "finta", "linha"]:
			var ln: Array = LN[int(f["line"])]
			var e := smoothstep(0.0, 0.4, k)
			r["hr"] = (r["hr"] as Vector3) + Vector3(0, float(ln[4]) * e, 0)
			d = d.lerp((ln[5] as Vector3).normalized(), e).normalized()
			# a mão para onde a ponta encosta: dali em diante quem cede é a lâmina
			var hz: float = (r["hr"] as Vector3).z
			r["hr"] = Vector3((r["hr"] as Vector3).x, (r["hr"] as Vector3).y, lerpf(hz, minf(hz, maxf(0.42, _falta(i) + 0.08)), e))
		if f["st"] == "parada":
			var w := sin(clampf(float(f["t"]) / 0.42, 0, 1) * PI) ** 0.5
			r = Moves.mix(r, PARRY, w)
			var pl := int(f["pl"])
			r["hr"] = (r["hr"] as Vector3) + Vector3(0, (0.24 if pl > 0 else (-0.26 if pl < 0 else 0.0)) * w, 0)
			d = (r["bl"] as Vector3).normalized()
			if pl < 0:
				d = d.lerp(Vector3(0.35, -0.75, 1).normalized(), w).normalized()
		elif f["st"] == "flecha" and arma != "sabre":
			var w := sin(clampf(float(f["t"]) / 1.0, 0, 1) * PI)
			r["spine"] = Vector3(26.0 * w, 0, 0)
			f["ph"] = float(f["ph"]) + absf(float(f["v"])) * 0.02
		if st == "toque" and not f["st"] in ["presa"]:
			d = _solta_guarda(i, a, r, d)
		# passos: cada pé avança em metade do ciclo
		var ph := fposmod(float(f["ph"]), 1.0)
		var amp := clampf(absf(float(f["v"])) / 1.5, 0, 1) * 0.16 * (1.0 - k)
		var fr: Vector3 = r["fr"]
		var fl: Vector3 = r["fl"]
		var pa := fposmod(ph, 1.0)
		var pb := fposmod(ph + 0.55, 1.0)
		fr += Vector3(0, maxf(0, sin(pa * TAU)) * amp * 0.45, -cos(pa * TAU) * amp)
		fl += Vector3(0, maxf(0, sin(pb * TAU)) * amp * 0.45, -cos(pb * TAU) * amp)
		var hs := a.hip_h / 0.95
		if not f.has("pernas"):
			f["pernas"] = Pernas.new(5 + i * 13)
		var L: Pernas = f["pernas"]
		if f["st"] in ["afundo", "flecha"]:
			r["fr"] = fr
			r["fl"] = fl
			L.solta()
		for n: String in ["hip", "hr", "fl", "fr"]:
			r[n] = (r[n] as Vector3) * hs
		if not f["st"] in ["afundo", "flecha"] and draw_anim:
			# marcha e rompe com o pé preso ao chão: na frente vai o da frente, para trás sai o de trás
			if not L.ligado():
				L.comeca(a)
			L.salto = 0.017 if st == "luta" else 0.006
			L.hz = 2.15
			L.passo(1.0 / 60.0, a.global_transform, Vector3(f["v"], 0, 0), r["fl"], r["fr"], r.get("flf", Vector3(0.9, 0, 0.2)), r.get("frf", Vector3(0, 0, 1)))
			var inv := a.global_transform.affine_inverse()
			r["fl"] = L.pe(0, inv)
			r["fr"] = L.pe(1, inv)
			r["flf"] = L.ponta(0, inv)
			r["frf"] = L.ponta(1, inv)
			r["hip"] = (r["hip"] as Vector3) + L.quadril
		a.set_rig(r, 0.05)
		var w3: Node3D = a.get_meta("arma")
		if f["st"] == "presa":
			d = Vector3(-0.5, 0.6, 1).normalized()
		elif arma == "sabre" and not (st == "toque" and st_t > 0.30):
			# corte: a lâmina espera erguida e desce para o alvo quando o braço chega
			var sobe := Vector3(0.12, 1.15 if int(f["line"]) > 0 else 0.75, 0.8).normalized()
			var c := smoothstep(0.45, 0.92, k) if f["st"] in ["afundo", "flecha", "finta"] else (1.0 if f["st"] == "linha" else 0.0)
			d = sobe.lerp(d, c).normalized() if f["st"] != "parada" else d
		var x := Vector3.UP.cross(d).normalized()
		w3.transform = Transform3D(Basis(x, d.cross(x), d), r["hr"])
		f["hz"] = (r["hip"] as Vector3).z
		if draw_anim:
			_verga(i, f, a, w3)


## Fio da enroladeira até as costas do atleta.
func _wire(i: int, a: Athlete) -> void:
	if wires.size() <= i:
		return
	var s := -1.0 if i == 0 else 1.0
	var p0 := Vector3(s * 8.75, 0.52, -0.6)
	var p1 := a.position + Vector3(s * 0.16, 0.95, -0.05)
	var d := p1 - p0
	var L := d.length()
	if L < 0.05:
		return
	var y := d / L
	var x := y.cross(Vector3.FORWARD).normalized()
	(wires[i] as MeshInstance3D).transform = Transform3D(Basis(x, y * L, x.cross(y)), (p0 + p1) * 0.5)


func _intro_cam(u: float) -> void:
	cam.to(Vector3(-3.0 + u, 1.9, 4.4), Vector3(0, 1.2, 0), 42, 3.0)
	_pose()


func _ref(dt: float) -> void:
	var c := (float(F[0]["x"]) + float(F[1]["x"])) * 0.5
	PropsLutas.ref_step(ath[-1], ref_st, dt, Vector3(clampf(c, -6.5, 6.5), 0.29, -1.3), Vector3(c, 0.29, 0.4), 1.8)


func _clock_txt() -> String:
	var m := maxf(0.0, clock) * (180.0 / P_LEN)
	return "%d:%02d" % [int(m) / 60, int(m) % 60]


func _per_txt() -> String:
	return "MINUTO EXTRA" if extra else "%dº PERÍODO" % period


func _board() -> void:
	board_t = 0.3
	if board.is_empty():
		return
	var sub := _per_txt() + (" · PRIORIDADE %s" % str((P() if prio == 0 else foe_p())["pais"]) if extra else " · %s ATÉ %d" % [W["nome"], to_win])
	PropsLutas.score([board], faces, str(P()["pais"]), str(pts[0]), str(foe_p()["pais"]), str(pts[1]), _clock_txt(), sub, Color("#ff5a5a"), Color("#5aff8a"))


func _cams() -> void:
	var c := (float(F[0]["x"]) + float(F[1]["x"])) * 0.5
	var g := _gap()
	if st == "toque" and st_t < 1.2:
		cam.to(Vector3(c + 1.1, 1.65, 3.4 + g * 0.4), Vector3(c, 1.25, 0), 38, 5.0)
	else:
		cam.to(Vector3(c, 1.95, 4.9 + maxf(0, g - 3.0) * 0.9), Vector3(c, 1.12, 0), 36, 4.0)


func _chip(h: Hud, p: Vector2, txt: String, sz: float, col: Color) -> void:
	var w := h.text_w(txt, sz, "texto_forte") + 20.0
	h.rect(Rect2(p.x - w * 0.5, p.y - sz * 0.75, w, sz * 1.5), Color(Hud.NAVY, 0.88), 6)
	h.text(p, txt, sz, col, "texto_forte")


func _hud(h: Hud) -> void:
	if phase != "play":
		return
	h.score(P(), foe_p(), str(pts[0]), str(pts[1]), _clock_txt(), "%s · %s" % [NAMES[stage], _per_txt()], [["P" if prio == 0 else "", "P" if prio == 1 else ""]] if extra else [])
	for i in 2:
		if lit[i] > 0.0:
			h.rect(Rect2(h.W * 0.5 - 500 if i == 0 else h.W * 0.5 + 60, 130, 440, 18), Color.WHITE if luz[i] == "branca" else (Color("#ff3a3a") if i == 0 else Color("#3aff6a")), 9)
	if st == "toque" and veredito != "" and st_t > 0.12:
		_chip(h, Vector2(h.W * 0.5, h.H * 0.32 + 58), veredito, 24, Hud.WHITE)
	if st == "luta" and arma != "espada" and frase.dono >= 0:
		_chip(h, Vector2(h.W * 0.5 + (-250.0 if frase.dono == 0 else 250.0), 168), "SIMULTÂNEO" if frase.junto else "PRIORIDADE", 19, Hud.GOLD if frase.dono == 0 else Hud.CORAL)
	if st == "luta":
		# linha de cada ação em curso: a do rival é o que a parada precisa copiar
		for i in 2:
			var f: Dictionary = F[i]
			var x := h.W * 0.5 + (-250.0 if i == 0 else 250.0)
			if f["st"] in ["afundo", "flecha", "finta"]:
				var ln := int(f["line"])
				h.draw_circle(Vector2(x, 210), 26, Color(Hud.NAVY, 0.9), true, -1, true)
				h.arrow(Vector2(x, 210), ARROW[ln] if i == 0 or ln != 0 else "◀", 15, Hud.CORAL if i == 1 else Hud.GOLD)
				_chip(h, Vector2(x, 252), ("ATAQUE NA LINHA " if i == 1 else "LINHA ") + str(LN[ln][0]), 17, Hud.WHITE)
			elif f["st"] == "parada":
				_chip(h, Vector2(x, 252), "PARADA " + str(LN[int(f["pl"])][0]), 17, Hud.TEAL)
			elif float(f["cool"]) > 0.0:
				_chip(h, Vector2(x, 252), "ABERTO!", 19, Hud.GOLD if i == 1 else Hud.CORAL)
		if float(F[0]["resp"]) > 0.0:
			h.hint("RESPONDA AGORA: {a}", h.H - 120, 32)
	if arma == "espada":
		h.hint("{left}{right} distância · {a} afundo (toque curto: finta) · {b} parada · {x} flecha · {up}{down} escolhem a linha", h.H - 46, 22)
	else:
		h.hint("{left}{right} distância · {a} afundo (toque curto: finta) · {b} parada ou batida na lâmina · {x} %s · {l} ponta em linha · {up}{down} linha" % ("balestra" if arma == "sabre" else "flecha"), h.H - 46, 22)


## Robô de teste: controla a distância, lê a linha na maioria das paradas, varia a linha do ataque e usa a finta.
var bot := {"hold": 0.0, "ln": 0.0}

func _bot(dt: float) -> void:
	Ctl.bot_btn = {}
	Ctl.bot_dir = Vector2.ZERO
	if st != "luta":
		bot["hold"] = 0.0
		return
	var g := _gap()
	var f: Dictionary = F[0]
	var o: Dictionary = F[1]
	var z := fposmod(t * 1.618, 1.0)
	Ctl.bot_dir.x = 1.0 if g > 2.7 else (-1.0 if g < 2.1 else sin(t * 3.0))
	if arma != "espada":
		_bot_frase(dt, g, f, o)
		return
	if float(bot["hold"]) > 0.0:
		# segura o botão para o afundo sair inteiro; solta logo quando quer só a finta
		bot["hold"] = float(bot["hold"]) - dt
		Ctl.bot_btn["a"] = true
		Ctl.bot_dir.y = float(bot["ln"])
	elif f["st"] != "livre":
		pass
	elif float(f["resp"]) > 0.0 or o["st"] == "presa" or (float(o["cool"]) > 0.0 and g < 2.5):
		# resposta depois da parada, ou rival aberto depois de parar no vazio
		_bot_attack([1.0, 0.0, -1.0][int(t * 5.0) % 3], 0.25)
	elif o["st"] in ["afundo", "finta"] and float(o["t"]) > 0.08 and int(t * 20.0) % 3 != 0:
		Ctl.bot_btn["b"] = true
		# lê a linha em três quartos das vezes
		Ctl.bot_dir.y = float(int(o["line"])) if z > 0.25 else [1.0, 0.0, -1.0][int(t * 7.0) % 3]
	elif float(f.get("prep", 0.0)) > 0.0 and not (g < 2.35 and float(o["mv"]) > 0.0):
		f["prep"] = float(f["prep"]) - dt
		var quer := 2.95 + 0.25 * sin(t * 2.1 + 1.0)
		Ctl.bot_dir.x = clampf((g - quer) * 2.5, -1.0, 1.0)
		if g < 2.1:
			f["prep"] = 0.0
	elif g < 2.5 and int(t * 60) % 14 == 0:
		f["prep"] = 0.4 + 1.0 * z
		_bot_attack([0.0, 1.0, -1.0, 0.0, 1.0][int(t * 0.9) % 5], 0.04 if z > 0.7 else 0.25)


func _bot_attack(ln: float, hold: float) -> void:
	bot["hold"] = hold
	bot["ln"] = ln
	Ctl.bot_btn["a"] = true
	Ctl.bot_dir.y = ln


## Robô nas armas de prioridade: escolhe a saída do "allez", responde uma vez a cada ataque que vê e retoma o que cai curto.
func _bot_frase(dt: float, g: float, f: Dictionary, o: Dictionary) -> void:
	bot["olho"] = float(bot.get("olho", 0.0)) - dt
	if o["st"] in ["afundo", "flecha", "finta"]:
		if not bot.get("viu", false):
			bot["viu"] = true
			var z := bot_rng.randf()
			bot["como"] = "para" if z < 0.50 else ("foge" if z < 0.72 else ("contra" if z < 0.80 else ""))
			bot["olho"] = bot_rng.randf_range(0.09, 0.15)
			bot["para"] = float(int(o["line"])) if bot_rng.randf() < 0.72 else [1.0, 0.0, -1.0][bot_rng.randi() % 3]
	else:
		bot["viu"] = false
	if float(bot["hold"]) > 0.0:
		bot["hold"] = float(bot["hold"]) - dt
		Ctl.bot_btn["a"] = true
		Ctl.bot_dir.y = float(bot["ln"])
		return
	if f["st"] != "livre":
		return
	var ln: float = [1.0, 0.0, -1.0, 0.0][bot_rng.randi() % 4]
	if float(f["resp"]) > 0.0 or o["st"] == "presa" or (float(o["cool"]) > 0.0 or o["st"] in ["afundo", "flecha"] and float(o["t"]) > 0.44) and g < 2.5:
		_bot_attack(ln, 0.25)
		return
	if o["st"] == "linha" and g < 2.7:
		Ctl.bot_btn["b"] = true
		return
	if bot["viu"] and str(bot["como"]) != "":
		if str(bot["como"]) == "foge":
			Ctl.bot_dir.x = -1.0
		elif float(bot["olho"]) <= 0.0:
			if str(bot["como"]) == "para":
				Ctl.bot_btn["b"] = true
				Ctl.bot_dir.y = float(bot["para"])
			else:
				_bot_attack(0.0, 0.25)
			bot["como"] = ""
		return
	if arma == "sabre" and t - allez < 0.9:
		var saida := int(allez * 7.0) % 3
		Ctl.bot_dir.x = 1.0 if saida == 0 or t - allez < 0.22 else (-1.0 if saida == 1 else 0.3 * signf(g - 2.7))
		if saida == 0 and g < 3.0:
			Ctl.bot_dir.y = ln
			Ctl.bot_btn["x" if g > 2.5 else "a"] = true
			bot["hold"] = 0.0 if g > 2.5 else 0.25
			bot["ln"] = ln
		return
	Ctl.bot_dir.x = clampf((g - 2.62 - 0.30 * sin(t * 2.3)) * 3.0, -1.0, 1.0)
	if g < 2.48 and bot_rng.randf() < dt * (5.5 if float(o["v"]) < -0.6 else 2.6):
		_bot_attack(ln, 0.04 if bot_rng.randf() < 0.22 else 0.25)
	elif g > 2.5 and g < 3.0 and bot_rng.randf() < dt * 0.5:
		Ctl.bot_btn["x"] = true
		Ctl.bot_dir.y = ln


var bot_rng := RandomNumberGenerator.new()
