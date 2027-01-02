extends BaseScreen
## O desafio: o cartaz da luta que você quer, quem da academia chama o alvo, a bolsa pedida (pedir mais derruba a
## chance) e a resposta, que sai na hora.

const ASKS := ["Tabela", "20% a mais", "40% a mais"]

var _mine := -1
var _ask := 0


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = "Desafio"
	show_nav = false
	max_content_width = 1700.0
	_mine = int(p.get("mine", -1))
	if world() != null and world().role == "atleta":
		_mine = int(world().athlete.id)


func refresh() -> void:
	var w := world()
	var target := w.fighter(int(params.get("target", -1)))
	var c := reset()
	if target == null:
		c.add_child(HubKit.idle(I18n.t("Este atleta não está mais disponível"), "luta"))
		return
	var able := func(m: Fighter) -> bool: return Matchmaker.challenge_block_reason(w, m, target) == ""
	var options := w.user_fighters().filter(func(m: Fighter) -> bool: return m.division == target.division)
	if bool(params.get("eligible_only", false)):
		options = options.filter(able)
	if options.is_empty():
		c.add_child(HubKit.idle(I18n.t("Ninguém da academia na categoria de %s") % target.short_name(), "luta"))
		return
	if not options.any(func(m: Fighter) -> bool: return m.id == _mine):
		# Quem já pode desafiar vem na frente.
		var ready := options.filter(able)
		_mine = ((ready if not ready.is_empty() else options)[0] as Fighter).id
	var mine := w.fighter(_mine)
	var why := Matchmaker.challenge_block_reason(w, mine, target)
	var open := why == ""
	var belt := open and Matchmaker.challenge_title(w, mine, target)
	var interim := open and Matchmaker.challenge_interim(w, mine, target)
	HubKit.arrange(c, [[HubKit.LOOK, _poster(w, mine, target, belt, interim, open)],
		[HubKit.ACT, _who(w, options) if options.size() > 1 else null],
		[HubKit.ACT, _terms(w, mine, target, belt, interim) if open else DuelSheet.warn(why, UIColors.RED)],
		[HubKit.ACT, HubKit.index([
			DuelSheet.hype_line(Hype.pair(w, mine, target, belt, interim)) if open else null,
			DuelSheet.compare_line(w, mine, target)].filter(func(n: Variant) -> bool: return n != null))]])
	if open:
		DuelSheet.answers(footer(), [[I18n.t("Desafiar %s") % target.short_name(), "PrimaryButton", _call.bind(mine, target)]])


## A luta já no cartaz do primeiro card com vaga.
func _poster(w: GameWorld, mine: Fighter, target: Fighter, belt: bool, interim: bool, open: bool) -> Control:
	var ev := Matchmaker.challenge_date(w, mine, target) if open else null
	var low := " · ".join([I18n.t("Cinturão") if belt else (I18n.t("Cinturão interino") if interim else ""), Matchmaker.division_short(target.division)].filter(func(x: String) -> bool: return x != ""))
	var look_ := OrgLook.of_event(w, ev) if ev != null else OrgLook.of(OrgLook.top_ident(w))
	var p := FightPoster.of_pair(w, mine, target, RealOrgs.title_of(w, ev, false).get_slice(" · ", 0) if ev != null else I18n.t("Desafio"), low, look_)
	if ev != null:
		p.date = GameWorld.fight_date_text(ev.week, false, ev.weekday())
		p.place = ev.city
	return HubKit.sized(p, true).meet()


func _who(w: GameWorld, options: Array) -> Control:
	var v := UIKit.vbox(0)
	for m: Fighter in options:
		var row := PaperRow.of(w, m, func():
			_mine = m.id
			refresh())
		row.chosen = m.id == _mine
		row.under = String(FightKit.status_text(w, m, true)[0])
		row.side = m.record_text()
		v.add_child(row)
	return PaperSheet.of(v)


func _terms(w: GameWorld, mine: Fighter, target: Fighter, belt: bool, interim: bool) -> Control:
	var v := UIKit.vbox(10)
	if interim:
		var out := Titles.champion_out(w, mine.division)
		v.add_child(UIKit.label(I18n.t("%s. Quem vencer enfrenta o campeão na volta.") % (out.left(1).to_upper() + out.substr(1)), "", true))
	var asks := []
	for i in Matchmaker.CHALLENGE_ASKS.size():
		asks.append([i, I18n.t(String(ASKS[i]))])
	var list := OptionList.new()
	list.add(OptionRow.pick(I18n.t("Bolsa pedida"), asks, _ask, func(i: int):
		_ask = i
		refresh()))
	v.add_child(list)
	var tier := 2 if belt or interim else maxi(Rankings.tier_of(w, mine), Rankings.tier_of(w, target))
	var purse := Matchmaker.purse(w, mine, tier, belt)
	var k := float((Matchmaker.CHALLENGE_ASKS[_ask] as Array)[1]) * (Titles.PURSE_K if interim else 1.0)
	var chance := Matchmaker.challenge_chance(w, mine, target, _ask)
	v.add_child(DuelSheet.facts([
		[I18n.t("Bolsa"), Fmt.money(snappedf(float(purse["show"]) * k, 100.0))],
		[I18n.t("Se vencer"), "+ " + Fmt.money(snappedf(float(purse["win"]) * k, 100.0))],
		[I18n.t("Chance de aceitar"), Signing.chance_label(chance), UIColors.GREEN if chance >= 0.5 else UIColors.ORANGE]]))
	v.add_child(UIKit.label(I18n.t("Se recusarem, outro pedido só em seis semanas."), "Small", true))
	return v


func _call(mine: Fighter, target: Fighter) -> void:
	var w := world()
	var r := Matchmaker.challenge(w, mine, target, _ask)
	if w.role == "atleta":
		preload("res://scripts/systems/athlete_program.gd").note(w, "Desafio a " + target.short_name(), r.text)
		if bool(r.ok):
			w.offers = w.offers.filter(func(o: Dictionary) -> bool: return int(o.fighter) != mine.id)
			Camp.ensure(w, mine)
	UIManager.toast(String(r["text"]), UIColors.GREEN if bool(r["ok"]) else UIColors.RED)
	GameManager.save_now()
	if bool(r["ok"]):
		Sfx.play("sign", -4.0)
		UIManager.goto("hub")
	else:
		refresh()
