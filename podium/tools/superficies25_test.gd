extends Node3D
## bash tools/run.sh superficies25_test
const Swim := preload("res://scripts/sports/swim.gd")
const Line := preload("res://scripts/sports/winter_line.gd")
const Rider := preload("res://scripts/sports/winter_edge.gd")
const GearSet := preload("res://scripts/venue/alpine_gear.gd")
const Surf := preload("res://scripts/sports/surf.gd")
const Bn := preload("res://scripts/athlete/bones.gd")
var checks := 0
var bad := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		bad += 1
		print("FALHA ", label)


func _ready() -> void:
	Sport.draw_anim = true
	_water()
	_snow()
	_swim()
	_sand()
	_pose_tests()
	print("Água, areia e neve · %d verificações · %d falhas" % [checks, bad])
	get_tree().quit(int(bad > 0))


func _water() -> void:
	var w := AguaPiscina.new()
	w._fontes.resize(AguaPiscina.MAX_FONTES * 8)
	w._grade = Vector2i(834,417)
	w.centro = Vector3(0,-0.12,0)
	var dt := 1.0 / 60.0
	w.submerged(Vector3.DOWN * 0.26, Vector3.ZERO, 1.0, dt)
	w.submerged(Vector3.DOWN * 0.26, Vector3.RIGHT, 1.0, 0.0)
	check(w._n == 0, "repouso e pausa não injetam energia")
	w.submerged(Vector3.DOWN * 0.26, Vector3.RIGHT * 2.0, 0.91, dt)
	check(w._n == 2 and w._fontes[0] > w._fontes[8] and w._fontes[3]*w._fontes[11] < 0.0,"frente e esteira opostas")
	var bubbles := w._fontes[13]
	var radius := w._fontes[10]
	check(bubbles > 0.0 and w._fontes[12] > 0.0, "a pernada aflora perto da lâmina")
	w._n = 0
	w.submerged(Vector3.DOWN * 0.92, Vector3.LEFT * 2.0, 0.91, dt)
	check(w._fontes[0] < w._fontes[8] and w._fontes[12] == 0.0, "inversão de direção e espuma submersa")
	check(w._fontes[13] < bubbles and w._fontes[10] > radius, "dissipação na profundidade")
	w._analitica = true
	w._aneis.resize(AguaPiscina.MAX_ANEIS)
	w.submerged(Vector3.DOWN * 0.26, Vector3.RIGHT * 2.0, 0.91, dt)
	check(w._ativos == 1, "esteira analítica em modo de compatibilidade")
	w.free()


func _snow() -> void:
	var path := Line.new(false, 1, 883, "super_g")
	var gate := path.gates[0]
	check(path.powder(gate.x,gate.y,0) == 0.0 and path.powder(0.0,path.limit,0) == 1.0, "pista e neve solta")
	var low := 0.0
	var high := 0.0
	for s in 200:
		low = minf(low,path.curvature(s))
		high = maxf(high,path.curvature(s))
	check(low < 0.0 and high > 0.0, "cristas e compressões")
	var speeds := PackedFloat32Array()
	for x: float in [0.0, path.limit - 0.2]:
		var u := Rider.new(path,0.0,0.0,0.86,0.85,0.87,0.78,0.27)
		u.speed = 12.0
		u.x = x
		u.advance(0.40,0.0,false,false)
		speeds.append(u.speed)
		check(u.pressure >= 0.54 and u.pressure <= 1.52, "carga vertical limitada")
	check(speeds[0] > speeds[1], "arrasto maior na neve solta")


func _swim() -> void:
	var race := Swim.new()
	race.ev = {"p":{"um":true}}
	race.laps = 1
	race.vbase = 2.0
	for st: String in Swim.FREQ:
		var sum := 0.0
		var low := 2.0
		var high := 0.0
		for i in 120:
			var force := Swim.drive(st,i / 120.0)
			sum += force
			low = minf(low,force)
			high = maxf(high,force)
		check(low > 0.0 and high > 1.2 and absf(sum / 120.0 - 1.0) < 0.0001,"impulso de " + st)
		race.strokes = [st]
		var distance := 0.0
		for hz: int in [30,60,120]:
			var r := {"gear":0,"k":1.0,"q":1.0,"L":0.0,"B":1.0,"bt":0.0,"lane":3,"wake":0.0,
				"ph":0.0,"s":0.0,"lap":0,"v":2.8}
			var cadence: float = Swim.FREQ[st]
			for i in 8 * hz:
				r.ph += 0.5 * cadence / hz
				race._propel(r,st,1.0 / hz,0.0,cadence)
			if hz == 30:
				distance = r.s
			check(absf(distance - r.s) < 0.01 and r.v > 0.0, "%s a %d Hz" % [st,hz])
	var v := 4.0
	for i in 120:
		v = Swim.drag_speed(v,2.0,0.4,1.0 / 120.0)
	check(v > 2.0 and is_equal_approx(v,Swim.drag_speed(4.0,2.0,0.4,1.0)), "arrasto após virada")
	race.free()


func _sand() -> void:
	var bed := Sand.make(self,Rect2(-1,-1,2,2),0.0,0.0,0,{"res":0.02})
	var volume := 0.0
	for push: float in [0.0,0.90]:
		bed.rake()
		bed.dent(Vector3.ZERO,0.0,0.12,0.15,0.038,0.3,push)
		var mass := 0.0
		var moment := 0.0
		for i in bed.h.size():
			mass += bed.h[i]
			moment += maxf(0.0,bed.h[i]) * signf(floorf(float(i) / bed.nx) + 0.5 - bed.nz * 0.5)
		if push == 0.0:
			volume = mass
			check(absf(moment) < 0.0001,"apoio simétrico")
		else:
			check(moment > 0.0,"areia deslocada na direção da frenagem")
			check(mass < 0.0 and absf(mass - volume) < 0.0001, "redistribuição sem criar material")
	bed.free()


func _pose_tests() -> void:
	for hz: int in [30,60,120]:
		var low := 90.0
		var high := 0.0
		var asymmetry := 0.0
		for i in hz:
			var ph := float(i) / hz
			var pose := Moves.crawl(ph)
			low = minf(low,pose.alk)
			high = maxf(high,pose.alk)
			asymmetry = maxf(asymmetry,absf(pose.alk - Moves.crawl(ph+0.50).ark))
		check(low >= 37.9 and high <= 54.1 and high-low > 14.0, "amplitude da pernada a %d Hz" % hz)
		check(asymmetry < 0.0001, "pernadas alternadas a %d Hz" % hz)
	var path := Line.new(false,1,883,"super_g")
	var u := Rider.new(path,0.0,0.0,0.86,0.85,0.87,0.78,0.27)
	u.edge = 0.85
	var external := GearSet.ski_roll(u,1.0)
	var internal := GearSet.ski_roll(u,-1.0)
	check(external > internal and internal > 0.0 and u.lean == 0.0, "borda externa inicia a curva antes do quadril")
	u.edge *= -1
	check(is_equal_approx(GearSet.ski_roll(u,-1.0),-external),"troca de apoio na outra curva")
	u.slip = 0.7
	check(absf(GearSet.ski_roll(u,-1.0)) < external, "reduz ângulo na derrapagem")
	u.slip = 0.0
	AthleteBody.warm_up()
	Cast.stub = true
	for sex: String in ["m","f"]:
		var a := Athlete.create({"sexo":sex,"altura":1.89 if sex=="m" else 1.62},
			{"top_sleeve":-1.0,"top_hem":-0.3,"bot_leg":0.3}, {}, 330)
		add_child(a)
		a.set_process(false)
		_pop_test(a,sex)
		_binding_test(a,u,false)
		_binding_test(a,u,true)
		a.free()


func _pop_test(a: Athlete, label: String) -> void:
	var k := a.hip_h / 0.95
	var standing := Surf.STANCE.duplicate()
	standing.hip *= k
	var worst_palm := 0.0
	var worst_foot := 0.0
	var low_knee := INF
	var clearance := INF
	var jump := 0.0
	for phase: float in [0.0,0.25,0.5,0.75]:
		var before := PackedVector3Array()
		for i in 81:
			var t := float(i) / 80.0
			var r := Surf.pop_rig(phase,k,t,standing)
			a.solve_rig(r,a.pose)
			var f := a.fk(a.pose.hip*a.hip_h,a.pose.q[0])
			var pos: PackedVector3Array = f.P
			for j in 2:
				var hand := Bn.MAO_E if j == 0 else Bn.MAO_D
				var foot := Bn.PE_E if j == 0 else Bn.PE_D
				var palm: Vector3 = pos[hand] + f.Q[hand] * a.palm_local(j)
				if t >= 0.28 and t <= 0.49:
					worst_palm = maxf(worst_palm,palm.distance_to(r.hl if j==0 else r.hr))
				if t >= 0.78:
					worst_foot = maxf(worst_foot,pos[foot].distance_to(r.fl if j==0 else r.fr))
				if absf(pos[foot-1].x)<0.24 and absf(pos[foot-1].z)<0.8:
					low_knee = minf(low_knee,pos[foot-1].y)
				if absf(pos[28+j].x)<0.22 and absf(pos[28+j].z)<0.8:
					clearance = minf(clearance,pos[28+j].y)
				if not before.is_empty():
					jump = maxf(jump,pos[foot].distance_to(before[foot]))
			before = pos
	print("Subida %s · erro nas palmas %.3f m · pés %.3f m · altura dos joelhos %.3f m · dedos %.3f m · passo %.3f m" % [label,worst_palm,worst_foot,low_knee,clearance,jump])
	check(worst_palm < 0.025 and worst_foot < 0.015,"apoio na prancha " + label)
	check(low_knee > 0.02 and clearance > 0.012, "joelhos e pés acima do convés " + label)
	check(jump < 0.14,"trajetória sem salto de pose " + label)


func _binding_test(a: Athlete, u: Rider, board: bool) -> void:
	var gear := GearSet.new()
	gear.body = a
	gear.k = a.hip_h/0.95
	gear.board = board
	for i in (1 if board else 2):
		gear.ski.append(Node3D.new())
	for i in 2:
		gear.boot.append(Transform3D(Basis.IDENTITY,Vector3(0,0.028,(-0.27 if i == 0 else 0.27) if board else 0.0)))
	var r := {"hip":Vector3(0,0.71*gear.k,-0.14)}
	gear.stance(r,u)
	a.solve_rig(r,a.pose)
	var f := a.fk(a.pose.hip*a.hip_h,a.pose.q[0])
	for i in 2:
		var foot := Bn.PE_E if i == 0 else Bn.PE_D
		var up: Vector3 = f.Q[foot] * Vector3.UP
		check(up.dot(gear.ski[0 if board else i].basis.y)>0.999, "sola alinhada à fixação")
	for part in gear.ski:
		part.free()
