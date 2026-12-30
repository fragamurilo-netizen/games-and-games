extends Sport
## Corridas a pé de meio-fundo e fundo: 800, 1500, 5000 e 10000 m, 3000 m com obstáculos, marcha e maratona.
##
## Conta de cada corredor (a mesma para todos): velocidade crítica `cv` (o que o corpo sustenta), reserva acima dela em
## metros (`D`, gasta quando passa do limite e volta devagar abaixo dele), lactato `L` (sobe com a reserva gasta, encarece
## o passo e tira o chute), glicogênio `G` nas provas longas, ar (vácuo e vento), calor, volta por fora na curva e o
## preço de cada mudança de ritmo. Rival e jogador só diferem nos atributos e nas escolhas.
##
## Distâncias em metros de verdade. Nas longas o miolo passa acelerado: a simulação corre `W` vezes mais depressa e a
## imagem segue o pelotão em passo natural; `off` é a diferença entre a pista desenhada e a distância real, e a volta ao
## tempo real acontece quando as duas coincidem (nenhum corte de posição).

const Cena = preload("res://scripts/venue/props_fundo.gd")
const GAP := 1.45                  # do peito de quem segue ao de quem vai na frente
const AR := 0.050                  # parte do custo que é vencer o ar
const VACUO := 0.66
const LADO := 0.62                 # largura de um corredor com os braços
const KF := 1.127                  # tempo feminino de referência sobre o masculino
const R0 := 36.8                   # raio da linha de medida
const CURVA := PI * R0
const LO := 396.084                # volta dos 3000 m com obstáculos, com o fosso por dentro da segunda curva
const D0 := 3000.0 - 7.0 * 396.084 # trecho inicial, sem barreiras
const TK := 1.65                   # impulso antes da barreira e queda depois dela
const LD := 1.35
const QM := 1000.0                 # volta do circuito de marcha
const RUA0 := 60.0                 # largada e chegada na rua desenhada da maratona
const RUA1 := 700.0
const FOSSO := 3                   # quarta passagem da volta
## L metros, T tempo de um finalista mediano sozinho em ritmo parelho, D reserva (m), top velocidade do chute, dur peso do
## calor, W aceleração do miolo, fim = metros finais em tempo real, momentos = quantas paradas de decisão no meio.
const CFG := {
	"800": {"L": 800.0, "T": 102.4, "D": 152.0, "top": 8.90, "dur": 0.08, "folga": 0.955},
	"1500": {"L": 1500.0, "T": 209.3, "D": 185.0, "top": 8.55, "dur": 0.14, "folga": 0.885},
	"3000obs": {"L": 3000.0, "T": 474.0, "D": 185.0, "top": 8.10, "dur": 0.32, "folga": 0.92, "W": 10.0, "fim": 640.0, "momentos": 3},
	"5000": {"L": 5000.0, "T": 779.0, "D": 190.0, "top": 8.15, "dur": 0.45, "folga": 0.90, "W": 15.0, "fim": 620.0, "momentos": 4},
	"10000": {"L": 10000.0, "T": 1628.0, "D": 190.0, "top": 8.0, "dur": 0.7, "folga": 0.915, "W": 40.0, "fim": 560.0, "momentos": 5},
	"marcha": {"L": 21097.5, "T": 5085.0, "amp": 3.8, "D": 110.0, "top": 4.76, "dur": 0.8, "folga": 0.975, "W": 95.0, "fim": 300.0, "momentos": 5, "cv": 1.035, "Lg": 1.32},
	"maratona": {"L": 42195.0, "T": 7740.0, "amp": 3.4, "D": 175.0, "top": 7.25, "dur": 1.0, "folga": 0.975, "W": 150.0, "fim": 330.0, "momentos": 5, "cv": 1.055, "Lg": 0.985},
}
const PERFIL := {"puxador": ["Puxador", "Puxadora"], "chutador": ["Chutador", "Chutadora"], "tatico": ["Tático", "Tática"], "irregular": ["Irregular", "Irregular"]}
const ZONAS := [[0.0, "SOLTO"], [0.965, "LIMIAR"], [1.035, "FORTE"], [1.15, "MUITO FORTE"], [1.30, "MÁXIMO"]]

var kind := "800"
var C := {}
var fem := false
var estrada := false               # marcha e maratona
var L := 800.0
var Vr := 7.7                      # ritmo de referência (m/s)
var run: Array = []
var ord: Array[int] = []           # índices do primeiro ao último
var stages: Array = []
var state := "prontos"
var set_t := 1.4
var gun := -1.0
var animo := 0.5                   # quanto o dia pede prova rápida (0 lenta e tática, 1 honesta)
var _D := PackedFloat32Array()
var _X := PackedFloat32Array()
var _V := PackedFloat32Array()
var _vento := Vector3.ZERO
# transmissão
var W := 1.0
var off := 0.0
var vivo := 9999.0
var agenda: Array[float] = []
var chamado := ""                  # por que a imagem volta ao tempo real
var final_ok := false
var corte_t := 0.0
var volta := 0
var lideres: Array[float] = []     # parciais do primeiro
var _lider_v := 0
var passagens: Array[float] = []   # tempo do jogador em cada volta (ou km)
var sino := false
var ataque := {}                   # último ataque: {i, t, d, visto}
var last_place := 0
var manchete := ""
var manchete_t := 0.0
# comandos do jogador
var cmd := 1.0                     # esforço pedido, em relação à velocidade crítica
var cola := -1                     # quem o jogador está seguindo
var resp_t := 0.0                  # tempo de resposta a um ataque
var preso := 0.0
var manual_x := 0.0
var _presses := {}
var clock: Array[PainelLed] = []
var obs := false                   # 3000 m com obstáculos
var BO: Array[float] = []          # barreiras, em metros depois da linha de chegada
var agua: Array[GPUParticles3D] = []
var _agua_n := 0
var desc := 0.0                    # passada fora do ponto antes da barreira (-0,5 a 0,5)
var arma := ""                     # jeito pedido para a próxima barreira: passa, pe, voo
var arma_e := 9.0
var tarde_j := -1                  # barreira já alcançada, à espera de um toque atrasado
var tarde_b := 0.0
var feita_t := -9.0                # quando o jogador passou a última barreira
# estrada
var curso: Curve3D                 # rua da maratona
var postos: Array[float] = []      # postos de água, em metros da prova
var mesa: Node3D                   # posto desenhado na frente do pelotão
var juizes: Array = []             # [{s, a, t, tipo}] juízes da marcha
var quadro := {}                   # quadro dos cartões vermelhos
var zona := {}                     # relógio da zona de punição
var alvo_d := -1.0                 # onde a imagem volta ao tempo real
var cena_n := 0
var garrafas: Array[bool] = []     # postos do jogador: pegou ou não
var _na_ataque := 0
var vivo_t := -9.0                 # quando a imagem voltou ao tempo real
var _dbg_t := {}                   # segundos de jogo por motivo (só para DBG)


# ------------------------------------------------------------------ montagem

func _setup() -> void:
	kind = str(ev["p"].get("tipo", "800"))
	C = CFG[kind].duplicate()
	C.merge(ev["p"].get("cfg", {}), true)      # as combinadas correm os 1500 m com o miolo acelerado
	fem = str(ev["sexo"]) == "f"
	L = float(C["L"])
	estrada = kind in ["marcha", "maratona"]
	obs = kind == "3000obs"
	Vr = L / (float(C["T"]) * (KF if fem else 1.0))
	stages = [{"modo": "run", "L": L}]
	animo = float(ev["p"].get("animo", rng.randf()))      # nas combinadas ninguém corre para ganhar a prova: corre contra o relógio
	_local()
	var n := people.size()
	_D.resize(n)
	_X.resize(n)
	_V.resize(n)
	var faixa: Array = ev["p"].get("faixa", [])
	for i in n:
		ord.append(i)
		var no := Node3D.new()
		add_child(no)
		ath[i].get_parent().remove_child(ath[i])
		no.add_child(ath[i])
		var r := _corpo(i, faixa)
		r["n"] = no
		run.append(r)
	_perfis()
	_lebres()
	_largada()
	_agenda()
	cmd = _justo(run[me]) / float(run[me]["cv"]) * float(run[me]["eco"])
	for i in n:
		_desenha(i, 0.0)
	last_place = n
	intro_len = 6.0
	hype_base = 0.3


func _local() -> void:
	if kind == "marcha":
		var c := Cena.marcha(self, rng)
		juizes = c["juizes"]
		clock = c["relogio"]
		quadro = c["quadro"]
		zona = c["zona"]
		for k in range(1, 7):
			postos.append(3000.0 * k - 470.0)
		return
	if kind == "maratona":
		off = RUA0
		curso = Venues.curve([Vector3(0, 0, 0), Vector3(150, 0, 10), Vector3(290, 0, -30), Vector3(400, 0, 40), Vector3(520, 0, 60), Vector3(660, 0, 0), Vector3(800, 0, 10)])
		mesa = Cena.maratona(self, curso, RUA0, RUA1)
		for k in range(1, 9):
			postos.append(5000.0 * k)
		return
	if not OS.has_environment("SEM_CENA"):
		Venues.athletics(self, "noite" if kind in ["1500", "5000", "10000"] else "tarde")
	Cena.pista(self, kind, people.size())
	clock = Cena.chegada(self)
	if obs:
		BO = Cena.obstaculos(self, 0.762 if fem else 0.914)
		for i in 5:
			agua.append(Fx.burst(self, "agua", 46))


## Capacidade de um corredor. Atributo de elite (0,75) = tempo de referência; cada 0,1 vale poucos décimos por volta.
func _corpo(i: int, faixa: Array) -> Dictionary:
	var k := 1.0
	if faixa.size() == 2:
		var q := clampf((power(i) - 0.35) / 0.6, 0.0, 1.0)
		var alvo_t := lerpf(float(faixa[0]), float(faixa[1]), q) * (1.0 + rng.randfn(0.0, 0.006))
		k = float(C["T"]) * (KF if fem else 1.0) / alvo_t
	var lim := _dm(i, "limiar")
	var res := _dm(i, "resistencia")
	var vk := Vr / (L / float(C["T"]))           # fator de velocidade feminino
	var d := float(C["D"]) * vk * (1.0 + 0.15 * res)
	var cv := Vr * float(C["cv"]) if C.has("cv") else (L - float(C["D"]) * vk) / (L / Vr)
	cv *= (1.0 + 0.011 * float(C.get("amp", 1.0)) * lim) * k
	var top := float(C["top"]) * vk * (1.0 + 0.055 * _dm(i, "arrancada")) * pow(k, 0.55)
	var tol := dom(i, "calor") if (people[i].get("atr", {}) as Dictionary).has("calor") else 0.6
	return {"i": i, "d": 0.0, "x": 0.4, "lx": 0.4, "v": 0.0, "vm": Vr, "I": 1.0, "cv": cv, "D": d, "top": top,
		"eco": (1.0 - 0.008 * _dm(i, "economia")), "res": 1.0 + 0.35 * res, "W": 1.0, "E": 1.0, "L": 0.0, "G": 1.0, "cap": 9.0,
		"calor": (Clima.cansa(float(C["dur"]), tol) - 1.0) * 0.16, "done": -1.0, "apagou": false, "abrigo": 0.0, "dr": false, "sprint": 0.0,
		"prox": rng.randf_range(0.4, 1.0), "alvo": -1, "passa": -1.0, "modo": "", "ph": rng.randf(), "ph0": rng.randf(), "raia": -1, "pos": i + 1, "sobe": 0.0,
		"solto": 0.0, "fechado": 0.0, "gx": 0.0, "out": false, "fr": -1.0, "fl": -1.0, "bar": 0, "salto": -1.0,
		"agua": 0.0, "tec": dom(i, "passada"), "ct": 0.0, "jo": 0.0, "amar": {}, "verm": {}, "pena": -1.0, "deve": false, "firma": 0.0, "copo": 0.0}


## Atributo em volta da elite: 0 = 0,75. Quem o jogador comanda chega à final no nível dela, como nas provas de velocidade:
## o que ele tem de melhor e de pior continua valendo, mas a prova se decide na corrida, não na ficha.
func _dm(i: int, k: String) -> float:
	var v := dom(i, k)
	if i == me:
		var m := 0.0
		for j in people.size():
			if j != me:
				m += dom(j, k) / maxi(1, people.size() - 1)
		v = lerpf(v, m + (0.06 + 0.007 * (people.size() - 8) + (0.03 if obs else 0.0) if kind != "marcha" else 0.0), 0.7)
	return clampf(v - 0.75, -0.40, 0.32)


## Jeito de correr: quem puxa, quem espera o chute, quem se coloca bem e quem oscila. Sai dos atributos e do estilo.
func _perfis() -> void:
	var usados := {"puxador": 0, "chutador": 0, "tatico": 0, "irregular": 0}
	for i in people.size():
		var r: Dictionary = run[i]
		var e := Atributos.estilo(people[i])
		var motor := dom(i, "limiar") + 0.5 * dom(i, "resistencia") - 0.5 * power(i)
		var chute := dom(i, "arrancada")
		var p := {
			"puxador": 1.5 * (motor - chute) + 0.5 * (float(e["ritmo"]) - 0.5) + 0.5 * (float(e["agr"]) - 0.5),
			"chutador": 1.5 * (chute - motor) + 0.4 * (float(e["fecha"]) - 0.4) + 0.06,
			"tatico": 1.1 * (0.5 * (dom(i, "leitura") + dom(i, "posicao")) - power(i)) + 0.7 * (float(e["ler"]) - 0.55) + 0.05,
			"irregular": 0.9 * (float(e["var"]) - 0.55),
		}
		var melhor := "tatico"
		var nota := -9.0
		for k: String in p:
			var x := float(p[k]) + rng.randfn(0.0, 0.10) - 0.05 * float(usados[k])
			if x > nota:
				nota = x
				melhor = k
		usados[melhor] = int(usados[melhor]) + 1
		r["perfil"] = melhor
		var agr := float(e["agr"])
		var curto := kind == "800"
		var est := 1.0 if not estrada else 3.2          # na estrada os movimentos são mais longos
		# coragem do dia: um puxador pode sair forte, esperar o meio ou só responder
		var ousa := rng.randf() * 0.6 + 0.4 * agr
		r["ousa"] = ousa
		match melhor:
			"puxador":
				r["quer"] = 1
				r["puxa"] = 0.5
				r["atk"] = [L * rng.randf_range(0.24, 0.38), rng.randf_range(330, 480) * est] if not curto else [rng.randf_range(260, 330)]
			"tatico":
				r["quer"] = rng.randi_range(2, 4)
				r["puxa"] = 9.0
				r["atk"] = [rng.randf_range(230, 400) * (0.8 if curto else 1.0) * est]
			"chutador":
				r["quer"] = rng.randi_range(3, 7)
				r["puxa"] = 9.0
				r["atk"] = [rng.randf_range(110, 210) * est]
			_:
				r["quer"] = rng.randi_range(1, 8)
				r["puxa"] = 9.0 if rng.randf() < 0.6 else rng.randf_range(0.1, 0.5)
				r["atk"] = [L * rng.randf_range(0.45, 0.7), L * rng.randf_range(0.2, 0.42), rng.randf_range(150, 420) * est] if not curto else [rng.randf_range(300, 480), rng.randf_range(120, 200)]
		r["erro"] = rng.randfn(0.0, 0.016) * (1.4 - dom(i, "ritmo"))


## Lugar de cada um na saída. 800 m em raias com escalonamento; as outras numa linha curva.
## Quem dita o ritmo hoje: em dia de prova honesta um ou dois puxam desde o tiro; em dia de xadrez ninguém quer a ponta.
func _lebres() -> void:
	var quer: Array[int] = []
	for i in run.size():
		if i != me and str(run[i]["perfil"]) in ["puxador", "irregular"]:
			quer.append(i)
	quer.sort_custom(func(a: int, b: int) -> bool: return float(run[a]["ousa"]) > float(run[b]["ousa"]))
	var vagas := 0 if animo < 0.42 else (1 if animo < 0.8 else 2)
	if kind == "800" or estrada:
		vagas = 1 if animo < 0.55 else 2
	for q in quer.size():
		var r: Dictionary = run[quer[q]]
		if q < vagas:
			r["puxa"] = 0.0
		elif str(r["perfil"]) == "puxador":
			r["puxa"] = rng.randf_range(0.42, 0.78)


func _largada() -> void:
	var n := people.size()
	var lugar: Array[int] = []
	for i in n:
		lugar.append(i)
	for i in range(n - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var q := lugar[i]
		lugar[i] = lugar[j]
		lugar[j] = q
	for i in n:
		var r: Dictionary = run[i]
		var g := lugar[i]
		if kind == "800":
			var x := (g % 8 + 0.5) * Venues.LANE - 0.3
			r["raia"] = g % 8
			r["x"] = x
			r["d"] = CURVA * (1.0 - 1.0 / (1.0 + x / R0)) - (1.3 if g >= 8 else 0.0)
		elif estrada:
			var fila := 6 if kind == "maratona" else 5
			r["x"] = _lo() + 0.3 + (g % fila) * (0.95 if kind == "maratona" else 0.74)
			r["d"] = -0.4 - int(g / fila) * 1.3
		else:
			var w := minf(0.76, 9.0 / maxf(n - 1, 1))
			r["x"] = 0.25 + g * w
			r["d"] = pow(float(r["x"]), 2.0) * 0.012 - (0.55 if g % 2 == 1 and w < 0.7 else 0.0)
		r["lx"] = r["x"]


func _agenda() -> void:
	if not C.has("W"):
		return
	vivo = {"3000obs": 40.0, "5000": 24.0, "10000": 20.0, "marcha": 15.0, "maratona": 13.0}.get(kind, 24.0)
	var n := int(C["momentos"])
	var a := 0.10 * L
	var b := L - float(C["fim"]) * 1.3
	if estrada:
		# nos postos de água e, na marcha, diante dos juízes; o resto são movimentos do pelotão
		var usa: Array[float] = postos.duplicate()
		while usa.size() > (3 if kind == "marcha" else 4):
			var fora := rng.randi() % usa.size()
			if kind != "maratona" or absf(usa[fora] - 30000.0) > 10.0:      # a parede dos 30 km se vê sempre
				usa.remove_at(fora)
		for q in usa:
			agenda.append(q - (52.0 if kind == "maratona" else 40.0))
		while agenda.size() < n:
			var q := rng.randf_range(a, b)
			if kind == "marcha":
				q = floorf(q / QM) * QM + fposmod(L, QM) + float((juizes[rng.randi() % juizes.size()] as Dictionary)["s"]) - 26.0
			var livre := q < b
			for o in agenda:
				livre = livre and absf(o - q) > 900.0
			if livre:
				agenda.append(q)
		agenda.sort()
		return
	for k in n:
		agenda.append(lerpf(a, b, (k + 0.55 + rng.randf_range(-0.25, 0.25)) / n))


# ------------------------------------------------------------------ percurso

func _lo() -> float:
	return -2.8 if kind == "maratona" else 0.0


func _hi() -> float:
	return 2.8 if kind == "maratona" else (3.4 if kind == "marcha" else (3.1 if obs else 6.5))


## Curvatura (1/raio) da linha de medida a d metros da largada.
func _k(d: float) -> float:
	if kind == "maratona":
		return 0.0
	if kind == "marcha":
		return Cena.curva_marcha(fposmod(d - L, QM))
	if obs and d >= D0:
		return Cena.curva_obs(fposmod(d - L, LO))
	var s := fposmod(d - L, 400.0)
	return 1.0 / R0 if s < CURVA or (s >= 200.0 and s < 200.0 + CURVA) else 0.0


## Posição na linha: d metros percorridos, x metros para a direita da linha de medida.
func _xf(d: float, x: float) -> Transform3D:
	if kind == "maratona":
		var e := Venues.road_xf(curso, d)
		e.origin -= e.basis.x * x
		return e
	if kind == "marcha":
		var e := Cena.ponto_marcha(fposmod(d - L, QM))
		e.origin -= e.basis.x * x
		return e
	var q := Cena.ponto_obs(fposmod(d - L, LO)) if obs and d >= D0 else Venues.oval_point(fposmod(d - L, 400.0), Venues.TL, R0)
	q.origin -= q.basis.x * x
	return q


## Metros por volta desta prova.
func _volta_m() -> float:
	return LO if obs else (1000.0 if estrada else 400.0)


func total_done(r: Dictionary) -> float:
	return float(r["d"])


func total_len() -> float:
	return L


# ------------------------------------------------------------------ andamento

func _play() -> void:
	set_t = rng.randf_range(1.3, 2.1)
	hud.say("ÀS SUAS MARCAS", "", Hud.WHITE, 1.1)


func _tick(dt: float) -> void:
	_presses.clear()
	if state == "prontos":
		set_t -= dt
		if set_t <= 0.0:
			state = "prova"
			gun = 0.0
			Sfx.play("tiro")
			hud.say("JÁ!", _aviso_inicial(), Hud.GOLD, 1.3)
	else:
		_comanda(dt)
		_tv(dt)
		_vento = Ar.vento(Vector3(0, 1.6, 0), gun) * (1.0 if estrada else 0.7)
		var antes := float(run[me]["d"])
		var h := dt * W
		var np := maxi(1, ceili(h / 0.30))
		for k in np:
			_sim(h / np)
		# a imagem anda em passo natural enquanto a prova corre acelerada
		if W > 1.0:
			var real := float(run[me]["d"]) - antes
			_alinha(off, off + float(run[me]["v"]) * dt - real)
		for i in people.size():
			_desenha(i, dt)
		_marcos()
		_torcida()
		_arbitros(dt)
		var r: Dictionary = run[me]
		if float(r["done"]) > 0.0 and gun > float(r["done"]) + 4.0 or bool(r["out"]) and gun > float(r["fr"]) + 3.0:
			Sfx.stop_loops()
			_fecha()
	_cams(dt)


func _aviso_inicial() -> String:
	if kind == "800":
		return "Na sua raia até o fim da primeira curva"
	return ""


func _fecha() -> void:
	var rows := _order(true)
	if OS.has_environment("DBG"):
		_relata(rows)
		if kind == "marcha":
			for r: Dictionary in run:
				print("    %s amarelas %d vermelhas %d ct %.2f jo %.2f agua %d" % [people[int(r["i"])]["pais"], (r["amar"] as Dictionary).size(), (r["verm"] as Dictionary).size(), r["ct"], r["jo"], int(r["agua"])])
	finish(rows, 1.2)


## DBG=1: uma linha por corredor, para calibrar sem olhar a prova.
func _relata(rows: Array) -> void:
	print("%s ânimo %.2f  líder por volta: %s" % [ev["id"], animo, " ".join(lideres.map(func(x: float) -> String: return "%.0f" % x))], " ", _dbg_t)
	for k in rows.size():
		var i := index_of(rows[k]["p"])
		var r: Dictionary = run[i]
		print("  %2d %s %-10s %s f%.2f W%.2f L%.2f G%.2f ideal %.1f bar %.0f troca %.0f fora %.0f %s" % [k + 1, "*" if i == me else " ", r["perfil"], rows[k]["txt"], power(i), r["W"], r["L"], r["G"],
			(L * float(r["eco"]) - float(r["D"])) / float(r["cv"]), r.get("g_bar", 0.0), r.get("g_tr", 0.0), r.get("g_fora", 0.0), str(r.get("nota", "")).left(60)])


func _after(dt: float) -> void:
	super._after(dt)
	if state != "prova" or not Sport.draw_anim:
		return
	W = 1.0
	_sim(dt)
	for i in people.size():
		_desenha(i, dt)


## Um passo da prova para todos, a partir da mesma fotografia do pelotão.
func _sim(h: float) -> void:
	gun += h
	ord.sort_custom(func(a: int, b: int) -> bool: return float(run[a]["d"]) > float(run[b]["d"]))
	for i in run.size():
		var r: Dictionary = run[i]
		_D[i] = r["d"]
		_X[i] = r["x"]
		_V[i] = r["v"]
	for k in ord.size():
		var r: Dictionary = run[ord[k]]
		r["pos"] = k + 1
		_corre(r, k, h)
	_separa(h)


func _corre(r: Dictionary, k: int, h: float) -> void:
	var i := int(r["i"])
	var d := float(r["d"])              # _D guarda 32 bits: arredondado, ele passava duas vezes pela mesma barreira ou posto
	var x := _X[i]
	var v := _V[i]
	if float(r["done"]) > 0.0 or bool(r["out"]):
		r["v"] = maxf(1.1 if gun - maxf(float(r["done"]), float(r["fr"])) < 9.0 else 0.0, v - h * 1.7)
		r["d"] = d + float(r["v"]) * h
		if _hi() > 3.0:
			r["x"] = minf(x + h * 0.25, _hi()) if i % 2 == 0 else x
		return
	# quem está em volta
	var ah := 99.0
	var aj := -1
	var fd := 9.0                       # folga para a direita (fora) e para a esquerda (dentro)
	var fe := 9.0
	var abrigo := 0.0
	for q in range(k - 1, -1, -1):
		var j := ord[q]
		var g := _D[j] - d
		if g > 6.5:
			break
		var o: Dictionary = run[j]
		if float(o["done"]) > 0.0 or bool(o["out"]):
			continue
		var sx := _X[j] - x
		var ax := absf(sx)
		if g < 1.2:
			if sx >= 0.0:
				fd = minf(fd, ax)
			else:
				fe = minf(fe, ax)
		if ax < 0.52 and g < ah:
			ah = g
			aj = j
		if ax < 0.95:
			abrigo = maxf(abrigo, smoothstep(0.5, 1.2, g) * (1.0 - smoothstep(2.0, 5.5, g)) * (1.0 - smoothstep(0.22, 0.95, ax)))
	for q in range(k + 1, ord.size()):
		var j := ord[q]
		if d - _D[j] > 1.2:
			break
		var sx := _X[j] - x
		if sx >= 0.0:
			fd = minf(fd, absf(sx))
		else:
			fe = minf(fe, absf(sx))
	r["ah"] = ah
	r["aj"] = aj
	r["fd"] = fd
	r["fe"] = fe
	r["abrigo"] = abrigo
	r["dr"] = abrigo > 0.35
	if i != me:
		if gun >= float(r["prox"]):
			_pensa(r, k)
	else:
		_meu_plano(r, k)
	# custo do passo: economia, ar, calor, lactato
	var u := clampf(d / L, 0.0, 1.0)
	var lac := float(r["L"])
	var cf := float(r["eco"]) * (1.0 + _calor(r, u)) * (1.0 + 0.035 * lac * lac) * _ar(r, v, abrigo) * _piso(r)
	# técnica escolhida: passada econômica ou potente
	var plano := athlete_plan(i)
	cf *= 1.0 + 0.004 * plano
	r["cf"] = cf
	var cv := float(r["cv"])
	var top := float(r["top"]) * (1.0 - 0.16 * pow(lac, 1.5)) * _tampa(r) * (1.0 + 0.014 * plano)
	var pede := float(r["I"])
	if float(r["W"]) <= 0.0:
		if not bool(r["apagou"]):
			r["nota"] = "%s apagou a %d m" % [str(r.get("nota", "")), roundi(L - d)]
		r["apagou"] = true
	elif float(r["W"]) > 0.05:
		r["apagou"] = false
	if bool(r["apagou"]):
		pede = minf(pede, 0.97)
	if C.has("Lg"):
		pede = minf(pede, lerpf(2.0, 0.88, _parede(r)))
	var vt := minf(pede * cv / cf, top)
	# na roda de alguém o ritmo é o dele, até o teto de esforço escolhido
	var alvo := int(r["alvo"])
	if alvo >= 0:
		var g := _D[alvo] - d
		var va := lerpf(float(run[alvo]["vm"]), _V[alvo], 0.35) if absf(float(run[alvo]["vm"]) - _V[alvo]) < 0.35 else _V[alvo]
		vt = minf(vt, va + clampf((g - GAP * 1.05) * (0.30 if g < 4.0 else 0.45), -1.0, 1.0 if i != me or resp_t <= 0.0 else 1.6))
	if ah < GAP * 1.7:
		vt = minf(vt, _V[aj] + (ah - GAP * 0.92) * 1.3)
	vt = maxf(vt, 0.4)
	if kind == "marcha":
		vt *= 1.0 - 0.016 * float(r["firma"])
		_tecnica(r, v, h)
		if float(r["pena"]) > gun:
			vt = 0.0
	var dv := 0.0
	if vt > v:
		dv = minf((vt - v) * (1.0 - exp(-h * 1.7)), h * (3.2 if gun < 5.0 else 1.25))
	else:
		dv = (vt - v) * (1.0 - exp(-h * 2.4))
	v += dv
	r["v"] = v
	_gasta(r, v, cf, h)
	# lateral: só entra onde cabe um corpo
	var quer := clampf((float(r["lx"]) - x) * 1.7, -0.95, 0.95)
	if int(r["raia"]) >= 0 and not _saiu_da_raia(r):
		quer = 0.0
	var gx := lerpf(float(r["gx"]), quer, 1.0 - exp(-h * 3.5))
	var dx := gx * h
	r["fechado"] = move_toward(float(r["fechado"]), 0.0, h)
	if dx > 0.0 and fd - LADO < dx:
		dx = maxf(0.0, fd - LADO)
		r["fechado"] = 0.5
		gx = dx / h
	elif dx < 0.0 and fe - LADO < -dx:
		dx = -maxf(0.0, fe - LADO)
		r["fechado"] = 0.5
		gx = dx / h
	r["gx"] = gx
	if x < _lo() - 0.05:
		x = move_toward(x, _lo(), h * 1.2)      # volta da zona de punição para a rua
	else:
		x = clampf(x + dx, _lo(), _hi() if int(r["raia"]) < 0 or _saiu_da_raia(r) else 12.0)
	r["x"] = x
	# por fora na curva o chão é mais comprido
	var ds := v * h / (1.0 + _k(d) * x)
	if float(r["pena"]) > gun:
		# parado na zona, fora do caminho dos outros
		x = move_toward(float(r["x"]), Cena.ZONA_X, h * 1.4)
		r["x"] = x
		ds = 0.0
		r["W"] = minf(1.0, float(r["W"]) + h * 0.004)
	r["d"] = d + ds
	r["g_fora"] = float(r.get("g_fora", 0.0)) + v * h - ds
	_eventos(r, d, h)
	if float(r["d"]) >= L and not bool(r["out"]):
		r["done"] = gun - (float(r["d"]) - L) / maxf(1.0, ds / h) + float(r.get("soma", 0.0))
		_cruzou(r)


## O calor cobra mais no fim; cada gole devolve um pouco.
func _calor(r: Dictionary, u: float) -> float:
	if not estrada:
		return float(r["calor"]) * u
	return float(r["calor"]) * maxf(0.15 * u, u * 1.35 - 0.95 * float(r["agua"]) / maxf(1.0, postos.size()))


func _saiu_da_raia(r: Dictionary) -> bool:
	return kind != "800" or float(r["d"]) > CURVA + 1.0


## Resistência do ar: 5% do custo no ritmo da prova. O vácuo tira até dois terços; vento contra pesa ao quadrado.
func _ar(r: Dictionary, v: float, abrigo: float) -> float:
	var va := maxf(0.0, v - _vento.dot(_rumo(float(r["d"]))))
	return 1.0 - AR + AR * pow(va / Vr, 2.0) * (1.0 - VACUO * abrigo)


## Direção da corrida ali (sem montar a transformação inteira).
func _rumo(d: float) -> Vector3:
	if kind == "maratona":
		return Vector3(1, 0, 0)
	if kind == "marcha":
		return Cena.ponto_marcha(fposmod(d - L, QM)).basis.z
	if obs and d >= D0:
		return Cena.rumo_obs(fposmod(d - L, LO))
	var s := fposmod(d - L, 400.0)
	if s < CURVA:
		var y := PI / 2 + s / R0
		return Vector3(sin(y), 0, cos(y))
	if s < 200.0:
		return Vector3(-1, 0, 0)
	if s < 200.0 + CURVA:
		var y := PI * 1.5 + (s - 200.0) / R0
		return Vector3(sin(y), 0, cos(y))
	return Vector3(1, 0, 0)


func _piso(r: Dictionary) -> float:
	return 1.0 if not C.has("Lg") else 1.0 + 0.05 * _parede(r)


## Sem glicogênio o corpo troca de combustível: o passo encarece e o teto cai (a parede dos 30 km).
func _parede(r: Dictionary) -> float:
	return 1.0 - smoothstep(0.0, 0.085, float(r["G"]))


func _tampa(_r: Dictionary) -> float:
	return 1.0


## Reserva, lactato e glicogênio depois de um passo.
func _gasta(r: Dictionary, v: float, cf: float, h: float) -> void:
	var cv := float(r["cv"])
	var D := float(r["D"])
	var ve := v * cf
	r["ve"] = ve
	var exc := (ve - cv) * h
	var lac := float(r["L"])
	if exc > 0.0:
		lac += exc / D * (0.92 + 1.1 * maxf(0.0, ve / cv - 1.24))
	else:
		exc *= 0.62 * float(r["res"]) * (1.0 - 0.55 * lac)
		lac -= h * 0.038 * clampf(1.0 - ve / cv, 0.0, 0.25) * float(r["res"])
	# trocar de ritmo custa: acelerar o corpo gasta mais do que manter, e dói mais em quem já está ácido
	var vm := float(r["vm"])
	r["vm"] = lerpf(vm, v, 1.0 - exp(-h / 2.5))
	if v - vm > 0.13 and gun > 6.0:
		var troca := v * (v - vm - 0.13) * (1.0 - exp(-h / 2.5)) * 0.8 * (1.0 + 0.9 * lac) / D
		if int(r["i"]) == me and resp_t > 0.0:
			troca *= 0.6
		exc += troca * D
		r["g_tr"] = float(r.get("g_tr", 0.0)) + troca * D
		lac += troca * 0.7
	r["W"] = clampf(float(r["W"]) - exc / D, 0.0, 1.0)
	r["E"] = r["W"]
	r["L"] = clampf(lac, 0.0, 1.0)
	if C.has("Lg"):
		r["G"] = maxf(0.0, float(r["G"]) - v * h * pow(ve / Vr, 4.0) / (L * float(C["Lg"])))
	_fad[int(r["i"])] = clampf(0.55 * lac + 0.45 * (1.0 - float(r["W"])), 0.0, 1.0)


## Ninguém ocupa o lugar do outro: ombro com ombro o de fora cede; de frente, quem vem atrás segura.
func _separa(h: float) -> void:
	for k in ord.size() - 1:
		var a: Dictionary = run[ord[k]]
		for q in range(k + 1, mini(k + 5, ord.size())):
			var b: Dictionary = run[ord[q]]
			var g := absf(float(a["d"]) - float(b["d"]))
			if g > GAP:
				if q > k + 2:
					break
				continue
			var dx := float(a["x"]) - float(b["x"])
			if absf(dx) >= LADO:
				continue
			var s := signf(dx) if absf(dx) > 0.02 else (1.0 if int(a["i"]) > int(b["i"]) else -1.0)
			var f := (LADO - absf(dx)) * (1.0 - exp(-h * (3.2 if g < 0.9 else 1.2)))
			# quem se coloca melhor cede menos
			var pa := 0.5 - 0.7 * (_dm(int(a["i"]), "posicao") - _dm(int(b["i"]), "posicao"))
			pa = clampf(pa, 0.25, 0.75)
			if int(a["raia"]) >= 0 and not _saiu_da_raia(a):
				continue
			a["x"] = clampf(float(a["x"]) + s * f * pa, _lo(), _hi() + 2.6)
			b["x"] = clampf(float(b["x"]) - s * f * (1.0 - pa), _lo(), _hi() + 2.6)
			if g > 0.45 and absf(dx) < 0.45:
				var tras := b if float(b["d"]) <= float(a["d"]) else a
				tras["v"] = maxf(1.0, float(tras["v"]) - h * 1.6)


## O que o percurso faz com quem passa (barreiras, fosso, juízes, água).
func _eventos(r: Dictionary, antes: float, _h: float) -> void:
	if obs:
		_barreiras(r, antes)
	elif estrada:
		_estrada(r, antes)


# ------------------------------------------------------------------ estrada: água, calor, técnica e juízes

## Posto de água e, na marcha, os juízes do trecho.
func _estrada(r: Dictionary, antes: float) -> void:
	var d := float(r["d"])
	var i := int(r["i"])
	for q in postos:
		if antes < q and d >= q:
			var pegou := rng.randf() < 0.72 + 0.2 * dom(i, "leitura")
			if i == me and W <= 1.0:
				pegou = arma == "agua"
				if not pegou:
					hud.pop("PASSOU SEM PEGAR ÁGUA", Hud.CORAL)
				arma = ""
			elif i == me:
				pegou = rng.randf() < 0.7
			if i == me:
				garrafas.append(pegou)
			if pegou:
				_bebe(r)
	if kind == "maratona" and i != me and not r.has("murou") and L - d > 900.0 and _parede(r) > 0.8:
		r["murou"] = true
		var g := d - float(run[me]["d"])
		if g > -25.0 and g < 60.0:
			_manchete("%s BATEU NA PAREDE" % str(people[i]["sobrenome"]).to_upper(), 3.2)
	if i == me and kind == "maratona" and antes < L * 0.5 and d >= L * 0.5:
		hud.pop("MEIA MARATONA EM %s" % Sport.fmt_time(gun, 0), Hud.WHITE)
	if kind != "marcha":
		return
	if bool(r["deve"]):
		var zona := fposmod(L, QM) + Cena.ZONA
		var z0 := fposmod(antes - zona, QM)
		var z1 := fposmod(d - zona, QM)
		if z1 < z0 and antes > 0.0:
			r["deve"] = false
			r["pena"] = gun + 120.0
			if i == me:
				hud.say("ZONA DE PUNIÇÃO", "Três cartões vermelhos: 2 minutos parado", Hud.CORAL, 2.6)
				_chama("comando")
	for k in juizes.size():
		var j: Dictionary = juizes[k]
		var s0 := fposmod(antes - L - float(j["s"]), QM)
		var s1 := fposmod(d - L - float(j["s"]), QM)
		if s1 < s0:
			_julga(r, k)


func _bebe(r: Dictionary) -> void:
	r["agua"] = float(r["agua"]) + 1.0
	r["G"] = minf(1.0, float(r["G"]) + 0.017)
	r["copo"] = 2.6
	if int(r["i"]) == me and W <= 1.0:
		hud.pop("PEGOU A GARRAFA", Hud.TEAL)
		Sfx.play("ok", 0.5)


## Técnica da marcha: `ct` = risco de perder o contato (cresce com a velocidade acima do limite técnico), `jo` = risco de
## dobrar o joelho (cresce com o cansaço). Firmar a técnica baixa os dois e custa um pouco de velocidade.
func _tecnica(r: Dictionary, v: float, h: float) -> void:
	var u := clampf(float(r["d"]) / L, 0.0, 1.0)
	var lac := float(r["L"])
	var vt := _limite(r)
	var f := float(r["firma"])
	var ct := smoothstep(-0.050, 0.060, v / vt - 1.0) - 0.24 * f
	var jo := 0.12 + 0.50 * u * (1.25 - dom(int(r["i"]), "relaxamento")) + 0.42 * lac * lac - 0.30 * f
	r["ct"] = lerpf(float(r["ct"]), clampf(ct, 0.0, 1.0), 1.0 - exp(-h / 1.4))
	r["jo"] = lerpf(float(r["jo"]), clampf(jo, 0.0, 1.0), 1.0 - exp(-h / 3.0))


## Velocidade em que o pé de trás começa a sair antes de o da frente tocar (m/s).
func _limite(r: Dictionary) -> float:
	var u := clampf(float(r["d"]) / L, 0.0, 1.0)
	return Vr * (1.042 + 0.055 * (float(r["tec"]) - 0.75)) * (1.0 - 0.022 * u - 0.020 * float(r["L"]))


## Um juiz olha quem passa. Placa amarela é aviso (uma por infração de cada juiz); cartão vermelho, um só por juiz.
## Três vermelhos mandam à zona de punição; o quarto elimina.
func _julga(r: Dictionary, k: int) -> void:
	var i := int(r["i"])
	if float(r["done"]) > 0.0 or bool(r["out"]) or float(r["pena"]) > gun:
		return
	var contato := float(r["ct"]) >= float(r["jo"])
	var risco := maxf(float(r["ct"]), float(r["jo"]))
	var amar: Dictionary = r["amar"]
	var verm: Dictionary = r["verm"]
	var chave := "%d%s" % [k, "c" if contato else "j"]
	var p1 := (risco - 0.46) * 0.42
	var p2 := (risco - 0.62) * 0.26
	if i == me and W <= 1.0:
		p1 *= 2.2
		p2 *= 2.2
	if not verm.has(k) and rng.randf() < p2:
		verm[k] = contato
		if i == me:
			_manchete("CARTÃO VERMELHO: %s" % ("PERDA DE CONTATO" if contato else "JOELHO DOBRADO"), 4.0)
			if W <= 1.0:
				Sfx.play("apito_curto")
				Ctl.rumble(0.7, 0.5, 0.3)
			_chama("comando")
		if verm.size() == 3:
			if L - float(r["d"]) < QM * 0.9:
				r["soma"] = 120.0       # sem volta para cumprir: os 2 minutos entram no tempo final
				if i == me:
					hud.say("+2 MINUTOS", "Terceiro cartão perto da chegada", Hud.CORAL, 2.4)
			else:
				r["deve"] = true
				if i == me:
					hud.say("TERCEIRO CARTÃO", "Entre na zona de punição nesta volta", Hud.CORAL, 2.6)
		elif verm.size() >= 4:
			r["out"] = true
			r["fr"] = gun
			if i == me:
				hud.say("DESCLASSIFICADO" if not fem else "DESCLASSIFICADA", "Quarto cartão vermelho", Hud.CORAL, 3.0)
				Sfx.aww(0.8)
				if W > 1.0:
					_pousa()
	elif not amar.has(chave) and rng.randf() < p1:
		amar[chave] = true
		if i == me:
			hud.pop("PLACA AMARELA  %s" % ("~ CONTATO" if contato else "> JOELHO"), Hud.GOLD)
		if W <= 1.0:
			juizes[k]["t"] = 2.6
			juizes[k]["tipo"] = contato


# ------------------------------------------------------------------ obstáculos

## Distância até a próxima barreira e qual ela é na volta (4ª = fosso). Longe do primeiro trecho não há barreiras.
func _proxima(d: float) -> Array:
	var s := d - D0 if d < D0 else fposmod(d - D0, LO)
	for j in BO.size():
		if BO[j] - s > TK * 0.55:
			return [BO[j] - s, j]
	return [BO[0] + LO - s, 0]


func _barreiras(r: Dictionary, antes: float) -> void:
	var d := float(r["d"])
	if d < D0 - 3.0:
		return
	var s1 := d - D0
	var s0 := antes - D0
	var v0 := floorf(maxf(s1, 0.0) / LO)
	var eu := int(r["i"]) == me
	if eu and tarde_j >= 0:
		# um toque atrasado em até 40 cm ainda vale: a janela é igual dos dois lados do ponto certo
		if arma != "" or s1 - tarde_b > 0.40:
			var j := tarde_j
			tarde_j = -1
			_salta(r, j)
		return
	for j in BO.size():
		var b := BO[j] + v0 * LO - TK
		if s0 < b and s1 >= b and b + TK < 7.0 * LO:
			if eu and W <= 1.0 and arma == "":
				tarde_j = j
				tarde_b = b
				return
			_salta(r, j)
			return


## Passagem. q 0 a 1 = passada certa. Rasante custa pouco; batida e queda no fundo do fosso custam muito.
func _salta(r: Dictionary, j: int) -> void:
	var i := int(r["i"])
	var lac := float(r["L"])
	var tec := dom(i, "ataque_barreira")
	var q := clampf(0.66 + 0.45 * (tec - 0.55) + rng.randfn(0.0, 0.13) - 0.28 * lac * lac - (0.10 if float(r["ah"]) < 1.9 else 0.0), 0.0, 1.0)
	var voo := j == FOSSO and not fem and tec > 0.80 and lac < 0.75
	var dbg_e := arma_e
	var dbg_d := desc
	if i == me and W <= 1.0 and gun - vivo_t > 1.8:          # quem acabou de voltar ao tempo real não viu a barreira chegar
		q = (1.0 - smoothstep(0.30 * ease_k(), 1.25 * ease_k(), absf(arma_e))) * (1.0 - 1.1 * maxf(0.0, absf(desc) - 0.08))
		if arma == "":
			q = 0.0
		voo = arma == "voo"
		arma = ""
		arma_e = 9.0
	elif i == me:
		voo = false
		q = maxf(q, 0.55)
	r["q"] = q
	r["voo"] = voo
	var v := float(r["v"])
	var alto := 0.914 if not fem else 0.80
	var custo := (1.1 + 3.4 * (1.0 - q)) * alto
	var perde := 0.022 + 0.10 * (1.0 - q)
	if j == FOSSO:
		custo = (2.0 + 3.2 * (1.0 - q)) if not voo else (2.9 + 4.5 * (1.0 - q))
		perde = (0.115 + 0.12 * (1.0 - q)) if not voo else (0.055 + 0.34 * maxf(0.0, 0.75 - q))
	var batida := q < 0.16 and (i == me or rng.randf() < 0.5)
	if batida:
		perde += 0.22
		custo += 3.0
	r["v"] = v * (1.0 - perde)
	r["vm"] = minf(float(r["vm"]), float(r["v"]) + 0.35)
	r["W"] = maxf(0.0, float(r["W"]) - custo / float(r["D"]))
	r["g_bar"] = float(r.get("g_bar", 0.0)) + custo
	r["L"] = clampf(lac + custo / float(r["D"]) * 0.7, 0.0, 1.0)
	if i == me:
		desc = 0.0
		feita_t = gun
		if W > 1.0:
			return
		if batida:
			hud.pop("TROPEÇOU NA BARREIRA" if j != FOSSO else "CAIU NO FUNDO DO FOSSO", Hud.CORAL)
			cam.shake = 0.5
			Sfx.play("barra")
		elif q > 0.78:
			hud.pop("PASSADA CERTA" if j != FOSSO else ("POR CIMA DO FOSSO" if voo else "BOM IMPULSO NA BARREIRA"), Hud.TEAL)
		elif q > 0.42:
			hud.pop("PASSOU", Hud.WHITE)
		else:
			hud.pop("PASSADA QUEBRADA", Hud.GOLD)
		note("barreira %d q=%.2f" % [j + 1, q])
		if OS.has_environment("DBG"):
			print("  barreira %d aos %.0f m  q %.2f  arma_e %.2f  desc %.2f  %s" % [j + 1, float(r["d"]), q, dbg_e, dbg_d, "batida" if batida else ""])


## Últimos metros antes da barreira: {up}{down} acertam a passada e o impulso tem hora.
func _aproxima(r: Dictionary, dt: float) -> bool:
	if not obs or W > 1.0 or float(r["d"]) < D0 - 14.0:
		return false
	var b := _proxima(float(r["d"]))
	var g := float(b[0])
	if g > 14.0:
		if g < 18.0:
			desc = 0.0
		if tarde_j < 0:
			arma = ""           # o toque de uma barreira não serve para a seguinte
		return false
	if desc == 0.0:
		# a passada chega onde chega; vir embalado ou no meio do pelotão piora o acerto
		desc = clampf(rng.randfn(0.0, 0.24), -0.5, 0.5)
		if absf(desc) < 0.02:
			desc = 0.03
	desc = clampf(desc + Ctl.dir.y * dt * 0.55, -0.55, 0.55)
	if arma == "" and g < 5.0:
		if Ctl.hit("x"):
			arma = "pe" if int(b[1]) == FOSSO else "passa"
			arma_e = g - TK
		elif Ctl.hit("y") and int(b[1]) == FOSSO:
			arma = "voo"
			arma_e = g - TK
	return true


# ------------------------------------------------------------------ cabeça dos corredores

## Ritmo médio que ainda cabe até a chegada, com a reserva que sobrou.
func _justo(r: Dictionary) -> float:
	var dl := maxf(1.0, L - float(r["d"]))
	var cf := float(r["eco"]) * (1.0 + _calor(r, 0.5 + 0.5 * float(r["d"]) / L)) * 0.988 * (1.0 + 0.03 * pow(maxf(float(r["L"]), 0.45), 2.0))
	var cv := float(r["cv"])
	var top := float(r["top"]) * (1.0 - 0.16 * pow(float(r["L"]), 1.5)) * _tampa(r)
	var tt := (dl * cf - float(r["W"]) * float(r["D"]) * 0.97 + _pedagio(dl)) / cv
	var v := top if tt <= dl / top else dl / tt
	if C.has("Lg"):
		var vg := Vr * pow(maxf(0.02, float(r["G"]) - _reserva_g(r)) * L * float(C["Lg"]) / dl, 0.25)
		v = minf(v, vg / cf) if dl > 900.0 else v
	return minf(v, top)


## Glicogênio que cada um guarda para não bater na parede. Quem lê mal o próprio ritmo planeja no osso e paga depois dos 30 km.
func _reserva_g(r: Dictionary) -> float:
	if kind != "maratona":
		return 0.0
	var i := int(r["i"])
	return 0.010 if i == me else lerpf(-0.085, 0.060, clampf(dom(i, "ritmo") * 0.5 + 0.6 * float(r["ph0"]), 0.0, 1.0)) * byd(0.7, 1.0, 1.0)


## Reserva (m) que as barreiras que faltam ainda vão cobrar.
func _pedagio(dl: float) -> float:
	return 0.0 if not obs else minf(dl / LO, 7.0) * (4.0 * 2.3 + 6.2)


## Quanto dá para passar do ritmo justo para não perder a roda: só o que a reserva tiver de sobra para esta altura.
func _margem(r: Dictionary) -> float:
	var resta := (L - float(r["d"])) / L
	return clampf(0.012 + 0.03 * dom(int(r["i"]), "sofrimento") + 0.22 * (float(r["W"]) - 0.92 * resta), 0.004, 0.075)


## Corredor livre: escolhe a linha com menos gente lenta na frente, sem dar volta à toa por fora.
func _linha(i: int, k: int, v: float) -> float:
	var d := _D[i]
	var x := _X[i]
	var best := INF
	var out := x
	var curva := _k(d) > 0.0 or _k(d + 12.0) > 0.0
	var c := _lo() + 0.25
	while c <= minf(_hi(), 4.6):
		var nota := absf(c - x) * 0.55 + (absf(c) * 0.12 if kind == "maratona" else (c - _lo()) * (0.62 if curva else 0.22))
		for q in range(maxi(0, k - 7), mini(ord.size(), k + 4)):
			var j := ord[q]
			if j == i or float(run[j]["done"]) > 0.0:
				continue
			var g := _D[j] - d
			var ax := absf(_X[j] - c)
			if g > 8.0 or g < -1.6 or ax > 0.66:
				continue
			if g > 0.8:
				nota += (1.0 - ax * 0.6) * clampf(0.35 + (v - _V[j]) * 1.6, 0.0, 3.0) * (1.0 - g / 9.0) * 1.7
			else:
				nota += 1.6
		if nota < best:
			best = nota
			out = c
		c += 0.78
	return out


## Linha natural de quem corre livre.
func _dentro() -> float:
	return -0.3 if kind == "maratona" else 0.3


## Uma decisão. Roda a cada 0,3 a 0,9 s, conforme a leitura de prova.
func _pensa(r: Dictionary, k: int) -> void:
	_decide(r, k)
	if kind == "marcha":
		# cada um aceita um tanto de risco com os juízes; com cartões, recua
		var i := int(r["i"])
		var o := decide(i, {"resta": 1.0 - _D[i] / L})
		var folga := lerpf(-0.030, 0.012, float(o["risco"])) - 0.012 * (r["verm"] as Dictionary).size()
		if L - _D[i] < 700.0:
			folga += 0.018
		r["I"] = minf(float(r["I"]), _limite(r) * (1.0 + folga) * float(r.get("cf", 1.0)) / float(r["cv"]))
		r["firma"] = move_toward(float(r["firma"]), 1.0 if maxf(float(r["ct"]), float(r["jo"])) > 0.66 else 0.0, 0.4)


func _decide(r: Dictionary, k: int) -> void:
	var i := int(r["i"])
	var d := _D[i]
	var dl := L - d
	var u := d / L
	var ler := dom(i, "leitura")
	r["prox"] = gun + lerpf(0.85, 0.3, clampf(ler, 0.0, 1.0)) * (1.0 + 0.3 * float(r["ph"]))
	var cv := float(r["cv"])
	var cf := float(r.get("cf", 1.0))
	var vj := _justo(r) * (1.0 + float(r["erro"]) * smoothstep(0.0, 0.3, dl / L))
	var Ij := vj * cf / cv
	var W0 := float(r["W"])
	var ah := float(r["ah"])
	var perfil := str(r["perfil"])
	var dentro := _dentro()
	r["modo"] = ""
	# largada: achar lugar sem gastar demais
	var abre := 90.0 if L > 900.0 else 60.0
	if d < abre:
		r["alvo"] = -1
		var forte := 1.0 + 0.04 * (1.0 if int(r["quer"]) <= 3 else -0.3) + 0.03 * float(r["ousa"])
		r["I"] = (Ij * forte) if ah > 3.0 else Ij * 1.03
		if int(r["raia"]) < 0 or _saiu_da_raia(r):
			r["lx"] = _linha(i, k, _V[i] + 0.2)
		return
	# saída da raia nos 800 m: converge aos poucos pela reta oposta
	if kind == "800" and d < CURVA + 45.0:
		r["alvo"] = -1
		r["I"] = Ij * (1.03 if int(r["quer"]) <= 3 else 0.985)
		var fora := clampf((CURVA + 45.0 - d) / 45.0, 0.0, 1.0)
		r["lx"] = maxf(_linha(i, k, _V[i]), float(r["x"]) * fora * 0.7) if _saiu_da_raia(r) else r["x"]
		return
	# ataque planejado
	var atk: Array = r["atk"]
	if not atk.is_empty() and dl <= float(atk[0]):
		atk.pop_front()
		var ultimo := atk.is_empty()
		var o := decide(i, {"placar": 1.0 - 2.0 * (k / maxf(1.0, ord.size() - 1.0)), "resta": dl / L})
		if ultimo or (W0 > 0.45 and Sport.vale(o, clampf(W0 + 0.1, 0.0, 1.0), 1.0, 0.8) > 0.0):
			r["ataca"] = 0.0 if ultimo else d + (rng.randf_range(110, 220) if not estrada else rng.randf_range(350, 700))
			_atacou(r)
	var atacando := r.has("ataca") and (float(r["ataca"]) <= 0.0 or d < float(r["ataca"]))
	# responder a quem foi embora
	if not ataque.is_empty() and int(ataque["i"]) != i and not atacando and gun - float(ataque["t"]) < 6.0 and not (ataque["visto"] as Dictionary).has(i):
		var g := float(run[int(ataque["i"])]["d"]) - d
		if g > -2.5 and g < 14.0 and gun - float(ataque["t"]) > lerpf(2.6, 0.5, clampf(ler, 0.0, 1.0)):
			ataque["visto"][i] = true
			var final_: bool = dl < 520.0 * (3.0 if estrada else 1.0)
			var topa := final_ and dl < _alcance(r) * 1.12 or (W0 > 0.5 and rng.randf() < 0.35 + 0.45 * dom(i, "sofrimento"))
			if topa:
				r["cobre"] = [int(ataque["i"]), gun + (9.0 if not final_ else 999.0)]
	var cobre := r.has("cobre") and gun < float(r["cobre"][1]) and float(run[int(r["cobre"][0])]["done"]) < 0.0
	# chegada: o que sobrou, até a linha
	var solta := dl <= _alcance(r) * (1.02 if perfil == "chutador" else 1.0) and (atacando or cobre or dl < 130.0 or perfil == "puxador" and dl < 420.0)
	if solta or atacando:
		r["alvo"] = -1
		r["I"] = maxf(Ij * 1.004, 1.0) if solta or float(r["ataca"]) <= 0.0 else maxf(Ij * 1.07, 1.10)
		r["modo"] = "ataca"
		r["lx"] = _linha(i, k, minf(float(r["I"]) * cv / cf, float(r["top"])))
		return
	var teto := Ij * (1.0 + _margem(r))
	if cobre:
		r["alvo"] = _abrigo_de(int(r["cobre"][0]), i)
		r["I"] = maxf(teto, minf(1.0 + 0.45 * W0, Ij * (1.15 if L < 2000.0 or dl < 900.0 else 1.07)))
		r["lx"] = _atras(i, k, int(r["alvo"]))
		r["modo"] = "cobre"
		return
	# quem quer a ponta puxa; quem não quer, segura o ritmo e olha para os lados
	var puxa := u >= float(r["puxa"])
	if puxa and k > 0 and vj > _V[ord[0]] * 0.995 and _D[ord[0]] - d < 25.0:
		r["alvo"] = -1
		r["I"] = Ij * 1.05
		r["lx"] = _linha(i, k, _V[i] + 0.3)
		r["modo"] = "sobe"
		return
	if k == 0:
		r["alvo"] = -1
		var f := (0.995 + 0.012 * animo) if puxa else lerpf(float(C["folga"]), 0.995, animo)
		# sozinho na frente e olhando para trás: ninguém ajuda, o ritmo cai mais
		if not puxa and L > 900.0:
			f -= 0.012 * (0.5 + 0.5 * sin(gun * 0.21 + float(r["ph"]) * TAU))
		r["I"] = Ij * f
		r["lx"] = dentro
		return
	# no pelotão: roda de quem está à frente, no lugar que o perfil prefere
	var frente := ord[k - 1]
	for q in range(k - 1, maxi(-1, k - 5), -1):
		var j := ord[q]
		if _D[j] - d > 0.9 and float(run[j]["done"]) < 0.0 and absf(_X[j] - _X[i]) < 1.1:
			frente = j
			break
	var gf := _D[frente] - d
	if gf > 9.0:
		# ficou: corre a própria prova ou busca quem está ao alcance
		r["alvo"] = -1
		r["I"] = Ij * (1.03 if gf < 25.0 and W0 > 0.4 else 1.0)
		r["lx"] = dentro
		return
	var quer := int(r["quer"])
	if perfil == "irregular" and fmod(gun + float(r["ph"]) * 40.0, 46.0) < 9.0:
		quer = 1 + int(float(r["ph"]) * 4.0)
	if u > 0.62:
		quer = mini(quer, 5 if u < 0.8 else 4)
	if k + 1 > quer + 1 and W0 > 0.35 and gun > float(r["sobe"]) + 14.0 and vj * 1.02 > _V[i]:
		r["sobe"] = gun
	if gun < float(r["sobe"]) + 5.0 + 4.0 * float(r["ph"]) and k + 1 > quer:
		r["alvo"] = -1
		r["I"] = minf(teto, float(r["ve"]) / cv + 0.05 if r.has("ve") else teto)
		r["I"] = maxf(float(r["I"]), Ij * 1.0)
		r["lx"] = _linha(i, k, _V[i] + 0.35)
		r["modo"] = "sobe"
		return
	r["alvo"] = frente
	r["I"] = teto
	r["lx"] = _atras(i, k, frente)
	if k >= 3 and estrada and _D[ord[0]] - d > 12.0 and float(r["G"]) < 0.55 * dl / L + 0.02:
		r["alvo"] = -1
	if perfil == "tatico" and u > 0.45 and not (_k(d) > 0.0):
		# o tático não aceita o caixote: corre meia largura para fora, com saída livre
		r["lx"] = maxf(float(r["lx"]), dentro + 0.62)


## Linha de quem segue: exatamente atrás, ou meio corpo para fora se o lugar estiver ocupado.
func _atras(i: int, k: int, alvo: int) -> float:
	var x := _X[alvo]
	for q in range(maxi(0, k - 4), mini(ord.size(), k + 4)):
		var j := ord[q]
		if j == i or j == alvo:
			continue
		if absf(_D[j] - _D[i]) < 1.25 and absf(_X[j] - x) < LADO * 0.9:
			return x + 0.70 if _X[i] >= x - 0.1 else maxf(_lo(), x - 0.70)
	return maxf(_lo() + 0.1, x)


## Roda do atacante, ou a de quem já está nela.
func _abrigo_de(j: int, i: int) -> int:
	var best := j
	var g0 := _D[j] - _D[i]
	for q in ord:
		if q == i or q == j:
			continue
		var g := _D[q] - _D[i]
		if g > 0.8 and g < g0 and _D[j] - _D[q] < 4.5 and _V[q] > _V[j] - 0.3:
			best = q
			g0 = g
	return best if _D[best] > _D[i] + 0.4 else j


## Quantos metros de chute a reserva paga.
func _alcance(r: Dictionary) -> float:
	var top := float(r["top"]) * (1.0 - 0.16 * pow(float(r["L"]), 1.5)) * _tampa(r) * 0.97
	var cv := float(r["cv"]) / float(r.get("cf", 1.0))
	return float(r["W"]) * float(r["D"]) * top / maxf(0.35, top - cv)


func _atacou(r: Dictionary) -> void:
	var i := int(r["i"])
	if not ataque.is_empty() and gun - float(ataque["t"]) < 7.0:
		return
	ataque = {"i": i, "t": gun, "d": float(r["d"]), "visto": {}}
	var g := float(r["d"]) - float(run[me]["d"])
	if i != me and float(run[me]["done"]) < 0.0 and g > -6.0 and g < 30.0:
		_manchete("%s ATACOU" % str(people[i]["sobrenome"]).to_upper(), 3.2)
		if W > 1.0 and _na_ataque < (3 if estrada else 9):      # a imagem não para em cada escaramuça do miolo
			_chama("ataque")
		cheer(0.45)
	gesto_em(i, "largada", 0.6)


# ------------------------------------------------------------------ jogador

## Comandos, uma vez por quadro. O esforço é um alvo contínuo; as linhas e a roda são imediatas.
func _comanda(dt: float) -> void:
	var r: Dictionary = run[me]
	manual_x = 0.0
	resp_t = maxf(0.0, resp_t - dt)
	manchete_t = maxf(0.0, manchete_t - dt)
	if float(r["done"]) > 0.0 or bool(r["out"]):
		cola = -1
		return
	var perto := _aproxima(r, dt) or _posto_perto(r)
	if kind == "marcha":
		r["firma"] = move_toward(float(r["firma"]), 1.0 if Ctl.held("l") or Ctl.held("r") else 0.0, dt * 3.0)
	if not perto or estrada:
		cmd = clampf(cmd + Ctl.dir.y * dt * 0.20, 0.80, 1.60)
	manual_x = Ctl.dir.x
	if absf(manual_x) < 0.25:
		manual_x = 0.0
	if Ctl.hit("b"):
		if cola >= 0:
			cola = -1
			hud.pop("RITMO PRÓPRIO", Hud.WHITE)
			cmd = clampf(float(r.get("ve", 1.0)) / float(r["cv"]), 0.8, 1.6)
		else:
			cola = _escolhe_roda()
			hud.pop(("NA RODA DE " + str(people[cola]["sobrenome"]).to_upper()) if cola >= 0 else "NINGUÉM POR PERTO", Hud.TEAL if cola >= 0 else Hud.WHITE)
			if cola >= 0:
				cmd = maxf(cmd, _justo(r) * float(r.get("cf", 1.0)) / float(r["cv"]) * 1.05)
	if Ctl.hit("x") and not perto:
		_acao(r)
	if W > 1.0 and (Ctl.hit("a") or Ctl.hit("b") or absf(manual_x) > 0.5) and not Ctl.bot_on:
		_chama("comando")
	if Ctl.hit("y") and C.has("W") and not final_ok and not perto:
		_troca_tempo()


## Mesa do posto chegando: a garrafa tem hora certa e fica do lado de fora da rua.
func _posto_perto(r: Dictionary) -> bool:
	if not estrada or W > 1.0:
		return false
	for q in postos:
		var g := q - float(r["d"])
		if g > 0.0 and g < 16.0:
			if arma == "" and g < 6.0 and Ctl.hit("x"):
				var e := absf(g - 1.6)
				if float(r["x"]) < _hi() - 1.5:
					hud.pop("LONGE DA MESA", Hud.GOLD)
				elif e < 1.5 * ease_k():
					arma = "agua"
				else:
					hud.pop("CEDO DEMAIS", Hud.GOLD)
			return g < 9.0
	return false


func _troca_tempo() -> void:
	if W > 1.0:
		_chama("comando")
	else:
		vivo = 0.0


func _escolhe_roda() -> int:
	var d := float(run[me]["d"])
	var best := 14.0
	var out := -1
	for j in run.size():
		if j == me or float(run[j]["done"]) > 0.0 or bool(run[j]["out"]):
			continue
		var g := float(run[j]["d"]) - d
		if g < 0.5:
			continue
		var nota := g + 1.6 * absf(float(run[j]["x"]) - float(run[me]["x"]))
		if nota < best:
			best = nota
			out = j
	return out


func _pode_responder() -> bool:
	return not ataque.is_empty() and int(ataque["i"]) != me and gun - float(ataque["t"]) < 4.2 and not (ataque["visto"] as Dictionary).has(me) \
		and float(run[int(ataque["i"])]["d"]) - float(run[me]["d"]) > -1.5 and float(run[int(ataque["i"])]["d"]) - float(run[me]["d"]) < 14.0


## Ação do momento: aqui, responder ao ataque.
func _acao(_r: Dictionary) -> void:
	if not _pode_responder():
		return
	ataque["visto"][me] = true
	var demora := gun - float(ataque["t"])
	cola = int(ataque["i"])
	resp_t = lerpf(9.0, 5.0, clampf(demora / 4.0, 0.0, 1.0))
	hud.pop("RESPOSTA IMEDIATA" if demora < 1.3 else "RESPONDEU", Hud.TEAL if demora < 1.3 else Hud.GOLD)
	Ctl.rumble(0.3, 0.2, 0.15)


## Traduz o que a pessoa pediu para as mesmas variáveis que os rivais usam.
func _meu_plano(r: Dictionary, k: int) -> void:
	var ataca := Ctl.held("a") and W <= 1.0
	r["sprint"] = 1.0 if ataca else 0.0
	r["alvo"] = -1
	r["modo"] = "ataca" if ataca else ""
	if cola >= 0 and (float(run[cola]["done"]) > 0.0 or bool(run[cola]["out"]) or _D[cola] - _D[me] > 26.0):
		cola = -1
	if ataca:
		cola = -1
		r["I"] = 2.0
		if not _presses.has("atk") and (ataque.is_empty() or gun - float(ataque["t"]) > 9.0) and gun > 12.0:
			_atacou(r)
		_presses["atk"] = true
	elif cola >= 0:
		r["alvo"] = cola
		r["I"] = maxf(cmd, 1.42) if resp_t > 0.0 else cmd
		if _D[cola] < _D[me] - 0.3:
			cola = -1
	else:
		r["I"] = cmd
	# linha
	if absf(manual_x) > 0.0:
		if cola >= 0 and absf(manual_x) > 0.6:
			# sai da roda mantendo a velocidade do grupo
			cola = -1
			cmd = clampf(maxf(cmd, _V[me] * float(r.get("cf", 1.0)) / float(r["cv"])), 0.8, 1.6)
		r["lx"] = clampf(_X[me] + manual_x * 0.75, _lo(), _hi())
	elif W > 1.0:
		r["lx"] = _atras(me, k, cola) if cola >= 0 else _linha(me, k, _V[me])
	elif cola >= 0:
		r["lx"] = _atras(me, k, cola)
	else:
		r["lx"] = _X[me]
	# caixote: alguém na frente, alguém do lado de fora e a guia (ou outro) por dentro
	var fechado := float(r["ah"]) < GAP * 1.55 and float(r["fd"]) < 0.95 and (float(r["fe"]) < 0.95 or _X[me] < _lo() + 0.75)
	preso = move_toward(preso, 1.0 if fechado else 0.0, 0.05)


# ------------------------------------------------------------------ transmissão: tempo real e miolo acelerado

func _tv(dt: float) -> void:
	if not C.has("W"):
		return
	var r: Dictionary = run[me]
	# o fim é o do líder, se ele estiver à vista; quem ficou para trás não espera em tempo real a prova dos outros
	var lider := float(run[ord[0]]["d"])
	var falta := L - (lider if lider - float(r["d"]) < 90.0 else float(r["d"]))
	if float(r["done"]) > 0.0 or bool(r["out"]):
		if W > 1.0:
			_pousa()
		return
	if not final_ok and falta <= float(C["fim"]):
		final_ok = true
		_chama("final")
	_dbg_t["vivo" if W <= 1.0 else "acel"] = float(_dbg_t.get("vivo" if W <= 1.0 else "acel", 0.0)) + dt
	if W <= 1.0:
		vivo -= dt
		# um lance em curso perto do jogador segura o tempo real
		var quente := not ataque.is_empty() and gun - float(ataque["t"]) < 7.0 and absf(float(run[int(ataque["i"])]["d"]) - float(r["d"])) < 30.0
		if vivo <= 0.0 and not final_ok and (not quente or vivo < (-6.0 if estrada else -14.0)) and _pode_acelerar(r):
			W = 1.01
			chamado = ""
		return
	var olha := 0.0 if not estrada else float(C["W"]) * float(r["v"]) * 0.22
	if chamado == "" and not agenda.is_empty() and float(r["d"]) >= agenda[0] - olha:
		var ponto: float = agenda.pop_front()
		alvo_d = ponto if estrada else -1.0
		_momento()
	if chamado == "":
		W = minf(W * (1.0 + dt * 5.0), float(C["W"]))
	elif estrada:
		# na estrada a imagem corta para o ponto marcado
		if alvo_d < 0.0:
			alvo_d = float(r["d"]) + 45.0
		var resto := alvo_d - float(r["d"])
		W = clampf(1.0 + resto / maxf(0.5, float(r["v"]) * 0.2), 1.0, minf(W * (1.0 + dt * 5.0), float(C["W"])))
		if resto < 0.6:
			_pousa()
	else:
		# freia a transmissão até a pista desenhada fechar uma volta inteira de diferença
		var resto := fposmod(off, _volta_m())
		if _volta_m() - resto < 0.6:
			resto = 0.0                     # mal tinha saído do tempo real
		W = clampf(1.0 + resto / maxf(0.5, float(r["v"]) * 0.2), 1.0, minf(W * (1.0 + dt * 5.0), float(C["W"])))
		if resto < 0.12:
			off = 0.0
			_pousa()


## Não acelera com uma barreira ou um posto na cara do jogador.
func _pode_acelerar(r: Dictionary) -> bool:
	if obs and float(r["d"]) > D0 - 14.0:
		return float(_proxima(float(r["d"]))[0]) > 16.0
	for q in postos:
		if q - float(r["d"]) > -1.0 and q - float(r["d"]) < 30.0:
			return false
	return true


## A imagem volta ao tempo real por este motivo. Um pedido da pessoa não espera a volta fechar: corta a câmera.
func _chama(por: String) -> void:
	if W <= 1.0:
		vivo = maxf(vivo, 9.0)
		return
	if chamado == "":
		chamado = por


func _pousa() -> void:
	W = 1.0
	vivo_t = gun
	var por := chamado
	_dbg_t["n_" + por] = int(_dbg_t.get("n_" + por, 0)) + 1
	chamado = ""
	alvo_d = -1.0
	if estrada:
		_corta(por)
	if por == "ataque":
		_na_ataque += 1
	vivo = maxf(vivo, {"comando": 7.0, "ataque": 11.0, "final": 9999.0}.get(por, 9.0) as float * (0.85 if estrada else 1.0))
	if por == "final":
		_manchete("RETA FINAL DA PROVA" if estrada else "ÚLTIMOS %d m" % (roundi((L - float(run[me]["d"])) / 50.0) * 50), 2.6)


## Corte de câmera na estrada: escolhe o pedaço de rua onde o próximo trecho em tempo real acontece.
func _corta(por: String) -> void:
	var r: Dictionary = run[me]
	var d := float(r["d"])
	if kind == "marcha":
		off = 0.0
	elif final_ok or por == "final" or L - d < RUA1 - RUA0 - 90.0:
		off = RUA1 - L
	else:
		cena_n += 1
		off = [150.0, 330.0, 470.0, 240.0, 400.0, 90.0, 290.0][cena_n % 7] - d
	if mesa != null:
		mesa.visible = false
		for q in postos:
			if q > d and q - d < 160.0:
				mesa.visible = true
				mesa.transform = _xf(q + off, 0.0)
	corte_t = 1.5
	cam.cut(_da_rua(d + off + 9.5, float(r["x"]), 2.1), _xf(d + off, float(r["x"])) * Vector3(0.4, 1.0, 0), 40)


## Câmera de frente na estrada: do lado livre da rua e nunca atrás da grade, onde a cabeça do público tapava a prova.
func _da_rua(d: float, x: float, alto: float) -> Vector3:
	var lado := x - 2.4 if x > (_lo() + _hi()) * 0.5 else x + 2.4
	return _xf(d, clampf(lado, _lo(), _hi())) * Vector3(0, alto, 0)


## Desloca a pista desenhada. Quando a diferença fecha uma volta inteira, a imagem e a distância real coincidem de novo.
func _alinha(antes: float, depois: float) -> void:
	if estrada:
		off = depois
		if kind == "maratona" and float(run[me]["d"]) + off > RUA1 - 160.0:
			_corta("")
		return
	var q := _volta_m()
	if chamado != "" and floorf(antes / q) != floorf(depois / q):
		off = 0.0
		_pousa()
		return
	off = fmod(depois, q)


func _manchete(s: String, dur := 3.0) -> void:
	manchete = s
	manchete_t = dur


## Momento de decisão no miolo: descreve a situação real do pelotão.
func _momento() -> void:
	chamado = "momento"
	var r: Dictionary = run[me]
	var lider := ord[0]
	var g := _D[lider] - float(r["d"])
	var ri := _V[lider] / maxf(0.1, _justo(run[lider]))
	if kind == "maratona" and absf(alvo_d - 29948.0) < 5.0:
		var folga := float(r["G"]) - pow(float(r["v"]) / Vr, 4.0) * (L - float(r["d"])) / (L * float(C["Lg"]))
		_manchete("KM 30: %s" % ("SOBRA COMBUSTÍVEL PARA ATACAR" if folga > 0.04 else "AGORA A CONTA DO GLICOGÊNIO CHEGA"), 5.0)
	elif lider == me:
		_manchete("VOCÊ PUXA O PELOTÃO", 4.0)
	elif g > 18.0:
		_manchete("PELOTÃO PARTIDO: A PONTA ESTÁ A %d m" % roundi(g), 4.0)
	elif ri < 0.965:
		_manchete("RITMO CAIU: NINGUÉM QUER PUXAR", 4.0)
	else:
		_manchete("%s PUXA FORTE" % str(people[lider]["sobrenome"]).to_upper(), 4.0)


func _marcos() -> void:
	var r: Dictionary = run[me]
	var q := _volta_m()
	var falta := L - float(r["d"])
	var nv := int(floorf((float(r["d"]) - fposmod(L, q)) / q)) + 1 if float(r["d"]) >= fposmod(L, q) else 0
	if fposmod(L, q) < 1.0:
		nv = int(floorf(float(r["d"]) / q))
	if nv > volta and float(r["done"]) < 0.0:
		volta = nv
		if OS.has_environment("DBG"):
			print("  %d: %dº a %.0f m  esforço %.3f justo %.3f cmd %.3f  W %.2f G %.3f L %.2f  roda %d  x%d" % [volta, int(r["pos"]), _D[ord[0]] - float(r["d"]), float(r.get("ve", 0.0)) / float(r["cv"]), _justo(r) * float(r.get("cf", 1.0)) / float(r["cv"]), cmd, float(r["W"]), float(r["G"]), float(r["L"]), cola, roundi(W)])
		passagens.append(gun)
		if W <= 1.0 and not estrada and falta > 5.0:
			var ult := passagens[-1] - (passagens[-2] if passagens.size() > 1 else 0.0)
			if passagens.size() > 1 or fposmod(L, q) < 1.0:
				hud.pop("VOLTA EM %s" % Sport.fmt_time(ult, 1), Hud.WHITE)
	if not sino and L - _D[ord[0]] <= q and not estrada and L > q + 1.0:
		sino = true
		Sfx.play("sino")
		hud.say("ÚLTIMA VOLTA", "", Hud.GOLD, 1.6)
		cheer(0.55)
		note("sino")
	var vl := int(ceilf(_D[ord[0]] / q)) if estrada else int(ceilf((_D[ord[0]] - fposmod(L, q)) / q + 0.0001))
	if vl > _lider_v:
		_lider_v = vl
		lideres.append(gun)
	decisivo = smoothstep(0.75, 1.0, float(r["d"]) / L)
	var kd := {"800": 110.0, "1500": 150.0}.get(kind, 0.0) as float
	if kd > 0.0 and kind == "800" and not _presses.has("corda") and float(r["d"]) > CURVA + 1.0 and not has_meta("corda"):
		set_meta("corda", true)
		hud.pop("CORDA LIVRE", Hud.TEAL)
	if not clock.is_empty() and Sport.draw_anim:
		var first := INF
		for o: Dictionary in run:
			if float(o["done"]) > 0.0:
				first = minf(first, float(o["done"]))
		var d := {"t": Sport.fmt_time(maxf(minf(gun, first), 0.0), 2 if first < 1.0e8 else 1), "parado": first < 1.0e8, "titulo": str(ev["prova"]).to_upper(), "sub": ""}
		for c in clock:
			c.muda(d)


func _torcida() -> void:
	var u := clampf(_D[ord[0]] / L, 0.0, 1.0)
	hype_base = 0.25 + 0.6 * smoothstep(0.72, 1.0, u)
	var pl := int(run[me]["pos"])
	if pl < last_place and u > 0.75 and pl <= 3 and W <= 1.0:
		cheer(0.5)
	last_place = pl


## Juiz ergue a placa para quem acabou de passar.
func _arbitros(dt: float) -> void:
	if not Sport.draw_anim or juizes.is_empty():
		return
	var pior: Array = []
	var preso_ate := -1.0
	for r: Dictionary in run:
		var c := (r["verm"] as Dictionary).size()
		if c > 0:
			pior.append([c, int(r["i"])])
		if float(r["pena"]) > gun:
			preso_ate = maxf(preso_ate, float(r["pena"])) if int(r["i"]) != me else float(r["pena"])
	pior.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for k in 5:
		var t := ""
		if k < pior.size():
			t = "%s   %s" % [str(people[pior[k][1]]["pais"]), "  ".join(PackedStringArray(range(int(pior[k][0])).map(func(_x: int) -> String: return "X")))]
		Props.board_text(quadro, "l%d" % k, t, Vector2(0, 0.17 - k * 0.145), 0.12, Hud.CORAL if k < pior.size() and int(pior[k][0]) >= 3 else Color.WHITE)
	Props.board_text(zona, "t", Sport.fmt_time(maxf(0.0, preso_ate - gun), 0) if preso_ate > gun else "2:00", Vector2.ZERO, 0.6, Hud.GOLD)
	for j: Dictionary in juizes:
		if j.has("a"):
			Cena.juiz(j, dt)


func _cruzou(r: Dictionary) -> void:
	var pos := 0
	for o: Dictionary in run:
		if float(o["done"]) > 0.0:
			pos += 1
	r["place"] = pos
	note("chega %d" % pos)
	if pos == 1:
		cheer(1.0)
	if int(r["i"]) == me:
		hud.say("%dº LUGAR" % pos, Sport.fmt_time(r["done"], 0 if estrada else 2), Hud.GOLD if pos <= 3 else Hud.WHITE, 2.8)


# ------------------------------------------------------------------ desenho

func _desenha(i: int, dt: float) -> void:
	var r: Dictionary = run[i]
	var no: Node3D = r["n"]
	var q := _xf(float(r["d"]) + off, float(r["x"]))
	no.transform = q
	if not Sport.draw_anim:
		return
	var a := ath[i]
	var v := float(r["v"])
	a.cansaco = maxf(a.cansaco, float(r["L"]))
	if float(r["done"]) > 0.0 and not a.reacting() and v < 4.5:
		a.celebrate(int(r.get("place", 9)), people.size(), 0.95)
	_passo(r, a, v, dt)


func _passo(r: Dictionary, a: Athlete, v: float, dt: float) -> void:
	if obs and _no_ar(r, a, float(r["d"]) + off):
		return
	_copo(r, a, dt)
	if kind == "marcha" and float(r["done"]) < 0.0 and v > 1.6:
		r["ph"] = float(r["ph"]) + v * dt / Cena.passo_marcha(v, a.hip_h)
		a.set_rig(Cena.marchador(float(r["ph"]), v, a.hip_h, float(r["ct"]), float(r["jo"])), 0.2)
		return
	a.run_at(v)
	# corpo entra na curva; no ataque o tronco vai à frente
	var tomba := clampf(_k(float(r["d"])) * v * v / 9.8, 0.0, 0.25)
	a.hip_turn = Quaternion(Vector3.FORWARD, -tomba)
	var inc := 5.0 if str(r["modo"]) == "ataca" else 1.5
	inc -= 4.0 * smoothstep(0.7, 1.0, float(r["L"]))
	var era: Vector3 = a.layers.get(1, Vector3.ZERO)
	a.layers[1] = era.lerp(Vector3(inc, 0, 0), 1.0 - exp(-dt * 4.0))


## Copo na mão depois do posto: leva à boca e larga.
func _copo(r: Dictionary, a: Athlete, dt: float) -> void:
	if not estrada:
		return
	var tt := float(r["copo"])
	if tt <= 0.0:
		if r.has("no_copo"):
			(r["no_copo"] as Node3D).visible = false
			a.ik.erase("mao_d")
		return
	r["copo"] = tt - dt
	if not r.has("no_copo"):
		var g := Cena.garrafa()
		a.hold(1, g)
		a.held[1] = false
		r["no_copo"] = g
	(r["no_copo"] as Node3D).visible = true
	var w := smoothstep(0.0, 0.35, tt) * smoothstep(2.6, 2.2, tt)
	var k := a.hip_h / 0.95
	a.ik["mao_d"] = {"pos": Vector3(-0.10, 1.50, 0.24) * k, "w": w * smoothstep(0.2, 0.6, tt), "polo": Vector3(-1, -0.5, 0.1), "dedos": Vector3(0.5, 0.7, 0.4), "palma": Vector3(0.6, 0.1, -0.6)}


## Barreira e fosso, pela posição desenhada: a pose depende só de onde o corpo está em relação à travessa.
func _no_ar(r: Dictionary, a: Athlete, d: float) -> bool:
	if d < D0 - 2.0 or d > L:
		return false
	var s := d - D0 if d < D0 else fposmod(d - D0, LO)
	var hb := 0.762 if fem else 0.914
	for j in BO.size():
		var z := s - BO[j]
		if z < -TK or z > 4.6:
			continue
		if j == FOSSO:
			if z > 2.9 and float(r.get("zf", 9.0)) <= 2.9 and not agua.is_empty():
				var p := agua[_agua_n % agua.size()]
				_agua_n += 1
				var q := _xf(d, float(r["x"]))
				Fx.at(p, q * Vector3(0, 0.05, 0.1), (q.basis.z * 0.7 + Vector3.UP).normalized())
				Sfx.em("agua", q.origin, 0.7)
				gesto_em(int(r["i"]), "pouso", 0.7)
			r["zf"] = z
			if not bool(r.get("voo", false)):
				if z < 4.3:
					a.set_rig(Cena.pe_na_barreira(z, a.hip_h, hb), 0.12)
					return true
				return false
		var fim := LD if j != FOSSO else 3.0
		if z < fim:
			a.set_rig(Cena.barreirista(z, TK, fim, a.hip_h, hb, int(r["i"]) % 3 == 0, 0.35 if j != FOSSO else 0.0), 0.07)
			a.hip_turn = Quaternion.IDENTITY
			a.layers[1] = Vector3.ZERO
			return true
	return false


func _intro_cam(u: float) -> void:
	if run.is_empty():
		return
	var c := _xf(float(run[me]["d"]), 2.6)
	cam.to(c * Vector3(lerpf(4.8, 2.2, u), lerpf(2.6, 1.6, u), lerpf(9.5, 6.5, u)), c * Vector3(0, 0.95, 0), 44, 3.0)


func _cams(dt: float) -> void:
	var r: Dictionary = run[me]
	var c := _xf(float(r["d"]) + off, float(r["x"]))
	if state == "prontos":
		cam.to(c * Vector3(2.6, 1.7, 5.4), c * Vector3(0, 0.9, 0), 44, 2.5)
		return
	if float(r["done"]) > 0.0 or bool(r["out"]):
		cam.to(c * Vector3(2.0, 1.7, 5.4), c * Vector3(0, 1.1, 0), 40, 2.0)
		return
	if corte_t > 0.0 and estrada:
		corte_t -= dt
		if corte_t <= 0.0:
			cam.cut(c * Vector3(-1.5, 2.9, -6.0), c * Vector3(0.2, 0.9, 5.0), 48)
			return
		cam.to(_da_rua(float(r["d"]) + off + 8.0, float(r["x"]), 1.9), c * Vector3(0.4, 1.0, 0), 40, 6.0)
		return
	var sp := float(r["sprint"])
	cam.to(c * Vector3(-1.5, 2.9, -6.0), c * Vector3(0.2, 0.9, 5.0), 48 + 6 * sp, 6.0)


# ------------------------------------------------------------------ classificação e placar

func _order(final := false) -> Array:
	var rows: Array = []
	var lead := -1e9
	for r: Dictionary in run:
		if not bool(r["out"]):
			lead = maxf(lead, float(r["d"]))
	for i in people.size():
		var r: Dictionary = run[i]
		if bool(r["out"]):
			rows.append({"p": people[i], "valor": 1.0e6 + 1.0e5 - float(r["d"]), "txt": "DQ"})
			continue
		if final and float(r["done"]) < 0.0:
			# quem ainda corre recebe o tempo que o ritmo de agora prevê
			var v := clampf(minf(float(r["v"]), _justo(r)), Vr * 0.6, Vr * 1.2)
			r["prev"] = gun + (L - float(r["d"])) / v
		var tm := float(r["done"]) if float(r["done"]) > 0.0 else float(r.get("prev", -1.0))
		var dn := tm > 0.0
		var g := lead - float(r["d"])
		var txt := ""
		if dn:
			txt = Sport.fmt_time(tm, 0 if estrada else 2)
		elif g > 0.6:
			txt = "+%s m" % Sport.num(g, 0) if not estrada else "+%s" % (Sport.fmt_time(g / Vr, 0) if g / Vr >= 60.0 else "%d s" % roundi(g / Vr))
		rows.append({"p": people[i], "valor": tm if dn else 1.0e5 - float(r["d"]), "txt": txt})
	return Sport.rank(rows, true)


func _titulo() -> String:
	return str(ev["prova"])


func _hud(h: Hud) -> void:
	if phase == "intro":
		return
	var r: Dictionary = run[me]
	var falta := maxf(0.0, L - float(r["d"]))
	h.clock(Sport.fmt_time(maxf(0.0, gun if float(r["done"]) < 0.0 else float(r["done"])), 0 if estrada else 1), _distancia(falta))
	if state == "prontos":
		return
	h.board(_titulo(), _order(), 48.0, 48.0, 10)
	if float(r["done"]) > 0.0 or bool(r["out"]):
		return
	_radar(h, Rect2(h.W - 208, 176, 160, 330))
	_painel(h, r)
	if kind == "marcha":
		_faltas(h, r)
	elif kind == "maratona":
		_agua_hud(h, r)
	if W > 1.0:
		var s := "TRANSMISSÃO ACELERADA  %d×" % roundi(W)
		h.slab(Rect2(h.W * 0.5 - 210, 40, 420, 44), Color(Hud.NAVY, 0.86), 14)
		h.text(Vector2(h.W * 0.5, 62), s, 23, Hud.GOLD, "destaque")
	elif manchete_t > 0.0:
		var ma := clampf(manchete_t * 2.0, 0.0, 1.0)
		var mw := h.text_w(manchete, 32, "destaque") + 56.0
		h.slab(Rect2(h.W * 0.5 - mw * 0.5, 50, mw, 48), Color(Hud.NAVY, 0.84 * ma), 14)
		h.text(Vector2(h.W * 0.5, 75), manchete, 32, Color(Hud.WHITE, ma), "destaque", 0)
	_avisos(h, r)
	h.hint(_dica(), h.H - 34, 22)


func _distancia(falta: float) -> String:
	if estrada:
		return "KM %s DE %s" % [Sport.num(maxf(0.0, L - falta) / 1000.0, 1), Sport.num(L / 1000.0, 1)]
	var n := int(ceilf(falta / _volta_m() - 0.0001))
	if n <= 1:
		return "ÚLTIMA VOLTA  ·  %s m" % _milhar(int(ceilf(falta)))
	return "FALTAM %d VOLTAS  ·  %s m" % [n, _milhar(int(ceilf(falta)))]


static func _milhar(n: int) -> String:
	return str(n) if n < 1000 else "%d.%03d" % [n / 1000, n % 1000]


func _dica() -> String:
	if kind == "marcha":
		return "{up}{down} esforço  ·  {left}{right} linha  ·  {b} " + ("sair da roda" if cola >= 0 else "abrigar-se") + "  ·  segure {l} para firmar a técnica  ·  {a} atacar" + ("" if final_ok else "  ·  {y} " + ("tempo real" if W > 1.0 else "acelerar"))
	var s := "{up}{down} esforço  ·  {left}{right} linha  ·  {b} " + ("sair da roda" if cola >= 0 else "abrigar-se") + "  ·  segure {a} para atacar"
	if C.has("W") and not final_ok:
		s += "  ·  {y} " + ("tempo real" if W > 1.0 else "acelerar")
	return s


func _avisos(h: Hud, r: Dictionary) -> void:
	var y := h.H - 236.0
	if W > 1.0:
		return
	if _pode_responder():
		var u := clampf((gun - float(ataque["t"])) / 1.6, 0.0, 1.3)
		h.ring(u, u < 1.0, "x", "RESPONDA A " + str(people[int(ataque["i"])]["sobrenome"]).to_upper(), Vector2(h.W * 0.5, h.H - 330))
		return
	if obs and float(r["d"]) > D0 - 9.0:
		var b := _proxima(float(r["d"]))
		var g := float(b[0])
		if g < 13.0 and arma == "" and gun - feita_t > 0.7:          # dado o toque, sai do caminho do resultado
			_faixa(h, g, int(b[1]))
			return
	if estrada:
		for q in postos:
			var g := q - float(r["d"])
			if g > 0.0 and g < 26.0:
				var c := Vector2(h.W * 0.5, h.H - 330)
				if arma == "agua":
					h.text(c, "ESTIQUE O BRAÇO", 27, Hud.TEAL, "destaque", 0, 6)
				elif float(r["x"]) < _hi() - 1.5:
					var hw := h.hint_w("{right} vá para a mesa de água", 27)
					h.slab(Rect2(c.x - hw * 0.5 - 22, c.y - 26, hw + 44, 52), Color(Hud.NAVY, 0.84), 14)
					h.hint_at(c - Vector2(hw * 0.5, 0), "{right} vá para a mesa de água", 27, Hud.GOLD)
				else:
					h.ring(1.0 - (g - 1.6) / 9.0, absf(g - 1.6) < 1.4 * ease_k(), "x", "GARRAFA", c)
				return
	var s := ""
	var cor := Hud.TEAL
	if C.has("Lg") and _parede(r) > 0.25:
		s = "A PAREDE: O GLICOGÊNIO ACABOU"
		cor = Hud.CORAL
	elif float(r["pena"]) > gun:
		s = "ZONA DE PUNIÇÃO  %s" % Sport.fmt_time(float(r["pena"]) - gun, 0)
		cor = Hud.CORAL
	elif bool(r["apagou"]):
		s = "SEM RESERVA: AS PERNAS NÃO RESPONDEM"
		cor = Hud.CORAL
	elif preso > 0.6:
		s = "PRESO NO CAIXOTE"
		cor = Hud.CORAL
	elif float(r["abrigo"]) > 0.3:
		s = "VÁCUO  −%s%%" % Sport.num(100.0 * AR * VACUO * float(r["abrigo"]), 1)
		if cola >= 0:
			var pf := str(run[cola]["perfil"])
			s += "   ·   NA RODA DE %s (%s)" % [str(people[cola]["sobrenome"]).to_upper(), str(PERFIL[pf][1 if fem else 0]).to_lower()]
	elif _k(float(r["d"])) > 0.0 and float(r["x"]) > 1.2:
		s = "POR FORA NA CURVA: +%s m POR VOLTA" % Sport.num(TAU * float(r["x"]), 0)
		cor = Hud.GOLD
	if s != "":
		var lw := h.text_w(s, 24, "destaque") + 40.0
		h.slab(Rect2(h.W * 0.5 - lw * 0.5, y - 20, lw, 38), Color(Hud.NAVY, 0.82), 12)
		h.text(Vector2(h.W * 0.5, y), s, 24, cor, "destaque", 0)


## Reserva, esforço com as zonas e lactato. O traço dourado é o ritmo que ainda cabe até a chegada.
func _painel(h: Hud, r: Dictionary) -> void:
	var y := h.H - 142.0
	var x := h.W * 0.5 - 430.0
	h.slab(Rect2(x - 26, y - 40, 912, 92), Color(Hud.NAVY, 0.84), 18)
	var w := float(r["W"])
	h.bar(Rect2(x, y + 10, 210, 20), w, Hud.TEAL if w > 0.3 else Hud.CORAL, Vector2(-1, -1), Vector2(-1, -1), "Reserva")
	_zonas(h, Rect2(x + 246, y + 10, 370, 20), r)
	var l := float(r["L"])
	if C.has("Lg"):
		var g := float(r["G"])
		h.bar(Rect2(x + 652, y + 10, 210, 20), g, Hud.GOLD if g > 0.18 else Hud.CORAL, Vector2(-1, -1), Vector2(-1, -1), "Glicogênio")
	else:
		h.bar(Rect2(x + 652, y + 10, 210, 20), l, Hud.GOLD if l < 0.7 else Hud.CORAL, Vector2(-1, -1), Vector2(-1, -1), "Lactato")


## Chegada à barreira: anel do impulso e ponteiro da passada (curta à esquerda, longa à direita).
func _faixa(h: Hud, g: float, j: int) -> void:
	var c := Vector2(h.W * 0.5, h.H - 330)
	var fosso := j == FOSSO
	h.ring(1.0 - (g - TK) / 9.0, absf(g - TK) < 0.42 * ease_k(), "x", "PÉ NA BARREIRA" if fosso else "SALTE", c)
	if fosso:
		h.slab(Rect2(c.x + 126, c.y - 24, h.hint_w("{y} por cima: rápido e arriscado", 23) + 44, 48), Color(Hud.NAVY, 0.80), 12)
		h.hint_at(Vector2(c.x + 148, c.y), "{y} por cima: rápido e arriscado", 23)
	var q := Rect2(c.x - 130, c.y + 66, 260, 12)
	h.rect(q.grow(4), Color(Hud.NAVY, 0.85), 5)
	h.draw_rect(Rect2(q.get_center().x - 26, q.position.y, 52, q.size.y), Hud.TEAL)
	var x := q.get_center().x + desc * q.size.x
	h.draw_rect(Rect2(x - 4, q.position.y - 7, 8, q.size.y + 14), Hud.WHITE)
	var s := "PASSADA CERTA" if absf(desc) < 0.1 else ("{up} ALONGUE" if desc < 0.0 else "{down} ENCURTE")
	if absf(desc) < 0.1:
		h.text(Vector2(c.x, q.end.y + 22), s, 20, Hud.TEAL, "texto_forte", 0, 5)
	else:
		h.hint_at(Vector2(c.x - h.hint_w(s, 22) * 0.5, q.end.y + 22), s, 22, Hud.GOLD)


## Maratona: quanto o calor já encarece o passo e as garrafas de cada posto.
func _agua_hud(h: Hud, r: Dictionary) -> void:
	var q := Rect2(48, h.H - 250, 290, 104)
	h.slab(q, Color(Hud.NAVY, 0.84), 16)
	var c := _calor(r, clampf(float(r["d"]) / L, 0.0, 1.0))
	h.text(Vector2(q.position.x + 18, q.position.y + 28), "Calor  %s °C" % Sport.num(float(Clima.hoje["temp"]), 0), 20, Hud.WHITE, "texto_forte", -1)
	h.text(Vector2(q.end.x - 18, q.position.y + 28), "+%s%%" % Sport.num(100.0 * c, 1), 21, Hud.TEAL if c < 0.012 else (Hud.GOLD if c < 0.030 else Hud.CORAL), "numero", 1)
	h.text(Vector2(q.position.x + 18, q.position.y + 70), "Água", 20, Hud.WHITE, "texto_forte", -1)
	for k in postos.size():
		var p := Vector2(q.position.x + 84 + k * 25, q.position.y + 70)
		if k < garrafas.size():
			h.draw_circle(p, 8.0, Hud.TEAL if garrafas[k] else Hud.CORAL, true, -1, true)
		else:
			h.draw_arc(p, 7.5, 0, TAU, 20, Color(1, 1, 1, 0.45), 2, true)


## Técnica da marcha: contato e joelho, com os cartões recebidos.
func _faltas(h: Hud, r: Dictionary) -> void:
	var q := Rect2(48, h.H - 250, 262, 118)
	h.slab(q, Color(Hud.NAVY, 0.84), 16)
	var y := q.position.y + 40
	for e: Array in [["Contato  ~", float(r["ct"])], ["Joelho  >", float(r["jo"])]]:
		var v := float(e[1])
		h.bar(Rect2(q.position.x + 124, y - 7, 118, 14), v, Hud.TEAL if v < 0.46 else (Hud.GOLD if v < 0.62 else Hud.CORAL))
		h.text(Vector2(q.position.x + 18, y), str(e[0]), 20, Hud.WHITE, "texto_forte", -1)
		y += 30
	var x := q.position.x + 22
	for k in (r["amar"] as Dictionary).size():
		if k < 7:
			h.draw_circle(Vector2(x + k * 17, y + 6), 6.5, Hud.GOLD, true, -1, true)
	for k in 4:
		h.draw_rect(Rect2(q.end.x - 98 + k * 20, y - 3, 14, 18), Hud.CORAL if k < (r["verm"] as Dictionary).size() else Color(1, 1, 1, 0.16))


func _zonas(h: Hud, q: Rect2, r: Dictionary) -> void:
	var a := 0.84
	var b := 1.44
	var cor := [Hud.TEAL, Color("#6fcf6a"), Hud.GOLD, Color("#ff9a3d"), Hud.CORAL]
	var ve := clampf(float(r.get("ve", 0.0)) / float(r["cv"]), a, b)
	h.rect(q.grow(5), Color(Hud.NAVY, 0.88), 5)
	var nome := ""
	for z in ZONAS.size():
		var x0 := clampf((float(ZONAS[z][0]) - a) / (b - a), 0.0, 1.0)
		var x1 := 1.0 if z == ZONAS.size() - 1 else clampf((float(ZONAS[z + 1][0]) - a) / (b - a), 0.0, 1.0)
		var on := ve >= float(ZONAS[z][0]) and (z == ZONAS.size() - 1 or ve < float(ZONAS[z + 1][0]))
		if on:
			nome = str(ZONAS[z][1])
		h.draw_rect(Rect2(q.position.x + q.size.x * x0, q.position.y, q.size.x * (x1 - x0) - 2, q.size.y), Color(cor[z], 0.95 if on else 0.34))
	h.text(Vector2(q.position.x, q.position.y - 20), "Esforço: " + nome.to_lower(), 21, Hud.WHITE, "texto_forte", -1, 5)
	h.text(Vector2(q.end.x, q.position.y - 20), ("teto" if cola >= 0 else "pedido"), 19, Hud.DIM.lightened(0.3), "texto_forte", 1, 5)
	# pedido (seta), ritmo que cabe (traço dourado) e esforço de agora (branco)
	var px := func(v: float) -> float: return q.position.x + q.size.x * clampf((v - a) / (b - a), 0.0, 1.0)
	var justo: float = px.call(_justo(r) * float(r.get("cf", 1.0)) / float(r["cv"]))
	h.draw_rect(Rect2(justo - 2, q.position.y - 7, 4, q.size.y + 14), Hud.GOLD)
	var pc: float = px.call(cmd)
	h.draw_colored_polygon(PackedVector2Array([Vector2(pc, q.end.y + 2), Vector2(pc - 8, q.end.y + 15), Vector2(pc + 8, q.end.y + 15)]), Hud.WHITE)
	var vx: float = px.call(ve)
	h.draw_rect(Rect2(vx - 3, q.position.y - 5, 6, q.size.y + 10), Hud.WHITE)


## O pelotão visto de cima: frente para o alto, guia à esquerda.
func _radar(h: Hud, q: Rect2) -> void:
	h.slab(q.grow(8), Color(Hud.NAVY, 0.80), 14)
	var lo := _lo() - 0.4
	var hi := maxf(_hi(), 4.0) + 0.4 if estrada else 5.4
	var larg := hi - lo
	var alt := 22.0
	var d0 := float(run[me]["d"])
	for z in range(0, 6):
		var x := q.position.x + q.size.x * clampf((z * Venues.LANE - 0.3 - lo) / larg, 0.0, 1.0)
		if not estrada and x < q.end.x - 2:
			h.draw_line(Vector2(x, q.position.y), Vector2(x, q.end.y), Color(1, 1, 1, 0.13 if z > 0 else 0.6), 1.5 if z > 0 else 3.0)
	for k in range(ord.size() - 1, -1, -1):
		var o: Dictionary = run[ord[k]]
		if bool(o["out"]):
			continue
		var g := float(o["d"]) - d0
		var y := q.position.y + q.size.y * (0.62 - g / alt)
		if y < q.position.y + 4 or y > q.end.y - 4:
			continue
		var i := ord[k]
		var p := Vector2(q.position.x + q.size.x * clampf((float(o["x"]) - lo) / larg, 0.03, 0.97), y)
		var cor := Hud.GOLD if i == me else (Hud.CORAL if str(o["modo"]) == "ataca" else Color("#c9d3ea"))
		h.draw_circle(p, 9.5, cor, true, -1, true)
		if i == cola:
			h.draw_arc(p, 14, 0, TAU, 24, Hud.TEAL, 3, true)
		h.text(p + Vector2(0, 1), str(k + 1), 14, Hud.NAVY, "numero")
	var frente := 0
	for o: Dictionary in run:
		if float(o["d"]) - d0 > alt * 0.62:
			frente += 1
	if frente > 0:
		h.text(Vector2(q.get_center().x, q.position.y + 12), "▲ %d" % frente, 17, Hud.WHITE, "texto_forte", 0, 4)


# ------------------------------------------------------------------ robô

func _bot(_dt: float) -> void:
	Ctl.bot_btn = {}
	Ctl.bot_dir = Vector2.ZERO
	if state != "prova" or float(run[me]["done"]) > 0.0 or bool(run[me]["out"]):
		return
	var r: Dictionary = run[me]
	var dl := L - float(r["d"])
	var k := int(r["pos"]) - 1
	var cf := float(r.get("cf", 1.0))
	var Ij := _justo(r) * cf / float(r["cv"])
	if obs and W <= 1.0 and float(r["d"]) > D0 - 14.0:
		var b := _proxima(float(r["d"]))
		if float(b[0]) < 14.0:
			Ctl.bot_dir.y = clampf(-desc * 9.0, -1.0, 1.0) if absf(desc) > 0.06 else 0.0
			Ctl.bot_btn["x"] = float(b[0]) - TK < 0.34 + 0.20 * sin(gun * 7.0)
			return
	if estrada:
		if kind == "marcha":
			Ctl.bot_btn["l"] = maxf(float(r["ct"]), float(r["jo"])) > 0.56
		for q in postos:
			var g := q - float(r["d"])
			if g > 0.0 and g < 30.0 and W <= 1.0:
				Ctl.bot_dir.x = 1.0 if float(r["x"]) < _hi() - 1.0 else 0.0
				Ctl.bot_btn["x"] = g < 2.4 and int(gun * 20.0) % 2 == 0
				return
	# último ataque: quando a reserva paga o caminho até a linha
	var foge := dl < _alcance(r) * 1.05 and dl < 420.0 or dl < 140.0
	if foge:
		Ctl.bot_btn["a"] = dl < _alcance(r) * 0.74 and float(r["W"]) > 0.02
		if cola >= 0 and not Ctl.bot_btn["a"]:
			Ctl.bot_btn["b"] = int(gun * 4.0) % 2 == 0
	if not foge and _pode_responder() and gun - float(ataque["t"]) > 0.7 and float(r["W"]) > 0.3:
		Ctl.bot_btn["x"] = int(gun * 6.0) % 2 == 0
	if not foge and cola < 0 and gun > 8.0 and float(r["ah"]) > 0.5 and dl > 120.0 and int(gun * 2.0) % 3 == 0:
		var j := _escolhe_roda()
		if j >= 0 and float(run[j]["d"]) - float(r["d"]) < 9.0 and float(run[j]["v"]) < _justo(r) * 1.07 and (L < 2500.0 or float(run[j]["vm"]) > _justo(r) * 0.972):
			Ctl.bot_btn["b"] = true
	# a roda ficou lenta e o pelotão vai embora: larga dela e segue no próprio ritmo
	elif not foge and cola >= 0 and L > 2500.0 and float(run[cola]["vm"]) < _justo(r) * 0.962 and _D[ord[0]] - float(r["d"]) > 7.0 and int(gun * 2.0) % 3 == 0:
		Ctl.bot_btn["b"] = true
	if kind == "marcha":
		Ij = minf(Ij, _limite(r) * (0.985 if dl > 700.0 else 1.004) * cf / float(r["cv"]))
	var quero := Ij * (1.0 + _margem(r) if cola >= 0 and not foge else 0.997)
	Ctl.bot_dir.y = clampf((quero - cmd) * 12.0, -1.0, 1.0)
	if foge or cola < 0:
		var lx := _linha(me, k, float(r["v"]) + (0.4 if foge else 0.0))
		if int(r["raia"]) >= 0 and float(r["d"]) < CURVA + 6.0:
			lx = float(r["x"])
		Ctl.bot_dir.x = clampf((lx - float(r["x"])) * 1.6, -1.0, 1.0)
		if absf(Ctl.bot_dir.x) < 0.3:
			Ctl.bot_dir.x = 0.0
