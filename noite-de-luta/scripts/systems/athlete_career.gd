extends RefCounted
const Money := preload("res://scripts/systems/athlete_money.gd")
const People := preload("res://scripts/systems/athlete_people.gd")
const Story := preload("res://scripts/systems/athlete_story.gd")
const Manager := preload("res://scripts/systems/athlete_manager.gd")
const Rt := preload("res://scripts/systems/athlete_camp.gd")
const Promo := preload("res://scripts/systems/athlete_promo.gd")
const Feed := preload("res://scripts/systems/athlete_feed.gd")
const Crew := preload("res://scripts/systems/athlete_crew.gd")
const Am := preload("res://scripts/systems/amateur_circuit.gd")
const Arms := preload("res://scripts/systems/athlete_arsenal.gd")
const Brands := preload("res://scripts/systems/athlete_brands.gd")
const Contender := preload("res://scripts/systems/athlete_contender.gd")
const Path := preload("res://scripts/systems/athlete_path.gd")
const Turns := preload("res://scripts/systems/athlete_turns.gd")
## Semanas entre um retrato dos atributos e o outro.
const TRAIL := 8
## A ficha e as lutas continuam sendo as do mundo. A equipe pessoal reserva a
## parte da bolsa usada em camps, sem aluguel, contratações ou mensalidades.
const RESERVE := 0.15
const ACTIVITIES := {
	"livre": ["Folga", "Recupere até 3 pontos de condição."],
	"midia": ["Imprensa", "Ganhe 1 de popularidade e gaste 4 de condição."],
	"aula": ["Seminário", "Receba pelo tempo no tatame e gaste 6 de condição."],
	"fisio": ["Fisioterapia", "Invista 180 do fundo para recuperar até 9 de condição."],
	"familia": ["Família", "A folga é de quem você ama. A cabeça descansa junto."],
}


static func selected(w: GameWorld) -> Fighter:
	return w.fighter(int(w.athlete.get("id", -1)))


static func eligible(f: Fighter) -> bool:
	return f != null and not f.retired and not Reality.busy(f) and not Rival.signed(f)


static func begin(w: GameWorld, f: Fighter) -> bool:
	if not eligible(f) or w.fighter(f.id) != f or w.user_team() != null:
		return false
	var home := w.team(f.team_id)
	var t := Team.new()
	t.id = w.new_id()
	t.name = f.display_name()
	t.short = WorldGenerator.short_of(t.name)
	t.nation = f.nation
	t.city = home.city if home != null else f.city
	t.reputation = home.reputation if home != null else clampf(f.level() * 0.65, 15, 85)
	t.is_user = true
	t.add_money(w.week, "Apoio inicial", 1000.0 + 30.0 * f.level())
	w.role = "atleta"
	w.athlete = {"id": f.id, "home": f.team_id, "level": f.level(), "attrs": f.attrs.duplicate(),
		"wins": int(f.record.w), "rank": w.rank_of(f), "earned": Fortuna.career_total(f),
		"activity": "livre", "diary": [], "start": w.week}
	w.teams[t.id] = t
	w.user_team_id = t.id
	f.team_id = t.id
	f.team_since = w.week
	f.contract = {"cut": RESERVE}
	f.known = 1.0
	# Quem ainda não estreou começa no circuito amador; real com nome próprio segue a vida que tem.
	if not f.is_pro() and not People.real(w, f):
		Am.begin(w, f)
	Money.begin(w, f)
	People.ensure(w, f)
	Arms.state(w, f)
	_trail(w, f)
	Story.hello(w, f)
	Tutorial.start(w, false)
	Camp.ensure(w, f)
	# As outras ligas montam o elenco antes da primeira proposta: no primeiro "avançar" elas levavam o adversário
	# que o atleta tinha acabado de aceitar.
	Leagues.ensure(w)
	Career.open_houses(w)
	if f.bout_id < 0 and not Leagues.signed(f):
		Matchmaker.first_offer(w, f)
		Matchmaker.user_offers(w)
	return true


## Com a semana nova já na mesa (Decisions.week): o empresário liga e a vida manda mensagem.
static func new_week(w: GameWorld) -> void:
	var f := selected(w)
	if f == null or f.retired:
		return
	People.ensure(w, f)
	Rt.sync(w, f)
	Turns.week(w, f)
	Manager.week(w, f)
	Story.week(w, f)


static func offers(w: GameWorld, f: Fighter) -> Array:
	if f.bout_id >= 0 or f.retired:
		return []
	return w.offers.filter(func(o: Dictionary) -> bool:
		return int(o.fighter) == f.id and int(o.expires) >= w.week)


static func pending(w: GameWorld) -> int:
	var f := selected(w)
	return Decisions.of_fighter(w, f.id).size() + offers(w, f).size() + Story.waiting(w) + int(Crew.waits(w, f) != "") + int(Am.today(w)) if f != null else 0


static func book(w: GameWorld, offer: Dictionary) -> String:
	var f := selected(w)
	if not offers(w, f).has(offer):
		return "A proposta não está mais disponível."
	var reason := Matchmaker.accept_offer(w, offer)
	if reason.is_empty():
		Camp.ensure(w, f)
		Rt.reset_plan(w, f)
	return reason


static func seminar(f: Fighter) -> float:
	return snappedf(150 + f.popularity * 9.0, 10.0)


static func unavailable(w: GameWorld, f: Fighter, key: String) -> String:
	if key == "fisio" and w.user_team().balance < 180.0:
		return "Saldo insuficiente para a fisioterapia."
	if key == "aula" and not Camp.contact_ok(f):
		return "O departamento médico suspendeu o contato."
	if key in ["aula", "midia"] and f.condition < 30.0:
		return "Recupere a condição física primeiro."
	return ""


## Depois do treino comum, aplica uma única atividade. Uma escolha sem verba ou
## sem liberação médica vira folga, com a justificativa no diário da semana.
static func finish_week(w: GameWorld) -> void:
	var f := selected(w)
	if f == null or f.retired:
		return
	Am.week(w, f)
	Contender.week(w, f)
	_arms(w, f)
	_trail(w, f)
	var passed := Path.week(w, f)
	if not passed.is_empty():
		Story.say(w, f, People.one(w, "tecnico"), String(passed[0]), false, passed[1])
	Rt.close_week(w, f)
	Promo.tidy(w)
	Feed.week(w, f)
	Crew.week(w, f)
	var key := String(w.athlete.get("activity", "livre"))
	var why := unavailable(w, f, key)
	if not why.is_empty() or not ACTIVITIES.has(key):
		key = "livre"
	# Com a conta atrasada, a folga vira aula para a academia. Não entra dinheiro: abate a dívida.
	var owes := key == "livre" and Money.teaching(w) and unavailable(w, f, "aula").is_empty()
	if owes:
		why = "Aula para pagar a academia."
	var delta := 3.0
	var money := 0.0
	match key:
		"aula":
			delta = -6.0
			money = seminar(f)
		"midia":
			delta = -4.0
			f.popularity = minf(100.0, f.popularity + 1)
		"fisio":
			delta = 9.0
			money = -180.0
		"familia":
			delta = 2.0
			Morale.bump(w, f, 2.0, "Folga com a família")
			for p: Dictionary in People.kin(w):
				People.feel(w, p, 4.5, "Folga em casa")
	if owes:
		delta = -3.0
		Money.debt(w).left = maxf(10.0, float(Money.debt(w).left) - seminar(f))
	var before := f.condition
	var cap := 100.0 if f.injury.is_empty() else maxf(before, 80.0)
	f.condition = clampf(before + delta, 0.0, cap)
	var label := String(ACTIVITIES[key][0])
	if money != 0.0:
		w.user_team().add_money(w.week, label, money)
	var diary: Array = w.athlete.diary
	diary.append({"week": w.week, "activity": key, "reason": why, "change": roundi(f.condition - before),
		"cash": money, "focus": String(f.training.get("focus", "equilibrado")), "level": f.level()})
	if diary.size() > 52:
		diary.pop_front()
	preload("res://scripts/systems/athlete_program.gd").weekly(w,f,key)
	Brands.week(w, f, key)
	Money.week(w, f)
	People.week(w, f)


## O golpe em treino anda com o quadro da semana, e o técnico avisa quando fica pronto ou decide uma luta.
static func _arms(w: GameWorld, f: Fighter) -> void:
	var ready := Arms.week(w, f, Rt.plan(w, f), Rt.state(w, f).play)
	var told := Arms.news(w, f, ready)
	if not told.is_empty():
		var k := String(told[1])
		Story.say(w, f, People.one(w, "tecnico"), String(told[0]), false, {"G": I18n.t(Arms.label(k, f)), "g": Arms.name_in(k, f)})


## Retrato dos atributos de tempos em tempos: é o que a folha do técnico desenha em Trajetória.
static func _trail(w: GameWorld, f: Fighter) -> void:
	var t: Array = w.athlete.get("trail", [])
	if t.is_empty():
		t.append([int(w.athlete.get("start", w.week)), _round(w.athlete.get("attrs", f.attrs))])
	if w.week - int((t.back() as Array)[0]) >= TRAIL:
		t.append([w.week, _round(f.attrs)])
	w.athlete["trail"] = t


static func _round(attrs: Dictionary) -> Dictionary:
	var out := {}
	for k: String in attrs:
		out[k] = roundi(float(attrs[k]))
	return out
