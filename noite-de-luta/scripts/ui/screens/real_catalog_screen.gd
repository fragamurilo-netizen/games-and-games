extends BaseScreen
const Catalog := preload("res://scripts/systems/real_catalog.gd")
const Routes := preload("res://scripts/ui/components/archive_routes.gd")
const Archive := preload("res://scripts/systems/fight_archive.gd")
const Directory := preload("res://scripts/systems/ufc_directory.gd")
const Page := preload("res://scripts/ui/components/progressive_roster.gd")
var _archive_rows := []
var _filter := "all"
var query := ""
var section := "athletes"
var results: VBoxContainer

func setup(p: Dictionary) -> void:
	super.setup(p)
	section = String(p.get("section", "athletes"))
	query = String(p.get("query", ""))
	_filter = String(p.get("filter", "all"))
	show_nav = world() != null


func _stamp() -> String:
	return super._stamp() + "/" + str(Archive.revision)

func refresh() -> void:
	var c := reset()
	screen_title = "Arquivo do MMA"
	screen_subtitle = "Fontes e história • recorte " + String(Catalog.doc().checked_at)
	UIManager.refresh_chrome()
	if params.has("archive"):
		_dossier(c, params.archive)
		return
	# A enciclopédia factual, as URLs e os nomes civis pertencem ao mundo real.
	# No espelho, a mesma rota sempre abre o arquivo dessa carreira.
	if section == "history" or MirrorWorld.is_mirror(world()):
		_directory(c)
		return
	var key := String(params.get("athlete", ""))
	var team := String(params.get("team", ""))
	if key != "":
		_profile(c, key)
		return
	if team != "":
		_team(c, team)
		return
	c.add_child(UIKit.menu_row("book", I18n.t("Histórico de lutas"), I18n.t("Buscar atletas e ver quem você acompanha"), UIManager.push.bind("real_catalog", {"section":"history"})))
	c.add_child(UIKit.label("A carreira no jogo é uma simulação. Este arquivo separa fatos documentados de registros legados ainda não revisados.", "Small", true))
	c.add_child(UIKit.segment([["athletes", "Atletas e arquivo"], ["teams", "Academias e equipes"]], section, func(s: String):
		section = s
		refresh()))
	var search := LineEdit.new()
	search.placeholder_text = "Buscar nome, equipe ou status"
	search.text = query
	search.clear_button_enabled = true
	search.custom_minimum_size.y = 52
	search.text_changed.connect(_search)
	c.add_child(search)
	results = UIKit.vbox(8)
	c.add_child(results)
	_search(query)

func _search(q: String) -> void:
	query = q
	UIKit.clear(results)
	var count := 0
	for key: String in Catalog.doc()[section]:
		var row: Dictionary = Catalog.doc()[section][key]
		var tags := String(row.name) + " " + " ".join(row.get("aliases", []))
		var found := Catalog.matches(row, q) if section == "athletes" else (q == "" or Catalog.UFCFold(tags).contains(Catalog.UFCFold(q)))
		if not found:
			continue
		count += 1
		# Lista limitada, busca sempre percorre o catálogo inteiro e mostra cobertura real.
		if count <= 40:
			var desc := Catalog.label(row) if section == "athletes" else (_kind_label(String(row.kind)) + " • " + String(row.city))
			if not bool(row.get("verified", false)):
				desc = "Legado • revisão pendente"
			results.add_child(UIKit.menu_row("book", String(row.name), desc, _open.bind(section, key)))
	results.add_child(UIKit.label("%d registros encontrados%s" % [count, " • refine a busca para ver além dos primeiros 40" if count > 40 else ""], "Small", true))

func _open(kind: String, key: String) -> void:
	UIManager.push("real_catalog", {"athlete" if kind == "athletes" else "team": key})

func _sources(c: VBoxContainer, keys: Array) -> void:
	for key: String in keys:
		var s: Dictionary = Catalog.doc().sources.get(key, {})
		if not s.is_empty():
			c.add_child(UIKit.button("Fonte: " + String(s.publisher), "GhostButton", func(): OS.shell_open(String(s.url))))

func _profile(c: VBoxContainer, key: String) -> void:
	var a := Catalog.athlete(key)
	if a.is_empty():
		c.add_child(UIKit.label("Registro não encontrado", "H3"))
		return
	c.add_child(UIKit.label(String(a.name), "H2", true))
	c.add_child(UIKit.label(Catalog.label(a), "H3", true))
	c.add_child(UIKit.label("Recorte factual, não o status da sua carreira. Conferido: " + String(a.get("checked_at", "pendente")), "Small", true))
	for line: String in a.get("bio", []):
		c.add_child(UIKit.label(line, "Body", true))
	if not bool(a.get("verified", false)):
		c.add_child(UIKit.label("O arquivo histórico do jogo contém este atleta, mas aposentadoria, vida profissional e vínculos ainda precisam de fontes primárias. Não tratamos dados gerados como biografia real.", "Body", true))
	for e: Dictionary in a.get("events", []) + a.get("career_milestones", []):
		c.add_child(UIKit.label(String(e.date) + " • " + String(e.text), "Body", true))
	for post: Dictionary in a.get("post_career", []):
		c.add_child(UIKit.label(String(post.date) + " • " + String(post.text), "Body", true))
	if (a.get("post_career", []) as Array).is_empty() and a.get("status", "") == "aposentado_mma":
		c.add_child(UIKit.label("Atividade pós-carreira: não documentada neste recorte.", "Small", true))
	for link: Dictionary in a.get("affiliations", []):
		var desc := "%s • %s • observado %s" % [_kind_label(String(link.kind)), _status_label(String(link.status)), String(link.observed_at)]
		c.add_child(UIKit.menu_row("team", Catalog.team_name(String(link.team)), desc, _open.bind("teams", String(link.team))))
	if (a.get("affiliations", []) as Array).is_empty():
		c.add_child(UIKit.label("Equipe atual/histórica: ainda não verificada neste recorte.", "Small", true))
	var history := String(a.get("history_key", ""))
	var uids: Array = a.get("match_ids", {}).get("ufcstats", [])
	var archive_key := Archive.key_for_history(history)
	if archive_key == "" and not uids.is_empty():
		archive_key = Archive.key_for_stats(String(uids[0]))
	if archive_key != "":
		c.add_child(UIKit.button(I18n.t("Ver histórico de lutas"), "InkButton", UIManager.push.bind("real_catalog", {"archive":{"key":archive_key, "name":a.name}}), "book"))
	_sources(c, a.get("sources", []))
	var w := world()
	if w != null:
		for f: Fighter in w.fighters.values():
			if Catalog.key_of(w, f) == key:
				c.add_child(UIKit.button("Abrir ficha na carreira", "PrimaryButton", func(): UIManager.push("fighter", {"id": f.id})))
				break

func _team(c: VBoxContainer, key: String) -> void:
	var t: Dictionary = Catalog.doc().teams.get(key, {})
	if t.is_empty():
		return
	c.add_child(UIKit.label(String(t.name), "H2", true))
	c.add_child(UIKit.label(_kind_label(String(t.kind)) + " • " + String(t.city), "H3", true))
	c.add_child(UIKit.label(String(t.bio), "Body", true))
	c.add_child(UIKit.label("Datas de entrada/saída exatas não informadas ficam desconhecidas. Camp, equipe, academia e filial são vínculos diferentes.", "Small", true))
	for athlete_key: String in Catalog.doc().athletes:
		var a: Dictionary = Catalog.athlete(athlete_key)
		for link: Dictionary in a.get("affiliations", []):
			if link.team == key:
				c.add_child(UIKit.menu_row("user", String(a.name), _kind_label(String(link.kind)) + " • " + _status_label(String(link.status)) + " • " + String(link.observed_at), _open.bind("athletes", athlete_key)))
	_sources(c, t.get("sources", []))

# Rótulos de apresentação não alteram enums, contratos ou dados salvos.
static func _kind_label(kind: String) -> String:
	return String({"academia_base": "Academia", "academia": "Academia", "equipe": "Equipe", "camp": "Camp de treino", "filial": "Filial", "nao_revisado": "Revisão pendente"}.get(kind, kind.replace("_", " ").capitalize()))

static func _status_label(status: String) -> String:
	return String({"atual_no_recorte": "Vínculo documentado", "atual_no_perfil": "Informado no perfil", "historico": "Vínculo histórico", "observado": "Vínculo observado", "tecnico_documentado": "Treinador", "fundador_documentado": "Fundador"}.get(status, status.replace("_", " ").capitalize()))


func _directory(c: VBoxContainer) -> void:
	var w := world()
	screen_title = I18n.t("Histórico de lutas")
	screen_subtitle = I18n.t("Atletas e adversários")
	UIManager.refresh_chrome()
	_archive_rows = Archive.index(w)
	var options := [["all", I18n.t("Todos")], ["following", I18n.t("Seguindo")]]
	if w != null and RealWorld.is_real(w):
		options.append_array([["retired", I18n.t("Aposentados")], ["free", I18n.t("Sem contrato exclusivo")]])
	c.add_child(UIKit.scroll_tabs(options, _filter, func(value: String):
		_filter = value
		scroll_to_top()
		refresh()))
	var field := LineEdit.new()
	field.placeholder_text = I18n.t("Buscar por nome ou apelido")
	field.accessibility_name = field.placeholder_text
	field.clear_button_enabled = true
	field.custom_minimum_size.y = 52
	field.text = query
	field.text_changed.connect(_archive_search)
	field.text_submitted.connect(func(_value: String): field.release_focus())
	c.add_child(field)
	results = UIKit.vbox(4)
	c.add_child(results)
	_archive_search(query)


func _archive_search(q: String) -> void:
	query = q
	UIKit.clear(results)
	var term := Catalog.UFCFold(q)
	var matches := _archive_rows.filter(func(row: Dictionary) -> bool:
		return (_filter == "all" or row.get(_filter, false)) and String(row.search).contains(term))
	if matches.is_empty():
		var hint := I18n.t("Use Seguir na ficha do atleta.") if _filter == "following" else I18n.t("Tente outro nome ou filtro.")
		results.add_child(UIKit.state_block("empty", I18n.t("Nenhum atleta encontrado"), hint))
		return
	results.add_child(UIKit.label(Fmt.plural(matches.size(), "registro", "registros"), "Small"))
	var page := Page.new()
	results.add_child(page)
	var fill := func(list: Container, i: int):
		var row: Dictionary = matches[i]
		list.add_child(UIKit.menu_row("star" if row.following else "user", row.name,
			String(row.get("detail", row.get("context", I18n.t("Adversário do histórico")))), Routes.show.bind(row)))
	page.start(scroll(), UIKit.vbox(2), matches.size(), fill)


func _follow(row: Dictionary) -> void:
	if not Archive.toggle(world(), row):
		UIManager.toast(I18n.t("Não foi possível salvar."))
		return
	if world() != null:
		GameManager.save_now()
	refresh()


func _dossier(c: VBoxContainer, row: Dictionary) -> void:
	var key := String(row.key)
	var name := String(row.name)
	var mirror := Archive.mirrored(world())
	var data := Archive.sample(key)
	var fights := Archive.fights(key, world())
	var pro: Dictionary = Archive.records().get(key, {})
	screen_title = name
	screen_subtitle = I18n.t("Histórico de lutas")
	UIManager.refresh_chrome()
	var card := UIKit.card("Card", 6)
	card.add_child(UIKit.kicker(I18n.t("Arquivo do MMA") if not row.get("simulated", false) else I18n.t("Histórico da carreira"), UIColors.ACCENT))
	card.add_child(UIKit.label(name, "H2", true))
	var nickname := "" if mirror else String(data.get("nickname", ""))
	if nickname != "":
		card.add_child(UIKit.label(nickname, "Small", true))
	if not fights.is_empty():
		var rec := {"V":0, "D":0, "E":0, "SR":0}
		for b: Array in fights:
			rec[b[1]] = int(rec.get(b[1], 0)) + 1
		var summary := "%d-%d-%d" % [rec.V, rec.D, rec.E]
		if rec.SR > 0:
			summary += " · %d SR" % rec.SR
		card.add_child(UIKit.kv(I18n.t("Lutas registradas"), summary))
		if mirror and pro.is_empty():
			card.add_child(UIKit.label(I18n.t("Histórico parcial"), "Small"))
		elif pro.is_empty() and key.begins_with("u:"):
			card.add_child(UIKit.label(I18n.t("Recorte do UFCStats e do Sherdog"), "Small", true))
		elif pro.is_empty() and key.begins_with("s:"):
			card.add_child(UIKit.label(I18n.t("Confrontos encontrados no Sherdog"), "Small", true))
	var born := String(pro.get("born", data.get("dob", "")))
	if born != "" and not pro.get("birth_conflict", false):
		card.add_child(UIKit.kv(I18n.t("Nascimento"), Directory.stamp(born)))
	if data.has("height_cm"):
		card.add_child(UIKit.kv(I18n.t("Altura"), "%d cm" % roundi(float(data.height_cm))))
	if data.has("reach_cm"):
		card.add_child(UIKit.kv(I18n.t("Envergadura"), "%d cm" % roundi(float(data.reach_cm))))
	if row.get("nation", "") != "":
		card.add_child(UIKit.kv(I18n.t("País"), DataDB.nation_name(row.nation)))
	if row.get("record", "") != "":
		card.add_child(UIKit.kv(I18n.t("Cartel na época"), row.record))
	if row.has("context"):
		card.add_child(UIKit.label(row.context, "Small", true))
	c.add_child(UIKit.card_panel(card))
	var following := Archive.is_followed(world(), row)
	c.add_child(UIKit.button(I18n.t("Seguindo") if following else I18n.t("Seguir"), "InkButton", _follow.bind(row), "star"))
	var f := Archive.fighter(world(), key)
	if f != null:
		c.add_child(UIKit.button(I18n.t("Abrir ficha na carreira"), "GhostButton", UIManager.push.bind("fighter", {"id":f.id})))
	if not pro.is_empty() and not mirror:
		var url := "https://www.sherdog.com/fighter/" + String(pro.path)
		c.add_child(UIKit.button(I18n.t("Ficha no Sherdog"), "TextButton", func(): OS.shell_open(url), "globe"))
	if fights.is_empty() and row.has("bout"):
		var b: Array = row.bout
		c.add_child(UIKit.section_header(I18n.t("Confronto registrado")))
		var how := String(b[4])
		if int(b[5]) > 0:
			how += " · R%d %s" % [int(b[5]), b[6]]
		var reverse := String({"D":"V","V":"D"}.get(b[1], b[1]))
		c.add_child(UIKit.label("%s · %s" % [Directory.stamp(b[0]), b[7]], "Small", true))
		c.add_child(UIKit.menu_row("user", row.owner, how, Routes.show.bind({"name":row.owner, "key":row.parent}), AthleteKit.result_square(reverse)))
		return
	if fights.is_empty():
		c.add_child(UIKit.label(I18n.t("Sem lutas individuais confirmadas no arquivo."), "Small", true))
		return
	c.add_child(UIKit.section_header(I18n.t("Lutas") + " · " + str(fights.size())))
	var page := Page.new()
	c.add_child(page)
	var fill := func(list: Container, i: int):
		list.add_child(Routes.fight_row(key, name, fights[fights.size() - i - 1]))
	page.start(scroll(), UIKit.vbox(3), fights.size(), fill)
