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
	if String(b.result.get("method", "")) in ["SR", "NC"]:
		return I18n.t("a luta de %s e %s ficou sem resultado") % [w.fighter(b.a).display_name(), w.fighter(b.b).display_name()]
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
		var text := "%s, %s. Na luta principal, %s" % [ev.name, Pauta.place(ev.city), Materias._low(Materias.capsule(w, main))]
		var also: Array = []
		var ids: Array = [main.a, main.b]
		for i in range(1, mini(bs.size(), 5)):
			var b: Bout = bs[i]
			var win := int(b.result.get("winner_id", -1))
			if win >= 0:
				also.append(w.fighter(win).display_name())
				ids.append(win)
		if not also.is_empty():
			text += " O card principal teve ainda vitórias de %s." % _and(also)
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
			var belt := main.belt != "" or main.title
			var t := "Fora do %s, %s%s: %s." % [w.league_short(), Pauta.place(ev.city) + ", " if ev.city != "" else "", ev.name + (", valendo o cinturão" if belt else ""), _line(w, main)]
			var win := int(main.result.get("winner_id", -1))
			if win >= 0:
				t += " " + Pauta.wire(w, main, w.fighter(win), w.fighter(main.other(win)))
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
		w.add_news("circuito", "Promessa invicta: aos %d anos, %s venceu %s %s, %s, %s. O cartel já é de %s." % [w.age_of(prospect_f), prospect_f.display_name(),
			w.fighter(prospect.other(prospect_f.id)).display_name(), _how(prospect), Pauta.at(prospect_ev.name), Pauta.place(prospect_ev.city), Pauta.rec(prospect_f)], [prospect_f.id])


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
		var when := "%s, %s" % [Pauta.day(w, ev.week), Pauta.place(ev.city)]
		var night := Pauta.at(ev.name)
		var div := Matchmaker.division_name(b.division, true)
		# A disputa que a organização já anunciou nesta semana não sai duas vezes.
		if b.title and w.news.any(func(n: Dictionary) -> bool: return int(n.week) == w.week and String(n.kind) == "cinturao" and (n.fighters as Array).has(fa.id) and (n.fighters as Array).has(fb.id)):
			continue
		var text := ""
		if b.title:
			var champ := fa if w.rank_of(fa) == 0 else (fb if w.rank_of(fb) == 0 else null)
			var rival := fb if champ == fa else fa
			text = "%s põe o cinturão dos %s em jogo contra %s %s, %s." % [champ.display_name(), div, rival.display_name(), night, when] if champ != null \
				else "%s e %s disputam o cinturão dos %s %s, %s." % [fa.display_name(), fb.display_name(), div, night, when]
		elif b.main_event:
			text = "%s e %s fazem a luta principal %s, %s." % [_ranked(w, fa), _ranked(w, fb), "d" + night.substr(1), when]
		else:
			text = "%s e %s se enfrentam %s, %s." % [_ranked(w, fa), _ranked(w, fb), night, when]
		var past := Pauta.between(w, fa, fb)
		if past != "":
			text += " " + past
		else:
			for f: Fighter in [fa, fb]:
				if f.streak >= 4 and w.rank_of(f) != 0:
					text += " %s vem de %s." % [f.short_name(), Pauta.count(f.streak, "vitória seguida", "vitórias seguidas")]
					break
		var tag := Vida.event_tag(ev)
		if tag != "" and (b.title or b.main_event):
			text += " É %s." % tag
		w.add_news("anuncio", text, [fa.id, fb.id], b.title)
		# A primeira página de uma carreira nova já tem a voz dos envolvidos.
		# A confirmação não conta como campanha e não mexe em fama ou sorteios.
		if i == 0 and not w.is_user_fighter(fa) and not w.is_user_fighter(fb):
			var confirmation := I18n.t("Contrato assinado. Vou enfrentar %s no %s, na semana de %s.") % [fb.short_name(), ev.name, GameWorld.week_short(ev.week)]
			if b.title:
				confirmation = I18n.t("Agora é oficial. O cinturão estará em jogo contra %s no %s, em %s.") % [fb.short_name(), ev.name, ev.city]
			Social.reaction(w, fa, fb, confirmation, "anuncio", b.id)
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
		# O campeão fica fora de rankings. O índice zero já é o desafiante nº 1.
		var lst: Array = (w.rankings[div] as Array).slice(0, 5)
		now[div] = lst
		if not old.has(div):
			continue
		var prev: Array = (old[div] as Array).slice(0, 5).map(func(v): return int(v))
		for i in lst.size():
			var fid := int(lst[i])
			var was := prev.find(fid)
			if was == i or (was >= 0 and i != 0):
				continue
			var f := w.fighter(fid)
			if f == null or w.rank_of(f) != i + 1:
				continue
			var division := Matchmaker.division_name(div, true)
			var text := I18n.t("%s entra no top 5 dos %s em #%d.") % [f.display_name(), division, i + 1]
			var last: Dictionary = f.history.back() if not f.history.is_empty() else {}
			if String(last.get("res", "")) == "V" and w.week - int(last.get("week", -99)) <= 2 and String(last.get("opp_name", "")) != "":
				text = "A vitória sobre %s leva %s ao %dº lugar entre os %s." % [last.opp_name, f.display_name(), i + 1, division]
			if i == 0:
				text = I18n.t("%s assume o primeiro lugar entre os desafiantes dos %s.") % [f.display_name(), division]
				var champ := w.fighter(int(w.champions.get(div, -1)))
				if champ != null:
					text += I18n.t(" O cinturão está com %s.") % champ.display_name()
			moves.append([(60.0 if i == 0 else 30.0) + f.popularity, text, fid, i + 1])
	w.site["rk5"] = now
	moves.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) > float(y[0]))
	for i in mini(RANK_MAX, moves.size()):
		var f := w.fighter(int(moves[i][2]))
		w.add_news("ranking", String(moves[i][1]), [f.id])
		if i == 0 and int(moves[i][3]) == 1 and not w.is_user_fighter(f):
			var line := I18n.t("Agora sou o número 1 da fila. A próxima ligação tem que ser pelo cinturão.") if not f.is_female() else I18n.t("Agora sou a número 1 da fila. A próxima ligação tem que ser pelo cinturão.")
			if Persona.voice(f) in ["grupo", "tecnica", "reserva"]:
				line = I18n.t("Acordei no topo da fila de desafiantes. Obrigado a todo mundo que treinou comigo até aqui.")
			Social.post(w, f, "ranking", line)


# --- Matérias ---------------------------------------------------------------------------------

## A mesma ficha de luta alimenta a matéria e a cobertura no celular. Os dados
## vêm do resultado guardado e ainda fazem sentido se o ranking já mudou.
static func detail(w: GameWorld, b: Bout) -> String:
	var winner := int(b.result.get("winner_id", -1))
	if winner < 0 or not b.has(winner):
		return ""
	var win := w.fighter(winner)
	var lost := w.fighter(b.other(winner))
	if win == null or lost == null:
		return ""
	var side := 0 if winner == b.a else 1
	var method := String(b.result.get("method", ""))
	if method == "DEC" and FightWeek._split(b):
		var rounds: Array = b.result.get("rcards", [])
		if rounds.size() == 3:
			for i in range(b.rounds - 1, -1, -1):
				var votes := [0, 0]
				for judge: Array in rounds:
					if i >= judge.size() or not judge[i] is Array or judge[i].size() < 2:
						continue
					var margin := int(judge[i][0]) - int(judge[i][1])
					if margin != 0:
						votes[0 if margin > 0 else 1] += 1
				if votes.has(1) and votes.has(2):
					var fighter := win if votes[side] == 2 else lost
					return I18n.t("O %dº round dividiu a bancada. Dois juízes deram a vantagem a %s e o terceiro marcou para %s.") % [i + 1, fighter.short_name(), (lost if fighter == win else win).short_name()]
		return I18n.t("A decisão dividiu os juízes. Dois votaram em %s e um em %s.") % [win.short_name(), lost.short_name()]
	var stats: Array = b.result.stats if b.result.get("stats") is Array else []
	if stats.size() != 2 or not stats[side] is Dictionary or not stats[1 - side] is Dictionary:
		return ""
	var mine: Dictionary = stats[side]
	var other: Dictionary = stats[1 - side]
	if int(other.get("kd", 0)) > 0:
		return I18n.t("%s sofreu um knockdown e conseguiu reagir para vencer %s.") % [win.short_name(), lost.short_name()]
	if float(mine.get("ctrl", 0.0)) >= 120.0 and int(mine.get("td", 0)) >= 2:
		return I18n.t("%s completou %d de %d tentativas de queda e somou %s de controle.") % [win.short_name(), int(mine.td), int(mine.get("td_att", mine.td)), Fmt.elapsed(float(mine.ctrl))]
	if method == "DEC" and int(other.get("sig_land", 0)) > int(mine.get("sig_land", 0)) + 8:
		return I18n.t("%s conectou mais golpes significativos, %d a %d, mas a vitória foi de %s.") % [lost.short_name(), int(other.sig_land), int(mine.get("sig_land", 0)), win.short_name()]
	if int(mine.get("sig_land", 0)) >= 6:
		return I18n.t("%s acertou %d golpes significativos. %s conectou %d.") % [win.short_name(), int(mine.sig_land), lost.short_name(), int(other.get("sig_land", 0))]
	return ""


## O recorte de cada atleta leva da coletiva à entrevista, mesmo quando a
## equipe competiu nas preliminares de uma liga regional.
static func aftermath(w: GameWorld, exclude_id: int) -> Variant:
	var story := {}
	var high := 0
	for ev: FightEvent in Calendar.events_in_week(w, w.week - 1):
		for bid: int in ev.bouts:
			if bid == exclude_id:
				continue
			var b := w.bout(bid)
			if b == null or b.status != "feita" or String(b.result.get("method", "")) in ["NC", "SR"]:
				continue
			var fa := w.fighter(b.a)
			var fb := w.fighter(b.b)
			if fa == null or fb == null:
				continue
			var featured := w.is_user_fighter(fa) or w.is_user_fighter(fb) or w.is_followed(fa) or w.is_followed(fb)
			var disputed := String(b.result.get("method", "")) == "DEC" and FightWeek._split(b)
			if not featured and not (disputed and ev.tier >= 1):
				continue
			var importance := (75 if featured else 26) + (30 if disputed else 0) + (18 if b.title else 0) + (25 if b.press.has("t") else 0)
			if importance <= high:
				continue
			var body := insights(w, b)
			var who := int(b.result.get("winner_id", -1))
			if who >= 0:
				body = Materias.report(w, b, w.fighter(who), w.fighter(b.other(who)), false) + voices(w, b)
			if body.is_empty():
				continue
			var title := I18n.t("Como foi o duelo entre %s e %s") % [fa.short_name(), fb.short_name()]
			if disputed:
				title = I18n.t("Onde os juízes discordaram em %s vs %s") % [fa.short_name(), fb.short_name()]
			elif b.press.has("followup") and w.fighter(int(b.press.get("fid", -1))) != null:
				title = I18n.t("O que ficou da promessa de %s") % w.fighter(int(b.press.fid)).display_name()
			var art := Combate._art("analise", float(importance), title, Materias.result_lede(w, b, w.fighter(who), w.fighter(b.other(who))) if who >= 0 else I18n.t("No %s, %s.") % [ev.name, _line(w, b)], body, [fa.id, fb.id])
			art["bout"] = b.id
			art["ev"] = ev.name
			story = art
			high = importance
	return null if story.is_empty() else story


static func insights(w: GameWorld, b: Bout) -> Array:
	var note := detail(w, b)
	return ([note] if note != "" else []) + voices(w, b)


## As falas reais da partida (pesagem, coletiva, entrevista), mesmo depois de o feed girar.
static func voices(w: GameWorld, b: Bout) -> Array:
	var out := []
	var mic: Dictionary = b.weigh.get("mic", {})
	var guest := w.fighter(int(mic.get("fid", -1)))
	if guest != null and mic.has("quote"):
		out.append(I18n.t("Na pesagem, %s afirmou “%s”") % [guest.display_name(), mic.quote])
		if mic.has("follow"):
			out.append(I18n.t("“%s” — resposta da organização após a luta.") % mic.follow)
	var speaker := w.fighter(int(b.press.get("fid", -1)))
	if speaker != null:
		if b.press.has("followup"):
			out.append(I18n.t("Na coletiva, %s tinha dito “%s”") % [speaker.display_name(), String(b.press.get("q", ""))])
			out.append(I18n.t("“%s” — %s, depois da luta.") % [b.press.followup, speaker.short_name()])
		if b.press.has("tq"):
			out.append(I18n.t("“%s” — %s, na entrevista.") % [b.press.tq, speaker.display_name()])
		var other := w.fighter(int(b.press.get("respondent", -1)))
		if other != null and b.press.has("reply"):
			out.append(I18n.t("“%s” — %s, em resposta nas redes.") % [b.press.reply, other.display_name()])
	return out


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
		var opening: Array = ["Foi %s." % tag if tag != "" else ""]
		var early := bs.filter(func(b: Bout) -> bool: return String(b.result.get("method", "DEC")) in ["KO", "TKO", "FIN"]).size()
		opening.append("Das %d lutas da noite, %s." % [bs.size(), "%d acabaram antes do gongo final" % early if early > 1 else ("só uma acabou antes do gongo final" if early == 1 else "nenhuma acabou antes do gongo final")])
		paras.append(Pauta.say(opening))
		for i in range(1, mini(bs.size(), 5)):
			paras.append(Materias.capsule(w, bs[i]))
		var rest: Array = []
		for i in range(5, mini(bs.size(), 9)):
			rest.append(_line(w, bs[i]))
		if not rest.is_empty():
			paras.append("Mais cedo, %s." % _and(rest))
		var ids: Array = [main.a, main.b]
		var story := Combate._art("noite", 52.0 + float(bs.size()), "%s: tudo o que aconteceu em %s" % [ev.name, ev.city], "Na luta principal, " + Materias._low(Materias.capsule(w, main)), paras, ids)
		story["bout"] = main.id
		story["ev"] = ev.name
		return story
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
		for i in mini(lst.size(), 5):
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
			paras.append(Materias.contender(w, f, champ))
			var s := f.streak * 10.0 + f.popularity * 0.4 - r * 6.0 - (30.0 if f.bout_id >= 0 else 0.0)
			if s > best_s:
				best_s = s
				best = f
		paras.append(Pauta.pick(w, [best.id, "voto"], ["O voto da coluna é de %s. Ninguém na categoria fez mais por merecer.", "Se a caneta fosse nossa, o contrato iria para %s.", "A coluna fica com %s. Os outros precisam de mais uma vitória."]) % best.display_name())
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
