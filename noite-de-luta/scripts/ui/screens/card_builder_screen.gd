extends BaseScreen
## Modo Noite, a mesa do card: competição, arena, as lutas em ordem e o botão que abre os portões.
## O rascunho fica guardado até a noite começar.
const Roster := preload("res://scripts/systems/exhibition_roster.gd")
const Show := preload("res://scripts/systems/exhibition_show.gd")
const Night := preload("res://scripts/systems/fight_night.gd")
const Store := preload("res://scripts/systems/mode_file.gd")
const Page := preload("res://scripts/ui/components/front_page.gd")
const DRAFT := "user://card_%s.sav"
const GOLD := Color("#FFCF4A")
const COUNTS := [3, 5, 7, 10, 13]

var _show := Show.plan()
## Da primeira luta da noite à principal: {"a", "b", "rounds", "belt"}, com as fichas completas.
var _bouts: Array = []
var _loaded := false
var _rng := RandomNumberGenerator.new()


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = I18n.t("Montar card")
	screen_subtitle = I18n.t("Modo Noite")
	show_nav = false
	max_content_width = 1480.0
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
			_bouts.append(_pack(pair, rounds, belt))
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
		fresh.append(_pack(typed, 5 if main else 3, main and Roster.champion(code, last) == pair[0]))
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


func _begin() -> void:
	if _bouts.is_empty():
		return
	var w := Show.create(_show, _bouts.size(), randi())
	var ev: FightEvent = w.events.values()[0]
	for i in _bouts.size():
		var row: Dictionary = _bouts[i]
		var show := _show.duplicate()
		show.rounds = row.rounds
		show.belt = row.belt
		var pair: Array[Fighter] = [_fighter(row, "a"), _fighter(row, "b")]
		if not Show.book(w, w.bout(ev.bouts[i]), pair, show):
			UIManager.toast(I18n.t("Confira a categoria dos dois atletas."))
			return
	w.set_meta(&"show", _show.duplicate())
	if not Night.save(w):
		UIManager.toast(I18n.t("Não foi possível salvar a noite de lutas."))
		return
	Store.erase(path())
	Sfx.play("gongo", -6.0)
	UIManager.replace("fight_night")


func _open_comps() -> void:
	PickSheet.open("Competição", Show.competitions(), _show.comp, func(key: String):
		_show.comp = key
		_show.arena = int(Show.HOME.get(key, Show.HOME.get(Show.org_of(key), 28)))
		_keep())


func _open_arenas() -> void:
	var items := []
	for i in Show.ARENAS.size():
		items.append([str(i), Show.arena_line(i)])
	PickSheet.open("Arena", items, str(_show.arena), func(key: String):
		_show.arena = int(key)
		_keep())


func refresh() -> void:
	var c := reset()
	if not _loaded:
		return
	var wide := UILayout.is_landscape()
	var left := UIKit.vbox(UITokens.S2)
	var right := UIKit.vbox(5)
	if wide:
		var row := UIKit.hbox(UITokens.S5)
		c.add_child(row)
		left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		right.size_flags_stretch_ratio = 1.4
		row.add_child(left)
		row.add_child(right)
	else:
		c.add_child(left)
		c.add_child(right)
	left.add_child(Page.heading(I18n.t("A noite")))
	left.add_child(UIKit.setting(I18n.t("Competição"), PickSheet.button(Show.comp_name(_show.comp), _open_comps)))
	left.add_child(UIKit.setting(I18n.t("Arena"), PickSheet.button(Show.arena_name(_show.arena), _open_arenas)))
	left.add_child(UIKit.label(Show.arena_line(_show.arena), "Meta", true))
	var add := UIKit.button(I18n.t("Adicionar luta"), "GhostButton", _add, "plus")
	add.name = "Adicionar"
	left.add_child(add)
	left.add_child(UIKit.label(I18n.t("Ou complete o card com lutas da casa:"), "Small", true))
	var counts := UIKit.hbox(UITokens.S1)
	for n: int in COUNTS:
		var b := UIKit.button(str(n), "GhostButton", _complete.bind(n))
		b.accessibility_name = I18n.t("Completar com %d lutas") % n
		b.disabled = n <= _bouts.size()
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UIKit.shrink_button(b)
		counts.add_child(b)
	left.add_child(counts)
	if FileAccess.file_exists(Night.FILE):
		left.add_child(UIKit.label(I18n.t("Começar substitui a noite guardada. As noites encerradas continuam no arquivo."), "Meta", true))
	var clear := I18n.t("Limpar") if not _bouts.is_empty() else ""
	right.add_child(Page.heading(I18n.t("Card") + "   %d / %d" % [_bouts.size(), Night.MAX_BOUTS], clear, func():
		_bouts.clear()
		_keep()))
	if _bouts.is_empty():
		right.add_child(UIKit.label(I18n.t("O card está vazio. A última luta da lista é a principal."), "Small", true))
	# Como no cartaz: a principal em cima.
	for i in range(_bouts.size() - 1, -1, -1):
		right.add_child(_row(i))
	var go := UIKit.button(I18n.t("Abrir os portões"), "PrimaryButton", _begin)
	go.disabled = _bouts.is_empty()
	footer().add_child(go)
	if go.disabled:
		add.name = "PCDefault"
	else:
		go.name = "PCDefault"


func _row(i: int) -> Control:
	var row: Dictionary = _bouts[i]
	var a := _fighter(row, "a")
	var b := _fighter(row, "b")
	var main := i == _bouts.size() - 1
	var box := UIKit.hbox(4)
	var face := UIKit.button("", "GhostButton", _edit.bind(i))
	face.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	face.custom_minimum_size.y = 84 if main else 70
	face.accessibility_name = "%s  ×  %s" % [a.short_name(), b.short_name()]
	var info := Matchmaker.division_short(a.division) + "  ·  %d R" % int(row.rounds)
	if row.belt:
		info = I18n.t("Cinturão") + "  ·  " + info
	if main:
		info = I18n.t("Principal") + "  ·  " + info
	face.draw.connect(func():
		var s := face.size
		var font := Fonts.condensed(740)
		if not face.is_hovered() and not face.has_focus():
			face.draw_rect(Rect2(Vector2.ZERO, s), Color("#3A1820") if main else Color("#15181E"))
		if main:
			face.draw_rect(Rect2(0, 0, 6, s.y), Color("#EF1934"))
		var text := face.accessibility_name.to_upper()
		var px := 28 if main else 25
		while px > 17 and font.get_string_size(text, 0, -1, px).x > s.x - 32:
			px -= 1
		face.draw_string(font, Vector2(18, s.y * 0.5 - 1), text, 0, s.x - 30, px, Color.WHITE)
		face.draw_string(Fonts.ui(620, 88), Vector2(18, s.y * 0.5 + 24), info, 0, s.x - 30, 18, GOLD if row.belt else UIColors.ON_INK_MUTED))
	box.add_child(face)
	for item: Array in [["up", 1, "Subir no card", i < _bouts.size() - 1], ["down", -1, "Descer no card", i > 0]]:
		var move := UIKit.icon_button(item[0], _move.bind(i, item[1]), I18n.t(item[2]))
		move.disabled = not item[3]
		box.add_child(move)
	box.add_child(UIKit.icon_button("close", func():
		_bouts.remove_at(i)
		_keep(), I18n.t("Tirar do card")))
	return box
