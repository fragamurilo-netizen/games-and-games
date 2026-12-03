extends Node

## A semana da luta do empresário (Press): a coletiva no cartaz da noite, a manchete depois da
## resposta, o cartaz respondido e a entrevista no octógono no resultado. Para conferir a frente 2
## da 2.0. Roda pelo design_shots.gd com --runner=press_shots_runner [-- --pick=provocar].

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
	var pick := "provocar"
	var talk := 0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--pick="):
			pick = a.substr(7)
		elif a.begins_with("--talk="):
			talk = int(a.substr(7))
	GameManager.delete_save()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(8)
	var w := Career.new_career("Equipe Nova Era", "", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 250000.0, 2027)
	var y := w.year()
	var m := w.month()
	var pros: Array = w.fighters.values().filter(func(f: Fighter) -> bool: return f.team_id < 0 and not f.retired and f.stage(y, m) == "profissional")
	pros.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.level() > b.level())
	for f: Fighter in [pros[2], pros[5], pros[9]]:
		f.team_id = w.user_team_id
		f.contract = {"cut": 0.2, "fights": 5}
	GameManager.start_career(w)
	w.tut["on"] = false
	w.tut["skipped"] = true
	w.tut["tips_on"] = false
	w.pops.clear()
	var guard := 0
	while Career.pending_user_bouts(w).is_empty() and guard < 30:
		guard += 1
		if not w.offers.is_empty() and guard > 2:
			Matchmaker.accept_offer(w, w.offers[0])
		Career.advance_week(w)
	w.pops.clear()
	var b: Bout = Career.pending_user_bouts(w)[0]
	UIManager.goto("hub")
	UIManager.current().refresh()
	await _shot("40_coletiva")
	var hub: BaseScreen = UIManager.current()
	hub.scroll().scroll_vertical = 520
	await _shot("40b_coletiva_respostas")
	hub.scroll().scroll_vertical = 0
	var res := Press.presser_pick(w, b, pick)
	GameManager.save_now()
	var me := Press.mine(w, b)
	PressKit._result_sheet("Coletiva", me, w, String(b.press.get("q", "")), res)
	await _shot("41_coletiva_manchete")
	UIManager.close_modal()
	hub.refresh()
	hub.scroll().scroll_vertical = 420
	await _shot("42_coletiva_respondida")
	# A luta resolvida na hora e o resultado com a entrevista.
	hub.call("_simulate", b)
	await _frames(30)
	var fs: BaseScreen = UIManager.current()
	fs.call("_end_reveal")
	await _frames(20)
	var talk_y := _find_talk(fs)
	fs.scroll().scroll_vertical = maxi(0, talk_y - 260)
	await _shot("43_entrevista")
	var opts := Press.talk_options(w, b)
	if not opts.is_empty():
		var r2 := Press.talk_pick(w, b, opts[clampi(talk, 0, opts.size() - 1)])
		GameManager.save_now()
		fs.call("_show_result", false)
		await _frames(20)
		talk_y = _find_talk(fs)
		fs.scroll().scroll_vertical = maxi(0, talk_y - 260)
		print("[entrevista] ", r2)
		await _shot("44_entrevista_feita")
	print("[coletiva] %s · %s" % [b.press.get("k", ""), b.press.get("r", "")])
	GameManager.delete_save()
	get_tree().quit()


## Altura do cartão da entrevista dentro da rolagem.
func _find_talk(fs: BaseScreen) -> int:
	var sc := fs.scroll()
	for n in sc.find_children("*", "Label", true, false):
		var l := n as Label
		if l.text.to_lower().begins_with("entrevista no oct"):
			return int(l.global_position.y - sc.global_position.y + sc.scroll_vertical)
	return 0
