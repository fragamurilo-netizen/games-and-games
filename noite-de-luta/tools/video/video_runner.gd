extends "res://tools/trailer_runner.gd"
## Trechos do vídeo de apresentação (1.51.0), gravados com o Movie Maker como o trailer.
## --parte=gestao: criação com logo, academia, editor de logo e camp.
## --parte=ufc: presidente do UFC (criação, card, sede, noite, luta principal, cinturões).
## Sem --parte, as cenas do empresário do trailer_runner.


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if "--parte=gestao" in args:
		_run_gestao()
	elif "--parte=ufc" in args:
		_run_ufc()
	else:
		_run_manager()


func _run_gestao() -> void:
	GameManager.delete_save()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(8)
	UIManager.goto("new_career")
	await _settle()
	var nc: BaseScreen = UIManager.current()
	nc.set("_role", "empresario")
	nc.set("_name", "Matilha Fight Team")
	nc.set("_style", 2)
	nc.refresh()
	await _settle()
	_begin("criacao")
	await _frames(20)
	await _scroll(700, 40)
	for i in 5:
		nc.set("_style", (i + 2) % 6)
		nc.set("_icon", [-1, 3, 5, 9, 15][i])
		nc.refresh()
		await _frames(2)
		var sc: ScrollContainer = nc.scroll()
		if sc != null:
			sc.scroll_vertical = 700
		await _frames(22)
	_end("criacao")
	var w := Career.new_career("Matilha Fight Team", "", "BRA", "Curitiba", Color("#1D3557"), Color("#F1F0EC"), 900000.0, 2027)
	var t := w.user_team()
	t.logo_style = 2
	t.facilities = {"tatame": 2, "ringue": 2, "fisico": 1, "recup": 1, "video": 2, "nutri": 1, "midia": 1, "_spec_left": 0}
	t.spec = "wrestling"
	GameManager.start_career(w)
	_quiet(w)
	UIManager.switch_area("gym")
	await _settle()
	_begin("academia")
	await _frames(40)
	await _scroll(900, 70)
	await _frames(20)
	await _scroll(1800, 60)
	await _frames(25)
	_end("academia")
	UIManager.push("gym_logo")
	await _settle()
	var gl: BaseScreen = UIManager.current()
	_begin("logo")
	await _frames(20)
	for i in 6:
		gl.set("_icon", [0, 4, 7, 11, 13, 2][i])
		gl.set("_style", i % 6)
		gl.refresh()
		await _frames(20)
	_end("logo")
	UIManager.back()
	await _frames(4)
	var who: Fighter = null
	for b: Bout in w.bouts.values():
		if b.status == "marcada" and b.week - w.week >= 4 and b.week - w.week <= 8:
			var fa := w.fighter(b.a)
			if fa != null and fa.sex == "m":
				who = fa
				break
	if who != null:
		who.team_id = t.id
		who.contract = {"cut": 0.2, "fights": 4}
		var mates := 0
		for f: Fighter in w.fighters.values():
			if mates < 2 and f.team_id < 0 and f.is_pro() and f.division == who.division and f.bout_id < 0:
				f.team_id = t.id
				f.contract = {"cut": 0.2, "fights": 4}
				mates += 1
		var cp := Camp.ensure(w, who)
		cp["place"] = "dag"
		var opts := Camp.partner_options(w, who, w.fighter(Camp.bout_of(w, who).other(who.id)))
		if not opts.is_empty():
			cp["partner"] = (opts[0] as Fighter).id
		for i in 3:
			if Camp.in_window(w, who):
				Camp.week(w, who, t)
			w.week += 1
		_quiet(w)
		UIManager.switch_area("team")
		UIManager.push("fighter", {"id": who.id})
		await _settle()
		_begin("atleta")
		await _frames(45)
		await _scroll(700, 50)
		await _frames(20)
		_end("atleta")
		UIManager.back()
		UIManager.push("fighter", {"id": who.id, "tab": "treino"})
		await _settle()
		var sc2: ScrollContainer = UIManager.current().scroll()
		var y0 := 0
		for n in sc2.find_children("*", "Label", true, false):
			var l := n as Label
			if l.text.to_lower().begins_with("camp para a luta") and l.is_visible_in_tree():
				y0 = maxi(0, int(l.global_position.y - sc2.global_position.y + sc2.scroll_vertical) - 20)
				break
		sc2.scroll_vertical = y0
		await _frames(4)
		_begin("camp")
		await _frames(35)
		await _scroll(y0 + 900, 80)
		await _frames(20)
		_end("camp")
	else:
		print("sem luta para o camp")
	GameManager.delete_save()
	get_tree().quit()


func _run_ufc() -> void:
	GameManager.delete_save()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(8)
	UIManager.goto("new_career")
	await _settle()
	var nc: BaseScreen = UIManager.current()
	nc.set("_role", "presidente")
	nc.refresh()
	await _settle()
	_begin("ufc_criacao")
	await _frames(45)
	await _scroll(500, 45)
	await _frames(20)
	_end("ufc_criacao")
	var w := Org.new_career("UFC", "UFC", "USA", Color("#D20A0A"), Color("#111111"), Org.UFC_FUNDS[1], 2027, "Las Vegas", "UFC APEX", true)
	GameManager.start_career(w)
	_quiet(w)
	UIManager.goto("hub")
	await _settle()
	_begin("ufc_hub")
	await _frames(40)
	await _scroll(600, 50)
	await _frames(20)
	_end("ufc_hub")
	var ev: FightEvent = null
	for e: FightEvent in Org.upcoming_events(w):
		if e.week - w.week >= 4 and Org.event_bouts(w, e).size() < e.slots:
			ev = e
			break
	if ev == null:
		print("sem noite aberta")
		get_tree().quit()
		return
	Org.auto_fill(w, ev)
	UIManager.push("org_event", {"id": ev.id})
	await _settle()
	_begin("card_cheio")
	await _frames(35)
	await _scroll(700, 50)
	await _frames(20)
	_end("card_cheio")
	UIManager.back()
	var guard := 0
	while w.week < ev.week and guard < 12:
		guard += 1
		var n := Org.night_this_week(w)
		if n != null and n != ev:
			for bb: Bout in Org.pending_bouts(w):
				Career.simulate(w, bb)
			Org.close_event(w, n, Org.auto_bonuses(w, n))
		GameManager.advance_week()
	for inc: Dictionary in FightWeek.pending(w, ev):
		if String(inc["kind"]) == "lesao":
			FightWeek.cancel_injury(w, inc, true)
		else:
			FightWeek.cancel_weight(w, inc)
	_quiet(w)
	UIManager.goto("hub")
	UIManager.push("night", {"id": ev.id})
	await _settle()
	_begin("noite")
	await _frames(45)
	await _scroll(500, 40)
	await _frames(15)
	_end("noite")
	var lst := Org.event_bouts(w, ev)
	for bb: Bout in lst.slice(0, lst.size() - 1):
		Career.simulate(w, bb)
	var main_b: Bout = lst.back()
	UIManager.push("fight", {"bout": main_b.id, "spectator": true})
	var fs := UIManager.current()
	fs.set("_speed", 0)
	await _settle()
	_begin("principal")
	await _frames(420)
	_end("principal")
	var g := 0
	while String(fs.get("_state")) != "done" and g < 6000:
		g += 1
		if String(fs.get("_state")) == "corner":
			var foot: VBoxContainer = fs.footer()
			(foot.get_child(0) as Button).pressed.emit()
		fs.set("_clock", 99999.0)
		await get_tree().process_frame
	await _frames(10)
	_begin("principal_fim")
	await _frames(90)
	_end("principal_fim")
	UIManager.back()
	await _frames(4)
	Org.close_event(w, ev, Org.auto_bonuses(w, ev))
	UIManager.goto("hub")
	UIManager.switch_area("titles")
	await _settle()
	_begin("cinturoes")
	await _frames(40)
	await _scroll(800, 60)
	await _frames(15)
	_end("cinturoes")
	GameManager.delete_save()
	get_tree().quit()
