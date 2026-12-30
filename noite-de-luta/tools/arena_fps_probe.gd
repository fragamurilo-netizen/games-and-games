extends SceneTree
## Godot 4.7.2 em GL Compatibility. Linux com /proc/self/status.
## godot --resolution 390x844 --disable-vsync --max-fps 0 --audio-driver Dummy --script res://tools/arena_fps_probe.gd -- 1
## Cada amostra contém microssegundos entre desenhos, RSS em KiB e chamadas de desenho.
## O passo de simulação é fixo para comparar exatamente as mesmas poses.
const SEED_VALUE := 237
const SCREEN := Vector2i(390,844)
const ACT := ["jab","direto","chute_corpo","jab","direto","chute_baixo"]
const ACTION_DT := 0.05
const WARMUP := 12
const REPEATS := 3
const FRAMES := 18
var stage: FightStage2D
var arena: FightView3D
var level := 0
var actors := []
var trace := []
var next := 0

func _initialize() -> void:
	_run.call_deferred()

func _mount() -> void:
	seed(SEED_VALUE)
	var w := GameWorld.new()
	w.rng.seed = SEED_VALUE
	var a := FighterGenerator.make(w,"M77",82,27,false,"BRA")
	var b := FighterGenerator.make(w,"M77",79,29,false,"USA")
	a.base = "boxe"
	b.base = "muay_thai"
	a.southpaw = false
	b.southpaw = false
	actors = [[a.id,a.display_name(),w.age_of(a),a.height_cm,a.reach_cm],[b.id,b.display_name(),w.age_of(b),b.height_cm,b.reach_cm]]
	stage = FightStage2D.new()
	stage.setup(w,a,b)
	stage._snd_rng.seed = SEED_VALUE
	stage.intro = false
	stage.time_scale = AppSettings.FIGHT_MOTION[1]
	stage.size = Vector2(SCREEN)
	arena = FightView3D.new()
	arena.setup(stage)
	arena.size = Vector2(SCREEN)
	root.add_child(arena)
	stage.set_process(false)
	arena.set_process(false)

func _advance(tick: int) -> void:
	if tick >= 4 and stage._queue.is_empty():
		var key: String = ACT[next%ACT.size()]
		var defense := "slip" if next%ACT.size()==3 else ""
		stage.add_beat({"type":"golpe","side":next%2,"pos":"solto","top":-1,"g":"","cage":false,"dist":1,
			"r":1,"t":12.3+next,"k":key,"z":FightEngine.STRIKES[key].zone,"hit":defense=="","def":defense,"dmg":0.31,"quality":0.76})
		next += 1
	stage._process(ACTION_DT)
	arena._process(ACTION_DT)

func _rss_kib() -> int:
	var f := FileAccess.open("/proc/self/status",FileAccess.READ)
	if f != null:
		var status := f.get_buffer(4096).get_string_from_utf8()
		for line in status.split("\n"):
			if line.begins_with("VmRSS:"):
				return line.get_slice(":",1).strip_edges().to_int()
	return -1

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or args[0] not in ["0","1","2","3"]:
		push_error("Informe o nível de qualidade de 0 a 3 depois de --")
		quit(2)
		return
	level = int(args[0])
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	OS.low_processor_usage_mode = false
	Engine.max_fps = 0
	AppSettings.pc_profile = AppSettings.GraphicsProfile.AUTO
	AppSettings.mobile_profile = AppSettings.GraphicsProfile.AUTO
	AppSettings.fight_quality = level
	AppSettings.world_real = false
	AppSettings.cinema = true
	AppSettings.reduce_motion = false
	AppSettings.real_music = false
	AppSettings.sound = false
	AppSettings.music = false
	_mount()
	await process_frame
	for i in WARMUP:
		_advance(i)
		await RenderingServer.frame_post_draw
		await process_frame
	var vp := arena._vp.size
	if arena._figs.size()!=2 or arena._quality.level!=level or arena._quality.adaptive or vp.x<100 or root.size!=SCREEN or _rss_kib()<1:
		push_error("Janela, cena, perfil ou VmRSS inválido: %s / %s / %d / %d" % [root.size,vp,arena._quality.level,_rss_kib()])
		quit(2)
		return
	# Inclui a atualização e a renderização em cada intervalo.
	_advance(WARMUP)
	await RenderingServer.frame_post_draw
	var then := Time.get_ticks_usec()
	var data := []
	var draws := Engine.get_frames_drawn()
	for i in REPEATS*FRAMES:
		await process_frame
		_advance(WARMUP+1+i)
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		var rss := _rss_kib()
		var calls := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		data.append([now-then,rss,calls])
		then = now
		var cue := stage.motion_cue()
		trace.append([cue.get("k",""),cue.get("side",-1),roundi(float(cue.get("p",0.0))*10000.0)])
	var stats := {"seed":SEED_VALUE,"actors":actors,"version":ProjectSettings.get_setting("application/config/version"),
		"os":OS.get_name(),"godot":Engine.get_version_info().string,"adapter":RenderingServer.get_video_adapter_name(),
		"renderer":RenderingServer.get_current_rendering_method(),"profile":level,"requested":AppSettings.fight_quality,
		"mobile":arena._quality.mobile,"window":[root.size.x,root.size.y],"internal":[vp.x,vp.y],"msaa":int(arena._vp.msaa_3d),
		"warmup":WARMUP+1,"block":FRAMES,"repeats":REPEATS,"timeline_dt":ACTION_DT,
		"trace":trace,"drawn":Engine.get_frames_drawn()-draws,"samples":data}
	print("ARENA ",JSON.stringify(stats))
	arena.queue_free()
	quit()
