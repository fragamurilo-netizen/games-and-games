class_name GymPerf
extends RefCounted
## Lógica de uma apresentação de ginástica artística, rítmica ou nado artístico, sem nada de cena: recebe os
## botões (set_in), anda no tempo (step) e guarda o que aconteceu (descontos, quedas, eventos para som e imagem).
## O jogador, o robô de teste e os rivais passam pela mesma lógica; os rivais e o robô apertam os botões por ai().
##
## Série: um elemento por grupo (slots), cada um com valor de dificuldade e folga (janela de tempo).
## Nota D = base + valores dos elementos que valeram + 0,5 por grupo cumprido + ligações + 0,1 da saída cravada (homens).
## Nota E = 10 - descontos, vista por sete juízes (vale a média dos três do meio, como no código 2025-2028).
##
## Corpo no ar (classe Mortal): a impulsão dá altura e momento angular; {a} fecha o corpo (gira mais depressa), soltar abre,
## {left}{right} fecha os braços e faz a pirueta. Chegada (pouso): um pêndulo de cabeça para baixo que as setas equilibram;
## se passar do limite, o corpo dá o passo, e cada passo desconta.
## Aparelhos com sistema próprio ficam em scripts/sports/gym_*.gd e herdam desta classe (ver make).

## O que a série encurtada não mostra: os elementos que faltam para os oito que contam, pelo valor médio de uma final.
const BASE := {"solo": 1.0, "trave": 1.2, "barra": 0.7, "paralelas": 0.5, "fita": 7.4, "nado": 2.6, "argolas": 1.45, "cavalo": 1.6, "simetricas": 1.35, "arco": 7.5, "bola": 7.5, "macas": 7.5}
## Grupos da lista que cumprem exigência (o código só tem quatro grupos por aparelho; largada repetida não conta de novo).
const GRUPOS := {"solo": [0, 1, 2, 4], "trave": [0, 1, 2, 4], "barra": [0, 1, 3, 5], "paralelas": [0, 2, 3, 5], "argolas": [0, 1, 2, 4], "cavalo": [0, 1, 3, 4], "simetricas": [0, 1, 2, 4]}
## Aparelhos em que o elemento difícil só compensa para quem é muito bom: a escolha da série desconta isto da habilidade.
const PEDE := {"barra": 0.11, "paralelas": 0.08, "simetricas": 0.05, "trave": 0.03, "solo": 0.02}
const EG := 0.5                    # exigência de grupo cumprida
## Grupos que entram na série curta do individual geral.
const SHORT := {"solo": [0, 2, 4], "trave": [0, 2, 4], "barra": [0, 1, 5], "paralelas": [0, 1, 5], "argolas": [0, 1, 4], "cavalo": [1, 2, 4], "simetricas": [0, 2, 4], "arco": [0, 1, 3], "bola": [0, 1, 3], "macas": [0, 1, 3], "fita": [0, 1, 3]}
const PROPRIOS := {"argolas": "gym_rings", "cavalo": "gym_pommel", "simetricas": "gym_pbars", "arco": "gym_rit", "bola": "gym_rit", "macas": "gym_rit"}
const RITMICA := ["fita", "arco", "bola", "macas"]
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
	if PROPRIOS.has(k):
		return (load("res://scripts/sports/%s.gd" % PROPRIOS[k]) as Script).call("lista", k)
	return SOLO_M if masc and k == "solo" else SLOTS[k]


## Apresentação do aparelho k. curta = série encurtada do individual geral.
static func make(k: String, picks: Array, sd: int, window := 1.0, sk := 0.7, curta := false) -> GymPerf:
	if PROPRIOS.has(k):
		return (load("res://scripts/sports/%s.gd" % PROPRIOS[k]) as Script).new(k, picks, sd, window, sk, curta)
	return GymPerf.new(k, picks, sd, window, sk, curta)


## Corpo no ar: o momento angular nasce na impulsão e não muda; o que muda é a inércia, com o corpo aberto ou fechado.
class Mortal:
	var T := 1.0                   # duração
	var t := 0.0
	var need := 720.0              # giro até chegar em pé
	var ang := 0.0
	var w0 := 300.0                # giro com o corpo aberto (graus por segundo)
	var K := 3.0                   # quantas vezes mais rápido fechado
	var fecho := 0.0               # 0 aberto, 1 fechado
	var twn := 0.0                 # pirueta pedida (graus)
	var tw := 0.0
	var twr := 0.0
	var twk := 0.0                 # braços fechados para a pirueta
	var sh := "gru"
	var abriu := false

	const KS := {"gru": 3.1, "car": 2.5, "est": 1.8, "afa": 2.3, "duplo": 3.1, "flic": 1.6}

	## alt e mom: altura e momento angular da impulsão, 1 = como manda o figurino.
	func _init(e: Dictionary, alt := 1.0, mom := 1.0) -> void:
		sh = str(e.get("sh", "gru"))
		K = KS[sh]
		need = float(e["need"])
		twn = float(e.get("tw", 0.0))
		var tn := float(e["T"])
		var ft := 0.36 if twn > 0.0 else 0.0
		var fc := 0.36 if twn > 0.0 else 0.52
		w0 = need / (tn * (1.0 + 0.2 * ft + (K - 1.0) * fc)) * mom
		twr = twn / maxf(ft * tn, 0.01)
		T = tn * alt

	func step(dt: float, fecha: bool, gira: bool) -> bool:
		t += dt
		var gk := gira and twn > 0.0 and fecho < 0.4
		twk = move_toward(twk, 1.0 if gk else 0.0, dt * 9.0)
		tw += twr * twk * dt
		var f0 := fecho
		fecho = move_toward(fecho, 1.0 if fecha and not gk else 0.0, dt * 7.0)
		if f0 > 0.6 and fecho < f0:
			abriu = true
		ang += w0 * (1.0 + (K - 1.0) * fecho + 0.2 * twk) * dt
		return t >= T

	## Erro previsto na chegada se abrir agora (graus; negativo = falta girar).
	func proj() -> float:
		var left := maxf(0.0, T - t)
		var d := minf(left, fecho / 7.0)
		var td := minf(left, twk / 9.0)
		return ang + w0 * (left + (K - 1.0) * d * (fecho - 3.5 * d) + 0.2 * td * (twk - 4.5 * td)) - need

	## O mesmo para a pirueta.
	func proj_tw() -> float:
		var td := minf(maxf(0.0, T - t), twk / 9.0)
		return tw + twr * td * (twk - 4.5 * td) - twn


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
			["Contramovimento afastado", 0.3, 1.15, {"Tf": 0.62, "req": 0.3, "p": "afa"}],
			["Contramovimento esticado", 0.4, 1.0, {"Tf": 0.66, "req": 0.45, "p": "est"}],
			["Duplo mortal sobre a barra", 0.5, 0.78, {"Tf": 0.76, "req": 0.65, "p": "duplo"}]]],
		["Pirueta", "pir", [
			["Gigante com meia pirueta", 0.2, 1.2, {"tw": 180.0, "req": 0.15}],
			["Gigante com pirueta", 0.3, 1.0, {"tw": 360.0, "req": 0.25}],
			["Gigante com pirueta e meia", 0.4, 0.8, {"tw": 540.0, "req": 0.35}]]],
		["2ª largada", "larg", [
			["Contramovimento carpado", 0.3, 1.1, {"Tf": 0.62, "req": 0.3, "p": "car"}],
			["Mortal à frente com retomada", 0.4, 0.92, {"Tf": 0.68, "req": 0.5, "p": "duplo", "um": 1}],
			["Duplo mortal com pirueta sobre a barra", 0.7, 0.7, {"Tf": 0.8, "req": 0.7, "p": "duplo", "tw": 360.0}]]],
		["Pegada cubital", "pir", [
			["Gigante cubital", 0.2, 1.2, {"tw": 180.0, "req": 0.15}],
			["Gigante cubital com pirueta", 0.3, 1.0, {"tw": 360.0, "req": 0.25}],
			["Gigante cubital com dupla pirueta", 0.4, 0.78, {"tw": 720.0, "req": 0.38}]]],
		["3ª largada", "larg", [
			["Contramovimento afastado com meia-volta", 0.4, 1.1, {"Tf": 0.62, "req": 0.3, "p": "afa", "tw": 180.0}],
			["Contramovimento esticado com pirueta", 0.5, 0.95, {"Tf": 0.68, "req": 0.45, "p": "est", "tw": 360.0}],
			["Duplo mortal carpado sobre a barra", 0.6, 0.75, {"Tf": 0.78, "req": 0.66, "p": "duplo"}]]],
		["Saída", "said", [
			["Duplo esticado", 0.3, 1.15, {"need": 720.0, "T": 1.05, "sh": "est", "req": 0.3}],
			["Duplo esticado com pirueta", 0.5, 0.95, {"need": 720.0, "T": 1.1, "sh": "est", "tw": 360.0, "req": 0.45}],
			["Triplo grupado", 0.7, 0.72, {"need": 1080.0, "T": 1.22, "sh": "gru", "req": 0.7}]]],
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
var voo: Mortal = null                # corpo no ar
var vq := 1.0                      # qualidade da impulsão
var po: Dictionary = {}            # chegada em curso: x (inclinação, 1 = cai), v, t, passos
var dm: Dictionary = {}            # domínio por atributo da modalidade (0 a 1,1); sem ele vale skill para tudo
var curta := false
var bonus := 0.0                   # ligações e saída cravada
var liga_t := 9.0                  # tempo desde o último elemento que pode ligar
var liga_v := 0.0
var pot := 0.55                    # potência da corrida (solo)
var cp := 0.0                      # corpo no aparelho: 0 estendido, 1 fechado
var art := 0.0                     # descontos de arte (rítmica)
var cansa := 0.0                   # cansaço da série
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


func _init(k: String, picks: Array, sd: int, window := 1.0, sk := 0.7, p_curta := false) -> void:
	kind = k
	rng.seed = sd
	wk = window
	skill = sk
	curta = p_curta
	var sl: Array = slots(k)
	for n in sl.size():
		if curta and not (SHORT[k] as Array).has(n):
			continue
		var lv := clampi(int(picks[n]), 0, 2)
		var o: Array = sl[n][2][lv]
		var d: Dictionary = (o[3] as Dictionary).duplicate()
		d["n"] = o[0]
		d["v"] = o[1]
		d["wf"] = o[2]
		d["t"] = d.get("ty", sl[n][1])
		d["g"] = sl[n][0]
		d["ok"] = false
		d["lvl"] = lv
		d["sl"] = n
		E.append(d)
	for j in 8:
		bias.append(rng.randf_range(-1.0, 1.0))
	if kind == "trave":
		pos = Vector2(0, beam_z)
	_comeca()


## Preparo próprio de cada aparelho.
func _comeca() -> void:
	pass


## Domínio de um atributo, já na escala de execução (0,4 fraco, 0,7 bom, 0,95 fora de série).
func hab(k: String) -> float:
	return clampf(float(dm.get(k, skill)), 0.05, 1.05)


## Nota de saída antes dos elementos: o que a série curta não mostra entra pelo valor médio.
static func base_of(k: String, p_curta := false) -> float:
	var v := float(BASE[k])
	if p_curta:
		var sl: Array = slots(k)
		for n in sl.size():
			if not (SHORT[k] as Array).has(n):
				v += float(sl[n][2][1][1]) + eg_of(k, n, float(sl[n][2][1][1]))
	return v


## Exigência de grupo: nos homens o primeiro grupo vale 0,5, os do meio 0,5 com elemento D ou mais (0,3 abaixo disso) e a
## saída vale o próprio valor; nas mulheres, 0,5 cada (código 2025-2028).
static func eg_of(k: String, n := 0, v := 0.4) -> float:
	if k == "nado" or RITMICA.has(k):
		return 0.0
	if GRUPOS.has(k) and not (GRUPOS[k] as Array).has(n):
		return 0.0
	if not masc or n == 0:
		return EG
	if k != "solo" and n == slots(k).size() - 1:
		return v
	return EG if v >= 0.4 else 0.3


## Valor de partida de uma série (todos os elementos valendo).
static func d_of(k: String, picks: Array, p_curta := false) -> float:
	var v := base_of(k, p_curta)
	var sl: Array = slots(k)
	for n in sl.size():
		if not p_curta or (SHORT[k] as Array).has(n):
			var x := float(sl[n][2][clampi(int(picks[n]), 0, 2)][1])
			v += x + eg_of(k, n, x)
	return v


## Série que um atleta com esta habilidade escolheria. risco: 0 segura, 0,5 normal, 1 ousada.
static func ai_picks(k: String, sk: float, r: RandomNumberGenerator, risco := 0.5) -> Array:
	var out: Array = []
	sk -= float(PEDE.get(k, 0.0))
	for n in slots(k).size():
		out.append(clampi(int(round((sk - 0.5) / 0.4 * 2.0 + (risco - 0.5) * 1.6 + r.randfn(0.0, 0.55))), 0, 2))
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
	var v := base_of(kind, curta) + bonus
	for x: Dictionary in E:
		if x["ok"]:
			v += float(x["v"]) + eg_of(kind, int(x["sl"]), float(x["v"]))
	return v


func d_plan() -> float:
	var v := base_of(kind, curta)
	for x: Dictionary in E:
		v += float(x["v"]) + eg_of(kind, int(x["sl"]), float(x["v"]))
	return v


func ded_sum() -> float:
	var v := 0.0
	for d: Array in ded:
		v += float(d[1])
	return v


## Forma de cada elemento: o que os juízes tiram mesmo sem erro grande (pés, joelhos, amplitude). q = qualidade do gesto.
## A série mostrada é mais curta que a real, e cada elemento responde pelos que faltam: por isso o tamanho da série entra.
func forma(q: float) -> void:
	var k := 5.0 / maxf(1.0, E.size())
	_ded("Forma e amplitude", snappedf((0.13 + 0.20 * (1.0 - clampf(q, 0.0, 1.0)) + 0.32 * (1.0 - minf(1.0, hab("execucao")))) * k, 0.01))


func e_score() -> float:
	return clampf(10.0 - ded_sum(), 0.0, 10.0)


## Nota de arte da rítmica: unidade da série, ritmo e expressão.
func a_score() -> float:
	return clampf(9.6 - art - 1.5 * (1.0 - hab("artistica")), 0.0, 10.0)


## Juízes de execução. rigor = quanto cada um puxa para cima ou para baixo durante a competição inteira (a mesma mão
## pesada para todos). Sete na artística, quatro na rítmica, cinco no nado.
static func juizes(k: String) -> int:
	return 4 if RITMICA.has(k) else (5 if k == "nado" else 7)


func panel(rigor: Array = [], x := -1.0) -> Array:
	var out: Array = []
	if x < 0.0:
		x = e_score()
	for j in juizes(kind):
		var r := float(rigor[j]) if j < rigor.size() else 0.0
		out.append(clampf(snappedf(x + r + rng.randfn(0.0, 0.07) - 0.03, 0.1 if not RITMICA.has(kind) else 0.05), 0.0, 10.0))
	return out


## Notas que caem: [quantas embaixo, quantas em cima]. Ficam sempre as do meio.
static func corte(n: int) -> int:
	return 2 if n >= 7 else 1


static func panel_avg(p: Array) -> float:
	var q := p.duplicate()
	q.sort()
	var c := corte(q.size())
	var v := 0.0
	for j in range(c, q.size() - c):
		v += float(q[j])
	return v / maxi(1, q.size() - 2 * c)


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
	liga_t += dt
	_run(dt)


func _run(dt: float) -> void:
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
		end = (bool(g["any"]) and h > 0.0 and not in_a) or h > H + 0.4 or (h <= 0.0 and t > 1.2) or g.has("corta")
	elif str(g["mode"]) == "salto":
		# pernas abrem enquanto se segura e precisam fechar antes de tocar o chão
		var ab := move_toward(float(g.get("ab", 0.0)), 205.0 if in_a else 0.0, dt * (480.0 if in_a else 640.0))
		g["ab"] = ab
		g["abm"] = maxf(float(g.get("abm", 0.0)), ab)
		var falta := maxf(0.0, 174.0 - 10.0 * hab("flexibilidade") - float(g["abm"])) / 480.0
		var sobra := maxf(0.0, ab - 35.0) / 640.0
		g["tau"] = sobra if sobra > falta else -falta
	if not end:
		return false
	g["ph"] = 2
	var tau := float(g["tau"])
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
	forma(1.0 - clampf(absf(tau) / (TH[0] * margin(0) * wf), 0.0, 1.0))


# ------------------------------------------------------------------ voo, chegada e ligação

func _voa_ja(alt := 1.0, mom := 1.0) -> void:
	voo = Mortal.new(e, alt, mom)
	gid += 1
	_ev("decola", alt)


func _girando() -> bool:
	return absf(in_dir.x) > 0.4


## Folga da chegada em graus: quanto o corpo pode estar torto ao tocar o chão.
func tol() -> float:
	return 62.0 * wk * float(e.get("wf", 1.0)) * (1.0 + 0.12 * amplitude)


## Pirueta que faltou ou sobrou: até 45 graus é desconto; além de 90 o elemento perde valor.
func _conta_tw() -> void:
	if voo.twn <= 0.0:
		return
	var d := absf(voo.tw - voo.twn)
	if d > 90.0:
		_ded("Pirueta incompleta" if voo.tw < voo.twn else "Pirueta passou", 0.5)
		e["v"] = maxf(0.1, float(e["v"]) - 0.2)
	elif d > 45.0:
		_ded("Pirueta incompleta" if voo.tw < voo.twn else "Pirueta passou", 0.3)
	elif d > 15.0:
		_ded("Pirueta imprecisa", 0.1)


## Tocou o chão: er graus além (ou aquém) do pé. O corpo vira um pêndulo invertido; passo é o corpo se salvando.
func _toca(er: float) -> void:
	var u := er / tol()
	po = {"x": clampf(u, -1.6, 1.6) * 0.6, "v": clampf(u, -1.6, 1.6) * 1.0 + rng.randfn(0.0, 0.34), "t": 0.0, "passos": 0, "g": 0, "er": er, "fim": false}
	sgn = signf(er) if er != 0.0 else 1.0
	grade = 0
	_ev("toca", u)
	if absf(u) >= 1.45:
		_cai_chegada()
	elif absf(u) >= 1.08:
		grade = 3
		po["g"] = 3
		po["x"] = 0.0
		po["v"] = 0.0
		_ded("Mãos no chão", 0.5)
		_ev("passo", 3)


func _cai_chegada() -> void:
	grade = 4
	po["g"] = 4
	po["fim"] = true
	po["t"] = 0.0
	falls += 1
	_ded("Queda", 1.0)
	_ev("chega", 4)


## Um quadro da chegada. Devolve true quando o corpo parou (ou caiu e já levantou).
func _pousa(dt: float) -> bool:
	po["t"] = float(po["t"]) + dt
	if int(po["g"]) == 4:
		return float(po["t"]) >= 3.0
	if bool(po["fim"]):
		return float(po["t"]) >= 1.0
	var x := float(po["x"])
	var v := float(po["v"])
	v += (x * 8.0 + in_dir.x * 8.5) * dt
	v *= 1.0 - 1.6 * dt
	x += v * dt
	if absf(x) > 0.60 and int(po["g"]) < 3:
		# passo de recuperação: o pé vai para baixo do corpo
		var big := absf(v) > 1.75 or absf(float(po["er"])) > tol() * 0.62
		po["passos"] = int(po["passos"]) + 1
		if int(po["passos"]) > 3:
			_cai_chegada()
			return false
		sgn = signf(x)
		grade = maxi(grade, 2 if big else 1)
		po["g"] = grade
		_ded("Passo grande" if big else "Passo pequeno", 0.3 if big else 0.1)
		x *= 0.38
		v *= 0.35
		_ev("passo", 2 if big else 1)
	po["x"] = x
	po["v"] = v
	var tm := float(po["t"])
	if (tm > 0.75 and absf(x) < 0.3 and absf(v) < 0.9) or tm > 1.7:
		po["fim"] = true
		po["t"] = 0.0
		_ev("chega", grade)
	return false


## Cravou a saída: um décimo de bônus nas provas masculinas (menos no cavalo), a partir do valor C.
func _crava_saida() -> void:
	if grade == 0 and masc and kind != "cavalo" and float(e.get("v", 0.0)) >= 0.3:
		bonus += 0.1
		_ev("bonus", 0.1)


## Elemento difícil colado no anterior: vale 0,1 (dois C ou mais) ou 0,2 (os dois D ou mais).
func _tenta_ligar(v: float, prazo: float) -> void:
	if liga_t <= prazo and liga_v >= 0.3 and v >= 0.3:
		var b := 0.2 if liga_v >= 0.4 and v >= 0.4 else 0.1
		bonus += b
		_ev("liga", b)
	liga_t = 9.0


func _fez(v: float) -> void:
	liga_t = 0.0
	liga_v = v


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
					pot = 0.45
					_g_start("impulso", 2.0, 0.1, 9.0, float(e["wf"]))
				elif ty == "giro":
					lean = 0.0
					leanv = rng.randfn(0.0, 0.25)
					_g_start("giro", 0.6, float(e["need"]) / 864.0, 9.0, float(e["wf"]))
				else:
					_g_start("salto", 0.9, 0.385, 0.74, float(e["wf"]))
				_go("gesto")
		"gesto":
			var fin := _g_tick(dt)
			var ty := str(e["t"])
			if ty == "acro":
				# corrida: {up} acelera, {down} segura; no anel, a batida transforma velocidade em altura e giro
				pot = clampf(pot + (0.62 * in_dir.y - 0.05) * dt, 0.0, 1.0)
				if int(g["ph"]) > 0:
					var ei := absf(float(g["e1"]))
					vq = clampf(1.0 - ei / (0.24 * wk), 0.0, 1.0)
					_voa_ja((0.86 + 0.2 * pot) * (0.93 + 0.07 * vq), (0.9 + 0.143 * pot) * (0.94 + 0.06 * vq))
					_go("voo")
					return
			elif ty == "giro":
				_balance(dt, 1.5)
				if absf(lean) >= 1.0:
					lean = signf(lean) * 0.9
					leanv = 0.0
					g["corta"] = true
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
		"voo":
			var chegou := voo.step(dt, in_a, _girando())
			pos = from + dirv * (11.6 + 2.8 * (0.72 + 0.4 * pot) * minf(voo.t, voo.T))
			if chegou:
				_imp_ded()
				_conta_tw()
				_toca(voo.ang - voo.need)
				_go("pousa")
		"pousa":
			var np := int(po["passos"])
			var fimp := _pousa(dt)
			if int(po["passos"]) > np:
				# o passo segue o embalo: é assim que se pisa fora da área
				pos += dirv * (0.75 if grade >= 2 else 0.3) * sgn
			if bool(po["fim"]) and not e.has("conta"):
				e["conta"] = 1
				e["ok"] = grade < 4
				forma(vq)
				_linha()
			if fimp:
				if i + 1 >= E.size():
					_crava_saida()
				_next()
				if i < E.size():
					_solo_prep()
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
	_linha()
	_ev("chega", grade)
	_go("pos")


## Pisou fora da área de 12 m: um décimo com um pé, três com os dois.
func _linha() -> void:
	out_m = maxf(absf(pos.x), absf(pos.y)) - 6.0
	if out_m > 0.0:
		var v := 0.1 if out_m < 0.35 else 0.3
		pen += v
		_ev("fora", v)


# ------------------------------------------------------------------ trave

func _balance(dt: float, k: float) -> void:
	k *= 1.25 - 0.4 * hab("equilibrio")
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
			elif (hit_a and tt > (1.7 if str(e["t"]) == "said" else 0.05)) or wait > 8.0:
				e["l0"] = lean
				if str(e["t"]) in ["acro", "salto", "giro"]:
					_tenta_ligar(float(e["v"]), 1.25)
				match str(e["t"]):
					"pose":
						_go("pose")
					"giro":
						_g_start("giro", 0.0, float(e["need"]) / 720.0, 9.0, float(e["wf"]))
						_go("gesto")
					"salto":
						_g_start("salto", 0.0, 0.385, 0.7, float(e["wf"]))
						_go("gesto")
					_:
						# impulso parado na trave: o corpo torto tira altura
						vq = clampf(1.0 - absf(lean) * 1.1, 0.0, 1.0)
						_voa_ja(0.92 + 0.08 * vq, 0.95 + 0.05 * vq)
						_go("voo")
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
				_form(tau, float(e["wf"]))
				if ty == "giro" and float(g["h"]) <= 0.0:
					grade = 4
				_na_trave(absf(tau) / (float(TH[2]) * wk * float(e["wf"])))
		"voo":
			if voo.step(dt, in_a, _girando()):
				_conta_tw()
				var er := voo.ang - voo.need
				if str(e["t"]) == "said":
					_toca(er)
					_go("pousa")
					return
				var u := absf(er) / (tol() * 0.62)
				grade = 0 if u < 0.32 else (1 if u < 0.7 else (2 if u < 1.15 else (3 if u < 1.55 else 4)))
				sgn = signf(er) if er != 0.0 else 1.0
				forma(vq)
				_na_trave(u)
		"pousa":
			var fimp := _pousa(dt)
			if bool(po["fim"]) and not e.has("conta"):
				e["conta"] = 1
				e["ok"] = grade < 4
				forma(vq)
			if fimp:
				_next()
		"firma":
			_balance(dt, 1.0)
			if absf(lean) >= 1.0:
				_trave_fall()
			elif tt >= 0.8 or (tt >= 0.22 and hit_a and absf(lean) < 0.45 and i + 1 < E.size() and str(E[i + 1]["t"]) in ["acro", "salto", "giro"]):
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


## Voltou para a trave: quanto pior o tempo e quanto mais torta saiu, mais o corpo balança.
func _na_trave(u: float) -> void:
	var l0 := float(e["l0"])
	var side := signf(l0) if absf(l0) > 0.08 else (1.0 if rng.randf() < 0.5 else -1.0)
	leanv = side * ((0.25 + 1.9 * minf(u, 1.5)) * (1.25 - 0.4 * float(e["wf"])) * (1.18 - 0.25 * hab("equilibrio")) + absf(l0) * 1.6)
	lean = l0 * 0.6
	if grade >= 4:
		lean = side * 1.02
		_trave_fall()
		return
	e["ok"] = grade <= 2
	_ded(["", "Chegada com ajuste", "Chegada torta", "Chegada sem controle"][mini(grade, 3)], [0.0, 0.1, 0.3, 0.5][mini(grade, 3)])
	_ev("chega", grade)
	_fez(float(e["v"]) if grade <= 1 else 0.0)
	_go("firma")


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
					if cp > 0.55:
						_ded("Largou com o corpo dobrado", 0.1)
					_ev("solta", ty)
					# a velocidade na barra decide a altura do voo; o ponto da largada, o giro
					var falta := minf(deficit / 0.45, 1.0)
					var alt := (0.94 + 0.06 * trig_q) * (1.0 - 0.14 * falta) * (0.96 if cp > 0.55 else 1.0)
					if ty == "pir":
						e["ok"] = true
						Em = maxf(0.0, Em - 0.1)
						_form(0.0, 1.0)
						_go("pir")
					elif ty == "said":
						_voa_ja(alt, 1.0 - 0.12 * falta)
						vq = trig_q * (1.0 - 0.6 * falta)
						_go("saida")
					else:
						_tenta_ligar(float(e["v"]), 1.35)
						var spin := 0.0
						if str(e["p"]) == "duplo":
							spin = 360.0 if int(e.get("um", 0)) == 1 else 720.0
						e["need"] = 150.0 + spin
						e["T"] = float(e["Tf"])
						e["sh"] = str(e["p"])
						_voa_ja(alt, 1.0 - 0.1 * falta)
						fl_t = 0.0
						fl_ok = 0
						_go("voo")
				else:
					_ev("cedo")
		"pir":
			_swing(dt)
			if tt >= 0.55:
				_next()
				_go("giro")
		"voo":
			# no ar: {a} fecha o corpo e acerta o giro; as mãos só alcançam a barra com o corpo no ângulo certo
			var chegou := voo.step(dt, in_a, _girando())
			fl_t = voo.t
			var Tf := voo.T
			var u := absf(voo.proj()) / (58.0 * wk * float(e["wf"]))
			cw = 0.17 * margin(3) * (0.55 + 0.45 * float(e["wf"])) * (0.7 + 0.3 * trig_q) * clampf(1.2 - 0.75 * u, 0.0, 1.0)
			if hit_b and fl_ok == 0 and fl_t > Tf * 0.45:
				var er := absf(fl_t - Tf)
				if er <= cw:
					fl_ok = 1
					e["er"] = er
					e["u"] = u
				else:
					fl_ok = -1
			if chegou:
				if fl_ok == 1:
					var er := float(e["er"])
					e["ok"] = true
					_conta_tw()
					_ded("Retomada com os braços dobrados", 0.0 if er <= 0.075 * wk and float(e["u"]) < 0.55 else (0.1 if er <= 0.12 * wk and float(e["u"]) < 0.9 else 0.3))
					_form(er, 1.0)
					if str(e["t"]) == "troca":
						bar = 1 - bar
						phi = 300.0
					else:
						phi = 260.0
					cp = 0.2
					Em *= 0.8
					_ev("pega", bar)
					_fez(float(e["v"]))
					_next()
					_go("giro")
				elif fl_t >= Tf + 0.12:
					_bars_fall()
		"saida":
			if voo.step(dt, in_a, _girando()):
				_conta_tw()
				_toca(voo.ang - voo.need)
				_go("pousa")
		"pousa":
			var fimp := _pousa(dt)
			if bool(po["fim"]) and not e.has("conta"):
				e["conta"] = 1
				e["ok"] = grade < 4
				forma(vq)
			if fimp:
				_crava_saida()
				_next()
		"queda":
			if tt >= 3.6:
				phi = 0.0
				# volta para a barra de onde sai o próximo elemento
				bar = 1 if kind == "paralelas" and i + 1 < E.size() and str(E[i + 1]["t"]) == "troca" and i + 1 == 1 else 0
				if kind == "paralelas" and i + 1 < E.size() and str(E[i + 1]["t"]) == "troca":
					bar = 1 if str(E[i + 1]["n"]).contains("alta") or str(E[i + 1]["g"]).contains("alta") else 0
				cp = 0.0
				_go("sobe")
		"sobe":
			phi = 180.0 * smoothstep(0.0, 1.0, tt / 1.8)
			if tt >= 1.8:
				phi = 180.0
				Em = 0.28
				empty = -1
				_next()
				_go("giro")
		"fim":
			if tt >= 1.0:
				done = true


func _bars_fall() -> void:
	falls += 1
	_ded("Queda", 1.0)
	_ev("queda", 0.0)
	_go("queda")


## Giro gigante: a velocidade em cada ponto vem do embalo (rápido embaixo, lento em cima). O embalo só cresce quando o
## corpo encurta contra a força do giro: fechar passando embaixo rende muito, fechar no alto não rende nada, e abrir
## embaixo devolve o que se ganhou. É a física de quem se balança em pé num balanço.
func _swing(dt: float) -> void:
	var a0 := ang()
	var wt := lerpf(62.0, 250.0, Em)
	om = sqrt(wt * wt + 62000.0 * (1.0 + cos(deg_to_rad(a0))))
	phi += om * dt
	var a := ang()
	_encurta(dt, om * om / (wt * wt + 124000.0), 0.60)
	Em -= 0.165 * om * dt / 360.0
	if a0 < 165.0 and a >= 165.0 and cp > 0.5:
		_ded("Quadril dobrado na parada", 0.1)
	# passou embaixo sem embalo: a ginasta se arrasta até a parada e perde pontos
	if a0 > 300.0 and a < 60.0:
		if Em <= 0.0:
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
	Em = clampf(Em, 0.0, 1.0)


## Fecha ou abre o corpo e troca trabalho dos músculos por embalo. w2 = velocidade agora sobre a máxima, ao quadrado.
func _encurta(dt: float, w2: float, ganho: float) -> void:
	var c0 := cp
	var quer := 1.0 if in_a or in_dir.y < -0.45 else 0.0
	cp = move_toward(cp, quer, dt * (6.5 if quer > cp else 4.5))
	var dc := cp - c0
	Em += (ganho if dc > 0.0 else ganho * 0.5) * dc * w2
	if dc > 0.0:
		pump_q = maxf(pump_q, w2)
		if c0 < 0.5 and cp >= 0.5:
			_ev("chicote", w2)
	elif cp <= 0.0:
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
				art += 0.5 * (1.0 - f)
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
				art += 0.3
				_ded("Perda do aparelho", 1.0)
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

func _falha(k: String) -> bool:
	var wf := float(e.get("wf", 1.0))
	return rng.randf() < (0.02 + (1.0 - hab(k)) * 0.26) / (wf * wf)


## Elemento difícil gira mais depressa e perdoa menos: o mesmo erro de mão vira mais graus.
func _aperto() -> float:
	return pow(1.0 / maxf(0.6, float(e.get("wf", 1.0))), 0.5 if kind in ["barra", "paralelas"] else 1.5)


func _err(k := "execucao") -> float:
	var sg := lerpf(0.125, 0.03, clampf(hab(k), 0.0, 1.0))
	if _falha(k):
		sg *= 3.0
	return rng.randfn(0.0, sg)


func _ai_g() -> bool:
	if g.is_empty() or int(g["ph"]) == 2:
		return false
	if int(aip.get("gid", -1)) != int(g["id"]):
		aip["gid"] = g["id"]
		aip["e1"] = _err() * 0.9
		aip["e2"] = _err("flexibilidade" if str(g["mode"]) == "salto" else "execucao")
	if int(g["ph"]) == 0:
		return float(g["t"]) >= float(g["app"]) + float(aip["e1"])
	return float(g["h"]) < float(g["H"]) + float(aip["e2"])


## Mão da IA no ar: pirueta primeiro, depois fecha até o giro previsto bater no que ela julga certo. [a, x]
func _ai_voo() -> Array:
	if int(aip.get("vgid", -1)) != gid:
		aip["vgid"] = gid
		var h := clampf(hab("rotacao"), 0.0, 1.0)
		aip["vk"] = rng.randfn(0.0, lerpf(36.0, 8.5, h)) * (3.3 if _falha("rotacao") else 1.0) * _aperto()
		aip["vt"] = rng.randfn(0.0, lerpf(30.0, 7.0, h)) * _aperto() * (2.2 if _falha("rotacao") else 1.0)
		aip["va"] = false
	if voo == null or voo.t < 0.04:
		return [false, 0.0]
	if voo.twn > 0.0 and voo.proj_tw() < float(aip["vt"]) - voo.twr * 0.016:
		return [false, 1.0]
	if not bool(aip["va"]):
		if voo.proj() < float(aip["vk"]) - voo.w0 * (voo.K - 1.0) * 0.016:
			return [true, 0.0]
		aip["va"] = true
	return [false, 0.0]


## Reação da IA na chegada: demora um instante e depois joga o peso contra a queda.
func _ai_pouso() -> float:
	if int(aip.get("pgid", -1)) != gid:
		aip["pgid"] = gid
		aip["pr"] = lerpf(0.34, 0.10, clampf(hab("aterrissagem"), 0.0, 1.0)) + rng.randf() * 0.05
	if po.is_empty() or bool(po["fim"]) or float(po["t"]) < float(aip["pr"]):
		return 0.0
	if int(aip.get("pn", -1)) != int(T / 0.12):
		aip["pn"] = int(T / 0.12)
		aip["pz"] = rng.randfn(0.0, (1.0 - clampf(hab("aterrissagem"), 0.0, 1.0)) * 0.8)
	return -clampf(float(po["x"]) * 4.0 + float(po["v"]) * 1.8 + float(aip["pz"]), -1.0, 1.0)


func _ai_eq(k := 0.75) -> float:
	if int(aip.get("bt", -1)) != int(T / 0.14):
		aip["bt"] = int(T / 0.14)
		aip["bn"] = rng.randfn(0.0, (1.0 - clampf(hab("equilibrio"), 0.0, 1.0)) * k)
	return -clampf(lean * 3.2 + leanv * 1.5 + float(aip.get("bn", 0.0)), -1.0, 1.0)


## Botões que um atleta de habilidade `skill` apertaria agora: [a, b, direção].
func ai() -> Array:
	var a := false
	var b := false
	var d := Vector2.ZERO
	if st == "pousa":
		return [false, false, Vector2(_ai_pouso(), 0)]
	if st in ["voo", "saida"] and voo != null:
		var r := _ai_voo()
		a = r[0]
		d.x = r[1]
		if st == "voo" and kind in ["barra", "paralelas"]:
			if int(aip.get("fi", -1)) != i:
				aip["fi"] = i
				aip["fe"] = _err() * 0.82
			b = fl_t >= voo.T + float(aip["fe"]) and fl_ok == 0 and not in_b
		return [a, b, d]
	match kind:
		"solo":
			a = _ai_g() if st == "gesto" else false
			if st == "gesto":
				if str(e["t"]) == "giro":
					d.x = _ai_eq(0.6)
				elif str(e["t"]) == "acro" and int(g["ph"]) == 0:
					# potência que ela procura na corrida: mais altura para os duplos
					if int(aip.get("ppi", -1)) != i:
						aip["ppi"] = i
						aip["pp"] = clampf((0.72 if float(e["need"]) > 400.0 else 0.6) + rng.randfn(0.0, lerpf(0.2, 0.05, clampf(hab("forca"), 0.0, 1.0))), 0.2, 1.0)
					d.y = clampf((float(aip["pp"]) - pot) * 8.0, -1.0, 1.0)
		"trave":
			d.x = _ai_eq()
			if st == "espera":
				if not aip.has("w") or int(aip.get("wi", -1)) != i:
					aip["wi"] = i
					aip["w"] = 0.45 + rng.randf() * 0.7
				a = wait > float(aip["w"]) + (1.4 if str(e["t"]) == "said" else 0.0) and absf(lean) < 0.22 + wait * 0.06 and absf(leanv) < 0.5 + wait * 0.1
			elif st == "firma":
				# liga o próximo elemento quando a chegada foi firme
				if int(aip.get("lgi", -1)) != i:
					aip["lgi"] = i
					aip["lg"] = rng.randf() < 0.15 + 0.7 * hab("dificuldade")
				a = bool(aip["lg"]) and tt > 0.24 and absf(lean) < 0.3 and absf(leanv) < 0.6 and i + 1 < E.size() and str(E[i + 1]["t"]) in ["acro", "salto", "giro"]
			elif st == "gesto":
				a = _ai_g()
		"barra", "paralelas":
			if st == "giro":
				var av := ang()
				var rev := int(floor((phi + 90.0) / 360.0))
				if int(aip.get("rev", -99)) != rev:
					aip["rev"] = rev
					var h := clampf(hab("rotacao"), 0.0, 1.0)
					aip["pa"] = 332.0 + rng.randfn(0.0, lerpf(42.0, 8.0, h))
					aip["ta"] = rng.randfn(0.0, lerpf(17.0, 4.0, h))
					aip["oa"] = rng.randfn(0.0, lerpf(26.0, 7.0, h))
					aip["td"] = false
				var solta := false
				if i < E.size():
					var ac: float = {"larg": 130.0, "pir": 180.0, "troca": 116.0, "said": 110.0}[str(e["t"])]
					solta = Em >= float(e["req"]) - 0.04 or empty >= 3
					var dd := wrapf(av - ac - float(aip["ta"]), -180.0, 180.0)
					if not bool(aip["td"]) and dd >= 0.0 and dd < 40.0 and solta:
						b = true
						aip["td"] = true
					# abre o corpo antes de soltar; senão, só perto da vertical, onde abrir não custa embalo
					var abre := (minf(ac - 42.0, 120.0) if solta else 128.0) + float(aip["oa"])
					a = wrapf(av - float(aip["pa"]), -180.0, 180.0) >= 0.0 and (av > 250.0 or av < abre) and Em < 0.97
		"fita":
			if st == "pad":
				aip["nt"] = float(aip.get("nt", 0.0)) - 1.0 / 60.0
				aip["hd"] = float(aip.get("hd", 0.0)) - 1.0 / 60.0
				if float(aip["nt"]) <= 0.0 and knot <= 0.0:
					var seq: Array = SEQ[str(e["pad"])]
					var k: String = seq[seq_k % seq.size()]
					if rng.randf() < (1.0 - hab("aparelho")) * 0.1:
						k = seq[(seq_k + 1) % seq.size()]
					aip["dk"] = k
					aip["hd"] = 0.05
					var rate := lerpf(float(e["lo"]), float(e["hi"]), 0.5) * (1.0 + rng.randfn(0.0, (1.0 - hab("aparelho")) * 0.3))
					aip["nt"] = 1.0 / maxf(rate, 0.5) * (1.0 + rng.randfn(0.0, 0.08))
					if rng.randf() < (1.0 - hab("aparelho")) * 0.05 / float(e["wf"]):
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
						if rng.randf() < (1.0 - hab("sincronia")) * 0.07:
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
