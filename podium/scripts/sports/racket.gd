extends Duel
## Tênis, tênis de mesa, badminton e squash.
## A trajetória da bola é calculada inteira na batida, com a física de cada esporte (efeito e quique no tênis e na
## mesa, arrasto da peteca, paredes no squash). Quem recebe corre até o ponto de encontro e acerta o tempo do golpe
## (o anel fecha na hora certa). O que cada esporte tem de próprio: saque com risco, efeito, subida à rede, altura
## da peteca, paredes, let e stroke, fôlego, games e sets, desafio eletrônico e pedido de tempo.
## DBG=1 imprime o resumo de cada partida; RASTRO2=1, cada golpe; DUR=0|1|2 testa os formatos curto, normal e longo.

const D := {
	# meia largura, meio comprimento, rede, alcance, corrida, palma até o centro da raquete, câmera lenta, altura boa de batida,
	# raio da bola, som, peso do efeito na queda, posições de espera (à frente, normal, atrás), gasto de fôlego
	"tenis": {"hw": 4.115, "hl": 11.885, "net": 0.95, "reach": 0.95, "run": 5.2, "L": Golpe.L, "slow": 0.86, "hy": 1.0, "bola": 0.034, "som": "raquete", "ks": 5.0, "base": [3.2, 12.6, 14.3], "drain": 1.0},
	"mesa": {"hw": 0.7625, "hl": 1.37, "net": 0.1525, "reach": 0.8, "run": 2.4, "L": 0.13, "slow": 0.60, "hy": 1.02, "bola": 0.02, "som": "mesa", "ks": 9.0, "base": [1.75, 2.1, 2.9], "drain": 1.7},
	"badminton": {"hw": 2.59, "hl": 6.7, "net": 1.55, "reach": 1.3, "run": 6.0, "L": 0.52, "slow": 0.90, "hy": 1.75, "bola": 0.03, "som": "peteca", "ks": 0.0, "base": [2.5, 3.5, 4.7], "drain": 1.25},
	"squash": {"hw": 3.2, "hl": 9.75, "net": 0.48, "reach": 1.0, "run": 4.0, "L": 0.5, "slow": 0.92, "hy": 0.9, "bola": 0.03, "som": "raquete", "ks": 0.0, "base": [-5.6, -4.1, -2.6], "drain": 1.35},
}
## Formato por duração (curta, normal, longa). Tênis: games por set e sets para vencer. Os outros: pontos por game e games para vencer.
const FMT := {
	"tenis": {"n": [0, 2, 3], "win": [1, 1, 2]},      # 0 = a partida é um super tie-break até 7
	"mesa": {"n": [7, 5, 11], "win": [1, 2, 2]},
	"badminton": {"n": [5, 9, 11], "win": [1, 1, 2]},
	"squash": {"n": [5, 7, 7], "win": [1, 1, 2]},
}
## Golpes. v = velocidade (m/s) ou T = tempo até o quique; deep = profundidade (fração da meia quadra ou metros no saque);
## spin (+ topspin, - cortada); nm = folga sobre a rede e sn o quanto ela varia; sx, sz = erro em metros no pior golpe;
## e, h = quique (altura e avanço que sobram); cost = fôlego.
const K := {
	"tenis": {
		"top": {"n": "TOPSPIN", "v": 25.0, "deep": 0.78, "spin": 1.0, "nm": 0.55, "sn": 0.36, "sx": 2.5, "sz": 3.9, "e": 0.82, "h": 0.84, "heat": 0.25, "cost": 2.5},
		"chapada": {"n": "CHAPADA", "v": 36.0, "deep": 0.82, "spin": 0.1, "nm": 0.20, "sn": 0.50, "sx": 3.6, "sz": 5.4, "e": 0.74, "h": 0.80, "heat": 0.75, "cost": 5.0},
		"slice": {"n": "SLICE", "v": 19.0, "deep": 0.74, "spin": -0.8, "nm": 0.30, "sn": 0.28, "sx": 1.8, "sz": 2.6, "e": 0.48, "h": 0.62, "cost": 1.5},
		"deixada": {"n": "DEIXADINHA", "v": 10.5, "deep": 0.17, "spin": -1.0, "nm": 0.32, "sn": 0.40, "sx": 1.3, "sz": 1.6, "e": 0.40, "h": 0.40, "heat": 0.3, "cost": 1.5},
		"lob": {"n": "LOB", "T": 1.95, "deep": 0.86, "spin": 0.5, "nm": 2.6, "sn": 0.0, "sx": 1.8, "sz": 2.6, "e": 0.70, "h": 0.72, "cost": 2.0},
		"voleio": {"n": "VOLEIO", "v": 26.0, "deep": 0.76, "spin": -0.3, "nm": 0.28, "sn": 0.30, "sx": 1.8, "sz": 2.4, "e": 0.58, "h": 0.70, "heat": 0.4, "cost": 2.0},
		"voleio_curto": {"n": "VOLEIO CURTO", "v": 9.0, "deep": 0.15, "spin": -1.0, "nm": 0.25, "sn": 0.36, "sx": 1.2, "sz": 1.3, "e": 0.36, "h": 0.36, "cost": 1.5},
		"smash": {"n": "SMASH", "v": 36.0, "deep": 0.62, "spin": 0.0, "nm": 0.45, "sn": 0.22, "sx": 2.2, "sz": 2.6, "e": 0.84, "h": 0.86, "heat": 0.85, "cost": 6.0},
		"s_seguro": {"n": "SAQUE SEGURO", "v": 21.0, "deep": 4.5, "spin": 0.5, "nm": 0.60, "sn": 0.22, "sx": 0.8, "sz": 0.8, "e": 0.76, "h": 0.78, "cost": 1.0},
		"s_chapado": {"n": "SAQUE CHAPADO", "v": 35.0, "deep": 5.7, "spin": 0.0, "nm": 0.10, "sn": 0.55, "sx": 1.5, "sz": 2.2, "e": 0.78, "h": 0.86, "heat": 0.95, "cost": 4.0},
		"s_slice": {"n": "SAQUE SLICE", "v": 28.0, "deep": 5.2, "spin": -0.2, "side": 1.0, "nm": 0.28, "sn": 0.40, "sx": 1.4, "sz": 1.5, "e": 0.55, "h": 0.80, "heat": 0.65, "cost": 2.5},
		"s_kick": {"n": "SAQUE KICK", "v": 24.0, "deep": 5.0, "spin": 1.0, "nm": 0.70, "sn": 0.30, "sx": 1.1, "sz": 1.0, "e": 0.96, "h": 0.80, "heat": 0.55, "cost": 2.5},
	},
	"mesa": {
		"drive": {"n": "DRIVE", "T": 0.46, "deep": 0.70, "spin": 0.3, "nm": 0.05, "sn": 0.09, "sx": 0.38, "sz": 0.50, "e": 0.80, "h": 0.82, "heat": 0.3, "cost": 1.0},
		"loop": {"n": "LOOP", "T": 0.38, "deep": 0.80, "spin": 1.0, "nm": 0.07, "sn": 0.11, "sx": 0.46, "sz": 0.56, "e": 0.84, "h": 0.96, "heat": 0.5, "cost": 2.5},
		"smash": {"n": "SMASH", "T": 0.25, "deep": 0.74, "spin": 0.0, "nm": 0.05, "sn": 0.09, "sx": 0.50, "sz": 0.60, "e": 0.80, "h": 0.86, "heat": 0.85, "cost": 3.0},
		"flick": {"n": "FLICK", "T": 0.34, "deep": 0.74, "spin": 0.5, "nm": 0.04, "sn": 0.13, "sx": 0.46, "sz": 0.60, "e": 0.80, "h": 0.86, "heat": 0.45, "cost": 1.5},
		"cortada": {"n": "CORTADA", "T": 0.60, "deep": 0.36, "spin": -1.0, "nm": 0.04, "sn": 0.06, "sx": 0.28, "sz": 0.34, "e": 0.70, "h": 0.50, "cost": 0.8},
		"lateral": {"n": "LATERAL", "T": 0.50, "deep": 0.68, "spin": 0.2, "side": 1.0, "nm": 0.05, "sn": 0.09, "sx": 0.40, "sz": 0.50, "e": 0.78, "h": 0.78, "heat": 0.3, "cost": 1.5},
		"s_rapido": {"n": "SAQUE RÁPIDO", "T": 0.34, "deep": 0.84, "spin": 0.2, "nm": 0.04, "sn": 0.10, "sx": 0.36, "sz": 0.50, "e": 0.80, "h": 0.86, "heat": 0.3, "cost": 0.5},
		"s_top": {"n": "SAQUE TOPSPIN", "T": 0.38, "deep": 0.80, "spin": 1.0, "nm": 0.05, "sn": 0.09, "sx": 0.34, "sz": 0.44, "e": 0.84, "h": 0.95, "heat": 0.35, "cost": 0.5},
		"s_corte": {"n": "SAQUE CORTADO", "T": 0.52, "deep": 0.34, "spin": -1.0, "nm": 0.04, "sn": 0.07, "sx": 0.28, "sz": 0.30, "e": 0.70, "h": 0.50, "cost": 0.5},
		"s_lado": {"n": "SAQUE LATERAL", "T": 0.46, "deep": 0.62, "spin": 0.1, "side": 1.0, "nm": 0.05, "sn": 0.08, "sx": 0.34, "sz": 0.40, "e": 0.78, "h": 0.78, "heat": 0.35, "cost": 0.5},
	},
	"badminton": {
		# el = ângulo de saída fixo (resolve a força); v = força fixa (resolve o ângulo)
		"clear": {"n": "CLEAR", "el": 33.0, "deep": 0.90, "nm": 0.8, "sn": 0.0, "sx": 1.0, "sz": 1.5, "cost": 3.0},
		"smash": {"n": "SMASH", "v": 62.0, "deep": 0.50, "nm": 0.12, "sn": 0.20, "sx": 1.2, "sz": 1.2, "heat": 0.85, "cost": 6.5},
		"drop": {"n": "DROP", "el": 2.0, "deep": 0.24, "nm": 0.10, "sn": 0.16, "sx": 0.8, "sz": 0.7, "heat": 0.3, "cost": 1.5},
		"lift": {"n": "LIFT", "el": 44.0, "deep": 0.88, "nm": 0.8, "sn": 0.0, "sx": 1.0, "sz": 1.5, "cost": 2.0},
		"drive": {"n": "DRIVE", "v": 30.0, "deep": 0.70, "nm": 0.10, "sn": 0.20, "sx": 1.1, "sz": 1.4, "heat": 0.3, "cost": 3.0},
		"net": {"n": "NET SHOT", "el": 12.0, "deep": 0.10, "nm": 0.05, "sn": 0.12, "sx": 0.6, "sz": 0.5, "heat": 0.3, "cost": 1.0},
		"s_curto": {"n": "SAQUE CURTO", "el": 30.0, "deep": 2.25, "nm": 0.06, "sn": 0.10, "sx": 0.5, "sz": 0.45, "cost": 0.5},
		"s_longo": {"n": "SAQUE LONGO", "el": 56.0, "deep": 6.15, "nm": 0.8, "sn": 0.0, "sx": 0.6, "sz": 0.9, "cost": 0.5},
	},
	"squash": {
		# wy = altura na parede da frente; lx, lz = onde quica (lx em fração do lado escolhido)
		"drive": {"n": "DRIVE", "wy": 1.25, "lx": 2.82, "lz": -1.2, "sn": 0.6, "sx": 0.9, "sz": 1.4, "heat": 0.3, "cost": 2.5},
		"kill": {"n": "KILL", "wy": 0.66, "lx": 2.6, "lz": -5.9, "sn": 0.45, "sx": 0.9, "sz": 1.0, "heat": 0.7, "cost": 5.0},
		"drop": {"n": "DROP", "wy": 0.66, "lx": 2.7, "lz": -8.4, "sn": 0.42, "sx": 0.7, "sz": 0.6, "heat": 0.3, "cost": 1.5},
		"lob": {"n": "LOB", "wy": 3.75, "lx": 2.6, "lz": -0.9, "sn": 1.1, "sx": 0.9, "sz": 0.9, "cost": 2.0},
		"boast": {"n": "BOAST", "wy": 1.0, "lx": 1.9, "lz": -7.7, "sn": 0.4, "sx": 0.8, "sz": 0.8, "heat": 0.3, "cost": 2.5},
		"s_lob": {"n": "SAQUE ALTO", "wy": 3.5, "lx": 2.5, "lz": -1.3, "sn": 0.9, "sx": 0.6, "sz": 0.8, "cost": 0.5},
		"s_forte": {"n": "SAQUE FORTE", "wy": 2.2, "lx": 2.6, "lz": -2.3, "sn": 0.8, "sx": 0.7, "sz": 1.0, "heat": 0.3, "cost": 1.0},
	},
}
const STYLES := {
	"sacador": "saca forte e cansa nos ralis longos",
	"agressivo": "ataca cedo e erra mais",
	"defensivo": "devolve tudo e quase não ataca",
	"completo": "sem estilo marcado",
}
## Pisos do tênis. e, h: altura e avanço do quique em relação à quadra dura; giro: quanto o efeito pega no chão; kick: desvio lateral;
## torto: sorteio do quique (tufo de grama); run, vai, freia: corrida, arrancada e freada; estica: alcance da última passada.
const PISOS := {
	"dura": {"n": "QUADRA DURA", "txt": "quique regular, jogo de tudo", "e": 1.0, "h": 1.0, "giro": 1.0, "kick": 1.0, "torto": 0.0, "run": 1.0, "vai": 17.0, "freia": 21.0, "estica": 1.28},
	"saibro": {"n": "SAIBRO", "txt": "bola lenta e alta, topspin pega mais e dá para deslizar", "e": 1.07, "h": 0.90, "giro": 1.6, "kick": 1.35, "torto": 0.010, "run": 0.98, "vai": 14.0, "freia": 9.5, "estica": 1.42},
	"grama": {"n": "GRAMA", "txt": "bola rápida e baixa, slice e saque valem mais", "e": 0.86, "h": 1.07, "giro": 0.75, "kick": 0.85, "torto": 0.026, "run": 0.98, "vai": 14.5, "freia": 15.0, "estica": 1.24},
}
const WEAK := {"esquerda": "backhand", "curta": "bola curta", "alta": "bola alta", "folego": "fôlego"}
const DT := 1.0 / 120.0
## Tempo que a máquina leva para ler a batida do outro, em segundos: quem lê pior e quem lê melhor.
const LE := {"tenis": [0.42, 0.13], "mesa": [0.34, 0.10], "badminton": [0.40, 0.12], "squash": [0.42, 0.14]}
const SAQUE_T := {"tenis": 1.15, "mesa": 0.80, "badminton": 0.80, "squash": 0.80}      # do começo do movimento de saque até a batida
const SOLTA := {"tenis": 0.86, "mesa": 0.62, "badminton": 0.10, "squash": 0.42}        # quanto antes da batida a mão larga a bola
const TARDE := 0.10                 # tênis: até quanto depois da hora ainda dá para bater
const BALL_R := {"tenis": 0.034, "mesa": 0.02, "badminton": 0.034}
const SPIN_COL := {"top": Color(1.0, 0.45, 0.35, 0.75), "corte": Color(0.45, 0.7, 1.0, 0.75), "lado": Color(1.0, 0.9, 0.3, 0.75), "": Color(1, 1, 0.8, 0.5)}
const FATE_TXT := {"rede": "NA REDE", "lata": "NA LATA", "fora": "FORA", "chao": "NÃO CHEGOU À PAREDE", "falta": "ABAIXO DA LINHA DE SERVIÇO"}

const Reader := preload("res://scripts/sports/rival.gd")
var reader := Reader.new()
var kind := "tenis"
var piso := "dura"                   # PISOS: só o tênis troca
var pis: Dictionary = PISOS["dura"]
var poeira: GPUParticles3D
var c: Dictionary
var ball: Node3D
var trail: Trail
var F: Array = []                  # 0 eu, 1 adversário; nas duplas, 2 é o meu parceiro e 3 o do adversário (lado = índice % 2)
var dup: RacketDoubles = null      # só nas duplas
var eu: MeshInstance3D             # duplas: anel no chão de quem o jogador controla
var rcv := 1                       # quem tem de bater a bola que vem
var srv_i := 0                     # quem saca e quem recebe este saque
var rcv_i := 1
var super_tb := false              # duplas do tênis no formato completo: o terceiro set é um desempate até 10
var tr := PackedVector3Array()     # amostras da bola
var bn: Array = []                 # índices dos quiques que valem para a regra
var snd: Array = []                # [amostra, som, volume, tom] de paredes e quiques extras
var snd_i := 0
var fate := ""                     # erro já decidido na batida: rede, lata, fora (parede), chao, falta
var fate_k := 0
var tb := 0.0                      # tempo desde a batida
var hitter := 0                    # quem bateu por último
var _breath := [-10.0, -10.0, -10.0, -10.0]
var ih := -1                       # amostra em que o recebedor bate
var st := "espera"                 # saque, rali, ponto, falta, revisao, pausa, fim
var st_t := 0.0
var server := 0
var rally := 0
var serve_u := -1.0
var srv_n := 1                     # primeiro ou segundo saque (tênis)
var srv_box := 1.0                 # lado (sinal de x) da área de saque que vale
var pts2 := [0, 0]                 # pontos do game
var games := [0, 0]                # games do set (tênis) ou games ganhos
var sets := [0, 0]
var hist: Array = []               # parciais fechadas
var tiebreak := false
var regulation := false
var deuce_n := 0
var game_first := 0                # quem sacou primeiro neste game
var fmt_n := 3
var fmt_win := 1
var press_t := -9.0
var press_k := ""
var press_d := Vector2.ZERO
var ring_u := -1.0
var nb := 0
var TY := 0.0                      # altura da superfície do quique
var missed := false
var max_rally := 0
var spot: MeshInstance3D
var mark: MeshInstance3D           # marca da bola no chão (ou onde a peteca vai cair)
var dead_ball: Node3D
var spin_now := Vector2.ZERO       # efeito da bola em voo: x topspin (+) ou cortada (-), y lateral
var spin_hist: Array = []          # últimos efeitos que o jogador mandou (a IA lê pior quem varia)
var shot_map: Array[Vector2] = []   # lado e profundidade das devoluções válidas do jogador
var shot_types: Array[String] = []
var guard_zone := Vector2.ZERO      # deslocamento da base do rival, em metros
var read_hint := ""
var last_name := ["", "", "", ""]          # último golpe de cada um
var last_t := [-9.0, -9.0, -9.0, -9.0]
var last_v := [0.0, 0.0, 0.0, 0.0]             # tênis: velocidade do último golpe de cada um (km/h)
var nota: Array = []                 # tênis: como foi o tempo da última batida do jogador [texto, cor]
var atraso := 0.0                    # tênis: erro de tempo do jogador (negativo é cedo)
var chal := {}                     # chamada de bola fora que pode ser desafiada
var chal_left := [2, 2]
var review := {}
var blocked := [0.0, 0.0]          # squash: tempo com o caminho fechado pelo outro
var let_ask := -1
var timeout_left := [1, 1]
var streak := [0, 0]
var style := "completo"
var _scout_until := -1.0
var weak := "esquerda"
var kids: Array = []
var kid_p: Array = []
var venue := {}
var faces: Array = []
var stat := {}
var speed_kmh := 0.0
var bot_r := -1
var bot_e := 0.0
var bot_k := "a"
var bot_d := Vector2.ZERO
var bot_su := 1.0
var _cord := false                  # tocou a fita e passou para o outro lado
var _net_at := -1                   # amostra do impacto na trajetória
var _net_hit := Vector3.ZERO
var _net_v := Vector3.ZERO
var _board_key := ""
var serve_t0 := 0.45
var saque_ped: Array = []            # tênis: botão, direção, qualidade e hora do saque já pedido
var desvio := Vector3.ZERO           # tênis: diferença entre a bola desenhada e a batida, que some em um décimo de segundo
var solta_p := Vector3.ZERO          # de onde a mão largou a bola no saque
var solta_t := -9.0                  # tênis: quando o botão do golpe foi solto
var carga := 0.0                     # tênis: 0 a 1, quanto o jogador armou o golpe segurando o botão
var bot_want := 0


func _setup() -> void:
	kind = str(ev["p"]["tipo"])
	c = (D[kind] as Dictionary).duplicate()
	if ev["p"].has("dupla"):
		dup = RacketDoubles.new(self)
		c["hw"] = {"tenis": 5.485, "mesa": 0.7625, "badminton": 3.05}[kind]
		if kind == "mesa":
			c["run"] = 3.1             # a dupla gira o tempo todo: passo curto e rápido, igual para os quatro
	TY = 0.76 if kind == "mesa" else 0.0
	hype_base = 0.2
	intro_len = 5.0
	var dur := clampi(int(Save.opt("dur")), 0, 2)
	if OS.has_environment("DUR"):
		dur = clampi(int(OS.get_environment("DUR")), 0, 2)       # teste: DUR=0|1|2 troca o formato
	fmt_n = int(ev["p"].get("n", FMT[kind]["n"][dur]))
	fmt_win = int(ev["p"].get("win", FMT[kind]["win"][dur]))
	regulation = int(Save.opt("dur")) == 3
	if regulation:
		fmt_n = {"tenis":6,"mesa":11,"badminton":int(Regulamento.r("badminton", "pontos", 15)),"squash":11}[kind]
		fmt_win = {"tenis":2,"mesa":4,"badminton":2,"squash":3}[kind]
	_split()
	var title := "%s · %s" % [str(ev["esporte"]).to_upper(), str(ev["prova"]).to_upper()]
	match kind:
		"tenis": _court_tenis(title)
		"mesa": _court_mesa(title)
		"badminton": _court_badminton(title)
		"squash": _court_squash(title)
	ball = Gear.ball({"tenis": "tenis", "mesa": "mesa", "squash": "squash"}[kind], {"tenis": 1.6, "mesa": 1.5, "squash": 1.7}[kind]) if kind != "badminton" else Gear.shuttle()
	if kind == "badminton":
		ball.scale = Vector3.ONE * 1.8
	add_child(ball)
	trail = Trail.new(float(c["bola"]) * 0.7, Color(1, 1, 0.8, 0.5), 18)
	add_child(trail)
	spot = _ring_node(Color(Hud.GOLD, 0.8))
	mark = _ring_node(Color(0.05, 0.05, 0.08, 0.7) if kind != "badminton" else Color(1, 1, 1, 0.55))
	if kind == "tenis":
		dead_ball = Gear.ball("tenis", 1.6)
		add_child(dead_ball)
		dead_ball.visible = false
		for i in kid_p.size():
			var a: Athlete = ath[ath.size() - kid_p.size() + i]
			var hp := Vector3(7.0 if i == 0 else -6.6, 0, 0.9 if i == 0 else -0.9)
			a.position = hp
			a.rotation.y = atan2(-hp.x, 0.0)
			a.play("parado", {"blend": 0.0})
			kids.append({"a": a, "home": hp, "st": 0, "goal": hp})
	for i in home.size() + away.size():
		_arm(_corpo(i), i)
	if dup != null:
		eu = _ring_node(Color(Hud.TEAL, 0.75))
		eu.scale = Vector3(0.36, 0.2, 0.36) * (1.0 if kind != "mesa" else 0.8)
	_reset()


## Duplas: o parceiro entra em cena ao lado do titular. Nas mistas, um homem e uma mulher.
func _side(p: Dictionary, fora: bool) -> Array:
	var out := super._side(p, fora)
	if ev["p"].has("dupla"):
		var sx: Array = [] if str(ev["p"]["dupla"]) != "x" else ["f" if str(p["sexo"]) == "m" else "m"]
		if not p.has("par"):
			p["par"] = Roster.mates(p, 1, str(ev.get("corpo", "leve")), sx)[0]
		out.append([p["par"], out[0][1], out[0][2]])
	return out


## O lado de quem está em `F`: 0 o meu, 1 o do rival.
static func lado(i: int) -> int:
	return i & 1


func _corpo(i: int) -> Athlete:
	return (home if lado(i) == 0 else away)[i >> 1]


## A ficha de quem está em `F`.
func ficha(i: int) -> Dictionary:
	var p := P() if lado(i) == 0 else foe_p()
	return p if i < 2 else p["par"]


## Nome do lado para o placar.
func nome_lado(i: int) -> String:
	var p := P() if i == 0 else foe_p()
	return str(p.get("sobrenome", p.get("time", ""))) if dup == null else "%s / %s" % [p["sobrenome"], p["par"]["sobrenome"]]


func name_of(p: Dictionary) -> String:
	return super.name_of(p) if dup == null or not p.has("par") else "%s / %s" % [p["sobrenome"], p["par"]["sobrenome"]]


## Nível de quem a máquina joga. O parceiro vale o que vale a dupla: a dificuldade escolhida não mexe nele.
func nivel(j: int) -> float:
	if lado(j) == 1:
		return lv()
	return clampf(float(P()["forca"]), 0.2, 1.0)


## Execução pela especialidade de cada um: quem tem a direita melhor que o resto bate melhor de direita. Média 1.
func _mao(i: int, sk: String) -> float:
	var p := ficha(i)
	var d := float(F[i].get("side", 1.0)) > 0.0
	var k := "direita" if d else "esquerda"
	if sk.begins_with("s_"):
		k = "saque"
	elif rally == 1 and kind != "squash":
		k = "devolucao" if kind != "badminton" else "defesa"
	elif kind == "tenis" and sk in ["voleio", "voleio_curto", "smash"]:
		k = "rede"
	elif kind == "mesa" and sk in ["loop", "cortada", "lateral"]:
		k = "efeito"
	elif kind == "squash" and sk in ["drop", "kill", "boast"]:
		k = "curto"
	elif kind == "badminton":
		k = {"smash": "smash", "drive": "smash", "net": "rede", "drop": "finta"}.get(sk, "defesa")
	return Atributos.k(p, k, 0.07)


func _e_voleio() -> bool:
	return bn.is_empty() or ih < int(bn[0])


## Quem está indo buscar a bola que vem.
func _vai(i: int) -> bool:
	return st == "rali" and rcv == i and hitter != i and ih >= 0 and not missed


func _ring_node(col: Color) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.9
	tm.outer_radius = 1.0
	n.mesh = tm
	var sm := StandardMaterial3D.new()
	sm.albedo_color = col
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	n.material_override = sm
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	n.visible = false
	return n


## Pegadores de bola do tênis: dois corpos de verdade, que correm para buscar a bola morta perto da rede.
func _extra() -> Array:
	if str(ev["p"]["tipo"]) != "tenis":
		return []
	if kid_p.is_empty():
		for i in 2:
			kid_p.append(PropsLutas.ref_person(int(rng.seed % 89) + 3 + i * 5))
	return [[kid_p[0], "arbitro"], [kid_p[1], "arbitro"]]


func _arm(a: Athlete, i: int) -> void:
	var n := Gear.racket(kind, Hud.CORAL if lado(i) == 0 else Color("#2a5ad0"))
	# `hold` põe o cabo do lado do polegar, que é de onde os golpes calculam o centro da raquete. Ela cruza a palma na diagonal, com a
	# mão na ponta do cabo.
	var B := Basis(Vector3.BACK, -Golpe.PEGA)
	a.hold(1, n, Transform3D(B, B * Vector3(0, 0.03 if kind == "mesa" else 0.04, 0)))
	a.grip = [0.4, 1.0]
	a.set_meta("raquete", n)


func _swapped() -> void:
	for k in away.size():
		_arm(away[k], 1 + 2 * k)
	_reset()


# ------------------------------------------------------------------ quadras

## O piso da partida: a opção do menu manda; sem ela, o masculino joga na dura e o feminino no saibro.
func _escolhe_piso() -> void:
	var o := clampi(int(Save.opt("piso_tenis")), 0, 4)
	if OS.has_environment("PISO"):
		o = clampi(int(OS.get_environment("PISO")), 0, 4)       # teste: PISO=1 dura, 2 saibro, 3 grama
	match o:
		0: piso = "saibro" if ev["sexo"] == "f" else "dura"
		4: piso = str(PISOS.keys()[posmod(hash("piso:%s:%d" % [ev["id"], int(rng.seed)]), 3)])
		_: piso = str(PISOS.keys()[o - 1])
	pis = PISOS[piso]


func _court_tenis(title: String) -> void:
	_escolhe_piso()
	# o sol vem de trás da câmera, pela direita: a sombra da arquibancada não chega à quadra e ninguém joga contra a luz
	Stage.sky(self, "tarde" if ev["sexo"] == "f" else "dia", 62.0)
	venue = QuadraCentral.monta(self, title, ev["sexo"] == "f", piso)
	if piso != "dura":
		poeira = Fx.burst(self, "saibro" if piso == "saibro" else "grama", 22)
	Stage.net(self, Vector3(-6.4, 0, 0), Vector3(6.4, 0, 0), 1.07, 0.05, 0.06, Color(0.95, 0.95, 0.95), 0.156)


func _court_mesa(title: String) -> void:
	Stage.arena(self, 9, 10, 15, {"seat": Color("#c8342c"), "seat2": Color("#2a2f55")})
	Stage.sky(self, "interno", 60)
	Stage.ground(self, "lona", Vector2(20, 22), Vector3.ZERO, {"col": Color("#39415e"), "col2": Color("#353d58")})
	var b := Build.new()
	b.color(Color("#175282"),0.63).mat("vinil")
	b.box(Vector3(0,0.745,0),Vector3(1.525,0.03,2.74),Basis.IDENTITY,0.003)
	# Saia de alumínio, perfil do tampo, manípulos de aperto e a cinta dos postes.
	for d: float in [-1.0,1.0]:
		b.color(Color("#192531"),0.36).mat("metal_escovado")
		b.box(Vector3(d*0.745,0.701,0),Vector3(0.024,0.058,2.716),Basis.IDENTITY,0.003)
		b.box(Vector3(0,0.701,d*1.35),Vector3(1.47,0.058,0.026),Basis.IDENTITY,0.003)
		b.cyl(Vector3(d*0.83,0.665,0),Vector3(d*0.83,0.769,0),0.005,12)
		b.box(Vector3(d*0.84,0.77,0),Vector3(0.16,0.018,0.045),Basis.IDENTITY,0.004)
		b.cyl(Vector3(d*0.915,0.756,0),Vector3(d*0.915,0.922,0),0.011,16)
		b.color(Color("#e35729"),0.44).mat("borracha")
		b.cyl(Vector3(d*0.83,0.654,0),Vector3(d*0.83,0.677,0),0.017,12)
		b.box(Vector3(d*0.758,0.709,0),Vector3(0.002,0.006,2.696))
		b.color(Color("#e8ebee"),0.56)
		b.cyl(Vector3(d*0.915,0.904,0),Vector3(d*0.915,0.925,0),0.012,16)
		for j in 4:
			var z := (-1.0 if j<2 else 1.0)*(0.36+0.87*(j%2))
			b.cyl(Vector3(d*0.755,0.688,z),Vector3(d*0.759,0.688,z),0.004,8)
	add_child(b.node())
	b = Build.new()
	b.color(Color.WHITE, 0.6)
	for s: float in [-1.0, 1.0]:
		b.box(Vector3(0.7525 * s, 0.7605, 0), Vector3(0.02, 0.002, 2.74))
		b.box(Vector3(0, 0.7605, 1.36 * s), Vector3(1.525, 0.002, 0.02))
	b.box(Vector3(0, 0.7605, 0), Vector3(0.005, 0.002, 2.74))
	# pés com rodízios e travessas, e os grampos da rede
	b.color(Color("#22252d"), 0.5)
	for s: float in [-1.0, 1.0]:
		b.box(Vector3(0, 0.38, 0.75 * s), Vector3(1.1, 0.06, 0.08))
		b.box(Vector3(0, 0.70, 0.75 * s), Vector3(1.3, 0.05, 0.05))
		for x: float in [-0.5, 0.5]:
			b.box(Vector3(x, 0.37, 0.75 * s), Vector3(0.06, 0.74, 0.06))
			b.cyl(Vector3(x - 0.04, 0.03, 0.75 * s), Vector3(x + 0.04, 0.03, 0.75 * s), 0.03, 8)
		b.box(Vector3(0.80 * s, 0.742, 0), Vector3(0.05, 0.060, 0.03))
		b.box(Vector3(0.78 * s, 0.72, 0), Vector3(0.09, 0.03, 0.06))
	add_child(b.node())
	var n := Node3D.new()
	n.position.y = 0.76
	add_child(n)
	Stage.net(n, Vector3(-0.915, 0, 0), Vector3(0.915, 0, 0), 0.1525, 0.015, 0.012)
	venue = PropsRaquetes.table_tennis(self, title)
	faces = Props.arena_kit(self, 9, 10, {"rows": 15})


func _court_badminton(title: String) -> void:
	Stage.arena(self, 9, 12, 16, {"seat": Color("#17c3b2"), "seat2": Color("#7a4bd8")})
	Stage.sky(self, "interno", 60)
	Stage.ground(self, "madeira", Vector2(20, 26), Vector3.ZERO)
	Stage.ground(self, "lona", Vector2(8.2, 15.8), Vector3(0, 0.006, 0), {"col": Color("#1f8a5a"), "col2": Color("#1d8256")})
	Stage.lines(self, [["r", -3.05, -6.7, 3.05, 6.7], ["l", -2.59, -6.7, -2.59, 6.7], ["l", 2.59, -6.7, 2.59, 6.7], ["l", -3.05, -1.98, 3.05, -1.98], ["l", -3.05, 1.98, 3.05, 1.98], ["l", -3.05, -5.94, 3.05, -5.94], ["l", -3.05, 5.94, 3.05, 5.94], ["l", 0, -6.7, 0, -1.98], ["l", 0, 1.98, 0, 6.7]], 0.04, Color.WHITE, 0.012)
	var n := Node3D.new()
	n.position.y = 0.79
	add_child(n)
	Stage.net(n, Vector3(-3.05, 0, 0), Vector3(3.05, 0, 0), 0.76, 0.03, 0.05, Color(0.95, 0.95, 0.95), 0.026)
	var b := Build.new()
	b.color(Color("#d8dce6"), 0.4)
	for s: float in [-1.0, 1.0]:
		b.cyl(Vector3(3.05 * s, 0, 0), Vector3(3.05 * s, 1.55, 0), 0.04, 10)
		b.box(Vector3(3.05 * s, 0.03, 0), Vector3(0.5, 0.06, 0.5))
	add_child(b.node())
	venue = PropsRaquetes.badminton(self, title)
	faces = Props.arena_kit(self, 9, 12, {"rows": 16})


func _court_squash(title: String) -> void:
	Stage.sky(self, "interno", 60)
	Stage.arena(self, 9, 14, 15, {"seat": Color("#2457c8"), "seat2": Color("#ffb52e")})
	Stage.ground(self, "concreto", Vector2(20, 30), Vector3.ZERO, {"col": Color("#20284a"), "col2": Color("#1c2444")})
	Stage.ground(self, "madeira", Vector2(6.4, 9.75), Vector3(0, 0.006, -4.875), {"col": Color("#d9b98a"), "col2": Color("#d2b182")})
	Stage.lines(self, [["l", -3.2, -4.26, 3.2, -4.26], ["l", 0, -4.26, 0, 0], ["l", -3.2, -2.66, -1.6, -2.66], ["l", 1.6, -2.66, 3.2, -2.66], ["l", -1.6, -4.26, -1.6, -2.66], ["l", 1.6, -4.26, 1.6, -2.66]], 0.05, PropsRaquetes.RED, 0.012)
	venue = PropsRaquetes.squash(self, title)
	faces = Props.arena_kit(self, 9, 14, {"rows": 15, "tower": false})


# ------------------------------------------------------------------ jogadores e formato

func _sgn(i: int) -> float:
	return 1.0 if lado(i) == 0 else -1.0


## Posição de espera pela escolha do jogador (1 à frente, 0 normal, -1 atrás).
func _base_z(i: int) -> float:
	var k := 1 - int(F[i].get("posz", 0))
	var z := float(c["base"][clampi(k, 0, 2)])
	return z if kind == "squash" else z * _sgn(i)


func _reset() -> void:
	F = []
	for i in home.size() + away.size():
		F.append({"a": _corpo(i), "p": Vector3((0 if kind != "squash" else -1.0 * _sgn(i)) if dup == null else (1.0 if i < 2 else -1.0) * _sgn(i) * float(c["hw"]) * 0.5, 0, float(c["base"][1]) * (_sgn(i) if kind != "squash" else 1.0)), "v": Vector3.ZERO, "ph": 0.0, "side": 1.0, "sta": 100.0, "posz": 0, "q_in": 0.6})
		F[i]["corpo"] = Tenista.new(F[i]["a"], i, kind)
	_pose(0.0)


func _match() -> void:
	reader = Reader.new(foe_p(), lv(), rng.seed)
	F[1]["reader"] = reader
	for i in range(2, F.size()):
		F[i]["reader"] = Reader.new(ficha(i), nivel(i), rng.seed + i)
	if regulation and kind == "tenis":
		# até o Rio 2016 a final masculina era em melhor de cinco sets
		fmt_win = 3 if stage == "f" and dup == null and str(P()["sexo"]) == "m" and bool(Regulamento.r("tenis", "final5", false)) else 2
	server = rng.randi() % 2
	game_first = server
	pts2 = [0, 0]
	games = [0, 0]
	sets = [0, 0]
	hist = []
	tiebreak = kind == "tenis" and fmt_n == 0
	deuce_n = 0
	chal_left = [2, 2]
	timeout_left = [1, 1]
	streak = [0, 0]
	spin_hist = []
	shot_map.clear()
	shot_types.clear()
	guard_zone = Vector2.ZERO
	read_hint = ""
	stat = {"pts": 0, "ral": 0, "erro": [0, 0], "win": [0, 0], "falta": [0, 0], "ace": [0, 0], "golpes": {}, "let": 0, "desafio": 0}
	for i in F.size():
		F[i]["sta"] = 100.0
		F[i]["posz"] = 0
		F[i]["box"] = 0
	super_tb = false
	if dup != null:
		dup.new_match()
	# A especialidade de saque e o perfil da ficha orientam a tática.
	# Mantém o sorteio estável para fichas antigas.
	for i in range(1, F.size()):
		var pf := _perfil(ficha(i), F[i]["reader"])
		F[i]["style"] = pf[0]
		F[i]["weak"] = pf[1]
	style = F[1]["style"]
	weak = F[1]["weak"]
	_scout_until = -1.0
	after(1.9, func() -> void:
		if live:
			_scout_until = t + 3.6
			Hud.speak("Rival %s. %s. Ponto fraco, %s." % [style, STYLES[style], WEAK[weak]]))
	if kind == "tenis":
		note("piso: " + piso)
		after(5.7, func() -> void:
			if live and st != "rali":
				hud.say(str(pis["n"]), str(pis["txt"]), Hud.WHITE, 2.2))
	srv_n = 1
	_new_point()
	_board()


## Estilo e ponto fraco de quem a máquina joga.
func _perfil(p: Dictionary, rd: Rival) -> Array:
	var h := hash(str(p.get("sobrenome", "")) + str(p.get("pais", "")))
	var es: String = ["sacador", "agressivo", "defensivo", "completo"][absi(h) % 4]
	if p.has("estilo"):
		var attrs: Dictionary = p.get("atr", {})
		if float(attrs.get("saque", 0.0)) > float(p.get("forca_base", 0.6)) + 0.05:
			es = "sacador"
		elif rd.key in ["pressao", "explosivo", "instavel"]:
			es = "agressivo"
		elif rd.key in ["muralha", "contra"]:
			es = "defensivo"
		else:
			es = "completo"
	return [es, ["esquerda", "curta", "alta", "folego"][absi(h / 7) % 4]]


func _new_point() -> void:
	_read_score()
	st = "saque"
	st_t = 0.0
	rally = 0
	fate = ""
	tr = PackedVector3Array()
	bn = []
	snd = []
	missed = false
	press_t = -9.0
	solta_t = -9.0
	carga = 0.0
	saque_ped = []
	serve_u = 0.0
	serve_t0 = 0.45
	bot_r = -1
	ih = -1
	chal = {}
	let_ask = -1
	blocked = [0.0, 0.0]
	trail.clear()
	spot.visible = false
	mark.visible = false
	spin_now = Vector2.ZERO
	slow = 1.0
	srv_i = server
	rcv_i = 1 - server
	if dup != null:
		srv_i = dup.server_of()
		rcv_i = dup.receiver_of()
	rcv = rcv_i
	var lug := _lugares(server, pts2[0] + pts2[1], int(pts2[server]), int(F[server].get("box", 0)))
	for i in F.size():
		var f: Dictionary = F[i]
		f["late"] = 0.0
		f["heat"] = 0.0
		if srv_n == 1 and dup == null:
			f["posz"] = 0
		# Inclusive no primeiro saque e após uma subida à rede, a marca é
		# destino de caminhada, nunca uma mudança instantânea de posição.
		f["lugar"] = lug[i]
	# a área de saque que vale: na diagonal de quem saca
	var sp: Vector3 = lug[srv_i]
	srv_box = -signf(sp.x) if kind != "mesa" else 0.0
	if dup != null and kind == "mesa":
		srv_box = -_sgn(srv_i)              # da metade direita de quem saca para a metade direita de quem recebe


## Onde cada um fica para o saque de `sv`, com a soma de pontos, os pontos e a caixa de quem saca.
func _lugares(sv: int, soma: int, meus: int, caixa: int) -> Array:
	var par := soma if kind == "tenis" else (meus if kind == "badminton" else caixa)
	var sx := 1.0 if par % 2 == 0 else -1.0
	if dup != null:
		return dup.lugares(sx * _sgn(sv))
	var r := [Vector3.ZERO, Vector3.ZERO]
	for i in 2:
		match kind:
			"tenis":
				r[i] = Vector3(sx * _sgn(i) * (0.7 if i == sv else 2.6), 0, _sgn(i) * (12.1 if i == sv else float(c["base"][1])))
			"badminton":
				r[i] = Vector3(sx * _sgn(i) * 0.9, 0, _sgn(i) * (2.5 if i == sv else 3.6))
			"squash":
				r[i] = Vector3(sx * 2.35, 0, -3.5) if i == sv else Vector3(-sx * 1.7, 0, -2.2)
			_:
				r[i] = Vector3(_sgn(i) * 0.25, 0, _sgn(i) * float(c["base"][1]))
	return r


## Os dois já estão na marca para o saque?
func _na_marca() -> bool:
	for i in F.size():
		if (F[i]["p"] as Vector3).distance_to(F[i].get("lugar", F[i]["p"])) > 0.32:
			return false
	return true


## Texto do placar de um lado.
func _score_txt(i: int) -> String:
	if kind == "tenis":
		return str(games[i]) if fmt_win == 1 else str(sets[i])
	return str(pts2[i])


func _pts_txt(i: int) -> String:
	var a: int = pts2[i]
	var b: int = pts2[1 - i]
	if tiebreak:
		return str(a)
	if a >= 3 and b >= 3:
		return "AD" if regulation and a > b else "40"
	return ["0", "15", "30", "40"][mini(a, 3)]


# ------------------------------------------------------------------ bola

func _launch_begin(i: int) -> void:
	_cord = false
	_net_at = -1
	hitter = i
	tb = 0.0
	tr = PackedVector3Array()
	bn = []
	snd = []
	snd_i = 0
	nb = 0
	fate = ""
	fate_k = 0
	missed = false


func _launch_end(sp: Dictionary, q: float) -> void:
	_plan()
	trail.clear()
	var col := ""
	if kind == "mesa":
		col = "lado" if absf(spin_now.y) > 0.5 else ("top" if spin_now.x > 0.6 else ("corte" if spin_now.x < -0.6 else ""))
	trail.color = SPIN_COL[col]
	var hard: bool = float(sp.get("cost", 2.0)) >= 4.0
	Sfx.play(str(c["som"]), 1.0 if hard else (0.5 if float(sp.get("cost", 2.0)) < 1.6 else 0.75), rng.randf_range(0.94, 1.06))
	if kind in ["tenis","badminton","squash"] and hitter >= 0 and hitter < F.size():
		var player: Athlete = F[hitter]["a"]
		var effort := clampf(0.12 * float(sp.get("cost", 2.0)) + 0.36*q + 0.26*(1.0-float(F[hitter].sta)/100.0), 0.0, 1.0)
		var signature := int(player.info.get("semente", 0))
		var voice := "folego_f" if player.info.get("spec", {}).get("sexo", "") == "f" else "folego_m"
		var cadence := 1.3 + float(posmod(signature,7)) * 0.14
		if t-float(_breath[hitter]) > cadence and (hard or effort > 0.48 or (hitter==server and q>0.79)):
			_breath[hitter] = t
			var pitch := 0.90 + 0.02 * posmod(signature,8) + 0.07*effort
			Sfx.em(voice, player.global_position + Vector3.UP * 1.45, (0.21 + 0.55*effort) * (1.0 if kind=="tenis" else 0.72), pitch)
			if draw_anim:
				player.feel("esforco",0.38+effort*0.58,0.46)
	if hard and q > 0.6:
		cam.shake = maxf(cam.shake, 0.10)
	# onde a peteca vai cair
	if kind == "badminton" and not bn.is_empty():
		var lp := tr[mini(int(bn[0]), tr.size() - 1)]
		mark.position = Vector3(lp.x, 0.02, lp.z)
		mark.scale = Vector3(0.16, 0.2, 0.16)
		mark.visible = fate == ""


## Tênis: o que dizer ao jogador sobre o tempo da batida.
static func _nota(q: float, e: float) -> Array:
	if q > 0.9:
		return ["PERFEITO", Hud.GOLD]
	if q > 0.6:
		return ["BOM", Hud.TEAL]
	return ["CEDO" if e < 0.0 else "TARDE", Hud.CORAL]


## Erro de pontaria pela qualidade do golpe (0 péssimo .. 1 perfeito).
func _err(q: float) -> float:
	return 0.10 + 0.9 * pow(clampf(1.0 - q, 0.0, 1.0), 1.4)


## Tênis e mesa: voo com gravidade, efeito e quique. bias = desvio (m) na altura sobre a rede vindo do efeito do rival.
func _ballistic(p0: Vector3, L: Vector3, sp: Dictionary, q: float, bias := 0.0, side := 0.0) -> void:
	var r := float(c["bola"])
	var y1 := TY + r
	var spin := float(sp.get("spin", 0.0)) * (0.6 + 0.4 * q)
	var g := maxf(4.5, 9.8 + float(c["ks"]) * spin)
	var dist := Vector2(L.x - p0.x, L.z - p0.z).length()
	var T: float = float(sp["T"]) if sp.has("T") else dist / float(sp["v"])
	T *= lerpf(1.12, 0.95, q)
	var nm := float(sp["nm"]) + maxf(bias, 0.0)
	var un := clampf((0.0 - p0.z) / (L.z - p0.z), 0.02, 0.98)
	var top := _net_height(lerpf(p0.x, L.x, un))
	var vy := 0.0
	for k in 60:
		vy = (y1 - p0.y + 0.5 * g * T * T) / T
		var tn := un * T
		if p0.y + vy * tn - 0.5 * g * tn * tn >= top + nm:
			break
		T *= 1.035
	var ax := side * (6.5 if kind == "tenis" else 5.0)
	var v := Vector3((L.x - p0.x - 0.5 * ax * T * T) / T, vy, (L.z - p0.z) / T)
	# folga sorteada: se ficar negativa, a bola bate na rede
	var m := float(sp["nm"]) + minf(bias, 0.0) + rng.randfn(0.0, 1.0) * float(sp["sn"]) * _err(q)
	if m < r * 1.6:
		var tn := un * T
		v.y = (top + maxf(m, -0.42) - p0.y + 0.5 * g * tn * tn) / tn
	speed_kmh = v.length() * 3.6
	var e := float(sp["e"])
	var h := float(sp["h"])
	var kick := side * (1.6 if kind == "tenis" else 0.9)
	if kind == "tenis" and piso != "dura":
		# no saibro a bola com efeito sobe e a chapada perde a velocidade; na grama tudo escorrega baixo
		e = clampf(e * float(pis["e"]) + 0.035 * (float(pis["giro"]) - 1.0) * maxf(0.0, spin), 0.30, 0.98)
		h = clampf(h * float(pis["h"]), 0.30, 0.96)
		kick = kick * float(pis["kick"]) + rng.randfn(0.0, 1.0) * float(pis["torto"]) * v.length()
		e *= 1.0 + rng.randfn(0.0, 1.0) * float(pis["torto"]) * 1.4
	_fly(p0, v, g, ax, e, h, kick)


## Mesma parábola da fita visual. Nas laterais a rede está mais alta.
func _net_height(x: float) -> float:
	if kind == "tenis":
		return 0.914 + 0.156 * minf(1.0, x * x / (6.4 * 6.4))
	if kind == "badminton":
		return 1.524 + 0.026 * minf(1.0, x * x / (3.05 * 3.05))
	return TY + float(c["net"])


## Uma raspada conserva parte da velocidade e levanta a bola. Um
## impacto na malha joga a bola de volta para o lado de quem bateu.
func _net_contact(pos: Vector3, v: Vector3) -> Vector3:
	var r := float(BALL_R[kind])
	var gap := (pos.y - _net_height(pos.x)) / r
	if gap >= 1.0:
		return v
	_net_at = tr.size()
	_net_hit = pos
	_net_v = v
	_cord = gap >= -0.07
	snd.append([_net_at, "rede", 0.4, 1.15 if _cord else 0.82])
	if not _cord:
		fate = "rede"
		fate_k = _net_at + int(0.45 / DT)
		return Vector3(v.x * 0.17, minf(v.y, 0.0) * 0.36 - 0.18, -v.z * 0.09)
	var clean := smoothstep(-0.07, 1.0, gap)
	var pass_k := lerpf(0.20, 0.96, clean)
	if kind == "badminton":
		pass_k *= 0.63
	var lift := minf(1.9, absf(v.z) * 0.24)
	var vy := lerpf(lift, v.y * 0.76, clean)
	return Vector3(v.x * pass_k, vy, v.z * pass_k).limit_length(v.length())


func _fly(p0: Vector3, v: Vector3, g: float, ax: float, e: float, h: float, kick: float) -> void:
	var p := p0
	var r := float(c["bola"])
	var netw := 0.915 if kind == "mesa" else 6.4
	var first := true
	var stop := -1
	for k in int(8.0 / DT):
		if bn.size() >= 3 and stop < 0:
			stop = k + 40
		if k == stop:
			break
		tr.append(p)
		var previous := p
		var pz := p.z
		var accel := Vector3(ax, -g, 0.0)
		p += (v + accel * (0.5 * DT)) * DT
		v += accel * DT
		if _net_at < 0 and pz * p.z <= 0.0 and pz != p.z:
			var c0 := tr[-1].lerp(p, pz / (pz - p.z))
			if absf(c0.x) <= netw + r and (kind != "mesa" or c0.y > TY - r):
				v = _net_contact(c0, v)
				if _net_at >= 0:
					p = c0 + v * (DT * (1.0 - pz / (pz - p.z)))
					previous = c0
					g = 9.8
					ax = 0.0
					kick *= 0.3
		# A linha vale no ponto exato do contato, mesmo se uma bola veloz
		# já estaria fora no fim da amostra. Abaixo do tampo ela cai até o chão.
		var floor_y := TY + r if previous.y >= TY + r - 0.0001 else r
		if p.y < floor_y and v.y < 0.0:
			var fraction := clampf((previous.y - floor_y) / maxf(previous.y - p.y, 0.00001), 0.0, 1.0)
			var contact := previous.lerp(p, fraction)
			if kind == "mesa" and floor_y > 0.5 and (absf(contact.x) > 0.7625 + r or absf(contact.z) > 1.37 + r):
				continue
			p = contact
			p.y = floor_y
			bn.append(tr.size())
			var on_top := floor_y > 0.5 or kind != "mesa"
			# O efeito altera a velocidade tangencial. Bola raspada escorrega,
			# o corte freia mais quando a bola chega inclinada.
			var impact := absf(v.y) / maxf(0.01, v.length())
			var spin := clampf((g - 9.8) / maxf(0.1, float(c["ks"])), -1.0, 1.0)
			var pega := float(pis["giro"]) if kind == "tenis" else 1.0
			var friction := clampf(h + spin * (0.02 + 0.047 * impact) * pega, 0.30, 0.98) if first else 0.80
			v.y *= -(e if first else 0.72) if on_top else -0.6
			v.x = v.x * friction + (kick if first and on_top else 0.0)
			v.z *= friction
			g = 9.8
			ax = 0.0
			first = false


## Saque do tênis de mesa: quica primeiro no lado de quem saca e depois no do rival.
## Sai de hp, onde a raquete está: o lugar do primeiro quique e o tempo até ele saem da velocidade que a segunda perna pede.
func _mesa_serve(i: int, hp: Vector3, L: Vector3, sp: Dictionary, q: float, side: float) -> void:
	var s := _sgn(i)
	var r := float(c["bola"])
	var spin := float(sp.get("spin", 0.0))
	var g := maxf(4.5, 9.8 + float(c["ks"]) * spin * 0.5)
	var B := Vector3(lerpf(hp.x, L.x, 0.2), TY + r, s * 0.95)
	if srv_box != 0.0:
		B.x = s * maxf(0.10, B.x * s)
	var top := TY + float(c["net"])
	var margem := float(sp["nm"]) + rng.randfn(0.0, 1.0) * float(sp["sn"]) * _err(q)
	# A margem de segurança no saque é medida até a parte de baixo
	# da bola. Um erro pequeno ainda pode atingir o topo da fita.
	margem += r * 0.62
	var ax := side * 4.0
	var v1 := Vector3.ZERO          # no instante do quique
	var v2 := Vector3.ZERO
	var T1 := 0.10
	for volta in 4:
		var T2 := float(sp["T"]) * lerpf(1.10, 0.96, q)
		var un := clampf((0.0 - B.z) / (L.z - B.z), 0.05, 0.95)
		var vy2 := 0.0
		for k in 40:
			vy2 = 0.5 * g * T2
			var tn := un * T2
			if TY + r + vy2 * tn - 0.5 * g * tn * tn >= top + float(sp["nm"]):
				break
			T2 *= 1.04
		if margem < r * 1.4:
			var tn := un * T2
			vy2 = (top + maxf(margem, -0.11) - TY - r + 0.5 * g * tn * tn) / tn
		v2 = Vector3((L.x - B.x - 0.5 * ax * T2 * T2) / T2, vy2, (L.z - B.z) / T2)
		v1 = Vector3(v2.x / 0.9, -vy2 / 0.86, v2.z / 0.9)
		# descida de hp até a mesa que chega com essa velocidade
		T1 = (-v1.y - sqrt(maxf(0.0, v1.y * v1.y - 19.6 * (hp.y - B.y)))) / 9.8
		B.z = s * clampf(absf(hp.z + v1.z * T1), 0.40, 1.24)
		B.x = clampf(hp.x + v1.x * T1, -0.68, 0.68)
		if srv_box != 0.0:
			B.x = s * maxf(0.06, B.x * s)
	var p := B - Vector3(v1.x * T1, v1.y * T1 + 4.9 * T1 * T1, v1.z * T1)
	var v := Vector3(v1.x, v1.y + 9.8 * T1, v1.z)
	for k in maxi(1, int(T1 / DT)):
		tr.append(p)
		v.y -= 9.8 * DT
		p += v * DT
	snd.append([tr.size(), "mesa2", 0.5, 1.0])
	speed_kmh = v2.length() * 3.6
	_fly(Vector3(p.x, TY + r, p.z), v2, g, ax, float(sp["e"]), float(sp["h"]), side * 0.9)


## Peteca: arrasto proporcional ao quadrado da velocidade (velocidade terminal de 6,8 m/s).
func _sh_run(p0: Vector3, dir: Vector3, speed: float, el: float, keep: bool, miss := INF) -> Dictionary:
	var v := dir * (speed * cos(el)) + Vector3.UP * (speed * sin(el))
	var p := p0
	var kd := 9.8 / (6.8 * 6.8)
	var yn := 99.0
	var dt := DT if keep else DT * 2.0
	var kn := -1
	for k in int(4.5 / dt):
		if keep:
			tr.append(p)
		var pz := p.z
		# Integra o arrasto quadrático entre dois meios passos da gravidade.
		# A mesma solução serve para a mira e para a simulação da peteca.
		var previous := p
		var old_v := v
		v.y -= 4.9 * dt
		v /= 1.0 + v.length() * kd * dt
		v.y -= 4.9 * dt
		p += (old_v + v) * (0.5 * dt)
		if pz * p.z <= 0.0 and pz != p.z and kn < 0:
			var fraction := pz / (pz - p.z)
			var c0 := previous.lerp(p, fraction)
			yn = c0.y
			kn = tr.size()
			if keep and absf(c0.x) < 3.05:
				if miss < 0.045:
					# O erro de lançamento se acumula durante a aproximação.
					var dy := _net_height(c0.x) + maxf(-0.34, miss) - c0.y
					for j in kn:
						tr[j].y += dy * smoothstep(0.0, kn, j)
					c0.y += dy
				v = _net_contact(c0, v)
				p = c0 + v * (dt * (1.0 - fraction))
		if p.y <= 0.03:
			p = previous.lerp(p, clampf((previous.y - 0.03) / maxf(previous.y - p.y, 0.00001), 0, 1))
			if keep:
				tr.append(p)
			break
	return {"d": Vector2(p.x - p0.x, p.z - p0.z).length(), "yn": yn, "kn": kn}


func _shuttle(p0: Vector3, L: Vector3, sp: Dictionary, q: float) -> void:
	var flat := Vector3(L.x - p0.x, 0, L.z - p0.z)
	var d := flat.length()
	var dir := flat / maxf(d, 0.01)
	var el := deg_to_rad(float(sp.get("el", 0.0)))
	var speed := float(sp.get("v", 0.0)) * lerpf(0.85, 1.05, q)
	var top := float(c["net"]) + float(sp["nm"])
	for tryk in 9:
		var lo := 2.0 if sp.has("el") else deg_to_rad(-75.0)
		var hi := 120.0 if sp.has("el") else deg_to_rad(40.0)
		for it in 22:
			var mid := (lo + hi) * 0.5
			var r: Dictionary = _sh_run(p0, dir, mid if sp.has("el") else speed, el if sp.has("el") else mid, false)
			if float(r["d"]) < d:
				lo = mid
			else:
				hi = mid
		if sp.has("el"):
			speed = (lo + hi) * 0.5
		else:
			el = (lo + hi) * 0.5
		var r2: Dictionary = _sh_run(p0, dir, speed, el, false)
		if float(r2["yn"]) >= top:
			break
		if sp.has("el"):
			el += deg_to_rad(5.0)
		else:
			d += 0.45
	var m := float(sp["nm"]) + rng.randfn(0.0, 1.0) * float(sp["sn"]) * _err(q)
	speed_kmh = speed * 3.6
	_sh_run(p0, dir, speed, el, true, m)
	bn = [tr.size() - 1]
	for j in 70:
		tr.append(tr[tr.size() - 1])


## Squash: resolve a batida para a bola tocar a parede da frente na altura wy e quicar em L; depois simula com as
## quatro paredes. first_wall: lado (sinal) da parede lateral que vem antes, no boast.
func _squash(p0: Vector3, L: Vector3, wy: float, serve: bool, first_wall := 0.0) -> void:
	var r := float(c["bola"])
	var zw := -9.75 + r
	var ew := 0.8
	var x0 := p0.x
	if first_wall != 0.0:
		x0 = 2.0 * first_wall * (3.2 - r) - p0.x      # espelho na parede lateral
	var d1 := maxf(0.3, p0.z - zw)
	var d2 := maxf(0.25, L.z - zw) / ew
	var fr := d1 / (d1 + d2)
	var k0 := p0.y + fr * (r - p0.y)
	var T := sqrt(maxf(0.09, 2.0 * (wy - k0) / (9.8 * fr * (1.0 - fr))))
	var t1 := fr * T
	var t2 := T - t1
	var vx := (L.x - x0) / (t1 + t2)
	var v := Vector3(vx if first_wall == 0.0 else -vx, (r - p0.y + 0.5 * 9.8 * T * T) / T, -d1 / t1)
	speed_kmh = v.length() * 3.6
	var p := p0
	var front := false
	var floors := 0
	for k in int(3.6 / DT):
		tr.append(p)
		v.y -= 9.8 * DT
		p += v * DT
		if p.z <= zw and v.z < 0.0:
			p.z = zw + (zw - p.z) * ew
			v.z *= -ew
			snd.append([tr.size(), "mesa", 0.6, 0.7])
			if not front and floors == 0 and fate == "":
				if p.y < 0.48 + r:
					fate = "lata"
				elif p.y > 4.57:
					fate = "fora"
				elif serve and p.y < 1.78:
					fate = "falta"
				fate_k = tr.size() + int(0.25 / DT)
			front = true
		if absf(p.x) > 3.2 - r and v.x * p.x > 0.0:
			p.x = (3.2 - r - 0.75 * (absf(p.x) - (3.2 - r))) * signf(p.x)
			v.x *= -0.75
			v.z *= 0.92
			snd.append([tr.size(), "mesa", 0.35, 0.9])
			if floors == 0 and fate == "" and p.y > PropsRaquetes.squash_out(p.z):
				fate = "fora"
				fate_k = tr.size() + int(0.2 / DT)
		if p.z > -r and v.z > 0.0:
			p.z = -r - (p.z + r) * 0.5
			v.z *= -0.5
			snd.append([tr.size(), "mesa", 0.3, 0.6])
			if floors == 0 and fate == "" and p.y > 2.13:
				fate = "fora"
				fate_k = tr.size() + int(0.2 / DT)
		if p.y < r and v.y < 0.0:
			p.y = r
			floors += 1
			if floors == 1 and not front and fate == "":
				fate = "chao"
				fate_k = tr.size() + int(0.2 / DT)
			bn.append(tr.size())
			v.y *= -0.5
			v.x *= 0.75
			v.z *= 0.75


## Decide quem vai na bola e onde bate.
func _plan() -> void:
	rcv = 1 - hitter if dup == null else 1 - lado(hitter)
	ih = -1
	if tr.is_empty() or fate != "":
		return
	if dup == null:
		ih = _acha(rcv)
	elif kind == "mesa":
		rcv = dup.next_after(hitter)
		ih = _acha(rcv)
	elif rally == 1:
		rcv = rcv_i                         # o saque é de quem está na diagonal
		ih = _acha(rcv)
	else:
		var cand := []
		for j: int in [1 - lado(hitter), 3 - lado(hitter)]:
			var k := _acha(j)
			if k < 0:
				continue
			var hp := tr[k]
			var d := maxf(0.0, Vector2(hp.x - F[j]["p"].x, hp.z + 0.46 * _sgn(j) - F[j]["p"].z).length() - float(c["reach"]))
			cand.append([j, k, d * 0.45 + maxf(0.0, d - float(c["run"]) * maxf(0.0, k * DT - 0.22)) * 3.0, not bn.is_empty() and k < int(bn[0])])
		var q := dup.pick(cand)
		if not q.is_empty():
			rcv = int(q[0])
			ih = int(q[1])
	if ih >= 0:
		_prepara_golpe(rcv)
		if dup != null:
			dup.assigned(rcv)


## A amostra da trajetória em que j bateria a bola, ou -1.
func _acha(j: int) -> int:
	var ih := -1
	var s := _sgn(j)
	var hy := float(c["hy"])
	var best := 1e9
	var b0: int = bn[0] if bn.size() > 0 else tr.size()
	var b1: int = bn[1] if bn.size() > 1 else tr.size()
	var f: Dictionary = F[j]
	var fp: Vector3 = f["p"]
	var run := float(c["run"]) * 0.9
	match kind:
		"badminton":
			for k in range(10, b0):
				var p := tr[k]
				if p.z * s < 0.75:
					continue
				var e := absf(p.y - 2.45) * 0.8 if p.y > 1.2 else 1.0 + absf(p.y - 0.8)
				e += maxf(0.0, absf(p.z) - 6.2) * 2.0 + k * 0.0015
				# o que dá tempo de alcançar pesa mais do que a altura ideal
				e += maxf(0.0, Vector2(p.x - fp.x, p.z + 0.46 * s - fp.z).length() - 0.5 - run * maxf(0.0, k * DT - 0.2)) * 2.5
				if e < best:
					best = e
					ih = k
		"tenis":
			# na rede: voleio antes do quique, se a bola passar ao alcance (o lob passa por cima)
			if rally != 1 and int(f["posz"]) > 0 and absf(fp.z) < 7.5:
				for k in range(8, b0):
					var p := tr[k]
					if p.z * s < 1.2 or p.y > 2.75 or p.y < 0.35:
						continue
					var e := absf(p.z - (fp.z - 0.46 * s)) + absf(p.y - 1.3) * 0.3
					if e < best:
						best = e
						ih = k
				if ih >= 0 and best > 2.6:
					ih = -1
			if ih < 0:
				best = 1e9
				for k in range(b0 + 4, mini(tr.size(), maxi(b0 + 5, b1 - 12))):
					var p := tr[k]
					var descending := tr[mini(k + 1, tr.size() - 1)].y < p.y
					var e := absf(p.y - hy) + (0.0 if descending else 0.25)
					e += maxf(0.0, absf(p.z) - 14.5) * 0.8 + maxf(0.0, 1.5 - p.z * s) * 5.0
					e += maxf(0.0, Vector2(p.x - fp.x, p.z + 0.46 * s - fp.z).length() - 0.7 - run * maxf(0.0, k * DT - 0.2)) * 0.8
					if e < best:
						best = e
						ih = k
		"mesa":
			# bola curta (quicaria duas vezes na mesa): bate por cima da mesa
			var short := bn.size() > 1 and tr[mini(b1, tr.size() - 1)].y > 0.6
			var zmin := 0.55 if short else 1.42
			var zw := float(c["base"][1 - int(f["posz"])]) - 0.50
			for k in range(b0 + 4, mini(tr.size(), maxi(b0 + 5, b1 - 12))):
				var p := tr[k]
				if p.z * s < zmin:
					continue
				var e := absf(p.y - hy) + absf(p.z * s - zw) * 0.5 + maxf(0.0, p.z * s - 2.6) * 1.2
				if e < best:
					best = e
					ih = k
		"squash":
			for k in range(b0 + 4, mini(tr.size(), maxi(b0 + 5, b1 - 12))):
				var p := tr[k]
				var descending := tr[mini(k + 1, tr.size() - 1)].y < p.y
				var e := absf(p.y - hy) + (0.0 if descending else 0.25) + maxf(0.0, p.z + 0.7) * 6.0 + maxf(0.0, -9.0 - p.z) * 6.0
				e += maxf(0.0, Vector2(p.x - fp.x, p.z + 0.46 - fp.z).length() - 0.6 - run * maxf(0.0, k * DT - 0.2)) * 1.5
				if e < best:
					best = e
					ih = k
	if ih < 0 and kind != "badminton" and b1 - b0 > 6:
		ih = maxi(b0 + 3, b1 - 14)
	return ih


func _prepara_golpe(j: int) -> void:
	var f: Dictionary = F[j]
	var fp: Vector3 = f["p"]
	var b0: int = bn[0] if bn.size() > 0 else tr.size()
	if ih >= 0:
		var hp := tr[ih]
		var dx := (hp.x - fp.x) * _face(j)
		f["side"] = 1.0 if dx > (-0.05 if kind != "mesa" else 0.12) else -1.0
		if hp.y > 1.85:
			f["side"] = 1.0
		f["voleio"] = ih < b0
		f["escolha"] = []
		(f["corpo"] as Tenista).arma((f["corpo"] as Tenista).qual(hp, f["side"], f["voleio"], ""))


## Lado da mão direita do atleta no eixo X do mundo.
func _face(i: int) -> float:
	return 1.0 if lado(i) == 0 or kind == "squash" else -1.0


func _want_x(j: int) -> float:
	var x := tr[ih].x + _face(j) * _alcance(j).x
	return clampf(x, -2.85, 2.85) if kind == "squash" else x


## Onde a raquete encontra a bola, visto pelo corpo. O golpe armado decide a distância.
func _alcance(j: int) -> Vector3:
	var b: Tenista = F[j]["corpo"]
	return Golpe.contato(b.n if b.n != "" and b.n != b.nome_saque() else str(Tenista.ESPERAS[kind]), b.k())


func _want_z(j: int) -> float:
	var z := tr[ih].z + (_sgn(j) if kind != "squash" else 1.0) * _alcance(j).z
	if kind == "mesa":
		z = _sgn(j) * maxf(absf(z), 1.62)
	return z


# ------------------------------------------------------------------ laço

func _tick(dt: float) -> void:
	st_t += dt
	for k: String in ["a", "x", "b", "y"]:
		if Ctl.hit(k):
			press_t = t
			press_k = k
			press_d = Ctl.dir
			solta_t = -9.0
		elif kind == "tenis" and k == press_k and press_t > 0.0 and solta_t < press_t and not Ctl.held(k):
			solta_t = t
			press_d = Ctl.dir if Ctl.dir.length() > 0.2 else press_d
	if Ctl.hit("l"):
		_shoulder_l()
	if dup != null and Ctl.hit("r"):
		dup.ask = (dup.ask + 1) % 3
		hud.pop(RacketDoubles.PEDIDO[kind][dup.ask], Hud.TEAL, Vector2(hud.W * 0.5, hud.H * 0.42), 0.9)
	if Ctl.hit("r") and kind == "squash":
		press_t = t
		press_k = "r"
		press_d = Ctl.dir
	# posição de espera: um toque para cima avança, um para baixo recua (enquanto a bola vai ou antes do saque do rival)
	if kind != "squash" and ((st == "rali" and lado(hitter) == 0) or (st == "saque" and server == 1)):
		var lim := 0 if st == "saque" and kind != "mesa" else 1
		if Ctl.hit("up"):
			F[0]["posz"] = mini(lim, int(F[0]["posz"]) + 1)
		elif Ctl.hit("down"):
			F[0]["posz"] = maxi(-1, int(F[0]["posz"]) - 1)
	match st:
		"saque":
			_serve(dt)
		"rali":
			tb += dt
			_rally(dt)
		"ponto", "falta":
			tb += dt
			_dead(dt)
		"revisao":
			tb += dt
			if st_t > 2.6:
				_review_end()
		"pausa":
			if st_t > 2.4:
				_new_point()
	for i in F.size():
		_walk(i, dt)
	_kids(dt)
	_pose(dt)
	if eu != null:
		eu.visible = st != "fim"
		eu.position = (F[0]["p"] as Vector3) + Vector3.UP * 0.02
	_ball_draw()
	if draw_anim and kind != "squash":
		# O impacto acontece na amostra de contato mesmo em câmera lenta
		# ou quando a bola volta ao mesmo lado entre dois quadros.
		var hit := _net_at >= 0 and tb >= _net_at * DT
		NetCloth.ball(_net_hit, _net_v if hit else Vector3.ZERO, float(BALL_R[kind]), dt)
		if hit:
			_net_at = -1
	_cams()
	_board()


## Botão de ombro esquerdo: pedido de let no squash e pedido de tempo na mesa.
func _shoulder_l() -> void:
	if kind == "squash" and st == "rali" and hitter == 1 and let_ask < 0:
		_let(0)
	elif kind == "mesa" and st == "saque" and st_t < serve_t0 and timeout_left[0] > 0 and pts2[0] + pts2[1] > 0:
		_timeout(0)
	elif dup != null and kind == "tenis" and st == "saque" and server == 0 and serve_u <= 0.0:
		dup.form[0] = (dup.form[0] + 1) % 3
		var lug := dup.lugares(signf((F[srv_i]["lugar"] as Vector3).x))
		for i in F.size():
			F[i]["lugar"] = lug[i]
		hud.pop(RacketDoubles.FORMS[dup.form[0]], Hud.GOLD, Vector2(hud.W * 0.5, hud.H * 0.42), 0.9)


func _serve(_dt: float) -> void:
	for kd: Dictionary in kids:
		if int(kd["st"]) != 0 and st_t < 2.4:
			serve_t0 = st_t + 0.2
	if serve_u <= 0.0 and not _na_marca() and (kind != "squash" or st_t < 4.0):
		serve_t0 = maxf(serve_t0, st_t + 0.22)
	if st_t < serve_t0:
		serve_u = -1.0
		press_t = -9.0
		# a IA pode pedir tempo quando o jogador embala
		if kind == "mesa" and streak[0] >= 3 and timeout_left[1] > 0 and st_t < 0.05 and rng.randf() < 0.5:
			_timeout(1)
		return
	serve_u = (st_t - serve_t0) / float(SAQUE_T[kind])
	if kind == "tenis":
		_serve_tenis()
		return
	var go := false
	var q := 0.7
	var btn := "a"
	var dir := Vector2.ZERO
	if srv_i == 0:
		if press_t > 0.0 and t - press_t < 0.05 and serve_u > 0.45 and press_k != "r":
			q = clampf(1.0 - absf(serve_u - 1.0) * 2.4 / ease_k(), 0.15, 1.0)
			btn = press_k
			dir = press_d
			go = true
		elif serve_u > 1.25:
			q = 0.3
			go = true
	elif serve_u >= 1.0:
		var L := nivel(srv_i)
		q = clampf(rng.randfn(0.56 + 0.34 * L + (0.07 if F[srv_i]["style"] == "sacador" else 0.0), 0.13), 0.15, 1.0)
		var a: Array = _ai_serve(srv_i)
		btn = a[0]
		dir = a[1]
		go = true
	if not go:
		return
	_serve_go(srv_i, btn, dir, q)


## Saque do tênis: o botão pode vir antes do ponto mais alto do braço. A escolha fica guardada e a raquete só encontra a bola na hora
## certa; quem aperta atrasado bate na bola já caindo.
func _serve_tenis() -> void:
	if srv_i == 0:
		if saque_ped.is_empty() and press_t > 0.0 and t - press_t < 0.05 and serve_u > 0.62 and press_k != "r":
			atraso = serve_u - 1.0
			saque_ped = [press_k, press_d, clampf(1.0 - maxf(0.0, absf(serve_u - 1.0) - 0.012) * 3.7 / ease_k(), 0.15, 1.0), serve_u]
		elif saque_ped.is_empty() and serve_u > 1.16:
			atraso = serve_u - 1.0
			saque_ped = ["a", Vector2.ZERO, 0.3, serve_u]
	elif serve_u >= 1.0:
		var q := clampf(rng.randfn(0.56 + 0.34 * nivel(srv_i) + (0.07 if F[srv_i]["style"] == "sacador" else 0.0), 0.13), 0.15, 1.0)
		var a: Array = _ai_serve(srv_i)
		saque_ped = [a[0], a[1], q, 1.0]
	if saque_ped.is_empty() or serve_u < 1.0:
		return
	var s := saque_ped
	saque_ped = []
	_serve_go(srv_i, s[0], s[1], s[2])


func _serve_go(i: int, btn: String, dir: Vector2, q: float) -> void:
	var hp := _hit_point(i)
	(F[i]["corpo"] as Tenista).bate(hp)
	var s := _sgn(i)
	var sk := ""
	var L := Vector3.ZERO
	_launch_begin(i)
	rally = 1
	q = clampf(q * _mao(i, "s_"), 0.1, 1.0)
	var sp: Dictionary
	match kind:
		"tenis":
			sk = {"a": "s_seguro", "x": "s_chapado", "b": "s_slice", "y": "s_kick"}[btn]
			sp = K[kind][sk]
			var wide := dir.x * srv_box                    # para fora (+) ou no T (-)
			L = Vector3(srv_box * clampf(2.05 + wide * 1.5 + (0.5 if sk == "s_slice" else 0.0), 0.45, 3.7), 0, -s * float(sp["deep"]))
			L += Vector3(rng.randfn(0, 1) * float(sp["sx"]), 0, -s * rng.randfn(0.1, 1) * float(sp["sz"])) * _err(q)
			_ballistic(hp, L, sp, q, 0.0, float(sp.get("side", 0.0)) * srv_box)
			spin_now = Vector2(float(sp["spin"]), 0)
			if draw_anim and venue.has("speed"):
				Props.board_text(venue["speed"], "v", "%d km/h" % int(speed_kmh), Vector2(0, -0.1), 0.42, Color("#ffd23d"))
		"mesa":
			sk = {"a": "s_rapido", "x": "s_top", "b": "s_corte", "y": "s_lado"}[btn]
			sp = (K[kind][sk] as Dictionary).duplicate()
			if dir.y > 0.4:
				sp["deep"] = 0.82
			elif dir.y < -0.4:
				sp["deep"] = 0.30
			var sd := float(sp.get("side", 0.0)) * (signf(dir.x) if absf(dir.x) > 0.3 else (1.0 if rng.randf() < 0.5 else -1.0))
			L = Vector3(clampf(dir.x * 0.8, -0.85, 0.85) * float(c["hw"]), TY, -s * float(sp["deep"]) * float(c["hl"]))
			if srv_box != 0.0:
				L.x = srv_box * (0.40 + 0.26 * clampf(dir.x * srv_box, -1.0, 1.0))      # duplas: só vale a metade direita
				sp["sx"] = float(sp["sx"]) * 0.55
			L += Vector3(rng.randfn(0, 1) * float(sp["sx"]), 0, -s * rng.randfn(0.1, 1) * float(sp["sz"])) * _err(q)
			_mesa_serve(i, hp, L, sp, q, sd)
			spin_now = Vector2(float(sp["spin"]), sd)
		"badminton":
			sk = "s_longo" if btn in ["x", "y"] else "s_curto"
			sp = (K[kind][sk] as Dictionary).duplicate()
			if dup != null and sk == "s_longo":
				sp["deep"] = 5.35              # a linha de fundo do saque é mais curta nas duplas
			L = Vector3(srv_box * clampf(1.25 + dir.x * srv_box * 0.9, 0.35, 2.3), 0, -s * float(sp["deep"]))
			L += Vector3(rng.randfn(0, 1) * float(sp["sx"]), 0, -s * rng.randfn(0.1, 1) * float(sp["sz"])) * _err(q)
			_shuttle(hp, L, sp, q)
		"squash":
			sk = "s_forte" if btn in ["x", "b"] else "s_lob"
			sp = K[kind][sk]
			L = Vector3(srv_box * float(sp["lx"]), 0, float(sp["lz"]))
			L += Vector3(rng.randfn(0, 1) * float(sp["sx"]), 0, rng.randfn(0, 1) * float(sp["sz"])) * _err(q)
			L.x = clampf(L.x, -3.1, 3.1)
			_squash(hp, L, float(sp["wy"]) + rng.randfn(0, 1) * float(sp["sn"]) * _err(q), true)
	st = "rali"
	st_t = 0.0
	if ball != null and kind != "tenis":
		desvio = ball.position - tr[0]
	last_name[i] = sk
	last_t[i] = t
	_count(sk)
	last_v[i] = speed_kmh
	if lado(i) == 0:
		_spin_note()
	if i == 0:
		if kind == "tenis":
			nota = _nota(q, atraso)
		elif q > 0.9:
			hud.pop("SAQUE PERFEITO!", Hud.GOLD, Vector2(hud.W * 0.5, hud.H * 0.3))
	F[i]["sta"] = maxf(0.0, float(F[i]["sta"]) - float(sp.get("cost", 1.0)))
	press_t = -9.0
	F[rcv_i]["q_in"] = q * (0.75 if sk in ["s_seguro", "s_curto", "s_lob"] else 1.0)
	F[rcv_i]["heat"] = float(sp.get("heat", 0.15)) * clampf(q * 1.3, 0.3, 1.0)
	_launch_end(sp, q)
	if dup != null:
		dup.after_hit(i, sk)
	slow = float(c["slow"]) * byd(0.86, 1.0, 1.1)
	note("saque %d %s q=%.2f %s ih=%d bn=%s n=%d" % [i, sk, q, fate, ih, bn.slice(0, 3), tr.size()])


func _hit_point(i: int) -> Vector3:
	var f: Dictionary = F[i]
	var p: Vector3 = f["p"]
	var s := _sgn(i) if kind != "squash" else 1.0
	if st == "saque":
		var b: Tenista = f["corpo"]
		var h := Golpe.contato(b.nome_saque(), b.k())
		return p + Vector3(-h.x * _face(i), h.y, -h.z * s)
	return tr[ih]


func _rally(_dt: float) -> void:
	var j := rcv
	var k := int(tb / DT)
	while snd_i < snd.size() and k >= int(snd[snd_i][0]):
		Sfx.play(str(snd[snd_i][1]), float(snd[snd_i][2]), float(snd[snd_i][3]))
		snd_i += 1
	if fate != "" and k >= fate_k:
		_fault()
		return
	# quiques
	while nb < bn.size() and k >= int(bn[nb]):
		nb += 1
		if nb <= 2 and kind != "badminton":
			Sfx.play("mesa2" if kind == "mesa" else "quique", 0.6 if nb == 1 else 0.3)
		if nb == 1:
			if fate != "":
				continue
			_bounce1()
			if st != "rali":
				return
			if kind == "badminton":
				_point(lado(hitter), "")
				return
		elif nb == 2 and fate == "":
			_point(lado(hitter), "")
			return
	if k >= tr.size() - 1:
		# a trajetória acabou sem ninguém bater
		if nb >= 1:
			_point(lado(hitter), "")
		else:
			_point(1 - lado(hitter), "FORA")
		return
	if ih < 0 or fate != "":
		return
	var th := ih * DT
	var f: Dictionary = F[j]
	var tau := th - tb
	if kind == "tenis":
		_rally_tenis(j, tau)
		return
	# o golpe se arma sozinho; o botão já apertado (ou a escolha do rival) muda o gesto enquanto há tempo
	var b: Tenista = f["corpo"]
	if tau > 0.09 and not missed:
		if j != 0 and (f["escolha"] as Array).is_empty() and tau < 0.42:
			f["escolha"] = _ai_choice(j, tr[ih], clampf(0.45 + 0.36 * nivel(j), 0.0, 1.0), nivel(j))
		var btn := press_k if press_t > 0.0 else ""
		if j != 0:
			btn = str(f["escolha"][0]) if not (f["escolha"] as Array).is_empty() else ""
		b.arma(b.qual(tr[ih], f["side"], f["voleio"], btn))
	if j == 0:
		ring_u = 1.0 - tau / 0.62
		var heat := float(f.get("heat", 0.0))
		var w := byd(0.26, 0.20, 0.16) * ease_k() * (1.0 - 0.35 * heat)
		var e := press_t - (t + tau)          # erro do aperto em relação à hora certa
		if tau <= 0.0 and press_t > t - 0.9 and absf(e) <= w:
			_strike(0, 1.0 - clampf((absf(e) - 0.035) / w, 0.0, 1.0), press_k, press_d)
		elif tau < -w and not missed:
			missed = true
			b.bate(tr[ih])
			note("jogador não bateu: aperto %.2f s antes, bola em %s, jogador em %s" % [t - press_t, tr[ih], f["p"]])
	elif tau <= 0.0:
		_ai_strike(j)


## Tênis: o golpe é armado cedo e a hora vem de soltar o botão. Um toque seco também vale, contado na hora do toque.
func _rally_tenis(j: int, tau: float) -> void:
	var f: Dictionary = F[j]
	var b: Tenista = f["corpo"]
	var hp := tr[ih]
	var fp: Vector3 = f["p"]
	var btn := ""
	var longe := maxf(0.0, absf(fp.x - _want_x(j)) - float(c["run"]) * 0.8 * maxf(tau, 0.0))
	if j != 0:
		if (f["escolha"] as Array).is_empty() and tau < 0.50:
			f["escolha"] = _ai_choice(j, hp, clampf(0.45 + 0.36 * nivel(j), 0.0, 1.0), nivel(j))
		if not (f["escolha"] as Array).is_empty():
			btn = str(f["escolha"][0])
	elif press_t > 0.0:
		btn = press_k
	if not missed and tau > 0.10:
		b.arma(b.qual(hp, f["side"], f["voleio"], btn, longe))
	if j != 0:
		slow = float(c["slow"]) * byd(0.86, 1.0, 1.1)
		if tau <= 0.0:
			_ai_strike(j)
		return
	ring_u = 1.0 - tau / 0.62
	if missed:
		return
	var w := byd(0.26, 0.20, 0.16) * ease_k() * (1.0 - 0.35 * float(f.get("heat", 0.0)))
	var tem := press_t > 0.0
	var solto := tem and solta_t >= press_t
	carga = clampf(((solta_t if solto else t) - press_t - 0.15) / 0.55, 0.0, 1.0) if tem else 0.0
	# segurou para armar: vale a hora em que soltou; toque seco: a hora do toque
	var quando := (solta_t if solta_t - press_t > 0.18 else press_t) if solto else (t if carga > 0.0 else press_t)
	# na hora da bola o tempo estica um pouco para quem ainda não soltou o golpe
	slow = float(c["slow"]) * byd(0.86, 1.0, 1.1) * (0.45 if tau < 0.02 and not solto else 1.0)
	if tau > 0.0:
		return
	atraso = quando - (t + tau)
	var e := absf(atraso)
	if solto or tem and carga <= 0.0:
		# cedo demais ainda sai um golpe, só que de defesa
		_strike(0, maxf(0.16, 1.0 - clampf((e - 0.035) / w, 0.0, 1.0)), press_k, press_d)
	elif tau < -TARDE * ease_k():
		if tem:
			_strike(0, 0.16, press_k, press_d)
			return
		missed = true
		b.bate(hp)
		note("jogador não bateu: aperto %.2f s antes, bola em %s, jogador em %s" % [t - press_t, hp, fp])


## Erro decidido na batida: rede, lata, parede acima da linha.
func _fault() -> void:
	var why: String = FATE_TXT[fate]
	stat["erro"][lado(hitter)] += 1
	if kind == "tenis" and rally == 1 and srv_n == 1:
		_first_fault("NA REDE")
		return
	if kind == "tenis" and rally == 1:
		why = "DUPLA FALTA"
	_point(1 - lado(hitter), why)


func _first_fault(why: String) -> void:
	st = "falta"
	st_t = 0.0
	slow = 1.0
	spot.visible = false
	stat["falta"][lado(hitter)] += 1
	hud.pop("FALTA · " + why, Hud.WHITE, Vector2(hud.W * 0.5, hud.H * 0.34), 1.1)
	note("falta no primeiro saque (%s)" % why)


func _bounce1() -> void:
	var p := tr[mini(int(bn[0]), tr.size() - 1)]
	var s := _sgn(hitter)
	var ok := true
	var m := 1.0
	match kind:
		"tenis":
			var mx := float(c["hw"]) - absf(p.x)
			var mz := 11.885 - absf(p.z)
			if rally == 1:
				mx = minf(4.115 - p.x * srv_box, p.x * srv_box)
				mz = 6.40 - absf(p.z)
			m = minf(mx, mz) + 0.035
			ok = p.z * s < 0.0 and m >= 0.0
			if draw_anim and venue.has("quadra"):
				var kq := clampi(int(bn[0]), 1, tr.size() - 1)
				(venue["quadra"] as QuadraCentral).quique(p, (tr[kq] - tr[kq - 1]) / DT)
				if poeira != null:
					Fx.at(poeira, p + Vector3.UP * 0.02, Vector3(0, 1, -0.5 * s).normalized())
			mark.position = Vector3(p.x, 0.016, p.z)
			mark.scale = Vector3(0.05, 0.04, 0.07)
			mark.visible = true
			var call := ok
			# o juiz de linha pode errar a bola que pega na linha
			if ok and m < 0.10 and not (_cord and rally == 1) and rng.randf() < 0.28:
				call = false
			if not call:
				chal = {"m": m, "in": ok, "serve": rally == 1, "first": rally == 1 and srv_n == 1, "by": lado(hitter), "p": p}
			ok = call
		"mesa":
			ok = p.y > 0.6 and p.z * s < 0.0
			if rally == 1 and srv_box != 0.0:
				ok = ok and p.x * srv_box > -0.01
		"badminton":
			ok = absf(p.x) <= float(c["hw"]) + 0.04 and absf(p.z) <= 6.7 + 0.04 and p.z * s < 0.0
			if rally == 1:
				ok = ok and p.x * srv_box >= -0.04 and absf(p.z) >= 1.98 - 0.04 and (dup == null or absf(p.z) <= 5.94 + 0.04)
		"squash":
			if rally == 1:
				ok = p.z > -4.26 - 0.03 and p.x * srv_box > -0.03
	if ok:
		if _cord and rally == 1 and kind in ["mesa", "tenis"]:
			# O saque valeu, mas tocou a fita. Repetir o mesmo saque,
			# inclusive se já for a segunda tentativa.
			stat["let"] += 1
			st = "pausa"
			st_t = 1.05
			slow = 1.0
			spot.visible = false
			hud.pop("LET · REPETE O SAQUE", Hud.WHITE, Vector2(hud.W * 0.5, hud.H * 0.34), 1.25)
		return
	stat["erro"][lado(hitter)] += 1
	if kind == "tenis" and rally == 1:
		if srv_n == 1:
			_first_fault("FORA")
		else:
			_point(1 - lado(hitter), "DUPLA FALTA")
	elif rally == 1 and (kind in ["badminton", "squash"] or srv_box != 0.0):
		_point(1 - lado(hitter), "FALTA NO SAQUE")
	else:
		_point(1 - lado(hitter), "FORA")


# ------------------------------------------------------------------ golpes

## Nome do golpe pelo botão e pela situação (altura da bola, bola curta, voleio).
func _pick(i: int, btn: String, dir: Vector2, hp: Vector3) -> String:
	match kind:
		"tenis":
			var volley := bn.is_empty() or ih < int(bn[0])
			if volley:
				if btn == "y":
					return "lob"
				if btn == "b":
					return "voleio_curto"
				return "smash" if hp.y > 2.0 else "voleio"
			if btn == "x":
				return "smash" if hp.y > 2.1 else "chapada"
			if btn == "b":
				return "deixada" if dir.y < -0.4 else "slice"
			return "lob" if btn == "y" else "top"
		"mesa":
			if btn == "x":
				if hp.y > TY + 0.42:
					return "smash"
				return "flick" if absf(hp.z) < 1.37 else "loop"
			return {"a": "drive", "b": "cortada", "y": "lateral"}.get(btn, "drive")
		"badminton":
			var high := hp.y >= 1.85
			if btn == "x":
				return "smash" if high else "drive"
			if btn == "b" or btn == "y":
				return "drop" if high or absf(hp.z) > 3.2 else "net"
			return "clear" if high else "lift"
		_:
			return {"a": "drive", "x": "kill", "b": "drop", "y": "lob", "r": "boast"}.get(btn, "drive")
	return "drive"


## Conforto da batida: altura e lugar da bola pesam na qualidade.
func _comfort(sk: String, hp: Vector3) -> float:
	match kind:
		"tenis":
			if sk in ["voleio", "voleio_curto", "smash", "lob"]:
				return 1.0
			if hp.y > 1.55:
				return 0.82 if sk == "chapada" else 0.92
			if hp.y < 0.42:
				return 0.74 if sk == "chapada" else (0.88 if sk == "top" else 1.0)
		"badminton":
			if sk == "smash":
				return 1.0 if hp.y >= 2.3 else 0.84
			if sk == "drive" and hp.y < 1.0:
				return 0.68
			if sk == "net" and hp.y < 0.55:
				return 0.82
			if sk == "drop" and hp.y < 1.85:
				return 0.8
		"squash":
			var k := 1.0
			if absf(hp.x) > 2.95:
				k *= 0.72
			elif absf(hp.x) > 2.75:
				k *= 0.88
			if hp.z > -0.9:
				k *= 0.82
			if sk == "kill" and hp.y < 0.35:
				k *= 0.85
			return k
	return 1.0


func _strike(i: int, q: float, btn: String, dir: Vector2) -> void:
	var f: Dictionary = F[i]
	var fp: Vector3 = f["p"]
	var dist := absf(fp.x - _want_x(i)) + (0.5 if kind != "tenis" else 0.8) * maxf(0.0, absf(fp.z - _want_z(i)) - 0.4)
	if i == 0:
		var rc := float(c["reach"]) * byd(1.15, 1.0, 0.9) * (1.0 - 0.4 * float(f.get("heat", 0.0)))
		if dist > rc * 0.95:
			missed = true
			note("jogador não chegou: faltou %.2f m, bola em %s, jogador em %s" % [dist, tr[ih], fp])
			hud.pop("NÃO CHEGOU", Hud.CORAL, Vector2(hud.W * 0.5, hud.H * 0.32))
			press_t = -9.0
			return
		q *= 1.0 - 0.55 * smoothstep(rc * 0.45, rc, dist)
	var hp := tr[ih]
	var s := _sgn(i)
	var hw := float(c["hw"])
	var hl := float(c["hl"])
	var sk := _pick(i, btn, dir, hp)
	var sp: Dictionary = (K[kind][sk] as Dictionary).duplicate()
	q *= _comfort(sk, hp) * lerpf(0.80, 1.0, float(f["sta"]) / 100.0) * (1.0 - 0.22 * float(f.get("heat", 0.0)) if i == 0 else 1.0)
	# golpe mal batido sai frouxo: mais curto e mais no meio
	var loose := lerpf(0.72, 1.0, clampf(q * 1.25, 0.0, 1.0))
	q = clampf(q * _mao(i, sk), 0.0, 1.0)
	if i != 0:
		q *= _weak_k(hp, f)
	var bias := 0.0
	var side := 0.0
	var L := Vector3.ZERO
	var txt := ""
	match kind:
		"mesa":
			# o efeito que chega muda o que sai da raquete
			var s_in := spin_now.x
			var cb: float = {"drive": 0.35, "loop": 0.95 if q > 0.45 else 0.5, "smash": 0.1, "flick": 0.55, "cortada": 1.0, "lateral": 0.6}[sk]
			var ct: float = {"drive": 0.9, "loop": 0.8, "smash": 0.75, "flick": 0.8, "cortada": 0.15, "lateral": 0.6}[sk]
			var deep := float(sp["deep"])
			if sk == "cortada" and dir.y > 0.4:
				deep = 0.80
			if s_in < -0.3:
				bias = -0.17 * absf(s_in) * (1.0 - cb)
				if bias < -0.06:
					txt = "A CORTADA PUXOU PARA BAIXO"
			elif s_in > 0.3:
				bias = 0.22 * s_in * (1.0 - ct)
				deep += 0.30 * s_in * (1.0 - ct)
				if bias > 0.08:
					txt = "O TOPSPIN FEZ A BOLA SUBIR"
			side = float(sp.get("side", 0.0)) * (signf(dir.x) if absf(dir.x) > 0.3 else (1.0 if rng.randf() < 0.5 else -1.0))
			L = Vector3(clampf(dir.x * 0.82, -0.92, 0.92) * hw + spin_now.y * 0.34 * hw, TY, -s * deep * hl)
			L += Vector3(rng.randfn(0, 1) * float(sp["sx"]), 0, -s * rng.randfn(0.15, 1) * float(sp["sz"])) * _err(q)
			_launch_begin(i)
			_ballistic(hp, L, sp, q, bias, side)
			spin_now = Vector2(float(sp["spin"]) * (0.6 + 0.4 * q), side)
		"tenis":
			var deep := float(sp["deep"]) + (dir.y * 0.08 if sk in ["top", "chapada", "slice", "voleio", "lob"] else 0.0)
			if not sk in ["deixada", "voleio_curto"]:
				deep *= loose
				# golpe armado com o botão segurado sai mais pesado e gasta mais
				var peso := carga if i == 0 else 0.35 * nivel(i)
				if sp.has("v"):
					sp["v"] = float(sp["v"]) * (1.0 + 0.13 * peso)
				sp["sx"] = float(sp["sx"]) * (1.0 + 0.10 * peso)
				sp["cost"] = float(sp["cost"]) + 1.1 * peso
			L = Vector3(clampf(dir.x * 0.84, -0.94, 0.94) * hw, 0, -s * deep * hl)
			L += Vector3(rng.randfn(0, 1) * float(sp["sx"]), 0, -s * rng.randfn(0.15, 1) * float(sp["sz"])) * _err(q)
			_launch_begin(i)
			_ballistic(hp, L, sp, q)
			spin_now = Vector2(float(sp["spin"]), 0)
		"badminton":
			var deep := float(sp["deep"]) + (dir.y * 0.05 if sk in ["clear", "lift", "drive"] else 0.0)
			if sk in ["clear", "lift"]:
				deep *= loose
			L = Vector3(clampf(dir.x * 0.84, -0.94, 0.94) * hw, 0, -s * deep * hl)
			L += Vector3(rng.randfn(0, 1) * float(sp["sx"]), 0, -s * rng.randfn(0.15, 1) * float(sp["sz"])) * _err(q)
			_launch_begin(i)
			_shuttle(hp, L, sp, q)
		"squash":
			var sd := signf(dir.x) if absf(dir.x) > 0.3 else (signf(hp.x) if absf(hp.x) > 0.05 else 1.0)
			var fw := 0.0
			if sk == "boast":
				fw = signf(hp.x) if absf(hp.x) > 0.05 else sd
				sd = -fw
			elif sk == "drive" and sd != signf(hp.x):
				sk = "cruzada"
				sp["n"] = "CRUZADA"
			L = Vector3(sd * float(sp["lx"]) * (loose if sk in ["drive", "cruzada", "lob"] else 1.0), 0, float(sp["lz"]))
			L += Vector3(rng.randfn(0, 1) * float(sp["sx"]), 0, rng.randfn(0, 1) * float(sp["sz"])) * _err(q)
			L.x = clampf(L.x, -3.12, 3.12)
			L.z = clampf(L.z, -9.3, -0.25)
			_launch_begin(i)
			_squash(hp, L, float(sp["wy"]) + rng.randfn(0.04, 1) * float(sp["sn"]) * _err(q), false, fw)
	last_v[i] = speed_kmh
	if lado(i) == 0:
		_spin_note()
	if i == 0:
		if kind == "tenis":
			nota = _nota(1.0 - clampf((absf(atraso) - 0.035) / 0.2, 0.0, 1.0), atraso)
		elif q > 0.88:
			hud.pop("PERFEITO!", Hud.GOLD, Vector2(hud.W * 0.5, hud.H * 0.32), 0.9)
		elif txt != "" and fate == "rede":
			hud.pop(txt, Hud.WHITE, Vector2(hud.W * 0.5, hud.H * 0.42), 0.8)
	# finta do badminton: o rival sai atrasado
	for o in F.size():
		if lado(o) != lado(i):
			F[o]["late"] = 0.22 if kind == "badminton" and btn == "y" else 0.0
	if lado(i) == 0 and fate.is_empty() and not bn.is_empty() and int(bn[0]) < tr.size():
		var reacted := _observe_shot(tr[bn[0]], sk, lv())
		for o in range(1, F.size(), 2):
			F[o]["late"] = float(F[o]["late"]) + reacted
	if i == 1:
		f["lazy"] = rng.randf() > 0.5 + 0.5 * lv() * _run_k(f)
	for o in F.size():
		if lado(o) != lado(i):
			F[o]["q_in"] = q * (1.15 if float(sp.get("cost", 2.0)) >= 4.0 else 1.0)
			F[o]["heat"] = float(sp.get("heat", 0.15)) * clampf(q * 1.3, 0.3, 1.0)
	(f["corpo"] as Tenista).bate(hp)
	rally += 1
	max_rally = maxi(max_rally, rally)
	f["sta"] = maxf(0.0, float(f["sta"]) - float(sp.get("cost", 2.0)) * float(c["drain"]) * (2.0 - Atributos.k(ficha(i), "resistencia", 0.15)) * (1.5 if f.get("weak", "") == "folego" else 1.0))
	last_name[i] = sk
	last_t[i] = t
	_count(sk)
	if OS.has_environment("RASTRO2"):
		print("    %d %s q=%.2f de %s para %s voo %.2f s ih=%d fate=%s" % [i, sk, q, hp, tr[mini(int(bn[0]) if not bn.is_empty() else 0, tr.size() - 1)], (float(bn[0]) if not bn.is_empty() else 0.0) * DT, ih, fate])
	desvio = ball.position - hp if st == "rali" and ball != null else Vector3.ZERO
	# quem já segura o botão quando o outro bate começa a armar dali
	press_t = t if kind == "tenis" and lado(i) == 1 and press_k != "" and Ctl.held(press_k) else -9.0
	solta_t = -9.0
	carga = 0.0
	ring_u = -1.0
	blocked = [0.0, 0.0]
	if rally % 8 == 0:
		cheer(0.4)
	_launch_end(sp, q)
	if dup != null:
		dup.after_hit(i, sk)


## Em ponto de quebra ou de set, conservar uma vantagem e procurar
## uma virada são decisões diferentes. O tempo do saque não muda.
func _read_score() -> void:
	var target := fmt_n
	if kind == "tenis":
		target = (7 if regulation or fmt_n == 0 else 5) if tiebreak else 4
	var best := maxi(pts2[0], pts2[1])
	var remaining := 1.0 - float(best) / maxi(1, target - 1)
	var margin := float(pts2[1] - pts2[0]) / (1.0 if kind == "tenis" else 2.0)
	reader.situation(margin, remaining, best >= target - 1)


## O rival guarda até seis devoluções. A previsão que vale nesta batida é a
## anterior. Variar a direção pega o rival no contrapé, sem alterar seu alcance.
func _observe_shot(landing: Vector3, sk: String, skill: float) -> float:
	var hw := float(c["hw"])
	var hl := float(c["hl"])
	if absf(landing.x) > hw or absf(landing.z) > hl or landing.z > 0.0 or landing.y < TY:
		return 0.0
	var depth := 1.0 + landing.z / hl if kind == "squash" else -landing.z / hl
	var zone := Vector2(landing.x / hw, clampf((depth - 0.54) * 2.5, -1.0, 1.0))
	var guess := Vector2(guard_zone.x, -guard_zone.y).normalized()
	var delay := -guess.dot(zone) * lerpf(0.018, 0.053, skill)
	# A memória mais longa regula quanto o rival se compromete. Mudar
	# de lado repentinamente pune a aposta feita na bola anterior.
	var belief := Vector2(reader.bias("right", "left", "side"), reader.bias("deep", "short", "length"))
	delay *= 1.0 + 0.38 * belief.length() - 0.25 * reader.nerves()
	reader.saw("center" if absf(zone.x) < 0.30 else ("right" if zone.x > 0.0 else "left"), "side")
	reader.saw("middle" if absf(zone.y) < 0.35 else ("deep" if zone.y > 0.0 else "short"), "length")
	reader.saw(sk, "shot")
	shot_map.append(zone)
	shot_types.append(sk)
	if shot_map.size() > 6:
		shot_map.pop_front()
		shot_types.pop_front()
	guard_zone = Vector2.ZERO
	read_hint = ""
	if shot_map.size() >= 3:
		var mean := Vector2.ZERO
		var total := 0.0
		for n in shot_map.size():
			mean += shot_map[n] * float(n + 1)
			total += n + 1
		mean /= total
		var repeated := shot_types.count(sk) >= ceili(shot_types.size() * 0.66)
		var k := lerpf(0.48, 1.0, skill) * (1.10 if style == "defensivo" else 1.0)
		k *= 0.90 + 0.28 * reader.expects(sk, "shot") - 0.12 * reader.nerves()
		if absf(mean.x) > 0.35:
			guard_zone.x = mean.x * hw * 0.39 * k
			read_hint = "Rival cobre a direita" if mean.x > 0.0 else "Rival cobre a esquerda"
		if absf(mean.y) > 0.48 and repeated:
			guard_zone.y = -mean.y * hl * (0.14 if mean.y < 0.0 else 0.07) * k
			if read_hint.is_empty():
				read_hint = "Rival espera bola curta" if mean.y < 0.0 else "Rival recua para o fundo"
	return clampf(delay, -0.055, 0.075)


func _count(sk: String) -> void:
	if dup != null:
		var q: Dictionary = stat.get("quem", {})
		q[hitter] = int(q.get(hitter, 0)) + 1
		stat["quem"] = q
	stat["golpes"][sk] = int(stat["golpes"].get(sk, 0)) + 1


func _spin_note() -> void:
	if kind != "mesa":
		return
	spin_hist.append("lado" if absf(spin_now.y) > 0.5 else ("top" if spin_now.x > 0.6 else ("corte" if spin_now.x < -0.6 else "")))
	if spin_hist.size() > 4:
		spin_hist.pop_front()


## Ponto fraco do rival: backhand, bola curta, bola alta.
func _weak_k(hp: Vector3, f: Dictionary) -> float:
	match str(f.get("weak", weak)):
		"esquerda":
			if float(f["side"]) < 0.0:
				return 0.78
		"curta":
			var near := absf(hp.z) < float(c["hl"]) * 0.42 if kind != "squash" else hp.z < -7.4
			if near:
				return 0.76
		"alta":
			var high := hp.y > (1.45 if kind == "tenis" else (TY + 0.40 if kind == "mesa" else 2.3))
			if kind == "squash":
				high = hp.z > -1.6
			if kind == "badminton":
				high = high and absf(hp.z) > 5.2
			if high:
				return 0.78
	return 1.0


# ------------------------------------------------------------------ adversário

func _ai_serve(j := 1) -> Array:
	var style := str(F[j].get("style", "completo"))
	var r := rng.randf()
	var dx := rng.randf_range(-1.0, 1.0)
	var risk := _risk_shift(j)
	match kind:
		"tenis":
			if srv_n == 2:
				return ["y" if r < 0.7 else "a", Vector2(dx * 0.5, 0)]
			var px := (0.5 if style == "sacador" else (0.35 if style == "agressivo" else 0.2)) + risk
			return ["x" if r < px else ("b" if r < px + 0.25 else ("y" if r < 0.9 else "a")), Vector2(signf(dx) if absf(dx) > 0.3 else 0.0, 0)]
		"mesa":
			return [["a", "x", "b", "b", "y"][rng.randi() % 5], Vector2(dx, rng.randf_range(-1, 1))]
		"badminton":
			return ["x" if r < (0.35 if style == "agressivo" else 0.2) + risk else "a", Vector2(dx, 0)]
	return ["x" if r < 0.35 + risk else "a", Vector2(dx, 0)]


func _risk_shift(j := 1) -> float:
	var reader: Rival = F[j]["reader"] if j < F.size() else self.reader
	return clampf(0.13 * reader.urgency + 0.10 * (reader.trait_of("risco") - 0.5) - 0.07 * reader.nerves(), -0.15, 0.15)


func _ai_strike(j := 1) -> void:
	var f: Dictionary = F[j]
	var L := nivel(j)
	var style := str(f.get("style", "completo"))
	var fp: Vector3 = f["p"]
	var d := absf(fp.x - _want_x(j)) + 0.5 * absf(fp.z - _want_z(j))
	var hp := tr[ih]
	# deixa passar a peteca (ou o voleio) que vai sair
	if not bn.is_empty() and ih < int(bn[0]) and kind in ["badminton", "tenis"]:
		var lp := tr[mini(int(bn[0]), tr.size() - 1)]
		var outby := maxf(absf(lp.x) - float(c["hw"]), absf(lp.z) - float(c["hl"]))
		if outby > 0.25 and rng.randf() < 0.45 + 0.45 * L:
			ih = -1
			return
	if d > float(c["reach"]) * 0.8 * (1.0 - 0.4 * float(f.get("heat", 0.0))):
		# squash: se o jogador fechou o caminho, pede let
		if kind == "squash" and blocked[1] > 0.25 and let_ask < 0:
			_let(1)
		missed = true
		ih = -1
		(f["corpo"] as Tenista).bate(hp)
		return
	var press := clampf(d / float(c["reach"]) * 0.55 + (float(f.get("q_in", 0.5)) - 0.5) * 0.35, 0.0, 1.0)
	var mu := 0.50 + 0.36 * L - press * 0.30 - float(f.get("heat", 0.0)) * 0.30 - maxf(0.0, rally - 9.0) * (0.02 if style == "sacador" else 0.011)
	mu += {"defensivo": 0.05, "agressivo": -0.04}.get(style, 0.0)
	mu -= {"squash": 0.0, "badminton": 0.04, "tenis": -0.06}.get(kind, 0.0)
	if kind == "mesa":
		mu += 0.025 * minf(float(streak[lado(j)]), 4.0)
	if lado(j) == 1:
		mu *= byd(0.92, 1.0, 1.06)
	var q := clampf(rng.randfn(mu, 0.14), 0.04, 1.0)
	var a: Array = _ai_choice(j, hp, q, L) if (f["escolha"] as Array).is_empty() else f["escolha"]
	_strike(j, q, a[0], a[1])


## Botão e direção que a IA escolhe, pelas mesmas regras do jogador.
func _ai_choice(j: int, hp: Vector3, q: float, L: float) -> Array:
	if dup != null:
		return dup.escolhe(j, hp, q, L)
	var f: Dictionary = F[1]
	var pp: Vector3 = F[0]["p"]
	var r := rng.randf()
	var agg := {"agressivo": 0.22, "sacador": 0.10, "defensivo": -0.12}.get(style, 0.0) as float
	agg += _risk_shift()
	var weak_in := float(f.get("q_in", 1.0)) < 0.5
	# longe do jogador (na tela, o lado para onde mirar)
	var away_x := -signf(pp.x) if absf(pp.x) > 0.15 * float(c["hw"]) else (1.0 if rng.randf() < 0.5 else -1.0)
	var dx := away_x * rng.randf_range(0.45, 1.0) if rng.randf() < 0.40 + 0.5 * L else rng.randf_range(-0.8, 0.8)
	var btn := "a"
	var dy := 0.0
	match kind:
		"tenis":
			var volley := bn.is_empty() or ih < int(bn[0])
			if volley:
				btn = "b" if r < 0.2 and pp.z > 11.0 else "a"
				f["posz"] = 1
			elif absf(pp.z) < 6.5:
				# jogador na rede: lob ou passada
				btn = "y" if r < 0.42 else "x"
				dx = (1.0 if rng.randf() < 0.5 else -1.0) * rng.randf_range(0.8, 1.0) if btn == "x" else dx
			elif weak_in or absf(hp.z) < 7.0:
				btn = "x" if r < 0.6 + agg else "a"
				if style in ["agressivo", "sacador"] and r < 0.45:
					f["posz"] = 1
			elif pp.z > 13.4 and r < 0.10 + (0.06 if style == "defensivo" else 0.0):
				btn = "b"
				dy = -1.0
			elif r < 0.20 + agg:
				btn = "x"
			elif r < 0.40 + agg * 0.5:
				btn = "b"
			elif r > 0.96:
				btn = "y"
			if not volley and int(f["posz"]) > 0 and btn == "a" and r > 0.5:
				f["posz"] = 0
		"mesa":
			# leitura do efeito: pior quando o jogador varia
			var varied: bool = spin_hist.size() >= 2 and spin_hist[-1] != spin_hist[-2]
			var read := rng.randf() < lerpf(0.52 + 0.42 * L, reader.read(0.85), 0.28) - (0.16 if varied else 0.0)
			var s_in := spin_now.x if read else -spin_now.x
			if hp.y > TY + 0.42:
				btn = "x"
			elif s_in < -0.5:
				btn = "x" if r < 0.34 + agg and q > 0.5 else "b"
				dy = 1.0 if btn == "b" and r > 0.7 else 0.0
			elif s_in > 0.5:
				btn = "x" if r < 0.32 + agg else "a"
			else:
				btn = "x" if r < 0.30 + agg else ("b" if r < 0.52 else ("y" if r < 0.66 else "a"))
			if read and absf(spin_now.y) > 0.5:
				dx = clampf(dx - spin_now.y * 0.4, -1, 1)
			f["posz"] = 1 if style == "agressivo" else (-1 if style == "defensivo" and r < 0.5 else 0)
		"badminton":
			var high := hp.y >= 1.85
			if high:
				if (weak_in or absf(hp.z) < 4.4) and r < 0.62 + agg:
					btn = "x"
				elif pp.z < 3.0:
					btn = "a"
				elif pp.z > 4.6 and r < 0.6:
					btn = "b"
				else:
					btn = "x" if r < 0.22 + agg else ("b" if r < 0.52 else "a")
			elif absf(hp.z) < 2.6:
				btn = "b" if r < (0.5 if pp.z > 3.0 else 0.25) else "a"
			else:
				btn = "x" if r < 0.28 + agg and hp.y > 1.0 else "a"
		"squash":
			var front := hp.z < -5.2
			var behind := pp.z > hp.z + 0.6            # jogador atrás da bola
			var away_side := -signf(pp.x - hp.x) if absf(pp.x - hp.x) > 0.4 else signf(hp.x)
			dx = away_side
			if q < 0.38 and r < 0.5:
				btn = "y"
			elif front and behind and r < 0.50 + agg:
				btn = "b" if r < 0.3 else "x"
			elif hp.z > -2.4 and absf(hp.x) > 2.3 and r < 0.22:
				btn = "r"
			elif r < 0.12 + agg * 0.5:
				btn = "x"
			elif r < 0.22 and not behind:
				btn = "b"
			else:
				btn = "a"
	# Um rival que leu a sequência varia o comprimento da resposta.
	# Quem chega desequilibrado mantém a escolha de segurança.
	var pattern := absf(reader.bias("deep", "short", "length"))
	if q > 0.54 and r < 0.22 + 0.25 * L + 0.24 * pattern and guard_zone.y != 0.0:
		var short_in := guard_zone.y > 0.0
		match kind:
			"tenis":
				if pp.z > 11.5 and not short_in and hp.y < 1.65:
					btn = "b"
					dy = -1.0
				elif short_in and pp.z < 6.0:
					btn = "y"
			"mesa":
				if short_in and absf(hp.z) < 1.37:
					btn = "x"
				elif not short_in and hp.y < TY + 0.35:
					btn = "b"
					dy = 0.0
			"badminton": btn = "a" if short_in or pp.z < 3.0 else "b"
			"squash": btn = "a" if short_in or pp.z < -5.2 else "b"
	return [btn, Vector2(dx, dy)]


# ------------------------------------------------------------------ pontos, games e sets

func _point(w: int, why: String) -> void:
	if st != "rali":
		return
	st = "ponto"
	st_t = 0.0
	slow = 1.0
	spot.visible = false
	pts2[w] += 1
	for i in 2:
		for a: Athlete in (home if i == 0 else away):
			a.feel("garra" if i == w else "frustrado", 0.8, 1.5)
	streak[w] += 1
	streak[1 - w] = 0
	stat["pts"] += 1
	stat["ral"] += rally
	var txt := why
	if txt == "":
		stat["win"][w] += 1
		if rally == 1 and w == server:
			txt = "ACE!"
			stat["ace"][w] += 1
		else:
			txt = "PONTO!" if w == 0 else ("PONTO DELE" if foe_p()["sexo"] == "m" else "PONTO DELA")
	note("ponto %d (%s) rali %d placar %s %s ultimo %d %s" % [w, txt, rally, pts2, games, hitter, last_name[hitter]])
	hud.pop(txt, Hud.GOLD if w == 0 else Hud.CORAL, Vector2(hud.W * 0.5, hud.H * 0.34), 1.5)
	cheer(clampf(0.35 + rally * 0.05, 0.3, 1.0))
	set_meta("vencedor", w)
	remove_meta("reagiu")
	if kind == "tenis" and draw_anim:
		_kid_call()


## Cada ponto tem o tamanho dele: troca longa, ace e sequência fazem o vencedor fechar o punho a caminho da marca; os outros
## só merecem um aceno de cabeça. Quem perde olha para baixo, ou reclama consigo quando a troca foi longa.
func _reage_ponto(w: int) -> void:
	set_meta("reagiu", true)
	if not draw_anim:
		return
	var peso := clampf(0.25 + rally * 0.06 + 0.15 * (streak[w] - 1) + (0.3 if rally <= 1 and w == server else 0.0), 0.0, 1.0)
	for i in 2:
		for a: Athlete in (home if i == 0 else away):
			if peso < 0.55:
				Reage.leve(a, 0.4 if i == w else -0.4)
			elif i == w:
				Reage.leve(a, peso)
				a.emote_seq([["punho", 1.1, peso]])
			else:
				Reage.leve(a, -peso)
				a.emote_seq([["reclama" if str(a.info.get("traco", "")) in ["explosivo", "showman"] else "lamento", 1.2, 0.7]])


## Bola morta: espera, desafio eletrônico e segundo saque.
func _dead(_dt: float) -> void:
	var can := not chal.is_empty() and absf(float(chal["m"])) < 0.30
	if can:
		var by := int(chal["by"])
		if by == 0 and chal_left[0] > 0 and st_t < 2.0:
			if Ctl.hit("y"):
				_review(0)
				return
		elif by == 1 and chal_left[1] > 0 and st_t > 0.6:
			var p := 0.75 if bool(chal["in"]) else (0.10 if absf(float(chal["m"])) < 0.07 else 0.0)
			chal["ai"] = true
			if rng.randf() < p:
				_review(1)
				return
			chal = {}
	if st == "ponto" and st_t > 0.32 and not has_meta("reagiu"):
		_reage_ponto(int(get_meta("vencedor", server)))
	var wait := (0.95 if kind != "tenis" else 0.75) if st == "ponto" else (0.9 if kind != "tenis" else 0.55)
	if not chal.is_empty() and can and int(chal["by"]) == 0 and chal_left[0] > 0:
		wait = 2.0
	if st_t > wait:
		if st == "falta":
			srv_n = 2
			_new_point()
		else:
			_after_point()


func _review(who: int) -> void:
	review = chal.duplicate()
	review["who"] = who
	review["st"] = st
	chal = {}
	st = "revisao"
	st_t = 0.0
	stat["desafio"] += 1
	hud.clear_msgs()
	hud.say("DESAFIO ELETRÔNICO" if piso != "saibro" else "O JUIZ CONFERE A MARCA", name_of(P() if who == 0 else foe_p()), Hud.WHITE, 1.3)
	note("desafio de %d (bola %s por %.0f mm)" % [who, "boa" if bool(review["in"]) else "fora", absf(float(review["m"])) * 1000.0])


func _review_end() -> void:
	var who := int(review["who"])
	var by := int(review["by"])
	var good := bool(review["in"])
	var was_point: bool = str(review["st"]) == "ponto"
	var was_serve := bool(review["serve"])
	review = {}
	if not good:
		chal_left[who] -= 1
		hud.say("BOLA FORA", "desafio perdido · restam %d" % chal_left[who], Hud.CORAL, 1.4)
		st = "falta" if not was_point else "ponto"
		st_t = 0.6
		return
	hud.say("BOLA BOA", "a chamada foi corrigida", Hud.GOLD, 1.4)
	if was_point:
		pts2[1 - by] -= 1
		if was_serve:
			# saque bom chamado fora: repete o ponto no primeiro saque
			srv_n = 1
			st = "pausa"
			st_t = 1.2
			return
		pts2[by] += 1
		set_meta("vencedor", by)
		st = "ponto"
		st_t = 0.5
	else:
		srv_n = 1
		st = "pausa"
		st_t = 1.2


func _after_point() -> void:
	var w := int(get_meta("vencedor", 0))
	var a: int = pts2[0]
	var b: int = pts2[1]
	var game_over := false
	srv_n = 1
	for i in F.size():
		F[i]["sta"] = minf(100.0, float(F[i]["sta"]) + {"tenis": 8.0, "mesa": 5.0, "badminton": 4.0, "squash": 5.0}[kind])
	if kind == "tenis":
		if tiebreak:
			var to := 10 if super_tb else (7 if regulation or fmt_n == 0 else 5)
			game_over = maxi(a, b) >= to and absi(a - b) >= 2 or (not regulation and maxi(a, b) >= to + 2)
			if not game_over and (a + b) % 2 == 1:
				server = 1 - server
				if dup != null:
					dup.novo_saque()
		else:
			# sem vantagem: no 40 iguais o ponto seguinte decide o game
			var golden := not regulation and deuce_n >= 1
			if not regulation and a == b and a >= 3:
				deuce_n += 1
				hud.say("PONTO DECISIVO", "40 iguais: quem ganhar leva o game", Hud.GOLD, 1.4)
			game_over = maxi(a, b) >= 4 and (absi(a - b) >= 2 or golden)
		if game_over:
			var g := 0 if a > b else 1
			games[g] += 1
			pts2 = [0, 0]
			deuce_n = 0
			game_first = 1 - game_first
			server = game_first
			if dup != null:
				dup.novo_saque()
			for i in F.size():
				F[i]["sta"] = minf(100.0, float(F[i]["sta"]) + 18.0)
			var set_over: bool = tiebreak or (games[g] >= maxi(fmt_n,1) and (not regulation or games[g]-games[1-g] >= 2))
			if set_over:
				sets[g] += 1
				hist.append([a, b] if fmt_n == 0 or super_tb else [games[0], games[1]])
				hud.say("SET", "%s  %d a %d" % [name_of(P() if g == 0 else foe_p()), games[g], games[1 - g]], Hud.GOLD if g == 0 else Hud.CORAL, 1.8)
				tiebreak = false
				if sets[g] >= fmt_win:
					_end(g == 0)
					return
				games = [0, 0]
				if dup != null and regulation and sets[0] == sets[1]:
					super_tb = true
					tiebreak = true
					hud.say("DESEMPATE DA PARTIDA", "até 10 pontos, com 2 de diferença", Hud.GOLD, 1.8)
			elif fmt_n > 0 and games[0] == games[1] and games[0] == (fmt_n if regulation else fmt_n-1):
				tiebreak = true
				hud.say("TIE-BREAK", "até %d pontos, com 2 de diferença" % (7 if regulation else 5), Hud.GOLD, 1.8)
			else:
				hud.say("GAME", "%s  %d a %d" % [name_of(P() if g == 0 else foe_p()), games[0], games[1]], Hud.GOLD if g == 0 else Hud.CORAL, 1.5)
	else:
		game_over = maxi(a,b) >= fmt_n and absi(a-b) >= 2
		if regulation:
			game_over = game_over or (kind == "badminton" and maxi(a,b) >= int(Regulamento.r("badminton", "teto", 21)))
		else:
			game_over = game_over or maxi(a,b) >= fmt_n + (1 if kind == "squash" else 2)
		if kind == "mesa":
			var deuce := a >= fmt_n - 1 and b >= fmt_n - 1
			if deuce or (a + b) % 2 == 0:
				server = 1 - server
				if dup != null:
					dup.table_shift()
			if dup != null and not game_over and not dup.flipped and games[0] == fmt_win - 1 and games[1] == fmt_win - 1 and maxi(a, b) == (fmt_n >> 1):
				dup.table_flip()
				hud.say("TROCA DE LADO", "no game decisivo, quem recebe muda", Hud.WHITE, 1.3)
		else:
			if dup != null:
				dup.rally_won(w, server == w)
			if server == w:
				F[w]["box"] = int(F[w].get("box", 0)) + 1
			else:
				F[w]["box"] = 0
			server = w
		if game_over:
			var g := 0 if a > b else 1
			games[g] += 1
			hist.append([a, b])
			pts2 = [0, 0]
			streak = [0, 0]
			for i in F.size():
				F[i]["sta"] = minf(100.0, float(F[i]["sta"]) + 30.0)
				F[i]["box"] = 0
			if games[g] >= fmt_win:
				_end(g == 0)
				return
			if kind == "mesa":
				game_first = 1 - game_first
				server = game_first
				if dup != null:
					dup.table_next_game()
			hud.say("GAME", "%s  %d a %d em games" % [name_of(P() if g == 0 else foe_p()), games[0], games[1]], Hud.GOLD if g == 0 else Hud.CORAL, 1.8)
			st = "pausa"
			st_t = 0.6
			_board()
			return
	_new_point()


func _end(win: bool) -> void:
	st = "fim"
	_board()
	for k in 2:
		# os dois saem da guarda: um comemora, o outro engole a derrota até o cumprimento na rede
		for a: Athlete in (home if k == 0 else away):
			a.play("parado", {"blend": 0.35})
			a.celebrate(1 if (k == 0) == win else 2, 2, 0.7)
	for f: Dictionary in F:
		f["festa"] = true
	var parts: PackedStringArray = []
	for h: Array in hist:
		parts.append("%d-%d" % [h[0], h[1]])
	var txt := " ".join(parts)
	if hist.size() > 1:
		var x: Array = sets if kind == "tenis" else games
		txt = "%d a %d (%s)" % [x[0], x[1], txt]
	if OS.has_environment("DBG"):
		var n := maxi(1, int(stat["pts"]))
		print("PLACAR %s %s %s: %s | %d pontos, rali médio %.1f (maior %d), erros %s, bolas vencedoras %s, aces %s, faltas %s, let %d, desafios %d, deslizadas %d, fôlego %d/%d, rival %s/%s | %s" % [ev["id"], stage, "V" if win else "D", txt, n, float(stat["ral"]) / n, max_rally, stat["erro"], stat["win"], stat["ace"], stat["falta"], stat["let"], stat["desafio"], int(stat.get("desliza", 0)), int(F[0]["sta"]), int(F[1]["sta"]), style, weak, stat["golpes"]])
		if dup != null:
			print("DUPLA %s cortes %d, toques %s" % [ev["id"], dup.cortes, stat.get("quem", {})])
	max_rally = 0
	over(win, txt.replace("-", " a ") if hist.size() == 1 else txt)


# ------------------------------------------------------------------ let, tempo e pegadores

## Squash: pedido de let. Stroke se o rival estava na linha da bola até a parede da frente, let se só atrapalhou o
## caminho, e ponto perdido se não houve obstrução.
func _let(who: int) -> void:
	if st != "rali":
		return
	var o: Vector3 = F[1 - who]["p"]
	var me_p: Vector3 = F[who]["p"]
	var verdict := "nao"
	if ih >= 0 or blocked[who] > 0.12:
		var hp := tr[ih] if ih >= 0 else me_p
		var ahead := hp.z - o.z
		var in_line := ahead > 0.25 and absf(o.x - hp.x) < 0.55 + 0.38 * ahead and me_p.distance_to(Vector3(hp.x, 0, hp.z)) < 2.4
		verdict = "stroke" if in_line and blocked[who] > 0.2 else ("let" if blocked[who] > 0.12 else "nao")
	let_ask = who
	stat["let"] += 1
	note("pedido de let de %d: %s" % [who, verdict])
	match verdict:
		"stroke":
			_point(who, "STROKE!")
		"let":
			st = "pausa"
			st_t = 0.9
			slow = 1.0
			spot.visible = false
			hud.pop("LET · repete o ponto", Hud.WHITE, Vector2(hud.W * 0.5, hud.H * 0.34), 1.3)
		_:
			_point(1 - who, "SEM LET")


## Tênis de mesa: um pedido de tempo por partida, que esfria quem está embalado e devolve fôlego.
func _timeout(who: int) -> void:
	timeout_left[who] -= 1
	streak = [0, 0]
	F[who]["sta"] = minf(100.0, float(F[who]["sta"]) + 35.0)
	st = "pausa"
	st_t = 0.2
	hud.say("PEDIDO DE TEMPO", name_of(P() if who == 0 else foe_p()), Hud.WHITE, 1.8)
	note("tempo de %d" % who)


func _kid_call() -> void:
	var k := clampi(int(tb / DT) + int(1.0 / DT), 0, tr.size() - 1)
	if tr.is_empty():
		return
	var p := tr[k]
	note("bola morta em %s" % p)
	if absf(p.z) > 6.5 or absf(p.x) > 6.0:
		return
	var best := 0 if p.x > 0.0 else 1
	if best >= kids.size() or int(kids[best]["st"]) != 0:
		return
	kids[best]["st"] = 1
	kids[best]["goal"] = Vector3(p.x, 0, p.z)
	kids[best]["wait"] = 1.1
	dead_ball.position = Vector3(p.x, 0.05, p.z)
	dead_ball.visible = true


func _kids(dt: float) -> void:
	for kd: Dictionary in kids:
		var a: Athlete = kd["a"]
		var s := int(kd["st"])
		if s == 0:
			continue
		if float(kd.get("wait", 0.0)) > 0.0:
			kd["wait"] = float(kd["wait"]) - dt
			continue
		var goal: Vector3 = kd["goal"] if s == 1 else kd["home"]
		var d := goal - a.position
		d.y = 0.0
		var L := d.length()
		if L < 0.25:
			if s == 1:
				kd["st"] = 2
				dead_ball.visible = false
			else:
				kd["st"] = 0
				a.position = kd["home"]
				a.rotation.y = atan2(-a.position.x, 0.0)
				a.run_at(0.0)
			continue
		var v := minf(6.0, L * 4.0 + 1.5)
		a.position += d / L * minf(v * dt, L)
		a.rotation.y = lerp_angle(a.rotation.y, atan2(d.x, d.z), 1.0 - exp(-dt * 14.0))
		a.run_at(v)


# ------------------------------------------------------------------ movimento e pose

func _run_k(f: Dictionary) -> float:
	return lerpf(0.68, 1.0, float(f["sta"]) / 100.0)


func _walk(i: int, dt: float) -> void:
	var f: Dictionary = F[i]
	if f.has("festa"):
		return
	var p: Vector3 = f["p"]
	var want := Vector3.ZERO
	var run := float(c["run"]) * _run_k(f)
	var dash := side_plan(lado(i))
	run *= Atributos.k(ficha(i), "rapidez" if kind == "mesa" else "deslocamento", 0.05)
	run *= 1.0 + 0.07 * dash
	if kind == "tenis":
		run *= float(pis["run"])
	var o: Vector3 = F[1 - i]["p"]
	if _vai(i):
		var tx := _want_x(i)
		var tz := _want_z(i)
		var left := maxf(0.12, ih * DT - tb)
		var estica := kind == "tenis" and left < 0.30
		if estica:
			# última passada esticada: o corpo se joga o que falta para a raquete chegar
			run = clampf(Vector2(tx - p.x, tz - p.z).length() / left, run, minf(run * float(pis["estica"]), 7.0))
		if i == 0:
			var help := byd(0.92, 0.66, 0.36)
			var assist := Ctl.aid(Ctl.Aid.POSITION)
			help = lerpf(help,1.0 if assist > 0.0 else 0.0,absf(assist))
			var vx := clampf((tx - p.x) / left * 1.3, -run, run) * help
			if absf(Ctl.dir.x) > 0.2:
				vx = Ctl.dir.x * run
				# freia sozinho quando já está no lugar certo
				if signf(tx - p.x) != signf(Ctl.dir.x) and absf(tx - p.x) < 0.5:
					vx *= 0.25
			if estica and ((assist >= 0.0 and absf(Ctl.dir.x) < 0.2) or signf(Ctl.dir.x) == signf(tx - p.x)):
				vx = clampf((tx - p.x) / left, -run, run)
			want = Vector3(vx, 0, clampf((tz - p.z) / left * 1.4, -run, run))
		else:
			# mesma perna de quem joga: a dificuldade só muda quando ele lê a bola
			var L := nivel(i)
			var r2 := run
			var slow_fwd: bool = f.get("weak", "") == "curta" and absf(tz) < absf(p.z) - 1.0
			if slow_fwd:
				r2 *= 0.82
			if tb > lerpf(LE[kind][0], LE[kind][1], L) * (2.0 - Atributos.k(ficha(i), "antecipacao", 0.15)) + float(f.get("late", 0.0)):
				want = Vector3(clampf((tx - p.x) / left * 1.5, -r2, r2), 0, clampf((tz - p.z) / left * 1.5, -r2, r2))
	elif st == "rali" and dup != null:
		var alvo_d := dup.target(i)
		if lado(i) == 1:
			alvo_d.x += guard_zone.x * 0.5
		var d := Vector3(alvo_d.x - p.x, 0, alvo_d.z - p.z)
		want = d.limit_length(1.0) * run * (0.85 if kind != "mesa" else 1.0)
		if i == 0 and Ctl.dir.length() > 0.2 and absf(Ctl.dir.x) > 0.2:
			want.x = Ctl.dir.x * run * 0.8
		if hitter == i and kind == "tenis":
			want *= smoothstep(0.10, 0.42, tb) if rally > 1 else smoothstep(0.50, 0.70, tb)
	elif st == "rali" and hitter == i:
		# volta para a posição de espera (no squash, o T, saindo do caminho do outro)
		var hx := 0.0
		var hz := _base_z(i)
		if kind == "tenis" and int(f["posz"]) > 0:
			hx = clampf(p.x * 0.5, -1.5, 1.5)
		if i == 1:
			hx += guard_zone.x
			hz += (-guard_zone.y if kind == "squash" else guard_zone.y)
		if kind == "squash":
			var tgt := _clear_target(i, Vector3(hx, 0, hz))
			hx = tgt.x
			hz = tgt.z
		var d := Vector3(hx - p.x, 0, hz - p.z)
		want = d.limit_length(1.0) * run * (0.62 if kind != "squash" else 0.8)
		if int(f["posz"]) > 0 and kind == "tenis":
			want = d.limit_length(1.0) * run * 0.95
		if i == 0 and absf(Ctl.dir.x) > 0.2:
			want.x = Ctl.dir.x * run * 0.8
		if i == 0 and kind == "squash" and absf(Ctl.dir.y) > 0.3:
			want.z = -Ctl.dir.y * run * 0.8
		if kind == "tenis":
			# termina o golpe antes de voltar; quem saca só anda depois de aterrissar
			want *= smoothstep(0.10, 0.42, tb) if rally > 1 else smoothstep(0.50, 0.70, tb)
	elif st in ["ponto", "falta"] and st_t > 0.35:
		# respira, vira e caminha para a próxima marca
		var sv := server
		var w := int(get_meta("vencedor", server))
		if st == "ponto" and kind in ["badminton", "squash"]:
			sv = w
		if dup != null:
			want = _caminha(p, Vector3(dup.sx[i] * float(c["hw"]) * 0.45, 0, float(c["base"][1]) * _sgn(i)), 1.7)
		var l: Vector3 = p if dup != null else _lugares(sv, pts2[0] + pts2[1], int(pts2[sv]), int(F[sv].get("box", 0)) + (1 if sv == server else 0))[i]
		if dup == null:
			want = _caminha(p, l, 2.1)
	elif st in ["saque", "pausa"] and f.has("lugar"):
		var falta := (f["lugar"] as Vector3) - p
		want = _caminha(p, f["lugar"], clampf(falta.length() / maxf(0.35, 1.35 - st_t), 1.7, 4.4))
	# ninguém sai do lugar nem para de uma vez: a perna empurra, e a freada pede mais que a arrancada
	var acc := (17.0 if kind != "badminton" else 19.0) if kind != "mesa" else 14.0
	var freia := acc * 1.25
	if kind == "tenis":
		acc = float(pis["vai"])
		freia = float(pis["freia"])
	if kind == "tenis" and _vai(i) and ih * DT - tb < 0.30:
		acc = 26.0
		freia = 32.0
	if want.dot(f["v"]) < 0.0 or want.length() < (f["v"] as Vector3).length():
		acc = freia
	if st != "rali":
		acc = 5.5
	f["v"] = (f["v"] as Vector3).move_toward(want, acc * dt * (1.0 + 0.19 * dash))
	var step := (f["v"] as Vector3) * dt
	p += step
	if st != "saque":
		f["sta"] = maxf(0.0, float(f["sta"]) - step.length() * (0.22 + 0.068 * dash) * float(c["drain"]) * (1.5 if f.get("weak", "") == "folego" else 1.0))
	var bx := 7.5 if kind == "tenis" else (3.0 if kind == "badminton" else (2.85 if kind == "squash" else 2.2))
	p.x = clampf(p.x, -bx, bx)
	if kind == "squash":
		p.z = clampf(p.z, -9.2, -0.45)
		# os corpos não se atravessam; quem vai buscar a bola e esbarra perde tempo (e pode pedir let)
		var dd := Vector3(p.x - o.x, 0, p.z - o.z)
		var dl := dd.length()
		if dl < 0.62:
			p += (dd / maxf(dl, 0.01)) * (0.62 - dl) * 0.5
		if st == "rali" and hitter != i and ih >= 0:
			var hp := tr[ih]
			var to := Vector3(hp.x - p.x, 0, hp.z - p.z)
			var tl := to.length()
			if tl > 0.5 and dl < 1.05 and to.dot(Vector3(o.x - p.x, 0, o.z - p.z)) / tl > 0.45:
				blocked[i] += dt
	else:
		var s := _sgn(i)
		if dup != null:
			p = dup.apart(i, p)
		p.z = s * clampf(p.z * s, 0.7 if kind != "mesa" else 1.55, 17.0 if kind == "tenis" else (6.9 if kind == "badminton" else 3.6))
	f["p"] = p
	if kind == "tenis" and piso != "dura":
		_desliza(i, dt)


## Chega deslizando: no saibro o pé da frente trava no chão, risca a quadra e levanta pó; na grama é só um escorregão curto.
func _desliza(i: int, dt: float) -> void:
	var f: Dictionary = F[i]
	var v: Vector3 = f["v"]
	var sp := v.length()
	var u := float(f.get("desliza", 0.0))
	var perto := st == "rali" and (_vai(i) and ih * DT - tb < 0.26 or hitter == i and tb < 0.40)
	var minimo := 3.4 if piso == "saibro" else 5.6
	if u <= 0.0 and perto and sp > minimo and hitter != i:
		u = 1.0
		f["risco"] = f["p"]
		stat["desliza"] = int(stat.get("desliza", 0)) + 1
		note("desliza %d a %.1f m/s" % [i, sp])
		if draw_anim:
			Sfx.em("passo_areia", (f["p"] as Vector3) + Vector3.UP * 0.1, 0.55 + 0.06 * sp, 0.62)
	elif u > 0.0 and (sp < 0.9 or not perto):
		u = 0.0
		if draw_anim and venue.has("quadra"):
			(venue["quadra"] as QuadraCentral).risco(f["risco"], f["p"])
	if u > 0.0:
		f["po"] = float(f.get("po", 0.0)) - dt
		if draw_anim and poeira != null and float(f["po"]) <= 0.0:
			f["po"] = 0.16
			Fx.at(poeira, (f["p"] as Vector3) + v * 0.05 + Vector3.UP * 0.04, (v.normalized() + Vector3.UP * 0.9).normalized())
	f["desliza"] = u


## Velocidade de caminhada até um lugar, freando ao chegar.
func _caminha(p: Vector3, l: Vector3, v: float) -> Vector3:
	var d := Vector3(l.x - p.x, 0, l.z - p.z)
	# Começa a frear ainda no trote. A desaceleração disponível fora do
	# rali é 5,5 m/s² (4,45 no plano defensivo), independente da distância.
	var dist := d.length()
	return d.normalized() * minf(v, minf(3.0 * dist, sqrt(8.5 * dist))) if dist > 0.07 else Vector3.ZERO


## Squash: para onde ir depois de bater sem ficar no caminho do rival até a bola.
func _clear_target(i: int, T: Vector3) -> Vector3:
	if ih < 0 or hitter != i:
		return T
	var o: Vector3 = F[1 - i]["p"]
	var hp := Vector3(tr[ih].x, 0, tr[ih].z)
	var p: Vector3 = F[i]["p"]
	# a IA mais fraca ou cansada demora a liberar
	if i == 1 and bool(F[1].get("lazy", false)) and tb < 0.55:
		return p
	var ab := hp - o
	var L := ab.length()
	if L < 0.3:
		return T
	var u := clampf((T - o).dot(ab) / (L * L), 0.0, 1.0)
	var near := o + ab * u
	var off := T - near
	if off.length() > 1.15:
		return T
	var n := Vector3(-ab.z, 0, ab.x) / L
	if n.dot(p - near) < 0.0:
		n = -n
	var out := near + n * 1.35
	out.x = clampf(out.x, -2.7, 2.7)
	out.z = clampf(out.z, -8.5, -0.9)
	return out


## Diz a cada corpo o que está acontecendo; `Tenista` cuida do movimento.
func _pose(dt: float) -> void:
	for i in F.size():
		var f: Dictionary = F[i]
		if f.has("festa"):
			if live:
				f.erase("festa")
			continue
		var b: Tenista = f["corpo"]
		var v: Vector3 = f["v"]
		var d := {"p": f["p"], "v": v, "desliza": float(f.get("desliza", 0.0)), "base": PI if lado(i) == 0 or kind == "squash" else 0.0, "estado": "espera", "vivo": st == "rali" or st == "saque" and serve_u > -0.5}
		if ball != null and ball.visible and ball.is_inside_tree():
			d["olho"] = ball.global_position
		# Na falta, o segundo saque começa com o atleta ainda voltando
		# à marca. Espera o fim dessa volta antes de armar o braço.
		if st == "saque" and i == srv_i and serve_u >= 0.0 and (srv_n == 1 or st_t >= serve_t0):
			b.n = b.nome_saque()
			d["estado"] = "saque"
			d["tc"] = (minf(serve_u, 1.0) - 1.0) * float(SAQUE_T[kind]) - 0.03 * smoothstep(1.0, 1.1, serve_u)
			d["ponto"] = _hit_point(i)
			b.bola = d["ponto"]
			b.bateu = false
		elif _vai(i) and fate == "":
			d["estado"] = "bola"
			var tau := ih * DT - tb
			# O braço acompanha a previsão até a bola. Antes, até quem já
			# tinha soltado o botão saltava 71 ms do arco no quadro do impacto.
			d["falta"] = Tenista.swing_time(tau, i != 0 or press_t > 0.0 and (kind != "tenis" or solta_t >= press_t))
			d["chega"] = tau
			d["ponto"] = tr[ih]
			var q := Vector3(_want_x(i), 0, _want_z(i)) - (f["p"] as Vector3)
			d["preciso"] = q.length() / maxf(tau, 0.10)
		elif st != "rali" and v.length() > 0.45 and (f["p"] as Vector3).distance_to(f.get("lugar", f["p"])) > (0.0 if st != "saque" else 0.9):
			d["estado"] = "anda"
		elif st == "saque" and i == srv_i:
			d["rig"] = _rig_saque(b)
		if st == "rali" and lado(hitter) != lado(i) and tb < 0.34:
			d["sai"] = tb / 0.34
		b.passo(d, dt)
		if b.avanco != 0.0:
			# o saque termina com o corpo dentro da quadra
			f["p"] = (f["p"] as Vector3) + Vector3(0, 0, -_sgn(i) * b.avanco)
			b.avanco = 0.0
		if d.has("olho") and not b.bateu and d["estado"] != "bola":
			var a: Athlete = f["a"]
			a.look = d["olho"] if a.global_position.distance_to(d["olho"]) > 0.7 else null


## Quem vai sacar espera de lado para a rede e quica a bola.
func _rig_saque(b: Tenista) -> Dictionary:
	var r := Golpe.quadro(b.nome_saque(), Golpe.inicio(b.nome_saque()), b.k())
	var u := _quica()
	if u >= 0.0:
		# a mão empurra a bola para baixo e espera por ela na altura da cintura; o tronco se debruça
		r["spine"] = Vector3(25, -4, 0)
		r["head"] = Vector3(2, 44, 0)
		r["hl"] = Vector3(0.20, 0.84 + 0.10 * cos(u * TAU), 0.46)
		r["hr"] = Vector3(-0.16, 0.88, 0.34)
	return r


## Tênis: quem saca quica a bola enquanto espera, já na marca. Fase do quique (0 na mão, meio no chão) ou -1.
func _quica() -> float:
	if kind != "tenis" or st != "saque" or serve_u >= 0.0 or (F[srv_i]["v"] as Vector3).length() > 0.3 or (F[srv_i]["p"] as Vector3).distance_to(F[srv_i].get("lugar", F[srv_i]["p"])) > 0.32:
		return -1.0
	return fposmod(st_t / 0.54, 1.0)


func _ball_draw() -> void:
	if st == "saque":
		var f: Dictionary = F[srv_i]
		var a: Athlete = f["a"]
		if serve_u < 0.0:
			var na_mao := a.palm(0) + Vector3(0, 0.04, 0)
			ball.position = na_mao
			var u := _quica()
			if u >= 0.0:
				ball.position.y = lerpf(na_mao.y, float(BALL_R[kind]), sin(u * PI))
		else:
			var hp := _hit_point(srv_i)
			var h := a.palm(0) + Vector3(0, 0.04, 0)
			if kind != "badminton":
				_lanca(h, hp)
				return
			# a peteca sai dos dedos já em cima das cordas
			ball.position = h.lerp(hp, smoothstep(0.86, 1.0, serve_u))
		return
	if tr.is_empty() or st == "pausa":
		return
	var k := clampf(tb / DT, 0, tr.size() - 1)
	var k0 := int(k)
	var p := tr[k0].lerp(tr[mini(k0 + 1, tr.size() - 1)], k - k0)
	if kind == "badminton":
		var d := tr[mini(k0 + 2, tr.size() - 1)] - tr[k0]
		if d.length() > 1e-4:
			ball.quaternion = Quaternion(Vector3.UP, d.normalized())
	else:
		ball.rotate_x(0.3)
	if desvio != Vector3.ZERO:
		p += desvio * maxf(0.0, 1.0 - tb / 0.10)
		if tb > 0.10:
			desvio = Vector3.ZERO
	ball.position = p
	trail.push(p, cam.position)
	# marca de encontro no chão
	spot.visible = st == "rali" and rcv == 0 and lado(hitter) == 1 and ih >= 0 and not missed and fate == ""
	if spot.visible:
		var hp := tr[ih]
		var R := (0.35 if kind != "mesa" else 0.14) * (1.0 + 2.2 * clampf(1.0 - ring_u, 0.0, 1.0))
		spot.position = Vector3(hp.x, 0.03, hp.z)
		spot.scale = Vector3(R, 0.3, R)
	if kind == "badminton" and st != "rali":
		mark.visible = false


## Lançamento da bola no saque: sai da mão esticada, sobe, para e cai até a raquete, com a gravidade de verdade.
func _lanca(mao: Vector3, hp: Vector3) -> void:
	var tc := (serve_u - 1.0) * float(SAQUE_T[kind])
	var solta: float = SOLTA[kind]
	if tc < -solta:
		solta_p = mao
		ball.position = mao
		return
	var s := tc + solta if tc < 0.0 else solta + tc * 0.4
	var p := solta_p.lerp(hp, minf(s / solta, 1.1))
	p.y = solta_p.y + ((hp.y - solta_p.y) / solta + 4.905 * solta) * s - 4.905 * s * s
	ball.position = p
	ball.rotate_x(0.05)


func step(dt: float) -> void:
	super.step(dt)
	# A câmera só chega à posição final depois de _cams(). Um corte ou
	# vários passos entre desenhos não podem deixar a arquibancada na frente.
	if kind == "tenis" and venue.has("quadra") and is_inside_tree():
		(venue["quadra"] as QuadraCentral).sync_camera(cam)


func _intro_cam(u: float) -> void:
	match kind:
		"mesa": cam.to(Vector3(2.6 - u, 1.7, 3.4), Vector3(0, 0.9, 0), 42, 3.0)
		"squash": cam.to(Vector3(2.4 - u, 2.6, 1.6), Vector3(0, 1.2, -5), 52, 3.0)
		_: cam.to(Vector3(7.0 - 2 * u, 3.4, float(c["base"][1]) + 5.0), Vector3(0, 0.8, 0), 44, 3.0)


func _cams() -> void:
	var p: Vector3 = F[0]["p"]
	match kind:
		"tenis":
			# atrás do jogador, na altura do ombro de quem está na primeira fila: perto o bastante para ver o golpe e com a quadra
			# do rival inteira por cima da cabeça
			cam.to(Vector3(p.x * 0.72, 3.45, maxf(p.z, 8.5) + 6.3), Vector3(p.x * 0.34, 0.90, -2.6), 38, 4.0)
		"mesa":
			cam.to(Vector3(p.x * 0.45 + 0.75, 2.75, 4.5), Vector3(p.x * 0.10, 0.80, -0.15), 34, 4.0)
		"badminton":
			cam.to(Vector3(p.x * 0.45, 3.9, 10.6), Vector3(p.x * 0.2, 1.2, -0.4), 42, 4.0)
		"squash":
			cam.to(Vector3(p.x * 0.2, 4.5, 5.6), Vector3(0, 1.0, -5.0), 46, 4.0)


# ------------------------------------------------------------------ placares físicos

func _board() -> void:
	if not draw_anim or venue.is_empty():
		return
	var key := "%s%s%s%s%d%d" % [pts2, games, sets, hist, server, srv_n]
	if key == _board_key:
		return
	_board_key = key
	var na := str(P()["pais"])
	var nbb := str(foe_p()["pais"])
	var ca := Color("#ff6a5e")
	var cb := Color("#6aa0ff")
	if kind == "tenis":
		var bd: Dictionary = venue["board"]
		for i in 2:
			var y := 0.10 if i == 0 else -0.24
			var col := ca if i == 0 else cb
			Props.board_text(bd, "n%d" % i, ("• " if server == i else "  ") + (na if i == 0 else nbb), Vector2(-0.30, y), 0.22, col)
			var parts := ""
			for h: Array in hist:
				parts += "%d  " % int(h[i])
			if st != "fim":
				parts += "%d" % int(games[i])
			Props.board_text(bd, "g%d" % i, parts, Vector2(0.10, y), 0.24, Color.WHITE)
			Props.board_text(bd, "p%d" % i, _pts_txt(i) if st != "fim" else "", Vector2(0.38, y), 0.24, Color("#ffd23d"))
		return
	var sub := "GAMES %d - %d" % [games[0], games[1]]
	PropsLutas.score(venue.get("boards", []), faces, na, str(pts2[0]), nbb, str(pts2[1]), NAMES[stage], sub, ca, cb)
	if venue.has("flip"):
		var fl: Dictionary = venue["flip"]
		# o placar de virar fica de frente para +X; o jogador (z positivo) aparece à esquerda de quem olha de lá
		Props.board_text(fl, "a", str(pts2[1]), Vector2(-0.28, 0.0), 0.62, Color("#15192c"))
		Props.board_text(fl, "b", str(pts2[0]), Vector2(0.28, 0.0), 0.62, Color("#15192c"))
		Props.board_text(fl, "ga", str(games[1]), Vector2(-0.06, 0.2), 0.24, Color("#c8202c"))
		Props.board_text(fl, "gb", str(games[0]), Vector2(0.06, 0.2), 0.24, Color("#c8202c"))


# ------------------------------------------------------------------ grafismo

## Legenda dos botões pela situação.
func _legend() -> String:
	if st == "saque" or st == "falta":
		match kind:
			"tenis" when dup != null and srv_i != 0: return "SAQUE DO PARCEIRO" if server == 0 else "SAQUE DO RIVAL"
			"tenis": return "%s  {a} seguro  {x} chapado  {b} slice  {y} kick  ·  {left}{right} aberto ou no T" % ("2º SAQUE" if srv_n == 2 else "1º SAQUE")
			"mesa" when dup != null and srv_i != 0: return "SAQUE DO PARCEIRO" if server == 0 else "SAQUE DO RIVAL"
			"mesa": return "SAQUE  {a} rápido  {x} topspin  {b} cortado  {y} lateral  ·  {up} longo  {down} curto"
			"badminton" when dup != null and srv_i != 0: return "SAQUE DO PARCEIRO" if server == 0 else "SAQUE DO RIVAL"
			"badminton": return "SAQUE  {a} curto  {x} longo  ·  {left}{right} mira"
			_: return "SAQUE  {a} alto  {x} forte"
	match kind:
		"tenis":
			if int(F[0]["posz"]) > 0:
				return "NA REDE  {a} voleio  {x} smash na bola alta  {b} voleio curto  {y} lob"
			return "{a} topspin  {x} chapada  {b} slice ({down} deixadinha)  {y} lob  ·  segure para armar e solte na hora  ·  depois de bater: {up} sobe à rede"
		"mesa":
			return "{a} drive  {x} loop  {b} cortada ({up} longa)  {y} lateral  ·  depois de bater: {up} cola  {down} afasta"
		"badminton":
			var high := ih >= 0 and lado(hitter) == 1 and tr[ih].y >= 1.85
			if ih >= 0 and lado(hitter) == 1 and not high:
				return "PETECA BAIXA  {a} lift  {x} drive  {b} na rede  {y} finta"
			return "PETECA ALTA  {a} clear  {x} smash  {b} drop  {y} finta"
	return "{a} drive  {x} kill  {b} drop  {y} lob  {r} boast  ·  {left}{right} lado  ·  {l} pede let"


## Duplas: o que o parceiro está combinado de fazer e os botões que mudam isso.
func _hud_dupla(h: Hud) -> void:
	var y := h.H - (132.0 if kind == "tenis" else 72.0)
	h.text(Vector2(48, y), RacketDoubles.PEDIDO[kind][dup.ask], 20, Hud.TEAL, "texto_forte", -1, 5)
	if st == "saque" and server == 0 and serve_u <= 0.0:
		h.hint("{r} combina com o parceiro" + ("  ·  {l} troca a formação: " + str(RacketDoubles.FORMS[dup.form[0]]).to_lower() if kind == "tenis" else ""), h.H * 0.80, 22)
	elif st == "saque" and server == 1:
		h.hint("Você recebe este saque" if rcv_i == 0 else "O parceiro recebe este saque", h.H * 0.80, 22)


## O primeiro saque pode sair durante a apresentação do adversário.
## A faixa acompanha o placar sem cobrir o centro da quadra nem a bola.
func _scout(h: Hud) -> void:
	if not live or t >= _scout_until or st not in ["saque", "rali", "falta"]:
		return
	var width := minf(408.0, h.W * 0.30)
	var pos := Vector2(h.W - 48.0 - width, 40.0 if kind == "tenis" else 108.0)
	var saved := h.al
	if not Hud.calm:
		h.al *= smoothstep(0.0, 0.22, _scout_until - t) * smoothstep(0.0, 0.15, 3.6 - (_scout_until - t))
	h.slab(Rect2(pos, Vector2(width, 96.0)), Color(Hud.NAVY, 0.92), 16)
	h.text(pos + Vector2(16, 19), "RIVAL  ·  " + style.to_upper(), 22, Hud.GOLD, "titulo", -1, 0, width - 32)
	h.text(pos + Vector2(16, 48), STYLES[style], 21, Hud.WHITE, "texto_forte", -1, 0, width - 32)
	h.text(pos + Vector2(16, 76), "Ponto fraco  ·  " + WEAK[weak], 21, Hud.WHITE, "texto_forte", -1, 0, width - 32)
	h.al = saved


func _hud(h: Hud) -> void:
	if phase != "play":
		return
	_scout(h)
	if dup != null:
		_hud_dupla(h)
	if kind == "tenis":
		PlacarTenis.desenha(h, self)
		if (st == "ponto" or st == "falta") and not chal.is_empty() and int(chal["by"]) == 0 and chal_left[0] > 0 and absf(float(chal["m"])) < 0.30:
			h.hint("{y} desafiar a chamada  ·  restam %d" % chal_left[0], h.H * 0.46, 26)
		elif st == "revisao":
			_review_draw(h)
		h.hint(_legend(), h.H - 44, 22)
		return
	var ex: Array = []
	var sub: String = NAMES[stage]
	var title: String = {"tenis": "TÊNIS", "mesa": "MESA", "badminton": "BADMINTON", "squash": "SQUASH"}[kind]
	ex.append([str(games[0]), str(games[1])])
	if rally > 3 and st == "rali":
		sub += " · RALI %d" % rally
	h.score(P(), foe_p(), _score_txt(0), _score_txt(1), title, sub, ex)
	# fôlego dos dois e posição escolhida
	h.bar(Rect2(48, h.H - 150, 220, 14), float(F[0]["sta"]) / 100.0, Hud.TEAL if float(F[0]["sta"]) > 35.0 else Hud.CORAL, Vector2(-1, -1), Vector2(-1, -1), "FÔLEGO")
	h.bar(Rect2(h.W - 268, h.H - 150, 220, 14), float(F[1]["sta"]) / 100.0, Hud.GOLD if float(F[1]["sta"]) > 35.0 else Hud.CORAL, Vector2(-1, -1), Vector2(-1, -1), "FÔLEGO DO RIVAL")
	if kind != "squash":
		var pz := int(F[0]["posz"])
		var pos_txt: String = {"mesa": ["AFASTADO", "MEIA DISTÂNCIA", "COLADO NA MESA"], "badminton": ["ATRÁS", "CENTRO", "À FRENTE"]}[kind][pz + 1]
		h.text(Vector2(48, h.H - 104), pos_txt, 22, Hud.WHITE if pz == 0 else Hud.GOLD, "texto_forte", -1, 5)
	h.text(Vector2(h.W - 48, h.H - 104), "%s · fraco: %s" % [style.to_upper(), WEAK[weak]], 20, Hud.DIM, "texto_forte", 1, 5)
	if not read_hint.is_empty() and st in ["saque", "rali"]:
		h.text(Vector2(h.W - 48, h.H - 226), read_hint, 21, Hud.GOLD, "texto_forte", 1, 5)
	if kind == "mesa":
		h.text(Vector2(48, h.H - 208), "PEDIDO DE TEMPO: 1" if timeout_left[0] > 0 else "TEMPO USADO", 20, Hud.DIM, "texto_forte", -1, 5)
		if streak[1] >= 3:
			h.text(Vector2(h.W - 48, h.H - 196), "RIVAL EMBALADO", 20, Hud.CORAL, "texto_forte", 1, 5)
	# último golpe de cada um
	for i in F.size():
		if t - float(last_t[i]) < 1.3 and str(last_name[i]) != "":
			var nm := str(last_name[i])
			var lbl := str(K[kind][nm]["n"]) if K[kind].has(nm) else nm.to_upper()
			h.text(Vector2(h.W * (0.28 if lado(i) == 0 else 0.72), h.H * (0.30 if i < 2 else 0.345)), lbl, 28, Hud.GOLD if i == 0 else (Hud.TEAL if i == 2 else Hud.CORAL), "destaque", 0, 6)
	if st == "saque":
		if srv_i == 0 and serve_u > 0.0:
			h.ring(serve_u, absf(serve_u - 1.0) < 0.1, "a", "SAQUE", Vector2(h.W * 0.72, h.H * 0.5))
	elif st == "rali" and lado(hitter) == 1 and rcv == 0 and ih >= 0 and not missed and ring_u > 0.0:
		h.ring(ring_u, absf(ring_u - 1.0) < 0.12, "a", "", Vector2(h.W * 0.80, h.H * 0.62))
		# mesa: o efeito que vem (nome no fácil e no normal; no difícil, só a cor do rastro)
		if kind == "mesa" and dif < 2 and (dif == 0 or ring_u > 0.35):
			var sn := "LATERAL" if absf(spin_now.y) > 0.5 else ("TOPSPIN" if spin_now.x > 0.6 else ("CORTADA" if spin_now.x < -0.6 else "SEM EFEITO"))
			var sc: Color = SPIN_COL["lado" if absf(spin_now.y) > 0.5 else ("top" if spin_now.x > 0.6 else ("corte" if spin_now.x < -0.6 else ""))]
			h.text(Vector2(h.W * 0.80, h.H * 0.62 + 78), "VEM " + sn, 24, Color(sc, 1.0), "destaque", 0, 6)
		if kind == "squash" and blocked[0] > 0.12:
			h.hint("{l} pedir let: o rival está no caminho", h.H * 0.46, 24)
	elif (st == "ponto" or st == "falta") and not chal.is_empty() and int(chal["by"]) == 0 and chal_left[0] > 0 and absf(float(chal["m"])) < 0.30:
		h.hint("{y} desafiar a chamada  ·  restam %d" % chal_left[0], h.H * 0.46, 26)
	elif st == "revisao":
		_review_draw(h)
	h.hint(_legend(), h.H - 44, 22)


## Quadro do desafio: a linha, a marca da bola e a distância.
func _review_draw(h: Hud) -> void:
	var r := Rect2(h.W * 0.5 - 230, h.H * 0.40, 460, 210)
	h.rect(r, Color(Hud.NAVY, 0.92), 10)
	h.rect(Rect2(r.position.x + 20, r.position.y + 20, 420, 130), Color("#2f62c0"), 4)
	var lx := r.position.x + 300.0
	h.rect(Rect2(lx, r.position.y + 20, 18, 130), Hud.WHITE, 0)
	var u := clampf((st_t - 1.0) / 0.7, 0.0, 1.0)
	if u <= 0.0:
		return
	# m > 0: dentro (à esquerda da borda de fora da linha)
	var m := float(review["m"])
	var cx := lx + 18.0 - (m - 0.035) * 900.0 - 16.0
	h.draw_circle(Vector2(clampf(cx, r.position.x + 40, r.end.x - 40), r.position.y + 85 - 60 * (1.0 - u)), 16, Color(0.9, 0.95, 0.2, 0.95), true, -1, true)
	if st_t > 1.7:
		var good := bool(review["in"])
		h.text(Vector2(h.W * 0.5, r.end.y - 30), "%s POR %d mm" % ["DENTRO" if good else "FORA", int(absf(m - 0.035 if good else m) * 1000.0) + 1], 30, Hud.GOLD if good else Hud.CORAL, "destaque")


# ------------------------------------------------------------------ robô

func _bot(_dt: float) -> void:
	Ctl.bot_btn = {}
	Ctl.bot_dir = Vector2.ZERO
	if st == "saque":
		if srv_i == 0:
			if bot_r != -2:
				bot_r = -2
				bot_su = 0.99 + absf(rng.randfn(0.0, 0.10))
				var r := rng.randf()
				match kind:
					"tenis":
						bot_k = (["x", "x", "b", "y"][rng.randi() % 4]) if srv_n == 1 else ("y" if r < 0.75 else "a")
						bot_d = Vector2([-1.0, 0.0, 1.0][rng.randi() % 3], 0)
					"mesa":
						bot_k = ["a", "x", "b", "y"][rng.randi() % 4]
						bot_d = Vector2(rng.randf_range(-1, 1), [-1.0, 0.0, 1.0][rng.randi() % 3])
					_:
						bot_k = "x" if r < 0.3 else "a"
						bot_d = Vector2(rng.randf_range(-1, 1), 0)
			Ctl.bot_dir = bot_d
			Ctl.bot_btn[bot_k] = serve_u > bot_su
		elif kind == "mesa" and dup == null and streak[1] >= 3 and timeout_left[0] > 0 and st_t < 0.3 and pts2[0] + pts2[1] > 0:
			Ctl.bot_btn["l"] = true
	elif st == "rali" and rcv == 0 and lado(hitter) == 1 and ih >= 0:
		var dx := _want_x(0) - (F[0]["p"] as Vector3).x
		Ctl.bot_dir.x = clampf(dx * 3.0, -1, 1) if absf(dx) > 0.12 else 0.0
		var tau := ih * DT - tb
		if bot_r != rally:
			bot_r = rally
			bot_e = rng.randfn(0.02, 0.085)
			var a: Array = _bot_choice()
			bot_k = a[0]
			bot_d = a[1]
			# sobe à rede depois de atacar no tênis; na mesa cola ou afasta conforme o golpe
			if kind == "tenis":
				bot_want = 1 if bot_d.y > 0.5 or (int(F[0]["posz"]) > 0 and bot_k != "y") else 0
			elif kind == "mesa":
				bot_want = 1 if bot_k == "x" else (0 if rng.randf() < 0.7 else -1)
		if kind == "squash" and blocked[0] > 0.3 and let_ask < 0 and tau < 0.3 and absf(dx) > 0.9:
			Ctl.bot_btn["l"] = true
		elif bot_k == "" :
			pass
		elif tau < bot_e:
			Ctl.bot_dir = bot_d
			Ctl.bot_btn[bot_k] = true
	elif st == "rali" and lado(hitter) == 0:
		bot_r = -1
		# posição de espera: toques para cima ou para baixo até chegar à que quer
		if kind != "squash" and tb > 0.3 and int(F[0]["posz"]) != bot_want and int(tb * 20.0) % 2 == 0:
			Ctl.bot_dir.y = 1.0 if bot_want > int(F[0]["posz"]) else -1.0
	elif (st == "ponto" or st == "falta") and not chal.is_empty() and int(chal["by"]) == 0 and chal_left[0] > 0 and st_t > 0.5 and st_t < 0.56:
		# desafia quando viu a bola boa (acerta a leitura na maioria das vezes)
		var good := bool(chal["in"])
		if rng.randf() < (0.8 if good else 0.12):
			Ctl.bot_btn["y"] = true
	else:
		bot_r = -1


## O robô joga pelas mesmas regras: lê a situação e escolhe botão e direção.
func _bot_choice() -> Array:
	var hp := tr[ih]
	if dup != null:
		if _e_voleio() and kind != "mesa" and not bn.is_empty():
			var cai := tr[mini(int(bn[0]), tr.size() - 1)]
			if maxf(absf(cai.x) - float(c["hw"]), absf(cai.z) - float(c["hl"])) > 0.35 and rng.randf() < 0.7:
				return ["", Vector2.ZERO]
		return dup.escolhe(0, hp, 0.6, 0.75)
	var op: Vector3 = F[1]["p"]
	var r := rng.randf()
	var away := -signf(op.x) if absf(op.x) > 0.15 * float(c["hw"]) else (1.0 if rng.randf() < 0.5 else -1.0)
	var dx := away * rng.randf_range(0.5, 1.0) if r < 0.7 else rng.randf_range(-0.6, 0.6)
	var btn := "a"
	var dy := 0.0
	var r2 := rng.randf()
	match kind:
		"tenis":
			var volley := not bn.is_empty() and ih < int(bn[0])
			if volley:
				# deixa a bola que vai sair
				var lp := tr[mini(int(bn[0]), tr.size() - 1)]
				if maxf(absf(lp.x) - 4.115, absf(lp.z) - 11.885) > 0.4 and r2 < 0.7:
					return ["", Vector2.ZERO]
				btn = "b" if r2 < 0.2 and absf(op.z) > 11.0 else "a"
				dy = 1.0
			elif absf(op.z) < 6.5:
				btn = "y" if r2 < 0.4 else "x"
				dx = (1.0 if rng.randf() < 0.5 else -1.0) if btn == "x" else dx
			elif float(F[0].get("q_in", 1.0)) < 0.5 or absf(hp.z) < 7.5:
				btn = "x" if r2 < 0.6 else "a"
				dy = 1.0 if r2 < 0.35 else 0.0
			elif absf(op.z) > 13.2 and r2 < 0.10:
				btn = "b"
				dy = -1.0
			elif r2 < 0.22:
				btn = "x"
			elif r2 < 0.38:
				btn = "b"
		"mesa":
			var read := rng.randf() < 0.8
			var s_in := spin_now.x if read else 0.0
			if hp.y > TY + 0.42:
				btn = "x"
			elif s_in < -0.5:
				btn = "x" if r2 < 0.35 else "b"
				dy = 1.0 if r2 > 0.75 else 0.0
			elif s_in > 0.5:
				btn = "x" if r2 < 0.3 else "a"
			else:
				btn = "x" if r2 < 0.3 else ("b" if r2 < 0.5 else ("y" if r2 < 0.65 else "a"))
			if read and absf(spin_now.y) > 0.5:
				dx = clampf(dx - spin_now.y * 0.4, -1, 1)
		"badminton":
			var lp := tr[mini(int(bn[0]), tr.size() - 1)] if not bn.is_empty() else hp
			if maxf(absf(lp.x) - 2.59, absf(lp.z) - 6.7) > 0.3 and r2 < 0.7:
				return ["", Vector2.ZERO]
			if hp.y >= 1.85:
				if (float(F[0].get("q_in", 1.0)) < 0.5 or absf(hp.z) < 4.4) and r2 < 0.6:
					btn = "x"
				elif absf(op.z) < 3.0:
					btn = "a"
				elif absf(op.z) > 4.6 and r2 < 0.6:
					btn = "b"
				else:
					btn = "x" if r2 < 0.22 else ("b" if r2 < 0.5 else ("y" if r2 < 0.58 else "a"))
			elif absf(hp.z) < 2.6:
				btn = "b" if r2 < 0.45 else "a"
			else:
				btn = "x" if r2 < 0.28 and hp.y > 1.0 else "a"
		"squash":
			var behind := op.z > hp.z + 0.6
			dx = -signf(op.x - hp.x) if absf(op.x - hp.x) > 0.4 else signf(hp.x)
			if hp.z < -5.2 and behind and r2 < 0.5:
				btn = "b" if r2 < 0.3 else "x"
			elif hp.z > -2.4 and absf(hp.x) > 2.3 and r2 < 0.2:
				btn = "r"
			elif r2 < 0.12:
				btn = "x"
			elif r2 < 0.2:
				btn = "y"
			elif r2 < 0.3 and not behind:
				btn = "b"
	return [btn, Vector2(dx, dy)]
