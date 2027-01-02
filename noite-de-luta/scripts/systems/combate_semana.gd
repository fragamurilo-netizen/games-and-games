extends RefCounted
## A reunião de pauta do Combate. Junta o que aconteceu na semana com gente que o jogador conhece
## (`combate_circulo.gd`) ou com o cinturão, põe em ordem de importância e entrega no máximo quatro
## matérias às três vozes (`combate_vozes.gd`). Todo assunto entra por um fato novo: um resultado, uma
## luta marcada, uma queixa, uma saída, uma despedida. Semana sem fato sai com menos matérias, ou com
## nenhuma. Nada aqui sorteia: o mundo não muda por causa do jornal.

const Circle := preload("res://scripts/systems/combate_circulo.gd")
const Facts := preload("res://scripts/systems/combate_fatos.gd")
const Voices := preload("res://scripts/systems/combate_vozes.gd")
const Desk := preload("res://scripts/systems/combate_redacao.gd")

## Matérias por edição, no máximo.
const MAX := 4
## Assunto com nota abaixo desta é de outra pessoa: não vira matéria nem em semana vazia.
const FLOOR := 52.0
## Quantas do mesmo assunto cabem numa edição (fora daqui, uma).
const CAP := {"resultado": 2}
## Nota de cada assunto: a base e quanto pesa a ligação com o jogador (`Circle.WEIGHT`).
const BASE := {"resultado": [30.0, 1.0], "previa": [25.0, 1.0], "marcada": [16.0, 1.0], "queixa": [25.0, 1.0], "resposta": [28.0, 1.0],
	"baixa": [26.0, 1.0], "adeus": [28.0, 1.0], "saida": [24.0, 1.0], "fase": [20.0, 0.65], "sensacao": [30.0, 0.8], "rivalidade": [14.0, 0.7],
	"fila": [54.0, 0.1], "noite": [62.0, 0.3], "vida": [22.0, 0.7], "perfil": [2.0, 0.8], "entrevista": [36.0, 0.35]}
## O peso do cinturão da liga principal, mesmo sem ninguém conhecido na luta.
const BELT := 44.0
## Semanas entre duas entrevistas, e até o mesmo atleta voltar.
const TALK_GAP := 3
const TALK_AGAIN := 26


## As matérias da semana, da mais importante para a menos.
static func close(w: GameWorld, circle: Dictionary) -> Array:
	var ideas: Array = []
	_results(w, circle, ideas)
	_previews(w, circle, ideas)
	_booked(w, circle, ideas)
	_complaints(w, circle, ideas)
	_withdrawals(w, circle, ideas)
	_farewells(w, circle, ideas)
	_departures(w, circle, ideas)
	_careers(w, circle, ideas)
	_feuds(w, circle, ideas)
	_queue(w, circle, ideas)
	_night(w, circle, ideas)
	_life(w, circle, ideas)
	_profile(w, circle, ideas)
	_talk(w, circle, ideas)
	ideas.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return float(x.s) > float(y.s) if float(x.s) != float(y.s) else int(x.n) < int(y.n))
	var out: Array = []
	var busy := {}
	var used := {}
	var told := {}
	for it: Dictionary in ideas:
		if out.size() >= MAX or float(it.s) < FLOOR:
			break
		var c := String(it.c)
		if int(used.get(c, 0)) >= int(CAP.get(c, 1)):
			continue
		if not bool(it.own) and c != "noite" and told.has(int(it.f[0])):
			continue
		var art := _write(w, it, busy)
		if art.is_empty():
			continue
		out.append(art)
		used[c] = int(used.get(c, 0)) + 1
		busy[art.by] = int(busy.get(art.by, 0)) + 1
		for id: int in (it.f if c in ["resultado", "previa", "marcada", "baixa"] else [it.f[0]]):
			told[id] = true
	return out


## Põe um assunto na mesa. `facts` só roda se o assunto chegar a ser escrito.
static func _idea(ideas: Array, circle: Dictionary, c: String, shown: String, ids: Array, facts: Callable, extra: float = 0.0, more: Dictionary = {}) -> void:
	var why := Circle.best(circle, ids)
	if why.is_empty():
		if not bool(more.get("belt", false)):
			return
		why = {"r": "cinturao", "w": BELT, "m": -1, "f": ids[0]}
	var it := {"c": c, "k": shown, "f": ids, "d": facts, "why": why, "own": false, "n": ideas.size(),
		"s": float(BASE[c][0]) + float(why.w) * float(BASE[c][1]) + extra}
	it.merge(more, true)
	ideas.append(it)


static func _write(w: GameWorld, it: Dictionary, busy: Dictionary) -> Dictionary:
	var d: Dictionary = (it.d as Callable).call()
	if d.is_empty():
		return {}
	var art := {}
	if d.has("pronta"):
		# Perfil e entrevista chegam montados. O resto passa pelas três vozes.
		art = d.pronta
	else:
		var piece := Voices.write(w, String(it.c), d, busy, bool(it.own))
		if piece.is_empty():
			return {}
		art = Combate._art(String(it.k), float(it.s), String(piece.t), String(piece.l), piece.p, it.f)
		art["by"] = piece.by
		art["pc"] = piece.pc
		art["said"] = [d.get("fala", ""), d.get("fala_o", "")].filter(func(t: String) -> bool: return t != "")
	art["k"] = String(it.k)
	art["s"] = snappedf(float(it.s), 0.1)
	art["wk"] = w.week
	art["why"] = Circle.tag(w, it.why)
	var b: Bout = it.get("b")
	if b != null:
		art["bout"] = b.id
		art["ev"] = w.event(b.event_id).name if w.event(b.event_id) != null else ""
		if String(it.c) == "previa":
			art["poll"] = roundi(Combate.odds(w.fighter(int(it.f[0])), w.fighter(int(it.f[1])), w) * 100.0)
		elif String(it.c) == "resultado":
			var clip := Desk.highlight(w, b)
			if not clip.is_empty():
				art["cue"] = clip.cue
	if bool(it.own) and String(it.c) == "resultado":
		# O que o atleta de quem joga disse na pesagem, na coletiva e no microfone.
		(art["p"] as Array).append_array(Noticiario.voices(w, b))
	return art


# --- As lutas ------------------------------------------------------------------------------------

## Uma luta que já aconteceu, do jeito que a edição a contaria.
static func result_idea(w: GameWorld, circle: Dictionary, b: Bout, ideas: Array) -> void:
	var fa := w.fighter(b.a)
	var fb := w.fighter(b.b)
	var ev := w.event(b.event_id)
	if fa == null or fb == null or ev == null:
		return
	var top := ev.tier == 2
	var win := int(b.result.get("winner_id", -1))
	var ids: Array = [b.other(win), win] if win >= 0 else [b.a, b.b]
	ids.reverse()
	_idea(ideas, circle, "resultado", "resultado", ids, func() -> Dictionary: return Facts.luta(w, b),
		(24.0 if b.title and top else 0.0) + (8.0 if b.main_event and top else 0.0) + (10.0 if b.press.has("t") else 0.0),
		{"b": b, "belt": b.title and top, "own": w.is_user_fighter(fa) or w.is_user_fighter(fb)})


static func _results(w: GameWorld, circle: Dictionary, ideas: Array) -> void:
	for ev: FightEvent in Calendar.events_in_week(w, w.week - 1):
		for bid: int in ev.bouts:
			var b := w.bout(bid)
			if b != null and b.status == "feita":
				result_idea(w, circle, b, ideas)


## O lado que interessa ao jogador vem primeiro; sem ninguém dele, o mais bem colocado.
static func _sides(w: GameWorld, circle: Dictionary, b: Bout) -> Array:
	var wa := float((circle.get(b.a, {}) as Dictionary).get("w", 0.0))
	var wb := float((circle.get(b.b, {}) as Dictionary).get("w", 0.0))
	if wa == wb:
		var ra := w.rank_of(w.fighter(b.a))
		var rb := w.rank_of(w.fighter(b.b))
		return [b.a, b.b] if rb < 0 or (ra >= 0 and ra <= rb) else [b.b, b.a]
	return [b.a, b.b] if wa > wb else [b.b, b.a]


static func _previews(w: GameWorld, circle: Dictionary, ideas: Array) -> void:
	for ev: FightEvent in Calendar.events_in_week(w, w.week):
		for bid: int in ev.bouts:
			var b := w.bout(bid)
			if b == null or b.status != "marcada" or w.fighter(b.a) == null or w.fighter(b.b) == null:
				continue
			var ids := _sides(w, circle, b)
			var top := ev.tier == 2
			_idea(ideas, circle, "previa", "previa", ids, func() -> Dictionary: return Facts.confronto(w, b, w.fighter(ids[0]), w.fighter(ids[1])),
				(24.0 if b.title and top else 0.0) + (8.0 if b.main_event and top else 0.0),
				{"b": b, "belt": b.title and top, "own": w.is_user_fighter(w.fighter(ids[0]))})


## As lutas que entraram na agenda desde a edição passada. `site.lutas` guarda as já conhecidas.
static func _booked(w: GameWorld, circle: Dictionary, ideas: Array) -> void:
	var old: Dictionary = w.site.get("lutas", {})
	var now := {}
	for ev: FightEvent in w.events.values():
		if ev.done or ev.week < w.week + 2 or ev.week > w.week + 16:
			continue
		for bid: int in ev.bouts:
			var b := w.bout(bid)
			if b == null or b.status != "marcada" or w.fighter(b.a) == null or w.fighter(b.b) == null:
				continue
			var belt := b.title and ev.tier == 2
			if not (belt or circle.has(b.a) or circle.has(b.b)):
				continue
			now[str(b.id)] = 1
			if old.has(str(b.id)):
				continue
			var ids := _sides(w, circle, b)
			_idea(ideas, circle, "marcada", "anuncio", ids, func() -> Dictionary: return Facts.confronto(w, b, w.fighter(ids[0]), w.fighter(ids[1])),
				24.0 if belt else 0.0, {"b": b, "belt": belt})
	w.site["lutas"] = now


## Quem saiu de uma luta marcada (`Combate.withdrawn`).
static func _withdrawals(w: GameWorld, circle: Dictionary, ideas: Array) -> void:
	for it: Dictionary in w.site.get("baixas", []):
		var row := it
		var more := {"belt": bool(it.get("t", false))}
		var b := w.bout(int(it.get("b", -1)))
		if b != null and b.status == "marcada":
			more["b"] = b
		_idea(ideas, circle, "baixa", "baixa", [int(it.f), int(it.o)], func() -> Dictionary: return Facts.baixa(w, row), 14.0 if bool(it.get("t", false)) else 0.0, more)


# --- As pessoas ----------------------------------------------------------------------------------

static func _complaints(w: GameWorld, circle: Dictionary, ideas: Array) -> void:
	for q: Dictionary in w.site.get("queixas", []):
		var f := w.fighter(int(q.f))
		if f == null or f.retired:
			continue
		var row := q
		var ids: Array = [f.id]
		if w.fighter(int(q.get("o", -1))) != null:
			ids.append(int(q.o))
		if int(q.wk) == w.week and String(q.st) == "aberta":
			_idea(ideas, circle, "queixa", "queixa", ids, func() -> Dictionary: return Facts.queixa(w, f, row))
		elif int(q.get("end", -1)) == w.week and String(q.st) in ["sim", "nao"]:
			_idea(ideas, circle, "resposta", "queixa", ids, func() -> Dictionary: return Facts.queixa(w, f, row))


static func _farewells(w: GameWorld, circle: Dictionary, ideas: Array) -> void:
	var since := int(w.site.get("last", w.week - 1))
	for f: Fighter in w.fighters.values():
		if not f.retired or f.retired_week < maxi(0, since) or Combate._was_seen(w, "adeus", f.id, 20):
			continue
		_idea(ideas, circle, "adeus", "adeus", [f.id], func() -> Dictionary: return Facts.adeus(w, f), minf(20.0, f.titles_won * 5.0), {"belt": f.titles_won > 0})


## Quem deixou a academia do jogador, ou a liga dele.
static func _departures(w: GameWorld, circle: Dictionary, ideas: Array) -> void:
	var since := maxi(0, int(w.site.get("last", w.week - 1)))
	if not w.is_president():
		if w.user_team_id < 0 or w.role == "atleta":
			return
		for it: Array in Alumni.of_team(w, w.user_team_id):
			var f: Fighter = it[0]
			var st: Dictionary = it[1]
			if f.retired or int(st.get("e", -1)) < since:
				continue
			_idea(ideas, circle, "saida", "saida", [f.id], func() -> Dictionary: return Facts.saida(w, f, st))
		return
	for m: Dictionary in Promotions.movements(w):
		if int(m.week) < since:
			break
		var f := w.fighter(int(m.id))
		if String(m.kind) != "saida" or f == null or f.retired or (f.titles_won == 0 and f.popularity < 40.0):
			continue
		var st := {"cause": String(m.reason), "to": Houses.name_of(String(m.get("x", "")))}
		_idea(ideas, circle, "saida", "saida", [f.id], func() -> Dictionary: return Facts.saida(w, f, st))


## Quem mudou de patamar (Fase) e a sensação do momento.
static func _careers(w: GameWorld, circle: Dictionary, ideas: Array) -> void:
	var rested := w.week - int(w.site.get("fase_w", -9)) >= 2
	for id: int in circle:
		var f := w.fighter(id)
		if f.retired:
			continue
		if rested and f.vida.has("fase"):
			# Ninguém muda de patamar numa semana: a virada só vira pauta quando já aparece.
			var since := w.week - int((f.vida.fase as Dictionary).s)
			var k := Fase.kind(f)
			if since <= 30 and since >= (1 if k in ["ma_fase", "desgaste", "voando"] else 8) and not Combate._was_seen(w, "fase", id, 40) and Fase.why(w, f) != "":
				_idea(ideas, circle, "fase", "fase", [id], func() -> Dictionary: return Facts.fase(w, f), -12.0 if k == String(w.site.get("fase_k", "")) else 0.0)
		var s: Dictionary = f.vida.get("sens", {})
		if String(s.get("st", "")) in ["ok", "caiu"] and int(s.get("e", -9)) == w.week - 1 and w.rank_of(f) != 0:
			var o := w.fighter(int(s.get("o", -1)))
			if o != null:
				var more := {}
				if w.bout(int(s.get("b", -1))) != null:
					more["b"] = w.bout(int(s.b))
				_idea(ideas, circle, "sensacao", "sensacao", [id, o.id], func() -> Dictionary: return Facts.sensacao_fim(w, f, o), 0.0, more)
	var fresh: Array = w.site.get("sens_new", [])
	if fresh.size() == 2 and w.week - int(fresh[1]) <= 1:
		var n := w.fighter(int(fresh[0]))
		# Quem já teve cinturão não é novidade para ninguém.
		if n != null and not n.retired and n.titles_won == 0 and w.rank_of(n) != 0 and Fase.sensation(n) and not Combate._was_seen(w, "sensacao", n.id, 60):
			_idea(ideas, circle, "sensacao", "sensacao", [n.id], func() -> Dictionary: return Facts.sensacao(w, n))


static func _feuds(w: GameWorld, circle: Dictionary, ideas: Array) -> void:
	for k: String in w.rivalries:
		var e: Dictionary = w.rivalries[k]
		var heat := float(e.get("heat", 0.0))
		if heat < 30.0 or int(e.get("last", -99)) < w.week - 3:
			continue
		var ids: Array = [int(k.get_slice(":", 0)), int(k.get_slice(":", 1))]
		var fa := w.fighter(ids[0])
		var fb := w.fighter(ids[1])
		if fa == null or fb == null or fa.retired or fb.retired or Combate._was_seen(w, "rivalidade", mini(fa.id, fb.id), 12):
			continue
		if float((circle.get(fb.id, {}) as Dictionary).get("w", 0.0)) > float((circle.get(fa.id, {}) as Dictionary).get("w", 0.0)):
			ids.reverse()
		_idea(ideas, circle, "rivalidade", "rivalidade", ids, func() -> Dictionary: return Facts.rivalidade(w, w.fighter(ids[0]), w.fighter(ids[1]), e), heat * 0.25)


## Uma vez por mês, quem merece a próxima disputa: primeiro nas categorias da equipe.
static func _queue(w: GameWorld, circle: Dictionary, ideas: Array) -> void:
	if w.week % 4 != 2:
		return
	var divs: Array = []
	for f: Fighter in w.user_fighters():
		if w.champions.has(f.division) and not divs.has(f.division) and w.rank_of(f) >= 0:
			divs.append(f.division)
	var ours := divs.size()
	var rest: Array = w.champions.keys()
	rest.sort()
	for i in rest.size():
		var div: String = rest[(int(w.week / 4.0) + i) % rest.size()]
		if not divs.has(div):
			divs.append(div)
	for i in divs.size():
		var div: String = divs[i]
		var champ := w.fighter(int(w.champions.get(div, -1)))
		if champ == null or champ.retired or Combate._was_seen(w, "fila", champ.id, 16):
			continue
		var cb := w.bout(champ.bout_id)
		if cb != null and cb.status == "marcada" and cb.title:
			continue
		var line := Rankings.title_queue(w, div, 5).filter(func(f: Fighter) -> bool: return f.id != champ.id)
		if line.size() < 2:
			continue
		var best: Fighter = line[0]
		var second: Fighter = line[1]
		_idea(ideas, circle, "fila", "coluna", [champ.id, best.id], func() -> Dictionary: return Facts.fila(w, champ, best, second), 20.0 if i < ours else 0.0, {"belt": true})
		return


## A conta da noite de quem preside a liga.
static func _night(w: GameWorld, circle: Dictionary, ideas: Array) -> void:
	if not w.is_president():
		return
	for ev: FightEvent in Calendar.events_in_week(w, w.week - 1):
		if ev.tier != 2:
			continue
		for bid: int in ev.bouts:
			var b := w.bout(bid)
			if b != null and b.main_event and b.status == "feita" and int(b.result.get("winner_id", -1)) >= 0:
				_idea(ideas, circle, "noite", "noite", [int(b.result.winner_id), b.other(int(b.result.winner_id))], func() -> Dictionary: return Facts.noite(w, ev, b), 14.0 if ev.ppv else 0.0, {"b": b, "belt": true})
				return


## O que acontece fora da grade e muda a carreira: boxe, volta, greve, delegacia.
const LIFE := {"volta": 9.0, "boxe_res": 8.0, "boxe": 8.0, "greve": 7.0, "policia": 6.0}


static func _life(w: GameWorld, circle: Dictionary, ideas: Array) -> void:
	for it: Array in w.site.get("life", []):
		var k := String(it[1])
		var f := w.fighter(int(it[0]))
		if f == null or not LIFE.has(k):
			continue
		var text := String(it[2])
		_idea(ideas, circle, "vida", "vida", [f.id], func() -> Dictionary: return Facts.vida(w, f, k, text), float(LIFE[k]))


# --- Perfil e entrevista ----------------------------------------------------------------------------

## Quem é o próximo adversário da equipe (ou do próprio atleta), uma vez por nome.
static func _profile(w: GameWorld, circle: Dictionary, ideas: Array) -> void:
	for id: int in circle:
		var why: Dictionary = circle[id]
		var f := w.fighter(id)
		var mine := w.fighter(int(why.m))
		if String(why.r) != "proximo" or mine == null or f.fights() < 6 or Combate._was_seen(w, "perfil", id, 60):
			continue
		var b := w.bout(f.bout_id)
		if b == null or b.week < w.week + 1 or b.week > w.week + 6:
			continue
		_idea(ideas, circle, "perfil", "perfil", [id], func() -> Dictionary: return _profile_of(w, f, mine, b), 0.0, {"b": b})


static func _profile_of(w: GameWorld, f: Fighter, mine: Fighter, b: Bout) -> Dictionary:
	var body := Materias.profile(w, f)
	if body.size() < 3:
		return {}
	var title: String = [I18n.t("Quem é %s") % f.display_name(), I18n.t("O caminho de %s até %s") % [f.display_name(), mine.short_name()],
		I18n.t("%s: %s e uma data com %s") % [f.display_name(), Pauta.rec(f), mine.short_name()], I18n.t("Do outro lado: %s") % f.display_name()][absi(hash([w.seed, f.id, "perfil"])) % 4]
	var art := Combate._art("perfil", 0.0, title,
		I18n.t("%s, %s, enfrenta %s %s.") % [f.short_name(), Pauta.rec(f), mine.short_name(), Pauta.day(w, b.week)], body.slice(0, 4), [f.id])
	art["by"] = "livia"
	return {"pronta": art}


## Uma entrevista curta a cada três semanas ou mais, com quem acabou de lutar ou está perto de lutar.
static func _talk(w: GameWorld, circle: Dictionary, ideas: Array) -> void:
	if w.week - int(w.site.get("ent_w", -99)) < TALK_GAP:
		return
	for id: int in circle:
		var f := w.fighter(id)
		# Quem joga como atleta fala por si, na coletiva e no microfone.
		if f.retired or not f.is_pro() or (w.role == "atleta" and w.is_user_fighter(f)) or Combate._was_seen(w, "entrevista", id, TALK_AGAIN):
			continue
		var b := w.bout(f.bout_id)
		if b == null or b.status != "marcada" or b.week > w.week + 3:
			b = null
			if not f.history.is_empty() and int((f.history.back() as Dictionary).get("week", -9)) == w.week - 1:
				b = w.bout(int((f.history.back() as Dictionary).get("bout", -1)))
		if b == null or w.fighter(b.other(id)) == null:
			continue
		var bout := b
		_idea(ideas, circle, "entrevista", "entrevista", [id, b.other(id)], func() -> Dictionary: return {"pronta": Desk.interview(w, f, bout)}, 0.0, {"b": b})
