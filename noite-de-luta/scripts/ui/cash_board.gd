extends VBoxContainer
## A mesma curva de caixa nos dois papéis. Uma data escolhe o extrato
## previsto da semana e a faixa de mercado recalcula os oito pontos.
const Plan := preload("res://scripts/systems/cash_plan.gd")

var _world: GameWorld
var _plan: Dictionary
var _mode := 0
var _selected := 0
var _open := false
var _chart: FlowChart
var _outlook: VBoxContainer
var _detail: VBoxContainer


class FlowChart extends Control:
	signal picked(index: int)
	var rows: Array
	var current := 0
	var _start := Vector2.INF

	func _init() -> void:
		custom_minimum_size.y = 111
		mouse_default_cursor_shape = CURSOR_POINTING_HAND
		mouse_filter = MOUSE_FILTER_PASS
		focus_mode = FOCUS_ALL

	func _gui_input(event: InputEvent) -> void:
		if (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT) or event is InputEventScreenTouch:
			if event.pressed:
				_start = event.position
			elif _start.distance_to(event.position) < 14.0:
				var index := floori(event.position.x * rows.size() / maxf(1.0, size.x))
				picked.emit(clampi(index, 0, rows.size() - 1))
		elif event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right"):
			picked.emit(clampi(current + (-1 if event.is_action_pressed("ui_left") else 1), 0, rows.size() - 1))
			accept_event()

	func _draw() -> void:
		if rows.is_empty() or size.x <= 0.0:
			return
		var step := size.x / rows.size()
		var high := -INF
		var low := INF
		for r: Dictionary in rows:
			high = maxf(high, float(r.cash))
			low = minf(low, float(r.cash))
		var h := size.y - 34.0
		var font := BrandLogo.font(680, 72)
		var span := maxf(high - low, 1.0)
		var points := PackedVector2Array()
		for i in 3:
			var y := 5.0 + h * 0.5 * i
			draw_line(Vector2(0, y), Vector2(size.x, y), UIColors.INK_LINE, 1.0)
		if low < 0.0 and high > 0.0:
			var zero := 5.0 + h * high / span
			draw_dashed_line(Vector2(0, zero), Vector2(size.x, zero), UIColors.INK_LOSS, 1.1, 3.0)
		for i in rows.size():
			var row: Dictionary = rows[i]
			var x := (i + 0.5) * step
			var y := 5.0 + (h * 0.5 if high == low else h * (high - float(row.cash)) / span)
			var pos := Vector2(x, y)
			if not points.is_empty():
				var prev := points[-1]
				var color := UIColors.INK_GAIN if pos.y <= prev.y else UIColors.INK_LOSS
				draw_colored_polygon(PackedVector2Array([prev, pos, Vector2(x, h + 9), Vector2(prev.x, h + 9)]), Color(color, 0.085))
				draw_line(prev, pos, color, 2.5, true)
			points.append(pos)
			var d := GameWorld.date_of(int(row.week))
			var label := "%02d/%02d" % [d.day, d.month]
			var ink := Color.WHITE if current == i else UIColors.ON_INK_MUTED
			draw_string(font, Vector2(step * i, size.y - 2), label, HORIZONTAL_ALIGNMENT_CENTER, step, 15 if step >= 33.0 else 12, ink)
		draw_rect(Rect2(current * step, 0, step, h + 10.0), Color(1.0, 1.0, 1.0, 0.09))
		for i in rows.size():
			var lit := current == i
			draw_circle(points[i], 6.0 if lit else 3.8, UIColors.INK, true, -1, true)
			draw_circle(points[i], 4.4 if lit else 2.5, Color.WHITE if lit else UIColors.ON_INK_MUTED, true, -1, true)


func setup(w: GameWorld) -> void:
	name = "CashBoard"
	_world = w
	add_theme_constant_override(&"separation", UITokens.S2)
	var header := UIKit.hbox(8)
	var label := UIKit.label("Fluxo de caixa", "Section")
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(label)
	header.add_child(UIKit.pill("8 SEMANAS", UIColors.BLUE))
	add_child(header)
	add_child(UIKit.segment([["-1", "Baixa"], ["0", "Base"], ["1", "Alta"]], "0", _choose))
	_outlook = UIKit.vbox(UITokens.S2)
	add_child(_outlook)
	_detail = UIKit.vbox(UITokens.S2)
	add_child(_detail)
	_choose("0")


func _choose(key: String) -> void:
	_mode = int(key)
	_plan = Plan.forecast(_world, _mode)
	UIKit.clear(_outlook)
	# Abre na primeira semana com luta ou evento, se houver.
	_selected = 0
	for i in Plan.WEEKS:
		if not String(_plan.rows[i].note).is_empty():
			_selected = i
			break
	_outlook.add_child(UIKit.ink_card(_hero, 6))
	_pick(_selected)


func _hero(v: VBoxContainer) -> void:
	var cap := UIKit.hbox(8)
	var title := UIKit.colored("Saldo ao fim de 8 semanas", UIColors.ON_INK_MUTED, "Caps")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cap.add_child(title)
	v.add_child(cap)
	var total := UIKit.hbox(6)
	var big := UIKit.fit_font(UIKit.label(Fmt.money(_plan.closing), "H2"), 19)
	big.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	total.add_child(big)
	var net := float(_plan.closing) - float(_plan.opening)
	total.add_child(UIKit.colored(("+" if net > 0 else "") + Fmt.money(net), UIColors.INK_GAIN if net >= 0 else UIColors.INK_LOSS, "H3"))
	v.add_child(total)
	_chart = FlowChart.new()
	_chart.rows = _plan.rows
	_chart.picked.connect(_pick)
	v.add_child(_chart)
	var start := _plan.rows[int(_plan.trough)] as Dictionary
	var date := GameWorld.date_of(int(start.week))
	v.add_child(UIKit.colored("Menor saldo em %02d/%02d   ·   %s" % [date.day, date.month, Fmt.money(_plan.low)], UIColors.INK_LOSS if _plan.low < 0 else UIColors.ON_INK_MUTED, "Small", true))


func _pick(index: int) -> void:
	_selected = index
	_chart.current = index
	_chart.queue_redraw()
	UIKit.clear(_detail)
	var r: Dictionary = _plan.rows[index]
	var card := UIKit.card("Card", 6)
	var head := UIKit.hbox(6)
	var date := UIKit.label("Semana de " + GameWorld.week_short(r.week), "H3", true)
	head.add_child(date)
	head.add_child(UIKit.colored(Fmt.money(r.cash), UIColors.GREEN if r.cash >= 0.0 else UIColors.RED, "H3"))
	card.add_child(head)
	if not String(r.note).is_empty():
		card.add_child(UIKit.label(String(r.note), "Small", true))
	if int(r.get("vacancies", 0)) > 0:
		card.add_child(UIKit.colored("Inclui estimativas para %s." % Fmt.plural(r.vacancies, "vaga", "vagas"), UIColors.ORANGE, "Small", true))
	if not String(r.warning).is_empty():
		card.add_child(UIKit.colored(r.warning, UIColors.ORANGE, "Small", true))
	var numbers := UIKit.hbox(8)
	for item: Array in [["Entradas", r.income, UIColors.GREEN], ["Saídas", -float(r.cost), UIColors.RED], ["Variação", r.net, UIColors.TEXT]]:
		var cell := UIKit.vbox(1)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.add_child(UIKit.label(item[0], "Caps"))
		cell.add_child(UIKit.fit_font(UIKit.colored(Fmt.money(item[1]), item[2], "H3"), 13))
		numbers.add_child(cell)
	card.add_child(numbers)
	card.add_child(UIKit.button("Recolher lançamentos" if _open else "Detalhar a semana", "GhostButton", func():
		_open = not _open
		_pick(_selected)))
	if _open:
		var before := float(r.cash) - float(r.net)
		card.add_child(UIKit.kv("Saldo inicial", Fmt.money(before)))
		for key: String in r.lines:
			var val := float(r.lines[key])
			card.add_child(UIKit.kv(key, Fmt.money(val), UIColors.GREEN if val > 0 else UIColors.RED))
		card.add_child(UIKit.separator())
		card.add_child(UIKit.kv("Saldo final", Fmt.money(r.cash)))
	_detail.add_child(UIKit.card_panel(card))
	var hint := ""
	if _world.is_president():
		hint = ["Interesse 10 pontos abaixo do previsto.", "Interesse atual e média das últimas noites para preencher vagas.", "Interesse 10 pontos acima do previsto."][_mode + 1]
		hint += " As vendas já fechadas permanecem iguais. A folha acompanha o caixa."
		if _plan.low < _plan.reserve:
			_detail.add_child(UIKit.colored("Abaixo da reserva de %s, a liga reduz o orçamento variável." % Fmt.money(_plan.reserve), UIColors.ORANGE, "Small", true))
	else:
		hint = ["Procura 10% menor e derrotas nos compromissos externos.", "Procura atual e bônus ponderados pela chance de vitória.", "Procura 10% maior, até a lotação, e vitórias nos compromissos externos."][_mode + 1]
		hint += " Considera lutas marcadas e juros sobre o saldo negativo."
		if _plan.low < -Career.debt_limit(_world):
			_detail.add_child(UIKit.colored("A dívida prevista ultrapassa o limite do banco. A comissão pode perder profissionais.", UIColors.RED, "Small", true))
	_detail.add_child(UIKit.label("Toque em uma data para conferir a semana. " + hint + " O cenário não altera a carreira.", "Muted", true))


## Lançamentos reais. O extrato é limitado pelo histórico da equipe,
## portanto o corte não transforma uma semana parcial em semana completa.
static func ledger(team: Team) -> Control:
	var v := UIKit.vbox(UITokens.S2)
	if team.ledger.is_empty():
		v.add_child(UIKit.state_block("empty", "Nenhum lançamento", "O extrato aparece quando houver movimentação."))
		return v
	var current := -1
	var card: VBoxContainer
	for i in range(team.ledger.size() - 1, -1, -1):
		var entry: Dictionary = team.ledger[i]
		if int(entry.week) != current:
			current = int(entry.week)
			card = UIKit.card("Card", 3)
			card.add_child(UIKit.eyebrow("Semana de " + GameWorld.week_short(current)))
			v.add_child(UIKit.card_panel(card))
		var line := UIKit.hbox(8)
		line.custom_minimum_size.y = 34
		line.add_child(UIKit.label(String(entry.label), "Small", true))
		var amount := float(entry.value)
		line.add_child(UIKit.colored(("+" if amount > 0 else "") + Fmt.money(amount), UIColors.GREEN if amount > 0 else UIColors.RED, "Small"))
		card.add_child(line)
	return v
