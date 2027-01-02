extends VBoxContainer
## O caixa das próximas oito semanas, nos dois papéis: a curva, a semana escolhida nela e as contas dessa semana.
const Plan := preload("res://scripts/systems/cash_plan.gd")

var _world: GameWorld
var _plan: Dictionary
var _mode := 0
var _selected := 0
var _chart: FlowChart
var _outlook: VBoxContainer
var _detail: VBoxContainer


class FlowChart extends Control:
	signal picked(index: int)
	var rows: Array
	var current := 0
	var _start := Vector2.INF

	func _init() -> void:
		custom_minimum_size.y = 190
		mouse_default_cursor_shape = CURSOR_POINTING_HAND
		mouse_filter = MOUSE_FILTER_PASS
		focus_mode = FOCUS_ALL
		for s: Signal in [focus_entered, focus_exited, resized]:
			s.connect(queue_redraw)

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
		var top := 34.0
		var h := size.y - top - 36.0
		var span_ := maxf(high - low, 1.0)
		var points := PackedVector2Array()
		var base := top + h
		if low < 0.0 and high > 0.0:
			base = top + h * high / span_
		draw_rect(Rect2(0, base, size.x, 2.0), UIColors.LINE)
		for i in rows.size():
			var cash := float(rows[i].cash)
			points.append(Vector2((i + 0.5) * step, top + (h * 0.5 if high == low else h * (high - cash) / span_)))
		# A semana escolhida leva a fita, como tudo que marca onde se está.
		var day := Rect2(current * step + 2.0, size.y - 30.0, step - 4.0, 28.0)
		TapeBox.paint(get_canvas_item(), day, UIColors.L_RED if has_focus(true) else UIColors.TEXT, 4.0, 0.0, 0.0, true)
		var at := points[current]
		draw_dashed_line(Vector2(at.x, at.y + 8.0), Vector2(at.x, size.y - 32.0), UIColors.DIM, 1.5, 5.0)
		if points.size() > 1:
			draw_polyline(points, UIColors.TEXT, 3.0, true)
		var font := Fonts.cut(680, 78)
		for i in rows.size():
			var d := GameWorld.date_of(int(rows[i].week))
			var lit := current == i
			var ink := (Color.WHITE if has_focus(true) else UIColors.BG) if lit else UIColors.MUTED
			draw_string(font, Vector2(step * i, size.y - 9.0), "%02d/%02d" % [d.day, d.month], HORIZONTAL_ALIGNMENT_CENTER, step, 17 if step >= 54.0 else 14, ink)
			var p := points[i]
			var px := 12.0 if lit else 7.0
			draw_rect(Rect2(p - Vector2(px, px) * 0.5, Vector2(px, px)), UIColors.RED if float(rows[i].cash) < 0.0 else UIColors.TEXT)
		var words := Fmt.money(float(rows[current].cash))
		var bold := Fonts.cut(820, 84)
		var wide := bold.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
		var x := clampf(at.x - wide * 0.5, 0.0, size.x - wide)
		draw_string(bold, Vector2(x, maxf(22.0, at.y - 14.0)), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, UIColors.ink(UIColors.RED) if float(rows[current].cash) < 0.0 else UIColors.TEXT)


func setup(w: GameWorld) -> void:
	name = "CashBoard"
	_world = w
	add_theme_constant_override(&"separation", UITokens.S3)
	_outlook = UIKit.vbox(UITokens.S3)
	add_child(_outlook)
	add_child(UIKit.segment([["-1", "Baixa"], ["0", "Base"], ["1", "Alta"]], "0", _choose))
	_detail = UIKit.vbox(0)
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
	var net := float(_plan.closing) - float(_plan.opening)
	var start := _plan.rows[int(_plan.trough)] as Dictionary
	var date := GameWorld.date_of(int(start.week))
	_outlook.add_child(PaperStrip.make(Fmt.money(_plan.closing), [I18n.t("Caixa em 8 semanas"), ("+" if net > 0.0 else "") + Fmt.money(net)],
		[I18n.t("Hoje %s") % Fmt.money(_plan.opening), "", I18n.t("Menor em %02d/%02d: %s") % [int(date.day), int(date.month), Fmt.money(_plan.low)]]))
	_chart = FlowChart.new()
	_chart.rows = _plan.rows
	_chart.picked.connect(_pick)
	_outlook.add_child(_chart)
	_pick(_selected)


func _pick(index: int) -> void:
	_selected = index
	_chart.current = index
	_chart.queue_redraw()
	UIKit.clear(_detail)
	var r: Dictionary = _plan.rows[index]
	_detail.add_child(UIKit.section_header(I18n.t("Semana de %s") % GameWorld.week_short(r.week), I18n.t("Detalhes"), _details.bind(r)))
	_detail.add_child(DuelSheet.facts([
		[String(r.note) if not String(r.note).is_empty() else I18n.t("Entradas"), "+" + Fmt.money(r.income), UIColors.GREEN],
		[I18n.t("Saídas"), Fmt.money(-float(r.cost)), UIColors.RED],
		[I18n.t("Na semana"), ("+" if float(r.net) > 0.0 else "") + Fmt.money(r.net)]]))
	if int(r.get("vacancies", 0)) > 0:
		_detail.add_child(UIKit.label(I18n.t("Inclui estimativas para %s.") % Fmt.plural(r.vacancies, "vaga", "vagas"), "Small", true))
	if not String(r.warning).is_empty():
		_detail.add_child(DuelSheet.warn(r.warning))
	if _world.is_president():
		if _plan.low < _plan.reserve:
			_detail.add_child(DuelSheet.warn(I18n.t("Abaixo da reserva de %s, a liga reduz o orçamento variável.") % Fmt.money(_plan.reserve)))
	elif _plan.low < -Career.debt_limit(_world):
		_detail.add_child(DuelSheet.warn(I18n.t("A dívida prevista passa do limite do banco. A comissão pode perder profissionais."), UIColors.RED))


## Lançamento por lançamento da semana, e o que cada cenário supõe.
func _details(r: Dictionary) -> void:
	UIManager.open_sheet(func() -> Control:
		var v := UIKit.vbox(UITokens.S2)
		v.add_child(UIKit.label(I18n.t("Semana de %s") % GameWorld.week_short(r.week), "Section"))
		var facts: Array = [[I18n.t("Saldo inicial"), Fmt.money(float(r.cash) - float(r.net))]]
		for key: String in r.lines:
			var val := float(r.lines[key])
			facts.append([key, ("+" if val > 0.0 else "") + Fmt.money(val), UIColors.GREEN if val > 0.0 else UIColors.RED])
		facts.append([I18n.t("Saldo final"), Fmt.money(r.cash)])
		v.add_child(DuelSheet.facts(facts))
		v.add_child(UIKit.label(_basis(), "Small", true))
		return v)


func _basis() -> String:
	if _world.is_president():
		return [I18n.t("Conta com interesse 10 pontos abaixo do previsto."), I18n.t("Conta com o interesse de hoje e a média das últimas noites para preencher vagas."), I18n.t("Conta com interesse 10 pontos acima do previsto.")][_mode + 1]
	return [I18n.t("Conta com procura 10% menor e derrotas nas lutas marcadas."), I18n.t("Conta com a procura de hoje e a chance de vitória de cada luta marcada."), I18n.t("Conta com procura 10% maior e vitórias nas lutas marcadas.")][_mode + 1]


## Lançamentos reais. O extrato é limitado pelo histórico da equipe,
## portanto o corte não transforma uma semana parcial em semana completa.
static func ledger(team: Team) -> Control:
	var v := UIKit.vbox(UITokens.S3)
	if team.ledger.is_empty():
		v.add_child(UIKit.label(I18n.t("Nenhum lançamento"), "H2"))
		return v
	var current := -1
	var box: VBoxContainer
	for i in range(team.ledger.size() - 1, -1, -1):
		var entry: Dictionary = team.ledger[i]
		if int(entry.week) != current:
			current = int(entry.week)
			box = UIKit.vbox(0)
			box.add_child(UIKit.section_header(GameWorld.week_short(current)))
			v.add_child(box)
		var amount := float(entry.value)
		box.add_child(UIKit.kv(String(entry.label), ("+" if amount > 0 else "") + Fmt.money(amount), UIColors.GREEN if amount > 0 else UIColors.RED))
	return v
