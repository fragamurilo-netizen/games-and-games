extends BaseScreen
## Especiais da CagePulse TV. A edição atual e as três últimas ficam no aparelho.
const Special := preload("res://scripts/systems/tv_specials.gd")
const TV := preload("res://scripts/ui/cagepulse_tv.gd")
const Search := preload("res://scripts/ui/screens/sections_screen.gd")
var _night := Special.new()
var _division := "M70"
var _mode := "gp"
var _ring := false
var _planning := false
var _loaded := false
var _plan := "auto"
var _side := 0
var _entry := -1
var _page := 0
var _query := ""
var _divs := []
var _roster := GameWorld.new()
var _pool := []
var _ids := []


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = TV.NAME
	screen_subtitle = "Especiais"
	show_nav = false
	fit_content = false


func _invites() -> void:
	_roster = GameWorld.new()
	_roster.rng.seed = hash([world().seed, world().week, _division, "tv"])
	_roster.week = world().week
	_roster.next_id = world().next_id
	for f: Fighter in world().fighters.values():
		if f.division == _division and Special.eligible(f):
			_roster.fighters[f.id] = f
	# Até carreiras com elencos importados bem pequenos permitem montar uma chave.
	while _roster.fighters.size() < 8:
		var guest := FighterGenerator.make(_roster, _division, _roster.rng.randf_range(65, 85))
		if not world().fighters.has(guest.id):
			_roster.fighters[guest.id] = guest
	_pool = _roster.fighters.values()
	_pool.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.level() > b.level())
	_ids = _pool.slice(0, 8).map(func(f: Fighter) -> int: return f.id)


func _step(delta: int) -> void:
	_division = _divs[posmod(_divs.find(_division) + delta, _divs.size())]
	_invites()
	refresh()


func _show_builder(on: bool) -> void:
	_planning = on
	_entry = -1
	scroll().scroll_vertical = 0
	refresh()


func refresh() -> void:
	var c := reset()
	if not _loaded:
		_loaded = true
		for d: Dictionary in DataDB.divisions():
			_divs.append(d.id)
		_night.open_library(GameManager.slot, TV.key(world()))
		_planning = _night.ev == null
		if not _planning:
			_division = _night.division()
			_mode = "belt" if _night.belt else "gp"
			_ring = _night.ev.nation == "JPN"
		var match_up := world().bout(int(params.get("rematch", -1)))
		if match_up != null and (_night.ev == null or _night.ev.done):
			_division = world().fighter(match_up.a).division
			_planning = true
			_mode = "gp"
		_invites()
		if match_up != null and _planning and _roster.fighters.has(match_up.a) and _roster.fighters.has(match_up.b):
			_ids.erase(match_up.a)
			_ids.erase(match_up.b)
			_ids.resize(6)
			_ids.push_front(match_up.a)
			_ids.append(match_up.b)
	if _entry >= 0:
		_picker(c)
	elif _planning:
		_build(c)
	else:
		_program(c)


func _build(c: VBoxContainer) -> void:
	if _night.ev != null:
		c.add_child(UIKit.button("Voltar à última edição", "GhostButton", _show_builder.bind(false), "back"))
	c.add_child(UIKit.tabs([["gp", "Grand Prix"], ["belt", "Defesas de título"]], _mode,
		func(k: String):
			_mode = k
			refresh()))
	var defense := _mode == "belt"
	var divbar := UIKit.hbox()
	divbar.add_child(UIKit.icon_button("back", _step.bind(-1), "Categoria anterior"))
	var heading := UIKit.label(Matchmaker.division_short(_division).to_upper(), "Section")
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	divbar.add_child(heading)
	divbar.add_child(UIKit.icon_button("forward", _step.bind(1), "Próxima categoria"))
	c.add_child(divbar)
	var head := "7 DESAFIOS    /    RECORDE   %d" % _night.best if defense else "8 ATLETAS    /    UMA NOITE"
	c.add_child(UIKit.eyebrow(head, UIColors.D_GOLD))
	c.add_child(FightKit.faceoff(_roster, _roster.fighter(_ids[0]), _roster.fighter(_ids[7]), 176))
	c.add_child(UIKit.segment([["cage", "São Paulo  •  Grade"], ["ring", "Tóquio  •  Ringue"]], "ring" if _ring else "cage",
		func(k: String):
			_ring = k == "ring"
			refresh()))
	c.add_child(UIKit.label("Regras asiáticas  ·  Julgamento da luta inteira" if _ring else "Regras unificadas  ·  Pontos por round", "Meta", true))
	c.add_child(UIKit.button("Defender o cinturão" if defense else "Abrir o Grand Prix", "PrimaryButton", _start, "belt" if defense else "glove"))
	c.add_child(UIKit.label("Exibição com atletas fictícios. O cartel e as finanças ficam intactos.", "Meta", true))
	c.add_child(UIKit.section_header("Convocados", "Sortear", _shuffle_invites))
	var order := [0, 7, 6, 5, 4, 3, 2, 1] if defense else Special.SEEDS
	for i in 8:
		var index: int = order[i]
		var label := "Campeão" if i == 0 else "Desafiante %d" % i
		if not defense:
			label = "Quartas %d   •   %s" % [1 + floori(i / 2.0), "Vermelho" if i % 2 == 0 else "Azul"]
		elif i == 0 and _division.begins_with("F"):
			label = "Campeã"
		c.add_child(_athlete(_roster.fighter(_ids[index]), label, _pick.bind(index)))


func _athlete(f: Fighter, label: String, cb: Callable) -> Control:
	var row := UIKit.hbox(UITokens.S2)
	row.add_child(FightKit.portrait(_roster, f, 80))
	var text := UIKit.vbox(0)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	text.add_child(UIKit.fit_font(UIKit.label(f.display_name(), "H3"), 18))
	text.add_child(UIKit.fit_font(UIKit.label(label + "  ·  " + f.style_label(), "Meta"), 16))
	row.add_child(text)
	row.add_child(UIKit.badge(str(f.level()), UIColors.D_GOLD))
	return UIKit.tap_row(row, cb)


func _shuffle_invites() -> void:
	var pool := _pool.duplicate()
	var draw := RandomNumberGenerator.new()
	draw.randomize()
	_ids.clear()
	for i in 8:
		_ids.append(pool.pop_at(draw.randi_range(0, pool.size() - 1)).id)
	_ids.sort_custom(func(a: int, b: int) -> bool: return _roster.fighter(a).level() > _roster.fighter(b).level())
	refresh()


func _pick(index: int) -> void:
	_entry = index
	_search("")


func _search(value: String, page: int = 0) -> void:
	_query = value
	_page = page
	scroll().scroll_vertical = 0
	refresh()


func _replace(fid: int) -> void:
	var existing := _ids.find(fid)
	if existing >= 0:
		_ids[existing] = _ids[_entry]
	_ids[_entry] = fid
	_show_builder(true)


func _picker(c: VBoxContainer) -> void:
	c.add_child(UIKit.button("Manter " + _roster.fighter(_ids[_entry]).short_name(), "GhostButton", _show_builder.bind(true), "back"))
	var bar := UIKit.hbox()
	var field := LineEdit.new()
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	field.placeholder_text = "Nome, país ou estilo"
	field.text = _query
	field.text_submitted.connect(_search)
	bar.add_child(field)
	bar.add_child(UIKit.icon_button("search", func(): _search(field.text), "Buscar"))
	c.add_child(bar)
	var key := Search.search_key(_query.strip_edges())
	var options := _pool.filter(func(f: Fighter) -> bool:
		return key.is_empty() or Search.search_key("%s %s %s" % [f.display_name(), f.nation + " " + DataDB.nation_name(f.nation), f.style_label()]).contains(key))
	if options.is_empty():
		c.add_child(UIKit.label("Nenhum atleta encontrado.", "Meta"))
	for f: Fighter in options.slice(_page * 10, _page * 10 + 10):
		c.add_child(_athlete(f, "Trocar de posição" if f.id in _ids else f.nation, _replace.bind(f.id)))
	if _page > 0:
		c.add_child(UIKit.button("Anteriores", "GhostButton", _search.bind(_query, _page - 1), "back"))
	if options.size() > (_page + 1) * 10:
		c.add_child(UIKit.button("Mais atletas", "GhostButton", _search.bind(_query, _page + 1), "forward"))


func _save() -> void:
	if not _night.save_library():
		UIManager.toast("Falha ao gravar. Especial disponível nesta sessão.")
	else:
		TV.revision += 1


func _start() -> void:
	var draw := RandomNumberGenerator.new()
	draw.randomize()
	if not _night.start(_roster, _ids, _mode == "belt", _ring, draw.randi()):
		return
	_save()
	_show_builder(false)


func _play(watch: bool) -> void:
	var b := _night.play(_plan, _side)
	if b == null:
		return
	_save()
	_plan = "auto"
	_side = 0
	scroll().scroll_vertical = 0
	if watch:
		_watch(_night.w, [b.id])
	refresh()


func _watch(w: GameWorld, lineup: Array) -> void:
	if not lineup.is_empty():
		UIManager.push("replay", {"tv_world": w, "queue": lineup, "bout": lineup[0]})


func _program(c: VBoxContainer) -> void:
	var w := _night.w
	var ev := _night.ev
	var n := ev.bouts.size()
	var name := "Defesas" if _night.belt else "Grand Prix"
	c.add_child(UIKit.eyebrow("%s #%d   /   %s   /   %s" % [name, _night.edition, Matchmaker.division_short(_night.division()), ev.city], UIColors.D_GOLD))
	if not ev.done:
		_next(c, n)
	elif _night.ended_early:
		c.add_child(UIKit.label("Edição encerrada", "Section"))
		c.add_child(UIKit.button("Novo especial", "PrimaryButton", _show_builder.bind(true)))
	else:
		var winner := w.fighter(_night.advanced.back())
		var row := UIKit.hbox()
		row.add_child(FightKit.cutout(w, winner, 172))
		var summary := UIKit.vbox(4)
		summary.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		summary.add_child(UIKit.icon_rect("belt", 48, UIColors.D_GOLD))
		summary.add_child(UIKit.fit_font(UIKit.label(winner.display_name(), "Section"), 19))
		var title := "Campeã do GP" if winner.sex == "f" else "Campeão do GP"
		if _night.belt:
			title = "Título mantido" if winner.id == _night.seeds[0] else "Mudança de campeão"
		summary.add_child(UIKit.label(title, "Small", true))
		row.add_child(summary)
		c.add_child(row)
		c.add_child(UIKit.button("Assistir em sequência", "PrimaryButton", _watch.bind(w, ev.bouts), "play"))
		c.add_child(UIKit.button("Novo especial", "GhostButton", _show_builder.bind(true)))
	if _night.belt:
		c.add_child(UIKit.label("Defesas vitoriosas   %d    •    Recorde   %d" % [_night.wins, _night.best], "Meta"))
	if n > 0:
		c.add_child(UIKit.section_header("Na TV", "Ver todas", _watch.bind(w, ev.bouts)))
		for i in range(n - 1, -1, -1):
			var b := w.bout(ev.bouts[i])
			var info := "%s   ·   %s   R%d" % [_night.stage(i), b.result.method, b.result.round]
			var result := w.fighter(_night.advanced[i]).short_name()
			if int(b.result.winner) < 0:
				info = "Empate  ·  " + ("título mantido" if _night.belt else "desempate por dano")
			c.add_child(TV.listing(w, b, TV.names(w, b), info + "   ·   " + result, _watch.bind(w, [b.id])))
	if not ev.done and n < 6:
		c.add_child(UIKit.section_header("Próximos confrontos"))
		for i in range(n + 1, 7):
			var pair := _night.pair_at(i)
			var a := w.fighter(pair[0])
			var b := w.fighter(pair[1])
			var names := "%s  ×  %s" % [a.short_name() if a else "A definir", b.short_name() if b else "A definir"]
			c.add_child(UIKit.fit_font(UIKit.label(_night.stage(i) + "    " + names, "Small"), 16))
	if not _night.archive.is_empty():
		c.add_child(UIKit.section_header("Edições anteriores"))
		for data: Dictionary in _night.archive:
			var old := Special.new()
			if old.restore(data):
				var title := "%s #%d  •  %s" % ["Defesas" if old.belt else "GP", old.edition, Matchmaker.division_short(old.division())]
				c.add_child(UIKit.menu_row("play", title, old.ev.city, _watch.bind(old.w, old.ev.bouts)))
	if not ev.done:
		c.add_child(UIKit.button("Encerrar a edição", "GhostButton", _end))


func _end() -> void:
	UIManager.confirm("Encerrar o especial?", "Os confrontos já exibidos ficam na TV.", "Encerrar", func():
		_night.ended_early = true
		_night.ev.done = true
		_save()
		_show_builder(true))


func _next(c: VBoxContainer, n: int) -> void:
	var pair := _night.pair_at(n)
	var w := _night.w
	var a := w.fighter(pair[0])
	var b := w.fighter(pair[1])
	c.add_child(UIKit.label(_night.stage(n).to_upper(), "Title"))
	c.add_child(FightKit.faceoff(w, a, b, 210))
	var condition := UIKit.hbox(16)
	for f: Fighter in [a, b]:
		var col := UIKit.vbox(4)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var fresh := roundi(100 * (1 - _night.fatigue(f.id)))
		col.add_child(UIKit.label("Condição  %d%%" % fresh, "Meta"))
		col.add_child(UIKit.bar(fresh, 100, UIColors.D_GREEN if fresh >= 80 else UIColors.D_GOLD, 6))
		condition.add_child(col)
	c.add_child(condition)
	c.add_child(UIKit.section_header("Estratégia do córner"))
	c.add_child(UIKit.segment([["0", a.short_name()], ["1", b.short_name()]], str(_side), func(k: String): _side = int(k)))
	c.add_child(UIKit.segment([["auto", "Técnico"], ["press", "Pressão"], ["counter", "Contra"], ["ground", "Chão"]], _plan, func(k: String): _plan = k))
	var buttons := UIKit.hbox()
	var play := UIKit.button("Assistir", "PrimaryButton", _play.bind(true), "play")
	var skip := UIKit.button("Simular", "GhostButton", _play.bind(false))
	for button: Button in [play, skip]:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		buttons.add_child(button)
	c.add_child(buttons)
