extends BaseScreen
## O quadro do técnico. De segunda a sábado, duas sessões por dia, e o domingo de folga. Mexer numa fita mostra na hora
## onde a forma cai na noite da luta, o que o corpo ganha e o que a balança faz. Quem não mexe segue o que ele escreveu.
const Turns := preload("res://scripts/systems/athlete_turns.gd")
const Mode := preload("res://scripts/systems/athlete_career.gd")
const Turn := preload("res://scripts/ui/athlete_week.gd")
const Rt := preload("res://scripts/systems/athlete_camp.gd")
const Day := preload("res://scripts/systems/gym_day.gd")
const Parts := preload("res://scripts/ui/camp/camp_parts.gd")
const Phone := preload("res://scripts/ui/phone/phone_parts.gd")
const Corner := preload("res://scripts/systems/athlete_corner.gd")
const Promo := preload("res://scripts/systems/athlete_promo.gd")
const Crew := preload("res://scripts/systems/athlete_crew.gd")
const Am := preload("res://scripts/systems/amateur_circuit.gd")
const SUNDAY := 6
const LONG_DAYS := ["Segunda", "Terça", "Quarta", "Quinta", "Sexta", "Sábado", "Domingo"]

var _w: GameWorld
var _f: Fighter
var _bout: Bout
var _opp: Fighter
## Inscrição no circuito amador, quando é para ela que ele treina.
var _cup: Dictionary = {}
var _wide := false
## [dia, turno] da fita aberta; dia -1 = nenhuma.
var _pick := Vector2i(-1, 0)
var _cells: Array = []
var _free: Parts.Strip
var _arc: Parts.Arc
var _bars := {}
var _scale: Parts.Scale
var _note_box: VBoxContainer
var _tray: VBoxContainer
var _low: Control


func _init() -> void:
	super()
	screen_title = "Camp"


func editor_back() -> bool:
	if _pick.x >= 0:
		_close_pick()
		return true
	return false


func key() -> Dictionary:
	return Turn.key(world(), Mode.selected(world())) if world() != null else {}


func refresh() -> void:
	_w = world()
	_f = Mode.selected(_w) if _w != null else null
	if _f == null:
		return
	_bout = Rt.bout(_w, _f)
	_opp = Rt.rival(_w, _f, _bout)
	_cup = Am.entry(_w) if _bout != null and _bout.id < 0 else {}
	Rt.plan(_w, _f)
	_wide = HubKit.wide()
	max_content_width = 1500.0 if _wide else 760.0
	var c := reset()
	_cells = []
	_bars = {}
	_arc = null
	_scale = null
	_tray = null
	_low = null
	if _f.retired:
		c.add_child(PosterLabel.make(I18n.t("A carreira terminou"), 64))
		return
	c.add_theme_constant_override(&"separation", 18)
	if _wide:
		var row := UIKit.hbox(38)
		c.add_child(row)
		var a := UIKit.vbox(14)
		var b := UIKit.vbox(16)
		for it: VBoxContainer in [a, b]:
			it.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(it)
		b.size_flags_stretch_ratio = 1.72
		a.add_child(_head())
		a.add_child(_coach())
		if _bout != null:
			a.add_child(_form())
		a.add_child(_lines())
		b.add_child(_board())
		_tray = UIKit.vbox(10)
		_tray.visible = false
		b.add_child(_tray)
		_low = UIKit.hbox(34)
		b.add_child(_low)
		var left := UIKit.vbox(14)
		var right := UIKit.vbox(14)
		for col: VBoxContainer in [left, right]:
			col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_low.add_child(col)
		left.add_child(_body())
		left.add_child(_weight())
		right.add_child(_sparring())
	else:
		c.add_child(_head())
		c.add_child(_coach())
		if _bout != null:
			c.add_child(_form())
		c.add_child(_board())
		c.add_child(_body())
		c.add_child(_weight())
		c.add_child(_sparring())
		c.add_child(_lines())
	_feed()
	if _pick.x >= 0:
		_open_pick(_pick.x, _pick.y)


# --- As partes ---------------------------------------------------------------------------------

func _head() -> Control:
	var row := UIKit.hbox(14)
	var v := UIKit.vbox(0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(v)
	var left := _bout.week - _w.week if _bout != null else -1
	var words := I18n.t("Sem luta")
	if left == 0:
		var night := _w.event(_bout.event_id) if _cup.is_empty() else null
		words = night.name.get_slice(":", 0) if night != null else I18n.t("Semana da luta")
	elif left == 1:
		words = I18n.t("1 semana")
	elif left > 1:
		words = I18n.t("%d semanas") % left
	v.add_child(PosterLabel.make(words, 72 if _wide else 82))
	if not _cup.is_empty():
		v.add_child(ProgrammeLine.make(Am.title(_cup), _opp.short_name() if _opp != null else I18n.t("%d atletas") % int(Am.KINDS[String(_cup.k)].n), UIManager.push.bind("amateur")))
		if _opp != null:
			row.add_child(FightKit.cutout(_w, _opp, 128 if _wide else 138, true, 1.06))
	elif _opp != null:
		v.add_child(ProgrammeLine.make(I18n.t("Contra %s") % _opp.short_name(), _opp.record_text(), UIManager.push.bind("fighter", {"id": _opp.id})))
		row.add_child(FightKit.cutout(_w, _opp, 128 if _wide else 138, true, 1.06))
	return row


func _coach() -> Control:
	_note_box = UIKit.vbox(0)
	return _note_box


func _form() -> Control:
	_arc = Parts.Arc.new()
	_arc.custom_minimum_size.y = clampf(UILayout.viewport.y * 0.36, 170.0, 250.0) if _wide else 218.0
	_arc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return _arc


func _board() -> Control:
	var v := UIKit.vbox(6)
	var mine := bool(Rt.state(_w, _f).get("mine", false))
	v.add_child(_title(I18n.t(String(Rt.PHASES[Rt.phase(_w, _f)])), I18n.t("Quadro do técnico") if mine else "", func() -> void:
		_pick.x = -1
		Rt.reset_plan(_w, _f)
		_save()))
	var rows := Rt.plan(_w, _f)
	var gone := Rt.lost(_w, _f)
	var tall := roundi(clampf(UILayout.viewport.y * 0.112, 50.0, 78.0)) if _wide else 60
	var fight := _bout != null and _bout.week == _w.week and _cup.is_empty()
	# O campeonato amador ocupa os últimos dias da semana, um por rodada do regulamento.
	var opens := 7
	if not _cup.is_empty() and _bout.week == _w.week:
		opens = [5, 5, 4, 3][clampi(Am.days(_cup) - 1, 0, 3)]
	var grid := BoxContainer.new()
	grid.vertical = not _wide
	grid.add_theme_constant_override(&"separation", 8 if _wide else 6)
	v.add_child(grid)
	var eve := Promo.day_of(_w, _bout, "pesagem")
	for d in 7:
		var box := BoxContainer.new()
		box.vertical = _wide
		box.add_theme_constant_override(&"separation", 5 if _wide else 8)
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(box)
		var day := UIKit.label(I18n.t("Dom") if d == SUNDAY else I18n.t(String(Rt.DAYS[d])), "Small")
		day.add_theme_font_override(&"font", Fonts.cut(760.0, 92.0))
		day.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		if not _wide:
			day.custom_minimum_size.x = 52
			day.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			day.size_flags_vertical = Control.SIZE_FILL
		box.add_child(day)
		if d >= opens and (d < SUNDAY or Am.days(_cup) > 1):
			var day_of := Parts.Strip.make("off", 0.0, _to_cup)
			day_of.words = I18n.t("Campeonato")
			day_of.accessibility_name = day_of.words
			day_of.off = false
			day_of.load_ = 8.0
			day_of.chosen = d == opens and Am.today(_w)
			day_of.custom_minimum_size.y = tall * 2 + 5 if _wide else tall
			if not day_of.chosen:
				day_of.focus_mode = Control.FOCUS_NONE
				day_of.mouse_filter = Control.MOUSE_FILTER_IGNORE
			box.add_child(day_of)
			if d < SUNDAY:
				_cells.append([])
			continue
		if fight and d >= eve and d < SUNDAY:
			# Sexta tem a balança e sábado tem a luta (segunda e terça no Contender Series): não há treino para trocar.
			var steps: Array = Promo.road(_w, _f, _bout).filter(func(k: String) -> bool: return Promo.day_of(_w, _bout, k) == d) if d == eve else (["luta"] if d == eve + 1 else [])
			for k: String in steps:
				var one := _errand(k)
				one.custom_minimum_size.y = (tall * 2 + 5 - 5 * (steps.size() - 1)) / float(steps.size()) if _wide else float(tall)
				box.add_child(one)
			_cells.append([])
			continue
		if d == SUNDAY:
			_free = Parts.Strip.make("off", 0.0, _open_pick.bind(SUNDAY, 0))
			_free.custom_minimum_size.y = tall * 2 + 5 if _wide else tall
			_dress_sunday(_free, String(_w.athlete.get("activity", "livre")))
			box.add_child(_free)
			continue
		var pair: Array = []
		for i in 2:
			var kind := String(rows[d][i])
			var s := Parts.Strip.make(kind, Rt.load_of(Rt.state(_w, _f), kind), _open_pick.bind(d, i))
			s.custom_minimum_size.y = tall
			s.lost = gone.has([d, i])
			s.accessibility_description = I18n.t(LONG_DAYS[d])
			box.add_child(s)
			pair.append(s)
		if fight:
			for k: String in Promo.road(_w, _f, _bout):
				if Promo.day_of(_w, _bout, k) == d:
					var one := _errand(k)
					one.custom_minimum_size.y = tall
					box.add_child(one)
		_cells.append(pair)
	_marks()
	return v


func _to_cup() -> void:
	Turn.to_hall(_w, _f)


## Compromisso da semana da luta: vermelho é o de agora, papel é o que vem e o visto é o que já foi.
func _errand(k: String) -> Parts.Strip:
	var log := Promo.did(_w, _bout)
	var now := Promo.next(_w, _f)
	var s := Parts.Strip.make("off", 0.0, Turn.to_night.bind(_w, _f))
	s.words = I18n.t("Luta") if k == "luta" else Promo.name_of(k)
	s.accessibility_name = s.words
	s.off = false
	s.load_ = 6.0
	s.chosen = k == now or k == "luta" and now == ""
	if log.has(k):
		s.done = clampf(float(log[k].s), 0.0, 1.0)
	if not s.chosen:
		s.focus_mode = Control.FOCUS_NONE
		s.mouse_filter = Control.MOUSE_FILTER_IGNORE
		s.modulate.a = 0.55 if log.has(k) else 1.0
	return s


## Título em letra de cartaz com a ação na outra ponta.
func _title(words: String, action: String, go: Callable, px := 0) -> Control:
	var row := UIKit.hbox(12)
	var l := PosterLabel.make(words, px if px > 0 else (36 if _wide else 42), Color(0, 0, 0, 0), 104.0)
	row.add_child(l)
	if action != "":
		var b := ProgrammeLine.say(action, "", go)
		b.size_flags_horizontal = Control.SIZE_SHRINK_END
		b.custom_minimum_size = Vector2(Fonts.cut(660.0, 94.0).get_string_size(action, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x + 8.0, 42 if _wide else 52)
		row.add_child(b)
	return row


## O visto entra na primeira fita do tipo que ele fez na academia.
func _marks() -> void:
	var play: Dictionary = Rt.state(_w, _f).get("play", {})
	var rows := Rt.plan(_w, _f)
	for kind: String in play:
		for d in rows.size():
			var i: int = (rows[d] as Array).find(kind)
			if i >= 0 and i < (_cells[d] as Array).size():
				_cells[d][i].done = float(play[kind])
				_cells[d][i].queue_redraw()
				break


func _dress_sunday(s: Parts.Strip, key: String) -> void:
	s.words = I18n.t(String(Mode.ACTIVITIES[key][0]))
	s.off = key == "livre"
	s.load_ = 2.2 if key != "livre" else 0.0
	s.accessibility_name = I18n.t("Domingo") + ", " + s.words
	s.queue_redraw()


func _body() -> Control:
	var v := UIKit.vbox(3 if _wide else 2)
	for g: Array in Rt.GAUGES + [["atl", "Cansaço"]]:
		if g[0] == "read" and _opp == null:
			continue
		var bar := Parts.Gauge.make(I18n.t(String(g[1])))
		if g[0] == "atl":
			bar.limit = _tired(1.22)
		_bars[g[0]] = bar
		v.add_child(bar)
	return v


func _weight() -> Control:
	var v := UIKit.vbox(8)
	_scale = Parts.Scale.new()
	v.add_child(_scale)
	var names: Array = []
	for d: Array in Rt.DIETS:
		names.append(I18n.t(String(d[0])))
	v.add_child(_choice(I18n.t("Dieta"), names, Rt.diet(_w, _f), func(i: int) -> void:
		Rt.set_diet(_w, _f, i)
		_save()))
	return v


func _sparring() -> Control:
	var v := UIKit.vbox(10)
	var names: Array = []
	for h: Array in Rt.HITS:
		names.append(I18n.t(String(h[0])))
	if _opp != null:
		var sc := ScrollContainer.new()
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
		sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var strip := UIKit.hbox(8)
		sc.add_child(strip)
		v.add_child(sc)
		var mine := Rt.partner(_w, _f)
		for r: Dictionary in Rt.partners(_w, _f):
			var m: Fighter = r.f
			var tile := Parts.Mate.make(FightKit.cutout(_w, m, 132 if _wide else 150, false, 1.06), m.short_name(), Rt.likeness_word(float(r.fit)), Fmt.money(float(r.cost)) if float(r.cost) > 0.0 else "", func() -> void:
				Rt.set_partner(_w, _f, m.id, float(r.cost) > 0.0)
				_save())
			tile.chosen = mine != null and mine.id == m.id
			strip.add_child(tile)
	v.add_child(_choice(I18n.t("Sparring"), names, int(Rt.state(_w, _f).hit), func(i: int) -> void:
		Rt.state(_w, _f)["hit"] = i
		Rt.sync(_w, _f)
		_save()))
	if _bout == null:
		var keys := Development.FOCUS.keys()
		var at := keys.find(String(_f.training.get("focus", "equilibrado")))
		v.add_child(_choice(I18n.t("Foco"), keys.map(func(k: String) -> String:
			return I18n.t({"equilibrado": "Geral", "wrestling": "Queda", "jiujitsu": "Chão"}.get(k, String(Development.FOCUS[k].name)))), at, func(i: int) -> void:
			_f.training["focus"] = keys[i]
			if not bool(Rt.state(_w, _f).get("mine", false)):
				Rt.reset_plan(_w, _f)
			_save()))
	return v


## O nome e as fitas lado a lado; a valendo fica colada.
func _choice(title: String, names: Array, at: int, go: Callable) -> Control:
	var row := UIKit.hbox(6)
	var l := UIKit.label(title, "Small")
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.custom_minimum_size.x = 74 if _wide else 88
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(l)
	for i in names.size():
		var s := Parts.Strip.make("off", 0.0, go.bind(i))
		s.words = String(names[i])
		s.accessibility_name = title + ", " + s.words
		s.off = false
		s.custom_minimum_size.y = 42 if _wide else 54
		s.chosen = i == at
		row.add_child(s)
	return row


func _lines() -> Control:
	var v := UIKit.vbox(0)
	if Am.on(_w):
		v.add_child(ProgrammeLine.make(I18n.t("Circuito amador"), "", UIManager.push.bind("amateur")))
	if _bout != null and _cup.is_empty() and _bout.week > _w.week:
		var response := Corner.selected(_f, _bout)
		v.add_child(ProgrammeLine.make(I18n.t("Plano do primeiro round"), I18n.t("Escolher") if response == "" else I18n.t(String(Corner.RESPONSES[response].name)), _study))
		var c := Camp.ensure(_w, _f)
		if not c.is_empty():
			v.add_child(ProgrammeLine.make(I18n.t("Onde treinar"), I18n.t(Camp.place_name(Camp.place_of(c))), _choose_place.bind(c)))
	var asked := Crew.waits(_w, _f)
	if asked in ["anuncio", "bastidores"]:
		v.add_child(ProgrammeLine.make(Promo.name_of(asked), "", Turn.to_step.bind(_w, _f, asked) if asked == "anuncio" else UIManager.push.bind("athlete_offers", {"who": -3})))
	var gym := Day.left(_w, _f)
	if not _from_gym() and not AppSettings.no_rigs:
		v.add_child(ProgrammeLine.make(I18n.t("Ir para a academia"), Fmt.plural(gym, "treino", "treinos") if gym > 0 else "", UIManager.push.bind("place", {"id": "academia"})))
	if Day.blocked(_w, _f, "sparring") == "":
		v.add_child(ProgrammeLine.make(I18n.t("Fazer sparring"), "", UIManager.push.bind("athlete_spar")))
	if _bout != null and _cup.is_empty() and Turns.pull_block(_w, _f) == "":
		v.add_child(ProgrammeLine.make(I18n.t("Sair da luta"), "", UIManager.push.bind("athlete_turn", {"parte": "sair"})))
	v.add_child(ProgrammeLine.make(I18n.t("Equipe, aulas e academia"), "", UIManager.push.bind("athlete_office", {"tab": "staff"})))
	return v


func _from_gym() -> bool:
	return UIManager.stack.any(func(s: BaseScreen) -> bool: return s.screen_name == "place")


# --- Números que se mexem ----------------------------------------------------------------------

## Atualiza a curva, as barras e a balança. `now` é um quadro de experiência.
func _feed(now: Array = []) -> void:
	var s := Rt.state(_w, _f)
	var next := Rt.after(_w, _f, now)
	for k: String in _bars:
		if k == "atl":
			(_bars[k] as Parts.Gauge).put(_tired(Rt.strain(s)), _tired(Rt.strain(next)))
		else:
			(_bars[k] as Parts.Gauge).put(float(s[k]), float(next[k]))
	if _scale != null:
		var aim := Rt.target(_w, _f, _w.week)
		_scale.put(float(s.kg), Rt.limit(_w, _f), WeightPlan.walk_kg(_f), aim if _bout != null else Rt.limit(_w, _f) * 1.2)
	if _arc != null:
		var past: PackedFloat32Array = []
		for r: Dictionary in s.log:
			past.append(float(r.form))
		if past.is_empty():
			past.append(Rt.form(_w, _f, s))
		var ahead: PackedFloat32Array = []
		var word := ""
		for r: Dictionary in Rt.forecast(_w, _f, now):
			ahead.append(float(r.form))
			word = Rt.arrival(_w, _f, r.s)
		_arc.put(past, ahead, word, _bout.week - _w.week)
	if now.is_empty():
		_say(Rt.eye(_w, _f))


## O cansaço na régua das outras barras: 1,0 (treino normal) fica perto do meio.
static func _tired(v: float) -> float:
	return clampf((v - 0.2) / 1.5, 0.0, 1.0) * 100.0


func _say(words: String) -> void:
	UIKit.clear(_note_box)
	_note_box.add_child(Phone.Note.make(words, false, true))


# --- Trocar uma sessão -------------------------------------------------------------------------

func _open_pick(day: int, slot: int) -> void:
	var keep := _pick == Vector2i(day, slot) and _tray != null and _tray.visible
	_pick = Vector2i(day, slot)
	for d in _cells.size():
		for i in (_cells[d] as Array).size():
			_cells[d][i].chosen = d == day and i == slot
	_free.chosen = day == SUNDAY
	if keep:
		return
	var host: Container
	if _wide:
		host = _tray
		UIKit.clear(_tray)
		_low.visible = false
		_tray.visible = true
	else:
		UIKit.clear(_footer_box)
		host = _footer_box
		_footer_node.visible = true
	host.add_child(_title(I18n.t(LONG_DAYS[day]), I18n.t("Fechar"), _close_pick, 30 if _wide else 36))
	var grid := GridContainer.new()
	grid.columns = 4 if _wide else 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override(&"h_separation", 8)
	grid.add_theme_constant_override(&"v_separation", 6)
	host.add_child(grid)
	var first: Control = null
	if day == SUNDAY:
		for key: String in Mode.ACTIVITIES:
			var s := Parts.Strip.make("off", 0.0, _take_sunday.bind(key))
			_dress_sunday(s, key)
			s.off = false
			s.custom_minimum_size.y = 50 if _wide else 58
			s.chosen = key == String(_w.athlete.get("activity", "livre"))
			s.modulate.a = 1.0 if Mode.unavailable(_w, _f, key) == "" else 0.45
			if s.chosen:
				first = s
			grid.add_child(s)
	else:
		var is_ := String(Rt.plan(_w, _f)[day][slot])
		for kind: String in Rt.ORDER:
			var s := Parts.Strip.make(kind, Rt.load_of(Rt.state(_w, _f), kind), _take.bind(kind))
			s.custom_minimum_size.y = 50 if _wide else 58
			s.chosen = kind == is_
			s.modulate.a = 1.0 if Rt.block(_w, _f, kind, day) == "" or kind == is_ else 0.45
			for sig: Signal in [s.mouse_entered, s.focus_entered]:
				sig.connect(_try.bind(kind))
			s.mouse_exited.connect(_try.bind(""))
			if s.chosen:
				first = s
			grid.add_child(s)
		var station := _station(is_)
		if station != "" and not _from_gym():
			host.add_child(ProgrammeLine.make(I18n.t("Fazer agora na academia"), I18n.t(String(Day.STATIONS[station].name)), UIManager.push.bind("place", {"id": "academia", "go": station})))
	if first != null:
		first.grab_focus.call_deferred()


## O aparelho livre que vale por esta sessão ("" quando não há, ou quando a semana já acabou para ele).
func _station(kind: String) -> String:
	for id: String in Rt.SESSIONS[kind].gym:
		if Day.STATIONS.has(id) and Day.blocked(_w, _f, id) == "" and not Day.done_this_week(_w, id) and id != "sparring":
			return id
	return ""


func _with(kind: String) -> Array:
	var rows := Rt.plan(_w, _f).duplicate(true)
	rows[_pick.x][_pick.y] = kind
	return rows


func _try(kind: String) -> void:
	if _pick.x < 0 or _pick.x == SUNDAY:
		return
	_feed(_with(kind) if kind != "" and Rt.block(_w, _f, kind, _pick.x) == "" else [])


func _take(kind: String) -> void:
	var no := Rt.block(_w, _f, kind, _pick.x)
	if no != "":
		UIManager.toast(no, UIColors.ORANGE)
		return
	Rt.set_session(_w, _f, _pick.x, _pick.y, kind)
	_back_to(_pick)


func _take_sunday(key: String) -> void:
	var no := Mode.unavailable(_w, _f, key)
	if no != "":
		UIManager.toast(no, UIColors.ORANGE)
		return
	_w.athlete["activity"] = key
	_back_to(_pick)


func _close_pick() -> void:
	_back_to(_pick, false)


## Fecha a escolha e devolve o foco à fita mexida.
func _back_to(at: Vector2i, save := true) -> void:
	_pick.x = -1
	if save:
		GameManager.save_now()
	refresh()
	var cell: Control = _free if at.x == SUNDAY else (_cells[at.x][at.y] if at.x >= 0 and at.x < _cells.size() and at.y < (_cells[at.x] as Array).size() else null)
	if cell != null:
		cell.grab_focus()


func _save() -> void:
	GameManager.save_now()
	refresh()


# --- As folhas ---------------------------------------------------------------------------------

func _study() -> void:
	var b := _bout
	var opp := _opp
	var v := UIKit.vbox(UITokens.S2)
	var report := Corner.report(_w, _f, opp)
	v.add_child(UIKit.section_header(I18n.t("Abertura contra %s") % opp.short_name()))
	if report.n > 0:
		v.add_child(UIKit.kv(I18n.t("Golpes significativos"), "%d / %d" % [report.landed, report.attempts]))
		v.add_child(UIKit.kv(I18n.t("Quedas"), "%d / %d" % [report.td, report.shots]))
		v.add_child(UIKit.kv(I18n.t("Tentativas de finalização"), str(report.sub)))
	if not report.loss.is_empty():
		v.add_child(UIKit.label(report.loss, "Small", true))
	var keys := Corner.RESPONSES.keys()
	keys.erase(report.focus)
	keys.push_front(report.focus)
	for key: String in keys:
		var option: Dictionary = Corner.RESPONSES[key]
		var line := ProgrammeLine.say(I18n.t(option.name), I18n.t("Sugestão") if key == report.focus else "", func() -> void:
			UIManager.close_modal()
			if Corner.rehearse(_w, b, opp, key):
				_save(), I18n.t(option.hint))
		line.chosen = Corner.selected(_f, b) == key
		v.add_child(line)
	UIManager.show_modal(v, true)


func _choose_place(c: Dictionary) -> void:
	var v := UIKit.vbox(UITokens.S2)
	v.add_child(UIKit.section_header(I18n.t("Onde treinar")))
	for key: String in Camp.PLACE_ORDER:
		var place: Dictionary = Camp.PLACES[key]
		var cost := Camp.away_cost(_w, _f, key)
		var line := ProgrammeLine.say(I18n.t(String(place.name)), I18n.t("%s por semana") % Fmt.money(cost) if cost > 0.0 else I18n.t("De graça"), func() -> void:
			UIManager.close_modal()
			c["place"] = key
			_save(), I18n.t(String(place.help)))
		line.chosen = key == Camp.place_of(c)
		v.add_child(line)
	UIManager.show_modal(v, true)
