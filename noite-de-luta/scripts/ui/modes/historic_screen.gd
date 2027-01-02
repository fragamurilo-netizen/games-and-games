extends "res://scripts/ui/modes/mode_screen.gd"
## Lutas históricas: a parede com o cartaz de cada noite e a página da luta escolhida. No celular a página abre por cima
## da parede; no computador ela fica ao lado, parada, enquanto a parede corre.
const Historic := preload("res://scripts/systems/historic_fights.gd")
const Reign := preload("res://scripts/systems/reign_run.gd")
const TOP := "maiores"
const GAP := 12

## Filtro em uso, lembrado enquanto o jogo está aberto.
static var _era := TOP
static var _div := ""
static var _last := ""

var _row := {}
var _side := 0
var _result := {}
var _rows: Array = []
var _detail: VBoxContainer
var _posters := {}


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = I18n.t("Lutas históricas")


func _ready_to_play() -> void:
	if params.has("key"):
		_row = Historic.find(params.key)
		_side = int(params.get("side", 0))


## A página ao lado da parede: só onde as duas cabem.
func _wide() -> bool:
	return HubKit.wide() and UILayout.viewport.y > 700.0


func on_show() -> void:
	# A parede já pendurada fica onde o jogador a deixou: só os objetivos podem ter mudado.
	if _loaded and _live == null and not _posters.is_empty() and not _wide():
		RealWorld.sync(Roster.world())
		for row: Dictionary in _rows:
			if is_instance_valid(_posters.get(row.key)):
				_posters[row.key].done = _done(row)
		return
	super.on_show()


func _finished(w: GameWorld) -> void:
	var b: Bout = w.bouts.values()[0]
	var fresh := Historic.record(_row, _side, b.result)
	_result = {"res": b.result, "fresh": fresh, "side": _side, "w": w}
	Sfx.play("title" if fresh & 8 else ("sign" if fresh > 0 else "tab"), -4.0)


func refresh() -> void:
	var c := reset()
	_posters = {}
	_detail = null
	if not _loaded:
		return
	_rows = Historic.list(-1 if _era == TOP else int(_era), _div)
	if _wide():
		if _row.is_empty():
			_row = Historic.find(_last) if _last != "" else {}
		if _row.is_empty() and not _rows.is_empty():
			_row = _rows[0]
		_detail = UIKit.vbox(18)
		var page := beside(_detail, 0.64)
		_build_detail()
		_wall(page)
	elif params.has("key") and not _row.is_empty():
		_detail = c
		_build_detail()
	else:
		_wall(c)


# --- A parede ------------------------------------------------------------------------------------

func _done(row: Dictionary) -> int:
	var n := 0
	for side in 2:
		for bit in 3:
			n += (Historic.marks(row, side) >> bit) & 1
	return n


func _period() -> String:
	return I18n.t("As maiores") if _era == TOP else _years(History.eras(Roster.world())[int(_era)])


func _years(period: Dictionary) -> String:
	return I18n.t("%d a %d") % [int(period.de), int(period.ate)]


func _wall(c: VBoxContainer) -> void:
	c.add_child(ProgrammeLine.make(I18n.t("Filtro"), _period() + (" · " + Matchmaker.division_short(_div) if _div != "" else ""), _filter))
	if _rows.is_empty():
		c.add_child(HubKit.idle(I18n.t("Nada nesse peso"), "noite"))
		return
	var got := Historic.tally(_rows)
	if got.x > 0:
		c.add_child(DuelSheet.facts([[I18n.t("Objetivos"), "%d / %d" % [got.x, got.y]]]))
	var grid := GridContainer.new()
	grid.columns = clampi(roundi(content_width() / 225.0), 2, 7)
	grid.add_theme_constant_override(&"h_separation", GAP)
	grid.add_theme_constant_override(&"v_separation", GAP)
	c.add_child(grid)
	var each := floorf((content_width() - GAP * (grid.columns - 1)) / grid.columns)
	# A parede chega aos poucos: trocar o filtro no meio não pode misturar as duas.
	var rows := _rows
	var posters := _posters
	UIKit.fill_rows(grid, rows.size(), func(i: int) -> Control:
		var row: Dictionary = rows[i]
		var p := HistoryPoster.hang(Historic.night(row, 0), row)
		p.open(_choose.bind(row), "%s vs %s, %d, %s" % [Historic.short_name(row.a), Historic.short_name(row.b), int(row.year), row.event])
		p.custom_minimum_size = Vector2(each, roundf(each * 1.34))
		p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		p.done = _done(row)
		p.chosen = _wide() and row.key == _row.get("key", "")
		if _wide():
			(p.get_node("Tap") as Button).focus_entered.connect(_preview.bind(row))
		posters[row.key] = p
		return p, grid.columns * 2, 2)


func _filter() -> void:
	var periods := History.eras(Roster.world())
	var eras := [[TOP, "As maiores"]]
	for n in periods.size():
		eras.append([str(n), _years(periods[n]), I18n.t(String(periods[n].nome))])
	PickSheet.filters(I18n.t("Filtro"), [
		["Época", eras, func() -> String: return _era, func(key: String):
			_era = key
			_reload()],
		["Peso", PickSheet.division_items("Todos"), func() -> String: return _div, func(key: String):
			_div = key
			_reload()]],
		func() -> String: return I18n.t("Ver %s") % Fmt.plural(_rows.size(), "luta", "lutas"))


func _reload() -> void:
	if _wide():
		_row = {}
		_last = ""
	_result = {}
	refresh()
	scroll().scroll_vertical = 0


func _choose(row: Dictionary) -> void:
	_last = row.key
	if _wide():
		_preview(row)
	else:
		UIManager.push("historic", {"key": row.key})


## No computador a página acompanha o cartaz escolhido, sem remontar a parede.
func _preview(row: Dictionary) -> void:
	if row.key == _row.get("key", "") or not is_instance_valid(_detail):
		return
	for key: String in [_row.get("key", ""), row.key]:
		if is_instance_valid(_posters.get(key)):
			_posters[key].chosen = key == row.key
	_row = row
	_last = row.key
	_side = 0
	_result = {}
	_again()


func _again() -> void:
	if not is_instance_valid(_detail):
		refresh()
		return
	UIKit.clear(_detail)
	_build_detail()


# --- A luta --------------------------------------------------------------------------------------

func _build_detail() -> void:
	if _row.is_empty():
		return
	var world := Historic.night(_row, _side)
	var b: Bout = world.bouts.values()[0]
	var pair := [world.fighter(b.a), world.fighter(b.b)]
	var look_ := HistoryPoster.look_of(world, world.events.values()[0], int(_row.era))
	var prize := I18n.t("Cinturão") if _row.belt else ""
	var weight := I18n.t("Sem limite de peso") if _row.open else Matchmaker.division_short(_row.div)
	var poster := FightPoster.of_pair(world, pair[0], pair[1], _row.event, " · ".join([prize, weight].filter(func(x: String) -> bool: return x != "")), look_)
	poster.date = Fmt.date_short(int(_row.day), int(_row.month), int(_row.year))
	poster.place = _row.city
	poster.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	poster.custom_minimum_size.y = clampf(UILayout.viewport.y * (0.33 if _wide() else 0.56), 260.0, 460.0) if HubKit.wide() else clampf(UILayout.viewport.y * 0.42, 460.0, 580.0)
	poster.open(Compare.open.bind(pair))
	var second: Color = FightPoster.inks(look_)["second"]
	var parts: Array = [[HubKit.LOOK, poster]]
	if _result.is_empty():
		parts.append_array(_before(second, pair))
	else:
		parts.append_array(_after(second, poster))
	if _wide():
		for part: Array in parts:
			if part[1] != null:
				_detail.add_child(part[1])
	else:
		HubKit.arrange(_detail, parts)


func _before(second: Color, pair: Array) -> Array:
	var parts: Array = []
	if _row.story != "":
		parts.append([HubKit.ACT, _plain(_row.story)])
	parts.append([HubKit.ACT, _goals(second, 0)])
	var rows := OptionList.new()
	rows.add(OptionRow.pick(I18n.t("Você"), [[0, Historic.short_name(_row.a)], [1, Historic.short_name(_row.b)]], _side, func(key: int):
		_side = key
		_again.call_deferred()))
	var start := Historic.late_round(_row)
	if start > 0:
		rows.add(OptionRow.pick(I18n.t("Começa"), [[false, I18n.t("Do início")], [true, I18n.t("No %dº round") % start]], _late, func(on: bool): _late = on))
	rows.add(_camera())
	parts.append([HubKit.ACT, rows])
	if not _wide():
		parts.append([HubKit.ACT, HubKit.index([ProgrammeLine.make(I18n.t("Comparar"), I18n.t("Atributos"), Compare.open.bind(pair))])])
	_answer([[I18n.t("Lutar"), "PrimaryButton", _enter]])
	return parts


## Nome de gente ou de evento no meio: o texto já chega traduzido.
func _plain(text: String) -> Label:
	var l := UIKit.label(text, "", true)
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	return l


func _goals(second: Color, fresh: int) -> Control:
	var done := Historic.marks(_row, _side)
	var list := Historic.goals(_row, _side)
	var lines := []
	for n in list.size():
		lines.append([list[n].text, (done >> n) & 1 == 1, (fresh >> n) & 1 == 1])
	var twist: bool = _side == 1 or _row.kind == "e"
	return PaperSheet.of(PaperChecks.make(I18n.t("Mude a história") if twist else I18n.t("Repita a história"), lines, second))


func _enter() -> void:
	_result = {}
	var late := _late and Historic.late_round(_row) > 0
	_fight(Historic.night(_row, _side, late, randi() % 100000), Historic.goals(_row, _side), late)


# --- Depois da luta ------------------------------------------------------------------------------

func _after(second: Color, poster: FightPoster) -> Array:
	var res: Dictionary = _result.res
	var winner := int(res.get("winner", -1))
	poster.won = winner
	var refs := [_row.a, _row.b] if _side == 0 else [_row.b, _row.a]
	var same: bool = (int(_result.fresh) & 8) != 0 or Historic.exact(_row, _side, res)
	var now_time := "" if Bout.full_time(res) else ", " + Historic.clock_text((int(res.round) - 1) * 300.0 + float(res.time))
	var then_time := "" if _row.kind in ["dec", "e"] else ", " + Historic.clock_text(_row.end)
	var nights := Nights.new().say([[I18n.t("Em %d") % int(_row.year), I18n.t("Empate") if _row.kind == "e" else Historic.short_name(_row.a), Historic.method_name(_row) + then_time],
		[I18n.t("Com você"), I18n.t("Empate") if winner < 0 else Historic.short_name(refs[winner]), _how(res) + now_time]], second, same)
	var parts: Array = [[HubKit.ACT, PaperSheet.of(nights)], [HubKit.ACT, _goals(second, int(_result.fresh))]]
	var echo := Historic.consequence(_row, _side, res)
	if echo != "":
		parts.append([HubKit.ACT, _plain(echo)])
	var lines: Array = []
	if _row.belt and not _row.open and winner == 0 and _result.has("w"):
		lines.append(ProgrammeLine.make(I18n.t("Defender este cinturão"), I18n.t("Reinado"), _keep_going))
	lines.append(ProgrammeLine.make(I18n.t("Trocar de lado"), Historic.short_name(refs[1]), func():
		_side = 1 - _side
		_result = {}
		_again()))
	parts.append([HubKit.ACT, HubKit.index(lines)])
	_answer([[I18n.t("Lutar de novo"), "GhostButton", _enter], [I18n.t("Próxima luta"), "PrimaryButton", _next]])
	return parts


## O título ganho aqui vira um Reinado, contra quem veio depois na história.
func _keep_going() -> void:
	var start := func():
		UIManager.push("reign", {"run": Reign.from_history(_row, _side, _result.w, randi())})
	var open: Variant = Reign.restore()
	if open == null or open.state.over != "":
		start.call()
		return
	UIManager.confirm(I18n.t("Começar outro reinado?"), I18n.t("O reinado de %s, com %s, será trocado por este.") % [Fighter.from_dict(open.state.me).display_name(),
		Fmt.plural(int(open.state.defs), "defesa", "defesas")], I18n.t("Começar"), start)


static func _how(res: Dictionary) -> String:
	var text := String(res.get("detail", res.get("method", "")))
	return text.left(1).to_upper() + text.substr(1)


## A luta seguinte da lista em uso.
func _next() -> void:
	var at := -1
	for n in _rows.size():
		if _rows[n].key == _row.key:
			at = n
	if _rows.is_empty():
		UIManager.back()
		return
	var row: Dictionary = _rows[(at + 1) % _rows.size()]
	_row = row
	_last = row.key
	params["key"] = row.key
	_side = 0
	_result = {}
	refresh()
	scroll().scroll_vertical = 0


## As duas noites lado a lado: a da história e a do jogador. Iguais em tudo, levam o carimbo.
class Nights extends Control:
	var _two: Array = []
	var _tint := FightPoster.INK
	var _same := false

	func say(two: Array, tint: Color, same: bool) -> Nights:
		_two = two
		_tint = tint
		_same = same
		# O carimbo fica acima das duas colunas, sem cobrir nome nenhum.
		custom_minimum_size.y = 124.0 + (34.0 if same else 0.0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		resized.connect(queue_redraw)
		return self

	func _draw() -> void:
		var half := size.x * 0.5
		var top := 34.0 if _same else 0.0
		draw_rect(Rect2(half - 1.5, top + 4, 3, size.y - top - 8), Color(FightPoster.INK, 0.9))
		for i in 2:
			var x := 0.0 if i == 0 else half + 18.0
			var room := half - 18.0
			PosterLabel.print_line(self, Rect2(x, top, room, 30), String(_two[i][0]).to_upper(), 25, _tint if i == 1 else Color(FightPoster.INK, 0.62), 92.0)
			PosterLabel.print_line(self, Rect2(x, top + 34, room, 44), String(_two[i][1]).to_upper(), 46, FightPoster.INK, 104.0)
			PosterLabel.print_line(self, Rect2(x, top + 86, room, 30), String(_two[i][2]), 24, Color(FightPoster.INK, 0.8), 88.0)
		if not _same:
			return
		var words := I18n.t("Igual à história").to_upper()
		var font := Fonts.cut(900.0, 92.0)
		var wide := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 27).x
		draw_set_transform(Vector2(wide * 0.5 + 12.0, 12.0), deg_to_rad(-2.0))
		TapeBox.paint(get_canvas_item(), Rect2(-wide * 0.5 - 14.0, -20, wide + 28.0, 40), UIColors.L_RED, 6.0)
		draw_string(font, Vector2(-wide * 0.5, 27 * PosterLabel.CAP * 0.5), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 27, Color.WHITE)
		draw_set_transform(Vector2.ZERO)
