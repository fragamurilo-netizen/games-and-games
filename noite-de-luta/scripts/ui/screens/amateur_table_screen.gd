extends BaseScreen
## O dia de campeonato no quadro da organização: a chave pregada, a ficha do corpo, o recado do técnico e o que dá para
## fazer entre uma luta e outra. É o caminho de quem joga sem bonecos; as regras são as mesmas do ginásio em 3D.
const Mode := preload("res://scripts/systems/athlete_career.gd")
const Am := preload("res://scripts/systems/amateur_circuit.gd")
const Book := preload("res://scripts/systems/amateur_book.gd")
const Day := preload("res://scripts/systems/gym_day.gd")
const Bracket := preload("res://scripts/ui/amateur/bracket_sheet.gd")
const Folio := preload("res://scripts/ui/amateur/folio.gd")
const Table := preload("res://scripts/ui/amateur/table_parts.gd")
const Rival := preload("res://scripts/ui/amateur/rival_card.gd")
const Parts := preload("res://scripts/ui/create/sheet_parts.gd")
const Z := preload("res://scripts/ui/create/sheet_size.gd")
const CORK := preload("res://scripts/ui/amateur/cortica.gdshader")
## Na ordem em que a parede mostra: o corpo, a cabeça, a luta.
const ACTS := ["gelo", "deita", "come", "fisio", "familia", "video", "aquece"]

var _w: GameWorld
var _f: Fighter
var _c: Dictionary = {}
var _cork := ColorRect.new()
var _head := Control.new()
var _back: Control
var _tree: Control
var _body: Table.BodyCard
var _note: Table.Note
var _foe: Table.FoeCard
var _scale: Table.Readout
var _acts: Array = []
var _line := Label.new()
var _go: Parts.Go
var _side: Array = [] ## fitas de papel ao lado da ação principal
var _folio: Folio
var _last := {}
var _back_from_fight := false
var _phase := "" ## fase com que as peças foram montadas
var _weighed := false ## já viu o número da balança desta manhã
var _busy := false


func setup(p: Dictionary) -> void:
	super.setup(p)
	show_top = false
	show_nav = false
	fit_content = false
	intro_enabled = false
	(get_node("Body") as Control).visible = false
	_cork.mouse_filter = MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = CORK
	_cork.material = m
	_cork.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_cork)
	_head.mouse_filter = MOUSE_FILTER_IGNORE
	_head.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_head.draw.connect(_draw_head)
	add_child(_head)
	_line.mouse_filter = MOUSE_FILTER_IGNORE
	_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_line.add_theme_color_override(&"font_color", Color("#F6F3EA"))
	_line.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	add_child(_line)
	resized.connect(_arrange)


func refresh() -> void:
	_w = world()
	_f = Mode.selected(_w) if _w != null else null
	if _f == null or not Am.on(_w):
		return
	_c = Am.open_cup(_w, _f)
	if _c.is_empty():
		_gone.call_deferred()
		return
	Z.k = 1.0 if size.x < size.y else clampf(size.y / 860.0, 0.9, 1.5)
	AudioManager.crowd_start(0.45)
	AudioManager.crowd(0.18)
	if _back_from_fight and _go != null:
		_back_from_fight = false
		_after_fight()
	else:
		_mount()


func on_hide() -> void:
	super.on_hide()
	AudioManager.crowd_stop(0.4)


func _gone() -> void:
	if UIManager.current() == self:
		UIManager.back()


func key() -> Dictionary:
	return {}


# --- Montagem --------------------------------------------------------------------------------

func _mount() -> void:
	var ph := String(_c.phase)
	for n: Node in [_back, _tree, _body, _note, _foe, _scale, _go] + _acts + _side:
		if n != null and is_instance_valid(n):
			n.queue_free()
	_body = null
	_note = null
	_foe = null
	_scale = null
	_acts = []
	_side = []
	if ph != _phase:
		_weighed = false
	_phase = ph
	_back = Parts.Arrow.new()
	_back.accessibility_name = I18n.t("Voltar")
	_back.pressed.connect(_leave)
	add_child(_back)
	var sh := Bracket.new()
	sh.deal(_w, _f, _c)
	if ph == "peso" and int(_c.day) == 0 or ph == "chave":
		sh.blank(I18n.t("Sorteio depois da pesagem") if ph == "peso" else I18n.t("Sorteio"))
	_tree = sh
	add_child(sh)
	if ph == "peso":
		_scale = Table.Readout.new()
		_scale.limit = Am.limit(_f)
		add_child(_scale)
	elif ph == "espera":
		var o := Am.foe(_w, _f)
		if o != null:
			_foe = Table.FoeCard.new()
			_foe.who = o.display_name()
			_foe.line = "%s · %s" % [Am.record_text(o), I18n.t(Styles.short(o.base))]
			_foe.nation = o.nation
			_foe.at = Am.hour(Am.due(_c))
			_foe.accessibility_name = o.display_name()
			_foe.pressed.connect(func() -> void:
				AudioManager.click()
				Rival.open(_w, _f, o.id))
			_foe.show_face(FightKit.cutout(_w, o, 300, false, 1.04))
			add_child(_foe)
	if ph in ["espera", "noite"]:
		_body = Table.BodyCard.new()
		_body.put(Am.bars(_c))
		add_child(_body)
		_note = Table.Note.new()
		add_child(_note)
		for k: String in ACTS:
			if k == "familia" and (_c.fam as Array).is_empty() or k in ["aquece", "video"] and ph == "noite":
				continue
			var a := Table.Act.new()
			a.id = k
			a.words = I18n.t(String(Book.ACTS[k][0]))
			a.accessibility_name = I18n.t(String(Book.ACTS[k][1]))
			a.pressed.connect(_do.bind(k))
			add_child(a)
			_acts.append(a)
	_go = Parts.Go.new()
	_go.pressed.connect(_main)
	add_child(_go)
	if ph == "espera":
		if not AppSettings.no_rigs:
			_slip(I18n.t("Assistir"), _fight.bind("ver"))
		_slip(I18n.t("Ver só o resultado"), _fight.bind("ja"))
	if ph in ["peso", "chave", "espera", "noite"]:
		_slip(I18n.t("Deixar com o técnico"), _rush)
	_sync()
	_arrange()
	if not _finger():
		_go.grab_focus.call_deferred()


func _finger() -> bool:
	return OS.has_feature("mobile") or size.x < size.y


func _slip(words: String, go: Callable) -> void:
	var b := Parts.Slip.new()
	b.words = words
	b.pressed.connect(func() -> void:
		if not _busy:
			AudioManager.click()
			go.call())
	add_child(b)
	_side.append(b)


## Os números que mudam sem remontar a parede.
func _sync() -> void:
	var ph := String(_c.phase)
	var tip := Am.advice(_w, _f) if ph == "espera" else ""
	for a: Table.Act in _acts:
		a.disabled = not Am.can(_w, _f, a.id)
		a.focus_mode = FOCUS_NONE if a.disabled else FOCUS_ALL
		a.tip = a.id == tip
		a.queue_redraw()
	if _note != null:
		_note.who = String(Day.coach(_w).name).get_slice(" ", 0)
		_note.stars = int(_c.stars)
		_note.words = I18n.t(String(Book.GOALS[String(_c.goal)].s)) if ph == "espera" and String(_c.goal) != "" else _says(Book.COACH_NIGHT)
		_note.queue_redraw()
	match ph:
		"peso":
			_go.words = I18n.t("Pular corda de agasalho") if _weighed and Am.heavy(_f, _c) > 0.0 and int(_c.sweat) < 2 else I18n.t("Subir na balança")
		"chave":
			_go.words = I18n.t("Ver o sorteio")
		"espera":
			_go.words = I18n.t("Assistir") if AppSettings.no_rigs else I18n.t("Lutar")
		"noite":
			_go.words = I18n.t("Ir dormir")
		"podio":
			_go.words = I18n.t("Subir no pódio")
		_:
			_go.words = I18n.t("Ir para casa")
	_go.queue_redraw()
	_head.queue_redraw()


## Recado do técnico da lista, sem repetir o que o dia já ouviu.
func _says(rows: Array) -> String:
	var t := I18n.t(String(rows[absi(hash([_w.seed, _c.ev.id, _c.r, _c.day])) % rows.size()]))
	return Pedidos.gender(_f, t).replace("#kg", Fmt.kg(Am.heavy(_f, _c)))


func _tell(words: String) -> void:
	_line.text = words
	if Anim.on():
		_line.modulate.a = 0.0
		_line.create_tween().tween_property(_line, ^"modulate:a", 1.0, 0.2)


# --- Arrumação -------------------------------------------------------------------------------

func _arrange() -> void:
	if _go == null or not is_instance_valid(_go) or _c.is_empty():
		return
	var k := Z.k
	var tall := size.y > size.x
	(_cork.material as ShaderMaterial).set_shader_parameter(&"extent", size)
	_line.add_theme_font_override(&"font", Fonts.cut(650.0, 94.0))
	_line.add_theme_font_size_override(&"font_size", roundi(21 * k))
	_back.size = _back.custom_minimum_size
	_back.position = Vector2(16, 18) * k
	var first := (_c.tree[0] as Array).size()
	if tall:
		var w := size.x - 32.0
		var foot := size.y - 22.0
		var slips := _side.size()
		if slips > 0:
			var one := (w - 12.0 * (slips - 1)) / slips
			foot -= 52.0 * k
			for i in slips:
				_put(_side[i], Rect2(16 + (one + 12) * i, foot, one, 52 * k))
			foot -= 14.0
		foot -= 66.0 * k
		_put(_go, Rect2(16, foot, w, 66 * k))
		foot -= 78.0 * k
		_put(_line, Rect2(24, foot, size.x - 48, 74 * k))
		var y := 104.0 * k
		if not _acts.is_empty():
			var per := 4 if _acts.size() > 5 else _acts.size()
			var rows := ceili(float(_acts.size()) / per)
			var wide := (w - 10.0 * (per - 1)) / per
			var high := 92.0 * k
			foot -= rows * (high + 10.0)
			for i in _acts.size():
				_put(_acts[i], Rect2(16 + (wide + 10) * (i % per), foot + (high + 10) * (i / per), wide, high))
			foot -= 10.0
		var mid := 0.0
		if _body != null:
			mid = clampf((foot - y) * 0.44, 190.0 * k, 320.0 * k)
			foot -= mid
			var half := (w - 14.0) * 0.5
			if _foe != null:
				_put(_foe, Rect2(16, foot, half, mid - 12))
				_put(_body, Rect2(30 + half, foot, half, (mid - 24) * 0.56))
				_put(_note, Rect2(30 + half, foot + (mid - 24) * 0.56 + 14, half, (mid - 24) * 0.44 - 4))
			else:
				_put(_body, Rect2(16, foot, half, mid - 12))
				_put(_note, Rect2(30 + half, foot, half, mid - 12))
			foot -= 14.0
		elif _scale != null:
			mid = clampf((foot - y) * 0.40, 150.0 * k, 260.0 * k)
			foot -= mid
			_put(_scale, Rect2(16, foot, w, mid - 12))
			foot -= 14.0
		var high := minf(Bracket.tall_for(first, w), foot - y)
		_put(_tree, Rect2(16, y + maxf(0.0, (foot - y - high) * 0.5), w, high))
	else:
		var m := 32.0 * k
		var side := clampf(size.x * 0.33, 400.0 * k, 560.0 * k)
		var left := size.x - side - m * 3.0
		var x := size.x - side - m
		var y := 100.0 * k
		var end := size.y - m
		_put(_go, Rect2(x, end - 70 * k, side, 70 * k))
		end -= 84.0 * k
		var slips := _side.size()
		if slips > 0:
			var one := (side - 12.0 * (slips - 1)) / slips
			for i in slips:
				_put(_side[i], Rect2(x + (one + 12) * i, end - 54 * k, one, 54 * k))
			end -= 68.0 * k
		_put(_line, Rect2(x, end - 84 * k, side, 80 * k))
		end -= 96.0 * k
		if _foe != null:
			var high := (end - y) * 0.56
			_put(_foe, Rect2(x, y, side, high))
			_put(_body, Rect2(x, y + high + 16, side * 0.52, end - y - high - 16))
			_put(_note, Rect2(x + side * 0.52 + 16, y + high + 16, side * 0.48 - 16, end - y - high - 20))
		elif _body != null:
			_put(_body, Rect2(x, y, side, (end - y) * 0.46))
			_put(_note, Rect2(x, y + (end - y) * 0.46 + 16, side, (end - y) * 0.40))
		elif _scale != null:
			_put(_scale, Rect2(x, y, side, minf(300 * k, end - y)))
		var base := size.y - m
		if not _acts.is_empty():
			var wide := (left - 12.0 * (_acts.size() - 1)) / _acts.size()
			var high := clampf(wide * 0.86, 84.0 * k, 112.0 * k)
			base -= high
			for i in _acts.size():
				_put(_acts[i], Rect2(m + (wide + 12) * i, base, wide, high))
			base -= 22.0
		_put(_tree, Rect2(m, y, left, base - y))
	_head.queue_redraw()


func _put(c: Control, r: Rect2) -> void:
	c.position = r.position
	c.size = r.size


func _draw_head() -> void:
	if _c.is_empty() or _f == null:
		return
	var k := Z.k
	var x := 88.0 * k
	var wide := size.x - x - 24.0
	var now := Am.hour(Am.clock(_c))
	var f := Fonts.cut(850.0, 96.0)
	var px := roundi(34 * k)
	var w := f.get_string_size(now, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	_head.draw_rect(Rect2(size.x - w - 44 * k, 18 * k, w + 24 * k, 50 * k), Color("#121110"))
	_head.draw_string(f, Vector2(size.x - w - 32 * k, 55 * k), now, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color.WHITE)
	var words := ""
	match String(_c.phase):
		"peso":
			words = I18n.t("Pesagem")
		"chave":
			words = I18n.t("Sorteio")
		"espera":
			words = Am.round_title(_c)
		"noite":
			words = I18n.t("Amanhã, %s") % Am.round_title(_c).to_lower()
		"podio":
			words = I18n.t("Pódio")
		_:
			words = I18n.t("Fim do campeonato")
	var many := Am.days(_c.ev) > 1
	PosterLabel.print_line(_head, Rect2(x, (14 if many else 24) * k, wide - w - 40 * k, 40 * k), words.to_upper(), roundi(38 * k), Color("#F6F3EA"), 100.0)
	if many:
		_head.draw_string(Fonts.cut(650.0, 94.0), Vector2(x, 76 * k), I18n.t(Am.DAYS[mini(int(_c.day), 3)]), HORIZONTAL_ALIGNMENT_LEFT, wide, roundi(21 * k), Color(0.96, 0.95, 0.92, 0.86))


# --- O que se faz ----------------------------------------------------------------------------

func _main() -> void:
	if _busy:
		return
	AudioManager.click()
	match String(_c.phase):
		"peso":
			if _weighed and Am.heavy(_f, _c) > 0.0 and int(_c.sweat) < 2:
				var off := Am.sweat(_w, _f, 0.55)
				_weighed = false
				_scale.verdict = 0
				_scale._shown = ""
				_scale.queue_redraw()
				_tell(I18n.t("Uma hora de corda e agasalho. Saíram %s.") % Fmt.kg(off))
				GameManager.save_now()
				_sync()
			else:
				_weigh()
		"chave":
			_open("sorteio", func() -> void:
				Am.seen_draw(_w)
				GameManager.save_now()
				_mount())
		"espera":
			_fight("ver" if AppSettings.no_rigs else "luta")
		"noite":
			Am.sleep(_w, _f)
			GameManager.save_now()
			_line.text = ""
			_mount()
		_:
			_finish()


func _weigh() -> void:
	_busy = true
	AudioManager.play("batida_10s", -12.0)
	_scale.weigh(float(_c.kg), Am.limit(_f))
	await _scale.landed
	if not is_inside_tree():
		return
	_busy = false
	_weighed = true
	var over := Am.heavy(_f, _c)
	var gone := over > 0.0 and int(_c.sweat) >= 2
	var ok := Am.weigh(_w, _f)
	AudioManager.play("notify_good" if ok else "notify_bad", -6.0)
	GameManager.save_now()
	if ok:
		_tell(I18n.t("Bateu o peso."))
		_go.words = I18n.t("Continuar")
		_busy = true
		await get_tree().create_timer(0.9 if Anim.on() else 0.05).timeout
		_busy = false
		if is_inside_tree():
			_line.text = ""
			_mount()
	elif gone:
		_tell(_says([Book.COACH_MISS]))
		_mount()
	else:
		_tell(_says([Book.COACH_LAST] if int(_c.sweat) > 0 else Book.COACH_HEAVY))
		_sync()


func _do(k: String) -> void:
	if _busy:
		return
	var got := Am.act(_w, _f, k, 0.6)
	if got.is_empty():
		return
	GameManager.save_now()
	AudioManager.play("contato_couro" if k == "aquece" else "passo", -8.0)
	_body.put(Am.bars(_c))
	_tell(String(got.t).replace("#tec", String(Day.coach(_w).name).get_slice(" ", 0)))
	_sync()


func _open(kind: String, done: Callable) -> void:
	_folio = Folio.new()
	add_child(_folio)
	_folio.tree(_w, _f, _c, size, kind, func() -> void:
		_shut()
		done.call())


func _shut() -> void:
	if _folio != null:
		_folio.queue_free()
		_folio = null


func _fight(how: String) -> void:
	if how == "ja":
		_last = Am.quick(_w, _f)
		GameManager.save_now()
		_after_fight()
		return
	var aw := Am.bout_world(_w, _f)
	if aw == null:
		return
	GameManager.flush()
	_last = {}
	_back_from_fight = true
	UIManager.push("fight", {"exhibition": aw, "bout": aw.bouts.keys()[0], "spectator": true, "control": 0 if how == "luta" else -1, "view": AppSettings.fight_view,
		"campaign_walk": false, "portal": 1, "campaign_result": func(done: GameWorld) -> void:
			_last = Am.record(_w, _f, done)
			GameManager.save_now()})


func _after_fight() -> void:
	if _last.is_empty():
		_mount()
		return
	# A caneta escreve o resultado na folha de cima; a parede só muda quando ela sai.
	_open("rodada", func() -> void:
		_mount()
		var won := bool(_last.won)
		var rows: Array = Book.COACH_WIN if won else (Book.COACH_KO if String(_last.m) in ["KO", "TKO"] else Book.COACH_LOSS)
		if String(_c.phase) == "podio":
			rows = Book.PODIUM[int(_c.place)]
		var words := _says(rows)
		if bool(_last.ok):
			words += " " + I18n.t(Book.COACH_STAR)
		_last = {}
		_tell(words))


func _rush() -> void:
	var out := Am.auto(_w, _f)
	GameManager.save_now()
	_line.text = ""
	_mount()
	_outcome(out)


func _finish() -> void:
	var out: Dictionary = Am.finish(_w, _f) if not bool(_c.get("over", false)) else _c.out
	GameManager.save_now()
	if int(_c.get("place", 0)) in [1, 2, 3]:
		AudioManager.react("aplauso", -4.0)
	_outcome(out)


func _outcome(out: Dictionary) -> void:
	if out.is_empty():
		_close()
		return
	_folio = Folio.new()
	add_child(_folio)
	_folio.outcome(_w, _f, _c, out, size, _close)


func _close() -> void:
	Am.close(_w)
	GameManager.rev += 1
	GameManager.save_now()
	_leave()


func _leave() -> void:
	AudioManager.click()
	GameManager.flush()
	UIManager.back()


func editor_back() -> bool:
	if _folio != null:
		_folio.turn()
		return true
	return false


func _input(e: InputEvent) -> void:
	if _folio == null or not is_visible_in_tree() or UIManager.current() != self or UIManager.has_modal():
		return
	var yes: bool = e is InputEventJoypadButton and e.pressed and e.button_index == JOY_BUTTON_A
	if e is InputEventKey:
		yes = e.pressed and not e.echo and e.keycode in [KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]
	if yes:
		_folio.turn()
		get_viewport().set_input_as_handled()
