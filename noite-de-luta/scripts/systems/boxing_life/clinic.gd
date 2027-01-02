extends RefCounted
## Saúde do boxeador: o que a luta cobra, a suspensão médica e o exame da licença.
## Usa o laudo do motor (`result.health`) quando ele existe; sem laudo, estima pelo dano.

const SITES := {"sobrancelha": [5, 9], "palpebra": [7, 12], "nariz": [4, 7], "testa": [3, 6], "boca": [3, 6], "mao": [8, 18], "ombro": [6, 14], "costela": [5, 9], "olho": [12, 30]}


static func fresh_card() -> Dictionary:
	return {"cond": 100.0, "load": 12.0, "moral": 62.0, "kg": 0.0, "gas": 58.0, "ritmo": 46.0, "leitura": 0.0,
		"scar": [0.0, 0.0], "hand": 0.0, "nose": 0.0, "eye": 0.0, "head": 0.0, "out": -999, "exam": 0, "hurt": [],
		"marks": [], "feats": {}, "trust": 50.0, "since": 0, "deal": {}, "camp": {}, "growth": {}, "earned": 0, "best": 999}


## Laudo depois da luta: lista de [lugar, semanas, gravidade 1 a 3] e as semanas de suspensão.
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
			found.append(["palpebra" if "palp" in String(cut.get("site", "")) else "sobrancelha", clampi(roundi(4 + cm * 2.2), 4, 14), 1 + int(cm >= 2.0) + int(cm >= 3.5)])
			card.scar[clampi(int(cut.get("side", 0)), 0, 1)] += 6.0 + cm * 5.0
		if h.get("nose", false):
			found.append(["nariz", rng.randi_range(4, 7), 2])
		if int(h.get("hand", -1)) >= 0:
			found.append(["mao", rng.randi_range(8, 16), 2])
		head = float(h.get("head", 0.2)) * 7.0 + (2.5 if stopped else 0.0)
	else:
		var eye := rng.randi_range(0, 1)
		if rng.randf() < 0.05 + damage * 0.34 + float(card.scar[eye]) * 0.004 or bool(outcome.get("medical", false)) and lost:
			var deep := rng.randf() < 0.3 + damage * 0.3
			found.append(["sobrancelha" if rng.randf() < 0.7 else "palpebra", rng.randi_range(5, 8) + (4 if deep else 0), 2 if deep else 1])
			card.scar[eye] += 12.0 if deep else 6.0
		if rng.randf() < 0.035 + float(card.hand) * 0.0022 + (0.03 if int(outcome.round) >= 8 else 0.0):
			found.append(["mao", rng.randi_range(7, 16), 2])
		if rng.randf() < damage * 0.09:
			found.append(["nariz", rng.randi_range(4, 7), 1])
		if rng.randf() < damage * 0.05:
			found.append(["costela", rng.randi_range(5, 8), 1])
		if rng.randf() < 0.003 + damage * 0.012 + float(card.eye) * 0.001:
			found.append(["olho", rng.randi_range(14, 30), 3])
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
