extends SceneTree
## godot --headless --script res://tools/step_drag_probe.gd
## Deslocamentos idênticos, com a mesma base antes e depois de cada par.
const Duel := preload("res://scripts/ui/fight2d/duel_space.gd")
const Steps := preload("res://scripts/ui/fight2d/footwork_3d.gd")
const Gait := preload("res://scripts/ui/fight2d/gait_3d.gd")

var runs := 0
var wrong := 0
var airborne := 0
var crossing := 0
var slip := 0.0
var missed := 0

func _pass(r: Rig2D, hz: int, motion: Vector3, spatial: bool) -> void:
	runs += 1
	var dt := 1.0 / hz
	var walk := Steps.new()
	var foot := [r.rear()+"l", r.lead()+"l"]
	var lead_z := 1.0 if foot[1] == "nl" else -1.0
	var first := (1 if motion.x > 0 else 0) if motion.x != 0 else (1 if motion.z < 0 else 0)
	r.plant = true
	r.walk_ahead = true
	r.px = 0.0
	r.pose = r.stance()
	r.reset_feet()
	var spin := Basis(Vector3.RIGHT*r.dir,Vector3.UP,Vector3.BACK*(-lead_z))
	var depth := 0.56 if r.boxing else 0.72
	walk.adopt(spin*Vector3(-0.77,0,depth),spin*Vector3(1.25,0,-depth),0.3)
	var prev := [Vector3.ZERO,Vector3.ZERO]
	var order := []
	for n in 2*hz:
		var t := float(n)*dt
		var base := motion*smoothstep(0.08,0.86,t)
		var feet := []
		if spatial:
			var step := walk.step(spin*base,spin,3.65,dt,1.0,{})
			for toe: Vector3 in step.toes:
				feet.append(spin.transposed() * toe)
		else:
			r.px = r.dir*base.x
			r.pose.orbit = -lead_z*base.z
			r.step_feet(dt)
			for sd: String in foot:
				feet.append(Vector3(r.dir*r.feet[sd], r.feet_up[sd], -lead_z*r.feet_depth[sd]))
		if feet[0].x >= feet[1].x or feet[0].z <= feet[1].z:
			crossing += 1
		if minf(feet[0].y,feet[1].y) > 0.008:
			airborne += 1
		for i in 2:
			var point: Vector3 = feet[i]
			var old: Vector3 = prev[i]
			if n and point.y > 0.012 and old.y <= 0.012:
				order.append(i)
			if n and maxf(old.y,point.y) < 0.0001:
				slip = maxf(slip,point.distance_to(old))
		prev = feet
	if order.size() < 2:
		missed += 1
	elif order[0] != first or order[1] != 1-first:
		wrong += 1

## Na freada, reconstrói o deslocamento do corredor em coordenadas globais.
func _arrival(r: Rig2D) -> float:
	var max_slide := 0.0
	for style: String in Gait.STYLES:
		var last := []
		for i in 39:
			var t := Walkout.STOP_AT - float(38-i)/60.0
			var still := smoothstep(Walkout.SLOW_AT,Walkout.STOP_AT,t)
			var path := Gait.pace(r,1.0,style)*Walkout.stride_time(t)
			var pose := Gait.solve(r,1.0,style,path,r.dir*path,0.0,still,0.0,t)
			var feet := [pose.nl[1],pose.fl[1]]
			if not last.is_empty():
				var near := Vector2(feet[0].x-last[0].x,feet[0].z-last[0].z)
				var far := Vector2(feet[1].x-last[1].x,feet[1].z-last[1].z)
				max_slide = maxf(max_slide,minf(near.length(),far.length()))
			last = feet
	return max_slide


func _initialize() -> void:
	if not Steps.ready() or not Gait.ready():
		quit(1)
		return
	var w := GameWorld.new()
	w.rng.seed = 408
	var f := FighterGenerator.make(w,"M77",75.0,27)
	var opponent := FighterGenerator.make(w,"M77",75.0,28)
	f.reach_cm = 173
	opponent.reach_cm = 198
	var state := w.rng.state
	var plan := Duel.new()
	plan.configure([Rig2D.from_fighter(w,f,1.0),Rig2D.from_fighter(w,opponent,-1.0)],[f,opponent])
	var short := plan.measure_step(0,1.0,0.0,5.5,5.5)
	var long := plan.measure_step(1,1.0,0.0,5.5,5.5)
	var close := plan.measure_step(0,1.0,0.0,4.1,5.5)
	var arrival := 0.0
	for spatial in [false,true]:
		for style: String in ["boxe","muay_thai"]:
			f.base = style
			f.base2 = ""
			for face: float in [-1.0,1.0]:
				f.southpaw = style == "boxe"
				var r := Rig2D.from_fighter(w,f,face)
				if style == "boxe":
					r.equip_boxer(f,face < 0)
				if spatial:
					arrival = maxf(arrival,_arrival(r))
				for hz: int in [30,60,120]:
					for motion: Vector3 in [Vector3.RIGHT*1.4,Vector3.LEFT*1.4,Vector3.FORWARD,Vector3.BACK]:
						_pass(r,hz,motion,spatial)
		print("Acumulado até ", "3D" if spatial else "2D", " casos=", runs, " ordem=",wrong," incompletos=",missed," dois no ar=",airborne," cruzados=",crossing," deslize=",slip)
	print("Passo por envergadura 173/198 cm=",short,"/",long," freada=",close," arrasto na chegada=",arrival)
	var bad := wrong+missed+airborne+crossing > 0 or slip > 0.002 or arrival > 0.002
	quit(int(bad or short <= long or close >= short or w.rng.state != state))
