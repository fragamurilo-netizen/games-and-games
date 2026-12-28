extends SceneTree
## godot --resolution 864x580 --script res://tools/athlete_action_sheet.gd -- PASTA [F57] [SEMENTE]
## A câmera, a luz e os personagens são os da transmissão. Pausar na fase
## de contato evita escolher o golpe a olho ou remontá-lo como pose estática.

const DT := 1.0 / 60.0
const SEQUENCE := [
	{"type":"golpe","k":"direto","z":"head","hit":true},
	{"type":"golpe","k":"chute_alto","z":"head","hit":true,"side":1},
	{"type":"clinch","pos":"clinch","grip":"grade","control":0,"cage":true},
	{"type":"queda","pos":"chao","td":"duas_pernas","ok":true,"top":0,"g":"guarda","cage":true},
	{"type":"passa","pos":"chao","top":0,"g":"meia"},
]
var _out: String
var _stage := FightStage2D.new()
var _view := FightView3D.new()
var _frames := 0
var _errors := 0

func _initialize() -> void:
	_run.call_deferred()


func _advance() -> void:
	_stage._process(DT)
	_view._process(DT)
	_frames += 1


func _shot(label: String) -> void:
	# Alinha o SubViewport e a textura composta sem avançar a simulação.
	for i in 2:
		await process_frame
		await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image.get_pixel(0,0) == image.get_pixel(image.get_width()/2,image.get_height()/2) and image.get_pixel(0,0) == image.get_pixel(10,image.get_height() - 10):
		push_error("Imagem uniforme em " + label)
		_errors += 1
	if image.save_png(_out.path_join(label + ".png")) != OK:
		_errors += 1
	print(label, " · quadro ",_frames)


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or args[0].is_empty():
		printerr("Indique a pasta das capturas, a divisão e a semente opcional.")
		quit(1)
		return
	_out = args[0]
	if DirAccess.make_dir_recursive_absolute(_out) != OK:
		printerr("Não foi possível criar a pasta ", _out)
		quit(1)
		return
	var div := args[1] if args.size() > 1 else "M77"
	var w := GameWorld.new()
	w.rng.seed = int(args[2]) if args.size() > 2 else 5
	seed(w.rng.seed)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	AppSettings.fight_quality = 2
	AppSettings.cinema = true
	AppSettings.music = false
	AppSettings.sound = false
	var a := FighterGenerator.make(w,div,74.0,28,false,"BRA")
	var b := FighterGenerator.make(w,div,74.0,29,false,"USA")
	assert(w.age_of(a) >= 18 and w.age_of(b) >= 18)
	print(a.display_name(), " × ",b.display_name())
	_stage.setup(w,a,b)
	_stage.archive_clip = true
	_stage.intro = false
	_stage.time_scale = AppSettings.FIGHT_MOTION[0]
	_stage.size = Vector2(root.size)
	_view.setup(_stage)
	_view.size = Vector2(root.size)
	root.add_child(_view)
	_stage.set_process(false)
	_view.set_process(false)
	_view._hud.visible = false
	OS.low_processor_usage_mode = false
	await process_frame
	for i in 48:
		_advance()
	await _shot("guarda")
	for part: Dictionary in SEQUENCE:
		var event := {"r":1,"t":_frames*DT,"side":0,"pos":"solto","dist":1,"top":-1,"g":"","cage":false,"dmg":0.61}
		event.merge(part,true)
		_stage.add_beat(event)
		var saved := false
		for i in 480:
			_advance()
			var cue := _stage.motion_cue()
			if not saved and _stage._act.get("type") == event.type:
				if event.type == "golpe":
					if cue.get("type") == "golpe" and is_equal_approx(float(cue.p),float(cue.at)):
						await _shot(event.k)
						saved = true
				elif float(_stage._act.get("p",0.)) >= (.56 if event.type == "queda" else .86):
					await _shot(event.type)
					saved = true
			if _stage.idle():
				break
		if not saved:
			push_error("Sem captura em " + str(event))
			_errors += 1
		for i in 25:
			_advance()
	await _shot("solo")
	quit(int(_errors != 0))
