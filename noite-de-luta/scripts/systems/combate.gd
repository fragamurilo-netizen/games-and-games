class_name Combate
extends RefCounted
## Combate: o site de MMA dentro do jogo. Toda semana sai uma edição com as matérias (o grande
## resultado da semana, a prévia da luta que vem, o perfil de quem está em alta, uma promessa, a
## despedida de quem se aposentou, a retrospectiva do ano) e os bastidores (curiosidades tiradas
## dos números e fofocas leves pelo jeito de cada um). Ranking peso por peso, listas, promessas e
## aposentados são lidos do mundo na hora. Sorteio próprio (semente + semana), para não mexer no
## resto do mundo.
##
## w.site = {"ed": [{"wk", "a": [matéria], "g": [bastidor]}], "p4p": {"m": [ids], "f": [ids]},
##           "p4p0": {...}, "seen": {"perfil": {"id": semana}, "promessa": {...}}, "vis": [[id, tipo]],
##           "last": semana da última edição}
## matéria = {"k": tipo, "t": título, "l": linha fina, "p": [parágrafos], "f": [ids], "s": peso, "wk"}
## Entrevistas incluem "qa": [{q, a}]. Cada pauta sobre uma luta específica
## guarda seu "bout" e o nome "ev" do evento, inclusive em caso de revanche.
## bastidor = {"k": "fato|fofoca|enquete", "t": texto, "f": [ids]}

const Desk := preload("res://scripts/systems/combate_redacao.gd")

## Edições guardadas no save.
const KEEP := 12
## Chamadas principais por edição, antes do suplemento da redação.
const PER_EDITION := 5
const KIND_NAMES := {"analise": "Análise", "resultado": "Resultado", "previa": "Prévia", "perfil": "Perfil", "promessa": "Promessa",
	"adeus": "Aposentadoria", "ano": "Retrospectiva", "memoria": "Memória", "rivalidade": "Rivalidade", "invicto": "Sequência", "vida": "Vida", "noite": "A noite", "coluna": "Coluna",
	"sensacao": "A sensação", "fase": "Carreira", "queixa": "Reclamação",
	"entrevista": "Entrevista", "raiox": "Raio X", "duelo": "Duelo de estilos", "radar": "Radar", "bastidor": "Na academia"}


static func _rng(w: GameWorld, salt: Variant) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash([w.seed, w.week, "combate", salt])
	return r


static func editions(w: GameWorld) -> Array:
	return w.site.get("ed", [])


## A edição desta semana (gera na hora em save antigo ou carreira nova).
static func latest(w: GameWorld) -> Dictionary:
	ensure(w)
	var ed := editions(w)
	return _with_desk(w, ed.back()) if not ed.is_empty() else {}


## A edição corrente de um save antigo também recebe o suplemento, só na
## leitura. As demais continuam retratando as semanas em que foram fechadas.
static func _with_desk(w: GameWorld, edition: Dictionary) -> Dictionary:
	if int(edition.get("wk", -1)) != w.week:
		return edition
	var items: Array = edition.get("a", [])
	if items.any(func(a: Dictionary) -> bool: return a.k in ["entrevista", "raiox", "duelo", "radar", "bastidor"]):
		return edition
	var copy := edition.duplicate()
	copy["a"] = items + Desk.supplement(w, items)
	return copy


static func ensure(w: GameWorld) -> void:
	var ed := editions(w)
	if ed.is_empty() or int((ed.back() as Dictionary).get("wk", -1)) != w.week:
		week(w)


## Todas as matérias guardadas, da mais nova para a mais antiga.
static func articles(w: GameWorld) -> Array:
	var out: Array = []
	var ed := editions(w)
	for i in range(ed.size() - 1, -1, -1):
		for a: Dictionary in _with_desk(w, ed[i]).get("a", []):
			out.append(a)
	return out


static func kind_name(k: String) -> String:
	return I18n.t(String(KIND_NAMES.get(k, "Notícia")))


# --- A edição da semana ----------------------------------------------------------------------

## Fecha a edição da semana (chamado no fim de `Career.advance_week`).
static func week(w: GameWorld) -> void:
	var ed: Array = editions(w).filter(func(e: Dictionary) -> bool: return int(e.get("wk", -1)) != w.week)
	# O noticiário da semana (resultados de todas as noites, lutas anunciadas, ranking, fora do UFC).
	if int(w.site.get("wire", -1)) != w.week:
		w.site["wire"] = w.week
		Noticiario.week(w)
	var lst: Array = []
	Pauta.press(true)
	var recap: Variant = _recap(w)
	var more: Variant = Noticiario.aftermath(w, -1 if recap == null else int(recap.bout))
	for a: Variant in [_year_review(w), recap, more, _preview(w), _farewell(w), _profile(w), _prospect(w), _memory(w), _rivalry(w), _streak(w), _life(w), _sensation(w), _turn(w), _complaint(w), Noticiario.night_article(w), Noticiario.column(w)]:
		if a != null:
			(a as Dictionary)["wk"] = w.week
			lst.append(a)
	Pauta.press(false)
	lst.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return float(x["s"]) > float(y["s"]))
	lst = _edition(lst)
	# Só marca como visto quem entrou de fato na edição.
	var seen: Dictionary = w.site.get("seen", {})
	for a: Dictionary in lst:
		if String(a["k"]) in ["perfil", "promessa", "rivalidade", "invicto", "fase", "adeus"] and not (a["f"] as Array).is_empty():
			var m: Dictionary = seen.get(String(a["k"]), {})
			m[str(int(a["f"][0]))] = w.week
			seen[String(a["k"])] = m
	w.site["seen"] = seen
	# As falas desta edição não voltam tão cedo (`Pauta.fresh`).
	var said: Array = w.site.get("falas", [])
	for a: Dictionary in lst:
		for t: String in a["p"]:
			if t.begins_with("“"):
				said.append(t.get_slice("”", 0).substr(1))
		if String(a["k"]) == "fase":
			w.site["fase_k"] = Fase.kind(w.fighter(int(a["f"][0])))
			w.site["fase_w"] = w.week
	w.site["falas"] = said.slice(maxi(0, said.size() - 60))
	lst.append_array(Desk.supplement(w, lst))
	ed.append({"wk": w.week, "a": lst, "g": _gossip(w)})
	w.site["ed"] = ed.slice(maxi(0, ed.size() - KEEP))
	w.site["vis"] = []
	w.site["life"] = []
	w.site["last"] = w.week
	# A seta do peso por peso compara com o mês passado.
	if w.week % 4 == 0 or not w.site.has("p4p0"):
		w.site["p4p0"] = w.site.get("p4p", {})
	w.site["p4p"] = {"m": p4p(w, false).map(func(f: Fighter) -> int: return f.id), "f": p4p(w, true).map(func(f: Fighter) -> int: return f.id)}


## As mais importantes, sem dois perfis do mesmo atleta na mesma edição.
static func _edition(lst: Array) -> Array:
	var out: Array = []
	var told := {}
	for a: Dictionary in lst:
		var solo := String(a.k) in ["perfil", "promessa", "invicto", "sensacao", "fase", "queixa", "adeus", "vida"] and not (a.f as Array).is_empty()
		if solo and told.has(int(a.f[0])):
			continue
		if solo:
			told[int(a.f[0])] = true
		out.append(a)
		if out.size() >= PER_EDITION:
			break
	return out


static func _was_seen(w: GameWorld, kind: String, fid: int, weeks: int) -> bool:
	var m: Dictionary = (w.site.get("seen", {}) as Dictionary).get(kind, {})
	return m.has(str(fid)) and w.week - int(m[str(fid)]) < weeks


static func _art(kind: String, score: float, title: String, lede: String, paras: Array, ids: Array) -> Dictionary:
	var body: Array = paras.filter(func(p: String) -> bool: return p != "").map(func(p: String) -> String: return _tidy(p))
	return {"k": kind, "s": snappedf(score, 0.1), "t": title, "l": _tidy(lede), "p": body, "f": ids}


## "Rosas Jr.." no fim de uma frase vira "Rosas Jr.".
static func _tidy(t: String) -> String:
	return Pauta.cap(t.replace("...", "…").replace("..", ".").replace(". de ", ". De "))


## Notável o bastante para sair no site.
static func _notable(w: GameWorld, f: Fighter) -> bool:
	return f.is_pro() and (w.rank_of(f) >= 0 or f.popularity >= 30.0 or w.is_user_fighter(f) or w.is_followed(f))


# --- Resultado da semana -----------------------------------------------------------------------

static func _trait(f: Fighter) -> String:
	for t: String in ["falastrao", "encrenqueiro", "showman", "humilde", "frio", "guerreiro", "mercenario", "nervoso", "disciplinado", "preguicoso"]:
		if Persona.has(f, t):
			return t
	return ""


static func _recap(w: GameWorld) -> Variant:
	var best: Bout = null
	var best_s := 0.0
	for ev: FightEvent in Calendar.events_in_week(w, w.week - 1):
		for bid: int in ev.bouts:
			var b := w.bout(bid)
			if b == null or b.status != "feita" or int(b.result.get("winner_id", -1)) < 0:
				continue
			var fa := w.fighter(b.a)
			var fb := w.fighter(b.b)
			if fa == null or fb == null:
				continue
			var mine := w.is_user_fighter(fa) or w.is_user_fighter(fb)
			if ev.tier < 2 and not b.title and not mine:
				continue
			var s := 40.0 + (60.0 if b.title else 0.0) + (10.0 if b.main_event else 0.0) + (25.0 if mine else 0.0)
			var ra := int(b.result.get("ra", w.rank_of(fa)))
			var rb := int(b.result.get("rb", w.rank_of(fb)))
			for r: int in [ra, rb]:
				if r >= 0:
					s += maxf(0.0, 16.0 - r) * 1.5
			var win := int(b.result["winner_id"])
			var edge := float(b.result.get("edge", 0.0)) * (1.0 if win == b.a else -1.0)
			if edge < -80.0:
				s += minf(40.0, (-edge - 60.0) / 3.0)
			if String(b.result.get("method", "")) != "DEC" and int(b.result.get("round", 3)) == 1:
				s += 15.0
			if s > best_s:
				best_s = s
				best = b
	if best == null:
		return null
	var b := best
	var win_id := int(b.result["winner_id"])
	var wf := w.fighter(win_id)
	var lf := w.fighter(b.other(win_id))
	var method := String(b.result.get("method", "DEC"))
	var ra := int(b.result.get("ra", -1))
	var rb := int(b.result.get("rb", -1))
	var lost_belt := b.title and ((ra == 0 and lf.id == b.a) or (rb == 0 and lf.id == b.b))
	var edge := float(b.result.get("edge", 0.0)) * (1.0 if win_id == b.a else -1.0)
	var upset := edge < -80.0
	var title := ""
	var defended := b.title and ((ra == 0 and wf.id == b.a) or (rb == 0 and wf.id == b.b))
	if lost_belt:
		title = ("Nova campeã: %s tira o cinturão de %s" if wf.is_female() else "Novo campeão: %s tira o cinturão de %s") % [wf.display_name(), lf.display_name()]
	elif defended:
		title = "%s defende o cinturão contra %s" % [wf.display_name(), lf.display_name()]
	elif b.title and w.rank_of(wf) == 0:
		title = ("%s é a nova campeã" if wf.is_female() else "%s é o novo campeão") % wf.display_name()
	elif upset:
		title = "Zebra: %s derruba %s" % [wf.display_name(), lf.display_name()]
	else:
		title = {"KO": "%s nocauteia %s", "TKO": "%s nocauteia %s", "FIN": "%s finaliza %s"}.get(method, "%s vence %s na decisão") % [wf.display_name(), lf.display_name()]
	if method == "DEC" and FightWeek._split(b) and not (lost_belt or defended or upset or b.title):
		title = I18n.t("%s vence %s por decisão dividida") % [wf.display_name(), lf.display_name()]
	var dq := String(b.result.get("detail", "")).begins_with("desclassifica")
	if dq and not (lost_belt or defended or b.title):
		title = I18n.t("%s vence por desclassificação de %s") % [wf.display_name(), lf.display_name()]
	var lede := Materias.result_lede(w, b, wf, lf)
	if dq:
		lede = I18n.t("%s venceu %s por desclassificação.") % [wf.display_name(), lf.display_name()]
	var paras: Array = Materias.report(w, b, wf, lf, true)
	if b.title or b.main_event:
		var corner := Vida.corner_line(w, wf)
		if corner != "" and not paras.is_empty():
			paras[0] = _then(paras[0], corner)
	paras.append_array(Noticiario.voices(w, b))
	var ev := w.event(b.event_id)
	var s := best_s + (20.0 if lost_belt else 0.0)
	var art := _art("resultado", s, title, lede, paras, [wf.id, lf.id])
	art["bout"] = b.id
	if ev != null:
		art["ev"] = ev.name
	return art


## Duas frases num parágrafo (cada uma traduz sozinha).
static func _then(a: String, b: String) -> String:
	return a + " " + b


## Cartões dos juízes: "29-28, 29-28, 28-29".
static func _cards(b: Bout) -> String:
	var parts: Array = []
	for c: Variant in b.result.get("cards", []):
		if c is Array and (c as Array).size() >= 2:
			parts.append("%d-%d" % [int(c[0]), int(c[1])])
	return ", ".join(parts)


# --- Prévia da luta grande da semana -----------------------------------------------------------

const PICK_LINES := {"KO": "O palpite do Combate: %s por nocaute.", "FIN": "O palpite do Combate: %s por finalização.", "DEC": "O palpite do Combate: %s na decisão."}


## A luta mais esperada da semana que começa (liga principal: cinturão ou luta principal).
## `wk` escolhe outra semana (o gancho do fim da sessão olha a seguinte).
static func big_bout(w: GameWorld, wk: int = -1) -> Bout:
	var best: Bout = null
	var best_s := 0.0
	for ev: FightEvent in Calendar.events_in_week(w, w.week if wk < 0 else wk):
		for bid: int in ev.bouts:
			var b := w.bout(bid)
			if b == null or b.status != "marcada":
				continue
			var fa := w.fighter(b.a)
			var fb := w.fighter(b.b)
			if fa == null or fb == null:
				continue
			var mine := w.is_user_fighter(fa) or w.is_user_fighter(fb)
			if ev.tier < 2 and not mine:
				continue
			var s := 30.0 + (60.0 if b.title else 0.0) + (20.0 if b.main_event else 0.0) + (25.0 if mine else 0.0) + Rivalry.heat(w, fa, fb) * 0.4
			for f: Fighter in [fa, fb]:
				var r := w.rank_of(f)
				if r >= 0:
					s += maxf(0.0, 16.0 - r)
			if s > best_s:
				best_s = s
				best = b
	return best


## A manchete que o Combate deve dar na semana que vem (a prévia da luta mais esperada), ou "".
static func teaser(w: GameWorld) -> String:
	for wk in [w.week + 1, w.week + 2]:
		var b := big_bout(w, wk)
		if b == null:
			continue
		var fa := w.fighter(b.a)
		var fb := w.fighter(b.b)
		return ("%s vs %s vale o cinturão" if b.title else "%s vs %s: o que esperar da luta") % [fa.display_name(), fb.display_name()]
	return ""


## Chance (0 a 1) de `a` vencer `b` pelo que o público enxerga: rating e nível.
static func odds(fa: Fighter, fb: Fighter) -> float:
	var d := (fa.rating - fb.rating) + (fa.level() - fb.level()) * 6.0
	return clampf(1.0 / (1.0 + pow(10.0, -d / 400.0)), 0.08, 0.92)


static func _preview(w: GameWorld) -> Variant:
	var b := big_bout(w)
	if b == null:
		return null
	var fa := w.fighter(b.a)
	var fb := w.fighter(b.b)
	var ev := w.event(b.event_id)
	var evn := ev.name if ev != null else ""
	var title := ("%s vs %s vale o cinturão" if b.title else "%s vs %s: o que esperar da luta") % [fa.display_name(), fb.display_name()]
	var day := Pauta.day(w, b.week)
	var where := "%s, %s" % [day, Pauta.place(ev.city)] if ev != null else day
	evn = Pauta.at(evn)
	var lede := "%s e %s fazem a luta principal %s, %s." % [fa.short_name(), fb.short_name(), "d" + evn.substr(1) if evn.begins_with("n") else evn, where] if b.main_event else "%s e %s se enfrentam %s, %s." % [fa.short_name(), fb.short_name(), evn, where]
	if b.title:
		lede = "O cinturão dos %s está em jogo %s, %s." % [Matchmaker.division_name(b.division, true), evn, where]
	var paras: Array = Materias.preview(w, b, fa, fb)
	var p := odds(fa, fb)
	var fav := fa if p >= 0.5 else fb
	var call := _then(Materias.favorite(fav, maxf(p, 1.0 - p)), String(PICK_LINES[_pick_method(fav)]) % fav.short_name())
	var tag := Vida.event_tag(ev)
	if tag != "":
		lede = _then(lede, "É %s." % tag)
	var pd := Vida.pundit(w)
	if pd != null and pd.id != fa.id and pd.id != fb.id:
		var pr := _rng(w, "comentarista")
		var pick := fa if pr.randf() < p else fb
		var who := ("ex-campe%s e comentarista" % ("ã" if pd.is_female() else "ão")) if pd.titles_won > 0 else "comentarista"
		call = _then(call, "Para %s, %s, quem leva é %s." % [pd.display_name(), who, pick.short_name()])
	paras.append(call)
	var s := 45.0 + (50.0 if b.title else 0.0) + (15.0 if b.main_event else 0.0) + ((25.0 if w.is_user_fighter(fa) or w.is_user_fighter(fb) else 0.0))
	var art := _art("previa", s, title, lede, paras, [fa.id, fb.id])
	art["bout"] = b.id
	art["ev"] = ev.name if ev != null else ""
	art["poll"] = int(round(odds(fa, fb) * 100.0))
	return art


## Como o favorito costuma vencer: pelo estilo que a ficha mostra.
static func _pick_method(f: Fighter) -> String:
	var st := f.avg(["maos", "chutes", "potencia"])
	var gr := f.avg(["finalizacao", "por_baixo"])
	if f.a("potencia") >= 72.0 and st >= gr:
		return "KO"
	if gr >= st + 6.0:
		return "FIN"
	return "DEC"


# --- Perfil de quem está em alta ---------------------------------------------------------------

## Uma das falas do traço (sorteio fixo pela semente: a matéria não muda ao reabrir).
static func _quote(table: Dictionary, tr: String, seed_v: int) -> String:
	var opts: Array = table.get(tr, table[""])
	return String(opts[absi(seed_v) % opts.size()])


static func _profile(w: GameWorld) -> Variant:
	var r := _rng(w, "perfil")
	var best: Fighter = null
	var best_s := 0.0
	for f: Fighter in w.fighters.values():
		if f.retired or not f.is_pro():
			continue
		if f.streak < 3 and f.popularity < 50.0 and int(w.champions.get(f.division, -1)) != f.id:
			continue
		var rk := w.rank_of(f)
		if rk < 0 and f.popularity < 40.0:
			continue
		if _was_seen(w, "perfil", f.id, 30):
			continue
		var s := f.streak * 6.0 + f.popularity * 0.5 + (35.0 if rk == 0 else (maxf(0.0, 11.0 - rk) * 2.0 if rk > 0 else 0.0)) + (12.0 if w.is_user_fighter(f) or w.is_followed(f) else 0.0) + r.randf_range(0.0, 14.0)
		if s > best_s:
			best_s = s
			best = f
	if best == null:
		return null
	var f := best
	var rk := w.rank_of(f)
	var title := ""
	if rk == 0:
		title = "%s e o peso do cinturão" % f.display_name()
	elif f.streak >= 5:
		title = "%s não para de vencer" % f.display_name()
	elif f.popularity >= 55.0:
		title = "%s, o nome do momento" % f.display_name()
	else:
		title = "A ascensão de %s" % f.display_name()
	var nm := f.short_name()
	var lede := "%s soma %s e virou assunto obrigatório entre os %s." % [nm, Fmt.plural(f.streak, "vitória seguida", "vitórias seguidas"), Matchmaker.division_name(f.division, true)] if f.streak >= 2 \
		else "Poucos nomes enchem uma arena como %s. O Combate foi entender por quê." % nm
	if rk == 0:
		lede = "Todo mundo na categoria treina pensando em %s. O Combate foi ver como é estar do outro lado." % nm
	var paras: Array = Materias.profile(w, f)
	return _art("perfil", 30.0 + best_s * 0.4, title, lede, paras, [f.id])


# --- Promessa ----------------------------------------------------------------------------------

## O que o site acha do teto de um jovem (0 a 100): o potencial com um erro fixo de ±10.
static func grade(f: Fighter) -> float:
	var n := float(absi(hash([f.id, "combate"])) % 2001) / 100.0 - 10.0
	return clampf(f.potential + n, 30.0, 99.0)


static func prospects(w: GameWorld, n: int = 10) -> Array:
	var y := w.year()
	var m := w.month()
	var lst: Array = []
	for f: Fighter in w.fighters.values():
		if f.retired or y - f.birth_year > 24 or f.age(y, m) > 23:
			continue
		var amateur_ok := int(f.amateur.get("w", 0)) >= 3
		if not (f.is_pro() and f.fights() <= 10) and not amateur_ok:
			continue
		lst.append([grade(f) + f.level() * 0.3, f])
	lst.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))
	return lst.slice(0, n).map(func(a: Array) -> Fighter: return a[1])


static func _prospect(w: GameWorld) -> Variant:
	if w.week % 2 == 1:
		return null
	var pick: Fighter = null
	for f: Fighter in prospects(w, 12):
		if not _was_seen(w, "promessa", f.id, 52):
			pick = f
			break
	if pick == null:
		return null
	var f := pick
	var title := ("Fique de olho: %s" if w.week % 4 == 0 else "Promessa: %s chega com tudo") % f.display_name()
	var g := grade(f)
	var lede := ("Com %d anos, %s já faz veterano recusar luta." if g >= 85.0 else "Com %d anos, %s começa a aparecer na lista de quem procura o próximo nome.") % [w.age_of(f), f.short_name()]
	var paras: Array = Materias.prospect(w, f, g)
	return _art("promessa", 28.0 + g * 0.25, title, lede, paras, [f.id])


# --- Despedida -------------------------------------------------------------------------------

static func retirees(w: GameWorld, weeks: int = 104) -> Array:
	var lst: Array = w.fighters.values().filter(func(f: Fighter) -> bool:
		return f.retired and f.retired_week >= 0 and w.week - f.retired_week <= weeks and (f.titles_won > 0 or f.popularity >= 30.0 or (f.fights() >= 15 and float(f.record["w"]) >= f.fights() * 0.6)))
	lst.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.retired_week > b.retired_week or (a.retired_week == b.retired_week and a.popularity > b.popularity))
	return lst


static func _farewell(w: GameWorld) -> Variant:
	var since := int(w.site.get("last", w.week - 1))
	var best: Fighter = null
	var best_s := 0.0
	for f: Fighter in w.fighters.values():
		if not f.retired or f.retired_week < since or f.retired_week < 0 or _was_seen(w, "adeus", f.id, 20):
			continue
		var good := f.fights() >= 15 and float(f.record["w"]) >= f.fights() * 0.6
		if not good and f.titles_won == 0 and f.popularity < 35.0 and not w.is_user_fighter(f):
			continue
		var s := 45.0 + f.titles_won * 15.0 + f.popularity * 0.5 + (25.0 if Legacy.legacy_score(f) >= Legacy.HOF_MIN else 0.0)
		if s > best_s:
			best_s = s
			best = f
	if best == null:
		return null
	var f := best
	var title := ("Fim de uma era: %s se aposenta" if f.titles_won > 0 else "%s pendura as luvas") % f.display_name()
	var lede := "Aos %d anos, %s encerra a carreira com cartel de %s." % [w.age_of(f), f.short_name(), Pauta.rec(f)]
	var paras: Array = Materias.farewell(w, f)
	return _art("adeus", best_s, title, lede, paras, [f.id])


# --- Vida fora do octógono ------------------------------------------------------------------------

## Os acontecimentos que viram matéria (o resto vai para os bastidores), com o peso de cada um.
const LIFE_STORY := {"volta": 92.0, "boxe_res": 86.0, "boxe": 80.0, "greve": 72.0, "policia": 62.0}
const LIFE_TITLES := {
	"volta": "%s anuncia a volta",
	"boxe_res": "%s no ringue de boxe: o resultado",
	"boxe": "%s vai lutar boxe",
	"greve": "%s cruza os braços e cobra bolsa maior",
	"policia": "%s vai parar na delegacia",
}


static func _life(w: GameWorld) -> Variant:
	var best: Array = []
	var best_s := 0.0
	for it: Array in w.site.get("life", []):
		var k := String(it[1])
		if not LIFE_STORY.has(k):
			continue
		var f := w.fighter(int(it[0]))
		if f == null:
			continue
		var sc := float(LIFE_STORY[k]) + f.popularity * 0.3 + (15.0 if f.titles_won > 0 else 0.0) + (20.0 if w.is_user_fighter(f) else 0.0)
		if sc > best_s:
			best_s = sc
			best = it
	if best.is_empty():
		return null
	var f := w.fighter(int(best[0]))
	var k := String(best[1])
	var paras: Array = Materias.life(w, f, k)
	var ttl := String(LIFE_TITLES[k]) % f.display_name()
	if k == "boxe_res":
		ttl = ("%s vence no boxe" if String((f.vida.get("box", {}) as Dictionary).get("res", "")) == "V" else "%s perde no boxe") % f.display_name()
	var art := _art("vida", best_s, ttl, String(best[2]), paras, [f.id])
	return art


## A vitória que mais pesa no histórico: cinturão primeiro, depois o adversário mais forte.
static func _best_win(w: GameWorld, f: Fighter) -> Dictionary:
	var best := {}
	var best_s := -1.0
	for h: Dictionary in f.history:
		if String(h.get("res", "")) != "V":
			continue
		var o := w.fighter(int(h.get("opp", -1)))
		var s := (100.0 if bool(h.get("title", false)) else 0.0) + (float(o.level()) if o != null else 40.0) + int(h.get("tier", 0)) * 5.0
		if s > best_s:
			best_s = s
			best = h
	return best


# --- Memória, rivalidade e sequência -----------------------------------------------------------

## "Há 12 anos": uma luta marcante da história da liga feita no mesmo mês, de vez em quando.
static func _memory(w: GameWorld) -> Variant:
	if w.week % 3 != 1:
		return null
	var y := w.year()
	var m := w.month()
	var pick: Array = []
	for e: Array in History.memorable(w):
		var d := GameWorld.date_of(int(e[0]))
		if int(d["month"]) == m and y - int(d["year"]) >= 3 and not _was_seen(w, "memoria", absi(hash(e[7])) % 1000000, 300):
			pick.append(e)
	if pick.is_empty():
		return null
	var r := _rng(w, "memoria")
	var e: Array = pick[r.randi_range(0, pick.size() - 1)]
	var idx := int(String(e[7]).substr(2))
	if idx < 0 or idx >= History.fights().size():
		return null
	var it: Dictionary = History.fights()[idx]
	var years := y - int(GameWorld.date_of(int(e[0]))["year"])
	var wa := w.fighter(int(e[1]))
	var wb := w.fighter(int(e[2]))
	var na := wa.display_name() if wa != null else String(e[5])
	var nb := wb.display_name() if wb != null else String(e[6])
	var title_fight := int(e[4]) == 1
	var paras: Array = ["%s venceu %s no %s: %s." % [na, nb, LeaguePast.event_name(w, int(e[0]), title_fight), History.fight_how(it)]]
	for f: Fighter in [wa, wb]:
		if f == null:
			continue
		if not f.retired:
			paras.append(("%s ainda luta, aos %d anos." if f.titles_won == 0 else "%s, ex-campeão, ainda luta aos %d anos.") % [f.short_name(), w.age_of(f)] if not f.is_female() else ("%s ainda luta, aos %d anos." if f.titles_won == 0 else "%s, ex-campeã, ainda luta aos %d anos.") % [f.short_name(), w.age_of(f)])
		elif Legacy.in_hall(w, f.id):
			paras.append("%s está no Hall da Fama." % f.short_name())
	var ids: Array = []
	for f: Fighter in [wa, wb]:
		if f != null:
			ids.append(f.id)
	var a := _art("memoria", 46.0 + (10.0 if title_fight else 0.0), "Há %d anos: %s vs %s" % [years, na, nb], History.note_of(e, w), paras, ids)
	# Marca a luta (não o lutador) como lembrada
	var seen: Dictionary = w.site.get("seen", {})
	var mm: Dictionary = seen.get("memoria", {})
	mm[str(absi(hash(e[7])) % 1000000)] = w.week
	seen["memoria"] = mm
	w.site["seen"] = seen
	return a


## A rivalidade mais quente entre nomes da liga: quem provocou, o histórico entre os dois e a fala
## de cada um pelo jeito dele.
static func _rivalry(w: GameWorld) -> Variant:
	var best: Array = []
	var best_h := 0.0
	for k: String in w.rivalries:
		var e: Dictionary = w.rivalries[k]
		var h := float(e.get("heat", 0.0))
		if h < 40.0 or int(e.get("last", -99)) < w.week - 3:
			continue
		var parts := k.split(":")
		var fa := w.fighter(int(parts[0]))
		var fb := w.fighter(int(parts[1]))
		if fa == null or fb == null or fa.retired or fb.retired or not (_notable(w, fa) and _notable(w, fb)):
			continue
		if _was_seen(w, "rivalidade", mini(fa.id, fb.id), 10):
			continue
		if h > best_h:
			best_h = h
			best = [fa, fb, e]
	if best.is_empty():
		return null
	var fa: Fighter = best[0]
	var fb: Fighter = best[1]
	var e: Dictionary = best[2]
	var paras: Array = []
	var why := String(e.get("why", ""))
	paras.append_array(Materias.feud(w, fa, fb, why))
	for f: Fighter in [fa, fb]:
		var tr := _trait(f)
		paras.append(_quote(RIVAL_QUOTES, tr, hash([f.id, w.week, "rival"])).replace("Ele ", "Ela " if f.is_female() else "Ele ").replace(" dele", " dela" if f.is_female() else " dele").replace(" ele", " ela" if f.is_female() else " ele") % f.short_name())
	paras.append(Materias.feud_next(w, fa, fb))
	var ids: Array = [mini(fa.id, fb.id), maxi(fa.id, fb.id)]
	var first := fa if fa.id == ids[0] else fb
	var other := fb if first == fa else fa
	return _art("rivalidade", 40.0 + best_h * 0.4, "%s e %s: a rivalidade esquenta" % [first.display_name(), other.display_name()],
		"%s contra %s virou a briga mais falada da semana." % [first.short_name(), other.short_name()], paras, ids)


const RIVAL_QUOTES := {
	"falastrao": ["\"Ele sabe que eu sou o pior pesadelo dele\", disparou %s.", "\"Marca a luta que eu resolvo em um round\", provocou %s."],
	"encrenqueiro": ["\"Se encontrar na rua, já era\", ameaçou %s.", "\"Ele que não apareça na minha frente antes da luta\", avisou %s."],
	"humilde": ["\"Respeito ele, mas quero a vitória\", disse %s.", "\"Rivalidade é para a imprensa. No octógono é esporte\", disse %s."],
	"frio": ["\"Não penso nele\", resumiu %s.", "\"Falar é fácil\", respondeu %s."],
	"showman": ["\"Isso vai vender muito ingresso\", sorriu %s.", "\"Que venha o maior evento do ano\", disse %s."],
	"guerreiro": ["\"Pode marcar para amanhã\", disse %s.", "\"Eu luto com ele em qualquer lugar\", disse %s."],
	"mercenario": ["\"Paguem o que eu valho e a luta sai\", disse %s."],
	"": ["\"Isso se resolve no octógono\", disse %s.", "\"Não tenho nada contra ele, mas vou vencer\", disse %s."],
}


## Sequência: o invicto ou a maior série de vitórias em aberto entre os nomes da liga.
static func _streak(w: GameWorld) -> Variant:
	if w.week % 2 != 0:
		return null
	var best: Fighter = null
	var best_n := 0
	for f: Fighter in w.fighters.values():
		# A série vem primeiro: descarta quase todo mundo antes de procurar o nome no ranking.
		if f.streak < 6 or f.retired or not f.is_pro() or f.fights() < 6 or not _notable(w, f) or _was_seen(w, "invicto", f.id, 30):
			continue
		# A série conta as lutas de antes do jogo também: `Fighter.streak` já vem do cartel todo
		# (LeaguePast/History) e o ranking atualiza a cada luta. Remontar o cartel de cada um com
		# PastFights custava perto de 700 ms nesta edição.
		var n := maxi(0, f.streak)
		var unbeaten := int(f.record["l"]) == 0
		var rk0 := w.rank_of(f)
		var score := n + (4 if unbeaten else 0)
		if (rk0 < 0 or rk0 > 40) and f.popularity < 25.0 and not w.is_followed(f) and not w.is_user_fighter(f):
			continue
		if n >= 6 and score > best_n:
			best_n = score
			best = f
	if best == null:
		return null
	var f := best
	var unbeaten := int(f.record["l"]) == 0
	var n := best_n - (4 if unbeaten else 0)
	var title := ("%s segue invicto: %s" if not f.is_female() else "%s segue invicta: %s") % [f.display_name(), Pauta.rec(f)] if unbeaten else "%s não para: %s seguidas" % [f.display_name(), Fmt.plural(n, "vitória", "vitórias")]
	var paras: Array = Materias.run(w, f, n)
	return _art("invicto", 38.0 + n * 2.0 + (8.0 if unbeaten else 0.0), title, Pauta.pick(w, [f.id, "serie"], ["Faz tempo que ninguém descobre como se vence %s.", "Cada luta aumenta a conta de %s e encurta a lista de voluntários.", "Os adversários mudam. O fim da noite de %s, não."]) % f.short_name(), paras, [f.id])


# --- A sensação, a virada e a reclamação --------------------------------------------------------

## O nome do momento (Fase): quando aparece, e o dia em que confirma ou cai.
static func _sensation(w: GameWorld) -> Variant:
	var nw: Array = w.site.get("sens_new", [])
	if nw.size() == 2 and w.week - int(nw[1]) <= 1 and int(w.site.get("sens_pub", -1)) != int(nw[0]):
		var f := w.fighter(int(nw[0]))
		if f != null and not f.retired and Fase.sensation(f):
			w.site["sens_pub"] = f.id
			var title := Pauta.pick(w, [f.id, "sens"], ["%s é a nova sensação", "Quem segura %s?", "O fenômeno %s", "Decore este nome: %s"]) % f.display_name()
			return _art("sensacao", 78.0 + f.popularity * 0.2, title, "O nome que mais se repete nas academias dos %s neste mês é o de %s." % [Matchmaker.division_name(f.division, true), f.short_name()],
				Materias.sensation(w, f), [f.id])
	for f: Fighter in w.fighters.values():
		var s: Dictionary = f.vida.get("sens", {})
		if not String(s.get("st", "")) in ["ok", "caiu"] or int(s.get("e", -9)) != w.week - 1:
			continue
		var o := w.fighter(int(s.get("o", -1)))
		if o == null:
			continue
		var b := w.bout(int(s.get("b", -1)))
		var ok := String(s.st) == "ok"
		var art := _art("sensacao", 74.0 + f.popularity * 0.25, ("Não era só barulho: %s passa por %s" if ok else "A noite em que %s caiu diante de %s") % [f.display_name(), o.display_name()],
			"A sensação da categoria pegou um nome do topo e passou no teste." if ok else "Toda sensação encontra um dia ruim. O de %s teve nome e sobrenome." % f.short_name(), Materias.sensation_end(w, f, o, b), [f.id, o.id])
		if b != null:
			art["bout"] = b.id
		return art
	return null


## Quem mudou de patamar, para cima ou para baixo, e o porquê.
static func _turn(w: GameWorld) -> Variant:
	if w.week - int(w.site.get("fase_w", -9)) < 2:
		return null
	var best: Fighter = null
	var top := 0.0
	for f: Fighter in w.fighters.values():
		if f.retired or not f.vida.has("fase"):
			continue
		# Ninguém muda de patamar numa semana: a virada só vira pauta quando já aparece.
		var since := w.week - int((f.vida.fase as Dictionary).s)
		if since > 30 or since < (1 if Fase.kind(f) in ["ma_fase", "desgaste", "voando"] else 8):
			continue
		if not _notable(w, f) or _was_seen(w, "fase", f.id, 40):
			continue
		var r := w.rank_of(f)
		var s := f.popularity * 0.5 + (22.0 if r == 0 else maxf(0.0, 16.0 - r) if r > 0 else 0.0) + (12.0 if w.is_followed(f) or w.is_user_fighter(f) else 0.0) + (8.0 if Fase.kind(f) in ["renasceu", "salto"] else (-10.0 if Fase.kind(f) == "voando" else 0.0))
		if Fase.kind(f) == String(w.site.get("fase_k", "")):
			s -= 14.0
		if s > top:
			top = s
			best = f
	if best == null or top < 24.0:
		return null
	if Fase.why(w, best) == "":
		return null
	return _art("fase", 34.0 + top * 0.55, Materias.turn_title(w, best), Materias.turn_lede(w, best), Materias.turn(w, best), [best.id])


## Queixa em público (Pedidos): a semana em que estoura e a semana em que se resolve.
static func _complaint(w: GameWorld) -> Variant:
	var best: Dictionary = {}
	var top := 0.0
	for q: Dictionary in w.site.get("queixas", []):
		var f := w.fighter(int(q.f))
		if f == null or f.retired:
			continue
		var opened := int(q.wk) == w.week and String(q.st) == "aberta"
		var closed := int(q.get("end", -1)) == w.week and String(q.st) in ["sim", "nao"]
		if not opened and not closed:
			continue
		var s := 46.0 + f.popularity * 0.4 + (6.0 if closed else 0.0)
		if s > top:
			top = s
			best = q
	if best.is_empty():
		return null
	var f := w.fighter(int(best.f))
	var ids: Array = [f.id]
	if w.fighter(int(best.get("o", -1))) != null:
		ids.append(int(best.o))
	if String(best.st) == "aberta":
		return _art("queixa", top, String(Pedidos.TITLES[best.k]) % f.display_name(), "“%s”" % best.q, Materias.complaint(w, f, best), ids)
	var end := Materias.complaint_end(w, f, best)
	return _art("queixa", top, end[0], end[1], Materias.complaint_after(w, f, best), ids) if end.size() == 2 else null


# --- Retrospectiva (primeira edição do ano) ------------------------------------------------------

static func _year_review(w: GameWorld) -> Variant:
	var y := w.year()
	if int(GameWorld.date_of(w.week - 1)["year"]) >= y:
		return null
	var items: Array = []
	for a: Dictionary in w.awards:
		if int(a["year"]) == y - 1:
			items = a["items"]
	if items.is_empty():
		return null
	var paras: Array = []
	var ids: Array = []
	for it: Dictionary in items:
		if it.has("a"):
			var fa := w.fighter(int(it["a"]))
			var fb := w.fighter(int(it["b"]))
			if fa != null and fb != null:
				paras.append("%s: %s vs %s." % [String(it["title"]), fa.display_name(), fb.display_name()])
		else:
			var f := w.fighter(int(it.get("id", -1)))
			if f != null:
				paras.append("%s: %s. %s" % [String(it["title"]), f.display_name(), Materias.year_line(w, f, y - 1)])
				ids.append(f.id)
	return _art("ano", 120.0, "O ano de %d no Combate" % (y - 1), "Os prêmios da liga e os nomes que marcaram a temporada.", paras, ids.slice(0, 2))


# --- Bastidores ---------------------------------------------------------------------------------

const GOSSIP_TRAIT := {
	"falastrao": ["%s provocou %s nas redes sociais e a resposta veio rápida.", "%s diz que ninguém da categoria aguenta três rounds na frente.",
		"%s chamou %s de \"campeão de papel\" num podcast.", "%s postou uma montagem com o cinturão de %s na própria cintura.",
		"%s apareceu na pesagem dos outros só para encarar %s."],
	"humilde": ["%s voltou à academia onde começou e deu aula para as crianças.", "%s pagou o almoço de toda a equipe depois do treino.",
		"%s visitou um hospital infantil com o cinturão da academia.", "%s mandou flores para o técnico que o descobriu.",
		"%s respondeu um por um os fãs que mandaram mensagem."],
	"disciplinado": ["%s chega ao treino todo dia às seis da manhã.", "%s cortou o açúcar de vez, até no aniversário.",
		"%s mostrou a planilha do camp: 14 semanas, nenhum dia de folga.", "%s já está no peso da próxima luta, com dois meses de antecedência."],
	"preguicoso": ["Flagra: %s num churrasco em plena semana de treino.", "%s faltou ao treino de cardio e culpou o despertador.",
		"%s apareceu na academia com dez quilos acima do peso da categoria.", "%s foi visto na balada às três da manhã, a um mês da luta."],
	"mercenario": ["%s avisou que só volta a lutar por uma bolsa maior.", "%s fechou mais um patrocínio e já usa o boné em todo lugar.",
		"%s recusou uma luta por causa de 5 mil de diferença na bolsa.", "%s lançou uma linha de roupas com o próprio apelido."],
	"guerreiro": ["%s pediu luta contra qualquer um, em qualquer data.", "%s quer lutar duas vezes no mesmo mês.",
		"%s se ofereceu como substituto de qualquer luta do próximo card.", "%s treinou com o nariz quebrado e só contou depois."],
	"nervoso": ["%s contou que não consegue dormir na semana da luta.", "%s disse que roe as unhas vendo as lutas dos outros.",
		"%s começou a meditar antes dos treinos.", "%s vomitou de nervoso no vestiário e venceu mesmo assim."],
	"frio": ["%s passou a sessão de fotos inteira sem dar um sorriso.", "%s respondeu a entrevista inteira com uma palavra por pergunta.",
		"%s dormiu no vestiário meia hora antes de entrar.", "%s nem olhou para %s na encarada."],
	"encrenqueiro": ["%s e %s tiveram que ser separados no hotel do evento.", "%s foi multado pela comissão atlética por xingar o árbitro.",
		"%s jogou uma garrafa de água em direção a %s na coletiva.", "%s brigou com um fã no aeroporto e o vídeo já tem um milhão de visualizações."],
	"showman": ["%s entrou no treino aberto fantasiado e parou a imprensa.", "%s prometeu um mortal na comemoração se vencer por nocaute.",
		"%s vai entrar na próxima luta com uma bateria de escola de samba.", "%s gravou um videoclipe com a música de entrada."],
}
const GOSSIP_ANY := ["%s adotou um cachorro e já levou para o treino.", "%s abriu uma lanchonete no bairro onde cresceu.",
	"%s lançou um podcast sobre luta.", "%s gravou um comercial de TV para uma marca de suplementos.",
	"%s virou meme depois de errar o nome do adversário na entrevista.", "%s passou o fim de semana ensinando defesa pessoal numa escola.",
	"%s começou a aprender violão para relaxar no camp.", "%s doou a bolsa da última luta para um projeto social da cidade natal.",
	"%s parou o aeroporto: fila de fãs pedindo foto.", "%s apareceu no estádio e a torcida aplaudiu de pé.",
	"%s vai ser pai pela primeira vez.", "%s se formou na faculdade de educação física entre um camp e outro.",
	"%s trocou de técnico de boxe e está treinando em outro país.", "%s fez a primeira tatuagem: o nome da avó.",
	"%s foi chamado para o elenco de um filme de ação.", "%s está passando férias na cidade natal e foi recebido com carreata.",
	"%s ganhou um prêmio de esportista do ano no estado.", "%s apareceu de faixa nova: virou faixa-preta de jiu-jitsu.",
	"%s ensinou o filho de seis anos a dar o primeiro golpe e o vídeo viralizou.", "%s decidiu morar na academia durante o camp.",
	"%s abriu a própria academia, a primeira da carreira.", "%s está estudando inglês para as entrevistas."]
const VIS_LINES := {"cabelo": "%s apareceu de cabelo novo.", "barba": "%s mudou a barba.", "ambos": "%s mudou o cabelo e a barba."}


## Mudança de visual de alguém com nome (chamado por `Development`): sai nos bastidores.
static func visual(w: GameWorld, f: Fighter, kind: String) -> void:
	if not _notable(w, f):
		return
	var v: Array = w.site.get("vis", [])
	v.append([f.id, kind])
	w.site["vis"] = v.slice(maxi(0, v.size() - 6))


static func _gossip(w: GameWorld) -> Array:
	var r := _rng(w, "bastidores")
	var out: Array = []
	var used := {}
	# O calendário (Ramadã) e a vida de quem tem nome (o que não virou matéria).
	for g: Dictionary in Vida.gossip_lines(w):
		out.append(g)
	for it: Array in w.site.get("life", []):
		if out.size() >= 3:
			break
		var lf := w.fighter(int(it[0]))
		if lf == null or used.has(lf.id) or String(it[1]) in LIFE_STORY:
			continue
		out.append({"k": "fato", "t": "%s: %s" % [lf.display_name(), String(it[2])], "f": [lf.id]})
		used[lf.id] = true
	# Visual novo de quem tem nome.
	for it: Array in w.site.get("vis", []):
		var f := w.fighter(int(it[0]))
		if f != null and not used.has(f.id) and out.size() < 2:
			out.append({"k": "fato", "t": String(VIS_LINES.get(String(it[1]), VIS_LINES["cabelo"])) % f.display_name(), "f": [f.id]})
			used[f.id] = true
	var facts := _facts(w, r)
	for i in range(facts.size()):
		var j := r.randi_range(i, facts.size() - 1)
		var tmp: Variant = facts[i]
		facts[i] = facts[j]
		facts[j] = tmp
	var gseen: Dictionary = w.site.get("gseen", {})
	for k: String in gseen.keys():
		if w.week - int(gseen[k]) > 26:
			gseen.erase(k)
	for g: Dictionary in facts:
		if out.size() >= 3:
			break
		var gk := str(hash(String(g["t"])))
		if used.has(int(g["f"][0])) or gseen.has(gk):
			continue
		out.append(g)
		used[int(g["f"][0])] = true
		gseen[gk] = w.week
	# Fofoca leve: quem tem nome, pelo jeito de cada um.
	var pool: Array = w.fighters.values().filter(func(f: Fighter) -> bool: return not f.retired and f.is_pro() and f.popularity >= 20.0 and not used.has(f.id))
	pool.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.id < b.id)
	var tries := 0
	var lines_used := {}
	while out.size() < 6 and not pool.is_empty() and tries < 16:
		tries += 1
		var f: Fighter = pool[r.randi_range(0, pool.size() - 1)]
		if used.has(f.id):
			continue
		used[f.id] = true
		var tr := _trait(f)
		var line := ""
		if tr != "" and r.randf() < 0.6:
			var opts: Array = GOSSIP_TRAIT[tr]
			line = String(opts[r.randi_range(0, opts.size() - 1)])
		else:
			line = String(GOSSIP_ANY[r.randi_range(0, GOSSIP_ANY.size() - 1)])
		if lines_used.has(line):
			continue
		lines_used[line] = true
		if line.count("%s") == 2:
			var o := _target(w, f)
			if o == null:
				continue
			out.append({"k": "fofoca", "t": line % [f.display_name(), o.display_name()], "f": [f.id, o.id]})
		else:
			out.append({"k": "fofoca", "t": line % f.display_name(), "f": [f.id]})
	w.site["gseen"] = gseen
	# Enquete da luta grande.
	var b := big_bout(w)
	if b != null:
		var fa := w.fighter(b.a)
		var fb := w.fighter(b.b)
		var p := int(round(odds(fa, fb) * 100.0 + r.randf_range(-6.0, 6.0)))
		p = clampi(p, 12, 88)
		var fav := fa if p >= 50 else fb
		out.append({"k": "enquete", "t": "Enquete do Combate: %d%% dos leitores apostam em %s na luta grande da semana." % [maxi(p, 100 - p), fav.display_name()], "f": [fav.id]})
	return out


## Com quem o falastrão implica: o rival mais quente, senão o vizinho de ranking.
static func _target(w: GameWorld, f: Fighter) -> Fighter:
	for it: Array in Rivalry.of(w, f, 12.0):
		var o: Fighter = it[0]
		if not o.retired:
			return o
	var lst: Array = w.rankings.get(f.division, [])
	var rk := lst.find(f.id)
	if rk > 0:
		return w.fighter(int(lst[rk - 1]))
	var ch := w.fighter(int(w.champions.get(f.division, -1)))
	if ch != null and ch.id != f.id:
		return ch
	return null


## Curiosidades dos números (só com quem tem nome).
static func _facts(w: GameWorld, r: RandomNumberGenerator) -> Array:
	var out: Array = []
	var y := w.year()
	var m := w.month()
	var d := GameWorld.date_of(w.week)
	var top: Array = []
	for div: String in w.rankings:
		var lst: Array = (w.rankings[div] as Array).slice(0, 10)
		var ids: Array = lst.duplicate()
		var ch := int(w.champions.get(div, -1))
		if ch >= 0:
			ids.push_front(ch)
		var fs: Array = []
		for id: int in ids:
			var f := w.fighter(id)
			if f != null and not f.retired:
				fs.append(f)
		if fs.size() >= 4:
			top.append(fs)
	for fs: Array in top:
		var by_reach: Array = fs.duplicate()
		by_reach.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.reach_cm > b.reach_cm)
		var lr: Fighter = by_reach[0]
		if lr.reach_cm - (by_reach[1] as Fighter).reach_cm >= 4:
			out.append({"k": "fato", "t": "%s tem %d cm de envergadura, a maior entre os dez primeiros da categoria." % [lr.display_name(), lr.reach_cm], "f": [lr.id]})
		var by_age: Array = fs.duplicate()
		by_age.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.age(y, m) > b.age(y, m))
		var old: Fighter = by_age[0]
		if old.age(y, m) >= 35:
			out.append({"k": "fato", "t": "Aos %d anos, %s segue entre os dez primeiros da categoria." % [old.age(y, m), old.display_name()], "f": [old.id]})
		var yg: Fighter = by_age.back()
		if yg.age(y, m) <= 25:
			out.append({"k": "fato", "t": "Com %d anos, %s é o nome mais jovem entre os dez primeiros da categoria." % [yg.age(y, m), yg.display_name()], "f": [yg.id]})
		for f: Fighter in fs:
			if f.fights() >= 14 and int(f.record.get("sub_l", 0)) == 0 and r.randf() < 0.35:
				out.append({"k": "fato", "t": "Em %s, %s nunca perdeu por finalização." % [Fmt.plural(f.fights(), "luta", "lutas"), f.display_name()], "f": [f.id]})
			elif f.fights() >= 14 and int(f.record.get("ko_l", 0)) == 0 and r.randf() < 0.35:
				out.append({"k": "fato", "t": "Em %s, %s nunca perdeu por nocaute." % [Fmt.plural(f.fights(), "luta", "lutas"), f.display_name()], "f": [f.id]})
			var r1 := 0
			for h: Dictionary in f.history:
				if String(h.get("res", "")) == "V" and String(h.get("method", "DEC")) != "DEC" and int(h.get("round", 3)) == 1:
					r1 += 1
			if r1 >= 3:
				out.append({"k": "fato", "t": "%s já tem %s no primeiro round." % [f.display_name(), Fmt.plural(r1, "vitória", "vitórias")], "f": [f.id]})
			if int(d["day"]) <= 7 and f.birth_month == int(d["month"]):
				out.append({"k": "fato", "t": "%s completa %d anos este mês." % [f.display_name(), y - f.birth_year], "f": [f.id]})
		# Mesma cidade.
		for i in fs.size():
			for j in range(i + 1, fs.size()):
				var a: Fighter = fs[i]
				var b: Fighter = fs[j]
				if a.city != "" and a.city == b.city and a.nation == b.nation:
					out.append({"k": "fato", "t": "%s e %s são da mesma cidade: %s." % [a.display_name(), b.display_name(), a.city], "f": [a.id, b.id]})
	return out


# --- Ranking peso por peso ----------------------------------------------------------------------

## O site reproduz a lista publicada pela liga. A comparação mensal usa
## os mesmos atletas e critérios da tela de rankings, inclusive no feminino.
static func p4p_score(w: GameWorld, f: Fighter) -> float:
	return float(Rankings.p4p_details(w, f).get("score", -INF))


static func p4p(w: GameWorld, fem: bool, n: int = -1) -> Array:
	var ids := Rankings.p4p(w, "f" if fem else "m")
	return ids.slice(0, n if n > 0 else ids.size()).map(func(id: int) -> Fighter: return w.fighter(id))


## Quanto subiu (+) ou caiu (-) desde a edição passada; 99 = estreia na lista.
static func p4p_move(w: GameWorld, fem: bool, f: Fighter, pos: int) -> int:
	var prev: Array = (w.site.get("p4p0", {}) as Dictionary).get("f" if fem else "m", [])
	if prev.is_empty():
		return 0
	# IDs no JSON de saves antigos voltam como float. Array.find exige o
	# mesmo tipo e marcaria todos os atletas como novos ao reabrir o jogo.
	for i in prev.size():
		if int(prev[i]) == f.id:
			return i - pos
	return 99


# --- Listas -------------------------------------------------------------------------------------

## As listas do site: [{"t": título, "rows": [[Fighter ou null, texto, valor, bandeira]]}].
static func lists(w: GameWorld) -> Array:
	var y := w.year()
	var m := w.month()
	var act: Array = w.fighters.values().filter(func(f: Fighter) -> bool: return not f.retired and f.is_pro())
	var out: Array = []
	out.append(_list("Invictos", act.filter(func(f: Fighter) -> bool: return int(f.record["l"]) == 0 and int(f.record["w"]) >= 5),
		func(f: Fighter) -> float: return float(f.record["w"]), func(f: Fighter) -> String: return f.record_text()))
	out.append(_list("Maiores sequências em atividade", act.filter(func(f: Fighter) -> bool: return f.streak >= 3),
		func(f: Fighter) -> float: return float(f.streak), func(f: Fighter) -> String: return Fmt.plural(f.streak, "vitória", "vitórias")))
	out.append(_list("Nocauteadores", act, func(f: Fighter) -> float: return float(f.record.get("ko_w", 0)),
		func(f: Fighter) -> String: return Fmt.plural(int(f.record.get("ko_w", 0)), "nocaute", "nocautes")))
	out.append(_list("Finalizadores", act, func(f: Fighter) -> float: return float(f.record.get("sub_w", 0)),
		func(f: Fighter) -> String: return Fmt.plural(int(f.record.get("sub_w", 0)), "finalização", "finalizações")))
	out.append(_list("Os mais populares", act, func(f: Fighter) -> float: return f.popularity, func(f: Fighter) -> String: return w.rank_text(f)))
	# Dinheiro e redes (1.56.0): quem mais ganhou no ano (no começo do ano, o ano passado) e quem
	# mais tem seguidores.
	var ey := y if m >= 4 else y - 1
	var earners := Fortuna.top_earners(w, ey, 5)
	if not earners.is_empty():
		out.append({"t": "Mais bem pagos de %d" % ey, "rows": earners.map(func(it: Array) -> Array: return [it[1], (it[1] as Fighter).display_name(), Fmt.money(float(it[0])), (it[1] as Fighter).nation])})
	out.append(_list("Mais seguidos nas redes", act.filter(func(f: Fighter) -> bool: return f.popularity >= 30.0), func(f: Fighter) -> float: return float(Social.followers(f)),
		func(f: Fighter) -> String: return Social.followers_text(f)))
	out.append(_list("Veteranos na ativa", act.filter(func(f: Fighter) -> bool: return f.fights() >= 10),
		func(f: Fighter) -> float: return float(f.age(y, m)) + f.fights() * 0.01, func(f: Fighter) -> String: return Fmt.plural(f.age(y, m), "ano", "anos")))
	# Academias e países com mais nomes entre os 15 do ranking (campeão incluído).
	var teams := {}
	var nations := {}
	for f: Fighter in act:
		var rk := w.rank_of(f)
		if rk < 0 or rk > 15:
			continue
		var v := 1
		if f.team_id >= 0:
			teams[f.team_id] = int(teams.get(f.team_id, 0)) + v
		nations[f.nation] = int(nations.get(f.nation, 0)) + v
	var tr: Array = []
	for tid: int in teams:
		var t := w.team(tid)
		if t != null:
			tr.append([null, t.name, int(teams[tid]), ""])
	tr.sort_custom(func(a: Array, b: Array) -> bool: return int(a[2]) > int(b[2]) or (int(a[2]) == int(b[2]) and String(a[1]) < String(b[1])))
	out.append({"t": "Academias mais fortes", "rows": tr.slice(0, 5).map(func(a: Array) -> Array: return [null, a[1], Fmt.plural(int(a[2]), "nome no ranking", "nomes no ranking"), ""])})
	var nr: Array = []
	for code: String in nations:
		nr.append([null, DataDB.nation_name(code), int(nations[code]), code])
	nr.sort_custom(func(a: Array, b: Array) -> bool: return int(a[2]) > int(b[2]) or (int(a[2]) == int(b[2]) and String(a[3]) < String(b[3])))
	out.append({"t": "Países mais fortes", "rows": nr.slice(0, 5).map(func(a: Array) -> Array: return [null, a[1], Fmt.plural(int(a[2]), "nome no ranking", "nomes no ranking"), a[3]])})
	return out


static func _list(title: String, pool: Array, key: Callable, text: Callable) -> Dictionary:
	var lst: Array = pool.filter(func(f: Fighter) -> bool: return float(key.call(f)) > 0.0)
	lst.sort_custom(func(a: Fighter, b: Fighter) -> bool: return float(key.call(a)) > float(key.call(b)) or (float(key.call(a)) == float(key.call(b)) and a.id < b.id))
	return {"t": title, "rows": lst.slice(0, 5).map(func(f: Fighter) -> Array: return [f, f.display_name(), String(text.call(f)), f.nation])}
