extends BaseScreen
## Modo Arcade: escolhe o lutador, sobe a torre e enfrenta o chefe. A tela mostra a torre, a luta do
## andar, os pontos, a contagem para continuar e o placar.
const Arcade := preload("res://scripts/systems/arcade_run.gd")
const Roster := preload("res://scripts/systems/exhibition_roster.gd")
const Show := preload("res://scripts/systems/exhibition_show.gd")
const Tower := preload("res://scripts/ui/components/arcade_tower.gd")
const Figure := preload("res://scripts/ui/components/athlete_figure.gd")
const Page := preload("res://scripts/ui/components/front_page.gd")
const Kit := preload("res://scripts/ui/pc/pc_kit.gd")
const GOLD := Color("#FFCF4A")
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
var _scroll_to := true


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = I18n.t("Arcade")
	show_nav = false
	max_content_width = 1480.0
	_view = "octagon3d" if not AppSettings.no_rigs and AppSettings.fight_view == "octagon3d" else "2d"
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
	_scroll_to = true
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
	UIManager.push("fight", {"exhibition": _live, "bout": _live.bouts.keys()[0], "spectator": true, "control": 0, "view": _view})


func _quit() -> void:
	Arcade.forget()
	_run = null
	_won = []
	refresh()
	scroll().scroll_vertical = 0


func _ask_quit() -> void:
	UIManager.confirm(I18n.t("Desistir da torre?"), I18n.t("Os pontos desta corrida vão para o placar."), I18n.t("Desistir"), func():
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
	if _run.state.over:
		_timer.stop()
		_run.register()
	var wide := UILayout.is_landscape()
	var side := UIKit.vbox(UITokens.S2)
	var tower_box := UIKit.vbox(UITokens.S1)
	if wide:
		var row := UIKit.hbox(UITokens.S5)
		c.add_child(row)
		for col: VBoxContainer in [tower_box, side]:
			col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(col)
	else:
		c.add_child(side)
		c.add_child(tower_box)
	var floors: int = _run.state.floors.size()
	tower_box.add_child(Page.heading("%s  ·  %s" % [I18n.t("Torre"), I18n.t(Arcade.LEVELS[_run.state.level].name)]))
	var step := 80.0
	if wide:
		step = clampf((UILayout.viewport.y - 270.0) / (floors + 0.35), 58.0, 92.0)
	tower_box.add_child(Tower.new(_run, step))
	_score(side)
	if _run.state.over:
		_ending(side)
	elif _run.state.down:
		_countdown(side)
	else:
		_next(side)


func _score(parent: VBoxContainer) -> void:
	var row := UIKit.hbox(UITokens.S2)
	for item: Array in [[Fmt.thousands(int(_run.state.score)), "Pontos"], ["%d / %d" % [mini(int(_run.state.floor) + 1, _run.state.floors.size()), _run.state.floors.size()], "Andar"], [str(int(_run.state.credits)), "Fichas"]]:
		var v := UIKit.vbox(0)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(Kit.fitted(item[0], 40, GOLD))
		v.add_child(UIKit.label(I18n.t(item[1]), "Meta"))
		row.add_child(v)
	parent.add_child(row)
	if not _won.is_empty():
		var card := UIKit.card("Card", 4)
		var sum := 0
		for part: Array in _won:
			sum += part[1]
			card.add_child(UIKit.kv(I18n.t(part[0]), "+" + Fmt.thousands(part[1])))
		card.add_child(UIKit.separator())
		card.add_child(UIKit.kv(I18n.t("Total do andar"), "+" + Fmt.thousands(sum), GOLD))
		parent.add_child(UIKit.card_panel(card))


func _next(parent: VBoxContainer) -> void:
	var row := _run.floor_now()
	var foe := _run.rival(int(_run.state.floor))
	var boss: bool = row.rule == "chefe"
	parent.add_child(Page.heading(I18n.t("Chefe final") if boss else I18n.t("Andar %d") % (int(_run.state.floor) + 1), I18n.t("Desistir"), _ask_quit))
	parent.add_child(FightKit.faceoff(Roster.world(), _run.me(), foe, (clampi(roundi(UILayout.viewport.y * 0.26), 150, 330) if UILayout.viewport.y > 640.0 else 118) if UILayout.is_landscape() else 190, true, false, boss, true))
	if row.rule != "":
		var rule: Array = Arcade.RULES[row.rule]
		parent.add_child(UIKit.colored(I18n.t(rule[0]), GOLD, "Section"))
		parent.add_child(UIKit.label(I18n.t(rule[1]), "Small", true))
	parent.add_child(UIKit.label("%s   ·   %s   ·   %s" % [Show.comp_name(row.show.comp), Show.arena_name(row.show.arena), I18n.t("%d rounds") % int(row.show.rounds) if int(row.show.rounds) > 1 else I18n.t("1 round")], "Meta", true))
	parent.add_child(UIKit.setting(I18n.t("Câmera"), preload("res://scripts/ui/components/view_choice.gd").segment(_view, func(key: String): _view = key)))
	var go := UIKit.button(I18n.t("Lutar"), "PrimaryButton", _enter)
	go.name = "PCDefault"
	footer().add_child(go)


func _countdown(parent: VBoxContainer) -> void:
	var last: Dictionary = _run.state.log[-1]
	parent.add_child(Page.heading(I18n.t("Empate não sobe de andar") if last.draw else I18n.t("Você caiu")))
	parent.add_child(UIKit.label("%s   ·   R%d  %s" % [last.method, int(last.round), Fmt.clock(last.time)], "Meta"))
	if int(_run.state.credits) <= 0:
		_run.give_up()
		_run.register()
		_save()
		_ending(parent)
		return
	# Celular deitado: pergunta e contagem lado a lado, para os números não caírem fora da tela.
	var short := UILayout.is_landscape() and UILayout.viewport.y <= 640.0
	var ask := Kit.fitted(I18n.t("Continuar?").to_upper(), 54)
	ask.add_theme_font_override(&"font", Fonts.display())
	ask.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var row: BoxContainer = UIKit.hbox(UITokens.S3) if short else parent
	if short:
		ask.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		parent.add_child(row)
	row.add_child(ask)
	_left = COUNT
	_digit = Kit.line(str(_left), 104 if short else 190, GOLD)
	_digit.add_theme_font_override(&"font", Fonts.display())
	_digit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_digit.custom_minimum_size = Vector2(120, 116) if short else Vector2(0, 210)
	row.add_child(_digit)
	var note := UIKit.label(I18n.t("Continuar gasta uma ficha e metade dos pontos."), "Small", true)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(note)
	_timer.start()
	parent.add_child(UIKit.button(I18n.t("Desistir"), "GhostButton", func():
		_timer.stop()
		_run.give_up()
		_save()
		refresh()))
	var go := UIKit.button(I18n.t("Continuar") + "   (%d)" % int(_run.state.credits), "PrimaryButton", _continue)
	go.name = "PCDefault"
	footer().add_child(go)


func _ending(parent: VBoxContainer) -> void:
	var won := _run.cleared()
	var me := _run.me()
	var title := Kit.fitted((I18n.t("Campeão do Arcade" if me.sex == "m" else "Campeã do Arcade") if won else I18n.t("Fim de jogo")).to_upper(), 58, GOLD if won else UIColors.TEXT)
	title.add_theme_font_override(&"font", Fonts.display())
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(title)
	if won:
		var stage := Control.new()
		stage.custom_minimum_size.y = clampf(UILayout.viewport.y * 0.40, 230.0, 500.0) if UILayout.viewport.y > 640.0 else 180.0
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
		figure.show_athlete(Roster.world(), me, true)
		parent.add_child(stage)
	var place := int(_run.state.get("place", 0))
	var line := "%s   ·   %s" % [me.display_name(), I18n.t("%s pontos") % Fmt.thousands(int(_run.state.score))]
	if place > 0:
		line += "   ·   " + I18n.t("%s no placar") % Fmt.ordinal(place)
	var l := UIKit.label(line, "Body", true)
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(l)
	_board(parent)
	var go := UIKit.button(I18n.t("Jogar de novo"), "PrimaryButton", _quit)
	go.name = "PCDefault"
	footer().add_child(go)


func _board(parent: VBoxContainer) -> void:
	var rows := Arcade.scores()
	parent.add_child(Page.heading(I18n.t("Placar")))
	if rows.is_empty():
		parent.add_child(UIKit.label(I18n.t("Ninguém subiu a torre ainda."), "Small", true))
		return
	for i in rows.size():
		var r: Dictionary = rows[i]
		var line := "%s   %s" % [Fmt.thousands(int(r.score)), I18n.t(Arcade.LEVELS[r.level].name)]
		parent.add_child(UIKit.kv("%d.  %s" % [i + 1, r.name], line, GOLD if i == 0 else UIColors.TEXT))


func _front(c: VBoxContainer) -> void:
	var wide := UILayout.is_landscape()
	var left := UIKit.vbox(UITokens.S3)
	var right := UIKit.vbox(UITokens.S1)
	if wide:
		var row := UIKit.hbox(UITokens.S5)
		c.add_child(row)
		for col: VBoxContainer in [left, right]:
			col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(col)
	else:
		c.add_child(left)
		c.add_child(right)
	var poster := Control.new()
	poster.custom_minimum_size.y = clampf(UILayout.viewport.y * 0.30, 190.0, 380.0)
	poster.clip_contents = true
	var art := Page.texture(6)
	poster.draw.connect(func():
		var s := poster.size
		var full := art.get_size()
		var crop := s / maxf(s.x / full.x, s.y / full.y)
		poster.draw_texture_rect_region(art, Rect2(Vector2.ZERO, s), Rect2((full - crop) * Vector2(0.5, 0.5), crop))
		var clear := Color("#0A0B0F00")
		var dark := Color("#0A0B0FE6")
		poster.draw_polygon(PackedVector2Array([Vector2(0, s.y * 0.25), Vector2(s.x, s.y * 0.25), s, Vector2(0, s.y)]), PackedColorArray([clear, clear, dark, dark]))
		var font := Fonts.display()
		var px := mini(92, int(s.y * 0.42))
		poster.draw_string(font, Vector2(22, s.y - 26), I18n.t("Suba a torre").to_upper(), 0, s.x - 40, px, Color.WHITE))
	left.add_child(poster)
	left.add_child(UIKit.label(I18n.t("Um rival por andar, cada vez mais duro, até o campeão. Perdeu? Use uma ficha antes da contagem acabar."), "Body", true))
	var items := []
	for key: String in Arcade.LEVELS:
		items.append([key, Arcade.LEVELS[key].name])
	left.add_child(UIKit.setting(I18n.t("Dificuldade"), UIKit.segment(items, _level, func(key: String):
		_level = key
		refresh())))
	var plan: Dictionary = Arcade.LEVELS[_level]
	left.add_child(UIKit.label(I18n.t("%d andares, %d fichas") % [int(plan.floors), int(plan.credits)] if int(plan.credits) > 1 else I18n.t("%d andares, 1 ficha") % int(plan.floors), "Meta", true))
	_board(right)
	var go := UIKit.button(I18n.t("Escolher lutador"), "PrimaryButton", _pick)
	go.name = "PCDefault"
	footer().add_child(go)
