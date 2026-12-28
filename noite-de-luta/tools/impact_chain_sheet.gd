extends "res://tools/athlete_action_sheet.gd"
## godot --resolution 736x488 --script res://tools/impact_chain_sheet.gd -- PASTA [2d] [solo]
## Lances prescritos para comparar o mesmo quadro em duas compilações.
## Marcas de golpe em segundos a partir do contato. As de queda usam o
## tempo da trajetória, independente de câmera lenta e de taxa de desenho.
const SERIES := [
	["defesa", [-0.058,0.055], {"k":"direto","hit":false,"def":"block","anticipate":"head","commitment":0.93}],
	["esquiva", [0.0,0.089], {"k":"gancho_tras","hit":false,"def":"roll","side":1}],
	["direto", [-0.071,0.0,0.083,0.174], {"k":"direto","impact_kind":"clean"}],
	["costela",[0.0,0.119], {"k":"gancho_figado","z":"body","side":1,"impact_kind":"clean"}],
	["base",[-0.135,0.0,0.157],{"k":"chute_baixo","z":"leg","impact_kind":"clean"}],
	["circular",[-0.172,0.0,0.115],{"k":"chute_alto","side":1,"impact_kind":"clean"}],
	["nocaute",[0.0],{"k":"gancho","dmg":1.4,"impact_kind":"clean"}],
]
var _planar := false
var _shot_num := 0


func _step() -> void:
	if _planar:
		_stage._process(DT)
		_frames += 1
	else:
		_advance()


func _mark(label: String) -> void:
	_shot_num += 1
	var point := "%02d-%s" % [_shot_num,label]
	for i in 2:
		await process_frame
		await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	if frame.save_jpg(_out.path_join(point+".jpg"),0.965)!=OK:
		_errors+=1
	print(point," · quadro ",_frames," · t ",snappedf(_stage._end_t,0.001))


func _floor_series() -> void:
	var beats := [
		["esgrima",[0.49],{"type":"clinch","grip":"cintura","control":0,"pos":"clinch","g":"","top":-1}],
		["queda",[0.34],{"type":"queda","td":"duas_pernas","ok":true}],
		["martelo",[0.24,0.42,0.68],{"type":"gnp","gk":"martelo","hit":true,"z":"head","frame":0.67}],
		["defesa",[0.42,0.68],{"type":"gnp","gk":"soco","hit":false,"z":"head","frame":0.91}],
		["cotovelo",[0.42,0.68],{"type":"gnp","gk":"cotovelada","hit":true,"z":"body","frame":0.82}]
	]
	for part: Array in beats:
		var hit := {"r":1,"t":_frames*DT,"side":0,"dist":1,"pos":"chao","top":0,"g":"guarda",
			"cage":false,"dmg":0.51,"quality":0.88,"posture":0.78,"pin":0.20}
		hit.merge(part[2],true)
		var saved := hit.duplicate(true)
		_stage.add_beat(hit)
		var count := 0
		for tick in 180:
			_step()
			if _stage._act.get("type","")==hit.type and count<part[1].size():
				if float(_stage._act.p)>=part[1][count]-0.00001:
					await _mark(part[0])
					count+=1
			if tick>4 and _stage.idle():
				break
		if count!=part[1].size() or hit!=saved:
			_errors+=1
			print("Lance incompleto ou alterado ",part[0])


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or args[0].is_empty() or DirAccess.make_dir_recursive_absolute(args[0])!=OK:
		printerr("Indique a pasta das capturas.")
		quit(1)
		return
	_out = args[0]
	_planar = args.has("2d")
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	OS.low_processor_usage_mode = false
	AppSettings.fight_quality = 1
	AppSettings.cinema = true
	AppSettings.music = false
	AppSettings.sound = false
	var world := GameWorld.new()
	world.rng.seed = 5
	seed(world.rng.seed)
	var a := FighterGenerator.make(world,"M77",74.0,28,false,"BRA")
	var b := FighterGenerator.make(world,"M77",74.0,29,false,"USA")
	a.base = "muay_thai"
	b.base = "boxe"
	print(a.display_name()," × ",b.display_name()," · ","2D" if _planar else "3D")
	_stage.setup(world,a,b)
	_stage.archive_clip = true
	_stage.intro = false
	_stage.time_scale = 1.0
	_stage.size = Vector2(root.size)
	if _planar:
		root.add_child(_stage)
		_view._venue.free()
		_view.free()
	else:
		_view.setup(_stage)
		_view.size = Vector2(root.size)
		root.add_child(_view)
		_view.set_process(false)
		_view._hud.visible = false
	_stage.set_process(false)
	await process_frame
	var rng := world.rng.state
	for i in 48:
		_step()
	if args.has("solo"):
		await _floor_series()
		if world.rng.state!=rng or _stage.st.pos!="chao" or _stage.st.top!=0 or _shot_num!=9:
			_errors+=1
		print("Capturas ",_shot_num," · posição ",_stage.st.pos," · controle ",_stage.st.top," · falhas ",_errors)
		quit(int(_errors!=0))
		return
	for part: Array in SERIES:
		var event := {"type":"golpe","r":1,"t":_frames*DT,"side":0,"pos":"solto","dist":1,
			"top":-1,"g":"","cage":false,"z":"head","hit":true,"dmg":0.6,"quality":0.88,
			"impulse":0.86,"recoil":0.45,"imbalance":0.68,"winded":[0.21,0.39],"sting":[0.16,0.27]}
		event.merge(part[2],true)
		if not event.hit:
			event.dmg = 0.0
		assert(FightStage2D.CONTACT.has(event.k))
		var copy := event.duplicate(true)
		_stage.add_beat(event)
		if part[0]=="nocaute":
			_stage.add_beat({"type":"fim","side":0,"m":"KO","ko":"desaba","r":1,"t":event.t,
				"pos":"solto","dist":1,"top":-1,"g":"","cage":false})
		var count := 0
		for tick in 210:
			_step()
			var cue := _stage.motion_cue()
			if count<part[1].size() and cue.get("type","")=="golpe":
				if float(cue.p)-float(cue.at)>=float(part[1][count])/float(cue.seconds)-0.0001:
					await _mark(part[0])
					count+=1
			if _stage.idle() or _stage._ended:
				break
		if count!=part[1].size() or event!=copy:
			_errors+=1
			print("Lance incompleto ou alterado ",part[0])
		if part[0]!="nocaute":
			if part[0] in ["defesa","direto","base","circular"]:
				await _mark("retorno")
			for i in 13:
				_step()
	for target: float in [0.125,0.27,0.46,0.73,1.12]:
		for tick in 150:
			_step()
			if _stage._ended and _stage._end_t>=target:
				await _mark("queda")
				break
	if world.rng.state!=rng or not _stage._ended or _stage._method!="KO" or _stage._winner!=0 or _shot_num!=26:
		_errors+=1
	print("Capturas ",_shot_num," · resultado ",_stage._method," · vencedor ",_stage._winner," · falhas ",_errors)
	quit(int(_errors!=0))
