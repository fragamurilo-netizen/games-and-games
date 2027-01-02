extends BaseScreen
## A trajetória dele. Um índice curto; cada linha abre a sua página, sempre com uma peça grande de um lado e a lista do
## outro: as lutas em cartaz, a curva de cada atributo com as lutas marcadas nela e quem está logo à frente em cada conta.
const Mode := preload("res://scripts/systems/athlete_career.gd")
const Path := preload("res://scripts/systems/athlete_path.gd")
const Arms := preload("res://scripts/systems/athlete_arsenal.gd")
const Am := preload("res://scripts/systems/amateur_circuit.gd")
const Turns := preload("res://scripts/systems/athlete_turns.gd")
const Day := preload("res://scripts/systems/gym_day.gd")
const Reel := preload("res://scripts/systems/fight_reel.gd")
const Moves := preload("res://scripts/ui/career/move_parts.gd")
const Parts := preload("res://scripts/ui/career/path_parts.gd")
const Wall := preload("res://scripts/ui/amateur/wall_parts.gd")
const OrgArt := preload("res://scripts/ui/brand/competition_art.gd")
const Go := preload("res://scripts/ui/create/sheet_parts.gd").Go
const Unit := preload("res://scripts/ui/create/sheet_size.gd")
const NAMES := {"indice": "Trajetória", "lutas": "Lutas", "evolucao": "Evolução", "caca": "Recordes", "ganhos": "Bolsas e prêmios"}
const MEDAL := ["Ouro", "Prata", "Bronze"]

var _w: GameWorld
var _f: Fighter
var _mode := "indice"
var _at := {"lutas": 0, "evolucao": 0, "caca": 0}
var _rows: Array = []
## O que cada linha da lista mostra, na mesma ordem de `_rows`.
var _items: Array = []
var _photo: Control
var _plate := Moves.Plate.new()
var _scroll := ScrollContainer.new()
var _list := VBoxContainer.new()
var _foot := VBoxContainer.new()
var _side := false
var _wait := 0.0
var _pending := Callable()


func setup(p: Dictionary) -> void:
	super.setup(p)
	intro_enabled = false
	fit_content = false
	(get_node("Body") as Control).visible = false
	_mode = String(p.get("parte", "indice"))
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
	if _mode != "indice" and String(params.get("parte", "")) == "":
		_open("indice")
		return true
	return false


func _open(mode: String) -> void:
	_mode = mode
	_pending = Callable()
	refresh()


func refresh() -> void:
	_w = world()
	_f = Mode.selected(_w) if _w != null else null
	if _f == null:
		return
	_side = UILayout.side_by_side()
	screen_title = NAMES[_mode]
	UIManager.refresh_chrome()
	for box: VBoxContainer in [_list, _foot]:
		for c: Node in box.get_children():
			box.remove_child(c)
			c.queue_free()
	_rows = []
	_items = []
	_scroll.scroll_vertical = 0
	match _mode:
		"indice":
			_index()
		"lutas":
			_fights()
		"evolucao":
			_growth()
		"caca":
			_hunt()
		"ganhos":
			_money()
	_arrange()


## Com o teclado correndo a lista, o cartaz só troca quando a pessoa para.
func _process(delta: float) -> void:
	if _wait > 0.0:
		_wait -= delta
		if _wait <= 0.0 and _pending.is_valid():
			var go := _pending
			_pending = Callable()
			go.call()


## O cartaz dele, com a academia no pé: a equipe de quem é atleta leva só o nome dele.
func _me() -> AthletePoster:
	var p := AthletePoster.of_athlete(_w, _f)
	p.foot[2] = Day.gym_name(_w)
	return p


# --- Índice -------------------------------------------------------------------------------------

func _index() -> void:
	_put(_me())
	var pro := _f.is_pro()
	var cups := Path.cups(_w)
	var lines: Array = []
	if _f.fights() > 0 and pro:
		var last: Dictionary = _f.history.back() if not _f.history.is_empty() else {}
		lines.append([I18n.t("Lutas"), String(last.get("opp_name", _f.record_text())) if last.is_empty() else I18n.t("%s, a última") % String(last.opp_name), _open.bind("lutas")])
	elif not cups.is_empty():
		lines.append([I18n.t("Lutas"), I18n.t(String((cups[0] as Dictionary).name)), _open.bind("lutas")])
	var best := _best_gain()
	lines.append([I18n.t("Evolução"), "%s %+d" % [I18n.t(String(Fighter.ATTR_NAMES[best[0]])), int(best[1])] if int(best[1]) != 0 else "", _open.bind("evolucao")])
	if not _f.retired:
		var now := Arms.studying(_w, _f)
		lines.append([I18n.t("Golpes"), I18n.t("Aprendendo %s") % Arms.name_in(String(now.k), _f) if not now.is_empty() else I18n.t("Nenhum em treino"), UIManager.push.bind("athlete_moves")])
	if pro:
		lines.append([I18n.t("Recordes"), _near(), _open.bind("caca")])
	lines.append([I18n.t("Bolsas e prêmios"), Fmt.money(Fortuna.career_total(_f)), _open.bind("ganhos")])
	if _f.retired:
		lines.append([I18n.t("Depois das luvas"), "", UIManager.push.bind("athlete_turn", {"parte": "depois"})])
	elif pro:
		lines.append([I18n.t("Categoria"), Matchmaker.division_name(_f.division), UIManager.push.bind("athlete_turn", {"parte": "categoria"})])
		lines.append([I18n.t("Parar de lutar"), I18n.t("A próxima é a última") if Turns.saying_bye(_w) else "", UIManager.push.bind("athlete_turn", {"parte": "parar"})])
	var high := 66 if _side else 62
	for row: Array in lines:
		var b := ProgrammeLine.make(row[0], row[1], row[2])
		b.custom_minimum_size.y = high
		_list.add_child(b)
		_rows.append(b)
	if AppSettings.only_3d() and not _rows.is_empty():
		(_rows[0] as Control).name = "PCDefault"
	_shelf()
	_plate.bare_text("", Path.form(_w, _f) if pro else I18n.t("%s do país") % Fmt.ordinal(Am.rank_of(_w, _f)), _titles(), _big())


## As medalhas do amador penduradas embaixo do índice, quando sobra parede.
func _shelf() -> void:
	var medals: Array = _f.vida.get("medalhas", [])
	if medals.is_empty():
		return
	Unit.k = 1.0
	_list.add_child(UIKit.gap(18))
	var h := Wall.Hooks.new()
	h.medals = medals
	h.most = 4
	h.custom_minimum_size.y = 146
	_list.add_child(h)


## Cinturões, defesas e prêmios em uma linha; vazio enquanto não há.
func _titles() -> Array:
	var out: Array = []
	if _f.titles_won > 0:
		out.append(Fmt.plural(_f.titles_won, "cinturão", "cinturões"))
	if _f.title_defenses > 0:
		out.append(Fmt.plural(_f.title_defenses, "defesa", "defesas"))
	var prizes := Legacy.honors(_w, _f)
	if not prizes.is_empty():
		out.append(I18n.t(String(prizes[0])))
	return [Pauta.list(out)] if not out.is_empty() else []


func _best_gain() -> Array:
	var best := ["maos", 0]
	for k: String in Fighter.ATTRS:
		var n := Path.gain(_w, _f, k)
		if n > int(best[1]) or (int(best[1]) <= 0 and n < 0 and n < int(best[1])):
			best = [k, n]
	return best


## A conta mais perto de alcançar alguém.
func _near() -> String:
	var best := {}
	for h: Dictionary in Path.hunts(_w, _f):
		if h.who != null and int(h.mine) > 0 and (best.is_empty() or int(h.goal) - int(h.mine) < int(best.goal) - int(best.mine)):
			best = h
	return I18n.t("Atrás de %s") % (best.who as Fighter).display_name() if not best.is_empty() else ""


# --- Lutas --------------------------------------------------------------------------------------

func _fights() -> void:
	for r: Dictionary in Path.fights(_w, _f) if _f.is_pro() else []:
		var row := Parts.FightRow.new()
		row.res = String(r.res)
		var d: Dictionary = r.date
		row.setup(String(r.name), Path.how(r.h), Fmt.month_year(int(d.month), int(d.year)), 70)
		if String(r.belt) != "":
			row.right = I18n.t("Cinturão")
			row.right_tint = ChampBelt.GOLD
		_add(row, {"t": "luta", "r": r})
	var cups := Path.cups(_w)
	if not cups.is_empty():
		if not _rows.is_empty():
			_heading(I18n.t("No amador, %d-%d") % Path.cup_record(_w))
		for c: Dictionary in cups:
			var row := Parts.CupRow.new()
			row.place = int(c.place)
			row.ribbon = Wall.Art.tape(String(c.k), Color(String((Wall.LOOKS[String(c.k)] as Array)[1])))
			var at := GameWorld.date_of(int(c.w))
			row.setup(I18n.t(String(c.name)), _place_text(c), Fmt.month_year(int(at.month), int(at.year)), 70)
			_add(row, {"t": "copa", "c": c})
	if _rows.is_empty():
		_put(_me())
		_plate.bare_text("", I18n.t("Nenhuma luta"), [], _big())
		return
	_pick(clampi(int(_at.lutas), 0, _rows.size() - 1), true)


func _place_text(c: Dictionary) -> String:
	var wins := (c.f as Array).filter(func(x: Array) -> bool: return bool(x[3])).size()
	var n := int(c.place)
	if n > 90:
		return I18n.t("Não bateu o peso")
	if String(c.k) == "inter":
		return I18n.t("Venceu") if wins > 0 else I18n.t("Perdeu")
	return (I18n.t(String(MEDAL[n - 1])) if n <= 3 else I18n.t("%s lugar") % Fmt.ordinal(n)) + ". " + I18n.t("%d de %d vencidas") % [wins, (c.f as Array).size()]


func _show_fight(r: Dictionary) -> void:
	var h: Dictionary = r.h
	var o: Fighter = r.opp
	var bout := _w.bout(int(h.get("bout", -1)))
	var poster: Control
	if bout != null and _w.event(bout.event_id) != null and _w.fighter(bout.a) != null and _w.fighter(bout.b) != null:
		var fp := FightPoster.of_bout(_w, bout, _w.event(bout.event_id))
		poster = fp
	elif o != null:
		var fp := FightPoster.of_pair(_w, _f, o, String(r.event), "", OrgLook.of(OrgArt.ident_of(_w, _f)))
		fp.won = 0 if String(r.res) == "V" else (1 if String(r.res) == "D" else -1)
		poster = fp
	else:
		poster = _me()
	_put(poster)
	var facts: Array = []
	for one: Array in (r.facts as Array).slice(0, 2):
		facts.append(I18n.t(String(one[1])))
	var head := String({"V": I18n.t("Vitória"), "D": I18n.t("Derrota")}.get(String(r.res), I18n.t("Empate")))
	_plate.bare_text(String(r.event), "%s, %s" % [head, "%d-%d" % [int(r.w1), int(r.l1)] + ("-%d" % int(r.d1) if int(r.d1) > 0 else "")], [" ".join([Path.how(h) + "."] + facts)], _big())
	_clear_foot()
	if bout != null and Reel.playable(_w, bout):
		_foot.add_child(_action(I18n.t("Ver a luta"), UIManager.push.bind("replay", {"bout": bout.id})))


func _show_cup(c: Dictionary) -> void:
	_put(_me())
	var rows: Array = []
	for x: Array in c.f:
		var how := Path.how({"detail": "", "method": {"KO": "nocaute", "SUB": "finalização", "FIN": "finalização", "DEC": "decisão"}.get(String(x[4]), String(x[4])), "round": int(x[5])}).get_slice(",", 0).to_lower()
		rows.append((I18n.t("Venceu %s por %s.") if bool(x[3]) else I18n.t("Perdeu para %s por %s.")) % [String(x[1]), how])
	_plate.bare_text(String(c.get("city", "")), I18n.t(String(c.name)), rows, _big())
	_clear_foot()


# --- Evolução -----------------------------------------------------------------------------------

func _growth() -> void:
	var tags := Path.edges(_f)
	var high := clampi(roundi((size.y - 170.0) / 19.5), 32, 44) if _side else 46
	for g: Array in Path.GROUPS:
		_heading(I18n.t(String(g[0])))
		for k: String in g[1]:
			var row := Parts.SkillRow.new()
			row.score = _f.a(k)
			row.change = Path.gain(_w, _f, k)
			row.tag = String({"forte": I18n.t("Ponto forte"), "fraco": I18n.t("Ponto fraco")}.get(tags.get(k, ""), ""))
			row.setup(I18n.t(String(Fighter.ATTR_NAMES[k])), "", str(roundi(_f.a(k))), high)
			_add(row, {"t": "atributo", "k": k})
	_pick(clampi(int(_at.evolucao), 0, _rows.size() - 1), true)


func _show_skill(k: String) -> void:
	var c: Parts.Chart = _photo as Parts.Chart
	if c == null:
		c = Parts.Chart.new()
		_put(c)
	var line := Path.curve(_w, _f, k)
	var bouts: Array = []
	for h: Dictionary in _f.history:
		bouts.append([int(h.week), String(h.res), String(h.opp_name)])
	if not _f.is_pro():
		for cup: Dictionary in Path.cups(_w):
			bouts.push_front([int(cup.w), "V" if int(cup.place) == 1 else "D", String(cup.name)])
	var d0 := GameWorld.date_of(int((line[0] as Array)[0]))
	c.put(line, bouts, Fmt.month_year(int(d0.month), int(d0.year)), I18n.t("Hoje"))
	_plate.bare_text("", I18n.t(String(Fighter.ATTR_NAMES[k])), [Path.growth_text(_w, _f, k)], _big())
	_clear_foot()
	_arrange()


# --- Recordes -----------------------------------------------------------------------------------

func _hunt() -> void:
	for h: Dictionary in Path.hunts(_w, _f):
		var row: TapedButton = Moves.Row.make(I18n.t(String(h.name)), Path.hunt_text(h) + (" " + Path.where(h) if h.who != null or String(h.scope) != "todos" else ""), str(int(h.mine)), 100.0 * float(h.mine) / maxf(1.0, float(h.goal)), false, 74)
		_add(row, {"t": "caca", "h": h})
	var book := Path.book(_w, _f)
	if not book.is_empty():
		_heading(I18n.t("No livro da liga"))
		for b: Dictionary in book:
			var mine := int(b.mine) >= int(b.goal)
			var row: TapedButton = Moves.Row.make(I18n.t(String(b.def.titulo)), I18n.t("O recorde é seu") if mine else I18n.t("%s tem %d") % [String(b.name), int(b.goal)], str(int(b.mine)), 100.0 * float(b.mine) / maxf(1.0, float(b.goal)), false, 74)
			_add(row, {"t": "livro", "b": b})
	_pick(clampi(int(_at.caca), 0, _rows.size() - 1), true)


func _show_hunt(item: Dictionary) -> void:
	var who: Fighter = (item.h as Dictionary).who if item.t == "caca" else _w.fighter(int(item.b.fid))
	_put(AthletePoster.of_athlete(_w, who if who != null else _f))
	_clear_foot()
	if item.t == "caca":
		var h: Dictionary = item.h
		if who == null:
			_plate.bare_text(Path.where(h).substr(0, 1).to_upper() + Path.where(h).substr(1), Path.hunt_text(h), [Fmt.plural(int(h.mine), String(h.one), String(h.many)) + "."], _big())
			return
		var n := int(h.goal) - int(h.mine)
		_plate.bare_text(I18n.t("Você é %s %s") % [Fmt.ordinal(int(h.place)), Path.where(h)], (I18n.t("Falta %s") if n == 1 else I18n.t("Faltam %s")) % Fmt.plural(n, String(h.one), String(h.many)),
			[I18n.t("%s tem %d. Você tem %d.") % [who.display_name(), int(h.goal), int(h.mine)]], _big())
	else:
		var b: Dictionary = item.b
		_plate.bare_text(I18n.t("Livro da liga"), I18n.t(String(b.def.titulo)), [I18n.t("%s tem %d. Você tem %d.") % [String(b.name), int(b.goal), int(b.mine)]] if int(b.mine) < int(b.goal) else [I18n.t("O recorde é seu")], _big())
	if who != null and who != _f:
		_foot.add_child(_action(I18n.t("Ver a ficha"), UIManager.push.bind("fighter", {"id": who.id})))


# --- Dinheiro -----------------------------------------------------------------------------------

func _money() -> void:
	_put(_me())
	var lines := _w.user_team().ledger.duplicate()
	lines.reverse()
	for e: Dictionary in lines.slice(0, 40):
		var b := ProgrammeLine.make(I18n.t(String(e.label)), Fmt.money(float(e.value)), Callable(), UIColors.ink(UIColors.GREEN if float(e.value) >= 0.0 else UIColors.RED))
		b.caps = false
		b.custom_minimum_size.y = 48
		_list.add_child(b)
	_plate.bare_text(I18n.t("Desde o começo"), Fmt.money(Fortuna.career_total(_f)), [I18n.t("%s no fundo de treino hoje.") % Fmt.money(_w.user_team().balance)], _big())


# --- Comum --------------------------------------------------------------------------------------

func _add(row: TapedButton, item: Dictionary) -> void:
	var i := _rows.size()
	_list.add_child(row)
	_rows.append(row)
	_items.append(item)
	row.focus_entered.connect(_pick.bind(i))
	row.pressed.connect(_pick.bind(i, true))


func _heading(words: String) -> void:
	_list.add_child(UIKit.gap(4 if _list.get_child_count() == 0 else 10))
	_list.add_child(PosterLabel.make(words, 26, Color(1, 1, 1, 0.9), 84.0))


func _pick(i: int, now := false) -> void:
	if _mode == "indice" or i >= _rows.size():
		return
	if int(_at[_mode]) == i and not now:
		return
	_at[_mode] = i
	for j in _rows.size():
		(_rows[j] as TapedButton).chosen = j == i
	if AppSettings.only_3d():
		for j in _rows.size():
			(_rows[j] as Control).name = "PCDefault" if j == i else "Linha%d" % j
	if now and is_inside_tree():
		_scroll.ensure_control_visible.call_deferred(_rows[i])
	if now or _items[i].t == "atributo":
		_reveal(i)
	else:
		_pending = _reveal.bind(i)
		_wait = 0.14


func _reveal(i: int) -> void:
	if i >= _items.size():
		return
	var item: Dictionary = _items[i]
	match String(item.t):
		"luta":
			_show_fight(item.r)
		"copa":
			_show_cup(item.c)
		"atributo":
			_show_skill(String(item.k))
		_:
			_show_hunt(item)
	_arrange()


func _put(c: Control) -> void:
	if _photo != null:
		remove_child(_photo)
		_photo.queue_free()
	_photo = c
	add_child(c)
	move_child(c, 1)


func _clear_foot() -> void:
	for c: Node in _foot.get_children():
		_foot.remove_child(c)
		c.queue_free()


func _action(words: String, go: Callable) -> Control:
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
	return (86 if size.y > 640.0 else 62) if _side else 58


func _arrange() -> void:
	if _f == null or _photo == null or size.x < 200.0 or size.y < 200.0:
		return
	var foot_h := _foot.get_combined_minimum_size().y if _foot.get_child_count() > 0 else 0.0
	if _side:
		var edge := 28.0 if size.y > 640.0 else 18.0
		var left := roundf(size.x * 0.55)
		var room := left - edge * 2.0
		var low := _plate.fit(room)
		_photo.position = Vector2(edge, edge)
		_photo.size = Vector2(room, size.y - low - edge * 2.0 - 8.0)
		_plate.position = Vector2(edge, size.y - low - edge + 8.0)
		_plate.size = Vector2(room, low)
		var x := left + edge * 0.5
		var w := size.x - x - edge - 8.0
		_foot.position = Vector2(x, size.y - foot_h - edge)
		_foot.size = Vector2(w, foot_h)
		_scroll.position = Vector2(x - 14.0, edge - 8.0)
		_scroll.size = Vector2(w + 28.0, size.y - edge * 2.0 + 12.0 - (foot_h + 14.0 if foot_h > 0.0 else 0.0))
	else:
		var side := float(UITokens.GUTTER)
		var w := size.x - side * 2.0
		var low := _plate.fit(w)
		var tall := clampf(size.y * 0.34, 240.0, 620.0)
		_photo.position = Vector2(side, 8)
		_photo.size = Vector2(w, tall)
		_plate.position = Vector2(side, tall + 18.0)
		_plate.size = Vector2(w, low)
		_foot.position = Vector2(side, size.y - foot_h - 18.0)
		_foot.size = Vector2(w, foot_h)
		var y := tall + low + 28.0
		_scroll.position = Vector2(side - 14.0, y)
		_scroll.size = Vector2(w + 28.0, maxf(60.0, size.y - 14.0 - y - (foot_h + 14.0 if foot_h > 0.0 else 0.0)))
