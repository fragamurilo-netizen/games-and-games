class_name Noticiario
extends RefCounted
## O noticiário do mundo (1.29.0): o que um site de MMA de verdade publica toda semana, além do que
## já saía da equipe do jogador. Roda no começo da edição do Combate (`Combate.week`).
##
## Notícias (w.news):
## - "noite": o resumo de cada noite do UFC (luta principal e quem mais venceu no card);
## - "circuito": o que aconteceu fora do UFC (a noite do circuito continental e as promoções de
##   cada país, com a promessa invicta da semana);
## - "anuncio": as lutas grandes que o UFC anunciou (cinturão, luta principal, dois do top 10);
## - "ranking": quem virou desafiante número 1 e quem entrou no top 5;
## - "baixa": quem saiu de uma luta do UFC (ver `Career.cancel_bout`).
## Matérias: "noite" (tudo o que aconteceu no pay-per-view) e "coluna" (quem merece a próxima
## chance pelo cinturão).
##
## w.site["ann"] = {id da luta: semana em que foi anunciada}; w.site["rk5"] = {categoria: [ids]}.

const ANN_MAX := 5
const RANK_MAX := 4


static func week(w: GameWorld) -> void:
	_nights(w)
	# As bolsas da noite, como a comissão atlética divulga (Fortuna).
	Fortuna.disclose(w)
	_outside(w)
	_announce(w)
	_ranking(w)


static func _how(b: Bout) -> String:
	var m := String(b.result.get("method", "DEC"))
	match m:
		"KO", "TKO":
			return "por nocaute no %dº round" % int(b.result.get("round", 1))
		"FIN":
			var d := String(b.result.get("detail", ""))
			return ("com %s no %dº round" % [d.to_lower(), int(b.result.get("round", 1))]) if d != "" else "por finalização no %dº round" % int(b.result.get("round", 1))
	return "na decisão"


static func _done(w: GameWorld, ev: FightEvent) -> Array:
	var out: Array = []
	for bid: int in ev.bouts:
		var b := w.bout(bid)
		if b != null and b.status == "feita" and w.fighter(b.a) != null and w.fighter(b.b) != null:
			out.append(b)
	out.sort_custom(func(x: Bout, y: Bout) -> bool:
		if x.main_event != y.main_event:
			return x.main_event
		if x.title != y.title:
			return x.title
		return x.billing > y.billing)
	return out


static func _line(w: GameWorld, b: Bout) -> String:
	var win := int(b.result.get("winner_id", -1))
	if win < 0:
		return "%s e %s empataram" % [w.fighter(b.a).display_name(), w.fighter(b.b).display_name()]
	return "%s venceu %s %s" % [w.fighter(win).display_name(), w.fighter(b.other(win)).display_name(), _how(b)]


# --- As noites da semana ----------------------------------------------------------------------

static func _nights(w: GameWorld) -> void:
	for ev: FightEvent in Calendar.events_in_week(w, w.week - 1):
		if ev.tier != 2:
			continue
		var bs := _done(w, ev)
		if bs.is_empty():
			continue
		var main: Bout = bs[0]
		var text := "%s, em %s: na luta principal, %s." % [ev.name, ev.city, _line(w, main)]
		var also: Array = []
		var ids: Array = [main.a, main.b]
		for i in range(1, mini(bs.size(), 5)):
			var b: Bout = bs[i]
			var win := int(b.result.get("winner_id", -1))
			if win >= 0:
				also.append(w.fighter(win).display_name())
				ids.append(win)
		if not also.is_empty():
			text += " No card principal também venceram %s." % _and(also)
		var finishes := bs.filter(func(b: Bout) -> bool: return String(b.result.get("method", "DEC")) in ["KO", "TKO", "FIN"]).size()
		if bs.size() >= 6:
			text += " Foram %d lutas e %d terminaram antes do gongo." % [bs.size(), finishes]
		w.add_news("noite", text, ids, ev.ppv)


## Fora do UFC: a noite do circuito continental e a melhor promessa dos eventos de cada país.
static func _outside(w: GameWorld) -> void:
	var prospect: Bout = null
	var prospect_f: Fighter = null
	var prospect_ev: FightEvent = null
	for ev: FightEvent in Calendar.events_in_week(w, w.week - 1):
		if ev.tier == 1:
			var bs := _done(w, ev)
			if bs.is_empty():
				continue
			var main: Bout = bs[0]
			var t := "Fora do %s, %s em %s: %s." % [w.league_short(), ev.name, ev.city, _line(w, main)]
			if main.belt != "" or main.title:
				t = "Fora do %s, %s em %s, valendo o cinturão: %s." % [w.league_short(), ev.name, ev.city, _line(w, main)]
			w.add_news("circuito", t, [main.a, main.b])
		elif ev.tier == 0:
			for bid: int in ev.bouts:
				var b := w.bout(bid)
				if b == null or b.status != "feita":
					continue
				var win := int(b.result.get("winner_id", -1))
				var f := w.fighter(win)
				if f == null or int(f.record.get("l", 0)) > 0 or int(f.record["w"]) < 5:
					continue
				if prospect_f == null or int(f.record["w"]) > int(prospect_f.record["w"]) or (int(f.record["w"]) == int(prospect_f.record["w"]) and f.potential > prospect_f.potential):
					prospect = b
					prospect_f = f
					prospect_ev = ev
	if prospect_f != null:
		w.add_news("circuito", "Promessa invicta: %s venceu %s %s no %s, em %s, e chegou a %s." % [prospect_f.display_name(),
			w.fighter(prospect.other(prospect_f.id)).display_name(), _how(prospect), prospect_ev.name, prospect_ev.city, prospect_f.record_text()], [prospect_f.id])


# --- Lutas anunciadas -------------------------------------------------------------------------

static func _announce(w: GameWorld) -> void:
	var seen: Dictionary = w.site.get("ann", {})
	for k: String in seen.keys():
		if w.week - int(seen[k]) > 20:
			seen.erase(k)
	var cands: Array = []
	for ev: FightEvent in w.events.values():
		if ev.tier != 2 or ev.week < w.week + 2 or ev.week > w.week + 10 or ev.done:
			continue
		for bid: int in ev.bouts:
			var b := w.bout(bid)
			if b == null or b.status != "marcada" or seen.has(str(b.id)):
				continue
			var fa := w.fighter(b.a)
			var fb := w.fighter(b.b)
			if fa == null or fb == null:
				continue
			var ra := w.rank_of(fa)
			var rb := w.rank_of(fb)
			var both10 := ra >= 0 and rb >= 0 and ra <= 10 and rb <= 10
			if not (b.title or b.main_event or both10):
				continue
			var s := (100.0 if b.title else 0.0) + (40.0 if b.main_event else 0.0) + (30.0 if ev.ppv else 0.0) + fa.popularity * 0.2 + fb.popularity * 0.2
			cands.append([s, b, ev])
	cands.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) > float(y[0]))
	for i in mini(ANN_MAX, cands.size()):
		var b: Bout = cands[i][1]
		var ev: FightEvent = cands[i][2]
		seen[str(b.id)] = w.week
		var fa := w.fighter(b.a)
		var fb := w.fighter(b.b)
		var when := "%s, %s" % [GameWorld.week_short(ev.week), ev.city]
		var text := ""
		if b.title:
			text = "Cinturão dos %s em jogo: %s × %s no %s (%s)." % [Matchmaker.division_name(b.division, true), fa.display_name(), fb.display_name(), ev.name, when]
		elif b.main_event:
			text = "Luta principal do %s (%s): %s × %s." % [ev.name, when, _ranked(w, fa), _ranked(w, fb)]
		else:
			text = "Luta marcada no %s: %s × %s, nos %s." % [ev.name, _ranked(w, fa), _ranked(w, fb), Matchmaker.division_name(b.division, true)]
		var tag := Vida.event_tag(ev)
		if tag != "" and (b.title or b.main_event):
			text += " É %s." % tag
		w.add_news("anuncio", text, [fa.id, fb.id], b.title)
	w.site["ann"] = seen


static func _ranked(w: GameWorld, f: Fighter) -> String:
	var r := w.rank_of(f)
	if r == 0:
		return "%s (campe%s)" % [f.display_name(), "ã" if f.is_female() else "ão"]
	return ("%s (#%d)" % [f.display_name(), r]) if r > 0 else f.display_name()


# --- Ranking ----------------------------------------------------------------------------------

static func _ranking(w: GameWorld) -> void:
	var old: Dictionary = w.site.get("rk5", {})
	var now := {}
	var moves: Array = []
	for div: String in w.rankings:
		var lst: Array = (w.rankings[div] as Array).slice(0, 6)
		now[div] = lst
		if not old.has(div):
			continue
		var prev: Array = old[div]
		for i in range(1, lst.size()):
			var fid := int(lst[i])
			var was := prev.find(fid)
			if was == i or (was >= 1 and was <= i):
				continue
			var f := w.fighter(fid)
			if f == null:
				continue
			if i == 1:
				moves.append([60.0 + f.popularity, "%s é %s desafiante número 1 dos %s." % [f.display_name(), "a nova" if f.is_female() else "o novo", Matchmaker.division_name(div, true)], f.id])
			elif i <= 5 and (was < 0 or was > 5):
				moves.append([30.0 + f.popularity, "%s entra no top 5 dos %s, em #%d." % [f.display_name(), Matchmaker.division_name(div, true), i], f.id])
	w.site["rk5"] = now
	moves.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) > float(y[0]))
	for i in mini(RANK_MAX, moves.size()):
		w.add_news("ranking", String(moves[i][1]), [int(moves[i][2])])


# --- Matérias ---------------------------------------------------------------------------------

## Tudo o que aconteceu no pay-per-view da semana, luta por luta.
static func night_article(w: GameWorld) -> Variant:
	for ev: FightEvent in Calendar.events_in_week(w, w.week - 1):
		if ev.tier != 2 or not ev.ppv:
			continue
		var bs := _done(w, ev)
		if bs.size() < 4:
			continue
		var main: Bout = bs[0]
		var paras: Array = []
		var tag := Vida.event_tag(ev)
		if tag != "":
			paras.append("Foi %s." % tag)
		for i in range(1, mini(bs.size(), 9)):
			paras.append(_cap(_line(w, bs[i])) + ".")
		var ko := bs.filter(func(b: Bout) -> bool: return String(b.result.get("method", "")) in ["KO", "TKO"]).size()
		var sub := bs.filter(func(b: Bout) -> bool: return String(b.result.get("method", "")) == "FIN").size()
		paras.append("No total, %s, %s e %s." % [Fmt.plural(bs.size(), "luta", "lutas"), Fmt.plural(ko, "nocaute", "nocautes"), Fmt.plural(sub, "finalização", "finalizações")])
		var ids: Array = [main.a, main.b]
		return Combate._art("noite", 52.0 + float(bs.size()), "%s: tudo o que aconteceu em %s" % [ev.name, ev.city], _cap(_line(w, main)) + " na luta principal.", paras, ids)
	return null


## A coluna do mês: quem merece a próxima chance contra o campeão.
static func column(w: GameWorld) -> Variant:
	if w.week % 4 != 2:
		return null
	var divs: Array = w.rankings.keys()
	divs.sort()
	if divs.is_empty():
		return null
	for k in divs.size():
		var div: String = divs[(int(w.week / 4) + k) % divs.size()]
		var champ := w.fighter(int(w.champions.get(div, -1)))
		if champ == null or champ.retired:
			continue
		var cb := w.bout(champ.bout_id)
		if cb != null and cb.status == "marcada" and cb.title:
			continue
		var lst: Array = (w.rankings[div] as Array)
		var cands: Array = []
		for i in range(1, mini(lst.size(), 6)):
			var f := w.fighter(int(lst[i]))
			if f != null and not f.retired and f.id != champ.id:
				cands.append(f)
			if cands.size() >= 3:
				break
		if cands.size() < 2:
			continue
		var paras: Array = []
		var best: Fighter = null
		var best_s := -999.0
		for f: Fighter in cands:
			var r := w.rank_of(f)
			var p := "#%d %s (%s): " % [r, f.display_name(), f.record_text()]
			if f.streak >= 2:
				p += "%s seguidas" % Fmt.plural(f.streak, "vitória", "vitórias")
			elif f.streak <= -1:
				p += "vem de derrota"
			else:
				p += "venceu a última"
			if Rivalry.meetings(f, champ.id) > 0:
				p += ", já enfrentou o campeão (%s)" % Rivalry.h2h_text(f, champ.id)
			if f.bout_id >= 0:
				p += ", já tem luta marcada"
			paras.append(p + ".")
			var s := f.streak * 10.0 + f.popularity * 0.4 - r * 6.0 - (30.0 if f.bout_id >= 0 else 0.0)
			if s > best_s:
				best_s = s
				best = f
		paras.append("A escolha do Combate: %s. Ninguém na categoria fez mais por merecer." % best.display_name())
		var title := "Quem merece a próxima chance contra %s?" % champ.display_name()
		var lede := "O cinturão dos %s espera desafiante. A coluna pesa as opções." % Matchmaker.division_name(div, true)
		return Combate._art("coluna", 36.0 + champ.popularity * 0.2, title, lede, paras, [champ.id, best.id])
	return null


static func _and(items: Array) -> String:
	if items.size() == 1:
		return String(items[0])
	return "%s e %s" % [", ".join(items.slice(0, items.size() - 1)), String(items.back())]


static func _cap(t: String) -> String:
	return t.substr(0, 1).to_upper() + t.substr(1) if t != "" else t
