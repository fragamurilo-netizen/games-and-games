class_name Legacy
extends RefCounted
## O mundo que fica: prêmios do ano (lutador e lutadora do ano, revelação, luta, nocaute e
## finalização do ano), Hall da Fama de quem se aposentou com história, recordes da liga e a
## limpeza do save (aposentados sem história saem depois de alguns anos).
##
## Durante o ano cada luta feita passa por `on_bout`, que guarda só os melhores candidatos
## (as lutas antigas saem do save, os candidatos não). Na virada do ano, `year_end` entrega os
## prêmios, faz a cerimônia do Hall da Fama, envelhece o visual de todo mundo e limpa o save.

## Pontos de legado para entrar no Hall da Fama (ver `legacy_score`).
const HOF_MIN := 46.0
const HOF_PER_YEAR := 3
## Aposentado sem história sai do save depois disso (semanas).
const PRUNE_AFTER := 104

const AWARDS := [
	["lutador", "Lutador do ano"],
	["lutadora", "Lutadora do ano"],
	["revelacao", "Revelação do ano"],
	["retorno", "Retorno do ano"],
	["evolucao", "Evolução do ano"],
	["favorito", "Favorito da torcida"],
	["luta", "Luta do ano"],
	["nocaute", "Nocaute do ano"],
	["finalizacao", "Finalização do ano"],
	["atuacao", "Atuação do ano"],
	["zebra", "Zebra do ano"],
	["rivalidade", "Rivalidade do ano"],
	["evento", "Evento do ano"],
	["academia", "Academia do ano"],
]
## Prêmios que saem dos candidatos guardados luta a luta (`w.season`).
const BOUT_AWARDS := ["luta", "nocaute", "finalizacao", "atuacao", "zebra", "rivalidade"]
## Prêmios de lutador (saem da conta do ano inteiro).
const FIGHTER_AWARDS := ["lutador", "lutadora", "revelacao", "retorno", "evolucao", "favorito"]


# --- Durante o ano ---------------------------------------------------------------------

## Depois de cada luta: guarda a luta, o nocaute e a finalização mais marcantes do ano.
static func on_bout(w: GameWorld, b: Bout, e: FightEngine) -> void:
	var fa := w.fighter(b.a)
	var fb := w.fighter(b.b)
	if fa == null or fb == null:
		return
	var ev := w.event(b.event_id)
	var tier := ev.tier if ev != null else 0
	var res := b.result
	var method := String(res.get("method", "DEC"))
	var winner := int(res.get("winner_id", -1))
	var rnd := int(res.get("round", b.rounds))
	var tm := float(res.get("time", 300.0))
	var lv := (fa.level() + fb.level()) * 0.5
	var stage := tier * 6.0 + (8.0 if b.title else 0.0) + (2.0 if b.main_event else 0.0) + maxf(0.0, lv - 60.0) * 0.4
	var ta: Dictionary = e.s[0]["total"] if e != null else {}
	var tb: Dictionary = e.s[1]["total"] if e != null else {}
	var kd_a := int(ta.get("kd", 0))
	var kd_b := int(tb.get("kd", 0))
	var land_a := int(ta.get("sig_land", 0))
	var land_b := int(tb.get("sig_land", 0))
	# Luta do ano: os dois machucaram, virada, guerra até o fim.
	var war := (kd_a + kd_b) * 3.0 + minf(land_a, land_b) * 0.09 + (7.0 if kd_a > 0 and kd_b > 0 else 0.0)
	war += float(int(ta.get("sub_att", 0)) + int(tb.get("sub_att", 0))) * 0.8 + float(int(ta.get("rev", 0)) + int(tb.get("rev", 0))) * 0.6
	if method in ["KO", "TKO", "FIN"]:
		war += 3.0 + (4.0 if rnd >= 3 else 0.0)
		if winner >= 0:
			# Virada: quem venceu tinha ido ao chão antes.
			var w_down := int((e.s[0] if winner == b.a else e.s[1]).get("kd", 0)) if e != null else 0
			if w_down > 0:
				war += 9.0
	elif method == "DEC":
		var cards: Array = res.get("cards", [])
		var split := b.split_ballots()
		if cards.size() == 3:
			var va := 0
			for c: Array in cards:
				if float(c[0]) > float(c[1]):
					va += 1
			split = va == 1 or va == 2
		war += 4.0 if split else 0.0
		war += 2.0 if b.rounds == 5 else 0.0
	_candidate(w, "luta", war + stage, b, winner, "%s vs %s, %s" % [fa.display_name(), fb.display_name(), _how(b)])
	# A memória da luta sobrevive à limpeza dos replays. Reserva até duas
	# vagas por ano para guerras, viradas e finais dramáticos.
	if ev != null and not res.get("overturned",false) and winner in [fa.id, fb.id] and method in ["KO","TKO","FIN","DEC"]:
		var late := method != "DEC" and rnd == b.rounds and tm >= 240.0
		var upset := float(res.get("edge",0)) * (1 if winner == fa.id else -1) < -100
		var note := ""
		if kd_a > 0 and kd_b > 0:
			note = "Os dois sofreram knockdown."
		elif late:
			note = "A luta acabou no último minuto."
		elif upset and b.title:
			note = "O azarão levou o cinturão."
		elif mini(land_a,land_b) >= 75:
			note = "%d golpes significativos conectados na soma dos dois." % (land_a + land_b)
		var merit := war + stage + (8.0 if late else 0.0) + (12.0 if upset else 0.0)
		if note != "" and merit >= 42.0:
			var year := str(w.year())
			var archive: Dictionary = w.site.get("classics",{})
			var top: Array = archive.get(year,[])
			top = top.filter(func(item: Dictionary) -> bool: return int(item.bout) != b.id)
			top.append({"bout":b.id,"a":fa.id,"b":fb.id,"week":b.week,"event":ev.name,
				"text":"%s × %s · %s venceu por %s" % [fa.display_name(),fb.display_name(),w.fighter(winner).short_name(),_how(b)],
				"note":note,"score":merit})
			top.sort_custom(func(a: Dictionary, other: Dictionary) -> bool: return a.score > other.score)
			archive[year] = top.slice(0,2)
			w.site["classics"] = archive
	# Evento do ano: a soma das lutas da noite.
	if ev != null:
		var evs: Dictionary = w.season.get("ev", {})
		var ek := str(ev.id)
		evs[ek] = snappedf(float(evs.get(ek, 0.0)) + war * 0.6 + stage * 0.25 + (6.0 if method != "DEC" else 0.0), 0.1)
		w.season["ev"] = evs
		# Lutas e finalizações da noite contadas na hora: as lutas antigas saem do save.
		var evn: Dictionary = w.season.get("evn", {})
		var cnt: Array = evn.get(ek, [0, 0])
		evn[ek] = [int(cnt[0]) + 1, int(cnt[1]) + (1 if method not in ["DEC", "EMP"] else 0)]
		w.season["evn"] = evn
	# Rivalidade do ano: a luta que mais tinha história.
	var heat := Rivalry.heat(w, fa, fb)
	if heat >= Rivalry.NAMED:
		var re := Rivalry.entry(w, fa.id, fb.id)
		_candidate(w, "rivalidade", heat + stage * 0.6 + war * 0.3, b, winner, "%s vs %s: %s" % [fa.display_name(), fb.display_name(), String(re.get("why", "eles têm história"))])
	if winner < 0:
		return
	var wf := w.fighter(winner)
	var lf := w.fighter(b.other(winner))
	var detail := String(res.get("detail", "")).to_lower()
	# Atuação do ano: a nota de quem venceu (ver Evolution.fight_score), pesada pelo palco.
	if e != null:
		var side := 0 if winner == b.a else 1
		var pf := Evolution.fight_score(e, side, true, method)
		_candidate(w, "atuacao", float(pf) + stage * 0.8 + maxf(0.0, lf.level() - 60.0) * 0.4, b, winner, "%s contra %s: nota %d, %s" % [wf.display_name(), lf.display_name(), pf, _how(b)])
	# Zebra do ano: o azarão que ganhou (diferença de nível e de ranking).
	var gap := float(lf.level() - wf.level())
	var rw := w.rank_of(wf)
	var rl := w.rank_of(lf)
	var rgap := float((rw if rw >= 0 else 99) - (rl if rl >= 0 else 99))
	if gap >= 4.0 or rgap >= 8.0:
		_candidate(w, "zebra", gap * 2.0 + maxf(0.0, rgap) * 0.4 + stage + (6.0 if b.title else 0.0), b, winner, ("%s vence %s e leva o cinturão, %s" if b.title else "%s vence %s, %s") % [wf.display_name(), lf.display_name(), _how(b)])
	if method in ["KO", "TKO"]:
		var flair := 0.0
		for k: String in ["girat", "rodado", "voador", "alto", "joelhada voadora", "superman", "cotovelada", "backfist"]:
			if detail.contains(k):
				flair = 6.0
				break
		var speed := 8.0 if rnd == 1 and tm < 45.0 else (4.0 if rnd == 1 and tm < 120.0 else 0.0)
		var score := stage + flair + speed + maxf(0.0, lf.level() - 55.0) * 0.5 + (5.0 if method == "KO" else 0.0)
		_candidate(w, "nocaute", score, b, winner, "%s nocauteia %s%s, %s" % [wf.display_name(), lf.display_name(), _move(detail), _round_time(rnd, tm)])
	elif method == "FIN":
		var rare := 0.0
		for k: String in ["calcanhar", "d'arce", "gogoplata", "tarântula", "omoplata", "twister", "triângulo de braço", "joelho", "estrela", "chave de pé", "triângulo"]:
			if detail.contains(k):
				rare = 6.0
				break
		var score2 := stage + rare + maxf(0.0, lf.level() - 55.0) * 0.5 + (5.0 if rnd >= 3 else 0.0) + (4.0 if rnd == 1 and tm < 90.0 else 0.0)
		_candidate(w, "finalizacao", score2, b, winner, "%s finaliza %s%s, %s" % [wf.display_name(), lf.display_name(), _move(detail), _round_time(rnd, tm)])


## "nocaute (overhand)" vira " (overhand)": o golpe sem repetir o desfecho que o verbo já diz.
static func _move(detail: String) -> String:
	var a := detail.find("(")
	var z := detail.rfind(")")
	return " (%s)" % detail.substr(a + 1, z - a - 1) if a >= 0 and z > a + 1 else ""


static func _how(b: Bout) -> String:
	var res := b.result
	var method := String(res.get("method", "DEC"))
	var detail := String(res.get("detail", ""))
	if Bout.full_time(res):
		return detail.to_lower() if detail != "" else "decisão"
	return "%s no %dº round" % [detail.to_lower(), int(res.get("round", 1))]


static func _round_time(rnd: int, tm: float) -> String:
	return "%dº round, %d:%02d" % [rnd, int(tm) / 60, int(tm) % 60]


static func _candidate(w: GameWorld, key: String, score: float, b: Bout, winner: int, text: String) -> void:
	var y := str(w.year())
	if String(w.season.get("year", "")) != y:
		w.season = {"year": y}
	var cur: Dictionary = w.season.get(key, {})
	if not cur.is_empty() and float(cur.get("score", 0.0)) >= score:
		return
	var ev := w.event(b.event_id)
	w.season[key] = {"score": snappedf(score, 0.1), "a": b.a, "b": b.b, "winner": winner, "text": text,
		"event": ev.name if ev != null else "", "week": b.week, "div": b.division, "title": b.title}


# --- Virada do ano -----------------------------------------------------------------------

## Chamado na primeira semana de cada ano (antes das lutas dela): fecha o ano anterior.
static func year_end(w: GameWorld, year: int) -> void:
	var items := _awards(w, year)
	if not items.is_empty():
		w.awards.append({"year": year, "items": items})
		var lines: Array = []
		for it: Dictionary in items:
			if it.has("id"):
				lines.append("%s: %s" % [I18n.t(String(it["title"])), String(it["name"])])
		w.add_news("premio", I18n.t("Prêmios de %d. %s.") % [year, ". ".join(lines)], _award_ids(items), true)
	_induct(w, year)
	# Gente muda: a carreira do ano mexe na personalidade (ver Persona.evolve).
	for f: Fighter in w.fighters.values():
		if not f.retired and f.is_pro():
			Persona.evolve(w, f)
	Development.yearly_look(w)
	_prune(w)
	w.season = {"year": str(year + 1)}
	ensure_season(w)


## Foto do ranking no começo do ano (para a Evolução do ano). Barata: só quem está ranqueado.
static func ensure_season(w: GameWorld) -> void:
	var y := str(w.year())
	if String(w.season.get("year", "")) != y:
		w.season = {"year": y}
	if w.season.has("rk0") and int(w.season.get("rk0v", 1)) >= 2:
		return
	# Mesma conta do `rank_of`: o campeão é 0 e o primeiro da fila é 1.
	var rk := {}
	for div: String in w.rankings:
		var lst: Array = w.rankings[div]
		for i in mini(60, lst.size()):
			rk[str(int(lst[i]))] = i + 1
	for div: String in w.champions:
		if int(w.champions[div]) >= 0:
			rk[str(int(w.champions[div]))] = 0
	w.season["rk0"] = rk
	w.season["rk0v"] = 2


static func _award_ids(items: Array) -> Array:
	var ids: Array = []
	for it: Dictionary in items:
		for k: String in ["id", "a", "b"]:
			if it.has(k) and int(it[k]) >= 0 and not ids.has(int(it[k])):
				ids.append(int(it[k]))
	return ids


static func _awards(w: GameWorld, year: int) -> Array:
	var items: Array = []
	var best := {}
	for k: String in FIGHTER_AWARDS:
		best[k] = [null, 0.0, ""]
	var by_div := {}
	var gyms := {}
	var rk0: Dictionary = w.season.get("rk0", {}) if String(w.season.get("year", "")) == str(year) else {}
	for f: Fighter in w.fighters.values():
		if f.history.is_empty():
			continue
		var wins := 0
		var losses := 0
		var score := 0.0
		var belts := 0
		var fins := 0
		var first_year := 9999
		var first_wk := -1
		var prev_wk := -1
		var streak_before := 0
		for h: Dictionary in f.history:
			var hw := int(h["week"])
			var hy := int(GameWorld.date_of(hw)["year"])
			first_year = mini(first_year, hy)
			if hy < year:
				prev_wk = hw
				var r0 := String(h["res"])
				streak_before = streak_before - 1 if r0 == "D" and streak_before <= 0 else (0 if r0 != "D" else -1)
			if hy != year:
				continue
			if first_wk < 0:
				first_wk = hw
			var res := String(h["res"])
			var tier := int(h.get("tier", 0))
			if res == "V":
				wins += 1
				score += 3.0 + tier * 1.6
				if String(h["method"]) != "DEC":
					score += 1.5
					fins += 1
				if bool(h.get("title", false)):
					score += 7.0
					belts += 1
				var o := w.fighter(int(h["opp"]))
				if o != null:
					score += maxf(0.0, o.level() - 60.0) * 0.25
			elif res == "D":
				losses += 1
				score -= 4.0
		if wins + losses == 0:
			continue
		# Academia do ano: o que a casa somou com quem está nela hoje.
		if f.team_id >= 0 and not f.retired:
			var g: Array = gyms.get(f.team_id, [0.0, 0, 0])
			gyms[f.team_id] = [float(g[0]) + wins * 3.0 + belts * 8.0 - losses * 1.0, int(g[1]) + wins, int(g[2]) + belts]
		# Favorito da torcida: imagem e fama de quem lutou no ano.
		if f.respect >= 0.0 and f.popularity >= 25.0:
			var fav := f.image + f.popularity * 0.5 + wins * 2.0
			if fav > float(best["favorito"][1]):
				best["favorito"] = [f, fav, "%s com o público, %s no ano" % [Repute.image_label(f), Fmt.plural(wins, "vitória", "vitórias")]]
		if wins < 2:
			continue
		var why := "%d %s em %d%s%s" % [wins, "vitória" if wins == 1 else "vitórias", year, ", %d %s" % [belts, "luta de cinturão vencida" if belts == 1 else "lutas de cinturão vencidas"] if belts > 0 else "", ", %d antes do fim" % fins if fins > 0 else ""]
		if losses > 0:
			why += ", %d %s" % [losses, "derrota" if losses == 1 else "derrotas"]
		var key := "lutadora" if f.is_female() else "lutador"
		if score > float(best[key][1]):
			best[key] = [f, score, why]
		# Revelação: primeiro ou segundo ano de profissional, sem derrota no ano.
		if year - first_year <= 1 and losses == 0 and wins >= 2 and score > float(best["revelacao"][1]):
			best["revelacao"] = [f, score, why]
		# Retorno: voltou depois de quase um ano parado (lesão, suspensão) ou de uma fase ruim.
		var away := first_wk - prev_wk if prev_wk >= 0 and first_wk >= 0 else 0
		if (away >= 40 or streak_before <= -2) and losses <= 1:
			var cs := score + float(away) * 0.12 + (6.0 if streak_before <= -2 else 0.0)
			if cs > float(best["retorno"][1]):
				best["retorno"] = [f, cs, ("voltou depois de %s parado, " % Fmt.plural(int(round(away / 4.35)), "mês", "meses") if away >= 40 else "saiu de uma fase de derrotas, ") + why]
		# Evolução: quem mais subiu no ranking desde janeiro.
		var r_now := w.rank_of(f)
		if r_now >= 0 and r_now <= 15:
			var r_then := int(rk0.get(str(f.id), 61))
			var jump := float(r_then - r_now)
			if jump >= 10.0 and jump + score * 0.3 > float(best["evolucao"][1]):
				best["evolucao"] = [f, jump + score * 0.3, "do %s ao %s no ranking dos %s" % ["fim da fila" if r_then >= 61 else "%dº" % r_then, "título" if r_now == 0 else "%dº" % r_now, Matchmaker.division_name(f.division, true)]]
		# Destaque de cada categoria.
		var dv: Array = by_div.get(f.division, [null, 0.0, ""])
		if score > float(dv[1]):
			by_div[f.division] = [f, score, why]
	var used := {}
	for a: Array in AWARDS:
		var key2 := String(a[0])
		if best.has(key2):
			var f2: Fighter = best[key2][0]
			if f2 == null:
				continue
			if key2 == "revelacao" and (best["lutador"][0] == f2 or best["lutadora"][0] == f2):
				continue
			items.append({"key": key2, "title": String(a[1]), "id": f2.id, "name": f2.display_name(), "text": String(best[key2][2])})
			used[f2.id] = true
		elif BOUT_AWARDS.has(key2) and w.season.has(key2) and String(w.season.get("year", "")) == str(year):
			var c: Dictionary = w.season[key2]
			var it := {"key": key2, "title": String(a[1]), "a": int(c["a"]), "b": int(c["b"]), "text": String(c["text"]), "event": String(c.get("event", "")), "week": int(c.get("week", 0))}
			var wid := int(c.get("winner", -1))
			if wid >= 0:
				it["id"] = wid
				var wf := w.fighter(wid)
				it["name"] = wf.display_name() if wf != null else ""
			else:
				it["name"] = String(c["text"]).get_slice(",", 0)
			items.append(it)
		elif key2 == "evento":
			var ev_it := _event_award(w, year)
			if not ev_it.is_empty():
				items.append(ev_it)
		elif key2 == "academia":
			var g_it := _gym_award(w, gyms)
			if not g_it.is_empty():
				items.append(g_it)
	# Destaques por categoria (quem já levou prêmio de lutador do ano aparece igual: é o melhor dali).
	for d: Dictionary in DataDB.divisions():
		var div := String(d["id"])
		if not by_div.has(div):
			continue
		var f3: Fighter = by_div[div][0]
		items.append({"key": "div:" + div, "title": "Destaque dos %s" % Matchmaker.division_name(div, true), "id": f3.id, "name": f3.display_name(), "text": String(by_div[div][2]), "div": div})
	return items


static func _event_award(w: GameWorld, year: int) -> Dictionary:
	var evs: Dictionary = w.season.get("ev", {}) if String(w.season.get("year", "")) == str(year) else {}
	var top := ""
	var topv := 0.0
	for k: String in evs:
		if float(evs[k]) > topv:
			topv = float(evs[k])
			top = k
	var ev := w.event(int(top)) if top != "" else null
	if ev == null:
		return {}
	var n := 0
	var fin := 0
	var cnt: Array = (w.season.get("evn", {}) as Dictionary).get(top, [])
	if cnt.size() == 2:
		n = int(cnt[0])
		fin = int(cnt[1])
	else:
		for bid: int in ev.bouts:
			var b := w.bout(bid)
			if b == null or b.result.is_empty():
				continue
			n += 1
			if String(b.result.get("method", "DEC")) != "DEC":
				fin += 1
	return {"key": "evento", "title": "Evento do ano", "name": ev.name, "text": "%s, %s antes do fim" % [Fmt.plural(n, "luta", "lutas"), Fmt.plural(fin, "terminou", "terminaram")], "event": ev.name, "week": ev.week}


static func _gym_award(w: GameWorld, gyms: Dictionary) -> Dictionary:
	var top := -1
	var topv := 0.0
	for k: int in gyms:
		if float(gyms[k][0]) > topv:
			topv = float(gyms[k][0])
			top = k
	var t := w.team(top)
	if t == null:
		return {}
	var mine := t.is_user
	if mine:
		t.reputation = clampf(t.reputation + 3.0, 0.0, 100.0)
	var g: Array = gyms[top]
	var txt := Fmt.plural(int(g[1]), "vitória", "vitórias") + " no ano"
	if int(g[2]) > 0:
		txt += ", " + Fmt.plural(int(g[2]), "luta de cinturão vencida", "lutas de cinturão vencidas")
	if mine:
		w.add_news("premio", "A %s é a academia do ano!" % t.name, [], true)
	return {"key": "academia", "title": "Academia do ano", "name": t.name, "team": t.id, "text": txt}


## Pontos de legado de uma carreira (Hall da Fama).
static func legacy_score(f: Fighter) -> float:
	var r := f.record
	var s := f.titles_won * 14.0 + f.title_defenses * 7.0 + int(r["w"]) * 0.9 - int(r["l"]) * 0.3
	s += (int(r.get("ko_w", 0)) + int(r.get("sub_w", 0))) * 0.35 + f.popularity * 0.18
	return s


static func in_hall(w: GameWorld, fid: int) -> bool:
	for h: Dictionary in w.hall:
		if int(h["id"]) == fid:
			return true
	return false


## Cerimônia do Hall da Fama: até 4 aposentados por ano, os de mais legado primeiro.
static func _induct(w: GameWorld, year: int) -> void:
	var cands: Array = []
	for f: Fighter in w.fighters.values():
		if f.retired and not in_hall(w, f.id) and legacy_score(f) >= HOF_MIN and w.week - f.retired_week >= 26:
			# A turma de antes do jogo já está no Hall pela história (History._hall).
			if f.retired_week < 0 and History.is_pre_game(w, f):
				continue
			cands.append(f)
	cands.sort_custom(func(x: Fighter, y: Fighter) -> bool: return legacy_score(x) > legacy_score(y))
	var names: Array = []
	for f: Fighter in cands.slice(0, HOF_PER_YEAR):
		var why := "Cartel %s" % f.record_text()
		if f.titles_won > 0:
			why += ", %d %s" % [f.titles_won, "cinturão" if f.titles_won == 1 else "cinturões"]
		if f.title_defenses > 0:
			why += ", %d %s" % [f.title_defenses, "defesa" if f.title_defenses == 1 else "defesas"]
		w.hall.append({"id": f.id, "name": f.display_name(), "year": year, "div": f.division, "nation": f.nation, "text": why, "score": snappedf(legacy_score(f), 0.1)})
		names.append(f.display_name())
	if not names.is_empty():
		var ids: Array = cands.slice(0, HOF_PER_YEAR).map(func(f: Fighter) -> int: return f.id)
		w.add_news("hall", "Hall da Fama, turma de %d: %s." % [year, ", ".join(names)], ids, true)


## Tira do save os aposentados sem história, alguns anos depois (o save não cresce para sempre).
static func _prune(w: GameWorld) -> void:
	var keep := {}
	for b: Bout in w.bouts.values():
		keep[b.a] = true
		keep[b.b] = true
	for o: Dictionary in w.offers:
		keep[int(o.get("fighter", -1))] = true
		keep[int(o.get("opp", -1))] = true
	for i: Dictionary in w.incidents:
		for k: String in ["fighter", "opp", "sub"]:
			keep[int(i.get(k, -1))] = true
	for fid: int in w.followed:
		keep[fid] = true
	for h2: Dictionary in w.hall:
		keep[int(h2["id"])] = true
	for a: Dictionary in w.awards:
		for id: int in _award_ids(a["items"]):
			keep[id] = true
	# Quem aparece no histórico de alguém que ainda luta continua no mundo (a linha abre a ficha).
	for f0: Fighter in w.fighters.values():
		if f0.retired:
			continue
		for h: Dictionary in f0.history:
			keep[int(h.get("opp", -1))] = true
	LeaguePast.keep_ids(w, keep)
	History.keep_ids(w, keep)
	var gone := {}
	for f: Fighter in w.fighters.values():
		if not f.retired or keep.has(f.id) or w.week - f.retired_week < PRUNE_AFTER:
			continue
		if f.titles_won > 0:
			continue
		gone[f.id] = f.display_name()
	for fid: int in gone:
		w.fighters.erase(fid)
	LeaguePast.forget(w, gone)


# --- Para as telas -----------------------------------------------------------------------

## Recordes da liga entre todos os lutadores que o mundo ainda lembra.
static func records(w: GameWorld) -> Array:
	var defs := [
		["Mais vitórias", func(f: Fighter) -> int: return int(f.record["w"])],
		["Mais nocautes", func(f: Fighter) -> int: return int(f.record.get("ko_w", 0))],
		["Mais finalizações", func(f: Fighter) -> int: return int(f.record.get("sub_w", 0))],
		["Mais defesas de cinturão", func(f: Fighter) -> int: return f.title_defenses],
		["Mais cinturões conquistados", func(f: Fighter) -> int: return f.titles_won],
		["Maior sequência de vitórias", func(f: Fighter) -> int: return best_streak(f)],
	]
	var out: Array = []
	for d: Array in defs:
		var getter: Callable = d[1]
		var top: Array = []
		for f: Fighter in w.fighters.values():
			var v := int(getter.call(f))
			if v > 0:
				top.append([v, f])
		top.sort_custom(func(x: Array, y: Array) -> bool: return int(x[0]) > int(y[0]) or (int(x[0]) == int(y[0]) and (x[1] as Fighter).id < (y[1] as Fighter).id))
		out.append({"title": String(d[0]), "top": top.slice(0, 3)})
	return out


static func best_streak(f: Fighter) -> int:
	var best := 0
	var cur := 0
	for h: Dictionary in f.history:
		if String(h["res"]) == "V":
			cur += 1
			best = maxi(best, cur)
		elif String(h["res"]) in ["D", "E"]:
			cur = 0
	return best


## Prêmios que um lutador ganhou (para o perfil): ["Lutador do ano 2028", ...]
static func honors(w: GameWorld, f: Fighter) -> Array:
	var out: Array = []
	for a: Dictionary in w.awards:
		for it: Dictionary in a["items"]:
			if int(it.get("id", -1)) == f.id:
				out.append("%s %d" % [String(it["title"]), int(a["year"])])
	for h: Dictionary in w.hall:
		if int(h["id"]) == f.id:
			out.push_front("Hall da Fama (turma de %d)" % int(h["year"]))
	return out
