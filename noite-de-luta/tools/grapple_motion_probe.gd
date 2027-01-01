extends SceneTree
## godot --headless --script res://tools/grapple_motion_probe.gd
## Os mesmos sinais do combate passam pelo palco lateral e pelo chão em volume.

const Mat := preload("res://scripts/ui/fight2d/mat_3d.gd")
const STEP := 1.0/60.0
var failures := 0
var frames := 0
var stage: FightStage2D


func _check(ok: bool, reason: String) -> void:
	if not ok:
		if failures < 6:
			push_error(reason)
		failures += 1


func _beat(kind: String, side: int, top: int, extra: Dictionary) -> void:
	var event := {"r":1,"t":1.0+frames*STEP,"type":kind,"pos":"clinch" if top<0 else "chao",
		"top":top,"side":side,"dist":1,"cage":false,"g":"" if top<0 else "guarda"}
	stage.add_beat(event.merged(extra,true))


func _play(key: String, top: int) -> void:
	var sampled := false
	var seen := Vector3.ZERO
	var before := Vector2.ZERO
	var moved := 0.0
	for tick in 170:
		stage._process(STEP)
		frames += 1
		var pose := stage._act
		for rig: Rig2D in stage.rigs:
			var j := rig.joints(0,0,1)
			for part in ["head","hip","na_wr","fa_wr","nl_an","fl_an"]:
				_check(Vector2(j[part]).is_finite(),key+" coordenada lateral inválida")
		if not pose.is_empty():
			var b: Dictionary = pose.b
			if key == b.get("grip","") or key == b.get("attempt","") or key == b.get("gk",""):
				sampled = true
				if key == "esgrima":
					var inside := stage._inside_arm(int(pose.side))
					seen = seen.max(inside)
					var cue := stage.motion_cue()
					if not cue.is_empty():
						var stored: Array = cue.get("inside",[])
						_check(stored.size()==2 and stored[int(pose.side)] == inside, "A reprise perdeu o braço de dentro")
					_check(stage._inside_arm(1-int(pose.side)).is_zero_approx(),"As duas mãos largaram juntas")
				if top >= 0:
					var pt: Vector2 = stage.rigs[top].joints(0,0,1).head
					if tick == 0:
						before = pt
					moved = maxf(moved,pt.distance_to(before))
		if tick>3 and stage.idle():
			break
	if key == "":
		return
	_check(sampled,"Lance ausente "+key)
	if key == "esgrima":
		_check(seen.x>0.76 and seen.y>0.76 and seen.z>0.76,"A esgrima não completou as três fases")
	elif top >= 0:
		_check(moved > 0.07,key+" não deslocou a cabeça")


func _volume(g: String, top: int) -> void:
	var mat := Mat.new()
	mat._g = g
	mat._top = top
	mat._flip = top == 1
	for i in 2:
		mat._build[i].shoulder = [Vector3(0,-0.19,0.66),Vector3(0,-0.19,-0.66)]
	var high := 0.0
	var low := 0.0
	for action in ["postura","prender","ponte","sobe","trava","raspa","passa","repoe"]:
		var nudge := [[Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,Vector2.ZERO],[Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,Vector2.ZERO]]
		for n in 31:
			var offsets := nudge.duplicate(true)
			var work := mat._contest(offsets,action,n/30.0,{"partial":action!="postura"})
			var bodies := mat._place(Mat.Positions.V[g][0],offsets)
			mat._rest_head(bodies)
			mat._exchange(bodies,action,work)
			if n in [0,30]:
				_check(work.is_zero_approx(),action+" não devolveu o peso")
			for i in 2:
				var points := mat._bones(i,bodies[i],{})
				for pt in points:
					_check(pt.is_finite() and pt.y>=-0.001,action+" articulação abaixo do piso")
				if n == 15 and i == top:
					if action == "postura":
						high = points[Mat.HEAD].y
					if action == "prender":
						low = points[Mat.HEAD].y
			frames += 1
	_check(high > low + 0.19,g+" postura não abriu espaço acima da amarração")
	var level := [[Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,Vector2.ZERO],[Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,Vector2.ZERO]]
	var initial := mat._place(Mat.Positions.V[g][mat._striking()],level)
	for kind in ["soco","cotovelada","martelo"]:
		var impact := Vector3.ZERO
		for landed in [true,false]:
			var act := {"side":top,"arm":"na","gk":kind,"b":{"hit":landed,"posture":0.8,"dmg":0.73}}
			for frame in 21:
				var phase := frame/20.0
				var blow := mat._blow(stage,act,"gnp",phase)
				var bodies := mat._strike(blow,initial)
				var pa := mat._bones(top,bodies[top],blow)
				var pd := mat._bones(1-top,bodies[1-top],{})
				_check(pa[Mat.WR].is_finite() and pd[Mat.HEAD].is_finite(),kind+" perdeu o eixo do golpe")
				if frame==10:
					if landed:
						impact = pd[Mat.WR+1]
					else:
						_check(impact.distance_to(pd[Mat.WR+1])>0.12,kind+" defesa igual à pancada recebida")
				frames += 1


## A pegada não pode variar com a distância ao centro da arena.
## Repete todas as fichas e os dois lados da câmera no mesmo eixo.
func _locks(top: int) -> void:
	var mat := Mat.new()
	mat._top = top
	var move := Vector3(3.82,0,-2.43)
	var rest := [[Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,Vector2.ZERO],[Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,Vector2.ZERO]]
	for i in 2:
		mat._build[i].shoulder = [Vector3(0,-0.19,0.66),Vector3(0,-0.19,-0.66)]
	for flip in [false,true]:
		mat._flip = flip
		mat._yaw = -0.68 if flip else 1.16
		for key: String in Mat.Fins.V:
			mat._g = "meia"
			mat._key = key
			var fin := Mat.Fins.sheet(key,mat._g)
			for phase in ["pre","lock"]:
				if not fin.has(phase):
					continue
				mat._at = Vector3.ZERO
				var from := mat._place(fin[phase],rest)
				mat._at = move
				var to := mat._place(fin[phase],rest)
				for i in 2:
					var a := mat._bones(i,from[i],{})
					var b := mat._bones(i,to[i],{})
					for s in 2:
						var delta := b[Mat.WR+s]-a[Mat.WR+s]
						_check(delta.distance_to(move)<0.002,key+" mudou a pegada ao deslocar a dupla")
						_check(absf(b[Mat.EL+s].distance_to(b[Mat.SH+s])-mat._build[i].arm[0])<0.002,key+" braço esticado")
						_check(absf(b[Mat.EL+s].distance_to(b[Mat.WR+s])-mat._build[i].arm[1])<0.002,key+" antebraço esticado")
				frames += 2
		mat._g = "guarda"
		mat._key = ""
		mat._at = Vector3.ZERO
		mat._top = 1-top
		mat._from = mat._place(Mat.Positions.V.guarda[0],rest)
		mat._top = top
		var end := mat._place(Mat.Positions.V.guarda[0],rest)
		for tick in 61:
			var t := tick/60.0
			var poses := []
			for i in 2:
				poses.append(mat._from[i].toward(end[i],t,1.0))
			mat._roll_through(poses,end,t)
			var width: float = poses[0].hip.distance_to(poses[1].hip)
			if tick in [0,60]:
				for i in 2:
					var expected: Vector3 = end[i].hip if tick==60 else mat._from[i].hip
					_check(expected.distance_to(poses[i].hip)<0.001,"Raspagem não termina na guarda")
			elif tick in range(23,38):
				_check(width>0.99,"Bacias cruzadas na raspagem")
			frames += 1


func _initialize() -> void:
	var w := GameWorld.new()
	w.rng.seed = 525
	var a := FighterGenerator.make(w,"M77",71.0,28,false,"BRA")
	var b := FighterGenerator.make(w,"M77",73.0,29,false,"USA")
	for top in 2:
		stage = FightStage2D.new()
		stage.setup(w,a,b)
		stage.size = Vector2(896,552)
		stage.intro = false
		stage.time_scale = AppSettings.FIGHT_MOTION[0]
		for tick in 30:
			stage._process(STEP)
		_beat("clinch",1-top,-1,{"grip":"cintura","control":1-top})
		_play("",-1)
		_beat("clinch",top,-1,{"grip":"esgrima","control":1-top,"ok":true})
		_play("esgrima",-1)
		_beat("queda",top,top,{"td":"duas_pernas","ok":true})
		_play("",top)
		for action in ["postura","prender","ponte"]:
			_beat("disputa",1-top,top,{"attempt":action,"partial":action!="postura","hips":0.71})
			_play(action,top)
		for kind in ["martelo","cotovelada","soco"]:
			_beat("gnp",top,top,{"gk":kind,"hit":kind!="soco","z":"head","posture":0.69,"frame":0.41,"dmg":0.4})
			_play(kind,top)
		for g in ["guarda","meia","lateral","montada"]:
			_volume(g,top)
		_locks(top)
		stage.free()
	print("Clinch e solo · %d quadros · %d falhas" % [frames,failures])
	quit(1 if failures else 0)
