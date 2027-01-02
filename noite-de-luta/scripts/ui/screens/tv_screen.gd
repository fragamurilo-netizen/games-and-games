extends BaseScreen
## Contrato de TV da liga (presidente). Com o contrato correndo, a página mostra quem transmite, quanto paga e até
## quando. Na renovação, cada proposta vira uma linha com o que ela mexe, e a folha de papel põe a escolhida ao lado do
## contrato de hoje, conta por conta. Pedir mais pode fazer o parceiro sair da mesa.

const CashPlan := preload("res://scripts/systems/cash_plan.gd")
## A proposta que está na folha.
var _at := -1


func setup(p: Dictionary) -> void:
	super.setup(p)
	show_nav = false
	screen_title = "Contrato de TV"
	max_content_width = 1700.0


func refresh() -> void:
	var w := world()
	var c := reset()
	if w == null:
		return
	TVDeal.ensure(w)
	screen_subtitle = w.league_name()
	UIManager.refresh_chrome()
	c.add_theme_constant_override(&"separation", UITokens.S3)
	if TVDeal.pending(w):
		_table(w)
	else:
		_running(w)
	TutorialKit.tip(self, "tv")
	Tutorial.mark(w, "tv")


# --- O contrato correndo --------------------------------------------------------------------

func _running(w: GameWorld) -> void:
	var p := TVDeal.partner_of(w)
	var left := TVDeal.weeks_left(w)
	var poster := ModeKit.cover(String(p["name"]), "noite", 0.42, "%s · %s" % [I18n.t(String(p["kind"])), I18n.t("faltam %s") % Fmt.plural(left, "semana", "semanas")])
	if HubKit.wide():
		poster.custom_minimum_size.y = clampf(HubKit.free_height() - 12.0, 240.0, 780.0)
	var deal := w.tv
	var facts := DuelSheet.facts([
		[I18n.t("Por Fight Night"), Fmt.money(float(deal.get("fee", 0.0))), UIColors.GREEN],
		[I18n.t("Por evento numerado"), Fmt.money(float(deal.get("fee_ppv", 0.0))), UIColors.GREEN],
		[I18n.t("Interesse acima de %d") % roundi(TVDeal.BONUS_HYPE), "+%d%%" % roundi(TVDeal.BONUS_K * 100.0), UIColors.GREEN],
		[I18n.t("Interesse abaixo de %d") % roundi(float(deal.get("floor", 0.0))), "−%d%%" % roundi(TVDeal.FLOOR_K * 100.0) if float(deal.get("floor", 0.0)) > 0.0 else "", UIColors.RED],
		[I18n.t("Pay-per-view"), I18n.t("É da liga") if float(p["ppv_k"]) > 0.0 else I18n.t("Entra no contrato")]])
	var year := CashPlan.tv_year(w, deal)
	var lines: Array = [
		ProgrammeLine.make(I18n.t("Receita em um ano"), Fmt.money(float(year.total)), _year.bind(year)),
		_strength(w)]
	if deal.has("next"):
		var nx: Dictionary = deal["next"]
		lines.append(ProgrammeLine.make(I18n.t("Depois entra"), String(TVDeal.partner(String(nx["partner"]))["name"]), _next.bind(nx)))
	HubKit.arrange(content(), [[HubKit.LOOK, poster], [HubKit.ACT, facts], [HubKit.ACT, HubKit.index(lines)],
		[HubKit.ACT, UIKit.label(I18n.t("As propostas chegam %d semanas antes do fim.") % TVDeal.NOTICE, "Small", true) if not deal.has("next") and left > TVDeal.NOTICE else null]])


func _strength(w: GameWorld) -> Control:
	var k := TVDeal.leverage(w)
	return ProgrammeLine.make(I18n.t("Força na mesa"), SeasonKit.cap(I18n.t(TVDeal.leverage_label(k))), func():
		var v := UIKit.vbox(UITokens.S2)
		v.custom_minimum_size.x = 560
		v.add_child(UIKit.label(I18n.t("Força na mesa"), "Section"))
		v.add_child(UIKit.meter(k * 100.0, 10))
		var heat := TVDeal.audience(w)
		v.add_child(DuelSheet.facts([
			[I18n.t("Prestígio"), str(roundi(w.user_team().reputation))],
			[I18n.t("Interesse das últimas noites"), "%d · %s" % [roundi(heat), I18n.t(Hype.label(heat))]]]))
		v.add_child(UIKit.label(I18n.t("Noites quentes antes da renovação valem dinheiro por anos."), "", true))
		UIManager.show_modal(v, true), UIColors.GREEN if k >= 0.55 else (UIColors.ORANGE if k >= 0.4 else UIColors.RED))


func _year(y: Dictionary) -> void:
	var v := UIKit.vbox(UITokens.S2)
	v.custom_minimum_size.x = 560
	v.add_child(PaperSheet.of(PaperTable.make(I18n.t("Receita em um ano"), [""], _sums([y]), FightPoster.INK).bill()))
	v.add_child(UIKit.label(I18n.t("Conta de 26 noites com o interesse de hoje."), "Small", true))
	UIManager.show_modal(v, true)


## As contas do ano, uma coluna por contrato; a última linha é a soma.
static func _sums(years: Array) -> Array:
	var out: Array = []
	for it: Array in [["Direitos", "fixed"], ["Bônus de audiência", "bonus"], ["Pay-per-view", "ppv"], ["Patrocínio", "sponsor"], ["Por ano", "total"]]:
		out.append([I18n.t(String(it[0]))] + years.map(func(y: Dictionary) -> String: return Fmt.money(float(y[it[1]]))))
	return out


func _next(nx: Dictionary) -> void:
	var p := TVDeal.partner(String(nx["partner"]))
	var v := UIKit.vbox(UITokens.S2)
	v.custom_minimum_size.x = 560
	v.add_child(PaperStrip.make(String(p["name"]), [I18n.t(String(p["kind"])), TVDeal.years_text(int(nx["until"]) - int(nx["start"]))], [I18n.t("Assinado"), "", I18n.t("Entra em %s") % GameWorld.week_short(int(nx["start"]))]))
	v.add_child(DuelSheet.facts([
		[I18n.t("Por Fight Night"), Fmt.money(float(nx["fee"])), UIColors.GREEN],
		[I18n.t("Por evento numerado"), Fmt.money(float(nx["fee_ppv"])), UIColors.GREEN]]))
	UIManager.show_modal(v, true)


# --- As propostas ---------------------------------------------------------------------------

func _table(w: GameWorld) -> void:
	var offers: Array = w.tv_offers
	var o := TVDeal.offer(w, _at)
	if o.is_empty():
		# A que mais rende no ano já abre na folha.
		for one: Dictionary in offers:
			if o.is_empty() or float(CashPlan.tv_year(w, one).total) > float(CashPlan.tv_year(w, o).total):
				o = one
		_at = int(o["id"])
	var list := UIKit.vbox(0)
	for one: Dictionary in offers:
		list.add_child(_offer(w, one))
	var mine := TVDeal.partner(String(o["partner"]))
	var lines: Array = []
	for step: float in TVDeal.ASK_STEPS:
		var ch := TVDeal.ask_chance(w, o, step)
		lines.append(ProgrammeLine.make(I18n.t("Pedir %d%% a mais") % roundi(step * 100.0), I18n.t("Chance %s") % I18n.t(Signing.chance_label(ch)).to_lower(), _ask.bind(step), UIColors.GREEN if ch >= 0.5 else (UIColors.ORANGE if ch >= 0.3 else UIColors.RED)))
	lines.append(_strength(w))
	HubKit.arrange(content(), [
		[HubKit.LOOK, _paper(w, o)],
		[HubKit.ACT, list],
		[HubKit.ACT, HubKit.index(lines)],
		[HubKit.ACT, DuelSheet.warn(I18n.t("%s já ouviu um pedido. No segundo não, sai da mesa.") % mine["name"]) if int(o.get("asks", 0)) > 0 else null]])
	DuelSheet.answers(footer(), [[I18n.t("Assinar com %s") % mine["name"], "PrimaryButton", _sign]])


## O contrato em papel: o nome do parceiro e a conta dele ao lado da de hoje.
func _paper(w: GameWorld, o: Dictionary) -> Control:
	var p := TVDeal.partner(String(o["partner"]))
	var v := UIKit.vbox(0)
	var name_ := PaperStrip.make(String(p["name"]), [I18n.t(String(p["kind"])), TVDeal.years_text(int(o["weeks"]))],
		[I18n.t("Fight Night %s") % Fmt.money(float(o["fee"])), "", I18n.t("Numerado %s") % Fmt.money(float(o["fee_ppv"]))])
	# No computador sobra altura embaixo da conta: o nome do parceiro cresce.
	if HubKit.wide():
		name_.custom_minimum_size.y = clampf(HubKit.free_height() - 300.0, name_.custom_minimum_size.y, 360.0)
	v.add_child(name_)
	var sheet := PaperSheet.of(PaperTable.make("", [I18n.t("Hoje"), I18n.t("Proposta")], _sums([CashPlan.tv_year(w, w.tv), CashPlan.tv_year(w, o)]), FightPoster.INK).bill())
	v.add_child(sheet)
	return v


## Cada proposta numa linha: quem é, por quanto tempo, a diferença no ano e o que ela mexe além do dinheiro.
func _offer(w: GameWorld, o: Dictionary) -> Control:
	var p := TVDeal.partner(String(o["partner"]))
	var id := int(o["id"])
	var gain := float(CashPlan.tv_year(w, o).total) - float(CashPlan.tv_year(w, w.tv).total)
	var fx: Array = []
	for it: Array in [["Patrocínio", "sponsor_k"], ["Fama dos lutadores", "fame_k"]]:
		var k := float(p[it[1]])
		if absf(k - 1.0) >= 0.02:
			fx.append(["%s %d%%" % [I18n.t(String(it[0])), roundi(absf(k - 1.0) * 100.0)], k > 1.0])
	if float(p["hype"]) > 0.0:
		fx.append([I18n.t("Interesse %d") % roundi(float(p["hype"])), true])
	if float(p["ppv_k"]) <= 0.0:
		fx.append([I18n.t("Pay-per-view"), false])
	var words := "%s · %s" % [I18n.t(String(p["kind"])), TVDeal.years_text(int(o["weeks"]))]
	if String(o["partner"]) == String(w.tv.get("partner", "")):
		words += " · " + I18n.t("já transmite a liga")
	var row := AnswerRow.make(String(p["name"]), words, func():
		_at = id
		refresh(), fx, I18n.t("%s por ano") % (("+" if gain > 0.0 else "") + Fmt.money(gain)), UIColors.GREEN if gain >= 0.0 else UIColors.RED)
	row.chosen = id == _at
	return row


func _ask(step: float) -> void:
	var w := world()
	var o := TVDeal.offer(w, _at)
	if o.is_empty():
		return
	var r := TVDeal.ask(w, o, step)
	GameManager.save_now()
	refresh()
	UIManager.toast(String(r["text"]), UIColors.GREEN if bool(r["ok"]) else UIColors.RED)


func _sign() -> void:
	var w := world()
	var o := TVDeal.offer(w, _at)
	if o.is_empty():
		return
	var p := TVDeal.partner(String(o["partner"]))
	UIManager.confirm(I18n.t("Assinar com %s?") % p["name"], I18n.t("São %s com o valor travado até o fim.") % TVDeal.years_text(int(o["weeks"])), I18n.t("Assinar"), func():
		TVDeal.sign(w, o)
		GameManager.save_now()
		Sfx.play("sign", -4.0)
		refresh()
		UIManager.toast(I18n.t("Contrato assinado com %s.") % p["name"], UIColors.GREEN))
