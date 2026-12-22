class_name Superfight
extends RefCounted
## Superluta de campeões (3.31): o campeão de uma categoria sobe uma para desafiar o campeão de
## cima pelo cinturão, sem largar o dele, como Volkanovski x Makhachev (2023), Cormier x Miocic ou
## Pereira subindo para os meio-pesados. Antes, quem queria o segundo cinturão trocava de categoria
## e deixava o dele vago.
##
## - Quem: campeão com duas defesas ou mais, em sequência de vitórias, até 35 anos, que já é grande
##   para a categoria (corte na de cima de até 6% do peso de fora de luta) e um campeão em cima
##   disponível. A liga chama quando os dois estão livres; nunca o lutador do jogador.
## - A luta é na categoria de cima (`Bout.division`), cinco rounds, valendo o cinturão de cima.
## - Ganhou: campeão duplo (`vida.duplo` = {div, wk}). Em até 20 semanas ele escolhe: sobe de vez
##   (corte pesado ou idade) e deixa o de baixo vago, ou volta e o de cima fica vago.
## - Perdeu: volta para a categoria dele, com o cinturão dele.

const MIN_DEF := 2
const MAX_CUT := 0.06
const DOUBLE_WEEKS := 20


static func booked(w: GameWorld) -> Bout:
	for b: Bout in w.bouts.values():
		if b.status == "marcada" and b.title and w.fighter(b.a) != null and w.fighter(b.b) != null and w.fighter(b.a).division != w.fighter(b.b).division:
			return b
	return null


## O campeão que veio de outra categoria para esta luta (null numa luta comum).
static func visitor(w: GameWorld, b: Bout) -> Fighter:
	for fid: int in [b.a, b.b]:
		var f := w.fighter(fid)
		if f != null and f.division != b.division:
			return f
	return null


static func week(w: GameWorld) -> void:
	_doubles(w)
	if w.is_president() or not Promotions.ready(w) or booked(w) != null:
		return
	for d: Dictionary in Promotions.divisions(w):
		var div := String(d["id"])
		var c := w.fighter(int(w.champions.get(div, -1)))
		if c == null or c.division != div or absi(hash([w.week, c.id, "superluta"])) % 100 >= 60:
			continue
		var up := WeightPlan.neighbor(c, 1)
		if up == "" or not Promotions.has_division(w, up) or Titles.interim_of(w, up) != null or Titles.interim_of(w, div) != null:
			continue
		var u := w.fighter(int(w.champions.get(up, -1)))
		if u == null or u.division != up or not _ready(w, c) or not _ready(w, u) or (c.team_id >= 0 and c.team_id == u.team_id):
			continue
		if c.title_defenses < MIN_DEF or c.streak < 3 or w.age_of(c) > 35 or WeightPlan.cut_for(c, up) > MAX_CUT:
			continue
		for ev: FightEvent in Calendar.open_events(w, 2, w.week + 6, w.week + 12):
			if ev.kind == "dwcs" or Card.has_belt(w, ev) or not Matchmaker.can_fight_on(w, c, ev.week) or not Matchmaker.can_fight_on(w, u, ev.week):
				continue
			Matchmaker.make_bout(w, ev, u, c, true, true)
			w.add_news("cinturao", "Superluta: %s, %s dos %s, sobe de categoria para desafiar %s pelo cinturão dos %s na %s, sem largar o %s." % [
				c.display_name(), "campeã" if c.is_female() else "campeão", Matchmaker.division_name(div, true), u.display_name(),
				Matchmaker.division_name(up, true), ev.name, "dela" if c.is_female() else "dele"], [c.id, u.id], true)
			return


static func _ready(w: GameWorld, f: Fighter) -> bool:
	return not w.is_user_fighter(f) and f.bout_id < 0 and f.injury.is_empty() and Matchmaker.ready_to_book(w, f, 4) and w.week - f.last_fight_week >= 8


## Depois da luta (Rankings.apply_result): quem venceu a de cima vira campeão duplo.
static func on_result(w: GameWorld, b: Bout, win: int) -> void:
	if not b.title or win < 0:
		return
	var f := w.fighter(win)
	if f == null or f.division == b.division:
		return
	f.vida["duplo"] = {"div": b.division, "wk": w.week}
	w.add_news("cinturao", "%s é %s: %s e %s." % [f.display_name(), "campeã dupla" if f.is_female() else "campeão duplo",
		Matchmaker.division_name(f.division, true), Matchmaker.division_name(b.division, true)], [f.id], true)


## O campeão duplo escolhe um cinturão depois de um tempo (o do jogador decide na caixa de entrada,
## pela troca de categoria de sempre).
static func _doubles(w: GameWorld) -> void:
	for f: Fighter in w.fighters.values():
		if not f.vida.has("duplo"):
			continue
		var up := String((f.vida["duplo"] as Dictionary).get("div", ""))
		if f.retired or int(w.champions.get(up, -1)) != f.id or up == f.division:
			f.vida.erase("duplo")
			continue
		if int(w.champions.get(f.division, -1)) != f.id:
			# Perdeu o de baixo: fica no de cima de vez.
			f.vida.erase("duplo")
			WeightPlan.change(w, f, up, "ficou com o cinturão que ganhou na categoria de cima")
			continue
		if w.week - int((f.vida["duplo"] as Dictionary).get("wk", w.week)) < DOUBLE_WEEKS or f.bout_id >= 0:
			continue
		f.vida.erase("duplo")
		var heavy := WeightPlan.cut_for(f, f.division) >= 0.09 or w.age_of(f) >= 33
		if heavy:
			WeightPlan.change(w, f, up, "o corte pesa e ele fica com o cinturão de cima" if not f.is_female() else "o corte pesa e ela fica com o cinturão de cima")
		else:
			Org.record_vacate(w, up, f, "voltou para a categoria de baixo")
			w.champions[up] = -1
			w.add_news("cinturao", "%s volta para os %s e deixa vago o cinturão dos %s." % [f.display_name(), Matchmaker.division_name(f.division, true), Matchmaker.division_name(up, true)], [f.id], true)
			Titles.promote(w, up)


## A conversa apenas consulta o calendário. Revalida tudo na confirmação.
static func proposal(w: GameWorld, f: Fighter) -> Dictionary:
	if not WeightPlan.can_talk(w, f) or int(w.champions.get(f.division, -1)) != f.id:
		return {"reason":"Só quem tem o cinturão pode pedir essa disputa."}
	if f.title_defenses < MIN_DEF:
		return {"reason":"Quero defender meu cinturão mais %s antes de subir." % Fmt.plural(MIN_DEF - f.title_defenses, "vez", "vezes")}
	var up := WeightPlan.neighbor(f, 1)
	if up == "" or not Promotions.has_division(w, up):
		return {"reason":"Não há categoria acima na organização."}
	var other := w.fighter(int(w.champions.get(up, -1)))
	if other == null or other.division != up or Titles.interim_of(w, up) != null or Titles.interim_of(w, f.division) != null:
		return {"reason":"Vamos esperar a definição dos dois cinturões."}
	if f.team_id >= 0 and f.team_id == other.team_id:
		return {"reason":"Não vou desafiar alguém da minha equipe."}
	if booked(w) != null or f.vida.has("duplo"):
		return {"reason":"Já existe uma disputa ou um segundo cinturão em aberto."}
	if WeightPlan.cut_for(f, up) > MAX_CUT:
		return {"reason":"Ainda preciso ajustar o peso para essa luta."}
	for athlete: Fighter in [f, other]:
		if not athlete.injury.is_empty() or athlete.bout_id >= 0 or w.week - athlete.last_fight_week < 8 or Reality.busy(athlete):
			return {"reason":"%s precisa estar livre e ter oito semanas de descanso." % athlete.short_name()}
	for ev: FightEvent in Calendar.open_events(w, 2, w.week + 6, w.week + 12):
		if ev.closed or ev.kind == "dwcs" or Card.has_belt(w, ev):
			continue
		if Matchmaker.can_fight_on(w, f, ev.week) and Matchmaker.can_fight_on(w, other, ev.week):
			return {"reason":"", "event":ev, "opponent":other}
	return {"reason":"Não há card livre para nós dois nas próximas 6 a 12 semanas."}


static func accept(w: GameWorld, f: Fighter, event_id: int, opponent_id: int) -> String:
	var plan := proposal(w, f)
	if plan.reason != "":
		return plan.reason
	var ev: FightEvent = plan.event
	var other: Fighter = plan.opponent
	if ev.id != event_id or other.id != opponent_id:
		return "O calendário ou o campeão mudou. Consulte a disputa novamente."
	var text := "%s enfrenta %s pelo cinturão dos %s em %s." % [f.display_name(), other.display_name(), Matchmaker.division_name(other.division, true), ev.name]
	if w.is_president():
		Org.book(w, ev, other, f, true, true, 1.0)
	else:
		Matchmaker.make_bout(w, ev, other, f, true, true)
		w.add_news("cinturao", text, [f.id, other.id], true)
	return text
