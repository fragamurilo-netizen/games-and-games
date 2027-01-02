extends RefCounted
## A mesa de uma categoria, na presidência. A próxima disputa (ou a eliminatória) se monta ao vivo no cartaz: a página já
## abre com o primeiro da fila que tem data, e trocar o desafiante, a noite ou a bolsa reimprime na hora. A fila é a do
## ranking, e as datas passam pela mesma validação do card manual.

const Impact := preload("res://scripts/systems/career_impact.gd")
## Os jeitos de olhar a categoria que não montam nada: a luta já está marcada.
const BELT := "belt"
const QUAL := "qual"

var w: GameWorld
var div := ""
## title, interim, qualifier, ou uma das duas de cima.
var kind := ""
## Quem está no cartaz.
var picks: Array = []
## Ninguém mexeu ainda: o cartaz abre com uma sugestão.
var fresh := true
var _night := -1
var _mult := 0
var _champ: Fighter
var _interim: Fighter
var _belt: Bout
var _qual: Bout
var _owed := -1
var _screen: BaseScreen
var _frame: VBoxContainer
var _bill: VBoxContainer


func _init(world: GameWorld, division: String) -> void:
	w = world
	div = division
	_read()


## Abre com este desafiante no cartaz (a noite que terminou apontou quem é o próximo).
func propose(id: int) -> void:
	if kind != "title" or id in picks:
		return
	picks = _fixed() + [id]
	if picks.size() > 2:
		picks.resize(2)
	_read()


# --- A lista ------------------------------------------------------------------------------

## Uma linha por categoria, com o que pede decisão na frente. No computador e deitado, o cartaz ao lado mostra a disputa
## da linha em foco.
static func list(screen: BaseScreen, world: GameWorld) -> void:
	var rows: Array = []
	for d: Dictionary in Promotions.divisions(world):
		rows.append(_state(world, String(d.id)))
	rows.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x.order < y.order)
	var show := func(at: String) -> Control: return _framed(new(world, at))
	var page := screen.beside(show.call(String(rows[0].div)) if UILayout.side_by_side() and not rows.is_empty() else null, 1.15)
	var v := UIKit.vbox(0)
	for s: Dictionary in rows:
		var at := String(s.div)
		var go := UIManager.push.bind("org", {"div": at})
		var champ: Fighter = s.champ
		var row := PaperRow.of(world, champ, go) if champ != null else PaperRow.nobody(I18n.t("Vago"), go)
		row.under = String(s.under)
		row.side = String(s.side)
		row.low = String(s.low)
		row.loud = bool(s.loud)
		v.add_child(row)
		if screen.look != null:
			screen.look.follow(row, at, show.bind(at))
	page.add_child(PaperSheet.of(v))


static func _state(world: GameWorld, at: String) -> Dictionary:
	var champ := world.fighter(int(world.champions.get(at, -1)))
	var belt := Org.title_booked(world, at)
	var owed := Org.Eliminators.priority(world, at)
	var idle := maxi(0, world.week - champ.last_fight_week) if champ != null else 0
	var s := {"div": at, "champ": champ, "under": Matchmaker.division_title(at), "side": "", "low": "", "loud": false, "order": 100 - mini(idle, 60)}
	if belt != null:
		s.order = 500 + belt.week
		s.side = GameWorld.fight_date_text(belt.week, false)
		s.low = I18n.t("Contra %s") % world.fighter(belt.other(champ.id)).short_name() if champ != null and belt.has(champ.id) else I18n.t("Disputa marcada")
	elif owed >= 0:
		s.order = -12
		s.loud = true
		s.side = I18n.t("Devendo")
		s.low = I18n.t("%s na vez") % world.fighter(owed).short_name()
	elif champ == null:
		s.order = -8
		s.loud = true
		s.side = I18n.t("Sem data")
	elif Titles.interim_of(world, at) != null:
		s.order = -4
		s.loud = true
		s.side = I18n.t("Unificar")
		s.low = I18n.t("Contra %s") % Titles.interim_of(world, at).short_name()
	elif Titles.champion_out(world, at) != "":
		s.order = 0
		s.loud = true
		s.side = I18n.t("Fora")
		s.low = I18n.t("Cabe um interino")
	elif Org.Eliminators.active(world, at):
		s.order = 4
		s.side = I18n.t("Eliminatória")
		s.low = GameWorld.fight_date_text(Org.Eliminators.bout(world, at).week, false)
	elif champ.bout_id >= 0:
		s.order = 200
		s.side = I18n.t("Com luta")
	else:
		s.side = I18n.t("%d sem.") % idle
		s.low = I18n.t("sem lutar")
		s.loud = idle >= Titles.IDLE_WEEKS
	return s


static func _framed(desk: RefCounted) -> Control:
	var v := UIKit.vbox(0)
	v.add_child(desk.sized(true).open(UIManager.push.bind("org", {"div": desk.div})))
	return v


# --- O que a categoria tem ------------------------------------------------------------------

func _read() -> void:
	_champ = w.fighter(int(w.champions.get(div, -1)))
	_interim = Titles.interim_of(w, div)
	_belt = Org.title_booked(w, div)
	_qual = Org.Eliminators.bout(w, div)
	if _qual != null and _qual.status != "marcada":
		_qual = null
	_owed = Org.Eliminators.priority(w, div)
	var all := _kinds()
	if not all.any(func(k: Array) -> bool: return k[0] == kind):
		kind = all[0][0]
		fresh = true
	if fresh:
		_suggest()
		fresh = false
	var can := _queue().map(func(f: Fighter) -> int: return f.id) + _fixed()
	picks = picks.filter(func(id: int) -> bool: return id in can)


func _kinds() -> Array:
	var out: Array = []
	if _belt != null:
		out.append([BELT, I18n.t("Disputa marcada")])
	else:
		if _interim == null and Titles.champion_out(w, div) != "":
			out.append(["interim", I18n.t("Interino")])
		out.append(["title", I18n.t("Cinturão vago") if _champ == null else (I18n.t("Unificação") if _interim != null else I18n.t("Defesa"))])
	if _qual != null:
		out.append([QUAL, I18n.t("Eliminatória marcada")])
	elif not Org.Eliminators.active(w, div):
		out.append(["qualifier", I18n.t("Eliminatória")])
	return out


func _booked() -> Bout:
	return _belt if kind == BELT else (_qual if kind == QUAL else null)


## Quem não sai do cartaz: o campeão na defesa, o interino na unificação e quem ganhou a vez numa eliminatória.
func _fixed() -> Array:
	var out: Array = []
	if kind == "title" and _champ != null:
		out.append(_champ.id)
	var first := _first()
	if first != null and kind in ["title", "interim"]:
		out.append(first.id)
	return out


func _first() -> Fighter:
	if kind == "title" and _champ != null and _interim != null:
		return _interim
	var f := w.fighter(_owed)
	return f if f != null and w.rank_of(f) <= _limit() else null


func _limit() -> int:
	return 8 if kind == "interim" else (15 if kind == "title" and _champ != null else 10)


func _queue() -> Array:
	if _booked() != null:
		return []
	var out := Rankings.title_queue(w, div, _limit())
	var first := _first()
	if first != null:
		out.erase(first)
		out.push_front(first)
		if kind == "title" and _champ != null:
			return [first]
	return out.filter(func(f: Fighter) -> bool: return not w.is_interim(f)) if kind == "qualifier" else out


## O primeiro da fila que tem data com quem já está no cartaz.
func _suggest() -> void:
	picks = _fixed()
	_night = -1
	if _booked() != null or picks.size() > 1:
		return
	var pool := _queue().filter(func(f: Fighter) -> bool: return f.id not in picks and status(w, f) == "")
	if picks.size() == 1:
		var one := w.fighter(picks[0])
		for f: Fighter in pool:
			if not Impact.dates(w, one, f, kind).is_empty():
				picks.append(f.id)
				return
		return
	for i in pool.size():
		for k in range(i + 1, pool.size()):
			if not Impact.dates(w, pool[i], pool[k], kind).is_empty():
				picks = [pool[i].id, pool[k].id]
				return


## O campeão primeiro; sem campeão, quem está mais alto no ranking.
func _pair() -> Array:
	var two := picks.map(func(id: int) -> Fighter: return w.fighter(id))
	two.sort_custom(func(x: Fighter, y: Fighter) -> bool: return w.rank_of(x) < w.rank_of(y))
	while two.size() < 2:
		two.append(null)
	return two


func _dates() -> Array:
	var two := _pair()
	return Impact.dates(w, two[0], two[1], kind) if two[1] != null and _booked() == null else []


func _event() -> FightEvent:
	var dates := _dates()
	for e: FightEvent in dates:
		if e.id == _night:
			return e
	return dates[0] if not dates.is_empty() else null


## Por que os dois do cartaz não podem se enfrentar agora.
func _why() -> String:
	var two := _pair()
	if two[1] == null or not _dates().is_empty():
		return ""
	var why := Org.division_reason(w, two[0], two[1], kind)
	if why == "":
		why = Matchmaker.face_reason(w, two[0], two[1], kind in ["title", "interim"])
	return why if why != "" else I18n.t("Nenhuma data disponível para os dois no calendário atual.")


static func status(world: GameWorld, f: Fighter) -> String:
	if f.bout_id >= 0:
		return I18n.t("Com luta marcada")
	if not f.injury.is_empty():
		return I18n.t("Lesão · %d sem.") % int(f.injury.get("weeks", 1))
	if Reality.busy(f):
		return I18n.t("No reality")
	return ""


# --- O cartaz -------------------------------------------------------------------------------

func poster() -> FightPoster:
	var b := _booked()
	if b != null:
		return FightPoster.of_bout(w, b, w.event(b.event_id))
	var two := _pair()
	var ev := _event()
	var seats := [I18n.t("Quem será"), {"title": I18n.t("o campeão?"), "interim": I18n.t("o interino?"), "qualifier": I18n.t("o próximo?")}[kind]] if two[0] == null else ["", I18n.t("Contra quem?")]
	var words: String = {"title": I18n.t("Cinturão"), "interim": I18n.t("Cinturão interino"), "qualifier": I18n.t("Eliminatória")}[kind]
	var p := FightPoster.of_pair(w, two[0], two[1], RealOrgs.title_of(w, ev, false).get_slice(" · ", 0) if ev != null else I18n.t(w.league_name()),
		"%s · %s" % [words, Matchmaker.division_short(div)], OrgLook.of_event(w, ev) if ev != null else OrgLook.of(OrgLook.top_ident(w)), false, seats)
	if ev != null:
		p.date = GameWorld.fight_date_text(ev.week, false, ev.weekday())
		p.place = ev.city
	return p


## Parado na coluna da esquerda, o cartaz vai até o pé da janela.
func sized(tabs := false) -> FightPoster:
	var p := HubKit.sized(poster(), true)
	if UILayout.side_by_side():
		p.custom_minimum_size.y = clampf(HubKit.free_height(tabs) - 12.0, 240.0, 780.0)
	return p


# --- A página -------------------------------------------------------------------------------

func build(screen: BaseScreen) -> void:
	_screen = screen
	_read()
	_frame = UIKit.vbox(0)
	_print()
	var page := screen.beside(_frame, 1.25)
	page.add_theme_constant_override(&"separation", UITokens.S3)
	var kinds := _kinds()
	if kinds.size() > 1:
		var mode := OptionList.new()
		mode.add(OptionRow.pick(I18n.t("Luta"), kinds, kind, func(next: String):
			kind = next
			fresh = true
			screen.refresh()))
		page.add_child(mode)
	for words: Array in _notes():
		page.add_child(DuelSheet.warn(words[0], words[1]) if words[1] != null else UIKit.label(words[0], "Small", true))
	var two := _pair()
	var b := _booked()
	_bill = null
	if b != null:
		page.add_child(HubKit.tapes([[I18n.t("Abrir card"), "InkButton", UIManager.push.bind("org_event", {"id": b.event_id})]]))
	elif _event() != null:
		page.add_child(_terms(two))
		DuelSheet.answers(screen.footer(), [[I18n.t("Enviar proposta"), "PrimaryButton", _send]])
	var queue := _queue()
	var held := _fixed()
	var open := queue.filter(func(f: Fighter) -> bool: return f.id not in held)
	if not open.is_empty():
		var v := UIKit.vbox(0)
		for f: Fighter in open:
			v.add_child(_row(f))
		var block := UIKit.vbox(6)
		block.add_child(UIKit.section_header(I18n.t("Desafiantes") if held.size() == 1 else I18n.t("Quem entra")))
		block.add_child(PaperSheet.of(v))
		page.add_child(block)
	elif b == null and held.size() < 2:
		page.add_child(UIKit.label(I18n.t("Sem desafiantes disponíveis"), "", true))
	page.add_child(HubKit.index(_lines()))


func _print() -> void:
	UIKit.clear(_frame)
	var b := _booked()
	_frame.add_child(sized().open(UIManager.push.bind("org_event", {"id": b.event_id})) if b != null else sized().meet())


## O que muda a decisão, em frases curtas: [texto, cor], sem cor para o que só explica.
func _notes() -> Array:
	var out: Array = []
	if kind == "qualifier":
		out.append([I18n.t("Quem vencer no peso tem %d semanas para disputar o cinturão.") % Org.Eliminators.WEEKS, null])
	elif kind == "interim":
		var away := Titles.champion_out(w, div)
		out.append([I18n.t("%s. Quem vencer enfrenta o campeão na volta.") % (away.left(1).to_upper() + away.substr(1)), null])
	elif kind == "title" and _champ == null and not Org.vacancy(w, div).is_empty():
		out.append([Org.vacancy_text(w, div), null])
	elif kind == "title" and _champ != null:
		var held := status(w, _champ)
		if held != "":
			out.append(["%s: %s" % [_champ.short_name(), held], UIColors.ORANGE])
		elif w.week - _champ.last_fight_week >= Titles.IDLE_WEEKS:
			out.append([I18n.t("Sem defesa até %s, %s perde o cinturão.") % [GameWorld.week_short(_champ.last_fight_week + 61), _champ.short_name()], UIColors.RED])
	var why := _why()
	if why != "":
		out.append([why, UIColors.ORANGE])
	var two := _pair()
	if why == "" and two[1] != null and _booked() == null and Matchmaker.teammates(two[0], two[1]):
		out.append([I18n.t("Os dois treinam na mesma academia."), UIColors.ORANGE])
	return out


## A noite, a bolsa e o que sai delas. Mudar uma reimprime o cartaz e as contas sem remontar a página.
func _terms(two: Array) -> Control:
	var v := UIKit.vbox(10)
	var opts := OptionList.new()
	var nights: Array = []
	for e: FightEvent in _dates():
		nights.append([e.id, GameWorld.fight_date_text(e.week, false, e.weekday())])
	_night = _event().id
	if nights.size() > 1:
		opts.add(OptionRow.pick(I18n.t("Noite"), nights, _night, func(id: int):
			_night = id
			_print()
			_count(two)))
	var steps: Array = []
	for i in Org.PURSE_STEPS.size():
		steps.append([i, I18n.t(Org.PURSE_NAMES[i])])
	opts.add(OptionRow.pick(I18n.t("Bolsa"), steps, _mult, func(i: int):
		_mult = i
		_count(two)))
	v.add_child(opts)
	_bill = UIKit.vbox(0)
	v.add_child(_bill)
	_count(two)
	return v


func _count(two: Array) -> void:
	UIKit.clear(_bill)
	var e := _event()
	var mult: float = Org.PURSE_STEPS[_mult]
	var facts: Array = [
		[I18n.t("Preparação"), Fmt.plural(e.week - w.week, "semana", "semanas")],
		[I18n.t("Vagas no card"), str(maxi(0, e.slots - Org.event_bouts(w, e).size()))]]
	var chance := 1.0
	for i in 2:
		var f: Fighter = two[i]
		var purse := Org.table_purse(w, f, kind == "title")
		var k := mult * (Titles.PURSE_K if kind == "interim" else 1.0)
		chance *= float(Org.acceptance(w, e, f, two[1 - i], kind != "qualifier", mult)[0])
		facts.append([I18n.t("Bolsa de %s") % f.short_name(), "%s + %s" % [Fmt.money(snappedf(float(purse.show) * k, 500.0)), Fmt.money(snappedf(float(purse.win) * k, 500.0))]])
	var block: Dictionary = w.bout_block.get("%d:%d" % [mini(two[0].id, two[1].id), maxi(two[0].id, two[1].id)], {})
	var refused := int(block.get("until", -1)) > w.week and mult <= float(block.get("mult", 1.0))
	if not refused:
		facts.append([I18n.t("Chance de aceitarem"), I18n.t(Signing.chance_label(chance)), UIColors.GREEN if chance >= 0.5 else UIColors.ORANGE])
	_bill.add_child(DuelSheet.facts(facts))
	if refused:
		_bill.add_child(DuelSheet.warn(I18n.t("Proposta recusada. Aumente a bolsa ou aguarde a próxima semana."), UIColors.RED))


func _row(f: Fighter) -> PaperRow:
	var busy := status(w, f)
	var row := PaperRow.of(w, f, _choose.bind(f, busy != ""))
	row.lead = str(w.rank_of(f))
	row.chosen = f.id in picks
	var claim := Rankings.claim_line(Rankings.claim(w, f))
	var free := Matchmaker.free_from(w, f)
	row.under = busy if busy != "" else (I18n.t("Livre em %s") % GameWorld.week_short(free) if free > w.week + 1 else (claim if claim != "" else Matchmaker.division_short(div)))
	row.side = f.record_text()
	if busy != "":
		row.modulate.a = 0.5
	return row


## Quem já tem luta ou está machucado só abre a ficha.
func _choose(f: Fighter, busy: bool) -> void:
	if busy:
		UIManager.push("fighter", {"id": f.id})
		return
	if f.id in picks:
		picks.erase(f.id)
	else:
		if picks.size() > 1:
			picks.pop_back()
		picks.append(f.id)
		if picks.size() > 1:
			_screen.scroll_to_top()
	_screen.refresh()


func _lines() -> Array:
	var out: Array = []
	if _owed >= 0 and (_belt == null or not _belt.has(_owed)):
		var until := GameWorld.week_short(Org.Eliminators.bout(w, div).week + Org.Eliminators.WEEKS)
		out.append(ProgrammeLine.say(I18n.t("A liga prometeu a vez a %s") % w.fighter(_owed).short_name(), I18n.t("até %s") % until, _release))
	out.append(ProgrammeLine.make(I18n.t("Ranking da categoria"), "", UIManager.push.bind("rankings", {"div": div, "radar": true})))
	out.append(ProgrammeLine.make(I18n.t("Cinturão e linhagem"), "", UIManager.push.bind("titles", {"division": div})))
	return out


func _release() -> void:
	UIManager.confirm(I18n.t("Tirar a vez de %s?") % w.fighter(_owed).short_name(), I18n.t("Os sócios retiram 1 ponto de apoio."), I18n.t("Liberar"), func():
		Org.Eliminators.release(w, div)
		GameManager.save_now()
		fresh = true
		_screen.refresh())


func _send() -> void:
	var two := _pair()
	var r := Org.division_offer(w, _event(), two[0], two[1], kind, Org.PURSE_STEPS[_mult])
	GameManager.save_now()
	if r.ok:
		Sfx.play("sign", -4.0)
		kind = ""
		_mult = 0
	_screen.scroll_to_top()
	_screen.refresh()
	UIManager.toast(String(r.text), UIColors.GREEN if r.ok else UIColors.RED)
