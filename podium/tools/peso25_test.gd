extends Node3D
## Replica o teste de partida com animação desde a entrada ou apenas
## na janela de 1,5 s anterior ao instante da captura.
const Lift := preload("res://scripts/sports/lifting.gd")
const DT := 1.0/60.0
var photo_t := INF       # 0,5 s depois de o jogador ter a primeira tentativa validada; quem acha é a passada contínua
var checks := 0
var bad := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		bad += 1
		print("FALHA ",label)


func _ready() -> void:
	Save.dry = true
	Cast.stub = false
	_holds()
	var normal := _trial(true)
	var photo := _trial(false)
	check(normal == photo,"mesma tentativa e resultado")
	print("Contato no levantamento · %d verificações · %d falhas" % [checks,bad])
	get_tree().quit(int(bad > 0))


func _holds() -> void:
	var s := Lift.new()
	for pair: Array in [[Lift.SQUAT_OH,Lift.STAND_OH],[Lift.SQUAT_FR,Lift.STAND_FR],
			[Lift.DIP,Lift.SPLIT],[Lift.DIP,Lift.PJ],[Lift.POWER,Lift.EXTEND]]:
		var a: Dictionary = pair[0]
		var b: Dictionary = pair[1]
		s._go([[0.0,a],[0.6,a],[1.2,b],[9.0,b]])
		var exact := true
		var bounded := true
		for i in 541:
			s.seq_t = i * DT
			var r := s._seq_pose()
			if i <= 36 or i >= 72:
				exact = exact and r == (a if i <= 36 else b)
			for key: String in ["hip","fl","fr"]:
				var start: Vector3 = a[key]
				var end: Vector3 = b[key]
				var pos: Vector3 = r[key]
				bounded = bounded and pos.distance_to(pos.clamp(start.min(end),start.max(end))) < 0.00001
		check(exact, "pausas com posição constante")
		check(bounded, "quadril e tornozelos dentro da transição")
	s.free()


func _trial(continuous: bool) -> Array:
	var ev := Roster.event("peso_m")
	var tag := "contínuo" if continuous else "captura"
	Sport.draw_anim = true
	var hud := Hud.new()
	var s := Lift.new()
	add_child(s)
	add_child(hud)
	hud.sport = s
	hud.set_process(false)
	s.setup(ev,Roster.make(ev,"BRA",2),hud,79)
	Cast.wait(Cast.start(s.specs()))
	s.build()
	Ctl.clear()
	Ctl.bot_on = true
	Ctl.bot_pad = false
	Ctl.bot_gain = 9.0
	var worst := -INF
	var lowest := INF
	var snap := INF
	var found := false
	var sampled := 0
	for frame in 9000:
		Sport.draw_anim = continuous or s.t > photo_t - 1.5
		s.advance(DT,true)
		hud._process(DT)
		if continuous and photo_t == INF and s.cur == s.me and s.st == "valeu" and s.st_t >= 0.5:
			photo_t = s.t
		if s.t < photo_t - 0.75:
			continue
		if s.t > photo_t + 1.15:
			break
		var a := s.A()
		var sole := Vector2(INF,INF)
		for side in 2:
			sole[side] = minf(a.sole_point(side,false).y,a.sole_point(side,true).y)-Lift.PY
		var near := minf(sole.x,sole.y)
		var at_frame := not found and s.t >= photo_t
		if at_frame:
			found = true
			snap = near
		if s.cur == s.me and s.st == "valeu":
			worst = maxf(worst,near)
			lowest = minf(lowest,near)
			sampled += 1
		if at_frame or (s.drop and frame%12 == 0):
			print("%s %.3f %s t=%.3f queda=%s modo=%d clipe=%s base=%.3f quadril=%.3f pés=(%.3f,%.3f) barra=%.3f" % [
				tag,s.t,s.st,s.st_t,s.drop,a.mode,a.clip,a.position.y,a.bone_pos(0).y,sole.x,sole.y,
				(s.bars[s.me] as Node3D).global_position.y if s.bars.has(s.me) else -1.0])
	print("%s · foto %.4f m · mínimo %.4f m · máximo %.4f m · %d quadros" % [tag,snap,lowest,worst,sampled])
	check(found and sampled > 20 and absf(snap) < 0.005, "pé junto à plataforma na foto " + tag)
	check(worst < 0.045 and lowest > -0.030, "mantém apoio na soltura " + tag)
	var result: Array = s.res[s.me].duplicate(true)
	Ctl.bot_on = false
	hud.free()
	s.free()
	return result
