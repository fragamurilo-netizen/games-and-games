extends Node
## Elencos das outras organizações, aviso do assistente, arte de lenda e aviso rápido (4.20).
## Confere tudo sem tela e, com janela, grava as capturas em --out=.
## godot --headless --path . --script res://tools/design_shots.gd -- --runner=elencos_runner

const Status := preload("res://scripts/systems/legend_status.gd")
var out_dir := "user://shots"
var prefix := ""
var fails := 0


func _ready() -> void:
	_run()


func _ok(cond: bool, what: String) -> void:
	print(("ok   " if cond else "FALHA ") + what)
	fails += int(not cond)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await _frames(6)
	if DisplayServer.get_name() == "headless":
		return
	var waited := 0
	while Portraits.pending() > 0 and waited < 900:
		await get_tree().process_frame
		waited += 1
	await _frames(4)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s%s.png" % [out_dir, prefix, name])
	print("[tela] ", name)


func _show(name: String, screen: String, args: Dictionary) -> void:
	UIManager.push(screen, args)
	await _frames(4)
	_ok(is_instance_valid(UIManager.current()) and UIManager.current().scroll() != null, "abre " + name)
	await _shot(name)
	UIManager.back()
	await _frames(3)


func _run() -> void:
	GameManager.delete_save()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(8)
	RealWorld.pending = true
	var w := Org.new_career("UFC", "UFC", "USA", Color("#D20A0A"), Color("#F1F0EC"), Org.START_FUNDS[1], 2027, "Las Vegas", "", true)
	w.delegate_cards = true
	GameManager.start_career(w)
	Career.advance_week(w, true)
	print("preside o UFC: ", w.plays_ufc(), " · elenco grande: ", Promotions.expanded(w))
	var all := OrgWatch.rosters(w)
	var codes := OrgWatch.codes(all)
	print("organizações: ", codes.map(func(c: String) -> String: return "%s %d" % [OrgWatch.name_of(w, c), (all[c] as Array).size()]))
	_ok(codes.size() >= 3, "há elenco de outras organizações")
	_ok(not all.has(OrgWatch.own(w)), "a organização do jogador fica de fora")
	var everyone: Array = []
	for c: String in codes:
		everyone.append_array(all[c])
		_ok(OrgWatch.name_of(w, c) != "", "nome da casa " + c)
	_ok(everyone.all(func(f: Fighter) -> bool: return not f.retired and f.is_pro()), "só profissional na ativa")
	var young := OrgWatch.prospects(w, everyone)
	_ok(not young.is_empty() and young.all(func(f: Fighter) -> bool: return w.age_of(f) <= OrgWatch.YOUNG), "promessas até 25 anos: %d" % young.size())
	print("promessas: ", young.slice(0, 5).map(func(f: Fighter) -> String: return f.display_name() + " " + f.record_text()))
	print("principais: ", OrgWatch.leaders(w, everyone).slice(0, 5).map(func(f: Fighter) -> String: return f.display_name() + " " + f.record_text()))
	var open := OrgWatch.signable(w, everyone)
	print("dá para assinar: ", open.size())
	# Aviso: a primeira semana só guarda a situação. Depois, quem fica livre vira aviso uma vez.
	w.assist.erase("org_open")
	var t0 := Time.get_ticks_usec()
	OrgWatch.week(w)
	print("custo do aviso: %.1f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))
	var news := w.news.size()
	_ok(w.assist.has("org_open"), "guarda a situação do mercado")
	OrgWatch.week(w)
	_ok(w.news.size() == news, "sem novidade não avisa")
	var seen: Dictionary = w.assist["org_open"]
	if not seen.is_empty():
		var id := String(seen.keys()[0])
		seen.erase(id)
		OrgWatch.week(w)
		_ok(w.news.size() == news + 1 and (w.news.back().fighters as Array).has(int(id)), "avisa quem ficou livre: " + String(w.news.back().text))
		OrgWatch.week(w)
		_ok(w.news.size() == news + 1, "não repete o aviso")
		_ok(preload("res://scripts/systems/assistant_desk.gd").agenda(w).any(func(i: Dictionary) -> bool: return i.route == "elencos"), "entra na agenda do assistente")
		OrgWatch.set_alerts(w, false)
		w.assist["org_open"] = {}
		OrgWatch.week(w)
		_ok(w.news.size() == news + 1, "desligado não avisa")
		OrgWatch.set_alerts(w, true)
	else:
		_ok(false, "ninguém livre no começo para testar o aviso")
	# Lendas: as da história e quem vira na carreira.
	var olds: Array = w.fighters.values().filter(func(f: Fighter) -> bool: return Status.of(w, f))
	_ok(not olds.is_empty(), "lendas aposentadas: %d" % olds.size())
	_ok(olds.all(func(f: Fighter) -> bool: return f.retired), "lenda só depois da aposentadoria")
	olds.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.popularity > b.popularity if a.popularity != b.popularity else a.id < b.id)
	var star: Fighter = null
	for f: Fighter in w.fighters.values():
		if not f.retired and f.is_pro() and (star == null or Legacy.legacy_score(f) > Legacy.legacy_score(star)):
			star = f
	_ok(not Status.of(w, star), "campeão na ativa não tem a arte: " + star.display_name())
	star.retired = true
	_ok(Status.of(w, star) == (Legacy.legacy_score(star) >= Legacy.HOF_MIN), "quem para com legado vira lenda")
	star.retired = false
	# O aviso sai com um toque.
	UIManager.toast("A equipe não aceitou esta luta com o prazo que sobrou.", UIColors.RED)
	var live := UIManager._toast_live
	await get_tree().create_timer(0.2).timeout
	await _shot("aviso")
	var tap := InputEventMouseButton.new()
	tap.button_index = MOUSE_BUTTON_LEFT
	tap.pressed = true
	UIManager._input(tap)
	await get_tree().create_timer(0.25).timeout
	_ok(not is_instance_valid(live), "o toque tira o aviso da tela")
	for tab: String in ["nomes", "promessas", "livres", "elenco"]:
		await _show("elencos-" + tab, "elencos", {"tab": tab})
	await _show("elencos-casa", "elencos", {"tab": "nomes", "org": codes[0]})
	await _show("assistente", "assistant", {})
	await _show("mundo", "competicao", {})
	for i in mini(3, olds.size()):
		await _show("lenda-%d" % i, "fighter", {"id": olds[i].id})
	await _show("hall", "legacy", {"tab": "hall"})
	print("FALHAS ", fails)
	get_tree().quit(int(fails > 0))
