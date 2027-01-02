extends BaseScreen
## Marcar uma luta numa noite da liga (presidente). A página já abre com a melhor ideia do matchmaker montada no cartaz
## e com as condições embaixo: oferecer é um toque. "Ideia" folheia as outras sem sair do lugar, e a lista mostra todas
## juntas. "Por categoria" é o caminho à mão: quem entra e, na hora, o adversário que mais combina, que dá para trocar.

const Sections := preload("res://scripts/ui/screens/sections_screen.gd")
const Fields := preload("res://scripts/ui/components/editor_ui.gd")
const FOCUS := [["best", "Destaques"], ["balanced", "Equilíbrio"], ["fresh", "Inéditas"], ["hot", "Embalados"],
	["idle", "Sem lutar"], ["young", "Promessas"], ["local", "Da casa"], ["ranked", "Top 15"], ["follow", "Seguindo"]]
const SCOPE := [["all", "Todos"], ["ready", "Disponíveis"], ["ranked", "Top 15"], ["idle", "Sem lutar"],
	["hot", "Embalados"], ["young", "Promessas"], ["local", "Da casa"], ["follow", "Seguindo"]]

var _mode := "ideias"
## Quem está no cartaz.
var _a := -1
var _b := -1
var _div := ""
var _idiv := ""
var _focus := "best"
var _scope := "all"
var _query := ""
## Todos da categoria como adversário, e não só os que combinam.
var _all := false
## O que a luta vale ("", title, interim ou bmf), se ela fecha a noite e a bolsa.
var _stake := ""
var _main := false
var _mult := 0
var _ideas: Array = []
var _key := ""
var _frame: VBoxContainer
var _deal: VBoxContainer
var _bill: VBoxContainer
var _list: VBoxContainer
var _flip: OptionRow
var _go: Button


func setup(p: Dictionary) -> void:
	super.setup(p)
	show_nav = false
	screen_title = "Marcar luta"
	max_content_width = 1600.0
	_a = int(p.get("a", -1))
	_div = String(p.get("div", ""))
	if _div != "" or _a >= 0:
		_mode = "categoria"


func refresh() -> void:
	var w := world()
	var ev := _event()
	var c := reset()
	c.add_theme_constant_override(&"separation", UITokens.S3)
	_go = null
	if ev == null:
		c.add_child(HubKit.idle(I18n.t("Evento não encontrado"), "noite"))
		hide_footer()
		return
	screen_subtitle = "%s · %s" % [RealOrgs.title_of(w, ev, false).get_slice(" · ", 0), I18n.t("%d de %d lutas") % [Org.event_bouts(w, ev).size(), ev.slots]]
	UIManager.refresh_chrome()
	if Org.event_bouts(w, ev).size() >= ev.slots:
		c.add_child(HubKit.idle(I18n.t("Card cheio"), "noite"))
		c.add_child(UIKit.label(I18n.t("Tire uma luta do card para abrir vaga."), "", true))
		DuelSheet.answers(footer(), [[I18n.t("Voltar ao card"), "PrimaryButton", UIManager.back]])
		return
	var fa := w.fighter(_a)
	if _div == "":
		_div = fa.division if fa != null else String((DataDB.divisions()[3] as Dictionary)["id"])
	sections([["ideias", "Ideias"], ["categoria", "Por categoria"]], _mode, _change_mode)
	_frame = UIKit.vbox(0)
	_deal = UIKit.vbox(UITokens.S3)
	_list = UIKit.vbox(0)
	_flip = null
	if _mode == "ideias":
		_open_ideas(w, ev)
	else:
		_open_hand(w, ev)
	TutorialKit.tip(self, "book")


## Voltar na escolha à mão solta quem estava no cartaz antes de sair da tela.
func editor_back() -> bool:
	if _mode != "categoria" or _a < 0 or int(params.get("a", -1)) == _a:
		return false
	_let_go()
	return true


## Abre com esta dupla no cartaz.
func propose(fa: Fighter, fb: Fighter) -> void:
	_mode = "categoria"
	_a = fa.id
	_b = fb.id
	_div = fa.division
	_reset_terms()
	refresh()


func _event() -> FightEvent:
	return world().event(int(params["event"]))


func _change_mode(key: String) -> void:
	_mode = key
	_a = -1
	_b = -1
	_clear()


func _clear() -> void:
	_query = ""
	_scope = "all"
	_again()


func _again() -> void:
	set_meta(&"scroll_y", 0)
	scroll_to_top()
	refresh()


func _let_go() -> void:
	params.erase("a")
	_a = -1
	_b = -1
	_all = false
	_clear()


# --- As ideias do matchmaker -----------------------------------------------------------------

func _open_ideas(w: GameWorld, ev: FightEvent) -> void:
	# A lista compara a liga inteira: só refaz quando o card, a semana ou o filtro mudam.
	var key := "%d:%d:%s:%s" % [w.week, Org.event_bouts(w, ev).size(), _idiv, _focus]
	if key != _key:
		_key = key
		_ideas = MatchIdeas.board(w, ev, 10 if _idiv == "" else 8, _idiv, true, false, _focus)
	var filter := ProgrammeLine.make(I18n.t("Filtro"), _filter_words(), _filter)
	if _ideas.is_empty():
		content().add_child(HubKit.idle(I18n.t("Ninguém para esta data"), "noite"))
		if _idiv == "" and _focus == "best":
			content().add_child(UIKit.label(I18n.t("Quem tem luta marcada, está machucado ou descansando não entra. Tente outra noite."), "", true))
		else:
			content().add_child(HubKit.index([filter]))
			DuelSheet.answers(footer(), [[I18n.t("Limpar filtros"), "PrimaryButton", func():
				_idiv = ""
				_focus = "best"
				_again()]])
		return
	var at := 0
	for i in _ideas.size():
		if _ideas[i].a.id == _a and _ideas[i].b.id == _b:
			at = i
	var page := beside(_frame, 1.25)
	page.add_theme_constant_override(&"separation", UITokens.S3)
	if _ideas.size() > 1:
		var opts := OptionList.new()
		var places: Array = []
		for i in _ideas.size():
			places.append([i, I18n.t("%d de %d") % [i + 1, _ideas.size()]])
		_flip = opts.add(OptionRow.pick(I18n.t("Ideia"), places, at, _take_idea))
		page.add_child(opts)
	page.add_child(_deal)
	var block := UIKit.vbox(6)
	block.add_child(UIKit.section_header(I18n.t("Todas as ideias")))
	block.add_child(HubKit.index([filter]))
	block.add_child(UIKit.gap(6))
	block.add_child(PaperSheet.of(_list, 0))
	page.add_child(block)
	var second: Color = FightPoster.inks(OrgLook.of_event(w, ev))["second"]
	for i in _ideas.size():
		var idea: Dictionary = _ideas[i]
		var row := CardBill.Row.new().meet(w, idea.a, idea.b, "", -1, -1, second)
		row.about(_story(idea.rate, idea.a, _idiv == ""), [w.rank_text(idea.a), w.rank_text(idea.b)])
		row.pressed.connect(func():
			Sfx.click()
			_take_idea(i)
			if _flip != null:
				_flip.set_value(i)
			if look == null:
				scroll_to_top())
		_list.add_child(row)
	_sign()
	_take_idea(at)


func _take_idea(i: int) -> void:
	_a = _ideas[i].a.id
	_b = _ideas[i].b.id
	_reset_terms()
	_show_pair()


## O que mais vende a luta, em poucas palavras. O que pesa contra vira aviso nas condições.
static func _story(rate: Dictionary, f: Fighter, with_division: bool) -> String:
	var words: PackedStringArray = []
	if with_division:
		words.append(Matchmaker.division_short(f.division))
	for tag: Array in rate.tags:
		if String(tag[1]) != MatchIdeas.RISK:
			words.append(I18n.t(String(tag[0])))
			break
	return " · ".join(words)


func _filter_words() -> String:
	var bits: PackedStringArray = []
	if _idiv != "":
		bits.append(Matchmaker.division_short(_idiv))
	for it: Array in FOCUS:
		if it[0] == _focus and (_focus != "best" or _idiv == ""):
			bits.append(I18n.t(it[1]))
	return " · ".join(bits)


func _filter() -> void:
	var w := world()
	var ev := _event()
	var divs: Array = [["", "Todas"]]
	for d: Dictionary in Promotions.divisions(w):
		divs.append([String(d["id"]), Matchmaker.division_short(String(d["id"])), Fmt.kg(float(d["limit_kg"]))])
	var kinds := FOCUS.filter(func(it: Array) -> bool: return it[0] != "local" or ev.nation != "")
	PickSheet.filters(I18n.t("Filtro"), [
		["Categoria", divs, func() -> String: return _idiv, func(k: String):
			_idiv = k
			_again()],
		["Que luta procurar", kinds, func() -> String: return _focus, func(k: String):
			_focus = k
			_again()]],
		func() -> String: return I18n.t("Ver %s") % Fmt.plural(_ideas.size(), "luta", "lutas"))


# --- À mão -----------------------------------------------------------------------------------

func _open_hand(w: GameWorld, ev: FightEvent) -> void:
	var fa := w.fighter(_a)
	var foes: Array = []
	if fa != null:
		foes = Org.suggestions(w, ev, fa, 12)
		if w.fighter(_b) == null or w.fighter(_b).division != fa.division:
			_b = foes[0].id if not foes.is_empty() else -1
			_reset_terms()
	var page := beside(_frame, 1.25)
	page.add_theme_constant_override(&"separation", UITokens.S3)
	var block := UIKit.vbox(6)
	if fa == null:
		var opts := OptionList.new()
		var divs: Array = Promotions.divisions(w).map(func(d: Dictionary) -> Array: return [String(d.id), Matchmaker.division_short(String(d.id))])
		opts.add(OptionRow.pick(I18n.t("Categoria"), divs, _div, func(k: String):
			_div = k
			_clear()))
		page.add_child(opts)
		var note := _division_note(w)
		if note != "":
			page.add_child(DuelSheet.warn(note, UIColors.ORANGE))
		block.add_child(UIKit.section_header(I18n.t("Quem entra")))
	else:
		page.add_child(_deal)
		if foes.is_empty() and not _all:
			page.add_child(DuelSheet.warn(I18n.t("Ninguém combina com %s nesta data.") % fa.short_name(), UIColors.ORANGE))
		block.add_child(UIKit.section_header(I18n.t("Contra %s") % fa.short_name(), I18n.t("Trocar %s") % fa.short_name(), _let_go))
		block.add_child(HubKit.index([ProgrammeLine.make(I18n.t("Adversários"), I18n.t("Todos da categoria") if _all else I18n.t("Os que combinam"), func():
			_all = not _all
			_query = ""
			_scope = "all"
			refresh())]))
	if fa == null or _all:
		block.add_child(Fields.search("Nome, apelido ou país", _query, _fill, func(): pass))
		block.add_child(HubKit.index([ProgrammeLine.make(I18n.t("Filtro"), _scope_name(), _filter_people)]))
	block.add_child(UIKit.gap(6))
	block.add_child(PaperSheet.of(_list))
	page.add_child(block)
	if fa != null:
		_sign()
	else:
		hide_footer()
	_fill(_query)
	_show_pair()


func _division_note(w: GameWorld) -> String:
	var booked := Org.title_booked(w, _div)
	if booked != null:
		return I18n.t("A disputa do cinturão já está marcada: %s.") % GameWorld.fight_date_text(booked.week, false)
	if int(w.champions.get(_div, -1)) < 0:
		return I18n.t("Cinturão vago: dois do top 10 podem disputar.")
	var interim := Titles.interim_of(w, _div)
	if interim != null:
		return I18n.t("%s é o interino: a próxima disputa é contra o campeão.") % interim.short_name()
	var out := Titles.champion_out(w, _div)
	if out != "":
		return I18n.t("%s. Dois dos oito primeiros podem disputar o interino.") % (out.left(1).to_upper() + out.substr(1))
	return ""


func _scope_name() -> String:
	for it: Array in SCOPE:
		if it[0] == _scope:
			return I18n.t(it[1])
	return ""


func _filter_people() -> void:
	PickSheet.filters(I18n.t("Filtro"), [["", SCOPE, func() -> String: return _scope, func(k: String):
		_scope = k
		refresh()]], func() -> String: return I18n.t("Ver %s") % Fmt.plural(_people().size(), "atleta", "atletas"))


## Quem aparece na lista: primeiro os livres, depois quem não pode, com o motivo: [[atleta, motivo], ...].
func _people() -> Array:
	var w := world()
	var ev := _event()
	var fa := w.fighter(_a)
	var out: Array = []
	var pool: Array = Org.roster(w, _div)
	if fa != null:
		pool = pool.filter(func(o: Fighter) -> bool: return o.id != fa.id) if _all else Org.suggestions(w, ev, fa, 12)
	if _scope == "idle":
		pool.sort_custom(func(x: Fighter, y: Fighter) -> bool: return x.last_fight_week < y.last_fight_week)
	var busy: Array = []
	for f: Fighter in pool:
		var why := _status(w, ev, f) if fa == null else Org.selection_reason(w, ev, fa, f)
		if _matches(w, ev, f, why):
			(out if why == "" else busy).append([f, why])
	return out + busy


func _fill(query: String) -> void:
	_query = query
	UIKit.clear(_list)
	var w := world()
	var people := _people()
	if people.is_empty():
		_list.add_child(PaperRow.nobody(I18n.t("Nenhum lutador encontrado")))
		return
	UIKit.fill_rows(_list, people.size(), func(i: int) -> Control: return _row(w, people[i][0], people[i][1]), 12)


func _row(w: GameWorld, f: Fighter, why: String) -> PaperRow:
	var row := PaperRow.of(w, f, _choose.bind(f, why))
	var place := w.rank_of(f)
	row.set_meta(&"id", f.id)
	row.lead = "C" if place == 0 else (str(place) if place > 0 else "")
	row.side = f.record_text()
	row.chosen = f.id == _b
	var now := MatchIdeas.moment(w, f)
	row.under = why if why != "" else (String(now[0]) if String(now[0]) != "" else _last_fight(w, f))
	if _a >= 0 and why == "":
		var fa := w.fighter(_a)
		var story := _story(MatchIdeas.rate(w, _event(), fa, f), f, false)
		if story != "":
			row.under = story
	if _scope == "idle" and why == "":
		row.under = I18n.t("%d semanas sem lutar") % (w.week - f.last_fight_week) if f.last_fight_week > -900 else I18n.t("Ainda não lutou aqui")
	if why != "":
		row.modulate.a = 0.5
	return row


## Quem não pode lutar nesta data abre a ficha, que diz quando volta.
func _choose(f: Fighter, why: String) -> void:
	if why != "":
		UIManager.toast(why, UIColors.RED)
		UIManager.push("fighter", {"id": f.id})
		return
	if _a < 0:
		_a = f.id
		_b = -1
		_clear()
		return
	_b = f.id
	_reset_terms()
	_show_pair()
	if look == null:
		scroll_to_top()


func _matches(w: GameWorld, ev: FightEvent, f: Fighter, why: String) -> bool:
	if _scope != "all" and (why != "" or not MatchIdeas.fits(w, ev, f, _scope)):
		return false
	if _query.strip_edges() == "":
		return true
	var terms := Sections.search_key(" ".join([f.display_name(), f.nickname, f.nation, DataDB.nation_name(f.nation)]))
	for word: String in Sections.search_key(_query).split(" ", false):
		if word not in terms:
			return false
	return true


func _status(w: GameWorld, ev: FightEvent, f: Fighter) -> String:
	var b := w.bout(f.bout_id)
	if b != null and b.status == "marcada":
		var e2 := w.event(b.event_id)
		return I18n.t("Luta marcada: %s") % (GameWorld.fight_date_text(e2.week, false) if e2 != null else I18n.t("outra noite"))
	if not f.injury.is_empty():
		return I18n.t("Lesão · %d sem.") % int(f.injury.get("weeks", 1))
	if f.suspension > ev.week - w.week:
		return I18n.t("Suspenso pelo médico")
	if not Matchmaker.ready_to_book(w, f, ev.week - w.week):
		return I18n.t("Descansa até depois dessa data")
	return ""


func _last_fight(w: GameWorld, f: Fighter) -> String:
	var h := PastFights.last(w, f)
	if h.is_empty():
		return I18n.t("Ainda não lutou aqui")
	var say: String = {"V": "Venceu %s", "D": "Perdeu %s", "E": "Empatou %s"}.get(String(h.get("res", "")), "%s")
	return I18n.t(say) % I18n.t(w.weeks_from_now(int(h.get("week", w.week))))


# --- O cartaz e as condições -------------------------------------------------------------------

## O que a casa ofereceria a essa dupla: cinturão quando cabe, e a principal se ela ainda não tem dono.
func _reset_terms() -> void:
	var w := world()
	var ev := _event()
	var fa := w.fighter(_a)
	var fb := w.fighter(_b)
	_mult = 0
	_stake = ""
	_main = not _belt_on_top(w, ev) and not Org.has_main(w, ev)
	if fa == null or fb == null:
		return
	if Org.title_reason(w, fa, fb) == "":
		if w.rank_of(fa) == 0 or w.rank_of(fb) == 0 or int(w.champions.get(fa.division, -1)) < 0:
			_stake = "title"
	elif Titles.interim_reason(w, fa, fb) == "":
		_stake = "interim"


func _belt_on_top(w: GameWorld, ev: FightEvent) -> bool:
	return Calendar.ufc_calendar(w) and Card.has_belt(w, ev)


func _stakes(w: GameWorld, fa: Fighter, fb: Fighter) -> Array:
	var out: Array = [["", I18n.t("Luta normal")]]
	if Org.title_reason(w, fa, fb) == "":
		out.append(["title", I18n.t("Unificação") if Titles.interim_of(w, fa.division) != null and int(w.champions.get(fa.division, -1)) >= 0 else I18n.t("Cinturão")])
	elif Titles.interim_reason(w, fa, fb) == "":
		out.append(["interim", I18n.t("Cinturão interino")])
	# Colegas de academia só se enfrentam por cinturão.
	if Matchmaker.teammates(fa, fb) and out.size() > 1:
		return [out[1]]
	# 3.31: o presidente do UFC pode pôr o BMF em jogo.
	if out.size() == 1 and Bmf.reason(w, fa, fb) == "":
		out.append(["bmf", I18n.t("Cinturão BMF")])
	return out


## Trocar a dupla reimprime o cartaz e as condições, e a lista marca quem está nele. Nada mais se mexe.
func _show_pair() -> void:
	var w := world()
	var ev := _event()
	_print()
	for i in _list.get_child_count():
		var row := _list.get_child(i) as TapedButton
		if row != null:
			row.chosen = _ideas[i].a.id == _a and _ideas[i].b.id == _b if row is CardBill.Row else int(row.get_meta(&"id", -2)) == _b
	UIKit.clear(_deal)
	var fa := w.fighter(_a)
	var fb := w.fighter(_b)
	if fa == null or fb == null:
		if _go != null:
			_go.disabled = true
		return
	var opts := OptionList.new()
	var stakes := _stakes(w, fa, fb)
	if stakes.size() > 1:
		opts.add(OptionRow.pick(I18n.t("Em jogo"), stakes, _stake, func(k: String):
			_stake = k
			_print()
			_count()))
	if not _belt_on_top(w, ev) and _stake not in ["title", "interim"]:
		var place := Card.slot_guess(w, ev, fa, fb, false)
		opts.add(OptionRow.pick(I18n.t("Lugar no card"), [[true, I18n.t("Luta principal")], [false, I18n.t(Card.slot_name("co" if place == "principal" else place))]], _main, func(on: bool):
			_main = on
			_print()
			_count()))
	var steps: Array = []
	for i in Org.PURSE_STEPS.size():
		steps.append([i, I18n.t(Org.PURSE_NAMES[i])])
	opts.add(OptionRow.pick(I18n.t("Bolsa"), steps, _mult, func(i: int):
		_mult = i
		_count()))
	_deal.add_child(opts)
	_bill = UIKit.vbox(UITokens.S2)
	_deal.add_child(_bill)
	_count()


func _print() -> void:
	UIKit.clear(_frame)
	var w := world()
	var ev := _event()
	var fa := w.fighter(_a)
	var fb := w.fighter(_b)
	var seats := [I18n.t("Quem entra?") if fa == null else "", I18n.t("Contra quem?")] if fb == null else []
	var p := FightPoster.of_pair(w, fa, fb, RealOrgs.title_of(w, ev, false).get_slice(" · ", 0), _tagline(w, ev, fa, fb), OrgLook.of_event(w, ev), false, seats)
	p.date = GameWorld.fight_date_text(ev.week, false, ev.weekday())
	p.place = ev.city
	HubKit.sized(p, true)
	if UILayout.side_by_side():
		p.custom_minimum_size.y = clampf(HubKit.free_height(true) - 12.0, 240.0, 780.0)
	elif fa == null:
		# Ainda sem ninguém, o cartaz não empurra a lista para fora da tela.
		p.custom_minimum_size.y = 340.0
	_frame.add_child(p.meet())


## O pé do cartaz: o que está em jogo ou, sem cinturão, o que vende a luta.
func _tagline(w: GameWorld, ev: FightEvent, fa: Fighter, fb: Fighter) -> String:
	var where := Matchmaker.division_short(fa.division if fa != null else _div)
	if fa == null or fb == null:
		return where
	var words: String = {"title": I18n.t("Cinturão"), "interim": I18n.t("Cinturão interino"), "bmf": I18n.t("Cinturão BMF")}.get(_stake, "")
	if words == "":
		words = _story(MatchIdeas.rate(w, ev, fa, fb, false), fa, false)
	return " · ".join([words, where].filter(func(t: String) -> bool: return t != ""))


## O que pesa na decisão, o que a oferta custa e a chance de as equipes aceitarem.
func _count() -> void:
	UIKit.clear(_bill)
	var w := world()
	var ev := _event()
	var fa := w.fighter(_a)
	var fb := w.fighter(_b)
	var why := _block(w, ev, fa, fb)
	if _go != null:
		_go.disabled = why != ""
	var mult: float = Org.PURSE_STEPS[_mult]
	var belt := _stake in ["title", "interim"]
	var rate := MatchIdeas.rate(w, ev, fa, fb, _stake == "title")
	if why != "":
		_bill.add_child(DuelSheet.warn(why, UIColors.RED))
	else:
		for tag: Array in rate.tags:
			if String(tag[1]) == MatchIdeas.RISK:
				_bill.add_child(DuelSheet.warn(I18n.t(String(tag[0]))))
	if Matchmaker.teammates(fa, fb):
		_bill.add_child(DuelSheet.warn(I18n.t("Os dois treinam na mesma academia: dê pelo menos 8 semanas de preparação.")))
	if _stake == "interim":
		var out := Titles.champion_out(w, fa.division)
		_bill.add_child(UIKit.label(I18n.t("%s. Quem vencer enfrenta o campeão na volta.") % (out.left(1).to_upper() + out.substr(1)), "Small", true))
	var facts: Array = []
	if belt:
		facts.append([I18n.t("Lugar no card"), I18n.t("Card principal") if _belt_on_top(w, ev) else I18n.t("Luta principal")])
	facts.append([I18n.t("Preparação"), Fmt.plural(maxi(0, ev.week - w.week), "semana", "semanas")])
	for f: Fighter in [fa, fb]:
		var purse := Org.table_purse(w, f, _stake == "title")
		var k := mult * (Titles.PURSE_K if _stake == "interim" else 1.0)
		facts.append([I18n.t("Bolsa de %s") % f.short_name(), "%s + %s" % [Fmt.money(snappedf(float(purse.show) * k, 500.0)), Fmt.money(snappedf(float(purse.win) * k, 500.0))]])
	var chance := _chance(w, ev, fa, fb, belt, mult)
	facts.append([I18n.t("Chance de aceitarem"), I18n.t(Signing.chance_label(chance)), UIColors.GREEN if chance >= 0.5 else UIColors.ORANGE])
	_bill.add_child(DuelSheet.facts(facts))
	_bill.add_child(HubKit.index([
		DuelSheet.hype_line(Hype.pair(w, fa, fb, _stake == "title", _stake == "interim", ev.nation)),
		ProgrammeLine.make(I18n.t("Previsão"), _forecast(rate, fa, fb), DuelSheet.compare.bind(w, fa, fb))]))


## Quem entra como favorito, pelo nível dos dois.
static func _forecast(rate: Dictionary, fa: Fighter, fb: Fighter) -> String:
	if rate.bal >= 0.75:
		return I18n.t("Parelha")
	var fav := fa if rate.p >= 0.5 else fb
	return (I18n.t("%s favorita") if fav.is_female() else I18n.t("%s favorito")) % fav.short_name()


static func _chance(w: GameWorld, ev: FightEvent, fa: Fighter, fb: Fighter, belt: bool, mult: float) -> float:
	return float(Org.acceptance(w, ev, fa, fb, belt, mult)[0]) * float(Org.acceptance(w, ev, fb, fa, belt, mult)[0])


func _block(w: GameWorld, ev: FightEvent, fa: Fighter, fb: Fighter) -> String:
	var why := Org.selection_reason(w, ev, fa, fb)
	if why == "":
		why = Org.offer_block(w, ev, fa, fb, _stake == "title", _main and _stake not in ["title", "interim"] and not _belt_on_top(w, ev), Org.PURSE_STEPS[_mult], _stake == "interim")
	if why == "" and _stake == "bmf":
		why = Bmf.reason(w, fa, fb)
	return why


func _sign() -> void:
	DuelSheet.answers(footer(), [[I18n.t("Oferecer a luta"), "PrimaryButton", _offer]])
	_go = footer().find_children("*", "Button", true, false).back()


func _offer() -> void:
	var w := world()
	var ev := _event()
	var fa := w.fighter(_a)
	var fb := w.fighter(_b)
	if _block(w, ev, fa, fb) != "":
		_count()
		return
	var belt := _stake in ["title", "interim"]
	var r := Org.offer_bout(w, ev, fa, fb, _stake == "title", _main and not belt and not _belt_on_top(w, ev), Org.PURSE_STEPS[_mult], _stake == "interim")
	if bool(r.ok):
		if _stake == "bmf" and w.bout(int(r.get("bout", -1))) != null:
			Bmf.mark(w, w.bout(int(r.bout)))
		GameManager.save_now()
		Sfx.play("sign", -4.0)
		UIManager.toast(String(r.text), UIColors.GREEN)
		UIManager.back()
		return
	GameManager.save_now()
	UIManager.toast(String(r.text), UIColors.RED)
	_count()
