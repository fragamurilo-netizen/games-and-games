extends RefCounted
## Um recorte por round, também nas lutas da CPU. Só observa a luta corrente.
## A fila curta guarda os lances que prepararam o golpe, a queda ou o encaixe.
## Não precisa gravar quadros, narrar ou rodar a luta de novo no mundo de hoje.

const LEAD := 5
## Encaixe do corpo no chão e física do impacto: aqui o replay precisa da terceira casa.
const FINE := ["pin", "posture", "frame", "impulse", "recoil", "imbalance"]
const VITALS := ["stamina", "head", "body", "legs", "calf", "swell", "cut", "bleed", "rock"]

var _round := 0
var _recent: Array = []
var _best := -1.0
var _clips: Array = []


static func _weight(kind: String, data: Dictionary) -> float:
	match kind:
		"fim": return 100.0
		"kd": return 30.0
		"escapa": return 15.0
		"fin": return 12.0 if data.lock else 2.1
		"balanca": return 10.0
		"queda", "segura_chute": return 3.2 if data.ok else 0.2
		"lesao": return 5.0
		"raspa", "mat_return": return 3.1
		"passa": return 2.6
		"golpe", "gnp":
			if not data.hit:
				return 0.3
			return 1.0 + float(data.dmg) * 2.2 + float(data.quality) + (0.65 if data.get("ctr") else 0.0)
	return 0.1


func record(e, kind: String, side: int, data: Dictionary) -> void:
	if kind in ["round", "fim_round", "estudo", "aviso"]:
		return
	if _round != e.round_no:
		_round = e.round_no
		_best = -1.0
		_recent.clear()
	if _recent.size() == LEAD + 1:
		_recent.pop_front()
	# Os sinais da abertura do lance ficam na fila, sem copiar o laudo médico.
	var a: Dictionary = e.s[0]
	var b: Dictionary = e.s[1]
	var row := [e.t, kind, side, e.pos, e.gpos, e.top, e.cage, e.dist, e.space, e.lane, data,
		[a.st, b.st, a.head, b.head, a.body, b.body, a.legs, b.legs, a.calf, b.calf, a.swell, b.swell, a.cut, b.cut, a.bleed, b.bleed, a.rock, b.rock]]
	_recent.append(row)
	var score := _weight(kind, data)
	if score <= _best:
		return
	if _best < 0.0:
		_clips.append([])
	_best = score
	var start := _recent.size() - 1
	while start > 0 and e.t - float(_recent[start - 1][0]) <= 12.0:
		start -= 1
	_clips[-1] = [_round, _recent.slice(start)]


## O JSON do save não precisa das casas decimais de uma simulação de precisão dupla.
## Não arredonde os dados do motor em uso (o palco ao vivo ainda pode estar tocando).
func pack() -> Array:
	var clips := _clips.duplicate(true)
	for clip: Array in clips:
		var rows: Array = clip[1]
		for idx in rows.size():
			var r: Array = rows[idx]
			if idx == 0 or idx == rows.size() - 1:
				var vitals: Array = r[11]
				for i in vitals.size():
					vitals[i] = roundi(100.0 * float(vitals[i]))
			else:
				r.pop_back()
			for i: int in [0, 8, 9]:
				r[i] = roundi(float(r[i]) * 100.0)
			var data: Dictionary = r[10]
			for k: String in data:
				if data[k] is float:
					data[k] = snappedf(data[k], 0.001 if k in FINE else 0.01)
	return clips


static func unpack(clip: Array) -> Array:
	var beats: Array = []
	for r: Array in clip[1]:
		var b := {"r": int(clip[0]), "t": float(r[0]) * 0.01, "type": String(r[1]), "side": int(r[2]),
			"pos": String(r[3]), "g": String(r[4]), "top": int(r[5]), "cage": bool(r[6]), "dist": int(r[7]),
			"space": float(r[8]) * 0.01, "lane": float(r[9]) * 0.01}
		b.merge(r[10])
		if r.size() > 11:
			var v: Array = r[11]
			for i in VITALS.size():
				b[VITALS[i]] = [float(v[i * 2]) * 0.01, float(v[i * 2 + 1]) * 0.01]
		beats.append(b)
	return beats


## Peso do lance que fecha o recorte (o maior do round), com a mesma conta da gravação.
## Recortes de saves antigos podem não trazer todas as chaves do lance.
static func climax(clip: Array) -> float:
	if clip.size() < 2 or (clip[1] as Array).is_empty():
		return 0.0
	var last: Array = (clip[1] as Array).back()
	if last.size() < 11 or not last[10] is Dictionary:
		return 0.0
	var data := {"lock": false, "ok": false, "hit": false, "dmg": 0.0, "quality": 0.0}
	data.merge(last[10], true)
	return _weight(String(last[1]), data)


## O arquivo só lê lutas já gravadas. Não consulta a força atual dos atletas
## nem executa de novo a premiação de um card que pode ter sido reduzido.
static func playable(w: GameWorld, b: Bout) -> bool:
	return b != null and b.status == "feita" and not b.reel.is_empty() and w.event(b.event_id) != null \
		and w.fighter(b.a) != null and w.fighter(b.b) != null


static func event_order(w: GameWorld, ev: FightEvent, selected: Dictionary) -> Array:
	var ids := []
	for id: int in ev.bouts:
		if selected.has(id) and playable(w, w.bout(id)) and w.bout(id).event_id == ev.id:
			ids.append(id)
	return ids


## Motivo verificável mesmo quando o card é antigo. KD é contado a favor do atacante.
static func notable(b: Bout, ev: FightEvent) -> String:
	if b.id >= 0 and int(ev.report.get("fotn", -1)) == b.id:
		return I18n.t("Luta da noite")
	var r := b.result
	var stats: Array = r.get("stats", [])
	if stats.size() == 2:
		var a := int(stats[0].get("kd", 0))
		var d := int(stats[1].get("kd", 0))
		if a > 0 and d > 0:
			return I18n.t("Knockdowns dos dois lados")
		var winner := int(r.get("winner_id", -1))
		if winner >= 0 and ((winner == b.a and d > 0) or (winner == b.b and a > 0)):
			return I18n.t("Virada após knockdown")
		if a + d >= 2:
			return I18n.t("Vários knockdowns")
	if r.get("method") in ["KO", "TKO", "FIN"]:
		var seconds := float(r.get("time", -1))
		if int(r.get("round", 0)) == b.rounds and seconds >= 240.0:
			return I18n.t("Definição no último minuto")
		if int(r.get("round", 0)) == 1 and seconds >= 0.0 and seconds <= 60.0:
			return I18n.t("Definição no primeiro minuto")
	if r.get("method") == "DEC":
		var red := false
		var blue := false
		for card: Array in r.get("cards", []):
			if card.size() >= 2:
				red = red or int(card[0]) > int(card[1])
				blue = blue or int(card[1]) > int(card[0])
		if red and blue:
			return I18n.t("Decisão dividida")
	return ""
