extends SceneTree
## godot --headless --path . --script res://tools/strike_contact_3d_probe.gd -- [--hz=30] [--boxing]
## Mede os pontos já usados para posar a malha, depois de gravação, guarda e IK.
## Distâncias em alturas de cabeça. Usa somente atletas fictícios adultos.
const J := preload("res://scripts/ui/fight2d/loose_body_3d.gd")
const CASES := ["jab", "direto", "gancho", "uppercut", "overhand", "cruzado_corpo",
	"direto_corpo", "chute_frontal_rosto", "jab:block", "direto:block", "gancho:block", "direto:slip"]
var failures := 0
var contacts := 0
var measured := 0
var length_error := 0.0
var fit_error := 0.0
var lowest_guard := 0.0
var nearest_miss := INF
var boxing := false


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, case: String) -> void:
	if not ok:
		failures += 1
		if failures < 10:
			printerr(case)


func _measure(view: FightView3D, cue: Dictionary, strike: bool) -> void:
	var actor := int(cue.side)
	var a: Dictionary = view._figs[actor]
	var b: Dictionary = view._figs[1-actor]
	var r: Rig2D = a.rig
	var foe: Rig2D = b.rig
	var p: PackedVector3Array = a.spots[0]
	var q: PackedVector3Array = b.spots[0]
	var u := float(a.joints.U)
	var v := float(b.joints.U)
	var key := String(cue.k)
	var near := (r.lead() if String(cue.code).begins_with("L") else r.rear()) == "n"
	var active := 0 if near == (r.dir > 0) else 1
	for s in 2:
		var humerus := p[J.SH+s].distance_to(p[J.EL+s])
		var forearm := p[J.EL+s].distance_to(p[J.WR+s])
		var error := maxf(absf(humerus/(r.upper_arm*r.reach_k*u)-1.0), absf(forearm/(r.forearm*r.reach_k*u)-1.0))
		length_error = maxf(length_error, error)
		_check(is_finite(error) and error < 0.005, "%s braço %d variou %.2f%%" % [key,s,100.0*error])
	measured += 1
	var hand := r.hand_near if near else r.hand_far
	var padding := 0.463 * (1.0-0.093*clampf(hand.z,0.0,1.0)) * clampf(r.hand_size,0.93,1.12)*u
	if boxing:
		padding = (0.67-0.041*clampf(hand.z,0.0,1.0))*clampf(r.hand_size,0.95,1.13)*u
	var tip := p[J.WR+active] + p[J.EL+active].direction_to(p[J.WR+active])*padding
	if cue.defense == "slip":
		nearest_miss = minf(nearest_miss, tip.distance_to(q[J.HEAD])/v)
	if not strike:
		return
	contacts += 1
	var drop := (p[J.HEAD].y - p[J.WR+1-active].y)/u
	lowest_guard = maxf(lowest_guard, drop)
	_check(drop < 0.55, "%s mão de guarda baixa %.3f" % [key,drop])
	var gap := 0.0
	if key == "chute_frontal_rosto":
		var ball := p[J.AN+active].lerp(p[J.TO+active],0.72)
		gap = (ball.distance_to(q[J.HEAD])-0.091*u)/v - 0.422
	elif cue.defense in ["block","parry"]:
		var leading := 0 if (foe.lead()=="n") == (foe.dir>0) else 1
		var elbow := q[J.EL+leading]
		var wrist := q[J.WR+leading]
		var palm := wrist + elbow.direction_to(wrist)*(0.393 if boxing else 0.323)*v
		var target := Geometry3D.get_closest_point_to_segment(tip,elbow,palm)
		gap = target.distance_to(tip)/v - 0.256
		if boxing:
			gap -= 0.045*(1.0-smoothstep(0.0,0.51,target.distance_to(palm)/v))
	elif cue.hit and cue.zone == "head":
		gap = tip.distance_to(q[J.HEAD])/v - 0.422
	elif cue.hit and cue.zone == "body":
		gap = tip.distance_to(q[J.NECK].lerp(q[J.HIP],0.45))/v - 0.536
	fit_error = maxf(fit_error,absf(gap))
	_check(is_finite(gap) and absf(gap)<0.10, "%s distância da superfície %.3f" % [key,gap])


func _run() -> void:
	var dt := 1.0/30.0 if "--hz=30" in OS.get_cmdline_user_args() else 1.0/60.0
	boxing = "--boxing" in OS.get_cmdline_user_args()
	var trials := CASES.duplicate()
	if boxing:
		trials.erase("chute_frontal_rosto")
		trials.append("jab:parry")
	for category: String in ["M77","F57"]:
		var w := GameWorld.new()
		w.rng.seed = 11 if category == "M77" else 5
		var a := FighterGenerator.make(w,category,74.0,28,false,"BRA")
		var b := FighterGenerator.make(w,category,74.0,28,false,"USA")
		a.base = "boxe"
		b.base = "muay_thai"
		var stage := FightStage2D.new()
		if boxing:
			stage.setup_boxing(w,a,b)
		else:
			stage.setup(w,a,b)
		stage.intro = false
		stage.time_scale = AppSettings.FIGHT_MOTION[0]
		stage.size = Vector2(480,320)
		var view := FightView3D.new()
		view.setup(stage)
		view.size = stage.size
		root.add_child(view)
		await process_frame
		view.set_process(false)
		stage.set_process(false)
		for side in 2:
			for case: String in trials:
				var key := case.get_slice(":",0)
				var defense := case.get_slice(":",1) if case.contains(":") else ""
				for n in 24:
					stage._process(dt)
					view._process(dt)
				stage.add_beat({"type":"golpe","side":side,"pos":"solto","top":-1,"g":"","cage":false,
					"dist":1,"r":1,"t":12.3,"k":key,"z":FightEngine.STRIKES[key].zone,
					"hit":defense.is_empty(),"def":defense,"dmg":0.64})
				var found := false
				for n in 180:
					stage._process(dt)
					view._process(dt)
					var cue := stage.motion_cue()
					if cue.get("type","")=="golpe":
						var strike := not found and is_zero_approx(float(cue.p)-float(cue.at))
						_measure(view,cue,strike)
						found = found or strike
					elif stage.idle():
						break
				_check(found, "Faltou o impacto de " + case)
		view.queue_free()
		await process_frame
	_check(nearest_miss > 0.50 and is_finite(nearest_miss),"Esquiva invadida")
	print("%s 3D | quadros %d | lances %d | variação dos braços %.5f%% | erro na superfície %.4f | guarda %.3f | esquiva %.3f | falhas %d" % [
		"Boxe" if boxing else "MMA",measured,contacts,100.0*length_error,fit_error,lowest_guard,nearest_miss,failures])
	quit(int(failures>0))
