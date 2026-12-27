class_name GymPerf
extends RefCounted
## Lógica de uma apresentação de ginástica artística, rítmica ou nado artístico, sem nada de cena: recebe os
## botões (set_in), anda no tempo (step) e guarda o que aconteceu (descontos, quedas, eventos para som e imagem).
## O jogador, o robô de teste e os rivais passam pela mesma lógica; os rivais e o robô apertam os botões por ai().
##
## Série: um elemento por grupo (SLOTS), cada um com valor de dificuldade e folga (janela de tempo).
## Nota D = base + valores dos elementos que valeram. Nota E = 10 - descontos, vista por cinco juízes.
##
## Gesto base (solo, trave, saídas): aperte {a} no anel (impulso), segure (grupa, gira ou abre o espacate) e solte
## quando a barra chegar ao dourado. O erro em segundos vira cravada, passo, mãos no chão ou queda.

const BASE := {"solo": 3.0, "trave": 3.2, "barra": 2.5, "paralelas": 2.72, "fita": 3.0, "nado": 2.6}
const DED := [0.0, 0.1, 0.3, 0.5, 1.0]
const TH := [0.045, 0.095, 0.16, 0.24]
const GRADE := ["CRAVOU", "PASSO PEQUENO", "PASSO GRANDE", "MÃOS NO CHÃO", "QUEDA"]
const GRADE_TXT := ["", "Passo pequeno", "Passo grande", "Mãos no chão", "Queda"]
const SEQ := {"esp": ["right", "down", "left", "up"], "ser": ["up", "down"], "cir": ["left", "right"]}
const PAD_NAME := {"esp": "ESPIRAL", "ser": "SERPENTINA", "cir": "CÍRCULOS"}

# grupo: [rótulo, técnica, [[nome, valor, folga, parâmetros] x 3]]  (do mais seguro ao mais arriscado)
## O solo masculino não tem dança: são cinco diagonais. Use slots(kind), que troca a lista quando `masc` está ligado.
static var masc := false
const SOLO_M := [
	["1ª diagonal", "acro", [
		["Rodante e duplo grupado", 0.4, 1.1, {"need": 720.0, "T": 1.08, "sh": "gru"}],
		["Rodante e duplo carpado", 0.5, 0.95, {"need": 720.0, "T": 1.1, "sh": "car"}],
		["Rodante e duplo esticado com pirueta", 0.8, 0.76, {"need": 720.0, "T": 1.16, "sh": "est", "tw": 360.0}]]],
	["2ª diagonal", "acro", [
		["Reversão e mortal para frente", 0.2, 1.2, {"need": 360.0, "T": 0.9, "sh": "gru", "fr": 1}],
		["Reversão e mortal esticado com pirueta", 0.4, 1.0, {"need": 360.0, "T": 0.98, "sh": "est", "fr": 1, "tw": 360.0}],
		["Reversão e duplo mortal para frente", 0.6, 0.82, {"need": 720.0, "T": 1.1, "sh": "gru", "fr": 1}]]],
	["3ª diagonal", "acro", [
		["Rodante e mortal esticado com pirueta", 0.2, 1.2, {"need": 360.0, "T": 0.96, "sh": "est", "tw": 360.0}],
		["Rodante e mortal com dupla pirueta", 0.3, 1.0, {"need": 360.0, "T": 1.0, "sh": "est", "tw": 720.0}],
		["Rodante e mortal com tripla pirueta", 0.5, 0.78, {"need": 360.0, "T": 1.04, "sh": "est", "tw": 1080.0}]]],
	["4ª diagonal", "acro", [
		["Reversão e mortal carpado", 0.2, 1.2, {"need": 360.0, "T": 0.9, "sh": "car", "fr": 1}],
		["Reversão e mortal com dupla pirueta", 0.4, 0.98, {"need": 360.0, "T": 1.0, "sh": "est", "fr": 1, "tw": 720.0}],
		["Reversão e duplo carpado para frente", 0.7, 0.78, {"need": 720.0, "T": 1.12, "sh": "car", "fr": 1}]]],
	["Diagonal final", "acro", [
		["Rodante e mortal carpado", 0.2, 1.15, {"need": 360.0, "T": 0.92, "sh": "car"}],
		["Rodante e duplo carpado", 0.5, 0.95, {"need": 720.0, "T": 1.1, "sh": "car"}],
		["Rodante e duplo com dupla pirueta", 0.7, 0.74, {"need": 720.0, "T": 1.16, "sh": "gru", "tw": 720.0}]]],
]


static func slots(k: String) -> Array:
	return SOLO_M if masc and k == "solo" else SLOTS[k]


const SLOTS := {
	"solo": [
		["1ª diagonal", "acro", [
			["Rodante e mortal esticado", 0.3, 1.2, {"need": 360.0, "T": 0.95, "sh": "est"}],
			["Rodante e duplo grupado", 0.5, 1.0, {"need": 720.0, "T": 1.08, "sh": "gru"}],
			["Rodante e duplo esticado com pirueta", 0.8, 0.78, {"need": 720.0, "T": 1.16, "sh": "est", "tw": 360.0}]]],
		["Giro", "giro", [
			["Giro duplo", 0.2, 1.2, {"need": 720.0}],
			["Giro triplo", 0.3, 1.0, {"need": 1080.0}],
			["Giro quádruplo com a perna alta", 0.5, 0.8, {"need": 1440.0, "alta": 1}]]],
		["2ª diagonal", "acro", [
			["Reversão e mortal para frente", 0.2, 1.2, {"need": 360.0, "T": 0.9, "sh": "gru", "fr": 1}],
			["Reversão e mortal esticado com pirueta", 0.4, 1.0, {"need": 360.0, "T": 0.98, "sh": "est", "fr": 1, "tw": 360.0}],
			["Reversão e duplo mortal para frente", 0.6, 0.82, {"need": 720.0, "T": 1.1, "sh": "gru", "fr": 1}]]],
		["Salto de dança", "salto", [
			["Grand jeté", 0.1, 1.2, {}],
			["Salto com troca de pernas", 0.3, 1.0, {"troca": 1}],
			["Salto com troca e meio giro", 0.5, 0.8, {"troca": 1, "tw": 180.0}]]],
		["Diagonal final", "acro", [
			["Rodante e mortal carpado", 0.2, 1.15, {"need": 360.0, "T": 0.92, "sh": "car"}],
			["Rodante e duplo carpado", 0.5, 0.95, {"need": 720.0, "T": 1.1, "sh": "car"}],
			["Rodante e duplo com dupla pirueta", 0.7, 0.74, {"need": 720.0, "T": 1.16, "sh": "gru", "tw": 720.0}]]],
	],
	"trave": [
		["Salto de dança", "salto", [
			["Salto espacate", 0.1, 1.2, {}],
			["Salto com troca de pernas", 0.3, 1.0, {"troca": 1}],
			["Salto anel", 0.5, 0.8, {"anel": 1}]]],
		["Giro", "giro", [
			["Giro simples", 0.1, 1.25, {"need": 360.0}],
			["Giro duplo", 0.4, 0.95, {"need": 720.0}],
			["Giro duplo com a perna alta", 0.6, 0.75, {"need": 720.0, "alta": 1}]]],
		["Série acrobática", "acro", [
			["Flic-flac", 0.2, 1.2, {"need": 360.0, "T": 0.62, "sh": "flic"}],
			["Mortal para trás esticado", 0.5, 0.95, {"need": 360.0, "T": 0.74, "sh": "est"}],
			["Mortal para trás com pirueta", 0.7, 0.75, {"need": 360.0, "T": 0.8, "sh": "est", "tw": 360.0}]]],
		["Equilíbrio", "pose", [
			["Avião, 2 segundos", 0.1, 1.2, {"T": 2.0, "p": "aviao"}],
			["Escala em Y, 3 segundos", 0.2, 1.0, {"T": 3.0, "p": "y"}],
			["Parada de mãos, 3 segundos", 0.4, 0.8, {"T": 3.0, "p": "parada"}]]],
		["Saída", "said", [
			["Mortal esticado", 0.2, 1.2, {"need": 360.0, "T": 0.85, "sh": "est"}],
			["Duplo grupado", 0.4, 1.0, {"need": 720.0, "T": 1.0, "sh": "gru"}],
			["Duplo carpado com pirueta", 0.7, 0.75, {"need": 720.0, "T": 1.05, "sh": "car", "tw": 360.0}]]],
	],
	"barra": [
		["1ª largada", "larg", [
			["Contramovimento afastado", 0.4, 1.15, {"Tf": 0.62, "req": 0.3, "p": "afa"}],
			["Contramovimento esticado", 0.5, 1.0, {"Tf": 0.66, "req": 0.45, "p": "est"}],
			["Duplo mortal sobre a barra", 0.8, 0.78, {"Tf": 0.76, "req": 0.65, "p": "duplo"}]]],
		["Pirueta", "pir", [
			["Gigante com meia pirueta", 0.2, 1.2, {"tw": 180.0, "req": 0.15}],
			["Gigante com pirueta", 0.3, 1.0, {"tw": 360.0, "req": 0.25}],
			["Gigante com pirueta e meia", 0.5, 0.8, {"tw": 540.0, "req": 0.35}]]],
		["2ª largada", "larg", [
			["Contramovimento carpado", 0.4, 1.1, {"Tf": 0.62, "req": 0.3, "p": "car"}],
			["Mortal à frente com retomada", 0.6, 0.92, {"Tf": 0.68, "req": 0.5, "p": "duplo", "um": 1}],
			["Duplo mortal com pirueta sobre a barra", 0.9, 0.7, {"Tf": 0.8, "req": 0.7, "p": "duplo", "tw": 360.0}]]],
		["Pegada cubital", "pir", [
			["Gigante cubital", 0.2, 1.2, {"tw": 180.0, "req": 0.15}],
			["Gigante cubital com pirueta", 0.3, 1.0, {"tw": 360.0, "req": 0.25}],
			["Gigante cubital com dupla pirueta", 0.5, 0.78, {"tw": 720.0, "req": 0.38}]]],
		["3ª largada", "larg", [
			["Contramovimento afastado com meia-volta", 0.4, 1.1, {"Tf": 0.62, "req": 0.3, "p": "afa", "tw": 180.0}],
			["Contramovimento esticado com pirueta", 0.5, 0.95, {"Tf": 0.68, "req": 0.45, "p": "est", "tw": 360.0}],
			["Duplo mortal carpado sobre a barra", 0.8, 0.75, {"Tf": 0.78, "req": 0.66, "p": "duplo"}]]],
		["Saída", "said", [
			["Duplo esticado", 0.3, 1.15, {"need": 720.0, "T": 1.05, "sh": "est", "req": 0.3}],
			["Duplo esticado com pirueta", 0.5, 0.95, {"need": 720.0, "T": 1.1, "sh": "est", "tw": 360.0, "req": 0.45}],
			["Triplo grupado", 0.8, 0.72, {"need": 1080.0, "T": 1.22, "sh": "gru", "req": 0.7}]]],
	],
	"paralelas": [
		["Troca para a barra baixa", "troca", [
			["Voo simples para a barra baixa", 0.2, 1.2, {"Tf": 0.6, "req": 0.2, "p": "est"}],
			["Voo com mortal para a barra baixa", 0.4, 1.0, {"Tf": 0.68, "req": 0.4, "p": "duplo", "um": 1}],
			["Voo com mortal e pirueta", 0.6, 0.8, {"Tf": 0.72, "req": 0.55, "p": "duplo", "um": 1, "tw": 360.0}]]],
		["Troca para a barra alta", "troca", [
			["Voo para a barra alta", 0.3, 1.15, {"Tf": 0.6, "req": 0.25, "p": "est"}],
			["Voo com meia pirueta", 0.5, 0.95, {"Tf": 0.64, "req": 0.4, "p": "est", "tw": 180.0}],
			["Voo com pirueta", 0.6, 0.8, {"Tf": 0.68, "req": 0.5, "p": "est", "tw": 360.0}]]],
		["Largada na barra alta", "larg", [
			["Contramovimento afastado", 0.4, 1.15, {"Tf": 0.62, "req": 0.3, "p": "afa"}],
			["Contramovimento carpado", 0.5, 1.0, {"Tf": 0.64, "req": 0.45, "p": "car"}],
			["Mortal à frente com retomada", 0.7, 0.8, {"Tf": 0.7, "req": 0.6, "p": "duplo", "um": 1}]]],
		["Pirueta na parada de mãos", "pir", [
			["Gigante com meia pirueta", 0.2, 1.2, {"tw": 180.0, "req": 0.15}],
			["Gigante com pirueta", 0.3, 1.0, {"tw": 360.0, "req": 0.25}],
			["Gigante com pirueta e meia", 0.5, 0.8, {"tw": 540.0, "req": 0.35}]]],
		["2ª largada", "larg", [
			["Contramovimento carpado com meia-volta", 0.4, 1.1, {"Tf": 0.62, "req": 0.3, "p": "car", "tw": 180.0}],
			["Contramovimento esticado", 0.5, 0.98, {"Tf": 0.66, "req": 0.45, "p": "est"}],
			["Mortal afastado com retomada", 0.7, 0.78, {"Tf": 0.7, "req": 0.6, "p": "duplo", "um": 1}]]],
		["Saída", "said", [
			["Duplo grupado", 0.3, 1.15, {"need": 720.0, "T": 1.0, "sh": "gru", "req": 0.3}],
			["Duplo carpado", 0.5, 0.95, {"need": 720.0, "T": 1.05, "sh": "car", "req": 0.45}],
			["Duplo com pirueta", 0.7, 0.75, {"need": 720.0, "T": 1.1, "sh": "gru", "tw": 360.0, "req": 0.6}]]],
	],
	"fita": [
		["Giro", "pad", [
			["Pivô com espiral", 0.2, 1.2, {"pad": "esp", "lo": 2.2, "hi": 6.2, "T": 4.0, "c": "pivo", "v": 1}],
			["Pivô duplo com espiral", 0.4, 1.0, {"pad": "esp", "lo": 3.0, "hi": 6.0, "T": 4.2, "c": "pivo", "v": 2}],
			["Pivô triplo com espiral fechada", 0.6, 0.8, {"pad": "esp", "lo": 3.8, "hi": 6.0, "T": 4.4, "c": "pivo", "v": 3}]]],
		["Salto", "pad", [
			["Jeté com serpentina", 0.2, 1.2, {"pad": "ser", "lo": 2.4, "hi": 6.6, "T": 3.6, "c": "jete", "v": 1}],
			["Dois jetés com serpentina", 0.4, 1.0, {"pad": "ser", "lo": 3.2, "hi": 6.4, "T": 4.0, "c": "jete", "v": 2}],
			["Jeté com giro e serpentina rápida", 0.6, 0.8, {"pad": "ser", "lo": 4.0, "hi": 6.4, "T": 4.2, "c": "jete", "v": 3}]]],
		["Equilíbrio", "pad", [
			["Arabesque com círculos", 0.2, 1.2, {"pad": "cir", "lo": 1.1, "hi": 3.2, "T": 4.0, "c": "arab", "v": 1}],
			["Equilíbrio alto com círculos", 0.3, 1.0, {"pad": "cir", "lo": 1.5, "hi": 3.0, "T": 4.4, "c": "arab", "v": 2}],
			["Equilíbrio longo com círculos", 0.5, 0.8, {"pad": "cir", "lo": 1.8, "hi": 2.9, "T": 5.0, "c": "arab", "v": 3}]]],
		["Lançamento", "lanc", [
			["Lançamento baixo", 0.3, 1.2, {"tz": 0.5, "Tf": 1.3, "rol": 0}],
			["Lançamento com rolamento", 0.5, 1.0, {"tz": 0.7, "Tf": 1.8, "rol": 1}],
			["Lançamento alto com dois rolamentos", 0.8, 0.78, {"tz": 0.9, "Tf": 2.3, "rol": 2}]]],
		["Final", "pad", [
			["Passos com serpentina", 0.1, 1.2, {"pad": "ser", "lo": 2.2, "hi": 6.6, "T": 3.4, "c": "passos", "v": 1}],
			["Estrela com espiral", 0.3, 1.0, {"pad": "esp", "lo": 3.0, "hi": 6.0, "T": 3.6, "c": "estrela", "v": 2}],
			["Salto com giro e espiral", 0.5, 0.8, {"pad": "esp", "lo": 3.8, "hi": 6.0, "T": 3.8, "c": "giro", "v": 3}]]],
	],
	"nado": [
		["Figura", "rit", [
			["Vertical", 0.3, 1.2, {"c": "vertical", "nn": 4, "L": 5.0}],
			["Vertical com giro", 0.5, 1.0, {"c": "vertical", "nn": 6, "L": 5.4, "giro": 1}],
			["Espacate invertido com giro", 0.7, 0.8, {"c": "espacate", "nn": 8, "L": 5.8, "giro": 1}]]],
		["Braços", "rit", [
			["Sequência de braços", 0.2, 1.2, {"c": "bracos", "nn": 5, "L": 4.6}],
			["Braços e pernas de balé", 0.4, 1.0, {"c": "bale", "nn": 7, "L": 5.0}],
			["Híbrido longo", 0.6, 0.8, {"c": "bale", "nn": 9, "L": 5.6}]]],
		["Acrobacia", "acro", [
			["Plataforma", 0.4, 1.2, {"tz": 0.55, "Tf": 0.9, "h": 1.0}],
			["Lançamento com mortal", 0.7, 1.0, {"tz": 0.75, "Tf": 1.1, "h": 1.7, "rot": 360.0}],
			["Lançamento com mortal e pirueta", 0.9, 0.8, {"tz": 0.9, "Tf": 1.25, "h": 2.2, "rot": 360.0, "tw": 360.0}]]],
		["Formação", "rit", [
			["Estrela flutuante", 0.2, 1.2, {"c": "estrela_n", "nn": 4, "L": 4.8}],
			["Estrela que gira", 0.4, 1.0, {"c": "estrela_n", "nn": 6, "L": 5.2, "giro": 1}],
			["Estrela com pernas de balé", 0.5, 0.8, {"c": "estrela_n", "nn": 8, "L": 5.6, "bale": 1}]]],
		["Acrobacia final", "acro", [
			["Torre", 0.4, 1.2, {"tz": 0.6, "Tf": 0.9, "h": 1.2}],
			["Lançamento alto carpado", 0.7, 0.95, {"tz": 0.8, "Tf": 1.15, "h": 2.0, "rot": 360.0}],
			["Lançamento com duplo mortal", 1.0, 0.72, {"tz": 0.95, "Tf": 1.35, "h": 2.6, "rot": 720.0}]]],
	],
}

var kind := "solo"
var rng := RandomNumberGenerator.new()
var amplitude := 0.0
var wk := 1.0                      # folga geral das janelas (dificuldade e acessibilidade)
var skill := 0.7                   # só para ai()
var E: Array = []                  # elementos da série
var i := -1
var e: Dictionary = {}             # elemento atual
var st := "ini"
var tt := 0.0
var T := 0.0
var done := false
var ded: Array = []                # [[texto, valor]]
var pen := 0.0                     # penalidades neutras (linha, tempo)
var falls := 0
var evs: Array = []                # eventos deste passo: [nome, valor]
var g: Dictionary = {}             # gesto em andamento
var gid := 0
# botões
var in_a := false
var in_b := false
var in_dir := Vector2.ZERO
var hit_a := false
var hit_b := false
var hits: Array = []
var _pd := Vector2.ZERO
# solo e fita: posição no tablado
var pos := Vector2(-4.4, -4.4)
var from := Vector2.ZERO
var dirv := Vector2(0.7071, 0.7071)
var s := 0.0
var grade := 0
var sgn := 1.0
var out_m := 0.0
# trave
var lean := 0.0
var leanv := 0.0
var wob_t := 0.0
var wait := 0.0
var beam_z := -1.9
# barras
var phi := 0.0
var om := 0.0
var bar := 0
var Em := 0.0
var empty := 0
var pumped := false
var pump_q := -1.0
var stall := false
var fl_t := 0.0
var fl_ok := 0
var trig_q := 0.0
var cw := 0.0
# fita
var cad := 0.0                    # traços por segundo
var iv := 9.0
var hit_t := 0.0
var seq_k := 0
var in_band := 0.0
var band_t := 0.0
var knot := 0.0
var knotted := false
var low_t := 0.0
var over_t := 0.0
var ph := 0.0                      # fase do desenho da fita (anda com as teclas certas)
var charge := 0.0
var charged := false
# nado
var notes: Array = []              # {t, k, done, q}
var sync := 0.75
var sync_sum := 0.0
var sync_n := 0.0
var bias: Array = []
var last := ""
var last_t := 9.0
var last_err := 0.0
var streak := 0
var aip: Dictionary = {}


func _init(k: String, picks: Array, sd: int, window := 1.0, sk := 0.7) -> void:
	kind = k
	rng.seed = sd
	wk = window
	skill = sk
	var sl: Array = slots(k)
	for n in sl.size():
		var o: Array = sl[n][2][clampi(int(picks[n]), 0, 2)]
		var d: Dictionary = (o[3] as Dictionary).duplicate()
		d["n"] = o[0]
		d["v"] = o[1]
		d["wf"] = o[2]
		d["t"] = sl[n][1]
		d["g"] = sl[n][0]
		d["ok"] = false
		d["lvl"] = clampi(int(picks[n]), 0, 2)
		E.append(d)
	for j in 8:
		bias.append(rng.randf_range(-1.0, 1.0))
	if kind in ["barra", "paralelas"]:
		phi = 0.0
	if kind == "trave":
		pos = Vector2(0, beam_z)


## Valor de partida de uma série (todos os elementos valendo).
static func d_of(k: String, picks: Array) -> float:
	var v := float(BASE[k])
	var sl: Array = slots(k)
	for n in sl.size():
		v += float(sl[n][2][clampi(int(picks[n]), 0, 2)][1])
	return v


## Série que um atleta com esta habilidade escolheria.
static func ai_picks(k: String, sk: float, r: RandomNumberGenerator) -> Array:
	var out: Array = []
	for n in slots(k).size():
		out.append(clampi(int(round((sk - 0.5) / 0.4 * 2.0 + r.randfn(0.0, 0.55))), 0, 2))
	return out


func set_in(a: bool, b: bool, d: Vector2) -> void:
	hit_a = a and not in_a
	hit_b = b and not in_b
	in_a = a
	in_b = b
	hits = []
	if d.x < -0.5 and _pd.x >= -0.5:
		hits.append("left")
	if d.x > 0.5 and _pd.x <= 0.5:
		hits.append("right")
	if d.y > 0.5 and _pd.y <= 0.5:
		hits.append("up")
	if d.y < -0.5 and _pd.y >= -0.5:
		hits.append("down")
	_pd = d
	in_dir = d


func d_score() -> float:
	var v := float(BASE[kind])
	for x: Dictionary in E:
		if x["ok"]:
			v += float(x["v"])
	return v


func d_plan() -> float:
	var v := float(BASE[kind])
	for x: Dictionary in E:
		v += float(x["v"])
	return v


func ded_sum() -> float:
	var v := 0.0
	for d: Array in ded:
		v += float(d[1])
	return v


func e_score() -> float:
	return clampf(10.0 - ded_sum(), 0.0, 10.0)


## Cinco juízes de execução; a nota é a média dos três do meio.
func panel() -> Array:
	var out: Array = []
	var x := e_score()
	for j in 5:
		out.append(clampf(snappedf(x + rng.randfn(0.0, 0.09) - 0.05, 0.1), 0.0, 10.0))
	return out


static func panel_avg(p: Array) -> float:
	var q := p.duplicate()
	q.sort()
	return (float(q[1]) + float(q[2]) + float(q[3])) / 3.0


func _ded(txt: String, v: float) -> void:
	if v <= 0.0:
		return
	ded.append([txt, v])
	evs.append(["ded", txt, v])


func _ev(n: String, v: Variant = 0.0) -> void:
	evs.append([n, v])


func _go(n: String) -> void:
	st = n
	tt = 0.0


func step(dt: float) -> void:
	evs = []
	if done:
		return
	T += dt
	tt += dt
	last_t += dt
	match kind:
		"solo":
			_solo(dt)
		"trave":
			_trave(dt)
		"barra", "paralelas":
			_bars(dt)
		"fita":
			_fita(dt)
		"nado":
			_nado(dt)


func _next() -> void:
	i += 1
	g = {}
	if i >= E.size():
		e = {}
		_go("fim")
		_ev("fim")
		return
	e = E[i]
	_ev("el", i)
	_go("prep")


# ------------------------------------------------------------------ gesto: impulso, segurar e soltar

## app: segundos até o anel fechar (0 = já começa valendo); H: quanto segurar; Tm: duração (voo ou salto).
func _g_start(mode: String, app: float, H: float, Tm: float, wf: float) -> void:
	gid += 1
	g = {"id": gid, "mode": mode, "app": app, "H": H, "T": Tm, "wf": wf, "ph": 0 if app > 0.0 else 1, "t": 0.0, "h": 0.0, "e1": 0.0, "any": app <= 0.0, "tau": -H, "grade": -1}


## O painel usa os mesmos intervalos da avaliação, inclusive na fita e na água.
func margin(grade: int) -> float:
	return wk * (1.0 + amplitude * (0.18 if grade == 0 else -0.12 * grade / 3.0))


func exact_catch(fraction: float) -> float:
	return cw * fraction * margin(0) / margin(3)


func _g_tick(dt: float) -> bool:
	g["t"] = float(g["t"]) + dt
	var t := float(g["t"])
	if int(g["ph"]) == 0:
		var er := t - float(g["app"])
		if hit_a and er > -0.4:
			g["e1"] = er
			g["ph"] = 1
			g["t"] = 0.0
			g["any"] = true
			_ev("impulso", er)
		elif er > 0.26:
			g["e1"] = 0.26
			g["ph"] = 1
			g["t"] = 0.0
			_ev("impulso", 0.26)
		return false
	if int(g["ph"]) == 2:
		return true
	if in_a:
		g["h"] = float(g["h"]) + dt
		g["any"] = true
	var h := float(g["h"])
	var H := float(g["H"])
	g["tau"] = h - H
	var end := t >= float(g["T"])
	if str(g["mode"]) == "giro":
		end = (bool(g["any"]) and h > 0.0 and not in_a) or h > H + 0.4 or (h <= 0.0 and t > 1.2)
	if not end:
		return false
	g["ph"] = 2
	var tau := float(g["tau"])
	if in_a and str(g["mode"]) != "giro":
		tau += 0.04
	var wf := float(g["wf"]) * (1.0 - 0.3 * minf(1.0, absf(float(g["e1"])) / 0.2))
	var gr := 4
	for k in 4:
		# Para a mesma figura, uma execução ampla favorece a finalização
		# exata, mas tolera menos atraso antes de perder o elemento.
		if absf(tau) <= float(TH[k]) * margin(k) * wf:
			gr = k
			break
	g["tau"] = tau
	g["grade"] = gr
	return true


## Desconto do impulso (anel): cedo sai fraco, tarde sai longo.
func _imp_ded() -> void:
	var er := absf(float(g["e1"]))
	if er > 0.14 * wk:
		_ded("Impulso fora do tempo", 0.3)
	elif er > 0.07 * wk:
		_ded("Impulso impreciso", 0.1)


func _form(tau: float, wf: float) -> void:
	_ded("Forma e amplitude", snappedf(0.06 + 0.1 * clampf(absf(tau) / (TH[0] * margin(0) * wf), 0.0, 1.0), 0.01))


# ------------------------------------------------------------------ solo

func _solo(dt: float) -> void:
	match st:
		"ini":
			if tt >= 1.6:
				_next()
				_solo_prep()
		"prep":
			pos = (e["p0"] as Vector2).lerp(from, smoothstep(0.0, 1.0, tt / float(e["prep"])))
			if tt >= float(e["prep"]):
				pos = from
				var ty := str(e["t"])
				if ty == "acro":
					_g_start("voo", 2.0, 0.524 * float(e["T"]), float(e["T"]), float(e["wf"]))
				elif ty == "giro":
					_g_start("giro", 0.6, float(e["need"]) / 864.0, 9.0, float(e["wf"]))
				else:
					_g_start("salto", 0.9, 0.42, 0.7, float(e["wf"]))
				_go("gesto")
		"gesto":
			var fin := _g_tick(dt)
			var ty := str(e["t"])
			var d_app: float = {"acro": 11.6, "giro": 0.0, "salto": 2.6}[ty]
			var vf: float = {"acro": 2.8, "giro": 0.0, "salto": 3.4}[ty]
			if int(g["ph"]) == 0:
				var u := clampf(float(g["t"]) / float(g["app"]), 0.0, 1.13)
				s = d_app * (u * u * 0.35 + u * 0.65)
			else:
				var late := clampf(float(g["e1"]) / 0.2, -0.6, 1.3)
				s = d_app * (1.0 + 0.04 * late) + vf * (1.0 + 0.4 * late) * minf(float(g["t"]), float(g["T"]) if ty != "giro" else 0.0)
			pos = from + dirv * s
			if fin:
				_solo_land()
		"pos":
			if tt >= float(e["pos_T"]):
				_next()
				if i < E.size():
					_solo_prep()
		"fim":
			if tt >= 1.8:
				done = true


func _solo_prep() -> void:
	var ty := str(e["t"])
	e["p0"] = pos
	if ty == "acro":
		# do canto mais próximo para o canto oposto
		var c := Vector2(5.4 * (1.0 if pos.x >= 0.0 else -1.0), 5.4 * (1.0 if pos.y >= 0.0 else -1.0))
		from = c
		dirv = (-c).normalized()
		e["prep"] = clampf(pos.distance_to(from) / 2.6, 1.0, 1.8)
	elif ty == "salto":
		# ao longo do lado, para o canto vizinho mais distante
		var c := Vector2(5.0 * (1.0 if pos.x >= 0.0 else -1.0), 5.0 * (1.0 if pos.y >= 0.0 else -1.0))
		from = c
		dirv = Vector2(0, -signf(c.y))
		e["prep"] = clampf(pos.distance_to(from) / 2.6, 0.8, 1.6)
	else:
		from = pos + (Vector2.ZERO - pos).normalized() * 1.6
		dirv = (Vector2.ZERO - pos).normalized()
		e["prep"] = 0.9
	s = 0.0


func _solo_land() -> void:
	var ty := str(e["t"])
	var tau := float(g["tau"])
	grade = int(g["grade"])
	sgn = signf(tau) if tau != 0.0 else 1.0
	_imp_ded()
	e["pos_T"] = 1.1
	if ty == "giro":
		if not bool(g["any"]) or float(g["h"]) <= 0.0:
			_ded("Giro não executado", 0.5)
			grade = 3
		else:
			e["ok"] = grade <= 2
			_ded(["", "Giro com ajuste", "Giro incompleto" if tau < 0.0 else "Giro passou do ponto", "Giro sem controle", "Giro sem controle"][grade], [0.0, 0.1, 0.3, 0.5, 0.5][grade])
			_form(tau, float(e["wf"]))
		grade = mini(grade, 3)
		e["pos_T"] = 0.7
	elif ty == "salto":
		e["ok"] = grade <= 2
		_ded(["", "Espacate curto" if tau < 0.0 else "Chegada pesada", "Pouca amplitude" if tau < 0.0 else "Chegada aberta", "Salto sem amplitude" if tau < 0.0 else "Tropeço na chegada", "Tropeço na chegada"][grade], [0.0, 0.1, 0.3, 0.5, 0.5][grade])
		_form(tau, float(e["wf"]))
		grade = mini(grade, 3) if tau > 0.0 else mini(grade, 1)
		e["pos_T"] = 0.7
	else:
		e["ok"] = grade <= 3
		_ded(GRADE_TXT[grade], DED[grade])
		_form(tau, float(e["wf"]))
		# passo: quem gira demais segue o embalo e pisa para a frente da passada (é assim que se sai da área)
		var step: float = [0.0, 0.3, 0.85, 0.5, 0.3][grade] * sgn
		e["step"] = step
		pos += dirv * step
		if grade == 4:
			falls += 1
			e["pos_T"] = 3.2
	out_m = maxf(absf(pos.x), absf(pos.y)) - 6.0
	if out_m > 0.0:
		var v := 0.1 if out_m < 0.35 else 0.3
		pen += v
		_ev("fora", v)
	_ev("chega", grade)
	_go("pos")


# ------------------------------------------------------------------ trave

func _balance(dt: float, k: float) -> void:
	leanv += (lean * 3.0 + (sin(T * 1.7) * 0.3 + sin(T * 4.3 + 1.0) * 0.2) * k) * dt
	leanv += in_dir.x * 3.6 * dt
	leanv *= 1.0 - dt * 1.4
	lean += leanv * dt
	wob_t -= dt
	if absf(lean) > 0.64 and wob_t <= 0.0 and absf(lean) < 1.0:
		wob_t = 1.3
		_ded("Desequilíbrio", 0.1 if absf(lean) < 0.84 else 0.3)
		_ev("bambeia", lean)


func _trave(dt: float) -> void:
	match st:
		"ini":
			# entrada: sobe pelo trampolim
			if tt >= 2.2:
				_next()
				_go("espera")
				wait = 0.0
		"espera":
			_balance(dt, 1.0)
			wait += dt
			if wait > (5.2 if str(e["t"]) == "said" else 3.5) and not e.has("pausa"):
				e["pausa"] = 1
				_ded("Pausa longa", 0.1)
			if absf(lean) >= 1.0:
				_trave_fall()
			elif (hit_a and tt > (1.7 if str(e["t"]) == "said" else 0.25)) or wait > 8.0:
				e["l0"] = lean
				match str(e["t"]):
					"pose":
						_go("pose")
					"giro":
						_g_start("giro", 0.0, float(e["need"]) / 720.0, 9.0, float(e["wf"]))
						_go("gesto")
					"salto":
						_g_start("salto", 0.0, 0.36, 0.6, float(e["wf"]))
						_go("gesto")
					_:
						_g_start("voo", 0.0, 0.524 * float(e["T"]), float(e["T"]), float(e["wf"]))
						_go("gesto")
				_ev("comeca", i)
		"pose":
			_balance(dt, 2.1 + 0.9 * (1.2 - float(e["wf"])) / 0.4)
			if absf(lean) >= 1.0:
				_trave_fall()
			elif tt >= float(e["T"]):
				e["ok"] = true
				_form(0.0, 1.0)
				_ev("firme")
				_go("firma")
		"gesto":
			var ty := str(e["t"])
			if ty == "giro":
				_balance(dt, 1.7)
				if absf(lean) >= 1.0:
					_trave_fall()
					return
			if _g_tick(dt):
				var tau := float(g["tau"])
				grade = int(g["grade"])
				sgn = signf(tau) if tau != 0.0 else 1.0
				if ty == "said":
					e["ok"] = grade <= 3
					_ded(GRADE_TXT[grade], DED[grade])
					_form(tau, float(e["wf"]))
					if grade == 4:
						falls += 1
					e["pos_T"] = 3.0 if grade == 4 else 1.3
					_ev("chega", grade)
					_go("pos")
					return
				_form(tau, float(e["wf"]))
				# a chegada empurra o equilíbrio: quanto pior o tempo e quanto mais torta saiu, mais forte
				var th3 := float(TH[2]) * wk * float(e["wf"])
				var side := signf(float(e["l0"])) if absf(float(e["l0"])) > 0.08 else (1.0 if rng.randf() < 0.5 else -1.0)
				var kick := (0.25 + 1.9 * minf(absf(tau) / th3, 1.5)) * (1.25 - 0.4 * float(e["wf"])) + absf(float(e["l0"])) * 1.6
				leanv = side * kick
				lean = float(e["l0"]) * 0.6
				if grade >= 4 or (ty == "giro" and float(g["h"]) <= 0.0):
					lean = side * 1.02
					_trave_fall()
					return
				e["ok"] = grade <= 2
				_ded(["", "Chegada com ajuste", "Chegada torta", "Chegada sem controle"][mini(grade, 3)], [0.0, 0.1, 0.3, 0.5][mini(grade, 3)])
				_ev("chega", grade)
				_go("firma")
		"firma":
			_balance(dt, 1.0)
			if absf(lean) >= 1.0:
				_trave_fall()
			elif tt >= 0.8:
				_next()
				if i < E.size():
					_go("espera")
					wait = 0.0
		"queda":
			if tt >= 3.6:
				lean = 0.0
				leanv = 0.0
				# o elemento em que caiu não vale; segue para o próximo
				if bool(e.get("caiu_em", false)):
					_next()
				if i < E.size():
					_go("espera")
					wait = 0.0
		"pos":
			if tt >= float(e["pos_T"]):
				_next()
		"fim":
			if tt >= 1.2:
				if T > 62.0:
					pen += 0.1
				done = true


func _trave_fall() -> void:
	falls += 1
	sgn = signf(lean) if lean != 0.0 else 1.0
	e["caiu_em"] = st in ["gesto", "pose"]
	_ded("Queda da trave", 1.0)
	_ev("queda", sgn)
	g = {}
	_go("queda")


# ------------------------------------------------------------------ barra fixa e paralelas assimétricas

func ang() -> float:
	return fposmod(phi, 360.0)


func _bars(dt: float) -> void:
	match st:
		"ini":
			# pega a barra, kipe e parada de mãos
			phi = 180.0 * smoothstep(0.0, 1.0, tt / 2.4)
			if tt >= 2.4:
				phi = 180.0
				Em = 0.28
				empty = 0
				_next()
				_go("giro")
		"giro":
			_swing(dt)
			if i >= E.size():
				return
			var a := ang()
			var ty := str(e["t"])
			var ac: float = {"larg": 130.0, "pir": 180.0, "troca": 116.0, "said": 110.0}[ty]
			var hw := 30.0 * minf(wk, 1.4)
			if hit_b:
				var da := absf(wrapf(a - ac, -180.0, 180.0))
				if da <= hw:
					trig_q = 1.0 - da / hw
					var deficit := maxf(0.0, float(e["req"]) - Em)
					e["def"] = deficit
					empty = 0
					if trig_q < 0.45:
						_ded("Largou fora do ponto" if ty != "pir" else "Pirueta fora da vertical", 0.1 if trig_q > 0.2 else 0.3)
					if deficit > 0.02:
						_ded("Pouco embalo", 0.1 if deficit < 0.2 else 0.3)
					_ev("solta", ty)
					if ty == "pir":
						e["ok"] = true
						Em = maxf(0.0, Em - 0.1)
						_form(0.0, 1.0)
						_go("pir")
					elif ty == "said":
						_g_start("voo", 0.0, 0.524 * float(e["T"]), float(e["T"]), float(e["wf"]) * (1.0 - 0.5 * minf(deficit / 0.5, 1.0)) * (0.8 + 0.2 * trig_q))
						_go("gesto")
					else:
						fl_t = 0.0
						fl_ok = 0
						cw = 0.17 * margin(3) * float(e["wf"]) * (0.65 + 0.35 * trig_q) * (1.0 - minf(deficit / 0.45, 1.0))
						_go("voo")
				else:
					_ev("cedo")
		"pir":
			_swing(dt)
			if tt >= 0.55:
				_next()
				_go("giro")
		"voo":
			fl_t += dt
			var Tf := float(e["Tf"])
			if hit_b and fl_ok == 0 and fl_t > Tf * 0.45:
				var er := absf(fl_t - Tf)
				if er <= cw:
					fl_ok = 1
					e["er"] = er
				else:
					fl_ok = -1
			if fl_t >= Tf:
				if fl_ok == 1:
					var er := float(e["er"])
					e["ok"] = true
					_ded("Retomada com os braços dobrados", 0.0 if er <= exact_catch(0.5) else (0.1 if er <= cw * 0.8 else 0.3))
					_form(er, 1.0)
					if str(e["t"]) == "troca":
						bar = 1 - bar
						phi = 300.0
					else:
						phi = 260.0
					Em *= 0.8
					_ev("pega", bar)
					_next()
					_go("giro")
				elif fl_t >= Tf + 0.12:
					_bars_fall()
		"gesto":
			if _g_tick(dt):
				grade = int(g["grade"])
				var tau := float(g["tau"])
				sgn = signf(tau) if tau != 0.0 else 1.0
				e["ok"] = grade <= 3
				_ded(GRADE_TXT[grade], DED[grade])
				_form(tau, float(e["wf"]))
				if grade == 4:
					falls += 1
				e["pos_T"] = 3.0 if grade == 4 else 1.3
				_ev("chega", grade)
				_go("pos")
		"queda":
			if tt >= 3.6:
				phi = 0.0
				# volta para a barra de onde sai o próximo elemento
				bar = 1 if kind == "paralelas" and i + 1 < E.size() and str(E[i + 1]["t"]) == "troca" and i + 1 == 1 else 0
				_go("sobe")
		"sobe":
			phi = 180.0 * smoothstep(0.0, 1.0, tt / 1.8)
			if tt >= 1.8:
				phi = 180.0
				Em = 0.28
				empty = -1
				_next()
				_go("giro")
		"pos":
			if tt >= float(e["pos_T"]):
				_next()
		"fim":
			if tt >= 1.0:
				done = true


func _bars_fall() -> void:
	falls += 1
	_ded("Queda", 1.0)
	_ev("queda", 0.0)
	_go("queda")


## Giro gigante: a velocidade em cada ponto vem do embalo (rápido embaixo, lento em cima). O embalo cai um pouco a
## cada volta e o chicote ({a} quando o corpo passa embaixo) repõe: no ponto certo, sobe; fora dele, quase nada.
func _swing(dt: float) -> void:
	var a0 := ang()
	var wt := lerpf(62.0, 250.0, Em)
	om = sqrt(wt * wt + 62000.0 * (1.0 + cos(deg_to_rad(a0))))
	phi += om * dt
	var a := ang()
	if hit_a and not pumped:
		var da := wrapf(a - 352.0, -180.0, 180.0)
		pumped = true
		if absf(da) <= 55.0:
			pump_q = 1.0 - absf(da) / 55.0
			Em = minf(1.0, Em + 0.5 * pump_q)
		else:
			pump_q = 0.0
		_ev("chicote", pump_q)
	# passou embaixo: o embalo cai; sem nenhum, a ginasta se arrasta até a parada e perde pontos
	if a0 > 300.0 and a < 60.0:
		Em -= 0.15
		if Em < 0.0:
			Em = 0.0
			if not stall:
				stall = true
				_ded("Parou sem embalo", 0.3)
				_ev("parou")
		else:
			stall = false
		empty += 1
		if empty > 3 and i < E.size():
			_ded("Giro a mais", 0.1)
		_ev("baixo", Em)
	if a0 < 150.0 and a >= 150.0:
		pumped = false
		pump_q = -1.0


# ------------------------------------------------------------------ fita

func _fita(dt: float) -> void:
	match st:
		"ini":
			if tt >= 1.5:
				_next()
		"prep":
			if tt >= 0.6:
				if str(e["t"]) == "pad":
					cad = 0.0
					iv = 9.0
					hit_t = T
					seq_k = 0
					in_band = 0.0
					band_t = 0.0
					knotted = false
					knot = 0.0
					low_t = 0.0
					over_t = 0.0
					_go("pad")
				else:
					charge = 0.0
					charged = false
					_go("carga")
		"pad":
			var seq: Array = SEQ[str(e["pad"])]
			knot = maxf(0.0, knot - dt)
			for k: String in hits:
				if knot > 0.0:
					continue
				if k == str(seq[seq_k % seq.size()]):
					seq_k += 1
					if seq_k > 1:
						iv = lerpf(iv, T - hit_t, 0.5) if iv < 5.0 else T - hit_t
					hit_t = T
					ph += 1.0 / seq.size()
					_ev("traco")
				else:
					iv *= 1.6
			# ritmo do desenho: traços por segundo, pelos últimos intervalos
			cad = 1.0 / maxf(maxf(iv, T - hit_t), 0.05)
			var rate := cad
			var lo := float(e["lo"])
			var hi := float(e["hi"])
			if tt > 0.8:
				band_t += dt
				if rate >= lo and rate <= hi:
					in_band += dt
				if rate > hi * 1.12 and not knotted:
					over_t += dt
					if over_t > 0.4:
						knotted = true
						knot = 0.9
						iv = 9.0
						_ded("Nó na fita", 0.3)
						_ev("no")
				else:
					over_t = 0.0
				if rate < lo * 0.45:
					low_t += dt
					if low_t > 0.8:
						low_t = -0.7
						_ded("Fita no chão", 0.1)
						_ev("chao")
				else:
					low_t = minf(low_t, 0.0) + dt if low_t < 0.0 else 0.0
			if tt >= float(e["T"]):
				var f := in_band / maxf(band_t, 0.1)
				e["f"] = f
				e["ok"] = f >= 0.4
				_ded("Desenho da fita falhou" if f < 0.4 else "Desenho irregular", 0.0 if f >= 0.85 else (0.1 if f >= 0.65 else (0.3 if f >= 0.4 else 0.5)))
				_form((1.0 - f) * 0.1, 1.0)
				_ev("fecha", f)
				_go("pos")
		"carga":
			if in_a:
				charged = true
				charge = minf(charge + dt / 1.1, 1.25)
			if (charged and not in_a) or charge >= 1.25 or (not charged and tt > 2.6):
				if not charged:
					_ded("Lançamento não executado", 0.5)
					_go("pos")
					return
				var zw := 0.09 * margin(0) * float(e["wf"])
				var er := absf(charge - float(e["tz"]))
				e["cer"] = charge - float(e["tz"])
				cw = 0.13 * margin(3) * float(e["wf"]) * (1.0 - clampf((er - zw) / 0.22, 0.0, 1.0))
				if er > zw:
					_ded("Lançamento fora do eixo", 0.1 if er < zw + 0.1 else 0.3)
				fl_t = 0.0
				fl_ok = 0
				_ev("lanca", charge)
				_go("voa")
		"voa":
			fl_t += dt
			var Tf := float(e["Tf"])
			if hit_a and fl_ok == 0 and fl_t > Tf * 0.5:
				var er := absf(fl_t - Tf)
				if er <= cw:
					fl_ok = 1
					e["er"] = er
				else:
					fl_ok = -1
			if fl_t >= Tf and fl_ok == 1:
				e["ok"] = true
				_ded("Pegada imprecisa", 0.0 if float(e["er"]) <= exact_catch(0.55) else 0.1)
				_form(float(e["er"]), 1.0)
				_ev("pega")
				_go("pos")
			elif fl_t >= Tf + 0.14:
				falls += 1
				_ded("Perda do aparelho", 0.7)
				_ev("perde")
				_go("perde")
		"perde":
			if tt >= 2.8:
				_ev("recupera")
				_go("pos")
		"pos":
			if tt >= 0.45:
				_next()
		"fim":
			if tt >= 1.8:
				done = true


# ------------------------------------------------------------------ nado artístico

func _nado(dt: float) -> void:
	match st:
		"ini":
			# entrada: mergulho da borda e nado até a formação
			if tt >= 3.0:
				_next()
		"prep":
			if tt >= 0.5:
				if str(e["t"]) == "rit":
					_notes_make()
					_go("rit")
				else:
					charge = 0.0
					charged = false
					_go("carga")
		"rit":
			for k: String in (["a"] if hit_a else []) + (["b"] if hit_b else []) + hits:
				_note_press(k)
			var win := 0.17 * margin(3) * sqrt(float(e["wf"]))
			for n: Dictionary in notes:
				if int(n["done"]) == 0 and tt - float(n["t"]) > win:
					n["done"] = -1
					_note_res(n, 0.0, "perdeu")
			sync_sum += sync * dt
			sync_n += dt
			if tt >= float(e["L"]):
				var q := 0.0
				for n: Dictionary in notes:
					q += float(n["q"])
				q /= maxf(1.0, notes.size())
				e["q"] = q
				e["ok"] = q >= 0.45
				_ded("Figura desfeita" if q < 0.45 else "Figura imprecisa", 0.0 if q >= 0.85 else (0.1 if q >= 0.65 else (0.3 if q >= 0.45 else 0.5)))
				_form((1.0 - q) * 0.08, 1.0)
				notes = []
				_ev("fecha", q)
				_go("pos")
		"carga":
			if in_a:
				charged = true
				charge = minf(charge + dt / 1.4, 1.25)
			if (charged and not in_a) or charge >= 1.25 or (not charged and tt > 3.0):
				var zw := 0.085 * margin(0) * float(e["wf"])
				var er := absf(charge - float(e["tz"]))
				if not charged or er > zw + 0.24:
					_ded("Acrobacia desmontou", 0.5)
					sync = maxf(0.0, sync - 0.3)
					_ev("desmonta")
					_go("pos")
					return
				e["hk"] = 1.0 - 0.5 * clampf((er - zw) / 0.24, 0.0, 1.0)
				if er > zw:
					_ded("Acrobacia baixa", 0.1 if er < zw + 0.1 else 0.3)
				fl_t = 0.0
				fl_ok = 0
				cw = 0.12 * margin(3) * float(e["wf"])
				_ev("lanca", charge)
				_go("voa")
		"voa":
			fl_t += dt
			var Tf := float(e["Tf"])
			var ap := Tf * 0.5
			if hit_a and fl_ok == 0 and fl_t > 0.12:
				var er := absf(fl_t - ap)
				fl_ok = 1
				e["er"] = er
				_ded("Volante abriu fora do ponto", 0.0 if er <= exact_catch(0.6) else (0.1 if er <= cw * 1.3 else 0.3))
				sync = clampf(sync + (0.1 if er <= exact_catch(0.6) else -0.1), 0.0, 1.0)
				_ev("abre", er <= exact_catch(0.6))
			if fl_t >= Tf:
				if fl_ok == 0:
					_ded("Entrada espalhada", 0.5)
					sync = maxf(0.0, sync - 0.25)
				e["ok"] = fl_ok != 0
				_form(float(e.get("er", 0.1)), 1.0)
				_ev("entra", fl_ok)
				_go("pos")
		"pos":
			if tt >= 0.7:
				_next()
		"fim":
			if tt >= 2.0:
				# sincronia medida ao longo das figuras
				var sy := sync_sum / maxf(sync_n, 0.1)
				_ded("Sincronia", snappedf(clampf((1.0 - sy) * 1.9 - 0.12, 0.0, 1.6), 0.05))
				done = true


func _notes_make() -> void:
	notes = []
	var n := int(e["nn"])
	var L := float(e["L"])
	var keys := ["left", "right", "up", "down", "a", "b"]
	var lastk := ""
	for j in n:
		var k: String = keys[rng.randi() % (4 if j % 3 != 2 else 6)]
		if j % 3 == 2:
			k = "a" if rng.randf() < 0.6 else "b"
		while k == lastk and j % 3 != 2:
			k = keys[rng.randi() % 4]
		lastk = k
		notes.append({"t": 1.0 + (L - 1.7) * j / maxf(1.0, n - 1.0), "k": k, "done": 0, "q": 0.0})


func _note_press(k: String) -> void:
	var win := 0.17 * margin(3) * sqrt(float(e["wf"]))
	for n: Dictionary in notes:
		if int(n["done"]) != 0:
			continue
		var er := float(n["t"]) - tt
		if absf(er) <= win:
			if str(n["k"]) != k:
				n["done"] = -1
				_note_res(n, 0.0, "ruim")
			else:
				n["done"] = 1
				last_err = -er
				var pf := 0.055 * margin(0)
				_note_res(n, 0.35 + 0.65 * clampf(1.0 - maxf(0.0, absf(er) - pf) / (win - pf), 0.0, 1.0), "perfeito" if absf(er) <= pf else "bom")
		elif er < 0.3 + win and str(n["k"]) == k:
			n["done"] = -1
			last_err = -er
			_note_res(n, 0.0, "ruim")
		return


func _note_res(n: Dictionary, q: float, gr: String) -> void:
	n["q"] = q
	last = gr
	last_t = 0.0
	streak = streak + 1 if q > 0.0 else 0
	if gr == "perfeito":
		sync = minf(1.0, sync + 0.07)
	elif q > 0.0:
		sync = clampf(sync + 0.05 * (q - 0.6), 0.0, 1.0)
	else:
		sync = maxf(0.0, sync - 0.22)
	_ev("nota", q)


## Atraso (s) da nadadora j em relação à música: é o que os juízes de sincronia veem.
func lag(j: int) -> float:
	return float(bias[j % bias.size()]) * (1.0 - sync) * 0.42 if j > 0 else 0.0


# ------------------------------------------------------------------ robô e rivais

func _err() -> float:
	var sg := lerpf(0.125, 0.03, skill)
	var wf := float(e.get("wf", 1.0))
	if rng.randf() < (0.03 + (1.0 - skill) * 0.3) / (wf * wf):
		sg *= 3.2
	return rng.randfn(0.0, sg)


func _ai_g() -> bool:
	if g.is_empty() or int(g["ph"]) == 2:
		return false
	if int(aip.get("gid", -1)) != int(g["id"]):
		aip["gid"] = g["id"]
		aip["e1"] = _err() * 0.9
		aip["e2"] = _err()
	if int(g["ph"]) == 0:
		return float(g["t"]) >= float(g["app"]) + float(aip["e1"])
	return float(g["h"]) < float(g["H"]) + float(aip["e2"])


## Botões que um atleta de habilidade `skill` apertaria agora: [a, b, direção].
func ai() -> Array:
	var a := false
	var b := false
	var d := Vector2.ZERO
	match kind:
		"solo":
			a = _ai_g() if st == "gesto" else false
		"trave":
			if int(aip.get("bt", -1)) != int(T / 0.14):
				aip["bt"] = int(T / 0.14)
				aip["bn"] = rng.randfn(0.0, (1.0 - skill) * 0.75)
			d.x = -clampf(lean * 3.2 + leanv * 1.5 + float(aip.get("bn", 0.0)), -1.0, 1.0)
			if st == "espera":
				if not aip.has("w") or int(aip.get("wi", -1)) != i:
					aip["wi"] = i
					aip["w"] = 0.45 + rng.randf() * 0.7
				a = wait > float(aip["w"]) + (1.4 if str(e["t"]) == "said" else 0.0) and absf(lean) < 0.22 + wait * 0.06 and absf(leanv) < 0.5 + wait * 0.1
			elif st == "gesto":
				a = _ai_g()
		"barra", "paralelas":
			if st == "giro":
				var av := ang()
				var rev := int(floor((phi + 90.0) / 360.0))
				if int(aip.get("rev", -99)) != rev:
					aip["rev"] = rev
					aip["pa"] = 352.0 + rng.randfn(0.0, lerpf(40.0, 7.0, skill))
					aip["ta"] = rng.randfn(0.0, lerpf(17.0, 4.0, skill))
					aip["pd"] = false
					aip["td"] = false
				if not bool(aip["pd"]) and (av > 280.0 or av < 80.0) and wrapf(av - float(aip["pa"]), -180.0, 180.0) >= 0.0:
					a = true
					aip["pd"] = true
				if i < E.size() and not bool(aip["td"]):
					var ac: float = {"larg": 130.0, "pir": 180.0, "troca": 116.0, "said": 110.0}[str(e["t"])]
					var dd := wrapf(av - ac - float(aip["ta"]), -180.0, 180.0)
					if dd >= 0.0 and dd < 40.0 and (Em >= float(e["req"]) - 0.04 or empty >= 3):
						b = true
						aip["td"] = true
			elif st == "voo":
				if int(aip.get("fi", -1)) != i:
					aip["fi"] = i
					aip["fe"] = _err()
				b = fl_t >= float(e["Tf"]) + float(aip["fe"]) and fl_ok == 0 and not in_b
			elif st == "gesto":
				a = _ai_g()
		"fita":
			if st == "pad":
				aip["nt"] = float(aip.get("nt", 0.0)) - 1.0 / 60.0
				aip["hd"] = float(aip.get("hd", 0.0)) - 1.0 / 60.0
				if float(aip["nt"]) <= 0.0 and knot <= 0.0:
					var seq: Array = SEQ[str(e["pad"])]
					var k: String = seq[seq_k % seq.size()]
					if rng.randf() < (1.0 - skill) * 0.1:
						k = seq[(seq_k + 1) % seq.size()]
					aip["dk"] = k
					aip["hd"] = 0.05
					var rate := lerpf(float(e["lo"]), float(e["hi"]), 0.5) * (1.0 + rng.randfn(0.0, (1.0 - skill) * 0.3))
					aip["nt"] = 1.0 / maxf(rate, 0.5) * (1.0 + rng.randfn(0.0, 0.08))
					if rng.randf() < (1.0 - skill) * 0.05 / float(e["wf"]):
						aip["nt"] = float(aip["nt"]) + 0.9
				if float(aip["hd"]) > 0.0:
					d = {"left": Vector2(-1, 0), "right": Vector2(1, 0), "up": Vector2(0, 1), "down": Vector2(0, -1)}[str(aip["dk"])]
			elif st == "carga":
				if int(aip.get("ci", -1)) != i:
					aip["ci"] = i
					aip["ce"] = _err() * 1.3
					aip["fe"] = _err()
				a = tt > 0.3 and charge < float(e["tz"]) + float(aip["ce"])
			elif st == "voa":
				a = fl_t >= float(e["Tf"]) + float(aip.get("fe", 0.0)) and fl_ok == 0 and not in_a
		"nado":
			if st == "rit":
				aip["hd"] = float(aip.get("hd", 0.0)) - 1.0 / 60.0
				for n: Dictionary in notes:
					if int(n["done"]) != 0:
						continue
					if not n.has("ai"):
						n["ai"] = _err() * 0.8
						if rng.randf() < (1.0 - skill) * 0.07:
							n["ai"] = 9.0
					if tt >= float(n["t"]) + float(n["ai"]) and float(aip["hd"]) < -0.03:
						aip["dk"] = n["k"]
						aip["hd"] = 0.05
					break
				if float(aip["hd"]) > 0.0:
					var k := str(aip["dk"])
					if k == "a":
						a = true
					elif k == "b":
						b = true
					else:
						d = {"left": Vector2(-1, 0), "right": Vector2(1, 0), "up": Vector2(0, 1), "down": Vector2(0, -1)}[k]
			elif st == "carga":
				if int(aip.get("ci", -1)) != i:
					aip["ci"] = i
					aip["ce"] = _err() * 1.2
					aip["fe"] = _err()
				a = tt > 0.3 and charge < float(e["tz"]) + float(aip["ce"])
			elif st == "voa":
				a = fl_t >= float(e["Tf"]) * 0.5 + float(aip.get("fe", 0.0)) and fl_ok == 0 and not in_a
	return [a, b, d]


## Joga a série inteira sem cena (rivais): devolve [D, E real].
func run_ai() -> void:
	var n := 0
	while not done and n < 60 * 150:
		var k := ai()
		set_in(k[0], k[1], k[2])
		step(1.0 / 60.0)
		n += 1
	done = true
