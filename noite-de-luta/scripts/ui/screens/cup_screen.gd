extends BaseScreen
## Torneio: os inscritos num cartaz, as regras em linhas e, depois do sorteio, a chave (ou a tabela) impressa no papel com
## a luta da vez ao lado. As outras lutas da fase podem ser assistidas ou simuladas.
const Cup := preload("res://scripts/systems/cup_run.gd")
const Roster := preload("res://scripts/systems/exhibition_roster.gd")
const Show := preload("res://scripts/systems/exhibition_show.gd")
const Bracket := preload("res://scripts/ui/components/bracket_view.gd")
const Compare := preload("res://scripts/ui/components/athlete_compare.gd")
const Night := preload("res://scripts/systems/fight_night.gd")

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
	screen_title = I18n.t("Torneio")
	show_nav = false
	max_content_width = 1700.0
	_view = ModeKit.view_now()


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


## A tinta e o nome da competição escolhida, tirados de uma noite dela.
func _brand() -> Array:
	var w := Show.create(_run.state.show if _run != null else _show, 1, 1)
	var ev: FightEvent = w.events.values()[0]
	return [OrgLook.of_event(w, ev), String(w.event_counters.get("_arena", "")), I18n.t(ev.city)]


func _name() -> String:
	return I18n.t("Temporada") if (_run.state.format if _run != null else _format) == "temporada" else "Grand Prix"


func _refresh_setup(c: VBoxContainer) -> void:
	var field := _entrants()
	var brand := _brand()
	var low := [I18n.t("Todos contra todos") if _format == "temporada" else (I18n.t("Numa noite só") if _one_night else I18n.t("Mata-mata")), brand[1]]
	var poster := CrowdPoster.make(Roster.world(), field, null if _watch else _mine, _name(), brand[0],
		[Matchmaker.division_short(_division), "%s · %d" % [Show.comp_name(_show.comp), field.size()]], " · ".join(low))
	poster.custom_minimum_size.y = clampf(UILayout.viewport.y * (0.66 if HubKit.wide() else 0.44), 330.0, 760.0)
	var rows := OptionList.new()
	rows.add(OptionRow.pick(I18n.t("Formato"), [["gp", "Grand Prix"], ["temporada", I18n.t("Temporada")]], _format, func(key: String):
		_format = key
		refresh.call_deferred(), I18n.t("Grand Prix: quem perde está fora. Temporada: seis atletas, todos contra todos, vitória vale 3 pontos, definir cedo dá até 3 de bônus e os dois melhores fazem a final.")))
	if _format == "gp":
		rows.add(OptionRow.pick(I18n.t("Atletas"), Cup.SIZES.map(func(n: int) -> Array: return [n, str(n)]), _size, func(n: int):
			_size = n
			refresh.call_deferred()))
		rows.add(OptionRow.pick(I18n.t("Lutas"), [[false, I18n.t("Em etapas")], [true, I18n.t("Numa noite")]], _one_night, func(on: bool):
			_one_night = on
			refresh.call_deferred(), I18n.t("Numa noite só, o dano de uma luta vai para a próxima.")))
	rows.add(OptionRow.go(I18n.t("Peso"), _open_weights, "", Matchmaker.division_short(_division)))
	rows.add(OptionRow.go(I18n.t("Elenco"), _open_field, "", I18n.t("Todas as ligas") if _org == Cup.WORLD else Roster.org_name(_org)))
	rows.add(OptionRow.go(I18n.t("Competição"), func(): ModeKit.pick_comp(_show.comp, func(key: String):
		_show.comp = key
		_show.arena = ModeKit.home_of(key)
		refresh()), "", Show.comp_name(_show.comp)))
	rows.add(OptionRow.go(I18n.t("Arena"), func(): ModeKit.pick_arena(int(_show.arena), func(i: int):
		_show.arena = i
		refresh()), "", Show.arena_name(int(_show.arena))))
	rows.add(ModeKit.rounds(int(_show.rounds), func(n: int): _show.rounds = n))
	var parts: Array = [[HubKit.LOOK, poster], [HubKit.ACT, rows]]
	var past := Cup.history()
	if not past.is_empty():
		parts.append([HubKit.ACT, HubKit.index([ProgrammeLine.make(I18n.t("Campeões anteriores"), str(past.size()), _open_history)])])
	HubKit.arrange(c, parts)
	# Sem lutador, a tecla vermelha é escolher um; a cinza entra só de plateia.
	var ready := _mine != null or _watch
	DuelSheet.answers(footer(), [[I18n.t("Trocar lutador"), "GhostButton", _choose_mine] if ready else [I18n.t("Só assistir"), "GhostButton", _just_watch],
		[I18n.t("Começar torneio") if ready else I18n.t("Escolher lutador"), "PrimaryButton", _begin if ready else _choose_mine]])
	(footer().find_children("*", "Button", true, false)[-1] as Button).name = "PCDefault"


func _just_watch() -> void:
	_watch = true
	refresh()


func _open_weights() -> void:
	PickSheet.divisions("", _division, func(div: String):
		_division = div
		if _mine != null and _mine.division != div:
			_mine = null
		if _org != Cup.WORLD and Roster.fighters(_org, div).size() < 4:
			_org = Cup.WORLD
		refresh())


func _open_field() -> void:
	var items := [[Cup.WORLD, "Todas as ligas"]]
	for code: String in Roster.orgs(_division):
		var n := Roster.fighters(code, _division).size()
		if n >= 4 and code != Roster.FREE:
			items.append([code, Roster.org_name(code), str(n)])
	PickSheet.open("Elenco", items, _org, _set_org)


func _open_history() -> void:
	var v := UIKit.vbox(0)
	v.custom_minimum_size.x = 600
	v.add_child(UIKit.label(I18n.t("Campeões anteriores"), "Title", true))
	for row: Dictionary in Cup.history():
		var kind := I18n.t("Temporada") if row.format == "temporada" else ("Grand Prix %d" % int(row.size))
		v.add_child(UIKit.kv(row.name, "%s, %s, %s" % [row.comp, Matchmaker.division_short(row.division), kind], UIColors.L_RED if row.mine else UIColors.TEXT))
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
	var wide := HubKit.wide()
	var brand := _brand()
	var second: Color = FightPoster.inks(brand[0])["second"]
	# A folha ocupa a coluna maior (1,62 para 1), com 18 de margem de cada lado.
	var share := 1.0 / 2.62 if _run.finished() else 1.62 / 2.62
	var room := ((content_width() - 36.0) * share if wide else content_width()) - 36.0
	var board: Control
	if _run.state.format == "gp":
		var tree := Bracket.new(_run, room, _pick, second)
		tree.chosen.connect(_select)
		board = PaperSheet.of(tree)
	else:
		board = UIKit.vbox(18)
		board.add_child(PaperSheet.of(_table(second)))
		board.add_child(PaperSheet.of(_stage_list(second), 0))
	# Até a final, a chave é o assunto. Depois dela, o campeão.
	var over := _run.finished()
	var parts: Array = [[HubKit.LOOK, _podium()]] if over else _duel(brand)
	parts.append([HubKit.ACT if over else HubKit.LOOK, board])
	parts.append([HubKit.ACT, HubKit.index(_lines())])
	HubKit.arrange(c, parts)
	_foot()


func _select(m: Dictionary) -> void:
	_pick = m
	refresh()


## A classificação da temporada: os dois primeiros fazem a final.
func _table(second: Color) -> Control:
	var rows := _run.table()
	var mine := -1
	var lines := []
	for i in rows.size():
		var r: Dictionary = rows[i]
		if r.i == _run.state.me:
			mine = i
		lines.append([_run.fighter(r.i).short_name(), str(r.v), str(r.d), str(r.n), str(r.p)])
	return PaperTable.make(I18n.t("Classificação"), ["V", "D", I18n.t("Def."), "Pts"], lines, second).marks(mine, 2)


## As lutas da rodada, como no card de uma noite.
func _stage_list(second: Color) -> Control:
	var v := UIKit.vbox(0)
	var at := _run.stage()
	v.add_child(CardBill.Rule.new().say(_run.stage_name(at), second))
	for m: Dictionary in _run.state.stages[at]:
		var row := CardBill.Row.new().meet(Roster.world(), _run.fighter(m.a), _run.fighter(m.b), _short_result(m) if m.has("w") else "",
			[int(m.a), int(m.b)].find(int(m.w)) if m.has("w") else -1, [int(m.a), int(m.b)].find(int(_run.state.me)), second)
		row.pressed.connect(func():
			Sfx.play("tab", -6.0)
			_select(m))
		row.chosen = m == _pick
		v.add_child(row)
	return v


func _short_result(m: Dictionary) -> String:
	return I18n.t("Empate") if int(m.w) < 0 else "%s R%d" % [m.method, int(m.round)]


func _result(m: Dictionary) -> String:
	var how := "%s, R%d %s" % [m.method, int(m.round), Fmt.clock(m.time)]
	if int(m.w) < 0:
		return I18n.t("Empate") + ", " + how
	return _run.fighter(m.w).short_name() + ", " + how


## Os dois da luta da vez, com o atleta do jogador sempre à esquerda.
func _corners() -> Array:
	var red: int = _pick.a if _run.state.me != _pick.b else _pick.b
	return [red, _pick.b if red == _pick.a else _pick.a]


func _duel(brand: Array) -> Array:
	var two := _corners()
	var done := _pick.has("w")
	var mine: bool = _run.state.me in two
	var poster := FightPoster.of_pair(Roster.world(), _run.fighter(two[0]), _run.fighter(two[1]), _run.stage_name(_run.stage()),
		_short_result(_pick) if done else Matchmaker.division_short(_run.state.division), brand[0])
	poster.date = brand[1]
	poster.place = brand[2]
	if done:
		poster.won = two.find(int(_pick.w))
	poster.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	poster.custom_minimum_size.y = clampf(UILayout.viewport.y * 0.40, 250.0, 420.0) if HubKit.wide() else clampf(UILayout.viewport.y * 0.38, 420.0, 520.0)
	poster.open(_compare)
	var parts: Array = [[HubKit.ACT, poster]]
	if _run.one_night() and not done:
		parts.append([HubKit.ACT, _bodies(two)])
	if not done:
		var rows := OptionList.new()
		if mine:
			rows.add(OptionRow.pick(I18n.t("Você"), [["0", _run.fighter(two[0]).short_name()], ["-1", I18n.t("Só assistir")]], _side, func(key: String):
				_side = key
				_foot()))
		rows.add(ModeKit.camera(_view, func(key: String): _view = key))
		parts.append([HubKit.ACT, rows])
	return parts


func _compare() -> void:
	var two := _corners()
	Compare.open([_run.fighter(two[0]), _run.fighter(two[1])])


## Numa noite só: como cada um chega à luta, e quem o médico tirou.
func _bodies(two: Array) -> Control:
	var v := UIKit.vbox(UITokens.S1)
	var whole := two.map(func(i: int) -> int: return roundi(100.0 - Night.wear_of(_run.body(i)) * 100.0))
	v.add_child(DuelTable.make("", "", [[I18n.t("Corpo inteiro"), "%d%%" % whole[0], "%d%%" % whole[1], whole[0], whole[1]]]))
	for swap: Array in _run.swaps(_run.stage()):
		if int(swap[1]) in two:
			var note := UIKit.label(I18n.t("%s não passou pelo médico. %s entra no lugar.") % [_run.fighter(swap[0]).short_name(), _run.fighter(swap[1]).short_name()], "Small", true)
			note.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			v.add_child(note)
	return v


func _others() -> Array:
	return (_run.state.stages[_run.stage()] as Array).filter(func(m: Dictionary) -> bool: return not m.has("w") and not _run.state.me in [m.a, m.b])


func _simulate_others() -> void:
	for m: Dictionary in _others():
		_run.simulate(m)
	_after()
	refresh()


func _simulate() -> void:
	_run.simulate(_pick)
	_after()
	refresh()


func _enter() -> void:
	var w := _run.card_for(_pick)
	_live = [_pick, w]
	var mine: bool = _run.state.me in [_pick.a, _pick.b]
	UIManager.push("fight", {"exhibition": w, "bout": w.bouts.keys()[0], "spectator": true,
		"control": 0 if mine and _side == "0" else -1, "view": _view})


func _lines() -> Array:
	var out: Array = []
	if not _run.finished():
		var others := _others()
		if others.size() > 0:
			out.append(ProgrammeLine.make(I18n.t("Simular as outras"), I18n.t("%d lutas") % others.size() if others.size() > 1 else I18n.t("1 luta"), _simulate_others))
		out.append(ProgrammeLine.make(I18n.t("Comparar"), I18n.t("Atributos"), _compare))
	if not Cup.history().is_empty():
		out.append(ProgrammeLine.make(I18n.t("Campeões anteriores"), str(Cup.history().size()), _open_history))
	if not _run.finished():
		out.append(ProgrammeLine.make(I18n.t("Encerrar o torneio"), "", _ask_quit))
	return out


func _foot() -> void:
	UIKit.clear(footer())
	if _run.finished():
		DuelSheet.answers(footer(), [[I18n.t("Novo torneio"), "PrimaryButton", _quit]])
	elif _pick.has("w"):
		DuelSheet.answers(footer(), [[I18n.t("Próxima luta"), "PrimaryButton", func():
			_aim()
			refresh()]])
	else:
		var mine: bool = _run.state.me in [_pick.a, _pick.b]
		DuelSheet.answers(footer(), [[I18n.t("Simular"), "GhostButton", _simulate], [I18n.t("Lutar" if mine and _side == "0" else "Assistir"), "PrimaryButton", _enter]])
	(footer().find_children("*", "Button", true, false)[-1] as Button).name = "PCDefault"


func _podium() -> Control:
	var won := _run.champion()
	var f := _run.fighter(won)
	var mine: bool = won == _run.state.me
	var why := "%s · %s" % [_name(), Matchmaker.division_short(_run.state.division)]
	var poster := AthletePoster.of_prize(Roster.world(), f, I18n.t("Campeão" if f.sex == "m" else "Campeã"), why)
	poster.custom_minimum_size.y = clampf(UILayout.viewport.y * 0.62, 400.0, 720.0) if HubKit.wide() else 620.0
	if _run.state.me < 0 or mine:
		return poster
	var v := UIKit.vbox(UITokens.S2)
	v.add_child(poster)
	v.add_child(UIKit.label(I18n.t("O cinturão ficou com outro. Tente de novo."), "", true))
	return v


func _ask_quit() -> void:
	UIManager.confirm(I18n.t("Encerrar o torneio?"), I18n.t("A chave e os resultados serão apagados."), I18n.t("Encerrar"), _quit)


func _quit() -> void:
	Cup.forget()
	_mine = null
	_run = null
	_pick = {}
	refresh()
	scroll().scroll_vertical = 0
