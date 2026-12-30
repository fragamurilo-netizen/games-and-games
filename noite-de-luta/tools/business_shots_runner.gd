extends Node

## Negócios (Business): a tela com o preço da mensalidade, o patrocínio (propostas na mesa e
## depois a marca fechada), as turmas, a loja e os seminários; o pedido das marcas no Início e as
## Finanças da academia com as rendas novas. Roda pelo design_shots.gd com
## --runner=business_shots_runner.

var out_dir := "user://shots"
var prefix := ""


func _ready() -> void:
	_run()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await _frames(6)
	var _pw := 0
	while Portraits.pending() > 0 and _pw < 1200:
		await get_tree().process_frame
		_pw += 1
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s%s.png" % [out_dir, prefix, name])
	print("[tela] ", name)


func _run() -> void:
	GameManager.delete_save()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(8)
	var w := Career.new_career("Equipe Nova Era", "", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 250000.0, 2027)
	var y := w.year()
	var m := w.month()
	var pros: Array = w.fighters.values().filter(func(f: Fighter) -> bool: return f.team_id < 0 and not f.retired and f.stage(y, m) == "profissional")
	pros.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.popularity > b.popularity)
	for f: Fighter in [pros[0], pros[3], pros[8]]:
		f.team_id = w.user_team_id
		f.contract = {"cut": 0.2, "fights": 5}
	Career.House.begin(w, 1)
	Matchmaker.user_offers(w)
	for o: Dictionary in w.offers.duplicate():
		if w.offers.has(o):
			Matchmaker.accept_offer(w, o)
	GameManager.start_career(w)
	w.tut["on"] = false
	w.tut["skipped"] = true
	w.tut["tips_on"] = false
	w.pops.clear()
	var t := w.user_team()
	t.reputation = 34.0
	# Marcas na mesa: o pedido chega na caixa de entrada do Início.
	w.biz["next_offer"] = w.week
	Business._roll_offers(w)
	UIManager.goto("hub")
	UIManager.current().refresh()
	await _frames(10)
	await _shot("54_inicio_marcas")
	UIManager.push("business")
	await _frames(10)
	await _shot("55_negocios")
	var sc: BaseScreen = UIManager.current()
	# Segundo atraso da dívida: o aviso no Início e o cartão em vermelho.
	var loan := Career.House.loan(w).duplicate()
	var cash := t.balance
	Career.House.loan(w).late = 2
	t.balance = 12000.0
	sc.refresh()
	await _frames(4)
	await _shot("55b_negocios_atraso")
	w.biz["loan"] = loan
	t.balance = cash
	sc.refresh()
	sc.scroll().scroll_vertical = maxi(0, _find(sc, "turmas") - 120)
	await _shot("56_negocios_turmas")
	# Fecha a marca que mais paga, abre duas turmas e a lojinha; a semana anda.
	var lst: Array = Business.offers(w).duplicate()
	lst.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["wk"]) > float(b["wk"]))
	Business.accept_offer(w, lst[0])
	Business.open_class(w, "kids")
	Business.open_class(w, "fit")
	Business.upgrade_store(w)
	Business.set_price(w, "premium")
	for i in 3:
		Career.advance_week(w)
	w.pops.clear()
	GameManager.save_now()
	UIManager.goto("hub")
	UIManager.push("business")
	await _frames(10)
	await _shot("57_negocios_fechado")
	UIManager.switch_area("gym")
	await _frames(10)
	var gym: BaseScreen = UIManager.current()
	gym.scroll().scroll_vertical = maxi(0, _find(gym, "finanças") - 40)
	await _shot("58_academia_financas")
	print("[negócios] semana %s · turmas %s · loja %s · marca %s" % [Fmt.money(Business.net(w)), Fmt.money(Business.classes_fees(w) - Business.classes_wages(w)), Fmt.money(Business.store_income(w)), Fmt.money(Business.sponsor_weekly(w))])
	GameManager.delete_save()
	get_tree().quit()


## Altura de um rótulo (pelo começo do texto) dentro da rolagem da tela.
func _find(s: BaseScreen, start: String) -> int:
	var sc := s.scroll()
	for n in sc.find_children("*", "Label", true, false):
		var l := n as Label
		if l.text.to_lower().begins_with(start) and l.is_visible_in_tree():
			return int(l.global_position.y - sc.global_position.y + sc.scroll_vertical)
	return 0
