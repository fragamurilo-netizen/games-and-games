extends Control
## Jogando como participante: necessidades, com quem falar, o que fazer, texto livre, decisões e provas.

const Kit = preload("res://scripts/reality/ui/kit.gd")
const Comfort := preload("res://scripts/reality/ui/comfort.gd")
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
var _style := 0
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
		var caption := Kit.hbox(5)
		var icon := TextureRect.new()
		icon.texture = Kit.Symbols.icon(n, 19)
		icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		icon.modulate = Kit.CYAN
		caption.add_child(icon)
		caption.add_child(Kit.label(Defs.db().tracos["necessidades"][n], 16, Kit.WHITE))
		gr.add_child(caption)
		var p := Kit.bar(1.0, Kit.GREEN, 68, 8)
		p.add_theme_stylebox_override("background", Kit.box(Kit.LINE, 4, 0, Kit.LINE, 0))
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
	if not me().in_house() or s.finished or (hud.panels.open_id != "" and _menu == null):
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
			if s.space.occ[sl["i"]] < 0 and sl["pos"].distance_to(pos) < sd and (s.objects.nearby.has(sl.i) or _act_for(sl["tag"]) != ""):
				sd = sl["pos"].distance_to(pos)
				near_slot = sl["i"]
	var t := ""
	if p.conv >= 0:
		t = "[X] Encerrar a conversa"
		if s.convs.has(p.conv) and s.convs[p.conv].inter in s.social.CONTACT:
			t = "[X] Interromper agora"
			var c: Dictionary = s.convs[p.conv]
			if c.has("local") and s.now < c.t0:
				t = s.social.Garden.LABELS[c.local] + "    " + t
	elif not p.act.is_empty():
		t = "%s   [X] Parar" % p.act["nome"]
		if p.trip.has("preparo") and s.now < p.trip.t0 + p.trip.preparo:
			t = "Trocando de roupa   [X] Parar"
	elif not p.busy and _menu == null and not p.auto:
		if near >= 0:
			t = "[E] Falar com " + s.cast[near].apelido
		if near_slot >= 0:
			var ids: Array = s.objects.nearby.get(near_slot, [])
			var what: String = s.objects.bank.acoes[ids[0]].nome if not ids.is_empty() else Defs.db().ativ_by[_act_for(s.space.slots[near_slot].tag)].nome
			t += ("    " if t != "" else "") + "[R] " + what
	_hint_l.text = t
	_hint.visible = t != "" and _ask == null and _menu == null and not hud.cer.visible
	_hint.reset_size()


func _advice() -> String:
	## Uma sugestão por vez, com base no que o participante sabe.
	var p := me()
	var hint: String = s.climate.advice(p)
	if hint != "": return hint
	if s.objects.feedback(p) != "": return s.objects.feedback(p)
	if p.id in s.nominated:
		return "Você está no paredão. O público vê tudo: escolha como quer ser lembrad%s." % ("a" if p.sexo == "f" else "o")
	if p.needs[0] < 0.25: return "Você está com fome. A comida fica na cozinha."
	if p.needs[2] < 0.25: return "O sono está pegando. Sua cama fica no quarto %s." % s.space.room_name(p.bedroom)
	if s.can_vote(p) and s.vote_heat > 0.4 and p.ally < 0: return "A votação está perto e você joga só. Vale procurar um aliado."
	if s.can_vote(p) and s.vote_heat > 0.5: return "Hora de combinar voto e descobrir em quem a casa mira."
	for o: int in p.outreach:
		if not s.cast[o].in_house() or s.bonds.apart(p, o): continue
		var tip: String = s.bonds.reminder(p, o)
		if tip != "": return s.cast[o].apelido + "  ·  " + tip
	if not p.memv.is_empty():
		var other: int = p.memv.keys()[0]
		if p.ties.get(other, {}).get("causa") == "o voto aberto": return "%s votou em você. Veja Laços na sua ficha." % s.cast[other].apelido
		return "Você desconfia que %s votou em você." % s.cast[p.memv.keys()[0]].apelido
	if p.needs[7] < 0.35: return "Faz tempo que você não conversa com ninguém."
	return "Conheça a casa: quem você entende, você antecipa."


func _act_for(tag: String) -> String:
	if tag in ["dancar", "bar", "dj"] and s.party == "":
		return ""
	var m: float = s.minute()
	for a: Dictionary in Defs.db().ativ:
		if a.get("objeto", false) or a.get("clima", false): continue
		if a["tag"] == tag and m >= a["hora"][0] and m <= a["hora"][1] and not a["id"] in ["varanda", "cama_pensando", "cochilar"]:
			return a["id"]
	if tag == "dormir": return "cochilar"
	return ""


func _unhandled_key_input(e: InputEvent) -> void:
	if not e.pressed or e.echo or hud.typing() or hud.cer.visible or _ask != null or not me().in_house() or s.finished or hud.panels.open_id != "":
		return
	var p := me()
	match (e as InputEventKey).keycode:
		KEY_E:
			if near >= 0 and _menu == null and p.conv < 0 and p.act.is_empty():
				talk_to(near)
		KEY_R:
			if near_slot >= 0 and _menu == null and p.conv < 0:
				if s.objects.nearby.has(near_slot): _objects("cozinha", near_slot)
				elif s.space.slots[near_slot].tag in ["sol", "piscina_borda", "ducha", "nadar", "treinar", "esteira"]: _pool(near_slot)
				else: _do(_act_for(s.space.slots[near_slot]["tag"]), near_slot)
		KEY_T:
			if _menu == null:
				anything()
				get_viewport().set_input_as_handled()       # o T não vira a primeira letra
		KEY_G:
			if _menu == null:
				actions()
		KEY_X:
			if p.conv >= 0 and s.convs.has(p.conv):
				if s.social.withdraw(p): return
				s.convs[p.conv]["t1"] = s.now + 0.05
				p.next = s.now + 0.1
			elif not p.act.is_empty() or not s.acts.fila.is_empty():
				if s.return_to_deck(p): return
				s.acts.drop(p)
				p.next = s.now + 5.0
		KEY_ESCAPE:
			if _menu != null:
				close()


func _do(id: String, slot: int, option := -1) -> void:
	if id == "":
		return
	s._update(me())
	s._end_act(me())
	s.do_activity(me(), id, slot, option)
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
	var v := _frame(500)
	v.add_child(Kit.label("O QUE FAZER", 30, Kit.WHITE, Kit.TITLE))
	var task: Dictionary = s.flags.get("mutirao", {})
	if not task.is_empty() and s.now < task.fim:
		var label := "Café liberado!" if task.concluido else "Você já ajudou" if task.pessoas.has(s.player) else "Ajude até as 20 h"
		v.add_child(Kit.label("MUTIRÃO    ·    %d/%d    ·    %s" % [task.feito, task.meta, label], 18, Kit.GOLD, Kit.HEAD))
	var row := Kit.hbox(8)
	v.add_child(row)
	for item: Array in [["Objetos da casa", _objects], ["Piscina e treino", _pool]]:
		var btn := Kit.button(item[0], item[1], 19, Kit.GOLD)
		btn.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(btn)
	v.add_child(Kit.button("Minha rotina e roupas", func() -> void:
		close()
		hud.panels.person(s.player)
		hud.panels._view = "rotina"
		hud.panels._refill(), 19, Kit.CYAN))
	var l := Kit.vbox(5)
	for a: Dictionary in Defs.db().ativ:
		if a.get("objeto", false) or a.get("clima", false): continue
		if a.get("rotina", false):
			if s.minute() < a.hora[0] or s.minute() > a.hora[1]: continue
		elif _act_for(a["tag"]) != a["id"] and not a["id"] in ["cama_pensando", "varanda", "cochilar"] or a["id"] == "cochilar" and _act_for("dormir") == "dormir" and s.minute() > 1200:
			continue
		var gain := ""
		for k: String in a["need"]:
			if float(a["need"][k]) >= 0.2:
				gain += ("" if gain == "" else ", ") + str(Defs.db().tracos["necessidades"][k]).to_lower()
		var b := Kit.button("%s   %s" % [a["nome"], ("(" + gain + ")") if gain != "" else ""], func() -> void:
			if s.climate.bank.ritmos.has(a.id): _pace(a.id, -1)
			elif a.id in s.climate.OPEN: _pool()
			else:
				close()
				_do(a["id"], -1), 18)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		l.add_child(b)
		if s.Routine.applies(s, me(), a.id):
			b.text = "Mutirão    ·    " + a.nome
			b.add_theme_color_override("font_color", Kit.GOLD)
			l.move_child(b, 0)
	var sc := Kit.scroll(l)
	sc.custom_minimum_size = Vector2(0, 415)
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


func _pool(slot := -1) -> void:
	if me().conv >= 0 or me().busy: return
	var v := _frame(558)
	v.add_child(Kit.label("PISCINA E TREINO", 30, Kit.WHITE, Kit.TITLE))
	Comfort.append(v, s, me(), true)
	var list := Kit.vbox(6)
	var book: Dictionary = s.climate.bank
	var tag: String = s.space.slots[slot].tag if slot >= 0 else ""
	for id: String in book.acoes:
		var a: Dictionary = Defs.db().ativ_by[id]
		if slot >= 0 and a.tag != tag: continue
		var reason: String = s.climate.blocked(me(), id)
		var row := Kit.hbox(10)
		var pick := _pace.bind(id, slot) if book.ritmos.has(id) else _use_object.bind(id, slot)
		var btn := Kit.button(book.acoes[id][0], pick, 18)
		btn.custom_minimum_size.x = 204
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.disabled = reason != ""
		btn.tooltip_text = book.acoes[id][1]
		row.add_child(btn)
		var details := Kit.label(reason if reason != "" else book.acoes[id][1], 16, Kit.GOLD if reason != "" else Kit.SOFT, Kit.BODY, true)
		details.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(details)
		list.add_child(row)
	if slot < 0:
		var sc := Kit.scroll(list)
		sc.custom_minimum_size.y = 486
		v.add_child(sc)
	else: v.add_child(list)
	v.add_child(Kit.button("Voltar" if slot < 0 else "Fechar", _activities if slot < 0 else close, 18))


func _pace(id: String, slot: int) -> void:
	var v := _frame(558)
	v.add_child(Kit.label(str(s.climate.bank.acoes[id][0]).to_upper(), 28, Kit.WHITE, Kit.TITLE))
	Comfort.append(v, s, me(), true)
	var options: Array = s.climate.bank.ritmos[id]
	v.add_child(Kit.label("ESCOLHA O RITMO", 18, Kit.CYAN, Kit.HEAD))
	for i in options.size():
		var b := Kit.button(options[i][0], _use_object.bind(id, slot, i), 19)
		b.tooltip_text = s.climate.bank.acoes[id][1]
		v.add_child(b)
	v.add_child(Kit.button("Voltar", _pool.bind(slot), 18))


func _objects(area := "cozinha", slot := -1) -> void:
	if me().conv >= 0 or me().busy: return
	var bank: Dictionary = s.objects.bank
	var v := _frame(545)
	var ids: Array = bank.areas[area] if slot < 0 else s.objects.nearby[slot]
	var title := "OBJETOS DA CASA" if slot < 0 else str(bank.acoes[ids[0]].nome).to_upper()
	v.add_child(Kit.label(title, 30, Kit.WHITE, Kit.TITLE))
	if slot < 0:
		var row := Kit.hbox(6)
		v.add_child(row)
		for tab: String in bank.areas:
			row.add_child(Kit.button(bank.titulos[tab], _objects.bind(tab), 16, Kit.CYAN if tab == area else Color.TRANSPARENT))
	else:
		var usual := _act_for(s.space.slots[slot].tag)
		if usual != "": v.add_child(Kit.button(Defs.db().ativ_by[usual].nome, _use_object.bind(usual, slot), 17))
	var l := Kit.vbox(8)
	for id: String in ids:
		var obj: Dictionary = bank.acoes.get(id, {"nome": "Lavanderia", "acao": "Lavar roupa", "escolhas": []})
		var reason: String = s.objects.blocked(me(), id)
		var state: String = s.objects.status(id)
		if id in s.objects.USE and reason == "":
			if slot >= 0 and not s.objects.accepts(me(), id, slot): reason = "Use o armário do seu quarto"
			elif s.objects.free_place(me(), id) < 0: reason = "Todas as vagas ocupadas"
		if state == reason: state = ""
		var caption := Kit.hbox(9)
		caption.add_child(Kit.label(obj.nome, 17, Kit.CYAN, Kit.HEAD))
		caption.add_child(Kit.label(state, 16, Kit.WHITE))
		l.add_child(caption)
		var pick: bool = not obj.escolhas.is_empty() and not (id == "sessao" and s.flags.casa_viva.tv > s.now)
		var btn := Kit.button(obj.acao, _pick_object.bind(id, area, slot) if pick else _use_object.bind(id, slot), 18)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.disabled = reason != ""
		l.add_child(btn)
		if reason != "": l.add_child(Kit.label(reason, 15, Kit.GOLD))
	if area == "social" and slot < 0:
		l.add_child(Kit.label("Para jogar em dupla, convide alguém na conversa.", 16, Kit.GOLD))
	var scroll := Kit.scroll(l)
	scroll.custom_minimum_size.y = 600 if slot < 0 else 222
	v.add_child(scroll)
	v.add_child(Kit.button("Voltar" if slot < 0 else "Fechar", _activities if slot < 0 else close, 18))


func _pick_object(id: String, area: String, slot: int) -> void:
	var obj: Dictionary = s.objects.bank.acoes[id]
	var v := _frame(430)
	v.add_child(Kit.label(obj.nome.to_upper(), 28, Kit.WHITE, Kit.TITLE))
	v.add_child(Kit.label(obj.acao, 19, Kit.CYAN))
	var choices: Array = s.objects.choices(me(), id)
	var list := Kit.vbox(7)
	for i in choices.size():
		if id == "arrumar_mala" and i == 4: list.add_child(Kit.label("DO MEU ATELIÊ", 18, Kit.GOLD, Kit.HEAD))
		var b := Kit.button(choices[i], _use_object.bind(id, slot, i), 18)
		b.clip_text = true
		b.tooltip_text = choices[i]
		list.add_child(b)
	if choices.size() > 7:
		var sc := Kit.scroll(list)
		sc.custom_minimum_size.y = 396
		v.add_child(sc)
	else: v.add_child(list)
	v.add_child(Kit.button("Voltar", _objects.bind(area, slot), 18))


func _use_object(id: String, slot: int, option := -1) -> void:
	close()
	_do(id, slot, option)
	if me().act.is_empty():
		hud.notice("Esse lugar está ocupado.", Kit.GOLD)
	else:
		g.speed = 1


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
	var styles := Kit.hbox(8)
	v.add_child(styles)
	var tones: Array = preload("res://scripts/reality/sim/production.gd").config()["tons"]
	var group := ButtonGroup.new()
	for ix in tones.size():
		var bt := Kit.button(tones[ix]["nome"], func() -> void: _style = ix, 17)
		bt.toggle_mode = true
		bt.button_group = group
		bt.button_pressed = _style == ix
		bt.tooltip_text = ["Franqueza ajuda a ganhar confiança, mas pode incomodar.", "Humor aproxima, mas pode soar como deboche.", "Procure um lugar discreto. A conversa exige mais tempo."][ix]
		styles.add_child(bt)
	var pact: Dictionary = s.social.bond(s.player, i)
	if pact.get("exclusivo", false):
		var status := "Você quebrou o acordo de exclusividade." if s.player in pact.get("quebrou", []) else "Vocês combinaram exclusividade."
		v.add_child(Kit.label(status, 18, Kit.GOLD))
	if pact.get("pendente", false) and s.now - float(pact.noite) <= 2160.0:
		var ready_to_talk: bool = s.now - float(pact.noite) >= 180.0
		v.add_child(Kit.label("Vocês podem falar sobre a noite." if ready_to_talk else "Dê um tempo antes de falar sobre a noite.", 18, Kit.CYAN))
	if s.now < float(pact.get("devagar", -1)): v.add_child(Kit.label("Vocês combinaram ir devagar por um dia.", 18, Kit.CYAN))
	var opts: Array = s.player_options(i, true)
	var tie: Dictionary = p.ties.get(i, {})
	var reminder: String = s.bonds.reminder(p, i)
	if s.bonds.apart(p, i):
		v.add_child(Kit.label("Vocês estão dando um tempo. Respeite o espaço de cada um.", 17, Kit.GOLD, Kit.BODY, true))
	elif reminder != "":
		v.add_child(Kit.button(reminder, func() -> void: _repair_options(i), 17, Kit.CYAN))
	elif tie.get("ate", -1) > s.now and tie.fase in ["magoa", "teste", "gratidao"]:
		v.add_child(Kit.button("%s    /    Dia %d    ·    %s" % [s.bonds.LABEL[tie.fase], tie.dia, tie.causa], func() -> void: _tie_options(i), 17, Kit.GOLD))
	var tabs := Kit.hbox(4)
	v.add_child(tabs)
	var list := GridContainer.new()
	list.columns = 2
	list.add_theme_constant_override("h_separation", 6)
	list.add_theme_constant_override("v_separation", 6)
	var can_ask: bool = not s.social.hearts.options(p, b).is_empty()
	var fill := func(cat: String) -> void:
		_cat = cat
		Kit.clear(list)
		if cat == "romance" and can_ask:
			var solo := Kit.button(s.social.hearts.bank.nome, func() -> void: _heart_options(i), 18, Kit.PINK)
			solo.icon = Kit.Symbols.icon("privacidade", 18)
			solo.tooltip_text = s.social.hearts.bank.ajuda
			solo.size_flags_horizontal = SIZE_EXPAND_FILL
			list.add_child(solo)
		if cat == "convivio" and not s.encounters.options_for(i).is_empty():
			var ask_out := Kit.button("Fazer algo juntos", func() -> void: _together(i), 18, Kit.CYAN)
			ask_out.size_flags_horizontal = SIZE_EXPAND_FILL
			list.add_child(ask_out)
		if cat == "estrategia" and not s.bonds.apart(p, i):
			var probe := Kit.button("Sondar voto", func() -> void: ask_about(i, "sondar", -1), 18, Kit.CYAN)
			probe.disabled = s.now < p.recent.get(-300 - i, -1.0)
			probe.tooltip_text = "Aguarde doze horas para sondar a mesma pessoa." if probe.disabled else "Pergunte em particular. A pessoa pode se recusar."
			probe.size_flags_horizontal = SIZE_EXPAND_FILL
			list.add_child(probe)
			list.add_child(Kit.button("Minhas versões", func() -> void:
				close()
				hud.panels.person(s.player)
				hud.panels._view = "versoes"
				hud.panels._refill(), 18))
		for o: Dictionary in opts:
			if o["cat"] != cat:
				continue
			var bt := Kit.button(o["nome"], func() -> void: _choose(o["id"]), 18)
			if s.social.reserved(o.id):
				bt.icon = Kit.Symbols.icon("privacidade", 18)
				bt.tooltip_text = "Só entre vocês. Fica fora dos episódios."
			elif cat == "romance":
				bt.icon = Kit.Symbols.icon("romance", 18)
			bt.size_flags_horizontal = SIZE_EXPAND_FILL
			list.add_child(bt)
		for t in tabs.get_children():
			t.modulate = Color.WHITE if t.get_meta("c") == cat else Color(1, 1, 1, 0.55)
	for c: String in CATS:
		if not (can_ask and c == "romance") and not opts.any(func(o: Dictionary) -> bool: return o["cat"] == c):
			continue
		var t := Kit.button(CATS[c], func() -> void: fill.call(c), 17, Color(CCOL[c]))
		t.set_meta("c", c)
		tabs.add_child(t)
	fill.call(_cat if (can_ask and _cat == "romance") or opts.any(func(o: Dictionary) -> bool: return o["cat"] == _cat) else "convivio")
	var sc := Kit.scroll(list)
	sc.custom_minimum_size = Vector2(0, 195 if not tie.is_empty() or reminder != "" else 250)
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


func _support_options(v: VBoxContainer) -> void:
	if s.comida_pronta >= 0.06:
		v.add_child(Kit.button("Dividir comida", func() -> void: _choose("dar_comida"), 19, Kit.CYAN))
	else:
		v.add_child(Kit.label("Não há comida pronta para dividir.", 17, Kit.SOFT))
	v.add_child(Kit.button("Ajudar nas tarefas", func() -> void: _choose("ajudar_tarefa"), 19))


func _repair_options(i: int) -> void:
	target = i
	var p := me()
	if s.bonds.reminder(p, i) == "" or not s.cast[i].in_house() or s.bonds.apart(p, i):
		close()
		hud.notice("O momento de retomar a conversa já passou.", Kit.GOLD)
		return
	var x: Dictionary = p.outreach[i]
	var v := _frame(535)
	v.add_child(Kit.label("COM " + s.cast[i].apelido.to_upper(), 30, Kit.CYAN, Kit.TITLE))
	v.add_child(Kit.label(s.bonds.reminder(p, i), 21, Kit.WHITE, Kit.HEAD, true))
	if x.fase == "desculpa":
		v.add_child(Kit.button("Assumir o erro e pedir desculpas", func() -> void: _choose("pedir_desculpa"), 19, Kit.CYAN))
	elif s.now >= x.desde + 180:
		_support_options(v)
	v.add_child(Kit.button("Voltar", func() -> void: talk_to(i), 18))


func _tie_options(i: int) -> void:
	var p := me()
	target = i
	var r: Dictionary = p.ties[i]
	if r.ate <= s.now or not s.cast[i].in_house() or s.bonds.apart(p, i):
		close()
		hud.notice("Essa decisão já não está disponível.", Kit.GOLD)
		return
	var v := _frame(535)
	v.add_child(Kit.label(s.bonds.LABEL[r.fase].to_upper(), 30, Kit.GOLD, Kit.TITLE))
	v.add_child(Kit.label("Dia %d   /   %s   /   %s" % [r.dia, s.cast[i].apelido, r.causa], 20, Kit.WHITE, Kit.HEAD, true))
	v.add_child(Kit.label(s.bonds.HINT[r.fase], 18, Kit.SOFT, Kit.BODY, true))
	if r.fase == "gratidao":
		_support_options(v)
	else:
		if r.fase == "magoa":
			v.add_child(Kit.button("Tentar fazer as pazes", func() -> void: _choose("reconciliar"), 19, Kit.CYAN))
		v.add_child(Kit.button("Pedir um dia de espaço", func() -> void:
			close()
			if s.bonds.space(p, i): hud.notice("Vocês vão passar 24 horas sem se procurar.", Kit.GOLD), 19, Kit.PINK))
	v.add_child(Kit.button("Voltar", func() -> void: talk_to(i), 18))


func _garden_menu(id: String) -> void:
	var other: RefCounted = s.cast[target]
	var v := _frame(535)
	v.add_child(Kit.tag("CONVITE    /    " + other.apelido.to_upper(), Kit.PINK, 19))
	v.add_child(Kit.label("Onde vocês vão se encontrar?", 28, Kit.WHITE, Kit.HEAD, true))
	v.add_child(Kit.label("Os dois precisam aceitar. Você pode interromper com X a qualquer momento.", 17, Kit.SOFT, Kit.BODY, true))
	v.add_child(Kit.button("Aqui mesmo", func() -> void: _start(id, {"jardim": ""}), 19, Kit.PINK))
	for kind: String in s.social.Garden.LABELS:
		var button := Kit.button(s.social.Garden.LABELS[kind], func() -> void: _start(id, {"jardim": kind}), 19)
		button.disabled = s.social.Garden.find(s, me(), other, kind).is_empty()
		if button.disabled: button.tooltip_text = "Aguarde passar a chuva ou liberar o espaço."
		v.add_child(button)
	v.add_child(Kit.button("Voltar à conversa", func() -> void: talk_to(target), 17))


func _choose(id: String) -> void:
	var d: Dictionary = Defs.db().inter_by[id]
	if id in ["beijar", "beijo_longo", "carinho"]:
		_garden_menu(id)
		return
	if id == "noite_juntos":
		var v := _frame(545)
		v.add_child(Kit.tag("EM PARTICULAR   +18", Kit.PINK, 21))
		v.add_child(Kit.label("Convidar %s para passar a noite com você?" % s.cast[target].apelido, 31, Kit.WHITE, Kit.HEAD, true))
		v.add_child(Kit.label("Se os dois quiserem, a câmera desliga e o tempo avança. Antes do corte, você pode interromper com X.", 20, Kit.SOFT, Kit.BODY, true))
		v.add_child(Kit.button("Fazer o convite", func() -> void: _start(id, {}), 21, Kit.PINK))
		v.add_child(Kit.button("Voltar à conversa", func() -> void: talk_to(target), 19))
		return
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


func _heart_options(i: int) -> void:
	var p := me()
	var hearts: RefCounted = s.social.hearts
	var b: RefCounted = s.cast[i]
	var v := _frame(540)
	var key: String = hearts.phase(p, i)
	var book: Dictionary = hearts.bank
	v.add_child(Kit.label(book.nome.to_upper() + "    /    " + b.apelido.to_upper(), 28, Kit.PINK, Kit.TITLE))
	v.add_child(Kit.label(book.fases[key], 22, Kit.WHITE, Kit.HEAD))
	var m: Dictionary = p.affairs.get(i, {})
	if not m.get("passos", []).is_empty():
		v.add_child(Kit.label(m.passos[-1].texto, 18, Kit.CYAN, Kit.BODY, true))
	v.add_child(Kit.label(book.ajuda, 17, Kit.SOFT, Kit.BODY, true))
	for action: String in hearts.options(p, b):
		var cfg: Dictionary = book.assuntos[action]
		var bt := Kit.button(cfg.titulo, func() -> void:
			close()
			var scene: Dictionary = hearts.start(p, b, action)
			if scene.is_empty():
				hud.notice("Não deu para iniciar a conversa agora.", Kit.GOLD)
			else: g.speed = 1, 20)
		v.add_child(bt)
	v.add_child(Kit.button("Voltar", func() -> void: talk_to(i), 18))


func _together(i: int) -> void:
	var v := _frame(525)
	v.add_child(Kit.label("COM " + s.cast[i].apelido.to_upper(), 30, Kit.CYAN, Kit.TITLE))
	for opt: Dictionary in s.encounters.options_for(i):
		var info: Dictionary = s.encounters.bank[opt.tipo]
		var title: String = "Lembrar " + info.contexto if opt.lembrar else ("Chamar de novo · " if opt.adiado else "") + info.nome
		v.add_child(Kit.button(title, func() -> void:
			close()
			if s.encounters.player_invite(i, opt).is_empty():
				hud.notice("Não deu para conversar agora.", Kit.GOLD)
			else: g.speed = 1, 20, Kit.CYAN if opt.lembrar else Color(0, 0, 0, 0)))
	v.add_child(Kit.button("Voltar", func() -> void: talk_to(i), 18))


func ask_about(who: int, action: String, key: int) -> bool:
	if not hud.secret() or s.player < 0 or not me().in_house(): return false
	var c: Dictionary = s.accounts.start(me(), s.cast[who], action, key)
	if c.is_empty():
		hud.notice("Não deu para conversar agora. Tente de novo quando os dois estiverem livres.", Kit.GOLD)
		return false
	close()
	g.speed = 1
	return true


func _start(id: String, opt: Dictionary, own := "") -> void:
	close()
	opt["estilo"] = _style
	var c: Dictionary = s.player_interact(target, id, opt)
	if c.is_empty():
		hud.notice("%s não quer papo agora" % s.cast[target].apelido, Kit.GOLD)
		return
	if id == "noite_juntos" and c.ok:
		g.speed = 1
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
	if not can.has(id): id = "papo"
	if id in ["empurrar", "noite_juntos"]:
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
	if pr["tipo"] == "entrevista":
		var field := LineEdit.new()
		field.placeholder_text = "Responda à produção…"
		field.max_length = 300
		field.text_submitted.connect(_answer)
		v.add_child(field)
		v.add_child(Kit.button("Gravar resposta", func() -> void:
			if not field.text.strip_edges().is_empty(): _answer(field.text), 22, Kit.PINK))
		for t: String in pr["respostas"].slice(0, 2):
			var option := Kit.button(t, func() -> void: _answer(t), 19)
			option.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			v.add_child(option)
		v.add_child(Kit.button("Prefiro não responder", func() -> void: _answer(""), 18))
		field.grab_focus()
		return
	if pr["tipo"] in ["telefone", "convite", "versao", "encontro", "afetos"]:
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
