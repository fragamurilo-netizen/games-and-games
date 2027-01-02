extends RefCounted
## O roteiro do anúncio do vencedor na transmissão com cortes (4.63): o que o locutor lê, quando cada nota entra na tela,
## o silêncio antes do nome e o tempo do cinturão. O palco segue contando `_ann` (o nome sai em 2,53 e a festa começa em
## `GESTURE_AT`); aqui cada pedaço dessa conta ganha os segundos da voz. Quem monta a cena é `tv_verdict_3d.gd`.
const Voice := preload("res://scripts/ui/fight2d/ring_voice.gd")

const CALL := 2.53
const RAISED := 3.10
const DONE := 4.68


## {call: segundo do nome, done: segundo da festa, belt: começo do cinturão (-1 sem), say: [[segundo, [falas]]],
## cards: [segundo em que cada nota entra], shots: [[segundo, plano]]}
static func write(st: FightStage2D) -> Dictionary:
	var info: Dictionary = st.result_info
	var bout: Dictionary = st.bout_info
	var full := bool(bout.get("title", false)) or String(bout.get("slot", "")) in ["", "Luta principal", "Co-principal"]
	var out := {"say": [], "cards": [], "shots": [], "belt": -1.0}
	var winner := st._winner
	var t := 0.45
	var hero := maxi(0, winner)
	# De quem a câmera mostra o rosto primeiro: sempre o mesmo lado nesta luta, sem entregar o resultado.
	var first := posmod(hash([st._fgt[0].id, st._fgt[1].id, int(info.get("secs", 0))]), 2)
	out.shots.append([0.0, "fila"])
	if st._method in ["DEC", "EMP"]:
		t = _scores(st, out, t, full, first)
	else:
		var open: Array = ["r_senhoras"] if full else []
		open.append("r_round%d" % int(info.get("round", 1)))
		out.say.append([t, open])
		out.shots.append([t + 0.9, "ficha"])
		t += maxf(0.6, Voice.length(open)) + 0.25
		out.shots.append([t - 0.10, "tenso_%d" % hero])
		var how := [_how(st)]
		out.say.append([t, how])
		t += maxf(1.2, Voice.length(how)) + 0.45
		out.shots.append([t - 0.55, "fila"])
	out.call = t
	# O nome, e antes dele se o cinturão fica ou troca de dono.
	var caption := st._ann_caption
	var name: Array = []
	if winner >= 0:
		var f: Fighter = st._fgt[winner]
		if st._ann_belt and caption != "":
			name.append("r_ainda" if caption.contains("AINDA") else "r_novo")
			name.append("r_interino" if caption.contains("INTERIN") else "r_mundo")
		name.append_array(Voice.name_of(f.first, f.last))
		out.shots.append([t, "erguido"])
		out.shots.append([t + 1.9, "derrota"])
	out.say.append([t, name if winner >= 0 else [_draw(info.get("cards", []))]])
	t += 2.9
	if st._ann_belt and winner >= 0:
		t = maxf(t, float(out.call) + Voice.length(name) * 0.72)
		out.belt = t
		out.shots.append([t, "cinta"])
		t += 5.4
	elif winner < 0:
		out.shots.append([float(out.call), "empate"])
	out.done = t
	return out


## As papeletas. Unânime: as três notas de uma vez, sem dizer de quem. Dividida: uma por uma, com o canto.
static func _scores(st: FightStage2D, out: Dictionary, t: float, full: bool, first: int) -> float:
	var info: Dictionary = st.result_info
	var cards: Array = info.get("cards", [])
	var rounds := int(info.get("rounds", st.bout_info.get("rounds", 3)))
	var open: Array = ["r_senhoras", "r_depois%d" % rounds, "r_papeletas"] if full else ["r_depois%d" % rounds]
	out.say.append([t, open])
	out.shots.append([t + 1.1, "ficha"])
	t += maxf(1.0, Voice.length(open)) + 0.35
	var agreed := Voice.unanimous(cards, st._winner)
	var even := cards.size() == 3 and agreed and _pair(cards[0]) == _pair(cards[1]) and _pair(cards[1]) == _pair(cards[2])
	if even:
		var all: Array = ["r_todos"] + _notes(cards[0])
		out.say.append([t, all])
		out.shots.append([t, "tenso_%d" % first])
		t += maxf(1.5, Voice.length(all))
		out.cards = [t - 0.3, t - 0.3, t - 0.3]
		t += 0.30
		out.shots.append([t, "tenso_%d" % (1 - first)])
	else:
		for j in cards.size():
			var line: Array = ["r_juiz%d" % (j + 1)] if full else []
			line.append_array(_notes(cards[j]))
			if not agreed:
				var a := int(cards[j][1])
				var b := int(cards[j][2])
				line.append("r_empatada" if a == b else ("r_para_vermelho" if a > b else "r_para_azul"))
			out.say.append([t, line])
			out.shots.append([t, "tres" if j == 2 else "tenso_%d" % (first if j == 0 else 1 - first)])
			t += maxf(1.0, Voice.length(line))
			out.cards.append(t - 0.25)
			t += 0.40
	if st._winner < 0:
		out.shots.append([t, "fila"])
		return t + 0.6
	var kind := "r_unanime" if agreed or cards.is_empty() else ("r_majoritaria" if _evens(cards) > 0 else "r_dividida")
	if String(info.get("method", "")).to_lower().contains("técnica"):
		kind = "r_tecnica"
	out.say.append([t, [kind]])
	out.shots.append([t + 0.2, "fila"])
	t += maxf(1.4, Voice.seconds(kind))
	# O silêncio que a arena inteira prende.
	return t + (1.25 if full else 0.75)


static func _pair(card: Array) -> Vector2i:
	return Vector2i(int(card[1]), int(card[2]))


static func _evens(cards: Array) -> int:
	return cards.filter(func(c: Array) -> bool: return int(c[1]) == int(c[2])).size()


## A nota maior primeiro, como se lê: "vinte e nove, vinte e oito".
static func _notes(card: Array) -> Array:
	return ["n%d" % maxi(int(card[1]), int(card[2])), "f%d" % mini(int(card[1]), int(card[2]))]


static func _how(st: FightStage2D) -> String:
	var said := String(st.result_info.get("method", "")).to_lower()
	if st._method == "medical" or said.contains("médic"):
		return "r_medico"
	if said.contains("córner") or said.contains("corner") or said.contains("toalha"):
		return "r_canto"
	if said.contains("desqualific") or said.contains("desclassific"):
		return "r_dq"
	return {"KO": "r_ko", "TKO": "r_tko", "FIN": "r_fin", "FINT": "r_fin"}.get(st._method, "r_tko")


static func _draw(cards: Array) -> String:
	if cards.size() != 3:
		return "r_empate"
	var evens := _evens(cards)
	return "r_empate_maj" if evens == 2 else ("r_empate_div" if evens == 1 else "r_empate")


static func _stops(script: Dictionary) -> Array:
	var call := float(script.call)
	return [[CALL, call], [RAISED, call + 0.6], [DONE, maxf(call + 0.7, float(script.done))]]


## `_ann` depois de `dt` segundos.
static func advance(ann: float, dt: float, script: Dictionary) -> float:
	var from := 0.0
	var at := 0.0
	for e: Array in _stops(script):
		var to := float(e[0])
		if ann < to - 0.00001:
			var rate := (to - from) / maxf(0.05, float(e[1]) - at)
			if dt * rate < to - ann:
				return ann + dt * rate
			dt -= (to - ann) / rate
			ann = to
		from = to
		at = float(e[1])
	return ann + dt


## Quantos segundos do roteiro já passaram neste `_ann`.
static func where(ann: float, script: Dictionary) -> float:
	var from := 0.0
	var at := 0.0
	for e: Array in _stops(script):
		if ann < float(e[0]):
			return lerpf(at, float(e[1]), clampf((ann - from) / (float(e[0]) - from), 0.0, 1.0))
		from = float(e[0])
		at = float(e[1])
	return at + ann - from
