extends BaseScreen
## A Chamada: da primeira luta no circuito regional à defesa do cinturão, em oito capítulos. A história não usa os
## espaços de carreira, e só o motor dela (`campaign_run.gd`) avança o capítulo ou paga uma luta.
const Run := preload("res://scripts/systems/campaign_run.gd")
const Film := preload("res://scripts/ui/components/campaign_film.gd")
const Night := preload("res://scripts/systems/fight_night.gd")
const Studio := preload("res://scripts/ui/components/physique_studio.gd")
const DIVS := ["M57", "M61", "M66", "M70", "M77", "M84", "M93", "M120", "F52", "F57", "F61", "F66"]
const BASES := ["mma", "boxe", "muay_thai", "wrestling", "bjj", "kickboxing", "judo", "sambo"]
const RESULTS := {"win": "Vitória", "loss": "Derrota", "draw": "Empate", "nc": "Sem resultado"}
## O que se lê no atleta, na ordem do cartaz.
const MARKS := ["maos", "queda", "finalizacao", "cardio"]
## Onde a história parou, no programa dos capítulos.
const NOW := {"opening": "Na academia", "offer": "Propostas", "camp": "Treino", "weigh": "Pesagem", "fight": "Noite da luta", "after": "Depois da luta", "recap": "Resultado"}
## Fases contadas em cena, com a tela inteira para a imagem.
const FILMED := ["opening", "weigh", "after", "end"]
const PETROL := Color("#2A6A70")

var _run: Run
var _live: GameWorld
## Um mundo vazio, só para os retratos: os atletas da campanha vivem no arquivo dela.
var _desk := GameWorld.new()
var _film: Film
var _page := "cover"
var _auto := true
var _dirty := false
var _opening_fight := false
var _view := "octagon3d"
var _walk := true
var _saving_problem := false
var _poster: MatchPoster

# O atleta que está sendo criado.
var _pick_seed := 42416
var _division := "M77"
var _base := "boxe"
var _nation := "BRA"
var _custom := []
## O visual feito no criador. Trocar o país, a base ou a categoria não o desfaz; sortear outro atleta, sim.
var _visual := {}
var _victory := 0
var _physique := 0
var _newcomer: Fighter
var _rows := {}

# A proposta que está no cartaz.
var _deal := 0
var _offers: Array[PaperRow] = []
var _terms: VBoxContainer
var _tape: VBoxContainer


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = I18n.t("Campanha")
	show_nav = false
	show_money = false
	intro_enabled = false
	max_content_width = 1700.0
	_view = ModeKit.view_now()
	_walk = not AppSettings.reduce_motion
	_auto = not AppSettings.reduce_motion
	_run = Run.restore()
	_saving_problem = _run == null and FileAccess.file_exists(Run.FILE)
	_page = "create" if _run == null else "cover"
	_cast()


func on_show() -> void:
	_opening_fight = false
	if _live != null:
		# A chamada da tela da luta normalmente já salvou o desfecho. Este caminho também atende à volta direta de
		# uma exibição.
		if _run.state.phase == "fight":
			_settled(_live)
		_live = null
		_page = "run"
	refresh()


func on_hide() -> void:
	if is_instance_valid(_film):
		_auto = _film._auto
	if _dirty:
		_save()


func _leave() -> void:
	if _dirty and not _save():
		UIManager.confirm(I18n.t("Sair sem salvar?"), I18n.t("O jogo não conseguiu gravar a última etapa. Cancele para tentar salvar de novo."), I18n.t("Sair sem salvar"), UIManager.back, true)
	else:
		UIManager.back()


func editor_back() -> bool:
	if _page == "cover" or _run == null:
		_leave()
	else:
		_show_page("cover")
	return true


func _show_page(next: String) -> void:
	_page = next
	_scroll_node.scroll_vertical = 0
	refresh()


# --- A tela -------------------------------------------------------------------------------------

func refresh() -> void:
	if not is_inside_tree():
		return
	# Girar o celular não consome falas nem escolhe respostas.
	var carry := {}
	if is_instance_valid(_film):
		_auto = _film._auto
		if _page == "run" and _film._running:
			carry = {"line": _film._line, "answer": _film._reply, "waiting": _film._waiting}
		_film.queue_free()
		remove_child(_film)
	_film = null
	var c := reset()
	_rows.clear()
	_offers.clear()
	var phase := String(_run.state.phase) if _run != null else ""
	var filmed := _page == "run" and phase in FILMED
	(get_node("Body") as Control).visible = not filmed
	show_top = not filmed
	screen_title = I18n.t("Campanha")
	match _page:
		"cover":
			_cover(c)
		"create":
			_create(c)
		"credits":
			_credits(c)
		"run":
			match phase:
				"offer":
					_proposals(c)
				"camp":
					_training(c)
				"fight":
					_card(c)
				"recap":
					_recap(c)
				_:
					_play(carry)
	if _dirty:
		_unsaved(c)
	if UIManager.current() == self:
		UIManager.refresh_chrome()


## O desenho da tela não está no mundo da carreira: nada a comparar na volta.
func _stamp() -> String:
	return ""


func _save() -> bool:
	_dirty = not _run.save()
	return not _dirty


func _retry() -> void:
	_save()
	refresh()


func _unsaved(c: VBoxContainer) -> void:
	var line := ProgrammeLine.make(I18n.t("Falha ao salvar"), I18n.t("Tentar de novo"), _retry, UIColors.RED)
	if not is_instance_valid(_film):
		c.add_child(line)
		c.move_child(line, 0)
		return
	line.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	line.custom_minimum_size.x = 480.0
	line.grow_horizontal = Control.GROW_DIRECTION_BOTH
	line.position.y = 84.0
	_film.add_child(line)


func _commit(ok: bool) -> void:
	if not ok:
		UIManager.toast(I18n.t("Não foi possível concluir a etapa."))
		return
	_save()
	_show_page("run")


func _next_phase(reply := "") -> void:
	if _run.state.phase == "end":
		_show_page("credits")
		return
	_commit(_run.advance(reply))


func _play(carry: Dictionary) -> void:
	_film = Film.new()
	_film.setup(_run, _auto)
	_film.leave.connect(_show_page.bind("cover"))
	_film.finished.connect(_next_phase)
	add_child(_film)
	if not carry.is_empty():
		if carry.waiting or carry.answer != "":
			_film._choices()
			for opt: Dictionary in _film._replies:
				if opt.id == carry.answer:
					_film._answer(opt)
					break
		if not carry.waiting:
			_film._line = clampi(carry.line, 0, _film._scene.lines.size() - 1)
			_film._show_line(_film._scene.lines[_film._line])
	if not carry.get("waiting", false):
		_film._focus_visible.call_deferred(_film._more)


# --- Peças --------------------------------------------------------------------------------------

## A tinta de cada noite: petróleo no circuito regional, a da seletiva e, com o contrato, a da liga.
static func _ink(deal: Dictionary) -> Dictionary:
	if String(deal.comp) == "regional":
		return {"stripe": PETROL, "c1": PETROL, "c2": FightPoster.INK}
	var w := Night.create(0, 1, 1, false)
	var ev: FightEvent = w.events.values()[0]
	ev.tier = 1 if deal.comp == "ufc:dwcs" else 2
	ev.kind = "dwcs" if deal.comp == "ufc:dwcs" else ""
	ev.ppv = deal.comp == "ufc"
	ev.name = deal.event
	return OrgLook.of_event(w, ev)


func _tall(p: Control, upright: float) -> void:
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.custom_minimum_size.y = clampf(HubKit.free_height(), 290.0, 900.0) if HubKit.wide() else clampf(UILayout.viewport.y * upright, 400.0, 640.0)


## O atleta do jogador contra `foe`, na noite de `deal`.
func _duel(foe: Fighter, deal: Dictionary, upright := 0.44) -> MatchPoster:
	var p := MatchPoster.table()
	_tall(p, upright)
	p.seat(0, _desk, _run.hero())
	p.seat(1, _desk, foe)
	p.mine = 0
	_dress(p, deal)
	p.touched.connect(func(_side: int): ModeKit.Compare.open([p.a, p.b]))
	return p


func _dress(p: MatchPoster, deal: Dictionary) -> void:
	var name_ := String(deal.event).get_slice(" · ", 0)
	p.set_night(_ink(deal), name_, ModeKit.Show.arena_name(int(deal.arena)), String(deal.city), "%s · %s" % [
		I18n.t("Cinturão") if deal.belt else Matchmaker.division_short(_run.hero().division), I18n.t("%d rounds") % int(deal.rounds)])


## Só o atleta, com o que ele sabe fazer.
func _solo(f: Fighter, look_: Dictionary, head: String, low: String, upright := 0.44) -> MatchPoster:
	var p := MatchPoster.table(true)
	_tall(p, upright)
	_dress_solo(p, f, look_, head, low)
	return p


func _dress_solo(p: MatchPoster, f: Fighter, look_: Dictionary, head: String, low: String) -> void:
	p.marks = MARKS.map(func(key: String) -> Array: return [Fighter.ATTR_NAMES[key], f.a(key)])
	p.seat(0, _desk, f)
	p.set_night(look_, head, "", "", low)


static func _style(key: String) -> String:
	return I18n.t("MMA") if key == "mma" else I18n.t(Styles.name(key))


func _answers(list: Array) -> void:
	DuelSheet.answers(footer(), list)
	(footer().find_children("*", "Button", true, false).back() as Button).name = "PCDefault"


func _position(rank: int) -> String:
	if rank < 0:
		return I18n.t("Campeã" if _run.hero().is_female() else "Campeão")
	return Fmt.ordinal(rank) if rank > 0 else (I18n.t("Sob contrato") if _run.state.signed else I18n.t("Regional"))


static func _how(row: Dictionary) -> String:
	if row.result in ["draw", "nc"]:
		return I18n.t(RESULTS[row.result])
	return "%s R%d" % [I18n.tc("campanha", {"FIN": "Finalização", "KO": "Nocaute", "TKO": "Nocaute técnico"}[row.method]), row.round] if row.method in ["FIN", "KO", "TKO"] else I18n.t("Decisão")


static func _tone(row: Dictionary) -> Color:
	return {"win": UIColors.GREEN, "loss": UIColors.RED}.get(row.result, UIColors.MUTED)


# --- A capa e o programa dos oito capítulos ------------------------------------------------------

func _cover(c: VBoxContainer) -> void:
	var hero := _run.hero()
	if String(_run.state.phase) in ["camp", "weigh", "fight"]:
		_poster = _duel(_run.rival(), _run.event(), 0.40)
	else:
		var deal := _run.event()
		_poster = _solo(hero, _ink(deal), I18n.t("A Chamada"), Matchmaker.division_short(hero.division), 0.40)
	var lines := []
	if _run.recovered:
		lines.append(DuelSheet.warn(I18n.t("Abrimos a cópia de segurança.")))
	HubKit.arrange(c, [[HubKit.LOOK, _poster]] + lines.map(func(n: Control) -> Array: return [HubKit.ACT, n]) + [[HubKit.ACT, _road()]])
	_answers([[I18n.t("Nova campanha"), "GhostButton", _begin], [I18n.t("Continuar"), "PrimaryButton", _show_page.bind("run")]])


## Os oito capítulos como o programa de uma noite: como acabou cada luta, onde a história está e o que falta.
func _road() -> Control:
	var v := UIKit.vbox(0)
	var at: int = _run.state.stage
	var over: bool = _run.state.phase == "end"
	for i in Run.TITLES.size():
		var last := {}
		for row: Dictionary in _run.state.log:
			if int(row.stage) == i:
				last = row
		var words := I18n.t(Run.TITLES[i])
		if i == at and not over and _run.state.phase != "recap":
			var here := ProgrammeLine.make(words, I18n.t(NOW.get(_run.state.phase, "")), _show_page.bind("run"))
			here.chosen = true
			v.add_child(here)
			continue
		var rival := String(last.get("rival", "")).get_slice(" ", String(last.get("rival", "")).get_slice_count(" ") - 1)
		var line := ProgrammeLine.make(words, "%s, %s" % [rival, _how(last)] if not last.is_empty() else "", Callable(), _tone(last) if not last.is_empty() else UIColors.MUTED)
		if last.is_empty():
			line.modulate.a = 0.45
		v.add_child(line)
	v.add_child(ProgrammeLine.make(I18n.t("Cartel"), _run.hero().record_text(), _archive))
	return v


## O cartel inteiro numa folha, com o que a campanha já rendeu.
func _archive() -> void:
	var v := UIKit.vbox(UITokens.S3)
	v.custom_minimum_size.x = 600
	var hero := _run.hero()
	v.add_child(UIKit.label(hero.display_name(), "Title", true))
	v.add_child(DuelSheet.facts([[I18n.t("Cartel"), hero.record_text()], [I18n.t("Ranking"), _position(_run.state.rank)],
		[I18n.t("Fãs"), Fmt.thousands(_run.state.fans)], [I18n.t("Ganhos"), Fmt.money(_run.state.cash)]]))
	if _run.state.log.is_empty():
		v.add_child(UIKit.label(I18n.t("Nenhuma luta ainda."), "Muted", true))
	var list := UIKit.vbox(0)
	for i in range(_run.state.log.size() - 1, -1, -1):
		var row: Dictionary = _run.state.log[i]
		list.add_child(ProgrammeLine.say(row.rival, _how(row), Callable(), "%s, %s" % [row.event, Fmt.money(row.pay)], _tone(row)))
	v.add_child(list)
	UIManager.show_modal(v, true)


# --- O atleta -----------------------------------------------------------------------------------

func _begin() -> void:
	_pick_seed = randi()
	_custom = []
	_visual = {}
	_cast()
	_show_page("create")


## Monta o atleta com as escolhas da folha.
func _cast() -> void:
	_newcomer = Run.prospect(_pick_seed, _division, _base, _nation)
	if _visual.get("sex", "") == _newcomer.sex:
		_newcomer.look = (_visual.look as Dictionary).duplicate(true)
		_newcomer.look0 = (_visual.look0 as Dictionary).duplicate(true)
		_newcomer.face_seed = _visual.semente
		_newcomer.eth = _visual.eth
		Workshop.set_card(_newcomer, _visual.ficha)
		VisualIdentity.sync(_newcomer)
	_newcomer.look["victory"] = _victory
	_newcomer.look["physique"] = _physique
	if not _custom.is_empty():
		_newcomer.first = _custom[0]
		_newcomer.last = _custom[1]
		_newcomer.family_first = false


func _create(c: VBoxContainer) -> void:
	_poster = _solo(_newcomer, _ink({"comp": "regional"}), I18n.t("A Chamada"), Matchmaker.division_short(_division))
	_poster.touched.connect(func(_side: int): _body_studio())
	var list := OptionList.new()
	_rows.name = list.add(OptionRow.go(I18n.t("Nome"), _name_sheet))
	_rows.nation = list.add(OptionRow.go(I18n.t("País"), _pick_nation))
	_rows.division = list.add(OptionRow.go(I18n.t("Categoria"), _pick_division))
	_rows.base = list.add(OptionRow.pick(I18n.t("Base"), BASES.map(func(key: String) -> Array: return [key, _style(key)]), _base, func(key: String):
		_base = key
		_regenerate()))
	_rows.physique = list.add(OptionRow.go(I18n.t("Físico"), _body_studio))
	_rows.physique.name = "Physique"
	list.add(OptionRow.go(I18n.t("Visual"), _open_visual)).name = "Visual"
	_rows.victory = list.add(OptionRow.go(I18n.t("Comemoração"), _pick_victory))
	_rows.victory.name = "Victory"
	HubKit.arrange(c, [[HubKit.LOOK, _poster], [HubKit.ACT, DuelSheet.warn(I18n.t("Não foi possível ler a campanha salva.")) if _saving_problem else null], [HubKit.ACT, list]])
	_answers([[I18n.t("Sortear"), "GhostButton", _shuffle], [I18n.t("Começar"), "PrimaryButton", _start]])
	_reprint()


func _regenerate() -> void:
	_cast()
	if _page == "create" and not _rows.is_empty():
		_reprint()
	else:
		_show_page("create")


## Reimprime o cartaz e os valores da folha, sem refazer a tela.
func _reprint() -> void:
	_dress_solo(_poster, _newcomer, _ink({"comp": "regional"}), I18n.t("A Chamada"), Matchmaker.division_short(_division))
	var said := {"name": _newcomer.display_name(), "nation": DataDB.nation_name(_nation), "division": Matchmaker.division_short(_division),
		"physique": I18n.t(AthleteAnatomy.PHYSIQUES[_physique]), "victory": I18n.t(RosterLook.VICTORIES[_victory])}
	for key: String in said:
		var row: OptionRow = _rows[key]
		row.values = [[0, said[key]]]
		row.set_value(0)
	(_rows.base as OptionRow).set_value(_base)


func _shuffle() -> void:
	_pick_seed = randi()
	_custom = []
	_visual = {}
	_regenerate()


func _pick_nation() -> void:
	PickSheet.open("País", DataDB.fight_nations().keys().map(func(key: String) -> Array: return [key, DataDB.nation_name(key)]), _nation, func(key: String):
		_nation = key
		_regenerate())


func _pick_division() -> void:
	PickSheet.open("Categoria", DIVS.map(func(key: String) -> Array: return [key, Matchmaker.division_short(key), Fmt.kg(float(DataDB.division(key).limit_kg))]), _division, func(key: String):
		_division = key
		_regenerate())


func _pick_victory() -> void:
	var items := []
	for i in RosterLook.VICTORIES.size():
		items.append([str(i), RosterLook.VICTORIES[i]])
	PickSheet.open("Comemoração", items, str(_victory), func(key: String):
		_victory = key.to_int()
		_regenerate())


func _body_studio() -> void:
	Studio.new().open(_desk, _newcomer, _set_body)


## Altura e peso saem da categoria.
func _open_visual() -> void:
	UIManager.push("look", {"id": _newcomer.id, "sample": Workshop.double_of(_newcomer), "desk": _desk, "measured": true, "accept": func(made: Fighter):
		_visual = {"sex": made.sex, "look": made.look.duplicate(true), "look0": made.look0.duplicate(true), "ficha": Workshop.card_of(made), "semente": made.face_seed, "eth": made.eth}
		_regenerate()})


func _set_body(index: int) -> void:
	_physique = index
	_regenerate()


func _name_sheet() -> void:
	var form := UIKit.vbox(UITokens.S3)
	form.custom_minimum_size.x = 560
	form.add_child(UIKit.label(I18n.t("Nome de luta"), "Title"))
	var fields := []
	for pair: Array in [[I18n.t("Nome"), _newcomer.first], [I18n.t("Sobrenome"), _newcomer.last]]:
		var edit := LineEdit.new()
		edit.placeholder_text = pair[0]
		edit.text = pair[1]
		edit.max_length = 22
		edit.custom_minimum_size.y = 60
		fields.append(edit)
		form.add_child(edit)
	form.add_child(UIKit.button(I18n.t("Confirmar"), "PrimaryButton", func():
		var first: String = fields[0].text.strip_edges()
		var last: String = fields[1].text.strip_edges()
		if first.is_empty() or last.is_empty():
			UIManager.toast(I18n.t("Preencha o nome e o sobrenome."))
			return
		_custom = [first, last]
		UIManager.close_modal()
		_regenerate()))
	UIManager.show_modal(form)


func _start() -> void:
	if _run != null or _saving_problem:
		UIManager.confirm(I18n.t("Substituir campanha?"), I18n.t("A nova história ocupará o lugar da anterior. As carreiras continuam em seus espaços."), I18n.t("Começar de novo"), _start_now, true)
	else:
		_start_now()


func _start_now() -> void:
	var fresh: Run = Run.create(_newcomer, _pick_seed)
	if fresh == null or not fresh.save():
		UIManager.toast(I18n.t("Não foi possível salvar a campanha."))
		return
	_dirty = false
	_saving_problem = false
	_run = fresh
	_deal = 0
	_show_page("run")


# --- As duas propostas --------------------------------------------------------------------------

func _proposals(c: VBoxContainer) -> void:
	screen_title = _run.title()
	var deals := _run.options()
	_poster = _duel(_run.opponent(_deal), deals[_deal])
	var v := UIKit.vbox(0)
	for i in deals.size():
		var info: Dictionary = deals[i]
		var row := PaperRow.of(_desk, _run.opponent(i), _take.bind(i))
		row.name = "ShortNotice" if i == 1 else "FullCamp"
		row.under = info.title
		row.side = Fmt.money(info.pay)
		row.low = I18n.t("%d semanas") % info.weeks
		row.loud = info.risk
		row.chosen = i == _deal
		_offers.append(row)
		v.add_child(row)
	_terms = UIKit.vbox(10)
	HubKit.arrange(c, [[HubKit.LOOK, _poster], [HubKit.ACT, PaperSheet.of(v)], [HubKit.ACT, _terms], [HubKit.ACT, _extras(true, 0)]])
	_fill_terms(deals[_deal])
	_answers([[I18n.t("Aceitar a proposta"), "PrimaryButton", _accept]])


func _fill_terms(info: Dictionary) -> void:
	UIKit.clear(_terms)
	_terms.add_child(UIKit.label(info.desc, "", true))
	_terms.add_child(DuelSheet.facts([[I18n.tc("campanha", "Se vencer"), "+ " + Fmt.money(info.pay)], [I18n.t("Público"), Fmt.thousands(info.fans)]]))


func _take(i: int) -> void:
	if i == _deal:
		return
	_deal = i
	for k in _offers.size():
		_offers[k].chosen = k == i
	var info: Dictionary = _run.options()[i]
	_poster.seat(1, _desk, _run.opponent(i))
	_dress(_poster, info)
	_fill_terms(info)
	if is_instance_valid(_tape):
		UIKit.clear(_tape)
		_tape.add_child(ModeKit.compare(_poster.a, _poster.b, 0))


func _accept() -> void:
	_commit(_run.choose(_deal))


## O que serve a qualquer etapa antes da luta: os dois lado a lado e o cartel.
func _extras(room := true, facts := 1) -> Control:
	var v := UIKit.vbox(UITokens.S3)
	if room and AppSettings.only_3d():
		_tape = UIKit.vbox(0)
		_tape.add_child(ModeKit.compare(_poster.a, _poster.b, facts))
		v.add_child(_tape)
	else:
		v.add_child(HubKit.index([ModeKit.compare_line(_poster.a, _poster.b), ProgrammeLine.make(I18n.t("Cartel"), _run.hero().record_text(), _archive)]))
	return v


# --- O treino -----------------------------------------------------------------------------------

func _training(c: VBoxContainer) -> void:
	screen_title = I18n.t("Treino")
	screen_subtitle = ""
	var deal := _run.event()
	_poster = _duel(_run.rival(), deal, 0.34)
	var v := UIKit.vbox(0)
	var camps := _run.camps()
	for i in camps.size():
		var camp: Dictionary = camps[i]
		var worn := roundi(camp.fatigue)
		var row := AnswerRow.make(camp.title, camp.desc, _pick_camp.bind(i), [[String(camp.effect).get_slice(" · ", 0).trim_prefix("+"), true]],
			I18n.t("Desgaste %d%%") % worn, UIColors.GREEN if worn < 10 else (UIColors.RED if worn > 30 else Color(0, 0, 0, 0)))
		row.name = "PCDefault" if i == 0 else "Camp%d" % i
		v.add_child(row)
	HubKit.arrange(c, [[HubKit.LOOK, _poster], [HubKit.ACT, DuelSheet.facts([[I18n.t("Até a luta"), I18n.t("%d semanas") % deal.weeks], [I18n.t("Desgaste agora"), "%d%%" % roundi(_run.state.fatigue)]])],
		[HubKit.ACT, v], [HubKit.ACT, _extras(false)]])


func _pick_camp(i: int) -> void:
	_commit(_run.train(i))


# --- A noite da luta ----------------------------------------------------------------------------

func _card(c: VBoxContainer) -> void:
	screen_title = _run.title()
	var deal := _run.event()
	_poster = _duel(_run.rival(), deal, 0.52)
	var list := OptionList.new()
	if not AppSettings.no_rigs:
		list.add(ModeKit.camera(_view, func(key: Variant): _view = str(key)))
		if not AppSettings.reduce_motion:
			list.add(OptionRow.toggle(I18n.t("Entrada dos atletas"), _walk, func(on: bool): _walk = on))
	var worn := roundi(_run.state.fatigue)
	HubKit.arrange(c, [[HubKit.LOOK, _poster], [HubKit.ACT, list], [HubKit.ACT, DuelSheet.facts([
		[I18n.t("Desgaste"), "%d%%" % worn if worn > 0 else "", UIColors.RED if worn > 30 else UIColors.TEXT],
		[I18n.t("Rivalidade"), "%d%%" % int(_run.state.rivalry) if int(_run.state.rivalry) > 0 else ""]])], [HubKit.ACT, _extras()]])
	_answers([[I18n.t("Assistir"), "GhostButton", _fight.bind(-1)], [I18n.t("Lutar"), "PrimaryButton", _fight.bind(0)]])
	(footer().find_children("*", "Button", true, false).front() as Button).name = "Watch"


func _fight(side: int) -> void:
	if _opening_fight or _run.state.phase != "fight":
		return
	if _dirty and not _save():
		refresh()
		return
	_live = _run.card_for()
	if _live == null or _live.bouts.is_empty():
		UIManager.toast(I18n.t("Não foi possível montar o combate."))
		return
	_opening_fight = true
	UIManager.push("fight", {"exhibition": _live, "bout": _live.bouts.keys()[0], "spectator": true, "control": side,
		"view": _view, "campaign_walk": _walk, "campaign_result": _settled})


func _settled(w: GameWorld) -> void:
	if _live == w and _run.state.phase == "fight" and _run.record(w):
		if not _save():
			UIManager.toast(I18n.t("Falha ao salvar a campanha. Volte à campanha para tentar de novo."))


# --- O resultado --------------------------------------------------------------------------------

func _recap(c: VBoxContainer) -> void:
	var row: Dictionary = _run.state.log.back()
	screen_title = I18n.t(RESULTS[row.result])
	var deal := _run.event()
	var poster := FightPoster.of_pair(_desk, _run.hero(), _run.rival(), String(deal.event).get_slice(" · ", 0), _how(row), _ink(deal))
	poster.date = ModeKit.Show.arena_name(int(deal.arena))
	poster.place = String(deal.city)
	poster.won = {"win": 0, "loss": 1}.get(row.result, -1)
	_tall(poster, 0.46)
	var facts := [[I18n.t("Bolsa"), Fmt.money(row.pay - row.bonus)], [I18n.t("Bônus"), Fmt.money(row.bonus) if row.bonus > 0 else "", UIColors.GREEN],
		[I18n.t("Novos fãs"), "+ " + Fmt.thousands(row.fans)], [I18n.t("Ranking"), _position(row.rank)]]
	var warning := ""
	if _run.state.losses == 2:
		warning = I18n.t("Duas derrotas seguidas. Outra derrota encerra a campanha.")
	elif _run.state.losses < 3 and not (row.stage == 7 and row.result == "win"):
		facts.append([I18n.t("Descanso"), I18n.t("%d semanas") % row.get("rest", 0)])
	HubKit.arrange(c, [[HubKit.LOOK, poster], [HubKit.ACT, DuelSheet.facts(facts)], [HubKit.ACT, DuelSheet.warn(warning, UIColors.RED) if warning != "" else null],
		[HubKit.ACT, _road() if AppSettings.only_3d() else HubKit.index([ProgrammeLine.make(I18n.t("Cartel"), _run.hero().record_text(), _archive)])]])
	_answers([[I18n.t("Continuar"), "PrimaryButton", _next_phase]])


# --- O fim --------------------------------------------------------------------------------------

func _credits(c: VBoxContainer) -> void:
	var hero := _run.hero()
	var held: bool = _run.state.ending == "defended"
	_poster = _solo(hero, _ink(_run.event()), I18n.t("Cinturão defendido") if held else I18n.t("Fim da campanha"), _position(_run.state.rank), 0.40)
	HubKit.arrange(c, [[HubKit.LOOK, _poster], [HubKit.ACT, _road()]])
	_answers([[I18n.t("Nova campanha"), "GhostButton", _begin], [I18n.t("Rever o epílogo"), "PrimaryButton", _show_page.bind("run")]])
