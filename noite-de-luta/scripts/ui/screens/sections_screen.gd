extends BaseScreen
## Menu do jogo (1.72), aberto pelo ícone de três tracinhos no cabeçalho, como o menu do site de
## uma liga grande: a busca de atletas no topo, os atletas vistos por último e todas as seções em
## grupos. Qualquer página fica a dois toques de qualquer tela, sem caçar atalho no fim do Início
## nem as Opções no pé da Academia.
##
## A busca roda no mundo inteiro (ativos e aposentados): nome, apelido, equipe e país. Cada
## palavra digitada tem de começar uma palavra do atleta; sem acento e sem diferença de maiúscula.

const MAX_HITS := 30
const ProgressiveRoster := preload("res://scripts/ui/components/progressive_roster.gd")
var _debounce: Timer
## Atletas que o jogador abriu nesta sessão, do mais recente para o mais antigo (UIManager anota).
const RECENT_SHOWN := 5

var _query := ""
var _field: LineEdit
var _results: VBoxContainer
var _below: VBoxContainer
## Índice da busca: id -> texto normalizado. Montado na primeira letra, refeito quando a semana muda.
var _index: Dictionary = {}
var _index_week := -1


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = "Menu"
	_query = String(p.get("q", ""))


func refresh() -> void:
	var w := world()
	if w == null:
		return
	screen_subtitle = w.league_name()
	UIManager.refresh_chrome()
	var c := reset()
	c.add_child(_search_box())
	_results = UIKit.vbox(UITokens.S1)
	c.add_child(_results)
	_below = UIKit.vbox(UITokens.S3)
	c.add_child(_below)
	_build_sections(w)
	_run_query()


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
	_field.placeholder_text = "Buscar atleta, apelido, equipe ou país"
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
	_below.visible = q == ""
	if q == "":
		return
	var hits := _search(q)
	if hits.is_empty():
		_results.add_child(UIKit.state_block("empty", "Ninguém com \"%s\"" % _query.strip_edges(), "Tente o sobrenome, o apelido, a equipe ou o país."))
		return
	var w := world()
	_results.add_child(UIKit.section_header("Atletas · %d" % hits.size() if hits.size() < MAX_HITS else "Atletas · %d ou mais" % MAX_HITS))
	var page := ProgressiveRoster.new()
	_results.add_child(page)
	var fill := func(rows: Container, i: int): rows.add_child(_row(w, hits[i]))
	page.start(scroll(), UIKit.vbox(UITokens.S1), hits.size(), fill, int(get_meta(&"scroll_y", 0)))


func _row(w: GameWorld, f: Fighter) -> Control:
	var fid := f.id
	var t := w.team(f.team_id)
	var bits: Array = [Matchmaker.division_short(f.division), f.record_text()]
	if f.retired:
		bits.append("Aposentado")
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
		var v := UIKit.vbox(UITokens.S1)
		v.add_child(UIKit.section_header("Vistos por último"))
		for f: Fighter in recent:
			v.add_child(_row(w, f))
		_below.add_child(v)
	var pres := w.is_president()
	var league: Array = [
		UIKit.menu_row("news", "Combate", "Capa, notícias, matérias e peso por peso", func(): UIManager.push("combate")),
		UIKit.menu_row("list", "Resultados", "Os cards das últimas semanas, luta a luta", func(): UIManager.push("results")),
		UIKit.menu_row("play", I18n.t("Melhores momentos"), I18n.t("Reveja as lutas de todas as organizações"), func(): UIManager.push("highlights")),
		UIKit.menu_row("bolt", "Rivalidades", "Quem não se suporta, e por quê", func(): UIManager.push("rivalidade")),
		UIKit.menu_row("trophy", "Legado", "Prêmios do ano, Hall da Fama e recordes", func(): UIManager.push("legacy")),
		UIKit.menu_row("book", "História da liga", "Campeões de cada categoria desde 1993", func(): UIManager.push("history")),
		UIKit.menu_row("globe", "Organizações do mundo", "Circuitos, promoções e os cinturões de cada casa", func(): UIManager.push("competicao")),
	]
	if not pres:
		league.insert(2, UIKit.menu_row("belt", "Cinturões", "O campeão de cada categoria e a linhagem", func(): UIManager.push("titles")))
	_below.add_child(_group("A liga", league))
	var mine: Array = []
	if pres:
		mine.append(UIKit.menu_row("user", I18n.t("Assistente"), I18n.t("Agenda e montagem de cards"), func(): UIManager.push("assistant")))
		mine.append(UIKit.menu_row("star", "Temporada", "Metas do ano e o que já foi cumprido", func(): UIManager.push("season")))
		mine.append(UIKit.menu_row("play", "Transmissão", "Contrato de TV e audiência", func(): UIManager.push("tv")))
	else:
		mine.append(UIKit.menu_row("globe", "Mundo da academia", "Agenda, temporada, prêmios e notícias", func(): UIManager.push("hub_world")))
		mine.append(UIKit.menu_row("star", "Temporada", "Metas do ano, cidade e conquistas", func(): UIManager.push("season")))
		mine.append(UIKit.menu_row("money", "Negócios", "Alunos, turmas, loja e patrocínio", func(): UIManager.push("business")))
		mine.append(UIKit.menu_row("user", "Assistente", "Quem cuida do que por você", func(): UIManager.push("assistant")))
	var pend := Inbox.pending(w).size() if w.user_team() != null else 0
	mine.insert(0, UIKit.menu_row("mail", "Caixa de entrada", ("%d para resolver" % pend) if pend > 0 else "Nada pendente", func(): UIManager.push("inbox")))
	_below.add_child(_group("Organização" if pres else "Sua academia", mine))
	_below.add_child(_group("Jogo", [
		UIKit.menu_row("gear", "Opções", "Aparência, som, idioma e salvar", func(): UIManager.push("settings")),
		UIKit.menu_row("info", "Créditos e licenças", "", func(): UIManager.push("licenses")),
	]))
	# Tablet e celular deitado: os grupos em duas colunas.
	columnize(_below, 0, 2)


func _group(title: String, rows: Array) -> Control:
	var v := UIKit.vbox(UITokens.S1)
	v.add_child(UIKit.section_header(title))
	v.add_child(UIKit.menu_group(rows))
	return v
