extends SceneTree
## godot --headless -s res://tools/run_cycle_probe.gd
## Confere o percurso e os tornozelos pedidos ao esqueleto, antes da IK.
const Gait := preload("res://scripts/ui/fight2d/gait_3d.gd")
var bad := 0
var slip_3 := 0.0
var slip_2 := 0.0
var air := 0
var plants := 0


func _initialize() -> void:
	var w := GameWorld.new()
	w.rng.seed = 416
	AppSettings.reduce_motion = false
	for div: String in ["F52","M77","M120"]:
		var a := FighterGenerator.make(w,div,74,26,false,"BRA")
		var b := FighterGenerator.make(w,div,74,27,false,"USA")
		for entry: String in ["agitado","esquiva","festa"]:
			a.look["entrance"] = entry
			var st := FightStage2D.new()
			st.setup(w,a,b)
			var wk := Walkout.new(st)
			if wk.cast[0].walker.travel != entry:
				bad += 1
			_run(st.rigs[0],wk.cast[0].walker,entry)
			wk.finish()
			st.free()
	AppSettings.reduce_motion = true
	for i in 1200:
		if Walkout.stride_time(i/120.0,"agitado") != Walkout.stride_time(i/120.0):
			bad += 1
	if air == 0 or plants < 1000 or maxf(slip_2,slip_3) > 0.002:
		bad += 1
	print("Trote · 9 entradas a 120 Hz · %d quadros de apoio · %d de voo · deriva por quadro 2D %.6f U / 3D %.6f U · %d falhas" % [plants,air,slip_2,slip_3,bad])
	quit(int(bad>0))


func _run(r: Rig2D, g: Dictionary, entry: String) -> void:
	r.dir = 1.0
	var speed := Gait.pace(r,1.0,entry)
	var last := {}
	var previous := -1.0
	for i in 1251:
		var t := i/120.0
		var walk := Walkout.stride_time(t,entry)
		if walk < previous or (t >= Walkout.STOP_AT and walk != Walkout.stride_time(Walkout.WALK_S)):
			bad += 1
		previous = walk
		if Walkout.Run.weight(entry,t) < 1.0:
			continue
		var x := walk*speed
		var pose := Gait.solve(r,1.0,entry,x,x,0.,0.,0.,t)
		var ph := Walkout._phase(g,t)
		var planar := Walkout.pose_at(ph,g.sty,entry,t,g)
		var j := r.joints_for(planar)
		var floaters := 0
		for leg: String in ["nl","fl"]:
			var foot: Vector3 = pose[leg][1]
			if foot.y > 0.120001:
				floaters += 1
				last.erase(leg)
			else:
				if last.has(leg):
					slip_3 = maxf(slip_3,absf(foot.x - float(last[leg])))
					plants += 1
				last[leg] = foot.x
			var offset := 0.25 if leg=="nl" else -0.25
			var segment := leg+"_an"
			if fposmod(ph/TAU-offset,1.0) <= Walkout.Run.STANCE:
				var at := float(g.v)*walk + float(g.k)*float(j[segment].x)
				if last.has(segment):
					slip_2 = maxf(slip_2,absf(at - float(last[segment])))
				last[segment] = at
			else:
				last.erase(segment)
		if floaters == 2:
			air += 1
		if i % 6 == 0 and pose != Gait.solve(r,1.0,entry,x,x,0.,0.,0.,t):
			bad += 1
