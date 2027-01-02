extends BaseScreen
## Fighter Stats. Sem parâmetros: a categoria inteira em ordem numa medida, em lista ou em mapa. Com {id}: os números de
## um lutador. Com {id, vs}: os dois frente a frente.

const Stats := preload("res://scripts/systems/fighter_stats.gd")
const Splits := preload("res://scripts/systems/fight_splits.gd")
const StatMap := preload("res://scripts/ui/components/stat_map.gd")
const Kit := preload("res://scripts/ui/components/stat_kit.gd")
const Wheel := preload("res://scripts/ui/components/stat_wheel.gd")
const ProgressiveRoster := preload("res://scripts/ui/components/progressive_roster.gd")
const TABS := [["geral", "Geral"], ["pe", "Em pé"], ["chao", "Chão"], ["lutas", "Lutas"]]
var _tab := "geral"
var _div := ""
var _metric := "slpm"
var _scope := "liga"
var _view := "lista"
var _chart := "troca"
const CHAMP := Color("#E0AE4A")
## Mapas da categoria: chave -> [nome, medida na horizontal, medida na vertical, cantos].
const CHARTS := {
	"troca": ["Acerta e leva", "slpm", "sapm", ["Pouco volume, pouco dano", "Acerta e não leva", "Acerta pouco e leva", "Troca franca"]],
	"mira": ["Precisão e defesa", "acc", "def", ["Difícil de achar", "Técnico completo", "Sem mira nem guarda", "Atirador exposto"]],
	"queda": ["Quedas dos dois lados", "td15", "tddef", ["Fica em pé", "Dono da queda", "Cai fácil", "Derruba e cai"]],
	"fim": ["Como resolve", "kd", "sub15", ["Caçador de finalização", "Perigo em tudo", "Vai para a decisão", "Mão pesada"]],
}


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = "Fighter Stats"
	_tab = {"recortes": "geral"}.get(p.get("tab", ""), String(p.get("tab", "geral")))
	_div = String(p.get("div", ""))


func refresh() -> void:
	var w := world()
	if w == null:
		return
	var c := reset()
	if not params.has("id"):
		_division(w)
		return
	var f := w.fighter(int(params["id"]))
	if f == null:
		c.add_child(HubKit.idle(I18n.t("Fora do mundo"), "academia"))
		return
	screen_subtitle = Matchmaker.division_short(f.division)
	UIManager.refresh_chrome()
	var other := w.fighter(int(params.get("vs", -1)))
	if f.is_pro() and other != null and other.is_pro():
		_versus(w, f, other)
	else:
		_page(w, f)


# --- A categoria --------------------------------------------------------------------------------

func _start_division(w: GameWorld) -> String:
	for f: Fighter in w.user_fighters():
		if f.is_pro():
			return f.division
	return String((DataDB.divisions()[0] as Dictionary)["id"])


func _division(w: GameWorld) -> void:
	if _div == "":
		_div = _start_division(w)
	screen_subtitle = Matchmaker.division_short(_div)
	UIManager.refresh_chrome()
	var rows := Stats.table(w, _div, [], _scope == "liga")
	var ids := Stats.order(rows, _metric)
	var champ := int(w.champions.get(_div, -1))
	var first := -1
	if not ids.is_empty():
		first = (champ if rows.has(champ) else int(Stats.order(rows, String(CHARTS[_chart][1]))[0])) if _view == "mapa" else int(ids[0])
	var page := beside(_ahead(w, rows, first) if UILayout.side_by_side() and first >= 0 else null, 0.72)
	page.add_child(_filters(w))
	if ids.is_empty():
		page.add_child(HubKit.idle(I18n.t("Ninguém com três lutas"), "academia"))
		return
	if _view == "mapa":
		_map(page, w, rows, first)
		return
	var list := ProgressiveRoster.new()
	page.add_child(PaperSheet.of(list))
	list.start(scroll(), UIKit.vbox(0), ids.size(), func(box: Container, i: int):
		var r := _person(w, w.fighter(int(ids[i])), Stats.text(_metric, float(rows[ids[i]][_metric])))
		r.lead = str(i + 1)
		if look != null:
			look.follow(r, str(ids[i]), _ahead.bind(w, rows, int(ids[i])))
		box.add_child(r), int(get_meta(&"scroll_y", 0)))


func _filters(w: GameWorld) -> Control:
	var set_to := func(k: String, field: StringName):
		set(field, k)
		_top()
	var v := OptionList.new()
	v.add(OptionRow.pick(I18n.t("Categoria"), DataDB.divisions().map(func(d: Dictionary) -> Array: return [String(d.id), Matchmaker.division_short(d.id)]), _div, set_to.bind(&"_div")))
	v.add(OptionRow.pick(I18n.t("Quem"), [["liga", w.league_short()], ["mundo", I18n.t("Mundo inteiro")]], _scope, set_to.bind(&"_scope")))
	v.add(OptionRow.pick(I18n.t("Ver como"), [["lista", I18n.t("Lista")], ["mapa", I18n.t("Mapa")]], _view, set_to.bind(&"_view")))
	if _view == "mapa":
		v.add(OptionRow.pick(I18n.t("Mapa"), CHARTS.keys().map(func(k: String) -> Array: return [k, I18n.t(CHARTS[k][0])]), _chart, set_to.bind(&"_chart")))
	else:
		v.add(OptionRow.pick(I18n.t("Número"), Stats.METRICS.keys().map(func(k: String) -> Array: return [k, I18n.t((Stats.METRICS[k] as Array)[3])]), _metric, set_to.bind(&"_metric"), I18n.t((Stats.METRICS[_metric] as Array)[0])))
	return v


## Uma pessoa na folha, com o número que está em jogo na ponta.
func _person(w: GameWorld, f: Fighter, value: String) -> PaperRow:
	var r := PaperRow.of(w, f, UIManager.push.bind("fighter_stats", {"id": f.id}))
	r.under = w.rank_text(f)
	r.side = value
	r.low = f.record_text()
	r.mine = w.is_user_fighter(f)
	return r


## Com a tela larga: o cartaz de quem está em foco e o desenho dele na categoria.
func _ahead(w: GameWorld, rows: Dictionary, id: int) -> Control:
	var f := w.fighter(id)
	var v := UIKit.vbox(10)
	var p := AthletePoster.of_athlete(w, f).open(UIManager.push.bind("fighter_stats", {"id": id}), f.display_name())
	p.custom_minimum_size.y = clampf(HubKit.free_height() - 300.0, 220.0, 560.0)
	v.add_child(p)
	var wheel := Wheel.make(rows, [id], [UIColors.L_RED])
	wheel.custom_minimum_size.y = 290
	v.add_child(wheel)
	return v


## A categoria inteira em um quadro: quem está no alto do ranking e quem é seu ganham cor.
func _map(c: VBoxContainer, w: GameWorld, rows: Dictionary, first: int) -> void:
	var info: Array = CHARTS[_chart]
	var top15 := (w.rankings.get(_div, []) as Array).slice(0, 15)
	var champ := int(w.champions.get(_div, -1))
	var list: Array = []
	for id: int in rows:
		var f := w.fighter(id)
		var mine := w.is_user_fighter(f)
		var tint := UIColors.L_RED if mine else (CHAMP if id == champ else (UIColors.TEXT if id in top15 else UIColors.DIM))
		list.append({"id": id, "x": float(rows[id][info[1]]), "y": float(rows[id][info[2]]), "tint": tint, "name": f.short_name(), "strong": mine or id == champ or id in top15})
	var chart := StatMap.new()
	chart.name = "StatMap"
	chart.dark = not UIColors.light
	var less := int((Stats.METRICS[info[2]] as Array)[2]) < 0
	chart.setup(list, [(Stats.METRICS[info[1]] as Array)[3], (Stats.METRICS[info[2]] as Array)[3]], info[3], less)
	c.add_child(chart)
	c.add_child(_legend([["Campeão", CHAMP], ["Ranking", UIColors.TEXT], ["Sua equipe", UIColors.L_RED]]))
	var detail := UIKit.vbox(0)
	c.add_child(PaperSheet.of(detail))
	var show := func(id: int):
		UIKit.clear(detail)
		var r := _person(w, w.fighter(id), Stats.text(info[1], rows[id][info[1]]))
		r.under = I18n.t((Stats.METRICS[info[1]] as Array)[3])
		r.side = Stats.text(info[1], rows[id][info[1]])
		r.low = "%s %s" % [I18n.t((Stats.METRICS[info[2]] as Array)[3]), Stats.text(info[2], rows[id][info[2]])]
		detail.add_child(r)
		if look != null:
			look.turn(str(id), _ahead.bind(w, rows, id))
	chart.picked.connect(show)
	chart.chosen = first
	show.call(first)


func _legend(items: Array) -> Control:
	var h := HFlowContainer.new()
	h.add_theme_constant_override(&"h_separation", 18)
	for it: Array in items:
		var one := UIKit.hbox(6)
		var dot := ColorRect.new()
		dot.color = it[1]
		dot.custom_minimum_size = Vector2(12, 12)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		one.add_child(dot)
		one.add_child(UIKit.label(String(it[0]), "Small"))
		h.add_child(one)
	return h


func _top() -> void:
	set_meta(&"scroll_y", 0)
	scroll_to_top()
	refresh()


# --- Um lutador -----------------------------------------------------------------------------------

func _page(w: GameWorld, f: Fighter) -> void:
	var page := beside(_cover(w, f), 0.62)
	if not f.is_pro():
		page.add_child(HubKit.idle(I18n.t("Ainda é amador"), "academia"))
		return
	sections(TABS, _tab, func(k: String):
		_tab = k
		refresh(), page)
	var at := page.get_child_count()
	var league := Stats.in_league(w, f)
	var rows := Stats.table(w, f.division, [f], league)
	match _tab:
		"geral":
			_general(page, w, f, rows)
		"pe":
			_striking(page, f, rows)
		"chao":
			_grappling(page, f, rows)
		"lutas":
			_bouts(page, w, f)
	if _tab != "lutas":
		columnize(page, at, 2, 2)


## O cartaz e o que se faz daqui.
func _cover(w: GameWorld, f: Fighter) -> Control:
	var v := UIKit.vbox(UITokens.S2)
	var p := AthletePoster.of_athlete(w, f)
	var tall := UILayout.viewport.y
	p.custom_minimum_size.y = clampf(tall - 250.0, 260.0, 840.0) if HubKit.wide() else clampf(tall * 0.30, 340.0, 540.0)
	v.add_child(p)
	if f.is_pro():
		var acts := [[I18n.t("Comparar"), "InkButton", _pick_rival.bind(w, f)]]
		# Na carreira de atleta a rota "fighter" abre sempre o próprio jogador.
		if w.role != "atleta":
			acts.append([I18n.t("Ficha"), "GhostButton", UIManager.push.bind("fighter", {"id": f.id})])
		v.add_child(HubKit.tapes(acts))
	return v


## Um assunto da página: o nome e as linhas dele, direto no fundo.
func _card(title: String, items: Array) -> Control:
	var v := UIKit.vbox(UITokens.S3)
	if title != "":
		v.add_child(UIKit.section_header(I18n.t(title)))
	for it: Control in items:
		v.add_child(it)
	return v


func _metrics(title: String, keys: Array, f: Fighter, rows: Dictionary) -> Control:
	return _card(title, keys.map(func(k: String) -> Control: return Kit.metric(k, f, rows)))


func _general(c: VBoxContainer, w: GameWorld, f: Fighter, rows: Dictionary) -> void:
	c.add_child(_card("", [Wheel.make(rows, [f.id], [UIColors.L_RED])]))
	c.add_child(_metrics("Carreira", Stats.CAREER, f, rows))
	var ends: Array = []
	for m: Array in [["Nocaute", "ko_"], ["Finalização", "sub_"], ["Decisão", "dec_"]]:
		ends.append([I18n.t(m[0]), int(f.record[m[1] + "w"]), int(f.record[m[1] + "l"])])
	for it: Array in Splits.endings(w, f):
		if String(it[0]) != "Decisão":
			ends.append([I18n.t(it[0]), int(it[1]), int(it[2])])
	var most := 1
	for it: Array in ends:
		most = maxi(most, maxi(int(it[1]), int(it[2])))
	c.add_child(_card("Vitórias e derrotas", ends.map(func(it: Array) -> Control: return Kit.mirror(it[0], it[1], it[2], most))))
	_splits(c, w, f, rows)
	var near := UIKit.vbox(0)
	for it: Array in Splits.similar(rows, f.id):
		var o := w.fighter(int(it[0]))
		var r := PaperRow.of(w, o, UIManager.push.bind("fighter_stats", {"id": f.id, "vs": o.id}))
		r.under = w.rank_text(o)
		r.side = Fmt.percent(float(it[1]))
		r.low = I18n.t("parecido")
		near.add_child(r)
	if near.get_child_count() > 0:
		c.add_child(_card("Quem luta parecido", [PaperSheet.of(near)]))
	else:
		near.free()


func _striking(c: VBoxContainer, f: Fighter, rows: Dictionary) -> void:
	var st := CareerStats.ensure(f)
	c.add_child(AthleteKit.accuracy_block("Precisão de golpes", float(rows[f.id].acc), "Conectados", int(st["sl"]), "Desferidos", int(st["sa"])))
	c.add_child(_metrics("", Stats.STRIKING.filter(func(k: String) -> bool: return k != "acc"), f, rows))
	c.add_child(_card("Golpes certos por alvo", [AthleteKit.TargetFigure.make(CareerStats.targets(f))]))


func _grappling(c: VBoxContainer, f: Fighter, rows: Dictionary) -> void:
	var st := CareerStats.ensure(f)
	c.add_child(AthleteKit.accuracy_block("Precisão de quedas", float(rows[f.id].tdacc), "Aplicadas", int(st["td"]), "Tentadas", int(st["ta"])))
	c.add_child(_metrics("", Stats.GRAPPLING.filter(func(k: String) -> bool: return k != "tdacc"), f, rows))


## O que o total da carreira esconde: a fase de agora e contra quem ele ganha.
func _splits(c: VBoxContainer, w: GameWorld, f: Fighter, rows: Dictionary) -> void:
	var now := Splits.recent(f)
	if not now.is_empty():
		var lines: Array = []
		for key: String in ["slpm", "acc", "sapm", "dif", "td15", "ctrl15"]:
			lines.append([I18n.t((Stats.METRICS[key] as Array)[3]), Stats.text(key, float(rows[f.id][key])), Stats.text(key, float(now[key]))])
		c.add_child(PaperSheet.of(PaperTable.make(I18n.t("Fase atual"), [I18n.t("Carreira"), I18n.t("Últimas %d") % int(now.n)], lines).versus()))
	var fam := Splits.by_family(w, f)
	var level := Splits.by_level(w, f)
	var stage := Splits.by_stage(w, f)
	var recs: Array = []
	for k: String in Splits.FAMILIES:
		if fam.has(k):
			recs.append(_split_row(String(Splits.FAMILIES[k]), fam[k]))
	for it: Array in [["acima", "Nível maior"], ["parelho", "Nível igual"], ["abaixo", "Nível menor"]]:
		if level.has(it[0]):
			recs.append(_split_row(String(it[1]), level[it[0]]))
	for it: Array in [["ranking", "Ranqueados"], ["cinturao", "Com cinturão em jogo"]]:
		if stage.has(it[0]):
			recs.append(_split_row(String(it[1]), stage[it[0]]))
	if not recs.is_empty():
		c.add_child(PaperSheet.of(PaperTable.make(I18n.t("Contra quem"), [I18n.t("Cartel"), I18n.t("Vence")], recs).versus()))


func _split_row(label: String, r: Array) -> Array:
	return [I18n.t(label), "%d-%d" % [r[0], r[1]] + ("-%d" % r[2] if int(r[2]) > 0 else ""), Fmt.percent(float(r[0]) / maxf(1.0, float(r[0]) + float(r[1])))]


## Luta a luta, da mais nova para a mais velha. Onde há súmula, os golpes certos dos dois.
func _bouts(c: VBoxContainer, w: GameWorld, f: Fighter) -> void:
	var list: Array = PastFights.of(w, f) + f.history
	list.reverse()
	if list.is_empty():
		c.add_child(HubKit.idle(I18n.t("Ainda não lutou"), "academia"))
		return
	var page := ProgressiveRoster.new()
	c.add_child(PaperSheet.of(page))
	page.start(scroll(), UIKit.vbox(0), list.size(), func(box: Container, i: int): box.add_child(_bout(w, f, list[i])), int(get_meta(&"scroll_y", 0)))


func _bout(w: GameWorld, f: Fighter, hst: Dictionary) -> Control:
	var foe := w.fighter(int(hst.get("opp", -1)))
	var r := PaperRow.of(w, foe, UIManager.push.bind("fighter_stats", {"id": f.id, "vs": foe.id})) if foe != null else PaperRow.plain(String(hst.get("opp_name", "")))
	r.lead = AthleteKit.result_letter(String(hst.get("res", "")))
	r.under = AthleteKit.rtm_line(hst).replace("  ·  ", ", ")
	var st: Array = hst.get("st", [])
	if st.size() >= 8:
		r.side = "%d x %d" % [int(st[0]), int(st[7])]
		r.low = I18n.t("golpes certos")
	return r


# --- Frente a frente --------------------------------------------------------------------------------

func _pick_rival(w: GameWorld, f: Fighter) -> void:
	if UIManager.has_modal():
		return
	var items: Array = Stats.rivals(w, f).map(func(o: Fighter) -> Array: return [str(o.id), o.short_name(), w.rank_text(o)])
	if items.is_empty():
		UIManager.toast(I18n.t("Ninguém para comparar nesta categoria."))
		return
	PickSheet.open("Comparar com", items, str(params.get("vs", "")), func(k: String):
		params["vs"] = int(k)
		_top())


func _versus(w: GameWorld, a: Fighter, b: Fighter) -> void:
	var head := UIKit.vbox(UITokens.S2)
	head.add_child(HubKit.sized(FightPoster.of_pair(w, a, b, I18n.t("Frente a frente"), Matchmaker.division_short(a.division) if a.division == b.division else "", OrgLook.of(OrgLook.top_ident(w))), true))
	head.add_child(HubKit.tapes([[I18n.t("Trocar adversário"), "InkButton", _pick_rival.bind(w, a)], [I18n.t("Só %s") % a.short_name(), "GhostButton", func():
		params.erase("vs")
		_top()]]))
	var c := beside(head, 0.9)
	# Cada um na régua da própria categoria: o hexágono de um mosca e o de um pesado valem o mesmo.
	# Os dois na liga: a régua é a liga. Um de fora: os dois são medidos contra o mundo.
	var league := Stats.in_league(w, a) and Stats.in_league(w, b)
	var rows := Stats.table(w, a.division, [a], league)
	var away := rows if rows.has(b.id) else Stats.table(w, b.division, [b], league)
	var wheel: Control = Wheel.make(rows, [a.id], [UIColors.CORNER_RED, UIColors.CORNER_BLUE])
	wheel.shares.append(Stats.WHEEL.map(func(it: Array) -> float: return float(Stats.standing(away, b.id, String(it[0])).share)))
	c.add_child(wheel)
	c.add_child(_projection(a, b, rows, away))
	for part: Array in [["Em pé", Stats.STRIKING], ["Chão", Stats.GRAPPLING], ["Carreira", Stats.CAREER]]:
		c.add_child(_card(String(part[0]), (part[1] as Array).map(func(k: String) -> Control:
			return Kit.duel(k, float(rows[a.id][k]), float(away[b.id][k])))))


## O encontro em números: o ritmo que a carreira dos dois aponta e onde está a maior diferença.
func _projection(a: Fighter, b: Fighter, rows: Dictionary, away: Dictionary) -> Control:
	var flow := Splits.project(rows[a.id], away[b.id], rows)
	var items: Array = []
	for it: Array in [["Golpes certos", "strikes"], ["Quedas", "td"], ["Controle", "ctrl"]]:
		var x := float(flow[0][it[1]])
		var y := float(flow[1][it[1]])
		var show := func(v: float) -> String: return str(roundi(v)) if it[1] == "strikes" else (Fmt.elapsed(v) if it[1] == "ctrl" else Fmt.dec(v, 1))
		items.append(UIKit.versus_row(String(it[0]), show.call(x), show.call(y), x, y))
	var edges: Array = []
	for it: Array in Splits.edges(rows, a.id, away, b.id):
		edges.append([I18n.t((Stats.METRICS[it[0]] as Array)[3]) if String(it[0]) != "sapm" else I18n.t("Apanha menos"), (a if int(it[1]) == 0 else b).short_name()])
	if not edges.is_empty():
		items.append(PaperSheet.of(PaperTable.make(I18n.t("Quem leva vantagem"), [""], edges).facts()))
	return _card("O encontro em 15 minutos", items)
