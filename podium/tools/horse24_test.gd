extends Node
## Exercita o percurso real sem gráfico, inclusive o retorno após recusa.
var checks := 0
var errors := 0


func check(value: bool, reason: String) -> void:
	checks += 1
	if not value:
		print("Hipismo · ",reason)
		errors += 1


func _ready() -> void:
	Save.dry = true
	Cast.stub = true
	Sport.draw_anim = false
	Ctl.clear()
	Ctl.bot_on = true
	for event: String in ["hip_saltos","hip_cce"]:
		var ev := Roster.event(event)
		var h := Hud.new()
		var s := Equestrian.new()
		add_child(h)
		add_child(s)
		h.sport = s
		h.visible = false
		h.set_process(false)
		s.setup(ev,Roster.make(ev,"BRA",2),h,78)
		Cast.wait(Cast.start(s.specs()))
		s.build()
		s._play()
		var f: Dictionary = s.fences[0]
		s.s = float(f.s) - 0.82
		s.v = 6.2
		s._course(1.0/60.0)
		check(s.state == "recusa",event+" primeira recusa")
		_recover(s,false)
		check(s.nxt == 0 and s.s < float(f.s)-7.0,event+" retomar antes da vara")
		s.s = float(f.s)-0.81
		s._course(1.0/60.0)
		_recover(s,true)
		check(s.nxt == 1 and s.s > float(f.s),event+" contornar pela lateral")
		f = s.fences[1]
		s.v = 5.0
		var close := s._ideal(f)
		s.v = 7.0
		check(s._ideal(f) > close,event+" marca acompanha a passada")
		s.s = float(f.s)-s._ideal(f)
		s._take_off(f,0.0)
		var needed := sqrt(8.0 * s._rise(f) / 9.81)
		var elapsed := 0.0
		var apex := 0.0
		var stable := true
		s.pace = s.vmin
		while not s.jmp.is_empty() and elapsed < 2.0:
			s._course(1.0/120.0)
			elapsed += 1.0/120.0
			stable = stable and is_equal_approx(s.v,7.0)
			apex = maxf(apex,s.horse.jh)
		check(stable and absf(elapsed-needed)<0.009,event+" voo sem tração")
		check(absf(apex-s._rise(f))<0.001 and s.horse.jh == 0.0,event+" ápice e toque")
		s._course(1.0/60.0)
		check(s.v < 7.0 and s.landing > 0.0,event+" absorção na aterrissagem")
		s.free()
		h.free()
	print("Hipismo · %d verificações, %d falhas" % [checks,errors])
	get_tree().quit(1 if errors else 0)


func _recover(s: Equestrian, around: bool) -> void:
	var side := 0.0
	var step := 0.0
	for i in 350:
		var before := s.s
		s._course(1.0/60.0)
		step = maxf(step,absf(s.s-before))
		side = maxf(side,absf(s.bypass))
		if s.state != "recusa":
			break
	check(s.state == "percurso" and step < 0.06,"sem salto de posição")
	check((side > 3.0) == around and is_zero_approx(s.bypass),"trajeto lateral")
