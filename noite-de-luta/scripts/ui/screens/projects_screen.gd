extends BaseScreen
## O painel refaz as previsões com o calendário atual. Só as confirmações
## passam ao sistema de carreira, que verifica o caixa e a janela de decisão.
const Projects := preload("res://scripts/systems/house_projects.gd")
var _mode := ""
var _target := ""
var _targets := {}


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = I18n.t("Projetos da casa" if UILayout.is_wide() else "Projetos")


static func summary(w: GameWorld) -> String:
	var p := Projects.active(w)
	if not p.is_empty():
		var status := I18n.t("Revisão aberta") if Projects.review_open(p) else I18n.t("Semana %d de %d") % [p.log.size() + 1, int(p.duration)]
		return "%s · %s" % [Projects.title(p), status]
	if not Projects.history(w).is_empty():
		p = Projects.history(w)[0]
		return "%s · %s" % [Projects.title(p), Projects.result_text(p)]
	return I18n.t("Invista em uma categoria" if w.is_president() else "Invista no seu elenco")


static func compact_title(w: GameWorld) -> String:
	var p := Projects.active(w)
	if p.is_empty():
		return I18n.t("Projetos")
	if Projects.review_open(p):
		return I18n.t("Revisar projeto")
	return I18n.t("Projetos  %d/%d") % [p.log.size() + 1, int(p.duration)]


func refresh() -> void:
	var w := world()
	if w == null or Projects.modes(w).is_empty():
		return
	screen_subtitle = GameWorld.week_short(w.week)
	UIManager.refresh_chrome()
	var c := reset()
	var p := Projects.active(w)
	_targets = Projects.targets(w)
	if p.is_empty():
		if _mode not in Projects.modes(w):
			_mode = "base" if _targets.is_empty() else Projects.modes(w)[0]
		if not _targets.has(_target):
			_target = "" if _targets.is_empty() else _targets.keys()[0]
	else:
		_mode = p.mode
		_target = "" if _mode == "base" else p.target
	c.add_theme_constant_override(&"separation", 20)
	var head := UIKit.vbox(UITokens.S2)
	head.add_child(_poster(w, p))
	if not p.is_empty():
		head.add_child(_timeline(p))
	var page := beside(head, 0.72)
	if p.is_empty():
		page.add_child(_choose(w))
		page.add_child(_money(w, p))
		_invest(w)
	else:
		hide_footer()
		page.add_child(_status(w, p))
		page.add_child(_money(w, p))
		if not p.log.is_empty():
			page.add_child(_journal(p))
	if not Projects.history(w).is_empty():
		page.add_child(_history(w))


func _selected_label(w: GameWorld) -> String:
	return w.user_team().name if _mode == "base" else _targets.get(_target, I18n.t("Selecione um atleta"))


## Quem o projeto banca, num cartaz: o atleta, o campeão da categoria ou a equipe.
func _poster(w: GameWorld, p: Dictionary) -> Control:
	var id := int(w.champions.get(_target, -1)) if w.is_president() else (-1 if _mode == "base" or _target == "" else int(_target))
	var f := w.fighter(id)
	var name_ := I18n.t(Projects.OFFERS[_mode].name)
	var why := I18n.t("8 semanas") if p.is_empty() else I18n.t("%d de %d %s") % [int(p.score), int(Projects.OFFERS[_mode].goal), I18n.t(Projects.OFFERS[_mode].unit)]
	if w.is_president():
		why = "%s. %s" % [String(_targets.get(_target, p.get("label", ""))), why]
	if f == null:
		return HubKit.sized(CoverPoster.make(name_, "arena" if w.is_president() else "academia", why))
	var out := AthletePoster.of_prize(w, f, name_, why)
	out.custom_minimum_size.y = HubKit.poster_height()
	return out


## As semanas do projeto: branca a que somou, apagada a que passou em branco, vermelha a de agora.
static func _timeline(p: Dictionary) -> Control:
	var box := UIKit.vbox(6)
	var row := UIKit.hbox(6)
	for week in int(p.duration):
		var color := UIColors.LINE
		if week < p.log.size():
			color = UIColors.TEXT if int(p.log[week][1]) > 0 else UIColors.DIM
		elif week == p.log.size() and not p.has("result"):
			color = UIColors.L_RED
		var tile := ColorRect.new()
		tile.color = color
		tile.mouse_filter = MOUSE_FILTER_IGNORE
		tile.custom_minimum_size.y = 10
		tile.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(tile)
	box.add_child(row)
	box.add_child(UIKit.label(I18n.t("Semana %d de %d. Até %s") % [mini(p.log.size() + 1, int(p.duration)), int(p.duration), GameWorld.fight_date_text(int(p.start) + int(p.duration) - 1, false)], "Small", true))
	return box


func _choose(w: GameWorld) -> Control:
	var v := UIKit.vbox(0)
	var items := []
	for mode: String in Projects.modes(w):
		items.append([mode, I18n.t(Projects.OFFERS[mode].name)])
	v.add_child(OptionRow.pick(I18n.t("Projeto"), items, _mode, func(mode: String): _pick_mode.call_deferred(mode)))
	if _mode != "base" and not _targets.is_empty():
		v.add_child(OptionRow.go(I18n.t("Categoria" if w.is_president() else "Atleta"), _open_targets, "", _selected_label(w)))
	v.add_child(UIKit.gap(8))
	v.add_child(UIKit.label(I18n.t(Projects.OFFERS[_mode].rule), "", true))
	_outlook(v, w, {})
	return v


func _pick_mode(mode: String) -> void:
	_mode = mode
	refresh()


func _open_targets() -> void:
	var w := world()
	var rows := []
	var upcoming := Org.upcoming_events(w) if w.is_president() else []
	for key: String in _targets:
		var sub := ""
		if w.is_president():
			var count := 0
			for ev: FightEvent in upcoming:
				if ev.week >= w.week + Projects.LENGTH:
					break
				count += _marked(w, ev, key)
			sub = Fmt.plural(count, "luta marcada", "lutas marcadas")
		else:
			var f := w.fighter(int(key))
			var b := Camp.bout_of(w, f)
			var date := GameWorld.fight_date_text(b.week, false) if b != null else I18n.t("Sem luta")
			var row := PaperRow.of(w, f, _pick_target.bind(key))
			row.under = date
			row.side = str(floori(f.condition))
			row.low = I18n.t("Condição")
			row.mine = key == _target
			rows.append(row)
			continue
		rows.append(ProgrammeLine.make(_targets[key], sub, _pick_target.bind(key)))
	var box: Control
	if w.is_president():
		box = UIKit.vbox(0)
		box.add_child(UIKit.label(I18n.t("Escolha a categoria"), "Title", true))
		for row: Control in rows:
			box.add_child(row)
	else:
		box = PaperSheet.list(I18n.t("Escolha o atleta"), rows)
	UIManager.show_modal(box, true)


func _pick_target(key: String) -> void:
	UIManager.close_modal()
	_target = key
	refresh()


func _marked(w: GameWorld, ev: FightEvent, div: String) -> int:
	var count := 0
	for b: Bout in Card.bouts(w, ev):
		if b.division == div and b.lg == "" and b.status == "marcada":
			count += 1
	return count


## Leitura das vendas e da posição no card. Os mesmos limites do projeto se
## aplicam à previsão, mas pesagem e resultados só contam após a luta.
func _agenda(w: GameWorld, p: Dictionary, until: int) -> void:
	var box := UIKit.vbox(UITokens.S2)
	box.add_child(UIKit.label(_selected_label(w), "Title", true))
	var blocked: Array = Projects.seeded(w, _target) if p.is_empty() else p.excluded + p.seen
	var total := 0
	var rows := []
	for ev: FightEvent in Org.upcoming_events(w):
		if ev.week >= until:
			break
		var names: Array[String] = []
		var main := false
		for b: Bout in Card.bouts(w, ev):
			if b.division != _target or b.lg != "" or b.status != "marcada":
				continue
			main = main or Card.slot(w, ev, b) != "prelim"
			for fid: int in [b.a, b.b]:
				if str(fid) not in blocked and w.fighter(fid) != null:
					blocked.append(str(fid))
					names.append(w.fighter(fid).short_name())
		var detail := ""
		if _mode == "revelacao":
			total += names.size()
			detail = ", ".join(names) if not names.is_empty() else I18n.t("Sem novos nomes elegíveis")
		else:
			var sales := Org.projection(w, ev)
			var fill := floori(100.0 * int(sales.crowd) / maxi(1, int(sales.capacity)))
			if fill >= 70 and main:
				total += 1
			detail = I18n.t("%d%% de ocupação. %s") % [fill, I18n.t("No card principal" if main else "Fora do card principal")]
		rows.append([ev, detail])
	var unit := I18n.t(Projects.OFFERS[_mode].unit)
	box.add_child(UIKit.label(I18n.t("Com os cards de hoje: %d %s") % [total, unit], "H3", true))
	box.add_child(UIKit.label(I18n.t("A pesagem e a formação final de cada card podem mudar essa previsão."), "Small", true))
	var lines := UIKit.vbox(0)
	for row in rows:
		var ev: FightEvent = row[0]
		var date := GameWorld.fight_date_text(ev.week, false, ev.weekday())
		lines.add_child(ProgrammeLine.say(ev.name, date, _open_card.bind(ev.id), row[1]))
	box.add_child(lines)
	UIManager.show_modal(box, true)


func _open_card(id: int) -> void:
	UIManager.close_modal()
	UIManager.push("org_event", {"id":id})


## O que já dá para dizer do projeto com o calendário de hoje.
func _outlook(v: VBoxContainer, w: GameWorld, p: Dictionary) -> void:
	v.add_child(UIKit.gap(8))
	if w.is_president():
		var until := w.week + Projects.LENGTH if p.is_empty() else int(p.start) + int(p.duration)
		var events := 0
		var marked := 0
		for ev: FightEvent in Org.upcoming_events(w):
			if ev.week >= until:
				break
			marked += _marked(w, ev, _target)
			events += 1
		if events > 0:
			v.add_child(ProgrammeLine.say(I18n.t("Lutas da categoria até lá"), str(marked), _agenda.bind(w, p, until), Fmt.plural(events, "evento no prazo", "eventos no prazo")))
		else:
			v.add_child(ProgrammeLine.say(I18n.t("Nenhum evento no prazo"), I18n.t("Eventos"), UIManager.push.bind("events")))
	elif _mode == "base" or _target == "":
		var sub := ""
		if _mode != "base":
			sub = I18n.t("Contrate um atleta antes de investir ou comece pela Base.")
		elif not p.is_empty():
			var names: Array[String] = []
			for id in Projects.recruits(w, p):
				names.append(w.fighter(int(id)).short_name())
			sub = I18n.t("Já valem: %s") % ", ".join(names) if not names.is_empty() else I18n.t("Ninguém vale ainda")
		if sub != "":
			v.add_child(UIKit.label(sub, "Small", true))
		v.add_child(ProgrammeLine.make(I18n.t("Procurar atletas"), I18n.t("Mercado"), UIManager.push.bind("market")))
	else:
		var f := w.fighter(int(_target))
		if not w.is_user_fighter(f) or f.retired:
			v.add_child(DuelSheet.warn(I18n.t("Atleta fora da equipe"), UIColors.RED))
			return
		var b := Camp.bout_of(w, f)
		var out := maxi(f.suspension, maxi(int(f.injury.get("weeks", 0)), int(f.dope.get("left", 0))))
		v.add_child(DuelSheet.facts([
			[I18n.t("Afastado por"), Health.weeks_text(out) if out > 0 else "", UIColors.RED],
			[I18n.t("Condição física"), str(floori(f.condition))],
			[I18n.t("Próxima luta"), GameWorld.fight_date_text(b.week, false) if b != null else I18n.t("Sem data")]]))
		v.add_child(ProgrammeLine.make(I18n.t("Treino do atleta"), "", UIManager.push.bind("fighter", {"id": f.id, "tab": "treino"})))


func _amount(value: int) -> String:
	return ("-" if value < 0 else "") + I18n.t("US$ %s") % Fmt.thousands(absi(value))


func _warning(w: GameWorld) -> String:
	var offer: Dictionary = Projects.OFFERS[_mode]
	var out := I18n.t("Se falhar, perde o investimento e %d de %s.") % [int(offer.risk), Season.meter_name(w).to_lower()]
	if _mode in ["preparo", "vitrine"]:
		out += " " + I18n.t("A saída do atleta encerra o projeto sem prêmio.")
	return out


## A conta do projeto no papel, e o que a meta traz além do dinheiro.
func _money(w: GameWorld, p: Dictionary) -> Control:
	var offer: Dictionary = Projects.OFFERS[_mode]
	var cost := int(p.get("expense", offer.cost))
	var rep := I18n.t("Prestígio") if w.is_president() else I18n.t("Reputação")
	var v := UIKit.vbox(UITokens.S2)
	v.add_child(PaperSheet.of(PaperTable.make(I18n.t("Se cumprir a meta"), [""], [
		[I18n.t("Prêmio"), _amount(offer["return"])],
		[Season.meter_name(w), "+%d" % int(offer.support)],
		[rep, "+%d" % int(offer.rep)],
		[I18n.t("Saldo"), _amount(int(offer["return"]) - cost)]]).bill()))
	v.add_child(UIKit.label(I18n.t(offer.bonus) + " " + _warning(w), "Small", true))
	return v


## O rodapé com a decisão. Sem caixa ou sem atleta, ele diz por que não dá.
func _invest(w: GameWorld) -> void:
	var cost := int(Projects.OFFERS[_mode].cost)
	var poor := w.user_team().balance < cost
	var words := I18n.t("Caixa insuficiente") if poor else I18n.t("Investir %s") % _amount(cost)
	DuelSheet.answers(footer(), [[words, "PrimaryButton", _confirm.bind(w, cost, _warning(w)), poor or (_mode != "base" and _target == "")]])


func _confirm(w: GameWorld, cost: int, warning: String) -> void:
	var mode := _mode
	var target := "team" if mode == "base" else _target
	var offer: Dictionary = Projects.OFFERS[mode]
	var body := I18n.t("%s, %s.\n%s\n%s") % [_selected_label(w), _amount(cost), I18n.t(offer.rule), warning]
	UIManager.confirm(I18n.t("Investir em %s?") % I18n.t(offer.name), body, I18n.t("Investir"), func():
		_save(Projects.start(w, mode, target), I18n.t("Projeto iniciado")))


func _save(ok: bool, msg: String) -> void:
	if ok:
		GameManager.save_now()
		UIManager.toast(msg, UIColors.GREEN)
	else:
		UIManager.toast(I18n.t("Confira o caixa e as condições do projeto."), UIColors.ACCENT)
	refresh()
	scroll_to_top()


func _status(w: GameWorld, p: Dictionary) -> Control:
	var v := UIKit.vbox(UITokens.S2)
	if Projects.review_open(p):
		v.add_child(UIKit.section_header(I18n.t("Revisão aberta")))
		var hint := I18n.t("Escolha uma vez antes da última virada. Sem decisão, o prazo original continua.")
		var enough_time := true
		var f := w.fighter(int(p.target)) if _mode == "preparo" else null
		if f != null:
			var needed := int(Projects.OFFERS.preparo.goal) - int(p.score)
			var free := maxi(0, int(p.duration) - p.log.size() - maxi(0, f.suspension - 1))
			if free < needed:
				hint = I18n.t("Suspensão médica de %s. Ainda faltam %d semanas em forma.") % [Health.weeks_text(f.suspension), needed] if f.suspension > 0 else I18n.t("Restam %d semanas e você precisa de %d.") % [free, needed]
				if int(p.duration) + Projects.EXTRA - p.log.size() - maxi(0, f.suspension - 1) < needed:
					enough_time = false
					hint += " " + I18n.t("Nem com a prorrogação dá tempo de atingir a meta.")
		v.add_child(UIKit.label(hint, "", true))
		var cost := Projects.extra_cost(p)
		var rows := UIKit.vbox(0)
		if w.user_team().balance >= cost and enough_time:
			rows.add_child(AnswerRow.make(I18n.t("Pedir mais 2 semanas"), I18n.t("O prêmio continua o mesmo."), _review.bind(p, "extra"), [], _amount(-cost)))
		rows.add_child(AnswerRow.make(I18n.t("Manter o prazo"), I18n.t("Nada muda."), _review.bind(p, "keep")))
		rows.add_child(AnswerRow.make(I18n.t("Encerrar agora"), I18n.t("Parte do dinheiro volta e o prêmio fica para trás."), _review.bind(p, "stop"), [], "+" + _amount(Projects.refund(p))))
		v.add_child(rows)
	else:
		if int(p.score) >= int(Projects.OFFERS[_mode].goal):
			v.add_child(UIKit.colored(I18n.t("Mantenha as promessas até o fim." if _mode == "base" else "Meta alcançada. O prêmio sai ao fim do prazo."), UIColors.GREEN, "H3", true))
		elif p.review != "":
			v.add_child(UIKit.label(I18n.t("Prazo ampliado em 2 semanas." if p.review == "extra" else "Prazo original mantido."), "Small", true))
		else:
			v.add_child(UIKit.label(I18n.t("Dá para rever o plano a partir de %s.") % GameWorld.week_short(int(p.start) + Projects.REVIEW), "Small", true))
	v.add_child(UIKit.label(I18n.t(Projects.OFFERS[_mode].rule), "", true))
	_outlook(v, w, p)
	return v


func _review(p: Dictionary, choice: String) -> void:
	var text := I18n.t("Você mantém a meta e o prazo atual.")
	if choice == "extra":
		text = I18n.t("Pague %s agora. O prazo aumenta em 2 semanas e o prêmio permanece igual.") % _amount(Projects.extra_cost(p))
	elif choice == "stop":
		text = I18n.t("Recupere %s sem perda de apoio. O projeto termina agora e você abre mão do prêmio.") % _amount(Projects.refund(p))
	text += " " + I18n.t("A decisão é definitiva.")
	UIManager.confirm(I18n.t("Confirmar revisão?"), text, I18n.t("Confirmar"), func():
		_save(Projects.review(world(), choice), I18n.t("Revisão concluída")))


## Semana a semana, da mais nova para a mais velha: o que aconteceu e quanto somou.
func _journal(p: Dictionary) -> Control:
	var rows := []
	for i in range(p.log.size() - 1, -1, -1):
		var entry: Array = p.log[i]
		var line := PaperRow.plain(GameWorld.week_short(int(entry[0])))
		line.under = String(entry[2])
		line.side = Fmt.signed(int(entry[1])) if int(entry[1]) != 0 else ""
		rows.append(line)
	return PaperSheet.list(I18n.t("Semana a semana"), rows)


func _history(w: GameWorld) -> Control:
	var v := UIKit.vbox(0)
	v.add_child(UIKit.section_header(I18n.t("Projetos recentes")))
	for p: Dictionary in Projects.history(w):
		var net := int(p.income) - int(p.expense)
		v.add_child(ProgrammeLine.say("%s, %s" % [Projects.title(p), p.label], _amount(net), _open_report.bind(p), Projects.result_text(p), UIColors.GREEN if net > 0 else UIColors.RED))
	return v


func _open_report(p: Dictionary) -> void:
	var box := UIKit.vbox(UITokens.S2)
	box.add_child(UIKit.label("%s, %s" % [Projects.title(p), p.label], "Title", true))
	box.add_child(UIKit.label("%s, %s" % [Projects.result_text(p), GameWorld.week_short(int(p.end))], "", true))
	box.add_child(DuelSheet.facts([
		[I18n.t("Meta"), I18n.t("%d de %d %s") % [int(p.score), int(Projects.OFFERS[p.mode].goal), I18n.t(Projects.OFFERS[p.mode].unit)]],
		[I18n.t("Investimento"), _amount(p.expense)],
		[I18n.t("Recebido"), _amount(p.income)],
		[Season.meter_name(world()), Fmt.dec(float(p.support), 1)],
		[I18n.t("Prestígio" if world().is_president() else "Reputação"), Fmt.dec(float(p.rep), 1)]]))
	if not p.log.is_empty():
		box.add_child(_journal(p))
	UIManager.show_modal(box, true)
