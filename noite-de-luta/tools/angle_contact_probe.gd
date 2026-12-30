extends "res://tools/strike_contact_3d_probe.gd"
## godot --headless -s res://tools/angle_contact_probe.gd
## Contato final com deslocamento lateral na simulação, em alturas
## de cabeça. Mede distância à superfície nos dois atletas.
const DT := 1.0/60.0
const ACTIONS := ["jab","jab_passo","direto","chute_baixo","chute_corpo","chute_alto","chute_frontal","jab:block","direto:block"]


func _gap(view: FightView3D, cue: Dictionary) -> float:
	var f: Dictionary = view._figs[cue.side]
	var o: Dictionary = view._figs[1-cue.side]
	var r: Rig2D = f.rig
	var other: Rig2D = o.rig
	var s := r.lead() if String(cue.code).begins_with("L") else r.rear()
	var n := 0 if (s=="n") == (r.dir>0) else 1
	var d := 0 if (other.lead()=="n") == (other.dir>0) else 1
	var p: PackedVector3Array = f.spots[0]
	var q: PackedVector3Array = o.spots[0]
	var u := float(f.joints.U)
	var v := float(o.joints.U)
	var head := q[J.HEAD]
	var flank := q[J.NECK].lerp(q[J.HIP],0.45)
	if String(cue.code).ends_with("a"):
		var hand := r.hand_near if s=="n" else r.hand_far
		var pad := 0.463*(1.0-0.093*clampf(hand.z,0.0,1.0))*clampf(r.hand_size,0.93,1.12)*u
		var tip := p[J.WR+n]+p[J.EL+n].direction_to(p[J.WR+n])*pad
		if cue.defense=="block":
			var palm := q[J.WR+d]+q[J.EL+d].direction_to(q[J.WR+d])*0.323*v
			return Geometry3D.get_closest_point_to_segment(tip,q[J.EL+d],palm).distance_to(tip)/v-0.256
		return tip.distance_to(head)/v-0.422
	if cue.k=="chute_frontal":
		var ball := p[J.AN+n].lerp(p[J.TO+n],0.72)
		return (ball.distance_to(flank)-0.091*u)/v-0.542
	var shin := p[J.KN+n].lerp(p[J.AN+n],0.84)
	var center := head if cue.zone=="head" else flank
	var radius := 0.424 if cue.zone=="head" else 0.542
	if cue.zone in ["leg","legs"]:
		center = Geometry3D.get_closest_point_to_segment(shin,q[J.KN+d],q[J.HP+d])
		radius = 0.287
	return (shin.distance_to(center)-0.153*u)/v-radius


func _kick_balance(stage: FightStage2D, view: FightView3D, side: int, k: String, defense: String) -> void:
	for frame in 28:
		stage._process(DT)
		view._process(DT)
	stage.add_beat({"type":"golpe", "k":k, "pos":"solto", "side":side, "hit":false,
		"z":"head", "def":defense, "dmg":0.0, "dist":1, "r":1, "t":18.0, "top":-1, "g":"", "cage":false})
	var peak := 0.0
	var samples := 0
	for frame in 140:
		stage._process(DT)
		view._process(DT)
		if stage.idle():
			break
		if stage.motion_cue().get("k", "") != k:
			continue
		var pts: PackedVector3Array = view._figs[side].spots[0]
		var tilt := rad_to_deg(pts[J.HIP].direction_to(pts[J.NECK]).angle_to(Vector3.UP))
		peak = maxf(peak, tilt)
		samples += 1
	print("Lado %d • %s (%s) • %d amostras • tronco até %.2f° da vertical" % [side,k,defense,samples,peak])
	if samples == 0 or not is_finite(peak) or (peak > 42.0 and "--baseline" not in OS.get_cmdline_user_args()):
		failures += 1


func _run() -> void:
	var w := GameWorld.new()
	w.rng.seed = 237
	var a := FighterGenerator.make(w,"M77",82,27,false,"BRA")
	var b := FighterGenerator.make(w,"M77",79,29,false,"USA")
	a.base = "boxe"
	b.base = "muay_thai"
	b.southpaw = not a.southpaw
	var stage := FightStage2D.new()
	stage.setup(w,a,b)
	stage.intro = false
	stage.time_scale = AppSettings.FIGHT_MOTION[0]
	var view := FightView3D.new()
	view.setup(stage)
	view.size = Vector2(540,360)
	root.add_child(view)
	view.set_process(false)
	stage.set_process(false)
	var seed0 := w.rng.state
	var total := 0.0
	for side in 2:
		for case: String in ACTIONS:
			var k := case.get_slice(":",0)
			var block := case.ends_with(":block")
			var dir := 1.0 if contacts%2==0 else -1.0
			for n in 22:
				stage._process(DT)
				view._process(DT)
			stage.add_beat({"type":"golpe","side":side,"pos":"solto","top":-1,"g":"","cage":false,
				"dist":1,"r":1,"t":12.3,"k":k,"z":FightEngine.STRIKES[k].zone,"hit":not block,
				"def":"block" if block else "","dmg":0.64,"lane":0.52*dir,"angle":0.31*dir,
				"move":"circular" if dir>0.0 else "cortar","mover":side,"space":0.27})
			var first := -1
			var mark := 0.0
			for n in 140:
				stage._process(DT)
				view._process(DT)
				var cue := stage.motion_cue()
				if cue.get("type","")!="golpe":
					if stage.idle():
						break
					continue
				if first<0 and is_equal_approx(float(cue.p),float(cue.at)):
					first = n
					contacts += 1
					mark = _gap(view,cue)
					total += absf(mark)
					fit_error = maxf(fit_error,absf(mark))
					if not is_finite(mark) or (absf(mark)>0.10 and "--baseline" not in OS.get_cmdline_user_args()):
						failures += 1
				if first>=0 and n==first+5:
					print("lado %d %-16s contato %+.4f U | após 83 ms %+.4f U" % [side,case,mark,_gap(view,cue)])
	for side in 2:
		for k in ["chute_pergunta","chute_pergunta_frente"]:
			for defense in ["back", "block"]:
				_kick_balance(stage, view, side, k, defense)
	if w.rng.state!=seed0 or contacts!=ACTIONS.size()*2:
		failures += 1
	print("Contatos %d | erro médio %.4f U | pico %.4f U | falhas %d" % [contacts,total/maxi(1,contacts),fit_error,failures])
	view.free()
	quit(1 if failures else 0)
