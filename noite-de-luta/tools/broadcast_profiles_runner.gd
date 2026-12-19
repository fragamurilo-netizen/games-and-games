extends "res://tools/career_diary_runner.gd"
const Score := preload("res://scripts/ui/fight2d/broadcast_score.gd")
var captured := {}
var summary := []
var _run_key := ""
var only := ""

func _shot_live(fight: FightScreen, phase: String) -> void:
	var key := _run_key+"_"+phase
	if captured.has(key):
		return
	captured[key]=true
	fight.set_process(false)
	fight._stage.set_process(false)
	fight._stage.queue_redraw()
	await _frames(180 if phase == "tale" else 3)
	await RenderingServer.frame_post_draw
	var result := get_viewport().get_texture().get_image().save_png(out_dir.path_join(key+".png"))
	_check(result==OK,"native capture "+key)

func _fixture(role: String) -> GameWorld:
	var filename := "1.55.0-presidente-26sem.json.gz" if role=="presidente" else "2.1.0-empresario-26sem.json.gz"
	var bytes := FileAccess.get_file_as_bytes("res://tests/saves/"+filename)
	var decoded: Dictionary = load("res://scripts/autoload/game_manager.gd").decode(bytes.decompress_dynamic(-1,FileAccess.COMPRESSION_GZIP))
	var parsed = decoded.get("data")
	if not _check(parsed is Dictionary,"Legacy fixture decode "+filename):
		return null
	var w := GameWorld.from_dict(parsed)
	w.event_counters["_real"]=1
	w.rng.seed=234
	w.role=role
	w.user_team().is_ufc=role=="presidente"
	return w

func _run_fight(org: String, role: String, width: int, theme_name: String, slot: int) -> void:
	_run_key="%s_%s_%d_%s" % [org,role,width,theme_name]
	get_tree().root.size=Vector2i(width,844)
	AppSettings.appearance=theme_name
	AppSettings.real_ufc=true
	AppSettings.fight_view="2d"
	AppSettings.fight_speed=2
	AppSettings.reduce_motion=false
	var w := _fixture(role)
	if w == null:
		return
	Tutorial.skip(w)
	var event := _arena(w,"UFC 345",w.week)
	event.ppv=true
	if org != "ufc":
		event.tier=0
		event.name={"pfl":"PFL 5","one":"ONE 177","rizin":"RIZIN 50"}[org]
		event.kind={"pfl":"vfl","one":"zen","rizin":""}[org]
	var a := _sport(w,75)
	var b := _sport(w,74)
	a.nation="BRA"
	b.nation="JPN"
	a.team_id=w.user_team_id if role=="empresario" else -1
	var bout := Matchmaker.make_bout(w,event,a,b,false,false)
	GameManager.use_slot(slot)
	GameManager.start_career(w)
	RealWorld.activate(true)
	UIManager.goto("hub")
	await _frames(2)
	UIManager.push("fight",{"bout":bout.id,"spectator":role=="presidente"})
	await _frames(3)
	var fight := UIManager.current() as FightScreen
	if not _check(fight!=null,"production FightScreen "+_run_key):
		return
	fight.set_process(false)
	fight._stage.set_process(false)
	_check(Score.profile(fight._stage._look,fight._stage._ufc())==org,"organization routed "+org)
	_check(not fight._board_matchup.visible,"duplicate scoreboard collapsed only for branded 2D")
	AppSettings.fight_view="texto"
	fight._mount_view()
	_check(fight._board_matchup.visible and not fight._stage_holder.visible,"text mode restores complete scoreboard")
	AppSettings.fight_view="2d"
	fight._mount_view()
	_check(not fight._board_matchup.visible and fight._stage_holder.visible,"2D reopens without duplicate scoreboard")

	var before := JSON.stringify([bout.to_dict(),w.rng.state])
	for j in 40:
		fight._stage.broadcast_frame()
	_check(before==JSON.stringify([bout.to_dict(),w.rng.state]),"presentation does not mutate bout or RNG")
	var states := {}
	for step in 15000:
		fight.set_process(false)
		fight._stage.set_process(false)
		var stage := fight._stage
		var phase := String(stage.broadcast_frame().phase)
		states[phase]=true
		if phase == "presentation" and stage._tape_k()>0.98:
			await _shot_live(fight,"tale")
		elif phase == "live" and fight._clock > 18:
			await _shot_live(fight,"live")
			_check(String(stage.broadcast_frame().clock)==fight._clock_lbl.text,"clock matches production HUD")
			_check(stage.broadcast_frame().stats==stage._stat,"stats use observed real round state")
		elif phase == "replay":
			await _shot_live(fight,"replay")
		if fight._state=="round" or fight._state=="recap":
			stage._process(0.20)
			fight._process(0.20)
		elif fight._state=="corner":
			for n in 60:
				stage._process(0.1)
			await _shot_live(fight,"interval")
			if not await _tap_prefix("Começar o "):
				break
		elif fight._state=="done":
			for n in 70:
				stage._process(0.1)
			await _shot_live(fight,"result")
			break
		if step%120==0:
			await _frames(1)
	_check(fight._state=="done" and bout.status=="feita" and not bout.result.is_empty(),"real fight completed "+_run_key)
	_check(states.has("presentation") and states.has("live"),"intro and live reached "+_run_key)
	var result := {"run":_run_key,"states":states.keys(),"method":bout.result.get("method",""),"round":bout.result.get("round",0),"captures":captured.keys().filter(func(k):return k.begins_with(_run_key)),"state":fight._state}
	summary.append(result)
	print(JSON.stringify(result))
	GameManager.close_career()
	UIManager.goto("menu")
	await _frames(3)

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			only=arg.substr(7)
	if GameManager.any_save():
		push_error("Use empty disposable XDG_DATA_HOME")
		get_tree().quit(1)
		return
	var main: Node=load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(5)
	await UIManager.screens_ready()
	var slot:=1
	for org in Score.PROFILES:
		if only!="" and only!=org:
			continue
		for role in ["empresario","presidente"]:
			await _run_fight(org,role,320 if role=="empresario" else 390,"claro" if role=="empresario" else "escuro",slot)
			slot+=1
	_check(summary.size()>0,"At least one real fight exercised")
	var f:=FileAccess.open(out_dir.path_join("summary.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify({"checks":checks,"failures":fails,"runs":summary},"\t"))
	print("BROADCAST FLOWS: ",checks," checks / ",fails," failures")
	get_tree().quit(1 if fails else 0)
