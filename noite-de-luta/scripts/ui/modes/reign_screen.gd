extends "res://scripts/ui/modes/mode_screen.gd"
## Reinado: o campeão no cartaz, três desafiantes na folha ao lado, cada um com a data dele. Lutar cedo demais é entrar
## com o corpo da última luta.
const Reign := preload("res://scripts/systems/reign_run.gd")
const Night := preload("res://scripts/systems/fight_night.gd")

var _run: Reign
var _pick := 0
## Montagem: organização, categoria e quem começa com o cinturão.
var _org := "ufc"
var _division := "M70"
var _champ: Fighter
## A defesa que acabou de acontecer.
var _just := false


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = I18n.t("Reinado")


func _ready_to_play() -> void:
	if params.has("run"):
		_run = params.run
		params.erase("run")
		_keep()
		_just = true
	else:
		_run = Reign.restore()


func _finished(w: GameWorld) -> void:
	var held := _run.record(w)
	_just = true
	_pick = 0
	_keep()
	Sfx.play("title" if held else "lose", -4.0)


func _keep() -> void:
	if not _run.save():
		UIManager.toast(I18n.t("Não foi possível salvar o reinado."))


func refresh() -> void:
	var c := reset()
	if not _loaded:
		return
	if _run == null:
		_front(c)
	elif _run.state.over != "":
		_ending(c)
	else:
		_throne(c)


func _tall(poster: Control, wide: float, upright: float) -> Control:
	poster.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	poster.custom_minimum_size.y = clampf(UILayout.viewport.y * wide, 320.0, 760.0) if HubKit.wide() else clampf(UILayout.viewport.y * upright, 440.0, 660.0)
	return poster


# --- Começo --------------------------------------------------------------------------------------

func _holder() -> Fighter:
	if _champ != null and _champ.division == _division:
		return _champ
	var f := Roster.champion(_org, _division)
	if f != null:
		return f
	var list := Roster.fighters(_org, _division)
	return list[0] if not list.is_empty() else null


func _front(c: VBoxContainer) -> void:
	var f := _holder()
	var poster := AthletePoster.of_prize(Roster.world(), f, I18n.t("Campeão" if f.sex == "m" else "Campeã"), "%s · %s" % [Roster.org_name(_org), Matchmaker.division_short(_division)])
	var rows := OptionList.new()
	rows.add(OptionRow.go(I18n.t("Peso"), _open_weights, "", Matchmaker.division_short(_division)))
	rows.add(OptionRow.go(I18n.t("Organização"), _open_orgs, "", Roster.org_name(_org)))
	rows.add(OptionRow.go(I18n.t("Campeão" if f.sex == "m" else "Campeã"), _choose, "", f.short_name()))
	HubKit.arrange(c, [[HubKit.LOOK, _tall(poster, 0.68, 0.46)], [HubKit.ACT, rows], [HubKit.ACT, _record_book(_division, {})]])
	_answer([[I18n.t("Começar reinado"), "PrimaryButton", _begin.bind(f)]])


func _open_weights() -> void:
	PickSheet.divisions("", _division, func(div: String):
		_division = div
		_champ = null
		if Roster.fighters(_org, div).size() < 4:
			_org = "ufc"
		refresh())


func _open_orgs() -> void:
	var items := []
	for code: String in Roster.orgs(_division):
		if code != Roster.FREE and Roster.fighters(code, _division).size() >= 6:
			items.append([code, Roster.org_name(code)])
	PickSheet.open("Organização", items, _org, func(code: String):
		_org = code
		_champ = null
		refresh())


func _begin(f: Fighter) -> void:
	_run = Reign.create(f, _org, randi())
	_keep()
	_just = false
	_pick = 0
	Sfx.play("sign", -4.0)
	refresh()
	scroll().scroll_vertical = 0


func _choose() -> void:
	UIManager.push("fighter_pick", {"solo": true, "division": _division, "title": I18n.t("Reinado"), "action": I18n.t("Entregar o cinturão"), "done": func(f: Fighter):
		_champ = f
		_division = f.division
		var home := Roster.org_of(f)
		_org = home if home != Roster.FREE and Roster.fighters(home, _division).size() >= 6 else "ufc"
		UIManager.back()})


## Os maiores reinados da categoria. O desta corrida leva o traço.
func _record_book(div: String, mine: Dictionary) -> Control:
	var rows := Reign.longest(div, 8 if HubKit.wide() else 6)
	if rows.is_empty():
		return null
	var lines := []
	var places := []
	var at := -1
	for i in rows.size():
		var row: Dictionary = rows[i]
		# Empatados dividem a posição.
		places.append(places[i - 1] if i > 0 and int(rows[i - 1].defs) == int(row.defs) else i + 1)
		lines.append([row.name, str(int(row.from[0])), str(int(row.defs))])
		if row.mine and not mine.is_empty() and row.from == mine.from and row.defs == mine.defs and row.name == mine.name:
			at = i
	return PaperSheet.of(PaperTable.make(I18n.t("Maiores reinados"), [I18n.t("Desde"), I18n.t("Defesas")], lines).places(places).marks(at))


# --- Entre uma defesa e outra --------------------------------------------------------------------

func _throne(c: VBoxContainer) -> void:
	var cast := _run.gallery()
	var world: GameWorld = cast[0]
	var people: Array = cast[1]
	var offers: Array = _run.state.offers
	_pick = clampi(_pick, 0, offers.size() - 1)
	var foe: Fighter = people[1 + _pick]
	var offer: Dictionary = offers[_pick]
	var day := _run.date(int(offer.weeks))
	var w := _run.card_for(_pick)
	var ev: FightEvent = w.events.values()[0]
	var poster := FightPoster.of_pair(world, people[0], foe, I18n.t("%dª defesa") % (int(_run.state.defs) + 1), I18n.t("Cinturão") + " · " + Matchmaker.division_short(_run.state.div), OrgLook.of_event(w, ev))
	poster.date = Fmt.month_year(day.month, day.year)
	poster.place = I18n.t(ev.city)
	poster.open(Compare.open.bind([people[0], foe]))
	var line := UIKit.vbox(0)
	line.add_child(UIKit.margin(PosterLabel.make(I18n.t("Próximo desafiante"), 27, UIColors.L_RED, 96.0), 0, 0, 0, 6))
	for n in offers.size():
		var rival := Contender.new().of(world, people[1 + n], String(offers[n].tag), int(offers[n].weeks), 1.0 - Night.wear_of(_run.body_at(int(offers[n].weeks))))
		rival.chosen = n == _pick
		rival.pressed.connect(_take.bind(n))
		line.add_child(rival)
	var rows := OptionList.new()
	rows.add(_camera())
	var facts: Array = []
	if _just and not _run.state.log.is_empty():
		facts.append([I18n.t("Última defesa"), _line(_run.state.log[-1])])
	facts.append([I18n.t("Defesas"), str(int(_run.state.defs))])
	facts.append([I18n.t("Idade"), I18n.t("%d anos") % _run.age()])
	var lines: Array = []
	if not _run.state.log.is_empty():
		lines.append(ProgrammeLine.make(I18n.t("As defesas"), str(_run.state.log.size()), _open_log))
	lines.append(ProgrammeLine.make(I18n.t("Maiores reinados"), I18n.t("%s lugar") % Fmt.ordinal(_run.place()) if int(_run.state.defs) > 0 else "", _open_hall))
	lines.append(ProgrammeLine.make(I18n.t("Deixar o cinturão"), "", _ask_leave))
	HubKit.arrange(c, [[HubKit.LOOK, _tall(poster, 0.66, 0.40)], [HubKit.ACT, PaperSheet.of(line)], [HubKit.ACT, DuelSheet.facts(facts)], [HubKit.ACT, rows], [HubKit.ACT, HubKit.index(lines)]])
	_answer([[I18n.t("Defender o cinturão"), "PrimaryButton", _defend]])


func _take(n: int) -> void:
	if _pick == n:
		return
	Sfx.click()
	_pick = n
	var at := scroll().scroll_vertical
	refresh()
	scroll().set_deferred(&"scroll_vertical", at)


func _defend() -> void:
	_just = false
	_fight(_run.card_for(_pick), [])


func _line(row: Dictionary) -> String:
	var how := String(row.how)
	var clock := "" if Bout.full_time({"method": row.method, "detail": row.how, "round": row.round, "time": row.time}) else ", R%d %s" % [int(row.round), Fmt.elapsed(row.time)]
	return "%s, %s%s" % [row.foe, how.left(1).to_lower() + how.substr(1), clock]


func _log_table() -> Control:
	var rows := []
	for row: Dictionary in _run.state.log:
		var how := String(row.how)
		rows.append([row.foe, how.left(1).to_upper() + how.substr(1)])
	return PaperTable.make(I18n.t("As defesas"), [""], rows)


func _open_log() -> void:
	var v := UIKit.vbox(0)
	v.custom_minimum_size.x = 620
	v.add_child(UIKit.label(I18n.t("As defesas"), "Title"))
	for row: Dictionary in _run.state.log:
		v.add_child(ProgrammeLine.say(row.foe, _line(row).trim_prefix(row.foe + ", "), Callable()))
	UIManager.show_modal(v, true)


func _open_hall() -> void:
	var v := UIKit.vbox(0)
	v.custom_minimum_size.x = 620
	v.add_child(_record_book(_run.state.div, {}))
	UIManager.show_modal(v, true)


func _ask_leave() -> void:
	UIManager.confirm(I18n.t("Deixar o cinturão?"), I18n.t("O reinado termina com %s e vai para a lista.") % Fmt.plural(int(_run.state.defs), "defesa", "defesas"), I18n.t("Deixar o cinturão"), func():
		_run.leave()
		_keep()
		refresh()
		scroll().scroll_vertical = 0)


# --- Fim -----------------------------------------------------------------------------------------

func _ending(c: VBoxContainer) -> void:
	var state: Dictionary = _run.state
	var me := _run.me()
	var world := Roster.world()
	if state.key != "" or state.kind == "epoca":
		var cast := _run.gallery()
		world = cast[0]
		me = cast[1][0]
	var now := _run.date()
	var what := I18n.t("Campeão até o fim" if me.sex == "m" else "Campeã até o fim") if state.over == "parou" else I18n.t("Fim do reinado")
	var poster := AthletePoster.of_prize(world, me, what, Fmt.plural(int(state.defs), "defesa", "defesas"))
	var facts: Array = [[I18n.t("De"), Fmt.month_year(int(state.since[1]), int(state.since[0]))], [I18n.t("Até"), Fmt.month_year(now.month, now.year)]]
	if int(state.defs) > 0:
		facts.append([I18n.t("Entre os maiores"), I18n.t("%s lugar") % Fmt.ordinal(_run.place())])
	if state.over == "perdeu":
		facts.append([I18n.t("Perdeu para"), _line(state.log[-1])])
	var parts: Array = [[HubKit.LOOK, _tall(poster, 0.68, 0.48)], [HubKit.ACT, DuelSheet.facts(facts)],
		[HubKit.ACT, _record_book(state.div, {"name": me.display_name(), "from": [state.since[0], state.since[1]], "defs": state.defs})]]
	if not state.log.is_empty():
		parts.append([HubKit.ACT, HubKit.index([ProgrammeLine.make(I18n.t("As defesas"), str(state.log.size()), _open_log)])])
	HubKit.arrange(c, parts)
	_answer([[I18n.t("Novo reinado"), "PrimaryButton", func():
		Reign.forget()
		_run = null
		_champ = null
		_just = false
		refresh()
		scroll().scroll_vertical = 0]])


## Um desafiante na folha: quem é, de onde vem, quando pode e como o corpo do campeão chega lá.
class Contender extends TapedButton:
	const TALL := 88.0
	var _name := ""
	var _under := ""
	var _when := ""
	var _body := 1.0
	var _face: Portrait

	func of(w: GameWorld, f: Fighter, tag: String, weeks: int, body: float) -> Contender:
		_name = f.short_name().to_upper()
		_under = "%s · %s" % [tag, f.record_text()] if tag != "" else f.record_text()
		_when = Fmt.plural(weeks, "semana", "semanas")
		_body = body
		custom_minimum_size.y = TALL
		accessibility_name = f.display_name()
		accessibility_description = "%s, %s, %s" % [_under, _when, I18n.t("corpo em %d%%") % roundi(body * 100.0)]
		_face = Portrait.new()
		_face.cutout = true
		_face.inked = true
		_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_face.setup(Portraits.spec_of(w, f), 128)
		_face.custom_minimum_size = Vector2.ZERO
		_face.size = Vector2(TALL, TALL) * 0.94
		add_child(_face)
		resized.connect(func(): _face.position = Vector2(4, size.y - _face.size.y))
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
		return self

	func _draw() -> void:
		if size.x < 80.0:
			return
		var on := _stuck() > 0.0
		if on or is_hovered():
			var tape := Color("#CBC2AE") if not on else (UIColors.L_RED if has_focus(true) or is_pressed() else FightPoster.INK)
			TapeBox.paint(get_canvas_item(), Rect2(Vector2(-6, 2), size - Vector2(-12, 4)), tape, 5.0, 0.0, 0.0, on, Vector2.ZERO, _grow if on else 1.0)
		else:
			draw_rect(Rect2(0, size.y - 1.0, size.x, 1.0), Color(FightPoster.INK, 0.22))
		var ink := Color.WHITE if on else FightPoster.INK
		var x := _face.size.x + 14.0
		var side := 148.0
		var room := size.x - x - side - 14.0
		PosterLabel.print_line(self, Rect2(x, 14, room, 36), _name, 36, ink, 104.0)
		write(_under, Rect2(x, 56, room, 20), 18, 640.0, Color(ink, 0.75), HORIZONTAL_ALIGNMENT_LEFT, 90.0)
		var end := size.x - side - 4.0
		write(_when, Rect2(end, 14, side, 26), 22, 800.0, ink, HORIZONTAL_ALIGNMENT_RIGHT, 92.0)
		write(I18n.t("Corpo %d%%") % roundi(_body * 100.0), Rect2(end, 42, side, 18), 17, 640.0, Color(ink, 0.75), HORIZONTAL_ALIGNMENT_RIGHT, 90.0)
		draw_rect(Rect2(end, 66, side, 7), Color(ink, 0.22))
		draw_rect(Rect2(end, 66, side * _body, 7), ink if _body >= 0.7 or on else UIColors.L_RED)
