extends RefCounted
## A entrevista do Combate e a marca do lance principal de uma luta. A entrevista é rara (a cada três
## semanas ou mais, com gente que o jogador conhece) e curta: três perguntas, cada uma sobre um fato da
## ficha pública, da agenda ou da súmula. Perguntas e respostas foram escritas inteiras em
## `data/world/entrevistas_combate.json`: [pergunta, resposta, frase que pode virar manchete]. Dentro delas,
## %o é o adversário, %n um número, %a a arma dele e {ele|ela} segue o adversário.

const Reel := preload("res://scripts/systems/fight_reel.gd")
const PATH := "res://data/world/entrevistas_combate.json"

static var _book: Dictionary = {}


static func book() -> Dictionary:
	if _book.is_empty():
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if data is Dictionary:
			_book = data
	return _book


## Uma linha da tabela que o site não usou há pouco (`site.falas` guarda as últimas respostas).
static func _row(w: GameWorld, f: Fighter, salt: String, rows: Array) -> Array:
	var used: Array = w.site.get("falas", [])
	var at0 := absi(hash([w.seed, w.week, f.id, salt]))
	for i in rows.size():
		var row: Array = rows[(at0 + i) % rows.size()]
		if not used.any(func(t: String) -> bool: return t.contains(String(row[2]).left(24)) or String(row[1]).left(24) == t.left(24)):
			return row
	return rows[at0 % rows.size()]


static func _line(row: Array, rival: Fighter, n: int = 0, arm: String = "") -> Dictionary:
	var put := func(t: String) -> String:
		return Pauta.g(rival, I18n.t(t)).replace("%o", rival.short_name()).replace("%n", str(n)).replace("%a", arm)
	return {"q": put.call(row[0]), "a": put.call(row[1]), "h": put.call(row[2])}


static func _spoken(voice: String, table: Dictionary) -> Array:
	var said: Array = table.get(voice, table["reserva"])
	return [table["q"], said[0], said[1]]


## A luta: a que acabou de passar ou a que vem.
static func _fight(w: GameWorld, f: Fighter, rival: Fighter, b: Bout) -> Dictionary:
	var voice := Persona.voice(f)
	if b.status == "feita":
		var after: Dictionary = book()["luta"]
		if int(b.press.get("fid", -1)) == f.id and String(b.press.get("tq", "")) != "":
			var row := _spoken(voice, after["microfone"])
			return {"q": String(row[0]) % String(b.press.tq).trim_suffix("."), "a": row[1], "h": row[2]}
		var won := int(b.result.get("winner_id", -1)) == f.id
		var tds := int(_stats(b, f.id).get("td", 0))
		var key := "empate"
		if int(b.result.get("winner_id", -1)) >= 0:
			match String(b.result.get("method", "DEC")):
				"KO", "TKO": key = "nocaute" if won else "apagou"
				"FIN": key = "finalizou" if won else "bateu"
				_: key = ("quedas" if tds >= 2 else "decisao") if won else "cartoes"
		return _line(_row(w, f, key, after[key]), rival, tds)
	var before: Dictionary = book()["antes"]
	var h := Rivalry.h2h(f, rival.id)
	var reach := f.reach_cm - rival.reach_cm
	var pick := ""
	if int(h[1]) > 0 and int(h[1]) >= int(h[0]):
		pick = "perdeu"
	elif int(h[0]) > 0:
		pick = "ganhou"
	elif b.short_notice == f.id:
		pick = "hora"
	elif b.title:
		pick = "cinturao"
	elif absi(reach) >= 8 and mini(f.reach_cm, rival.reach_cm) > 0:
		pick = "longo" if reach > 0 else "curto"
	if pick != "":
		return _line(_row(w, f, pick, before[pick]), rival, absi(reach))
	return _line(_spoken(voice, before["arma"]), rival, 0, Pauta.cap(String(Pauta.skills(rival, 1, true)[0])))


## O que mais pesa na carreira de hoje: a fase, se houver uma, ou o que o cartel e o ranking mostram.
static func _moment(w: GameWorld, f: Fighter, rival: Fighter) -> Dictionary:
	var k := Fase.kind(f)
	var asks: Dictionary = book()["fase"]
	if asks.has(k):
		var said := Pauta.g(f, Pauta.fresh(w, [f.id, "fala"], Pauta.TURN[k]))
		return {"q": I18n.t(String(asks[k])), "a": said, "h": said.get_slice(". ", 0).trim_suffix(".")}
	var r := w.rank_of(f)
	var age := w.age_of(f)
	var key := "geral"
	var n := 0
	if r == 0:
		key = "campeao"
	elif f.fights() == 0:
		key = "estreia"
	elif f.streak <= -2:
		key = "ruim"
		n = -f.streak
	elif r > 0 and r <= 5:
		key = "topo"
		n = r
	elif f.streak >= 3:
		key = "serie"
		n = f.streak
	elif f.streak < 0:
		key = "derrota"
	elif age >= 35:
		key = "veterano"
		n = age
	elif age <= 22:
		key = "jovem"
		n = age
	return _line(_row(w, f, key, book()["momento"][key]), rival, n)


## O jeito da pessoa, pelo traço dela.
static func _manner(w: GameWorld, f: Fighter, rival: Fighter) -> Dictionary:
	var table: Dictionary = book()["jeito"]
	var rows: Array = []
	for key: String in f.traits:
		rows.append_array(table.get(key, []))
	rows.append_array(table[""])
	return _line(_row(w, f, "jeito", rows), rival)


## Três perguntas: a luta, o momento da carreira e o jeito da pessoa. A manchete é uma das respostas.
static func interview(w: GameWorld, f: Fighter, b: Bout) -> Dictionary:
	var rival := w.fighter(b.other(f.id))
	var ev := w.event(b.event_id)
	var qa: Array = [_fight(w, f, rival, b), _moment(w, f, rival), _manner(w, f, rival)]
	var said := String(qa[absi(hash([w.seed, w.week, f.id, "manchete"])) % qa.size()].h)
	var title := I18n.t("“%s”, diz %s") % [said, f.display_name()]
	var lede := I18n.t("%s, de %s, fala depois da luta com %s %s.") % [f.short_name(), Pauta.rec(f), rival.short_name(), Pauta.at(ev.name)] if b.status == "feita" \
		else I18n.t("%s, de %s, enfrenta %s %s.") % [f.short_name(), Pauta.rec(f), rival.short_name(), Pauta.day(w, b.week)]
	if f.fights() == 0:
		lede = I18n.t("%s estreia contra %s %s.") % [f.short_name(), rival.short_name(), Pauta.day(w, b.week)]
	var body: Array = []
	if RealWorld.is_real(w) or RealWorld.is_real_fighter(f) or f.vida.has("liga_real"):
		body.append(I18n.t("Entrevista fictícia da carreira simulada."))
	var art := Combate._art("entrevista", 0.0, title, lede, body, [f.id, rival.id])
	art["qa"] = qa.map(func(it: Dictionary) -> Dictionary: return {"q": it.q, "a": it.a})
	art["by"] = "livia"
	return art


static func _stats(b: Bout, fid: int) -> Dictionary:
	var stats: Variant = b.result.get("stats")
	if not stats is Array or stats.size() != 2:
		return {}
	var row: Variant = stats[0 if fid == b.a else 1]
	return row if row is Dictionary else {}


## Escolhe um lance identificável nos recortes que existem. A fita é parcial,
## então o texto nunca presume o que houve entre dois recortes.
## A referência aponta para a ação na fita, sem copiar os dados do combate.
static func highlight(w: GameWorld, b: Bout) -> Dictionary:
	var best := {}
	var weight := -1.0
	for i in b.reel.size():
		var clip: Array = b.reel[i]
		if clip.size() < 2 or not clip[1] is Array:
			continue
		var invalid := func(row: Variant) -> bool:
			return not row is Array or row.size() < 11 or not row[10] is Dictionary or (row.size() > 11 and (not row[11] is Array or row[11].size() < Reel.VITALS.size() * 2))
		if clip[1].any(invalid):
			continue
		var sequence := Reel.unpack(clip)
		for j in sequence.size():
			var beat: Dictionary = sequence[j]
			var side := int(beat.side)
			if side not in [0, 1]:
				continue
			var action := ""
			var priority := 0.0
			match String(beat.type):
				"fin":
					if not beat.get("lock", false):
						continue
					var sub := Styles.sub(String(beat.get("sub", "")))
					action = I18n.t("encaixou %s %s") % [String(sub.get("art", "a")), String(sub.get("name", "finalização"))]
					priority = 7.0
				"escapa":
					action = I18n.t("escapou da tentativa de finalização")
					priority = 7.5
				"kd":
					action = I18n.t("conseguiu o knockdown com %s") % String(FightEngine.STRIKE_NAMES.get(beat.get("k", ""), I18n.t("um golpe")))
					priority = 6.0
				"queda":
					if not beat.get("ok", false):
						continue
					action = I18n.t("completou a queda junto à grade") if beat.cage else I18n.t("levou a luta para o chão")
					priority = 4.0
				"raspa":
					action = I18n.t("inverteu a posição no chão")
					priority = 5.0
				"gnp":
					if not beat.get("hit", false):
						continue
					action = I18n.t("acertou um golpe por cima, na luta de chão")
					priority = 2.0
				"golpe":
					if not beat.get("hit", false):
						continue
					action = I18n.t("acertou %s") % String(FightEngine.STRIKE_NAMES.get(beat.get("k", ""), I18n.t("um golpe")))
					if beat.get("ctr", false) and not action.contains(" na saída"):
						action += I18n.t(" no contragolpe")
					priority = 3.0
				_:
					continue
			if priority >= weight:
				var who := w.fighter(b.a if side == 0 else b.b)
				var text := I18n.t("Na gravação, aos %s do %dº round, %s %s.") % [Fmt.elapsed(float(beat.t)), int(beat.r), who.short_name(), action]
				best = {"text":text, "cue":[i, j, int(beat.r), int(beat.t), beat.type, side]}
				weight = priority
	return best
