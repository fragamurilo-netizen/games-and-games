extends BaseScreen
## As decisões que mudam a carreira, uma por página: a categoria, sair de uma luta, parar de lutar, o que fazer depois e
## quem segue a história. Um cartaz de um lado, as opções do outro e o que cada uma custa escrito embaixo do nome.
const Mode := preload("res://scripts/systems/athlete_career.gd")
const Turns := preload("res://scripts/systems/athlete_turns.gd")
const People := preload("res://scripts/systems/athlete_people.gd")
const Day := preload("res://scripts/systems/gym_day.gd")
const Path := preload("res://scripts/systems/athlete_path.gd")
const Art := preload("res://scripts/ui/brand/competition_art.gd")
const Plate := preload("res://scripts/ui/career/move_parts.gd").Plate
const Quiet := preload("res://scripts/ui/career/move_parts.gd").Quiet
const Mark := preload("res://scripts/ui/career/brand_parts.gd").Mark
const Go := preload("res://scripts/ui/create/sheet_parts.gd").Go
const Unit := preload("res://scripts/ui/create/sheet_size.gd")
const NAMES := {"categoria": "Categoria", "sair": "Sair da luta", "parar": "Parar de lutar", "depois": "Depois das luvas", "aluno": "Quem vem agora"}

var _w: GameWorld
var _f: Fighter
var _mode := "categoria"
var _at := 0
var _bulk := false
var _rows: Array = []
var _items: Array = []
var _photo: Control
var _plate := Plate.new()
var _list := VBoxContainer.new()
var _scroll := ScrollContainer.new()
var _foot := VBoxContainer.new()
var _side := false
var _busy := false


func setup(p: Dictionary) -> void:
	super.setup(p)
	intro_enabled = false
	fit_content = false
	(get_node("Body") as Control).visible = false
	_mode = String(p.get("parte", "categoria"))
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
	if _mode == "aluno" and String(params.get("parte", "")) != "aluno":
		_open("depois")
		return true
	return false


func _open(mode: String) -> void:
	_mode = mode
	_at = 0
	refresh()


func refresh() -> void:
	_w = world()
	_f = Mode.selected(_w) if _w != null else null
	if _f == null:
		return
	if _f.retired and not _mode in ["depois", "aluno"]:
		_mode = "depois"
	elif not _f.retired and _mode in ["depois", "aluno"]:
		_mode = "parar"
	_side = UILayout.side_by_side()
	screen_title = NAMES[_mode]
	UIManager.refresh_chrome()
	for c: Node in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	_rows = []
	_items = []
	_scroll.scroll_vertical = 0
	match _mode:
		"categoria":
			_classes()
		"sair":
			_reasons()
		"parar":
			_stopping()
		"depois":
			_paths()
		"aluno":
			_heirs()
	_at = clampi(_at, 0, maxi(0, _items.size() - 1))
	_mark()
	_show()


func _row(name_: String, under: String, price: String, item: Variant, off := false) -> void:
	var i := _rows.size()
	var b: TapedButton = Mark.make(null, name_, under, price, 72 if _side else 66)
	b.set(&"dim", off)
	b.focus_entered.connect(_pick.bind(i))
	b.pressed.connect(_pick.bind(i))
	_list.add_child(b)
	_rows.append(b)
	_items.append(item)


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
	if i == _at or i >= _items.size():
		return
	_at = i
	_mark()
	_show()


func _show() -> void:
	for c: Node in _foot.get_children():
		_foot.remove_child(c)
		c.queue_free()
	if not _items.is_empty():
		match _mode:
			"categoria":
				_show_class(_items[_at])
			"sair":
				_show_reason(_items[_at])
			"parar":
				_show_stop(String(_items[_at]))
			"depois":
				_show_path(String(_items[_at]))
			"aluno":
				_show_heir(_items[_at])
	_arrange()


func _put(c: Control) -> void:
	if _photo != null:
		remove_child(_photo)
		_photo.queue_free()
	_photo = c
	add_child(c)
	move_child(c, 1)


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
	return (78 if size.y > 640.0 else 52) if _side else 50


func _save() -> void:
	GameManager.rev += 1
	GameManager.save_now()


func _me() -> AthletePoster:
	var p := AthletePoster.of_athlete(_w, _f)
	p.foot[2] = Day.gym_name(_w)
	return p


func _g(text: String) -> String:
	return Pedidos.gender(_f, I18n.t(text))


# --- Categoria ----------------------------------------------------------------------------------

func _classes() -> void:
	var rows: Array = Turns.classes(_w, _f)
	for i in rows.size():
		var c: Dictionary = rows[i]
		var under := I18n.t("Sem corte") if float(c.cut) < 0.005 else I18n.t("Corte de %d%%") % roundi(float(c.cut) * 100.0)
		_row(Matchmaker.division_name(String(c.div)), under, I18n.t("Hoje") if int(c.step) == 0 else Fmt.plural(int(c.weeks), "semana", "semanas"), c, int(c.step) != 0 and Turns.move_block(_w, _f, String(c.div)) != "")
		if _photo == null and int(c.step) == 0:
			_at = i


func _show_class(c: Dictionary) -> void:
	var div := String(c.div)
	var champ: Fighter = c.champ
	if champ != null:
		_put(FightPoster.of_pair(_w, _f, champ, Matchmaker.division_name(div), Promotions.top_name() if Promotions.on_roster(_w, _f) else "", OrgLook.of(Art.ident_of(_w, _f))))
	else:
		_put(_me())
	var facts: Array = []
	if int(c.step) == 0:
		facts.append(I18n.t("%s fora de luta. O limite é %s.") % [Fmt.kg(WeightPlan.walk_kg(_f)), Fmt.kg(WeightPlan.limit_of(div))])
		if float(c.cut) >= WeightPlan.SAFE:
			facts.append(I18n.t("O corte já é duro. Ele cobra no terceiro round."))
	else:
		if bool(c.small):
			facts.append(I18n.t("Vai entrar menor do que os outros."))
		elif int(c.step) < 0:
			facts.append(I18n.t("Vai ser dos maiores da categoria."))
		if _w.rank_of(_f) == 0:
			facts.append(I18n.t("O cinturão de hoje fica vago."))
		facts.append(I18n.t("Entra no ranking perto do %s lugar.") % Fmt.ordinal(int(c.enter)) if int(c.enter) > 0 else I18n.t("Começa fora do ranking de lá."))
	if not (c.names as Array).is_empty() and size.y > 560.0:
		facts.append(I18n.t("Na frente: %s.") % ", ".join((c.names as Array).slice(0, 3).map(func(o: Fighter) -> String: return o.short_name())))
	_plate.bare_text(I18n.t("Campeão: %s") % champ.short_name() if champ != null and not champ.is_female() else (I18n.t("Campeã: %s") % champ.short_name() if champ != null else I18n.t("Cinturão vago")), Matchmaker.division_name(div), facts, _big())
	if int(c.step) == 0:
		return
	var why := Turns.move_block(_w, _f, div)
	if why != "":
		_foot.add_child(UIKit.label(why, "Body", true))
		return
	if int(c.step) > 0 and bool(c.small):
		_foot.add_child(_action(I18n.t("Subir já, do tamanho que está") if _bulk else I18n.t("Ganhar massa antes, %s") % Fmt.plural(int(Turns.ADAPT.massa), "semana", "semanas"), func() -> void:
			_bulk = not _bulk
			_show(), false))
	_foot.add_child(_action((I18n.t("Subir com mais massa") if _bulk and bool(c.small) else I18n.t("Subir de categoria")) if int(c.step) > 0 else I18n.t("Descer de categoria"), _ask_move.bind(c)))


func _ask_move(c: Dictionary) -> void:
	var bulk := _bulk and int(c.step) > 0 and bool(c.small)
	var n := int(Turns.ADAPT.massa) if bulk else int(c.weeks)
	UIManager.confirm(I18n.t("Lutar nos %s?") % Matchmaker.division_name(String(c.div), true) if not _f.is_female() else I18n.t("Lutar no %s?") % Matchmaker.division_name(String(c.div), true),
		(I18n.t("Seu corpo precisa de %s. Você chega mais forte e um pouco mais %s.") % [Fmt.plural(n, "semana", "semanas"), _g("{lento|lenta}")] if bulk else I18n.t("Seu corpo precisa de %s até a próxima luta.") % Fmt.plural(n, "semana", "semanas")), I18n.t("Mudar"), func() -> void:
			var why := Turns.move(_w, _f, String(c.div), bulk)
			if why != "":
				UIManager.toast(why, UIColors.RED)
				return
			_save()
			UIManager.back())


# --- Sair da luta -------------------------------------------------------------------------------

func _reasons() -> void:
	for k: String in Turns.REASONS:
		var r: Array = Turns.REASONS[k]
		_row(I18n.t(String(r[0])), I18n.t(String(r[1])), "", k)


func _show_reason(k: String) -> void:
	var b := Camp.bout_of(_w, _f)
	if b == null:
		_put(_me())
		_plate.bare_text("", I18n.t("Sem luta marcada"), [], _big())
		return
	if _photo == null:
		_put(FightPoster.of_bout(_w, b, _w.event(b.event_id)))
	var o := _w.fighter(b.other(_f.id))
	var n := b.week - _w.week
	_plate.bare_text(I18n.t("Faltam %s") % Fmt.plural(n, "semana", "semanas"), I18n.t("%s fica sem luta") % (o.last if o.last != "" else o.first),
		[I18n.t("A bolsa de %s não vem.") % Fmt.money(float(b.purse_of(_f.id)["show"])), I18n.t("Você volta a poder lutar em %s.") % Fmt.plural(int(Turns.REASONS[k][2]), "semana", "semanas")], _big())
	var why := Turns.pull_block(_w, _f)
	if why != "":
		_foot.add_child(UIKit.label(why, "Body", true))
		return
	_foot.add_child(_action(I18n.t("Sair da luta"), func() -> void:
		UIManager.confirm(I18n.t("Sair da luta contra %s?") % o.short_name(), I18n.t("A luta sai do seu cartaz hoje."), I18n.t("Sair"), func() -> void:
			var no := Turns.pull_out(_w, _f, k)
			if no != "":
				UIManager.toast(no, UIColors.RED)
				return
			_save()
			UIManager.goto("hub"))))


# --- Parar --------------------------------------------------------------------------------------

func _stopping() -> void:
	if Turns.due(_w, _f):
		_row(I18n.t("Tirar as luvas"), I18n.t("A última já foi"), "", "luvas")
	elif Turns.saying_bye(_w):
		_row(I18n.t("A próxima é a última"), I18n.t("Está anunciado. O ginásio vem por você"), "", "espera")
	else:
		_row(I18n.t("Mais uma, a última"), I18n.t("Anuncia agora. A bolsa fixa sobe e o público vai"), "", "adeus")
	if _f.bout_id < 0:
		_row(I18n.t("Parar hoje"), I18n.t("Sem luta de despedida"), "", "hoje")
	_row(I18n.t("Mudar de ideia") if Turns.saying_bye(_w) else I18n.t("Seguir lutando"), I18n.t("Quem anunciou volta atrás com a cara no chão") if Turns.saying_bye(_w) else I18n.t("A decisão espera"), "", "fica")


func _numbers() -> Array:
	var out: Array = []
	var y := roundi((_w.week - int(_w.athlete.get("start", _w.week))) / 52.0)
	if y > 0:
		out.append(Fmt.plural(y, "ano", "anos") + " " + I18n.t("nesta vida"))
	if _f.titles_won > 0:
		out.append(Fmt.plural(_f.titles_won, "cinturão", "cinturões"))
	var fast := int(_f.record.get("ko_w", 0)) + int(_f.record.get("sub_w", 0))
	if fast > 0:
		out.append(I18n.t("%d antes da decisão") % fast)
	out.append(I18n.t("%s em bolsas") % Fmt.money(Fortuna.career_total(_f)))
	return out


func _show_stop(k: String) -> void:
	if _photo == null:
		_put(_me())
	var signs: Array = Turns.signs(_w, _f)
	var lines := [", ".join(_numbers()) + "."]
	if not signs.is_empty():
		lines.append(I18n.t("O corpo diz: %s.") % ", ".join(signs))
	_plate.bare_text(I18n.t("%d anos") % _w.age_of(_f), _f.record_text(), lines, _big())
	match k:
		"luvas":
			_foot.add_child(_action(I18n.t("Tirar as luvas"), func() -> void: UIManager.push("farewell")))
		"adeus":
			_foot.add_child(_action(I18n.t("Anunciar a última luta"), func() -> void:
				Turns.announce(_w, _f)
				_save()
				refresh()))
		"hoje":
			_foot.add_child(_action(I18n.t("Parar hoje"), func() -> void:
				UIManager.confirm(I18n.t("Parar de lutar?"), I18n.t("O cartel fecha em %s.") % _f.record_text(), I18n.t("Parar"), func() -> void:
					Turns.stop(_w, _f)
					_save()
					_photo_reset()
					_open("depois"))))
		"fica":
			_foot.add_child(_action(I18n.t("Voltar atrás") if Turns.saying_bye(_w) else I18n.t("Seguir lutando"), func() -> void:
				if Turns.saying_bye(_w):
					Turns.take_back(_w, _f)
					_save()
				UIManager.back()))


func _photo_reset() -> void:
	if _photo != null:
		remove_child(_photo)
		_photo.queue_free()
	_photo = null


# --- Depois -------------------------------------------------------------------------------------

func _paths() -> void:
	var now := String(Turns.state(_w).get("rumo", ""))
	for k: String in Turns.PATHS:
		if now != "" and k != now and not (now != "academia" and k == "academia"):
			continue
		var why := Turns.path_block(_w, _f, k) if k != now else ""
		_row(I18n.t(String(Turns.PATHS[k][0])) if k != "tecnico" else _g("{Técnico|Técnica}"), why if why != "" else _g(String(Turns.PATHS[k][1])), Fmt.money(Turns.GYM_COST) if k == "academia" and now != k else "", k, why != "")
	if Turns.back_block(_w, _f) == "":
		_row(I18n.t("Voltar a lutar"), I18n.t("Dez semanas até estar pronto"), "", "volta")


func _show_path(k: String) -> void:
	if _photo == null:
		_put(_me())
	var fim: Dictionary = Turns.state(_w).get("fim", {})
	var how: String = {"vitoria": I18n.t("Saiu vencendo"), "derrota": I18n.t("Saiu de pé")}.get(String(fim.get("como", "")), I18n.t("Parou em %s") % GameWorld.week_short(_f.retired_week))
	_plate.bare_text(how, _f.record_text(), [", ".join(_numbers()) + "."], _big())
	if k == "volta":
		_foot.add_child(_action(I18n.t("Voltar a lutar"), func() -> void:
			var no := Turns.come_back(_w, _f)
			if no != "":
				UIManager.toast(no, UIColors.RED)
				return
			_save()
			UIManager.goto("hub")))
		return
	var now := String(Turns.state(_w).get("rumo", ""))
	if now == k:
		_foot.add_child(_action(I18n.t("Seguir com alguém novo"), _open.bind("aluno")))
		return
	if now == "":
		_foot.add_child(_action(I18n.t("Seguir com alguém novo"), _open.bind("aluno"), false))
	if Turns.path_block(_w, _f, k) == "":
		_foot.add_child(_action(I18n.t("Começar assim"), func() -> void:
			Turns.choose(_w, _f, k)
			_save()
			_at = 0
			refresh()))


# --- Quem vem agora ------------------------------------------------------------------------------

func _heirs() -> void:
	var blood := People.one(_w, "irmao")
	for o: Fighter in Turns.heirs(_w, _f):
		var from := I18n.t("Da sua família") if o.id == int(blood.get("fid", -1)) else (I18n.t("Da sua academia") if o.team_id == int(_w.athlete.get("home", -1)) else DataDB.nation_name(o.nation))
		_row(o.display_name(), "%s, %s" % [from, Matchmaker.division_name(o.division).to_lower()], I18n.t("%d anos") % _w.age_of(o), o)
	if _items.is_empty():
		_put(_me())
		_plate.bare_text("", I18n.t("Ninguém por enquanto"), [], _big())


func _show_heir(o: Fighter) -> void:
	_put(AthletePoster.of_athlete(_w, o))
	var best: Array = Array(Fighter.ATTRS).duplicate()
	best.sort_custom(func(a: String, b: String) -> bool: return o.a(a) > o.a(b))
	var lines := [I18n.t("O melhor: %s e %s.") % [_skill(best[0]), _skill(best[1])],
		I18n.t("O que falta: %s.") % _skill(best.back())]
	if String(_f.vida.get("path", "")) in ["tecnico", "academia"]:
		lines.append(I18n.t("%s fica no canto.") % _f.short_name())
	_plate.bare_text(o.record_text() if o.fights() > 0 else I18n.t("Ainda sem estreia"), o.last if o.last != "" else o.first, lines, _big())
	_foot.add_child(_action(I18n.t("Viver a carreira de %s") % o.first, _take.bind(o)))


func _skill(k: String) -> String:
	var t := I18n.t(String(Fighter.ATTR_NAMES[k]))
	return t if k == "qi" else t.to_lower()


func _take(o: Fighter) -> void:
	UIManager.confirm(I18n.t("Seguir com %s?") % o.short_name(), I18n.t("A carreira de %s fica guardada no mundo. Daqui em diante o controle é de %s.") % [_f.short_name(), o.short_name()], I18n.t("Seguir"), func() -> void:
		if _busy:
			return
		_busy = true
		await UIManager.busy(I18n.t("Passando as luvas"))
		var ok := Turns.pass_on(_w, _f, o)
		_busy = false
		if ok:
			_save()
		UIManager.busy_done()
		if ok:
			UIManager.restart_career()
		else:
			UIManager.toast("O atleta está indisponível.", UIColors.RED))


# --- Onde fica cada coisa -----------------------------------------------------------------------

func _arrange() -> void:
	if _f == null or _photo == null or size.x < 200.0 or size.y < 200.0:
		return
	var foot_h := _foot.get_combined_minimum_size().y if _foot.get_child_count() > 0 else 0.0
	if _side:
		var edge := 28.0 if size.y > 640.0 else 18.0
		var left := roundf(size.x * 0.52)
		var room := left - edge * 2.0
		_photo.position = Vector2(edge, edge)
		_photo.size = Vector2(room, size.y - edge * 2.0)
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
		var tall := clampf(size.y - low - foot_h - rows_h - 66.0, 210.0, 560.0)
		_photo.position = Vector2(side, 8)
		_photo.size = Vector2(w, tall)
		_plate.position = Vector2(side, tall + 18.0)
		_plate.size = Vector2(w, low)
		_foot.position = Vector2(side, size.y - foot_h - 18.0)
		_foot.size = Vector2(w, foot_h)
		var y := tall + low + 30.0
		_scroll.position = Vector2(side - 14.0, y)
		_scroll.size = Vector2(w + 28.0, maxf(60.0, size.y - 28.0 - y - foot_h))
