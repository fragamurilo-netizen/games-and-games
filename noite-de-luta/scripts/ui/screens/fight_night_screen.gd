extends BaseScreen
const Board := preload("res://scripts/ui/components/corner_board.gd")
const Page := preload("res://scripts/ui/components/front_page.gd")
## A mesma tela monta o card, acompanha a noite e abre resultados e reprises.
const Duel := preload("res://scripts/systems/distance_duel.gd")
const Night := preload("res://scripts/systems/fight_night.gd")
const GOLD := Color("#FFCE75")

var _world: GameWorld
var _event: FightEvent
var _pick: Bout
var _side := 0
var _view := "2d"
var _city := 0
var _slots := 5
var _was_live := false
var _in_archive := false
var _library: Array = []


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = I18n.t("Noite de lutas")
	show_nav = false
	max_content_width = 1480.0
	_view = "octagon3d" if not AppSettings.no_rigs and AppSettings.fight_view == "octagon3d" else "2d"
	_library = Night.archived()
	_world = Night.restore()
	if _world == null:
		if FileAccess.file_exists(Night.FILE):
			# Preservar o original ilegível para recuperação fora do jogo.
			var original := Night.FILE + ".%d.bak" % int(Time.get_unix_time_from_system())
			DirAccess.rename_absolute(Night.FILE, original)
		_create()
	else:
		_resume()


func _create() -> void:
	_world = Night.create(_city, _slots, randi())
	_resume()
	_save()


func _save() -> void:
	if not Night.save(_world):
		UIManager.toast(I18n.t("Não foi possível salvar a noite de lutas."))


func _resume() -> void:
	_event = _world.events.values()[0]
	_slots = _event.slots
	for i in Night.CITIES.size():
		if Night.CITIES[i][0] == _event.city:
			_city = i
	_next()


func _next() -> void:
	for id: int in _event.bouts:
		_pick = _world.bout(id)
		if _pick.status != "feita":
			break


func on_show() -> void:
	if _was_live and _pick.status == "feita":
		_next()
	_was_live = false
	refresh()


func _past() -> void:
	var v := UIKit.vbox(UITokens.S1)
	v.add_child(UIKit.section_header(I18n.t("Noites anteriores")))
	for entry: Dictionary in _library:
		var button := UIKit.button(entry.name, "GhostButton", func():
			UIManager.close_modal()
			_switch(entry.path))
		UIKit.shrink_button(button)
		v.add_child(button)
	UIManager.show_modal(v, true)


func _switch(path: String) -> void:
	var card := Night.restore(path)
	if card == null:
		UIManager.toast(I18n.t("Não foi possível abrir esta noite."))
		return
	_in_archive = path != Night.FILE
	_world = card
	_resume()
	refresh()
	scroll().scroll_vertical = 0


func _new_card() -> void:
	var v := UIKit.vbox(UITokens.S2)
	v.add_child(UIKit.section_header(I18n.t("Nova noite")))
	var draft := {"slots": _slots, "city": _city}
	var cities := []
	for i in Night.CITIES.size():
		cities.append([str(i), Night.CITIES[i][0]])
	var places := PickSheet.grid(cities, str(_city), func(k: String): draft.city = int(k), 2)
	var group := ButtonGroup.new()
	for button: Button in places.get_children():
		button.button_group = group
	v.add_child(places)
	v.add_child(UIKit.setting(I18n.t("Lutas"), UIKit.segment([["3","3"],["5","5"],["7","7"]], str(_slots), func(k: String): draft.slots = int(k))))
	var notice := "Esta noite e suas reprises ficarão no arquivo." if _event.done else "O novo card substitui esta noite e suas reprises."
	v.add_child(UIKit.label(I18n.t(notice), "Small", true))
	v.add_child(UIKit.button(I18n.t("Substituir card"), "PrimaryButton", func():
		UIManager.close_modal()
		if _event.done:
			if not Night.archive(_world):
				UIManager.toast(I18n.t("Não foi possível arquivar esta noite."))
				return
			_library = Night.archived()
		_city = draft.city
		_slots = draft.slots
		_create()
		refresh()))
	UIManager.show_modal(v, true)


func _select_corner(key: String) -> void:
	_side = int(key)
	footer().get_child(0).text = I18n.t("Assistir à luta" if _side == -1 else "Entrar na luta").to_upper()


func _coach() -> void:
	if _in_archive or _pick.status=="feita":
		return
	Board.new().open([_world.fighter(_pick.a),_world.fighter(_pick.b)],_pick.rounds,func(side: int,draft: Dictionary):
		_was_live = true
		UIManager.push("fight", {"exhibition":_world, "night":true, "bout":_pick.id,
			"book":draft,"coach":side,"control":-1,"view":_view}))


func _open() -> void:
	_was_live = _pick.status != "feita"
	UIManager.push("fight", {"exhibition": _world, "night": true, "bout": _pick.id,
		"spectator": true, "control": _side if _was_live else -1, "view": _view})


## Um mundo temporário. Voltar deixa intacta a noite em andamento.
func _demo() -> void:
	var w := Duel.create()
	var bout: Bout = w.bouts.values()[0]
	UIManager.push("fight", {"exhibition": w, "bout": bout.id, "spectator": true,
		"control": -1, "view": _view, "distance_duel": true})


func _simulate() -> void:
	if _pick.status == "feita":
		return
	var e := Night.engine(_world, _pick)
	Night.settle(_world, _pick, e, e.run_all())
	FightScreen.keep_log(_pick, e)
	_save()
	_next()
	refresh()


func _row(b: Bout, n: int) -> Button:
	var a := _world.fighter(b.a)
	var z := _world.fighter(b.b)
	var label := "%s  ×  %s" % [a.short_name(), z.short_name()]
	var done := b.status == "feita"
	var winner := int(b.result.get("winner_id", -1))
	var caption := Matchmaker.division_short(b.division)
	if done:
		caption = "%s  ·  %s" % [_world.fighter(winner).short_name() if winner >= 0 else I18n.t("Sem vencedor"), b.result.method]
	else:
		caption += "  ·  %d R" % b.rounds
	if b.main_event:
		caption = I18n.t("Principal") + "   /   " + caption
	var btn := UIKit.button("", "GhostButton", func():
		_pick = b
		refresh()
		scroll().scroll_vertical = 0)
	btn.accessibility_name = label + "  " + caption
	btn.custom_minimum_size.y = 66 if UILayout.is_landscape() else 74
	var active := b == _pick
	btn.draw.connect(func():
		var h := btn.size.y
		var width := btn.size.x
		var mark := GOLD if done else (UIColors.L_RED if active else UIColors.ON_INK_MUTED)
		if not btn.is_hovered() and not btn.has_focus():
			btn.draw_rect(Rect2(Vector2.ZERO, btn.size), Color("#292D36") if active else Color("#12151B"))
		if active:
			btn.draw_rect(Rect2(0,0,6,h), mark)
		var font := BrandLogo.font(800,76)
		btn.draw_string(font, Vector2(18,h * 0.5 + 9), "%02d" % n, HORIZONTAL_ALIGNMENT_LEFT, 44, 30, mark)
		btn.draw_string(font, Vector2(69,h * 0.5 - 3), label.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, width - 85, 27, Color.WHITE)
		btn.draw_string(Fonts.ui(620,85), Vector2(69,h * 0.5 + 25), caption.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, width - 85, 19, GOLD if done else UIColors.ON_INK_MUTED))
	return btn


## Antes do gongo são notas de técnica (0–100). Após a decisão as
## barras passam a dividir a produção real de cada canto na luta.
func _comparison(b: Bout) -> Control:
	var a := _world.fighter(b.a)
	var z := _world.fighter(b.b)
	var v := UIKit.vbox(4)
	var played := b.status == "feita"
	var names := UIKit.hbox(UITokens.S2)
	for i in 2:
		var f := a if i == 0 else z
		var line := f.short_name().to_upper() + "   /   " + Styles.short(f.base)
		var l := UIKit.fit_font(UIKit.colored(line, FightHud.corner_color(i).lightened(0.26), "Caps"), UITokens.F_CAPTION)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_RIGHT
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		names.add_child(l)
	v.add_child(names)
	if played:
		var stats: Array = b.result.stats
		for item in [["sig_land", "Golpes significativos"], ["kd", "Knockdowns"], ["td", "Quedas"], ["sub_att", "Tentativas de finalização"], ["ctrl", "Controle"]]:
			var key: String = item[0]
			var x := roundi(stats[0].get(key, 0))
			var y := roundi(stats[1].get(key, 0))
			v.add_child(_bar(I18n.t(item[1]), x, y, maxi(1, x + y), key == "ctrl"))
	else:
		for key: String in ["jab", "contra", "entrada", "controle", "escape"]:
			v.add_child(_bar(I18n.t(FightSkills.NAMES[key]), roundi(FightSkills.rating(a, key)), roundi(FightSkills.rating(z, key)), 100))
	return v


func _bar(title: String, a: int, z: int, scale: int, clock := false) -> Control:
	var line := UIKit.vbox(2)
	var row := UIKit.hbox(6)
	var name_tag := UIKit.fit_font(UIKit.label(title, "Small"), UITokens.F_CAPTION)
	name_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_tag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(UIKit.label(Fmt.clock(a) if clock else str(a), "Caps"))
	row.add_child(name_tag)
	row.add_child(UIKit.label(Fmt.clock(z) if clock else str(z), "Caps"))
	line.add_child(row)
	var meter := Control.new()
	meter.custom_minimum_size.y = 5
	meter.draw.connect(func():
		var half := meter.size.x * 0.5 - 3
		meter.draw_rect(Rect2(Vector2.ZERO, meter.size), Color("#292D36"))
		var left := half * a / scale
		meter.draw_rect(Rect2(half - left, 0, left, 5), FightHud.corner_color(0))
		meter.draw_rect(Rect2(half + 6, 0, half * z / scale, 5), FightHud.corner_color(1)))
	line.add_child(meter)
	return line


func _details() -> void:
	var v := UIKit.vbox(UITokens.S2)
	v.add_child(UIKit.section_header(I18n.t("Comparar")))
	v.add_child(_comparison(_pick))
	v.add_child(UIKit.button(I18n.t("Voltar"), "GhostButton", UIManager.close_modal))
	UIManager.show_modal(v, true)


func refresh() -> void:
	var c := reset()
	var wide := UILayout.is_landscape()
	var tally := Night.totals(_world)
	var rules := Promotions.rules(_world, _event)
	var card := UIKit.vbox(5)
	var duel := UIKit.vbox(9)
	var focus := _pick
	if wide:
		var row := UIKit.hbox(UITokens.S5)
		c.add_child(row)
		for col: VBoxContainer in [duel, card]:
			col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(col)
		duel.size_flags_stretch_ratio = 1.04
	else:
		c.add_child(duel)
		c.add_child(card)
	var location := _event.city + "   /   " + I18n.t("Grade" if rules.cage else "Ringue")
	if _in_archive:
		duel.add_child(Page.heading(location, I18n.t("Voltar à noite atual"), _switch.bind(Night.FILE)))
	else:
		duel.add_child(Page.heading(location, I18n.t("Nova noite"), _new_card))
	duel.add_child(FightKit.faceoff(_world, _world.fighter(focus.a), _world.fighter(focus.b), clampi(roundi(UILayout.viewport.y * 0.293), 158, 364) if wide else 172, true, false, false, true))
	var done := focus.status == "feita"
	if done:
		var winner := int(focus.result.get("winner_id", -1))
		var who := _world.fighter(winner).display_name() if winner >= 0 else I18n.t("Sem vencedor")
		duel.add_child(UIKit.fit_font(UIKit.colored(who + "   /   " + focus.result.method, GOLD, "Section"), UITokens.F_CAPTION))
	else:
		var actions := UIKit.hbox(UITokens.S2)
		duel.add_child(actions)
		for button: Button in [UIKit.button(I18n.t("Editar confronto"), "GhostButton", UIManager.push.bind("quick_fight", {"night": _world, "bout": focus.id})), UIKit.button(I18n.t("Simular luta"), "GhostButton", _simulate)]:
			button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			UIKit.shrink_button(button)
			actions.add_child(button)
		duel.add_child(UIKit.segment([["0","Vermelho"],["1","Azul"],["-1","Assistir"]], str(_side), _select_corner))
		if not _in_archive:
			var coach := UIKit.button(I18n.t("Comandar o córner"),"InkButton",_coach,"tactics")
			coach.name = "Comandar"
			duel.add_child(coach)
	duel.add_child(UIKit.setting(I18n.t("Câmera"), UIKit.segment([["2d","2D"],["octagon3d","3D"]], _view, func(key: String): _view = key)))
	duel.add_child(UIKit.button(I18n.t("Demonstração") + "  ·  Lessa × Brook", "GhostButton", _demo, "play"))
	card.add_child(Page.heading(I18n.t("Card") + "     %d / %d" % [tally.done, _event.slots], I18n.t("Comparar"), _details))
	for i in _event.slots:
		card.add_child(_row(_world.bout(_event.bouts[i]), i + 1))
	if tally.done > 0:
		var totals := UIKit.hbox(UITokens.S2)
		for item in [["sig_land", "Golpes sig."], ["kd", "KD"], ["td", "Quedas"], ["sub_att", "Tent. fin."], ["stops", "Antes do fim"]]:
			var block := UIKit.vbox(0)
			block.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			block.add_child(UIKit.colored(str(tally[item[0]]), GOLD, "Section"))
			block.add_child(UIKit.fit_font(UIKit.label(I18n.t(item[1]), "Meta"), UITokens.F_CAPTION))
			totals.add_child(block)
		card.add_child(totals)
	if not _library.is_empty():
		card.add_child(UIKit.button(I18n.t("Noites anteriores"), "GhostButton", _past))
	if wide and UILayout.viewport.y >= 805 and _event.slots <= 5 and tally.done == 0 and _library.is_empty():
		card.add_child(UIKit.separator())
		card.add_child(_comparison(focus))
	footer().add_child(UIKit.button(I18n.t("Ver resultado" if done else ("Assistir à luta" if _side == -1 else "Entrar na luta")), "PrimaryButton", _open))
