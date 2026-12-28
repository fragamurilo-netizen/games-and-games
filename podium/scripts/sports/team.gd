class_name TeamSport
extends Duel
## Esportes de invasão com gol: futebol, handebol, hóquei, polo aquático e lacrosse.
## O time do jogador ataca para -Z (à direita na TV). Quem tem a bola é `own`; solta, ela voa e quica
## de verdade e cada time manda quem chega primeiro. O jogador controla sempre quem está com a bola,
## quem vai receber ou o defensor mais perto. Os números de cada esporte ficam em CFG.

const Intervalo := preload("res://scripts/ui/intervalo.gd")
const Footwork := preload("res://scripts/athlete/football_motion.gd")
const Keeper := preload("res://scripts/sports/keeper.gd")
const Restart := preload("res://scripts/sports/football_restart.gd")
const FootballRead := preload("res://scripts/sports/football_read.gd")
const FootballBlock := preload("res://scripts/sports/football_block.gd")
const FootballTouch := preload("res://scripts/sports/football_touch.gd")
const FootballLines := preload("res://scripts/sports/football_lines.gd")
const BallStyle := preload("res://scripts/sports/ball_style.gd")
const Booking := preload("res://scripts/sports/booking.gd")
## Campos e gols nas medidas oficiais: HL e HW são meio comprimento e meia largura, em metros (tools/quadras_test.gd confere).
const CFG := {
	"futebol": {"n": 11, "HL": 52.5, "HW": 34.0, "gw": 3.66, "gh": 2.44, "gd": 2.0, "bola": "futebol", "modo": "pe", "run": 5.8, "sprint": 8.5, "passe": 17.0, "chute": 25.0,
		"alcance": 25.0, "area": 0.0, "min": 90, "gk": 4.0, "R": 0.11, "corpo": "equipe", "kit": "futebol", "defesa": 0.80, "craque": 9, "roubo": 1.0, "cam": [12.0, 17.0, 32.0]},
	"handebol": {"n": 7, "HL": 20.0, "HW": 10.0, "gw": 1.5, "gh": 2.0, "gd": 1.0, "bola": "handebol", "modo": "mao", "run": 4.8, "sprint": 6.8, "passe": 15.0, "chute": 23.0,
		"alcance": 11.5, "area": 6.0, "min": 60, "gk": 1.1, "R": 0.092, "corpo": "alto", "kit": "futebol", "defesa": 0.52, "craque": 3, "roubo": 0.3, "cam": [8.5, 12.0, 36.0]},
	"hoquei": {"n": 11, "HL": 45.7, "HW": 27.5, "gw": 1.83, "gh": 2.14, "gd": 1.2, "bola": "hoquei", "modo": "taco", "run": 5.5, "sprint": 7.9, "passe": 18.5, "chute": 28.0,
		"alcance": 15.0, "area": 0.0, "min": 60, "gk": 1.6, "R": 0.05, "corpo": "equipe", "kit": "hoquei", "defesa": 0.74, "craque": 9, "roubo": 0.8, "cam": [11.5, 16.0, 32.0]},
	"polo": {"n": 7, "HL": 12.5, "HW": 10.0, "gw": 1.5, "gh": 0.90, "gd": 0.8, "bola": "polo", "modo": "agua", "run": 1.5, "sprint": 2.3, "passe": 10.0, "chute": 18.0,
		"alcance": 9.5, "area": 2.0, "min": 32, "gk": 0.6, "R": 0.11, "corpo": "nado", "kit": "polo", "defesa": 0.54, "craque": 3, "roubo": 0.32, "cam": [6.4, 9.0, 38.0]},
	"lacrosse": {"n": 6, "HL": 28.0, "HW": 18.0, "gw": 0.92, "gh": 1.83, "gd": 1.6, "bola": "lacrosse", "modo": "rede", "run": 5.3, "sprint": 7.5, "passe": 18.0, "chute": 30.0,
		"alcance": 14.5, "area": 3.0, "min": 32, "gk": 0.9, "R": 0.05, "corpo": "equipe", "kit": "hoquei", "defesa": 0.60, "craque": 4, "roubo": 0.55, "cam": [10.0, 13.0, 36.0]},
}
## Posições: x de -1 a 1, y de 0 (nosso gol) a 1 (gol deles). O primeiro é o goleiro.
const FORM := {
	"futebol": [Vector2(0, 0.02), Vector2(-0.72, 0.27), Vector2(-0.26, 0.19), Vector2(0.26, 0.19), Vector2(0.72, 0.27), Vector2(0, 0.38), Vector2(-0.40, 0.52), Vector2(0.40, 0.52), Vector2(-0.72, 0.76), Vector2(0, 0.82), Vector2(0.72, 0.76)],
	"hoquei": [Vector2(0, 0.02), Vector2(-0.66, 0.26), Vector2(-0.24, 0.19), Vector2(0.24, 0.19), Vector2(0.66, 0.26), Vector2(0, 0.40), Vector2(-0.45, 0.52), Vector2(0.45, 0.52), Vector2(-0.66, 0.78), Vector2(0, 0.80), Vector2(0.66, 0.78)],
	"handebol": [Vector2(0, 0.02), Vector2(-0.90, 0.80), Vector2(-0.52, 0.70), Vector2(0, 0.68), Vector2(0.52, 0.70), Vector2(0.90, 0.80), Vector2(0.18, 0.825)],
	"polo": [Vector2(0, 0.02), Vector2(-0.80, 0.80), Vector2(-0.55, 0.62), Vector2(0, 0.58), Vector2(0.55, 0.62), Vector2(0.80, 0.80), Vector2(0.05, 0.84)],
	"lacrosse": [Vector2(0, 0.03), Vector2(-0.55, 0.52), Vector2(0.55, 0.52), Vector2(-0.60, 0.78), Vector2(0, 0.70), Vector2(0.60, 0.78)],
}
## Linha de defesa de quem fecha em volta da área.
const DEF := {
	"handebol": [Vector2(0, 0.02), Vector2(-0.82, 0.13), Vector2(-0.48, 0.17), Vector2(-0.16, 0.185), Vector2(0.16, 0.185), Vector2(0.48, 0.17), Vector2(0.82, 0.13)],
	"polo": [Vector2(0, 0.02), Vector2(-0.70, 0.18), Vector2(-0.42, 0.26), Vector2(-0.05, 0.30), Vector2(0.42, 0.26), Vector2(0.70, 0.18), Vector2(0.0, 0.17)],
	"lacrosse": [Vector2(0, 0.03), Vector2(-0.50, 0.24), Vector2(0.50, 0.24), Vector2(-0.30, 0.18), Vector2(0, 0.28), Vector2(0.30, 0.18)],
}
const LUNGE := [
	[0.0, {"hip": Vector3(0, 0.74, 0.0), "spine": Vector3(34, 0, 0), "head": Vector3(-22, 0, 0), "hl": Vector3(0.24, 0.90, 0.40), "hr": Vector3(-0.22, 0.90, 0.44), "fl": Vector3(0.20, 0.085, 0.10), "fr": Vector3(-0.20, 0.085, -0.16), "flf": Vector3(0.1, 0, 1), "frf": Vector3(-0.2, 0, 1)}],
	[0.16, {"hip": Vector3(0, 0.62, 0.18), "spine": Vector3(44, 12, 0), "head": Vector3(-30, 0, 0), "hl": Vector3(0.34, 0.86, 0.36), "hr": Vector3(-0.10, 0.74, 0.86), "fl": Vector3(0.18, 0.085, -0.34), "fr": Vector3(-0.16, 0.085, 0.62), "flf": Vector3(0.2, -0.4, 1), "frf": Vector3(0, 0, 1)}],
	[0.55, {"hip": Vector3(0, 0.80, 0.06), "spine": Vector3(24, 0, 0), "head": Vector3(-14, 0, 0), "hl": Vector3(0.28, 0.96, 0.34), "hr": Vector3(-0.28, 0.96, 0.34), "fl": Vector3(0.22, 0.085, -0.04), "fr": Vector3(-0.22, 0.085, 0.10), "flf": Vector3(0.2, 0, 1), "frf": Vector3(-0.2, 0, 1)}],
]
const SLIDE := [
	[0.0, {"hip": Vector3(0, 0.62, 0.0), "spine": Vector3(10, 0, 0), "head": Vector3(-8, 0, 0), "hl": Vector3(0.40, 0.80, 0.10), "hr": Vector3(-0.40, 0.80, 0.0), "fl": Vector3(0.18, 0.085, -0.10), "fr": Vector3(-0.14, 0.085, 0.36), "flf": Vector3(0.1, 0, 1), "frf": Vector3(0, 0, 1)}],
	[0.18, {"hip": Vector3(0.05, 0.17, 0.10), "rot": Vector3(-34, 0, 24), "spine": Vector3(22, 0, 0), "head": Vector3(12, 0, 0), "hl": Vector3(0.46, 0.08, -0.32), "hr": Vector3(-0.42, 0.62, 0.10), "fl": Vector3(0.24, 0.10, 0.42), "fr": Vector3(-0.12, 0.13, 1.00), "flp": Vector3(1, 0.4, 0.5), "flf": Vector3(0.6, 0, 0.6), "frf": Vector3(0, 0.7, 1)}],
	[0.55, {"hip": Vector3(0.05, 0.14, 0.16), "rot": Vector3(-38, 0, 28), "spine": Vector3(26, 0, 0), "head": Vector3(14, 0, 0), "hl": Vector3(0.48, 0.06, -0.30), "hr": Vector3(-0.42, 0.50, 0.14), "fl": Vector3(0.24, 0.10, 0.48), "fr": Vector3(-0.12, 0.10, 1.05), "flp": Vector3(1, 0.4, 0.5), "flf": Vector3(0.6, 0, 0.6), "frf": Vector3(0, 0.8, 1)}],
	[1.0, {"hip": Vector3(0, 0.80, 0.10), "spine": Vector3(26, 0, 0), "head": Vector3(-10, 0, 0), "hl": Vector3(0.28, 0.90, 0.30), "hr": Vector3(-0.28, 0.90, 0.30), "fl": Vector3(0.18, 0.085, 0.0), "fr": Vector3(-0.18, 0.085, 0.24), "flf": Vector3(0.1, 0, 1), "frf": Vector3(-0.1, 0, 1)}],
]
## Cobrança de lateral: bola atrás da cabeça e soltura à frente.
const THROW := [
	[0.0, {"hip": Vector3(0, 0.88, 0), "spine": Vector3(-14, 0, 0), "head": Vector3(6, 0, 0), "hl": Vector3(0.11, 1.78, -0.16), "hr": Vector3(-0.11, 1.78, -0.16), "fl": Vector3(0.13, 0.085, 0.24), "fr": Vector3(-0.13, 0.085, -0.22), "flf": Vector3(0.1, 0, 1), "frf": Vector3(-0.1, -0.2, 1)}],
	[0.18, {"hip": Vector3(0, 0.90, 0.05), "spine": Vector3(16, 0, 0), "head": Vector3(-8, 0, 0), "hl": Vector3(0.12, 1.92, 0.36), "hr": Vector3(-0.12, 1.92, 0.36), "fl": Vector3(0.13, 0.085, 0.24), "fr": Vector3(-0.13, 0.10, -0.22), "flf": Vector3(0.1, 0, 1), "frf": Vector3(-0.1, -0.5, 1)}],
	[0.55, {"hip": Vector3(0, 0.84, 0.04), "spine": Vector3(24, 0, 0), "head": Vector3(-14, 0, 0), "hl": Vector3(0.24, 1.10, 0.44), "hr": Vector3(-0.24, 1.10, 0.44), "fl": Vector3(0.14, 0.085, 0.24), "fr": Vector3(-0.14, 0.085, -0.10), "flf": Vector3(0.1, 0, 1), "frf": Vector3(-0.1, 0, 1)}],
]
## Chance de falta num bote errado: [em pé, carrinho].
const FOUL := {"futebol": [0.13, 0.40], "handebol": [0.16, 0.0], "hoquei": [0.08, 0.0], "polo": [0.12, 0.0]}
const Y_POOL := -0.12
## Arrasto do ar por metro (0,5 · densidade · Cd · área / massa).
var flutua := {}                    # balanço da bola sem giro (ver _sem_giro)
var _aero: Array = []
var fora: BolaFora = null           # a bola que saiu e ainda voa
const DRAG := {"futebol": 0.0125, "handebol": 0.0115, "hoquei": 0.007, "lacrosse": 0.0095, "polo": 0.014, "basquete": 0.018, "3x3": 0.018}
## Regulamento: tempos de jogo, nome do tempo e o que decide o empate no mata-mata.
## "extra" = prorrogação (segundos de jogo aqui); "pen" = disputa de pênaltis depois dela; "ouro" = o primeiro a marcar vence.
const REG := {
	"futebol": {"n": 2, "nome": "TEMPO", "extra": 24.0, "pen": true, "spot": 11.0, "min_extra": 30},
	"handebol": {"n": 2, "nome": "TEMPO", "extra": 20.0, "pen": true, "spot": 7.0, "min_extra": 10},
	"hoquei": {"n": 4, "nome": "QUARTO", "extra": 0.0, "pen": true, "spot": 6.4},
	"polo": {"n": 4, "nome": "QUARTO", "extra": 0.0, "pen": true, "spot": 5.0},
	"lacrosse": {"n": 4, "nome": "QUARTO", "ouro": true},
	"basquete": {"n": 4, "nome": "QUARTO", "extra": 22.0, "min_extra": 5},
	"rugby": {"n": 2, "nome": "TEMPO", "ouro": true},
}

## Distância da bola (m) em que cada um volta à guarda. Mais longe que isso, o atleta fica à vontade (Vida).
const PERTO := {"futebol": 19.0, "handebol": 8.0, "basquete": 9.0, "3x3": 8.5, "rugby": 13.0, "flag": 12.0, "futsal": 8.5, "areia": 9.5}
var vida: Vida
static var novato := false          # testes: o robô joga como quem começa (corre para o gol e passa quando aperta)
var tat := Tatica.new(self)
var _pico := 0.0
const Five := preload("res://scripts/sports/five_a_side.gd")
var pitch := "campo"
var ginga: Ginga                    # só no salão e na areia
var beach_sand: Sand
var referee: Dictionary = {}
var kind := "futebol"
var _burst_tap := -1.0
var _cut_again := -1.0
var _next_clash := -1.0
var _returner: Mover
var _supply := Vector3.ZERO
const Scars := preload("res://scripts/venue/turf_scars.gd")
var turf_scars: Scars
var turf_drag := 0.42
var turf_bounce := 1.0
var first_order := {}
var high_arc := false
var staff: Array = []
var C: Dictionary = {}
var F: Array = []                   # formação de ataque
var D: Array = []                   # formação de defesa (vazia: a mesma, recuada)
var has_gk := true
var HL := 42.0
var HW := 27.0
var M: Array = [[], []]
var all: Array = []
var ball: MeshInstance3D
var st := "parada"                 # jogo, parada, gol, fim
var st_t := 0.0
var bp := Vector3.ZERO
var bv := Vector3.ZERO
var bspin := Vector3.ZERO          # efeito: eixo do giro, tamanho = força da curva
var own: Mover = null
var own_t := 0.0
var corte := Corte.new()           # planos fechados nas paradas
var _cam_f: Variant = null           # ponto que a câmera acompanha, já suavizado
var _cam_t := 0.0
var repoe := Reposicao.new(self)   # a bola parada com todas as etapas: buscar, levar, pôr no chão
var comemora := Comemora.new()     # festa do gol no futebol, no hóquei e no lacrosse
var vantagem := {}                 # futebol: falta em que o juiz mandou seguir
var cartao: Array = []             # infrações durante vantagens, em ordem
var booking := {}
var official: Athlete
var card_prop: MeshInstance3D
var last: Mover = null             # último a tocar
var control_side := -1            # último a dominar, mesmo após desvios
var lock := 0.0                    # quem chutou não domina de novo antes disso
var rcv: Mover = null
var ctl: Mover = null
var shot := {}
var shots := 0
var path: Array = []               # futuro da bola solta
var path_t := 0.0
var chase: Array = [null, null]
var chase_p: Array = [Vector3.ZERO, Vector3.ZERO]
var chase_time := [INF, INF]
var receive_at := Vector3.ZERO
var tm := 0.0
var T_all := 110.0
var golden := false
var imp := {}                      # quem estava adiantado quando a bola saiu (Impedimento)
var imp_falta := {}                # impedimento a marcar no próximo passo
var imp_rev := {}                  # lance ajustado que o vídeo confere se sair gol
var juizes: Arbitragem
var _rompe_t := 0.0
var _volta := 0.0                  # quanto a alavanca direita já girou (rad)
var _volta_v := Vector2.ZERO
var intermission: Intervalo
var per := 0                       # tempo ou quarto em disputa
var first_ko := 0                  # quem deu a saída
var extra := 0                     # prorrogações jogadas
var T_reg := 110.0                 # duração do tempo normal
var pen := {}                      # disputa de pênaltis: {s, n: [chutes, chutes], g: [gols, gols], t, fase, mira}
var pairs := {}                    # marcação: defensor -> atacante
var pairs_t := 0.0
var gold_txt := "GOL DE OURO"
var missed := false                # a bola solta vem de um arremesso errado
var charge := -1.0
var _passe := {}                   # passe sendo carregado: {k, t, m}
var passe_forca := -1.0            # força do passe que vai sair (0 a 1); -1 quando não foi medida
var _enfia := false                # o passe que vai sair é em profundidade
var _pic := false                  # o passe que vai sair é picado (basquete)
var _finta_suja := false           # o botão da finta foi usado junto com outro: soltar não dribla
var charge_rate := 1.5
var stand_shot := false            # para de andar enquanto prepara o chute
var zone := Vector2(0.15, 0.8)     # faixa boa da barra de força
var hint_on := "{dir} corre  ·  {a} passe  {x} segure e solte: chute  {y} por cima  {b} drible  {r} arranca"
var hint_off := "{dir} corre  ·  {a} rouba  {b} troca de jogador  {r} arranca"
var stam := 1.0
var dead_t := 0.0
var drib := 0.42                   # quanto os robôs driblam quando apertados
var trocas: Trocas                 # elenco, fôlego e substituições
var pend := {}                     # chute ou passe saindo: {t, f, m}
var kick := {}                     # reposição: {s, pos, m, tipo}
var safe := 0.0
var fixo := 0.0                    # cobrança parada: quem cobra não sai do lugar
var ref_t := 0.0
var sprint_l := true              # {l} também arranca (o basquete usa {l} para chamar jogadas)
var poss := [0.0, 0.0]             # há quanto tempo cada time ataca sem perder a bola
var line := [0.0, 0.0]             # última linha de defesa de cada time (0..1)
var water: AguaPiscina
var sticks: Array = []
var stats := {"chutes": [0, 0], "defesas": [0, 0], "posse": [0.01, 0.01]}
var scorer := ""


# ------------------------------------------------------------------ elenco e cenário

## Regras e formações do esporte. Cada subclasse devolve as suas.
func _regulation() -> Dictionary:
	var base: Dictionary = Five.RULES[pitch] if pitch in Five.RULES else REG.get(kind, {})
	if kind == "hoquei" and int(Regulamento.r("hoquei", "tempos", 4)) == 2:
		base = base.duplicate()
		base["n"] = 2
		base["nome"] = "TEMPO"
	return base


func _box(p: Vector3, z: float) -> bool:
	var depth := absf(p.z-z)
	if pitch == "areia":
		return depth <= 9.0
	if pitch == "futsal":
		return Vector2(maxf(0.0,absf(p.x)-1.5),depth).length() <= 6.0
	return absf(p.x)<=20.16 and depth<=16.5


func _extra() -> Array:
	if kind != "futebol":
		return []
	var sd := int(rng.seed % 97)
	# a camisa do trio não pode se confundir com os dois times nem com os goleiros
	var em_campo: Array = []
	for q: Dictionary in [P(), foe_p()]:
		var c := Kits.cores(q)[0]
		em_campo.append_array([c, Kits._keeper_color(c)])
	var cor := KitJuiz.camisa(em_campo)
	var trio := []
	# os dois assistentes entram antes: quem procura o árbitro usa o último da lista
	for salto: int in ([17, 34, 51] if pitch == "campo" else [51]):
		var juiz := PropsLutas.ref_person(sd + salto, "futebol")
		juiz["juiz_cor"] = cor
		trio.append([juiz, "arbitro"])
	return trio


func _rules() -> void:
	C = CFG[kind]
	F = FORM[kind]
	D = DEF.get(kind, [])
	pitch = str(ev.get("p",{}).get("modalidade","campo"))
	if pitch in Five.RULES:
		C = Five.configure(C,pitch=="areia")
		F = Five.FORM


## A visita é montada na convocação, no aquecimento e de novo nas trocas.
## O primeiro passe já pode ter deixado na ficha a cor que devemos evitar.
## Compare sempre as duas camisas originais antes de aplicar o contraste.
func swap_kit(p: Dictionary) -> bool:
	if p.get("spec", {}).has("evita"):
		p = p.duplicate()
		p.spec = p.spec.duplicate()
		p.spec.erase("evita")
	return super.swap_kit(p)


func _side(p: Dictionary, fora: bool) -> Array:
	kind = str(ev["p"]["tipo"])
	_rules()
	var f := fora and swap_kit(p)
	var time := Escalacao.time(ev, p, int(C["n"]), int(C["craque"]), str(C["corpo"]))
	var out: Array = []
	for i in int(C["n"]):
		if kind == "futebol":
			var player: Dictionary = time[i]
			player.spec["modalidade"] = pitch
			player.spec["goleiro"] = i == 0
		out.append([time[i], "goleiro" if i == 0 and has_gk and kind != "polo" and pitch != "areia" else C["kit"], f])
	if kind in ["futebol","basquete","hoquei","lacrosse","handebol"]:
		# A comissão viaja com a equipe, inclusive ao trocar o rival na final.
		var seed_staff := RandomNumberGenerator.new()
		seed_staff.seed = hash(str(p["pais"]) + str(ev["id"]) + "staff")
		var coach := Person.create(p["pais"], "f" if seed_staff.randf() < 0.46 else "m", "tecnico", seed_staff)
		coach["num"] = 0
		coach["eu"] = false
		out.append([coach, "tecnico", false])
	return out


func _setup() -> void:
	HL = C["HL"]
	HW = C["HW"]
	T_all = float(ev["p"].get("tempo", 110)) * float([0.7, 1.0, 1.8][clampi(Save.opt("dur"), 0, 2)])
	if int(Save.opt("dur")) == 3:
		T_all = float(C["min"])*60.0
	T_reg = T_all
	hype_base = 0.32
	if kind == "futebol":
		hint_off = "{a} desarme  {x} carrinho  {b} troca  {l} goleiro  {y} cerca  {r} arranca"
		hint_on = "{a} passe  {l} em profundidade  {x} chute  {y} alto  {b} drible  {r} arranca"
	intro_len = 5.0
	_split()
	_venue()
	ball = Gear.oval(kind == "flag") if C["modo"] == "braco" else Gear.ball(str(C["bola"]), 1.0 if kind != "hoquei" else 1.25)
	if pitch in Five.RULES:
		ginga = Ginga.new(self)
		drib = 0.62
		hint_on = "{a} passe  {x} chute  {b} drible  {m}+{b} elástico  {r}{r} caneta"
		ball.scale *= float(C.R)/0.11
	add_child(ball)
	repoe.cones()
	_movers()
	# O sorteio vem antes da apresentação. Na saída ninguém troca de lugar com o outro time.
	first_ko = rng.randi() % 2
	_kickoff(first_ko)
	for m: Mover in all:
		_step_one(m, 0.02)
	_place_ball(0.02)


func _venue() -> void:
	if pitch in Five.RULES:
		turf_drag = 0.92 if pitch == "areia" else 0.24
		turf_bounce = 0.61 if pitch == "areia" else 1.22
		beach_sand = Five.arena(self,HW,HL,pitch=="areia")
		for end: float in [-1.0,1.0]:
			_goal(end)
		return
	if kind == "futebol":
		var grass := Grass.pitch(rng.seed)
		var surface := FieldWeather.surface(grass, rain)
		turf_drag = surface.x
		turf_bounce = surface.y
	match kind:
		"futebol", "hoquei", "lacrosse":
			var hora: String = str(ev["p"].get("hora", "dia")) if int(Save.opt("hora")) == 0 else ["", "sorteio", "dia", "tarde", "noite"][int(Save.opt("hora"))]
			Stage.sky(self, hora if hora != "sorteio" else CampoFutebol.hora(rng.seed), 35.0)
			Stage.ground(self, "mato", Vector2(700, 700), Vector3(0, -0.06, 0))
			if kind == "hoquei":
				Stage.ground(self, "quadra_azul", Vector2(HW * 2 + 14, HL * 2 + 14), Vector3(0, -0.01, 0), Lugares.tons(ev, "f", Color("#2f7f4a"), Color("#2a7343")))
				Stage.ground(self, "quadra_azul", Vector2(HW * 2 + 4, HL * 2 + 4), Vector3.ZERO, Lugares.tons(ev, "d", Color("#2560a8"), Color("#21579a")))
			else:
				# gramado gasto onde mais se pisa: as duas pequenas áreas e o círculo central
				var relva := Stage.ground(self, "grama", Vector2(HW * 2 + 16, HL * 2 + 16), Vector3.ZERO, {"gasto": [Vector4(0, -HL + 1.7, 4.4, 2.5), Vector4(0, HL - 1.7, 4.4, 2.5), Vector4(0, 0, 1.7, 1.7), Vector4(0, -HL + 11.0, 1.3, 1.3), Vector4(0, HL - 11.0, 1.3, 1.3)]})
				if kind == "futebol":
					CampoFutebol.gramado(relva, rng.seed)
					CampoFutebol.linhas(self, HW, HL)
					if draw_anim and Gfx.at(Gfx.MEDIA):
						turf_scars = Scars.new()
						add_child(turf_scars)
			var rows := Lugares.fileiras(ev, 20 if kind == "futebol" else 14)
			var sx := HW + 9.0
			var sz := HL + 10.0
			Stage.stand(self, Vector3(sx, 0, -sz), Vector3(-sx, 0, -sz), rows, {"seed": 4})
			Stage.stand(self, Vector3(-sx, 0, -sz), Vector3(-sx, 0, sz), rows, {"seed": 5})
			Stage.stand(self, Vector3(sx, 0, sz), Vector3(sx, 0, -sz), rows, {"seed": 6})
			for q: Array in [[Vector3(-sx, 0, -sz + 0.1), Vector3(sx, 0, -sz + 0.1)], [Vector3(-sx + 0.1, 0, sz), Vector3(-sx + 0.1, 0, -sz)], [Vector3(sx - 0.1, 0, -sz), Vector3(sx - 0.1, 0, sz)]]:
				var linha := rng.randi() % 4
				if kind != "futebol":
					Stage.boards(self, q[0], q[1], 1.0, linha)
			if kind == "futebol":
				CampoFutebol.placas(self, HW, HL, 0)
			Stage.hills(self)
			Stage.skyline(self, Vector3(-120, 0, -330), 420)
			ArchOut.field_lights(self, sx, sz, 46.0, rows)
			preload("res://scripts/venue/perimeter.gd").field(self,sx,sz,rows)
			mascotes_em(Vector3(HW + 3.4, 0, -HL * 0.42), Vector3(0, 0, -HL * 0.3), 1.4)
			if draw_anim:
				for side in 2:
					var xf := Props.xf(Vector3(-HW-4.4,0,(-1.0 if side == 0 else 1.0)*9.0),90)
					PropsQuadra.team_bench(self,xf,6.4,Color("#17314d"),551+side,false)
				Props.officials(self,Props.xf(Vector3(-HW-4.5,0,0),90),3.7,{"mon":2})
				Props.camera_crew(self, Props.facing(Vector3(-HW-3.6,0,-HL*0.65), Vector3.ZERO),1.7)
		"handebol":
			var ar_livre := Lugares.monta(self, HW + 3.5, HL + 4.0, 15, {"seat": Color("#2f6fd0"), "seat2": Color("#ff5a4e")})
			var brilho := {"brilho": 0.2 if ar_livre else 0.7}
			QuadraBasquete._piso(Stage.ground(self, "lona", Vector2(HW * 2 + 7, HL * 2 + 8), Vector3.ZERO, Lugares.tons(ev, "f", Color("#1d4a94"), Color("#1a4488")).merged(brilho)))
			QuadraBasquete._piso(Stage.ground(self, "lona", Vector2(HW * 2, HL * 2), Vector3(0, 0.004, 0), Lugares.tons(ev, "d", Color("#4d9ac8"), Color("#4892bf")).merged(brilho)))
			QuadraBasquete.letreiro(self, HW, HL, 1.75, 1.0)
			if not ar_livre:
				QuadraBasquete.luz_depois(self)
			mascotes_em(Vector3(HW + 1.9, 0, -HL - 1.9), Vector3(0, 0, -4))
			for s: float in [-1.0, 1.0]:
				Stage.patch(self, "lona", _half_disc(s, 6.0), 0.008, Lugares.tons(ev, "p", Color("#d8893a"), Color("#cf8236")).merged(brilho))
		"polo":
			water = Venues.pool(self, HW * 2 + 6.0, HL * 2 + 5.0, 2.4, {"rows": 13, "agua": {"causticas": 0.6, "mexida": 0.45}})
			water.sozinha = false
	_marks()
	for s: float in [-1.0, 1.0]:
		_goal(s)
		if kind == "futebol" or kind == "hoquei":
			for sx: float in [-1.0, 1.0]:
				PropsJogo.corner_flag(self, Vector3(sx * HW, 0, s * HL), Color("#ffd23d") if kind == "futebol" else Color("#ff5a4e"), 1.5 if kind == "futebol" else 1.2, 0.0 if sx > 0 else PI)


## Torres de refletores nos cantos.
func _lights(x: float, z: float) -> void:
	var b := Build.new()
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-0.6, 0.35]:
			var p := Vector3(x * sx, 0, z * sz)
			b.color(Color("#c8ccd6"), 0.5)
			b.cyl(p, p + Vector3.UP * 25.0, 0.35, 8)
			b.color(Color("#2a3048"), 0.6)
			var bs := Basis(Vector3.UP, -sx * PI / 2)
			b.box(p + Vector3.UP * 26.0, Vector3(5.0, 3.0, 0.4), bs)
			b.color(Color(1, 0.98, 0.93), 0.3)
			b.glow = 1.2
			for i in 4:
				for j in 2:
					b.box(p + Vector3.UP * (25.3 + j * 1.4) + bs * Vector3(-1.8 + i * 1.2, 0, 0.22), Vector3(0.95, 0.95, 0.08), bs)
			b.glow = 0.0
	add_child(b.node(null, false))


func _half_disc(s: float, r: float) -> PackedVector2Array:
	var gw := float(C["gw"])
	var o := PackedVector2Array()
	for i in 13:
		var a := PI / 2 * i / 12.0
		o.append(Vector2(-gw - cos(a) * r, s * (HL - sin(a) * r)))
	for i in 13:
		var a := PI / 2 * (12 - i) / 12.0
		o.append(Vector2(gw + cos(a) * r, s * (HL - sin(a) * r)))
	if s < 0:
		o.reverse()
	return o


func _marks() -> void:
	if kind == "polo":
		var b := Build.new()
		for s: float in [-1.0, 1.0]:
			var z := -HL
			while z < HL - 0.1:
				var d := absf(z + 0.25)
				b.color(Color("#e8362c") if d > HL - 2.0 else (Color("#ffd23d") if d > HL - 6.0 else Color("#f4f6ff")), 0.4)
				b.tube([Vector3(HW * s, Y_POOL, z), Vector3(HW * s, Y_POOL, z + 0.4)], 0.06, 6)
				z += 0.5
		add_child(b.node())
		return
	var it: Array = [["r", -HW, -HL, HW, HL], ["l", -HW, 0.0, HW, 0.0]]
	var gw := float(C["gw"])
	match kind:
		"futebol":
			it.append(["c", 0.0, 0.0, 9.15, 0.0, 360.0])
			for s: float in [-1.0, 1.0]:
				it.append(["r", -20.16, s * HL, 20.16, s * (HL - 16.5)])
				it.append(["r", -9.16, s * HL, 9.16, s * (HL - 5.5)])
				it.append(["c", 0.0, s * (HL - 11.0), 9.15, 37.0 - (0.0 if s < 0 else 180.0), 143.0 - (0.0 if s < 0 else 180.0)])
				it.append(["c", 0.0, s * (HL - 11.0), 0.11, 0.0, 360.0])
				for sx: float in [-1.0, 1.0]:
					# quarto de círculo do escanteio
					var q0 := (180.0 if sx > 0.0 else 270.0) if s > 0.0 else (90.0 if sx > 0.0 else 0.0)
					it.append(["c", sx * HW, s * HL, 1.0, q0, q0 + 90.0])
		"hoquei":
			for z: float in [-HL + 22.9, HL - 22.9]:
				it.append(["l", -HW, z, HW, z])
			for s: float in [-1.0, 1.0]:
				var a := 0.0 if s < 0 else 180.0
				it.append(["c", -gw, s * HL, 14.63, 90.0 + a, 180.0 + a] if s < 0 else ["c", gw, s * HL, 14.63, 270.0, 360.0])
				it.append(["c", gw, s * HL, 14.63, 0.0 + a, 90.0 + a] if s < 0 else ["c", -gw, s * HL, 14.63, 180.0, 270.0])
				it.append(["l", -gw, s * (HL - 14.63), gw, s * (HL - 14.63)])
				it.append(["c", 0.0, s * (HL - 6.4), 0.08, 0.0, 360.0])
		"handebol":
			for s: float in [-1.0, 1.0]:
				for r: float in [6.0, 9.0]:
					var q := _half_disc(s, r)
					var i := 0
					while i < q.size() - 1:
						if r < 7.0 or i % 2 == 0:
							it.append(["l", q[i].x, q[i].y, q[i + 1].x, q[i + 1].y])
						i += 1
				it.append(["l", -0.5, s * (HL - 7.0), 0.5, s * (HL - 7.0)])
		"lacrosse":
			for s: float in [-1.0, 1.0]:
				it.append(["c", 0.0, s * HL, 3.0, 0.0, 360.0])
			it.append(["c", 0.0, 0.0, 5.0, 0.0, 360.0])
	var width := 0.12 if kind == "futebol" else (0.05 if kind == "handebol" else 0.10)
	var paint := Stage.lines(self, it, width, Color.WHITE, 0.014)
	if kind == "futebol" and draw_anim:
		(paint.material_override as ShaderMaterial).set_shader_parameter("field_overlay", true)


func _goal(s: float) -> void:
	var gw := float(C["gw"])
	var gh := float(C["gh"])
	var gd := float(C["gd"])
	var y := Y_POOL if kind == "polo" else 0.0
	var z := s * HL
	var b := Build.new()
	var r := 0.06 if kind == "futebol" else 0.04
	var cs := [Color("#f6f7fa"), Color("#f6f7fa")]
	if kind == "handebol" or pitch == "futsal":
		cs = [Color("#d8202c"), Color("#f6f7fa")]
	elif kind == "lacrosse" or pitch == "areia":
		cs = [Color("#ff7a2a"), Color("#ff7a2a")]
	var post := [Vector3(-gw, y, z), Vector3(-gw, y + gh, z), Vector3(gw, y + gh, z), Vector3(gw, y, z)]
	for i in 3:
		var L := (post[i] as Vector3).distance_to(post[i + 1])
		var n := maxi(1, int(L / 0.25)) if kind == "handebol" or pitch == "futsal" else 1
		for k in n:
			b.color(cs[k % 2], 0.35)
			b.cyl((post[i] as Vector3).lerp(post[i + 1], k / float(n)), (post[i] as Vector3).lerp(post[i + 1], (k + 1.0) / n), r, 10)
	b.color(Color("#c8ccd4"), 0.5)
	var bk := s * gd
	var apex := kind == "lacrosse"
	var pf := _rede_perfil()
	var caixa := kind == "futebol" and pitch == "campo"
	for sx: float in [-1.0, 1.0]:
		var x := gw * sx
		var e := Vector3(x if not apex else 0.0, y + 0.03, z + bk)
		b.cyl(Vector3(x, y + 0.03, z), e, 0.025, 6)
		if caixa:
			continue                # a rede em caixa é esticada pelos mastros de trás, sem ferro por dentro
		b.cyl(Vector3(x, y + gh, z), e if apex else Vector3(x, y + gh * 0.92, z + bk * 0.45), 0.02, 6)
		if not apex:
			b.cyl(Vector3(x, y + gh * 0.92, z + bk * 0.45), e, 0.02, 6)
	if not apex:
		b.cyl(Vector3(-gw, y + 0.03, z + bk), Vector3(gw, y + 0.03, z + bk), 0.025, 6)
	if kind == "hoquei":
		b.color(Color("#f0f2f6"), 0.6)
		b.box(Vector3(0, 0.23, z + bk), Vector3(gw * 2, 0.46, 0.05))
		for sx: float in [-1.0, 1.0]:
			b.box(Vector3(gw * sx, 0.23, z + bk * 0.5), Vector3(0.05, 0.46, gd))
	add_child(b.node())
	PropsJogo.goal_trim(self, kind, gw, gh, bk, y, z, pf)
	# rede solta: teto, fundo e lados costurados, presa na trave, no chão e nos cantos dos mastros
	var step := 0.24 if kind == "futebol" else (0.21 if kind == "handebol" else 0.18)
	var o := {"cell": 0.12 if kind != "futebol" else 0.115, "folga": 1.0}
	if kind == "polo":
		o["cell"] = 0.09
	elif kind in ["hoquei", "lacrosse"]:
		o["cell"] = 0.045
	var A := Vector3(-gw, y + gh, z)
	var B := Vector3(gw, y + gh, z)
	var a0 := Vector3(-gw, y, z)
	var b0 := Vector3(gw, y, z)
	var rede := GoalNet.new()
	add_child(rede)
	var ny := maxi(5, ceili(gh / step) + 1)
	if apex:
		# as duas quedas e o fundo se encontram na estaca de trás
		var q := Vector3(0, y + 0.03, z + bk)
		var nx := maxi(6, ceili(gw * 2.0 / step) + 1)
		var tip := Vector3(0.05, 0, 0)
		rede.build([[A, B, q + tip, q - tip, "cb", nx, ny + 2], [A, A.lerp(q, 0.02), q - tip, a0, "eb", 7, ny], [B.lerp(q, 0.02), B, b0, q + tip, "db", 7, ny]], o)
		return
	var A2 := Vector3(-gw, y + gh * pf.y, z + bk * pf.x)
	var B2 := Vector3(gw, y + gh * pf.y, z + bk * pf.x)
	var D2 := Vector3(-gw, y + 0.03, z + bk)
	var C2 := Vector3(gw, y + 0.03, z + bk)
	var nx := maxi(8, ceili(gw * 2.0 / step) + 1)
	var nz := maxi(4, ceili(A.distance_to(A2) / step) + 1)
	rede.build([[A2, B2, C2, D2, "bk", nx, ny], [A, B, B2, A2, "c", nx, nz],
		[A2, A, a0, D2, "db", nz, ny], [B, B2, C2, b0, "eb", nz, ny]], o)


## Onde o teto da rede acaba: fração da profundidade e da altura do gol. O desenho e a colisão usam a mesma conta.
func _rede_perfil() -> Vector2:
	return CampoFutebol.REDE if kind == "futebol" and pitch == "campo" else Vector2(0.45, 0.92)


func _staff_pos(s: int) -> Vector3:
	var sign_side := -1.0 if s == 0 else 1.0
	if kind == "basquete":
		return Vector3(-HW-1.06,0,sign_side*6.3)
	if kind == "handebol":
		return Vector3(-HW-1.10,0,sign_side*5.8)
	return Vector3(-HW-1.94,0,sign_side*9.0)


func elenco_do_jogo(lado: int) -> Array:
	return trocas.lista(lado)


func pede_troca(a: int, b: int) -> String:
	return trocas.pede(a, b)


func muda_forma(f: String) -> void:
	trocas.forma(0, f)


func subs_livres() -> int:
	return trocas.livres(0)


func folego_de(p: Dictionary) -> float:
	return trocas.folego(p)


func _coaching(dt: float) -> void:
	if not referee.is_empty():
		var line := Vector3(HW+0.92,0,clampf(bp.z*0.81,-HL+1.4,HL-1.4))
		if st == "parada" and st_t <= dt and kick.get("tipo") != "saida" and booking.is_empty():
			PropsLutas.ref_sign(referee,"lado_d" if kick.s == 0 else "lado_e",1.5)
		PropsLutas.ref_step(official,referee,dt,line,bp,5.8)
	for group: Dictionary in staff:
		var coach: Athlete = group["a"]
		var s: int = group["s"]
		var target := _staff_pos(s)
		var state: Dictionary = group["body"]
		var advance := clampf((bp.z-target.z) * 0.075, -1.55, 1.55)
		target.z += advance
		group["timer"] -= dt
		if pts[s] > group["score"]:
			coach.emote_seq([["punho",0.86],["aplauso",1.7]],false)
			group["timer"] = 3.0
		elif pts[1-s] > group["against"]:
			PropsLutas.ref_sign(state,"frente",0.98)
			group["timer"] = 1.3
		elif group["timer"] < 0.0:
			group["timer"] = 3.4 + s * 0.7 + absf(advance)
			var attacking: bool = own != null and own.data["s"] == s
			var hand := "e" if (bp.z > target.z) == attacking else "d"
			PropsLutas.ref_sign(state,("lado_" if attacking else "baixo_")+hand,1.65)
		group["score"] = pts[s]
		group["against"] = pts[1-s]
		PropsLutas.ref_step(coach,state,dt,target,bp,1.25)


func _movers() -> void:
	trocas = Trocas.new(self)
	staff.clear()
	referee.clear()
	juizes = null
	official = null
	if kind=="futebol" and ath.size() > home.size()+away.size():
		official = ath[-1]
		if pitch == "campo" and ath.size() >= home.size()+away.size()+3:
			juizes = Arbitragem.new(self, ath.slice(-3))
		else:
			referee = PropsLutas.ref_new(ath[-1],Vector3(HW+0.9,0,0))
	all.clear()
	for n: Node3D in sticks:
		n.queue_free()
	sticks.clear()
	for s in 2:
		M[s] = []
		var l: Array = home if s == 0 else away
		if l.size() > F.size():
			var coach: Athlete = l[-1]
			coach.rotation.y = PI*0.5
			staff.append({"s":s,"a":coach,"body":PropsLutas.ref_new(coach,_staff_pos(s)),"timer":0.9+s*0.85,"score":0,"against":0})
		var forma := str((P() if s == 0 else foe_p()).get("escala", {}).get("f", ""))
		var base: Array = Escalacao.desenho(ev, forma) if forma != "" else F
		for i in mini(l.size(),F.size()):
			var m := Mover.new(l[i], W(s, base[i]), PI if s == 0 else 0.0)
			m.data = {"s": s, "i": i, "gk": i == 0 and has_gk, "base": base[i], "dec": rng.randf(), "cool": 0.0, "stun": 0.0, "burst": 0.0, "scr": 0.0, "ph": rng.randf() * TAU, "run": 0.0, "blk": 0.0, "roll": -1, "sw": -1.0, "nado": rng.randf()}
			m.stance = "goleiro" if i == 0 and has_gk else "base"
			if i == 0 and has_gk and C["modo"] == "pe":
				Gear.keeper_gloves(l[i])
			Protecao.veste(l[i], kind, i == 0 and has_gk, str(P().get("sexo", "m")) == "f")
			# arrancada de gente: um velocista faz uns 9 m/s² no primeiro passo e já caiu à metade aos 5 m/s (Mover._push)
			m.acc = 10.0 if pitch=="areia" else (15.2 if pitch=="futsal" else (13.0 if kind != "polo" else 2.6))
			if tat.serve() and kind != "polo":
				m.acc = 8.0 if pitch == "areia" else (10.8 if pitch == "futsal" or C["modo"] == "mao" else 9.6)
			if kind != "polo":
				m.inert = true
				m.grip_v = 13.0 if C["modo"] == "mao" else 11.0
				if tat.serve():
					m.grip_v *= 0.84
				m.pace = rng.randf_range(0.95, 1.05)
			m.a.grip = [0.35, 0.35] if C["modo"] == "pe" else [0.6, 0.6]
			M[s].append(m)
			all.append(m)
			if C["modo"] in ["taco", "rede"]:
				var n := _stick_node(s, i == 0 and has_gk)
				add_child(n)
				sticks.append(n)
				m.data["stick"] = n
				m.a.grip = [1.0, 1.0]


func _swapped() -> void:
	_movers()


## Taco de hóquei ou bastão de lacrosse: ponta de cima na origem, desce em -Y.
func _stick_node(s: int, gk: bool) -> Node3D:
	var b := Build.new()
	var c := Person.col((P() if s == 0 else foe_p())["pais"], 0)
	if kind == "hoquei":
		# empunhadura com fita em espiral, haste que afina e alarga até o gancho chato
		b.color(Color("#1c1e26"), 0.85)
		b.cyl(Vector3(0, 0.02, 0), Vector3(0, -0.36, 0), 0.0165, 10)
		b.color(Color("#2c2f3a"), 0.8)
		for k in 12:
			b.ring(Vector3(0, -0.01 - k * 0.029, 0), 0.0168, 0.0022, Vector3(0.12, 1, 0), 10, 4)
		b.color(Color("#f2f2ee"), 0.6)
		b.ball(Vector3(0, 0.025, 0), 0.019, 8, Vector3(1, 0.5, 1))
		b.at(Transform3D(Basis.from_scale(Vector3(0.52, 1.0, 1.0)), Vector3.ZERO))
		b.color(c, 0.32)
		b.tube([Vector3(0, -0.36, 0), Vector3(0, -0.60, 0), Vector3(0, -0.80, 0.0), Vector3(0, -0.90, 0.006), Vector3(0, -0.945, 0.03), Vector3(0, -0.955, 0.07), Vector3(0, -0.935, 0.108), Vector3(0, -0.895, 0.124), Vector3(0, -0.865, 0.122)],
			[0.017, 0.020, 0.024, 0.026, 0.027, 0.027, 0.026, 0.024, 0.016], 10)
		b.color(Color("#f2f2ee"), 0.4)
		b.tube([Vector3(0, -0.48, 0), Vector3(0, -0.52, 0)], 0.0215, 10)
		b.tube([Vector3(0, -0.70, 0), Vector3(0, -0.715, 0)], 0.0235, 10)
		b.color(c.darkened(0.45), 0.4)
		b.tube([Vector3(0, -0.54, 0), Vector3(0, -0.69, 0)], 0.0222, 10)
		b.at(Transform3D.IDENTITY)
	else:
		b.color(Color("#b8bcc8"), 0.3)
		b.cyl(Vector3.ZERO, Vector3(0, -0.78, 0), 0.013, 8)
		b.color(c, 0.4)
		var w := 0.13 if gk else 0.085
		b.tube([Vector3(0, -0.78, 0), Vector3(w * 0.6, -0.86, 0), Vector3(w, -1.00, 0), Vector3(w * 0.8, -1.07, 0), Vector3(0, -1.085, 0), Vector3(-w * 0.8, -1.07, 0), Vector3(-w, -1.00, 0), Vector3(-w * 0.6, -0.86, 0), Vector3(0, -0.78, 0)], 0.010, 6)
		# bolsa de malha: cordas cruzadas que afundam para trás, e a fita da empunhadura
		b.color(Color("#f4f4f6"), 0.8)
		for k in 7:
			var y := -0.84 - k * 0.034
			var hw := w * (0.55 + 0.42 * sin(PI * clampf((k + 0.5) / 7.0, 0.0, 1.0)))
			b.tube([Vector3(-hw, y, 0), Vector3(-hw * 0.5, y, -0.03), Vector3(0, y, -0.045), Vector3(hw * 0.5, y, -0.03), Vector3(hw, y, 0)], 0.0028, 4)
		for k in 5:
			var x := (k - 2) * w * 0.36
			b.tube([Vector3(x * 0.6, -0.80, -0.005), Vector3(x, -0.90, -0.035 * (1.0 - absf(x) / w)), Vector3(x, -1.00, -0.045 * (1.0 - absf(x) / w)), Vector3(x * 0.7, -1.07, -0.01)], 0.0028, 4)
		b.color(Color("#1c1e26"), 0.85)
		b.cyl(Vector3(0, 0.0, 0), Vector3(0, -0.26, 0), 0.0145, 8)
		b.ball(Vector3(0, 0.005, 0), 0.018, 8, Vector3(1, 0.5, 1))
	return b.node()


## Posição de campo (x de -1 a 1, y do nosso gol ao deles) no mundo.
func W(s: int, q: Vector2) -> Vector3:
	return Vector3(q.x * HW, 0, HL - q.y * 2.0 * HL) if s == 0 else Vector3(-q.x * HW, 0, -HL + q.y * 2.0 * HL)


## Quanto o ponto está avançado para o time s (0 no próprio gol, 1 no gol adversário).
func prog(s: int, p: Vector3) -> float:
	return clampf((HL - p.z) / (2.0 * HL) if s == 0 else (p.z + HL) / (2.0 * HL), 0.0, 1.0)


func dz(s: int) -> float:
	return -1.0 if s == 0 else 1.0


func goal_of(s: int) -> Vector3:
	return Vector3(0, 0, dz(s) * HL)


# ------------------------------------------------------------------ partida

func _match() -> void:
	booking.clear()
	cartao.clear()
	vantagem.clear()
	after(2.4, func() -> void:
		if live and tat.serve() and tat.plans.is_empty() and st != "fim":
			hud.pop("%s · %s" % [name_of(foe_p()).to_upper(), Tatica.ESTILOS[tat.estilo[1]]["n"]], Hud.WHITE, Vector2(hud.W * 0.5, hud.H * 0.20), 2.4))
	tm = 0.0
	golden = false
	per = 0
	extra = 0
	T_all = T_reg
	pen = {}
	stats = {"chutes": [0, 0], "defesas": [0, 0], "posse": [0.01, 0.01]}
	stam = 1.0
	tat.start_match()
	if draw_anim and kind == "futebol" and pitch == "campo":
		Stage.football_stands(self)
		if turf_scars != null:
			turf_scars.reset()
	if not log_txt.is_empty():
		first_ko = rng.randi() % 2
	_kickoff(first_ko)
	Sfx.play("apito")


func _kickoff(s: int) -> void:
	if kind == "futebol":
		Vantagem.parou(self, s, Vector3.ZERO, "saida")
		_show_booking()
		control_side = -1
		Restart.reset(self)
	st = "parada"
	st_t = 0.0
	tat.zera()
	own = null
	rcv = null
	shot = {}
	pend = {}
	bv = Vector3.ZERO
	bp = Vector3(0, float(C["R"]), 0)
	for m: Mover in all:
		var q: Vector2 = m.data["base"]
		var pos := W(m.data["s"], Vector2(q.x, minf(q.y * 0.58, 0.45)))
		m.p = pos
		m.v = Vector3.ZERO
		m.go(pos)
		m.release()
		m.y = 0.0
		m.yaw = PI if m.data["s"] == 0 else 0.0
		m.data["stun"] = 0.0 if not m.data.has("fora") else 1e6
		if m.data.has("fora"):
			_send_off(m)
	fixo = 0.0
	var tk: Mover = _star(s)
	tk.p = Vector3(0.3, 0, -dz(s) * 0.7)
	tk.go(tk.p)
	kick = {"s": s, "pos": Vector3.ZERO, "m": tk, "tipo": "saida"}
	repoe.limpa()
	if kind == "futebol":
		Restart.center(self)
	ctl = tk if s == 0 else _nearest(0, bp)


## Depois do gol a transmissão corta para o meio do campo e o time ainda está chegando ao lugar, no trote.
func _volta_ao_lugar() -> void:
	if kick.is_empty() or str(kick["tipo"]) != "saida":
		return
	var calma := Reposicao.vale()
	for m: Mover in all:
		if m.data.has("fora") or m == kick["m"] or m.data["gk"]:
			continue
		var L := HL * (0.10 if not calma else 0.17)
		var de := Vector3(rng.randf_range(-0.45, 0.45) * L, 0, -dz(int(m.data["s"])) * rng.randf_range(0.35, 1.0) * L)
		m.p = m.goal + de
		m.p.x = clampf(m.p.x, -HW + 0.5, HW - 0.5)
		m.p.z = clampf(m.p.z, -HL + 0.5, HL - 0.5)
		m.v = -de.normalized() * float(C["run"]) * 0.35
		m.yaw = atan2(-de.x, -de.z)
		m.go(m.goal, float(C["run"]) * 0.55)
	if calma and kind == "futebol":
		# quem vai dar a saída vem com a bola debaixo do braço e a põe no centro
		var tk: Mover = kick["m"]
		kick["posto"] = tk.p
		tk.p = tk.p + Vector3(-signf(tk.p.z) * 1.6, 0, signf(tk.p.z) * (6.2 if pitch == "campo" else 4.0))
		tk.yaw = atan2(-tk.p.x, -tk.p.z)
		repoe.do_meio(tk, Vector3.ZERO)
	if draw_anim:
		_cam_f = null
		_cams()
		cam.cut(cam.pos, cam.at, cam.zoom)


func _restart(s: int, pos: Vector3, tipo: String) -> void:
	if kind == "futebol":
		var q := Vantagem.parou(self, s, pos, tipo)
		s = q[0]
		pos = q[1]
		tipo = q[2]
		control_side = -1
		Restart.reset(self)
		pos.y = 0.0
		# No desvio por cima do travessão, a bola pode sair bem no centro.
		if tipo == "escanteio" and is_zero_approx(pos.x):
			pos.x = -HW if bv.x < 0.0 else HW
	if OS.has_environment("DBG"):
		stats[tipo] = int(stats.get(tipo, 0)) + 1
	var saiu := bv if st == "jogo" and own == null and tipo in ["tiro", "escanteio", "lateral"] and has_gk else Vector3.ZERO
	if Reposicao.vale() and own != null and tipo in ["tiro", "escanteio", "lateral"] and has_gk:
		saiu = own.v * 1.05 + Vector3(0, 0.05, 0)      # saiu no pé: ela segue rolando para fora
	var veloz := saiu.length() > (7.5 if not Reposicao.vale() else 0.4)
	st = "parada"
	st_t = 0.0
	tat.zera()
	own = null
	rcv = null
	shot = {}
	pend = {}
	flutua = {}
	imp = {}
	imp_falta = {}
	imp_rev = {}
	if juizes != null:
		juizes.saida(tipo, pos, s)
	_show_booking()
	bv = Vector3.ZERO
	pos.x = clampf(pos.x, -HW, HW)
	pos.z = clampf(pos.z, -HL, HL)
	fixo = 0.0
	var origin := bp
	var tk: Mover = M[s][0] if tipo == "tiro" else _nearest(s, pos)
	if tipo == "penalti":
		pos = goal_of(s) * (1.0 - float(_regulation()["spot"]) / HL)
		tk = _star(s)
	elif tipo == "falta" and kind == "futebol" and pos.distance_to(goal_of(s)) < 26.0:
		tk = _star(s)
	elif tipo == "escanteio":
		pos = Vector3(signf(pos.x) * (HW - 0.3), 0, signf(pos.z) * (HL - 0.3))
		if kind == "futebol":
			tk = _corner_taker(s, pos)
	if tipo == "tiro" and kind == "futebol":
		pos = Restart.goal_kick(self, s, pos.x)
	elif tipo == "tiro":
		pos = goal_of(1 - s) * (1.0 - 3.0 / HL)
		if float(C["area"]) > 0.0:
			pos = goal_of(1 - s) * (1.0 - 1.2 / HL)
	bp = Vector3(pos.x, float(C["R"]) + (Y_POOL if kind == "polo" else 0.0), pos.z)
	kick = {"s": s, "pos": pos, "m": tk, "tipo": tipo}
	_returner = null
	if tipo == "lateral" and kind == "futebol" and pitch != "futsal" and absf(pos.x) >= HW - 0.5:
		# O gandula serve a bola de fora do campo quando o cobrador chega.
		_supply = pos + Vector3(signf(pos.x)*2.3,1.15,-dz(s)*2.35)
		bp = _supply
		kick["feed"] = 0.0
	if s == 0:
		ctl = tk
	if tipo == "escanteio":
		hud.pop("ESCANTEIO", Hud.GOLD if s == 0 else Hud.WHITE)
	if kind == "futebol" and tipo in ["tiro", "lateral"]:
		kick["lug"] = Restart.outlets(self)
	else:
		kick["lug"] = _set_piece(s, pos, tipo, tk)
	repoe.limpa()
	var busca := repoe.comeca(tipo, tk, pos, origin, veloz)
	if veloz:
		# A bola que saiu forte segue o caminho dela. O gandula põe outra em jogo, e a câmera espera para ver onde caiu.
		if saiu.length() > 7.5:
			kick["espera"] = 1.05
		if draw_anim:
			if is_instance_valid(fora):
				fora.queue_free()
			fora = BolaFora.solta(self, origin, saiu, bspin)
		return
	if busca:
		return
	# A bola volta à marca durante o deslocamento do cobrador. Não teleporta
	# para o outro lado da quadra no mesmo quadro em que cruzou a linha.
	_return_ball(origin, bp)


func _return_ball(origin: Vector3, target: Vector3) -> void:
	var length := origin.distance_to(target)
	if length < 0.15:
		return
	kick["return"] = {"from": origin, "to": target, "time": maxf(0.14, length / 15.0)}
	bp = origin


func _returning() -> bool:
	if not kick.has("return"):
		return false
	var delivery: Dictionary = kick["return"]
	var from: Vector3 = delivery.from
	var to: Vector3 = delivery.to
	var u := clampf(st_t / float(delivery.time), 0.0, 1.0)
	# A bola de futebol ou hóquei vai rente ao chão. Uma devolução
	# às mãos (ou do gandula) percorre uma parábola curta.
	var lifted: bool = C["modo"] in ["mao", "braco", "rede"] or kick.has("feed")
	var arc := minf(2.4, 4.9 * float(delivery.time) * float(delivery.time)) if lifted else 0.0
	bp = from.lerp(to, u) + Vector3.UP * (arc * u * (1.0 - u))
	if u < 1.0:
		return true
	kick.erase("return")
	return false


## Quem cobra: o craque, ou outro se ele foi expulso.
func _star(s: int) -> Mover:
	var m: Mover = M[s][int(C["craque"])]
	return m if not m.data.has("fora") else _nearest(s, m.p)


## Entre os jogadores próximos da bandeira, prefere um bom passador
## que possa fechar a curva com o pé dominante.
func _corner_taker(s: int, corner: Vector3) -> Mover:
	var taker := _nearest(s, corner)
	var near := taker.dist(corner)
	var best := -INF
	var inside_left := corner.x * dz(s) < 0.0
	for m: Mover in M[s]:
		if m.data.gk or m.data.has("fora") or float(m.data.stun) > 0.0 or m.dist(corner) > near + 8.0:
			continue
		var value := action_skill(m, "passe") + (0.08 if BallStyle.left(m) == inside_left else 0.0) - 0.018 * (m.dist(corner) - near)
		if value > best:
			best = value
			taker = m
	return taker


func _send_off(m: Mover) -> void:
	m.data["stun"] = 1e6
	var side := -1.0 if m.p.x < 0.0 else 1.0
	m.go(Vector3(side * (HW + 3.0), 0, clampf(m.p.z, -HL * 0.4, HL * 0.4)), 3.8)


## Lugar de cada um na bola parada: barreira, área cheia no escanteio, todos fora da área no pênalti.
func _set_piece(s: int, pos: Vector3, tipo: String, tk: Mover) -> Dictionary:
	var o := {}
	var g := goal_of(s)
	var back := -signf(g.z)
	var d := pos.distance_to(g)
	if tipo == "penalti":
		var far := absf(g.z) - (float(_regulation()["spot"]) + {"futebol": 6.0, "handebol": 2.6, "polo": 2.0}.get(kind, 7.0) as float)
		for sd in 2:
			for m: Mover in M[sd]:
				if m == tk or m.data["gk"] or m.data.has("fora"):
					continue
				var i: int = m.data["i"]
				var bz := far - (absf(float(i) - 5.0) * 0.4 if kind == "futebol" else 0.0) - (0.9 if sd == s else 0.0)
				if kind == "futebol" and sd == s and i < 4:
					bz = 4.0
				var x := (i - int(C["n"]) * 0.5) * minf(3.0, HW * 1.7 / int(C["n"])) + (0.9 if sd == s else 0.0)
				if kind == "futebol" and pitch == "campo":
					# O arco na frente da área mantém livre o raio em torno da marca.
					var clearance := sqrt(maxf(0.0, 9.5 * 9.5 - x * x))
					bz = minf(bz, absf(pos.z) - clearance - (0.8 if sd == s else 0.0))
				o[m] = Vector3(x, 0, signf(g.z) * bz)
		o[M[1 - s][0]] = Vector3(0, 0, g.z + back * (0.04 if kind == "futebol" else 0.2))
		return o
	if kind != "futebol" or not (tipo == "escanteio" or tipo == "falta" and d < 30.0):
		return o
	# atacantes atacam a área; quem defende fica entre eles e o gol
	var spots := [Vector2(-1.5, 5.0), Vector2(3.5, 7.5), Vector2(-5.0, 8.5), Vector2(6.5, 5.5), Vector2(0.5, 10.5)]
	var att: Array = M[s].filter(func(m: Mover) -> bool: return m != tk and int(m.data["i"]) > 4 or int(m.data["i"]) in [2, 3])
	var def: Array = M[1 - s].filter(func(m: Mover) -> bool: return not m.data["gk"] and not m.data.has("fora"))
	att = att.filter(func(m: Mover) -> bool: return m != tk and not m.data.has("fora"))
	if tipo == "escanteio" and pitch == "campo":
		att.sort_custom(func(a: Mover, b: Mover) -> bool: return action_skill(a, "cabeceio") > action_skill(b, "cabeceio"))
		# Um apoio curto na lateral deixa a opção de sair jogando.
		if att.size() > spots.size():
			var support: Mover = att.pop_back()
			o[support] = pos + Vector3(-signf(pos.x) * 2.7, 0, back * 6.0)
	elif tipo == "escanteio":
		att = M[s].filter(func(m: Mover) -> bool: return m != tk and not m.data.gk and not m.data.has("fora"))
		spots = [Vector2(-1.3, 3.3), Vector2(2.4, 4.7), Vector2(-3.7, 7.2)]
	def.sort_custom(func(a: Mover, b: Mover) -> bool: return a.dist(pos) < b.dist(pos))
	if tipo == "falta" and d > 9.0 and pitch!="areia":
		# barreira a 7,3 m (9,15 m na escala do campo), cobrindo o canto mais perto
		var n := mini(def.size(),2 if pitch=="futsal" else (4 if d < 20.0 else (3 if d < 25.0 else 2)))
		var post := Vector3(signf(pos.x + 0.01) * float(C["gw"]) * 0.55, 0, g.z)
		var dir := (post - pos).normalized()
		var side := dir.cross(Vector3.UP)
		for i in n:
			var w: Mover = def.pop_front()
			o[w] = pos + dir * (5.0 if pitch=="futsal" else 9.15) + side * (i - (n - 1) * 0.5) * 0.60
			w.data["barr"] = true
	var sx := 1.0 if pos.x < 0.0 else -1.0
	for i in mini(spots.size(), att.size()):
		var q: Vector2 = spots[i]
		var at := Vector3(q.x * sx + rng.randfn(0, 0.5), 0, g.z + back * (q.y + (2.5 if tipo == "falta" else 0.0) + rng.randfn(0, 0.5)))
		o[att[i]] = at
		if i < def.size():
			o[def[i]] = at + (g - at).normalized() * 1.0 + Vector3(0.35, 0, 0)
	return o


func _nearest(s: int, p: Vector3, skip: Mover = null) -> Mover:
	var b: Mover = null
	var bd := 1e9
	for m: Mover in M[s]:
		if m == skip or m.data["gk"] or m.data.has("fora") or float(m.data["stun"]) > 0.0:
			continue
		var d := m.dist(p)
		if d < bd:
			bd = d
			b = m
	if b != null:
		return b
	# Em uma queda coletiva, escolher quem se levanta antes. O primeiro
	# jogador de linha da escalação pode estar expulso.
	var wait := INF
	for m: Mover in M[s]:
		if m == skip or m.data["gk"] or m.data.has("fora"):
			continue
		if float(m.data.stun) < wait:
			wait = float(m.data.stun)
			b = m
	if b != null:
		return b
	for m: Mover in M[s]:
		if not m.data.has("fora"):
			return m
	return null


func gain(m: Mover) -> void:
	var before := own
	flutua = {}
	_burst_tap = -1.0
	var receiving: bool = rcv == m and own == null and last != null and last != m and last.data["s"] == m.data["s"]
	if not receiving or first_order.get("from") != last or first_order.get("to") != m:
		first_order.clear()
	var chegou := bv
	var arrival := bv - m.v
	m.data.erase("cut")
	m.data.erase("roll_axis")
	m.data.erase("leva")
	m.data.erase("mata")
	m.data["carry_v"] = m.v
	if kind == "handebol":
		var left: bool = m.a.info.get("mao", "D") == "E"
		m.data["mao"] = 0.0 if left else 1.0
		m.data["lado"] = -1.0 if left else 1.0
		m.data["qu"] = 0.0
		m.data.erase("court_flight")
	m.data.erase("pe_toque")
	m.data["toque"] = 0.0
	if receiving:
		_stat("completos", int(m.data["s"]))
		if ginga != null and last != null and m.data.get("deu_a") == last.a and t - float(m.data.get("deu_t", -9.0)) < 2.8:
			_stat("tabelas", int(m.data["s"]))
	var previous := control_side if kind == "futebol" else (int(last.data.s) if last != null else -1)
	var side := int(m.data.s)
	if st == "jogo" and previous >= 0 and previous != side:
		var rebound := missed or not shot.is_empty()
		_stat("rebotes" if rebound else "roubos", side)
		if ginga != null:
			ginga.perdeu(previous)
		if kind == "futebol" and not rebound and bp.z * dz(side) > HL / 3.0:
			_stat("pressao_alta", side)
	control_side = side
	missed = false
	own = m
	own_t = 0.0
	rcv = null
	shot = {}
	bv = Vector3.ZERO
	if not receiving:
		m.data.erase("recebe")
	if last != null and last.data["s"] != m.data["s"] and before == null:
		m.data["burst"] = 0.25
	last = m
	m.data["gap"] = clampf(m.dist(bp), 0.30, 0.95)
	m.data["gv"] = m.v.length() + 0.4
	m.data.erase("quer")
	if kind == "futebol" and not m.data["gk"]:
		# O passe forte num pé pior, ou com o corpo mal equilibrado, espirra. A bola chega com a velocidade que tinha e só muda
		# quando o pé encosta nela.
		var pesado := smoothstep(7.0, 24.0, arrival.length())
		if pesado > 0.0:
			pesado *= (1.25 - action_skill(m, "conducao")*0.68) / float(m.a.fitness().balance)
		Conducao.recebe(m, chegou, pesado if receiving else pesado * 0.5)
	if kind == "futebol":
		Impedimento.toca(self, m)
		if DominaAlto.comeca(self, m, arrival):
			m.data.erase("leva")
			m.data.erase("recebe")
			m.data["toque"] = 0.0
	m.data["dec"] = rng.randf_range(0.25, 0.6)
	m.data.erase("solta")
	m.data.erase("infiltra")
	high_arc = false
	if m.data["s"] == 0:
		ctl = m
	charge = -1.0


## Replay só com a bola parada, como na televisão: no fim da festa do gol ou enquanto alguém busca a bola.
func cabe_replay() -> bool:
	if not Reposicao.vale() or not kind in ["futebol", "hoquei", "lacrosse", "handebol", "polo"]:
		return true
	if st == "gol":
		return st_t > _fim_da_festa() and not Impedimento.pende(self, int(shot["s"]))
	return st == "parada" and str(kick.get("tipo", "")) != "saida" and st_t > 1.1 and not corte.no_ar() and (repoe.leva() or kind != "futebol")


## Enquanto passava o replay do gol, os times voltaram para o meio.
func depois_do_replay() -> void:
	if st == "gol" and Reposicao.vale() and not Impedimento.pende(self, int(shot["s"])):
		_kickoff(1 - int(shot["s"]))
		_volta_ao_lugar()


func _fim_da_festa() -> float:
	return comemora.dura(self)


func interval_active() -> bool:
	return intermission != null


func _tick(dt: float) -> void:
	if draw_anim:
		_coaching(dt)
	if interval_active():
		if intermission.step(self, dt):
			var k := intermission.period
			var next := intermission.next
			intermission = null
			_resume_period(k)
			_cams()
			cam.cut(cam.pos, cam.at, cam.zoom)
			hud.pop(next, Hud.WHITE, Vector2(hud.W * 0.5, hud.H * 0.28), 0.84)
		else:
			return
	else:
		_match_step(dt)
		if interval_active():
			return
	if own == null and st != "parada" and st != "var":
		_free_ball(dt)
	if draw_anim:
		# velocidade do chute no pé, para o cartão do gol: na rede a bola já perdeu metade
		_pico = maxf(_pico, bv.length()) if own == null and st == "jogo" else (_pico if st == "gol" else 0.0)
	if draw_anim and kind != "polo":
		if vida == null:
			vida = Vida.new(int(rng.seed) & 0xffff)
		vida.step(M, bp, own, st, st == "jogo", float(PERTO.get(pitch if pitch in ["futsal", "areia"] else kind, 14.0)), clampf(tm / maxf(T_reg, 1.0), 0.0, 1.0) * 0.8, dt)
	if ginga != null:
		ginga.passo(dt)
	for m: Mover in all:
		if tat.serve() and kind != "polo":
			trocas.cansa(m, dt)
		_step_one(m, dt)
	trocas.passo(dt)
	repoe.relogio(dt)
	_apart(dt)
	if juizes != null and draw_anim:
		juizes.step(dt)
	_place_ball(dt)
	if beach_sand != null and draw_anim:
		beach_sand.track(home+away,dt)
	if water != null and draw_anim:
		water.avancar(dt)
	_cams()


func _match_step(dt: float) -> void:
	st_t += dt
	lock -= dt
	safe -= dt
	match st:
		"parada": _dead_ball(dt)
		"jogo": _live(dt)
		"pen": _pen_tick(dt)
		"var":
			Impedimento.passo(self)
		"gol":
			if Comemora.vale(self):
				comemora.passo(self, dt)
			else:
				_celebra()
			if st_t > 2.6 and Impedimento.pende(self, int(shot["s"])):
				Impedimento.comeca(self)
			elif st_t > comemora.dura(self) and not (Reposicao.vale() and cine.na_fila() and st_t < comemora.dura(self) + 1.5) or comemora.pulou(self):
				_kickoff(1 - int(shot["s"]))
				_volta_ao_lugar()


func _id(m: Mover) -> String:
	return "-" if m == null else "%d.%d%s stun%.1f" % [m.data["s"], m.data["i"], m.p, m.data["stun"]]


## O artilheiro corre para a bandeira de braços abertos e o time vai atrás; quem levou o gol volta andando, cabisbaixo.
func _celebra() -> void:
	var s := int(shot.get("s", 0))
	var heroi := last if last != null and int(last.data["s"]) == s else null
	var canto := Vector3((signf(scorer_pos().x) if absf(scorer_pos().x) > 0.5 else 1.0) * (HW - 1.6), 0, dz(s) * (HL - 2.2))
	for m: Mover in all:
		if m.busy() or m.data.has("fora"):
			continue
		if int(m.data["s"]) == s:
			if m.data["gk"]:
				if draw_anim and st_t < 0.1:
					m.a.emote_seq([["bracos", 1.6], ["punho", 1.2]])
				continue
			if m == heroi:
				m.go(canto, 5.6)
				if draw_anim and st_t < 0.05:
					m.a.emote_seq([["bracos", 1.7], ["torcida", 1.7]])
					m.a.feel("euforia", 1.0, 3.2)
			else:
				m.go(scorer_pos() if heroi != null else canto, 5.2)
				if draw_anim and st_t < 0.05:
					m.a.emote_seq([[["punho", "bracos", "aplauso"][int(m.data["i"]) % 3], 1.6], ["bracos", 1.6]])
					m.a.feel("feliz", 0.85, 3.0)
		else:
			m.go(m.p.move_toward(W(1 - s, Vector2((m.data["base"] as Vector2).x, 0.4)), 1.2), 1.3)
			if draw_anim and st_t < 0.05:
				m.a.emote_seq([[["lamento", "cabeca", "reclama", "quadril"][int(m.data["i"]) % 4], 2.8]])
				m.a.feel("frustrado", 0.75, 2.6)


func scorer_pos() -> Vector3:
	return last.p if last != null else Vector3.ZERO


func _dead_ball(dt: float) -> void:
	var tk: Mover = kick["m"]
	var pos: Vector3 = kick["pos"]
	var tipo: String = kick["tipo"]
	var field := kind == "futebol"
	var by_hand := field and tipo == "tiro" and pitch != "campo"
	var corre := field and (tipo in ["falta", "escanteio", "penalti"] or (tipo == "tiro" and not by_hand))
	var back := Vector3(signf(pos.x) * 0.4 if absf(pos.x) > HW - 0.5 else 0.0, 0, -dz(int(kick["s"])) * 0.6)
	if corre:
		back = _recuo(tk, pos, tipo)
	elif field and tipo == "lateral":
		back = Vector3(signf(pos.x) * (0.38 if kick.has("feed") else 0.53), 0, -dz(int(kick.s)) * 0.12)
	elif by_hand:
		back = Vector3(0, 0, -dz(int(kick.s)) * 0.44)
	if repoe.leva() and st_t > 0.6 and not Ctl.bot_on and (Ctl.hit("ok") or Ctl.hit("a")):
		_apressa()
	var in_transit := _returning()
	var mark := Vector3(pos.x, 0, pos.z) + back
	if tipo != "saida":
		if not corre and not (field and tipo == "lateral"):
			# Já vem por dentro da linha. Evita corrigir meio metro de uma vez
			# na transição para os limites de posse de bola.
			mark.x = clampf(mark.x, -HW + 0.2, HW - 0.2)
			mark.z = clampf(mark.z, -HL + 0.2, HL - 0.2)
			mark = repoe.posto(_keep_out(tk, mark))
		_ai_shape(dt)
		tk.go(mark, float(C["sprint"]) if not Reposicao.vale() else repoe.ritmo(tk.dist(mark)))
		if not field:
			for m: Mover in M[1 - int(kick["s"])]:
				if m.dist(pos) < 3.5 and not m.data["gk"]:
					m.goal = pos + (m.p - pos).normalized() * 3.6
	_hold_places()
	# O afastamento radial das faltas pode mandar um defensor para dentro
	# da área. No pênalti cada um já tem seu destino fora da área e do arco.
	if field and tipo not in ["saida", "penalti"]:
		Restart.clear_space(self)
	if (corre or (field and tipo != "saida")) and st_t > 0.55:
		_make_way(tk, mark)
	if repoe.leva():
		in_transit = repoe.passo(dt) or in_transit
		if kick.has("feed"):
			_supply = bp                  # do quadril para trás da cabeça
	elif kick.has("posto"):
		tk.go(kick.posto, 1.6)
	if Reposicao.vale():
		# ninguém dispara com o jogo parado: volta ao lugar no trote
		for m: Mover in all:
			if m != tk and not m.data.get("gk", false):
				m.top = minf(m.top, repoe.ritmo(m.dist(m.goal)))
		if in_transit:
			return
	tk.face = pos if corre else pos + Vector3(0, 0, dz(int(kick["s"])) * 4.0) - Vector3(pos.x * 0.5, 0, 0)
	if field and tipo == "saida":
		tk.face = (kick.support as Mover).p
	elif repoe.olha() != Vector3.INF:
		tk.face = repoe.olha()
	var parada := field or tipo in ["penalti", "escanteio", "falta"]
	var delay := float({"saida": 1.4, "penalti": 2.6, "escanteio": 2.0, "falta": 1.8 if not (kick.get("lug", {}) as Dictionary).is_empty() else 1.0}.get(tipo, 0.8))
	delay += float(kick.get("espera", 0.0))
	if not booking.is_empty():
		delay = maxf(delay, Booking.DURATION + 0.28)
	var ready := st_t > delay and not in_transit
	if ready and tipo == "penalti" and field and not repoe.pressa and st_t < 10.0:
		ready = _penalty_clear()
	if Reposicao.vale() and (field or repoe.quem != null):
		# o juiz só autoriza com todos no lugar e um respiro depois de a bola estar pronta
		ready = ready and repoe.livre > float({"saida": 1.5, "penalti": 2.0, "falta": 1.3, "escanteio": 1.2, "tiro": 0.9}.get(tipo, 0.35))
		if tipo == "saida" and not kick.has("posto"):
			ready = ready and st_t > 2.8      # o juiz olha o relógio com os dois times prontos
		if kick.has("posto"):
			ready = ready and tk.dist(kick.posto) < 0.2
	if tipo != "saida":
		# Quem vem de longe termina o percurso. A tolerância extra serve
		# para um marcador junto à bola, sem saltar a distância restante.
		var tolerance := 0.85 if st_t > 4.5 else 0.46
		if field:
			tolerance = 0.19 if st_t < 5.0 else 0.33
		ready = ready and tk.dist(mark) < tolerance
		if field and tipo == "lateral" and absf(pos.x) >= HW - 0.1:
			ready = ready and absf(tk.p.x) >= HW + 0.10
	if kick.has("feed"):
		var feed := float(kick.feed)
		if not in_transit and (feed > 0.0 or tk.dist(mark) < 1.35):
			feed = minf(1.0,feed+dt/0.48)
			kick["feed"] = feed
			var destination := tk.p + Vector3.UP*1.80 + Vector3(signf(pos.x)*0.18,0,0)
			bp = _supply.lerp(destination,feed) + Vector3.UP*(1.03*feed*(1.0-feed))
			if feed > 0.51 and _returner != tk:
				_returner = tk
				tk.act(THROW,0.0,-1.0,null,0.35,0.0)
				Sfx.em("vento_passa",bp,0.22)
		ready = ready and feed >= 1.0
	if ready:
		# Uma reposição não é uma roubada nem um rebote de bola viva.
		if by_hand:
			_hold_ball(tk)
		else:
			gain(tk)
		st = "jogo"
		safe = 1.2
		if parada:
			fixo = 4.0 if pitch in ["futsal", "areia"] else 5.0
			safe = fixo+0.2
			tk.v = Vector3.ZERO
			if field:
				tk.go(tk.p)
			if kick.has("feed"):
				tk.face = tk.p + Vector3(-signf(pos.x), 0, dz(int(kick["s"])) * 0.6)
				tk.act(THROW, 0.0, -1.0, null, 0.35, 0.0)
			if tipo == "penalti":
				Sfx.play("apito", 0.7)
		if tipo == "saida":
			Sfx.play("apito", 0.7)


## Aguarda a saída real dos atletas, sem contar o goleiro e o cobrador.
func _penalty_clear() -> bool:
	var mark: Vector3 = kick.pos
	var z := goal_of(int(kick.s)).z
	var minimum := 9.15 if pitch == "campo" else 5.0
	for player: Mover in kick.lug:
		if player.data.gk or player.data.has("fora"):
			continue
		if player.dist(mark) < minimum or _box(player.p, z):
			return false
	return true


## Quem joga pediu pressa: todos já nos seus lugares e um corte para a cobrança.
func _apressa() -> void:
	repoe.corta()
	var tk: Mover = kick["m"]
	var pos: Vector3 = kick["pos"]
	var tipo := str(kick["tipo"])
	for m: Mover in kick.get("lug", {}):
		if not m.data.has("fora"):
			m.p = kick["lug"][m]
			m.v = Vector3.ZERO
	if kick.has("posto"):
		tk.p = kick["posto"]
	elif kind == "futebol" and tipo in ["falta", "escanteio", "penalti"] or tipo == "tiro" and pitch == "campo":
		tk.p = Vector3(pos.x, 0, pos.z) + _recuo(tk, pos, tipo)
	elif tipo == "lateral":
		tk.p = pos + Vector3(signf(pos.x) * 0.5, 0, 0)
	elif tipo == "tiro":
		tk.p = Vector3(pos.x, 0, pos.z - dz(int(kick["s"])) * 0.44)
	tk.p = repoe.posto(tk.p)
	tk.v = Vector3.ZERO
	st_t = maxf(st_t, 3.0)
	repoe.livre = maxf(repoe.livre, 1.0)
	_cam_f = null
	_cams()
	cam.cut(cam.pos, cam.at, cam.zoom)


## A barreira e os companheiros cedem a passagem ao cobrador. As posições
## da jogada continuam em "lug" e são retomadas assim que ele passa.
func _make_way(taker: Mover, mark: Vector3) -> void:
	var distance := taker.dist(mark)
	if distance < (0.18 if kind == "futebol" else 0.46):
		return
	var forward := taker.p.direction_to(mark)
	var side := forward.cross(Vector3.UP)
	for m: Mover in all:
		if m == taker or m.data.has("fora") or m.air():
			continue
		var offset := m.p - taker.p
		var along := offset.dot(forward)
		var width := offset.dot(side)
		if along < -0.20 or along > minf(2.0, distance + 0.55) or absf(width) > 0.92:
			continue
		var sign_side := signf(width) if absf(width) > 0.02 else (1.0 if m.data["s"] == 0 else -1.0)
		var center := taker.p + forward * along
		var clear := center + side * sign_side * 1.03
		if absf(clear.x) > HW or absf(clear.z) > HL:
			clear = center - side * sign_side * 1.03
		m.go(clear, 3.0)


## Enquanto a bola parada não é cobrada, cada um guarda o seu lugar.
func _hold_places() -> void:
	var lug: Dictionary = kick.get("lug", {})
	for m: Mover in lug:
		if m == ctl and int(m.data["s"]) == 0 and st == "jogo":
			continue
		m.go(lug[m], float(C["sprint"]) if not Reposicao.vale() or st != "parada" else repoe.ritmo(m.dist(lug[m])))
		m.face = kick["pos"]


func _live(dt: float) -> void:
	if not imp_falta.is_empty():
		Impedimento.apita(self)
		return
	# O apito libera os controles, o toque põe a bola em jogo.
	# A espera do cobrador tem prazo próprio e não é posse de bola.
	var waiting: bool = kind == "futebol" and fixo > 0.0 and own != null and own == kick.m
	if not waiting or (pitch == "campo" and kick.tipo != "saida"):
		tm += dt
	own_t += dt
	if not vantagem.is_empty():
		Vantagem.passo(self)
		if st != "jogo":
			return
	if fixo > 0.0:
		fixo -= dt
		if own != kick["m"]:
			fixo = 0.0
			for m: Mover in all:
				if m.data.has("barr"):
					m.data.erase("barr")
					m.leap(0.42, 0.30)      # a barreira salta junto
		elif fixo <= 0.0 and kind == "futebol" and not pend.is_empty():
			# Já iniciou a cobrança antes do limite. A bola fica na marca até o contato.
			fixo = dt
		elif fixo <= 0.0 and pitch=="futsal" and kick.tipo=="lateral" and pend.is_empty():
			hud.pop("QUATRO SEGUNDOS",Hud.GOLD)
			_restart(1-int(kick.s),kick.pos,"lateral")
			return
		elif fixo <= 0.0 and kind == "futebol" and kick.tipo in ["tiro", "saida", "lateral"]:
			# Assistência para quem não apertou um botão. Sem esse toque, o
			# lateral virava condução e o goleiro levava a bola para a frente.
			fixo = dt
			_ai_piece(own)
		elif fixo <= 0.0 and self is Basket:
			fixo = dt
			(self as Basket)._repoe_so()
		elif fixo <= 0.0:
			safe = 0.3
			if own.k_spd == 0.0:
				own.release()
			if kind == "futebol" and str(kick["tipo"]) in ["falta", "escanteio", "penalti"] and pend.is_empty():
				# o tempo acabou e ninguém bateu: a bola fica viva na marca
				last = own
				own = null
				bv = Vector3.ZERO
				lock = 0.0
				return
	if own != null and not waiting:
		stats["posse"][own.data["s"]] += dt
		poss[own.data["s"]] += dt
		poss[1 - int(own.data["s"])] = 0.0
	if tm >= T_all and not golden and pend.is_empty() and shot.is_empty():
		if pts[0] != pts[1]:
			_end()
			return
		_tied()
		return
	if _interval():
		return
	for m: Mover in all:
		for k: String in ["cool", "stun", "burst", "run", "blk", "scr"]:
			m.data[k] = maxf(0.0, float(m.data[k]) - dt)
	if OS.has_environment("DBG") and tm > T_all + 60.0 and int(tm * 60.0) % 600 == 0:
		print("TRAVA %s own=%s ctl=%s rcv=%s bp=%s bv=%s chase=%s pend=%s shot=%s last=%s" % [st, _id(own), _id(ctl), _id(rcv), bp, bv, [_id(chase[0]), _id(chase[1])], pend.size(), shot, _id(last)])
	path_t -= dt
	if path_t <= 0.0:
		path_t = 0.12
		_predict()
	if tat.serve() or kind == "rugby":
		tat.passo(dt)
	_ai_shape(dt)
	if kind == "futebol" and pitch == "campo" and own != null:
		_pede_na_frente(int(own.data["s"]), dt)
	if fixo > 0.0:
		_hold_places()
	if fixo <= 0.0 or str(kick["tipo"]) != "penalti":
		_keepers(dt)
	_user(dt)
	_ai_owner(dt)
	if kind == "futebol" and fixo > 0.0:
		if kick.tipo == "saida":
			# Ninguém cruza o meio antes do primeiro toque, inclusive o defensor humano.
			for player: Mover in kick.lug:
				player.go(kick.lug[player])
		else:
			Restart.clear_space(self)
	_step_cut(dt)
	_press(dt)
	if not pend.is_empty():
		pend["t"] = float(pend["t"]) - dt
		if own != pend["m"]:
			pend = {}
		elif float(pend["t"]) <= 0.0:
			var f: Callable = pend["f"]
			pend = {}
			f.call()
	if own != null:
		_carry_limits()


## Acabou o tempo empatado: prorrogação, pênaltis ou gol de ouro, conforme o regulamento.
func _extra_seconds() -> float:
	var rule := _regulation()
	if int(Save.opt("dur")) == 3 and rule.has("min_extra"):
		return float(rule.min_extra)*60.0
	return float(rule.get("extra",0.0))


func _tied() -> void:
	if cup != null and cup.can_draw():
		_end()
		return
	var g: Dictionary = _regulation()
	Sfx.play("apito")
	if float(g.get("extra", 0.0)) > 0.0 and (extra == 0 or not g.get("pen", false)):
		extra += 1
		T_all += _extra_seconds()
		stam = 1.0
		hud.say("PRORROGAÇÃO", "%d a %d" % [pts[0], pts[1]], Hud.GOLD, 2.0)
		_kickoff((first_ko + extra) % 2)
		_volta_ao_lugar()
		return
	if g.get("pen", false):
		_pen_start()
		return
	golden = true
	hud.say(gold_txt, "Quem marcar vence", Hud.GOLD, 2.0)


## Fim de um tempo ou quarto: apito, placar e nova saída com o outro time.
func _interval() -> bool:
	var g: Dictionary = _regulation()
	var n := int(g.get("n", 1))
	if n < 2 or extra > 0 or golden or not shot.is_empty() or not pend.is_empty() or charge >= 0.0:
		return false
	var k := int(tm / (T_reg / n))
	if k <= per or k >= n:
		return false
	Sfx.play("apito")
	if Ctl.bot_on:
		_resume_period(k)
	else:
		intermission = Intervalo.new()
		intermission.begin(self, k, g)
		cine.melhores()
	return true


func _resume_period(k: int) -> void:
	per = k
	stam = 1.0
	poss = [0.0, 0.0]
	_kickoff((first_ko + k) % 2)
	if Reposicao.vale() and kind in ["futebol", "hoquei", "lacrosse", "handebol"]:
		_volta_ao_lugar()              # voltam do vestiário e ocupam o campo


## Jogadores não atravessam uns aos outros: quem está mais leve ou parado cede espaço.
func _apart(dt: float) -> void:
	var R := 0.62 if kind != "polo" else 0.85
	var n := all.size()
	for i in n:
		var a: Mover = all[i]
		if a.air() or a.freeze or a.data.has("fora"):
			continue
		for j in range(i + 1, n):
			var b: Mover = all[j]
			var dx := a.p.x - b.p.x
			var z := a.p.z - b.p.z
			if kind == "polo" and a != own and b != own and dx * dx + z * z < 4.0 and (a.v.length() > 0.8 or b.v.length() > 0.8):
				# quem nada está deitado: conta o corpo inteiro, da cabeça aos joelhos, e não só o quadril
				var fa := a.v.normalized() if a.v.length() > 0.8 else Vector3.ZERO
				var fb := b.v.normalized() if b.v.length() > 0.8 else Vector3.ZERO
				var perto := Geometry3D.get_closest_points_between_segments(a.p + fa * 0.40, a.p - fa * 0.70 + Vector3(0.001, 0, 0), b.p + fb * 0.40, b.p - fb * 0.70 + Vector3(0.001, 0, 0))
				var sep := perto[0] - perto[1]
				if sep.length_squared() > 1e-4:
					var folga := sep.length() + R - 0.62
					dx = sep.x / sep.length() * folga
					z = sep.z / sep.length() * folga
			var q := dx * dx + z * z
			if q >= R * R or b.air() or b.freeze or b.data.has("fora"):
				continue
			var d := sqrt(maxf(q, 1e-6))
			var v := Vector3(dx / d, 0, z / d) if d > 0.01 else Vector3(1, 0, 0)
			var push := minf((R - d) * 0.5, dt * 3.0)
			var wa := 0.35 if a == own else (1.0 if b != own else 1.65)
			# Um corpo mais pesado ou firme no piso cede menos no contato.
			var mass_a := float(a.a.info.get("spec",{}).get("peso",75.0))
			var mass_b := float(b.a.info.get("spec",{}).get("peso",75.0))
			wa = clampf(wa + (mass_b-mass_a)/maxf(90.0,mass_a+mass_b),0.19,1.81)
			# corta-luz: quem está plantado não sai do lugar
			if float(a.data.get("scr", 0.0)) > 0.0:
				wa = 0.12
			elif float(b.data.get("scr", 0.0)) > 0.0:
				wa = 1.88
			a.p += v * push * wa
			b.p -= v * push * (2.0 - wa)
			# o choque também tira velocidade de quem ia de encontro
			var c := (a.v - b.v).dot(v)
			if c < -1.6 and draw_anim and kind != "polo":
				_bump(a, b, v, -c)
			if c < 0.0:
				a.v -= v * c * 0.35 * wa
				b.v += v * c * 0.35 * (2.0 - wa)


## Ombro com ombro: os dois corpos sentem o choque (só a imagem).
func _bump(a: Mover, b: Mover, v: Vector3, sp: float) -> void:
	if t - float(a.data.get("choque", -9.0)) < 0.45 or t - float(b.data.get("choque", -9.0)) < 0.45:
		return
	a.data["choque"] = t
	b.data["choque"] = t
	var k := clampf(sp / 7.0, 0.25, 0.9)
	if sp > 4.6 and a.data.s != b.data.s:
		Sfx.em("respira",a.p,clampf(sp*0.044,0.20,0.48),0.94)
		a.a.glance_at(b.a,0.23)
		b.a.glance_at(a.a,0.26)
	var turn := clampf((a.v - b.v).cross(v).y * 0.16,-1.0,1.0)
	a.contact(v*k*(1.55 if a==own else 2.1),0.71,turn)
	b.contact(-v*k*(1.55 if b==own else 2.1),0.69,-turn)


# ------------------------------------------------------------------ pênaltis

func _pen_start() -> void:
	pen = {"s": rng.randi() % 2, "n": [0, 0], "g": [0, 0], "fase": "", "t": 0.0, "mira": 0}
	hud.say("PÊNALTIS", "Cinco cobranças para cada lado", Hud.GOLD, 2.2)
	st = "pen"
	_pen_next()


## Cobrador, goleiro e os outros no lugar.
func _pen_next() -> void:
	var s := int(pen["s"])
	var g := goal_of(s)
	var spot := g * (1.0 - float(_regulation()["spot"]) / HL)
	var ord := [9, 8, 10, 7, 6, 5, 4, 3, 2, 1].filter(func(i: int) -> bool: return i < int(C["n"]))
	var tk: Mover = M[s][ord[int(pen["n"][s]) % ord.size()]]
	for m: Mover in all:
		m.release()
		m.y = 0.0
		m.v = Vector3.ZERO
		m.data["stun"] = 0.0
		m.data["sw"] = -1.0
		m.data.erase("salto")
		if m != tk:
			var k: int = m.data["i"]
			m.p = Vector3((k - C["n"] * 0.5) * (1.1 if kind != "polo" else 1.4), 0, (g.z * 0.12 if m.data["s"] == s else -g.z * 0.05))
			m.face = spot
		m.go(m.p)
	var gk: Mover = M[1 - s][0]
	gk.p = Vector3(0, 0, g.z - signf(g.z) * 0.25)
	gk.go(gk.p)
	gk.face = spot
	gk.yaw = atan2(0.0, -signf(g.z))
	tk.p = spot - (g - spot).normalized() * (2.6 if C["modo"] == "pe" else 0.5)
	if kind == "futebol":
		kick = {"s": s, "pos": spot, "m": tk, "tipo": "penalti"}
		tk.p = spot + _recuo(tk, spot, "penalti")
	tk.go(tk.p)
	tk.face = g
	tk.yaw = atan2(0.0, signf(g.z))
	tk.data["area_ok"] = 1.0
	own = null if C["modo"] == "pe" else tk
	last = tk
	rcv = null
	shot = {}
	bv = Vector3.ZERO
	bp = Vector3(spot.x, float(C["R"]) + (Y_POOL if kind == "polo" else 0.0), spot.z)
	ctl = tk if s == 0 else gk
	charge = -1.0
	pen["m"] = tk
	pen["spot"] = spot
	pen["fase"] = "mira"
	pen["t"] = 0.0
	pen["mira"] = 0
	pen["dado"] = false
	if draw_anim:
		_cams()
		cam.cut(cam.pos, cam.at, cam.zoom)


func _pen_tick(dt: float) -> void:
	pen["t"] = float(pen["t"]) + dt
	var u := float(pen["t"])
	var tk: Mover = pen["m"]
	var s := int(pen["s"])
	match str(pen["fase"]):
		"mira":
			var pw := -1.0
			var aim := 0.0
			if s == 0:
				if charge >= 0.0:
					charge = minf(charge + dt * 1.1, 1.0)
					if not Ctl.held("x") and not Ctl.held("a") or charge >= 1.0:
						pw = charge
						aim = clampf(Ctl.dir.x * 1.1, -1, 1)
						charge = -1.0
				elif u > 0.8 and (Ctl.hit("x") or Ctl.hit("a")):
					charge = 0.0
				elif u > 9.0:
					pw = 0.4
			elif u > 2.2:
				pw = rng.randf_range(0.18, 0.62)
				aim = (1.0 if rng.randf() < 0.5 else -1.0) * rng.randf_range(0.55, 1.0) if rng.randf() < 0.85 else 0.0
			if s == 1 and absf(Ctl.dir.x) > 0.3:
				pen["mira"] = signf(Ctl.dir.x)
			if pw >= 0.0:
				pen["fase"] = "corre"
				pen["t"] = 0.0
				pen["pw"] = pw
				pen["aim"] = aim
				if kind != "futebol":
					tk.go(pen["spot"], 5.5)
		"corre":
			if u > (0.42 if C["modo"] == "pe" and kind != "futebol" else 0.05):
				own = tk
				own_t = 0.0
				pen["fase"] = "chute"
				pen["t"] = 0.0
				_shoot(tk, float(pen["aim"]), float(pen["pw"]))
		"chute":
			if not pend.is_empty():
				pend["t"] = float(pend["t"]) - dt
				if float(pend["t"]) <= 0.0:
					var f: Callable = pend["f"]
					pend = {}
					f.call()
					_pen_keeper()
			elif u > 3.0 and not pen["dado"]:
				_pen_mark(false)
		"fim":
			if u > 1.7:
				_pen_after()


## No pênalti o goleiro escolhe um lado: o do jogador vai para onde ele apontou.
func _pen_keeper() -> void:
	if kind == "futebol":
		var corner := int(pen["mira"]) if int(pen["s"]) == 1 else rng.randi_range(-1, 1)
		_read_football(1 - int(pen["s"]), corner)
		return
	if not shot.has("salva"):
		return
	var to: Vector3 = shot["to"]
	var side := 0 if absf(to.x) < float(C["gw"]) * 0.3 else int(signf(to.x))
	var g: int = int(pen["mira"]) if int(pen["s"]) == 1 else [-1, 0, 1][rng.randi() % 3]
	var good := absf(to.x) < float(C["gw"]) and to.y < float(C["gh"])
	var ch := 0.72 - 0.35 * float(pen["pw"]) + 0.12 * action_skill(M[1 - int(pen["s"])][0], "goleiro")
	shot["salva"] = good and g == side and rng.randf() < ch
	if g != side:
		var gk: Mover = M[1 - int(pen["s"])][0]
		var lx: float = g * float(C["gw"]) * 0.8 * (1.0 if cos(gk.yaw) > 0.0 else -1.0)
		if kind == "polo":
			gk.data["salto"] = [0.0, clampf(lx, -1.6, 1.6), 0.6, maxf(float(shot["T"]), 0.18)]
		else:
			gk.act(Plays.dive(clampf(lx, -3.0, 3.0), 0.8), 0.0, 1.3, null, 0.35, clampf(0.35 / maxf(float(shot["T"]), 0.12), 0.5, 2.2))


func _pen_ball(from: Vector3, dt: float) -> void:
	if not shot.is_empty():
		shot["t"] = float(shot["t"]) + dt
		var saved := _keeper_contact(from, dt) if kind == "futebol" else (bool(shot.get("salva", false)) and float(shot["t"]) >= float(shot["T"]) - 0.02)
		if saved and not pen["dado"]:
			var keeper_side := 1 - int(pen["s"])
			stats["defesas"][keeper_side] += 1
			if kind == "futebol":
				bv = Keeper.parry(bv, bp.x, dz(keeper_side), 0.58)
				bspin = Vector3.ZERO
				_stat("espalmadas", keeper_side)
			else:
				bv = Vector3(rng.randfn(0, 3), 2.0, -bv.z * 0.25)
			Sfx.play("quique", 0.9)
			hud.pop("DEFENDEU!", Hud.TEAL if int(pen["s"]) == 1 else Hud.CORAL)
			_pen_mark(false)
			return
	if not pen["dado"] and _posts(from):
		if signf(bp.z) * bv.z <= 0.0:
			_pen_mark(false)
		return
	var line := HL + float(C["R"])
	if absf(bp.z) >= line and absf(from.z) < line and not pen["dado"]:
		var c := from.lerp(bp, (line - absf(from.z)) / (absf(bp.z) - absf(from.z)))
		var y := c.y - (Y_POOL if kind == "polo" else 0.0)
		var ok := absf(c.x) < float(C["gw"]) and y < float(C["gh"])
		if ok:
			Sfx.play("rede")
		_pen_mark(ok)
	elif absf(bp.z) > HL and pen["dado"]:
		_in_net(dt)


func _pen_mark(ok: bool) -> void:
	var s := int(pen["s"])
	pen["dado"] = true
	pen["n"][s] += 1
	if ok:
		pen["g"][s] += 1
		if s == 0:
			cheer(0.9)
	elif s == 0:
		Sfx.aww(0.8)
	hud.pop("GOL" if ok else "PERDEU", Hud.GOLD if ok == (s == 0) else Hud.CORAL)
	(pen.get_or_add("lista", [[], []]) as Array)[s].append(ok)
	pen["fase"] = "fim"
	pen["t"] = 0.0
	if kind == "futebol" and pitch == "campo":
		crowd_reaction(bp, 0.88, s if ok else 1 - s, ok)


func _pen_after() -> void:
	(pen["m"] as Mover).data.erase("area_ok")
	var n: Array = pen["n"]
	var g: Array = pen["g"]
	var fim := false
	if n[0] <= 5 and n[1] <= 5:
		# acabou quando um lado não alcança mais o outro
		fim = g[0] > g[1] + 5 - n[1] or g[1] > g[0] + 5 - n[0]
	fim = fim or (n[0] == n[1] and n[0] >= 5 and g[0] != g[1])
	if fim:
		var win: bool = g[0] > g[1]
		st = "fim"
		own = null
		for m: Mover in all:
			m.go(m.p)
		Sfx.play("apito")
		over(win, "%d a %d, %d a %d nos pênaltis" % [pts[0], pts[1], g[0], g[1]])
		return
	pen["s"] = 1 - int(pen["s"])
	_pen_next()


## Conta um lance por time, para as médias de tools/medias.sh.
func _stat(k: String, s: int) -> void:
	if not stats.has(k):
		stats[k] = [0, 0]
	stats[k][s] += 1
	if ginga != null:
		ginga.lance(k, s)


func _end() -> void:
	st = "fim"
	if OS.has_environment("DBG"):
		print("PLACAR %d x %d  tm %.0f  %s" % [pts[0], pts[1], tm, JSON.stringify(stats)])
	Sfx.play("apito")
	own = null
	bv = Vector3.ZERO
	for m: Mover in all:
		m.go(m.p)
	over(pts[0] > pts[1], "%d a %d" % [pts[0], pts[1]])


## Com a bola: não sai do campo sem querer e respeita a área do goleiro.
func _carry_limits() -> void:
	# No futebol o portador pode pisar fora e manter a bola dentro.
	# A travessia da bola é conferida depois do passo em _carried_line.
	if kind == "futebol":
		return
	if pend.has("bola"):
		return
	var s: int = own.data["s"]
	if absf(own.p.x) > HW + 0.2:
		_out_side(own.p, s)
	elif absf(own.p.z) > HL + 0.2 and own.y < 0.1 and pend.is_empty():
		_restart(1 - s, own.p, "tiro" if own.p.z * dz(s) > 0.0 else "lateral")


func _out_side(p: Vector3, s: int) -> void:
	_restart(1 - s, Vector3(signf(p.x) * HW, 0, p.z), "lateral")


# ------------------------------------------------------------------ bola solta

func _advance_ball(q: Array, dt: float) -> void:
	# Mesma integração no passe previsto e no real. Passos longos da
	# previsão não podem atravessar o chão nem perder a segunda quicada.
	if dt > 0.017 and dt < 2.0 and kind in ["futebol","basquete","3x3","handebol","hoquei"]:
		var count := mini(8, ceili(dt*60.0-0.0001))
		for i in count:
			_advance_ball(q,dt/count)
		return
	var pos: Vector3 = q[0]
	var vel: Vector3 = q[1]
	if kind == "futebol":
		# A previsão leva o próprio giro: consultar a trajetória não altera o estado da bola em jogo.
		if not flutua.is_empty() and pos.y > float(C["R"]) + 0.02:
			q[1] = vel + _balanco(pos, vel) * dt
		BolaCampo.passo(q, tipo_bola(), float(C["R"]), turf_drag, turf_bounce * 0.80, 1.0 - 0.38 * rain, dt)
		return
	var spin := bspin
	if DRAG.has(kind) and pos.y > float(C["R"]) + 0.02:
		vel += _air(pos, vel, spin) * dt
	var R := float(C["R"])
	var gy := R + (Y_POOL - 0.06 if kind == "polo" else 0.0)
	vel.y -= 9.8 * dt
	pos += vel * dt
	if pos.y < gy:
		pos.y = gy
		if kind == "polo":
			vel = Vector3(vel.x * exp(-dt * 3.0), 0.0, vel.z * exp(-dt * 3.0))
			if absf(q[1].y) > 3.0:
				vel.y = absf(q[1].y) * 0.25
		else:
			var e := 0.35 if kind in ["hoquei", "lacrosse"] else (0.72 if kind in ["basquete", "3x3"] else 0.56)
			if vel.y < -2.0:
				var k := 0.94 if kind in ["basquete", "3x3"] else 0.84
				vel.x *= k
				vel.z *= k
			vel.y = -vel.y * e if vel.y < -1.0 else 0.0
			var fr := {"hoquei": 0.30, "lacrosse": 0.8}.get(kind, 0.25) as float
			vel.x *= exp(-dt * fr)
			vel.z *= exp(-dt * fr)
	q[0] = pos
	q[1] = vel


## Arrasto e efeito da bola no ar (o futebol usa BolaCampo). No handebol e no polo a bola rápida corta o ar com metade do
## arrasto da lenta: o chute forte chega forte e só "morre" no fim.
func _air(pos: Vector3, vel: Vector3, spin: Vector3) -> Vector3:
	var s := vel.length()
	var kd := float(DRAG[kind])
	if kind in ["handebol", "polo"]:
		if _aero.is_empty():
			var b: Dictionary = Bola.K[kind]
			_aero = [Bola.fator(b) * 1.2 * float(b["cd0"]), Bola.fator(b) * 1.2 * float(b["cd1"]), float(b["vc"]), float(b["vw"]) * 1.6]
		var u := smoothstep(float(_aero[2]) - float(_aero[3]), float(_aero[2]) + float(_aero[3]), s)
		kd = lerpf(_aero[0], _aero[1], u)
	return spin.cross(vel) - vel * (s * kd)


## Nome da bola do futebol na tabela de `Bola`.
func tipo_bola() -> String:
	return "futsal" if pitch == "futsal" else "futebol"


## A bola que saiu sem giro serpenteia uns palmos no caminho (ver _sem_giro).
func _balanco(pos: Vector3, vel: Vector3) -> Vector3:
	var x := (pos - (flutua["o"] as Vector3)).dot(flutua["d"])
	if x <= 0.0 or x >= 60.0:
		return Vector3.ZERO
	return (flutua["n"] as Vector3) * (sin(x * float(flutua["k"]) + float(flutua["f"])) * float(flutua["a"]) * smoothstep(0.0, 5.0, x) * smoothstep(9.0, 20.0, vel.length()))


## O chute de peito de pé, batido no meio da bola, sai quase sem giro. A costura solta o ar ora de um lado, ora do outro,
## e a bola serpenteia uns palmos no caminho. O balanço depende só de onde a bola está, então o goleiro lê a bola certa.
func _sem_giro(from: Vector3, to: Vector3, power: float) -> Dictionary:
	var d := Vector3(to.x - from.x, 0, to.z - from.z).normalized()
	var ang := rng.randf_range(-0.6, 0.6)
	return {"o": from, "d": d, "n": d.cross(Vector3.UP) * cos(ang) + Vector3.UP * sin(ang), "a": lerpf(5.0, 10.5, power),
		"k": TAU / rng.randf_range(17.0, 25.0), "f": rng.randf() * TAU}


## Velocidade para a bola sair de `from` e chegar em `to` daqui a T segundos, já com arrasto e efeito.
func _launch_v(from: Vector3, to: Vector3, T: float, spin := Vector3.ZERO) -> Vector3:
	bspin = spin
	T = maxf(T, 0.01)
	if kind == "futebol":
		var saida := BolaCampo.mira(tipo_bola(), from, to, T, spin)
		return saida if flutua.is_empty() else _com_balanco(from, to, T, spin, saida)
	var v := (to - from) / T + Vector3.UP * 4.9 * T
	if not DRAG.has(kind):
		return v
	var n := maxi(4, int(T * 60.0))
	var h := T / n
	for it in 4:
		var p := from
		var u := v
		for i in n:
			u += _air(p, u, spin) * h
			u.y -= 9.8 * h
			p += u * h
		v += (to - p) / T
	return v


## A mira do chute sem giro já conta com o balanço: quem sofre com ele é o goleiro, não a pontaria.
func _com_balanco(from: Vector3, to: Vector3, T: float, spin: Vector3, v: Vector3) -> Vector3:
	var n := maxi(4, ceili(T * 60.0))
	for it in 3:
		var q := [from, v, spin]
		for i in n:
			_advance_ball(q, T / n)
		v += (to - (q[0] as Vector3)) / T
	return v


func _predict() -> void:
	path.clear()
	chase = [null, null]
	chase_time = [INF, INF]
	if own != null:
		return
	var q: Array = [bp, bv, bspin]
	for i in 18:
		path.append(q[0])
		for k in 3:
			_advance_ball(q, 0.05)
	for s in 2:
		var bt := 1e9
		for m: Mover in M[s]:
			if m.data.has("fora") or float(m.data["stun"]) > 0.0 or (m == last and lock > 0.0):
				continue
			if m.data["gk"] and prog(s, bp) > 0.28 and (kind != "futebol" or (m != rcv and prog(s, path[-1]) > 0.20)):
				continue
			var e := _eta(m)
			var score := e.x
			if m == rcv:
				score -= 0.25
				receive_at = path[int(e.y)]
			if score < bt:
				bt = score
				chase[s] = m
				chase_time[s] = e.x
				chase_p[s] = path[int(e.y)]


## Quando (e em que ponto do caminho) o jogador alcança a bola.
func _eta(m: Mover) -> Vector2:
	if kind == "futebol":
		return FootballRead.intercept(self, m)
	var top := float(C["sprint"]) * 0.95
	var hh := reach_h()
	for i in path.size():
		var q: Vector3 = path[i]
		if q.y - (Y_POOL if kind == "polo" else 0.0) > hh:
			continue
		if m.dist(q) - 0.6 < top * (i * 0.15) or i == path.size() - 1:
			return Vector2(i * 0.15 + maxf(0.0, m.dist(q) - 0.6 - top * i * 0.15) / top, i)
	return Vector2(9, path.size() - 1)


func reach_h() -> float:
	return {"pe": 1.50, "mao": 2.35, "taco": 0.8, "agua": 1.35, "rede": 2.4, "braco": 2.3}[C["modo"]]


## É a mesma extensão dos braços que determina o ápice do salto no rebote.
static func standing_reach(m: Mover) -> float:
	return clampf(float(m.a.info.get("spec",{}).get("altura",1.95)) * 1.21, 1.93, 2.74)


func _free_ball(dt: float) -> void:
	var from := bp
	var q: Array = [bp, bv, bspin]
	var vy := bv.y
	_advance_ball(q, dt)
	bp = q[0]
	bv = q[1]
	bspin = q[2] if kind == "futebol" else bspin * exp(-dt * 0.5)

	if vy < -2.5 and bv.y > 0.5:
		if beach_sand != null:
			beach_sand.ball_hit(bp,Vector3(bv.x,vy,bv.z))
		if kind == "polo":
			water.bate(bp, 0.5, 0.2)
		else:
			Sfx.em("quique", bp,clampf(-vy*0.053,0.20,0.78),clampf(1.14+vy*0.022,0.78,1.08))
	if st == "pen":
		_pen_ball(from, dt)
		return
	if st != "jogo":
		_in_net(dt)
		return
	if kind == "futebol" and FootballBlock.intercept(self, from, dt):
		return
	if not shot.is_empty():
		shot["t"] = float(shot["t"]) + dt
		if _keeper_contact(from, dt) or (shot.get("salva", false) and float(shot["t"]) >= float(shot["T"]) - 0.02):
			_save()
			return
		if kind == "futebol" and float(shot.t) > float(shot.T) + 0.35:
			shot = {}
			path_t = 0.0
	if _end_line(from):
		return
	if absf(bp.x) > HW + (float(C.R) if kind == "futebol" else 0.15):
		# Quem cobra com as mãos está fora. O lateral só entrou em jogo
		# quando a trajetória cruzou a linha de fora para dentro.
		if kind == "futebol" and kick.has("feed") and last == kick.m and absf(from.x) > HW and bp.x * bv.x < 0.0:
			return
		if self is Basket and last == kick.get("m") and absf(bp.x) < HW + 0.6 and bp.x * bv.x < 0.0:
			return
		_out_side(bp, int(last.data["s"]) if last != null else 0)
		return
	if not _catchable():
		return
	# bola parada onde ninguém pode pisar (área do goleiro): sai com a defesa
	dead_t = dead_t + dt if bv.length() < 0.6 and bp.y < 0.4 else 0.0
	if dead_t > 2.5:
		dead_t = 0.0
		_restart(0 if bp.z > 0.0 else 1, bp, "tiro" if has_gk and absf(bp.z) > HL * 0.6 else "lateral")
		return
	# domínio
	var spd := bv.length()
	var base_y := Y_POOL if kind == "polo" else 0.0
	if kind == "futebol" and bp.y > 0.55 and shot.is_empty():
		for m: Mover in all:
			if m.dist(bp) < 6.0 and float(m.data["stun"]) <= 0.0 and LanceAlto.tenta(self, m):
				return
	var of := all.size() / 2 if rng.randf() < 0.5 else 0      # nenhum time leva vantagem na bola dividida
	for j in all.size():
		var m: Mover = all[(j + of) % all.size()]
		if m.data.has("fora") or (m == last and lock > 0.0) or float(m.data["stun"]) > 0.0:
			continue
		var d := m.dist(bp)
		var r := 0.62 if m != rcv else 0.95
		if m.data["gk"]:
			if kind=="futebol" and not shot.is_empty():
				continue
			r = 1.0 if shot.is_empty() else 0.0
		if kind == "futebol" and m.data["gk"]:
			if d < 1.0 and _collect(m):
				return
			# Se as mãos não alcançaram, resta o domínio de pés ou peito.
			# Sem captura automática de uma bola veloz que já passou.
			var local := Basis(Vector3.UP,-m.yaw) * (bp-m.p)
			r = 0.32 if local.z < -0.08 else 0.59
			if m.busy() or bp.y - m.y > 1.31 or (spd > 11.0 and d > 0.36):
				continue
		if kind == "futebol" and d<0.72 and bp.y>1.58 and bp.y<2.49 and bv.y<1.2 and _header(m):
			return
		if kind == "futebol" and not m.data["gk"] and spd > 2.0 and (bp - m.p).slide(Vector3.UP).dot(bv - m.v) < 0.0:
			# a bola ainda vem: domina no pé, não a um metro dele; a que vem pelo alto encosta no corpo
			if m == rcv and bp.y < 0.5 and d > 0.62 or bp.y - m.y > 0.55 and d > 0.36 and shot.is_empty():
				continue
		if d > r:
			continue
		var height := reach_h() + (0.2 if m.data["gk"] else 0.0)
		if kind in ["basquete", "3x3"]:
			height = standing_reach(m)
		if bp.y - base_y - m.y > height:
			continue
		if m == rcv or m.data["gk"] or spd < 9.0:
			_take(m)
			return
		# Os bloqueios rápidos do futebol já foram resolvidos ao longo do segmento.
		if kind == "futebol":
			continue
		if int(m.data["roll"]) == shots:
			continue
		m.data["roll"] = shots
		if m.data["s"] == last.data["s"]:
			continue
		# cortar passe ou bloquear chute
		var ch := (0.30 if not shot.is_empty() else (0.55 if not kind in ["basquete", "3x3"] else 0.26)) * (0.75 + 0.35 * action_skill(m, "defesa" if kind in ["basquete", "3x3"] else "desarme"))
		if rng.randf() < ch:
			if spd > 17.0:
				last = m
				lock = 0.25
				var torso := Vector3(m.p.x,clampf(bp.y,0.20,1.32)+m.y,m.p.z)
				var normal := (bp-torso).normalized()
				if normal.is_zero_approx() or normal.dot(bv)>0.0:
					normal = -bv.normalized()
				var relative := bv - m.v
				var impulse := absf(relative.dot(normal))
				var after_impact := relative.slide(normal)*0.58 + normal*(impulse*0.33)
				bv = (m.v+after_impact).limit_length(spd*0.73)
				bspin = normal.cross(relative) * 0.06
				m.contact(-normal*minf(2.0,impulse*0.075),clampf(bp.y/1.65,0.15,1.0),0.24)
				_stat("desvios",int(m.data.s))
				shot = {}
				rcv = null
				Sfx.play("quique", 0.8)
				if m.data["s"] == 0:
					hud.pop("BLOQUEIO!", Hud.TEAL)
			else:
				_take(m)
			return


## Choque da bola com traves e travessão: rebate pela direção do contato.
func _posts(from: Vector3) -> bool:
	var g := signf(bp.z) * HL
	var R := float(C["R"]) + (0.06 if kind == "futebol" else 0.04)
	if absf(bp.z) < HL - 1.0 - (bp - from).length() or absf(from.z) > HL + 0.05 or bv.z * signf(bp.z) < 0.5:
		return false
	var gw := float(C["gw"])
	var y0 := Y_POOL if kind == "polo" else 0.0
	var top := y0 + float(C["gh"])
	for i in 3:
		var a := Vector3(-gw, y0, g) if i == 0 else (Vector3(gw, y0, g) if i == 1 else Vector3(-gw, top, g))
		var b := Vector3(-gw, top, g) if i == 0 else Vector3(gw, top, g)
		var c := Geometry3D.get_closest_points_between_segments(from, bp, a, b)
		var n := c[0] - c[1]
		if n.length() > R:
			continue
		# contato na borda da bola: recua até encostar
		var back := (from - bp).normalized()
		var ax := (b - a).normalized()
		n -= ax * n.dot(ax)
		var need := sqrt(maxf(R * R - n.length_squared(), 0.0))
		n = (n + back * need)
		n -= ax * n.dot(ax)
		n = n.normalized() if n.length() > 1e-4 else back
		bp = c[1] + n * (R + 0.005)
		bv = (bv - n * bv.dot(n) * 1.62) * 0.9
		bspin = Vector3.ZERO
		flutua = {}
		shot = {}
		Sfx.play("trave")
		cam.shake = maxf(cam.shake, 0.25)
		hud.pop("NA TRAVE!", Hud.CORAL)
		hype = 0.9
		path_t = 0.0
		if kind == "futebol" and draw_anim:
			crowd_reaction(bp, 0.78)
			if last != null:
				last.a.feel("frustrado", 0.85, 2.1)
		return true
	return false


## Bola cruzando a linha de fundo: gol, trave ou saída. Devolve true se a jogada mudou.
func _end_line(from: Vector3) -> bool:
	if _posts(from):
		return true
	# A bola inteira precisa cruzar a linha.
	var line := HL + float(C["R"])
	if absf(bp.z) < line or absf(from.z) >= line:
		return false
	var u := (line - absf(from.z)) / maxf(absf(bp.z) - absf(from.z), 1e-4)
	var c := from.lerp(bp, u)
	var gw := float(C["gw"])
	var y := c.y - (Y_POOL if kind == "polo" else 0.0)
	var att := 0 if c.z < 0.0 else 1
	if absf(c.x) < gw and y < float(C["gh"]):
		_goal_in(att)
		return true
	if not shot.is_empty() and int(shot["s"]) == att:
		hud.pop("PRA FORA", Hud.WHITE)
		if att == 0:
			Sfx.aww(0.7)
	if last != null and int(last.data["s"]) != att and kind != "lacrosse":
		_restart(att, Vector3(signf(c.x) * HW, 0, c.z), "escanteio")
	else:
		_restart(1 - att, c, "tiro")
	return true


## A bola solta pode ser dominada agora?
func _catchable() -> bool:
	return true


## Só o passe do adversário pode ser agarrado. No recuo do colega,
## o domínio continua nos pés e o adversário pode pressionar.
func _collect(m: Mover) -> bool:
	var s: int = m.data.s
	if last==null or last.data.s==s or m.busy() or not pend.is_empty():
		return false
	if not _box(bp,goal_of(1-s).z):
		return false
	var local := Basis(Vector3.UP,-m.yaw)*(bp-m.p)
	var height := float(m.a.info.get("spec",{}).get("altura",1.86))
	if not Keeper.can_collect(local,bv.length(),height,rain):
		return false
	_hold_ball(m)
	_stat("interceptacoes_gk",s)
	Sfx.em("quique",bp,0.41,0.76)
	if s==0:
		hud.pop("SAIU BEM!",Hud.TEAL)
	return true


func _hold_ball(m: Mover) -> void:
	var local := Basis(Vector3.UP,-m.yaw)*(bp-m.p)
	var scale := maxf(0.7,m.a.hip_h/0.95)
	m.release()
	m.v = Vector3.ZERO
	m.go(m.p)
	m.data["caught"] = true
	var h := local.y/scale
	if h>2.13 and not m.air():
		m.leap(minf(0.31,h-2.13),0.19)
	m.act(Keeper.hold_pose(h,local.x/scale))
	gain(m)


func _take(m: Mover) -> void:
	if kind == "futebol" and m == rcv and DominaAlto.escapa(self, m):
		return
	if m.data["s"] == 0 and last != null and last.data["s"] == 1:
		hud.pop("ROUBOU!" if shot.is_empty() else "SEGUROU!", Hud.TEAL)
	Sfx.play("quique", 0.25)
	gain(m)


const HEADING := [
	[0.0, {"hip":Vector3(0,0.90,0),"spine":Vector3(-13,4,0),"head":Vector3(3,-4,0),"hl":Vector3(0.51,1.21,0.26),"hr":Vector3(-0.51,1.18,0.13),"fl":Vector3(0.15,0.15,-0.07),"fr":Vector3(-0.18,0.17,-0.26)}],
	[0.13, {"hip":Vector3(0,0.94,0),"spine":Vector3(13,-2,0),"head":Vector3(10,2,0),"hl":Vector3(0.58,1.13,0.03),"hr":Vector3(-0.55,1.12,-0.16),"fl":Vector3(0.16,0.22,-0.23),"fr":Vector3(-0.18,0.18,-0.21)}],
	[0.39, {"hip":Vector3(0,0.78,0),"spine":Vector3(27,-4,0),"head":Vector3(-14,5,0),"hl":Vector3(0.42,0.84,0.11),"hr":Vector3(-0.37,0.95,0.21),"fl":Vector3(0.15,0.09,0.26),"fr":Vector3(-0.16,0.09,-0.18)}]
]


func _header(m: Mover) -> bool:
	if m.data["gk"] or bp.y < 1.35:
		return false
	var s: int = m.data["s"]
	var d := m.dist(goal_of(s))
	if d > 13.0 or m == last:
		return false
	if m == ctl and not Ctl.held("x") and not Ctl.bot_on:
		return false
	var height := float(m.a.info.get("spec",{}).get("altura",1.76))
	var lift := clampf(bp.y-height+0.04,0.045,0.56)
	if bp.y > height + lift + 0.19 or not pend.is_empty() or m.air():
		return false
	var apex := maxf(0.13,sqrt(2.0*lift/9.8))
	m.leap(lift, apex)
	m.data["apex"] = apex
	m.data["header_from"] = bp
	m.data["header_time"] = t
	m.act(HEADING,0.0,-1.0,null,0.13,0.13/apex)
	_stat("cabecadas",s)
	gain(m)
	_shoot(m, _wdir().x if m == ctl else rng.randf_range(-1, 1), 0.35, true)
	return true


## O mesmo perfil de teto, laterais e fundo usado em _goal. A bola entra no pano, os fios cedem e seguram: quanto mais
## fundo, mais força. A volta é lenta, porque a malha gasta a energia, e a bola escorrega pela rede até o chão.
func _in_net(dt := 1.0 / 60.0) -> void:
	if absf(bp.z) < HL:
		return
	var z := signf(bp.z)
	var foot := Vector3(0, Y_POOL if kind == "polo" else 0.0, z * HL)
	var gw := float(C["gw"])
	var gh := float(C["gh"])
	var gd := float(C["gd"])
	var end := foot + Vector3(0, 0.03, z * gd)
	var sx := signf(bp.x)
	if kind == "lacrosse":
		_net_plane(end, Vector3(-sx, 0, -z * gw / gd), dt)
		_net_plane(end, Vector3(0, -1, -z * (gh - 0.03) / gd), dt)
	else:
		_net_plane(foot + Vector3.RIGHT * sx * gw, Vector3.LEFT * sx, dt)
		var pf := _rede_perfil()
		_net_plane(foot + Vector3.UP * gh, Vector3(0, -1, -z * (1.0 - pf.y) * gh / (pf.x * gd)), dt)
		_net_plane(end, Vector3(0, -(1.0 - pf.x) * gd / (pf.y * gh - 0.03), -z), dt)
	bp.y = maxf(bp.y, foot.y + float(C["R"]) - (0.06 if kind == "polo" else 0.0))


func _net_plane(point: Vector3, inward: Vector3, dt: float) -> void:
	if inward.is_zero_approx():
		return
	var n := inward.normalized()
	var depth := float(C["R"]) - (bp - point).dot(n)
	if depth <= 0.0:
		return
	var limit := float(C["gd"]) * 0.21
	var vn := bv.dot(n)                 # negativo: ainda empurra a rede para fora
	var stiff := 420.0 * (1.0 + pow(depth / limit, 2.0) * 3.0)
	var a := stiff * depth
	if vn < 0.0:
		a -= 20.0 * vn
	else:
		a = a * 0.22 - 9.0 * vn         # quase toda a energia fica nos nós
	vn += maxf(a, -vn / dt) * dt
	vn = minf(vn, 2.6)
	if depth > limit:
		bp += n * (depth - limit)
		vn = maxf(vn, 0.0)
	# a bola fica no bolso que ela mesma fez: atrito dos fios no que sobra da velocidade
	var slide := bv - n * bv.dot(n)
	slide = slide.move_toward(Vector3.ZERO, 0.55 * absf(a) * dt) * exp(-dt * 5.0)
	bv = slide + n * vn
	bspin *= exp(-dt * 14.0)


func _goal_in(s: int) -> void:
	pts[s] += 1
	if ginga != null:
		ginga.gol(s)
	st = "gol"
	st_t = 0.0
	shot["s"] = s
	# Só depois de cruzar a linha o artilheiro assume a comemoração.
	# Até aqui o último toque decide escanteio ou tiro de meta.
	if shot.has("scorer") and shot.scorer.data.s == s:
		last = shot.scorer
	rcv = null
	pend = {}
	var auto: bool = last != null and last.data["s"] != s
	var who_p: Dictionary = last.a.info if last != null else P()
	note("gol %d (%d a %d)" % [s, pts[0], pts[1]])
	arte.gol(s, who_p, _clock().get_slice(":", 0).lstrip("0") + "'", maxf(_pico, bv.length()), auto)
	hud.say("GOL!", "%s · %s" % ["Contra" if auto else str(who_p.get("sobrenome", "")), name_of(P() if s == 0 else foe_p())], Hud.GOLD if s == 0 else Hud.CORAL, 2.8)
	if placas != null:
		var dono: Dictionary = P() if s == 0 else foe_p()
		var txt := str(who_p.get("sobrenome", "")).to_upper()
		placas.mostra(["GOL!", {"cod": str(dono["pais"]), "txt": "%d x %d" % [pts[s], pts[1 - s]]}, "CONTRA" if auto or txt == "" else txt, "GOL!"], Brand.GOLD, Brand.INK, 9.0)
	Sfx.play("rede")
	if s == 0:
		cheer(1.0)
	else:
		Sfx.aww(0.8)
		hype = maxf(hype, 0.7)
		cine.moment(1.0)             # o gol do rival também passa de novo
	crowd_reaction(bp, 1.0 if s == 0 else 0.68, s, true)
	for m: Mover in all:
		m.a.feel("euforia" if int(m.data["s"]) == s else "frustrado", 1.0, 3.0)
	if last != null and not auto and kind != "polo":
		exchange(last, M[s], st, [["Que passe!", "Vi teu giro!"], ["Vamos!", "Até o fim!"], ["Valeu!", "Belo gol!"]])
		last.go(last.p)
		last.face = last.p + Vector3(3.2, 0, 5.4)
		last.clip("comemorar_pulo", {"blend": 0.2, "loop": false}, 2.0)
	if pts[0] != pts[1] and (golden or tm >= T_all):
		after(1.6, func() -> void:
			if st == "gol" and not Impedimento.pende(self, s):
				_end())


# ------------------------------------------------------------------ passes e chutes

func skill(m: Mover) -> float:
	return clampf(lv() if m.data["s"] == 1 else float(P()["forca"]) + 0.12, 0.1, 1.1)


## Conserva a força da seleção e a dificuldade da rodada. Quem executa
## a ação traz seu desvio em relação à própria média. Sem o atributo,
## vale exatamente a leitura anterior, inclusive nos esportes de taco.
func action_skill(m: Mover, action: String) -> float:
	var base := skill(m)
	if m.a != null and m.a.info.get("atr", {}).has(action):
		var p := m.a.info
		var center := float(p["forca"])
		# A nota bruta da posição inclui a especialização do goleiro.
		# Só a diferença entre goleiros deve mudar o alcance da defesa.
		if action == "goleiro" and p.get("funcao", "") == "goleiro":
			center = minf(1.0, center + float(Atributos.FUNCOES.goleiro.goleiro))
		base += clampf((Atributos.v(p, action) - center) * 0.85, -0.18, 0.18)
	if ginga != null:
		base += ginga.bonus(int(m.data["s"]), action)
	return clampf(base, 0.1, 1.1 if ginga == null else 1.22)


## Solta a bola no tempo certo do movimento.
func _release(m: Mover, to: Vector3, tipo: String, f: Callable) -> void:
	if not pend.is_empty():
		return
	if ginga != null and tipo == "passe" and not _throwing() and not m.data["gk"] and fixo <= 0.0 and DribleCampo.de_costas(m, to) \
			and (m == ctl and not Ctl.bot_on or rng.randf() < 0.30):
		DribleCampo.calcanhar(self, m, f)
		return
	# O Mover gira pelo arco curto durante a preparação. A captura de
	# corpo inteiro usa a orientação de entrada para ajustar o apoio.
	m.face = to
	var tt := 0.12
	if tipo in ["lancamento","rolada"]:
		m.act(Keeper.delivery(tipo=="lancamento"))
		pend = {"t":0.32,"f":f,"m":m,"tipo":tipo}
		return
	if _throwing():
		m.act(THROW, 0.0, -1.0, null, 0.35, 1.0)
		pend = {"t": 0.17, "f": f, "m": m, "tipo": "lateral"}
		return
	match str(C["modo"]):
		"pe":
			if tipo == "cabeca":
				tt = float(m.data.apex)
			elif tipo == "alto":
				tt = float((m.data["alto_lance"] as Dictionary)["tt"])
			else:
				var bate := PeNaBola.comeca(self, m, to, tipo, _corrida(m))
				bate["f"] = f
				bate["m"] = m
				pend = bate
				return
		"mao":
			if tipo == "chute":
				m.leap(0.42, 0.26)
				tt = 0.29
				# arremesso em suspensão: soltura em 0,35 da trilha, no mesmo instante e com a mesma duração de antes
				m.act(Plays.HAND_SHOT, 0.35 - tt * 1.1, 0.35 - tt * 1.1 + 0.79, null, 0.35, 1.1)
			elif kind in ["basquete", "3x3"]:
				tt = 0.20                 # o gesto gravado entra em Basket._pass
			else:
				tt = 0.15
				m.act(Plays.HAND_PASS, 0.35 - tt * 1.25, 0.35 - tt * 1.25 + 0.44, null, 0.35, 1.25)
		"braco":
			if tipo == "chute":
				m.clip("chute", {"from": 0.5, "speed": 1.3, "blend": 0.09, "loop": false}, 0.7)
				tt = 0.23
			elif kind == "flag":
				m.clip("passe_futebol_am", {"from": 0.42, "speed": 1.6, "blend": 0.08, "loop": false}, 0.6)
				tt = 0.29
			else:
				var l := (Basis(Vector3.UP, m.yaw).inverse() * (to - m.p)).x
				m.act(Rugby.PASS_E if l > 0.0 else Rugby.PASS_D, 0.0, -1.0, null, 0.35, 1.2)
				tt = 0.16
		"taco", "rede":
			m.data["sw"] = 0.0
			tt = 0.13 if tipo == "passe" else 0.2
		"agua":
			m.data["sw"] = 0.0
			tt = 0.16 if tipo == "passe" else 0.24
	pend = {"t": tt, "f": f, "m": m, "tipo": tipo}


## Nos passes altos de campo, manter a velocidade horizontal de um toque
## curto por todo o campo faria a bola subir dezenas de metros. Limite o
## tempo do arco e a velocidade de saída. A bola pode cair antes de chegar a um alvo distante.
func _field_lob(from: Vector3, to: Vector3, travel: float, throw_in: bool, spin := Vector3.ZERO) -> Vector3:
	var hockey := kind == "hoquei"
	var max_time := 2.10 if throw_in else (2.65 if hockey else 3.05)
	var max_speed := 18.5 if throw_in else (33.0 if hockey else 34.0)
	return _launch_v(from, to, clampf(travel, 0.14, max_time), spin).limit_length(max_speed)


## x é a velocidade de saída, y é a duração com atrito de rolamento.
static func ground_pass(d: float, through: bool, fr := 0.42) -> Vector2:
	# passe curto chega manso no pé; o longo chega firme para não ser cortado
	var end := (6.6 if through else 4.2) + 2.6 * smoothstep(4.0, 17.0, d)
	var start := clampf(BolaCampo.saida(d, end, fr), 6.4, 28.0)
	return Vector2(start, BolaCampo.demora(d, start, fr))


func _pass(m: Mover, r: Mover, lob := false) -> void:
	var gk: bool = m.data["gk"]
	var through: bool = kind == "futebol" and not gk and fixo <= 0.0 and (m == ctl and _enfia or m.data.has("enfiada"))
	m.data.erase("enfiada")
	# passe carregado sai mais firme; com o botão de jeito, é a batida seca no pé do companheiro
	var firme := 1.0
	if kind == "futebol" and m == ctl and not Ctl.bot_on:
		firme = lerpf(0.95, 1.14, maxf(passe_forca, 0.25)) * (1.20 if Ctl.jeito() and not through and not lob else 1.0)
	passe_forca = -1.0
	var floor_ball := false
	if self is Basket and not lob and fixo <= 0.0 and m.dist(r.p) > 2.1:
		var guarded := _lane(m,r.p) < 1.24 and _pressure(r) < 0.47
		floor_ball = _picado() if m==ctl else (guarded and m.dist(r.p)<7.6)
	var throw_in := _throwing()
	var keeper_ball: bool = kind=="futebol" and gk and m.data.get("caught",false)
	var delivery := ("lancamento" if lob else "rolada") if keeper_ball else "passe"
	_release(m, r.p, delivery, func() -> void:
		_stat("passes", m.data["s"])
		m.data["deu_a"] = r.a        # o corpo, não o Mover: dois Movers que se guardam nunca saem da memória
		m.data["deu_t"] = t
		var d := m.dist(r.p)
		var spd := float(C["passe"]) * (0.80 + 0.25 * clampf(d / 25.0, 0.0, 1.0))
		var uses_foot := kind == "futebol" and not throw_in and not keeper_ball
		var passing := action_skill(m, "passe")
		var weak := BallStyle.weak(m, str(m.data.get("pe_toque", "")), passing) if uses_foot else 0.0
		var pace := BallStyle.pace(m) * (1.0 - weak * 0.065) if uses_foot or C.modo == "mao" else 1.0
		if lob:
			spd = maxf(7.0, float(C["passe"]) * 0.68)
		spd *= pace
		var T := d / spd
		if floor_ball:
			T = clampf(0.23+d/16.0,0.40,0.88)
		var to := r.p + r.v * T * 0.85
		if kind == "futebol":
			var air_speed := 12.0 if throw_in else (15.4 if keeper_ball and lob else (spd if lob else 0.0))
			to = FootballRead.pass_target(self, m, r, air_speed, through)
			if lob and not gk and not throw_in and absf(m.p.x)>0.48*HW and _box(to,dz(m.data.s)*HL):
				_stat("cruzamentos", m.data.s)
		if through:
			# Quem soltou a bola continua a corrida para oferecer a devolução.
			spd *= 1.12
			m.data["run"] = 1.7
			r.data["run"] = 1.4
			_stat("profundidade", int(m.data["s"]))
		to.x = clampf(to.x, -HW + 1.0, HW - 1.0)
		to.z = clampf(to.z, -HL + 1.0, HL - 1.0)
		var e := (0.25 + d * 0.022) * (1.35 - 0.7 * passing) * (1.5 if lob else 1.0)
		if uses_foot or C.modo == "mao":
			e *= 1.0 + 0.26 * weak + BallStyle.strain(m, to, passing)
		if tat.serve():
			e *= 1.20 + 0.85 * _pressure(m)          # apertado, o passe sai pior
			if kind == "futebol" and pitch == "campo" and m != ctl:
				e *= 1.45                            # em campo grande o passe longo também escapa
		to += Vector3(rng.randfn(0, e), 0, rng.randfn(0, e))
		if kind == "futebol" and fixo > 0.0:
			to.x = clampf(to.x, -HW + 0.7, HW - 0.7)
			to.z = clampf(to.z, -HL + 0.7, HL - 0.7)
		elif tat.serve() and rng.randf() < 0.75:
			to.x = clampf(to.x, -HW + 0.7, HW - 0.7)     # perto da linha quem passa tira a força
		var ground: bool = C["modo"] in ["pe", "taco"] and not lob and not throw_in
		if throw_in:
			spd = minf(spd, 12.0)
		var from := bp
		if throw_in:
			from = Restart.throw_position(m, 0.0)
			bp = from
		elif keeper_ball:
			# O ponto físico não depende da câmera, dos ossos nem da frequência de desenho.
			from = m.p+Basis(Vector3.UP,m.yaw)*Vector3(-0.19,1.93 if lob else 0.13,0.70)
			bp = from
			_stat("lancamentos_gk" if lob else "roladas_gk",int(m.data.s))
		var dd := Vector3(to.x - from.x, 0, to.z - from.z)
		T = dd.length() / spd
		if ground:
			bspin = Vector3.ZERO
			bv = dd.normalized() * spd * 1.08
			bv.y = 0.6
			if kind == "futebol":
				bv = dd.normalized() * minf(ground_pass(dd.length(), through, turf_drag).x * firme * pace, 29.0)
				bspin = BolaCampo.rolando(bv, float(C["R"]))
		else:
			var y1 := {"mao": 1.35, "agua": 0.5, "rede": 1.6, "braco": 1.25}.get(C["modo"], 0.6) as float
			var target := Vector3(to.x, y1, to.z)
			if floor_ball:
				bspin = Vector3.ZERO
				var duration := clampf(0.23+dd.length()/16.0,0.40,0.88)
				bv = (self as Basket).floor_velocity(from,target,duration)
				_stat("picados",int(m.data["s"]))
				if m == ctl:
					hud.pop("PASSE PICADO",Hud.TEAL)
			elif kind in ["hoquei", "futebol"]:
				bv = _field_lob(from, target, maxf(0.48,dd.length()/15.4) if keeper_ball else T, throw_in or keeper_ball, _efeito_passe(m, dd, throw_in, keeper_ball))
			else:
				bv = _launch_v(from, target, T)
		if keeper_ball and not lob:
			bv.y = -0.45
		_let_go(m)
		rcv = r
		receive_at = to
		# tabela: quem passa sai correndo para receber de volta
		if not gk and kind == "futebol" and pitch == "campo" and not tat.plans.is_empty():
			if not lob and not throw_in and not through and fixo <= 0.0:
				tat.plans[int(m.data.s)].lines.follow_pass(self, m, r, d)
		elif not gk and rng.randf() < (0.5 if not tat.serve() or tat.modo != "arma" else 0.14):
			m.data["run"] = 1.7 if not tat.serve() else 1.4
		if m.data["s"] == 0:
			ctl = r
		Sfx.play({"pe": "vento_passa" if throw_in or keeper_ball else "chute", "mao": "vento_passa", "taco": "taco", "agua": "vento_passa", "rede": "vento_passa", "braco": "vento_passa"}[C["modo"]], 0.45 if not gk else 0.7))


## Giro do passe pelo alto (rad/s). A bola batida por baixo gira para trás e freia no quique. O cruzamento e o passe longo com a
## parte de dentro do pé ainda curvam para o lado oposto ao do pé que bateu.
func _efeito_passe(m: Mover, dd: Vector3, throw_in: bool, das_maos: bool) -> Vector3:
	if kind != "futebol":
		return Vector3.ZERO
	var tras := -Vector3.UP.cross(dd.normalized())
	if throw_in:
		return tras * 9.0
	var longe := smoothstep(12.0, 38.0, dd.length())
	if das_maos:
		return tras * 16.0
	var esq: bool = m.data.get("pe_toque", "") == "pe_e"
	return tras * lerpf(24.0, 38.0, longe) + Vector3.UP * (-1.0 if esq else 1.0) * lerpf(8.0, 34.0, longe)


func _let_go(m: Mover) -> void:
	if kind == "futebol" and fixo > 0.0:
		safe = minf(safe, 0.18)
	m.data.erase("caught")
	Impedimento.marca(self, m)
	own = null
	last = m
	lock = 0.45
	shots += 1
	path_t = 0.0
	charge = -1.0


## aim -1..1 no canto do gol; pw 0..1 força e altura.
## alto: voleio, tesoura ou bicicleta (LanceAlto), com a bola batida no ar.
func _shoot(m: Mover, aim: float, pw: float, head := false, alto := "") -> void:
	var s: int = m.data["s"]
	var g := goal_of(s)
	var keeper_out := false
	if kind == "futebol" and not head and alto == "" and m != ctl and not M[1-s].is_empty():
		var keeper: Mover = M[1-s][0]
		keeper_out = keeper.dist(g) > 4.2 and m.dist(g) > 10.0 and m.dist(g) < 24.0 and action_skill(m, "visao")>0.55
	var chip := kind == "futebol" and not head and alto == "" and (keeper_out or m==ctl and (high_arc or Ctl.perfil() and Ctl.held("b")))
	var placed := kind == "futebol" and not head and alto == "" and not chip and m == ctl and not Ctl.bot_on and Ctl.jeito()
	var low := kind == "futebol" and not head and alto == "" and not chip and not placed and m==ctl and Ctl.held("g") and not Ctl.bot_on
	high_arc = false
	_release(m, g, "cabeca" if head else ("chute" if alto == "" else "alto"), func() -> void:
		var gw := float(C["gw"])
		var gh := float(C["gh"])
		var by := Y_POOL if kind == "polo" else 0.0
		var d := m.dist(g)
		var pr := _pressure(m)
		var sk := action_skill(m, "cabeceio" if head else "finalizacao")
		var weak := BallStyle.weak(m, str(m.data.get("pe_toque", "")), sk) if kind == "futebol" and not head and alto == "" else 0.0
		var err := (0.10 + d * 0.030 + 0.35 * pr) * (1.45 - 0.8 * sk) * (1.0 if m != ctl else byd(0.6, 0.85, 1.05)) * clampf(gw / 2.0, 0.55, 1.35)
		if kind in ["futebol", "handebol"] and not head and alto == "":
			err *= 1.0 + 0.35 * weak + BallStyle.strain(m, g, sk)
		if alto != "":
			err *= {"voleio": 1.12, "tesoura": 1.24, "bicicleta": 1.42}[alto] as float
		if placed:
			err *= 0.66
			pw = clampf(pw * 0.85, 0.18, 0.84)
			_stat("colocados", s)
		var to := Vector3(aim * (gw - 0.28) + rng.randfn(0, err), by + maxf(0.12, lerpf(0.15, gh * 1.08, pow(pw, 1.25)) + rng.randfn(0, err * 0.40)), g.z)
		var spd := float(C["chute"]) * (0.62 + 0.38 * pw) * (0.6 if head else (0.84 if alto == "bicicleta" else 1.0)) * float(m.a.fitness().power)
		spd *= 1.0 - 0.12 * weak
		var from := bp
		var T := from.distance_to(to) / spd
		# chute colocado sai com curva de fora para dentro; no futebol o efeito é maior
		var bend := -signf(aim) * dz(s) * absf(aim) * (1.0 - pw * 0.6) * ({"futebol": 0.42, "handebol": 0.16, "polo": 0.10}.get(kind, 0.05) as float) * (0.0 if head else 1.0)
		if chip:
			# Arco para encobrir o goleiro adiantado. Mesmo plano de defesa
			# das demais finalizações e risco de cobrir também a trave.
			T = maxf(T,clampf(0.95+0.019*d+pw*0.40,1.1,1.93))
			to.y = gh*(0.27 + 0.86*pw)+rng.randfn(0.0,err*0.23)
			bend *= 0.22
			_stat("coberturas",s)
		elif low:
			T *= 0.90
			to.y = maxf(float(C["R"])+0.04,0.17+pw*0.32+rng.randfn(0.0,err*0.13))
			bend *= 0.32
			_stat("rasteiros",s)
		elif placed:
			T *= 1.15
			bend *= 1.85
		# Uma tentativa do próprio campo pode ficar curta. Não acelera
		# indefinidamente para chegar ao gol do outro lado do estádio.
		if kind == "futebol":
			T = clampf(T, 0.08, 3.05)
		flutua = {}
		if kind == "futebol" and alto == "" and not (head or chip or placed or low) and pw > 0.60 and d > 14.0 and absf(aim) < 0.75 and rng.randf() < 0.25 + 0.55 * sk:
			flutua = _sem_giro(from, to, pw)
			bend *= 0.12
			_stat("sem_giro", s)
		var efeito := Vector3(0, bend, 0)
		if kind == "futebol":
			# giro de verdade, em rad/s: a cobrança colocada passa de 10 voltas por segundo e a cavadinha sai girando para trás
			efeito *= 148.0
			efeito.y = clampf(efeito.y, -84.0, 84.0)
			if chip:
				efeito -= Vector3.UP.cross((to - from).normalized()) * 42.0
			elif not low and not head and flutua.is_empty():
				efeito -= Vector3.UP.cross((to - from).normalized()) * lerpf(20.0, 7.0, pw)
		bv = _launch_v(from, to, T, efeito)
		if kind == "futebol":
			bv = bv.limit_length(34.0)
		_let_go(m)
		rcv = null
		shot = {"s": s, "T": T, "t": 0.0, "to": to}
		stats["chutes"][s] += 1
		_keeper_read(1 - s, to, T, d)
		Sfx.play({"pe": "chute", "mao": "vento_passa", "taco": "taco", "agua": "vento_passa", "rede": "vento_passa", "braco": "vento_passa"}[C["modo"]], 0.95)
		cam.shake = maxf(cam.shake, 0.10)
		hype = maxf(hype, 0.75)
		note("chute %d de %.0f m" % [s, d]))


## Um desvio muda a leitura, sem cancelar o salto de quem já saiu do chão.
func _read_deflection(side: int, previous: Dictionary, shooter: Mover) -> void:
	var goal := goal_of(1 - side)
	var gk: Mover = M[side][0]
	if bv.z * signf(goal.z) < 1.0:
		return
	var eta := (goal.z - bp.z) / bv.z
	if eta <= 0.0 or eta > 2.0 or absf(bp.x + bv.x * eta) > float(C.gw) + 1.0:
		return
	shot = {"s": 1 - side, "T": eta, "t": 0.0, "to": bp + bv * eta}
	var target: Vector3 = previous.to
	if absf(target.x) < float(C.gw) and target.y < float(C.gh):
		shot["scorer"] = previous.get("scorer", shooter)
	if previous.get("read", {}).get("moving", false) and gk.freeze:
		# A luva continua o salto já iniciado no mesmo relógio. Um novo
		# rumo da bola não dá direito a uma segunda impulsão.
		shot["read"] = previous.read
		shot["gk"] = side
		shot.t = previous.t
		shot.T += float(previous.t)
	elif (bp.z - gk.p.z) * dz(side) > 0.0:
		_read_football(side)


## Integra o mesmo voo da partida até o plano das mãos. A curva, a
## altura, o deslocamento anterior e o tempo até a bola chegar entram na
## leitura. Não se sorteia gol ou defesa no momento do chute.
func _read_football(s: int, guess := 2) -> void:
	var gk: Mover = M[s][0]
	if float(gk.data.get("stun", 0.0)) > 0.0 or gk.freeze:
		return
	var face := Vector3(bp.x - gk.p.x, 0, bp.z - gk.p.z).normalized()
	if face.z * dz(s) <= 0.0:
		return
	var left := Vector3.UP.cross(face)
	var origin := gk.p + face * 0.30
	var q := [bp, bv, bspin]
	var eta := 0.0
	var pos := bp
	var step := 1.0 / 60.0
	var before := (bp - origin).dot(face)
	for i in mini(180, ceili(float(shot["T"]) / step) + 6):
		_advance_ball(q, step)
		var next: Vector3 = q[0]
		var after := (next - origin).dot(face)
		if after <= 0.0 and before > 0.0:
			var weight := before / (before - after)
			pos = pos.lerp(next, weight)
			eta = (float(i) + weight) * step
			break
		before = after
		pos = next
	if eta <= 0.0 or absf(pos.z) > HL + 0.05 or pos.y > 3.0:
		return
	var side := (pos - origin).dot(left)
	var ability := clampf(action_skill(gk, "goleiro") * (byd(1.15, 1.0, 0.88) if s == 0 else 1.0), 0.0, 1.0)
	# Um defensor na linha do chute encobre os primeiros metros da trajetória.
	var screen := 0.0
	if guess == 2:
		for player: Mover in M[s]:
			if player == gk or player.data.has("fora"):
				continue
			var ahead := (player.p - origin).dot(face)
			if ahead > 1.0 and ahead < (bp - origin).dot(face) - 0.8:
				var width := absf((player.p - origin).dot(left))
				screen = maxf(screen, 1.0 - smoothstep(0.20, 0.68, width))
	# canto e altura são mais difíceis de ler do que a bola em cima do corpo
	var sigma := lerpf(0.27, 0.075, ability) + 0.055 * minf(absf(side), 3.0) * lerpf(1.0, 0.35, smoothstep(0.55, 1.0, eta)) + 0.0005 * absf(bspin.y) + 0.085 * screen
	var error := Vector2(rng.randfn(0, sigma), rng.randfn(0, sigma * 0.67))
	if guess != 2:
		guess *= int(signf(face.z))
	var scale := clampf(gk.a.hip_h / 0.95, 0.86, 1.16)
	var reach := clampf(0.55 * scale + 0.45 * float(gk.a.fitness().reach), 0.90, 1.11)
	var aim := Keeper.aim(side, pos.y, maxf(eta - 0.065 * screen, 0.0), ability, gk.v.dot(left), error, guess, reach)
	aim.z += 0.065 * screen
	shot["gk"] = s
	shot["read"] = {"aim": aim, "origin": origin, "look": face, "eta": eta,
		"start": maxf(aim.z, eta - 0.40), "moving": false, "scale": scale,
		"pose": Plays.dive(aim.x / scale, aim.y / scale, 0.30 / scale)}
	gk.face = gk.p + face * 5.0
	gk.v = Vector3.ZERO
	gk.go(gk.p)


func _keeper_contact(from: Vector3, dt: float) -> bool:
	if not shot.has("read"):
		return false
	var plan: Dictionary = shot["read"]
	var now := float(shot["t"])
	if now >= float(plan["start"]) and not plan["moving"]:
		plan["moving"] = true
		var gk: Mover = M[int(shot["gk"])][0]
		var rate := clampf(0.35 / maxf(float(plan["eta"]) - now + dt, 0.12), 0.7, 2.45)
		plan["started"] = now - dt
		plan["rate"] = rate
		gk.act(plan.pose, 0.0, 1.3, null, 0.35, rate)
		gk.freeze = true
	var hit := Keeper.contact(from, bp, plan, now, dt)
	if not hit.is_finite():
		return false
	bp = hit
	return true


## Outras modalidades têm alcance e equipamento próprios.
func _keeper_read(s: int, to: Vector3, T: float, d: float) -> void:
	if kind == "futebol":
		if st != "pen":
			_read_football(s)
		return
	var gk: Mover = M[s][0]
	var by := Y_POOL if kind == "polo" else 0.0
	var gw := float(C["gw"])
	var y := to.y - by
	if absf(to.x) > gw + 0.4 or y > float(C["gh"]) + 0.5:
		return
	var lat := absf(to.x - gk.p.x)
	var need := 0.16 + maxf(0.0, lat - 0.45) / (5.2 if kind != "polo" else 3.6) + maxf(0.0, y - 1.7) * 0.10
	# o goleiro do hóquei fecha o gol com caneleiras e luvas grandes: precisa de menos tempo
	if kind == "hoquei":
		need -= 0.13
	var pr := smoothstep(-0.16, 0.24, T - need) * (0.52 + 0.34 * action_skill(gk, "goleiro")) + (0.10 if lat < 0.35 else 0.0)
	if s == 0:
		pr *= byd(1.12, 1.0, 0.9)
	if golden and tm > T_all + 40.0:
		pr *= 0.45
	pr *= {"handebol": 0.62, "polo": 0.72, "lacrosse": 0.80, "hoquei": 0.98, "futebol": 1.0}[kind] as float
	shot["salva"] = rng.randf() < pr and absf(to.x) < gw + 0.1 and y < float(C["gh"]) + 0.1
	shot["gk"] = s
	shot["d"] = d
	var side := to.x - gk.p.x
	# lado visto pelo goleiro: +x do corpo dele
	var lx := side * (1.0 if cos(gk.yaw) > 0.0 else -1.0)
	var miss := 1.0 if shot["salva"] else rng.randf_range(0.55, 0.85)
	gk.face = Vector3(gk.p.x, 0, gk.p.z - dz(1 - s) * 5.0)
	if kind == "polo":
		gk.data["salto"] = [0.0, clampf(lx * miss, -1.6, 1.6), clampf(y, 0.3, 1.1), maxf(T, 0.18)]
		return
	gk.act(Plays.dive(clampf(lx * miss, -3.4, 3.4), y), 0.0, 1.3, null, 0.35, clampf(0.35 / maxf(T, 0.12), 0.5, 2.2))
	gk.freeze = true


func _save() -> void:
	var gk: Mover = M[int(shot["gk"])][0]
	var s: int = gk.data["s"]
	stats["defesas"][s] += 1
	if kind == "futebol" and cine != null:
		# O lance fica para o intervalo. Uma bola viva nunca para para o replay.
		cine.moment(0.86, gk.a, "save")
	Sfx.play("quique", 0.9)
	cam.shake = maxf(cam.shake, 0.18)
	hud.pop("DEFENDEU!", Hud.TEAL if s == 0 else Hud.WHITE)
	hype = maxf(hype, 0.8)
	if s == 1:
		Sfx.aww(0.6)
	if kind == "futebol" and draw_anim:
		crowd_reaction(bp, 0.65 if s == 0 else 0.43, s)
		gk.a.feel("feliz", 0.63, 1.3)
		if last != null and last.data.s != s:
			last.a.feel("frustrado", 0.66, 1.7)
	var hold := false
	var stretch := 0.0
	var palm := false
	if shot.has("read"):
		var aim: Vector3 = shot["read"]["aim"]
		stretch = maxf(smoothstep(0.6, 2.4, absf(aim.x)), smoothstep(1.65, 2.30, bp.y))
		palm = shot.read.get("glove", false)
		var edge := float(shot.read.get("edge", 0.0))
		if palm:
			stretch = maxf(stretch, edge * 0.64)
		hold = palm and stretch < 0.26 and bv.length() < 15.5 + 5.5 * action_skill(gk, "goleiro") - 2.7 * rain
	else:
		hold = rng.randf() < (0.35 if kind != "hoquei" else 0.1)
	last = gk
	lock = 0.6
	flutua = {}
	var to: Vector3 = shot["to"]
	shot = {}
	if hold:
		if kind == "futebol":
			_hold_ball(gk)
			_stat("encaixes", s)
			return
		else:
			gk.release()
		gain(gk)
		return
	if kind == "futebol":
		var incoming := bv
		var side := bp.x - gk.p.x
		if palm and absf(side) < 0.48 and stretch < 0.45:
			side = FootballRead.parry_side(self, gk, side)
		bv = Keeper.parry(bv, side, dz(s), stretch)
		bspin = (bspin * 0.22 + incoming.normalized().cross(bv) * 3.0).limit_length(45.0)
		gk.data["stun"] = 0.28 + 0.48 * stretch
		path_t = 0.0
		_stat("espalmadas", s)
		return
	bv = Vector3(signf(to.x - gk.p.x) * rng.randf_range(3, 8), rng.randf_range(1.5, 4.0), dz(s) * rng.randf_range(2.0, 7.0))
	bp.z = clampf(bp.z, -HL + 0.4, HL - 0.4)
	var gw := float(C["gw"])
	if kind in ["futebol", "handebol", "polo"] and (absf(to.x) > gw * 0.5 or to.y > float(C["gh"]) * 0.7) and rng.randf() < 0.65:
		# espalma pela linha de fundo, por fora da trave
		var sx := signf(to.x) if absf(to.x) > 0.1 else 1.0
		var need := maxf(gw + 0.7 - absf(bp.x), 0.3)
		var vx := rng.randf_range(6.0, 9.0)
		bv = Vector3(sx * vx, rng.randf_range(1.0, 2.6), -dz(s) * clampf((HL - absf(bp.z)) * vx / need * 0.8, 0.6, 5.0))
	gk.data["stun"] = 0.7
	path_t = 0.0


func _pressure(m: Mover) -> float:
	var d := 9.0
	for o: Mover in M[1 - int(m.data["s"])]:
		if not o.data["gk"] and not o.data.has("fora"):
			d = minf(d, o.dist(m.p))
	return 1.0 - smoothstep(0.8, 3.2, d)


## Caminho livre até o ponto: distância do adversário mais perto da linha.
func _lane(m: Mover, to: Vector3) -> float:
	var a := Vector2(m.p.x, m.p.z)
	var b := Vector2(to.x, to.z)
	var best := 9.0
	for o: Mover in M[1 - int(m.data["s"])]:
		if o.data.has("fora"):
			continue
		var q := Vector2(o.p.x, o.p.z)
		if kind in ["futebol", "basquete", "3x3"]:
			# O marcador em corrida pode chegar antes do passe. Projetar
			# só o primeiro trecho, pois o rival ainda pode frear ou virar.
			var flight := clampf((q-a).dot((b-a).normalized())/float(C["passe"]), 0.0,0.52)
			q += Vector2(o.v.x,o.v.z)*flight*0.76
		var u := clampf((q - a).dot(b - a) / maxf((b - a).length_squared(), 0.01), 0.0, 1.0)
		if u > 0.05:
			best = minf(best, q.distance_to(a.lerp(b, u)) + (0.0 if u < 0.97 else 0.4))
	return best


## Melhor companheiro para o passe. dir no mundo (vazio = o robô escolhe).
func _option(m: Mover, dir := Vector3.ZERO, quer := -1.0) -> Array:
	if kind == "futebol" and fixo > 0.0 and kick.get("m") == m and kick.has("support") and dir.is_zero_approx():
		return [kick.support, 1.0]
	var s: int = m.data["s"]
	var best: Mover = null
	var bs := -1e9
	var adiante: Array = []
	for o: Mover in M[s]:
		if o == m or o.data.has("fora") or (o.data["gk"] and dir == Vector3.ZERO and not kind in ["futebol", "hoquei"]) or (o.data["gk"] and dir == Vector3.ZERO):
			continue
		var v := o.p - m.p
		var d := Vector2(v.x, v.z).length()
		if d < 1.5 or float(o.data.get("stun",0.0)) > 0.20:
			continue
		var horizon := minf(0.68,d/float(C["passe"]))
		var forward := o.p + o.v*horizon*0.75
		var lane := _lane(m,forward) if kind in ["basquete","3x3","futebol"] else _lane(m,o.p)
		var sc := 0.0
		if dir != Vector3.ZERO:
			var an := absf(Vector2(dir.x, dir.z).angle_to(Vector2(v.x, v.z)))
			sc = Ctl.pass_score(an,d / HL,lane,m == ctl and s == 0)
			if quer > 0.0:
				sc += 1.2 * d / HL - minf(absf(d - quer) / HL * 2.4, 1.5)
			if o.data["gk"]:
				sc -= 1.5
		else:
			if pitch == "campo" and kind == "futebol" and fixo <= 0.0:
				# quem passa olha a linha, mas erra na conta: quanto pior a visão, mais lance ajustado sai
				if adiante.is_empty():
					adiante = Impedimento.linha(self, s)
				var x := Impedimento.margem(self, o, adiante) + 0.30
				if x > 0.0 and x + rng.randfn(0.0, 0.62 - 0.42 * clampf(action_skill(m, "visao"), 0.0, 1.0)) > 0.25:
					continue
			sc = minf(lane, 3.0) * 0.9 + (prog(s, o.p) - prog(s, m.p)) * 5.0 + (1.0 - _pressure(o)) * 1.2 - absf(d - HL * 0.35) / HL * 1.6 + rng.randf() * 0.6
		if dir == Vector3.ZERO and kind in ["basquete","3x3","futebol"]:
			var gain_m := m.dist(goal_of(s)) - forward.distance_to(goal_of(s))
			var moving := (forward-o.p).dot((goal_of(s)-o.p).normalized())
			sc += clampf(moving*0.17,-0.26,0.42) + clampf(gain_m/HL,-0.25,0.35)
			sc -= 0.74*(1.0-smoothstep(0.42,1.42,lane))
			if kind != "futebol" and forward.distance_to(goal_of(s))<2.6 and lane>1.1:
				sc += 0.65
		if sc > bs:
			bs = sc
			best = o
	return [best, bs]


# ------------------------------------------------------------------ controle do jogador

func _wdir() -> Vector3:
	return cam.field_dir(Ctl.dir)


## Uma ordem curta segue o destinatário do passe. Desvios, perda de
## posse, bola parada e uma troca de atleta cancelam o comando.
func _early_pass(m: Mover, d: Vector3) -> bool:
	if Ctl.bot_on or kind not in ["futebol","basquete","3x3"]:
		return false
	if st != "jogo" or fixo > 0.0 or (own != null and own != m):
		first_order.clear()
		return false
	var diverted: bool = own == null and (rcv != m or last != first_order.get("from"))
	if diverted or t > float(first_order.get("until", -1.0)) or first_order.get("to") != m:
		first_order.clear()
	if own==null and rcv==m and Ctl.hit("a") and m.dist(bp)<5.0 and last!=null and last.data["s"]==m.data["s"]:
		first_order = {"from":last, "to":m,"direction":d,"until":t+0.31}
	if first_order.is_empty() or own!=m or not pend.is_empty():
		return false
	var axis: Vector3 = first_order["direction"]
	var receiver: Mover = first_order["from"]
	first_order.clear()
	_enfia = false
	_pic = false
	if Ctl.hit("x") or Ctl.hit("y") or Ctl.hit("b"):
		return false
	if axis.length()>0.28:
		receiver = _option(m,axis)[0]
	if receiver==null or receiver==m or receiver.data.has("fora") or m.dist(receiver.p)<1.25:
		return false
	_pass(m,receiver)
	_stat("primeira",int(m.data["s"]))
	hud.pop("DE PRIMEIRA" if kind=="futebol" else "PASSE RÁPIDO",Hud.TEAL)
	return true


## Sem a bola os botões viram os da defesa. Bola solta depois de um passe nosso ainda é ataque.
func comando() -> String:
	var base := super.comando()
	if not Ctl.SPORT_PAD.has(base + "_def") or st == "pen":
		return base
	var nossa: bool = own.data["s"] == 0 if own != null else (rcv != null and rcv.data["s"] == 0 or rcv == null and last != null and last.data["s"] == 0 and st != "jogo")
	return base if nossa or st == "parada" and int(kick.get("s", 1)) == 0 else base + "_def"


## Corpo entre o marcador e a bola, no passo.
func protege() -> bool:
	return not Ctl.bot_on and Ctl.held("g") and charge < 0.0 and own != null and own == ctl


## Passe picado pedido pelo jogador.
func _picado() -> bool:
	return _pic or not Ctl.bot_on and Ctl.jeito()


## Finta pelo botão. No futebol com controle o LB também acompanha o chute (cavadinha), então ela sai ao soltar, se ele foi
## apertado sozinho; no basquete com controle a finta é da alavanca direita.
func _pede_finta() -> bool:
	if not Ctl.perfil():
		return Ctl.hit("b")
	if kind != "futebol":
		return false
	if charge >= 0.0:
		return false
	if Ctl.hit("b"):
		_finta_suja = false
	if Ctl.held("b") and (Ctl.held("a") or Ctl.held("x") or Ctl.held("y") or Ctl.held("l") or not Ctl.flick.is_zero_approx()):
		_finta_suja = true
	return Ctl.up("b") and not _finta_suja


## Força do passe: quanto mais tempo segurando, mais longe ele procura e mais firme sai. Um toque vale o passe curto.
## Devolve o botão ("a", "l" ou "y") no instante em que o passe sai, ou vazio.
func _segura_passe(dt: float) -> String:
	if Ctl.bot_on or kind != "futebol" or own == null or own.data["gk"]:
		for k: String in ["a", "l", "y"]:
			if Ctl.hit(k) and (k != "l" or kind == "futebol" and charge < 0.0 and not Ctl.held("x")):
				return k
		# no controle, o basquete tem o picado num botão e o drible na alavanca
		return "b" if self is Basket and Ctl.perfil() and Ctl.hit("b") and charge < 0.0 else ""
	if _passe.is_empty():
		if charge >= 0.0 or not pend.is_empty():
			return ""
		for k: String in ["a", "l", "y"]:
			if Ctl.hit(k):
				_passe = {"k": k, "t": 0.0, "m": own}
				return ""
		return ""
	if _passe["m"] != own or not pend.is_empty() or Ctl.hit("x"):
		_passe = {}
		return ""
	_passe["t"] = float(_passe["t"]) + dt
	if Ctl.held(str(_passe["k"])) and float(_passe["t"]) < 0.62:
		return ""
	var k: String = _passe["k"]
	passe_forca = clampf((float(_passe["t"]) - 0.09) / 0.50, 0.0, 1.0)
	_passe = {}
	return k


## Quem recebe, contando a força: perto com um toque, longe com o botão segurado.
func _alvo_passe(m: Mover, aim: Vector3, k: String) -> Mover:
	var quer := -1.0
	if passe_forca >= 0.0 and aim != Vector3.ZERO:
		quer = ({"a": lerpf(8.0, 34.0, passe_forca), "l": lerpf(9.0, 30.0, passe_forca)}.get(k, lerpf(18.0, 52.0, passe_forca)) as float) * HL / 52.5
	return _option(m, aim, quer)[0] as Mover


func _user(dt: float) -> void:
	if own != null and own.data["s"] == 0:
		ctl = own
	elif rcv != null and rcv.data["s"] == 0 and own == null:
		ctl = rcv
	elif ctl == null or Ctl.hit("b") or float(ctl.data["stun"]) > 0.0 or (ctl.dist(bp) > 9.0 and _nearest(0, bp).dist(bp) < ctl.dist(bp) - 4.0):
		var c: Mover = chase[0] if own == null and chase[0] != null and not chase[0].data["gk"] else _nearest(0, bp, ctl if Ctl.hit("b") else null)
		ctl = c
	var m := ctl
	if m == null or (m.data["gk"] and own != m):
		return
	var run := Ctl.sprint(sprint_l and kind != "futebol")
	stam = clampf(stam + dt * (-0.16 if run and Ctl.dir.length() > 0.3 else 0.09), 0.0, 1.0)
	var top := float(C["sprint"]) if run and stam > 0.05 else float(C["run"])
	if own == m:
		top *= 0.93
		if protege():
			top = minf(top, float(C["run"]) * 0.55)
	if float(m.data["burst"]) > 0.0 and own == m:
		top = float(C["sprint"]) * 1.12
	var d := _wdir()
	if _early_pass(m,d):
		return
	if own == m:
		if kind=="futebol" and m.data.get("caught",false):
			m.go(m.p)
			if not pend.is_empty():
				return
			if d.length()>0.2:
				m.face = m.p+d*4.0
			if Ctl.hit("a") or Ctl.hit("y") or own_t > (3.6 if pitch != "campo" else 5.0):
				var teammate := _option(m,d)[0] as Mover
				if teammate!=null:
					_pass(m,teammate,Ctl.hit("y") or own_t>5.0)
			return
		if fixo > 0.0:
			m.go(m.p)
			m.face = m.p + d * 4.0 if d.length() > 0.3 else m.face
		elif pend.is_empty() and stand_shot and charge >= 0.0:
			m.go(m.p)
			m.face = goal_of(0)
		elif pend.is_empty():
			m.go(m.p + d * 3.0 if d.length() > 0.2 else m.p, top * clampf(d.length(), 0.4, 1.0))
		if d.length() > 0.2 and not (stand_shot and charge >= 0.0) and fixo <= 0.0:
			m.face = m.p + d * 4.0
		var play_cut: bool = kind in ["futebol", "basquete", "3x3"] and not m.data["gk"] and fixo <= 0.0
		if play_cut and kind=="futebol" and not Ctl.bot_on and Ctl.hit("r") and pend.is_empty() and charge<0.0:
			if t-_burst_tap<0.32 and d.length()>0.35 and stam>0.18 and m.data.cool<=0.0:
				_burst_tap = -1.0
				_knock(m,d)
				return
			_burst_tap = t
		if play_cut and kind == "futebol" and not Ctl.bot_on and m.data.has("cut") and pend.is_empty() and _pede_roleta():
			var lado := float(m.data.cut.side)
			DribleCampo.roleta(self, m, lado)
			_cut_again = -1.0
			return
		if pitch=="futsal" and play_cut and not Ctl.bot_on and Ctl.hit("b") and m.data.has("cut") and t-_cut_again<0.28 and pend.is_empty():
			# O segundo toque transforma o corte em uma troca curta de pé.
			var active: Dictionary = m.data.cut
			if not active.fake and not active.get("ritmo",false) and not active.get("especial",false):
				_croqueta(m)
				_cut_again = -1.0
				return
		var finta := _pede_finta()
		if play_cut and not Ctl.bot_on and (finta or not Ctl.flick.is_zero_approx()) and pend.is_empty() and float(m.data["cool"]) <= 0.0:
			var stick := cam.field_dir(Ctl.flick) if not Ctl.flick.is_zero_approx() else d
			var frente := Vector3(sin(m.yaw), 0, cos(m.yaw))
			if kind == "futebol" and charge < 0.0 and Ctl.jeito() and stick.normalized().dot(frente) > 0.70:
				DribleCampo.chapeu(self, m, stick if stick.length() > 0.2 else frente)
				return
			_cut(m, stick, charge >= 0.0)
			_cut_again = t
			charge = -1.0
			return
		var arco: bool = play_cut and charge >= 0.0 and Ctl.hit("y") and not Ctl.bot_on
		if arco:
			high_arc = true
			hud.pop("COBERTURA" if kind=="futebol" else "ARCO ALTO",Hud.TEAL)
		var passou := _segura_passe(dt) if not arco and (charge < 0.0 or Ctl.bot_on or kind != "futebol") else ""
		if passou in ["a", "l", "b"]:
			_pic = passou == "b"
			_enfia = kind == "futebol" and passou == "l"
			var aim := d if d.length() > 0.25 else Vector3(sin(m.yaw), 0, cos(m.yaw))
			if kind == "futebol" and fixo > 0.0 and d.length() <= 0.25:
				aim = Vector3.ZERO
			var r := _alvo_passe(m, aim, passou)
			if r != null:
				_pass(m, r)
		elif passou == "y":
			_enfia = kind == "futebol" and not Ctl.bot_on and Ctl.jeito()
			var o := [_alvo_passe(m, d if d.length() > 0.25 else Vector3(sin(m.yaw), 0, cos(m.yaw)), "y")]
			if kind=="futebol" and not Ctl.bot_on and not _enfia and absf(m.p.x)>HW*0.49 and prog(0,m.p)>0.72:
				var cross := _cross_to(0)
				if cross!=null:
					o[0] = cross
					hud.pop("CRUZAMENTO",Hud.TEAL)
			if o[0] != null:
				_pass(m, o[0], true)
		elif Ctl.hit("b") and not Ctl.perfil() and float(m.data["cool"]) <= 0.0 and fixo <= 0.0:
			m.data["burst"] = 0.55
			_feint(m)
			m.data["cool"] = 2.2
			Ctl.rumble(0.2, 0.0, 0.08)
		if charge >= 0.0:
			charge = minf(charge + dt * charge_rate, 1.0)
			if not Ctl.held("x") or (charge >= 1.0 and stand_shot):
				var c := charge
				charge = -1.0
				_shoot(m, clampf(_wdir().x * 1.15, -1, 1), c)
		elif Ctl.hit("x") and pend.is_empty() and not _throwing():
			charge = 0.0
			high_arc = false
			_charge_begin(m)
		return
	charge = -1.0
	# recebendo ou correndo atrás da bola: ajuda a chegar
	if own == null and (rcv == m or chase[0] == m):
		var to: Vector3 = chase_p[0] if chase[0] == m else bp
		if kind == "futebol" and rcv == m:
			to = receive_at
		if d.length() > 0.2 and rcv != m:
			to = to.lerp(m.p + d * 3.0, 0.45)
		m.go(to, float(C["sprint"]))
		m.face = bp
		return
	if kind=="futebol" and own!=null and own.data.s==1 and not Ctl.bot_on and (Ctl.held("y") or Ctl.held("g")) and fixo<=0.0:
		var target := _contain(m,own,d,goal_of(1))
		m.go(target, minf(top,2.25+1.23*m.dist(target)))
	else:
		m.go(m.p+d*3.0 if d.length()>0.2 else m.p,top)
	m.face = bp
	if (Ctl.hit("a") or Ctl.hit("x")) and float(m.data["cool"]) <= 0.0:
		_defend(m, Ctl.hit("x"))


## Chamado quando o jogador começa a segurar o chute.
func _charge_begin(_m: Mover) -> void:
	pass


## Botões de defesa: {a} e {x}.
func _defend(m: Mover, alt: bool) -> void:
	_tackle(m, alt and kind == "futebol")


var rng_v := RandomNumberGenerator.new()    # sorteios só da imagem: não mexem no resultado


## Toque longo real. A bola deixa a posse e pode ser interceptada.
func _knock(m: Mover, direction: Vector3) -> void:
	var dir := direction.slide(Vector3.UP).normalized()
	var launch := clampf(7.9+m.v.length()*0.32,8.0,10.8)
	var meio := kind == "futebol" and DribleCampo.caneta(self, m, dir)
	if meio:
		launch = clampf(5.2 + m.v.length() * 0.4, 5.6, 8.0)
	bv = dir*launch + Vector3.UP*0.39
	bspin = BolaCampo.rolando(dir * launch, float(C["R"])) * 0.7 if kind == "futebol" else Vector3.UP.cross(dir) * 0.24
	m.act(Plays.PASS_IN,0.26,0.48,null,0.35,1.55)
	m.data.cool = 0.69
	m.data.burst = 0.60
	m.data.run = 0.65
	stam = maxf(stam-0.12,0.0)
	_let_go(m)
	rcv = m
	lock = 0.23
	_stat("adiantadas",int(m.data.s))
	Sfx.em("chute",bp,0.31,1.13)
	if m == ctl:
		hud.pop("CANETA!" if meio else "TOQUE LONGO", Hud.GOLD if meio else Hud.TEAL)


## Fecha a linha do gol enquanto o jogador controla o deslocamento lateral.
static func _contain(defender: Mover, attacker: Mover, stick: Vector3, goal: Vector3) -> Vector3:
	var axis := (goal-attacker.p).slide(Vector3.UP).normalized()
	var lateral := Vector3.UP.cross(axis)
	var anticipate := attacker.v.limit_length(7.0)*clampf(defender.dist(attacker.p)*0.053,0.08,0.29)
	var radius := clampf(1.62+stick.dot(axis)*0.92,0.86,2.48)
	return attacker.p+anticipate+axis*radius+lateral*(stick.dot(lateral)*2.8)


## O bote usa a mesma extensão da mão ou do pé na pose e no contato.
## O alvo é escolhido no início. Uma finta depois disso pode deixar o
## defensor no vazio, sem arrancar a bola através do corpo de quem conduz.
func _begin_reach(m: Mover) -> void:
	var hand := kind != "futebol"
	var scale := clampf(m.a.hip_h / 0.95, 0.86, 1.16)
	var motion: Vector3 = own.data.get("carry_v", own.v)
	var aim := bp + (motion - m.v).limit_length(6.0) * 0.09
	var local := Basis(Vector3.UP, -m.yaw) * (aim - m.p) / scale
	var left := local.x > 0.0
	var keys := LUNGE.duplicate(true)
	var peak: Dictionary = keys[1][1]
	var x := -clampf(absf(local.x), 0.085, 0.46)
	var reach := float(m.a.fitness().reach)
	if hand:
		var palm := Vector3(x, clampf(local.y, 0.49, 1.46), clampf(local.z, 0.46, 0.91 * reach))
		var shoulder := Vector3(-0.18, 1.06, 0.42)
		peak.hr = shoulder + (palm - shoulder).limit_length(0.62 * reach)
		peak.hrf = Vector3(0.20, -0.38, 0.93)
		peak.hrn = Vector3(0.95, -0.15, 0.20)
	else:
		peak.fr = Vector3(x, 0.085, clampf(local.z - 0.20, 0.34, 0.68 * reach))
		peak.frf = Vector3(x * 0.65, -0.1, 1.0)
		peak.hr = Vector3(-0.44, 0.94, 0.36)
	if left:
		for key: Array in keys:
			key[1] = Strokes.mirror(key[1])
	var limb := ("h" if hand else "f") + ("l" if left else "r")
	m.act(keys)
	m.face = aim
	m.data["reach_play"] = {"limb": limb, "scale": scale, "owner": own.get_instance_id()}


## Distância mínima em movimento relativo, incluindo uma bola que cruza
## o pé entre dois passos da simulação.
static func reach_hit(before: Vector3, now: Vector3, radius: float) -> bool:
	return Geometry3D.get_closest_point_to_segment(Vector3.ZERO, before, now).length_squared() <= radius * radius


func _reach_hit(m: Mover) -> void:
	var play: Dictionary = m.data.reach_play
	if st != "jogo" or own == null or own.get_instance_id() != play.owner or m.k < 0.0 or m.keys.is_empty() or m.air() or m._fall_t >= 0.0 or safe > 0.0 or m.lance != null:
		m.data.erase("reach_play")
		return
	var pose := Athlete.sample_keys(m.keys, m.k)
	var key: String = play.limb
	if not pose.has(key):
		m.data.erase("reach_play")
		return
	var local: Vector3 = pose[key]
	var foot := kind == "futebol"
	if foot:
		local += (pose.get(key + "f", Vector3.BACK) as Vector3).normalized() * 0.18
	var end := m.p + Basis(Vector3.UP, m.yaw) * local * float(play.scale)
	var delta := end - bp
	var previous: Vector3 = play.get("offset", delta)
	play.offset = delta
	if m.k < 0.055:
		return
	var contact := reach_hit(previous, delta, float(C.R) + (0.14 if foot else 0.115))
	var block := Geometry3D.get_closest_point_to_segment(own.p, m.p, Vector3(bp.x, 0, bp.z))
	var protected := block.distance_to(own.p) < 0.205 and own.dist(bp) > 0.235
	if contact and not protected:
		m.data.erase("reach_play")
		_challenge(m, false)
	elif m.k >= 0.235:
		m.data.erase("reach_play")
		if m.dist(own.p) < 0.88:
			_challenge(m, false, false)


func _tackle(m: Mover, slide := false) -> void:
	if not slide and kind in ["futebol", "basquete", "3x3"] and own != null:
		if m.busy() or m.air() or m._fall_t >= 0.0 or own.data.s == m.data.s or _protected_keeper(own):
			return
		m.data["cool"] = 0.86
		_begin_reach(m)
		return
	if slide and kind=="futebol" and (m.busy() or m.air() or m._fall_t>=0.0):
		return
	m.data["cool"] = 1.1 if not slide else 1.6
	if kind != "polo" and not m.busy():
		m.act(SLIDE if slide else LUNGE, 0.0, -1.0, null, 0.35, 1.0)
	if slide and kind=="futebol" and not m.air() and m._fall_t < 0.0:
		var axis := Vector3(sin(m.yaw),0,cos(m.yaw))
		if m.dist(bp) < 3.8:
			axis = axis.lerp((bp-m.p).slide(Vector3.UP).normalized(),0.39).normalized()
		m.data["deslize"] = {"age":0.0, "axis":axis, "speed":clampf(m.v.length()+1.15,2.5,6.1)}
		_stat("carrinhos",int(m.data.s))
		Sfx.em("respira",m.p,0.34,0.93)
		return
	_challenge(m,slide)


## A ponta da chuteira acompanha a extensão, enquanto o quadril desliza.
## O teste varre o segmento entre quadros para não atravessar a bola.
static func sliding_toe(base: Vector3, axis: Vector3, age: float, reach: float) -> Vector3:
	var extension := smoothstep(0.0,0.19,age)*(1.0-smoothstep(0.47,0.83,age))
	return base + axis*(0.39+0.73*extension)*reach + axis.cross(Vector3.UP)*0.115 + Vector3.UP*0.105


func _slide_hit(m: Mover, move: Dictionary, dt: float) -> void:
	var axis: Vector3 = move.axis
	var toe := sliding_toe(m.p,axis,move.age,float(m.a.fitness().reach))
	var prev: Vector3 = move.get("prev",toe)
	move["prev"] = toe
	if turf_scars != null and move.age >= 0.075:
		if not move.has("scar"):
			move["scar"] = turf_scars.begin(m.p, float(move.speed), rain)
		turf_scars.extend_mark(int(move.scar), m.p)
	if move.age<0.075 or move.age>0.49 or move.has("contact") or safe>0.0:
		return
	var rival := own
	if rival!=null and (m.data.s==rival.data.s or _protected_keeper(rival)):
		return
	var old_ball: Vector3 = bp - (bv if rival == null else rival.data.get("carry_v", rival.v)) * dt
	if reach_hit(prev - old_ball, toe - bp, 0.24):
		move["contact"] = true
		if rival!=null:
			_challenge(m,true)
		else:
			# Intercepta inclusive o passe, sem prender a bola ao jogador no chão.
			if last != null and last.data.s != m.data.s:
				_stat("carrinhos_limpos", int(m.data.s))
			var before := bv.length()
			bv = (axis*maxf(3.0,m.v.length())+bv.slide(axis)*0.47+Vector3.UP*0.77).limit_length(maxf(before,6.0))
			shot.clear()
			rcv = null
			last = m
			lock = 0.32
			path_t = 0.0
			Sfx.em("chute",bp,0.62)
			_stat("desvios",int(m.data.s))
	elif rival!=null and not rival.air() and rival.y<0.12:
		var leg := (rival.p-toe).slide(Vector3.UP)
		if leg.length_squared()<0.37*0.37:
			move["contact"] = true
			_foul(m,rival,true)


func _challenge(m: Mover, slide: bool, touched := true) -> void:
	var o := own
	if o == null or o.data["s"] == m.data["s"] or safe > 0.0 or _protected_keeper(o):
		return
	var R := 2.0 if slide else 1.55
	var d := m.dist(o.p) if C["modo"] != "pe" else minf(m.dist(o.p), m.dist(bp) + 0.25)
	if d > R + 0.5:
		if m == ctl:
			m.data["stun"] = 0.25
		return
	var ch := (0.62 if slide else 0.52) * (1.0 - smoothstep(0.7, R + 0.5, d) * 0.6) * (0.75 + 0.4 * action_skill(m, "defesa" if kind in ["basquete", "3x3"] else "desarme"))
	ch *= float(C["roubo"])
	if kind == "futebol" and pitch == "campo" and m == ctl:
		ch *= byd(0.92, 0.76, 0.66)      # o rival protege a bola: o desarme pede chegar perto e na hora certa
	if C["modo"] == "pe":
		ch *= lerpf(0.85, 1.35, smoothstep(0.4, 1.0, float(o.data.get("gap", 0.5))))     # bola longe do pé é mais fácil de tomar
	if float(o.data["burst"]) > 0.0:
		ch *= 0.25
	if o.data.has("cut"):
		var cut: Dictionary = o.data["cut"]
		# Sair para o lado do defensor expõe a bola.
		var escape := (cut["axis"] as Vector3).dot((o.p - m.p).normalized())
		var progress := float(cut["t"]) / float(cut["len"])
		ch *= lerpf(1.0, clampf(0.74 - escape*0.47, 0.26, 1.22), sin(PI * progress))
	if m.data["s"] == 1:
		ch *= byd(0.6, 0.93, 1.08)
	else:
		ch *= byd(1.3, 0.98, 0.86) if m == ctl else 0.75
		# bola na mão ou na rede do taco não sai com qualquer encostada: o rival precisa conseguir armar e finalizar
		ch *= float({"handebol": 0.5, "lacrosse": 0.75}.get(kind, 1.0))
	if tat.serve() and (m != ctl or Ctl.bot_on):
		ch *= float(tat.P["rouba"])
		# de costas para o marcador, o corpo protege a bola
		var frente := Vector3(sin(o.yaw), 0, cos(o.yaw))
		if frente.dot((m.p - o.p).normalized()) < -0.35 and C["modo"] != "pe":
			ch *= 0.6
	if o == ctl and protege():
		ch *= 0.55
	var controlled := kind in ["futebol", "basquete", "3x3"]
	if controlled and touched:
		# O alcance já foi resolvido pela interseção. A qualidade do
		# desarme decide se o atacante ainda consegue proteger a bola.
		var exposure := smoothstep(0.23, 0.74, o.dist(bp))
		ch = clampf(ch * 1.60 + exposure * (0.21 if kind == "futebol" else 0.29), 0.14, 0.96)
	if touched and ((slide and kind == "futebol") or rng.randf() < ch):
		Sfx.play("chute" if C["modo"] == "pe" else "quique", 0.6)
		cam.shake = maxf(cam.shake, 0.12)
		if draw_anim and kind != "polo":
			o.a.shove(o.p - m.p, 0.75 if slide else 0.55, 0.35 if slide else 0.75, 0.4 if rng_v.randf() < 0.5 else -0.4)
		o.data["stun"] = 0.55
		if slide and kind=="futebol" and o.v.length()>4.5 and not o.air():
			o.body_fall((o.v*0.35+(o.p-m.p).normalized()*0.64).limit_length(3.0),1.48)
			o.data["stun"] = 1.42
		var arrival: Vector3 = o.data.get("carry_v", o.v)
		var can_hold := not controlled or (m.dist(bp) < 0.73 and (arrival - m.v).length() < 5.2 and (kind == "futebol" or bp.y > 0.52))
		if can_hold and rng.randf() < 0.55 and not (slide and kind=="futebol"):
			_take(m)
			safe = 0.8
		else:
			own = null
			last = m
			lock = 0.12
			shots += 1
			pend = {}
			if slide and kind=="futebol":
				_stat("carrinhos_limpos", int(m.data.s))
				var normal := (bp-m.p).slide(Vector3.UP).normalized()
				if normal.is_zero_approx():
					normal = Vector3(sin(m.yaw),0,cos(m.yaw))
				var boot := m.v + normal*3.2
				bv = (boot + arrival.bounce(normal)*0.35).limit_length(11.0) + Vector3.UP*0.88
				bspin = normal.cross(boot) * (0.5 / float(C["R"]))
			elif controlled:
				# Uma bola raspada conserva o embalo tangencial e fica viva.
				var axis := (bp - m.p).slide(Vector3.UP).normalized()
				var slap := (m.v * 0.62 + axis * 2.6).limit_length(6.2)
				var closing := maxf(0.0, (slap - arrival).dot(axis))
				bv = (arrival * 0.68 + axis * closing * 0.94 + slap * 0.24).limit_length(10.0)
				bv.y = 0.38 if kind == "futebol" else clampf(arrival.y * 0.55 - 1.5, -5.0, 2.0)
				bspin = axis.cross(arrival - slap) * (4.0 if kind == "futebol" else 1.3)
				_stat("desvios", int(m.data.s))
			else:
				bv = Vector3(rng.randfn(0, 2.5), 1.5, rng.randfn(0, 2.5)) + (m.p - o.p).normalized() * 2.0
			path_t = 0.0
		return
	var fc: Array = FOUL.get(kind, [0.0, 0.0])
	var beh := (o.p - m.p).normalized().dot(Vector3(sin(o.yaw), 0, cos(o.yaw)))
	if rng.randf() < float(fc[1 if slide else 0]) * (1.0 + 0.7 * maxf(beh, 0.0)):
		_foul(m, o, slide)
		return
	if m == ctl:
		m.data["stun"] = 0.55 if slide else 0.35
	elif tat.serve():
		m.data["stun"] = 0.42          # bote errado: foi batido, o portador ganha um metro


## De onde quem cobra parte: uns passos atrás da bola, em diagonal, do lado do pé de apoio.
func _recuo(tk: Mover, pos: Vector3, tipo: String) -> Vector3:
	var g := goal_of(int(kick["s"])) if tipo != "escanteio" else goal_of(int(kick["s"])) * 0.86
	var f := Vector3(g.x - pos.x, 0, g.z - pos.z).normalized()
	var canhoto := 1.0 if BallStyle.left(tk) else -1.0
	return -f * 1.75 - Vector3(f.z, 0, -f.x) * canhoto * 0.75


## Cobrança com corrida: a bola fica na marca e quem bate espera atrás dela.
func _corrida(m: Mover) -> bool:
	if kind != "futebol" or (fixo <= 0.0 and st != "pen") or kick.get("m") != m:
		return false
	return kick.tipo in ["falta", "escanteio", "penalti", "saida"] or (kick.tipo == "tiro" and pitch == "campo") or (kick.tipo == "lateral" and not kick.has("feed"))


func _throwing() -> bool:
	return kick.has("feed") and (fixo > 0.0 or pend.get("tipo") == "lateral")


## Apoio assimétrico, mãos à frente do peito e recuo após o contato.
const PUSH := [
	[0.0, {"hip":Vector3(0,0.85,0),"spine":Vector3(8,-6,0),"head":Vector3(-5,5,0),"hl":Vector3(0.22,1.23,0.27),"hr":Vector3(-0.24,1.17,0.32),"fl":Vector3(0.18,0.085,0.17),"fr":Vector3(-0.19,0.085,-0.17)}],
	[0.15, {"hip":Vector3(0,0.88,0.055),"spine":Vector3(14,3,0),"head":Vector3(-11,-3,0),"hl":Vector3(0.16,1.35,0.76),"hr":Vector3(-0.19,1.31,0.70),"fl":Vector3(0.18,0.085,0.17),"fr":Vector3(-0.19,0.115,-0.17)}],
	[0.48, {"hip":Vector3(0,0.84,-0.04),"spine":Vector3(2,-6,0),"head":Vector3(3,5,0),"hl":Vector3(0.31,1.11,0.35),"hr":Vector3(-0.34,1.05,0.30),"fl":Vector3(0.17,0.085,0.05),"fr":Vector3(-0.19,0.085,-0.17)}]
]


## O empurrão substitui o choque normal. Não reaplica força em quem já está caindo.
func _clash(m: Mover, o: Mover, force: float, standing: bool) -> bool:
	if t<_next_clash or force<1.15 or m.data.s==o.data.s:
		return false
	var hot := str(m.a.info.get("traco","")) in ["explosivo","showman","emotivo"]
	# Escolhe a reação sem consumir o sorteio de uma jogada.
	var pair := int(m.a.info.get("semente",0)) + int(o.a.info.get("semente",0))
	var roll := posmod(pair + floori(t*13.0), 100)
	if roll > (62 if hot else 33):
		return false
	_next_clash = t+15.0
	var axis := (o.p-m.p).slide(Vector3.UP).normalized()
	var shove := standing and roll < (29 if hot else 14) and m.dist(o.p) < 1.15 \
		and not o.air() and not m.air() and m._fall_t < 0.0 and o._fall_t < 0.0
	m.a.feel("garra" if shove else "frustrado",0.85,1.7)
	o.a.feel("surpresa" if shove else "garra",0.74,1.45)
	m.a.glance_at(o.a,1.12)
	o.a.glance_at(m.a,1.20)
	m.face = o.p
	o.face = m.p
	if shove:
		m.contact(-axis*1.1,0.83,0.58)
		o.contact(axis*1.8,0.82,-0.6)
		_stat("empurroes",int(m.data.s))
		m.act(PUSH)
		Sfx.em("respira",m.p,0.46,0.90)
	_stat("atritos",int(m.data.s))
	crowd_reaction(o.p,0.75 if shove else 0.58)
	Sfx.aww(0.55 if shove else 0.36)
	return shove


## Falta de m em o, com tiro livre ou pênalti e possível cartão.
func _foul(m: Mover, o: Mover, hard: bool) -> void:
	var s: int = o.data["s"]
	var severity := Booking.severity(m, o)
	var pos := o.p
	var d := pos.distance_to(goal_of(s))
	var pen_ok := false
	match kind:
		"futebol": pen_ok = _box(pos,HL*dz(s))
		"handebol": pen_ok = d < 9.0 and rng.randf() < 0.35
		"polo": pen_ok = d < 6.0 and rng.randf() < 0.45
		"hoquei": pen_ok = d < 14.63 and rng.randf() < 0.3
	if OS.has_environment("DBG"):
		stats["faltas"] = int(stats.get("faltas", 0)) + 1
	var shove := kind == "futebol" and _clash(m,o,1.6 if hard else m.v.distance_to(o.v),not hard)
	if kind != "polo" and not shove:
		o.act(LUNGE, 0.0, -1.0)
		var axis := (o.p - m.p).normalized()
		var approach := clampf((m.v-o.v).dot(axis),0.0,8.0)
		var push := axis * ((1.12 if hard else 0.68) + approach * 0.18) + o.v * 0.32
		o.body_fall(push.limit_length(3.65), 2.1 if hard else 1.8)
		m.contact(-axis * (1.6 if hard else 0.92),0.3 if hard else 0.68,signf(o.v.cross(axis).y)*0.55)
	o.data["stun"] = 0.8
	m.data["stun"] = 0.8
	note("falta de %d em %s" % [m.data["s"], pos])
	if not pen_ok and Vantagem.segue(self, m, o, hard, severity):
		return
	Sfx.play("apito")
	var txt: String = {"futebol": "PÊNALTI!", "handebol": "TIRO DE 7 METROS", "polo": "PÊNALTI DE 5 METROS", "hoquei": "PÊNALTI!"}[kind] if pen_ok else "FALTA"
	if pen_ok:
		hype = 1.0
	_cartao(m, hard, severity)
	if booking.is_empty() or not corte.covers_booking(self) or t - float(booking.at) > 0.01:
		hud.pop(txt, Hud.GOLD if s == 0 else Hud.CORAL, Vector2(-1, -1), 1.3 if pen_ok else 1.0)
	corte.falta = [m, o]
	_restart(s, pos, "penalti" if pen_ok else "falta")


func _show_booking() -> void:
	if booking.is_empty():
		return
	if t - float(booking.at) > Booking.DURATION:
		booking.clear()
	elif juizes != null:
		juizes.sinal("alto_d", Booking.DURATION)
	elif not referee.is_empty():
		PropsLutas.ref_sign(referee, "alto_d", Booking.DURATION)


## Intensidade, posição de chegada e reincidência pesam na advertência.
func _cartao(m: Mover, hard: bool, severity := 0.4) -> void:
	if kind != "futebol" or m.data.has("fora"):
		return
	m.data["infractions"] = int(m.data.get("infractions", 0)) + 1
	if rng.randf() >= Booking.probability(int(Save.opt("cartoes")), hard, severity, int(m.data.infractions)):
		return
	booking = {"at": t, "player": m, "red": m.data.has("amarelo"), "info": m.a.info}
	_stat("amarelos", int(m.data.s))
	var who_n := str(m.a.info.get("sobrenome", ""))
	var title := "CARTÃO VERMELHO" if booking.red else "CARTÃO AMARELO"
	var name_card := "%s · segundo amarelo" % who_n if booking.red else who_n
	if corte.covers_booking(self):
		Hud.speak(title + ". " + name_card)
	else:
		hud.say(title, name_card, Hud.CORAL if booking.red else Hud.GOLD, 2.2 if booking.red else 1.6)
	if m.data.has("amarelo"):
		_stat("vermelhos", int(m.data.s))
		m.data["fora"] = true
		_send_off(m)
	else:
		m.data["amarelo"] = true


## Finta com a bola: ginga de corpo ou troca de mão.
## A mudança de direção tem apoio, finta e saída. O corpo obedece
## à aceleração do Mover, sem teleporte nem invulnerabilidade.
func _cut(m: Mover, stick: Vector3, fake := false) -> void:
	var f := Vector3(sin(m.yaw), 0, cos(m.yaw))
	var r := Vector3(-f.z, 0, f.x)
	var side := signf(stick.dot(r))
	var hoop := kind != "futebol"
	var retreat := stick.dot(f) < -0.54
	var change_pace := retreat and not fake and m==ctl and not Ctl.bot_on and Ctl.jeito()
	var special := not retreat and not fake and (Ctl.jeito() and m==ctl and not Ctl.bot_on or m!=ctl and skill(m)>0.71 and _pressure(m)>0.65)
	if side == 0.0:
		side = -signf(float(m.data.get("lado", 1.0))) if hoop else (-1.0 if BallStyle.left(m) else 1.0)
	if ginga != null and not fake and not retreat and not special and m.v.length() < 1.9 and absf(stick.dot(r)) > 0.62 * stick.length():
		DribleCampo.pisada(self, m, side)
		return
	var pedal := not hoop and not special and not fake and stick.dot(f) > 0.82 and m == ctl
	var duration := (0.52 if retreat else (0.46 if fake else 0.40)) / float(m.a.fitness().agility)
	duration *= BallStyle.cadence(m)
	var axis := -f if retreat else (f * (0.32 if fake else 0.58) + r * side).normalized()
	m.data["cut"] = {"axis": axis, "side": side, "f": f, "back": retreat, "fake": fake, "t": 0.0, "len": duration}
	if pedal:
		duration *= 1.39
		m.data.cut["len"] = duration
		m.data.cut["pedal"] = true
		_stat("pedaladas",int(m.data.s))
	if change_pace:
		# O primeiro apoio freia o deslocamento. A saída só começa no segundo apoio.
		duration *= 1.34
		m.data.cut["len"] = duration
		m.data.cut["ritmo"] = true
		if hoop:
			side = signf(float(m.data.get("lado",1.0)))
			if side == 0.0:
				side = 1.0
			m.data.cut["side"] = side
		m.data.cut["exit"] = (f*0.82+r*side*(0.56 if hoop else 1.0)).normalized()
		_stat("hesitacao" if hoop else "puxada_v",int(m.data.s))
	if special:
		duration *= 1.38 if hoop else 1.25
		m.data.cut["len"] = duration
		m.data.cut["especial"] = true
		if hoop:
			# A direção solicitada controla os pés. A bola sai sempre da mão ocupada.
			var start := 1.0 if float(m.data.get("lado",1.0)) >= 0.0 else -1.0
			m.data.cut["start"] = start
			side = -start
		_stat("costas" if hoop else "elastico",int(m.data.s))
	m.data["cool"] = duration + 0.32 + (0.2 if m == ctl and stam < 0.25 else 0.0)
	if hoop:
		m.data["qu"] = 0.19
		m.data["qs"] = false
		m.data["mao"] = 1.0 if side > 0.0 else 0.0
	else:
		m.data["toque"] = 0.16
		m.data.erase("pe_toque")
	_stat("dribles", m.data["s"])
	if m == ctl:
		stam = maxf(0.0, stam - 0.065)
		var text := ("RECUO" if hoop else "PUXADA") if retreat else ("TROCA DE MÃO" if hoop else "CORTE")
		if pedal:
			text = "PEDALADA"
		if special:
			text = "GIRO" if hoop else "ELÁSTICO"
		if change_pace:
			text = "HESITAÇÃO" if hoop else "PUXADA EM V"
		hud.pop("FINTA DE CHUTE" if fake and not hoop else ("FINTA DE ARREMESSO" if fake else text), Hud.TEAL)
		Ctl.rumble(0.21, 0.07, 0.07)


## Volta completa da alavanca direita, ou dois toques no botão da finta: o corte vira roleta.
func _pede_roleta() -> bool:
	var v := Ctl.pes
	if v.length() < 0.55:
		_volta = 0.0
		_volta_v = Vector2.ZERO
	else:
		if not _volta_v.is_zero_approx():
			_volta += _volta_v.angle_to(v)
		_volta_v = v
	if own.data.cut.has("roleta") or own.data.cut.fake or float(own.data.cut.t) > 0.30:
		return false
	return absf(_volta) > 2.6 or pitch != "futsal" and Ctl.hit("b") and t - _cut_again < 0.28 and t > _cut_again


func _croqueta(m: Mover) -> void:
	var move: Dictionary = m.data.cut
	move.erase("pedal")
	move["troca"] = float(move.t)
	move["len"] = move.t+0.41
	move["back"] = false
	var forward: Vector3 = move.f
	move["axis"] = (forward*0.44+forward.cross(Vector3.UP)*float(move.side)).normalized()
	m.data["cool"] = 0.66
	m.data.erase("pe_toque")
	_stat("croquetas",int(m.data.s))
	if m==ctl:
		stam = maxf(0.0,stam-0.042)
		hud.pop("CROQUETA",Hud.TEAL)


func _step_cut(dt: float) -> void:
	if own == null or not own.data.has("cut"):
		return
	var m := own
	var move: Dictionary = m.data["cut"]
	move["t"] += dt
	var u := float(move["t"]) / float(move["len"])
	if u >= 1.0 or not pend.is_empty() or fixo > 0.0 or charge >= 0.0 and m == ctl:
		if move.has("roleta"):
			m.slide = false
		m.data.erase("cut")
		return
	if move.has("roleta"):
		DribleCampo.gira(self, m, move)
		return
	if move.has("pisada"):
		DribleCampo.anda_pisada(self, m, move)
		return
	var dir: Vector3 = move["axis"]
	var weight := smoothstep(0.12,0.47,u)
	if move.get("pedal",false):
		var leave := smoothstep(0.44,0.79,u)
		dir = (move.f as Vector3).lerp(dir,leave).normalized()
		weight = 0.11 + 0.89 * leave
	if move.get("especial",false) and kind == "futebol":
		var front: Vector3 = move.f
		var swap := smoothstep(0.15,0.56,u)
		dir = (front*0.56 + (dir - front*dir.dot(front))*lerpf(-0.96,1.42,swap)).normalized()
		weight = 0.33 + 0.67*swap
	if move.has("troca"):
		var cross_time := float(move.t)-float(move.troca)
		weight = smoothstep(0.05,0.27,cross_time)
		if cross_time>=0.18 and not move.has("segundo"):
			move["segundo"] = true
			m.data["toque"] = 0.16
			m.data.erase("pe_toque")
			Sfx.em("quique",m.p,0.15,1.42)
	if move.get("ritmo",false):
		var out: Vector3 = move.exit
		var leave := smoothstep(0.44,0.75,u)
		dir = dir.lerp(out,leave).normalized()
		weight = lerpf(0.09 if kind!="futebol" else 0.27,1.0,leave)
		if u>0.48:
			move["back"] = false
	var speed := float(C["sprint"]) * (0.73 if move["back"] else 1.0) * (0.9 + 0.15 * action_skill(m, "drible" if kind in ["basquete","3x3"] else "conducao"))
	m.go(_keep_out(m, m.p + dir * 2.6), speed * lerpf(0.16,1.0,weight))
	m.face = m.p + (move["f"] as Vector3).lerp(dir, 0.0 if move["back"] else weight*0.58) * 3.0
	if kind == "futebol":
		m.data["gap"] = 0.36 + 0.15 * weight
		m.data["gv"] = m.v.length() + 0.49
		if u >= (0.54 if move.get("pedal",false) else 0.39) and not move.has("push"):
			move["push"] = true
			m.data["toque"] = 0.16
			m.data.erase("pe_toque")
			if move.get("pedal",false):
				m.data["pe_toque"] = "pe_d" if float(move.side)>0 else "pe_e"


func _feint(m: Mover) -> void:
	if C["modo"] == "mao":
		m.data["mao"] = 1.0 - float(m.data.get("mao", 1.0))


# ------------------------------------------------------------------ inteligência

func _ai_shape(dt: float) -> void:
	var coordinated := kind == "futebol" and pitch == "campo" and st == "jogo" and fixo <= 0.0 and tat.plans.size() == 2 and own != null
	if coordinated:
		for plan in tat.plans:
			plan.lines.read(self, dt, plan.press)
			if plan.lines.reset_marking:
				pairs_t = 0.0
	pairs_t -= dt
	if pairs_t <= 0.0:
		pairs_t = 0.4
		for team in 2:
			if not coordinated or tat.plans[team].lines.presser != null:
				_assign(team, tat.plans[team].lines if coordinated else null)
	var os := int(own.data["s"]) if own != null else (int(rcv.data["s"]) if rcv != null else (int(kick["s"]) if st == "parada" else -1))
	# A defesa acompanha a bola em trânsito. Só o recebedor conhece
	# o destino pedido. Quem intercepta usa a previsão de _predict.
	var hold := own.p if own != null else bp
	var aberto := kind in ["futebol", "hoquei"] and pitch == "campo"      # campo grande: apoio, cobertura e ritmo
	var livre := aberto or pitch in ["futsal", "areia"]                    # quem não tem a bola procura espaço para receber
	# As duas equipes leem as mesmas posições deste quadro. A linha
	# legal considera o penúltimo defensor, mesmo se o goleiro saiu.
	var limit := INF
	if coordinated and own != null and Impedimento.vale(self):
		limit = float(Impedimento.linha(self, os)[0])
	for s in 2:
		line[s] = 1.0
		for m: Mover in M[s]:
			if not m.data["gk"] and not m.data.has("fora"):
				line[s] = minf(line[s], prog(s, m.p))
	if limit != INF:
		line[1 - os] = 0.5 - limit / (2.0 * HL)
	for s in 2:
		var pb := prog(s, hold)
		var att := os == s
		var unit: FootballLines = tat.plans[s].lines if coordinated else null
		var press_m: Mover = null
		if not att and unit != null:
			press_m = unit.presser
		elif not att and own != null:
			press_m = _nearest(s, own.p, ctl if s == 0 else null)
		var cobre: Mover = unit.cover if unit != null else (_nearest(s, hold, press_m) if livre and press_m != null else null)
		if cobre == ctl and s == 0:
			cobre = null
		for m: Mover in M[s]:
			if m.data.has("fora") or m.data["gk"] or m == own or (m == ctl and s == 0 and st == "jogo") or m.busy():
				continue
			if float(m.data["stun"]) > 0.0:
				m.go(m.p)
				continue
			var cuts_lane: bool = kind == "futebol" and rcv != null and rcv.data.s != s and chase_time[s] < 1.15 and chase_time[s] + 0.075 < chase_time[1 - s]
			if (own == null and st == "jogo" and chase[s] == m and (rcv == null or cuts_lane)) or rcv == m:
				var interception: Vector3 = chase_p[s] if chase[s] == m else bp
				if unit != null:
					m.slide = false
				if kind == "futebol" and rcv == m:
					interception = receive_at
				m.go(interception, _vai_buscar(m) if rcv == m and tat.serve() else float(C["sprint"]) * _pace(s))
				m.face = bp
				continue
			var b: Vector2 = m.data["base"]
			var q := b
			var ph := float(m.data["ph"]) + t * 0.5
			var top := float(C["run"])
			var margin := 0.0
			if att or os < 0:
				if not D.is_empty():
					# ataque armado em volta da área; em contra-ataque todos sobem
					q.y = lerpf(b.y * 0.45, b.y, smoothstep(0.15, 0.62, pb))
					q += Vector2(sin(ph) * 0.05, cos(ph * 1.3) * 0.02) if tat.serve() else Vector2(sin(ph) * 0.10, cos(ph * 1.3) * 0.025)
					# quem está livre corta para o gol pedindo o passe; quem marca de longe abre espaço
					if pb > 0.5 and own != null and float(m.data["run"]) <= 0.0 and rng.randf() < dt * (0.075 if tat.serve() else 0.20):
						m.data["run"] = 1.3
					if float(m.data["run"]) > 0.3:
						q = Vector2(lerpf(b.x, 0.0, 0.62), maxf(q.y, 0.86))
						top = float(C["sprint"]) if not tat.serve() or tat.modo == "contra" else lerpf(float(C["run"]), float(C["sprint"]), 0.45)
				else:
					q.y = clampf(b.y + (pb - 0.5) * 0.55, 0.06, 0.95)
					if aberto and b.y < 0.35:
						# a última linha sobe junto com a bola: o time joga em 40 a 45 metros, não no campo todo
						q.y = clampf(maxf(q.y, pb - 0.27 + (b.y - 0.19) * 0.6), 0.10, 0.60)
					elif aberto and b.y > 0.60:
						# na saída de bola os atacantes encurtam para o passe, em vez de esperar a 50 m dele
						q.y = minf(q.y, maxf(pb + 0.25 + (b.y - 0.76) * 0.5, 0.42))
					q.x = b.x * 0.92 + (hold.x / HW * (1.0 if s == 0 else -1.0)) * 0.12
					q += Vector2(sin(ph) * 0.06, cos(ph * 1.3) * 0.03)
					if pitch == "campo" and kind == "futebol" and own != null:
						q = _sobe_ataque(m, s, q, pb, dt)
					if tat.plans.is_empty() and b.y > 0.45 and float(m.data["run"]) <= 0.0 and rng.randf() < dt * (0.22 if not tat.serve() else (0.035 if tat.modo == "arma" else 0.10)):
						m.data["run"] = 1.9
					if float(m.data["run"]) > 0.0:
						q.y += 0.16
						top = float(C["sprint"])
					# impedimento: ninguém passa da última linha antes da bola
					if unit != null and limit != INF:
						margin = 0.28 + 0.55 * clampf(action_skill(m, "visao"), 0.0, 1.0)
						q.y = minf(q.y, 1.0 - float(line[1 - s]) - margin / (2.0 * HL))
					elif kind == "futebol" and pitch == "campo" and tat.plans.is_empty():
						# quem lê bem o jogo fica um passo atrás; quem lê mal joga em cima dela
						var folga := lerpf(0.002, -0.009, clampf(action_skill(m, "visao"), 0.0, 1.0))
						q.y = minf(q.y, maxf(1.0 - float(line[1 - s]) + folga, pb + 0.01))
			else:
				if not D.is_empty():
					q = D[m.data["i"]]
					q.x += hold.x / HW * (1.0 if s == 0 else -1.0) * 0.16
					if pb > 0.6:
						q.y += 0.10
				else:
					q.y = b.y * (0.42 + 0.62 * pb)
					q.x = b.x * 0.72 + hold.x / HW * (1.0 if s == 0 else -1.0) * 0.30
					if kind == "futebol" and pitch == "campo":
						q = tat.defensive_shape(m, q, pb)
			# Mantém a linha de impedimento e as áreas proibidas intactas.
			if att and ev["script"] == "team":
				q.x *= 1.0 + 0.27 * side_plan(s)
			var to := W(s, q)
			if unit != null and att:
				to = unit.attack(self, m, to, pb)
			if livre and att and own != null and float(m.data["run"]) <= 0.0:
				to = _desmarque(m, s, to, dt)
			var manual_press := false
			if not att and os >= 0:
				if m == press_m:
					var g := goal_of(1 - s)
					var gd := (g - hold).normalized()
					var cerca := 0.75 if s == 1 or ctl == null or ctl.dist(hold) > 3.0 else 2.6
					if tat.serve() and own != null:
						tat.hora_do_bote(m, dt)
						cerca = maxf(tat.distancia(m, os), cerca if cerca > 1.0 else 0.0)
						if pb < float(tat.defesa()["sobe"]):
							cerca = -1.0           # defesa armada: ninguém sai atrás do portador longe da área
					to = hold + gd * cerca if cerca > 0.0 else to
					if kind=="futebol" and s==0 and not Ctl.bot_on and Ctl.held("m") and stam>0.10 and own!=null:
						manual_press = true
						var lane := Vector3.UP.cross(gd)*signf((m.p-hold).dot(Vector3.UP.cross(gd)))
						to = hold + own.v*0.13 + lane*0.54 + gd*0.25
						stam = maxf(0.0,stam-0.17*dt)
					top = float(C["sprint"]) * _pace(s)
					if tat.serve() and own != null:
						# cercar é de lado e no ritmo de quem tem a bola; só o bote e a recuperação são a toda
						var atraso := m.dist(to)
						if float(m.data.get("bote", 0.0)) <= 0.0:
							top = minf(top, own.v.length() * 0.9 + 1.4 + atraso * 1.5)
				else:
					var o := _mark(m)
					if o != null:
						var g := goal_of(1 - s)
						var near := smoothstep(HL * 0.95, HL * 0.35, o.dist(g))
						var folga := 1.5
						if self is Basket:
							# a um passe da bola nega a linha; a dois, afunda no garrafão para ajudar
							folga = lerpf(1.1, 3.0, smoothstep(5.0, 10.5, o.dist(hold)))
						to = to.lerp(o.p + (g - o.p).normalized() * folga, near * float(C["defesa"]))
						if livre:
							to = _fecha_linha(m, o, to, hold)
					if aberto and m == cobre and unit == null:
						# cobertura: o segundo homem fecha o caminho do gol atrás de quem dá o bote
						var g2 := goal_of(1 - s)
						to = hold + (g2 - hold).normalized() * (5.2 if aberto else 3.4)
						top = maxf(top, float(C["sprint"]) * 0.90) if tat.modo == "contra" else float(C["run"]) * 0.95
				if unit != null and not manual_press:
					to = unit.defend(self, m, to, hold, pb)
			var breaking := att and kind == "futebol" and pitch == "campo" and float(m.data.get("rompe", 0.0)) > 0.0
			if breaking:
				to = _rompe(m, s, dt)
				top = float(C["sprint"]) * 1.04
			elif tat.serve():
				if m != press_m:
					top = _ritmo(m, to, hold, top, att)
			elif m.dist(to) > 5.0:
				top = maxf(top, float(C["sprint"]) * 0.92)
			if unit != null and not manual_press:
				to = unit.steer(m, to, dt)
				top = unit.tempo(self, m, to, top, dt)
			to = _keep_out(m, to)
			to.x = clampf(to.x, -HW + 0.6, HW - 0.6)
			to.z = clampf(to.z, -HL + 0.6, HL - 0.6)
			var destination := to if self is Basket else _contorna(m, to, dt)
			if unit != null:
				# Um desvio para evitar contato também respeita as linhas.
				# A corrida cronometrada pode passar cedo e ser flagrada.
				if att and not breaking and limit != INF:
					destination.z = dz(s) * minf(destination.z * dz(s), limit - margin)
				destination.x = clampf(destination.x, -HW + 0.6, HW - 0.6)
				destination.z = clampf(destination.z, -HL + 0.6, HL - 0.6)
			m.go(destination, top)
			m.face = hold
			if tat.serve() and not self is Basket:
				# defensor perto da bola anda de lado e de costas, sem perder o lance de vista
				m.slide = not att and os >= 0 and m.dist(hold) < HL * 0.32


## Quem corre enxerga quem está no caminho e passa ao lado, em vez de trombar e deixar o empurra-empurra separar os dois.
## Olha o lugar onde cada um vai estar quando os dois se cruzarem, dez vezes por segundo, e guarda o desvio entre uma olhada e outra.
func _contorna(m: Mover, to: Vector3, dt: float) -> Vector3:
	if kind == "polo" or m.v.length() < 1.6:
		m.data.erase("desvio")
		return to
	var falta := float(m.data.get("desvio_t", 0.0)) - dt
	if falta <= 0.0:
		falta = 0.10 + 0.002 * float(int(m.data["i"]))
		var melhor := 0.0
		var sp := m.v.length()
		var f := m.v / sp
		var r := Vector3(-f.z, 0, f.x)
		for o: Mover in all:
			# quem vai ao homem da bola quer encostar nele: não desvia
			if o == m or o.air() or o.data.has("fora") or o == own and int(o.data["s"]) != int(m.data["s"]):
				continue
			var rel := (o.p - m.p).slide(Vector3.UP)
			if rel.length_squared() > 30.0 or rel.dot(f) <= 0.0:
				continue
			var vr := o.v - m.v
			var fecha := -rel.dot(vr) / maxf(rel.length(), 0.1)
			if fecha < 0.8:
				continue
			var quando := clampf(-rel.dot(vr) / maxf(vr.length_squared(), 0.1), 0.0, 1.1)
			if quando >= 1.1:
				continue
			var passa := rel + vr * quando
			var folga := 1.05 - passa.length()
			if folga <= 0.0:
				continue
			var lado := passa.dot(r)
			# de frente um para o outro, os dois saem pela própria direita
			var sinal := -signf(lado) if absf(lado) > 0.12 else 1.0
			melhor += sinal * folga * (1.0 - quando * 0.6) * 1.5
		m.data["desvio"] = clampf(melhor, -1.1, 1.1)
	m.data["desvio_t"] = falta
	var d := float(m.data.get("desvio", 0.0))
	if absf(d) < 0.05:
		return to
	var rumo := (to - m.p).slide(Vector3.UP)
	if rumo.length() < 1.2:
		return to
	var n := rumo.normalized()
	return m.p + (n + Vector3(-n.z, 0, n.x) * d).normalized() * rumo.length()


## O marcador que não está no homem da bola se põe entre ela e quem ele vigia: perto do passe, corta a linha; longe, só
## acompanha. Continua do lado do gol, para o atacante não receber nas costas dele.
func _fecha_linha(m: Mover, o: Mover, to: Vector3, hold: Vector3) -> Vector3:
	var d := o.dist(hold)
	if own == null or d < 3.0 or d > HL * 0.55:
		return to
	var u := clampf(1.0 - 2.4 / d, 0.55, 0.88)
	var linha := hold.lerp(o.p + o.v * 0.25, u)
	var peso := 0.34 * action_skill(m, "desarme") * (1.0 - smoothstep(HL * 0.30, HL * 0.55, d))
	if to.distance_to(linha) > HL * 0.20:
		return to
	return to.lerp(linha, peso)


## Ataque à profundidade: com o portador livre e de frente, um atacante parte entre dois zagueiros antes do passe. Quem
## sai cedo demais fica impedido, e quem demora a passar também o deixa lá.
func _pede_na_frente(s: int, dt: float) -> void:
	_rompe_t -= dt
	if _rompe_t > 0.0 or own == null or int(own.data["s"]) != s or fixo > 0.0 or own_t < 0.25 or own.busy() or own.data.gk:
		return
	_rompe_t = 0.42
	var pb := prog(s, own.p)
	if pb < 0.34 or pb > 0.84 or _pressure(own) > 0.62:
		return
	var passer := Vector3(sin(own.yaw), 0, cos(own.yaw))
	if passer.z * dz(s) < -0.18:
		return
	var L := Impedimento.linha(self, s) if Impedimento.vale(self) else []
	var melhor: Mover = null
	var nota := 1.01
	var gap_x := 0.0
	for m: Mover in M[s]:
		if m == own or m == ctl or m.data.has("fora") or m.busy() or (m.data["base"] as Vector2).y < 0.55 or float(m.data["stun"]) > 0.0:
			continue
		if float(m.data.get("rompe", 0.0)) > 0.15:
			return # preserva a segunda opção curta enquanto um ataca a última linha
		var x := Impedimento.margem(self, m, L) if not L.is_empty() else -3.0
		var d := own.dist(m.p)
		if x > 0.0 or x < -10.0 or d < 8.0 or d > 34.0 or m.v.z * dz(s) < -2.0:
			continue
		var gap := _brecha(m, s)
		var destination := Vector3(lerpf(m.p.x, gap, 0.42), 0, m.p.z + dz(s) * 6.5)
		var lane := _lane(own, destination)
		var facing := passer.dot(own.p.direction_to(destination))
		if lane < 0.95 or facing < 0.15 or x + maxf(0.0, m.v.z * dz(s)) * 0.18 > 0.20:
			continue
		var n := 0.45 - absf(d - 18.0) / 43.0 + action_skill(m, "visao") * 0.40
		n += smoothstep(0.95, 3.3, lane) * 0.42 + facing * 0.33 + float(m.data.get("gas", 1.0)) * 0.17
		if n > nota:
			nota = n
			melhor = m
			gap_x = gap
	if melhor != null:
		melhor.data["rompe"] = lerpf(0.96, 1.52, clampf(nota - 0.83, 0.0, 1.0))
		melhor.data["rompe_x"] = gap_x
		melhor.data["run"] = float(melhor.data.rompe)
		_stat("rupturas", s)


## Meio do vão mais largo da última linha perto de quem vai partir.
func _brecha(m: Mover, s: int) -> float:
	var xs: Array[float] = []
	for o: Mover in M[1 - s]:
		if not o.data["gk"] and not o.data.has("fora") and prog(s, o.p) > prog(s, m.p) - 0.05:
			xs.append(o.p.x)
	xs.append(-HW * 0.80)
	xs.append(HW * 0.80)
	xs.sort()
	var x := m.p.x
	var nota := -1e9
	for i in xs.size() - 1:
		var meio := (xs[i] + xs[i + 1]) * 0.5
		var n := minf(xs[i + 1] - xs[i], 14.0) - absf(meio - m.p.x) * 0.55 - absf(meio) * 0.12
		if n > nota:
			nota = n
			x = meio
	return x


func _rompe(m: Mover, s: int, dt: float) -> Vector3:
	var falta := float(m.data["rompe"]) - dt
	m.data["rompe"] = falta
	if own != null and rcv != m and Impedimento.vale(self) and Impedimento.margem(self, m) > 1.65:
		m.data["rompe"] = 0.0
		m.data["run"] = 0.0
		return Vector3(m.p.x, 0, dz(s) * (float(Impedimento.linha(self, s)[0]) - 0.95))
	m.data["run"] = maxf(float(m.data["run"]), 0.35)
	return Vector3(lerpf(m.p.x, float(m.data["rompe_x"]), 0.5), 0, m.p.z + dz(s) * 9.0)


## Futebol de 11 com a bola no campo de ataque: o lateral do lado da bola passa por fora de quem conduz, e quando a bola
## está na ponta a área se enche (primeiro pau, segundo pau, marca do pênalti e a sobra na entrada).
func _sobe_ataque(m: Mover, s: int, q: Vector2, pb: float, dt: float) -> Vector2:
	var b: Vector2 = m.data["base"]
	var vira := 1.0 if s == 0 else -1.0
	var bx := own.p.x / HW * vira              # lado da bola visto por quem ataca
	if b.y < 0.35 and absf(b.x) > 0.6 and signf(b.x) == signf(bx) and pb > 0.48 and pb < 0.86 and absf(bx) > 0.22:
		if tat.plans.is_empty() and float(m.data["run"]) <= 0.0 and rng.randf() < dt * 0.16:
			m.data["run"] = 3.2
		if float(m.data["run"]) > 0.0:
			return Vector2(signf(b.x) * 0.88, clampf(pb + 0.02, 0.0, 0.93))
	if absf(bx) > 0.42 and pb > 0.74 and b.y > 0.45:
		var perto := signf(b.x) == signf(bx) or absf(b.x) < 0.05
		if b.y > 0.70:
			if absf(b.x) < 0.05:
				return Vector2(signf(bx) * 0.10, 0.935)
			if not perto:
				return Vector2(-signf(bx) * 0.16, 0.925)
			return Vector2(signf(bx) * 0.30, 0.875)      # o ponta desse lado encurta para a tabela
		return Vector2(-signf(bx) * 0.05, 0.880) if not perto else Vector2(signf(bx) * 0.12, 0.815)
	return q


## Sem a bola, procura onde o passe chega: em volta da posição tática, o ponto com o caminho mais limpo, longe do marcador
## e sem amontoar com o colega. Quem está perto do portador encurta para dar apoio. Repensa a cada meio segundo.
func _desmarque(m: Mover, s: int, base: Vector3, dt: float) -> Vector3:
	var falta := float(m.data.get("des_t", 0.0)) - dt
	if falta > 0.0 and m.data.has("des"):
		m.data["des_t"] = falta
		return base + (m.data["des"] as Vector3)
	m.data["des_t"] = 0.46 + 0.05 * float(int(m.data["i"]) % 5)
	var e := clampf(HL / 52.5, 0.50, 1.0)         # na quadra e na areia tudo é mais perto
	var od := own.p.distance_to(base)
	if od > 38.0 * e:
		m.data["des"] = Vector3.ZERO
		return base
	var frente := Vector3(0, 0, dz(s))
	var melhor := Vector3.ZERO
	var nota := -1e9
	var pontos: Array[Vector3] = [Vector3.ZERO, Vector3(4.5, 0, 0) * e, Vector3(-4.5, 0, 0) * e, frente * 5.0 * e, -frente * 4.0 * e, (Vector3(4.0, 0, 0) + frente * 4.0) * e, (Vector3(-4.0, 0, 0) + frente * 4.0) * e]
	if od < 17.0 * e:
		# apoio curto: vem ao encontro, de lado para o portador
		var lado := (base - own.p)
		lado.y = 0.0
		pontos.append(own.p + lado.normalized() * 9.0 * e - base)
	var antes: Vector3 = m.data.get("des", Vector3.ZERO)
	for d: Vector3 in pontos:
		var c := base + d
		if absf(c.x) > HW - 1.2 or absf(c.z) > HL - 1.0:
			continue
		if Impedimento.vale(self) and prog(s, c) > maxf(1.0 - float(line[1 - s]) + 0.005, prog(s, own.p) + 0.02):
			continue           # impedido não serve
		var livre := 7.0 * e
		for o: Mover in M[1 - s]:
			if not o.data["gk"] and (kind != "futebol" or pitch != "campo" or not o.data.has("fora")):
				livre = minf(livre, o.dist(c))
		var n := livre / e * 0.16 + minf(_lane(own, c), 3.2) * 0.34 + (prog(s, c) - prog(s, base)) * 2.4 - d.length() / e * 0.045
		n -= 0.25 * smoothstep(1.5 * e, 5.0 * e, (d - antes).length())        # não muda de ideia por pouco
		for o: Mover in M[s]:
			if o != m and o != own and not o.data["gk"] and o.dist(c) < 7.0 * e and (kind != "futebol" or pitch != "campo" or not o.data.has("fora")):
				n -= 0.5 * (1.0 - o.dist(c) / (7.0 * e))
		if n > nota:
			nota = n
			melhor = d
	m.data["des"] = melhor
	return base + melhor


## Ninguém corre a toda o jogo inteiro: longe do lance o ajuste é andando ou no trote; perto dele, ou muito fora do lugar, corre.
## As distâncias acompanham o tamanho do campo. No contra-ataque, quem ataca na frente e quem defende atrasado vão a toda.
func _ritmo(m: Mover, to: Vector3, hold: Vector3, top: float, att: bool) -> float:
	var falta := m.dist(to)
	var run := float(C["run"])
	var sprint := float(C["sprint"])
	var L := HL if not self is Basket or HL > 12.0 else HL * 0.5
	var perto := 1.0 - smoothstep(L * 0.27, L * 0.74, m.dist(hold))
	var pressa := clampf(perto * 0.36 + smoothstep(1.0 + L * 0.055, 3.0 + L * 0.27, falta) * 0.74, 0.0, 1.0)
	if kind == "futebol" and pitch == "campo":
		pressa = clampf(perto * 0.27 + smoothstep(2.0 + L * 0.055, 3.5 + L * 0.27, falta) * 0.76, 0.0, 1.0)      # campo grande: caminha mais, longe do lance
	var s := int(m.data["s"])
	if own != null and tat.modo == "contra" and int(own.data["s"]) == tat.lado:
		if att:
			pressa = maxf(pressa, 0.95 if (m.data["base"] as Vector2).y > 0.60 or prog(s, m.p) > prog(s, hold) else 0.55)
		else:
			# recompõe: quem ficou para trás da bola volta correndo
			pressa = maxf(pressa, 1.0 if prog(1 - s, m.p) < prog(1 - s, hold) + 0.04 else 0.70)
	elif not att and prog(1 - s, hold) > 0.62:
		pressa = maxf(pressa, 0.45)          # time em perigo não anda
	var livre := lerpf(run * 0.30, run, smoothstep(0.10, 0.70, pressa))
	if pressa > 0.74 and falta > 2.0 + L * 0.045:
		livre = lerpf(run, sprint * 0.94, smoothstep(0.74, 1.0, pressa))
	return maxf(livre, top) if top > run + 0.1 else livre


## Uma enfiada reta pode cair longe mesmo com distância lateral zero.
## Mantém a arrancada até o alvo e reduz o ritmo ao chegar perto.
func _vai_buscar(m: Mover) -> float:
	var d := Vector2(bv.x, bv.z)
	var r := Vector2(m.p.x - bp.x, m.p.z - bp.z)
	var fora := absf(r.x * d.y - r.y * d.x) / maxf(d.length(), 0.5)      # distância até a linha do passe
	var urgency := maxf(_pressure(m), smoothstep(1.2, 4.0, fora))
	if kind == "futebol" and pitch == "campo" and rcv == m and float(m.data.get("run", 0.0)) > 0.0:
		var lead := Vector2(receive_at.x - m.p.x, receive_at.z - m.p.z).dot(d.normalized())
		urgency = maxf(urgency, smoothstep(0.35, 1.8, lead))
	return lerpf(float(C.run) * 0.62, float(C.sprint), urgency) * _pace(int(m.data.s))


## O rival nunca corre mais do que o corpo dele permite. No fácil ele demora a embalar; no difícil sai junto com você.
func _pace(s: int) -> float:
	return 1.0 if s == 0 else minf(1.0, byd(0.86, 0.97, 1.0) * lerpf(0.96, 1.02, lv()))


## Ninguém pisa na área do goleiro no handebol, no polo e no lacrosse.
func _keep_out(m: Mover, to: Vector3) -> Vector3:
	var r := float(C["area"])
	if r <= 0.0 or m.data["gk"]:
		return to
	for g: Vector3 in [goal_of(0), goal_of(1)]:
		var c := Vector3(clampf(to.x, -float(C["gw"]), float(C["gw"])), 0, g.z)
		var v := Vector3(to.x, 0, to.z) - c
		if v.length() < r + 0.15:
			if v.length() < 0.05:
				v = Vector3(0, 0, -signf(g.z))
			to = c + v.normalized() * (r + 0.15)
	return to


## Divide a marcação: cada atacante perigoso fica com um defensor só, sem dois no mesmo.
func _assign(s: int, unit: FootballLines = null) -> void:
	var os := 1 - s
	var atk: Array = []
	for o: Mover in M[os]:
		if not o.data["gk"] and o != own and not o.data.has("fora") and (unit == null or o != rcv):
			atk.append([prog(os, o.p) - absf(o.p.x) / HW * 0.12, o])
	atk.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var press_m := unit.presser if unit != null else (_nearest(s, own.p) if own != null and own.data["s"] == os else null)
	var free: Array = []
	for m: Mover in M[s]:
		pairs.erase(m)
		if unit != null and (m == press_m or m == unit.cover or m == ctl or float(m.data.stun) > 0.0):
			pairs[m] = null
			continue
		if not m.data["gk"] and m != press_m and not m.data.has("fora"):
			free.append(m)
	for q: Array in atk:
		var o: Mover = q[1]
		var b: Mover = null
		var bd := 1e9
		for m: Mover in free:
			var d := m.dist(o.p)
			if unit != null:
				# Dá prioridade a quem intercepta o caminho para a meta
				# sem atravessar a linha inteira de marcação.
				var target := o.p + o.v * 0.28 + o.p.direction_to(goal_of(os)) * 1.6
				var zone := absf((m.data.base as Vector2).x * HW * -dz(s) - target.x)
				d = m.dist(target) + 0.17 * zone
			if d < bd:
				bd = d
				b = m
		if b == null:
			break
		pairs[b] = o
		free.erase(b)
	# quem sobrou guarda o espaço: antes ia no atacante mais perto e meia defesa se empilhava no mesmo lugar
	for m: Mover in free:
		pairs[m] = null


## Adversário que este defensor deve vigiar.
func _mark(m: Mover) -> Mover:
	if pairs.has(m):
		var o: Mover = pairs[m]
		if o != null and o != own and not o.data.has("fora") and o.dist(m.p) < HL * 0.6:
			return o
		return null
	var b: Mover = null
	var bd := HL * 0.45
	for o: Mover in M[1 - int(m.data["s"])]:
		if o.data["gk"] or o == own or o.data.has("fora"):
			continue
		var d := o.dist(m.p) + absf(float(int(o.data["i"]) - int(m.data["i"]))) * 0.05
		if d < bd:
			bd = d
			b = o
	return b


func _keepers(_dt: float) -> void:
	if not has_gk:
		return
	for s in 2:
		var gk: Mover = M[s][0]
		if gk.busy() and gk.freeze:
			continue
		if own == gk:
			gk.go(gk.p)
			continue
		var g := goal_of(1 - s)
		if kind == "futebol":
			if shot.has("read") and int(shot["gk"]) == s:
				continue
			var manual: bool = s == 0 and Ctl.held("l") and (own == null or own.data.s != s)
			if FootballRead.sweep(self, s, manual):
				gk.go(chase_p[s], float(C.sprint))
				gk.face = bp
			else:
				FootballRead.guard(self, s, manual)
			continue
		if own == null and chase[s] == gk and shot.is_empty() and st == "jogo" and bp.distance_to(g) < 13.0:
			gk.go(chase_p[s], float(C["sprint"]))
			gk.face = bp
			continue
		var b := own.p if own != null else bp
		var v := b - g
		v.y = 0.0
		var to := g + v.normalized() * minf(float(C["gk"]), v.length() * 0.35)
		to.x = clampf(to.x, -float(C["gw"]) * 0.8, float(C["gw"]) * 0.8)
		gk.go(to, 4.6 if kind != "polo" else 1.8)
		gk.face = b


## Robô com a bola: chuta, passa ou conduz.
func _ai_owner(dt: float) -> void:
	if own == null or own == ctl or not pend.is_empty():
		return
	var m := own
	var s: int = m.data["s"]
	m.data["dec"] = float(m.data["dec"]) - dt
	if m.data.has("cut"):
		return
	if fixo > 0.0:
		m.go(m.p)
		if own_t > 0.8:
			_ai_piece(m)
		return
	if m.data["gk"]:
		m.go(m.p)
		if own_t > 1.1:
			var o := _option(m)
			if kind == "futebol" and (o[0] == null or _pressure(o[0]) > 0.30 or _lane(m, (o[0] as Mover).p) < 1.7 or _pressure(m) > 0.55):
				# saída curta marcada: não entrega a bola na porta do gol, manda longa para quem tem mais espaço
				var longe: Mover = null
				var nota := -1e9
				for c: Mover in M[s]:
					if c == m or c.data.has("fora") or m.dist(c.p) < HL * 0.5:
						continue
					var n := -_pressure(c) * 2.0 - absf(m.dist(c.p) - HL * 0.85) / HL - absf(c.p.x) / HW * 0.3
					if n > nota:
						nota = n
						longe = c
				if longe != null:
					_pass(m, longe, true)
					return
			if o[0] != null:
				_pass(m, o[0], m.dist((o[0] as Mover).p) > HL * 0.55)
		return
	var g := goal_of(s)
	if tat.serve():
		_com_a_bola(m, s, g, dt)
		return
	var d := m.dist(g)
	var pr := _pressure(m)
	if float(m.data["dec"]) <= 0.0:
		m.data["dec"] = rng.randf_range(0.28, 0.5)
		var q := _quality(m)
		# no futebol e no hóquei o rival chuta de mais longe e com mais vontade: conduzindo até a cara do gol, perdia a bola antes
		if rng.randf() < q * lerpf(0.75, 1.25, skill(m)) * (byd(1.2, 1.7, 2.0) if s == 1 and kind in ["futebol", "hoquei"] else 1.0):
			_shoot(m, _corner(s), rng.randf_range(0.15, 0.72))
			return
		var o := _option(m)
		# Na quadra o pivô segura a marcação e solta para o ala livre.
		if pitch=="futsal" and pr>0.36 and o[0]!=null:
			var teammate := o[0] as Mover
			if _lane(m,teammate.p)>1.12 and _pressure(teammate)+0.08<pr and m.dist(teammate.p)<12.0:
				_pass(m,teammate)
				m.data["run"] = 1.55
				return
		var want := 0.10 + 0.65 * pr + (0.25 if not D.is_empty() and own_t > 1.0 else 0.0) + (0.4 if own_t > 3.5 else 0.0)
		if o[0] != null and rng.randf() < want and (float(o[1]) > 1.4 or pr > 0.7):
			_pass(m, o[0], _lane(m, (o[0] as Mover).p) < 1.0 and rng.randf() < 0.6)
			return
		if pr > 0.6 and rng.randf() < drib * action_skill(m, "drible" if kind in ["basquete","3x3"] else "conducao"):
			if kind in ["futebol", "basquete", "3x3"] and float(m.data["cool"]) <= 0.0:
				var axis := (g - m.p).normalized().cross(Vector3.UP)
				axis *= BallStyle.cut_side(m, _lane(m, m.p + axis*3.0), _lane(m, m.p - axis*3.0), kind != "futebol")
				if absf(m.p.x+axis.x*2.7)>HW-0.6:
					axis = -axis
				_cut(m, axis)
				if pitch=="futsal" and not m.data.cut.get("especial",false) and _lane(m,m.p+axis*2.15)>0.85:
					_croqueta(m)
			else:
				m.data["burst"] = 0.45
		m.data["desv"] = rng.randf_range(-1, 1)
	# conduzir para o gol, desviando de quem está na frente
	var dir := (g - m.p)
	dir.y = 0.0
	dir = dir.normalized()
	for o: Mover in M[1 - s]:
		var v := m.p - o.p
		var l := Vector2(v.x, v.z).length()
		if l < 4.0 and l > 0.01 and not o.data["gk"]:
			dir += Vector3(v.x, 0, v.z) / l * (4.0 - l) * 0.28
	dir += dir.cross(Vector3.UP) * float(m.data.get("desv", 0.0)) * 0.35
	var to := _keep_out(m, m.p + dir.normalized() * 3.0)
	to.x = clampf(to.x, -HW + 0.8, HW - 0.8)
	to.z = clampf(to.z, -HL + 0.8, HL - 0.8)
	m.go(to, (float(C["sprint"]) * 1.1 if float(m.data["burst"]) > 0.0 else lerpf(float(C["run"]), float(C["sprint"]), 0.45)) * (0.97 if s == 0 else _pace(s)))
	m.face = g


## O robô executa o que a Tatica decidiu: finaliza, passa, dribla ou leva a bola.
func _com_a_bola(m: Mover, s: int, g: Vector3, dt: float) -> void:
	_ve_o_bote(m, s)
	if float(m.data["dec"]) <= 0.0:
		m.data["dec"] = rng.randf_range(0.26, 0.46)
		m.data["desv"] = rng.randf_range(-1, 1)
		var o := tat.pensa(m)
		match str(o["acao"]):
			"chuta":
				_shoot(m, _corner(s), rng.randf_range(0.15, 0.72))
				return
			"passa":
				_pass(m, o["alvo"], bool(o["alto"]))
				if pitch == "futsal" or kind in ["handebol", "3x3"]:
					m.data["run"] = maxf(float(m.data["run"]), 1.1) if rng.randf() < 0.5 else float(m.data["run"])
				return
			"finta":
				if kind in ["futebol", "basquete", "3x3"] and float(m.data["cool"]) <= 0.0:
					var axis := (g - m.p).normalized().cross(Vector3.UP)
					axis *= BallStyle.cut_side(m, _lane(m, m.p + axis*3.0), _lane(m, m.p - axis*3.0), kind != "futebol")
					if absf(m.p.x+axis.x*2.7)>HW-0.6:
						axis = -axis
					if kind == "futebol" and m != ctl and rng.randf() < 0.30 * smoothstep(0.55, 0.95, action_skill(m, "conducao")):
						if rng.randf() < 0.65:
							DribleCampo.roleta(self, m, signf(axis.dot(Vector3(-cos(m.yaw), 0, sin(m.yaw))) + 0.001))
						else:
							DribleCampo.chapeu(self, m, Vector3(sin(m.yaw), 0, cos(m.yaw)))
						return
					_cut(m, axis)
					if pitch=="futsal" and not m.data.cut.get("especial",false) and _lane(m,m.p+axis*2.15)>0.85:
						_croqueta(m)
				else:
					m.data["burst"] = 0.45
	var r := tat.rumo(m, dt)
	var to := _keep_out(m, r[0])
	# freia antes da linha: com arrancada de gente, quem vem embalado precisa de mais espaço
	var beira := 0.9 + absf(m.v.x) * 0.22
	to.x = clampf(to.x, -HW + beira, HW - beira)
	to.z = clampf(to.z, -HL + 0.8, HL - 0.8)
	var vel := float(C["sprint"]) * 1.1 if float(m.data["burst"]) > 0.0 else float(r[1])
	m.go(to, vel * (0.97 if s == 0 else _pace(s)))
	m.face = g if tat.modo != "arma" else m.p + ((g - m.p).normalized() + (to - m.p).normalized() * 0.5) * 4.0


## Quem tem boa leitura percebe o marcador partindo e resolve antes de ele chegar: solta a bola ou sai de lado. A reação leva o
## tempo de uma pessoa, e quem lê pior às vezes nem vê.
func _ve_o_bote(m: Mover, s: int) -> void:
	var vem := false
	for o: Mover in M[1 - s]:
		if float(o.data.get("bote", 0.0)) > 0.0 and o.dist(m.p) < 2.8 and float(o.data["stun"]) <= 0.0:
			vem = true
			break
	if not vem:
		m.data.erase("viu_bote")
	elif not m.data.has("viu_bote"):
		m.data["viu_bote"] = true
		if rng.randf() < 0.30 + 0.55 * action_skill(m, "visao"):
			m.data["dec"] = minf(float(m.data["dec"]), 0.12)
			m.data["solta"] = 0.0


## Robô na bola parada.
func _ai_piece(m: Mover) -> void:
	var s: int = m.data["s"]
	var d := m.dist(goal_of(s))
	match str(kick["tipo"]):
		"penalti":
			_shoot(m, (1.0 if rng.randf() < 0.5 else -1.0) * rng.randf_range(0.45, 0.92), rng.randf_range(0.2, 0.6))
			return
		"falta":
			if kind == "futebol" and d < 24.0 and rng.randf() < 0.7:
				_shoot(m, (1.0 if rng.randf() < 0.5 else -1.0) * rng.randf_range(0.5, 0.95), rng.randf_range(0.5, 0.72))
				return
	var o := _cross_to(s) if str(kick["tipo"]) == "escanteio" or str(kick["tipo"]) == "falta" and kind == "futebol" and d < 34.0 else null
	if o != null:
		_pass(m, o, true)
		return
	var q := _option(m)
	if q[0] != null:
		_pass(m, q[0], m.dist((q[0] as Mover).p) > HL * 0.5)


## Companheiro na área para o cruzamento.
func _cross_to(s: int) -> Mover:
	var best: Mover = null
	var high := -INF
	for o: Mover in M[s]:
		if o==own or o.data.gk or o.data.has("fora") or o.dist(goal_of(s))>12.0 or float(o.data.stun)>0.0:
			continue
		var height := float(o.a.info.get("spec",{}).get("altura",1.76))
		var space := 1.0-_pressure(o)
		var center := absf(o.p.x+o.v.x*0.40)
		var value := 1.6*space+2.1*(height-1.78)-0.12*center-absf(o.dist(goal_of(s))-6.0)*0.07
		if kind == "futebol":
			value += 0.78 * action_skill(o, "cabeceio")
		if value>high:
			best = o
			high = value
	return best


## Correr com a bola na mão até a linha, fugindo de quem vem (rugby e flag).
func _run_line(m: Mover) -> void:
	var s: int = m.data["s"]
	var dir := Vector3(0, 0, dz(s)) * 1.15
	for o: Mover in M[1 - s]:
		var v := m.p - o.p
		v.y = 0.0
		var l := v.length()
		if l < 7.0 and l > 0.01 and float(o.data["stun"]) <= 0.0 and v.z * dz(s) < 1.0:
			dir += Vector3(v.x, 0, v.z * 0.25) / l * (7.0 - l) * 0.26
	dir.x -= signf(m.p.x) * smoothstep(HW * 0.72, HW, absf(m.p.x)) * 2.2
	m.go(m.p + dir.normalized() * 4.0, (float(C["sprint"]) * (1.12 if float(m.data["burst"]) > 0.0 else 0.96)) * (0.96 if s == 0 else _pace(s)))
	m.face = m.p + dir * 5.0


func _corner(s: int) -> float:
	var gk: Mover = M[1 - s][0]
	var c := -signf(gk.p.x) if absf(gk.p.x) > 0.25 else (1.0 if rng.randf() < 0.5 else -1.0)
	return c * rng.randf_range(0.55, 0.98)


## Vale a pena chutar? 0..1 por decisão.
func _quality(m: Mover) -> float:
	var s: int = m.data["s"]
	var g := goal_of(s)
	var d := m.dist(g)
	var A := float(C["alcance"])
	if d > A:
		return 0.0
	var ang := atan2(absf(m.p.x), absf(g.z - m.p.z))
	var q := pow(1.0 - (d - float(C["area"])) / maxf(A - float(C["area"]) + 0.5, 1.0), {"hoquei": 0.45, "polo": 0.8}.get(kind, 1.1) as float)
	q *= 1.0 - smoothstep(0.9, 1.4, ang)
	q *= lerpf(0.45, 1.0, smoothstep(0.3, 1.3, _lane(m, g)))
	# ataque demorado: o juiz marca jogo passivo, então o time arrisca
	if not D.is_empty():
		q += smoothstep(7.0, 15.0, float(poss[s])) * 0.5 * (1.0 - smoothstep(0.9, 1.3, ang))
	return clampf(q, 0.0, 1.0)


func _protected_keeper(m: Mover) -> bool:
	return m.data.gk and (kind!="futebol" or m.data.get("caught",false))


func _press(_dt: float) -> void:
	if own == null or safe > 0.0 or _protected_keeper(own):
		return
	for m: Mover in M[1 - int(own.data["s"])]:
		if own == null or own.data["s"] == m.data["s"]:
			return
		if kind == "futebol" and pitch == "campo" and (m.data.has("fora") or m.busy()):
			continue
		if m == ctl or m.data["gk"] or float(m.data["cool"]) > 0.0 or float(m.data["stun"]) > 0.0:
			continue
		if kind=="futebol" and pitch=="campo" and not m.busy() and m.v.length()>3.3 and m.dist(bp)<2.25 and m.dist(bp)>1.30:
			var toward := (bp-m.p).slide(Vector3.UP).normalized()
			var exposed := toward.dot(m.v.normalized())>0.84 and m.dist(bp)+0.18<m.dist(own.p)
			if exposed and absf(m.p.z)<HL-16.7 and rng.randf()<0.8*_dt*skill(m):
				_tackle(m,true)
				continue
		if tat.serve():
			if m.dist(own.p) < 1.45 and float(m.data.get("bote", 0.0)) > 0.0:
				m.data["cool"] = rng.randf_range(0.7, 1.3)
				m.data["bote"] = 0.0
				_tackle(m)
			continue
		if m.dist(own.p) < 1.35:
			m.data["cool"] = rng.randf_range(0.7, 1.3)
			if rng.randf() < 0.55:
				_tackle(m)


# ------------------------------------------------------------------ corpos, bola e tacos

## Para onde o atleta olha. Quem conduz ergue a cabeça para procurar o passe e só baixa os olhos perto do toque;
## quem está sem a bola acompanha a jogada e, de tempos em tempos, confere por cima do ombro quem está por perto.
func _olhar(m: Mover) -> Vector3:
	var na_bola := bp + Vector3(0, 0.1, 0)
	if st != "jogo" or kind == "polo" or bool(m.data.get("gk", false)):
		return na_bola
	var i := int(m.a.info.get("semente", m.data.get("i", 0))) % 97
	var ritmo := fposmod(t * (0.92 + 0.0016 * i) + i * 0.37, 4.6)
	if m == own:
		# Acompanha o domínio e a bola que escapou. Entre dois toques,
		# atletas com visão de jogo identificam o alvo mais cedo.
		var vision := clampf(action_skill(m, "visao"), 0.0, 1.0)
		var touch := float(m.data.get("leva", {}).get("marca", -1.0))
		if own_t < lerpf(0.34, 0.14, vision) or m.busy() or m.dist(bp) > 1.12:
			return na_bola
		if ritmo < lerpf(1.60, 0.72, vision) or touch >= 0.0 and vision < 0.58:
			return na_bola
		for o: Mover in M[1 - int(m.data["s"])]:
			if not o.data.has("fora") and o.dist(m.p) < 1.7:
				return na_bola if ritmo < 3.7 or touch >= 0.0 else o.p + Vector3.UP * 1.22
		var frente := Basis(Vector3.UP, m.yaw) * Vector3.BACK
		var alvo := m.p + frente * 14.0
		var melhor := 0.35
		for c: Mover in M[int(m.data["s"])]:
			if c.data.has("fora"):
				continue
			var d := c.p + c.v * (0.25 * vision) - m.p
			var k := d.normalized().dot(frente) - absf(d.length() - minf(14.0, HL * 0.5)) * 0.02
			if c != m and k > melhor:
				melhor = k
				alvo = m.p + d
		return alvo + Vector3(0, 1.45, 0)
	if ritmo > 0.55 or m.dist(bp) < 7.0 or bp.y > 1.2 and m.dist(bp) < 16.0:
		return na_bola
	if m == rcv:
		return na_bola
	var perto: Mover = null
	for o: Mover in M[1 - int(m.data["s"])]:
		if not o.data.has("fora") and (perto == null or o.dist(m.p) < perto.dist(m.p)):
			perto = o
	return perto.p + Vector3(0, 1.4, 0) if perto != null and perto.dist(m.p) < 14.0 else na_bola


func _step_one(m: Mover, dt: float) -> void:
	if kind == "polo":
		_swimmer(m, dt)
		return
	if float(m.data["area_ok"] if m.data.has("area_ok") else 0.0) <= 0.0 and m.y <= 0.02 and pend.get("m") != m:
		var k := _keep_out(m, m.p)
		if float(C["area"]) > 0.0 and k.distance_to(m.p) > 0.02 and not m.data["gk"]:
			m.p = m.p.move_toward(Vector3(k.x, m.p.y, k.z), dt * 7.0)
	m.watch = _olhar(m)
	var acceleration := m.acc
	if m == ctl and tat.serve() and kind != "polo":
		m.acc *= 1.22                     # quem está na mão da pessoa responde um pouco mais vivo
	if rain > 0.0 and kind == "futebol" and not m.air():
		m.acc *= 1.0-rain*(0.11+0.065*smoothstep(1.0,6.0,m.v.length()))
	if m.data.has("deslize"):
		var slide: Dictionary = m.data.deslize
		slide.age += dt
		var elapsed: float = slide.age
		if elapsed >= 0.60 or m._fall_t >= 0.0 or st!="jogo" or own==m:
			m.data.erase("deslize")
		else:
			var direction: Vector3 = slide.axis
			var drag := 3.28 if pitch=="areia" else (2.84 if pitch=="futsal" else 2.3-0.48*rain)
			var velocity := float(slide.speed)*maxf(0.0,1.0-elapsed*drag)
			m.v = direction*velocity
			m.go(m.p+direction,velocity)
			m.face = m.p + direction
	if tat.serve() and st == "jogo" and not m.air() and not m.data.has("deslize") and (m != ctl or Ctl.bot_on or Ctl.dir.length() < 0.2):
		# quem corre para a linha sente a linha: vai tirando a velocidade de lado antes de pisar fora
		var fora := m.v.x * signf(m.p.x)
		if fora > 0.0:
			var cabe := sqrt(2.0 * 7.5 * maxf(0.0, HW - 0.45 - absf(m.p.x)))
			if fora > cabe:
				m.v.x = signf(m.p.x) * move_toward(fora, cabe, 26.0 * dt)
	var busca: Array = Conducao.corpo(self, m, dt) if own == m and Conducao.vale(self, m) else []
	m.step(dt, draw_anim)
	if not busca.is_empty():
		m.goal = busca[0]
		m.top = busca[1]
	m.acc = acceleration
	if m.data.has("deslize"):
		_slide_hit(m,m.data.deslize,dt)
	elif m.data.has("reach_play"):
		_reach_hit(m)
	if m.data["gk"] and m.busy() and m.k > 0.9 and m.freeze:
		m.freeze = false
	if draw_anim and m.data.has("stick"):
		_stick(m, dt)


## A bola inteira cruza primeiro uma das duas linhas. Na diagonal perto
## da bandeira, a primeira interseção distingue lateral de tiro de meta.
func _carried_line(m: Mover, from: Vector3) -> void:
	if st != "jogo" or fixo > 0.0 or _throwing() or not pend.is_empty():
		return
	var dx := HW + float(C.R)
	var dz_line := HL + float(C.R)
	var side := INF
	var end := INF
	if absf(bp.x) > dx:
		side = clampf((dx - signf(bp.x) * from.x) / maxf(0.0001, absf(bp.x - from.x)), 0.0, 1.0)
	if absf(bp.z) > dz_line:
		end = clampf((dz_line - signf(bp.z) * from.z) / maxf(0.0001, absf(bp.z - from.z)), 0.0, 1.0)
	if side < end:
		_out_side(from.lerp(bp, side), int(m.data.s))
	elif end < INF:
		bv = m.data.get("carry_v", m.v)
		_let_go(m)
		# Se ganhou a bola já em cima da linha, ainda vale a travessia.
		if absf(from.z) >= dz_line:
			from.z = clampf(from.z, -HL, HL)
		_end_line(from)


func _place_ball(dt: float) -> void:
	var from := bp
	if own != null:
		var m := own
		var f := Vector3(sin(m.yaw), 0, cos(m.yaw))
		var r := Vector3(-f.z, 0, f.x)
		var sp := m.v.length()
		var to := bp
		if Conducao.vale(self, m):
			_leva(m, from, dt)
			_mostra_bola(dt)
			return
		m.data.erase("leva")
		match str(C["modo"]):
			"pe":
				if pend.get("tipo") == "cabeca" and m.data.has("header_from"):
					var brow := m.p + Vector3.UP*(m.y + float(m.a.info.get("spec",{}).get("altura",1.76))-0.045)
					to = (m.data.header_from as Vector3).lerp(brow+f*0.21,smoothstep(0,float(m.data.apex),t-float(m.data.header_time)))
				elif pend.get("m") == m and pend.get("tipo") == "alto":
					bp = LanceAlto.passo(self, m, dt)
					to = bp
				elif pend.get("m") == m and pend.has("bola"):
					m.data.erase("mata")
					bp = PeNaBola.rola(pend)
					to = bp
				elif m.data.has("mata") and pend.is_empty() and not m.data.has("cut") and not m.data.get("caught", false) and DominaAlto.passo(self, m, dt):
					to = bp
				elif _corrida(m):
					to = Vector3(kick["pos"].x, float(C["R"]), kick["pos"].z)
				elif m.data.get("caught",false):
					if pend.get("tipo") in ["lancamento", "rolada"]:
						# A mão já conduz a bola até a altura de soltura antes do passe.
						var pass_from := m.p + Basis(Vector3.UP, m.yaw) * Vector3(-0.19, 1.93 if pend.tipo == "lancamento" else 0.13, 0.70)
						var hand := m.a.palm(1) + f * 0.085 if draw_anim else m.p + f * 0.32 + Vector3.UP * (1.21 + m.y)
						to = hand.lerp(pass_from, 1.0 - smoothstep(0.02, 0.22, float(pend.t)))
					elif not draw_anim:
						to = m.p + f * 0.32 + Vector3.UP * (1.21 + m.y)
					else:
						to = (m.a.palm(0)+m.a.palm(1))*0.5+f*0.046
				elif _throwing():
					to = Restart.throw_position(m, float(pend.get("t", 0.17)))
				else:
					m.data.erase("caught")
					var gap := _touch(m, sp, dt)
					var roll: Vector3 = m.data.get("roll_axis",f)
					var direction := f if m.busy() or sp < 0.7 else m.v.normalized()
					var turn := 38.0 if float(m.data.get("toque",0.0)) > 0.05 or not pend.is_empty() else 8.5
					var bend := roll.signed_angle_to(direction,Vector3.UP)
					roll = roll.rotated(Vector3.UP,bend * (1.0-exp(-turn*dt)))
					m.data["roll_axis"] = roll
					var off := float(m.data.get("foot_side",-0.065))
					var side_goal := float(m.data.get("stride", -1.0)) * 0.084
					off = lerpf(off,side_goal,1.0-exp(-dt*16.0))
					m.data["foot_side"] = off
					to = m.p + roll * gap + r * off + Vector3.UP * float(C["R"])
					if m.data.has("cut"):
						var cut: Dictionary = m.data["cut"]
						var u := float(cut["t"]) / float(cut["len"])
						var sweep := smoothstep(0.16,0.62,u)
						var side := float(cut["side"]) * sin(PI*u)
						if cut.has("roleta"):
							to = DribleCampo.bola_roleta(m, cut, float(C.R))
						elif cut.has("pisada"):
							to = DribleCampo.bola_pisada(m, cut, float(C.R))
						elif cut.get("pedal",false):
							var release := smoothstep(0.53,0.92,u)
							var start := m.p + f*0.345 + Vector3.UP*float(C.R)
							to = start.lerp(to + r*side*0.25,release)
						elif cut.has("troca"):
							var q := clampf((float(cut.t)-float(cut.troca))/0.41,0.0,1.0)
							var across := lerpf(-0.21,0.35,smoothstep(0.04,0.59,q))
							var target := m.p+f*(0.34+0.14*q)+r*float(cut.side)*across+Vector3.UP*float(C.R)
							to = to.lerp(target,smoothstep(0.0,0.15,q)*(1.0-smoothstep(0.72,1.0,q)))
						elif cut.get("ritmo",false):
							var draw := smoothstep(0.0,0.46,u)*(1.0-smoothstep(0.48,0.93,u))
							to = to.lerp(m.p + f*0.12 + r*float(cut.side)*0.25+Vector3.UP*float(C.R),draw)
							to += r*side*0.24*smoothstep(0.48,0.70,u)
						elif cut.get("especial",false):
							to += r * side * lerpf(-0.56,0.68,smoothstep(0.32,0.55,u))
						else:
							to += r * side * lerpf(-0.31,0.43,sweep)
						if not cut.get("ritmo",false) and not cut.has("troca") and not cut.get("pedal",false) and not cut.has("roleta") and not cut.has("pisada"):
							to -= f * sin(PI*u) * (0.61 if cut["back"] else 0.17)
			"mao":
				if m.busy() or (sp < 0.8 and (own_t < 0.6 or charge >= 0.0 or kind == "handebol")):
					# O arremesso gravado parte da mão direita. Fora do gesto,
					# mantém o lado do domínio até preparar o arremesso.
					var hand := 1 if m.busy() or float(m.data.get("lado", 1.0)) > 0.0 else 0
					var sign_hand := 1.0 if hand == 1 else -1.0
					to = m.a.palm(hand) + m.a.global_basis * Vector3(-0.02 * sign_hand, 0.03, 0.07) if draw_anim else m.p + r * 0.25 * sign_hand + f * 0.30 + Vector3.UP * (1.3 + m.y)
					m.data.erase("court_flight")
				else:
					to = _floor_dribble(m, bp, _bounce(m, f, r, sp, dt), dt)
			"braco":
				if m.busy() and draw_anim:
					to = m.a.palm(1) + m.a.global_basis * Vector3(0.05, 0.03, 0.05)
				else:
					to = m.p + f * 0.20 + r * 0.24 + Vector3.UP * (1.12 * m.a.hip_h / 0.95 + m.y)
			"taco":
				to = m.data.get("tip", m.p + f * 0.75) as Vector3 + f * 0.06
				to.y = float(C["R"])
			"rede":
				to = m.data.get("tip", m.p + Vector3.UP * 1.7) as Vector3
			"agua":
				if float(m.data["sw"]) >= 0.0 or sp < 0.7:
					to = m.a.palm(1) + Vector3.UP * 0.06 if draw_anim else m.p + Vector3.UP * 0.4
				else:
					to = m.p + f * 0.95 + Vector3.UP * (Y_POOL + 0.03)
		var rate := 26.0 if own_t < 0.25 else 60.0
		if own_t < 0.25 and m.data.has("recebe"):
			rate = 13.0              # o pé recua com a bola: ela morre no domínio em vez de grudar
		# Impede que o domínio de uma bola alta atravesse o corpo em um quadro.
		var follow := (to - bp) * (1.0 - exp(-dt * rate))
		bp = to if m.data.has("court_flight") and kind == "handebol" else bp + follow.limit_length((18.0 + sp) * dt)
		if kind == "futebol":
			m.data["carry_v"] = ((bp - from) / maxf(dt, 0.0001)).limit_length(15.0)
			_carried_line(m, from)
	_mostra_bola(dt)


## A bola nos pés de quem corre com ela.
func _leva(m: Mover, from: Vector3, dt: float) -> void:
	if not Conducao.passo(self, m, dt):
		_let_go(m)
		lock = 0.05
		rcv = m                      # escapou, mas é ele quem está mais perto e olhando para ela
		_stat("escapadas", int(m.data.s))
		return
	m.data["carry_v"] = ((bp - from) / maxf(dt, 0.0001)).limit_length(15.0)
	_carried_line(m, from)


func _mostra_bola(dt: float) -> void:
	if not draw_anim:
		return
	if is_instance_valid(fora):
		fora.step(dt)
	ball.visible = not (st == "parada" and st_t < float(kick.get("espera", 0.0)))
	if has_gk:
		NetCloth.ball(bp, (bp - ball.position) / maxf(dt, 0.0001), float(C["R"]), dt)
	if C["modo"] in ["pe", "mao"]:
		_ball_limbs(dt)
	repoe.maos()
	var mv := bp - ball.position
	ball.position = bp
	var R := float(C["R"])
	if own == null and kind in ["basquete", "3x3"] and bspin.length_squared() > 0.01:
		ball.rotate(bspin.normalized(), bspin.length() * dt)
	elif mv.length() > 0.001 and mv.length() < 2.0 and not C["modo"] in ["rede", "braco"]:
		var ax := Vector3.UP.cross(mv)
		if ax.length() > 1e-5:
			ball.rotate(ax.normalized(), mv.length() / maxf(R, 0.05) * (1.0 if bp.y < R * 2.0 else 0.35))
	if C["modo"] == "braco":
		# bola oval: gira no próprio eixo no passe e aponta para onde vai
		var ax := bv if own == null and bv.length() > 2.0 else (Vector3(sin(own.yaw), 0.35, cos(own.yaw)) if own != null else Vector3(1, 0, 0.2))
		ball.basis = Basis(Quaternion(Vector3(0, 0, 1), ax.normalized())) * Basis(Vector3(0, 0, 1), t * (22.0 if own == null and bv.length() > 5.0 else 0.0))


## Condução: a bola é tocada à frente, rola perdendo velocidade e o jogador a alcança. Quanto mais rápido, mais longe do pé.
func _touch(m: Mover, sp: float, dt: float) -> float:
	var gap := float(m.data.get("gap", 0.4))
	var gv := float(m.data.get("gv", 0.0))
	var active := float(m.data.get("toque",0.0))
	m.data["toque"] = maxf(0.0,active-dt)
	if m.busy() or sp < 0.7 or active <= 0.0:
		m.data.erase("mira")
	if m.busy() or sp < 0.7:
		gap = lerpf(gap, 0.31, 1.0 - exp(-dt * 14.0))
		gv = sp
	else:
		if kind == "futebol":
			var motion := FootballTouch.roll(gv, turf_drag, dt)
			gv = motion.y
			gap += motion.x - sp * dt
		else:
			gv -= (gv * turf_drag + 1.4) * dt
			gap += (gv - sp) * dt
		var hora := gap < 0.34 and gv <= sp
		if kind == "futebol" and draw_anim:
			# com o atleta na tela o toque espera o pé que vem de trás; se a passada não ajudar, a bola não entra no corpo
			var pe := PeNaBola.passa(m, gap, gv - sp, float(C["R"]), dt)
			if active <= 0.0 and gv <= sp + 0.25 and not pe.is_empty():
				# "toque" marca 0,08 no contato: até lá o pé desce para a bola, depois acompanha a saída dela
				m.data["mira"] = true
				m.data["pe_toque"] = pe[0]
				m.data["toque"] = 0.08 + float(pe[1])
			hora = gap < 0.25
		var mirou: bool = m.data.has("mira") and float(m.data["toque"]) <= 0.08
		if mirou or hora and active <= 0.0 and not m.data.has("mira"):
			var leg := float(m.a.fitness().reach)
			var period := lerpf(0.34,0.49,smoothstep(2.0,7.6,sp))*leg
			# Toques curtos ao girar ou sob marcação. Em corrida livre volta a empurrar a bola.
			var facing := Vector3(sin(m.yaw),0,cos(m.yaw))
			var turn := 1.0-maxf(0.0,facing.dot(m.v.normalized()))
			var close := _pressure(m)
			if kind == "futebol":
				period = PeNaBola.passada(self, m, sp) * leg
				turn = 0.0
				close = 0.0
			var surface := 0.73 if pitch=="futsal" else (0.78 if pitch=="areia" else 1.0)
			period *= surface*(1.0-0.21*turn-0.16*close)
			# Resolve o impulso para que a bola volte ao alcance na próxima passada.
			if kind == "futebol":
				gv = FootballTouch.impulse(sp, gap, period, turf_drag, action_skill(m, "conducao"))
			else:
				var braking := 1.4 + sp * turf_drag
				gv = sp + (0.5 * braking * period + 0.28) * (1.21 - 0.25 * action_skill(m, "conducao"))
			m.data["stride"] = -float(m.data.get("stride",1.0))
			if mirou:
				# a bola sai pelo lado do pé que tocou
				m.data["stride"] = -1.0 if m.data["pe_toque"] == "pe_e" else 1.0
				m.data.erase("mira")
			else:
				# O pé que chega primeiro conduz até terminar o toque.
				m.data["toque"] = 0.16
				m.data.erase("pe_toque")
			Sfx.play("quique", 0.10, 1.4)
		gap = clampf(gap, 0.26, 1.60 if kind == "futebol" and pitch == "campo" else 1.18)
	m.data["gap"] = gap
	m.data["gv"] = gv
	return gap


## Drible com a mão: a palma empurra a bola, ela cai acelerando, quica e sobe até a mão.
func _bounce(m: Mover, f: Vector3, r: Vector3, sp: float, dt: float) -> Vector3:
	var R := float(C["R"])
	var u := fposmod(float(m.data.get("qu", 0.0)) + dt * lerpf(1.7, 2.1, clampf(sp / 6.0, 0.0, 1.0)) / BallStyle.cadence(m), 1.0)
	if m.data.has("cut") and m.data.cut.get("ritmo",false):
		var phase := clampf(float(m.data.cut.t)/float(m.data.cut.len),0,1)
		# A bola sobe junto à mão antes do quique curto de aceleração.
		u = 0.19 + 0.81*phase*phase
	if m.data.has("cut") and m.data.cut.get("especial",false):
		# No meio do gesto, a bola bate no chão atrás do corpo.
		var frac := clampf(float(m.data.cut.t)/float(m.data.cut.len),0.0,1.0)
		u = 0.28 + 0.72*frac
	if u < float(m.data.get("qu", 0.0)):
		m.data["qs"] = false
	m.data["qu"] = u
	var top := (0.86 if sp > 1.0 else 0.72) * m.a.hip_h / 0.95
	var y := top
	if u < 0.30:
		y = top + 0.07 * sin(PI * u / 0.30)
	elif u < 0.64:
		var q := (u - 0.30) / 0.34
		y = lerpf(top, R, 0.6 * q + 0.4 * q * q)
	else:
		if not m.data.get("qs", false):
			m.data["qs"] = true
			Sfx.play("quique", 0.30)
		var q := (u - 0.64) / 0.36
		y = lerpf(R, top, 1.42 * q - 0.42 * q * q)
	# troca de mão: a bola cruza na frente do corpo
	if m.data.has("cut"):
		var cut: Dictionary = m.data["cut"]
		var progress := float(cut["t"]) / float(cut["len"])
		y = maxf(R, y * (1.0 - 0.31*sin(PI*progress)))
	var side := move_toward(float(m.data.get("lado", 1.0)), 1.0 if float(m.data.get("mao", 1.0)) > 0.5 else -1.0, dt * 6.0)
	if m.data.has("cut"):
		var cut: Dictionary = m.data["cut"]
		# A troca de mão deve passar pelo chão, sem a bola atravessar o peito.
		var progress := float(cut["t"]) / float(cut["len"])
		if cut.get("ritmo",false):
			side = float(cut.side)
			y = minf(y + top*0.32*sin(PI*minf(1.0,progress/0.60)),1.12*top)
		else:
			side = float(cut["side"]) * (2.0*smoothstep(0.22,0.93,progress)-1.0)
	m.data["lado"] = side
	if m.data.has("cut") and m.data.cut.get("especial",false):
		var u_cut := clampf(float(m.data.cut.t)/float(m.data.cut.len),0.0,1.0)
		var angle := (1.0-cos(TAU*u_cut))*0.5
		var flank := cos(PI*u_cut)*float(m.data.cut.start)
		m.data["lado"] = flank
		var forward := (0.34 + 0.05*sp)*(1.0-angle) - 0.47*angle
		return m.p + f*forward + r*flank*(0.36+0.27*sin(PI*u_cut)) + Vector3.UP*y
	return m.p + f * (0.34 + 0.05 * sp + 0.12 * (1.0 - absf(side))) + r * 0.36 * side + Vector3.UP * y


## A mão dita a saída. Fora do alcance dela, a bola conserva o impulso
## mesmo que o atleta gire. Resolve o choque no instante em que a esfera
## toca a madeira e devolve o controle gradualmente na subida.
func _floor_dribble(m: Mover, origin: Vector3, target: Vector3, dt: float) -> Vector3:
	if dt <= 0.0:
		return origin
	var r := float(C.R)
	var flight: Dictionary = m.data.get("court_flight", {})
	if flight.is_empty():
		var impulse := (target - origin) / dt
		if impulse.y > -1.3 or target.y > r + 0.41 or origin.y < r + 0.025:
			return target
		var v := impulse.slide(Vector3.UP).limit_length(10.0)
		v.y = maxf(-7.5, impulse.y)
		flight = {"p": origin, "v": v, "age": 0.0, "hit": false}
		m.data.court_flight = flight
	var pos: Vector3 = flight.p
	var vel: Vector3 = flight.v
	var stride := dt
	flight.age += dt
	if not flight.hit and pos.y + vel.y * dt - 4.9 * dt * dt <= r:
		var impact := sqrt(vel.y * vel.y + 19.6 * maxf(0.0, pos.y - r))
		var fall := clampf((vel.y + impact) / 9.8, 0.0, dt)
		pos += vel * fall
		pos.y = r
		vel *= 0.94
		vel.y = 0.79 * impact
		stride -= fall
		flight.hit = true
	pos += vel * stride + Vector3.DOWN * 4.9 * stride * stride
	vel.y -= 9.8 * stride
	flight.p = pos
	flight.v = vel
	var pickup := maxf(smoothstep(0.18, 0.28, flight.age), smoothstep(0.13, 0.44, pos.y - r) if flight.hit else 0.0)
	if pickup >= 1.0:
		m.data.erase("court_flight")
	return pos.lerp(target, pickup)


## A mão acompanha a bola no drible e o pé encosta nela na condução.
func _ball_limbs(dt: float) -> void:
	for m: Mover in all:
		if kind == "futebol" and m.data.has("cut_layer"):
			Footwork.clear_cut(m)
		if m != own and not m.a.ik.is_empty():
			m.a.ik.clear()
		if m != own and kind == "futebol" and m.data.has("recebe") and (m != rcv or own != null or st != "jogo"):
			PeNaBola.solta(m, dt)
		if kind == "futebol" and m.data.has("batida") and pend.get("m") != m:
			m.a.ik.clear()
			PeNaBola.segue(m, dt)
		if m.data.has("alto_lance") and pend.get("m") != m:
			LanceAlto.perna(self, m, dt)
	if own == null:
		if kind == "futebol" and rcv != null and st == "jogo":
			PeNaBola.recebe(self, rcv, dt)
		return
	var m := own
	var inv := m.a.global_transform.affine_inverse()
	if C["modo"] == "pe":
		var tq := float(m.data.get("toque", 0.0))
		m.a.ik.clear()
		if pend.get("m") == m and pend.has("bola"):
			PeNaBola.acerta(self, m, pend, dt)
			return
		if pend.get("m") == m and pend.get("tipo") == "alto":
			LanceAlto.perna(self, m, dt)
			return
		if pend.get("m") == m and pend.get("tipo") == "calcanhar":
			DribleCampo.pe_calcanhar(m, inv * bp, pend)
			return
		if m.data.has("cut") and m.data.cut.has("roleta"):
			DribleCampo.pes_roleta(m, inv * bp, m.data.cut, float(C.R))
			return
		if m.data.has("cut") and m.data.cut.has("pisada"):
			DribleCampo.pes_pisada(m, inv * bp, m.data.cut, float(C.R))
			return
		if m.data.has("cut") and not m.busy():
			Footwork.cut_pose(m,inv*bp,m.data.cut,float(C.R))
			if m.data.cut.get("pedal",false) and not m.data.cut.has("push"):
				return
		if tq > 0.0 and not m.busy():
			if not m.data.has("pe_toque"):
				var l: Vector3 = inv * m.a.bone_pos(Athlete.Bn.PE_E)
				var q: Vector3 = inv * m.a.bone_pos(Athlete.Bn.PE_D)
				var ball_local := inv*bp
				var dl := l.distance_squared_to(ball_local)+maxf(0.0,l.y-0.12)*0.45
				var dr := q.distance_squared_to(ball_local)+maxf(0.0,q.y-0.12)*0.45
				m.data["pe_toque"] = "pe_e" if dl < dr else "pe_d"
			var c := inv * bp
			var u := smoothstep(0.0, Conducao.CONTACT_PEAK, tq) * (1.0 - smoothstep(Conducao.CONTACT_PEAK, 0.16, tq))
			if m.data.has("leva"):
				m.a.ik[m.data["pe_toque"]] = Conducao.pe(self, m, inv, 0.94 * u)
			elif kind != "futebol" or not m.data.has("recebe"):
				var g := {"pos": c + Vector3(0,-0.025,-0.247), "w": 0.94 * u, "toque": true}
				if kind == "futebol" and not m.data.has("cut"):
					# ponta do pé para baixo e um pouco para dentro: a bola sai do peito do pé
					g["pos"] = c + Vector3(0,0.040,-0.255)
					g["dedos"] = Vector3(-0.12 if m.data["pe_toque"] == "pe_e" else 0.12, -0.22, 1.0)
				m.a.ik[m.data["pe_toque"]] = g
		if kind == "futebol" and m.data.has("recebe"):
			PeNaBola.recebe(self, m, dt)
		return
	var side := 1 if float(m.data.get("lado", 1.0)) > 0.0 else 0
	if m.busy() or bp.distance_to(m.a.palm(side)) < 0.02:
		m.a.ik.clear()
		return
	var top := 0.86 * m.a.hip_h / 0.95
	var c := bp + Vector3.UP * (float(C["R"]) + 0.02)
	c.y = maxf(c.y, top * 0.94 + float(C["R"]))
	m.a.ik.clear()
	if own_t > 0.04:
		var pole := Vector3(-0.55 if side == 1 else 0.55, -0.3, -1.0)
		m.a.ik["mao_d" if side == 1 else "mao_e"] = {"pos": inv * c, "w": 0.95, "alcance": true, "polo": pole, "dedos": Vector3(0, -0.15, 1), "palma": Vector3(0, -1, 0)}


## A pose resolvida pela cinemática inversa dá o ponto de contato visível.
## A trajetória da simulação independe da qualidade gráfica e do esqueleto
## disponível. O deslocamento local se desfaz antes da passada seguinte.
func _after_pose(_dt: float) -> void:
	if kind == "futebol" and (not booking.is_empty() or is_instance_valid(card_prop)):
		Booking.show_card(self)
	if st == "var":
		Impedimento.mostra(self)
		return
	if kind == "lacrosse":
		for m: Mover in all:
			if m.data.has("tip") and m.a.visible:
				_seat_crosse(m)
		return
	if kind != "futebol" or own == null or pend.get("tipo")=="cabeca" or not is_instance_valid(ball) or own.data.get("caught",false):
		return
	var a := own.a
	if _throwing():
		var hands := (a.palm(0) + a.palm(1)) * 0.5
		var release := smoothstep(0.0, 0.06, float(pend.get("t", 0.17)))
		ball.position = bp + (hands - bp).limit_length(0.20) * release
		return
	var phase_left := float(own.data.get("toque",0.0))
	var kicking: bool = pend.get("m") == own and pend.get("tipo","") in ["passe","chute"]
	var weight := smoothstep(0.0,0.08,phase_left)*(1.0-smoothstep(0.08,0.16,phase_left))
	if kicking:
		weight = 1.0-smoothstep(0.0,0.075,float(pend["t"]))
	if weight <= 0.0:
		return
	if not kicking and own.data.has("cut") and own.data.cut.get("pedal",false) and not own.data.cut.has("push"):
		return
	var left: bool = own.data.get("pe_toque","pe_d") == "pe_e"
	var toe := a.bone_pos(Athlete.Bn.DEDOS_PE_E if left else Athlete.Bn.DEDOS_PE_D)
	var heel := a.bone_pos(Athlete.Bn.PE_E if left else Athlete.Bn.PE_D)
	var axis := (toe-heel).slide(Vector3.UP).normalized()
	var radius := float(C["R"])
	var sole := heel.lerp(toe,0.58) if kicking and pend.tipo == "passe" else toe + axis * 0.036
	sole.y = clampf(sole.y,0.038,0.15)
	if kicking and pend.has("bola") and bp.distance_to(sole) > radius + 0.036:
		return                       # o pé ainda não chegou: a bola espera onde está
	var normal := (bp - sole).slide(Vector3.UP).normalized()
	if normal.dot(axis) < 0.12 and not (kicking and pend.tipo == "passe"):
		normal = axis
	var centre := sole + normal * sqrt(maxf(0.0,pow(radius+0.036,2)-pow(radius-sole.y,2)))
	centre.y = radius
	ball.position = bp + (centre-bp).limit_length(0.175)*weight


## A separação dos jogadores e os limites do pulso deslocam as palmas
## depois do IK. Assenta a haste rígida nas mãos sem realimentar a física.
func _seat_crosse(m: Mover) -> void:
	var rod: Node3D = m.data.stick
	var xf := rod.global_transform
	var first := m.a.palm(0)
	var last_grip := m.a.palm(1)
	var between := last_grip - first
	var axis := -xf.basis.y
	var grip := float(m.data.get("grip_weight", 1.0))
	var alignment := smoothstep(0.16, 0.30, between.dot(axis)) * grip
	if alignment > 0.0:
		var correction := Quaternion(axis, between.normalized())
		xf.basis = Basis(Quaternion.IDENTITY.slerp(correction, alignment)) * xf.basis
		axis = -xf.basis.y
	xf.origin = last_grip - axis * 0.48
	xf.origin = xf.origin.lerp(first - axis * 0.06, grip * 0.5)
	rod.global_transform = xf
	if m == own and is_instance_valid(ball):
		var seated := xf * Vector3(0.0, -0.98, -0.025)
		var weight := smoothstep(0.0, 0.16, own_t)
		if pend.get("m") == m:
			weight *= smoothstep(0.0, 0.085, float(pend.t))
		ball.position = bp + (seated - bp).limit_length(0.16) * weight


## Taco nas duas mãos: os braços seguem o cabo e a ponta segue a bola ou o gesto.
func _stick(m: Mover, dt: float) -> void:
	var a := m.a
	var hk := a.hip_h / 0.95
	var n: Node3D = m.data["stick"]
	var sw := float(m.data["sw"])
	if sw >= 0.0:
		sw += dt / 0.34
		m.data["sw"] = sw if sw < 1.0 else -1.0
	var top: Vector3
	var tip: Vector3
	if kind == "hoquei":
		var run := clampf(m.v.length() / 5.0, 0.0, 1.0)
		var c := sin(float(m.data["ph"]) * 1.0) * 0.12 if m == own else 0.0
		top = Vector3(0.08, 0.92, 0.36)
		tip = Vector3(-0.22 + c, 0.05 if m == own or run < 0.5 else 0.30, 0.86)
		if m.data["gk"]:
			# o goleiro leva o taco numa mão só, perto da ponta de cima, com o gancho solto acima do piso
			top = Vector3(-0.355, 1.035, 0.285)
			tip = Vector3(-0.700, 0.320, 0.770)
		if sw >= 0.0:
			var u := clampf(sw, 0, 1)
			var ang := lerpf(-1.9, 1.5, smoothstep(0.0, 1.0, u))
			tip = Vector3(-0.22 - sin(ang) * 0.9 * (1.0 if ang < 0 else -0.8), 0.06 + 0.75 * (1.0 - cos(ang * 0.8)), 0.62 + 0.34 * cos(ang))
		_stick_body(m, sw)
	else:
		# Um cabo encostado ao ombro faz o cotovelo inverter quando
		# o tronco oscila na corrida. O berço fica à frente do peito.
		var c := sin(t * 5.0 + float(m.data["ph"])) * 0.08
		top = Vector3(0.055, 1.02, 0.39)
		tip = Vector3(-0.54 + c, 1.75, 0.53)
		if m.data["gk"]:
			top = Vector3(0.055, 0.92, 0.36)
			tip = Vector3(-0.17, 1.73, 0.53)
		if sw >= 0.0:
			# Recuo lateral, soltura e recuperação. O mesmo apoio nas
			# extremidades evita saltar para a guarda depois do passe.
			var wind := smoothstep(0.0, 0.21, sw) * (1.0 - smoothstep(0.21, 0.59, sw))
			var follow := smoothstep(0.21, 0.59, sw) * (1.0 - smoothstep(0.59, 1.0, sw))
			top = top.lerp(Vector3(0.015, 1.08, 0.40), wind).lerp(Vector3(0.075, 1.04, 0.29), follow)
			tip = tip.lerp(Vector3(-0.78, 1.77, 0.29), wind).lerp(Vector3(-0.23, 1.53, 1.18), follow)
	top *= hk
	tip *= hk
	var dirv := (tip - top).normalized()
	var L := 0.93 if kind == "hoquei" else 1.02
	var low := top + dirv * ((0.15 if m.data["gk"] else 0.34) if kind == "hoquei" else 0.42)
	var dive: bool = m.data["gk"] and m.busy()
	if kind == "lacrosse":
		# Direções dos dedos para o IK descontar a distância do pulso à
		# palma. O goleiro cede os braços ao mergulho e retoma o apoio.
		var grip := 1.0
		if m.data.gk:
			grip = move_toward(float(m.data.get("grip_weight", 1.0)), 0.0 if dive else 1.0, dt * 6.0)
			m.data.grip_weight = grip
		a.ik = {
			"mao_d": {"pos": low, "w": grip, "polo": Vector3(-0.7, -0.6, -0.2), "dedos": Vector3(0.4, 0.48, 1.0), "palma": Vector3.RIGHT, "bounded": true},
			"mao_e": {"pos": top, "w": grip, "polo": Vector3(0.7, -0.5, -0.2), "dedos": Vector3(-0.65, -0.28, 1.0), "palma": Vector3.LEFT, "bounded": true}
		}
		if grip < 1.0:
			# No mergulho o bastão vai junto com a mão direita, sem ficar parado no ar.
			top = top.lerp(a.to_local(a.palm(1)) - dirv * 0.42, 1.0 - grip)
	else:
		a.ik = {"mao_d": {"pos": low, "w": 1.0, "polo": Vector3(-0.7, -0.6, -0.2), "palma_no_alvo": true}, "mao_e": {"pos": top, "w": 0.0 if dive or m.data["gk"] else 1.0, "polo": Vector3(0.7, -0.5, -0.2), "palma_no_alvo": true}}
		if dive:
			a.ik = {}
			dirv = (Vector3(-0.3, -0.5, 0.8)).normalized()
			top = a.to_local(a.palm(1)) - dirv * 0.15
	var x := Mount.world(a)
	var wt := x * top
	var wd := (x.basis * dirv).normalized()
	var fw := (x.basis * Vector3(0, 0, 1)).normalized()
	var side := wd.cross(fw).normalized()
	n.global_transform = Transform3D(Basis(side, -wd, side.cross(-wd)).orthonormalized(), wt - wd * 0.06)
	m.data["tip"] = wt + wd * (L if kind == "hoquei" else 0.92)


## Tacada do hóquei com o corpo: os ombros giram para trás com o taco, o tronco desce por cima da bola e volta
## girando para o alvo, e o tronco acompanha depois do contato. Só a pose; a tacada continua a mesma.
func _stick_body(m: Mover, sw: float) -> void:
	var a := m.a
	if sw < 0.0:
		if a.layers.has(1):
			a.layers.erase(1)
			a.layers.erase(2)
			a.layers.erase(4)
		return
	var u := clampf(sw, 0.0, 1.0)
	var tw := lerpf(-34.0, 30.0, smoothstep(0.15, 0.75, u)) * sin(PI * minf(u * 1.15 + 0.12, 1.0))
	var lean := 14.0 * sin(PI * clampf(u * 1.2, 0.0, 1.0))
	a.layers[1] = Vector3(lean * 0.5, tw * 0.45, 0)
	a.layers[2] = Vector3(lean * 0.5, tw * 0.55, 0)
	a.layers[4] = Vector3(0, -tw * 0.6, 0)


## Polo: nada de cabeça alta quando anda e fica em pé na água quando para ou arremessa.
func _swimmer(m: Mover, dt: float) -> void:
	m.step(dt, false)
	m.p.x = clampf(m.p.x, -HW - 0.5, HW + 0.5)
	if not draw_anim:
		return
	var a := m.a
	var sp := m.v.length()
	var sw := float(m.data["sw"])
	if sw >= 0.0:
		sw += dt / 0.45
		m.data["sw"] = sw if sw < 1.0 else -1.0
	var ph := float(m.data["nado"]) + dt * (0.7 + sp * 0.32)
	m.data["nado"] = ph
	var up := 0.0
	var jump: Variant = m.data.get("salto")
	if jump != null:
		jump[0] = float(jump[0]) + dt
		if float(jump[0]) > float(jump[3]) + 0.7:
			m.data.erase("salto")
	# O mesmo rig recebe as duas posturas. A troca de uma para a outra
	# precisa absorver o giro de 86° e o embalo da última braçada.
	# A diferença entre os limiares evita alternar no limite da velocidade.
	var previous := str(m.data.get("stroke", "flutua"))
	var swimming := sp > (0.60 if previous == "crawl" else 0.90) and sw < 0.0 and jump == null
	var stroke := "crawl" if swimming else ("bloqueia" if jump != null else ("atira" if sw >= 0.0 else ("segura" if own == m else "flutua")))
	if stroke != previous:
		a._snap(0.27 if swimming else (0.17 if stroke in ["atira", "bloqueia"] else 0.23))
		m.data["stroke"] = stroke
	if swimming:
		var r := Moves.crawl(ph, 1.0, 0.0)
		r["head"] = Vector3(-42, 0, 0)
		a.set_rig(r, 0.25)
		m.data["rise"] = move_toward(float(m.data.get("rise", 0.0)), 0.04, 3.0 * dt)
		a.position = Vector3(m.p.x, Y_POOL - 0.10 + float(m.data.rise), m.p.z)
		water.nadador(Vector3(m.p.x, Y_POOL, m.p.z), m.v, 0.8, 0.8)
		return
	# O relógio de jogo para no intervalo, mas os jogadores seguem flutuando.
	var stroke_time := t + (st_t if interval_active() else 0.0)
	var e := sin(stroke_time * 6.0 + float(m.data["ph"]))
	var r2 := {"hip": Vector3(0, -0.94 + 0.035 * e, 0), "spine": Vector3(10, 0, 0), "head": Vector3(-8, 0, 0), "tl": Vector3(62, 26 + 10 * e, 0), "tr": Vector3(62, 26 - 10 * e, 0), "kl": 88.0 + 24 * e, "kr": 88.0 - 24 * e,
		"al": Vector3(66, 46 + 14 * e, 0), "ar": Vector3(66, 46 - 14 * e, 0), "el": 30.0, "er": 30.0}
	if bool(m.data["gk"]) and absf(bp.z - m.p.z) < 9.0:
		up = 0.09                          # bola perto: ombros de fora, pronto para subir
	if m == own and sw < 0.0:
		r2["ar"] = Vector3(-30, 78, 0)
		r2["er"] = 78.0
		up = 0.12
	if sw >= 0.0:
		var u := smoothstep(0.0, 1.0, sw)
		up = 0.46 * sin(PI * clampf(sw * 1.1, 0, 1))
		r2["spine"] = Vector3(lerpf(-14, 26, u), lerpf(-26, 22, u), 0)
		r2["ar"] = Vector3(lerpf(-40, 128, u), lerpf(84, 12, u), 0)
		r2["er"] = lerpf(92.0, 8.0, u)
		r2["al"] = Vector3(lerpf(96, 20, u), 30, 0)
	if jump != null:
		var u := clampf(float(jump[0]) / float(jump[3]), 0, 1)
		var w := sin(minf(u, 1.0) * PI * 0.5) * (1.0 - smoothstep(float(jump[3]) + 0.15, float(jump[3]) + 0.7, float(jump[0])))
		var lx := float(jump[1])
		up = 0.52 * w
		r2["hip"] = Vector3(lx * 0.55 * w, -0.94, 0)
		r2["rot"] = Vector3(0, 0, clampf(lx, -1, 1) * 34.0 * w)
		r2["al"] = Vector3(lerpf(46, 150, w), 40 + maxf(lx, 0) * 25, 0)
		r2["ar"] = Vector3(lerpf(46, 150, w), 40 + maxf(-lx, 0) * 25, 0)
		r2["el"] = 6.0
		r2["er"] = 6.0
		if u > 0.5 and not jump.size() > 4:
			jump.append(1)
			water.bate(Vector3(m.p.x, Y_POOL, m.p.z), 0.8, 0.4)
	a.set_rig(r2, 0.2)
	# Boiando, o queixo fica na linha d'água e os ombros logo abaixo, seja qual for o tronco do atleta.
	var boia := 1.10 - 0.985 * ((a.gp[4] as Vector3).y - (a.gp[0] as Vector3).y)
	m.data["rise"] = move_toward(float(m.data.get("rise", 0.0)), up + boia, 3.0 * dt)
	a.position = Vector3(m.p.x, Y_POOL - 0.10 + float(m.data.rise), m.p.z)
	water.nadador(Vector3(m.p.x, Y_POOL, m.p.z), Vector3(e, 0, -e) * 0.5, 0.45, 0.2)


# ------------------------------------------------------------------ câmera, grafismo e robô

func _intro_cam(u: float) -> void:
	var c: Array = C.get("cam", [12.0, 15.0, 36.0])
	cam.to(Vector3(lerpf(-HW * 0.9, 0, u), lerpf(float(c[0]) * 1.3, float(c[0]), u), lerpf(HL * 0.7, float(c[1]), u)), Vector3(0, 0, -2), 42, 3.0)


## Câmera no atleta: sempre virada para o ataque, para os comandos não trocarem de lado.
func _eyes() -> Array:
	if phase != "play" or not live or st not in ["jogo", "parada"] or ctl == null or ctl.a == null:
		return []
	var dr := bp - ctl.p
	var carrying := own == ctl
	var forward := Vector3.FORWARD
	var focus := dr if not carrying else goal_of(0) - ctl.p
	focus.y = 0.0
	if focus.length_squared() > 0.15:
		forward = focus.normalized()
	var low := -0.84 if kind == "futebol" else -0.24
	# Ao dominar a bola a lente se ergue o bastante para enxergar a meta.
	var tilt := low if carrying else clampf(atan2(dr.y-ctl.a.height()*0.91,maxf(1.3,focus.length())), -0.55, 0.46)
	return [ctl.a, atan2(forward.x,forward.z), tilt, carrying and kind == "futebol"]


func _chase() -> Array:
	if ctl == null or st in ["gol", "pen", "conv", "try"]:
		return []
	return [ctl.p, PI, 6.0, 3.0] if kind != "polo" else [ctl.p, PI, 5.0, 2.4]


func _cams() -> void:
	if corte.step(self):
		return
	var c: Array = C["cam"]
	var f := _foco_camera()
	if st == "parada" and kick.has("espera") and is_instance_valid(fora) and st_t < 1.75:
		f = fora.p.lerp(f, smoothstep(1.35, 1.75, st_t))
	if st == "var" and st_t >= 1.0:
		return                         # a imagem é do vídeo (Impedimento.mostra)
	if st in ["gol", "var"] and st_t > 0.25:
		var w := scorer_pos()
		if st == "gol" and Comemora.vale(self):
			var q := comemora.camera(self)
			cam.to(q[0], q[1], q[2], q[3])
			return
		if last != null and not last.busy():
			last.face = w + Vector3(3.2, 0, 5.4)
		cam.to(w + Vector3(3.2, 1.9, 5.4), w + Vector3(0, 1.75 if kind != "polo" else 0.7, 0), 42, 3.4)
		return
	if st == "pen":
		var g := goal_of(int(pen["s"]))
		var sp: Vector3 = pen["spot"]
		var bk := (sp - g).normalized()
		cam.to(sp + bk * (6.2 if kind != "polo" else 5.0) + Vector3(1.2, 2.3, 0), g + Vector3(0, float(C["gh"]) * 0.45, 0), 40, 5.0)
		return
	var x := clampf(f.x, -HW * 0.72, HW * 0.72)
	var away_att := 1.0 if (own != null and own.data["s"] == 1) else 0.0
	var z := clampf(f.z, -HL * 0.86, HL * 0.92)
	var near := smoothstep(HL * 0.35, HL * 0.9, -f.z)
	var lente := Vector3(x * 0.92, float(c[0]) * lerpf(1.0, 0.72, near), z + float(c[1]) * lerpf(1.0, 0.86, near) + away_att * 2.0)
	var mira := Vector3(x, 0.4, z - 3.0 + away_att * 3.0)
	var abre := float(c[2])
	if st == "parada" and str(kick.get("tipo", "")) == "saida" and Reposicao.vale() and TvCam.mode == 0 and not Hud.calm and kind != "polo":
		# saída do meio: a imagem começa baixa, com a bola sendo posta no centro, e sobe como uma grua até a câmera do jogo
		var u := 1.0 - smoothstep(1.3, 4.6 if kick.has("posto") else 3.0, st_t)
		if repoe.pressa:
			u = 0.0
		var perto := 1.0 if pitch == "campo" else 0.72
		lente = lente.lerp(Vector3(-5.6, 1.75, 8.4) * perto, u)
		mira = mira.lerp(Vector3(0, 0.95, 0), u)
		abre = lerpf(abre, 34.0, u)
	cam.to(lente, mira, abre, 2.8 if not Reposicao.vale() else 2.3)


## O operador segue a jogada com um pouco de antecipação e sem solavanco: o ponto que ele acompanha passa do dono da
## bola para o passe e do passe para quem recebe sem pular de um para o outro.
func _foco_camera() -> Vector3:
	var f := own.p if own != null else bp
	if not Reposicao.vale():
		return f
	var h := clampf(t - _cam_t, 0.0, 0.1)
	_cam_t = t
	if st == "jogo":
		f += (own.v * 0.45).limit_length(3.0) if own != null else (bv * Vector3(0.28, 0, 0.28)).limit_length(5.0)
	f.y = 0.0
	if _cam_f == null or (f - (_cam_f as Vector3)).length() > 28.0:
		_cam_f = f
	_cam_f = (_cam_f as Vector3).lerp(f, 1.0 - exp(-h * (4.2 if st == "jogo" else 2.2)))
	return _cam_f


func _spt(w: Vector3) -> Vector2:
	return cam.unproject_position(w) * Vector2(hud.W, hud.H) / Vector2(cam.get_viewport().get_visible_rect().size)


## A reta final muda o custo de se expor. O time em vantagem fecha
## linhas de passe e volta para defender. Quem perde busca largura ou
## mais gente no rebote. As corridas em curso mantêm seu destino.
func side_plan(side: int) -> float:
	var base := super.side_plan(side)
	if side == 0 or pts[0] == pts[1] or T_all <= 0.0:
		return base
	var urgency := smoothstep(0.76, 0.93, tm / T_all)
	return lerpf(base, 1.0 if pts[0] > pts[1] else -1.0, urgency)


func _clock() -> String:
	if st == "pen":
		return "PÊN"
	var u := minf(tm / T_reg, 1.0) * float(C["min"])
	if extra > 0:
		u = float(C["min"]) + (tm - T_reg) / maxf(_extra_seconds(), 1.0) * float(_regulation().get("min_extra", 5))
	return "%02d:%02d" % [int(u), int(fmod(u * 60.0, 60.0))] if not golden else "OURO"


func _ball_marker(h: Hud) -> void:
	if not (TvCam.track_ball or cam.subjective) or phase != "play" or not live or st != "jogo" or cine.no_ar():
		return
	var centre := Vector2(h.W,h.H) * 0.5
	var here := cam.to_local(bp)
	var off := here.z > -0.15
	var point := centre
	if off:
		point += Vector2(signf(here.x)*0.65,1.0) * h.H
	else:
		point = cam.unproject_position(bp) * Vector2(h.W,h.H) / cam.get_viewport().get_visible_rect().size
	var safe := Rect2(Vector2(34,96),Vector2(maxf(1,h.W-68),maxf(1,h.H-205)))
	if not safe.has_point(point):
		var direction := (point-centre).normalized()
		var anchor := point.clamp(safe.position,safe.end)
		var normal := direction.orthogonal()
		for layer in 2:
			var width := 10.0 if layer == 0 else 5.0
			var col := Hud.NAVY if layer == 0 else Hud.GOLD
			h.draw_polyline(PackedVector2Array([anchor+normal*10.0-direction*5.0,anchor+direction*9.0,anchor-normal*10.0-direction*5.0]),col,width,true)
	elif TvCam.track_ball:
		var radius := clampf(float(C["R"])*h.H / (maxf(0.1,-here.z)*2.0*tan(deg_to_rad(cam.fov)*0.5)) + 5.0,11.0,90.0)
		h.draw_arc(point,radius,0,TAU,40,Hud.NAVY,5.0,true)
		h.draw_arc(point,radius,0,TAU,40,Hud.GOLD,2.5,true)


func _hud(h: Hud) -> void:
	_ball_marker(h)
	if phase != "play":
		return
	if interval_active():
		intermission.draw(self, h)
		return
	_hud_placar(h)
	if corte.no_ar():
		corte.hud(self, h)
		return
	if st == "pen":
		_pen_hud(h)
		return
	if draw_anim and ctl != null and st != "gol":
		_hud_alvo(h)
	if st == "gol":
		if st_t > 0.4 and comemora.pode(self):
			h.hint(Comemora.DICA, _hint_y(h), 22)
		# Deixar livre o plano fechado do gol. A ficha e o radar voltam na saída.
		return
	if st == "parada" and draw_anim and repoe.leva() and st_t > 0.6 and not repoe.pressa:
		h.hint("{a} salta quando a bola subir" if repoe.fase == "alto" else "{a} apressa a cobrança", _hint_y(h), 22)
		_hud_ficha(h)
		_radar(h)
		return
	_hud_ficha(h)
	_radar(h)
	if ginga != null and draw_anim:
		ginga.desenha(h)
	if t < 50.0 or kind == "futebol" and fixo > 0.0:
		if kind=="futebol" and own!=null and own==ctl and own.data.get("caught",false):
			h.hint("{dir} mira  {a} rola com a mão  {y} lança por cima",_hint_y(h),22)
		elif kind == "futebol" and own != null and own == ctl and fixo > 0.0 and kick.tipo in ["penalti", "escanteio", "falta"]:
			var guidance: String = {
				"penalti": "PÊNALTI   {dir} mira  segure {x} e solte para chutar",
				"escanteio": "ESCANTEIO   {dir} mira  {a} passe curto  {y} cruzamento",
				"falta": "FALTA   {dir} mira  {a} passe  {y} cruzamento  {x} chute"
			}[kick.tipo]
			h.hint(guidance, _hint_y(h), 22)
		elif kind == "futebol" and own != null and own == ctl and fixo > 0.0 and kick.tipo in ["saida", "lateral", "tiro"]:
			var action := "SAÍDA" if kick.tipo == "saida" else ("TIRO DE META" if kick.tipo == "tiro" else "LATERAL")
			h.hint(action + "   {dir} mira  {a} curto  {y} longo", _hint_y(h), 22)
		elif own != null and own == ctl:
			h.hint(_dica_controle(hint_on), _hint_y(h), 22)
		else:
			h.hint(hint_off, _hint_y(h), 22)


## No controle o drible é da alavanca direita, como nos jogos de futebol e de basquete.
func _dica_controle(s: String) -> String:
	if not Ctl.perfil():
		return s
	return s.replace("{b} drible", "{rs} drible" if kind == "futebol" else "{b} picado  {rs} drible").replace("{m}+{b} elástico", "{m}+{rs} elástico")


func _hint_y(h: Hud) -> float:
	return h.H - 44.0


## Futebol de campo, de salão e de areia usam o grafismo de transmissão; as vistas de dentro do atleta, a placa compacta.
func _tv_bola() -> bool:
	return kind == "futebol" and not cam.subjective


func _camisas() -> Array:
	return PlacarTV.camisas(P(), foe_p(), M)


func _hud_placar(h: Hud) -> void:
	if _tv_bola():
		if st == "pen":
			return
		h.caption_y = h.H - 262.0
		PlacarTV.futebol(h, {"a": P(), "b": foe_p(), "pa": pts[0], "pb": pts[1], "cor": _camisas(), "relogio": _clock(), "fase": NAMES[stage] + _per_txt()})
		return
	h.score(P(), foe_p(), str(pts[0]), str(pts[1]), _clock(), NAMES[stage] + _per_txt(), [], cam.subjective)


## Um palmo acima da cabeça, onde ela estiver: agachado para marcar, no ar ou dentro d'água.
func _topo(m: Mover) -> Vector3:
	return m.a.sk.global_transform * m.a.sk.get_bone_global_pose(Athlete.Bn.CABECA).origin + Vector3(0, 0.36, 0)


## Seta sobre quem a pessoa comanda, ponto sobre o companheiro com a bola e a barra de força.
## Quem recebe o passe com a direção apontada agora. No futebol de campo, avisa quando ele está adiantado.
func _hud_recebe(h: Hud) -> void:
	if not Save.opt("alvo_passe") or Ctl.bot_on or own != ctl or own == null or st != "jogo" or not pend.is_empty() or charge >= 0.0:
		return
	var d := cam.field_dir(Ctl.dir)
	if d.length() < 0.28:
		return
	var r: Mover = _option(ctl, d.normalized())[0]
	if r == null:
		return
	var q := _spt(_topo(r))
	if not Rect2(0, 0, h.W, h.H).has_point(q):
		return
	var fora_de_jogo := Impedimento.vale(self) and fixo <= 0.0 and Impedimento.margem(self, r) > 0.05
	var c := Hud.CORAL if fora_de_jogo else Color(Hud.WHITE, 0.92)
	h.draw_polyline(PackedVector2Array([q + Vector2(-11, -19), q + Vector2(0, -7), q + Vector2(11, -19)]), Color(Hud.NAVY, 0.8), 8.0, true)
	h.draw_polyline(PackedVector2Array([q + Vector2(-11, -19), q + Vector2(0, -7), q + Vector2(11, -19)]), c, 4.0, true)
	h.text(q + Vector2(0, -34), "IMPEDIDO" if fora_de_jogo else str(r.a.info.get("sobrenome", "")), 18, c, "texto_forte", 0, 5)


func _hud_alvo(h: Hud) -> void:
	_hud_recebe(h)
	var c := _spt(_topo(ctl))
	if _tv_bola():
		var cor := _camisas()
		if own != null and own != ctl:
			PlacarTV.seta(h, _spt(_topo(own)) + Vector2(0, -4), cor[int(own.data["s"])], 0.62)
		PlacarTV.seta(h, c + Vector2(0, -2), cor[0])
		if own == ctl and own != null:
			h.text(c + Vector2(0, -38), str(ctl.a.info.get("sobrenome", "")), 20, Hud.WHITE, "texto_forte", 0, 5)
		if charge >= 0.0:
			PlacarTV.forca(h, _spt(ctl.p) + Vector2(0, 16), charge, zone)
		elif not _passe.is_empty() and float(_passe["t"]) > 0.09:
			PlacarTV.forca(h, _spt(ctl.p) + Vector2(0, 16), clampf((float(_passe["t"]) - 0.09) / 0.50, 0.0, 1.0), Vector2(0.0, 1.0))
		return
	h.draw_colored_polygon(PackedVector2Array([c + Vector2(-12, -18), c + Vector2(12, -18), c]), Hud.GOLD)
	if own != null and own != ctl:
		var q := _spt(_topo(own))
		h.draw_circle(q + Vector2(0, -8), 6, Hud.CORAL, true, -1, true)
	if own == ctl and own != null:
		h.text(c + Vector2(0, -34), str(ctl.a.info.get("sobrenome", "")), 21, Hud.WHITE, "texto_forte", 0, 5)
	if charge >= 0.0:
		h.bar(Rect2(c.x - 60, c.y - 74, 120, 14), charge, Hud.CORAL if charge > 0.86 else Hud.TEAL, zone)


func _hud_ficha(h: Hud) -> void:
	if _tv_bola() and ctl != null:
		var cor := _camisas()
		PlacarTV.atleta(h, _ficha_de(ctl), cor[0], stam)
		var r := _rival_em_foco()
		if r != null:
			PlacarTV.atleta(h, _ficha_de(r), cor[1], -1.0, "", 1)
		return
	h.bar(Rect2(48, h.H - 70, 200, 14), stam, Hud.TEAL if stam > 0.25 else Hud.CORAL)
	h.text(Vector2(48, h.H - 88), "Fôlego", 19, Hud.WHITE, "texto_forte", -1, 4)


## Quem está no gol joga com a camisa 1, qualquer que seja o número dele na lista.
func _ficha_de(m: Mover) -> Dictionary:
	return m.a.info if not m.data["gk"] else {"sobrenome": m.a.info.get("sobrenome", ""), "num": 1}


## O rival da ficha da direita: quem tem a bola ou, na nossa posse, quem está mais perto dela. Só troca com folga, para o nome não piscar.
var _rival_ficha: Mover = null
func _rival_em_foco() -> Mover:
	if own != null and own.data["s"] == 1:
		_rival_ficha = own
		return own
	var melhor: Mover = null
	for m: Mover in M[1]:
		if melhor == null or m.dist(bp) < melhor.dist(bp):
			melhor = m
	if _rival_ficha == null or not _rival_ficha in M[1] or melhor != null and melhor.dist(bp) < _rival_ficha.dist(bp) - 4.0:
		_rival_ficha = melhor
	return _rival_ficha


func _per_txt() -> String:
	var g: Dictionary = _regulation()
	if extra > 0:
		return " · PRORROGAÇÃO"
	return " · %dº %s" % [per + 1, g["nome"]] if g.has("nome") and not golden else ""


func _pen_hud(h: Hud) -> void:
	var l: Array = pen.get("lista", [[], []])
	if _tv_bola():
		PlacarTV.penaltis(h, P(), foe_p(), l, int(pen["s"]), _camisas())
	for s in 2 if not _tv_bola() else 0:
		var x := h.W * 0.5 + (-260.0 if s == 0 else 100.0)
		for i in maxi(5, (l[s] as Array).size()):
			var c := Vector2(x + i * 40, 150)
			h.draw_circle(c, 14, Color(Hud.NAVY, 0.85), true, -1, true)
			if i < (l[s] as Array).size():
				h.draw_circle(c, 10, Hud.TEAL if l[s][i] else Hud.CORAL, true, -1, true)
	if str(pen["fase"]) != "mira":
		return
	if int(pen["s"]) == 0:
		h.hint("{left}{right} escolhe o canto  ·  segure {x} e solte para chutar", h.H - 60, 28)
		if charge >= 0.0:
			h.bar(Rect2(h.W * 0.5 - 120, h.H - 130, 240, 18), charge, Hud.CORAL if charge > 0.86 else Hud.TEAL, zone)
	else:
		h.hint("Goleiro: {left}{right} escolhe o lado, ou fique no meio  (%s)" % ["esquerda", "meio", "direita"][int(pen["mira"]) + 1], h.H - 60, 28)


func _map_pos(pos: Vector3, rect: Rect2) -> Vector2:
	var axis := Vector2(pos.x / HW, pos.z / HL)
	if cam.sideline:
		axis = Vector2(-axis.y, axis.x)
	return rect.get_center() + rect.size * axis.clamp(Vector2(-1,-1),Vector2(1,1)) * 0.5


func _radar(h: Hud) -> void:
	if not Save.opt("radar"):
		return
	if _tv_bola():
		var alto := 118.0 if pitch == "campo" else 104.0
		var larg := alto * HL / HW
		var r2 := Rect2(h.W * 0.5 - larg * 0.5, h.H - alto - (86.0 if t < 50.0 else 30.0), larg, alto)      # sobe enquanto a linha de comandos aparece
		var ref := Rect2(0, 0, 1, 1)
		var gente: Array = []
		for m: Mover in all:
			if not m.data.has("fora"):
				gente.append([_map_pos(m.p, ref), int(m.data["s"]), m == ctl])
		var ar := Vector2(16.5 / (HL * 2.0), 40.3 / (HW * 2.0)) if pitch == "campo" else Vector2(float(C["area"]) / (HL * 2.0), 0.62)
		PlacarTV.radar(h, r2, ar, gente, _map_pos(bp, ref), _camisas())
		return
	var size := Vector2(HW,HL) * minf(120.0/HW,190.0/HL)
	if cam.sideline:
		size = Vector2(size.y, size.x)
	var r := Rect2(Vector2(h.W-48,h.H-60)-size,size)
	var c := r.get_center()
	var paint := Color(1,1,1,0.35)
	h.rect(r.grow(8),Color(Hud.NAVY,0.67),8)
	h.draw_rect(r,paint,false,1.5)
	var span := Vector2(0,size.y*0.5) if cam.sideline else Vector2(size.x*0.5,0)
	h.draw_line(c-span,c+span,paint,1.5)
	h.draw_arc(c,12,0,TAU,28,paint,1.3,true)
	for m: Mover in all:
		var q := _map_pos(m.p,r)
		if m == ctl:
			h.draw_arc(q,7.5,0,TAU,18,Hud.GOLD,1.8,true)
		h.draw_circle(q,4.0,Hud.GOLD if m == ctl else (Hud.TEAL if m.data["s"] == 0 else Hud.CORAL),true,-1,true)
	h.draw_circle(_map_pos(bp,r),4.6,Hud.NAVY,true,-1,true)
	h.draw_circle(_map_pos(bp,r),3.1,Color.WHITE,true,-1,true)


## Quanto o robô segura o chute.
func _bot_charge() -> float:
	return rng.randf_range(0.25, 0.65)


var _bq := {}
func _bot(dt: float) -> void:
	Ctl.bot_btn = {}
	Ctl.bot_dir = Vector2.ZERO
	if st == "pen":
		Ctl.bot_dir.x = [-1.0, 0.0, 1.0][int(pen["n"][0] * 7 + pen["n"][1] * 5 + int(tm)) % 3]
		Ctl.bot_btn["x"] = int(pen["s"]) == 0 and float(pen["t"]) > 1.0 and charge < 0.4
		return
	if st != "jogo" or ctl == null:
		return
	var m := ctl
	_bq["t"] = float(_bq.get("t", 0.0)) - dt
	if own != m or not pend.is_empty():
		_bq["seg"] = 0
	if own == m and not pend.is_empty():
		return
	if own == m:
		if charge >= 0.0:
			Ctl.bot_dir = Vector2(float(_bq.get("cx", 0.7)), 0.3)
			Ctl.bot_btn["x"] = charge < float(_bq.get("cp", 0.45))
			_bq["seg"] = 0
			return
		# o aperto só é lido no quadro seguinte: segura até a barra começar a subir
		if int(_bq.get("seg", 0)) > 0:
			_bq["seg"] = int(_bq["seg"]) - 1
			Ctl.bot_btn["x"] = true
			return
		if fixo > 0.0:
			Ctl.bot_dir = Vector2(0.8, 0.5)
			var tp := str(kick["tipo"])
			if own_t > 0.8 and pend.is_empty():
				if tp == "penalti" or tp == "falta" and kind == "futebol" and m.dist(goal_of(0)) < 24.0:
					_bq["cx"] = rng.randf_range(0.5, 0.9) * (1.0 if rng.randf() < 0.5 else -1.0)
					_bq["cp"] = 0.45 if tp == "penalti" else 0.6
					_bq["seg"] = 2
					Ctl.bot_btn["x"] = true
				else:
					var o: Mover = _cross_to(0) if tp == "escanteio" else null
					if o == null:
						o = _option(m)[0]
					if o != null:
						Ctl.bot_dir = Vector2(o.p.x - m.p.x, m.p.z - o.p.z).normalized()
					Ctl.bot_btn["y" if tp == "escanteio" else "a"] = fmod(own_t, 0.4) < 0.2
			return
		if m.data["gk"]:
			Ctl.bot_dir = Vector2(0.3, 1)
			Ctl.bot_btn["a"] = own_t > 0.8
			return
		if tat.serve() and not novato:
			_bot_pensa(m, dt)
			return
		var g := goal_of(0)
		var dir := (g - m.p).normalized()
		for o: Mover in M[1]:
			var v := m.p - o.p
			var l := v.length()
			if l < 3.5 and l > 0.01 and not o.data["gk"]:
				dir += v / l * (3.5 - l) * 0.3
		var k := _keep_out(m, m.p + dir * 1.0)
		dir = (k - m.p).normalized() if k.distance_to(m.p) > 0.2 else Vector3.ZERO
		Ctl.bot_dir = Vector2(dir.x, -dir.z).limit_length(1.0)
		Ctl.bot_btn["r"] = stam > 0.4
		if float(_bq["t"]) <= 0.0:
			_bq["t"] = 0.35
			if rng.randf() < _quality(m) * 1.0:
				_bq["cx"] = _corner(0)
				_bq["cp"] = _bot_charge()
				_bq["seg"] = 2
				Ctl.bot_btn["x"] = true
			elif (_pressure(m) > 0.55 and rng.randf() < 0.6) or own_t > 3.0:
				var o := _option(m)
				if o[0] != null:
					var v := (o[0] as Mover).p - m.p
					Ctl.bot_dir = Vector2(v.x, -v.z).normalized()
				Ctl.bot_btn["a"] = true
			elif _pressure(m) > 0.5:
				Ctl.bot_btn["b"] = true
		return
	var to := own.p if own != null else bp
	if own != null:
		to += (goal_of(1) - to).normalized() * 0.6
	var v := to - m.p
	Ctl.bot_dir = Vector2(v.x, -v.z).limit_length(1.0)
	Ctl.bot_btn["r"] = v.length() > 2.0 and stam > 0.3
	if own != null and own.data["s"] == 1 and m.dist(own.p) < 1.4 and float(_bq["t"]) <= 0.0:
		_bq["t"] = rng.randf_range(0.4, 1.0)
		Ctl.bot_btn["a"] = true


## O robô no lugar da pessoa decide com a Tatica e responde pelos mesmos botões: direção, corrida, passe, chute e drible.
func _bot_pensa(m: Mover, dt: float) -> void:
	var r := tat.rumo(m, dt)
	var to := _keep_out(m, r[0])
	var beira := 0.9 + absf(m.v.x) * 0.22
	to.x = clampf(to.x, -HW + beira, HW - beira)
	var v := to - m.p
	var vel := float(r[1])
	var run := float(C["run"]) * 0.93
	var d := Vector2(v.x, -v.z)
	if d.length() > 0.15:
		Ctl.bot_dir = d.normalized() * clampf(vel / run, 0.25, 1.0)
	Ctl.bot_btn["r"] = vel > run * 1.06 and stam > 0.2
	if float(_bq["t"]) > 0.0:
		return
	_bq["t"] = 0.32
	m.data["desv"] = rng.randf_range(-1, 1)
	var o := tat.pensa(m)
	match str(o["acao"]):
		"chuta":
			_bq["cx"] = _corner(0)
			_bq["cp"] = _bot_charge()
			_bq["seg"] = 2
			Ctl.bot_btn["x"] = true
		"passa":
			var q: Vector3 = (o["alvo"] as Mover).p - m.p
			Ctl.bot_dir = Vector2(q.x, -q.z).normalized()
			Ctl.bot_btn["y" if bool(o["alto"]) else "a"] = true
		"finta":
			Ctl.bot_btn["b"] = true
