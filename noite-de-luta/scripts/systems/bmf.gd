class_name Bmf
extends RefCounted
## Cinturão BMF (3.31): o título simbólico do UFC para o lutador "mais casca-grossa", criado em
## 2019 para Masvidal x Diaz. Não é de categoria e não mexe no ranking nem no cinturão de verdade:
## vale em lutas de cinco rounds escolhidas pelo espetáculo, entre nomes populares que vão para a
## trocação. Linhagem real até o recorte do UFCStats: Masvidal (2019), Gaethje (2023), Holloway
## (2024, defendeu contra Poirier em 2025), Oliveira (UFC 326, março de 2026).
##
## Mora em `GameWorld.bmf`: {"id": dono (-1 vago), "since": semana, "line": [[semana, id, nome, como,
## evento]], "ok": true}. A luta que vale o título tem `Bout.bmf` e a linha do histórico `bmf`.
## No mundo que anda sozinho a liga marca a defesa uma ou duas vezes por ano; com o título vago, a
## liga junta os dois nomes mais populares dos leves ou dos meio-médios.

## Semanas entre duas lutas do título.
const GAP := 26
## Semanas mínimas parado antes de o dono ser chamado (o camp inteiro de uma luta de cinco rounds).
const REST := 14
const DIVS := ["M70", "M77", "M66"]


static func holder(w: GameWorld) -> Fighter:
	ensure(w)
	var f := w.fighter(int(w.bmf.get("id", -1)))
	return f if f != null and not f.retired else null


## No Mundo real, a linhagem vem das lutas de verdade marcadas como BMF (RealBouts, campo 3).
static func ensure(w: GameWorld) -> void:
	if w.bmf.get("ok", false):
		return
	w.bmf = {"id": -1, "since": 0, "line": [], "ok": true}
	var wins: Array = []
	for f: Fighter in w.fighters.values():
		if not RealWorld.is_real_fighter(f) or not _won_real_bmf(f):
			continue
		for h: Dictionary in PastFights.of(w, f):
			if bool(h.get("bmf", false)) and String(h.get("res", "")) == "V":
				wins.append([int(h.get("week", 0)), f.id, f.display_name(), "venceu %s" % String(h.get("opp_name", "")), String(h.get("event", ""))])
	wins.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) < int(b[0]))
	# Linha de quem ganhou o título (a defesa do mesmo dono fica na linha também, como "defendeu").
	var last := -1
	for x: Array in wins:
		if int(x[1]) == last:
			x[3] = "defendeu contra " + String(x[3]).trim_prefix("venceu ")
		last = int(x[1])
		(w.bmf["line"] as Array).append(x)
	if not wins.is_empty():
		var top: Array = wins.back()
		var f2 := w.fighter(int(top[1]))
		if f2 != null and not f2.retired:
			w.bmf["id"] = f2.id
			var first := int(top[0])
			for i in range(wins.size() - 1, -1, -1):
				if int(wins[i][1]) != f2.id:
					break
				first = int(wins[i][0])
			w.bmf["since"] = first


## 3.36: só quem tem uma vitória BMF no arquivo de lutas de verdade (campo 8 = 3) passa pela lista
## completa do passado. Antes a primeira semana do Mundo real montava o passado dos 1.600 atletas
## só para achar os quatro donos da linhagem (quase 3 s no servidor, bem mais no celular).
static func _won_real_bmf(f: Fighter) -> bool:
	for b: Array in RealBouts.raw(f):
		if b.size() > 8 and int(b[8]) == 3 and String(b[1]) == "V":
			return true
	return false


static func booked(w: GameWorld) -> Bout:
	for b: Bout in w.bouts.values():
		if b.bmf and b.status == "marcada":
			return b
	return null


## Quanto a luta vende como BMF: popularidade, quem decide antes do fim e a sequência.
static func appeal(w: GameWorld, f: Fighter) -> float:
	var r := f.record
	var wins := maxi(1, int(r.get("w", 0)))
	var finishes := float(int(r.get("ko_w", 0)) + int(r.get("sub_w", 0))) / wins
	var rank := w.rank_of(f)
	return f.popularity + finishes * 30.0 + clampi(f.streak, -2, 4) * 4.0 + (12.0 - rank if rank >= 1 and rank <= 12 else 0.0)


## Semana a semana: o dono aposentado deixa o título vago; no mundo que anda sozinho a liga marca
## a defesa (ou a luta pelo título vago).
static func week(w: GameWorld) -> void:
	ensure(w)
	var h := w.fighter(int(w.bmf.get("id", -1)))
	if h != null and (h.retired or not Promotions.on_roster(w, h)) and Promotions.ready(w):
		w.bmf["id"] = -1
		w.add_news("cinturao", "O cinturão BMF fica vago: %s %s." % [h.display_name(), "se aposentou" if h.retired else "deixou o UFC"], [h.id], true)
		h = null
	if w.is_president() or booked(w) != null or not Promotions.ready(w):
		return
	var last := int(w.bmf.get("last", w.bmf.get("since", -999)))
	if w.week - last < GAP:
		return
	if h != null:
		_defense(w, h)
	elif w.week % 13 == 5:
		_vacant(w)


static func _free(w: GameWorld, f: Fighter) -> bool:
	return f != null and not f.retired and f.bout_id < 0 and f.injury.is_empty() and not w.is_user_fighter(f) \
		and Promotions.on_roster(w, f) and w.rank_of(f) != 0 and not w.is_interim(f) and Matchmaker.ready_to_book(w, f, 4) \
		and w.week - f.last_fight_week >= REST


static func _defense(w: GameWorld, h: Fighter) -> void:
	if not _free(w, h):
		return
	var best: Fighter = null
	var best_s := -INF
	for o: Fighter in w.in_division(h.division):
		if o.id == h.id or not _free(w, o) or not Matchmaker.can_face(w, h, o):
			continue
		var rk := w.rank_of(o)
		if rk < 1 or rk > 15:
			continue
		var s := appeal(w, o)
		if s > best_s:
			best_s = s
			best = o
	if best != null:
		_book(w, h, best, "%s defende o cinturão BMF contra %s" % [h.display_name(), best.display_name()])


static func _vacant(w: GameWorld) -> void:
	for div: String in DIVS:
		var pool: Array = []
		for f: Fighter in w.in_division(div):
			var rk := w.rank_of(f)
			if rk >= 1 and rk <= 12 and _free(w, f):
				pool.append(f)
		pool.sort_custom(func(a: Fighter, b: Fighter) -> bool: return appeal(w, a) > appeal(w, b))
		for i in mini(3, pool.size()):
			for j in range(i + 1, mini(6, pool.size())):
				if Matchmaker.can_face(w, pool[i], pool[j]):
					_book(w, pool[i], pool[j], "%s e %s disputam o cinturão BMF, vago" % [pool[i].display_name(), pool[j].display_name()])
					return


static func _book(w: GameWorld, fa: Fighter, fb: Fighter, text: String) -> void:
	for ev: FightEvent in Calendar.open_events(w, 2, w.week + 6, w.week + 12):
		if ev.kind == "dwcs" or not Matchmaker.can_fight_on(w, fa, ev.week) or not Matchmaker.can_fight_on(w, fb, ev.week):
			continue
		var b := Matchmaker.make_bout(w, ev, fa, fb, false, not Card.has_belt(w, ev))
		mark(w, b)
		w.bmf["last"] = w.week
		w.add_news("cinturao", "%s na %s." % [text, ev.name], [fa.id, fb.id], true)
		return


## Pode valer o BMF? ("" = pode): na organização do UFC, com o dono na luta ou o título vago, e
## sem outra luta do título marcada.
static func reason(w: GameWorld, fa: Fighter, fb: Fighter) -> String:
	if not w.plays_ufc() or not Promotions.ready(w):
		return "O cinturão BMF é do UFC."
	if fa.is_female() or fb.is_female():
		return "O cinturão BMF só existe entre os homens."
	if booked(w) != null:
		return "Já há uma luta pelo BMF marcada."
	var h := holder(w)
	if h != null and h.id != fa.id and h.id != fb.id:
		return "O dono do BMF precisa estar na luta."
	return ""


## A luta passa a valer o BMF: cinco rounds, perto do topo do card.
static func mark(w: GameWorld, b: Bout) -> void:
	b.bmf = true
	b.rounds = 5
	var ev := w.event(b.event_id)
	if ev != null:
		Card.refresh(w, ev)


## Resultado (Rankings.apply_result): o vencedor leva o título; empate deixa com o dono.
static func on_result(w: GameWorld, b: Bout, win: int) -> void:
	if not b.bmf or win < 0:
		return
	ensure(w)
	var wf := w.fighter(win)
	var lf := w.fighter(b.other(win))
	var ev := w.event(b.event_id)
	var defended := int(w.bmf.get("id", -1)) == win
	if not defended:
		w.bmf["id"] = win
		w.bmf["since"] = w.week
	w.bmf["last"] = w.week
	(w.bmf["line"] as Array).append([w.week, win, wf.display_name(), ("defendeu contra %s" if defended else "venceu %s") % lf.display_name(), ev.name if ev != null else ""])
	if defended:
		w.add_news("cinturao", "%s vence %s e segue com o cinturão BMF." % [wf.display_name(), lf.display_name()], [win, lf.id], true)
	else:
		w.add_news("cinturao", "%s vence %s e é %s do cinturão BMF." % [wf.display_name(), lf.display_name(), "a nova dona" if wf.is_female() else "o novo dono"], [win, lf.id], true)


## A linhagem para a página dos cinturões: da mais nova para a mais velha.
static func lineage(w: GameWorld) -> Array:
	ensure(w)
	var out: Array = (w.bmf.get("line", []) as Array).duplicate()
	out.reverse()
	return out
