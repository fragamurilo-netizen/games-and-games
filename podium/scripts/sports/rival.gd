class_name Rival
extends RefCounted
## Cabeça de um adversário nos confrontos e nas provas de precisão. Diz como ele joga, não o quanto ele "ganha de graça".
##
## Regra da casa: a dificuldade nunca muda física, velocidade, força ou placar. Ela muda só quatro coisas daqui:
## quanto ele demora para ler (`react`), quanto acerta na leitura (`read`), quanto a mão treme (`sigma`) e quão bem
## escolhe entre as opções que tem (`choose`). O corpo dele vem da ficha do atleta, como o do jogador.
##
## Uso:  R = Rival.new(people[foe], dif, rng)
##       if rng.randf() < R.read(clareza): ...      leu certo?
##       after(R.react(0.18), ...)                  tempo de reação
##       var k = R.choose({"jab": 0.4, "clinche": 0.7})      melhor opção, com erro de julgamento
##       R.saw("alto")  e  R.expects("alto")        memória dos hábitos do jogador (0..1)
##       R.stress = R.pressure(placar, tempo)       peso do momento; entra em sigma() e choose()

const TRAITS := ["agressivo", "risco", "paciencia", "adapta", "frieza", "tecnica", "folego"]
## Estilos: [nome, frase para a ficha, agressivo, risco, paciência, adaptação, frieza, técnica, fôlego]
const STYLES := {
	"pressao": ["Pressão", "Encurta a distância e não deixa respirar", 0.90, 0.55, 0.25, 0.45, 0.50, 0.45, 0.80],
	"contra": ["Contra-ataque", "Espera o seu erro e responde", 0.25, 0.35, 0.90, 0.65, 0.70, 0.70, 0.55],
	"tecnico": ["Técnico", "Varia muito e erra pouco", 0.50, 0.35, 0.60, 0.70, 0.60, 0.95, 0.50],
	"explosivo": ["Explosivo", "Decide cedo, mas cansa", 0.80, 0.90, 0.15, 0.30, 0.45, 0.50, 0.25],
	"muralha": ["Defensivo", "Fecha tudo e vive dos detalhes", 0.15, 0.10, 0.95, 0.40, 0.75, 0.60, 0.80],
	"estrategista": ["Estrategista", "Estuda você e muda o plano", 0.45, 0.45, 0.65, 0.98, 0.65, 0.65, 0.55],
	"instavel": ["Imprevisível", "Capaz do melhor e do pior", 0.70, 0.80, 0.30, 0.35, 0.15, 0.60, 0.50],
}
## O temperamento da ficha puxa os números: [agressivo, risco, paciência, adaptação, frieza]
const TEMPER := {
	"calmo": [-0.08, -0.05, 0.15, 0.0, 0.12], "explosivo": [0.15, 0.12, -0.15, 0.0, -0.10],
	"showman": [0.06, 0.15, -0.08, 0.0, 0.05], "timido": [-0.12, -0.10, 0.08, 0.0, -0.12],
	"focado": [0.0, -0.05, 0.10, 0.08, 0.14], "brincalhao": [0.03, 0.10, -0.05, 0.05, 0.04],
	"frio": [-0.04, 0.0, 0.12, 0.05, 0.20], "emotivo": [0.08, 0.08, -0.10, -0.04, -0.18],
}

var key := "tecnico"
var label := ""
var phrase := ""
var tr := {}                       # traços, 0..1
var level := 0.6                   # 0..1: força da ficha já com a dificuldade
var stress := 0.0                  # 0..1: peso do momento, quem escreve é o esporte
var rng: RandomNumberGenerator
var _mem := {}                     # hábito do jogador -> peso
var _sum := 0.0


## O estilo é sempre o mesmo para o mesmo atleta. `only` limita os estilos que fazem sentido no esporte.
static func style_of(p: Dictionary, only: Array = []) -> String:
	var ks: Array = only if not only.is_empty() else STYLES.keys()
	return ks[posmod(hash("estilo%d" % int(p.get("semente", 1))), ks.size())]


func _init(p: Dictionary, dif: int, r: RandomNumberGenerator, only: Array = [], boost := 0.0) -> void:
	rng = r
	key = style_of(p, only)
	var s: Array = STYLES[key]
	label = s[0]
	phrase = s[1]
	for i in TRAITS.size():
		tr[TRAITS[i]] = float(s[i + 2])
	var tm: Array = TEMPER.get(str(p.get("traco", "")), [0.0, 0.0, 0.0, 0.0, 0.0])
	for i in tm.size():
		tr[TRAITS[i]] = clampf(float(tr[TRAITS[i]]) + float(tm[i]), 0.0, 1.0)
	level = clampf(float(p.get("forca", 0.6)) + [-0.20, 0.0, 0.16][clampi(dif, 0, 2)] + boost, 0.08, 1.0)


func trait_of(n: String) -> float:
	return float(tr.get(n, 0.5))


## Aperto do momento que chega à mão: quem é frio sente pouco.
func nerves() -> float:
	return clampf(stress, 0.0, 1.0) * (1.0 - 0.85 * float(tr["frieza"]))


## Chance de ler certo o que o jogador faz. clarity: 0 escondido .. 1 telegrafado.
func read(clarity := 0.5) -> float:
	return clampf(0.10 + 0.55 * level + 0.35 * clarity - 0.20 * nerves(), 0.03, 0.96)


## Tempo de reação em segundos a partir do tempo humano de base (0,18 a 0,25 s conforme o esporte).
func react(base := 0.20) -> float:
	return base * lerpf(1.55, 0.95, level) * rng.randf_range(0.88, 1.18) * (1.0 + 0.18 * nerves())


## Desvio da execução. base: o desvio de um atleta de elite descansado; tired 0..1.
func sigma(base: float, tired := 0.0) -> float:
	return base * lerpf(2.5, 1.0, level) * lerpf(1.25, 0.85, float(tr["tecnica"])) * (1.0 + 0.9 * nerves()) * (1.0 + 0.7 * tired)


## Escolhe entre opções {nome: valor}. Quem é melhor julga melhor; no fácil, a diferença entre as opções se perde.
## `risky`: {nome: 0..1}, quem gosta de risco vê mais valor nelas.
func choose(options: Dictionary, risky := {}) -> String:
	var blur := lerpf(0.55, 0.07, level) * (1.0 + 0.8 * nerves())
	var best := ""
	var top := -INF
	for k: String in options:
		var v := float(options[k]) + rng.randfn(0.0, blur) + (float(tr["risco"]) - 0.5) * 0.35 * float(risky.get(k, 0.0))
		if v > top:
			top = v
			best = k
	return best


## Anota um hábito do jogador (golpe, lado, altura, jogada). O que é antigo pesa menos.
func saw(what: String, w := 1.0) -> void:
	for k: String in _mem:
		_mem[k] = float(_mem[k]) * 0.90
	_mem[what] = float(_mem.get(what, 0.0)) + w
	_sum = 0.0
	for k: String in _mem:
		_sum += float(_mem[k])


## Quanto ele espera que o jogador repita `what` (0..1). Só vale depois de alguns lances, e quem estuda aprende antes.
func expects(what: String) -> float:
	if _sum <= 0.0:
		return 0.0
	var trust := smoothstep(0.8, lerpf(7.0, 3.0, float(tr["adapta"])), _sum)
	return float(_mem.get(what, 0.0)) / _sum * trust * lerpf(0.35, 1.0, float(tr["adapta"])) * lerpf(0.4, 1.0, level)


## O hábito mais marcado do jogador, ou "" se ele varia bem.
func habit(min_share := 0.45) -> String:
	var out := ""
	var top := min_share
	for k: String in _mem:
		var e := expects(k)
		if e > top:
			top = e
			out = k
	return out


func forget(k := 0.5) -> void:
	for w: String in _mem:
		_mem[w] = float(_mem[w]) * k
	_sum *= k


## Peso do momento: diff = placar dele menos o do jogador, na escala do esporte (1 = uma posse, um set, um golpe grande);
## left = parte do jogo que falta (1 começo .. 0 fim); big: final ou ponto decisivo.
static func pressure(diff: float, left: float, big := false) -> float:
	var near := exp(-absf(diff) * 0.55)
	return clampf(near * lerpf(1.0, 0.15, clampf(left, 0.0, 1.0)) + (0.15 if big else 0.0), 0.0, 1.0)


## Quanto ele precisa arriscar agora: atrás no placar e com pouco tempo sobe, na frente desce. -1..1
func urgency(diff: float, left: float) -> float:
	return clampf(-diff * lerpf(1.0, 0.12, clampf(left, 0.0, 1.0)), -1.0, 1.0) * lerpf(0.6, 1.0, float(tr["adapta"]))
