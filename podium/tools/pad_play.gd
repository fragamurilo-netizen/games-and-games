extends Node
## Joga as provas só com sinais de controle: o robô decide, mas cada decisão vira alavanca, gatilho ou botão de um
## controle simulado e passa pela mesma leitura de quem joga de verdade (zona morta, folga, ombros e gatilhos).
## Prova que toda prova se joga e termina sem teclado nem mouse. --ev=a,b (padrão: todas)  --sd=1  --max=600
## Ao lado sai o resultado do robô lendo direto, para comparar. --so-controle pula essa comparação.
const DEV := 1
var hud: Hud
var used := {}


func _ready() -> void:
	Save.dry = true
	Cast.stub = true
	Sport.draw_anim = false
	Ctl.defaults()
	Ctl.dead = 0.18
	Ctl.stick_sens = 1.0
	var a := {}
	for s in OS.get_cmdline_user_args():
		if "=" in s:
			a[s.get_slice("=", 0).trim_prefix("--")] = s.get_slice("=", 1)
	var ids: Array = str(a["ev"]).split(",") if a.has("ev") else DB.sports.map(func(e: Dictionary) -> String: return e["id"])
	var bad := 0
	for id: String in ids:
		var r := await _run(id, true, int(a.get("sd", 1)), float(a.get("max", 600)))
		var q := "" if OS.get_cmdline_user_args().has("--so-controle") else "  | direto: " + str((await _run(id, false, int(a.get("sd", 1)), float(a.get("max", 600))))["txt"])
		if not r["ok"]:
			bad += 1
		print("%s %-20s controle: %s%s  | usou %s" % ["OK    " if r["ok"] else "FALHOU", id, r["txt"], q, r["usou"]])
	print("no controle: %d de %d provas terminaram" % [ids.size() - bad, ids.size()])
	get_tree().quit(1 if bad > 0 else 0)


func _run(id: String, real: bool, sd: int, mx: float) -> Dictionary:
	var ev := Roster.event(id)
	hud = Hud.new()
	var s: Sport = (load("res://scripts/sports/%s.gd" % ev["script"]) as Script).new()
	add_child(s)
	add_child(hud)
	hud.sport = s
	hud.set_process(false)
	s.setup(ev, Roster.make(ev, "BRA", sd), hud, sd + 77)
	Cast.wait(Cast.start(s.specs()))
	s.build()
	Ctl.clear()
	Ctl.bot_on = true
	Ctl.bot_real = real
	Ctl.pad = real
	Ctl.dev = DEV
	used = {}
	var res: Array = [null]
	s.finished.connect(func(r: Array) -> void: res[0] = r)
	var tt := 0.0
	while res[0] == null and tt < mx:
		if real:
			_send()
		Ctl.poll(1.0 / 60.0)
		s.step(1.0 / 60.0)
		hud._process(1.0 / 60.0)
		tt += 1.0 / 60.0
	var txt := "não terminou"
	if res[0] != null:
		for i in res[0].size():
			if res[0][i]["p"]["eu"]:
				txt = "%dº %s" % [i + 1, res[0][i]["txt"]]
	Ctl.clear()
	if real:
		_send()
	Ctl.bot_on = false
	Ctl.bot_real = false
	hud.queue_free()
	s.queue_free()
	Sfx.stop_loops()
	await get_tree().process_frame
	await get_tree().process_frame
	return {"ok": res[0] != null and txt != "não terminou", "txt": txt, "usou": " ".join(used.keys())}


## O que o robô quer neste passo, em sinais de controle.
func _send() -> void:
	for k: String in Ctl.ACTIONS:
		var on := bool(Ctl.bot_btn.get(k, false))
		if on:
			used[k] = true
		if Ctl.aiming and k in ["a", "b"]:
			# na mira, os gatilhos, como quem não larga a alavanca
			_axis(JOY_AXIS_TRIGGER_RIGHT if k == "a" else JOY_AXIS_TRIGGER_LEFT, 1.0 if on or (k == "b" and bool(Ctl.bot_btn.get("l", false))) else 0.0)
			continue
		var e := InputEventJoypadButton.new()
		e.device = DEV
		e.button_index = Ctl.PADS[k]
		e.pressed = on
		Input.parse_input_event(e)
	var d := Ctl.bot_dir.limit_length(1.0)
	if d != Vector2.ZERO:
		used["alavanca"] = true
		d = d.normalized() * (Ctl.dead + d.length() * (0.95 - Ctl.dead))
	_axis(JOY_AXIS_LEFT_X, d.x)
	_axis(JOY_AXIS_LEFT_Y, -d.y)
	# mira: a inclinação que dá este movimento, até o máximo que a alavanca alcança
	var m := Ctl.bot_aim / (Ctl.aim_k(9.0, 1.7 if get_children().any(func(n: Node) -> bool: return n is Sport and str(n.ev.get("script", "")) == "skeet") else 9.0) * 0.9 / 60.0)
	if m != Vector2.ZERO:
		used["mira"] = true
		var l := minf(m.length(), 1.0)
		var v := (-0.35 + sqrt(0.35 * 0.35 + 4.0 * 0.65 * l)) / 1.3
		m = m.normalized() * (Ctl.dead + v * (0.95 - Ctl.dead))
	_axis(JOY_AXIS_RIGHT_X, m.x)
	_axis(JOY_AXIS_RIGHT_Y, m.y)
	Input.flush_buffered_events()


func _axis(a: JoyAxis, v: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.device = DEV
	e.axis = a
	e.axis_value = v
	Input.parse_input_event(e)
