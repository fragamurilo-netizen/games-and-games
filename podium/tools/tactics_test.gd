extends Node
## Isola os comandos novos da navegação e da dificuldade do robô.
var bad := 0
var checks := 0


func test(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		print("FALHOU ", what)
		bad += 1


func _ready() -> void:
	Ctl.defaults()
	for layout: String in ["futebol","boxe","tkd","basquete"]:
		Ctl.layout = layout
		var buttons := {}
		for key: String in Ctl.ACTIONS:
			var code := Ctl.button(key)
			test(not buttons.has(code), layout + " sem botão duplicado")
			buttons[code] = key
			for down: bool in [true,false]:
				var event := InputEventJoypadButton.new()
				event.pressed = down
				event.button_index = code
				Ctl.feed(event)
			Ctl.poll()
			test(Ctl.hit(key), layout + " lê " + key)
			Ctl.poll()
	Ctl.layout = "futebol"
	test(Ctl.button("x") == JOY_BUTTON_B and Ctl.button("l") == JOY_BUTTON_Y, "chute e passe em profundidade")
	Ctl.load_map({"botoes":{"x":JOY_BUTTON_A,"a":JOY_BUTTON_X}})
	test(Ctl.button("x")==JOY_BUTTON_A and Ctl.button("b")==JOY_BUTTON_B,"preferência sobre perfil")
	Ctl.layout = ""
	Ctl.defaults()
	Ctl.gesture(Vector2.RIGHT)
	test(Ctl.flick == Vector2.RIGHT, "inicia corte")
	Ctl.gesture(Vector2.RIGHT)
	test(Ctl.flick == Vector2.ZERO, "manter o analógico não repete corte")
	Ctl.gesture(Vector2.ZERO)
	Ctl.gesture(Vector2.DOWN)
	test(Ctl.flick.y == -1.0, "recuo após centralizar")
	Ctl.clear()
	for d: float in [3.0,6.0,10.0,16.0,24.0,30.0,38.0,45.0]:
		var normal := TeamSport.ground_pass(d,false)
		var fast := TeamSport.ground_pass(d,true)
		test(absf(normal.x*(1.0-exp(-normal.y*0.42))/0.42-d)<0.01, "velocidade de passe %dm" % int(d))
		test(fast.y < normal.y and fast.x <= 28.0, "passe adiantado %dm" % int(d))
	for label: String in ["futebol","basquete"]:
		var s: TeamSport = Basket.new() if label == "basquete" else TeamSport.new()
		s.kind = label
		s._rules()
		s.people = [{"forca":0.82}]
		var carrier := Mover.new(Athlete.new(),Vector3.ZERO)
		carrier.data = {"s":0,"gk":false}
		s.own = carrier
		s._cut(carrier, Vector3.LEFT)
		for frame in 26:
			s._step_cut(1.0/60)
			if frame == 13:
				test(carrier.data.has("cut") and carrier.data["cut"]["axis"].x < 0, "apoio lateral")
		test(not carrier.data.has("cut") and s.stats["dribles"][0] == 1, "fim do corte")
		s._cut(carrier,Vector3.FORWARD)
		test(carrier.data["cut"]["back"] and carrier.data["cut"]["axis"].z < -0.99, "recuo")
		carrier.a.free()
		s.free()
	test(DirtRace.slipstream(1.7,0.0)>0.98,"vácuo na roda")
	test(DirtRace.slipstream(2.0,1.0)==0 and DirtRace.slipstream(8,0)==0,"fora do vácuo")
	for ev: Dictionary in DB.sports:
		var series := preload("res://scripts/core/rivalry.gd").new()
		var people := Roster.make(ev, "BRA", 6)
		series.begin(people)
		var rival: Dictionary
		for p: Dictionary in people:
			if p["pais"] == series.country:
				rival = p
		var a := {"p":people[0], "txt":"1º", "valor":1.0}
		var b := {"p":rival, "txt":"2º", "valor":2.0}
		series.record([a,b])
		var next := Roster.make(ev,"BRA",6)
		test(series.prepare(next,6)!=6 and series.points==Vector2i(1,0),"mesmo rival "+str(ev["id"]))
		series.record([b,a])
		test(not series.complete() and series.points==Vector2i(1,1), "decisão")
		a["txt"] = "DQ"
		series.record([a,b])
		test(series.complete() and series.points==Vector2i(1,2),"desclassificação")
	print("Comandos e séries · %d verificações · %d falhas" % [checks, bad])
	get_tree().quit(1 if bad else 0)
