extends BaseScreen
## Academia: o salão onde a equipe treina, os treinos da semana, a comissão, as obras e o caixa. A tela mostra o que
## está valendo, uma linha por assunto; o que se decide abre numa folha.
const Hall := preload("res://scripts/ui/components/gym_hall.gd")
const CashBoard := preload("res://scripts/ui/cash_board.gd")
const CoachUI := preload("res://scripts/ui/coaching_ui.gd")
const Coach := preload("res://scripts/systems/coaching.gd")
var _tab := "casa"


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = I18n.t("Academia")
	max_content_width = 1600.0
	_tab = String(p.get("tab", "casa"))


func _select(key: String) -> void:
	_tab = key
	params["tab"] = key
	set_meta(&"scroll_y", 0)
	refresh()
	scroll().scroll_vertical = 0


func refresh() -> void:
	var w := world()
	var t := w.user_team()
	screen_subtitle = t.name
	UIManager.refresh_chrome()
	var c := reset()
	c.add_theme_constant_override(&"separation", UITokens.S4)
	sections([["casa", I18n.t("Salão")], ["treino", I18n.t("Treino")],
		["staff", I18n.t("Comissão")], ["sede", I18n.t("Sede")], ["fin", I18n.t("Caixa")]], _tab, func(k: String):
			_tab = k
			params["tab"] = k
			set_meta(&"scroll_y", 0)
			refresh())
	match _tab:
		"treino":
			var mine := w.user_fighters()
			var page := beside(CoachUI.sized_poster(w, mine[0]) if UILayout.side_by_side() and not mine.is_empty() else null, 0.72)
			CoachUI.training(w, page, _select, look)
		"staff":
			var corner := CoachUI.crew_poster(w)
			if corner != null:
				corner.custom_minimum_size.y = clampf(UILayout.viewport.y * (0.62 if UILayout.side_by_side() else 0.34), 300.0, 620.0)
			CoachUI.staff(w, beside(corner, 0.9), _select)
		"sede":
			_building(w, t)
		"fin":
			_finances(w, t)
		_:
			_home(w, t)
			TutorialKit.tip(self, "gym")


# --- Salão -------------------------------------------------------------------------------

func _home(w: GameWorld, t: Team) -> void:
	var hall := Hall.new()
	hall.name = "GymHall"
	hall.setup(w, _select)
	var page := beside(hall, 1.35)
	for key in ["talk", "spar"]:
		if params.has(key):
			var target := int(params[key])
			params.erase(key)
			hall.visit.call_deferred(key, target)
	page.add_child(PaperStrip.make(t.name, ["%s · %s" % [t.city, DataDB.nation_name(t.nation)], ""],
		[Fmt.plural(Career.students(w), "aluno", "alunos"), "", I18n.t("Reputação %d") % roundi(t.reputation)]))
	var net := Career.weekly_net(w)
	var deals := Business.offers(w).size()
	var who := Assistant.who(w)
	page.add_child(HubKit.index([
		_work_line(t),
		ProgrammeLine.make(I18n.t("Contas da semana"), ("+" if net > 0.0 else "") + Fmt.money(net), _select.bind("fin"), _money_tint(net)),
		ProgrammeLine.make(I18n.t("Negócios"), Fmt.plural(deals, "proposta", "propostas") if deals > 0 else "", UIManager.push.bind("business"), UIColors.TEXT if deals > 0 else Color(0, 0, 0, 0)),
		ProgrammeLine.make(I18n.t("Assistente"), String(who["name"]) if not who.is_empty() else I18n.t("Contratar"), UIManager.push.bind("assistant")),
		ProgrammeLine.make(I18n.t("Logo da academia"), I18n.t("Refazer"), UIManager.push.bind("gym_logo"))]))


static func _money_tint(v: float) -> Color:
	return UIColors.GREEN if v > 0.0 else (UIColors.RED if v < 0.0 else Color(0, 0, 0, 0))


## A obra em andamento, enquanto houver.
func _work_line(t: Team) -> Control:
	if t.works.is_empty():
		return null
	return ProgrammeLine.make(Facilities.part_name(String(t.works.key)), I18n.t("Obra, %d sem.") % int(t.works.left), _select.bind("sede"), UIColors.GOLD)


# --- Sede --------------------------------------------------------------------------------

## A maquete e as oito partes da casa: cada linha diz como a parte está; a obra mora na folha.
func _building(w: GameWorld, t: Team) -> void:
	var head := UIKit.vbox(0)
	var gv := GymView.new()
	gv.team = t
	gv.custom_minimum_size.y = clampf(UILayout.viewport.y * (0.42 if UILayout.side_by_side() else 0.24), 230.0, 440.0)
	head.add_child(gv)
	var works := I18n.t("Nenhuma obra")
	if not t.works.is_empty():
		works = I18n.t("Obra pronta em %s") % GameWorld.week_short(w.week + int(t.works.left))
	head.add_child(PaperStrip.make(Facilities.tier_name(t), [I18n.t("Estrutura"), "%d/%d" % [Facilities.total(t), Facilities.MAX_TOTAL]],
		[works, "", I18n.t("%s por semana") % Fmt.money(-Facilities.upkeep(t)) if Facilities.upkeep(t) > 0.0 else ""]))
	var page := beside(head, 1.0)
	var parts := UIKit.vbox(0)
	for key: String in Facilities.KEYS:
		var at := Facilities.level_name(key, Facilities.level(t, key))
		var busy := String(t.works.get("key", "")) == key
		parts.add_child(ProgrammeLine.make(Facilities.part_name(key), I18n.t("Obra, %d sem.") % int(t.works.left) if busy else at, _part.bind(w, t, key), UIColors.GOLD if busy else Color(0, 0, 0, 0)))
	page.add_child(parts)
	var house := UIKit.vbox(0)
	house.add_child(ProgrammeLine.make(I18n.t("Especialidade"), Facilities.spec_name(Facilities.spec(t)), _spec.bind(w, t)))
	house.add_child(ProgrammeLine.make(I18n.t("Programa antidoping"), I18n.t("Ligado") if t.dope_prog else I18n.t("Desligado"), _dope.bind(w, t)))
	page.add_child(house)


## Uma parte da casa: o que ela faz hoje e a próxima obra, com preço, prazo e o que muda.
func _part(w: GameWorld, t: Team, key: String) -> void:
	var lv := Facilities.level(t, key)
	var v := UIKit.vbox(UITokens.S3)
	v.custom_minimum_size.x = 560
	v.add_child(UIKit.label(Facilities.part_name(key), "Title"))
	var now := UIKit.vbox(0)
	now.add_child(UIKit.label(Facilities.level_name(key, lv), "H3"))
	now.add_child(UIKit.label(Facilities.effect_text(t, key), "", true))
	v.add_child(now)
	if String(t.works.get("key", "")) == key:
		var total := Facilities.weeks(key, int(t.works.to))
		v.add_child(UIKit.section_header(Facilities.level_name(key, int(t.works.to))))
		v.add_child(UIKit.meter(float(total - int(t.works.left)) / maxf(1.0, total) * 100.0))
		v.add_child(UIKit.label(I18n.t("Entrega em %s") % GameWorld.week_short(w.week + int(t.works.left)), "", true))
	elif lv < Facilities.MAX:
		var nxt := lv + 1
		var more := Facilities.upkeep_of(key, nxt) - Facilities.upkeep_of(key, lv)
		v.add_child(UIKit.section_header(Facilities.level_name(key, nxt)))
		v.add_child(UIKit.label(Facilities.upgrade_text(key, nxt), "", true))
		v.add_child(DuelSheet.facts([
			[I18n.t("Preço"), Fmt.money(Facilities.cost(key, nxt))],
			[I18n.t("Prazo"), Fmt.plural(Facilities.weeks(key, nxt), "semana", "semanas")],
			[I18n.t("Manutenção"), I18n.t("+%s por semana") % Fmt.money(more)]]))
		var why := Facilities.block_reason(w, key)
		if why != "":
			v.add_child(DuelSheet.warn(why))
		var go := UIKit.button(I18n.t("Começar a obra"), "PrimaryButton", func():
			UIManager.close_modal()
			var err := Facilities.start(w, key)
			if err != "":
				UIManager.toast(err, UIColors.RED)
			else:
				Sfx.play("sign", -6.0)
				UIManager.toast(I18n.t("Obra começou: %s.") % Facilities.level_name(key, nxt).to_lower(), UIColors.GREEN)
				GameManager.save_now()
			refresh())
		go.disabled = why != ""
		v.add_child(go)
	UIManager.show_modal(v, true)


## O que a academia ensina melhor. A primeira escolha é de graça; mudar depois custa e leva semanas.
func _spec(w: GameWorld, t: Team) -> void:
	var v := UIKit.vbox(UITokens.S2)
	v.custom_minimum_size.x = 560
	v.add_child(UIKit.label(I18n.t("Especialidade da casa"), "Title"))
	var left := Facilities.spec_settling(t)
	if left > 0:
		v.add_child(DuelSheet.warn(I18n.t("Pegando o jeito: rende metade por mais %s.") % Fmt.plural(left, "semana", "semanas")))
	var items: Array = []
	for k: String in Facilities.SPEC_ORDER:
		items.append([k, Facilities.spec_name(k), String(Facilities.SPECS[k]["help"])])
	v.add_child(UIKit.option_grid(items, Facilities.spec(t), _teach.bind(w, t), 1))
	var parts: PackedStringArray = []
	for g: Array in [["st", "trocação"], ["wr", "wrestling"], ["jj", "jiu-jítsu"], ["ph", "físico"]]:
		var k2 := Facilities.spec_k(t, String(g[0]))
		if absf(k2 - 1.0) >= 0.01:
			parts.append("%s %+d%%" % [I18n.t(String(g[1])), roundi((k2 - 1.0) * 100.0)])
	if not parts.is_empty():
		v.add_child(UIKit.label(I18n.t("Hoje no treino: %s.") % ", ".join(parts), "Small", true))
	UIManager.show_modal(v, true)


func _teach(key: String, w: GameWorld, t: Team) -> void:
	if key == Facilities.spec(t):
		return
	UIManager.close_modal()
	var go := func():
		var err := Facilities.set_spec(w, key)
		if err != "":
			UIManager.toast(err, UIColors.RED)
		else:
			Sfx.play("sign", -6.0)
			UIManager.toast(I18n.t("A casa agora é %s.") % Facilities.spec_name(key).to_lower(), UIColors.GREEN)
			GameManager.save_now()
		refresh()
	if not t.facilities.has("_spec_left"):
		go.call()
		return
	UIManager.confirm(I18n.t("Mudar para %s?") % Facilities.spec_name(key).to_lower(), I18n.t("Custa %s e a casa leva %s para pegar o jeito novo.") % [Fmt.money(Facilities.SPEC_COST), Fmt.plural(Facilities.SPEC_WEEKS, "semana", "semanas")], I18n.t("Mudar"), go)


func _dope(w: GameWorld, t: Team) -> void:
	var v := UIKit.vbox(UITokens.S3)
	v.custom_minimum_size.x = 560
	v.add_child(UIKit.label(I18n.t("Programa antidoping"), "Title"))
	v.add_child(UIKit.label(I18n.t("Suplementos testados e exames de rotina: menos casos positivos e mais chance de provar contaminação."), "", true))
	v.add_child(DuelSheet.facts([[I18n.t("Custo por semana"), Fmt.money(Doping.PROGRAM_COST * maxi(1, w.user_fighters().size()))]]))
	v.add_child(UIKit.button(I18n.t("Desligar") if t.dope_prog else I18n.t("Ligar"), "GhostButton" if t.dope_prog else "InkButton", func():
		t.dope_prog = not t.dope_prog
		GameManager.save_now()
		UIManager.close_modal()
		refresh()))
	UIManager.show_modal(v, true)


# --- Caixa -------------------------------------------------------------------------------

func _finances(w: GameWorld, t: Team) -> void:
	var board := CashBoard.new()
	board.setup(w)
	var page := beside(board, 1.0)
	var net := Career.weekly_net(w)
	var fixed := UIKit.vbox(0)
	fixed.add_child(UIKit.section_header(I18n.t("Toda semana")))
	var facts: Array = []
	for it: Array in [
			[I18n.t("Mensalidades de %s") % Fmt.plural(Career.students(w), "aluno", "alunos"), Career.tuition(w)],
			[I18n.t("Mensalidades dos atletas"), Career.athlete_fees(w)],
			[I18n.t("Comissão nos patrocínios"), Career.sponsor_commission(w)],
			[I18n.t("Comissão nas publis"), Career.publi_commission(w)],
			[I18n.t("Patrocínio do comércio local"), Season.sponsor(w)],
			[I18n.t("Patrocínio: %s") % String(Business.sponsor(w).get("name", "")), Business.sponsor_weekly(w)],
			[I18n.t("Turmas, %s") % Fmt.plural(Business.total_class_students(w), "aluno", "alunos"), Business.classes_fees(w)],
			[I18n.t("Vendas da loja"), Business.store_income(w)],
			[I18n.t("Aluguel e despesas"), -(Career.upkeep(w) - Facilities.upkeep(t))],
			[I18n.t("Manutenção da estrutura"), -Facilities.upkeep(t)],
			[I18n.t("Salários da comissão"), -t.weekly_wages()],
			[I18n.t("Programa antidoping"), -Doping.program_cost(w)],
			[I18n.t("Professores das turmas"), -Business.classes_wages(w)]]:
		var val := float(it[1])
		if absf(val) >= 1.0:
			facts.append([it[0], ("+" if val > 0.0 else "") + Fmt.money(val), UIColors.GREEN if val > 0.0 else UIColors.TEXT])
	facts.append([I18n.t("Fica na casa"), ("+" if net > 0.0 else "") + Fmt.money(net), UIColors.GREEN if net >= 0.0 else UIColors.RED])
	fixed.add_child(DuelSheet.facts(facts))
	page.add_child(fixed)
	var want := Career.student_demand(w)
	var room := Career.student_capacity(w)
	if want > room:
		page.add_child(DuelSheet.warn(I18n.t("%d querem treinar aqui e a casa atende %d. Falta comissão.") % [want, room]))
	elif room - want >= 40 and net < 0.0 and not t.staff.is_empty():
		page.add_child(DuelSheet.warn(I18n.t("A casa atende %d e só %d querem treinar aqui. Sobra comissão.") % [room, want]))
	if t.balance < 0.0:
		var lim := Career.debt_limit(w)
		page.add_child(DuelSheet.warn(I18n.t("No vermelho, o caixa paga juros toda semana. Com mais de %s de dívida, os salários atrasam e a comissão começa a sair.") % Fmt.money(lim), UIColors.RED if -t.balance >= lim * 0.6 else UIColors.ORANGE))
	var deals := Business.offers(w).size()
	page.add_child(HubKit.index([
		ProgrammeLine.make(I18n.t("Extrato"), "", func(): UIManager.open_sheet(func() -> Control:
			var v := UIKit.vbox(UITokens.S3)
			v.add_child(UIKit.label(I18n.t("Extrato"), "Section"))
			v.add_child(CashBoard.ledger(t))
			return v)),
		ProgrammeLine.make(I18n.t("Negócios"), Fmt.plural(deals, "proposta", "propostas") if deals > 0 else "", UIManager.push.bind("business"), UIColors.TEXT if deals > 0 else Color(0, 0, 0, 0))]))
