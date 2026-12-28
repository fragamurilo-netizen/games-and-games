extends RefCounted
## Mesa dos olheiros (3.36): a aba Olheiros da busca de talentos, o relatório completo na
## avaliação e o quadrado da nota nas listas. Só monta tela: as regras ficam em Scouting,
## ScoutNetwork e ScoutReport. Tela escura (paleta D_*), cantos retos e títulos de cartaz.

const Dossier := preload("res://scripts/systems/scout_dossier.gd")
const Charts := preload("res://scripts/ui/components/scout_charts.gd")
const StatMap := preload("res://scripts/ui/components/stat_map.gd")
const GOLD := Color("#E6BC72")
const INK := Color("#141414")
const NEUTRAL := Color("#B9B9B9")


static func grade_color(g: String) -> Color:
	match g:
		"A": return GOLD
		"B": return UIColors.D_GREEN
		"C": return NEUTRAL
		"D": return UIColors.D_ORANGE
	return UIColors.D_RED


## A nota num quadrado chapado, letra escura (o mesmo desenho do "C" de campeão do ranking).
static func grade_tile(g: String, px: int = 24) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = grade_color(g)
	p.add_theme_stylebox_override(&"panel", sb)
	p.custom_minimum_size = Vector2(px * 1.55, px * 1.55)
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := Label.new()
	l.text = g
	l.add_theme_font_override(&"font", BrandLogo.font(870, 76))
	l.add_theme_font_size_override(&"font_size", px)
	l.add_theme_color_override(&"font_color", INK)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	p.add_child(l)
	p.accessibility_name = I18n.t("Nota %s") % g
	return p


static func text(txt: String, px: int, color: Color, fill := false) -> Label:
	var label := UIKit.colored(txt, color)
	label.add_theme_font_size_override(&"font_size", px)
	if px >= 25:
		label.add_theme_font_override(&"font", BrandLogo.font(870, 76))
		label.uppercase = true
	if fill:
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UIKit.fit_font(label, 17)
	return label


## Nota para mostrar numa lista: vazio para quem é da casa ou já está no elenco.
static func row_grade(w: GameWorld, f: Fighter) -> String:
	if f == null or f.retired or w.is_user_fighter(f):
		return ""
	if w.is_president() and Promotions.on_roster(w, f):
		return ""
	return ScoutReport.grade(w, f)


# --- Relatório na avaliação ---------------------------------------------------------------

## O relatório completo do olheiro. `open` recebe o id de um lutador (a estreia sugerida).
static func report(c: VBoxContainer, w: GameWorld, f: Fighter, open: Callable) -> void:
	var est := Scouting.estimate(w, f)
	if bool(est.get("none", false)):
		return
	var r := {} if row_grade(w, f) == "" else ScoutReport.build(w, f)
	var lines := Scouting.report_lines(w, f).slice(0, 2)
	c.add_child(UIKit.ink_card(func(v: VBoxContainer):
		if not r.is_empty():
			var top := UIKit.hbox(14)
			top.add_child(grade_tile(String(r.grade), 34))
			var head := UIKit.vbox(0)
			head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			head.alignment = BoxContainer.ALIGNMENT_CENTER
			head.add_child(text(String(r.verdict), 32, grade_color(String(r.grade)), true))
			head.add_child(text(String(r.confidence) + "   ·   " + Scouting.scout_name(w), 19, UIColors.D_MUTED, true))
			top.add_child(head)
			v.add_child(top)
		_stars(v, I18n.t("Hoje"), StarsView.from_value(float(f.level())), -1.0)
		var lo := StarsView.from_value(float(est["lo"]))
		var hi := StarsView.from_value(float(est["hi"]))
		_stars(v, I18n.t("Teto"), lo, hi if hi > lo else -1.0)
		if not lines.is_empty():
			v.add_child(UIKit.colored(" ".join(lines), UIColors.D_MUTED, "Small", true))
		if not r.is_empty():
			_facts(v, w, f, r), 8))
	_dossier(c, w, f, open)
	if r.has("debut"):
		var d := w.fighter(int(r.debut))
		if d != null:
			c.add_child(UIKit.menu_row("", I18n.t("Estreia sugerida: contra %s") % d.display_name(), FightKit.record_detail(d).split(" · ")[0] + "   ·   " + I18n.t("nível parecido no elenco"), open.bind(d.id)))


## O dossiê (4.21.0): raio X por área, os próximos anos e a leitura de luta.
static func _dossier(c: VBoxContainer, w: GameWorld, f: Fighter, open: Callable) -> void:
	var d := Dossier.build(w, f)
	if d.is_empty() or f.retired:
		return
	c.add_child(UIKit.ink_card(func(v: VBoxContainer):
		v.add_child(text(I18n.t("Raio X"), 27, UIColors.D_TEXT, true))
		for row: Dictionary in d.areas:
			v.add_child(Charts.band(row))
		v.add_child(UIKit.colored("O risco branco é a média do top 15 da categoria.", UIColors.D_MUTED, "Small", true)), 8))
	c.add_child(UIKit.ink_card(func(v: VBoxContainer):
		v.add_child(text(I18n.t("Próximos anos"), 27, UIColors.D_TEXT, true))
		v.add_child(Charts.path(d.path))
		if String(d.ladder) != "":
			v.add_child(UIKit.colored(String(d.ladder), UIColors.D_TEXT, "Body", true)), 8))
	c.add_child(UIKit.ink_card(func(v: VBoxContainer):
		v.add_child(text(I18n.t("Leitura de luta"), 27, UIColors.D_TEXT, true))
		if f.is_pro():
			v.add_child(_fact(I18n.t("Ganha"), String(d.wins), UIColors.D_GREEN))
		if String(d.beat) != "":
			v.add_child(_fact(I18n.t("Perde"), String(d.beat), UIColors.D_ORANGE))
		if d.like != null:
			v.add_child(_fact(I18n.t("Lembra"), (d.like as Fighter).display_name(), UIColors.D_TEXT))
		if not (d.unknown as Array).is_empty():
			v.add_child(_fact(I18n.t("Falta ver"), ", ".join(d.unknown), UIColors.D_MUTED)), 8))
	if d.like != null:
		c.add_child(UIKit.menu_row("swap", I18n.t("Comparar com %s") % (d.like as Fighter).short_name(), I18n.t("Números frente a frente"),
			UIManager.push.bind("fighter_stats", {"id": f.id, "vs": (d.like as Fighter).id})))


## Idade contra teto de quem a casa segue ou recebeu como indicação: onde está a aposta e onde está
## o atleta pronto.
static func _target_map(c: VBoxContainer, w: GameWorld, open: Callable) -> void:
	var seen := {}
	var list: Array = []
	var finds: Array = live_finds(w).map(func(it: Dictionary) -> Fighter: return w.fighter(int(it.id)))
	for f: Fighter in _targets(w) + finds:
		if f == null or seen.has(f.id):
			continue
		seen[f.id] = true
		var est := Scouting.estimate(w, f)
		if bool(est.get("none", false)):
			continue
		var g := row_grade(w, f)
		list.append({"id": f.id, "x": float(w.age_of(f)), "y": float(est.mid), "tint": grade_color(g) if g != "" else NEUTRAL, "name": "%s  %s" % [f.short_name(), g], "strong": g in ["A", "B"]})
	if list.size() < 3:
		return
	var chart := StatMap.new()
	chart.name = "TargetMap"
	chart.dark = true
	chart.setup(list, ["Idade", "Teto"], ["Aposta para o futuro", "Pronto para já", "Projeto longo", "Sem margem"])
	c.add_child(UIKit.ink_card(func(v: VBoxContainer):
		v.add_child(text(I18n.t("Mapa de alvos"), 27, UIColors.D_TEXT, true))
		v.add_child(chart)
		var go := UIKit.button("Toque em um ponto", "InkButton", func():
			if chart.chosen >= 0:
				open.call(chart.chosen))
		go.disabled = true
		v.add_child(go)
		chart.picked.connect(func(id: int):
			go.disabled = false
			go.text = I18n.t("Abrir %s") % w.fighter(id).short_name()), 8))


## As linhas do relatório: elenco, forte, fraco, cabeça, riscos e região.
static func _facts(v: VBoxContainer, w: GameWorld, f: Fighter, r: Dictionary) -> void:
	v.add_child(_fact(I18n.t("Elenco"), String(r.fit), UIColors.D_TEXT))
	v.add_child(_fact(I18n.t("Forte"), String(r.plus), UIColors.D_GREEN))
	if String(r.minus) != "":
		v.add_child(_fact(I18n.t("Fraco"), String(r.minus), UIColors.D_ORANGE))
	if not (r.head as Array).is_empty():
		v.add_child(_fact(I18n.t("Cabeça"), "  ·  ".join(r.head), UIColors.D_TEXT))
	if not (r.risks as Array).is_empty():
		v.add_child(_fact(I18n.t("Riscos"), "\n".join(r.risks), UIColors.D_RED))
	var reg := ScoutNetwork.region_of(f)
	v.add_child(_fact(I18n.t("Região"), String(r.region) + "   ·   " + ScoutNetwork.coverage_text(ScoutNetwork.coverage(w, reg)), UIColors.D_MUTED))


static func _stars(v: VBoxContainer, key: String, stars: float, upper: float) -> void:
	var h := UIKit.hbox(12)
	var k := text(key.to_upper(), 18, UIColors.D_MUTED)
	k.custom_minimum_size.x = 92
	h.add_child(k)
	var sv := StarsView.new()
	sv.star_size = 21
	sv.stars = stars
	sv.upper_stars = upper
	h.add_child(sv)
	v.add_child(h)


static func _fact(key: String, value: String, color: Color) -> HBoxContainer:
	var h := UIKit.hbox(12)
	var k := text(key.to_upper(), 18, UIColors.D_MUTED)
	k.custom_minimum_size.x = 92
	k.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	h.add_child(k)
	var val := UIKit.colored(value, color, "Body", true)
	val.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(val)
	return h


# --- A aba Olheiros -----------------------------------------------------------------------

## O departamento: cabeçalho, dicas, destaques, indicações, pedidos de busca, rede por região e
## alvos.
## `open` recebe o id de um lutador; `goto` recebe (aba, filtro); `staff` abre o mercado de
## comissão; `refresh` redesenha a tela.
## `side`, se vier, recebe a segunda metade (pedidos, rede e alvos), para a tela larga.
static func desk(c: VBoxContainer, w: GameWorld, open: Callable, goto: Callable, staff: Callable, refresh: Callable, side: VBoxContainer = null) -> void:
	var q := Scouting.quality(w)
	c.add_child(UIKit.ink_card(func(v: VBoxContainer):
		v.add_child(UIKit.eyebrow(I18n.t("Departamento de olheiros"), GOLD))
		_head(v, w, q), 8))
	if q <= 0.0:
		c.add_child(UIKit.button(I18n.t("Contratar olheiro"), "PrimaryButton", staff))
	_tips(c, w, open, staff, refresh)
	_rest(c, w, q, open, goto, refresh, side)


static func _head(v: VBoxContainer, w: GameWorld, q: float) -> void:
	if q <= 0.0:
		v.add_child(text(I18n.t("Sem olheiro"), 40, UIColors.D_TEXT, true))
		v.add_child(UIKit.colored(I18n.t("Sem olheiro não há rede, indicações nem pedidos de busca."), UIColors.D_MUTED, "Body", true))
		return
	var name := UIKit.hbox(12)
	name.add_child(text(Scouting.scout_name(w), 36, UIColors.D_TEXT, true))
	var sv := StarsView.new()
	sv.star_size = 19
	sv.stars = StarsView.from_value(q)
	sv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	name.add_child(sv)
	v.add_child(name)
	var cells := UIKit.hbox(0)
	cells.add_child(_cell(I18n.t("Em campo"), "%d / %d" % [Scouting.slots_used(w), Scouting.max_jobs(w)]))
	cells.add_child(_cell(I18n.t("Regiões"), "%d / %d" % [ScoutNetwork.focus(w).size(), ScoutNetwork.slots(w)]))
	cells.add_child(_cell(I18n.t("Pedidos"), "%d / %d" % [ScoutNetwork.briefs(w).size(), ScoutNetwork.max_briefs(w)]))
	v.add_child(cells)


static func _rest(c: VBoxContainer, w: GameWorld, q: float, open: Callable, goto: Callable, refresh: Callable, side: VBoxContainer) -> void:
	# Quem se destacou nas últimas semanas.
	var stars := ScoutTips.highlights(w, 5)
	c.add_child(UIKit.section_header(I18n.t("Em destaque")))
	if stars.is_empty():
		c.add_child(UIKit.colored(I18n.t("Ninguém livre venceu nas últimas semanas."), UIColors.D_MUTED, "Small", true))
	for r: Dictionary in stars:
		c.add_child(fighter_row(w, w.fighter(int(r.id)), String(r.why) + "   /   " + GameWorld.week_short(int(r.week)), open))
	if q <= 0.0:
		return
	# Indicações do mês e das buscas.
	var finds := live_finds(w)
	c.add_child(UIKit.section_header(I18n.t("Indicações"), I18n.t("Ver todas") if finds.size() > 4 else "", goto.bind("reports", "finds")))
	if finds.is_empty():
		c.add_child(UIKit.colored(I18n.t("As indicações chegam no começo do mês."), UIColors.D_MUTED, "Small", true))
	for x: Dictionary in finds.slice(0, 4):
		var f := w.fighter(int(x.id))
		var src := String(x.get("brief", "")) if String(x.get("src", "")) == "pedido" else I18n.t("Indicação da rede")
		c.add_child(fighter_row(w, f, src + "   /   " + GameWorld.week_short(int(x.week)), open))
	if side != null:
		c = side
	# Pedidos de busca.
	var can_order := ScoutNetwork.brief_block(w, "") == ""
	c.add_child(UIKit.section_header(I18n.t("Pedidos de busca"), I18n.t("Novo pedido") if can_order else "", _new_brief.bind(w, refresh, {})))
	var lst := ScoutNetwork.briefs(w)
	if lst.is_empty():
		c.add_child(UIKit.colored(I18n.t("Peça ao olheiro um perfil e ele volta com nomes."), UIColors.D_MUTED, "Small", true))
	for b: Dictionary in lst:
		var left := int(b.get("left", 0))
		var row := UIKit.hbox(12)
		var info := UIKit.vbox(4)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_child(text(ScoutNetwork.brief_label(b), 25, UIColors.D_TEXT, true))
		var done := float(int(b.get("total", left)) - left)
		info.add_child(UIKit.bar(done, maxf(1.0, float(b.get("total", 1))), UIColors.D_BLUE, 6))
		row.add_child(info)
		row.add_child(text(Fmt.plural(left, "semana", "semanas"), 22, UIColors.D_BLUE))
		c.add_child(UIKit.margin(row, 4, 6, 4, 6))
	# Rede por região.
	var cap := "%d / %d %s" % [ScoutNetwork.focus(w).size(), ScoutNetwork.slots(w), I18n.t("em foco")]
	c.add_child(UIKit.section_header(I18n.t("Rede de contatos") + "     •     " + cap))
	var home := ScoutNetwork.home(w)
	for reg: String in ScoutNetwork.REGIONS:
		c.add_child(_region(w, reg, home, refresh))
	# Alvos que a casa segue.
	var targets := _targets(w)
	c.add_child(UIKit.section_header(I18n.t("Alvos"), I18n.t("Ver todos") if targets.size() > 4 else "", goto.bind("reports", "follow")))
	_target_map(c, w, open)
	if targets.is_empty():
		c.add_child(UIKit.colored(I18n.t("Siga um atleta para ele aparecer aqui."), UIColors.D_MUTED, "Small", true))
	for f: Fighter in targets.slice(0, 4):
		var job := Scouting.job_of(w, f)
		var note := I18n.t("Em estudo") + "   /   " + Fmt.plural(int(job.left), "semana", "semanas") if not job.is_empty() else ScoutReport.confidence(Scouting.knowledge(w, f))
		c.add_child(fighter_row(w, f, note, open))


## As dicas de quem assina (assistente, olheiro ou departamento). Tocar leva à ação.
static func _tips(c: VBoxContainer, w: GameWorld, open: Callable, staff: Callable, refresh: Callable) -> void:
	var lst := ScoutTips.tips(w, 3)
	if lst.is_empty():
		return
	# O nome só entra quando assina uma pessoa (o assistente); olheiro e
	# departamento já aparecem no cabeçalho da mesa.
	var head := ScoutTips.title(w)
	if not Assistant.who(w).is_empty():
		head += "     •     " + ScoutTips.signer(w)
	c.add_child(UIKit.section_header(head))
	for tip: Dictionary in lst:
		var row := UIKit.hbox(14)
		var mark := ColorRect.new()
		mark.color = GOLD
		mark.custom_minimum_size = Vector2(4, 0)
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(mark)
		var body := UIKit.colored(String(tip.t), UIColors.D_TEXT, "Body", true)
		body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(body)
		var arg: Dictionary = tip.get("arg", {})
		var act := Callable()
		match String(tip.get("act", "")):
			"open": act = open.bind(int(arg.get("id", -1)))
			"staff": act = staff
			"region": act = _toggle.bind(w, String(arg.get("reg", "")), refresh)
			"brief": act = _new_brief.bind(w, refresh, arg)
		if act.is_valid():
			var tap := UIKit.tap_row(row, act)
			tap.find_child("Tap", true, false).accessibility_name = String(tip.t)
			c.add_child(tap)
		else:
			c.add_child(UIKit.margin(row, 4, 6, 4, 6))


static func _cell(key: String, value: String) -> VBoxContainer:
	var v := UIKit.vbox(0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(text(value, 34, UIColors.D_TEXT))
	v.add_child(text(key.to_upper(), 16, UIColors.D_MUTED))
	return v


static func _region(w: GameWorld, reg: String, home: String, refresh: Callable) -> PanelContainer:
	var cov := ScoutNetwork.coverage(w, reg)
	var on := ScoutNetwork.focus(w).has(reg)
	var row := UIKit.hbox(14)
	var info := UIKit.vbox(4)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var title := UIKit.hbox(10)
	title.add_child(text(ScoutNetwork.region_name(reg), 26, UIColors.D_TEXT, true))
	if reg == home:
		title.add_child(UIKit.pill(I18n.t("Casa"), GOLD, 16))
	if on:
		title.add_child(UIKit.pill(I18n.t("Foco"), UIColors.D_GREEN, 16))
	info.add_child(title)
	var tone := UIColors.D_GREEN if cov >= 70.0 else (GOLD if cov >= 40.0 else UIColors.D_MUTED)
	info.add_child(UIKit.bar(cov, 100.0, tone, 6))
	info.add_child(text(ScoutNetwork.coverage_text(cov), 18, UIColors.D_MUTED, true))
	row.add_child(info)
	var cost := ScoutNetwork.monthly_cost(w, reg)
	var tail := I18n.t("Tirar") if on else (I18n.t("Sem custo") if cost <= 0.0 else Fmt.money(cost) + I18n.t("/mês"))
	row.add_child(text(tail, 21, UIColors.D_MUTED if on else GOLD))
	var tap := UIKit.tap_row(row, _toggle.bind(w, reg, refresh))
	tap.find_child("Tap", true, false).accessibility_name = ScoutNetwork.region_name(reg) + " " + ScoutNetwork.coverage_text(cov)
	return tap


static func _toggle(w: GameWorld, reg: String, refresh: Callable) -> void:
	var name := ScoutNetwork.region_name(reg)
	if ScoutNetwork.focus(w).has(reg):
		UIManager.confirm(I18n.t("Tirar o foco de %s?") % name, I18n.t("Os contatos esfriam aos poucos."), I18n.t("Tirar foco"), func():
			ScoutNetwork.toggle_focus(w, reg)
			GameManager.save_now()
			refresh.call())
		return
	var why := ScoutNetwork.focus_block(w, reg)
	if why != "":
		UIManager.toast(why, UIColors.RED)
		return
	var cost := ScoutNetwork.monthly_cost(w, reg)
	var body := I18n.t("Sem custo extra") if cost <= 0.0 else Fmt.money(cost) + " " + I18n.t("por mês")
	UIManager.confirm(I18n.t("Focar em %s?") % name, body, I18n.t("Confirmar"), func():
		var err := ScoutNetwork.toggle_focus(w, reg)
		if err != "":
			UIManager.toast(err, UIColors.RED)
		else:
			GameManager.save_now()
			UIManager.toast(I18n.t("Olheiro rodando por %s.") % name, UIColors.GREEN)
		refresh.call())


## Indicações ainda valendo, da mais nova para a mais antiga.
static func live_finds(w: GameWorld) -> Array:
	var out: Array = (w.scouting.get("finds", []) as Array).filter(func(x: Dictionary) -> bool:
		return ScoutNetwork.available(w, w.fighter(int(x.id))) and w.week - int(x.week) <= Scouting.FIND_WEEKS)
	out.reverse()
	return out


## Quem a casa segue (fora dela), das melhores notas para as piores.
static func _targets(w: GameWorld) -> Array:
	var rows: Array = []
	for id in w.followed:
		var f := w.fighter(int(id))
		var g := row_grade(w, f)
		if g != "":
			rows.append([ScoutReport.ORDER.find(g), f])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) < int(b[0]))
	return rows.map(func(r: Array) -> Fighter: return r[1])


## Linha curta de um atleta com a nota à direita.
static func fighter_row(w: GameWorld, f: Fighter, note: String, open: Callable) -> PanelContainer:
	var h := UIKit.hbox(12)
	h.add_child(FightKit.cutout(w, f, 76, false, 1.13))
	var lines := UIKit.vbox(1)
	lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lines.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var top := UIKit.hbox(8)
	top.add_child(UIKit.flag(f.nation, 24))
	top.add_child(text(f.display_name(), 26, UIColors.D_TEXT, true))
	lines.add_child(top)
	var sub := Matchmaker.division_short(f.division) + "   ·   " + I18n.t("%d anos") % w.age_of(f) + "   ·   " + (f.record_text() if f.is_pro() else I18n.t("amador"))
	lines.add_child(text(sub, 19, UIColors.D_MUTED, true))
	lines.add_child(text(note, 18, UIColors.D_MUTED, true))
	h.add_child(lines)
	var g := row_grade(w, f)
	if g != "":
		h.add_child(grade_tile(g, 24))
	var tap := UIKit.tap_row(h, open.bind(f.id))
	tap.find_child("Tap", true, false).accessibility_name = " ".join([f.display_name(), sub, note, (I18n.t("Nota %s") % g) if g != "" else ""])
	return tap


# --- Novo pedido de busca -----------------------------------------------------------------

static func _new_brief(w: GameWorld, refresh: Callable, preset: Dictionary) -> void:
	var why := ScoutNetwork.brief_block(w, "")
	if why != "":
		UIManager.toast(why, UIColors.RED)
		return
	var box := UIKit.vbox(12)
	var st := {"div": String(preset.get("div", "")), "perfil": String(preset.get("perfil", "promessa")), "reg": ""}
	_brief_fill(box, w, st, refresh)
	UIManager.show_modal(box, true)


static func _brief_fill(box: VBoxContainer, w: GameWorld, st: Dictionary, refresh: Callable) -> void:
	UIKit.clear(box)
	# bind() põe o nome do campo depois do valor escolhido.
	var again := func(value: String, key: String):
		st[key] = value
		_brief_fill(box, w, st, refresh)
	box.add_child(UIKit.section_header(I18n.t("Novo pedido de busca")))
	box.add_child(UIKit.eyebrow(I18n.t("Categoria")))
	var divs: Array = [["", I18n.t("Todas")]]
	for item: Dictionary in (Promotions.divisions(w) if w.is_president() else DataDB.divisions()):
		divs.append([item.id, Matchmaker.division_short(item.id)])
	box.add_child(UIKit.scroll_tabs(divs, String(st.div), again.bind("div")))
	box.add_child(UIKit.eyebrow(I18n.t("Perfil")))
	var profiles: Array = [["", I18n.t("Qualquer")], ["promessa", I18n.t("Promessa")], ["pronto", I18n.t("Pronto")]]
	box.add_child(UIKit.option_grid(profiles, String(st.perfil), again.bind("perfil"), 3, false))
	box.add_child(UIKit.eyebrow(I18n.t("Região")))
	var regs: Array = [["", I18n.t("Qualquer região"), ""]]
	for reg: String in ScoutNetwork.REGIONS:
		regs.append([reg, ScoutNetwork.region_name(reg), ScoutNetwork.coverage_text(ScoutNetwork.coverage(w, reg))])
	box.add_child(UIKit.option_grid(regs, String(st.reg), again.bind("reg"), 2, false))
	var reg := String(st.reg)
	var weeks := Fmt.plural(ScoutNetwork.brief_weeks(w, reg), "semana", "semanas")
	var price := Fmt.money(ScoutNetwork.brief_cost(w, reg))
	box.add_child(text(weeks + "   /   " + price, 28, GOLD))
	var why := ScoutNetwork.brief_block(w, reg)
	if why != "":
		box.add_child(UIKit.colored(why, UIColors.D_RED, "Small", true))
		return
	box.add_child(UIKit.button(I18n.t("Pedir busca"), "PrimaryButton", func():
		var err := ScoutNetwork.order(w, String(st.div), String(st.perfil), reg)
		UIManager.close_modal()
		if err != "":
			UIManager.toast(err, UIColors.RED)
		else:
			GameManager.save_now()
			UIManager.toast(I18n.t("Pedido aceito. Entrega em %s.") % weeks, UIColors.GREEN)
		refresh.call()))
