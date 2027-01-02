extends RefCounted
## As contas do atleta, para a luta mandar no dinheiro também no modo Atleta:
##   mensalidade da equipe de treino toda semana, maior para quem tem nome;
##   dívida com a academia que bancou o começo, em parcelas a cada treze semanas;
##   parte dos ingressos que a torcida dele compra em cada luta.
## Paga o fundo de treino e, se faltar, o bolso. Sem nenhum dos dois, a academia cobra em aula e,
## no fim, fecha a porta. Tudo em `w.athlete`; carreira de antes desta regra não tem dívida.
const House := preload("res://scripts/systems/house_money.gd")
const Promo := preload("res://scripts/systems/athlete_promo.gd")

const PARTS := 8
const STRIKES := 3
const TICKET_SHARE := 0.25
## Quem fica sem lutar perde o desconto da equipe: depois de IDLE semanas, a mensalidade sobe uma vez o valor a
## cada treze, até IDLE_MAX vezes. Lesão não conta, e uma luta zera a contagem.
const IDLE := 26
const IDLE_MAX := 6.0


static func begin(w: GameWorld, f: Fighter) -> void:
	if w.athlete.has("am"):
		# Amador ainda não deve a ninguém: paga a mensalidade e trabalha por fora.
		w.athlete["dues"] = true
		w.athlete["dues_from"] = w.week
		return
	# Duas bolsas médias para o nível dele: pesa igual para quem começa e para quem já é grande.
	var per := 3000.0 + pow(maxf(0.0, float(f.level()) - 40.0), 2.2) * 9.0
	var left := snappedf(per * 2.0, 100.0)
	w.athlete["debt"] = {"left": left, "n": PARTS, "due": w.week + House.GAP, "late": 0}
	w.athlete["dues"] = true
	w.athlete["dues_from"] = w.week
	w.add_news("equipe", "%s deve %s à academia que bancou o começo da carreira. São %d parcelas, uma a cada três meses." % [f.display_name(), Fmt.money(left), PARTS], [f.id], true)


static func debt(w: GameWorld) -> Dictionary:
	return w.athlete.get("debt", {})


static func part(w: GameWorld) -> float:
	var d := debt(w)
	return snappedf(float(d.left) / maxf(1.0, float(d.n)), 10.0) if not d.is_empty() else 0.0


## Mensalidade da equipe de treino por semana.
static func dues(w: GameWorld, f: Fighter) -> float:
	if w.week < int(w.athlete.get("isento", -1)):
		return 0.0
	return snappedf((45.0 + f.popularity * f.popularity * 0.2) * idle_rate(w, f), 5.0) if bool(w.athlete.get("dues", false)) else 0.0


## Quantas vezes a mensalidade normal ele paga por estar parado.
static func idle_rate(w: GameWorld, f: Fighter) -> float:
	if int((w.athlete.get("am", {"pro": 0}) as Dictionary).get("pro", -1)) < 0:
		return 1.0
	var idle := w.week - maxi(f.last_fight_week, int(w.athlete.get("dues_from", w.week)))
	if idle < IDLE or not f.injury.is_empty():
		return 1.0
	return minf(IDLE_MAX, 2.0 + floorf(float(idle - IDLE) / float(House.GAP)))


## Aula obrigatória: a academia cobra o atraso no tatame.
static func teaching(w: GameWorld) -> bool:
	return int(debt(w).get("late", 0)) == STRIKES - 1


static func _pay(w: GameWorld, f: Fighter, label: String, value: float) -> bool:
	var t := w.user_team()
	var miss := value - t.balance
	if miss > 0.0:
		if Fortuna.cash(f) < miss:
			return false
		Fortuna.spend(f, miss)
		t.add_money(w.week, "Do bolso para o fundo", miss)
	t.add_money(w.week, label, -value)
	return true


static func week(w: GameWorld, f: Fighter) -> void:
	var fee := dues(w, f)
	if fee > 0.0 and f.injury.is_empty() and w.week - maxi(f.last_fight_week, int(w.athlete.get("dues_from", w.week))) == IDLE:
		w.add_news("equipe", "Meio ano sem luta: a equipe de %s dobrou a mensalidade, e ela sobe a cada três meses até a próxima luta." % f.display_name(), [f.id], true)
	var short := fee > 0.0 and not _pay(w, f, "Mensalidade da equipe de treino", fee)
	var d := debt(w)
	if d.is_empty() and short:
		# Já quitou a dívida antiga, mas ficou sem dinheiro para a equipe: abre uma nova.
		w.athlete["debt"] = {"left": fee, "n": PARTS, "due": w.week + House.GAP, "late": 0}
		w.add_news("equipe", "%s não cobriu a mensalidade. A equipe anotou, e a conta volta em parcelas." % f.display_name(), [f.id], true)
		return
	if d.is_empty():
		return
	if short:
		# Mensalidade que não coube vira dívida.
		d.left = float(d.left) + fee
	if w.week < int(d.due):
		return
	var value := part(w)
	if _pay(w, f, "Parcela da dívida com a academia", value):
		d.left = maxf(0.0, float(d.left) - value)
		d.n = int(d.n) - 1
		d.late = 0
		d.due = w.week + House.GAP
		if int(d.n) <= 0 or float(d.left) < 1.0:
			w.athlete.erase("debt")
			w.add_news("equipe", "%s quitou a dívida com a academia." % f.display_name(), [f.id], true)
		return
	d.late = int(d.late) + 1
	d.due = w.week + House.GRACE
	if int(d.late) == 1:
		w.add_news("equipe", "%s não pagou a parcela de %s. A academia deu mais %s." % [f.display_name(), Fmt.money(value), Fmt.plural(House.GRACE, "semana", "semanas")], [f.id], true)
	elif int(d.late) < STRIKES:
		w.add_news("equipe", "%s vai dar aula na academia até acertar a conta: o tempo de descanso virou trabalho." % f.display_name(), [f.id], true)
	else:
		_out(w, f)


## A academia fecha a porta: perdoa metade, e o atleta recomeça num lugar menor.
static func _out(w: GameWorld, f: Fighter) -> void:
	var d := debt(w)
	var t := w.user_team()
	d.left = snappedf(float(d.left) * 0.5, 10.0)
	d.n = PARTS
	d.late = 0
	d.due = w.week + House.GAP
	t.reputation = maxf(minf(t.reputation, 12.0), t.reputation - 12.0)
	w.athlete["home"] = -1
	w.life["bailout"] = float(w.life.get("bailout", 0.0)) + 1.0
	Morale.bump(w, f, -8.0, "Saiu da academia por dívida")
	w.add_news("equipe", "%s perdeu a vaga na academia por dívida e agora treina num lugar menor. Metade do valor foi perdoada." % f.display_name(), [f.id], true)


static func tickets(w: GameWorld, b: Bout, f: Fighter) -> float:
	# Quem ajudou a vender a luta vende mais ingresso na própria torcida.
	var push := 1.0 + clampf(float(b.promo.get("v", 0.0)) * 0.04, 0.0, 0.6)
	return snappedf(House.gate(w, b, f) * TICKET_SHARE * push, 10.0) if bool(w.athlete.get("dues", false)) else 0.0


static func on_bout(w: GameWorld, b: Bout, f: Fighter) -> void:
	if f.id == int(w.athlete.get("id", -1)):
		preload("res://scripts/systems/athlete_manager.gd").on_bout(w, b, f)
		preload("res://scripts/systems/athlete_brands.gd").on_bout(w, b, f)
		var thanks := Promo.bonus(b, f)
		if thanks > 0.0:
			w.user_team().add_money(w.week, "Bônus de divulgação", thanks)
	var value := tickets(w, b, f)
	if value > 0.0:
		w.user_team().add_money(w.week, "Ingressos vendidos à torcida", value)
