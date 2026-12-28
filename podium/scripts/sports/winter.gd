extends Sport
## Esqui alpino e classificação do gigante paralelo. Os oito atletas fazem
## o mesmo percurso com a mesma física. Só o par em disputa ocupa as raias.
const Line = preload("res://scripts/sports/winter_line.gd")
const Rider = preload("res://scripts/sports/winter_edge.gd")
const Mountain = preload("res://scripts/venue/snow_course.gd")
const GearSet = preload("res://scripts/venue/alpine_gear.gd")
var course: Line
var venue := Mountain.new()
var riders: Array[Rider] = []
var equipment := {}
var shown: Array[int] = []
var past := PackedFloat64Array()
var stats: Array = []
var state := "prontos"
var attempt := 0
var attempts := 1
var ready_time := 0.0
var last_time := 0.0
var release := -1.0
var other := -1
var assisted := 0.0
var split := -1
var alert := 0.0
var angle := 0.0


func _setup() -> void:
	var dur := int(Save.opt("dur"))
	var discipline := str(ev.p.tipo)
	course = Line.new(discipline == "paralelo", dur, rng.seed, discipline)
	attempts = course.runs
	shown.append(me)
	for i in people.size():
		if i != me and (other < 0 or power(i) > power(other)):
			other = i
	if course.board and other >= 0:
		shown.append(other)
	past.resize(people.size())
	for i in people.size():
		A(i).visible = shown.has(i)
		if A(i).visible:
			var item := GearSet.new()
			item.build(self,A(i),course.board)
			equipment[i] = item
		else:
			A(i).position = course.point(-2.8, (i-4)*1.8)
	venue.build(self,course)
	hype_base = 0.14
	assisted = clampf(byd(0.48, 0.08, 0.0) + (ease_k()-1.0)*0.43,0,0.74)
	_reset()


func _reset() -> void:
	fim_t.clear()
	ready_time = 2.55
	release = -1
	split = -1
	alert = 0
	last_time = 0
	angle = 0
	decisivo = 0
	state = "prontos"
	riders.clear()
	for i in people.size():
		var lane := 0.0
		if course.board:
			lane = Line.LANE * (-1 if i == me else 1) * (-1 if attempt else 1)
		var skill := 0.48 * dom(i,"linha") + 0.52 * dom(i,"borda")
		var rider := Rider.new(course,lane,athlete_plan(i),dom(i,"largada"),skill,dom(i,"equilibrio"),dom(i,"resistencia"),rng.randf()*TAU)
		riders.append(rider)
		if shown.has(i):
			_pose(i)


func _play() -> void:
	state = "prontos"
	var headline := "DESCIDA ÚNICA" if attempts == 1 else "DESCIDA %d DE %d" % [attempt+1,attempts]
	var subtitle := "Entre as balizas  ·  Porta perdida +2,5 s"
	if course.board:
		subtitle = "Sua pista é a %s  ·  Porta perdida +2,5 s" % ("vermelha" if attempt == 0 else "azul")
	hud.say(headline,subtitle,Hud.GOLD,1.6)
	cam.tele = 1.12
	_camera()
	cam.cut(cam.pos,cam.at,cam.zoom)


func _second() -> void:
	cine.troca()
	attempt += 1
	# Mesma extensão e desnível para todos. No paralelo há troca de pista.
	if not course.board:
		for j in course.gates.size():
			course.gates[j].y *= -1
		venue.set_gates(self,course)
	_reset()
	_play()


func _tick(dt: float) -> void:
	venue.tick(dt)
	if state == "intervalo":
		return
	if state == "prontos":
		var was := ready_time
		ready_time -= dt
		for count: float in [1.65,1.10,0.55]:
			if ready_time <= count and was > count:
				Sfx.play("bipe")
		if Ctl.hit("a"):
			release = ready_time
		if ready_time > 0:
			for i in shown:
				_pose(i)
			_camera()
			return
		dt = -ready_time
		state = "prova"
		for i in riders.size():
			var kick := clampf(dom(i,"largada") * 0.79 + rng.randf_range(-0.06,0.19),0,1)
			if i == me:
				kick = 1.0 - smoothstep(0.09,0.30*ease_k(),absf(release))
			riders[i].start(kick)
		Sfx.play("buzina",0.68)
		if absf(release) < 0.1:
			hud.pop("ÓTIMA SAÍDA",Hud.TEAL)
	var mine := riders[me]
	var before := mine.next
	var knocks := mine.incidents
	var arriving := mine.done < 0
	for i in riders.size():
		var u := riders[i]
		if i != me:
			_cpu(u,dt)
		else:
			if u.clock <= 0.21 and Ctl.hit("a") and release < -0.5:
				u.speed += 1.25 * (1.0-smoothstep(0.03,0.21,u.clock))
				release = 0.0
			var steering := Ctl.dir.x
			if assisted > 0.0 and not Ctl.bot_on:
				steering = lerpf(steering,u.guide(),assisted*(1-0.72*absf(steering)))
			u.plan = game_plan
			u.advance(dt,steering,Ctl.held("a") or Ctl.dir.y > 0.51,Ctl.held("b") or Ctl.dir.y < -0.51)
		if shown.has(i):
			_pose(i)
	_camera()
	alert = maxf(0,alert-dt)
	if mine.incidents > knocks:
		cam.shake = 0.21
		Sfx.play("skate_bate",0.48,0.71)
		hud.pop("SOLTE A BORDA",Hud.CORAL)
	elif mine.next > before:
		_crossed(mine,before)
	if mine.done >= 0 and arriving:
		last_time = t
		cheer(0.88 if not mine.misses else 0.63)
		Sfx.play("buzina",0.45,1.21)
		hud.say("CHEGADA",Sport.fmt_time(mine.done) + "  ·  %d portas limpas" % (mine.next-mine.misses),Hud.TEAL,1.7)
	decisivo = smoothstep(course.finish-2*course.gap,course.finish,mine.s)
	hype_base = 0.14 + 0.66 * decisivo
	if mine.done >= 0 and t-last_time > 2.6:
		_complete()


func _cpu(u: Rider, dt: float) -> void:
	var turn := u.guide()
	var limit := 0.38 + 0.54 * u.line
	var target := course.entry_speed + 3.85*u.line
	var compact := absf(turn) < limit and u.speed < target + 0.8
	var cautious := absf(turn) > 0.65 and u.speed > target
	u.advance(dt,turn,compact,cautious)


func _crossed(u: Rider, gi: int) -> void:
	split = gi
	alert = 1.0
	if absf(u.last_clear) < 0.27:
		venue.contact(gi,u.lane,u.x < course.gates[gi].y)
		Sfx.play("trave",0.22,1.68)
		cam.shake = 0.055
	if u.last_clear < 0:
		hud.pop("+2,5 s",Hud.CORAL)
		Sfx.aww(0.46)
	elif gi % 4 == 3:
		Sfx.play("ok",0.30,1.14)
		cheer(0.41)
	note("porta %d  folga %.2f m  %.1f km/h" % [gi+1, u.last_clear, u.speed*3.6])


func _complete() -> void:
	var u := riders[me]
	stats.append({"tempo":u.done,"perdidas":u.misses,"portas":u.next,"pico":u.peak,"rede":u.incidents})
	var rows: Array = []
	for i in riders.size():
		var p := riders[i]
		# Se a câmera terminou a tomada e alguém ainda corre, completar a mesma
		# simulação. Não penalizar quem chega depois nem sortear sua classificação.
		while p.done < 0:
			_cpu(p,1.0/60.0)
		past[i] += p.done
		rows.append({"p":P(i),"valor":past[i],"txt":Sport.fmt_time(past[i])})
	state = "intervalo"
	if attempt + 1 < attempts:
		cine.next_match(_second)
		return
	state = "fim"
	finish(Sport.rank(rows,true),1.6)


func halfway() -> bool:
	return not riders.is_empty() and riders[me].s > course.finish * 0.5


func winter_rows() -> Array:
	var rows := []
	var total := 0
	var missed := 0
	var peak := 0.0
	var stumbles := 0
	for j in stats.size():
		var a: Dictionary = stats[j]
		total += int(a.portas)
		missed += int(a.perdidas)
		stumbles += int(a.rede)
		peak = maxf(peak,a.pico)
		if stats.size() > 1:
			rows.append(["Descida %d" % (j+1),Sport.fmt_time(a.tempo)])
	rows.append(["Desnível", "%d m" % roundi(course.height(0))])
	rows.append(["Portas limpas", "%d de %d" % [total-missed,total]])
	rows.append(["Penalização", Sport.num(missed*Line.PENALTY,1) + " s"])
	rows.append(["Saídas para a rede",str(stumbles)])
	rows.append(["Velocidade máxima", Sport.num(peak*3.6,1) + " km/h"])
	return rows


func _pose(i: int) -> void:
	var a := A(i)
	var u := riders[i]
	var heading := atan2(u.vx,maxf(u.speed,3.0))
	var tilt := atan(course.gradient(u.s))
	if i == me:
		angle = heading
	var frame := Basis(Vector3.RIGHT,-tilt) * Basis(Vector3.UP,PI-heading)
	a.transform = Transform3D(frame,course.point(u.s,u.x+u.lane))
	var k := a.hip_h/0.95
	var low := u.tuck
	var edge := u.lean
	if not course.board:
		# Na inversão da curva o quadril passa sobre os esquis antes de
		# voltar a inclinar. Sem apoio, o tronco fica mais perto do eixo.
		var engaged := smoothstep(0.0,0.30,u.edge*edge)
		edge *= lerpf(0.55,1.0,engaged) * (1.0 - 0.26*smoothstep(0.05,0.73,u.slip))
	var unstable := smoothstep(0.05,0.73,u.slip)
	var recover := smoothstep(1.15,2.44,u.since_finish()) if u.done >= 0 else 0.0
	var prepare := smoothstep(0.1,2.45,2.55-ready_time) if state == "prontos" else 0.0
	var effort := 0.78*low + 0.24*absf(edge) + 0.35*u.brake + 0.62*prepare
	var sway := sin((t+u.style)*4.0) * 0.009
	var flex := 0.81 - 0.167*effort - 0.155*unstable + 0.07*recover + sway
	flex -= (u.pressure - 1.0) * 0.105 * (1.0 - recover)
	var hip := Vector3(-0.235*edge,flex,-0.106 - 0.114*effort)
	var reach := 0.37 + 0.22*absf(edge) + 0.16*unstable - 0.13*low
	var hand := 1.04 - 0.12*effort + 0.13*prepare
	var yaw := 58.0 if course.board else 0.0
	var turn := rad_to_deg(heading)
	if course.panels:
		var tuck := low * smoothstep(10.0, 23.0, u.speed) * (1.0 - 0.58 * absf(edge))
		reach = lerpf(reach, 0.145, tuck)
		hand += 0.11 * tuck
		hip.y -= 0.055 * tuck
		effort += 0.24 * tuck
	var r := {
		"rot":Vector3(8.0 + 7*effort,yaw,-edge*8.0),
		"spine":Vector3(14.0 + 21*effort + 12*unstable,-yaw*0.47 + turn*0.36,-edge*7.0),
		"head":Vector3(-14.0 - 21*effort - 5*unstable,-yaw*0.45 + turn*0.31,edge*9.0),
	}
	if course.board:
		hip.z *= 0.52
		hip.x -= 0.044
		r["hl"] = Vector3(0.31 + 0.21*edge,hand+edge*0.19,-0.46 - 0.19*unstable)*k
		r["hr"] = Vector3(-reach*0.54,hand-edge*0.19,0.50 + 0.17*unstable)*k
		a.grip = [0.26,0.28]
	else:
		var press := sin(clampf(u.clock/0.46,0,1)*PI) if state == "prova" else 0.0
		var front := 0.38 + prepare*0.07 - 0.52*press + 0.18*low
		r["hl"] = Vector3(reach,hand+0.15*edge,front + 0.125*edge)*k
		r["hr"] = Vector3(-reach,hand-0.15*edge,front - 0.125*edge)*k
		a.grip = [0.92,0.92]
	r["hip"] = hip*k
	if u.done >= 0.0:
		_festeja(i, a, r)
	equipment[i].stance(r,u)
	a.set_rig(r,0.0)


var fim_t: Dictionary = {}          # atleta -> reação ao cruzar a linha


## Freou depois da linha: quem lidera ergue os bastões, quem ficou para trás apoia o peso e respira.
func _festeja(i: int, a: Athlete, r: Dictionary) -> void:
	if not fim_t.has(i):
		var frente := 0
		for j in riders.size():
			frente += int(j != i and riders[j].done >= 0.0 and past[j] + riders[j].done < past[i] + riders[i].done)
		fim_t[i] = 1.0 if frente == 0 else (0.5 if frente <= 1 else -0.5)
	var mood := float(fim_t[i])
	var elapsed := riders[i].since_finish()
	if mood >= 0.7:
		Reage.punho_no_ar(a, r, 0, elapsed, 0.9, 2.6, course.board)
		Reage.punho_no_ar(a, r, 1, elapsed, 0.8, 2.7, course.board)
	elif mood >= 0.3:
		Reage.punho_no_ar(a, r, 1, elapsed, 0.9, 1.2)
	else:
		Reage.desanimo(r, elapsed, 0.7)


## O resultado saiu: quem ainda desce completa a pista e todos seguem em cena.
func _after(dt: float) -> void:
	super._after(dt)
	if not Sport.draw_anim or state != "fim":
		return
	for i in shown:
		if i == me or riders[i].done >= 0.0:
			riders[i].advance(dt, 0.0, false, true)
		else:
			_cpu(riders[i], dt)
		_pose(i)


func _after_pose(dt: float) -> void:
	for i in shown:
		equipment[i].update(riders[i],dt)


func _intro_cam(u: float) -> void:
	var x := riders[me].lane
	cam.to(course.point(lerpf(13,5,u), x + lerpf(5.0,2.1,u),lerpf(10,3.4,u)),course.point(0,x,1.0),42,3.5)


func _camera() -> void:
	var u := riders[me]
	var x := u.lane + u.x
	var focus_x := u.lane + 0.87*u.x + u.vx*0.09
	var speed := smoothstep(4.0,18.0,u.speed)
	if TvCam.mode == 6:
		# A câmera baixa tem de subir junto com a encosta atrás do atleta.
		cam.to(course.point(u.s-3.18,x,1.85),course.point(u.s+0.38,focus_x,1.03),54,12.0)
		return
	if course.board and other >= 0 and TvCam.mode in [0,2,5,7]:
		# Nos duelos próximos a lente inclui a segunda raia. Se a diferença
		# aumentar a câmera volta de forma contínua para a linha do jogador.
		var rival := riders[other]
		var together := 1.0 - smoothstep(3.0,11.0,absf(u.s-rival.s))
		var center := (x+rival.lane+rival.x)*0.5
		var span := absf(x-center)
		var focus_x2 := lerpf(focus_x,center,0.88*together)
		var dist := 5.75 + together*(span*0.47+0.6)
		var away := course.point(u.s-dist,lerpf(x,center,together),3.10 + 1.42*together)
		cam.to(away,course.point(u.s+2.24,focus_x2,0.76),53.0+4.0*together,9.75)
		return
	var fast := smoothstep(16.0, 36.0, u.speed)
	var distance := 5.10 + 0.64*speed + 2.85*fast
	var rear := course.point(u.s-distance, x - u.x*0.18, 2.55 + 0.67*speed + 1.40*fast)
	var focus := course.point(u.s+2.65+4.35*fast,focus_x,0.8)
	cam.to(rear,focus,51.0 + 4.0*speed,10.8)


func _chase() -> Array:
	if phase == "intro" or riders.is_empty():
		return []
	return [A().position,PI - angle*0.48,3.36,3.21]


func _eyes() -> Array:
	if phase == "intro" or riders.is_empty():
		return []
	return [A(),PI-angle*0.62,-atan(course.gradient(riders[me].s))-0.095]


func _hud(h: Hud) -> void:
	if phase == "intro" or riders.is_empty():
		return
	var u := riders[me]
	var elapsed := u.done if u.done >= 0 else u.clock + Line.PENALTY*u.misses
	var v := Vector2(u.vx,u.speed).length()
	h.clock(Sport.fmt_time(elapsed),"%d km/h  ·  +%s s" % [roundi(v*3.6), Sport.num(Line.PENALTY*u.misses,1)])
	var rows := []
	for i: int in (shown if course.board else [me]):
		var q := riders[i]
		var mark := "%d / %d" % [q.next-q.misses,course.gates.size()]
		if q.done >= 0:
			mark = Sport.fmt_time(past[i] if state in ["intervalo", "fim"] else past[i] + q.done)
		rows.append({"p":P(i),"valor":q.s,"txt":mark})
	h.board("Portas limpas" + ("  ·  %dª descida" % (attempt+1) if attempts > 1 else ""),rows)
	if phase != "play" or u.done >= 0:
		return
	var mid := h.W*0.5
	var gate_color := Mountain.BLUE if venue.blue(u.next, u.lane) else Mountain.RED
	var prompt := "CHEGADA"
	if u.next < course.gates.size():
		var g := course.gates[u.next]
		prompt = "PORTA %02d   /   %02d    ·    %d m" % [u.next+1,course.gates.size(),ceili(g.x-u.s)]
		var marker := course.point(g.x,g.y+u.lane,1.93)
		if not cam.is_position_behind(marker) and state == "prova":
			var p := cam.unproject_position(marker) * (Vector2(h.W,h.H)/h.get_viewport_rect().size)
			h.draw_polyline(PackedVector2Array([p+Vector2(-14,-9),p+Vector2(0,3),p+Vector2(14,-9)]),Hud.GOLD,5,true)
	if state == "prontos":
		prompt = "PREPARAR" if ready_time > 1.65 else "LARGADA   ·   %d" % ceili(ready_time/0.55)
		gate_color = Hud.NAVY
	h.slab(Rect2(mid-168,44,336,46),gate_color,9)
	h.text(Vector2(mid,67),prompt,25,Hud.WHITE,"destaque")
	if split >= 0 and alert > 0.0:
		var msg := "PORTA PERDIDA" if u.last_clear < 0 else Sport.fmt_time(u.splits[split])
		h.slab(Rect2(mid-110,99,220,35),Hud.NAVY,8)
		h.text(Vector2(mid,116),msg,21,Hud.CORAL if u.last_clear < 0 else Hud.WHITE,"destaque")
	h.rect(Rect2(mid-164,h.H-145,328,60),Color(Hud.NAVY,0.86),8)
	h.text(Vector2(mid,h.H-127),"Pressão na borda",23,Hud.WHITE,"texto_forte")
	h.bar(Rect2(mid-150,h.H-108,300,12),clampf(u.grip_ratio,0,1),Hud.CORAL if u.slip>0.1 else Hud.TEAL)
	if state == "prontos":
		h.hint("{a} no sinal para impulsionar a saída",h.H-50,23)
	else:
		h.hint("{left}{right} troca de borda  ·  {a} agacha para ganhar velocidade  ·  {b} freia",h.H-50,23)


func _bot(_dt: float) -> void:
	Ctl.bot_dir = Vector2.ZERO
	Ctl.bot_btn = {}
	if riders.is_empty() or riders[me].done >= 0:
		return
	if state == "prontos":
		Ctl.bot_btn["a"] = ready_time < 0.08
		return
	var u := riders[me]
	var steer := u.guide()
	Ctl.bot_dir.x = steer
	Ctl.bot_btn["a"] = absf(steer) < 0.74
	Ctl.bot_btn["b"] = absf(steer) > 0.68 and u.speed > (course.entry_speed + (3.6 if course.board else 2.5))
