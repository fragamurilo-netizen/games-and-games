extends BaseScreen
## Cinturões: a parede com o campeão de cada categoria e, numa categoria só, o cinturão em 3D na vitrine, a próxima
## defesa e a linhagem. Com a tela deitada e no computador a vitrine fica parada à esquerda e troca com quem está em foco.

const GAP := 12
## O título simbólico do mais duro da casa (Bmf), que não é de categoria.
const BMF := "bmf"

var _head: VBoxContainer
var _belt: BeltStage


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = "Cinturões"
	max_content_width = 1700.0


func refresh() -> void:
	var w := world()
	if w == null:
		return
	screen_subtitle = w.league_name()
	UIManager.refresh_chrome()
	var c := reset()
	c.add_theme_constant_override(&"separation", UITokens.S4)
	_head = null
	_belt = null
	var divs := Promotions.divisions(w)
	var filters := [["", "Todas"]]
	for d: Dictionary in divs:
		filters.append([d.id, Matchmaker.division_short(d.id)])
	if _has_bmf(w):
		filters.append([BMF, "BMF"])
	var now := String(params.get("division", ""))
	sections(filters, now, _pick)
	if now == "":
		_wall(w, divs)
	elif now == BMF:
		_bmf(w)
	else:
		_division(w, now)


func _pick(div: String) -> void:
	params["division"] = div
	set_meta(&"scroll_y", 0)
	refresh()


# --- A parede ----------------------------------------------------------------------------

## Um cartaz por categoria, com o campeão de cinturão no ombro. Os primeiros saem na hora e o resto nos quadros seguintes.
func _wall(w: GameWorld, divs: Array) -> void:
	var wide := UILayout.side_by_side() and not divs.is_empty()
	var page := beside(_case(w, String(divs[0]["id"])) if wide else null, 0.9)
	var room := content_width()
	var cols := clampi(roundi(room / (236.0 if wide else 280.0)), 2, 5)
	var each := floorf((room - GAP * (cols - 1)) / cols)
	var grid := GridContainer.new()
	grid.columns = cols
	grid.add_theme_constant_override(&"h_separation", GAP)
	grid.add_theme_constant_override(&"v_separation", GAP)
	page.add_child(grid)
	var first := divs.size() if int(get_meta(&"scroll_y", 0)) > 200 else cols * 2
	UIKit.fill_rows(grid, divs.size(), func(i: int) -> Control:
		var div := String(divs[i]["id"])
		var p := _poster(w, div)
		p.custom_minimum_size = Vector2(each, roundf(each * 1.24))
		if look != null:
			look.follow(p.find_child("Tap", true, false), div, _case.bind(w, div))
		return p, first, cols)
	page.add_child(_index(""))


func _champ(w: GameWorld, div: String) -> Fighter:
	return w.fighter(int(w.champions.get(div, -1)))


func _poster(w: GameWorld, div: String) -> AthletePoster:
	var champ := _champ(w, div)
	var tag := Matchmaker.division_short(div)
	var b := Titles.booked(w, div)
	var soon := I18n.t("Em jogo %s") % I18n.t(w.weeks_from_now(b.week)) if b != null else ""
	var p: AthletePoster
	if champ == null:
		p = AthletePoster.of_vacant(w, OrgLook.top(w), tag, soon)
	else:
		p = AthletePoster.of_prize(w, champ, tag, soon if soon != "" else _defenses(champ), true)
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	return p.open(_pick.bind(div), "%s: %s" % [Matchmaker.division_title(div), champ.display_name() if champ != null else I18n.t("cinturão vago")])


static func _defenses(champ: Fighter) -> String:
	return Fmt.plural(champ.title_defenses, "defesa", "defesas") if champ.title_defenses > 0 else I18n.t("Nenhuma defesa ainda")


# --- A vitrine ---------------------------------------------------------------------------

## O cinturão que gira e a tira de papel com o dono. A peça é uma só: trocar de categoria troca o que está nela.
func _case(w: GameWorld, div: String) -> Control:
	var champ := _champ(w, div)
	var want := {"vacant": true, "info": {"division": Matchmaker.division_name(div)}}
	if champ != null:
		want = {"info": {"name": champ.last if champ.last != "" else champ.first, "nation": champ.nation, "division": Matchmaker.division_name(div), "wins": champ.title_defenses}}
	if _head == null:
		_head = UIKit.vbox(0)
		_belt = BeltStage.make(OrgLook.top(w), _case_height(), want)
		_head.add_child(_belt)
	else:
		_belt.change(OrgLook.top(w), want)
		for n: Node in _head.get_children().slice(1):
			_head.remove_child(n)
			n.queue_free()
	_head.add_child(_plate(w, div, champ))
	return _head


func _case_height() -> float:
	return clampf(UILayout.viewport.y * 0.46, 200.0, 560.0) if UILayout.side_by_side() else content_width() * 0.54


## A etiqueta da vitrine: quem é o dono, há quanto tempo e com quantas defesas.
func _plate(w: GameWorld, div: String, champ: Fighter) -> Control:
	if champ == null:
		return PaperStrip.make(I18n.t("Cinturão vago"), [Matchmaker.division_title(div), ""], [Org.vacancy_text(w, div), "", ""], OrgLook.top(w))
	var count := 0
	var since := ""
	for reign: Dictionary in History.reigns(w, div):
		if int(reign.id) != champ.id or reign.interim:
			continue
		count += 1
		if int(reign.end) == History.END_NOW:
			since = History.reign_duration(w, reign)
	var last := champ.first if champ.family_first else champ.last
	return PaperStrip.make(last if last.strip_edges() != "" else champ.first, [Matchmaker.division_title(div), I18n.t("%dº reinado") % count if count > 1 else ""],
		[_defenses(champ), "", since], OrgLook.top(w)).open(UIManager.push.bind("fighter", {"id": champ.id}))


# --- Uma categoria -----------------------------------------------------------------------

func _division(w: GameWorld, div: String) -> void:
	var page := beside(_case(w, div), 1.05)
	var champ := _champ(w, div)
	var news := UIKit.vbox(UITokens.S2)
	var b := Titles.booked(w, div)
	var ticket := FightTicket.of_bout(w, b, _stake(w, b, champ)) if b != null else null
	if ticket != null:
		news.add_child(ticket.open(UIManager.push.bind("event", {"id": b.event_id})))
	elif champ != null and Titles.champion_out(w, div) != "":
		news.add_child(DuelSheet.warn(SeasonKit.cap(Titles.champion_out(w, div))))
	elif champ == null:
		news.add_child(UIKit.label("A liga procura dois desafiantes para a disputa.", "", true))
	var it := Titles.interim_of(w, div)
	if champ != null and it != null:
		news.add_child(FightKit.fighter_row(w, it, UIManager.push.bind("fighter", {"id": it.id}), I18n.t("Campeã interina") if it.is_female() else I18n.t("Campeão interino"), UIColors.GOLD))
	if news.get_child_count() > 0:
		page.add_child(news)
	_lineage(w, div, page)
	_abroad(w, div, page)
	page.add_child(_index(div))


# --- O título do mais duro ---------------------------------------------------------------

static func _has_bmf(w: GameWorld) -> bool:
	return w.plays_ufc() or (Promotions.licensed() and Promotions.ready(w))


func _bmf(w: GameWorld) -> void:
	var f := Bmf.holder(w)
	var v := UIKit.vbox(0)
	var want := {"kind": "duro", "vacant": true, "info": {}}
	var since := int(w.bmf.get("since", 0))
	var plate: Control = PaperStrip.make(I18n.t("Título vago"), ["BMF", ""], [I18n.t("A liga junta dois nomes populares para a disputa"), "", ""], OrgLook.top(w))
	if f != null:
		want = {"kind": "duro", "info": {"name": f.last if f.last != "" else f.first, "nation": f.nation}}
		plate = PaperStrip.make(f.first if f.family_first else f.last, ["BMF", Matchmaker.division_short(f.division)],
			[f.record_text(), "", I18n.t("Desde %d") % int(GameWorld.date_of(since)["year"]) if since != 0 else ""], OrgLook.top(w)).open(UIManager.push.bind("fighter", {"id": f.id}))
	v.add_child(BeltStage.make(OrgLook.top(w), _case_height(), want))
	v.add_child(plate)
	var page := beside(v, 1.05)
	page.add_child(UIKit.label("O título do lutador mais duro. Não é de categoria nem mexe no ranking: vale em lutas de cinco rounds escolhidas pelo espetáculo.", "", true))
	var b := Bmf.booked(w)
	var ticket := FightTicket.of_bout(w, b, I18n.t("Vale o título BMF")) if b != null else null
	if ticket != null:
		page.add_child(ticket.open(UIManager.push.bind("event", {"id": b.event_id})))
	var list := UIKit.vbox(0)
	for x: Array in Bmf.lineage(w):
		var who := w.fighter(int(x[1]))
		list.add_child(_past(w, who, String(x[2]), [GameWorld.week_short(int(x[0])), String(x[4])], String(x[3])))
	if list.get_child_count() > 0:
		page.add_child(UIKit.section_header("Linhagem"))
		page.add_child(list)


func _stake(w: GameWorld, b: Bout, champ: Fighter) -> String:
	var it := Titles.interim_of(w, b.division)
	if champ == null:
		return I18n.t("Vale o cinturão vago")
	if b.interim:
		return I18n.t("Vale o cinturão interino")
	return I18n.t("Une os dois cinturões") if it != null and b.has(it.id) else I18n.t("Próxima defesa do cinturão")


## Quem teve o cinturão, do último para trás.
func _lineage(w: GameWorld, div: String, page: VBoxContainer) -> void:
	var hist: Array = w.title_history.get(div, [])
	if hist.is_empty():
		return
	var runs := History.reigns(w, div)
	var v := UIKit.vbox(0)
	v.add_child(UIKit.section_header("Linhagem", "Ver todos", UIManager.push.bind("history", {"tab": "campeoes", "div": div})))
	for i in range(hist.size() - 1, maxi(-1, hist.size() - 7), -1):
		v.add_child(_reign(w, hist[i], runs[i]))
	page.add_child(v)


func _reign(w: GameWorld, h: Dictionary, reign: Dictionary) -> Control:
	# Como terminou, quando não foi numa luta (aposentou, subiu de peso), conta mais que como começou.
	var how := String(h.get("fim", ""))
	how = I18n.t(how) if how != "" and h.has("fim_w") else String(h.get("how", ""))
	return _past(w, w.fighter(int(h.get("id", -1))), String(h.get("name", "")), [GameWorld.week_short(int(h["week"])) if h.has("week") else "",
		History.reign_duration(w, reign), Fmt.plural(int(reign.def), "defesa", "defesas") if int(reign.def) > 0 else ""], how)


## Um dono do cinturão: o retrato, o nome, quando e por quanto tempo, e como.
func _past(w: GameWorld, who: Fighter, name_: String, bits: Array, how: String) -> Control:
	var row := UIKit.hbox(UITokens.S2)
	row.add_child(FightKit.portrait(w, who, 74) if who != null else BeltArt.plate(OrgLook.top(w), 74.0))
	var v := UIKit.vbox(0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var plate := NamePlate.of(who.display_name() if who != null else name_, 25 if AppSettings.only_3d() else 29)
	v.add_child(plate)
	v.add_child(UIKit.label(" · ".join(bits.filter(func(x: String) -> bool: return x != "")), "Small", true))
	if how != "":
		v.add_child(UIKit.label(SeasonKit.cap(how), "Small", true))
	row.add_child(v)
	if who == null:
		return UIKit.tap_row(row, Callable())
	var tap := UIKit.tap_row(row, UIManager.push.bind("fighter", {"id": who.id}))
	var b := tap.find_child("Tap", true, false) as Button
	b.accessibility_name = who.display_name()
	plate.watch(b)
	return tap


## Os campeões da mesma categoria nas outras organizações.
func _abroad(w: GameWorld, div: String, page: VBoxContainer) -> void:
	if not Promotions.ready(w):
		return
	var found: Array = []
	var houses := Houses.active(w)
	for code: String in (["one", "pfl"] + Houses.codes() if houses else []):
		# As grandes e as seis casas continentais; as outras ficam na página de cada uma.
		if Houses.level_of(code) == 1 or RealOrgs.CONFED_BELT.has(code):
			var hc := Houses.champion(w, code, div)
			if hc != null:
				found.append([Houses.name_of(code), hc])
	for confed: String in ({} if houses else DataDB.mma()["continental"] as Dictionary):
		var cc := Promotions.cont_champ(w, confed, div)
		if cc != null:
			found.append([Promotions.circuit_name(confed), cc])
	if found.is_empty():
		return
	var v := UIKit.vbox(0)
	v.add_child(UIKit.section_header("Campeões das outras ligas"))
	for one: Array in found:
		var f: Fighter = one[1]
		v.add_child(ProgrammeLine.make(String(one[0]), "%s · %s" % [f.short_name(), f.record_text()], UIManager.push.bind("fighter", {"id": f.id}), UIColors.GOLD if w.is_user_fighter(f) else Color(0, 0, 0, 0)))
	page.add_child(v)


func _index(div: String) -> Control:
	return HubKit.index([
		ProgrammeLine.make(I18n.t("Histórico dos campeões"), "", UIManager.push.bind("history", {"tab": "campeoes", "div": div})),
		ProgrammeLine.make(I18n.t("Legado e Hall da Fama"), "", UIManager.push.bind("legacy")),
		ProgrammeLine.make(I18n.t("Rivalidades"), "", UIManager.push.bind("rivalidade")),
		ProgrammeLine.make(I18n.t("Ligas do mundo"), "", UIManager.push.bind("competicao"))])
