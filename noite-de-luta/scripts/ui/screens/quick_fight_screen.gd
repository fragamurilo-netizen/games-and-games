extends BaseScreen
## Uma dupla fora da carreira. A escolha fica nesta tela e a transmissão
## recebe uma cópia dos dois atletas a cada nova luta.
const Model := preload("res://scripts/systems/athlete_preset.gd")
const Edit := preload("res://scripts/systems/career_edit.gd")

var _pool := GameWorld.new()
var _pair: Array[Fighter] = []
var _division := "M70"
var _rounds := 3
var _side := 0
var _ring := false
var _view := "2d"


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = I18n.t("Luta rápida")
	screen_subtitle = I18n.t("Exibição")
	show_nav = false
	_view = "octagon3d" if not AppSettings.no_rigs and AppSettings.fight_view == "octagon3d" else "2d"
	_pool.rng.randomize()
	_pair = [_make("muay_thai"), _make("wrestling")]


func _make(school: String) -> Fighter:
	var f := FighterGenerator.make(_pool, _division, 76.0, _pool.rng.randi_range(23, 32), false, "", school)
	_pool.fighters[f.id] = f
	return f


func _change_division(key: String) -> void:
	if key == _division:
		return
	_division = key
	_pool.fighters.clear()
	for i in 2:
		_pair[i] = _make(_pair[i].base)
	refresh()


func _choose(i: int, key: String) -> void:
	_pool.fighters.erase(_pair[i].id)
	_pair[i] = _make(key)
	refresh()


func _select(i: int) -> void:
	var v := UIKit.vbox(UITokens.S2)
	v.add_child(UIKit.section_header(I18n.t("Canto vermelho" if i == 0 else "Canto azul")))
	v.add_child(UIKit.button(I18n.t("Editar atleta"), "PrimaryButton", func():
		UIManager.close_modal()
		UIManager.push("career_editor", {"fighter": _pair[i].id, "exhibition": _pool})))
	v.add_child(UIKit.button(I18n.t("Sortear atleta"), "InkButton", func():
		UIManager.close_modal()
		_choose(i, "")))
	var files := Model.files()
	if not files.is_empty():
		v.add_child(UIKit.section_header(I18n.t("Meus modelos")))
		var any := false
		for file: String in files:
			var p := Model.load_file(Model.DIRECTORY.path_join(file))
			if p.is_empty() or p.sexo != _pair[i].sex:
				continue
			any = true
			var select := UIKit.button(p.nome, "GhostButton", _use_model.bind(i, p))
			select.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			select.clip_text = true
			select.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			v.add_child(select)
		if not any:
			v.add_child(UIKit.label(I18n.t("Nenhum modelo compatível com esta divisão."), "Meta", true))
	v.add_child(UIKit.section_header(I18n.t("Gerar atleta por estilo")))
	var items := []
	for key: String in Styles.bases():
		items.append([key, Styles.name(key)])
	v.add_child(PickSheet.grid(items, _pair[i].base, func(key: String):
		UIManager.close_modal()
		_choose(i, key), 3 if UILayout.is_landscape() else 2))
	UIManager.show_modal(v, true)


func _use_model(i: int, p: Dictionary) -> bool:
	var f := _pair[i]
	var edit := Edit.begin(_pool, "fighter", f.id)
	var changes := Model.prepare(_pool, edit, f, p, Model.GROUPS.keys())
	if not changes.error.is_empty():
		UIManager.toast(changes.error)
		return false
	# O modelo já passou pelas regras do editor, incluindo o peso da divisão.
	Edit._apply_athlete(_pool, f, p.ficha)
	f.look = changes.visual.look
	f.family_first = p.nome == f.last + " " + f.first
	UIManager.close_modal()
	refresh()
	return true


func on_show() -> void:
	# O editor do cartaz não muda a revisão da carreira.
	refresh()


func refresh() -> void:
	var c := reset()
	var wide := UILayout.is_landscape()
	var compact := wide and UILayout.viewport.y < 680
	c.add_theme_constant_override(&"separation", UITokens.S2)
	var left := UIKit.vbox(UITokens.S1 if compact else UITokens.S2)
	var right := UIKit.vbox(UITokens.S1 if compact else UITokens.S2)
	if wide:
		var row := UIKit.hbox(UITokens.S5)
		c.add_child(row)
		for column: VBoxContainer in [left, right]:
			column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(column)
	else:
		c.add_child(left)
		c.add_child(right)
	var height := 150 if compact else clampi(roundi(UILayout.viewport.y * (0.35 if wide else 0.2)), 220, 430)
	left.add_child(FightKit.faceoff(_pool, _pair[0], _pair[1], height))
	var stats := UIKit.hbox(UITokens.S2)
	var buttons := UIKit.hbox(UITokens.S2)
	for i in 2:
		var f := _pair[i]
		var line := UIKit.fit_font(UIKit.label(I18n.t("Nível %d") % f.level() + "  ·  " + Fmt.height(f.height_cm), "Meta"), UITokens.F_CAPTION)
		line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_RIGHT
		stats.add_child(line)
		var who := I18n.t("Canto vermelho" if i == 0 else "Canto azul")
		var choose := PickSheet.button(Styles.short(f.base), _select.bind(i), false, who)
		choose.draw.connect(func(): choose.draw_rect(Rect2(0, 0, 4, choose.size.y), FightHud.corner_color(i)))
		buttons.add_child(choose)
	left.add_child(stats)
	left.add_child(buttons)
	var div := "%s  ·  %s" % [Matchmaker.division_short(_division), Fmt.kg(DataDB.division(_division).limit_kg)]
	right.add_child(UIKit.setting(I18n.t("Categoria"), PickSheet.button(div, func():
		PickSheet.divisions("", _division, _change_division))))
	right.add_child(UIKit.setting(I18n.t("Rounds"), UIKit.segment([["1","1"],["3","3"],["5","5"]], str(_rounds), func(key: String): _rounds = int(key))))
	right.add_child(UIKit.setting(I18n.t("Arena"), UIKit.segment([["cage","Grade"],["ring","Ringue"]], "ring" if _ring else "cage", func(key: String):
		_ring = key == "ring"
		refresh())))
	right.add_child(UIKit.label(I18n.t("Tóquio  ·  Julgamento da luta inteira" if _ring else "São Paulo  ·  Pontos por round"), "Meta", true))
	right.add_child(UIKit.setting(I18n.t("Câmera"), UIKit.segment([["2d","2D"],["octagon3d","3D"]], _view, func(key: String): _view = key)))
	right.add_child(UIKit.section_header(I18n.t("Controle")))
	right.add_child(UIKit.segment([["0","Vermelho"],["1","Azul"],["-1","Assistir"]], str(_side), func(key: String): _side = int(key)))
	footer().add_child(UIKit.button(I18n.t("Começar luta"), "PrimaryButton", _start))


func _match() -> GameWorld:
	var w := GameWorld.new()
	w.seed = _pool.rng.randi()
	w.rng.seed = w.seed
	for f: Fighter in _pair:
		var guest := Fighter.from_dict(f.to_dict().duplicate(true))
		guest.team_id = -1
		w.fighters[guest.id] = guest
	w.next_id = _pool.next_id
	var ev := FightEvent.new()
	ev.id = w.new_id()
	ev.tier = 1
	ev.name = I18n.t("CagePulse  ·  Exibição")
	ev.city = "Tóquio" if _ring else "São Paulo"
	ev.nation = "JPN" if _ring else "BRA"
	ev.slots = 1
	w.events[ev.id] = ev
	var b := Bout.new()
	b.id = w.new_id()
	b.a = _pair[0].id
	b.b = _pair[1].id
	b.event_id = ev.id
	b.rounds = _rounds
	b.division = _division
	b.main_event = true
	ev.bouts.append(b.id)
	w.bouts[b.id] = b
	return w


func _start() -> void:
	var w := _match()
	UIManager.push("fight", {"exhibition": w, "bout": w.bouts.keys()[0], "control": _side, "view": _view, "spectator": true})
