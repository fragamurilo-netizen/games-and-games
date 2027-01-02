extends "res://scripts/ui/modes/mode_screen.gd"
## Reinado: escolher o campeão, escolher cada desafiante e a data, lutar e ver até onde o cinturão vai.
const Reign := preload("res://scripts/systems/reign_run.gd")
const Night := preload("res://scripts/systems/fight_night.gd")
const Figure := preload("res://scripts/ui/components/athlete_figure.gd")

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
	var cols := _columns(c, 0.52)
	var f := _holder()
	var world := Roster.world()
	_podium(cols[0], world, f)
	var line := UIKit.hbox(UITokens.S1)
	line.add_child(PickSheet.button(Matchmaker.division_short(_division), func():
		PickSheet.divisions("", _division, func(div: String):
			_division = div
			_champ = null
			if Roster.fighters(_org, div).size() < 4:
				_org = "ufc"
			refresh()), false, "Categoria"))
	line.add_child(PickSheet.button(Roster.org_name(_org), func():
		var items := []
		for code: String in Roster.orgs(_division):
			if code != Roster.FREE and Roster.fighters(code, _division).size() >= 6:
				items.append([code, Roster.org_name(code)])
		PickSheet.open("Organização", items, _org, func(code: String):
			_org = code
			_champ = null
			refresh()), false, "Organização"))
	cols[0].add_child(line)
	cols[0].add_child(UIKit.button(I18n.t("Escolher outro campeão"), "GhostButton", _choose))
	_record_book(cols[1], _division, {})
	_main_button(I18n.t("Começar reinado"), func():
		_run = Reign.create(f, _org, randi())
		_keep()
		_just = false
		_pick = 0
		Sfx.play("sign", -4.0)
		refresh()
		scroll().scroll_vertical = 0)


func _choose() -> void:
	UIManager.push("fighter_pick", {"solo": true, "division": _division, "title": I18n.t("Reinado"), "action": I18n.t("Entregar o cinturão"), "done": func(f: Fighter):
		_champ = f
		_division = f.division
		var home := Roster.org_of(f)
		_org = home if home != Roster.FREE and Roster.fighters(home, _division).size() >= 6 else "ufc"
		UIManager.back()})


## O campeão de corpo inteiro, com a luz dourada das telas de título.
func _podium(parent: VBoxContainer, world: GameWorld, f: Fighter) -> void:
	var stage := Control.new()
	stage.custom_minimum_size.y = clampf(UILayout.viewport.y * (0.34 if UILayout.is_landscape() else 0.40), 220.0, 520.0) if UILayout.viewport.y > 640.0 else 170.0
	stage.clip_contents = true
	stage.draw.connect(func():
		var s := stage.size
		stage.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(s.x, 0), s, Vector2(0, s.y)]),
			PackedColorArray([Color("#4A3710"), Color("#4A3710"), Color("#0D0E11"), Color("#0D0E11")]))
		for i in 7:
			Ringside.slash(stage, s.x * (0.10 + i * 0.16), 0, 26, s.y, Color(GOLD, 0.07)))
	var figure := Figure.new(0)
	figure.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	figure.offset_bottom = 40
	stage.add_child(figure)
	figure.show_athlete(world, f, true)
	parent.add_child(stage)
	var tag := Kit.fitted(f.display_name().to_upper(), 44, GOLD)
	tag.add_theme_font_override(&"font", Fonts.display())
	parent.add_child(tag)


## Os maiores reinados da categoria. O seu entra na lista, em dourado.
func _record_book(parent: VBoxContainer, div: String, mine: Dictionary) -> void:
	parent.add_child(Page.heading(I18n.t("Maiores reinados") + "  ·  " + Matchmaker.division_short(div)))
	var rows := Reign.longest(div)
	if rows.is_empty():
		parent.add_child(UIKit.label(I18n.t("Ninguém defendeu este cinturão ainda."), "Small", true))
		return
	var font := Fonts.condensed(700)
	var small := Fonts.ui(560, 92)
	var step := 46.0
	var board := Control.new()
	board.custom_minimum_size.y = rows.size() * step
	board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board.draw.connect(func():
		var wide := board.size.x
		for i in rows.size():
			var row: Dictionary = rows[i]
			var y := i * step
			var own: bool = row.mine
			var now: bool = own and not mine.is_empty() and row.from == mine.from and row.defs == mine.defs and row.name == mine.name
			board.draw_rect(Rect2(0, y, wide, step - 4), Color("#3B2F12") if own else Art.ROW)
			if now:
				board.draw_rect(Rect2(0, y, 5, step - 4), GOLD)
			# Empatados dividem a posição.
			var at := i
			while at > 0 and int(rows[at - 1].defs) == int(row.defs):
				at -= 1
			board.draw_string(font, Vector2(14, y + 30), str(at + 1), 0, 30, 22, UIColors.D_DIM)
			board.draw_string(font, Vector2(48, y + 30), row.name, 0, wide - 200, 23, GOLD if own else Color.WHITE)
			board.draw_string(small, Vector2(wide - 146, y + 29), str(int(row.from[0])), HORIZONTAL_ALIGNMENT_RIGHT, 60, 18, UIColors.D_DIM)
			board.draw_string(font, Vector2(wide - 74, y + 31), str(int(row.defs)), HORIZONTAL_ALIGNMENT_RIGHT, 58, 27, GOLD if own else Color.WHITE))
	parent.add_child(board)


# --- Entre uma defesa e outra --------------------------------------------------------------------

func _throne(c: VBoxContainer) -> void:
	var cast := _run.gallery()
	var world: GameWorld = cast[0]
	var people: Array = cast[1]
	_pick = clampi(_pick, 0, _run.state.offers.size() - 1)
	var cols := _columns(c, 0.54)
	var left := cols[0]
	var right := cols[1]
	var now := _run.date()
	left.add_child(Page.heading("%s  ·  %s" % [Roster.org_name(_run.state.org), Matchmaker.division_short(_run.state.div)], I18n.t("Deixar o cinturão"), _ask_leave))
	if _just and not _run.state.log.is_empty():
		left.add_child(UIKit.fit_font(UIKit.colored(_line(_run.state.log[-1]), GOLD, "Section"), UITokens.F_CAPTION))
	var me: Fighter = people[0]
	left.add_child(FightKit.faceoff(world, me, people[1 + _pick], _face_px(), true, false, true, true))
	var score := UIKit.hbox(UITokens.S4)
	var count := UIKit.vbox(0)
	count.add_child(Kit.line(str(int(_run.state.defs)), 62, GOLD))
	(count.get_child(0) as Label).add_theme_font_override(&"font", Fonts.display())
	count.add_child(UIKit.label(I18n.t("defesa") if int(_run.state.defs) == 1 else I18n.t("defesas"), "Meta"))
	score.add_child(count)
	var body := UIKit.vbox(UITokens.S1)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	body.add_child(UIKit.kv(I18n.t("%s, %d anos") % [Fmt.month_year(now.month, now.year), _run.age()], ""))
	body.add_child(UIKit.label(I18n.t("Corpo"), "Meta"))
	body.add_child(Art.wear_bar(Night.wear_of(_run.state.body)))
	score.add_child(body)
	left.add_child(score)
	right.add_child(Page.heading(I18n.t("Quem é o próximo?")))
	for n in _run.state.offers.size():
		right.add_child(_challenger(world, people[1 + n], n))
	if _run.state.log.size() > 1 or (_run.state.log.size() == 1 and not _just):
		right.add_child(Page.heading(I18n.t("As defesas")))
		var log: Array = _run.state.log.slice(-5)
		log.reverse()
		for row: Dictionary in log:
			right.add_child(_plain(_line(row), "Small"))
	right.add_child(UIKit.setting(I18n.t("Câmera"), ViewChoice.segment(_view, func(key: String): _view = key)))
	_main_button(I18n.t("Defender contra %s") % (people[1 + _pick] as Fighter).short_name(), func():
		_just = false
		_fight(_run.card_for(_pick), []))


func _line(row: Dictionary) -> String:
	var how := String(row.how)
	var clock := "" if Bout.full_time({"method": row.method, "detail": row.how, "round": row.round, "time": row.time}) else "   R%d  %s" % [int(row.round), Fmt.elapsed(row.time)]
	return "%s   ·   %s%s" % [row.foe, how.left(1).to_upper() + how.substr(1), clock]


## Um desafiante: quem é, de onde vem, quando pode e como o corpo do campeão chega lá.
func _challenger(world: GameWorld, f: Fighter, n: int) -> Control:
	var offer: Dictionary = _run.state.offers[n]
	var row := UIKit.hbox(UITokens.S3)
	row.add_child(FightKit.portrait(world, f, 92))
	var text := UIKit.vbox(2)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var name_of := Kit.fitted(f.display_name(), 29)
	text.add_child(name_of)
	text.add_child(_plain("%s   ·   %s" % [offer.tag, f.record_text()], "Meta", false))
	var when := UIKit.hbox(UITokens.S2)
	var day := _run.date(int(offer.weeks))
	var wait := UIKit.label("%s, %s" % [Fmt.plural(int(offer.weeks), "semana", "semanas"), Fmt.month_year(day.month, day.year)], "Small")
	wait.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	when.add_child(wait)
	when.add_child(Art.wear_bar(Night.wear_of(_run.body_at(int(offer.weeks)))))
	text.add_child(when)
	row.add_child(text)
	var tap := UIKit.tap_row(UIKit.margin(row, UITokens.S2, UITokens.S1, UITokens.S2, UITokens.S1), func():
		if _pick != n:
			_pick = n
			var at := scroll().scroll_vertical
			refresh()
			scroll().set_deferred(&"scroll_vertical", at), "RowPanel", true)
	UIKit.set_row_selected(tap, n == _pick)
	if n == _pick:
		tap.draw.connect(func(): tap.draw_rect(Rect2(0, 0, 5, tap.size.y), UIColors.L_RED))
	(tap.find_child("Tap", true, false) as Button).accessibility_name = f.display_name()
	return tap


func _ask_leave() -> void:
	UIManager.confirm(I18n.t("Deixar o cinturão?"), I18n.t("O reinado termina com %s e vai para a lista.") % Fmt.plural(int(_run.state.defs), "defesa", "defesas"), I18n.t("Deixar o cinturão"), func():
		_run.leave()
		_keep()
		refresh()
		scroll().scroll_vertical = 0)


# --- Fim -----------------------------------------------------------------------------------------

func _ending(c: VBoxContainer) -> void:
	var cols := _columns(c, 0.52)
	var state: Dictionary = _run.state
	var me := _run.me()
	var world := Roster.world()
	if state.key != "" or state.kind == "epoca":
		var cast := _run.gallery()
		world = cast[0]
		me = cast[1][0]
	var title := Kit.fitted((I18n.t("Campeão até o fim" if me.sex == "m" else "Campeã até o fim") if state.over == "parou" else I18n.t("Fim do reinado")).to_upper(), 52, GOLD if state.over == "parou" else Color.WHITE)
	title.add_theme_font_override(&"font", Fonts.display())
	cols[0].add_child(title)
	_podium(cols[0], world, me)
	var now := _run.date()
	var line := "%s   ·   %s a %s" % [Fmt.plural(int(state.defs), "defesa", "defesas"), Fmt.month_year(int(state.since[1]), int(state.since[0])), Fmt.month_year(now.month, now.year)]
	cols[0].add_child(_plain(line, "H3"))
	if int(state.defs) > 0:
		cols[0].add_child(UIKit.label(I18n.t("%s maior reinado da categoria") % Fmt.ordinal(_run.place()), "Body", true))
	if state.over == "perdeu":
		cols[0].add_child(_plain(I18n.t("Perdeu para %s") % _line(state.log[-1]), "Small"))
	_record_book(cols[1], state.div, {"name": me.display_name(), "from": [state.since[0], state.since[1]], "defs": state.defs})
	_main_button(I18n.t("Novo reinado"), func():
		Reign.forget()
		_run = null
		_champ = null
		_just = false
		refresh()
		scroll().scroll_vertical = 0)
