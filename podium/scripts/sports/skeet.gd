extends Sport
## Skeet: campo oficial (duas casas a 36,8 m, estações num arco de 19,2 m em volta do ponto de cruzamento).
## Classificação encurtada: 16 pratos em cinco estações (1, 3, 4, 5 e 7), com simples da casa alta, da baixa e duplas.
## Os quatro melhores vão à final: duplas na estação 4, e o pior sai a cada rodada, até sobrar o campeão.
## O atirador escolhe onde esperar o prato, chama, o prato sai com atraso, e só então a arma sobe ao ombro.
## Na fossa olímpica (p.tipo "fossa", campo em `Fossa`), a arma já espera no ombro, o prato foge do atirador e há dois cartuchos.
## Um cartucho por prato; é preciso atirar à frente do prato (o chumbo leva tempo para chegar).

const RAD := 19.2
const CH := 5.49                   # do ponto de cruzamento (origem) até a linha de base das casas
const TRAP := [Vector3(-19.0, 3.05, 5.49), Vector3(19.0, 1.07, 5.49)]      # casa alta, casa baixa
const EYE := 1.62
const SHOT_V := 380.0
const NAMES := {"H": "SIMPLES · CASA ALTA", "L": "SIMPLES · CASA BAIXA", "D": "DUPLA"}

var fossa := false
var eq := false                    # fossa por equipes mistas: um homem e uma mulher por país, os pontos se somam
var minds: Array = []              # cabeça de cada um: nível, frieza e pressão do momento
var vagas := 4                     # quantos passam à final
var calls: Array = []              # [estação, tipo]
var ci := 0
var total := 16
var pts: Array = []                # pratos na classificação
var fpts: Array = []               # pratos na final
var shot_n := 0                    # pratos já lançados para o jogador
var final_on := false
var alive: Array = []
var out: Array = []
var st := "espera"
var st_t := 0.0
var station := 1
var typ := "H"
var yaw := 0.0
var pitch := 0.14
var base := 0.0                    # giro que encara o ponto de cruzamento
var mount := 0.0
var recoil := 0.0
var shells := 0
var delay := 0.0
var clays: Array = []
var broke := 0
var warned := false
var fault := false
var v0: Array = []
var guns: Array = []
var fx: GPUParticles3D
var fin_round := 0
var fin_seq: Array = []            # ordem da rodada: [atirador, dupla]
var fin_k := 0
var fin_tiro := 0                  # fossa: pratos do jogador na final
var doubles := 2
var actor := -1
var rv := {}                       # rival em cena: tempos e mira
var ump: Athlete
var ump_st := {}
var tela: Dictionary = {}
var say_miss := ""
var par_ok := 0                    # equipe mista: pratos quebrados pelo par
var pad_lbl: Array = []
var bot_see := 0.0


func _setup() -> void:
	cam.locked = true
	hype_base = 0.12
	intro_len = 5.0
	fossa = str(ev["p"].get("tipo", "")) == "fossa"
	eq = bool(ev["p"].get("eq", false))
	for i in people.size():
		minds.append(Mente.new(people[i], dif, int(rng.seed) + i))
	if fossa:
		_setup_fossa()
		return
	var short := int(Save.opt("dur")) == 0
	for s: int in ([1, 4, 7] if short else [1, 3, 4, 5, 7]):
		calls.append([s, "H"])
		calls.append([s, "L"])
		if s in [1, 4, 7]:
			calls.append([s, "D"])
	doubles = 1 if short else 2
	total = 0
	for c: Array in calls:
		total += 2 if c[1] == "D" else 1
	for k in 2:
		v0.append(_solve(TRAP[k]))
	for i in people.size():
		pts.append(0)
		fpts.append(0)
	_field()
	for i in ath.size():
		var g := Gear.gun("skeet")
		ath[i].add_child(g)
		guns.append(g)
		Protecao.tiro(ath[i], true, Person.col(str(people[i]["pais"]), 0))
	fx = Fx.burst(self, "prato", 40)
	ump = Cast.make(PropsLutas.ref_person(int(rng.seed % 97), "campo"), "arbitro")
	add_child(ump)
	ump_st = PropsLutas.ref_new(ump, Vector3.ZERO)
	station = int(calls[0][0])
	_place()


func _setup_fossa() -> void:
	var voltas := [2, 3, 5][clampi(int(Save.opt("dur")), 0, 2)] as int
	if eq:
		voltas = maxi(2, voltas - 1)
	for v in voltas:
		for k in 5:
			calls.append([k + 1, "F"])
	total = calls.size() * (2 if eq else 1)
	vagas = mini(4 if eq else 8, people.size() - 1)
	for i in people.size():
		pts.append(0)
		fpts.append(0)
	tela = Fossa.campo(self, "FOSSA OLÍMPICA · JOGOS MUNDIAIS 2028")
	for i in ath.size():
		var g := Gear.gun("skeet")
		ath[i].add_child(g)
		guns.append(g)
		Protecao.tiro(ath[i], true, Person.col(str(people[i]["pais"]), 0))
	fx = Fx.burst(self, "prato", 40)
	ump = Cast.make(PropsLutas.ref_person(int(rng.seed % 97)), "arbitro")
	add_child(ump)
	ump_st = PropsLutas.ref_new(ump, Vector3.ZERO)
	station = 1
	_place()


## Estação i (1 a 8). 1 a 7 no arco, da casa alta para a baixa; 8 no meio da linha de base.
func _station(i: int) -> Vector3:
	if fossa:
		return Fossa.posto(i)
	if i >= 8:
		return Vector3(0, 0, CH)
	var a := deg_to_rad(-73.4 + (i - 1) * 24.467)
	return Vector3(sin(a) * RAD, 0, cos(a) * RAD)


## Velocidade de saída para o prato passar a 4,57 m sobre o ponto de cruzamento e cair a uns 66 m.
func _solve(trap: Vector3) -> Vector3:
	var hd := Vector2(-trap.x, -trap.z)
	var dc := hd.length()
	hd = hd / dc
	var lo := 14.0
	var hi := 40.0
	var best := Vector3.ZERO
	for it in 22:
		var v := (lo + hi) * 0.5
		var a0 := 0.0
		var a1 := 0.9
		for jt in 22:
			var a := (a0 + a1) * 0.5
			if _sim(trap.y, v, a, dc).x < 4.57:
				a0 = a
			else:
				a1 = a
		var ang := (a0 + a1) * 0.5
		best = Vector3(hd.x * cos(ang), sin(ang), hd.y * cos(ang)) * v
		if _sim(trap.y, v, ang, dc).y < 66.0:
			lo = v
		else:
			hi = v
	return best


## Voo do prato em 2D: devolve (altura ao passar pela distância dc, alcance).
func _sim(y0: float, v: float, ang: float, dc: float) -> Vector2:
	var p := Vector2(0, y0)
	var vv := Vector2(cos(ang), sin(ang)) * v
	var yc := -1.0
	var dt := 1.0 / 60.0
	for k in 900:
		vv.y -= 9.8 * 0.72 * dt
		vv *= 1.0 - 0.12 * dt
		var q := p + vv * dt
		if yc < 0.0 and q.x >= dc:
			yc = lerpf(p.y, q.y, (dc - p.x) / maxf(q.x - p.x, 0.0001))
		p = q
		if p.y <= 0.0:
			break
	return Vector2(yc, p.x)


## Campo de skeet com as medidas oficiais e o entorno.
func _field() -> void:
	Stage.sky(self, "dia", 200.0)
	Stage.ground(self, "mato", Vector2(150, 158), Vector3(3, 0, -17))
	# gramado aparado do campo de tiro
	var lawn := PackedVector2Array()
	for k in 48:
		var a := TAU * k / 48.0
		lawn.append(Vector2(cos(a) * 50.0, sin(a) * 33.0 - 3.0))
	Stage.patch(self, "grama", lawn, 0.012, {"col": Color("#5c9a4b"), "col2": Color("#538f44"), "corte": 2, "scale": 1.3})
	# calçadas de concreto: o arco das estações, a linha de base entre as casas e o acesso pela área de espera
	var walk := {"col": Color("#cfc8b4"), "col2": Color("#c2bba6")}
	var arc := PackedVector2Array()
	for k in 41:
		var a := deg_to_rad(lerpf(-76.5, 76.5, k / 40.0))
		arc.append(Vector2(sin(a), cos(a)) * (RAD + 0.75))
	for k in 41:
		var a := deg_to_rad(lerpf(76.5, -76.5, k / 40.0))
		arc.append(Vector2(sin(a), cos(a)) * (RAD - 0.75))
	Stage.patch(self, "concreto", arc, 0.022, walk)
	Stage.patch(self, "concreto", PackedVector2Array([Vector2(-17.4, CH - 0.6), Vector2(17.4, CH - 0.6), Vector2(17.4, CH + 0.6), Vector2(-17.4, CH + 0.6)]), 0.021, walk)
	Stage.patch(self, "concreto", PackedVector2Array([Vector2(-1.0, RAD + 0.7), Vector2(1.0, RAD + 0.7), Vector2(1.0, 25.0), Vector2(-1.0, 25.0)]), 0.021, walk)
	Stage.patch(self, "concreto", PackedVector2Array([Vector2(-13.0, 25.0), Vector2(20.5, 25.0), Vector2(20.5, 29.4), Vector2(-13.0, 29.4)]), 0.02, walk)
	Stage.hills(self, 330, 46, Color("#5f7a48"), 3, "campo")
	Entorno.campo(self, Rect2(-72, -96, 150, 158), {"r": 330, "sd": 8, "especie": "pinheiro", "outra": "arvore", "vila": Vector3(52, 0, 74)})
	var t: Array = []
	for i in 110:
		var a := lerpf(-1.6, 1.6, i / 110.0)
		t.append(Vector3(sin(a) * (105 + (i * 7) % 40), 0, -cos(a) * (105 + (i * 7) % 40)))
	Stage.trees(self, t, "pinheiro", 2)
	# renques de árvores entre os campos e em volta da sede
	var t2: Array = []
	for i in 26:
		t2.append(Vector3(-56.0 - (i % 3) * 3.5, 0, 30.0 - i * 4.4))
		t2.append(Vector3(58.0 + (i % 4) * 4.0, 0, 36.0 - i * 5.2))
	for i in 8:
		t2.append(Vector3(38.0 + i * 5.0, 0, 44.0 + (i % 2) * 5.0))
		t2.append(Vector3(-36.0 - i * 5.0, 0, 46.0 + (i % 3) * 4.0))
	Stage.trees(self, t2, "arvore", 5)
	Stage.stand(self, Vector3(-24, 0, 33), Vector3(24, 0, 33), 9)
	Stage.boards(self, Vector3(24, 0, 32.2), Vector3(-24, 0, 32.2), 1.0, 2)
	var b := Build.new()
	PropsPrecisao.skeet_house(b, Props.xf(Vector3(TRAP[0].x, 0, TRAP[0].z), 90.0), true, Stage.CORAL)
	PropsPrecisao.skeet_house(b, Props.xf(Vector3(TRAP[1].x, 0, TRAP[1].z), -90.0), false, Stage.TEAL)
	# campo vizinho, à esquerda (casas e lajes, sem jogo)
	PropsPrecisao.skeet_house(b, Props.xf(Vector3(-95.0, 0, 9.0), 90.0), true, Color("#6C3BD1"))
	PropsPrecisao.skeet_house(b, Props.xf(Vector3(-63.0, 0, 9.0), -90.0), false, Stage.GOLD)
	for i in range(1, 8):
		var q := _station(i) * 0.83 + Vector3(-79.0, 0, 3.5)
		PropsPrecisao.skeet_pad(b, q, 0.0, false)
	var hulls: Array = []
	for i in range(1, 9):
		var p := _station(i)
		var out := Vector3(p.x, 0, p.z).normalized() if i < 8 else Vector3(0, 0, 1)
		PropsPrecisao.skeet_pad(b, p, atan2(-p.x, -p.z) if i < 8 else PI, i < 8)
		var l := Stage.label(self, str(i), p + Vector3(0, 0.07, 0) + out * 0.78, 0.5, Color("#fff4c8"), Vector3(-90, rad_to_deg(atan2(-p.x, -p.z)) + 180.0, 0))
		pad_lbl.append(l)
		if i < 8:
			# cesto de cartuchos vazios à direita de quem atira e estaca com o número
			var side := out.cross(Vector3.UP)
			PropsRaias.basket(b, Transform3D(Basis(Vector3.UP, atan2(-p.x, -p.z)), p + out * 0.25 - side * 0.95), Color("#3a4058"))
			hulls.append(p - side * 0.2)
			var sp := p + out * 1.25 + side * 0.75
			b.color(Color("#f2efe6"), 0.75).mat("madeira")
			b.beam(sp, sp + Vector3(0, 0.7, 0), 0.05, 0.05, out)
			b.color(Stage.NAVY, 0.6).mat("metal_pintado")
			b.box(sp + Vector3(0, 0.82, 0), Vector3(0.26, 0.26, 0.02), Basis(Vector3.UP, atan2(out.x, out.z)), 0.004)
			var sl := Stage.label(self, str(i), sp + Vector3(0, 0.82, 0) + out * 0.013, 0.2, Color.WHITE)
			sl.rotation.y = atan2(out.x, out.z)
			sl.double_sided = false
	# estaca do ponto de cruzamento e marcos de limite (40,3 m de cada casa) e de alcance (66 m)
	b.color(Color.WHITE, 0.6).mat("metal_pintado")
	b.cyl(Vector3.ZERO, Vector3(0, 0.9, 0), 0.03, 8)
	b.lathe(Vector3.ZERO, [[0.12, 0.0], [0.12, 0.02], [0.035, 0.06]], 10)
	b.color(Stage.CORAL, 0.6).mat("plastico")
	b.ball(Vector3(0, 0.98, 0), 0.085, 10)
	for k in 2:
		var tr: Vector3 = TRAP[k]
		var hd := Vector3(-tr.x, 0, -tr.z).normalized()
		for d: float in [40.3, 66.0]:
			var q := Vector3(tr.x, 0, tr.z) + hd * d
			b.color(Color("#f2efe6"), 0.7).mat("madeira")
			b.beam(q, q + Vector3(0, 1.3, 0), 0.07, 0.07, hd)
			b.color(Color("#ff7a2e") if d < 50.0 else Color("#f4f4f2"), 0.6).mat("metal_pintado")
			b.box(q + Vector3(0, 1.25, 0) - hd * 0.045, Vector3(0.42, 0.3, 0.015), Basis(Vector3.UP, atan2(hd.x, hd.z)), 0.004)
	# talude de contenção ao fundo, com postes, cabos e rede de segurança
	for k in 16:
		var a0 := lerpf(-1.25, 1.25, k / 16.0)
		var a1 := lerpf(-1.25, 1.25, (k + 1) / 16.0)
		var p0 := Vector3(sin(a0) * 84.0, 0, -cos(a0) * 84.0 + 8.0)
		var p1 := Vector3(sin(a1) * 84.0, 0, -cos(a1) * 84.0 + 8.0)
		var n0 := Vector3(sin(a0), 0, -cos(a0)) * 9.0
		var n1 := Vector3(sin(a1), 0, -cos(a1)) * 9.0
		var up := Vector3(0, 3.2, 0)
		b.color(Color("#4f7f42"), 0.95).mat("tecido")
		# perfil arredondado do talude: pé, encosta, crista e costas
		var prof := [[0.0, 0.0], [0.12, 0.45], [0.3, 0.86], [0.45, 1.0], [0.62, 0.9], [0.84, 0.4], [1.0, 0.0]]
		for j in prof.size() - 1:
			var u0: float = prof[j][0]
			var u1: float = prof[j + 1][0]
			var h0: float = prof[j][1]
			var h1: float = prof[j + 1][1]
			b.quad(p0 + n0 * u0 + up * h0, p1 + n1 * u0 + up * h0, p1 + n1 * u1 + up * h1, p0 + n0 * u1 + up * h1)
		var c0 := p0 + n0 * 0.45 + up
		var c1 := p1 + n1 * 0.45 + up
		b.color(Props.STEEL, 0.45).mat("galvanizado")
		b.tube([c0 - Vector3(0, 0.3, 0), c0 + Vector3(0, 3.0, 0), c0 + Vector3(0, 6.0, 0)], [0.08, 0.07, 0.05], 8)
		for hh: float in [6.0, 4.5, 3.0, 1.5, 0.3]:
			b.cyl(c0 + Vector3(0, hh, 0), c1 + Vector3(0, hh, 0), 0.012, 4)
		for j in range(1, 12):
			var cc := c0.lerp(c1, j / 12.0)
			b.cyl(cc + Vector3(0, 0.3, 0), cc + Vector3(0, 6.0, 0), 0.006, 3)
	# área de espera: bancos, tenda do júri, cabide de armas, cercas, lixeiras e som
	var seats := Props.bench(b, Props.xf(Vector3(-6.5, 0, 27.4), 180.0), 4.4, Stage.TEAL)
	seats.append_array(Props.bench(b, Props.xf(Vector3(6.5, 0, 27.4), 180.0), 4.4, Stage.CORAL))
	PropsCampo.umbrella(b, Vector3(-6.5, 0, 28.3), Color("#17c3b2"), 2.2)
	PropsCampo.umbrella(b, Vector3(6.5, 0, 28.3), Color("#ff5a4e"), 2.2)
	Props.cooler(b, Props.xf(Vector3(10.2, 0, 27.4), 180.0))
	Props.bag(b, Props.xf(Vector3(-3.4, 0, 27.9), 140.0), Stage.NAVY)
	Props.bag(b, Props.xf(Vector3(3.3, 0, 28.0), 200.0), Stage.CORAL)
	PropsPrecisao.rail_fence(b, Vector3(-26, 0, 30.0), Vector3(-1.6, 0, 30.0))
	PropsPrecisao.rail_fence(b, Vector3(1.6, 0, 30.0), Vector3(26, 0, 30.0))
	PropsPrecisao.rail_fence(b, Vector3(-26, 0, 30.0), Vector3(-29.0, 0, 8.0))
	PropsPrecisao.rail_fence(b, Vector3(26, 0, 30.0), Vector3(29.0, 0, 8.0))
	PropsPrecisao.rail_fence(b, Vector3(-48.0, 0, 34.0), Vector3(-50.0, 0, -24.0))
	PropsPrecisao.tent(b, Props.xf(Vector3(-14.5, 0, 26.6), 160.0), Color("#f4f4f0"), 3.6)
	PropsPrecisao.tent(b, Props.xf(Vector3(17.6, 0, 26.9), 200.0), Color("#2457c8"), 3.4)
	PropsPrecisao.bin(b, Vector3(-10.6, 0, 28.6))
	PropsPrecisao.bin(b, Vector3(12.2, 0, 28.6))
	PropsPrecisao.speaker_pole(b, Vector3(-27.5, 0, 28.5), 2.4)
	PropsPrecisao.speaker_pole(b, Vector3(27.5, 0, 28.5), -2.4)
	PropsPrecisao.speaker_pole(b, Vector3(-30.0, 0, 2.0), 1.6)
	PropsPrecisao.speaker_pole(b, Vector3(30.0, 0, 2.0), -1.6)
	# mesa de munição com caixas de cartuchos
	Props.table(b, Props.xf(Vector3(17.6, 0, 26.9), 200.0), 2.0, {"mon": 0, "cad": 1, "col": Color("#30364f")})
	add_child(b.node())
	var sub: Array = []
	for k in seats.size():
		if k % 3 != 1:
			sub.append(seats[k])
	Props.people(self, sub, true, 13)
	PropsPrecisao.gun_rack(self, Props.xf(Vector3(0, 0, 27.6), 180.0), 6)
	Props.officials(self, Props.xf(Vector3(-14.5, 0, 26.5), 160.0), 3.0, {"txt": "JÚRI"})
	Props.camera_crew(self, Props.xf(Vector3(12.5, 0, 23.0), 215.0), 2.0)
	Props.camera_crew(self, Props.xf(Vector3(-22.5, 0, 12.0), 110.0))
	Props.camera_crew(self, Props.xf(Vector3(23.0, 0, 11.0), -110.0))
	PropsPrecisao.shards(self, Rect2(-34, -44, 68, 40), 520, 4, hulls)
	PropsPrecisao.clubhouse(self, Props.xf(Vector3(50.0, 0, 14.0), -105.0), 18.0)
	tela = Props.scoreboard(self, Props.xf(Vector3(-21.0, 0, 26.5), 150.0), 5.2, 2.9, 1.5, "SKEET · JOGOS MUNDIAIS 2028")


## Põe o jogador na estação, o esquadrão na fila atrás e o árbitro ao lado.
func _place() -> void:
	var p := _station(station)
	var back := Vector3(p.x, 0, p.z).normalized() if station < 8 else Vector3(0, 0, 1)
	var side := back.cross(Vector3.UP)
	if station in [1, 7]:
		# colado na casa: o esquadrão e o árbitro ficam do lado do público
		back = Vector3(0, 0, 1)
		side = Vector3(signf(p.x), 0, 0) * -1.0
	base = atan2(-p.x, -p.z)
	if fossa:
		base = PI
		back = Vector3(0, 0, 1)
		side = Vector3.RIGHT
	var who := actor if final_on and actor >= 0 else me
	var k := 0
	for i in ath.size():
		var a := ath[i]
		a.visible = not final_on or i in alive or i == me
		if i == who:
			a.position = p
			a.rotation.y = base
		else:
			a.position = p + back * (4.6 + (k % 2) * 0.9) + side * (2.6 + k * 1.0)
			if fossa:
				# o esquadrão ocupa os outros postos; o resto espera no caminho de volta
				var n := k + 1 if k + 1 < station else k + 2
				a.position = Fossa.posto(n) if n <= 5 else Vector3(-7.0 + (k - 4) * 1.4, 0, Fossa.RECUO + 4.6)
			a.rotation.y = base - 0.25
			_rig(a, guns[i], 0.3, 0.0, 0.0)
			k += 1
	ump.position = p + back * 2.6 - side * 0.4 if station in [1, 7] else p + back * 0.9 + side * 2.7
	if fossa:
		ump.position = Vector3(-8.8, 0, Fossa.RECUO + 2.4)
	ump.rotation.y = base
	for i in pad_lbl.size():
		(pad_lbl[i] as Label3D).modulate = Hud.GOLD if i + 1 == station else Color("#fff4c8")


## Fim: a espingarda desce ao lado da perna, cano para o chão, e o atleta reage em pé.
func _larga(i: int) -> void:
	var g: Node3D = guns[i]
	var a := ath[i]
	if g.get_parent() != a:
		return
	a.remove_child(g)
	a.play("parado", {"blend": 0.4, "from": i * 0.6})
	a.hold(1, g, Transform3D(Basis(Vector3(0, 0, 1), Vector3(0.8, 0.6, 0), Vector3(-0.6, 0.8, 0)), Vector3.ZERO))
	a.grip = [0.24, 0.85]


## Pose com a espingarda: mt 0 = arma baixa (pronta, na cintura), 1 = no ombro. px = elevação da mira.
func _rig(a: Athlete, g: Node3D, px: float, mt: float, rc: float) -> void:
	var h := a.hip_h / 0.95
	# a soleira (0,386 m atrás do guarda-mato) encosta na frente do ombro, sem entrar no corpo; embaixo passa ao lado da cintura
	var org := Vector3(lerpf(-0.215, -0.135, mt), lerpf(1.12, 1.375, mt) * h, lerpf(0.27, 0.350, mt) * h)
	var gp := px * lerpf(0.55, 1.0, mt) + (1.0 - mt) * 0.30
	var f := Vector3(0, sin(gp), cos(gp))
	g.transform = Transform3D(Basis(Vector3.RIGHT, -gp), org + f * (-0.05 * rc))
	var x := g.transform
	var twist := lerpf(28.0, 40.0, mt)
	a.set_rig({"hip": Vector3(0, a.hip_h * 0.97, 0), "rot": Vector3(0, -twist, 0), "spine": Vector3(6 - rad_to_deg(px) * 0.6, 0, 0), "head": Vector3(8 * mt - rad_to_deg(px) * 0.5 * (1.0 - mt), twist, 10 * mt), "fl": Vector3(0.12, 0.085, 0.24), "fr": Vector3(-0.16, 0.085, -0.16), "flf": Vector3(0.1, 0, 1), "frf": Vector3(-0.6, 0, 1),
		"hl": x * Vector3(0.0, -0.035, lerpf(0.36, 0.25, mt)), "hlp": Vector3(0.4, -1, 0), "hlf": Vector3(-0.3, 0.2, 1), "hln": Vector3(0, 1, 0), "hr": x * Vector3(-0.01, -0.03, -0.05), "hrp": Vector3(-1, -0.4, 0), "hrf": Vector3(0.4, 0.2, 1), "hrn": Vector3(1, 0.3, 0)}, 0.2)
	a.grip = [0.6, 0.8]


func _intro_cam(u: float) -> void:
	cam.tele = 1.0
	var p := A().position
	cam.to(p + Vector3(lerpf(7.0, 4.5, u), lerpf(3.2, 2.2, u), lerpf(9.0, 6.0, u)), Vector3(0, 3.0, 0), 46, 3.0)


func _play() -> void:
	cam.tele = 1.0
	hud.say("CLASSIFICAÇÃO", "%d pratos%s · passam %s" % [total, " por equipe" if eq else "", str(vagas) if vagas != 4 else "os 4 melhores"], Hud.GOLD, 2.4)
	_screen()
	_start_call()


func _start_call() -> void:
	if phase != "play":
		return
	var c: Array = calls[ci] if not final_on else ([4, "D"] if not fossa else [1 + (fin_tiro % 5), "F"])
	if int(c[0]) != station:
		station = int(c[0])
		_place()
		yaw = 0.0
		pitch = 0.14 if not fossa else 0.0
		hud.say(("ESTAÇÃO %d" if not fossa else "POSTO %d") % station, "", Hud.WHITE, 1.4)
		cam.cut(A().position + Vector3(0, 2.2, 0) - _aim_dir() * 4.0, A().position + _aim_dir() * 20.0, 52)
	typ = str(c[1])
	shells = 2 if typ in ["D", "F"] else 1
	for q: Dictionary in clays:
		(q["n"] as Node3D).queue_free()
	clays = []
	broke = 0
	fault = false
	say_miss = ""
	mount = 0.0
	st = "pronto"
	st_t = 0.0
	note("chamada %s na estação %d" % [typ, station])


func _aim_dir() -> Vector3:
	var y := base + yaw
	return Vector3(sin(y) * cos(pitch), sin(pitch), cos(y) * cos(pitch))


func _launch(k: int, d: float) -> void:
	var b := Build.new()
	b.color(Color("#ff7a2a"), 0.6)
	b.lathe(Vector3.ZERO, [[0.0, 0.03], [0.05, 0.028], [0.075, 0.0], [0.08, -0.012], [0.0, -0.012]], 18)
	var n := b.node()
	n.scale = Vector3.ONE * 1.9
	add_child(n)
	var v: Vector3
	var de: Vector3
	if fossa:
		var q := Fossa.prato(station, k, rng)
		de = q[0]
		v = q[1]
	else:
		de = TRAP[k]
		v = (v0[k] as Vector3).rotated(Vector3.UP, rng.randf_range(-0.012, 0.012)) * rng.randf_range(0.985, 1.015)
	clays.append({"n": n, "p": de, "v": v, "d": d, "ok": 0, "k": k})
	n.position = de
	n.visible = false


## Anda com os pratos. Devolve quantos ainda estão no ar (ou por sair).
func _fly(dt: float) -> int:
	var live := 0
	for c: Dictionary in clays:
		if c["ok"] != 0:
			continue
		c["d"] = float(c["d"]) - dt
		if float(c["d"]) > 0.0:
			live += 1
			continue
		var n: Node3D = c["n"]
		if not n.visible:
			n.visible = true
			Sfx.play("vento_passa", 0.5, 1.4)
		c["v"] = (c["v"] as Vector3) + Vector3(0, -9.8 * 0.72, 0) * dt
		c["v"] = (c["v"] as Vector3) * (1.0 - 0.12 * dt)
		c["p"] = (c["p"] as Vector3) + (c["v"] as Vector3) * dt
		n.position = c["p"]
		n.rotation.y += dt * 22.0
		if (c["p"] as Vector3).y < 0.1 and (c["v"] as Vector3).y < 0.0:
			c["ok"] = -1
			n.visible = false
		else:
			live += 1
	return live


func _seen() -> bool:
	for c: Dictionary in clays:
		if float(c["d"]) <= 0.0:
			return true
	return false


func _tick(dt: float) -> void:
	st_t += dt
	recoil = maxf(0.0, recoil - dt * (4.0 - game_plan))
	PropsLutas.ref_step(ump, ump_st, dt, ump.position, Vector3(0, 3, 0))
	if actor >= 0 and actor != me:
		_rival_tick(dt)
		return
	var a := A()
	var k := (2.3 if Ctl.pad else 0.9) if Ctl.human() else 1.0
	k *= 1.0 + 0.24 * game_plan
	yaw = clampf(yaw - Ctl.aim.x * k, -2.4, 2.4)
	pitch = clampf(pitch - Ctl.aim.y * k, -0.05, 1.35)
	a.rotation.y = base + yaw
	var up := Ctl.held("l") or Ctl.held("b") or fossa and st != "pausa"
	mount = move_toward(mount, 1.0 if up else 0.0, dt * (3.6 if up else 3.0))
	_rig(a, guns[me], pitch, mount, recoil)
	match st:
		"pronto":
			if st_t > 0.4 and (Ctl.hit("a") or Ctl.hit("r") or st_t > 12.0):
				if mount > 0.15 and not fossa:
					hud.pop("BAIXE A ARMA PARA CHAMAR", Hud.CORAL, Vector2(hud.W * 0.5, hud.H * 0.62), 0.9)
				else:
					st = "chamou"
					st_t = 0.0
					Sfx.play("bipe", 0.5)
					delay = rng.randf_range(0.25, byd(1.4, 2.2, 3.0))
					if fossa:
						delay = 0.10                   # o microfone solta o prato no chamado
						_launch(rng.randi_range(-1, 1), delay)
					elif typ != "L":
						_launch(0, delay)
					if typ != "H" and not fossa:
						_launch(1, delay)
					slow = byd(0.7, 0.85, 1.0) * (0.8 if fossa else 1.0)
		"chamou", "voa":
			var live := _fly(dt)
			if st == "chamou":
				if _seen():
					st = "voa"
					st_t = 0.0
				elif mount > 0.3 and not fossa:
					_gun_up()
					return
			if st == "voa" and (Ctl.hit("a") or Ctl.hit("r")) and shells > 0 and recoil < 0.5:
				if mount < 0.85:
					hud.pop("SUBA A ARMA", Hud.CORAL, Vector2(hud.W * 0.5, hud.H * 0.62), 0.7)
				else:
					_blast()
			if live == 0 and st != "pronto":
				_end_call()
	var e := a.position + Vector3(0, EYE, 0)
	var f := _aim_dir()
	var r := f.cross(Vector3.UP).normalized()
	cam.to(_clear(e - f * 2.5 + r * 0.8 + Vector3(0, 0.45, 0), e), e + f * 30.0, 54, 14.0)


## Nas estações 1 e 7 o atirador fica colado na casa: a câmera encosta no ombro em vez de entrar na parede.
func _clear(c: Vector3, e: Vector3) -> Vector3:
	for k in (2 if not fossa else 0):
		var hx: float = TRAP[k].x
		var x0 := minf(hx, hx + signf(hx) * 2.7) - 0.9
		var x1 := maxf(hx, hx + signf(hx) * 2.7) + 0.9
		if c.x > x0 and c.x < x1 and c.z > CH - 2.2 and c.z < CH + 2.2:
			var f := _aim_dir()
			var r := f.cross(Vector3.UP).normalized()
			return e - f * 0.6 + r * 0.42 + Vector3(0, 0.22, 0)
	return c


## Arma no ombro antes de o prato aparecer: advertência na primeira vez, prato perdido depois.
func _gun_up() -> void:
	slow = 1.0
	for q: Dictionary in clays:
		(q["n"] as Node3D).queue_free()
	clays = []
	PropsLutas.ref_sign(ump_st, "frente", 1.4)
	if not warned:
		warned = true
		hud.say("ADVERTÊNCIA", "A arma só sobe depois que o prato aparece", Hud.GOLD, 2.2)
		st = "pausa"
		after(2.2, _start_call)
	else:
		fault = true
		hud.say("ARMA ALTA", "Prato perdido", Hud.CORAL, 2.0)
		Sfx.aww(0.5)
		st = "pausa"
		_end_call()


func _blast() -> void:
	shells -= 1
	recoil = 1.0
	cam.shake = 0.35
	Sfx.play("espingarda", 0.8)
	var e := A().position + Vector3(0, EYE, 0)
	var f := _aim_dir()
	var best_c := {}
	var best_a := 9.0
	var best_lead := Vector3.ZERO
	for c: Dictionary in clays:
		if c["ok"] != 0 or float(c["d"]) > 0.0:
			continue
		var to := (c["p"] as Vector3) - e
		var lead := (to + (c["v"] as Vector3) * (to.length() / SHOT_V) * byd(0.6, 1.0, 1.0)).normalized()
		if fossa:
			set_meta("dist", to.length())
		var ang := f.angle_to(lead)
		if ang < best_a:
			best_a = ang
			best_c = c
			best_lead = lead
	if best_c.is_empty():
		return
	# o cone de chumbo abre com a distância, mas o prato longe leva menos bagos
	var cone := byd(3.3, 2.5, 2.0) * (1.0 if not fossa else 0.80 * clampf(1.25 - float(get_meta("dist", 30.0)) / 130.0, 0.6, 1.1))
	if best_a < deg_to_rad(cone) * Sport.ease_k():
		_break(best_c)
		broke += 1
	else:
		# diz para que lado errou, para o jogador aprender a antecipação
		var vd := (best_c["v"] as Vector3).normalized()
		var along := (f - best_lead).dot(vd)
		var upd := (f - best_lead).dot(Vector3.UP)
		say_miss = ("ATRÁS DO PRATO" if along < 0.0 else "À FRENTE DEMAIS") if absf(along) > absf(upd) else ("ALTO" if upd > 0.0 else "BAIXO")
		hud.pop(say_miss, Hud.CORAL, Vector2(hud.W * 0.5, hud.H * 0.62), 0.9)


func _break(c: Dictionary) -> void:
	c["ok"] = 1
	(c["n"] as Node3D).visible = false
	Fx.at(fx, c["p"])
	Sfx.play("prato", 0.8)


func _end_call() -> void:
	slow = 1.0
	st = "pausa"
	st_t = 0.0
	var n := 2 if typ == "D" else 1
	shot_n += n
	if fault:
		broke = 0
	if eq:
		# o par atira logo depois, do posto ao lado
		var b2 := 1 if rng.randf() < _chance(me, false) else 0
		par_ok += b2
		broke += b2
		n = 2
		shot_n += 1
	if broke == n:
		cheer(0.5 if n == 2 else 0.35)
	else:
		PropsLutas.ref_sign(ump_st, "alto_d", 1.2)
	hud.pop((["PERDIDO", "QUEBROU!"] if n == 1 else ["NENHUM", "UM PRATO", "DOIS PRATOS!"])[broke], [Hud.CORAL, Hud.WHITE if n == 2 else Hud.GOLD, Hud.GOLD][broke], Vector2(hud.W * 0.5, hud.H * 0.35), 1.4)
	note("resultado %d de %d" % [broke, n])
	Reage.leve(A(), 0.85 if broke == n and n == 2 else (0.35 if broke == n else (0.0 if broke > 0 else -0.7)))
	if final_on and fossa:
		fpts[me] += broke
		_fossa_final()
		return
	if final_on:
		fpts[me] += broke
		_screen()
		after(1.5, _fin_next)
		return
	pts[me] += broke
	# os rivais fazem a mesma chamada na mesma estação
	for i in people.size():
		if i != me:
			pts[i] += _rival_hits(i, typ)
	_screen()
	ci += 1
	if ci >= calls.size():
		after(1.6, _cut)
	else:
		after(1.5, _start_call)


## Chance de um rival quebrar um prato: a força dele, com as duplas e as estações do meio mais difíceis.
func _chance(i: int, second: bool) -> float:
	# o nível da cabeça decide; a pressão do momento tira de quem não tem frieza
	var mt: Mente = minds[i] if i < minds.size() else Mente.new(people[i])
	var m := lerpf(0.70, 0.98, mt.level) - 0.14 * mt.nerves()
	if fossa:
		return clampf(m - 0.02 + 0.10 * (Atributos.k(people[i], "rapidez", 0.2) - 1.0), 0.3, 0.99)
	# A varredura longa cobre o prato cruzado nas estações centrais,
	# mas demora a inverter a espingarda no segundo prato da dupla.
	var sweep := athlete_plan(i)
	if second:
		m -= 0.07 + 0.055 * sweep
	elif station in [3, 4, 5]:
		m += 0.034 * sweep
	if station in [3, 4, 5]:
		m -= 0.03
	if final_on:
		m -= 0.03
	return m


func _rival_hits(i: int, tp: String) -> int:
	var c := 0
	var lider := 0
	for v: int in (fpts if final_on else pts):
		lider = maxi(lider, v)
	var falta := 1.0 - float(ci) / maxf(1.0, calls.size()) if not final_on else float(alive.size() - 1) / vagas
	(minds[i] as Mente).stress = Mente.pressure(float((fpts if final_on else pts)[i] - lider), falta, final_on)
	for k in (2 if tp == "D" or eq else 1):
		c += 1 if rng.randf() < _chance(i, k == 1) else 0
	return c


# ------------------------------------------------------------------ final

func _cut() -> void:
	var order := _rank(pts)
	alive = order.slice(0, vagas)
	if not me in alive:
		hud.say("FORA DA FINAL", "%dº na classificação com %d pratos" % [order.find(me) + 1, pts[me]], Hud.CORAL, 2.6)
		Sfx.aww(0.6)
		# a final acontece sem o jogador
		_resto_final()
		finish(standings(true), 2.6)
		return
	final_on = true
	if fossa:
		hud.say("FINAL", "%d na linha · sai o pior depois de 5 pratos e a cada 3" % alive.size(), Hud.GOLD, 2.8)
		cheer(0.7)
		fin_round = 1
		fin_tiro = 0
		after(2.8, _start_call)
		return
	hud.say("FINAL", "Duplas na estação 4 · o pior sai a cada rodada", Hud.GOLD, 2.8)
	cheer(0.7)
	fin_round = 0
	after(2.8, _fin_round)


## A final segue sem o jogador.
func _resto_final() -> void:
	while alive.size() > 1:
		for i: int in alive:
			for d in (doubles if not fossa else 3):
				fpts[i] += _rival_hits(i, "D" if not fossa else "F")
		_drop(_worst())


## Fossa: todos atiram o mesmo prato da série; depois de 5 e a cada 3, o pior sai.
func _fossa_final() -> void:
	for i: int in alive:
		if i != me:
			fpts[i] += _rival_hits(i, "F")
	fin_tiro += 1
	_screen()
	var corte := fin_tiro >= 5 and (fin_tiro - 5) % 3 == 0
	if not corte:
		after(1.1, _start_call)
		return
	var w := _worst()
	_drop(w)
	_screen()
	fin_round += 1
	var lugar := alive.size() + 1
	if w == me:
		hud.say("ELIMINADO", "%dº lugar" % lugar, Hud.CORAL, 2.4)
		Sfx.aww(0.6)
		_resto_final()
		finish(standings(true), 2.4)
	elif alive.size() <= 1:
		cheer(1.0)
		finish(standings(true), 1.6)
	else:
		_place()
		hud.say("%s ELIMINADO" % str(people[w].get("time", people[w]["sobrenome"])).to_upper(), "%dº lugar · restam %d" % [lugar, alive.size()], Hud.WHITE, 1.8)
		after(1.9, _start_call)


func _rank(v: Array) -> Array:
	var o: Array = []
	for i in people.size():
		o.append(i)
	o.sort_custom(func(a: int, b: int) -> bool:
		if v[a] != v[b]:
			return v[a] > v[b]
		return power(a) > power(b) if a != me and b != me else a == me)
	return o


func _worst() -> int:
	var w: int = alive[0]
	for i: int in alive:
		if fpts[i] < fpts[w] or (fpts[i] == fpts[w] and pts[i] < pts[w]) or (fpts[i] == fpts[w] and pts[i] == pts[w] and i != me and (w == me or power(i) < power(w))):
			w = i
	return w


func _drop(i: int) -> void:
	alive.erase(i)
	out.append(i)


func _fin_round() -> void:
	fin_round += 1
	fin_seq = []
	var ord := alive.duplicate()
	ord.sort_custom(func(a: int, b: int) -> bool: return fpts[a] + pts[a] * 0.01 < fpts[b] + pts[b] * 0.01)
	for d in doubles:
		for i: int in ord:
			fin_seq.append(i)
	fin_k = -1
	_fin_next()


func _fin_next() -> void:
	if phase != "play":
		return
	fin_k += 1
	if fin_k >= fin_seq.size():
		var w := _worst()
		_drop(w)
		_screen()
		if w == me:
			hud.say("ELIMINADO", "%dº lugar" % (alive.size() + 1), Hud.CORAL, 2.4)
			Sfx.aww(0.6)
			_resto_final()
			finish(standings(true), 2.4)
		elif alive.size() <= 1:
			cheer(1.0)
			finish(standings(true), 1.6)
		else:
			hud.say("%s ELIMINADO" % str(people[w]["sobrenome"]).to_upper(), "%dº lugar · restam %d" % [alive.size() + 1, alive.size()], Hud.WHITE, 2.2)
			after(2.3, _fin_round)
		return
	actor = int(fin_seq[fin_k])
	station = 0        # força recolocar
	if actor == me:
		_start_call()
	else:
		station = 4
		_place()
		_rival_begin(actor)


## Um rival atira a dupla em cena, com a mesma arma baixa, o mesmo atraso e a chance dele por prato.
func _rival_begin(i: int) -> void:
	for q: Dictionary in clays:
		(q["n"] as Node3D).queue_free()
	clays = []
	st = "rival"
	st_t = 0.0
	var d := rng.randf_range(0.5, 1.4)
	_launch(0, d)
	_launch(1, d)
	Sfx.play("bipe", 0.4)
	rv = {"i": i, "yaw": -0.5, "pitch": 0.25, "mount": 0.0, "rec": 0.0, "k": 0, "next": d + rng.randf_range(0.80, 1.0), "hits": 0, "end": -1.0}
	note("rival atira")


func _rival_tick(dt: float) -> void:
	var i := int(rv["i"])
	var a := ath[i]
	var live := _fly(dt)
	rv["rec"] = maxf(0.0, float(rv["rec"]) - dt * 4.0)
	var e := a.position + Vector3(0, EYE, 0)
	var k := int(rv["k"])
	if _seen():
		rv["mount"] = move_toward(float(rv["mount"]), 1.0, dt * 3.6)
	if k < clays.size():
		var c: Dictionary = clays[k]
		if float(c["d"]) <= 0.0 and c["ok"] == 0:
			var to := (c["p"] as Vector3) - e
			to += (c["v"] as Vector3) * (to.length() / SHOT_V)
			var ty := wrapf(atan2(to.x, to.z) - base, -PI, PI)
			var tp := atan2(to.y, Vector2(to.x, to.z).length())
			rv["yaw"] = lerpf(float(rv["yaw"]), ty, 1.0 - exp(-dt * 9.0))
			rv["pitch"] = lerpf(float(rv["pitch"]), tp, 1.0 - exp(-dt * 9.0))
		if st_t >= float(rv["next"]) and float(rv["mount"]) > 0.9:
			rv["rec"] = 1.0
			Sfx.play("espingarda", 0.6)
			if c["ok"] == 0 and rng.randf() < _chance(i, k == 1):
				_break(c)
				rv["hits"] = int(rv["hits"]) + 1
			rv["k"] = k + 1
			rv["next"] = st_t + rng.randf_range(0.6, 0.8)
	a.rotation.y = base + float(rv["yaw"])
	_rig(a, guns[i], float(rv["pitch"]), float(rv["mount"]), float(rv["rec"]))
	if live == 0 and float(rv["end"]) < 0.0:
		rv["end"] = st_t + 0.9
		Reage.leve(a, [-0.7, 0.0, 0.85][int(rv["hits"])])
		fpts[i] += int(rv["hits"])
		hud.pop("%s: %s" % [people[i]["pais"], ["NENHUM", "UM PRATO", "DOIS PRATOS"][int(rv["hits"])]], Hud.WHITE, Vector2(hud.W * 0.5, hud.H * 0.35), 1.3)
		if int(rv["hits"]) < 2:
			PropsLutas.ref_sign(ump_st, "alto_d", 1.0)
		_screen()
	if float(rv["end"]) > 0.0 and st_t > float(rv["end"]):
		rv["mount"] = 0.0
		_rig(a, guns[i], 0.3, 0.0, 0.0)
		actor = -1
		_fin_next()
		return
	var p := _station(4)
	cam.to(p + Vector3(2.6, 2.0, 4.0), Vector3(-1.0, 5.0, 0.0), 58, 4.0)


func standings(fim := false) -> Array:
	var rows: Array = []
	if final_on or not out.is_empty():
		var o := alive.duplicate()
		o.sort_custom(func(a: int, b: int) -> bool: return fpts[a] + pts[a] * 0.01 > fpts[b] + pts[b] * 0.01)
		for k in range(out.size() - 1, -1, -1):
			o.append(out[k])
		for i: int in _rank(pts):
			if not i in o:
				o.append(i)
		for k in o.size():
			var i: int = o[k]
			var inf: bool = i in alive or i in out
			rows.append({"p": people[i], "valor": 100 - k, "txt": ("%d" % fpts[i] if i in alive or fim else "(%d)" % fpts[i]) if inf else "%d/%d" % [pts[i], total], "i": i})
		return rows
	for i: int in _rank(pts):
		rows.append({"p": people[i], "valor": pts[i], "txt": str(pts[i]), "i": i})
	return rows


func _screen() -> void:
	if tela.is_empty():
		return
	var rows := standings()
	Props.board_text(tela, "fase", "FINAL · RODADA %d" % maxi(fin_round, 1) if final_on else "CLASSIFICAÇÃO", Vector2(0, 0.22), 0.10, Color.WHITE)
	for k in rows.size():
		var r: Dictionary = rows[k]
		var x := -0.25 if k < 3 else 0.25
		var y := 0.06 - (k % 3) * 0.16
		var col := Hud.GOLD if int(r["i"]) == me else Color.WHITE
		Props.board_text(tela, "n%d" % k, "%d %s" % [k + 1, r["p"]["pais"]], Vector2(x - 0.08, y), 0.12, col)
		Props.board_text(tela, "s%d" % k, str(r["txt"]), Vector2(x + 0.14, y), 0.12, col)


func _hud(h: Hud) -> void:
	if phase == "fim":
		h.board(str(ev["prova"]), results)
	if phase != "play":
		return
	h.board("FINAL" if final_on else "CLASSIFICAÇÃO", standings())
	if final_on:
		h.clock("R%d" % maxi(fin_round, 1), "FINAL · %d NA DISPUTA" % alive.size())
	else:
		h.clock("%d/%d" % [mini(shot_n + (2 if typ == "D" or eq else 1), total), total], "PRATO")
	if fossa:
		_hud_fossa(h)
		return
	# mapa do campo: casas, estações e onde está o atirador
	var mc := Vector2(h.W - 150, 250)
	h.slab(Rect2(mc.x - 110, mc.y - 62, 220, 150), Color(Hud.NAVY, 0.88), 12)
	var sc := 4.6
	h.draw_rect(Rect2(mc + Vector2(-19.6, CH) * sc + Vector2(-9, -6), Vector2(9, 12)), Hud.CORAL)
	h.draw_rect(Rect2(mc + Vector2(19.6, CH) * sc + Vector2(0, -4), Vector2(9, 8)), Hud.TEAL)
	h.draw_line(mc + Vector2(-19, CH) * sc, mc + Vector2(8, -6) * sc, Color(Hud.CORAL, 0.6), 2, true)
	h.draw_line(mc + Vector2(19, CH) * sc, mc + Vector2(-8, -6) * sc, Color(Hud.TEAL, 0.6), 2, true)
	for i in range(1, 9):
		var p := _station(i)
		var on := i == station
		h.draw_circle(mc + Vector2(p.x, p.z) * sc, 9 if on else 5, Hud.GOLD if on else Color(1, 1, 1, 0.5), true, -1, true)
	if actor >= 0 and actor != me:
		h.hint("Vez de %s" % people[actor]["sobrenome"], h.H - 50, 24)
		return
	if st in ["pronto", "chamou", "voa"]:
		h.text(Vector2(h.W * 0.5, 150), "ESTAÇÃO %d  ·  %s" % [station, NAMES[typ]], 26, Hud.WHITE, "destaque", 0, 6)
	var c := h.size * 0.5
	var up := mount > 0.85
	h.draw_arc(c, 34, 0, TAU, 40, Color.WHITE if up else Color(1, 1, 1, 0.45), 3, true)
	h.draw_circle(c, 4, Hud.CORAL if up else Color(1, 1, 1, 0.5), true, -1, true)
	if not up and st in ["chamou", "voa", "pronto"]:
		h.text(c + Vector2(0, 58), "arma baixa", 20, Hud.GOLD, "texto_forte", 0, 4)
	for i in (2 if typ == "D" else 1):
		h.draw_circle(Vector2(h.W - 90 - i * 40, 380), 13, Hud.GOLD if i < shells else Color(1, 1, 1, 0.2), true, -1, true)
	match st:
		"pronto":
			h.hint("{mouse} escolhe onde esperar o prato  ·  {a} chama (arma baixa)", h.H - 50, 24)
		"chamou":
			h.hint("O prato sai a qualquer momento: não suba a arma antes", h.H - 50, 24)
		"voa":
			h.hint("Segure {l} para subir a arma  ·  {mouse} mira à frente do prato  ·  {a} atira (um cartucho por prato)", h.H - 50, 22)


func _hud_fossa(h: Hud) -> void:
	for i in range(1, 6):
		h.draw_circle(Vector2(h.W - 230 + i * 34, 250), 11 if i == station else 7, Hud.GOLD if i == station else Color(1, 1, 1, 0.5), true, -1, true)
	h.text(Vector2(h.W - 128, 284), "POSTO %d" % station, 20, Hud.WHITE, "texto_forte", 0, 5)
	if eq:
		h.text(Vector2(h.W - 128, 316), "SEU PAR QUEBROU %d" % par_ok, 18, Hud.TEAL, "texto_forte", 0, 5)
	var c := h.size * 0.5
	h.draw_arc(c, 26, 0, TAU, 40, Color.WHITE, 3, true)
	h.draw_circle(c, 4, Hud.CORAL, true, -1, true)
	for i in 2:
		h.draw_circle(Vector2(h.W - 148 + i * 40, 356), 13, Hud.GOLD if i < shells else Color(1, 1, 1, 0.2), true, -1, true)
	match st:
		"pronto":
			h.hint("{mouse} aponta para a marca do fosso  ·  {a} chama: o prato sai na hora", h.H - 50, 24)
		"chamou", "voa":
			h.hint("Siga o prato, passe um pouco à frente e {a} atira  ·  dois cartuchos", h.H - 50, 24)


func _bot(_dt: float) -> void:
	Ctl.bot_btn = {}
	Ctl.bot_aim = Vector2.ZERO
	if actor >= 0 and actor != me:
		return
	var e0 := A().position + Vector3(0, EYE, 0)
	if st == "pronto":
		# ponto de espera: a um terço do caminho entre a casa e o cruzamento
		if fossa:
			Ctl.bot_aim = Vector2(clampf(yaw, -0.06, 0.06), clampf(pitch + 0.02, -0.06, 0.06))
			Ctl.bot_btn["a"] = st_t > 0.9 and int(t * 10) % 3 == 0
			return
		var k := 1 if typ == "L" else 0
		var hp: Vector3 = (TRAP[k] as Vector3).lerp(Vector3(0, 4.57, 0), 0.45) - e0
		var ey := wrapf(atan2(hp.x, hp.z) - base - yaw, -PI, PI)
		var ep := atan2(hp.y, Vector2(hp.x, hp.z).length()) - pitch
		Ctl.bot_aim = Vector2(-clampf(ey, -0.06, 0.06), -clampf(ep, -0.06, 0.06))
		Ctl.bot_btn["a"] = st_t > 0.9 and absf(ey) < 0.1
		return
	if st != "voa":
		bot_see = 0.0
		return
	# reage com atraso, erra um pouco a antecipação de cada prato e não gira mais depressa que uma pessoa
	bot_see += _dt
	if bot_see < 0.22:
		return
	Ctl.bot_btn["l"] = true
	for c: Dictionary in clays:
		if c["ok"] == 0 and float(c["d"]) <= 0.0:
			if not c.has("bot"):
				if fossa:
					bot_see = minf(bot_see, 0.23)
				c["bot"] = [rng.randf_range(0.35, 1.6), Vector2(rng.randfn(0, 0.017), rng.randfn(0, 0.017))]
			var to: Vector3 = (c["p"] as Vector3) - e0
			to += (c["v"] as Vector3) * (to.length() / SHOT_V * float(c["bot"][0]) + 0.05)
			var y := wrapf(atan2(to.x, to.z) - base - yaw, -PI, PI)
			var pi2 := atan2(to.y, Vector2(to.x, to.z).length()) - pitch
			var e := Vector2(y, pi2) + (c["bot"][1] as Vector2)
			Ctl.bot_aim = Vector2(-clampf(e.x * 0.5, -0.04, 0.04), -clampf(e.y * 0.5, -0.04, 0.04))
			Ctl.bot_btn["a"] = mount > 0.9 and e.length() < 0.03 and int(t * 60) % 7 == 0
			return
