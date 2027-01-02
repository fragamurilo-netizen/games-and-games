extends BaseScreen
## Noite de gala: a virada do ano em etapas. Abre com a foto da noite e os números da casa, entrega os prêmios em
## cartazes, recebe a turma do Hall da Fama, fecha as metas do jogador e apresenta as do ano novo. Dá para pular e
## para rever depois, na tela da temporada.

const NAMES := {"abertura": "Noite de gala", "premios": "Prêmios do ano", "hall": "Hall da Fama", "balanco": "Sua temporada", "metas": "Ano novo"}

var _year := 0
var _page := 0
var _pages: Array = []
var _review := false
var _opened := false


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = "Noite de gala"
	show_nav = false
	max_content_width = 1500.0
	_year = int(p.get("year", 0))
	_review = bool(p.get("review", false))


func on_show() -> void:
	super.on_show()
	if not _opened:
		_opened = true
		Sfx.play("title", -10.0)


func _awards(w: GameWorld) -> Array:
	for a: Dictionary in w.awards:
		if int(a["year"]) == _year:
			return a["items"]
	return []


func _hall(w: GameWorld) -> Array:
	return w.hall.filter(func(h: Dictionary) -> bool: return int(h["year"]) == _year)


func refresh() -> void:
	var w := world()
	if w == null:
		return
	if _year <= 0:
		_year = int(w.gala.get("year", w.year() - 1))
	var rv := Season.review(w, _year)
	_pages = ["abertura"]
	if not _awards(w).is_empty():
		_pages.append("premios")
	if not _hall(w).is_empty():
		_pages.append("hall")
	if not rv.is_empty():
		_pages.append("balanco")
	if int(w.goals.get("year", 0)) == _year + 1:
		_pages.append("metas")
	_page = clampi(_page, 0, _pages.size() - 1)
	var at := String(_pages[_page])
	screen_title = String(NAMES[at])
	screen_subtitle = I18n.t("%d de %d") % [_page + 1, _pages.size()]
	UIManager.refresh_chrome()
	var c := reset()
	c.add_theme_constant_override(&"separation", UITokens.S4)
	match at:
		"premios":
			_page_awards(w, c)
		"hall":
			_page_hall(w, c)
		"balanco":
			_page_review(w, rv)
		"metas":
			_page_goals(w)
		_:
			_page_open(w, rv)
	var last := _page >= _pages.size() - 1
	var go := "Continuar"
	if last:
		go = "Fechar" if _review or at != "metas" else I18n.t("Começar %d") % (_year + 1)
	DuelSheet.answers(footer(), [[go, "PrimaryButton", _next]] if last else [["Pular", "GhostButton", _finish], [go, "PrimaryButton", _next]])


func _next() -> void:
	if _page >= _pages.size() - 1:
		_finish()
		return
	_page += 1
	intro_pending = true
	refresh()
	play_intro()
	var s := scroll()
	if s != null:
		s.scroll_vertical = 0
	match String(_pages[_page]):
		"premios":
			Sfx.play("applause", -9.0)
		"hall":
			Sfx.play("applause", -12.0)
		"balanco":
			var met := int(Season.review(world(), _year).get("met", 0))
			Sfx.play("win" if met >= 2 else "notify", -8.0)
		"metas":
			Sfx.play("week", -6.0)


func _finish() -> void:
	var w := world()
	if w != null and not _review and int(w.gala.get("year", 0)) == _year and not bool(w.gala.get("seen", false)):
		w.gala["seen"] = true
		GameManager.save_now()
	UIManager.back()


# --- Abertura ----------------------------------------------------------------------------

func _page_open(w: GameWorld, rv: Dictionary) -> void:
	var t := w.user_team()
	var page := beside(HubKit.idle(I18n.t("Noite de gala de %d") % _year, "noite"), 0.9)
	if rv.is_empty():
		page.add_child(UIKit.label("As metas começaram depois de %d: esse ano não tem balanço." % _year, "", true))
		return
	page.add_child(UIKit.section_header(t.name))
	var k: Dictionary = rv.get("c", {})
	var facts: Array = []
	if w.is_president():
		var profit := float(k.get("profit", 0.0))
		facts = [
			[I18n.t("Noites"), _count(k, "nights")],
			[I18n.t("Público"), Fmt.thousands(int(float(k.get("crowd", 0.0))))],
			[I18n.t("Cinturões em jogo"), _count(k, "title_bouts")],
			[I18n.t("Noites quentes"), _count(k, "hot")],
			[I18n.t("Compras de pay-per-view"), Fmt.thousands(int(float(k.get("ppv", 0.0)))) if float(k.get("ppv", 0.0)) > 0.0 else ""],
			[I18n.t("Lucro das noites"), Fmt.money(profit), UIColors.GREEN if profit >= 0.0 else UIColors.RED]]
	else:
		var belts := int(float(k.get("belts", 0.0)) + float(k.get("defs", 0.0)))
		facts = [
			[I18n.t("Cartel do ano"), "%d-%d-%d" % [int(float(k.get("wins", 0.0))), int(float(k.get("losses", 0.0))), int(float(k.get("draws", 0.0)))]],
			[I18n.t("Vitórias antes do fim"), _count(k, "fin")],
			[I18n.t("Cinturões vencidos"), str(belts) if belts > 0 else "", UIColors.GOLD],
			[I18n.t("Bolsas da academia"), Fmt.money(float(k.get("purse", 0.0)))],
			[I18n.t("Patrocínio local"), Fmt.money(float(k.get("sponsor", 0.0)))]]
	facts.append_array(_balance(w, rv))
	page.add_child(DuelSheet.facts(facts))


static func _count(k: Dictionary, key: String) -> String:
	return str(int(float(k.get(key, 0.0))))


## Caixa e prestígio (ou reputação) do primeiro ao último dia do ano.
static func _balance(w: GameWorld, rv: Dictionary) -> Array:
	var cash := float(rv.get("cash1", 0.0)) - float(rv.get("cash0", 0.0))
	var rep := float(rv.get("rep1", 0.0)) - float(rv.get("rep0", 0.0))
	return [
		[I18n.t("Caixa no ano"), "%s%s" % ["+" if cash >= 0.0 else "−", Fmt.money(absf(cash))], UIColors.GREEN if cash >= 0.0 else UIColors.RED],
		[I18n.t("Prestígio no ano") if w.is_president() else I18n.t("Reputação no ano"), "%s%s" % ["+" if rep >= 0.0 else "−", Fmt.dec(absf(rep), 1)], UIColors.GREEN if rep >= 0.0 else UIColors.RED]]


# --- Prêmios e Hall ----------------------------------------------------------------------

func _page_awards(w: GameWorld, c: VBoxContainer) -> void:
	var items := _awards(w)
	var mine := items.filter(func(it: Dictionary) -> bool: return _is_mine(w, it)).size()
	if mine > 0:
		c.add_child(UIKit.colored(I18n.t("%s para a sua academia nesta noite") % Fmt.plural(mine, "prêmio", "prêmios"), UIColors.GOLD, "H3", true))
	# O prêmio principal sai em cartaz grande; os outros, na parede.
	var tiles: Array = []
	for it: Dictionary in items:
		tiles.append(_prize(w, it, tiles.is_empty()))
	_wall(c, tiles)


func _page_hall(w: GameWorld, c: VBoxContainer) -> void:
	var tiles: Array = []
	for h: Dictionary in _hall(w):
		var f := w.fighter(int(h["id"]))
		if f == null:
			tiles.append(PaperStrip.make(String(h["name"]), [I18n.t("Hall da Fama"), str(_year)], [String(h["text"]), "", ""]))
			continue
		tiles.append(AthletePoster.of_prize(w, f, I18n.t("Hall da Fama"), String(h["text"]), not tiles.is_empty()).open(UIManager.push.bind("fighter", {"id": f.id})))
	_wall(c, tiles)


## Um cartaz grande e os pequenos em volta: dois por fila com a tela em pé, todos na mesma parede deitada.
func _wall(c: VBoxContainer, tiles: Array) -> void:
	if tiles.is_empty():
		return
	var wide := UILayout.side_by_side()
	var posters := tiles.filter(func(t: Control) -> bool: return not t is PaperStrip)
	var strips := tiles.filter(func(t: Control) -> bool: return t is PaperStrip)
	var room := content_width()
	if not posters.is_empty():
		var first: Control = posters[0]
		var rest := posters.slice(1)
		var grid := GridContainer.new()
		grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_theme_constant_override(&"h_separation", UITokens.S2)
		grid.add_theme_constant_override(&"v_separation", UITokens.S2)
		if wide:
			var tall := clampf(UILayout.viewport.y * 0.66, 330.0, 700.0)
			var row := UIKit.hbox(UITokens.S3)
			first.custom_minimum_size = Vector2(minf(room * 0.40, tall * 0.86), tall)
			first.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			row.add_child(first)
			grid.columns = clampi(ceili(rest.size() / 2.0), mini(rest.size(), 3), 4)
			var each := (room - first.custom_minimum_size.x - UITokens.S3 - UITokens.S2 * (grid.columns - 1)) / maxf(1.0, grid.columns)
			for p: Control in rest:
				p.custom_minimum_size = Vector2(minf(each, (tall - UITokens.S2) * 0.44), (tall - UITokens.S2) * 0.5)
				p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
				grid.add_child(p)
			row.add_child(grid)
			c.add_child(row)
		else:
			first.custom_minimum_size.y = room * 1.02
			c.add_child(first)
			grid.columns = 2
			for p: Control in rest:
				p.custom_minimum_size.y = room * 0.62
				p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				grid.add_child(p)
			c.add_child(grid)
	for s: Control in strips:
		c.add_child(s)


func _is_mine(w: GameWorld, it: Dictionary) -> bool:
	if w.is_president():
		return false
	for k: String in ["id", "a", "b"]:
		if it.has(k) and w.is_user_fighter(w.fighter(int(it[k]))):
			return true
	return false


func _prize(w: GameWorld, it: Dictionary, big: bool) -> Control:
	var title := I18n.t(String(it["title"]))
	if it.has("a"):
		var fa := w.fighter(int(it["a"]))
		var fb := w.fighter(int(it["b"]))
		if fa != null and fb != null:
			return FightPoster.of_pair(w, fa, fb, title, String(it.get("event", "")), OrgLook.of(AthletePoster.Art.ident_of(w, fa)), not big)
	var f := w.fighter(int(it.get("id", -1)))
	if f != null:
		return AthletePoster.of_prize(w, f, title, String(it.get("text", "")), not big).open(UIManager.push.bind("fighter", {"id": f.id}), "%s: %s" % [title, f.display_name()])
	return PaperStrip.make(String(it.get("name", "")), [title, str(_year)], [String(it.get("text", "")), "", ""])


# --- Sua temporada -----------------------------------------------------------------------

func _page_review(w: GameWorld, rv: Dictionary) -> void:
	var met := int(rv.get("met", 0))
	var goals: Array = rv.get("items", [])
	var v0 := float(rv.get("v0", 50.0))
	var v1 := float(rv.get("v1", 50.0))
	var head := UIKit.vbox(UITokens.S3)
	head.add_child(PaperStrip.make(SeasonKit.cap(Season.verdict(met)), [str(_year), w.user_team().name], [I18n.t("%d de %d metas") % [met, goals.size()], "", "%s %d" % [Season.meter_short(w), roundi(v1)]]))
	var bar := SupportBar.new()
	if intro_pending:
		Anim.grow(bar, "value", v1, 0.9, 0.1, v0)
	else:
		bar.value = v1
	head.add_child(bar)
	var d := v1 - v0
	head.add_child(DuelSheet.facts([[Season.meter_name(w), I18n.t("%d para %d") % [roundi(v0), roundi(v1)], UIColors.GREEN if d > 0.5 else (UIColors.RED if d < -0.5 else UIColors.TEXT)]] + _balance(w, rv)))
	var page := beside(head, 0.9)
	for it: Dictionary in goals:
		var ok := bool(it["ok"])
		var one := UIKit.vbox(0)
		one.add_child(UIKit.kv(String(it["t"]), I18n.t("Feita") if ok else I18n.t("Não deu"), UIColors.GREEN if ok else UIColors.MUTED))
		one.add_child(UIKit.label(String(it["reward"]) if ok else I18n.t("%s, e custou %d de %s") % [String(it["text"]), int(Season.sup_loss(w)), I18n.t("confiança") if w.is_president() else I18n.t("apoio")], "Small", true))
		page.add_child(one)
	var bonus: Dictionary = rv.get("bonus", {})
	if not bonus.is_empty():
		page.add_child(UIKit.colored(I18n.t("%s Bônus: %s.") % [String(bonus.get("text", "")), Fmt.money(float(bonus.get("money", 0.0)))], UIColors.GREEN, "", true))
	var div := float(rv.get("div", 0.0))
	if div > 0.0:
		page.add_child(UIKit.label(I18n.t("Os sócios receberam %s.") % Fmt.money(div), "", true))
	var feats := _feats_of_year(w)
	if not feats.is_empty():
		var box := UIKit.vbox(0)
		box.add_child(UIKit.section_header(I18n.t("Conquistas de %d") % _year))
		for one: Array in feats:
			box.add_child(UIKit.kv(String(one[4]), String(Achievements.TIER_NAMES[int(one[3])]), SeasonKit.tier_color(int(one[3]))))
		page.add_child(box)


func _feats_of_year(w: GameWorld) -> Array:
	var out: Array = []
	for d: Array in Achievements.list(w):
		var key := String(d[0])
		if w.feats.has(key) and int(w.feats[key]) > 0 and int(GameWorld.date_of(int(w.feats[key]) - 1)["year"]) == _year:
			out.append(d)
	out.sort_custom(func(a: Array, b: Array) -> bool: return int(a[3]) > int(b[3]))
	return out


# --- Ano novo ----------------------------------------------------------------------------

func _page_goals(w: GameWorld) -> void:
	var page := beside(PaperStrip.make(str(_year + 1), [I18n.t("O que os sócios pedem") if w.is_president() else I18n.t("O que a cidade espera"), ""], [w.user_team().name, "", ""]), 0.9)
	for g: Dictionary in Season.items(w):
		page.add_child(SeasonKit.goal_row(w, g, true))
