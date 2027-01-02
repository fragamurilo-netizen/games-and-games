extends BaseScreen
## Onde a carreira do atleta começa a cada semana: ele na academia (ao vivo no computador, na foto do último treino no
## celular), o técnico dizendo o que vê, o cartaz do que vem aí, quem escreveu e as portas da vida dele.
const Turns := preload("res://scripts/systems/athlete_turns.gd")
const Brands := preload("res://scripts/systems/athlete_brands.gd")
const Mode := preload("res://scripts/systems/athlete_career.gd")
const People := preload("res://scripts/systems/athlete_people.gd")
const Am := preload("res://scripts/systems/amateur_circuit.gd")
const Rt := preload("res://scripts/systems/athlete_camp.gd")
const Day := preload("res://scripts/systems/gym_day.gd")
const Feed := preload("res://scripts/systems/athlete_feed.gd")
const Turn := preload("res://scripts/ui/athlete_week.gd")
const Names := preload("res://scripts/ui/phone/phone_list.gd")
const Wall := preload("res://scripts/ui/amateur/wall_parts.gd")
const Line := preload("res://scripts/ui/phone/phone_parts.gd")
const Parts := preload("res://scripts/ui/home/home_parts.gd")
const Words := preload("res://scripts/ui/home/home_words.gd")
const Body := preload("res://scripts/ui/gym3d/walk_body.gd")
const STAGE := "res://scripts/ui/home/home_stage.gd"

var _w: GameWorld
var _f: Fighter
var _turning := false
## O que fica por cima da cena com a tela deitada e no computador.
var _over := Control.new()
var _still: Parts.Still
var _stage: Control
var _sheet: Control
var _left: ScrollContainer
var _menu: VBoxContainer
var _poster: Control
var _tag: Control
var _mail: VBoxContainer
var _speech: Parts.Speech
var _door: Button
var _asked := 0


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = "Início"
	intro_enabled = false
	fit_content = false
	for edge: String in ["left", "right", "top", "bottom"]:
		_margin_node.add_theme_constant_override("margin_" + edge, 0)
	if AppSettings.only_3d():
		# No computador o papel preto vai por cima da academia: a tela é sempre escura.
		var pc: Node = UIManager.main.get("desktop") if UIManager.main != null else null
		theme = pc.theme() if pc != null else UIManager.dark_theme()
		set_meta(&"dark", true)
	_over.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_over.mouse_filter = MOUSE_FILTER_IGNORE
	_over.visible = false
	add_child(_over)
	resized.connect(_arrange)


func on_show() -> void:
	super.on_show()
	if _f != null and Turns.due(_w, _f):
		# A última luta acabou: antes de qualquer coisa, as luvas.
		(func() -> void:
			if UIManager.current() == self:
				UIManager.push("farewell")).call_deferred()
		return
	_wake()
	_read_ahead()


func on_hide() -> void:
	super.on_hide()
	_asked += 1


func refresh() -> void:
	_w = world()
	_f = Mode.selected(_w) if _w != null else null
	if _f == null:
		reset().add_child(UIKit.state_block("empty", "Atleta indisponível"))
		return
	People.ensure(_w, _f)
	screen_subtitle = GameWorld.week_text(_w.week)
	UIManager.refresh_chrome()
	var side := UILayout.side_by_side()
	_over.visible = side
	(get_node("Body") as Control).visible = not side
	if side:
		_build_over()
	else:
		_rest()
		_build_tall()


func editor_back() -> bool:
	if UIManager.stack.size() > 1:
		return false
	_exit_to_menu()
	return true


func _exit_to_menu() -> void:
	UIManager.confirm("Salvar e sair?", I18n.t("Sua carreira com %s fica guardada no espaço %d.") % [_f.display_name(), GameManager.slot], "Salvar e sair", func() -> void:
		GameManager.close_career()
		UIManager.goto("menu"))


# --- O tempo -----------------------------------------------------------------------------------

func key() -> Dictionary:
	var k := Turn.key(world(), Mode.selected(world())) if world() != null else {}
	if k.has("go"):
		var go: Callable = k["go"]
		k["go"] = func() -> void:
			_rest()
			go.call()
	return k


func _fight() -> void:
	_rest()
	Turn.to_night(_w, _f)


func _advance() -> void:
	if _turning or GameManager.turning or _f.retired:
		return
	_turning = true
	var gone: bool = await Turn.advance(_w, _f)
	_turning = false
	if gone and is_inside_tree():
		refresh()
		scroll_to_top()
		if _stage != null:
			_stage.retune()


# --- A cena ao vivo ----------------------------------------------------------------------------

func _live() -> bool:
	return AppSettings.only_3d() and not AppSettings.no_rigs and UILayout.side_by_side() and DisplayServer.get_name() != "headless" and ResourceLoader.exists(STAGE)


## Quem ele vai encontrar na academia e na luta já chega lá com o rosto lido.
func _read_ahead() -> void:
	if _f == null or AppSettings.no_rigs:
		return
	var b := Rt.bout(_w, _f)
	Body.study([_f, Rt.rival(_w, _f, b) if b != null else null] + Day.mates(_w, _f, 3))


## Abre com a foto e, com a tela já de pé, monta a academia atrás dela.
func _wake() -> void:
	if not _live() or _stage != null or _f == null:
		return
	_asked += 1
	var turn := _asked
	for i in 3:
		await get_tree().process_frame
	# O rosto dele sai do retrato: na primeira vez a foto de trás segura a tela até a leitura acabar.
	var late := Time.get_ticks_msec() + 2000
	while is_inside_tree() and not Body.studied(_f) and Time.get_ticks_msec() < late:
		await get_tree().process_frame
	if turn != _asked or not is_inside_tree() or not is_visible_in_tree():
		return
	var s: Control = (load(STAGE) as GDScript).new()
	_stage = s
	add_child(s)
	move_child(s, 0)
	s.build(_w, _f)
	_arrange()
	await get_tree().process_frame
	await get_tree().process_frame
	if _stage != s or _still == null:
		return
	if not Anim.on():
		_still.visible = false
		return
	var tw := _still.create_tween()
	tw.tween_property(_still, "modulate:a", 0.0, 0.45)
	tw.tween_callback(_still.hide)


## Vai entrar num lugar 3D: a academia daqui sai da memória e volta quando ele voltar.
func _rest() -> void:
	_asked += 1
	if _stage != null:
		_stage.queue_free()
		_stage = null
	if _still != null:
		_still.modulate.a = 1.0
		_still.show()


func _gym() -> void:
	if AppSettings.no_rigs:
		UIManager.switch_area("athlete_train")
		return
	_rest()
	UIManager.push("place")


# --- O que ele tem para ver --------------------------------------------------------------------

## As portas: [nome, o que há lá hoje, ação, cor do valor].
func _doors() -> Array:
	var out: Array = []
	if _f.retired:
		out.append([I18n.t("Depois das luvas"), "", UIManager.push.bind("athlete_turn", {"parte": "depois"})])
		out.append([I18n.t("Trajetória"), _f.record_text(), UIManager.switch_area.bind("athlete_history")])
	else:
		var n := Day.left(_w, _f)
		out.append([I18n.t("Academia"), Fmt.plural(n, "treino", "treinos") if n > 0 else I18n.t("Treinos feitos"), _gym])
		if Am.on(_w):
			out.append([I18n.t("Campeonatos"), I18n.t("%s do país") % Fmt.ordinal(Am.rank_of(_w, _f)), UIManager.push.bind("amateur")])
		var cash := _w.user_team().balance
		var late: bool = not Mode.Money.debt(_w).is_empty() and int(Mode.Money.debt(_w).late) > 0
		out.append([I18n.t("Escritório"), Fmt.money(cash), UIManager.push.bind("athlete_office"), UIColors.ink(UIColors.RED) if cash < 0.0 or late else Color(0, 0, 0, 0)])
		var br := Brands.offers(_w).size()
		out.append([I18n.t("Patrocínios"), Fmt.plural(br, "proposta", "propostas") if br > 0 else (I18n.t("%s/sem") % Fmt.money(Brands.weekly(_w)) if Brands.weekly(_w) > 0.0 else ""), UIManager.push.bind("athlete_brands")])
	out.append([I18n.t("Notícias"), "", UIManager.push.bind("combate")])
	out.append([I18n.t("Ligas"), "", UIManager.push.bind("competicao")])
	out.append(["CagePulse TV", "", UIManager.push.bind("highlights")])
	return out


## As duas linhas debaixo do nome: quem ele é hoje e como está o corpo dele.
func _facts() -> Array:
	var soft := Color(1, 1, 1, 0.86)
	var div := Matchmaker.division_name(_f.division)
	var who := ""
	if Am.on(_w):
		who = " · ".join([I18n.t("%s no amador") % Am.record_text(_f), div])
	elif _f.fights() == 0:
		who = " · ".join([I18n.t("Estreante"), div])
	else:
		who = " · ".join([_f.record_text(), _w.rank_text(_f), div])
	var out := [[who, soft]]
	var b := Rt.bout(_w, _f)
	if not _f.retired:
		if b != null and _f.injury.is_empty():
			var s := Rt.state(_w, _f)
			var top := Rt.limit(_w, _f)
			out.append([I18n.t("%s, o limite é %s") % [Fmt.kg(float(s.kg)), Fmt.kg(top)], Color("#FF9D7A") if float(s.kg) > Rt.target(_w, _f, _w.week) * 1.015 else Color(1, 1, 1, 0.66)])
		elif not _f.injury.is_empty() or _f.suspension > 0 or not Am.on(_w):
			var note := FightKit.status_text(_w, _f)
			out.append([I18n.t(String(note[0])), Color(1, 1, 1, 0.66) if _f.injury.is_empty() and _f.suspension <= 0 else Color("#FF9D7A")])
		else:
			out.append(["%s · %s" % [Fmt.kg(float(Rt.state(_w, _f).kg)), _mood()], Color(1, 1, 1, 0.66)])
	return out


## Como está o corpo, em uma palavra.
func _mood() -> String:
	for row: Array in [[84.0, "{inteiro|inteira}"], [70.0, "um pouco {cansado|cansada}"], [54.0, "{cansado|cansada}"]]:
		if _f.condition >= float(row[0]):
			return Pedidos.gender(_f, I18n.t(String(row[1])))
	return I18n.t("no limite")


## Quantas semanas faltam, para a tira em cima do cartaz.
func _when(week: int) -> String:
	var n := week - _w.week
	return I18n.t("Hoje") if n <= 0 else (I18n.t("Semana que vem") if n == 1 else I18n.t("Faltam %d semanas") % n)


## O cartaz do que vem aí: a luta marcada, o campeonato, a luta que acabou, a proposta ou o próximo cartaz do mural.
## Devolve [controle, tira].
func _next() -> Array:
	var b := Camp.bout_of(_w, _f)
	if b != null:
		var ev := _w.event(b.event_id)
		return [FightPoster.of_bout(_w, b, ev).open(_fight if b.week == _w.week else UIManager.switch_area.bind("athlete_train")), _when(b.week)]
	if _f.retired:
		return [null, ""]
	if Am.on(_w):
		var table := Am.table(_w, _f).filter(func(r: Dictionary) -> bool: return not bool(r.me))
		var e := Am.entry(_w)
		if not e.is_empty():
			return [_sheet_of(e, table, true), _when(int(e.week))]
		for ev: Dictionary in Am.calendar(_w, _f, _w.week, _w.week + 20):
			if Am.gate(_w, _f, ev) == "" and not (Am.state(_w).done as Array).has(int(ev.id)):
				return [_sheet_of(ev, table, false), I18n.t("Inscrição aberta")]
		return [null, ""]
	if _f.last_fight_week == _w.week and not _f.history.is_empty():
		var last := _w.bout(int(_f.history.back().get("bout", -1)))
		if last != null and last.status == "feita":
			return [FightPoster.of_bout(_w, last, _w.event(last.event_id)).open(UIManager.switch_area.bind("athlete_history")), ""]
	var offers := Mode.offers(_w, _f)
	if not offers.is_empty():
		return [FightPoster.of_offer(_w, offers[0]).open(UIManager.switch_area.bind("athlete_offers")), I18n.t("Proposta")]
	return [null, ""]


func _sheet_of(ev: Dictionary, table: Array, mine: bool) -> Control:
	var s := Wall.event(_w, _f, ev, table, mine)
	s.pressed.connect(func() -> void:
		Sfx.click()
		UIManager.push("amateur"))
	return s


## Quem escreveu e ainda não teve resposta; sem ninguém, o que a torcida anda dizendo.
func _letters(most: int) -> Array:
	var all := Names.entries(_w, _f)
	var out := all.filter(func(e: Dictionary) -> bool: return int(e.n) > 0).slice(0, most)
	if out.is_empty():
		out = all.filter(func(e: Dictionary) -> bool: return int(e.id) == Names.SOCIAL)
	return out.map(func(e: Dictionary) -> Control:
		var r := Line.Row.make(String(e.t), String(e.l), String(e.at), int(e.n), Names.tile(_w, _f, e), UIManager.push.bind("inbox", {"who": int(e.id)}))
		return r)


func _say() -> Parts.Speech:
	var line := Words.coach(_w, _f)
	return Parts.Speech.of(People.first(Day.coach(_w)), line, 22 if AppSettings.only_3d() else 25) if line != "" else null


func _picture() -> Parts.Still:
	# No celular, a foto de quando ele saiu da academia pela última vez; antes da primeira visita, a casa com o retrato dele.
	var side := UILayout.side_by_side()
	var tex: Texture2D = null if AppSettings.only_3d() else Feed.home(_w, _f, side)
	var out := Parts.Still.of(_w, _f, tex, "res://assets/ui/atleta/academia_%d.webp" % Day.tier(_w))
	if tex != null:
		out.him = 0.53 if tex.get_width() > tex.get_height() * 1.5 else 0.75
	return out


func _list(box: VBoxContainer, high: float) -> void:
	_door = null
	for d: Array in _doors():
		var door := Parts.Door.make(String(d[0]), String(d[1]), d[2], d[3] if d.size() > 3 else Color(0, 0, 0, 0))
		door.px = roundi(high * (0.74 if high < 62.0 or AppSettings.only_3d() else 0.70))
		door.custom_minimum_size.y = high
		box.add_child(door)
		if _door == null:
			_door = door
			door.name = "PCDefault"


func _leave_line() -> Control:
	var out := ProgrammeLine.say(I18n.t("Salvar e sair"), "", _exit_to_menu)
	out.custom_minimum_size.y = 40 if AppSettings.only_3d() else 58
	return out


## Uma tira de papel com o prazo, colada no alto do cartaz.
func _strip(words: String) -> Control:
	if words == "":
		return null
	var t := Control.new()
	t.mouse_filter = MOUSE_FILTER_IGNORE
	var px := 20 if AppSettings.only_3d() else 22
	var wide := Fonts.cut(820.0, 88.0).get_string_size(words.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	t.size = Vector2(wide + px * 1.5, px * 1.75)
	t.draw.connect(func() -> void:
		TapeBox.paint(t.get_canvas_item(), Rect2(Vector2.ZERO, t.size), Color("#F4F1E8"), 5.0)
		t.draw_string(Fonts.cut(820.0, 88.0), Vector2(px * 0.75, t.size.y * 0.5 + px * 0.35), words.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color("#121110")))
	return t


# --- Deitado e no computador -------------------------------------------------------------------

func _build_over() -> void:
	for c in _over.get_children():
		c.queue_free()
	var fast := _stage != null
	_still = _picture()
	_still.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_still.spot = Vector2(0.545, 0.98)
	_still.visible = not fast
	_over.add_child(_still)
	# A cena também é porta: clicar nela entra na academia.
	if not _f.retired:
		var tap := Button.new()
		tap.flat = true
		tap.focus_mode = FOCUS_NONE
		tap.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		tap.accessibility_name = I18n.t("Academia")
		for st: String in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
			tap.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		tap.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		tap.pressed.connect(func() -> void:
			Sfx.click()
			_gym())
		_over.add_child(tap)
	_sheet = Parts.Sheet.new(Vector4(0, 0, 18, 0))
	_over.add_child(_sheet)
	_left = ScrollContainer.new()
	_left.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_left.follow_focus = true
	_over.add_child(_left)
	_menu = UIKit.vbox(0)
	_menu.size_flags_horizontal = SIZE_EXPAND_FILL
	_left.add_child(UIKit.margin(_menu, 34, 22, 40, 14))
	(_left.get_child(0) as Control).size_flags_horizontal = SIZE_EXPAND_FILL
	(_left.get_child(0) as Control).size_flags_vertical = SIZE_EXPAND_FILL
	var tall := size.y > 640.0
	_menu.add_child(Parts.Plate.of(_f, _facts(), 92 if tall else 62))
	_menu.add_child(UIKit.gap(22 if tall else 10))
	var room: float = size.y - 260.0 - (_menu.get_child(0) as Control).custom_minimum_size.y * 0.4
	_list(_menu, clampf(room / maxf(1.0, _doors().size()), 50.0, 76.0) if tall else 50.0)
	_menu.add_child(UIKit.spacer())
	_menu.add_child(_leave_line())
	var got := _next()
	_poster = got[0]
	if _poster != null:
		_over.add_child(_poster)
	_tag = _strip(String(got[1])) if _poster != null else null
	if _tag != null:
		_over.add_child(_tag)
	_mail = UIKit.vbox(6)
	_over.add_child(_mail)
	if not _f.retired:
		for r: Control in _letters(1 if size.y < 640.0 else (3 if _poster == null else 2)):
			var box := PanelContainer.new()
			var st := StyleBoxFlat.new()
			st.bg_color = Color("#0B0B0C")
			st.content_margin_left = 8
			st.content_margin_right = 8
			box.add_theme_stylebox_override(&"panel", st)
			box.add_child(r)
			_mail.add_child(box)
	_speech = _say()
	if _speech != null:
		_over.add_child(_speech)
	_arrange()


func _arrange() -> void:
	if not _over.visible or _sheet == null or size.x < 200.0:
		return
	var left := clampf(size.x * 0.335, 380.0, 600.0)
	var right := clampf(size.x * 0.235, 268.0, 420.0)
	var gap := 30.0 if size.y > 640.0 else 16.0
	_sheet.position = Vector2(-4, -4)
	_sheet.size = Vector2(left + 4.0, size.y + 8.0)
	_left.position = Vector2.ZERO
	_left.size = Vector2(left, size.y)
	var x := size.x - right - gap
	var y := gap + (_tag.size.y - 12.0 if _tag != null else 0.0)
	if _poster != null:
		var tall := minf(right * (1.46 if _poster is Wall.EventSheet else 1.24), size.y * (0.66 if size.y > 640.0 else 0.60))
		_poster.position = Vector2(x, y)
		_poster.size = Vector2(right, tall)
		if _tag != null:
			_tag.position = Vector2(x + right - _tag.size.x + 8.0, y - _tag.size.y + 5.0)
		y += tall + 16.0
	_mail.position = Vector2(x, y)
	_mail.size = Vector2(right, 0)
	var mid := x - left
	if _speech != null:
		var box := _speech.fit(minf(mid - 48.0, 620.0))
		_speech.size = box
		_speech.position = Vector2(left + (mid - box.x) * 0.5, size.y - box.y - gap).round()
	if _stage != null:
		_stage.area = Rect2(left / size.x + 0.012, 0.035, maxf(0.16, mid / size.x - 0.024), 0.90)
		_stage._frame()


# --- Celular em pé -----------------------------------------------------------------------------

func _build_tall() -> void:
	var c := reset()
	c.add_theme_constant_override(&"separation", 0)
	_still = _picture()
	var got := _next()
	var wide := UILayout.viewport.x
	var k := wide / 600.0
	var hero := Control.new()
	hero.mouse_filter = MOUSE_FILTER_IGNORE
	hero.custom_minimum_size.y = roundf(548.0 * k)
	hero.clip_contents = true
	c.add_child(hero)
	_still.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_still.offset_bottom = -110.0 * k
	var card: Control = got[0]
	_still.spot = Vector2(0.74 if card != null else 0.5, 0.98)
	hero.add_child(_still)
	var plate := Parts.Plate.of(_f, _facts(), roundi(74 * k))
	var foot := plate.custom_minimum_size.y + 26.0
	var paper := Parts.Sheet.new(Vector4(0, 12, 0, 0))
	paper.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	paper.offset_top = -foot - 12.0
	hero.add_child(paper)
	plate.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	plate.offset_left = UITokens.GUTTER
	plate.offset_right = -UITokens.GUTTER
	plate.offset_top = -foot + 8.0
	plate.offset_bottom = -14
	hero.add_child(plate)
	if card != null:
		var high := 548.0 * k - foot - 62.0
		card.custom_minimum_size = Vector2.ZERO
		hero.add_child(card)
		card.position = Vector2(UITokens.GUTTER, 34)
		card.size = Vector2(roundf(high / 1.42), roundf(high))
		var tag := _strip(String(got[1]))
		if tag != null:
			tag.position = Vector2(UITokens.GUTTER + 10, 39 - tag.size.y)
			hero.add_child(tag)
	var rest := UIKit.vbox(0)
	_speech = _say()
	if _speech != null:
		_speech.fit(wide - UITokens.GUTTER * 2.0)
		rest.add_child(_speech)
		rest.add_child(UIKit.gap(10))
	if not _f.retired:
		for r: Control in _letters(2):
			rest.add_child(r)
		rest.add_child(UIKit.gap(6))
	_list(rest, 66.0)
	rest.add_child(UIKit.gap(8))
	rest.add_child(_leave_line())
	c.add_child(UIKit.margin(rest, UITokens.GUTTER, 14, UITokens.GUTTER, UITokens.S6))
