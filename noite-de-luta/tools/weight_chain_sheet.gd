extends "res://tools/athlete_action_sheet.gd"
## godot --resolution 720x480 -s res://tools/weight_chain_sheet.gd -- PASTA [2d]
## A mesma sequência de lances nas duas transmissões, sem posar o rig.
## O número é a fase da ação. Nos golpes, 1.0 coincide com o contato.
const ACTIONS := [
	["chute", [0.52,0.78,1.0,1.46], {"type":"golpe","k":"chute_alto","z":"head","hit":true,
		"anticipate":"legs","commitment":0.86,"quality":0.78,"impulse":0.77}],
	["entrada",[0.73],{"type":"clinch","pos":"clinch","grip":"cintura","control":1,"side":1}],
	["esgrima",[0.27,0.59],{"type":"clinch","pos":"clinch","grip":"esgrima","control":0,"tie":0.47,"ok":true}],
	["queda",[0.32,0.54,0.72,0.96],{"type":"queda","pos":"chao","td":"duas_pernas","ok":true,"top":0,"g":"guarda"}],
	["prender",[0.46],{"type":"disputa","pos":"chao","side":1,"attempt":"prender","partial":true,"hips":0.79,"top":0,"g":"guarda"}],
	["passa",[0.76],{"type":"passa","pos":"chao","top":0,"g":"lateral"}],
	["kimura",[0.84],{"type":"fin","pos":"chao","top":0,"g":"lateral","sub":"kimura","lock":true}],
	["ponte",[0.34],{"type":"aperta","pos":"chao","top":0,"g":"lateral","sub":"kimura","lock":true,"n":1,"of":3,
		"response":"ponte","tension":0.33,"leverage":-0.38}],
	["pressao",[0.54],{"type":"aperta","pos":"chao","top":0,"g":"lateral","sub":"kimura","lock":true,"n":2,"of":3,
		"response":"apertar","tension":0.67,"leverage":0.31}],
	["fuga",[0.56],{"type":"aperta","pos":"chao","top":0,"g":"lateral","sub":"kimura","lock":true,"n":3,"of":3,
		"response":"escapar","tension":1.0,"leverage":-0.64}],
	["defesa",[0.94],{"type":"escapa","pos":"chao","top":0,"g":"lateral","sub":"kimura"}],
]

var planar := false


func _step() -> void:
	if planar:
		_stage._process(DT)
		_frames += 1
	else:
		_advance()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or args[0].is_empty() or DirAccess.make_dir_recursive_absolute(args[0]) != OK:
		printerr("Indique a pasta das capturas.")
		quit(1)
		return
	_out = args[0]
	planar = args.has("2d")
	var w := GameWorld.new()
	w.rng.seed = 5
	seed(w.rng.seed)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	AppSettings.fight_quality = 2
	AppSettings.cinema = true
	AppSettings.music = false
	AppSettings.sound = false
	var a := FighterGenerator.make(w,"M77",74.0,28,false,"BRA")
	var b := FighterGenerator.make(w,"M77",74.0,29,false,"USA")
	a.base = "muay_thai"
	b.base = "wrestling"
	print(a.display_name()," × ",b.display_name()," · ", "2D" if planar else "3D")
	_stage.setup(w,a,b)
	_stage.archive_clip = true
	_stage.intro = false
	_stage.time_scale = AppSettings.FIGHT_MOTION[0]
	_stage.size = Vector2(root.size)
	if planar:
		root.add_child(_stage)
		_view.free()
	else:
		_view.setup(_stage)
		_view.size = Vector2(root.size)
		root.add_child(_view)
		_view.set_process(false)
		_view._hud.visible = false
	_stage.set_process(false)
	OS.low_processor_usage_mode = false
	await process_frame
	for i in 48:
		_step()
	var n := 0
	for action: Array in ACTIONS:
		var beat := {"r":1,"t":_frames*DT,"side":0,"pos":"solto","dist":1,"top":-1,"g":"","cage":false,"dmg":0.51}
		beat.merge(action[2],true)
		_stage.add_beat(beat)
		var mark := 0
		for i in 480:
			_step()
			if mark<action[1].size() and _stage._act.get("type","")==beat.type:
				var at := float(_stage.motion_cue().get("at",1.0)) if beat.type=="golpe" else 1.0
				if float(_stage._act.p)+0.0001>=float(action[1][mark])*at:
					n += 1
					await _shot("%02d-%s" % [n,action[0]])
					mark += 1
			if _stage.idle():
				break
		if mark!=action[1].size():
			push_error("Captura incompleta em " + String(action[0]))
			_errors += 1
		if beat.type not in ["fin","aperta"]:
			for i in 16:
				_step()
	print("Capturas ",n," · falhas ",_errors)
	quit(int(_errors != 0))
