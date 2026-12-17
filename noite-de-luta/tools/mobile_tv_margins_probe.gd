extends SceneTree
## Mede cabeça, tronco, mãos e pés no visor 2D, não pixels nem FPS.
var result := []
var failures := 0
var smallest := 1.0e9
const SIZES := [Vector2(360,272),Vector2(396,340),Vector2(390,844),Vector2(844,390)]


func _initialize() -> void:
	call_deferred("_run")


func sample(stage: FightStage2D, frame: Vector2, kind: String, seat: int, col: String) -> void:
	stage.size = frame
	stage._camera(0.0,true)
	stage._frame_setup()
	var active := kind.begins_with("replay")
	var fit := Vector3(stage._vo.x, stage._vo.y, stage._vzd)
	stage._frame_setup()
	if fit != Vector3(stage._vo.x, stage._vo.y, stage._vzd):
		failures += 1
	var window := Rect2(Vector2.ZERO,frame)
	if active:
		window.position.y += frame.y*0.07
		window.size.y -= frame.y*0.14
	elif kind == "live":
		var cells := stage._broadcast.layout(frame.x,frame.y,true)
		var min_y := frame.y
		for cell: Rect2 in cells.values():
			min_y = minf(min_y,cell.position.y)
		window.size.y = min_y
	var heads := []
	var toes := []
	for i in 2:
		if seat >= 0 and i != seat:
			continue
		var rig: Rig2D = stage.rigs[i]
		var ox := stage._origin_x()
		var lens := stage._project_athlete(rig,ox)
		var j := rig.joints(lens.x,lens.y,lens.z)
		rig.project_feet(j,lens.x,lens.z,Vector3(stage._cam,stage._lens_height,stage._lens_distance))
		var face: Vector2 = stage._vo + Vector2(j.head) * stage._vzd
		var radius: float = 0.54 * float(j.U) * stage._vzd
		heads.append([face.x,face.y,radius])
		if active:
			_assert_margin(window, face, radius, kind + " cabeça")
		for k in ["nl_toe","fl_toe"]:
			var p: Vector2 = stage._vo + Vector2(j[k]) * stage._vzd
			toes.append([p.x,p.y])
			if active:
				_assert_margin(window, p, radius * 0.2, kind + " pé")
	result.append({"mode":kind,"format":col,"size":[frame.x,frame.y],"window":[window.position.y,window.end.y],
		"heads":heads,"toes":toes,"z":stage._vzd})


func _assert_margin(window: Rect2, p: Vector2, radius: float, who: String) -> void:
	var m := minf(minf(p.x - window.position.x, window.end.x - p.x), minf(p.y - window.position.y, window.end.y - p.y)) - radius
	smallest = minf(smallest, m)
	if m < 5.9:
		failures += 1
		print("CORTE: ", who, " margem ", m, ", visor ", window)


func _run() -> void:
	var w := GameWorld.new()
	w.rng.seed = 33283
	var prior := AppSettings.reduce_motion
	AppSettings.reduce_motion = false
	for sc in 3:
		var stage := FightStage2D.new()
		var a := FighterGenerator.make(w,"M120" if sc % 2 == 0 else "F66",72.0)
		var b := FighterGenerator.make(w,"F52" if sc % 2 == 0 else "M84",71.0)
		stage.setup(w,a,b)
		stage.walkout = false
		stage.production = 0
		stage.custom_minimum_size = Vector2.ZERO
		root.add_child(stage)
		stage.set_process(false)
		stage.set_scorebug({"a":"MENDES ALBUQUERQUE","b":"SILVA PINHEIRO","title":"CINTURÃO DA TEMPORADA","r":2,"clock":"0:09","rounds":3})
		var format := [1,2,3][sc] as int
		stage._broadcast.style = format
		for fixture in ["intro","live","replayA","replayB","interval"]:
			stage._focus = -1
			stage._between = false
			stage._act = {}
			stage.replay = {}
			stage._plan = 2
			stage._rt = 60.0
			for i in 2:
				var r: Rig2D = stage.rigs[i]
				r.px = (-1.0 if i == 0 else 1.0) * (4.5 + float(sc)*0.61)
				r.dir = 1.0 if i == 0 else -1.0
				r.pose = r.stance()
				r.pose.orbit = (float(sc)*0.44 + 0.38) * (1.0 if i == 0 else -0.75)
				r.reset_feet()
			stage._focus = 0 if fixture == "interval" else -1
			if fixture == "intro":
				stage._act = {"type":"round","intro":true,"p":0.31}
			if fixture == "interval":
				stage._between = true
				stage._bt = 8.5
			if fixture.begins_with("replay"):
				stage._focus = 1 if fixture == "replayB" else -1
				stage.replay = {"take":1 if fixture == "replayB" else 0,"t":0.35}
			for frame: Vector2 in SIZES:
				sample(stage,frame,fixture,0 if fixture == "intro" or fixture == "interval" else -1,str(format))
		stage.free()
	AppSettings.reduce_motion = prior
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--json="):
			var file := FileAccess.open(arg.trim_prefix("--json="),FileAccess.WRITE)
			if file: file.store_string(JSON.stringify(result,"  "))
	print("Composição 2D: ",result.size()," quadros, 24 reprises; margem menor ", snappedf(smallest, 0.001), "; falhas ", failures)
	quit(1 if failures else 0)
