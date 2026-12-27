class_name Volley
extends Duel
## Vôlei de quadra (6 contra 6) e de praia (duplas).
## Cada toque é um voo da bola até a mão de alguém: passe, levantamento, ataque. O jogador controla
## quem vai tocar na bola: ajuda a posicionar, aperta na hora certa e escolhe a direção.

const HOME6 := [Vector2(1.0, 1.0), Vector2(-3.1, 2.6), Vector2(-0.2, 1.6), Vector2(3.2, 5.6), Vector2(0.2, 6.8), Vector2(-3.0, 6.0)]
const DEF6 := [Vector2(3.0, 0.9), Vector2(-3.0, 0.9), Vector2(0.0, 0.9), Vector2(3.3, 5.4), Vector2(0.0, 7.4), Vector2(-3.3, 5.4)]
const HOME2 := [Vector2(-2.0, 5.2), Vector2(2.0, 5.2)]
const DEF2 := [Vector2(0.0, 0.9), Vector2(0.0, 5.8)]

var beach := false
var N := 6
var HW := 4.5
var HL := 9.0
var NET := 2.43
var HC := 3.15                     # altura do ataque
var M: Array = [[], []]
var ball: MeshInstance3D
var st := "saque"
var st_t := 0.0
var server := 0
var srv := 5
var fl := {"p0": Vector3.ZERO, "v": Vector3.ZERO, "g": 9.8, "T": 1.0}   # voo em curso; "voo" guarda a curva
var tb := 0.0
var bp := Vector3(0, 0.11, 0)
var nx := {}                       # próximo toque: kind, s, i, t, pos, hard
var last := 0                      # lado que tocou por último
var last_i := 0
var touch := 0
var out := false                   # a bola vai cair fora
var press_t := -9.0
var press_k := "a"
var press_d := Vector2.ZERO
var directed := false               # gesto no analógico direito guarda a mira até o toque
var blk := [[], []]                # bloqueadores: {m, tc}
var my_blk: Mover
var serve_u := 0.0
var _return_from := Vector3.ZERO
var _return_time := 0.0
var _return_left := 0.0
var _toss_offset := Vector3.ZERO
var serve_w := 0.0                 # quanto o saque já esperou o sacador chegar
var ring_u := -1.0
var ring_lab := ""
var rally := 0
var desviou := false                # a última bola saiu depois de tocar no bloqueio
var extra_contacts := 0             # levantamentos e desvios que não avançam a jogada da IA
var win_pts := 7
var sets_won := [0,0]
var set_target := 1
var first_server := 0
var set_scores := PackedStringArray()
var dust: GPUParticles3D
var ida := SaqueVolei.new(self)      # do ponto até o saque: carrinho, fundo da quadra, quiques
var toque := MaoNaBola.new(self)    # a mão e a bola no instante do toque
const VolleyNet := preload("res://scripts/venue/volley_net.gd")
var net: VolleyNet
var vida: Vida
var _dive := _dive_keys()
var sand: Sand
var _bp0 := Vector3(0, 5, 0)
var bot_q := {}
## Rodízio de saque: o líbero (4) não saca. Muda quando o time recupera o saque.
const ORDER := [5, 3, 1, 2, 0]
var rot := [0, 0]
var pv := Vector3.ZERO             # velocidade da bola depois do ponto
## Rodízio de verdade (quadra): quem ocupa as posições 1 a 6 no rodízio 0. 0 levantador, 1 e 5 ponteiros, 2 central
## (o outro central é o líbero, 4, que joga só no fundo e não saca), 3 oposto. Frente = posições 2, 3 e 4.
const SEQ := [0, 1, 2, 3, 5, 2]
## Praia: sinal de bloqueio nas costas antes do saque do parceiro.
const CALLS := ["linha", "diag", "recua"]
const CALL_TXT := {"linha": "FECHA A PARALELA", "diag": "FECHA A DIAGONAL", "recua": "FINTA E RECUA"}
## Ataque e saque em suspensão (contato em 0,35): pés plantam com os braços jogados para trás, os dois braços sobem
## no impulso, arco e flecha no alto (braço esquerdo aponta a bola, cotovelo direito alto e atrás, tronco girado),
## o braço bate esticado na frente do ombro, o tronco fecha e a mão cruza para o quadril; cai nos dois pés.
const SPIKE := [
	[0.0, {"hip": Vector3(0, 0.74, -0.02), "spine": Vector3(26, 0, 0), "head": Vector3(-24, 0, 0), "hl": Vector3(0.30, 0.86, -0.32), "hr": Vector3(-0.34, 0.86, -0.34), "hlf": Vector3(0, -1, -0.3), "hrf": Vector3(0, -1, -0.3), "fl": Vector3(0.16, 0.085, 0.14), "fr": Vector3(-0.16, 0.085, -0.06), "flf": Vector3(0.0, 0, 1), "frf": Vector3(-0.3, 0, 1)}],
	[0.12, {"hip": Vector3(0, 0.98, 0), "spine": Vector3(2, -6, 0), "head": Vector3(-26, 10, 0), "hl": Vector3(0.20, 1.90, 0.30), "hr": Vector3(-0.30, 1.80, 0.12), "fl": Vector3(0.14, 0.10, -0.04), "fr": Vector3(-0.16, 0.12, -0.10), "flf": Vector3(0, -1, 0.3), "frf": Vector3(0, -1, 0.3)}],
	[0.24, {"hip": Vector3(0, 0.98, 0), "rot": Vector3(-8, -30, 0), "spine": Vector3(-18, -24, 0), "head": Vector3(-14, 44, 0), "hl": Vector3(0.14, 2.02, 0.36), "hr": Vector3(-0.42, 1.80, -0.20), "hrp": Vector3(-1, 0.4, -0.5), "hrf": Vector3(0.1, 0.6, -0.8), "hrn": Vector3(0.3, 0.8, 0.5), "fl": Vector3(0.12, 0.26, -0.20), "fr": Vector3(-0.16, 0.42, -0.36), "flf": Vector3(0, -1, 0.1), "frf": Vector3(0, -1, -0.5)}],
	[0.35, {"hip": Vector3(0, 0.98, 0), "rot": Vector3(4, 6, 0), "spine": Vector3(8, 10, 4), "head": Vector3(-12, 0, 0), "hl": Vector3(0.26, 1.12, 0.20), "hr": Vector3(-0.12, 2.12, 0.30), "hrp": Vector3(-1, 0.2, 0.2), "hrf": Vector3(0, 1, 0.3), "hrn": Vector3(0, -0.3, 1), "fl": Vector3(0.12, 0.20, -0.02), "fr": Vector3(-0.16, 0.26, -0.12), "flf": Vector3(0, -1, 0.4), "frf": Vector3(0, -1, 0.2)}],
	[0.52, {"hip": Vector3(0, 0.95, 0.02), "rot": Vector3(8, 22, 0), "spine": Vector3(22, 14, 0), "head": Vector3(-20, -18, 0), "hl": Vector3(0.30, 1.02, 0.10), "hr": Vector3(0.14, 0.94, 0.48), "hrf": Vector3(0.2, -0.8, 0.5), "hrn": Vector3(0.3, -0.4, -0.8), "fl": Vector3(0.14, 0.14, 0.14), "fr": Vector3(-0.16, 0.14, 0.10), "flf": Vector3(0, -0.6, 1), "frf": Vector3(0, -0.6, 1)}],
	[0.72, {"hip": Vector3(0, 0.84, 0.02), "spine": Vector3(18, 6, 0), "head": Vector3(-16, 0, 0), "hl": Vector3(0.32, 1.00, 0.28), "hr": Vector3(-0.06, 0.96, 0.42), "fl": Vector3(0.18, 0.10, 0.10), "fr": Vector3(-0.18, 0.10, 0.04), "flf": Vector3(0.1, -0.3, 1), "frf": Vector3(-0.1, -0.3, 1)}],
	[0.90, {"hip": Vector3(0, 0.74, 0), "spine": Vector3(22, 0, 0), "head": Vector3(-14, 0, 0), "hl": Vector3(0.30, 0.94, 0.32), "hr": Vector3(-0.28, 0.92, 0.34), "hrf": Vector3(0, 0, 1), "hrn": Vector3(1, 0, 0), "fl": Vector3(0.20, 0.085, 0.10), "fr": Vector3(-0.20, 0.085, 0.0), "flf": Vector3(0.1, 0, 1), "frf": Vector3(-0.2, 0, 1)}],
]
## Bloqueio (topo do salto em 0,30): pernas dobradas com as mãos na altura dos ombros, as mãos sobem juntas e passam
## por cima da rede, ombros encolhidos e dedos abertos; na descida as mãos voltam na vertical para não tocar a rede.
const BLOCK := [
	[0.0, {"hip": Vector3(0, 0.76, -0.02), "spine": Vector3(12, 0, 0), "head": Vector3(-16, 0, 0), "hl": Vector3(0.26, 1.46, 0.24), "hr": Vector3(-0.26, 1.46, 0.24), "hlf": Vector3(0, 1, 0.1), "hrf": Vector3(0, 1, 0.1), "hln": Vector3(0, 0, 1), "hrn": Vector3(0, 0, 1), "fl": Vector3(0.20, 0.085, 0.04), "fr": Vector3(-0.20, 0.085, 0.0), "flf": Vector3(0.1, 0, 1), "frf": Vector3(-0.1, 0, 1)}],
	[0.12, {"hip": Vector3(0, 0.64, -0.04), "spine": Vector3(18, 0, 0), "head": Vector3(-22, 0, 0), "hl": Vector3(0.24, 1.30, 0.22), "hr": Vector3(-0.24, 1.30, 0.22), "hlf": Vector3(0, 1, 0.1), "hrf": Vector3(0, 1, 0.1), "hln": Vector3(0, 0, 1), "hrn": Vector3(0, 0, 1), "fl": Vector3(0.20, 0.085, 0.04), "fr": Vector3(-0.20, 0.085, 0.0), "flf": Vector3(0.1, 0, 1), "frf": Vector3(-0.1, 0, 1)}],
	[0.30, {"hip": Vector3(0, 0.98, 0.0), "spine": Vector3(10, 0, 0), "head": Vector3(-6, 0, 0), "hl": Vector3(0.17, 2.18, 0.44), "hr": Vector3(-0.17, 2.18, 0.44), "hlf": Vector3(0.1, 1, 0.6), "hrf": Vector3(-0.1, 1, 0.6), "hln": Vector3(0, -0.4, 1), "hrn": Vector3(0, -0.4, 1), "fl": Vector3(0.13, 0.10, 0.0), "fr": Vector3(-0.13, 0.10, -0.02), "flf": Vector3(0, -1, 0.3), "frf": Vector3(0, -1, 0.3)}],
	[0.55, {"hip": Vector3(0, 0.98, -0.02), "spine": Vector3(4, 0, 0), "head": Vector3(-8, 0, 0), "hl": Vector3(0.18, 2.14, 0.22), "hr": Vector3(-0.18, 2.14, 0.22), "hlf": Vector3(0, 1, 0.1), "hrf": Vector3(0, 1, 0.1), "hln": Vector3(0, 0, 1), "hrn": Vector3(0, 0, 1), "fl": Vector3(0.14, 0.12, 0.0), "fr": Vector3(-0.14, 0.12, 0.0), "flf": Vector3(0, -1, 0.5), "frf": Vector3(0, -1, 0.5)}],
	[0.85, {"hip": Vector3(0, 0.74, -0.02), "spine": Vector3(16, 0, 0), "head": Vector3(-14, 0, 0), "hl": Vector3(0.28, 1.42, 0.26), "hr": Vector3(-0.28, 1.42, 0.26), "hlf": Vector3(0, 1, 0.2), "hrf": Vector3(0, 1, 0.2), "hln": Vector3(0, 0, 1), "hrn": Vector3(0, 0, 1), "fl": Vector3(0.20, 0.085, 0.04), "fr": Vector3(-0.20, 0.085, 0.0), "flf": Vector3(0.1, 0, 1), "frf": Vector3(-0.1, 0, 1)}],
]
## Manchete (contato em 0,35): base larga e baixa, braços juntos e esticados formando a plataforma antes da bola,
## as pernas empurram (não os braços) e os braços acompanham até o peito, sem passar dos ombros.
const DIG := [
	[0.0, {"hip": Vector3(0, 0.70, -0.06), "spine": Vector3(34, 0, 0), "head": Vector3(-22, 0, 0), "hl": Vector3(0.20, 0.80, 0.40), "hr": Vector3(-0.20, 0.80, 0.40), "hln": Vector3(-1, 0.3, 0), "hrn": Vector3(1, 0.3, 0), "fl": Vector3(0.32, 0.085, 0.12), "fr": Vector3(-0.32, 0.085, -0.10), "flf": Vector3(0.2, 0, 1), "frf": Vector3(-0.2, 0, 1)}],
	[0.22, {"hip": Vector3(0, 0.56, -0.08), "spine": Vector3(38, 0, 0), "head": Vector3(-28, 0, 0), "hl": Vector3(0.035, 0.48, 0.54), "hr": Vector3(-0.035, 0.48, 0.54), "hlf": Vector3(0, -0.5, 1), "hrf": Vector3(0, -0.5, 1), "hln": Vector3(-1, 0.4, 0), "hrn": Vector3(1, 0.4, 0), "fl": Vector3(0.34, 0.085, 0.18), "fr": Vector3(-0.34, 0.085, -0.12), "flf": Vector3(0.2, 0, 1), "frf": Vector3(-0.2, 0, 1)}],
	[0.35, {"hip": Vector3(0, 0.64, -0.02), "spine": Vector3(32, 0, 0), "head": Vector3(-26, 0, 0), "hl": Vector3(0.035, 0.62, 0.62), "hr": Vector3(-0.035, 0.62, 0.62), "hlf": Vector3(0, -0.3, 1), "hrf": Vector3(0, -0.3, 1), "hln": Vector3(-1, 0.4, 0), "hrn": Vector3(1, 0.4, 0), "fl": Vector3(0.34, 0.085, 0.18), "fr": Vector3(-0.34, 0.085, -0.12), "flf": Vector3(0.2, 0, 1), "frf": Vector3(-0.2, 0, 1)}],
	[0.55, {"hip": Vector3(0, 0.80, 0.04), "spine": Vector3(20, 0, 0), "head": Vector3(-26, 0, 0), "hl": Vector3(0.035, 0.96, 0.60), "hr": Vector3(-0.035, 0.96, 0.60), "hlf": Vector3(0, 0.1, 1), "hrf": Vector3(0, 0.1, 1), "hln": Vector3(-1, 0.4, 0), "hrn": Vector3(1, 0.4, 0), "fl": Vector3(0.30, 0.085, 0.16), "fr": Vector3(-0.30, 0.11, -0.08), "flf": Vector3(0.2, 0, 1), "frf": Vector3(-0.2, -0.3, 1)}],
	[0.80, {"hip": Vector3(0, 0.80, 0), "spine": Vector3(24, 0, 0), "head": Vector3(-16, 0, 0), "hl": Vector3(0.24, 0.90, 0.40), "hr": Vector3(-0.24, 0.90, 0.40), "hln": Vector3(-1, 0.2, 0), "hrn": Vector3(1, 0.2, 0), "fl": Vector3(0.28, 0.085, 0.08), "fr": Vector3(-0.28, 0.085, 0.0), "flf": Vector3(0.2, 0, 1), "frf": Vector3(-0.2, 0, 1)}],
]
## Sinal de bloqueio nas costas (praia): mãos atrás da lombar, tronco reto, de frente para a rede.
const SIGNAL := [
	[0.0, {"hip": Vector3(0, 0.86, 0), "spine": Vector3(10, 0, 0), "head": Vector3(-8, 0, 0), "hl": Vector3(0.10, 0.98, -0.20), "hr": Vector3(-0.10, 0.98, -0.20), "hlf": Vector3(0, -0.3, -1), "hrf": Vector3(0, -0.3, -1), "hln": Vector3(0, 0, -1), "hrn": Vector3(0, 0, -1), "fl": Vector3(0.18, 0.085, 0.04), "fr": Vector3(-0.18, 0.085, 0.0), "flf": Vector3(0.1, 0, 1), "frf": Vector3(-0.1, 0, 1)}],
	[9.0, {"hip": Vector3(0, 0.86, 0), "spine": Vector3(10, 0, 0), "head": Vector3(-8, 0, 0), "hl": Vector3(0.10, 0.98, -0.20), "hr": Vector3(-0.10, 0.98, -0.20), "hlf": Vector3(0, -0.3, -1), "hrf": Vector3(0, -0.3, -1), "hln": Vector3(0, 0, -1), "hrn": Vector3(0, 0, -1), "fl": Vector3(0.18, 0.085, 0.04), "fr": Vector3(-0.18, 0.085, 0.0), "flf": Vector3(0.1, 0, 1), "frf": Vector3(-0.1, 0, 1)}],
]
var wind := Vector3.ZERO           # praia: aceleração que o vento dá à bola (m/s²)
var bcall := ["linha", "linha"]
var grade := ""                    # passe que chega ao levantador: A, B ou C
var ref2_p := {}                   # segundo árbitro (atleta de uniforme no fim de `ath`)
var ref2_st := {}
var boards: Array = []
var faces: Array = []
var flags: Array = []              # bandeiras de vento da praia
var tendencies: Array[Vector3] = []  # paralela/diagonal, curta/funda, lado do destino
var defense_read := Vector3.ZERO
var rival_style := "equilibrado"
## Embalo do jogo: -1 todo deles, +1 todo nosso. Sequência de pontos, ace e bloqueio empurram; o pedido de tempo esfria.
var mom := 0.0
var streak := [0, 0]
var tempos := [1, 1]               # pedidos de tempo que restam no set
var tempo_by := 0
var tip_left := 0                  # pontos em que o conselho do banco ainda ajuda
var tip_txt := ""
var desafios := [2, 2]             # pedidos de vídeo que restam no set
var review := {}                   # bola perto da linha: o que foi marcado e o que aconteceu
var radar := ""                    # velocidade da última pancada
var radar_t := -9.0
var bw := Vector3.ZERO             # giro da bola depois do ponto
var mark: MeshInstance3D           # onde a pessoa mira
var drop: MeshInstance3D           # onde a bola vai chegar


var _spike_keys := _bounded(SPIKE)
var _block_keys := _bounded(BLOCK)
var _dig_keys := _bounded(DIG)
var _set_keys := _bounded(Plays.SET)


static func _bounded(source: Array) -> Array:
	var keys := source.duplicate(true)
	for frame: Array in keys:
		frame[1]["bounded"] = true
	return keys


func _side(p: Dictionary, fora: bool) -> Array:
	var b := str(ev["p"]["tipo"]) == "praia"
	var k := "praia" if b else "volei"
	var f := fora and swap_kit(p)
	if b:
		var ms := Roster.mates(p, 1, "alto")
		return [[p, k, f], [ms[0], k, f]]
	# levantador, ponta (o craque), central, oposto, líbero, ponta 2
	var time := Escalacao.time(ev, p, 6, 1, "alto")
	return range(6).map(func(i: int) -> Array: return [time[i], k, f != (i == 4)])


func _extra() -> Array:
	if ref2_p.is_empty():
		ref2_p = PropsLutas.ref_person(int(rng.seed % 97) + 5, "volei")
	return [[ref2_p, "arbitro"]]


## Quadra de 18 x 9 m, areia de 16 x 8 m e rede de 2,43 m ou 2,24 m.
func measures() -> void:
	beach = str(ev["p"]["tipo"]) == "praia"
	HW = 4.0 if beach else 4.5
	HL = 8.0 if beach else 9.0
	NET = 2.43 if ev["sexo"] == "m" else 2.24


func _setup() -> void:
	measures()
	N = 2 if beach else 6
	HC = 3.16 if ev["sexo"] == "m" else 2.90
	win_pts = int(ev["p"].get("pontos", 7))
	hype_base = 0.3
	intro_len = 5.0
	_split()
	if beach:
		_court_beach()
	else:
		_court_hall()
	net = VolleyNet.new()
	net.setup(HW + 0.4, NET)
	add_child(net)
	PropsJogo.volley_posts(self, HW, HW + 0.9, NET, Hud.CORAL if beach else Color("#2a55c0"), {"praia": beach})
	ball = Gear.ball("praia" if beach else "volei", 1.12)
	add_child(ball)
	ball.position = bp
	dust = Fx.burst(self, "poeira" if not beach else "terra", 26)
	mark = _floor_mark(1.5, Hud.GOLD, 1.0)
	drop = _floor_mark(1.7, Hud.TEAL, 0.0)
	_movers()
	_surround()
	_new_point()
	_step_movers(0.02)


func _floor_mark(size: float, color: Color, cross: float) -> MeshInstance3D:
	var q := PlaneMesh.new()
	q.size = Vector2(size, size)
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/alvo_piso.gdshader")
	m.set_shader_parameter("cor", color)
	m.set_shader_parameter("cruz", cross)
	m.render_priority = 1
	q.material = m
	var n := MeshInstance3D.new()
	n.mesh = q
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.visible = false
	add_child(n)
	return n


func replay_surface() -> PackedVector3Array:
	if net == null:
		return PackedVector3Array()
	# A forma de descanso é imutável e pode ser compartilhada.
	return net.P.duplicate() if net.awake > 0.0 else net.H


func display_surface(samples: PackedVector3Array) -> void:
	if net != null:
		net.display(samples)


func _court_hall() -> void:
	Stage.sky(self, "interno", 60)
	Stage.arena(self, 12, 16, 16, {"seat": Color("#ff5a4e"), "seat2": Color("#6c3bd1")})
	QuadraBasquete._piso(Stage.ground(self, "lona", Vector2(24, 32), Vector3.ZERO, {"col": Color("#157a72"), "col2": Color("#13716a"), "brilho": 0.72}))
	QuadraBasquete._piso(Stage.ground(self, "lona", Vector2(9, 18), Vector3(0, 0.006, 0), {"col": Color("#e2703a"), "col2": Color("#da6a35"), "brilho": 0.72}))
	QuadraBasquete.letreiro(self, 4.5, 9.0, 2.1, 0.85)
	QuadraBasquete.luz_depois(self)
	mascotes_em(Vector3(-8.6, 0, -11.6), Vector3(0, 0, -1))
	Stage.lines(self, [["r", -4.5, -9, 4.5, 9], ["l", -4.5, 0, 4.5, 0], ["l", -4.5, -3, 4.5, -3], ["l", -4.5, 3, 4.5, 3]], 0.05, Color.WHITE, 0.012)


func _court_beach() -> void:
	Stage.sky(self, "tarde" if ev["sexo"] == "f" else "dia", 40.0)
	sand = Sand.make(self, Rect2(-8, -12, 16, 24), 0.0, 60.0, 420)
	# praia que desce até a água e mar até o horizonte
	Praia.make(self, {"livre": Vector2(18, 22), "cor": Color("#c9b088"), "cor2": Color("#b89c74")})
	Stage.lines(self, [["r", -4, -8, 4, 8]], 0.06, Color("#2457c8"), 0.035)
	preload("res://scripts/venue/perimeter.gd").back(self,8.5,15.5,8)
	Stage.stand(self, Vector3(-9.5, 0, -14), Vector3(-9.5, 0, 14), 12, {"seed": 4})
	Stage.stand(self, Vector3(9.5, 0, 14), Vector3(9.5, 0, -14), 12, {"seed": 5})
	Stage.stand(self, Vector3(8.5, 0, -15.5), Vector3(-8.5, 0, -15.5), 8, {"seed": 6})
	Stage.boards(self, Vector3(-8.4, 0, -15.4), Vector3(8.4, 0, -15.4), 0.9, 0)
	Stage.boards(self, Vector3(-9.4, 0, 14), Vector3(-9.4, 0, -14), 0.9, 1)
	Stage.boards(self, Vector3(9.4, 0, -14), Vector3(9.4, 0, 14), 0.9, 2)


## Entorno: segundo árbitro em pé no poste oposto à cadeira, juízes de linha com bandeira, mesa, bancos, placares;
## na quadra, zona de ataque e prolongamento tracejado da linha de 3 m; na praia, cerca, bandeiras de vento,
## cadeiras com guarda-sol dos jogadores e o pessoal do rastelo.
func _surround() -> void:
	var b := Build.new()
	var ca := Person.col(P()["pais"], 0)
	var cb := Person.col(foe_p()["pais"], 0)
	var jl: Array = []
	if beach:
		for x: float in [-8.4, 8.4]:
			PropsQuadra.fence(b, Vector3(x, 0, 12.4), Vector3(x, 0, -12.4), Color("#2457c8"))
		PropsQuadra.fence(b, Vector3(-8.4, 0, -12.4), Vector3(8.4, 0, -12.4), Color("#2457c8"))
		for q: Vector2 in [Vector2(-7.6, -11.6), Vector2(7.6, -11.6), Vector2(-7.6, 9.5), Vector2(7.6, 9.5)]:
			flags.append(PropsQuadra.wind_flag(self, Vector3(q.x, 0, q.y), Hud.CORAL if q.x < 0 else Color("#ffd23d")))
		# cadeiras e guarda-sóis dos dois times do lado oposto ao árbitro
		var seats: Array = []
		for sz: float in [-1.0, 1.0]:
			var c := Vector3(6.3, 0, sz * 2.8)
			PropsCampo.umbrella(b, c + Vector3(0.6, 0, 0), ca if sz > 0 else cb, 1.5)
			for k in 2:
				seats.append(Props.chair(b, Props.xf(c + Vector3(0, 0, (k - 0.5) * 0.8), -90), ca if sz > 0 else cb))
			Props.cooler(b, Props.xf(c + Vector3(0.5, 0, sz * 1.0), -90), ca if sz > 0 else cb)
			PropsQuadra.towel(b, seats[-1], Color.WHITE, true)
		# rastelos e quem alisa a areia entre os pontos
		PropsCampo.rake(b, Props.xf(Vector3(-6.6, 0, -10.0), 20))
		PropsCampo.rake(b, Props.xf(Vector3(6.8, 0, 9.0), -30))
		Props.people(self, [Props.facing(Vector3(-6.4, 0, -10.8), Vector3.ZERO), Props.facing(Vector3(7.2, 0, 8.4), Vector3.ZERO)], false, 71)
		var sb := Props.scoreboard(self, Props.facing(Vector3(5.8, 0, -11.6), Vector3(0, 0, 0)), 2.2, 1.0, 1.0, "PRAIA")
		boards = [sb]
		Props.camera_crew(self, Props.facing(Vector3(-6.0, 0, -11.8), Vector3.ZERO), 2.0)
		jl = [Props.facing(Vector3(HW + 1.6, 0, -HL - 1.6), Vector3.ZERO), Props.facing(Vector3(-HW - 1.6, 0, HL + 1.6), Vector3.ZERO)]
	else:
		# zona de ataque mais escura e a linha de 3 m tracejada para fora da quadra
		for sz: float in [-1.0, 1.0]:
			Stage.patch(self, "lona", PackedVector2Array([Vector2(-4.5, 0.0), Vector2(4.5, 0.0), Vector2(4.5, sz * 3.0), Vector2(-4.5, sz * 3.0)]) if sz > 0 else PackedVector2Array([Vector2(-4.5, -3.0), Vector2(4.5, -3.0), Vector2(4.5, 0.0), Vector2(-4.5, 0.0)]), 0.008, {"col": Color("#cf5a2a"), "col2": Color("#c85628"), "brilho": 0.72})
			var it: Array = []
			for sx: float in [-1.0, 1.0]:
				for k in 5:
					var x0 := sx * (4.65 + k * 0.35)
					it.append(["l", x0, sz * 3.0, x0 + sx * 0.15, sz * 3.0])
			Stage.lines(self, it, 0.05, Color.WHITE, 0.012)
			PropsQuadra.warm_square(self, Vector3(9.8, 0, sz * 11.8), Color("#ffffff"))
			PropsQuadra.team_bench(self, Props.xf(Vector3(9.0, 0, sz * 5.4), -90), 3.4, ca if sz > 0 else cb, 43 + int(sz * 5))
		Props.officials(self, Props.xf(Vector3(7.6, 0, 0), -90), 3.0, {"mon": 2, "col": Color("#1d9384")})
		PropsQuadra.ball_cart(b, Props.xf(Vector3(8.2, 0, -2.6), 0), Color("#f2d24a"), Color("#2a55c0"))
		var sb := Props.scoreboard(self, Props.xf(Vector3(-10.6, 0, -4.0), 90), 3.0, 1.4, 1.2, "VÔLEI")
		boards = [sb]
		faces = Props.arena_kit(self, 12.0, 16.0, {"rows": 16, "title": "VÔLEI"})
		jl = [Props.facing(Vector3(HW + 1.3, 0, HL + 1.3), Vector3.ZERO), Props.facing(Vector3(-HW - 1.3, 0, HL + 1.3), Vector3.ZERO),
			Props.facing(Vector3(HW + 1.3, 0, -HL - 1.3), Vector3.ZERO), Props.facing(Vector3(-HW - 1.3, 0, -HL - 1.3), Vector3.ZERO)]
	for i in jl.size():
		PropsQuadra.line_judge(self, b, jl[i], 81 + i)
	ida.monta(b)
	add_child(b.node())
	ref2_st = PropsLutas.ref_new(ath[-1], Vector3(HW + 1.2, 0, 0))
	_score_boards()


## Replay só entre um ponto e outro.
func cabe_replay() -> bool:
	return not SaqueVolei.vale() or st == "ponto" and st_t > 1.4 or st == "saque" and ida.fase in ["busca", "leva"]


func _score_boards() -> void:
	PropsLutas.score(boards, faces, str(P()["pais"]), str(pts[0]), str(foe_p()["pais"]), str(pts[1]), "SET %d" % (1 + set_scores.size()), "Saque: %s" % str((P() if server == 0 else foe_p())["pais"]))


func _movers() -> void:
	for s in 2:
		M[s] = []
		var l: Array = home if s == 0 else away
		for i in l.size():
			var m := Mover.new(l[i], W(s, HOME6[i] if not beach else HOME2[i]), PI if s == 0 else 0.0)
			m.a.grip = [0.12, 0.12]
			m.hands = 2
			m.data = {"s": s, "i": i}
			m.inert = true
			m.acc = 20.0 if not beach else 15.0     # a areia segura a arrancada
			m.grip_v = 18.0 if not beach else 13.0
			m.pace = rng.randf_range(0.97, 1.04)
			M[s].append(m)


func _swapped() -> void:
	_movers()


## Posição de quadra (x para a direita do time, z para o fundo) no mundo.
func W(s: int, q: Vector2, y := 0.0) -> Vector3:
	return Vector3(q.x, y, q.y) if s == 0 else Vector3(-q.x, y, -q.y)


func _match_score() -> Array:
	return sets_won


func _match() -> void:
	sets_won = [0,0]
	set_scores.clear()
	if int(Save.opt("dur")) == 3:
		win_pts = 21 if beach else 25
		set_target = 2 if beach else 3
	mom = 0.0
	_jogou = false
	_new_set()
	tendencies.clear()
	defense_read = Vector3.ZERO
	rival_style = ["potência", "colocação", "equilibrado"][posmod(int(foe_p().get("semente", 0)), 3)]
	server = rng.randi() % 2
	first_server = server
	pts = [0, 0]
	rot = [rng.randi() % 2, rng.randi() % 2] if beach else [0, rng.randi() % 6]
	wind = Vector3.ZERO
	if beach:
		var a := rng.randf() * TAU
		wind = Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.25, 1.0)
	_new_point()


func _new_set() -> void:
	var long := win_pts >= 15
	tempos = [2, 2] if long and not beach else [1, 1]
	desafios = [2, 2]
	streak = [0, 0]
	tip_left = 0
	mom *= 0.4


## O adversário embalado acerta mais; embalado contra ele, erra mais.
func lv() -> float:
	return clampf(super.lv() - 0.075 * mom, 0.1, 1.12)


func _swing(w: int, k: float) -> void:
	streak[w] += 1
	streak[1 - w] = 0
	mom = clampf(mom * 0.84 + (k + 0.05 * minf(streak[w], 4.0)) * (1.0 if w == 0 else -1.0), -1.0, 1.0)
	tip_left = maxi(0, tip_left - 1)


## Tempo técnico: os dois times vão para o banco, o embalo esfria e o treinador diz o que viu no jogo.
var _tempo_de := Vector3.ZERO
func _timeout(s: int) -> void:
	_tempo_de = bp
	tempos[s] -= 1
	tempo_by = s
	st = "tempo"
	st_t = 0.0
	press_t = -9.0
	Sfx.play("apito", 0.6)
	hud.say("TEMPO", "Pedido por %s" % str((P() if s == 0 else foe_p()).get("time", (P() if s == 0 else foe_p())["pais"])), Hud.GOLD if s == 0 else Hud.CORAL, 1.6)
	note("tempo %d embalo %.2f" % [s, mom])
	if not ref2_st.is_empty():
		PropsLutas.ref_sign(ref2_st, "tempo", 1.8)
	tip_txt = _coach()
	for q in 2:
		for i in N:
			var m: Mover = M[q][i]
			m.release()
			var a := TAU * i / N + 0.5
			m.go(W(q, Vector2((HW + 1.5) * (1.0 if q == 0 else -1.0), 5.0)) + Vector3(cos(a), 0, sin(a)) * (0.62 if beach else 0.98), 4.2)
			m.stance = "base"


## O conselho sai do que aconteceu: estilo do rival, para onde o nosso ataque vai e como está o embalo.
func _coach() -> String:
	if absf(defense_read.x) > 0.36:
		return "Eles já esperam a %s. Vire a mão para a %s." % (["paralela", "diagonal"] if defense_read.x > 0.0 else ["diagonal", "paralela"])
	if defense_read.y > 0.36:
		return "Largada demais: a defesa subiu. Agora é fundo e forte."
	if defense_read.y < -0.36:
		return "A defesa está toda no fundo. A largada vai cair."
	match rival_style:
		"potência": return "Eles só batem forte. Sobe no bloqueio um tempo depois."
		"colocação": return "Eles colocam a bola. Fundo de quadra baixo e no meio."
	return "Saque neles: passe ruim, sem bola rápida." if mom < 0.0 else "Estamos bem. Segura o passe e joga simples."


func _timeout_step() -> void:
	# o boleiro devolve a bola rolando até a mesa
	var volta := smoothstep(0.0, 2.4, st_t)
	bp = _tempo_de.lerp(Vector3(HW + 0.8, 0.11, 1.0), volta)
	bp.y = maxf(0.11, lerpf(_tempo_de.y, 0.11, minf(st_t * 2.5, 1.0)))
	if st_t > 6.5 or (st_t > 1.4 and Ctl.hit("a")):
		mom *= 0.2
		tip_left = 3 if tempo_by == 0 else 0
		_new_point()


## Distância da marca da bola até a borda de fora da linha: negativa dentro, positiva fora (m).
func _line_gap(p: Vector3) -> float:
	return maxf(absf(p.x) - HW, absf(p.z) - HL) - 0.10


## Vídeo na linha: a imagem volta, a bola desce devagar até a marca e o placar é corrigido se o juiz errou.
func _challenge(s: int) -> void:
	st = "desafio"
	st_t = 0.0
	review["by"] = s
	slow = 1.0
	# a imagem é da marca: quem está em cima dela sai do quadro
	for q in 2:
		for m: Mover in M[q]:
			if m.dist(review["p"]) < 2.6:
				m.a.visible = false
	Sfx.play("apito", 0.5)
	hud.say("DESAFIO", "Pedido por %s" % str((P() if s == 0 else foe_p())["pais"]), Hud.GOLD if s == 0 else Hud.CORAL, 1.3)
	note("desafio %d" % s)


func _challenge_step() -> void:
	var p: Vector3 = review["p"]
	var v: Vector3 = review["v"]
	var u := clampf((st_t - 0.5) / 2.0, 0.0, 1.0)
	bp = p - v * (0.10 * (1.0 - u))
	var squash := smoothstep(0.90, 1.0, u)
	ball.basis = Basis.from_scale(Vector3(1.0 + 0.10 * squash, 1.0 - 0.24 * squash, 1.0 + 0.10 * squash))
	bp.y -= 0.026 * squash
	if st_t > 2.7 and not review.has("mostrou"):
		review["mostrou"] = true
		var gap := float(review["gap"])
		hud.say("FORA" if gap > 0.0 else "DENTRO", "%s cm %s" % [Sport.num(maxf(0.1, absf(gap) * 100.0), 1), "depois da linha" if gap > 0.0 else "para dentro"], Hud.CORAL if gap > 0.0 else Hud.TEAL, 1.7)
		cheer(0.7)
	if st_t < 4.6:
		return
	ball.basis = Basis.IDENTITY
	for q in 2:
		for m: Mover in M[q]:
			m.a.visible = true
	var truth: int = review["truth"]
	if truth != int(review["w"]):
		pts = (review["pts"] as Array).duplicate()
		server = review["server"]
		rot = (review["rot"] as Array).duplicate()
		pts[truth] += 1
		if server != truth:
			rot[truth] += 1
		server = truth
		_swing(truth, 0.22)
		hud.pop("PLACAR CORRIGIDO", Hud.GOLD, Vector2(hud.W * 0.5, hud.H * 0.36), 1.0)
	else:
		desafios[int(review["by"])] -= 1
	review = {}
	_after_point()


func _radar(label: String) -> void:
	radar = "%s  %d km/h" % [label, roundi(_velocity(0.0).length() * 3.6)]
	radar_t = t


func _new_point() -> void:
	if not boards.is_empty():
		_score_boards()
	st = "saque"
	st_t = 0.0
	desviou = false
	if not ref2_st.is_empty():
		# braço do lado de quem saca, dobrado até o peito: saque autorizado
		PropsLutas.ref_frase(ref2_st, [["varre_e" if server == 0 else "varre_d", 1.15]])
	serve_u = 0.0
	serve_w = 0.0
	rally = 0
	extra_contacts = 0
	touch = 0
	nx = {}
	blk = [[], []]
	my_blk = null
	out = false
	press_t = -9.0
	ring_u = -1.0
	slow = 1.0
	srv = rot[server] % 2 if beach else int(SEQ[rot[server] % 6])
	last = server
	grade = ""
	if beach:
		bcall[1] = CALLS[rng.randi() % 3] if rng.randf() < 0.7 else "linha"
		if rng.randf() < 0.40 + 0.48 * lv():
			bcall[1] = _beach_read(bcall[1])
	_shape("saque")
	review = {}
	var player: Mover = M[server][srv]
	if ida.comeca(player, not _jogou):
		_return_left = 0.0
		_return_time = 1.0
		return
	_return_from = bp
	_return_time = maxf(0.42, player.dist(bp) / 12.0)
	_return_left = _return_time


## Só aprende com ataques já executados. A combinação na praia fica
## fixa durante o ponto, para dar ao ataque a chance de mudar a jogada.
func _remember_attack(origin: Vector3, target: Vector3, shot: String) -> void:
	if target.z >= 0.0 or _is_out(target):
		return
	var wing := absf(origin.x) > 0.24 * HW and absf(target.x) > 0.20 * HW
	var line := signf(origin.x * target.x) if wing else 0.0
	var depth := 1.0 if shot == "b" else (-1.0 if shot == "y" else 0.0)
	tendencies.append(Vector3(line, depth, target.x / HW))
	if tendencies.size() > 6:
		tendencies.pop_front()
	defense_read = Vector3.ZERO
	if tendencies.size() < 3:
		return
	var total := 0.0
	for j in tendencies.size():
		defense_read += tendencies[j] * float(j + 1)
		total += j + 1
	defense_read /= total


func _beach_read(fallback: String) -> String:
	if defense_read.y > 0.48:
		return "recua"
	if absf(defense_read.x) > 0.42:
		return "linha" if defense_read.x > 0.0 else "diag"
	return fallback


func _defense_note() -> String:
	if beach and st == "jogo" and nx.get("kind", "") == "atk" and nx["s"] == 0:
		return {"linha": "Bloqueio na paralela", "diag": "Bloqueio na diagonal", "recua": "Finta de bloqueio"}[bcall[1]]
	if beach:
		return "Ataque rival · " + rival_style
	if absf(defense_read.y) > 0.48:
		return "Defesa antecipa largadas" if defense_read.y > 0 else "Defesa protege o fundo"
	if absf(defense_read.x) > 0.42:
		return "Bloqueio fecha a paralela" if defense_read.x > 0 else "Bloqueio fecha a diagonal"
	return "Ataque rival · " + rival_style


## Lugares de quem não está envolvido na bola.
func _shape(fase: String) -> void:
	for s in 2:
		for i in N:
			var m: Mover = M[s][i]
			var base: Vector2
			var defend := false
			match fase:
				"saque":
					base = _home(s, i)
					if s == server and i == srv:
						base = Vector2(1.8, HL + (3.0 if not beach else 2.5))      # recuado, para a corrida do saque em suspensão
					elif s == server:
						base = (DEF2[0] if beach else _def(s, i))
				"ataque0", "ataque1":
					defend = s != int(fase.right(1))
					base = (DEF2[i] if beach else _def(s, i)) if defend else _home(s, i)
				_:
					base = _home(s, i)
			m.goal = W(s, base)
			m.top = 5.0
			m.stance = "rede" if defend and base.y < 1.2 else ("baixa" if base.y > 4.0 else "base")


# ------------------------------------------------------------------ rodízio

## Quem está na rede (posições 2, 3 e 4) no rodízio atual do lado s. Na praia, os dois.
func _front(s: int) -> Array:
	if beach:
		return [0, 1]
	var k := int(rot[s]) % 6
	return [SEQ[(1 + k) % 6], SEQ[(2 + k) % 6], SEQ[(3 + k) % 6]]


## Ponteiro da rede e ponteiro do fundo.
func _oh(s: int, front: bool) -> int:
	var f := 1 in _front(s)
	return (1 if f else 5) if front else (5 if f else 1)


## Lugar de espera de cada um (x para a direita do time, z para o fundo), conforme o rodízio.
func _home(s: int, i: int) -> Vector2:
	if beach:
		return HOME2[i]
	var fr := _front(s)
	match i:
		0: return Vector2(1.0, 1.0)
		2: return Vector2(-0.2, 1.6)
		4: return Vector2(0.2, 6.8)
		3: return Vector2(3.0, 2.4) if 3 in fr else Vector2(3.2, 5.6)
	return Vector2(-3.1, 2.6) if i in fr else Vector2(-3.0, 6.0)


## Lugar na defesa: os três da rede para o bloqueio, os outros no fundo.
func _def(s: int, i: int) -> Vector2:
	var fr := _front(s)
	match i:
		2: return Vector2(0.0, 0.9)
		4: return Vector2(0.0, 7.4)
		0, 3: return Vector2(3.0, 0.9) if i in fr else Vector2(3.3, 5.4)
	return Vector2(-3.0, 0.9) if i in fr else Vector2(-3.3, 5.4)


# ------------------------------------------------------------------ voo da bola

## g acima de 9,8 pede bola que gira para a frente e mergulha; w é o balanço da bola flutuante.
func _launch(p0: Vector3, p1: Vector3, T: float, g := 9.8, w := 0.0) -> void:
	var dir := Vector3(p1.x - p0.x, 0, p1.z - p0.z)
	var top := Vector3.UP.cross(dir).normalized() * ((g - 9.8) * 14.0)
	var f := Voo.para(_ball_type(), p0, p1, T, top, w * 12.0)
	fl = {"p0": p0, "v": f.V[0], "g": g, "T": T, "w": w, "wk": 1.0, "voo": f}
	tb = 0.0


## Voo que já tem a velocidade de saída: rebote no bloqueio, resvalo na fita.
func _loose(p0: Vector3, v: Vector3, T: float, g := 9.8, w := 0.0, wk := 1.0) -> void:
	var top := Vector3.UP.cross(Vector3(v.x, 0, v.z)).normalized() * ((g - 9.8) * 14.0)
	fl = {"p0": p0, "v": v, "g": g, "T": T, "w": w, "wk": wk, "voo": Voo.solto(_ball_type(), p0, v, T, top, w * 12.0)}


func _ball_type() -> String:
	return "praia" if beach else "volei"


func _velocity(u: float) -> Vector3:
	return (fl["voo"] as Voo).vel(u) + wind * float(fl.get("wk", 1.0)) * u


## O eixo acompanha a trajetória. A bola flutuante quase não gira,
## a viagem e a cortada mergulham com rotação para a frente.
func _spin() -> Vector3:
	if st == "saque":
		return Vector3.RIGHT * (0.65 if st_t > 1.0 else 0.0)
	if st == "ponto":
		return bw.limit_length(45.0)
	if float(fl.get("w", 0.0)) != 0.0:
		return Vector3.UP.cross(_velocity(tb)).normalized() * 0.82
	var w := (fl["voo"] as Voo).giro if fl.has("voo") else Vector3.ZERO
	if w.length_squared() > 1.0:
		return w
	# passe e levantamento: giro preguiçoso, que a manchete deixa
	var v := _velocity(tb) if fl.has("voo") else Vector3.ZERO
	return Vector3.UP.cross(v).normalized() * clampf(Vector2(v.x, v.z).length() * 0.45, 0.5, 9.0)


func _bpos(u: float) -> Vector3:
	return (fl["voo"] as Voo).pos(u) + _drift(u)


## Quanto o vento empurrou a bola depois de u segundos de voo.
func _drift(u: float) -> Vector3:
	return wind * float(fl.get("wk", 1.0)) * 0.5 * u * u


func _is_out(L: Vector3) -> bool:
	return absf(L.x) > HW + 0.10 or absf(L.z) > HL + 0.10


## Instante em que a bola passa pela altura h na descida.
func _descending(h: float) -> float:
	var f: Voo = fl["voo"]
	var T := float(fl["T"])
	for i in range(f.P.size() - 1, 0, -1):
		if f.P[i - 1].y > h and f.P[i].y <= h:
			return _root(func(u: float) -> float: return h - f.pos(u).y, (i - 1) * T / (f.P.size() - 1), i * T / (f.P.size() - 1))
	return T if f.P[-1].y > h else 0.0


## Bissecção: `f` negativa em a e positiva em b.
static func _root(f: Callable, a: float, b: float) -> float:
	for i in 22:
		var m := (a + b) * 0.5
		if float(f.call(m)) < 0.0:
			a = m
		else:
			b = m
	return (a + b) * 0.5


## Estima arrancada, troca de direção e recuperação com base na
## velocidade atual. Na areia a aceleração disponível é menor.
func _arrival(m: Mover, target: Vector3) -> float:
	var path := Vector3(target.x - m.p.x, 0.0, target.z - m.p.z)
	var distance := maxf(0.0, path.length() - 0.55)
	var limit := 6.2 * m.pace
	var initial := clampf(m.v.dot(path.normalized()), -limit, limit)
	var acc := maxf(1.0, m.acc * 0.86)
	var vmax := minf(sqrt(initial * initial + 2.0 * distance * acc), limit)
	var run := (vmax - initial) / acc
	var cruise := maxf(0, distance - run * (initial + vmax) * 0.5) / limit
	var recover := 0.32 if m.air() else 0.0
	if m.k >= 0.0 and m.keys == _dive:
		recover += maxf(0.0, 1.27 - m.k)
	return run + cruise + recover


## Decide pelo peixinho ainda a tempo de lançar o corpo. Recalcula
## a posição da bola baixa na trajetória real, sem mover a bola.
func _dig_plan(m: Mover) -> void:
	nx["read"] = true
	var low_time := _descending(0.205)
	var low := _bpos(low_time)
	var left := low_time - tb
	var stop := minf(maxf(left, 0.0), m.v.length() / maxf(1.0, m.acc))
	var slide := m.v * stop * 0.5
	var reach := m.dist(low - slide)
	if m.air() or m.dist(nx["pos"]) < 1.24 or reach < 1.12 or left < 0.085:
		return
	nx["dive"] = true
	nx["t"] = low_time
	nx["pos"] = low


func _receive(s: int, hard: float) -> void:
	var th := _descending(0.80)
	var pd := _bpos(th)
	var best := 1e9
	var bi := 0
	for i in N:
		var m: Mover = M[s][i]
		var c := _arrival(m, pd)
		if i == 0 and not beach:
			c += 0.30
		if i == 4 and not beach:
			c -= 0.12      # o líbero chama a bola
		if s == last and i == last_i:
			c += 9.0
		if c < best:
			best = c
			bi = i
	nx = {"kind": "dig", "s": s, "i": bi, "t": th, "pos": pd, "hard": hard}
	var m: Mover = M[s][bi]
	m.release()


## O direcional esquerdo move e permite corrigir a mira até o contato.
## Um gesto com o direito aponta e toca sem desviar a corrida.
func _read_control() -> void:
	var flick := Ctl.flick
	var key := ""
	for b: String in ["a", "x", "b", "y"]:
		if Ctl.hit(b):
			key = b
			break
	if key.is_empty() and flick.is_zero_approx():
		return
	press_t = t
	press_k = "a" if key.is_empty() else key
	directed = not flick.is_zero_approx()
	press_d = flick if directed else Ctl.dir


func _aim() -> Vector2:
	if not directed and Ctl.dir.length_squared() > 0.0225:
		return Ctl.dir
	return press_d


## Correção proporcional. Mesmo o primeiro terço do curso da alavanca
## serve para ajustar a passada e o deslocamento lateral do bloqueio.
func _chase_speed(to: Vector3, stick: Vector2) -> float:
	var base := 6.2 * byd(1.05, 0.86, 0.70)
	var push := maxf(0, Vector3(stick.x, 0, -stick.y).dot(to.normalized()))
	return lerpf(base, 7.6, push * smoothstep(0.20, 0.80, to.length()))


func _tick(dt: float) -> void:
	st_t += dt
	_read_control()
	match st:
		"saque":
			_serve(dt)
		"jogo":
			tb += dt
			_play_ball()
			bp = _bpos(minf(tb, float(fl["T"])))
		"ponto":
			tb += dt
			_loose_ball(dt)
			if absf(bp.z) < 0.11 and absf(bp.x) < HW + 0.4 and bp.y < NET and bp.y > NET - 1.0:
				var side := signf(_bp0.z)
				if side * pv.z < 0.0:
					if draw_anim:
						net.strike(bp, pv)
					bp.z = 0.11 * side
					pv.z *= -0.13
					pv.y *= 0.64
			_ask_review()
			if st == "ponto" and (st_t > (1.9 if rally < 6 else 2.4) + (0.9 if _can_ask() else 0.0) + (1.5 if SaqueVolei.vale() else 0.0) or SaqueVolei.vale() and st_t > 0.9 and not Ctl.bot_on and Ctl.hit("a")):
				_after_point()
		"tempo":
			_timeout_step()
		"desafio":
			_challenge_step()
	if sand != null:
		sand.track(ath, dt)
	if draw_anim and dt > 0.0:
		# a rede cede e volta quando a bola encosta
		net.advance(bp, (bp - _bp0) / dt, dt, st == "saque" or nx.get("kind", "") == "rede")
	_bp0 = bp
	_guide(dt)
	ida.velha(dt)
	_no_ar(dt)
	_step_movers(dt)
	toque.guia(dt)
	if not ref2_st.is_empty():
		var rz := clampf(bp.z * 0.12, -0.8, 0.8)
		PropsLutas.ref_step(ath[-1], ref2_st, dt, Vector3(HW + 1.2, 0, rz), bp, 1.5)
	for i in flags.size():
		var f: Node3D = flags[i]
		f.rotation.y = atan2(-wind.z, wind.x) + sin(t * (3.0 + wind.length() * 3.0) + i) * (0.35 - 0.2 * minf(wind.length(), 1.0))
	ball.position = bp
	var spin := _spin() if not st in ["tempo", "desafio"] else Vector3.ZERO
	if spin.length_squared() > 0.0001:
		ball.rotate(spin.normalized(), dt * spin.length())
	_cams()


## Depois do ponto a bola segue as mesmas contas: arrasto, quique com atrito e giro, e para nas placas do fundo.
func _loose_ball(dt: float) -> void:
	var kd := _ball_type()
	var q := Bola.passo(kd, bp, pv, bw, wind, dt)
	bp = q[0]
	pv = q[1]
	bw = q[2]
	if bp.y < 0.11:
		bp.y = 0.11
		var floor_ := Piso.de("areia" if beach else "madeira")
		if absf(pv.y) > 0.7:
			if absf(pv.y) > 1.2 and not beach:
				Sfx.play("quique", clampf(absf(pv.y) * 0.08, 0.1, 0.6))
			var o := Bola.quica(kd, pv, bw, Vector3.UP, floor_)
			pv = o[0]
			bw = o[1]
		else:
			pv.y = 0.0
			pv = Bola.rola(pv, floor_, dt)
			bw = Vector3.UP.cross(pv) / 0.11
	# placas em volta da área livre
	var lim := Vector2(8.2, 12.2) if beach else Vector2(11.7, 15.7)
	if bp.y < 1.0:
		if absf(bp.x) > lim.x and bp.x * pv.x > 0.0:
			pv.x *= -0.42
		if absf(bp.z) > lim.y and bp.z * pv.z > 0.0:
			pv.z *= -0.42


func _can_ask() -> bool:
	return not review.is_empty() and int(review["w"]) == 1 and desafios[0] > 0


func _ask_review() -> void:
	if review.is_empty() or st_t < 0.35:
		return
	if _can_ask() and Ctl.hit("y"):
		_challenge(0)
	elif review.get("rival", false) and st_t > 0.95:
		_challenge(1)


func _step_movers(dt: float) -> void:
	if draw_anim:
		if vida == null:
			vida = Vida.new(int(rng.seed) & 0xffff)
		# no rali ninguém relaxa; entre um ponto e outro a equipe vive
		vida.step(M, bp, null, st, st in ["jogo", "saque"], 99.0, clampf(rally / 14.0, 0.0, 0.7), dt)
	var calma := st == "saque" and ida.fase != ""
	for s in 2:
		for m: Mover in M[s]:
			if calma and m != M[server][srv]:
				m.top = minf(m.top, 1.3 + 0.45 * Vector2(m.goal.x - m.p.x, m.goal.z - m.p.z).length())      # voltam andando
				m.face = Vector3(m.p.x, 0, 0)
				m.watch = ida._vp if m == ida._gari else null
				m.step(dt, draw_anim)
				continue
			if calma:
				m.watch = bp
				m.step(dt, draw_anim)
				continue
			m.face = Vector3(bp.x, 0, bp.z) if st != "saque" else Vector3(m.p.x, 0, 0)
			if m.k >= 0.0 and m.keys == _dive:
				# No chão, o olhar acompanha a bola sem girar o corpo inteiro.
				m.face = m.ct if m.k < 0.35 else null
			m.watch = bp if st != "saque" else null      # os olhos seguem a bola
			if s == 0 and st == "jogo" and m.air() and absf(toque.braco) > 0.05 and str(nx.get("kind", "")) == "atk" and int(nx["s"]) == 0 and int(nx["i"]) == int(m.data["i"]):
				m.face = m.p + Vector3(toque.braco * 2.6, 0, -4.0)      # o tronco abre para onde a mão vai bater
			if st == "tempo":
				m.face = W(s, Vector2((HW + 1.5) * (1.0 if s == 0 else -1.0), 5.0))
				m.watch = null
			if st == "ponto" and chatting() and m.k < 0.0 and m.a in [_speaker, _listener]:
				var partner := _speaker if m.a == _listener else _listener
				m.face = partner.position
				m.watch = partner.position + Vector3.UP * partner.height() * 0.93
			m.step(dt, draw_anim)


# ------------------------------------------------------------------ saque

func _serve(dt: float) -> void:
	var m: Mover = M[server][srv]
	m.stance = "base"
	if beach:
		# o parceiro na rede mostra o sinal de bloqueio nas costas; {l} muda o sinal antes do nosso saque
		var bk: Mover = M[server][1 - srv]
		bk.goal = W(server, DEF2[0])
		if st_t > 0.3 and bk.at_goal(0.4) and not (bk.k >= 0.0 and bk.keys == SIGNAL):
			bk.act(SIGNAL, 0.0, 9.0)
		if server == 0 and Ctl.hit("l"):
			bcall[0] = CALLS[(CALLS.find(bcall[0]) + 1) % 3]
			hud.pop(CALL_TXT[bcall[0]], Hud.TEAL, Vector2(hud.W * 0.5, hud.H * 0.24), 0.9)
	if st_t < 0.95 and st_t > 0.15:
		if tempos[0] > 0 and Ctl.hit("r"):
			_timeout(0)
			return
		if tempos[1] > 0 and mom > 0.62 and streak[0] >= 3:
			_timeout(1)
			return
	if ida.passo(m, dt):
		st_t = minf(st_t, 0.7)
		press_t = -9.0
		return
	_return_left = maxf(0.0, _return_left - dt)
	if st_t >= 0.7 and st_t < 1.0 and (_return_left > 0.0 or (serve_w < 2.4 and not (m.at_goal(0.35) and m.v.length() < 0.9))):
		# só lança a bola depois de chegar ao fundo e se virar para a quadra
		serve_w += st_t - 0.7
		st_t = 0.7
	if st_t < 1.0:
		press_t = -9.0
		var palm := m.a.palm(0) + Vector3(0, 0.12, 0)
		if _return_left > 0.0:
			# A devolução viaja por baixo da rede. A bola só sobe para
			# a mão no fim, quando o sacador já recuou para o fundo.
			var u := 1.0 - _return_left / _return_time
			bp = _return_from.lerp(palm, u)
			bp.y = lerpf(_return_from.y, palm.y, 1.0 - smoothstep(0.0, 0.36, _return_left))
		else:
			bp = palm
		_toss_offset = bp - m.p
		return
	ida.solta_maos(m)
	serve_u = (st_t - 1.0) / 0.95
	var power := serve_u
	if m.k < 0.0 and serve_u <= 0.45:
		# lança a bola para a frente e corre atrás dela: três passos até o salto, sem pisar na linha
		m.go(W(server, Vector2(1.8, HL + (1.15 if not beach else 0.95))), 5.6)
	if m.k < 0.0 and serve_u > 0.45:
		m.hands = 1
		m.act(_spike_keys, 0.0, 0.9, null, 0.35, 0.35 / 0.52)
		m.leap(0.38, 0.52)
		m.goal = m.p + W(server, Vector2(0, -0.8))
	var hand: Vector3 = m.p + W(server, Vector2(0.10, -0.55)) + Vector3(0, HC - 0.45, 0)
	var h0 := m.p + _toss_offset
	var u := clampf(power, 0, 1.0)
	bp = h0.lerp(hand, u) + Vector3(0, 5.2 * u * (1.0 - u), 0)
	var go := false
	var q := 0.6
	var kd := "a"
	var dx := 0.0
	var depth := 0.0
	if server == 0:
		# No fácil, armazena o comando ainda no lançamento da bola.
		var window := byd(0.55, 0.15, 0.05)
		if press_t >= 0.0 and t - press_t < window and serve_u >= byd(0.86, 0.69, 0.55):
			q = clampf(1.0 - absf(serve_u - 1.0) * byd(2.0, 2.6, 2.6), 0.05, 1.0)
			kd = press_k
			dx = _aim().x
			depth = _aim().y
			go = true
		elif serve_u > 1.22:
			go = true
			q = byd(0.52, 0.25, 0.25)
	elif serve_u >= 1.0:
		go = true
		q = clampf(rng.randfn(0.55 + 0.3 * lv(), 0.16), 0.02, 1.0)
		var r := rng.randf()
		kd = "x" if r < 0.3 + 0.3 * lv() else ("y" if r < 0.75 else "a")
		dx = rng.randf_range(-1, 1)
	if not go:
		return
	Sfx.play("soco", 0.7, 1.3)
	toque.tocou(m, "saque")
	st = "jogo"
	st_t = 0.0
	rally = 1
	last = server
	last_i = srv
	touch = 0
	press_t = -9.0
	ring_u = -1.0
	var o := 1 - server
	var sgn := 1.0 if server == 0 else -1.0
	var fail: float = {"a": 0.10, "y": 0.14}.get(kd, 0.24)
	if server == 0 and q > 0.88:
		hud.pop("SAQUE PERFEITO!", Hud.GOLD, Vector2(hud.W * 0.5, hud.H * 0.3))
	if q < fail:
		_net_fault(server)
		return
	var risk := side_plan(server)
	var L := Vector3(dx * HW * 0.82 + rng.randfn(0, (0.25 + 0.6 * (1.0 - q)) * (1.0 + 0.46 * risk)), 0.11, -sgn * (HL * 0.78 + rng.randfn(0, 0.3) + (1.0 - q) * rng.randf_range(-1.2, 1.4)))
	var T := (1.30 if kd == "a" else (0.88 if ev["sexo"] == "m" else 0.95)) * lerpf(1.12, 0.94, q)
	if kd == "b":
		L.z = -sgn * HL * 0.40
		T = 1.35
	elif kd == "y":
		T = 1.16
	if server == 0:
		# Para trás, saque curto. Para a frente, procura a linha de fundo.
		L.z -= depth * HL * (0.12 if depth > 0.0 or kd == "b" else 0.28)
		if dif == 0 and q >= 0.5:
			L.x = clampf(L.x, -HW + 0.36, HW - 0.36)
			L.z = clampf(L.z, -HL + 0.42, -1.55)
	out = _is_out(L)
	# viagem mergulha com o giro; flutuante vem sem giro e balança
	_launch(bp, L, T, 13.0 if kd == "x" else 9.8, (rng.randf_range(0.16, 0.34) * (1.0 if rng.randf() < 0.5 else -1.0)) if kd == "y" else 0.0)
	fl["wk"] = {"x": 0.6, "y": 1.6}.get(kd, 1.0)
	if _tape(server, q, fail + 0.18 + risk * 0.09):
		return
	_lift_over()
	if risk != 0.0:
		# A bola tensa recebe rotação para mergulhar depois da rede.
		# Ajuste o tempo só após garantir a altura, preservando o arco
		# com g·T² constante. O saque colocado fica mais alto.
		var ratio := 1.0 - 0.09 * risk
		var gravity := float(fl["g"]) / minf(1.0, ratio * ratio)
		var drift := float(fl["wk"])
		_launch(bp, L, float(fl["T"]) * ratio, gravity, float(fl["w"]))
		fl["wk"] = drift
	if beach:
		out = _is_out(_bpos(float(fl["T"])))
		for mm: Mover in M[server]:
			if mm.k >= 0.0 and mm.keys == SIGNAL:
				mm.release()
	_radar("Saque")
	slow = 0.92 if o == 0 else 1.0
	_shape("saque")
	_receive(o, float({"x": 0.42, "y": 0.28}.get(kd, 0.12)) * q)
	note("saque %d q=%.2f %s" % [server, q, kd])


## Instante em que a bola cruza o plano da rede, com vento e efeito. -1 quando não cruza.
func _cross_time() -> float:
	var f: Voo = fl["voo"]
	var n := f.P.size() - 1
	var dt := float(fl["T"]) / n
	var side := signf(f.P[0].z)
	if side == 0.0:
		return -1.0
	for i in range(1, n + 1):
		if (f.P[i].z + _drift(i * dt).z) * side <= 0.0:
			return _root(func(u: float) -> float: return -_bpos(u).z * side, (i - 1) * dt, i * dt)
	return -1.0


## Garante que o voo passe por cima da rede.
func _lift_over() -> void:
	for i in 20:
		var v: Vector3 = fl["v"]
		var p0: Vector3 = fl["p0"]
		if absf(v.z) < 0.01 or signf(p0.z) == signf(_bpos(float(fl["T"])).z):
			return
		var tn := _cross_time()
		if tn <= 0 or _bpos(tn).y > NET + 0.16:
			return
		var wk := float(fl.get("wk", 1.0))
		_launch(p0, _bpos(float(fl["T"])) - _drift(float(fl["T"])), float(fl["T"]) * 1.05, float(fl["g"]), float(fl.get("w", 0.0)))
		fl["wk"] = wk


## Um ataque ou saque mal encaixado perde altura. Se pegar na fita
## por cima, a bola passa curta e exige uma nova leitura de quem recebe.
func _tape(s: int, quality: float, threshold: float) -> bool:
	if quality > threshold:
		return false
	var a: Vector3 = fl["p0"]
	var v: Vector3 = fl["v"]
	if absf(v.z) < 0.1 or a.z * v.z >= 0.0:
		return false
	var tn := _cross_time()
	if tn <= 0.025 or tn >= float(fl["T"]):
		return false
	var pos := _bpos(tn)
	var gap := pos.y - NET - (threshold - quality) * minf(2.2, tn * 12.0)
	if gap > 0.11 or absf(pos.x) > HW + 0.4:
		return false
	gap = maxf(-0.65, gap)
	v.y += (NET + gap - pos.y) / tn
	_loose(a, v, tn, float(fl["g"]), 0.0, float(fl["wk"]))
	nx = {"kind": "rede", "s": s, "t": tn, "gap": gap}
	return true


func _net_fault(s: int) -> void:
	var p1 := Vector3(lerpf(bp.x, 0.0, 0.2), NET - 0.35, 0.10 if s == 0 else -0.10)
	_launch(bp, p1, maxf(0.22, bp.distance_to(p1) / 14.0))
	nx = {"kind": "rede", "s": s, "t": fl["T"]}


# ------------------------------------------------------------------ toques

## Velocidade restante conforme a fração da bola acima da fita.
func _after_net(v: Vector3, gap: float) -> Vector3:
	if gap <= 0.0:
		return Vector3(v.x * 0.16, minf(0.0, v.y) * 0.3, -v.z * 0.10)
	var k := smoothstep(0.0, 0.11, gap)
	var keep := lerpf(0.14, 0.90, k)
	return Vector3(v.x * keep, lerpf(1.55, v.y * 0.58, k), v.z * keep).limit_length(v.length())


func _play_ball() -> void:
	var T := float(fl["T"])
	if not nx.is_empty():
		var s: int = nx["s"]
		var tn := float(nx["t"])
		match str(nx["kind"]):
			"bloqueio":
				if tb >= tn:
					bp = _bpos(tn)
					toque.tocou(nx["m"], "bloqueio")
					_blocked(s, nx["m"], bp.x, float(nx["tim"]))
				return
			"rede":
				if tb >= T:
					Sfx.play("rede", 0.8)
					last = s
					bp = _bpos(T)
					var gap := float(nx.get("gap", -0.35))
					var incoming := _velocity(T)
					if draw_anim:
						net.strike(bp, incoming)
					var v := _after_net(incoming, gap)
					var dt := _rebound(v)
					out = gap <= 0.0 or _is_out(_bpos(dt))
					nx = {}
					if gap > 0.0:
						hud.pop("NA FITA!", Hud.WHITE, Vector2(hud.W * 0.5, hud.H * 0.27), 0.65)
						_receive(1 - s, clampf(v.length() * 0.035, 0.14, 0.58))
						slow = 0.78 if s == 1 else 1.0
				return
			"dig":
				if not _leave_long(s):
					if tn - tb < 0.35 and not nx.has("read"):
						_dig_plan(M[s][nx["i"]])
						tn = float(nx["t"])
					_prep(tn - tb, _dive if nx.get("dive", false) else _dig_keys)
				if tb >= tn:
					bp = _bpos(tn)
					var quem: Mover = M[s][nx["i"]]
					var antes := rally
					var p0 := bp
					_dig()
					if rally != antes:
						_toca(quem, "dig", p0)
			"set":
				_prep(tn - tb, _set_keys if not nx.has("salva") else _dig_keys)
				if tb >= tn:
					bp = _bpos(tn)
					if (M[s][nx["i"]] as Mover).dist(nx["pos"]) < 1.2:
						toque.tocou(M[s][nx["i"]], "set" if not nx.has("salva") else "dig")
					_lift()
			"atk":
				_approach(tn - tb)
				if tb >= tn:
					bp = _bpos(tn)
					toque.tocou(M[s][nx["i"]], "atk")
					_attack()
	if tb >= T and st == "jogo" and (nx.is_empty() or str(nx["kind"]) == "dig"):
		_floor()


func _toca(m: Mover, kd: String, onde: Vector3) -> void:
	var agora := bp
	bp = onde
	toque.tocou(m, kd)
	bp = agora


## Depois da pose resolvida, a bola encosta na mão de quem toca nela.
func _after_pose(_dt: float) -> void:
	toque.encosta()


## O cotovelo abre para o lado no peixinho. A palma esquerda serve de
## apoio enquanto a direita busca a bola e, em seguida, as duas freiam.
static func _dive_keys() -> Array:
	var keys := Plays.DIVE.duplicate(true)
	# A perna de trás sobe primeiro. Só recolhe o pé da frente depois
	# de elevar a bacia, deixando espaço para a passagem do joelho.
	keys.insert(1, [0.105, Athlete.sample_keys(keys, 0.105)])
	keys.insert(5, [1.11, Athlete.sample_keys(keys, 1.11)])
	keys[1][1]["hip"] = Vector3(0, 0.64, 0.20)
	keys[5][1]["hip"] = Vector3(0, 0.47, 0.66)
	keys[6][1]["hip"] = Vector3(0, 0.63, 0.62)
	keys[6][1]["rot"] = Vector3(39, 0, 0)
	# Inclinação da coxa no mundo, altura do tornozelo e ponta do pé.
	var left := [Vector3(-55,0.088,0), Vector3(-12,0.15,0), Vector3(56,0.22,0.82),
		Vector3(79,0.25,1), Vector3(84,0.14,1), Vector3(51,0.14,0.67),
		Vector3(-47,0.10,0), Vector3(-38,0.085,0)]
	var right := [Vector3(-28,0.15,0), Vector3(19,0.23,0.28), Vector3(63,0.34,0.92),
		Vector3(83,0.37,1), Vector3(86,0.18,1), Vector3(46,0.17,0.66),
		Vector3(2,0.19,0.08), Vector3(-27,0.086,0)]
	for i in keys.size():
		var frame: Array = keys[i]
		var k: Dictionary = frame[1]
		for field in ["flf", "frf"]:
			k.erase(field)
		k["leg_l"] = left[i]
		k["leg_r"] = right[i]
		k["bounded"] = true
		var t: float = frame[0]
		var low := smoothstep(0.02, 0.25, t) * (1.0 - smoothstep(1.24, 1.6, t))
		k["head"] = (k["head"] as Vector3) - Vector3.RIGHT * 9.0 * low
		for hand: String in ["hl", "hr"]:
			var side := 1.0 if hand == "hl" else -1.0
			k[hand + "p"] = Vector3(side, lerpf(-0.64, 0.12, low), -0.32)
			k[hand + "f"] = Vector3(0.08 * side, -0.15, 1.0)
			k[hand + "n"] = Vector3.DOWN
			var target: Vector3 = k[hand]
			# A mão de defesa desliza sob a bola. A outra se abre para
			# receber o peso no pouso e ajudar na recuperação.
			if hand == "hr" and (i == 3 or i == 4):
				target.z = 1.61 if i == 3 else 1.54
				target.y = 0.108
				k[hand + "f"] = Vector3(0.02, 0.04, 1.0)
				k[hand + "p"] = Vector3(-0.84, 0.15, -0.24)
			if hand == "hl" and i == 3:
				target.x = 0.35
				target.y = 0.092
			target.y = maxf(target.y, 0.086)
			k[hand] = target
	return keys


## Prepara o toque: corre até a bola e arma o movimento para a hora certa.
func _prep(left: float, kk: Array) -> void:
	var m: Mover = M[nx["s"]][nx["i"]]
	if left < 0.35 and m.k < 0.0 and not nx.has("armou"):
		nx["armou"] = true
		m.hands = 1 if kk == _dive else 2
		m.ct_off = [Vector3(0.04, -0.10, 0.02), Vector3(-0.04, -0.10, 0.02)] if kk == _dig_keys else ([Vector3(0.12, -0.02, -0.05), Vector3(-0.12, -0.02, -0.05)] if kk == _set_keys else [Vector3.ZERO, Vector3(0, -0.095, 0)])
		m.act(kk, 0.35 - maxf(left, 0.02), -1.0, nx["pos"], 0.35)
		if kk == _dive:
			m.freeze = true
			# Impulso final. A frenagem do próprio Mover dissipa a
			# velocidade na areia ou no piso, sem transportar a raiz.
			var to := (nx["pos"] as Vector3) - m.p
			to.y = 0.0
			var extra := maxf(to.length() - m.a.hip_h * 1.57, 0.0)
			var speed := minf(sqrt(2.0 * m.acc * extra), 5.6)
			m.v = m.v.move_toward(to.normalized() * speed, 2.7)


## Qualidade do toque do jogador pela hora do aperto. -1 = não apertou.
func _timing(w := 0.36) -> float:
	var e := t - press_t
	var ideal := byd(0.195, 0.12, 0.10)
	w *= byd(1.18, 1.0, 1.0) * (1.0 + 0.09 * mom + (0.08 if tip_left > 0 else 0.0))
	if e > w + ideal + 0.02 or press_t < 0.0:
		return -1.0
	return clampf(1.0 - maxf(0.0, e - ideal) / w, 0.12, 1.0)


func _praise(q: float) -> void:
	if q > 0.88:
		hud.pop("PERFEITO!", Hud.GOLD, Vector2(hud.W * 0.5, hud.H * 0.32), 0.8)


## Sem pedido explícito, não lança o atleta em uma bola que sai.
func _leave_long(side: int) -> bool:
	return side == 0 and dif == 0 and out and _timing(0.525) < 0.0


## Segurar a manchete ajuda no fácil. O toque preciso continua melhor
## e o jogador pode deixar uma bola longa sair sem acionar a defesa.
func _first_touch(hard: float, held: bool) -> float:
	var pt := _timing(0.42 * byd(1.25, 1.0, 0.85))
	if dif == 0:
		if out and pt < 0.0:
			return -1.0
		if held:
			return maxf(pt, 0.57)
		if pt < 0.0 and hard < 0.50:
			return 0.42
	if dif == 1 and pt < 0.0 and hard < 0.3:
		return 0.30
	return pt


func _dig() -> void:
	var s: int = nx["s"]
	var m: Mover = M[s][nx["i"]]
	var d := m.dist(nx["pos"])
	var hard := float(nx["hard"])
	var q := 0.0
	var ok := false
	if s == 0:
		var pt := _first_touch(hard, Ctl.held("a"))
		if pt < 0.0:
			nx = {}
			return
		var lim := byd(2.3, 1.9, 1.6)
		# pancada exige tempo: atrasado, a bola espirra do braço
		ok = d < lim and pt > hard * byd(0.3, 0.6, 0.75)
		q = pt * (1.0 - 0.5 * smoothstep(0.7, lim, d)) - hard * byd(0.19, 0.35, 0.35) * rng.randf()
		if ok:
			_praise(q)
	else:
		var L := lv()
		ok = d < 2.05 and rng.randf() < lerpf(0.74, 0.99, L) + (0.07 if rally == 1 else 0.0) - hard * (0.28 if not beach else 0.24) - maxf(0.0, d - 0.8) * 0.24
		q = clampf(rng.randfn(0.50 + 0.35 * L - hard * 0.3 - maxf(0.0, d - 0.8) * 0.2, 0.14), 0.0, 1.0)
		if out and rng.randf() < 0.55 + 0.3 * L:
			ok = false        # deixou sair
	var veio := _velocity(tb).limit_length(26.0)
	if not ok:
		nx = {}
		if d < 0.9 and hard > 0.35 and not m.air():
			# a bola explode no corpo: dobra para trás e fecha o olho
			m.contact(veio * 0.085, clampf(bp.y / 1.7, 0.2, 0.95), 0.45 if m.p.x > bp.x else -0.45)
		note("defesa falhou %d d=%.2f" % [s, d])
		return
	out = false
	Sfx.play("soco", 0.5 + 0.35 * hard, 1.6 - 0.35 * hard)
	if not nx.get("dive", false):
		# amortece a pancada com o quadril: quanto mais forte veio, mais o corpo cede
		m.contact(veio * (0.030 + 0.030 * hard), 0.52, 0.0)
	touch = 1
	last = s
	last_i = nx["i"]
	rally += 1
	press_t = -9.0
	if nx.get("dive", false):
		note("peixinho %d" % s)
		hud.pop("PEIXINHO!", Hud.TEAL, Vector2(hud.W * 0.5, hud.H * 0.25), 0.78)
	elif hard > 0.6 and q > 0.3:
		cheer(0.7)
		hud.pop("QUE DEFESA!", Hud.TEAL, Vector2(hud.W * 0.5, hud.H * 0.25), 0.9)
	if q < 0.10:
		# espirrou para fora
		var a := rng.randf_range(-1, 1)
		_launch(bp, Vector3(signf(a) * (HW + 1.6 + 1.6 * absf(a)), 0.11, bp.z * 0.8 + W(s, Vector2(0, rng.randf_range(0.0, 3.0))).z), rng.randf_range(1.25, 1.75))
		out = true
		_salva(s, last_i)
		return
	if q < 0.24 and rng.randf() < 0.45:
		# passe estourado: a bola volta de graça para o outro lado
		_launch(bp, W(1 - s, Vector2(rng.randf_range(-3.0, 3.0), rng.randf_range(2.5, 6.5)), 0.11), 1.55)
		_lift_over()
		touch = 0
		_shape("ataque%d" % (1 - s))
		_receive(1 - s, 0.0)
		note("passe estourado %d" % s)
		return
	var si := (1 - last_i) if beach else (0 if last_i != 0 else 3)
	var tx := 0.9 if not beach else clampf(m.p.x * (1 if s == 0 else -1) * 0.3, -1.5, 1.5)
	var e := (1.0 - q) * (2.6 if not beach else 1.6)
	var tp := W(s, Vector2(clampf(tx + rng.randf_range(-1, 1) * e, -4.0, 4.0), clampf((1.3 if not beach else 2.4) + rng.randf() * e, 0.9, 6.5)))
	var sm: Mover = M[s][si]
	tp.y = 2.10 * sm.a.hip_h / 0.95
	_launch(bp, tp, 1.35 if not beach else 1.45)
	if beach:
		tp = _bpos(float(fl["T"]))
	nx = {"kind": "set", "s": s, "i": si, "t": fl["T"], "pos": tp, "hard": 0.0, "pq": q}
	_shape("ataque%d" % s)


## Bola espirrada para fora ainda vive: o companheiro que chega a tempo corre além da linha e a devolve para o alto.
## Sem ninguém no alcance, ela cai e o ponto acaba.
func _salva(s: int, quem: int) -> void:
	nx = {}
	var tc := _descending(0.55)
	var onde := _bpos(tc)
	if absf(onde.x) > HW + 4.2 or absf(onde.z) > HL + 4.5 or signf(onde.z) != (1.0 if s == 0 else -1.0):
		return
	var melhor := 0.34
	var i_ := -1
	for i in N:
		if i == quem:
			continue
		var folga := _arrival(M[s][i], onde) - (tc - tb)
		if folga < melhor:
			melhor = folga
			i_ = i
	if i_ < 0 or s == 1 and rng.randf() > 0.42 + 0.42 * lv():
		return
	var m: Mover = M[s][i_]
	m.release()
	m.top = 7.4
	nx = {"kind": "set", "s": s, "i": i_, "t": tc, "pos": onde, "hard": 0.0, "pq": 0.10, "salva": true, "folga": melhor}
	last = s
	press_t = -9.0
	note("buscando a bola %d d=%.1f" % [s, m.dist(onde)])
	if s == 0:
		hud.pop("AINDA DÁ! CORRE!", Hud.TEAL, Vector2(hud.W * 0.5, hud.H * 0.25), 0.9)
	slow = 0.86


## A componente dominante separa meio, ponta, saída e ataque do fundo.
static func _set_choice(aim: Vector2) -> int:
	if aim.length_squared() < 0.0625:
		return 1
	if absf(aim.y) > absf(aim.x):
		return 2 if aim.y > 0 else 4
	return 3 if aim.x > 0 else 1


func _lift() -> void:
	var s: int = nx["s"]
	var m: Mover = M[s][nx["i"]]
	var pq := float(nx["pq"])
	var d := m.dist(nx["pos"])
	var q := 0.4
	var ch := 1
	var tip := false
	var alta := false
	var salva: bool = nx.get("salva", false)
	if salva:
		slow = 1.0
		var tempo := _timing(0.52) if s == 0 else 1.0
		if d > 1.75 or tempo < 0.0 and dif > 0:
			nx = {}          # não chegou: a bola cai
			return
		out = false
		desviou = false
		cheer(0.95)
		rally += 1
		hud.pop("QUE BUSCA!", Hud.GOLD if s == 0 else Hud.CORAL, Vector2(hud.W * 0.5, hud.H * 0.27), 1.0)
		note("salvou %d" % s)
		report.tally("Bolas salvas fora da quadra", s)
	# o passe decide o cardápio: A tudo, B sem bola rápida, C só bola alta na ponta ou na saída
	grade = "A" if pq >= 0.68 else ("B" if pq >= 0.40 else "C")
	var L := lv()
	var dw := Vector3.ZERO
	if s == 0:
		var pt := _timing(0.45)
		q = 0.32 if pt < 0.0 else pt
		if pt >= 0.0:
			_praise(q)
			tip = press_k == "b"
			alta = press_k == "x"
		var aim := _aim() if pt >= 0.0 else Ctl.dir
		var dx := aim.x
		var dy := aim.y
		dw = Vector3(dx, 0, -dy)
		ch = _set_choice(aim)
		if pt >= 0.0 and press_k == "y":
			ch = 6
	else:
		q = clampf(rng.randfn(0.55 + 0.35 * L, 0.12), 0.2, 1.0)
		tip = rng.randf() < 0.03 + 0.04 * L
		var r := rng.randf()
		match grade:
			"A": ch = 1 if r < 0.32 else (2 if r < 0.52 else (3 if r < 0.74 else (4 if r < 0.86 else 6)))
			"B": ch = 1 if r < 0.45 else (3 if r < 0.80 else 4)
			_: ch = 1 if r < 0.6 else 3
		alta = grade == "C" or rng.randf() < 0.08
	if not beach:
		if grade == "B" and ch in [2, 6]:
			ch = 1
			if s == 0:
				hud.pop("PASSE B: SEM BOLA RÁPIDA", Hud.WHITE, Vector2(hud.W * 0.5, hud.H * 0.24), 0.9)
		elif grade == "C":
			if ch in [2, 4, 6]:
				ch = 1
			if s == 0 and not alta and not salva:
				hud.pop("PASSE C: SÓ BOLA ALTA", Hud.WHITE, Vector2(hud.W * 0.5, hud.H * 0.24), 0.9)
			alta = true
		# ataque de segunda só para quem está na rede
		if tip and not int(nx["i"]) in _front(s):
			tip = false
			if s == 0:
				hud.pop("LEVANTADOR NO FUNDO: NÃO PODE ATACAR", Hud.WHITE, Vector2(hud.W * 0.5, hud.H * 0.24), 1.0)
	q *= 1.0 - 0.4 * smoothstep(0.7, 2.2, d)
	q = clampf(q * lerpf(0.75, 1.05, pq), 0.1, 1.0)
	Sfx.play("soco", 0.25, 2.2)
	press_t = -9.0
	last = s
	last_i = nx["i"]
	touch = 2
	if tip:
		nx = {"kind": "atk", "s": s, "i": last_i, "t": 0.0, "pos": bp, "q": 0.6, "tip": true}
		_attack()
		return
	extra_contacts += 1
	report.tally("Levantamentos",s)
	var hi := 1
	var hx := -3.5
	var hy := 0.85
	var T := 1.30
	if beach:
		hi = 1 - last_i
		hx = clampf((M[s][hi] as Mover).p.x * (1 if s == 0 else -1) * 0.85, -2.8, 2.8)
		T = 1.30
	else:
		var fr := _front(s)
		match ch:
			1:
				hi = _oh(s, true)
			2:
				hi = 2
				hx = 0.0
				T = 0.62          # bola rápida de meio (tempo 1)
			3:
				hi = 3
				hx = 3.4
				if not 3 in fr:
					hy = 2.7      # oposto no fundo: ataca de trás da linha de 3 m
					hx = 3.0
					T = 1.15
			4:
				hi = _oh(s, false)
				hx = 0.4
				hy = 2.7
				T = 1.05
			6:
				hi = 2
				hx = 2.3
				T = 0.72          # china: o central corre por trás do levantador
		if hi == last_i:
			hi = _oh(s, true) if last_i != _oh(s, true) else 3
			hx = -3.5 if hi != 3 else 3.4
			hy = 0.85
			T = 1.30
	if alta:
		T = 1.65
		q = minf(q + 0.08, 1.0)
	if salva:
		# de longe só dá para mandar alto: o ataque sai de trás da linha de três metros
		T = 2.0
		hy = 3.3 if not beach else 2.2
	var tp := W(s, Vector2(hx + rng.randfn(0, 0.5) * (1.0 - q), hy + (1.0 - q) * rng.randf_range(0.1, 1.5)))
	tp.y = HC * lerpf(0.93, 1.0, q)
	if beach and wind != Vector3.ZERO:
		# o vento leva o levantamento: o levantador compensa (o jogador apontando contra o vento)
		var comp := 0.35 + 0.5 * L if s == 1 else lerpf(byd(0.65, 0.36, 0.30), 0.95, clampf(dw.dot(-wind.normalized()), 0.0, 1.0))
		var dr := wind * 0.5 * T * T
		_launch(bp, tp - dr * comp, T)
		var real := _bpos(T)
		var miss := Vector2(real.x - tp.x, real.z - tp.z).length()
		q *= 1.0 - 0.35 * clampf(miss / 1.2, 0.0, 1.0)
		tp = real
	else:
		_launch(bp, tp, T)
	nx = {"kind": "atk", "s": s, "i": hi, "t": T, "pos": tp, "q": q, "set": ch, "alta": alta}
	note("levantamento %d passe %s jogada %d%s" % [s, grade, ch, " alta" if alta else ""])
	_shape("ataque%d" % s)
	_cover(s, hi, tp)
	_set_block(1 - s, tp, T, ch, alta)


## Cobertura: quem ataca ganha companheiros em volta para a bola que volta do bloqueio; a defesa acompanha o lado do ataque.
func _cover(s: int, hi: int, tp: Vector3) -> void:
	if beach:
		var m: Mover = M[s][1 - hi]
		m.goal = W(s, Vector2(tp.x * (1.0 if s == 0 else -1.0) * 0.7, 2.8))
		m.stance = "baixa"
		return
	var x := tp.x * (1.0 if s == 0 else -1.0)
	var k := 0
	for i: int in [0, 2, 4, 3, 5, 1]:
		if i == hi or k >= 3:
			continue
		var a: float = [0.5, 1.4, 2.5][k]
		k += 1
		var m: Mover = M[s][i]
		m.goal = W(s, Vector2(clampf(x - signf(x + 0.01) * sin(a) * 2.1, -HW, HW), 1.2 + absf(cos(a)) * 2.2))
		m.stance = "baixa"
	for i: int in [3, 4, 5]:
		var m: Mover = M[1 - s][i]
		var lean := defense_read * lv() if s == 0 else Vector3.ZERO
		m.goal.x = clampf(m.goal.x + tp.x * 0.22 + lean.z * 1.40, -HW + 0.4, HW - 0.4)
		if s == 0 and m.goal.z < -3.0:
			m.goal.z = clampf(m.goal.z + lean.y * 1.7, -HL + 0.50, -2.9)


## Prepara o bloqueio do lado s contra o ataque em tp daqui a T segundos. Bola rápida pega bloqueio simples e
## atrasado; bola alta dá tempo de fechar duplo ou triplo. Na praia o bloqueador segue o sinal combinado.
func _set_block(s: int, tp: Vector3, T: float, ch: int, alta := false) -> void:
	blk = [[], []]
	var L := lv() if s == 1 else 0.6
	if beach:
		_beach_block(s, tp, T, L)
		return
	var cand: Array = []
	for i: int in _front(s):
		cand.append([absf((M[s][i] as Mover).p.x - tp.x), i])
	cand.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var quick := ch in [2, 6]
	var n := 1 if quick else (mini(3, cand.size()) if alta else (2 if rng.randf() < 0.45 + 0.4 * L else 1))
	for k in n:
		var m: Mover = M[s][cand[k][1]]
		var gx := tp.x + (0.0 if k == 0 else 0.62 * (1.0 if k == 1 else -1.0) * signf(m.p.x - tp.x + 0.001))
		if s == 1:
			gx += signf(tp.x) * defense_read.x * L * 0.38
		if s == 1 and rng.randf() > 0.45 + 0.45 * L:
			gx += rng.randf_range(-1.4, 1.4)
		m.goal = Vector3(clampf(gx, -HW, HW), 0, 0.55 if s == 0 else -0.55)
		m.top = 4.4
		m.stance = "rede"
		var late := rng.randf_range(0.03, 0.10) if quick else 0.0
		blk[s].append({"m": m, "jump": T + late + rng.randfn(0.02, 0.05 + 0.10 * (1.0 - L)), "on": false, "k": k})
	if s == 0:
		my_blk = blk[0][0]["m"]


## Praia: o bloqueador fecha a paralela ou a diagonal (ou finge e recua) e o parceiro defende o outro lado.
func _beach_block(s: int, tp: Vector3, T: float, L: float) -> void:
	var c: String = bcall[s]
	var hs := signf(tp.x + 0.001)
	var zs := 1.0 if s == 0 else -1.0
	var bm: Mover = M[s][0]
	var dm: Mover = M[s][1]
	dm.top = 5.0
	dm.stance = "baixa"
	if c == "recua":
		bm.goal = Vector3(tp.x * 0.5, 0, zs * 3.0)
		bm.stance = "baixa"
		dm.goal = Vector3(-tp.x * 0.3, 0, zs * 6.0)
		my_blk = null
		return
	var gx := tp.x + hs * 0.30 if c == "linha" else tp.x - hs * 0.40
	if s == 1 and rng.randf() > 0.5 + 0.4 * L:
		gx += rng.randf_range(-0.8, 0.8)
	bm.goal = Vector3(clampf(gx, -HW, HW), 0, zs * 0.55)
	bm.top = 4.4
	bm.stance = "rede"
	dm.goal = Vector3(-hs * 1.8, 0, zs * 5.4) if c == "linha" else Vector3(hs * 2.9, 0, zs * 5.6)
	blk[s].append({"m": bm, "jump": T + rng.randfn(0.02, 0.05 + 0.10 * (1.0 - L)), "on": false, "k": 0})
	if s == 0:
		my_blk = bm


## Enquanto o atleta de quem joga está no ar a alavanca manda na mão dele: no ataque o tronco e o braço viram para onde
## ela aponta, no bloqueio as duas mãos fecham para o lado.
func _no_ar(dt: float) -> void:
	var m: Mover = null
	if st == "jogo" and not Ctl.bot_on:
		if str(nx.get("kind", "")) == "atk":
			m = M[0][nx["i"]] if int(nx["s"]) == 0 else my_blk
		elif str(nx.get("kind", "")) == "bloqueio":
			m = my_blk
	toque.comando(dt, m != null and m.air())


## Corrida e salto do atacante; salto dos bloqueadores.
func _approach(left: float) -> void:
	var s: int = nx["s"]
	var m: Mover = M[s][nx["i"]]
	var pos: Vector3 = nx["pos"]
	var back := W(s, Vector2(0, 1.0))
	if left > 0.42 and m.k < 0.0:
		# espera atrás e entra na hora
		var run := clampf((left - 0.42) * 4.2, 0.55, 3.0)
		m.go(pos + back * run - W(s, Vector2(0.16, 0)), 6.5)
	elif not nx.has("salto"):
		nx["salto"] = true
		m.hands = 1
		m.ct_off = [Vector3.ZERO, Vector3(0, -0.10, -0.06)]
		var need := maxf(0.35, pos.y - 2.08 * m.a.hip_h / 0.95 - 0.05)
		# Num levantamento tardio o contato acontece durante a subida.
		# A parábola começa no piso e preserva a altura máxima do salto.
		var tc := maxf(left, 0.2)
		m.leap(need, maxf(tc, sqrt(need / 4.9)))
		m.act(_spike_keys, 0.0, 0.9, pos, 0.35, 0.35 / maxf(left, 0.2))
		var land := pos + back * 0.22 - W(s, Vector2(0.16, 0))
		m.v = (Vector3(land.x - m.p.x, 0, land.z - m.p.z) / tc).limit_length(6.5 * m.pace)
		m.goal = land
	# bloqueio
	var o := 1 - s
	for b: Dictionary in blk[o]:
		if b["on"]:
			continue
		var bm: Mover = b["m"]
		var go := false
		var tc := 0.30
		if o == 0 and b["k"] == 0:
			if press_t >= 0.0 and t - press_t < byd(0.29, 0.105, 0.03) and left < byd(0.40, 0.57, 0.75):
				go = true
				b["jump"] = tb + tc
				press_t = -9.0
			elif dif == 0 and left <= 0.28:
				go = true
				b["jump"] = tb + tc
		elif tb >= float(b["jump"]) - tc:
			go = true
		if go:
			b["on"] = true
			bm.hands = 2
			var height := 0.62 if ev["sexo"] == "m" else 0.52
			# quem salta escolhe o lado: o corpo viaja no ar e as mãos fecham a paralela ou a diagonal
			var lado := Ctl.dir.x if o == 0 and b["k"] == 0 else 0.0
			if o == 1:
				lado = clampf((pos.x - bm.p.x) * 1.6 + defense_read.x * signf(pos.x) * 0.5, -1.0, 1.0) * lv()
			b["lado"] = lado
			b["invade"] = o == 0 and b["k"] == 0 and Ctl.dir.y > 0.55
			bm.leap(height, maxf(tc, sqrt(height / 4.9)))
			bm.act(_block_keys, 0.0)
			bm.freeze = true
			if absf(lado) > 0.2:
				bm.v.x = clampf(bm.v.x * 0.4 + lado * 1.25, -2.2, 2.2)


func _attack_depth(kd: String, aim: float) -> float:
	if kd == "b":
		return HL * clampf(0.30 + aim * 0.10, 0.2, 0.42)
	if kd == "y":
		return HL * 0.86
	return HL * clampf(0.62 + aim * 0.24, 0.3, 0.88)


func _attack() -> void:
	var s: int = nx["s"]
	var o := 1 - s
	var m: Mover = M[s][nx["i"]]
	var sq := float(nx["q"])
	var q := 0.5
	var kd := "a"
	var ax := 0.0
	var ay := 0.0
	var L := lv()
	if nx.get("tip", false):
		kd = "b"
		ax = press_d.x if s == 0 else rng.randf_range(-1, 1)
		q = 0.7
	elif s == 0:
		var pt := _timing(0.40)
		q = 0.22 if pt < 0.0 else pt
		kd = press_k if pt >= 0.0 else "a"
		var dd := _aim() if pt >= 0.0 else Ctl.dir
		ax = dd.x
		ay = dd.y
		if pt >= 0.0:
			_praise(q)
	else:
		q = clampf(rng.randfn(0.54 + 0.36 * L, 0.15), 0.08, 1.0)
		var r := rng.randf()
		var power := 0.42 if rival_style == "potência" else (0.16 if rival_style == "colocação" else 0.28)
		var change := 0.34 if rival_style == "colocação" else 0.20
		kd = "x" if r < power else ("a" if r < 1.0 - change else ("b" if r < 1.0 - change * 0.40 else "y"))
		ax = rng.randf_range(-1, 1)
		# foge do bloqueio
		if rng.randf() < 0.3 + 0.5 * L:
			ax = -signf(bp.x + rng.randf_range(-1.5, 1.5)) * rng.randf_range(0.3, 1.0)
		ay = rng.randf_range(-0.8, 0.8)
		# atacante bom enxerga o buraco na defesa
		var bg := -1.0
		for k in 1 + int(L * 4.0):
			var cx := ax if k == 0 else rng.randf_range(-1, 1)
			var cy := ay if k == 0 else rng.randf_range(-0.8, 0.9)
			var c := Vector3(cx * HW * 0.84, 0, _attack_depth(kd, cy))
			var cross := absf(bp.z) / maxf(0.1, absf(bp.z - c.z))
			var g := 9.0
			for o2: Mover in M[0]:
				# O defensor que já sai para a diagonal deixa a linha
				# livre, mesmo que ainda esteja próximo dela.
				g = minf(g, lerpf(o2.dist(c), _arrival(o2, c) * 4.8, L))
			for b: Dictionary in blk[0]:
				if kd in ["a", "x"] and b["on"]:
					g -= 1.8 * (1.0 - smoothstep(0.4, 1.0, absf((b["m"] as Mover).p.x - lerpf(bp.x, c.x, cross))))
			if g > bg:
				bg = g
				ax = cx
				ay = cy
	q *= lerpf(0.75, 1.0, sq)
	var sg := 1.0 if s == 0 else -1.0
	var deep := _attack_depth(kd, ay)
	var T := 0.60
	var hard := 0.55
	match kd:
		"x":
			T = 0.46
			hard = 0.95
			q *= 0.94
		"b":
			T = 1.05
			hard = 0.30
		"y":
			T = 1.25
			hard = 0.18
	if kd in ["a", "x"]:
		T *= 0.86 if ev["sexo"] == "m" else 0.92       # 85 a 110 km/h no contato entre os homens
	T *= lerpf(1.18, 0.95, q)
	hard *= lerpf(0.55, 1.0, q)
	var sp := 1.0 - q
	var tgt := Vector3(ax * HW * 0.84 + rng.randf_range(-1, 1) * (0.25 + sp * 1.3), 0.11, -sg * (deep + rng.randf_range(-0.6, 1.0) * (0.3 + sp * 2.2)))
	note("ataque %d %s q=%.2f sq=%.2f" % [s, kd, q, sq])
	touch = 0
	last = s
	last_i = nx["i"]
	rally += 1
	press_t = -9.0
	Sfx.play("soco", 1.0 if kd in ["a", "x"] else 0.3, 0.9 if kd == "x" else 1.05)
	if kd == "x":
		cam.shake = maxf(cam.shake, 0.22)
	if q < 0.16 and kd != "b" and rng.randf() < 0.7:
		_net_fault(s)
		return
	# Resolva primeiro o voo. Um toque na fita muda o lance antes do
	# bloqueio. Uma bola alta pode passar inteiramente acima das mãos.
	var from := bp
	var elapsed := tb
	var lift := kd in ["b", "y"]
	_launch(from, tgt, T, 13.5 if kd == "x" else (12.0 if kd == "a" else 9.8))
	fl["wk"] = {"x": 0.3, "a": 0.5}.get(kd, 1.2)
	if not lift and _tape(s, q, 0.43 if kd == "x" else 0.32):
		return
	_lift_over()
	fl["kd"] = kd
	if not lift:
		_radar("Ataque")
	var landing := _bpos(float(fl["T"]))
	out = _is_out(landing) or landing.z * sg >= 0.0
	if s == 0 and not out:
		_remember_attack(from, landing, kd)
	var cross_time := _cross_time()
	if not lift and cross_time > 0.0 and cross_time < float(fl["T"]):
		var at_net := _bpos(cross_time)
		var xc := at_net.x
		var when := elapsed + cross_time
		var hitb: Dictionary = {}
		var bestd := 9.0
		for b: Dictionary in blk[o]:
			var delta := absf(when - float(b["jump"]))
			if not b["on"] or delta > 0.24:
				continue
			var blocker: Mover = b["m"]
			var reach := blocker.a.height() * 1.27 + (0.62 if ev["sexo"] == "m" else 0.52) - 4.9 * delta * delta
			if b.get("invade", false):
				reach -= 0.07        # mãos do outro lado da rede: fecha mais e alcança menos
			if at_net.y > reach + 0.11:
				continue
			var dd := absf(blocker.p.x + (toque.braco * MaoNaBola.ALCANCE if blocker == my_blk else 0.0) - xc)
			if dd < bestd:
				bestd = dd
				hitb = b
		if bestd < 0.62:
			var tim := 1.0 - absf(when - float(hitb["jump"])) / 0.24
			var pb := (0.86 - bestd * 0.55) * lerpf(0.55, 1.0, tim) * lerpf(1.0, 0.62, q) * (byd(1.15, 1.0, 0.9) if o == 0 else lerpf(0.75, 1.05, L))
			# duplo e triplo fecham mais a rede
			var more := 0
			for b: Dictionary in blk[o]:
				if b["on"] and b != hitb and absf((b["m"] as Mover).p.x - xc) < 1.3:
					more += 1
			pb *= 1.0 + 0.16 * more
			if hitb.get("invade", false):
				pb *= 1.14
			if rng.randf() < pb:
				# mirar por fora da mão de quem bloqueia é o jeito de usar o bloqueio
				var fora := signf(ax) == signf(xc) and absf(ax) > 0.66 and absf(xc) > 1.6
				nx = {"kind": "bloqueio", "s": o, "m": hitb["m"], "t": cross_time, "tim": tim + (0.18 if hitb.get("invade", false) else 0.0),
					"usa": clampf((q - 0.42) * 0.9, 0.0, 0.46) if fora else 0.0}
				return
	if lift and o == 0:
		hud.pop("LARGADA!" if kd == "b" else "POR CIMA!", Hud.WHITE, Vector2(hud.W * 0.5, hud.H * 0.26), 0.7)
	slow = byd(0.56, 0.67, 0.80) if o == 0 and kd in ["a", "x"] else 1.0
	_receive(o, hard)


## Depois da fita ou do bloqueio a velocidade já é conhecida. O arrasto
## deve reduzir o alcance, sem acrescentar potência na saída do choque.
func _rebound(v: Vector3) -> float:
	var T := maxf(0.01, (v.y + sqrt(v.y * v.y + 19.6 * maxf(0.0, bp.y - 0.11))) / 9.8)
	_loose(bp, v, T * 1.25 + 0.05)
	T = _descending(0.11)
	# corta o voo no piso
	_loose(bp, v, maxf(T, 0.01))
	T = float(fl["T"])
	tb = 0.0
	return T


## O centro da mão fecha o ângulo, as pontas desviam a bola para fora.
static func _wall(v: Vector3, edge: float, quality: float) -> Vector3:
	var lateral := v.x * 0.32 + edge * absf(v.z) * 0.20
	var down := -maxf(1.0, absf(v.y) * 0.50 + absf(v.z) * 0.20 * quality)
	return Vector3(lateral, down, -v.z * lerpf(0.24, 0.47, quality)).limit_length(v.length() * 0.72)


func _blocked(o: int, m: Mover, xc: float, tim: float) -> void:
	extra_contacts += 1
	report.tally("Toques no bloqueio",o)
	var r := rng.randf()
	var edge := clampf((xc - m.p.x - (toque.braco * MaoNaBola.ALCANCE if m == my_blk else 0.0)) / 0.62, -1.0, 1.0)
	var incoming := _velocity(float(nx["t"]))
	var sg := 1.0 if o == 0 else -1.0
	var usa := float(nx.get("usa", 0.0))
	Sfx.play("soco", 1.0, 0.75)
	# a pancada empurra as mãos e o tronco de quem bloqueia; pega na beirada da mão, torce o ombro
	(m as Mover).contact(incoming.limit_length(24.0) * 0.062, 1.0, edge * 0.55)
	bp.z = 0.02 * sg
	last_i = m.data["i"]
	if r < 0.57 + 0.2 * tim - 0.17 * absf(edge) - usa:
		# ponto de bloqueio, com chance de cobertura
		last = o
		var T := _rebound(_wall(incoming, edge, tim))
		out = _is_out(_bpos(T))
		mom = clampf(mom + (0.10 if o == 0 else -0.10), -1.0, 1.0)
		hud.pop("BLOQUEIO!", Hud.GOLD if o == 0 else Hud.CORAL, Vector2(hud.W * 0.5, hud.H * 0.3), 1.2)
		cheer(0.8)
		_receive(1 - o, 1.0)
		note("bloqueio %d" % o)
	elif r < 0.86 - usa:
		# amortecida: sobe do lado de quem bloqueou
		var L := Vector3(xc + rng.randf_range(-1.5, 1.5), 0.11, sg * rng.randf_range(3.0, 6.5))
		last = 1 - o
		out = false
		_launch(bp, L, 1.3)
		_receive(o, 0.05)
	else:
		# explorou o bloqueio
		var side := signf(xc) if absf(xc) > 0.3 else 1.0
		last = o
		out = true
		desviou = true
		_launch(bp, Vector3(side * (HW + rng.randf_range(1.4, 3.4)), 0.11, sg * rng.randf_range(0.5, 6.0)), rng.randf_range(0.85, 1.35))
		hud.pop("EXPLOROU O BLOQUEIO!", Hud.GOLD if o == 1 else Hud.CORAL, Vector2(hud.W * 0.5, hud.H * 0.27), 0.9)
		note("explorou o bloqueio %d" % o)
		_salva(o, -1)


func _floor() -> void:
	if st != "jogo":
		return
	var w := last if not out else 1 - last
	Sfx.play("quique", 0.9, 0.8)
	# O passo pode ultrapassar o fim do voo. A marca pertence ao instante
	# exato de contato, com a deriva do vento e a velocidade de entrada.
	var T := float(fl["T"])
	bp = _bpos(T)
	pv = _velocity(T)
	if sand != null:
		sand.ball_hit(bp, pv)
	else:
		Fx.at(dust, Vector3(bp.x, 0.03, bp.z))
	st = "ponto"
	st_t = 0.0
	_jogou = true
	var gap := _line_gap(bp)
	review = {}
	if absf(gap) < 0.26 and touch == 0 and rally > 0:
		# bola na linha: o juiz erra uma parte delas, e o vídeo existe para isso
		var truth := w
		if rng.randf() < 0.55 * (1.0 - absf(gap) / 0.26):
			w = 1 - w
			out = not out
		note("linha %.0f cm, marcado %d, certo %d" % [gap * 100.0, w, truth])
		review = {"truth": truth, "w": w, "gap": gap, "p": bp, "v": pv, "pts": pts.duplicate(), "server": server, "rot": rot.duplicate(),
			"rival": w == 0 and desafios[1] > 0 and ((truth == 1 and rng.randf() < 0.45 + 0.45 * lv()) or (truth == 0 and rng.randf() < 0.30))}
	bw = _landing_spin()
	var o := Bola.quica(_ball_type(), pv, bw, Vector3.UP, Piso.de("areia" if beach else "madeira"))
	pv = o[0]
	bw = o[1]
	slow = 1.0
	pts[w] += 1
	nx = {}
	ring_u = -1.0
	var ace := rally == 1 and w == server
	_swing(w, 0.30 if ace or rally >= 7 else 0.17)
	report.tally("Saques", server)
	report.tally("Pontos no próprio saque" if server == w else "Pontos na recepção", w)
	if ace:
		report.tally("Aces", w)
	elif rally == 1 and w != server:
		report.tally("Erros de saque", server)
	if rally + extra_contacts >= 6:
		report.tally("Ralis vencidos com 6 ou mais toques", w)
	var cravou: bool = not out and last == w and str(fl.get("kd", "")) in ["a", "x"] and absf(bp.z) < 3.4
	if cravou:
		cam.shake = maxf(cam.shake, 0.30)
		report.tally("Bolas cravadas", w)
	var txt := "CRAVOU!" if cravou else "ACE!" if ace else ("FORA" if out else ("PONTO!" if w == 0 else "PONTO DELES" if ev["sexo"] == "m" else "PONTO DELAS"))
	hud.pop(txt, Hud.GOLD if w == 0 else Hud.CORAL, Vector2(hud.W * 0.5, hud.H * 0.36), 1.4)
	note("ponto %d (%s) rali %d placar %s" % [w, txt, rally, pts])
	cheer(clampf(0.45 + rally * 0.05, 0.4, 1.0) if w == 0 else 0.4)
	if not ref2_st.is_empty():
		# primeiro o lado de quem vai sacar, depois o motivo: bola fora, desvio no bloqueio ou bola dentro
		PropsLutas.ref_frase(ref2_st, [["lado_e" if w == 0 else "lado_d", 0.95], ["desvio" if desviou else ("fora" if out else ("baixo_d" if w == 0 else "baixo_e")), 1.3]])
	if server != w:
		rot[w] += 1
	server = w
	# quem fez o ponto comemora no lugar; os outros correm para a roda no meio da quadra
	var hero: Mover = M[w][last_i] if last == w else null
	if ace:
		exchange(hero, M[w], st, [["De novo?", "No fundo!"], ["Viu o vão?", "Vi sim!"]])
	elif out and last != w:
		exchange(M[last][last_i], M[last], st, [["Foi mal.", "Próxima!"], ["Forcei.", "Tá tudo bem."]])
	elif rally >= 5:
		exchange(hero, M[w], st, [["Que defesa!", "Valeu!"], ["Salvou!", "Boa bola!"]])
	elif hero != null and beach:
		exchange(hero, M[w], st, [["Na linha?", "Eu fecho."], ["Eu subo.", "Vou no fundo."]])
	else:
		exchange(hero, M[w], st, [["Bela bola!", "Mais uma!"], ["Boa!", "Bora!"]])
	for m: Mover in M[1 - w]:
		m.a.feel("frustrado", 0.8, 1.6)
	for m: Mover in M[w]:
		m.a.feel("euforia", 0.8, 1.8)
		if m.k >= 0.0 or m.air():
			continue
		if m == hero or beach:
			m.goal = m.p
			m.clip("comemorar_pulo", {"blend": 0.25, "speed": 1.2, "from": 0.3}, 1.3)
		else:
			var i: int = m.data["i"]
			m.go(W(w, Vector2(0, HL * 0.42)) + Vector3(cos(i * TAU / 6.0), 0, sin(i * TAU / 6.0)) * 0.95, 4.5)


## Giro no instante em que a bola toca o chão, lido antes de trocar de estado.
func _landing_spin() -> Vector3:
	var f: Voo = fl.get("voo")
	return f.giro if f != null else Vector3.ZERO


func _after_point() -> void:
	var a: int = pts[0]
	var b: int = pts[1]
	for s in 2:
		for m: Mover in M[s]:
			m.release()
	if (maxi(a,b) >= win_pts and absi(a-b) >= 2) or (set_target == 1 and maxi(a,b) >= win_pts+3):
		var win := a > b
		var winner := 0 if win else 1
		sets_won[winner] += 1
		set_scores.append("%d–%d" % [a,b])
		if sets_won[winner] < set_target:
			var deciding := set_scores.size() == set_target*2-2
			if deciding:
				win_pts = 15
			pts = [0,0]
			_new_set()
			server = rng.randi()%2 if deciding else (first_server+set_scores.size())%2
			hud.say("SET DECISIVO" if deciding else "FIM DO SET", "  /  ".join(set_scores), Hud.GOLD, 2.0)
			_new_point()
			return
		st = "fim"
		for m: Mover in M[0 if win else 1]:
			m.goal = m.p
			m.clip("comemorar_pulo", {"blend": 0.3, "from": 0.0}, 9.0)
		over(win, "%d a %d" % sets_won if set_target > 1 else "%d a %d" % [a,b])
	else:
		if beach and (a+b) % (5 if win_pts == 15 else 7) == 0:
			wind = -wind
			hud.say("TROCA DE LADO", "O vento agora sopra do outro lado", Hud.WHITE, 1.6)
		_new_point()


# ------------------------------------------------------------------ ajuda ao posicionamento

## Marcas no piso para quem joga no fácil e no normal: o alvo do saque e do ataque, e onde a bola vai chegar.
func _marks() -> void:
	var aim := false
	var fall := false
	if draw_anim and dif < 2 and live:
		if st == "saque" and server == 0 and serve_u > 0.0:
			aim = true
			var a := _aim()
			mark.position = Vector3(a.x * HW * 0.82, 0.03, -HL * 0.78 - a.y * HL * (0.12 if a.y > 0.0 else 0.28))
		elif st == "jogo" and not nx.is_empty() and int(nx.get("s", 1)) == 0:
			if str(nx["kind"]) == "atk":
				aim = true
				var a := _aim()
				mark.position = Vector3(a.x * HW * 0.84, 0.03, -_attack_depth(press_k if t - press_t < 0.4 else "a", a.y))
			elif str(nx["kind"]) == "dig" and not _leave_long(0):
				fall = true
				var p: Vector3 = nx["pos"]
				drop.position = Vector3(p.x, 0.03, p.z)
				(drop.mesh.surface_get_material(0) as ShaderMaterial).set_shader_parameter("fecha", clampf((float(nx["t"]) - tb) / 0.9, 0.0, 1.0))
	mark.visible = aim
	drop.visible = fall


func _guide(_dt: float) -> void:
	_marks()
	ring_u = -1.0
	ring_lab = ""
	if st != "jogo" or nx.is_empty() or str(nx["kind"]) in ["rede", "bloqueio"]:
		return
	var s: int = nx["s"]
	var left := float(nx["t"]) - tb
	var kd := str(nx["kind"])
	var pos: Vector3 = nx["pos"]
	if kd in ["dig", "set"]:
		var m: Mover = M[s][nx["i"]]
		var off := W(s, Vector2(0, 0.52 if kd == "dig" else 0.12))
		var g := pos + off
		if kd == "dig" and _leave_long(s):
			m.goal = m.p
		elif m.k < 0.0 or kd == "dig" and m.keys != _dive:
			var sp := 6.2
			if s == 0:
				sp = _chase_speed(Vector3(g.x - m.p.x, 0, g.z - m.p.z), Ctl.dir)
			else:
				sp *= lerpf(0.80, 1.05, lv())
				if tb < lerpf(0.26, 0.10, lv()):
					sp = 0.6
			m.go(g, sp)
		if s == 0:
			ring_u = 1.0 - left / 0.75
			if nx.has("salva"):
				ring_lab = "SALVA!"
				return
			ring_lab = "PASSE" if kd == "dig" and float(nx["hard"]) < 0.3 else ("DEFESA" if kd == "dig" else "LEVANTE")
			if nx.get("dive", false):
				ring_lab = "PEIXINHO"
			if kd == "dig" and _leave_long(s):
				ring_lab = "FORA"
	elif kd == "atk":
		if s == 0:
			ring_u = 1.0 - left / 0.75
			ring_lab = "ATAQUE"
		elif my_blk and not blk[0].is_empty() and not blk[0][0]["on"]:
			ring_u = 1.0 - (left - 0.28) / 0.7
			ring_lab = "BLOQUEIO"
			if absf(Ctl.dir.x) > 0.02:
				my_blk.goal.x = clampf(my_blk.goal.x + Ctl.dir.x * _dt * 3.8, -HW, HW)


func _who() -> Mover:
	if st == "saque" and server == 0:
		return M[0][srv]
	if st != "jogo" or nx.is_empty() or str(nx["kind"]) in ["rede", "bloqueio"]:
		return null
	if nx["s"] == 0:
		return M[0][nx["i"]]
	return my_blk if str(nx["kind"]) == "atk" else null


# ------------------------------------------------------------------ câmera, grafismo e robô

func _intro_cam(u: float) -> void:
	cam.to(Vector3(9.0 - 3 * u, 3.4, 12.0), Vector3(0, 1.4, 0), 42, 3.0)


func _cams() -> void:
	if st == "tempo":
		var c := Vector3(HW + 1.5, 1.2, 5.0)
		cam.to(c + Vector3(-3.1 - 0.12 * st_t, 0.75, 2.6), c, 40, 2.4)
		return
	if st == "desafio":
		var p: Vector3 = review["p"]
		var side := absf(p.x) - HW > absf(p.z) - HL
		var from := p + (Vector3(-signf(p.x) * 0.25, 0.42, 1.55) if side else Vector3(1.55, 0.42, -signf(p.z) * 0.25))
		cam.to(from, p + Vector3(0, 0.10, 0), 26, 9.0)
		return
	if st == "ponto" and SaqueVolei.vale() and TvCam.mode == 0 and not Hud.calm and review.is_empty() and st_t > 1.25 and not cine.no_ar():
		# a transmissão fecha em quem fez o ponto antes de voltar ao plano aberto
		var w := server
		var h: Mover = M[w][last_i] if last == w else M[w][0]
		var c := h.p + Vector3(0, 1.25, 0)
		var de := c + Vector3(1.5 if h.p.x < 0.0 else -1.5, 0.45, 5.4)
		if not _fechado:
			_fechado = true
			cam.cut(de, c, 32)
		else:
			cam.to(de, c, 32, 2.2)
		return
	if _fechado:
		_fechado = false
		_plano_aberto()
		cam.cut(cam.pos, cam.at, cam.zoom)
		return
	_plano_aberto()


var _fechado := false
var _jogou := false                # já houve ponto nesta partida (a bola não está mais com quem saca)


func _plano_aberto() -> void:
	var far := 1.0 if not beach else 0.88
	var z := 15.9 * far
	var y := 5.9
	var look := Vector3(bp.x * 0.35, 1.3, -1.8 + clampf(bp.z * 0.12, -1, 1))
	if st == "jogo" and not nx.is_empty() and str(nx["kind"]) == "atk" and nx["s"] == 0:
		cam.to(Vector3(bp.x * 0.7, 5.0, 11.5 * far), Vector3(bp.x * 0.45, 1.7, -2.0), 40, 3.0)
	else:
		cam.to(Vector3(bp.x * 0.28, y, z), look, 38, 3.0)


func _spt(w: Vector3) -> Vector2:
	return cam.unproject_position(w) * Vector2(hud.W, hud.H) / Vector2(cam.get_viewport().get_visible_rect().size)


func _hud(h: Hud) -> void:
	if phase != "play":
		return
	h.score(P(), foe_p(), str(pts[0]), str(pts[1]), "PRAIA" if beach else "VÔLEI", NAMES[stage], [["S %d" % sets_won[0],"S %d" % sets_won[1]]] if set_target > 1 else [])
	_hud_plus(h)
	if st in ["tempo", "desafio"]:
		return
	if st in ["saque", "jogo"]:
		h.text(Vector2(h.W - 48, h.H - 116), _defense_note(), 20, Hud.GOLD, "texto_forte", 1, 4)
	var m := _who()
	if m and draw_anim:
		var c := _spt(m.p + Vector3(0, 2.35 + m.y, 0))
		h.draw_colored_polygon(PackedVector2Array([c + Vector2(-13, -20), c + Vector2(13, -20), c]), Hud.GOLD)
	if st == "saque" and server == 0 and serve_u > 0.0:
		h.ring(serve_u, absf(serve_u - 1.0) < 0.1, "a", "SAQUE", Vector2(h.W * 0.74, h.H * 0.56))
	elif ring_lab == "FORA":
		h.text(Vector2(h.W * 0.8, h.H * 0.58), "DEIXE SAIR", 25, Hud.GOLD, "texto_forte", 0, 4)
	elif ring_u > 0.0:
		h.ring(ring_u, absf(ring_u - 1.0) < 0.14, "a", ring_lab, Vector2(h.W * 0.80, h.H * 0.58))
	# rodízio (quadra), vento e sinal de bloqueio (praia), passe que chegou ao levantador
	if beach:
		var c := Vector2(h.W - 110, 190)
		var wd := Vector2(wind.x, wind.z)
		h.draw_circle(c, 34, Color(Hud.NAVY, 0.6), true, -1, true)
		if wd.length() > 0.01:
			var e := c + wd.normalized() * 26.0
			h.draw_line(c - wd.normalized() * 22.0, e, Hud.GOLD, 4.0, true)
			h.draw_colored_polygon(PackedVector2Array([e + wd.normalized() * 8.0, e + wd.normalized().orthogonal() * 7.0, e - wd.normalized().orthogonal() * 7.0]), Hud.GOLD)
		h.text(c + Vector2(0, 54), "Vento %d km/h" % roundi(wind.length() * 18.0), 18, Hud.WHITE, "texto_forte", 0, 4)
		if st == "saque" and server == 0:
			h.text(Vector2(48, h.H - 116), "Sinal: %s  ({l} muda)" % CALL_TXT[bcall[0]], 20, Hud.TEAL, "texto_forte", -1, 4)
	else:
		var fr := _front(0)
		h.text(Vector2(48, h.H - 116), "Rodízio %d · levantador %s" % [int(rot[0]) % 6 + 1, "na rede" if 0 in fr else "no fundo"], 19, Hud.WHITE, "texto_forte", -1, 4)
	if ring_lab == "LEVANTE" and grade == "" and not nx.is_empty():
		var g := "A" if float(nx.get("pq", 0.5)) >= 0.68 else ("B" if float(nx.get("pq", 0.5)) >= 0.40 else "C")
		var gt: String = {"A": "Passe A: todas as bolas", "B": "Passe B: sem bola rápida", "C": "Passe C: só bola alta"}[g]
		h.text(Vector2(h.W * 0.5, h.H * 0.20), gt, 26, Hud.TEAL if g == "A" else (Hud.GOLD if g == "B" else Hud.CORAL), "texto_forte", 0, 5)
	if t < 45.0 or ring_lab == "LEVANTE":
		var s := "{dir} mira  ·  {a} saque seguro  {x} viagem (forte, erra mais)  {y} flutuante"
		match ring_lab:
			"FORA": s = "Deixe a bola sair sem tocar"
			"PASSE", "DEFESA", "PEIXINHO":
				s = "Segure {a} para defender ou toque na hora certa  ·  {dir} corre" if dif == 0 else "{a} na hora em que a bola chega  ·  {dir} corre"
			"LEVANTE": s = "{left} ponta  {up} meio  {right} saída  {down} pipe  + {a}   {y} china   {x} bola alta   {b} de segunda" if not beach else "{a} levanta ({dir} contra o vento corrige)  ·  {b} larga de segunda"
			"ATAQUE": s = "{dir} mira  ·  {a} cortada  {x} pancada  {b} largada  {y} por cima"
			"BLOQUEIO": s = "{a} salta no bloqueio  ·  {left} {right} ajusta"
		h.hint(s, h.H - 44, 23)


## Embalo, tempos e desafios que restam, radar e as telas do tempo técnico e do vídeo.
func _hud_plus(h: Hud) -> void:
	var c := Vector2(h.W * 0.5, 158.0)
	var w := 132.0
	h.draw_rect(Rect2(c.x - w, c.y - 3, w * 2.0, 6), Color(Hud.NAVY, 0.72))
	if absf(mom) > 0.02:
		var x := mom * w
		h.draw_rect(Rect2(c.x - maxf(x, 0.0), c.y - 3, absf(x), 6), Hud.GOLD if mom > 0.0 else Hud.CORAL)
	h.draw_rect(Rect2(c.x - 1.5, c.y - 6, 3, 12), Hud.WHITE)
	for s in 2:
		var sg := -1.0 if s == 0 else 1.0
		for k in tempos[s]:
			h.draw_rect(Rect2(c.x + sg * (w + 14.0 + k * 12.0) - 4, c.y - 4, 8, 8), Hud.TEAL)
	if t - radar_t < 2.4 and st in ["jogo", "ponto"]:
		h.text(Vector2(h.W - 48, h.H - 152), radar, 28, Hud.WHITE, "texto_forte", 1, 5)
	if st == "ponto" and _can_ask() and st_t > 0.35:
		h.hint("{y} pede o vídeo na linha  ·  restam %d" % desafios[0], h.H - 44, 25)
	elif st == "tempo":
		h.text(Vector2(h.W * 0.5, h.H - 150), tip_txt, 34, Hud.WHITE, "texto_forte", 0, 6)
		h.hint("{a} volta para a quadra", h.H - 44, 23)
	elif st == "saque" and tempos[0] > 0 and mom < -0.35 and serve_u <= 0.0:
		h.text(Vector2(h.W * 0.5, h.H * 0.20), "{r} pede tempo e esfria o jogo deles".replace("{r}", Ctl.label("r")), 24, Hud.TEAL, "texto_forte", 0, 5)


func _bot(_dt: float) -> void:
	Ctl.bot_btn = {}
	Ctl.bot_dir = Vector2.ZERO
	if st == "ponto" and _can_ask():
		Ctl.bot_btn["y"] = st_t > 0.8 and int(review["truth"]) == 0
		return
	if st == "saque" and tempos[0] > 0 and mom < -0.6 and st_t > 0.3:
		Ctl.bot_btn["r"] = true
	if st == "saque":
		Ctl.bot_btn["a"] = server == 0 and serve_u > 0.98
		Ctl.bot_btn["l"] = beach and server == 0 and st_t > 0.4 and st_t < 0.45 and rng.randf() < 0.5
		Ctl.bot_dir.x = sin(t)
		return
	if st != "jogo" or nx.is_empty() or str(nx["kind"]) in ["rede", "bloqueio"]:
		return
	var left := float(nx["t"]) - tb
	var key := "%s%d" % [nx["kind"], rally]
	if not bot_q.has(key):
		bot_q = {key: maxf(0.02, rng.randfn(0.10, 0.09))}
	var d: float = bot_q[key]
	if nx["s"] == 0 and left < d and press_t < 0.0:
		match str(nx["kind"]):
			"set": Ctl.bot_dir = [Vector2(-1, 0), Vector2(0, 1), Vector2(1, 0), Vector2(0, -1)][int(t) % 4]
			"atk": Ctl.bot_dir = Vector2(sin(t * 3.0), cos(t * 2.0))
		var k := "x" if int(t) % 4 == 0 else ("b" if int(t) % 9 == 0 and str(nx["kind"]) == "atk" else "a")
		if str(nx["kind"]) == "set" and int(t) % 5 == 1:
			k = "y"
		Ctl.bot_btn[k] = true
	elif nx["s"] == 1 and str(nx["kind"]) == "atk" and left < 0.24 + d and not blk[0].is_empty() and not blk[0][0]["on"]:
		Ctl.bot_btn["a"] = true
