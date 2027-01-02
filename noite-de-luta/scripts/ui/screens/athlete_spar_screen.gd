extends BaseScreen
## O sparring da carreira: o cartaz dos dois, os treinos de hoje e a fita que leva ao octógono. Entre um parceiro e outro da
## fila é aqui que se vê quem entra; no fim, o que ficou do treino.
const Mode := preload("res://scripts/systems/athlete_career.gd")
const Spar := preload("res://scripts/systems/athlete_sparring.gd")
const Day := preload("res://scripts/systems/gym_day.gd")
const Rt := preload("res://scripts/systems/athlete_camp.gd")
const Arms := preload("res://scripts/systems/athlete_arsenal.gd")
const Crew := preload("res://scripts/systems/athlete_crew.gd")
const Art := preload("res://scripts/ui/brand/competition_art.gd")
const Plate := preload("res://scripts/ui/career/move_parts.gd").Plate
const Quiet := preload("res://scripts/ui/career/move_parts.gd").Quiet
const Mark := preload("res://scripts/ui/career/brand_parts.gd").Mark
const Go := preload("res://scripts/ui/create/sheet_parts.gd").Go
const Unit := preload("res://scripts/ui/create/sheet_size.gd")

var _w: GameWorld
var _f: Fighter
## "escolha", "fila" (quem entra agora) ou "nota".
var _mode := "escolha"
var _at := 0
var _jobs: Array = []
var _mates: Array = []
var _mate := 0
var _rows: Array = []
var _photo: Control
var _pair := ""
var _plate := Plate.new()
var _list := VBoxContainer.new()
var _scroll := ScrollContainer.new()
var _foot := VBoxContainer.new()
var _side := false
## O treino em andamento: quem já entrou, o resumo de cada um e a fila.
var _job := ""
var _faced: Array = []
var _all: Array = []
var _line: Array = []
var _level := 2
var _got := {}


func setup(p: Dictionary) -> void:
	super.setup(p)
	intro_enabled = false
	fit_content = false
	(get_node("Body") as Control).visible = false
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
	# No meio da fila, voltar é sair do tatame: o que ele fez conta.
	if _mode == "fila":
		_end()
		return true
	return false


func on_show() -> void:
	super.on_show()
	refresh()


func refresh() -> void:
	_w = world()
	_f = Mode.selected(_w) if _w != null else null
	if _f == null:
		return
	_side = UILayout.side_by_side()
	if screen_title != I18n.t("Sparring"):
		screen_title = I18n.t("Sparring")
		UIManager.refresh_chrome()
	if _mode == "escolha":
		_jobs = Spar.jobs(_w, _f, String(params.get("go", "")))
		_mates = Spar.mates(_w, _f)
		var own := Rt.partner(_w, _f)
		_mate = maxi(0, _mates.find(own)) if _mates.size() > 0 and _pair == "" else clampi(_mate, 0, maxi(0, _mates.size() - 1))
		# Quem foi chamado na conversa é quem sobe.
		var asked := int(params.get("who", -1))
		if asked >= 0 and _pair == "":
			for i in _mates.size():
				if (_mates[i] as Fighter).id == asked:
					_mate = i
	_lay_rows()
	_show()


func _lay_rows() -> void:
	for c: Node in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	_rows = []
	if _mode != "escolha":
		return
	for i in _jobs.size():
		var k: String = _jobs[i]
		var b: TapedButton = Mark.make(null, Spar.job_name(_w, _f, k), _length(k), _best(k), 72 if _side else 64)
		b.set(&"dim", Spar.blocked(_w, _f, k) != "")
		b.focus_entered.connect(_pick.bind(i))
		b.pressed.connect(_pick.bind(i))
		_list.add_child(b)
		_rows.append(b)
	_at = clampi(_at, 0, maxi(0, _jobs.size() - 1))
	_mark()


func _length(k: String) -> String:
	var job: Dictionary = Spar.JOBS[k]
	if k == "rei":
		return I18n.t("Até perder")
	if k == "fila":
		return I18n.t("5 rounds de 1 minuto")
	return I18n.t("%d rounds de %s") % [int(job.r), Fmt.clock(float(job.s))]


func _best(k: String) -> String:
	if k == "rei" and int(Spar.state(_w).rei) > 0:
		return I18n.t("Recorde: %d") % int(Spar.state(_w).rei)
	return ""


func _mark() -> void:
	for i in _rows.size():
		var b: TapedButton = _rows[i]
		b.chosen = i == _at
		if AppSettings.only_3d():
			b.name = "PCDefault" if i == _at else "Linha%d" % i
	var held: Control = get_viewport().gui_get_focus_owner() if is_inside_tree() and AppSettings.only_3d() else null
	if held in _rows and held != _rows[_at]:
		(_rows[_at] as Control).grab_focus()


func _pick(i: int) -> void:
	if i == _at or i >= _jobs.size() or _mode != "escolha":
		return
	_at = i
	_mark()
	_show()


func _show() -> void:
	for c: Node in _foot.get_children():
		_foot.remove_child(c)
		c.queue_free()
	match _mode:
		"escolha":
			_show_job()
		"fila":
			_show_next()
		"nota":
			_show_note()
	_arrange()


# --- A escolha ------------------------------------------------------------------------------------

func _show_job() -> void:
	if _jobs.is_empty() or _mates.is_empty():
		_poster(null)
		_plate.bare_text("", I18n.t("Ninguém no tatame"), [I18n.t("A academia está vazia nesta semana.")], _big())
		return
	var k: String = _jobs[_at]
	var row: Array = Spar.queue(_w, _f) if k in Spar.QUEUES else [_mates[_mate]]
	var mate: Fighter = row[0]
	_poster(mate)
	var say := I18n.t(String(Spar.JOBS[k].say))
	var facts: Array = [say % mate.short_name() if "%s" in say else say]
	if k == "rei" and int(Spar.state(_w).rei) > 0:
		facts.append(I18n.t("Seu recorde é de %s seguidos.") % Fmt.plural(int(Spar.state(_w).rei), "parceiro", "parceiros"))
	_plate.bare_text("", Spar.job_name(_w, _f, k), facts, _big())
	var why := Spar.blocked(_w, _f, k)
	if why != "":
		_foot.add_child(UIKit.label(why, "Body", true))
		return
	var two := UIKit.hbox(10)
	var force := Spar.hit(_w, _f)
	two.add_child(_action(I18n.t("Mão: %s") % I18n.t(String(Rt.HITS[force][0])), _next_force, false))
	if k not in Spar.QUEUES and _mates.size() > 1:
		two.add_child(_action(I18n.t("Trocar parceiro"), _next_mate, false))
	for c: Control in two.get_children():
		c.size_flags_horizontal = SIZE_EXPAND_FILL
	_foot.add_child(two)
	_foot.add_child(_action(I18n.t("Calçar as luvas"), _start))


func _next_force() -> void:
	Rt.state(_w, _f)["hit"] = (Spar.hit(_w, _f) + 1) % 3
	Rt.sync(_w, _f)
	GameManager.rev += 1
	UIManager.toast(I18n.t(["Mão leve: ninguém cai. Afia menos e não cansa.", "Mão viva: como a maioria treina.", "Guerra: pode haver nocaute, e a cabeça paga."][Spar.hit(_w, _f)]))
	_show()


func _next_mate() -> void:
	_mate = (_mate + 1) % _mates.size()
	_show()


# --- No octógono ------------------------------------------------------------------------------------

func _house() -> Dictionary:
	var t := Day.home(_w)
	var out := {"tier": Day.tier(_w), "name": Day.gym_name(_w), "short": t.short if t != null else "", "c1": t.color1 if t != null else Color("#3B4A5C"), "c2": t.color2 if t != null else Color("#F1F0EC"),
		"seed": t.id if t != null else 1, "wins": int(_f.record.w), "flags": Day.wall_flags(_w, _f)}
	if t != null:
		out["logo"] = GymLogo.texture(t, 256)
	return out


func _start() -> void:
	_job = _jobs[_at]
	_faced = []
	_all = []
	_got = {}
	_level = AppSettings.fight_level
	_line = Spar.queue(_w, _f) if _job in Spar.QUEUES else [_mates[_mate]]
	_enter()


func _mate_now() -> Fighter:
	return _line[_all.size() % _line.size()]


func _enter() -> void:
	var mate := _mate_now()
	_faced.append(mate)
	var turn := _all.size()
	var opts := Spar.round_of(_w, _f, _job, mate, turn, _level, _house(), _back_from)
	UIManager.push("sparring", Training.params(_f, opts.mate_as, opts))


const Training := preload("res://scripts/systems/fight_training.gd")


## O resumo chega antes de esta tela voltar: aqui só se decide o que ela vai mostrar.
func _back_from(r: Dictionary) -> void:
	if float(r.seconds) >= 6.0:
		_all.append(r)
	else:
		_faced.pop_back()
	var fell := bool(r.knockout) and int(r.get("winner", -1)) == 1
	var goes := _job in Spar.QUEUES and bool(r.finished) and not fell and _all.size() < int(Spar.JOBS[_job].len) and (_job == "fila" or Spar.won(r))
	if goes:
		_mode = "fila"
	else:
		_end()


func _end() -> void:
	_got = Spar.close(_w, _f, _job, _faced, _all)
	_mode = "escolha" if _got.is_empty() else "nota"
	if not _got.is_empty():
		_got["crew"] = Crew.filmed(_w, _f, float(_got.score))
		GameManager.rev += 1
		GameManager.save_now()
	if UIManager.current() == self:
		refresh()


func _show_next() -> void:
	var mate := _mate_now()
	_poster(mate)
	var n := _all.size()
	var last: Dictionary = _all.back()
	var facts: Array = [I18n.t("%s descansou. Você não.") % mate.short_name()]
	if _job == "rei":
		facts.push_front(I18n.t("Último round: %s a %s.") % [str(int(last.landed[0])), str(int(last.landed[1]))])
		if n > int(Spar.state(_w).rei) and int(Spar.state(_w).rei) > 0:
			facts.append(I18n.t("Já é o seu recorde."))
	_plate.bare_text("", I18n.t("Ganhou %d") % n if _job == "rei" else I18n.t("Round %d de %d") % [n + 1, int(Spar.JOBS[_job].len)], facts, _big())
	_foot.add_child(_action(I18n.t("Sair do tatame"), _end, false))
	_foot.add_child(_action(I18n.t("Encarar %s") % mate.short_name(), _enter))


# --- O que ficou ------------------------------------------------------------------------------------

func _show_note() -> void:
	_poster(_faced.back() if not _faced.is_empty() else null)
	var facts: Array = []
	if _job == "rei":
		facts.append(I18n.t("Recorde novo. O anterior era %d.") % int(_got.crown) if _got.has("crown") and int(_got.crown) > 0 else (I18n.t("Segurou %s.") % Fmt.plural(int(_got.streak), "parceiro", "parceiros")))
	else:
		for g: Dictionary in _all[0].goals:
			facts.append("%s: %s" % [String(g.t), I18n.t("feito") if bool(g.ok) else I18n.t("faltou, foram %d") % int(g.at)])
	facts.append_array(_got.lines)
	var up: Array = (_got.gains as Array).filter(func(g: Array) -> bool: return float(g[2]) > float(g[1]))
	up.sort_custom(func(a: Array, b: Array) -> bool: return float(a[2]) - float(a[1]) > float(b[2]) - float(b[1]))
	if not up.is_empty():
		facts.append(I18n.t("Evoluiu: %s.") % ", ".join(up.slice(0, 3).map(func(g: Array) -> String: return _skill(String(g[0])))))
	var art: Dictionary = _got.get("arte", {})
	if String(art.get("k", "")) != "":
		facts.append(I18n.t("%s pronto para a luta.") % I18n.t(Arms.label(String(art.k), _f)) if bool(art.get("done", false)) else I18n.t("%s: %d%% aprendido.") % [I18n.t(Arms.label(String(art.k), _f)), roundi(float(art.now))])
	if String(_got.get("crew", "")) != "":
		facts.append(String(_got.crew))
	_plate.bare_text("", I18n.t(Day.verdict(float(_got.score))), facts, _big())
	if _got.has("points"):
		_board()
	var left := Day.left(_w, _f)
	if left > 0:
		_foot.add_child(_action(I18n.t("Treinar mais"), func() -> void:
			_mode = "escolha"
			refresh(), false))
	_foot.add_child(_action(I18n.t("Tirar as luvas"), UIManager.back))


## O quadro da casa: quem segurou o tatame e com quantos pontos.
func _board() -> void:
	for r: Array in Day.board(_w, _f, "sparring"):
		var b: TapedButton = Mark.make(null, "%d  %s" % [int(r[3]), String(r[0])], "", Fmt.thousands(int(r[1])), 46)
		b.chosen = bool(r[2])
		b.focus_mode = FOCUS_NONE
		b.mouse_filter = MOUSE_FILTER_IGNORE
		_list.add_child(b)


func _skill(k: String) -> String:
	var t := I18n.t(String(Fighter.ATTR_NAMES[k]))
	return t if k == "qi" else t.to_lower()


# --- Peças --------------------------------------------------------------------------------------------

func _poster(mate: Fighter) -> void:
	var key := "%d" % (mate.id if mate != null else -1)
	if _photo != null and key == _pair:
		return
	_pair = key
	if _photo != null:
		remove_child(_photo)
		_photo.queue_free()
	if mate != null:
		_photo = FightPoster.of_pair(_w, _f, mate, I18n.t("Sparring"), Day.gym_name(_w), OrgLook.of(Art.ident_of(_w, _f)))
	else:
		_photo = AthletePoster.of_athlete(_w, _f)
	add_child(_photo)
	move_child(_photo, 1)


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


func _big() -> int:
	return (74 if size.y > 640.0 else 50) if _side else 50


func _arrange() -> void:
	if _f == null or _photo == null or size.x < 200.0 or size.y < 200.0:
		return
	var foot_h := _foot.get_combined_minimum_size().y if _foot.get_child_count() > 0 else 0.0
	if _side:
		var edge := 28.0 if size.y > 640.0 else 18.0
		var left := roundf(size.x * 0.52)
		_photo.position = Vector2(edge, edge)
		_photo.size = Vector2(left - edge * 2.0, size.y - edge * 2.0)
		var x := left + edge * 0.5
		var w := size.x - x - edge - 8.0
		var low := _plate.fit(w)
		_plate.position = Vector2(x, edge)
		_plate.size = Vector2(w, low)
		_foot.position = Vector2(x, size.y - foot_h - edge)
		_foot.size = Vector2(w, foot_h)
		_scroll.position = Vector2(x - 14.0, edge + low + 16.0)
		_scroll.size = Vector2(w + 28.0, maxf(60.0, size.y - edge * 2.0 - low - 30.0 - foot_h))
	else:
		var side := float(UITokens.GUTTER)
		var w := size.x - side * 2.0
		var low := _plate.fit(w)
		var rows_h := _list.get_combined_minimum_size().y
		var tall := clampf(size.y - low - foot_h - rows_h - 66.0, 230.0, 560.0)
		_photo.position = Vector2(side, 8)
		_photo.size = Vector2(w, tall)
		_plate.position = Vector2(side, tall + 18.0)
		_plate.size = Vector2(w, low)
		_foot.position = Vector2(side, size.y - foot_h - 18.0)
		_foot.size = Vector2(w, foot_h)
		var y := tall + low + 30.0
		_scroll.position = Vector2(side - 14.0, y)
		_scroll.size = Vector2(w + 28.0, maxf(60.0, size.y - 28.0 - y - foot_h))
