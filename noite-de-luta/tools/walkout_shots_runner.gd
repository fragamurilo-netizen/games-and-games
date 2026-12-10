extends Node
## Quadros da noite da luta (1.73): a caminhada de cada um até o octógono, a abertura do locutor, a
## apresentação no canto e, com --fim, o fim da luta e a entrevista. Rode com --fixed-fps 30:
## DISPLAY=:17 godot --path . --resolution 780x1688 --fixed-fps 30 --script res://tools/design_shots.gd -- \
##   --runner=walkout_shots_runner --out=DIR [--a=SEG] [--n=QUADROS] [--every=N]

var out_dir := "user://shots"
var prefix := ""


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s%s.png" % [out_dir, prefix, name])


func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k):
			return a.substr(k.length() + 3)
	return d


func _ready() -> void:
	GameManager.delete_save()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(8)
	var w := Career.new_career("Equipe Nova Era", "", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 250000.0, 2027)
	var y := w.year()
	var m := w.month()
	var pros: Array = w.fighters.values().filter(func(f: Fighter) -> bool: return f.team_id < 0 and not f.retired and f.stage(y, m) == "profissional")
	pros.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.level() > b.level())
	var pick := int(_arg("pick", "2"))
	for f: Fighter in [pros[pick], pros[pick + 3], pros[pick + 7]]:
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
	for f: Fighter in [w.fighter(b.a), w.fighter(b.b)]:
		print("[noite] %s  %s  %s" % [f.display_name(), f.nation, Signature.night(f)])
	if _arg("ficha", "") != "":
		# --ficha=1: a ficha do lutador da casa, no bloco "Noite de luta".
		var me: Fighter = w.fighter(b.a) if w.is_user_fighter(w.fighter(b.a)) else w.fighter(b.b)
		UIManager.goto("hub")
		UIManager.push("fighter", {"id": me.id})
		await _frames(20)
		var sc := UIManager.current()
		for l: Node in sc.find_children("*", "Label", true, false):
			if (l as Label).text == "Noite de luta" and (l as Label).is_visible_in_tree():
				sc.scroll().scroll_vertical = int((l as Label).global_position.y - sc.scroll().global_position.y + sc.scroll().scroll_vertical) - 300
				break
		await _frames(10)
		await _shot("ficha_noite")
		GameManager.delete_save()
		get_tree().quit()
		return
	UIManager.goto("hub")
	UIManager.push("fight", {"bout": b.id})
	var fs := UIManager.current()
	fs.set("_speed", 0)
	AppSettings.fight_speed = 0
	fs.call("_controls")
	await _frames(4)
	var g := 0
	while Portraits.pending() > 0 and g < 600:
		await get_tree().process_frame
		g += 1
	var st: FightStage2D = fs.get("_stage")
	# Espera a caminhada começar (o primeiro lance do round 1 chega com o relógio).
	g = 0
	while st != null and not st._walk_on() and g < 900:
		await get_tree().process_frame
		g += 1
	print("[noite] caminhada: ", st._walk_on() if st != null else false, " depois de ", g, " quadros")
	# --rito=a,b troca o gesto no canto de cada um (para conferir todos os gestos).
	var rito := _arg("rito", "")
	if rito != "" and st != null:
		var rs := rito.split(",")
		for i in mini(2, rs.size()):
			(st._info[i] as Dictionary)["ritual"] = rs[i]
	var a0 := int(_arg("a", "0"))
	var n := int(_arg("n", "24"))
	var every := int(_arg("every", "15"))
	if _arg("fim", "") != "":
		# --fim=SEG: pula a luta até o fim e fotografa a partir de SEG segundos depois do anúncio
		# (a entrevista começa em CageInterview.T0). --fala=1 escolhe a primeira fala do cartão.
		var ann0 := float(_arg("fim", "6.5"))
		g = 0
		while String(fs.get("_state")) != "done" and g < 20000:
			if String(fs.get("_state")) == "round":
				fs.set("_clock", 99999.0)
				fs.set("_skip", true)
			elif String(fs.get("_state")) == "corner":
				fs.call("_start_round")
			await get_tree().process_frame
			g += 1
		print("[noite] fim: ", fs.get("_state"), " método ", st._method, " vencedor ", st._winner, " depois de ", g, " quadros")
		g = 0
		while st._ann < ann0 and g < 3000:
			await get_tree().process_frame
			g += 1
		if _arg("fala", "") != "":
			var w2 := GameManager.world
			var opts := Press.talk_options(w2, b)
			if not opts.is_empty():
				var o: Dictionary = opts[0]
				Press.talk_pick(w2, b, o)
				st.interview_say(int(fs.get("_side")), String(o.get("quote", "")))
				print("[noite] fala escolhida: ", o.get("quote", ""))
		print("[noite] anúncio em ", st._ann, " entrevista ", st._iv != null)
		for k in n:
			await _shot("noite_%03d" % (k * every))
			if k == 0 or k % 4 == 0:
				print("[noite] q%d ann=%.2f legenda=%s" % [k, st._ann, st._caption])
				if st._iv != null:
					print("[noite]   x: ", [snappedf(st.rigs[0].px, 0.01), snappedf(st.rigs[1].px, 0.01)], " repórter ", snappedf(st._iv.rep.px, 0.01),
						" alvo ", snappedf(st._iv.x_to, 0.01), " c ", snappedf(st._ann_c, 0.01), " sw ", st._iv._sw, " dir ", [st.rigs[0].dir, st.rigs[1].dir, st._iv.rep.dir])
			await _frames(every - 1)
		GameManager.delete_save()
		get_tree().quit()
		return
	await _frames(a0)
	for k in n:
		await _shot("noite_%03d" % (a0 + k * every))
		await _frames(every - 1)
	GameManager.delete_save()
	get_tree().quit()
