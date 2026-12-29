extends Node

## O momento da carreira na ficha, os pedidos na caixa e as matérias novas do Combate. Roda pelo design_shots.gd com
## --runner=carreira_viva_shots_runner --mundo=/tmp/w.json (um mundo guardado pelo materias_probe.gd).

var out_dir := "user://shots"
var prefix := ""


func _ready() -> void:
	_run()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


## A tela só é desenhada na hora da captura (rode com --fixed-fps 60: a espera é contada em quadros).
func _shot(name: String) -> void:
	RenderingServer.render_loop_enabled = false
	await _frames(40)
	var wait := 0
	while Portraits.pending() > 0 and wait < 900:
		await get_tree().process_frame
		wait += 1
	RenderingServer.render_loop_enabled = true
	await _frames(4)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s%s.png" % [out_dir, prefix, name])
	RenderingServer.render_loop_enabled = false
	print("[tela] ", name)


func _run() -> void:
	GameManager.delete_save()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(8)
	var from := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--mundo="):
			from = a.substr(8)
	var w := GameWorld.from_dict(JSON.parse_string(FileAccess.get_file_as_string(from)))
	var pros: Array = w.fighters.values().filter(func(f: Fighter) -> bool: return f.is_pro() and not f.retired and f.nation == "BRA" and f.bout_id < 0 and f.injury.is_empty() and f.fights() >= 8 and Promotions.on_roster(w, f))
	pros.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.popularity > b.popularity)
	for f: Fighter in pros.slice(4, 9):
		f.team_id = w.user_team_id
		f.contract = {"cut": 0.2, "fights": 8, "since": w.week}
	GameManager.start_career(w)
	for k: String in ["on", "tips_on"]:
		w.tut[k] = false
	w.tut["skipped"] = true
	w.pops.clear()
	var a0: Fighter = pros[4]
	var b0: Fighter = pros[5]
	Fase.start(w, a0, "salto", "tarde")
	Fase.start(w, b0, "ma_fase", "serie")
	Fase.start(w, pros[6], "renasceu", "academia", pros[6].team_id)
	pros[6].vida["sens"] = {"s": w.week, "st": "alta"}
	var rival: Fighter = null
	for o: Fighter in w.fighters.values():
		if o.division == a0.division and o.id != a0.id and w.rank_of(o) == 3:
			rival = o
	Pedidos.open(w, a0, "adversario", {"o": rival.id})
	Pedidos.open(w, b0, "camp", {})
	var c0 := Pedidos.open(w, pros[7], "luta", {"n": 23})
	Decisions.resolve(w, int(c0["id"]), 0)
	Inbox.scan(w)
	UIManager.goto("team")
	await _shot("01_equipe")
	UIManager.push("fighter", {"id": a0.id})
	await _frames(10)
	_to("momento")
	await _shot("02_ficha_momento")
	DecisionSheet.open(w, int(Decisions.find(w, "pedido", a0.id)["id"]), func() -> void: pass)
	await _shot("03_pedido")
	UIManager.close_modal()
	DecisionSheet.open(w, int(Decisions.find(w, "pedido", b0.id)["id"]), func() -> void: pass)
	await _shot("04_pedido_camp")
	UIManager.close_modal()
	UIManager.back()
	UIManager.push("fighter", {"id": pros[7].id})
	await _frames(10)
	_to("você prometeu")
	await _shot("05_ficha_promessa")
	UIManager.back()
	UIManager.push("fighter", {"id": pros[6].id, "tab": "carreira"})
	await _frames(10)
	_to("renascimento")
	await _shot("06_linha_do_tempo")
	UIManager.back()
	UIManager.push("inbox")
	await _shot("07_caixa")
	UIManager.back()
	# As edições do mundo guardado podem ser de antes das matérias novas.
	Career.advance_week(w, true)
	UIManager.push("combate")
	await _shot("08_combate")
	UIManager.back()
	var n := 9
	var seen := {}
	for i in 6:
		for art: Dictionary in Combate.latest(w).get("a", []):
			var k := String(art.k)
			if seen.has(k) or not k in ["resultado", "previa", "perfil", "sensacao", "fase", "queixa"]:
				continue
			seen[k] = true
			UIManager.push("combate", {"art": art})
			await _frames(6)
			await _shot("%02d_%s" % [n, k])
			UIManager.current().scroll().scroll_vertical = 620
			await _shot("%02d_%s_b" % [n, k])
			UIManager.back()
			n += 1
		if seen.size() >= 6:
			break
		w.pops.clear()
		Career.advance_week(w, true)
	GameManager.delete_save()
	get_tree().quit()


## Leva a rolagem até o rótulo que começa por `start`.
func _to(start: String) -> void:
	var s: BaseScreen = UIManager.current()
	var sc := s.scroll()
	for n in sc.find_children("*", "Label", true, false):
		var l := n as Label
		if l.text.to_lower().begins_with(start) and l.is_visible_in_tree():
			sc.scroll_vertical = maxi(0, int(l.global_position.y - sc.global_position.y + sc.scroll_vertical) - 160)
			return
	print("não achou: ", start)
