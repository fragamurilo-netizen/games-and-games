extends BaseScreen
## Rankings: uma fileira com todas as categorias e uma com os modos de ver. TV é o quadro da transmissão; Lista, a
## classificação inteira; Mundo, os melhores de todas as ligas; Radar, quem sobe, quem cai e quem merece chance. Com a
## tela deitada e no computador, a peça grande da esquerda acompanha quem está em foco. Aberta com `challenger`, vira a
## escolha de quem desafiar; com `spotlight`, os destaques do mundo.

const Board := preload("res://scripts/ui/components/ufc_rank_board.gd")
const OpeningRanks := preload("res://scripts/systems/opening_ranks.gd")
const RankMovement := preload("res://scripts/ui/components/ranking_movement_badge.gd")
const ProgressiveRoster := preload("res://scripts/ui/components/progressive_roster.gd")
const RadarPage := preload("res://scripts/ui/components/division_radar.gd")
const Spotlight := preload("res://scripts/ui/components/spotlight.gd")
const Watch := preload("res://scripts/systems/form_watch.gd")
const PAGE := 50
## Quanto do quadro da TV cabe ao lado da fila do cinturão.
const TV_SHARE := 1.75

## O último modo escolhido vale para a próxima visita.
static var _last := "tv"

var _div := "M70"
var _sex := "m"
var _view := "tv"
var _shown := PAGE
var _scope := "league"


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = "Rankings"
	max_content_width = 1600.0
	_view = "mundo" if bool(p.get("worldwide", false)) else ("radar" if bool(p.get("radar", false)) else _last)
	if p.has("div"):
		_div = String(p["div"])
	elif GameManager.world != null:
		var mine := GameManager.world.user_fighters()
		if not mine.is_empty():
			_div = (mine[0] as Fighter).division
	_sex = String(p.get("sex", DataDB.division(_div).get("sex", "m")))


func refresh() -> void:
	var w := world()
	if w == null:
		return
	if params.get("spotlight", false):
		screen_title = I18n.t("Destaques")
		UIManager.refresh_chrome()
		Spotlight.build(w, self)
		return
	var me := w.fighter(int(params.get("challenger", -1)))
	if me != null and _div == "p4p":
		_div = me.division
	screen_title = I18n.t("Desafiar") if me != null else "Rankings"
	screen_subtitle = I18n.t("Quem %s vai chamar") % me.short_name() if me != null else w.league_name()
	UIManager.refresh_chrome()
	reset().add_theme_constant_override(&"separation", UITokens.S3)
	if me != null:
		_rivals(w, me)
		return
	sections(_tabs(), _key(), _set_division)
	match _mode(w):
		"tv":
			_tv(w)
		"lista":
			_list(w)
		"mundo":
			_world(w)
		"radar":
			RadarPage.build(self, _page(w, null), w, _div, _scope, _set_scope)
	TutorialKit.tip(self, "rankings")


# --- O que mostrar -----------------------------------------------------------------------

func _tabs() -> Array:
	var out: Array = []
	for sex: String in ["m", "f"]:
		out.append(["p4p" if sex == "m" else "p4pf", "Peso por peso" if sex == "m" else "Peso por peso (F)"])
		for d: Dictionary in DataDB.divisions():
			if d.sex == sex:
				out.append([String(d.id), Matchmaker.division_short(String(d.id))])
	return out


func _key() -> String:
	return "p4pf" if _div == "p4p" and _sex == "f" else _div


func _set_division(key: String) -> void:
	_sex = "f" if key == "p4pf" else String(DataDB.division(key).get("sex", "m"))
	_div = "p4p" if key == "p4pf" else key
	_shown = PAGE
	_again()


func _set_scope(key: String) -> void:
	_scope = key
	_again()


func _change_view(key: String) -> void:
	_view = key
	_last = key
	_again()


func _again() -> void:
	set_meta(&"scroll_y", 0)
	scroll_to_top()
	refresh()


## O quadro da TV é o da liga licenciada, só nas categorias que ela tem.
func _on_tv(w: GameWorld) -> bool:
	return (w.plays_ufc() or (Promotions.licensed() and Promotions.ready(w))) and Promotions.has_division(w, _div)


func _mode(w: GameWorld) -> String:
	if (_view == "tv" and not _on_tv(w)) or (_view == "radar" and _div == "p4p"):
		return "lista"
	return _view


func _modes(w: GameWorld) -> Control:
	var items: Array = [["lista", "Lista"], ["mundo", "Mundo"]]
	if _on_tv(w):
		items.push_front(["tv", "TV"])
	if _div != "p4p":
		items.append(["radar", "Radar"])
	return UIKit.segment(items, _mode(w), _change_view)


## Os modos em cima da página; com a tela larga, `head` fica ao lado dela.
func _page(w: GameWorld, head: Control, share := 0.62) -> VBoxContainer:
	if UILayout.side_by_side() and head != null:
		var page := beside(head, share)
		page.add_child(_modes(w))
		return page
	content().add_child(_modes(w))
	if head != null:
		content().add_child(head)
	return content()


# --- TV ----------------------------------------------------------------------------------

func _tv(w: GameWorld) -> void:
	var ids := _ids(w)
	if _div == "p4p" and ids.is_empty():
		_page(w, null).add_child(HubKit.idle(I18n.t("Ninguém com cartel para a lista ainda"), "noite"))
		return
	var width := content_width()
	if UILayout.side_by_side():
		width = (width - SPLIT) * TV_SHARE / (1.0 + TV_SHARE)
	var page := _page(w, Board.new().setup(w, _div, _champ(w), ids, width, _open), TV_SHARE)
	if _div != "p4p":
		_race(w, page)
	page.add_child(_index(w, ids))


## A disputa do cinturão: a luta marcada ou o que trava a próxima, e quem está mais perto.
func _race(w: GameWorld, page: VBoxContainer) -> void:
	var b := Titles.booked(w, _div)
	var ticket := FightTicket.of_bout(w, b, I18n.t("Vale o cinturão interino") if b.interim else I18n.t("Vale o cinturão")) if b != null else null
	var out := Titles.champion_out(w, _div)
	if ticket != null:
		page.add_child(ticket.open(UIManager.push.bind("event", {"id": b.event_id})))
	elif _champ(w) == null:
		page.add_child(DuelSheet.warn(Org.vacancy_text(w, _div)))
	elif out != "":
		page.add_child(DuelSheet.warn(SeasonKit.cap(out)))
	var line := Rankings.title_queue(w, _div, 5 if UILayout.side_by_side() else 3)
	if b != null:
		line = line.filter(func(f: Fighter) -> bool: return not b.has(f.id))
	if line.is_empty():
		return
	var v := UIKit.vbox(0)
	v.add_child(UIKit.section_header("Na fila do cinturão"))
	for f: Fighter in line:
		v.add_child(FightKit.fighter_row(w, f, _open.bind(f), _claim(w, f), Color(0, 0, 0, 0), "", null, "", Color(0, 0, 0, 0), _lead(w, f, str(w.rank_of(f)))))
	page.add_child(v)


func _claim(w: GameWorld, f: Fighter) -> String:
	var words := Rankings.claim_line(Rankings.claim(w, f))
	if words != "":
		return words
	return I18n.t("%d vitórias seguidas") % f.streak if f.streak > 1 else f.record_text()


# --- Lista -------------------------------------------------------------------------------

func _ids(w: GameWorld) -> Array:
	return Rankings.p4p(w, _sex) if _div == "p4p" else OpeningRanks.ids(w, _div)


func _champ(w: GameWorld) -> Fighter:
	return w.fighter(int(w.champions.get(_div, -1)))


func _list(w: GameWorld) -> void:
	var ids := _ids(w)
	var champ := _champ(w)
	if champ == null and not ids.is_empty():
		champ = w.fighter(int(ids[0]))
	var page := _page(w, _poster(w, champ) if UILayout.side_by_side() and champ != null else null)
	if ids.is_empty():
		page.add_child(HubKit.idle(I18n.t("Ninguém com cartel para a lista ainda"), "noite"))
		return
	if _div != "p4p":
		if not Promotions.has_division(w, _div) and Promotions.ready(w):
			page.add_child(DuelSheet.warn(I18n.t("O %s não tem esta categoria. Os atletas lutam nos eventos regionais.") % Promotions.top_short(), UIColors.MUTED))
		elif _champ(w) == null:
			page.add_child(DuelSheet.warn(Org.vacancy_text(w, _div)))
	var outside := [false]
	# O campeão abre a lista, antes do primeiro.
	var lead := 1 if _div != "p4p" and _champ(w) != null else 0
	_fill(page, ids.size() + lead, func(list: Container, at: int):
		var i := at - lead
		if i < 0:
			list.add_child(_row(w, champ, "C"))
			return
		var f := w.fighter(int(ids[i]))
		if f == null:
			return
		if _div != "p4p" and Promotions.ready(w) and not Promotions.on_roster(w, f) and not outside[0]:
			outside[0] = true
			list.add_child(UIKit.section_header(I18n.t("Fora do %s") % Promotions.top_short()))
		list.add_child(_row(w, f, str(i + 1), i)))
	page.add_child(_index(w, ids))


## As primeiras linhas saem na hora; o resto entra conforme a página corre, de cinquenta em cinquenta.
func _fill(page: VBoxContainer, count: int, row: Callable) -> void:
	var list := ProgressiveRoster.new()
	page.add_child(list)
	list.start(scroll(), UIKit.vbox(0), mini(_shown, count), row, int(get_meta(&"scroll_y", 0)))
	if _shown < count:
		list.page_button(func():
			_shown += PAGE
			list.extend(mini(_shown, count), _shown < count))


func _row(w: GameWorld, f: Fighter, pos: String, index := -1) -> Control:
	var words := ""
	var move: Control
	if _div == "p4p":
		var div := String(Rankings.p4p_details(w, f).get("div", f.division))
		var belts := w.champions.values().count(f.id)
		var place := I18n.t("Dois cinturões") if belts > 1 else ((I18n.t("Campeã") if f.is_female() else I18n.t("Campeão")) if belts > 0 else ("#%d" % w.rank_of(f) if w.rank_of(f) > 0 else ""))
		words = " · ".join([Matchmaker.division_short(div), place, f.record_text()].filter(func(x: String) -> bool: return x != ""))
		move = _p4p_move(w, f, index)
	else:
		var team := w.team(f.team_id)
		var idle := Rankings._idle(w, f) if index < Rankings.RANKED and f.bout_id < 0 and pos != "C" and not w.is_interim(f) else 0
		var note := team.short if team != null else ""
		if f.division != _div:
			note = I18n.t("Também no %s") % Matchmaker.division_short(f.division)
		elif w.is_interim(f):
			note = I18n.t("Campeã interina") if f.is_female() else I18n.t("Campeão interino")
		elif idle > Rankings.IDLE_SLIDE:
			note = I18n.t("%d semanas sem lutar") % idle
		elif pos == "C":
			note = Fmt.plural(f.title_defenses, "defesa", "defesas")
		words = " · ".join([f.record_text(), note].filter(func(x: String) -> bool: return x != ""))
		move = RankMovement.make(w, f, 20) if f.division == _div and pos != "C" and RankMovement.state(w, f).kind != "same" else Control.new()
	var row := FightKit.fighter_row(w, f, _open.bind(f), words, Color(0, 0, 0, 0), "", move, "", Color(0, 0, 0, 0), _lead(w, f, pos))
	if look != null:
		look.follow(row.find_child("Tap", true, false), str(f.id), _poster.bind(w, f))
	return row


## A posição em letra de cartaz: o campeão no dourado do cinturão, a casa em vermelho.
func _lead(w: GameWorld, f: Fighter, pos: String) -> Label:
	var tint := ChampBelt.GOLD if pos == "C" else (UIColors.L_RED if w.is_user_fighter(f) else UIColors.TEXT)
	var l := UIKit.label(pos, "Stat")
	l.add_theme_font_size_override(&"font_size", 34 if pos.length() < 3 else 26)
	l.add_theme_color_override(&"font_color", UIColors.ink(tint) if pos == "C" else tint)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.custom_minimum_size.x = 44
	return l


func _p4p_move(w: GameWorld, f: Fighter, index: int) -> Label:
	var move := Combate.p4p_move(w, _sex == "f", f, index)
	if move == 0:
		return UIKit.label("", "Caps")
	return UIKit.colored(I18n.t("Novo") if move == 99 else ("▲%d" % move if move > 0 else "▼%d" % -move), UIColors.ink(UIColors.GREEN if move > 0 else UIColors.RED), "Caps")


func _poster(w: GameWorld, f: Fighter) -> Control:
	var p := AthletePoster.of_athlete(w, f)
	p.custom_minimum_size.y = clampf(UILayout.viewport.y - 230.0, 300.0, 820.0)
	return p.open(_open.bind(f), f.display_name())


# --- Mundo -------------------------------------------------------------------------------

func _world(w: GameWorld) -> void:
	var rows := Rankings.worldwide(w, _sex, _div)
	var top := w.fighter(int(rows[0].id)) if not rows.is_empty() else null
	var page := _page(w, _poster(w, top) if UILayout.side_by_side() and top != null else null)
	if top == null:
		page.add_child(HubKit.idle(I18n.t("Ninguém com cartel para a lista ainda"), "noite"))
		return
	_fill(page, rows.size(), func(list: Container, i: int):
		var f := w.fighter(int(rows[i].id))
		var words := Watch.league(w, f)
		if bool(rows[i].belt):
			words = (I18n.t("Campeã do %s") if f.is_female() else I18n.t("Campeão do %s")) % words
		if _div == "p4p":
			words += " · " + Matchmaker.division_short(f.division)
		var row := FightKit.fighter_row(w, f, _open.bind(f), words, Color(0, 0, 0, 0), f.record_text(), null, "", Color(0, 0, 0, 0), _lead(w, f, str(i + 1)))
		if look != null:
			look.follow(row.find_child("Tap", true, false), str(f.id), _poster.bind(w, f))
		list.add_child(row))


# --- Desafio -----------------------------------------------------------------------------

## Quem ele pode chamar vem primeiro, com o cartaz da luta ao lado; embaixo, quem está fora de alcance e por quê.
func _rivals(w: GameWorld, me: Fighter) -> void:
	var can: Array = []
	var cannot: Array = []
	var ids: Array = (w.rankings.get(_div, []) as Array).duplicate()
	ids.push_front(int(w.champions.get(_div, -1)))
	for id: Variant in ids:
		var f := w.fighter(int(id))
		if f == null or w.is_user_fighter(f):
			continue
		var why := Matchmaker.challenge_block_reason(w, me, f)
		if why == "":
			can.append(f)
		elif cannot.size() < 15:
			cannot.append([f, why])
	var duel := func(f: Fighter) -> Control:
		var p := FightPoster.of_pair(w, me, f, I18n.t("Desafio"), Matchmaker.division_short(_div), OrgLook.top(w))
		return HubKit.sized(p, true)
	var page := beside(duel.call(can[0]) if UILayout.side_by_side() and not can.is_empty() else null, 1.1)
	if can.is_empty():
		# Um motivo só para todos é dele, não dos rivais.
		var his := not cannot.is_empty() and cannot.all(func(x: Array) -> bool: return x[1] == cannot[0][1])
		page.add_child(HubKit.idle(I18n.t("%s não pode desafiar agora") % me.short_name() if his else I18n.t("Ninguém aceita agora")))
		if his:
			page.add_child(DuelSheet.warn(String(cannot[0][1])))
			return
	else:
		page.add_child(UIKit.section_header("Podem aceitar"))
	_fill(page, can.size(), func(list: Container, i: int):
		var f: Fighter = can[i]
		var row := FightKit.fighter_row(w, f, _open.bind(f), "%s · %s" % [f.record_text(), Styles.describe(f)], Color(0, 0, 0, 0), " ", null, "", Color(0, 0, 0, 0), _lead(w, f, "C" if w.rank_of(f) == 0 else str(w.rank_of(f))))
		if look != null:
			look.follow(row.find_child("Tap", true, false), str(f.id), duel.bind(f))
		list.add_child(row))
	if cannot.is_empty():
		return
	page.add_child(UIKit.section_header("Fora de alcance"))
	for one: Array in cannot:
		var f: Fighter = one[0]
		var row := FightKit.fighter_row(w, f, UIManager.push.bind("fighter", {"id": f.id}), "%s · %s" % [f.record_text(), Styles.describe(f)], Color(0, 0, 0, 0), " ", null, "", Color(0, 0, 0, 0), _lead(w, f, "C" if w.rank_of(f) == 0 else str(w.rank_of(f))), UIKit.label(String(one[1]), "Small", true))
		page.add_child(row)


func _open(f: Fighter) -> void:
	var me := int(params.get("challenger", -1))
	if me >= 0 and not world().is_user_fighter(f):
		UIManager.push("challenge", {"mine": me, "target": f.id})
	else:
		UIManager.push("fighter", {"id": f.id})


# --- Índice ------------------------------------------------------------------------------

func _index(w: GameWorld, ids: Array) -> Control:
	var lines: Array = []
	if _div == "p4p":
		if not ids.is_empty():
			lines.append(ProgrammeLine.make(I18n.t("Como a nota é feita"), "", _p4p_guide.bind(w, ids)))
	else:
		lines.append(ProgrammeLine.make(I18n.t("Cinturão e linhagem"), "", UIManager.push.bind("titles", {"division": _div})))
		lines.append(ProgrammeLine.make(I18n.t("Como o ranking anda"), "", _rank_guide))
	lines.append(ProgrammeLine.make(I18n.t("Destaques do mundo"), "", UIManager.push.bind("rankings", {"spotlight": true})))
	if w.plays_ufc() or (Promotions.licensed() and Promotions.ready(w)):
		lines.append(ProgrammeLine.make(I18n.t("Elenco UFC"), "", UIManager.push.bind("ufc_roster", {"career": true, "div": "" if _div == "p4p" else _div})))
	return HubKit.index(lines)


func _rank_guide() -> void:
	var sheet := UIKit.vbox(UITokens.S2)
	sheet.custom_minimum_size.x = 560
	sheet.add_child(UIKit.label("Como o ranking anda", "Title"))
	for row: Array in [
		["Top 15", "Ao vencer alguém acima, você passa à frente dele. Se bater um dos 15, entra na lista. Uma vitória apertada sobre alguém abaixo mantém sua posição."],
		["Cinturão", "Quem perde o título volta ao topo da fila. O interino tem prioridade para unificar os cinturões."],
		["Inatividade", "Após 52 semanas sem lutar, quem está sem luta marcada pode cair a cada oito semanas. Após 78 semanas, a vaga fica em disputa."],
		["Vagas abertas", "Contam os resultados, a força dos adversários na data da luta, a sequência e o tempo parado."],
	]:
		sheet.add_child(UIKit.label(row[0], "H3"))
		sheet.add_child(UIKit.label(row[1], "Small", true))
	sheet.add_child(UIKit.button("Fechar", "InkButton", UIManager.close_modal))
	UIManager.show_modal(sheet, true)


## A nota de cada um no peso por peso, parcela por parcela. As setas trocam de atleta.
func _p4p_guide(w: GameWorld, ids: Array, at := 0) -> void:
	var sheet := UIKit.vbox(UITokens.S2)
	sheet.custom_minimum_size.x = 560
	sheet.add_child(UIKit.label("Como a nota é feita", "Title"))
	var choices: Array = []
	for i in ids.size():
		choices.append([str(i), "#%d %s" % [i + 1, w.fighter(ids[i]).short_name()]])
	var body := UIKit.vbox(2)
	var show_score := func(index: String):
		UIKit.clear(body)
		var f := w.fighter(int(ids[int(index)]))
		var parts := Rankings.p4p_details(w, f)
		if parts.is_empty():
			return
		var list: Array = []
		if parts.weight > 0.0:
			list.append([I18n.t("Painel inicial · %d%%") % roundi(parts.weight * 100.0), ("%+.1f" % parts.opening).replace(".", ","), UIColors.TEXT])
		for row: Array in [["titles", "Títulos e defesas"], ["standing", "Força na categoria"], ["results", "Resultados recentes"], ["streak", "Sequência"], ["idle", "Inatividade"]]:
			if parts.weight == 1.0:
				continue
			var score := float(parts[row[0]])
			list.append([I18n.t(row[1]), ("%+.1f" % score).replace(".", ",") if absf(score) >= 0.05 else "0", UIColors.RED if score < -0.05 else UIColors.TEXT])
		list.append([I18n.t("Total"), ("%.1f" % parts.score).replace(".", ",")])
		body.add_child(DuelSheet.facts(list))
	sheet.add_child(UIKit.scroll_tabs(choices, str(at), show_score))
	sheet.add_child(body)
	show_score.call(str(at))
	var rules := ["A força combina a posição com o desempenho do atleta em relação à elite do peso.",
		"Contam até seis lutas da liga em dois anos. Repetir uma vitória rende menos. A inatividade desconta pontos após 32 semanas."]
	if w.site.has("p4p_seed"):
		rules.push_front("Na largada, o jogo dá 75 pontos ao primeiro e 5 ao décimo quinto. Esse peso inicial cai a cada semana e zera após três lutas na liga ou um ano.")
	for text: String in rules:
		sheet.add_child(UIKit.label(text, "Small", true))
	sheet.add_child(UIKit.button("Fechar", "InkButton", UIManager.close_modal))
	UIManager.show_modal(sheet, true)
