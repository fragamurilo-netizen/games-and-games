extends BaseScreen
## O que a carreira de boxeador e a de empresário dividem na tela: a história com quem fala no cartaz, a mesa de
## negociação, as semanas do camp, a balança, o ringue, o contracheque, a ficha de cada um e o mundo do boxe.

const Kit := preload("res://scripts/ui/boxing/life/kit.gd")
const Weeks := preload("res://scripts/ui/boxing/life/week_sheet.gd")
const Life := preload("res://scripts/systems/boxing_life/career.gd")
const Pug := preload("res://scripts/systems/boxing_life/pug.gd")
const Atlas := preload("res://scripts/systems/boxing_life/atlas.gd")
const Deal := preload("res://scripts/systems/boxing_life/deal.gd")
const Prep := preload("res://scripts/systems/boxing_life/prep.gd")
const Purse := preload("res://scripts/systems/boxing_life/purse.gd")
const Clinic := preload("res://scripts/systems/boxing_life/clinic.gd")
const Talk := preload("res://scripts/systems/boxing_press.gd")

var l: Life
var path := ""
var tab := "agora"
## As páginas abertas por cima da aba, a última na frente: [[nome, dados], ...].
var stack: Array = []
## O que aconteceu enquanto o tempo andou.
var news: Array = []
## A semana do camp que está sendo ajustada.
var _week := -1
var _busy := false
## O mundo: a categoria e a entidade na tela (0 é o ranking mundial).
var _div := -1
var _body := 0


# ---------------------------------------------------------------- o que cada carreira responde

func _league() -> Life:
	return null


func _file() -> String:
	return ""


func _tabs() -> Array:
	return []


func _tab(_c: VBoxContainer) -> void:
	pass


## As páginas que só uma das carreiras tem.
func _own_page(_c: VBoxContainer, _name: String, _data: Dictionary) -> void:
	pass


func _heading() -> Array:
	return ["", ""]


## Quem senta do nosso lado da mesa.
func _dealer(_deal: Dictionary) -> Dictionary:
	return {}


func _nego() -> float:
	return 0.1


func _eye() -> float:
	return 0.5


## O que sobra da bolsa para quem joga, antes de assinar.
func _pocket(_deal: Dictionary) -> Array:
	return []


func _sign(_deal: Dictionary) -> void:
	pass


func _walk_away(_deal: Dictionary) -> void:
	pass


func _reply(_ix: int, _data: Dictionary) -> Dictionary:
	return {}


func _after_done() -> void:
	l.flags.erase("depois")


# ---------------------------------------------------------------- a tela

func setup(p: Dictionary) -> void:
	super.setup(p)
	show_nav = false
	show_money = false
	max_content_width = 1700.0
	scroll().follow_focus = true
	intro_enabled = false
	path = p.get("path", _file())
	l = p.get("league", null)
	if l == null:
		l = _league()
		if not l.restore(path):
			l = null


func on_show() -> void:
	refresh()


func _save() -> bool:
	var ok := l.save(path)
	if not ok:
		UIManager.info("Falha ao salvar", "Libere espaço e salve de novo antes de sair do boxe.")
	return ok


func open_page(name_: String, data := {}) -> void:
	stack.append([name_, data])
	scroll().scroll_vertical = 0
	refresh()


func close_page() -> void:
	stack.pop_back()
	scroll().scroll_vertical = 0
	refresh()


func _home(to := "agora") -> void:
	stack.clear()
	tab = to
	_week = -1
	scroll().scroll_vertical = 0
	refresh()


func editor_back() -> bool:
	if _busy:
		return true
	if not stack.is_empty():
		close_page()
		return true
	return false


func refresh() -> void:
	if _busy:
		return
	var c := reset()
	if l == null:
		screen_title = I18n.t("Boxe")
		screen_subtitle = ""
		UIManager.refresh_chrome()
		c.add_child(UIKit.label("O arquivo da carreira não pôde ser aberto.", "", true))
		DuelSheet.answers(footer(), [[I18n.t("Voltar"), "PrimaryButton", UIManager.back]])
		return
	var head := _heading()
	screen_title = head[0]
	screen_subtitle = head[1]
	UIManager.refresh_chrome()
	if stack.is_empty():
		sections(_tabs().map(func(it: Array) -> Array: return [it[0], I18n.t(String(it[1]))]), tab, func(key: String): _home(key))
		_tab(c)
		return
	var page := String(stack[-1][0])
	var data: Dictionary = stack[-1][1]
	match page:
		"proposta": _deal_page(c, data)
		"resultado": _result_page(c, data)
		"camp": _camp_page(c, int(data.id))
		"pessoa": _person_page(c, int(data.id))
		"salao": _hall_page(c)
		"noticias": _news_page(c)
		_: _own_page(c, page, data)


## O mesmo texto para quem luta no masculino e no feminino.
func _fm(man: String, woman: String) -> String:
	var id := _mine_id()
	return I18n.t(woman if id != 0 and l.fem(l.div_of(id)) else man)


func _foot(list: Array) -> void:
	DuelSheet.answers(footer(), list)
	var all := footer().find_children("*", "Button", true, false)
	if not all.is_empty():
		(all[-1] as Button).name = "PCDefault"


func _when() -> String:
	return GameWorld.week_short(l.w.week)


## Uma lista de ajustes com a frase da linha escolhida parada embaixo.
func _explained(rows: OptionList) -> Control:
	var v := UIKit.vbox(6)
	v.add_child(rows)
	var words := Kit.plain("", "Small", UIColors.MUTED)
	words.custom_minimum_size.y = 26
	v.add_child(words)
	rows.hinted.connect(func(t: String): words.text = t)
	return v


## As semanas passam uma a uma na tela, até alguma coisa pedir resposta. `step` anda uma semana e devolve as notícias;
## `on` diz se ainda pode andar; `sum` fecha a conta do período inteiro.
func _pass_weeks(most: int, step: Callable, on: Callable, sum := Callable()) -> void:
	if _busy:
		return
	_busy = true
	news.clear()
	for b: Button in footer().find_children("*", "Button", true, false):
		b.disabled = true
	var n := 0
	while n < most and on.call(n):
		news.append_array(step.call())
		n += 1
		screen_subtitle = _heading()[1]
		UIManager.refresh_chrome()
		if is_inside_tree() and most > 1:
			await get_tree().process_frame
	if sum.is_valid():
		news.push_front(sum.call(n))
	_busy = false
	_week = -1
	_save()
	scroll().scroll_vertical = 0
	refresh()


# ---------------------------------------------------------------- histórias

## A história da vez: quem fala no cartaz, o que aconteceu e as respostas, com o preço na ponta.
func _scene(c: VBoxContainer, s: Dictionary, who: Dictionary, data := {}) -> void:
	var v := UIKit.vbox(10)
	v.add_child(PosterLabel.make(s.title, 46, UIColors.TEXT, 104.0))
	v.add_child(Kit.plain(s.text, "Body"))
	var rows := UIKit.vbox(0)
	for i in (s.opts as Array).size():
		var o: Dictionary = s.opts[i]
		if o.get("hide", false):
			continue
		var broke := not bool(o.on) and int(o.need) > l.balance
		var r := AnswerRow.make(o.t, "", func():
			var out := _reply(i, data)
			if out.is_empty():
				return
			_save()
			stack = [["resultado", {"title": s.title, "out": out.out, "changes": out.changes, "who": who}]]
			scroll().scroll_vertical = 0
			refresh(), [], BoxKit.cash(int(o.need)) if int(o.need) > 0 else "", UIColors.RED if broke else Color(0, 0, 0, 0))
		r.disabled = not o.on
		if r.disabled:
			r.modulate.a = 0.45
		rows.add_child(r)
	HubKit.arrange(c, [[HubKit.LOOK, Kit.person(who, 0.36, stack.is_empty())], [HubKit.ACT, v], [HubKit.ACT, rows]])


func _result_page(c: VBoxContainer, d: Dictionary) -> void:
	var v := UIKit.vbox(14)
	v.add_child(PosterLabel.make(d.title, 46, UIColors.TEXT, 104.0))
	v.add_child(Kit.plain(d.out, "Body"))
	var fx := Kit.effects(d.changes)
	if not fx.is_empty():
		v.add_child(PressKit.effects(fx))
	HubKit.arrange(c, [[HubKit.LOOK, Kit.person(d.who, 0.36, false)], [HubKit.ACT, v]])
	_foot([[I18n.t("Continuar"), "PrimaryButton", close_page]])


# ---------------------------------------------------------------- propostas e negociação

## Uma proposta numa linha de papel: o rival, o que está em jogo e a bolsa.
func _offer_row(o: Dictionary, go: Callable) -> PaperRow:
	var r := PaperRow.of(l.w, l.figure(int(o.b)), go)
	r.lead = Kit.place(l, int(o.b))
	r.under = Kit.stake(o)
	r.loud = not (o.belts as Array).is_empty() or String(o.minor) != "" or int(o.elim) >= 0
	r.side = BoxKit.cash(int(o.purse))
	r.low = I18n.t("%d rounds, %s") % [int(o.rounds), Kit.in_weeks(int(o.lead))]
	return r


func _where(o: Dictionary) -> String:
	var place := Kit.city(int(o.city))
	match int(o.home):
		1: return I18n.t("%s, em casa") % place
		-1: return _fm("%s, casa do rival", "%s, casa da rival") % place
	return I18n.t("%s, campo neutro") % place


func _deal_facts(o: Dictionary) -> Control:
	var p := l.pug(int(o.a))
	var risk := Kit.risk(Deal.risk(l, p, o, _eye()))
	var gross := BoxKit.cash(int(o.purse))
	if int(o.win) > 0:
		gross = I18n.t("%s, mais %s se vencer") % [gross, BoxKit.cash(int(o.win))]
	var facts: Array = [[I18n.t("Bolsa"), gross]]
	facts.append_array(_pocket(o))
	facts.append_array([[I18n.t("Leitura da luta"), risk[0], risk[1]], [I18n.t("Onde"), _where(o)], [I18n.t("Promotora"), Kit.house(int(o.house))],
		[I18n.t("Camp"), Fmt.plural(int(o.lead), "semana", "semanas"), UIColors.ORANGE if int(o.lead) <= 3 else UIColors.TEXT]])
	var terms: Array = []
	if bool(o.terms.rematch):
		terms.append(I18n.t("revanche"))
	if bool(o.terms.rehyd):
		terms.append(I18n.t("peso no dia da luta"))
	if String(o.terms.ring) != "":
		terms.append(I18n.t("ringue grande") if o.terms.ring == "grande" else I18n.t("ringue pequeno"))
	if not terms.is_empty():
		facts.append([I18n.t("No contrato"), ", ".join(terms)])
	return DuelSheet.facts(facts)


func _deal_page(c: VBoxContainer, d: Dictionary) -> void:
	var o: Dictionary = d.deal
	var p := l.pug(int(o.a))
	var poster := Kit.duel(l, o, func(side: int): open_page("pessoa", {"id": int(o.b) if side == 1 else int(o.a)}), 0.40, false)
	var parts: Array = [[HubKit.LOOK, poster]]
	var who := _dealer(o)
	var said := String(d.get("said", ""))
	if not who.is_empty():
		parts.append([HubKit.ACT, Kit.says(who, I18n.t(said if said != "" else String(Kit.KIND_SAYS[o.kind])))])
	elif said != "":
		parts.append([HubKit.ACT, Kit.plain(I18n.t(said), "Section")])
	parts.append([HubKit.ACT, _deal_facts(o)])
	parts.append([HubKit.ACT, HubKit.index([ProgrammeLine.make(I18n.t("Comparar os dois"), I18n.t(String(Kit.FOCUS[l.advice(p, l.pug(int(o.b))).focus])), _compare.bind(int(o.a), int(o.b)))])])
	var asks := UIKit.vbox(0)
	if Deal.can_auction(o):
		asks.add_child(AnswerRow.make(I18n.t("Levar a leilão"), I18n.t("Cada promotora entrega um envelope. A entidade divide o maior."), _auction.bind(d)))
	if int(o.patience) > 0:
		for key: String in Deal.ASKS:
			if not Deal.allowed(l, p, o, key):
				continue
			var odds := Kit.odds(Deal.chance(l, p, o, key, _nego()))
			asks.add_child(AnswerRow.make(I18n.t(Kit.ASKS[key][0]), I18n.t(Kit.ASKS[key][1]), _ask.bind(d, key), [], odds[0], odds[1]))
	if asks.get_child_count() > 0:
		var box := UIKit.vbox(0)
		box.add_child(UIKit.section_header(I18n.t("Pedir na mesa")))
		if int(o.patience) > 0:
			box.add_child(Kit.plain(I18n.t("Mais um não e eles vão embora.") if int(o.patience) == 1 else I18n.t("Eles aguentam ouvir %d pedidos ruins.") % int(o.patience), "Small", UIColors.ORANGE if int(o.patience) == 1 else UIColors.MUTED))
		box.add_child(asks)
		parts.append([HubKit.ACT, box])
	HubKit.arrange(c, parts)
	_foot([[I18n.t("Recusar"), "GhostButton", func():
		_walk_away(o)
		_save()
		close_page()], [I18n.t("Assinar"), "PrimaryButton", func():
		_sign(o)
		_save()]])


func _ask(d: Dictionary, key: String) -> void:
	var o: Dictionary = d.deal
	var got := Deal.ask(l, l.pug(int(o.a)), o, key, _nego())
	Sfx.play("tab", -6.0)
	if got == "fim":
		_walk_away(o)
		_save()
		stack.pop_back()
		UIManager.toast(I18n.t(Kit.ANSWER.fim))
		refresh()
		return
	d.said = Kit.ANSWER[got]
	_save()
	refresh()


func _auction(d: Dictionary) -> void:
	var o: Dictionary = d.deal
	var out := Deal.auction(l, l.pug(int(o.a)), o)
	_save()
	var v := UIKit.vbox(UITokens.S3)
	v.custom_minimum_size.x = 560
	v.add_child(UIKit.label(I18n.t("Os envelopes"), "Title"))
	v.add_child(PaperSheet.of(PaperTable.make("", [""], (out.bids as Array).map(func(b: Array) -> Array: return [Kit.house(int(b[0])), BoxKit.cash(int(b[1]))])).marks(0)))
	v.add_child(DuelSheet.facts([[I18n.t("A sua parte"), "%d%%" % roundi(float(out.split) * 100.0)], [I18n.t("Bolsa"), BoxKit.cash(int(o.purse))]]))
	d.said = "O maior envelope leva a noite."
	refresh()
	UIManager.show_modal(v, true)


func _compare(a: int, b: int) -> void:
	var p := l.pug(a)
	var q := l.pug(b)
	var tip := l.advice(p, q)
	var t := l.teacher(a)
	var extra: Array = []
	if not t.is_empty():
		extra.append(Kit.says(Kit.coach(t), I18n.t(Kit.WHY[tip.why])))
	extra.append(_past_table(b, 5))
	BoxKit.compare(l.figure(a), l.figure(b), extra)


# ---------------------------------------------------------------- camp

func _steady(id: int) -> float:
	return 0.82 + l.pug(id).temper[0] * 0.0026


## O cansaço no fim de cada semana: o que já foi e o que o plano de hoje promete.
func _loads(id: int) -> Array:
	var c: Dictionary = l.card(id).duplicate(true)
	var camp: Dictionary = c.camp
	var out: Array = (camp.get("trail", []) as Array).duplicate()
	while out.size() < int(camp.done):
		out.append(0)
	for i in range(int(camp.done), int(camp.weeks)):
		Prep.week(c, camp, String(camp.plan[i]), l.teach(id), _steady(id))
		out.append(c.load)
	return out


func _scale_words(s: Dictionary, limit: float) -> Array:
	if limit <= 0.0:
		return [I18n.t("Peso livre"), UIColors.TEXT]
	if float(s.over) > 0.0:
		return [I18n.t("Estoura em %s") % Kit.kg(float(s.over)), UIColors.RED]
	if float(s.tax) > 2.5:
		return [I18n.t("Bate, com corte pesado"), UIColors.ORANGE]
	return [I18n.t("Bate o peso"), UIColors.GREEN]


func _camp_page(c: VBoxContainer, id: int) -> void:
	_camp(c, id, l.bout_of(id))


## O camp inteiro numa página: as semanas, o trabalho da escolhida, o foco, a balança e como ele chega à noite.
func _camp(c: VBoxContainer, id: int, deal: Dictionary, tabs := false) -> void:
	var card := l.card(id)
	var camp: Dictionary = card.camp
	if deal.is_empty() or camp.is_empty():
		return
	var done := int(camp.done)
	_week = clampi(_week, done, int(camp.weeks) - 1) if _week >= 0 else mini(done, int(camp.weeks) - 1)
	var poster := Kit.duel(l, deal, func(side: int): open_page("pessoa", {"id": int(deal.b) if side == 1 else id}), 0.30, tabs, 0.62)
	var sheet := Weeks.make(camp, _loads(id), _week)
	sheet.tapped.connect(func(i: int):
		_week = i
		refresh())
	var at := Prep.project(card, camp, l.teach(id), _steady(id))
	var limit := float(camp.limit)
	var scale_ := _scale_words(at.scale, limit)
	var rows := OptionList.new()
	var now := String(camp.plan[_week])
	rows.add(OptionRow.pick(I18n.t("Esta semana") if _week == done else I18n.t("Semana %d") % (_week + 1), Prep.KINDS.map(func(k: String) -> Array: return [k, I18n.t(Kit.CAMP[k])]), now, func(k: String):
		camp.plan[_week] = k
		_save()
		refresh(), I18n.t(Kit.CAMP_SAYS[now])))
	rows.add(OptionRow.pick(I18n.t("Foco do camp"), Kit.FOCUS.keys().map(func(k: String) -> Array: return [k, I18n.t(Kit.FOCUS[k])]), String(camp.focus), func(k: String):
		camp.focus = k
		_save()
		refresh(), I18n.t(Kit.WHY[l.advice(l.pug(id), l.pug(int(deal.b))).why])))
	if limit > 0.0:
		rows.add(OptionRow.pick(I18n.t("Perder peso"), Kit.DIETS.map(func(it: Array) -> Array: return [it[0], I18n.t(it[1])]), String(camp.diet), func(k: String):
			camp.diet = k
			_save()
			refresh(), I18n.t("Hoje são %s e o limite é %s.") % [Kit.kg(float(card.kg)), Kit.kg(limit)]))
	rows.add(OptionRow.go(I18n.t("Reforços"), _extras.bind(id, deal), "", _extras_words(camp)))
	var table: Array = [[I18n.t("Gás"), str(roundi(card.gas)), str(roundi(at.gas))], [I18n.t("Ritmo de luta"), str(roundi(card.ritmo)), str(roundi(at.ritmo))],
		[_fm("Leitura do rival", "Leitura da rival"), str(roundi(card.leitura)), str(roundi(at.leitura))], [I18n.t("Cansaço"), str(roundi(card.load)), str(roundi(at.load))]]
	if limit > 0.0:
		table.append([I18n.t("Peso"), Kit.dec(float(card.kg)), Kit.dec(float(at.scale.kg))])
	var parts: Array = [[HubKit.LOOK, poster]]
	if not news.is_empty():
		parts.append([HubKit.LOOK if HubKit.wide() else HubKit.ACT, _told()])
	parts.append_array([[HubKit.ACT, PaperSheet.of(sheet, 12)], [HubKit.ACT, _explained(rows)],
		[HubKit.LOOK, PaperSheet.of(PaperTable.make(I18n.t("Como chega"), [I18n.t("Hoje"), I18n.t("Na luta")], table).versus())],
		[HubKit.ACT, DuelSheet.facts([[I18n.t("Balança"), scale_[0], scale_[1]]])],
		[HubKit.ACT, HubKit.index([ProgrammeLine.make(I18n.t("Comparar os dois"), I18n.t(Kit.FOCUS[l.advice(l.pug(id), l.pug(int(deal.b))).focus]), _compare.bind(id, int(deal.b)))])]])
	HubKit.arrange(c, parts)


func _extras_words(camp: Dictionary) -> String:
	var n := (camp.extras as Array).size()
	return I18n.t("Nenhum") if n == 0 else Fmt.plural(n, "contratado", "contratados")


## Quem mais entra no camp. Cada um custa um fixo e um pedaço da bolsa; paga na hora.
func _extras(id: int, deal: Dictionary) -> void:
	var camp: Dictionary = l.card(id).camp
	var v := UIKit.vbox(0)
	v.custom_minimum_size.x = 560
	v.add_child(UIKit.label(I18n.t("Reforços do camp"), "Title"))
	for key: String in Prep.EXTRAS:
		var cost := Prep.extra_cost(key, int(deal.purse))
		var has := (camp.extras as Array).has(key)
		var r := AnswerRow.make(I18n.t(Kit.EXTRAS[key]), "", func():
			camp.extras.append(key)
			_pay_extra(id, cost)
			_save()
			UIManager.close_modal()
			refresh(), [[I18n.t(Kit.EXTRA_SAYS[key]), true]], I18n.t("No camp") if has else BoxKit.cash(cost), UIColors.GREEN if has else Color(0, 0, 0, 0))
		r.disabled = has or cost > l.balance
		if r.disabled and not has:
			r.modulate.a = 0.45
		v.add_child(r)
	UIManager.show_modal(v, true)


func _pay_extra(id: int, cost: int) -> void:
	l.pay(-cost, "camp", l.last_of(id) if id != l.player or l.mode == "empresario" else "")


## O que as semanas trouxeram.
func _told() -> Control:
	var v := UIKit.vbox(2)
	for x: Dictionary in news:
		if x.kind == "treino":
			v.add_child(Kit.moved(x.title, x.list))
			continue
		var words := Kit.news_line(l, x)
		if words != "":
			v.add_child(ProgrammeLine.say(words, "", Callable()))
	return v if v.get_child_count() > 0 else null


## A diferença entre duas fichas do camp, para mostrar o que a semana fez.
static func _trained(title: String, before: Dictionary, after: Dictionary) -> Dictionary:
	var list: Array = []
	for it: Array in [["gas", 1.0], ["ritmo", 1.0], ["leitura", 1.0], ["load", 1.0], ["moral", 1.0]]:
		var v := float(after[it[0]]) - float(before[it[0]])
		if absf(v) >= 1.0:
			list.append([it[0], v])
	var grew := {}
	for key: String in after.growth:
		grew[key] = float(after.growth[key]) - float((before.growth as Dictionary).get(key, 0.0))
	return {"kind": "treino", "title": title, "list": Kit.effects(list) + Kit.growth(grew, 3)}


# ---------------------------------------------------------------- balança

## O dia da pesagem: antes, o que ele pesa; depois, o número e o que ele custa.
func _scale_page(c: VBoxContainer, deal: Dictionary, go: Callable) -> void:
	var id := int(deal.a)
	var card := l.card(id)
	var limit := float(Life.DIVISIONS[int(deal.d)][2])
	var on := deal.has("scale")
	var words := I18n.t("Dia da balança")
	var parts: Array = []
	var facts: Array = []
	if limit > 0.0:
		facts.append([I18n.t("Limite"), Kit.kg(limit)])
	if not on:
		facts.append([I18n.t("Hoje cedo"), Kit.kg(float(card.kg))])
		if limit > 0.0 and float(card.kg) > limit:
			facts.append([I18n.t("Falta suar"), Kit.kg(float(card.kg) - limit), UIColors.ORANGE])
	else:
		var s: Dictionary = deal.scale
		words = Kit.kg(float(s.kg))
		if float(s.over) > 0.0:
			facts.append([I18n.t("Passou"), Kit.kg(float(s.over)), UIColors.RED])
			facts.append([I18n.t("Multa"), I18n.t("20% da bolsa"), UIColors.RED])
			if not (deal.belts as Array).is_empty():
				facts.append([I18n.t("Cinturão"), _fm("Vale só para o rival", "Vale só para a rival"), UIColors.RED])
		elif limit > 0.0:
			facts.append([I18n.t("Balança"), I18n.t("Bateu o peso"), UIColors.GREEN])
			if float(s.tax) > 0.4:
				facts.append([I18n.t("O corte cobra"), I18n.t("gás e queixo"), UIColors.ORANGE])
		if float(s.night) > 0.0 and limit > 0.0:
			facts.append([I18n.t("No ringue"), Kit.kg(float(s.night))])
		if float(s.foe_over) > 0.0:
			facts.append([_fm("O rival passou", "A rival passou"), Kit.kg(float(s.foe_over)), UIColors.RED])
	var poster := Kit.duel(l, deal, Callable(), 0.42, stack.is_empty())
	poster.set_night(BoxKit.look(deal.belts), words, GameWorld.fight_date_text(int(deal.week), false), Kit.city(int(deal.city)), BoxKit.foot(int(deal.d), int(deal.rounds)))
	parts.append([HubKit.LOOK, poster])
	parts.append([HubKit.ACT, DuelSheet.facts(facts)])
	if not on:
		HubKit.arrange(c, parts)
		_foot([[I18n.t("Subir na balança"), "PrimaryButton", func():
			l.weigh(deal)
			_save()
			refresh()]])
		return
	if float(deal.scale.foe_over) > 0.0 and not deal.has("heavy"):
		var rows := UIKit.vbox(0)
		rows.add_child(AnswerRow.make(I18n.t("Lutar assim mesmo"), I18n.t("A multa entra na sua bolsa, e do outro lado sobe alguém mais pesado."), _heavy.bind(deal, true), [], "+ " + BoxKit.cash(int(deal.get("gift", 0))), UIColors.GREEN))
		rows.add_child(AnswerRow.make(I18n.t("Não subir ao ringue"), I18n.t("O erro não foi seu. O camp vai para o lixo."), _heavy.bind(deal, false)))
		parts.append([HubKit.ACT, rows])
		HubKit.arrange(c, parts)
		return
	HubKit.arrange(c, parts)
	_foot([[I18n.t("Ir para o vestiário"), "PrimaryButton", go]])


func _heavy(deal: Dictionary, go: bool) -> void:
	l.take_heavy(deal, go)
	_save()
	refresh()


# ---------------------------------------------------------------- noite da luta

## O vestiário: a coletiva, o plano combinado com o canto e a porta do ringue.
## `cup` traz a fase e o torneio de uma luta amadora.
func _ring_page(c: VBoxContainer, cup: Array = [], more: Array = []) -> void:
	var row: Dictionary = l.pending
	var deal: Dictionary = row.deal
	var id := int(row.a)
	var poster := Kit.duel(l, deal, func(side: int): open_page("pessoa", {"id": int(row.b) if side == 1 else id}), 0.42, stack.is_empty())
	if not cup.is_empty():
		poster.set_night(BoxKit.look([]), cup[0], cup[1], Kit.city(int(deal.city)), I18n.t("%d rounds") % int(row.rounds))
	var parts: Array = [[HubKit.LOOK, poster]]
	var fought := (row.plans as Array).size()
	var t := l.teacher(id)
	if not t.is_empty():
		parts.append([HubKit.ACT, Kit.says(Kit.coach(t), I18n.t(Kit.WHY[l.advice(l.pug(id), l.pug(int(row.b))).why]))])
	if fought > 0:
		parts.append([HubKit.ACT, DuelSheet.facts([[I18n.t("Parou no"), I18n.t("Round %d de %d") % [fought + 1, int(row.rounds)]]])])
	elif not bool(row.pro):
		parts.append([HubKit.ACT, DuelSheet.facts(_sizing(id, int(row.b), deal))])
	else:
		var rows := OptionList.new()
		rows.add(OptionRow.pick(I18n.t("Começar com"), Kit.PLANS.map(func(it: Array) -> Array: return [it[0], I18n.t(it[1])]), String(row.prep.plan), func(k: String):
			row.prep.plan = k
			_save()))
		rows.add(OptionRow.pick(I18n.t("No canto"), Kit.POLICY.map(func(it: Array) -> Array: return [it[0], I18n.t(it[1])]), String(row.prep.policy), func(k: String):
			row.prep.policy = k
			_save()))
		parts.append([HubKit.ACT, rows])
	var lines: Array = []
	if row.has("press"):
		lines.append(ProgrammeLine.make(I18n.t("Coletiva"), I18n.t("Rever"), _press))
	elif bool(row.pro) and Talk.open(l):
		lines.append(ProgrammeLine.make(I18n.t("Coletiva"), I18n.t("Responder"), _press, UIColors.L_RED))
	lines.append(ProgrammeLine.make(I18n.t("Comparar os dois"), "", _compare.bind(id, int(row.b))))
	parts.append([HubKit.ACT, HubKit.index(lines)])
	parts.append_array(more)
	HubKit.arrange(c, parts)
	_foot([[I18n.t("Simular"), "GhostButton", _simulate], [I18n.t("Voltar ao ringue") if fought > 0 else I18n.t("Subir ao ringue"), "PrimaryButton", _fight]])


## O rival visto do vestiário: o jeito dele, o tamanho e a leitura de quem está do nosso lado.
func _sizing(id: int, foe: int, deal: Dictionary) -> Array:
	var p := l.pug(id)
	var q := l.pug(foe)
	var risk := Kit.risk(Deal.risk(l, p, deal, _eye()))
	var gap := q.reach - p.reach
	return [[I18n.t("Leitura da luta"), risk[0], risk[1]], [I18n.t("Estilo"), Kit.guard(l, q)],
		[I18n.t("Alcance"), I18n.t("Igual ao seu") if gap == 0 else (I18n.t("%d cm a mais que o seu") if gap > 0 else I18n.t("%d cm a menos que o seu")) % absi(gap)],
		[I18n.t("Idade"), Kit.years(l, q)], [I18n.t("País"), Kit.nation(q.nation)]]


## A luta amadora de agora vale o torneio?
func _cup_final() -> bool:
	return false


func _press() -> void:
	var row: Dictionary = l.pending
	if row.is_empty():
		return
	var red := l.figure(int(row.a))
	var blue := l.figure(int(row.b))
	var said: Dictionary = Talk.talk(l) if not row.has("press") and Talk.open(l) else {}
	if said.is_empty() and not row.has("press"):
		return
	var v := UIKit.vbox(UITokens.S3)
	v.custom_minimum_size.x = 600
	v.add_child(UIKit.label(I18n.t("Coletiva"), "Title"))
	if row.has("press"):
		v.add_child(PressKit.line(l.w, blue, row.press.ol, UIColors.CORNER_BLUE))
		v.add_child(PressKit.ask(l.w, {"quem": row.press.by, "pergunta": row.press.ask}))
		v.add_child(PressKit.line(l.w, red, row.press.q, UIColors.CORNER_RED))
		v.add_child(NewsClip.of_words(l.w, red, row.press.r, "", Callable()))
		UIManager.show_modal(v, true)
		return
	v.add_child(PressKit.line(l.w, blue, said.diz, UIColors.CORNER_BLUE))
	v.add_child(PressKit.ask(l.w, said))
	for option: Dictionary in said.opts:
		v.add_child(PressKit.option(option, func():
			Talk.pick(l, option.key)
			_save()
			UIManager.close_modal()
			refresh()))
	UIManager.show_modal(v, true)


func _simulate() -> void:
	var out := l.play_out(l.pending)
	l.finish(out[0], out[1])
	_save()
	_home()


func _fight() -> void:
	var row: Dictionary = l.pending
	if bool(row.pro):
		UIManager.push("boxing_fight", {"league": l, "row": row, "mode": "career", "path": path})
		return
	# Luta amadora: sem bolsa e sem ranking mundial, a tela do ringue devolve o resultado para a carreira fechar.
	# Quem sai no meio dela recomeça do primeiro round.
	row.erase("played")
	row.cup = "final" if _cup_final() else "fase"
	row.title = _cup_final()
	UIManager.push("boxing_fight", {"league": l, "row": row, "mode": "friendly", "path": path, "done": func(result: Dictionary):
		l.finish(result, [])
		_save()})


# ---------------------------------------------------------------- depois da luta

func _result_words(x: Dictionary) -> String:
	var side := int(x.side)
	if side < 0:
		return I18n.t("Empate")
	return I18n.t("Vitória") if side == 0 else I18n.t("Derrota")


## A noite no papel: o resultado, a conta, o laudo, o ranking e o que ela deixou.
func _after_page(c: VBoxContainer, go: Callable) -> void:
	var x: Dictionary = l.last
	var deal: Dictionary = x.deal
	var id := int(deal.a)
	var poster := Kit.duel(l, deal, func(side: int): open_page("pessoa", {"id": int(deal.b) if side == 1 else id}), 0.38, stack.is_empty())
	poster.set_night(BoxKit.look(deal.belts), _result_words(x), GameWorld.fight_date_text(int(x.week), false), Kit.city(int(deal.city)), Kit.method(String(x.method), int(x.round)))
	var parts: Array = [[HubKit.LOOK, poster]]
	var took: Array = x.took
	for k: int in took:
		if (x.held as Array).has(k):
			var box := UIKit.vbox(2)
			box.add_child(BeltArt.make(BeltDesigns.boxing(k), 300.0, false, "boxe%d" % k))
			box.add_child(PosterLabel.make(I18n.t("O cinturão %s é seu") % Life.BODIES[k][0], 34, UIColors.TEXT, 100.0, HORIZONTAL_ALIGNMENT_CENTER))
			parts.append([HubKit.LOOK, box])
	var facts: Array = []
	if String(deal.minor) != "" and bool(x.won):
		facts.append([I18n.t("Cinturão"), Kit.minor_name(String(deal.minor)), UIColors.GREEN])
	if not (x.cards as Array).is_empty() and not x.method in ["KO", "TKO"]:
		facts.append([I18n.t("Juízes"), ", ".join((x.cards as Array).map(func(pair: Array) -> String: return "%d a %d" % [int(pair[0]), int(pair[1])]))])
	facts.append([I18n.t("Ranking"), _rank_move(x.rank), _rank_tone(x.rank)])
	var rest := int(x.health.rest)
	facts.append([I18n.t("Descanso médico"), Fmt.plural(rest, "semana", "semanas"), UIColors.ORANGE if rest > 6 else UIColors.TEXT])
	parts.append([HubKit.ACT, DuelSheet.facts(facts)])
	parts.append([HubKit.ACT, _slip_of(x)])
	var found: Array = x.health.found
	if not found.is_empty():
		var v := UIKit.vbox(0)
		v.add_child(UIKit.section_header(I18n.t("No exame")))
		for it: Array in found:
			v.add_child(ProgrammeLine.say(Kit.wound(it), Fmt.plural(int(it[1]), "semana", "semanas"), Callable(), "", UIColors.RED if int(it[2]) >= 3 else Color(0, 0, 0, 0)))
		parts.append([HubKit.ACT, v])
	var grew := Kit.growth(x.growth, 4)
	if not grew.is_empty():
		parts.append([HubKit.ACT, Kit.moved(I18n.t("O que ficou do camp e da luta"), grew)])
	for key: String in x.marks:
		var mark := UIKit.vbox(2)
		mark.add_child(PosterLabel.make(I18n.t(Kit.MARKS[key][0]), 38, UIColors.ink(UIColors.GREEN), 104.0))
		mark.add_child(Kit.plain(I18n.t(Kit.MARKS[key][1]), "Body"))
		parts.append([HubKit.ACT, mark])
	HubKit.arrange(c, parts)
	_foot([[I18n.t("Continuar"), "PrimaryButton", func():
		_after_done()
		_save()
		go.call()]])


func _slip_of(x: Dictionary) -> Control:
	return Kit.slip(x.slip, I18n.t("Contracheque"))


func _rank_move(pair: Array) -> String:
	var a := int(pair[0])
	var b := int(pair[1])
	var now := I18n.t("Com o cinturão") if b == 0 else Fmt.ordinal(b)
	if a == b:
		return now
	return I18n.t("Era %s, agora %s") % [I18n.t("campeão") if a == 0 else Fmt.ordinal(a), now if b > 0 else I18n.t("campeão")]


func _rank_tone(pair: Array) -> Color:
	return UIColors.TEXT if int(pair[0]) == int(pair[1]) else (UIColors.GREEN if int(pair[1]) < int(pair[0]) else UIColors.RED)


# ---------------------------------------------------------------- a ficha de alguém

func _past_table(id: int, count: int) -> Control:
	var rows: Array = []
	for b: Dictionary in l.past(id, count):
		var res := I18n.t("Venceu") if int(b.res) > 0 else (I18n.t("Perdeu") if int(b.res) < 0 else I18n.t("Empatou"))
		var how := String(Life.METHODS.keys()[int(b.method)])
		rows.append([l.last_of(int(b.foe)), "%s, %s" % [res, "%s %d" % [how, int(b.round)] if how in ["KO", "TKO"] else I18n.t("pontos")], GameWorld.week_short(int(b.week))])
	if rows.is_empty():
		return null
	return PaperSheet.of(PaperTable.make(I18n.t("Últimas lutas"), ["", ""], rows).versus())


func _person_facts(id: int) -> Array:
	var p := l.pug(id)
	var facts: Array = [[I18n.t("No mundo"), Kit.rank_words(l, id) if l.pugs.has(id) else I18n.t("Boxe amador")], [I18n.t("Idade"), Kit.years(l, p)],
		[I18n.t("Estilo"), Kit.guard(l, p)], [I18n.t("Altura e alcance"), "%d cm, %d cm" % [p.cm, p.reach]],
		[I18n.t("País"), Kit.nation(p.nation)], [I18n.t("Promotora"), Kit.house(p.house) if p.house >= 0 else ""]]
	for key: String in l.minors_of(id):
		facts.append([I18n.t("Cinturão"), Kit.minor_name(key)])
	if p.fights() > 0:
		facts.append([I18n.t("Nocautes"), "%d" % p.rec[Pug.KW]])
	return facts


func _person_page(c: VBoxContainer, id: int) -> void:
	var p := l.pug(id)
	if p == null:
		c.add_child(Kit.plain(I18n.t("Já pendurou as luvas."), "Section"))
		_foot([[I18n.t("Voltar"), "PrimaryButton", close_page]])
		return
	var poster := Kit.solo(l, id, Kit.rank_words(l, id) if l.pugs.has(id) else I18n.t("Boxe amador"), BoxKit.weight(p.div), 0.44, false)
	var parts: Array = [[HubKit.LOOK, poster], [HubKit.ACT, DuelSheet.facts(_person_facts(id))]]
	var belts := _belt_row(l.belts_of(id))
	if belts != null:
		parts.insert(1, [HubKit.LOOK, belts])
	var mine := _mine_id()
	if mine != 0 and mine != id:
		parts.append([HubKit.ACT, HubKit.index([ProgrammeLine.make(I18n.t("Comparar os dois"), "", _compare.bind(mine, id))])])
	parts.append([HubKit.ACT, _past_table(id, 8)])
	HubKit.arrange(c, parts)
	_foot([[I18n.t("Voltar"), "PrimaryButton", close_page]])


## Com quem comparar: o boxeador da carreira ou o último em que o empresário mexeu.
func _mine_id() -> int:
	return l.player


func _belt_row(list: Array) -> Control:
	if list.is_empty():
		return null
	var h := UIKit.hbox(12)
	for k: int in list:
		var art := BeltArt.make(BeltDesigns.boxing(k), 150.0, false, "boxe%d" % k)
		art.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(art)
	return h


# ---------------------------------------------------------------- o mundo

func _weights() -> void:
	var items := l.divisions_by_weight().map(func(d: int) -> Array:
		var top := float(Life.DIVISIONS[d][2])
		return [str(d), String(Life.DIVISIONS[d][1]), BoxKit.kg(top) if top > 0.0 else ""])
	PickSheet.open("Peso", items, str(_div), func(key: String):
		_div = int(key)
		refresh())


## Os quatro cinturões do peso: quem tem cada um, ou o lugar vazio.
func _belt_wall(d: int) -> Control:
	var grid := GridContainer.new()
	grid.columns = 4 if HubKit.wide() and not UILayout.viewport.y < 700.0 else 2
	grid.add_theme_constant_override(&"h_separation", 18)
	grid.add_theme_constant_override(&"v_separation", 14)
	for k in Life.BODIES.size():
		var id := int(l.belts[d][k])
		var cell := UIKit.vbox(0)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var art := BeltArt.make(BeltDesigns.boxing(k), 150.0, id == 0, "boxe%d" % k)
		art.custom_minimum_size.y = 64.0
		cell.add_child(art)
		cell.add_child(PosterLabel.make(l.last_of(id) if id != 0 else I18n.t("Vago"), 27, UIColors.TEXT if id != 0 else UIColors.MUTED, 96.0, HORIZONTAL_ALIGNMENT_CENTER))
		var low := String(Life.BODIES[k][0])
		if id != 0:
			var n := int(l.reign[d][k][1])
			if n > 0:
				low += ", " + Fmt.plural(n, "defesa", "defesas")
		var tag := UIKit.colored(low, UIColors.MUTED, "Small")
		tag.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cell.add_child(tag)
		grid.add_child(cell)
	return grid


func _rank_row(id: int, n: int, go: Callable) -> PaperRow:
	var p := l.pug(id)
	var r := PaperRow.of(l.w, l.figure(id), go)
	r.lead = "C" if n == 0 else str(n)
	r.under = "%s, %s" % [p.record(), Kit.kos(p)]
	var held := l.belts_of(id)
	if not held.is_empty():
		r.under = Kit.belts(held) + ", " + p.record()
		r.loud = true
	r.side = p.nation
	r.low = Kit.years(l, p)
	r.mine = _is_mine(id)
	return r


func _is_mine(id: int) -> bool:
	return id == l.player


## O mundo do boxe: os cinturões do peso, o ranking de cada entidade e o que aconteceu na semana.
func _world_tab(c: VBoxContainer) -> void:
	if _div < 0:
		_div = l.div_of(_mine_id()) if _mine_id() != 0 else 0
	var ids: Array = []
	if _body == 0:
		for id: int in l.order[_div]:
			if ids.size() >= 15:
				break
			ids.append(id)
	else:
		ids = (l.tops[_div][_body - 1] as Array).duplicate()
	var sheet := UIKit.vbox(0)
	var n := 0
	for id: int in ids:
		if l.pug(id) == null:
			continue
		n += 1
		sheet.add_child(_rank_row(id, l.rank_of(id) if _body == 0 else n, func(): open_page("pessoa", {"id": id})))
	var me := _mine_id()
	if _body == 0 and me != 0 and l.div_of(me) == _div and not ids.has(me) and l.pugs.has(me):
		sheet.add_child(_rank_row(me, l.rank_of(me), func(): open_page("pessoa", {"id": me})))
	var rows := OptionList.new()
	rows.add(OptionRow.go(I18n.t("Peso"), _weights, "", BoxKit.weight(_div)))
	rows.add(OptionRow.pick(I18n.t("Ranking"), [[0, I18n.t("Mundial")]] + range(Life.BODIES.size()).map(func(k: int) -> Array: return [k + 1, Life.BODIES[k][0]]), _body, func(k: int):
		_body = k
		refresh()))
	var lines: Array = []
	for x: Dictionary in l.feed.slice(0, 40):
		if int(x.d) != _div or lines.size() >= 5:
			continue
		var words := Kit.feed_line(l, x)
		if words != "":
			lines.append(ProgrammeLine.say(words, GameWorld.week_short(int(x.week)), Callable()))
	lines.append(ProgrammeLine.make(I18n.t("Jornal do boxe"), "", func(): open_page("noticias")))
	lines.append(ProgrammeLine.make(I18n.t("Salão da Fama"), Fmt.plural(l.hall.size(), "nome", "nomes"), func(): open_page("salao")))
	HubKit.arrange(c, [[HubKit.ACT, rows], [HubKit.ACT, _belt_wall(_div)], [HubKit.LOOK, PaperSheet.of(sheet, 12)], [HubKit.ACT, HubKit.index(lines)]])


func _news_page(c: VBoxContainer) -> void:
	c.add_child(PosterLabel.make(I18n.t("Jornal do boxe"), 46, UIColors.TEXT, 104.0))
	var v := UIKit.vbox(0)
	for x: Dictionary in l.feed.slice(0, 40):
		var words := Kit.feed_line(l, x)
		if words != "":
			v.add_child(ProgrammeLine.say(words, GameWorld.week_short(int(x.week)), Callable(), BoxKit.weight(int(x.d))))
	c.add_child(v)
	_foot([[I18n.t("Voltar"), "PrimaryButton", close_page]])


func _hall_page(c: VBoxContainer) -> void:
	c.add_child(PosterLabel.make(I18n.t("Salão da Fama"), 46, UIColors.TEXT, 104.0))
	var list: Array = l.hall.duplicate()
	list.sort_custom(func(x: Array, y: Array) -> bool: return float(x[2]) > float(y[2]))
	var rows: Array = []
	for x: Array in list.slice(0, 30):
		rows.append([l.name_of(int(x[0])), GameWorld.week_short(int(x[1]))])
	if rows.is_empty():
		c.add_child(Kit.plain(I18n.t("Ninguém entrou ainda."), "Section"))
	else:
		c.add_child(PaperSheet.of(PaperTable.make("", [""], rows)))
	_foot([[I18n.t("Voltar"), "PrimaryButton", close_page]])


# ---------------------------------------------------------------- caixa e diário

func _ledger_facts() -> Array:
	return [[I18n.t("Em caixa"), BoxKit.cash(l.balance), UIColors.RED if l.balance < 0 else UIColors.TEXT]]


func _ledger() -> void:
	var v := UIKit.vbox(UITokens.S3)
	v.custom_minimum_size.x = 600
	v.add_child(UIKit.label(I18n.t("Livro-caixa"), "Title"))
	v.add_child(DuelSheet.facts(_ledger_facts()))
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
