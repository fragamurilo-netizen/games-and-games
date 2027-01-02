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
var _page_tv := "fight"
var _entry := -1
var _page := 0
var _query := ""
var _divs := []
var _roster := GameWorld.new()
var _pool := []
var _ids := []


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = "Noite de exibição"
	screen_subtitle = TV.NAME
	show_nav = false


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


func _show_builder(on: bool) -> void:
	_page_tv = "fight"
	_plan = "auto"
	_side = 0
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
	hide_footer()
	c.add_theme_constant_override(&"separation", 20)
	if _entry >= 0:
		_picker(c)
	elif _planning:
		_build(c)
	else:
		_program(c)


## Voltar na escolha de um atleta (ou na montagem de outra edição) desfaz só esse passo.
func editor_back() -> bool:
	if _entry >= 0:
		_show_builder(true)
		return true
	if _planning and _night.ev != null and _loaded:
		_show_builder(false)
		return true
	return false


func _build(c: VBoxContainer) -> void:
	var defense := _mode == "belt"
	var poster := FightPoster.of_pair(_roster, _roster.fighter(_ids[0]), _roster.fighter(_ids[7]),
		I18n.t("Sete desafios") if defense else I18n.t("Grand Prix"), Matchmaker.division_short(_division))
	var page := beside(HubKit.sized(poster), 0.9)
	var rows := UIKit.vbox(0)
	rows.add_child(OptionRow.pick(I18n.t("Formato"), [["gp", I18n.t("Oito numa noite")], ["belt", I18n.t("Defender o cinturão")]], _mode, func(k: String):
		_mode = k
		refresh.call_deferred()))
	rows.add_child(OptionRow.pick(I18n.t("Categoria"), _divs.map(func(d: String) -> Array: return [d, Matchmaker.division_short(d)]), _division, func(d: String):
		_division = d
		_invites()
		refresh.call_deferred()))
	rows.add_child(OptionRow.pick(I18n.t("Palco"), [[false, I18n.t("Octógono, São Paulo")], [true, I18n.t("Ringue, Tóquio")]], _ring, func(on: bool):
		_ring = on
		refresh.call_deferred()))
	page.add_child(rows)
	var words := I18n.t("Os juízes olham a luta inteira.") if _ring else I18n.t("Pontos round a round.")
	if defense and _night.best > 0:
		words += " " + I18n.t("Seu recorde é de %d defesas.") % _night.best
	page.add_child(UIKit.label(words + " " + I18n.t("Nada daqui mexe na sua carreira."), "Small", true))
	var order := [0, 7, 6, 5, 4, 3, 2, 1] if defense else Special.SEEDS
	var people := []
	for i in 8:
		var index: int = order[i]
		var label := (I18n.t("Campeã") if _division.begins_with("F") else I18n.t("Campeão")) if i == 0 else I18n.t("Desafiante %d") % i
		if not defense:
			label = I18n.t("Quartas %d") % (1 + floori(i / 2.0))
		people.append(_athlete(_roster.fighter(_ids[index]), label, _pick.bind(index)))
	page.add_child(PaperSheet.list(I18n.t("Convocados"), people))
	page.add_child(ProgrammeLine.make(I18n.t("Sortear outros nomes"), "", _shuffle_invites))
	DuelSheet.answers(footer(), [[I18n.t("Abrir a série") if defense else I18n.t("Abrir o Grand Prix"), "PrimaryButton", _start]])


func _athlete(f: Fighter, label: String, cb: Callable) -> Control:
	var row := PaperRow.of(_roster, f, cb)
	row.under = "%s, %s" % [label, f.style_label().to_lower()]
	row.side = str(f.level())
	return row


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
	var now := _roster.fighter(_ids[_entry])
	c.add_child(UIKit.label(I18n.t("Quem entra no lugar de %s?") % now.short_name(), "Title", true))
	var field := LineEdit.new()
	field.placeholder_text = I18n.t("Nome, país ou estilo")
	field.clear_button_enabled = true
	field.text = _query
	field.text_submitted.connect(_search)
	c.add_child(field)
	var key := Search.search_key(_query.strip_edges())
	var options := _pool.filter(func(f: Fighter) -> bool:
		return f != now and (key.is_empty() or Search.search_key("%s %s %s" % [f.display_name(), f.nation + " " + DataDB.nation_name(f.nation), f.style_label()]).contains(key)))
	if options.is_empty():
		c.add_child(UIKit.label(I18n.t("Nenhum atleta encontrado."), "", true))
		return
	var rows := []
	for f: Fighter in options.slice(0, (_page + 1) * 10):
		rows.append(_athlete(f, I18n.t("Troca de lugar") if f.id in _ids else I18n.t(DataDB.nation_name(f.nation)), _replace.bind(f.id)))
	c.add_child(PaperSheet.list("", rows))
	if options.size() > rows.size():
		c.add_child(UIKit.button(I18n.t("Mais atletas"), "GhostButton", func():
			_page += 1
			refresh()))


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
	var ev := _night.ev
	sections([["fight", I18n.t("Resultado") if ev.done else I18n.t("Próxima luta")],
		["bracket", I18n.t("Desafios") if _night.belt else I18n.t("Chave")],
		["archive", I18n.t("Reprises")]], _page_tv, _switch_program)
	match _page_tv:
		"bracket":
			_bracket(c)
		"archive":
			_replays(c)
		_:
			if ev.done:
				_result(c)
			else:
				_next(c, ev.bouts.size())


func _named() -> String:
	return I18n.t("Sete desafios") if _night.belt else I18n.t("Grand Prix %d") % _night.edition


## A edição acabou: quem ficou com o título, o caminho dele e a próxima.
func _result(c: VBoxContainer) -> void:
	var w := _night.w
	DuelSheet.answers(footer(), [[I18n.t("Montar outra noite"), "PrimaryButton", _show_builder.bind(true)]])
	if _night.ended_early or _night.advanced.is_empty():
		c.add_child(HubKit.idle(I18n.t("Noite encerrada"), "octogono"))
		return
	var winner := w.fighter(_night.advanced.back())
	var title := I18n.t("Campeã do GP") if winner.sex == "f" else I18n.t("Campeão do GP")
	if _night.belt:
		title = I18n.t("Manteve o cinturão") if winner.id == _night.seeds[0] else I18n.t("Tomou o cinturão")
	var poster := AthletePoster.of_prize(w, winner, _named(), title)
	poster.custom_minimum_size.y = HubKit.poster_height(true)
	var page := beside(poster, 0.9)
	var facts := []
	if _night.belt:
		facts.append([I18n.t("Defesas"), str(_night.wins)])
		facts.append([I18n.t("Recorde"), str(_night.best)])
	var score := _night.score()
	if score.y > 0:
		facts.append([I18n.t("Palpites certos"), I18n.t("%d de %d") % [score.x, score.y]])
	facts.append_array(_path_to_title(winner.id))
	page.add_child(DuelSheet.facts(facts))
	page.add_child(HubKit.index([
		ProgrammeLine.make(I18n.t("Assistir ao caminho até o título"), "", _watch.bind(w, _road(winner.id))),
		ProgrammeLine.make(I18n.t("Assistir à noite inteira"), Fmt.plural(_night.ev.bouts.size(), "luta", "lutas"), _watch.bind(w, _night.ev.bouts))]))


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
	var poster := FightPoster.of_pair(w, a, b, _night.stage(n), Matchmaker.division_short(_night.division()))
	var page := beside(HubKit.sized(poster), 0.9)
	# O que cada um traz da luta anterior, e o atendimento extra que só dá para usar uma vez.
	var body := []
	var care := []
	for f: Fighter in [a, b]:
		var fresh := roundi(100 * (1 - _night.fatigue(f.id)))
		if n > 0:
			body.append([I18n.t("Condição de %s") % f.short_name(), "%d%%" % fresh, UIColors.TEXT if fresh >= 80 else UIColors.ORANGE])
		if _night.can_recover(f.id):
			care.append(ProgrammeLine.say(I18n.t("Atender %s") % f.short_name(), "+%d" % roundi(100 * minf(Special.CARE, _night.fatigue(f.id))), _recover.bind(f.id), I18n.t("Um atendimento extra por noite"), UIColors.GREEN))
	if not body.is_empty():
		page.add_child(DuelSheet.facts(body))
	var rows := UIKit.vbox(0)
	for line: Control in care:
		rows.add_child(line)
	var score := _night.score()
	var guess := I18n.t("Seu palpite") if score.y == 0 else I18n.t("Palpite (%d de %d)") % [score.x, score.y]
	rows.add_child(OptionRow.pick(guess, [["-1", I18n.t("Sem palpite")], [str(a.id), a.short_name()], [str(b.id), b.short_name()]], str(_night.picks.get(n, -1)), _pick_winner))
	rows.add_child(OptionRow.pick(I18n.t("Seu córner"), [[0, a.short_name()], [1, b.short_name()]], _side, func(k: int): _side = k))
	rows.add_child(OptionRow.pick(I18n.t("Plano"), [["auto", I18n.t("Do técnico")], ["press", I18n.t("Pressão")], ["counter", I18n.t("Contra-ataque")], ["ground", I18n.t("Chão")]], _plan, func(k: String): _plan = k))
	page.add_child(rows)
	page.add_child(HubKit.index([DuelSheet.compare_line(w, a, b), ProgrammeLine.make(I18n.t("Encerrar a noite"), "", _end)]))
	DuelSheet.answers(footer(), [[I18n.t("Só o resultado"), "GhostButton", _play.bind(false)], [I18n.t("Assistir"), "PrimaryButton", _play.bind(true)]])


func _switch_program(key: String) -> void:
	_page_tv = key
	scroll().scroll_vertical = 0
	refresh()


## A chave impressa: cada fase, o resultado do que já passou e a luta de agora. Tocar no duelo resolvido abre só a
## gravação dele.
func _bracket(c: VBoxContainer) -> void:
	var n := _night.ev.bouts.size()
	var w := _night.w
	if n == 0 and _night.ended_early:
		c.add_child(UIKit.label(I18n.t("Nenhuma luta disputada."), "H3", true))
		return
	var phase := ""
	var rows := []
	for i in 7:
		var section := I18n.t("Defesas do cinturão")
		if not _night.belt:
			section = I18n.t("Quartas de final") if i < 4 else (I18n.t("Semifinais") if i < 6 else I18n.t("Final"))
		if section != phase:
			if not rows.is_empty():
				c.add_child(PaperSheet.list(phase, rows))
			phase = section
			rows = []
		var two := _night.pair_at(i).map(func(id: int) -> String: return w.fighter(id).short_name() if w.fighter(id) != null else I18n.t("A definir"))
		var now := i == n and not _night.ev.done
		var done := i < n
		var row := PaperRow.plain("%s vs %s" % two, _watch.bind(w, [_night.ev.bouts[i]]) if done else (_switch_program.bind("fight") if now else Callable()))
		row.lead = str(i + 1)
		if done:
			var info := w.bout(_night.ev.bouts[i])
			row.under = I18n.t("Passou %s") % w.fighter(_night.advanced[i]).short_name()
			row.side = "%s R%d" % [info.result.method, info.result.round]
		elif now:
			row.under = I18n.t("Agora")
			row.loud = true
			row.mine = true
		rows.append(row)
		if (_night.belt or _night.ended_early) and _night.ev.done and i + 1 >= n:
			break
	if not rows.is_empty():
		c.add_child(PaperSheet.list(phase, rows))


func _recover(fid: int) -> void:
	if not _night.can_recover(fid):
		return
	var f := _night.w.fighter(fid)
	var restore_points := roundi(minf(Special.CARE, _night.fatigue(fid)) * 100)
	UIManager.confirm(I18n.t("Atendimento para %s?") % f.short_name(),
		I18n.t("A condição sobe %d pontos. Há um atendimento extra por edição.") % restore_points,
		I18n.t("Usar agora"), func():
			if _night.recover(fid):
				_save()
				refresh())


func _pick_winner(id: String) -> void:
	if _night.predict(int(id)):
		_save()


func _road(winner: int) -> Array:
	return _night.ev.bouts.filter(func(id: int) -> bool:
		var b := _night.w.bout(id)
		return winner == b.a or winner == b.b)


func _path_to_title(winner: int) -> Array:
	var strikes := 0
	var takedowns := 0
	for id: int in _road(winner):
		var b := _night.w.bout(id)
		var stats: Array = b.result.get("stats", [])
		if stats.size() == 2:
			var totals: Dictionary = stats[0 if winner == b.a else 1]
			strikes += int(totals.get("sig_land", 0))
			takedowns += int(totals.get("td", 0))
	return [[I18n.t("Golpes significativos"), str(strikes)], [I18n.t("Quedas"), str(takedowns)]]


func _replays(c: VBoxContainer) -> void:
	var w := _night.w
	var ev := _night.ev
	var n := ev.bouts.size()
	if n == 0 and _night.archive.is_empty():
		c.add_child(UIKit.label(I18n.t("Nenhuma luta disputada."), "H3", true))
	if n > 0:
		var v := UIKit.vbox(0)
		v.add_child(UIKit.section_header(I18n.t("Esta noite"), I18n.t("Ver todas"), _watch.bind(w, ev.bouts)))
		for i in range(n - 1, -1, -1):
			var b := w.bout(ev.bouts[i])
			var info := I18n.t("Venceu %s, %s no round %d") % [w.fighter(_night.advanced[i]).short_name(), b.result.method, b.result.round]
			if int(b.result.winner) < 0:
				info = I18n.t("Empate. O título não mudou de mão.") if _night.belt else I18n.t("Empate. Passou quem causou mais dano.")
			elif _night.picks.has(i):
				info += ". " + (I18n.t("Você acertou") if _night.picks[i] == int(b.result.winner_id) else I18n.t("Você errou"))
			v.add_child(TV.listing(w, b, TV.names(w, b), info, _watch.bind(w, [b.id])))
		c.add_child(v)
	if not _night.archive.is_empty():
		var v := UIKit.vbox(0)
		v.add_child(UIKit.section_header(I18n.t("Edições anteriores")))
		for data: Dictionary in _night.archive:
			var old := Special.new()
			if old.restore(data):
				v.add_child(ProgrammeLine.say("%s, %s" % [I18n.t("Sete desafios") if old.belt else I18n.t("Grand Prix %d") % old.edition, Matchmaker.division_short(old.division())], old.ev.city, _watch.bind(old.w, old.ev.bouts)))
		c.add_child(v)
