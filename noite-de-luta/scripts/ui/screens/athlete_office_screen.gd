extends BaseScreen
## O escritório: o dinheiro dele, as seis semanas que vêm aí e o que fazer fora do treino em cada uma. Numa segunda página,
## as aulas particulares e a análise do adversário em vídeo. Patrocínio e redes têm página própria.
const Program := preload("res://scripts/systems/athlete_program.gd")
const Mode := preload("res://scripts/systems/athlete_career.gd")
const Money := preload("res://scripts/systems/athlete_money.gd")
const Brands := preload("res://scripts/systems/athlete_brands.gd")
const Turn := preload("res://scripts/ui/athlete_week.gd")
const Coach := preload("res://scripts/systems/coaching.gd")
const Plate := preload("res://scripts/ui/career/move_parts.gd").Plate
const Quiet := preload("res://scripts/ui/career/move_parts.gd").Quiet
const Parts := preload("res://scripts/ui/career/brand_parts.gd")
const Agenda := preload("res://scripts/ui/career/agenda_parts.gd")
const Go := preload("res://scripts/ui/create/sheet_parts.gd").Go
const Unit := preload("res://scripts/ui/create/sheet_size.gd")
const Names := preload("res://scripts/ui/phone/phone_list.gd")
const DISCIPLINES := {"striking": "Trocação", "wrestling": "Wrestling", "jiujitsu": "Jiu-jítsu", "fisico": "Preparo físico"}

var _w: GameWorld
var _f: Fighter
## "agenda" ou "staff" (aulas).
var _tab := "agenda"
var _week := 0
var _school := 0
var _intense := false
var _plate := Plate.new()
var _left := VBoxContainer.new()
var _scroll := ScrollContainer.new()
var _list := VBoxContainer.new()
var _foot := VBoxContainer.new()
var _rows: Array = []
var _side := false


func setup(p: Dictionary) -> void:
	super.setup(p)
	intro_enabled = false
	fit_content = false
	(get_node("Body") as Control).visible = false
	_tab = String(p.get("tab", "agenda"))
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	_list.size_flags_horizontal = SIZE_EXPAND_FILL
	var gap := MarginContainer.new()
	gap.size_flags_horizontal = SIZE_EXPAND_FILL
	gap.add_theme_constant_override(&"margin_left", 14)
	gap.add_theme_constant_override(&"margin_right", 14)
	gap.add_child(_list)
	_scroll.add_child(gap)
	for box: VBoxContainer in [_list, _left]:
		box.add_theme_constant_override(&"separation", 2)
	_foot.add_theme_constant_override(&"separation", 8)
	for n: Control in [_plate, _left, _scroll, _foot]:
		add_child(n)
	resized.connect(_arrange)
	if _tab in ["brands", "social"]:
		# Endereços antigos: as marcas têm página própria e as redes moram no celular.
		var to := _tab
		_tab = "agenda"
		(func() -> void:
			if UIManager.current() == self:
				UIManager.push("athlete_brands" if to == "brands" else "athlete_phone", {} if to == "brands" else {"who": Names.SOCIAL})).call_deferred()


func editor_back() -> bool:
	if _tab == "agenda" or String(params.get("tab", "agenda")) == _tab:
		return false
	_change("agenda")
	return true


func _change(key: String) -> void:
	_tab = key
	refresh()


func _save() -> void:
	GameManager.rev += 1
	GameManager.save_now()
	refresh()


func key() -> Dictionary:
	return Turn.key(world(), Mode.selected(world())) if world() != null else {}


func refresh() -> void:
	_w = world()
	_f = Program.athlete(_w) if _w != null else null
	if _f == null or _f.retired:
		return
	_side = UILayout.side_by_side()
	screen_title = "Aulas" if _tab == "staff" else "Escritório"
	UIManager.refresh_chrome()
	for box: VBoxContainer in [_left, _list, _foot]:
		for c: Node in box.get_children():
			box.remove_child(c)
			c.queue_free()
	_rows = []
	_scroll.scroll_vertical = 0
	if _tab == "staff":
		_fill_school()
	else:
		_fill_agenda()
	_arrange()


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


func _pair(list: Array) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override(&"separation", 8)
	for c: Control in list:
		c.size_flags_horizontal = SIZE_EXPAND_FILL
		h.add_child(c)
	return h


func _big() -> int:
	return (78 if size.y > 640.0 else 54) if _side else 54


# --- Dinheiro e agenda --------------------------------------------------------------------------

func _fill_agenda() -> void:
	_plate.bare_text(I18n.t("Fundo de treino"), Fmt.money(_w.user_team().balance), _purse(), _big())
	var b := Camp.bout_of(_w, _f)
	var high := clampi(roundi((size.y - 300.0) / 6.4), 54, 82) if _side else 54
	for i in Program.WEEKS:
		var wk := _w.week + i
		var d := GameWorld.date_of(wk)
		var mark := I18n.t("Esta semana") if i == 0 else ""
		var hot := false
		if b != null and b.week == wk:
			mark = I18n.t("Luta contra %s") % _w.fighter(b.other(_f.id)).short_name()
			hot = true
		else:
			for deal: Dictionary in Brands.deals(_w):
				if String(deal.ask) == "presenca" and int(deal.next) == wk:
					mark = I18n.t("Prazo de %s") % String(deal.n)
					hot = not _planned(int(deal.next))
		var row: TapedButton = Agenda.Week.make(str(int(d.day)), Fmt.month(int(d.month)), I18n.t(String(Mode.ACTIVITIES[Program.plan(_w, wk)][0])), mark, hot, high)
		row.focus_entered.connect(_pick_week.bind(i))
		row.pressed.connect(_pick_week.bind(i))
		_left.add_child(row)
		_rows.append(row)
	if AppSettings.only_3d():
		(_rows[0] as Control).name = "PCDefault"
	_fill_choices()
	_foot.add_child(_pair([_action(I18n.t("Patrocínios"), UIManager.push.bind("athlete_brands"), false), _action(I18n.t("Aulas e vídeo"), _change.bind("staff"), false)]))


## O que entra, o que sai e o que ele deve, em frases.
func _purse() -> Array:
	var out: Array = []
	var come := Brands.weekly(_w)
	var go := Money.dues(_w, _f)
	if come > 0.0 or go > 0.0:
		out.append(I18n.t("Por semana entram %s e saem %s.") % [Fmt.money(come), Fmt.money(go)])
	var debt := Money.debt(_w)
	if not debt.is_empty():
		var n := maxi(0, int(debt.due) - _w.week)
		out.append(I18n.t("Devendo %s de %s à academia. A próxima em %s.") % [Fmt.plural(int(debt.n), "parcela", "parcelas"), Fmt.money(Money.part(_w)), Fmt.plural(n, "semana", "semanas")])
	var deal: Dictionary = _f.promo if Promotions.on_roster(_w, _f) else (_f.league if Leagues.signed(_f) else {})
	if int(deal.get("n", 0)) > 0:
		out.append(I18n.t("Contrato com %s: %s.") % [Promotions.top_short() if Promotions.on_roster(_w, _f) else Leagues.name_of(Leagues.org_of(_f)), Fmt.plural(int(deal.n), "luta", "lutas")])
	return out.slice(0, 3)


## Há imprensa marcada até o prazo?
func _planned(until: int) -> bool:
	for wk in range(_w.week, until + 1):
		if Program.plan(_w, wk) == "midia":
			return true
	return false


func _fill_choices() -> void:
	for c: Node in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	var wk := _w.week + _week
	var now := Program.plan(_w, wk)
	var waits := Brands.deals(_w).filter(func(d: Dictionary) -> bool: return String(d.ask) == "presenca").map(func(d: Dictionary) -> String: return String(d.n))
	var high := clampi(roundi((size.y - 230.0) / 5.4), 62, 84) if _side else 62
	for k: String in Program.ACTIVITIES:
		var why := Mode.unavailable(_w, _f, k) if _week == 0 else ""
		var under: String = I18n.t({"livre": "Recupera até 3 de condição", "familia": "A cabeça e a casa agradecem", "midia": "Mais gente conhece você. Gasta 4 de condição",
			"aula": "Uma semana ensinando. Gasta 6 de condição", "fisio": "Recupera até 9 de condição"}[k])
		if k == "midia" and not waits.is_empty():
			under = I18n.t("%s espera por isso") % Pauta.list(waits)
		if why != "":
			under = I18n.t(why)
		var price := {"aula": "+ " + Fmt.money(Mode.seminar(_f)), "fisio": "− " + Fmt.money(180.0)}.get(k, "") as String
		var row: TapedButton = Parts.Mark.make(null, I18n.t(String(Mode.ACTIVITIES[k][0])), under, price, high)
		row.chosen = k == now
		row.set(&"dim", why != "")
		row.pressed.connect(_schedule.bind(wk, k))
		_list.add_child(row)
	_mark()


func _mark() -> void:
	for i in _rows.size():
		var row: TapedButton = _rows[i]
		row.chosen = i == (_week if _tab == "agenda" else _school)
		var held: Control = get_viewport().gui_get_focus_owner() if is_inside_tree() else null
		if row.chosen and AppSettings.only_3d() and held in _rows and held != row:
			row.grab_focus()


func _pick_week(i: int) -> void:
	if _week == i:
		return
	_week = i
	_fill_choices()


func _schedule(week: int, k: String) -> void:
	var why := Mode.unavailable(_w, _f, k) if week == _w.week else ""
	if why != "":
		UIManager.toast(why, UIColors.RED)
		return
	if Program.schedule(_w, week, k):
		Sfx.click()
		_save()


# --- Aulas e vídeo ------------------------------------------------------------------------------

func _fill_school() -> void:
	var team := _w.user_team()
	var active: Dictionary = _w.athlete.get("video", {})
	var mentor := Coach.mentor(team, _f.id)
	if not active.is_empty():
		_plate.bare_text(_w.team(int(active.gym)).name, I18n.t("Estudando %s") % String(active.opp), [I18n.t("Foco em %s. Cada treino rende mais %d%%.") % [I18n.t(String(Fighter.ATTR_NAMES[active.need])).to_lower(), int(active.pct)], I18n.t("%s feitas, faltam %d.") % [Fmt.plural(int(active.n), "sessão", "sessões"), int(active.left)]], _big())
		_foot.add_child(_action(I18n.t("Encerrar análise"), func() -> void:
			UIManager.confirm("Encerrar a análise?", I18n.t("Receba de volta %s pelas aulas restantes.") % Fmt.money(float(active.cost) * int(active.left)), "Encerrar", func() -> void:
				Program.finish_video(_w)
				_save()), false))
		return
	if not mentor.is_empty():
		var d: Dictionary = mentor.lesson
		var facts: Array = [I18n.t("%s, %d de 4 aulas.") % [String(mentor.name), int(d.n)]]
		var pause := Coach.paused(_w, _f)
		if pause != "":
			facts.append(I18n.t("Em pausa: %s") % I18n.t(pause))
		_plate.bare_text(_w.team(int(mentor.gym)).name, I18n.t(String(Fighter.ATTR_NAMES[d.skill])), facts, _big())
		for i in 4:
			var line: TapedButton = Parts.Spot.make(I18n.t("Aula %d") % (i + 1), "", I18n.t("Feita") if i < int(d.n) else (I18n.t("Próxima") if i == int(d.n) else ""), i < int(d.n), 58)
			line.focus_mode = FOCUS_NONE
			line.mouse_filter = MOUSE_FILTER_IGNORE
			_left.add_child(line)
		var extra := Coach.adjustment(mentor)
		_foot.add_child(_action(I18n.t("Voltar à carga normal, recebe %s") % Fmt.money(absf(extra)) if d.hard else I18n.t("Apertar o treino por %s") % Fmt.money(absf(extra)), func() -> void:
			var why := Coach.switch_load(_w, mentor)
			if why != "":
				UIManager.toast(why, UIColors.RED)
			else:
				_save()))
		_foot.add_child(_action(I18n.t("Encerrar ciclo"), func() -> void:
			UIManager.confirm("Encerrar o ciclo?", I18n.t("Receba de volta %s pelas aulas restantes.") % Fmt.money(Coach.refund(mentor)), "Encerrar", func() -> void:
				Program.cancel_course(_w, mentor)
				_save()), false))
		return
	var schools := Program.schools(_w)
	if schools.is_empty():
		_plate.bare_text(I18n.t("Aulas"), I18n.t("Nenhuma turma aberta"), [], _big())
		return
	_school = clampi(_school, 0, schools.size() - 1)
	var high := clampi(roundi((size.y - 300.0) / 4.4), 62, 84) if _side else 62
	for i in schools.size():
		var school: Dictionary = schools[i]
		var gym := _w.team(int(school.gym))
		var row: TapedButton = Parts.Mark.make(null, gym.name, "%s. %s" % [I18n.t(String(DISCIPLINES[school.role])), I18n.t("%s treina lá") % _w.fighter(int(school.example)).short_name()], Fmt.money(Coach.price(school, _intense)), high)
		row.focus_entered.connect(_pick_school.bind(i))
		row.pressed.connect(_pick_school.bind(i))
		_left.add_child(row)
		_rows.append(row)
	if AppSettings.only_3d():
		(_rows[_school] as Control).name = "PCDefault"
	_mark()
	_fill_lessons()


func _pick_school(i: int) -> void:
	if _school == i:
		return
	_school = i
	_mark()
	_fill_lessons()
	_arrange()


## O que se aprende nesta academia: quatro aulas de uma coisa só, ou o vídeo do próximo adversário.
func _fill_lessons() -> void:
	for box: VBoxContainer in [_list, _foot]:
		for c: Node in box.get_children():
			box.remove_child(c)
			c.queue_free()
	var school: Dictionary = Program.schools(_w)[_school]
	var gym := _w.team(int(school.gym))
	var bonus := Coach.bonus(_w.user_team(), school, _intense)
	_plate.bare_text("%s, %s" % [I18n.t(String(DISCIPLINES[school.role])), gym.city], gym.name, [I18n.t("Quatro aulas rendem mais %d%% de progresso. Custam %s.") % [bonus, Fmt.money(Coach.price(school, _intense))]], _big())
	var open := 0
	for k: String in Coach.SKILLS[school.role]:
		var can := Coach.can_gain(_f, k)
		open += int(can)
		var row: TapedButton = Parts.Spot.make(I18n.t(String(Fighter.ATTR_NAMES[k])), "" if can else I18n.t("No limite"), str(roundi(_f.a(k))), false, 54 if _side else 50)
		row.disabled = not can
		row.pressed.connect(_join.bind(school, k))
		_list.add_child(row)
	var video := Program.workshop(_w, school)
	if not video.is_empty():
		_list.add_child(UIKit.gap(10))
		var v: TapedButton = Parts.Mark.make(null, I18n.t("Estudar %s em vídeo") % String(video.opp), I18n.t("Cada treino rende mais %d%% nesta luta") % int(video.pct), Fmt.money(float(video.cost) * int(video.left)), 66)
		v.pressed.connect(_video.bind(school, video))
		_list.add_child(v)
	if open > 0:
		_foot.add_child(_action(I18n.t("Carga normal") if _intense else I18n.t("Treino mais pesado"), func() -> void:
			_intense = not _intense
			refresh(), false))


func _video(school: Dictionary, d: Dictionary) -> void:
	UIManager.confirm(I18n.t("Estudar %s?") % String(d.opp), I18n.t("%s por %s. O que não usar volta para o fundo.") % [Fmt.plural(int(d.left), "sessão", "sessões"), Fmt.money(float(d.cost) * int(d.left))], "Contratar", func() -> void:
		if Program.hire_video(_w, school):
			_save()
		else:
			UIManager.toast("Falta dinheiro para isso.", UIColors.RED))


func _join(school: Dictionary, k: String) -> void:
	UIManager.confirm(I18n.t("Treinar %s?") % I18n.t(String(Fighter.ATTR_NAMES[k])).to_lower(), I18n.t("Quatro aulas por %s. O que não usar volta para o fundo.") % Fmt.money(Coach.price(school, _intense)), "Contratar", func() -> void:
		var why := Program.enroll(_w, school, k, _intense)
		if why != "":
			UIManager.toast(why, UIColors.RED)
		else:
			_save())


# --- Onde fica cada coisa -----------------------------------------------------------------------

func _arrange() -> void:
	if _f == null or size.x < 200.0 or size.y < 200.0:
		return
	var foot_h := _foot.get_combined_minimum_size().y
	var left_h := _left.get_combined_minimum_size().y
	if _side:
		var edge := 28.0 if size.y > 640.0 else 18.0
		var half := roundf(size.x * 0.50)
		var room := half - edge - 26.0
		var low := _plate.fit(room)
		_plate.position = Vector2(edge + 6.0, edge)
		_plate.size = Vector2(room, low)
		_left.position = Vector2(edge + 6.0, maxf(edge + low + 14.0, size.y - edge - left_h))
		_left.size = Vector2(room, left_h)
		var x := half + edge
		var w := size.x - x - edge - 8.0
		_foot.position = Vector2(x, size.y - foot_h - edge)
		_foot.size = Vector2(w, foot_h)
		_scroll.position = Vector2(x - 14.0, edge - 4.0)
		_scroll.size = Vector2(w + 28.0, size.y - foot_h - edge * 2.0 - 4.0)
	else:
		var side := float(UITokens.GUTTER)
		var w := size.x - side * 2.0
		var low := _plate.fit(w)
		_plate.position = Vector2(side, 14.0)
		_plate.size = Vector2(w, low)
		_left.position = Vector2(side, low + 26.0)
		_left.size = Vector2(w, left_h)
		_foot.position = Vector2(side, size.y - foot_h - 18.0)
		_foot.size = Vector2(w, foot_h)
		var y := low + left_h + 42.0
		_scroll.position = Vector2(side - 14.0, y)
		_scroll.size = Vector2(w + 28.0, maxf(60.0, size.y - foot_h - 30.0 - y))
