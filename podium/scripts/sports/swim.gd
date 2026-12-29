extends Sport
## Natação em piscina de 50 m: as 41 provas de 2028, dos 50 m aos 1500 m, medley e revezamentos.
## A física está em NadoFis (swim_phys.gd) e é a mesma para o jogador e para os rivais: arrasto com o quadrado da
## velocidade, potência crítica e tanque anaeróbio, frequência e comprimento de braçada, fôlego, submerso e viradas.
## Aqui ficam as fases da prova, o comando de cada nado, a cabeça dos rivais (`_ia`), as trocas do revezamento, o
## desenho e as câmeras. A tela está em NadoTela (swim_hud.gd) e o cenário em PropsNado.
## Provas longas: as voltas do meio passam depressa (`_zonas`), na mesma física, entre um ponto de decisão e outro.

const Bn = preload("res://scripts/athlete/bones.gd")
const LANE := 2.5
const Y := -0.12
const PAT := {"livre": ["left", "right"], "costas": ["left", "right"], "peito": ["down", "up"], "borboleta": ["down", "up"]}
const SEED := [3, 4, 2, 5, 1, 6, 0, 7]                                             # raia de cada colocado na eliminatória
const FLIGHT_TIME := NadoFis.VOO
const SOLTA := 0.45                # do comando até os pés largarem o bloco, na troca do revezamento
const TOL_TROCA := 0.03            # tolerância do equipamento oficial
const BANDEIRA := 5.0              # bandeirolas a 5 m da parede
const NADOS := ["borboleta", "costas", "peito", "livre"]


## Trilha de ritmo que só ouve as teclas do nado: as outras (respirar, tocar a parede) ficam livres.
class NadoTrilha extends Rhythm:
	var used: Array = []
	func _init(g: Callable, j: Callable, f := 2.0) -> void:
		super(g, j, f)
	func _press(k: String) -> void:
		if k in used:
			super(k)


var fis: NadoFis
var strokes: Array = []            # nado de cada 50 m
var laps := 2
var total := 100.0
var run: Array = []
var gun := -1.0
var set_t := 0.0
var state := "prontos"             # escala, prontos, prova, entre, fora
var rounds := 1                    # 2 = eliminatória e final
var round := 0
var heat: Array = []               # resultado da eliminatória
var rh: NadoTrilha
var my_q := 0.75
var media_q := 0.75                # qualidade média do jogador: é com ela que ele nada nas voltas aceleradas
var water: AguaPiscina
var amb: Environment
var fx: Array = []
var fem := false
var warned := false
var touch_t := -9.0                # quando a primeira mão tocou (toque de duas mãos)
var kick_t := 9.0                  # tempo desde a última pernada submersa
var splits: Array = []
var contador: Array = []           # placas submersas de voltas, uma por raia
var ref: Athlete                   # árbitro de partida
var ref_p: Dictionary = {}
var sb: Dictionary = {}            # placar físico
var wr: Node3D                     # linha do recorde
var chegadas: Array = []            # colocação e tempo projetados em cada raia
var dolly: Node3D                  # câmera de trilho
var msg := ""
var msg_t := 9.0
var msg_c := Color.WHITE
# voltas aceleradas e decisões
var zonas: Array = []
var rapido := false
var vel_t := 1.0                   # quantas vezes o relógio da prova corre
var pula := -1                     # trecho acelerado que o jogador dispensou
var ritmo := 0                     # -2 a 2: degrau de potência escolhido para a prova
var vai_ate := -1.0                # até onde vai junto com um ataque
var alerta := {}                   # {i, t}: um rival atacou
var painel_t := 9.0                # tempo do quadro de decisão na tela
var visto := {}                    # o que se viu ao respirar: {txt, lado, t}
var conta := 0                     # braçadas desde as bandeirolas (costas)
var conta_alvo := 0
var conta_volta := 0               # braçadas nesta volta
var braco := ""                    # último braço que puxou no crawl
var _pensa := 0.0
# plano de ritmo das provas de 400 m para cima
const PLANOS := [["SAIR FORTE", "água limpa na frente, final sofrido", 1.0], ["PARCIAIS IGUAIS", "o gasto mais econômico", 0.0], ["CRESCER", "guarda o tanque e ataca no fim", -1.0]]
var plano := 1
var passagens: Array = []          # para cada plano, a passagem prevista de cada 50 m
var ataque_t := 0.0                # há quanto tempo o jogador força no meio da prova
var respondeu := false
var ultimos := false
# revezamento
var rev := false
var medley4 := false
var misto := false
var leg_laps := 0
var time_de: Array = []            # people[i] -> 4 pessoas, na ordem das pernas
var corpo_ix: Array = []           # people[i] -> 4 índices em ath
var banco: Array = []              # candidatos do jogador (4, ou 8 no misto: homem e mulher de cada nado)
var banco_ix: Array = []
var ordem: Array = []              # índices em banco, um por perna
var linha := 0                     # linha escolhida no quadro da equipe
var aviso := ""
var aviso_t := 9.0
var sub_cam := false
var corte := false


# ------------------------------------------------------------------ elenco

func _casting() -> Array:
	leg_laps = int(ev["p"].get("perna", 0))
	rev = leg_laps > 0
	misto = rev and str(ev.get("sexo", "")) == "x"
	medley4 = rev and str(ev["p"]["nados"][0]) == "costas"
	var out: Array = []
	if rev:
		if time_de.is_empty():
			_times()
		corpo_ix.clear()
		for i in people.size():
			var ix: Array = []
			var quem: Array = banco if i == me else time_de[i]
			for q: Dictionary in quem:
				ix.append(out.size())
				out.append([q, str(ev.get("kit", "natacao"))])
			corpo_ix.append(ix)
		banco_ix = (corpo_ix[me] as Array).duplicate()
		corpo_ix[me] = ordem.map(func(k: int) -> int: return banco_ix[k])
	else:
		out = super()
	if ref_p.is_empty():
		ref_p = Person.create("USA", "f", "tecnico", rng)
		ref_p["juiz"] = "natacao"
	out.append([ref_p, "arbitro"])
	return out


## Quatro por país. No medley cada um tem o seu nado; no misto são dois homens e duas mulheres, em qualquer nado.
func _times() -> void:
	var nado_de: Array = []
	for k in 4:
		nado_de.append(str(ev["p"]["nados"][k * leg_laps]))
	for i in people.size():
		var p: Dictionary = people[i]
		var r := RandomNumberGenerator.new()
		r.seed = int(p["semente"]) + 811
		var time: Array = []
		if misto:
			# homem e mulher de cada nado; o país escala dois e duas
			var outro := "f" if str(p["sexo"]) == "m" else "m"
			var sx: Array = [str(p["sexo"]), str(p["sexo"]), str(p["sexo"]), outro, outro, outro, outro]
			var g := Roster.mates(p, 7, "nado", sx)
			g.push_front(p)
			_sem_xara(g)
			for q in 8:
				g[q]["perna"] = q % 4
				_aptidao(g[q], str(nado_de[q % 4]), r)
			if i == me:
				banco = g
				ordem = _melhor_misto(g)
				time = ordem.map(func(k: int) -> Dictionary: return g[k])
			else:
				var op := _combina_misto(g)
				var e: Array = op[0 if r.randf() < 0.72 else 1]
				time = (e[1] as Array).map(func(k: int) -> Dictionary: return g[k])
		else:
			var g := Roster.mates(p, 3, "nado")
			g.push_front(p)
			_sem_xara(g)
			for q in 4:
				_aptidao(g[q], str(nado_de[q]) if medley4 else "livre", r)
			var o := range(4)
			if not medley4:
				# clássico: o segundo melhor abre, o melhor fecha
				o.sort_custom(func(a: int, b: int) -> bool: return _estima(g[a], "livre", 0) < _estima(g[b], "livre", 0))
				o = [o[1], o[2], o[3], o[0]] if r.randf() < 0.75 or i == me else [o[0], o[2], o[3], o[1]]
			if i == me:
				banco = g
				ordem = o
			time = o.map(func(k: int) -> Dictionary: return g[k])
		time_de.append(time)


## Dois sobrenomes iguais na mesma equipe confundem o placar: o segundo ganha outro.
static func _sem_xara(g: Array) -> void:
	var ja := {}
	for p: Dictionary in g:
		var r := RandomNumberGenerator.new()
		r.seed = int(p["semente"]) + 97
		for k in 12:
			if not ja.has(str(p["sobrenome"])):
				break
			p["sobrenome"] = Person.create(str(p["pais"]), str(p["sexo"]), "nado", r)["sobrenome"]
		ja[str(p["sobrenome"])] = true


## Aptidão por nado, guardada na pessoa. Especialista tem um nado forte; no medley individual todos são parelhos.
static func _aptidao(p: Dictionary, forte: String, r: RandomNumberGenerator) -> void:
	var e := {}
	for st: String in NADOS:
		e[st] = 1.0 if st == forte else r.randf_range(0.84, 0.97)
	if forte == "":
		var m := 0.0
		for st: String in NADOS:
			e[st] = r.randf_range(0.955, 1.045)
			m += float(e[st]) / 4.0
		for st: String in NADOS:
			e[st] = float(e[st]) / m
	p["aptidao"] = e


## Atributo de uma pessoa nesta prova. Metade do talento do jogador vem da média de uma final: o resto é o comando.
func _attr(i: int, p: Dictionary, k: String) -> float:
	if i == me:
		return lerpf(Atributos.v(p, k), 0.80, 0.55)
	return clampf(Atributos.v(p, k) + [-0.12, 0.0, 0.1][dif], 0.05, 1.1)


func _corpo(i: int, p: Dictionary) -> Dictionary:
	if not p.has("aptidao"):
		var r := RandomNumberGenerator.new()
		r.seed = int(p.get("semente", 1)) + 811
		_aptidao(p, "" if strokes.count(strokes[0]) < strokes.size() else str(strokes[0]), r)
	var fk := float(NadoFis.FEM[_nado_de(p)]) if str(p["sexo"]) == "f" else 1.0
	var c := NadoFis.corpo(func(k: String) -> float: return _attr(i, p, k), fk, p["aptidao"])
	if fadiga(i) > 0.0:
		c["w0"] = float(c["w0"]) * (1.0 - 0.10 * fadiga(i))
	return c


func _nado_de(p: Dictionary) -> String:
	var e: Dictionary = p["aptidao"]
	var m := "livre"
	for st: String in e:
		if float(e[st]) > float(e[m]) + 0.0001:
			m = st
	return m if rev else str(ev["p"]["nados"][0])


## Tempo estimado de uma pessoa numa perna. A primeira paga a reação e sai parada; as outras saem no embalo.
func _estima(p: Dictionary, st: String, k: int) -> float:
	var fk := float(NadoFis.FEM[st]) if str(p["sexo"]) == "f" else 1.0
	var c := NadoFis.corpo(func(a: String) -> float: return _attr(people.size(), p, a) if not p.get("eu", false) else _attr(me, p, a), fk, p["aptidao"])
	var base: float = {"livre": 47.6, "costas": 52.6, "peito": 58.9, "borboleta": 50.6}[st] * (leg_laps / 2.0) * (1.045 if leg_laps > 2 else 1.0)
	return base * pow(NadoFis.nivel(c, st) * pow(fk, 0.45), -1.0 / 3.0) + (0.55 if k == 0 else 0.0)


## As seis escalações possíveis do misto (dois homens e duas mulheres), da mais rápida para a mais lenta.
func _combina_misto(g: Array) -> Array:
	var op: Array = []
	var troca := 0 if str(g[0]["sexo"]) == "m" else 4
	for m in 16:
		if (m & 1) + ((m >> 1) & 1) + ((m >> 2) & 1) + ((m >> 3) & 1) != 2:
			continue
		var e: Array = []
		var tt := 0.0
		for k in 4:
			var q := k + (troca if (m >> k) & 1 else 4 - troca)
			e.append(q)
			tt += _estima(g[q], str(ev["p"]["nados"][k * leg_laps]), k)
		op.append([tt, e])
	op.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	return op


func _melhor_misto(g: Array) -> Array:
	return (_combina_misto(g)[0][1] as Array).duplicate()


## O nadador de people[i] que está na água (ou o da perna k).
func nad(i: int, k := -1) -> Athlete:
	if not rev:
		return ath[i]
	return ath[corpo_ix[i][clampi(k if k >= 0 else int(run[i]["leg"]) if i < run.size() else 0, 0, 3)]]


func A(i := -1) -> Athlete:
	return nad(me if i < 0 else i)


func athlete_of(i: int) -> Athlete:
	return null if ath.is_empty() or i < 0 or i >= people.size() else nad(i)


func pessoa(i: int, k := -1) -> Dictionary:
	return people[i] if not rev else time_de[i][clampi(k if k >= 0 else int(run[i]["leg"]), 0, 3)]


# ------------------------------------------------------------------ montagem

func _setup() -> void:
	fem = ev["sexo"] == "f"
	strokes = ev["p"]["nados"]
	laps = strokes.size()
	total = laps * 50.0
	rounds = 2 if bool(ev["p"].get("series", false)) and not ev.has("fase") and etapa.is_empty() else 1
	var sx: Array = ["f" if fem else "m"]
	if misto:
		sx = ["m", "m", "f", "f"]
	fis = NadoFis.new(strokes, leg_laps, sx)
	var fa: Array = ev["p"]["faixa"]
	fis.calibra(lerpf(float(fa[0]), float(fa[1]), 0.30))
	zonas = _zonas()
	water = Venues.pool(self, 50.0, 8 * LANE + 5.0, PropsNado.DEPTH, {"agua": {"raias": range(9).map(func(k: int) -> float: return (k - 4) * LANE)}})
	water.sozinha = false
	for n in get_children():
		if n is WorldEnvironment:
			amb = (n as WorldEnvironment).environment
	PropsNado.raias(self)
	var o := PropsNado.borda(self)
	sb = o["placar"]
	dolly = o["trilho"]
	wr = o["recorde"]
	chegadas = PropsNado.chegadas(self)
	for i in people.size():
		var f := Fx.burst(self, "agua", 46)
		f.one_shot = false
		f.explosiveness = 0.1
		f.lifetime = 0.55
		fx.append(f)
	for a in ath:
		if a != ath[-1]:
			Gear.goggles(a)
	ref = ath[-1]
	ref.position = Vector3(-24.2, 0.45, -15.6)
	ref.rotation.y = 0.0
	ref.play("parado", {"blend": 0.0})
	var lanes: Array = []
	for i in people.size():
		lanes.append(SEED[(i - me + 8) % 8])
	_new_round(lanes)
	if tem_plano():
		for k in PLANOS.size():
			passagens.append(fis.ensaia(run[me]["c"], float(PLANOS[k][2])))
	if total >= 800.0 and not rev:
		contador = PropsNado.contador(self)
	intro_len = 5.0


## Trechos que passam depressa, em metros da prova do jogador. Entre eles: saída, viradas de decisão, trocas e final.
func _zonas() -> Array:
	if bool(ev["p"].get("corrido", false)):
		return []
	if rev:
		return [[42, 186], [228, 386], [428, 586], [628, 692]] if leg_laps == 4 else [[128, 186], [228, 286]]
	if total >= 1500.0:
		return [[65, 292], [315, 592], [615, 892], [915, 1192], [1215, 1392]]
	if total >= 800.0:
		return [[65, 192], [215, 392], [415, 592], [615, 692]]
	if total >= 400.0:
		return [[65, 142], [165, 292]] if strokes.count(strokes[0]) == laps else [[65, 92], [130, 192], [230, 292]]
	return []


## De 400 m para cima, individual: o jogador escolhe como gastar o tanque antes da largada.
func tem_plano() -> bool:
	return total >= 400.0 and not rev


func fundo() -> bool:
	return not zonas.is_empty()


## Quantas vezes o relógio corre nos trechos acelerados.
func _pressa() -> float:
	return {1500: 12.5, 800: 9.0, 400: 6.5}.get(int(total), 5.0) as float if not (rev and leg_laps == 4) else 9.0


## Monta (ou remonta, para a final) a prova: raias, corpo e jeito de cada nadador.
func _new_round(lanes: Array) -> void:
	run.clear()
	gun = -1.0
	state = "prontos"
	my_q = 0.75
	media_q = 0.75
	splits.clear()
	touch_t = -9.0
	rapido = false
	vel_t = 1.0
	pula = -1
	ataque_t = 0.0
	respondeu = false
	ultimos = false
	ritmo = 0
	vai_ate = -1.0
	alerta = {}
	conta = 0
	var final := round == rounds - 1
	for i in people.size():
		var c := _corpo(i, pessoa_ini(i))
		var r := NadoFis.novo(c)
		var e := Atributos.estilo(people[i])
		var reg := _attr(i, people[i], "ritmo")
		r.merge({"lane": lanes[i], "react": clampf(0.700 - 0.10 * (_attr(i, pessoa_ini(i), "bloco") - 0.5) + rng.randfn(0.0, 0.018), 0.57, 0.84), "gear": 0, "L": 0.0,
			"dive": 0.8, "dsq": "", "fault": -1, "era": "bloco", "ph": rng.randf(), "v_med": total / fis.curva_t,
			# jeito de nadar a prova: sai na frente (1) ou fecha forte (-1)
			"frente": clampf((float(e["ritmo"]) - 0.5) * 2.2 + rng.randfn(0.0, 0.25), -1.0, 1.0), "risco": float(e["risco"]), "ler": float(e["ler"]), "var": float(e["var"]),
			"erra": (1.05 - reg) * rng.randfn(0.0, 0.10), "fase": rng.randf() * TAU, "q0": 0.0, "pensa": 0.0, "push": -1.0, "ataca": -1.0, "guarda": 0.02 if final else 0.12,
			"base": 1.0, "cic": 0.0, "pe": -1.0, "embala": false, "toque_t": -1.0, "trocas": [], "saindo": [], "toque": 0.0, "cola": 0, "lz": 0.0, "zig": ""}, true)
		_afina(i, r)
		if i != me and final and rng.randf() < 0.03:
			# de vez em quando um rival toca errado no peito ou na borboleta e é desclassificado
			var opts: Array = []
			for lp in laps:
				if strokes[lp] in ["peito", "borboleta"] and not fis.fim_da_perna(lp):
					opts.append(lp)
			if not opts.is_empty():
				r["fault"] = opts[rng.randi() % opts.size()]
		if i != me and fundo() and not rev and float(e["agr"]) > 0.3:
			r["ataca"] = total * rng.randf_range(0.35, 0.80)
		run.append(r)
	for i in people.size():
		(fx[i] as GPUParticles3D).emitting = false
		_block(i, false)
	if sb.size() > 0:
		Props.board_text(sb, "titulo", "%s · %s" % [str(ev["prova"]).to_upper(), fase_txt("FINAL" if final else "ELIMINATÓRIA")], Vector2(0, 0.42), 0.085, Props.GOLD)
		for k in 8:
			Props.board_text(sb, "t%d" % k, "", Vector2(0.4, 0.29 - 0.095 * k), 0.08)
		for i in people.size():
			var ln := int(run[i]["lane"])
			var nome := str(people[i]["sobrenome"]) if not people[i].has("time") else str(people[i]["time"])
			Props.board_text(sb, "n%d" % ln, "%d  %s  %s" % [ln + 1, people[i]["pais"], nome.to_upper().left(14)], Vector2(-0.12, 0.29 - 0.095 * ln), 0.08, Props.GOLD if i == me else Color.WHITE)
	if wr != null:
		wr.visible = false
	for l: Label3D in chegadas:
		l.visible = false


func pessoa_ini(i: int) -> Dictionary:
	return people[i] if not rev else time_de[i][0]


## Técnica do dia de quem está na água: sai dos atributos, com um pouco de cada um.
func _afina(i: int, r: Dictionary) -> void:
	var p: Dictionary = pessoa(i, int(r["leg"])) if rev else people[i]
	r["q0"] = clampf(0.56 + 0.30 * _attr(i, p, "nado") + rng.randfn(0.0, 0.03), 0.4, 0.97)
	r["q"] = r["q0"]
	r["kp"] = clampf(0.52 + 0.42 * _attr(i, p, "submerso"), 0.3, 1.0) * fis.kp_prova()
	r["vira"] = clampf(0.45 + 0.50 * _attr(i, p, "virada"), 0.2, 1.0)
	r["tq"] = r["vira"]
	r["tp"] = r["vira"]
	r["q1"] = clampf(0.55 + 0.40 * _attr(i, p, "submerso") + rng.randfn(0.0, 0.08), 0.2, 1.0)
	r["q2"] = clampf(0.55 + 0.40 * _attr(i, p, "submerso") + rng.randfn(0.0, 0.08), 0.2, 1.0)
	r["fria"] = _attr(i, p, "frieza")
	r["kick"] = 2 if total / maxf(1.0, 4.0 if rev else 1.0) <= 200.0 else (1 if total <= 400.0 else 0)
	r["breath_n"] = 2 if total <= 100.0 or float(r["fria"]) > 0.7 else 1
	r["sub_at"] = _sub_plan(i, r, int(r["lap"]))
	if i == me:
		r["q"] = 0.75
		r["kick"] = mini(int(r["kick"]), 2)


func _sub_plan(i: int, r: Dictionary, lap: int) -> float:
	var p: Dictionary = pessoa(i, int(r["leg"])) if rev and i < run.size() else (pessoa_ini(i) if rev else people[i])
	return fis.plano_sub(lap, _attr(i, p, "submerso")) - rng.randf_range(0.0, 0.8)


func _lane_z(i: int) -> float:
	return (float(run[i]["lane"]) - 3.5) * LANE + float(run[i]["lz"])


func _dir(lap: int) -> float:
	return 1.0 if lap % 2 == 0 else -1.0


func _x(s: float) -> float:
	var lap := int(clampf(s, 0.0, total - 0.001) / 50.0)
	var d := s - lap * 50.0
	return (-25.0 + d) if lap % 2 == 0 else (25.0 - d)


func fim_perna(r: Dictionary) -> float:
	return (int(r["leg"]) + 1) * leg_laps * 50.0 if rev else total


# ------------------------------------------------------------------ atletas no bloco

func _block(i: int, ready: bool, k := 0) -> void:
	var a := nad(i, k)
	var h := a.hip_h / 0.95
	if rev and not ready:
		for q in range(k, 4):
			_espera(i, q)
		if i == me:
			for q in banco_ix.size():
				if not banco_ix[q] in corpo_ix[me]:
					ath[banco_ix[q]].visible = false
	if strokes[k * leg_laps] == "costas" and k == 0:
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
	a.set_rig(_agachado(h, k > 0), 0.4)


## Posição no bloco. No revezamento os braços ficam estendidos à frente, mirando quem chega.
func _agachado(h: float, troca := false) -> Dictionary:
	if troca:
		return {"hip": Vector3(0, 0.70 * h, -0.20), "rot": Vector3(62, 0, 0), "spine": Vector3(16, 0, 0), "head": Vector3(-18, 0, 0), "al": Vector3(74, 6, 0), "ar": Vector3(74, 6, 0), "el": 8.0, "er": 8.0,
			"fl": Vector3(0.11, 0.075, 0.08), "fr": Vector3(-0.11, 0.15, -0.36), "flf": Vector3(0, -0.1, 1), "frf": Vector3(0, -0.6, 1)}
	return {"hip": Vector3(0, 0.74 * h, -0.26), "rot": Vector3(100, 0, 0), "spine": Vector3(22, 0, 0), "head": Vector3(10, 0, 0), "hl": Vector3(0.16, 0.03, 0.2), "hr": Vector3(-0.16, 0.03, 0.2), "hlp": Vector3(0.6, 0, -1), "hrp": Vector3(-0.6, 0, -1), "hlf": Vector3(0, -1, 0.4), "hrf": Vector3(0, -1, 0.4), "hln": Vector3(0, -0.2, -1), "hrn": Vector3(0, -0.2, -1),
		"fl": Vector3(0.11, 0.075, 0.08), "fr": Vector3(-0.11, 0.15, -0.36), "flf": Vector3(0, -0.1, 1), "frf": Vector3(0, -0.6, 1)}


## Quem ainda vai nadar (ou já nadou) espera de pé atrás do bloco.
func _espera(i: int, k: int) -> void:
	var a := nad(i, k)
	a.position = Vector3(-26.75 - 0.42 * (k % 2), 0.0, _lane_z(i) + [-0.15, 0.62, -0.72, 0.30][k])
	a.rotation.y = PI / 2
	a.play("parado", {"blend": 0.0, "from": float(k) + float(i) * 0.37})


func _intro_cam(u: float) -> void:
	var z := _lane_z(me)
	cam.to(Vector3(lerpf(-21.2, -22.2, u), lerpf(3.0, 1.7, u), z + lerpf(8, 3.0, u)), Vector3(-25.2, 1.3, z), 42, 3.0)


func _play() -> void:
	if rev:
		state = "escala"
		set_t = 30.0
		Sfx.play("ui_ok", 0.5)
		return
	if tem_plano():
		state = "plano"
		set_t = 25.0
		return
	_marks()


## Escolha do plano de ritmo, com as passagens que ele pede.
func _escolhe_plano(dt: float) -> void:
	set_t -= dt
	var dx := int(Ctl.hit("right")) - int(Ctl.hit("left"))
	if dx != 0:
		plano = clampi(plano + dx, 0, PLANOS.size() - 1)
		Sfx.play("ui_move")
	if Ctl.hit("a") or Ctl.hit("ok") or set_t <= 0.0:
		Sfx.play("ui_ok")
		note("plano %s, previsto %s" % [str(PLANOS[plano][0]).to_lower(), Sport.fmt_time(float(passagens[plano][-1]))])
		_marks()


## Segundos de atraso (+) ou de vantagem (-) para o plano na última passagem.
func contra_plano(k := -1) -> float:
	var sp: Array = run[me]["sp"]
	k = sp.size() - 1 if k < 0 else k
	if passagens.is_empty() or k < 0 or k >= (passagens[plano] as Array).size():
		return 0.0
	return float(sp[k]) - float(passagens[plano][k])


# ------------------------------------------------------------------ escalação do revezamento

func nado_perna(k: int) -> String:
	return str(strokes[k * leg_laps])


## Quadro da equipe: quem nada cada perna. No misto troca-se o homem pela mulher do mesmo nado.
func _escala(dt: float) -> void:
	set_t -= dt
	aviso_t += dt
	var dy := int(Ctl.hit("down")) - int(Ctl.hit("up"))
	var dx := int(Ctl.hit("right")) - int(Ctl.hit("left"))
	if dy != 0:
		linha = wrapi(linha + dy, 0, 4)
		Sfx.play("ui_move")
	if dx != 0:
		Sfx.play("ui_move")
		if misto:
			ordem[linha] = (int(ordem[linha]) + 4) % 8
		else:
			var o := wrapi(linha + dx, 0, 4)
			var g: int = ordem[linha]
			ordem[linha] = ordem[o]
			ordem[o] = g
			linha = o
	if Ctl.hit("a") or Ctl.hit("ok") or set_t <= 0.0:
		if misto and _homens() != 2:
			if set_t <= 0.0:
				ordem = _melhor_misto(banco)
			else:
				aviso = "O misto pede dois homens e duas mulheres"
				aviso_t = 0.0
				Sfx.play("erro")
				return
		_confirma_escala()
		_marks()


func _homens() -> int:
	var n := 0
	for k: int in ordem:
		n += int(str(banco[k]["sexo"]) == "m")
	return n


func _confirma_escala() -> void:
	time_de[me] = ordem.map(func(k: int) -> Dictionary: return banco[k])
	corpo_ix[me] = ordem.map(func(k: int) -> int: return banco_ix[k])
	for q: int in banco_ix:
		ath[q].visible = q in corpo_ix[me]
	run[me]["c"] = _corpo(me, time_de[me][0])
	_block(me, false)
	Sfx.play("ui_ok")
	note("escalação %s" % ", ".join(time_de[me].map(func(p: Dictionary) -> String: return str(p["sobrenome"]))))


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


# ------------------------------------------------------------------ ritmo do jogador

## Notas da trilha. No peito a pernada vem logo depois da puxada e o resto do ciclo é deslize: a folga entre as
## notas é o tempo de deslizar.
func _new_rhythm(lap: int) -> void:
	var st: String = strokes[mini(lap, laps - 1)]
	var pat: Array = PAT[st]
	var gen := func(i: int) -> Dictionary: return {"b": 1.0 + i, "k": pat[i % 2]}
	if st == "peito":
		gen = func(i: int) -> Dictionary:
			return {"b": 1.0 + 2.0 * (i / 2) + (0.96 * NadoFis.ativo(float(run[me]["sr"])) if i % 2 else 0.0), "k": pat[i % 2]}
	rh = NadoTrilha.new(gen, _judge, 2.0 * float(run[me]["sr"]) if not run.is_empty() else 1.6)
	rh.single_allowed = st in ["livre", "costas"]
	rh.used = pat
	rh.window = 0.2 * Sport.ease_k()
	rh.perfect = 0.065 * Sport.ease_k()
	if st == "peito":
		rh.window = 0.17 * Sport.ease_k()


func _judge(n: Dictionary, q: float, g: String) -> void:
	my_q = lerpf(my_q, q, 0.15)
	media_q = lerpf(media_q, my_q, 0.05)
	Sfx.play("bracada", 0.55 if q > 0 else 0.3, rng.randf_range(0.9, 1.1))
	if g in ["ruim", "perdeu"]:
		my_q = maxf(0.15, my_q - 0.02)
	var st: String = strokes[int(run[me]["lap"])]
	if st in ["livre", "costas"]:
		braco = str(n["k"])
		conta_volta += 1
		if st == "costas" and conta_alvo > 0:
			conta += 1
	elif str(n["k"]) == PAT[st][0]:
		conta_volta += 1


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
	rapido = false
	for i in people.size():
		(fx[i] as GPUParticles3D).emitting = false
	after(2.2, func() -> void: finish(_order(true), 1.4))


# ------------------------------------------------------------------ laço

func _tick(dt: float) -> void:
	msg_t += dt
	painel_t += dt
	if visto.has("t"):
		visto["t"] = float(visto["t"]) + dt
	match state:
		"escala":
			_escala(dt)
		"plano":
			_escolhe_plano(dt)
		"entre":
			set_t -= dt
			if set_t <= 0.0:
				round += 1
				var lanes: Array = []
				lanes.resize(people.size())
				for k in heat.size():
					lanes[index_of(heat[k]["p"])] = SEED[k]
				_new_round(lanes)
				_marks()
		"prontos":
			_prontos(dt)
		"prova":
			_corre(dt)
		"fora":
			_fora(dt)
	_cams()


func _prontos(dt: float) -> void:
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


## O relógio da prova. Nos trechos acelerados corre várias vezes por quadro, sempre com a mesma conta.
func _corre(dt: float) -> void:
	_trecho(dt)
	var tt := dt * vel_t
	var n := maxi(1, ceili(tt * 24.0))
	for k in n:
		_passo(tt / n)
		if state != "prova" or (rapido and not _na_zona()):
			break
	_resposta(dt)
	_extras()
	if not ultimos and total >= 800.0 and not rev and float(run[me]["s"]) >= total - 105.0:
		# regra: aviso sonoro quando faltam duas piscinas e cinco metros
		ultimos = true
		Sfx.play("sino", 0.7)
		hud.pop("ÚLTIMOS 100 m", Hud.GOLD, Vector2(hud.W * 0.5, hud.H * 0.3), 1.0)
	decisivo = smoothstep(0.75, 1.0, float(run[me]["s"]) / total)
	hype_base = 0.4 + 0.45 * clampf(float(run[me]["s"]) / total, 0, 1)
	var r: Dictionary = run[me]
	if state == "prova" and float(r["done"]) > 0.0:
		r["fim_real"] = float(r.get("fim_real", 0.0)) + dt
		var falta := run.any(func(q: Dictionary) -> bool: return float(q["done"]) < 0.0)
		if float(r["fim_real"]) > 4.2 and (not falta or float(r["fim_real"]) > (7.0 if fundo() else 4.2)):
			_round_over()


## Desclassificado no meio da prova: os outros seguem nadando e ele perde o embalo e boia.
func _fora(dt: float) -> void:
	if gun < 0.0:
		return
	gun += dt
	for i in people.size():
		if i != me:
			_swim(i, dt)
	_extras()
	var r: Dictionary = run[me]
	if r.has("queima"):
		# o colega que saltou cedo cai na água e volta à tona
		var k := int(r["leg"]) + 1
		var a := nad(me, k)
		var t0 := float(r["queima"])
		r["queima"] = t0 + dt
		var u := clampf(t0 / FLIGHT_TIME, 0.0, 1.0)
		var x := -25.0 + fis.alcance_voo(r) * u + 0.9 * (1.0 - exp(-maxf(0.0, t0 - FLIGHT_TIME) * 2.0))
		if Sport.draw_anim:
			if u < 1.0:
				a.position = Vector3(x - 0.30 * (1.0 - smoothstep(0.0, 0.78, u)), entry_height(u, a.hip_h, false) - a.hip_h, _lane_z(me))
			else:
				a.position = Vector3(x, lerpf(Y - 0.8, Y, smoothstep(FLIGHT_TIME, FLIGHT_TIME + 0.9, t0)), _lane_z(me))
				a.set_rig(Moves.boia(t0 - FLIGHT_TIME, -0.6, a.hip_h / 0.95, 0.4), 0.45)
	if r["mode"] == "bloco":
		return
	r["fora_t"] = float(r.get("fora_t", 0.0)) + dt
	r["mt"] = float(r["mt"]) + dt
	if r["mode"] != "fim":
		var v := float(r["v"]) * exp(-dt * 1.6)
		r["v"] = v
		r["s"] = minf(float(r["s"]) + v * dt, (int(r["lap"]) + 1) * 50.0 - 0.05)
		if float(r["fora_t"]) > 0.7 and r["mode"] != "voo":
			r["mode"] = "fim"
			_toque_fim(r, 8)
			if Sport.draw_anim:
				nad(me)._snap(0.42)
	_place(me, dt)


func _na_zona() -> bool:
	return _zona() >= 0


func _zona() -> int:
	var r: Dictionary = run[me]
	if float(r["done"]) > 0.0 or (r["mode"] != "nado" and not rapido):
		return -1
	for k in zonas.size():
		if k != pula and float(r["s"]) >= float(zonas[k][0]) and float(r["s"]) < float(zonas[k][1]):
			return k
	return -1


## Entra e sai das voltas aceleradas. Lá o jogador só decide: ritmo, pernada, ir ou não com um ataque, reassumir.
func _trecho(dt: float) -> void:
	var z := _zona()
	var r: Dictionary = run[me]
	if rapido and z < 0:
		rapido = false
		corte = true
		painel_t = 0.0
		alerta = {}
		my_q = maxf(my_q, media_q)
		_new_rhythm(int(r["lap"]))
		note("volta ao ritmo normal aos %.0f m" % float(r["s"]))
	elif not rapido and z >= 0 and painel_t > 1.0:
		rapido = true
		corte = true
		note("acelera aos %.0f m" % float(r["s"]))
	var alvo := 1.0
	if rapido:
		alvo = _pressa()
		if not alerta.is_empty():
			alvo = 1.6
			alerta["t"] = float(alerta["t"]) - dt
			if float(alerta["t"]) <= 0.0:
				alerta = {}
		var dy := int(Ctl.hit("up")) - int(Ctl.hit("down"))
		if dy != 0 and not alerta.is_empty():
			if dy > 0:
				vai_ate = float(r["s"]) + 80.0
				_tell("VAI JUNTO", Hud.CORAL)
			else:
				_tell("SEGUE NO SEU RITMO", Hud.TEAL)
			alerta = {}
		elif dy != 0:
			ritmo = clampi(ritmo + dy, -2, 2)
			Sfx.play("ui_move")
		if Ctl.hit("y"):
			_troca_tecnica(r)
		_cola(r)
		if Ctl.hit("a"):
			pula = z
	elif float(r["done"]) > 0.0 and fundo():
		alvo = 5.0
	vel_t = move_toward(vel_t, alvo, dt * 16.0) if alvo > vel_t else alvo


func _passo(dt: float) -> void:
	gun += dt
	_leitura()
	for i in people.size():
		_swim(i, dt)
		if state == "fora":
			return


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


## O que a água faz entre as raias e o que cada um percebe dos outros. Lido antes de mover qualquer raia.
func _leitura() -> void:
	if gun < _pensa:
		return
	_pensa = gun + 0.22
	for i in run.size():
		var r: Dictionary = run[i]
		r["esteira"] = 0.0
		r["marola"] = 0.0
		r["zig"] = ""
		if r["mode"] != "nado":
			continue
		var puxa := [0.0, 0.0]
		for j in run.size():
			var o: Dictionary = run[j]
			if absi(int(o["lane"]) - int(r["lane"])) != 1 or o["mode"] != "nado" or int(o["lap"]) != int(r["lap"]):
				continue
			var gap := float(o["s"]) - float(r["s"])
			# Quem vem com a cabeça na altura do quadril do vizinho pega a esteira; ombro a ombro, a onda de proa dele.
			# Colado na raia daquele lado as duas coisas aumentam; do outro lado, quase somem.
			var lado := int(o["lane"]) - int(r["lane"])
			var perto: float = [1.0, 1.35, 0.45][lado * int(r["cola"])]
			var est := (1.0 - smoothstep(0.0, 1.1, absf(gap - 1.7))) * perto
			puxa[int(lado > 0)] = est
			if est > float(r["esteira"]):
				r["esteira"] = est
				r["zig"] = str(people[j]["pais"])
			r["marola"] = maxf(float(r["marola"]), (1.0 - smoothstep(0.0, 0.6, absf(gap - 0.55))) * perto)
		if i != me and fundo() and not rev:
			# o rival que lê a prova encosta na raia de quem o puxa e foge da onda dos outros
			r["cola"] = 0 if maxf(puxa[0], puxa[1]) < 0.65 - 0.4 * float(r["ler"]) else (1 if puxa[1] > puxa[0] else -1)
		if i != me and not rapido and rev:
			continue
		if i != me and float(r["ataca"]) > 0.0 and float(r["s"]) >= float(r["ataca"]):
			_ataque(i, r)


## O jogador força no meio da prova longa: quem está perto decide se vai junto ou deixa ir.
func _resposta(dt: float) -> void:
	if rev or not fundo() or float(run[me]["done"]) > 0.0:
		return
	var r: Dictionary = run[me]
	var forca: bool = (ritmo == 2 or float(r["s"]) < vai_ate) if rapido else (r["mode"] == "nado" and int(r["gear"]) == 1)
	if not forca:
		if not rapido and r["mode"] != "nado":
			return
		ataque_t = maxf(0.0, ataque_t - dt * 0.5)
		if ataque_t <= 0.0:
			respondeu = false
		return
	ataque_t += dt
	if respondeu or ataque_t < 1.6 or total - float(r["s"]) < 70.0 or float(r["s"]) < 60.0:
		return
	respondeu = true
	var foram: Array = []
	for i in run.size():
		var o: Dictionary = run[i]
		if i == me or o["mode"] in ["fim", "bloco"] or absf(float(o["s"]) - float(r["s"])) > 3.0:
			continue
		var d := decide(i, {"placar": _placar(i), "resta": 1.0 - float(o["s"]) / total})
		var sobra := float(o["W"]) - fis.w_em(float(o["s"]))
		if vale(d, clampf(0.36 + sobra * 2.2, 0.05, 0.95), 1.0, 0.8) > 0.0:
			o["push"] = float(o["s"]) + 70.0
			foram.append(str(people[i]["pais"]))
	var tx := "NINGUÉM RESPONDEU" if foram.is_empty() else "%s %s JUNTO" % [", ".join(foram.slice(0, 3)), "FOI" if foram.size() == 1 else "FORAM"]
	hud.pop(tx, Hud.TEAL if foram.is_empty() else Hud.CORAL, Vector2(hud.W * 0.5, hud.H * 0.3), 0.8)
	note("ataque do jogador: " + tx.to_lower())


## Um rival com reserva tenta quebrar o grupo no meio da prova longa.
func _ataque(i: int, r: Dictionary) -> void:
	r["ataca"] = -1.0
	var d := decide(i, {"placar": _placar(i), "resta": 1.0 - float(r["s"]) / total})
	var sobra := float(r["W"]) - fis.w_em(float(r["s"]))
	if vale(d, clampf(0.45 + sobra * 2.0, 0.05, 0.95), 1.0, 0.8) <= 0.0:
		return
	r["push"] = float(r["s"]) + 75.0
	if absf(float(r["s"]) - float(run[me]["s"])) < 4.0 and float(run[me]["done"]) < 0.0:
		if rapido:
			alerta = {"i": i, "t": 3.2}
			Sfx.play("ui_move", 0.7, 1.3)
		else:
			hud.pop("%s ATACOU" % str(people[i]["pais"]), Hud.CORAL, Vector2(hud.W * 0.5, hud.H * 0.3), 0.8)
		note("%s ataca aos %.0f m" % [people[i]["pais"], float(r["s"])])


## -1 perdendo de longe, 1 ganhando.
func _placar(i: int) -> float:
	var s := float(run[i]["s"])
	var melhor := 0.0
	for j in run.size():
		if j != i:
			melhor = maxf(melhor, float(run[j]["s"]))
	return clampf((s - melhor) / 3.0, -1.0, 1.0)


# ------------------------------------------------------------------ a cabeça dos rivais

## Ritmo, pernada e técnica. A potência parte do orçamento do próprio tanque (`orcamento`): o jeito do atleta decide
## se gasta antes ou depois, o atributo `ritmo` decide quanto ele erra a conta, e o vizinho que ele vê o tira do plano.
func _ia(i: int, r: Dictionary) -> void:
	if gun < float(r["pensa"]):
		return
	r["pensa"] = gun + 0.32 + 0.2 * float(r["var"])
	var ini := int(r["leg"]) * leg_laps * 50.0
	var fim := fim_perna(r)
	var u := clampf((float(r["s"]) - ini) / (fim - ini), 0.0, 1.0)
	var falta := fim - float(r["s"])
	var f := 1.0 + 0.085 * (float(r["frente"]) + (0.45 if fim - ini <= 200.0 else 0.0)) * (1.0 - 2.1 * u)
	f *= 1.0 + float(r["erra"]) * sin(float(r["fase"]) + u * 6.0)
	if float(r["push"]) > float(r["s"]):
		f *= 1.10
	# disputa ombro a ombro no fim: quem lê bem responde antes
	if falta < 40.0 + 30.0 * float(r["ler"]) and float(r["W"]) > 0.08:
		f *= 1.0 + 0.10 * float(r["risco"]) * (1.0 - clampf(absf(_placar(i)), 0.0, 1.0))
	# prova longa: guarda um resto para o sprint dos últimos 100 m
	var guarda := maxf(float(r["guarda"]), 0.13 if total >= 400.0 and not rev and falta > 100.0 else 0.0)
	r["arm"] = clampf(fis.orcamento(r, guarda) * f, 0.55, 4.0)
	r["gear"] = 1 if f > 1.06 or falta < 25.0 else 0
	var bat := 2 if fim - ini <= 200.0 else (1 if total <= 400.0 else 0)
	r["kick"] = 2 if falta < (100.0 if float(r["W"]) > 0.2 else 50.0) else bat
	var cansa := smoothstep(0.72, 1.0, 1.0 - float(r["W"]))
	var onda := (0.04 + 0.08 * float(r["var"])) * sin(gun * 0.9 + float(r["fase"]) * 3.0)
	var nv := 1.0 - smoothstep(0.7, 1.0, float(r["s"]) / total) * float(etapa.get("peso", 0.6)) * lerpf(0.10, -0.02, clampf(float(r["fria"]), 0.0, 1.0))
	r["q"] = clampf((float(r["q0"]) + onda - 0.10 * cansa) * nv, 0.25, 1.0)


# ------------------------------------------------------------------ um passo de um nadador

func _swim(i: int, dt: float) -> void:
	var r: Dictionary = run[i]
	var mine := i == me
	if r["mode"] == "fim":
		_place(i, dt)
		return
	if r["mode"] == "bloco":
		_sai_do_bloco(i, r, dt)
		return
	r["clock"] = gun
	r["lz"] = move_toward(float(r["lz"]), 0.45 * int(r["cola"]) if r["mode"] == "nado" else 0.0, dt * 0.30)
	if r["mode"] == "troca":
		_troca(i, r, dt)
		_place(i, dt)
		return
	var before: String = r["mode"]
	var lap0 := int(r["lap"])
	if not mine:
		_ia(i, r)
		fis.anda(r, dt, athlete_plan(i))
	elif rapido:
		_auto_me(r, dt)
	elif r["mode"] in ["sub", "nado"]:
		_me(r, dt)
	else:
		fis.anda(r, dt, game_plan)
	if mine and state == "fora":
		return
	r["L"] = 1.0 - float(r["W"])
	if r["mode"] == "sub" and before == "voo":
		Fx.at(fx[i], Vector3(_x(float(r["s"])) - 0.10, Y, _lane_z(i)))
		if mine or absi(int(r["lane"]) - int(run[me]["lane"])) == 1:
			Sfx.play("mergulho", 0.7 if mine else 0.3)
	if r["mode"] == "sub" and before in ["vira", "voo"]:
		if mine:
			_new_rhythm(int(r["lap"]))
			kick_t = 9.0
		else:
			r["sub_at"] = _sub_plan(i, r, int(r["lap"]))
	if r["mode"] == "nado" and before == "sub":
		if mine and float(r["base"]) == 1.0:
			r["base"] = _cruzeiro(r)
	if rev:
		_prepara_troca(i, r)
	if int(r["lap"]) != lap0 and not (rev and fis.fim_da_perna(lap0)):
		_parede(i, r, lap0)
	if r["mode"] == "troca" and before != "troca":
		_split(i, lap0)
		_chega_troca(i, r)
	if r["mode"] == "fim":
		if int(r["fault"]) == lap0 and r["dsq"] == "":
			r["dsq"] = "toque com uma mão"
		r["done"] = float(r["done"]) - (float(r["toque"]) if mine else 0.09 * clampf(float(r["vira"]) + rng.randfn(0.0, 0.18), 0.0, 1.0) - 0.03)
		(r["sp"] as Array)[-1] = r["done"]
		_split(i, lap0)
		_touch(i)
	if Sport.draw_anim and before != r["mode"] and r["mode"] in ["vira", "sub", "nado", "fim"]:
		# Amortece a troca das braçadas sem atrasar o relógio da prova.
		nad(i)._snap(0.42 if r["mode"] == "fim" else 0.20)
	_place(i, dt)


func _sai_do_bloco(i: int, r: Dictionary, dt: float) -> void:
	r["mt"] = float(r["mt"]) + dt
	var go := false
	if i == me:
		go = Ctl.hit("a") or gun > 1.3
		if go:
			r["react"] = gun + 0.45
			r["dive"] = clampf(1.0 - (gun - 0.16) / 0.35, 0, 1)
			hud.pop("REAÇÃO %s s" % Sport.num(float(r["react"]), 2), Hud.TEAL if float(r["dive"]) > 0.7 else Hud.GOLD)
	else:
		go = gun > float(r["react"]) - 0.45
	if go:
		r["mode"] = "voo"
		r["mt"] = 0.0
		_dive_anim(i)


## Virou: a técnica do rival varia um pouco a cada parede, e um toque errado custa a prova.
func _parede(i: int, r: Dictionary, lap0: int) -> void:
	if int(r["fault"]) == lap0 and r["dsq"] == "":
		r["dsq"] = "toque com uma mão"
	if i != me:
		r["tq"] = clampf(float(r["vira"]) + rng.randfn(0.0, 0.09) - 0.10 * smoothstep(0.7, 1.0, 1.0 - float(r["W"])), 0.0, 1.0)
		r["tp"] = r["tq"]
	else:
		r["tp"] = r["tq"]
		conta = 0
		conta_alvo = 0
		conta_volta = 0
	_split(i, lap0)


## Potência de cruzeiro do jogador: gasta o tanque inteiro até o fim da prova (ou da perna) em ritmo constante.
func _cruzeiro(r: Dictionary) -> float:
	var teto := fis.teto(r)
	return clampf(fis.orcamento(r, 0.03), 0.6, 0.90 * teto)


## Comando de potência do jogador fora da trilha: degrau de ritmo, ataque acompanhado e plano de técnica.
func _potencia(r: Dictionary) -> float:
	var a := float(r["base"]) * (1.0 + 0.045 * ritmo)
	if tem_plano():
		a *= NadoFis.curva_plano(float(PLANOS[plano][2]), float(r["s"]) / total)
	if float(r["s"]) < vai_ate:
		a *= 1.09
	return a


## Voltas aceleradas: o corpo nada com a técnica média que o jogador mostrou no controle.
func _auto_me(r: Dictionary, dt: float) -> void:
	r["arm"] = _potencia(r)
	r["q"] = lerpf(float(r["q"]), clampf(media_q, 0.35, 0.95) - 0.06 * smoothstep(0.75, 1.0, 1.0 - float(r["W"])), 1.0 - exp(-dt * 0.3))
	r["tq"] = clampf(0.45 + 0.4 * media_q, 0.0, 0.85)
	r["gear"] = 1 if ritmo > 0 or float(r["s"]) < vai_ate else (-1 if ritmo < 0 else 0)
	fis.anda(r, dt, game_plan)
	if str(r["mode"]) == "sub":
		r["sub_at"] = fis.plano_sub(int(r["lap"]), 0.76)
		r["kp"] = 0.80 * fis.kp_prova()


## Parcial de 50 m.
func _split(i: int, lap: int) -> void:
	if i != me:
		if run[i]["dsq"] != "" and absi(int(run[i]["lane"]) - int(run[me]["lane"])) <= 2 and not run[i].has("told"):
			run[i]["told"] = true
			hud.pop("%s: %s" % [str(people[i]["pais"]), run[i]["dsq"]], Hud.CORAL, Vector2(hud.W * 0.5, hud.H * 0.3), 0.8)
		return
	var sp: Array = run[me]["sp"]
	var tt := float(sp[-1])
	splits = sp
	if lap == laps - 1:
		return
	var pos := lugar(me)
	if not rapido:
		Sfx.play("mergulho", 0.4, 1.2)
		var pl := ""
		if tem_plano():
			pl = "  ·  plano %s%s" % ["+" if contra_plano() >= 0.0 else "-", Sport.num(absf(contra_plano()), 1)]
		hud.pop("%d m  ·  %s  (%s)  ·  %dº%s" % [(lap + 1) * 50, Sport.fmt_time(tt), Sport.num(tt - (float(sp[-2]) if sp.size() > 1 else 0.0), 2), pos, pl], Hud.WHITE, Vector2(hud.W * 0.5, hud.H * 0.24), 0.9)
	note("virada %d" % (lap + 1))


## Metros de prova para a classificação ao vivo. Na troca do revezamento vários param no mesmo metro: vale quem tocou antes.
func avanco(i: int) -> float:
	var r: Dictionary = run[i]
	return float(r["s"]) - (0.0001 * float(r["toque_t"]) if r["mode"] == "troca" else 0.0)


## Colocação agora, sem contar os desclassificados.
func lugar(i: int) -> int:
	var pos := 1
	for j in run.size():
		if j != i and run[j]["dsq"] == "" and (avanco(j) > avanco(i) if float(run[j]["done"]) < 0.0 or float(run[i]["done"]) < 0.0 else float(run[j]["done"]) < float(run[i]["done"])):
			pos += 1
	return pos


# ------------------------------------------------------------------ jogador

func _me(r: Dictionary, dt: float) -> void:
	r["mt"] = float(r["mt"]) + dt
	r["q"] = my_q
	if r["mode"] == "sub":
		_me_sub(r, dt)
	else:
		_me_nado(r, dt)


func _me_sub(r: Dictionary, dt: float) -> void:
	var lap := int(r["lap"])
	var d := float(r["s"]) - lap * 50.0
	if strokes[lap] == "peito":
		_me_breast(r)
		fis.submerso(r, dt)
		if r["mode"] == "nado":
			_surface(r)
		return
	# ondulação: cada pernada no tempo mantém a velocidade; rápido demais não rende
	kick_t += dt
	r["kp"] = float(r["kp"]) * exp(-dt * 1.5)
	if Ctl.hit("down"):
		var good := kick_t >= 0.3
		r["kp"] = minf(1.0, float(r["kp"]) + (0.5 if good else 0.12))
		kick_t = 0.0
		Sfx.play("bracada", 0.3, 1.4)
	r["gear"] = 1
	fis.submerso(r, dt)
	d = float(r["s"]) - lap * 50.0
	if d > fis.limite:
		if dif == 0:
			_surface(r)
			hud.pop("SUBIU NO LIMITE", Hud.GOLD)
		else:
			_dsq("passou dos 15 m submerso")
	elif Ctl.hit("a") and float(r["mt"]) > 0.25:
		_surface(r)
	elif d > 4.0 and float(r["kp"]) < 0.10 and float(r["v"]) < fis.v_nado(r) * 0.80:
		# quem não ondula perde o embalo e o corpo sobe sozinho
		_surface(r)
		_tell("SUBIU SEM EMBALO", Hud.GOLD)


func _surface(r: Dictionary) -> void:
	r["mode"] = "nado"
	r["sr"] = fis.frequencia(r, game_plan)
	_new_rhythm(int(r["lap"]))
	conta_volta = 0
	Sfx.play("bracada", 0.8, 0.8)
	note("subiu aos %.1f m" % (float(r["s"]) - int(r["lap"]) * 50.0))


## Filipina do jogador: {down} faz a braçada longa, {up} a pernada que sobe. A hora certa é quando o embalo cai até
## perto da velocidade de nado: quem sai mais rápido da parede desliza mais tempo.
func _me_breast(r: Dictionary) -> void:
	var mt := float(r["mt"])
	var alvo := float(r["alvo_t"])
	if float(r["pull"]) < 0.0:
		if Ctl.hit("down") or mt > alvo + 1.0:
			r["q1"] = clampf(1.0 - maxf(0.0, absf(mt - alvo) - 0.12 * Sport.ease_k()) / 0.6, 0, 1)
			fis.puxada_filipina(r)
			_tell("BRAÇADA NA HORA" if float(r["q1"]) > 0.9 else ("BRAÇADA CEDO" if mt < alvo else "BRAÇADA TARDE"), Hud.TEAL if float(r["q1"]) > 0.9 else Hud.GOLD)
			Sfx.play("bracada", 0.7, 0.7)
	else:
		var u := mt - float(r["pull"])
		if (Ctl.hit("up") and u > 0.2) or u > alvo + 1.0:
			r["q2"] = clampf(1.0 - maxf(0.0, absf(u - alvo) - 0.12 * Sport.ease_k()) / 0.6, 0, 1)
			fis.pernada_filipina(r)
			_tell("SUBIDA NA HORA" if float(r["q2"]) > 0.9 else ("SUBIU CEDO" if u < alvo else "SUBIU TARDE"), Hud.TEAL if float(r["q2"]) > 0.9 else Hud.GOLD)


func _me_nado(r: Dictionary, dt: float) -> void:
	var lap := int(r["lap"])
	var st: String = strokes[lap]
	var left := (lap + 1) * 50.0 - float(r["s"])
	var g := 1 if Ctl.held("x") else (-1 if Ctl.held("b") else 0)
	r["gear"] = g
	r["arm"] = _potencia(r) * [0.84, 1.0, 1.20][g + 1]
	if Ctl.hit("y"):
		_troca_tecnica(r)
	if fundo() and not rev and st in ["livre", "costas"]:
		_cola(r)
	_me_ar(r, st, dt, left)
	fis.nada(r, dt, game_plan)
	rh.freq = 2.0 * float(r["sr"])
	rh.step(dt)
	var n0 := floorf(float(r["ph"]))
	# a tecla cai na hora do gesto: puxada e pernada no peito, pernada de entrada e de saída na borboleta
	r["ph"] = rh.pos * 0.5 + (float({"peito": 0.24 * NadoFis.ativo(float(r["sr"])) - 0.5, "borboleta": -0.46}.get(st, 0.0)) + 4.0)
	if st == "borboleta" and floorf(float(r["ph"])) > n0 and int(r["ph"]) % maxi(1, int(r["breath_n"])) == 0:
		NadoFis.respira(r)
	if rev and fis.fim_da_perna(lap) and left < 6.5:
		_me_passa(r, left)
	else:
		_me_wall(r, lap, left)
	if state != "fora":
		fis.parede(r)


## {l} e {r}: encosta na raia do vizinho para pegar a esteira dele, ou volta ao meio.
func _cola(r: Dictionary) -> void:
	var dx := int(Ctl.hit("r")) - int(Ctl.hit("l"))
	if dx == 0:
		return
	var c := clampi(int(r["cola"]) + dx, -1, 1)
	var viz := int(r["lane"]) + c
	if viz < 0 or viz > 7:
		return
	r["cola"] = c
	Sfx.play("ui_move")
	if c == 0:
		_tell("MEIO DA RAIA", Hud.TEAL)
		return
	for i in run.size():
		if int(run[i]["lane"]) == viz:
			_tell("ENCOSTA NA RAIA %d (%s)" % [viz + 1, str(people[i]["pais"])], Hud.TEAL)


## {y}: a escolha de técnica de cada nado. Crawl e costas: batidas de perna. Peito: deslize. Borboleta: respiração.
func _troca_tecnica(r: Dictionary) -> void:
	Sfx.play("ui_move")
	match str(strokes[int(r["lap"])]):
		"peito":
			r["cic"] = float((int(r["cic"]) + 2) % 3 - 1)
		"borboleta": r["breath_n"] = 1 if int(r["breath_n"]) == 2 else 2
		_: r["kick"] = (int(r["kick"]) + 1) % 3
	_tell(tecnica(r), Hud.TEAL)


func tecnica(r: Dictionary) -> String:
	match str(strokes[int(r["lap"])]):
		"peito": return ["DESLIZE LONGO", "DESLIZE MÉDIO", "DESLIZE CURTO"][int(r["cic"]) + 1]
		"borboleta": return "RESPIRA A CADA BRAÇADA" if int(r["breath_n"]) == 1 else "RESPIRA A CADA DUAS"
		"costas": return ["PERNADA LEVE", "PERNADA MÉDIA", "PERNADA FORTE"][int(r["kick"])]
	return ["PERNADA DE 2 BATIDAS", "PERNADA DE 4 BATIDAS", "PERNADA DE 6 BATIDAS"][int(r["kick"])]


## Fôlego. No crawl {up} respira para o lado do braço que acabou de puxar: é desse lado que se vê o rival, e é
## também por onde entra a onda dele.
func _me_ar(r: Dictionary, st: String, dt: float, left: float) -> void:
	fis.ar(r, dt)
	if st != "livre" or not Ctl.hit("up") or float(r["bt"]) > 0.0:
		return
	var lado := (1 if braco == "right" else -1) * int(_dir(int(r["lap"])))      # raia para onde a boca vira
	var viz := int(r["lane"]) + lado
	var k := 1.0
	var txt := "RAIA LIVRE DESTE LADO"
	for j in run.size():
		var o: Dictionary = run[j]
		if int(o["lane"]) == viz:
			var gap := float(o["s"]) - float(r["s"])
			txt = "%s %s" % [str(people[j]["pais"]), "ombro a ombro" if absf(gap) < 0.25 else "%s m %s" % [Sport.num(absf(gap), 1), "na frente" if gap > 0.0 else "atrás"]]
			if gap > 0.1 and gap < 1.1:
				k = 0.72               # onda de proa na cara: entra menos ar
				txt += " · marola"
	visto = {"txt": txt, "lado": braco, "t": 0.0}
	NadoFis.respira(r, k)
	r["lado_r"] = 1.0 if braco == "right" else -1.0
	if left < 5.0:
		_tell("RESPIROU NA CHEGADA", Hud.GOLD)


## Virada e toque do jogador. left = metros até a parede.
func _me_wall(r: Dictionary, lap: int, left: float) -> void:
	var st: String = strokes[lap]
	if st == "costas" and left < BANDEIRA and conta_alvo == 0:
		# de costas não se vê a parede: das bandeirolas em diante o nadador conta as braçadas
		var passo := float(r["v_med"]) / maxf(0.4, 2.0 * float(r["sr"]))
		conta_alvo = maxi(1, roundi((left - _ideal(lap)) / maxf(0.5, passo)))
		conta = 0
		_tell("BANDEIRINHAS: CONTE %d" % conta_alvo, Hud.GOLD)
		note("bandeirinhas")
	if left > 6.0 or r.has("wall%d" % lap):
		return
	var last := lap == laps - 1
	var ideal := _ideal(lap)
	var q := -1.0
	if fis.duas_maos(lap):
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
	elif Ctl.hit("a") and (st != "costas" or left < BANDEIRA):
		q = clampf(1.0 - maxf(0.0, absf(left - ideal) - 0.25) / 1.8, 0, 1)
	if q < 0.0:
		var arrived := left <= (0.03 if last else 0.28)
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


func _ideal(lap: int) -> float:
	return 0.7 if lap == laps - 1 else (0.55 if fis.aberta(lap) and strokes[lap] != "costas" else 0.95)


# ------------------------------------------------------------------ troca do revezamento

## Fim da perna: o jogador passa a comandar quem está no bloco. {a} começa o movimento; os pés largam SOLTA depois.
func _me_passa(r: Dictionary, left: float) -> void:
	if float(r["pe"]) < 0.0 and Ctl.hit("a") and left < 6.4:
		r["pe"] = gun + SOLTA
		_embala(me)
	if float(r["pe"]) > 0.0 and gun > float(r["pe"]) + TOL_TROCA and left > 0.12:
		_queima_troca(r, left / maxf(1.0, float(r["v_med"])))


func _queima_troca(r: Dictionary, antes: float) -> void:
	if dif == 0:
		r["pe"] = gun + antes + 0.25     # no fácil os pés esperam o toque
		return
	r["trocas"].append(-antes)
	_dive_anim(me, int(r["leg"]) + 1)
	r["queima"] = 0.0
	_dsq("saída antecipada na troca")


## Quem vai nadar sobe no bloco quando o colega entra nos últimos metros. O rival calcula a saída pelo que vê chegar.
func _prepara_troca(i: int, r: Dictionary) -> void:
	var lap := int(r["lap"])
	if not fis.fim_da_perna(lap) or r["mode"] != "nado":
		return
	var left := (lap + 1) * 50.0 - float(r["s"])
	if left < 26.0 and int(r.get("subiu", 0)) <= int(r["leg"]):
		r["subiu"] = int(r["leg"]) + 1
		_block(i, true, int(r["leg"]) + 1)
		if i != me:
			# mais risco, menos folga; a mão erra alguns centésimos
			var risco := float(r["risco"])
			r["rt"] = maxf(-0.06, rng.randfn(0.235 - 0.14 * risco - 0.05 * (float(r["fria"]) - 0.6), 0.036))
	if i != me and not bool(r["embala"]) and left / maxf(1.0, float(r["v"])) < SOLTA - float(r["rt"]):
		_embala(i)


func _embala(i: int) -> void:
	run[i]["embala"] = true
	if not Sport.draw_anim or rapido:
		return
	var a := nad(i, int(run[i]["leg"]) + 1)
	var h := a.hip_h / 0.95
	var g := _agachado(h, true)
	var tras := g.duplicate()
	tras.merge({"al": Vector3(-46, 26, 0), "ar": Vector3(-46, 26, 0), "rot": Vector3(70, 0, 0)}, true)
	var frente := g.duplicate()
	frente.merge({"al": Vector3(120, 10, 0), "ar": Vector3(120, 10, 0), "rot": Vector3(74, 0, 0), "hip": Vector3(0, 0.66 * h, 0.02)}, true)
	a.play_keys([[0.0, g], [0.22, tras], [SOLTA, frente]], {"blend": 0.05})


## Tocou: o relógio da troca é a diferença entre os pés que saem e a mão que chega.
func _chega_troca(i: int, r: Dictionary) -> void:
	if i == me:
		if float(r["pe"]) > 0.0:
			r["rt"] = float(r["pe"]) - float(r["toque_t"])
			if float(r["rt"]) < -TOL_TROCA:
				_queima_troca(r, -float(r["rt"]))
				if state == "fora":
					return
	elif float(r["rt"]) < -TOL_TROCA and r["dsq"] == "":
		r["dsq"] = "saída antecipada"
	Sfx.play("bipe_fino", 0.25)
	_troca(i, r, 0.0)


func _troca(i: int, r: Dictionary, dt: float) -> void:
	r["mt"] = float(r["mt"]) + dt
	if i == me and float(r["pe"]) < 0.0:
		if Ctl.hit("a") or gun > float(r["toque_t"]) + 0.8 or rapido:
			r["pe"] = gun + SOLTA
			_embala(me)
		return
	var sai := float(r["pe"]) if i == me else float(r["toque_t"]) + float(r["rt"])
	if gun < sai:
		return
	var rt := sai - float(r["toque_t"])
	_solta_bloco(i, r)
	fis.assume(r, _corpo(i, time_de[i][int(r["leg"]) + 1]))
	r["mt"] = maxf(0.0, gun - sai)
	r["trocas"].append(rt)
	r["pe"] = -1.0
	r["embala"] = false
	r["pull"] = -1.0
	r["dive"] = 0.95
	r["base"] = 1.0
	r["era"] = "bloco"
	r.erase("punho")
	r.erase("apoios")
	r["v_med"] = total / fis.curva_t
	_afina(i, r)
	if i == me:
		touch_t = -9.0
		conta_alvo = 0
		hud.pop("TROCA %s%s s  ·  %s" % ["+" if rt >= 0.0 else "-", Sport.num(absf(rt), 2), str(pessoa(me)["sobrenome"]).to_upper()], Hud.TEAL if rt < 0.15 else Hud.GOLD)
		note("troca %.2f s" % rt)


## O corpo que salta passa por cima de quem acabou de chegar; este sai pela borda, longe da raia dos outros.
func _solta_bloco(i: int, r: Dictionary) -> void:
	(r["saindo"] as Array).append({"k": int(r["leg"]), "t": 0.0})
	_dive_anim(i, int(r["leg"]) + 1)


func _sai_da_raia(i: int, dt: float) -> void:
	for e: Dictionary in run[i]["saindo"]:
		var t0 := float(e["t"])
		e["t"] = t0 + dt
		if t0 > 9.0:
			continue
		var a := nad(i, int(e["k"]))
		var z := _lane_z(i)
		if float(e["t"]) < 8.0:
			# encosta na raia, junto da parede, e recupera o ar
			a.position = a.position.lerp(Vector3(-24.62, Y, z + 0.78), 1.0 - exp(-dt * 2.4))
			a.rotation.y = lerp_angle(a.rotation.y, PI * 0.25, 1.0 - exp(-dt * 2.0))
			a.set_rig(Moves.boia(t0, 0.0, a.hip_h / 0.95, float(i) * 0.37), 0.35 if t0 < 0.3 else 0.1)
		else:
			_espera(i, int(e["k"]))
			a.fidget()
			e["t"] = 99.0


# ------------------------------------------------------------------ chegada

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
		var better := lugar(me)
		var rec := round == rounds - 1 and float(run[me]["done"]) < float(ev.get("rm", 0.0))
		hud.say("%dº LUGAR" % better, Sport.fmt_time(run[me]["done"]) + ("  ·  RECORDE MUNDIAL" if rec else ""), Hud.GOLD if better <= 3 else Hud.WHITE, 2.4)
		Sfx.play("recorde" if rec else "bipe_fino", 0.5)
		note("toque")
	if OS.has_environment("DBG"):
		print("PLACAR %s%s r%d raia %d %s fez %.2f frente %.2f W %.2f q %.2f tq %.2f trocas %s parciais %s %s" % ["EU " if i == me else "   ", ev["id"], round, ln + 1, people[i]["pais"], float(run[i]["done"]), float(run[i]["frente"]), float(run[i]["W"]), media_q if i == me else float(run[i]["q0"]), float(run[i]["tq"]),
			str((run[i]["trocas"] as Array).map(func(x: float) -> String: return "%.2f" % x)), _parciais_txt(i), run[i]["dsq"]])
	if ln < chegadas.size():
		var l := chegadas[ln] as Label3D
		var fora: bool = run[i]["dsq"] != ""
		l.text = "DESCLASSIFICADO" if fora else "%dº  %s  %s" % [pos, str(people[i]["pais"]), Sport.fmt_time(run[i]["done"])]
		l.modulate = Hud.CORAL if fora else (Hud.GOLD if pos == 1 else (Hud.TEAL.lightened(0.35) if i == me else Color.WHITE))
		l.position.x = _x(total) - _dir(laps - 1) * (l.text.length() * 0.18 + 1.9)
		l.position.z = _lane_z(i) + 0.25
		l.visible = true
	if not Sport.draw_anim:
		return
	var a := nad(i)
	a.feel("feliz" if pos <= 3 and run[i]["dsq"] == "" else "exausto", 0.68, 2.1)
	a.arfar = 0.50 + float(run[i]["L"]) * 0.38
	for j in run.size():
		if absi(int(run[j]["lane"]) - ln) == 1 and float(run[j]["done"]) > 0.0:
			a.glance_at(nad(j), 1.15)
			nad(j).glance_at(a, 0.85)
			break
	_toque_fim(run[i], pos)


func _parciais_txt(i: int) -> String:
	var out := ""
	var ant := 0.0
	for x: float in run[i]["sp"]:
		out += "%.1f " % (x - ant)
		ant = x
	return out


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
	var a := nad(i)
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
	_olha()


# ------------------------------------------------------------------ mergulho

## A posição do quadril é balística no voo. A ponta dos dedos fura a
## superfície antes do quadril, seguida pelo tronco e pelos pés.
static func entry_height(u: float, hips: float, back: bool) -> float:
	var start := Y + 0.12 if back else 0.76 + hips * 0.69
	var end := Y-0.22
	return lerpf(start,end,u)+0.5*9.81*FLIGHT_TIME*FLIGHT_TIME*u*(1.0-u)


func _dive_anim(i: int, k := 0) -> void:
	if not Sport.draw_anim:
		return
	var a := nad(i, k)
	a.grip = [0.0, 0.0]
	var keys: Array
	if k == 0 and strokes[0] == "costas":
		# As costas já estão voltadas para a raia. A pelve começa
		# no apoio da barra e se alinha ao corpo ao estender os joelhos.
		var support := Vector3(0, 0.12, -0.32)
		keys = [[0.0, {"hip": support, "rot": Vector3(-30, 0, 0), "al": Vector3(60, 30, 0), "ar": Vector3(60, 30, 0), "tl": Vector3(60, 5, 0), "kl": 60.0, "tr": Vector3(60, 5, 0), "kr": 60.0}],
			[0.3, {"hip": support * (1.0 - 0.3 / FLIGHT_TIME), "rot": Vector3(-80, 0, 0), "spine": Vector3(-28, 0, 0), "head": Vector3(-20, 0, 0), "al": Vector3(178, 14, 0), "ar": Vector3(178, 14, 0), "el": 3.0, "er": 3.0, "tl": Vector3(-6, 3, 0), "kl": 20.0, "tr": Vector3(-6, 3, 0), "kr": 20.0}],
			[0.62, {"hip": Vector3.ZERO, "rot": Vector3(-108, 0, 0), "spine": Vector3(-10, 0, 0), "al": Vector3(176, 17, 0), "ar": Vector3(179, 17, 0), "el": 1.0, "er": 1.0, "tl": Vector3(4, 2, 0), "kl": 6.0, "tr": Vector3(4, 2, 0), "kr": 6.0}]]
	else:
		keys = [[0.0, {"rot": Vector3(72, 0, 0), "spine": Vector3(5, 0, 0), "al": Vector3(110, 10, 0), "ar": Vector3(110, 10, 0), "tl": Vector3(50, 3, 0), "kl": 60.0, "tr": Vector3(10, 3, 0), "kr": 40.0}],
			[0.13, {"rot": Vector3(69, 0, 0), "spine": Vector3(-7, 0, 0), "head": Vector3(4, 0, 0), "al": Vector3(158, 9, 0), "ar": Vector3(158, 9, 0), "el": 8.0, "er": 8.0, "tl": Vector3(23, 3, 0), "kl": 25.0, "tr": Vector3(-7, 3, 0), "kr": 13.0}],
			[0.28, {"rot": Vector3(86, 0, 0), "spine": Vector3(-6, 0, 0), "head": Vector3(6, 0, 0), "al": Vector3(172, 15, 0), "ar": Vector3(174, 15, 0), "el": 2.0, "er": 2.0, "tl": Vector3(0, 2, 0), "kl": 6.0, "tr": Vector3(-8, 2, 0), "kr": 10.0}],
			[0.48, {"rot": Vector3(113, 0, 0), "spine": Vector3(4, 0, 0), "al": Vector3(176, 17, 0), "ar": Vector3(179, 17, 0), "el": 1.0, "er": 1.0, "tl": Vector3(4, 1, 0), "kl": 5.0, "tr": Vector3(4, 1, 0), "kr": 5.0}],
			[0.62, {"rot": Vector3(117, 0, 0), "spine": Vector3(-4, 0, 0), "al": Vector3(176, 17, 0), "ar": Vector3(179, 17, 0), "el": 1.0, "er": 1.0, "tl": Vector3(2, 1, 0), "kl": 4.0, "tr": Vector3(2, 1, 0), "kr": 4.0}]]
	for q: Array in keys:
		NadoPose.ombro(q[1])
	a.play_keys(keys, {"blend": 0.08})


# ------------------------------------------------------------------ desenho

## Fase do desenho do peito: a parte ativa ocupa menos do ciclo quando o deslize é longo.
static func fase_peito(u: float, act: float) -> float:
	var w := u / act
	if w < 0.24:
		return lerpf(0.0, 0.22, w / 0.24)
	if w < 0.72:
		return lerpf(0.22, 0.60, (w - 0.24) / 0.48)
	if w < 1.0:
		return lerpf(0.60, 0.74, (w - 0.72) / 0.28)
	return lerpf(0.74, 1.0, (u - act) / maxf(0.01, 1.0 - act))


func _place(i: int, dt: float) -> void:
	if not Sport.draw_anim:
		return
	var r: Dictionary = run[i]
	if rev:
		_sai_da_raia(i, dt)
	var a := nad(i)
	var lap := int(r["lap"])
	var x := _x(float(r["s"]))
	var z := _lane_z(i)
	var st: String = strokes[lap]
	# No nado dorsal a base continua olhando para a parede de saída.
	# O giro longitudinal fica na pose em vez de inverter o nó de uma vez.
	var dorsal := st == "costas"
	var fwd := PI / 2 * _dir(lap) * (-1.0 if dorsal else 1.0)
	var e := a.hip_h / 1.004
	# do corpo em flecha para a primeira braçada, e de um nado para o outro, a pose passa sem estalo
	var jeito := "%s %s" % [r["mode"], st]
	if str(r.get("jeito", "")) != jeito:
		if r["mode"] in ["nado", "sub", "vira"] and str(r.get("jeito", "")) != "":
			a._snap(0.28 if r["mode"] == "nado" else 0.12)
		r["jeito"] = jeito
	match r["mode"]:
		"voo":
			var u := clampf(float(r["mt"]) / FLIGHT_TIME, 0, 1)
			var y := entry_height(u, a.hip_h, dorsal)
			a.rotation.y = fwd
			if dorsal:
				a.position = Vector3(x + 0.35 * (1.0 - u), y - 0.12 * (1.0 - u), z)
			else:
				a.position = Vector3(x-0.30*(1.0-smoothstep(0.0,0.78,u)),y-a.hip_h,z)
		"sub":
			var mt := float(r["mt"])
			var d := float(r["s"]) - lap * 50.0
			var up := float(r["sub_at"]) if i != me or rapido else 13.0
			var dep := 0.75 * smoothstep(0.0, 0.5, mt) * (1.0 - smoothstep(up - 4.0, up, d))
			if st == "peito":
				dep = 0.7 * smoothstep(0.0, 0.5, mt) * (1.0 - smoothstep(0.3, 1.0, mt - float(r["pull"])) if float(r["pull"]) > 0.0 else 1.0)
			if lap > 0 and not (rev and fis.fim_da_perna(lap - 1)):
				x += _dir(lap) * 0.56 * (1.0 - smoothstep(0.0, 0.85, mt))
			a.position = Vector3(x, Y - 0.22 - dep, z)
			a.rotation.y = fwd
			if st == "peito":
				# desliza em flecha; depois da braçada os braços ficam junto às coxas e a única golfinhada vem com eles
				var rig := NadoPose.golfinho(0.0, false, 0.0)
				if float(r["pull"]) > 0.0:
					var pu := mt - float(r["pull"])
					var k := smoothstep(0.0, 0.42, pu)
					var gf := sin(PI * clampf(pu / 0.42, 0.0, 1.0))
					rig["al"] = Vector3(lerpf(177, 4, k), lerpf(17, 5, k) + 16.0 * sin(PI * k), 0)
					rig["ar"] = rig["al"]
					rig["el"] = 1.0 + 62.0 * sin(PI * k)
					rig["er"] = rig["el"]
					rig = NadoPose.ombro(rig)
					rig["tl"] = Vector3(3 + 24 * gf, 1, 0)
					rig["tr"] = rig["tl"]
					rig["kl"] = 4.0 + 34.0 * gf
					rig["kr"] = rig["kl"]
				a.set_rig(NadoPose.medida(rig, e), 0.2)
			else:
				# A onda passa do tronco ao pé. A amplitude acompanha a
				# qualidade das pernadas, inclusive quando se deixa de bater.
				a.set_rig(NadoPose.medida(NadoPose.golfinho(mt * 2.3, dorsal, clampf(float(r["kp"]), 0.0, 1.0)), e), 0.2)
			(fx[i] as GPUParticles3D).emitting = false
		"nado", "troca":
			# A distância oficial mede o toque. O quadril permanece atrás
			# das mãos e se aproxima da parede ao recolher as pernas.
			var left := float(lap + 1) * 50.0 - float(r["s"])
			var reach := 1.0 - smoothstep(0.25, 1.85, left)
			x -= _dir(lap) * reach * (0.52 if lap + 1 < laps and r["mode"] == "nado" else 0.45)
			a.rotation.y = fwd
			# nas voltas aceleradas o relógio corre, mas os braços não viram hélice
			if rapido:
				r["ph_v"] = float(r.get("ph_v", r["ph"])) + minf(float(r["sr"]) * dt, 0.030 / maxf(1.0, ceilf(vel_t * 0.4)))
			else:
				r["ph_v"] = r["ph"]
			var ph := float(r["ph_v"])
			# o corpo sobe no empurrão, afunda com o cansaço e balança de lado no crawl e no costas
			var lift := 0.025 * clampf(NadoFis.forma(st, fposmod(ph, 1.0), NadoFis.ativo(float(r["sr"]))) - 1.0, -1.0, 1.6)
			var side := 0.0
			if st in ["livre", "costas"]:
				side = (0.024 + 0.020 * float(r["L"])) * sin(TAU * (ph + 0.13)) * (1.0 - reach)
			var alto := Y - 0.045 + lift - 0.021 * float(r["L"])
			a.position = Vector3(x, lerpf(a.position.y, alto, 1.0 - exp(-dt * 8.0)), z + side)
			var rig: Dictionary
			match st:
				"livre":
					var br := sin(PI * clampf(1.0 - float(r["bt"]) / 0.42, 0, 1)) * float(r.get("lado_r", 1.0))
					rig = NadoPose.crawl(ph - 0.23, [0.55, 0.8, 1.1][int(r["kick"])], br)
				"costas":
					rig = NadoPose.costas(ph - 0.33)
					# Antes da cambalhota o nadador já rola de bruços.
					if lap + 1 < laps and not fis.aberta(lap) and not (rev and fis.fim_da_perna(lap)):
						rig.roll = lerpf(float(rig.roll), 180.0, reach)
				"peito": rig = NadoPose.peito(fase_peito(fposmod(ph, 1.0), NadoFis.ativo(float(r["sr"]))))
				_: rig = NadoPose.borboleta(fposmod(ph - 0.07, 1.0), 1.0 if int(floorf(ph - 0.07)) % maxi(1, int(r["breath_n"])) == 0 else 0.35)
			# a última braçada busca a placa: uma mão no crawl e no costas, as duas no peito e na borboleta
			if lap + 1 == laps or fis.aberta(lap) or (rev and fis.fim_da_perna(lap)):
				var falta := left / maxf(0.5, float(r["v"]))
				if falta < 0.42 and st in ["livre", "costas"]:
					if not r.has("toca"):
						r["toca"] = 1 if fposmod(ph - (0.23 if st == "livre" else 0.33), 1.0) > 0.5 else -1
					NadoPose.toca(rig, int(r["toca"]), 1.0 - smoothstep(0.05, 0.38, falta), -1.0 if dorsal else 1.0)
				elif falta < 0.42:
					NadoPose.toca(rig, 0, 1.0 - smoothstep(0.05, 0.38, falta), 1.0)
				else:
					r.erase("toca")
			rig = NadoPose.medida(rig, e)
			# postura: com o tanque vazio o quadril e as pernas afundam
			var peso := smoothstep(0.72, 1.0, (1.0 - float(r["W"])))
			if peso > 0.0 and rig.has("rot"):
				rig["rot"] = (rig["rot"] as Vector3) + Vector3(-7.0 * peso if not dorsal else 6.0 * peso, 0, 0)
			a.set_rig(rig, 0.3)
			if r["mode"] == "troca":
				(fx[i] as GPUParticles3D).emitting = false
		"vira":
			var open := fis.aberta(lap - 1)
			var u := clampf(float(r["mt"]) / fis.tempo_virada(r, lap - 1), 0, 1)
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
				a.set_rig(NadoPose.ombro({"hip": Vector3.ZERO, "rot": Vector3(incline, 0, 0), "spine": Vector3(30 * tk, 0, 0), "al": Vector3(lerpf(158, 177, u), 14, 0), "ar": Vector3(lerpf(158, 177, u), 14, 0), "el": 50.0 * tk, "er": 50.0 * tk,
					"tl": Vector3(100 * tk, 6, 0), "kl": 115.0 * tk, "tr": Vector3(100 * tk, 6, 0), "kr": 115.0 * tk}), 0.12)
			else:
				# A cambalhota gira em torno do eixo dos ombros. Compensa
				# o giro da base para manter o corpo alinhado com a raia.
				var k := smoothstep(0.0, 0.85, u)
				var pitch := (-1.0 if was_back else 1.0) * (90.0 + 180.0 * k)
				var yaw := -rad_to_deg(angle_difference(start_yaw, fwd)) * turn
				var roll := 180.0 if was_back else 180.0 * smoothstep(0.55, 1.0, u)
				a.set_rig(NadoPose.ombro({"hip": Vector3.ZERO, "rot": Vector3(pitch, yaw, 0), "roll": roll, "spine": Vector3(60 * sin(PI * k), 0, 0), "al": Vector3(lerpf(20, 176, k), 17, 0), "ar": Vector3(lerpf(20, 179, k), 17, 0), "el": 14.0 - 13.0 * k, "er": 14.0 - 13.0 * k, "tl": Vector3(110 * sin(PI * minf(k * 1.15, 1)) + 70 * k * (1 - smoothstep(0.75, 1.0, u)), 5, 0), "kl": 100.0 * sin(PI * minf(k, 0.9)), "tr": Vector3(110 * sin(PI * minf(k * 1.15, 1)) + 70 * k * (1 - smoothstep(0.75, 1.0, u)), 5, 0), "kr": 100.0 * sin(PI * minf(k, 0.9))}), 0.1)
			(fx[i] as GPUParticles3D).emitting = u < 0.4
		"fim":
			_boia(i, dt)
			(fx[i] as GPUParticles3D).emitting = false


## Mede a pose final, inclusive rolamento, recuperação do braço e troca
## de estilo. A distância oficial da prova continua medida em "s".
func _stroke_contact(i: int, r: Dictionary, dr: float, dt: float) -> void:
	var a := nad(i)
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
	_olha()
	if state != "prova" and not (state == "fora" and gun > 0.0):
		water.avancar(dt)
		return
	for i in people.size():
		var r: Dictionary = run[i]
		var dr := _dir(int(r["lap"]))
		var p := Vector3(_x(float(r["s"])), Y, _lane_z(i))
		var era: String = r["era"]
		if r["mode"] == "voo" and not r.has("punho"):
			var hands := (nad(i).palm(0)+nad(i).palm(1))*0.5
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
			elif r["mode"] in ["fim", "troca"]:
				water.bate(p, 0.5)
			r["era"] = r["mode"]
	water.avancar(dt)


## A água muda de cara quando a lente passa da superfície.
func _olha() -> void:
	if water == null or not is_inside_tree():
		return
	var c := get_viewport().get_camera_3d()
	if c != null:
		water.olhar(c, amb)


## Linha do recorde e câmera de trilho.
func _extras() -> void:
	if not Sport.draw_anim:
		return
	var lead := 0.0
	for r: Dictionary in run:
		lead = maxf(lead, float(r["s"]))
	if dolly != null:
		dolly.position.x = lerpf(dolly.position.x, _x(minf(lead, total)), 0.08)
	if not contador.is_empty():
		for r: Dictionary in run:
			var lp := int(r["lap"])
			if lp % 2 == 0 and float(r["s"]) - lp * 50.0 > 12.0:
				(contador[int(r["lane"])] as Label3D).text = str(laps - lp - 1)
	var rm := float(ev.get("rm", 0.0))
	if wr != null and rm > 0.0 and round == rounds - 1:
		var s := fis.recorde_em(gun, rm)
		wr.visible = gun > 2.0 and gun < rm and not sub_cam
		wr.position.x = _x(minf(s, total))
		var d := _dir(int(minf(s, total - 0.01) / 50.0))
		for k in 4:
			(wr.get_node("rastro%d" % k) as Node3D).position.x = -d * (0.2 + 0.30 * k)
		# o nome vai atrás da linha, na raia de cada lado da do jogador
		for k in 2:
			var l := wr.get_node_or_null("txt%d" % k) as Label3D
			if l != null:
				l.text = "RECORDE MUNDIAL  %s" % Sport.fmt_time(rm)
				var meia := l.text.length() * 0.095 + 0.4
				l.position.x = clampf(wr.position.x - d * (meia + 1.4), -24.6 + meia, 24.6 - meia) - wr.position.x
				l.position.z = clampf(_lane_z(me) + [-2.5, 2.5][k], -8.75, 8.75) + 0.3


# ------------------------------------------------------------------ câmeras

func _cams() -> void:
	if run.is_empty():
		return
	var r: Dictionary = run[me]
	var z := _lane_z(me)
	var x := _x(float(r["s"]))
	var dr := _dir(int(r["lap"]))
	var tv := TvCam.mode == 0
	var modo: String = r["mode"]
	# debaixo d'água no mergulho, na virada e na saída da parede
	var sub: bool = tv and state == "prova" and not rapido and float(r["done"]) < 0.0 and (modo == "vira" or (modo == "sub" and float(r["mt"]) > 0.10))
	if sub != sub_cam:
		sub_cam = sub
		corte = true
	cam.locked = sub_cam or (rapido and tv)
	if state == "entre":
		cam.to(Vector3(1.5, 5.4, -4.5), Vector3(0.0, 4.8, -hz_board()), 42, 1.2)
	elif state == "escala":
		# a equipe à direita, o quadro à esquerda
		cam.to(Vector3(-20.6, 1.7, z + 1.3), Vector3(-26.4, 0.85, z + 1.55), 36, 2.5)
	elif state == "plano":
		cam.to(Vector3(-20.8, 2.4, z + 2.6), Vector3(-25.2, 0.2, z), 40, 2.5)
	elif state == "prontos":
		cam.to(Vector3(-22.3, 1.5, z + 3.7), Vector3(-25.0, 1.05, z), 44, 2.5)
	elif rapido and tv:
		cam.to(Vector3(x * 0.25, 13.0, 24.5), Vector3(x * 0.25, -1.0, -1.5), 56, 2.0)
	elif sub_cam:
		if modo == "vira":
			var w := 25.0 * _dir(int(r["lap"]) - 1)
			cam.to(Vector3(w - signf(w) * 3.0, -1.05, z + 1.30), Vector3(w - signf(w) * 0.75, -0.45, z), 56, 6.0)
		else:
			cam.to(Vector3(clampf(x + dr * 3.0, -23.9, 23.9), -1.35, z + 1.28), Vector3(x + dr * 0.25, -0.62, z), 56, 9.0)      # sob a raia, sem invadir a do vizinho
	elif modo == "bloco" or (modo == "voo" and int(r["leg"]) == 0):
		cam.to(Vector3(-21.2, 1.4, z + 5.6), Vector3(-23.4, 0.6, z), 48, 5.0)
	elif modo in ["voo", "troca"] or (rev and not rapido and fis.fim_da_perna(int(r["lap"])) and (int(r["lap"]) + 1) * 50.0 - float(r["s"]) < 7.0):
		# troca: a borda de lado, com quem chega e quem salta no mesmo quadro
		# alta o bastante para os saltos das raias vizinhas passarem por baixo da lente
		cam.to(Vector3(-19.9, 2.55, z + 4.3), Vector3(-24.0, 0.30, z), 46, 5.0)
	elif modo == "sub":
		cam.to(Vector3(clampf(x + dr * 2.6, -23.6, 23.6), 3.6, z + 5.2), Vector3(x + dr * 0.8, -0.4, z + 0.4), 44, 6.0)
	elif modo == "fim":
		cam.to(Vector3(x - dr * 3.6, 1.4, z + 1.8), Vector3(x, 0.0, z), 40, 2.5)
	else:
		var left := total - float(r["s"])
		if left < 12.0:
			cam.to(Vector3(25.0 * dr - dr * 6.0, 4.6, z + 9.0), Vector3(25.0 * dr - dr * 4.5, -0.1, z), 46, 2.2)
		else:
			cam.to(Vector3(clampf(x + dr * 3.7, -23.6, 23.6), 2.6, z + 5.3), Vector3(x + dr * 0.9, -0.1, z + 0.30), 44, 9.0)
	if corte:
		corte = false
		if tv:
			cam.cut(cam.pos, cam.at, cam.zoom)


func hz_board() -> float:
	return 4 * LANE + 9.9


## Tempo previsto de quem não terminou: o ritmo que tinha, ou o nível do corpo se a prova nem começou.
func _previsto(i: int) -> float:
	var r: Dictionary = run[i]
	if rev and gun > 5.0:
		# o que falta da perna de agora e as pernas dos outros, cada um no seu nado
		var leg := int(r["leg"])
		var falta := 0.0
		for k in range(leg, 4):
			var e := _estima(time_de[i][k], nado_perna(k), maxi(k, 1))
			falta += e * (clampf((fim_perna(r) - float(r["s"])) / (leg_laps * 50.0), 0.0, 1.0) if k == leg else 1.0)
		return gun + falta * 1.023
	if gun > 5.0 and float(r["s"]) > 5.0:
		# ritmo da referência daqui até o fim, puxado pelo que ele fez até aqui
		var ref_t := fis.tempo_em(float(r["s"]))
		return gun + (fis.curva_t - ref_t) * lerpf(1.0, clampf(gun / maxf(1.0, ref_t), 0.94, 1.08), 0.7)
	var niv := 1.0
	if not rev:
		niv = pow(NadoFis.nivel(r["c"], str(strokes[0])) / NadoFis.nivel(NadoFis.corpo_ref(float(NadoFis.FEM[strokes[0]]) if fem else 1.0), str(strokes[0])), -1.0 / 3.0)
	return fis.curva_t * niv + rng.randfn(0.0, 0.0015 * fis.curva_t)


func _order(final := false) -> Array:
	var rows: Array = []
	for i in people.size():
		var r: Dictionary = run[i]
		if final and float(r["done"]) < 0.0 and r["dsq"] == "":
			r["done"] = _previsto(i)
		if r["dsq"] != "" and (final or float(r["done"]) > 0.0):
			rows.append({"p": people[i], "valor": 99999.0, "txt": "DESCL."})
			continue
		var dn := float(r["done"]) > 0.0
		rows.append({"p": people[i], "valor": float(r["done"]) if dn else 5000.0 - avanco(i), "txt": Sport.fmt_time(r["done"]) if dn else ""})
	return Sport.rank(rows, true)


func _hud(h: Hud) -> void:
	if phase != "intro" and not run.is_empty():
		NadoTela.desenha(self, h)


# ------------------------------------------------------------------ robô de teste

var _bot_k := 0
func _bot(_dt: float) -> void:
	for k: String in ["a", "b", "x", "y", "l", "r"]:
		Ctl.bot_btn[k] = false
	Ctl.bot_dir = Vector2.ZERO
	_bot_k += 1
	var test := OS.get_environment("NADO")      # testes: "queima", "15m", "umamao", "troca"
	if state == "escala" and t > 0.8:
		Ctl.bot_btn["a"] = _bot_k % 2 == 0
	if state == "plano":
		var quer_p := 1 - roundi(game_plan)
		Ctl.bot_dir.x = signf(quer_p - plano) if _bot_k % 4 < 2 else 0.0
		Ctl.bot_btn["a"] = t > 0.8 and quer_p == plano and _bot_k % 2 == 0
	if state == "prontos" and test == "queima" and set_t < 1.0:
		Ctl.bot_btn["a"] = true
	if state != "prova":
		return
	var r: Dictionary = run[me]
	var lap := int(r["lap"])
	var st: String = strokes[lap]
	var d := float(r["s"]) - lap * 50.0
	var left := 50.0 - d
	var folga := float(r["W"]) - fis.w_em(float(r["s"]))
	if fundo() and not rev and st in ["livre", "costas"] and _bot_k % 30 == 0 and int(r["cola"]) == 0:
		for o: Dictionary in run:
			var ld := int(o["lane"]) - int(r["lane"])
			var gp := float(o["s"]) - float(r["s"])
			if absi(ld) == 1 and gp > 0.9 and gp < 2.4:
				Ctl.bot_btn["r" if ld > 0 else "l"] = true
	if rapido:
		if not alerta.is_empty():
			Ctl.bot_dir.y = (1.0 if folga > 0.0 else -1.0) if _bot_k % 4 == 0 else 0.0
		elif _bot_k % 24 == 0:
			var quer := clampi(roundi(folga * 22.0), -2, 2)
			Ctl.bot_dir.y = signf(quer - ritmo)
		return
	match r["mode"]:
		"bloco": Ctl.bot_btn["a"] = gun > 0.2
		"troca": Ctl.bot_btn["a"] = _bot_k % 2 == 0
		"sub":
			if st == "peito":
				if float(r["pull"]) < 0.0:
					Ctl.bot_dir.y = -1.0 if float(r["mt"]) > float(r["alvo_t"]) - 0.03 else 0.0
				else:
					Ctl.bot_dir.y = 1.0 if float(r["mt"]) - float(r["pull"]) > float(r["alvo_t"]) - 0.03 else 0.0
			else:
				Ctl.bot_dir.y = -1.0 if kick_t > 0.36 and _bot_k % 2 == 0 else 0.0
				Ctl.bot_btn["a"] = d > fis.plano_sub(lap, 0.72) and test != "15m"
		"nado":
			rh.bot(0.6, rng)
			var u := float(r["s"]) / total
			Ctl.bot_btn["x"] = fim_perna(r) - float(r["s"]) < 22.0 or folga > 0.07 or total <= 50.0
			Ctl.bot_btn["b"] = folga < -0.05 and u < 0.9
			if st == "livre" and float(r["B"]) < 0.36 and left > 4.0 and _bot_k % 8 < 4:
				Ctl.bot_dir.y = 1.0
			if rev and fis.fim_da_perna(lap) and left < 6.4:
				Ctl.bot_btn["a"] = left / maxf(1.0, float(r["v"])) < SOLTA - 0.13 + (0.35 if test == "troca" else 0.0) and float(r["pe"]) < 0.0
			elif fis.duas_maos(lap):
				var on := left < 0.62
				Ctl.bot_btn["l"] = on
				Ctl.bot_btn["r"] = on and test != "umamao"
			else:
				Ctl.bot_btn["a"] = left < _ideal(lap) + 0.12
