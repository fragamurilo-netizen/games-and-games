extends "res://scripts/ui/boxing/life/life_screen.gd"
## A carreira de boxeador. "Agora" mostra só o que pede resposta nesta semana: a história, a proposta, o camp, a balança,
## o ringue ou o contracheque. O resto (ranking, ficha e vida fora do ringue) fica nas outras abas.

const Boxer := preload("res://scripts/systems/boxing_life/boxer.gd")
const Office := preload("res://scripts/systems/boxing_life/office.gd")
const EFFORT := [[0.2, "Leve"], [0.5, "Normal"], [0.85, "Forte"]]
const REACH := ["", "Só o bairro", "A cidade", "O país", "O continente", "O mundo inteiro"]
const LEGACY := [[120, "Lenda do boxe"], [85, "Ídolo da torcida"], [55, "Nome respeitado"], [28, "Profissional de verdade"], [-999, "Nome do bairro"]]
const ENDING := {"escolha": "Saiu quando quis, com as próprias pernas.", "exame": "A comissão negou a licença. O corpo já tinha avisado.", "treinador": "Quem ensinou a bater foi quem pediu para parar."}

var g: Boxer
var _pick := 0
## Quem bateu na porta nesta visita: os empresários e os treinadores não trocam de rosto a cada toque.
var _agents: Array = []
var _coaches: Array = []
var _houses: Array = []
var _prizes := {}


func _league() -> Life:
	return Boxer.new()


func _file() -> String:
	return Boxer.FILE


func setup(p: Dictionary) -> void:
	super.setup(p)
	g = l


func _tabs() -> Array:
	return [["agora", "Fim" if g.phase == "fim" else "Agora"], ["mundo", "Ranking"], ["ficha", "Ficha"], ["vida", "Vida"]]


func _heading() -> Array:
	return [g.me().name() if g.me() != null else I18n.t("Boxe"), "%s, %s" % [_when(), BoxKit.cash(g.balance)]]


func _tab(c: VBoxContainer) -> void:
	match tab:
		"agora": _now(c)
		"mundo": _world_tab(c)
		"ficha": _sheet_tab(c)
		"vida": _life_tab(c)


func _own_page(c: VBoxContainer, name_: String, _data: Dictionary) -> void:
	match name_:
		"treinadores": _coach_page(c)
		"empresario": _agent_page(c)
		"promotoras": _houses_page(c)
		"diario": _diary_page(c)


# ---------------------------------------------------------------- a semana

func _now(c: VBoxContainer) -> void:
	if g.flags.get("depois", false):
		if bool(g.last.get("amateur", false)):
			_cup_after(c)
		else:
			_after_page(c, func(): _home())
		return
	var s := g.stop()
	if s.kind == "torneio":
		g.cup_bout()
		_save()
		s = g.stop()
	match String(s.kind):
		"evento": _scene(c, g.scene(), _voice())
		"ringue":
			if int(l.pending.deal.get("ama", 0)) == 1:
				_ring_page(c, "%s, %s" % [I18n.t(Kit.CUPS[g.cup.key]), Kit.cup_stage(int(g.cup.rounds), int(g.cup.stage)).to_lower()], [[HubKit.ACT, _cup_path()]])
			else:
				_ring_page(c)
		"depois_torneio": _cup_end(c)
		"ano": _year_page(c)
		"empresario": _agent_page(c)
		"luta": _scale_page(c, g.bout_of(g.player), func():
			g.stage(g.bout_of(g.player))
			_save()
			_home())
		"camp":
			var deal := g.bout_of(g.player)
			_camp(c, g.player, deal, true)
			_foot([[I18n.t("Até a balança"), "GhostButton", _go.bind(true)], [I18n.t("Treinar a semana"), "PrimaryButton", _go.bind(false)]])
		"propostas": _offers_page(c)
		"fim": _end_page(c)
		_: _free_page(c)


func _go(rush: bool, most := 12) -> void:
	var camp: bool = g.stop().kind == "camp"
	var first := g.my_card().duplicate(true)
	var from := int(first.camp.get("done", 0)) if camp else 0
	_pass_weeks((99 if rush else 1) if camp else most, func() -> Array: return g.advance(true, 1).news,
		func(n: int) -> bool:
			var kind := String(g.stop().kind)
			return g.can_advance() and (n == 0 or kind != "propostas") and (not camp or kind == "camp"),
		func(n: int) -> Dictionary:
			var words := I18n.t("Semana %d do camp") % (from + 1) if camp and n == 1 else (Fmt.plural(n, "semana", "semanas") + " " + (I18n.t("de camp") if camp else I18n.t("de treino")))
			return _trained(words, first, g.my_card()))


func _voice() -> Dictionary:
	var e := g.event()
	var raw := String(e.get("title", "")) + " " + String(e.get("text", ""))
	var at := raw.find("{")
	var key := raw.substr(at + 1, raw.find("}", at) - at - 1).to_lower() if at >= 0 else ""
	match key:
		"treinador": return _coach_voice()
		"empresario": return _someone(g.people.empresario, "Empresário") if not g.people.empresario.is_empty() else _coach_voice()
		"chefe", "promotora": return Kit.boss(g._boss())
		"familia": return _kin()
		"amigo": return _someone(g.people.amigo, "Amizade")
		"par": return _someone(g.people.par, "Casa") if not g.people.par.is_empty() else Kit.boxer(l, g.player)
		"novo": return _someone(g.people.get("novo", {}), "") if g.people.has("novo") else Kit.boxer(l, g.player)
		"rival":
			if g.pug(int(g.people.rival)) != null:
				return Kit.boxer(l, int(g.people.rival), _fm("O rival", "A rival"))
		"ultimo":
			var old := g.past(g.player, 1)
			if not old.is_empty() and g.pug(int(old[0].foe)) != null:
				return Kit.boxer(l, int(old[0].foe), I18n.t("Última luta"))
		"proximo":
			var b := g.bout_of(g.player)
			if not b.is_empty():
				return Kit.boxer(l, int(b.b), I18n.t("Próxima luta"))
	return Kit.boxer(l, g.player)


func _coach_voice() -> Dictionary:
	var t := g.teacher(g.player)
	return Kit.coach(t) if not t.is_empty() else Kit.boxer(l, g.player)


func _someone(who: Dictionary, role: String) -> Dictionary:
	var seed_ := int(who.get("seed", 1))
	return {"name": "%s %s" % [who.get("first", ""), who.get("last", "")], "role": I18n.t(role) if role != "" else "",
		"sheet": Kit.sheet(seed_, g.home, bool(who.get("fem", false)), 27 + seed_ % 24)}


## A família não tem ficha no mundo: o rosto sai da semente do boxeador e do parentesco.
func _kin() -> Dictionary:
	var p := g.me()
	var key := String(g.people.familia)
	var age := int(p.age(g.w.week)) + int({"mae": 26, "pai": 28, "avo": 50, "irmao": 4, "irma": 3}[key])
	return {"name": I18n.t(Kit.KIN[key]), "role": p.last, "sheet": {"face": absi(hash([p.seed, key])), "eth": g.figure(g.player).eth, "age": mini(age, 84), "fem": key in ["mae", "avo", "irma"], "role": ""}}


func _reply(ix: int, _data: Dictionary) -> Dictionary:
	return g.answer(ix)


## Sem nada marcado: a forma dele, o treino de todo dia e o que o telefone ainda não trouxe.
func _free_page(c: VBoxContainer) -> void:
	var p := g.me()
	var k := g.my_card()
	var ama: bool = g.phase == "amador"
	var head := I18n.t("Boxe amador") if ama else (Kit.rank_words(l, g.player) if p.fights() > 0 else I18n.t("Antes da estreia"))
	var parts: Array = [[HubKit.LOOK, Kit.solo(l, g.player, head, BoxKit.weight(p.div), 0.40)]]
	if not news.is_empty():
		parts.append([HubKit.ACT, _told()])
	var facts: Array = []
	if ama:
		facts.append([I18n.t("Próximo torneio"), I18n.t(Kit.CUPS[g.cup.key])])
		facts.append([I18n.t("Quando"), Kit.in_weeks(int(g.cup.week) - g.w.week)])
		facts.append([I18n.t("Onde"), Kit.city(int(g.cup.city))])
	elif p.ready > g.w.week:
		facts.append([I18n.t("Sem luvas"), Fmt.plural(p.ready - g.w.week, "semana", "semanas"), UIColors.ORANGE])
	else:
		facts.append([I18n.t("Próxima luta"), I18n.t("O telefone ainda não tocou")])
	facts.append_array(_shape(k))
	parts.append([HubKit.ACT, DuelSheet.facts(facts)])
	parts.append([HubKit.ACT, _routine()])
	HubKit.arrange(c, parts)
	_foot([[I18n.t("Uma semana"), "GhostButton", _go.bind(false, 1)], [I18n.t("Seguir treinando"), "PrimaryButton", _go.bind(false)]])


func _shape(k: Dictionary) -> Array:
	return [[I18n.t("Físico"), "%d%%" % roundi(k.cond), _tone(float(k.cond), 70.0, 45.0)], [I18n.t("Moral"), str(roundi(k.moral)), _tone(float(k.moral), 45.0, 28.0)],
		[I18n.t("Cansaço"), str(roundi(k.load)), _tone(100.0 - float(k.load), 50.0, 30.0)], [I18n.t("Peso"), Kit.kg(float(k.kg))]]


static func _tone(v: float, fine: float, bad: float) -> Color:
	return UIColors.TEXT if v >= fine else (UIColors.ORANGE if v >= bad else UIColors.RED)


## O treino de quem não tem luta marcada.
func _routine() -> Control:
	var k := g.my_card()
	var rows := OptionList.new()
	rows.add(OptionRow.pick(I18n.t("Trabalhar"), Kit.FOCUS.keys().map(func(it: String) -> Array: return [it, I18n.t(Kit.FOCUS[it])]), String(k.get("drill", "jab")), func(it: String):
		k.drill = it
		_save()))
	var at := 0
	for i in EFFORT.size():
		if absf(float(k.get("effort", 0.5)) - float(EFFORT[i][0])) < absf(float(k.get("effort", 0.5)) - float(EFFORT[at][0])):
			at = i
	rows.add(OptionRow.pick(I18n.t("Treino sem luta"), range(EFFORT.size()).map(func(i: int) -> Array: return [i, I18n.t(EFFORT[i][1])]), at, func(i: int):
		k.effort = EFFORT[i][0]
		_save()))
	return rows


# ---------------------------------------------------------------- propostas

func _offers_page(c: VBoxContainer) -> void:
	_pick = clampi(_pick, 0, g.offers.size() - 1)
	var o: Dictionary = g.offers[_pick]
	var poster := Kit.duel(l, o, func(side: int): open_page("pessoa", {"id": int(o.b) if side == 1 else g.player}), 0.38)
	var sheet := UIKit.vbox(0)
	for i in g.offers.size():
		var r := _offer_row(g.offers[i], func():
			if _pick == i:
				open_page("proposta", {"deal": g.offers[i]})
				return
			_pick = i
			refresh())
		r.chosen = i == _pick
		sheet.add_child(r)
	var risk := Kit.risk(Deal.risk(l, g.me(), o, g.eye()))
	var facts: Array = _pocket(o) + [[I18n.t("Leitura da luta"), risk[0], risk[1]], [I18n.t("Onde"), _where(o)]]
	var parts: Array = [[HubKit.LOOK, poster]]
	if not news.is_empty():
		parts.append([HubKit.ACT, _told()])
	parts.append_array([[HubKit.ACT, PaperSheet.of(sheet, 12)], [HubKit.ACT, DuelSheet.facts(facts)],
		[HubKit.ACT, HubKit.index([ProgrammeLine.make(I18n.t("Esperar uma semana"), I18n.t("Valem até %s") % GameWorld.week_short(int(o.until)), _go.bind(false, 1))])]])
	HubKit.arrange(c, parts)
	_foot([[I18n.t("Recusar todas"), "GhostButton", func():
		g.refuse_all()
		_pick = 0
		_save()
		_home()], [I18n.t("Negociar"), "PrimaryButton", func(): open_page("proposta", {"deal": o})]])


func _dealer(_deal: Dictionary) -> Dictionary:
	return _someone(g.people.empresario, "Empresário") if not g.people.empresario.is_empty() else _coach_voice()


func _nego() -> float:
	return g.skill_nego()


func _eye() -> float:
	return g.eye()


func _pocket(o: Dictionary) -> Array:
	var cut := float(g.people.empresario.get("cut", 0.0)) * (0.5 if int(o.purse) < 1800 else 1.0)
	var s := Purse.slip(o, false, {"manager": cut, "trainer": Purse.TRAINER, "camp": 0, "tickets": 0, "fine": 0.0})
	return [[I18n.t("No bolso"), BoxKit.cash(int(s.net)), UIColors.GREEN]]


func _sign(o: Dictionary) -> void:
	var ok := g.accept(o)
	_pick = 0
	if not ok:
		UIManager.toast(I18n.t("A proposta caiu."))
	_home()


func _walk_away(o: Dictionary) -> void:
	g.offers.erase(o)
	_pick = 0
	if g.offers.is_empty():
		g.refuse_all()


# ---------------------------------------------------------------- amador

func _cup_final() -> bool:
	return not g.cup.is_empty() and int(g.cup.stage) == int(g.cup.rounds) - 1


## Quem já ficou pelo caminho neste torneio.
func _cup_path() -> Control:
	var rows: Array = []
	for i in (g.cup.path as Array).size():
		var x: Dictionary = g.cup.path[i]
		rows.append([String(x.name), Kit.cup_stage(int(g.cup.rounds), i), _short_method(x)])
	return PaperSheet.of(PaperTable.make(I18n.t("No torneio"), ["", ""], rows).versus()) if not rows.is_empty() else null


func _short_method(x: Dictionary) -> String:
	var how := "%s %d" % [x.method, int(x.round)] if String(x.method) in ["KO", "TKO"] else I18n.t("pontos")
	return (I18n.t("Venceu") if bool(x.won) else I18n.t("Perdeu")) + ", " + how


func _cup_after(c: VBoxContainer) -> void:
	var x: Dictionary = g.last
	var cup: Dictionary = x.cup
	var deal: Dictionary = x.deal
	var at := int(cup.stage) - 1
	var poster := Kit.duel(l, deal, Callable(), 0.44) if g.pug(int(deal.b)) != null else Kit.solo(l, g.player, "", "", 0.44)
	poster.set_night(BoxKit.look(), _result_words(x), I18n.t(Kit.CUPS[cup.key]), Kit.cup_stage(int(cup.rounds), at), Kit.method(String(x.method), int(x.round)))
	var parts: Array = [[HubKit.LOOK, poster]]
	var words := ""
	if bool(x.won):
		words = I18n.t("Ganhou o torneio.") if at == int(cup.rounds) - 1 else I18n.t("Agora é a %s.") % Kit.cup_stage(int(cup.rounds), at + 1).to_lower()
	else:
		words = I18n.t("O torneio acabou aqui.")
	parts.append([HubKit.ACT, PosterLabel.make(words, 40, UIColors.TEXT, 104.0)])
	var cards: Array = x.cards
	if not cards.is_empty() and not x.method in ["KO", "TKO"]:
		parts.append([HubKit.ACT, DuelSheet.facts([[I18n.t("Juízes"), ", ".join(cards.map(func(pair: Array) -> String: return "%d a %d" % [int(pair[0]), int(pair[1])]))]])])
	var grew := Kit.growth(x.growth, 4)
	if not grew.is_empty():
		parts.append([HubKit.ACT, Kit.moved(I18n.t("O que ficou do treino e da luta"), grew)])
	parts.append([HubKit.ACT, _cup_path()])
	HubKit.arrange(c, parts)
	_foot([[I18n.t("Continuar"), "PrimaryButton", func():
		_after_done()
		_save()
		_home()]])


## Fim de torneio: a medalha e a escolha que todo amador faz.
func _cup_end(c: VBoxContainer) -> void:
	var medal := int(g.cup.get("medal", 0))
	var p := g.me()
	var head := I18n.t(Kit.MEDALS[medal]) if medal > 0 else I18n.t("Sem medalha")
	var poster := Kit.solo(l, g.player, head, BoxKit.weight(p.div), 0.44)
	var won: Array = g.flags.get("medalhas", [])
	var rows: Array = []
	for m: Array in won:
		rows.append([I18n.t(Kit.CUPS[m[0]]), I18n.t(Kit.MEDALS[int(m[1])]), GameWorld.week_short(int(m[2]))])
	var parts: Array = [[HubKit.LOOK, poster], [HubKit.ACT, DuelSheet.facts([[I18n.t("Torneio"), I18n.t(Kit.CUPS[g.cup.key])], [I18n.t("Cartel amador"), "%d-%d" % [p.ama[0], p.ama[1]]], [I18n.t("Idade"), Kit.years(l, p)]])]]
	parts.append([HubKit.ACT, _cup_path()])
	if not rows.is_empty():
		parts.append([HubKit.ACT, PaperSheet.of(PaperTable.make(I18n.t("Medalhas"), ["", ""], rows).versus())])
	HubKit.arrange(c, parts)
	_foot([[I18n.t("Seguir no amador"), "GhostButton", func():
		g.stay_amateur()
		_save()
		_home()], [I18n.t("Virar profissional"), "PrimaryButton", func():
		_houses = g.pro_offers()
		open_page("promotoras")]])


## Quem quer o nome dele no cartaz. Sem contrato, ele luta onde quiser, por bolsa menor.
func _houses_page(c: VBoxContainer) -> void:
	var v := UIKit.vbox(0)
	for k: Dictionary in _houses:
		var h: Array = Atlas.HOUSES[int(k.house)]
		v.add_child(AnswerRow.make(String(h[Atlas.H_NAME]), I18n.t("%s por ano, %s de contrato. %s.") % [Fmt.plural(int(k.per_year), "luta", "lutas"), Fmt.plural(int(k.years), "ano", "anos"), String(h[Atlas.H_BOSS])], func():
			_turn(k), [], I18n.t("Luvas de %s") % BoxKit.cash(int(k.bonus)) if int(k.bonus) > 0 else I18n.t("Sem luvas de contrato"), UIColors.GREEN if int(k.bonus) > 0 else Color(0, 0, 0, 0)))
	v.add_child(AnswerRow.make(I18n.t("Sem promotora"), I18n.t("Livre para lutar em qualquer noite. Ninguém guarda data para você."), _turn.bind({})))
	var who := Kit.boss(int(_houses[0].house)) if not _houses.is_empty() else _coach_voice()
	HubKit.arrange(c, [[HubKit.LOOK, Kit.person(who, 0.36, false)], [HubKit.ACT, PosterLabel.make(I18n.t("Quem assina com você"), 46, UIColors.TEXT, 104.0)], [HubKit.ACT, v]])


func _turn(k: Dictionary) -> void:
	g.turn_pro(k)
	_save()
	_home()


# ---------------------------------------------------------------- gente que trabalha com ele

func _agent_words(a: Dictionary) -> Array:
	return [[I18n.t("Parte dele"), "%d%%" % roundi(float(a.cut) * 100.0)], [I18n.t("Contrato"), Fmt.plural(int(a.years), "ano", "anos")],
		[I18n.t("Telefones"), I18n.t(REACH[clampi(int(a.reach), 1, 5)])], [I18n.t("Na mesa"), I18n.t("Arranca o que quer" if float(a.nego) > 0.7 else ("Negocia bem" if float(a.nego) > 0.38 else "Aceita o primeiro número"))],
		[I18n.t("Paga para assinar"), BoxKit.cash(int(a.get("bonus", 0))) if int(a.get("bonus", 0)) > 0 else "", UIColors.GREEN]]


## Escolher (ou trocar) quem cuida dos negócios.
func _agent_page(c: VBoxContainer) -> void:
	var now: Dictionary = g.people.empresario
	var inner := not stack.is_empty()
	if not now.is_empty():
		var who := _someone(now, "Empresário")
		who.low = I18n.t(Kit.AGENT[now.kind][0])
		HubKit.arrange(c, [[HubKit.LOOK, Kit.person(who, 0.38, false)], [HubKit.ACT, Kit.plain(I18n.t(Kit.AGENT[now.kind][1]), "Body")],
			[HubKit.ACT, DuelSheet.facts(_agent_words(now) + [[I18n.t("Até"), GameWorld.week_short(int(now.until))], [I18n.t("Entre vocês"), "%d" % roundi(g.rel.empresario)]])]])
		_foot([[I18n.t("Dispensar"), "GhostButton", func():
			UIManager.confirm(I18n.t("Dispensar %s?") % now.first, I18n.t("Sair antes do fim custa multa."), I18n.t("Dispensar"), func():
				var fee := g.fire_agent()
				_agents.clear()
				_save()
				if fee > 0:
					UIManager.toast(I18n.t("Multa de %s paga.") % BoxKit.cash(fee))
				refresh())], [I18n.t("Voltar"), "PrimaryButton", close_page]])
		return
	if _agents.is_empty():
		_agents = g.agent_offers()
		_pick = 0
	_pick = clampi(_pick, 0, _agents.size() - 1)
	var a: Dictionary = _agents[_pick]
	var sheet := UIKit.vbox(0)
	for i in _agents.size():
		var one: Dictionary = _agents[i]
		var r := Kit.person_row(_someone(one, ""), func():
			_pick = i
			refresh())
		r.under = I18n.t(Kit.AGENT[one.kind][0])
		r.side = "%d%%" % roundi(float(one.cut) * 100.0)
		r.low = I18n.t("da bolsa")
		r.chosen = i == _pick
		sheet.add_child(r)
	var face := _someone(a, "Empresário")
	face.low = I18n.t(Kit.AGENT[a.kind][0])
	HubKit.arrange(c, [[HubKit.LOOK, Kit.person(face, 0.34, not inner)], [HubKit.ACT, PaperSheet.of(sheet, 12)], [HubKit.ACT, Kit.plain(I18n.t(Kit.AGENT[a.kind][1]), "Body")], [HubKit.ACT, DuelSheet.facts(_agent_words(a))]])
	_foot([[I18n.t("Ficar sem empresário"), "GhostButton", func():
		g.flags["sem_empresario"] = g.w.week
		_agents.clear()
		_save()
		_home()], [I18n.t("Assinar"), "PrimaryButton", func():
		g.hire_agent(a)
		g.flags.erase("sem_empresario")
		_agents.clear()
		_pick = 0
		_save()
		_home()]])


func _coach_facts(t: Dictionary) -> Array:
	return [[I18n.t("Nome no boxe"), I18n.t(Kit.COACH_LEVEL[int(t.level)])], [I18n.t("Ensina melhor"), I18n.t(Kit.FOCUS[t.focus])], [I18n.t("Por mês"), BoxKit.cash(roundi(int(t.month) * (0.45 + Purse.local_rate(g.home) * 0.55)))],
		[I18n.t("De cada bolsa"), "%d%%" % roundi(float(t.fee) * 100.0)]]


func _coach_page(c: VBoxContainer) -> void:
	if _coaches.is_empty():
		_coaches = g.coach_market()
		_save()
	var all: Array = [g.teacher(g.player)] + _coaches
	_pick = clampi(_pick, 0, all.size() - 1)
	var t: Dictionary = all[_pick]
	var sheet := UIKit.vbox(0)
	for i in all.size():
		var one: Dictionary = all[i]
		if one.is_empty():
			continue
		var r := Kit.person_row(Kit.coach(one), func():
			_pick = i
			refresh())
		r.under = I18n.t(Kit.COACH_LEVEL[int(one.level)])
		r.low = I18n.t(Kit.FOCUS[one.focus])
		r.mine = i == 0
		r.chosen = i == _pick
		sheet.add_child(r)
	HubKit.arrange(c, [[HubKit.LOOK, Kit.person(Kit.coach(t), 0.34, false)], [HubKit.ACT, PaperSheet.of(sheet, 12)], [HubKit.ACT, Kit.plain(I18n.t(Kit.WAYS[int(t.way)]) + ".", "Body")], [HubKit.ACT, DuelSheet.facts(_coach_facts(t))]])
	_foot([[I18n.t("Voltar"), "GhostButton", close_page], [I18n.t("Treinar com ele"), "PrimaryButton", func():
		g.hire_coach(int(t.id))
		_coaches.clear()
		_pick = 0
		_save()
		close_page(), _pick == 0 or not g.bout_of(g.player).is_empty()]])


# ---------------------------------------------------------------- ano

func _year_page(c: VBoxContainer) -> void:
	var y: Dictionary = g.flags.get("resumo", {})
	if _prizes.is_empty():
		_prizes = g.awards()
	var p := g.me()
	var poster := Kit.solo(l, g.player, I18n.t("O ano que passou"), p.record(), 0.42)
	var facts: Array = [[I18n.t("No ano"), "%d-%d-%d" % [int(y.w), int(y.l), int(y.d)]], [I18n.t("Nocautes"), str(int(y.ko))], [I18n.t("Bolsas"), BoxKit.cash(int(y.money))],
		[I18n.t("Em caixa"), BoxKit.cash(g.balance), UIColors.RED if g.balance < 0 else UIColors.TEXT], [I18n.t("No mundo"), Kit.rank_words(l, g.player)]]
	var lines: Array = []
	for it: Array in [["boxeador", "Boxeador do ano", "Boxeadora do ano"], ["promessa", "Promessa do ano", "Promessa do ano"]]:
		var id := int(_prizes.get(it[0], 0))
		if id != 0:
			lines.append(ProgrammeLine.make(I18n.t(it[2] if l.fem(l.div_of(id)) else it[1]), l.name_of(id), func(): open_page("pessoa", {"id": id}), UIColors.GREEN if id == g.player else Color(0, 0, 0, 0)))
	var mates: Array = []
	for id: int in g.peers:
		var q := g.pug(id)
		if q != null:
			mates.append([q.name(), q.record(), Kit.place(l, id) if Kit.place(l, id) != "" else "-"])
	var parts: Array = [[HubKit.LOOK, poster], [HubKit.ACT, DuelSheet.facts(facts)], [HubKit.ACT, HubKit.index(lines)]]
	if not mates.is_empty():
		parts.append([HubKit.ACT, PaperSheet.of(PaperTable.make(I18n.t("A sua geração"), [I18n.t("Cartel"), I18n.t("Lugar")], mates).versus())])
	HubKit.arrange(c, parts)
	_foot([[I18n.t("Continuar"), "PrimaryButton", func():
		g.open_year()
		_prizes = {}
		_save()
		_home()]])


# ---------------------------------------------------------------- ficha

func _sheet_tab(c: VBoxContainer) -> void:
	var p := g.me()
	if p == null:
		return
	var k := g.my_card()
	var poster := Kit.solo(l, g.player, Kit.rank_words(l, g.player) if g.phase != "amador" else I18n.t("Boxe amador"), BoxKit.weight(p.div), 0.44)
	var skills: Array = []
	for i in Pug.KEYS.size():
		skills.append([p.at(i), BoxKit.skill(Pug.KEYS[i])])
	skills.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) > float(y[0]))
	var table := PaperTable.make(I18n.t("No ringue"), [""], skills.map(func(x: Array) -> Array: return [x[1], str(roundi(x[0]))])).versus()
	var health: Array = []
	for it: Array in Clinic.chart(k):
		health.append([I18n.t(Kit.CHART[it[0]]), I18n.t(Kit.GRADE[int(it[1])]), [UIColors.GREEN, UIColors.TEXT, UIColors.ORANGE, UIColors.RED][int(it[1])]])
	var doc := UIKit.vbox(0)
	doc.add_child(UIKit.section_header(I18n.t("Laudo da comissão")))
	doc.add_child(DuelSheet.facts(health))
	var parts: Array = [[HubKit.LOOK, poster], [HubKit.LOOK, _belt_row(l.belts_of(g.player))], [HubKit.ACT, DuelSheet.facts(_person_facts(g.player))], [HubKit.ACT, PaperSheet.of(table)]]
	if not (k.marks as Array).is_empty():
		var marks := UIKit.vbox(0)
		marks.add_child(UIKit.section_header(I18n.t("O que o boxe já sabe de você")))
		for key: String in k.marks:
			marks.add_child(ProgrammeLine.say(I18n.t(Kit.MARKS[key][0]), "", Callable(), I18n.t(Kit.MARKS[key][1])))
		parts.append([HubKit.ACT, marks])
	parts.append([HubKit.ACT, doc])
	parts.append([HubKit.ACT, _past_table(g.player, 10)])
	var lines: Array = [ProgrammeLine.make(I18n.t("Aparência"), I18n.t("Editar"), _tailor)]
	if g.phase == "pro":
		lines.append(ProgrammeLine.make(I18n.t("Mudar de categoria"), BoxKit.weight(p.div), _change_weight))
		lines.append(ProgrammeLine.make(I18n.t("Pendurar as luvas"), Kit.years(l, p), _retire))
	parts.append([HubKit.ACT, HubKit.index(lines)])
	HubKit.arrange(c, parts)


func _tailor() -> void:
	if not l.pending.is_empty():
		UIManager.toast(I18n.t("Depois da luta."))
		return
	var f := l.figure(g.player)
	var copy := Fighter.from_dict(f.to_dict().duplicate(true))
	UIManager.push("look", {"id": f.id, "desk": l.w, "sample": copy, "view": "3d", "tab": "corpo", "weight_limit": float(Life.DIVISIONS[g.me().div][2]), "measured": true, "accept": func(made: Fighter):
		g.hero = made.to_dict().duplicate(true)
		g.hero.id = g.player
		l.w.fighters.erase(g.player)
		_save()
		refresh()})


func _change_weight() -> void:
	if not g.bout_of(g.player).is_empty() or not l.pending.is_empty():
		UIManager.toast(I18n.t("Com luta marcada não dá."))
		return
	var ladder := l.ladder_of(g.me().div)
	var at := ladder.find(g.me().div)
	var v := UIKit.vbox(0)
	v.custom_minimum_size.x = 560
	v.add_child(UIKit.label(I18n.t("Mudar de categoria"), "Title"))
	for step: int in [-1, 1]:
		if at + step < 0 or at + step >= ladder.size():
			continue
		var d := ladder[at + step]
		var top := float(Life.DIVISIONS[d][2])
		v.add_child(AnswerRow.make(BoxKit.weight(d), I18n.t("Cinturão e ranking ficam para trás.") if step < 0 else I18n.t("Rivais maiores. Cinturão e ranking ficam para trás."), func():
			UIManager.close_modal()
			g.change_division(step)
			_save()
			_home(), [], BoxKit.kg(top) if top > 0.0 else I18n.t("Sem limite")))
	UIManager.show_modal(v, true)


func _retire() -> void:
	UIManager.confirm(I18n.t("Pendurar as luvas?"), I18n.t("A carreira no ringue termina aqui."), I18n.t("Parar de lutar"), func():
		g.retire_me("escolha")
		_save()
		_home(), true)


# ---------------------------------------------------------------- vida

func _monthly() -> Array:
	var rate := 0.45 + Purse.local_rate(g.home) * 0.55
	var rows: Array = [[I18n.t(Kit.LIVING[int(g.life.level)]), -roundi(Boxer.LIVING[int(g.life.level)] * rate) * 4]]
	if String(g.life.job) != "":
		rows.append([I18n.t(Kit.JOBS[g.life.job]), roundi(int(Boxer.JOBS[g.life.job]) * rate) * 4])
	if int(g.life.kids) > 0:
		rows.append([Fmt.plural(int(g.life.kids), "filho", "filhos"), -int(g.life.kids) * roundi(45 * rate) * 4])
	var t := g.teacher(g.player)
	if g.phase == "pro" and not t.is_empty():
		rows.append([I18n.t("Treinador"), -roundi(int(t.month) * rate)])
	if g.phase == "amador" and g.me().ama[2] >= 2:
		rows.append([I18n.t("Bolsa de atleta"), roundi(420 * rate * (g.me().ama[2] - 1))])
	if g.sponsors() > 0:
		rows.append([I18n.t("Patrocínio"), g.sponsors()])
	if g.life.things.has("academia"):
		rows.append([I18n.t("Academia própria"), 3600])
	if g.life.things.has("predio"):
		rows.append([I18n.t("Aluguéis"), 6800])
	var sum := 0
	for r: Array in rows:
		sum += int(r[1])
		r[1] = BoxKit.cash(int(r[1]))
	rows.append([I18n.t("Por mês"), BoxKit.cash(sum)])
	return rows


func _life_tab(c: VBoxContainer) -> void:
	if g.phase == "fim":
		_diary(c, 60)
		return
	var rate := 0.45 + Purse.local_rate(g.home) * 0.55
	var people := UIKit.vbox(0)
	for it: Array in _circle():
		var r := Kit.person_row(it[0], it[3])
		r.under = it[1]
		r.side = str(roundi(it[2]))
		r.level = clampf(float(it[2]) / 100.0, 0.0, 1.0)
		people.add_child(r)
	var rows := OptionList.new()
	rows.add(OptionRow.pick(I18n.t("Trabalho"), Kit.JOBS.keys().map(func(k: String) -> Array: return [k, I18n.t(Kit.JOBS[k])]), String(g.life.job), func(k: String):
		g.set_job(k)
		_save()
		refresh(), I18n.t("Paga %s por semana e cansa.") % BoxKit.cash(roundi(int(Boxer.JOBS[g.life.job]) * rate)) if String(g.life.job) != "" else ""))
	rows.add(OptionRow.pick(I18n.t("Moradia"), range(Kit.LIVING.size()).map(func(i: int) -> Array: return [i, I18n.t(Kit.LIVING[i])]), int(g.life.level), func(i: int):
		g.life.level = i
		_save()
		refresh(), I18n.t("Custa %s por semana.") % BoxKit.cash(roundi(Boxer.LIVING[int(g.life.level)] * rate))))
	rows.add(OptionRow.go(I18n.t("Comprar"), _shop, "", Fmt.plural((g.life.things as Array).size(), "coisa", "coisas")))
	var lines: Array = [ProgrammeLine.make(I18n.t("Sonhos"), I18n.t("%d de %d") % [g.dreams.size(), Boxer.DREAMS.size()], _dreams),
		ProgrammeLine.make(I18n.t("Livro-caixa"), BoxKit.cash(g.balance), _ledger, UIColors.RED if g.balance < 0 else Color(0, 0, 0, 0)),
		ProgrammeLine.make(I18n.t("Diário"), "", func(): open_page("diario"))]
	HubKit.arrange(c, [[HubKit.LOOK, PaperSheet.of(people, 12)], [HubKit.ACT, _explained(rows)], [HubKit.ACT, HubKit.index(lines)], [HubKit.LOOK, PaperSheet.of(PaperTable.make(I18n.t("As contas"), [""], _monthly()).bill())]])


## Quem está em volta: [pessoa, papel, relação, o que abre].
func _circle() -> Array:
	var out: Array = []
	var t := g.teacher(g.player)
	if not t.is_empty():
		out.append([Kit.coach(t), I18n.t("Treinador"), g.rel.treinador, func():
			_pick = 0
			open_page("treinadores")])
	if g.phase == "pro":
		if not g.people.empresario.is_empty():
			out.append([_someone(g.people.empresario, "Empresário"), I18n.t("Empresário"), g.rel.empresario, func(): open_page("empresario")])
		if not g.people.promotora.is_empty():
			out.append([Kit.boss(int(g.people.promotora.house)), I18n.t("%s, até %s") % [Kit.house(int(g.people.promotora.house)), GameWorld.week_short(int(g.people.promotora.until))], g.rel.promotora, Callable()])
	out.append([_kin(), g.me().last, g.rel.familia, Callable()])
	if not g.people.par.is_empty():
		out.append([_someone(g.people.par, "Casa"), I18n.t("Em casa"), g.rel.par, Callable()])
	out.append([_someone(g.people.amigo, "Amizade"), I18n.t("Amigo de infância"), g.rel.amigo, Callable()])
	return out


func _shop() -> void:
	var v := UIKit.vbox(0)
	v.custom_minimum_size.x = 560
	v.add_child(UIKit.label(I18n.t("Comprar"), "Title"))
	v.add_child(Kit.plain(I18n.t("Em caixa: %s") % BoxKit.cash(g.balance), "Section"))
	for key: String in Boxer.THINGS:
		var cost := int(Boxer.THINGS[key][0])
		var has: bool = g.life.things.has(key)
		var r := AnswerRow.make(I18n.t(Kit.THINGS[key]), "", func():
			UIManager.confirm(I18n.t("Comprar %s?") % I18n.t(Kit.THINGS[key]).to_lower(), BoxKit.cash(cost), I18n.t("Comprar"), func():
				g.buy(key)
				_save()
				UIManager.close_all_modals()
				refresh()), [], I18n.t("É sua" if key != "apartamento" and key != "carro" and key != "relogio" and key != "predio" else "É seu") if has else BoxKit.cash(cost), UIColors.GREEN if has else (UIColors.RED if cost > g.balance else Color(0, 0, 0, 0)))
		r.disabled = has or cost > g.balance
		if r.disabled and not has:
			r.modulate.a = 0.45
		v.add_child(r)
	UIManager.show_modal(v, true)


func _dreams() -> void:
	var v := UIKit.vbox(UITokens.S3)
	v.custom_minimum_size.x = 560
	v.add_child(UIKit.label(I18n.t("Sonhos"), "Title"))
	var done: Array = []
	var ahead: Array = []
	for key: String in Boxer.DREAMS:
		if g.dreams.has(key):
			done.append([I18n.t(Kit.DREAMS[key]), GameWorld.week_short(int(g.dreams[key]))])
		else:
			ahead.append([I18n.t(Kit.DREAMS[key]), ""])
	if not done.is_empty():
		v.add_child(PaperSheet.of(PaperTable.make(I18n.t("Já aconteceu"), [""], done).versus()))
	v.add_child(PaperSheet.of(PaperTable.make(I18n.t("Falta"), [""], ahead).versus()))
	UIManager.show_modal(v, true)


func _ledger() -> void:
	var v := UIKit.vbox(UITokens.S3)
	v.custom_minimum_size.x = 600
	v.add_child(UIKit.label(I18n.t("Livro-caixa"), "Title"))
	v.add_child(DuelSheet.facts([[I18n.t("Em caixa"), BoxKit.cash(l.balance)], [I18n.t("Ganho no ringue"), BoxKit.cash(int(g.my_card().earned))]]))
	var rows: Array = []
	for x: Array in l.ledger.slice(0, 24):
		rows.append([ledger_words(x), BoxKit.cash(int(x[1])), GameWorld.week_short(int(x[0]))])
	if not rows.is_empty():
		v.add_child(PaperSheet.of(PaperTable.make("", ["", ""], rows).versus()))
	UIManager.show_modal(v, true)


static func ledger_words(x: Array) -> String:
	var words := I18n.t(String(Kit.LEDGER.get(x[2], "Vida")))
	var extra := String(x[3])
	if extra == "":
		return words
	return "%s, %s" % [words, I18n.t(Kit.THINGS[extra]).to_lower() if Kit.THINGS.has(extra) else extra]


func _diary(c: VBoxContainer, count: int) -> void:
	var v := UIKit.vbox(0)
	for row: Array in l.diary.slice(0, count):
		var words := Kit.diary_line(row)
		if words != "":
			v.add_child(ProgrammeLine.say(words, GameWorld.week_short(int(row[0])), Callable()))
	c.add_child(v)


func _diary_page(c: VBoxContainer) -> void:
	c.add_child(PosterLabel.make(I18n.t("Diário"), 46, UIColors.TEXT, 104.0))
	_diary(c, 80)
	_foot([[I18n.t("Voltar"), "PrimaryButton", close_page]])


# ---------------------------------------------------------------- fim

func _end_page(c: VBoxContainer) -> void:
	var end: Dictionary = g.flags.fim
	var p := g.me()
	var score := int(end.score)
	var title := ""
	for it: Array in LEGACY:
		if score >= int(it[0]):
			title = I18n.t(it[1])
			break
	var poster := Kit.solo(l, g.player, title, p.record(), 0.46)
	var v := UIKit.vbox(8)
	v.add_child(PosterLabel.make(I18n.t("Salão da Fama") if bool(end.hall) else title, 46, UIColors.TEXT, 104.0))
	v.add_child(Kit.plain(I18n.t(ENDING.get(end.why, ENDING.escolha)), "Body"))
	var facts: Array = [[I18n.t("Cartel"), p.record()], [I18n.t("Nocautes"), str(p.rec[Pug.KW])], [I18n.t("Cinturões mundiais"), str(p.crowned) if p.crowned > 0 else ""], [I18n.t("Melhor lugar"), _best()],
		[I18n.t("Ganho no ringue"), BoxKit.cash(int(g.my_card().earned))], [I18n.t("Em caixa"), BoxKit.cash(g.balance)], [I18n.t("Sonhos"), I18n.t("%d de %d") % [g.dreams.size(), Boxer.DREAMS.size()]]]
	for it: Array in Clinic.chart(g.my_card()):
		if it[0] == "cabeca":
			facts.append([I18n.t("Cabeça"), I18n.t(Kit.GRADE[int(it[1])]), [UIColors.GREEN, UIColors.TEXT, UIColors.ORANGE, UIColors.RED][int(it[1])]])
	var big := UIKit.vbox(0)
	for row: Array in l.diary:
		if int(row[3]) >= 3 and big.get_child_count() < 10:
			big.add_child(ProgrammeLine.say(Kit.diary_line(row), GameWorld.week_short(int(row[0])), Callable()))
	HubKit.arrange(c, [[HubKit.LOOK, poster], [HubKit.ACT, v], [HubKit.ACT, DuelSheet.facts(facts)], [HubKit.ACT, big]])
	_foot([[I18n.t("Nova carreira"), "GhostButton", func(): UIManager.replace("box_start", {"role": "boxeador", "path": path})], [_fm("Virar empresário", "Virar empresária"), "PrimaryButton", _inherit]])


func _best() -> String:
	var n := int(g.my_card().best)
	return _fm("Campeão do mundo", "Campeã do mundo") if n == 0 else (Fmt.ordinal(n) if n < 99 else I18n.t("Fora do ranking"))


## A agenda de telefones vale mais do que as luvas: o mesmo mundo, agora do outro lado da mesa.
func _inherit() -> void:
	var go := func():
		var o := Office.new()
		o.inherit(g)
		o.save(Office.FILE)
		UIManager.replace("box_office", {"league": o, "path": Office.FILE})
	if FileAccess.file_exists(Office.FILE):
		UIManager.confirm(I18n.t("Trocar a carreira de empresário?"), I18n.t("A que está salva será apagada."), I18n.t("Trocar"), go, true)
	else:
		go.call()
