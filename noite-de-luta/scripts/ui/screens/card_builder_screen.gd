extends BaseScreen
## A mesa do card da Noite de lutas. Já abre com uma noite pronta da competição escolhida: dá para abrir os portões na
## hora ou trocar competição, arena, número de lutas e cada confronto. O rascunho fica guardado até a noite começar.
const Roster := preload("res://scripts/systems/exhibition_roster.gd")
const Show := preload("res://scripts/systems/exhibition_show.gd")
const Night := preload("res://scripts/systems/fight_night.gd")
const Store := preload("res://scripts/systems/mode_file.gd")
const DRAFT := "user://card_%s.sav"
const COUNTS := [1, 3, 5, 7, 10, 13]
const START := 5

var _show := Show.plan()
## Da primeira luta da noite à principal: {"a", "b", "rounds", "belt"}, com as fichas completas. "casa" marca as que o
## jogo sugeriu e ninguém mexeu: elas mudam junto com a competição.
var _bouts: Array = []
var _loaded := false
var _rng := RandomNumberGenerator.new()


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = I18n.t("Montar card")
	show_nav = false
	max_content_width = 1700.0
	_rng.randomize()


static func path() -> String:
	return DRAFT % ("real" if AppSettings.world_real else "ficticio")


func on_show() -> void:
	if not _loaded:
		_load.call_deferred()
		return
	RealWorld.sync(Roster.world())
	refresh()


func _load() -> void:
	await Roster.ensure(get_tree())
	if not is_inside_tree():
		return
	_loaded = true
	var saved := Store.read(path())
	if Show.valid(saved.get("show")) and saved.get("bouts") is Array:
		_show = saved.show
		_bouts = saved.bouts.filter(func(b: Variant) -> bool:
			return b is Dictionary and b.get("a") is Dictionary and b.get("b") is Dictionary and int(b.get("rounds", 0)) in [1, 3, 5])
	if _bouts.is_empty():
		_complete(START)
	else:
		refresh()


func _keep() -> void:
	Store.write(path(), {"show": _show, "bouts": _bouts})
	refresh()


func _fighter(row: Dictionary, corner: String) -> Fighter:
	return Fighter.from_dict(row[corner])


func _pack(pair: Array[Fighter], rounds: int, belt: bool) -> Dictionary:
	return {"a": pair[0].to_dict().duplicate(true), "b": pair[1].to_dict().duplicate(true), "rounds": rounds, "belt": belt}


func _add() -> void:
	if _bouts.size() >= Night.MAX_BOUTS:
		UIManager.toast(I18n.t("O card já está cheio."))
		return
	UIManager.push("fighter_pick", {"show": _show, "title": I18n.t("Nova luta"), "action": I18n.t("Pôr no card"),
		"done": func(pair: Array[Fighter], rounds: int, belt: bool):
			_bouts.insert(maxi(0, _bouts.size() - 1), _pack(pair, rounds, belt))
			_keep()
			UIManager.back()})


func _edit(i: int) -> void:
	var row: Dictionary = _bouts[i]
	var show := _show.duplicate()
	show.rounds = row.rounds
	show.belt = row.belt
	UIManager.push("fighter_pick", {"show": show, "title": I18n.t("Editar confronto"), "action": I18n.t("Aplicar ao card"),
		"preset": [_fighter(row, "a"), _fighter(row, "b")],
		"done": func(pair: Array[Fighter], rounds: int, belt: bool):
			_bouts[i] = _pack(pair, rounds, belt)
			_keep()
			UIManager.back()})


func _move(i: int, d: int) -> void:
	var to := i + d
	if to in range(_bouts.size()):
		var row: Variant = _bouts[i]
		_bouts[i] = _bouts[to]
		_bouts[to] = row
		_keep()


## Mais lutas entram por baixo do card; menos lutas tiram as de baixo.
func _set_count(n: int) -> void:
	if n < _bouts.size():
		_bouts = _bouts.slice(_bouts.size() - n)
		_keep()
	else:
		_complete(n)


## As lutas sugeridas saem e entram outras, da casa que está valendo.
func _renew() -> void:
	var n := maxi(START if _bouts.is_empty() else 0, _bouts.size())
	_bouts = _bouts.filter(func(b: Dictionary) -> bool: return not b.get("casa", false))
	_complete(n)


func _names() -> Dictionary:
	var used := {}
	for row: Dictionary in _bouts:
		for corner: String in ["a", "b"]:
			used[_fighter(row, corner).display_name()] = true
	return used


## Completa o card com lutas equilibradas da casa. A principal vale o cinturão quando a casa tem dono.
func _complete(count: int) -> void:
	var code := Show.org_of(_show.comp)
	var divs := Roster.divisions(code)
	if divs.is_empty():
		code = "ufc"
		divs = Roster.divisions(code)
	var used := _names()
	var missing := count - _bouts.size()
	var fresh := []
	var last := ""
	for n in missing:
		var main := _bouts.is_empty() and n == missing - 1
		var pair := _suggest(code, divs, used, last, main, float(n) / maxf(1.0, count - 1.0))
		if pair.is_empty():
			break
		last = (pair[0] as Fighter).division
		var typed: Array[Fighter] = [pair[0], pair[1]]
		var row := _pack(typed, 5 if main else 3, main and Roster.champion(code, last) == pair[0])
		row["casa"] = true
		fresh.append(row)
	# As que já estavam escolhidas continuam no alto do card.
	_bouts = fresh + _bouts
	_keep()


func _suggest(code: String, divs: Array, used: Dictionary, last: String, main: bool, height: float) -> Array:
	for attempt in 40:
		var div: String = divs[_rng.randi_range(0, divs.size() - 1)]
		if div == last and divs.size() > 1 and attempt < 25:
			continue
		var list := Roster.fighters(code, div).filter(func(f: Fighter) -> bool: return not used.has(f.display_name()))
		if list.size() < 2:
			continue
		# A lista vem do campeão para baixo: quanto mais alto no card, mais perto do topo.
		var top := 0
		if not main:
			top = clampi(int((1.0 - height) * minf(list.size() - 2, 18.0)) + _rng.randi_range(0, 3), 0, list.size() - 2)
		var a: Fighter = list[top]
		var b: Fighter = list[mini(top + _rng.randi_range(1, 2), list.size() - 1)]
		if main and Roster.champion(code, div) != a and attempt < 25:
			continue
		used[a.display_name()] = true
		used[b.display_name()] = true
		return [a, b]
	return []


## A noite inteira, pronta para começar ou para imprimir no cartaz.
func _night(world_seed: int) -> GameWorld:
	var w := Show.create(_show, _bouts.size(), world_seed)
	var ev: FightEvent = w.events.values()[0]
	for i in _bouts.size():
		var row: Dictionary = _bouts[i]
		var show := _show.duplicate()
		show.rounds = row.rounds
		show.belt = row.belt
		var pair: Array[Fighter] = [_fighter(row, "a"), _fighter(row, "b")]
		if not Show.book(w, w.bout(ev.bouts[i]), pair, show):
			return null
	w.set_meta(&"show", _show.duplicate())
	return w


func _begin() -> void:
	if _bouts.is_empty():
		return
	var w := _night(randi())
	if w == null:
		UIManager.toast(I18n.t("Confira a categoria dos dois atletas."))
		return
	if not Night.save(w):
		UIManager.toast(I18n.t("Não foi possível salvar a noite de lutas."))
		return
	Store.erase(path())
	Sfx.play("gongo", -6.0)
	UIManager.replace("fight_night")


func _open_comps() -> void:
	ModeKit.pick_comp(_show.comp, func(key: String):
		_show.comp = key
		_show.arena = ModeKit.home_of(key)
		_renew())


func _open_arenas() -> void:
	ModeKit.pick_arena(int(_show.arena), func(i: int):
		_show.arena = i
		_keep())


func refresh() -> void:
	var c := reset()
	if not _loaded:
		return
	var w := _night(1) if not _bouts.is_empty() else null
	var wide := HubKit.wide()
	var parts: Array = []
	var ev: FightEvent = null
	if w != null:
		ev = w.events.values()[0]
		var main := w.bout(ev.bouts[-1])
		parts.append([HubKit.LOOK, ModeKit.poster(w, main, ev).open(_sheet.bind(_bouts.size() - 1))])
	else:
		parts.append([HubKit.LOOK, ModeKit.cover(I18n.t("Card vazio"), "noite", 0.44)])
	var rows := OptionList.new()
	rows.add(OptionRow.go(I18n.t("Competição"), _open_comps, "", Show.comp_name(_show.comp)))
	rows.add(OptionRow.go(I18n.t("Arena"), _open_arenas, "", Show.arena_name(int(_show.arena))))
	var counts := COUNTS.duplicate()
	if _bouts.size() not in counts:
		counts.append(_bouts.size())
		counts.sort()
	rows.add(OptionRow.pick(I18n.t("Lutas"), counts.map(func(n: int) -> Array: return [n, str(n)]), _bouts.size(), func(n: int): _set_count.call_deferred(n)))
	parts.append([HubKit.LOOK if wide else HubKit.ACT, rows])
	if w != null:
		# Em pé a principal já está no cartaz logo acima.
		var bill := CardBill.of_event(w, ev, null if wide else w.bout(ev.bouts[-1]), func(b: Bout): _sheet(ev.bouts.find(b.id)), true)
		if bill != null:
			parts.append([HubKit.ACT, bill])
	var add := ProgrammeLine.make(I18n.t("Adicionar luta"), I18n.t("Escolher os dois"), _add)
	var again := ProgrammeLine.make(I18n.t("Sortear outro card"), Roster.org_name(Show.org_of(_show.comp)), func():
		_bouts.clear()
		_renew())
	parts.append([HubKit.ACT, HubKit.index([add, again])])
	HubKit.arrange(c, parts)
	DuelSheet.answers(footer(), [[I18n.t("Abrir os portões"), "PrimaryButton", _begin, _bouts.is_empty()]])
	(footer().find_children("*", "Button", true, false)[0] as Button).name = "PCDefault"


## O que se faz com uma luta do card.
func _sheet(i: int) -> void:
	var row: Dictionary = _bouts[i]
	var v := UIKit.vbox(0)
	v.custom_minimum_size.x = 560
	v.add_child(UIKit.label("%s vs %s" % [_fighter(row, "a").short_name(), _fighter(row, "b").short_name()], "Title", true))
	var rules := OptionList.new()
	rules.add(ModeKit.rounds(int(row.rounds), func(n: int):
		row.rounds = n
		row.erase("casa")
		_keep()))
	rules.add(OptionRow.pick(I18n.t("Cinturão"), [[false, I18n.t("Não")], [true, I18n.t("Em jogo")]], bool(row.belt), func(on: bool):
		row.belt = on
		row.erase("casa")
		_keep()))
	v.add_child(rules)
	var act := func(words: String, now: String, go: Callable):
		v.add_child(ProgrammeLine.make(words, now, func():
			UIManager.close_modal()
			go.call()))
	act.call(I18n.t("Trocar os atletas"), "", _edit.bind(i))
	if i < _bouts.size() - 1:
		act.call(I18n.t("Subir no card"), I18n.t("Vira a principal") if i == _bouts.size() - 2 else "", _move.bind(i, 1))
	if i > 0:
		act.call(I18n.t("Descer no card"), "", _move.bind(i, -1))
	act.call(I18n.t("Tirar do card"), "", func():
		_bouts.remove_at(i)
		_keep())
	UIManager.show_modal(v, true)
