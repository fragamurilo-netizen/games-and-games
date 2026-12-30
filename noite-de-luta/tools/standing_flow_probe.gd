extends "res://tools/athlete_action_sheet.gd"
## godot --headless -s res://tools/standing_flow_probe.gd -- [2d] [verbose]
## Com vídeo, --resolution 720x480 e --gallery=PASTA após -- guardam os mesmos instantes.
const Mat := preload("res://scripts/ui/fight2d/mat_motion_2d.gd")
const Capture := preload("res://scripts/ui/fight2d/capture_layer.gd")
const TAPE := [
	[0,"medir","head",""],[0,"jab","head","block"],[0,"direto","head",""],[0,"gancho","head","slip"],
	[1,"chute_baixo","leg","check"],[1,"medir","head",""],[1,"chute_corpo","body",""],
	[0,"jab_passo","head","parry"],[0,"direto_corpo","body","cover"],[1,"jab","head",""],
	[0,"chute_alto","head","block"],[0,"chute_baixo","leg",""],[1,"chute_frontal","body",""],
	[1,"jab","head","roll"],[1,"direto","head",""],[1,"chute_alto","head",""],
]
const KEYS := ["head","hip","na_wr","fa_wr","nl_kn","fl_kn","nl_toe","fl_toe"]
var _flat := false
var _prior := [{},{}]
var _verbose := false
var _marks := []
var _stats := {}
var _shots := []
var _written := 0
var _mismatches := 0
var _hits := 0
var _last_at := -1.0
var _jab := 0.0
var _hook := 0.0
var _block := 0.0
var _floor := 0.0


func _measure() -> void:
	var cue := _stage.motion_cue()
	var poses := []
	if _flat:
		for i in 2:
			poses.append(Mat.pose(_stage.rigs[i],_stage.rigs[1-i],Vector3(0,0,100),i,cue,_stage._time))
		Mat.contact(_stage.rigs,poses,cue)
	if not _stage._hist.is_empty():
		var sample: Dictionary = _stage._hist[-1]
		if sample.at != _last_at:
			_last_at = sample.at
			_written += 1
			if not _flat and not is_same(sample.get("capture",[]),_stage.capture_tape):
				_mismatches += 1
			if sample.motion.get("type")=="golpe" and is_equal_approx(float(sample.motion.p),float(sample.motion.at)):
				_hits += 1
	var k := String(cue.get("k",""))
	if k=="": k = cue.get("type","")
	if cue.get("type")=="golpe" and is_equal_approx(float(cue.p),float(cue.at)):
		_marks.append(_frames)
	for i in 2:
		var r: Rig2D = _stage.rigs[i]
		var prev: Dictionary = _prior[i]
		var pos := {}
		var u := r.height_k
		if _flat:
			var j: Dictionary = poses[i]
			for part: String in KEYS:
				pos[part] = Vector3(j[part].x,-j[part].y,0.0)/float(j.U)
		else:
			var fig: Dictionary = _view._figs[i]
			var body := (fig.body as Human3D).skel
			pos.head = fig.frame_head/u
			pos.hip = fig.frame_hip/u
			for side: String in ["n","f"]:
				var n := 0 if (side=="n") == (r.dir>0) else 1
				pos[side+"a_wr"] = body.get_bone_pose_position(Human3D.B_HAND+n)/u
				pos[side+"l_toe"] = body.get_bone_pose_position(Human3D.B_BALL+n)/u
				pos[side+"l_kn"] = body.get_bone_pose_position(Body3D.side_bone(n,Body3D.P_SHIN))/u
		if not prev.is_empty():
			for part: String in KEYS:
				var speed: Vector3 = pos[part]-prev[part]
				pos[part+"_v"] = speed
				if i == cue.get("side",-1):
					var p := float(cue.get("p",0.0))
					if part.ends_with("wr") and k=="jab" and p<0.05:
						_jab = maxf(_jab,speed.length())
					if part.ends_with("wr") and k=="gancho" and p>0.76:
						_hook = maxf(_hook,speed.length())
					if part.ends_with("toe") and k=="chute_alto" and not cue.hit and p>float(cue.at) and p<0.7:
						_block = maxf(_block,speed.length())
					if part.ends_with("toe") and k in ["chute_alto","chute_baixo","chute_corpo"] and p<0.32:
						_floor = maxf(_floor,-float(pos[part].y))
				var acceleration := speed.distance_to(prev.get(part+"_v",speed))
				var name := part.get_slice("_",1) if part.length()>4 else part
				var stats: Vector4 = _stats.get(name,Vector4.ZERO)
				_stats[name] = Vector4(maxf(stats.x,speed.length()),maxf(stats.y,acceleration),stats.z+acceleration,stats.w+1.0)
				if _verbose:
					print("%d %d %s %s %.3f %.4f %.4f %s" % [_frames,i,part,k if k else "-",cue.get("p",0.0),speed.length(),acceleration,pos[part]])
		_prior[i] = pos


## Exercita a tomada real. O instante final de uma emenda deve mostrar
## o próximo lance, inclusive quando a transmissão cruza a linha da ação.
func _replay_check() -> void:
	var changes := 0
	var transitions := 0
	var hist: Array = _stage._hist
	for i in range(1,hist.size()):
		var a: Dictionary = hist[i-1]
		var b: Dictionary = hist[i]
		if a.motion.get("k","")!=b.motion.get("k",""):
			for mirror in [false,true]:
				_stage._apply_frame(a,b,1.0,mirror)
				if _stage._motion_replay.get("k","")!=b.motion.get("k",""):
					_errors += 1
			changes += 1
		if _flat or a.capture.size()!=2 or b.capture.size()!=2:
			continue
		for side in 2:
			var start: Array = a.capture[side]
			var end: Array = b.capture[side]
			if start[0].is_empty() or end[0].is_empty():
				continue
			var before: PackedVector3Array = start[0][3]
			var after: PackedVector3Array = end[0][3]
			if before.is_empty() and after.is_empty():
				continue
			var mid: PackedVector3Array = Capture.between(start,end,0.5)[0][3]
			for j in [3,4]:
				var from := Vector3.ZERO if before.is_empty() else before[j]
				var to := Vector3.ZERO if after.is_empty() else after[j]
				if mid.size()!=5 or not mid[j].is_equal_approx(from.lerp(to,0.5)):
					_errors += 1
			transitions += 1
	print("Reprise · trocas de golpe nos dois ângulos %d · interpolações de guarda 3D %d" % [changes,transitions])
	if changes<2 or (not _flat and transitions==0):
		_errors += 1


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_flat = "2d" in args
	_verbose = "verbose" in args
	for arg in args:
		if arg.begins_with("--gallery="):
			_out = arg.trim_prefix("--gallery=")
			DirAccess.make_dir_recursive_absolute(_out)
			root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
			OS.low_processor_usage_mode = false
			_shots = [158,166,168,169,170,171,172,477,478,479,480,481,482] if _flat else [466,467,468,469,470,527,528,529,530,531,532,533,534]
	var w := GameWorld.new()
	w.rng.seed = 5
	seed(w.rng.seed)
	AppSettings.fight_quality = 1
	AppSettings.sound = false
	AppSettings.music = false
	AppSettings.cinema = true
	var a := FighterGenerator.make(w,"M77",74.0,28,false,"BRA")
	var b := FighterGenerator.make(w,"M77",74.0,29,false,"USA")
	a.base = "muay_thai"
	b.base = "boxe"
	_stage.setup(w,a,b)
	_stage.archive_clip = false
	_stage.intro = false
	_stage.time_scale = 1.0
	_stage.size = Vector2(720,480)
	if _flat:
		root.add_child(_stage)
		_view._venue.free()
		_view.free()
	else:
		_view.setup(_stage)
		_view.size = Vector2(720,480)
		root.add_child(_view)
		_view.set_process(false)
	_stage.set_process(false)
	await process_frame
	var rng := w.rng.state
	for n in range(-1,TAPE.size()):
		if n>=0:
			var e: Array = TAPE[n]
			var b1 := {"type":"golpe","r":1,"t":_stage._time,"side":e[0],"pos":"solto","dist":1,
				"top":-1,"g":"","cage":false,"z":e[2],"hit":e[3]=="","def":e[3],"k":e[1],
				"dmg":0.36 if e[3]=="" else 0.0,"quality":0.76}
			if e[1]=="medir":
				b1 = {"side":e[0],"type":"finta","pos":"solto","measure":true,"r":1,"t":_stage._time,
					"top":-1,"g":"","cage":false,"z":"head","dist":1,"ok":true,
					"mover":e[0],"lane":1,"space":0.27,"move":"circular","angle":0.34}
			_stage.add_beat(b1)
			if n in [1,2,7,13,14]:
				continue
		var rest := 0
		for tick in 280:
			_stage._process(DT)
			if not _flat:
				_view._process(DT)
			_frames+=1
			_measure()
			if _frames in _shots:
				await _shot(("2d-" if _flat else "3d-")+str(_frames))
			if _stage.idle():
				rest += 1
				if rest >= (54 if n==-1 else 18):
					break
	_replay_check()
	print("Histórico %d · contatos preservados %d/%d · poses atrasadas %d" % [_written,_hits,_marks.size(),_mismatches])
	print("Contatos ",_marks)
	for key: String in _stats:
		var v: Vector4 = _stats[key]
		print("%s pico=%.4f variação=%.4f média=%.5f" % [key,v.x,v.y,v.z/v.w])
	if _mismatches or _hits!=_marks.size() or _written<150:
		_errors += 1
	if w.rng.state != rng or _marks.size()!=14:
		_errors += 1
	print("Por quadro · início do jab %.4f · volta do gancho %.4f · saída do chute defendido %.4f · abaixo da lona %.4f U" % [_jab,_hook,_block,_floor])
	if _hook>0.59 or _jab>0.52 or _block>(1.25 if _flat else 0.82) or _floor>0.038:
		_errors += 1
	print("Falhas ",_errors)
	quit(int(_errors!=0))
