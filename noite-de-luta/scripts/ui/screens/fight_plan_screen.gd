extends BaseScreen
## Noite da luta: o cartaz, o que o técnico viu e, em linhas, os ajustes de última hora (plano, córner, alvos,
## pesagem). Lutar é a ação; assistir e simular são as saídas.

const Board := preload("res://scripts/ui/components/corner_board.gd")
const TargetStudy := preload("res://scripts/ui/components/target_study.gd")
const Corner := preload("res://scripts/systems/athlete_corner.gd")
const ScaleKit = preload("res://scripts/ui/scale_kit.gd")

static var plans: Dictionary = {} # luta e adversário dentro da carreira aberta

var _plan: Dictionary = {}
var _plan_key := ""
var _side := 0


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = "Noite de luta"
	show_nav = false


func refresh() -> void:
	var w := world()
	var b := w.bout(int(params["bout"]))
	var c := reset()
	if b == null or b.status != "marcada":
		c.add_child(UIKit.state_block("empty", "Esta luta já aconteceu"))
		return
	_side = 0 if w.is_user_fighter(w.fighter(b.a)) else 1
	var me := w.fighter(b.a if _side == 0 else b.b)
	var opp := w.fighter(b.b if _side == 0 else b.a)
	if _plan.is_empty():
		_plan_key = "%d/%d/%d/%d" % [w.get_instance_id(), b.id, me.id, opp.id]
		_plan = plans.get(_plan_key, Corner.opening(w, me, opp, b)).duplicate()
	var ev := w.event(b.event_id)
	var lines: Array = [
		ProgrammeLine.make(I18n.t("Plano de luta"), _plan_word(w, opp), _edit_plan.bind(w, b, me, opp)),
		_named(ProgrammeLine.make(I18n.t("Roteiro do córner"), "", _board.bind(w, b)), "Comandar")]
	var targets := FightStudy.targets(w, opp)
	if not targets.is_empty():
		lines.append(ProgrammeLine.make(I18n.t("Onde %s apanha") % opp.short_name(), _weak_spot(targets), TargetStudy.open.bind(opp, targets, _plan, func():
			_keep()
			refresh())))
	lines.append(ProgrammeLine.make(I18n.t("Pesagem"), I18n.t("Falar na encarada") if ScaleKit.Desk.eligible(w, b) else "", ScaleKit.show.bind(w, b, refresh)))
	if SemanaKit.tem(w, b):
		lines.append(SemanaKit.line(w, b, refresh))
	lines.append(ProgrammeLine.make(I18n.t("Como os dois chegam"), "", _arrival.bind(w, b, me, opp)))
	lines.append(DuelSheet.compare_line(w, me, opp, b))
	lines.append(ProgrammeLine.make(I18n.t("Salvar o cartaz"), "", func():
		Moment.save(func() -> Control: return Moment.fight_poster(w, b), "cartaz-" + ev.name)))
	HubKit.arrange(c, [
		[HubKit.LOOK, HubKit.sized(FightPoster.of_bout(w, b, ev).meet(), true)],
		[HubKit.ACT, _coach(w, me, opp)],
		[HubKit.ACT, HubKit.index(lines)]])
	_foot(w, b)


func _keep() -> void:
	plans[_plan_key] = _plan.duplicate()


static func _named(line: Control, key: String) -> Control:
	line.name = key
	return line


## Quem fala é o técnico de trocação da casa; sem ele, o recado vem sem rosto.
func _coach(w: GameWorld, me: Fighter, opp: Fighter) -> Control:
	var row := UIKit.hbox(UITokens.S2)
	var team := w.team(me.team_id)
	var who := team.staff_of("striking") if team != null else {}
	if not who.is_empty():
		row.add_child(FightKit.staff_portrait(who, 92, UIColors.MUTED))
	var words := UIKit.vbox(2)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if not who.is_empty():
		var n := UIKit.label(String(who.name), "Small")
		n.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		words.add_child(n)
	words.add_child(PressKit.quote(PlanEditor.coach_read(me, opp), ""))
	row.add_child(words)
	return row


## Quantas brechas do adversário o plano de agora explora.
func _plan_word(w: GameWorld, opp: Fighter) -> String:
	var tells := _tells(w, opp)
	if tells.is_empty():
		return I18n.t(FightPlan.label_of("postura", int(_plan["postura"])))
	var hit := tells.filter(func(id: String) -> bool: return FightTells.answered(id, _plan)).size()
	return I18n.t("explora %d de %d brechas") % [hit, tells.size()]


func _tells(w: GameWorld, opp: Fighter) -> Array:
	var all := FightTells.of(opp)
	return all.slice(0, mini(FightTells.known(w), all.size()))


static func _weak_spot(report: Dictionary) -> String:
	var top := 0
	for i in 3:
		if int(report.hits[i]) > int(report.hits[top]):
			top = i
	return "%s %d%%" % [I18n.t(FightPlan.label_of("alvo", top + 1)), roundi(int(report.hits[top]) * 100.0 / maxf(1.0, float(report.total)))]


func _board(w: GameWorld, b: Bout) -> void:
	Board.new().open([w.fighter(b.a), w.fighter(b.b)], b.rounds, func(_i: int, draft: Dictionary):
		_keep()
		UIManager.replace("fight", {"bout": b.id, "book": draft, "plan": _plan.duplicate(),
			"return_to_card": bool(params.get("return_to_card", false))}), _side)


## O plano do primeiro round numa folha: as brechas do adversário no alto acendem quando o plano as explora.
func _edit_plan(w: GameWorld, b: Bout, me: Fighter, opp: Fighter) -> void:
	var v := UIKit.vbox(UITokens.S3)
	v.custom_minimum_size.x = 560
	v.add_child(UIKit.section_header(I18n.t("Plano de luta"), I18n.t("Usar o do técnico"), func():
		_plan = FightTells.coach_plan(w, me, opp, b)
		_keep()
		UIManager.close_modal()
		refresh()
		_edit_plan(w, b, me, opp)))
	var marks: Array = []
	var tells := _tells(w, opp)
	for id: String in tells:
		var row := ProgrammeLine.say(FightTells.name_of(id), "", Callable(), FightTells.hint_of(id))
		marks.append([id, row])
		v.add_child(row)
	var more := FightTells.of(opp).size() - tells.size()
	if more > 0:
		v.add_child(UIKit.label(I18n.t("Um olheiro melhor veria mais %s.") % Fmt.plural(more, "brecha", "brechas"), "Small", true))
	var paint := func():
		for m: Array in marks:
			var line: ProgrammeLine = m[1]
			var ok := FightTells.answered(String(m[0]), _plan)
			line.value = I18n.t("explorada") if ok else I18n.t("em aberto")
			line.tint = UIColors.GREEN if ok else UIColors.MUTED
			line.queue_redraw()
	v.add_child(PlanEditor.build(_plan, func():
		_keep()
		paint.call(), false))
	paint.call()
	v.add_child(UIKit.button(I18n.t("Pronto"), "InkButton", func():
		UIManager.close_modal()
		refresh()))
	UIManager.show_modal(v, true)


## A balança e o camp de cada um.
func _arrival(w: GameWorld, b: Bout, me: Fighter, opp: Fighter) -> void:
	var wi := Career.weigh_in(w, b)
	var v := UIKit.vbox(UITokens.S2)
	v.custom_minimum_size.x = 560
	v.add_child(UIKit.label(I18n.t("Como os dois chegam"), "Title"))
	var rules := Promotions.rules_for_bout(w, b)
	var limit := WeightPlan.scale_limit(b, rules)
	var strict := bool(wi.get("strict", WeightPlan.strict_limit(b, rules)))
	v.add_child(UIKit.label("Limite de %s" % (Fmt.kg(limit) + ", sem tolerância" if strict else Fmt.kg(limit)), "Small"))
	var camps: Array = wi.get("camp", [])
	for i in 2:
		var f := w.fighter(b.a if i == 0 else b.b)
		var missed: bool = (wi["missed"] as Array).has(f.id)
		var cut := float((wi["cut"] as Array)[i])
		v.add_child(UIKit.label(f.short_name(), "Section"))
		var list: Array = [[I18n.t("Balança"), "%s · %s" % [Fmt.kg(float((wi["kg"] as Array)[i])), I18n.t("não bateu") if missed else I18n.t("no peso")], UIColors.RED if missed else UIColors.TEXT]]
		if missed:
			list.append([I18n.t("Multa"), I18n.t("peso combinado, sem multa") if wi.missed.size() == 2 else I18n.t("20% da bolsa de entrada"), UIColors.RED])
		if wi.get("night_kg", []).size() == 2:
			list.append([I18n.t("Na hora da luta"), I18n.t("cerca de %s") % Fmt.kg(float(wi.night_kg[i]))])
		if cut > 0.11:
			list.append([I18n.t("Corte de peso"), "%d%%" % roundi(cut * 100.0), UIColors.ORANGE])
		if f.condition < 90.0 and i == _side:
			list.append([I18n.t("Condição física"), "%d%%" % int(f.condition), UIColors.ORANGE if f.condition < 75.0 else UIColors.TEXT])
		if camps.size() >= 2:
			var cd: Dictionary = camps[i]
			var pts := float(cd.get("pts", 0.0))
			var focus := String(cd.get("focus", "plano"))
			list.append([I18n.t("Camp"), "%s · %s" % [I18n.t(Camp.label(pts)), I18n.t(String(Camp.FOCUS[focus]["name"]) if Camp.FOCUS.has(focus) else focus).to_lower()], UIColors.GREEN if pts >= 65.0 else (UIColors.ORANGE if pts < 45.0 else UIColors.TEXT)])
		v.add_child(DuelSheet.facts(list))
		var notes: Array = []
		if wi.get("journey", []).size() == 2:
			notes.append(FightJourney.summary(wi.journey[i]))
		if i == _side:
			if cut > 0.11:
				notes.append(I18n.t("Chega com menos fôlego e queixo. Um nutricionista ajuda."))
			if camps.size() >= 2:
				var cd: Dictionary = camps[i]
				notes.append(", ".join(Camp.gain_lines(Camp.mods_for(float(cd.get("pts", 0.0)), String(cd.get("focus", "plano")), me, opp, b, bool(cd.get("spar", false))))))
			var mood := Morale.fight_mods(me)
			if not mood.is_empty():
				notes.append("%s: %s" % [I18n.t(Morale.label(me)), ", ".join(Camp.gain_lines(mood))])
		for text: String in notes:
			if text != "":
				v.add_child(UIKit.label(text, "Small", true))
	UIManager.show_modal(v, true)


func _foot(w: GameWorld, b: Bout) -> void:
	var back := bool(params.get("return_to_card", false))
	var watch := func():
		_keep()
		UIManager.replace("fight", {"bout": b.id, "plan": _plan.duplicate(), "return_to_card": back})
	var list: Array = [[I18n.t("Simular"), "GhostButton", func():
		_keep()
		var e := Career.engine_for(w, b, true)
		e.set_plan(_side, _plan)
		var res := e.run_all()
		Career.resolve(w, b, res, e)
		FightScreen.keep_log(b, e)
		GameManager.save_now()
		UIManager.replace("fight", {"bout": b.id, "fresh": true, "return_to_card": back})]]
	# Sem os bonecos (aparelho fraco) não há comandos diretos: assistir vira a ação da tela.
	if AppSettings.no_rigs:
		list.append([I18n.t("Assistir"), "PrimaryButton", watch])
	else:
		list.append([I18n.t("Assistir"), "InkButton", watch])
		list.append([I18n.t("Lutar"), "PrimaryButton", func():
			_keep()
			UIManager.replace("fight", {"bout": b.id, "control": _side, "plan": _plan.duplicate(), "return_to_card": back})])
	DuelSheet.answers(footer(), list)
