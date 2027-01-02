extends BaseScreen
## A casa de uma noite da liga (presidente): em que cidade, em que arena e a que preço. A planta de papel enche e esvazia
## a cada troca, a conta da casa muda junto e as cidades aparecem com o que cada uma tem a favor e contra. Cidade e
## arena travam quando os ingressos vão à venda; o preço, só na semana da luta.

## Cidades à vista antes de "Todas as cidades".
const SHORT := 5

var _frame: SeatPoster
var _bill: VBoxContainer
var _list: VBoxContainer
var _ticket: OptionRow
var _city: OptionRow
var _all := false
var _wait: Timer


func setup(p: Dictionary) -> void:
	super.setup(p)
	show_nav = false
	screen_title = "Sede e ingressos"
	max_content_width = 1700.0


func refresh() -> void:
	var w := world()
	var ev := _event()
	var c := reset()
	hide_footer()
	c.add_theme_constant_override(&"separation", UITokens.S3)
	if ev == null:
		c.add_child(HubKit.idle(I18n.t("Evento não encontrado"), "noite"))
		return
	screen_subtitle = "%s · %s" % [RealOrgs.title_of(w, ev, false).get_slice(" · ", 0), GameWorld.fight_date_text(ev.week, false, ev.weekday())]
	UIManager.refresh_chrome()
	var locked := Venue.locked(w, ev)
	var frozen := ev.done or ev.closed or ev.week <= w.week
	_frame = SeatPoster.new()
	_frame.custom_minimum_size.y = clampf(HubKit.free_height() - 12.0, 250.0, 780.0) if UILayout.side_by_side() else clampf(UILayout.viewport.y * 0.43, 460.0, 590.0)
	var page := beside(_frame, 1.25)
	page.add_theme_constant_override(&"separation", UITokens.S3)
	var opts := OptionList.new()
	_city = null
	_ticket = null
	var ranked := _ranked(w, ev)
	if not locked:
		_city = opts.add(OptionRow.pick(I18n.t("Cidade"), ranked.map(func(r: Array) -> Array: return [r[1], r[1]]), ev.city, _move))
		opts.add(OptionRow.pick(I18n.t("Arena"), Venue.ORDER.map(func(k: String) -> Array: return [k, I18n.t(String(Venue.TYPES[k]["name"]))]), ev.venue, func(k: String):
			_done(Venue.set_type(world(), _event(), k))))
	if not frozen:
		_ticket = opts.add(OptionRow.pick(I18n.t("Ingresso"), _prices(w, ev), ev.ticket, func(i: int):
			_done(Venue.set_ticket(world(), _event(), i))))
	if opts.get_child_count() > 0:
		page.add_child(opts)
	else:
		opts.free()
	page.add_child(UIKit.label(_deadline(w, ev, locked, frozen), "Small", true))
	_bill = UIKit.vbox(UITokens.S2)
	page.add_child(_bill)
	_list = UIKit.vbox(0)
	if locked:
		_list.add_child(_place(w, ev, [0.0, ev.city, ev.nation, Org.projection(w, ev)], false))
	else:
		page.add_child(UIKit.section_header(I18n.t("Onde a noite rende mais")))
		_places(w, ev, ranked)
	page.add_child(_list)
	_show()
	TutorialKit.tip(self, "venue")
	Tutorial.mark(w, "venue")


func _event() -> FightEvent:
	return world().event(int(params.get("id", -1)))


static func _deadline(w: GameWorld, ev: FightEvent, locked: bool, frozen: bool) -> String:
	if frozen:
		return I18n.t("Na semana da luta nada mais muda.")
	if locked:
		return I18n.t("Ingressos à venda: só o preço ainda muda.")
	return I18n.t("Cidade e arena travam em %s, quando os ingressos vão à venda.") % Fmt.plural(ev.week - w.week - Venue.LOCK_WEEKS, "semana", "semanas")


static func _prices(w: GameWorld, ev: FightEvent) -> Array:
	var draw := float(Org.projection(w, ev).draw)
	var out: Array = []
	for i in Venue.PRICE_NAMES.size():
		out.append([i, "%s · %s" % [I18n.t(Venue.PRICE_NAMES[i]), Fmt.money(Venue.price(ev, draw, i))]])
	return out


# --- As trocas --------------------------------------------------------------------------------

func _move(city: String) -> void:
	for it: Array in Venue.cities_for(world()):
		if String(it[0]) == city:
			_done(Venue.set_city(world(), _event(), city, String(it[1])))
			return


## A planta e a conta mudam na hora; a lista de cidades, que refaz a conta de todas, espera a pessoa parar de trocar.
func _done(why: String) -> void:
	if why != "":
		UIManager.toast(why, UIColors.RED)
		refresh()
		return
	GameManager.save_now()
	_show()
	if _wait == null:
		_wait = Timer.new()
		_wait.one_shot = true
		_wait.wait_time = 0.35
		_wait.timeout.connect(func():
			if _city != null and is_instance_valid(_list):
				_places(world(), _event(), _ranked(world(), _event())))
		add_child(_wait)
	_wait.start()


func _show() -> void:
	var w := world()
	var ev := _event()
	var pr := Org.projection(w, ev)
	_frame.set_night(w, ev, pr)
	if _ticket != null:
		_ticket.values = _prices(w, ev)
		_ticket.queue_redraw()
	for row in _list.get_children():
		if row is AnswerRow:
			(row as AnswerRow).chosen = row.get_meta(&"city") == ev.city and _city != null
	UIKit.clear(_bill)
	var rows: Array = [[I18n.t("Bilheteria"), Fmt.money(float(pr.gate))]]
	var sum := float(pr.gate) - float(pr.production)
	if float(pr.get("host_fee", 0.0)) > 0.0:
		rows.append([I18n.t("Acordo de sede"), Fmt.money(float(pr.host_fee))])
		sum += float(pr.host_fee)
	if pr.has("retail"):
		rows.append([I18n.t("Loja da arena"), Fmt.money(float(pr.retail.net))])
		sum += float(pr.retail.net)
	rows.append([I18n.t("Aluguel e produção"), Fmt.money(-float(pr.production))])
	rows.append([I18n.t("Saldo da casa"), Fmt.money(sum)])
	_bill.add_child(PaperSheet.of(PaperTable.make("", [""], rows, FightPoster.INK).bill()))
	_bill.add_child(HubKit.index([
		_shop_line(w, ev, pr),
		ProgrammeLine.make(I18n.t("Resultado da noite"), Fmt.money(float(pr.profit)), func():
			var v := UIKit.vbox(UITokens.S2)
			v.custom_minimum_size.x = 560
			v.add_child(OrgKit.accounts(w, ev, pr, I18n.t("Previsão da noite")))
			UIManager.show_modal(v, true), UIColors.GREEN if float(pr.profit) >= 0.0 else UIColors.RED)]))


# --- As cidades -------------------------------------------------------------------------------

## [[resultado da noite, cidade, país, conta], ...], do maior para o menor.
func _ranked(w: GameWorld, ev: FightEvent) -> Array:
	var out: Array = []
	for it: Array in Venue.cities_for(w):
		var pr := Venue.preview(w, ev, String(it[0]), String(it[1]), ev.venue, ev.ticket)
		out.append([float(pr.profit), String(it[0]), String(it[1]), pr])
	out.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	return out


func _places(w: GameWorld, ev: FightEvent, ranked: Array) -> void:
	UIKit.clear(_list)
	var shown := ranked if _all else ranked.slice(0, SHORT)
	if not shown.any(func(r: Array) -> bool: return r[1] == ev.city):
		shown.append_array(ranked.filter(func(r: Array) -> bool: return r[1] == ev.city))
	UIKit.fill_rows(_list, shown.size(), func(i: int) -> Control: return _place(w, ev, shown[i], true), 8)
	if not _all and ranked.size() > shown.size():
		_list.add_child(UIKit.gap(8))
		_list.add_child(HubKit.index([ProgrammeLine.make(I18n.t("Todas as cidades"), str(ranked.size()), func():
			_all = true
			_places(world(), _event(), _ranked(world(), _event())))]))


func _place(w: GameWorld, ev: FightEvent, r: Array, open: bool) -> AnswerRow:
	var city := String(r[1])
	var pr: Dictionary = r[3]
	var fx: Array = []
	var rich := Venue.wealth(city)
	if rich >= 1.3:
		fx.append([I18n.t("Público rico"), true])
	elif rich <= 0.85:
		fx.append([I18n.t("Ingresso barato"), false])
	for it: Array in Venue.crowd_factors(w, ev, city, String(r[2])):
		fx.append([String(it[0]), float(it[1]) > 0.0])
	var said := ""
	if open:
		said = I18n.t("%s lugares") % Fmt.thousands(int(pr.capacity))
		if int(pr.crowd) < int(pr.capacity):
			said += " · " + I18n.t("%s de público") % Fmt.thousands(int(pr.crowd))
		if city == w.user_team().city:
			said += " · " + I18n.t("a casa da liga")
	var row := AnswerRow.make(city if open else I18n.t("O que mexe com a procura"), said, _pick_city.bind(city) if open else Callable(), fx, Fmt.money(float(pr.profit)) if open else "", UIColors.GREEN if float(pr.profit) >= 0.0 else UIColors.RED)
	row.set_meta(&"city", city)
	row.chosen = open and city == ev.city
	return row


func _pick_city(city: String) -> void:
	_city.set_value(city)
	_move(city)
	if look == null:
		scroll_to_top()


# --- A loja -----------------------------------------------------------------------------------

func _shop_line(w: GameWorld, ev: FightEvent, pr: Dictionary) -> Control:
	var now := I18n.t("Abre com os ingressos")
	var tint := Color(0, 0, 0, 0)
	var blocked := Venue.retail_block(w, ev)
	if ev.report.has("retail"):
		now = I18n.t("Licenciada") if ev.report.retail.mode == "license" else I18n.t("Própria")
	elif blocked == "":
		now = I18n.t("Escolher")
		tint = UIColors.ORANGE
	return ProgrammeLine.make(I18n.t("Loja da arena"), now, _shop.bind(w, ev, pr), tint)


## A loja da noite: entregar a uma licenciada por um valor fixo ou encomendar as camisetas e correr o risco.
func _shop(w: GameWorld, ev: FightEvent, pr: Dictionary) -> void:
	var v := UIKit.vbox(UITokens.S2)
	v.custom_minimum_size.x = 560
	v.add_child(UIKit.label(I18n.t("Loja da arena"), "Title"))
	if ev.report.has("retail"):
		var sale: Dictionary = ev.report.retail if ev.closed else pr.retail
		var net := float(sale.net)
		var facts: Array = [[I18n.t("Contrato"), I18n.t("Licenciada") if sale.mode == "license" else I18n.t("Própria")]]
		if sale.mode != "license":
			facts.append([I18n.t("Peças vendidas") if ev.closed else I18n.t("Peças previstas"), I18n.t("%s de %s") % [Fmt.thousands(int(sale.sold)), Fmt.thousands(int(sale.stock))]])
			facts.append([I18n.t("Lote, equipe e taxa da arena"), Fmt.money(-float(sale.cost)), UIColors.RED])
		facts.append([I18n.t("Resultado da loja"), Fmt.money(net), UIColors.GREEN if net >= 0.0 else UIColors.RED])
		v.add_child(DuelSheet.facts(facts))
		UIManager.show_modal(v, true)
		return
	var blocked := Venue.retail_block(w, ev)
	if blocked != "":
		v.add_child(UIKit.label(I18n.t(blocked), "", true))
		UIManager.show_modal(v, true)
		return
	var license := Venue.retail_terms(ev, pr, "license")
	var stock := Venue.retail_terms(ev, pr, "own")
	var direct := Venue.retail_result(stock, int(pr.crowd), float(pr.draw))
	var keep := float(direct.price) * (1.0 - Venue.ARENA_SHARE)
	var need := ceili((float(direct.batch) + float(direct.staff) + float(license.minimum)) / keep)
	v.add_child(AnswerRow.make(I18n.t("Licenciar"), I18n.t("Valor fixo, e a sobra de peças é problema da licenciada."), _sign.bind(license), [], Fmt.money(float(license.minimum)), UIColors.GREEN))
	v.add_child(AnswerRow.make(I18n.t("Vender por conta própria"), I18n.t("%s camisetas a %s. A arena fica com 15%%, e o que sobrar perde o valor.") % [Fmt.thousands(int(stock.stock)), Fmt.money(float(direct.price))], _sign.bind(stock),
		[[I18n.t("Passa a licença com %s vendas") % Fmt.thousands(need) if need <= int(stock.stock) else I18n.t("Nem vendendo tudo passa a licença"), need <= int(direct.sold)]], I18n.t("%s previstos") % Fmt.money(float(direct.net)), UIColors.GREEN if float(direct.net) >= 0.0 else UIColors.RED))
	UIManager.show_modal(v, true)


func _sign(terms: Dictionary) -> void:
	UIManager.close_modal()
	var text := ""
	if terms.mode == "license":
		text = I18n.t("A liga recebe %s se a noite acontecer. Cancelada, o acordo cai.") % Fmt.money(float(terms.minimum))
	else:
		text = I18n.t("São %s peças. O lote e a equipe custam %s. Cancelar a noite ainda custa %s.") % [
			Fmt.thousands(int(terms.stock)), Fmt.money(float(terms.batch) + float(terms.staff)), Fmt.money(float(Venue.retail_result(terms, 0, 0.0, true).cost))]
	UIManager.confirm(I18n.t("Fechar o contrato da loja?"), text + " " + I18n.t("Não dá para trocar depois."), I18n.t("Assinar"), func():
		var why := Venue.sign_retail(world(), _event(), String(terms.mode))
		if why != "":
			UIManager.toast(I18n.t(why), UIColors.RED)
		else:
			GameManager.save_now()
			Sfx.play("sign", -4.0)
			UIManager.toast(I18n.t("Contrato da loja assinado."), UIColors.GREEN)
		_show())
