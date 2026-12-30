extends RefCounted
## A promessa é da organização. Guarda a dupla original para que um
## substituto de última hora não ganhe a prioridade sem passar pela seleção.
## Quem só consulta a tela não cria dados no save nem consome sorteios.
##
## 4.23: a revanche prometida à mesa ao campeão que caiu (`TableDeal`) é a mesma promessa. O plano leva
## `back` com quem tem direito a ela, e a fila, o prazo e a cobrança dos sócios são os de sempre.

const WEEKS := 20
const KEY := "eliminators"


static func entries(w: GameWorld) -> Dictionary:
	return w.support.get(KEY, {}) if w.is_president() else {}


static func bout(w: GameWorld, div: String) -> Bout:
	var plan: Dictionary = entries(w).get(div, {})
	if plan.is_empty():
		return null
	var b := w.bout(int(plan.bid))
	if b == null or b.status == "cancelada" or b.division != div or ((b.title or b.interim) and not plan.has("back")):
		return null
	return b if b.has(int(plan.a)) and b.has(int(plan.b)) else null


static func _winner(w: GameWorld, b: Bout) -> Fighter:
	if b == null or b.status != "feita" or b.result.get("overturned", false):
		return null
	var back := int((entries(w).get(b.division, {}) as Dictionary).get("back", -1))
	var fid := back if back >= 0 else int(b.result.get("winner_id", -1))
	if fid < 0 or not b.has(fid):
		return null
	if back < 0:
		if b.result.get("method", "") in ["EMP", "SR"]:
			return null
		for missed in b.weigh.get("missed", []):
			if int(missed) == fid:
				return null
	var f := w.fighter(fid)
	if f == null or f.retired or f.division != b.division or f.promo.has("rv") or Leagues.signed(f) or not Org.eligible(w,f):
		return null
	return f


static func priority(w: GameWorld, div: String) -> int:
	var b := bout(w, div)
	if b == null:
		return -1
	var f := _winner(w, b)
	if f == null or w.rank_of(f) < 1 or w.rank_of(f) > 15:
		return -1
	if w.week > b.week + WEEKS:
		var plan: Dictionary = entries(w)[div]
		var shot := w.bout(int(plan.get("shot", -1)))
		if shot == null or not shot.has(f.id) or shot.status != "marcada" or not (shot.title or shot.interim):
			return -1
	return f.id


static func active(w: GameWorld, div: String) -> bool:
	var b := bout(w, div)
	return b != null and (b.status == "marcada" or priority(w, div) >= 0)


static func record(w: GameWorld, b: Bout) -> void:
	if w.support.is_empty():
		Season.ensure(w)
	var plans := entries(w)
	plans[b.division] = {"bid": b.id, "a": b.a, "b": b.b}
	w.support[KEY] = plans
	w.add_news("cinturao", "Eliminatória dos %s em %s. Quem vencer dentro do peso terá prioridade por %d semanas." % [Matchmaker.division_name(b.division, true), GameWorld.fight_date_text(b.week), WEEKS], [b.a, b.b], true)


## A disputa anunciada durante a luta (`TableDeal`): quem venceu já tem a prioridade.
static func promise(w: GameWorld, b: Bout) -> void:
	if w.support.is_empty():
		Season.ensure(w)
	var plans := entries(w)
	plans[b.division] = {"bid": b.id, "a": b.a, "b": b.b}
	w.support[KEY] = plans


## O campeão que caiu volta direto à disputa. Quem estava na vez perde o lugar.
static func rematch(w: GameWorld, b: Bout, f: Fighter) -> void:
	if w.support.is_empty():
		Season.ensure(w)
	var plans := entries(w)
	plans[b.division] = {"bid": b.id, "a": b.a, "b": b.b, "back": f.id, "notified": true}
	w.support[KEY] = plans
	w.add_news("cinturao", "A liga prometeu a revanche a %s até %s." % [f.display_name(), GameWorld.week_text(b.week + WEEKS)], [b.a, b.b], true)


static func is_rematch(w: GameWorld, div: String) -> bool:
	return (entries(w).get(div, {}) as Dictionary).has("back")


static func release(w: GameWorld, div: String) -> void:
	if priority(w, div) < 0:
		return
	var f := w.fighter(priority(w, div))
	Season.nudge(w, -1.0, "Prioridade retirada de %s" % f.short_name())
	Morale.bump(w, f, -8.0, "Perdeu a vez prometida")
	w.add_news("cinturao", "%s perdeu a preferência pelo cinturão por decisão da presidência." % f.display_name(), [f.id], true)
	entries(w).erase(div)


## A mesma verificação roda ao fechar a noite e antes de completar os cards.
## Só o combate efetivamente disputado cumpre o compromisso. Depois de
## cancelamento da defesa a organização ainda pode encontrar outra data.
static func update(w: GameWorld) -> void:
	var plans := entries(w)
	for div: String in plans.keys():
		var plan: Dictionary = plans[div]
		var b := bout(w, div)
		if b == null:
			plans.erase(div)
			continue
		if b.status == "marcada":
			continue
		var f := _winner(w, b)
		if f == null:
			w.add_news("cinturao", "A eliminatória dos %s terminou sem definir desafiante." % Matchmaker.division_name(div, true), [b.a, b.b], true)
			plans.erase(div)
			continue
		var booked := w.bout(int(plan.get("shot", -1)))
		if booked != null and booked.has(f.id) and (booked.title or booked.interim) and booked.division == div:
			if booked.status == "marcada":
				continue
			if booked.status == "feita":
				Season.nudge(w, 1.0, "Disputa prometida a %s" % f.short_name())
				plans.erase(div)
				continue
		if w.rank_of(f) < 1 or w.rank_of(f) > 15:
			plans.erase(div)
			continue
		var remaining := b.week + WEEKS - w.week
		if remaining < 0:
			Season.nudge(w, -1.0, "Prazo de %s vencido" % f.short_name())
			Morale.bump(w, f, -12.0, "A liga não cumpriu a promessa")
			w.add_news("cinturao", "O prazo passou sem proposta fechada para %s. A divisão volta a ficar aberta." % f.display_name(), [f.id], true)
			plans.erase(div)
		elif not plan.has("notified"):
			plan["notified"] = true
			w.add_news("cinturao", "%s venceu a eliminatória dos %s e tem prioridade até %s." % [f.display_name(), Matchmaker.division_name(div, true), GameWorld.week_text(b.week + WEEKS)], [f.id], true)
		elif remaining <= 3 and not plan.has("warned"):
			plan["warned"] = true
			w.add_news("cinturao", "A prioridade de %s termina em %s." % [f.display_name(), GameWorld.week_text(b.week + WEEKS)], [f.id], true)
	if plans.is_empty() and w.is_president():
		w.support.erase(KEY)


static func track(w: GameWorld, b: Bout) -> void:
	var fid := priority(w, b.division)
	if fid >= 0 and b.has(fid):
		var plan: Dictionary = entries(w)[b.division]
		plan["shot"] = b.id


## Uma unificação obrigatória prevalece sobre a fila de desafiantes.
static func blocking(w: GameWorld, fa: Fighter, fb: Fighter) -> String:
	var id := priority(w, fa.division)
	if id < 0 or id == fa.id or id == fb.id:
		return ""
	if Titles.interim_of(w, fa.division) != null:
		return ""
	var limit := 15 if int(w.champions.get(fa.division, -1)) >= 0 else 10
	if w.rank_of(w.fighter(id)) > limit:
		return ""
	var why := "%s tem a revanche prometida." if is_rematch(w, fa.division) else "%s venceu a eliminatória."
	return (why % w.fighter(id).short_name()) + " Consulte Divisões antes de oferecer o cinturão a outra pessoa."
