extends "res://tools/round_tv_runner.gd"
## Executa a mesma troca entre dois personagens da carreira em casas diferentes.
## godot --resolution 960x540 -s res://tools/design_shots.gd -- --runner=tv_houses_runner --out=/tmp/tv
const HOUSES := [
	["lgc","LGC 345",2,"","Rio de Janeiro","BRA"],
	["vfl","VFL 18",0,"vfl","Nova York","USA"],
	["zen","ZEN 166",0,"zen","Tóquio","JPN"],
	["recife","Amazônia Fight 7",0,"","Manaus","BRA"],
	["continental","Imperium FC 36",1,"","São Paulo","BRA"],
	["peneira","Contender Series 19",0,"dwcs","Las Vegas","USA"]
]


func _run() -> void:
	var root := get_tree().root
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	AppSettings.real_ufc = false
	AppSettings.sound = false
	AppSettings.reduce_motion = false
	AppSettings.fight_quality = 1
	var w := _world(629)
	var bout := w.bout(1)
	var engine := Career.engine_for(w, bout, true)
	engine.run_all()
	var before := w.rng.state
	var fighters := [w.fighter(bout.a),w.fighter(bout.b)]
	var event := w.event(10)
	var args := OS.get_cmdline_user_args()
	var spatial := args.has("--spatial")
	for house: Array in HOUSES:
		if args.has("--short") and house[0] not in ["lgc","zen","recife"]:
			continue
		event.name = house[1]
		event.tier = house[2]
		event.kind = house[3]
		event.city = house[4]
		event.nation = house[5]
		var stage := FightStage2D.new()
		stage.setup(w,fighters[0],fighters[1])
		stage.set_event(w,event)
		stage.bout_info.merge({"event":event.name,"div":Matchmaker.division_name(bout.division),"slot":Card.slot_name(Card.slot(w,event,bout))})
		stage.set_scorebug({"a":fighters[0].short_name().to_upper(),"b":fighters[1].short_name().to_upper(),"rounds":bout.rounds})
		stage.intro = false
		stage.walkout = false
		stage.custom_minimum_size = Vector2.ZERO
		var display: Control = stage
		if spatial:
			var view := FightView3D.new()
			view.setup(stage,stage._org,stage.logo)
			display = view
		root.add_child(display)
		display.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		stage.set_process(false)
		for i in 6:
			stage._process(1.0/30.0)
		if not spatial and house[0] in ["lgc","zen","recife"]:
			for progress in [0.12,0.68]:
				stage._act = {"intro":true,"p":progress,"side":-1}
				stage.queue_redraw()
				await _shot(house[0]+("-tarja" if progress < 0.2 else "-ficha"))
			stage._act = {}
		stage.set_clock(1, "4:53")
		await _shot(house[0]+"-01")
		var nr := 0
		for beat: Dictionary in engine.beats:
			if int(beat.r) > 1 or float(beat.t) > 120.0:
				break
			stage.add_beat(beat.duplicate(true))
			nr += 1
		stage.skip()
		stage.set_clock(1, "3:00")
		# O salto do teste atravessa a janela anterior de precisão. Ela
		# já teria expirado nos 45 segundos de jogo entre 3:45 e 3:00.
		stage._stab = {}
		for i in 25:
			stage._process(1.0/30.0)
		print("CASA ",house[0]," ",stage._look.name," estilo ",stage._broadcast.style," lances ",nr," ",stage._stat)
		await _shot(house[0]+"-02")
		if house[0] in ["zen","lgc","recife"] and (not spatial or house[0]=="zen"):
			stage.archive_clip = true
			stage.queue_redraw()
			await _shot(house[0]+"-03")
			stage.set_theater(true)
			await _shot(house[0]+"-04")
		display.free()
		await _frames(2)
	_check(before == w.rng.state,"RNG alterado pela transmissão")
	print("FALHAS ",_fail)
	get_tree().quit(int(_fail > 0))
