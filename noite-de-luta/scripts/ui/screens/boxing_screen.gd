extends BaseScreen
## Boxe, fora da carreira de MMA (que pode continuar carregada): a luta rápida, o torneio, o ranking e a carreira de quem
## cuida de boxeadores. Cada página abre pelo cartaz da luta; o que se ajusta vem em linhas e o resto fica em folhas.
const Gym := preload("res://scripts/systems/boxing_gym.gd")
const Talk := preload("res://scripts/systems/boxing_press.gd")
const Camp := preload("res://scripts/systems/boxing_camp.gd")
const Weeks := preload("res://scripts/systems/boxing_weeks.gd")
const WeightGraph := preload("res://scripts/ui/components/boxing_weight_graph.gd")
const Bracket := preload("res://scripts/ui/components/bracket_view.gd")
const CupSheet := preload("res://scripts/ui/boxing/box_bracket.gd")
const Calendar := preload("res://scripts/ui/boxing/box_calendar.gd")
const League = preload("res://scripts/systems/boxing_world.gd")
## As duas carreiras compridas (boxeador e empresário) têm tela própria; a porta delas mora na aba Carreira.
const Doors := preload("res://scripts/ui/boxing/life/doors.gd")
## As cores do canto durante a luta. O detalhe é papel: cor cheia fica para o que quer dizer alguma coisa.
const GOLD := Color("#E0D8C6")
const RED := Color("#FF5260")
const BLUE := Color("#78ABFF")
const MUTED := Color("#AEB7C6")
const METHOD := {"KO":"Nocaute", "TKO":"Nocaute técnico", "DD":"Decisão dividida", "DU":"Decisão unânime", "DM":"Decisão majoritária", "EMP":"Empate"}
const TABS := [["quick", "Luta rápida"], ["career", "Carreira"], ["cup", "Torneio"], ["ranking", "Ranking"]]
## As páginas que abrem de dentro da carreira: têm nome próprio e a volta leva para ela.
const INNER := {"gym": "Academia", "market": "Recrutar", "plan": "Acerto da luta", "tv": "CagePulse TV"}
const DEALS := [["garantia", "Fixa"], ["vitoria", "Bônus"], ["tv", "TV"]]

var league := League.new()
var doors := Doors.new()
var tab := "quick"
var group := 2
var pick := 10
var opp := 0
var focus := "manoplas"
var camp := "normal"
var contract := "garantia"
var chosen := 0
var opponent := 1
var distance := 6
var prep := {}
var cup := {}
var _member := 0
var _preparing := 0
var _prepared_cycle := -1
var _camp_owner := 0
var _week := 0
var _first := true
## Ranking: a categoria, o peso por peso ou os maiores reinados.
var _rank_page := "peso"
var _women := false
## A luta rápida vale cinturão.
var _stakes := false
var _cup_size := 8
var _cup_rounds := 6
var _dirty := false
var _new_seed := 0
var _write_path := League.PATH
var _backup_warning := false
## As peças da página que mudam sem refazer a tela.
var _poster: MatchPoster
var _corners: Array[OptionRow] = []
var _offers: Array[PaperRow] = []
var _bag: OptionRow
var _lines := {}
var _warned: Label
## O que uma folha aberta reimprime quando um ajuste muda.
var _reprint := Callable()


func setup(p: Dictionary) -> void:
	super.setup(p)
	show_nav = false
	max_content_width = 1700.0
	scroll().follow_focus = true
	intro_enabled = false
	_write_path = p.get("path", League.PATH)
	_new_seed = int(p.get("seed", int(Time.get_unix_time_from_system()) % 2147483647))
	if league.restore(_write_path):
		group = league.div_of(league.player)
		tab = "camp"
		_backup_warning = league.loaded_backup
	else:
		league.generate(_new_seed)
		_backup_warning = FileAccess.file_exists(_write_path)
	doors.files.merge(p.get("lives", {}), true)
	if doors.any():
		tab = "roles"


func on_show() -> void:
	doors.forget()
	if not _first and tab == "camp":
		opp = 0
	_first = false
	refresh()
	if _backup_warning:
		_backup_warning = false
		UIManager.toast("Cópia de segurança recuperada." if league.player else "O arquivo do boxe não pôde ser aberto.")


func _navigate(to: String) -> void:
	tab = "roles" if to == "career" else to
	if tab in ["camp", "ranking"] and league.player:
		group = league.div_of(league.player)
	scroll().scroll_vertical = 0
	refresh()


func _save() -> bool:
	_dirty = not league.save(_write_path)
	if _dirty:
		UIManager.info("Falha ao salvar", "Libere espaço e salve de novo antes de sair do boxe.")
	return not _dirty


func _exit_boxing() -> void:
	if _dirty and not _save():
		return
	UIManager.back()


func editor_back() -> bool:
	if INNER.has(tab):
		_navigate("gym" if tab == "market" else "camp")
		return true
	if _dirty:
		_exit_boxing()
		return true
	if tab in ["camp", "choose"]:
		_navigate("career")
		return true
	return false


func refresh() -> void:
	screen_title = I18n.t(String(INNER.get(tab, "Boxe")))
	UIManager.refresh_chrome()
	_poster = null
	_lines = {}
	var c := reset()
	if not INNER.has(tab):
		sections(TABS.map(func(it: Array) -> Array: return [it[0], I18n.t(String(it[1]))]), "career" if tab in ["roles", "camp", "choose"] else tab, _navigate)
	if _dirty:
		c.add_child(ProgrammeLine.say(I18n.t("O boxe não foi salvo"), I18n.t("Salvar de novo"), func():
			if _save():
				refresh(), "", UIColors.RED))
	match tab:
		"quick": _exhibition(c)
		"cup": _cup_page(c)
		"ranking": _rankings(c)
		"roles": doors.page(c, _quick_line())
		"choose": _choose(c)
		"camp": _camp(c)
		"gym": _gym(c)
		"market": _market(c)
		"plan": _planner(c)
		"tv": _tv(c)


# --- Peças que a luta também usa ---------------------------------------------------------------

static func wide() -> bool:
	return UILayout.viewport.x >= 1240 and UILayout.viewport.x > UILayout.viewport.y


static func columns(host: VBoxContainer, ratio := 0.9) -> Array:
	if not wide():
		return [host,host]
	var boxes := []
	var row := UIKit.hbox(26)
	host.add_child(row)
	for side in 2:
		var col := UIKit.vbox(7)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		col.size_flags_stretch_ratio = ratio if side == 0 else 1.0
		row.add_child(col)
		boxes.append(col)
	return boxes


## O alto da luta: a volta e o que está em jogo.
static func heading(c: VBoxContainer, back: Callable, caption: String, gear: Callable = Callable()) -> void:
	var h := UIKit.hbox(12)
	h.add_child(UIKit.icon_button("back", back, "Voltar"))
	var title := PosterLabel.make(I18n.t(caption), 38, UIColors.TEXT, 92.0)
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(title)
	if gear.is_valid():
		h.add_child(UIKit.icon_button("gear", gear, "Opções do boxe"))
	c.add_child(h)


static func _text(value: String, kind := "Small", tint := Color.WHITE, alignment := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var tag := UIKit.fit_font(UIKit.colored(value, tint, kind), 16)
	tag.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	tag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tag.horizontal_alignment = alignment
	return tag


static func ribbon(c: VBoxContainer, left: String, right: String, tint := GOLD) -> void:
	var h := UIKit.hbox(8)
	h.add_child(_text(left, "Section", tint))
	h.add_child(_text(right, "Small", MUTED, HORIZONTAL_ALIGNMENT_RIGHT))
	c.add_child(h)


static func style(f: Fighter) -> String:
	return BoxKit.style(f)


static func stage_name(row: Dictionary) -> String:
	return BoxKit.night(row)


static func title_name(l: League, f: Fighter) -> String:
	return BoxKit.crown(l, f)


static func _face(w: GameWorld, f: Fighter, px: int) -> Portrait:
	var face := Portrait.new()
	face.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	face.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	# A mesma receita das telas de MMA: o rosto da ficha é o da coletiva e o do ringue.
	face.setup(Portraits.spec_of(w,f), px)
	return face


## O cartaz da luta no canto, antes do primeiro round.
static func faceoff(c: VBoxContainer, w: GameWorld, red: Fighter, blue: Fighter, row: Dictionary) -> void:
	var p := BoxKit.duel(w, red, blue, Callable(), 0.34, false, 0.72)
	BoxKit.dress(p, row)
	c.add_child(p)


static func cash(value: int) -> String:
	return BoxKit.cash(value)


static func _note(c: VBoxContainer, label: String, tint := MUTED) -> void:
	c.add_child(UIKit.colored(label,tint,"Small",true))


func _print_head(words: String) -> Control:
	return UIKit.margin(PosterLabel.make(words, 27, UIColors.L_RED, 96.0), 0, 0, 0, 6)


func _weight_row(go: Callable) -> OptionRow:
	return OptionRow.go(I18n.t("Peso"), go, "", BoxKit.weight(group))


func _all_weights() -> void:
	var items := league.divisions_by_weight().map(func(d: int) -> Array:
		var top := float(League.DIVISIONS[d][2])
		return [str(d), String(League.DIVISIONS[d][1]), BoxKit.kg(top) if top > 0.0 else ""])
	PickSheet.open("Peso", items, str(group), func(key: String):
		group = int(key)
		chosen = 0
		opponent = 1
		refresh())


# --- Luta rápida ---------------------------------------------------------------------------------

func _exhibition(c: VBoxContainer) -> void:
	var list: Array = league.ladder[group]
	chosen = clampi(chosen, 0, list.size() - 1)
	if opponent == chosen or opponent >= list.size():
		opponent = 1 if chosen == 0 else 0
	_poster = BoxKit.duel(league.w, league.w.fighter(list[chosen]), league.w.fighter(list[opponent]), _swap, 0.50)
	_poster.mine = 0
	var rows := OptionList.new()
	rows.add(_weight_row(_all_weights))
	_corners.clear()
	for i in 2:
		_corners.append(rows.add(OptionRow.pick(I18n.t("Vermelho" if i == 0 else "Azul"), [], 0, _seat.bind(i))))
	_deal_corners()
	var lengths := [4, 6, 8, 10] if league.w.fighter(list[chosen]).is_female() else [4, 6, 8, 10, 12]
	if not lengths.has(distance):
		distance = 10
	rows.add(OptionRow.pick(I18n.t("Rounds"), lengths.map(func(n: int) -> Array: return [n, str(n)]), distance, func(n: int):
		distance = n
		_print()))
	# Noite de título de mentira: ringue vestido, locutor anunciando o cinturão e a entrega no fim. Nada muda na carreira.
	rows.add(OptionRow.pick(I18n.t("Vale"), [[false, I18n.t("Amistoso")], [true, I18n.t("Cinturão")]], _stakes, func(on: bool):
		_stakes = on
		_print()))
	HubKit.arrange(c, [[HubKit.LOOK, _poster], [HubKit.ACT, rows], [HubKit.ACT, HubKit.index([
		ProgrammeLine.make(I18n.t("Comparar"), I18n.t("Atributos"), func():
			var two := _pair()
			BoxKit.compare(two[0], two[1])),
		ProgrammeLine.make(I18n.t("Sortear os dois"), "", _shuffle)])]])
	_print()
	DuelSheet.answers(footer(), [[I18n.t("Lutar"), "PrimaryButton", _exhibit]])
	(footer().find_children("*", "Button", true, false)[0] as Button).name = "PCDefault"


func _pair() -> Array[Fighter]:
	var list: Array = league.ladder[group]
	return [league.w.fighter(list[chosen]), league.w.fighter(list[opponent])]


## Cada linha oferece todo mundo da categoria, menos quem está no outro canto.
func _deal_corners() -> void:
	var list: Array = league.ladder[group]
	for i in 2:
		var other: int = opponent if i == 0 else chosen
		var people := []
		for ix in list.size():
			if ix != other:
				people.append([ix, league.w.fighter(list[ix]).short_name()])
		_corners[i].values = people
		_corners[i].set_value(chosen if i == 0 else opponent)


func _seat(ix: int, side: int) -> void:
	if side == 0:
		chosen = ix
	else:
		opponent = ix
	_deal_corners()
	var two := _pair()
	_poster.seat(side, league.w, two[side])
	_print()


func _shuffle() -> void:
	var n: int = (league.ladder[group] as Array).size()
	chosen = randi() % n
	opponent = posmod(chosen + 1 + randi() % (n - 1), n)
	_deal_corners()
	var two := _pair()
	for i in 2:
		_poster.seat(i, league.w, two[i])
	_print()


## Reimprime só o que está escrito no cartaz.
func _print() -> void:
	if is_instance_valid(_poster):
		_poster.set_night(BoxKit.look(), I18n.t("Cinturão") if _stakes else I18n.t("Noite de boxe"), "", "", BoxKit.foot(group, distance))


func _exhibit() -> void:
	var two := _pair()
	var row := league.quote(two[0].id, two[1].id)
	row.rounds = distance
	row.title = _stakes
	row.stage = "title" if _stakes else "ranked"
	_live(_loose(row, two), "friendly")


## Uma luta que não conta para a carreira leva cópias dos dois.
func _loose(row: Dictionary, two: Array[Fighter]) -> Dictionary:
	row.belts = []
	row.unify = false
	row.seed = randi()
	row.red = two[0].to_dict()
	row.blue = two[1].to_dict()
	row.plans = []
	row.week = league.w.week
	return row


## A lista da categoria, para pôr alguém direto no canto.
func _swap(side: int) -> void:
	var v := UIKit.vbox(0)
	v.add_child(_print_head(I18n.t("Canto vermelho") if side == 0 else I18n.t("Canto azul")))
	var list: Array = league.ladder[group]
	for ix in list.size():
		if ix == (opponent if side == 0 else chosen):
			continue
		var f := league.w.fighter(list[ix])
		var row := _boxer(f, func():
			UIManager.close_modal()
			_seat(ix, side))
		row.chosen = ix == (chosen if side == 0 else opponent)
		v.add_child(row)
	var sheet := PaperSheet.of(v)
	sheet.custom_minimum_size.x = 560
	UIManager.show_modal(sheet, true)


## Um boxeador na folha: o lugar dele, o estilo e o cartel.
func _boxer(f: Fighter, go: Callable) -> PaperRow:
	var r := PaperRow.of(league.w, f, go)
	r.lead = BoxKit.place(league, f.id)
	r.under = "%s · %s" % [BoxKit.style(f), f.record_text()]
	r.side = "%d KO" % int(f.record.ko_w)
	r.mine = league.player != 0 and f.id == league.player
	var held := league.belts_of(f.id)
	if not held.is_empty():
		r.under = "%s · %s" % [League.belt_names(held), f.record_text()]
		r.loud = true
	return r


# --- Começo da carreira --------------------------------------------------------------------------

## A carreira rápida: um boxeador que já está no ranking, direto nas propostas.
func _quick_line() -> ProgrammeLine:
	var me := league.w.fighter(league.player) if league.player else null
	var now := "%s, %s" % [me.short_name(), BoxKit.rank_line(league, me)] if me != null else I18n.t("Boxeador do ranking")
	return ProgrammeLine.make(I18n.t("Carreira rápida"), now, _navigate.bind("camp" if me != null else "choose"))


func _choose(c: VBoxContainer) -> void:
	var list: Array = league.ladder[group]
	pick = clampi(pick, 0, list.size() - 1)
	var f := league.w.fighter(list[pick])
	var page := beside(BoxKit.solo(league, f, BoxKit.rank_line(league, f), BoxKit.style(f), 0.40), 1.0)
	page.add_theme_constant_override(&"separation", 18)
	var rows := OptionList.new()
	rows.add(_weight_row(_all_weights))
	rows.add(OptionRow.pick(I18n.t("Categorias"), [[false, str(League.COMPACT)], [true, str(League.DIVISIONS.size())]], league.ladder.size() > League.COMPACT, func(_on: bool): _expand_circuit()))
	rows.add(OptionRow.go(I18n.t("Aparência"), _tailor.bind(f), "", I18n.t("Editar")))
	rows.add(OptionRow.go(I18n.t("Importar carreira"), _file.bind(true), "", ".cpb"))
	page.add_child(rows)
	var v := UIKit.vbox(0)
	for ix: int in [10, 11, 12, 13, 7, 4, 1, 0, 2, 3, 5, 6, 8, 9]:
		var row := _boxer(league.w.fighter(list[ix]), func():
			pick = ix
			refresh())
		row.chosen = ix == pick
		v.add_child(row)
	page.add_child(PaperSheet.of(v))
	DuelSheet.answers(footer(), [[I18n.t("Começar com %s") % f.short_name(), "PrimaryButton", _start.bind(f.id)]])


func _start(id: int) -> void:
	league.choose(id)
	if league.player == 0:
		return
	_save()
	_navigate("camp")


## Antes da carreira dá para ir e voltar entre 8 e 21 categorias; dentro dela, só ampliar.
func _expand_circuit() -> void:
	if league.player == 0 and league.ladder.size() > League.COMPACT:
		league.generate(_new_seed)
		group = mini(group, League.COMPACT - 1)
		pick = 10
		refresh()
		return
	if not league.expand():
		UIManager.toast("Conclua a luta marcada antes de ampliar o circuito.")
		return
	if league.player:
		_save()
	refresh()


func _tailor(f: Fighter) -> void:
	if not league.pending.is_empty() or (league.player and not league.gym.holds(f.id)):
		return
	UIManager.close_all_modals()
	var copy := Fighter.from_dict(f.to_dict().duplicate(true))
	# A cópia contém a aparência completa. O retorno usa a identidade do
	# atleta, nunca a posição no ranking ou o mundo de MMA carregado.
	var limit := float(League.DIVISIONS[league.div_of(f.id)][2])
	UIManager.push("look",{"id":f.id,"desk":league.w,"sample":copy,"view":"3d","tab":"corpo",
		"weight_limit":limit,"measured":league.player != 0,"accept":_apply_tailor.bind(f.id)})


func _apply_tailor(sample: Fighter, id: int) -> void:
	var f := league.w.fighter(id)
	if f == null or sample.id != id or not league.pending.is_empty() or (league.player and not league.gym.holds(id)):
		return
	if not league.player:
		f.height_cm = clampi(sample.height_cm,145,215)
		f.reach_cm = clampi(sample.reach_cm,f.height_cm-15,f.height_cm+25)
		var limit := float(League.DIVISIONS[league.div_of(id)][2])
		f.natural_kg = clampf(sample.natural_kg,limit,limit * 1.1) if limit else clampf(sample.natural_kg,90.73,160.0)
	var controls := sample.look.duplicate(true)
	for key: String in ["bx_div","bx_style","bx_since"]:
		if f.look.has(key):
			controls[key] = f.look[key]
	f.look = controls
	f.look0 = sample.look0.duplicate(true)
	VisualIdentity.sync(f)
	if league.player:
		_save()


# --- A carreira ----------------------------------------------------------------------------------

func _camp(c: VBoxContainer) -> void:
	var me := league.w.fighter(league.player)
	group = league.div_of(me.id)
	if not league.pending.is_empty():
		_signed(c, me)
		return
	var choices := league.options()
	if choices.is_empty():
		_called_away(c)
		return
	if not choices.has(opp):
		opp = choices[0]
	_poster = BoxKit.duel(league.w, me, league.w.fighter(opp), _look_at, 0.42)
	_poster.mine = 0
	var v := UIKit.vbox(0)
	v.add_child(_print_head(I18n.t("Propostas")))
	_offers.clear()
	for id: int in choices:
		var row := _offer(me, id)
		row.chosen = id == opp
		_offers.append(row)
		v.add_child(row)
	var facts := []
	var last := _last_line()
	if last != "":
		facts.append([I18n.t("Última luta"), last])
	facts.append([I18n.t("Caminho"), _path_label(group, me.id)])
	facts.append_array(_belt_duties(me))
	var tired := league.carried_load()
	if tired > 0:
		facts.append([I18n.t("Carga da última luta"), I18n.t("%d de 7") % tired, UIColors.ORANGE if tired >= 4 else Color(0, 0, 0, 0)])
	HubKit.arrange(c, [[HubKit.LOOK, _poster], [HubKit.ACT, PaperSheet.of(v)], [HubKit.ACT, DuelSheet.facts(facts)], [HubKit.ACT, _index(me)]])
	_answer_offer()


func _index(me: Fighter) -> Control:
	var tapes := league.journal.size() + league.archive.size()
	return HubKit.index([
		ProgrammeLine.make(me.short_name(), BoxKit.rank_line(league, me), _bio.bind(me)),
		ProgrammeLine.make(I18n.t("Academia"), I18n.t("%d de %d") % [league.gym.team().size(), Gym.CAP], _navigate.bind("gym")),
		ProgrammeLine.make(I18n.t("Cinturões"), league.w.fighter(league.crowns[group]).short_name(), _division_story.bind(group)),
		ProgrammeLine.make(I18n.t("Caixa"), BoxKit.cash(league.balance), _ledger),
		ProgrammeLine.make(I18n.t("CagePulse TV"), Fmt.plural(tapes, "luta", "lutas") if tapes > 0 else "", _navigate.bind("tv")) if tapes > 0 else null,
		ProgrammeLine.make(I18n.t("Opções do boxe"), "", _options)].filter(func(n: Variant) -> bool: return n != null))


func _offer(me: Fighter, id: int) -> PaperRow:
	var f := league.w.fighter(id)
	var row := league.quote(me.id, id)
	var why := _stakes_of(me, f, row)
	var r := PaperRow.of(league.w, f, _take.bind(id))
	r.lead = BoxKit.place(league, id)
	r.under = "%s · %s" % [why if why != "" else BoxKit.style(f), f.record_text()]
	r.loud = why != ""
	r.side = Fmt.money(row.gross)
	r.low = I18n.t("%d rounds") % row.rounds
	return r


## O que a luta contra `f` vale, quando vale alguma coisa além do ranking.
func _stakes_of(me: Fighter, f: Fighter, row: Dictionary) -> String:
	# Para o campeão unificado, o que importa na proposta é de qual entidade o rival é desafiante.
	var held := league.belts_of(me.id)
	if held.size() >= 2:
		for k: int in held:
			if k > 0 and league.belt_challenger(group, k) == f.id:
				return I18n.t("Desafiante da %s") % League.BODIES[k][0]
	if row.get("stage", "ranked") != "ranked" or not (row.get("belts", []) as Array).is_empty():
		return BoxKit.stage(row)
	return I18n.t("Desafiante oficial") if league.reigns[group].challenger == f.id else ""


func _take(id: int) -> void:
	if opp == id:
		return
	opp = id
	var at := league.options().find(id)
	for i in _offers.size():
		_offers[i].chosen = i == at
	_poster.seat(1, league.w, league.w.fighter(id))
	_answer_offer()


func _answer_offer() -> void:
	var me := league.w.fighter(league.player)
	var row := league.quote(me.id, opp)
	BoxKit.dress(_poster, row)
	var stake: Array = row.get("belts", [])
	var words := "Negociar"
	if bool(row.get("unify", false)):
		words = "Unificar"
	elif league.rank_of(me.id) == 0 or (not league.belts_of(me.id).is_empty() and league.belts_of(opp).is_empty()):
		words = "Defender"
	elif row.title or not stake.is_empty():
		words = "Disputar o cinturão"
	UIKit.clear(footer())
	DuelSheet.answers(footer(), [[I18n.t("Observar"), "GhostButton", _scout], [I18n.t(words), "PrimaryButton", _training]])


## Tocar num lado do cartaz abre a ficha de quem está nele.
func _look_at(side: int) -> void:
	_bio(_poster.a if side == 0 else _poster.b)


## As entidades cobram do campeão unificado: cada uma tem um desafiante e um prazo em lutas.
func _belt_duties(me: Fighter) -> Array:
	var out := []
	if not league.journal.is_empty():
		for k: int in (league.journal[0] as Dictionary).get("stripped", []):
			if int(league.belts[group][k]) != me.id:
				out.append([I18n.t("A %s tirou o seu cinturão") % League.BODIES[k][0], I18n.t("Agora é de %s") % league.w.fighter(int(league.belts[group][k])).short_name(), UIColors.RED])
	var held := league.belts_of(me.id)
	if held.size() < 2:
		return out
	for k: int in held:
		var left := league.belt_deadline(group, k)
		var due := league.belt_challenger(group, k) if k > 0 else 0
		if left >= 0 and due != 0:
			out.append([I18n.t("Para manter o da %s") % League.BODIES[k][0], I18n.t("%s em até %s") % [league.w.fighter(due).short_name(), Fmt.plural(left, "luta", "lutas")], UIColors.RED if left <= 1 else Color(0, 0, 0, 0)])
	return out


## A última luta dele, numa linha: "Venceu Clarke, KO R3". Sem luta ainda, vazio.
func _last_line() -> String:
	for row: Dictionary in league.journal:
		if int(row.a) != league.player:
			continue
		var n := int(row.result.winner)
		var words := I18n.t("Empate com %s")
		if n >= 0:
			words = I18n.t("Venceu %s") if n == 0 else I18n.t("Perdeu para %s")
		return "%s, %s R%d" % [words % String(row.blue.last), row.result.method, int(row.result.round)]
	return ""


## Outro atleta da casa tem disputa obrigatória: a noite é dele.
func _called_away(c: VBoxContainer) -> void:
	var duty := league.gym.priority(league)
	var f := league.w.fighter(duty if duty else league.player)
	var poster := BoxKit.solo(league, f, I18n.t("Defesa obrigatória"), BoxKit.rank_line(league, f))
	HubKit.arrange(c, [[HubKit.LOOK, poster], [HubKit.ACT, UIKit.label(I18n.t("%s tem uma disputa obrigatória de cinturão.") % f.display_name(), "", true) if duty else null],
		[HubKit.ACT, _index(league.w.fighter(league.player))]])
	if duty:
		DuelSheet.answers(footer(), [[I18n.t("Assumir o canto"), "PrimaryButton", _corner.bind(duty)]])


# --- Luta assinada -------------------------------------------------------------------------------

func _signed(c: VBoxContainer, me: Fighter) -> void:
	var row := league.pending
	var rival := league.w.fighter(row.b)
	_poster = BoxKit.duel(league.w, me, rival, _look_at, 0.46)
	_poster.mine = 0
	BoxKit.dress(_poster, row)
	var fought: int = (row.plans as Array).size()
	var facts := [[I18n.t("Camp"), I18n.t(League.CAMPS[row.get("camp", "normal")])]]
	if row.has("prep"):
		facts.append([I18n.t("Treino"), "%s · %s" % [I18n.t(League.GYMS[row.focus]), I18n.t(Camp.DRILLS[row.prep.drill])]])
		facts.append([I18n.t("Abertura"), I18n.t(League.PLANS[row.prep.plan])])
	if fought > 0:
		facts.append([I18n.t("Parou no"), I18n.t("Round %d de %d") % [fought + 1, int(row.rounds)]])
	var lines := []
	if row.has("press"):
		lines.append(ProgrammeLine.make(I18n.t("Coletiva"), I18n.t("Rever"), _press))
	elif Talk.open(league):
		lines.append(ProgrammeLine.make(I18n.t("Coletiva"), I18n.t("Responder"), _press, UIColors.L_RED))
	if row.has("training"):
		lines.append(ProgrammeLine.make(I18n.t("Ver o camp"), BoxKit.kg(row.weigh.scale), _camp_archive.bind(row)))
	lines.append(ProgrammeLine.make(I18n.t("Comparar os dois"), "", _scout))
	HubKit.arrange(c, [[HubKit.LOOK, _poster], [HubKit.ACT, DuelSheet.facts(facts)], [HubKit.ACT, HubKit.index(lines)], [HubKit.ACT, _index(me)]])
	DuelSheet.answers(footer(), [[I18n.t("Voltar ao ringue") if fought > 0 else I18n.t("Ir ao ringue"), "PrimaryButton", _live.bind(row, "career")]])


## A coletiva da luta assinada: o rival fala, o repórter pergunta sobre a fala e o atleta responde.
func _press() -> void:
	var row := league.pending
	if row.is_empty():
		return
	var red := league.w.fighter(row.a)
	var blue := league.w.fighter(row.b)
	var said: Dictionary = Talk.talk(league) if not row.has("press") and Talk.open(league) else {}
	if said.is_empty() and not row.has("press"):
		return
	var v := UIKit.vbox(UITokens.S3)
	v.custom_minimum_size.x = 600
	v.add_child(UIKit.label(I18n.t("Coletiva"), "Title"))
	if row.has("press"):
		v.add_child(PressKit.line(league.w, blue, row.press.ol, UIColors.CORNER_BLUE))
		v.add_child(PressKit.ask(league.w, {"quem": row.press.by, "pergunta": row.press.ask}))
		v.add_child(PressKit.line(league.w, red, row.press.q, UIColors.CORNER_RED))
		v.add_child(NewsClip.of_words(league.w, red, row.press.r, "", Callable()))
		UIManager.show_modal(v, true)
		return
	v.add_child(PressKit.line(league.w, blue, said.diz, UIColors.CORNER_BLUE))
	v.add_child(PressKit.ask(league.w, said))
	for option: Dictionary in said.opts:
		v.add_child(PressKit.option(option, func():
			Talk.pick(league, option.key)
			UIManager.close_modal()
			if _save():
				refresh()))
	UIManager.show_modal(v, true)


func _camp_archive(row: Dictionary) -> void:
	var v := UIKit.vbox(UITokens.S3)
	v.custom_minimum_size.x = 600
	v.add_child(UIKit.label(I18n.t("Treino e pesagem"), "Title"))
	v.add_child(DuelSheet.facts([[I18n.t("Treino"), "%s · %s" % [I18n.t(League.GYMS[row.focus]), I18n.t(Camp.DRILLS[row.prep.drill])]],
		[I18n.t("Balança"), _scale_text(row.weigh)], [I18n.t("No ringue"), BoxKit.kg(row.weigh.night)]]))
	v.add_child(PaperSheet.of(WeightGraph.new(row.training, row.weigh)))
	v.add_child(PaperSheet.of(Calendar.make(row.training.sessions, -1)))
	UIManager.show_modal(v, true)


static func _scale_text(weigh: Dictionary) -> String:
	return BoxKit.kg(weigh.scale) if weigh.limit == 0 else I18n.t("%s de %s") % [BoxKit.kg(weigh.scale), BoxKit.kg(weigh.limit)]


# --- Acerto da luta ------------------------------------------------------------------------------

func _training() -> void:
	if not league.pending.is_empty() or opp not in league.options():
		return
	if _preparing != opp or _prepared_cycle != league.cycle or _camp_owner != league.player or not prep.has("cut"):
		_preparing = opp
		_prepared_cycle = league.cycle
		_camp_owner = league.player
		var advice := _report(league.quote(league.player, opp))
		prep = {"drill":advice.drill, "finish":"timing", "staff":"gym", "plan":advice.plan, "policy":"coach"}
		prep.cut = "hold" if League.DIVISIONS[league.div_of(league.player)][2] == 0 else "balanced"
		_week = 0
		contract = "garantia"
		camp = "normal"
		focus = "manoplas"
	_navigate("plan")


func _report(row: Dictionary) -> Dictionary:
	var advice := Camp.scout(league.w.fighter(row.a),league.w.fighter(row.b),row.rounds)
	League.Record.prepare(advice,League.Record.measure(league,row.b))
	return advice


func _quote() -> Dictionary:
	return league.quote(league.player, opp, contract, camp)


func _estimate() -> Dictionary:
	return league.project(_quote(), focus, prep)


func _terms(field: String, value: String) -> void:
	if field == "camp" and value != camp:
		# A nova data muda a distribuição dos blocos. Uma troca de foco,
		# contrato ou técnico, por sua vez, mantém as sessões escolhidas.
		prep.erase("schedule")
		_week = 0
	if field == "finish" and prep.has("schedule"):
		prep.schedule[-1] = Weeks.FINAL[value]
	if field in ["camp","focus","contract"]:
		set(field,value)
	else:
		prep[field] = value
	_reprice()


## Uma linha de ajuste do acerto: `table` é {chave: nome}.
func _term(title: String, field: String, table: Dictionary, now: String, note := "") -> OptionRow:
	return OptionRow.pick(I18n.t(title), table.keys().map(func(k: String) -> Array: return [k, I18n.t(String(table[k]))]), now, func(k: String): _terms(field, k), note)


func _planner(c: VBoxContainer) -> void:
	_poster = BoxKit.duel(league.w, league.w.fighter(league.player), league.w.fighter(opp), _look_at, 0.36, false)
	_poster.mine = 0
	var rows := OptionList.new()
	_bag = rows.add(OptionRow.pick(I18n.t("Bolsa"), _bags(), contract, func(k: String): _terms("contract", k)))
	rows.add(_term("Duração", "camp", League.CAMPS, camp))
	rows.add(_term("Equipe", "staff", Camp.STAFF, prep.staff))
	rows.add(_term("Abertura", "plan", League.PLANS, prep.plan))
	rows.add(_term("Ao simular", "policy", Camp.POLICIES, prep.policy))
	_warned = UIKit.label("", "", true)
	_lines = {
		"work": ProgrammeLine.make(I18n.t("Treino"), " ", _open_work),
		"scale": ProgrammeLine.make(I18n.t("Balança"), " ", _open_scale),
		"rival": ProgrammeLine.make(I18n.t("Rival"), I18n.t("%d%% por nocaute") % int(_report(_quote()).power), _scout),
		"bill": ProgrammeLine.make(I18n.t("Conta"), " ", _open_bill)}
	HubKit.arrange(c, [[HubKit.LOOK, _poster], [HubKit.ACT, rows], [HubKit.ACT, _warned], [HubKit.ACT, HubKit.index(_lines.values())]])
	_reprice()


## A bolsa de cada contrato, no próprio nome da opção.
func _bags() -> Array:
	return DEALS.map(func(d: Array) -> Array: return [d[0], "%s · %s" % [I18n.t(String(d[1])), Fmt.money(league.quote(league.player, opp, d[0], camp).gross)]])


## Refaz as contas e reimprime o que mudou: a data no cartaz, o peso, o dinheiro e a tecla de assinar.
func _reprice() -> void:
	if tab != "plan" or not is_instance_valid(_poster) or _lines.is_empty():
		return
	var row := _quote()
	var est := _estimate()
	BoxKit.dress(_poster, row)
	_bag.values = _bags()
	_bag.set_value(contract)
	var over := float(est.weigh.excess) > 0.0
	var short := int(est.advance) > league.balance or int(est.net) < 0
	_say("work", "%s · %s" % [I18n.t(League.GYMS[focus]), I18n.t(Camp.DRILLS[prep.drill])])
	_say("scale", I18n.t("%s acima") % BoxKit.kg(est.weigh.excess) if over else _scale_text(est.weigh), over)
	_say("bill", I18n.t("Não fecha") if short else I18n.t("Sobra %s") % BoxKit.cash(est.net), short)
	var words := _warning(row, est)
	_warned.text = words
	_warned.visible = words != ""
	UIKit.clear(footer())
	if over:
		DuelSheet.answers(footer(), [[I18n.t("Ajustar o peso"), "PrimaryButton", _open_scale]])
	else:
		DuelSheet.answers(footer(), [[I18n.t("Assinar contrato"), "PrimaryButton", _sign, short]])
	if _reprint.is_valid():
		_reprint.call()


func _say(key: String, words: String, alarm := false) -> void:
	var l: ProgrammeLine = _lines[key]
	l.value = words
	l.tint = UIColors.ink(UIColors.RED) if alarm else Color(0, 0, 0, 0)
	l.accessibility_name = l.title + ": " + words
	l.queue_redraw()


## O que pesa contra assinar agora, numa frase. Vazio quando está tudo certo.
func _warning(row: Dictionary, est: Dictionary) -> String:
	if int(est.advance) > league.balance:
		return I18n.t("A entrada da equipe passa do que há em caixa.")
	if int(est.net) < 0:
		return I18n.t("Os custos passam da bolsa.")
	if league.reigns[row.div].challenger == league.player and not row.title:
		return I18n.t("Assinar esta luta abre mão da sua vaga no mundial.")
	if row.stage == "eliminator":
		return I18n.t("Quem vencer garante a disputa do cinturão.")
	if int(est.training.risk) > 0:
		return I18n.t("O corte e a carga vão custar %d de gás e velocidade.") % (int(est.weigh.penalty) + int(est.training.strain))
	if int(row.rest) > 0:
		return I18n.t("O médico pede %s de repouso antes do camp.") % Fmt.plural(int(row.rest), "semana", "semanas")
	return ""


func _sign() -> void:
	if float(_estimate().weigh.excess) > 0.0:
		_open_scale()
		return
	_book()


func _book() -> void:
	if not league.book(opp,focus,contract,camp,prep):
		UIManager.toast("Reveja o caixa e as condições da luta.",RED)
		return
	_save()
	Sfx.play("sign", -4.0)
	_navigate("camp")
	# A coletiva é a próxima decisão depois de assinar.
	_press()


## Uma folha de ajustes do acerto: as linhas em cima e, embaixo, o resultado, reimpresso a cada troca.
func _open_terms(title: String, rows: OptionList, build: Callable) -> void:
	var v := UIKit.vbox(UITokens.S3)
	v.custom_minimum_size.x = 600
	v.add_child(UIKit.label(title, "Title"))
	v.add_child(rows)
	var out := UIKit.vbox(UITokens.S3)
	v.add_child(out)
	_reprint = func():
		UIKit.clear(out)
		build.call(out, _estimate())
	_reprint.call()
	v.tree_exited.connect(func(): _reprint = Callable())
	UIManager.show_modal(v, true)


func _open_work() -> void:
	var rows := OptionList.new()
	rows.add(_term("Base", "focus", League.GYMS, focus))
	rows.add(_term("Técnica", "drill", Camp.DRILLS, prep.drill))
	rows.add(_term("Última semana", "finish", Camp.FINISH, prep.finish))
	_open_terms(I18n.t("Treino"), rows, _work_page)


func _work_page(v: VBoxContainer, est: Dictionary) -> void:
	var sessions: Array = est.training.sessions
	_week = clampi(_week, 0, sessions.size() - 1)
	var weeks: Control = Calendar.make(sessions, _week)
	weeks.tapped.connect(_turn_week.bind(sessions.size()))
	v.add_child(PaperSheet.of(weeks))
	var facts := [[I18n.t("Ganho para sempre"), _gain_text(est.gains, true)], [I18n.t("Só nesta luta"), _gain_text(est.boost, false)]]
	if int(est.fatigue) > 0:
		facts.append([I18n.t("Carga da última luta"), I18n.t("%d de 7") % int(est.fatigue)])
	v.add_child(DuelSheet.facts(facts))
	if int(est.training.strain) > 0:
		v.add_child(DuelSheet.warn(I18n.t("Sobrecarga no fim do camp: −%d de gás e velocidade. Uma semana de descarga resolve.") % int(est.training.strain), UIColors.RED))
	elif int(est.training.peak) >= 75:
		v.add_child(DuelSheet.warn(I18n.t("O esforço passa do limite e pesa no próximo camp. Separe as semanas de sparring.")))
	if prep.has("schedule"):
		v.add_child(HubKit.index([ProgrammeLine.make(I18n.t("Voltar à agenda da equipe"), "", _auto_schedule)]))


func _gain_text(table: Dictionary, permanent: bool) -> String:
	var out := PackedStringArray()
	for key: String in table:
		out.append("%s %s" % [BoxKit.skill(key), ("+%.1f" % float(table[key])).replace(".", ",") if permanent else "%+d" % int(table[key])])
	return ", ".join(out) if not out.is_empty() else I18n.t("Nada")


## Tocar numa semana troca a sessão dela. A última nunca é de base.
func _turn_week(index: int, weeks: int) -> void:
	_week = index
	var now: String = _estimate().training.sessions[index].key
	var keys := Weeks.SESSIONS.keys()
	var to: String = keys[(keys.find(now) + 1) % keys.size()]
	if index == weeks - 1 and to == "base":
		to = "tech"
	_session(to, weeks)


func _select_week(index: int) -> void:
	_week = index


func _session(key: String, weeks: int) -> void:
	if not prep.has("schedule"):
		prep.schedule = Weeks.suggested(weeks,prep.finish)
	prep.schedule[_week] = key
	if _week == weeks-1:
		prep.finish = Weeks.FINAL.find_key(key)
	_reprice()


func _auto_schedule() -> void:
	prep.erase("schedule")
	_reprice()


func _open_scale() -> void:
	var heavy: bool = League.DIVISIONS[league.div_of(league.player)][2] == 0
	var rows := OptionList.new()
	rows.add(_term("Porte" if heavy else "Corte de peso", "cut", Weeks.HEAVY if heavy else Weeks.CUTS, prep.cut))
	rows.add(_term("Duração", "camp", League.CAMPS, camp))
	_open_terms(I18n.t("Balança"), rows, _scale_page)


func _scale_page(v: VBoxContainer, est: Dictionary) -> void:
	var weigh: Dictionary = est.weigh
	v.add_child(PaperSheet.of(WeightGraph.new(est.training, weigh)))
	var over := float(weigh.excess) > 0.0
	var facts := [[I18n.t("Na balança"), _scale_text(weigh), UIColors.ink(UIColors.RED) if over else UIColors.TEXT], [I18n.t("No ringue"), BoxKit.kg(weigh.night)]]
	if float(weigh.limit) > 0.0:
		facts.insert(1, [I18n.t("Corte final"), BoxKit.kg(weigh.cut)])
	v.add_child(DuelSheet.facts(facts))
	if over:
		v.add_child(DuelSheet.warn(I18n.t("Assim ele passa %s do limite. Um camp mais longo resolve.") % BoxKit.kg(weigh.excess), UIColors.RED))
	elif int(weigh.penalty) > 0:
		v.add_child(DuelSheet.warn(I18n.t("O corte custa %d de gás e velocidade nesta luta.") % int(weigh.penalty)))


func _open_bill() -> void:
	var row := _quote()
	var est := _estimate()
	var upkeep := int(row.get("gym_cost", 0))
	var lines := [[I18n.t("Bolsa"), BoxKit.cash(row.gross)], [I18n.t("Equipe e camp"), BoxKit.cash(upkeep - int(row.cost))]]
	if upkeep:
		lines.append([I18n.t("Academia"), BoxKit.cash(-upkeep)])
	if int(est.advance) > 0:
		lines.append([I18n.t("Entrada, paga hoje"), BoxKit.cash(-int(est.advance))])
	lines.append([I18n.t("Sobra"), BoxKit.cash(est.net)])
	var v := UIKit.vbox(UITokens.S3)
	v.custom_minimum_size.x = 600
	v.add_child(PaperSheet.of(PaperTable.make(I18n.t("Conta da luta"), [""], lines).bill()))
	var facts := [[I18n.t("Em caixa"), BoxKit.cash(league.balance)]]
	if int(row.win_bonus) > 0:
		facts.append([I18n.t("Sobra se vencer"), BoxKit.cash(int(est.net) + int(row.win_bonus))])
	v.add_child(DuelSheet.facts(facts))
	UIManager.show_modal(v, true)


## O rival visto de perto: os dois lado a lado, o que a fita dele mostra e o que o olheiro sugere.
func _scout() -> void:
	var me := league.w.fighter(league.player)
	var id := int(league.pending.b) if not league.pending.is_empty() else opp
	var rival := league.w.fighter(id)
	var extra: Array = [UIKit.label(I18n.t(Camp.INTEL[rival.look.bx_style]), "", true), _film(id)]
	if league.pending.is_empty():
		var advice := _report(league.quote(me.id, id))
		if tab == "plan":
			extra.append(UIKit.label(I18n.t(advice.reason), "", true))
			extra.append(HubKit.index([ProgrammeLine.make(I18n.t("Ensaiar"), "%s · %s" % [I18n.t(League.PLANS[advice.plan]), I18n.t(Camp.DRILLS[advice.drill])], _adopt.bind(advice))]))
		else:
			extra.append(UIKit.label(I18n.t(advice.reason), "", true))
	extra.append(_record(id, 4))
	BoxKit.compare(me, rival, extra)


func _adopt(advice: Dictionary) -> void:
	prep.drill = advice.drill
	prep.plan = advice.plan
	UIManager.close_modal()
	refresh()


## O que a fita das últimas lutas mostra.
func _film(id: int) -> Control:
	var form := League.Record.measure(league, id)
	if form.is_empty():
		return null
	return DuelSheet.facts([[I18n.t("Jabs"), "%d%%" % form.jab], [I18n.t("No corpo"), "%d%%" % form.low], [I18n.t("Acerta"), "%d%%" % form.acc],
		[I18n.t("Toma"), "%d%%" % form.allowed], [I18n.t("Contragolpes"), "%d%%" % form.counter], [I18n.t("Quedas a favor e contra"), "%d e %d" % [form.kd, form.fell]]])


## As últimas lutas de alguém, uma por linha. A que ainda está na TV abre a reprise.
func _record(id: int, count: int) -> Control:
	var items := league.recent(league.div_of(id), id, count)
	if items.is_empty():
		return null
	var v := UIKit.vbox(0)
	v.add_child(UIKit.label(I18n.t("Últimas lutas"), "Section"))
	for item: Dictionary in items:
		v.add_child(_past(item, id))
	return v


func _past(item: Dictionary, id: int) -> Control:
	var win := int(item.winner)
	var how := "%s R%d" % [item.method, int(item.round)]
	var words := "%s vs %s" % [item.red, item.blue]
	if id != 0:
		var rival := String(item.red if item.b == id else item.blue)
		var won := id == int(item.a if win == 0 else item.b)
		words = (I18n.t("Empate com %s") if win < 0 else (I18n.t("Venceu %s") if won else I18n.t("Perdeu para %s"))) % rival
	elif win >= 0:
		words = I18n.t("%s venceu %s") % ([item.red, item.blue] if win == 0 else [item.blue, item.red])
	var go := Callable()
	for row: Dictionary in league.journal + league.archive:
		if row.a == item.a and row.b == item.b and row.week == item.week:
			go = func():
				UIManager.close_all_modals()
				_live(row, "replay")
	return ProgrammeLine.say(words, how, go, "%s · %s · %s" % [BoxKit.stage(item), GameWorld.fight_date_text(item.week, false), item.venue])


## O que falta para o cinturão ou, para o campeão, o que ele deve.
func _path_label(d: int, id: int) -> String:
	var reign: Dictionary = league.reigns[d]
	var rank := league.rank_of(id)
	var next: String = league.w.fighter(reign.challenger).short_name() if reign.challenger else ""
	if rank == 0:
		if next != "":
			return (I18n.t("Defesa obrigatória contra %s") if league.mandatory(d) else I18n.t("Próxima defesa contra %s")) % next
		return I18n.t("Defesa livre contra o Top 4")
	if id == reign.challenger:
		return I18n.t("Vaga garantida no mundial")
	if next != "":
		return I18n.t("O desafiante é %s") % next
	var streak := league.w.fighter(id).streak
	if rank == 1 and streak >= 0 or rank in [2,3] and streak >= 2:
		return I18n.t("Já pode disputar o título")
	if streak <= -2:
		return I18n.t("Volte a vencer")
	return I18n.t("Vença a eliminatória") if rank <= 4 else I18n.t("Entre no Top 4")


# --- Academia ------------------------------------------------------------------------------------

func _gym(c: VBoxContainer) -> void:
	var gym := league.gym
	var roster := gym.team()
	var locked := not league.pending.is_empty()
	var duty := gym.priority(league)
	if _member not in roster:
		_member = league.player
	var wall := GridContainer.new()
	var low := HubKit.wide() and not AppSettings.only_3d()
	wall.columns = 4 if low else 2
	wall.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wall.add_theme_constant_override(&"h_separation", 14)
	wall.add_theme_constant_override(&"v_separation", 14)
	var tall := clampf(HubKit.free_height() * (0.90 if low else 0.49) if HubKit.wide() else UILayout.viewport.y * 0.20, 210.0, 480.0)
	for id: int in roster:
		var f := league.w.fighter(id)
		var poster := BoxKit.card(league, f, _state_of(id))
		poster.picked = id == _member
		poster.custom_minimum_size.y = tall
		wall.add_child(poster.open(_inspect.bind(id), f.display_name()))
	if not locked and roster.size() < Gym.CAP:
		var room := BoxKit.vacancy(I18n.t("Recrutar"))
		room.custom_minimum_size.y = tall
		wall.add_child(room.open(_recruit, I18n.t("Recrutar")))
	var panel := UIKit.vbox(18)
	_member_page(panel, _member, locked, duty)
	HubKit.arrange(c, [[HubKit.LOOK, wall], [HubKit.ACT, panel]])
	var keys := []
	if not locked:
		keys.append([I18n.t("Avançar 4 semanas"), "GhostButton", _wait_request, duty != 0 or league.balance < gym.wait_cost()])
	if not locked and duty in [0, _member]:
		keys.append([I18n.t("Ver propostas") if _member == league.player else I18n.t("Assumir o canto"), "PrimaryButton", _corner.bind(_member)])
	if not keys.is_empty():
		DuelSheet.answers(footer(), keys)


func _state_of(id: int) -> String:
	var weeks := maxi(0, league.w.fighter(id).rest_until - league.w.week)
	return I18n.t("Repouso, %d sem.") % weeks if weeks else I18n.t(Gym.PROGRAMS[league.gym.cards[id].program])


func _inspect(id: int) -> void:
	_member = id
	if tab != "gym":
		_navigate("gym")
	else:
		refresh()


func _member_page(c: VBoxContainer, id: int, locked: bool, duty: int) -> void:
	var f := league.w.fighter(id)
	var card: Dictionary = league.gym.cards[id]
	if locked:
		c.add_child(UIKit.label(I18n.t("A equipe está em camp. Depois da luta marcada o elenco e as rotinas voltam a mudar."), "", true))
	elif duty and duty != id:
		c.add_child(DuelSheet.warn(I18n.t("%s disputa o cinturão na próxima noite.") % league.w.fighter(duty).short_name()))
	else:
		var rows := OptionList.new()
		rows.add(OptionRow.pick(I18n.t("Entre lutas"), Gym.PROGRAMS.keys().map(func(k: String) -> Array: return [k, I18n.t(Gym.PROGRAMS[k])]), card.program, func(k: String): _assign(id, k, card.drill)))
		if card.program in ["work", "spar"]:
			rows.add(OptionRow.pick(I18n.t("Treino"), League.GYMS.keys().map(func(k: String) -> Array: return [k, I18n.t(League.GYMS[k])]), card.drill, func(k: String): _assign(id, card.program, k)))
		c.add_child(rows)
		c.add_child(UIKit.label(_routine_text(card), "", true))
	var facts := [[I18n.t("Carga"), I18n.t("%d de 7") % int(card.fatigue), UIColors.ORANGE if int(card.fatigue) >= 4 else UIColors.TEXT],
		[I18n.t("Na equipe"), Fmt.plural(int(card.bouts), "luta", "lutas")], [I18n.t("Já rendeu"), BoxKit.cash(card.income) if int(card.income) > 0 else ""]]
	if card.program in ["work", "spar"]:
		for key: String in League.CAMP[card.drill]:
			facts.append([BoxKit.skill(key), ("%.1f" % f.a(key)).replace(".", ",")])
	if String(card.last) != "":
		facts.push_front([I18n.t("Última notícia"), card.last])
	c.add_child(DuelSheet.facts(facts))
	var lines: Array = [ProgrammeLine.make(I18n.t("Ficha"), BoxKit.rank_line(league, f), _bio.bind(f)),
		ProgrammeLine.make(I18n.t("Caixa"), I18n.t("%s por semana") % BoxKit.cash(-league.gym.weekly()), _ledger)]
	if not locked and id != league.player and not league.gym.obliged(league, id):
		lines.append(ProgrammeLine.make(I18n.t("Dispensar"), "", _release_request.bind(id)))
	c.add_child(HubKit.index(lines))


func _routine_text(card: Dictionary) -> String:
	match card.program:
		"rest": return I18n.t("Tira um ponto de carga a cada duas semanas, mesmo em repouso médico.")
		"tour": return I18n.t("O técnico aceita uma luta quando há agenda. A academia fica com 15% por vitória e 10% no resto.")
		"spar": return I18n.t("Evolui mais depressa e soma carga. Em oito semanas livres, %d%% de risco de lesão.") % Gym.injury_chance(card.fatigue, 8)
	return I18n.t("Evolui aos poucos e tira um ponto de carga a cada seis semanas.")


func _assign(id: int, program: String, drill: String) -> void:
	if league.gym.assign(league,id,program,drill):
		_save()
		refresh()


func _corner(id: int) -> void:
	if id != league.player:
		if not league.gym.switch_to(league,id):
			return
		opp = 0
		_preparing = 0
		_save()
	_navigate("camp")


func _wait_request() -> void:
	var gym := league.gym
	var end := league.w.week + Gym.WAIT
	var v := UIKit.vbox(UITokens.S3)
	v.custom_minimum_size.x = 600
	v.add_child(UIKit.label(I18n.t("Quatro semanas"), "Title"))
	var list := UIKit.vbox(0)
	for id: int in gym.team():
		var f := league.w.fighter(id)
		var card: Dictionary = gym.cards[id]
		var weeks := clampi(end - f.rest_until,0,Gym.WAIT)
		var r := PaperRow.of(league.w, f)
		if card.program in ["rest","tour"] or not weeks:
			r.under = I18n.t("Recuperação")
			r.side = I18n.t("Carga %d") % maxi(0,int(card.fatigue) - (2 if card.program == "rest" else 1))
		else:
			r.under = I18n.t(Gym.PROGRAMS[card.program])
			r.side = I18n.t("%d%% de risco") % Gym.injury_chance(card.fatigue,weeks) if card.program == "spar" else Fmt.plural(weeks, "semana", "semanas")
		if card.idle + Gym.WAIT >= 16:
			r.under = I18n.t("Parado há muito tempo, perde público")
			r.loud = true
		list.add_child(r)
	v.add_child(PaperSheet.of(list))
	v.add_child(DuelSheet.facts([[I18n.t("Volta em"), GameWorld.week_short(end)], [I18n.t("Custo"), BoxKit.cash(gym.wait_cost())], [I18n.t("Fica em caixa"), BoxKit.cash(league.balance-gym.wait_cost())]]))
	DuelSheet.answers(v, [[I18n.t("Cancelar"), "GhostButton", UIManager.close_modal], [I18n.t("Avançar"), "PrimaryButton", func():
		UIManager.close_modal()
		if gym.advance(league):
			opp = 0
			_preparing = 0
			_save()
			refresh()]])
	UIManager.show_modal(v,true)


func _release_request(id: int) -> void:
	var f := league.w.fighter(id)
	UIManager.confirm(I18n.t("Dispensar %s?") % f.short_name(), I18n.t("As luvas não voltam, e a academia só pode trazê-lo de novo em %d semanas.") % Gym.RETURN_DELAY, I18n.t("Dispensar"), func():
		if league.gym.release(league,id):
			_member = league.player
			_save()
			_navigate("gym"))


func _recruit() -> void:
	for d: int in league.divisions_by_weight():
		if not league.gym.member(league,d):
			group = d
			break
	_navigate("market")


func _market(c: VBoxContainer) -> void:
	var taken := league.gym.member(league, group)
	var page := c
	var offers := []
	if not taken:
		for id: int in league.ladder[group]:
			if id not in [league.crowns[group],league.reigns[group].challenger]:
				offers.append(id)
		offers.sort_custom(func(a: int,b: int): return Gym.price(league,a) < Gym.price(league,b))
		var first := league.w.fighter(offers[0])
		page = beside(BoxKit.solo(league, first, BoxKit.rank_line(league, first), BoxKit.style(first), 0.0, false) if HubKit.wide() else null, 0.9)
		page.add_theme_constant_override(&"separation", 18)
	page.add_child(HubKit.index([ProgrammeLine.make(I18n.t("Filtro"), BoxKit.weight(group), _all_weights), ProgrammeLine.make(I18n.t("Caixa"), BoxKit.cash(league.balance), _ledger)]))
	if taken:
		page.add_child(HubKit.idle(I18n.t("Este peso já tem dono")))
		page.add_child(UIKit.label(I18n.t("%s já é da academia. Escolha outra categoria.") % league.w.fighter(taken).display_name(), "", true))
		return
	var v := UIKit.vbox(0)
	for id: int in offers:
		var f := league.w.fighter(id)
		var r := _boxer(f, _bio.bind(f))
		var price := Gym.price(league, id)
		r.side = Fmt.money(price)
		r.low = "" if price <= league.balance else I18n.t("Falta dinheiro")
		v.add_child(r)
		if is_instance_valid(look):
			look.follow(r, str(id), func() -> Control: return BoxKit.solo(league, f, BoxKit.rank_line(league, f), BoxKit.style(f), 0.0, false))
	page.add_child(PaperSheet.of(v))


## O que se faz com alguém de fora da academia, na ficha dele.
func _terms_of_hire(c: VBoxContainer, f: Fighter) -> void:
	if league.gym.holds(f.id):
		return
	var reason := league.gym.block(league,f.id)
	var price := Gym.price(league,f.id)
	if not reason.is_empty():
		c.add_child(DuelSheet.warn(reason))
		return
	var facts := [[I18n.t("Luvas"), BoxKit.cash(price)], [I18n.t("Fica em caixa"), BoxKit.cash(league.balance-price)], [I18n.t("Custo por semana"), BoxKit.cash(league.gym.weekly() + Gym.BASE_FEE)]]
	var rest := f.rest_until - league.w.week
	if rest > 0:
		facts.append([I18n.t("Repouso médico"), Fmt.plural(rest, "semana", "semanas"), UIColors.ORANGE])
	c.add_child(DuelSheet.facts(facts))
	c.add_child(UIKit.button(I18n.t("Contratar por %s") % BoxKit.cash(price),"PrimaryButton",func():
		UIManager.close_modal()
		if league.gym.sign(league,f.id):
			_save()
			_inspect(f.id)))


func _ledger() -> void:
	var v := UIKit.vbox(UITokens.S3)
	v.custom_minimum_size.x = 600
	v.add_child(UIKit.label(I18n.t("Caixa"), "Title"))
	v.add_child(DuelSheet.facts([[I18n.t("Hoje"), BoxKit.cash(league.balance)], [I18n.t("Entrada já paga"), BoxKit.cash(-int(league.pending.get("advance", 0))) if int(league.pending.get("advance", 0)) > 0 else ""]]))
	var fights := []
	for row: Dictionary in league.journal:
		fights.append([row.blue.last if int(row.a) in league.gym.team() else row.red.last, Fmt.money(float(row.gross) + float(row.get("bonus", 0))), BoxKit.cash(row.net)])
	if not fights.is_empty():
		v.add_child(PaperSheet.of(PaperTable.make(I18n.t("Lutas"), [I18n.t("Bolsa"), I18n.t("Sobrou")], fights)))
	var moves := []
	for entry: Dictionary in league.gym.ledger.slice(0, 16):
		moves.append(["%s, %s" % [entry.name, I18n.t(String(entry.label)).to_lower()], BoxKit.cash(entry.amount)])
	if not moves.is_empty():
		v.add_child(PaperSheet.of(PaperTable.make(I18n.t("Academia"), [""], moves)))
	UIManager.show_modal(v,true)


# --- Ranking ---------------------------------------------------------------------------------------

func _rankings(c: VBoxContainer) -> void:
	if _rank_page == "geral":
		_pound(c)
		return
	if _rank_page == "hall":
		_hall(c)
		return
	var champ := league.w.fighter(league.crowns[group])
	var reign: Dictionary = league.reigns[group]
	var head := UIKit.vbox(22)
	head.add_child(BoxKit.solo(league, champ, BoxKit.crown(league, champ), Fmt.plural(int(reign.defenses), "defesa", "defesas"), 0.38, true, 0.80))
	head.add_child(BoxKit.belts(league, group, league.player))
	var page := beside(head, 1.0)
	page.add_theme_constant_override(&"separation", 18)
	page.add_child(HubKit.index([ProgrammeLine.make(I18n.t("Filtro"), BoxKit.weight(group), _rank_filter),
		ProgrammeLine.make(I18n.t("Noites da categoria"), I18n.t("Desafiante: %s") % league.w.fighter(reign.challenger).short_name() if reign.challenger else "", _division_story.bind(group))]))
	var v := UIKit.vbox(0)
	for id: int in league.ladder[group]:
		var f := league.w.fighter(id)
		v.add_child(_boxer(f, _bio.bind(f)))
	page.add_child(PaperSheet.of(v))


func _rank_filter() -> void:
	var items := [["geral:m", "Peso por peso", "Homens"], ["geral:f", "Peso por peso", "Mulheres"], ["hall", "Maiores reinados", ""]]
	for d: int in league.divisions_by_weight():
		items.append([str(d), String(League.DIVISIONS[d][1]), ""])
	var now := "hall" if _rank_page == "hall" else ("geral:" + ("f" if _women else "m") if _rank_page == "geral" else str(group))
	PickSheet.open("Ranking", items, now, func(key: String):
		_rank_page = key.get_slice(":", 0) if not key.is_valid_int() else "peso"
		if _rank_page == "geral":
			_women = key.ends_with("f")
		elif _rank_page == "peso":
			group = int(key)
		refresh()
		scroll_to_top())


func _pound(c: VBoxContainer) -> void:
	var list := League.Record.leaders(league,_women)
	var best := league.w.fighter(list[0].id)
	var page := beside(BoxKit.solo(league, best, I18n.t("Peso por peso"), BoxKit.weight(list[0].div), 0.38), 1.0)
	page.add_theme_constant_override(&"separation", 18)
	page.add_child(HubKit.index([ProgrammeLine.make(I18n.t("Filtro"), "%s, %s" % [I18n.t("Peso por peso"), I18n.t("mulheres") if _women else I18n.t("homens")], _rank_filter)]))
	var v := UIKit.vbox(0)
	for i in mini(15,list.size()):
		var entry: Dictionary = list[i]
		var f := league.w.fighter(entry.id)
		var r := _boxer(f, _bio.bind(f))
		r.lead = str(i + 1)
		r.under = "%s · %s" % [BoxKit.weight(entry.div), f.record_text()]
		r.loud = false
		r.side = str(entry.score)
		v.add_child(r)
	page.add_child(PaperSheet.of(v))


func _hall(c: VBoxContainer) -> void:
	var rows := []
	var mine := -1
	var reigns: Array = League.Record.hall(league).slice(0, 25)
	for item: Dictionary in reigns:
		if item.next.is_empty() and mine < 0 and league.player and item.name == league.w.fighter(league.player).display_name():
			mine = rows.size()
		var until: String = I18n.t("Hoje") if item.next.is_empty() else str(GameWorld.date_of(item.end).year)
		rows.append([item.name, BoxKit.weight(item.div), until, str(int(item.defenses))] if HubKit.wide() else [item.name, until, str(int(item.defenses))])
	var heads := [I18n.t("Peso"), I18n.t("Até"), I18n.t("Defesas")]
	var best := league.w.fighter(int(reigns[0].id))
	HubKit.arrange(c, [[HubKit.ACT, HubKit.index([ProgrammeLine.make(I18n.t("Filtro"), I18n.t("Maiores reinados"), _rank_filter)])],
		[HubKit.LOOK, PaperSheet.of(PaperTable.make(I18n.t("Maiores reinados"), heads if HubKit.wide() else heads.slice(1), rows).marks(mine))],
		[HubKit.ACT, BoxKit.solo(league, best, BoxKit.weight(int(reigns[0].div)), Fmt.plural(int(reigns[0].defenses), "defesa", "defesas"), 0.38, true, 0.80) if best != null else null]])


func _division_story(d: int) -> void:
	var champ := league.w.fighter(league.crowns[d])
	var reign: Dictionary = league.reigns[d]
	var v := UIKit.vbox(UITokens.S3)
	v.custom_minimum_size.x = 620
	v.add_child(UIKit.label(BoxKit.weight(d), "Title"))
	v.add_child(BoxKit.belts(league, d, league.player))
	var facts := [[BoxKit.crown(league, champ), champ.short_name()], [I18n.t("Defesas"), str(int(reign.defenses))], [I18n.t("Desde"), GameWorld.fight_date_text(reign.since, false) if int(reign.since) > 0 else ""]]
	if reign.challenger:
		facts.append([I18n.t("Defesa obrigatória") if league.mandatory(d) else I18n.t("Próximo desafiante"), league.w.fighter(reign.challenger).short_name()])
	v.add_child(DuelSheet.facts(facts))
	var items := league.recent(d,0,18)
	if not items.is_empty():
		var past := UIKit.vbox(0)
		past.add_child(UIKit.label(I18n.t("Noites da categoria"), "Section"))
		for item: Dictionary in items:
			past.add_child(_past(item, 0))
		v.add_child(past)
	UIManager.show_modal(v,true)


func _bio(f: Fighter) -> void:
	var v := UIKit.vbox(UITokens.S3)
	v.custom_minimum_size.x = 620
	v.add_child(BoxKit.solo(league, f, BoxKit.rank_line(league, f), "%s · %d KO" % [BoxKit.style(f), int(f.record.ko_w)], 0.34, true, 0.66))
	v.add_child(DuelSheet.facts([[I18n.t("Idade"), I18n.t("%d anos") % league.w.age_of(f)], [I18n.t("Altura e alcance"), "%d e %d cm" % [f.height_cm, f.reach_cm]], [I18n.t("Base"), f.stance_name()],
		[I18n.t("De"), "%s, %s" % [f.city, DataDB.nation_name(f.nation)]], [I18n.t("Títulos e defesas"), "%d e %d" % [f.titles_won, f.title_defenses] if f.titles_won > 0 else ""]]))
	var d := league.div_of(f.id)
	var ours: bool = league.player != 0 and league.gym.holds(f.id)
	var keys := []
	if league.player and league.pending.is_empty() and f.id in league.options():
		keys.append([I18n.t("Negociar"), "PrimaryButton", func():
			opp = f.id
			UIManager.close_modal()
			_navigate("camp")
			_training()])
	if league.player and not ours and league.div_of(league.player) != d:
		_terms_of_hire(v, f)
	if (ours and league.pending.is_empty()) or league.player == 0:
		v.add_child(HubKit.index([ProgrammeLine.make(I18n.t("Aparência"), I18n.t("Editar"), _tailor.bind(f))]))
	if not keys.is_empty():
		DuelSheet.answers(v, keys)
	var film := _film(f.id)
	if film != null:
		v.add_child(UIKit.label(I18n.t("O que a fita mostra"), "Section"))
		v.add_child(film)
	var past := _record(f.id, 20)
	if past != null:
		v.add_child(past)
	v.add_child(HubKit.index([ProgrammeLine.make(I18n.t("Pôr na luta rápida"), "", func():
		group = d
		chosen = (league.ladder[d] as Array).find(f.id)
		opponent = 1 if chosen == 0 else 0
		UIManager.close_modal()
		_navigate("quick"))]))
	UIManager.show_modal(v,true)


# --- TV ------------------------------------------------------------------------------------------

func _tv(c: VBoxContainer) -> void:
	if league.journal.is_empty() and league.archive.is_empty():
		c.add_child(HubKit.idle(I18n.t("Nada no ar"), "boxe"))
		c.add_child(UIKit.label(I18n.t("As suas lutas e as da última noite do circuito ficam aqui."), "", true))
		return
	for block: Array in [[I18n.t("Suas lutas"), league.journal], [I18n.t("Última noite do circuito"), league.archive]]:
		if (block[1] as Array).is_empty():
			continue
		c.add_child(UIKit.label(block[0], "Section"))
		var wall := GridContainer.new()
		wall.columns = clampi(int((content_width() + 14.0) / 300.0), 2, 6)
		wall.add_theme_constant_override(&"h_separation", 14)
		wall.add_theme_constant_override(&"v_separation", 14)
		for row: Dictionary in block[1]:
			wall.add_child(_tape(row))
		c.add_child(wall)


## O cartaz pequeno de uma luta que já foi: o nome de quem perdeu perde tinta.
func _tape(row: Dictionary) -> Control:
	var two := [league.w.fighter(int(row.a)), league.w.fighter(int(row.b))]
	for i in 2:
		if two[i] == null:
			two[i] = Fighter.from_dict(row.red if i == 0 else row.blue)
	var belts: Array = row.get("belts", [])
	var p := FightPoster.of_pair(league.w, two[0], two[1], "", "", BoxKit.look(belts), true)
	p.title = BoxKit.weight(row.div)
	if belts.size() > 2:
		p.title = I18n.t("Unificação")
	elif row.title or not belts.is_empty() or row.get("stage", "") == "eliminator":
		p.title = BoxKit.stage(row)
	var won := int(row.result.winner)
	p.won = won
	p.date = I18n.t("Empate") if won < 0 else "%s R%d" % [row.result.method, int(row.result.round)]
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.custom_minimum_size.y = 372 if not HubKit.wide() else 330
	return p.open(_live.bind(row, "replay"))


func _live(row: Dictionary, mode: String) -> void:
	UIManager.push("boxing_fight",{"league":league,"row":row,"mode":mode,"path":_write_path})


# --- Opções ----------------------------------------------------------------------------------------

func _options() -> void:
	var rows := OptionList.new()
	if league.ladder.size() <= League.COMPACT:
		rows.add(OptionRow.go(I18n.t("Categorias"), func():
			UIManager.confirm("Ampliar o circuito","Entram 13 categorias e 182 atletas com os cinturões deles. Não dá para voltar atrás, e os rankings de hoje ficam como estão.","Ampliar",_expand_circuit), "", I18n.t("%d de %d") % [league.ladder.size(), League.DIVISIONS.size()]))
	rows.add(OptionRow.go(I18n.t("Exportar a carreira"), _file.bind(false), "", ".cpb"))
	rows.add(OptionRow.go(I18n.t("Importar carreira"), _file.bind(true), "", ".cpb"))
	rows.add(OptionRow.go(I18n.t("Novo circuito"), func():
		UIManager.confirm("Novo circuito","A carreira atual some quando você começar com outro atleta. Exporte uma cópia se quiser guardá-la.","Continuar",_reset_boxing)))
	var v := UIKit.vbox(UITokens.S3)
	v.custom_minimum_size.x = 560
	v.add_child(UIKit.label(I18n.t("Opções do boxe"), "Title"))
	v.add_child(rows)
	UIManager.show_modal(v, true)


func _reset_boxing() -> void:
	UIManager.close_all_modals()
	league.generate(randi())
	_member = 0
	group = 2
	_preparing = 0
	opp = 0
	pick = 10
	_navigate("choose")


# --- Torneio -------------------------------------------------------------------------------------

const CUP_PATH := "user://boxe_torneio.json"


## Chave: o primeiro contra o último, e os dois primeiros só se encontram na final.
static func cup_draw(ids: Array) -> Array:
	var order: Array = [0,7,3,4,1,6,2,5] if ids.size() == 8 else [0,3,1,2]
	var first := []
	for i in range(0, order.size(), 2):
		first.append({"a":int(ids[order[i]]),"b":int(ids[order[i+1]]),"w":0,"how":""})
	return [first]


func _cup_start() -> void:
	var ids: Array = (league.ladder[group] as Array).slice(0,_cup_size)
	cup = {"world":league.w.seed,"div":group,"size":_cup_size,"rounds":_cup_rounds,"stages":cup_draw(ids)}
	_cup_save()
	refresh()
	scroll_to_top()


## Próxima luta sem resultado: [fase, índice] ou [] quando o torneio acabou.
func _cup_next() -> Array:
	var stages: Array = cup.stages
	for si in stages.size():
		for mi in (stages[si] as Array).size():
			if int(stages[si][mi].w) == 0:
				return [si,mi]
	return []


func _cup_champion() -> int:
	var stages: Array = cup.get("stages",[])
	if stages.is_empty() or (stages[-1] as Array).size() != 1:
		return 0
	return int(stages[-1][0].w)


func _cup_row(si: int, mi: int) -> Dictionary:
	var m: Dictionary = cup.stages[si][mi]
	var fa := league.w.fighter(int(m.a))
	var fb := league.w.fighter(int(m.b))
	var final_bout := (cup.stages[si] as Array).size() == 1
	var row := league.quote(fa.id,fb.id)
	row.rounds = mini(int(cup.rounds) + (2 if final_bout else 0), int(League.DIVISIONS[int(cup.div)][3]))
	row.title = final_bout
	row.stage = "title" if final_bout else "ranked"
	row.belts = []
	row.unify = false
	row.cup = "final" if final_bout else "fase"
	row.seed = randi()
	row.red = fa.to_dict()
	row.blue = fb.to_dict()
	row.plans = []
	row.week = league.w.week
	return row


## Guarda o resultado e, fechada a fase, monta a seguinte com os vencedores lado a lado.
func _cup_result(si: int, mi: int, result: Dictionary) -> void:
	if cup.is_empty() or si >= (cup.stages as Array).size():
		return
	var m: Dictionary = cup.stages[si][mi]
	if int(m.w) != 0:
		return
	var side := int(result.get("winner",-1))
	if side < 0:
		# Empate não elimina ninguém no boxe; no torneio passa quem está acima no ranking.
		side = 0 if league.rank_of(int(m.a)) < league.rank_of(int(m.b)) else 1
		m.how = I18n.t("Empate, passa o de ranking melhor")
	else:
		m.how = "%s R%d" % [String(result.method),int(result.round)]
	m.w = int(m.a) if side == 0 else int(m.b)
	var stage: Array = cup.stages[si]
	var closed := true
	for item: Dictionary in stage:
		closed = closed and int(item.w) != 0
	if closed and stage.size() > 1:
		var next := []
		for i in range(0,stage.size(),2):
			next.append({"a":int(stage[i].w),"b":int(stage[i+1].w),"w":0,"how":""})
		(cup.stages as Array).append(next)
	_cup_save()


func _cup_watch() -> void:
	var at := _cup_next()
	if at.is_empty():
		return
	UIManager.push("boxing_fight",{"league":league,"row":_cup_row(at[0],at[1]),"mode":"friendly","path":_write_path,
		"done":func(result: Dictionary): _cup_result(at[0],at[1],result)})


func _cup_sim(all := false) -> void:
	var at := _cup_next()
	while not at.is_empty():
		_cup_result(at[0],at[1],league.open_match(_cup_row(at[0],at[1])).run_all())
		at = _cup_next() if all else []
	refresh()


func _cup_drop() -> void:
	cup = {}
	if FileAccess.file_exists(CUP_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(CUP_PATH))
	refresh()
	scroll_to_top()


func _cup_save() -> void:
	var file := FileAccess.open(CUP_PATH,FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(cup))
		file.close()


## Só volta o torneio do mesmo circuito, com os mesmos atletas ainda na categoria.
func _cup_load() -> void:
	if not cup.is_empty() or not FileAccess.file_exists(CUP_PATH):
		return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(CUP_PATH))
	if not data is Dictionary or int(data.get("world",-1)) != league.w.seed or not data.get("stages") is Array:
		return
	var d := int(data.get("div",-1))
	var size := int(data.get("size",0))
	if d < 0 or d >= league.ladder.size() or not CupSheet.NAMES.has(size) or (data.stages as Array).is_empty():
		return
	var stages := []
	var expect := size / 2
	for stage: Variant in data.stages:
		if not stage is Array or (stage as Array).size() != expect:
			return
		var clean := []
		for m: Variant in stage:
			if not m is Dictionary:
				return
			var item := {"a":int(m.get("a",0)),"b":int(m.get("b",0)),"w":int(m.get("w",0)),"how":String(m.get("how",""))}
			if not (league.ladder[d] as Array).has(item.a) or not (league.ladder[d] as Array).has(item.b) or not item.w in [0,item.a,item.b]:
				return
			clean.append(item)
		stages.append(clean)
		expect /= 2
	cup = {"world":league.w.seed,"div":d,"size":size,"rounds":clampi(int(data.get("rounds",6)),4,10),"stages":stages}

func _cup_page(c: VBoxContainer) -> void:
	_cup_load()
	if cup.is_empty():
		_cup_setup(c)
		return
	var d := int(cup.div)
	var at := _cup_next()
	var run := CupSheet.new(league.w, cup, league.player)
	var champion := _cup_champion()
	var look_wide := HubKit.wide() and not champion
	var bracket := Bracket.new(run, content_width() * (0.60 if look_wide else (0.36 if HubKit.wide() else 1.0)) - 36.0, {}, FightPoster.INK, league.w, 410.0)
	bracket.chosen.connect(func(m: Dictionary): BoxKit.compare(league.w.fighter(int(m.a)), league.w.fighter(int(m.b))))
	var sheet := PaperSheet.of(bracket)
	if champion:
		var f := league.w.fighter(champion)
		var poster := BoxKit.solo(league, f, I18n.t("Campeã do torneio") if f.is_female() else I18n.t("Campeão do torneio"), "%s · %s" % [BoxKit.weight(d), String(cup.stages[-1][0].how)], 0.44)
		HubKit.arrange(c, [[HubKit.LOOK, poster], [HubKit.ACT, sheet]])
		DuelSheet.answers(footer(), [[I18n.t("Novo torneio"), "PrimaryButton", _cup_drop]])
		return
	var m: Dictionary = cup.stages[at[0]][at[1]]
	var next := _cup_row(at[0], at[1])
	var poster := BoxKit.duel(league.w, league.w.fighter(int(m.a)), league.w.fighter(int(m.b)), func(_side: int): BoxKit.compare(league.w.fighter(int(m.a)), league.w.fighter(int(m.b))), 0.36, true, 0.62)
	poster.set_night(BoxKit.look(), run.stage_name(at[0]), "", "", BoxKit.foot(d, int(next.rounds)))
	HubKit.arrange(c, [[HubKit.ACT, poster], [HubKit.LOOK, sheet], [HubKit.ACT, HubKit.index([
		ProgrammeLine.make(I18n.t("Simular até o fim"), "", _cup_sim.bind(true)),
		ProgrammeLine.make(I18n.t("Encerrar o torneio"), "", _cup_drop)])]])
	DuelSheet.answers(footer(), [[I18n.t("Simular"), "GhostButton", _cup_sim.bind(false)], [I18n.t("Assistir"), "PrimaryButton", _cup_watch]])


func _cup_setup(c: VBoxContainer) -> void:
	var people: Array = (league.ladder[group] as Array).slice(0, _cup_size).map(func(id: int) -> Fighter: return league.w.fighter(id))
	var mine := league.w.fighter(league.player) if league.player else null
	var poster := CrowdPoster.make(league.w, people, mine if people.has(mine) else null, I18n.t("Torneio"), BoxKit.look(), [BoxKit.weight(group), I18n.t("%d boxeadores") % people.size()], I18n.t("Tudo na mesma noite"))
	BoxKit.tall(poster, 0.48)
	var rows := OptionList.new()
	rows.add(_weight_row(_all_weights))
	rows.add(OptionRow.pick(I18n.t("Boxeadores"), [[4, "4"], [8, "8"]], _cup_size, func(n: int):
		_cup_size = n
		refresh()))
	rows.add(OptionRow.pick(I18n.t("Rounds"), [[4, "4"], [6, "6"], [8, "8"]], _cup_rounds, func(n: int): _cup_rounds = n, I18n.t("A final tem dois a mais.")))
	HubKit.arrange(c, [[HubKit.LOOK, poster], [HubKit.ACT, rows]])
	DuelSheet.answers(footer(), [[I18n.t("Começar torneio"), "PrimaryButton", _cup_start]])


func _file(reading: bool) -> void:
	var folder := OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS).path_join("NoiteDeLuta")
	var file := "cagepulse-boxe.cpb"
	if DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE):
		var mode := DisplayServer.FILE_DIALOG_MODE_OPEN_FILE if reading else DisplayServer.FILE_DIALOG_MODE_SAVE_FILE
		DisplayServer.file_dialog_show("Importar boxe" if reading else "Exportar boxe",folder,"" if reading else file,false,mode,PackedStringArray(),func(ok:bool, paths:PackedStringArray,_filter:int):
			if ok and not paths.is_empty() and is_inside_tree():
				_copy(reading,paths[0]))
	else:
		DirAccess.make_dir_recursive_absolute(folder)
		_copy(reading,folder.path_join(file))


func _copy(reading: bool, path: String) -> void:
	if not reading:
		UIManager.info("Boxe","Cópia salva em " + path if league.export_copy(path) else "Não foi possível exportar o arquivo.")
		return
	var imported := League.new()
	if not imported.restore(path,false):
		UIManager.info("Boxe","Escolha um arquivo .cpb válido.")
		return
	UIManager.confirm("Importar boxe","Substituir a carreira de boxe por %s?" % imported.w.fighter(imported.player).display_name(),"Importar",func():
		league = imported
		_member = 0
		_preparing = 0
		opp = 0
		_save()
		_navigate("camp"))
