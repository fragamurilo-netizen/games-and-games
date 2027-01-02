extends BaseScreen
## Modo Competição: monta o torneio, mostra a chave ou a tabela e leva o jogador luta a luta até o
## cinturão. As outras lutas da fase podem ser assistidas ou simuladas.
const Cup := preload("res://scripts/systems/cup_run.gd")
const Roster := preload("res://scripts/systems/exhibition_roster.gd")
const Show := preload("res://scripts/systems/exhibition_show.gd")
const Bracket := preload("res://scripts/ui/components/bracket_view.gd")
const Figure := preload("res://scripts/ui/components/athlete_figure.gd")
const Page := preload("res://scripts/ui/components/front_page.gd")
const Kit := preload("res://scripts/ui/pc/pc_kit.gd")
const Night := preload("res://scripts/systems/fight_night.gd")
const ModeArt := preload("res://scripts/ui/modes/mode_art.gd")
const GOLD := Color("#FFCF4A")

var _run: Cup
var _loaded := false
var _pick := {}
## A luta que está na tela da transmissão: [confronto, noite].
var _live := []
var _side := "0"
var _view := "2d"
# Montagem
var _format := "gp"
var _size := 8
var _division := "M70"
var _org := "ufc"
var _show := Show.plan()
var _mine: Fighter
var _watch := false
var _one_night := false


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = I18n.t("Modo Competição")
	show_nav = false
	max_content_width = 1480.0
	_view = "octagon3d" if not AppSettings.no_rigs and AppSettings.fight_view == "octagon3d" else "2d"


func on_show() -> void:
	if not _loaded:
		_load.call_deferred()
		return
	RealWorld.sync(Roster.world())
	_collect()
	refresh()


func _load() -> void:
	await Roster.ensure(get_tree())
	if not is_inside_tree():
		return
	_loaded = true
	_run = Cup.restore()
	if _run != null:
		_aim()
	refresh()


## A luta que acabou de sair da tela entra na chave.
func _collect() -> void:
	if _live.is_empty():
		return
	var m: Dictionary = _live[0]
	var w: GameWorld = _live[1]
	_live = []
	if w.bouts.values()[0].status == "feita":
		_run.record(m, w)
		_after()


func _after() -> void:
	if not _run.save():
		UIManager.toast(I18n.t("Não foi possível salvar a competição."))
	if _run.celebrate():
		Sfx.play("title", -4.0)
	_aim()


## A luta em destaque: a do jogador, senão a primeira por fazer.
func _aim() -> void:
	_pick = _run.mine()
	if _pick.is_empty():
		for m: Dictionary in _run.state.stages[_run.stage()]:
			if not m.has("w"):
				_pick = m
				return
		_pick = _run.state.stages[-1][0]


# --- Montagem -----------------------------------------------------------------------------------

func _count() -> int:
	return Cup.LEAGUE_SIZE if _format == "temporada" else _size


func _entrants() -> Array:
	return Cup.field(_org, _division, _count(), null if _watch else _mine)


func _set_org(code: String) -> void:
	_org = code
	_show = Show.plan("ufc" if code == Cup.WORLD else code)
	refresh()


func _choose_mine() -> void:
	UIManager.push("fighter_pick", {"solo": true, "division": _division, "title": I18n.t("Seu lutador"), "action": I18n.t("Escolher"),
		"done": func(f: Fighter):
			_mine = f
			_watch = false
			_division = f.division
			if _org != Cup.WORLD and Roster.fighters(_org, _division).size() < 4:
				_org = Cup.WORLD
			UIManager.back()})


func _begin() -> void:
	var field := _entrants()
	if field.size() < _count():
		UIManager.toast(I18n.t("Faltam atletas nesta categoria. Escolha outra organização ou uma chave menor."))
		return
	_run = Cup.create(_format, field, null if _watch else _mine, _show, randi(), _one_night, Cup.reserves(_org, _division, field) if _one_night else [])
	Sfx.play("sign", -4.0)
	_after()
	refresh()
	scroll().scroll_vertical = 0


func _refresh_setup(c: VBoxContainer) -> void:
	var wide := UILayout.is_landscape()
	var rules := UIKit.vbox(UITokens.S2)
	var people := UIKit.vbox(UITokens.S2)
	if wide:
		var row := UIKit.hbox(UITokens.S5)
		c.add_child(row)
		for col: VBoxContainer in [rules, people]:
			col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(col)
	else:
		c.add_child(rules)
		c.add_child(people)
	rules.add_child(Page.heading(I18n.t("Nova competição")))
	rules.add_child(UIKit.segment([["gp", "Grand Prix"], ["temporada", "Temporada"]], _format, func(key: String):
		_format = key
		refresh()))
	var about := ("Tudo na mesma noite. O dano de uma luta vai para a próxima." if _one_night
		else "Mata-mata até a final pelo cinturão. Quem perde está fora.") if _format == "gp" \
		else "Seis atletas, todos contra todos. Vitória vale 3 pontos e definir a luta cedo dá até 3 de bônus. Os dois melhores fazem a final."
	rules.add_child(UIKit.label(I18n.t(about), "Small", true))
	if _format == "gp":
		rules.add_child(UIKit.setting(I18n.t("Atletas"), UIKit.segment([["4", "4"], ["8", "8"], ["16", "16"]], str(_size), func(key: String):
			_size = int(key)
			refresh())))
		rules.add_child(UIKit.setting(I18n.t("Lutas"), UIKit.segment([["0", "Em etapas"], ["1", "Numa noite"]], "1" if _one_night else "0", func(key: String):
			_one_night = key == "1"
			refresh())))
	rules.add_child(UIKit.setting(I18n.t("Categoria"), PickSheet.button(Matchmaker.division_short(_division), func():
		PickSheet.divisions("", _division, func(div: String):
			_division = div
			if _mine != null and _mine.division != div:
				_mine = null
			if _org != Cup.WORLD and Roster.fighters(_org, div).size() < 4:
				_org = Cup.WORLD
			refresh()))))
	rules.add_child(UIKit.setting(I18n.t("Organização"), PickSheet.button(I18n.t("Todas") if _org == Cup.WORLD else Roster.org_name(_org), func():
		var items := [[Cup.WORLD, "Todas"]]
		for code: String in Roster.orgs(_division):
			var n := Roster.fighters(code, _division).size()
			if n >= 4 and code != Roster.FREE:
				items.append([code, Roster.org_name(code), str(n)])
		PickSheet.open("Organização", items, _org, _set_org))))
	rules.add_child(UIKit.setting(I18n.t("Competição"), PickSheet.button(Show.comp_name(_show.comp), func():
		PickSheet.open("Competição", Show.competitions(), _show.comp, func(key: String):
			_show.comp = key
			_show.arena = int(Show.HOME.get(key, Show.HOME.get(Show.org_of(key), 28)))
			refresh()))))
	rules.add_child(UIKit.setting(I18n.t("Arena"), PickSheet.button(Show.arena_name(_show.arena), func():
		var items := []
		for i in Show.ARENAS.size():
			items.append([str(i), Show.arena_line(i)])
		PickSheet.open("Arena", items, str(_show.arena), func(key: String):
			_show.arena = int(key)
			refresh()))))
	rules.add_child(UIKit.setting(I18n.t("Rounds"), UIKit.segment([["1", "1"], ["3", "3"], ["5", "5"]], str(_show.rounds), func(key: String): _show.rounds = int(key))))
	people.add_child(Page.heading(I18n.t("Seu lutador")))
	var world := Roster.world()
	if _mine != null and not _watch:
		people.add_child(UIKit.menu_row("", _mine.display_name(), "%s   ·   %s   ·   %s" % [I18n.t("Nota %d") % Show.rating(_mine), _mine.record_text(), Styles.short(_mine.base)],
			_choose_mine, FightKit.portrait(world, _mine, 64)))
	var pair := UIKit.hbox(UITokens.S2)
	var pick := UIKit.button(I18n.t("Trocar lutador" if _mine != null else "Escolher lutador"), "GhostButton", _choose_mine, "user")
	pick.name = "Escolher"
	pair.add_child(pick)
	pair.add_child(UIKit.button(I18n.t("Só assistir"), "PrimaryButton" if _watch else "GhostButton", func():
		_watch = not _watch
		refresh()))
	for b: Button in pair.get_children():
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UIKit.shrink_button(b)
	people.add_child(pair)
	var field := _entrants()
	people.add_child(Page.heading(I18n.t("Participantes") + "   %d / %d" % [field.size(), _count()]))
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override(&"h_separation", UITokens.S1)
	grid.add_theme_constant_override(&"v_separation", UITokens.S2)
	for f: Fighter in field:
		var v := UIKit.vbox(2)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(FightKit.portrait(world, f, 84 if _count() > 8 else 100))
		var tag := UIKit.fit_font(UIKit.colored(f.short_name(), GOLD if f == _mine else UIColors.TEXT, "Small"), 15)
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tag.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		v.add_child(tag)
		grid.add_child(v)
	people.add_child(grid)
	var past := Cup.history()
	if not past.is_empty():
		people.add_child(UIKit.button(I18n.t("Campeões anteriores"), "GhostButton", _open_history, "trophy"))
	var go := UIKit.button(I18n.t("Começar competição"), "PrimaryButton", _begin)
	go.name = "PCDefault"
	go.disabled = _mine == null and not _watch
	footer().add_child(go)
	if go.disabled:
		pick.name = "PCDefault"
		go.name = "Comecar"


func _open_history() -> void:
	var v := UIKit.vbox(UITokens.S1)
	v.add_child(UIKit.section_header(I18n.t("Campeões anteriores")))
	for row: Dictionary in Cup.history():
		var kind := I18n.t("Temporada") if row.format == "temporada" else "Grand Prix  %d" % int(row.size) + (I18n.t("  numa noite") if row.get("night", false) else "")
		var line := "%s   ·   %s   ·   %s" % [row.comp, Matchmaker.division_short(row.division), kind]
		v.add_child(UIKit.kv(row.name + ("  ★" if row.mine else ""), line))
	v.add_child(UIKit.button(I18n.t("Voltar"), "GhostButton", UIManager.close_modal))
	UIManager.show_modal(v, true)


# --- Andamento ----------------------------------------------------------------------------------

func refresh() -> void:
	var c := reset()
	if not _loaded:
		return
	if _run == null:
		_refresh_setup(c)
	else:
		_refresh_run(c)


func _refresh_run(c: VBoxContainer) -> void:
	var wide := UILayout.is_landscape()
	var left := UIKit.vbox(UITokens.S2)
	var right := UIKit.vbox(UITokens.S2)
	var room := content_width()
	if wide:
		var row := UIKit.hbox(UITokens.S5)
		c.add_child(row)
		left.custom_minimum_size.x = room * 0.56
		right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(left)
		row.add_child(right)
		room *= 0.56
	else:
		c.add_child(right)
		c.add_child(left)
	var kind := I18n.t("Temporada") if _run.state.format == "temporada" else "Grand Prix"
	left.add_child(Page.heading("%s  ·  %s" % [kind, Matchmaker.division_short(_run.state.division)], I18n.t("Encerrar"), _ask_quit))
	if _run.state.format == "gp":
		var tree := Bracket.new(_run, room, _pick)
		tree.chosen.connect(_select)
		left.add_child(tree)
	else:
		_table(left, room)
	if _run.finished():
		_podium(right)
	else:
		_duel(right)


func _select(m: Dictionary) -> void:
	_pick = m
	refresh()


func _table(parent: VBoxContainer, room: float) -> void:
	var font := Fonts.condensed(700)
	var heads := ["V", "D", I18n.t("Def."), "PTS"]
	var rows := _run.table()
	var board := Control.new()
	board.custom_minimum_size = Vector2(room, 34 + rows.size() * 46)
	board.draw.connect(func():
		var w := board.size.x
		for k in heads.size():
			board.draw_string(font, Vector2(w - 62 * (heads.size() - k), 24), heads[k], HORIZONTAL_ALIGNMENT_CENTER, 58, 19, UIColors.MUTED)
		for i in rows.size():
			var r: Dictionary = rows[i]
			var y := 34.0 + i * 46.0
			var mine: bool = r.i == _run.state.me
			board.draw_rect(Rect2(0, y, w, 43), Color("#3A1820") if mine else (Color("#1E222B") if i < 2 else Color("#15181E")))
			if i < 2:
				board.draw_rect(Rect2(0, y, 5, 43), GOLD)
			board.draw_string(font, Vector2(14, y + 30), str(i + 1), 0, 30, 23, UIColors.MUTED)
			board.draw_string(font, Vector2(46, y + 30), _run.fighter(r.i).short_name().to_upper(), 0, w - 300, 24, Color.WHITE)
			var cells := [r.v, r.d, r.n, r.p]
			for k in cells.size():
				board.draw_string(font, Vector2(w - 62 * (cells.size() - k), y + 30), str(cells[k]), HORIZONTAL_ALIGNMENT_CENTER, 58, 24, GOLD if k == 3 else Color.WHITE))
	parent.add_child(board)
	var at := _run.stage()
	parent.add_child(Page.heading(_run.stage_name(at)))
	for m: Dictionary in _run.state.stages[at]:
		var text := "%s  ×  %s" % [_run.fighter(m.a).short_name(), _run.fighter(m.b).short_name()]
		var b := UIKit.button(text, "PrimaryButton" if m == _pick and not m.has("w") else "GhostButton", _select.bind(m))
		b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		UIKit.shrink_button(b)
		parent.add_child(b)
		if m.has("w"):
			parent.add_child(UIKit.label(_result(m), "Meta", true))


func _result(m: Dictionary) -> String:
	var how := "%s   ·   R%d  %s" % [m.method, int(m.round), Fmt.clock(m.time)]
	if int(m.w) < 0:
		return I18n.t("Empate") + "   ·   " + how
	return _run.fighter(m.w).short_name() + "   ·   " + how


func _duel(parent: VBoxContainer) -> void:
	var m := _pick
	var done := m.has("w")
	var mine: bool = _run.state.me in [m.a, m.b]
	var red: int = m.a if _run.state.me != m.b else m.b
	var blue: int = m.b if red == m.a else m.a
	var world := Roster.world()
	parent.add_child(Page.heading(_run.stage_name(_run.stage()), I18n.t("Comparar"), func():
		preload("res://scripts/ui/components/athlete_compare.gd").open([_run.fighter(red), _run.fighter(blue)])))
	parent.add_child(FightKit.faceoff(world, _run.fighter(red), _run.fighter(blue), (clampi(roundi(UILayout.viewport.y * 0.25), 150, 330) if UILayout.viewport.y > 640.0 else 118) if UILayout.is_landscape() else 190, true, false, false, true))
	if _run.one_night() and not done:
		_bodies(parent, red, blue)
	parent.add_child(UIKit.label("%s   ·   %s" % [Show.comp_name(_run.state.show.comp), Show.arena_line(_run.state.show.arena)], "Meta", true))
	if done:
		parent.add_child(UIKit.fit_font(UIKit.colored(_result(m), GOLD, "Section"), UITokens.F_CAPTION))
	else:
		if mine:
			parent.add_child(UIKit.segment([["0", "Lutar"], ["-1", "Assistir"]], _side, func(key: String):
				_side = key
				refresh()))
		parent.add_child(UIKit.setting(I18n.t("Câmera"), preload("res://scripts/ui/components/view_choice.gd").segment(_view, func(key: String): _view = key)))
		parent.add_child(UIKit.button(I18n.t("Simular luta"), "GhostButton", func():
			_run.simulate(m)
			_after()
			refresh()))
	var others := _others()
	if others.size() > 0:
		parent.add_child(UIKit.button(I18n.t("Simular as outras lutas da fase") + "   (%d)" % others.size(), "GhostButton", _simulate_others, "fast"))
	var go: Button
	if done:
		go = UIKit.button(I18n.t("Próxima luta"), "PrimaryButton", func():
			_aim()
			refresh())
	else:
		go = UIKit.button(I18n.t("Entrar na luta" if mine and _side == "0" else "Assistir à luta"), "PrimaryButton", _enter)
	go.name = "PCDefault"
	footer().add_child(go)


## Numa noite só: como cada um chega à luta, e quem o médico tirou.
func _bodies(parent: VBoxContainer, red: int, blue: int) -> void:
	var line := UIKit.hbox(UITokens.S5)
	for i: int in [red, blue]:
		line.add_child(ModeArt.wear_bar(Night.wear_of(_run.body(i))))
	parent.add_child(line)
	for swap: Array in _run.swaps(_run.stage()):
		if int(swap[1]) in [red, blue]:
			var note := UIKit.colored(I18n.t("%s não passou pelo médico. %s entra no lugar.") % [_run.fighter(swap[0]).short_name(), _run.fighter(swap[1]).short_name()], GOLD, "Small", true)
			note.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			parent.add_child(note)


func _others() -> Array:
	return (_run.state.stages[_run.stage()] as Array).filter(func(m: Dictionary) -> bool: return not m.has("w") and not _run.state.me in [m.a, m.b])


func _simulate_others() -> void:
	for m: Dictionary in _others():
		_run.simulate(m)
	_after()
	refresh()


func _enter() -> void:
	var w := _run.card_for(_pick)
	_live = [_pick, w]
	var mine: bool = _run.state.me in [_pick.a, _pick.b]
	UIManager.push("fight", {"exhibition": w, "bout": w.bouts.keys()[0], "spectator": true,
		"control": 0 if mine and _side == "0" else -1, "view": _view})


func _podium(parent: VBoxContainer) -> void:
	var won := _run.champion()
	var f := _run.fighter(won)
	var mine: bool = won == _run.state.me
	parent.add_child(Page.heading(I18n.t("Campeão" if f.sex == "m" else "Campeã")))
	var stage := Control.new()
	stage.custom_minimum_size.y = clampf(UILayout.viewport.y * 0.46, 260.0, 560.0) if UILayout.viewport.y > 640.0 else 206.0
	stage.clip_contents = true
	stage.draw.connect(func():
		var s := stage.size
		stage.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(s.x, 0), s, Vector2(0, s.y)]),
			PackedColorArray([Color("#4A3710"), Color("#4A3710"), Color("#0D0E11"), Color("#0D0E11")]))
		for i in 7:
			Ringside.slash(stage, s.x * (0.10 + i * 0.16), 0, 26, s.y, Color(GOLD, 0.07)))
	var figure := Figure.new(0)
	figure.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	figure.offset_bottom = 46
	stage.add_child(figure)
	figure.show_athlete(Roster.world(), f, true)
	parent.add_child(stage)
	var name_tag := Kit.fitted(f.display_name().to_upper(), 48, GOLD)
	name_tag.add_theme_font_override(&"font", Fonts.display())
	name_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(name_tag)
	var line := I18n.t("Você é o dono do cinturão." if mine else "O cinturão ficou com outro. Tente de novo.") if _run.state.me >= 0 else I18n.t("O cinturão tem dono.")
	var l := UIKit.label(line, "Body", true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(l)
	var past := UIKit.button(I18n.t("Campeões anteriores"), "GhostButton", _open_history, "trophy")
	parent.add_child(past)
	var go := UIKit.button(I18n.t("Nova competição"), "PrimaryButton", _quit)
	go.name = "PCDefault"
	footer().add_child(go)


func _ask_quit() -> void:
	if _run.finished():
		_quit()
		return
	UIManager.confirm(I18n.t("Encerrar a competição?"), I18n.t("A chave e os resultados desta competição serão apagados."), I18n.t("Encerrar"), _quit)


func _quit() -> void:
	Cup.forget()
	_mine = null
	_run = null
	_pick = {}
	refresh()
	scroll().scroll_vertical = 0
