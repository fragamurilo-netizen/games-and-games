extends Sport
## Levantamento de peso: sessão completa, com os rivais na mesma barra.
## Três tentativas no arranco e três no arremesso; vale a soma do melhor de cada um. Quem pede menos sobe antes
## (empate: quem está na tentativa mais baixa), a barra nunca desce, e cada um tem 1 minuto depois de chamado
## (2 minutos quando segue a si mesmo). Chamado, o atleta ainda pode subir a pedida duas vezes: se passar a de um
## rival, é o rival quem levanta primeiro. Três árbitros dão luz branca ou vermelha; sem arranco válido não há total.
## Encurtado: os rivais mais distantes da vez do jogador levantam só no painel; os de perto levantam em cena.
##
## A puxada é uma conta de força: a barra tem altura, velocidade e distância do corpo. Primeira puxada (chão ao joelho),
## transição (joelho ao quadril, onde a alavanca é ruim) e segunda puxada (extensão). Segurar o botão empurra o chão,
## as direções trazem a barra para perto (ela foge para a frente), soltar na posição de força estende. Dali a barra sobe
## sozinha: o pico sai da velocidade, e a janela para entrar embaixo é o tempo em que ela fica acima da altura de
## recepção. Peso perto do limite sobe menos e deixa menos tempo. Barra longe do corpo chega torta no alto.
## Depois, equilibrar até os árbitros darem o sinal (ou soltar antes, arriscando as luzes) e, no arremesso, escolher o
## segundo tempo (tesoura ou de força) e acertar o empurrão; quem se levanta com sobra tem mais perna para ele.

# largura da pegada: arranco 0.42, arremesso 0.27
const START := {"hip": Vector3(0, 0.45, -0.27), "spine": Vector3(55, 0, 0), "head": Vector3(-42, 0, 0), "h": Vector2(0.235, 0.12), "fl": Vector3(0.13, 0.085, 0), "fr": Vector3(-0.13, 0.085, 0), "flf": Vector3(0.35, 0, 1), "frf": Vector3(-0.35, 0, 1), "flp": Vector3(0.5, 0, 1), "frp": Vector3(-0.5, 0, 1)}
const KNEE := {"hip": Vector3(0, 0.70, -0.32), "spine": Vector3(57, 0, 0), "head": Vector3(-34, 0, 0), "h": Vector2(0.52, 0.10), "fl": Vector3(0.13, 0.085, 0), "fr": Vector3(-0.13, 0.085, 0), "flf": Vector3(0.35, 0, 1), "frf": Vector3(-0.35, 0, 1), "flp": Vector3(0.5, 0, 1), "frp": Vector3(-0.5, 0, 1)}
const POWER := {"hip": Vector3(0, 0.90, -0.04), "spine": Vector3(8, 0, 0), "head": Vector3(-10, 0, 0), "h": Vector2(0.84, 0.13), "fl": Vector3(0.13, 0.085, 0), "fr": Vector3(-0.13, 0.085, 0), "flf": Vector3(0.35, 0, 1), "frf": Vector3(-0.35, 0, 1), "flp": Vector3(0.5, 0, 1), "frp": Vector3(-0.5, 0, 1)}
const EXTEND := {"hip": Vector3(0, 1.04, 0.05), "spine": Vector3(-8, 0, 0), "head": Vector3(8, 0, 0), "h": Vector2(1.14, 0.17), "sh": Vector2(-16, -16), "fl": Vector3(0.13, 0.17, -0.02), "fr": Vector3(-0.13, 0.17, -0.02), "flf": Vector3(0.3, -0.7, 0.8), "frf": Vector3(-0.3, -0.7, 0.8), "flp": Vector3(0.5, 0, 1), "frp": Vector3(-0.5, 0, 1)}
const SQUAT_OH := {"hip": Vector3(0, 0.40, -0.12), "spine": Vector3(22, 0, 0), "head": Vector3(-14, 0, 0), "h": Vector2(1.42, 0.0), "sh": Vector2(-31, -31), "fl": Vector3(0.23, 0.085, 0), "fr": Vector3(-0.23, 0.085, 0), "flf": Vector3(0.6, 0, 1), "frf": Vector3(-0.6, 0, 1), "flp": Vector3(0.9, 0, 1), "frp": Vector3(-0.9, 0, 1)}
const STAND_OH := {"hip": Vector3(0, 0.95, 0), "spine": Vector3(2, 0, 0), "head": Vector3(0, 0, 0), "h": Vector2(1.96, 0.0), "sh": Vector2(-31, -31), "fl": Vector3(0.19, 0.085, 0), "fr": Vector3(-0.19, 0.085, 0), "flf": Vector3(0.45, 0, 1), "frf": Vector3(-0.45, 0, 1), "flp": Vector3(0.5, 0, 1), "frp": Vector3(-0.5, 0, 1)}
const SQUAT_FR := {"hip": Vector3(0, 0.40, -0.10), "spine": Vector3(14, 0, 0), "head": Vector3(-8, 0, 0), "h": Vector2(0.93, 0.17), "hp": Vector3(0.35, -0.1, 1.0), "fl": Vector3(0.23, 0.085, 0), "fr": Vector3(-0.23, 0.085, 0), "flf": Vector3(0.6, 0, 1), "frf": Vector3(-0.6, 0, 1), "flp": Vector3(0.9, 0, 1), "frp": Vector3(-0.9, 0, 1)}
const STAND_FR := {"hip": Vector3(0, 0.95, 0), "spine": Vector3(0, 0, 0), "head": Vector3(-4, 0, 0), "h": Vector2(1.44, 0.15), "hp": Vector3(0.35, -0.3, 1.0), "fl": Vector3(0.17, 0.085, 0), "fr": Vector3(-0.17, 0.085, 0), "flf": Vector3(0.45, 0, 1), "frf": Vector3(-0.45, 0, 1), "flp": Vector3(0.5, 0, 1), "frp": Vector3(-0.5, 0, 1)}
const DIP := {"hip": Vector3(0, 0.80, 0), "spine": Vector3(0, 0, 0), "head": Vector3(-4, 0, 0), "h": Vector2(1.29, 0.15), "hp": Vector3(0.35, -0.3, 1.0), "fl": Vector3(0.17, 0.085, 0), "fr": Vector3(-0.17, 0.085, 0), "flf": Vector3(0.45, 0, 1), "frf": Vector3(-0.45, 0, 1), "flp": Vector3(0.6, 0, 1), "frp": Vector3(-0.6, 0, 1)}
const SPLIT := {"hip": Vector3(0, 0.74, 0.02), "spine": Vector3(0, 0, 0), "head": Vector3(0, 0, 0), "h": Vector2(1.77, 0.02), "sh": Vector2(-31, -31), "fl": Vector3(0.14, 0.085, 0.42), "fr": Vector3(-0.14, 0.17, -0.48), "flf": Vector3(0.05, 0, 1), "frf": Vector3(-0.1, -0.7, 0.8), "flp": Vector3(0.2, 0, 1), "frp": Vector3(-0.2, -0.3, 1)}

const PJ := {"hip": Vector3(0, 0.80, 0), "spine": Vector3(2, 0, 0), "head": Vector3(0, 0, 0), "h": Vector2(1.80, 0.0), "sh": Vector2(-31, -31), "fl": Vector3(0.24, 0.085, 0), "fr": Vector3(-0.24, 0.085, 0), "flf": Vector3(0.5, 0, 1), "frf": Vector3(-0.5, 0, 1), "flp": Vector3(0.7, 0, 1), "frp": Vector3(-0.7, 0, 1)}
# ---- barra na puxada, em metros de um corpo de quadril 0,95 m ----
const Y0 := 0.235                  # barra no chão
const YK := 0.52                   # joelho
const YP := 0.84                   # posição de força
const YE := 1.14                   # extensão completa
const NEED := 1.275                # altura mínima do pico para caber embaixo
const TS := 0.60                   # a puxada real dura um segundo; aqui corre um pouco mais devagar
const TD := 0.20                   # tempo de cair embaixo da barra
const S1 := 1.16                   # força sobre o peso no limite: primeira puxada, transição e extensão
const S2 := 1.03
const S3 := 1.56
const SH := 0.8                    # altura do estrado
const WIDE := Vector3(-2.2, 3.7, 7.0)
const PY := 0.9                    # piso da plataforma (estrado + tablado de 10 cm)

var fem := false
var ph := 0                        # 0 arranco, 1 arremesso
var res: Array = []                # por pessoa: [[[kg, valeu], ...] do arranco, [...] do arremesso]
var decl: Array = []               # pedida de cada um para a próxima tentativa
var tops: Array = []               # limite de cada um (arranco, arremesso)
var lot: Array = []                # número de sorteio (desempate da ordem)
var bomb: Array = []               # ficou sem arranco válido
var stamp: Array = []              # ordem em que chegou ao total (desempate)
var stamp_n := 0
var bar_w := 0                     # carga na barra
var cur := -1                      # quem está na plataforma
var prev := -1
var bars := {}                     # atleta -> nó da barra
var st := "espera"
var st_t := 0.0
var cap := Vector2(150, 185)       # limite do jogador: arranco e arremesso
var clock := 60.0
var changes := 0
var blefe := {}                    # rivais que já mexeram na pedida com o relógio correndo
var chg_att := -1
var chalk := false
var armed := false
var by := Y0                       # barra: altura, velocidade, desvio do caminho ideal (+ para a frente)
var bv := 0.0
var bx := 0.0
var bxv := 0.0
var puxa_x := 0.0                  # para onde a barra foge nesta tentativa
var traco := PackedVector2Array()  # caminho da barra (desvio, altura)
var vmax_b := 0.0
var pico := 0.0
var saiu := false                  # passou da extensão
var ideal_t := 0.3
var folga := 0.0                   # sobra de altura na recepção, em metros
var vigor := 1.0                   # corpo nesta tentativa: descanso e tentativas anteriores
var pq := 0.0
var ring := -1.0
var ring_q := 0.0
var lim := 0.2
var lean := 0.0
var leanv := 0.0
var firm := 0.0
var stand_at := 2.1
var style := 0                     # segundo tempo do arremesso: 0 tesoura, 1 de força
var seq: Array = []                # [tempo, pose]
var seq_t := 0.0
var drop := false
var dv := Vector3.ZERO
var whip := 0.0
var lights: Array = []
var lamps: Array = []
var tela := {}
var faces: Array = []
var rv := {}
var quick := false                 # jogador fora da disputa: o resto corre no painel
var last_line := ""
var pick_min := 0
var pick_max := 0
var bot_goal := 1.0
var bot_ring := 1.0
var fx: GPUParticles3D


func _setup() -> void:
	hype_base = 0.2
	intro_len = 5.0
	fem = str(ev.get("sexo", "m")) == "f"
	var c: Array = ev["p"]["limites"]
	var f := float(P()["forca"])
	cap = Vector2(lerpf(c[0], c[1], _forca_de(me, "arranco", f)), lerpf(c[2], c[3], _forca_de(me, "arremesso_peso", f)))
	_venue()
	for i in ath.size():
		_park(i)
	fx = Fx.burst(self, "magnesio", 30)
	add_to_group("x")


## Ginásio, estrado, plataforma oficial, fundo com painel de tentativas, árbitros, júri e sala de aquecimento.
func _venue() -> void:
	Stage.arena(self, 17, 12, 16, {"open": [0], "height": 14.0, "seat": Color("#7a4bd8"), "seat2": Color("#ff5a4f")})
	Stage.sky(self, "interno", 180)
	Stage.ground(self, "concreto", Vector2(40, 30), Vector3.ZERO, {"col": Color("#2c3558"), "col2": Color("#283050")})
	# passarela de carpete da sala de aquecimento até a escada do estrado, e piso de borracha do aquecimento
	Stage.patch(self, "lona", PackedVector2Array([Vector2(6.0, -4.0), Vector2(8.6, -4.0), Vector2(8.6, -1.2), Vector2(6.0, -1.2)]), 0.006, {"col": Color("#a8323a"), "col2": Color("#9c2e36")})
	Stage.patch(self, "tatame", PackedVector2Array([Vector2(3.4, -11.6), Vector2(16.4, -11.6), Vector2(16.4, -4.9), Vector2(3.4, -4.9)]), 0.008, {"col": Color("#3a3f4c"), "col2": Color("#3a3f4c")})
	PropsLutas.platform(self, 6.0, 4.5, SH, {"col": Stage.NAVY, "edge": Stage.GOLD, "steps": [[Vector3(6.0, 0, -2.6), 90.0, 1.8], [Vector3(-6.0, 0, -2.6), -90.0, 1.8], [Vector3(-4.4, 0, 4.5), 0.0, 1.6]]})
	Stage.ground(self, "lona", Vector2(12, 9), Vector3(0, SH + 0.002, 0), {"col": Color("#27305a"), "col2": Color("#242c54")})
	var b := Build.new()
	b.at(Props.xf(Vector3(0, SH, 0)))
	PropsPrecisao.lift_platform(b, PY - SH, Stage.TEAL)
	b.at(Transform3D.IDENTITY)
	# caixas de magnésio, árvores de anilhas, bandeja de breu e cadeiras dos carregadores, em cima do estrado
	PropsCampo.chalk(b, Props.xf(Vector3(-4.7, SH, -3.2), 30.0))
	PropsCampo.chalk(b, Props.xf(Vector3(4.9, SH, -3.4), -30.0))
	PropsPrecisao.plate_rack(b, Props.xf(Vector3(-4.6, SH, -0.9), 90.0), fem)
	PropsPrecisao.plate_rack(b, Props.xf(Vector3(4.6, SH, -0.9), -90.0), fem)
	b.color(Color("#3a3f52"), 0.6).mat("plastico")
	b.box(Vector3(-2.9, SH + 0.03, 2.6), Vector3(0.6, 0.05, 0.45), Basis(Vector3.UP, 0.3), 0.01)
	b.color(Color("#d9c9a0"), 0.95).mat("espuma")
	b.box(Vector3(-2.9, SH + 0.058, 2.6), Vector3(0.52, 0.01, 0.37), Basis(Vector3.UP, 0.3), 0.0)
	var seats: Array = []
	for s: float in [-1.0, 1.0]:
		seats.append(Props.chair(b, Props.facing(Vector3(s * 5.2, SH, 1.3), Vector3(0, SH, 0.5)), Stage.CORAL))
		seats.append(Props.chair(b, Props.facing(Vector3(s * 5.2, SH, 2.2), Vector3(0, SH, 0.5)), Stage.CORAL))
	# fundo: estrutura de treliça, painéis de lona, faixa e refletores
	var x0 := -8.0
	var x1 := 3.6
	var zb := -4.75
	b.color(Props.STEEL, 0.4).mat("metal_escovado")
	for x: float in [x0, x1]:
		for dx: float in [-0.15, 0.15]:
			for dz: float in [-0.15, 0.15]:
				b.cyl(Vector3(x + dx, 0, zb + dz), Vector3(x + dx, 7.6, zb + dz), 0.025, 6)
		for k in 16:
			var y := 0.2 + k * 0.46
			b.cyl(Vector3(x - 0.15, y, zb - 0.15), Vector3(x + 0.15, y + 0.46, zb - 0.15), 0.012, 4)
			b.cyl(Vector3(x + 0.15, y, zb + 0.15), Vector3(x - 0.15, y + 0.46, zb + 0.15), 0.012, 4)
			b.cyl(Vector3(x - 0.15, y, zb + 0.15), Vector3(x - 0.15, y + 0.46, zb - 0.15), 0.012, 4)
			b.cyl(Vector3(x + 0.15, y, zb - 0.15), Vector3(x + 0.15, y + 0.46, zb + 0.15), 0.012, 4)
		b.box(Vector3(x, 0.02, zb), Vector3(0.7, 0.04, 0.7), Basis.IDENTITY, 0.008)
	Stage.truss(b, Vector3(x0, 7.6, zb), Vector3(x1, 7.6, zb), 0.5, 0.03)
	Stage.truss(b, Vector3(x0, 7.6, zb - 0.3), Vector3(x1, 7.6, zb - 0.3), 0.5, 0.03)
	var np := 10
	for k in np:
		var xa := lerpf(x0 + 0.2, x1 - 0.2, float(k) / np)
		var xb := lerpf(x0 + 0.2, x1 - 0.2, float(k + 1) / np)
		b.color(Color("#101a44") if k % 2 == 0 else Color("#0d163c"), 0.85).mat("lona")
		b.box(Vector3((xa + xb) * 0.5, 3.6, zb + 0.1), Vector3(xb - xa - 0.012, 6.8, 0.03), Basis.IDENTITY, 0.004)
	b.color(Stage.CORAL, 0.6).mat("lona")
	b.box(Vector3((x0 + x1) * 0.5, 1.35, zb + 0.12), Vector3(x1 - x0 - 0.4, 0.14, 0.012), Basis.IDENTITY, 0.0)
	b.color(Stage.GOLD, 0.6).mat("lona")
	b.box(Vector3((x0 + x1) * 0.5, 1.22, zb + 0.12), Vector3(x1 - x0 - 0.4, 0.03, 0.012), Basis.IDENTITY, 0.0)
	# pórtico de luz na frente do estrado
	for x: float in [-7.2, 7.2]:
		b.color(Props.STEEL, 0.4).mat("metal_escovado")
		for dx: float in [-0.14, 0.14]:
			for dz: float in [-0.14, 0.14]:
				b.cyl(Vector3(x + dx, 0, 4.9 + dz), Vector3(x + dx, 8.2, 4.9 + dz), 0.024, 6)
		for k in 18:
			var y := 0.1 + k * 0.45
			b.cyl(Vector3(x - 0.14, y, 4.76), Vector3(x + 0.14, y + 0.45, 4.76), 0.011, 4)
			b.cyl(Vector3(x + 0.14, y, 5.04), Vector3(x - 0.14, y + 0.45, 5.04), 0.011, 4)
		b.box(Vector3(x, 0.02, 4.9), Vector3(0.8, 0.04, 0.8), Basis.IDENTITY, 0.008)
	Stage.truss(b, Vector3(-7.2, 8.2, 4.76), Vector3(7.2, 8.2, 4.76), 0.5, 0.03)
	Stage.truss(b, Vector3(-7.2, 8.2, 5.04), Vector3(7.2, 8.2, 5.04), 0.5, 0.03)
	for k in 9:
		for z: float in [zb + 0.25, 4.6]:
			var lx := lerpf(x0 + 0.8, x1 - 0.8, k / 8.0) if z < 0.0 else lerpf(-6.2, 6.2, k / 8.0)
			var ly := 7.0 if z < 0.0 else 7.6
			var aim := (Vector3(0, 1.4, 0) - Vector3(lx, ly, z)).normalized()
			b.color(Color("#16181e"), 0.5).mat("metal_pintado")
			b.cyl(Vector3(lx, ly + 0.1, z), Vector3(lx, ly + 0.3, z), 0.012, 5)
			b.tube([Vector3(lx, ly, z) - aim * 0.18, Vector3(lx, ly, z) + aim * 0.1, Vector3(lx, ly, z) + aim * 0.2], [0.09, 0.11, 0.13], 12)
			b.color(Color(1.0, 0.96, 0.86), 0.2).mat("led")
			b.glow = 2.0
			b.cyl(Vector3(lx, ly, z) + aim * 0.2, Vector3(lx, ly, z) + aim * 0.205, 0.115, 12)
			b.glow = 0.0
	# sala de aquecimento ao fundo, à direita: plataformas, suportes, anilhas, bancos e divisórias
	for k in 3:
		PropsPrecisao.warmup_platform(b, Props.xf(Vector3(6.2 + k * 4.0, 0, -8.6)))
		PropsPrecisao.plate_rack(b, Props.xf(Vector3(8.2 + k * 4.0, 0, -9.6)), fem)
	seats.append_array(Props.bench(b, Props.xf(Vector3(10.5, 0, -5.4)), 5.0, Stage.TEAL))
	PropsCampo.chalk(b, Props.xf(Vector3(4.4, 0, -7.2)))
	Props.cooler(b, Props.xf(Vector3(14.2, 0, -5.5)))
	Props.bag(b, Props.xf(Vector3(7.4, 0, -5.6), 40.0), Stage.CORAL)
	Props.bag(b, Props.xf(Vector3(13.2, 0, -6.2), -30.0), Stage.NAVY)
	for k in 6:
		b.color(Color("#1c2446") if k % 2 == 0 else Color("#232c52"), 0.85).mat("lona")
		b.box(Vector3(4.6 + k * 2.2, 1.5, -11.8), Vector3(2.16, 3.0, 0.04), Basis.IDENTITY, 0.004)
		b.color(Props.STEEL, 0.4).mat("metal_escovado")
		b.beam(Vector3(3.5 + k * 2.2, 0, -11.8), Vector3(3.5 + k * 2.2, 3.05, -11.8), 0.05, 0.05, Vector3.RIGHT)
		b.box(Vector3(3.5 + k * 2.2, 0.012, -11.8), Vector3(0.1, 0.024, 0.7), Basis.IDENTITY, 0.004)
	# árbitros (um de frente e dois de lado), fotógrafos, grades e técnicos
	for a: Array in [[0.0, 8.3], [-4.4, 7.4], [4.4, 7.4]]:
		seats.append(PropsPrecisao.ref_desk(b, Props.facing(Vector3(a[0], 0, a[1]), Vector3(0, 0, 0)), Stage.NAVY))
	var ph_seats := Props.photo_row(b, Vector3(-3.6, 0, 6.2), Vector3(-1.2, 0, 6.2), 3, Vector3(0, 1.6, 0))
	ph_seats.append_array(Props.photo_row(b, Vector3(1.4, 0, 6.2), Vector3(3.8, 0, 6.2), 3, Vector3(0, 1.6, 0)))
	Props.barrier(b, Vector3(-15.5, 0, 10.6), Vector3(15.5, 0, 10.6))
	seats.append_array(Props.bench(b, Props.xf(Vector3(-9.4, 0, -1.6), 90.0), 3.4, Stage.CORAL))
	Props.cooler(b, Props.xf(Vector3(-9.4, 0, 0.9), 90.0))
	Props.rope_posts(b, [Vector3(8.9, 0, -4.0), Vector3(8.9, 0, -2.6), Vector3(8.9, 0, -1.2)], Stage.CORAL)
	add_child(b.node())
	Props.people(self, seats, true, 17)
	Props.people(self, ph_seats, true, 12)
	# gente em pé: técnicos no aquecimento, chefe de plataforma, médico
	var up: Array = []
	for p: Array in [[5.0, -6.2, 8.0, -8.0], [9.1, -7.0, 10.2, -8.6], [12.6, -6.6, 14.2, -8.6], [15.3, -7.8, 13.0, -8.0], [7.6, -2.0, 0.0, 0.0], [-7.6, 2.6, 0.0, 0.0]]:
		up.append(Props.facing(Vector3(p[0], 0, p[1]), Vector3(p[2], 0, p[3])))
	Props.people(self, up, false, 41)
	# barras do aquecimento
	for k in 3:
		var wb := PropsPrecisao.barbell([70.0, 110.0, 50.0][k] if not fem else [50.0, 75.0, 35.0][k], fem)
		wb.position = Vector3(6.2 + k * 4.0, 0.05 + 0.225, -8.3 + (k % 2) * 0.5)
		add_child(wb)
	Props.officials(self, Props.xf(Vector3(-12.2, 0, 3.4), 90.0), 4.4, {"txt": "JÚRI", "mon": 2})
	Props.officials(self, Props.xf(Vector3(12.2, 0, 4.6), -90.0), 3.2, {"txt": "CRONOMETRAGEM", "mon": 3})
	Props.camera_crew(self, Props.facing(Vector3(-10.4, 0, 8.8), Vector3(0, 1.5, 0)), 1.4)
	Props.camera_crew(self, Props.facing(Vector3(8.4, 0, 8.2), Vector3(0, 1.5, 0)))
	faces = Props.arena_kit(self, 17, 12, {"tower": false, "height": 15.0})
	lamps = PropsPrecisao.ref_lights(self, Props.xf(Vector3(5.2, SH, 3.7), -18.0), 2.5)
	tela = Props.scoreboard(self, Props.xf(Vector3((x0 + x1) * 0.5, 3.75, zb + 0.14)), 6.2, 2.5, 0.0, "LEVANTAMENTO DE PESO · %s" % str(ev["prova"]).to_upper())
	var wing := Props.scoreboard(self, Props.xf(Vector3(-10.0, 0, -3.6), 28.0), 2.2, 4.4, 0.5, "")
	Props.board_text(wing, "a", "JOGOS", Vector2(0, 0.26), 0.09, Color.WHITE)
	Props.board_text(wing, "b", "MUNDIAIS", Vector2(0, 0.14), 0.09, Color.WHITE)
	Props.board_text(wing, "c", "2028", Vector2(0, -0.04), 0.16, Stage.GOLD)
	var lg := Stage.label(self, "JOGOS MUNDIAIS 2028", Vector3(0, PY + 0.003, 1.55), 0.16, Color(0.15, 0.2, 0.4, 0.8), Vector3(-90, 0, 0))
	lg.double_sided = false


## Tira o atleta da plataforma: volta para a sala de aquecimento, sem a barra.
func _park(i: int) -> void:
	var a := ath[i]
	if bars.has(i):
		(bars[i] as Node3D).queue_free()
		bars.erase(i)
	a.layers = {}
	a.grip = [0.3, 0.3]
	var spot := Vector3(5.4 + (i % 4) * 2.6 + (0.9 if i >= 4 else 0.0), 0.05 if i < 4 else 0.0, -7.6 if i < 4 else -6.3)
	var facing := -0.5 + (i % 3) * 0.2
	if phase != "intro":
		leave_mark(i, spot, facing, Vector3.INF, [Vector3(3.3, SH, -2.6), Vector3(6.0, SH, -3.0), Vector3(7.5, 0, -3.0)])
		return
	a.position = spot
	a.rotation.y = facing
	a.play("parado")
	a.fidget()


## Põe o atleta na plataforma com a barra carregada.
func _enter(i: int, w: int) -> void:
	var a := ath[i]
	a.emote_stop()
	a.position = Vector3(0, PY, 0)
	a.rotation.y = 0.0
	if bars.has(i):
		(bars[i] as Node3D).queue_free()
	var bn := PropsPrecisao.barbell(w, fem)
	a.add_child(bn)
	bars[i] = bn
	drop = false
	whip = 0.0


## Força de people[i] num dos dois movimentos: a geral, puxada pelo atributo dele (um é do arranco, outro do arremesso).
func _forca_de(i: int, k: String, f: float) -> float:
	return clampf(f + 0.55 * (Atributos.v(people[i], k) - float(people[i]["forca"])), 0.0, 1.1)


func _top(i: int) -> float:
	var v: Vector2 = tops[i]
	return v.y if ph == 1 else v.x


func _limit() -> float:
	return cap.y if ph == 1 else cap.x


func _n(i: int) -> int:
	return (res[i][ph] as Array).size()


func _best(i: int, p: int) -> int:
	var m := 0
	for r: Array in res[i][p]:
		if bool(r[1]):
			m = maxi(m, int(r[0]))
	return m


func total(i: int) -> int:
	var s := _best(i, 0)
	var c := _best(i, 1)
	return s + c if s > 0 and c > 0 else 0


func _intro_cam(u: float) -> void:
	cam.to(Vector3(lerpf(-7.0, -4.2, u), lerpf(3.4, 2.4, u), lerpf(12.0, 9.0, u)), Vector3(0.4, 2.2, 0), 44, 3.0)


func _play() -> void:
	var c: Array = ev["p"]["limites"]
	for i in people.size():
		res.append([[], []])
		decl.append(0)
		lot.append(i)
		bomb.append(false)
		stamp.append(999)
		var u := power(i)
		var k := rng.randf_range(0.968, 1.010)
		tops.append(Vector2(lerpf(c[0], c[1], _forca_de(i, "arranco", u)) * k, lerpf(c[2], c[3], _forca_de(i, "arremesso_peso", u)) * k))
	tops[me] = cap
	for i in range(lot.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: int = lot[i]
		lot[i] = lot[j]
		lot[j] = tmp
	_phase(0)


## Começa o arranco ou o arremesso: todos declaram a primeira pedida.
func _phase(p: int) -> void:
	if phase != "play":
		return
	ph = p
	bar_w = 0
	prev = -1
	cur = -1
	for i in people.size():
		if i != me:
			decl[i] = int(_top(i) * rng.randf_range(0.925, 0.955))
	hud.say("ARRANCO" if p == 0 else "ARREMESSO", "Três tentativas · quem pede menos levanta primeiro", Hud.GOLD, 2.6)
	_board()
	cam.cut(WIDE, Vector3(0.3, 2.6, -2.0), 56)
	if quick:
		st = "painel"
		after(1.2, _next)
		return
	_ask(int(_limit() * 0.93), int(_limit() * 0.6))


## Abre a escolha da pedida do jogador (a partir de mn).
func _ask(def: int, mn: int) -> void:
	st = "pedida"
	st_t = 0.0
	pick_min = mn
	pick_max = maxi(mn, int(_limit() * 1.15))
	decl[me] = clampi(def, pick_min, pick_max)
	if ath[me].position.y > 0.5:
		_park(me)


## Quem ainda tem tentativa, na ordem da barra: menor pedida, depois menor número de tentativa, depois o sorteio.
func _pending() -> Array:
	var q: Array = []
	for i in people.size():
		if _n(i) < 3 and not (ph == 1 and bomb[i]):
			q.append(i)
	q.sort_custom(func(a: int, b: int) -> bool:
		if decl[a] != decl[b]:
			return decl[a] < decl[b]
		if _n(a) != _n(b):
			return _n(a) < _n(b)
		return lot[a] < lot[b])
	return q


## Chama o próximo da ordem. Sem ninguém, fecha o arranco ou a prova.
func _next() -> void:
	if phase != "play":
		return
	lights = []
	PropsPrecisao.lights_set(lamps, [])
	var q := _pending()
	if q.is_empty():
		st = "troca"
		if ph == 0:
			for i in people.size():
				bomb[i] = _best(i, 0) <= 0
			after(1.4, func() -> void: _phase(1))
		else:
			var rows := standings(true)
			if total(me) > 0 and is_same(rows[0]["p"], people[me]):
				cheer(1.0)
			finish(rows, 1.6)
		return
	# quem está na vez também usa o relógio: sobe a pedida acima da sua e joga a vez para você, com menos descanso
	if q.size() > 1 and int(q[1]) == me and not quick:
		var r: int = q[0]
		var chave := "%d_%d_%d" % [r, ph, _n(r)]
		if not blefe.has(chave) and int(decl[me]) - int(decl[r]) <= 3 and int(decl[me]) + 1 <= int(_top(r) * 1.03):
			blefe[chave] = true
			if rng.randf() < 0.12 + 0.45 * float(Atributos.estilo(people[r])["ler"]):
				decl[r] = int(decl[me]) + 1
				hud.say("%s SOBE PARA %d KG" % [str(people[r]["sobrenome"]).to_upper(), int(decl[r])], "Passou a sua pedida: agora quem levanta é você", Hud.GOLD, 2.2)
				note("%s sobe a pedida para %d" % [people[r]["pais"], int(decl[r])])
				_board()
				after(1.7, _next)
				return
	prev = cur
	cur = int(q[0])
	bar_w = maxi(bar_w, int(decl[cur]))
	_board()
	if cur != me and (quick or not _worth(cur, q)):
		_rival_quick(cur)
		return
	st = "entrada"
	for k in ath.size():
		if k != cur and bars.has(k):
			_park(k)
	# Mesma escada da passarela de carpete. Quem desce usa o outro lado.
	var path: Array[Vector3] = []
	var p := ath[cur].position
	if p.y < SH - 0.04:
		if p.z < -3.65:
			path.append(Vector3(7.5, 0, -2.2))
		path.append(Vector3(6.0, SH, -2.2))
	if p.x > 3.4:
		path.append(Vector3(3.3, SH, -2.0))
	approach(cur, Vector3(0, PY, 0), 0.0, _call_me if cur == me else _rival_scene.bind(cur), Vector3.INF, path)


## Vale mostrar em cena? Quem levanta logo antes do jogador e, depois que ele termina, a última de quem briga pelo pódio.
func _worth(i: int, q: Array) -> bool:
	var k := q.find(me)
	if k >= 0:
		return k == 1
	if ph == 0 or _n(i) < 2:
		return false
	var better := 0
	for j in people.size():
		if j != i and not bomb[j] and _best(j, 0) + maxi(_best(j, 1), int(decl[j]) if _n(j) < 3 else 0) > _best(i, 0) + int(decl[i]):
			better += 1
	return better < 3


func _chance(i: int, w: int) -> float:
	# Puxada rápida ajuda a tirar a barra da plataforma, mas a
	# oscilação na recepção pesa mais ao se aproximar do limite.
	var load_k := float(w) / _top(i)
	var balance := lerpf(0.025,-0.065,smoothstep(0.94,1.02,load_k)) * athlete_plan(i)
	var entra := 0.10 * (dom(i, "entrada_barra") - 0.6) + (0.10 * (dom(i, "frieza") - 0.6) if _n(i) == 2 else 0.0)
	return clampf(0.97 + balance + entra - maxf(0.0, load_k - 0.94) * 5.5, 0.12, 0.99)


func _record(i: int, w: int, ok: bool) -> void:
	(res[i][ph] as Array).append([w, ok])
	if ok:
		stamp[i] = stamp_n
		stamp_n += 1
	if i != me:
		_plan(i, w, ok)
	note("%s %d kg %s" % [people[i]["pais"], w, "valeu" if ok else "falhou"])
	_board()


## Próxima pedida de um rival: sobe 1 a 4 kg depois de acertar, repete depois de errar e, na última tentativa do
## arremesso, pede o que precisa para assumir a ponta se estiver ao alcance.
func _plan(i: int, w: int, ok: bool) -> void:
	var n := _n(i)
	if n >= 3:
		return
	var top := _top(i)
	var d := w
	if ok:
		# quem levanta 200 kg sobe de 5 em 5; quem levanta 80, de 2 em 2
		d = w + maxi(1, roundi((rng.randf_range(0.013, 0.030) if n == 1 else rng.randf_range(0.007, 0.022)) * top + athlete_plan(i)))
	elif rng.randf() < 0.25:
		d = w + 1
	if ph == 1 and n == 2 and _best(i, 0) > 0:
		var lead := 0
		for j in people.size():
			if j != i:
				lead = maxi(lead, total(j))
		var need := lead + 1 - _best(i, 0)
		if need > d and float(need) <= top * 1.035:
			d = need
	decl[i] = maxi(mini(d, int(top * 1.06)), w + (1 if ok else 0))


func _rival_quick(i: int) -> void:
	for k in ath.size():
		if ath[k].position.y > 0.5:
			_park(k)
	var w: int = decl[i]
	var ok := rng.randf() < _chance(i, w)
	_record(i, w, ok)
	last_line = "%s  ·  %d kg  ·  %s" % [str(people[i]["sobrenome"]).to_upper(), w, "VALEU" if ok else "NÃO VALEU"]
	lights = [ok, ok, ok]
	PropsPrecisao.lights_set(lamps, lights)
	st = "painel"
	st_t = 0.0
	after(0.3 if quick else 1.0, _next)


## Um rival levanta em cena: mesma barra, mesmas fases, com a chance dele para a carga pedida.
func _rival_scene(i: int) -> void:
	var w: int = decl[i]
	_enter(i, w)
	var ok := rng.randf() < _chance(i, w)
	var k: Array = [[0.0, START], [0.9, START], [1.6, KNEE], [1.9, POWER], [2.06, EXTEND]]
	var end := 0.0
	if ph == 0:
		k.append_array([[2.4, SQUAT_OH], [3.0, SQUAT_OH]])
		end = 2.9
		if ok:
			k.append_array([[4.0, STAND_OH], [5.4, STAND_OH]])
			end = 5.2
	else:
		k.append_array([[2.4, SQUAT_FR], [2.9, SQUAT_FR]])
		end = 2.8
		if ok or rng.randf() < 0.6:
			k.append_array([[3.8, STAND_FR], [4.6, STAND_FR], [5.0, DIP], [5.15, STAND_FR], [5.44, SPLIT], [5.8, SPLIT]])
			end = 5.7
			if ok:
				k.append_array([[6.5, STAND_OH], [7.9, STAND_OH]])
				end = 7.7
	rv = {"i": i, "w": w, "ok": ok, "end": end, "done": false}
	seq = k
	seq_t = 0.0
	lean = 0.0
	st = "rival"
	st_t = 0.0
	note("rival em cena")


func _rival_tick() -> void:
	var i := int(rv["i"])
	if not drop:
		_pose(i, _seq_pose())
	if seq_t > 2.06 and seq_t < 2.2:
		whip = 1.0
	if st_t >= float(rv["end"]) and not bool(rv["done"]):
		rv["done"] = true
		var ok: bool = rv["ok"]
		lights = [ok, ok, ok]
		if rng.randf() < 0.25:
			lights[rng.randi() % 3] = not ok if ok else false
		PropsPrecisao.lights_set(lamps, lights)
		_release()
		if ok:
			Sfx.play("buzina", 0.4)
			cheer(0.45)
			ath[i].play("parado", {"blend": 0.3})
			after(0.25, _reage.bind(i, int(rv["w"]), true))
		else:
			Sfx.aww(0.35)
			_fall(ath[i])
			after(1.35, _reage.bind(i, int(rv["w"]), false))
		_record(i, int(rv["w"]), ok)
		last_line = "%s  ·  %d kg  ·  %s" % [str(people[i]["sobrenome"]).to_upper(), int(rv["w"]), "VALEU" if ok else "NÃO VALEU"]
		after(2.0, _next)


## O jogador é chamado: relógio de 1 minuto (2 quando segue a si mesmo).
func _call_me() -> void:
	st = "chamado"
	st_t = 0.0
	clock = 120.0 if prev == me else 60.0
	# quem segue a si mesmo não descansou; cada tentativa deixa um pouco nas pernas
	vigor = 1.0 - (0.012 if prev == me else 0.0) - 0.003 * (_n(me) + 3 * ph)
	var att := ph * 3 + _n(me)
	if att != chg_att:
		chg_att = att
		changes = 0
		chalk = false
	armed = false
	_barra_zero()
	ring = -1.0
	lean = 0.0
	leanv = 0.0
	firm = 0.0
	style = 0
	seq = [[0.0, START]]
	seq_t = 0.0
	_enter(me, int(decl[me]))
	_pose(me, START)
	hud.say("%d KG" % int(decl[me]), "%dª tentativa do %s%s" % [_n(me) + 1, "arremesso" if ph == 1 else "arranco", " · sem descanso, você segue a si mesmo" if prev == me else ""], Hud.WHITE, 1.6)
	cam.cut(Vector3(-2.6, PY + 1.0, 4.0), Vector3(0, PY + 0.7, 0), 40)
	note("chamado %d kg" % int(decl[me]))


## O tornozelo de referência não tem a mesma altura em todos os corpos.
## Na sustentação, a abertura dos pés também consome parte do alcance da
## perna. Reservar o fim da extensão para a suavização do joelho pela IK.
## A impulsão e o pé traseiro na tesoura continuam livres para sair do piso.
static func _support(a: Athlete, r: Dictionary, k: float) -> void:
	var hip: Vector3 = r.hip
	for side in 2:
		var key := "fl" if side == 0 else "fr"
		var leg := Athlete.Bn.COXA_E if side == 0 else Athlete.Bn.COXA_D
		var target: Vector3 = r[key]
		var planted := 1.0 - smoothstep(0.0,0.045,absf(target.y/k - 0.085))
		if planted <= 0.0:
			continue
		var femur: Vector3 = a.gp[leg]
		var knee: Vector3 = a.gp[leg+1]
		var foot: Vector3 = a.gp[leg+2]
		target.y = lerpf(target.y,foot.y,planted)
		r[key] = target
		var reach := (femur.distance_to(knee) + knee.distance_to(foot)) * 0.987
		var joint := femur - (a.gp[0] as Vector3)
		var offset := hip + joint - target
		var vertical := sqrt(maxf(0.0,reach*reach-offset.x*offset.x-offset.z*offset.z))
		hip.y = lerpf(hip.y,minf(hip.y,target.y - joint.y + vertical),planted)
	r.hip = hip


## Pose de levantamento num atleta, com a barra dele nas mãos.
func _pose(i: int, r0: Dictionary) -> void:
	var a := ath[i]
	var k := a.hip_h / 0.95
	var r := r0.duplicate()
	var h: Vector2 = r["h"]
	var ln := lean if i == me else 0.0
	var w := 0.27 if ph == 1 else 0.42
	# segundo tempo: do ombro para cima a barra passa rente ao rosto e o cotovelo vai da frente para o lado aos poucos
	var alto := smoothstep(1.46, 1.70, h.x) if ph == 1 else 1.0
	if ph == 1 and st in ["equilibra", "rival", "cai"]:
		h.y += 0.10 * sin(PI * clampf((h.x - 1.44) / 0.33, 0.0, 1.0))
	var c := Vector3(ln * 0.10, h.x * k, h.y)
	# braço travado: no alto, a altura da barra é a que o corpo deste atleta alcança com o cotovelo esticado
	var trava := alto
	if ph == 0:
		trava = smoothstep(26.0, 30.8, -(r.get("sh", Vector2.ZERO) as Vector2).x)
	for n: String in ["hip", "fl", "fr"]:
		r[n] = (r[n] as Vector3) * k
	r["hip"] = (r["hip"] as Vector3) + Vector3(ln * 0.05, 0, 0)
	_support(a,r,k)
	# a pegada larga do arranco começa mais agachada e mais inclinada, para a mão chegar à barra no chão
	var baixo := (1.0 - smoothstep(0.42, 0.80, h.x)) if ph == 0 else 0.35 * (1.0 - smoothstep(0.42, 0.80, h.x))
	r["hip"] = (r["hip"] as Vector3) + Vector3(0, -0.030, -0.025) * baixo * k
	r["spine"] = (r["spine"] as Vector3) + Vector3(9.0 * baixo, 0, -ln * 8.0)
	var tilt := ln * 0.10
	if trava > 0.0:
		c.y = lerpf(c.y, _alcance(a, r, w, c.z), trava)
	r["hl"] = c + Vector3(w, tilt * w, 0)
	r["hr"] = c + Vector3(-w, -tilt * w, 0)
	var suporte: Vector3 = r.get("hp", Vector3(0.35, -0.3, 1.0))
	var q: Vector3 = r.get("hp", Vector3(0.8, 0.2, -0.3 if h.x > 1.3 else 0.2))
	if ph == 1 and h.x > 1.3:
		q = suporte.normalized().slerp(Vector3(0.8, 0.2, -0.3).normalized(), alto)
	r["hlp"] = q
	r["hrp"] = Vector3(-q.x, q.y, q.z)
	if h.x > 1.3 and (ph == 1 or not r0.has("hp")):
		var dedos := Vector3(0, 0.5, -1).lerp(Vector3(0, 0.6, -0.6), alto)
		var palma := Vector3(0, 1, 0.4).lerp(Vector3(0, 0.6, 0.7), alto)
		r["hlf"] = dedos
		r["hrf"] = dedos
		r["hln"] = palma
		r["hrn"] = palma
	elif r0.has("hp"):
		r["hlf"] = Vector3(0, 0.5, -1)
		r["hrf"] = Vector3(0, 0.5, -1)
		r["hln"] = Vector3(0, 1, 0.4)
		r["hrn"] = Vector3(0, 1, 0.4)
	else:
		r["hlf"] = Vector3(0, -1, 0.1)
		r["hrf"] = Vector3(0, -1, 0.1)
		r["hln"] = Vector3(0, 0, -1)
		r["hrn"] = Vector3(0, 0, -1)
	r.erase("h")
	r.erase("hp")
	a.set_rig(r, 0.1)
	a.grip = [1.0, 1.0]
	# com a barra fora do chão o rosto e as veias mostram o peso
	if not drop and h.x > 0.3:
		a.strain = 0.75 + 0.25 * smoothstep(0.5, 1.6, h.x)
	if not drop and bars.has(i):
		var bn: Node3D = bars[i]
		bn.position = c
		bn.rotation = Vector3(0, 0, tilt)
		# a barra verga com a carga e chicoteia na virada
		var flex := (0.010 if h.x > 0.4 else 0.0) * float(bar_w) / (140.0 if fem else 220.0) + sin(t * 17.0) * whip * 0.03
		(bn.get_node("R") as Node3D).rotation.z = -flex
		(bn.get_node("L") as Node3D).rotation.z = flex


## Altura da barra, no espaço do atleta, com os cotovelos quase esticados nesta posição de tronco e pernas.
static func _alcance(a: Athlete, r: Dictionary, w: float, z: float) -> float:
	const Bn := Athlete.Bn
	var solto := {"hip": r["hip"], "spine": r["spine"], "sh": Vector2(-31, -31), "al": Vector3(180, 0, 0), "ar": Vector3(180, 0, 0)}
	var p := Pose.new()
	a.solve_rig(solto, p)
	var antes := a.pose
	a.pose = p
	var f := a.fk(p.hip * a.hip_h, p.q[0])
	a.pose = antes
	var o: Vector3 = ((f["P"] as PackedVector3Array)[Bn.BRACO_E] + (f["P"] as PackedVector3Array)[Bn.BRACO_D]) * 0.5
	var lado := absf((f["P"] as PackedVector3Array)[Bn.BRACO_E].x - o.x)
	var braco: float = (a.gp[Bn.ANTEBRACO_E] - a.gp[Bn.BRACO_E]).length() + (a.gp[Bn.MAO_E] - a.gp[Bn.ANTEBRACO_E]).length()
	braco *= 0.988
	return o.y + sqrt(maxf(0.01, braco * braco - pow(w - lado, 2.0) - pow(z - o.z, 2.0))) + (0.078 + 0.13 * (0.42 - w)) * a.hip_h


func _go(list: Array) -> void:
	seq = list
	seq_t = 0.0


func _seq_pose() -> Dictionary:
	# Duas chaves iguais são uma sustentação da barra. A cúbica geral
	# herdava a velocidade da subida durante toda a pausa (até 7,8 s).
	# Isole também a entrada e a saída da pausa para o quadril e as
	# solas desacelerarem no mesmo instante que a barra.
	var i := 0
	while i+1 < seq.size() and seq_t >= float(seq[i+1][0]):
		i += 1
	if i+1 == seq.size() or seq[i][1] == seq[i+1][1]:
		return seq[i][1]
	var starts_held: bool = i > 0 and seq[i-1][1] == seq[i][1]
	var ends_held: bool = i+2 < seq.size() and seq[i+1][1] == seq[i+2][1]
	if starts_held or ends_held:
		var u := inverse_lerp(float(seq[i][0]),float(seq[i+1][0]),seq_t)
		return Moves.mix(seq[i][1],seq[i+1][1],u)
	return Athlete.sample_keys(seq, seq_t)


## Meia altura da faixa em que a extensão pega cheia, em metros.
func _zone(hard: float) -> float:
	return (1.0 + 0.19 * game_plan) * lerpf(0.095, 0.05, clampf((hard - 0.8) / 0.3, 0, 1)) * byd(1.25, 1.0, 0.85) * Sport.ease_k()


func _barra_zero() -> void:
	by = Y0
	bv = 0.0
	bx = 0.0
	bxv = 0.0
	vmax_b = 0.0
	pico = 0.0
	saiu = false
	traco.clear()
	puxa_x = (1.0 if rng.randf() < 0.72 else -0.8) * rng.randf_range(0.7, 1.2)


## Peso relativo ao que o corpo aguenta agora.
func _carga() -> float:
	return float(decl[me]) / maxf(1.0, _limit() * vigor)


## Distância do corpo no caminho ideal: a barra vem para dentro até o joelho, roça a coxa e sai de leve na extensão.
static func caminho(y: float) -> float:
	return 0.12 - 0.045 * sin(clampf((y - Y0) / (YP - Y0), 0.0, 1.0) * PI) + 0.05 * smoothstep(YP, YE, y)


## Barra subindo na mão do atleta: força das pernas contra o peso, por fase.
func _sobe(h: float, forte: float) -> void:
	bv += 9.81 * (forte / _carga() - 1.0) * h
	if forte > 0.0:
		bv = maxf(bv, -0.2)
	by = maxf(Y0, by + bv * h)
	vmax_b = maxf(vmax_b, bv)
	traco.append(Vector2(bx, by))


## A barra foge do corpo; as direções a trazem de volta. Quem arranca com peso perto do limite sofre mais.
func _desvio(h: float) -> void:
	var foge := puxa_x * (0.34 + 0.42 * _carga()) + rng.randfn(0.0, 1.6) * 0.35 + 5.0 * bx
	bxv += (foge + Ctl.dir.x * byd(3.3, 2.9, 2.6)) * h
	bxv *= 1.0 - 2.4 * h
	bx = clampf(bx + bxv * h, -0.22, 0.22)


## Soltou: a extensão define quanto a barra ainda sobe e, com isso, quanto tempo há para entrar embaixo.
func _estende(zw: float) -> void:
	pq = absf(by - YP) / zw
	var hard := _carga()
	var forte := S3 - 0.13 * clampf(pq, 0.0, 2.6) - 1.1 * maxf(0.0, absf(bx) - 0.03)
	set_meta("forte", forte)
	# conta à frente, sem mexer na barra: quando estende, onde é o pico e até quando dá para entrar
	var y := by
	var vv := bv
	var tt := 0.0
	while y < YE and tt < 1.2:
		vv += 9.81 * (forte / hard - 1.0) / 240.0
		if vv <= 0.05:
			break
		y += vv / 240.0
		tt += 1.0 / 240.0
	pico = y + maxf(0.0, vv) * maxf(0.0, vv) / 19.62
	var need := NEED - 0.05 * (dom(me, "entrada_barra") - 0.6)
	folga = pico - need
	var fim := tt + maxf(0.0, vv) / 9.81 + sqrt(maxf(0.0, 2.0 * folga / 9.81)) - TD
	var meia := maxf(0.0, (fim - tt) * 0.5) if folga > 0.0 else 0.0
	ideal_t = maxf(0.16, tt + meia)
	# quem erra por um triz ainda briga com a barra: 25 ms de margem
	lim = (meia + 0.025 * byd(1.5, 1.0, 0.7) * float(folga > -0.02)) * byd(1.2, 1.0, 0.9) * (1.10 if chalk else 1.0) * Sport.ease_k() / ideal_t
	note("extensão y %.2f v %.2f desvio %.0f cm pico %.2f folga %.0f cm janela %.0f ms" % [by, bv, bx * 100.0, pico, folga * 100.0, meia * 2000.0])


## Uma linha com o que a barra fez, para a próxima tentativa.
func _leitura() -> String:
	return "pico %s m · %s m/s · %s" % [Sport.num(pico * A().hip_h / 0.95), Sport.num(vmax_b, 1), "barra no caminho" if absf(bx) < 0.03 else "%d cm %s" % [roundi(absf(bx) * 100.0), "à frente" if bx > 0.0 else "atrás"]]


func _tick(dt: float) -> void:
	st_t += dt
	seq_t += dt
	whip = maxf(0.0, whip - dt * 1.6)
	var hard := _carga()
	match st:
		"pedida":
			var ch := int(Ctl.hit("right")) - int(Ctl.hit("left")) + 5 * (int(Ctl.hit("up")) - int(Ctl.hit("down")))
			if ch != 0:
				decl[me] = clampi(int(decl[me]) + ch, pick_min, pick_max)
				Sfx.play("ferro", 0.3)
				_board()
			if (Ctl.hit("a") and st_t > 0.4) or st_t > 25.0:
				Sfx.play("ok", 0.5)
				st = "troca"
				_next()
		"chamado":
			clock -= dt
			_pose(me, START)
			Props.board_text(tela, "relogio", _mmss(clock), Vector2(0.36, -0.30), 0.2, Stage.GOLD if clock > 30.0 else Stage.CORAL)
			if not Ctl.held("a"):
				armed = true
			if clock <= 0.0:
				_fail("TEMPO ESGOTADO")
				return
			if Ctl.hit("up") and changes < 2 and clock > 30.0:
				changes += 1
				decl[me] = int(decl[me]) + 1
				Sfx.play("ferro", 0.4)
				var q := _pending()
				if int(q[0]) != me:
					hud.say("PEDIDA: %d KG" % int(decl[me]), "%s levanta antes de você" % str(people[int(q[0])]["sobrenome"]), Hud.GOLD, 2.0)
					st = "troca"
					cur = -1
					_park(me)
					after(1.8, _next)
					return
				bar_w = int(decl[me])
				_enter(me, bar_w)
				_board()
			if Ctl.hit("x") and not chalk and clock > 10.0:
				chalk = true
				clock -= 8.0
				Fx.at(fx, A().position + Vector3(0, 0.35, 0.3))
				hud.pop("MAGNÉSIO: pegada mais firme", Hud.TEAL, Vector2(hud.W * 0.5, hud.H * 0.6), 0.8)
			if armed and Ctl.held("a") and st_t > 0.5:
				st = "puxa"
				st_t = 0.0
				_barra_zero()
				hud.clear_msgs()
				Props.board_text(tela, "relogio", "", Vector2(0.36, -0.30), 0.2)
		"puxa":
			var h := dt * TS
			var zw := _zone(hard)
			if Ctl.held("a") and by < YP + zw * 2.2 and st_t < 6.0:
				_desvio(h)
				_sobe(h, lerpf(0.9, S1, minf(1.0, st_t * 5.0)) if by < YK else S2)
				# a transição custa: a alavanca é ruim, mas a barra tem de continuar subindo
				bv = maxf(bv, 0.42 if hard < 1.09 else 0.0)
				var r := Athlete.sample_keys([[Y0, START], [YK, KNEE], [YP, POWER], [YE, EXTEND]], by).duplicate()
				r["h"] = Vector2(by, caminho(by) + bx)
				_pose(me, r)
				A().layers = {1: Vector3(sin(t * 50) * 0.5 * hard, 0, 0)}
			else:
				A().layers = {}
				if by < Y0 + 0.05:
					_barra_zero()
					st = "chamado"
					st_t = 0.2
					return
				if by < YP - zw * 3.2:
					_fail("PUXADA CURTA")
					return
				_estende(zw)
				hud.pop("EXTENSÃO PERFEITA!" if pq < 0.4 else ("BOA EXTENSÃO" if pq <= 1.0 else ("ESTENDEU CEDO" if by < YP else "ESTENDEU TARDE")), Hud.GOLD if pq < 0.4 else (Hud.TEAL if pq <= 1.0 else Hud.CORAL), Vector2(hud.W * 0.5, hud.H * 0.3), 0.9)
				st = "entra"
				st_t = 0.0
				ring = 0.0
		"entra":
			var h2 := dt * TS
			ring += h2 / ideal_t
			_sobe(h2, float(get_meta("forte")) if by < YE and not saiu else 0.0)
			saiu = saiu or by >= YE
			if not saiu:
				_desvio(h2 * 0.5)
			var rp := Athlete.sample_keys([[Y0, START], [YK, KNEE], [YP, POWER], [YE, EXTEND]], minf(by, YE)).duplicate()
			rp["h"] = Vector2(by, caminho(by) + bx)
			_pose(me, rp)
			if Ctl.hit("a") or ring > 1.0 + maxf(lim, 0.25) + 0.05:
				ring_q = absf(ring - 1.0)
				var tarde := ring > 1.0
				ring = -1.0
				if ring_q > lim or absf(bx) > 0.15:
					_go([[0.0, rp], [0.28, SQUAT_FR if ph == 1 else SQUAT_OH]])
					st = "cai"
					st_t = 0.0
					set_meta("motivo", ("PERDEU À FRENTE" if bx > 0.0 else "PERDEU ATRÁS") if absf(bx) > 0.15 else ("BARRA BAIXA: FALTOU PUXADA" if folga <= 0.0 else ("ENTROU TARDE" if tarde else "ENTROU ANTES DE ESTENDER")))
				else:
					Sfx.play("ferro", 0.5)
					whip = 1.0
					hud.pop("PERFEITO!" if ring_q < lim * 0.3 else "BOA!", Hud.GOLD if ring_q < lim * 0.3 else Hud.TEAL)
					if ph == 1:
						_go([[0.0, rp], [0.30, SQUAT_FR], [0.75, SQUAT_FR], [1.7, STAND_FR], [9.0, STAND_FR]])
						st = "frente"
					else:
						_go([[0.0, rp], [0.32, SQUAT_OH], [1.0, SQUAT_OH], [2.1, STAND_OH], [9.0, STAND_OH]])
						st = "equilibra"
						stand_at = 2.1
						firm = 0.0
						# a barra que chegou longe do corpo já entra balançando
						lean = (0.06 + 0.2 * ring_q / lim + 2.6 * absf(bx)) * (1.0 if bx >= 0.0 else -1.0)
						leanv = 0.0
					st_t = 0.0
		"frente":
			_pose(me, _seq_pose())
			if Ctl.hit("left"):
				style = 0
				Sfx.play("bipe_fino", 0.4)
			if Ctl.hit("right"):
				style = 1
				Sfx.play("bipe_fino", 0.4)
			if (st_t > 1.8 and Ctl.hit("a")) or st_t > 4.5:
				st = "jerk"
				st_t = 0.0
				ring = 0.0
				_go([[0.0, STAND_FR], [0.5, DIP], [0.8, DIP]])
		"jerk":
			ring += dt / byd(0.8, 0.66, 0.56)
			_pose(me, _seq_pose())
			if (Ctl.hit("a") and st_t > 0.15) or ring > 1.25:
				ring_q = absf(ring - 1.0)
				lim = lerpf(0.24, 0.11, clampf((hard - 0.8) / 0.3, 0, 1)) * byd(1.3, 1.0, 0.85) * (0.7 if style == 1 else 1.0) * Sport.ease_k() * clampf(0.92 + 1.6 * folga, 0.85, 1.15)
				ring = -1.0
				st_t = 0.0
				if ring_q > lim:
					_go([[0.0, DIP], [0.25, PJ if style == 1 else SPLIT]])
					st = "cai"
					set_meta("motivo", "NÃO TRAVOU OS BRAÇOS")
				else:
					Sfx.play("ferro", 0.5)
					whip = 1.0
					if style == 1:
						_go([[0.0, DIP], [0.15, STAND_FR], [0.44, PJ], [0.7, PJ], [1.2, STAND_OH], [9.0, STAND_OH]])
						stand_at = 1.2
					else:
						_go([[0.0, DIP], [0.15, STAND_FR], [0.44, SPLIT], [0.9, SPLIT], [1.7, STAND_OH], [9.0, STAND_OH]])
						stand_at = 1.7
					st = "equilibra"
					firm = 0.0
					lean = (0.06 + 0.3 * ring_q / lim) * (0.5 if style == 1 else 1.0) * (1.0 if rng.randf() < 0.5 else -1.0)
					leanv = 0.0
		"equilibra":
			var k := 0.6 if ph == 1 and style == 1 else 1.0
			var push := lean * (1.5 + 1.3 * hard) + (sin(t * 2.1) * 0.35 + rng.randfn(0, 0.35)) * k
			leanv += (push + Ctl.dir.x * byd(5.2, 4.6, 4.2)) * dt
			leanv *= 1.0 - dt * (1.6 - 0.55 * game_plan)
			lean += leanv * dt
			_pose(me, _seq_pose())
			if absf(lean) > 1.0:
				_fail("PERDEU O EQUILÍBRIO")
				return
			if st_t > stand_at:
				firm = clampf(firm + (dt / (1.5 * k) if absf(lean) < 0.5 else -dt * 0.8), 0.0, 1.0)
				if firm >= 1.0 or Ctl.hit("b"):
					_judge()
		"cai":
			_pose(me, _seq_pose())
			if st_t > 0.26:
				_fail(str(get_meta("motivo", "NÃO VALEU")))
		"valeu":
			if not drop:
				_pose(me, _seq_pose())
			if st_t > 0.9 and not drop:
				_release()
				A().play("parado", {"blend": 0.3})
				after(0.25, _reage.bind(me, int(decl[me]), true))
		"rival":
			_rival_tick()
	if drop and bars.has(cur):
		var bn: Node3D = bars[cur]
		dv.y -= 9.8 * dt
		bn.position += dv * dt
		if bn.position.y < 0.225:
			bn.position.y = 0.225
			if dv.y < -1.0:
				Sfx.play("queda", 0.8, 0.8)
				Sfx.play("ferro", 0.7)
				cam.shake = 0.5 if cur == me else 0.25
				whip = 0.6
			dv.y = -dv.y * 0.22
			dv.z *= 0.6
		bn.rotation.z = move_toward(bn.rotation.z, 0, dt * 2)
		var fl := sin(t * 17.0) * whip * 0.02
		(bn.get_node("R") as Node3D).rotation.z = -fl
		(bn.get_node("L") as Node3D).rotation.z = fl
	_cams()


func _mmss(s: float) -> String:
	var v := maxi(0, int(ceilf(s)))
	return "%d:%02d" % [v / 60, v % 60]


## Barra largada: peso perto do limite ou que põe na frente é festa; a última tentativa perdida pesa mais que a primeira.
func _reage(i: int, w: int, ok: bool) -> void:
	if not Sport.draw_anim or phase != "play" and i != me:
		return
	var nota := -0.95 if _n(i) >= 3 else -0.55
	if ok:
		var lider := int((standings()[0] as Dictionary).get("i", -1)) == i
		nota = 1.0 if lider and _n(i) >= 2 or i == me and float(w) >= _limit() * 0.98 else (0.6 if _n(i) >= 2 else 0.4)
	Reage.lance(ath[i], nota)


func _release() -> void:
	drop = true
	dv = Vector3(0, 0.2, 0.75)


## Larga a barra e recua (tentativa perdida com a barra no alto).
func _fall(a: Athlete) -> void:
	a.layers = {}
	a.play_keys([[0.0, {"hip": Vector3(0, 0.55, -0.35), "spine": Vector3(20, 0, 0), "al": Vector3(110, 25, 0), "ar": Vector3(110, 25, 0), "el": 10.0, "er": 10.0, "fl": Vector3(0.2, 0.085, -0.05), "fr": Vector3(-0.2, 0.085, -0.15)}],
		[0.5, {"hip": Vector3(0, 0.88, -0.75), "spine": Vector3(16, 0, 0), "al": Vector3(30, 22, 0), "ar": Vector3(30, 22, 0), "el": 25.0, "er": 25.0, "fl": Vector3(0.16, 0.085, -0.62), "fr": Vector3(-0.16, 0.085, -0.80)}],
		[1.6, {"hip": Vector3(0, 0.93, -0.75), "spine": Vector3(26, 0, 0), "head": Vector3(22, 0, 0), "al": Vector3(8, 26, 0), "ar": Vector3(8, 26, 0), "el": 60.0, "er": 60.0, "fl": Vector3(0.14, 0.085, -0.70), "fr": Vector3(-0.14, 0.085, -0.80)}]], {"blend": 0.15})


## Os três árbitros: soltar antes do sinal e braço flexionado dão luz vermelha; duas vermelhas anulam.
func _judge() -> void:
	var reds := 0
	if firm < 1.0:
		reds += 1
	if firm < 0.6:
		reds += 1
	if ring_q > lim * 0.75:
		reds += 1
	lights = [true, true, true]
	var idx := [0, 1, 2]
	for k in mini(reds, 3):
		var j := rng.randi() % idx.size()
		lights[idx[j]] = false
		idx.remove_at(j)
	if firm >= 1.0:
		Sfx.play("buzina", 0.5)
	if reds <= 1:
		_good(reds)
	else:
		_fail("SOLTOU ANTES DO SINAL" if firm < 0.6 else "BRAÇOS FLEXIONADOS", true)


func _fail(why: String, keep := false) -> void:
	st = "falhou"
	st_t = 0.0
	ring = -1.0
	if not keep:
		lights = [false, false, false]
	PropsPrecisao.lights_set(lamps, lights)
	if bars.has(me) and (bars[me] as Node3D).position.y > 0.3:
		_release()
		_fall(A())
	else:
		A().layers = {}
	after(1.35, _reage.bind(me, int(decl[me]), false))
	hud.say(why, "NÃO VALEU · %d kg%s" % [int(decl[me]), "  ·  " + _leitura() if pico > 0.0 else ""], Hud.CORAL, 2.4)
	Sfx.aww(0.6)
	_record(me, int(decl[me]), false)
	if ph == 0 and _n(me) >= 3 and _best(me, 0) <= 0:
		quick = true
		after(2.4, func() -> void:
			hud.say("SEM ARRANCO VÁLIDO", "Sem total: você está fora da disputa", Hud.CORAL, 2.8))
		after(5.0, _after_me)
		return
	after(2.8, _after_me)


func _good(reds: int) -> void:
	st = "valeu"
	st_t = 0.0
	PropsPrecisao.lights_set(lamps, lights)
	var w := int(decl[me])
	_record(me, w, true)
	cheer(clampf(0.4 + (float(w) / _limit() - 0.8) * 2.5, 0.4, 1.0))
	hud.say("%d KG" % w, ("VALEU · três luzes brancas" if reds == 0 else "VALEU · duas brancas e uma vermelha") + "  ·  " + _leitura(), Hud.GOLD, 2.4)
	after(3.2, _after_me)


## Depois da tentativa do jogador: nova pedida (a barra não desce) ou segue a ordem.
func _after_me() -> void:
	if phase != "play":
		return
	if _n(me) < 3 and not quick:
		var last: Array = res[me][ph][-1]
		var mn := maxi(int(last[0]) + (1 if bool(last[1]) else 0), bar_w)
		_ask(mn + (2 if bool(last[1]) else 0), mn)
	else:
		if ath[me].position.y > 0.5:
			_park(me)
		st = "troca"
		_next()


## Classificação: no arranco, pelo melhor arranco; depois, pelo total (empate: quem chegou primeiro).
func standings(fim := false) -> Array:
	var rows: Array = []
	for i in people.size():
		var s := _best(i, 0)
		var tt := total(i)
		var key := 0.0
		var txt := ""
		if ph == 0 and not fim:
			key = s * 10.0 - float(stamp[i]) * 0.001 if s > 0 else -1.0
			txt = str(s) if s > 0 else ("X" if _n(i) >= 3 else "—")
		elif tt > 0:
			key = 100000.0 + tt * 10.0 - float(stamp[i]) * 0.001
			txt = str(tt)
		elif bomb[i] or fim or _n(i) >= 3:
			key = float(s) * 0.01
			txt = "sem total"
		else:
			key = 1000.0 + s
			txt = "%d + —" % s
		rows.append({"p": people[i], "valor": float(tt) if tt > 0 else -1.0, "txt": txt, "i": i, "k": key})
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["k"]) > float(b["k"]))
	return rows


## Painel de tentativas atrás da plataforma e telão: quem está na barra, a carga, a tentativa e os próximos.
func _board() -> void:
	if tela.is_empty() or res.is_empty():
		return
	var q := _pending()
	var who := cur if cur >= 0 else (int(q[0]) if not q.is_empty() else -1)
	var nm := "" if who < 0 else "%s  %s" % [people[who]["pais"], str(people[who]["sobrenome"]).to_upper()]
	var fase := "ARREMESSO" if ph == 1 else "ARRANCO"
	Props.board_text(tela, "nome", nm, Vector2(-0.14, 0.14), 0.15, Color.WHITE)
	Props.board_text(tela, "kg", "%d kg" % bar_w if bar_w > 0 else "", Vector2(-0.20, -0.12), 0.3, Stage.GOLD)
	Props.board_text(tela, "tent", "" if who < 0 else "%s · %dª tentativa" % [fase, mini(_n(who) + 1, 3)], Vector2(-0.14, -0.36), 0.1, Color("#c9d3e0"))
	for k in 3:
		var s := ""
		if k + 1 < q.size():
			var j: int = q[k + 1]
			s = "%s %d" % [people[j]["pais"], int(decl[j])]
		Props.board_text(tela, "px%d" % k, s, Vector2(0.36, 0.16 - k * 0.13), 0.1, Color("#c9d3e0"))
	for d: Dictionary in faces:
		Props.jumbo_text(faces, "nome", nm, Vector2(0, 0.12), 0.13, Color.WHITE)
		Props.jumbo_text(faces, "kg", "%d kg" % bar_w if bar_w > 0 else fase, Vector2(0, -0.14), 0.26, Stage.GOLD)
		break


func _cams() -> void:
	var o := Vector3(0, PY, 0)
	match st:
		"pedida", "painel", "troca", "espera":
			cam.to(WIDE, Vector3(0.3, 2.6, -2.0), 56, 2.5)
		"chamado":
			cam.to(o + Vector3(-1.9, 0.95, 3.0), o + Vector3(0.35, 0.65, 0), 40, 3.0)
		"puxa":
			cam.to(o + Vector3(-1.6, 0.95, 2.85), o + Vector3(0.3, 0.80, 0), 42, 3.0)
		"entra", "jerk", "frente":
			cam.to(o + Vector3(-1.4, 1.0, 3.5), o + Vector3(0.2, 1.0, 0), 44, 5.0)
		"equilibra":
			cam.to(o + Vector3(0.4, 0.7, 4.2), o + Vector3(0, 1.15, 0), 42, 2.0)
		"rival":
			cam.to(o + Vector3(1.9, 0.9, 4.6), o + Vector3(0, 1.05, 0), 42, 2.5)
		_:
			cam.to(o + Vector3(1.6, 1.3, 3.6), o + Vector3(0, 1.05, 0), 40, 2.5)


func _hud(h: Hud) -> void:
	if phase == "fim":
		h.board(str(ev["prova"]), results)
	if phase != "play" or res.is_empty():
		return
	h.board("ARRANCO" if ph == 0 else "TOTAL", standings())
	h.clock("%d kg" % bar_w if bar_w > 0 else "—", ("ARREMESSO" if ph == 1 else "ARRANCO") + " · NA BARRA")
	if st == "entrada":
		h.hint("Segure {a} para acelerar a entrada", h.H - 50, 22)
	# ordem da barra
	var q := _pending()
	var x := h.W - 48.0
	h.slab(Rect2(x - 300, 150, 300, 32), Hud.CORAL, 12)
	h.text(Vector2(x - 150, 166), "ORDEM DA BARRA", 19, Hud.WHITE, "destaque")
	for k in mini(q.size(), 5):
		var i: int = q[k]
		var y := 186.0 + k * 35.0
		h.slab(Rect2(x - 300, y, 300, 32), Color(Hud.NAVY2 if i == me else Hud.NAVY, 0.9), 12)
		h.flag(people[i]["pais"], Rect2(x - 288, y + 7, 26, 18))
		h.text(Vector2(x - 254, y + 16), str(people[i]["sobrenome"]), 19, Hud.GOLD if i == me else Hud.WHITE, "texto_forte", -1, 0, 120)
		h.text(Vector2(x - 62, y + 16), "%d kg" % int(decl[i]), 20, Hud.GOLD if i == me else Hud.WHITE, "numero", 1)
		h.text(Vector2(x - 20, y + 16), "%d/3" % (_n(i) + 1), 16, Hud.DIM, "texto", 1)
	# as tentativas do jogador
	for p in 2:
		var line := "ARRANCO" if p == 0 else "ARREMESSO"
		h.text(Vector2(56, 446 + p * 30), line, 18, Hud.DIM, "texto_forte", -1, 4)
		var l: Array = res[me][p]
		for k in l.size():
			h.text(Vector2(190 + k * 74, 446 + p * 30), ("%d" % int(l[k][0])) + ("" if bool(l[k][1]) else " X"), 20, Hud.WHITE if bool(l[k][1]) else Hud.CORAL, "numero", -1, 4)
	if lights.size() == 3:
		for i in 3:
			h.draw_circle(Vector2(h.W * 0.5 - 70 + i * 70, 200), 27, Hud.NAVY, true, -1, true)
			h.draw_circle(Vector2(h.W * 0.5 - 70 + i * 70, 200), 21, Color.WHITE if lights[i] else Color("#e8202c"), true, -1, true)
	var hard := float(decl[me]) / _limit()
	if st in ["puxa", "entra"]:
		hard = _carga()
	match st:
		"pedida":
			h.rect(Rect2(h.W * 0.5 - 230, h.H - 196, 460, 106), Color(Hud.NAVY, 0.9), 14)
			h.text(Vector2(h.W * 0.5, h.H - 128), "◀  %d KG  ▶" % int(decl[me]), 54, Hud.GOLD, "destaque", 0, 0)
			h.text(Vector2(h.W * 0.5, h.H - 172), "SUA PEDIDA · %dª TENTATIVA" % (_n(me) + 1), 20, Hud.DIM, "texto_forte", 0, 0)
			h.text(Vector2(h.W * 0.5, h.H - 216), "LEVE" if hard < 0.88 else ("FIRME" if hard < 0.96 else ("NO LIMITE" if hard <= 1.0 else "ACIMA DO SEU MELHOR")), 26, Hud.TEAL if hard < 0.96 else (Hud.WHITE if hard <= 1.0 else Hud.CORAL), "destaque", 0, 6)
			h.hint("{left}{right} 1 kg  ·  {up}{down} 5 kg  ·  {a} declara (quem pede menos levanta antes)", h.H - 50, 24)
		"chamado":
			h.rect(Rect2(h.W * 0.5 - 90, 118, 180, 62), Color(Hud.NAVY, 0.9), 12)
			h.text(Vector2(h.W * 0.5, 150), _mmss(clock), 44, Hud.GOLD if clock > 30.0 else Hud.CORAL, "numero", 0, 0)
			var tip := "Segure {a} para puxar"
			if changes < 2 and clock > 30.0:
				tip += "  ·  {up} sobe a pedida (%d de 2)" % (changes + 1)
			if not chalk:
				tip += "  ·  {x} magnésio (gasta 8 s)"
			h.hint(tip, h.H - 50, 24)
		"puxa":
			_painel_barra(h, hard)
			h.hint("Segure {a} e mantenha a barra perto com {left}{right}  ·  solte {a} na posição de força", h.H - 50, 24)
		"entra":
			_painel_barra(h, hard)
			h.ring(ring, absf(ring - 1.0) <= lim, "a", "ENTRA!", Vector2(h.W * 0.60, h.H * 0.45))
			h.hint("{a} entra embaixo quando a barra chegar ao alto", h.H - 50, 24)
		"jerk":
			h.ring(ring, false, "a", "EMPURRA!", Vector2(h.W * 0.68, h.H * 0.45))
		"frente":
			var names := ["TESOURA", "DE FORÇA"]
			var desc := ["Janela normal, mais balanço depois", "Janela 30% menor, firma mais depressa"]
			for k in 2:
				var rc := Rect2(h.W * 0.5 - 330 + k * 340, h.H - 170, 320, 76)
				h.rect(rc, Color(Hud.TEAL if style == k else Hud.NAVY, 0.92), 10)
				h.text(rc.position + Vector2(160, 26), names[k], 26, Hud.NAVY if style == k else Hud.WHITE, "destaque", 0, 0)
				h.text(rc.position + Vector2(160, 56), desc[k], 17, Hud.NAVY if style == k else Hud.DIM, "texto", 0, 0, 300)
			h.hint("{left}{right} escolhe o segundo tempo  ·  {a} começa o empurrão", h.H - 50, 24)
		"equilibra":
			var r := Rect2(h.W * 0.5 - 260, h.H - 130, 520, 22)
			h.rect(r.grow(5), Color(Hud.NAVY, 0.9), 10)
			h.rect(Rect2(r.position.x + 130, r.position.y, 260, 22), Color(Hud.TEAL, 0.6), 5)
			h.draw_circle(Vector2(h.W * 0.5 + clampf(lean, -1, 1) * 255, r.position.y + 11), 17, Hud.WHITE if absf(lean) < 0.5 else Hud.CORAL, true, -1, true)
			h.bar(Rect2(h.W * 0.5 - 180, h.H - 176, 360, 18), firm, Hud.GOLD if firm >= 0.6 else Hud.CORAL, Vector2(-1, -1), Vector2(-1, -1), "SINAL DOS ÁRBITROS")
			h.hint("{left}{right} segura o equilíbrio até o sinal  ·  {b} larga antes (arrisca luz vermelha)", h.H - 50, 24)
		"rival":
			var i := int(rv["i"])
			h.text(Vector2(h.W * 0.5, 150), "%s  ·  %d kg  ·  %dª tentativa" % [str(people[i]["sobrenome"]).to_upper(), int(rv["w"]), mini(_n(i) + (0 if bool(rv["done"]) else 1), 3)], 28, Hud.WHITE, "destaque", 0, 6)
		"painel":
			h.rect(Rect2(h.W * 0.5 - 300, h.H - 150, 600, 54), Color(Hud.NAVY, 0.9), 12)
			h.text(Vector2(h.W * 0.5, h.H - 123), last_line, 26, Hud.WHITE, "destaque", 0, 0, 580)


## A barra vista de lado: altura, caminho ideal, faixa de estender e o traço desta tentativa.
func _painel_barra(h: Hud, hard: float) -> void:
	var r := Rect2(h.W * 0.652, h.H * 0.27, 190, h.H * 0.48)
	h.rect(r.grow(12), Color(Hud.NAVY, 0.88), 12)
	h.text(Vector2(r.get_center().x, r.position.y + 6), "CAMINHO DA BARRA", 17, Hud.WHITE, "destaque")
	var y1 := 1.5
	var px := func(x: float, y: float) -> Vector2:
		return Vector2(r.position.x + 78.0 + (caminho(minf(y, YE)) - 0.12 + x) * 420.0, r.end.y - 8.0 - (r.size.y - 40.0) * (y - Y0) / (y1 - Y0))
	# corredor bom
	var le := PackedVector2Array()
	var ld := PackedVector2Array()
	for k in 25:
		var y := lerpf(Y0, y1, k / 24.0)
		le.append(px.call(-0.03, y))
		ld.append(px.call(0.03, y))
	ld.reverse()
	le.append_array(ld)
	h.draw_colored_polygon(le, Color(Hud.TEAL, 0.28))
	var zw := _zone(hard)
	if st == "puxa":
		var a: Vector2 = px.call(0.0, YP + zw)
		var b: Vector2 = px.call(0.0, YP - zw)
		h.draw_rect(Rect2(r.position.x, a.y, r.size.x, b.y - a.y), Color(Hud.GOLD, 0.45))
	else:
		var n: Vector2 = px.call(0.0, pico - folga)
		h.draw_line(Vector2(r.position.x, n.y), Vector2(r.end.x, n.y), Hud.GOLD if folga > 0.0 else Hud.CORAL, 3.0)
		h.text(Vector2(r.end.x - 4, n.y - 12), "altura de entrada", 14, Hud.WHITE, "texto", 1)
	for m: Array in [[YK, "joelho"], [YP, "força"], [YE, "extensão"]]:
		var q: Vector2 = px.call(0.0, float(m[0]))
		h.draw_line(Vector2(r.position.x, q.y), Vector2(r.position.x + 16, q.y), Color(1, 1, 1, 0.5), 2.0)
		h.text(Vector2(r.end.x - 4, q.y), str(m[1]), 14, Hud.DIM.lightened(0.3), "texto", 1)
	if traco.size() > 2:
		var l := PackedVector2Array()
		for k in range(0, traco.size(), maxi(1, traco.size() / 60)):
			l.append(px.call(traco[k].x, traco[k].y))
		if l.size() > 1:
			h.draw_polyline(l, Color(1, 1, 1, 0.75), 3.0, true)
	var c: Vector2 = px.call(bx, by)
	h.draw_circle(c, 11.0, Hud.WHITE if absf(bx) < 0.03 else (Hud.GOLD if absf(bx) < 0.08 else Hud.CORAL), true, -1, true)
	h.text(Vector2(r.position.x + 4, r.end.y + 2), "%s m/s" % Sport.num(bv, 1), 19, Hud.WHITE, "numero", -1, 4)


func _bot(_dt: float) -> void:
	Ctl.bot_btn = {}
	Ctl.bot_dir = Vector2.ZERO
	match st:
		"pedida":
			# abre firme e sobe até o limite na terceira
			var goal := maxi(pick_min, int(_limit() * [0.945, 0.985, 1.02][mini(_n(me), 2)]))
			if int(decl[me]) < goal and int(t * 30) % 2 == 0:
				Ctl.bot_dir.x = 1.0
			Ctl.bot_btn["a"] = st_t > 0.8 and int(decl[me]) >= goal
		"chamado":
			Ctl.bot_btn["x"] = st_t > 0.3 and st_t < 0.4
			Ctl.bot_btn["a"] = st_t > 1.0
			bot_goal = YP + rng.randfn(0.0, 0.032)
		"puxa":
			Ctl.bot_btn["a"] = by < bot_goal
			Ctl.bot_dir.x = clampf(-(bx * 16.0 + bxv * 4.0) + rng.randfn(0.0, 0.5), -1.0, 1.0)
		"frente":
			Ctl.bot_btn["a"] = st_t > 2.2 and int(t * 30) % 2 == 0
		"entra", "jerk":
			if st_t < 0.05:
				bot_ring = rng.randfn(1.0, 0.1)
			Ctl.bot_btn["a"] = ring > bot_ring
		"equilibra":
			Ctl.bot_dir.x = -clampf(lean * 3.0 + leanv * 1.2, -1, 1)
