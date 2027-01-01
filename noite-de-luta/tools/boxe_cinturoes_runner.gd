extends Node
## Cinturões por entidade nas telas do boxe: carreira de quem tem cinturão, propostas com unificação, ranking com
## as plaquinhas e a faixa dos quatro cinturões, e a história da categoria.
## godot --headless --path . --script res://tools/design_shots.gd -- --runner=boxe_cinturoes_runner [--out=DIR] [--pc]
const League := preload("res://scripts/systems/boxing_world.gd")
var out_dir := "user://boxe-cinturoes"
var prefix := ""
var checks := 0
var failures := 0
var path := "user://boxe-cinturoes-%d.cpb" % Time.get_ticks_usec()
var headless := DisplayServer.get_name() == "headless"


func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(text)


func _shot(title: String, page: BaseScreen) -> void:
	for frame in (2 if headless else 6):
		await get_tree().process_frame
	if not headless:
		for frame in 1300:
			if Portraits.pending() == 0 and not BeltStudio.busy():
				break
			await get_tree().process_frame
		for frame in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out_dir.path_join(title + ".png"))
	var view := page.scroll()
	_check(view.get_h_scroll_bar().max_value <= view.size.x + 2.0, "Largura " + title)
	print("Cinturões ", title)


func _texts(node: Node, into: PackedStringArray) -> void:
	if node is Label and (node as Label).is_visible_in_tree():
		into.append((node as Label).text)
	if node is Button and (node as Button).is_visible_in_tree():
		into.append((node as Button).text)
	for child in node.get_children():
		_texts(child, into)


func _has(page: Node, piece: String) -> bool:
	var all := PackedStringArray()
	_texts(page, all)
	for line in all:
		if line.to_lower().contains(piece.to_lower()):
			return true
	return false


func _ready() -> void:
	if headless:
		Portraits.process_mode = Node.PROCESS_MODE_DISABLED
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	for i in 8:
		await get_tree().process_frame
	UIManager.goto("menu")
	UIManager.push("boxing", {"path": path, "seed": 78})
	var home = UIManager.current()
	var l = home.league
	# Uma categoria em que o segundo do ranking começa com cinturão de entidade.
	var d := -1
	for k in l.ladder.size():
		if not l.belts_of(int(l.ladder[k][1])).is_empty() and l.belts_of(int(l.ladder[k][0])).size() < League.BODIES.size():
			d = k
			break
	_check(d >= 0, "há categoria com cinturão fora do campeão mundial")
	home.group = d
	home._navigate("ranking")
	await _shot("01-ranking", home)
	_check(_has(home, "LAB") and _has(home, "UGR"), "o ranking mostra as entidades")
	home._navigate("choose")
	home._start(int(l.ladder[d][1]))
	await _shot("02-carreira", home)
	var me: Fighter = l.w.fighter(l.player)
	_check(not l.belts_of(me.id).is_empty() and _has(home, home.title_name(l, me)), "a carreira mostra o título de quem tem cinturão")
	var champ := int(l.crowns[d])
	_check(l.options().has(champ), "campeão de entidade pode desafiar o campeão mundial")
	var offer: Dictionary = l.quote(me.id, champ)
	_check(bool(offer.unify) and home.stage_name(offer).contains("Unificação"), "a proposta contra outro campeão é unificação")
	home.opp = champ
	home.refresh()
	await _shot("03-proposta-unificacao", home)
	_check(_has(home, "Unificar"), "o botão chama a unificação")
	home._division_story(d)
	await _shot("04-historia", home)
	UIManager.close_modal()
	# Luta de unificação até o fim, na tela de verdade: a chamada do locutor fala em unificado ou indiscutível.
	home._book()
	home.refresh()
	home._live(l.pending, "career")
	var ring = UIManager.current()
	_check(ring.screen_name == "boxing_fight", "a luta abre")
	ring.set_process(false)
	var guard := 0
	while ring._state != "done" and ring._state != "ceremony" and guard < 40:
		guard += 1
		ring._start_round()
		await get_tree().process_frame
		ring._stage.set_process(false)
		ring._stage.intro = false
		if guard == 1:
			_check(bool(ring._stage.bout_info.get("title", false)) and bool(ring._stage._info[0].get("champ", false)) and bool(ring._stage._info[1].get("champ", false)),
				"os dois sobem como campeões e o locutor anuncia o cinturão")
			ring._skip()
		ring._set_speed(2)
		for frame in 20000:
			if ring._state != "live":
				break
			if is_instance_valid(ring._moment_card):
				ring._moment_card.pick_index(0)
			ring._stage._process(1.0 / 30.0)
			ring._process(1.0 / 30.0)
	var result: Dictionary = ring._engine.result
	if int(result.winner) >= 0:
		_check(ring._state == "ceremony", "a unificação termina na cerimônia")
		var cap := String(ring._stage._ann_caption)
		_check(cap.contains("UNIFICAD") or cap.contains("INDISCUT"), "o locutor chama o campeão unificado (%s)" % cap)
	if ring._state == "ceremony":
		ring._skip()
	_check(ring._state == "done", "a luta chega ao resultado")
	await _shot("05-resultado", ring)
	# Torneio de exibição: chave de oito, uma luta assistida na tela de verdade e o resto simulado.
	UIManager.back()
	await get_tree().process_frame
	home = UIManager.current()
	_check(home.screen_name == "boxing", "volta ao boxe depois da luta")
	# Campeão unificado vê o prazo de cada entidade na carreira. A luta acima pode ter ido para qualquer lado, então
	# a prova arruma a situação: o atleta fica com a LAB e a FCB.
	if l.rank_of(l.player) != 0:
		l.belts[d][1] = l.player
		l.belts[d][2] = l.player
		l.belt_runs[d][1] = 3
		l.belt_runs[d][2] = 0
		home._navigate("camp")
		await _shot("05b-prazo-das-entidades", home)
		_check(_has(home, "para manter o cinturão") and _has(home, "em até 1 luta "), "campeão unificado vê o prazo das entidades")
		_check(l.options().has(l.belt_challenger(d, 1)) and l.options().has(l.belt_challenger(d, 2)), "os desafiantes das entidades estão entre as propostas")
		_check(_has(home, "Desafiante da LAB"), "a proposta diz de qual entidade é o desafiante")
	home._cup_drop()
	home._navigate("quick")
	home._quick_page = "torneio"
	home.group = d
	home.refresh()
	await _shot("06-torneio-inscricao", home)
	home._cup_start()
	_check((home.cup.stages as Array).size() == 1 and (home.cup.stages[0] as Array).size() == 4, "chave de oito abre com quatro lutas")
	_check(int(home.cup.stages[0][0].a) == int(l.ladder[d][0]) and int(home.cup.stages[0][0].b) == int(l.ladder[d][7]), "o primeiro enfrenta o oitavo")
	var before: Array = l.belts.duplicate(true)
	var record: String = l.w.fighter(int(l.ladder[d][0])).record_text()
	home._cup_watch()
	ring = UIManager.current()
	_check(ring.screen_name == "boxing_fight" and ring._mode == "friendly", "a luta do torneio abre como exibição")
	ring.set_process(false)
	guard = 0
	while ring._state != "done" and guard < 40:
		guard += 1
		if ring._state == "ceremony":
			ring._skip()
			continue
		ring._start_round()
		await get_tree().process_frame
		ring._stage.set_process(false)
		ring._stage.intro = false
		if guard == 1:
			ring._skip()
		ring._set_speed(2)
		for frame in 20000:
			if ring._state != "live":
				break
			if is_instance_valid(ring._moment_card):
				ring._moment_card.pick_index(0)
			ring._stage._process(1.0 / 30.0)
			ring._process(1.0 / 30.0)
	_check(ring._state == "done" and int(home.cup.stages[0][0].w) != 0, "o resultado da luta assistida entra na chave")
	UIManager.back()
	await get_tree().process_frame
	home = UIManager.current()
	await _shot("07-torneio-chave", home)
	home._cup_sim(true)
	var sizes := []
	for stage: Array in home.cup.stages:
		sizes.append(stage.size())
	var champion: int = home._cup_champion()
	_check(sizes == [4, 2, 1] and champion != 0 and home._cup_next().is_empty(), "o torneio fecha com um campeão")
	_check(l.belts == before and l.w.fighter(int(l.ladder[d][0])).record_text() == record, "o torneio não mexe em cinturão nem em cartel")
	await _shot("08-torneio-campeao", home)
	_check(_has(home, "DO TORNEIO"), "a tela mostra quem venceu o torneio")
	var kept: Dictionary = home.cup.duplicate(true)
	home.cup = {}
	home._cup_load()
	_check(home.cup == kept, "o torneio volta do arquivo")
	home._cup_drop()
	_check(home.cup.is_empty() and not FileAccess.file_exists(home.CUP_PATH), "encerrar apaga o torneio")
	print("Cinturões nas telas • %d verificações, %d falhas" % [checks, failures])
	UIManager.goto("menu")
	for frame in 12:
		await get_tree().process_frame
	main.queue_free()
	await get_tree().process_frame
	UIManager.stack.clear()
	UIManager.stacks.clear()
	UIManager.main = null
	for suffix in ["", ".bak"]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))
	get_tree().quit(1 if failures else 0)
