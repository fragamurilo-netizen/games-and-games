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
	var a0 := int(_arg("a", "0"))
	var n := int(_arg("n", "24"))
	var every := int(_arg("every", "15"))
	await _frames(a0)
	for k in n:
		await _shot("noite_%03d" % (a0 + k * every))
		await _frames(every - 1)
	GameManager.delete_save()
	get_tree().quit()
