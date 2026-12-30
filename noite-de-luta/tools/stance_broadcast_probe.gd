extends SceneTree
## godot --headless --script res://tools/stance_broadcast_probe.gd
## godot --resolution 504x330 --script res://tools/stance_broadcast_probe.gd -- --out=/tmp/estilos.png
## Mantém os dois atletas fictícios, o alcance e a câmera nas cinco
## sequências. As colunas são guarda, finta, leitura e resposta.
const Mat := preload("res://scripts/ui/fight2d/mat_motion_2d.gd")
const SCHOOLS := ["boxe","kickboxing","muay_thai","karate","wrestling"]
const MOVES := ["direto","chute_corpo","joelhada_frente","chute_lateral","direto_corpo"]
const ZONES := ["head","body","body","body","body"]
const DT := 1.0/60.0
var sheet: Image
var output := ""
var fails := 0
var snaps: Array[Vector4] = []
var guards: Array[Vector4] = []
var actor_frames := 0
var stage: FightStage2D
var foot_last := {}
var movement := 0.0
var peak := 0.0
var steps := 0
var evaded := 0
var read_frames := 0
var lowest_gap := INF
## Braço do atleta em cabeças. O limite de diferença entre as guardas foi medido com 2,36: braço mais curto afasta menos a mão.
var arm := 2.36


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			output = arg.trim_prefix("--out=")
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	_run.call_deferred()


func _check(ok: bool, why: String) -> void:
	if not ok:
		fails += 1
		if fails < 5:
			push_error(why)


func _record(r: Rig2D, j: Dictionary) -> Vector4:
	var lead := r.lead()+"a"
	var lead_arm: Vector2 = j[lead+"_wr"]-j.head
	var rear: Vector2 = j[r.rear()+"a_wr"]-j.head
	arm = (r.upper_arm+r.forearm)*r.reach_k
	return Vector4(lead_arm.x*r.dir,lead_arm.y,rear.y,j.hip.y)/float(j.U)


func _move() -> Vector4:
	stage._process(DT)
	var r: Rig2D = stage.rigs[0]
	var cue := stage.motion_cue()
	var lens := Vector3(0.0,0.0,1.0)
	var j := Mat.pose(r,stage.rigs[1],lens,0,cue,stage._time)
	actor_frames += 1
	_check(Vector2(j.head).is_finite() and Vector2(j.hip).is_finite(),"Postura indefinida")
	for side: String in ["nl","fl"]:
		var heel: Vector2 = j[side+"_an"]
		var toe: Vector2 = j[side+"_toe"]
		var grounded: bool = r.plant and r._free_w[side]<0.01 and r.feet_up[side]+r.feet_tap[side]<0.003
		if grounded and toe.y > -0.076 and heel.y > -0.15:
			if foot_last.has(side) and absf(float(foot_last[side].x)-float(r.feet[side])) < 0.0001:
				var dx := absf(toe.x-float(foot_last[side].y))/float(j.U)
				movement += dx
				peak = maxf(peak,dx)
				steps += 1
			foot_last[side] = Vector2(r.feet[side],toe.x)
		else:
			foot_last.erase(side)
	return _record(r,j)


func _intent() -> void:
	var r: Rig2D = stage.rigs[1]
	var f: Rig2D = stage.rigs[0]
	var lens := Vector3(0,0,1)
	var cue := stage.motion_cue()
	cue.type = "finta"
	cue.side = 0
	for progress: float in [0.11,0.509,0.979]:
		cue.p = progress
		cue.ok = false
		var steady := Mat.pose(r,f,lens,1,cue,stage._time)
		cue.ok = true
		var flinch := Mat.pose(r,f,lens,1,cue,stage._time)
		_check(flinch==Mat.pose(r,f,lens,1,cue,stage._time),"Reprise alterou uma esquiva")
		var distance := Vector2(flinch.head).distance_to(steady.head)/float(flinch.U)
		if progress < 0.2 or progress > 0.95:
			_check(distance<0.0001,"Resposta fora da janela de leitura")
		else:
			_check(distance>0.079,"Finta comprada sem resposta")
		read_frames += 1


func _clearance(cue: Dictionary) -> void:
	var a: Rig2D = stage.rigs[0]
	var b: Rig2D = stage.rigs[1]
	var lens := Vector3(0,0,1)
	var defender := Mat.pose(a,b,lens,0,cue,stage._time)
	var attacker := Mat.pose(b,a,lens,1,cue,stage._time)
	Mat.contact(stage.rigs,[defender,attacker],cue)
	var side := b.lead()+"a"
	var knuckle := FightStage2D._knuckles(b,attacker,side)
	var dist := (attacker[side+"_sh"] as Vector2).distance_to(attacker[side+"_wr"])
	var gap := Vector2(defender.head).distance_to(Geometry2D.get_closest_point_to_segment(
		defender.head,attacker[side+"_el"],knuckle))/float(defender.U)
	lowest_gap = minf(lowest_gap,gap)
	_check(dist>(b.forearm+b.upper_arm)*b.reach_k*float(attacker.U)*0.95,"Jab curto na esquiva")
	_check(gap>0.53,"O antebraço atingiu quem desviou "+str(gap))
	evaded += 1


func _capture(row: int, col: int) -> void:
	if output.is_empty():
		return
	stage.queue_redraw()
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var size := img.get_size()
	if sheet == null:
		sheet = Image.create(size.x*4,size.y*SCHOOLS.size(),false,img.get_format())
	sheet.blit_rect(img,Rect2i(Vector2i.ZERO,size),size*Vector2i(col,row))


func _distance(data: Array[Vector4]) -> float:
	var gap := 0.0
	var n := 0
	for i in data.size():
		for k in i:
			gap += data[i].distance_to(data[k])
			n += 1
	return gap/maxi(1,n)


func _school(index: int) -> void:
	var w := GameWorld.new()
	w.rng.seed = 5
	var a := FighterGenerator.make(w,"M77",70,0,false,"BRA")
	var b := FighterGenerator.make(w,"M77",70,0,false,"USA")
	a.base = SCHOOLS[index]
	b.base = "boxe"
	stage = FightStage2D.new()
	stage.setup(w,a,b)
	stage.custom_minimum_size = Vector2.ZERO
	stage.size = Vector2(root.size) if output!="" else Vector2(504,330)
	root.add_child(stage)
	stage.set_process(false)
	foot_last.clear()
	var rng := w.rng.state
	var guard := Vector4.ZERO
	for k in 68:
		guard = _move()
	guards.append(guard)
	_intent()
	await _capture(index,0)
	var beats := [{"type":"finta","side":0,"ok":true},
		{"type":"golpe","side":1,"k":"jab","z":"head","hit":false,"def":"slip"},
		{"type":"golpe","side":0,"k":MOVES[index],"z":ZONES[index],"hit":true,"dmg":0.43,"quality":0.73}]
	for col in beats.size():
		var beat := {"r":1,"t":12.4+col,"pos":"solto","dist":1,"g":"","top":-1,"cage":false}
		beat.merge(beats[col],true)
		stage.add_beat(beat)
		var captured := false
		for k in 120:
			var point := _move()
			var cue := stage.motion_cue()
			if not captured and cue.get("type")==beat.type and float(cue.p)>=(0.355 if col==0 else float(cue.at)):
				if col == 0:
					snaps.append(point-guard)
					print("%-12s base=%s  finta=%s" % [SCHOOLS[index],guard.snappedf(0.01),(point-guard).snappedf(0.01)])
				elif col == 1:
					_clearance(cue)
				await _capture(index,col+1)
				captured = true
			if stage.idle():
				break
		_check(captured,"Sem lance "+SCHOOLS[index])
		for k in 22:
			_move()
	_check(rng==w.rng.state,"A pose consumiu a semente")
	stage.free()


func _run() -> void:
	for index in SCHOOLS.size():
		await _school(index)
	if not output.is_empty() and sheet!=null:
		_check(sheet.save_png(output)==OK,"Erro de gravação")
	var styles := _distance(guards)
	var feints := _distance(snaps)
	var slide := movement/maxi(1,steps)
	_check(steps>300 and slide < 0.001 and peak<0.029,"Sola se deslocou sob carga")
	_check(snaps.size()==5 and styles>0.8*minf(1.0,arm/2.36) and feints>0.354,"Guarda ou finta sem variação")
	_check(evaded==5 and read_frames==15,"Amostra incompleta")
	print("leituras=%d esquivas=%d folga mínima do antebraço ao centro da cabeça=%.4f" % [read_frames,evaded,lowest_gap])
	print("poses=%d estilos=%.4f fintas=%.4f apoios=%d deslocamento=%.6f pico=%.6f falhas=%d" % [actor_frames,styles,feints,steps,slide,peak,fails])
	quit(1 if fails else 0)
