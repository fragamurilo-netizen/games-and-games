extends RefCounted
## Contas e compromissos do boxe. O circuito mantém as fichas e a fila
## de cada peso. Trocar o canto não altera nenhuma delas.
const CAP := 4
const BOOK_LIMIT := 36
const BASE_FEE := 8
const WAIT := 4
const RETURN_DELAY := 12
const PROGRAMS := {"work":"Técnica","rest":"Recuperação","spar":"Sparring","tour":"Circuito"}
var cards := {}
var ledger := []


static func _contract(week: int) -> Dictionary:
	return {"since":week, "return_at":-1, "program":"work", "drill":"manoplas",
		"fatigue":0, "bouts":0, "income":0, "last":"", "idle":0}


func begin(id: int, week: int) -> void:
	cards.clear()
	ledger.clear()
	cards[id] = _contract(week)


func holds(id: int) -> bool:
	return cards.has(id) and cards[id].return_at == -1


func team() -> Array[int]:
	var out: Array[int] = []
	for id: int in cards:
		if holds(id):
			out.append(id)
	return out


func member(l, d: int) -> int:
	for id in team():
		if l.div_of(id) == d:
			return id
	return 0


## O prazo vence mesmo se o empresário tiver trocado de canto.
func obliged(l, id: int) -> bool:
	var d: int = l.div_of(id)
	return l.mandatory(d) and id in [l.crowns[d], l.reigns[d].challenger]


func priority(l) -> int:
	for id in team():
		if obliged(l,id):
			return id
	return 0


func switch_to(l, id: int) -> bool:
	if not holds(id) or id == l.player or not l.pending.is_empty():
		return false
	if priority(l) not in [0,id]:
		return false
	l.player = id
	return true


func weekly() -> int:
	return maxi(0,team().size() - 1) * BASE_FEE


func _entry(l, id: int, amount: int, description: String) -> void:
	ledger.push_front({"week":l.w.week, "name":l.w.fighter(id).short_name(), "amount":amount,
		"label":description, "balance":l.balance})
	if ledger.size() > BOOK_LIMIT:
		ledger.pop_back()


## Luvas de contratação. O empresário paga por ranking, bilheteria e forma.
static func price(l, id: int) -> int:
	var f: Fighter = l.w.fighter(id)
	var steps := 13 - int(l.rank_of(id))
	return 400 + roundi(f.popularity * 41) + steps * steps * 240 + 180 * maxi(0,f.streak)


func block(l, id: int) -> String:
	if not l.pending.is_empty():
		return I18n.t("Conclua a luta marcada antes de mexer no elenco.")
	if not l.w.fighters.has(id) or holds(id) or not holds(l.player):
		return I18n.t("Atleta indisponível.")
	if team().size() >= CAP:
		return I18n.t("As quatro vagas estão ocupadas.")
	var d: int = l.div_of(id)
	if member(l,d) != 0:
		return I18n.t("A academia já representa este peso.")
	if l.crowns[d] == id or l.reigns[d].challenger == id:
		return I18n.t("A disputa pelo cinturão impede a transferência.")
	if cards.has(id) and cards[id].return_at > l.w.week:
		return I18n.t("Pode voltar em %d semanas.") % (cards[id].return_at - l.w.week)
	if price(l,id) > l.balance:
		return I18n.t("O caixa não cobre as luvas.")
	return ""


func sign(l, id: int) -> bool:
	if not block(l,id).is_empty():
		return false
	var cost := price(l,id)
	if not cards.has(id):
		cards[id] = _contract(l.w.week)
	else:
		# A ficha de ex-atleta conserva carga, ganhos e afastamentos.
		cards[id].return_at = -1
		cards[id].since = l.w.week
		cards[id].program = "work"
	l.balance -= cost
	_entry(l,id,-cost,I18n.t("Contratação"))
	return true


func release(l, id: int) -> bool:
	if not l.pending.is_empty() or not holds(id) or id == l.player or obliged(l,id):
		return false
	cards[id].return_at = l.w.week + RETURN_DELAY
	_entry(l,id,0,I18n.t("Saída"))
	return true


func assign(l, id: int, program: String, drill: String) -> bool:
	if not holds(id) or not l.pending.is_empty() or not PROGRAMS.has(program) or not l.CAMP.has(drill):
		return false
	cards[id].program = program
	cards[id].drill = drill
	return true


func book_result(l, row: Dictionary, income: int, debt: int, delegated := false) -> void:
	var card: Dictionary = cards[row.a]
	card.fatigue = clampi(debt,0,7)
	card.bouts += 1
	card.income += income
	card.idle = 0
	var verdict := I18n.t("Empate")
	if row.result.winner >= 0:
		verdict = I18n.t("Vitória") if row.result.winner == 0 else I18n.t("Derrota")
	card.last = "%s   ·   %s   ·   %s   R%d" % [verdict,row.blue.last,row.result.method,row.result.round]
	_entry(l,row.a,income,I18n.t("Comissão") if delegated else I18n.t("Líquido"))


## O segundo só dirige o atleta por procuração quando há tempo para
## cumprir descanso e camp. Uma defesa exige dez semanas, as demais seis.
func delegate(l, division: int, start: int) -> Array:
	var id := member(l,division)
	if id == 0 or id == l.player or cards[id].program != "tour":
		return []
	var me: Fighter = l.w.fighter(id)
	for other: int in l.rivals(id):
		if id == l.reigns[division].challenger and other != l.crowns[division]:
			continue
		var f: Fighter = l.w.fighter(other)
		var weeks := 10 if l.crowns[division] in [id,other] else 6
		if maxi(start,maxi(f.rest_until,me.rest_until)) + weeks <= l.w.week:
			return [id,other]
	return []


func commission(l, row: Dictionary) -> void:
	var income := roundi(int(row.gross) * (0.15 if row.result.winner == 0 else 0.10))
	row.commission = income
	l.balance += income
	var risk := 5 if row.result.winner == 1 and row.result.method in ["KO","TKO"] else 1
	var damage: Array = row.result.get("damage",[0.0,0.0])
	book_result(l,row,income,risk + roundi(float(damage[0]) * 4.0),true)


static func injury_chance(debt: int, weeks: int) -> int:
	return clampi(4 + debt * 3 + weeks,5,40)


## Semanas ocupadas por repouso médico não rendem treino. As instruções
## são permanentes, porém o tempo só corre uma vez por data liquidada.
func develop(l, start: int) -> void:
	var w: GameWorld = l.w
	for id in cards.keys():
		var f := w.fighter(id)
		if f == null:
			cards.erase(id)
			continue
		if not holds(id) or f.last_fight_week == w.week:
			continue
		var card: Dictionary = cards[id]
		var elapsed := w.week - start
		var weeks := maxi(0,w.week - maxi(start,f.rest_until))
		card.idle += elapsed
		# Uma agenda parada perde público, sem tirar o título fora do ringue.
		while card.idle >= 16:
			card.idle -= 16
			f.popularity = maxf(3,f.popularity - 2)
		var debt := int(card.fatigue)
		if card.program in ["rest","tour"] or weeks == 0:
			card.fatigue = maxi(0,debt - elapsed / (2 if card.program == "rest" else 4))
			card.last = I18n.t("Recuperação   ·   carga %d → %d") % [debt,card.fatigue]
			if card.program == "tour":
				card.last = I18n.t("Sem luta compatível   ·   carga %d") % card.fatigue
			continue
		var hard: bool = card.program == "spar"
		var volume := mini(weeks,12) * (0.093 if hard else 0.054)
		var hurt := hard and w.rng.randi_range(1,100) <= injury_chance(debt,weeks)
		if hurt:
			volume *= 0.5
			f.rest_until = w.week + 4
		var delta := 0.0
		for key: String in l.CAMP[card.drill]:
			var before := f.a(key)
			var progress := volume * (1.0 if before < f.potential else 0.2)
			if w.age_of(f) > f.peak_age:
				progress *= 0.64
			f.attrs[key] = snappedf(minf(99,before + progress),0.01)
			delta += f.a(key) - before
		card.fatigue = mini(7,debt + (3 if hurt else 1)) if hard else maxi(0,debt - elapsed / 6)
		card.last = I18n.t("%s   ·   +%.2f no total") % [I18n.t(l.GYMS[card.drill]),delta]
		if hurt:
			card.last = I18n.t("Lesão no sparring   ·   4 semanas")


func wait_cost() -> int:
	return 180 + weekly() * WAIT


func advance(l) -> bool:
	if not holds(l.player) or not l.pending.is_empty() or l.balance < wait_cost() or priority(l):
		return false
	var start: int = l.w.week
	var expense := wait_cost()
	l.balance -= expense
	l.w.week += WAIT
	l.cycle += 1
	l._ai_night()
	l._develop()
	develop(l,start)
	_entry(l,l.player,-expense,I18n.t("Quatro semanas"))
	return true


func snapshot() -> Dictionary:
	return {"v":1,"cards":cards,"ledger":ledger}


func load_data(data: Dictionary) -> void:
	if data.has("gym"):
		cards = data.gym.cards
		ledger = data.gym.ledger
		return
	# CPB1 antes da academia tinha só a carga da última luta.
	begin(data.player,data.week)
	var card: Dictionary = cards[data.player]
	if not data.journal.is_empty():
		card.fatigue = int(data.journal[0].get("fatigue",0))
	for row: Dictionary in data.journal:
		if row.a == data.player:
			card.bouts += 1
			card.income += int(row.get("net",0))


static func valid(data: Dictionary, ids: Dictionary, skills: Dictionary) -> bool:
	for row: Dictionary in data.journal + data.archive + [data.pending]:
		var dues: Variant = row.get("gym_cost",0)
		if not dues is int or dues < 0 or dues > row.get("cost",0):
			return false
		if row.has("commission"):
			if not row.commission is int or row.commission <= 0 or not row.has("result"):
				return false
			if row.commission != roundi(row.gross * (0.15 if row.result.winner == 0 else 0.10)):
				return false
	if not data.has("gym"):
		return true
	var g: Variant = data.gym
	if not g is Dictionary or g.get("v") != 1 or not g.get("cards") is Dictionary or not g.get("ledger") is Array:
		return false
	if g.ledger.size() > BOOK_LIMIT or g.cards.size() > ids.size() or not g.cards.has(data.player):
		return false
	var seen := []
	for id in g.cards:
		var item: Variant = g.cards[id]
		if not id is int or not ids.has(id) or not item is Dictionary:
			return false
		for k in ["since","return_at","fatigue","bouts","income","idle"]:
			if not item.get(k) is int or item[k] < (-1 if k == "return_at" else 0):
				return false
		if item.fatigue > 7 or item.idle >= 16 or item.since > data.week:
			return false
		if item.return_at != -1 and (item.return_at < item.since + RETURN_DELAY or item.return_at > data.week + RETURN_DELAY):
			return false
		if not item.get("last") is String or not PROGRAMS.has(item.get("program")) or not skills.has(item.get("drill")):
			return false
		if item.return_at == -1:
			if ids[id] in seen or seen.size() >= CAP:
				return false
			seen.append(ids[id])
		elif id == data.player:
			return false
	for item in g.ledger:
		if not item is Dictionary or not item.get("name") is String or not item.get("label") is String:
			return false
		for k in ["week","amount","balance"]:
			if not item.get(k) is int:
				return false
		if item.week < 0 or item.week > data.week or item.balance < 0:
			return false
	if not data.pending.is_empty():
		var price_due: int = (data.pending.week - data.week) * (seen.size() - 1) * BASE_FEE
		if data.pending.get("gym_cost",0) != price_due:
			return false
	return data.balance >= 0
