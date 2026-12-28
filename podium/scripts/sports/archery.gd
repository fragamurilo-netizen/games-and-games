extends Sport
## Tiro com arco, individual a 70 m: duelo por sets. Três flechas por set, alternadas com o rival; quem soma mais
## leva 2 pontos (empate dá 1 para cada) e quem chega a 6 vence. Em 5 a 5, uma flecha de desempate: a mais perto do
## centro ganha. O jogador entra na semifinal e depois disputa o ouro ou o bronze.
## Segurar {a} puxa a corda; com a corda cheia o arqueiro ancora (a mira fecha) e depois o braço cansa (a mira treme).
## O vento sopra em rajadas nos dois eixos: as bandeirolas e a biruta mostram.

const TD := 70.0
const R := 0.61
const DZ := 2.6                    # meio caminho entre os dois arqueiros
const ARROW_T := 20.0

var opp := -1                      # rival do confronto atual
var others: Array = []             # rivais do mais forte para o mais fraco
var stage := 0                     # -2 rodada única do caminho, -1 quartas, 0 semifinal, 1 final ou bronze
var for_gold := false
var need := 6
var sp := [0, 0]                   # pontos de set (eu, rival)
var set_n := 0
var first := 0                     # quem atira primeiro no set
var shots: Array = [[], []]        # flechas do set: [ponto, valor]
var tiebreak := false
var turn := 0
var st := "espera"
var st_t := 0.0
var aimp := Vector2.ZERO
var sway := Vector2.ZERO
var mente: Mente
var mente_de := -1
var draw := 0.0
var anc := 0.0                     # tempo de corda cheia
var arm := 1.0                     # força do braço no set
var air := 1.0
var holding := false
var swt := 0.0
var wind := Vector2.ZERO           # vento no mundo (x ao longo do tiro, y de lado), m/s
var wbase := Vector2.ZERO
var wph: Array = []
var last_hit := Vector2.ZERO
var last_score := 0
var loose := false
var bows: Dictionary = {}          # por atleta: {bow, str, arrow, draw}
var stuck: Array = [[], []]        # flechas cravadas em cada alvo
var tg: Array = []                 # nós dos dois alvos
var fly: Node3D
var fly_a := Vector3.ZERO
var fly_b := Vector3.ZERO
var fly_who := 0
var flags: Array = []
var sock: Node3D
var clocks: Array = []
var tela: Dictionary = {}
var r_t := 0.0                     # relógio da flecha do rival
var r_hold := 1.0
var places: Array = []             # resultado: pessoas do 1º ao 8º com texto
var semi2: Array = []              # a outra semifinal: [vencedor, perdedor]
var res_txt := {}
var seen: Array = []
var bot_read := 1.0


func _setup() -> void:
	cam.locked = true
	hype_base = 0.14
	intro_len = 5.0
	need = 4 if int(Save.opt("dur")) == 0 else 6
	swt = rng.randf() * 100.0
	for i in people.size():
		if i != me:
			others.append(i)
	others.sort_custom(func(a: int, b: int) -> bool: return power(a) > power(b))
	# chave: o jogador pega o terceiro mais forte; os dois melhores fazem a outra semifinal
	opp = others[mini(2, others.size() - 1)]
	var a: int = others[0]
	var b: int = others[mini(1, others.size() - 1)]
	semi2 = [a, b] if rng.randf() < 0.5 + (power(a) - power(b)) * 2.0 else [b, a]
	if ev.has("fase"):
		stage = -1 if ev["fase"]["final"] else -2
		opp = others[mini(5, others.size() - 1)]
	wbase = Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0)) * byd(1.6, 2.4, 3.2)
	for k in 6:
		wph.append(rng.randf() * TAU)
	_field()
	for i in ath.size():
		_give_bow(i)
		Protecao.arqueiro(ath[i], Person.col(str(people[i]["pais"]), 0))
	_seat_all()


## Campo de finais: corredor de tiro entre duas arquibancadas, dois alvos em cavaletes a 70 m, bandeirolas, biruta,
## relógios com semáforo, linha de espera, área dos técnicos, telão e câmeras.
func _field() -> void:
	Stage.sky(self, "dia", 70.0)
	Stage.ground(self, "grama", Vector2(130, 78), Vector3(35, 0, 0), {"scale": 0.8})
	# corredor de tiro aparado mais claro
	Stage.patch(self, "grama", PackedVector2Array([Vector2(-3, -6.5), Vector2(TD + 3, -6.5), Vector2(TD + 3, 6.5), Vector2(-3, 6.5)]), 0.006, {"col": Color("#62a850"), "col2": Color("#58a048"), "corte": 0, "scale": 1.2})
	Stage.stand(self, Vector3(66, 0, -15), Vector3(-6, 0, -15), 12)
	Stage.stand(self, Vector3(-6, 0, 15), Vector3(66, 0, 15), 12, {"seed": 8})
	Stage.boards(self, Vector3(-6, 0, -14.2), Vector3(70, 0, -14.2), 1.0, 0)
	Stage.boards(self, Vector3(70, 0, 14.2), Vector3(-6, 0, 14.2), 1.0, 2)
	Stage.hills(self, 420, 70, Color("#5f7a48"), 3, "parque")
	Entorno.campo(self, Rect2(-30, -39, 130, 78), {"sd": 3, "vila": Vector3(-46, 0, -34)})
	Stage.skyline(self, Vector3(330, 0, 0), 60, 24, 4)
	var tr: Array = []
	for k in 26:
		tr.append(Vector3(96 + (k * 37) % 30, 0, -60 + k * 4.8))
	Stage.trees(self, tr, "arvore", 3)
	var items: Array = [["l", 0.0, -6.5, 0.0, 6.5], ["l", -3.0, -6.5, -3.0, 6.5], ["l", -5.0, -6.5, -5.0, 6.5]]
	for z: float in [-6.5, 0.0, 6.5]:
		items.append(["l", 0.0, z, TD, z])
	for d: float in [30.0, 50.0, 60.0]:
		items.append(["l", d, -6.5, d, -5.9])
		items.append(["l", d, 5.9, d, 6.5])
	Stage.lines(self, items, 0.07, Color.WHITE, 0.012)
	var b := Build.new()
	# parede de contenção atrás dos alvos, com rede
	b.color(Color("#3f8a44"), 0.9)
	b.box(Vector3(TD + 9, 3.2, 0), Vector3(0.5, 6.4, 34))
	b.color(Color("#2f6f38"), 0.9)
	for k in 9:
		b.box(Vector3(TD + 8.7, 3.2, -16 + k * 4.0), Vector3(0.14, 6.4, 0.3))
	b.color(Props.STEEL, 0.4)
	for z: float in [-17.0, 17.0]:
		b.cyl(Vector3(TD + 8.6, 0, z), Vector3(TD + 8.6, 8.2, z), 0.09, 8)
	b.cyl(Vector3(TD + 8.6, 8.2, -17), Vector3(TD + 8.6, 8.2, 17), 0.05, 6)
	# alvos
	for s: float in [1.0, -1.0]:
		var c := Vector3(TD, 1.3, s * DZ)
		PropsPrecisao.butt(self, b, Props.xf(c, -90.0), R, "1" if s > 0 else "2")
		var n := Node3D.new()
		n.transform = Props.xf(c, -90.0)
		add_child(n)
		tg.append(n)
		flags.append(PropsPrecisao.wind_flag(self, c + Vector3(0, R * 1.1, 0), 0.9, Stage.CORAL if s > 0 else Stage.TEAL))
		# cabine do juiz de alvo, ao lado
		var hx := Vector3(TD + 3.5, 0, s * 9.0)
		b.color(Color("#e8e2d2"), 0.8)
		b.box(hx + Vector3(0, 1.1, 0), Vector3(1.8, 2.2, 2.2))
		b.color(Stage.NAVY, 0.7)
		b.box(hx + Vector3(0, 2.28, 0), Vector3(2.2, 0.12, 2.6))
		b.color(Color("#1c2238"), 0.4)
		b.box(hx + Vector3(-0.91, 1.35, 0), Vector3(0.02, 0.7, 1.4))
	# bandeirolas ao longo do corredor e biruta no meio
	for d: float in [18.0, 36.0, 54.0]:
		for s: float in [-1.0, 1.0]:
			flags.append(PropsPrecisao.wind_flag(self, Vector3(d, 0, s * 6.9), 1.7, Stage.GOLD))
	sock = PropsCampo.windsock(self, Vector3(34, 0, -8.5), 5.0)
	# linha de tiro: relógios, lunetas, bancos, técnicos e juízes
	var seats: Array = []
	for s: float in [1.0, -1.0]:
		clocks.append(PropsPrecisao.shot_clock(self, Props.xf(Vector3(7.0, 0, s * 8.2), -90.0 - s * 25.0)))
		PropsPrecisao.scope(b, Props.xf(Vector3(-1.4, 0, s * (DZ + 1.3)), 90.0), 1.25)
		seats.append(Props.chair(b, Props.xf(Vector3(-6.6, 0, s * (DZ + 0.6)), 90.0), Stage.TEAL))
		seats.append(Props.chair(b, Props.xf(Vector3(-6.6, 0, s * (DZ - 0.4)), 90.0), Stage.TEAL))
		PropsPrecisao.bow_stand(b, Props.xf(Vector3(-5.8, 0, s * (DZ + 1.7)), 90.0), Stage.CORAL if s > 0 else Stage.TEAL)
		seats.append(PropsCampo.judge_seat(b, Props.xf(Vector3(0.0, 0, s * 8.4), 90.0 - s * 90.0)))
	var bench := PropsCampo.athletes_area(b, Props.xf(Vector3(-10.5, 0, 0), 90.0), 6.0)
	Props.barrier(b, Vector3(-12.5, 0, -9), Vector3(-12.5, 0, 9))
	Props.barrier(b, Vector3(-3.0, 0, -9.6), Vector3(60.0, 0, -9.6))
	Props.barrier(b, Vector3(-3.0, 0, 9.6), Vector3(60.0, 0, 9.6))
	add_child(b.node())
	set_meta("bench", bench)
	Props.people(self, seats, true, 7)
	Props.officials(self, Props.xf(Vector3(-9.0, 0, -7.2), 60.0), 3.0, {"txt": "JUÍZES"})
	Props.camera_crew(self, Props.xf(Vector3(-4.2, 0, 6.6), 110.0))
	Props.camera_crew(self, Props.xf(Vector3(TD - 6.0, 0, -8.0), -60.0))
	Props.camera_crew(self, Props.xf(Vector3(26, 0, 11.2), 200.0), 2.4)
	var bb := Build.new()
	var ph := Props.photo_row(bb, Vector3(4.5, 0, 7.4), Vector3(9.5, 0, 7.4), 5, Vector3(0, 1.2, 0))
	add_child(bb.node())
	Props.people(self, ph, true, 31)
	tela = Props.scoreboard(self, Props.xf(Vector3(TD + 5.5, 0, -11.5), -70.0), 7.0, 3.6, 2.6, "JOGOS MUNDIAIS 2028 · TIRO COM ARCO")
	Stage.label(self, "70 m", Vector3(TD - 1.5, 0.02, -7.2), 1.2, Color.WHITE, Vector3(-90, -90, 0))


func _give_bow(i: int) -> void:
	var a := ath[i]
	var b := Build.new()
	PropsPrecisao.bow(b, Transform3D.IDENTITY, Person.col(str(people[i]["pais"]), 0))
	var bow := b.node()
	a.add_child(bow)
	var sn := MeshInstance3D.new()
	sn.material_override = Build.material()
	a.add_child(sn)
	var ar := _arrow_mesh()
	a.add_child(ar)
	bows[i] = {"bow": bow, "str": sn, "arrow": ar, "draw": 0.0, "baixa": 1.0, "nota": 0.0, "nt": 9.0}


func _arrow_mesh() -> MeshInstance3D:
	var ar := Build.new()
	# Mesma silhueta usada no voo. O encaixe, a pintura e as aletas
	# continuam na malha quando a flecha fica cravada no alvo.
	ar.color("#202534",0.36).mat("metal_escovado")
	ar.cyl(Vector3.ZERO,Vector3(0,0,0.74),0.0035,16)
	ar.color("#c8ccd6",0.28)
	ar.cyl(Vector3(0,0,0.72),Vector3(0,0,0.747),0.0041,16)
	ar.tube([Vector3(0,0,0.746),Vector3(0,0,0.754),Vector3(0,0,0.76)],[0.0041,0.0035,0.00025],16)
	ar.color("#fff8df",0.48).mat("plastico")
	ar.cyl(Vector3(0,0,0.014),Vector3(0,0,0.114),0.00362,16)
	for i in 3:
		ar.color(["#38e2c3","#202c49","#ffa920"][i],0.4)
		ar.cyl(Vector3(0,0,0.100+i*0.011),Vector3(0,0,0.107+i*0.011),0.00378,16)
	ar.color("#fb8621",0.30)
	ar.cyl(Vector3.ZERO,Vector3(0,0,0.016),0.0038,16)
	for side: float in [-1.0,1.0]:
		ar.rbox(Vector3(side*0.0025,0,-0.0025),Vector3(0.002,0.005,0.006),0.0009)
	for k in 3:
		var root := Vector3.ZERO
		var edge := Vector3.ZERO
		for i in 15:
			var u := i/14.0
			var a := TAU*k/3.0+u*0.30
			var z := Vector3.BACK*(0.018+0.075*u)
			var radial := Vector3(cos(a),sin(a),0)
			var h := 0.012*(0.44+0.56*sin(pow(u,0.71)*PI))*(1.0-smoothstep(0.55,1.0,u))
			var r := z+radial*0.0034
			var e := z+radial*(0.0042+h)+Vector3(-sin(a),cos(a),0)*h*0.21
			if i>0:
				ar.color(("#ff7b16" if k==0 else "#1fd2b9") if i!=4 else "#102642",0.53)
				ar.quad(root,edge,e,r)
				ar.quad(root,r,e,edge)
			root = r
			edge = e
	return ar.node()


## Os dois do confronto na linha; os outros no banco de espera, com o arco na mão.
func _seat_all() -> void:
	var k := 0
	for i in ath.size():
		var a := ath[i]
		var d: Dictionary = bows[i]
		if i == me or i == opp:
			a.position = Vector3(0, 0, DZ if i == me else -DZ)
			a.rotation.y = 0.0
			(d["bow"] as Node3D).visible = true
			d["flecha"] = false
			d["draw"] = 0.0
			d["baixa"] = 1.0
			d["nt"] = 9.0
			_rig(i, 0.0)
		else:
			a.position = Vector3(-8.6 - (k % 2) * 0.9, 0, -5.0 + k * 1.9)
			a.rotation.y = PI / 2 + (k - 2.5) * 0.12
			a.mode = 0
			a.play("parado", {"from": k * 0.9, "blend": 0.2})
			(d["bow"] as Node3D).visible = false
			(d["arrow"] as Node3D).visible = false
			(d["str"] as MeshInstance3D).mesh = null
			k += 1


## Entre uma flecha e outra o arqueiro segura a pose da soltura por um instante e então desce o arco até apoiar a lâmina no pé.
## A mão livre responde ao valor da flecha.
func _descansa(dt: float) -> void:
	for i: int in [me, opp]:
		var d: Dictionary = bows[i]
		var vez := st == "mira" and i == me or st == "rival" and i == opp
		var solto := st == "voo" and fly_who == (0 if i == me else 1) and st_t < 0.62
		var era := float(d["baixa"])
		d["baixa"] = move_toward(era, 0.0 if vez or solto else 1.0, dt * (2.3 if vez else 1.25))
		var nt := float(d["nt"])
		d["nt"] = nt + dt
		if not vez and (era != float(d["baixa"]) or nt < 2.3):
			_rig(i, float(d["draw"]))


func _reage(who: int, nota: float) -> void:
	var i := me if who == 0 else opp
	bows[i]["nota"] = nota
	bows[i]["nt"] = 0.0
	Reage.leve(ath[i], nota)


## O arco fica na mão esquerda, deitado ao lado da perna, e o atleta volta a ficar em pé para reagir ao resultado.
func _larga(i: int) -> void:
	if not bows.has(i) or i != me and i != opp:
		return
	var a := ath[i]
	var d: Dictionary = bows[i]
	(d["arrow"] as Node3D).visible = false
	a.play("parado", {"blend": 0.4})
	a.grip = [0.9, 0.24]
	var bow: Node3D = d["bow"]
	var sn: Node3D = d["str"]
	if bow.get_parent() != a:
		return
	a.remove_child(bow)
	a.remove_child(sn)
	var b := Build.new()
	b.color(Color("#f4f4e8"), 0.6)
	b.tube([Vector3(0, 0.84, -0.10), Vector3(0, -0.84, -0.10)], 0.0022, 4)
	(sn as MeshInstance3D).mesh = b.mesh()
	bow.add_child(sn)
	sn.transform = Transform3D.IDENTITY
	a.hold(0, bow, Transform3D(Basis(Vector3(0, 0, 1), deg_to_rad(38.0)) * Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(-1, 0, 0))))


## Pose de puxada de um arqueiro: lado esquerdo para o alvo (+X). dr 0..1 puxa; 2 = flecha solta.
func _rig(i: int, dr: float) -> void:
	var a := ath[i]
	var d: Dictionary = bows[i]
	var h := a.hip_h / 0.95
	var dv := smoothstep(0.0, 1.0, minf(dr, 1.0)) if dr <= 1.0 else 0.82
	var y := 1.47 * h
	var hl := Vector3(0.74 * h, y - 0.02, 0.06)
	var nock := Vector3(lerpf(0.52, -0.02, dv) * h, y + lerpf(0.0, 0.01, dv), 0.09)
	var bx := smoothstep(0.0, 1.0, float(d["baixa"]))
	hl = hl.lerp(Vector3(0.37 * h, 0.96 * h, 0.25), bx) + Vector3(0.0, 0.0, 0.10) * sin(bx * PI)
	# a mão da corda solta para trás, desce para a cintura e fecha o punho quando a flecha é boa
	var livre := Vector3(-0.27, 0.93, 0.10) * h
	var nt := float(d["nt"])
	var nota := float(d["nota"])
	var g := smoothstep(0.1, 0.35, nt) * (1.0 - smoothstep(1.3, 2.1, nt))
	if nota >= 0.3:
		livre = livre.lerp(Vector3(-0.24, 1.22 + 0.10 * sin(minf(nt, 0.8) * 9.0), 0.27) * h, g)
	elif nota <= -0.3:
		livre = livre.lerp(Vector3(-0.19, 1.03, 0.13) * h, g)
	a.set_rig({"hip": Vector3(0, a.hip_h * 0.985, 0), "rot": Vector3(0, 0, 0), "spine": Vector3(lerpf(0.0, 3.0, bx), lerpf(18.0, 8.0, bx), lerpf(-3.0, 0.0, bx)), "head": Vector3(lerpf(2.0, 5.0, bx), lerpf(58.0, 50.0, bx), 0), "fl": Vector3(0.2, 0.085, 0.02), "fr": Vector3(-0.2, 0.085, -0.02), "flf": Vector3(0.4, 0, 1), "frf": Vector3(-0.1, 0, 1),
		"hl": hl, "hlp": Vector3(0.6 * bx, -0.4, -1), "hlf": Vector3(0.9, 0.35, 0), "hln": Vector3(0.3, -0.8, 0), "hr": (nock + Vector3(-0.035, 0.0, -0.02)).lerp(livre, bx),
		"hrp": Vector3(-1, -0.1 - 0.35 * bx, -0.6), "hrf": Vector3(1, 0, 0.1).lerp(Vector3(0.25, -0.75 + 1.3 * g * float(nota >= 0.3), 0.6), bx), "hrn": Vector3(0, 0, -1).lerp(Vector3(0.9, 0.1, -0.35), bx)}, 0.25)
	a.grip = [0.55, lerpf(0.75 if dr < 1.5 else 0.1, 1.0 if nota >= 0.3 and g > 0.2 else 0.3, bx)]
	var fw := Vector3(1, 0, 0)
	var bow: Node3D = d["bow"]
	bow.transform = Transform3D(Basis(Vector3(0, 0, -1), Vector3.UP, fw), hl + Vector3(0.02, 0, 0.0))
	var arrow: Node3D = d["arrow"]
	var b := Build.new()
	b.color(Color("#f4f4e8"), 0.6)
	arrow.visible = bool(d.get("flecha", false)) and bx < 0.6
	var n2 := nock if arrow.visible and dr <= 1.0 else Vector3(hl.x - 0.08, hl.y, hl.z)
	for s: float in [-1.0, 1.0]:
		b.tube([bow.transform * Vector3(0, 0.84 * s, -0.10), n2], 0.0022, 4)
	(d["str"] as MeshInstance3D).mesh = b.mesh()
	arrow.transform = Transform3D(Basis(Vector3(0, 0, -1), Vector3.UP, fw), nock)


func _intro_cam(u: float) -> void:
	cam.tele = 1.0
	cam.to(Vector3(lerpf(-9, -5.5, u), lerpf(3.6, 2.3, u), lerpf(9.5, 6.5, u)), Vector3(8, 1.2, 0), 44, 3.0)


func _play() -> void:
	cam.tele = 1.0
	_start_match()


func _rodada() -> String:
	match stage:
		-2: return fase_txt("RODADA")
		-1: return "QUARTAS DE FINAL"
		0: return "SEMIFINAL"
	return "OURO" if for_gold else "BRONZE"


func _start_match() -> void:
	sp = [0, 0]
	set_n = 0
	tiebreak = false
	first = 0 if power(opp) > float(P()["forca"]) else 1
	_seat_all()
	var nm := _rodada()
	if stage == 1:
		nm = "DISPUTA DO " + nm
	hud.say(nm, "%s × %s · primeiro a %d pontos de set" % [P()["sobrenome"], people[opp]["sobrenome"], need], Hud.GOLD, 2.8)
	note("confronto %d" % stage)
	_screen()
	after(2.4, _start_set)


func _start_set() -> void:
	shots = [[], []]
	for s in 2:
		for n: Node3D in stuck[s]:
			n.queue_free()
		stuck[s] = []
	arm = minf(1.0, arm + 0.5)
	if tiebreak:
		hud.say("FLECHA DE DESEMPATE", "A mais perto do centro vence", Hud.CORAL, 2.2)
	_screen()
	_next_arrow()


func _next_arrow() -> void:
	if phase != "play":
		return
	var per := 1 if tiebreak else 3
	var k: int = (shots[0] as Array).size() + (shots[1] as Array).size()
	if k >= per * 2:
		_end_set()
		return
	turn = first if k % 2 == 0 else 1 - first
	st_t = 0.0
	for c: Dictionary in clocks:
		(c["txt"] as Label3D).text = "20"
	if turn == 0:
		st = "mira"
		draw = 0.0
		anc = 0.0
		air = 1.0
		holding = false
		loose = false
		arm = minf(1.0, arm + 0.22)
		aimp = Vector2(rng.randf_range(-5, 5), rng.randf_range(-5, 5))
		bows[me]["flecha"] = true
		note("minha flecha")
	else:
		st = "rival"
		r_t = 0.0
		r_hold = rng.randf_range(0.4, 1.2)
		bows[opp]["flecha"] = true
		bows[opp]["draw"] = 0.0
		note("flecha do rival")


func _wind_step() -> void:
	var g := Vector2(sin(swt * 0.37 + float(wph[0])) + 0.6 * sin(swt * 0.83 + float(wph[1])) + 0.3 * sin(swt * 1.9 + float(wph[2])),
		sin(swt * 0.31 + float(wph[3])) + 0.6 * sin(swt * 0.71 + float(wph[4])) + 0.3 * sin(swt * 2.3 + float(wph[5])))
	wind = wbase * (0.55 + 0.45 * sin(swt * 0.19 + float(wph[1]))) + g * byd(0.6, 0.9, 1.25)
	for f: Node3D in flags:
		PropsPrecisao.wind_flag_set(f, wind, swt)
	sock.rotation.y = -atan2(wind.y, wind.x)
	sock.rotation.z = -(1.0 - clampf(wind.length() / 5.0, 0, 1)) * 0.9


## Desvio que o vento dá na flecha, em anéis: de lado (para onde sopra) e em altura (vento contra derruba).
func _drift(w: Vector2) -> Vector2:
	return Vector2(w.y * 0.8, w.x * 0.3)


static func value_of(hit: Vector2) -> int:
	var d := hit.length()
	if d > 10.08:
		return 0
	return clampi(10 - int(floorf(maxf(d - 0.08, 0.0))), 1, 10)


func _tick(dt: float) -> void:
	st_t += dt
	swt += dt
	_wind_step()
	match st:
		"mira":
			_aim(dt)
		"rival":
			_rival(dt)
		"voo":
			_flight()
	_descansa(dt)
	_cams()


func _aim(dt: float) -> void:
	var hold := Ctl.held("a")
	# {x} desfaz a puxada para descansar o braço (o relógio segue)
	if Ctl.hit("x") and draw > 0.3:
		set_meta("solta", 1.2)
	var rest := float(get_meta("solta", 0.0))
	if rest > 0.0:
		set_meta("solta", rest - dt)
		hold = false
		arm = minf(1.0, arm + dt * 0.12)
	var fire := Ctl.up("a") and draw > 0.95
	if not fire:
		draw = move_toward(draw, 1.0 if hold else 0.0, dt * (1.5 * (1.0 + 0.28 * game_plan) if hold else 2.6))
	if draw >= 1.0 or fire:
		anc += dt
		arm = maxf(0.0, arm - dt * 0.085)
	else:
		anc = 0.0
	var want := Ctl.held("b") and draw > 0.5
	if want and not holding and air < 0.3:
		want = false
	if holding and air <= 0.0:
		want = false
	holding = want
	air = clampf(air + dt * (-0.26 if holding else 0.2), 0, 1)
	# a mira: larga enquanto puxa, fecha ao ancorar, treme quando o braço cansa
	var sweet := _sweet()
	var settle := 1.0 + 0.9 * clampf(1.0 - anc / 0.9, 0.0, 1.0)
	var tired := maxf(0.0, anc - sweet) * 0.55 + (1.0 - arm) * 0.6
	var k := byd(0.8, 1.0, 1.2) * (1.25 - 0.4 * float(P()["forca"])) * (2.0 - Atributos.k(P(), "estabilidade", 0.10))
	var amp := 1.75 * (1.0 + 0.16 * game_plan) * (2.2 - 1.2 * draw) * settle * (1.0 + tired) * (0.6 if holding else 1.0) * k
	var jit := 0.25 + tired * 0.9
	sway = Vector2(sin(swt * 1.31) + 0.6 * sin(swt * 2.73 + 1.0) + jit * sin(swt * 9.1), sin(swt * 1.07 + 2.0) + 0.6 * sin(swt * 2.31) + jit * sin(swt * 8.3 + 1.0)) * amp
	aimp += Vector2(Ctl.aim.x, -Ctl.aim.y) * (9.0 if Ctl.human() else 1.0)
	aimp = aimp.limit_length(13.0)
	bows[me]["draw"] = draw
	_rig(me, draw)
	var left := ARROW_T - st_t
	for c: Dictionary in clocks:
		(c["txt"] as Label3D).text = str(int(ceilf(maxf(left, 0.0))))
		for q in 3:
			(c["luz"][q] as Node3D).visible = q == (0 if left > 10.0 else (1 if left > 0.0 else 2))
	if fire:
		loose = anc < 0.9 / Sport.ease_k()
		last_hit = aimp + sway + _drift(wind) + Vector2(rng.randfn(0, 0.3), rng.randfn(0, 0.3))
		if loose:
			last_hit += Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.8, 2.2)
		_release(0)
	elif left <= 0.0:
		hud.pop("TEMPO!", Hud.CORAL, Vector2(hud.W * 0.5, hud.H * 0.4), 1.6)
		draw = 0.0
		_rig(me, 0.0)
		_score(0, Vector2(30, 0))


## Até quando a corda cheia fica firme (segundos): encolhe com o braço cansado.
func _sweet() -> float:
	return 1.2 + 2.1 * arm


## A cabeça de quem está do outro lado, com o placar do confronto nas costas.
func _mente() -> Mente:
	if mente == null or mente_de != opp:
		mente = Mente.new(people[opp], dif, int(rng.seed))
		mente_de = opp
	mente.situation(float(sp[1] - sp[0]) * 0.5, 1.0 - float(maxi(sp[0], sp[1])) / need, tiebreak or for_gold and stage == 1)
	return mente


func _rival(dt: float) -> void:
	r_t += dt
	var d: Dictionary = bows[opp]
	var technique := athlete_plan(opp)
	var pull := 0.9 / (1.0 + 0.28 * technique)
	d["draw"] = clampf((r_t - 0.3) / pull, 0.0, 1.0)
	_rig(opp, float(d["draw"]))
	if r_t > 0.3 + pull + r_hold:
		# o rival joga o mesmo jogo: espera a bandeira cair se tem paciência, lê o vento que resta e treme quando o set pesa
		var mt := _mente()
		if r_t < 14.0 and wind.length() > wbase.length() * lerpf(1.35, 0.95, mt.trait_of("paciencia")) + 0.5 and mt.level > 0.45:
			return
		var sg := mt.sigma(0.52) * (2.0 - Atributos.k(people[opp], "estabilidade", 0.12)) * (1.0 + 0.1 * technique)
		var comp := clampf(rng.randfn(lerpf(0.55, 0.95, mt.read(0.5)), lerpf(0.30, 0.10, mt.level)) * Atributos.k(people[opp], "vento", 0.10), 0.1, 1.25)
		last_hit = Vector2(rng.randfn(0, sg), rng.randfn(0, sg)) + _drift(wind) * (1.0 - comp)
		_release(1)


func _release(who: int) -> void:
	st = "voo"
	st_t = 0.0
	fly_who = who
	var i := me if who == 0 else opp
	var a := ath[i]
	bows[i]["flecha"] = false
	bows[i]["draw"] = 2.0
	_rig(i, 2.0)
	Sfx.play("arco", 0.9 if who == 0 else 0.6)
	if fly == null:
		fly = _arrow_mesh()
		add_child(fly)
	fly.visible = true
	fly_a = a.position + Vector3(0.6, 1.47 * a.hip_h / 0.95, 0.09)
	var c := (tg[who] as Node3D).position
	fly_b = c + Vector3(-0.02, last_hit.y * R / 10.0, last_hit.x * R / 10.0)
	note("solta %d" % who)


func _flight() -> void:
	var T := 0.85
	var u := clampf(st_t / T, 0.0, 1.0)
	var p := fly_a.lerp(fly_b, u) + Vector3(0, 2.4 * 4.0 * u * (1.0 - u), 0)
	var q := fly_a.lerp(fly_b, minf(u + 0.02, 1.0)) + Vector3(0, 2.4 * 4.0 * (u + 0.02) * (1.0 - u - 0.02), 0)
	var dir := (q - p).normalized() if u < 0.97 else Vector3(1, -0.12, 0).normalized()
	var x := Vector3.UP.cross(dir).normalized()
	fly.transform = Transform3D(Basis(x, dir.cross(x), dir), p - dir * 0.74)
	if u >= 1.0:
		fly.visible = false
		_score(fly_who, last_hit)


func _score(who: int, hit: Vector2) -> void:
	st = "pausa"
	st_t = 0.0
	var v := value_of(hit)
	(shots[who] as Array).append([hit, v])
	if v > 0 or hit.length() < 11.5:
		Sfx.play("alvo", 0.8 if who == 0 else 0.5)
		var b := Build.new()
		b.color(Color("#22252d"), 0.4)
		b.cyl(Vector3.ZERO, Vector3(0, 0, 0.6), 0.004, 6)
		b.color(Hud.GOLD if who == 0 else Color("#3ad0ff"), 0.6)
		b.cyl(Vector3(0, 0, 0.5), Vector3(0, 0, 0.6), 0.012, 6)
		var nd := b.node()
		(tg[who] as Node3D).add_child(nd)
		nd.position = Vector3(hit.x, hit.y, 0) * R / 10.0 + Vector3(0, 0, 0.014)
		nd.rotation = Vector3(rng.randf_range(-0.05, 0.05), rng.randf_range(-0.05, 0.05), 0)
		(stuck[who] as Array).append(nd)
	var x := hit.length() < 0.5
	var txt := "X" if x else ("M" if v == 0 else str(v))
	if who == 0:
		last_score = v
		hud.pop(("X! 10" if x else txt), Hud.GOLD if v >= 9 else (Hud.CORAL if v <= 6 else Hud.WHITE), Vector2(hud.W * 0.5, hud.H * 0.4), 1.8)
		if loose:
			hud.pop("SOLTOU ANTES DE ANCORAR", Hud.CORAL, Vector2(hud.W * 0.5, hud.H * 0.48), 1.0)
		if v >= 9:
			cheer(0.5 if v == 9 else 0.7)
	else:
		hud.pop("%s: %s" % [people[opp]["pais"], txt], Hud.WHITE, Vector2(hud.W * 0.5, hud.H * 0.4), 1.4)
		if v == 10:
			cheer(0.4)
	note("valor %d: %s (%.1f, %.1f) vento %.1f %.1f" % [who, txt, hit.x, hit.y, wind.x, wind.y])
	_screen()
	_reage(who, 0.8 if v == 10 else (0.35 if v == 9 else (0.0 if v >= 7 else -0.7)))
	after(1.3 if who == 0 else 0.9, _next_arrow)


func _sum(who: int) -> int:
	var s := 0
	for a: Array in shots[who]:
		s += int(a[1])
	return s


func _end_set() -> void:
	st = "pausa"
	if tiebreak:
		var d0 := (shots[0][0][0] as Vector2).length()
		var d1 := (shots[1][0][0] as Vector2).length()
		if absf(d0 - d1) < 0.03:
			after(1.6, _start_set)
			return
		sp[0 if d0 < d1 else 1] += 1
		hud.say("MAIS PERTO DO CENTRO" if d0 < d1 else "O RIVAL FICOU MAIS PERTO", "%s cm × %s cm" % [Sport.num(d0 * 6.1, 1), Sport.num(d1 * 6.1, 1)], Hud.GOLD if d0 < d1 else Hud.CORAL, 2.4)
		after(2.6, _end_match)
		return
	var a := _sum(0)
	var b := _sum(1)
	set_n += 1
	if a > b:
		sp[0] += 2
	elif b > a:
		sp[1] += 2
	else:
		sp[0] += 1
		sp[1] += 1
	hud.say("SET %d: %d × %d" % [set_n, a, b], "Pontos de set: %d × %d" % [sp[0], sp[1]], Hud.GOLD if a > b else (Hud.WHITE if a == b else Hud.CORAL), 2.4)
	if a > b:
		cheer(0.6)
	if a != b:
		_reage(0, 0.9 if a > b else -0.6)
		_reage(1, 0.9 if b > a else -0.6)
	_screen()
	# no set seguinte começa quem está atrás
	first = 0 if sp[0] < sp[1] else (1 if sp[1] < sp[0] else 1 - first)
	if sp[0] >= need or sp[1] >= need:
		if sp[0] == sp[1]:
			tiebreak = true
			after(2.6, _start_set)
		else:
			after(2.6, _end_match)
	else:
		after(2.6, _start_set)


func _end_match() -> void:
	var won: bool = sp[0] > sp[1]
	var txt := "%d–%d" % [sp[0], sp[1]]
	if stage == -2 or (stage == -1 and not won):
		var pair := [me, opp] if won else [opp, me]
		var lista: Array = pair
		if stage == -1:
			lista = others.filter(func(i: int) -> bool: return i != opp).slice(0, 3) + pair
			for i: int in others:
				if not i in lista:
					lista.append(i)
		var saida: Array = []
		for k in lista.size():
			var i: int = lista[k]
			var t: String = txt if i == me else ("%d–%d" % [sp[1], sp[0]] if i == opp else (["ouro", "prata", "bronze"][k] if k < 3 else "quartas"))
			saida.append({"p": people[i], "valor": 8 - k, "txt": t})
		if won:
			cheer(0.8)
		finish(saida, 1.4)
		return
	if stage == -1:
		hud.say("VAI À SEMIFINAL", "Quartas de final: %s" % txt, Hud.GOLD, 2.6)
		cheer(0.8)
		stage = 0
		opp = others[mini(2, others.size() - 1)]
		after(2.8, _start_match)
		return
	if stage == 0:
		res_txt[opp] = "%d–%d" % [sp[1], sp[0]]
		set_meta("semi", txt)
		set_meta("semi_opp", opp)
		hud.say("VAI DISPUTAR O OURO" if won else "VAI DISPUTAR O BRONZE", "Semifinal: %s" % txt, Hud.GOLD if won else Hud.WHITE, 2.6)
		if won:
			cheer(0.9)
		else:
			Sfx.aww(0.5)
		for_gold = won
		stage = 1
		var prev := opp
		opp = semi2[0] if won else semi2[1]
		set_meta("prev", prev)
		after(2.8, _start_match)
		return
	# classificação final
	var prev := int(get_meta("prev"))
	var other: int = semi2[1] if for_gold else semi2[0]      # quem o rival da semifinal enfrenta na outra decisão
	var oth_win := rng.randf() < 0.5 + (power(prev) - power(other)) * 2.0
	var top: Array = []
	if for_gold:
		top = [me, opp] if won else [opp, me]
		top.append_array([prev, other] if oth_win else [other, prev])
	else:
		top = [prev, other] if oth_win else [other, prev]
		top.append_array([me, opp] if won else [opp, me])
	var rows: Array = []
	var lab := ["ouro", "prata", "bronze", "4º"]
	for k in top.size():
		var i: int = top[k]
		var t2: String = lab[k]
		if i == me:
			t2 = txt
		elif i == opp:
			t2 = "%d–%d" % [sp[1], sp[0]]
		rows.append({"p": people[i], "valor": 8 - k, "txt": t2})
	var k2 := 4
	for i: int in others:
		if not i in top:
			rows.append({"p": people[i], "valor": 8 - k2, "txt": "quartas"})
			k2 += 1
	if won:
		cheer(1.0)
	finish(rows, 1.4)


## Telão: confronto, pontos de set e flechas do set.
func _screen() -> void:
	if tela.is_empty() or opp < 0:
		return
	var nm := _rodada()
	Props.board_text(tela, "fase", nm + ("" if tiebreak else " · SET %d" % (set_n + 1)), Vector2(0, 0.20), 0.11, Color.WHITE)
	for s in 2:
		var i := me if s == 0 else opp
		var y := 0.03 - s * 0.24
		var txt := ""
		for a: Array in shots[s]:
			txt += ("X" if (a[0] as Vector2).length() < 0.5 else ("M" if int(a[1]) == 0 else str(a[1]))) + "  "
		Props.board_text(tela, "n%d" % s, str(people[i]["pais"]), Vector2(-0.36, y), 0.17, Hud.GOLD if s == 0 else Color.WHITE)
		Props.board_text(tela, "p%d" % s, str(sp[s]), Vector2(-0.16, y), 0.20, Color("#ffd23d"))
		Props.board_text(tela, "f%d" % s, txt, Vector2(0.16, y), 0.13, Color.WHITE)
		Props.board_text(tela, "t%d" % s, str(_sum(s)), Vector2(0.42, y), 0.15, Color("#9fe8ff"))


func _cams() -> void:
	var p := A().position
	var o := ath[opp].position
	match st:
		"mira":
			if st_t < 0.05:
				cam.cut(p + Vector3(-3.4, 2.0, 2.0), Vector3(22, 1.2, p.z - 1.6), 40)
			cam.to(p + Vector3(-3.4, 2.0, 2.0), Vector3(22, 1.2, p.z - 1.6), 40, 3.0)
		"rival":
			if st_t < 0.05:
				cam.cut(o + Vector3(3.6, 1.7, 3.6), o + Vector3(0.2, 1.3, 0.4), 34)
			cam.to(o + Vector3(3.2, 1.65, 3.2), o + Vector3(0.2, 1.3, 0.4), 34, 2.0)
		"voo":
			var c := (tg[fly_who] as Node3D).position
			if st_t < 0.42:
				var a := ath[me if fly_who == 0 else opp].position
				cam.to(a + Vector3(-4.5, 2.1, 1.2), c, 24, 6.0)
			else:
				cam.cut(c + Vector3(-3.0, 0.35, 1.3), c, 36)
		"pausa":
			if st_t < 1.4 and fly != null:
				var c := (tg[fly_who] as Node3D).position
				cam.to(c + Vector3(-2.4, 0.25, 0.9), c, 34, 3.0)
			else:
				cam.to(Vector3(-5.5, 2.6, 0.0), Vector3(20, 1.0, 0), 44, 2.0)
		_:
			cam.to(Vector3(-5.5, 2.6, 6.0), Vector3(10, 1.2, 0), 44, 2.0)


func _txt(a: Array) -> String:
	return "X" if (a[0] as Vector2).length() < 0.5 else ("M" if int(a[1]) == 0 else str(a[1]))


func _hud(h: Hud) -> void:
	if phase == "fim":
		h.board(str(ev["prova"]), results)
	if phase != "play" or opp < 0:
		return
	var extra: Array = []
	for k in (1 if tiebreak else 3):
		extra.append([_txt(shots[0][k]) if k < (shots[0] as Array).size() else "·", _txt(shots[1][k]) if k < (shots[1] as Array).size() else "·"])
	var nm := _rodada()
	h.score(P(), people[opp], str(sp[0]), str(sp[1]), "DESEMPATE" if tiebreak else "SET %d" % (set_n + 1), "%s · primeiro a %d · soma do set %d × %d" % [nm, need, _sum(0), _sum(1)], extra)
	# vento: seta no plano do alvo (de lado e de frente) com a força
	var wc := Vector2(150, 250)
	h.slab(Rect2(48, 170, 210, 190), Color(Hud.NAVY, 0.88), 12)
	h.text(Vector2(153, 190), "VENTO", 20, Hud.WHITE, "destaque")
	h.draw_circle(wc + Vector2(3, 20), 52, Color(1, 1, 1, 0.08), true, -1, true)
	var wv := Vector2(wind.y, -wind.x)
	if wv.length() > 0.15:
		var n := wv.normalized()
		var L := clampf(wv.length() * 11.0, 10.0, 50.0)
		var s := Vector2(-n.y, n.x)
		var c2 := wc + Vector2(3, 20)
		h.draw_line(c2 - n * L, c2 + n * L * 0.6, Hud.GOLD, 6, true)
		h.draw_colored_polygon(PackedVector2Array([c2 + n * L, c2 + n * L * 0.4 + s * 13, c2 + n * L * 0.4 - s * 13]), Hud.GOLD)
	h.text(Vector2(153, 340), "%s m/s" % Sport.num(wind.length(), 1), 22, Hud.GOLD, "numero")
	h.text(Vector2(153, 216), "alvo ▲", 15, Hud.DIM, "texto_forte")
	if st != "mira":
		if st == "rival":
			h.hint("Vez de %s" % people[opp]["sobrenome"], h.H - 50, 24)
		return
	# luneta
	var Rp := 190.0
	var c := Vector2(h.W - 290, h.H * 0.5 + 20)
	h.draw_circle(c, Rp + 44, Color(Hud.NAVY, 0.92), true, -1, true)
	h.draw_circle(c, Rp + 34, Color("#9fc48a"), true, -1, true)
	for ring in range(1, 11):
		var rr := Rp * (11 - ring) / 10.0
		var col := PropsPrecisao.ring_color("arco", ring)
		h.draw_circle(c, rr, col, true, -1, true)
		h.draw_arc(c, rr, 0, TAU, 64, Color(1, 1, 1, 0.35) if col.get_luminance() < 0.3 else Color(0, 0, 0, 0.35), 1.2, true)
	h.draw_arc(c, Rp * 0.05, 0, TAU, 24, Color(0, 0, 0, 0.4), 1.0, true)
	for k in (shots[0] as Array).size():
		var hp: Vector2 = shots[0][k][0]
		var q: Vector2 = c + Vector2(hp.x, -hp.y) * Rp / 10.0
		if q.distance_to(c) < Rp + 30:
			h.draw_circle(q, 7, Hud.NAVY, true, -1, true)
			h.draw_circle(q, 5, Hud.TEAL, true, -1, true)
	var a := aimp + sway
	var q := c + (Vector2(a.x, -a.y) * Rp / 10.0).limit_length(Rp + 26)
	var okc := draw >= 1.0 and anc >= 0.9 and anc < _sweet()
	h.draw_arc(q, 17, 0, TAU, 32, Color.BLACK, 5, true)
	h.draw_arc(q, 17, 0, TAU, 32, Hud.TEAL if okc else (Hud.CORAL if anc >= _sweet() else Color.WHITE), 3, true)
	h.draw_circle(q, 3.0, Hud.CORAL, true, -1, true)
	h.draw_arc(c, Rp + 39, -PI / 2, -PI / 2 + TAU * clampf(1.0 - st_t / ARROW_T, 0, 1), 64, Hud.GOLD if st_t < ARROW_T - 6.0 else Hud.CORAL, 6, true)
	# painel do arqueiro
	var px := c.x - 210.0
	var py := c.y + Rp + 62.0
	h.slab(Rect2(px - 14, py - 16, 448, 104), Color(Hud.NAVY, 0.9), 12)
	h.text(Vector2(px, py + 4), "CORDA", 19, Hud.WHITE, "destaque", -1)
	var sw := _sweet()
	if draw < 1.0:
		h.bar(Rect2(px + 100, py - 3, 150, 14), clampf(draw, 0, 1), Hud.GOLD)
		h.text(Vector2(px + 268, py + 4), "puxando" if draw > 0.02 else "", 18, Hud.DIM, "texto_forte", -1)
	else:
		h.bar(Rect2(px + 100, py - 3, 150, 14), clampf(anc / 5.0, 0, 1), Hud.TEAL, Vector2(0.9 / 5.0, sw / 5.0))
		h.text(Vector2(px + 268, py + 4), "ancorando" if anc < 0.9 else ("FIRME: SOLTE" if anc < sw else "tremendo"), 18, Hud.TEAL if anc >= 0.9 and anc < sw else Hud.CORAL, "texto_forte", -1)
	h.text(Vector2(px, py + 36), "BRAÇO", 19, Hud.WHITE, "destaque", -1)
	h.bar(Rect2(px + 100, py + 29, 150, 14), arm, Hud.TEAL if arm > 0.4 else Hud.CORAL)
	h.text(Vector2(px, py + 68), "AR", 19, Hud.WHITE, "destaque", -1)
	h.bar(Rect2(px + 100, py + 61, 150, 14), air, Hud.TEAL if air > 0.3 else Hud.CORAL)
	h.text(Vector2(px + 268, py + 68), "PRESO" if holding else "", 18, Hud.TEAL, "texto_forte", -1)
	h.hint("Segure {a} para puxar e ancorar, {mouse} mira contra o vento, {b} prende o ar, solte {a}  ·  {x} descansa", h.H - 50, 22)


func _bot(_dt: float) -> void:
	Ctl.bot_btn = {}
	Ctl.bot_aim = Vector2.ZERO
	if st != "mira":
		seen = []
		return
	if seen.is_empty():
		bot_read = rng.randf_range(0.35, 1.25)
	# compensa o vento que lê nas bandeiras (com erro de leitura) e enxerga a mira com atraso, como uma pessoa
	seen.append(aimp + sway + _drift(wind) * bot_read)
	if seen.size() > 13:
		seen.remove_at(0)
	var e := -(_drift(wind) * bot_read + aimp + sway * 0.3)
	Ctl.bot_aim = Vector2(clampf(e.x * 0.12, -0.10, 0.10), -clampf(e.y * 0.12, -0.10, 0.10))
	Ctl.bot_btn["b"] = anc > 0.4
	var good: bool = (seen[0] as Vector2).length() < 1.5 + maxf(0.0, anc - 2.0) * 0.6
	Ctl.bot_btn["a"] = not (st_t > 1.0 and anc > 1.0 and good)
