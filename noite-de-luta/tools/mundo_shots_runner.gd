extends Node
## Capturas da 1.56.0 (mundo fora do octógono): abas Redes e Outras ligas do Combate, listas de
## dinheiro e redes, ficha de quem é de liga rival, cartão "Redes e dinheiro" e a academia.
## xvfb-run -a -s "-screen 0 1400x1400x24" godot --path . --resolution 390x844 --script res://tools/design_shots.gd -- --runner=mundo_shots_runner --out=DIR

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


## Rola a tela até o primeiro texto que começa com `text` ficar no alto.
func _scroll_to(text: String) -> void:
	await _frames(4)
	for n in get_tree().root.find_children("*", "Label", true, false):
		var l := n as Label
		if not l.is_visible_in_tree() or not l.text.begins_with(text):
			continue
		var p := l.get_parent()
		while p != null and not (p is ScrollContainer):
			p = p.get_parent()
		if p == null:
			continue
		var sc := p as ScrollContainer
		sc.scroll_vertical = int(l.global_position.y - sc.global_position.y) + sc.scroll_vertical - 12
		await _frames(3)
		return


func _run() -> void:
	GameManager.delete_save()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(8)
	var w := Career.new_career("Equipe Nova Era", "", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 250000.0, 2027)
	var y := w.year()
	var m := w.month()
	var pros: Array = w.fighters.values().filter(func(f: Fighter) -> bool: return f.team_id < 0 and not f.retired and f.stage(y, m) == "profissional")
	pros.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.level() > b.level())
	for f: Fighter in [pros[0], pros[3], pros[6]]:
		f.team_id = w.user_team_id
		f.contract = {"cut": 0.2, "fights": 8}
	StaffMarket.hire(w, w.staff_market[0])
	GameManager.start_career(w)
	# Quase um ano: a temporada da VFL passa das semifinais e o feed enche.
	for i in 40:
		for o: Dictionary in w.offers.duplicate():
			if w.offers.has(o):
				Matchmaker.accept_offer(w, o)
		Career.advance_week(w, true)
		if i % 8 == 0:
			await get_tree().process_frame
	UIManager.goto("hub")
	UIManager.push("combate", {"tab": "redes"})
	await _shot("80_combate_redes")
	UIManager.replace("combate", {"tab": "ligas"})
	await _shot("81_combate_outras_ligas")
	UIManager.replace("combate", {"tab": "listas"})
	await _shot("82_combate_listas")
	await _scroll_to("MAIS BEM PAGOS")
	await _scroll_to("Mais bem pagos")
	await _shot("82b_combate_mais_bem_pagos")
	# Ficha de um campeão (ou do mais caro) de liga rival.
	var lf: Fighter = null
	for o: String in Leagues.KINDS:
		for f: Fighter in Leagues.roster(w, o):
			if lf == null or f.level() > lf.level():
				lf = f
	if lf != null:
		UIManager.push("fighter", {"id": lf.id})
		await _shot("83_ficha_liga_rival")
		await _scroll_to(Leagues.name_of(Leagues.org_of(lf)))
		await _shot("83b_ficha_cartao_da_liga")
	# O mais seguido do mundo: cartão Redes e dinheiro.
	var star: Fighter = null
	for f: Fighter in w.fighters.values():
		if not f.retired and f.is_pro() and (star == null or Social.followers(f) > Social.followers(star)):
			star = f
	UIManager.push("fighter", {"id": star.id})
	await _shot("84_ficha_estrela")
	await _scroll_to("Redes e dinheiro")
	await _scroll_to("REDES E DINHEIRO")
	await _shot("84b_ficha_redes_e_dinheiro")
	UIManager.goto("hub")
	UIManager.switch_area("gym")
	await _scroll_to("Mensalidades (")
	await _shot("85_academia_comissoes")
	get_tree().quit()
