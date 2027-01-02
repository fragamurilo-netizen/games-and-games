extends BaseScreen
## O mural da academia: as competições amadoras que vêm aí em cartazes de papel, o ranking impresso, as medalhas no
## prego, o emprego que paga a mensalidade e o contrato de profissional esperando. No computador é uma parede inteira;
## no celular os papéis descem um embaixo do outro.
const Mode := preload("res://scripts/systems/athlete_career.gd")
const Am := preload("res://scripts/systems/amateur_circuit.gd")
const Book := preload("res://scripts/systems/amateur_book.gd")
const Turn := preload("res://scripts/ui/athlete_week.gd")
const Wall := preload("res://scripts/ui/amateur/wall_parts.gd")
const Parts := preload("res://scripts/ui/create/sheet_parts.gd")
const Rival := preload("res://scripts/ui/amateur/rival_card.gd")
const Z := preload("res://scripts/ui/create/sheet_size.gd")
const CORK := preload("res://scripts/ui/amateur/cortica.gdshader")
const AHEAD := 26

var _w: GameWorld
var _f: Fighter
var _scroll := ScrollContainer.new()
var _wall := Control.new()
var _cork := ColorRect.new()
var _head := Control.new()
var _back: Control
var _go: Control
var _sheets: Array = []
var _rank: Control
var _hooks: Control
var _job: Control
var _paper: Control
var _letter: Control
var _pick := -1
var _glide := false
var _fits := 0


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
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.scroll_deadzone = 14
	_scroll.follow_focus = true
	_scroll.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_scroll)
	_wall.size_flags_horizontal = SIZE_EXPAND_FILL
	_scroll.add_child(_wall)
	_head.mouse_filter = MOUSE_FILTER_IGNORE
	_head.draw.connect(_draw_head)
	_wall.add_child(_head)
	resized.connect(_arrange)


func editor_back() -> bool:
	return false


## A tecla vermelha leva ao ginásio no dia da competição.
func key() -> Dictionary:
	return Turn.key(world(), Mode.selected(world())) if world() != null else {}


func refresh() -> void:
	_w = world()
	_f = Mode.selected(_w) if _w != null else null
	if _f == null or not Am.on(_w):
		return
	Z.k = 1.0 if size.x < size.y else clampf(size.y / 860.0, 0.9, 1.5)
	for c in _wall.get_children():
		if c != _head:
			c.queue_free()
	_sheets = []
	_letter = null
	var tall := size.x < size.y
	_back = Parts.Arrow.new()
	_back.accessibility_name = I18n.t("Voltar")
	_back.pressed.connect(func() -> void:
		AudioManager.click()
		UIManager.back())
	_wall.add_child(_back)
	_fits = _room()
	_posters(_fits)
	_ranking()
	_hooks = Wall.Hooks.new()
	_hooks.medals = _f.vida.get("medalhas", [])
	_hooks.most = 4 if tall else (6 if _flows() else 9)
	_wall.add_child(_hooks)
	_work()
	_contract()
	_aid()
	_go = Parts.Go.new()
	_go.z_index = 2
	_go.pressed.connect(_sign_up)
	_wall.add_child(_go)
	if _pick < 0 or _pick >= _sheets.size():
		_pick = 0
		for i in _sheets.size():
			if bool(_sheets[i].signed):
				_pick = i
				break
			if String(_sheets[i].lock) == "" and String(_sheets[_pick].lock) != "":
				_pick = i
	_choose(_pick, false)
	_arrange()
	if not _sheets.is_empty() and not _finger():
		(_sheets[_pick] as Control).grab_focus.call_deferred()


## Tela de dedo: nada de foco nem de segundo toque que já inscreve.
func _finger() -> bool:
	return OS.has_feature("mobile") or size.x < size.y


## Tela em pé, baixa ou quase quadrada: os papéis descem em fileiras e a parede rola. Senão, cabe tudo de uma vez.
func _flows() -> bool:
	return size.y < 760.0 or size.x / maxf(1.0, size.y) < 1.58


## Quantos cartazes esta tela comporta.
func _room() -> int:
	return 6 if _flows() else 1 + (_cols() - 1) * 2


const TOP := 96.0
const SHELF := 146.0
const SIDE := 372.0
const GAP := 24.0


## Altura do cartaz da frente e quantas colunas de papel pequeno cabem ao lado dele.
func _tall() -> float:
	return size.y - (TOP + SHELF + GAP * 2.0) * Z.k


func _cols() -> int:
	var k := Z.k
	var small := (_tall() - GAP * k) * 0.5 / 1.46
	return maxi(2, floori((size.x - 68.0 * k - (SIDE + 30.0) * k - _tall() / 1.46) / (small + GAP * k)))


# --- Os papéis ---------------------------------------------------------------------------------

func _posters(n: int) -> void:
	var e := Am.entry(_w)
	var rows := Am.calendar(_w, _f, _w.week, _w.week + AHEAD).filter(func(ev: Dictionary) -> bool: return not (Am.state(_w).done as Array).has(int(ev.id)))
	# Os próximos em ordem; o primeiro campeonato grande sempre tem lugar, mesmo que ainda esteja longe.
	var out: Array = rows.slice(0, n)
	if not out.any(func(ev: Dictionary) -> bool: return String(ev.k) in ["nac", "cont", "mun"]):
		for ev: Dictionary in rows:
			if String(ev.k) in ["nac", "cont", "mun"]:
				out[out.size() - 1] = ev
				break
	var table := Am.table(_w, _f).filter(func(r: Dictionary) -> bool: return not bool(r.me))
	for i in out.size():
		var ev: Dictionary = out[i]
		var mine: bool = not e.is_empty() and int(e.id) == int(ev.id)
		var s := Wall.EventSheet.new()
		s.set_meta(&"ev", ev)
		s.dress(String(ev.k), int(ev.get("v", 0)))
		s.top = _top(ev)
		s.big = _big(ev)
		s.day = GameWorld.week_short(int(ev.week))
		s.facts = _facts(ev)
		s.price = Fmt.money(Am.price(ev))
		s.lock = "" if mine else Am.gate(_w, _f, ev)
		s.signed = mine
		s.accessibility_name = "%s. %s. %s" % [Am.title(ev), s.day, s.lock if s.lock != "" else s.price]
		s.cast(_w, _faces_of(ev, table, mine))
		s.pressed.connect(func() -> void:
			if _pick == i and _go.visible and not _finger():
				_sign_up()
			else:
				Sfx.click()
				_choose(i, true))
		_wall.add_child(s)
		_sheets.append(s)


static func _top(ev: Dictionary) -> String:
	match String(ev.k):
		"inter":
			return I18n.t("Academias da cidade")
		"nac", "est":
			return I18n.t("Federação de MMA Amador")
	return I18n.t("MMA amador")


static func _big(ev: Dictionary) -> String:
	var city := I18n.t(String(ev.get("city", "")))
	match String(ev.k):
		"inter":
			return I18n.t("Interclubes") + "\n" + city
		"copa":
			return (I18n.t(String(Book.CUPS[int(ev.get("v", 0))])) % "").strip_edges() + "\n" + city
		"est":
			var reg := String(ev.get("reg", ""))
			return I18n.t("Regional") + ("\n" + I18n.t(reg) if reg != "" else "\n" + city)
		"nac":
			return I18n.t("Nacional") + "\n" + city
		"cont":
			return Am.title(ev).replace(" ", "\n")
	return I18n.t("Mundial") + "\n" + city


static func _facts(ev: Dictionary) -> Array:
	var k := String(ev.k)
	if k == "inter":
		return [I18n.t("Luta casada")]
	var plan: Array = Am.KINDS[k].plan
	var out := [I18n.t("%d na chave") % int(ev.n)]
	var many := Am.days(ev)
	out.append(I18n.t("%d lutas num dia") % plan.size() if many == 1 else I18n.t("%d lutas em %d dias") % [plan.size(), many])
	return out


## Quem sai na foto do cartaz: no interclubes, gente das academias da cidade (e os dois da luta, depois da inscrição);
## no Nacional e no Mundial, os dois primeiros do ranking; nos outros, dois dos favoritos.
func _faces_of(ev: Dictionary, table: Array, mine: bool) -> Array:
	var k := String(ev.k)
	var out: Array = []
	if k == "inter" and mine:
		out.append(_f)
		var o := Am.who(_w, _f, int(Am.entry(_w).get("opp", -1)))
		if o != null:
			out.append(o)
		return out
	if _f.vida.get("medalhas", []).any(func(r: Array) -> bool: return String(r[1]) == k and int(r[2]) == 1):
		# Campeão da última edição: o rosto é o seu.
		return [_f]
	if table.size() < 2:
		return out
	var h := absi(hash([_w.seed, int(ev.id), "foto"]))
	var from := 0
	var span := 2
	match k:
		"inter":
			from = mini(5, table.size() - 2)
			span = table.size() - from
		"copa", "est", "cont":
			span = mini(6, table.size())
	var a := 0 if span < 3 else h % span
	var b := 1 if span < 3 else (a + 1 + (h >> 5) % (span - 1)) % span
	for i: int in [a, b]:
		var c := Am.who(_w, _f, int(table[from + i].id))
		if c != null:
			out.append(c)
	return out


func _ranking() -> void:
	_rank = Wall.RankSheet.new()
	_rank.head = I18n.t("Ranking nacional")
	_rank.sub = "%s · %s" % [Matchmaker.division_name(_f.division), Am.record_text(_f)]
	var table := Am.table(_w, _f)
	var at := Am.rank_of(_w, _f)
	var most := 8 if _flows() else 15
	var rows: Array = []
	for i in table.size():
		if i < most - 1 or i == at - 1 or (at <= most and i < most):
			var c := Am.who(_w, _f, int(table[i].id))
			rows.append({"id": int(table[i].id), "n": i + 1, "name": c.display_name() if c != null else "", "pts": int(table[i].pts), "me": bool(table[i].me),
				"met": Am.find(_w, int(table[i].id)).get("met", [0, 0]) if not bool(table[i].me) else [0, 0]})
	_rank.rows = rows
	_rank.accessibility_name = I18n.t("Ranking nacional")
	_rank.asked.connect(func(id: int) -> void: Rival.open(_w, _f, id))
	_wall.add_child(_rank)


func _work() -> void:
	var k := String(Am.state(_w).get("job", "nada"))
	var j: Dictionary = Book.JOBS[k]
	_job = Wall.JobAd.new()
	_job.job = I18n.t(String(j.n))
	_job.line = I18n.t(String(j.t))
	_job.pay = I18n.t("%s por semana") % Fmt.money(float(j.pay)) if float(j.pay) > 0.0 else ""
	_job.accessibility_name = _job.job
	_job.pressed.connect(func() -> void:
		Sfx.click()
		PickSheet.explain(I18n.t("Trabalho"), Book.JOBS.keys().map(func(x: String) -> Array:
			var row: Dictionary = Book.JOBS[x]
			return [x, I18n.t(String(row.n)) + ("   " + Fmt.money(float(row.pay)) if float(row.pay) > 0.0 else ""), I18n.t(String(row.t))]), k, func(x: String) -> void:
			Am.set_job(_w, x)
			GameManager.save_now()
			refresh()))
	_wall.add_child(_job)


func _contract() -> void:
	_paper = Wall.ProPaper.new()
	_paper.words = Am.coach_words(_w, _f)
	_paper.ready_ = Am.stage(_w, _f) == "pronto"
	_paper.accessibility_name = I18n.t("Contrato profissional")
	_paper.pressed.connect(func() -> void:
		Sfx.click()
		UIManager.push("turn_pro"))
	_wall.add_child(_paper)


## Ofício da federação: a bolsa de quem já medalhou grande.
func _aid() -> void:
	var g: Dictionary = Am.state(_w).get("grant", {})
	if g.is_empty() or int(g.until) <= _w.week:
		return
	_letter = Wall.JobAd.new()
	_letter.tint = Color("#F4F1E9")
	_letter.torn = Vector4.ZERO
	_letter.pin = Color("#2F6FB4")
	_letter.top_line = I18n.t("Federação de MMA Amador")
	_letter.job = I18n.t("Bolsa de atleta")
	_letter.line = I18n.t("Até %s") % GameWorld.week_text(int(g.until))
	_letter.pay = I18n.t("%s por semana") % Fmt.money(float(g.v))
	_letter.focus_mode = FOCUS_NONE
	_letter.mouse_default_cursor_shape = CURSOR_ARROW
	_wall.add_child(_letter)


# --- Escolher e assinar ------------------------------------------------------------------------

func _choose(i: int, focus: bool) -> void:
	if i < 0 or i >= _sheets.size():
		_go.visible = false
		return
	_pick = i
	for n in _sheets.size():
		_sheets[n].chosen = n == i
		_sheets[n].z_index = 1 if n == i else 0
	var s: Control = _sheets[i]
	var ev: Dictionary = s.get_meta(&"ev")
	var today: bool = bool(s.signed) and int(ev.week) == _w.week
	_go.visible = String(s.lock) == ""
	_go.words = I18n.t("Ir para o ginásio") if today else (I18n.t("Desistir") if bool(s.signed) else I18n.t("Inscrever"))
	_go.queue_redraw()
	if focus and not _finger() and _go.visible:
		_go.grab_focus.call_deferred()
	_arrange(focus)


func _sign_up() -> void:
	if _pick < 0 or _pick >= _sheets.size():
		return
	var s: Control = _sheets[_pick]
	var ev: Dictionary = s.get_meta(&"ev")
	if bool(s.signed):
		if int(ev.week) == _w.week:
			Turn.to_hall(_w, _f)
			return
		var back := float(Am.KINDS[String(ev.k)].trip) * 0.5
		UIManager.confirm(I18n.t("Desistir de %s?") % Am.title(ev), I18n.t("A inscrição não volta. Da passagem, voltam %s.") % Fmt.money(back) if back > 0.0 else I18n.t("A inscrição não volta."), I18n.t("Desistir"), func() -> void:
			Am.leave(_w, _f)
			GameManager.save_now()
			refresh(), true)
		return
	if not Am.enter(_w, _f, ev):
		return
	AudioManager.play("bate", -4.0, 0.05)
	AudioManager.vibrate(35)
	s.stamp()
	GameManager.save_now()
	await get_tree().create_timer(0.55 if Anim.on() else 0.05).timeout
	if is_inside_tree():
		refresh()


# --- Onde cada papel fica ----------------------------------------------------------------------

func _put(c: Control, r: Rect2, turn := 0.0) -> void:
	var to := deg_to_rad(turn if not _finger() or size.x > size.y else turn * 0.6)
	c.pivot_offset = r.size * 0.5
	if _glide and Anim.on() and c in _sheets:
		var tw := c.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(c, ^"position", r.position, 0.24)
		tw.tween_property(c, ^"size", r.size, 0.24)
		tw.tween_property(c, ^"rotation", to, 0.24)
		return
	c.position = r.position
	c.size = r.size
	c.rotation = to


func _tilt(i: int) -> float:
	return [-1.1, 0.7, -0.5, 1.2, -0.8, 0.6][i % 6]


func _arrange(glide := false) -> void:
	if _f == null or _sheets.is_empty() or _go == null or size.x < 10.0:
		return
	if _room() != _fits:
		# A janela mudou de tamanho e passou a caber outra quantidade de cartazes.
		_fits = _room()
		refresh.call_deferred()
		return
	_glide = glide
	(_cork.material as ShaderMaterial).set_shader_parameter(&"extent", size)
	if _flows():
		_flow()
	else:
		_pin_wall()
	_glide = false
	_head.queue_redraw()


## A parede inteira: o cartaz escolhido na frente, grande; os outros pequenos ao lado; contrato e emprego numa coluna;
## o ranking na direita e as medalhas penduradas embaixo de tudo.
func _pin_wall() -> void:
	var k := Z.k
	var gap := GAP * k
	var m := 34.0 * k
	_wall.custom_minimum_size.y = size.y
	_head.position = Vector2.ZERO
	_head.size = Vector2(size.x, 84 * k)
	_back.position = Vector2(m, 22 * k)
	_back.size = Vector2(56, 50) * k
	var y := TOP * k
	var h := _tall()
	var w := h / 1.46
	var sh := (h - gap) * 0.5
	var sw := sh / 1.46
	var cols := _cols()
	var side := SIDE * k
	var spare := maxf(0.0, size.x - m * 2.0 - side - 30.0 * k - w - cols * (sw + gap)) / (cols + 1)
	_put(_sheets[_pick], Rect2(m, y, w, h), -0.5)
	_put(_go, Rect2(m + w * 0.44, y + h - 70.0 * k, w * 0.60, 60 * k), -1.0)
	var at := 0
	for i in _sheets.size():
		if i == _pick:
			continue
		var c := at >> 1
		_put(_sheets[i], Rect2(m + w + (gap + spare) + c * (sw + gap + spare), y + (at & 1) * (sh + gap) + [0.0, 3.0, -2.0][i % 3] * k, sw, sh), _tilt(i))
		at += 1
	# Contrato e emprego na última coluna de papel, a mais perto do ranking.
	var px := m + w + (gap + spare) + (cols - 1) * (sw + gap + spare)
	var papers: Array = [[_paper, 1.0], [_job, 0.72]]
	if _letter != null:
		papers.append([_letter, 0.72])
	var sum := 0.0
	for p: Array in papers:
		sum += float(p[1])
	var unit := minf(sh, (h - gap * (papers.size() - 1)) / sum)
	var py := y
	for i in papers.size():
		var tall := unit * float(papers[i][1])
		_put(papers[i][0], Rect2(px, py, sw, tall), [0.9, -0.8, 0.7][i])
		py += tall + gap
	var low := y + h + gap * 0.8
	_put(_hooks, Rect2(m, low, px + sw - m, size.y - low - 8.0 * k))
	_put(_rank, Rect2(size.x - m - side, 40 * k, side, minf(_rank.tall(), size.y - 76 * k)), 0.5)


func _flow() -> void:
	var m := 20.0
	var gap := 20.0
	var wide := size.x > size.y
	var cols := 4 if wide else 2
	var x1 := size.x - m
	_head.position = Vector2.ZERO
	_head.size = Vector2(size.x, 84)
	_back.position = Vector2(m, 20)
	_back.size = Vector2(56, 50)
	var w := (size.x - m * 2.0 - gap * (cols - 1)) / cols
	var h := w * 1.46
	var y := 96.0
	var go_row := _pick / cols
	for i in _sheets.size():
		var row := i / cols
		if i % cols == 0 and row > 0:
			y += h + gap + (68.0 if row - 1 == go_row and _go.visible else 0.0)
		_put(_sheets[i], Rect2(m + (i % cols) * (w + gap), y, w, h), _tilt(i))
	var s: Control = _sheets[_pick]
	_put(_go, Rect2(m, s.position.y + h + 12, x1 - m, 58))
	y += h + gap + (70.0 if (_sheets.size() - 1) / cols == go_row and _go.visible else 0.0) + 8.0
	_put(_hooks, Rect2(m, y, x1 - m, 156))
	y += 172.0
	var half := (x1 - m - gap) * 0.5
	var papers: Array = [_job, _paper]
	if _letter != null:
		papers.append(_letter)
	for i in papers.size():
		_put(papers[i], Rect2(m + (i % 2) * (half + gap), y + (i / 2) * 252.0, half, 232), [-0.8, 0.9, 0.6][i % 3])
	y += 252.0 * ceilf(papers.size() / 2.0) + 6.0
	_put(_rank, Rect2(m, y, x1 - m, _rank.tall()), 0.4)
	y += _rank.tall() + 34.0
	_wall.custom_minimum_size.y = y


## Título do mural em fita crepe, com o dinheiro que sobrou escrito à caneta.
func _draw_head() -> void:
	if _f == null:
		return
	var k := Z.k
	var x := _back.position.x + _back.size.x + 14 * k
	var words := I18n.t("Circuito amador").to_upper()
	var px := roundi(34 * k)
	var wide := PosterLabel.span(words, px, 420 * k, 104.0)
	var box := Rect2(x, _back.position.y, wide + 34 * k, _back.size.y)
	TapeBox.paint(_head.get_canvas_item(), box, Color("#E0D8C6"), 7.0)
	PosterLabel.print_line(_head, Rect2(box.position.x + 17 * k, box.position.y, wide + 4, box.size.y), words, px, Color("#121110"), 104.0)
	var cash := Fmt.money(Am.wallet(_w, _f))
	var f := Fonts.cut(800.0, 92.0)
	var cx := roundi(26 * k)
	var cw := f.get_string_size(cash, HORIZONTAL_ALIGNMENT_LEFT, -1, cx).x
	var at := box.end.x + 16 * k
	if at + cw + 24 * k < _head.size.x:
		var tag := Rect2(at, _back.position.y + 7 * k, cw + 24 * k, _back.size.y - 14 * k)
		TapeBox.paint(_head.get_canvas_item(), tag, Color("#FFE57A"), 5.0)
		_head.draw_string(f, Vector2(tag.position.x + 12 * k, tag.get_center().y + cx * 0.35), cash, HORIZONTAL_ALIGNMENT_LEFT, -1, cx, Color("#1F3C8A"))
