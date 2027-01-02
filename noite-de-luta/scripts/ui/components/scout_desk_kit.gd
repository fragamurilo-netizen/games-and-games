extends RefCounted
## Mesa dos olheiros: a aba da busca de talentos, o relatório na avaliação e a nota que vai na frente das listas. Só
## monta tela: as regras ficam em Scouting, ScoutNetwork e ScoutReport.

const Dossier := preload("res://scripts/systems/scout_dossier.gd")
const Charts := preload("res://scripts/ui/components/scout_charts.gd")
const StatMap := preload("res://scripts/ui/components/stat_map.gd")


## A cor só separa os extremos: quem vale a proposta e quem não vale a viagem.
static func grade_color(g: String) -> Color:
	match g:
		"A", "B": return UIColors.GREEN
		"D", "E", "F": return UIColors.RED
	return UIColors.TEXT


## Nota para mostrar numa lista: vazio para quem é da casa ou já está no elenco.
static func row_grade(w: GameWorld, f: Fighter) -> String:
	if f == null or f.retired or w.is_user_fighter(f):
		return ""
	if w.is_president() and Promotions.on_roster(w, f):
		return ""
	return ScoutReport.grade(w, f)


## De onde veio a indicação: a rede ou o pedido que alguém fez.
static func find_source(x: Dictionary) -> String:
	return String(x.get("brief", "")) if String(x.get("src", "")) == "pedido" else I18n.t("Indicação da rede")


# --- Relatório na avaliação ---------------------------------------------------------------

## A nota em letra de cartaz, o que ela quer dizer e os dois níveis em estrelas: hoje e o teto.
static func board(w: GameWorld, f: Fighter, r: Dictionary, est: Dictionary) -> Control:
	var h := UIKit.hbox(UITokens.S4)
	if not r.is_empty():
		var big := PosterLabel.make(String(r.grade), 124, grade_color(String(r.grade)), 92.0)
		big.custom_minimum_size.x = 84
		big.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		big.accessibility_name = I18n.t("Nota %s") % String(r.grade)
		h.add_child(big)
	var v := UIKit.vbox(6)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if not r.is_empty():
		v.add_child(UIKit.fit_font(UIKit.label(String(r.verdict), "H2"), 18))
	_stars(v, I18n.t("Hoje"), StarsView.from_value(float(f.level())), -1.0)
	var lo := StarsView.from_value(float(est["lo"]))
	var hi := StarsView.from_value(float(est["hi"]))
	_stars(v, I18n.t("Teto"), lo, hi if hi > lo else -1.0)
	h.add_child(v)
	return h


## Só a nota e as estrelas, para o lado do cartaz. Nada quando a equipe não conhece o atleta.
static func short(w: GameWorld, f: Fighter) -> Control:
	var est := Scouting.estimate(w, f)
	if f.retired or bool(est.get("none", false)):
		return null
	return board(w, f, {} if row_grade(w, f) == "" else ScoutReport.build(w, f), est)


## O relatório completo do olheiro. `open` recebe o id de um lutador (a estreia sugerida).
static func report(c: VBoxContainer, w: GameWorld, f: Fighter, open: Callable) -> void:
	var est := Scouting.estimate(w, f)
	if bool(est.get("none", false)):
		return
	var r := {} if row_grade(w, f) == "" else ScoutReport.build(w, f)
	c.add_child(board(w, f, r, est))
	if not r.is_empty():
		var v := UIKit.vbox(UITokens.S1)
		v.add_child(_fact(I18n.t("Forte"), String(r.plus), UIColors.GREEN))
		if String(r.minus) != "":
			v.add_child(_fact(I18n.t("Fraco"), String(r.minus), UIColors.RED))
		if not (r.risks as Array).is_empty():
			v.add_child(_fact(I18n.t("Riscos"), "\n".join(r.risks), UIColors.ORANGE))
		v.add_child(_fact(I18n.t("No elenco"), String(r.fit), UIColors.TEXT))
		c.add_child(v)
	_dossier(c, w, f, r)
	if r.has("debut"):
		var d := w.fighter(int(r.debut))
		if d != null:
			c.add_child(ProgrammeLine.make(I18n.t("Estreia sugerida"), I18n.t("Contra %s") % d.short_name(), open.bind(d.id)))


## O raio X por área e os próximos anos ficam na página; como ele ganha e perde abre numa folha.
static func _dossier(c: VBoxContainer, w: GameWorld, f: Fighter, r: Dictionary) -> void:
	var d := Dossier.build(w, f)
	if d.is_empty() or f.retired:
		return
	c.add_child(UIKit.section_header(I18n.t("Raio X"), I18n.t("Contra o top 15")))
	for row: Dictionary in d.areas:
		c.add_child(Charts.band(row))
	c.add_child(UIKit.section_header(I18n.t("Próximos anos")))
	c.add_child(Charts.path(d.path))
	c.add_child(ProgrammeLine.make(I18n.t("Leitura de luta"), I18n.t("Como ganha e como perde"), UIManager.open_sheet.bind(_reading.bind(f, d, r))))
	if d.like != null:
		c.add_child(ProgrammeLine.make(I18n.t("Lembra"), (d.like as Fighter).short_name(), UIManager.push.bind("fighter_stats", {"id": f.id, "vs": (d.like as Fighter).id})))


static func _reading(f: Fighter, d: Dictionary, r: Dictionary) -> Control:
	var v := UIKit.vbox(UITokens.S2)
	v.add_child(UIKit.label(I18n.t("Leitura de luta"), "Title"))
	if f.is_pro():
		v.add_child(_fact(I18n.t("Ganha"), String(d.wins), UIColors.GREEN))
	if String(d.beat) != "":
		v.add_child(_fact(I18n.t("Perde"), String(d.beat), UIColors.RED))
	if not (r.get("head", []) as Array).is_empty():
		v.add_child(_fact(I18n.t("Cabeça"), ", ".join(r.head), UIColors.TEXT))
	if String(d.ladder) != "":
		v.add_child(_fact(I18n.t("Hoje"), String(d.ladder), UIColors.TEXT))
	if not (d.unknown as Array).is_empty():
		v.add_child(_fact(I18n.t("Falta ver"), ", ".join(d.unknown), UIColors.MUTED))
	return v


static func _stars(v: VBoxContainer, key: String, stars: float, upper: float) -> void:
	var h := UIKit.hbox(12)
	var k := UIKit.label(key, "Muted")
	k.custom_minimum_size.x = 64
	h.add_child(k)
	var sv := StarsView.new()
	sv.star_size = 24
	sv.stars = stars
	sv.upper_stars = upper
	h.add_child(sv)
	v.add_child(h)


static func _fact(key: String, value: String, color: Color) -> HBoxContainer:
	var h := UIKit.hbox(12)
	var k := UIKit.label(key, "Muted")
	k.custom_minimum_size.x = 104
	k.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	h.add_child(k)
	var val := UIKit.colored(value, color, "Body", true)
	val.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(val)
	return h


# --- A mesa ------------------------------------------------------------------------------

## O departamento: quem trabalha nele, as dicas, quem se destacou, as indicações, os pedidos de busca, a rede por região
## e os alvos. `open` recebe o id de um lutador; `goto` recebe (aba, filtro); `staff` abre o mercado de comissão.
## `side`, se vier, recebe a segunda metade (pedidos, rede e alvos), para a tela larga.
static func desk(c: VBoxContainer, w: GameWorld, open: Callable, goto: Callable, staff: Callable, refresh: Callable, side: VBoxContainer = null) -> void:
	var q := Scouting.quality(w)
	c.add_child(_head(w, q))
	if q <= 0.0:
		c.add_child(HubKit.tapes([[I18n.t("Contratar olheiro"), "PrimaryButton", staff]]))
	_tips(c, w, open, staff, refresh)
	_rest(c, w, q, open, goto, refresh, side)


static func _head(w: GameWorld, q: float) -> Control:
	if q <= 0.0:
		return HubKit.idle(I18n.t("Sem olheiro"), "academia")
	var field := I18n.t("%d de %d em campo") % [Scouting.slots_used(w), Scouting.max_jobs(w)]
	var regions := I18n.t("%d de %d regiões") % [ScoutNetwork.focus(w).size(), ScoutNetwork.slots(w)]
	return PaperStrip.make(Scouting.scout_name(w), [I18n.t("Olheiros"), I18n.t("Nível %d") % roundi(q)], [field, "", regions])


static func _rest(c: VBoxContainer, w: GameWorld, q: float, open: Callable, goto: Callable, refresh: Callable, side: VBoxContainer) -> void:
	# Quem se destacou nas últimas semanas.
	var stars := ScoutTips.highlights(w, 5)
	if not stars.is_empty():
		c.add_child(UIKit.section_header(I18n.t("Em destaque")))
		c.add_child(_people(stars.map(func(r: Dictionary) -> PaperRow: return fighter_row(w, w.fighter(int(r.id)), String(r.why), GameWorld.week_short(int(r.week)), open))))
	if q <= 0.0:
		return
	# Indicações do mês e das buscas.
	var finds := live_finds(w)
	if not finds.is_empty():
		c.add_child(UIKit.section_header(I18n.t("Indicações"), I18n.t("Ver todas") if finds.size() > 4 else "", goto.bind("reports", "finds")))
		c.add_child(_people(finds.slice(0, 4).map(func(x: Dictionary) -> PaperRow: return fighter_row(w, w.fighter(int(x.id)), find_source(x), GameWorld.week_short(int(x.week)), open))))
	if side != null:
		c = side
	# Pedidos de busca.
	var lines: Array = []
	for b: Dictionary in ScoutNetwork.briefs(w):
		lines.append(ProgrammeLine.make(ScoutNetwork.brief_label(b), Fmt.plural(int(b.get("left", 0)), "semana", "semanas"), Callable()))
	if ScoutNetwork.brief_block(w, "") == "":
		lines.append(ProgrammeLine.make(I18n.t("Pedir uma busca"), I18n.t("Peso, perfil e região"), _new_brief.bind(w, refresh, {})))
	if not lines.is_empty():
		c.add_child(HubKit.index(lines))
	# Rede por região.
	c.add_child(UIKit.section_header(I18n.t("Rede de contatos")))
	var home := ScoutNetwork.home(w)
	c.add_child(_people(ScoutNetwork.REGIONS.map(func(reg: String) -> PaperRow: return _region(w, reg, home, refresh))))
	# Alvos que a casa segue.
	var targets := _targets(w)
	if targets.is_empty() and finds.is_empty():
		return
	c.add_child(UIKit.section_header(I18n.t("Alvos"), I18n.t("Ver todos") if targets.size() > 4 else "", goto.bind("reports", "follow")))
	_target_map(c, w, open)
	if targets.is_empty():
		return
	c.add_child(_people(targets.slice(0, 4).map(func(f: Fighter) -> PaperRow:
		var job := Scouting.job_of(w, f)
		return fighter_row(w, f, I18n.t("Em estudo") if not job.is_empty() else ScoutReport.confidence(Scouting.knowledge(w, f)), Fmt.plural(int(job.left), "semana", "semanas") if not job.is_empty() else "", open))))


static func _people(rows: Array) -> Control:
	var v := UIKit.vbox(0)
	for r: Control in rows:
		v.add_child(r)
	return PaperSheet.of(v)


## As dicas de quem assina (assistente, olheiro ou departamento). Tocar leva à ação.
static func _tips(c: VBoxContainer, w: GameWorld, open: Callable, staff: Callable, refresh: Callable) -> void:
	var lst := ScoutTips.tips(w, 3)
	if lst.is_empty():
		return
	c.add_child(UIKit.section_header(ScoutTips.signer(w) if not Assistant.who(w).is_empty() else ScoutTips.title(w)))
	for tip: Dictionary in lst:
		var body := UIKit.label(String(tip.t), "", true)
		var arg: Dictionary = tip.get("arg", {})
		var act := Callable()
		match String(tip.get("act", "")):
			"open": act = open.bind(int(arg.get("id", -1)))
			"staff": act = staff
			"region": act = _toggle.bind(w, String(arg.get("reg", "")), refresh)
			"brief": act = _new_brief.bind(w, refresh, arg)
		if act.is_valid():
			var tap := UIKit.tap_row(body, act)
			tap.find_child("Tap", true, false).accessibility_name = String(tip.t)
			c.add_child(tap)
		else:
			c.add_child(UIKit.margin(body, 4, 6, 4, 6))


## Uma região: a cobertura na régua e quanto custa pôr alguém nela.
static func _region(w: GameWorld, reg: String, home: String, refresh: Callable) -> PaperRow:
	var cov := ScoutNetwork.coverage(w, reg)
	var on := ScoutNetwork.focus(w).has(reg)
	var r := PaperRow.plain(ScoutNetwork.region_name(reg), _toggle.bind(w, reg, refresh))
	var cost := ScoutNetwork.monthly_cost(w, reg)
	r.under = (I18n.t("Casa") + ", " if reg == home else "") + ScoutNetwork.coverage_text(cov)
	r.side = I18n.t("Em foco") if on else (I18n.t("Sem custo") if cost <= 0.0 else Fmt.money(cost) + I18n.t("/mês"))
	r.level = clampf(cov / 100.0, 0.0, 1.0)
	r.mine = on
	return r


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
		list.append({"id": f.id, "x": float(w.age_of(f)), "y": float(est.mid), "tint": grade_color(g) if g != "" else UIColors.MUTED, "name": "%s  %s" % [f.short_name(), g], "strong": g in ["A", "B"]})
	if list.size() < 3:
		return
	var chart := StatMap.new()
	chart.name = "TargetMap"
	chart.dark = not UIColors.light
	chart.setup(list, ["Idade", "Teto"], ["Aposta para o futuro", "Pronto para já", "Projeto longo", "Sem margem"])
	c.add_child(chart)
	chart.picked.connect(func(id: int): open.call(id))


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


## Linha curta de um atleta com a nota na frente.
static func fighter_row(w: GameWorld, f: Fighter, note: String, when: String, open: Callable) -> PaperRow:
	var r := PaperRow.of(w, f, open.bind(f.id))
	var g := row_grade(w, f)
	r.lead = g if g != "" else ("–" if Scouting.quality(w) > 0.0 else "")
	r.under = note
	r.side = f.record_text() if f.is_pro() else I18n.t("Amador")
	r.low = when if when != "" else "%s, %d" % [Matchmaker.division_short(f.division), w.age_of(f)]
	if g != "":
		r.accessibility_name += ", " + I18n.t("Nota %s") % g
	return r


# --- Novo pedido de busca -----------------------------------------------------------------

static func _new_brief(w: GameWorld, refresh: Callable, preset: Dictionary) -> void:
	var why := ScoutNetwork.brief_block(w, "")
	if why != "":
		UIManager.toast(why, UIColors.RED)
		return
	var box := UIKit.vbox(UITokens.S2)
	box.custom_minimum_size.x = 560
	var st := {"div": String(preset.get("div", "")), "perfil": String(preset.get("perfil", "promessa")), "reg": ""}
	_brief_fill(box, w, st, refresh)
	UIManager.show_modal(box, true)


static func _brief_fill(box: VBoxContainer, w: GameWorld, st: Dictionary, refresh: Callable) -> void:
	UIKit.clear(box)
	# bind() põe o nome do campo depois do valor escolhido.
	var again := func(value: String, key: String):
		st[key] = value
		_brief_fill.call_deferred(box, w, st, refresh)
	box.add_child(UIKit.label(I18n.t("Pedir uma busca"), "Title"))
	var divs: Array = [["", I18n.t("Todas")]]
	for item: Dictionary in (Promotions.divisions(w) if w.is_president() else DataDB.divisions()):
		divs.append([item.id, Matchmaker.division_short(item.id)])
	var regs: Array = [["", I18n.t("Qualquer uma")]]
	for it: String in ScoutNetwork.REGIONS:
		regs.append([it, ScoutNetwork.region_name(it)])
	var list := OptionList.new()
	list.add(OptionRow.pick(I18n.t("Categoria"), divs, String(st.div), again.bind("div")))
	list.add(OptionRow.pick(I18n.t("Perfil"), [["", I18n.t("Qualquer")], ["promessa", I18n.t("Promessa")], ["pronto", I18n.t("Pronto")]], String(st.perfil), again.bind("perfil")))
	var reg := String(st.reg)
	list.add(OptionRow.pick(I18n.t("Região"), regs, reg, again.bind("reg"), ScoutNetwork.coverage_text(ScoutNetwork.coverage(w, reg)) if reg != "" else ""))
	box.add_child(list)
	var weeks := Fmt.plural(ScoutNetwork.brief_weeks(w, reg), "semana", "semanas")
	box.add_child(DuelSheet.facts([[I18n.t("Prazo"), weeks], [I18n.t("Preço"), Fmt.money(ScoutNetwork.brief_cost(w, reg))]]))
	var why := ScoutNetwork.brief_block(w, reg)
	if why != "":
		box.add_child(DuelSheet.warn(why, UIColors.RED))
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
