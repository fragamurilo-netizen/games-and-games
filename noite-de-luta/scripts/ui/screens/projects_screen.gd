extends BaseScreen
## O painel refaz as previsões com o calendário atual. Só as confirmações
## passam ao sistema de carreira, que verifica o caixa e a janela de decisão.
const Projects := preload("res://scripts/systems/house_projects.gd")
const Art := preload("res://scripts/ui/components/menu_art.gd")
var _mode := ""
var _target := ""
var _targets := {}


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = I18n.t("Projetos da casa" if UILayout.is_wide() else "Projetos")
	max_content_width = 1270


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


static func shortcut(w: GameWorld) -> Control:
	return UIKit.menu_row("tactics", I18n.t("Projetos da casa"), summary(w), UIManager.push.bind("projects"))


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
	var target := _selected_label(w) if p.is_empty() else String(p.label)
	c.add_child(_hero(w, p, target))
	if p.is_empty():
		c.add_child(_choose(w))
		c.add_child(_budget(w, p))
	else:
		c.add_child(_status(w, p))
		c.add_child(_journal(p))
	if not Projects.history(w).is_empty():
		c.add_child(_history(w))
	columnize(c, 0, 2, 1)


func _selected_label(w: GameWorld) -> String:
	return w.user_team().name if _mode == "base" else _targets.get(_target, I18n.t("Selecione um atleta"))


func _hero(w: GameWorld, p: Dictionary, target: String) -> Control:
	var panel := UIKit.ink_card(func(box: VBoxContainer):
		var h := UIKit.hbox(18)
		var copy := UIKit.vbox(3)
		copy.size_flags_horizontal = SIZE_EXPAND_FILL
		var heading := I18n.t("Novo projeto  /  8 semanas") if p.is_empty() else summary(w)
		copy.add_child(UIKit.kicker(heading, UIColors.D_ACCENT))
		copy.add_child(UIKit.label(target, "Title", true))
		var rep := I18n.t("Prestígio") if w.is_president() else I18n.t("Reputação")
		copy.add_child(UIKit.label("%s  %d     /     %s  %d" % [rep, roundi(w.user_team().reputation), Season.meter_short(w), roundi(float(w.support.get("v", 0)))], "Small", true))
		h.add_child(copy)
		var id := int(w.champions.get(_target, -1)) if w.is_president() else (-1 if _mode == "base" or _target == "" else int(_target))
		var f := w.fighter(id)
		if f != null:
			h.add_child(FightKit.portrait(w, f, 114, w.user_team().color1))
		else:
			var crest := TeamBadge.new()
			crest.team = w.user_team()
			crest.custom_minimum_size = Vector2(96, 96)
			h.add_child(crest)
		box.add_child(h)
		if not p.is_empty():
			_timeline(box, p)
	, UITokens.S2)
	Art.photo(panel, Art.ARENA if w.is_president() else Art.GYM, Color(.4,.4,.4))
	return panel


static func _timeline(box: VBoxContainer, p: Dictionary) -> void:
	var row := UIKit.hbox(6)
	for week in int(p.duration):
		var color := UIColors.D_LINE
		if week < p.log.size():
			color = UIColors.D_GREEN if int(p.log[week][1]) > 0 else UIColors.D_DIM
		elif week == p.log.size() and not p.has("result"):
			color = UIColors.D_ACCENT
		var tile := ColorRect.new()
		tile.color = color
		tile.mouse_filter = MOUSE_FILTER_IGNORE
		tile.custom_minimum_size.y = 8
		tile.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(tile)
	box.add_child(row)
	box.add_child(UIKit.label(I18n.t("%d de %d · %s    /    Até %s") % [int(p.score), int(Projects.OFFERS[p.mode].goal), I18n.t(Projects.OFFERS[p.mode].unit), GameWorld.fight_date_text(int(p.start) + int(p.duration) - 1, false)], "Small", true))


func _choose(w: GameWorld) -> Control:
	var v := UIKit.card("Card", UITokens.S2)
	v.add_child(UIKit.eyebrow(I18n.t("Estratégia"), UIColors.ACCENT))
	var items := []
	for mode: String in Projects.modes(w):
		var offer: Dictionary = Projects.OFFERS[mode]
		items.append([mode, I18n.t(offer.name), Fmt.money(offer.cost)])
	v.add_child(UIKit.option_grid(items, _mode, _pick_mode, items.size(), false))
	if _mode != "base" and not _targets.is_empty():
		v.add_child(UIKit.button(I18n.t("Trocar categoria" if w.is_president() else "Trocar atleta"), "GhostButton", _open_targets, "swap"))
	v.add_child(UIKit.label(I18n.t(Projects.OFFERS[_mode].rule), "", true))
	_outlook(v, w, {})
	return UIKit.card_panel(v)


func _pick_mode(mode: String) -> void:
	_mode = mode
	refresh()


func _open_targets() -> void:
	var box := UIKit.vbox(8)
	var w := world()
	box.add_child(UIKit.label(I18n.t("Escolha a categoria" if w.is_president() else "Escolha o atleta"), "Section", true))
	var upcoming := Org.upcoming_events(w) if w.is_president() else []
	for key: String in _targets:
		var sub := ""
		if w.is_president():
			var count := 0
			for ev: FightEvent in upcoming:
				if ev.week >= w.week + Projects.LENGTH:
					break
				count += _marked(w, ev, key)
			sub = I18n.t("Lutas marcadas em 8 semanas · %d") % count
		else:
			var f := w.fighter(int(key))
			var b := Camp.bout_of(w, f)
			var date := GameWorld.fight_date_text(b.week, false) if b != null else I18n.t("Sem luta")
			sub = I18n.t("%s · Condição %d") % [date, floori(f.condition)]
		box.add_child(UIKit.menu_row("check" if key == _target else "", _targets[key], sub, _pick_target.bind(key)))
	box.add_child(UIKit.button(I18n.t("Cancelar"), "GhostButton", UIManager.close_modal))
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
	var box := UIKit.vbox(10)
	box.add_child(UIKit.label(_selected_label(w), "Section", true))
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
			detail = I18n.t("%d%% de ocupação · %s") % [fill, I18n.t("No card principal" if main else "Fora do card principal")]
		rows.append([ev, detail])
	var unit := I18n.t(Projects.OFFERS[_mode].unit)
	box.add_child(UIKit.label(I18n.t("Projeção com os cards de hoje · %d %s") % [total, unit], "H3", true))
	box.add_child(UIKit.label(I18n.t("A pesagem e a formação final de cada card podem mudar essa previsão."), "Small", true))
	for row in rows:
		var ev: FightEvent = row[0]
		var date := GameWorld.fight_date_text(ev.week, false, ev.weekday())
		box.add_child(UIKit.menu_row("card", "%s · %s" % [date, ev.name], row[1], _open_card.bind(ev.id)))
	box.add_child(UIKit.button(I18n.t("Fechar"), "GhostButton", UIManager.close_modal))
	UIManager.show_modal(box, true)


func _open_card(id: int) -> void:
	UIManager.close_modal()
	UIManager.push("org_event", {"id":id})


func _outlook(v: VBoxContainer, w: GameWorld, p: Dictionary) -> void:
	if w.is_president():
		var until := w.week + Projects.LENGTH if p.is_empty() else int(p.start) + int(p.duration)
		var events := 0
		var marked := 0
		for ev: FightEvent in Org.upcoming_events(w):
			if ev.week >= until:
				break
			marked += _marked(w, ev, _target)
			events += 1
		v.add_child(UIKit.kv(I18n.t("Eventos no prazo"), str(events)))
		v.add_child(UIKit.kv(I18n.t("Lutas da categoria"), str(marked)))
		if events > 0:
			v.add_child(UIKit.button(I18n.t("Analisar cards"), "GhostButton", _agenda.bind(w, p, until), "card"))
		else:
			v.add_child(UIKit.button(I18n.t("Abrir eventos"), "GhostButton", UIManager.push.bind("events"), "card"))
	elif _mode == "base" or _target == "":
		if _mode != "base":
			v.add_child(UIKit.label(I18n.t("Contrate um atleta antes de investir ou comece pela Base."), "Small", true))
		elif not p.is_empty():
			var names: Array[String] = []
			for id in Projects.recruits(w, p):
				names.append(w.fighter(int(id)).short_name())
			v.add_child(UIKit.label(I18n.t("Elegíveis hoje · %s") % (", ".join(names) if not names.is_empty() else "0"), "Small", true))
		v.add_child(UIKit.button(I18n.t("Buscar no mercado"), "GhostButton", UIManager.push.bind("market"), "search"))
	else:
		var f := w.fighter(int(_target))
		if not w.is_user_fighter(f) or f.retired:
			v.add_child(UIKit.colored(I18n.t("Atleta fora da equipe"), UIColors.ACCENT, "Small", true))
			return
		var b := Camp.bout_of(w, f)
		var out := maxi(f.suspension, maxi(int(f.injury.get("weeks", 0)), int(f.dope.get("left", 0))))
		if out > 0:
			v.add_child(UIKit.colored(I18n.t("Previsão de afastamento · %s") % Health.weeks_text(out), UIColors.ACCENT, "Small", true))
		v.add_child(UIKit.kv(I18n.t("Condição física"), "%d / 100" % floori(f.condition)))
		v.add_child(UIKit.kv(I18n.t("Próxima luta"), GameWorld.fight_date_text(b.week, false) if b != null else I18n.t("Sem data")))
		v.add_child(UIKit.button(I18n.t("Treino do atleta"), "GhostButton", UIManager.push.bind("fighter", {"id":f.id, "tab":"treino"}), "glove"))


func _amount(value: int) -> String:
	return ("-" if value < 0 else "") + I18n.t("US$ %s") % Fmt.thousands(absi(value))


func _budget(w: GameWorld, p: Dictionary) -> Control:
	var v := UIKit.card("Card", UITokens.S2)
	var offer: Dictionary = Projects.OFFERS[_mode]
	var cost := int(p.get("expense", offer.cost))
	var net := int(offer["return"]) - cost
	v.add_child(UIKit.eyebrow(I18n.t("Patrocínio"), UIColors.ACCENT))
	v.add_child(UIKit.kv(I18n.t("Caixa hoje"), Fmt.money(w.user_team().balance)))
	v.add_child(UIKit.kv(I18n.t("Investimento"), _amount(cost)))
	v.add_child(UIKit.kv(I18n.t("Prêmio pela meta"), _amount(offer["return"])))
	v.add_child(UIKit.kv(I18n.t("Saldo se cumprir"), _amount(net), UIColors.GREEN if net >= 0 else UIColors.ACCENT))
	var rep := I18n.t("prestígio") if w.is_president() else I18n.t("reputação")
	var support := Season.meter_name(w).to_lower()
	v.add_child(UIKit.label(I18n.t("Meta cumprida · +%d de %s e +%d de %s. %s") % [int(offer.support), support, int(offer.rep), rep, I18n.t(offer.bonus)], "Small", true))
	var warning := I18n.t("Se falhar, perde o investimento e %d de %s.") % [int(offer.risk), support]
	if _mode in ["preparo", "vitrine"]:
		warning += " " + I18n.t("A saída do atleta encerra o projeto sem prêmio.")
	v.add_child(UIKit.label(warning, "Small", true))
	if p.is_empty():
		var pay := UIKit.button(I18n.t("Investir %s") % _amount(cost), "PrimaryButton", _confirm.bind(w, cost, warning))
		pay.disabled = w.user_team().balance < cost or (_mode != "base" and _target == "")
		v.add_child(pay)
		if w.user_team().balance < cost:
			v.add_child(UIKit.colored(I18n.t("Caixa insuficiente"), UIColors.ACCENT, "Small", true))
		v.add_child(UIKit.label(I18n.t("Um projeto por vez. Após 4 semanas, se a meta estiver pendente, você pode comprar mais 2 semanas ou encerrar com reembolso de 25%."), "Meta", true))
	return UIKit.card_panel(v)


func _confirm(w: GameWorld, cost: int, warning: String) -> void:
	var mode := _mode
	var target := "team" if mode == "base" else _target
	var offer: Dictionary = Projects.OFFERS[mode]
	var body := I18n.t("%s · %s\n%s\n%s") % [_selected_label(w), _amount(cost), I18n.t(offer.rule), warning]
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
	var col := UIKit.vbox(UITokens.S3)
	var v := UIKit.card("Card", UITokens.S2)
	if Projects.review_open(p):
		v.add_child(UIKit.eyebrow(I18n.t("Revisão aberta"), UIColors.ACCENT))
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
		v.add_child(UIKit.label(hint, "Small", true))
		var cost := Projects.extra_cost(p)
		var extra := UIKit.button(I18n.t("Mais 2 semanas · %s") % _amount(cost), "PrimaryButton", _review.bind(p, "extra"))
		extra.disabled = w.user_team().balance < cost or not enough_time
		v.add_child(extra)
		v.add_child(UIKit.button(I18n.t("Manter o prazo"), "GhostButton", _review.bind(p, "keep")))
		v.add_child(UIKit.button(I18n.t("Encerrar e receber %s") % _amount(Projects.refund(p)), "GhostButton" if enough_time else "PrimaryButton", _review.bind(p, "stop")))
	else:
		v.add_child(UIKit.eyebrow(I18n.t("Plano em curso"), UIColors.ACCENT))
		if int(p.score) >= int(Projects.OFFERS[_mode].goal):
			v.add_child(UIKit.colored(I18n.t("Mantenha as promessas até o fim." if _mode == "base" else "Meta alcançada. O prêmio sai ao fim do prazo."), UIColors.GREEN, "Small", true))
		elif p.review != "":
			v.add_child(UIKit.label(I18n.t("Prazo ampliado em 2 semanas." if p.review == "extra" else "Prazo original mantido."), "Small", true))
		else:
			v.add_child(UIKit.label(I18n.t("Revisão a partir de %s") % GameWorld.week_short(int(p.start) + Projects.REVIEW), "Small", true))
	v.add_child(UIKit.label(I18n.t(Projects.OFFERS[_mode].rule), "Small", true))
	_outlook(v, w, p)
	col.add_child(UIKit.card_panel(v))
	col.add_child(_budget(w, p))
	return col


func _review(p: Dictionary, choice: String) -> void:
	var text := I18n.t("Você mantém a meta e o prazo atual.")
	if choice == "extra":
		text = I18n.t("Pague %s agora. O prazo aumenta em 2 semanas e o prêmio permanece igual.") % _amount(Projects.extra_cost(p))
	elif choice == "stop":
		text = I18n.t("Recupere %s sem perda de apoio. O projeto termina agora e você abre mão do prêmio.") % _amount(Projects.refund(p))
	text += " " + I18n.t("A decisão é definitiva.")
	UIManager.confirm(I18n.t("Confirmar revisão?"), text, I18n.t("Confirmar"), func():
		_save(Projects.review(world(), choice), I18n.t("Revisão concluída")))


func _journal(p: Dictionary) -> Control:
	var v := UIKit.card("Card", UITokens.S3)
	v.add_child(UIKit.eyebrow(I18n.t("Boletim semanal"), UIColors.ACCENT))
	if p.log.is_empty():
		v.add_child(UIKit.label(I18n.t("O primeiro balanço chega ao fechar a semana."), "Small", true))
	for i in range(p.log.size() - 1, -1, -1):
		var entry: Array = p.log[i]
		var h := UIKit.hbox(10)
		var val := int(entry[1])
		h.add_child(UIKit.badge(Fmt.signed(val) if val != 0 else "–", UIColors.GREEN if val > 0 else UIColors.MUTED, 18, 42))
		var info := UIKit.vbox(1)
		info.size_flags_horizontal = SIZE_EXPAND_FILL
		info.add_child(UIKit.label(GameWorld.week_short(int(entry[0])), "Meta"))
		info.add_child(UIKit.label(String(entry[2]), "Small", true))
		h.add_child(info)
		v.add_child(h)
	return UIKit.card_panel(v)


func _history(w: GameWorld) -> Control:
	var v := UIKit.card("Card", UITokens.S1)
	v.add_child(UIKit.eyebrow(I18n.t("Projetos recentes"), UIColors.ACCENT))
	for p: Dictionary in Projects.history(w):
		var net := int(p.income) - int(p.expense)
		v.add_child(UIKit.menu_row("archive", "%s · %s" % [Projects.title(p), p.label], "%s · %s" % [Projects.result_text(p), _amount(net)], _open_report.bind(p)))
	return UIKit.card_panel(v)


func _open_report(p: Dictionary) -> void:
	var box := UIKit.vbox(12)
	box.add_child(UIKit.label("%s · %s" % [Projects.title(p), p.label], "Section", true))
	box.add_child(UIKit.label("%s · %s" % [Projects.result_text(p), GameWorld.week_short(int(p.end))], "H3", true))
	box.add_child(UIKit.label(I18n.t("%d de %d · %s") % [int(p.score), int(Projects.OFFERS[p.mode].goal), I18n.t(Projects.OFFERS[p.mode].unit)], "Small", true))
	box.add_child(UIKit.kv(I18n.t("Investimento"), _amount(p.expense)))
	box.add_child(UIKit.kv(I18n.t("Recebido"), _amount(p.income)))
	box.add_child(UIKit.kv(Season.meter_name(world()), Fmt.dec(float(p.support), 1)))
	box.add_child(UIKit.kv(I18n.t("Prestígio" if world().is_president() else "Reputação"), Fmt.dec(float(p.rep), 1)))
	box.add_child(_journal(p))
	box.add_child(UIKit.button(I18n.t("Fechar"), "GhostButton", UIManager.close_modal))
	UIManager.show_modal(box, true)
