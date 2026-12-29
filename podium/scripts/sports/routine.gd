class_name Routine
extends Sport
## Ginástica artística por aparelho, rítmica e nado artístico.
## O jogador monta a série (um elemento por grupo: mais valor, mais risco), executa cada elemento com a técnica do
## aparelho e recebe nota D + nota E (e a nota de arte na rítmica). A lógica fica em GymPerf e é a mesma para o jogador, o
## robô de teste e os rivais; aqui ficam a cena, a animação de cada desfecho, a câmera e os painéis. Os aparelhos de
## GymPerf.PROPRIOS trazem lógica, cenário, desenho e painel no próprio arquivo (scripts/sports/gym_*.gd).

const Bn := preload("res://scripts/athlete/bones.gd")
const G := 9.8
const POD := 0.9                   # altura do pódio dos aparelhos sobre o piso do ginásio
const MAT_H := 0.2                 # colchão de base
const FLOOR_Y := 0.108             # tablado do solo
const BEAM_Y := 1.25
const ENTRADA_NADO := 7.0       # saudação, salto e travessia até a formação
const PC := Vector3(0, 0, -3.5)    # centro das formações do nado
const TUCK := {"hip": Vector3.ZERO, "rot": Vector3.ZERO, "roll": 0.0, "spine": Vector3(50, 0, 0), "head": Vector3(26, 0, 0), "al": Vector3(62, 8, 0), "ar": Vector3(62, 8, 0), "el": 58.0, "er": 58.0, "tl": Vector3(126, 5, 0), "tr": Vector3(126, 5, 0), "kl": 132.0, "kr": 132.0, "alk": 50.0, "ark": 50.0}
const PIKE := {"hip": Vector3.ZERO, "rot": Vector3.ZERO, "roll": 0.0, "spine": Vector3(38, 0, 0), "head": Vector3(-10, 0, 0), "al": Vector3(105, 24, 0), "ar": Vector3(105, 24, 0), "el": 4.0, "er": 4.0, "tl": Vector3(112, 4, 0), "tr": Vector3(112, 4, 0), "kl": 0.0, "kr": 0.0, "alk": 55.0, "ark": 55.0}
const STRAD := {"hip": Vector3.ZERO, "rot": Vector3.ZERO, "roll": 0.0, "spine": Vector3(38, 0, 0), "head": Vector3(-10, 0, 0), "al": Vector3(105, 24, 0), "ar": Vector3(105, 24, 0), "el": 4.0, "er": 4.0, "tl": Vector3(95, 42, 0), "tr": Vector3(95, 42, 0), "kl": 0.0, "kr": 0.0, "alk": 55.0, "ark": 55.0}
const TIGHT := {"hip": Vector3.ZERO, "rot": Vector3.ZERO, "roll": 0.0, "spine": Vector3(-4, 0, 0), "head": Vector3(4, 0, 0), "al": Vector3(60, -10, 0), "ar": Vector3(60, -10, 0), "el": 115.0, "er": 115.0, "tl": Vector3(-6, 0, 0), "tr": Vector3(-6, 0, 0), "kl": 0.0, "kr": 0.0, "alk": 55.0, "ark": 55.0}
const ARCH := {"hip": Vector3.ZERO, "rot": Vector3.ZERO, "roll": 0.0, "spine": Vector3(-26, 0, 0), "head": Vector3(-20, 0, 0), "al": Vector3(176, 3, 0), "ar": Vector3(176, 3, 0), "el": 1.0, "er": 1.0, "tl": Vector3(-18, 2, 0), "tr": Vector3(-18, 2, 0), "kl": 20.0, "kr": 20.0, "alk": 55.0, "ark": 55.0}


## Uma apresentação em cena: o atleta, a lógica e o que só interessa ao desenho.
class View:
	var a: Athlete
	var p: GymPerf
	var d := {}
	var rib: Rib
	var seat := Transform3D.IDENTITY


## Fita da rítmica: corrente de pontos presa ao estilete.
class Rib:
	var pts: Array[Vector3] = []
	var prev: Array[Vector3] = []
	var mesh: ImmediateMesh
	var stick: Node3D
	var free := false
	var p0 := Vector3.ZERO
	var p1 := Vector3.ZERO
	var apex := 2.0
	var rph := 0.0
	var seg := 0.13


static var nua := false            # só o aparelho, sem ginásio: fotos de conferência (tools/gym_shot.gd)

var kind := "solo"
var mode := "monta"                # monta, serie, nota
var mt := 0.0
var picks: Array = []
var sel := 0
var wk := 1.0
var me_v: View
var rv_v: View
var rv := -1
var rivals: Dictionary = {}        # índice -> {D, E, pen, tot}
var my_panel: Array = []
var my_tot := 0.0
var my_art := 0.0
var low: Node3D
var board: Dictionary = {}
var faces: Array = []
var bars: Array = []
var body_L := 1.2
var fx: GPUParticles3D
var fxs: Array = []
var water: AguaPiscina
var team: Array[Athlete] = []
var seats: Array = []
var spot_me := Vector3.ZERO
var bot_skill := 0.75
var bot_p: GymPerf
var rh_view: Rhythm
var last_ded := ""
var last_ded_v := 0.0
var last_ded_t := 9.0
var mod: Script = null             # aparelho com arquivo próprio
var pecas: Array = []              # peças que se mexem (cabos das argolas...)
var curta := false                 # série do individual geral
var rigor: Array = []              # mão de cada juiz de execução nesta competição, igual para todos


func _casting() -> Array:
	kind = str(ev["p"]["tipo"])
	curta = bool(ev["p"].get("curta", false))
	var out: Array = []
	if kind == "nado":
		out.append([people[me], str(ev["kit"])])
		for m: Dictionary in Roster.mates(people[me], 7, "ginasta"):
			out.append([m, str(ev["kit"])])
	else:
		for q: Dictionary in people:
			out.append([q, str(ev["kit"])])
	return out


func A(i := -1) -> Athlete:
	if kind == "nado":
		return ath[0]
	return ath[me if i < 0 else i]


func athlete_of(i: int) -> Athlete:
	if kind == "nado":
		return ath[0] if i == me else null
	return super.athlete_of(i)


func _setup() -> void:
	hype_base = 0.16
	intro_len = 5.0
	wk = byd(1.2, 1.0, 0.86) * Sport.ease_k() * float(ev["p"].get("folga", 1.0))
	GymPerf.masc = str(ev["sexo"]) == "m"
	if GymPerf.PROPRIOS.has(kind):
		mod = load("res://scripts/sports/%s.gd" % GymPerf.PROPRIOS[kind])
	for n in GymPerf.slots(kind).size():
		picks.append(clampi(int(ev["p"].get("plano", 1)), 0, 2))
	sel = _abertos()[0]
	var mao := RandomNumberGenerator.new()
	mao.seed = hash("%s|%d" % [ev["id"], int(rng.seed)])
	# no individual geral, o cansaço e o aquecimento mexem com a mão do robô como mexem com as janelas do jogador
	bot_skill = 0.79 + 0.11 * mao.randf() + 0.5 * (float(ev["p"].get("folga", 1.0)) - 1.0)
	for j in GymPerf.juizes(kind):
		rigor.append(rng.randfn(0.0, 0.07))
	if kind == "nado":
		team.assign(ath)
		_pool()
	else:
		_gym()
	# os rivais apresentam a série deles pela mesma lógica; o mais forte aparece em cena antes do jogador
	var best := -1.0
	for i in people.size():
		if i != me and power(i) > best:
			best = power(i)
			rv = i
	for i in people.size():
		if i == me:
			continue
		var q := rival(i)
		if i == rv and kind != "nado":
			rv_v = _view(ath[i], q)
		else:
			q.run_ai()
			rivals[i] = _row(q)
	me_v = _view(A(), null)
	_rest()
	_board()


## Série de people[i], pronta para começar. plano 0 a 2 força a dificuldade; -1 deixa o atleta escolher.
func rival(i: int, plano := -1) -> GymPerf:
	var sk := clampf(0.42 + 0.5 * power(i) + rng.randfn(0.0, 0.04), 0.3, 0.96)
	var lista: Array = []
	if plano >= 0:
		for n in GymPerf.slots(kind).size():
			lista.append(plano)
	else:
		var risco := float(decide(i, {"placar": float(ev["p"].get("placar", 0.0)), "resta": float(ev["p"].get("resta", 1.0))})["risco"])
		lista = GymPerf.ai_picks(kind, sk, rng, risco)
	var q := GymPerf.make(kind, lista, rng.randi(), 1.0, sk, curta)
	q.amplitude = athlete_plan(i)
	q.dm = _dominio(i, sk)
	return q


## Grupos de elementos que entram na série (todos, ou os da série curta).
func _abertos() -> Array:
	return GymPerf.SHORT[kind] if curta else range(GymPerf.slots(kind).size())


## Domínio de cada atributo da modalidade, na escala de execução de GymPerf, em volta da habilidade sk.
func _dominio(i: int, sk: float) -> Dictionary:
	var out := {}
	var base := power(i)
	for k: String in (people[i].get("atr", {}) as Dictionary):
		out[k] = clampf(sk + 0.5 * (dom(i, k) - base), 0.2, 1.0)
	return out


func _view(a: Athlete, q: GymPerf) -> View:
	var v := View.new()
	v.a = a
	v.p = q
	if kind == "fita":
		v.rib = _ribbon_make()
	return v


func _row(q: GymPerf) -> Dictionary:
	var pn := q.panel(rigor)
	var ee := GymPerf.panel_avg(pn)
	var ar := snappedf(q.a_score(), 0.05) if GymPerf.RITMICA.has(kind) else 0.0
	return {"D": q.d_score(), "E": ee, "A": ar, "pen": q.pen, "tot": maxf(0.0, q.d_score() + ee + ar - q.pen), "panel": pn, "falls": q.falls}


# ------------------------------------------------------------------ cenário

func _gym() -> void:
	var ritmica: bool = GymPerf.RITMICA.has(kind)
	var seat := {"solo": ["#ff5a4f", "#7a4bd8"], "trave": ["#17c3b2", "#2457c8"], "barra": ["#2457c8", "#ffb52e"], "paralelas": ["#7a4bd8", "#17c3b2"], "argolas": ["#17c3b2", "#7a4bd8"], "cavalo": ["#ffb52e", "#2457c8"], "simetricas": ["#ff5a4f", "#2457c8"]}.get(kind, ["#e85aa0", "#7a4bd8"]) as Array
	var HW := 24.0
	var HD := 14.0
	low = Node3D.new()
	low.position.y = -POD
	add_child(low)
	if nua:
		_so_aparelho()
		return
	Stage.arena(low, HW, HD, 15, {"height": 15.0, "seat": Color(str(seat[0])), "seat2": Color(str(seat[1]))})
	Stage.sky(self, "interno", 30)
	Stage.ground(low, "lona", Vector2(HW * 2, HD * 2), Vector3.ZERO, {"col": Color("#3b3f8f"), "col2": Color("#363a86")})
	faces = Props.arena_kit(low, HW, HD, {"height": 15.0})
	var skirt := Color("#1c2a5a")
	var b := Build.new()             # sobre o pódio (y = 0)
	var lb := Build.new()            # no piso do ginásio
	var chw := 7.0                   # meio pódio central
	var chd := 7.0
	var wag := not GymPerf.masc
	match kind:
		"solo", "fita", "arco", "bola", "macas":
			var c := Color("#4aa3e8") if kind == "solo" else Color("#e9b8dc")
			PropsLutas.platform(low, chw, chd, POD, {"col": skirt, "steps": [[Vector3(-4.0, 0, chd), 0.0, 2.0], [Vector3(-chw, 0, 3.5), -90.0, 2.0]]})
			_floor_carpet(self, Vector3.ZERO, c, 6.0 if kind == "solo" else 6.5)
		"trave":
			chw = 3.4
			chd = 7.6
			PropsLutas.platform(low, chw, chd, POD, {"col": skirt, "steps": [[Vector3(-chw, 0, -4.5), -90.0, 1.8]]})
			PropsGinastica.mat(b, Vector3(0, 0, 0.6), 4.2, 13.0, MAT_H)
			PropsGinastica.mat(b, Vector3(0, MAT_H, 4.6), 2.6, 3.6, 0.1, Color("#2a6ad0"))
			PropsGinastica.beam(b, Props.xf(Vector3.ZERO), BEAM_Y)
			PropsGinastica.springboard(b, Props.xf(Vector3(0, MAT_H, -3.3), 180.0))
			PropsCampo.chalk(b, Props.xf(Vector3(-2.6, 0, -6.4)))
		"barra", "paralelas":
			chw = 3.6
			chd = 7.6
			PropsLutas.platform(low, chw, chd, POD, {"col": skirt, "steps": [[Vector3(-chw, 0, 4.5), -90.0, 1.8]]})
			PropsGinastica.mat(b, Vector3(0, 0, -0.4), 4.4, 13.0, MAT_H)
			PropsGinastica.mat(b, Vector3(0, MAT_H, -3.0), 2.8, 3.8, 0.1, Color("#2a6ad0"))
			PropsGinastica.landing_lines(b, Vector3(0, 0, -3.0), 1.4, 3.4, MAT_H + 0.102)
			if kind == "barra":
				bars = PropsGinastica.high_bar(b, Props.xf(Vector3.ZERO))
			else:
				bars = PropsGinastica.uneven(b, Props.xf(Vector3.ZERO))
				PropsGinastica.springboard(b, Props.xf(Vector3(0, MAT_H, 3.0), 0.0))
			PropsCampo.chalk(b, Props.xf(Vector3(-2.8, 0, 6.2)))
			PropsCampo.chalk(b, Props.xf(Vector3(2.9, 0, 6.2)))
		_:
			chw = 3.6
			chd = 7.6
			PropsLutas.platform(low, chw, chd, POD, {"col": skirt, "steps": [[Vector3(-chw, 0, 4.5), -90.0, 1.8]]})
			mod.call("cenario", self, b)
			PropsCampo.chalk(b, Props.xf(Vector3(-2.8, 0, 6.2)))
	add_child(b.node())
	# técnico ao lado do aparelho e gente de apoio em pé
	var coach := Vector3(-chw + 0.7, 0, 2.4) if kind != "solo" and not ritmica else Vector3(-chw - 1.0, -POD, 5.2)
	Props.people(self, [Props.facing(coach, Vector3(0, coach.y, 0))], false, 41)
	# bancas de juízes no piso, do lado de lá das câmeras
	var zj := -(chd + 2.3)
	PropsGinastica.judges(low, Props.xf(Vector3(-3.0, 0, zj)), 5.2, "PAINEL E · EXECUÇÃO")
	PropsGinastica.judges(low, Props.xf(Vector3(3.4, 0, zj)), 2.7, "PAINEL D")
	PropsGinastica.judges(low, Props.xf(Vector3(-chw - 2.4, 0, -3.5), 90.0), 2.6, "ÁRBITRO DE LINHA" if kind == "solo" or ritmica else "CRONOMETRISTA", 1)
	board = Props.scoreboard(low, Props.xf(Vector3(chw + 1.2, 0, zj - 0.9), -16.0), 4.0, 2.3, 2.0, str(ev["prova"]).to_upper())
	# área de espera das ginastas e entrada
	seats = PropsGinastica.wait_area(lb, Props.xf(Vector3(-chw - 2.6, 0, 2.6), 90.0), 7)
	spot_me = Vector3(-chw - 1.9, -POD, 6.0)
	Props.rope_posts(lb, [Vector3(-chw - 4.4, 0, 7.6), Vector3(-chw - 4.4, 0, 9.6), Vector3(-chw - 4.4, 0, 11.6)])
	Props.rope_posts(lb, [Vector3(-chw - 2.6, 0, 7.6), Vector3(-chw - 2.6, 0, 9.6), Vector3(-chw - 2.6, 0, 11.6)])
	var ph: Array = Props.photo_row(lb, Vector3(chw + 1.0, 0, -5.5), Vector3(chw + 1.0, 0, 1.5), 5, Vector3.ZERO)
	ph.append_array(Props.photo_row(lb, Vector3(-1.5, 0, chd + 1.4), Vector3(4.5, 0, chd + 1.4), 5, Vector3.ZERO))
	Props.people(low, ph, true, 12)
	Props.camera_crew(low, Props.facing(Vector3(HW - 4.0, 0, HD - 2.5), Vector3.ZERO), 1.4)
	low.add_child(lb.node())
	# os outros aparelhos do ginásio, cada um no seu pódio
	if ritmica:
		PropsGinastica.curtain(low, Props.xf(Vector3(0, 0, -(HD - 1.0))), 16.0, 5.0)
		var rb := Build.new()
		PropsGinastica.rhythmic_rack(rb, Props.xf(Vector3(-6.2, 0.1, -6.6), 0.0))
		PropsGinastica.rhythmic_rack(rb, Props.xf(Vector3(-6.6, 0.1, 4.6), 90.0))
		add_child(rb.node())
	else:
		_others(wag, chw, skirt)
	fx = Fx.burst(self, "magnesio", 30)


func _so_aparelho() -> void:
	Stage.sky(self, "interno", 30)
	var b := Build.new()
	match kind:
		"solo", "fita", "arco", "bola", "macas":
			_floor_carpet(self, Vector3.ZERO, Color("#4aa3e8"), 6.0)
		"trave":
			PropsGinastica.mat(b, Vector3(0, 0, 0.6), 4.2, 13.0, MAT_H)
			PropsGinastica.beam(b, Props.xf(Vector3.ZERO), BEAM_Y)
		"barra":
			PropsGinastica.mat(b, Vector3(0, 0, -0.4), 4.4, 13.0, MAT_H)
			bars = PropsGinastica.high_bar(b, Props.xf(Vector3.ZERO))
		"paralelas":
			PropsGinastica.mat(b, Vector3(0, 0, -0.4), 4.4, 13.0, MAT_H)
			bars = PropsGinastica.uneven(b, Props.xf(Vector3.ZERO))
		_:
			mod.call("cenario", self, b)
	add_child(b.node())
	seats = PropsGinastica.wait_area(Build.new(), Transform3D.IDENTITY, 7)
	fx = Fx.burst(self, "magnesio", 30)


func _floor_carpet(parent: Node3D, c: Vector3, col: Color, half_line: float) -> void:
	var b := Build.new()
	b.color(col.darkened(0.25), 0.9)
	b.box(c + Vector3(0, 0.04, 0), Vector3(14, 0.08, 14))
	parent.add_child(b.node())
	Stage.ground(parent, "lona", Vector2(13.9, 13.9), c + Vector3(0, 0.102, 0), {"col": col, "col2": col.darkened(0.05)})
	var l := Stage.lines(parent, [["r", -half_line, -half_line, half_line, half_line]], 0.05, Color.WHITE, 0.108)
	l.position += c


## Aparelhos que não estão em disputa, montados em volta (ginástica feminina ou masculina).
func _others(wag: bool, chw: float, skirt: Color) -> void:
	var o := {"col": skirt, "txt": ""}
	if kind == "solo":
		var t1 := PropsGinastica.podium(self, Vector3(-15.5, 0, 0), 4.2, 9.0, POD, o)
		var b1 := Build.new()
		PropsGinastica.mat(b1, Vector3(0, 0, -4.2), 4.2, 8.0, MAT_H)
		PropsGinastica.uneven(b1, Props.xf(Vector3(0, 0, -4.8)))
		PropsGinastica.mat(b1, Vector3(0, 0, 4.4), 4.0, 8.4, MAT_H)
		PropsGinastica.beam(b1, Props.xf(Vector3(0, 0, 4.4)), BEAM_Y)
		PropsCampo.chalk(b1, Props.xf(Vector3(3.2, 0, 0)))
		t1.add_child(b1.node())
		var t2 := PropsGinastica.podium(self, Vector3(16.5, 0, 0), 3.0, 12.4, POD, o)
		var b2 := Build.new()
		PropsGinastica.vault(b2, Props.xf(Vector3(0, 0, -4.6)), 14.0)
		t2.add_child(b2.node())
		return
	# solo ao fundo (lado esquerdo), o resto à direita
	var tf := PropsGinastica.podium(self, Vector3(-15.0, 0, 0), 7.0, 7.0, POD, o)
	_floor_carpet(tf, Vector3.ZERO, Color("#4aa3e8"), 6.0)
	var ta := PropsGinastica.podium(self, Vector3(chw + 6.0, 0, 0), 3.8, 9.2, POD, o)
	var ba := Build.new()
	if wag:
		PropsGinastica.mat(ba, Vector3.ZERO, 4.2, 12.0, MAT_H)
		if kind == "trave":
			PropsGinastica.uneven(ba, Props.xf(Vector3(0, 0, -0.6)))
		else:
			PropsGinastica.beam(ba, Props.xf(Vector3.ZERO), BEAM_Y)
	else:
		if kind != "cavalo":
			PropsGinastica.pommel(ba, Props.xf(Vector3(0, 0, -6.4)))
		if kind != "argolas":
			PropsGinastica.rings(ba, Props.xf(Vector3(0, 0, -1.0)))
		if kind != "simetricas":
			PropsGinastica.pbars(ba, Props.xf(Vector3(0, 0, 5.6)))
	PropsCampo.chalk(ba, Props.xf(Vector3(-3.0, 0, 3.0)))
	ta.add_child(ba.node())
	var tv := PropsGinastica.podium(self, Vector3(chw + 14.2, 0, 0), 2.6, 12.4, POD, o)
	var bv := Build.new()
	PropsGinastica.vault(bv, Props.xf(Vector3(0, 0, -4.6)), 14.0, 1.25 if wag else 1.35)
	tv.add_child(bv.node())


func _pool() -> void:
	water = Venues.pool(self, 30.0, 22.0, 3.0, {"rows": 12, "agua": {"causticas": 0.5, "mexida": 0.4}})
	water.sozinha = false
	for i in team.size():
		fxs.append(Fx.burst(self, "agua", 26))
	faces = Props.arena_kit(self, 24.0, 19.0, {"height": 20.0, "tower": false})
	var b := Build.new()
	# entrada das nadadoras: passarela baixa na borda do fundo, com tapete e cordões
	b.color(Color("#30364f"), 0.8)
	b.box(Vector3(0, 0.09, -12.3), Vector3(11.0, 0.18, 1.7))
	b.color(Color("#17c3b2"), 0.9)
	b.box(Vector3(0, 0.185, -12.3), Vector3(10.6, 0.012, 1.3))
	b.color(Props.GOLD, 0.6)
	b.box(Vector3(0, 0.19, -11.5), Vector3(11.0, 0.012, 0.06))
	Props.rope_posts(b, [Vector3(-6.2, 0, -13.4), Vector3(-6.2, 0, -15.2), Vector3(-6.2, 0, -17.0)])
	Props.rope_posts(b, [Vector3(-4.6, 0, -13.4), Vector3(-4.6, 0, -15.2), Vector3(-4.6, 0, -17.0)], Props.TEAL)
	# marcações de fundo: cruz central e linhas
	b.color(Color("#1f4f9a"), 0.5)
	b.box(Vector3(PC.x, -2.99, PC.z), Vector3(12.0, 0.01, 0.25))
	b.box(Vector3(PC.x, -2.99, PC.z), Vector3(0.25, 0.01, 12.0))
	for x: float in [-10.0, 10.0]:
		b.box(Vector3(x, -2.99, 0), Vector3(0.25, 0.01, 20.0))
	# som: caixas subaquáticas nas paredes e retornos na borda
	for x: float in [-9.0, 0.0, 9.0]:
		PropsGinastica.uw_speaker(b, Props.xf(Vector3(x, 0, -11.0)))
	for x: float in [-15.0, 15.0]:
		PropsGinastica.uw_speaker(b, Props.xf(Vector3(x, 0, -4.0), 90.0 if x < 0.0 else -90.0))
	for x: float in [-13.0, 13.0]:
		PropsGinastica.deck_speaker(b, Props.facing(Vector3(x, 0, -12.6), PC))
	# escadas de piscina
	b.color(Color("#d0d4de"), 0.3)
	for x: float in [-13.6, 13.6]:
		for dz: float in [-0.25, 0.25]:
			b.tube([Vector3(x + dz, -1.0, 10.94), Vector3(x + dz, 0.75, 10.94), Vector3(x + dz, 0.9, 11.2), Vector3(x + dz, 0.75, 11.5), Vector3(x + dz, 0.0, 11.5)], 0.02, 6)
	add_child(b.node())
	# juízes em dois níveis dos dois lados da entrada, mesa de pontuação e placar
	PropsGinastica.judge_stand(self, Props.xf(Vector3(-10.5, 0, -13.6)), 6.0, "EXECUÇÃO")
	PropsGinastica.judge_stand(self, Props.xf(Vector3(10.5, 0, -13.6)), 6.0, "DIFICULDADE")
	PropsGinastica.judges(self, Props.xf(Vector3(18.2, 0, -3.0), -90.0), 4.4, "PONTUAÇÃO")
	board = Props.scoreboard(self, Props.xf(Vector3(0.0, 0, -16.0)), 5.0, 2.4, 2.6, "NADO ARTÍSTICO · EQUIPES")
	Props.people(self, [Props.facing(Vector3(7.4, 0.18, -12.3), PC), Props.facing(Vector3(-7.6, 0, -12.9), PC)], false, 17)
	Props.camera_crew(self, Props.facing(Vector3(17.0, 0, 8.0), PC), 1.6)


func _ribbon_make() -> Rib:
	var r := Rib.new()
	var b := Build.new()
	b.color(Color.WHITE, 0.4)
	b.cyl(Vector3(0, 0, -0.06), Vector3(0, 0, 0.5), 0.006, 6)
	r.stick = b.node()
	add_child(r.stick)
	var mi := MeshInstance3D.new()
	r.mesh = ImmediateMesh.new()
	mi.mesh = r.mesh
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	mi.custom_aabb = AABB(Vector3(-20, -2, -20), Vector3(40, 20, 40))
	add_child(mi)
	# 6 m de fita, como manda a regra
	for i in 47:
		r.pts.append(Vector3(0, 1.0, r.seg * i))
		r.prev.append(Vector3(0, 1.0, r.seg * i))
	return r


## Placar físico e telão: quem está em cena e as notas.
func _board() -> void:
	if board.is_empty():
		return
	var name := ""
	var l1 := ""
	var l2 := ""
	var tot := ""
	if mode == "monta" and rv_v != null:
		name = "%s  %s" % [people[rv]["pais"], str(people[rv]["sobrenome"]).to_upper()]
		if rivals.has(rv):
			var r: Dictionary = rivals[rv]
			l1 = "D %s   E %s" % [Sport.num(r["D"], 1), Sport.num(r["E"], 3)]
			l2 = "PEN -%s" % Sport.num(r["pen"], 1) if float(r["pen"]) > 0.0 else ""
			tot = Sport.num(r["tot"], 3)
		else:
			l1 = "D %s" % Sport.num(rv_v.p.d_plan(), 1)
			l2 = "EM APRESENTAÇÃO"
	else:
		name = "%s  %s" % [P()["pais"], str(P()["sobrenome"]).to_upper()]
		if mode == "nota" and mt > 1.0:
			l1 = "D %s   E %s" % [Sport.num(me_v.p.d_score(), 1), Sport.num(GymPerf.panel_avg(my_panel), 3)]
			l2 = "PEN -%s" % Sport.num(me_v.p.pen, 1) if me_v.p.pen > 0.0 else ""
			tot = Sport.num(my_tot, 3)
		elif me_v.p != null:
			l1 = "D %s" % Sport.num(me_v.p.d_plan(), 1)
			l2 = "EM APRESENTAÇÃO"
	Props.board_text(board, "nome", name, Vector2(0, 0.14), 0.15, Color.WHITE)
	Props.board_text(board, "l1", l1, Vector2(0, -0.05), 0.13, Props.TEAL)
	Props.board_text(board, "l2", l2, Vector2(0, -0.19), 0.09, Props.CORAL if l2.begins_with("PEN") else Color(0.8, 0.85, 1.0))
	Props.board_text(board, "tot", tot, Vector2(0, -0.36), 0.2, Props.GOLD)
	if not faces.is_empty():
		Props.jumbo_text(faces, "nome", name, Vector2(0, 0.05), 0.14)
		Props.jumbo_text(faces, "tot", tot if tot != "" else l1, Vector2(0, -0.2), 0.2, Props.GOLD)


# ------------------------------------------------------------------ fluxo

func _rest() -> void:
	if kind == "nado":
		for i in team.size():
			team[i].position = _deck(i)
			team[i].rotation_degrees = Vector3.ZERO
			team[i].play("parado")
		return
	body_L = _reach(A())
	var k := 0
	for i in people.size():
		var a := ath[i]
		if i == me:
			a.position = spot_me
			a.rotation_degrees = Vector3(0, 100, 0)
			a.play("parado")
		elif i == rv:
			_draw(rv_v, 0.0)
		else:
			var s: Transform3D = seats[k % seats.size()]
			a.position = low.position + s.origin + Vector3(0, -0.12, 0) + s.basis.z * 0.06
			a.basis = s.basis.orthonormalized()
			a.play("sentado")
			k += 1


func _deck(i: int) -> Vector3:
	return Vector3((i - 3.5) * 1.25, 0.19, -12.0)


## Distância do quadril à palma com os braços esticados para cima.
func _reach(a: Athlete) -> float:
	a.set_rig(Air_open(), 0.0)
	a.advance(0.01)
	return maxf(0.9, (a.palm(0) - Mount.world(a).origin).y * 0.985)


static func Air_open() -> Dictionary:
	return {"hip": Vector3.ZERO, "rot": Vector3.ZERO, "roll": 0.0, "spine": Vector3(-3, 0, 0), "head": Vector3(-4, 0, 0), "al": Vector3(176, 3, 0), "ar": Vector3(176, 3, 0), "el": 1.0, "er": 1.0, "tl": Vector3(0, 0, 0), "tr": Vector3(0, 0, 0), "kl": 0.0, "kr": 0.0, "alk": 55.0, "ark": 55.0}


## Rig completo com os padrões, para misturar poses sem chave faltando.
static func R(o: Dictionary = {}) -> Dictionary:
	var r := {"hip": Vector3.ZERO, "rot": Vector3.ZERO, "roll": 0.0, "spine": Vector3.ZERO, "head": Vector3.ZERO, "al": Vector3(5, 8, 0), "ar": Vector3(5, 8, 0), "el": 15.0, "er": 15.0, "tl": Vector3(0, 3, 0), "tr": Vector3(0, 3, 0), "kl": 5.0, "kr": 5.0, "alk": 0.0, "ark": 0.0}
	r.merge(o, true)
	return r


## Em pé com agachamento sq (0 em pé, 1 fundo): o quadril desce o tanto que as pernas dobram.
func _stand(a: Athlete, sq := 0.0, o: Dictionary = {}) -> Dictionary:
	var th := 62.0 * clampf(sq, 0.0, 1.1)
	var r := R({"hip": Vector3(0, a.hip_h * (0.07 + 0.925 * cos(deg_to_rad(th))), 0), "tl": Vector3(th, 4, 0), "tr": Vector3(th, 4, 0), "kl": th * 2.0, "kr": th * 2.0, "alk": -th, "ark": -th, "spine": Vector3(th * 0.4, 0, 0)})
	r.merge(o, true)
	return r


func _intro_cam(u: float) -> void:
	if kind == "nado":
		cam.to(Vector3(-9 + 3 * u, 4.6 - u, 8.0), Vector3(0, 0.6, -8.0), 46, 3.0)
	else:
		cam.to(Vector3(9.5 - 2.0 * u, 3.4 - 0.6 * u, 11.0 - u), Vector3(-1.0, 1.0, 0), 48, 3.0)


func _play() -> void:
	if kind == "solo":
		Sfx.music("")  # A música começa no primeiro movimento da série feminina.
	else:
		Sfx.music({"fita": "valsa", "nado": "valsa", "trave": "tensao", "arco": "valsa", "bola": "valsa", "macas": "valsa"}.get(kind, "tensao"), 0.8)
	mode = "monta"
	mt = 0.0
	_board()


func _tick(dt: float) -> void:
	if water != null and Sport.draw_anim:
		water.avancar(dt)
	mt += dt
	last_ded_t += dt
	match mode:
		"monta":
			_monta(dt)
		"serie":
			_serie(dt)
		"nota":
			if kind == "nado" or mt < 1.25:
				_draw(me_v, dt)
			elif not me_v.d.has("reagiu"):
				me_v.d["reagiu"] = 1
				var a := me_v.a
				a.ik = {}
				a.play("parado", {"blend": 0.45})
				var atras := 0
				for i: int in rivals:
					atras += int(i != me and float(rivals[i]["tot"]) < my_tot)
				gesto_em(me, "pouso", 0.5)
				Reage.lance(a, 1.0 if atras >= people.size() - 1 else (0.6 if atras >= people.size() - 3 else (0.0 if atras >= people.size() / 2 else -0.6)))
			if mt > 1.0 and not me_v.d.has("placar"):
				me_v.d["placar"] = 1
				_board()
				cheer(0.5 + 0.4 * clampf((my_tot - me_v.p.d_plan() - 8.0) / 1.4, 0.0, 1.0))
			if mt > (3.4 if curta else 4.6):
				_finish()
	_cams(dt)
	_cam_side()


func _monta(dt: float) -> void:
	# enquanto o jogador monta a série, a rival mais forte se apresenta no aparelho
	if rv_v != null:
		var q := rv_v.p
		if not rivals.has(rv):
			if mt > 0.5:
				var k := q.ai()
				q.set_in(k[0], k[1], k[2])
				q.step(dt)
				_events(rv_v, false)
			_draw(rv_v, dt)
			if q.done:
				rivals[rv] = _row(q)
				_board()
				note("nota da rival")
				cheer(0.6)
		else:
			_draw(rv_v, dt)
	else:
		_draw(me_v, dt)
	var ab: Array = _abertos()
	var n := ab.size()
	if not Ctl.bot_on:
		if Ctl.hit("down"):
			sel = ab[(ab.find(sel) + 1) % n]
			Sfx.play("ui_move", 0.5)
		if Ctl.hit("up"):
			sel = ab[(ab.find(sel) + n - 1) % n]
			Sfx.play("ui_move", 0.5)
		var ch := int(Ctl.hit("right")) - int(Ctl.hit("left"))
		if ch != 0:
			picks[sel] = clampi(int(picks[sel]) + ch, 0, 2)
			Sfx.play("ui_move", 0.5)
	if (Ctl.hit("a") and mt > 0.5) or mt > 60.0:
		_start_serie()


func _start_serie() -> void:
	if rv_v != null:
		if not rivals.has(rv):
			rv_v.p.run_ai()
			rivals[rv] = _row(rv_v.p)
		if rv_v.rib != null:
			rv_v.rib.stick.visible = false
			rv_v.rib.mesh.clear_surfaces()
		if kind in ["arco", "bola", "macas"]:
			mod.call("guarda", rv_v)
	me_v.p = GymPerf.make(kind, picks, rng.randi(), wk, bot_skill, curta)
	me_v.p.amplitude = game_plan
	me_v.p.dm = _dominio(me, bot_skill if Ctl.bot_on else clampf(0.42 + 0.5 * power(me), 0.3, 0.96))
	me_v.d = {}
	if kind == "nado":
		_inicia()
		return
	mode = "entrada"
	# As duas atletas usam lados opostos da escada de acesso. O relógio
	# técnico e a trilha da apresentação começam só ao chegar ao aparelho.
	var marca := Vector3(me_v.p.pos.x, FLOOR_Y, me_v.p.pos.y)
	var yaw := atan2(me_v.p.dirv.x, me_v.p.dirv.y)
	var topo := Vector3(-7.0, 0, 3.5)
	match kind:
		"solo":
			pass
		"fita", "arco", "bola", "macas":
			marca = Vector3(-3.0, FLOOR_Y, -3.0)
			yaw = PI * 0.25
		"trave":
			marca = Vector3(0, MAT_H, -5.6)
			topo = Vector3(-3.4, 0, -4.5)
			yaw = 0.0
		"barra", "paralelas":
			marca = Vector3(0, MAT_H, _bar_o(me_v.p.bar).z + 0.2)
			topo = Vector3(-3.6, 0, 4.5)
			yaw = 0.0
		_:
			var mk: Array = mod.call("marca", self)
			marca = mk[0]
			topo = mk[1]
			yaw = mk[2]
	var pe := topo + Vector3(-1.4, -POD, 0)
	var faixa := Vector3(0, 0, 0.4)
	var a := rv_v.a
	# Na barra e nos saltos o nó fica na bacia. Voltar ao referencial
	# dos pés antes da caminhada evita somar a altura do quadril duas vezes.
	var hip := a.bone_pos(Bn.RAIZ)
	a.ik = {}
	a.layers = {}
	var saida: Array[Vector3] = [topo - faixa]
	var altura := maxf(marca.y, hip.y - a.hip_h)
	if altura > marca.y + 0.12:
		# Se a confirmação veio com a rival ainda no alto, primeiro
		# desce ao colchão ao lado do aparelho.
		saida.push_front(Vector3(hip.x - 0.72, marca.y, hip.z))
	a.muda_base(Vector3(hip.x, altura, hip.z), a.rotation.y)
	leave_mark(rv, spot_me + Vector3(0.3, 0, -1.5), PI * 0.5, pe - faixa, saida)
	approach(me, marca, yaw, _inicia, topo + faixa, [pe + faixa])


func _inicia() -> void:
	if kind == "solo" and not GymPerf.masc:
		Sfx.music("giro", 0.84)
	mode = "serie"
	mt = 0.0
	note("série começa")
	_draw(me_v, 0.0)
	_cams(0.0)
	cam.cut(cam.pos, cam.at, cam.zoom)
	_board()


func _serie(dt: float) -> void:
	var q := me_v.p
	if Ctl.bot_on:
		# o robô aperta pela mesma função dos rivais, sem o quadro de atraso da leitura dos controles
		var k := q.ai()
		q.set_in(k[0], k[1], k[2])
	else:
		q.set_in(Ctl.held("a"), Ctl.held("b"), Ctl.dir)
	# Os três segundos lógicos de abertura não têm comandos. Reservamos
	# tempo real para a última nadadora também chegar à sua posição.
	q.step(dt * 3.0 / ENTRADA_NADO if kind == "nado" and q.st == "ini" else dt)
	_events(me_v, true)
	_draw(me_v, dt)
	if q.done:
		var rw := _row(q)
		my_panel = rw["panel"]
		my_art = rw["A"]
		my_tot = rw["tot"]
		mode = "nota"
		mt = 0.0
		note("nota")
		Sfx.music("", 1.0)


func _finish() -> void:
	var rows: Array = []
	for i in people.size():
		var v := my_tot if i == me else float(rivals[i]["tot"])
		var rw: Dictionary = _row_me() if i == me else rivals[i]
		rows.append({"p": people[i], "valor": v, "txt": Sport.num(v, 3), "D": rw["D"], "E": rw["E"], "A": rw["A"], "pen": rw["pen"]})
	if kind != "nado":
		for a in ath:
			if a.mode != 0:
				a.play("parado", {"blend": 0.3})
	finish(Sport.rank(rows), 0.6 if curta else 3.2)


func _row_me() -> Dictionary:
	return {"D": me_v.p.d_score(), "E": GymPerf.panel_avg(my_panel), "A": my_art, "pen": me_v.p.pen}


## Som, torcida e avisos de cada coisa que aconteceu neste passo.
func _events(v: View, mine: bool) -> void:
	var q := v.p
	var k := 1.0 if mine else 0.5
	for x: Array in q.evs:
		match str(x[0]):
			"el":
				note("elemento %d %s" % [int(x[1]) + 1, "(eu)" if mine else "(rival)"])
			"ded":
				if mine and float(x[2]) >= 0.1 and str(x[1]) != "Forma e amplitude":
					last_ded = str(x[1])
					last_ded_v = float(x[2])
					last_ded_t = 0.0
			"chega":
				var gr := int(x[1])
				note("chegada %d %s" % [gr, "(eu)" if mine else "(rival)"])
				if gr == 0:
					cheer(0.75 * k)
					if mine:
						hud.pop("CRAVOU!", Hud.GOLD, Vector2(hud.W * 0.5, hud.H * 0.24), 1.2)
				elif gr >= 3:
					Sfx.aww(0.7 * k)
					cam.shake = maxf(cam.shake, 0.25 * k)
			"toca":
				Sfx.play("queda", 0.55 * k)
				Fx.at(fx, v.a.global_position + Vector3(0, 0.1, 0))
				gesto_em(me if mine else rv, "pouso", 0.8)
			"passo":
				Sfx.play("queda", 0.25 * k, 1.3)
			"trava":
				Sfx.play("barra", 0.35 * k, 1.1)
			"tempo":
				if mine:
					Sfx.play("ok", 0.45)
				cheer(0.35 * k)
			"liga", "bonus":
				if mine:
					hud.pop("%s +%s" % ["LIGAÇÃO" if str(x[0]) == "liga" else "SAÍDA CRAVADA", Sport.num(float(x[1]), 1)], Hud.TEAL, Vector2(hud.W * 0.5, hud.H * 0.32), 0.9)
			"cedo":
				if mine:
					Sfx.play("erro", 0.3)
			"mao":
				Sfx.play("barra", 0.28 * k, 0.8 + 0.25 * float(x[1]))
			"raspa":
				Sfx.play("queda", 0.3 * k, 1.5)
				Sfx.aww(0.25 * k)
			"quica":
				Sfx.play("quique", 0.4 * k)
			"queda":
				note("queda %s" % ("(eu)" if mine else "(rival)"))
				Sfx.aww(0.8 * k)
				Sfx.play("queda", 0.7 * k)
				cam.shake = maxf(cam.shake, 0.3 * k)
			"fora":
				if mine:
					hud.say("FORA DA ÁREA", "Penalidade de %s" % Sport.num(float(x[1]), 1), Hud.CORAL, 1.6)
			"bambeia":
				Sfx.aww(0.3 * k)
			"chicote":
				Sfx.play("barra", 0.3 * k, 0.9 + 0.3 * float(x[1]))
			"solta":
				hype = maxf(hype, 0.5 * k)
			"pega":
				note("pegou %s" % ("(eu)" if mine else "(rival)"))
				Sfx.play("barra", 0.6 * k)
				cheer(0.6 * k)
				if fx != null and not GymPerf.RITMICA.has(kind):
					Fx.at(fx, v.a.global_position + Vector3(0, body_L, 0))
			"parou":
				Sfx.aww(0.4 * k)
			"no":
				Sfx.aww(0.5 * k)
			"perde":
				note("perdeu o aparelho")
				Sfx.aww(0.8 * k)
			"lanca":
				note("lançamento %s" % ("(eu)" if mine else "(rival)"))
				hype = maxf(hype, 0.5 * k)
			"nota":
				if mine:
					Sfx.play("ok" if float(x[1]) > 0.0 else "erro", 0.3)
			"fecha":
				if float(x[1]) >= 0.85:
					cheer(0.5 * k)
			"abre":
				if bool(x[1]):
					cheer(0.7 * k)
			"desmonta":
				Sfx.aww(0.7 * k)
			"fim":
				cheer(0.9 * k)


# ------------------------------------------------------------------ desenho

func _draw(v: View, dt: float) -> void:
	if v.p == null:
		return
	match kind:
		"solo":
			_d_solo(v, dt)
		"trave":
			_d_trave(v, dt)
		"barra", "paralelas":
			_d_bars(v, dt)
		"fita":
			_d_fita(v, dt)
			_ribbon(v, dt)
		"nado":
			_d_nado(v, dt)
		_:
			mod.call("desenha", self, v, dt)
	v.d["st"] = v.p.st


func _yaw_to(d: Dictionary, target: float, dt: float, k := 8.0) -> float:
	var y := float(d.get("yaw", target))
	y = rad_to_deg(lerp_angle(deg_to_rad(y), deg_to_rad(target), 1.0 - exp(-dt * k)))
	d["yaw"] = y
	return y


## Corpo caído que se levanta: tp = segundos desde o tombo; de bruços se pitch > 0, de costas se < 0.
func _fall_rig(a: Athlete, tp: float, pitch: float) -> Dictionary:
	var prone := pitch > 0.0
	var lie := R({"hip": Vector3(0, 0.17, 0), "rot": Vector3(86.0 if prone else -86.0, 0, 0), "spine": Vector3(-8.0 if prone else 6.0, 0, 0), "head": Vector3(-20.0 if prone else 10.0, 0, 0),
		"al": Vector3(150, 28, 0) if prone else Vector3(25, 55, 0), "ar": Vector3(140, 34, 0) if prone else Vector3(18, 60, 0), "el": 35.0, "er": 50.0,
		"tl": Vector3(8, 8, 0) if prone else Vector3(40, 10, 0), "tr": Vector3(-4, 10, 0) if prone else Vector3(20, 12, 0), "kl": 25.0 if prone else 70.0, "kr": 10.0 if prone else 40.0, "alk": 40.0, "ark": 40.0})
	var cr := _stand(a, 0.9, {"al": Vector3(50, 14, 0), "ar": Vector3(50, 14, 0), "el": 20.0, "er": 20.0})
	var up := _stand(a, 0.0, {"al": Vector3(172, 14, 0), "ar": Vector3(172, 14, 0), "el": 4.0, "er": 4.0})
	var r: Dictionary
	if tp < 1.6:
		var w := smoothstep(0.0, 0.38, tp)
		r = Moves.mix(cr, lie, w)
		r["rot"] = Vector3(lerpf(clampf(pitch, -70.0, 70.0), 86.0 if prone else -86.0, w), 0, 0)
	elif tp < 2.3:
		r = Moves.mix(lie, cr, smoothstep(1.6, 2.3, tp))
	else:
		r = Moves.mix(cr, up, smoothstep(2.3, 2.9, tp))
	return r


func _spin_rig(a: Athlete, hi: bool) -> Dictionary:
	return R({"hip": Vector3(0, a.hip_h * 1.035, 0), "spine": Vector3(-4, 0, 0), "al": Vector3(150, 16, 0), "ar": Vector3(150, 16, 0), "el": 30.0, "er": 30.0, "alk": 42.0,
		"tr": Vector3(95, 12, 0) if hi else Vector3(70, 30, 0), "kr": 4.0 if hi else 112.0, "ark": 50.0})


## Salto de dança com o clipe gravado; o espacate abre o quanto o jogador segurou.
func _leap(v: View, u: float) -> void:
	var a := v.a
	var g := v.p.g
	if a.mode != 0 or a.clip != "grand_jete":
		a.play("grand_jete", {"blend": 0.08, "speed": 0.0, "loop": false})
	a.clip_t = 0.1 + 0.66 * u
	a.mirror = int(v.p.e.get("troca", 0)) == 1 and u > 0.5
	var amp := clampf(float(g.get("ab", 0.0)) / 180.0, 0.0, 1.15) * sin(clampf(u, 0.0, 1.0) * PI)
	a.layers = {Bn.COXA_E: Vector3(-24 * amp, 0, 0), Bn.COXA_D: Vector3(24 * amp, 0, 0)}


# ------------------------------------------------------------------ solo

func _d_solo(v: View, dt: float) -> void:
	var p := v.p
	var a := v.a
	var d := v.d
	var e := p.e
	var gp := Vector3(p.pos.x, FLOOR_Y, p.pos.y)
	var yw := rad_to_deg(atan2(p.dirv.x, p.dirv.y))
	a.layers = {}
	match p.st:
		"ini":
			a.position = gp
			a.rotation_degrees = Vector3(0, _yaw_to(d, yw, dt), 0)
			a.set_rig(_stand(a, 0.0, {"al": Vector3(172, 16, 0), "ar": Vector3(20, 80, 0), "el": 4.0, "er": 6.0, "tr": Vector3(-24, 10, 0), "ark": 50.0, "head": Vector3(-14, 25, 0), "spine": Vector3(-8, 0, 0)}), 0.3)
		"prep":
			var mv: Vector2 = p.from - (e["p0"] as Vector2)
			var u := p.tt / float(e["prep"])
			a.position = gp
			if mv.length() > 0.5 and u < 0.78:
				a.rotation_degrees = Vector3(0, _yaw_to(d, rad_to_deg(atan2(mv.x, mv.y)), dt, 7.0), 0)
				a.run_at(clampf(mv.length() / float(e["prep"]) * 1.3, 1.2, 4.0))
			else:
				a.rotation_degrees = Vector3(0, _yaw_to(d, yw, dt, 9.0), 0)
				a.set_rig(_stand(a, 0.0, {"al": Vector3(176, 6, 0), "ar": Vector3(176, 6, 0), "el": 3.0, "er": 3.0} if str(e["t"]) == "acro" else {"al": Vector3(30, 70, 0), "ar": Vector3(80, 10, 0), "el": 20.0, "er": 30.0}), 0.25)
		"gesto":
			var g := p.g
			var ph := int(g["ph"])
			var t := float(g["t"])
			match str(e["t"]):
				"acro":
					var fr := int(e.get("fr", 0)) == 1
					if ph == 0:
						var tr := float(g["app"]) - 0.47
						a.position = gp
						a.rotation_degrees = Vector3(0, yw, 0)
						d["yaw"] = yw
						if t < tr:
							a.run_at(lerpf(3.0, 5.4 + 2.2 * p.pot, clampf(t / tr, 0, 1)))
						else:
							var c := "reversao" if fr else "rodante_mortal"
							if a.mode != 0 or a.clip != c:
								a.play(c, {"blend": 0.1, "speed": 0.0, "loop": false})
							a.clip_t = clampf(t - tr, 0.0, 0.6)
				"giro":
					a.position = gp
					if ph == 0:
						var u := clampf(t / float(g["app"]), 0, 1)
						a.rotation_degrees = Vector3(0, _yaw_to(d, yw, dt), 0)
						a.set_rig(_stand(a, 0.3 * sin(u * PI), {"al": Vector3(70, 30, 0), "ar": Vector3(20, 80, 0), "el": 30.0, "er": 10.0, "tr": Vector3(-14, 6, 0)}), 0.2)
					else:
						var ang := float(e["need"]) * float(g["h"]) / float(g["H"])
						d["yaw"] = yw + ang
						a.rotation_degrees = Vector3(0, yw + ang, 0)
						var rg := _spin_rig(a, int(e.get("alta", 0)) == 1)
						rg["rot"] = Vector3(0, 0, 9.0 * p.lean)
						a.set_rig(rg, 0.15)
				_:
					a.position = gp
					if ph == 0:
						a.rotation_degrees = Vector3(0, _yaw_to(d, yw, dt), 0)
						a.run_at(4.4)
					else:
						var u := clampf(t / float(g["T"]), 0, 1)
						d["yaw"] = yw + float(e.get("tw", 0.0)) * smoothstep(0.15, 0.85, u)
						a.rotation_degrees = Vector3(0, float(d["yaw"]), 0)
						_leap(v, u)
		"pos":
			if e.is_empty():
				return
			# fim do giro ou do salto: absorve no chão e abre os braços
			var w := smoothstep(0.05, 0.6, p.tt)
			a.position = gp
			a.rotation_degrees = Vector3(0, float(d.get("yaw", yw)), 0)
			a.set_rig(_stand(a, 0.45 * (1.0 - w), {"al": Vector3(lerpf(70, 20, w), 70, 0), "ar": Vector3(lerpf(70, 160, w), lerpf(60, 20, w), 0), "el": 8.0, "er": 8.0, "rot": Vector3(0, 0, 12.0 * p.lean * (1.0 - w))}), 0.12)
		"voo":
			var fr := int(e.get("fr", 0)) == 1
			GymDraw.voa(v, gp, yw + (0.0 if fr else 180.0), 1.0 if fr else -1.0, 0.0, 0.0)
			d["gp"] = gp
		"pousa":
			d["gp"] = (d.get("gp", gp) as Vector3).lerp(gp, 1.0 - exp(-dt * 8.0))
			GymDraw.pousa(self, v, d["gp"], yw, 1.0, dt, false)
			d["yaw"] = float(d.get("yawf", yw))
		"fim":
			a.position = gp
			if not d.has("fim"):
				d["fim"] = 1
				a.rotation_degrees = Vector3(0, rad_to_deg(atan2(4.0 - gp.x, 4.0 - gp.z)), 0)
				a.play_keys([[0.0, {"hip": Vector3(0, a.hip_h, 0), "al": Vector3(30, 20, 0), "ar": Vector3(30, 20, 0), "fl": Vector3(0.09, 0.085, 0), "fr": Vector3(-0.09, 0.085, 0)}],
					[0.9, {"hip": Vector3(0, a.hip_h * 0.62, -0.05), "spine": Vector3(-14, 25, 0), "head": Vector3(-14, 0, 0), "al": Vector3(168, 24, 0), "ar": Vector3(60, 60, 0), "el": 8.0, "er": 8.0, "fl": Vector3(0.12, 0.085, 0.34), "fr": Vector3(-0.12, 0.14, -0.42), "frf": Vector3(0, -0.7, 0.7)}],
					[6.0, {"hip": Vector3(0, a.hip_h * 0.60, -0.05), "spine": Vector3(-18, 28, 0), "head": Vector3(-18, 0, 0), "al": Vector3(172, 20, 0), "ar": Vector3(70, 70, 0), "el": 5.0, "er": 5.0, "fl": Vector3(0.12, 0.085, 0.34), "fr": Vector3(-0.12, 0.14, -0.42), "frf": Vector3(0, -0.7, 0.7)}]], {"blend": 0.3})


# ------------------------------------------------------------------ trave

func _beam_pose(a: Athlete, n: String, w: float, base: Dictionary) -> Dictionary:
	var k := a.hip_h
	var t: Dictionary
	match n:
		"aviao":
			t = R({"hip": Vector3(0, k * 0.99, 0), "rot": Vector3(80, 0, 0), "head": Vector3(-45, 0, 0), "spine": Vector3(-12, 0, 0), "al": Vector3(10, 88, 0), "ar": Vector3(10, 88, 0), "el": 3.0, "er": 3.0, "tl": Vector3(80, 2, 0), "tr": Vector3(-10, 3, 0), "kl": 3.0, "kr": 0.0, "ark": 50.0})
		"y":
			t = R({"hip": Vector3(0, k * 0.99, 0), "al": Vector3(12, 86, 0), "ar": Vector3(150, 40, 0), "el": 4.0, "er": 30.0, "tl": Vector3(0, 2, 0), "tr": Vector3(30, 150, 0), "kl": 2.0, "kr": 0.0, "ark": 50.0})
		_:
			t = R({"hip": Vector3(0, body_L * 0.99, 0), "rot": Vector3(180, 0, 0), "al": Vector3(176, 3, 0), "ar": Vector3(176, 3, 0), "el": 1.0, "er": 1.0, "tl": Vector3(-3, 2, 0), "tr": Vector3(3, 2, 0), "kl": 0.0, "kr": 0.0, "alk": 55.0, "ark": 55.0})
	var r := Moves.mix(base, t, w)
	return r


func _d_trave(v: View, dt: float) -> void:
	var p := v.p
	var a := v.a
	var d := v.d
	var e := p.e
	var z := float(d.get("z", -1.9))
	var k := a.hip_h
	var ln := clampf(p.lean, -1.2, 1.2)
	var th := deg_to_rad(13.0 * ln)
	a.layers = {}
	var bal := _stand(a, 0.05, {"al": Vector3(8, 80 + 34 * ln, 0), "ar": Vector3(8, 80 - 34 * ln, 0), "el": 6.0, "er": 6.0, "rot": Vector3(0, 0, 13.0 * ln), "tl": Vector3(9, 2, 0), "tr": Vector3(-5, 2, 0)})
	bal["hip"] = Vector3(sin(th) * k, cos(th) * k * 0.985, 0)
	match p.st:
		"ini":
			var u := p.tt / 2.2
			a.rotation_degrees = Vector3.ZERO
			if u < 0.42:
				a.position = Vector3(0, MAT_H, lerpf(-5.6, -3.5, u / 0.42))
				a.run_at(4.0)
			elif u < 0.72:
				var w := (u - 0.42) / 0.3
				a.position = Vector3(0, lerpf(MAT_H + 0.15, BEAM_Y, w) + 0.5 * sin(w * PI), lerpf(-3.5, -2.0, w))
				a.set_rig(_stand(a, 0.7 * sin(w * PI) + 0.2, {"al": Vector3(150, 10, 0), "ar": Vector3(150, 10, 0)}), 0.1)
			else:
				var w := smoothstep(0.72, 1.0, u)
				a.position = Vector3(0, BEAM_Y, lerpf(-2.0, -1.9, w))
				a.set_rig(_stand(a, 0.6 * (1.0 - w), {"al": Vector3(170, 12, 0), "ar": Vector3(170, 12, 0)}), 0.1)
			d["z"] = -1.9
		"espera", "firma":
			var tz := z
			if not e.is_empty() and str(e["t"]) == "said" and p.st == "espera":
				tz = 1.9
			if absf(tz - z) > 0.03:
				z = move_toward(z, tz, dt * 2.5)
				a.position = Vector3(0, BEAM_Y, z)
				a.rotation_degrees = Vector3.ZERO
				a.run_at(2.0)
				a.layers = {Bn.COLUNA: Vector3(0, 0, -14 * ln)}
			else:
				a.position = Vector3(0, BEAM_Y, z)
				a.rotation_degrees = Vector3.ZERO
				if p.st == "firma" and not e.is_empty() and str(e["t"]) != "pose":
					var sq := 0.5 * (1.0 - smoothstep(0.0, 0.45, p.tt))
					var r := _stand(a, sq, {"al": bal["al"], "ar": bal["ar"], "el": 6.0, "er": 6.0, "rot": bal["rot"]})
					a.set_rig(r, 0.1)
				else:
					a.set_rig(bal, 0.2)
			d["z"] = z
		"pose":
			var T := float(e["T"])
			var w := smoothstep(0.0, 0.5, p.tt) * (1.0 - smoothstep(T - 0.4, T, p.tt))
			a.position = Vector3(0, BEAM_Y, z)
			a.rotation_degrees = Vector3.ZERO
			var r := _beam_pose(a, str(e["p"]), w, bal)
			r["rot"] = (r["rot"] as Vector3) + Vector3(0, 0, 13.0 * ln * w)
			a.set_rig(r, 0.15)
		"gesto":
			var g := p.g
			if int(d.get("gid", -1)) != int(g["id"]):
				d["gid"] = g["id"]
				d["z0"] = z
				d["tk"] = 0.0
			var z0 := float(d["z0"])
			var ty := str(e["t"])
			a.rotation_degrees = Vector3.ZERO
			if ty == "giro":
				var ang := float(e["need"]) * float(g["h"]) / float(g["H"])
				a.position = Vector3(0, BEAM_Y, z)
				a.rotation_degrees = Vector3(0, ang, 0)
				var r := _spin_rig(a, int(e.get("alta", 0)) == 1)
				r["rot"] = Vector3(0, 0, 10.0 * ln)
				a.set_rig(r, 0.12)
			elif ty == "salto":
				var u := clampf(float(g["t"]) / float(g["T"]), 0, 1)
				z = z0 + 1.5 * u
				a.position = Vector3(0, BEAM_Y, z)
				_leap(v, u)
				d["z"] = z
		"voo":
			if str(d.get("st", "")) != "voo":
				d["z0"] = z
			var z0 := float(d["z0"])
			var u := clampf(p.voo.t / p.voo.T, 0.0, 1.0)
			if str(e["t"]) == "said":
				GymDraw.voa(v, Vector3(0, 0, z0 + 2.4 * u), 0.0, 1.0, BEAM_Y, MAT_H + 0.1)
				d["endp"] = Vector3(0, MAT_H + 0.1, z0 + 2.4)
			else:
				z = z0 - 1.3 * u
				GymDraw.voa(v, Vector3(0, BEAM_Y, z), 0.0, -1.0, 0.0, 0.0)
				d["z"] = z
		"queda":
			var sg := p.sgn
			var tq := p.tt
			var r: Dictionary
			if tq < 0.75:
				var w := tq / 0.75
				a.position = Vector3(sg * 0.85 * smoothstep(0.0, 1.0, w), lerpf(BEAM_Y, MAT_H, w * w), z)
				a.rotation_degrees = Vector3.ZERO
				r = _stand(a, 0.5 * w, {"al": Vector3(120 + 50 * sin(tq * 22.0), 50, 0), "ar": Vector3(120 - 50 * sin(tq * 22.0), 50, 0), "rot": Vector3(0, 0, 38 * sg * sin(w * PI))})
			elif tq < 2.3:
				var w := smoothstep(0.75, 1.4, tq)
				a.position = Vector3(sg * 0.85, MAT_H, z)
				a.rotation_degrees = Vector3(0, -90.0 * sg * smoothstep(1.2, 2.0, tq), 0)
				r = _stand(a, 0.9 * (1.0 - w), {"al": Vector3(30 + 60 * (1.0 - w), 20, 0), "ar": Vector3(30 + 60 * (1.0 - w), 20, 0), "head": Vector3(14 * (1.0 - w), 0, 0)})
			else:
				var w := smoothstep(2.3, 3.5, tq)
				a.position = Vector3(sg * 0.85 * (1.0 - w), lerpf(MAT_H, BEAM_Y, w) + 0.25 * sin(w * PI), z)
				a.rotation_degrees = Vector3(0, -90.0 * sg * (1.0 - smoothstep(0.5, 1.0, w)), 0)
				r = _stand(a, 0.75 * sin(w * PI), {"al": Vector3(70, 10, 0), "ar": Vector3(70, 10, 0), "el": 30.0, "er": 30.0})
			a.set_rig(r, 0.1)
		"pousa", "fim":
			GymDraw.pousa(self, v, d.get("endp", Vector3(0, MAT_H + 0.1, 4.3)), 0.0, 1.0, dt)


# ------------------------------------------------------------------ barra fixa e paralelas assimétricas

func _bar_o(bi: int) -> Vector3:
	return Vector3(0, float(bars[bi][0]), float(bars[bi][1]))


func _pt(bi: int, phi: float) -> Vector3:
	return _bar_o(bi) + Vector3(0, -cos(deg_to_rad(phi)), -sin(deg_to_rad(phi))) * body_L


## Corpo no giro gigante: arco antes de passar embaixo e quadril que dobra quando o jogador fecha o corpo;
## carpa para passar pela barra baixa e por cima do colchão.
func _swing_rig(p: GymPerf) -> Dictionary:
	var r := Air_open()
	var da := wrapf(p.ang(), -180.0, 180.0)
	var s := clampf(da / 62.0, -1.0, 1.0)
	var sh := sin(s * PI) * (0.45 + 0.35 * p.cp)
	# fechado, o quadril dobra: muito embaixo, pouco perto da parada
	var tx := 20.0 * sh + 74.0 * p.cp * (0.35 + 0.65 * maxf(0.0, cos(deg_to_rad(da))))
	var ty := 1.0
	var sp := -3.0 + 12.0 * sh + 16.0 * p.cp
	if kind == "paralelas":
		if p.bar == 1:
			var w := clampf(1.0 - absf(da) / 85.0, 0.0, 1.0)
			tx += 100.0 * w
			sp += 18.0 * w
		else:
			var w2 := clampf(1.0 - absf(wrapf(p.ang() - 297.0, -180.0, 180.0)) / 44.0, 0.0, 1.0)
			tx += 78.0 * w2
			ty += 36.0 * w2
	r["tl"] = Vector3(tx, ty, 0)
	r["tr"] = Vector3(tx, ty, 0)
	r["spine"] = Vector3(sp, 0, 0)
	return r


func _on_bar(a: Athlete, bi: int, phi: float, roll: float, r: Dictionary) -> void:
	a.rotation_degrees = Vector3.ZERO
	a.position = _pt(bi, phi)
	r["rot"] = Vector3(phi, 0, 0)
	r["roll"] = roll
	a.set_rig(r, 0.05)
	a.grip = [1.0, 1.0]


func _d_bars(v: View, dt: float) -> void:
	var p := v.p
	var a := v.a
	var d := v.d
	var e := p.e
	var k := a.hip_h
	a.layers = {}
	if str(d.get("st", "")) != p.st:
		d["lastp"] = a.position
	# giros no eixo do corpo já feitos (piruetas e voos com pirueta)
	var roll := 0.0
	for j in mini(p.i, p.E.size()):
		var x: Dictionary = p.E[j]
		if bool(x["ok"]) and str(x["t"]) != "said":
			roll += float(x.get("tw", 0.0))
	match p.st:
		"ini", "sobe":
			var T0 := 2.4 if p.st == "ini" else 1.8
			var w := smoothstep(0.0, 0.3, p.tt / T0)
			var r := Air_open()
			r["rot"] = Vector3(p.phi, 0, 0)
			var kp := sin(clampf(p.phi / 180.0, 0.0, 1.0) * PI)
			r["tl"] = Vector3(78 * kp, 2, 0)
			r["tr"] = r["tl"]
			a.rotation_degrees = Vector3.ZERO
			# A transição transfere a altura da bacia da pose para o nó
			# aos poucos. A trajetória das mãos até a barra é preservada.
			r["hip"] = Vector3.UP * k * (1.0 - w)
			a.position = Vector3(0, MAT_H, _bar_o(p.bar).z + 0.2).lerp(_pt(p.bar, p.phi), w)
			a.set_rig(r, 0.25)
			a.grip = [w, w]
		"giro":
			_on_bar(a, p.bar, p.phi, roll, _swing_rig(p))
		"pir":
			_on_bar(a, p.bar, p.phi, roll - float(e["tw"]) * (1.0 - smoothstep(0.0, 0.5, p.tt)), _swing_rig(p))
		"voo":
			var Tf := p.voo.T
			var w := p.fl_t / Tf
			var troca := str(e["t"]) == "troca"
			if int(d.get("vi", -1)) != p.i:
				d["vi"] = p.i
				d["a0"] = p.ang()
				d["p0"] = _pt(p.bar, p.ang())
			var a0 := float(d["a0"])
			var p0: Vector3 = d["p0"]
			var a1 := 300.0 if troca else 260.0
			var p1 := _pt(1 - p.bar if troca else p.bar, a1)
			var wc := minf(w, 1.0)
			var duplo := str(e["p"]) == "duplo"
			var pos := p0.lerp(p1, wc) + Vector3(0, (1.1 if duplo else 0.88) * 4.0 * wc * (1.0 - wc) * (0.75 + 0.35 * p.Em), 0)
			if w > 1.0:
				var tb := (w - 1.0) * Tf
				pos += Vector3(0, -3.0 * tb - 4.9 * tb * tb, (p1.z - p0.z) / Tf * tb * 0.4)
			var r := Moves.mix(Air_open(), GymDraw.SHAPES[str(e["p"])], maxf(p.voo.fecho, 0.35 * sin(wc * PI)))
			var spin := 0.0
			if duplo:
				spin = 360.0 if int(e.get("um", 0)) == 1 else 720.0
			# a simulação diz quanto do giro já foi feito; quem fecha pouco chega torto à barra
			var fr := p.voo.ang / p.voo.need
			r["rot"] = Vector3(lerpf(a0, a1 + spin, fr) if spin > 0.0 else a0 + (a1 - a0) * fr - 60.0 * sin(clampf(fr, 0.0, 1.0) * PI), 0, 0)
			r["roll"] = roll + p.voo.tw
			a.rotation_degrees = Vector3.ZERO
			a.position = pos
			a.set_rig(r, 0.05)
			a.grip = [0.2, 0.2] if wc < 0.85 else [0.7, 0.7]
		"queda":
			var fp: Vector3 = d["lastp"]
			var tq := p.tt
			var gp := Vector3(0, MAT_H, clampf(fp.z, -3.4, 3.4))
			var w := clampf(tq / 0.45, 0.0, 1.0)
			a.rotation_degrees = Vector3.ZERO
			if tq < 3.0:
				a.position = gp + Vector3(0, maxf(0.0, fp.y - k - MAT_H) * (1.0 - w * w), 0)
				a.set_rig(_fall_rig(a, maxf(0.0, tq - 0.3), 60.0), 0.08)
			else:
				var w2 := smoothstep(3.0, 3.6, tq)
				a.position = gp.lerp(Vector3(0, MAT_H, _bar_o(p.bar).z + 0.2), w2)
				a.set_rig(_stand(a, 0.0, {"al": Vector3(172, 14, 0), "ar": Vector3(172, 14, 0), "el": 4.0, "er": 4.0}), 0.1)
			a.grip = [0.3, 0.3]
		"saida":
			if str(d.get("st", "")) != "saida":
				d["a0"] = p.ang()
				d["p0"] = _pt(p.bar, p.ang())
			GymDraw.sai(self, v, d["p0"], float(d["a0"]), 1.0, MAT_H + 0.1, -2.2)
		"pousa", "fim":
			GymDraw.pousa(self, v, d.get("endp", Vector3(0, MAT_H + 0.1, -3.0)), 0.0, 1.0, dt)


# ------------------------------------------------------------------ fita

## Traz o deslocamento do clipe para a posição do atleta.
func _commit(a: Athlete, d: Dictionary) -> void:
	if a.root_motion and a.mode == 0:
		var h := a.pose.hip * a.hip_h
		a.position += a.basis * Vector3(h.x, 0, h.z)
		var f := a.pose.q[0] * Vector3(0, 0, 1)
		if absf(f.y) < 0.8:
			d["yaw"] = fposmod(float(d.get("yaw", 0.0)) + rad_to_deg(atan2(f.x, f.z)), 360.0)
		a.root_motion = false
		a.rotation_degrees = Vector3(0, float(d["yaw"]), 0)
	a.position.x = clampf(a.position.x, -6.0, 6.0)
	a.position.z = clampf(a.position.z, -6.0, 6.0)


## Giro para onde há espaço no tablado.
func _face_space(a: Athlete, d: Dictionary, far: float) -> float:
	var q := Vector2(a.position.x, a.position.z)
	var yaw := float(d.get("yaw", 0.0))
	var best := yaw
	var bs := -1e9
	for j in 16:
		var y := 22.5 * j
		var f := q + Vector2(sin(deg_to_rad(y)), cos(deg_to_rad(y))) * far
		var sc := -maxf(0.0, absf(f.x) - 4.6) * 4.0 - maxf(0.0, absf(f.y) - 4.6) * 4.0 - absf(wrapf(y - yaw, -180.0, 180.0)) * 0.008
		if sc > bs:
			bs = sc
			best = y
	return best


func _d_fita(v: View, dt: float) -> void:
	var p := v.p
	var a := v.a
	var d := v.d
	var e := p.e
	var rb := v.rib
	var k := a.hip_h
	a.layers = {}
	var enter := str(d.get("st", "")) != p.st
	if not d.has("init"):
		d["init"] = 1
		d["yaw"] = 45.0
		a.position = Vector3(-3.0, FLOOR_Y, -3.0)
		a.rotation_degrees = Vector3(0, 45, 0)
		rb.stick.visible = true
	# mão da fita: o desenho anda com as teclas certas do jogador
	rb.rph = lerpf(rb.rph, p.ph, 1.0 - exp(-dt * 12.0))
	var tau := TAU * rb.rph
	var hand := Vector3(-0.34, k + 0.42, 0.30)
	var off := Vector3(cos(t * 4.0) * 0.16, sin(t * 4.0) * 0.16 + 0.05, 0)
	var use_ik := true
	match p.st:
		"ini":
			a.set_rig(_stand(a, 0.0, {"al": Vector3(20, 75, 0), "ar": Vector3(120, 30, 0), "el": 6.0, "er": 10.0, "tr": Vector3(-22, 8, 0), "ark": 50.0, "head": Vector3(-10, -20, 0)}), 0.3)
		"prep":
			if enter:
				_commit(a, d)
				d["yaw_to"] = _face_space(a, d, 3.6)
				a.play("danca", {"blend": 0.25})
			a.rotation_degrees = Vector3(0, _yaw_to(d, float(d["yaw_to"]), dt, 6.0), 0)
		"pad":
			var T := float(e["T"])
			var u := clampf(p.tt / T, 0.0, 1.0)
			var c := str(e["c"])
			var lv := int(e["lvl"]) + 1
			if enter:
				d["yaw0"] = float(d.get("yaw", 0.0))
				match c:
					"arab":
						var cl := "arabesque" if lv < 3 else "equilibrio"
						a.play(cl, {"blend": 0.25, "loop": false, "speed": Clips.length(cl) / T})
					"passos":
						a.play("danca", {"blend": 0.2})
					"estrela":
						a.play("estrela", {"blend": 0.15, "loop": false, "speed": Clips.length("estrela") / T, "root": true})
					"giro":
						a.play("salto_giro", {"blend": 0.15, "loop": false, "speed": Clips.length("salto_giro") / T, "root": true})
			match c:
				"pivo":
					var ang := 360.0 * lv * smoothstep(0.08, 0.92, u)
					a.rotation_degrees = Vector3(0, float(d["yaw0"]) + ang, 0)
					a.set_rig(_spin_rig(a, lv >= 3), 0.2)
				"jete":
					var cyc := mini(lv, 2)
					var uc := fposmod(u * cyc, 1.0) if u < 1.0 else 1.0
					var q := Vector2(a.position.x, a.position.z)
					if maxf(absf(q.x), absf(q.y)) > 4.6:
						d["yaw"] = rad_to_deg(lerp_angle(deg_to_rad(float(d["yaw"])), atan2(-q.x, -q.y), 1.0 - exp(-dt * 3.0)))
					a.rotation_degrees = Vector3(0, float(d["yaw"]) + (360.0 * smoothstep(0.5, 0.95, uc) if lv == 3 and u > 0.5 else 0.0), 0)
					var fw := Vector3(sin(deg_to_rad(float(d["yaw"]))), 0, cos(deg_to_rad(float(d["yaw"]))))
					a.position += fw * 3.0 * dt
					if uc < 0.42:
						a.run_at(3.6)
					else:
						if a.mode != 0 or a.clip != "grand_jete":
							a.play("grand_jete", {"blend": 0.08, "speed": 0.0, "loop": false})
						a.clip_t = 0.1 + 0.66 * (uc - 0.42) / 0.58
			match str(e["pad"]):
				"esp":
					off = Vector3(cos(tau), sin(tau), 0) * 0.2
				"ser":
					hand += Vector3(sin(t * 1.1) * 0.22, 0, 0)
					off = Vector3(0.04 * cos(tau), sin(tau) * 0.3, 0)
				"cir":
					hand = Vector3(-0.18, k + 0.5, 0.26)
					off = Vector3(cos(tau), sin(tau), 0) * 0.55
			if p.knot > 0.0:
				off = Vector3(sin(t * 31.0), cos(t * 27.0), 0) * 0.07
		"carga":
			if enter:
				_commit(a, d)
			var c := minf(p.charge, 1.2)
			a.set_rig(_stand(a, 0.3 * c, {"al": Vector3(30, 60, 0), "ar": Vector3(-30, 20, 0), "spine": Vector3(10 * c, -20 * c, 0)}), 0.2)
			hand = Vector3(-0.4, k * lerpf(1.0, 0.55, c), lerpf(0.2, -0.3, c))
			off = Vector3.ZERO
		"voa":
			var Tf := float(e["Tf"])
			var u := p.fl_t / Tf
			var rol := int(e["rol"])
			if enter:
				rb.free = true
				rb.p0 = a.palm(1)
				rb.apex = 0.7 * G * Tf * Tf / 8.0
				d["yaw0"] = float(d.get("yaw", 0.0))
				d["rolled"] = 0
				if rol > 0:
					a.play("rolamento", {"blend": 0.12, "loop": false, "speed": Clips.length("rolamento") * rol / (Tf - 0.35), "root": true})
			use_ik = u > 0.8
			hand = Vector3(-0.22, k + 0.78, 0.18)
			off = Vector3.ZERO
			if rol == 0:
				a.rotation_degrees = Vector3(0, float(d["yaw0"]) + 360.0 * smoothstep(0.1, 0.8, u), 0)
				a.set_rig(_spin_rig(a, false), 0.15)
			elif a.mode == 0 and a.clip == "rolamento" and a.is_done():
				_commit(a, d)
				d["rolled"] = int(d["rolled"]) + 1
				if int(d["rolled"]) < rol:
					d["yaw"] = float(d["yaw"]) + 180.0
					a.rotation_degrees = Vector3(0, float(d["yaw"]), 0)
					a.play("rolamento", {"blend": 0.1, "loop": false, "speed": Clips.length("rolamento") * rol / (Tf - 0.35), "root": true})
				else:
					a.play("parado", {"blend": 0.2})
		"perde":
			var tq := p.tt
			if enter:
				_commit(a, d)
				d["fpos"] = a.position + a.basis.x * -1.5 + a.basis.z * 0.6
				d["from"] = a.position
			var fpos: Vector3 = d["fpos"]
			use_ik = false
			if tq < 0.5:
				if a.clip != "parado" or a.mode != 0:
					a.play("parado", {"blend": 0.2})
			elif tq < 1.9:
				var w := smoothstep(0.5, 1.9, tq)
				var fr: Vector3 = d["from"]
				a.position = fr.lerp(fpos - (fpos - fr).normalized() * 0.45, w)
				d["yaw"] = rad_to_deg(atan2(fpos.x - fr.x, fpos.z - fr.z))
				a.rotation_degrees = Vector3(0, float(d["yaw"]), 0)
				a.run_at(1.5)
			else:
				if a.clip != "pegar" or a.mode != 0:
					a.play("pegar", {"blend": 0.15, "loop": false})
				if tq > 2.35:
					rb.free = false
		"pos":
			if rb.free and str(d.get("st", "")) == "voa":
				rb.free = false
		"fim":
			use_ik = false
			if not d.has("fim"):
				d["fim"] = 1
				_commit(a, d)
				a.play_keys([[0.0, {"hip": Vector3(0, k, 0), "al": Vector3(30, 20, 0), "ar": Vector3(30, 20, 0), "fl": Vector3(0.09, 0.085, 0), "fr": Vector3(-0.09, 0.085, 0)}],
					[0.9, {"hip": Vector3(0, k * 0.62, -0.05), "spine": Vector3(-14, 25, 0), "head": Vector3(-14, 0, 0), "al": Vector3(60, 60, 0), "ar": Vector3(168, 24, 0), "el": 8.0, "er": 8.0, "fl": Vector3(0.12, 0.085, 0.34), "fr": Vector3(-0.12, 0.14, -0.42), "frf": Vector3(0, -0.7, 0.7)}],
					[6.0, {"hip": Vector3(0, k * 0.60, -0.05), "spine": Vector3(-18, 28, 0), "head": Vector3(-18, 0, 0), "al": Vector3(70, 70, 0), "ar": Vector3(172, 20, 0), "el": 5.0, "er": 5.0, "fl": Vector3(0.12, 0.085, 0.34), "fr": Vector3(-0.12, 0.14, -0.42), "frf": Vector3(0, -0.7, 0.7)}]], {"blend": 0.3})
	if use_ik and not rb.free or (p.st == "voa" and use_ik):
		a.ik = {"mao_d": {"pos": hand + off, "w": 1.0}}
	else:
		a.ik = {}
	d["out"] = (Mount.world(a).basis * (off + Vector3(0, 0.05, 0.12))).normalized()


func _ribbon(v: View, dt: float) -> void:
	var rb := v.rib
	var a := v.a
	var p := v.p
	var tip: Vector3
	if rb.free:
		if p.st == "voa":
			var Tf := float(p.e["Tf"])
			var u := p.fl_t / Tf
			var uc := minf(u, 1.0)
			var tgt := a.palm(1)
			var pos := rb.p0.lerp(tgt, uc) + Vector3(0, rb.apex * 4.0 * uc * (1.0 - uc), 0)
			if u > 1.0:
				var tb := (u - 1.0) * Tf
				pos = tgt + Vector3(-1.2, 0, 0.5) * tb * 3.0 + Vector3(0, -4.0 * tb - 4.9 * tb * tb, 0)
				pos.y = maxf(pos.y, FLOOR_Y + 0.02)
			rb.stick.position = pos
			rb.stick.rotation.x += dt * 9.0
		else:
			var fp: Vector3 = v.d.get("fpos", rb.stick.position)
			rb.stick.position = rb.stick.position.lerp(Vector3(fp.x, FLOOR_Y + 0.02, fp.z), 1.0 - exp(-dt * 7.0))
			rb.stick.rotation = Vector3(0.02, rb.stick.rotation.y, 0)
		tip = rb.stick.position + rb.stick.basis.z * 0.5
	else:
		var h := a.palm(1)
		var fore := (h - a.bone_pos(Bn.ANTEBRACO_D)).normalized()
		var ow: Vector3 = v.d.get("out", Vector3.UP)
		var dd := (fore * 0.55 + ow * 0.75).normalized()
		var up := Vector3.UP if absf(dd.y) < 0.95 else Vector3.RIGHT
		var x := up.cross(dd).normalized()
		rb.stick.transform = Transform3D(Basis(x, dd.cross(x), dd), h)
		a.grip[1] = 1.0
		tip = h + dd * 0.5
	var sl := rb.seg * (0.4 if p.knot > 0.0 else 1.0)
	var grav := Vector3(0, -2.4, 0)
	var n := rb.pts.size()
	for i in n:
		var q := rb.pts[i]
		var vel := (q - rb.prev[i]) * 0.965
		rb.prev[i] = q
		rb.pts[i] = q + vel + grav * dt * dt
	for it in 3:
		rb.pts[0] = tip
		for i in range(1, n):
			var dl := rb.pts[i] - rb.pts[i - 1]
			var l := dl.length()
			if l > sl:
				var c := dl * ((l - sl) / l)
				if i == 1:
					rb.pts[i] -= c
				else:
					rb.pts[i] -= c * 0.72
					rb.pts[i - 1] += c * 0.28
	for i in n:
		rb.pts[i].y = maxf(rb.pts[i].y, FLOOR_Y + 0.02)
	if not Sport.draw_anim:
		return
	rb.mesh.clear_surfaces()
	rb.mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in n:
		var dl := (rb.pts[mini(i + 1, n - 1)] - rb.pts[maxi(i - 1, 0)]).normalized()
		var sd := dl.cross((cam.position - rb.pts[i]).normalized())
		sd = (sd.normalized() if sd.length() > 0.01 else Vector3.UP).lerp(Vector3.UP, 0.4).normalized() * 0.03
		var col := Hud.CORAL.lerp(Hud.GOLD, float(i) / n) if i % 12 < 9 else Color.WHITE
		for s: float in [-1.0, 1.0]:
			rb.mesh.surface_set_color(col)
			rb.mesh.surface_set_normal(Vector3.UP)
			rb.mesh.surface_add_vertex(rb.pts[i] + sd * s)
	rb.mesh.surface_end()


# ------------------------------------------------------------------ nado artístico

func _slot(i: int, f: int) -> Vector3:
	var n := team.size()
	var q: Vector3
	match f % 4:
		0:
			# Distribui os postos da roda da esquerda para a direita,
			# na mesma ordem da borda, sem cruzar as rotas de mergulho.
			var setor: int = [4, 3, 5, 2, 6, 1, 7, 0][i]
			var an := TAU * setor / n
			q = Vector3(cos(an) * 2.6, 0, sin(an) * 2.6)
		1:
			q = Vector3((i % 4 - 1.5) * 1.7 + (0.85 if i >= 4 else 0.0), 0, -1.1 if i < 4 else 1.1)
		2:
			var s := -1.0 if i % 2 == 0 else 1.0
			q = Vector3(s * (0.6 + (i / 2) * 1.15), 0, 2.0 - (i / 2) * 1.35)
		_:
			q = Vector3((i - 3.5) * 1.35, 0, sin(i * 0.9) * 0.4)
	return PC + q


func _d_nado(v: View, dt: float) -> void:
	var p := v.p
	var e := p.e
	var d := v.d
	if not d.has("ps"):
		var ps0: Array = []
		for i in team.size():
			ps0.append(_slot(i, 0))
		d["ps"] = ps0
	var ps: Array = d["ps"]
	var enter := str(d.get("st", "")) != p.st
	var f := maxi(p.i, 0) if p.st != "fim" else 0
	var flyer := 3
	if p.st == "voa" and enter:
		water.bate(Vector3(PC.x, -0.12, PC.z), 0.9, 0.5)
		Sfx.play("mergulho", 0.4)
		for i in team.size():
			if i != flyer:
				Fx.at(fxs[i], ps[i] + Vector3(0, -0.05, 0))
	if p.st == "pos" and enter and str(d.get("st", "")) == "voa":
		water.bate(Vector3(PC.x, -0.12, PC.z), 0.8, 0.45)
		Fx.at(fxs[flyer], PC + Vector3(0, -0.05, 0))
		Sfx.play("mergulho_limpo" if p.fl_ok != 0 else "mergulho", 0.5)
	for i in team.size():
		var a := team[i]
		var k := a.hip_h
		if p.st == "ini":
			_nado_entry(a, i, p.tt * ENTRADA_NADO / 3.0 - i * 0.07, d)
			continue
		var lg := p.lag(i)
		var bt := (t - lg) * PI * 1.7
		var base := R({"hip": Vector3(0, -0.52 + 0.03 * sin(bt + i), 0), "spine": Vector3(-4, 0, 0), "head": Vector3(-10, 0, 0), "al": Vector3(35, 60, 0), "ar": Vector3(35, 60, 0), "el": 60.0, "er": 60.0,
			"tl": Vector3(65, 30, 0), "tr": Vector3(65, 30, 0), "kl": 80.0 + 30 * sin(t * 9 + i), "kr": 80.0 - 30 * sin(t * 9 + i), "alk": 20.0, "ark": 20.0})
		var r := base
		var tgt := _slot(i, f)
		var yw := 0.0
		var yoff := -0.16
		match p.st:
			"rit":
				var c := str(e["c"])
				var L := float(e["L"])
				var u := clampf((p.tt - lg) / L, 0.0, 1.0)
				var ee := smoothstep(0.0, 0.2, u) * (1.0 - smoothstep(0.82, 1.0, u))
				if int(e.get("giro", 0)) == 1 and c == "estrela_n":
					var q := tgt - PC
					var an := deg_to_rad(120.0) * smoothstep(0.25, 0.9, u)
					tgt = PC + Vector3(q.x * cos(an) - q.z * sin(an), 0, q.x * sin(an) + q.z * cos(an))
				if c == "bracos":
					var s := sin(bt)
					r = base.duplicate()
					r["al"] = Vector3(120 + 50 * s, 25 + 20 * s, 0)
					r["ar"] = Vector3(120 - 50 * s, 25 + 20 * s, 0)
					r["el"] = 20.0 + 20 * absf(s)
					r["er"] = 20.0 + 20 * absf(s)
					r["head"] = Vector3(-10, 20 * s, 0)
					r["hip"] = Vector3(0, -0.42 + 0.05 * sin(bt * 2.0), 0)
				elif c in ["vertical", "espacate"]:
					var open := sin(clampf((u - 0.3) / 0.45, 0, 1) * PI) if c == "espacate" else 0.0
					var bend := sin(clampf((u - 0.35) / 0.3, 0, 1) * PI) if c == "vertical" else 0.0
					var inv := R({"hip": Vector3(0, -0.10, 0), "rot": Vector3(180, 0, 0), "spine": Vector3(-4, 0, 0), "al": Vector3(20, 50, 0), "ar": Vector3(20, 50, 0), "el": 60.0, "er": 60.0,
						"tl": Vector3(86 * open, 0, 0), "tr": Vector3(-72 * open + 50 * bend, 0, 0), "kl": 0.0, "kr": 95.0 * bend, "alk": 60.0, "ark": 60.0})
					r = Moves.mix(base, inv, ee)
					if int(e.get("giro", 0)) == 1:
						yw = 360.0 * smoothstep(0.45, 0.85, u)
				else:
					var leg := clampf(sin(bt * 0.5) * 1.4, 0, 1) if (c == "bale" or int(e.get("bale", 0)) == 1) else 0.0
					var star := c == "estrela_n"
					var back := R({"hip": Vector3(0, -0.16, 0), "rot": Vector3(-88, 0, 0), "spine": Vector3(-4, 0, 0), "head": Vector3(6, 0, 0), "al": Vector3(170 if star else 20, 30 if star else 40, 0), "ar": Vector3(170 if star else 20, 30 if star else 40, 0), "el": 6.0, "er": 6.0,
						"tl": Vector3(88 * leg, 28.0 if star else 2.0, 0), "tr": Vector3(0, 28.0 if star else 2.0, 0), "kl": 0.0, "kr": 0.0, "alk": 60.0, "ark": 60.0})
					r = Moves.mix(base, back, ee)
					if star:
						# cabeças para o centro
						var cur0: Vector3 = ps[i]
						yw = lerpf(0.0, wrapf(rad_to_deg(atan2(cur0.x - PC.x, cur0.z - PC.z)), -180.0, 180.0), ee)
			"carga", "voa":
				var c := minf(p.charge, 1.1)
				if i == flyer:
					tgt = PC
				else:
					var an := TAU * i / team.size()
					tgt = PC + Vector3(cos(an), 0, sin(an)) * 0.85
				if p.st == "carga":
					if i == flyer:
						r = Moves.mix(base, TUCK, 0.7)
						r["hip"] = Vector3(0, -0.75 + 0.6 * c, 0)
					else:
						r = base.duplicate()
						r["hip"] = Vector3(0, -0.52 - 0.5 * c, 0)
						r["al"] = Vector3(60, 20, 0)
						r["ar"] = Vector3(60, 20, 0)
						yw = rad_to_deg(atan2(PC.x - tgt.x, PC.z - tgt.z))
				else:
					var w := clampf(p.fl_t / float(e["Tf"]), 0.0, 1.0)
					if i == flyer:
						var hh := float(e["h"]) * float(e.get("hk", 1.0))
						yoff = 0.25 + hh * 4.0 * w * (1.0 - w) - 0.9 * smoothstep(0.85, 1.0, w)
						var open := R({"hip": Vector3.ZERO, "al": Vector3(20, 110, 0), "ar": Vector3(20, 110, 0), "el": 3.0, "er": 3.0, "tl": Vector3(0, 28, 0), "tr": Vector3(0, 28, 0), "kl": 0.0, "kr": 0.0, "alk": 55.0, "ark": 55.0, "spine": Vector3(-10, 0, 0)})
						d["op"] = move_toward(float(d.get("op", 0.0)), 1.0 if p.fl_ok != 0 or not e.has("rot") else 0.0, dt * 8.0)
						r = Moves.mix(TUCK if e.has("rot") else Air_open(), open, float(d["op"]))
						r["rot"] = Vector3(-float(e.get("rot", 0.0)) * smoothstep(0.05, 0.9, w), 0, 0)
						r["roll"] = float(e.get("tw", 0.0)) * smoothstep(0.1, 0.9, w)
					else:
						var up := 1.0 - smoothstep(0.0, 0.4, w)
						r = base.duplicate()
						r["hip"] = Vector3(0, -0.52 + 0.5 * up, 0)
						r["al"] = Vector3(lerpf(35, 176, up), lerpf(60, 8, up), 0)
						r["ar"] = r["al"]
						r["el"] = lerpf(60.0, 4.0, up)
						r["er"] = r["el"]
						yw = rad_to_deg(atan2(PC.x - tgt.x, PC.z - tgt.z))
			"fim":
				var w := smoothstep(0.0, 0.6, p.tt)
				r = base.duplicate()
				r["hip"] = Vector3(0, -0.52 + 0.24 * w, 0)
				r["al"] = Vector3(lerpf(35, 172, w), 14, 0)
				r["ar"] = Vector3(35, lerpf(60, 95, w), 0)
				r["el"] = 6.0
				r["er"] = 6.0
				r["head"] = Vector3(-18 * w, 0, 0)
		if p.st != "voa" or i != flyer:
			d["op"] = 0.0 if i == flyer else d.get("op", 0.0)
		var cur: Vector3 = ps[i]
		cur = cur.move_toward(tgt, dt * 2.4)
		ps[i] = cur
		a.position = cur + Vector3(0, yoff, 0)
		a.rotation_degrees = Vector3(0, yw, 0)
		a.set_rig(r, 0.12)
		if Sport.draw_anim:
			water.nadador(Vector3(cur.x, -0.12, cur.z), Vector3(sin(t * 1.3 + i), 0, cos(t * 1.3 + i)) * 0.5, 0.5, 0.25)


## Entrada: saudação na borda, mergulho e nado até a formação.
func _nado_entry(a: Athlete, i: int, tl: float, d: Dictionary) -> void:
	var k := a.hip_h
	var dk := _deck(i)
	var ent := Vector3(dk.x * 0.8, -0.35, -9.7)
	var sl := _slot(i, 0)
	a.rotation_degrees = Vector3.ZERO
	if tl < 1.0:
		var w := smoothstep(0.2, 0.7, tl)
		a.position = dk
		a.set_rig(_stand(a, 0.35 * smoothstep(0.75, 1.0, tl), {"al": Vector3(lerpf(5, 176, w), 10, 0), "ar": Vector3(lerpf(5, 176, w), 10, 0), "el": 3.0, "er": 3.0}), 0.25)
	elif tl < 1.75:
		var w := (tl - 1.0) / 0.75
		var r := Air_open()
		r["rot"] = Vector3(lerpf(15, 135, w), 0, 0)
		a.position = (dk + Vector3(0, k, 0)).lerp(ent, w) + Vector3(0, 0.6 * sin(w * PI), 0)
		a.set_rig(r, 0.08)
	else:
		if not d.has("sp%d" % i):
			d["sp%d" % i] = 1
			Fx.at(fxs[i], Vector3(ent.x, -0.05, ent.z))
			water.bate(Vector3(ent.x, -0.12, ent.z), 0.6, 0.3)
			if i == 0:
				Sfx.play("mergulho_limpo", 0.5)
		var w := smoothstep(1.75, ENTRADA_NADO - i * 0.07 - 0.08, tl)
		var gl := Air_open()
		gl["rot"] = Vector3(88, 0, 0)
		var base := R({"hip": Vector3(0, -0.52, 0), "spine": Vector3(-4, 0, 0), "head": Vector3(-10, 0, 0), "al": Vector3(35, 60, 0), "ar": Vector3(35, 60, 0), "el": 60.0, "er": 60.0, "tl": Vector3(65, 30, 0), "tr": Vector3(65, 30, 0), "kl": 80.0, "kr": 80.0, "alk": 20.0, "ark": 20.0})
		a.position = ent.lerp(sl + Vector3(0, -0.16, 0), w)
		a.rotation_degrees = Vector3(0, rad_to_deg(atan2(sl.x - ent.x, sl.z - ent.z)) * (1.0 - smoothstep(0.7, 1.0, w)), 0)
		a.set_rig(Moves.mix(gl, base, smoothstep(0.65, 1.0, w)), 0.1)
		if Sport.draw_anim:
			water.nadador(Vector3(a.position.x, -0.12, a.position.z), Vector3(0, 0, 1), 1.0, 0.3)


# ------------------------------------------------------------------ câmera

func _cams(_dt: float) -> void:
	var v := rv_v if (mode == "monta" and rv_v != null) else me_v
	if v == null or v.p == null:
		if kind == "nado":
			cam.to(Vector3(-4.0, 2.0, -5.5), Vector3(0, 0.9, -12.0), 44, 2.0)
		return
	var a := v.a
	var p := v.p
	if mode == "nota" and kind != "nado":
		var q := a.global_position
		q.y = (a.bone_pos(Bn.CABECA).y if Sport.draw_anim else q.y + 0.6) - 0.5
		cam.to(q + a.global_basis.z * 3.4 + a.global_basis.x * 1.2 + Vector3(0, 0.3, 0), q, 34, 2.5)
		return
	match kind:
		"nado":
			if p.st == "ini":
				cam.to(Vector3(-5.0, 2.3, -2.5), Vector3(0, 0.5, -10.0), 44, 2.5)
			elif p.st in ["carga", "voa"]:
				cam.to(PC + Vector3(3.8, 1.5, 6.4), PC + Vector3(0, 0.9, 0), 38, 2.5)
			else:
				var o: Vector3 = [Vector3(-3.5, 2.6, 7.0), Vector3(4.5, 1.9, 6.4), Vector3(0.5, 5.5, 6.0)][maxi(p.i, 0) % 3]
				cam.to(PC + o, PC + Vector3(0, 0.15, 0), 36, 1.6)
		"barra", "paralelas":
			var q := a.position
			if p.st in ["saida", "pousa", "fim"]:
				cam.to(Vector3(5.6, 2.0, -2.2), Vector3(0, lerpf(1.6, q.y, 0.5), lerpf(-1.2, q.z, 0.8)), 46, 5.0)
			else:
				cam.to(Vector3(5.9, 2.3, 2.6), Vector3(0, lerpf(2.5 if kind == "barra" else 2.2, q.y, 0.28), 0.0 if kind == "barra" else 0.7), 40 if kind == "barra" else 44, 3.0)
		"trave":
			var q := Vector3(0, 1.0, a.position.z)
			cam.to(q + Vector3(3.2, 1.0, 3.6), q + Vector3(0, 0.8, 0), 36, 3.2)
		"argolas", "cavalo", "simetricas":
			mod.call("camera", self, v, cam)
		_:
			var h := a.pose.hip * a.hip_h if (a.root_motion and a.mode == 0) else Vector3.ZERO
			var q := a.position + a.basis * Vector3(h.x, 0, h.z)
			q.y = 0.1
			var o := Vector3(4.2, 1.5, 4.2)
			if p.i >= 0 and p.i % 2 == 1:
				o = Vector3(-4.4, 1.5, 5.0)
			if p.st == "voa":
				# lançamento: o quadro abre para o aparelho lá em cima caber
				cam.to(q + o * 1.45, q + Vector3(0, 1.9, 0), 50, 2.6)
				return
			var acro := kind == "solo" and not p.e.is_empty() and str(p.e["t"]) == "acro"
			cam.to(q + o * (1.45 if acro else 1.0), q + Vector3(0, 0.74 if mod != null else 1.0, 0), 35 if mod != null else 33 if kind != "fita" else 38, 3.2)


## Na montagem, a rival fica à direita do painel.
func _cam_side() -> void:
	if mode == "monta" and rv_v != null:
		var f := (cam.at - cam.pos).normalized()
		cam.at += f.cross(Vector3.UP).normalized() * -1.5


func _chase() -> Array:
	if ath.is_empty() or phase == "intro":
		return []
	var v := rv_v if (mode == "monta" and rv_v != null) else me_v
	var a := v.a
	return [a.global_position, a.global_rotation.y, 4.2, 2.3]


# ------------------------------------------------------------------ painéis

func _hud(h: Hud) -> void:
	if phase == "fim":
		if pt > 1.2:
			h.board(str(ev["prova"]), results)
		return
	if phase != "play":
		return
	match mode:
		"monta":
			_hud_monta(h)
		"serie":
			_hud_serie(h)
		"nota":
			_hud_nota(h)


func _hud_monta(h: Hud) -> void:
	var sl: Array = GymPerf.slots(kind)
	var x := 48.0
	var y := 150.0
	var w := 640.0
	var ab: Array = _abertos()
	h.rect(Rect2(x, y - 62, w, 76 + ab.size() * 64 + 70), Color(Hud.NAVY, 0.9), 14)
	h.text(Vector2(x + 24, y - 30), "MONTE A SÉRIE", 34, Hud.GOLD, "destaque", -1)
	h.text(Vector2(x + w - 24, y - 30), "mais valor, mais risco", 20, Hud.DIM, "texto_forte", 1)
	for j in ab.size():
		var n: int = ab[j]
		var o: Array = sl[n][2][int(picks[n])]
		var ry := y + 14 + j * 64
		if n == sel:
			h.rect(Rect2(x + 10, ry - 4, w - 20, 58), Color(Hud.TEAL, 0.28), 8)
			h.arrow(Vector2(x + 28, ry + 38), "◀", 9, Hud.WHITE if int(picks[n]) > 0 else Color(1, 1, 1, 0.25))
			h.arrow(Vector2(x + w - 150, ry + 38), "▶", 9, Hud.WHITE if int(picks[n]) < 2 else Color(1, 1, 1, 0.25))
		h.text(Vector2(x + 46, ry + 12), str(sl[n][0]).to_upper(), 18, Hud.DIM, "texto_forte", -1)
		h.text(Vector2(x + 46, ry + 38), str(o[0]), 24, Hud.WHITE, "texto_forte", -1, 0, w - 220)
		h.text(Vector2(x + w - 96, ry + 26), "+" + Sport.num(float(o[1]), 1), 30, Hud.GOLD, "numero", 0)
		for k in 3:
			h.draw_circle(Vector2(x + w - 52 + k * 16, ry + 26), 6, Hud.CORAL if k <= int(picks[n]) else Color(1, 1, 1, 0.18))
	var yb := y + 14 + ab.size() * 64 + 14
	h.text(Vector2(x + 24, yb + 16), "NOTA D DE PARTIDA", 20, Hud.DIM, "texto_forte", -1)
	h.text(Vector2(x + w - 24, yb + 16), Sport.num(GymPerf.d_of(kind, picks, curta), 1), 40, Hud.GOLD, "numero", 1)
	h.hint("{up}{down} grupo  ·  {left}{right} elemento  ·  {a} começar", h.H - 50, 24)
	if rv_v != null:
		var done := rivals.has(rv)
		h.name_card(people[rv], Sport.num(float(rivals[rv]["tot"]), 3) if done else "", "NOTA A BATER" if done else "NO APARELHO · %s" % str(rv_v.p.e.get("n", "apresentação")), h.W - 560.0, 60.0)


func _hud_hold(h: Hud, g: Dictionary, label: String) -> void:
	var H := float(g["H"])
	var full := H + 0.32
	var wf := float(g["wf"]) * (1.0 - 0.3 * minf(1.0, absf(float(g["e1"])) / 0.2))
	var c := H / full
	var r := Rect2(h.W * 0.5 - 300, h.H - 150, 600, 26)
	var good: float = GymPerf.TH[1] * me_v.p.margin(1) * wf / full
	var exact: float = GymPerf.TH[0] * me_v.p.margin(0) * wf / full
	h.bar(r, float(g["h"]) / full, Hud.TEAL, Vector2(c - good, c + good), Vector2(c - exact, c + exact), label)


func _hud_serie(h: Hud) -> void:
	var p := me_v.p
	var e := p.e
	h.name_card(P(), "", str(e.get("n", "Apresentação")), 48.0, 60.0)
	h.clock(Sport.num(p.e_score(), 2), "EXECUÇÃO")
	h.clock(Sport.num(p.d_score(), 1), "NOTA D", h.W - 250.0)
	for n in p.E.size():
		var x: Dictionary = p.E[n]
		var col := Color(1, 1, 1, 0.2)
		if n == p.i:
			col = Hud.GOLD
		elif n < p.i:
			col = Hud.TEAL if bool(x["ok"]) else Hud.CORAL
		h.rect(Rect2(52.0 + n * 46, 136, 40, 10), col, 4)
	if last_ded_t < 1.8:
		h.text(Vector2(h.W * 0.5, h.H * 0.3 - 20 * minf(last_ded_t * 4.0, 1.0)), "-%s  %s" % [Sport.num(last_ded_v, 1), last_ded.to_upper()], 30, Color(Hud.CORAL, clampf(2.2 - last_ded_t * 1.3, 0.0, 1.0)), "destaque", 0, 6)
	var g := p.g
	var gest := not g.is_empty() and int(g["ph"]) < 2 and p.st == "gesto"
	if gest:
		if int(g["ph"]) == 0:
			h.ring(1.0 - (float(g["app"]) - float(g["t"])) / 1.1, absf(float(g["t"]) - float(g["app"])) < 0.07 * wk, "a", "IMPULSO!")
			if kind == "solo" and str(e["t"]) == "acro":
				h.bar(Rect2(h.W * 0.5 - 260, h.H - 150, 520, 22), p.pot, Hud.TEAL, Vector2(0.45, 0.9), Vector2(0.6, 0.78), "VELOCIDADE DA CORRIDA")
				h.hint("{up}{down} velocidade: mais altura, mais risco de sair da área  ·  {a} quando o anel fechar", h.H - 50, 22)
			else:
				h.hint("{a} quando o anel fechar, e continue segurando", h.H - 50, 24)
		elif str(g["mode"]) == "salto":
			var ab := float(g.get("ab", 0.0))
			h.bar(Rect2(h.W * 0.5 - 260, h.H - 150, 520, 24), ab / 205.0, Hud.TEAL, Vector2(165.0 / 205.0, 1.0), Vector2(174.0 / 205.0, 190.0 / 205.0), "ABERTURA DAS PERNAS")
			h.hint("Segure {a} até 180 graus e solte a tempo de fechar antes do chão", h.H - 50, 24)
		else:
			_hud_hold(h, g, "VOLTAS")
			h.hint("Segure {a} girando  ·  {left}{right} equilibra  ·  solte no verde", h.H - 50, 24)
			if kind == "solo":
				_hud_eq(h, p)
	if p.st in ["voo", "saida"] and p.voo != null:
		_hud_voo(h, p)
	elif p.st == "pousa":
		_hud_pousa(h, p)
	if mod != null:
		mod.call("painel", self, h, p)
	match kind:
		"trave":
			if p.st in ["espera", "pose", "firma", "gesto"]:
				_hud_eq(h, p)
			if p.st == "espera":
				h.hint("{left}{right} equilibra  ·  {a} logo depois da chegada liga os elementos: %s" % str(e.get("n", "")), h.H - 50, 24)
			elif p.st == "pose":
				h.text(Vector2(h.W * 0.5, h.H - 150), "SEGURE O EQUILÍBRIO  %s s" % Sport.num(maxf(0.0, float(e["T"]) - p.tt), 1), 30, Hud.GOLD, "destaque", 0, 6)
				h.hint("{left}{right} equilibra", h.H - 50, 24)
			elif p.st == "queda":
				h.text(Vector2(h.W * 0.5, h.H - 150), "QUEDA: 1 PONTO A MENOS", 30, Hud.CORAL, "destaque", 0, 6)
		"barra", "paralelas":
			_hud_bars(h, p)
		"fita":
			_hud_fita(h, p)
		"nado":
			_hud_nado(h, p)


func _arc(h: Hud, c: Vector2, rad: float, f0: float, f1: float, col: Color, w: float) -> void:
	h.draw_arc(c, rad, PI * 0.5 - deg_to_rad(f1), PI * 0.5 - deg_to_rad(f0), 24, col, w, true)


## Equilíbrio lateral: a bola é o centro do corpo.
func _hud_eq(h: Hud, p: GymPerf, txt := "EQUILÍBRIO", y := 232.0) -> void:
	var r := Rect2(h.W * 0.5 - 220, h.H - y, 440, 16)
	h.rect(r.grow(5), Color(Hud.NAVY, 0.85), 9)
	h.rect(Rect2(r.position.x + 79, r.position.y, 282, 16), Color(Hud.TEAL, 0.5), 4)
	h.draw_circle(Vector2(h.W * 0.5 + clampf(p.lean, -1, 1) * 215, r.position.y + 8), 13, Color.WHITE if absf(p.lean) < 0.64 else Hud.CORAL, true, -1, true)
	h.text(Vector2(h.W * 0.5, h.H - y - 22), txt, 20, Hud.WHITE, "destaque", 0, 5)


## No ar: onde o corpo vai chegar se abrir agora. Zero é em pé.
func _hud_voo(h: Hud, p: GymPerf) -> void:
	var m := p.voo
	var cx := h.W * 0.5
	var falta := m.twn > 0.0 and m.proj_tw() < -20.0
	var r := Rect2(cx - 300, h.H - 156, 600, 26)
	var tl := p.tol()
	var amp := 220.0
	var u := clampf(0.5 + m.proj() / (2.0 * amp), 0.0, 1.0)
	h.rect(r.grow(6), Color(Hud.NAVY, 0.88), 10)
	h.rect(Rect2(cx - 300.0 * tl / amp, r.position.y, 600.0 * tl / amp, 26), Color(Hud.TEAL, 0.45), 4)
	h.rect(Rect2(cx - 300.0 * tl * 0.35 / amp, r.position.y, 600.0 * tl * 0.35 / amp, 26), Hud.GOLD, 4)
	h.draw_circle(Vector2(r.position.x + 600.0 * u, r.position.y + 13), 15, Color.WHITE, true, -1, true)
	h.text(Vector2(cx - 300, h.H - 180), "FALTA GIRO", 18, Hud.DIM, "texto_forte", -1, 4)
	h.text(Vector2(cx, h.H - 180), "GIRO DO MORTAL", 22, Hud.WHITE, "destaque", 0, 5)
	h.text(Vector2(cx + 300, h.H - 180), "GIRO DEMAIS", 18, Hud.DIM, "texto_forte", 1, 4)
	if m.twn > 0.0:
		var f := clampf((m.twn + m.proj_tw()) / m.twn, 0.0, 1.25) / 1.25
		h.bar(Rect2(cx - 180, h.H - 236, 360, 16), f, Hud.CORAL if falta else Hud.GOLD, Vector2(0.8 * (1.0 - 45.0 / m.twn), 0.8 * (1.0 + 45.0 / m.twn)), Vector2(-1, -1), "PIRUETA")
	if p.st == "voo" and kind in ["barra", "paralelas", "simetricas"]:
		h.ring(p.fl_t / m.T, absf(p.fl_t - m.T) < p.cw, "b", "AGARRA!")
		h.hint("{a} fecha o corpo até a bola chegar ao dourado  ·  {b} quando o anel fechar", h.H - 50, 23)
	elif falta:
		h.hint("Segure {left} ou {right} até encher a pirueta, depois {a} para girar", h.H - 50, 23)
	else:
		h.hint("Segure {a} para girar mais rápido  ·  solte quando a bola chegar ao dourado", h.H - 50, 23)


func _hud_pousa(h: Hud, p: GymPerf) -> void:
	if p.po.is_empty() or int(p.po["g"]) >= 3 or bool(p.po["fim"]):
		return
	var cx := h.W * 0.5
	var r := Rect2(cx - 220, h.H - 156, 440, 22)
	h.rect(r.grow(6), Color(Hud.NAVY, 0.88), 10)
	h.rect(Rect2(cx - 128, r.position.y, 256, 22), Color(Hud.TEAL, 0.5), 4)
	h.rect(Rect2(cx - 40, r.position.y, 80, 22), Hud.GOLD, 4)
	h.draw_circle(Vector2(cx + clampf(float(p.po["x"]) / 1.0, -1.0, 1.0) * 215.0, r.position.y + 11), 14, Color.WHITE, true, -1, true)
	h.text(Vector2(cx, h.H - 182), "CRAVE!", 26, Hud.GOLD, "destaque", 0, 6)
	h.hint("{left}{right} seguram o corpo no centro", h.H - 50, 24)


func _hud_bars(h: Hud, p: GymPerf) -> void:
	var e := p.e
	if p.st in ["giro", "pir"] and not e.is_empty():
		var c := Vector2(h.W * 0.5, h.H - 210)
		var rad := 78.0
		var ty := str(e["t"])
		var ac: float = {"larg": 130.0, "pir": 180.0, "troca": 116.0, "said": 110.0}[ty]
		var hw := 30.0 * minf(wk, 1.4)
		var ok := p.Em >= float(e["req"]) - 0.02
		_dial(h, c, rad, p.ang(), p.cp)
		_arc(h, c, rad, ac - hw, ac + hw, Color(Hud.GOLD, 0.9 if ok else 0.3), 12)
		var ad := deg_to_rad(ac)
		h.in_circle(c + Vector2(sin(ad), cos(ad)) * (rad + 34), "b", 20, Hud.GOLD if ok else Color(1, 1, 1, 0.3), 46)
		h.bar(Rect2(c.x + 150, c.y - 70, 22, 140), p.Em, Hud.TEAL, Vector2(float(e["req"]), 1.0), Vector2(-1, -1), "EMBALO")
		var act: String = {"larg": "solta", "pir": "faz a pirueta", "troca": "troca de barra", "said": "sai"}[ty]
		h.hint("{a} fecha o corpo embaixo e abre em cima: é o embalo  ·  {b} %s no dourado%s" % [act, "" if ok else " (falta embalo)"], h.H - 50, 23)
	elif p.st == "queda":
		h.text(Vector2(h.W * 0.5, h.H - 150), "QUEDA: 1 PONTO A MENOS", 30, Hud.CORAL, "destaque", 0, 6)


## Relógio do embalo: o ponteiro é o corpo; embaixo, o trecho em que fechar o corpo rende.
func _dial(h: Hud, c: Vector2, rad: float, graus: float, fecho: float) -> void:
	h.draw_circle(c, rad + 16, Color(Hud.NAVY, 0.8), true, -1, true)
	h.draw_arc(c, rad, 0, TAU, 48, Color(1, 1, 1, 0.16), 6, true)
	_arc(h, c, rad, -40.0, 40.0, Color(Hud.TEAL, 0.45), 10)
	_arc(h, c, rad, -16.0, 16.0, Hud.TEAL, 12)
	var av := deg_to_rad(graus)
	var o := Vector2(sin(av), cos(av))
	h.draw_line(c, c + o * (rad - 12) * lerpf(1.0, 0.6, fecho), Color(1, 1, 1, 0.6), lerpf(4.0, 9.0, fecho), true)
	h.draw_circle(c + o * rad, 11, Color.WHITE, true, -1, true)
	h.in_circle(c + Vector2(0, rad + 34), "a", 20, Hud.TEAL if fecho < 0.5 else Hud.WHITE, 46)


func _hud_fita(h: Hud, p: GymPerf) -> void:
	var e := p.e
	match p.st:
		"pad":
			var seq: Array = GymPerf.SEQ[str(e["pad"])]
			var n := seq.size()
			var cx := h.W * 0.5
			h.rect(Rect2(cx - 40.0 * n - 14, h.H - 250, 80.0 * n + 28, 76), Color(Hud.NAVY, 0.88), 12)
			for j in n:
				var on := j == p.seq_k % n
				var c := Vector2(cx + (j - (n - 1) * 0.5) * 80.0, h.H - 212)
				h.draw_circle(c, 30 if on else 24, Hud.GOLD if on else Color(1, 1, 1, 0.16), true, -1, true)
				h.arrow(c, {"left": "◀", "right": "▶", "up": "▲", "down": "▼"}[str(seq[j])], 15 if on else 12, Hud.NAVY if on else Hud.WHITE)
			var mx := 8.0
			h.bar(Rect2(cx - 260, h.H - 150, 520, 22), p.cad / mx, Hud.TEAL, Vector2(float(e["lo"]) / mx, float(e["hi"]) / mx), Vector2(-1, -1), "RITMO DA FITA · %s" % str(GymPerf.PAD_NAME[str(e["pad"])]))
			if p.knot > 0.0:
				h.text(Vector2(cx, h.H - 290), "NÓ NA FITA!", 30, Hud.CORAL, "destaque", 0, 6)
			h.hint("Repita as direções na ordem, no ritmo da faixa dourada: devagar a fita cai, depressa dá nó", h.H - 50, 22)
		"carga":
			var zw := 0.09 * p.margin(0) * float(e["wf"])
			var tz := float(e["tz"])
			h.bar(Rect2(h.W * 0.5 - 260, h.H - 150, 520, 22), p.charge / 1.25, Hud.TEAL, Vector2((tz - zw - 0.1) / 1.25, (tz + zw + 0.1) / 1.25), Vector2((tz - zw) / 1.25, (tz + zw) / 1.25), "FORÇA DO LANÇAMENTO")
			h.hint("Segure {a} e solte no verde", h.H - 50, 24)
		"voa":
			var Tf := float(e["Tf"])
			h.ring(1.0 - (Tf - p.fl_t) / 1.2, absf(p.fl_t - Tf) < p.cw, "a", "PEGA!")
			h.hint("{a} quando o anel fechar", h.H - 50, 24)
		"perde":
			h.text(Vector2(h.W * 0.5, h.H - 150), "PERDEU O APARELHO", 30, Hud.CORAL, "destaque", 0, 6)


func _hud_nado(h: Hud, p: GymPerf) -> void:
	var e := p.e
	h.bar(Rect2(h.W - 96, 190, 22, 190), p.sync, Hud.TEAL if p.sync > 0.5 else Hud.CORAL, Vector2(-1, -1), Vector2(-1, -1), "SINCRONIA")
	match p.st:
		"rit":
			if rh_view == null:
				rh_view = Rhythm.new(func(_i: int) -> Dictionary: return {}, func(_n: Dictionary, _q: float, _g: String) -> void: pass, 2.0)
			rh_view.freq = 2.0
			rh_view.pos = p.tt * 2.0
			rh_view.notes = []
			for n: Dictionary in p.notes:
				rh_view.notes.append({"b": float(n["t"]) * 2.0, "k": n["k"], "done": n["done"]})
			rh_view.last = p.last if p.last != "" else "bom"
			rh_view.last_t = p.last_t
			rh_view.last_err = p.last_err
			rh_view.streak = p.streak
			rh_view.perfect = 0.055 * p.margin(0)
			rh_view.draw(h, h.H - 110.0)
		"carga":
			var zw := 0.085 * p.margin(0) * float(e["wf"])
			var tz := float(e["tz"])
			h.bar(Rect2(h.W * 0.5 - 260, h.H - 150, 520, 22), p.charge / 1.25, Hud.TEAL, Vector2((tz - zw - 0.1) / 1.25, (tz + zw + 0.1) / 1.25), Vector2((tz - zw) / 1.25, (tz + zw) / 1.25), "FORÇA DA BASE")
			h.hint("Segure {a} enquanto a base afunda e solte no verde para lançar", h.H - 50, 24)
		"voa":
			var ap := float(e["Tf"]) * 0.5
			if p.fl_ok == 0:
				h.ring(p.fl_t / ap, absf(p.fl_t - ap) <= p.exact_catch(0.6), "a", "ABRE!")
			h.hint("{a} no ponto mais alto", h.H - 50, 24)


func _hud_nota(h: Hud) -> void:
	var p := me_v.p
	var cx := h.W * 0.5 - (100.0 if curta else 0.0)
	var y := h.H - 330.0
	h.rect(Rect2(cx - 380, y, 760, 250), Color(Hud.NAVY, 0.93), 16)
	h.flag(P()["pais"], Rect2(cx - 352, y + 18, 44, 32))
	h.text(Vector2(cx - 296, y + 34), str(P()["sobrenome"]).to_upper(), 32, Hud.GOLD, "destaque", -1)
	h.text(Vector2(cx + 352, y + 34), str(ev["prova"]).to_upper(), 20, Hud.DIM, "texto_forte", 1)
	h.text(Vector2(cx - 352, y + 88), "DIFICULDADE", 20, Hud.DIM, "texto_forte", -1)
	h.text(Vector2(cx - 352, y + 128), Sport.num(p.d_score(), 1), 46, Hud.WHITE, "numero", -1)
	var nj := my_panel.size()
	h.text(Vector2(cx - 196, y + 88), "EXECUÇÃO · %d JUÍZES" % nj, 20, Hud.DIM, "texto_forte", -1)
	if mt > 0.5:
		var ordem := range(nj)
		ordem.sort_custom(func(a: int, b: int) -> bool: return float(my_panel[a]) < float(my_panel[b]))
		var c := GymPerf.corte(nj)
		var pw := 390.0 / nj
		for j in nj:
			var k := ordem.find(j)
			var out := k < c or k >= nj - c
			h.rect(Rect2(cx - 196 + j * pw, y + 104, pw - 6, 48), Color(1, 1, 1, 0.06 if out else 0.14), 8)
			h.text(Vector2(cx - 199 + (j + 0.5) * pw, y + 128), Sport.num(float(my_panel[j]), 2 if my_art > 0.0 else 1), minf(30.0, pw * 0.42), Color(1, 1, 1, 0.35) if out else Hud.WHITE, "numero")
		h.text(Vector2(cx + 210, y + 128), Sport.num(GymPerf.panel_avg(my_panel), 3), 40, Hud.TEAL, "numero", -1)
	if my_art > 0.0:
		h.text(Vector2(cx - 270, y + 88), "ARTE", 20, Hud.DIM, "texto_forte", -1)
		h.text(Vector2(cx - 270, y + 128), Sport.num(my_art, 2), 34, Hud.WHITE, "numero", -1)
	# maiores descontos
	var agg := {}
	for d: Array in p.ded:
		agg[d[0]] = float(agg.get(d[0], 0.0)) + float(d[1])
	var ks := agg.keys()
	ks.sort_custom(func(a: String, b: String) -> bool: return float(agg[a]) > float(agg[b]))
	var s := ""
	for k: String in ks.slice(0, 3):
		s += "%s -%s   " % [k, Sport.num(float(agg[k]), 2)]
	if p.pen > 0.0:
		s += "Penalidade -%s" % Sport.num(p.pen, 1)
	h.text(Vector2(cx - 352, y + 180), s, 19, Hud.DIM, "texto_forte", -1, 0, 704)
	if mt > 1.0:
		h.text(Vector2(cx - 352, y + 220), "NOTA FINAL", 24, Hud.WHITE, "destaque", -1)
		h.text(Vector2(cx + 352, y + 216), Sport.num(my_tot, 3), 54, Hud.GOLD, "numero", 1)


func _bot(_dt: float) -> void:
	Ctl.bot_btn = {"a": false, "b": false}
	Ctl.bot_dir = Vector2.ZERO
	match mode:
		"monta":
			if not me_v.d.has("bot"):
				me_v.d["bot"] = 1
				picks = GymPerf.ai_picks(kind, bot_skill, rng)
			# GYM_ESPERA=segundos deixa a rival se apresentar antes (para fotos)
			var wait := float(OS.get_environment("GYM_ESPERA")) if OS.has_environment("GYM_ESPERA") else 1.2
			Ctl.bot_btn["a"] = mt > wait
		"serie":
			# os botões do robô saem de GymPerf.ai(), em _serie; aqui só o espelho para quem olha os controles
			Ctl.bot_btn["a"] = me_v.p.in_a
			Ctl.bot_btn["b"] = me_v.p.in_b
			Ctl.bot_dir = me_v.p.in_dir
