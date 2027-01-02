extends RefCounted
## Saúde do boxeador: o que a luta cobra, a suspensão médica e o exame da licença.
## Usa o laudo do motor (`BoxingMatch.health`) quando a luta foi no ringue; no resultado rápido, estima pelo dano.

## Como o laudo do motor chama cada lugar e como a clínica chama.
const SITES := {"supercilio": "sobrancelha", "palpebra": "palpebra", "embaixo_do_olho": "olheira", "maca": "maca", "mandibula": "mandibula",
	"testa": "testa", "nariz": "nariz_corte", "labio": "boca", "queixo": "queixo"}
## Corte nestes lugares deixa a pele mais fácil de abrir de novo.
const WEAK: Array[String] = ["sobrancelha", "palpebra", "olheira"]


static func fresh_card() -> Dictionary:
	return {"cond": 100.0, "load": 12.0, "moral": 62.0, "kg": 0.0, "gas": 58.0, "ritmo": 46.0, "leitura": 0.0,
		"scar": [0.0, 0.0], "hand": 0.0, "nose": 0.0, "eye": 0.0, "head": 0.0, "out": -999, "exam": 0, "hurt": [],
		"marks": [], "feats": {}, "trust": 50.0, "since": 0, "deal": {}, "camp": {}, "growth": {}, "earned": 0, "best": 999}


## Laudo depois da luta: lista de [lugar, semanas, gravidade 1 a 3, lado, pontos] e as semanas de suspensão.
## Lado: 1 direito, -1 esquerdo, 0 sem lado.
static func report(outcome: Dictionary, side: int, rounds: int, card: Dictionary, age: float, rng: RandomNumberGenerator) -> Dictionary:
	var damage := float((outcome.get("damage", [0.3, 0.3]) as Array)[side])
	var lost := int(outcome.winner) == 1 - side
	var stopped := lost and String(outcome.method) in ["KO", "TKO"]
	var found: Array = []
	var books: Array = outcome.get("health", [])
	var head := damage * 2.2 + (4.5 if stopped and String(outcome.method) == "KO" else (2.0 if stopped else 0.0)) + int(outcome.round) * 0.05
	if books.size() > side and books[side] is Dictionary:
		var h: Dictionary = books[side]
		for cut: Dictionary in h.get("cuts", []):
			var cm := float(cut.get("cm", 1.0))
			var site := String(SITES.get(String(cut.get("site", "")), "sobrancelha"))
			var eye := int(cut.get("side", 0))
			var sewn := int(cut.get("stitches", 0))
			if WEAK.has(site):
				card.scar[1 if eye > 0 else 0] = minf(100.0, float(card.scar[1 if eye > 0 else 0]) + 1.5 + cm * (4.5 if sewn > 0 else 1.5))
			if sewn > 0:
				found.append([site, (4 if sewn < 7 else 6) + 2 * int(site == "palpebra"), 1 + int(sewn >= 4) + int(sewn >= 9), eye, sewn])
		if bool(h.get("nose", false)):
			found.append(["nariz", rng.randi_range(4, 7), 2, 0, 0])
		if int(h.get("hand", 0)) != 0:
			found.append(["mao", rng.randi_range(8, 16), 2, int(h.hand), 0])
		var shut: Array = h.get("eyes", [0.0, 0.0])
		for i in 2:
			if float(shut[i]) > 0.5:
				found.append(["olho_fechado", 3, 1, 1 if i == 0 else -1, 0])
		head = float(h.get("head", 0.2)) * 3.0 + (4.0 if stopped and String(outcome.method) == "KO" else (1.5 if stopped else 0.0)) + int(outcome.round) * 0.05
	else:
		var eye := rng.randi_range(0, 1)
		if rng.randf() < 0.05 + damage * 0.34 + float(card.scar[eye]) * 0.004 or bool(outcome.get("medical", false)) and lost:
			var deep := rng.randf() < 0.3 + damage * 0.3
			found.append(["sobrancelha" if rng.randf() < 0.7 else "palpebra", rng.randi_range(5, 8) + (4 if deep else 0), 2 if deep else 1, eye * 2 - 1, 7 if deep else 3])
			card.scar[eye] += 12.0 if deep else 6.0
		if rng.randf() < 0.012 + float(card.hand) * 0.0012 + (0.01 if int(outcome.round) >= 8 else 0.0):
			found.append(["mao", rng.randi_range(7, 16), 2, 1, 0])
		if rng.randf() < damage * 0.02:
			found.append(["nariz", rng.randi_range(4, 7), 1, 0, 0])
	if rng.randf() < damage * 0.05:
		found.append(["costela", rng.randi_range(5, 8), 1, 0, 0])
	if rng.randf() < 0.003 + damage * 0.012 + float(card.eye) * 0.001:
		found.append(["olho", rng.randi_range(14, 30), 3, 0, 0])
	for item: Array in found:
		match item[0]:
			"mao": card.hand += 14.0
			"nariz": card.nose += 20.0
			"olho": card.eye += 30.0
	card.head += head * (1.0 + maxf(0.0, age - 31.0) * 0.08)
	var rest := 2
	if stopped:
		rest = 13 if String(outcome.method) == "KO" else 7
	elif damage > 0.42 or int(outcome.round) >= 10:
		rest = 4
	for item: Array in found:
		rest = maxi(rest, int(item[1]))
	return {"found": found, "rest": rest, "head": snappedf(head, 0.1), "stopped": stopped, "damage": snappedf(damage, 0.01)}


## Semana de descanso: o corpo volta, a cicatriz fica mais firme, a cabeça quase não volta.
static func heal(card: Dictionary, weeks: float = 1.0) -> void:
	card.cond = minf(100.0, float(card.cond) + 9.0 * weeks)
	for i in 2:
		card.scar[i] = maxf(0.0, float(card.scar[i]) - 0.16 * weeks)
	card.hand = maxf(0.0, float(card.hand) - 0.12 * weeks)
	card.head = maxf(0.0, float(card.head) - 0.035 * weeks)
	card.eye = maxf(0.0, float(card.eye) - 0.05 * weeks)


## Estado para a tela: 0 bom, 1 atenção, 2 preocupante, 3 grave.
static func grade(value: float, steps: Array) -> int:
	var g := 0
	for s: float in steps:
		if value >= s:
			g += 1
	return g


static func chart(card: Dictionary) -> Array:
	return [["cortes", grade(maxf(card.scar[0], card.scar[1]), [14.0, 32.0, 55.0])], ["maos", grade(card.hand, [12.0, 28.0, 50.0])],
		["nariz", grade(card.nose, [20.0, 50.0, 90.0])], ["visao", grade(card.eye, [10.0, 30.0, 60.0])], ["cabeca", grade(card.head, [22.0, 45.0, 70.0])]]


## Exame anual da comissão. Devolve "ok", "atencao", "suspensa" ou "negada".
static func exam(card: Dictionary, age: float, rng: RandomNumberGenerator) -> String:
	var risk := float(card.head) * 0.6 + float(card.eye) * 0.8 + maxf(0.0, age - 36.0) * 6.0
	if risk > 88.0 or (risk > 70.0 and rng.randf() < 0.35):
		return "negada"
	if risk > 56.0 or (risk > 44.0 and rng.randf() < 0.3):
		return "suspensa"
	return "atencao" if risk > 30.0 else "ok"
