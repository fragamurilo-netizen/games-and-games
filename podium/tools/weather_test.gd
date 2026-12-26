extends Node
## Clima, passagem da bola pela superfície e sincronismo do cabeceio.
var bad := 0
var count := 0


func check(ok: bool, label: String) -> void:
	count += 1
	if not ok:
		bad += 1
		print("FALHOU ",label)


func _ready() -> void:
	_actions()
	var old_mode := FieldWeather.mode
	var old_grass := Grass.mowing
	var field := Roster.event("fut_m")
	for mode in [1, 2, 3]:
		FieldWeather.mode = mode
		var rain: float = [0.0,0.43,1.0][mode-1]
		for id in ["fut_m","fut_f","rug_f","flag_m","hoq_f","lax_m","basq_m","b3_f","tenis_m","polo_f"]:
			var ev := Roster.event(id)
			var water := rain if id in ["fut_m","fut_f","rug_f","flag_m","hoq_f","lax_m"] else 0.0
			check(not ev.is_empty() and is_equal_approx(FieldWeather.intensity(ev,83),water), id+" tempo "+str(mode))
	FieldWeather.mode = 0
	for seed_id in range(7):
		check(FieldWeather.intensity(field,seed_id)==FieldWeather.intensity(field,seed_id+77),"ciclo")
	check(FieldWeather.intensity(field,6)==1 and FieldWeather.intensity(field,2)>0 and FieldWeather.intensity(field,1)==0,"sorteio")
	var s := TeamSport.new()
	s._rules()
	for cut in range(1,Grass.MOWING.size()):
		Grass.mowing = cut
		var pitch := Grass.pitch(22)
		var previous := 5.4
		for rain: float in [0.0,0.43,1.0]:
			s.rain = rain
			var surface := FieldWeather.surface(pitch,rain)
			s.turf_drag = surface.x
			s.turf_bounce = surface.y
			check(surface.x>0.0 and (surface.x<pitch[4] if rain==0.43 else surface.x>=pitch[4]-0.00001),"atrito")
			var impulse := TeamSport.ground_pass(12.0,false,s.turf_drag)
			var flight := [Vector3(0,0.11,0),Vector3.FORWARD*impulse.x]
			for k in 70:
				s._advance_ball(flight,impulse.y/70.0)
			check(absf(flight[0].z+12.0)<0.02,"passe no piso "+str(cut))
			var bounce := [Vector3(0,0.112,0),Vector3(7,-5.4,2)]
			s._advance_ball(bounce,1.0/60)
			check(bounce[1].y > 0.0 and bounce[1].y<previous and bounce[1].length()<9.06,"dissipação no quique")
			previous = bounce[1].y
	for gender in ["m","f"]:
		for variant in ["","_2","_3","_4"]:
			var stream := load("res://assets/sons/folego_"+gender+variant+".ogg") as AudioStream
			check(stream!=null and stream.get_length()>0.1,"voz "+gender+variant)
	var mixer := Sfx.new()
	var loop := mixer._get_stream("chuva_campo",true) as AudioStreamOggVorbis
	check(loop!=null and loop.loop and loop.get_length()>2.0,"ambiente de chuva")
	mixer.free()
	Grass.mowing = old_grass
	FieldWeather.mode = old_mode
	s.free()
	print("Clima em campo: %d verificações, %d falhas" % [count,bad])
	get_tree().quit(int(bad>0))


func _actions() -> void:
	var s := TeamSport.new()
	s._rules()
	for height: float in [1.65,1.85,1.96]:
		var m := Mover.new(Athlete.new(),Vector3(0,0,36))
		m.a.info = {"spec":{"altura":height}}
		m.data = {"s":1,"gk":false}
		s.bp = m.p + Vector3.UP*(height+1.0)
		check(not s._header(m),"bola fora do alcance")
		for lift: float in [0.06,0.29,0.54]:
			s.last = null
			s.pend = {}
			s.bp = m.p+Vector3.UP*(height+lift-0.04)
			check(s._header(m),"cabeceio alcançável")
			var delay := float(s.pend.t)
			check(absf(m.k_spd*delay-0.13)<0.0001 and m._jt==delay,"cabeceio no ápice")
		s.pend = {}
		m.a.free()
	s.free()
	var b := Basket.new()
	b.kind = "basquete"
	b._rules()
	b.hud = Hud.new()
	var guard := Mover.new(Athlete.new(),Vector3.ZERO)
	b.ctl = guard
	Ctl.clear()
	Ctl._now = {"r":true}
	for side: float in [-1.0,1.0]:
		for request: float in [-1.0,1.0]:
			guard.data = {"s":0,"lado":side}
			b._cut(guard,Vector3.LEFT*request)
			check(guard.data.cut.get("especial",false),"troca por trás")
			for u: float in [0.0,0.25,0.5,0.75,1.0]:
				guard.data.cut.t = float(guard.data.cut.len)*u
				var pos := b._bounce(guard,Vector3.BACK,Vector3.LEFT,3.0,1.0/60)
				if u==0.5:
					check(pos.z< -0.3 and absf(pos.y-b.C.R)<0.001 and absf(pos.x)<0.001,"quique atrás do corpo")
				else:
					var hand := side if u<0.5 else -side
					check(signf(-pos.x)==hand and signf(guard.data.lado)==hand,"lado da bola e da mão")
			check(float(guard.data.mao)==(0.0 if side>0.0 else 1.0),"recepção com a outra mão")
	Ctl.clear()
	guard.a.free()
	b.hud.free()
	b.free()
