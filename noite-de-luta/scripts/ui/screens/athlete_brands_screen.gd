extends BaseScreen
## Os patrocínios dele. De um lado o atleta no estúdio, girando até o lugar do corpo que está à venda; do outro os seis
## lugares, quem paga por cada um e quem quer entrar. A proposta se resolve numa página: lugar, forma de pagar, assinar.
const Mode := preload("res://scripts/systems/athlete_career.gd")
const Brands := preload("res://scripts/systems/athlete_brands.gd")
const Program := preload("res://scripts/systems/athlete_program.gd")
const Plate := preload("res://scripts/ui/career/move_parts.gd").Plate
const Quiet := preload("res://scripts/ui/career/move_parts.gd").Quiet
const Parts := preload("res://scripts/ui/career/brand_parts.gd")
const Go := preload("res://scripts/ui/create/sheet_parts.gd").Go
const Unit := preload("res://scripts/ui/create/sheet_size.gd")
const Names := preload("res://scripts/ui/phone/phone_list.gd")
const Stage := preload("res://scripts/ui/career/brand_stage.gd")

var _w: GameWorld
var _f: Fighter
## "lugares", "proposta" ou "contrato".
var _mode := "lugares"
var _place := "todo"
var _offer := -1
var _pay := "fixo"
var _said := "" ## a última resposta da marca
var _stage: Stage
var _poster: Control
var _plate := Plate.new()
var _scroll := ScrollContainer.new()
var _list := VBoxContainer.new()
var _foot := VBoxContainer.new()
var _rows: Array = [] ## [linha, lugar ou ""]
var _ways: Array = []
var _side := false
var _logos := {}


func setup(p: Dictionary) -> void:
	super.setup(p)
	intro_enabled = false
	show_nav = false
	fit_content = false
	(get_node("Body") as Control).visible = false
	_offer = int(p.get("proposta", -1))
	if _offer >= 0:
		_mode = "proposta"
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


func editor_back() -> bool:
	if _mode == "lugares":
		return false
	_open("lugares")
	return true


func _open(mode: String) -> void:
	_mode = mode
	_said = ""
	if mode == "lugares":
		_offer = -1
	refresh()


func refresh() -> void:
	_w = world()
	_f = Mode.selected(_w) if _w != null else null
	if _f == null or _f.retired:
		return
	_side = UILayout.side_by_side()
	if _mode == "proposta" and Brands.offer(_w, _offer).is_empty():
		_mode = "lugares"
	if _mode == "contrato" and Brands.at(_w, _place).is_empty():
		_mode = "lugares"
	screen_title = {"lugares": "Patrocínios", "proposta": "Proposta", "contrato": "Contrato"}[_mode]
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
	_stage = Stage.new()
	add_child(_stage)
	move_child(_stage, 1)
	_stage.cast(_w, _f)


func _logo(word: String) -> Texture2D:
	if not _logos.has(word):
		_logos[word] = Stage.logo(word) if DisplayServer.get_name() != "headless" else null
	return _logos[word]


# --- O que aparece ------------------------------------------------------------------------------

func _fill() -> void:
	for box: VBoxContainer in [_list, _foot]:
		for c: Node in box.get_children():
			box.remove_child(c)
			c.queue_free()
	_rows = []
	_ways = []
	match _mode:
		"lugares":
			_fill_places()
		"proposta":
			_fill_offer()
		"contrato":
			_fill_deal()


func _action(words: String, go: Callable, main := true) -> Control:
	if not main:
		return Quiet.make(words, go, 46 if _side else 52)
	Unit.k = 1.0
	var b: TapedButton = Go.new()
	b.set(&"words", words)
	b.custom_minimum_size.y = 58 if _side else 66
	b.accessibility_name = words
	b.pressed.connect(func() -> void:
		Sfx.click()
		go.call())
	return b


func _week(v: float) -> String:
	return I18n.t("%s/sem") % Fmt.money(v)


func _follow(row: TapedButton, pick: Callable) -> void:
	row.focus_entered.connect(pick)
	if AppSettings.only_3d():
		row.mouse_entered.connect(pick)


func _high() -> int:
	if not _side:
		return 64
	var n := Brands.offers(_w).size() + (3 if Promotions.on_roster(_w, _f) else Brands.ORDER.size())
	return clampi(roundi((size.y - 90.0) / maxi(n, 1)) - 3, 54, 84)


func _rule() -> void:
	_list.add_child(UIKit.gap(8))
	var rule := ColorRect.new()
	rule.color = UIColors.LINE
	rule.custom_minimum_size.y = 3
	rule.mouse_filter = MOUSE_FILTER_IGNORE
	_list.add_child(rule)
	_list.add_child(UIKit.gap(6))


## As propostas primeiro, porque vencem; depois o corpo dele, lugar por lugar.
func _fill_places() -> void:
	var all := Brands.offers(_w)
	for o: Dictionary in all:
		var place := Brands.best_place(_w, _f, o)
		var row: TapedButton = Parts.Mark.make(_logo(String(o.s)), String(o.n), "%s. %s" % [I18n.t(String(Brands.KINDS[o.k][0])), _until(int(o.exp) - _w.week) if int(o.ren) < 0 else I18n.t("Quer renovar")], _week(Brands.rate(_w, _f, o, place)), _high())
		_follow(row, _try_offer.bind(o, place))
		row.pressed.connect(_open_offer.bind(int(o.id)))
		_list.add_child(row)
		_rows.append([row, "o%d" % int(o.id)])
	if not all.is_empty():
		_rule()
	var legacy: Dictionary = _w.athlete.get("sponsor", {})
	if not legacy.is_empty():
		var old: TapedButton = Parts.Mark.make(null, String(legacy.brand), Program.status(_w, legacy).replace("   ·   ", ". "), Fmt.money(float(legacy.rest)), _high())
		old.pressed.connect(UIManager.push.bind("athlete_office"))
		_list.add_child(old)
		_rows.append([old, ""])
	for place: String in Brands.ORDER:
		var d := Brands.at(_w, place)
		var name_ := I18n.t(String(Brands.PLACES[place].name))
		var row: TapedButton
		if Brands.league_owns(_w, _f, place):
			if place != "lateral":
				continue
			row = Parts.Mark.make(null, I18n.t("Uniforme da liga"), I18n.t("Calção e camisa de entrada"), I18n.t("%s/luta") % Fmt.money(Brands.league_fee(_w, _f)), _high())
		elif d.is_empty():
			row = Parts.Mark.make(null, name_, I18n.t("Sem marca"), "", _high())
			row.set(&"dim", true)
		else:
			row = Parts.Mark.make(_logo(String(d.s)), String(d.n), "%s. %s" % [name_, _due(d)], _week(float(d.wk)), _high())
			row.set(&"warn", _late(d))
		_follow(row, _pick.bind(place))
		row.pressed.connect(_press_place.bind(place))
		_list.add_child(row)
		_rows.append([row, place])
	if AppSettings.only_3d() and not _rows.is_empty():
		(_rows[0][0] as Control).name = "PCDefault"
	_mark()
	_show()


func _until(n: int) -> String:
	return I18n.t("Vence nesta semana") if n <= 0 else I18n.t("Responder em %s") % Fmt.plural(n, "semana", "semanas")


func _late(d: Dictionary) -> bool:
	var n := Brands.left(_w, d)
	return int(d.bad) > 0 or n >= 0 and n <= 2


## O combinado desta marca, em poucas palavras, com o prazo correndo.
func _due(d: Dictionary) -> String:
	var n := Brands.left(_w, d)
	if n < 0:
		return I18n.t(String(Brands.ASKS[d.ask][0])) if String(d.ask) != "nada" else I18n.t("Até %s") % GameWorld.week_short(int(d.until))
	return I18n.t({"posts": "Post em até %s", "presenca": "Imprensa em até %s", "luta": "Lutar em até %s"}[d.ask]) % Fmt.plural(n, "semana", "semanas")


func _fill_offer() -> void:
	var o := Brands.offer(_w, _offer)
	var high := clampi(roundi((size.y - 330.0) / 7.0), 44, 66) if _side else 48
	if not Brands.PLACES.has(_place) or Brands.league_owns(_w, _f, _place):
		_place = Brands.best_place(_w, _f, o)
	var top := 0.0
	for place: String in Brands.ORDER:
		if not Brands.league_owns(_w, _f, place):
			top = maxf(top, Brands.rate(_w, _f, o, place))
	for place: String in Brands.ORDER:
		if Brands.league_owns(_w, _f, place):
			continue
		var now := Brands.at(_w, place)
		var v := Brands.rate(_w, _f, o, place)
		var row: TapedButton = Parts.Spot.make(I18n.t(String(Brands.PLACES[place].name)), String(now.get("n", "")), _week(v), is_equal_approx(v, top), high)
		_follow(row, _pick.bind(place))
		row.pressed.connect(_pick.bind(place))
		_list.add_child(row)
		_rows.append([row, place])
		if AppSettings.only_3d() and place == _place:
			row.name = "PCDefault"
	var ways := HBoxContainer.new()
	ways.add_theme_constant_override(&"separation", 8)
	for pay: String in Brands.PAYS:
		var b: TapedButton = Parts.Way.make(I18n.t(String(Brands.PAYS[pay][0])), "", 66 if _side else 70)
		b.pressed.connect(_choose_pay.bind(pay))
		ways.add_child(b)
		_ways.append([b, pay])
	_list.add_child(UIKit.gap(10))
	_list.add_child(ways)
	_foot.add_child(_action(I18n.t("Assinar"), _sign))
	var two := HBoxContainer.new()
	two.add_theme_constant_override(&"separation", 8)
	if int(o.hag) == 0:
		two.add_child(_action(I18n.t("Pedir mais"), _haggle, false))
	two.add_child(_action(I18n.t("Recusar"), _refuse, false))
	for c: Control in two.get_children():
		c.size_flags_horizontal = SIZE_EXPAND_FILL
	_foot.add_child(two)
	_mark()
	_show()


func _fill_deal() -> void:
	var d := Brands.at(_w, _place)
	for row: Array in [
		[I18n.t("Por semana"), Fmt.money(float(d.wk))],
		[I18n.t("Por vitória"), Fmt.money(float(d.win)) if float(d.win) > 0.0 else ""],
		[I18n.t("Já pagaram"), Fmt.money(float(d.got))],
		[I18n.t("Até"), GameWorld.week_short(int(d.until))],
		[I18n.t("Faltas"), I18n.t("%d de %d") % [int(d.bad), Brands.BAD] if int(d.bad) > 0 else ""]]:
		if String(row[1]) == "":
			continue
		var line: TapedButton = Parts.Spot.make(String(row[0]), "", String(row[1]), false, 48)
		line.focus_mode = FOCUS_NONE
		line.mouse_filter = MOUSE_FILTER_IGNORE
		_list.add_child(line)
	if String(d.ask) == "posts":
		_foot.add_child(_action(I18n.t("Abrir as redes"), UIManager.push.bind("athlete_phone", {"who": Names.SOCIAL})))
	elif String(d.ask) == "presenca":
		_foot.add_child(_action(I18n.t("Abrir a agenda"), UIManager.push.bind("athlete_office")))
	_foot.add_child(_action(I18n.t("Romper por %s") % Fmt.money(Brands.fine(d)), _break, false))
	_show()


# --- Escolher -----------------------------------------------------------------------------------

func _pick(place: String) -> void:
	if _place == place:
		return
	_place = place
	_mark()
	_show()


func _try_offer(o: Dictionary, place: String) -> void:
	if _place == "o%d" % int(o.id):
		return
	_place = "o%d" % int(o.id)
	_mark()
	_show(place, o)


func _press_place(place: String) -> void:
	# No toque o primeiro gira o corpo; o segundo, ou o clique de quem já está nele, abre o contrato.
	if _place != place:
		_pick(place)
		return
	if not Brands.at(_w, place).is_empty():
		Sfx.click()
		_open("contrato")


func _open_offer(id: int) -> void:
	Sfx.click()
	_offer = id
	_place = Brands.best_place(_w, _f, Brands.offer(_w, id))
	_pay = "fixo"
	_open("proposta")


func _choose_pay(pay: String) -> void:
	_pay = pay
	Sfx.click()
	_mark()
	_show()


func _mark() -> void:
	for row: Array in _rows:
		var mine := String(row[1]) == _place and _place != ""
		(row[0] as TapedButton).chosen = mine
		# No computador o foco acompanha o mouse: duas tiras acesas confundem.
		var held: Control = get_viewport().gui_get_focus_owner() if is_inside_tree() else null
		if mine and AppSettings.only_3d() and held != row[0] and _rows.any(func(x: Array) -> bool: return x[0] == held):
			(row[0] as Control).grab_focus()
	for row: Array in _ways:
		(row[0] as TapedButton).chosen = String(row[1]) == _pay


func _big() -> int:
	return (78 if size.y > 640.0 else 54) if _side else 54


## A placa debaixo da foto e a marca em prova no corpo.
func _show(place := "", o := {}) -> void:
	var at := place if place != "" else _place
	var title := I18n.t("Patrocínios")
	var top := ""
	var facts: Array = []
	var brand := ""
	if _mode == "proposta":
		o = Brands.offer(_w, _offer)
	if not o.is_empty():
		brand = String(o.s)
		title = String(o.n)
		top = "%s. %s" % [I18n.t(String(Brands.KINDS[o.k][0])), I18n.t(_said if _said != "" else Brands.mood(o))]
		facts.append("%s. %s." % [Fmt.plural(int(o.wks), "semana", "semanas"), I18n.t(String(Brands.ASKS[o.ask][0]))])
		if _mode == "proposta":
			var cost := 0.0
			var out: Array = []
			for d: Dictionary in Brands.leaving(_w, o, at):
				cost += Brands.fine(d)
				out.append(String(d.n))
			if cost > 0.0:
				facts.append(I18n.t("Sai %s. Multa de %s.") % [Pauta.list(out), Fmt.money(cost)])
			for row: Array in _ways:
				var t := Brands.terms(_w, _f, o, at, String(row[1]))
				(row[0] as Object).set(&"value", {"fixo": _week(float(t.wk)), "vitoria": I18n.t("%s + %s") % [Fmt.money(float(t.wk)), Fmt.money(float(t.win))], "entrada": I18n.t("%s + %s") % [Fmt.money(float(t.now)), Fmt.money(float(t.wk))]}[row[1]])
				(row[0] as Control).queue_redraw()
	elif Brands.PLACES.has(at) and not Brands.at(_w, at).is_empty():
		var d := Brands.at(_w, at)
		title = String(d.n)
		top = I18n.t(String(Brands.PLACES[at].name))
		facts.append(I18n.t(String(Brands.ASKS[d.ask][0])) + ".")
	elif Brands.PLACES.has(at) and not Brands.league_owns(_w, _f, at):
		title = I18n.t(String(Brands.PLACES[at].name))
		top = I18n.t("Sem marca")
		facts.append(I18n.t("Uma marca do seu tamanho paga perto de %s por semana aqui.") % Fmt.money(snappedf(Brands.worth(_w, _f) * float(Brands.PLACES[at].k) * (1.6 if Promotions.on_roster(_w, _f) else 1.0), 5.0)))
	else:
		title = _week(Brands.weekly(_w))
		top = I18n.t("Patrocínios")
		facts.append(I18n.t("Já renderam %s na carreira.") % Fmt.money(float(Brands.state(_w).got)) if float(Brands.state(_w).got) > 0.0 else (I18n.t("Nenhuma marca assinou com você ainda.") if Brands.deals(_w).is_empty() else I18n.t("O primeiro pagamento cai na virada da semana.")))
	_plate.bare_text(top, title, facts, _big())
	if _stage != null:
		_stage.show_place(at if Brands.PLACES.has(at) else "todo", brand)
	_arrange()


# --- Fazer --------------------------------------------------------------------------------------

func _sign() -> void:
	var o := Brands.offer(_w, _offer)
	var cost := 0.0
	for d: Dictionary in Brands.leaving(_w, o, _place):
		cost += Brands.fine(d)
	if cost > 0.0:
		UIManager.confirm("Pagar a multa?", I18n.t("A multa de %s sai do fundo de treino.") % Fmt.money(cost), "Assinar", _sign_now)
	else:
		_sign_now()


func _sign_now() -> void:
	var why := Brands.sign_deal(_w, _f, _offer, _place, _pay)
	if why != "":
		UIManager.toast(why, UIColors.RED)
		refresh()
		return
	GameManager.rev += 1
	GameManager.save_now()
	_open("lugares")
	if _stage != null:
		_stage.stitch(_place)
	else:
		AudioManager.play("win", -10.0)


func _haggle() -> void:
	match Brands.haggle(_w, _f, _offer):
		"sim":
			_said = "Aceitaram pagar mais"
			AudioManager.play("notify_good", -8.0)
		"nao":
			_said = "Este é o valor final"
			AudioManager.play("tab", -8.0)
		"foi":
			AudioManager.play("lose", -10.0)
			UIManager.toast("Acharam caro e desistiram.", UIColors.RED)
	GameManager.rev += 1
	GameManager.save_now()
	refresh()


func _refuse() -> void:
	Brands.refuse(_w, _offer)
	GameManager.rev += 1
	GameManager.save_now()
	_place = "todo"
	_open("lugares")


func _break() -> void:
	var d := Brands.at(_w, _place)
	UIManager.confirm(I18n.t("Romper com %s?") % String(d.n), I18n.t("A multa de %s sai do fundo de treino.") % Fmt.money(Brands.fine(d)), "Romper", func() -> void:
		if Brands.leave(_w, _f, _place):
			GameManager.rev += 1
			GameManager.save_now()
			_open("lugares")
		else:
			UIManager.toast("Falta dinheiro para a multa.", UIColors.RED))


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
		var left := roundf(size.x * 0.52)
		var room := left - edge - 30.0
		var low := _plate.fit(room)
		photo.position = Vector2(-4, -4)
		photo.size = Vector2(left + 4.0, size.y - low - edge - 6.0)
		_plate.position = Vector2(edge, size.y - low - edge + 8.0)
		_plate.size = Vector2(room, low)
		var x := left + edge + 10.0
		var w := size.x - x - edge - 8.0
		_foot.position = Vector2(x, size.y - foot_h - edge)
		_foot.size = Vector2(w, foot_h)
		_scroll.position = Vector2(x - 14.0, edge - 8.0)
		_scroll.size = Vector2(w + 28.0, size.y - foot_h - edge * 2.0 - 4.0)
	else:
		var side := float(UITokens.GUTTER)
		var w := size.x - side * 2.0
		var low := _plate.fit(w)
		var tall := clampf(size.y * (0.34 if _mode != "contrato" else 0.46), 240.0, 620.0)
		photo.position = Vector2(0, 0)
		photo.size = Vector2(size.x, tall)
		_plate.position = Vector2(side, tall + 8.0)
		_plate.size = Vector2(w, low)
		_foot.position = Vector2(side, size.y - foot_h - 18.0)
		_foot.size = Vector2(w, foot_h)
		var y := tall + low + 18.0
		_scroll.position = Vector2(side - 14.0, y)
		_scroll.size = Vector2(w + 28.0, maxf(60.0, size.y - foot_h - 30.0 - y))
