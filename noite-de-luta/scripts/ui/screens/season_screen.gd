extends BaseScreen
## Temporada: as metas do ano, o termômetro de quem cobra o jogador (a cidade ou os sócios) com o que mexeu nele, as
## conquistas da carreira e o balanço dos anos fechados. Cada assunto abre com a sua tira de papel. As regras estão em
## Season e Achievements.

const LOOK := 0.72

var _tab := "metas"
var _cat := ""


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = "Temporada"
	_tab = String(p.get("tab", "metas"))
	max_content_width = 1500.0


func on_show() -> void:
	Tutorial.mark(world(), "season")
	super.on_show()


func refresh() -> void:
	var w := world()
	if w == null:
		return
	Season.ensure(w)
	screen_subtitle = w.user_team().name
	UIManager.refresh_chrome()
	var c := reset()
	c.add_theme_constant_override(&"separation", UITokens.S4)
	sections([["metas", "Metas"], ["apoio", Season.meter_short(w)], ["conquistas", "Conquistas"], ["anos", "Anos"]], _tab, func(k: String):
		_tab = k
		refresh())
	match _tab:
		"apoio":
			_support(w)
		"conquistas":
			_feats(w)
		"anos":
			_years(w, c)
		_:
			_goals(w)
	TutorialKit.tip(self, "season")
	SeasonKit.celebrate(w)


# --- Metas -------------------------------------------------------------------------------

func _goals(w: GameWorld) -> void:
	var items := Season.items(w)
	var met := items.filter(func(g: Dictionary) -> bool: return bool(Season.progress(w, g)["ok"])).size()
	var head := UIKit.vbox(UITokens.S4)
	head.add_child(PaperStrip.make(str(int(w.goals.get("year", w.year()))), [I18n.t("Temporada"), I18n.t("Faltam %s") % Fmt.plural(SeasonKit.weeks_left(w), "semana", "semanas")],
		[I18n.t("%d de %d metas") % [met, items.size()], "", "%s %d" % [I18n.t(Season.meter_short(w)), roundi(Season.value_of(w))]]))
	if Season.gala_pending(w):
		var y := int(w.gala["year"])
		head.add_child(UIKit.button(I18n.t("Noite de gala de %d") % y, "InkButton", UIManager.push.bind("gala", {"year": y})))
	var swap := _swap(w)
	if swap != null and UILayout.side_by_side():
		head.add_child(swap)
	var page := beside(head, LOOK)
	for g: Dictionary in items:
		page.add_child(SeasonKit.goal_row(w, g, true, intro_pending))
	if swap != null and not UILayout.side_by_side():
		page.add_child(swap)


## O fim de jogo do empresário: o que falta para o convite de presidir o UFC (RoleSwap).
func _swap(w: GameWorld) -> Control:
	if w.is_president() or w.swap.has("from") or int(w.swap.get("no", 0)) >= RoleSwap.MAX_NO or (Scenarios.active(w) and Scenarios.state(w) == ""):
		return null
	var v := UIKit.vbox(0)
	v.add_child(UIKit.section_header(I18n.t("Presidir o %s") % RoleSwap.org_short()))
	if RoleSwap.open(w):
		v.add_child(ProgrammeLine.say(I18n.t("O convite está na mesa"), I18n.t("até %s") % GameWorld.week_short(RoleSwap.deadline(w)), SwapSheet.open.bind(w, refresh)))
		return v
	for s: Array in RoleSwap.steps(w):
		v.add_child(UIKit.kv(String(s[0]), I18n.t("Feito") if bool(s[1]) else I18n.t("%d de %d") % [int(s[2]), int(s[3])], UIColors.GREEN if bool(s[1]) else UIColors.TEXT))
	if RoleSwap.missing(w).is_empty():
		v.add_child(UIKit.label("O convite chega na virada do ano.", "Small", true))
	return v


# --- Cidade ou sócios --------------------------------------------------------------------

func _support(w: GameWorld) -> void:
	var pres := w.is_president()
	var v := Season.value_of(w)
	var tr := SeasonKit.trend_word(w)
	var head := UIKit.vbox(UITokens.S3)
	head.add_child(PaperStrip.make(str(roundi(v)), [Season.meter_name(w), String(tr[0])], [Season.level_name(w, v), "", ""]))
	var bar := SupportBar.new()
	var ult: Dictionary = w.support.get("ult", {})
	if not ult.is_empty():
		bar.need = float(ult["need"])
	bar.value = v
	head.add_child(bar)
	if pres and not ult.is_empty():
		head.add_child(DuelSheet.warn(I18n.t("Ultimato: chegar a %d até %s. Sem isso, os sócios %s.") % [int(float(ult["need"])), GameWorld.week_text(int(ult["until"])),
			"encerram o seu mandato" if int(w.support.get("strikes", 0)) >= 1 else "intervêm: tiram 15% do caixa e a liga perde 6 de prestígio"], UIColors.RED))
	head.add_child(UIKit.label(Season.perk_text(w), "", true))
	head.add_child(ProgrammeLine.make(I18n.t("O que muda em cada faixa"), I18n.t("Ver"), _bands.bind(w)))
	var page := beside(head, LOOK)
	# Por que subiu e por que caiu.
	var why := UIKit.vbox(0)
	why.add_child(UIKit.section_header("O que mexeu no termômetro"))
	var rs := Season.reasons(w, 14)
	if rs.is_empty():
		why.add_child(UIKit.label("Cada noite fechada entra aqui." if pres else "Cada luta da academia entra aqui.", "", true))
	for e: Array in rs:
		var d := float(e[1])
		var row := UIKit.hbox(UITokens.S3)
		var tv := UIKit.vbox(0)
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.add_child(UIKit.label(String(e[2]), "", true))
		tv.add_child(UIKit.label(SeasonKit.cap(I18n.t(w.weeks_from_now(int(e[0])))), "Small"))
		row.add_child(tv)
		var n := UIKit.colored("%s%s" % ["+" if d > 0.0 else "−", Fmt.dec(absf(d), 1)], UIColors.GREEN if d > 0.0 else UIColors.RED, "Value")
		n.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(n)
		why.add_child(UIKit.tap_row(row, Callable()))
	page.add_child(why)


func _bands(w: GameWorld) -> void:
	var rows := [
		["75 ou mais", "Tatame cheio e patrocínio local no máximo. Lutadores da terra assinam mais fácil e a prefeitura premia na virada do ano."],
		["40 a 74", "Mais alunos procuram a academia e o comércio local patrocina toda semana. Os dois crescem com o apoio e com a reputação."],
		["20 a 39", "Sem patrocínio local, e os alunos começam a sair."],
		["Abaixo de 20", "Por três semanas seguidas, a cidade vira as costas: a academia perde 3 de reputação e o patrocínio só volta com o apoio em 40."]]
	if w.is_president():
		rows = [
			["75 ou mais", "Mais hype em toda noite e bônus na virada do ano."],
			["40 a 74", "Ninguém interfere."],
			["20 a 39", "Os sócios avisam que estão inquietos."],
			["Abaixo de 20", I18n.t("Menos hype. Três semanas aqui e vem o ultimato de %d semanas.") % Season.ULT_WEEKS]]
	UIManager.open_sheet(func() -> Control:
		var v := UIKit.vbox(UITokens.S3)
		v.add_child(UIKit.label(Season.meter_name(w), "Section"))
		for r: Array in rows:
			var one := UIKit.vbox(0)
			one.add_child(UIKit.label(String(r[0]), "H3"))
			one.add_child(UIKit.label(String(r[1]), "Small", true))
			v.add_child(one)
		if w.is_president():
			v.add_child(UIKit.label(I18n.t("Mandato %d. Ultimatos perdidos: %d de 2.") % [int(w.support.get("terms", 1)), int(w.support.get("strikes", 0))], "", true))
		return v)


# --- Conquistas --------------------------------------------------------------------------

func _feats(w: GameWorld) -> void:
	var all := Achievements.list(w)
	var cats: Array = [["", "Todas"]]
	for k: Array in Achievements.CATS:
		var n := all.filter(func(d: Array) -> bool: return String(d[2]) == String(k[0])).size()
		if n > 0:
			cats.append([k[0], k[1], str(n)])
	var head := UIKit.vbox(UITokens.S2)
	head.add_child(SeasonKit.rank_paper(w))
	var now := "Todas"
	for k: Array in cats:
		if String(k[0]) == _cat:
			now = String(k[1])
	head.add_child(ProgrammeLine.make(I18n.t("Filtro"), I18n.t(now), PickSheet.open.bind("Conquistas", cats, _cat, func(k: String):
		_cat = k
		refresh())))
	var page := beside(head, LOOK)
	var lst := all.filter(func(d: Array) -> bool: return _cat == "" or String(d[2]) == _cat)
	# As conquistadas primeiro (as mais novas no alto), depois as mais perto de sair.
	var got: Array = lst.filter(func(d: Array) -> bool: return w.feats.has(String(d[0])))
	got.sort_custom(func(a: Array, b: Array) -> bool: return int(w.feats[String(a[0])]) > int(w.feats[String(b[0])]))
	var open: Array = lst.filter(func(d: Array) -> bool: return not w.feats.has(String(d[0])))
	var fr := {}
	for d: Array in open:
		fr[String(d[0])] = float(Achievements.progress(w, d)["frac"]) - (10.0 if bool(d[8]) else 0.0)
	open.sort_custom(func(a: Array, b: Array) -> bool: return float(fr[String(a[0])]) > float(fr[String(b[0])]))
	for part: Array in [["Por conquistar (%d)", open], ["Conquistadas (%d)", got]]:
		if (part[1] as Array).is_empty():
			continue
		var box := UIKit.vbox(0)
		box.add_child(UIKit.section_header(I18n.t(String(part[0])) % (part[1] as Array).size()))
		for d: Array in part[1]:
			box.add_child(UIKit.tap_row(SeasonKit.feat_row(w, d, intro_pending), Callable()))
		page.add_child(box)


# --- Anos fechados -----------------------------------------------------------------------

func _years(w: GameWorld, c: VBoxContainer) -> void:
	var pres := w.is_president()
	var past: Array = (w.goals.get("past", []) as Array).duplicate()
	past.reverse()
	if past.is_empty():
		c.add_child(PaperStrip.make(str(w.year()), [I18n.t("Primeira temporada"), ""], [I18n.t("O balanço sai em janeiro de %d") % (w.year() + 1), "", ""]))
		return
	var at := c.get_child_count()
	for p: Dictionary in past:
		var y := int(p["year"])
		var met := int(p.get("met", 0))
		var v := UIKit.vbox(UITokens.S2)
		v.add_child(PaperStrip.make(str(y), [SeasonKit.cap(Season.verdict(met)), ""], [I18n.t("%d de %d metas") % [met, (p.get("items", []) as Array).size()], "", ""]))
		var facts: Array = []
		for it: Dictionary in p.get("items", []):
			facts.append([String(it["t"]), I18n.t("Feita") if bool(it["ok"]) else I18n.t("Não deu"), UIColors.GREEN if bool(it["ok"]) else UIColors.MUTED])
		var cash := float(p.get("cash1", 0.0)) - float(p.get("cash0", 0.0))
		var rep := float(p.get("rep1", 0.0)) - float(p.get("rep0", 0.0))
		facts.append([I18n.t("Caixa no ano"), "%s%s" % ["+" if cash >= 0.0 else "−", Fmt.money(absf(cash))], UIColors.GREEN if cash >= 0.0 else UIColors.RED])
		facts.append([I18n.t("Prestígio") if pres else I18n.t("Reputação"), "%s%s" % ["+" if rep >= 0.0 else "−", Fmt.dec(absf(rep), 1)], UIColors.GREEN if rep >= 0.0 else UIColors.RED])
		facts.append([I18n.t(Season.meter_short(w)), I18n.t("%d para %d") % [roundi(float(p.get("v0", 50.0))), roundi(float(p.get("v1", 50.0)))]])
		v.add_child(DuelSheet.facts(facts))
		v.add_child(ProgrammeLine.make(I18n.t("Noite de gala"), I18n.t("Rever"), UIManager.push.bind("gala", {"year": y, "review": true})))
		c.add_child(v)
	columnize(c, at, 2)
