class_name Combate
extends RefCounted
## Combate: o site de MMA dentro do jogo. A edição da semana tem no máximo quatro matérias, só sobre
## gente que o jogador conhece ou sobre o cinturão (`combate_semana.gd`), assinadas por três vozes
## fixas (`combate_vozes.gd`). Junto vão até duas notas de números. Peso por peso, listas, promessas e
## aposentados são lidos do mundo na hora. Nada aqui usa o sorteio do mundo.
##
## w.site = {"ed": [{"wk", "a": [matéria], "g": [nota]}], "p4p": {"m": [ids], "f": [ids]}, "p4p0": {...},
##           "seen": {"adeus": {"id": semana}, ...}, "pecas": {id da peça: semana}, "falas": [frases já usadas],
##           "lutas": {id da luta marcada: 1}, "baixas": [quem saiu de uma luta], "vis": [[id, tipo]],
##           "last": semana da última edição, "ent_w": semana da última entrevista}
## matéria = {"k": tipo, "t": título, "l": linha fina, "p": [parágrafos], "f": [ids], "s": peso, "wk",
##            "by": autor, "pc": peça, "why": por que ela interessa ao jogador}
## A entrevista inclui "qa": [{q, a}]. A matéria sobre uma luta guarda "bout" e o nome "ev" do evento,
## inclusive em caso de revanche. nota = {"k": "fato|enquete", "t": texto, "f": [ids]}

const Semana := preload("res://scripts/systems/combate_semana.gd")
const Circle := preload("res://scripts/systems/combate_circulo.gd")
const Voices := preload("res://scripts/systems/combate_vozes.gd")

## Edições guardadas no save.
const KEEP := 12
## Notas de números por edição.
const NOTES := 2
## Os tipos de hoje e os que só existem em edições de saves antigos.
const KIND_NAMES := {"resultado": "Resultado", "previa": "Prévia", "anuncio": "Luta marcada", "baixa": "Fora da luta", "perfil": "Perfil",
	"adeus": "Aposentadoria", "ano": "Retrospectiva", "rivalidade": "Rivalidade", "vida": "Vida", "noite": "A noite", "coluna": "Coluna", "saida": "Mudança",
	"sensacao": "A sensação", "fase": "Carreira", "queixa": "Reclamação", "entrevista": "Entrevista",
	"analise": "Análise", "promessa": "Promessa", "memoria": "Memória", "invicto": "Sequência",
	"raiox": "Raio X", "duelo": "Duelo de estilos", "radar": "Radar", "bastidor": "Na academia"}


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
	return ed.back() if not ed.is_empty() else {}


static func ensure(w: GameWorld) -> void:
	var ed := editions(w)
	if ed.is_empty() or int((ed.back() as Dictionary).get("wk", -1)) != w.week:
		week(w)


## Todas as matérias guardadas, da mais nova para a mais antiga.
static func articles(w: GameWorld) -> Array:
	var out: Array = []
	var ed := editions(w)
	for i in range(ed.size() - 1, -1, -1):
		out.append_array((ed[i] as Dictionary).get("a", []))
	return out


static func kind_name(k: String) -> String:
	return I18n.t(String(KIND_NAMES.get(k, "Notícia")))


# --- A edição da semana ----------------------------------------------------------------------

## Fecha a edição da semana (chamado no fim de `Career.advance_week`).
static func week(w: GameWorld) -> void:
	var ed: Array = editions(w).filter(func(e: Dictionary) -> bool: return int(e.get("wk", -1)) != w.week)
	var circle := Circle.of(w)
	# O plantão da semana: resultados, lutas anunciadas e ranking de quem interessa.
	if int(w.site.get("wire", -1)) != w.week:
		w.site["wire"] = w.week
		Noticiario.week(w, circle)
	Pauta.press(true)
	var lst: Array = Semana.close(w, circle)
	Pauta.press(false)
	var year: Variant = _year_review(w)
	if year != null:
		lst.push_front(year)
		lst = lst.slice(0, Semana.MAX)
	_remember(w, lst)
	ed.append({"wk": w.week, "a": lst, "g": _notes(w, circle)})
	w.site["ed"] = ed.slice(maxi(0, ed.size() - KEEP))
	w.site["vis"] = []
	w.site["life"] = []
	w.site["baixas"] = []
	w.site["last"] = w.week
	# A seta do peso por peso compara com o mês passado.
	if w.week % 4 == 0 or not w.site.has("p4p0"):
		w.site["p4p0"] = w.site.get("p4p", {})
	w.site["p4p"] = {"m": p4p(w, false).map(func(f: Fighter) -> int: return f.id), "f": p4p(w, true).map(func(f: Fighter) -> int: return f.id)}


## O que não pode voltar tão cedo: a peça, o assunto da pessoa e a frase que ela disse. Só conta o que
## entrou de fato na edição.
static func _remember(w: GameWorld, lst: Array) -> void:
	var seen: Dictionary = w.site.get("seen", {})
	var used: Dictionary = w.site.get("pecas", {})
	for k: String in used.keys():
		if w.week - int(used[k]) > Voices.REST * 4:
			used.erase(k)
	var said: Array = w.site.get("falas", [])
	for a: Dictionary in lst:
		var k := String(a["k"])
		if a.has("pc"):
			used[String(a.pc)] = w.week
		said.append_array(a.get("said", []))
		a.erase("said")
		for t: String in a["p"]:
			if t.begins_with("“"):
				said.append(t.get_slice("”", 0).substr(1))
		for q: Dictionary in a.get("qa", []):
			said.append(String(q.a))
		if k == "entrevista":
			w.site["ent_w"] = w.week
		if (a["f"] as Array).is_empty():
			continue
		var ids: Array = [int(a["f"][0])]
		if k == "rivalidade":
			ids = [mini(int(a.f[0]), int(a.f[1]))]
		elif k == "fase":
			w.site["fase_k"] = Fase.kind(w.fighter(ids[0]))
			w.site["fase_w"] = w.week
		var key := "fila" if k == "coluna" else k
		if key in ["perfil", "rivalidade", "fase", "adeus", "fila", "sensacao", "entrevista"]:
			var m: Dictionary = seen.get(key, {})
			m[str(ids[0])] = w.week
			seen[key] = m
	w.site["seen"] = seen
	w.site["pecas"] = used
	w.site["falas"] = said.slice(maxi(0, said.size() - 60))


## Alguém saiu de uma luta marcada (chamado por `Career.cancel_bout`, já com o substituto, se houver).
## Só guarda o que a edição da semana pode usar: a liga principal, a equipe do jogador e quem ele segue.
static func withdrawn(w: GameWorld, b: Bout, out_id: int, stay_id: int, reason: String, sub_id: int, lost_belt: bool) -> void:
	var gone := w.fighter(out_id)
	var stay := w.fighter(stay_id)
	var ev := w.event(b.event_id)
	if gone == null or stay == null or ev == null:
		return
	var close := func(f: Fighter) -> bool: return w.is_user_fighter(f) or w.is_followed(f)
	if ev.tier != 2 and not close.call(gone) and not close.call(stay):
		return
	var lst: Array = w.site.get("baixas", [])
	lst.append({"f": out_id, "o": stay_id, "ev": ev.name, "why": reason, "wk0": b.week, "s": sub_id, "t": lost_belt, "b": b.id})
	w.site["baixas"] = lst.slice(maxi(0, lst.size() - 24))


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


# --- A luta grande da semana ---------------------------------------------------------------------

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


## Chance (0 a 1) de `a` vencer `b` pelo que o público enxerga: rating, nível e, com o mundo na mão, a idade de hoje.
static func odds(fa: Fighter, fb: Fighter, w: GameWorld = null) -> float:
	var d := (fa.rating - fb.rating) + (fa.level() - fb.level()) * 6.0
	if w != null:
		d += Ritmo.IDADE_ELO * (Ritmo.anos(w.age_of(fb)) - Ritmo.anos(w.age_of(fa)))
	return clampf(1.0 / (1.0 + pow(10.0, -d / 400.0)), 0.08, 0.92)


## Cartões dos juízes: "29-28, 29-28, 28-29".
static func _cards(b: Bout) -> String:
	var parts: Array = []
	for c: Variant in b.result.get("cards", []):
		if c is Array and (c as Array).size() >= 2:
			parts.append("%d-%d" % [int(c[0]), int(c[1])])
	return ", ".join(parts)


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


# --- Promessas e aposentados ---------------------------------------------------------------------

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


static func retirees(w: GameWorld, weeks: int = 104) -> Array:
	var lst: Array = w.fighters.values().filter(func(f: Fighter) -> bool:
		return f.retired and f.retired_week >= 0 and w.week - f.retired_week <= weeks and (f.titles_won > 0 or f.popularity >= 30.0 or (f.fights() >= 15 and float(f.record["w"]) >= f.fights() * 0.6)))
	lst.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.retired_week > b.retired_week or (a.retired_week == b.retired_week and a.popularity > b.popularity))
	return lst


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
	var art := _art("ano", 120.0, "O ano de %d no Combate" % (y - 1), "Os prêmios da liga e os nomes que marcaram a temporada.", paras, ids.slice(0, 2))
	art["wk"] = w.week
	art["by"] = "livia"
	art["why"] = I18n.t("Temporada")
	return art


# --- Notas ---------------------------------------------------------------------------------------

const VIS_LINES := {"cabelo": "%s apareceu de cabelo novo.", "barba": "%s mudou a barba.", "ambos": "%s mudou o cabelo e a barba."}


## Mudança de visual de alguém com nome (chamado por `Development`): sai nas notas.
static func visual(w: GameWorld, f: Fighter, kind: String) -> void:
	if not _notable(w, f):
		return
	var v: Array = w.site.get("vis", [])
	v.append([f.id, kind])
	w.site["vis"] = v.slice(maxi(0, v.size() - 6))


## Até duas notas curtas e a enquete da luta grande. Nada inventado: a vida que a ficha registrou, o visual
## que mudou e os números da carreira, sempre de alguém do círculo do jogador.
static func _notes(w: GameWorld, circle: Dictionary) -> Array:
	var out: Array = []
	var used := {}
	var add := func(ids: Array, text: String) -> void:
		if out.size() < NOTES and circle.has(int(ids[0])) and float(circle[int(ids[0])].w) >= Noticiario.CLOSE and not used.has(int(ids[0])):
			out.append({"k": "fato", "t": text, "f": ids})
			used[int(ids[0])] = true
	for it: Array in w.site.get("life", []):
		var lf := w.fighter(int(it[0]))
		if lf != null and not Semana.LIFE.has(String(it[1])):
			add.call([lf.id], Vida.told(lf, String(it[2])))
	for it: Array in w.site.get("vis", []):
		var f := w.fighter(int(it[0]))
		if f != null:
			add.call([f.id], String(VIS_LINES.get(String(it[1]), VIS_LINES["cabelo"])) % f.display_name())
	var gseen: Dictionary = w.site.get("gseen", {})
	for k: String in gseen.keys():
		if w.week - int(gseen[k]) > 26:
			gseen.erase(k)
	if out.size() < NOTES:
		var r := _rng(w, "notas")
		# Número só interessa em cima da hora: quem luta nesta semana, quem lutou na passada ou é da casa.
		var facts := _facts(w, r).filter(func(g: Dictionary) -> bool: return _on_now(w, w.fighter(int(g.f[0])), circle) and not gseen.has(str(hash(String(g.t)))))
		if not facts.is_empty():
			var g: Dictionary = facts[r.randi_range(0, facts.size() - 1)]
			if not used.has(int(g.f[0])):
				out.append(g)
				gseen[str(hash(String(g["t"])))] = w.week
	w.site["gseen"] = gseen
	# Enquete da luta grande.
	var b := big_bout(w)
	if b != null and w.event(b.event_id).tier == 2 and (b.title or circle.has(b.a) or circle.has(b.b)):
		var fa := w.fighter(b.a)
		var fb := w.fighter(b.b)
		var p := clampi(roundi(odds(fa, fb) * 100.0 + _rng(w, "enquete").randf_range(-6.0, 6.0)), 12, 88)
		var fav := fa if p >= 50 else fb
		out.append({"k": "enquete", "t": "Enquete do Combate: %d%% dos leitores apostam em %s na luta grande da semana." % [maxi(p, 100 - p), fav.display_name()], "f": [fav.id]})
	return out


static func _on_now(w: GameWorld, f: Fighter, circle: Dictionary) -> bool:
	if f == null or not circle.has(f.id):
		return false
	var b := w.bout(f.bout_id)
	return w.is_user_fighter(f) or f.last_fight_week == w.week - 1 or (b != null and b.status == "marcada" and b.week == w.week)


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
