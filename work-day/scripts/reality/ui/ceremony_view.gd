extends Control
## As grandes noites do programa em cartelas: provas, indicação, votos, eliminação, final, resumo do dia.

const Defs = preload("res://scripts/reality/sim/defs.gd")
const Kit = preload("res://scripts/reality/ui/kit.gd")
const Archive = preload("res://scripts/reality/archive.gd")
const Presenter = preload("res://scripts/reality/view/presenter.gd")
const WHY := {"ressentimento": "ficou mágoa", "rivalidade": "são rivais", "pouca_afinidade": "não tem proximidade", "jogador_forte": "é jogador forte", "grupo": "o grupo fechou", "defesa": "sabia que levaria voto", "combinado": "voto combinado"}

var hud: Control
var g: Node
var s: RefCounted
var cards: Array = []           # cada cartela é um Callable que monta o conteúdo
var i := 0
var _bg: ColorRect
var _wipe: ColorRect
var _center: CenterContainer
var _aberta := false             # a casa aparece e o letreiro fica embaixo
var _cor := Kit.PINK
var _box: VBoxContainer
var _btn: Button
var _kind := ""
var _next_kind: Array = []
var _auto := -1.0               # segundos até a próxima cartela, sem ninguém apertar nada
var _host: Node                 # apresentador em 3D
var _pane: PanelContainer
var _said := ""
var _reels := {}


func setup(h: Control) -> void:
	hud = h
	g = h.g
	s = h.s
	visible = false
	_bg = ColorRect.new()
	var fm := ShaderMaterial.new()
	fm.shader = preload("res://assets/shaders/reality_tv_fundo.gdshader")
	_bg.material = fm
	_bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_bg)
	var c := CenterContainer.new()
	c.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	c.offset_bottom = -90
	c.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(c)
	_center = c
	_box = Kit.vbox(16)
	_box.alignment = BoxContainer.ALIGNMENT_CENTER
	c.add_child(_box)
	var b := Kit.hbox(12)
	b.set_anchors_preset(PRESET_CENTER_BOTTOM)
	b.grow_horizontal = GROW_DIRECTION_BOTH
	b.grow_vertical = GROW_DIRECTION_BEGIN
	b.offset_bottom = -28
	add_child(b)
	_btn = Kit.button("CONTINUAR", _advance, 24, Kit.PINK)
	_btn.custom_minimum_size = Vector2(230, 52)
	b.add_child(_btn)
	b.add_child(Kit.button("Pular", _end, 20))
	_host = Presenter.new()
	_host.audio = g.audio
	add_child(_host)
	_pane = PanelContainer.new()
	var st := Kit.box(Color(Kit.NIGHT, 0.96), 18, 0, Kit.PINK, 6)
	_pane.add_theme_stylebox_override("panel", st)
	_pane.set_anchors_preset(PRESET_BOTTOM_LEFT)
	_pane.grow_vertical = GROW_DIRECTION_BEGIN
	_pane.offset_left = 26
	_pane.offset_bottom = -26
	_pane.mouse_filter = MOUSE_FILTER_IGNORE
	var pv := Kit.vbox(4)
	var img := TextureRect.new()
	img.name = "imagem"
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	img.custom_minimum_size = Vector2(330, 394)
	pv.add_child(img)
	var nl := Kit.label(Presenter.NAME.to_upper(), 24, Kit.WHITE, Kit.TITLE)
	nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pv.add_child(nl)
	_pane.add_child(pv)
	add_child(_pane)
	_wipe = ColorRect.new()
	var wm := ShaderMaterial.new()
	wm.shader = preload("res://assets/shaders/reality_tv_passagem.gdshader")
	_wipe.material = wm
	_wipe.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_wipe.mouse_filter = MOUSE_FILTER_IGNORE
	_wipe.visible = false
	add_child(_wipe)


# ------------------------------------------------------------------ a casa ao vivo atrás do letreiro

## Pede a câmera: "rosto", "dupla", "rodizio", "anda", "sala". A imagem fica livre em cima e o letreiro desce.
func air(who: Array, estilo := "rodizio", ritmo := 3.0, calor := 0.4) -> void:
	_aberta = true
	var l: Array = who.filter(func(q: Variant) -> bool: return s.cast[int(q)].in_house())
	if l.is_empty():
		l = s.inside.duplicate()
		estilo = "rodizio"
	g.cam.show_people(l, estilo, calor, ritmo)


## O lugar da casa onde aconteceu, como está agora. Não é gravação, e a cartela diz isso.
func place(sala: String) -> void:
	_aberta = true
	g.cam.show_place(sala)
	(_bg.material as ShaderMaterial).set_shader_parameter("arquivo", 1.0)


func _layout() -> void:
	## Letreiro no terço de baixo, ao lado do apresentador, ou no meio quando a cartela é uma lista.
	_center.anchor_top = 0.42 if _aberta else 0.0
	_center.offset_left = 380.0
	_center.offset_right = -40.0
	(_bg.material as ShaderMaterial).set_shader_parameter("cheio", 0.0 if _aberta else 1.0)
	(_bg.material as ShaderMaterial).set_shader_parameter("cor", _cor)


func _process(dt: float) -> void:
	if visible and _auto > 0.0:
		_auto -= dt
		if _auto <= 0.0:
			_advance()


func nm(q: int) -> String:
	return s.cast[q].apelido


func say(kind: String, d := {}) -> String:
	d["dia"] = s.day()
	_said = s.talk.presenter(kind, d, s.trng)
	return _said


func joke(e: Dictionary) -> String:
	## Comentário do apresentador sobre um acontecimento. Assunto sério não vira piada (as falas cuidam disso).
	var d := {}
	var q: Array = e["quem"]
	if q.size() > 0:
		d["p"] = s.cast[q[0]]
	if q.size() > 1:
		d["b"] = s.cast[q[1]]
	return say("zoa." + str(e["tipo"]), d)


func play(kind: String, steps: Array) -> void:
	_reels.clear()
	var l: Array = []
	match kind:
		"lider", "imunidade": l = _trial(kind, steps)
		"paredao": l = _nomination(steps)
		"eliminacao": l = _elim(steps)
		"roda_verdade": l = _wheel(steps)
		"dinamica": l = _twist(steps)
		"festa":
			hud.party_opening(steps[0]["d"])
			return
		"banquete":
			hud.notice("%s dividiu a comida da semana" % nm(steps[0]["quem"][0]), Kit.GOLD)
			return
		"volta": l = [func() -> void:
			head("ELE VOLTOU" if s.cast[steps[0]["quem"][0]].sexo == "m" else "ELA VOLTOU", Kit.CYAN)
			air(steps[0]["quem"], "rosto")
			faces(steps[0]["quem"], 150, Kit.CYAN)
			text(say("volta", {"p": s.cast[steps[0]["quem"][0]]}))]
		"desistencia": l = [func() -> void:
			head("DESISTÊNCIA", Kit.RED)
			air(steps[0]["quem"])
			faces(steps[0]["quem"], 150, Kit.RED)
			text(say("desistencia", {"p": s.cast[steps[0]["quem"][0]]}))]
		"expulsao": l = [func() -> void:
			g.audio.play("eliminacao")
			head("EXPULSÃO", Kit.RED, "DECISÃO DA PRODUÇÃO")
			air(steps[0]["quem"], "rodizio", 2.6, 0.7)
			faces(steps[0]["quem"], 150, Kit.RED)
			text(say("expulsao", {"p": s.cast[steps[0]["quem"][0]]}))
			text("Motivo: %s." % steps[0]["d"]["motivo"], 21, Kit.SOFT)]
		"advertencia":
			hud.notice("ADVERTÊNCIA PARA " + nm(steps[0]["quem"][0]).to_upper(), Kit.RED)
			return
		"final": l = _final(steps)
		_: return
	if l.is_empty():
		return
	_kind = kind
	_open(l)


func recap(d: int) -> void:
	## Resumo do dia: só quando há algo que valha.
	if visible or s.story.days.is_empty() or g.speed == 0:
		return
	var evs: Array = s.story.days[-1]["evs"].slice(0, 5)
	if evs.size() < 2 or float(evs[0]["exib"]) < 0.55:
		return
	var names: Array = _names()
	_reels.clear()
	if d % 7 == 0 and _week():
		return
	_kind = "resumo"
	var body := _gag()
	_open([func() -> void:
		head("ONTEM NA CASA", Kit.CYAN, "RESUMO DO DIA %d" % d)
		var v := Kit.vbox(8)
		for e: Dictionary in evs:
			var p := PanelContainer.new()
			p.add_theme_stylebox_override("panel", Kit.box(Color(Kit.PANEL, 0.95), 12, 0, Kit.LINE, 8))
			var h := Kit.hbox(12)
			for q: int in e["quem"].slice(0, 2):
				h.add_child(hud.face(q, 58))
			var t := Kit.label(s.talk.recap(e, names, s.trng), 22, Kit.WHITE, Kit.BODY, true)
			t.custom_minimum_size = Vector2(700, 0)
			t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			h.add_child(t)
			p.add_child(h)
			v.add_child(p)
		_box.add_child(v)
		var a := say("resumo")
		var z: Dictionary = body if not body.is_empty() else evs[0]
		var b := joke(z)
		_said = a + " " + b
		text(_said, 24, Kit.GOLD, 960)
		text("Audiência: %s pontos" % str(s.audience.ratings[-1]).replace(".", ","), 20, Kit.GOLD)])


func _gag() -> Dictionary:
	## Às vezes o assunto do dia é o corpo de alguém: queimado de sol ou viciado em academia.
	var l: Array = []
	for o: int in s.inside:
		if s.cast[o].burn > 0.45:
			l.append({"tipo": "sol", "quem": [o]})
		elif s.cast[o].fit > 0.3 and s.trng.randf() < 0.2:
			l.append({"tipo": "treino", "quem": [o]})
	return l[s.trng.randi() % l.size()] if not l.is_empty() and s.trng.randf() < 0.45 else {}


func _open(l: Array) -> void:
	g.cam.end_show()
	_host.enter(s.day())
	(_pane.find_child("imagem", true, false) as TextureRect).texture = _host.texture()
	cards = l
	i = 0
	visible = true
	g.hold = true
	g.audio.play("tensao_curta" if _kind in ["eliminacao", "paredao"] else "abrir")
	if _kind in ["eliminacao", "paredao", "final"]:
		g.house.set_event_light("eliminacao")
		g.audio.music("tensao", 1.0)
	elif _kind in ["lider", "imunidade"]:
		g.house.set_event_light("prova")
	_show()


func _show() -> void:
	if i >= cards.size():      # a reprise terminou depois de a apresentação já ter sido fechada
		return
	Kit.clear(_box)
	_said = ""
	_aberta = false
	_auto = -1.0
	_cor = Kit.PINK
	(_bg.material as ShaderMaterial).set_shader_parameter("arquivo", 0.0)
	if _reels.has(i):
		var shot: Array = _reels[i]
		_reels.erase(i)
		if g.feature(shot[0], shot[1], shot[2], _show): return
	cards[i].call()
	if not _aberta and g.cam.tv.show.is_empty():
		g.cam.show_people(s.inside.duplicate(), "sala")
	_layout()
	_sweep()
	if _said != "":
		_host.speak(_said, {"eliminacao": "tristeza", "desistencia": "tristeza", "expulsao": "desconfianca", "resumo": "desconfianca", "final": "euforia", "lider": "euforia"}.get(_kind, "felicidade"))
	_btn.text = "CONTINUAR" if i < cards.size() - 1 else "VOLTAR À CASA"
	_box.modulate.a = 0.0
	_box.create_tween().tween_property(_box, "modulate:a", 1.0, 0.3)


func _sweep() -> void:
	var m := _wipe.material as ShaderMaterial
	m.set_shader_parameter("cor", _cor)
	m.set_shader_parameter("p", 0.0)
	_wipe.visible = true
	var tw := _wipe.create_tween()
	tw.tween_property(m, "shader_parameter/p", 1.0, 0.55).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(_wipe.hide)


func _advance() -> void:
	_auto = -1.0
	i += 1
	g.audio.play("passar")
	if i >= cards.size():
		_end()
	else:
		_show()


func _end() -> void:
	visible = false
	_auto = -1.0
	_host.leave()
	g.cam.end_show()
	g.hold = false
	cards = []
	g.house.set_event_light("normal")
	g.audio.music(g._music, 1.5)
	if s.finished and hud.panels.open_id == "":
		hud.panels.toggle("retrospectiva")


func _unhandled_key_input(e: InputEvent) -> void:
	if visible and e.pressed and not e.echo and (e as InputEventKey).keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
		get_viewport().set_input_as_handled()
		_advance()


# ------------------------------------------------------------------ peças

func head(t: String, c := Kit.PINK, sub := "") -> void:
	_cor = c
	if sub != "":
		var tg := Kit.tag(sub, c, 22, Kit.NIGHT if c.get_luminance() > 0.45 else Kit.WHITE)
		tg.size_flags_horizontal = SIZE_SHRINK_CENTER
		_box.add_child(tg)
	var l := Kit.label(t, 74, Kit.WHITE, Kit.TITLE)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_constant_override("outline_size", 14)
	l.add_theme_color_override("font_outline_color", Color(c, 0.55))
	_box.add_child(l)


func text(t: String, size := 25, c := Kit.WHITE, w := 900) -> void:
	var l := Kit.label(t, size, c, Kit.BODY, true)
	l.custom_minimum_size = Vector2(w, 0)
	l.size_flags_horizontal = SIZE_SHRINK_CENTER
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_box.add_child(l)


func faces(ids: Array, size := 130, ring := Kit.LINE, subs := {}) -> void:
	var f := HFlowContainer.new()
	f.alignment = FlowContainer.ALIGNMENT_CENTER
	f.add_theme_constant_override("h_separation", 16)
	f.add_theme_constant_override("v_separation", 10)
	f.custom_minimum_size = Vector2(1100, 0)
	for q: int in ids:
		var v := Kit.vbox(3)
		v.add_child(hud.face(q, size, ring))
		var l := Kit.label(nm(q).to_upper(), clampi(int(size * 0.2), 15, 34), Kit.WHITE, Kit.TITLE)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
		if subs.has(q):
			var m := Kit.label(str(subs[q]), clampi(int(size * 0.17), 15, 30), Kit.GOLD, Kit.HEAD)
			m.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			v.add_child(m)
		f.add_child(v)
	_box.add_child(f)


func _find(steps: Array, t: String) -> Dictionary:
	for x: Dictionary in steps:
		if x["tipo"] == t:
			return x
	return {}


# ------------------------------------------------------------------ cartelas

func _trial_cards(x: Dictionary, title: String) -> Array:
	var def: Dictionary = x["d"]["prova"]
	var out: Array = [func() -> void:
		head(def["nome"], Kit.GOLD, title)
		text(str(def.get("texto", "")))
		text(str(def.get("regra", "")), 21, Kit.CYAN)
		air(x["quem"], "rodizio", 2.8)
		if x["quem"].size() <= 8:
			faces(x["quem"], 84)]
	var mo: Array = x["d"].get("momentos", [])
	if not mo.is_empty():
		out.append(func() -> void:
			head("COMO FOI", Kit.GOLD, def["nome"])
			var pick: Array = mo if mo.size() <= 7 else mo.slice(0, 2) + mo.slice(-5)
			for m: Dictionary in pick:
				text(str(m["txt"]), 21))
	return out


func _trial(kind: String, steps: Array) -> Array:
	var x := _find(steps, "prova")
	if x.is_empty():
		return []
	var l := _trial_cards(x, "PROVA DO LÍDER" if kind == "lider" else "PROVA DO ESCUDO")
	if kind == "lider":
		var w: int = _find(steps, "lider")["quem"][0]
		_reels[l.size()] = ["lider", w, -1]
		l.append(func() -> void:
			g.audio.play("vitoria_curta")
			head("NOVA LÍDER" if s.cast[w].sexo == "f" else "NOVO LÍDER", Kit.GOLD, "SEMANA DE PODER")
			air([w], "rosto", 4.0, 0.6)
			faces([w], 130, Kit.GOLD)
			text(say("lider", {"p": s.cast[w], "prova": x["d"]["prova"]["nome"]})))
	else:
		var e := _find(steps, "escudo")
		var c := _find(steps, "castigo")
		l.append(func() -> void:
			head("O ESCUDO", Kit.CYAN, "%s DECIDE" % nm(e["quem"][0]).to_upper())
			air([e["quem"][1], e["quem"][0]], "rodizio", 3.4)
			faces([e["quem"][1]], 140, Kit.CYAN, {e["quem"][1]: "protegid%s no próximo paredão" % ("a" if s.cast[e["quem"][1]].sexo == "f" else "o")})
			if not c.is_empty():
				text("E o castigo da semana vai para " + " e ".join(c["quem"].slice(1).map(nm)) + ".", 24, Color("d79bff")))
	return l


func _nomination(steps: Array) -> Array:
	var ind := _find(steps, "indicacao")
	var vt := _find(steps, "votos")
	var fim := _find(steps, "paredao")
	if ind.is_empty() or vt.is_empty() or fim.is_empty():
		return []
	var out: Array = [func() -> void:
		head("A INDICAÇÃO", Kit.GOLD, "FORMAÇÃO DO PAREDÃO")
		air([ind["quem"][1], ind["quem"][0]], "rodizio", 3.4, 0.6)
		faces([ind["quem"][0], ind["quem"][1]], 130, Kit.GOLD, {ind["quem"][0]: "líder", ind["quem"][1]: "no paredão"})
		text(say("indicacao", {"a": s.cast[ind["quem"][0]], "b": s.cast[ind["quem"][1]]}))]
	var show_votes: bool = vt["d"]["aberto"] or not hud.secret()
	out.append(func() -> void:
		var tally: Dictionary = vt["d"]["tally"]
		var ks: Array = tally.keys()
		ks.sort_custom(func(a: int, b: int) -> bool: return tally[a] > tally[b])
		head("O VOTO DA CASA", Kit.PINK, "VOTO ABERTO" if vt["d"]["aberto"] else "VOTO SECRETO")
		var sub := {}
		for q: int in ks:
			sub[q] = "%d voto%s" % [tally[q], "" if tally[q] == 1 else "s"]
		faces(ks, 120, Kit.PINK, sub)
		if show_votes:
			var gr := GridContainer.new()
			gr.columns = 3
			gr.add_theme_constant_override("h_separation", 26)
			gr.size_flags_horizontal = SIZE_SHRINK_CENTER
			for v: int in vt["d"]["votos"]:
				var detail := "" if hud.secret() else "  (%s)" % WHY.get(vt["d"]["porques"].get(v, ""), "")
				gr.add_child(Kit.label("%s → %s%s" % [nm(v), nm(vt["d"]["votos"][v]), detail], 17, Kit.SOFT))
			_box.add_child(gr))
	for x: Dictionary in steps:
		if x["tipo"] == "contragolpe":
			out.append(func() -> void:
				head("LEVA JUNTO", Kit.RED)
				air(x["quem"], "rodizio", 2.8, 0.7)
				faces(x["quem"], 130, Kit.RED)
				text("%s foi quem mais recebeu votos e puxa %s para o paredão." % [nm(x["quem"][0]), nm(x["quem"][1])]))
		elif x["tipo"] == "veto":
			out.append(func() -> void:
				head("VETO", Kit.CYAN)
				air(x["quem"], "rodizio", 3.0, 0.6)
				text("%s usa o poder e tira %s do paredão." % [nm(x["quem"][0]), nm(x["quem"][1])]))
		elif x["tipo"] == "bate_volta":
			out.append_array(_trial_cards(x, "ÚLTIMA CHANCE"))
			out.append(func() -> void:
				head("ESCAPOU", Kit.GREEN)
				air([x["quem"][0]], "rosto")
				faces([x["quem"][0]], 130, Kit.GREEN)
				text(say("salvo", {"p": s.cast[x["quem"][0]]})))
	out.append(func() -> void:
		g.audio.play("suspense")
		head("PAREDÃO FORMADO", Kit.RED, "O PÚBLICO DECIDE")
		air(fim["quem"], "rodizio", 2.8, 0.8)
		faces(fim["quem"], 150, Kit.RED)
		text(say("paredao", {"lista": fim["quem"].map(nm)})))
	return out


func _elim(steps: Array) -> Array:
	var op := _find(steps, "abre_eliminacao")
	var res := _find(steps, "resultado")
	if op.is_empty() or res.is_empty():
		return []
	var out: Array = [func() -> void:
		head("NOITE DE ELIMINAÇÃO", Kit.RED, "DIA %d" % s.day())
		air(op["quem"], "rodizio", 3.0, 0.7)
		faces(op["quem"], 150, Kit.RED)
		text(say("abertura", {"lista": op["quem"].map(nm)}))]
	for x: Dictionary in steps:
		if x["tipo"] != "eliminado":
			continue
		var p: RefCounted = s.cast[x["quem"][0]]
		var falso: bool = x["d"].get("falso", false)
		var sp := say("eliminacao", {"p": p, "pct": x["d"]["pct"], "dias": p.st["dias"], "fatos": s.facts_of(p, 6), "nomes": [], "n": p.st["paredoes"]})
		out.append(func() -> void:
			_said = sp
			_cor = Kit.RED
			air(op["quem"], "rodizio", 4.2, 0.9)
			g.audio.play("coracao")
			var tg := Kit.tag("O DISCURSO", Kit.RED, 22)
			tg.size_flags_horizontal = SIZE_SHRINK_CENTER
			_box.add_child(tg)
			text(sp, 25, Kit.WHITE, 1240))
		_reels[out.size()] = ["saida", p.id, -1]
		out.append_array(_flashback(p))
		out.append(func() -> void:
			g.audio.play("eliminacao")
			air(s.inside, "rodizio", 2.4, 0.7)       # quem ficou, na hora em que soube
			head(nm(p.id).to_upper(), Kit.RED, ("SECRETO: " if falso and (not hud.secret() or p.id == s.player) else "") + ("ELIMINADA" if p.sexo == "f" else "ELIMINADO"))
			faces([p.id], 190, Kit.RED, {p.id: "" if hud.secret() else ("%.2f%% dos votos" % x["d"]["pct"]).replace(".", ",")})
			if falso and not hud.secret():
				text("A casa acha que acabou. Mas é um paredão falso: %s vai para o quarto secreto." % p.apelido, 23, Color("d79bff")))
	if hud.secret(): return out
	out.append(func() -> void:
		head("O RESULTADO", Kit.GOLD)
		var sub := {}
		for q: int in res["quem"]:
			sub[q] = ("%.2f%%" % res["d"]["pct"][q]).replace(".", ",")
		faces(res["quem"], 170, Kit.GOLD, sub))
	return out


func _wheel(steps: Array) -> Array:
	var ab := _find(steps, "roda_abre")
	var rs: Array = steps.filter(func(x: Dictionary) -> bool: return x["tipo"] == "roda")
	if rs.is_empty():
		return []
	return [func() -> void:
		head("RODA DA VERDADE", Kit.PINK, "TODO MUNDO NA SALA")
		air(s.inside, "sala")
		text("A pergunta da noite: aponte %s." % str(ab["d"]["tema"][1]), 34, Kit.GOLD, 1100)] + _pointings(rs) + [func() -> void:
		head("RODA DA VERDADE", Kit.PINK, "APONTE " + str(ab["d"]["tema"][1]).to_upper())
		var c := {}
		for x: Dictionary in rs:
			c[x["quem"][1]] = int(c.get(x["quem"][1], 0)) + 1
		var ks: Array = c.keys()
		ks.sort_custom(func(a: int, b: int) -> bool: return c[a] > c[b])
		var sub := {}
		for q: int in ks:
			sub[q] = "%d×" % c[q]
		faces(ks.slice(0, 7), 130, Kit.PINK, sub)
		var gr := GridContainer.new()
		gr.columns = 4
		gr.add_theme_constant_override("h_separation", 26)
		gr.size_flags_horizontal = SIZE_SHRINK_CENTER
		for x: Dictionary in rs:
			gr.add_child(Kit.label("%s → %s" % [nm(x["quem"][0]), nm(x["quem"][1])], 19, Kit.SOFT))
		_box.add_child(gr)]


func _pointings(rs: Array) -> Array:
	## Os três apontamentos que mais pesam: quem mais apanhou, por quem tem a relação mais azeda com ele.
	var l := rs.duplicate()
	var c := {}
	for x: Dictionary in rs:
		c[x["quem"][1]] = int(c.get(x["quem"][1], 0)) + 1
	var peso := func(x: Dictionary) -> float:
		var r: PackedFloat32Array = s.cast[x["quem"][0]].rel[x["quem"][1]]
		return int(c[x["quem"][1]]) * 0.2 + (0.0 if hud.secret() else r[Defs.RESS] + r[Defs.RIVA])
	l.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return peso.call(a) > peso.call(b))
	return l.slice(0, 3).map(func(x: Dictionary) -> Callable: return func() -> void:
		head("%s APONTA %s" % [nm(x["quem"][0]).to_upper(), nm(x["quem"][1]).to_upper()], Kit.PINK, "RODA DA VERDADE")
		air([x["quem"][1], x["quem"][0]], "rodizio", 2.6, 0.8)
		faces(x["quem"], 130, Kit.PINK)
		_auto = 6.0)


func _twist(steps: Array) -> Array:
	var d := _find(steps, "dinamica")
	if d.is_empty():
		return []
	return [func() -> void:
		g.audio.play("sino")
		head(str(d["d"]["nome"]).to_upper(), Kit.CYAN, "SURPRESA DA PRODUÇÃO")
		text(str(d["d"]["texto"]))
		for x: Dictionary in steps:
			if x["tipo"] in ["telefone", "poder", "carta"] and not (x["tipo"] == "poder" and hud.secret() and x["quem"][0] != s.player):
				faces(x["quem"], 180, Kit.CYAN)
				if x["tipo"] == "telefone":
					text({"imune": "Quem atendeu ganhou proteção no próximo paredão.", "alvo": "Quem atendeu foi parar na comida básica.", "poder": "Quem atendeu terá voto em dobro.", "comida": "Quem atendeu liberou a comida boa para a casa toda."}[x["d"]["efeito"]], 24, Kit.GOLD)]


func _final(steps: Array) -> Array:
	var c := _find(steps, "campeao")
	if c.is_empty():
		return []
	var w: int = c["quem"][0]
	var fin: Array = c["quem"].duplicate()
	fin.sort()                    # a lista chega na ordem do resultado: mostrar assim entregava o campeão antes da hora
	_reels[2] = ["final", w, c.quem[1] if c.quem.size() > 1 else -1]
	return [func() -> void:
		head("A GRANDE FINAL", Kit.GOLD, "%s, DIA %d" % [g.programa.to_upper(), s.day()])
		air(fin, "rodizio", 3.4, 0.5)
		faces(fin, 170, Kit.GOLD)
		text(say("final", {"lista": fin.map(nm)}))] + _moments(s.story.best, 5, "MELHORES MOMENTOS DA EDIÇÃO") + [func() -> void:
		_cor = Kit.GOLD
		air(fin, "rodizio", 4.0, 0.8)
		text(say("campeao", {"p": s.cast[w], "pct": c["d"]["pct"][w], "fatos": s.facts_of(s.cast[w], 6), "dias": s.day()}), 25, Kit.WHITE, 1240),
	func() -> void:
		g.audio.play("vitoria_curta")
		air([w], "rosto", 4.0, 0.8)
		g.audio.music("vitoria", 0.5)
		head(s.cast[w].nome.to_upper(), Kit.GOLD, "CAMPEÃ" if s.cast[w].sexo == "f" else "CAMPEÃO")
		var sub := {}
		for q: int in c["quem"]:
			sub[q] = ("%.2f%%" % c["d"]["pct"][q]).replace(".", ",")
		faces(c["quem"], 160, Kit.GOLD, sub)
		text("Prêmio de R$ %s" % _money(int(s.cfg["premio"])), 32, Kit.GOLD)]


# ------------------------------------------------------------------ entrada, lembranças e melhores momentos

func entrance() -> void:
	## Primeira noite: o programa abre e apresenta um por um, com a câmera em quem está na casa.
	if s.inside.is_empty():
		return
	_kind = "entrada"
	var l: Array = [func() -> void:
		var logo: Control = preload("res://scripts/reality/ui/logo.gd").new(150.0) if g.programa == "VIGIADOS" else null
		if logo != null:
			logo.size_flags_horizontal = SIZE_SHRINK_CENTER
			_box.add_child(logo)
		else:
			head(g.programa.to_upper(), Kit.PINK)
		air(s.inside, "sala")
		text("%d pessoas, uma casa e %d câmeras. A porta acabou de fechar." % [s.inside.size(), g.cam.points.size()], 32, Kit.GOLD, 1100)
		_said = "Começou! Ninguém aqui se conhecia até hoje de manhã. Daqui para a frente, a gente vai saber até quem deixa louça na pia."
		text(_said, 25, Kit.WHITE, 1100)
		_auto = 11.0]
	for q: int in s.inside:
		l.append(func() -> void:
			var p: RefCounted = s.cast[q]
			head(p.apelido.to_upper(), Kit.CYAN if q % 2 else Kit.PINK, "QUEM ENTRA NA CASA")
			air([q], "anda" if q % 3 == 0 else "rosto", 9.0, 0.3)
			text("%s, %d anos" % [p.nome, p.idade], 32, Kit.GOLD)
			text("%s, de %s" % [p.profissao, p.cidade], 26)
			_auto = 4.2)
	l.append(func() -> void:
		head("A CASA ESTÁ COMPLETA", Kit.GOLD, "DIA 1")
		air(s.inside, "sala"))
	_open(l)


func _names() -> Array:
	return s.cast.map(func(p: RefCounted) -> String: return p.apelido)


func _known(evs: Array) -> Array:
	## Só o que a temporada guardou, sem repetir e sem contar ao jogador o que ele não teria como saber.
	var out: Array = []
	var ids := {}
	for e: Dictionary in evs:
		if ids.has(e["id"]) or (e["quem"] as Array).is_empty() or hud.secret() and e["privado"] and not s.player in e["quem"]:
			continue
		ids[e["id"]] = 1
		out.append(e)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["exib"]) > float(b["exib"]))
	return out


func _moments(evs: Array, k: int, title: String) -> Array:
	var l := _known(evs).slice(0, k)
	l.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["abs"]) < float(b["abs"]))
	return l.map(func(e: Dictionary) -> Callable: return _memory.bind(e, title))


func _memory(e: Dictionary, title: String) -> void:
	## Um acontecimento real da temporada: o dia, quem estava nele e o lugar como está agora.
	var ses: Color = Kit.GOLD
	head("DIA %d" % int(e["dia"]), ses, title)
	place(str(e["sala"]))
	faces((e["quem"] as Array).slice(0, 3), 130, ses)
	text(s.talk.recap(e, _names(), s.trng), 30, Kit.WHITE, 1150)
	var room: String = s.space.room_name(str(e["sala"]))
	if room != "":
		text("Na imagem: %s, agora. O momento foi no dia %d." % [room.to_lower(), int(e["dia"])], 18, Kit.SOFT)
	_auto = 7.0


func _flashback(p: RefCounted) -> Array:
	## O que a pessoa viveu na casa, pelos acontecimentos que foram ao ar.
	var l: Array = s.story.best.duplicate()
	for d: Dictionary in s.story.days:
		l.append_array(d["evs"])
	return _moments(l.filter(func(e: Dictionary) -> bool: return p.id in (e["quem"] as Array).slice(0, 3) and not e["tipo"] in ["chegada", "voto", "festa"]), 3, "A HISTÓRIA DE %s NA CASA" % p.apelido.to_upper())


func _week() -> bool:
	var l: Array = []
	for d: Dictionary in s.story.days.slice(-7):
		l.append_array(d["evs"])
	var c := _moments(l.filter(func(e: Dictionary) -> bool: return float(e["exib"]) > 0.45), 5, "MELHORES MOMENTOS DA SEMANA")
	if c.size() < 3:
		return false
	_kind = "melhores"
	_open([func() -> void:
		head("A SEMANA EM %d MOMENTOS" % c.size(), Kit.GOLD, "DIA %d" % s.day())
		air(s.inside, "sala")
		text(say("resumo"))
		_auto = 9.0] + c)
	return true


func _money(v: int) -> String:
	var t := str(v)
	var o := ""
	for k in t.length():
		if k > 0 and (t.length() - k) % 3 == 0:
			o += "."
		o += t[k]
	return o
