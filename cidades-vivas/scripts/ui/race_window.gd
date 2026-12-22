extends CanvasLayer
## Mesa do autódromo: inscrição (treino ou prova, voltas, nível e equipe) e o quadro de resultado.

const UI := preload("res://scripts/ui/aurora.gd")
const LEVELS := [["facil", "Estreante"], ["normal", "Regular"], ["dificil", "Profissional"]]

var game: Node
var day: RaceDay
var n_laps := 3
var level := "normal"
var team := 0
var _screen: Control
var _feedback: Label
var _was_paused := false
var _final := false


func setup(g: Node, d: RaceDay) -> void:
	game = g
	day = d
	layer = 31
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()
	set_process_input(false)


func _frame(title: String, note: String) -> VBoxContainer:
	if visible:
		_drop()
	_was_paused = get_tree().paused
	get_tree().paused = true
	_screen = Control.new()
	_screen.theme = UI.theme()
	_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_screen)
	var dim := ColorRect.new()
	dim.color = Color(UI.INK, 0.66)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_screen.add_child(dim)
	var mid := CenterContainer.new()
	mid.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_screen.add_child(mid)
	var card := PanelContainer.new()
	card.name = "Quadro"
	card.custom_minimum_size = Vector2(1060, 0)
	card.add_theme_stylebox_override("panel", UI.panel(20, UI.INK, UI.EDGE, 32, 26))
	mid.add_child(card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	card.add_child(col)
	var row := HBoxContainer.new()
	col.add_child(row)
	var head := UI.label(title, UI.HEAD, 46)
	head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(head)
	row.add_child(UI.label(note, UI.MED, 24, UI.TEAL))
	col.add_child(UI.rule())
	show()
	set_process_input(true)
	return col


func _drop() -> void:
	hide()
	set_process_input(false)
	if _screen:
		_screen.queue_free()
		_screen = null
	get_tree().paused = _was_paused


func close() -> void:
	if not visible:
		return
	_drop()
	if _final:
		_final = false
		day.leave()


func _input(ev: InputEvent) -> void:
	if ev.is_action_pressed("ui_cancel") or (InputMap.has_action("pausar") and ev.is_action_pressed("pausar")):
		close()
		get_viewport().set_input_as_handled()


# ------------------------------------------------------------------ inscrição

func enroll() -> void:
	_final = false
	var rec: Dictionary = day.record
	var note := "Pista de %.1f km" % (day.track.total / 1000.0)
	if float(rec["volta"]) > 0.0:
		note += ". Recorde: %s, de %s" % [RaceDay.stamp(float(rec["volta"])), rec["piloto"]]
	var col := _frame("Autódromo de Porto Aurora", note)
	_choice(col, "Prova", [[0, "Treino livre"]] + (day.conf["prova"]["voltas"] as Array).map(func(v: Variant) -> Array: return [int(v), "%d voltas" % int(v)]), n_laps, func(v: Variant) -> void: n_laps = v)
	_choice(col, "Adversários", LEVELS, level, func(v: Variant) -> void: level = v)
	var teams: Array = day.conf["equipes"]
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	col.add_child(UI.label("Equipe", UI.MED, 22, UI.DIM))
	col.add_child(grid)
	for i in teams.size():
		var b := UI.button(String(teams[i]["nome"]), func() -> void:
			team = i
			enroll(), i == team)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(238, 52)
		b.add_theme_font_size_override("font_size", 21)
		var dot := ColorRect.new()
		dot.color = Color(String(teams[i]["cor"]))
		dot.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
		dot.offset_right = 8
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(dot)
		grid.add_child(b)
	var table: Array = day.conf["prova"]["premios"]
	var info := "Sozinho na pista, com cronômetro, pelo tempo que quiser." if n_laps == 0 else "Doze carros. Prêmio de R$ %s para quem vencer e R$ %s pela volta mais rápida." % [UI.amount(int(table[0])), UI.amount(int(day.conf["prova"]["volta_rapida"]))]
	col.add_child(UI.label(info, UI.BODY, 22, UI.DIM))
	col.add_child(UI.label("Provas: %d   Vitórias: %d   Pódios: %d   Sua melhor volta: %s" % [rec["corridas"], rec["vitorias"], rec["podios"], RaceDay.stamp(float(rec["minha"])) if float(rec["minha"]) > 0.0 else "sem tempo"], UI.MED, 22))
	_feedback = UI.label("", UI.BODY, 21, UI.ACCENT)
	col.add_child(_feedback)
	var go := UI.button("Entrar no carro. Inscrição: R$ %s" % UI.amount(day.price(n_laps == 0)), _start, true)
	col.add_child(go)
	col.add_child(UI.button("Voltar", close))
	go.grab_focus()


func _choice(col: VBoxContainer, title: String, options: Array, now: Variant, pick: Callable) -> void:
	col.add_child(UI.label(title, UI.MED, 22, UI.DIM))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	col.add_child(row)
	for o: Array in options:
		var b := UI.button(String(o[1]), func() -> void:
			pick.call(o[0])
			enroll(), o[0] == now)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)


func _start() -> void:
	var no := day.refusal(n_laps == 0)
	if no != "":
		_feedback.text = no
		return
	_drop()
	day.enter(n_laps, level, team)


# ------------------------------------------------------------------ resultado

func results(rank: Array[RaceDay.Racer], won: int) -> void:
	_final = true
	var pos := rank.find(day.mine) + 1
	var title := "Fim do treino"
	if day.laps > 0:
		title = "Você abandonou a prova" if day.mine.out else "Você terminou em %dº" % pos
	var col := _frame(title, "%d voltas" % day.laps if day.laps > 0 else "Treino livre")
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 34)
	grid.add_theme_constant_override("v_separation", 3)
	for t: String in ["", "Piloto", "Equipe", "Tempo", "Melhor volta"]:
		grid.add_child(UI.label(t, UI.MED, 20, UI.DIM))
	for i in rank.size():
		var r := rank[i]
		var tint := UI.ACCENT if r.me else UI.TXT
		var total := "abandonou" if r.out else ("na pista" if r.finish == 0.0 else (RaceDay.stamp(r.finish) if i == 0 else "+%.3f" % (r.finish - rank[0].finish)))
		if r.finish > 0.0 and r.laps < rank[0].laps:
			total = "%d volta%s atrás" % [rank[0].laps - r.laps, "s" if rank[0].laps - r.laps > 1 else ""]
		for cell: Array in [["%dº" % (i + 1), 0], [r.name, 300], [String(day.conf["equipes"][r.team]["nome"]), 270], [total, 170], [RaceDay.stamp(r.best) if r.best > 0.0 else "sem tempo", 130]]:
			var l := UI.label(cell[0], UI.MED, 23, tint)
			l.custom_minimum_size.x = cell[1]
			grid.add_child(l)
	col.add_child(grid)
	if won > 0:
		col.add_child(UI.label("Prêmio: R$ %s" % UI.amount(won), UI.HEAD, 30, UI.GOLD))
	var b := UI.button("Voltar ao paddock", close, true)
	col.add_child(b)
	b.grab_focus()
