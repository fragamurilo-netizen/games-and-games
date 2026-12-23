extends SceneTree
## godot --headless --script res://tools/range_response_probe.gd
## Para assistir aos mesmos dois atletas fictícios com --fixed-fps 30
## --write-movie saida.avi, acrescente -- --filme [--3d]. A resolução
## de Movie Maker segue o tamanho da janela nos ajustes do projeto.
const Response := preload("res://scripts/ui/fight2d/range_response.gd")
const Gesture := preload("res://scripts/ui/fight2d/stance_actions_2d.gd")
var errors := 0
var checks := 0
var w := GameWorld.new()
var a: Fighter
var b: Fighter


func _initialize() -> void:
	_run.call_deferred()


func _check(valid: bool, message: String) -> void:
	checks += 1
	if not valid:
		errors += 1
		if errors < 10:
			push_error(message)


func _actor() -> FightStage2D:
	var s := FightStage2D.new()
	s.setup(w,a,b)
	s.intro = false
	s.time_scale = 1.0
	return s


func _beat(zone: String, space: float, lane: float, defense := "") -> Dictionary:
	var beat := {"type":"move","pos":"solto","g":"","top":-1,"dist":1,"side":0,
		"cage":space>0.84,"space":space,"move":"cortar","mover":0,"angle":-0.24,
		"lane":lane,"stamina":[0.92,0.79],"r":1,"t":4.6}
	if zone != "":
		beat.type = "golpe"
		beat.z = zone
		beat.hit = defense == ""
		beat.k = {"head":"jab","body":"direto_corpo","leg":"chute_baixo"}[zone]
		beat.def = defense
		beat.dmg = 0.33 if beat.hit else 0.0
		beat.quality = 0.81
	return beat


func _path(s: FightStage2D, hz: int, zone: String, wall := false, defense := "", tired := false) -> Vector4:
	var r := Response.new()
	var beat := _beat(zone,0.94 if wall else 0.0,0.36,defense)
	r.observe(beat)
	var early := 0.0
	for k in hz/2:
		r.tick(1.0/hz,beat,s.rigs,s._duel,[2.1,0.0],[0.0,0.84 if tired else 0.0],1.0,true)
		if k+1 == hz/10:
			early = r.guard[1].x
	_check(r.guard[0].is_zero_approx(),"Quem tomou a iniciativa não deve reagir à própria aproximação")
	_check(early>0.0 and early<r.guard[1].x,"Tempo de leitura")
	var cover := r.guard[1].y if zone == "head" else (r.guard[1].w if zone == "leg" else r.guard[1].z)
	return Vector4(cover, r.advance.y, r.lane, early)


func _repeat(s: FightStage2D, hz: int, zone: String) -> float:
	var same := Response.new()
	var mixed := Response.new()
	var hit := _beat(zone,0.0,0.0)
	var other := _beat("head" if zone != "head" else "body",0.0,0.0)
	var axis := int({"head":1,"body":2,"leg":3}[zone])
	for i in 3:
		same.observe(hit)
		mixed.observe(other if i == 1 else hit)
		for frame in hz/2:
			for r: Response in [same,mixed]:
				r.tick(1.0/hz,hit,s.rigs,s._duel,[0.0,0.0],[0.0,0.0],0.0,true)
		if i == 0:
			_check(same._pattern[1].is_zero_approx(),"Primeiro contato sem previsão")
	var cover := same.guard[1][axis]
	_check(cover > mixed.guard[1][axis] + 0.025 and cover < 1.0, "Ajuste de guarda por repetição em " + zone)
	_check(same.guard[0].is_zero_approx(), "Somente o defensor aprende o padrão")
	for frame in 8*hz:
		same.tick(1.0/hz,hit,s.rigs,s._duel,[0.0,0.0],[0.0,0.0],0.0,true)
	_check(same.guard[1][axis]<0.012,"Relaxamento da guarda")
	mixed.reset()
	mixed.observe(hit)
	_check(mixed._pattern[1].is_zero_approx() and mixed.guard[1].is_zero_approx(),"Reinício da leitura")
	return cover


func _response(s: FightStage2D) -> void:
	for zone in ["head","body","leg"]:
		var ref := _repeat(s,30,zone)
		for hz in [60,120]:
			_check(absf(ref-_repeat(s,hz,zone)) < 0.027,"Leitura por frequência")
	var prior := Vector4.ZERO
	for hz in [30,60,120]:
		var caught := _path(s,hz,"head")
		var tired := _path(s,hz,"head",false,"",true)
		var blocked := _path(s,hz,"head",false,"block")
		var slipped := _path(s,hz,"head",false,"slip")
		var pinned := _path(s,hz,"head",true)
		_check(caught.x>blocked.x*2.0 and blocked.x>0.08 and slipped.x==0.0,"Acerto, bloqueio e esquiva")
		_check(caught.w>tired.w+0.03,"Fadiga atrasa a leitura")
		_check(caught.y < -0.29 and absf(pinned.y)<0.0001 and pinned.z>0.16,"Na grade o recuo vira saída lateral")
		_check(slipped.z>0.05,"Pivô após sair da linha")
		if hz != 30:
			_check(caught.distance_to(prior)<0.055,"Integração em frequências diferentes")
		prior = caught
		print("%d Hz · proteção cabeça %.3f · bloqueio %.3f · esquiva %.3f · recuo %.3f · grade %.3f" % [hz,caught.x,blocked.x,slipped.x,caught.y,pinned.z])
	var guard := Vector4(0.92,0.0,0.0,0.0)
	var boxer := Gesture.new()
	var grappler := Gesture.new()
	var outside := Gesture.new()
	boxer._regroup("boxe",guard,false,0.53,0.2)
	grappler._regroup("wrestler",guard,true,0.53,0.2)
	outside._regroup("karate",guard,false,0.53,0.2)
	_check(boxer.shell>0.2 and grappler.tilt>0.1 and outside.tilt<0.0,"Pêndulo, troca de nível e retirada")
	var leg := Gesture.new()
	var body := Gesture.new()
	leg._regroup("boxe",Vector4(0,0,0,0.8),false,0.0,0.0)
	body._regroup("boxe",Vector4(0,0,0.8,0),false,0.0,0.0)
	_check(leg.transfer < -0.24 and leg.chamber==0.0 and body.front.y>0.16,"Perna e costela")


func _walk(spatial: bool, film: bool) -> Array:
	var s := _actor()
	var dt := 1.0/60.0
	if film:
		s.custom_minimum_size = Vector2.ZERO
		s.size = Vector2(root.size)
		s.set_scorebug({"a":a.last.to_upper(),"b":b.last.to_upper(),"rounds":3})
		if spatial:
			var arena := FightView3D.new()
			arena.setup(s,s._org,s.logo)
			arena.size = Vector2(root.size)
			root.add_child(arena)
		else:
			root.add_child(s)
		await process_frame
		s.set_process(false)
	else:
		s.spatial_view = spatial
	var events := {0:_beat("",0.08,0.42),54:_beat("head",0.18,0.41),134:_beat("body",0.41,0.13),
		195:_beat("",0.72,-0.26),245:_beat("head",0.91,-0.43,"slip"),318:_beat("",0.49,-0.78)}
	var saved := events.duplicate(true)
	var sampled := []
	var before := {}
	var after := {}
	var armed := false
	for index in 390:
		if events.has(index):
			s.add_beat(events[index])
		s._process(dt)
		if film:
			s.set_clock(1,Fmt.clock(300.0-index*dt))
			if index%2==1:
				await process_frame
			if index==120:
				var pic := root.get_texture().get_image()
				_check(not pic.is_empty() and not pic.is_invisible(),"Quadro visível")
				var top := pic.get_pixel(0,0)
				var lit := 0
				for u in 20:
					if pic.get_pixel(pic.get_width()*u/20,pic.get_height()/2) != top:
						lit += 1
				_check(lit>6,"A câmera deve cobrir a janela do filme")
		if index%4==0:
			sampled.append([s.footwork_line(), s._response.guard[1], s._response.lane])
		if index==100:
			before = s._frame(dt)
		if index==101:
			after = s._frame(dt)
		if s._response.guard[1].y>0.12 and s._response.guard[1].z>0.24:
			armed = true
		for actor: Rig2D in s.rigs:
			_check(absf(actor.px)<FightStage2D.ARENA,"Atleta fora da grade")
	_check(armed,"O corpo protege mais de uma região")
	_check(events==saved,"Os eventos do motor não podem ser modificados")
	_check(s._stat[0].a==3 and s._stat[0].g==2 and s._stat[1].a==0,"As leituras nunca entram no placar")
	if not film:
		_check(before.motion.has("read_b") and after.motion.has("read_b"),"Registro da guarda")
		if before.motion.has("read_b") and after.motion.has("read_b"):
			var first: Vector4 = before.motion.read_b
			_check(first.y>0.24 and first.z==0.0,"Lance seguinte ainda desconhecido")
			s._apply_frame(before,after,0.5,true)
			_check(s._motion_replay.read_b.is_equal_approx(first.lerp(after.motion.read_b,0.5)),"Retorno interpolado")
			s._apply_frame(before)
			_check(s._motion_replay.read_b==first,"Retorno integral")
		AppSettings.reduce_motion = true
		s._process(dt)
		_check(s.motion_cue().is_empty() and s._response.guard[1].is_zero_approx(),"Movimento reduzido")
		AppSettings.reduce_motion = false
		s.free()
	return sampled


## Giro da dupla, leitura por região e saída lateral de um instante.
static func _track(at: Array) -> Array:
	var read: Vector4 = at[1]
	return [float(at[0].y), read.y, read.z, read.w, float(at[2])]


func _run() -> void:
	w.rng.seed = 19531
	a = FighterGenerator.make(w,"M77",75.0,29,false,"BRA")
	b = FighterGenerator.make(w,"M77",77.0,28,false,"CAN")
	a.first = "Lino"
	a.last = "Portella"
	b.first = "Ciro"
	b.last = "Dameron"
	a.base = "boxe"
	b.base = "karate"
	a.base2 = ""
	b.base2 = ""
	b.southpaw = true
	var seed_before := w.rng.state
	AppSettings.reduce_motion = false
	var args := OS.get_cmdline_user_args()
	if "--filme" in args:
		root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
		await _walk("--3d" in args,true)
	else:
		var s := _actor()
		_response(s)
		s.free()
		var first := await _walk(false,false)
		var next := await _walk(true,false)
		# Na luta 3D os dois guardam mais distância quando ninguém bate: a vista lateral encurta o
		# desenho. O giro, a guarda e a leitura do lance são os mesmos nas duas vistas, com um atraso: em
		# volume o golpe espera a passada que leva ao alcance e a dupla anda até a linha nova.
		_check(first.size()==next.size(),"Mesma duração nas duas vistas")
		var wider := 0.0
		var peak_flat := Vector4.ZERO
		var peak_deep := Vector4.ZERO
		for n in mini(first.size(),next.size()):
			var deep: Array = _track(next[n])
			var low: Array = _track(first[n])
			var high: Array = low.duplicate()
			for back in range(maxi(0,n-13),n):
				var past: Array = _track(first[back])
				for part in past.size():
					low[part] = minf(low[part],past[part])
					high[part] = maxf(high[part],past[part])
			var gap: float = next[n][0].x-first[n][0].x
			var nearest: float = first[n][0].x
			for back in range(maxi(0,n-13),n):
				nearest = minf(nearest,first[back][0].x)
			_check(next[n][0].x>nearest-0.06 and gap<1.4,"Distância da vista 3D")
			for part in deep.size():
				_check(deep[part]>low[part]-0.06 and deep[part]<high[part]+0.06,"%s igual nas duas vistas" % ["O giro","A leitura da cabeça","A leitura do corpo","A leitura da perna","A saída lateral"][part])
			if n > 0:
				_check(absf(next[n][0].y-next[n-1][0].y)<9.4*4.0/60.0,"A dupla gira na velocidade de quem pisa")
			peak_flat = peak_flat.max(first[n][1])
			peak_deep = peak_deep.max(next[n][1])
			wider = maxf(wider,gap)
		_check(Vector3(peak_flat.y,peak_flat.z,peak_flat.w).distance_to(Vector3(peak_deep.y,peak_deep.z,peak_deep.w))<0.02,"Mesma força de leitura nas duas vistas")
		_check(wider>0.5,"A luta 3D precisa de distância real")
	_check(seed_before==w.rng.state,"A transmissão não sorteia resultados")
	print("Leitura · %d verificações · %d falhas" % [checks, errors])
	quit(int(errors>0))
