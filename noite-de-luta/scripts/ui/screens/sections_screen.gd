extends BaseScreen
## Menu do jogo (1.72), aberto pelo ícone de três tracinhos no cabeçalho, como o menu do site de
## uma liga grande: a busca de atletas no topo, os atletas vistos por último e todas as seções em
## grupos. Qualquer página fica a dois toques de qualquer tela, sem caçar atalho no fim do Início
## nem as Opções no pé da Academia.
##
## A busca roda no mundo inteiro (ativos e aposentados): nome, apelido, equipe e país. Cada
## palavra digitada tem de começar uma palavra do atleta; sem acento e sem diferença de maiúscula.

const MenuKit := preload("res://scripts/ui/career_menu.gd")
const MAX_HITS := 30
const Watch := preload("res://scripts/systems/form_watch.gd")
const ProgressiveRoster := preload("res://scripts/ui/components/progressive_roster.gd")
var _debounce: Timer
## Atletas que o jogador abriu nesta sessão, do mais recente para o mais antigo (UIManager anota).
const RECENT_SHOWN := 5

var _links: Array = []
var _org_names: Dictionary = {}
var _query := ""
var _field: LineEdit
var _results: VBoxContainer
var _below: VBoxContainer
## Índice da busca: id -> texto normalizado. Montado na primeira letra, refeito quando a semana muda.
var _index: Dictionary = {}
var _index_week := -1


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = I18n.t("Pesquisar" if p.get("athletes", false) else "Menu")
	max_content_width = 1510
	_query = String(p.get("q", ""))


func refresh() -> void:
	var w := world()
	if w == null:
		return
	screen_subtitle = w.user_team().name if w.user_team() != null else w.league_name()
	UIManager.refresh_chrome()
	var c := reset()
	c.add_theme_constant_override(&"separation", UITokens.S2)
	c.add_child(_search_box())
	_results = UIKit.vbox(UITokens.S1)
	c.add_child(_results)
	_margin_node.add_theme_constant_override(&"margin_bottom", UITokens.S2)
	_below = UIKit.vbox(UITokens.S1)
	c.add_child(_below)
	_links.clear()
	_org_names.clear()
	if params.get("athletes", false):
		var tabs := [["all", "Todos"], ["home", w.league_short()], ["away", "Outras ligas"], ["hot", "Embalados"], ["follow", "Seguindo"], ["retired", "Aposentados"]]
		var filters := UIKit.scroll_tabs(tabs, String(params.get("scope", "all")), func(k: String):
			params.scope = k
			set_meta(&"scroll_y", 0)
			scroll_to_top()
			refresh())
		c.add_child(filters)
		c.move_child(filters, 1)
		if not params.has("scope") and _query == "":
			_field.grab_focus.call_deferred()
	else:
		_build_sections(w)
	_run_query()


func focus_athletes() -> void:
	if params.get("athletes", false):
		scroll_to_top()
		_field.grab_focus()
	else:
		UIManager.push("secoes", {"athletes": true, "q": _query})


## Campo de busca numa faixa preta, como a barra de busca do menu do site.
func _search_box() -> Control:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = UIColors.INK
	sb.content_margin_left = UITokens.S2
	sb.content_margin_right = UITokens.S2
	sb.content_margin_top = UITokens.S2
	sb.content_margin_bottom = UITokens.S2
	p.add_theme_stylebox_override(&"panel", sb)
	var h := UIKit.hbox(UITokens.S2)
	h.add_child(UIKit.icon_rect("search", 32, UIColors.ON_INK))
	_field = LineEdit.new()
	_field.placeholder_text = I18n.t("Nome, apelido, país ou equipe" if params.get("athletes", false) else "Atleta, equipe, organização ou seção")
	_field.accessibility_name = I18n.t("Buscar atleta, apelido, equipe, país, organização ou seção")
	_field.text = _query
	_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_field.custom_minimum_size.y = 64
	_field.clear_button_enabled = true
	_field.select_all_on_focus = true
	_field.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_DEFAULT
	_field.add_theme_font_size_override(&"font_size", 26)
	var fs := StyleBoxFlat.new()
	fs.bg_color = UIColors.INK_2
	fs.border_color = UIColors.INK_LINE
	fs.set_border_width_all(1)
	fs.content_margin_left = 14
	fs.content_margin_right = 10
	for st: StringName in [&"normal", &"read_only"]:
		_field.add_theme_stylebox_override(st, fs)
	var ff := fs.duplicate() as StyleBoxFlat
	ff.border_color = UIColors.L_RED
	ff.border_width_bottom = 3
	_field.add_theme_stylebox_override(&"focus", ff)
	_field.add_theme_color_override(&"font_color", UIColors.ON_INK)
	_field.add_theme_color_override(&"font_placeholder_color", UIColors.ON_INK_MUTED)
	_field.add_theme_color_override(&"caret_color", UIColors.ON_INK)
	_field.add_theme_color_override(&"clear_button_color", UIColors.ON_INK)
	_debounce = Timer.new()
	_debounce.one_shot = true
	_debounce.timeout.connect(_run_query)
	_field.add_child(_debounce)
	_field.text_changed.connect(func(t: String):
		_query = t
		params["q"] = t
		set_meta(&"scroll_y", 0)
		scroll_to_top()
		if t.strip_edges().is_empty():
			_debounce.stop()
			_run_query()
		else:
			# Durante a digitação, não deixar um resultado da consulta anterior clicável.
			_results.hide()
			_below.hide()
			_debounce.start(0.14))
	_field.text_submitted.connect(func(_t: String):
		if not _debounce.is_stopped():
			_debounce.stop()
			_run_query()
		_field.release_focus())
	h.add_child(_field)
	p.add_child(h)
	return p


## Liga e desliga as seções conforme a busca: com texto, só os resultados.
func _run_query() -> void:
	if _results == null:
		return
	_results.show()
	UIKit.clear(_results)
	var q := search_key(_query).strip_edges()
	_below.visible = q == "" and not params.get("athletes", false)
	if _below.visible:
		_results.hide()
		return
	if q.length() >= 2 and not params.get("athletes", false):
		_directions(q)
	var hits := _search(q)
	if hits.is_empty():
		if _results.get_child_count() == 0:
			_results.add_child(UIKit.state_block("empty", I18n.t("Sem resultados para “%s”") % _query.strip_edges(), I18n.t("Tente um sobrenome, uma sigla ou o nome de uma seção.")))
		return
	var w := world()
	_results.add_child(UIKit.section_header("Atletas · %d" % hits.size() if hits.size() < MAX_HITS else "Atletas · %d ou mais" % MAX_HITS))
	var page := ProgressiveRoster.new()
	_results.add_child(page)
	var fill := func(rows: Container, i: int): rows.add_child(_row(w, hits[i]))
	page.start(scroll(), UIKit.vbox(UITokens.S1), hits.size(), fill, int(get_meta(&"scroll_y", 0)))


## O mesmo campo encontra uma tela pelo título ou uma promoção pelo nome ou
## sigla. Só indexa as casas do mundo atual e encaminha pela série canônica.
func _directions(q: String) -> void:
	var w := world()
	if _org_names.is_empty():
		_org_names[Promotions.top_short()] = Promotions.top_name()
		var prospects := I18n.in_world("Contender Series")
		_org_names[prospects] = prospects
		for kind: String in Leagues.KINDS:
			_org_names[Leagues.short_of(kind)] = Leagues.name_of(kind)
		for title: String in DataDB.mma().get("continental", {}).values():
			_org_names[title] = title
		var national: Dictionary = DataDB.mma().get("national_promos", {})
		for nation: String in national:
			if nation.begins_with("_"):
				continue
			for item: Array in national[nation]:
				_org_names[item[0]] = item[0]
		for past: Array in RealWorld.historic_promos().values():
			for series: String in past:
				_org_names[series] = series
	var orgs: Array = []
	for series: String in _org_names:
		var title := String(_org_names[series])
		var real := RealOrgs.of_name(title)
		var long_name := String(real.get("completo", ""))
		var terms := " ".join([series, title, long_name, String(real.get("sigla", real.get("id", "")))])
		if not (" " + search_key(terms)).contains(" " + q):
			continue
		var ident := Promotions.ident_of_name(w, series + " 1")
		var badge := OrgBadge.make(ident, 30.0)
		var route := UIManager.push.bind("competicao", {"series": series})
		var info := long_name if long_name != "" and long_name != title else String(real.get("sede", ""))
		if info == "" and series != title:
			info = series
		orgs.append(UIKit.menu_row("", title, info, route, badge))
		if orgs.size() == 4:
			break
	if not orgs.is_empty():
		_results.add_child(UIKit.section_header(I18n.t("Organizações")))
		_results.add_child(UIKit.menu_group(orgs))
	var clubs := []
	for t: Team in w.teams.values():
		if t.kind == "academia" and (" " + search_key(t.name)).contains(" " + q):
			clubs.append(UIKit.menu_row("glove", t.name, t.city, UIManager.push.bind("academias", {"gym":t.name})))
			if clubs.size() >= 4:
				break
	if not clubs.is_empty():
		_results.add_child(UIKit.section_header("Academias"))
		_results.add_child(UIKit.menu_group(clubs))
	var links := _links.filter(func(it: Array) -> bool:
		return (" " + search_key(String(it[1]))).contains(" " + q))
	if "peso por peso".begins_with(q) or "pound for pound".begins_with(q) or q == "p4p":
		links.push_front(["chart", I18n.t("Peso por peso"), UIManager.push.bind("rankings", {"div": "p4p"}), I18n.t("Rankings")])
	if not links.is_empty():
		_results.add_child(UIKit.section_header(I18n.t("Menu")))
		for it: Array in links.slice(0, 4):
			_results.add_child(UIKit.menu_row(it[0], it[1], it[3] if it.size() > 3 else "", it[2]))


func _row(w: GameWorld, f: Fighter) -> Control:
	var fid := f.id
	var t := w.team(f.team_id)
	var bits: Array = [Matchmaker.division_short(f.division), f.record_text()]
	if f.retired:
		bits.append("Aposentado")
	elif params.get("athletes", false) and f.is_pro():
		bits.append(Watch.league(w, f))
	elif t != null:
		bits.append(t.name)
	return FightKit.fighter_row(w, f, func(): UIManager.push("fighter", {"id": fid}), " · ".join(bits),
		UIColors.MUTED if f.retired else Color(0, 0, 0, 0), "" if not f.retired else "—")


func _search(q: String) -> Array:
	var w := world()
	if _index.is_empty() or _index_week != w.week or _index.size() != w.fighters.size():
		_build_index(w)
	var words := q.split(" ", false)
	var scored: Array = []
	for id: int in _index:
		var hay: String = _index[id]
		var ok := true
		var score := 0.0
		for wd: String in words:
			var at := hay.find(" " + wd)
			if at < 0:
				ok = false
				break
			# Bater no começo do nome (primeiro nome, sobrenome) vale mais que na equipe ou país.
			score += 3.0 if at < hay.find("|") else 1.0
		if not ok:
			continue
		var f: Fighter = w.fighters[id]
		match params.get("scope", "all"):
			"home":
				if not Watch.home(w, f):
					continue
			"away":
				if f.retired or not f.is_pro() or Watch.home(w, f):
					continue
			"hot":
				if not Watch.hot(w, f):
					continue
				score += minf(f.streak, 8) * 0.2
			"follow":
				if not w.is_followed(f):
					continue
			"retired":
				if not f.retired:
					continue
		if not f.retired:
			score += 2.0
		var rk := w.rank_of(f)
		if rk >= 0 and rk <= 15:
			score += 2.0 - rk * 0.1
		score += f.level() * 0.01
		scored.append([score, f])
	scored.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var out: Array = []
	for s: Array in scored.slice(0, MAX_HITS):
		out.append(s[1])
	return out


## Cada atleta vira " nome sobrenome apelido | equipe país sigla": as palavras começam com espaço
## para a busca achar o começo delas.
func _build_index(w: GameWorld) -> void:
	_index.clear()
	_index_week = w.week
	for id: int in w.fighters:
		var f: Fighter = w.fighters[id]
		var t := w.team(f.team_id)
		var s := " %s %s %s | %s %s %s" % [f.first, f.last, f.nickname, t.name if t != null else "", DataDB.nation_name(f.nation), f.nation]
		if not f.retired and f.is_pro():
			s += " " + Watch.league(w, f)
			if Leagues.signed(f):
				s += " " + Leagues.short_of(Leagues.org_of(f))
		_index[id] = search_key(s)


## Minúsculas e sem acento: "Žukauskas" acha com "zuk", "Araújo" com "arau".
static func search_key(s: String) -> String:
	var low := s.to_lower()
	var out := ""
	for ch in low:
		out += FOLD.get(ch, ch)
	return out.replace("-", " ").replace("'", "").replace("\"", " ")


const FOLD := {"á": "a", "à": "a", "â": "a", "ã": "a", "ä": "a", "å": "a", "ą": "a", "ā": "a",
	"é": "e", "è": "e", "ê": "e", "ë": "e", "ę": "e", "ě": "e", "ē": "e",
	"í": "i", "ì": "i", "î": "i", "ï": "i", "ı": "i", "ī": "i",
	"ó": "o", "ò": "o", "ô": "o", "õ": "o", "ö": "o", "ø": "o", "ő": "o", "ō": "o",
	"ú": "u", "ù": "u", "û": "u", "ü": "u", "ů": "u", "ű": "u", "ū": "u",
	"ç": "c", "ć": "c", "č": "c", "ñ": "n", "ń": "n", "ň": "n", "š": "s", "ś": "s", "ş": "s", "ș": "s",
	"ž": "z", "ź": "z", "ż": "z", "ř": "r", "ď": "d", "đ": "d", "ť": "t", "ț": "t", "ł": "l", "ğ": "g",
	"ý": "y", "ÿ": "y", "æ": "ae", "œ": "oe", "ß": "ss"}


## Sem busca: vistos por último e as seções do jogo em grupos.
func _build_sections(w: GameWorld) -> void:
	var recent: Array = []
	for id: int in UIManager.recent_fighters:
		var f := w.fighter(id)
		if f != null:
			recent.append(f)
		if recent.size() >= RECENT_SHOWN:
			break
	if not recent.is_empty():
		_below.add_child(UIKit.ink_card(func(v: VBoxContainer):
			ArenaArt.mount(v.get_parent(), ArenaArt.Scene.TUNNEL, 0.43)
			v.add_child(UIKit.kicker(I18n.t("Vistos por último"), UIColors.ON_INK_MUTED))
			v.add_child(MenuKit.faces(w, recent, content_width() - 40, "recent"))
		, UITokens.S1))
	var pres := w.is_president()
	var athlete := w.role == "atleta"
	var pend := Inbox.pending(w).size() if w.user_team() != null else 0
	var box := I18n.t("%d para resolver") % pend if pend > 0 else I18n.t("Nada pendente")
	var mine := [
		["mail", I18n.t("Caixa de entrada"), _go.bind("inbox"), box, pend],
		["user", I18n.t("Assistente"), _go.bind("assistant"), I18n.t("Agenda e montagem de cards") if pres else I18n.t("Delegar tarefas")],
		["star", I18n.t("Temporada"), _go.bind("season"), I18n.t("Metas e conquistas")],
		["palette", I18n.t("Editor"), _go.bind("career_editor")],
	]
	if pres:
		mine.append(["play", I18n.t("Transmissão"), _go.bind("tv"), I18n.t("Contrato de TV e audiência")])
		mine.append(["belt", I18n.t("Cinturões"), UIManager.switch_area.bind("titles")])
	else:
		mine.append(["globe", I18n.t("Mundo da academia"), _go.bind("hub_world"), I18n.t("Agenda, temporada, prêmios e notícias")])
		mine.append(["money", I18n.t("Negócios"), _go.bind("business"), I18n.t("Alunos, turmas, loja e patrocínio")])
	if athlete:
		mine.clear()
		for tab: Array in BottomNav.TABS_BY_ROLE["atleta"]:
			mine.append([tab[2], I18n.t(tab[1]), UIManager.switch_area.bind(tab[0])])
		mine.append(["clock", I18n.t("Agenda e contratos"), _go.bind("athlete_office"), I18n.t("Patrocínio, academia e imprensa")])
	var league := [
		["chart", I18n.t("Rankings"), UIManager.switch_area.bind("rankings"), I18n.t("Categorias e peso por peso")],
		["hash", "Fighter Stats", _go.bind("fighter_stats"), I18n.t("Os números de cada lutador e o frente a frente")],
		["glove", I18n.t("Academias"), _go.bind("academias"), I18n.t("Equipes, elencos e próximos combates")],
		["globe", "Circuito mundial", _go.bind("circuito"), "Cards, chaves e disputas de cinturão"],
		["news", I18n.t("Combate"), _go.bind("combate"), I18n.t("Notícias, entrevistas, fotos, vídeos e peso por peso")],
		["play", "CagePulse TV", _go.bind("highlights"), I18n.t("Melhores momentos, eventos e especiais")],
		["list", I18n.t("Resultados"), _go.bind("results"), I18n.t("Os cards das últimas semanas, luta a luta")],
		["bolt", I18n.t("Rivalidades"), _go.bind("rivalidade"), I18n.t("Quem não se suporta, e por quê")],
		["trophy", I18n.t("Legado"), _go.bind("legacy"), I18n.t("Prêmios do ano, Hall da Fama e recordes")],
		["book", I18n.t("História da liga"), _go.bind("history"), I18n.t("Campeões de cada categoria desde 1993")],
		["users", I18n.t("Elencos das organizações"), _go.bind("elencos"), I18n.t("Principais nomes, promessas e quem dá para assinar")],
		["globe", I18n.t("Organizações do mundo"), _go.bind("competicao"), I18n.t("Eventos, radar de atletas, estatísticas e vídeos por liga")],
	]
	if not pres:
		league.insert(3, ["belt", I18n.t("Cinturões"), _go.bind("titles"), I18n.t("O campeão de cada categoria e a linhagem")])
	else:
		league.insert(3, ["card", I18n.t("Eventos"), UIManager.switch_area.bind("events")])
	if MirrorWorld.is_mirror(w):
		league.push_front(["users", "Elenco da VANTA", UIManager.push.bind("ufc_roster", {"career":true}), "Contratos, ranking e agenda"])
	elif w.plays_ufc() or (Promotions.licensed() and Promotions.ready(w)):
		league.push_front(["users", "Elenco do UFC", UIManager.push.bind("ufc_roster", {"career":true}), "Contratos, ranking e agenda"])
	if athlete:
		league = league.filter(func(item: Array) -> bool: return item[0] != "chart")
	else:
		league.push_front(["search", I18n.t("Buscar talentos"), UIManager.push.bind("talentos"), I18n.t("Viagens, observações e atletas em alta")])
	var news: Array = []
	var sports: Array = []
	for item: Array in league:
		if String(item[0]) in ["news", "play", "list", "bolt", "trophy", "book"]:
			news.append(item)
		else:
			sports.append(item)
	var tools := [
		["gear", I18n.t("Opções"), _go.bind("settings"), I18n.t("Imagem, som e carreira")],
		["down", I18n.t("Mods"), _go.bind("mods"), I18n.t("Baixar pacotes de nomes e imagens")],
		["chart", I18n.t("Laboratório"), _go.bind("laboratorio"), I18n.t("Teste do aparelho e ajustes da luta 3D")],
		["info", I18n.t("Créditos e licenças"), _go.bind("licenses")],
	]
	var name := I18n.t("Meu atleta") if athlete else (I18n.t("Organização") if pres else I18n.t("Minha academia"))
	if content_width() >= 1160:
		var spread := UIKit.hbox(24)
		_below.add_child(spread)
		for item: Array in [[name, mine], [I18n.t("Competições"), sports], [I18n.t("Notícias e história"), news]]:
			var desk := _group(item[0], item[1], true)
			desk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			spread.add_child(desk)
			if spread.get_child_count() == 1:
				desk.add_child(_group(I18n.t("Jogo"), tools, true))
	else:
		_below.add_child(_group(name, mine))
		_below.add_child(_group(I18n.t("Competições"), sports))
		_below.add_child(_group(I18n.t("Notícias e história"), news))
		_below.add_child(_group(I18n.t("Jogo"), tools))
		columnize(_below, 1 if not recent.is_empty() else 0, 2)


func _go(destination: String) -> void:
	UIManager.push(destination)


func _group(title: String, rows: Array, desktop := false) -> VBoxContainer:
	_links.append_array(rows)
	var v := UIKit.vbox(0)
	var label := UIKit.label(title, "Section")
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.custom_minimum_size.y = 61 if desktop else 58
	v.add_child(label)
	var cols := UILayout.columns_for(content_width(), 2)
	v.add_child(MenuKit.grid(rows, 400 if desktop else content_width() / cols - (20 if cols > 1 else 0), true))
	return v
