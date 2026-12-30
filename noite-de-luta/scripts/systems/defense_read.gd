extends RefCounted
## Memória do atacante. Cada amostra é uma tentativa em pé já resolvida.
## O córner e o vídeo usam os mesmos sinais, inclusive sem narração.
const WINDOW := 12
const AGE := 75.0
const LINE := {"shell":"head", "slip":"head", "cover":"body", "check":"legs"}
const TARGET := {"shell":2, "slip":2, "cover":1, "check":1}
const LABEL := {"shell":"Guarda alta", "slip":"Esquiva de cabeça", "cover":"Cotovelos fechados", "check":"Defesa de canela"}
const TIP := {"shell":"Mostre o jab e termine no corpo.", "slip":"Mire no tronco e saia pelo lado.",
	"cover":"Mostre o golpe no corpo e volte por cima.", "check":"Poupe a canela. Use as mãos na linha alta."}
const RISK := {"shell":"Entrar no corpo expõe o queixo ao uppercut.", "slip":"Uma série longa dá tempo para a resposta.",
	"cover":"A mão da frente pode interceptar a subida.", "check":"O passo à frente deixa a perna ao alcance."}
# Preferências relativas para um plano de alvo livre. Não alteram dano,
# chance de acerto, alcance ou a execução de uma sequência já iniciada.
const PREFERENCE := {"shell":Vector3(-0.34, 0.84, 0.27), "slip":Vector3(-0.25, 0.68, 0.54),
	"cover":Vector3(0.43, -0.47, 0.05), "check":Vector3(0.36, 0.18, -0.63)}
var key := ""
var matches := 0
var attempts := 0
var _recent: Array[Array] = []
var _last := 0.0


static func response(zone: String, defense: String) -> String:
	if zone == "head":
		if defense == "block":
			return "shell"
		if defense in ["slip", "roll"]:
			return "slip"
	elif zone == "body" and defense == "cover":
		return "cover"
	elif zone == "legs" and defense == "check":
		return "check"
	return ""


func reset() -> void:
	_recent.clear()
	_last = 0.0
	key = ""
	matches = 0
	attempts = 0


func observe(zone: String, defense: String, time: float) -> void:
	if _recent.size() >= WINDOW:
		_recent.pop_front()
	_recent.append([zone, response(zone, defense), time])
	_assess(time)


func refresh(time: float) -> void:
	if not _recent.is_empty() and time - float(_recent.front()[2]) > AGE:
		_assess(time)


func _assess(time: float) -> void:
	while not _recent.is_empty() and time - float(_recent.front()[2]) > AGE:
		_recent.pop_front()
	key = ""
	matches = 0
	attempts = 0
	var best := 0.0
	for pattern: String in LINE:
		var line: String = LINE[pattern]
		var count := 0
		var n := 0
		var first := 0.0
		var last := -1.0
		var last_at := 0
		for sample: Array in _recent:
			if sample[0] != line:
				continue
			n += 1
			if sample[1] == pattern:
				count += 1
				if count == 1:
					first = sample[2]
				last = sample[2]
				last_at = n
		# Uma única combinação não basta. Duas tentativas seguidas
		# na mesma linha com outra resposta já desfazem a hipótese.
		if count < (3 if line == "head" else 2) or last - first < 1.5 or n - last_at >= 2 or count * 5 < n * 2:
			continue
		var score := float(count) / (n + 2.0) * (1.0 - (time - last) / AGE)
		if score > best:
			key = pattern
			matches = count
			attempts = n
			_last = last
			best = score


func confidence(time: float, savvy: float, strain: float) -> float:
	refresh(time)
	if key.is_empty():
		return 0.0
	var memory := 1.0 - smoothstep(12.0, AGE, time - _last)
	var certainty := clampf(1.55 * matches / (attempts + 1.0), 0.0, 1.0)
	return memory * certainty * savvy * (1.0 - 0.58 * strain)


func weights(time: float, savvy: float, strain: float) -> Vector3:
	var strength := confidence(time, savvy, strain)
	if strength <= 0.0:
		return Vector3.ONE
	return Vector3.ONE + (PREFERENCE[key] as Vector3) * strength


func snapshot() -> Array:
	return [key, matches, attempts]
