class_name Rankings
extends RefCounted
## Ranking de cada categoria. O top 15 é o do painel (ver `rebuild`, 3.31); o resto da fila sai do
## rating público (tipo Elo, só resultados e adversários),
## com desconto para quem está parado e um empurrão para a sequência. O campeão fica à parte.
## Os mais bem colocados lutam na Liga Global (camada 2); o meio, no circuito continental (1);
## o resto, nos eventos regionais (0).


## Quantos do topo entram na comparação com a semana anterior.
const PREV_TOP := 20
## Movimento de quem não estava no topo da semana anterior.
const MOVE_NEW := 999


## Quanto ele andou no ranking desde a semana anterior: positivo subiu, negativo desceu,
## MOVE_NEW entrou agora, 0 parado (ou sem base para comparar).
static func move(w: GameWorld, f: Fighter) -> int:
	if f == null or not w.rank_prev.has(f.division):
		return 0
	var now := w.rank_of(f)
	if now < 1 or now > 15:
		return 0
	var prev: Array = w.rank_prev[f.division]
	if prev.is_empty():
		return 0
	var i := prev.find(f.id)
	if i < 0:
		# O campeão que perdeu o cinturão volta ao ranking: não é "novo".
		return 0 if f.titles_won > 0 else MOVE_NEW
	return (i + 1) - now


## A posição tem que ser a da categoria disputada. Na superluta, o
## desafiante pode carregar o cinturão de outro peso.
static func rank_at(w: GameWorld, f: Fighter, division: String) -> int:
	if int(w.champions.get(division, -1)) == f.id:
		return 0
	return w.rank_of(f) if f.division == division else -1


static func _opponent_rank(w: GameWorld, f: Fighter, h: Dictionary) -> int:
	if h.has("opp_rank"):
		return int(h.opp_rank)
	var b := w.bout(int(h.get("bout", -1)))
	if b == null or not b.has(f.id):
		return -1
	return int(b.result.get("rb" if b.a == f.id else "ra", -1))


## Uma decisão majoritária também deixou dúvida na comissão. Derrotas
## apertadas custam menos. Margens amplas nos três cartões valem um pouco mais.
static func _close(result: Dictionary) -> bool:
	var detail := String(result.get("detail", ""))
	return detail.contains("dividida") or detail.contains("majoritária")


static func wide_decision(b: Bout) -> bool:
	var cards: Array = b.result.get("cards", [])
	var side := int(b.result.get("winner", -1))
	if b.result.get("method") != "DEC" or cards.size() != 3 or side not in [0, 1]:
		return false
	for card: Array in cards:
		if card.size() != 2 or int(card[side]) - int(card[1 - side]) < b.rounds:
			return false
	return true


## Mérito dos últimos dois anos. Usa a posição da noite mesmo quando o jogo
## já arquivou a luta. Não reconstrói o passado pela colocação atual do rival.
static func resume_score(w: GameWorld, f: Fighter, across := false) -> float:
	var points := 0.0
	var seen := {}
	var count := 0
	for i in range(f.history.size() - 1, -1, -1):
		var h: Dictionary = f.history[i]
		var age := w.week - int(h.get("week", -999))
		if age > 104 or count >= 6:
			break
		if age < 0 or h.get("method") == "SR" or h.get("res") not in ["V", "D", "E"]:
			continue
		if not across and h.get("div", f.division) != f.division:
			continue
		var tier := int(h.get("tier", 0))
		if across and tier != 2:
			continue
		var opponent := int(h.get("opp", -1))
		var pos := _opponent_rank(w, f, h) if tier == 2 else -1
		var quality := 0.0
		if tier == 2 and pos >= 0 and pos <= RANKED:
			quality = 1.25 if pos == 0 else (1.0 if pos <= 5 else (0.65 if pos <= 10 else 0.4))
		var weight := 1.0 - smoothstep(12.0, 105.0, age)
		var close := _close(h)
		var stopped: bool = h.get("method") in ["FIN", "KO", "TKO"]
		var value := 0.0
		if h.res == "V":
			value = 4.0 + 15.0 * quality + (3.0 if stopped else (-1.5 if close else 0.0))
			if h.get("wide", false):
				value += 1.5
			if h.get("defense", false) or h.get("dethroned", false):
				value += 4.0
			if seen.has(opponent):
				value *= 0.55
			if opponent >= 0:
				seen[opponent] = true
		elif h.res == "D":
			var cost := 3.0 if stopped else (1.5 if h.get("wide", false) else 0.0)
			value = -(14.0 - 7.0 * quality + cost) * (0.6 if close else 1.0)
		else:
			value = (quality - 0.5) * 4.0
		points += value * weight
		count += 1
	return clampf(points, -55.0, 85.0)


static func score(w: GameWorld, f: Fighter) -> float:
	var idle := _idle(w, f)
	return f.rating + clampi(f.streak, -3, 5) * 4.0 + resume_score(w, f) - minf(180.0, maxf(0.0, idle - 40.0) * 2.5)


## Lista independente da fila de desafiante de cada organização. Na comparação
## entre pesos usamos a diferença para a mediana de cada divisão.
static func worldwide(w: GameWorld, sex: String, division: String = "p4p") -> Array:
	var rows := []
	var levels := {}
	var regional := {}
	for holder in w.cont_belts.values():
		regional[int(holder)] = true
	for f: Fighter in w.fighters.values():
		if f.retired or not f.is_pro() or f.sex != sex or (division != "p4p" and f.division != division):
			continue
		if int(f.record.w) + int(f.record.l) + int(f.record.d) == 0:
			continue
		var points := score(w, f)
		var belt := int(w.champions.get(f.division, -1)) == f.id
		if not levels.has(f.division):
			levels[f.division] = []
		levels[f.division].append(f.rating)
		if belt:
			points += 40.0
		elif Leagues.signed(f) and int(w.leagues.get(Leagues.org_of(f),{}).get("champ",{}).get(f.division,-1)) == f.id:
			points += 25.0
			belt = true
		elif regional.has(f.id):
			points += 15.0
			belt = true
		rows.append({"id":f.id,"div":f.division,"belt":belt,"points":points})
	if division == "p4p":
		for ratings: Array in levels.values():
			ratings.sort()
		for row: Dictionary in rows:
			var ratings: Array = levels[row.div]
			var middle := floori(ratings.size()*0.5)
			row.points -= (float(ratings[middle]) + float(ratings[ratings.size()-1-middle]))*0.5
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.id < b.id if a.points == b.points else a.points > b.points)
	return rows


## Posição depois da noite, gravada na luta quando o ranking da semana sai (Career.advance_week):
## "ra2" e "rb2", na mesma escala de "ra"/"rb" (0 = campeão, posição na lista, -1 = fora dela).
## Saves antigos não têm: `bout_move` usa o ranking de agora enquanto a luta for a última dele.
static func stamp_event(w: GameWorld, ev: FightEvent) -> void:
	for bid: int in ev.bouts:
		var b := w.bout(bid)
		if b == null or b.result.is_empty() or b.result.has("ra2"):
			continue
		var fa := w.fighter(b.a)
		var fb := w.fighter(b.b)
		b.result["ra2"] = w.rank_of(fa) if fa != null and fa.division == b.division else -1
		b.result["rb2"] = w.rank_of(fb) if fb != null and fb.division == b.division else -1


## Quanto o lutador subiu ou caiu no ranking da categoria com esta luta (a setinha das telas).
## Devolve {before, after, move, kind, text}:
## - before/after: 0 = campeão, 1 a 15 = posição no top 15, -1 = fora do top 15 (NR);
## - move: posições ganhas (> 0 subiu, < 0 caiu, 0 ficou); entrar no top 15 conta a partir do 16º;
## - kind: "sobe", "cai", "igual", "entra", "sai", "campeao" (ganhou o cinturão), "perdeu_cinturao",
##   "defendeu", "fora" (fora do top 15 antes e depois) ou "" (luta sem resultado ou sem dado);
## - text: "▲3", "▼2", "=", "NOVO", "SAIU", "C" ou "" (rótulo curto para a seta).
## Até o ranking da semana sair, `after` é o ranking ao vivo (a luta já mexe nele na hora, ver
## `apply_result`).
static func bout_move(w: GameWorld, b: Bout, fid: int) -> Dictionary:
	var out := {"before": -1, "after": -1, "move": 0, "kind": "", "text": ""}
	if b == null or not b.has(fid) or b.result.is_empty() or not b.result.has("ra"):
		return out
	var side_a := fid == b.a
	var before := int(b.result.get("ra" if side_a else "rb", -1))
	var after := -1
	var key := "ra2" if side_a else "rb2"
	if b.result.has(key):
		after = int(b.result[key])
	else:
		var f := w.fighter(fid)
		if f == null or f.division != b.division:
			return out
		after = w.rank_of(f)
	before = _top_pos(before)
	after = _top_pos(after)
	out["before"] = before
	out["after"] = after
	if before == 0 and after == 0:
		out["kind"] = "defendeu"
		out["text"] = "C"
	elif after == 0:
		out["kind"] = "campeao"
		out["text"] = "C"
		out["move"] = (RANKED + 1 if before < 0 else before)
	elif before == 0:
		out["kind"] = "perdeu_cinturao"
		out["move"] = -(RANKED + 1 if after < 0 else after)
		out["text"] = "▼%d" % absi(int(out["move"]))
	elif before < 0 and after < 0:
		out["kind"] = "fora"
		out["text"] = "NR"
	elif before < 0:
		out["kind"] = "entra"
		out["move"] = RANKED + 1 - after
		out["text"] = "NOVO"
	elif after < 0:
		out["kind"] = "sai"
		out["move"] = -(RANKED + 1 - before)
		out["text"] = "SAIU"
	else:
		out["move"] = before - after
		out["kind"] = "sobe" if before > after else ("cai" if before < after else "igual")
		out["text"] = "▲%d" % (before - after) if before > after else ("▼%d" % (after - before) if before < after else "=")
	return out


## Os movimentos de todos os lutadores de uma noite, na ordem do card: [{fid, bout, ...bout_move}].
static func event_moves(w: GameWorld, ev: FightEvent) -> Array:
	var out: Array = []
	if ev == null:
		return out
	for bid: int in ev.bouts:
		var b := w.bout(bid)
		if b == null or b.result.is_empty():
			continue
		for fid: int in [b.a, b.b]:
			var m := bout_move(w, b, fid)
			if String(m["kind"]) == "":
				continue
			m["fid"] = fid
			m["bout"] = b.id
			out.append(m)
	return out


static func _top_pos(r: int) -> int:
	return r if r >= 0 and r <= RANKED else -1


## A ordem esportiva para o cinturão pode divergir do ranking publicado.
## Usa a classificação do adversário na noite, sem reescrever o passado
## quando ele muda de divisão ou perde posições. Janela de 18 meses.
static func claim(w: GameWorld, f: Fighter) -> Dictionary:
	var best := 999
	var wins := 0
	var form := 0.0
	var latest := ""
	var seen := {}
	var champion := int(w.champions.get(f.division, -1))
	for idx in range(f.history.size() - 1, -1, -1):
		var h: Dictionary = f.history[idx]
		var age := w.week - int(h.get("week", -999))
		if age > 78:
			break
		var res := String(h.get("res", ""))
		if age < 0 or res not in ["V", "D", "E"] or h.get("method") == "SR":
			continue
		# O arquivo de resultados pode já ter descartado a luta. A ficha
		# conserva categoria, casa e posição do adversário naquela noite.
		var bout := w.bout(int(h.get("bout", -1)))
		if bout != null and (not bout.has(f.id) or bout.result.get("method") == "SR"):
			continue
		var division := String(h.get("div", bout.division if bout != null else ""))
		var opponent := int(h.get("opp", bout.other(f.id) if bout != null else -1))
		if division != f.division or opponent < 0 or int(h.get("tier", 2)) != 2:
			continue
		var before := _opponent_rank(w, f, h)
		var weight := lerpf(1.0, 0.35, smoothstep(12.0, 78.0, age))
		if latest == "":
			latest = res
			if res == "D":
				var against_champ := before == 0 or opponent == champion
				form -= (0.45 if _close(h) else (1.6 if against_champ else 1.1)) * weight
		if seen.has(opponent):
			continue
		seen[opponent] = true
		if res != "V" or before < 0 or before > 15:
			continue
		wins += 1
		best = mini(best, before)
		var victory := 1.85 if before <= 5 else (1.05 if before <= 10 else 0.55)
		if _close(h):
			victory *= 0.8
		elif h.get("method") in ["KO", "TKO", "FIN"] or h.get("wide", false):
			victory += 0.2
		form += victory * weight
	form = minf(form, 3.5)
	var idle := _idle(w, f)
	form -= clampf((idle - 36) / 18.0, 0.0, 2.0)
	var rank := w.rank_of(f)
	return {"wins":wins, "best":best, "last":latest, "idle":idle, "form":form,
		"priority":(100.0 if w.is_interim(f) else 0.0) + form - rank}


static func claim_line(d: Dictionary) -> String:
	if d.idle > 44:
		return I18n.t("Sem lutar há %d semanas") % d.idle
	if d.last == "D":
		return I18n.t("Vem de derrota na categoria")
	if d.best == 0:
		return I18n.t("Venceu o campeão da época")
	if d.wins >= 2:
		return I18n.t("Venceu %d rivais do top 15") % d.wins
	if d.wins == 1:
		return I18n.t("Venceu o então nº %d") % d.best
	return ""


static func title_queue(w: GameWorld, div: String, limit := 5) -> Array:
	var scores := {}
	var list := []
	var ids: Array = w.rankings.get(div, [])
	for idx in mini(limit, ids.size()):
		var f := w.fighter(int(ids[idx]))
		if f == null or f.retired or f.division != div or f.promo.has("rv") or Leagues.signed(f):
			continue
		if Promotions.ready(w) and not Promotions.on_roster(w, f):
			continue
		scores[f.id] = claim(w, f).priority
		list.append(f)
	list.sort_custom(func(a: Fighter, b: Fighter) -> bool:
		if scores[a.id] == scores[b.id]:
			return w.rank_of(a) < w.rank_of(b)
		return scores[a.id] > scores[b.id])
	return list


## 3.31: o top 15 funciona como o painel de jornalistas do UFC, não como uma tabela de pontos.
## Quem está na lista só sobe ou desce por resultado (ver `shifted`): vencer alguém acima toma o
## lugar dele, vencer alguém abaixo anda pouco, perder para quem está acima custa pouco e perder
## para quem está abaixo derruba para baixo do vencedor. O campeão que perde o cinturão vira o nº 1.
## Quem fica parado mais de um ano escorrega (uma posição a cada oito semanas) e, com um ano e
## meio sem lutar nem luta marcada, sai da lista. A vaga aberta vai para o melhor de fora pela conta
## de antes (rating público, sequência). Quem troca de categoria entra pela fama que traz
## (`vida.rank_in`, ver WeightPlan.change). Abaixo do 15º a fila segue a conta de antes.
const RANKED := 15
## Semanas sem lutar até começar a escorregar e até sair do top 15.
const IDLE_SLIDE := 52
const IDLE_OUT := 78
## Só existe nos saves novos que partiram do ranking oficial embutido.
const UFC_OPENING_WEEK := "_ufc_rank_open_week"


static func rebuild(w: GameWorld) -> void:
	_p4p_cache.clear()
	w.circuit_tiers.clear()
	var opening_week := int(w.event_counters.get(UFC_OPENING_WEEK, -1))
	if opening_week >= 0 and w.week > opening_week:
		w.event_counters.erase(UFC_OPENING_WEEK)
	var official_opening := opening_week >= 0 and opening_week == w.week and Promotions.expanded(w)
	if official_opening and RealWorld.is_real(w) and not w.site.has("p4p_seed"):
		_seed_p4p(w)
	elif w.site.has("p4p_seed") and w.week >= int(w.site.p4p_seed.week) + 52:
		w.site.erase("p4p_seed")
	# Na primeira vez da semana guarda o topo de antes: é a base do "Subiu 2" / "Desceu 1" / "Novo".
	var new_week := w.week != w.rank_week
	if new_week:
		w.rank_week = w.week
		w.rank_prev = {}
		for div: String in w.rankings:
			w.rank_prev[div] = (w.rankings[div] as Array).slice(0, PREV_TOP)
	var by_div := {}
	# O elenco do UFC vem antes no ranking: quem tem contrato está na frente da fila de fora.
	var roster := Promotions.ready(w)
	for f: Fighter in w.fighters.values():
		# Quem está na liga rival sai do ranking até o contrato acabar (Rival).
		if f.retired or not f.is_pro() or f.promo.has("rv"):
			continue
		if int(w.champions.get(f.division, -1)) == f.id:
			continue
		if not by_div.has(f.division):
			by_div[f.division] = {}
		by_div[f.division][f.id] = score(w, f) + (100000.0 if w.is_interim(f) else 0.0) + (50000.0 if roster and Promotions.on_roster(w, f) else 0.0)
	for d: Dictionary in DataDB.divisions():
		var div := String(d["id"])
		var keys: Dictionary = by_div.get(div, {})
		var official_panel := official_opening and Promotions.has_division(w, div)
		var top: Array = []
		var it := Titles.interim_of(w, div)
		if it != null and keys.has(it.id):
			top.append(it.id)
		for fid: int in w.rankings.get(div, []):
			if top.size() >= RANKED:
				break
			var f := w.fighter(fid)
			if not keys.has(fid) or top.has(fid) or (roster and not Promotions.on_roster(w, f)):
				continue
			if _idle(w, f) > IDLE_OUT and f.bout_id < 0 and not (official_panel and _opening_athlete(w, f)):
				continue
			top.append(fid)
		# Quem chegou de outra categoria com nome entra direto no lugar que a fama dá.
		for fid: int in keys:
			var f := w.fighter(fid)
			if not f.vida.has("rank_in"):
				continue
			var at := int(f.vida["rank_in"])
			f.vida.erase("rank_in")
			if top.has(fid) or (roster and not Promotions.on_roster(w, f)):
				continue
			top.insert(clampi(at - 1, 0 if it == null else 1, top.size()), fid)
		if top.size() > RANKED:
			top.resize(RANKED)
		# Parado há mais de um ano: escorrega uma posição a cada oito semanas.
		if new_week:
			for i in range(top.size() - 2, -1, -1):
				var f := w.fighter(int(top[i]))
				var idle := _idle(w, f)
				if (idle > IDLE_SLIDE and f.bout_id < 0 and (idle - IDLE_SLIDE) % 8 == 0
					and not w.is_interim(f) and not (official_panel and _opening_athlete(w, f))):
					var tmp: int = top[i + 1]
					top[i + 1] = top[i]
					top[i] = tmp
		var rest: Array = []
		for fid: int in keys:
			if not top.has(fid):
				var candidate := w.fighter(fid)
				var points := float(keys[fid])
				# Sem o desconto, um ex-top 15 afastado reentrava na primeira vaga.
				if _idle(w, candidate) > IDLE_OUT and candidate.bout_id < 0:
					points -= 1500.0
				rest.append([points, fid])
		rest.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0] if a[0] != b[0] else a[1] < b[1])
		w.rankings[div] = top + rest.map(func(x: Array) -> int: return int(x[1]))


## O elenco oficial é marcado antes da assinatura, e contratado em Promotions.ensure.
static func _opening_athlete(w: GameWorld, f: Fighter) -> bool:
	return RealWorld.is_real_fighter(f) and (f.vida.has("ufc_start") or Promotions.on_roster(w, f))


static func _idle(w: GameWorld, f: Fighter) -> int:
	if f.last_fight_week <= -900:
		return 0
	# A fila publicada na largada é a de verdade. Semanas anteriores ao jogo não
	# tiram um atleta real da lista; a inatividade passa a contar da primeira semana.
	if f.last_fight_week < 0 and RealWorld.is_real_fighter(f):
		return maxi(0, w.week)
	return maxi(0, w.week - f.last_fight_week)


## A lista depois de uma luta, como o painel faria (não mexe no mundo). `lst` é a fila da categoria
## antes da luta (sem o campeão); `champ` o campeão antes da luta. Quem não está na fila e não é da
## categoria (o campeão de outra que veio para a superluta) não entra nela.
static func shifted(w: GameWorld, lst: Array, champ: int, winner: int, loser: int, finish: bool, close: bool, title: bool, div: String) -> Array:
	var out := lst.duplicate()
	var deep := maxi(out.size(), RANKED + 10)
	var pw := out.find(winner)
	var pl := out.find(loser)
	var w_here := pw >= 0 or _belongs(w, winner, div)
	var l_here := pl >= 0 or _belongs(w, loser, div)
	pw = pw if pw >= 0 else deep
	pl = pl if pl >= 0 else deep
	var tw := pw
	var tl := pl
	if title and loser == champ:
		# O cinturão trocou de mão: o vencedor sai da fila e o ex-campeão é o primeiro dela.
		out.erase(winner)
		if l_here:
			out.erase(loser)
			out.insert(0, loser)
		return out
	if title or winner == champ:
		# Defesa do cinturão (ou cinturão vago): quem perdeu cai pouco, quem ganhou sai da fila.
		out.erase(winner)
		tl = pl + (1 if finish else 0)
		if pl < deep and tl != pl:
			out.erase(loser)
			out.insert(clampi(tl, 0, out.size()), loser)
		return out
	if pw > pl:
		# Zebra: o vencedor toma o lugar de quem venceu (vindo de muito longe, um pouco abaixo) e
		# o derrotado cai para baixo dele.
		var gap := pw - pl
		tw = pl + (0 if gap <= 5 else mini(5, ceili((gap - 5) * 0.25)))
		if close:
			tw += 1
		# Quem vence um top 15 entra no painel. Uma decisão apertada
		# contra o vizinho de cima também conta como ultrapassagem.
		tw = mini(tw, pw - 1)
		if pl < RANKED:
			tw = mini(tw, RANKED - 1)
		tl = tw + 1 + (1 if finish else 0) + (1 if pw >= RANKED else 0)
	else:
		# O favorito venceu: anda pouco; o derrotado perde uma ou duas posições.
		var up := 0
		if pl < RANKED:
			up = (1 if pl - pw <= 4 else 0) + (1 if finish and pw >= 5 else 0)
		elif finish and pw >= 8:
			up = 1
		# Uma decisão apertada sobre alguém abaixo confirma a posição.
		# Uma vitória expressiva sobre outro ranqueado coroa a boa fase.
		if close:
			up = 0
		elif finish and pl < RANKED and pw > 2 and w != null:
			var f := w.fighter(winner)
			if f != null and f.streak >= 3:
				up = mini(2, up + 1)
		tw = maxi(0, pw - up)
		tl = pl if pw <= 2 and not finish else pl + 1 + (1 if finish else 0)
	out.erase(winner)
	out.erase(loser)
	var first := [winner, tw, w_here] if tw <= tl else [loser, tl, l_here]
	var second := [loser, tl, l_here] if tw <= tl else [winner, tw, w_here]
	for x: Array in [first, second]:
		if bool(x[2]) and int(x[1]) < deep:
			out.insert(clampi(int(x[1]), 0, out.size()), int(x[0]))
		elif bool(x[2]):
			out.append(int(x[0]))
	return out


static func _belongs(w: GameWorld, fid: int, div: String) -> bool:
	var f := w.fighter(fid) if w != null else null
	return f != null and f.division == div


## Cada divisão tem sua própria distribuição de Elo. Comparamos a distância
## até a mediana da elite local, depois o currículo, os cinturões e a atividade.
const P4P_N := 15
static var _p4p_cache := {}


## O painel já publicado entra uma única vez em uma nova carreira oficial.
## Guardar por ID preserva o save caso o atleta seja renomeado no editor ou
## uma atualização futura traga outro ranking de abertura.
static func _seed_p4p(w: GameWorld) -> void:
	var book: Dictionary = DataDB._load(RealWorld.UFC_RANKINGS).get("p4p", {})
	var names := {}
	for sex: String in book:
		for item: Dictionary in book[sex]:
			names[item.ficha] = int(item.rank)
			if MirrorWorld.is_mirror(w):
				names[MirrorWorld.athlete(item.ficha)] = int(item.rank)
	var seed_data := {"week": w.week}
	for f: Fighter in w.fighters.values():
		if f.retired or not RealWorld.is_real_fighter(f):
			continue
		var key := (f.first + " " + f.last).strip_edges()
		if names.has(key):
			seed_data[str(f.id)] = names[key]
	if seed_data.size() > 1:
		w.site["p4p_seed"] = seed_data


## A sequência no circuito de acesso não vale como uma sequência no topo.
## Na largada, a série anterior à carreira vale até a estreia na liga.
static func _top_streak(f: Fighter) -> int:
	var streak := 0
	for i in range(f.history.size() - 1, -1, -1):
		var h: Dictionary = f.history[i]
		if h.get("method") == "SR" or h.get("res") not in ["V", "D", "E"]:
			continue
		if int(h.get("tier", 0)) != 2 or h.res == "E":
			return streak
		var step := 1 if h.res == "V" else -1
		if streak * step < 0:
			return streak
		streak += step
		if streak >= 6 or streak <= -3:
			return streak
	return clampi(f.streak, -3, 6) if streak == 0 or streak * f.streak > 0 else streak


## Os mesmos componentes alimentam a ordenação e o detalhamento na tela.
static func _p4p_parts(w: GameWorld, f: Fighter, median: float, position: int) -> Dictionary:
	var belts := w.champions.values().count(f.id)
	var reign := 0.0
	if belts > 0:
		reign = 38.0 + minf(30.0, f.title_defenses * 6.0) + (16.0 if belts > 1 else 0.0)
	elif w.is_interim(f):
		reign = 22.0
	var standing := clampf((f.rating - median) * 0.25, -34.0, 42.0) - float(position) * 2.0
	var results := resume_score(w, f, true)
	var streak := _top_streak(f) * 2.5
	var belts_score := reign + mini(f.titles_won, 3) * 2.0
	var inactivity := clampf((_idle(w, f) - 32.0) * 1.1, 0.0, 70.0)
	# O ponto de partida perde peso ao longo de um ano e desaparece
	# mais cedo para quem já fez três lutas na liga. O resultado da noite
	# e a inatividade sempre contam por inteiro.
	var opening := 0.0
	var weight := 0.0
	var initial: Dictionary = w.site.get("p4p_seed", {})
	if not initial.is_empty():
		var since := int(initial.week)
		var bouts := 0
		for i in range(f.history.size() - 1, -1, -1):
			var h: Dictionary = f.history[i]
			if int(h.get("week", -1)) < since or bouts >= 3:
				break
			if int(h.get("tier", 0)) == 2 and h.get("res") in ["V", "D", "E"] and h.get("method") != "SR":
				bouts += 1
		weight = clampf(1.0 - (w.week - since) / 52.0, 0.0, 1.0) * (1.0 - bouts / 3.0)
		var initial_rank := int(initial.get(str(f.id), P4P_N + 1))
		opening = (P4P_N + 1 - initial_rank) * 5.0 * weight
		standing *= 1.0 - weight
		streak *= 1.0 - weight
		belts_score *= 1.0 - weight
	return {"standing":standing, "results":results, "streak":streak, "titles":belts_score,
		"idle":-inactivity, "opening":opening, "weight":weight,
		"score":standing + results + streak + belts_score - inactivity + opening}


static func p4p_score(w: GameWorld, f: Fighter, median: float, position: int) -> float:
	return float(_p4p_parts(w, f, median, position).score)


static func _p4p_table(w: GameWorld, sex: String) -> Dictionary:
	var ck := "%d|%d|%s" % [w.get_instance_id(), w.week, sex]
	if _p4p_cache.has(ck):
		return _p4p_cache[ck]
	if _p4p_cache.size() > 8:
		_p4p_cache.clear()
	var roster := Promotions.ready(w)
	var pool := {}
	for d: Dictionary in DataDB.divisions():
		if String(d["sex"]) != sex:
			continue
		var div := String(d["id"])
		if roster and not Promotions.has_division(w, div):
			continue
		var lst: Array = w.rankings.get(div, [])
		var ids := [int(w.champions.get(div, -1))] + lst.slice(0, RANKED)
		var eligible := {}
		var ratings: Array[float] = []
		for rank in ids.size():
			var f := w.fighter(int(ids[rank]))
			if f == null or f.retired or not f.is_pro() or Rival.signed(f) or Leagues.signed(f):
				continue
			if f.sex != sex or (rank > 0 and f.division != div):
				continue
			if (roster and not Promotions.on_roster(w, f)) or _idle(w, f) > IDLE_OUT:
				continue
			if not eligible.has(f.id):
				eligible[f.id] = rank
				ratings.append(f.rating)
		if ratings.is_empty():
			continue
		ratings.sort()
		var mid := ratings.size() >> 1
		var median := (ratings[mid] + ratings[(ratings.size() - 1) >> 1]) * 0.5
		for fid: int in eligible:
			var parts := _p4p_parts(w, w.fighter(fid), median, int(eligible[fid]))
			# Campeão de duas divisões ocupa uma única linha.
			if not pool.has(fid) or parts.score > pool[fid].score:
				parts["div"] = div
				pool[fid] = parts
	var ordered := pool.keys()
	ordered.sort_custom(func(a: int, b: int) -> bool:
		if pool[a].score != pool[b].score:
			return pool[a].score > pool[b].score
		if pool[a].results != pool[b].results:
			return pool[a].results > pool[b].results
		return a < b)
	var out := {"ids":ordered.slice(0, P4P_N), "parts":pool}
	_p4p_cache[ck] = out
	return out


static func p4p(w: GameWorld, sex: String) -> Array:
	return _p4p_table(w, sex).ids


static func p4p_details(w: GameWorld, f: Fighter) -> Dictionary:
	return _p4p_table(w, f.sex).parts.get(f.id, {})


## Posição dele no peso por peso (1 a 15) ou 0 fora da lista.
static func p4p_rank(w: GameWorld, f: Fighter) -> int:
	if f == null:
		return 0
	return p4p(w, "f" if f.is_female() else "m").find(f.id) + 1


## Quantos lutam na Liga Global por categoria (além do campeão).
static func lgc_size(div: String) -> int:
	var d := DataDB.division(div)
	return clampi(int(int(d.get("count", 60)) * 0.3), 10, 32)


## Com uma categoria de quase 100 contratos, classificar os demais pelo tamanho
## global deixaria o circuito continental vazio. Separamos só os livres, na ordem
## do ranking do jogo, mantendo vagas nos dois níveis de acesso.
static func _circuit_tiers(w: GameWorld, div: String) -> Dictionary:
	var ids := []
	for fid: int in w.rankings.get(div, []):
		var candidate := w.fighter(fid)
		if candidate == null or candidate.retired or Promotions.on_roster(w, candidate) or Leagues.signed(candidate) or Rival.signed(candidate):
			continue
		ids.append(fid)
	var tiers := {}
	for i in ids.size():
		tiers[ids[i]] = 1 if i < floori(ids.size() * 0.5) else 0
	return tiers


static func tier_of(w: GameWorld, f: Fighter) -> int:
	var r := w.rank_of(f)
	if Promotions.ready(w):
		# Com o elenco montado, o UFC é de quem tem contrato (ver Promotions).
		if r == 0 or Promotions.on_roster(w, f):
			return 2
		if Promotions.expanded(w):
			# Contrato exclusivo: a camada é a das noites da casa (Houses).
			if Houses.active(w) and Houses.exclusive(w, f):
				return Houses.tier_of_house(Houses.of(w, f))
			if not w.circuit_tiers.has(f.division):
				w.circuit_tiers[f.division] = _circuit_tiers(w, f.division)
			return int(w.circuit_tiers[f.division].get(f.id, 0))
		var n0: int = (w.rankings.get(f.division, []) as Array).size()
		return 1 if r > 0 and r <= int(n0 * 0.62) else 0
	if r == 0 or (r > 0 and r <= lgc_size(f.division)):
		return 2
	var n: int = (w.rankings.get(f.division, []) as Array).size()
	if r > 0 and r <= int(n * 0.62):
		return 1
	return 0


static func tier_name(tier: int) -> String:
	if tier == 2:
		return Promotions.top_name()
	return String(((DataDB.mma()["promotions"] as Dictionary)[str(tier)] as Dictionary)["name"])


## Resultado de uma luta no rating, na sequência e no cinturão.
static func apply_result(w: GameWorld, b: Bout) -> void:
	var fa := w.fighter(b.a)
	var fb := w.fighter(b.b)
	var win := int(b.result.get("winner_id", -1))
	var method := String(b.result.get("method", "DEC"))
	if method == "SR":
		return
	_p4p_cache.clear()
	var ea := 1.0 / (1.0 + pow(10.0, (fb.rating - fa.rating) / 400.0))
	var sa := 0.5 if win < 0 else (1.0 if win == fa.id else 0.0)
	var k := 36.0 * (1.15 if method in ["KO", "TKO", "FIN"] else 1.0) * (1.2 if b.title else 1.0)
	var close := method == "DEC" and _close(b.result)
	if close:
		k *= 0.78
	elif wide_decision(b):
		k *= 1.08
	fa.rating += k * (sa - ea)
	fb.rating += k * ((1.0 - sa) - (1.0 - ea))
	for f: Fighter in [fa, fb]:
		if win < 0:
			f.streak = 0
		elif win == f.id:
			f.streak = f.streak + 1 if f.streak >= 0 else 1
		else:
			f.streak = f.streak - 1 if f.streak <= 0 else -1
	var champ_was := int(w.champions.get(b.division, -1))
	var card := w.event(b.event_id)
	# Uma vitória em outra casa vale Elo e currículo, sem furar a fila do UFC.
	if win >= 0 and (card == null or card.tier == 2) and not b.lg.begins_with("vfl") and not b.lg.begins_with("zen"):
		var lost := b.other(win)
		var counted := b.title and (b.title_for < 0 or b.title_for == win)
		w.rankings[b.division] = shifted(w, w.rankings.get(b.division, []), champ_was, win, lost,
			method in ["KO", "TKO", "FIN"], close, counted, b.division)
	if b.title and win >= 0 and (b.title_for < 0 or b.title_for == win):
		var champ_before := int(w.champions.get(b.division, -1))
		w.champions[b.division] = win
		var wf := w.fighter(win)
		if champ_before == win:
			wf.title_defenses += 1
		else:
			wf.titles_won += 1
			# 3.31: o campeão que ganha a superluta na categoria de cima segue com as defesas da dele.
			if wf.division == b.division:
				wf.title_defenses = 0
			var ev := w.event(b.event_id)
			var lf := w.fighter(b.other(win))
			var how := ("venceu %s" % lf.display_name()) if champ_before == lf.id else ("cinturão vago, venceu %s" % lf.display_name() if champ_before < 0 else "venceu %s" % lf.display_name())
			Org.record_title(w, b.division, wf, how, ev.name if ev != null else "")
	Titles.on_result(w, b, win, champ_was)
	Bmf.on_result(w, b, win)
	Superfight.on_result(w, b, win)
