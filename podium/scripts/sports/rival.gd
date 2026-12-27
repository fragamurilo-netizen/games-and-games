class_name Rival
extends RefCounted
## Leitura do adversário nos duelos, a partir de 9f24e7f7. O perfil pertence
## ao atleta. As observações duram um confronto e o nível vem de Duel.lv().
## O sorteio das decisões é independente da bola, dos juízes e da chave.

const TRAITS := ["agressivo", "risco", "paciencia", "adapta", "frieza", "tecnica", "folego"]
## O estilo que o jogador viu na ficha dita a postura no confronto.
const PROFILE := {
	"agressivo": "pressao", "conservador": "contra", "explosivo": "explosivo",
	"tecnico": "tecnico", "defensivo": "muralha", "estrategista": "estrategista",
	"inconstante": "instavel", "equilibrado": "tecnico",
}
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
var level := 0.6
var stress := 0.0
var urgency := 0.0
var rng := RandomNumberGenerator.new()
var _memory := {}                 # canal -> frequências com esquecimento
var _totals := {}


static func style_of(person: Dictionary) -> String:
	var style := str(person.get("estilo", ""))
	if PROFILE.has(style):
		return PROFILE[style]
	var identity := int(person.get("semente", 1))
	return STYLES.keys()[posmod(hash("estilo%d" % identity), STYLES.size())]


func _init(person := {}, skill := 0.6, match_seed := 1) -> void:
	key = style_of(person)
	var profile: Array = STYLES[key]
	label = profile[0]
	phrase = profile[1]
	var temper: Array = TEMPER.get(str(person.get("traco", "")), [])
	for i in TRAITS.size():
		var delta := float(temper[i]) if i < temper.size() else 0.0
		tr[TRAITS[i]] = clampf(float(profile[i + 2]) + delta, 0.0, 1.0)
	# O nível já contém a força geral. Usa só a especialidade em
	# relação à média do próprio atleta, sem contar essa força duas vezes.
	var attrs: Dictionary = person.get("atr", {})
	var base := float(person.get("forca_base", person.get("forca", 0.6)))
	var anticipation := float(attrs.get("leitura", attrs.get("antecipacao", base)))
	var composure := float(attrs.get("frieza", attrs.get("garra", base)))
	tr["adapta"] = clampf(float(tr["adapta"]) + anticipation - base, 0.0, 1.0)
	tr["frieza"] = clampf(float(tr["frieza"]) + composure - base, 0.0, 1.0)
	level = clampf(skill, 0.0, 1.0)
	rng.seed = hash([match_seed, int(person.get("semente", 1)), key])


func trait_of(n: String) -> float:
	return float(tr.get(n, 0.5))


## Margem na escala do esporte, positiva para o rival. Em desvantagem
## perto do fim ele aceita mais risco. Em empate pesa o nervosismo.
func situation(diff: float, left: float, big := false) -> void:
	var remaining := clampf(left, 0.0, 1.0)
	stress = clampf(exp(-absf(diff) * 0.55) * lerpf(1.0, 0.15, remaining) + (0.15 if big else 0.0), 0.0, 1.0)
	urgency = clampf(-diff * lerpf(1.0, 0.12, remaining), -1.0, 1.0) * lerpf(0.6, 1.0, trait_of("adapta"))


func nerves() -> float:
	return stress * (1.0 - 0.85 * trait_of("frieza"))


func read(clarity := 0.5) -> float:
	return clampf(0.10 + 0.55 * level + 0.35 * clarity - 0.20 * nerves(), 0.03, 0.96)


func react(base := 0.20) -> float:
	return base * lerpf(1.55, 0.95, level) * rng.randf_range(0.88, 1.18) * (1.0 + 0.18 * nerves())


## Avalia apenas as opções que o esporte permite neste instante.
func choose(options: Dictionary, risky := {}) -> String:
	var blur := lerpf(0.55, 0.07, level) * (1.0 + 0.8 * nerves()) * lerpf(1.1, 0.9, trait_of("tecnica"))
	var risk := (trait_of("risco") - 0.5) * 0.35 + urgency * 0.24
	var best := ""
	var top := -INF
	for k: String in options:
		var v := float(options[k]) + rng.randfn(0.0, blur) + risk * float(risky.get(k, 0.0))
		if v > top:
			top = v
			best = k
	return best


## Uma observação por ação visível, nunca por quadro. Separar os canais
## evita que observar a guarda apague a memória da altura dos golpes.
func saw(what: String, channel := "habit") -> void:
	var counts: Dictionary = _memory.get(channel, {})
	for k: String in counts:
		counts[k] = float(counts[k]) * 0.80
	counts[what] = float(counts.get(what, 0.0)) + 1.0
	_memory[channel] = counts
	_totals[channel] = evidence(channel) * 0.80 + 1.0


func evidence(channel := "habit") -> float:
	return float(_totals.get(channel, 0.0))


## Uma única ação não constitui padrão. Atletas mais atentos precisam
## de menos repetições para confiar na previsão.
func expects(what: String, channel := "habit") -> float:
	var total := evidence(channel)
	if total <= 1.0:
		return 0.0
	var adaptation := trait_of("adapta")
	var trust := smoothstep(1.0, lerpf(4.45, 2.65, adaptation), total)
	var counts: Dictionary = _memory[channel]
	return float(counts.get(what, 0.0)) / total * trust * lerpf(0.45, 1.0, adaptation) * lerpf(0.55, 1.0, level)


## Um padrão alternado não é preferência por nenhum dos lados.
func bias(positive: String, negative: String, channel := "habit") -> float:
	var delta := expects(positive, channel) - expects(negative, channel)
	return signf(delta) * smoothstep(0.11, 0.80, absf(delta))


func forget(factor := 0.5) -> void:
	var retention := clampf(factor, 0.0, 1.0)
	for channel: String in _memory:
		var counts: Dictionary = _memory[channel]
		for k: String in counts:
			counts[k] = float(counts[k]) * retention
		_totals[channel] = evidence(channel) * retention
