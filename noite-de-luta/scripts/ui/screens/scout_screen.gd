extends BaseScreen
## Pesquisa esportiva. Nenhuma foto baixada entra no gerador ou no histórico.
const Catalog := preload("res://scripts/generation/scout_catalog.gd")
const ArchiveRoutes := preload("res://scripts/ui/components/archive_routes.gd")
const Fetcher := preload("res://scripts/generation/record_fetcher.gd")
const Edit := preload("res://scripts/systems/career_edit.gd")
const Preview := preload("res://scripts/ui/components/athlete_preview.gd")
const GROUPS := {"boxe":"Boxe", "kickboxing":"Chutes", "wrestling":"Quedas", "nogi":"Finalização"}
const METRICS := {"slpm":"Golpes conectados / min", "sapm":"Recebidos / min", "str_acc":"Precisão em pé", "str_def":"Defesa em pé", "td_avg":"Quedas / 15 min", "td_acc":"Acerto de quedas", "td_def":"Defesa de quedas", "sub_avg":"Tentativas de finalização / 15 min", "ctrl_share":"Tempo de controle"}
var _athlete: Fighter
var _service := Fetcher.new()
var _row := {}
var _report := {}
var _tab := "style"
var _query := ""
var _form: LineEdit
var _results: VBoxContainer
var _online: Array = []
var _message := ""
var _busy := false
var _page := 12
var _history_limit := 8
var _skills := true
var _stance := true
var _mode := ""
var _div := "M77"
var _age := "25"
var _level := "68"
var _beginner := false
var _seed := 0
var _nation := ""
var _base := ""
var _draft: GameWorld
var _ready_form := false



## 3.48: aberta pelo Editor do Mundo Real, a tela lê o mundo do editor, não a carreira.
func world() -> GameWorld:
	var d: Variant = params.get("desk") if params != null else null
	return d if d is GameWorld else super.world()

func setup(p: Dictionary) -> void:
	super.setup(p)
	show_nav = false
	max_content_width = 880.0
	add_child(_service)
	_seed = hash([Time.get_ticks_usec(), "novo atleta"])
	if p.has("actor"):
		_athlete = p.actor
	elif p.has("id") and world() != null:
		_athlete = world().fighter(int(p.id))
	if p.get("create", false):
		_mode = "new"
	elif _athlete != null and RealWorld.is_real_fighter(_athlete):
		_row = Catalog.for_fighter(_athlete)
		_query = _row.name


func refresh() -> void:
	var c := reset()
	screen_title = "Criar atleta" if _mode == "new" else "Pesquisa de MMA"
	screen_subtitle = ""
	if _mode == "new":
		_create(c)
	elif _row.is_empty():
		_library(c)
	else:
		_details(c)
	UIManager.refresh_chrome()


func _go() -> void:
	scroll().scroll_vertical = 0
	refresh()


func _library(c: VBoxContainer) -> void:
	c.add_child(UIKit.section_header("%s fichas" % Fmt.thousands(Catalog.size())))
	_form = LineEdit.new()
	_form.placeholder_text = "Nome" if MirrorWorld.ready() else "Nome, apelido ou link do UFCStats"
	_form.clear_button_enabled = true
	_form.custom_minimum_size.y = 82
	_form.max_length = 192
	_form.text = _query
	_form.editable = not _busy
	c.add_child(_form)
	var timer := Timer.new()
	timer.one_shot = true
	timer.wait_time = 0.19
	timer.timeout.connect(_list)
	_form.add_child(timer)
	_form.text_changed.connect(func(text: String):
		_query = text
		_page = 12
		_online.clear()
		_message = ""
		timer.start())
	_form.text_submitted.connect(func(_text: String):
		_form.release_focus()
		_list())
	var actions := UIKit.hbox(10)
	var web := UIKit.button("Buscar online", "PrimaryButton", _search, "globe")
	var photos := UIKit.button("Fotos", "GhostButton", _gallery, "user")
	for b: Button in [web, photos]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.disabled = _busy
		actions.add_child(b)
	actions.visible = not MirrorWorld.ready()
	c.add_child(actions)
	_results = UIKit.vbox(12)
	c.add_child(_results)
	_list()


func _list() -> void:
	if not is_instance_valid(_results):
		return
	UIKit.clear(_results)
	if _busy:
		_busy_row(_results)
		return
	if _message != "":
		_results.add_child(UIKit.label(_message, "Muted", true))
	var local := Catalog.find(_query, _page + 1)
	var hits := _online if not _online.is_empty() else local
	if hits.is_empty():
		_results.add_child(UIKit.label("Sem resultados." if MirrorWorld.ready() else "Sem resultado local. Confira a grafia ou busque online.", "Body", true))
		return
	_results.add_child(UIKit.label("UFCStats · internet" if not _online.is_empty() else "Elenco e arquivo local", "Muted"))
	var cards := []
	for r: Dictionary in hits.slice(0, _page):
		var e: Dictionary = r.get("entry", {})
		var line := PackedStringArray()
		if r.has("div"):
			line.append(Matchmaker.division_short(r.div))
		if r.has("dob"):
			line.append(String(r.dob).left(4))
		if r.has("weight_kg"):
			line.append(Fmt.kg(float(r.weight_kg)))
		if int(r.get("n", 0)) > 0:
			line.append(Fmt.plural(int(r.n), "luta", "lutas"))
		if line.is_empty():
			line.append(String(r.get("nickname", r.id)))
		var trailing: Control
		if e.has("pais"):
			trailing = UIKit.flag(e.pais, 46)
		cards.append(UIKit.menu_row("user", String(r.name), " · ".join(line), _open.bind(r, not _online.is_empty()), trailing))
	_results.add_child(UIKit.menu_group(cards))
	if hits.size() > _page:
		_results.add_child(UIKit.button("Ver mais", "GhostButton", func():
			_page += 12
			_list()))
	if not _online.is_empty():
		_results.add_child(UIKit.button("Voltar ao arquivo", "GhostButton", func():
			_online.clear()
			_list()))


func _open(r: Dictionary, fetch_online := false) -> void:
	_row = r.duplicate()
	_history_limit = 8
	_message = ""
	_tab = "style"
	_skills = true
	_stance = true
	if fetch_online:
		_update_record()
	else:
		_go()


func _busy_row(c: VBoxContainer) -> void:
	c.add_child(UIKit.label("Consultando o UFCStats…", "Muted"))
	c.add_child(UIKit.button("Cancelar", "GhostButton", _service.cancel))


func _search() -> void:
	if _busy:
		return
	var uid := Fetcher.fighter_id(_query)
	if not uid.is_empty():
		_open({"id":uid, "name":uid}, true)
		return
	if _query.strip_edges().length() < 2:
		UIManager.toast("Digite pelo menos duas letras.")
		return
	_online.clear()
	_busy = true
	_go()
	var found := await _service.search(_query)
	if not is_inside_tree():
		return
	_busy = false
	_online = found
	_message = "" if not found.is_empty() else _problem()
	_go()


func _problem() -> String:
	match _service.last_error:
		"cancelled": return "Consulta cancelada."
		"ambiguous": return "Há homônimos. Confira peso, ano e o link da ficha."
		"not_found": return "Nenhuma ficha encontrada."
		"invalid": return "Confira o nome ou o link do UFCStats."
	return "Consulta indisponível. Os dados no aparelho foram mantidos."


func _update_record() -> void:
	if _busy:
		return
	var key := Fetcher.fighter_id(String(_row.get("id", "")))
	if key.is_empty():
		_query = _row.name
		_row = {}
		_search()
		return
	_busy = true
	_message = ""
	_go()
	var web := await _service.fetch(key)
	if not is_inside_tree():
		return
	_busy = false
	if web.is_empty():
		_message = _problem()
		if _row.name == key:
			_row = {}
	else:
		_row = Catalog.combine(_row, web)
		_history_limit = 8
	_go()


func _gallery() -> void:
	if _busy:
		return
	var name_text := String(_row.get("name", _query))
	var p := {"name":name_text}
	if _athlete != null and not params.get("studio", false) and not _row.is_empty() and (_athlete.first + " " + _athlete.last).strip_edges() == name_text:
		p = {"id":_athlete.id}
	UIManager.push("photo_gallery", p)


func _another() -> void:
	_message = ""
	_online.clear()
	_row = {}
	_page = 12
	_query = ""
	_go()


func _details(c: VBoxContainer) -> void:
	if _busy:
		_busy_row(c)
		return
	var e: Dictionary = _row.get("entry", {})
	_report = Catalog.analyze(_row, _athlete)
	var hero := UIKit.card("Card", 8)
	var name_row := UIKit.hbox(10)
	if e.has("pais"):
		name_row.add_child(UIKit.flag(e.pais, 56))
	var name_label := UIKit.label(_row.name, "Section", true)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_row.add_child(name_label)
	hero.add_child(name_row)
	var text := String(_row.get("nickname", ""))
	if e.get("academia", "") != "":
		text += ("   ·   " if text != "" else "") + str(e.academia)
	if text != "":
		hero.add_child(UIKit.label(text, "Muted", true))
	var form := UIKit.hbox(8)
	var last := String(_row.get("form", "")).right(5)
	for code in last:
		form.add_child(UIKit.badge(code, UIColors.GREEN if code == "V" else (UIColors.RED if code == "D" else UIColors.MUTED), 26, 40))
	if not last.is_empty():
		form.add_child(UIKit.label("Mais recente →", "Small"))
		hero.add_child(form)
	c.add_child(UIKit.card_panel(hero))
	var actions := UIKit.hbox(8)
	for item: Array in [["Buscar", _another], ["Atualizar", _update_record], ["Fotos", _gallery]]:
		if MirrorWorld.ready() and item[1] != _another:
			continue
		var b := UIKit.button(item[0], "GhostButton", item[1])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		actions.add_child(b)
	c.add_child(actions)
	if not _message.is_empty():
		c.add_child(UIKit.label(_message, "Muted", true))
	var tabs := [["style","Estilo"], ["bio","Perfil"], ["history","Lutas"]]
	c.add_child(UIKit.segment(tabs, _tab, func(k: String):
		_tab = k
		_go()))
	match _tab:
		"bio": _bio(c, e)
		"history": _history(c)
		_: _style(c)
	var source: String = {"mirror":"UFCStats · espelho Greco1899", "ufcstats":"UFCStats · site"}.get(_row.get("source", ""), "UFCStats · arquivo no aparelho" if _row.has("recent") else "Elenco no aparelho")
	if MirrorWorld.ready():
		source = "Elenco e arquivo local"
	if _row.get("local_history", false):
		source += " · histórico local"
	if _row.has("last"):
		source += "  /  " + _date(_row.last)
	c.add_child(UIKit.label(source, "Small", true))
	if not MirrorWorld.ready() and _row.get("id", "") != "":
		c.add_child(UIKit.label("ID   " + str(_row.id), "Small", true))
	if _row.get("ambiguous", false):
		c.add_child(UIKit.label("Nome compartilhado. Resultados sem identificação segura ficam de fora.", "Small", true))
	if _report.can_apply and _athlete != null:
		footer().add_child(UIKit.button("Comparar estilo", "PrimaryButton", _compare, "tactics"))
	elif _report.can_apply and world() != null:
		footer().add_child(UIKit.button("Criar com este estilo", "PrimaryButton", _from_profile, "tactics"))


func _style(c: VBoxContainer) -> void:
	if not _report.ok:
		c.add_child(UIKit.label("Sem amostra suficiente. Atualize a ficha ou consulte o perfil.", "Muted", true))
		return
	var block := UIKit.card("Card", 10)
	block.add_child(UIKit.colored(_report.label, UIColors.GOLD, "Section", true))
	block.add_child(UIKit.label(_report.summary, "Body", true))
	block.add_child(UIKit.kv(Fmt.plural(int(_report.n), "luta", "lutas"), "Confiança %d%%" % _report.confidence))
	for k: String in GROUPS:
		var required: Array = {"boxe":["slpm","leg_share"], "kickboxing":["leg_share"], "wrestling":["td_avg"], "nogi":["sub_avg"]}[k]
		if _report.scores.has(k) and _report.metrics.has_all(required):
			var score := int(_report.scores[k])
			block.add_child(UIKit.kv(GROUPS[k], str(score)))
			block.add_child(UIKit.bar(score, 100, UIColors.GOLD if _report.base == k else UIColors.BLUE, 12))
	c.add_child(UIKit.card_panel(block))
	for m: String in _report.warnings:
		c.add_child(UIKit.colored(m, UIColors.ORANGE, "Small", true))
	for m: String in _report.reasons:
		c.add_child(UIKit.label(m, "Body", true))
	var rates := UIKit.card("Card", 10)
	for k: String in METRICS:
		if _report.metrics.has(k):
			var val := float(_report.metrics[k])
			var text := "%d%%" % roundi(val * 100.0) if k.ends_with("_def") or k.ends_with("_acc") or k.ends_with("_share") else ("%.2f" % val).replace(".", ",")
			rates.add_child(UIKit.kv(METRICS[k], text))
	c.add_child(UIKit.card_panel(rates))


static func _date(s: String) -> String:
	var parts := s.split("-")
	return "%s/%s/%s" % [parts[2], parts[1], parts[0]] if parts.size() == 3 else s


func _bio(c: VBoxContainer, e: Dictionary) -> void:
	var b := UIKit.card("Card", 12)
	var stance := Catalog.guard_for(_row)
	var values := {
		"País":DataDB.nation_name(e.pais) if e.has("pais") else "",
		"Cidade":e.get("cidade", ""),
		"Nascimento":_date(str(_row.get("dob", e.get("nascimento", "")))),
		"Cartel do elenco":e.get("cartel", ""),
		"Estilo do elenco":Styles.name(e.estilo) if e.has("estilo") else "",
		"Guarda":Edit.display("stance", stance) if stance != "" else ""}
	for k: String in values:
		if values[k] != "":
			b.add_child(UIKit.kv(k, str(values[k])))
	for item: Array in [["height_cm","altura","Altura"], ["reach_cm","envergadura","Envergadura"], ["weight_kg","peso_ficha","Peso na ficha"]]:
		var val := float(_row.get(item[0], e.get(item[1], 0)))
		if val > 0:
			b.add_child(UIKit.kv(item[2], Fmt.kg(val) if item[0] == "weight_kg" else "%d cm" % roundi(val)))
	if _row.has_all(["wins","losses","draws"]):
		b.add_child(UIKit.kv("Cartel no site", "%d–%d–%d" % [_row.wins, _row.losses, _row.draws]))
	if b.get_child_count() == 0:
		b.add_child(UIKit.label("Ficha incompleta. Tente atualizar.", "Muted", true))
	c.add_child(UIKit.card_panel(b))
	if e.get("bio") is Array:
		for line: Variant in e.bio:
			if line is String:
				c.add_child(UIKit.label(line, "Body", true))


func _history(c: VBoxContainer) -> void:
	var recent: Array = _row.get("recent", [])
	if recent.is_empty():
		c.add_child(UIKit.label("Sem resultados verificados nesta ficha.", "Muted", true))
		return
	var history: Array = _row.get("history", [])
	c.add_child(UIKit.section_header("%d registros no UFC" % recent.size()))
	for pos in mini(_history_limit, recent.size()):
		var i := recent.size() - 1 - pos
		var r: Array = recent[i]
		if r.size() < 6:
			continue
		var b := UIKit.card("Card", 6)
		var h := UIKit.hbox(10)
		h.add_child(UIKit.badge(r[1], UIColors.GREEN if r[1] == "V" else (UIColors.RED if r[1] == "D" else UIColors.MUTED), 24, 42))
		var label := UIKit.label(str(r[2]), "Section", true)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(label)
		b.add_child(h)
		b.add_child(UIKit.kv(_date(r[0]), "%s · R%d · %s" % [r[3], int(r[4]), r[5]]))
		if r.size() >= 7:
			b.add_child(UIKit.label(r[6], "Small", true))
		var v: Dictionary = history[i] if i < history.size() and history.size() == recent.size() and not _row.get("local_history",false) else {}
		if r.size() >= 11:
			v = {"sig":r[7],"opp_sig":r[8],"td":r[9],"opp_td":r[10]}
		if v.has_all(["sig","opp_sig","td","opp_td"]):
			b.add_child(UIKit.label("Golpes  %d × %d     Quedas  %d × %d" % [v.sig, v.opp_sig, v.td, v.opp_td], "Body", true))
		if v.get("detail","") != "":
			b.add_child(UIKit.label(v.detail, "Small", true))
		var tap := UIKit.tap_row(b, ArchiveRoutes.from_scout.bind(String(_row.get("id", "")), String(_row.name), r), "Card")
		tap.find_child("Tap", true, false).accessibility_name = String(r[2])
		c.add_child(tap)
	if _history_limit < recent.size():
		c.add_child(UIKit.button("Ver mais lutas", "GhostButton", func():
			_history_limit += 12
			refresh()))


func _compare() -> void:
	var v := UIKit.vbox(14)
	v.add_child(UIKit.label(_athlete.display_name(), "Section", true))
	v.add_child(UIKit.label("Estilo sugerido pelos dados de %s" % _row.name, "Muted", true))
	var current := Edit.athlete_values(world(), _athlete)
	var values := Catalog.draft_changes(_report, _row, _athlete, true, true)
	for k: String in values:
		if k in ["base","base2","stance"]:
			v.add_child(UIKit.kv(Edit.label(k), Edit.display(k, values[k]), UIColors.GOLD))
		elif int(current[k]) != int(values[k]):
			v.add_child(UIKit.kv(Edit.label(k), "%d   →   %d" % [int(current[k]),int(values[k])]))
	if not _report.attrs.is_empty():
		var attrs := CheckBox.new()
		attrs.text = "Atributos estimados"
		attrs.button_pressed = _skills
		attrs.toggled.connect(func(on: bool): _skills = on)
		v.add_child(attrs)
	if values.has("stance"):
		var stance := CheckBox.new()
		stance.text = "Guarda da ficha"
		stance.button_pressed = _stance
		stance.toggled.connect(func(on: bool): _stance = on)
		v.add_child(stance)
	v.add_child(UIKit.button("Levar ao editor", "PrimaryButton", _use_style))
	v.add_child(UIKit.button("Voltar", "GhostButton", UIManager.close_modal))
	UIManager.show_modal(v, true)


func _use_style() -> void:
	var values := Catalog.draft_changes(_report, _row, _athlete, _skills, _stance)
	UIManager.close_modal()
	if params.has("accept"):
		var accept: Callable = params.accept
		if accept.is_valid() and UIManager.back():
			accept.call(values)
	else:
		UIManager.replace("career_editor", {"fighter":_athlete.id, "proposta":values, "tab":"estilo"})


func _from_profile() -> void:
	_mode = "new"
	_div = String(_row.get("div", _div))
	_base = _report.base
	_go()


func _create(c: VBoxContainer) -> void:
	if _draft == null:
		_draft = Catalog.prepare(world(), _div, int(_level), int(_age), _beginner, _seed, _nation, _base)
		if _draft == null:
			return
	var f := _draft.fighter(_draft.next_id)
	if not _row.is_empty() and not _ready_form:
		var report := Catalog.analyze(_row, f)
		Edit._apply_athlete(_draft, f, Catalog.draft_changes(report, _row, f, _skills, _stance))
		_ready_form = true
	var preview := Preview.new()
	preview.custom_minimum_size.y = clampf(UILayout.viewport.y * 0.27, 300.0, 440.0)
	c.add_child(preview)
	preview.show_athlete(_draft, f, "estilo", 0, "maos", Edit.athlete_values(_draft, f))
	var head := UIKit.hbox(8)
	var category := UIKit.button(Matchmaker.division_short(_div), "GhostButton", _division)
	var art := UIKit.button(Styles.short(f.base), "GhostButton", _arts)
	for btn: Button in [category, art]:
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(btn)
	c.add_child(head)
	c.add_child(UIKit.menu_row("globe", DataDB.nation_name(f.nation), f.city, _countries, UIKit.flag(f.nation, 48)))
	if not _row.is_empty():
		c.add_child(UIKit.label("Referência de estilo   ·   " + _row.name, "Muted", true))
	c.add_child(UIKit.segment([["pro","Profissional"],["new","Amador"]],"new" if _beginner else "pro",func(k: String):
		_beginner = k == "new"
		_regenerate()))
	c.add_child(UIKit.kv("Idade", "%d anos" % int(_age)))
	c.add_child(UIKit.segment([["19","19"],["22","22"],["25","25"],["29","29"],["34","34"],["39","39"]],_age,func(k: String):
		_age = k
		_regenerate()))
	c.add_child(UIKit.kv("Nível inicial", str(f.level())))
	c.add_child(UIKit.segment([["46","Local"],["58","Regional"],["68","Nacional"],["80","Elite"]],_level,func(k: String):
		_level = k
		_regenerate()))
	c.add_child(UIKit.button("Gerar outra pessoa", "GhostButton", func():
		_seed += 1
		_regenerate(), "swap"))
	var fixed := footer()
	fixed.add_child(UIKit.button("Editar e revisar", "PrimaryButton", func():
		UIManager.replace("career_editor", {"fighter":f.id, "studio":_draft})))


func _regenerate() -> void:
	_draft = null
	_ready_form = false
	refresh()


func _division() -> void:
	var v := UIKit.vbox(10)
	v.add_child(UIKit.label("Categoria", "Section"))
	for sex: String in ["m","f"]:
		v.add_child(UIKit.label("Masculino" if sex == "m" else "Feminino", "Muted"))
		var choices := []
		for div: Dictionary in DataDB.divisions():
			if div.sex == sex:
				choices.append([div.id, div.name + " · " + Fmt.kg(div.limit_kg)])
		v.add_child(UIKit.option_grid(choices, _div, func(k: String):
			UIManager.close_modal()
			_div = k
			_regenerate()))
	UIManager.show_modal(v, true)


func _countries() -> void:
	var box := UIKit.vbox(8)
	var field := LineEdit.new()
	field.placeholder_text = "Buscar país"
	field.clear_button_enabled = true
	field.custom_minimum_size.y = 72
	box.add_child(field)
	var options := []
	var choices: Array = DataDB.nations_doc().nations.keys()
	choices.sort_custom(func(a: String,b: String): return DataDB.nation_name(a) < DataDB.nation_name(b))
	choices.push_front("")
	for key: String in choices:
		var label := DataDB.nation_name(key) if key != "" else "Sortear"
		var btn := UIKit.button(label, "InkButton" if _nation == key else "GhostButton", func():
			UIManager.close_modal()
			_nation = key
			_regenerate())
		options.append([btn,RealPhotos.slug(label, key)])
		box.add_child(btn)
	field.text_changed.connect(func(s: String):
		for pair: Array in options:
			pair[0].visible = String(pair[1]).contains(RealPhotos.slug(s,"")))
	UIManager.show_modal(box, true)


func _arts() -> void:
	var v := UIKit.vbox(12)
	v.add_child(UIKit.label("Arte principal", "Section"))
	var choices := [["","Sortear"]]
	for id: String in Styles.bases():
		choices.append([id,Styles.name(id)])
	v.add_child(UIKit.option_grid(choices, _base, func(k: String):
		UIManager.close_modal()
		_base = k
		_row = {}
		_regenerate()))
	UIManager.show_modal(v, true)
