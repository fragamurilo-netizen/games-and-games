extends BaseScreen
## Editor do Mundo Real (3.48), no jeito do modo de edição dos jogos de futebol: organizações, o
## elenco de cada uma por categoria, a ficha do atleta com as abas (resumo, atributos, lutas) e a
## edição (perfil, estilo, atributos, aparência) que vale nas carreiras novas do Mundo real.
##
## Os atletas vêm do mundo do editor (`WorldEditorBase`: uma carreira nova montada só para isso,
## com as edições salvas). A busca e a lista de organizações leem só o índice (`WorldEditorIndex`)
## e abrem na hora; o elenco e a ficha esperam o mundo montar na primeira vez.

const Index := preload("res://scripts/systems/world_editor_index.gd")
const HistoryJob := preload("res://scripts/generation/history_fetch_job.gd")
const PAGE := 30
const TABS := [["resumo", "Resumo"], ["atributos", "Atributos"], ["lutas", "Lutas"], ["editar", "Editar"]]

var _org := ""
var _div := ""
var _query := ""
var _limit := PAGE
var _results: VBoxContainer
var _search: LineEdit
var _count: Label
var _personal := {}
var _tab := "resumo"
## Criador de elenco: atleta em destaque, vista da tabela e ordem/rolagem da tabela.
var _sel := -1
var _view := "simples"
var _tstate := {}


func _stamp() -> String:
	return super._stamp() + ":" + str(Index.user_revision) + ":" + str(WorldEditorBase.revision)


func setup(p: Dictionary) -> void:
	super.setup(p)
	show_nav = false
	max_content_width = 820
	_org = String(params.get("org", ""))
	_query = String(params.get("query", ""))
	_tab = String(params.get("tab", "resumo"))


func refresh() -> void:
	var c := reset()
	var personal := Index.read_personal()
	_personal = personal.rows
	var row: Dictionary = Index.all().get(params.get("person", ""), {})
	if not row.is_empty():
		screen_title = "Ficha do atleta"
		screen_subtitle = String(row.name)
		UIManager.refresh_chrome()
		var base := _base(c)
		if base != null:
			_profile(c, base, row, bool(personal.ok))
		return
	if _org != "" or params.has("edited"):
		screen_title = Index.title(_org) if _org != "" else "Atletas editados"
		screen_subtitle = "Editor do Mundo Real"
		UIManager.refresh_chrome()
		var base := _base(c)
		if base != null:
			_roster(c, base)
		return
	screen_title = "Editor do Mundo Real"
	screen_subtitle = "Atletas e organizações"
	UIManager.refresh_chrome()
	_home(c)


# --- Mundo do editor -----------------------------------------------------------------------

## O mundo do editor, ou o aviso de que ele está sendo montado (e a montagem, na primeira vez).
func _base(c: VBoxContainer) -> GameWorld:
	if WorldEditorBase.ready():
		return WorldEditorBase.world()
	c.add_child(UIKit.state_block("loading", "Montando o Mundo real", "Na primeira vez o editor monta todos os atletas como entram numa carreira nova. Leva alguns segundos."))
	if not WorldEditorBase.building():
		_wait_base.call_deferred()
	return null


func _wait_base() -> void:
	await get_tree().process_frame
	await WorldEditorBase.build(get_tree())
	if is_inside_tree():
		refresh()


# --- Início --------------------------------------------------------------------------------

func _home(c: VBoxContainer) -> void:
	c.add_child(UIKit.label("Escolha uma organização ou busque um atleta. O que você editar entra nas carreiras novas do Mundo real.", "Small", true))
	_search = LineEdit.new()
	_search.placeholder_text = "Buscar por nome, apelido, equipe ou liga"
	_search.accessibility_name = "Buscar atleta"
	_search.clear_button_enabled = true
	_search.custom_minimum_size.y = 48
	_search.text = _query
	_search.text_changed.connect(func(q: String):
		_query = q
		_limit = PAGE
		_update())
	_search.text_submitted.connect(func(_q: String): _search.release_focus())
	c.add_child(_search)
	_count = UIKit.label("", "Small", true)
	c.add_child(_count)
	_results = UIKit.vbox(2)
	c.add_child(_results)
	_update()
	var edited := Index.edited_count()
	var tools: Array = []
	tools.append(UIKit.menu_row("tactics", "Atletas editados", "%d com edições salvas" % edited if edited > 0 else "Nenhum ainda",
		UIManager.push.bind("world_editor", {"edited": true})))
	tools.append(UIKit.menu_row("globe", "Refinar pela internet", "Buscar a carreira luta a luta de quem ainda não tem (%d já baixados)" % FightHistoryWeb.count(), _batch))
	tools.append(UIKit.menu_row("trophy", "Livro de recordes do UFC", "Os recordes de verdade, de %s" % RecordBook.stamp(), UIManager.push.bind("records")))
	tools.append(UIKit.menu_row("book", "Arquivo e academias", "Lendas, ex-atletas e equipes", UIManager.push.bind("real_catalog")))
	if Promotions.licensed():
		tools.append(UIKit.menu_row("users", "Elenco e ranking do UFC", "Campeões, top 15 e agenda", UIManager.push.bind("ufc_roster", {"career": world() != null})))
	c.add_child(UIKit.section_header("Ferramentas"))
	c.add_child(UIKit.menu_group(tools))
	c.add_child(UIKit.section_header("Organizações"))
	var counts := {}
	for r: Dictionary in Index.all().values():
		for code: String in r.orgs:
			counts[code] = int(counts.get(code, 0)) + 1
	var codes: Array = counts.keys()
	codes.sort_custom(func(a: String, b: String) -> bool:
		return int(counts[a]) > int(counts[b]) or (int(counts[a]) == int(counts[b]) and Index.title(a) < Index.title(b)))
	var tiles: Array = []
	for code: String in codes:
		var org := code
		tiles.append(UIKit.shortcut_tile("users", Index.title(code), "%d atletas" % int(counts[code]), UIManager.push.bind("world_editor", {"org": org})))
	c.add_child(UIKit.shortcut_grid(tiles))
	scroll().follow_focus = true


## A busca na hora (só o índice, sem montar o mundo).
func _update() -> void:
	if _results == null:
		return
	UIKit.clear(_results)
	if _query.strip_edges().length() < 2:
		_count.text = ""
		return
	var hits: Array = []
	for row: Dictionary in Index.all().values():
		if Index.matches(row, _query, "", "", _personal.get(row.id, {})):
			hits.append(row)
	hits.sort_custom(func(x: Dictionary, y: Dictionary):
		var cmp := String(x.name).naturalnocasecmp_to(String(y.name))
		return cmp < 0 if cmp != 0 else String(x.id) < String(y.id))
	_count.text = "1 atleta" if hits.size() == 1 else "%d atletas · mostrando %d" % [hits.size(), mini(_limit, hits.size())]
	if hits.is_empty():
		_results.add_child(UIKit.label("Nenhum atleta com esse nome.", "Small", true))
		return
	for i: int in mini(hits.size(), _limit):
		var row: Dictionary = hits[i]
		var id := String(row.id)
		_results.add_child(UIKit.menu_row("user", row.name, _orgs_line(row), func(): UIManager.push("world_editor", {"person": id})))
	if hits.size() > _limit:
		_results.add_child(UIKit.button("Mostrar mais atletas", "GhostButton", func():
			_limit += PAGE
			_update(), "down"))


func _orgs_line(row: Dictionary) -> String:
	var parts: PackedStringArray = []
	for code: String in row.orgs:
		parts.append(Index.title(code))
	var line := " · ".join(parts)
	var alias := String(_personal.get(row.id, {}).get("alias", ""))
	if alias != "":
		line += " · " + alias
	if (_personal.get(row.id, {}) as Dictionary).has("edit"):
		line += " · editado"
	return line


# --- Elenco de uma organização ---------------------------------------------------------------

func _roster(c: VBoxContainer, base: GameWorld) -> void:
	var people: Array = []
	for row: Dictionary in Index.all().values():
		if params.has("edited"):
			var e: Dictionary = _personal.get(row.id, {})
			if not e.has("edit") and not e.has("look"):
				continue
		elif not row.orgs.has(_org):
			continue
		var f := Index.career_fighter(base, row)
		people.append([row, f])
	var divs := {}
	for it: Array in people:
		var f: Fighter = it[1]
		var d := f.division if f != null else String((it[0] as Dictionary).division)
		if not DataDB.division(d).is_empty():
			divs[d] = true
	if divs.size() > 1:
		var tabs: Array = [["", "Todas"]]
		for d: Dictionary in DataDB.divisions():
			if divs.has(String(d.id)):
				tabs.append([String(d.id), Matchmaker.division_short(String(d.id))])
		c.add_child(UIKit.scroll_tabs(tabs, _div, func(k: String):
			_div = k
			_sel = -1
			refresh()))
	if _div != "":
		people = people.filter(func(it: Array) -> bool:
			var f: Fighter = it[1]
			return (f.division if f != null else String((it[0] as Dictionary).division)) == _div)
	var fighters: Array = []
	var row_of := {}
	var outside: Array = []
	for it: Array in people:
		var f: Fighter = it[1]
		if f == null:
			outside.append(it[0])
			continue
		fighters.append(f)
		row_of[f.id] = String((it[0] as Dictionary).id)
	if fighters.is_empty() and outside.is_empty():
		c.add_child(UIKit.state_block("empty", "Ninguém aqui", "Nenhum atleta com estes filtros."))
		return
	if not fighters.is_empty():
		var pick: Fighter = null
		for f: Fighter in fighters:
			if f.id == _sel:
				pick = f
		if pick == null:
			pick = fighters[0]
			for f: Fighter in fighters:
				if f.level() > pick.level():
					pick = f
			_sel = pick.id
		var rid := String(row_of[pick.id])
		var cap := "%s · %s · %s" % [Index.title(_org) if _org != "" else "Editado", Matchmaker.division_short(pick.division), pick.record_text()]
		c.add_child(RosterCreator.hero(base, pick, cap, UIManager.push.bind("world_editor", {"person": rid}),
			UIManager.push.bind("career_editor", {"fighter": pick.id, "base": base, "row": rid, "tab": "atributos"})))
		c.add_child(UIKit.scroll_tabs(RosterCreator.VIEWS, _view, func(k: String):
			_view = k
			refresh()))
		c.add_child(UIKit.label("%d atletas · toque para ver no alto, toque de novo para abrir a ficha" % fighters.size(), "Small", true))
		var table := RosterCreator.table(base, fighters, _view, _tstate, _sel, func(f: Fighter) -> String:
			return "✎" if (_personal.get(row_of.get(f.id, ""), {}) as Dictionary).has("edit") else "")
		table.row_pressed.connect(func(item: Variant):
			var f := item as Fighter
			if f.id == _sel:
				UIManager.push("world_editor", {"person": String(row_of[f.id])})
				return
			_sel = f.id
			refresh())
		c.add_child(table)
	if not outside.is_empty():
		c.add_child(UIKit.section_header("Fora das carreiras (%d)" % outside.size()))
		for row: Dictionary in outside.slice(0, 30):
			var id := String(row.id)
			c.add_child(UIKit.menu_row("user", row.name, Index.state_label(Index.state_of(row, _org)), func(): UIManager.push("world_editor", {"person": id})))


# --- Ficha do atleta -----------------------------------------------------------------------

func _profile(c: VBoxContainer, base: GameWorld, row: Dictionary, can_edit: bool) -> void:
	var f := Index.career_fighter(base, row)
	if f == null:
		_outside(c, row, can_edit)
		return
	c.add_child(_header(base, f, row))
	c.add_child(UIKit.segment(TABS, _tab, func(k: String):
		_tab = k
		refresh()
		scroll_to_top()))
	match _tab:
		"atributos":
			_attributes(c, base, f, row)
		"lutas":
			_fights(c, base, f)
		"editar":
			_edit_tab(c, base, f, row, can_edit)
		_:
			_summary(c, base, f, row)


## O topo da ficha: o atleta recortado, o nome, a nota geral e o cartel.
func _header(base: GameWorld, f: Fighter, row: Dictionary) -> Control:
	return UIKit.ink_card(func(v: VBoxContainer):
		var h := UIKit.hbox(UITokens.S2)
		var cut := FightKit.cutout(base, f, 150, false, 1.1)
		h.add_child(cut)
		var tv := UIKit.vbox(4)
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var top := UIKit.hbox(8)
		top.add_child(UIKit.flag(f.nation, 30))
		var orgs: PackedStringArray = []
		for code: String in row.orgs:
			orgs.append(Index.title(code))
		var o := UIKit.label(" · ".join(orgs), "Caps")
		o.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(o)
		tv.add_child(top)
		var n := UIKit.label(f.display_name(), "H2", true)
		n.uppercase = true
		tv.add_child(n)
		if f.nickname != "":
			tv.add_child(UIKit.label("\"%s\"" % f.nickname, "Small"))
		tv.add_child(UIKit.label("%s · %s" % [Matchmaker.division_short(f.division), f.record_text()], "Body"))
		h.add_child(tv)
		var ovr := UIKit.stat(str(f.level()), "Geral", FightKit.level_color(f.level()))
		ovr.size_flags_horizontal = Control.SIZE_SHRINK_END
		ovr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(ovr)
		v.add_child(h), UITokens.S1)


func _summary(c: VBoxContainer, base: GameWorld, f: Fighter, row: Dictionary) -> void:
	var edits := Index.edits_of(String(row.id))
	if not edits.is_empty():
		c.add_child(UIKit.state_pill("%d %s editados" % [edits.size(), "campo" if edits.size() == 1 else "campos"], UIColors.GREEN, 17))
	var card := UIKit.card("Card", UITokens.S1)
	card.add_child(UIKit.kv("Idade", "%d anos" % base.age_of(f)))
	card.add_child(UIKit.kv("Altura", Fmt.height(f.height_cm)))
	card.add_child(UIKit.kv("Envergadura", "%d cm" % f.reach_cm))
	card.add_child(UIKit.kv("Peso habitual", Fmt.kg(f.natural_kg)))
	card.add_child(UIKit.kv("Guarda", "Alternada" if f.vida.has("alterna") else ("Canhota" if f.southpaw else "Ortodoxa")))
	card.add_child(UIKit.kv("Estilo", Styles.describe(f)))
	var team := base.team(f.team_id)
	if team != null:
		card.add_child(UIKit.kv("Equipe", team.name))
	card.add_child(UIKit.kv("Potencial", str(int(round(f.potential)))))
	c.add_child(UIKit.card_panel(card))
	if row.has("status_note"):
		c.add_child(UIKit.label(row.status_note, "Body", true))
	c.add_child(UIKit.section_header("Organizações"))
	for code: String in row.orgs:
		var link: Dictionary = row.orgs[code]
		var name := Index.title(code)
		c.add_child(UIKit.label(name + " · " + Index.state_label(Index.state_of(row, code)), "H3", true))
		if String(link.observation) != "":
			c.add_child(UIKit.label(link.observation, "Small", true))
		if link.source != "":
			var url := String(link.source)
			c.add_child(UIKit.button("Fonte: " + name, "GhostButton", func(): OS.shell_open(url), "globe"))
	for url: String in row.sources:
		var host := url.get_slice("/", 2)
		c.add_child(UIKit.button("Fonte: " + host.trim_prefix("www."), "GhostButton", func(): OS.shell_open(url), "globe"))
	if row.archive != "":
		c.add_child(UIKit.button("Ficha no Arquivo do MMA", "GhostButton", UIManager.push.bind("real_catalog", {"athlete":row.archive}), "book"))


func _attributes(c: VBoxContainer, base: GameWorld, f: Fighter, row: Dictionary) -> void:
	var edits := Index.edits_of(String(row.id))
	for g: Array in Fighter.GROUPS:
		var card := UIKit.card("Card", UITokens.S1)
		card.add_child(UIKit.label(String(g[0]), "Section"))
		for k: String in g[1]:
			var v := int(round(f.a(k)))
			var line := UIKit.hbox(10)
			line.custom_minimum_size.y = 40
			var name := UIKit.label(String(Fighter.ATTR_NAMES.get(k, k)) + (" ✎" if edits.has(k) else ""), "Body")
			name.custom_minimum_size.x = 170
			line.add_child(name)
			var bar := UIKit.bar(v, 100, FightKit.level_color(v), 8)
			bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			line.add_child(bar)
			var val := FightKit.level_label(v, "Value")
			val.custom_minimum_size.x = 44
			val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			line.add_child(val)
			card.add_child(line)
		c.add_child(UIKit.card_panel(card))
	c.add_child(UIKit.button("Editar atributos", "PrimaryButton", _open_editor.bind(base, f, row, "atributos"), "tactics"))


func _fights(c: VBoxContainer, base: GameWorld, f: Fighter) -> void:
	var real := RealBouts.raw(f)
	var row: Dictionary = Index.all().get(params.get("person", ""), {})
	var ufc := String(f.vida.get("ufcstats", "")) != ""
	if not ufc:
		var src := String(FightHistoryWeb.item(FightHistoryWeb.key_of(f)).get("fonte", ""))
		var label := "Buscar de novo na internet" if src != "" else "Buscar na internet"
		c.add_child(UIKit.button(label, "PrimaryButton" if real.is_empty() else "GhostButton", _fetch_one.bind(base, f, row), "globe"))
		if src != "":
			c.add_child(UIKit.label("Lutas baixadas de: %s." % {"espn": "ESPN", "sherdog": "Sherdog", "wiki": "Wikipedia"}.get(src, src), "Muted", true))
	if real.is_empty():
		c.add_child(UIKit.state_block("empty", "Sem a carreira luta a luta", "O arquivo do jogo só tem o cartel deste atleta (%s). As lutas antigas dele são sorteadas a partir dele. A busca tenta a ESPN, o Sherdog e a Wikipedia." % f.record_text()))
		return
	var tally := [0, 0, 0]
	for b: Array in real:
		var res := String(b[1])
		tally[0 if res == "V" else (1 if res == "D" else 2)] += 1
	c.add_child(UIKit.label("%d lutas de verdade (%d-%d-%d). Cartel no jogo: %s." % [real.size(), tally[0], tally[1], tally[2], f.record_text()], "Small", true))
	var list := UIKit.vbox(2)
	c.add_child(list)
	var items := real.duplicate()
	items.reverse()
	for b: Array in items.slice(0, 60):
		list.add_child(_fight_row(b))
	if items.size() > 60:
		c.add_child(UIKit.label("E mais %d lutas antes destas." % (items.size() - 60), "Muted"))


func _fight_row(b: Array) -> Control:
	var res := String(b[1])
	var h := UIKit.hbox(10)
	h.custom_minimum_size.y = 56
	var sq := AthleteKit.result_square(res if res in ["V", "D", "E"] else "E")
	sq.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(sq)
	var tv := UIKit.vbox(0)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var n := UIKit.label(String(b[2]), "H3")
	n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	tv.add_child(n)
	var day := String(b[0]).split("-")
	var when := "%s/%s/%s" % [day[2], day[1], day[0]] if day.size() == 3 else String(b[0])
	var m := UIKit.label("%s · R%d %s · %s · %s" % [String(b[4]), int(b[5]), String(b[6]), String(b[7]), when], "Meta")
	m.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	tv.add_child(m)
	h.add_child(tv)
	return h


func _edit_tab(c: VBoxContainer, base: GameWorld, f: Fighter, row: Dictionary, can_edit: bool) -> void:
	c.add_child(UIKit.label("O que você mudar aqui fica neste aparelho e entra em toda carreira nova do Mundo real. As carreiras já começadas não mudam.", "Small", true))
	var rows: Array = [
		UIKit.menu_row("user", "Dados e medidas", "Nome, apelido, país, idade, altura e peso", _open_editor.bind(base, f, row, "ficha")),
		UIKit.menu_row("tactics", "Estilo de luta", Styles.describe(f), _open_editor.bind(base, f, row, "estilo")),
		UIKit.menu_row("chart", "Atributos", "Nota geral %d" % f.level(), _open_editor.bind(base, f, row, "atributos")),
		UIKit.menu_row("star", "Aparência", "Rosto, cabelo, corpo e tatuagens", _open_editor.bind(base, f, row, "hub")),
	]
	c.add_child(UIKit.menu_group(rows))
	var edits := Index.edits_of(String(row.id))
	if not edits.is_empty() or ((_personal.get(row.id, {}) as Dictionary).has("look")):
		var id := String(row.id)
		c.add_child(UIKit.button("Voltar aos dados originais", "GhostButton", func():
			var err := Index.write_edits(id, {}, {}, true)
			if err != OK:
				UIManager.toast("Não foi possível apagar as edições.", UIColors.RED)
				return
			WorldEditorBase.invalidate()
			UIManager.toast("Edições apagadas. O atleta volta ao original.")
			refresh(), "back"))
	var career := Index.career_fighter(world(), row)
	if career != null:
		c.add_child(UIKit.section_header("Carreira aberta"))
		var cid := career.id
		c.add_child(UIKit.button("Abrir ficha na carreira", "GhostButton", UIManager.push.bind("fighter", {"id":cid}), "user"))
		c.add_child(UIKit.button("Editar nesta carreira", "GhostButton", UIManager.push.bind("career_editor", {"fighter":cid}), "tactics"))
	_personal_fields(c, row, can_edit)


## Apelido de busca e nota (só neste aparelho; não mudam o atleta).
func _personal_fields(c: VBoxContainer, row: Dictionary, can_edit: bool) -> void:
	c.add_child(UIKit.section_header("Sua base pessoal"))
	c.add_child(UIKit.label("O apelido de busca ajuda a achar o atleta. A nota é só sua.", "Small", true))
	if not can_edit:
		c.add_child(UIKit.label("O arquivo pessoal não pôde ser lido. A cópia anterior não será sobrescrita.", "Body", true))
		return
	var local: Dictionary = _personal.get(row.id, {})
	var alias := LineEdit.new()
	alias.text = local.get("alias", "")
	alias.placeholder_text = "Apelido de busca"
	alias.accessibility_name = "Apelido de busca"
	alias.max_length = 60
	alias.custom_minimum_size.y = 46
	c.add_child(alias)
	var note := TextEdit.new()
	note.text = local.get("note", "")
	note.placeholder_text = "Nota pessoal (até 280 caracteres)"
	note.accessibility_name = "Nota pessoal"
	note.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	note.custom_minimum_size.y = 100
	c.add_child(note)
	note.add_theme_stylebox_override(&"normal", alias.get_theme_stylebox(&"normal"))
	note.add_theme_stylebox_override(&"focus", alias.get_theme_stylebox(&"focus"))
	note.add_theme_color_override(&"font_color", UIColors.TEXT)
	note.add_theme_color_override(&"font_placeholder_color", UIColors.MUTED)
	note.add_theme_color_override(&"caret_color", UIColors.TEXT)
	c.add_child(UIKit.button("Salvar na base pessoal", "GhostButton", func():
		if note.text.length() > 280:
			UIManager.toast("A nota deve ter até 280 caracteres.", UIColors.RED)
			return
		var err := Index.write_personal(row.id, alias.text, note.text)
		UIManager.toast("Ficha pessoal salva." if err == OK else "Não foi possível salvar a ficha pessoal.", UIColors.GREEN if err == OK else UIColors.RED), "check"))


## Quem está no índice mas não entra nas carreiras (ficha de referência da PFL e do ONE, por
## exemplo): o que se sabe e a base pessoal.
func _outside(c: VBoxContainer, row: Dictionary, can_edit: bool) -> void:
	c.add_child(UIKit.label(row.name, "H2", true))
	c.add_child(UIKit.state_block("empty", "Fora das carreiras", "Este nome está nas fontes, mas não entra no elenco do jogo (ficha de referência ou atleta sem vaga numa organização)."))
	if row.division != "":
		var category := String(row.division)
		if not DataDB.division(category).is_empty():
			category = Matchmaker.division_short(category)
		c.add_child(UIKit.kv("Categoria", category))
	if row.team != "":
		c.add_child(UIKit.kv("Equipe na ficha", String(row.team)))
	for code: String in row.orgs:
		var link: Dictionary = row.orgs[code]
		c.add_child(UIKit.label(Index.title(code) + " · " + Index.state_label(Index.state_of(row, code)), "H3", true))
		if String(link.observation) != "":
			c.add_child(UIKit.label(link.observation, "Small", true))
	_personal_fields(c, row, can_edit)


func _open_editor(base: GameWorld, f: Fighter, row: Dictionary, tab: String) -> void:
	UIManager.push("career_editor", {"fighter": f.id, "base": base, "row": String(row.id), "tab": tab})


# --- Internet --------------------------------------------------------------------------------

func _cartel(f: Fighter) -> Array:
	return [int(f.record.get("w", 0)), int(f.record.get("l", 0)), int(f.record.get("d", 0))]


## Leva um histórico aceito para o mundo do editor e para a carreira aberta (se o atleta está lá).
func _use(base: GameWorld, f: Fighter, row: Dictionary, it: Dictionary, flush := true) -> void:
	if flush:
		FightHistoryWeb.save_item(FightHistoryWeb.key_of(f), it)
	else:
		FightHistoryWeb.put(FightHistoryWeb.key_of(f), it)
	FightHistoryWeb.refine(f, it)
	var cf := Index.career_fighter(world(), row) if not row.is_empty() else null
	if cf != null and cf != f:
		FightHistoryWeb.refine(cf, it)


func _fetch_one(base: GameWorld, f: Fighter, row: Dictionary) -> void:
	var job: Node = HistoryJob.new()
	add_child(job)
	var box := UIKit.vbox(UITokens.S2)
	box.add_child(UIKit.label("Buscando %s" % f.display_name(), "Section"))
	box.add_child(UIKit.label("ESPN, depois Sherdog, depois Wikipedia.", "Small", true))
	box.add_child(UIKit.button("Parar", "GhostButton", func():
		job.call("cancel")
		UIManager.close_modal()))
	UIManager.show_modal(box, true)
	var raw: Dictionary = await job.call("history", f.first, f.last)
	var stopped := bool(job.get("stopped"))
	job.queue_free()
	if stopped or not is_inside_tree():
		return
	UIManager.close_modal()
	if raw.is_empty():
		UIManager.toast("Nenhuma das três fontes trouxe as lutas de %s." % f.short_name(), UIColors.RED)
		return
	var it := FightHistoryWeb.build_item(raw, _cartel(f), f.nation, f.vida.has("liga_real_c"))
	var fights: Array = it.get("lutas", raw.get("lutas", []))
	var src := String({"espn": "ESPN", "sherdog": "Sherdog", "wiki": "Wikipedia"}.get(String(raw.get("fonte", "")), "internet"))
	var v := UIKit.vbox(UITokens.S2)
	v.add_child(UIKit.label("%s: %d lutas" % [src, fights.size()], "Section"))
	var w := fights.filter(func(x: Array) -> bool: return x[1] == "V").size()
	var l := fights.filter(func(x: Array) -> bool: return x[1] == "D").size()
	v.add_child(UIKit.label("Na fonte: %d-%d. No jogo: %s." % [w, l, f.record_text()], "Body", true))
	var last5 := fights.duplicate()
	last5.reverse()
	for x: Array in last5.slice(0, 5):
		v.add_child(UIKit.label("%s · %s · %s · %s" % [String(x[0]), {"V": "Vitória", "D": "Derrota", "E": "Empate"}.get(String(x[1]), "Sem resultado"), String(x[2]), String(x[4])], "Meta", true))
	if String(it.get("motivo", "")) != "":
		v.add_child(UIKit.label("Não usei: %s." % String(it.motivo), "Body", true))
		v.add_child(UIKit.button("Fechar", "GhostButton", UIManager.close_modal))
	else:
		v.add_child(UIKit.label("O atleta fica com estas lutas, o cartel acertado e o repertório que elas mostram, aqui e na carreira aberta.", "Small", true))
		v.add_child(UIKit.button("Usar estas lutas", "PrimaryButton", func():
			UIManager.close_modal()
			_use(base, f, row, it)
			if world() != null:
				GameManager.save_now()
			UIManager.toast("Histórico de %s atualizado pela internet." % f.short_name(), UIColors.GREEN)
			refresh()))
		v.add_child(UIKit.button("Cancelar", "GhostButton", UIManager.close_modal))
	if String(raw.get("pagina", "")) != "":
		var url := String(raw.pagina)
		v.add_child(UIKit.button("Abrir a página", "GhostButton", func(): OS.shell_open(url), "globe"))
	UIManager.show_modal(v, true)


## Todos que ainda não têm a carreira luta a luta (fora do UFC), um de cada vez, até acabar ou
## parar. Só entra o que bate com o cartel do jogo.
func _batch() -> void:
	var base := WorldEditorBase.world()
	if base == null:
		UIManager.toast("Montando o Mundo real antes da busca…")
		base = await WorldEditorBase.build(get_tree())
		if base == null or not is_inside_tree():
			return
	var todo: Array = []
	for row: Dictionary in Index.all().values():
		var f := Index.career_fighter(base, row)
		if f == null or String(f.vida.get("ufcstats", "")) != "" or not RealBouts.raw(f).is_empty():
			continue
		if not FightHistoryWeb.item(FightHistoryWeb.key_of(f)).is_empty():
			continue
		todo.append([row, f])
	if todo.is_empty():
		UIManager.toast("Todos já têm a carreira luta a luta.", UIColors.GREEN)
		return
	var job: Node = HistoryJob.new()
	add_child(job)
	var box := UIKit.vbox(UITokens.S2)
	box.add_child(UIKit.label("Refinando pela internet", "Section"))
	var line := UIKit.label("", "Body", true)
	box.add_child(line)
	var bar := UIKit.bar(0, todo.size(), UIColors.GREEN, 10)
	box.add_child(bar)
	box.add_child(UIKit.label("Deixe o jogo aberto. Você pode parar quando quiser: o que já chegou fica salvo.", "Small", true))
	box.add_child(UIKit.button("Parar", "GhostButton", func(): job.call("cancel")))
	UIManager.show_modal(box, true)
	var ok := 0
	var skipped := 0
	for i in todo.size():
		if bool(job.get("stopped")) or not is_inside_tree():
			break
		var row: Dictionary = todo[i][0]
		var f: Fighter = todo[i][1]
		line.text = "%d de %d · %d refinados · %s" % [i + 1, todo.size(), ok, f.display_name()]
		bar.value = i
		var raw: Dictionary = await job.call("history", f.first, f.last)
		if raw.is_empty():
			skipped += 1
			continue
		var it := FightHistoryWeb.build_item(raw, _cartel(f), f.nation, f.vida.has("liga_real_c"))
		if String(it.get("motivo", "")) != "":
			skipped += 1
			continue
		_use(base, f, row, it, false)
		ok += 1
		if ok % 10 == 0:
			FightHistoryWeb.flush()
	FightHistoryWeb.flush()
	job.queue_free()
	if world() != null:
		GameManager.save_now()
	if is_inside_tree():
		UIManager.close_modal()
		UIManager.toast("%d atletas refinados pela internet, %d sem fonte que bata com o cartel." % [ok, skipped], UIColors.GREEN if ok > 0 else UIColors.RED)
		refresh()
