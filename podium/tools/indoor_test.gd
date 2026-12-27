extends Node
## bash tools/run.sh indoor_test
## RES=832x468 bash tools/run.sh --foto indoor_test
var checks := 0
var bad := 0


func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		print("FALHA ",message)
		bad += 1


func _devices() -> void:
	var original := Ctl.curve
	var diagonal := Vector2(-3, 4).normalized()
	for curve in Ctl.CURVES.size():
		Ctl.curve = curve
		check(Ctl.stick_vector(Vector2(0.1,0.1),curve,0.18) == Vector2.ZERO, "repouso com deriva")
		check(Ctl.stick_vector(diagonal * 1.2,curve,0.18).is_equal_approx(diagonal), "batente circular")
		for i in range(1,21):
			var raw := diagonal * Ctl._raw(0.05 * i)
			check(Ctl.stick_vector(raw,curve,Ctl.dead).is_equal_approx(diagonal * i * 0.05), "diagonal sem desvio")
	Ctl.curve = original
	var saved := TvCam.mode
	var camera := TvCam.new()
	for mode in [6,7]:
		TvCam.mode = mode
		for pos: Vector3 in [Vector3(0,18,0), Vector3(7.5,4,-3), Vector3(-9,1,4)]:
			camera.pos = pos
			camera.locked = false
			var view := camera._view()
			var lens: Vector3 = view[0]
			check(lens.y >= 1.0 and lens.is_finite() and lens.dot(pos) > 0.0, "câmera conserva o lado da ação")
			camera.locked = true
			check(camera._view()[0] == pos, "a mira prevalece")
	TvCam.mode = saved
	camera.free()


func _ready() -> void:
	_devices()
	var swim := preload("res://scripts/sports/swim.gd")
	for back: bool in [true,false]:
		var mid: float = swim.entry_height(0.5,0.93,back)
		var start: float = swim.entry_height(0.0,0.93,back)
		var end: float = swim.entry_height(1.0,0.93,back)
		check(absf(end-(swim.Y-0.22))<0.0001,"transição para o nado submerso")
		check(absf((start+end-2.0*mid)/pow(swim.FLIGHT_TIME*0.5,2)+9.81)<0.01,"aceleração da saída")
	var football := TeamSport.new()
	for id: String in ["areia_m","areia_f","futsal_m","futsal_f","fut_m"]:
		var ev := Roster.event(id)
		football.ev = ev
		var people := Roster.make(ev,"BRA",15)
		football.people = people
		var starters := football._side(people[0],false)
		var sand := id.begins_with("areia")
		var indoor := id.begins_with("futsal")
		var n := 5 if indoor or sand else 11
		var g := football._regulation()
		check(starters.size()==n+1 and football.F.size()==n and football.C.n==n, "escalação e técnico "+id)
		check(starters[0][0].spec.goleiro and not starters[1][0].spec.goleiro,"goleiro identificado "+id)
		check(g.n==(3 if sand else 2) and g.spot==(9.0 if sand else (6.0 if indoor else 11.0)),"tempos e marca "+id)
		check(football._box(Vector3(0,0,g.spot),0.0),"marca na área")
		check(football._box(Vector3(9.8,0,4),0.0)!=indoor,"arco de seis metros")
		if n==5:
			check(FieldWeather.intensity(ev,6)==0.0,"chuva fora de campo")
		football.C = football.C.duplicate()
		football.C.run = 2.0
		check(TeamSport.CFG.futebol.run>5.0,"configuração isolada")
	football.ev = Roster.event("futsal_f")
	football._rules()
	football.hud = Hud.new()
	var feet := Mover.new(Athlete.new(),Vector3.ZERO)
	feet.data = {"s":0,"gk":false}
	football.ctl = feet
	football._cut(feet, Vector3.LEFT)
	feet.data.cut.t = 0.16
	football._croqueta(feet)
	check(is_equal_approx(feet.data.cut.len,0.57) and feet.data.cut.axis.x<0.0,"troca de pé na quadra")
	football.bp = Vector3(-0.115,0.11,1.12)
	football.bv = Vector3(0,0,-5.0)
	football.safe = 0.0
	var slide := {"axis":Vector3.BACK,"age":0.04}
	football._slide_hit(feet,slide,0.016)
	check(not slide.has("contact"),"carrinho antes da extensão")
	slide.age = 0.19
	football.bp.y=0.89
	football._slide_hit(feet,slide,0.016)
	check(not slide.has("contact"),"carrinho não alcança bola levantada")
	football.bp.y=0.11
	football._slide_hit(feet,slide,0.016)
	check(slide.has("contact") and football.bv.z>0.0,"chuteira intercepta passe rasteiro")
	feet.a.free()
	football.hud.free()
	football.free()
	Ctl.clear()
	Ctl._now = {"r":true}
	for name: String in ["basquete","3x3","futebol"]:
		var sport: TeamSport = TeamSport.new() if name=="futebol" else Basket.new()
		sport.kind = name
		sport._rules()
		sport.hud = Hud.new()
		var m := Mover.new(Athlete.new(),Vector3.ZERO)
		sport.ctl = m
		for side: float in [-1.0,1.0]:
			m.data = {"s":0,"lado":side}
			sport._cut(m,Vector3.FORWARD)
			check(m.data.cut.get("ritmo",false) and m.data.cut.exit.z>0.0,"saída depois do recuo "+name)
			if name!="futebol":
				var low := 1.5
				for frame in 41:
					m.data.cut.t = frame*0.025*float(m.data.cut.len)
					var q := sport._bounce(m,Vector3.BACK,Vector3.LEFT,2.7,1.0/60.0)
					low = minf(low,q.y)
					check(q.y>=float(sport.C.R)-0.0001 and signf(q.x)==-side,"drible no mesmo lado")
				check(low<0.20,"bola tocou a quadra")
		m.a.free()
		sport.hud.free()
		sport.free()
	Ctl.clear()
	for rate: float in [30.0,60.0,120.0]:
		var bed := Sport.Padding.new()
		bed.extent = Vector2(6,6)
		bed.pads.resize(10)
		for bone in 8:
			var clearance := float(bed.CLEARANCE[bone])
			bed.press(bone,bone,Vector3(0,clearance+5.0/rate,1),1.0/rate)
			var force := bed.press(bone,bone,Vector3(0,clearance,1),1.0/rate)
			check(absf(force-5.0)<0.001 and bed.pads[bone].w>0.003,"contato à mesma velocidade")
		for j in int(rate):
			bed.step([],1.0/rate)
		check(bed.pads[0].w<0.00001,"espuma se recupera")
	check(ResourceLoader.exists("res://assets/sons/giro.ogg"),"faixa da série de solo")
	if DisplayServer.get_name()!="headless" and RenderingServer.get_current_rendering_method()=="forward_plus":
		var vp := get_viewport()
		for mode: int in [1,2,3,0]:
			Gfx.apply(2,0,mode)
			await get_tree().process_frame
			check(vp.use_taa==(mode==1),"alternância temporal")
			check((vp.scaling_3d_mode==Viewport.SCALING_3D_MODE_FSR2)==(mode>=2),"reconstrução")
			check(absf(vp.scaling_3d_scale-Gfx.max_scale())<0.002,"escala")
	print("Modalidades, drible e tablado · %d verificações · %d falhas" % [checks,bad])
	get_tree().quit(1 if bad>0 else 0)
