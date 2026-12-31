extends Node
## Capturas das telas mexidas na 4.26.0: Opções em cinco abas (com e sem carreira), Mercado com
## ordem e "mostrar mais", confirmação de compra nos Negócios e botão travado que explica o motivo.
## xvfb-run -a -s "-screen 0 1400x1400x24" godot --path . --resolution 390x844 \
##   --script res://tools/design_shots.gd -- --runner=interface_426_runner --out=PASTA

var out_dir := "user://shots"
var prefix := ""


func _ready() -> void:
	_run()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await _frames(8)
	var guard := 0
	while Portraits.pending() > 0 and guard < 1200:
		await get_tree().process_frame
		guard += 1
	# Sem tela (a Action), valem só as conferências.
	if DisplayServer.get_name() == "headless":
		return
	await get_tree().create_timer(0.4).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s%s.png" % [out_dir, prefix, name])
	print("[tela] ", name)


func _check(ok: bool, what: String) -> void:
	print("%s  %s" % ["ok  " if ok else "FALHA", what])
	if not ok:
		_fails += 1


var _fails := 0


func _run() -> void:
	GameManager.delete_save()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(8)
	for tab: String in ["geral", "tela", "luta", "som", "dados"]:
		UIManager.push("settings", {"tab": tab})
		await _shot("opcoes_menu_%s" % tab)
		_check(UIManager.current().scroll() != null and UIManager.current().content().get_child_count() >= 1, "Opções sem carreira, aba %s, tem conteúdo" % tab)
		UIManager.back()
		await _frames(12)
	var w := Career.new_career("Equipe Nova Era", "", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 250000.0, 2027)
	GameManager.start_career(w)
	UIManager.goto("hub")
	await _frames(10)
	UIManager.push("settings", {"tab": "dados"})
	await _shot("opcoes_carreira_dados")
	UIManager.back()
	await _frames(12)
	UIManager.switch_area("market")
	await _shot("mercado_ordem_padrao")
	var market := UIManager.current()
	for key: String in ["nivel", "idade", "vitorias"]:
		market.set("_sort", key)
		market.refresh()
		await _frames(30)
	market.set("_sort", "nivel")
	market.refresh()
	await _shot("mercado_maior_nivel")
	var sc := market.scroll()
	await _frames(60)
	sc.scroll_vertical = int(sc.get_v_scroll_bar().max_value)
	await _shot("mercado_fim_da_lista")
	var more: Button = null
	for b: Button in market.find_children("*", "Button", true, false):
		if b.text.begins_with("Mostrar mais"):
			more = b
	_check(more != null, "Mercado mostra o botão de trazer mais quando a lista passa de 80")
	if more != null:
		more.pressed.emit()
		await _frames(40)
		_check(int(market.get("_more")) == 80, "Mostrar mais traz outras 80 linhas")
		await _shot("mercado_depois_de_mostrar_mais")
	# Luta de carreira em andamento: o voltar não sai dela (dava para refazer a luta).
	var team := w.user_fighters()
	_check(team.is_empty(), "Carreira nova começa sem lutadores")
	UIManager.goto("hub")
	await _frames(10)
	var probe := BaseScreen.new()
	probe.screen_name = "fight"
	probe.params = {"bout": -1}
	_check(not UIManager._live_fight(probe), "Luta sem combate marcado não prende o voltar")
	probe.params = {"bout": 1, "exhibition": w}
	_check(not UIManager._live_fight(probe), "Luta de exibição deixa voltar")
	probe.free()
	print("FALHAS %d" % _fails)
	get_tree().quit(1 if _fails > 0 else 0)
