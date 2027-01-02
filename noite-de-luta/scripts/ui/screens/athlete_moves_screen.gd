extends BaseScreen
## Os golpes dele. De um lado o golpe escolhido, na jaula, com um colega da academia; do outro os seis lugares do
## arsenal, o que está em treino e quem pode ensinar o próximo. Golpe que fica pronto entra por aqui, sozinho na tela.
const Mode := preload("res://scripts/systems/athlete_career.gd")
const Arms := preload("res://scripts/systems/athlete_arsenal.gd")
const People := preload("res://scripts/systems/athlete_people.gd")
const Parts := preload("res://scripts/ui/career/move_parts.gd")
const Home := preload("res://scripts/ui/home/home_parts.gd")
const Go := preload("res://scripts/ui/create/sheet_parts.gd").Go
const Unit := preload("res://scripts/ui/create/sheet_size.gd")
const STAGE := "res://scripts/ui/career/move_stage.gd"

var _w: GameWorld
var _f: Fighter
## "golpes" mostra o arsenal; "aprender", quem ensina; "novo", o golpe que acabou de ficar pronto.
var _mode := "golpes"
var _slot := "mf"
var _deal := 0
var _new := ""
var _on_study := false
var _picked_at := 0
var _stage: Control
var _poster: Control
var _plate := Parts.Plate.new()
var _scroll := ScrollContainer.new()
var _list := VBoxContainer.new()
var _foot := VBoxContainer.new()
var _rows: Array = []
var _side := false


func setup(p: Dictionary) -> void:
	super.setup(p)
	intro_enabled = false
	show_nav = false
	fit_content = false
	(get_node("Body") as Control).visible = false
	_new = String(p.get("novo", ""))
	_mode = "novo" if _new != "" else ("aprender" if bool(p.get("aprender", false)) else "golpes")
	_slot = String(p.get("lugar", "mf"))
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	_list.size_flags_horizontal = SIZE_EXPAND_FILL
	_list.add_theme_constant_override(&"separation", 2)
	var gap := MarginContainer.new()
	gap.size_flags_horizontal = SIZE_EXPAND_FILL
	gap.add_theme_constant_override(&"margin_left", 14)
	gap.add_theme_constant_override(&"margin_right", 14)
	gap.add_child(_list)
	_scroll.add_child(gap)
	_foot.add_theme_constant_override(&"separation", 8)
	for n: Control in [_plate, _scroll, _foot]:
		add_child(n)
	resized.connect(_arrange)


func on_show() -> void:
	super.on_show()
	if _mode == "novo":
		AudioManager.play("achievement", -5.0)


func editor_back() -> bool:
	if _mode == "aprender" and not bool(params.get("aprender", false)):
		_mode = "golpes"
		refresh()
		return true
	return false


func refresh() -> void:
	_w = world()
	_f = Mode.selected(_w) if _w != null else null
	if _f == null or not Arms.on(_w, _f):
		return
	Arms.state(_w, _f)
	_side = UILayout.side_by_side()
	screen_title = {"golpes": "Golpes", "aprender": "Aprender um golpe", "novo": "Golpe novo"}[_mode]
	UIManager.refresh_chrome()
	_set_up_stage()
	_fill()
	_arrange()


func _set_up_stage() -> void:
	if _stage != null or _poster != null:
		return
	if AppSettings.no_rigs or DisplayServer.get_name() == "headless":
		_poster = AthletePoster.of_athlete(_w, _f)
		add_child(_poster)
		return
	_stage = (load(STAGE) as GDScript).new()
	_stage.cast(_w, _f)
	add_child(_stage)
	move_child(_stage, 1)


# --- O que aparece ------------------------------------------------------------------------------

func _fill() -> void:
	for box: VBoxContainer in [_list, _foot]:
		for c: Node in box.get_children():
			box.remove_child(c)
			c.queue_free()
	_rows = []
	_scroll.scroll_vertical = 0
	match _mode:
		"golpes":
			_fill_arsenal()
		"aprender":
			_fill_offers()
		"novo":
			_fill_new()


func _action(words: String, go: Callable, main := true) -> Control:
	if not main:
		return Parts.Quiet.make(words, go, 46 if _side else 52)
	Unit.k = 1.0
	var b: TapedButton = Go.new()
	b.set(&"words", words)
	b.custom_minimum_size.y = 58 if _side else 66
	b.accessibility_name = words
	b.pressed.connect(func() -> void:
		Sfx.click()
		go.call())
	return b


func _fill_arsenal() -> void:
	var high := clampi(roundi((size.y - 190.0) / 8.1), 56, 78) if _side else 62
	for slot: String in Arms.SLOTS:
		var k := Arms.equipped(_w, _f, slot)
		var x := Arms.edge(_w, _f, k) if k != "" else -1.0
		var row: TapedButton = Parts.Row.make(I18n.t(Arms.label(k, _f)) if k != "" else I18n.t("Nenhum"), I18n.t(String(Arms.PLACES[slot])), I18n.t(Arms.word(x, k)) if k != "" else "", x, k != "" and _f.sig == k, high)
		_follow(row, _pick_slot.bind(slot))
		row.pressed.connect(func() -> void:
			_pick_slot(slot)
			# O primeiro toque escolhe; o segundo abre o que mais ele sabe para este lugar.
			if Time.get_ticks_msec() - _picked_at > 350:
				_open_slot(slot))
		_list.add_child(row)
		_rows.append(row)
	_list.add_child(UIKit.gap(10 if _side else 8))
	var rule := ColorRect.new()
	rule.color = UIColors.LINE
	rule.custom_minimum_size.y = 3
	rule.mouse_filter = MOUSE_FILTER_IGNORE
	_list.add_child(rule)
	_list.add_child(UIKit.gap(6))
	var now := Arms.studying(_w, _f)
	if now.is_empty():
		_foot.add_child(_action(I18n.t("Aprender um golpe"), _learn))
	else:
		var s: TapedButton = Parts.Study.make(I18n.t(Arms.label(String(now.k), _f)), _with(now), Arms.where(String(now.k)), Arms.left_words(_f, now), float(now.x), clampi(high + 34, 96, 112))
		_follow(s, _pick_study)
		s.pressed.connect(_pick_study)
		_list.add_child(s)
		_rows.append(s)
		_foot.add_child(_action(I18n.t("Treinar agora"), _train))
		_foot.add_child(_action(I18n.t("Aprender outro"), _learn, false))
	_mark()
	_show_move()
	if AppSettings.only_3d():
		(_rows[Arms.SLOTS.find(_slot)] as Control).name = "PCDefault"


## A cena acompanha o foco e, com mouse, a linha debaixo dele.
func _follow(row: TapedButton, pick: Callable) -> void:
	row.focus_entered.connect(pick)
	if AppSettings.only_3d():
		row.mouse_entered.connect(pick)


## Com quem ele está aprendendo.
func _with(row: Dictionary) -> String:
	match String(row.r):
		"video":
			return Arms.teacher(row)
		"derrota", "tecnico":
			var p := People.one(_w, "tecnico")
			return People.first(p) if not p.is_empty() else String(row.n)
	return String(row.n)


func _fill_offers() -> void:
	var rows := Arms.offers(_w, _f)
	_deal = clampi(_deal, 0, maxi(0, rows.size() - 1))
	for i in rows.size():
		var o: Dictionary = rows[i]
		var k := String(o.k)
		var shut := String(o.get("shut", ""))
		var who := Arms.teacher(o)
		if String(o.r) == "colega":
			who = I18n.t("%s, da academia") % String(o.n)
		elif String(o.r) in ["tecnico", "derrota"]:
			who = I18n.t("%s, seu técnico") % _with(o)
		var n := Arms.weeks_left(_f, k, float((Arms.state(_w, _f).half as Dictionary).get(k, 0.0)), Arms._teacher_k(_w, _f, String(o.r)))
		var row: TapedButton = Parts.Offer.make(I18n.t(Arms.label(k, _f)), I18n.t("%s. Com %s") % [I18n.t(String(Arms.PLACES[Arms.slot_of(k)])), who] if String(o.r) != "video" else "%s. %s" % [I18n.t(String(Arms.PLACES[Arms.slot_of(k)])), who],
			I18n.t("Fechado") if shut != "" else Fmt.plural(n, "semana", "semanas"), shut != "", 74)
		_follow(row, _pick_offer.bind(i))
		row.pressed.connect(_pick_offer.bind(i))
		_list.add_child(row)
		_rows.append(row)
		if AppSettings.only_3d() and i == _deal:
			row.name = "PCDefault"
	_mark()
	_show_offer()


func _fill_new() -> void:
	var slot := Arms.slot_of(_new)
	var have := Arms.equipped(_w, _f, slot)
	Arms.fresh(_w, _f, true)
	var p := People.one(_w, "tecnico")
	if not p.is_empty():
		var list: Array = Arms.READY
		var say := Pedidos.gender(_f, I18n.t(String(list[absi(hash([_w.seed, _new])) % list.size()])))
		_say(People.first(p), Arms.put_name(say, _new, _f))
	if have != _new and have != "":
		_foot.add_child(_action(I18n.t("Levar para a luta"), func() -> void:
			Arms.equip(_w, _f, _new)
			_done_new(slot)))
		_foot.add_child(_action(I18n.t("Continuar com %s") % I18n.t(Arms.label(have, _f)), _done_new.bind(slot), false))
	else:
		_foot.add_child(_action(I18n.t("Ver meus golpes"), _done_new.bind(slot)))
	_slot = slot
	_show(_new, _story(_new))


func _done_new(slot: String) -> void:
	GameManager.rev += 1
	_slot = slot
	_mode = "golpes"
	_plate.tag = ""
	refresh()


## A frase de quem ensina, na tira preta com o nome na fita.
func _say(who: String, words: String) -> void:
	var s: Control = Home.Speech.of(who, words, 22 if _side else 23)
	s.set_meta(&"fala", true)
	_list.add_child(UIKit.gap(12))
	_list.add_child(s)


# --- Escolher -----------------------------------------------------------------------------------

func _pick_slot(slot: String) -> void:
	if _slot == slot and not _on_study:
		return
	_slot = slot
	_on_study = false
	_picked_at = Time.get_ticks_msec()
	_mark()
	_show_move()


func _pick_study() -> void:
	if _on_study:
		return
	_on_study = true
	_mark()
	_show_move()


func _pick_offer(i: int) -> void:
	if _deal == i:
		return
	_deal = i
	_mark()
	_show_offer()


func _mark() -> void:
	for i in _rows.size():
		var mine := false
		match _mode:
			"aprender":
				mine = i == _deal
			"golpes":
				mine = _on_study if i >= Arms.SLOTS.size() else not _on_study and i == Arms.SLOTS.find(_slot)
		(_rows[i] as TapedButton).chosen = mine


func _show_move() -> void:
	var now := Arms.studying(_w, _f)
	if _on_study and not now.is_empty():
		_show(String(now.k), [I18n.t(Arms.use(String(now.k)))])
		return
	var k := Arms.equipped(_w, _f, _slot)
	if k != "":
		_show(k, _story(k))
		return
	_plate.bare(_slot, [Pedidos.gender(_f, I18n.t(String((Arms.EMPTY[_slot] as Array)[0])))], _big())
	if _stage != null:
		_stage.show_move("guarda")
	_arrange()


## O que se sabe deste golpe: para que serve, quem ensinou e quantas lutas ele já acabou.
func _story(k: String) -> Array:
	var out: Array = [I18n.t(Arms.use(k))]
	var row: Dictionary = (Arms.state(_w, _f).know as Dictionary).get(k, {})
	var ko := int(row.get("ko", 0))
	var more: Array = []
	if int(row.get("w", -1)) >= 0 and _mode != "novo":
		more.append(I18n.t("Aprendido com %s em %s.") % [_with(row), _when(int(row.w))] if String(row.get("r", "")) != "video" else I18n.t("Aprendido no vídeo de %s em %s.") % [String(row.n), _when(int(row.w))])
	if ko > 0:
		more.append(I18n.t("Já acabou uma luta.") if ko == 1 else I18n.t("Já acabou %d lutas.") % ko)
	if not more.is_empty():
		out.append(" ".join(more))
	return out


static func _when(week: int) -> String:
	var d := GameWorld.date_of(week)
	return Fmt.month_year(int(d.month), int(d.year))


func _show(k: String, lines: Array) -> void:
	_plate.tag = I18n.t("Golpe novo") if _mode == "novo" else ""
	_plate.wear(k, _f, lines, _big())
	if _stage != null:
		_stage.show_move(k)
	_arrange()


func _show_offer() -> void:
	var rows := Arms.offers(_w, _f)
	if rows.is_empty():
		return
	var o: Dictionary = rows[_deal]
	var k := String(o.k)
	for c: Node in _list.get_children():
		if c.has_meta(&"fala"):
			_list.remove_child(c)
			c.queue_free()
	for c: Node in _foot.get_children():
		_foot.remove_child(c)
		c.queue_free()
	var shut := String(o.get("shut", ""))
	var s: Control = Home.Speech.of(_with(o) if String(o.r) != "video" else I18n.t("Vídeo"), Arms.pitch(_f, o), 22 if _side else 23)
	s.set_meta(&"fala", true)
	s.size_flags_horizontal = SIZE_SHRINK_BEGIN
	_list.add_child(s)
	if shut == "":
		_foot.add_child(_action(I18n.t("Treinar esse golpe"), _take.bind(o)))
	_show(k, [I18n.t(Arms.use(k)), Arms.where(k)])


func _big() -> int:
	return (86 if size.y > 640.0 else 62) if _side else 62


# --- Fazer --------------------------------------------------------------------------------------

func _learn() -> void:
	_mode = "aprender"
	_deal = 0
	_on_study = false
	refresh()


func _take(row: Dictionary) -> void:
	Arms.take(_w, _f, row)
	GameManager.rev += 1
	AudioManager.play("notify_good", -8.0)
	_mode = "golpes"
	_on_study = true
	refresh()


## Vai para o salão. Quem abriu a página lá de dentro só volta.
func _train() -> void:
	var under: Variant = UIManager.stack[UIManager.stack.size() - 2] if UIManager.stack.size() > 1 else null
	if under is BaseScreen and (under as BaseScreen).screen_name == "place":
		UIManager.back()
	elif AppSettings.no_rigs:
		UIManager.switch_area("athlete_train")
	else:
		UIManager.push("place")


## O que mais ele sabe para este lugar, e o golpe no ponto que pode virar o da casa.
func _open_slot(slot: String) -> void:
	var list := Arms.known(_w, _f, slot)
	var have := Arms.equipped(_w, _f, slot)
	if have == "":
		_learn()
		return
	var can := Arms.can_sign(_w, _f, have) if have != "" else false
	if list.size() < 2 and not can:
		return
	UIManager.open_sheet(func() -> Control:
		var v := UIKit.vbox(6)
		v.custom_minimum_size.x = 520
		v.add_child(PosterLabel.make(I18n.t(String(Arms.PLACES[slot])), 44))
		for k: String in list:
			var b := ProgrammeLine.make(I18n.t(Arms.label(k, _f)), I18n.t(Arms.word(Arms.edge(_w, _f, k), k)), func() -> void:
				UIManager.close_modal()
				Arms.equip(_w, _f, k)
				GameManager.rev += 1
				refresh())
			b.chosen = k == have
			v.add_child(b)
		if can:
			v.add_child(UIKit.gap(8))
			v.add_child(ProgrammeLine.say(I18n.t("Fazer de %s o golpe da casa") % Arms.name_in(have, _f), "", func() -> void:
				UIManager.close_modal()
				Arms.sign_it(_w, _f, have)
				GameManager.rev += 1
				AudioManager.play("achievement", -6.0)
				refresh(), I18n.t("É o que o narrador grita e o que os outros vão estudar.")))
		return v)


# --- Onde fica cada coisa -----------------------------------------------------------------------

func _arrange() -> void:
	if _f == null or size.x < 200.0 or size.y < 200.0:
		return
	var photo: Control = _stage if _stage != null else _poster
	if photo == null:
		return
	var foot_h := _foot.get_combined_minimum_size().y
	if _side:
		var edge := 28.0 if size.y > 640.0 else 18.0
		var left := roundf(size.x * (0.66 if _mode == "novo" else 0.57))
		var room := left - edge - 30.0
		var low := _plate.fit(room)
		photo.position = Vector2(-4, -4)
		photo.size = Vector2(left + 4.0, size.y - low - edge - 6.0)
		if photo is StudioStage:
			(photo as StudioStage).torn = Vector4(0, 0, 12, 12)
		_plate.position = Vector2(edge, size.y - low - edge + 8.0)
		_plate.size = Vector2(room, low)
		var x := left + edge + 10.0
		var w := size.x - x - edge - 8.0
		_foot.position = Vector2(x, size.y - foot_h - edge)
		_foot.size = Vector2(w, foot_h)
		_scroll.position = Vector2(x - 14.0, edge - 8.0)
		_scroll.size = Vector2(w + 28.0, size.y - foot_h - edge * 2.0 - 4.0)
		_speak(w)
	else:
		var side := float(UITokens.GUTTER)
		var w := size.x - side * 2.0
		var low := _plate.fit(w)
		var tall := clampf(size.y * (0.52 if _mode == "novo" else 0.325), 240.0, 620.0)
		photo.position = Vector2(0, 0)
		photo.size = Vector2(size.x, tall)
		if photo is StudioStage:
			(photo as StudioStage).torn = Vector4(0, 0, 0, 12)
		_plate.position = Vector2(side, tall + 8.0)
		_plate.size = Vector2(w, low)
		_foot.position = Vector2(side, size.y - foot_h - 18.0)
		_foot.size = Vector2(w, foot_h)
		var y := tall + low + 18.0
		_scroll.position = Vector2(side - 14.0, y)
		_scroll.size = Vector2(w + 28.0, maxf(60.0, size.y - foot_h - 30.0 - y))
		_speak(w)


## As falas quebram na largura da coluna, e a lista guarda uma folga para a fita passar dos lados.
func _speak(room: float) -> void:
	_list.custom_minimum_size.x = room
	for c: Node in _list.get_children():
		if c.has_meta(&"fala"):
			var box: Vector2 = c.call(&"fit", minf(room, 620.0))
			(c as Control).custom_minimum_size = box
