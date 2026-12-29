extends Node
## Foto quando uma variável do esporte chega a um valor, sem precisar saber o relógio da prova.
## --ev=peso65_m --quando="st=puxa/0.3,st=equilibra/0.4,mi=3/1.0" --out=/tmp/x   Cada foto é variável=valor/atraso em segundos.
## Acrescente /eu para só valer na vez do jogador (cur == me) e +N para pular as N primeiras vezes: "st=puxa/0.3/eu+1".
var hud: Hud


func _ready() -> void:
	var a := {}
	for s in OS.get_cmdline_user_args():
		if "=" in s:
			a[s.get_slice("=", 0).trim_prefix("--")] = s.substr(s.find("=") + 1)
	Gfx.apply(int(a.get("nivel", 1)))
	var id := str(a["ev"])
	var ev := Roster.event(id)
	Sport.draw_anim = false
	hud = Hud.new()
	var s: Sport = (load("res://scripts/sports/%s.gd" % ev["script"]) as Script).new()
	add_child(s)
	add_child(hud)
	hud.sport = s
	hud.set_process(false)
	var sd := int(a.get("sd", 1))
	s.setup(ev, Roster.make(ev, str(a.get("pais", "BRA")), sd), hud, sd + 77)
	Cast.wait(Cast.start(s.specs()))
	Sport.draw_anim = true
	s.build()
	Ctl.clear()
	Ctl.bot_on = true
	Ctl.bot_gain = 9.0
	var fim := [false]
	s.finished.connect(func(_r: Array) -> void: fim[0] = true)
	var shots := Array(str(a["quando"]).split(","))
	var k := 0
	var dentro := false
	var t0 := 0.0
	var vezes := 0
	var tt := 0.0
	while not fim[0] and k < shots.size() and tt < float(a.get("max", 400)):
		s.advance(1.0 / 60.0, true)
		hud._process(1.0 / 60.0)
		tt += 1.0 / 60.0
		if s.phase == "intro":
			continue
		var q := str(shots[k]).split("/")
		var mod := q[2] if q.size() > 2 else ""
		var pula := int(mod.get_slice("+", 1)) if "+" in mod else 0
		var ok: bool = str(s.get(q[0].get_slice("=", 0))) == q[0].get_slice("=", 1) and (not mod.begins_with("eu") or s.get("cur") == null or int(s.get("cur")) == s.me)
		if ok and not dentro:
			t0 = tt
			vezes += 1
		dentro = ok
		if ok and vezes > pula and tt - t0 >= float(q[1]):
			hud.queue_redraw()
			for z in 2:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_jpg("%s_%s_%d.jpg" % [a.get("out", "/tmp/e"), id, k], 0.88)
			print("foto %d %s aos %.1f s" % [k, shots[k], s.t])
			k += 1
			dentro = false
			vezes = 0
	OS.kill(OS.get_process_id())
