class_name Rankings
extends RefCounted
## Ranking de cada categoria: sai do rating público (tipo Elo, só resultados e adversários),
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


static func score(w: GameWorld, f: Fighter) -> float:
	var sc := f.rating
	var idle := w.week - f.last_fight_week
	if idle > 40:
		sc -= (idle - 40) * 3.0
	sc += clampi(f.streak, -3, 5) * 6.0
	return sc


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
		var bout := w.bout(int(h.get("bout", -1)))
		if bout == null or bout.division != f.division or not bout.has(f.id) or bout.result.get("method") == "SR":
			continue
		var opponent := bout.other(f.id)
		var before := int(bout.result.get("rb" if f.id == bout.a else "ra", -1))
		var weight := lerpf(1.0, 0.35, smoothstep(12.0, 78.0, age))
		if latest == "":
			latest = res
			if res == "D":
				var close := String(h.get("detail", "")).contains("dividida")
				form -= (0.45 if close else (1.6 if opponent == champion else 1.1)) * weight
		if seen.has(opponent):
			continue
		seen[opponent] = true
		if res != "V" or before < 0 or before > 15:
			continue
		wins += 1
		best = mini(best, before)
		form += (1.85 if before <= 5 else (1.05 if before <= 10 else 0.55)) * weight
	form = minf(form, 3.5)
	var idle := maxi(0, w.week - f.last_fight_week) if f.last_fight_week > -900 else 0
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


static func rebuild(w: GameWorld) -> void:
	w.circuit_tiers.clear()
	# Na primeira vez da semana guarda o topo de antes: é a base do "Subiu 2" / "Desceu 1" / "Novo".
	if w.week != w.rank_week:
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
			by_div[f.division] = []
		# O campeão interino é o primeiro da fila.
		by_div[f.division].append([score(w, f) + (100000.0 if w.is_interim(f) else 0.0) + (50000.0 if roster and Promotions.on_roster(w, f) else 0.0), f.id])
	for d: Dictionary in DataDB.divisions():
		var div := String(d["id"])
		var lst: Array = by_div.get(div, [])
		lst.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
		w.rankings[div] = lst.map(func(x: Array) -> int: return int(x[1]))


## Ranking peso por peso (como o da página de rankings do UFC): os 15 melhores de todas as
## categorias de um sexo, entre os campeões e os cinco primeiros de cada fila. Pesa o rating
## público, o cinturão, as defesas e a sequência; com o elenco do UFC montado, só quem tem
## contrato. Guardado por semana.
const P4P_N := 15
static var _p4p_cache := {}


static func p4p(w: GameWorld, sex: String) -> Array:
	var ck := "%d|%d|%s" % [w.get_instance_id(), w.week, sex]
	if _p4p_cache.has(ck):
		return _p4p_cache[ck]
	if _p4p_cache.size() > 8:
		_p4p_cache.clear()
	var roster := Promotions.ready(w)
	var pool: Array = []
	for d: Dictionary in DataDB.divisions():
		if String(d["sex"]) != sex:
			continue
		var div := String(d["id"])
		var ids: Array = []
		var ch := int(w.champions.get(div, -1))
		if ch >= 0:
			ids.append(ch)
		var lst: Array = w.rankings.get(div, [])
		ids.append_array(lst.slice(0, 5))
		for fid: int in ids:
			var f := w.fighter(fid)
			if f == null or f.retired or not f.is_pro():
				continue
			if roster and not Promotions.on_roster(w, f) and fid != ch:
				continue
			var sc := score(w, f)
			if fid == ch:
				sc += 50.0 + float(mini(f.title_defenses, 6)) * 10.0
			elif w.is_interim(f):
				sc += 40.0
			sc += float(mini(f.titles_won, 3)) * 10.0
			pool.append([sc, fid])
	pool.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var out: Array = pool.slice(0, P4P_N).map(func(x: Array) -> int: return int(x[1]))
	_p4p_cache[ck] = out
	return out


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
	var ea := 1.0 / (1.0 + pow(10.0, (fb.rating - fa.rating) / 400.0))
	var sa := 0.5 if win < 0 else (1.0 if win == fa.id else 0.0)
	var k := 36.0 * (1.15 if method in ["KO", "TKO", "FIN"] else 1.0) * (1.2 if b.title else 1.0)
	# Dois cartões contra um movem menos o rating do que um resultado
	# unânime entre os mesmos adversários. O cinturão segue o resultado oficial.
	if method == "DEC" and String(b.result.get("detail", "")).begins_with("decisão dividida"):
		k *= 0.78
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
	if b.title and win >= 0 and (b.title_for < 0 or b.title_for == win):
		var champ_before := int(w.champions.get(b.division, -1))
		w.champions[b.division] = win
		var wf := w.fighter(win)
		if champ_before == win:
			wf.title_defenses += 1
		else:
			wf.titles_won += 1
			wf.title_defenses = 0
			var ev := w.event(b.event_id)
			var lf := w.fighter(b.other(win))
			var how := ("venceu %s" % lf.display_name()) if champ_before == lf.id else ("cinturão vago, venceu %s" % lf.display_name() if champ_before < 0 else "venceu %s" % lf.display_name())
			Org.record_title(w, b.division, wf, how, ev.name if ev != null else "")
	Titles.on_result(w, b, win, champ_was)
