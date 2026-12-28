extends RefCounted
## Menus da sala e placar. Só o jogo pode carregar ou abandonar a arena.
const Link := preload("res://scripts/core/network_duel.gd")
const Picker := preload("res://scripts/ui/event_picker.gd")
const DUR := ["Curta", "Normal", "Longa", "Regulamentar"]
const DIF := ["Fácil", "Normal", "Difícil"]
const DIGITS := ["1","2","3","4","5","6","7","8","9",".","0","Apagar","Concluir"]
var net := Link.new()
var picker := Picker.new()
var page := "home"
var address := ""
var code := ""
var editing := -1
var typed := ""
var time_choice := 1
var level := 1
var local_address := ""


func open(g: Node) -> void:
	net.close()
	picker.setup(str(Save.d.opcoes.get("pais_livre","BRA")), "100m")
	editing = -1
	time_choice = clampi(int(Save.opt("dur")),0,3)
	level = clampi(int(Save.opt("dif")),0,2)
	page = "home"
	g._open("rede")


func _items() -> Array:
	if page == "home":
		return [["Criar sala",""],["Entrar com convite",""]]
	if page == "host":
		return picker.rows() + [["Duração", DUR[time_choice]],["Dificuldade", DIF[level]],["Abrir sala",""]]
	return [["Endereço IPv4", address if address != "" else "Digitar endereço"],["Convite", code if code != "" else "Seis dígitos"],["Conectar",""]]


func key_input(ev: InputEvent) -> bool:
	if editing < 0 or not ev is InputEventKey or not ev.is_pressed():
		return false
	var k := ev as InputEventKey
	if k.keycode == KEY_BACKSPACE:
		typed = typed.left(-1)
		return true
	if k.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		_accept()
		return true
	if k.keycode == KEY_V and k.ctrl_pressed:
		var raw := DisplayServer.clipboard_get().strip_edges()
		if raw.length() <= 15 and raw.replace(".", "").is_valid_int():
			typed = raw.left(15 if editing == 0 else 6)
		return true
	if k.unicode >= 48 and k.unicode <= 57 or k.unicode == 46:
		_digit(String.chr(k.unicode))
		return true
	return false


func _digit(s: String) -> void:
	if s == "Apagar":
		typed = typed.left(-1)
	elif s == "Concluir":
		_accept()
	elif s != "." or editing == 0:
		typed = (typed + s).left(15 if editing == 0 else 6)


func _accept() -> void:
	if editing == 0:
		address = typed
	else:
		code = typed
	editing = -1
	Ctl.release()


func _leave(g: Node) -> void:
	net.close()
	Save.end_session()
	g.mode = "livre"
	g.format = 0
	g._open("menu")
	g.sel = TelasInicio.lugar(g,"rede")
	g._backdrop()
	g._menu_sound()
	Ctl.release()


func tick_menu(g: Node, dt: float) -> void:
	if editing >= 0:
		if g._back():
			g.sel = editing
			editing = -1
			return
		if Ctl.hit("down") and g.sel in [10,11]:
			g.sel = 12
		elif g.sel == 12 and Ctl.hit("up"):
			g.sel = 10
		else:
			g.sel = g._nav(DIGITS.size(),g.sel,3)
		if g._ok():
			var at := editing
			_digit(DIGITS[g.sel])
			if editing < 0:
				g.sel = at + 1
		return
	if g._back():
		if page == "home" and net.state == Link.State.OFF:
			_leave(g)
		elif g.mode == "online":
			_leave(g)
		else:
			net.close()
			page = "home"
			g.sel = 0
		return
	if net.state != Link.State.OFF:
		if g._ok():
			if net.state == Link.State.LOST:
				if g.mode == "online":
					_leave(g)
					return
				net.close()
				g.sel = 0
			else:
				net.confirm()
		return
	var items := _items()
	g.sel = g._nav(items.size(),clampi(g.sel, 0, items.size()-1))
	var step := picker.direction(g, dt)
	var accept: bool = step == 0 and g._ok()
	match page:
		"home":
			if accept:
				page = "host" if g.sel == 0 else "join"
				g.sel = 0
		"host":
			if step != 0:
				if g.sel < 3:
					picker.shift(g.sel, step)
				elif g.sel == 3:
					time_choice = posmod(time_choice + step, 4)
				elif g.sel == 4:
					level = posmod(level + step, 3)
			if accept:
				if g.sel == 5:
					if net.create(picker.event(), picker.country().cod, time_choice, level):
						local_address = ""
						for ip in IP.get_local_addresses():
							if ip.contains(".") and not ":" in ip and not ip.begins_with("127.") and not ip.begins_with("169.254."):
								local_address = ip
								if ip.begins_with("192.168."):
									break
				else:
					g.sel += 1
		"join":
			if accept:
				if g.sel == 2:
					net.join(address,code)
				else:
					editing = g.sel
					typed = address if editing == 0 else code
					g.sel = 0


func start(g: Node) -> void:
	net.launch = false
	Save.set_session({"duelo_rede":true,"ritmo":1.0,"dif":net.level,"dur":net.duration,"edicao":0,"clima":0,"hora":0,"imped":true,"vantagem":true,"cartoes":1,"piso_tenis":0,"gramado":0,"disputa":0,"percurso":0})
	VidaAtleta.jogando = false
	g.base_ev = net.event
	g.ev = net.event.duplicate(true)
	g.mode = "online"
	g.format = 0
	g.route = null
	g._country = net.country
	g._draw_seed = net.draw_seed
	g._sport_seed = net.draw_seed
	g._last_plan = 0.0
	g._reference = PackedFloat32Array()
	g.people = Roster.make(g.ev, net.country, net.draw_seed)
	g.previous = ""
	g.attempt = net.round_id
	g._start_round()


func update(g: Node, dt: float) -> void:
	net.tick(dt)
	if net.state == Link.State.LOST and g.state not in ["rede","carrega"] and g.fade <= 0.0:
		g.paused = false
		g._clear_scene()
		Save.end_session()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		g._open("rede")
		Ctl.release()
	elif net.launch and g.state == "rede" and g.fade == 0.0:
		start(g)
	elif net.state == Link.State.PLAY and g.state == "espera":
		g.state = "prova"
		g.t = 0.0
		Ctl.release()
	elif net.state == Link.State.PLAY and g.sport != null:
		var s: Variant = g.sport
		if g.paused:
			net.pulse("pause",0)
		elif s is Duel:
			net.pulse("score", int(s.pts[0]),int(s.pts[1]))
		elif s.ev.script == "race_track" and not s.run.is_empty():
			net.pulse("meters",roundi(10.0 * float(s.run[s.me].get("s",0.0))))
		else:
			net.pulse("time", int(s.t))


func finish(g: Node, rows: Array) -> void:
	net.finish(rows, g.sport.report.games)
	g.paused = false
	Sfx.stop_loops()
	Save.end_session()
	g._open("rede")
	Ctl.release()
	Sfx.play("ui_ok")


func draw_live(h: Hud) -> void:
	var label := "Rival  ·  " + (net.remote_info if net.remote_info != "" else "ao vivo")
	var w := h.text_w(label,20,"titulo") + 44.0
	h.slab(Rect2(h.W-w-40,h.H*0.22,w,40),Color(Brand.INK,0.88),10)
	h.text(Vector2(h.W-w*0.5-40,h.H*0.22+20),label,20,Hud.TEAL,"titulo")


func draw(g: Node, h: Hud) -> void:
	Ui.shade(h, 0.94)
	var top := Ui.head(h,"Duelo online","Sala para dois jogadores   /   Conexão direta   /   UDP %d" % Link.PORT,"livre")
	if net.state == Link.State.OFF:
		if editing >= 0:
			_keypad(g,h,top)
			return
		var w := h.W * 0.43
		Picker.list_rows(g,h,_items(),5 if page == "host" else 0,top,w)
		var x := Ui.M+w+52
		var room := h.W-Ui.M-x
		h.text(Vector2(x,top+24),"COMO FUNCIONA",26,Hud.TEAL,"titulo",-1,0,room)
		var y := top + 65.0
		for line: String in ["Os dois recebem a mesma seleção e o mesmo sorteio. Cada um joga a própria tentativa ao mesmo tempo.", "Vence a melhor marca ou colocação. Em esportes de confronto, cada pessoa joga contra a IA. O placar do rival aparece ao vivo.", "A sala usa um IPv4 acessível pela rede local ou pela internet. Combine endereço e código em particular. Jogue com pessoas conhecidas."]:
			y += h.para(Vector2(x,y),line,22,room,Hud.WHITE,"texto") + 24.0
		Ui.foot(h,"{up}{down} escolhe     {left}{right} altera     {ok} confirma     {back} volta")
		return
	var x := h.W * 0.5
	var w := h.W - 2.0 * Ui.M
	var title := ""
	var line := ""
	var action := "{back} sair"
	match net.state:
		Link.State.LOST:
			title = "Sala encerrada"
			line = net.problem
			if net.match_data.complete():
				var mine := 0 if net.host else 1
				line = "Você   %s     /     Rival   %s     •     Série   %d × %d" % [net.match_data.ledger[mine].text,net.match_data.ledger[1-mine].text,net.match_data.points[mine],net.match_data.points[1-mine]]
			action = "{ok} voltar"
		Link.State.CONNECT, Link.State.VERIFY:
			title = "Conectando…"
			line = "Aguardando a confirmação da sala"
		Link.State.WAIT:
			title = "Convite  " + net.pin
			line = ("IPv4 local  " + local_address + "     /     " if local_address != "" else "") + "Aguardando o convidado"
			if net.problem != "":
				line = net.problem
		Link.State.LOBBY:
			title = "Dois jogadores conectados"
			line = "Rival pronto" if net.rival_ready else "Rival na sala"
			action = "{ok} confirmar presença     {back} sair"
		Link.State.BUILD, Link.State.HOLD:
			title = "Preparando a largada"
			line = "Aguardando o outro computador"
		Link.State.FINISH:
			var m := net.match_data
			var seat := 0 if net.host else 1
			title = "Aguardando o rival"
			action = "{back} encerrar o duelo"
			line = "Seu resultado   " + str(m.ledger[seat].text)
			if m.complete():
				title = "Empate" if m.winner < 0 else ("Vitória" if m.winner == seat else "Vitória do rival")
				line = "Você   %s     /     Rival   %s     •     Série   %d × %d" % [m.ledger[seat].text,m.ledger[1-seat].text,m.points[seat],m.points[1-seat]]
				action = "{ok} revanche     {back} sair"
				if net.rival_ready:
					line += "     •     Rival pronto"
	if net.ready:
		action = "Presença confirmada     •     {back} sair"
	h.text(Vector2(x,h.H * 0.40),title,61,Hud.WHITE,"cartaz",0,0,w)
	h.text(Vector2(x,h.H * 0.51),line,30,Hud.TEAL,"destaque",0,0,w)
	if net.state not in [Link.State.CONNECT,Link.State.VERIFY,Link.State.LOST] and not net.event.is_empty():
		h.text(Vector2(x,h.H*0.67),"%s   /   %s   /   %s" % [net.country, net.event.esporte, net.event.prova],28,Hud.WHITE,"titulo",0,0,w)
		h.text(Vector2(x,h.H*0.73),"Duração %s     •     %s     •     Assistências individuais    •    Fora da carreira" % [DUR[net.duration].to_lower(),DIF[net.level]],22,Hud.DIM,"texto",0,0,w)
	Ui.foot(h,action)


func _keypad(g: Node, h: Hud, top: float) -> void:
	var x := h.W*0.5
	var sy := minf(91.0,(h.H-top-154.0)/5.0)
	h.text(Vector2(x,top+25),("Endereço IPv4    " if editing == 0 else "Convite    ") + typed + "_",34,Hud.WHITE,"titulo")
	for i in DIGITS.size():
		var r := Rect2(x - 267 + (i % 3) * 178,top + 64 + floorf(i/3.0) * sy,528 if i == 12 else 172,sy-6)
		h.slab(r,Brand.CHALK if i == g.sel else Color(Hud.WHITE,0.12),10)
		h.text(r.get_center(),DIGITS[i],26,Brand.INK if i == g.sel else Hud.WHITE,"titulo")
		h.clickables.append([r,str(i)])
	Ui.foot(h,"{dir} escolhe     {ok} digita     {back} cancela     •     Enter conclui")
