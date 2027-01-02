extends BaseScreen
## Arcade: escolhe o lutador, sobe a torre e enfrenta o chefe. A torre é um card impresso, com o rival da vez no cartaz ao
## lado, a contagem para continuar e o placar.
const Arcade := preload("res://scripts/systems/arcade_run.gd")
const Roster := preload("res://scripts/systems/exhibition_roster.gd")
const Show := preload("res://scripts/systems/exhibition_show.gd")
const Tower := preload("res://scripts/ui/components/arcade_tower.gd")
const Compare := preload("res://scripts/ui/components/athlete_compare.gd")
const COUNT := 9

var _run: Arcade
var _loaded := false
var _level := "normal"
var _live: GameWorld
var _view := "2d"
var _won := []
var _left := COUNT
var _timer: Timer
var _digit: Label


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = I18n.t("Arcade")
	show_nav = false
	max_content_width = 1700.0
	_view = ModeKit.view_now()
	_timer = Timer.new()
	_timer.wait_time = 1.0
	_timer.timeout.connect(_tick)
	add_child(_timer)


func on_show() -> void:
	if not _loaded:
		_load.call_deferred()
		return
	RealWorld.sync(Roster.world())
	if _live != null:
		var w := _live
		_live = null
		if w.bouts.values()[0].status == "feita":
			_won = _run.record(w)
			_save()
			if _run.cleared():
				Sfx.play("title", -4.0)
	refresh()


func on_hide() -> void:
	_timer.stop()


func _load() -> void:
	await Roster.ensure(get_tree())
	if not is_inside_tree():
		return
	_loaded = true
	_run = Arcade.restore()
	refresh()


func _save() -> void:
	if not _run.save():
		UIManager.toast(I18n.t("Não foi possível salvar o Arcade."))


func _pick() -> void:
	UIManager.push("fighter_pick", {"solo": true, "title": I18n.t("Arcade"), "action": I18n.t("Subir a torre"), "done": func(f: Fighter):
		_run = Arcade.create(f, _level, randi())
		_won = []
		_save()
		UIManager.back()})


func _enter() -> void:
	_live = _run.card_for()
	UIManager.push("fight", {"exhibition": _live, "bout": _live.bouts.keys()[0], "spectator": true, "control": 0, "view": _view, "rival_level": mini(4, int(Arcade.LEVELS[_run.state.level].rival) + int(_run.floor_now().rule == "chefe"))})


func _quit() -> void:
	Arcade.forget()
	_run = null
	_won = []
	refresh()
	scroll().scroll_vertical = 0


func _ask_quit() -> void:
	UIManager.confirm(I18n.t("Desistir da torre?"), I18n.t("Os pontos vão para o placar."), I18n.t("Desistir"), func():
		_run.give_up()
		_save()
		refresh())


# --- Contagem -----------------------------------------------------------------------------------

func _tick() -> void:
	if UIManager.current() != self or UIManager.has_modal() or _run == null or not _run.state.down:
		return
	_left -= 1
	if _left < 0:
		_timer.stop()
		_run.give_up()
		_save()
		Sfx.play("lose", -4.0)
		refresh()
		return
	Sfx.play("batida_10s", -8.0)
	if is_instance_valid(_digit):
		_digit.text = str(_left)
		Anim.pulse(_digit, 1.25, 0.3)


func _continue() -> void:
	if _run.insert_credit():
		_timer.stop()
		_save()
		Sfx.play("coins", -2.0)
		refresh()


# --- Telas --------------------------------------------------------------------------------------

func refresh() -> void:
	var c := reset()
	_digit = null
	if not _loaded:
		return
	if _run == null:
		_timer.stop()
		_front(c)
		return
	# A última queda, sem ficha, encerra a corrida.
	if _run.state.down and int(_run.state.credits) <= 0:
		_run.give_up()
	if _run.state.over:
		_timer.stop()
		_run.register()
		_save()
		_ending(c)
	elif _run.state.down:
		_countdown(c)
	else:
		_next(c)


func _tower() -> Control:
	var tower := Tower.new(_run, UILayout.viewport.y - 250.0 if HubKit.wide() else 620.0)
	tower.chosen.connect(func(i: int): Compare.open([_run.me(), _run.rival(i)]))
	return PaperSheet.of(tower)


func _facts() -> Control:
	var s := _run.state
	return DuelSheet.facts([[I18n.t("Pontos"), Fmt.thousands(int(s.score))], [I18n.t("Fichas"), str(int(s.credits))], [I18n.t("Dificuldade"), I18n.t(Arcade.LEVELS[s.level].name)]])


## A conta do andar que acabou de ser vencido.
func _receipt() -> Control:
	var rows := []
	var sum := 0
	for part: Array in _won:
		sum += part[1]
		rows.append([I18n.t(part[0]), "+" + Fmt.thousands(part[1])])
	rows.append([I18n.t("Total"), "+" + Fmt.thousands(sum)])
	return PaperSheet.of(PaperTable.make(I18n.t("Andar %d vencido") % int(_run.state.floor), [""], rows).bill())


func _next(c: VBoxContainer) -> void:
	var row := _run.floor_now()
	var n := int(_run.state.floor) + 1
	var foe := _run.rival(n - 1)
	var w := Show.create(row.show, 1, 1)
	var ev: FightEvent = w.events.values()[0]
	var rule: Array = Arcade.RULES[row.rule]
	var poster := FightPoster.of_pair(Roster.world(), _run.me(), foe, I18n.t("Chefe final") if row.rule == "chefe" else I18n.t("Andar %d") % n,
		I18n.t("Round único") if int(row.show.rounds) == 1 else I18n.t("%d rounds") % int(row.show.rounds), OrgLook.of_event(w, ev))
	poster.date = String(w.event_counters.get("_arena", ""))
	poster.place = I18n.t(ev.city)
	poster.custom_minimum_size.y = clampf(UILayout.viewport.y * 0.42, 250.0, 460.0) if HubKit.wide() else clampf(UILayout.viewport.y * 0.40, 440.0, 560.0)
	poster.open(func(): Compare.open([_run.me(), foe]))
	var parts: Array = [[HubKit.ACT, poster]]
	if row.rule not in ["", "chefe"]:
		var twist := UIKit.vbox(0)
		twist.add_child(UIKit.label(I18n.t(rule[0]), "H3"))
		twist.add_child(UIKit.label(I18n.t(rule[1]), "", true))
		parts.append([HubKit.ACT, twist])
	if not _won.is_empty():
		parts.append([HubKit.ACT, _receipt()])
	var rows := OptionList.new()
	rows.add(ModeKit.camera(_view, func(key: String): _view = key))
	parts.append([HubKit.ACT, rows])
	parts.append([HubKit.LOOK, _tower()])
	parts.append([HubKit.ACT, _facts()])
	parts.append([HubKit.ACT, HubKit.index([ProgrammeLine.make(I18n.t("Comparar"), foe.short_name(), func(): Compare.open([_run.me(), foe])),
		ProgrammeLine.make(I18n.t("Desistir da torre"), "", _ask_quit)])])
	HubKit.arrange(c, parts)
	_answer([[I18n.t("Lutar"), "PrimaryButton", _enter]])


func _answer(list: Array) -> void:
	DuelSheet.answers(footer(), list)
	(footer().find_children("*", "Button", true, false)[-1] as Button).name = "PCDefault"


func _countdown(c: VBoxContainer) -> void:
	var last: Dictionary = _run.state.log[-1]
	var short := HubKit.wide() and UILayout.viewport.y <= 640.0
	var sheet := UIKit.vbox(0)
	var why := "%s · R%d %s" % [last.method, int(last.round), Fmt.clock(last.time)]
	sheet.add_child(PosterLabel.make(I18n.t("Empate não sobe de andar") if last.draw else I18n.t("Você caiu"), 34, UIColors.L_RED, 96.0))
	var ask := PosterLabel.make(I18n.t("Continuar?"), 84 if short else 128, FightPoster.INK, 125.0)
	sheet.add_child(ask)
	_left = COUNT
	_digit = Label.new()
	_digit.text = str(_left)
	_digit.add_theme_font_override(&"font", Fonts.cut(900.0, 112.0))
	_digit.add_theme_font_size_override(&"font_size", 190 if short else 320)
	_digit.add_theme_color_override(&"font_color", UIColors.L_RED)
	_digit.add_theme_constant_override(&"line_spacing", -40)
	_digit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_digit.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_digit.custom_minimum_size.y = 170.0 if short else 300.0
	_digit.clip_text = true
	sheet.add_child(_digit)
	sheet.add_child(PosterLabel.make(why, 27, FightPoster.INK, 90.0))
	var note := UIKit.label(I18n.t("Continuar gasta uma ficha e metade dos pontos."), "", true)
	_timer.start()
	HubKit.arrange(c, [[HubKit.ACT, PaperSheet.of(sheet)], [HubKit.ACT, note], [HubKit.ACT, _facts()], [HubKit.LOOK, _tower()]])
	_answer([[I18n.t("Desistir"), "GhostButton", func():
		_timer.stop()
		_run.give_up()
		_save()
		refresh()], [I18n.t("Continuar"), "PrimaryButton", _continue]])


func _ending(c: VBoxContainer) -> void:
	var won := _run.cleared()
	var me := _run.me()
	var what := I18n.t("Campeão do Arcade" if me.sex == "m" else "Campeã do Arcade") if won else I18n.t("Fim de jogo")
	var why := I18n.t("%s pontos") % Fmt.thousands(int(_run.state.score))
	var poster := AthletePoster.of_prize(Roster.world(), me, what, why)
	poster.custom_minimum_size.y = clampf(UILayout.viewport.y * 0.66, 380.0, 760.0) if HubKit.wide() else 640.0
	HubKit.arrange(c, [[HubKit.LOOK, poster], [HubKit.ACT, _board()], [HubKit.ACT, DuelSheet.facts([[I18n.t("Andares"), "%d / %d" % [int(_run.state.floor), _run.state.floors.size()]],
		[I18n.t("Lutas"), str(_run.state.log.size())], [I18n.t("Dificuldade"), I18n.t(Arcade.LEVELS[_run.state.level].name)]])]])
	_answer([[I18n.t("Jogar de novo"), "PrimaryButton", _quit]])


## As dez maiores pontuações; a desta corrida leva o traço.
func _board() -> Control:
	var rows := Arcade.scores().map(func(r: Dictionary) -> Array: return [r.name, I18n.t(Arcade.LEVELS[r.level].name), Fmt.thousands(int(r.score))])
	return PaperSheet.of(PaperTable.make(I18n.t("Placar"), ["", I18n.t("Pontos")], rows).marks(int(_run.state.get("place", 0)) - 1 if _run != null else -1))


func _front(c: VBoxContainer) -> void:
	var plan: Dictionary = Arcade.LEVELS[_level]
	var rows := OptionList.new()
	rows.add(OptionRow.pick(I18n.t("Dificuldade"), Arcade.LEVELS.keys().map(func(key: String) -> Array: return [key, I18n.t(Arcade.LEVELS[key].name)]), _level, func(key: String):
		_level = key
		refresh.call_deferred()))
	var parts: Array = [[HubKit.LOOK, ModeKit.cover(I18n.t("Suba a torre"), "arcade", 0.62 if HubKit.wide() else 0.46)], [HubKit.ACT, rows],
		[HubKit.ACT, DuelSheet.facts([[I18n.t("Andares"), str(int(plan.floors))], [I18n.t("Fichas"), str(int(plan.credits))]])]]
	if not Arcade.scores().is_empty():
		parts.append([HubKit.ACT, _board()])
	HubKit.arrange(c, parts)
	_answer([[I18n.t("Escolher lutador"), "PrimaryButton", _pick]])
