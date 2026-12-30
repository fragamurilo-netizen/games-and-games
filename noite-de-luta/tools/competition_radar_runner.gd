extends Node
## godot --headless -s res://tools/design_shots.gd -- --runner=competition_radar_runner --test
## Para capturas omita --headless e --test. Aceita --presidente e --out=…
const Watch := preload("res://scripts/systems/competition_watch.gd")
var out_dir := "user://radar"
var errors := 0


func _ready() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		errors += 1
		push_error(label)
	else:
		print("OK ", label)


func _alerts(w: GameWorld) -> Array:
	return w.inbox.filter(func(m: Dictionary) -> bool: return m.act == "radar")


func _test(w: GameWorld) -> void:
	var series := ""
	var ev: FightEvent
	for e: FightEvent in w.events.values():
		if e.done or Card.bouts(w,e).is_empty() or (ev != null and ev.week <= e.week):
			continue
		var id := Promotions.identity(w,e)
		var s := Promotions.series_route(id)
		if Watch.key(id) == Watch.key(Promotions.ident_of_name(w,s+" 1")):
			ev = e
			series = s
	_check(ev != null, "Competição no calendário")
	if not ev:
		return
	print("LIGA ",series, " ",w.week," -> ",ev.week)
	var state := w.rng.state
	var before := JSON.stringify(w.site)
	var scope := Watch.pool(w,series,Promotions.identity(w,ev))
	_check(w.rng.state == state and before == JSON.stringify(w.site), "Consulta não grava nem avança o RNG")
	var bout: Bout = Card.bouts(w,ev).front()
	var f := w.fighter(bout.a)
	_check(scope.list.has(f), "Atleta da luta consta na lista")
	Watch.configure(w,series,"cards",f.division)
	Watch.toggle_target(w,series,f)
	var saved := GameWorld.from_dict(JSON.parse_string(JSON.stringify(w.to_dict())))
	_check(Watch.targets(saved,series).has(str(f.id)) and Watch.settings(saved,series).div == f.division, "Liga e alvo salvos em JSON")
	Watch.toggle_target(saved,series,saved.fighter(f.id))
	Watch.configure(saved,series,"off")
	_check(Watch.watches(saved).is_empty() and not Watch.watches(w).is_empty(), "Remoção e isolamento por carreira")
	var steps := clampi(ev.week - w.week + 1,1,6)
	for i in steps:
		Career.advance_week(w,true)
	var messages := _alerts(w)
	_check(not messages.is_empty(), "Correio recebeu resultado ou chamada após %d semana(s)" % steps)
	for m: Dictionary in messages:
		_check(not m.pend and m.arg.series == series, "Aviso sem pendência para "+series)
		print(m.x)
	Watch.week(w)
	_check(messages.size() == _alerts(w).size(), "Sem repetição na mesma semana")
	var president := Org.new_career("Liga Atlântica", "LAT", "BRA", Color.RED, Color.WHITE, 2000000.,2027,"Recife")
	var t := president.user_team()
	var bal := t.balance
	for fighter: Fighter in president.fighters.values():
		if Scouting.block_reason(president,fighter) != "":
			continue
		var cost := Scouting.cost_for(president,fighter)
		var known := fighter.known
		var n := Scouting.weeks_for(president,fighter)
		_check(Scouting.assign(president,fighter) == "" and Scouting.assign(president,fighter) != "", "Uma missão por alvo")
		_check(is_equal_approx(bal-cost,t.balance), "Viagem cobrada uma vez")
		for i in n:
			Career.advance_week(president,true)
		_check(fighter.known > known and Scouting.job_of(president,fighter).is_empty(), "Relatório recebido e conhecimento ampliado")
		return
	_check(false,"Presidência sem atleta para observar")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var president := args.has("--presidente")
	AppSettings.load_settings()
	AppSettings.intro = false
	AppSettings.reduce_motion = true
	AppSettings.music = false
	AppSettings.sound = false
	AppSettings.portrait_style = "realista"
	var w := Org.new_career("Liga Atlântica","LAT","BRA",Color.RED,Color.WHITE,2000000.,2027,"Recife") if president else Career.new_career("Equipe Nova Era","","BRA","Recife",Color.RED,Color.WHITE,400000.,2027)
	if args.has("--test"):
		_test(w)
	else:
		await _shots(w)
	print("Radar: ",errors," falhas")
	get_tree().quit(1 if errors else 0)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(label: String) -> void:
	await _frames(5)
	for i in 400:
		if Portraits.pending() == 0:
			break
		await get_tree().process_frame
	await _frames(5)
	await RenderingServer.frame_post_draw
	var sc := UIManager.current()
	print("Tela ",label," ",sc.content().size," / ",sc.size)
	_check(sc.content().size.x <= sc.size.x+1.0, "Largura")
	var image := get_tree().root.get_texture().get_image()
	_check(image.save_png(out_dir.path_join(label+".png")) == OK, "Captura "+label)


func _shots(w: GameWorld) -> void:
	get_tree().root.add_child(load("res://scenes/main.tscn").instantiate())
	await _frames(7)
	w.tut.merge({"on":false,"skipped":true,"tips_on":false},true)
	w.pops.clear()
	GameManager.start_career(w)
	UIManager.goto("hub")
	await _frames(5)
	var ident := Promotions.ident_of_name(w,w.league_short()+" 1")
	var series := Promotions.series_route(ident)
	var scope := Watch.pool(w,series,ident)
	_check(not scope.list.is_empty(), "Lista com atletas")
	Watch.configure(w,series,"belts")
	for f: Fighter in scope.list:
		var champ := Watch.champion(w,ident,f.division)
		if champ and f != champ and not f.retired and (w.is_president() or Watch.Market.proposal_reason(w,f) == ""):
			Watch.toggle_target(w,series,f)
			break
	UIManager.push("competicao",{"series":series,"tab":"radar"})
	await _frames(8)
	var screen := UIManager.current()
	var radar := screen.find_child("Radar",true,false) as VBoxContainer
	_check(radar != null,"Aba em "+series)
	if not radar:
		return
	var start := screen.scroll().scroll_vertical + radar.get_global_rect().position.y - screen.scroll().get_global_rect().position.y
	screen.scroll().scroll_vertical = maxi(0,int(start)-74)
	var label := "presidente" if w.is_president() else "empresario"
	await _shot("01-"+label)
	screen.scroll().scroll_vertical = maxi(0,int(start)+410)
	await _shot("02-"+label)
