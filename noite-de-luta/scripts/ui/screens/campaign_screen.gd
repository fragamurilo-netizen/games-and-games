extends BaseScreen
## A Chamada. Uma história independente dos espaços de carreira.
## Somente o motor da campanha avança o capítulo ou remunera uma luta.
const Run := preload("res://scripts/systems/campaign_run.gd")
const Story := preload("res://scripts/systems/campaign_story.gd")
const Film := preload("res://scripts/ui/components/campaign_film.gd")
const Stage := preload("res://scripts/ui/components/campaign_stage.gd")
const K := preload("res://scripts/ui/components/campaign_kit.gd")
const Kit := preload("res://scripts/ui/pc/pc_kit.gd")
const Figure := preload("res://scripts/ui/components/athlete_figure.gd")
const DIVS := ["M57","M61","M66","M70","M77","M84","M93","M120","F52","F57","F61","F66"]
const BASES := ["mma","boxe","muay_thai","wrestling","bjj","kickboxing","judo","sambo"]
const RESULTS := {"win":"Vitória", "loss":"Derrota", "draw":"Empate", "nc":"Sem resultado"}

var _canvas := Control.new()
var _run: Run
var _live: GameWorld
var _portraits := GameWorld.new()
var _film: Film
var _page := "cover"
var _before_log := "cover"
var _auto := true
var _dirty := false
var _opening_fight := false
var _view := "octagon3d"
var _walk := true
var _pick_seed := 42416
var _division := "M77"
var _base := "boxe"
var _nation := "BRA"
var _custom := []
var _newcomer: Fighter
var _victory := 0
var _physique := 0
var _wide := false
var _short := false
var _gutter := 30
var _sheet: VBoxContainer
var _saving_problem := false


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = I18n.t("Campanha")
	show_top = false
	show_nav = false
	show_money = false
	intro_enabled = false
	fit_content = false
	get_node("Body").hide()
	add_child(_canvas)
	_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas.clip_contents = true
	_view = "2d" if AppSettings.no_rigs else ("octagon3d" if AppSettings.fight_view == "octagon3d" else "2d")
	_walk = not AppSettings.reduce_motion
	_auto = not AppSettings.reduce_motion
	_run = Run.restore()
	_saving_problem = _run == null and FileAccess.file_exists(Run.FILE)
	_newcomer = Run.prospect(_pick_seed, _division, _base, _nation)
	_newcomer.look["victory"] = _victory
	_newcomer.look["physique"] = _physique


func on_show() -> void:
	_opening_fight = false
	if _live != null:
		# A chamada da tela da luta normalmente já salvou o desfecho.
		# Este caminho também atende à volta direta de uma exibição.
		if _run.state.phase == "fight":
			_settled(_live)
		_live = null
		_page = "run"
	refresh()


func on_hide() -> void:
	if _film != null:
		_auto = _film._auto
	if _dirty:
		_save()


func _leave() -> void:
	if _dirty and not _save():
		UIManager.confirm(I18n.t("Sair sem salvar?"), I18n.t("O jogo não conseguiu gravar a última etapa. Cancele para tentar salvar de novo."), I18n.t("Sair sem salvar"), UIManager.back, true)
	else:
		UIManager.back()


func editor_back() -> bool:
	match _page:
		"cover":
			_leave()
		"history":
			_show_page(_before_log)
		_:
			_show_page("cover")
	return true


func _show_page(next: String) -> void:
	_page = next
	refresh()


func refresh() -> void:
	if not is_inside_tree():
		return
	# A mudança de orientação não consome falas nem escolhe respostas.
	var carry := {}
	if is_instance_valid(_film):
		_auto = _film._auto
		if _page == "run" and _film._running:
			carry = {"line":_film._line, "answer":_film._reply, "waiting":_film._waiting}
	_film = null
	UIKit.clear(_canvas)
	_wide = UILayout.viewport.x >= 920 and UILayout.viewport.x > UILayout.viewport.y * 1.08
	_short = UILayout.viewport.y < 740
	_gutter = clampi(roundi(UILayout.viewport.x * .05), 22, 136)
	var bg := Kit.strip(K.INK)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas.add_child(bg)
	match _page:
		"cover":
			_cover()
		"create":
			_create()
		"history", "credits":
			_history()
		"run":
			match _run.state.phase:
				"opening", "weigh", "after", "end":
					_scene(carry)
				"offer":
					_offers()
				"camp":
					_training()
				"fight":
					_card()
				"recap":
					_report()
	if _dirty:
		_unsaved()
	_focus.call_deferred()


func _focus() -> void:
	if not is_inside_tree() or UIManager.current() != self or UIManager.has_modal():
		return
	var target := _canvas.find_child("PCDefault", true, false) as Button
	if target != null and target.is_visible_in_tree():
		target.grab_focus()
		# Ao montar o formulário, o foco inicial precisa manter visível
		# também a identificação do adversário no alto do cartão.
		if is_instance_valid(_sheet) and _sheet.is_ancestor_of(target):
			_sheet.get_parent().set_deferred("scroll_vertical", 0)


func _save() -> bool:
	_dirty = not _run.save()
	return not _dirty


func _retry() -> void:
	_save()
	refresh()


func _unsaved() -> void:
	var msg := K.action(I18n.t("Falha ao salvar · Tentar de novo"), _retry, true, 49, true)
	msg.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE)
	_canvas.add_child(msg)


func _commit(ok: bool) -> void:
	if not ok:
		UIManager.toast(I18n.t("Não foi possível concluir a etapa."))
		return
	_save()
	_show_page("run")


func _scene(carry: Dictionary) -> void:
	_film = Film.new()
	_film.setup(_run, _auto)
	_film.leave.connect(_show_page.bind("cover"))
	_film.finished.connect(_next_phase)
	_canvas.add_child(_film)
	if not carry.is_empty():
		if carry.waiting or carry.answer != "":
			_film._choices()
			for opt: Dictionary in _film._replies:
				if opt.id == carry.answer:
					_film._answer(opt)
					break
		if not carry.waiting:
			_film._line = clampi(carry.line, 0, _film._scene.lines.size()-1)
			_film._show_line(_film._scene.lines[_film._line])


func _next_phase(reply := "") -> void:
	if _run.state.phase == "end":
		_show_page("credits")
		return
	_commit(_run.advance(reply))


func _archive() -> void:
	_before_log = _page
	_show_page("history")


func _begin() -> void:
	_pick_seed = randi()
	_custom = []
	_regenerate()


func _start() -> void:
	if _run != null or _saving_problem:
		UIManager.confirm(I18n.t("Substituir campanha?"), I18n.t("A nova história ocupará o lugar da anterior. As carreiras continuam em seus espaços."), I18n.t("Começar de novo"), _start_now, true)
	else:
		_start_now()


func _start_now() -> void:
	var fresh: Run = Run.create(_newcomer, _pick_seed)
	if fresh == null or not fresh.save():
		UIManager.toast(I18n.t("Não foi possível salvar a campanha."))
		return
	_dirty = false
	_saving_problem = false
	_run = fresh
	_show_page("run")


func _settled(world: GameWorld) -> void:
	if _live == world and _run.state.phase == "fight" and _run.record(world):
		if not _save():
			UIManager.toast(I18n.t("Falha ao salvar a campanha. Volte à campanha para tentar de novo."))


func _fight(side: int) -> void:
	if _opening_fight or _run.state.phase != "fight":
		return
	if _dirty and not _save():
		refresh()
		return
	_live = _run.card_for()
	if _live == null or _live.bouts.is_empty():
		UIManager.toast(I18n.t("Não foi possível montar o combate."))
		return
	_opening_fight = true
	UIManager.push("fight", {"exhibition":_live,"bout":_live.bouts.keys()[0],"spectator":true,"control":side,
			"view":_view,"campaign_walk":_walk,"campaign_result":_settled})


func _background(path: String, shade := .85) -> void:
	var pic := TextureRect.new()
	pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.texture = load("res://assets/ui/menu/" + path + ".png")
	_canvas.add_child(pic)
	var wash := Kit.strip(Color(K.INK,shade))
	wash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas.add_child(wash)


func _cover() -> void:
	var f: Fighter = _run.hero() if _run else _newcomer
	if not AppSettings.no_rigs:
		var stage := Stage.new()
		stage.setup("locker", f, null, _pick_seed if not _run else int(_run.state.seed))
		stage.shot(0,"cover")
		stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_canvas.add_child(stage)
	else:
		_background("encarada", .16)
	if _wide:
		var matte := Control.new()
		matte.mouse_filter = Control.MOUSE_FILTER_IGNORE
		matte.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		matte.anchor_right = .75
		_canvas.add_child(matte)
		Kit.gradient(matte, K.INK, Color(K.INK, 0.))
	K.shade(_canvas, true, 0., .27, .76)
	K.shade(_canvas, false, .34 if not _wide else .60, 1., .99)
	var left := UIKit.vbox(12)
	var m := UIKit.margin(left,_gutter,20 if _short else 35,_gutter,28 if _short else 56)
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if _wide:
		m.anchor_right = .55
	_canvas.add_child(m)
	var back := K.slim(I18n.t("Voltar"), _leave)
	var mark := UIKit.hbox(16)
	mark.add_child(back)
	mark.add_child(Kit.strip(K.GOLD, 3, 17))
	mark.add_child(K.tag(I18n.t("Campanha"),19,K.PAPER))
	left.add_child(mark)
	left.add_child(UIKit.spacer())
	left.add_child(K.tag(I18n.t("CagePulse MMA"), 21))
	left.add_child(K.title(I18n.t("A Chamada"), 84 if not _wide else clampi(int(UILayout.viewport.x * .081), 84, 162)))
	if _run == null:
		left.add_child(K.text(I18n.t("Cinco da manhã. Você abre a academia. O telefone toca antes de acenderem as luzes."), 24 if _short else 28, K.PAPER, true))
		if _saving_problem:
			left.add_child(K.text(I18n.t("Não foi possível ler a campanha salva."), 20, K.HOT, true))
	else:
		left.add_child(K.chapters(_run.state.stage))
		left.add_child(K.title("%s   /   %s" % [f.display_name(), f.record_text()], 33))
		left.add_child(K.text("%02d   ·   %s" % [_run.state.stage + 1, _run.title()] if _run.state.phase != "end" else I18n.t("Epílogo"), 24, K.PAPER))
		if _run.recovered:
			left.add_child(K.text(I18n.t("Abrimos a cópia de segurança."), 18, K.GOLD, true))
	left.add_child(UIKit.gap(4))
	var play := K.action(I18n.t("Criar atleta" if not _run else "Continuar"), _begin if not _run else _show_page.bind("run"), true, 65)
	play.name = "PCDefault"
	left.add_child(play)
	if _run:
		var row := UIKit.hbox(10)
		row.add_child(K.action(I18n.t("Meu cartel"), _archive, false, 50, true))
		row.add_child(K.action(I18n.t("Nova campanha"), _begin, false, 50, true))
		left.add_child(row)


func _top(topic: String, title: String, back: Callable, stats := false) -> VBoxContainer:
	var compact := _short or not _wide
	var panel := UIKit.vbox(12 if compact else 20)
	var frame := UIKit.margin(panel, _gutter, 16 if compact else 26, _gutter, 20 if compact else 32)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas.add_child(frame)
	var bar := UIKit.hbox(14)
	bar.add_child(K.slim(I18n.t("Voltar" if not stats else "Menu"),back))
	var cap := UIKit.vbox(1)
	cap.size_flags_horizontal = K.WIDE
	cap.add_child(K.tag(topic, 16 if _short else 18))
	cap.add_child(K.title(title, 36 if _short else 45))
	bar.add_child(cap)
	if stats:
		if _wide:
			var club := UIKit.vbox(1)
			club.size_flags_horizontal = K.WIDE
			club.size_flags_stretch_ratio = .70
			var f := _run.hero()
			club.add_child(K.tag("%s   /   %s" % [f.display_name(),f.record_text()],16,K.PAPER))
			club.add_child(K.tag(I18n.t("Semana %d") % _run.state.week + "    ·    " + Fmt.money(_run.state.cash),16,K.GRAY))
			bar.add_child(club)
		bar.add_child(K.slim(I18n.t("Cartel"),_archive))
	panel.add_child(bar)
	panel.add_child(K.chapters(_run.state.stage) if stats else Kit.strip(K.RULE))
	var sc := ScrollContainer.new()
	sc.follow_focus = true
	sc.scroll_deadzone = 16
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = K.WIDE
	panel.add_child(sc)
	_sheet = UIKit.vbox(12 if compact else 18)
	_sheet.size_flags_horizontal = K.WIDE
	_sheet.size_flags_vertical = K.WIDE
	sc.add_child(_sheet)
	return panel


func _part(title: String) -> VBoxContainer:
	return _top("%02d  /  08     %s" % [_run.state.stage+1,_run.title().to_upper()],title,_show_page.bind("cover"),true)


func _figure(f: Fighter, corner := 0, guard := true) -> Control:
	var box := Control.new()
	box.size_flags_horizontal = K.WIDE
	box.size_flags_vertical = K.WIDE
	box.clip_contents = true
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var actor := Figure.new(corner)
	actor.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	actor.anchor_bottom = 1.42
	box.add_child(actor)
	actor.show_athlete(_portraits, f, guard)
	return box


static func _style(key: String) -> String:
	return I18n.t("MMA") if key == "mma" else I18n.t(Styles.name(key))


static func _weight(code: String) -> String:
	var d := DataDB.division(code)
	return "%s  ·  %s kg  /  %s" % [I18n.t(d.name), Fmt.dec(d.limit_kg,1), I18n.t("Feminino" if d.sex=="f" else "Masculino")]


func _regenerate() -> void:
	_newcomer = Run.prospect(_pick_seed, _division, _base, _nation)
	_newcomer.look["victory"] = _victory
	_newcomer.look["physique"] = _physique
	if not _custom.is_empty():
		_newcomer.first = _custom[0]
		_newcomer.last = _custom[1]
		_newcomer.family_first = false
	_show_page("create")


func _shuffle() -> void:
	_pick_seed = randi()
	_regenerate()


func _name_sheet() -> void:
	var form := UIKit.vbox(14)
	form.add_child(K.title(I18n.t("Nome de luta"), 32))
	var fields := []
	for pair: Array in [[I18n.t("Nome"),_newcomer.first],[I18n.t("Sobrenome"),_newcomer.last]]:
		var edit := LineEdit.new()
		edit.placeholder_text = pair[0]
		edit.text = pair[1]
		edit.max_length = 22
		edit.custom_minimum_size.y = 60
		fields.append(edit)
		form.add_child(edit)
	form.add_child(K.action(I18n.t("Confirmar"), func():
		var first: String = fields[0].text.strip_edges()
		var last: String = fields[1].text.strip_edges()
		if first.is_empty() or last.is_empty():
			UIManager.toast(I18n.t("Preencha o nome e o sobrenome."))
			return
		_custom = [first,last]
		UIManager.close_modal()
		_regenerate(), true))
	form.add_child(K.action(I18n.t("Cancelar"), UIManager.close_modal))
	UIManager.show_modal(form)


func _select(field: String, title: String, keys: Array) -> void:
	var form := UIKit.vbox(9)
	form.add_child(K.tag(title))
	form.add_child(K.action(I18n.t("Cancelar"), UIManager.close_modal, false, 48, true))
	var grid := GridContainer.new()
	grid.columns = 1 if field in ["_division","_victory"] else 2
	grid.add_theme_constant_override(&"h_separation", 8)
	grid.add_theme_constant_override(&"v_separation", 8)
	form.add_child(grid)
	for key: String in keys:
		var label: String
		var value: Variant = key
		match field:
			"_division": label = _weight(key)
			"_nation": label = DataDB.nation_name(key)
			"_victory":
				label = I18n.t(key)
				value = RosterLook.VICTORIES.find(key)
			_: label = _style(key)
		var b := K.action(label, func():
			set(field,value)
			UIManager.close_modal()
			_regenerate(), value == get(field), 54, true)
		b.clip_text = true
		grid.add_child(b)
	UIManager.show_modal(form)


func _edit_row(label: String, value: String, cb: Callable) -> Control:
	var row := UIKit.hbox(12)
	var col := UIKit.vbox(0)
	col.size_flags_horizontal = K.WIDE
	col.add_child(K.tag(label, 15, K.GRAY))
	col.add_child(K.title(value, 23 if _short else 27))
	row.add_child(col)
	row.add_child(K.text("›", 38, K.GOLD))
	return K.option(UIKit.margin(row,18,6,18,8), value, cb)


func _body_studio() -> void:
	preload("res://scripts/ui/components/physique_studio.gd").new().open(_portraits, _newcomer, _set_body)


func _set_body(index: int) -> void:
	_physique = index
	_regenerate()


func _create() -> void:
	_background("academia", .64)
	var panel := _top(I18n.t("A Chamada"),I18n.t("Crie seu atleta"),_show_page.bind("cover"))
	var row: BoxContainer = UIKit.hbox(46) if _wide else UIKit.vbox(12)
	row.size_flags_vertical = K.WIDE
	_sheet.add_child(row)
	var f := _newcomer
	var portrait := _figure(f)
	portrait.custom_minimum_size.y = 276 if _wide else 178
	row.add_child(portrait)
	var form := UIKit.vbox(9 if _short else 13)
	form.size_flags_horizontal = K.WIDE
	form.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(form)
	form.add_child(_edit_row(I18n.t("Nome"),f.display_name(),_name_sheet))
	form.add_child(_edit_row(I18n.t("País"),DataDB.nation_name(f.nation),_select.bind("_nation",I18n.t("País"),DataDB.fight_nations().keys())))
	form.add_child(_edit_row(I18n.t("Categoria"),_weight(f.division),_select.bind("_division",I18n.t("Categoria"),DIVS)))
	var choices := UIKit.hbox(10)
	var base := _edit_row(I18n.t("Base"),_style(f.base),_select.bind("_base",I18n.t("Base"),BASES))
	var build := _edit_row(I18n.t("Físico"),I18n.t(AthleteAnatomy.PHYSIQUES[_physique]),_body_studio)
	build.name = "Physique"
	base.size_flags_stretch_ratio = .9
	choices.add_child(base)
	choices.add_child(build)
	form.add_child(choices)
	var victory := _edit_row(I18n.t("Comemoração"),I18n.t(RosterLook.VICTORIES[_victory]),_select.bind("_victory",I18n.t("Comemoração"),RosterLook.VICTORIES))
	victory.name = "Victory"
	form.add_child(victory)
	var stats := UIKit.hbox(14)
	for key: String in ["maos","queda","finalizacao","cardio"]:
		stats.add_child(K.score(I18n.t(Fighter.ATTR_NAMES[key]),str(roundi(f.attrs[key])),K.PAPER,24))
	form.add_child(stats)
	var actions := UIKit.hbox(10)
	actions.add_child(K.action(I18n.t("Sortear visual"),_shuffle,false,58,true))
	var begin := K.action(I18n.t("Começar"),_start,true,58)
	begin.name = "PCDefault"
	actions.add_child(begin)
	panel.add_child(actions)


func _pick_offer(i: int) -> void:
	_commit(_run.choose(i))


func _pick_camp(i: int) -> void:
	_commit(_run.train(i))


func _offers() -> void:
	_background("arena",.82)
	_part(I18n.t("Escolha a proposta"))
	var rows: BoxContainer = UIKit.hbox(22) if _wide else UIKit.vbox(12)
	rows.size_flags_vertical = K.WIDE
	_sheet.add_child(rows)
	var deals := _run.options()
	for i in deals.size():
		var info: Dictionary = deals[i]
		var rival := _run.opponent(i)
		var tone := K.HOT if info.risk else K.GOLD
		var col := UIKit.vbox(5 if not _wide else (9 if _short else 14))
		col.size_flags_vertical = K.WIDE
		var head := UIKit.hbox(12)
		head.add_child(K.tag(info.title,18,tone))
		head.add_child(K.text(I18n.t("%d semanas") % info.weeks,21))
		col.add_child(head)
		var face := UIKit.hbox(6)
		face.size_flags_vertical = K.WIDE
		var athlete := _figure(rival,1)
		athlete.custom_minimum_size.y = 128 if not _wide else (132 if _short else 172)
		athlete.size_flags_stretch_ratio = .66
		face.add_child(athlete)
		var bio := UIKit.vbox(4)
		bio.size_flags_horizontal = K.WIDE
		bio.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bio.add_child(K.tag(rival.first,18,K.GRAY))
		bio.add_child(K.title(rival.last,38 if _short or not _wide else 47))
		bio.add_child(K.text("%s   /   %s" % [rival.record_text(),_style(rival.base)],20,K.PAPER,true))
		bio.add_child(K.tag(I18n.t("Nível %d") % rival.level(),16,tone))
		face.add_child(bio)
		col.add_child(face)
		col.add_child(Kit.strip(K.RULE))
		col.add_child(K.tag(info.event,16))
		col.add_child(K.text(info.desc,21 if _wide else 19,K.PAPER,true))
		var pay := UIKit.hbox(9)
		pay.add_child(K.score(I18n.t("Bolsa"), Fmt.money(info.pay),K.PAPER,26))
		pay.add_child(K.score(I18n.t("Público potencial"),Fmt.thousands(info.fans),K.PAPER,26))
		col.add_child(pay)
		var choose := K.action(I18n.t("Aceitar proposta"), _pick_offer.bind(i), i==0, 54, true)
		choose.name = "PCDefault" if i == 0 else "ShortNotice"
		choose.accessibility_name = I18n.t("Aceitar") + " · " + info.title + " · " + rival.display_name()
		col.add_child(choose)
		var option := Kit.panel(UIKit.margin(col,21,16 if _wide else 9,21,17 if _wide else 9),Color("#151B23ED"))
		option.size_flags_horizontal = K.WIDE
		option.size_flags_vertical = K.WIDE
		rows.add_child(option)


func _training() -> void:
	_background("academia",.82)
	_part(I18n.t("Plano de treino"))
	var hero := _run.hero()
	var foe := _run.rival()
	var preview := UIKit.hbox(16)
	var matchup := UIKit.vbox(2)
	matchup.size_flags_horizontal = K.WIDE
	matchup.size_flags_stretch_ratio = 1.45
	matchup.add_child(K.tag(I18n.t("%d semanas") % _run.event().weeks, 17))
	matchup.add_child(K.title("%s   ×   %s" % [hero.short_name(),foe.short_name()],32))
	preview.add_child(matchup)
	var strain := K.score(I18n.t("Desgaste atual"),"%d%%" % roundi(_run.state.fatigue),K.HOT,28)
	strain.size_flags_stretch_ratio = .76
	preview.add_child(strain)
	_sheet.add_child(preview)
	var grid := GridContainer.new()
	grid.columns = 2 if _wide else 1
	grid.add_theme_constant_override(&"h_separation",14)
	grid.add_theme_constant_override(&"v_separation",14 if _wide else 9)
	grid.size_flags_vertical = K.WIDE
	_sheet.add_child(grid)
	var camps := _run.camps()
	for i in camps.size():
		var camp: Dictionary = camps[i]
		var block := UIKit.vbox(6 if _wide else 4)
		block.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var row := UIKit.hbox(12)
		row.add_child(K.text("0%d" % (i+1),20,K.GOLD, false,810))
		row.add_child(K.title(camp.title,30 if _short or not _wide else 35))
		row.add_child(K.text("›",32,K.PAPER))
		block.add_child(row)
		block.add_child(K.text(camp.desc,21,K.GRAY,true))
		block.add_child(K.text(camp.effect,21,K.GOLD,true,750))
		block.add_child(K.meter(camp.fatigue * .01, K.HOT))
		var slot := K.option(UIKit.margin(block,22,13 if _wide else 10,22,14 if _wide else 10),camp.title,_pick_camp.bind(i))
		slot.size_flags_vertical = K.WIDE
		slot.get_child(1).name = "PCDefault" if i == 0 else "Camp%d" % i
		grid.add_child(slot)
	var compare := UIKit.hbox(10)
	for key: String in ["maos","queda","def_queda","cardio"]:
		var label := I18n.t("Def. quedas") if key == "def_queda" and not _wide else I18n.t(Fighter.ATTR_NAMES[key])
		compare.add_child(K.score(label, "%d   /   %d" % [roundi(hero.attrs[key]), roundi(foe.attrs[key])],K.PAPER,23))
	_sheet.add_child(K.tag(I18n.t("Você  /  Adversário"),16,K.GRAY))
	_sheet.add_child(compare)


func _toggle_walk() -> void:
	_walk = not _walk
	refresh()


func _toggle_view() -> void:
	if AppSettings.only_3d():
		AppSettings.set_player_camera(AppSettings.player_camera + 1)
	else:
		_view = "2d" if _view == "octagon3d" else "octagon3d"
	refresh()


func _card() -> void:
	_background("arena",.53)
	K.shade(_canvas,false,.42,.93)
	var event := _run.event()
	var panel := _part(event.event)
	var line := UIKit.hbox(14)
	var details := "%s   /   %d × 5 MIN" % [event.city, event.rounds]
	line.add_child(K.tag(details,17,K.PAPER))
	if not _short:
		line.add_child(K.tag(I18n.t("Disputa de cinturão") if event.belt else _weight(_run.hero().division),16))
	_sheet.add_child(line)
	var pair := UIKit.hbox(14)
	pair.size_flags_vertical = K.WIDE
	_sheet.add_child(pair)
	for i in 2:
		var f := _run.hero() if i==0 else _run.rival()
		var col := UIKit.vbox(4)
		col.size_flags_horizontal = K.WIDE
		var fig := _figure(f,i)
		fig.custom_minimum_size.y = 176 if _wide else 280
		col.add_child(fig)
		col.add_child(Kit.strip(Color("#F13B4E" if i == 0 else "#5987F2"),0,5))
		col.add_child(K.tag(I18n.t("Seu canto" if i==0 else "Adversário"),17,K.PAPER))
		col.add_child(K.title(f.display_name(), 38 if _short or not _wide else 54))
		col.add_child(K.text("%s   ·   %s" % [f.record_text(),_style(f.base)],20,K.GRAY,true))
		pair.add_child(col)
	if int(_run.state.fatigue) > 0 or int(_run.state.rivalry) > 0:
		_sheet.add_child(K.tag(I18n.t("Desgaste %d%%   /   Rivalidade %d%%") % [roundi(_run.state.fatigue),_run.state.rivalry],17,K.GOLD))
	var buttons: BoxContainer = UIKit.hbox(10) if _wide else UIKit.vbox(10)
	if not AppSettings.no_rigs:
		var pref := UIKit.hbox(10)
		pref.add_child(K.action(I18n.t(AppSettings.PLAYER_CAMERAS[AppSettings.player_camera]) if AppSettings.only_3d() else ("3D" if _view == "octagon3d" else "2D"),_toggle_view,false,54,true))
		if not AppSettings.reduce_motion:
			pref.add_child(K.action(I18n.t("Com entrada" if _walk else "Sem entrada"), _toggle_walk,false,54,true))
		buttons.add_child(pref)
	var acts := UIKit.hbox(10)
	acts.size_flags_horizontal = K.WIDE
	var watch := K.action(I18n.t("Assistir"),_fight.bind(-1),false,60,true)
	watch.name = "Watch"
	acts.add_child(watch)
	var play := K.action(I18n.t("Lutar"),_fight.bind(0),true,60)
	play.name = "PCDefault"
	acts.add_child(play)
	buttons.add_child(acts)
	panel.add_child(buttons)


func _position(rank: int) -> String:
	if rank < 0:
		return I18n.t("Campeã" if _run.hero().is_female() else "Campeão")
	return "#%d" % rank if rank > 0 else (I18n.t("Sob contrato") if _run.state.signed else I18n.t("Regional"))


func _totals() -> Control:
	var line := UIKit.hbox(13)
	line.add_child(K.score(I18n.t("Cartel"),_run.hero().record_text()))
	line.add_child(K.score(I18n.t("Ranking"),_position(_run.state.rank),K.GOLD))
	line.add_child(K.score(I18n.t("Fãs"), Fmt.thousands(_run.state.fans)))
	if _wide:
		line.add_child(K.score(I18n.t("Ganhos"), Fmt.money(_run.state.cash)))
	return line


func _report() -> void:
	_background("arena", .82)
	var log: Dictionary = _run.state.log.back()
	var panel := _part(I18n.t(RESULTS[log.result]))
	var row: BoxContainer = UIKit.hbox(34) if _wide else UIKit.vbox(12)
	row.size_flags_vertical = K.WIDE
	_sheet.add_child(row)
	var athlete := _figure(_run.hero(),0,false)
	athlete.custom_minimum_size.y = 214
	athlete.size_flags_stretch_ratio = .61
	row.add_child(athlete)
	var data := UIKit.vbox(12)
	data.size_flags_horizontal = K.WIDE
	data.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(data)
	data.add_child(K.tag("%s   /   R%d    %s" % [log.event, log.round,log.method]))
	data.add_child(K.title("%s   ×   %s" % [_run.hero().short_name(),_run.rival().short_name()],44))
	data.add_child(Kit.strip(K.RULE))
	var gain := UIKit.hbox(10)
	gain.add_child(K.score(I18n.t("Bolsa"),Fmt.money(log.pay-log.bonus)))
	gain.add_child(K.score(I18n.t("Bônus"),Fmt.money(log.bonus)))
	gain.add_child(K.score(I18n.t("Novos fãs"),"+" + Fmt.thousands(log.fans), K.GOLD))
	data.add_child(gain)
	data.add_child(_totals())
	if _run.state.losses == 2:
		data.add_child(K.text(I18n.t("Duas derrotas seguidas. Outra derrota encerra a campanha."),22,K.HOT,true))
	elif _run.state.losses < 3 and not (log.stage == 7 and log.result == "win"):
		data.add_child(K.text(I18n.t("Descanso até a próxima oferta") + "    /    " + I18n.t("%d semanas") % log.get("rest",0),21,K.GRAY,true))
	var go := K.action(I18n.t("Continuar"),_next_phase,true,62)
	go.name = "PCDefault"
	panel.add_child(go)


func _history() -> void:
	_background("academia",.89)
	var epilogue := _page == "credits"
	var cap := I18n.t("Defesa do cinturão" if _run.state.ending == "defended" else "Fim da campanha") if epilogue else I18n.t("Meu cartel")
	var panel := _top(cap, _run.hero().display_name(), _show_page.bind("cover") if epilogue else editor_back)
	_sheet.add_child(K.chapters(_run.state.stage))
	_sheet.add_child(_totals())
	_sheet.add_child(K.tag("%s   /   %s" % [I18n.t("Ganhos"), Fmt.money(_run.state.cash)],18))
	if _run.state.log.is_empty():
		_sheet.add_child(K.text(I18n.t("Sua primeira luta na campanha aparecerá aqui."),23,K.GRAY,true))
	for i in range(_run.state.log.size()-1,-1,-1):
		var row: Dictionary = _run.state.log[i]
		var info := UIKit.vbox(2)
		info.size_flags_horizontal = K.WIDE
		info.add_child(K.tag(row.event,16,K.GRAY))
		info.add_child(K.title(row.rival,27))
		var result := UIKit.vbox(2)
		result.size_flags_horizontal = K.WIDE
		result.size_flags_stretch_ratio = .72
		result.add_child(K.tag(I18n.t(RESULTS[row.result]),16,K.HOT if row.result == "loss" else K.GOLD))
		result.add_child(K.title("%s   /   R%d" % [row.method,row.round],24))
		var strip := UIKit.hbox(12)
		strip.add_child(info)
		strip.add_child(result)
		if _wide:
			strip.add_child(K.score(I18n.t("Pagamento"), Fmt.money(row.pay),K.PAPER,24))
		_sheet.add_child(Kit.panel(UIKit.margin(strip,16,12,16,12),Color("#171C22E8")))
	var go := K.action(I18n.t("Rever epílogo" if epilogue else "Voltar"),_show_page.bind("run") if epilogue else editor_back,true)
	go.name = "PCDefault"
	if epilogue:
		var row := UIKit.hbox(12)
		row.add_child(go)
		row.add_child(K.action(I18n.t("Nova campanha"),_begin))
		panel.add_child(row)
	else:
		panel.add_child(go)
