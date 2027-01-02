extends "res://tools/ranking_event_layout_runner.gd"
## Para --night, use XDG_DATA_HOME=$(mktemp -d /tmp/cage-test.XXXXXX).
## godot --resolution 390x844 -s res://tools/design_shots.gd -- --runner=visual_career_runner --out=DIR

const Tela := preload("res://tools/tela.gd")


## A cor em que a letra se apoia: a da caixa, a da fita ou, sem caixa, a da página.
func _ground(box: StyleBox) -> Color:
	if box is StyleBoxFlat:
		return (box as StyleBoxFlat).bg_color
	return (box as TapeBox).color if box is TapeBox else UIColors.BG


func _themes() -> void:
	for path: String in ["res://assets/theme/main_theme.tres", "res://assets/theme/dark_theme.tres"]:
		var th: Theme = load(path)
		var paper := UIColors.L_BG if path.contains("main") else UIColors.D_BG
		for role: String in ["Small", "Section", "Caps", "Kicker", "Value"]:
			var ink := th.get_color(&"font_color", role)
			_check(UIColors.contrast(ink, paper) >= 4.5, path + " · contraste em " + role)
		for role: String in ["PrimaryButton", "InkButton", "GhostButton"]:
			var bg := _ground(th.get_stylebox(&"normal", role))
			_check(UIColors.contrast(th.get_color(&"font_color", role), bg) >= 4.5, path + " · contraste de " + role)
		for role: String in ["Title", "Screen", "TabButton", "PrimaryButton"]:
			var font := th.get_font(&"font", role)
			for glyph: String in "ORGANIZAÇÃO · MÉDIO · PÔR · SAÍDA":
				_check(font.has_char(glyph.unicode_at(0)), path + " · caractere " + str(glyph) + " em " + role)


func _ready() -> void:
	_themes()
	var night := "--night" in OS.get_cmdline_user_args()
	if night and (GameManager.any_save() or not OS.get_user_data_dir().contains("/cage-test.")):
		push_error("Use XDG_DATA_HOME temporário e vazio em cage-test.XXXXXX")
		get_tree().quit(1)
		return
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(5)
	await UIManager.screens_ready()
	UIManager.goto("menu")
	await _frames(10)
	await _capture("menu")
	AppSettings.real_ufc = true
	RealWorld.pending = true
	var w := Org.new_career("UFC", "UFC", "USA", Color.RED, Color.BLACK, 50000000., 2027, "Las Vegas", "UFC APEX", true)
	Tutorial.skip(w)
	GameManager.world = w
	RealWorld.sync(w)
	_check(Org.president(w) == "Dana White", "Presidência padrão")
	var state := w.rng.state
	var ev: FightEvent = Org.upcoming_events(w).front()
	var f := History.fighter_of(w, "jones")
	for item in [["hub"], ["org"], ["inbox"], ["events"], ["org_event", {"id":ev.id}], ["talentos", {"ufc":true}], ["ufc_roster", {"career":true}], ["secoes"]]:
		UIManager.goto(item[0], item[1] if item.size() > 1 else {})
		await get_tree().create_timer(0.6).timeout
		await _capture(item[0])
		if item[0] == "hub":
			await _tap("Lendas")
			_check(UIManager.current().get("focus") == "legends", "Atalho de lendas")
		if item[0] == "talentos":
			var hits: Array = UIManager.current().get("hits")
			if not hits.is_empty():
				UIManager.push("talentos", {"id":hits[0].id})
				await _frames(5)
				await _capture("perfil")
		if item[0] == "org_event":
			await _tap("Horários e regras")
			_check(UIManager.has_modal(), "Agenda da transmissão")
			UIManager.close_modal()
		if item[0] == "org":
			await _tap("O que mexe no prestígio")
			_check(UIManager.has_modal(), "Ajuda do prestígio")
			UIManager.close_modal()
	UIManager.goto("talentos", {"ufc":true})
	await _frames()
	await _tap("Lendas")
	await _capture("lendas")
	UIManager.push("fighter", {"id":f.id})
	await _frames()
	await _tap("Conversar sobre retorno")
	await _capture("categoria")
	await _tap(Matchmaker.division_title("M120"))
	await _capture("duracao")
	await _tap("Duas lutas pelo UFC")
	await _capture("proposta")
	await _tap("Cancelar")
	_check(w.rng.state == state and f.retired, "Consulta sem alterar carreira")
	UIManager.goto("rankings", {"div":"M70"})
	await _frames(6)
	await _tap("Radar")
	await _capture("radar")
	for group: String in ["Em alta", "Merecem chance", "vitórias seguidas"]:
		_check(Tela.has(UIManager.current(), group), "Radar com " + group)
	UIManager.current().scroll().scroll_vertical = 99999
	await _frames()
	await _capture("hype")
	await _tap("Onde procurar")
	await _tap("Fora da liga")
	_check(UIManager.current().get("_scope") == "outside", "Radar fora da liga")
	for d: Dictionary in DataDB.divisions():
		if d.sex == "f":
			await _tap(Matchmaker.division_short(String(d.id)))
			break
	_check(String(UIManager.current().get("_sex")) == "f", "Radar de uma categoria feminina")
	await _capture("radar_fora")
	await _tap("Lista")
	_check(UIManager.current().get("_view") == "lista", "Saída do Radar")
	_check(w.rng.state == state, "Radar sem alterar a simulação")
	UIManager.goto("fighter", {"id":w.champions["M70"]})
	await _frames(6)
	await _capture("champ")
	if night:
		UIManager.goto("org")
		await _frames(6)
		var chair: OptionRow = null
		for row: OptionRow in UIManager.current().find_children("*", "OptionRow", true, false):
			if row.title == I18n.t("Presidente"):
				chair = row
		_check(chair != null, "Escolha do presidente")
		if chair != null:
			chair.nudge(1)
			_check(Org.president(w) != "Dana White", "Mandato pessoal")
			chair.nudge(-1)
			_check(Org.president(w) == "Dana White", "Volta à presidência padrão")
		w.week = ev.week
		UIManager.goto("night", {"id":ev.id})
		await _frames(6)
		await _capture("simular")
		var queue := Org.event_bouts(w, ev)
		var first: Bout = queue.front()
		await _tap("Simular próxima")
		await _frames(10)
		_check(first.status == "feita" and not UIManager.has_modal(), "Resultado direto no card")
		await _capture("resultado")
		for row: BaseButton in UIManager.current().find_children("*", "BaseButton", true, false):
			if row is CardBill.Row and row.accessibility_name.contains(w.fighter(first.a).short_name()) and row.accessibility_name.contains(w.fighter(first.b).short_name()):
				row.pressed.emit()
				break
		await _frames(4)
		_check(UIManager.has_modal(), "Detalhes opcionais da luta")
		await _capture("detalhes")
		UIManager.close_modal()
		await _frames()
		var athlete := w.fighter(first.a)
		_check(" vs. " in RealOrgs.history_title(w, athlete.history.back()), "Histórico com a principal")
		UIManager.push("fighter", {"id":athlete.id})
		await _frames(8)
		await _capture("ultima")
		await _tap("Última luta")
		await _frames(8)
		_check(UIManager.has_modal(), "Acesso direto à lista")
		var page: Node = UIManager.top_modal() if UIManager.has_modal() else UIManager.current()
		var label := page.find_child("FightEventTitle", true, false) as Label
		_check(label != null and " vs. " in label.text and label.get_visible_line_count() > 0, "Nome do evento na ficha")
		var loaded := Fighter.from_dict(athlete.to_dict())
		_check(loaded.history.back().get("bill", "") == RealOrgs.title_of(w, ev), "Nome gravado no histórico")
		await _capture("historico")
		UIManager.close_all_modals()
		await _frames()
		UIManager.push("fight", {"bout": first.id, "spectator": true})
		await _frames(8)
		await _capture("luta")
	UIManager.goto("menu")
	await _frames()
	UIManager.close_all_modals()
	GameManager.world = null
	RealWorld.sync(null)
	main.queue_free()
	await _frames(3)
	UIManager.stack.clear()
	UIManager.stacks.clear()
	UIManager.main = null
	print("Carreira · %d falhas" % fails)
	get_tree().quit(int(fails > 0))
