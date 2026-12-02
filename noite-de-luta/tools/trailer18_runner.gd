extends Node
## Trechos do vídeo da 1.8.0 (mundo real, academia que cresce, empresário, luta 2D com finalização).
## xvfb-run -a -s "-screen 0 1900x1900x24" godot --path . --resolution 780x1688 --write-movie DIR/c.avi \
##   --fixed-fps 30 --script res://tools/design_shots.gd -- --runner=trailer18_runner --abertura
## Cada trecho sai no log como "[trecho] nome início fim" (quadros do vídeo); a montagem corta por eles.
## As lutas são escolhidas antes: o motor é simulado com a mesma semente da tela e só entram uma
## finalização e um nocaute do primeiro round.

var out_dir := "user://shots"
var prefix := ""
var _start := {}


var _luta_only := false


func _ready() -> void:
	_luta_only = "--parte=luta" in OS.get_cmdline_user_args()
	_run()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _settle() -> void:
	await _frames(4)
	var g := 0
	while Portraits.pending() > 0 and g < 1200:
		await get_tree().process_frame
		g += 1
	await _frames(3)


func _begin(name: String) -> void:
	_start[name] = Engine.get_frames_drawn()


func _end(name: String) -> void:
	print("[trecho] %s %d %d" % [name, int(_start[name]), Engine.get_frames_drawn()])


func _mark(name: String) -> void:
	print("[marca] %s %d" % [name, Engine.get_frames_drawn()])


func _scroll(to: int, frames: int) -> void:
	var sc: ScrollContainer = UIManager.current().scroll()
	if sc == null:
		return
	var from := sc.scroll_vertical
	for i in frames:
		var t := float(i + 1) / float(frames)
		t = t * t * (3.0 - 2.0 * t)
		sc.scroll_vertical = int(lerp(float(from), float(to), t))
		await get_tree().process_frame


func _quiet(w: GameWorld) -> void:
	w.tut["on"] = false
	w.tut["skipped"] = true
	w.tut["tips_on"] = false
	w.pops.clear()


func _gym(w: GameWorld, fac: Dictionary, works: Dictionary, frames: int) -> void:
	var t := w.user_team()
	t.facilities = fac
	t.works = works
	UIManager.current().refresh()
	await _frames(frames)


func _run() -> void:
	GameManager.delete_save()
	_begin("abertura")
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(8 if _luta_only else 200)
	_end("abertura")
	if not _luta_only:
		await _screens_intro()
	var w := await _career()
	if not _luta_only:
		await _screens_world(w)
	await _fast_forward(w)
	if not _luta_only:
		await _finances(w)
	await _fights(w)
	GameManager.delete_save()
	get_tree().quit()


func _screens_intro() -> void:
	UIManager.push("new_career")
	await _settle()
	var nc := UIManager.current()
	_begin("criacao")
	await _frames(25)
	for i in 5:
		nc.call("_roll_all")
		await _frames(22)
	_end("criacao")


func _career() -> GameWorld:
	var w := Career.new_career("Equipe Nova Era", "", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 250000.0, 2027)
	var y := w.year()
	var m := w.month()
	var pros: Array = w.fighters.values().filter(func(f: Fighter) -> bool: return f.team_id < 0 and f.stage(y, m) == "profissional")
	pros.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.level() > b.level())
	var fem: Array = pros.filter(func(f: Fighter) -> bool: return f.is_female())
	var men: Array = pros.filter(func(f: Fighter) -> bool: return not f.is_female() and f.nation == "BRA")
	if men.size() < 3:
		men = pros.filter(func(f: Fighter) -> bool: return not f.is_female())
	for f: Fighter in [men[0], men[2], fem[1]]:
		f.team_id = w.user_team_id
		f.contract = {"cut": 0.2, "fights": 5}
	StaffMarket.hire(w, w.staff_market[0])
	StaffMarket.hire(w, w.staff_market[1])
	GameManager.start_career(w)
	_quiet(w)
	return w


func _screens_world(w: GameWorld) -> void:
	var y := w.year()
	var m := w.month()
	# Academia que cresce.
	UIManager.goto("hub")
	UIManager.switch_area("gym")
	await _gym(w, {}, {}, 1)
	await _settle()
	_begin("academia")
	await _frames(30)
	await _gym(w, {"tatame": 1}, {"key": "ringue", "left": 4, "to": 1}, 30)
	await _gym(w, {"tatame": 1, "ringue": 1}, {"key": "fisico", "left": 3, "to": 1}, 30)
	await _gym(w, {"tatame": 2, "ringue": 2, "fisico": 1, "recup": 1}, {"key": "aloja", "left": 2, "to": 1}, 30)
	await _gym(w, {"tatame": 2, "ringue": 2, "fisico": 2, "recup": 2, "aloja": 1}, {}, 30)
	await _gym(w, {"tatame": 3, "ringue": 3, "fisico": 3, "recup": 3, "aloja": 3}, {}, 50)
	_end("academia")
	w.user_team().facilities = {"tatame": 1, "ringue": 1}
	w.user_team().works = {}
	# Mercado da terra e a proposta.
	UIManager.switch_area("market")
	var ms: BaseScreen = UIManager.current()
	ms.set("_from", "terra")
	ms.refresh()
	await _settle()
	_begin("mercado")
	await _frames(35)
	await _scroll(500, 45)
	await _frames(15)
	_end("mercado")
	var home_am: Fighter = null
	for f: Fighter in w.fighters.values():
		if home_am == null and not f.retired and f.team_id < 0 and f.nation == "BRA" and f.stage(y, m) == "amador" and f.city == "Recife":
			home_am = f
	if home_am == null:
		for f: Fighter in w.fighters.values():
			if home_am == null and not f.retired and f.team_id < 0 and f.nation == "BRA" and f.stage(y, m) == "amador":
				home_am = f
	if home_am != null:
		ContractSheet.open(w, home_am, func(): pass)
		await _settle()
		_begin("proposta")
		await _frames(80)
		_end("proposta")
		UIManager.close_modal()
	# Ranking e um daguestanês com o passado da liga.
	UIManager.switch_area("rankings")
	await _settle()
	_begin("ranking")
	await _frames(35)
	await _scroll(500, 40)
	await _frames(10)
	_end("ranking")
	var dag: Fighter = null
	for f: Fighter in w.fighters.values():
		if not f.retired and f.team_id >= 0 and String(f.look.get("cu", "")).begins_with("dag") and f.level() >= 72:
			dag = f
			break
	if dag != null:
		UIManager.push("fighter", {"id": dag.id})
		await _settle()
		_begin("ficha_dag")
		await _frames(60)
		_end("ficha_dag")
		UIManager.current().set("_tab", "carreira")
		UIManager.current().refresh()
		await _settle()
		_begin("historico")
		await _frames(25)
		await _scroll(900, 60)
		await _frames(20)
		_end("historico")
		UIManager.back()


func _fast_forward(w: GameWorld) -> void:
	# Meio ano depois: o caixa do dono que também é empresário.
	var guard := 0
	while guard < 26:
		guard += 1
		for o: Dictionary in w.offers.duplicate():
			if w.offers.has(o):
				Matchmaker.accept_offer(w, o)
		for b: Bout in Career.pending_user_bouts(w):
			Career.simulate(w, b)
		Career.advance_week(w, true)
	w.user_team().balance = maxf(w.user_team().balance, 180000.0)
	w.user_team().facilities = {"tatame": 2, "ringue": 2, "fisico": 2, "recup": 1, "aloja": 1}
	_quiet(w)


func _finances(w: GameWorld) -> void:
	UIManager.goto("hub")
	UIManager.switch_area("gym")
	UIManager.current().refresh()
	await _settle()
	var sc: ScrollContainer = UIManager.current().scroll()
	var fin_y := 0
	for l: Node in UIManager.current().find_children("*", "Label", true, false):
		if (l as Label).text == "Finanças" or (l as Label).text == I18n.t("Finanças"):
			fin_y = int((l as Label).global_position.y - sc.global_position.y + sc.scroll_vertical) - 40
	_begin("financas")
	await _frames(10)
	await _scroll(fin_y, 45)
	await _frames(60)
	_end("financas")


func _fights(w: GameWorld) -> void:
	# As lutas: uma finalização e um nocaute, no primeiro round.
	AppSettings.fight_view = "2d"
	var sub_b: Bout = null
	var ko_b: Bout = null
	var best_sub := 999.0
	var best_ko := 999.0
	for b: Bout in w.bouts.values():
		if b.status == "feita" or w.event(b.event_id) == null:
			continue
		var fa := w.fighter(b.a)
		var fb := w.fighter(b.b)
		if fa == null or fb == null:
			continue
		var res := Career.engine_for(w, b, true).run_all()
		var t := float(res.get("time", 999.0))
		var rr := int(res.get("round", 9))
		var meth := String(res.get("method", ""))
		if meth == "FIN" and t >= 30.0 and (rr - 1) * 1000.0 + t < best_sub:
			best_sub = (rr - 1) * 1000.0 + t
			sub_b = b
		if rr != 1:
			continue
		if meth == "FIN" and false:
			best_sub = t
			sub_b = b
		elif meth in ["KO", "TKO"] and t >= 45.0 and t < best_ko:
			best_ko = t
			ko_b = b
	var seed0 := w.seed
	var k := 0
	while sub_b == null and k < 60:
		k += 1
		w.seed = seed0 + k * 7919
		for b: Bout in w.bouts.values():
			if b.status == "feita" or w.event(b.event_id) == null or w.fighter(b.a) == null or w.fighter(b.b) == null:
				continue
			var res := Career.engine_for(w, b, true).run_all()
			var t := float(res.get("time", 999.0))
			if String(res.get("method", "")) == "FIN" and int(res.get("round", 9)) == 1 and t >= 30.0 and t < best_sub:
				best_sub = t
				sub_b = b
		if sub_b == null:
			w.seed = seed0
	if "--so=sub" in OS.get_cmdline_user_args():
		ko_b = null
	print("escolhidas: sub %s em %.0f s, ko %s em %.0f s" % [str(sub_b.id if sub_b else -1), best_sub, str(ko_b.id if ko_b else -1), best_ko])
	for pair: Array in [["luta_sub", sub_b], ["luta_ko", ko_b]]:
		var b: Bout = pair[1]
		if b == null:
			continue
		var name := String(pair[0])
		UIManager.goto("hub")
		UIManager.push("fight", {"bout": b.id, "spectator": true})
		var fs := UIManager.current()
		fs.set("_speed", 0)
		await _settle()
		var last_r := int(Career.engine_for(w, b, true).run_all().get("round", 1))
		var g := 0
		var started := false
		if last_r == 1:
			started = true
			_begin(name)
		while String(fs.get("_state")) != "done" and g < 30 * 400:
			g += 1
			var e: FightEngine = fs.get("_e")
			if not started:
				if e.round_no >= last_r and String(fs.get("_state")) == "round":
					started = true
					_begin(name)
				elif String(fs.get("_state")) == "round":
					fs.set("_clock", 99999.0)
					fs.set("_skip", true)
			if String(fs.get("_state")) == "corner":
				var foot: VBoxContainer = fs.footer()
				var btns := foot.find_children("*", "Button", true, false)
				if not btns.is_empty():
					(btns[0] as Button).pressed.emit()
			await get_tree().process_frame
		_mark(name + "_fim")
		await _frames(240)
		_end(name)
		print("resultado %s: %s" % [name, str(b.result)])
