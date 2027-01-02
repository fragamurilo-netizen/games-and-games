class_name Biography
extends RefCounted
## A biografia do atleta: a carreira inteira contada em capítulos, com as lutas marcantes, os momentos
## especiais, as vezes em que parecia que ia ser grande (e no que deu), as decepções, as voltas por
## cima, os rivais, a vida fora do octógono e o que fica.
##
## Só conta o que aconteceu. As lutas vêm do `CareerLog` (a carreira de verdade do atleta real, a de
## antes do jogo do fictício e tudo o que o jogador viu), a vida vem do `CareerLife`. Sobre atleta
## real, nada é inventado: a origem usa a história escrita no arquivo dele ou os dados conferidos.
##
## `of` devolve tudo pronto para a tela (`BiographyKit`) e guarda enquanto a carreira não muda. Não
## sorteia no mundo nem grava no save. Ver docs/BIOGRAFIA.md.

const Catalog := preload("res://scripts/systems/real_catalog.gd")
const KEEP := 24
const MAX_CHAPTERS := 9
const LONG_CHAPTER := 12

static var _cache := {}
static var _month := {} # idioma → a data que abre uma frase


## {key, title, lead, chapters, fights, moments, promise, letdowns, comebacks, rivals, life, legacy, source}
static func of(w: GameWorld, f: Fighter) -> Dictionary:
	if w == null or f == null:
		return {}
	var log := CareerLog.of(w, f)
	var key := "%d:%d:%d:%d:%d:%d:%s:%s:%s:%s" % [w.get_instance_id(), w.week, (log.rows as Array).size(), f.team_id, f.bout_id, int(f.retired), f.division, w.rank_of(f),
		f.display_name() + I18n.lang, Vida.log_of(f).size()]
	var hit: Dictionary = _cache.get(f.id, {})
	if String(hit.get("key", "")) == key:
		return hit.bio
	var bio := _build(w, f, log)
	if _cache.size() > KEEP:
		_cache.clear()
	_cache[f.id] = {"key": key, "bio": bio}
	return bio


static func _build(w: GameWorld, f: Fighter, log: Dictionary) -> Dictionary:
	var life := CareerLife.of(w, f)
	var p := BioProse.new(w, f)
	var arc := arc_of(w, f, log)
	var out := {"key": arc[0], "title": arc[1], "lead": _lead(w, f, log, p, arc), "chapters": _chapters(w, f, log, life, p), "fights": _fights(w, f, log, p),
		"moments": _moments(w, f, log, life, p), "promise": _promise(w, f, log, p), "letdowns": _letdowns(w, f, log, life, p), "comebacks": _comebacks(w, f, log, p),
		"rivals": _rivals(w, f, log, p), "life": life, "legacy": _legacy(w, f, log), "source": _source(f, log)}
	return _dress(out)


## Toda frase passa pela roupa do mundo (as marcas do mundo espelho).
static func _dress(v: Variant) -> Variant:
	if v is String:
		return BioProse.say(v)
	if v is Array:
		return (v as Array).map(func(x: Variant) -> Variant: return _dress(x))
	if v is Dictionary:
		var out := {}
		for k: Variant in v:
			out[k] = v[k] if String(k) in ["row", "key", "kind", "tone"] else _dress(v[k])
		return out
	return v


# --- O arco ------------------------------------------------------------------------------

## [chave, rótulo, frase]: onde a carreira está ou ficou.
static func arc_of(w: GameWorld, f: Fighter, log: Dictionary) -> Array:
	var she := f.is_female()
	var o := "a" if she else "o"
	var champ := BioProse.tx("campeã") if she else BioProse.tx("campeão")
	var rows: Array = log.rows
	var n := f.fights()
	var top := rows.filter(func(r: Dictionary) -> bool: return int(r.tier) >= 2)
	var belts := top.filter(func(r: Dictionary) -> bool: return r.belt in ["conquista", "reconquista"])
	var league := w.league_short()
	if int(w.champions.get(f.division, -1)) == f.id or w.champions.values().has(f.id):
		var held := int(f.title_defenses)
		return ["campeao", BioProse.tx("%s do %s", [BioProse.tx("Campeã") if she else BioProse.tx("Campeão"), league]), BioProse.tx("Tem o cinturão%s.", (BioProse.tx(" e já soma %s", CareerLog.count(held, BioProse.tx("defesa"), BioProse.tx("defesas"))) if held > 0 else BioProse.tx(" e ainda vai atrás da primeira defesa")))]
	if not belts.is_empty() or f.titles_won > 0:
		var years := PackedStringArray()
		for r: Dictionary in belts:
			if not str(int(r.date.year)) in years:
				years.append(str(int(r.date.year)))
		var divs := {}
		for r: Dictionary in belts:
			divs[r.div] = true
		var where := BioProse.tx(" em %s", CareerLog.list(Array(years))) if not years.is_empty() else ""
		if divs.size() >= 2:
			return ["duas", BioProse.tx("Dois cinturões na história"), BioProse.tx("Foi %s em duas categorias, com cinturões ganhos em %s.", [champ, CareerLog.list(Array(years))])]
		return ["ex", BioProse.tx("Ex-%s", champ), BioProse.tx("Foi %s do %s%s%s.", [champ, league, where,
			BioProse.tx(", com %s do cinturão", CareerLog.count(f.title_defenses, BioProse.tx("defesa"), BioProse.tx("defesas"))) if f.title_defenses > 0 else ""])]
	if not w.interim.is_empty() and w.interim.values().has(f.id):
		return ["interino", BioProse.tx("Cinturão interino"), BioProse.tx("Tem o cinturão interino e espera a unificação.")]
	var held_int := top.filter(func(r: Dictionary) -> bool: return r.belt == "interino")
	if not held_int.is_empty():
		return ["interino_ex", BioProse.tx("Teve o cinturão interino"), BioProse.tx("Ganhou o cinturão interino do %s em %d, contra %s, e nunca o unificou.", [league, int(held_int[0].date.year), held_int[0].name])]
	var shots := top.filter(func(r: Dictionary) -> bool: return r.belt in ["tenta", "interino_nao"])
	if not shots.is_empty():
		return ["quase", BioProse.tx("Chegou à disputa do cinturão"), BioProse.tx("Lutou %s pelo cinturão do %s e ainda não o ganhou.", [BioProse.tx("uma vez") if shots.size() == 1 else CareerLog.number(shots.size()) + BioProse.tx(" vezes"), league]) if not f.retired else
			BioProse.tx("Lutou %s pelo cinturão do %s e parou sem ele.", [BioProse.tx("uma vez") if shots.size() == 1 else CareerLog.number(shots.size()) + BioProse.tx(" vezes"), league])]
	if n == 0:
		return ["antes", BioProse.tx("Antes da estreia"), BioProse.tx("Ainda não estreou no profissional.")]
	if f.retired:
		return ["fim", BioProse.tx("Carreira encerrada"), BioProse.tx("Parou sem disputar o cinturão do %s.", league) if not top.is_empty() else BioProse.tx("Fez a carreira fora do %s.", league)]
	if int(f.record.l) == 0 and n >= 5 and int(f.record.get("d", 0)) == 0:
		return ["invicto", BioProse.tx("Invict%s", o), BioProse.tx("Ninguém %s venceu até aqui.", o)]
	if int(log.get("run", 0)) <= -3:
		return ["reconstrucao", BioProse.tx("Em reconstrução"), BioProse.tx("Vem de %s seguidas e precisa de uma vitória.", CareerLog.count(-int(log.run), BioProse.tx("derrota"), BioProse.tx("derrotas")))]
	if int(log.get("run", 0)) >= 4:
		return ["ascensao", BioProse.tx("Em ascensão"), BioProse.tx("Vem de %s seguidas.", CareerLog.count(int(log.run), BioProse.tx("vitória"), BioProse.tx("vitórias")))]
	if n >= 28 or w.age_of(f) >= 36:
		return ["veterano", BioProse.tx("Veteran%s", o), BioProse.tx("É um nome rodado, de quem já viu quase tudo.")]
	if n <= 6 and w.age_of(f) <= 24:
		return ["comeco", BioProse.tx("Começo de carreira"), BioProse.tx("Ainda está escrevendo os primeiros capítulos.")]
	if not top.is_empty():
		return ["elenco", BioProse.tx("Nome do %s", league), BioProse.tx("Busca lugar entre os primeiros dos %s.", BioProse.div_name(f.division))]
	return ["circuito", BioProse.tx("Nome do circuito"), BioProse.tx("Constrói o caminho fora do %s.", league)]


static func _lead(w: GameWorld, f: Fighter, log: Dictionary, p: BioProse, arc: Array) -> String:
	var rows: Array = log.rows
	var bits := PackedStringArray()
	var over := f.retired
	bits.append(BioProse.tx("%s lutou nos %s%s." if over else "%s luta nos %s%s.", [f.ring_name(), BioProse.div_name(f.division),
		"" if over or w.team(f.team_id) == null else BioProse.tx(" e treina na %s", BioProse.ext(w.team(f.team_id).name))]))
	var n := f.fights()
	if n == 1:
		var one := "Fez uma luta no profissional e venceu." if int(f.record.w) == 1 else ("Fez uma luta no profissional e perdeu." if int(f.record.l) == 1 else "Fez uma luta no profissional e empatou.")
		bits.append(BioProse.tx(one))
	elif n > 1:
		var parts: Array = []
		var ko := int(f.record.ko_w)
		var sub := int(f.record.sub_w)
		if ko > 0:
			parts.append(BioProse.tx("%s por nocaute", CareerLog.number(ko)))
		if sub > 0:
			parts.append(BioProse.tx("%s por finalização", CareerLog.number(sub)))
		var years := ""
		if bool(log.whole) and rows.size() >= 2:
			var gap := int((rows.back() if over else {"week": w.week}).week) - int(rows[0].week)
			years = BioProse.tx(" em %s", CareerLog.span(gap)) if gap >= 52 else ""
		bits.append("%s %s%s: %s%s%s%s." % [BioProse.tx("Foram") if over else BioProse.tx("São"), CareerLog.count(n, BioProse.tx("luta"), BioProse.tx("lutas")), years,
			CareerLog.count(int(f.record.w), BioProse.tx("vitória"), BioProse.tx("vitórias")), " (%s)" % CareerLog.list(parts) if not parts.is_empty() else "",
			(", " if int(f.record.get("d", 0)) > 0 else BioProse.tx(" e ")) + (CareerLog.count(int(f.record.l), BioProse.tx("derrota"), BioProse.tx("derrotas")) if int(f.record.l) > 0 else BioProse.tx("nenhuma derrota")),
			BioProse.tx(" e %s", CareerLog.count(int(f.record.d), BioProse.tx("empate"), BioProse.tx("empates"), false)) if int(f.record.get("d", 0)) > 0 else ""])
	bits.append(String(arc[2]))
	# A estreia abre a história, mas não é a noite mais importante de quem fez carreira.
	var wins := rows.filter(func(r: Dictionary) -> bool: return r.res == "V" and int(r.i) > 0)
	if wins.size() >= 3:
		wins.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.score) > float(b.score))
		var best: Dictionary = wins[0]
		if float(best.score) >= 5.0:
			var place := p.at_event(best, false)
			bits.append(BioProse.tx("A noite mais importante foi em %s%s, contra %s.", [BioProse.month_of(best.date), ", " + place if place != "" else "", best.name]))
	return " ".join(bits)


# --- Capítulos ---------------------------------------------------------------------------

## [{kind, title, years, rec, text: [parágrafos], rows, tone}]
static func _chapters(w: GameWorld, f: Fighter, log: Dictionary, life: Array, p: BioProse) -> Array:
	var out: Array = [_origin(w, f, log, p)]
	var rows: Array = log.rows
	var cuts := _cuts(rows, log)
	var titles := {}
	for i in cuts.size():
		var a := int(cuts[i][0])
		var b := int(cuts[i + 1][0]) if i + 1 < cuts.size() else rows.size()
		var part := rows.slice(a, b)
		# O que veio depois da última luta fica para o capítulo de hoje.
		var until := int((rows[b] as Dictionary).week) if b < rows.size() else int(rows.back().week) + 1
		var from := int((rows[a] as Dictionary).week) if i > 0 else -999999
		var side := life.filter(func(e: Dictionary) -> bool: return int(e.week) >= from and int(e.week) < until and int(e.week) <= w.week and e.kind != "fim")
		out.append(_chapter(w, f, log, p, String(cuts[i][1]), part, side, rows, a, titles, b >= rows.size()))
	out.append(_today(w, f, log, life, p))
	return out.filter(func(c: Dictionary) -> bool: return not (c.text as Array).is_empty())


## Onde um capítulo acaba e o outro começa: [[índice da luta, tipo], ...].
static func _cuts(rows: Array, log: Dictionary) -> Array:
	if rows.is_empty():
		return []
	var found: Array = []
	var once := {}
	var add := func(i: int, kind: String, weight: float) -> void: found.append([i, kind, weight])
	var league := -1
	for i in rows.size():
		var r: Dictionary = rows[i]
		var top := int(r.tier) >= 2
		if i == 0:
			continue
		if top and league < 0:
			league = i
			add.call(i, "liga", 90.0)
		elif top and int(rows[i - 1].tier) < 2 and rows.slice(maxi(0, i - 3), i).all(func(b: Dictionary) -> bool: return int(b.tier) < 2):
			add.call(i, "retorno", 60.0)
		elif not top and int(rows[i - 1].tier) >= 2 and rows.slice(i, i + 2).all(func(b: Dictionary) -> bool: return int(b.tier) < 2):
			add.call(i, "saida", 65.0)
		match String(r.belt):
			"tenta", "interino_nao":
				if top and not once.has("chance") and not once.has("topo"):
					once["chance"] = true
					add.call(i, "chance", 45.0)
			"conquista":
				if top:
					add.call(i, "outra" if bool(r.get("second", false)) else "topo", 95.0 if not bool(r.get("second", false)) else 85.0)
					once["topo"] = true
				elif not once.has("regional"):
					once["regional"] = true
					add.call(i, "regional", 42.0)
			"reconquista":
				if top:
					add.call(i, "reconquista", 88.0)
			"perde":
				if top:
					add.call(i, "queda", 80.0)
		if not top and String(r.org) != "" and not once.has("casa") and String(r.org) != String(rows[0].org) and not String(r.org).contains("Contender"):
			if rows.slice(i).filter(func(b: Dictionary) -> bool: return b.org == r.org).size() >= 5 and not rows.slice(0, i).any(func(b: Dictionary) -> bool: return b.org == r.org):
				once["casa"] = true
				add.call(i, "casa", 52.0)
		if int(r.run1) == -3:
			add.call(i - 2, "ma_fase", 58.0)
		if r.res == "V" and int(r.run0) <= -3:
			add.call(i, "reacao", 55.0)
		if int(r.gap) >= CareerLog.LAYOFF:
			add.call(i, "parada", 70.0 if int(r.gap) >= 104 else 48.0)
	found.sort_custom(func(a: Array, b: Array) -> bool: return float(a[2]) > float(b[2]) if a[2] != b[2] else int(a[0]) < int(b[0]))
	var most := clampi(1 + floori(rows.size() / 4.0), 1, MAX_CHAPTERS)
	var cuts: Array = [[0, "estreia"]]
	for c: Array in found:
		if cuts.size() >= most:
			break
		var room := 2 if float(c[2]) >= 80.0 else 3
		if int(c[0]) >= mini(2, room) and cuts.all(func(k: Array) -> bool: return absi(int(k[0]) - int(c[0])) >= (room if int(k[0]) > 0 else 2)):
			cuts.append([int(c[0]), String(c[1])])
	cuts.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) < int(b[0]))
	# Trecho comprido demais vira dois, na virada de ano mais perto do meio.
	var i := 0
	while i < cuts.size() and cuts.size() < MAX_CHAPTERS + 2:
		var a := int(cuts[i][0])
		var b := int(cuts[i + 1][0]) if i + 1 < cuts.size() else rows.size()
		if b - a <= LONG_CHAPTER:
			i += 1
			continue
		var mid := floori((a + b) / 2.0)
		for d in 4:
			for at: int in [mid + d, mid - d]:
				if int(rows[at].date.year) != int(rows[at - 1].date.year):
					mid = at
					d = 9
					break
			if int(rows[mid].date.year) != int(rows[mid - 1].date.year):
				break
		cuts.insert(i + 1, [mid, "estrada"])
	return cuts


static func _title(kind: String, part: Array, f: Fighter, w: GameWorld, p: BioProse, used: Dictionary) -> String:
	var she := f.is_female()
	var wins := part.filter(func(r: Dictionary) -> bool: return r.res == "V").size()
	var falls := part.filter(func(r: Dictionary) -> bool: return r.res == "D").size()
	var league := w.league_short()
	var pool: Array = []
	match kind:
		"estreia":
			if wins >= 5 and falls == 0:
				pool = [BioProse.tx("Um começo sem derrotas"), BioProse.tx("Ninguém segurava")]
			elif falls > wins:
				pool = [BioProse.tx("Um começo difícil")]
			else:
				pool = [BioProse.tx("Os primeiros passos"), BioProse.tx("O começo no profissional"), BioProse.tx("As primeiras lutas")]
		"liga":
			pool = [BioProse.tx("A chegada ao %s", league)]
		"retorno":
			pool = [BioProse.tx("De volta ao %s", league)]
		"saida":
			pool = [BioProse.tx("Depois do %s", league), BioProse.tx("Fora do %s", league)]
		"chance":
			pool = [BioProse.tx("A primeira chance pelo cinturão")]
		"regional":
			pool = [BioProse.tx("O primeiro cinturão")]
		"topo":
			pool = [BioProse.tx("%s do %s", [BioProse.tx("Campeã") if she else BioProse.tx("Campeão"), league]), BioProse.tx("O cinturão")]
		"outra":
			pool = [BioProse.tx("Outra categoria, outro cinturão")]
		"reconquista":
			pool = [BioProse.tx("O cinturão de volta"), BioProse.tx("De novo no topo")]
		"queda":
			pool = [BioProse.tx("Sem o cinturão"), BioProse.tx("O fim do reinado")]
		"ma_fase":
			pool = [BioProse.tx("A fase difícil"), BioProse.tx("Quando as derrotas se juntaram"), BioProse.tx("A maré virou")]
		"reacao":
			pool = [BioProse.tx("A reação"), BioProse.tx("De volta às vitórias")]
		"casa":
			pool = [BioProse.tx("Os anos de %s", part[0].org), BioProse.tx("A casa nova: %s", part[0].org)]
		"parada":
			pool = [BioProse.tx("Depois da pausa"), BioProse.tx("O retorno depois de tanto tempo")]
	if pool.is_empty():
		if wins >= 4 and falls <= 1:
			pool = [BioProse.tx("Embalo"), BioProse.tx("A melhor fase"), BioProse.tx("Uma vitória atrás da outra")]
		elif falls > wins:
			pool = [BioProse.tx("Tempo de derrotas"), BioProse.tx("Contra a maré")]
		elif wins - falls >= 3:
			pool = [BioProse.tx("Mais vitórias que tropeços"), BioProse.tx("Firme no caminho")]
		else:
			pool = [BioProse.tx("Altos e baixos"), BioProse.tx("A estrada"), BioProse.tx("Uma vitória aqui, uma derrota ali")]
	for i in pool.size():
		var t := p.pick("tit" + kind + str(pool.size()), pool)
		if not used.has(t):
			used[t] = 1
			return t
	used[pool[0]] = int(used.get(pool[0], 1)) + 1
	return "%s (%s)" % [pool[0], int(part[0].date.year)]


static func _chapter(w: GameWorld, f: Fighter, log: Dictionary, p: BioProse, kind: String, part: Array, side: Array, rows: Array, at: int, used: Dictionary, final_one: bool) -> Dictionary:
	var first: Dictionary = part[0]
	var last: Dictionary = part.back()
	var count_of := func(res: String) -> int: return part.filter(func(r: Dictionary) -> bool: return r.res == res).size()
	var win: int = count_of.call("V")
	var lose: int = count_of.call("D")
	var draw: int = count_of.call("E")
	var out := {"kind": kind, "title": _title(kind, part, f, w, p, used), "rec": CareerLog.rec(win, lose, draw), "text": [], "rows": part,
		"years": str(int(first.date.year)) if int(first.date.year) == int(last.date.year) else BioProse.tx("%d a %d", [int(first.date.year), int(last.date.year)]),
		"tone": "gold" if kind in ["topo", "outra", "reconquista", "regional"] else ("bad" if kind in ["ma_fase", "queda"] else ("good" if kind in ["liga", "reacao", "retorno"] else ""))}
	# As lutas com frase própria: a primeira, as de cinturão que mudaram algo e as mais importantes.
	var limit := clampi(ceili(part.size() * 0.45), 1, 6)
	var by_score := part.slice(1)
	by_score.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.score) > float(b.score))
	var key := {int(first.i): true}
	for r: Dictionary in by_score:
		if key.size() >= limit and not (r.belt in ["conquista", "reconquista", "perde", "tenta", "interino"] and int(r.tier) >= 2):
			continue
		if float(r.score) >= 2.0 or key.size() < 2:
			key[int(r.i)] = true
	var notes := side.duplicate()
	notes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.weight) > float(b.weight))
	notes = notes.slice(0, 5).filter(func(e: Dictionary) -> bool: return float(e.weight) >= 4.0)
	notes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.week) < int(b.week))
	var paras: Array = []
	var now := PackedStringArray()
	var skip: Array = []
	var opening := _opening(w, f, log, p, kind, first, part, rows, at, skip)
	while not notes.is_empty() and int(notes[0].week) < int(first.week):
		now.append(BioProse.dated(int(notes[0].week), _note(notes.pop_front())))
	if opening != "":
		now.append(opening)
	var from := {}
	var places := {first.org: true} if kind == "casa" else {}
	var buffer: Array = []
	for r: Dictionary in part:
		# O que aconteceu fora do octógono antes desta luta.
		var moved := ""
		while not notes.is_empty() and (int(notes[0].week) < int(r.week) or (int(notes[0].week) == int(r.week) and notes[0].kind == "peso")):
			var e: Dictionary = notes.pop_front()
			if int(e.week) == int(r.week) and key.has(int(r.i)) and r != first:
				moved = BioProse.tx("já nos %s, ", BioProse.div_name(String(e.div)))
				continue
			if not buffer.is_empty():
				now.append(p.rest(buffer, true))
				buffer = []
			now.append(BioProse.dated(int(e.week), _note(e)))
			from = {}
		# Saiu da liga ou voltou a ela no meio do capítulo.
		if r != first and int(r.i) > 0 and (int(r.tier) >= 2) != (int(rows[int(r.i) - 1].tier) >= 2) and _left(rows, int(r.i)):
			if not buffer.is_empty():
				now.append(p.rest(buffer, not from.is_empty()))
				buffer = []
			from = {}
			now.append(BioProse.tx("Em %s já estava fora do %s.", [BioProse.month_of(r.date), w.league_short()]) if int(r.tier) < 2 else BioProse.tx("Em %s voltou ao %s.", [BioProse.month_of(r.date), w.league_short()]))
			from = r
		if not key.has(int(r.i)):
			buffer.append(r)
			continue
		if not buffer.is_empty():
			now.append(p.rest(buffer, not from.is_empty()))
			if buffer.size() > 1:
				from = buffer.back()
			buffer = []
		var opened := r == first
		var lead := "" if opened and opening != "" else p.since(from, r)
		if opened and kind == "estreia" and bool(log.whole):
			lead = BioProse.tx("Na estreia, ")
		elif opened and kind == "liga":
			lead = BioProse.tx("Na primeira luta lá, ")
		if moved != "":
			lead = BioProse.tx("Em %s, %s", [BioProse.month_of(r.date), moved])
		var told := skip.duplicate() if opened else []
		if lead.contains(BioProse.tx("sem lutar")):
			told.append("parada")
		if int(r.secs) <= 60:
			told.append("relampago")
		# O evento de fora da liga aparece uma vez por organização no capítulo.
		var shown := p.in_league(r) or not places.has(r.org)
		places[r.org] = true
		now.append(p.fight(r, lead, shown))
		var extra := BioProse.facts(r, 2 if float(r.score) >= 14.0 else 1, 4.5, told)
		if extra != "":
			now.append(extra)
		from = r
		if now.size() >= 5:
			paras.append(" ".join(now))
			now = PackedStringArray()
	if not buffer.is_empty():
		now.append(p.rest(buffer))
	for e: Dictionary in notes:
		now.append(BioProse.dated(int(e.week), _note(e)))
	if part.size() >= 3 and not final_one and bool(log.whole):
		now.append(_closing(p, last))
	if not now.is_empty():
		if now.size() == 1 and not paras.is_empty():
			paras[-1] = String(paras[-1]) + " " + now[0]
		else:
			paras.append(" ".join(now))
	out.text = _months(paras)
	return out


## A mesma data duas vezes seguidas vira "No mesmo mês".
static func _months(paras: Array) -> Array:
	if not _month.has(I18n.lang):
		_month[I18n.lang] = RegEx.create_from_string({"en": "In ([A-Z][a-z]+ \\d{4}), ", "es": "En ([a-z]+ de \\d{4}), "}.get(I18n.lang, "Em ([a-zç]+ de \\d{4}), "))
	var before := ""
	var out: Array = []
	for t: String in paras:
		var made := ""
		var at := 0
		for m: RegExMatch in (_month[I18n.lang] as RegEx).search_all(t):
			made += t.substr(at, m.get_start() - at) + (BioProse.tx("No mesmo mês, ") if m.get_string(1) == before else m.get_string())
			at = m.get_end()
			before = m.get_string(1)
		out.append(made + t.substr(at))
	return out


## Lutar fora da liga entre duas lutas por ela, em menos de um ano, não é sair e voltar (era comum nos
## primeiros anos): só conta como saída quando ficou mais tempo longe ou não voltou.
static func _left(rows: Array, i: int) -> bool:
	var a := i - 1
	while a >= 0 and int(rows[a].tier) < 2:
		a -= 1
	var b := i
	while b < rows.size() and int(rows[b].tier) < 2:
		b += 1
	return a < 0 or b >= rows.size() or int(rows[b].week) - int(rows[a].week) > 60


static func _note(e: Dictionary) -> String:
	return String(e.told) if e.has("told") else String(e.text)


static func _closing(p: BioProse, last: Dictionary) -> String:
	var rec := CareerLog.rec(int(last.w1), int(last.l1), int(last.d1))
	var run := int(last.run1)
	var tail := ""
	if run >= 3:
		tail = BioProse.tx(", com %s seguidas", CareerLog.count(run, BioProse.tx("vitória"), BioProse.tx("vitórias")))
	elif run <= -2:
		tail = BioProse.tx(", com %s seguidas", CareerLog.count(-run, BioProse.tx("derrota"), BioProse.tx("derrotas")))
	return p.pick("fecho", [BioProse.tx("O cartel chegou a %s%s."), BioProse.tx("Saiu dessa fase com %s no cartel%s."), BioProse.tx("Àquela altura, tinha %s%s.")]) % [rec, tail]


## A frase que abre o capítulo. O que ela já conta entra em `skip`, para a luta não repetir.
static func _opening(w: GameWorld, f: Fighter, log: Dictionary, p: BioProse, kind: String, first: Dictionary, part: Array, rows: Array, at: int, skip: Array) -> String:
	var league := w.league_short()
	var rec := CareerLog.rec(int(first.w0), int(first.l0), int(first.d0))
	var when := BioProse.month_of(first.date)
	var run := int(first.run0)
	match kind:
		"estreia":
			if not bool(log.whole):
				return BioProse.tx("As lutas documentadas começam em %s, quando tinha %d anos.", [when, int(first.age)])
			if int(first.tier) >= 2:
				return BioProse.tx("Estreou no profissional direto no %s, em %s, aos %d anos.", [league, when, int(first.age)])
			return BioProse.tx("Estreou no profissional em %s, aos %d anos.", [when, int(first.age)])
		"liga":
			var form := ""
			if run >= 3:
				form = BioProse.tx(" e %s seguidas", CareerLog.count(run, BioProse.tx("vitória"), BioProse.tx("vitórias")))
			return BioProse.tx("A chegada ao %s veio em %s, aos %d anos%s.", [league, when, int(first.age), BioProse.tx(", com cartel de %s%s", [rec, form]) if bool(log.whole) else ""])
		"retorno":
			var back := 0
			for i in range(at - 1, -1, -1):
				if int(rows[i].tier) >= 2:
					back = int(first.week) - int(rows[i].week)
					break
			skip.append("parada")
			return BioProse.tx("Em %s, voltou ao %s, %s depois da última luta por lá.", [when, league, CareerLog.span(back)])
		"saida":
			var there := rows.slice(0, at).filter(func(r: Dictionary) -> bool: return int(r.tier) >= 2)
			var v := there.filter(func(r: Dictionary) -> bool: return r.res == "V").size()
			var d := there.filter(func(r: Dictionary) -> bool: return r.res == "D").size()
			return BioProse.tx("Saiu do %s com %s em %s por lá e seguiu a carreira em outras organizações a partir de %s.", [league, CareerLog.rec(v, d), CareerLog.count(there.size(), BioProse.tx("luta"), BioProse.tx("lutas")), when])
		"chance":
			if run >= 2:
				skip.append("serie")
				return BioProse.tx("%s seguidas abriram a porta: em %s, veio a primeira luta pelo cinturão.", [BioProse._cap(CareerLog.count(run, BioProse.tx("vitória"), BioProse.tx("vitórias"))), when])
			return BioProse.tx("Em %s, aos %d anos, veio a primeira luta pelo cinturão.", [when, int(first.age)])
		"topo":
			skip.append("seguidas")
			if int(log.failed) > 0 and rows.slice(0, at).any(func(r: Dictionary) -> bool: return r.belt == "tenta"):
				return BioProse.tx("Em %s, aos %d anos, teve outra chance pelo cinturão.", [when, int(first.age)])
			return BioProse.tx("Em %s, aos %d anos%s, chegou a noite do cinturão.", [when, int(first.age), BioProse.tx(" e com %s seguidas", CareerLog.count(run, BioProse.tx("vitória"), BioProse.tx("vitórias"))) if run >= 3 else ""])
		"outra":
			return BioProse.tx("Em %s, foi atrás de mais um cinturão%s.", [when, BioProse.tx(", agora nos %s", BioProse.div_name(String(first.div))) if String(first.div) != "" else ""])
		"reconquista":
			for i in range(at - 1, -1, -1):
				if String(rows[i].belt) == "perde":
					return BioProse.tx("A chance de recuperar o cinturão veio em %s, %s depois de perdê-lo.", [when, CareerLog.span(int(first.week) - int(rows[i].week))])
			return BioProse.tx("Em %s, voltou a lutar pelo cinturão que já tinha sido %s.", [when, BioProse.tx("dela") if f.is_female() else BioProse.tx("dele")])
		"queda":
			skip.append("serie")
			for i in range(at - 1, -1, -1):
				if String(rows[i].belt) in ["conquista", "reconquista"]:
					return BioProse.tx("O reinado durou %s e acabou em %s.", [CareerLog.span(int(first.week) - int(rows[i].week)), when])
			return BioProse.tx("O reinado acabou em %s.", when)
		"ma_fase":
			var n := 0
			for r: Dictionary in rows.slice(at):
				if r.res == "V" or r.res == "E":
					break
				n += int(r.res == "D")
			return BioProse.tx("A partir de %s os resultados pararam de vir: foram %s seguidas.", [when, CareerLog.count(n, BioProse.tx("derrota"), BioProse.tx("derrotas"))])
		"reacao":
			skip.append("derrotas")
			return BioProse.tx("Com %s seguidas nas costas, %s precisava de uma vitória. Ela veio em %s.", [CareerLog.count(-run, BioProse.tx("derrota"), BioProse.tx("derrotas")), f.short_name(), when])
		"parada":
			skip.append("parada")
			return BioProse.tx("Passou %s sem lutar. A volta veio em %s, aos %d anos.", [CareerLog.span(int(first.gap)), when, int(first.age)])
		"casa":
			var stay := rows.slice(at).filter(func(r: Dictionary) -> bool: return r.org == first.org).size()
			return BioProse.tx("Em %s passou a lutar no %s, onde faria %s.", [when, first.org, CareerLog.count(stay, BioProse.tx("luta"), BioProse.tx("lutas"))])
		"regional":
			return BioProse.tx("Em %s, lutou pelo primeiro cinturão da carreira.", when)
	var v2 := part.filter(func(r: Dictionary) -> bool: return r.res == "V").size()
	var d2 := part.filter(func(r: Dictionary) -> bool: return r.res == "D").size()
	if d2 == 0 and v2 == part.size():
		return BioProse.tx("De %s em diante foram %s e nenhuma derrota.", [when, CareerLog.count(v2, BioProse.tx("vitória"), BioProse.tx("vitórias"))])
	var ties := part.filter(func(r: Dictionary) -> bool: return r.res == "E").size()
	var sum: Array = [CareerLog.count(v2, BioProse.tx("vitória"), BioProse.tx("vitórias")), CareerLog.count(d2, BioProse.tx("derrota"), BioProse.tx("derrotas"))]
	if ties > 0:
		sum.append(CareerLog.count(ties, BioProse.tx("empate"), BioProse.tx("empates"), false))
	return p.pick("estrada", [BioProse.tx("De %s em diante foram %s: %s."), BioProse.tx("A partir de %s vieram %s, com %s.")]) % [when, CareerLog.count(part.size(), BioProse.tx("luta"), BioProse.tx("lutas")), CareerLog.list(sum)]


## De onde veio. Atleta real: a história escrita ou só o que está conferido.
static func _origin(w: GameWorld, f: Fighter, log: Dictionary, p: BioProse) -> Dictionary:
	var text: Array = []
	var real := bool(log.real)
	var birth := Trivia.birth(w, f)
	var out := {"kind": "origem", "title": p.pick("origem", [BioProse.tx("Origem"), BioProse.tx("De onde veio")]), "years": str(f.birth_year), "rec": "", "rows": [], "tone": "", "text": text}
	if real:
		var told: Array = RealWorld.bio_of(f)
		if told.is_empty():
			told = History.bio(w, f)
		var city := String(Trivia.sheet(f).get("cidade", RealWorld.entry_of(f).get("cidade", "")))
		var spots := city.split(", ")
		if spots.size() >= 2:
			spots.remove_at(spots.size() - 1)
			city = ", ".join(spots).replace("State of ", "")
		if city.length() <= 3:
			city = ""
		var on_day := BioProse.told() and not birth.is_empty()
		var born := BioProse.tx("%s nasceu em %s (dia)" if on_day else "%s nasceu em %s", [f.display_name(), BioProse.day_text({"day": birth[2], "month": birth[1], "year": birth[0]}) if not birth.is_empty() else str(f.birth_year)])
		text.append(BioProse.tx("%s. É %s%s. Estilo de base: %s.", [born, DataDB.nation_adj(f.nation, f.is_female()), BioProse.tx(", de %s", city) if city != "" else "", _low(BioProse.ext(Styles.describe(f)))]))
		if not told.is_empty():
			text.append(_whole(told))
		var known := Catalog.story(w, f).filter(func(t: String) -> bool: return not told.has(t))
		if not known.is_empty():
			text.append(_whole(known))
		var facts := Trivia.written(w, f)
		if not facts.is_empty():
			text.append(_whole(facts))
		return out
	text.append(_whole(Bio.lines(w, f)))
	var am := int(f.amateur.get("w", 0)) + int(f.amateur.get("l", 0))
	if am > 0:
		var a := int(f.amateur.get("w", 0))
		var b := int(f.amateur.get("l", 0))
		var line := BioProse.tx("No MMA amador fez %s, com %s.", [CareerLog.count(am, BioProse.tx("luta"), BioProse.tx("lutas")), BioProse.tx("%s e %s", [CareerLog.count(a, BioProse.tx("vitória"), BioProse.tx("vitórias")), CareerLog.count(b, BioProse.tx("derrota"), BioProse.tx("derrotas")) if b > 0 else BioProse.tx("nenhuma derrota")])])
		if b == 0 and a >= 4:
			line = BioProse.tx("No MMA amador ganhou as %s lutas que fez.", CareerLog.number(a))
		text.append(line)
	return out


static func _whole(lines: Array) -> String:
	return " ".join(PackedStringArray(lines.map(func(t: String) -> String: return BioProse.ext(t))))


static func _low(t: String) -> String:
	return t if t.length() > 1 and t[1] == t[1].to_upper() and t[1] != t[1].to_lower() else t.substr(0, 1).to_lower() + t.substr(1)


## O último capítulo: como está hoje ou como terminou.
static func _today(w: GameWorld, f: Fighter, log: Dictionary, life: Array, p: BioProse) -> Dictionary:
	var rows: Array = log.rows
	var she := f.is_female()
	var o := "a" if she else "o"
	var out := {"kind": "hoje", "title": BioProse.tx("Hoje"), "years": str(w.year()), "rec": "", "rows": [], "tone": "", "text": []}
	var bits := PackedStringArray()
	var last: Dictionary = rows.back() if not rows.is_empty() else {}
	if f.retired:
		out.kind = "fim"
		out.title = p.pick("adeus", [BioProse.tx("A despedida"), BioProse.tx("O fim da carreira")])
		if not last.is_empty():
			out.years = str(int(last.date.year))
			bits.append(BioProse.tx("A última luta foi em %s, aos %d anos, contra %s%s: %s%s.", [BioProse.month_of(last.date), int(last.age), last.name,
				", " + p.at_event(last, false) if p.at_event(last, false) != "" else "", {"V": BioProse.tx("vitória"), "D": BioProse.tx("derrota"), "E": BioProse.tx("empate")}.get(String(last.res), BioProse.tx("sem resultado")),
				" " + BioProse._judges(last) if String(last.kind) == "dec" else (BioProse.tx(" por ") + {"ko": BioProse.tx("nocaute"), "sub": BioProse.tx("finalização"), "med": BioProse.tx("interrupção"), "dq": BioProse.tx("desclassificação")}.get(String(last.kind), BioProse.tx("decisão")) if last.res in ["V", "D"] else "")]))
		for e: Dictionary in life:
			if e.kind == "fim":
				bits.append(String(e.text))
				out.years = str(int(GameWorld.date_of(int(e.week)).year))
		if bits.size() < 2 and f.fights() > 0:
			bits.append(BioProse.tx("O cartel ficou em %s.", CareerLog.record_of(f)))
		var later := _lately(life, last, w)
		out.text = [" ".join(bits)] + ([later] if later != "" else [])
		return out
	var age := w.age_of(f)
	var run := int(log.get("run", 0))
	var form := ""
	if run >= 2:
		form = BioProse.tx(" e vem de %s seguidas", CareerLog.count(run, BioProse.tx("vitória"), BioProse.tx("vitórias")))
	elif run <= -2:
		form = BioProse.tx(" e vem de %s seguidas", CareerLog.count(-run, BioProse.tx("derrota"), BioProse.tx("derrotas")))
	elif not last.is_empty():
		form = BioProse.tx(" e vem de %s", {"V": BioProse.tx("vitória"), "D": BioProse.tx("derrota"), "E": BioProse.tx("empate")}.get(String(last.res), BioProse.tx("uma luta sem resultado")))
	if f.fights() == 0:
		bits.append(BioProse.tx("Aos %d anos, ainda não estreou no profissional.", age))
	else:
		bits.append(BioProse.tx("Aos %d anos, tem cartel de %s%s.", [age, CareerLog.record_of(f), form]))
	var rank := w.rank_of(f)
	var div := BioProse.div_name(f.division)
	if rank == 0:
		bits.append(BioProse.tx("É %s dos %s.", [BioProse.tx("a campeã") if she else BioProse.tx("o campeão"), div]))
	elif rank > 0 and rank <= 15:
		bits.append(BioProse.tx("Está em %dº no ranking dos %s.", [rank, div]))
	elif w.is_interim(f):
		bits.append(BioProse.tx("Tem o cinturão interino dos %s.", div))
	elif int(last.get("tier", 0)) >= 2:
		bits.append(BioProse.tx("Está fora do ranking dos %s.", div))
	var t := w.team(f.team_id)
	if t != null and f.team_since >= 0:
		var mine := rows.filter(func(r: Dictionary) -> bool: return int(r.week) >= f.team_since)
		var v := mine.filter(func(r: Dictionary) -> bool: return r.res == "V").size()
		var d := mine.filter(func(r: Dictionary) -> bool: return r.res == "D").size()
		bits.append(BioProse.tx("Está na %s desde %s%s.", [BioProse.ext(t.name), BioProse.month_of(GameWorld.date_of(f.team_since)), BioProse.tx(", com %s em %s", [CareerLog.rec(v, d), CareerLog.count(mine.size(), BioProse.tx("luta"), BioProse.tx("lutas"))]) if not mine.is_empty() else ""]))
	if not f.injury.is_empty():
		bits.append(BioProse.tx("Neste momento está parad%s por lesão: %s.", [o, _low(BioProse.ext(String(f.injury.get("name", ""))))]))
	elif int(f.dope.get("left", 0)) > 0:
		bits.append(BioProse.tx("Cumpre suspensão do antidoping."))
	var b := w.bout(f.bout_id)
	if b != null and b.status == "marcada":
		var ev := w.event(b.event_id)
		var rival := w.fighter(b.other(f.id))
		if rival != null:
			bits.append(BioProse.tx("A próxima luta é contra %s, em %s%s%s.", [rival.display_name(), BioProse.month_of(GameWorld.date_of(b.week)), " (%s)" % ev.name if ev != null else "", BioProse.tx(", valendo o cinturão") if b.title else ""]))
	elif not last.is_empty() and w.week - int(last.week) >= CareerLog.LAYOFF:
		bits.append(BioProse.tx("Não luta há %s.", CareerLog.span(w.week - int(last.week))))
	if rank > 0 and rank <= 5 and b == null:
		bits.append(BioProse.tx("O cinturão está perto."))
	var since := _lately(life, last, w)
	out.text = ([since] if since != "" else []) + [" ".join(bits)]
	return out


## O que aconteceu fora do octógono depois da última luta.
static func _lately(life: Array, last: Dictionary, w: GameWorld) -> String:
	var from := int(last.get("week", -999999))
	var list := life.filter(func(e: Dictionary) -> bool: return int(e.week) > from and int(e.week) <= w.week and e.kind != "fim" and float(e.weight) >= 4.0)
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.weight) > float(b.weight))
	list = list.slice(0, 6)
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.week) < int(b.week))
	return " ".join(PackedStringArray(list.map(func(e: Dictionary) -> String: return BioProse.dated(int(e.week), _note(e)))))


# --- Lutas marcantes ----------------------------------------------------------------------

## O nome da noite: por que a luta está aqui.
static func tag_of(r: Dictionary, league: String) -> String:
	match String(r.belt):
		"conquista", "reconquista":
			return (BioProse.tx("A conquista do cinturão") if r.belt == "conquista" else BioProse.tx("O cinturão de volta")) if int(r.tier) >= 2 else BioProse.tx("Cinturão da organização")
		"perde":
			return BioProse.tx("A perda do cinturão")
		"tenta", "interino_nao", "bmf_nao":
			return BioProse.tx("A chance que passou")
		"interino":
			return BioProse.tx("Cinturão interino")
		"bmf":
			return BioProse.tx("Cinturão BMF")
		"final":
			return BioProse.tx("A final vencida")
		"final_nao":
			return BioProse.tx("A final perdida")
	var why := String(r.facts[0][2]) if not (r.facts as Array).is_empty() else ""
	var won: bool = r.res == "V"
	if r.belt == "defesa":
		return BioProse.tx("A revanche no reinado") if why == "revanche" else BioProse.tx("Defesa do cinturão")
	var by: Dictionary = {"premio": BioProse.tx("Noite premiada"), "classico": BioProse.tx("Noite histórica"), "nota": BioProse.tx("Noite histórica"), "anulada": BioProse.tx("Resultado anulado"), "invicta": BioProse.tx("A primeira derrota"), "revanche": BioProse.tx("A revanche"),
		"estrela": BioProse.tx("Vitória sobre quem foi campeão") if won else BioProse.tx("Diante de quem foi campeão"), "futuro": BioProse.tx("Antes do cinturão do rival"), "campeao": BioProse.tx("Diante de quem tinha o cinturão"), "relampago": BioProse.tx("Relâmpago"), "fim": BioProse.tx("No último minuto"), "serie": BioProse.tx("Fim da sequência"),
		"derrotas": BioProse.tx("A reação"), "parada": BioProse.tx("A volta"), "invicto": BioProse.tx("Tirou a invencibilidade"), "raro": BioProse.tx("Desfecho raro"), "ranking": BioProse.tx("Vitória sobre o ranking") if won else BioProse.tx("Diante do ranking")}
	if bool(r.get("debut", false)):
		return BioProse.tx("Estreia no %s", league)
	if int(r.i) == 0:
		return BioProse.tx("A estreia")
	return String(by.get(why, BioProse.tx("Vitória importante") if won else (BioProse.tx("Derrota que pesou") if r.res == "D" else BioProse.tx("Noite para lembrar"))))


static func _fights(w: GameWorld, _f: Fighter, log: Dictionary, p: BioProse) -> Array:
	var rows: Array = (log.rows as Array).duplicate()
	if rows.is_empty():
		return []
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.score) > float(b.score) if a.score != b.score else int(a.i) > int(b.i))
	var take := clampi(ceili(rows.size() * 0.35), mini(3, rows.size()), 8)
	var out: Array = []
	var held := 0
	for r: Dictionary in rows:
		if out.size() >= take:
			break
		# Um reinado longo não pode tomar a lista toda.
		if r.belt == "defesa":
			held += 1
			if held > 3:
				continue
		var text := p.fight(r, "", true)
		var more := BioProse.facts(r, 3, 2.5, ["relampago"] if int(r.secs) <= 60 else [])
		out.append({"row": r, "tag": tag_of(r, w.league_short()), "text": text + (" " + more if more != "" else ""), "tone": _tone(r)})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.row.i) < int(b.row.i))
	return out


static func _tone(r: Dictionary) -> String:
	if r.belt in ["conquista", "reconquista", "defesa", "interino", "bmf", "final"]:
		return "gold"
	return {"V": "good", "D": "bad"}.get(String(r.res), "")


# --- Momentos especiais --------------------------------------------------------------------

static func _moment(list: Array, week: int, date: Dictionary, title: String, text: String, tone: String, weight: float, row := {}) -> void:
	list.append({"week": week, "date": date, "title": title, "text": text, "tone": tone, "weight": weight, "row": row})


static func _moments(w: GameWorld, f: Fighter, log: Dictionary, life: Array, p: BioProse) -> Array:
	var rows: Array = log.rows
	var list: Array = []
	var league := w.league_short()
	var quick := {}
	var wins := 0
	var most := 0
	var birth := Trivia.birth(w, f)
	for r: Dictionary in rows:
		var won: bool = r.res == "V"
		if int(r.i) == 0 and bool(log.whole):
			_moment(list, int(r.week), r.date, BioProse.tx("Estreia no profissional"), p.fight(r), "", 7.0, r)
		if won:
			wins += 1
			if wins == 1 and int(r.i) > 0 and bool(log.whole):
				_moment(list, int(r.week), r.date, BioProse.tx("Primeira vitória"), p.fight(r), "good", 4.0, r)
			if r.kind in ["ko", "sub"] and int(r.secs) >= 3 and (quick.is_empty() or int(r.secs) < int(quick.secs)):
				quick = r
		if bool(r.get("debut", false)) and int(r.i) > 0:
			_moment(list, int(r.week), r.date, BioProse.tx("Estreia no %s", league), p.fight(r), "good" if won else "", 8.0, r)
		match String(r.belt):
			"conquista":
				_moment(list, int(r.week), r.date, BioProse.tx("Outro cinturão") if bool(r.get("second", false)) else (BioProse.tx("Primeiro cinturão no %s", league) if int(r.tier) >= 2 else BioProse.tx("Cinturão fora do %s", league)), p.fight(r), "gold", 10.0 if int(r.tier) >= 2 else 6.0, r)
			"reconquista":
				_moment(list, int(r.week), r.date, BioProse.tx("Cinturão recuperado"), p.fight(r), "gold", 9.5 if int(r.tier) >= 2 else 5.0, r)
			"defesa":
				if int(r.get("def", 0)) in [1, 3, 5, 10] and int(r.def) > most:
					most = int(r.def)
					_moment(list, int(r.week), r.date, BioProse.tx("%s defesa do cinturão", CareerLog.ordinal(int(r.def), true).capitalize()), p.fight(r), "gold", 6.0 if int(r.tier) >= 2 else 3.0, r)
			"interino":
				_moment(list, int(r.week), r.date, BioProse.tx("Cinturão interino"), p.fight(r), "gold", 8.5, r)
			"bmf":
				_moment(list, int(r.week), r.date, BioProse.tx("Cinturão BMF"), p.fight(r), "gold", 8.5, r)
			"final":
				_moment(list, int(r.week), r.date, BioProse.tx("Final vencida"), p.fight(r), "gold", 7.5, r)
		if won and String(r.way) in CareerLog.RARE:
			_moment(list, int(r.week), r.date, BioProse.tx("Um desfecho raro"), p.fight(r), "good", 5.0, r)
		if won and r.kind in ["ko", "sub"] and int(r.round) >= 3 and int(r.time) >= 270 and int(r.time) < 300:
			_moment(list, int(r.week), r.date, BioProse.tx("No último instante"), BioProse.tx("%s Faltavam %s para o fim do round.", [p.fight(r), CareerLog.seconds_text(300 - int(r.time))]), "good", 6.0, r)
		for prize: String in r.get("prizes", []):
			_moment(list, int(r.week), r.date, prize, p.fight(r), "gold", 9.0, r)
		if String(r.get("classic", "")) != "" and not r.has("prizes"):
			_moment(list, int(r.week), r.date, BioProse.tx("Noite histórica"), p.fight(r) + " " + BioProse.ext(String(r.classic)), "gold", 7.0, r)
		if won and birth.size() == 3 and (r.h as Dictionary).has("event_date") and int(r.date.day) == int(birth[2]) and int(r.date.month) == int(birth[1]):
			_moment(list, int(r.week), r.date, BioProse.tx("Vitória no aniversário"), BioProse.tx("Fez %d anos no dia da luta. %s", [int(r.age), p.fight(r)]), "good", 7.5, r)
		if int(r.i) > 0 and won and rows[int(r.i) - 1].res == "V" and str(rows[int(r.i) - 1].date) == str(r.date) and int(r.gap) == 0:
			_moment(list, int(r.week), r.date, BioProse.tx("Duas vitórias na mesma noite"), BioProse.tx("Venceu %s e, na mesma noite, %s.", [rows[int(r.i) - 1].name, r.name]), "good", 6.5, r)
	if not quick.is_empty() and rows.size() >= 4 and int(quick.secs) <= 120:
		_moment(list, int(quick.week), quick.date, BioProse.tx("A vitória mais rápida"), p.fight(quick) + (BioProse.tx(" Durou %s.", CareerLog.seconds_text(int(quick.secs))) if int(quick.secs) > 60 else ""), "good", 6.0 if int(quick.secs) <= 60 else 3.0, quick)
	if int(log.best_run) >= 4:
		var end: Dictionary = rows[int(log.best_end)]
		_moment(list, int(end.week), end.date, BioProse.tx("%s seguidas", BioProse._cap(CareerLog.count(int(log.best_run), BioProse.tx("vitória"), BioProse.tx("vitórias")))), BioProse.tx("A maior sequência da carreira. A última delas foi sobre %s.", end.name), "good", 5.5, end)
	for e: Dictionary in life:
		if e.tone in ["good", "gold"] and e.kind in ["vida", "premio"] or e.kind == "fase" and e.title == BioProse.tx("A sensação"):
			_moment(list, int(e.week), GameWorld.date_of(int(e.week)), String(e.title), String(e.text), String(e.tone), float(e.weight) - 0.5)
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.weight) > float(b.weight))
	# Uma noite, um momento: fica o maior.
	var seen := {}
	var out: Array = []
	for m: Dictionary in list:
		var k := "%s:%s" % [m.week, int((m.row as Dictionary).get("i", -1))] if not (m.row as Dictionary).is_empty() else "v%s:%s" % [m.week, m.title]
		if seen.has(k):
			(seen[k] as Dictionary)["also"] = (seen[k] as Dictionary).get("also", []) + [m.title]
			continue
		seen[k] = m
		out.append(m)
	out = out.slice(0, 12)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.week) < int(b.week))
	return out


# --- Quando parecia que ia ser grande -------------------------------------------------------

## O que aconteceu depois de uma promessa feita na luta `i`: [rótulo, tom, frase].
static func verdict(f: Fighter, log: Dictionary, i: int) -> Array:
	var rows: Array = log.rows
	var from: Dictionary = rows[i]
	var after := rows.slice(i + 1)
	var she := f.is_female()
	for r: Dictionary in after:
		if r.belt in ["conquista", "reconquista"] and int(r.tier) >= 2:
			var gap := int(r.week) - int(from.week)
			if gap <= 104:
				return [BioProse.tx("Cumpriu"), "gold", BioProse.tx("%s depois, ganhou o cinturão contra %s.", [BioProse._cap(CareerLog.span(gap)), r.name])]
			return [BioProse.tx("Cumpriu mais tarde"), "gold", BioProse.tx("Demorou %s, mas o cinturão veio em %d, contra %s.", [CareerLog.span(gap), int(r.date.year), r.name])]
	var shots := after.filter(func(r: Dictionary) -> bool: return r.belt in ["tenta", "interino_nao"] and int(r.tier) >= 2)
	for r: Dictionary in after:
		if r.belt == "interino" and int(r.tier) >= 2:
			return [BioProse.tx("Cumpriu em parte"), "gold", BioProse.tx("O cinturão interino veio em %d, contra %s. O outro, não.", [int(r.date.year), r.name])]
	var v := after.filter(func(r: Dictionary) -> bool: return r.res == "V").size()
	var d := after.filter(func(r: Dictionary) -> bool: return r.res == "D").size()
	var tail := BioProse.tx("Depois disso, o cartel foi de %s.", CareerLog.rec(v, d)) if not after.is_empty() else ""
	if not shots.is_empty():
		return [BioProse.tx("Ficou no quase") if f.retired or d >= 3 else BioProse.tx("Ainda persegue"), "bad" if f.retired or d >= 3 else "", BioProse.tx("Chegou a lutar pelo cinturão %s e não ganhou. %s", [BioProse.tx("uma vez") if shots.size() == 1 else CareerLog.number(shots.size()) + BioProse.tx(" vezes"), tail])]
	if after.is_empty() and not f.retired:
		return [BioProse.tx("Em aberto"), "", BioProse.tx("A sequência ainda está viva.")]
	if f.retired or d >= 3 and d >= v or d >= 5:
		return [BioProse.tx("Não veio"), "bad", (tail + (BioProse.tx(" Não teve outra chance.") if from.belt in ["tenta", "interino_nao"] else (BioProse.tx(" Não chegou à disputa do cinturão.") if f.retired else BioProse.tx(" O salto que se esperava ainda não aconteceu.")))).strip_edges()]
	return [BioProse.tx("Em aberto"), "", tail + BioProse.tx(" Ainda há tempo%s.", (BioProse.tx(" para ela") if she else "")) if tail != "" else BioProse.tx("Ainda há tempo.")]


static func _promise(w: GameWorld, f: Fighter, log: Dictionary, p: BioProse) -> Array:
	var rows: Array = log.rows
	var out: Array = []
	if rows.is_empty():
		return out
	var league := w.league_short()
	var crowned := 99999
	for r: Dictionary in rows:
		if r.belt == "conquista" and int(r.tier) >= 2:
			crowned = int(r.i)
			break
	var add := func(i: int, title: String, text: String, weight: float) -> void:
		var r: Dictionary = rows[i]
		var ver := verdict(f, log, i)
		out.append({"week": int(r.week), "date": r.date, "title": title, "text": text, "verdict": ver[0], "tone": ver[1], "after": ver[2], "weight": weight, "row": r})
	# O começo sem derrota.
	var clean := int(log.unbeaten)
	if bool(log.whole) and clean >= 6 and clean - 1 < crowned:
		var last: Dictionary = rows[clean - 1]
		var stops := rows.slice(0, clean).filter(func(r: Dictionary) -> bool: return r.res == "V" and r.kind in ["ko", "sub", "med"]).size()
		add.call(clean - 1, BioProse.tx("O começo sem derrotas"), BioProse.tx("Abriu a carreira com %s%s. Aos %d anos, com %s, parecia que o céu era o limite.", [
			CareerLog.rec(int(last.w1), 0, int(last.d1)), BioProse.tx(", com %s antes do fim", CareerLog.count(stops, BioProse.tx("vitória"), BioProse.tx("vitórias"))) if stops >= 3 else "", int(last.age), CareerLog.count(clean, BioProse.tx("luta"), BioProse.tx("lutas"))]), 9.0 + clean * 0.2)
	# As outras sequências.
	for i in rows.size():
		var r: Dictionary = rows[i]
		if i == crowned and int(r.run0) >= 5 and i - 1 != clean - 1:
			add.call(i - 1, BioProse.tx("O embalo até o cinturão"), BioProse.tx("Chegou à noite do cinturão com %s seguidas, a última sobre %s.", [CareerLog.count(int(r.run0), BioProse.tx("vitória"), BioProse.tx("vitórias")), rows[i - 1].name]), 8.0)
		var peak := int(r.run1) >= 5 and (i + 1 >= rows.size() or int(rows[i + 1].run1) <= 0) and i < crowned and i != clean - 1
		if peak:
			var names := rows.slice(i - 2, i + 1).map(func(x: Dictionary) -> String: return x.name)
			add.call(i, BioProse.tx("%s seguidas", BioProse._cap(CareerLog.count(int(r.run1), BioProse.tx("vitória"), BioProse.tx("vitórias")))), BioProse.tx("Entre %s e %s ninguém %s venceu. As três últimas foram sobre %s.", [
				BioProse.month_of(rows[i - int(r.run1) + 1].date), BioProse.month_of(r.date), "a" if f.is_female() else "o", CareerLog.list(names)]), 5.0 + int(r.run1) * 0.35 + int(r.tier))
		if i < crowned and r.res == "V":
			if String(r.event).contains("Contender Series"):
				add.call(i, BioProse.tx("A noite do Contender Series"), BioProse.tx("%s Era a vitrine para um contrato com o %s.", [p.fight(r, "", false), league]), 6.5)
			elif String(r.star) == "futuro" and int(r.star_week) <= w.week:
				add.call(i, BioProse.tx("Venceu quem seria campe%s", ("ã" if f.is_female() else "ão")), "%s %s" % [p.fight(r), BioProse.facts(r, 1, 0.0, ["ranking", "cartel", "conhecido", "dividida", "atuacao"])], 6.0 + int(r.tier))
			elif String(r.star) == "ex" and int(r.tier) >= 2 and int(r.gap) >= 0:
				add.call(i, BioProse.tx("Venceu um nome que já tinha sido campe%s", ("ã" if f.is_female() else "ão")), p.fight(r), 5.5)
			elif int(r.rank) >= 1 and int(r.rank) <= 5:
				add.call(i, BioProse.tx("Venceu %s %dº do ranking", ["a" if f.is_female() else "o", int(r.rank)]), p.fight(r), 6.5)
	var shot := rows.filter(func(r: Dictionary) -> bool: return r.belt in ["tenta", "interino_nao"] and int(r.tier) >= 2 and int(r.i) < crowned)
	if not shot.is_empty():
		var s: Dictionary = shot[0]
		add.call(int(s.i), BioProse.tx("A noite em que o cinturão esteve perto"), BioProse.tx("%s Chegou lá com cartel de %s.", [p.fight(s), CareerLog.rec(int(s.w0), int(s.l0), int(s.d0))]), 9.5)
	if f.vida.has("sens"):
		var sens: Dictionary = f.vida.sens
		var st := String(sens.get("st", ""))
		var rival := w.fighter(int(sens.get("o", -1)))
		var by := " (%s)" % rival.display_name() if rival != null else ""
		var ver: Array = {"alta": [BioProse.tx("Em aberto"), "", BioProse.tx("O nome segue em alta.")], "ok": [BioProse.tx("Cumpriu"), "gold", BioProse.tx("Confirmou quando mais cobravam%s.", by)], "caiu": [BioProse.tx("Não veio"), "bad", BioProse.tx("A derrota%s esfriou o assunto.", by)]}.get(st, [BioProse.tx("Não veio"), "bad", BioProse.tx("O tempo passou e o salto não aconteceu.")])
		out.append({"week": int(sens.s), "date": GameWorld.date_of(int(sens.s)), "title": BioProse.tx("A sensação da categoria"), "text": BioProse.tx("Em %s virou o nome mais comentado dos %s.", [BioProse.month_of(GameWorld.date_of(int(sens.s))), BioProse.div_name(f.division)]),
			"verdict": ver[0], "tone": ver[1], "after": ver[2], "weight": 9.2, "row": {}})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.weight) > float(b.weight))
	var seen := {}
	out = out.filter(func(m: Dictionary) -> bool:
		# Uma noite uma vez, e uma só de cada tipo de vitória grande.
		var type := String(m.title) if String(m.title).begins_with(BioProse.tx("Venceu")) or String(m.title).contains("Contender") else str(m.week)
		if seen.has(m.week) or seen.has(type):
			return false
		seen[m.week] = true
		seen[type] = true
		return true).slice(0, 5)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.week) < int(b.week))
	return out


# --- Decepções ----------------------------------------------------------------------------

## O que veio depois de um tropeço, em uma frase.
static func aftermath(f: Fighter, log: Dictionary, i: int) -> String:
	var rows: Array = log.rows
	var after := rows.slice(i + 1)
	if after.is_empty():
		return BioProse.tx("Foi a última luta da carreira.") if f.retired and bool(log.whole) else (BioProse.tx("Ainda não voltou a lutar depois dessa noite.") if not f.retired else "")
	var r: Dictionary = rows[i]
	for b: Dictionary in after:
		if String(b.name) == String(r.name) and b.res == "V":
			return BioProse.tx("Deu o troco em %s, na revanche.", BioProse.month_of(b.date))
	for b: Dictionary in after:
		if b.belt in ["conquista", "reconquista"] and int(b.tier) >= 2 and (r.belt != "" or int(b.week) - int(r.week) <= 104):
			return BioProse.tx("Voltou a ser campe%s em %d, contra %s.", ["ã" if f.is_female() else "ão", int(b.date.year), b.name]) if r.belt == "perde" else BioProse.tx("O cinturão veio depois, em %d, contra %s.", [int(b.date.year), b.name])
	var next: Dictionary = after[0]
	var run := 0
	for b: Dictionary in after:
		if b.res != "V":
			break
		run += 1
	if run >= 3:
		return BioProse.tx("Respondeu com %s seguidas.", CareerLog.count(run, BioProse.tx("vitória"), BioProse.tx("vitórias")))
	if next.res == "V":
		return BioProse.tx("Voltou a vencer na luta seguinte, contra %s, em %s.", [next.name, BioProse.month_of(next.date)])
	var falls := 0
	for b: Dictionary in after:
		if b.res != "D":
			break
		falls += 1
	if falls == 0:
		return BioProse.tx("A luta seguinte, contra %s, terminou sem vencedor.", next.name)
	return BioProse.tx("A luta seguinte também foi derrota, para %s.", next.name) if falls == 1 else BioProse.tx("Vieram mais %s em seguida.", CareerLog.count(falls, BioProse.tx("derrota"), BioProse.tx("derrotas")))


static func _letdowns(_w: GameWorld, f: Fighter, log: Dictionary, life: Array, p: BioProse) -> Array:
	var rows: Array = log.rows
	var out: Array = []
	var add := func(r: Dictionary, title: String, text: String, weight: float, end := "") -> void:
		out.append({"week": int(r.week), "date": r.date, "title": title, "text": text, "after": end if end != "" else aftermath(f, log, int(r.i)), "weight": weight, "row": r})
	for r: Dictionary in rows:
		var i := int(r.i)
		if String(r.h.get("was", "")) != "":
			add.call(r, BioProse.tx("O resultado que sumiu"), p.fight(r), 9.0)
		if r.res != "D":
			if r.belt == "empata" or (bool(r.h.get("title", false)) and r.res == "E"):
				add.call(r, BioProse.tx("O empate pelo cinturão"), p.fight(r), 6.0)
			continue
		var top := int(r.tier) >= 2
		var fact := BioProse.facts(r, 1, 4.5, ["relampago"] if int(r.secs) <= 60 else [])
		var body := p.fight(r) + (" " + fact if fact != "" else "")
		match String(r.belt):
			"perde":
				add.call(r, BioProse.tx("A perda do cinturão"), body, 10.0 if top else 6.0)
				continue
			"tenta":
				var n := int(r.get("shot", 1))
				add.call(r, BioProse.tx("A chance perdida pelo cinturão") if n == 1 else BioProse.tx("A %s chance perdida", CareerLog.ordinal(n, true)), body, 9.5 if top else 5.5)
				continue
			"interino_nao", "bmf_nao":
				add.call(r, BioProse.tx("O cinturão que escapou"), body, 8.5)
				continue
			"final_nao":
				add.call(r, BioProse.tx("A final perdida"), body, 8.0)
				continue
		if bool(r.clean0) and i >= 4 and bool(log.whole):
			add.call(r, BioProse.tx("O fim da invencibilidade") if int(r.w0) >= 6 else BioProse.tx("A primeira derrota"), body, 8.8 if int(r.w0) >= 6 else 6.4)
		elif int(r.run0) >= 5:
			add.call(r, BioProse.tx("O fim da sequência"), body, 7.0 + minf(int(r.run0), 12) * 0.1)
		elif int(r.secs) <= 60 and r.kind in ["ko", "sub"] and int(r.secs) >= 3:
			add.call(r, BioProse.tx("Uma noite de %s", CareerLog.seconds_text(int(r.secs))), body, 6.5)
		elif bool(r.get("debut", false)):
			add.call(r, BioProse.tx("A estreia que não saiu como queria"), body, 6.2)
		elif r.has("ow") and int(r.ol) >= int(r.ow) and int(r.w0) >= 8 and int(r.w0) >= int(r.l0) * 2:
			add.call(r, BioProse.tx("A derrota que ninguém esperava"), BioProse.tx("%s O cartel do outro lado era %d-%d.", [p.fight(r), int(r.ow), int(r.ol)]), 6.8)
		if int(r.run1) <= -3 and (i + 1 >= rows.size() or int(rows[i + 1].run1) > int(r.run1)):
			var n2 := -int(r.run1)
			var part := rows.slice(maxi(0, i - n2 + 1), i + 1).filter(func(x: Dictionary) -> bool: return x.res == "D").map(func(x: Dictionary) -> String: return x.name)
			add.call(r, BioProse.tx("%s seguidas", BioProse._cap(CareerLog.count(n2, BioProse.tx("derrota"), BioProse.tx("derrotas")))), BioProse.tx("De %s a %s perdeu para %s.", [BioProse.month_of(rows[maxi(0, i - n2 + 1)].date), BioProse.month_of(r.date), CareerLog.list(part)]), 7.2 + n2 * 0.3)
	for e: Dictionary in life:
		if e.kind in ["lesao", "doping"] and float(e.weight) >= 5.5:
			out.append({"week": e.week, "date": GameWorld.date_of(int(e.week)), "title": BioProse.tx("A lesão que parou tudo") if e.kind == "lesao" else BioProse.tx("O antidoping"), "text": e.text, "after": _next_fight(log, int(e.week)), "weight": float(e.weight) + (0.5 if e.kind == "doping" else 0.0), "row": {}})
	if f.retired and not rows.is_empty() and bool(log.whole) and rows.back().res == "D" and rows.size() >= 8 and not out.any(func(m: Dictionary) -> bool: return m.week == rows.back().week):
		add.call(rows.back(), BioProse.tx("A despedida com derrota"), p.fight(rows.back()), 6.0, BioProse.tx("Não voltou a lutar."))
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.weight) > float(b.weight))
	var seen := {}
	out = out.filter(func(m: Dictionary) -> bool:
		if seen.has(m.week):
			return false
		seen[m.week] = true
		return true).slice(0, 7)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.week) < int(b.week))
	return out


static func _next_fight(log: Dictionary, week: int) -> String:
	for r: Dictionary in log.rows:
		if int(r.week) > week:
			return BioProse.tx("Voltou em %s, contra %s, com %s.", [BioProse.month_of(r.date), r.name, {"V": BioProse.tx("vitória"), "D": BioProse.tx("derrota"), "E": BioProse.tx("empate")}.get(String(r.res), BioProse.tx("uma luta sem resultado"))])
	return BioProse.tx("Ainda não voltou a lutar.")


# --- Voltas por cima -----------------------------------------------------------------------

static func _comebacks(_w: GameWorld, f: Fighter, log: Dictionary, p: BioProse) -> Array:
	var rows: Array = log.rows
	var out: Array = []
	var add := func(r: Dictionary, title: String, text: String, weight: float) -> void:
		out.append({"week": int(r.week), "date": r.date, "title": title, "text": text, "weight": weight, "row": r})
	var failed := 0
	for r: Dictionary in rows:
		var i := int(r.i)
		if r.belt == "tenta" and int(r.tier) >= 2:
			failed += 1
		if r.res != "V":
			continue
		if r.belt == "reconquista" and int(r.tier) >= 2:
			add.call(r, BioProse.tx("O cinturão de volta"), p.fight(r), 10.0)
		elif r.belt == "conquista" and int(r.tier) >= 2 and failed > 0:
			add.call(r, BioProse.tx("Enfim o cinturão"), BioProse.tx("%s Antes, tinha perdido %s.", [p.fight(r), BioProse.tx("a primeira chance") if failed == 1 else BioProse.tx("%s chances", CareerLog.number(failed))]), 9.5)
		elif int(r.meet) >= 2 and r.prev == "D":
			var old: Dictionary = rows[int(r.prev_i)]
			add.call(r, BioProse.tx("A revanche"), BioProse.tx("%s A derrota tinha sido em %s.", [p.fight(r), BioProse.month_of(old.date)]), 8.0 + minf(float(r.score), 20.0) * 0.05)
		elif int(r.run0) <= -3:
			var run := 1
			for b: Dictionary in rows.slice(i + 1):
				if b.res != "V":
					break
				run += 1
			add.call(r, BioProse.tx("Depois de %s seguidas", CareerLog.count(-int(r.run0), BioProse.tx("derrota"), BioProse.tx("derrotas"))), p.fight(r) + (BioProse.tx(" Era a primeira de %s seguidas.", CareerLog.count(run, BioProse.tx("vitória"), BioProse.tx("vitórias"))) if run >= 2 else ""), 7.0 - int(r.run0) * 0.2)
		elif int(r.gap) >= CareerLog.LAYOFF:
			add.call(r, BioProse.tx("%s depois", BioProse._cap(CareerLog.span(int(r.gap)))), BioProse.tx("%s Não lutava desde %s.", [p.fight(r), BioProse.month_of(rows[i - 1].date)]), 6.5 + minf(int(r.gap), 300) * 0.005)
		elif bool(log.whole) and int(r.l0) >= 1 and r.clean0 == false and int(r.run0) == -1 and i >= 1 and bool(rows[i - 1].clean0) and i >= 6:
			add.call(r, BioProse.tx("A resposta à primeira derrota"), p.fight(r), 6.0)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.weight) > float(b.weight))
	out = out.slice(0, 5)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.week) < int(b.week))
	return out


# --- Rivais -------------------------------------------------------------------------------

## Quem enfrentou mais de uma vez e as rivalidades do jogo: [{fighter, name, score, text, meets, heat}].
static func _rivals(w: GameWorld, f: Fighter, log: Dictionary, p: BioProse) -> Array:
	var by := {}
	for r: Dictionary in log.rows:
		var k := str((r.opp as Fighter).id) if r.opp != null else String(r.name)
		if not by.has(k):
			by[k] = []
		by[k].append(r)
	var out: Array = []
	var hot := {}
	for it: Array in Rivalry.of(w, f):
		hot[str((it[0] as Fighter).id)] = {"heat": float(it[1].heat), "why": BioProse.ext(String(it[1].get("why", ""))), "o": it[0]}
	for it: Dictionary in Rivalry.past(f):
		if not hot.has(str(int(it.o))):
			hot[str(int(it.o))] = {"heat": float(it.h) * 0.6, "why": BioProse.ext(String(it.why)), "o": w.fighter(int(it.o)), "end": BioProse.ext(Rivalry.end_text(String(it.get("end", "")))), "n": String(it.n)}
	for k: String in by:
		var rows: Array = by[k]
		if rows.size() < 2 and not hot.has(k):
			continue
		var v := rows.filter(func(r: Dictionary) -> bool: return r.res == "V").size()
		var d := rows.filter(func(r: Dictionary) -> bool: return r.res == "D").size()
		var e := rows.size() - v - d
		var lines: Array = []
		for r: Dictionary in rows:
			lines.append("%s: %s%s" % [BioProse._cap(BioProse.month_of(r.date)), _low(p.fight(r, "", true).trim_suffix(".")), "."])
		var h: Dictionary = hot.get(k, {})
		var story := ""
		if v > d and d == 0 and rows.size() >= 2:
			story = BioProse.tx("Venceu %s.", (BioProse.tx("as duas") if rows.size() == 2 else BioProse.tx("todas as %s", CareerLog.number(rows.size()))))
		elif d > v and v == 0 and rows.size() >= 2:
			story = BioProse.tx("Nunca conseguiu vencer.")
		elif rows.size() >= 3:
			story = BioProse.tx("A série ficou %d a %d.", [v, d])
		elif rows.size() == 2 and v == d and v > 0:
			story = BioProse.tx("Uma vitória para cada lado.")
		if String(h.get("why", "")) != "":
			story = (story + " " + BioProse.close(String(h.why))).strip_edges()
		if String(h.get("end", "")) != "":
			story += BioProse.tx(" A rivalidade acabou: %s.", h.end)
		out.append({"id": int((rows[0].opp as Fighter).id) if rows[0].opp != null else -1, "name": String(rows[0].name), "score": ("%d-%d" if BioProse.told() else "%d a %d") % [v, d] + (BioProse.tx(" e %s", Fmt.plural(e, "empate", "empates")) if e > 0 else ""), "text": story,
			"meets": lines, "weight": rows.size() * 3.0 + float(h.get("heat", 0.0)) / 12.0 + float(rows.reduce(func(s: float, r: Dictionary) -> float: return s + float(r.score), 0.0)) / 12.0, "ahead": v - d})
	for k: String in hot:
		if not by.has(k):
			var o: Fighter = hot[k].o
			out.append({"id": o.id if o != null else -1, "name": o.display_name() if o != null else String(hot[k].get("n", "")), "score": "", "text": (BioProse.tx("Nunca se enfrentaram. ") + BioProse.close(String(hot[k].why))).strip_edges(), "meets": [], "weight": float(hot[k].heat) / 12.0, "ahead": 0})
	out = out.filter(func(x: Dictionary) -> bool: return x.name != "")
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.weight) > float(b.weight))
	return out.slice(0, 6)


# --- O que fica ---------------------------------------------------------------------------

## [{title, text, tone}]: cinturões, prêmios, recordes e números que resumem a carreira.
static func _legacy(w: GameWorld, f: Fighter, log: Dictionary) -> Array:
	var out: Array = []
	for b: Dictionary in BeltBook.summary(w, f):
		out.append({"title": BioProse.ext(String(b.text)), "text": BioProse.ext(String(b.detail)), "tone": "gold" if bool(b.gold) else ""})
	for h: String in Legacy.honors(w, f).slice(0, 8):
		out.append({"title": BioProse.ext(h), "text": "", "tone": "gold"})
	for r: Dictionary in Trivia.book(w, f).slice(0, 5):
		out.append({"title": BioProse.ext(String(r.title)), "text": BioProse.tx("%dº na história do %s, com %s", [int(r.pos) + 1, w.league_short(), r.text]), "tone": "gold" if int(r.pos) == 0 else ""})
	var rows: Array = log.rows
	var stars := {}
	for r: Dictionary in rows:
		if r.res == "V" and r.star in ["ex", "futuro"] and int(r.star_week) <= w.week:
			stars[r.name] = true
	if stars.size() >= 2:
		out.append({"title": BioProse.tx("Venceu %s nomes que tiveram o cinturão", CareerLog.number(stars.size(), false)), "text": CareerLog.list(stars.keys().slice(0, 6)) + (BioProse.tx(" e outros") if stars.size() > 6 and not f.is_female() else (BioProse.tx(" e outras") if stars.size() > 6 else "")), "tone": "good"})
	return out


static func _source(f: Fighter, log: Dictionary) -> String:
	if not bool(log.real):
		return ""
	var bits := PackedStringArray()
	if (log.rows as Array).any(func(r: Dictionary) -> bool: return bool(r.h.get("past", false))):
		bits.append(BioProse.tx("As lutas de antes do jogo são as que aconteceram de verdade, com data e resultado."))
	if not f.history.is_empty():
		bits.append(BioProse.tx("As de %s em diante são desta carreira.", BioProse.month_of(GameWorld.date_of(int(f.history[0].week)))))
	if int(log.missing) > 0:
		bits.append(BioProse.tx("%s no cartel sem data confirmada e %s de fora do texto.", [BioProse._cap(CareerLog.count(int(log.missing), BioProse.tx("luta aparece"), BioProse.tx("lutas aparecem"))), BioProse.tx("fica") if int(log.missing) == 1 else BioProse.tx("ficam")]))
	return " ".join(bits)
