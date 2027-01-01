extends "res://scripts/ui/modes/mode_screen.gd"
## Lutas históricas: a lista das noites e a página de cada luta. Em pé, a página abre por cima da
## lista; na tela larga, as duas ficam lado a lado.
const Historic := preload("res://scripts/systems/historic_fights.gd")
const Reign := preload("res://scripts/systems/reign_run.gd")
const TOP := "maiores"

## Filtro em uso, lembrado enquanto o jogo está aberto.
static var _era := TOP
static var _div := ""
static var _last := ""

var _row := {}
var _side := 0
var _result := {}
var _rows: Array = []
var _detail: VBoxContainer
var _list: ScrollContainer
var _buttons := {}


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = I18n.t("Lutas históricas")


func _ready_to_play() -> void:
	if params.has("key"):
		_row = Historic.find(params.key)
		_side = int(params.get("side", 0))


func _wide() -> bool:
	return UILayout.is_landscape()


func _finished(w: GameWorld) -> void:
	var b: Bout = w.bouts.values()[0]
	var fresh := Historic.record(_row, _side, b.result)
	_result = {"res": b.result, "fresh": fresh, "side": _side, "w": w}
	Sfx.play("title" if fresh & 8 else ("sign" if fresh > 0 else "tab"), -4.0)


func refresh() -> void:
	var c := reset()
	_buttons = {}
	_detail = null
	_list = null
	if not _loaded:
		return
	_rows = Historic.list(-1 if _era == TOP else int(_era), _div)
	if _wide():
		if _row.is_empty():
			_row = Historic.find(_last) if _last != "" else {}
		if _row.is_empty() and not _rows.is_empty():
			_row = _rows[0]
		_build_wide(c)
	elif params.has("key") and not _row.is_empty():
		_detail = c
		_build_detail()
	else:
		_filters(c)
		_fill(c)


# --- Lista ---------------------------------------------------------------------------------------

func _build_wide(c: VBoxContainer) -> void:
	var cols := _columns(c, 0.44)
	_filters(cols[0])
	_list = ScrollContainer.new()
	_list.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var inner := UIKit.vbox(4)
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_child(inner)
	cols[0].add_child(_list)
	_fill(inner)
	_detail = cols[1]
	_build_detail()
	_fit_list.call_deferred()
	_show_row.call_deferred()
	if not scroll().resized.is_connected(_fit_list):
		scroll().resized.connect(_fit_list)


## A lista ocupa o que sobra de altura, e só ela rola.
func _fit_list() -> void:
	if not is_instance_valid(_list):
		return
	var top := _list.global_position.y - content().global_position.y
	_list.custom_minimum_size.y = maxf(260.0, scroll().size.y - top - UITokens.S3 - UITokens.S6)


## A linha escolhida aparece mesmo quando está no fim da lista, que ainda chega aos poucos.
func _show_row() -> void:
	for guard in 30:
		await get_tree().process_frame
		if not is_instance_valid(_list):
			return
		var b: Variant = _buttons.get(_row.get("key", ""))
		if is_instance_valid(b) and guard > 2:
			var step: float = b.size.y + 4.0
			_list.scroll_vertical = roundi(maxf(0.0, b.position.y - _list.size.y * 0.35) / step) * int(step)
			return


func _filters(parent: VBoxContainer) -> void:
	var line := UIKit.hbox(UITokens.S1)
	var world := Roster.world()
	var periods := History.eras(world)
	var name := I18n.t("As maiores") if _era == TOP else _years(periods[int(_era)])
	line.add_child(PickSheet.button(name, func():
		var items := [[TOP, "As maiores"]]
		for n in periods.size():
			items.append([str(n), _years(periods[n])])
		PickSheet.open("Época", items, _era, func(key: String):
			_era = key
			_reload()), _era != TOP, "Época"))
	line.add_child(PickSheet.button(Matchmaker.division_short(_div) if _div != "" else "Todos os pesos", func():
		PickSheet.divisions("Todos os pesos", _div, func(key: String):
			_div = key
			_reload()), _div != "", "Categoria"))
	parent.add_child(line)
	var got := Historic.tally(_rows)
	var head := UIKit.hbox(UITokens.S2)
	var title := Kit.fitted((I18n.t("As maiores noites") if _era == TOP else String(periods[int(_era)].nome)).to_upper(), 32)
	title.add_theme_font_override(&"font", Fonts.display())
	head.add_child(title)
	# O número conta objetivos, não lutas. A marca é a mesma da lista e da página da luta.
	var aims := UIKit.hbox(UITokens.S1)
	aims.add_child(Art.mark(got.x > 0, 20.0))
	aims.add_child(Kit.line("%d/%d" % [got.x, got.y], 26, GOLD if got.x > 0 else UIColors.D_DIM))
	head.add_child(aims)
	parent.add_child(head)


func _years(period: Dictionary) -> String:
	return I18n.t("%d a %d") % [int(period.de), int(period.ate)]


func _reload() -> void:
	if _wide():
		_row = {}
		_last = ""
	_result = {}
	refresh()
	scroll().scroll_vertical = 0


func _fill(parent: VBoxContainer) -> void:
	if _rows.is_empty():
		parent.add_child(UIKit.label(I18n.t("Nenhuma luta deste peso nessa época."), "Body", true))
		return
	parent.add_theme_constant_override(&"separation", 4 if _wide() else UITokens.S1)
	var height := 76.0 if _wide() else 86.0
	# A lista chega aos poucos: trocar o filtro no meio não pode misturar as duas.
	var rows := _rows
	var buttons := _buttons
	UIKit.fill_rows(parent, rows.size(), func(i: int) -> Control:
		var row: Dictionary = rows[i]
		var title := "%s × %s" % [Historic.short_name(row.a), Historic.short_name(row.b)]
		var b := Art.row(str(int(row.year)), title, _caption(row), [Historic.marks(row, 0), Historic.marks(row, 1)], _wide() and row.key == _row.get("key", ""), height)
		b.pressed.connect(_choose.bind(row))
		if _wide():
			b.focus_entered.connect(_preview.bind(row))
		buttons[row.key] = b
		return b)


func _caption(row: Dictionary) -> String:
	return "%s   ·   %s" % [row.event, I18n.t("Sem limite de peso") if row.open else Matchmaker.division_short(row.div)]


func _choose(row: Dictionary) -> void:
	Sfx.click()
	_last = row.key
	if not _wide():
		UIManager.push("historic", {"key": row.key})
		return
	_preview(row)


## Na tela larga a página acompanha a linha escolhida, sem remontar a lista.
func _preview(row: Dictionary) -> void:
	if row.key == _row.get("key", "") or not is_instance_valid(_detail):
		return
	for key: String in [_row.get("key", ""), row.key]:
		if _buttons.has(key) and is_instance_valid(_buttons[key]):
			_buttons[key].set_meta(&"chosen", key == row.key)
			_buttons[key].queue_redraw()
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
	UIKit.clear(_footer_box)
	_build_detail()


# --- A luta --------------------------------------------------------------------------------------

func _build_detail() -> void:
	if _row.is_empty():
		return
	var c := _detail
	c.add_theme_constant_override(&"separation", UITokens.S2 if _wide() else UITokens.S3)
	var world := Historic.night(_row, _side)
	var b: Bout = world.bouts.values()[0]
	var pair := [world.fighter(b.a), world.fighter(b.b)]
	var head := Page.heading(_row.event, I18n.t("Comparar"), func():
		preload("res://scripts/ui/components/athlete_compare.gd").open(pair))
	c.add_child(head)
	var where := _plain(Fmt.date_long(int(_row.day), int(_row.month), int(_row.year)) + "   ·   " + (_row.venue + ", " if _row.venue != "" else "") + _row.city, "Meta", not _wide())
	if _wide():
		# Com a tela deitada a data cabe na linha do título.
		where.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		where.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		where.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		for n in head.get_children():
			if n is Label:
				n.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
				n.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		head.add_child(where)
		head.move_child(where, head.get_child_count() - 2)
	else:
		c.add_child(where)
	# Na tela larga o resultado inteiro cabe sem rolar: os rostos cedem altura, e no celular deitado
	# dão lugar à comparação, que já traz os nomes.
	var short_result := _wide() and not _result.is_empty()
	if not (short_result and UILayout.viewport.y <= 640.0):
		c.add_child(FightKit.faceoff(world, pair[0], pair[1], roundi(_face_px() * (0.74 if short_result else 1.0)), true, false, _row.belt, true))
	if not _result.is_empty():
		_outcome(c)
		return
	if _row.story != "":
		c.add_child(_plain(_row.story, "Body"))
	var who := UIKit.segment([["0", Historic.short_name(_row.a)], ["1", Historic.short_name(_row.b)]], str(_side), func(key: String):
		_side = int(key)
		_again())
	var plan := UIKit.vbox(UITokens.S2)
	var rules := UIKit.vbox(UITokens.S2)
	if _wide():
		var row := UIKit.hbox(UITokens.S4)
		for half: VBoxContainer in [plan, rules]:
			half.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(half)
		c.add_child(row)
		rules.size_flags_stretch_ratio = 1.6
		rules.add_child(UIKit.setting(I18n.t("Lutador"), who))
	else:
		c.add_child(who)
		c.add_child(plan)
		c.add_child(rules)
	var twist: bool = _side == 1 or _row.kind == "e"
	plan.add_child(UIKit.colored(I18n.t("Mude a história") if twist else I18n.t("Repita a história"), GOLD, "Section"))
	_goal_rows(plan, Historic.marks(_row, _side), 0)
	var start := Historic.late_round(_row)
	if start > 0:
		rules.add_child(UIKit.setting(I18n.t("Começa"), UIKit.segment([["0", "Do início"], ["1", I18n.t("No %dº round") % start]], "1" if _late else "0", func(key: String): _late = key == "1")))
	rules.add_child(UIKit.setting(I18n.t("Câmera"), ViewChoice.segment(_view, func(key: String): _view = key)))
	_main_button(I18n.t("Lutar com %s") % Historic.short_name(_row.a if _side == 0 else _row.b), _enter)


func _goal_rows(c: VBoxContainer, done: int, fresh: int) -> void:
	var list := Historic.goals(_row, _side)
	var box := UIKit.vbox(UITokens.S1)
	for n in list.size():
		var line := UIKit.hbox(UITokens.S2)
		var on := (done >> n) & 1 == 1
		var cut := Art.mark(on, 24.0)
		line.add_child(cut)
		line.add_child(UIKit.label(list[n].text, "H3", true) if not on else UIKit.colored(list[n].text, GOLD, "H3", true))
		line.get_child(1).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_child(line)
		if (fresh >> n) & 1:
			Anim.pulse(cut, 1.5, 0.5)
	c.add_child(box)


func _enter() -> void:
	_result = {}
	var late := _late and Historic.late_round(_row) > 0
	_fight(Historic.night(_row, _side, late, randi() % 100000), Historic.goals(_row, _side), late)


# --- Depois da luta ------------------------------------------------------------------------------

func _outcome(c: VBoxContainer) -> void:
	var res: Dictionary = _result.res
	var stamp: Label = null
	if int(_result.fresh) & 8 or Historic.exact(_row, _side, res):
		stamp = Kit.fitted(I18n.t("Igual à história").to_upper(), 34 if _wide() else 52, GOLD)
		stamp.add_theme_font_override(&"font", Fonts.display())
		if not _wide():
			stamp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			c.add_child(stamp)
	var two := UIKit.hbox(UITokens.S3)
	var winner := int(res.get("winner", -1))
	var refs := [_row.a, _row.b] if _side == 0 else [_row.b, _row.a]
	var now_time: String = I18n.t("Luta inteira") if Bout.full_time(res) else Historic.clock_text((int(res.round) - 1) * 300.0 + float(res.time))
	var then_time: String = I18n.t("Luta inteira") if _row.kind in ["dec", "e"] else Historic.clock_text(_row.end)
	var cards := [[I18n.t("Em %d") % int(_row.year), "" if _row.kind == "e" else Historic.short_name(_row.a), Historic.method_name(_row), then_time, UIColors.D_MUTED],
		[I18n.t("Com você"), "" if winner < 0 else Historic.short_name(refs[winner]), _how(res), now_time, GOLD]]
	for card: Array in cards:
		var v := UIKit.vbox(0)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(UIKit.colored(card[0], card[4], "Meta"))
		var who := Kit.fitted((card[1] if card[1] != "" else I18n.t("Empate")).to_upper(), 38)
		who.add_theme_font_override(&"font", Fonts.display())
		v.add_child(who)
		v.add_child(UIKit.label(card[2], "Small", true))
		v.add_child(UIKit.label(card[3], "Meta"))
		two.add_child(v)
	var card_of := UIKit.card_panel(_boxed(two))
	if _wide():
		var row := UIKit.hbox(UITokens.S4)
		var aims := UIKit.vbox(0)
		aims.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		aims.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		aims.size_flags_stretch_ratio = 0.72
		card_of.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(card_of)
		row.add_child(aims)
		c.add_child(row)
		if stamp != null:
			aims.add_child(stamp)
		_goal_rows(aims, Historic.marks(_row, _side), int(_result.fresh))
	else:
		c.add_child(card_of)
		_goal_rows(c, Historic.marks(_row, _side), int(_result.fresh))
	var echo := Historic.consequence(_row, _side, res)
	if echo != "":
		c.add_child(_plain(echo, "Body"))
	var pair := UIKit.hbox(UITokens.S2)
	if _row.belt and not _row.open and winner == 0 and _result.has("w"):
		(pair if _wide() else c).add_child(UIKit.button(I18n.t("Defender este cinturão"), "GhostButton", _keep_going))
	pair.add_child(UIKit.button(I18n.t("Lutar de novo"), "GhostButton", _enter))
	pair.add_child(UIKit.button(I18n.t("Trocar de lado"), "GhostButton", func():
		_side = 1 - _side
		_result = {}
		_again()))
	for b: Button in pair.get_children():
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UIKit.shrink_button(b)
	c.add_child(pair)
	_main_button(I18n.t("Próxima luta"), _next)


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


func _boxed(inner: Control) -> VBoxContainer:
	var card := UIKit.card("Card", 4)
	card.add_child(inner)
	return card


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
