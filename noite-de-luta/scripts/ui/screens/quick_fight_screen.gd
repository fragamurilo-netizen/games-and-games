extends BaseScreen
const Board := preload("res://scripts/ui/components/corner_board.gd")
const Page := preload("res://scripts/ui/components/front_page.gd")
## Uma dupla fora da carreira. A escolha fica nesta tela e a transmissão
## recebe uma cópia dos dois atletas a cada nova luta.
const Exhibition := preload("res://scripts/systems/fight_night.gd")
const Model := preload("res://scripts/systems/athlete_preset.gd")
const Edit := preload("res://scripts/systems/career_edit.gd")

const STATS := [
	["Trocação",["maos","chutes","potencia","movimentacao"]],
	["Clinch",["clinch","forca"]],
	["Quedas",["queda","por_cima"]],
	["Defesa de quedas",["def_queda"]],
	["Finalização",["finalizacao","por_baixo"]],
	["Defesa",["defesa","def_finalizacao"]],
	["Fôlego",["cardio"]]]
const CORNERS := [Color("#FF4157"),Color("#58ABFF")]

var _pool := GameWorld.new()
var _pair: Array[Fighter] = []
var _division := "M70"
var _rounds := 3
var _side := 0
var _ring := false
var _view := "2d"
var _pose := 0
var _elbow_profile := ""


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = I18n.t("Luta rápida")
	screen_subtitle = I18n.t("Exibição")
	show_nav = false
	_view = "octagon3d" if not AppSettings.no_rigs and AppSettings.fight_view == "octagon3d" else "2d"
	_pool.rng.randomize()
	if p.has("night"):
		var night: GameWorld = p.night
		var b := night.bout(p.bout)
		screen_title = I18n.t("Editar confronto")
		screen_subtitle = night.event(b.event_id).city
		_rounds = b.rounds
		_division = b.division
		for id: int in [b.a, b.b]:
			var f := Fighter.from_dict(night.fighter(id).to_dict().duplicate(true))
			_pool.fighters[id] = f
			_pair.append(f)
		_pool.next_id = night.next_id
	else:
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
	preload("res://scripts/ui/components/athlete_preset_sheet.gd").add_collections(v,
		func(p: Dictionary): _use_model(i, p), _pair[i].sex)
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


## Um confronto de estilos usa atletas novos da categoria atual.
## A ficha editada e o mundo da carreira permanecem fora desse sorteio.
func _styles() -> void:
	var v := UIKit.vbox(UITokens.S2)
	v.add_child(Page.heading(I18n.t("Duelo de estilos")))
	v.add_child(UIKit.label(I18n.t("Sorteie dois novos atletas nesta categoria."), "Small", true))
	for item in [
		["boxe","wrestling","Use o jab para controlar a distância. Defenda a entrada antes de soltar o direto."],
		["muay_thai","bjj","Use joelhos na curta. Se cair, recupere a guarda antes de levantar."],
		["karate","kickboxing","Entre e saia do alcance. Teste uma finta antes de chutar a perna."],
		["wrestling","bjj","Trabalhe a queda e a passagem. Cuidado com o braço ao bater por cima."],
	]:
		var label := Styles.short(item[0]) + "   ×   " + Styles.short(item[1])
		v.add_child(UIKit.button(label, "GhostButton", _duel.bind(item[0],item[1])))
		v.add_child(UIKit.label(I18n.t(item[2]), "Small", true))
	v.add_child(UIKit.button(I18n.t("Voltar"), "InkButton", UIManager.close_modal))
	UIManager.show_modal(v, true)


func _duel(a: String, b: String) -> void:
	UIManager.close_modal()
	_pool.fighters.clear()
	_pair = [_make(a), _make(b)]
	refresh()


func refresh() -> void:
	var c := reset()
	var wide := UILayout.is_landscape()
	var compact := wide and UILayout.viewport.y <= 900
	c.add_theme_constant_override(&"separation", UITokens.S2)
	var left := UIKit.vbox(UITokens.S1 if compact or not wide else UITokens.S2)
	var right := UIKit.vbox(UITokens.S1 if compact or not wide else UITokens.S2)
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
	var height := 150 if compact else clampi(roundi(UILayout.viewport.y * (0.386 if wide else 0.185)), 216, 470)
	if not compact:
		left.add_child(Page.heading(I18n.t("Confronto"), I18n.t("Duelo de estilos"), _styles))
		right.add_child(Page.heading(I18n.t("Regulamento")))
	else:
		right.add_child(Page.heading(I18n.t("Regulamento"), I18n.t("Duelo de estilos"), _styles))
	var studio := FightKit.BoutPortrait.available(_pool, _pair[0], _pair[1])
	if studio:
		height = clampi(roundi(UILayout.viewport.y * (0.395 if wide else 0.208)), 180, 510)
		if compact:
			height = clampi(int(UILayout.viewport.y) - 415, 164, 314)
		left.add_child(UIKit.segment([["0", "Pesagem"], ["1", "Guarda"], ["2", "Encarada"]], str(_pose), _switch_pose))
	left.add_child(FightKit.faceoff(_pool, _pair[0], _pair[1], height, true, false, false, true, _pose if studio else -1))
	var stats := UIKit.hbox(UITokens.S2)
	var buttons := UIKit.hbox(UITokens.S2)
	for i in 2:
		var f := _pair[i]
		var measures := Fmt.height(f.height_cm) + "  ·  " + I18n.t("Alcance %s") % Fmt.height(f.reach_cm)
		if not studio or _pose == 2:
			measures = I18n.t("Nível %d") % f.level() + "  ·  " + Fmt.height(f.height_cm)
		var line := UIKit.fit_font(UIKit.label(measures, "Meta"), UITokens.F_CAPTION)
		line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_RIGHT
		stats.add_child(line)
		var who := I18n.t("Canto vermelho" if i == 0 else "Canto azul")
		var choose := PickSheet.button(Styles.short(f.base), _select.bind(i), false, who)
		choose.draw.connect(func(): choose.draw_rect(Rect2(0, 0, 4, choose.size.y), FightHud.corner_color(i)))
		buttons.add_child(choose)
	left.add_child(stats)
	left.add_child(buttons)
	if not params.has("night"):
		left.add_child(UIKit.button(I18n.t("Comparar atletas"), "GhostButton", comparison, "tactics"))
	var div := "%s  ·  %s" % [Matchmaker.division_short(_division), Fmt.kg(DataDB.division(_division).limit_kg)]
	right.add_child(UIKit.setting(I18n.t("Categoria"), PickSheet.button(div, func():
		PickSheet.divisions("", _division, _change_division))))
	right.add_child(UIKit.setting(I18n.t("Rounds"), UIKit.segment([["1","1"],["3","3"],["5","5"]], str(_rounds), func(key: String): _rounds = int(key))))
	if params.has("night"):
		footer().add_child(UIKit.button(I18n.t("Aplicar ao card"), "PrimaryButton", _apply))
		return
	right.add_child(UIKit.setting(I18n.t("Arena"), UIKit.segment([["cage","Grade"],["ring","Ringue"]], "ring" if _ring else "cage", func(key: String):
		_ring = key == "ring"
		refresh())))
	right.add_child(UIKit.label(I18n.t("Tóquio  ·  Julgamento da luta inteira" if _ring else "São Paulo  ·  Pontos por round"), "Meta", true))
	var profile: Dictionary = Promotions.ELBOW_PROFILES.get(_elbow_profile, {})
	var caption := String(profile.get("name", "Regra da arena"))
	right.add_child(UIKit.setting(I18n.t("Cotoveladas"), PickSheet.button(caption, _choose_elbows, not profile.is_empty(), "Cotoveladas")))
	right.add_child(UIKit.setting(I18n.t("Câmera"), UIKit.segment([["2d","2D"],["octagon3d","3D"]], _view, func(key: String): _view = key)))
	if wide:
		right.add_child(Page.heading(I18n.t("Controle")))
	right.add_child(UIKit.segment([["0","Vermelho"],["1","Azul"],["-1","Assistir"]], str(_side), func(key: String): _side = int(key)))
	var coach := UIKit.button(I18n.t("Comandar o córner"),"InkButton",_coach,"tactics")
	coach.name = "Comandar"
	right.add_child(coach)
	footer().add_child(UIKit.button(I18n.t("Começar luta"), "PrimaryButton", _start))


func _choose_elbows() -> void:
	var v := UIKit.vbox(UITokens.S2)
	v.add_child(UIKit.section_header(I18n.t("Cotoveladas por edição")))
	v.add_child(UIKit.label(I18n.t("A escolha vale só para as cotoveladas. A arena mantém as demais regras desta exibição."), "Small", true))
	var items := [["", "Regra da arena"]]
	for key: String in Promotions.ELBOW_PROFILES:
		var profile: Dictionary = Promotions.ELBOW_PROFILES[key]
		items.append([key, profile.name, I18n.t("Sim" if profile.elbows else "Não")])
	v.add_child(PickSheet.grid(items, _elbow_profile, func(key: String):
		_elbow_profile = key
		UIManager.close_modal()
		refresh(), 1))
	UIManager.show_modal(v, true)


func _switch_pose(key: String) -> void:
	var choice := clampi(int(key), 0, 2)
	if choice != _pose:
		_pose = choice
		refresh()


func _apply() -> void:
	var w: GameWorld = params.night
	if not Exhibition.replace_pair(w, w.bout(params.bout), _pair, _rounds):
		UIManager.toast(I18n.t("Confira a categoria dos dois atletas."))
		return
	if not Exhibition.save(w):
		UIManager.toast(I18n.t("Não foi possível salvar a noite de lutas."))
	UIManager.back()


func _match() -> GameWorld:
	var w := Exhibition.create(1 if _ring else 0, 1, _pool.rng.randi())
	var event: FightEvent = w.events.values()[0]
	event.elbow_profile = _elbow_profile
	Exhibition.replace_pair(w, w.bouts.values()[0], _pair, _rounds)
	return w


func _coach() -> void:
	Board.new().open(_pair,_rounds,func(side: int, draft: Dictionary):
		var w := _match()
		UIManager.push("fight", {"exhibition":w,"bout":w.bouts.keys()[0],"control":-1,"view":_view,
			"coach":side,"book":draft,"series":Vector2i.ZERO,"city":1 if _ring else 0}))


func _start() -> void:
	var w := _match()
	UIManager.push("fight", {"exhibition": w, "bout": w.bouts.keys()[0], "control": _side, "view": _view, "spectator": true,
		"series": Vector2i.ZERO, "city": 1 if _ring else 0})


func comparison() -> void:
	var v := UIKit.vbox(13)
	v.set_meta(&"pc_wide",true)
	v.custom_minimum_size.x = minf(840., UILayout.viewport.x - 128.)
	v.add_child(UIKit.section_header(I18n.t("Comparar atletas")))
	var names := UIKit.hbox(24)
	for i in 2:
		var l := Page.Kit.fitted(_pair[i].short_name().to_upper(),36,CORNERS[i])
		if i == 1:
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		names.add_child(l)
	v.add_child(names)
	for metric:Array in STATS:
		var row := UIKit.hbox(6)
		var title := Page.Kit.line(I18n.t(metric[0]),18 if UILayout.viewport.x < 820 else 22,UIColors.TEXT,false)
		title.custom_minimum_size.x = 174 if UILayout.viewport.x < 820 else 218
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		for i in 2:
			var value := roundi(_pair[i].avg(metric[1]))
			var label := Page.Kit.line(str(value),26,UIColors.TEXT)
			label.custom_minimum_size.x = 40
			var bar := Control.new()
			bar.size_flags_horizontal = Page.Kit.WIDE
			bar.draw.connect(func():
				var w := bar.size.x*clampf(value*.01,0.,1.)
				var y := (bar.size.y-10.)*.5
				bar.draw_rect(Rect2(0,y,bar.size.x,10),Color(UIColors.MUTED,.24))
				bar.draw_rect(Rect2(bar.size.x-w if i == 0 else 0.,y,w,10),CORNERS[i]))
			if i == 0:
				row.add_child(label)
				row.add_child(bar)
				row.add_child(title)
			else:
				row.add_child(bar)
				row.add_child(label)
		v.add_child(row)
	var diff := _pair[0].reach_cm - _pair[1].reach_cm
	var reach := I18n.t("Mesma envergadura.") if diff == 0 else I18n.t("%s tem %s a mais de alcance.") % [_pair[0 if diff > 0 else 1].short_name(),Fmt.height(absi(diff))]
	v.add_child(UIKit.label(reach,"Small",true))
	v.add_child(Page.Kit.button(I18n.t("Voltar"),UIManager.close_modal,"back",true))
	UIManager.show_modal(v)


func _input(event:InputEvent) -> void:
	if params.has("night") or UIManager.current() != self or UIManager.has_modal() or GameManager.turning:
		return
	if not event is InputEventJoypadButton or not event.pressed:
		return
	match event.button_index:
		JOY_BUTTON_X: comparison()
		JOY_BUTTON_Y:
			if not FightKit.BoutPortrait.available(_pool,_pair[0],_pair[1]):
				return
			_switch_pose(str((_pose+1)%3))
		JOY_BUTTON_LEFT_SHOULDER: _select(0)
		JOY_BUTTON_RIGHT_SHOULDER: _select(1)
		JOY_BUTTON_START: _start()
		_: return
	get_viewport().set_input_as_handled()
