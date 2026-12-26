extends Control
## Jogando como participante: necessidades, com quem falar, o que fazer, texto livre, decisões e provas.

const Kit = preload("res://scripts/reality/ui/kit.gd")
const Defs = preload("res://scripts/reality/sim/defs.gd")
const Minigame = preload("res://scripts/reality/trials/minigame.gd")
const Command = preload("res://scripts/reality/talk/command.gd")
const Acts = preload("res://scripts/reality/sim/acts.gd")
const Parse = preload("res://scripts/reality/talk/parse.gd")
## Ideias para quem abre a caixa e não sabe por onde começar.
const IDEIAS := ["subir na mesa e gritar que ninguém me segura", "ir até o jardim e deitar no chão", "imitar galinha", "apagar a luz e dar um susto em alguém", "dar um beijo na câmera", "bater panela para acordar todo mundo", "tocar violão na fogueira", "roubar comida da geladeira", "construir um foguete com o sofá", "chorar no canto", "pular na piscina de roupa", "convocar uma reunião e abrir meu voto", "fazer flexão", "puxar um coro com meu nome"]
const CATS := {"convivio": "Conviver", "humor": "Humor", "emocional": "Emoção", "conflito": "Conflito", "romance": "Romance", "estrategia": "Jogo", "fofoca": "Fofoca"}
const CCOL := {"convivio": "3ddc97", "humor": "ffc93c", "emocional": "8fb4ff", "conflito": "ff4d4d", "romance": "ff2e7e", "estrategia": "19e3ff", "fofoca": "c04dff"}
const NEEDS := ["fome", "sede", "sono", "higiene", "diversao", "social", "privacidade", "calma"]

var hud: Control
var g: Node
var s: RefCounted
var near := -1
var near_slot := -1
var target := -1
var _hint: PanelContainer
var _hint_l: Label
var _needs: Dictionary = {}
var _mood: Label
var _goal: Label
var _menu: PanelContainer
var _ask: Control
var _cat := "convivio"
var _act_cat := "corpo"
var _t := 0.0
var _auto: Button
var _seen_conv := -1


func setup(h: Control) -> void:
	hud = h
	g = h.g
	s = h.s
	mouse_filter = MOUSE_FILTER_IGNORE
	var b := PanelContainer.new()
	b.set_anchors_preset(PRESET_BOTTOM_LEFT)
	b.grow_vertical = GROW_DIRECTION_BEGIN
	b.offset_left = 24
	b.offset_bottom = -70
	b.add_theme_stylebox_override("panel", Kit.box(Color(Kit.NIGHT, 0.85), 14, 0, Kit.LINE, 10))
	add_child(b)
	var v := Kit.vbox(4)
	b.add_child(v)
	_mood = Kit.label("", 20, Kit.GOLD, Kit.HEAD)
	v.add_child(_mood)
	var gr := GridContainer.new()
	gr.columns = 4
	gr.add_theme_constant_override("h_separation", 8)
	v.add_child(gr)
	for n: String in NEEDS:
		gr.add_child(Kit.label(Defs.db().tracos["necessidades"][n], 15, Kit.SOFT))
		var p := Kit.bar(1.0, Kit.GREEN, 74, 7)
		gr.add_child(p)
		_needs[n] = p
	_goal = Kit.label("", 15, Kit.CYAN, Kit.BODY, true)
	_goal.custom_minimum_size = Vector2(300, 0)
	v.add_child(_goal)
	var row := Kit.hbox(6)
	row.add_child(Kit.button("Fazer qualquer coisa  [T]", func() -> void: anything(), 16, Kit.PINK))
	row.add_child(Kit.button("Ações  [G]", func() -> void: actions(), 16))
	row.add_child(Kit.button("Rotina", func() -> void: _activities(), 16))
	_auto = Kit.button("Piloto: ligado" if me().auto else "Piloto: desligado", _toggle_auto, 16)
	_auto.tooltip_text = "Ligado, seu participante age sozinho conforme a personalidade dele."
	row.add_child(_auto)
	v.add_child(row)
	_hint = PanelContainer.new()
	_hint.add_theme_stylebox_override("panel", Kit.slab(Color(Kit.NIGHT, 0.92), 14, 5))
	_hint_l = Kit.label("", 20, Kit.WHITE, Kit.HEAD)
	_hint.add_child(_hint_l)
	_hint.set_anchors_preset(PRESET_CENTER_BOTTOM)
	_hint.grow_horizontal = GROW_DIRECTION_BOTH
	_hint.offset_top = -240
	_hint.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_hint)


func me() -> RefCounted:
	return s.cast[s.player]


func busy() -> bool:
	return _menu != null or _ask != null


func _toggle_auto() -> void:
	me().auto = not me().auto
	me().next = s.now + 0.5
	_auto.text = "Piloto: ligado" if me().auto else "Piloto: desligado"


func _process(dt: float) -> void:
	_t += dt
	if not me().in_house():
		visible = _ask != null
		return
	visible = true
	if fmod(_t, 0.25) < dt:
		_scan()
	if _menu != null and g.speed != 0:
		g.hold = true


func _scan() -> void:
	var p := me()
	for n: String in NEEDS:
		var v: float = p.need_v(n)
		_needs[n].value = v
		(_needs[n].get_theme_stylebox("fill") as StyleBoxFlat).bg_color = Kit.RED if v < 0.25 else (Kit.GOLD if v < 0.5 else Kit.GREEN)
	var e: String = p.emotion()
	_mood.text = "%s  %s" % [p.apelido.to_upper(), "" if e == "neutro" else str(Defs.db().tracos["emocoes"][e]).to_lower()]
	_goal.text = _advice()
	near = -1
	near_slot = -1
	var pos: Vector3 = s.pos_at(p)
	var bd := 2.6
	if p.conv < 0 and not p.busy:
		for o: int in s.inside:
			if o != p.id:
				var d: float = s.pos_at(s.cast[o]).distance_to(pos)
				if d < bd and (d < 1.2 or s.cast[o].room == p.room):
					bd = d
					near = o
		var sd := 1.7
		for sl: Dictionary in s.space.slots:
			if s.space.occ[sl["i"]] < 0 and sl["pos"].distance_to(pos) < sd and _act_for(sl["tag"]) != "":
				sd = sl["pos"].distance_to(pos)
				near_slot = sl["i"]
	var t := ""
	if p.conv >= 0:
		t = "[X] Encerrar a conversa"
	elif not p.act.is_empty():
		t = "%s   [X] Parar" % p.act["nome"]
	elif not p.busy and _menu == null and not p.auto:
		if near >= 0:
			t = "[E] Falar com " + s.cast[near].apelido
		if near_slot >= 0:
			t += ("    " if t != "" else "") + "[R] " + str(Defs.db().ativ_by[_act_for(s.space.slots[near_slot]["tag"])]["nome"])
	_hint_l.text = t
	_hint.visible = t != "" and _ask == null and _menu == null and not hud.cer.visible
	_hint.reset_size()


func _advice() -> String:
	## Uma sugestão por vez, com base no que o participante sabe.
	var p := me()
	if p.id in s.nominated:
		return "Você está no paredão. O público vê tudo: escolha como quer ser lembrad%s." % ("a" if p.sexo == "f" else "o")
	if p.needs[0] < 0.25: return "Você está com fome. A comida fica na cozinha."
	if p.needs[2] < 0.25: return "O sono está pegando. Sua cama fica no quarto %s." % s.space.room_name(p.bedroom)
	if s.can_vote(p) and s.vote_heat > 0.4 and p.ally < 0: return "A votação está perto e você joga só. Vale procurar um aliado."
	if s.can_vote(p) and s.vote_heat > 0.5: return "Hora de combinar voto e descobrir em quem a casa mira."
	if not p.memv.is_empty(): return "Você desconfia que %s votou em você." % s.cast[p.memv.keys()[0]].apelido
	if p.needs[7] < 0.35: return "Faz tempo que você não conversa com ninguém."
	return "Conheça a casa: quem você entende, você antecipa."


func _act_for(tag: String) -> String:
	if tag in ["dancar", "bar", "dj"] and s.party == "":
		return ""
	var m: float = s.minute()
	for a: Dictionary in Defs.db().ativ:
		if a["tag"] == tag and m >= a["hora"][0] and m <= a["hora"][1] and not a["id"] in ["varanda", "cama_pensando", "cochilar"]:
			return a["id"]
	if tag == "dormir": return "cochilar"
	return ""


func _unhandled_key_input(e: InputEvent) -> void:
	if not e.pressed or e.echo or hud.typing() or hud.cer.visible or _ask != null or not me().in_house():
		return
	var p := me()
	match (e as InputEventKey).keycode:
		KEY_E:
			if near >= 0 and _menu == null and p.conv < 0 and p.act.is_empty():
				talk_to(near)
		KEY_R:
			if near_slot >= 0 and _menu == null and p.conv < 0:
				_do(_act_for(s.space.slots[near_slot]["tag"]), near_slot)
		KEY_T:
			if _menu == null:
				anything()
				get_viewport().set_input_as_handled()       # o T não vira a primeira letra
		KEY_G:
			if _menu == null:
				actions()
		KEY_X:
			if p.conv >= 0 and s.convs.has(p.conv):
				s.convs[p.conv]["t1"] = s.now + 0.05
				p.next = s.now + 0.1
			elif not p.act.is_empty() or not s.acts.fila.is_empty():
				s.acts.drop(p)
				p.next = s.now + 5.0
		KEY_ESCAPE:
			if _menu != null:
				close()


func _do(id: String, slot: int) -> void:
	if id == "":
		return
	s._update(me())
	s._end_act(me())
	s.do_activity(me(), id, slot)
	g.audio.play("clique")


func close() -> void:
	if _menu != null:
		_menu.queue_free()
		_menu = null
	g.hold = _ask != null or hud.cer.visible
	get_viewport().gui_release_focus()


func _frame(w := 560, right := true) -> VBoxContainer:
	close()
	_menu = PanelContainer.new()
	_menu.add_theme_stylebox_override("panel", Kit.box(Color(Kit.NIGHT, 0.95), 18, 2, Kit.PINK, 18))
	_menu.set_anchors_preset(PRESET_CENTER_RIGHT if right else PRESET_CENTER)
	_menu.grow_horizontal = GROW_DIRECTION_BEGIN if right else GROW_DIRECTION_BOTH
	_menu.grow_vertical = GROW_DIRECTION_BOTH
	_menu.offset_right = -28 if right else 0
	add_child(_menu)
	var v := Kit.vbox(10)
	v.custom_minimum_size = Vector2(w, 0)
	_menu.add_child(v)
	g.hold = true
	g.audio.play("abrir")
	return v


func _activities() -> void:
	if me().conv >= 0 or me().busy:
		return
	var v := _frame(420)
	v.add_child(Kit.label("O QUE FAZER", 30, Kit.WHITE, Kit.TITLE))
	var l := Kit.vbox(5)
	for a: Dictionary in Defs.db().ativ:
		if _act_for(a["tag"]) != a["id"] and not a["id"] in ["cama_pensando", "varanda", "cochilar"] or a["id"] == "cochilar" and _act_for("dormir") == "dormir" and s.minute() > 1200:
			continue
		var gain := ""
		for k: String in a["need"]:
			if float(a["need"][k]) >= 0.2:
				gain += ("" if gain == "" else ", ") + str(Defs.db().tracos["necessidades"][k]).to_lower()
		var b := Kit.button("%s   %s" % [a["nome"], ("(" + gain + ")") if gain != "" else ""], func() -> void:
			close()
			_do(a["id"], -1), 18)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		l.add_child(b)
	var sc := Kit.scroll(l)
	sc.custom_minimum_size = Vector2(0, 520)
	v.add_child(sc)
	v.add_child(Kit.button("Fechar", close, 18))


# ------------------------------------------------------------------ liberdade

func anything(start := "") -> void:
	## Caixa de texto: escreve o que quiser e a pessoa faz. Enquanto escreve, aparecem as ações parecidas.
	if me().busy:
		hud.notice("Agora não dá: a produção está com todo mundo reunido.", Kit.GOLD)
		return
	var v := _frame(820, false)
	v.add_child(Kit.label("FAÇA OU DIGA QUALQUER COISA", 30, Kit.WHITE, Kit.TITLE))
	v.add_child(Kit.label("Escreva como quiser. Dá para juntar passos (“ir até a piscina e depois pular”), falar entre aspas e chamar pelo nome.", 17, Kit.SOFT, Kit.BODY, true))
	var row := Kit.hbox(8)
	var ed := LineEdit.new()
	ed.add_theme_font_size_override("font_size", 24)
	ed.placeholder_text = IDEIAS[randi() % IDEIAS.size()]
	ed.size_flags_horizontal = SIZE_EXPAND_FILL
	ed.max_length = 220
	row.add_child(ed)
	row.add_child(Kit.button("Fazer", func() -> void: _command(ed.text), 20, Kit.PINK))
	v.add_child(row)
	var sug := HFlowContainer.new()
	sug.add_theme_constant_override("h_separation", 6)
	sug.add_theme_constant_override("v_separation", 6)
	sug.custom_minimum_size = Vector2(0, 120)
	v.add_child(sug)
	var fill := func(t: String) -> void:
		Kit.clear(sug)
		for x: Array in _suggest(t):
			sug.add_child(Kit.button(x[0], func() -> void: _pick_action(x[1]), 17, Color(CCOL["romance"], 0.0)))
	ed.text_changed.connect(fill)
	ed.text_submitted.connect(func(t: String) -> void: _command(t))
	ed.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE:
			close()
			accept_event())
	ed.text = start
	fill.call(start)
	ed.grab_focus.call_deferred()
	ed.set_deferred("caret_column", start.length())
	v.add_child(Kit.label("Enter faz. Esc fecha. X ou andar interrompe o que você estiver fazendo.", 15, Kit.SOFT))


func _suggest(t: String) -> Array:
	## [texto do botão, id]: as ações que combinam com o que já foi escrito; sem texto, as que cabem no momento.
	var out: Array = []
	var words := Parse.plain(t).split(" ", false)
	var last := words[-1] if not words.is_empty() else ""
	var fl: Dictionary = s.acts.flags(me())
	for d: Dictionary in Acts.cat["acoes"]:
		if d["id"] == "improviso" or str(d.get("alvo", "")) == "pessoa" and near < 0 and last == "":
			continue
		var v := 0.0
		if last != "":
			var n := " " + Parse.plain(d["nome"])
			for w: String in words:
				if w.length() > 2 and n.contains(" " + w.left(maxi(3, w.length() - 2))):
					v += 1.0 + w.length() * 0.1
			for raw: String in d["pal"]:
				if last.length() > 2 and raw.begins_with(last.left(5)):
					v = maxf(v, 0.8)
			if v <= 0.0:
				continue
		else:
			v = float(d["npc"]) * 0.4 + float(absi(hash("%s%d" % [d["id"], int(s.now / 6.0)])) % 100) * 0.01
			for q: String in d.get("se", []):
				v += 0.6 if fl.get(q, false) else 0.0
			if str(d.get("alvo", "")) == "pessoa":
				v += 0.2
		var nm: String = d["nome"]
		if str(d.get("alvo", "")) == "pessoa" and near >= 0:
			nm += " (%s)" % s.cast[near].apelido
		out.append([nm, d["id"], v])
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[2] > b[2])
	return out.slice(0, 9)


func actions(cat := "") -> void:
	## Todas as ações livres por assunto.
	if me().busy:
		hud.notice("Agora não dá: a produção está com todo mundo reunido.", Kit.GOLD)
		return
	Acts.load_all()
	var v := _frame(640)
	v.add_child(Kit.label("O QUE VOCÊ QUER FAZER?", 30, Kit.WHITE, Kit.TITLE))
	var tabs := Kit.hbox(4)
	v.add_child(tabs)
	var list := GridContainer.new()
	list.columns = 2
	list.add_theme_constant_override("h_separation", 6)
	list.add_theme_constant_override("v_separation", 6)
	var fill := func(c: String) -> void:
		_act_cat = c
		Kit.clear(list)
		for d: Dictionary in Acts.cat["acoes"]:
			if d["cat"] == c and d["id"] != "improviso":
				var b := Kit.button(d["nome"], func() -> void: _pick_action(d["id"]), 18)
				b.size_flags_horizontal = SIZE_EXPAND_FILL
				b.alignment = HORIZONTAL_ALIGNMENT_LEFT
				list.add_child(b)
		for t in tabs.get_children():
			t.modulate = Color.WHITE if t.get_meta("c") == c else Color(1, 1, 1, 0.55)
	for c: String in Acts.cat["cats"]:
		var t := Kit.button(Acts.cat["cats"][c], func() -> void: fill.call(c), 17, Kit.PANEL2)
		t.set_meta("c", c)
		tabs.add_child(t)
	fill.call(cat if cat != "" else _act_cat)
	var sc := Kit.scroll(list)
	sc.custom_minimum_size = Vector2(0, 430)
	v.add_child(sc)
	var row := Kit.hbox(6)
	row.add_child(Kit.button("Escrever outra coisa  [T]", func() -> void: anything(), 18, Kit.PINK))
	row.add_child(Kit.button("Fechar", close, 18))
	v.add_child(row)


func _pick_action(id: String) -> void:
	var d: Dictionary = Acts.by[id]
	if str(d.get("alvo", "")) != "pessoa":
		_run([{"t": "livre", "id": id, "alvo": -1, "txt": ""}])
	elif near >= 0:
		_run([{"t": "livre", "id": id, "alvo": near, "txt": ""}])
	else:
		var v := _frame(560)
		v.add_child(Kit.label(str(d["nome"]).to_upper(), 30, Kit.WHITE, Kit.TITLE))
		v.add_child(Kit.label("Com quem? Você vai até a pessoa.", 20, Kit.SOFT))
		_grid(v, s.inside.filter(func(o: int) -> bool: return o != s.player), func(o: int) -> void: _run([{"t": "livre", "id": id, "alvo": o, "txt": ""}]))
		v.add_child(Kit.button("Voltar", func() -> void: actions(), 17))


func _command(t: String) -> void:
	t = t.strip_edges()
	if t == "":
		return
	var l: Array = Command.run(t, s.cast.map(func(p: RefCounted) -> String: return p.apelido), s.player, near)
	if l.is_empty():
		return
	_run(l)


func _run(l: Array, sure := false) -> void:
	## Executa os passos em ordem. O que não tem volta pede confirmação antes.
	if not sure:
		for o: Dictionary in l:
			var why := ""
			if o["t"] == "livre" and Acts.by[o["id"]].has("aviso"):
				why = Acts.by[o["id"]]["aviso"]
			elif o["t"] == "inter" and o["id"] == "empurrar":
				why = "Agressão dá expulsão. Se a produção entender assim, o seu jogo acaba hoje."
			if why != "":
				var w := _frame(520)
				w.add_child(Kit.label("TEM CERTEZA?", 32, Kit.RED, Kit.TITLE))
				w.add_child(Kit.label(why, 20, Kit.SOFT, Kit.BODY, true))
				w.add_child(Kit.button("Fazer mesmo assim", func() -> void: _run(l, true), 19, Kit.RED))
				w.add_child(Kit.button("Pensar melhor", close, 19))
				return
	close()
	var p := me()
	s.acts.fila.clear()
	if l[0]["t"] in ["cuidado", "nada"]:
		_note(l[0])
		if l[0]["t"] == "nada":
			return
	var no: String = s.acts.order(p, l[0])
	if no != "" and l[0]["t"] != "cuidado":
		hud.notice(no, Kit.GOLD)
		return
	s.acts.fila = l.slice(1)
	if g.speed == 0 or g.speed > 1:
		g.speed = 1
	g.audio.play("clique")


func _note(o: Dictionary) -> void:
	## Resposta da produção ao que não vira cena.
	if o["t"] == "nada":
		hud.notice(o["txt"], Kit.GOLD)
		return
	var v := _frame(620, false)
	v.add_child(Kit.label("A PRODUÇÃO ESTÁ COM VOCÊ", 30, Kit.WHITE, Kit.TITLE))
	v.add_child(Kit.label(o["txt"], 21, Kit.WHITE, Kit.BODY, true))
	v.add_child(Kit.button("Continuar", close, 19, Kit.PINK))


func talk_to(i: int) -> void:
	target = i
	var p := me()
	var b: RefCounted = s.cast[i]
	if not s.fight_of(i).is_empty() and s.cast[s.player].room == b.room:
		var fv := _frame(520)
		fv.add_child(Kit.label("A BRIGA ESTÁ FEIA", 32, Kit.RED, Kit.TITLE))
		fv.add_child(Kit.label("%s está no meio de uma discussão. Quem separa costuma ganhar respeito, e às vezes sobra para quem separa." % b.apelido, 19, Kit.SOFT, Kit.BODY, true))
		fv.add_child(Kit.button("Entrar no meio e segurar " + b.apelido, func() -> void:
			close()
			if s.player_break_up(i).is_empty():
				hud.notice("Não deu tempo de separar", Kit.GOLD)
			g.speed = 1, 20, Kit.PINK))
		fv.add_child(Kit.button("Só assistir", close, 17))
		return
	if not s.social.available(b):
		hud.notice("%s não pode conversar agora" % b.apelido, Kit.GOLD)
		return
	s._update(p)
	var v := _frame(600)
	var h := Kit.hbox(14)
	h.add_child(hud.face(i, 104, Kit.PINK))
	var hv := Kit.vbox(2)
	hv.add_child(Kit.label(b.apelido.to_upper(), 34, Kit.WHITE, Kit.TITLE))
	hv.add_child(Kit.label("%s, %d anos, %s" % [b.profissao, b.idade, b.cidade], 17, Kit.SOFT))
	var r: PackedFloat32Array = p.rel[i]
	hv.add_child(Kit.label(feel_words(r), 18, Kit.CYAN, Kit.BODY, true))
	h.add_child(hv)
	v.add_child(h)
	var opts: Array = s.player_options(i, true)
	var tabs := Kit.hbox(4)
	v.add_child(tabs)
	var list := GridContainer.new()
	list.columns = 2
	list.add_theme_constant_override("h_separation", 6)
	list.add_theme_constant_override("v_separation", 6)
	var fill := func(cat: String) -> void:
		_cat = cat
		Kit.clear(list)
		for o: Dictionary in opts:
			if o["cat"] != cat:
				continue
			var bt := Kit.button(o["nome"], func() -> void: _choose(o["id"]), 18)
			bt.size_flags_horizontal = SIZE_EXPAND_FILL
			list.add_child(bt)
		for t in tabs.get_children():
			t.modulate = Color.WHITE if t.get_meta("c") == cat else Color(1, 1, 1, 0.55)
	for c: String in CATS:
		if not opts.any(func(o: Dictionary) -> bool: return o["cat"] == c):
			continue
		var t := Kit.button(CATS[c], func() -> void: fill.call(c), 17, Color(CCOL[c]))
		t.set_meta("c", c)
		tabs.add_child(t)
	fill.call(_cat if opts.any(func(o: Dictionary) -> bool: return o["cat"] == _cat) else "convivio")
	var sc := Kit.scroll(list)
	sc.custom_minimum_size = Vector2(0, 250)
	v.add_child(sc)
	v.add_child(Kit.label("Ou diga com as suas palavras:", 17, Kit.SOFT))
	var row := Kit.hbox(8)
	var ed := LineEdit.new()
	ed.placeholder_text = "Ex.: bora votar no " + (s.cast[s.inside[0]].apelido if s.inside[0] != i else s.cast[s.inside[1]].apelido) + "?"
	ed.size_flags_horizontal = SIZE_EXPAND_FILL
	ed.max_length = 200
	ed.text_submitted.connect(func(t: String) -> void: _free_text(t))
	row.add_child(ed)
	row.add_child(Kit.button("Dizer", func() -> void: _free_text(ed.text), 18, Kit.PINK))
	v.add_child(row)
	v.add_child(Kit.button("Deixa pra lá", close, 17))


func feel_words(r: PackedFloat32Array) -> String:
	## O que o participante sente por alguém, em palavras. Nada do que o outro pensa.
	var a := r[Defs.AFIN]
	var o := ["Você quase não tem opinião."] if absf(a) < 0.12 else (["Você gosta muito."] if a > 0.55 else (["Você simpatiza."] if a > 0 else (["Você não suporta."] if a < -0.45 else ["Algo não bate entre vocês."])))
	if r[Defs.CONF] > 0.6: o.append("Confia.")
	elif r[Defs.CONF] < 0.22: o.append("Não confia.")
	if r[Defs.ATRA] > 0.45: o.append("Sente atração.")
	if r[Defs.RESS] > 0.35: o.append("Guarda mágoa.")
	if r[Defs.RIVA] > 0.35: o.append("Vê como rival.")
	if r[Defs.LEAL] > 0.45: o.append("Está junto no jogo.")
	return " ".join(o)


func _choose(id: String) -> void:
	var d: Dictionary = Defs.db().inter_by[id]
	if id == "empurrar":
		var w := _frame(520)
		w.add_child(Kit.label("PARTIR PARA CIMA?", 32, Kit.RED, Kit.TITLE))
		w.add_child(Kit.label("Agressão dá expulsão. Se a produção entender assim, o seu jogo acaba hoje.", 20, Kit.SOFT, Kit.BODY, true))
		w.add_child(Kit.button("Partir para cima", func() -> void: _start(id, {}), 19, Kit.RED))
		w.add_child(Kit.button("Respirar fundo", func() -> void: talk_to(target), 19))
		return
	if d["sobre"] in ["alvo", "terceiro", "desafeto", "amigo"]:
		var v := _frame(520)
		v.add_child(Kit.label(d["nome"].to_upper(), 30, Kit.WHITE, Kit.TITLE))
		v.add_child(Kit.label("Sobre quem?", 20, Kit.SOFT))
		_grid(v, s.inside.filter(func(o: int) -> bool: return o != target and o != s.player), func(o: int) -> void: _start(id, {"about": o}))
		v.add_child(Kit.button("Voltar", func() -> void: talk_to(target), 17))
		return
	if d["id"] in ["fofocar", "confissao_bebada"]:
		var v := _frame(560)
		v.add_child(Kit.label("O QUE VOCÊ VAI CONTAR?", 30, Kit.WHITE, Kit.TITLE))
		var n := 0
		for k: int in me().know:
			var i: Dictionary = s.infos.get(k, {})
			if i.is_empty() or i["a"] == target or me().told.has(k * 64 + target) or n > 8:
				continue
			n += 1
			v.add_child(Kit.button(info_txt(i), func() -> void: _start(id, {"info": k}), 17))
		v.add_child(Kit.button("Voltar", func() -> void: talk_to(target), 17))
		return
	if d["topics"].size() > 4:
		var v := _frame(520)
		v.add_child(Kit.label("ASSUNTO", 30, Kit.WHITE, Kit.TITLE))
		var gr := GridContainer.new()
		gr.columns = 3
		for t: String in d["topics"]:
			var b := Kit.button(t.capitalize().replace("Familia", "Família").replace("Musica", "Música").replace("Infancia", "Infância").replace("Publico", "Público"), func() -> void: _start(id, {"topic": t}), 18)
			b.size_flags_horizontal = SIZE_EXPAND_FILL
			gr.add_child(b)
		v.add_child(gr)
		v.add_child(Kit.button("Voltar", func() -> void: talk_to(target), 17))
		return
	_start(id, {})


func info_txt(i: Dictionary) -> String:
	var a: String = s.cast[i["a"]].apelido
	var b: String = s.cast[i["b"]].apelido if i["b"] >= 0 else ""
	return {"falou_mal": "%s falou mal de %s", "quer_votar": "%s quer votar em %s", "votou": "%s votou em %s", "alianca": "%s e %s fecharam aliança", "beijo": "%s e %s se beijaram", "noite": "%s e %s passaram a noite juntos", "briga": "%s e %s brigaram", "promessa": "%s prometeu proteger %s", "defendeu": "%s defendeu %s"}.get(i["tipo"], "%s tem um segredo%s") % [a, b if i["tipo"] != "segredo" else ": " + str(i["d"].get("txt", ""))]


func _grid(v: VBoxContainer, ids: Array, cb: Callable) -> void:
	var gr := GridContainer.new()
	gr.columns = 5
	gr.add_theme_constant_override("h_separation", 8)
	gr.add_theme_constant_override("v_separation", 8)
	for o: int in ids:
		var b := Button.new()
		b.focus_mode = FOCUS_NONE
		b.custom_minimum_size = Vector2(98, 118)
		var x := Kit.vbox(2)
		x.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 6)
		x.mouse_filter = MOUSE_FILTER_IGNORE
		x.add_child(hud.face(o, 84))
		var l := Kit.label(s.cast[o].apelido, 16, Kit.WHITE, Kit.HEAD)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.clip_text = true
		x.add_child(l)
		b.add_child(x)
		b.pressed.connect(func() -> void: cb.call(o))
		gr.add_child(b)
	v.add_child(gr)


func _start(id: String, opt: Dictionary, own := "") -> void:
	close()
	var c: Dictionary = s.player_interact(target, id, opt)
	if c.is_empty():
		hud.notice("%s não quer papo agora" % s.cast[target].apelido, Kit.GOLD)
		return
	s.acts.compress(c, own)
	g.speed = 1


func _free_text(t: String) -> void:
	t = t.strip_edges()
	if t == "":
		return
	var names: Array = s.cast.map(func(p: RefCounted) -> String: return p.apelido)
	var r: Dictionary = s.talk.parse(t, names)
	var id := str(r["inter"])
	if not Defs.db().inter_by.has(id):
		id = "papo"
	var about := int(r["about"])
	if id == "combinar_voto" and not s.can_vote(me()):
		id = "falar_estrategia"
	if id in ["chamar_dancar"] and s.party == "":
		id = "flertar"
	# o que a frase pede e a situação não permite vira a versão mais leve da mesma intenção
	var can := {}
	for o: Dictionary in s.player_options(target, true):
		can[o["id"]] = true
	var steps := {"noite_juntos": "amasso", "amasso": "beijo_longo", "beijo_longo": "beijar", "beijar": "flertar", "massagem": "elogiar", "dividir_coberta": "abracar", "xingar": "discutir_alto", "dedo_na_cara": "discutir_alto", "jogar_bebida": "discutir_alto", "empurrar": "discutir_alto", "apartar": "consolar"}
	while not can.has(id) and steps.has(id):
		id = steps[id]
	if id == "empurrar":
		_choose(id)
		return
	_start(id, {"about": about} if about >= 0 and about != target and s.cast[about].in_house() else {}, t)


# ------------------------------------------------------------------ decisões da produção

func ask(pr: Dictionary) -> void:
	close()
	if _ask != null:
		_ask.queue_free()
	g.hold = true
	if pr["tipo"] == "prova":
		_minigame(pr)
		return
	var c := Control.new()
	c.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_ask = c
	add_child(c)
	var bg := ColorRect.new()
	bg.color = Color(Kit.DEEP, 0.7)
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	c.add_child(bg)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	c.add_child(cc)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Kit.box(Kit.NIGHT, 20, 3, Kit.PINK, 24))
	cc.add_child(p)
	var v := Kit.vbox(14)
	v.custom_minimum_size = Vector2(620, 0)
	p.add_child(v)
	v.add_child(Kit.tag({"voto": "CONFESSIONÁRIO", "indicacao": "PODER DO LÍDER", "telefone": "TELEFONE VERMELHO"}.get(pr["tipo"], "SUA DECISÃO"), Kit.PINK, 22))
	v.add_child(Kit.label(pr["texto"], 30, Kit.WHITE, Kit.HEAD, true))
	g.audio.play("sino")
	if pr["tipo"] == "telefone":
		for o: Dictionary in pr["opcoes"]:
			v.add_child(Kit.button(o["txt"], func() -> void: _answer(o["id"]), 24))
		return
	var ids: Array = pr["opcoes"].map(func(o: Dictionary) -> int: return o["id"])
	if pr.has("n"):
		var got: Array = []
		var l := Kit.label("Escolha %d." % pr["n"], 18, Kit.SOFT)
		v.add_child(l)
		_grid(v, ids, func(o: int) -> void:
			if o in got: got.erase(o)
			else: got.append(o)
			l.text = "Escolha %d: %s" % [pr["n"], ", ".join(got.map(func(x: int) -> String: return s.cast[x].apelido))]
			if got.size() >= int(pr["n"]) or got.size() >= ids.size():
				_answer(got))
	else:
		_grid(v, ids, func(o: int) -> void: _answer(o))


func _answer(x: Variant) -> void:
	if _ask != null:
		_ask.queue_free()
		_ask = null
	g.hold = hud.cer.visible
	g.audio.play("voto")
	s.answer(x)


func _minigame(pr: Dictionary) -> void:
	var m := Minigame.new()
	m.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_ask = m
	add_child(m)
	m.sfx.connect(func(id: String) -> void: g.audio.play(id))
	var def: Dictionary = pr["def"]
	var ap := 0.0
	var tw := 0.0
	for k: String in def["pesos"]:
		ap += float(me().skills.get(k, 0.5)) * float(def["pesos"][k])
		tw += float(def["pesos"][k])
	m.finished.connect(func(x: float) -> void: _answer(x))
	m.start(def, clampf(float(def.get("dificuldade", 0.5)) * 0.5 + float(s.cfg.get("dificuldade", 0.5)) * 0.5, 0.0, 1.0), ap / maxf(tw, 0.01))
