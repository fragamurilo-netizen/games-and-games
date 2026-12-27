extends Control
const Lineup = preload("res://scripts/reality/sim/lineup.gd")
## Janelas da transmissão: câmeras, casa, ficha, relações, histórias, votos, público, redes, números, produção, agenda, menu.

const Kit = preload("res://scripts/reality/ui/kit.gd")
const Comfort := preload("res://scripts/reality/ui/comfort.gd")
const Defs = preload("res://scripts/reality/sim/defs.gd")
const Studio = preload("res://scripts/reality/sim/production.gd")
const Archive = preload("res://scripts/reality/archive.gd")
const Pack = preload("res://scripts/reality/pack.gd")
const TITLES := {"trajetorias": "Trajetórias", "episodios": "Episódios", "edicao": "Ilha de edição", "reprises": "Reprises da edição", "cameras": "Central de câmeras", "casa": "Quem está na casa", "historias": "Histórias da edição", "relacoes": "Mapa de relações", "votos": "Histórico de votos", "publico": "O público", "redes": "O que estão falando", "numeros": "Números da edição", "producao": "Central de produção",
	"calendario": "Agenda", "menu": "Pausa", "retrospectiva": "Retrospectiva", "ficha": "Participante"}
const HIDDEN := ["trajetorias", "episodios", "edicao", "reprises", "publico", "redes", "numeros", "historias", "votos", "producao", "retrospectiva"]

var hud: Control
var g: Node
var s: RefCounted
var open_id := ""
var pid := -1
var _box: PanelContainer
var _body: VBoxContainer
var _dim := "afinidade"
var _view := ""
var _episode := -1
var _hero := -1
var _partner := -1
var _writing := {}


func setup(h: Control) -> void:
	hud = h
	g = h.g
	s = h.s
	mouse_filter = MOUSE_FILTER_IGNORE


func nm(i: int) -> String:
	return s.cast[i].apelido


func close() -> void:
	if _box != null:
		_box.queue_free()
		_box = null
	open_id = ""


func toggle(id: String) -> void:
	if open_id == id:
		close()
	else:
		show_panel(id)


func person(i: int) -> void:
	pid = i
	_view = "perfil"
	show_panel("ficha")


func show_panel(id: String) -> void:
	close()
	open_id = id
	g.audio.play("abrir")
	_box = PanelContainer.new()
	_box.add_theme_stylebox_override("panel", Kit.box(Color(Kit.NIGHT, 0.96), 22, 2, Kit.LINE, 22))
	_box.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var wide: bool = id in ["trajetorias", "episodios", "edicao", "producao", "reprises", "relacoes", "retrospectiva", "casa", "votos", "cameras", "numeros", "ficha", "publico"]
	var w := size.x
	_box.offset_left = 60 if wide else w - 700
	_box.offset_right = -60 if wide else -24
	_box.offset_top = 116
	_box.offset_bottom = -76
	if id == "menu":
		_box.offset_left = w * 0.5 - 230
		_box.offset_right = -(w * 0.5 - 230)
		_box.offset_top = size.y * 0.5 - 270
		_box.offset_bottom = -(size.y * 0.5 - 270)
	add_child(_box)
	var v := Kit.vbox(12)
	_box.add_child(v)
	var h := Kit.hbox(12)
	var symbol := Kit.Symbols.icon(id, 34)
	if symbol != null:
		var icon := TextureRect.new()
		icon.texture = symbol
		icon.self_modulate = Kit.CYAN
		icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		h.add_child(icon)
	var t := Kit.label(str(TITLES[id]).to_upper(), 38, Kit.WHITE, Kit.TITLE)
	t.size_flags_horizontal = SIZE_EXPAND_FILL
	h.add_child(t)
	h.add_child(Kit.button("✕", close, 22))
	v.add_child(h)
	var divider := ColorRect.new()
	divider.custom_minimum_size.y = 2
	divider.color = Kit.LINE
	v.add_child(divider)
	_body = Kit.vbox(10)
	_body.size_flags_vertical = SIZE_EXPAND_FILL
	v.add_child(_body)
	if hud.secret() and id in HIDDEN or id in ["edicao", "producao"] and not Studio.allowed(s):
		_locked()
		return
	call("_p_" + id)


func _refill() -> void:
	Kit.clear(_body)
	call("_p_" + open_id)


func _locked() -> void:
	var l := Kit.label("Você está confinado. Aqui dentro ninguém sabe o que o público pensa.\n\nIsso abre quando você sair da casa.", 26, Kit.SOFT, Kit.BODY, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.size_flags_vertical = SIZE_EXPAND_FILL
	_body.add_child(l)


func _row(c := Color(Kit.PANEL, 0.9)) -> HBoxContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Kit.box(c, 12, 0, Kit.LINE, 9))
	var h := Kit.hbox(12)
	p.add_child(h)
	return h


# ------------------------------------------------------------------ casa e câmeras

func _p_casa() -> void:
	var tools := Kit.hbox(10)
	_body.add_child(tools)
	if not hud.secret():
		tools.add_child(Kit.button("Objetos e últimas atividades", _objects_log, 18, Kit.CYAN))
	elif hud.me != null and not s.cast[s.player].busy and s.cast[s.player].conv < 0:
		tools.add_child(Kit.button("Usar objetos da casa", func() -> void:
			close()
			hud.me._objects(), 18, Kit.CYAN))
	for id: String in ["fornada", "comer_bolo", "cafe_passado"]:
		tools.add_child(Kit.label(s.objects.status(id), 17, Kit.GOLD))
	var gr := GridContainer.new()
	gr.columns = maxi(2, int((size.x - 180) / 440.0))
	gr.add_theme_constant_override("h_separation", 10)
	gr.add_theme_constant_override("v_separation", 10)
	var l: Array = s.cast.duplicate()
	l.sort_custom(func(a: RefCounted, b: RefCounted) -> bool: return (0 if a.in_house() else 1000 - a.out_day) < (0 if b.in_house() else 1000 - b.out_day))
	for p: RefCounted in l:
		var h := _row()
		h.get_parent().size_flags_horizontal = SIZE_EXPAND_FILL
		h.add_child(hud.face(p.id, 84, Kit.GOLD if s.lider == p.id else (Kit.RED if p.id in s.nominated else Kit.LINE)))
		var v := Kit.vbox(1)
		v.size_flags_horizontal = SIZE_EXPAND_FILL
		v.add_child(Kit.label(p.nome, 21, Kit.WHITE, Kit.HEAD))
		v.add_child(Kit.label("%s, %d, %s" % [p.profissao, p.idade, p.uf], 15, Kit.SOFT))
		var now := "saiu no dia %d" % p.out_day if p.status in ["eliminado", "desistiu", "expulso"] else ("no quarto secreto" if p.status == "secreto" else doing(p))
		if p.status == "secreto" and hud.secret() and p.id != s.player:
			now = "saiu"
		v.add_child(Kit.label(now, 16, Kit.CYAN if p.in_house() else Color("6b769e"), Kit.BODY, true))
		h.add_child(v)
		var b := Kit.vbox(4)
		b.add_child(Kit.button("Ficha", func() -> void: person(p.id), 15))
		if p.in_house() and not hud.secret():
			b.add_child(Kit.button("Seguir", func() -> void:
				close()
				g.cam.follow(p.id), 15))
		h.add_child(b)
		if not p.in_house():
			h.get_parent().modulate = Color(1, 1, 1, 0.55)
		gr.add_child(h.get_parent())
	_body.add_child(Kit.scroll(gr))


func _objects_log() -> void:
	if hud.secret(): return
	Kit.clear(_body)
	var bar := Kit.hbox(12)
	bar.add_child(Kit.button("Voltar ao elenco", _refill, 18))
	bar.add_child(Kit.label("A CASA EM USO", 24, Kit.CYAN, Kit.HEAD))
	bar.add_child(Kit.button("Atualizar", _objects_log, 18))
	_body.add_child(bar)
	var grid := Kit.hbox(26)
	grid.size_flags_vertical = SIZE_EXPAND_FILL
	_body.add_child(grid)
	var left := Kit.vbox(8)
	left.custom_minimum_size.x = 505
	var journal := Kit.vbox(8)
	grid.add_child(Kit.scroll(left))
	grid.add_child(Kit.scroll(journal))
	for id: String in ["repor", "fornada", "comer_bolo", "cafe_passado", "sessao", "sinuca", "roda_fogo", "secar_roupa", "regar"]:
		var row := _row()
		var v := Kit.vbox(3)
		v.size_flags_horizontal = SIZE_EXPAND_FILL
		v.add_child(Kit.label(s.objects.bank.acoes[id].nome, 18, Kit.CYAN, Kit.HEAD))
		v.add_child(Kit.label(s.objects.status(id), 19, Kit.WHITE))
		row.add_child(v)
		left.add_child(row.get_parent())
	journal.add_child(Kit.label("EM ANDAMENTO", 20, Kit.GOLD, Kit.HEAD))
	var count := 0
	for i: int in s.inside:
		var a: Dictionary = s.cast[i].act
		if a.get("id") not in s.objects.USE: continue
		count += 1
		var row := _row()
		row.add_child(hud.face(i, 52, Kit.CYAN))
		var label := Kit.label(nm(i) + "   ·   " + str(a.nome), 18, Kit.WHITE, Kit.BODY, true)
		label.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(label)
		row.add_child(Kit.button("Seguir", func() -> void:
			close()
			g.cam.follow(i), 16))
		journal.add_child(row.get_parent())
	if count == 0: journal.add_child(Kit.label("Ninguém usando os objetos agora.", 18, Kit.SOFT))
	journal.add_child(Kit.label("ÚLTIMAS ATIVIDADES", 20, Kit.GOLD, Kit.HEAD))
	var notes: Array = s.flags.casa_viva.recados
	if notes.is_empty(): journal.add_child(Kit.label("O registro começa quando alguém termina uma tarefa.", 18, Kit.SOFT))
	for note: Dictionary in notes:
		var row := _row()
		row.add_child(Kit.label("Dia %d   %02d:%02d" % [note.dia, int(note.min / 60), int(note.min) % 60], 17, Kit.SOFT))
		row.add_child(Kit.label(nm(note.quem), 19, Kit.CYAN, Kit.HEAD))
		var label := Kit.label(note.txt, 18, Kit.WHITE, Kit.BODY, true)
		label.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(label)
		journal.add_child(row.get_parent())


func doing(p: RefCounted) -> String:
	var r: String = s.space.room_name(p.room).to_lower()
	if hud.secret() and p.room != s.cast[s.player].room:
		return "em algum lugar da casa"
	if p.conv >= 0 and s.convs.has(p.conv):
		var c: Dictionary = s.convs[p.conv]
		var o: Array = c["who"].filter(func(x: int) -> bool: return x != p.id).map(nm)
		return "conversando com %s, %s" % [" e ".join(o.slice(0, 2)), r]
	return "%s, %s" % [str(p.act.get("nome", "parad" + ("a" if p.sexo == "f" else "o"))).to_lower(), r]


func _p_cameras() -> void:
	var gr := GridContainer.new()
	gr.columns = maxi(3, int((size.x - 180) / 300.0))
	gr.add_theme_constant_override("h_separation", 8)
	gr.add_theme_constant_override("v_separation", 8)
	var top := Kit.hbox(8)
	var ids := [0, 2, 3, 4] if not hud.secret() else [5, 6]
	for m: int in ids:
		top.add_child(Kit.button(g.cam.NAMES[m], func() -> void:
			if m == 2: g.cam.subject = s.inside[0]
			g.cam.set_mode(m)
			close(), 19, Kit.PINK))
	_body.add_child(top)
	for i in g.cam.points.size():
		var c: Dictionary = g.cam.points[i]
		var here: Array = [] if hud.secret() else s.inside.filter(func(o: int) -> bool: return s.cast[o].room == c["sala"])
		var b := Button.new()
		b.focus_mode = FOCUS_NONE
		b.custom_minimum_size = Vector2(290, 92)
		var v := Kit.vbox(4)
		v.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 10)
		v.mouse_filter = MOUSE_FILTER_IGNORE
		v.add_child(Kit.label(c["nome"], 19, Kit.WHITE, Kit.HEAD))
		var h := Kit.hbox(3)
		h.mouse_filter = MOUSE_FILTER_IGNORE
		for o: int in here.slice(0, 7):
			h.add_child(hud.face(o, 36))
		if here.is_empty():
			h.add_child(Kit.label("vazio" if not hud.secret() else "", 15, Color("6b769e")))
		v.add_child(h)
		b.add_child(v)
		b.disabled = s.player >= 0 and hud.secret()
		b.pressed.connect(func() -> void:
			g.cam.show_point(i)
			close())
		gr.add_child(b)
	_body.add_child(Kit.scroll(gr))


# ------------------------------------------------------------------ ficha

func _p_ficha() -> void:
	var p: RefCounted = s.cast[pid]
	var hide: bool = hud.secret() and pid != s.player
	var h := Kit.hbox(24)
	h.size_flags_vertical = SIZE_EXPAND_FILL
	_body.add_child(h)
	var l := Kit.vbox(6)
	l.custom_minimum_size = Vector2(330, 0)
	h.add_child(l)
	var portrait: PanelContainer = hud.face(pid, 250, Kit.PINK)
	portrait.size_flags_horizontal = SIZE_SHRINK_BEGIN
	l.add_child(portrait)
	l.add_child(Kit.label(p.nome.to_upper(), 30, Kit.WHITE, Kit.TITLE, true))
	l.add_child(Kit.label("%s, %d anos\n%s" % [p.profissao.capitalize() if p.profissao == p.profissao.to_lower() else p.profissao, p.idade, p.bio["origem"]], 18, Kit.SOFT, Kit.BODY, true))
	var activity: String = "Hoje, " + doing(p) if p.in_house() else "Fora da casa desde o dia %d" % p.out_day
	if p.status == "secreto": activity = "Fora da casa" if hide else "No quarto secreto"
	l.add_child(Kit.label(activity, 17, Kit.CYAN, Kit.BODY, true))
	if not hide:
		var e: String = p.emotion()
		l.add_child(Kit.label("Sente: " + ("nada de diferente" if e == "neutro" else str(Defs.db().tracos["emocoes"][e]).to_lower() + cause(p, e)), 17, Kit.GOLD, Kit.BODY, true))
	if p.in_house() and not hud.secret():
		l.add_child(Kit.button("Seguir com a câmera", func() -> void:
			close()
			g.cam.follow(pid), 18, Kit.PINK))
	var r := Kit.vbox(10)
	r.size_flags_horizontal = SIZE_EXPAND_FILL
	h.add_child(r)
	var tabs := Kit.hbox(6)
	r.add_child(tabs)
	var vs := {"perfil": "Perfil", "rotina": "Rotina", "relacoes": "Relações", "lacos": "Laços", "versoes": "Versões", "memorias": "Memórias", "mente": "Cabeça", "carreira": "Trajetória"}
	if hide:
		vs = {"perfil": "Perfil", "relacoes": "Entre vocês"}
	elif hud.secret():
		vs.erase("carreira")
	if g.mode == "sandbox" and Studio.allowed(s): vs["ajustes"] = "Editar"
	if not vs.has(_view): _view = "perfil"
	for k: String in vs:
		var b := Kit.button(vs[k], func() -> void:
			_view = k
			_refill(), 16 if vs.size() > 6 else 18, Kit.PINK if k == _view else Color(0, 0, 0, 0))
		tabs.add_child(b)
	var v := Kit.vbox(8)
	r.add_child(Kit.scroll(v))
	match _view:
		"perfil": _f_profile(p, v, hide)
		"rotina": _f_daily(p, v)
		"relacoes": _f_rel(p, v, hide)
		"lacos": _f_ties(p, v)
		"versoes": _f_reports(p, v)
		"memorias": _f_mem(p, v)
		"mente": _f_mind(p, v)
		"carreira": _f_career(p, v)
		"ajustes": _f_edit(p, v)


func _f_edit(p: RefCounted, v: VBoxContainer) -> void:
	v.add_child(Kit.label("As mudanças valem para as próximas decisões. Memórias e resultados anteriores ficam preservados.", 18, Kit.SOFT, Kit.BODY, true))
	var changes := {"traits": p.traits.duplicate(), "skills": p.skills.duplicate()}
	var save := Kit.button("Aplicar mudanças", func() -> void:
		if Studio.edit_cast(s, p.id, changes):
			_view = "perfil"
			_refill()
			hud.notice("Ficha de %s atualizada." % p.apelido), 19, Kit.PINK)
	v.add_child(save)
	for group: String in changes:
		v.add_child(Kit.label("Personalidade" if group == "traits" else "Aptidões", 22, Kit.CYAN, Kit.HEAD))
		var grid := GridContainer.new()
		grid.columns = 6
		grid.add_theme_constant_override("h_separation", 16)
		v.add_child(grid)
		for key: String in changes[group]:
			var title: String = Defs.db().tracos["nomes"].get(key, key.capitalize())
			var val := Kit.label("", 18, Kit.GOLD)
			val.custom_minimum_size.x = 44
			var slider := HSlider.new()
			slider.custom_minimum_size.x = 210
			slider.min_value = 0
			slider.max_value = 100
			slider.step = 1
			slider.value = roundf(float(changes[group][key]) * 100)
			val.text = str(int(slider.value))
			slider.value_changed.connect(func(x: float) -> void:
				val.text = str(int(x))
				changes[group][key] = x * 0.01)
			grid.add_child(Kit.label(title, 17, Kit.WHITE))
			grid.add_child(slider)
			grid.add_child(val)


func cause(p: RefCounted, e: String) -> String:
	## De onde veio a emoção, em português.
	var c := str(p.emo_cause[Defs.EMO.find(e)])
	if c == "" or c == "<null>":
		return ""
	var k := c.get_slice(":", 0)
	var who := int(c.get_slice(":", 1)) if ":" in c else -1
	var w: String = nm(who) if who >= 0 and who < s.cast.size() else ""
	var t: String = {"voto": "levou voto de %s", "saida": "pela saída de %s", "roda": "pelo que %s disse na roda", "ciume": "por ciúme de %s", "indicacao": "por ter sido indicad" + ("a" if p.sexo == "f" else "o") + " por %s", "castigo": "pelo castigo de %s", "falou_mal": "soube que %s falou mal", "quer_votar": "soube que %s quer votar aqui",
		"traicao": "se sentiu traíd" + ("a" if p.sexo == "f" else "o") + " por %s", "protecao": "foi protegid" + ("a" if p.sexo == "f" else "o") + " por %s", "vazou": "%s vazou um segredo", "paredao": "está no paredão", "salvo": "voltou do paredão", "saudade": "saudade de casa", "fome": "fome", "sono": "sono atrasado", "comida_basica": "comida básica", "festa": "festa", "prova": "a prova",
		"vitoria": "venceu a prova", "falta_privacidade": "falta de privacidade", "confessionario": "desabafou no confessionário", "casa_suja": "a bagunça da casa", "mutirao": "pelo café do mutirão", "figurino": "por preparar um visual", "espelho": "por cuidar da aparência"}.get(k, "")
	if t == "" and Defs.db().inter_by.has(k):
		t = str(Defs.db().inter_by[k]["nome"]).to_lower() + ", com %s"
	if t == "":
		return ""
	return " (" + (t % w if "%s" in t else t) + ")"


func traits_txt(p: RefCounted, k := 6) -> Array:
	var l: Array = p.traits.keys()
	l.sort_custom(func(a: String, b: String) -> bool: return absf(p.traits[a] - 0.5) > absf(p.traits[b] - 0.5))
	return l.slice(0, k).map(func(t: String) -> String: return ("muita " if p.traits[t] > 0.5 else "pouca ") + str(Defs.db().tracos["nomes"][t]).to_lower())


func _f_daily(p: RefCounted, v: VBoxContainer) -> void:
	if hud.secret() and p.id != s.player: return
	var h: Dictionary = s.Routine.ensure(p)
	var book: Dictionary = s.Routine.data()
	var rhythm: Array = book.ritmos.get(p.bio.get("treino", "leve"), book.ritmos.leve)
	var headline := Kit.hbox(22)
	v.add_child(headline)
	var info := Kit.vbox(6)
	info.size_flags_horizontal = SIZE_EXPAND_FILL
	headline.add_child(info)
	info.add_child(Kit.label("NA CASA", 22, Kit.CYAN, Kit.HEAD))
	info.add_child(Kit.label(book.bem_estar[h.estado], 21, Kit.WHITE, Kit.BODY, true))
	info.add_child(Kit.label("Lá fora   ·   " + rhythm[0], 18, Kit.SOFT, Kit.BODY, true))
	info.add_child(Kit.label(book.preferencias.get(p.bio.get("preferencia", "pratico"), ""), 18, Kit.SOFT, Kit.BODY, true))
	var quick := Kit.vbox(5)
	headline.add_child(quick)
	quick.add_child(Kit.label("DESDE A ENTRADA", 18, Kit.GOLD, Kit.HEAD))
	for metric: Array in [["Condicionamento", h.vigor, h.inicio.vigor], ["Massa muscular", h.inicio.musculo + h.massa, h.inicio.musculo], ["Volume corporal", h.inicio.peso + h.volume, h.inicio.peso]]:
		var row := Kit.hbox(12)
		quick.add_child(row)
		var name_ := Kit.label(metric[0], 17, Kit.WHITE)
		name_.custom_minimum_size.x = 162
		row.add_child(name_)
		var number := clampf(metric[1], 0, 1)
		row.add_child(Kit.bar(number, Kit.CYAN, 126, 9))
		var delta := roundi((number - metric[2]) * 100.0)
		row.add_child(Kit.label("%+d" % delta if delta else "—", 18, Kit.WHITE, Kit.HEAD))
	quick.add_child(Kit.label("Variação em pontos de 0 a 100", 15, Kit.SOFT))
	if p.in_house(): Comfort.append(v, s, p)
	if p.id == s.player and p.in_house() or g.mode == "sandbox":
		var actions := Kit.hbox(8)
		v.add_child(actions)
		actions.add_child(Kit.label("Prioridade no piloto", 17, Kit.CYAN, Kit.HEAD))
		for mode: String in book.foco:
			actions.add_child(Kit.button(book.foco[mode], func() -> void:
				h.foco = mode
				_refill(), 17, Kit.PINK if h.foco == mode else Kit.LINE))
		var closet := Kit.hbox(8)
		v.add_child(closet)
		closet.add_child(Kit.label("Vestir por 3 h", 17, Kit.CYAN, Kit.HEAD))
		for i in book.visual.size():
			var bt := Kit.button(book.visual[i], func() -> void:
				if s.Routine.choose(p, s, i): _refill(), 17)
			bt.disabled = p.busy or p.conv >= 0 or not p.act.is_empty() or s.party != "" or not p.in_house()
			bt.tooltip_text = "Troque de roupa quando estiver livre. A roupa de cada atividade tem prioridade."
			closet.add_child(bt)
	v.add_child(Kit.label("Roupa atual   ·   " + book.roupas.get(p.outfit.get_slice(":", 0), "dia a dia"), 17, Kit.SOFT))
	if p.in_house() and h.has("visual"):
		var look := Kit.hbox(8)
		v.add_child(look)
		look.add_child(Kit.label("Ao se vestir   ·   %d °C   ·   %s" % [h.visual.ar, h.visual.legenda], 16, Kit.SOFT))
		if (p.id == s.player or g.mode == "sandbox") and p.looks.get("cabelo", "") not in ["careca", "raspado", ""]:
			look.add_child(Kit.button("Variar penteado" if h.get("penteado_fixo", false) else "Manter original", func() -> void:
				h.penteado_fixo = not h.get("penteado_fixo", false)
				s.Routine.Presentation.review(s, p, true)
				_refill(), 16))
	var task: Dictionary = s.flags.get("mutirao", {})
	if not task.is_empty() and p.in_house():
		var progress := "Café liberado" if task.concluido else "Prazo encerrado" if s.now >= task.fim else "Até as 20 h"
		v.add_child(Kit.label("MUTIRÃO    /    %s    ·    %d de %d    ·    %s" % [task.nome, task.feito, task.meta, progress], 21, Kit.GOLD, Kit.HEAD, true))
		if not task.concluido and s.now < task.fim:
			var jobs: Array = task.acoes.map(func(id: String) -> String: return book.tarefas[id])
			v.add_child(Kit.label("Uma ajuda por pessoa. Vale " + ", ".join(jobs) + ".", 17, Kit.SOFT, Kit.BODY, true))
		if not task.pessoas.is_empty():
			var names: Array = task.pessoas.keys().map(func(id: int) -> String: return nm(id))
			v.add_child(Kit.label("Participaram   ·   " + ", ".join(names), 17, Kit.CYAN, Kit.BODY, true))
	v.add_child(Kit.label("DIÁRIO    /    Últimos sete dias", 21, Kit.WHITE, Kit.HEAD))
	var grid := GridContainer.new()
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 36)
	grid.add_theme_constant_override("v_separation", 7)
	v.add_child(grid)
	for title: String in ["Dia", "Sono", "Movimento", "Refeições¹", "Descanso", "Tarefas"]:
		grid.add_child(Kit.label(title, 17, Kit.CYAN, Kit.HEAD))
	var rows := [h.hoje]
	rows.append_array(h.dias)
	for d: Dictionary in rows:
		var today := not d.has("dia")
		for field: String in [str(d.get("dia", "Hoje")), "%.1f h" % (d.sono / 60.0), "%d min" % d.exercicio, "%.1f" % d.refeicoes, "%d min" % d.pausa, "%d min" % d.casa]:
			grid.add_child(Kit.label(field.replace(".", ","), 17, Kit.GOLD if today else Kit.WHITE))
	v.add_child(Kit.label("¹ Porções equivalentes. O diário contabiliza as atividades ao terminar e fecha às 6 h.", 15, Kit.SOFT, Kit.BODY, true))


func _f_profile(p: RefCounted, v: VBoxContainer, hide: bool) -> void:
	var b: Dictionary = p.bio
	if hide:
		v.add_child(Kit.label("O que vocês já conversaram", 22, Kit.CYAN, Kit.HEAD))
		var topics := {}
		for m: Dictionary in s.cast[s.player].mem:
			if not p.id in m["quem"]: continue
			var key := str(m["d"].get("topico", ""))
			if key == "" or topics.has(key): continue
			topics[key] = true
			v.add_child(Kit.label("Dia %d   ·   %s" % [int(m["abs"] / 1440.0) + 1, key.capitalize()], 19, Kit.WHITE))
		if topics.is_empty(): v.add_child(Kit.label("Vocês ainda não se conhecem bem.", 18, Kit.SOFT))
		return
	for x: Array in [["Por que entrou", b["motivo"]], ["De onde vem", b["familia"]], ["Lá fora", b["situacao"] + "; " + b["redes"]], ["Orgulho", b["conquista"]], ["Sonho", b["sonho"]], ["Gosta de", ", ".join(b["hobbies"]) + "; ouve %s, come %s" % [b["musica"], b["comida"]]]]:
		v.add_child(Kit.label(x[0], 16, Kit.CYAN, Kit.HEAD))
		v.add_child(Kit.label(str(x[1]).left(1).to_upper() + str(x[1]).substr(1) + ".", 19, Kit.WHITE, Kit.BODY, true))
	var fields := {"experiencia": "No trabalho", "passado": "Relacionamentos", "principio": "Leva a sério", "habito": "Rotina", "financeiro": "Plano para o prêmio", "reputacao": "Antes do programa"}
	for field: String in fields:
		if b.has(field):
			v.add_child(Kit.label(fields[field], 16, Kit.CYAN, Kit.HEAD))
			v.add_child(Kit.label(b[field], 19, Kit.WHITE, Kit.BODY, true))
	for x: Array in [["Medo", b["medo"]], ["Insegurança", b["inseguranca"]], ["Carrega", b["frustracao"]], ["Segredo", b["segredo"]]]:
		v.add_child(Kit.label(x[0], 16, Kit.PINK, Kit.HEAD))
		v.add_child(Kit.label(str(x[1]).left(1).to_upper() + str(x[1]).substr(1) + ".", 19, Kit.WHITE, Kit.BODY, true))
	v.add_child(Kit.label("Personalidade marcante", 16, Kit.GOLD, Kit.HEAD))
	v.add_child(Kit.label(", ".join(traits_txt(p, 8)).capitalize().left(1) + ", ".join(traits_txt(p, 8)).substr(1) + ".", 19, Kit.WHITE, Kit.BODY, true))
	var gr := GridContainer.new()
	gr.columns = 6
	gr.add_theme_constant_override("h_separation", 12)
	for t: String in p.traits:
		var tl := Kit.label(Defs.db().tracos["nomes"][t], 14, Kit.SOFT)
		gr.add_child(tl)
		gr.add_child(Kit.bar(p.traits[t], Kit.CYAN, 90, 6))
	v.add_child(gr)


func rel_words(r: PackedFloat32Array) -> Array:
	var o: Array = []
	for x: Array in [[Defs.ATRA, 0.5, "atração", "ff2e7e"], [Defs.INTI, 0.5, "intimidade", "ff9ecb"], [Defs.LEAL, 0.45, "lealdade", "ffc93c"], [Defs.CONF, 0.55, "confiança", "19e3ff"], [Defs.ADMI, 0.4, "admiração", "b49bff"], [Defs.RESS, 0.3, "mágoa", "ff4d4d"], [Defs.RIVA, 0.3, "rivalidade", "ff7a3d"], [Defs.CIUM, 0.3, "ciúme", "c04dff"], [Defs.MEDO, 0.3, "receio", "8a93b8"], [Defs.DEPE, 0.4, "dependência", "e39bff"], [Defs.INTE, 0.4, "interesse no jogo", "ffe08a"]]:
		if r[x[0]] > x[1]:
			o.append([x[2], Color(x[3])])
	return o


func _f_rel(p: RefCounted, v: VBoxContainer, hide: bool) -> void:
	if hide:
		var me: RefCounted = s.cast[s.player]
		v.add_child(Kit.label(hud.me.feel_words(me.rel[pid]), 24, Kit.WHITE, Kit.BODY, true))
		v.add_child(Kit.label("O que você lembra", 18, Kit.CYAN, Kit.HEAD))
		_mem_list(me, v, pid)
		return
	var l: Array = s.cast.filter(func(q: RefCounted) -> bool: return q.id != p.id)
	l.sort_custom(func(a: RefCounted, b: RefCounted) -> bool: return absf(p.rel[a.id][0]) + (1.0 if a.in_house() else 0.0) > absf(p.rel[b.id][0]) + (1.0 if b.in_house() else 0.0))
	for q: RefCounted in l:
		var a: PackedFloat32Array = p.rel[q.id]
		var b: PackedFloat32Array = q.rel[p.id]
		var h := _row()
		h.add_child(hud.face(q.id, 58))
		var x := Kit.vbox(2)
		x.custom_minimum_size = Vector2(190, 0)
		x.add_child(Kit.label(q.apelido, 20, Kit.WHITE, Kit.HEAD))
		x.add_child(Kit.label("fora da casa" if not q.in_house() else ("mesmo grupo" if p.ally >= 0 and p.ally == q.ally else ("casal" if p.partner == q.id else "")), 14, Kit.SOFT))
		h.add_child(x)
		var gr := GridContainer.new()
		gr.columns = 3
		gr.add_theme_constant_override("h_separation", 10)
		var directions := [["sente", a]]
		if not hud.secret(): directions.append(["recebe", b])
		for z: Array in directions:
			gr.add_child(Kit.label(z[0], 14, Kit.SOFT))
			gr.add_child(Kit.bar(absf(z[1][0]), Kit.GREEN if z[1][0] >= 0 else Kit.RED, 150, 9))
			var tg := Kit.hbox(8)
			for wd: Array in rel_words(z[1]).slice(0, 5):
				tg.add_child(Kit.label(wd[0], 15, wd[1]))
			gr.add_child(tg)
		h.add_child(gr)
		if not q.in_house(): h.get_parent().modulate.a = 0.5
		v.add_child(h.get_parent())


const MEM := {"noite_juntos": "a noite com %s", "agressao": "a agressão de %s", "separou": "%s entrou no meio da briga", "bebida_cara": "a bebida na cara: %s", "desabafo": "desabafou com %s", "consolo": "%s consolou", "briga": "brigou com %s", "voto_contra": "levou voto de %s", "beijo": "beijou %s", "flerte": "clima com %s", "fora": "levou um fora ou deu um fora: %s", "mentira": "mentira envolvendo %s", "mentira_descoberta": "descobriu a mentira de %s", "promessa": "promessa entre os dois: %s", "promessa_quebrada": "%s quebrou a palavra",
	"alianca": "fechou com %s", "rompimento": "rompeu com %s", "critica": "crítica: %s", "provocacao": "provocação: %s", "acusacao": "acusação: %s", "defesa": "%s defendeu", "exclusao": "ficou de fora por causa de %s", "segredo": "segredo com %s", "indicacao": "indicação: %s", "eliminacao": "a saída de %s", "imune": "proteção de %s", "castigo": "castigo de %s", "roda_verdade": "a roda da verdade com %s",
	"desculpa": "pedido de desculpa: %s", "pazes": "fez as pazes com %s", "perdao": "perdão: %s", "falou_mal": "%s falou mal", "quer_votar": "%s quer votar aqui", "saudade": "chorou de saudade com %s", "combinou_voto": "combinou voto com %s", "abraco": "abraço de %s", "elogio": "elogio de %s", "piada": "riu com %s", "conversa": "conversa com %s", "fofoca": "fofoca com %s", "danca": "dançou com %s", "casal": "assumiu com %s", "termino": "terminou com %s", "mutirao": "ajudou na tarefa com %s", "cozinhou": "cozinhou com %s", "louca_suja": "a louça e %s", "bebedeira": "bebeu com %s"}


func _mem_list(p: RefCounted, v: VBoxContainer, about := -1) -> void:
	var l: Array = p.mem.filter(func(m: Dictionary) -> bool: return about < 0 or about in m["quem"])
	l.reverse()
	if l.is_empty():
		v.add_child(Kit.label("Nada marcante ainda.", 19, Kit.SOFT))
	for m: Dictionary in l.slice(0, 45):
		var ot: Array = m["quem"].filter(func(x: int) -> bool: return x != p.id).map(nm)
		var h := _row(Color(Kit.GREEN if m["val"] > 0.05 else (Kit.RED if m["val"] < -0.05 else Kit.LINE), 0.16))
		h.add_child(Kit.label("Dia %d" % (int(float(m["abs"]) / 1440.0) + 1), 16, Kit.SOFT, Kit.HEAD))
		var t := str(MEM.get(m["tipo"], str(m["tipo"]).replace("_", " ") + ": %s"))
		if m["tipo"] == "suspeita_voto": t = "suspeita de um voto de %s"
		var x := Kit.label((t % " e ".join(ot.slice(0, 2)) if "%s" in t else t) + ({"falsidade": ", achou falso", "tatica": ", viu como jogo", "arrogancia": ", achou arrogante", "deboche": ", sentiu deboche", "manipulacao": ", sentiu manipulação", "coragem": ", achou corajoso", "verdade": ", doeu porque era verdade", "perseguicao": ", se sentiu alvo"}.get(m["interp"], "")), 18, Kit.WHITE, Kit.BODY, true)
		h.add_child(x)
		if int(m["fonte"]) >= 0:
			h.add_child(Kit.label("ouviu de " + nm(m["fonte"]), 14, Kit.GOLD))
		if float(m["cert"]) < 0.7:
			h.add_child(Kit.label("sem certeza", 14, Kit.SOFT))
		h.add_child(Kit.bar(m["forca"], Kit.CYAN, 70, 6))
		v.add_child(h.get_parent())


func _follow_account(who: int, action: String, key: int) -> void:
	if not hud.secret() or pid != s.player or hud.me == null: return
	if hud.me.ask_about(who, action, key): close()


func _f_reports(p: RefCounted, v: VBoxContainer) -> void:
	if hud.secret() and p.id != s.player: return
	var mine: bool = hud.secret() and p.id == s.player and p.in_house() and hud.me != null
	var keys: Array = s.accounts.recent(p)
	var bar := Kit.hbox(12)
	v.add_child(bar)
	bar.add_child(Kit.label("QUEM DISSE O QUÊ", 26, Kit.WHITE, Kit.TITLE))
	bar.add_child(Kit.label("ÚLTIMOS 5 DIAS", 15, Kit.CYAN, Kit.HEAD))
	var intro := "A confiança é de quem ouviu. Repetir a mesma história não comprova o que aconteceu."
	if mine: intro = "Aqui fica o que chegou até você. Para saber a intenção de voto de alguém, use Jogo na conversa."
	v.add_child(Kit.label(intro, 17, Kit.SOFT, Kit.BODY, true))
	if keys.is_empty():
		v.add_child(Kit.label("Nenhum relato recente sobre votos ou críticas.", 19, Kit.GOLD, Kit.HEAD, true))
	for k: int in keys:
		var r: Dictionary = p.know[k]
		var i: Dictionary = s.infos[k]
		var state: String = r.get("estado", "nova")
		var tint := Kit.GOLD if state in ["nega", "recua", "reserva"] else Kit.CYAN
		var row := _row()
		v.add_child(row.get_parent())
		var src: int = r.f if r.f >= 0 else i.a
		var face: Control = hud.face(src, 60, tint)
		face.size_flags_vertical = SIZE_SHRINK_BEGIN
		row.add_child(face)
		var col := Kit.vbox(6)
		col.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(col)
		var when := "DIA %02d   %s" % [int(r.abs / 1440.0) + 1, Kit.clock(fmod(r.abs, 1440.0))]
		var lead: String = ("Via " + nm(r.f)) if r.f >= 0 else "Presenciou"
		col.add_child(Kit.label("%s    /    %s    ·    %s" % [when, lead, s.accounts.text.estado[state]], 16, tint, Kit.HEAD, true))
		col.add_child(Kit.label(s.accounts.describe(k, p.id if mine else -1), 22, Kit.WHITE, Kit.HEAD, true))
		if r.has("urna"):
			col.add_child(Kit.label("Voto aberto em " + nm(r.urna), 17, Kit.GOLD, Kit.HEAD, true))
		for item: Dictionary in r.get("passos", []):
			col.add_child(Kit.label("%02d   %s    %s   “%s”" % [item.dia, Kit.clock(item.min), nm(item.quem), item.fala], 17, Kit.SOFT, Kit.BODY, true))
		var scale := Kit.hbox(10)
		col.add_child(scale)
		scale.add_child(Kit.bar(r.c, tint, 125, 6))
		var belief := "Leva a sério" if r.c > 0.68 else "Ainda em dúvida" if r.c > 0.36 else "Pouca confiança"
		scale.add_child(Kit.label(belief, 16, tint))
		if not mine: continue
		var options: Dictionary = s.accounts.targets(p, k)
		if options.is_empty(): continue
		var actions := HFlowContainer.new()
		actions.size_flags_horizontal = SIZE_EXPAND_FILL
		col.add_child(actions)
		for action: String in options:
			var who: int = options[action]
			var invite := str({"origem": "Checar com ", "ouvir": "Ouvir ", "avisar": "Avisar ", "mudanca": "Pedir explicação a "}[action]) + nm(who)
			var button := Kit.button(invite, func() -> void: _follow_account(who, action, k), 16, Kit.CYAN if action == "ouvir" else Kit.LINE)
			button.tooltip_text = s.accounts.question(p, s.cast[who], action, k)
			button.focus_mode = FOCUS_ALL
			actions.add_child(button)


func _f_hearts(p: RefCounted, v: VBoxContainer, mine: bool) -> void:
	if not s.cfg.get("adulto", true) or p.idade < 22: return
	var hearts: RefCounted = s.social.hearts
	var book: Dictionary = hearts.bank
	v.add_child(Kit.label(book.perfis[hearts.profile(p)], 18, Kit.SOFT, Kit.BODY, true))
	var ids: Array = p.affairs.keys()
	ids.sort_custom(func(a: int, b: int) -> bool: return p.affairs[a].abs > p.affairs[b].abs)
	for o: int in ids:
		var note: Dictionary = p.affairs[o]
		var row := _row()
		v.add_child(row.get_parent())
		row.add_child(hud.face(o, 76, Kit.PINK))
		var card := Kit.vbox(4)
		card.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(card)
		card.add_child(Kit.label("%s    ·    %s" % [nm(o), book.fases[hearts.phase(p, o)]], 20, Kit.PINK, Kit.HEAD, true))
		if note.get("livre", false):
			card.add_child(Kit.label(book.registros.livre, 16, Kit.GOLD, Kit.BODY, true))
		if note.get("decidiu", p.id) != p.id:
			card.add_child(Kit.label(book.registros.retomar, 16, Kit.GOLD, Kit.BODY, true))
		for step: Dictionary in note.passos.slice(-3):
			card.add_child(Kit.label("Dia %d   ·   %s" % [step.dia, step.texto], 16, Kit.WHITE, Kit.BODY, true))
		if mine and not hearts.options(p, s.cast[o]).is_empty():
			row.add_child(Kit.button(book.nome, func() -> void:
				close()
				hud.me._heart_options(o), 17, Kit.PINK))


func _f_ties(p: RefCounted, v: VBoxContainer) -> void:
	if hud.secret() and p.id != s.player: return
	v.add_child(Kit.label("O QUE FICOU", 26, Kit.WHITE, Kit.TITLE))
	var old: Dictionary = p.bio.get("carreira", {})
	if old.has("reencontro"):
		var memory := "Boas lembranças de " if old.positivo else "Um atrito antigo com "
		v.add_child(Kit.label(memory + nm(old.reencontro) + " voltou à memória na chegada.", 18, Kit.SOFT, Kit.BODY, true))
	var mine: bool = hud.secret() and p.id == s.player and p.in_house() and hud.me != null
	_f_hearts(p, v, mine)
	if p.act.has("dupla") and s.cast[p.act.dupla].act.get("dupla", -1) == p.id:
		var status := "A caminho" if s.now < p.act.juntos else "Agora"
		v.add_child(Kit.label("%s com %s    ·    %s" % [status, nm(p.act.dupla), s.encounters.bank[p.act.id].nome], 20, Kit.CYAN, Kit.HEAD, true))
	var moments: Array = p.encounters.keys()
	moments.sort_custom(func(a: int, b: int) -> bool: return p.encounters[a].abs > p.encounters[b].abs)
	for o: int in moments:
		var m: Dictionary = p.encounters[o]
		if m.ate <= s.now or (m.adiado and not s.cast[o].in_house()): continue
		var summary := "Chamar mais tarde" if m.adiado else "%d min juntos" % int(m.minutos)
		var item := _row()
		v.add_child(item.get_parent())
		item.add_child(hud.face(o, 62))
		var desc := Kit.vbox(4)
		item.add_child(desc)
		desc.add_child(Kit.label("%s    ·    %s" % [nm(o), s.encounters.bank[m.tipo].nome], 19, Kit.WHITE, Kit.HEAD))
		desc.add_child(Kit.label(summary, 17, Kit.GOLD if m.adiado else Kit.CYAN, Kit.BODY))
	for o: int in p.outreach:
		var note: String = s.bonds.reminder(p, o)
		if note.is_empty() or not s.cast[o].in_house(): continue
		var entry := _row()
		v.add_child(entry.get_parent())
		var todo := Kit.label(nm(o) + "    ·    " + note, 19, Kit.CYAN, Kit.HEAD, true)
		todo.size_flags_horizontal = SIZE_EXPAND_FILL
		entry.add_child(todo)
		if mine and not s.bonds.apart(p, o):
			entry.add_child(Kit.button("Retomar", func() -> void:
				close()
				hud.me._repair_options(o), 18, Kit.CYAN))
	var ids: Array = p.ties.keys()
	ids.sort_custom(func(a: int, b: int) -> bool: return p.ties[a].desde > p.ties[b].desde)
	if ids.is_empty() and v.get_child_count() == 1:
		v.add_child(Kit.label("Aqui ficam as feridas, as segundas chances e os gestos que mudam uma relação.", 19, Kit.SOFT, Kit.BODY, true))
	for o: int in ids:
		var r: Dictionary = p.ties[o]
		var phase: String = r.fase if s.now < r.ate else "frio"
		var color := Kit.CYAN if phase in ["reparo", "gratidao", "troca"] else (Kit.GOLD if phase == "teste" else Color("ff88a9") if phase == "magoa" else Kit.SOFT)
		var row := _row()
		v.add_child(row.get_parent())
		var photo: PanelContainer = hud.face(o, 78)
		photo.size_flags_vertical = SIZE_SHRINK_CENTER
		row.add_child(photo)
		var lines := Kit.vbox(4)
		lines.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(lines)
		lines.add_child(Kit.label("%s   /   %s" % [nm(o), s.bonds.LABEL[phase]], 21, color, Kit.HEAD, true))
		var tip: String = s.bonds.HINT[phase]
		if r.pausa > s.now: tip = "Pediu espaço por mais %d h." % ceili((r.pausa - s.now) / 60.0)
		elif phase == "teste": tip = "Espera uma atitude de cuidado. Restam %d h." % ceili((r.ate - s.now) / 60.0)
		elif not s.cast[o].in_house(): tip = "Fora da casa"
		lines.add_child(Kit.label(tip, 17, Kit.WHITE, Kit.BODY, true))
		if mine and phase in ["magoa", "teste", "gratidao"] and s.cast[o].in_house() and not s.bonds.apart(p, o):
			var action := Kit.button("Retribuir" if phase == "gratidao" else "Decidir", func() -> void:
				close()
				hud.me._tie_options(o), 18, color)
			action.size_flags_vertical = SIZE_SHRINK_CENTER
			row.add_child(action)
		for step: Dictionary in r.passos:
			var stamp := "D%02d   %02d:%02d" % [step.dia, int(step.min / 60.0), step.min % 60]
			lines.add_child(Kit.label(stamp + "    " + step.txt, 16, Kit.SOFT, Kit.BODY, true))


func _f_mem(p: RefCounted, v: VBoxContainer) -> void:
	_mem_list(p, v)


func _f_mind(p: RefCounted, v: VBoxContainer) -> void:
	v.add_child(Kit.label("Estratégia: " + str(Defs.db().regras["estrategias"][p.strat]["nome"]), 24, Kit.GOLD, Kit.HEAD))
	var gp: Dictionary = s.strat.group(p.ally)
	v.add_child(Kit.label("Sem aliança." if gp.is_empty() else "Joga com %s: %s." % [gp["nome"], ", ".join(gp["membros"].filter(func(x: int) -> bool: return x != p.id).map(nm))], 19, Kit.WHITE, Kit.BODY, true))
	if p.vote_target >= 0:
		v.add_child(Kit.label("Pensa em votar em %s." % nm(p.vote_target), 19, Kit.PINK))
	var GN := {"esclarecer": "perguntar a %s sobre o voto", "romance": "se aproximar de %s", "reconciliar": "se acertar com %s", "tirar_a_limpo": "tirar satisfação com %s", "alianca": "trazer %s para perto", "romper": "se afastar de %s", "voto": "convencer %s a votar junto", "aparecer": "aparecer mais"}
	for x: Dictionary in p.goals:
		var t: String = GN.get(x["tipo"], x["tipo"])
		v.add_child(Kit.label("Quer " + (t % nm(x["alvo"]) if "%s" in t else t) + ".", 19, Kit.CYAN))
		if x.has("plano"):
			var actions: Array = x["plano"].map(func(k: String) -> String: return Defs.db().inter_by[k]["nome"])
			v.add_child(Kit.label("   " + "   ›   ".join(actions), 17, Kit.SOFT, Kit.BODY, true))
	var gr := GridContainer.new()
	gr.columns = 6
	gr.add_theme_constant_override("h_separation", 12)
	for i in Defs.EMO.size():
		gr.add_child(Kit.label(Defs.db().tracos["emocoes"][Defs.EMO[i]], 15, Kit.SOFT))
		gr.add_child(Kit.bar(p.emo[i], Kit.PINK if i in [1, 2, 3, 4, 5, 6, 9, 10, 14, 16, 18] else Kit.GREEN, 100, 7))
	v.add_child(gr)
	var ks: Array = p.know.keys()
	ks.reverse()
	v.add_child(Kit.label("O que sabe (ou acha que sabe)", 18, Kit.CYAN, Kit.HEAD))
	for k: int in ks.slice(0, 14):
		var i: Dictionary = s.infos.get(k, {})
		if not i.is_empty() and i["a"] != p.id:
			var tx: String = {"falou_mal": "%s falou mal de %s", "quer_votar": "%s quer votar em %s", "votou": "%s votou em %s", "alianca": "%s e %s têm um acordo", "beijo": "%s beijou %s", "noite": "%s e %s passaram a noite juntos", "briga": "%s e %s brigaram", "promessa": "%s prometeu proteger %s", "defendeu": "%s defendeu %s"}.get(i["tipo"], "") 
			if tx != "":
				v.add_child(Kit.label(tx % [nm(i["a"]), nm(i["b"])] + ("  ·  confiança de %d%%" % roundi(p.know[k]["c"] * 100) if hud.secret() else ("  (é mentira)" if not i["ok"] else "")), 17, Kit.WHITE if hud.secret() or i["ok"] else Color("d79bff")))


func _f_career(p: RefCounted, v: VBoxContainer) -> void:
	var prev: Dictionary = p.bio.get("carreira", {})
	if not prev.is_empty():
		v.add_child(Kit.label("ANTES DESTA EDIÇÃO", 19, Kit.CYAN, Kit.HEAD))
		v.add_child(Kit.label("%d participações    ·    %d dias na casa    ·    %d títulos    ·    %d provas vencidas" % [prev.edicoes, prev.dias, prev.titulos, prev.vitorias], 19, Kit.WHITE, Kit.BODY, true))
	if not hud.secret(): v.add_child(Kit.button("Assistir à trajetória", func() -> void: highlights_for(p.id), 20, Kit.CYAN))
	var st: Dictionary = p.st
	var gr := GridContainer.new()
	gr.columns = 4
	gr.add_theme_constant_override("h_separation", 26)
	gr.add_theme_constant_override("v_separation", 8)
	for x: Array in [["Dias na casa", st["dias"]], ["Provas vencidas", "%d de %d" % [st["vitorias"], st["provas"]]], ["Lideranças", st["lider"]], ["Paredões", st["paredoes"]], ["Votos recebidos", st["votos_recebidos"]], ["Conflitos", st["conflitos"]], ["Pazes", st["pazes"]], ["Beijos", st["beijos"]], ["Conversas", st["conversas"]], ["Confessionário", st["confess"]], ["Alianças", st["aliancas"]], ["Mentiras", st["mentiras"]], ["Promessas quebradas", st["promessas_quebradas"]], ["Advertências", st.get("advertencias", 0)], ["Seguidores", Archive.num(st["seguidores"])], ["Exposição", int(st["exposicao"])], ["Festas", st["festas"]]]:
		var c := Kit.vbox(0)
		c.add_child(Kit.label(str(x[1]), 30, Kit.WHITE, Kit.TITLE))
		c.add_child(Kit.label(x[0], 15, Kit.SOFT))
		gr.add_child(c)
	v.add_child(gr)
	# corpo: o que o treino e o sol fizeram
	v.add_child(Kit.label("Preparo", 18, Kit.CYAN, Kit.HEAD))
	var fg := GridContainer.new()
	fg.columns = 6
	fg.add_theme_constant_override("h_separation", 14)
	for x: Array in [["Força", "forca"], ["Fôlego", "resistencia"], ["Agilidade", "agilidade"], ["Equilíbrio", "equilibrio"], ["Natação", "natacao"], ["Coordenação", "coordenacao"]]:
		fg.add_child(Kit.label(x[0], 16, Kit.SOFT))
		fg.add_child(Kit.bar(float(p.skills.get(x[1], 0.4)), Kit.GREEN, 150, 9))
	v.add_child(fg)
	var body: Array = []
	if p.fit > 0.08: body.append("treinando firme" if p.fit > 0.3 else "começou a treinar")
	if p.burn > 0.4: body.append("queimou no sol")
	elif p.tan > 0.3: body.append("com marca de sol")
	if not body.is_empty():
		v.add_child(Kit.label("Hoje: " + ", ".join(body) + ".", 17, Kit.GOLD))
	v.add_child(Kit.label("Popularidade dia a dia", 18, Kit.CYAN, Kit.HEAD))
	v.add_child(chart([p.id], 150))
	v.add_child(Kit.label("Votos dados: " + ", ".join(st["votos_dados"].map(func(x: Array) -> String: return "dia %d %s" % [x[0], nm(x[1])])), 17, Kit.SOFT, Kit.BODY, true))
	for a: Dictionary in s.story.story_of(p.id):
		v.add_child(Kit.label(a["titulo"] + ": " + a["caps"][-1]["txt"], 18, Kit.WHITE, Kit.BODY, true))


func chart(ids: Array, hgt := 260) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(400, hgt)
	c.size_flags_horizontal = SIZE_EXPAND_FILL
	var h: Array = s.audience.pop_hist
	var cols := [Kit.PINK, Kit.CYAN, Kit.GOLD, Kit.GREEN, Color("b49bff"), Color("ff7a3d"), Color("6fd3ff"), Color("e39bff")]
	c.draw.connect(func() -> void:
		var w := c.size.x - 90.0
		var mid := hgt * 0.62
		c.draw_rect(Rect2(0, 0, w, hgt), Color(Kit.DEEP, 0.8))
		c.draw_line(Vector2(0, mid), Vector2(w, mid), Kit.LINE, 1.0)
		if h.size() < 2:
			return
		# a escala acompanha os dados: diferença pequena também precisa aparecer
		var top := 0.08
		for day: Variant in h:
			for i: int in ids:
				top = maxf(top, absf(float(day[i])))
		var used: Array = []
		for k in ids.size():
			var pts := PackedVector2Array()
			var end: int = h.size() if s.cast[ids[k]].out_day < 0 else mini(h.size(), s.cast[ids[k]].out_day)
			for d in end:
				pts.append(Vector2(w * d / maxf(1, h.size() - 1), clampf(mid - float(h[d][ids[k]]) / top * hgt * 0.56, 4.0, hgt - 4.0)))
			if pts.size() > 1:
				c.draw_polyline(pts, cols[k % cols.size()], 2.5, true)
				var ly := pts[-1].y + 5.0
				for t in 12:
					if used.any(func(y: float) -> bool: return absf(y - ly) < 15.0):
						ly += 15.0
				used.append(ly)
				c.draw_string(Kit.HEAD, Vector2(pts[-1].x + 6, ly), nm(ids[k]), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, cols[k % cols.size()]))
	return c


# ------------------------------------------------------------------ relações

func _p_relacoes() -> void:
	var sec: bool = hud.secret()
	var top := Kit.hbox(6)
	for d: String in ["afinidade", "confianca", "atracao", "lealdade", "ressentimento", "rivalidade", "ciume", "admiracao"]:
		top.add_child(Kit.button(Defs.db().tracos["relacoes"][d], func() -> void:
			_dim = d
			_refill(), 17, Color(Kit.REL_COL[d]) if d == _dim else Color(0, 0, 0, 0)))
	_body.add_child(top)
	_body.add_child(Kit.label("A linha sai de quem sente. Aponte para um rosto para ver só as dele. " + ("Você só vê o que você mesmo sente." if sec else "Anel colorido: aliança."), 16, Kit.SOFT))
	var c := Control.new()
	c.size_flags_vertical = SIZE_EXPAND_FILL
	c.size_flags_horizontal = SIZE_EXPAND_FILL
	_body.add_child(c)
	var ids: Array = s.inside.duplicate()
	if not sec: ids.sort_custom(func(a: int, b: int) -> bool: return s.cast[a].ally * 100 + a < s.cast[b].ally * 100 + b)
	var st := {"hot": -1}
	var gc := [Kit.GOLD, Kit.CYAN, Kit.GREEN, Color("ff7a3d"), Color("b49bff"), Kit.PINK]
	var gi := {}
	for x: Dictionary in s.strat.active_groups():
		gi[x["id"]] = gi.size()
	var pos := func(k: int) -> Vector2:
		var a := TAU * k / ids.size() - PI * 0.5
		return c.size * 0.5 + Vector2(cos(a) * minf(c.size.x * 0.4, c.size.y * 0.95), sin(a) * (c.size.y * 0.5 - 52))
	var ix: int = Defs.REL.find(_dim)
	c.draw.connect(func() -> void:
		for i in ids.size():
			for j in ids.size():
				if i == j or sec and ids[i] != s.player or st["hot"] >= 0 and st["hot"] != ids[i]:
					continue
				var v: float = (s.cast[ids[i]].rel[ids[j]] as PackedFloat32Array)[ix]
				if absf(v) < (0.38 if st["hot"] < 0 and not sec else 0.12):
					continue
				var a: Vector2 = pos.call(i)
				var b: Vector2 = pos.call(j)
				var m := (a + b) * 0.5 + (b - a).orthogonal() * 0.12
				var pts := PackedVector2Array()
				for t in 13:
					pts.append(a.lerp(m, t / 12.0).lerp(m.lerp(b, t / 12.0), t / 12.0))
				var col := Color(Kit.REL_COL[_dim]) if v > 0 else Kit.RED
				c.draw_polyline(pts, Color(col, clampf(absf(v), 0.25, 0.95)), 1.0 + absf(v) * 5.0, true)
				c.draw_circle(pts[10], 2.5 + absf(v) * 3.5, col))
	for i in ids.size():
		var p: RefCounted = s.cast[ids[i]]
		var ring: Color = gc[int(gi[p.ally]) % gc.size()] if not sec and gi.has(p.ally) else Kit.LINE
		var f: PanelContainer = hud.face(ids[i], 66, ring)
		f.mouse_filter = MOUSE_FILTER_STOP
		f.tooltip_text = p.nome
		c.add_child(f)
		f.mouse_entered.connect(func() -> void:
			st["hot"] = ids[i]
			c.queue_redraw())
		f.mouse_exited.connect(func() -> void:
			st["hot"] = -1
			c.queue_redraw())
		var l := Kit.label(p.apelido, 16, Kit.WHITE, Kit.HEAD)
		c.add_child(l)
		c.resized.connect(func() -> void:
			f.position = pos.call(i) - Vector2(33, 33)
			l.position = pos.call(i) + Vector2(-28, 32))
	if not sec:
		var leg := Kit.hbox(18)
		for x: Dictionary in s.strat.active_groups():
			leg.add_child(Kit.label("● %s (%d)" % [x["nome"], x["membros"].size()], 17, gc[int(gi[x["id"]]) % gc.size()], Kit.HEAD))
		_body.add_child(leg)


func highlights_for(person: int) -> void:
	_hero = person
	_partner = -1
	show_panel("trajetorias")


func _p_trajetorias() -> void:
	if _hero < 0:
		_hero = s.story.clips[0].quem[0] if not s.story.clips.is_empty() else 0
	var bar := Kit.hbox(16)
	_body.add_child(bar)
	bar.add_child(Kit.button("Histórias", func() -> void: show_panel("historias"), 20))
	bar.add_child(hud.face(_hero, 64, Kit.GOLD))
	var who := OptionButton.new()
	var with_who := OptionButton.new()
	with_who.add_item("Qualquer pessoa", 0)
	for p: RefCounted in s.cast:
		who.add_item(p.nome, p.id)
		if p.id != _hero: with_who.add_item(p.nome, p.id + 1)
	who.select(who.get_item_index(_hero))
	with_who.select(with_who.get_item_index(_partner + 1))
	who.item_selected.connect(func(index: int) -> void:
		_hero = who.get_item_id(index)
		_partner = -1
		_refill())
	with_who.item_selected.connect(func(index: int) -> void:
		_partner = with_who.get_item_id(index) - 1
		_refill())
	bar.add_child(who)
	bar.add_child(Kit.label("com", 21, Kit.SOFT))
	bar.add_child(with_who)
	if _partner >= 0: bar.add_child(hud.face(_partner, 64, Kit.PINK))
	var scenes: Array = s.story.highlights(_hero, _partner)
	if scenes.is_empty():
		var msg := "Nenhuma cena dessa dupla foi ao ar. Escolha outra combinação." if _partner >= 0 else "Ainda não há cenas dessa pessoa. A produção fecha um episódio por dia às 6h."
		_body.add_child(Kit.label(msg, 23, Kit.GOLD, Kit.BODY, true))
		return
	var row := Kit.hbox(18)
	row.add_child(Kit.button("Assistir à sequência", func() -> void: g.play_clip(scenes[0], scenes.slice(1)), 21, Kit.CYAN))
	var count := "1 cena" if scenes.size() == 1 else "%d cenas" % scenes.size()
	row.add_child(Kit.label("%s    /    Melhores momentos em ordem cronológica" % count, 21, Kit.SOFT))
	_body.add_child(row)
	var list := Kit.vbox(8)
	for ev: Dictionary in scenes: list.add_child(_scene_row(ev).get_parent())
	_body.add_child(Kit.scroll(list))


# ------------------------------------------------------------------ histórias, votos, público, redes

func _p_historias() -> void:
	_body.add_child(Kit.button("Trajetórias  ·  Pessoa ou dupla", func() -> void: show_panel("trajetorias"), 21, Kit.GOLD))
	_body.add_child(Kit.button("Ver episódios  ·  %d disponíveis" % s.story.days.size(), func() -> void: show_panel("episodios"), 21, Kit.CYAN))
	_body.add_child(Kit.button("Assistir às reprises  ·  %d cenas" % s.story.clips.size(), func() -> void: show_panel("reprises"), 21, Kit.PINK))
	var v := Kit.vbox(8)
	var l: Array = s.story.arcs.duplicate()
	l.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["ult"] * 2 + a["calor"] > b["ult"] * 2 + b["calor"])
	if l.is_empty():
		v.add_child(Kit.label("A edição ainda está se desenhando. As histórias aparecem conforme as pessoas se conhecem.", 20, Kit.SOFT, Kit.BODY, true))
	for a: Dictionary in l.slice(0, 40):
		var h := _row()
		var who: Array = s.strat.group(a["quem"][0]).get("membros", []) if a["tipo"] == "grupo" else a["quem"]
		for q: int in who.slice(0, 2):
			h.add_child(hud.face(q, 58))
		var x := Kit.vbox(1)
		x.size_flags_horizontal = SIZE_EXPAND_FILL
		x.add_child(Kit.label(a["titulo"], 22, {"romance": Kit.PINK, "rivalidade": Kit.RED, "traicao": Color("d79bff"), "mentira": Color("d79bff"), "virada": Kit.GREEN, "grupo": Kit.GOLD}.get(a["tipo"], Kit.WHITE), Kit.HEAD, true))
		for c: Dictionary in a["caps"].slice(-3):
			x.add_child(Kit.label("Dia %d. %s" % [c["dia"], c["txt"]], 16, Kit.SOFT, Kit.BODY, true))
		h.add_child(x)
		v.add_child(h.get_parent())
	_body.add_child(Kit.scroll(v))


func _p_votos() -> void:
	var v := Kit.vbox(12)
	var rs: Array = s.results.duplicate()
	rs.reverse()
	if rs.is_empty():
		v.add_child(Kit.label("O primeiro paredão ainda não aconteceu.", 21, Kit.SOFT))
	for r: Dictionary in rs:
		var h := _row()
		var t := Kit.label("DIA %d\n%s" % [r["dia"], {"casa": "voto da casa", "publico": "voto do público", "final": "final"}[r["tipo"]]], 20, Kit.GOLD, Kit.HEAD)
		t.custom_minimum_size = Vector2(150, 0)
		h.add_child(t)
		var fl := HFlowContainer.new()
		fl.size_flags_horizontal = SIZE_EXPAND_FILL
		fl.add_theme_constant_override("h_separation", 16)
		if r["tipo"] == "casa":
			fl.add_child(Kit.label("%s indicou %s" % [nm(r["lider"]), nm(r["ind"])], 17, Kit.CYAN))
			for o: int in r["votos"]:
				fl.add_child(Kit.label("%s → %s" % [nm(o), nm(r["votos"][o])], 17))
		else:
			for o: int in r["pct"]:
				var c := Kit.hbox(6)
				c.add_child(hud.face(o, 52, Kit.RED if o in r["sai"] else Kit.LINE))
				c.add_child(Kit.label(("%s\n%.2f%%" % [nm(o), r["pct"][o]]).replace(".", ","), 17, Kit.RED if o in r["sai"] else Kit.WHITE, Kit.HEAD))
				fl.add_child(c)
		h.add_child(fl)
		v.add_child(h.get_parent())
	_body.add_child(Kit.scroll(v))


func _p_publico() -> void:
	var v := Kit.vbox(12)
	var ids: Array = s.inside.duplicate()
	ids.sort_custom(func(a: int, b: int) -> bool: return s.audience.popularity(a) > s.audience.popularity(b))
	if not s.audience.ratings.is_empty():
		v.add_child(Kit.label("Audiência de ontem: %s pontos. Maior da edição: %s." % [str(s.audience.ratings[-1]).replace(".", ","), str(s.audience.ratings.max()).replace(".", ",")], 20, Kit.GOLD, Kit.HEAD))
	v.add_child(chart(ids.slice(0, 5) + (ids.slice(-2) if ids.size() > 7 else []), 230))
	var gr := GridContainer.new()
	var segs: Array = s.audience.segs
	gr.columns = segs.size() + 3
	gr.add_theme_constant_override("h_separation", 6)
	gr.add_theme_constant_override("v_separation", 5)
	gr.add_child(Control.new())
	gr.add_child(Kit.label("geral", 14, Kit.WHITE, Kit.HEAD))
	gr.add_child(Kit.label("torcida", 14, Kit.GOLD, Kit.HEAD))
	for sg: Dictionary in segs:
		var l := Kit.label(sg["nome"], 13, Kit.SOFT, Kit.HEAD, true)
		l.custom_minimum_size = Vector2(105, 0)
		gr.add_child(l)
	for o: int in ids:
		gr.add_child(Kit.label(nm(o), 18, Kit.WHITE, Kit.HEAD))
		gr.add_child(_heat(s.audience.popularity(o)))
		gr.add_child(_heat(s.audience.fan[o], true))
		for k in segs.size():
			gr.add_child(_heat(s.audience.op[k][o]))
	v.add_child(gr)
	_body.add_child(Kit.scroll(v))


func _heat(x: float, gold := false) -> PanelContainer:
	var p := PanelContainer.new()
	var c := Kit.GOLD if gold else (Kit.GREEN if x >= 0 else Kit.RED)
	p.add_theme_stylebox_override("panel", Kit.box(Color(c, clampf(absf(x) * 1.4, 0.06, 0.9)), 6, 0, c, 4))
	p.size_flags_horizontal = SIZE_EXPAND_FILL
	var l := Kit.label("%+d" % roundi(x * 100) if not gold else str(roundi(x * 100)), 16, Kit.WHITE, Kit.HEAD)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(l)
	return p


func _p_redes() -> void:
	var a: RefCounted = s.audience
	if not a.polls.is_empty():
		var poll: Dictionary = a.polls[0]
		var row := Kit.hbox(10)
		var pct: Dictionary = poll["pct"]
		_body.add_child(Kit.label("Enquete do dia %d   /   Quem se destacou?" % poll["dia"], 20, Kit.CYAN, Kit.HEAD))
		for id: int in pct:
			row.add_child(Kit.label("%s  %.1f%%" % [nm(id), pct[id]], 17, Kit.WHITE))
		_body.add_child(row)
	var tr := HFlowContainer.new()
	for t: Dictionary in a.trends:
		tr.add_child(Kit.tag("%s  %s" % [t["tag"], Archive.num(t["n"])], Kit.PANEL2, 18, Kit.CYAN))
	_body.add_child(tr)
	var v := Kit.vbox(8)
	if a.feed.is_empty():
		v.add_child(Kit.label("As redes esquentam depois do primeiro programa.", 20, Kit.SOFT))
	var AV := {"fa": Kit.PINK, "torcida": Kit.PINK, "hater": Kit.RED, "humor": Kit.GOLD, "noticia": Kit.CYAN, "influencer": Color("b49bff"), "analista": Kit.GREEN, "casual": Kit.SOFT}
	for p: Dictionary in a.feed.slice(0, 60):
		var h := _row()
		var av := PanelContainer.new()
		av.add_theme_stylebox_override("panel", Kit.box(AV.get(p["tipo"], Kit.SOFT), 22, 0, Kit.LINE, 4))
		av.custom_minimum_size = Vector2(44, 44)
		av.size_flags_vertical = SIZE_SHRINK_BEGIN
		var il := Kit.label(str(p["nome"]).substr(1, 1).to_upper(), 24, Kit.NIGHT, Kit.TITLE)
		il.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		av.add_child(il)
		h.add_child(av)
		var x := Kit.vbox(1)
		x.size_flags_horizontal = SIZE_EXPAND_FILL
		x.add_child(Kit.label("%s   dia %d" % [p["nome"], p["dia"]], 16, Kit.SOFT, Kit.HEAD))
		x.add_child(Kit.label(p["txt"], 19, Kit.WHITE, Kit.BODY, true))
		x.add_child(Kit.label("♥ %s    %s comentários" % [Archive.num(p["curtidas"]), Archive.num(p["coments"])], 15, Kit.PINK if p["viral"] > 1.2 else Kit.SOFT))
		for reply: Dictionary in p.get("respostas", []).slice(0, 2):
			x.add_child(Kit.label("    %s   %s" % [reply["nome"], reply["txt"]], 16, Kit.SOFT, Kit.BODY, true))
		for clip: Dictionary in s.story.clips:
			if clip["id"] == p["ev"]:
				x.add_child(Kit.button("Ver o trecho", func() -> void: g.play_clip(clip), 16))
				break
		h.add_child(x)
		h.add_child(hud.face(p["quem"], 46))
		v.add_child(h.get_parent())
	_body.add_child(Kit.scroll(v))


func _p_numeros() -> void:
	var cols := [["Participante", ""], ["Dias", "dias"], ["Provas", "vitorias"], ["Líder", "lider"], ["Paredões", "paredoes"], ["Votos", "votos_recebidos"], ["Conflitos", "conflitos"], ["Pazes", "pazes"], ["Beijos", "beijos"], ["Conversas", "conversas"], ["Mentiras", "mentiras"], ["Alianças", "aliancas"], ["Exposição", "exposicao"], ["Seguidores", "seguidores"]]
	var gr := GridContainer.new()
	gr.columns = cols.size()
	gr.add_theme_constant_override("h_separation", 14)
	gr.add_theme_constant_override("v_separation", 8)
	for c: Array in cols:
		var b := Kit.button(c[0], func() -> void:
			_dim = c[1]
			_refill(), 17)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		gr.add_child(b)
	var l: Array = s.cast.duplicate()
	if s.cast[0].st.has(_dim):
		l.sort_custom(func(a: RefCounted, b: RefCounted) -> bool: return a.st[_dim] > b.st[_dim])
	for p: RefCounted in l:
		for c: Array in cols:
			if c[1] == "":
				gr.add_child(Kit.label(p.apelido, 21, Kit.WHITE if p.in_house() else Color("6b769e"), Kit.HEAD))
			else:
				var n := Kit.label(Archive.num(int(p.st[c[1]])), 19, Kit.GOLD if c[1] == _dim else Kit.SOFT, Kit.MONO)
				n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				gr.add_child(n)
	_body.add_child(Kit.scroll(gr))
	if _dim in ["", "dias"] or not s.cast[0].st.has(_dim):
		_dim = "afinidade"


# ------------------------------------------------------------------ agenda, produção, menu, retrospectiva

func _p_calendario() -> void:
	var v := Kit.vbox(6)
	var last := -1
	for a: Dictionary in s.agenda.slice(0, 26):
		if a["etapa"] == "fim_festa":
			continue
		var d := int(a["abs"] / 1440.0) + 1
		if d != last:
			v.add_child(Kit.label("DIA %d%s" % [d, " (HOJE)" if d == s.day() else ""], 22, Kit.GOLD, Kit.TITLE))
			last = d
		var h := _row()
		h.add_child(Kit.label(Kit.clock(fmod(a["abs"], 1440.0)), 20, Kit.CYAN, Kit.MONO))
		h.add_child(Kit.label(Defs.db().regras["etapas"].get(a["etapa"], a["etapa"]), 20))
		if a["etapa"] == "eliminacao" and not hud.secret() and a["k"] >= 0:
			h.add_child(Kit.label({0: "paredão falso", 1: "sai uma pessoa"}.get(s.plan[a["k"]], "saem %d" % s.plan[a["k"]]), 16, Kit.RED))
		if Studio.allowed(s) and a["etapa"] != "final":
			for offset: int in [-60, 60]:
				h.add_child(Kit.button("−1 h" if offset < 0 else "+1 h", func() -> void:
					if Studio.advance_slot(s, a, offset): _refill()
					else: hud.notice("O horário conflita com a programação.", Kit.GOLD), 16))
		v.add_child(h.get_parent())
	_body.add_child(Kit.scroll(v))


func _p_producao() -> void:
	## Poderes da direção: a casa reage, mas ninguém recebe ordem de sentir nada.
	var v := Kit.vbox(8)
	v.add_child(Kit.label("Orçamento: R$ %s mil.  Audiência de ontem: %s." % [budget(), str(s.audience.ratings[-1]).replace(".", ",") if not s.audience.ratings.is_empty() else "ainda não medida"], 20, Kit.GOLD, Kit.HEAD))
	var nav := Kit.hbox(12)
	nav.add_child(Kit.button("Montar o episódio", func() -> void: show_panel("edicao"), 23, Kit.PINK))
	nav.add_child(Kit.button("Episódios", func() -> void: show_panel("episodios"), 22))
	nav.add_child(Kit.button("Programação", func() -> void: show_panel("calendario"), 22))
	nav.add_child(Kit.button("Reprises", func() -> void: show_panel("reprises"), 22))
	v.add_child(nav)
	_production_tools(v)
	v.add_child(Kit.label("Chamar ao confessionário", 20, Kit.CYAN, Kit.HEAD))
	var fl := HFlowContainer.new()
	for o: int in s.inside:
		fl.add_child(Kit.button(nm(o), func() -> void: _call(o), 16))
	v.add_child(fl)
	v.add_child(Kit.label("Surpresas (entram agora)", 20, Kit.CYAN, Kit.HEAD))
	var f2 := HFlowContainer.new()
	for d: Dictionary in Defs.db().regras["dinamicas"]:
		var b := Kit.button("%s  R$ 40 mil" % d["nome"], func() -> void:
			if _pay(40):
				s.flags["dinamica"] = d
				_now("dinamica"), 16)
		b.tooltip_text = d["texto"]
		f2.add_child(b)
	v.add_child(f2)
	v.add_child(Kit.label("Tema da próxima festa", 20, Kit.CYAN, Kit.HEAD))
	var f3 := HFlowContainer.new()
	for d: Dictionary in Defs.db().regras["festas"]:
		f3.add_child(Kit.button(d["nome"], func() -> void:
			s.flags["festa_tema"] = d
			hud.notice("Próxima festa: " + d["nome"], Kit.PINK), 16, Color(d["cores"][0])))
	v.add_child(f3)
	var program := Kit.hbox(8)
	v.add_child(program)
	var style := OptionButton.new()
	var guest := OptionButton.new()
	for theme: Array in Lineup.STYLES: style.add_item(theme[1])
	for artist: Array in Lineup.SHOWS: guest.add_item(artist[0])
	program.add_child(style)
	program.add_child(guest)
	var details := Kit.label("", 18, Kit.SOFT, Kit.BODY, true)
	var display := func(_index: int) -> void:
		var d := Lineup.program(style.selected, guest.selected)
		details.text = d.nome + "     /     " + "   →   ".join(d.lista)
	style.item_selected.connect(display)
	guest.item_selected.connect(display)
	display.call(0)
	program.add_child(Kit.button("Agendar atração", func() -> void:
		var d := Lineup.program(style.selected, guest.selected)
		s.flags.festa_tema = d
		hud.notice(d.nome + " com " + d.artista, Kit.GOLD), 18, Kit.CYAN))
	v.add_child(details)
	var f4 := Kit.hbox(8)
	f4.add_child(Kit.button("Dar uma festa agora  R$ 80 mil", func() -> void:
		if s.party == "" and _pay(80): _now("festa"), 18, Kit.PINK))
	f4.add_child(Kit.button("Roda da Verdade agora  R$ 20 mil", func() -> void:
		if _pay(20): _now("roda_verdade"), 18, Kit.PINK))
	f4.add_child(Kit.button("Mandar comida boa  R$ 15 mil", func() -> void:
		if _pay(15):
			s.basic.clear()
			s.comida_pronta = 1.0
			for o: int in s.inside: s.cast[o].feel(0, 0.2, "festa")
			hud.notice("A despensa encheu", Kit.GREEN), 18))
	v.add_child(f4)
	v.add_child(Kit.label("Regras da edição", 20, Kit.CYAN, Kit.HEAD))
	for x: Array in [["voto_aberto", "Votação sempre aberta"], ["contragolpe", "Contragolpe do mais votado"], ["bate_volta", "Bate e volta"], ["castigo", "Castigo da semana"], ["alcool", "Bebida nas festas"], ["adulto", "Conteúdo adulto (palavrão, brigas, dança solo, noites do casal)"], ["gravura", "Nudez artística no box (silhueta, requer conteúdo adulto)"], ["quarto_secreto", "Quarto secreto no paredão falso"], ["desistencia", "Podem desistir"]]:
		var c := CheckButton.new()
		c.text = x[1]
		c.focus_mode = FOCUS_NONE
		c.button_pressed = bool(s.cfg.get(x[0], false))
		c.toggled.connect(func(on: bool) -> void: s.cfg[x[0]] = on)
		v.add_child(c)
	_body.add_child(Kit.scroll(v))


func budget() -> int:
	return Studio.cash(s)


func _pay(k: int) -> bool:
	if not Studio.spend(s, k):
		hud.notice("Espere a cerimônia terminar." if s.cer.active else "O orçamento não cobre.", Kit.RED)
		return false
	return true


func _now(etapa: String) -> void:
	if s.cer.active:
		hud.notice("Espere a cerimônia terminar", Kit.GOLD)
		return
	s.agenda.append({"abs": s.now + 0.5, "etapa": etapa, "k": -1})
	s.agenda.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["abs"] < b["abs"])
	close()


func _call(o: int) -> void:
	var p: RefCounted = s.cast[o]
	if not Studio.allowed(s) or not p.in_house() or p.busy or p.conv >= 0 or p.act.get("id", "") == "dormir":
		hud.notice(p.apelido + " não pode vir agora", Kit.GOLD)
		return
	var e: Dictionary = s.confess(p, true)
	Kit.clear(_body)
	var h := Kit.hbox(18)
	h.add_child(hud.face(o, 190, Kit.PINK))
	var v := Kit.vbox(8)
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	v.add_child(Kit.label(p.apelido.to_upper() + " NO CONFESSIONÁRIO", 26, Kit.GOLD, Kit.TITLE))
	v.add_child(Kit.label(str(e["d"].get("pergunta", "")), 20, Kit.CYAN, Kit.BODY, true))
	for t: String in e["d"].get("txt", []):
		v.add_child(Kit.label(t, 22, Kit.WHITE, Kit.BODY, true))
	h.add_child(v)
	_body.add_child(h)
	var tools := Kit.hbox(10)
	tools.add_child(Kit.button("Voltar", _refill, 19))
	tools.add_child(Kit.button("Assistir na casa", func() -> void: g.play_clip(e), 20, Kit.CYAN))
	tools.add_child(Kit.button("Destacar na edição", func() -> void:
		if Studio.pin(s, e.id):
			hud.notice("Seleção atualizada")
			show_panel("edicao")
		else: hud.notice("Confira os três destaques e o horário de fechamento.", Kit.GOLD), 20, Kit.PINK))
	_body.add_child(tools)
	g.audio.say(" ".join(e["d"].get("txt", []).slice(0, 2)), p.voz, p.emotion())
	if g.refiner.enabled: _interview(p, e)


func _interview(p: RefCounted, e: Dictionary) -> void:
	var topics := OptionButton.new()
	topics.add_theme_font_size_override("font_size", 21)
	topics.add_item("Sem pauta  /  Como você está se sentindo?")
	for fact: Dictionary in e.d.fatos:
		topics.add_item("Dia %02d   /   %s   /   %s" % [fact.dia, str(fact.tipo).replace("_", " ").capitalize(), " e ".join(fact.nomes)])
	if not e.d.fatos.is_empty(): topics.select(1)
	_body.add_child(topics)
	var row := Kit.hbox(12)
	var question := LineEdit.new()
	question.name = "PerguntaDaProducao"
	question.max_length = 180
	question.size_flags_horizontal = SIZE_EXPAND_FILL
	question.placeholder_text = "Pergunte sobre a lembrança selecionada…"
	question.add_theme_font_size_override("font_size", 21)
	row.add_child(question)
	var reply := Kit.label("", 23, Kit.WHITE, Kit.BODY, true)
	row.add_child(Kit.button("Perguntar", func() -> void:
		var q := question.text.strip_edges()
		if q.is_empty() or not Studio.allowed(s) or not p.in_house(): return
		if not e in s._day_evs:
			hud.notice("Esta edição já fechou.", Kit.GOLD)
			return
		var context := {"nome": p.apelido, "cidade": p.cidade, "trabalho": p.profissao, "humor": p.emotion(), "pergunta": q}
		if topics.selected > 0:
			var fact: Dictionary = e.d.fatos[topics.selected - 1]
			context["lembrança"] = {"dia": fact.dia, "pessoas": fact.nomes, "ocorrido": fact.tipo, "impressão": fact.interp, "certeza": fact.cert}
		row.hide()
		topics.hide()
		reply.text = "Gravando resposta…"
		var fallback := "Prefiro pensar um pouco mais antes de responder sobre isso."
		g.refiner.refine("entrevista", context, fallback, func(answer: String) -> void:
			if not is_inside_tree() or g.s != s or not is_instance_valid(reply) or not reply.is_inside_tree(): return
			if not e in s._day_evs or not Studio.allowed(s):
				reply.text = "A edição foi fechada antes da resposta."
				return
			if answer == fallback:
				reply.text = "Sem resposta do modelo local. Tente novamente."
				row.show()
				topics.show()
				return
			e.d["repregunta"] = q
			e.d.txt.append(answer)
			reply.text = "“%s”   /   %s" % [q, answer]
			g.audio.say(answer, p.voz, p.emotion())), 20, Kit.PINK))
	_body.add_child(row)
	_body.add_child(reply)


func _p_menu() -> void:
	g.audio.play("clique")
	var v := Kit.vbox(12)
	if s.finished: v.add_child(Kit.button("Retrospectiva", func() -> void: show_panel("retrospectiva"), 21, Kit.GOLD))
	for x: Array in [["Continuar", close], ["Salvar", func() -> void:
			var ok: bool = g.save("temporada_%d" % s.seed_v)
			hud.notice("Temporada salva" if ok else "Não consegui salvar", Kit.GREEN if ok else Kit.RED)
			close()], ["Gráficos: " + GraphicsQuality.label(GraphicsQuality.current_id()), func() -> void:
			GraphicsQuality.set_level(GraphicsQuality.next_id(GraphicsQuality.current_id()))
			GraphicsQuality.apply(g.get_viewport(), g.house)
			_refill()], ["Tela cheia", func() -> void:
			var w := get_window()
			w.mode = Window.MODE_WINDOWED if w.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN],
			["Voz do Windows: " + ("ligada" if g.audio.tts else "desligada"), func() -> void:
			g.audio.tts = not g.audio.tts
			_refill()], ["Salvar e ir ao menu", func() -> void:
			g.save("auto")
			g.open_menu.call_deferred()]]:
		v.add_child(Kit.button(x[0], x[1], 24, Kit.PINK if x[0] == "Continuar" else Color(0, 0, 0, 0)))
	_body.add_child(v)


func _p_retrospectiva() -> void:
	var v := Kit.vbox(12)
	if s.champion >= 0:
		var h := Kit.hbox(24)
		h.add_child(hud.face(s.champion, 230, Kit.GOLD))
		var x := Kit.vbox(4)
		x.add_child(Kit.label(("CAMPEÃ" if s.cast[s.champion].sexo == "f" else "CAMPEÃO") + " DE " + g.programa.to_upper(), 24, Kit.GOLD, Kit.TITLE))
		x.add_child(Kit.label(s.cast[s.champion].nome.to_upper(), 56, Kit.WHITE, Kit.TITLE))
		var count: int = s.cast[s.champion].st["paredoes"]
		var risk := "1 paredão" if count == 1 else "%d paredões" % count
		x.add_child(Kit.label("%d dias, %s, %s seguidores" % [s.day(), risk, Archive.num(s.cast[s.champion].st["seguidores"])], 22, Kit.SOFT))
		x.add_child(Kit.label("Prêmio de R$ %s" % Archive.num(s.cfg["premio"]), 25, Kit.GOLD, Kit.HEAD))
		x.add_child(Kit.button("Rever a temporada em cenas", func() -> void: show_panel("reprises"), 20, Kit.GOLD))
		x.add_child(Kit.button("Rever trajetória de " + nm(s.champion), func() -> void: highlights_for(s.champion), 20, Kit.CYAN))
		h.add_child(x)
		v.add_child(h)
	v.add_child(Kit.label("A CORRIDA PELA PREFERÊNCIA", 26, Kit.CYAN, Kit.TITLE))
	var ids: Array = [s.champion] if s.champion >= 0 else []
	for o: Dictionary in s.out_order.slice(-6):
		if not o["id"] in ids: ids.append(o["id"])
	v.add_child(chart(ids, 260))
	v.add_child(Kit.label("AS HISTÓRIAS DA EDIÇÃO", 26, Kit.PINK, Kit.TITLE))
	var l: Array = s.story.arcs.duplicate()
	l.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["caps"].size() > b["caps"].size())
	l = l.slice(0, 12)
	l.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["caps"][-1]["dia"] < b["caps"][-1]["dia"])
	for a: Dictionary in l:
		v.add_child(Kit.label("Dia %d   ·   %s   /   %s" % [a["caps"][-1]["dia"], a["titulo"], a["caps"][-1]["txt"]], 19, Kit.WHITE, Kit.BODY, true))
	v.add_child(Kit.label("SEIS MESES DEPOIS", 26, Kit.GOLD, Kit.TITLE))
	for x: Dictionary in Archive.afterlife(s):
		var h := _row()
		h.add_child(hud.face(x["id"], 48))
		h.add_child(Kit.label(x["txt"], 19, Kit.WHITE, Kit.BODY, true))
		v.add_child(h.get_parent())
	_body.add_child(Kit.scroll(v))
	var b := Kit.hbox(10)
	b.add_child(Kit.button("Nova temporada", func() -> void: g.open_menu.call_deferred(), 22, Kit.PINK))
	_body.add_child(b)


func _production_tools(v: VBoxContainer) -> void:
	if Pack.has_art():
		var options := Kit.hbox(12)
		options.add_child(Kit.label("Cenografia", 23, Kit.CYAN, Kit.HEAD))
		for style: String in Pack.STYLES:
			var chosen: bool = g.house.finishes.style == style
			options.add_child(Kit.button(style, func() -> void:
				s.cfg["decor"] = style
				g.house.finishes.select(style)
				close()
				hud.notice("Casa " + style), 20, Kit.GOLD if chosen else Kit.PANEL))
		v.add_child(options)
	var config := Studio.config()
	if s.flags.has("balanco"):
		var balance: Dictionary = s.flags["balanco"]
		v.add_child(Kit.label("Último contrato   /   %s   ·   %d cenas   ·   R$ %+d mil" % [balance["nome"], balance["cenas"], balance["valor"]], 18, Kit.GOLD))
	v.add_child(Kit.label("Patrocínio do próximo episódio", 22, Kit.CYAN, Kit.HEAD))
	var offers := Kit.hbox(12)
	for i in config["contratos"].size():
		var deal: Dictionary = config["contratos"][i]
		var h := _row()
		h.get_parent().size_flags_horizontal = SIZE_EXPAND_FILL
		var col := Kit.vbox(5)
		col.size_flags_horizontal = SIZE_EXPAND_FILL
		col.add_child(Kit.label(deal["nome"], 23, Kit.WHITE, Kit.HEAD))
		col.add_child(Kit.label(deal["texto"], 18, Kit.SOFT, Kit.BODY, true))
		col.add_child(Kit.label("R$ %d mil   /   multa de R$ %d mil" % [deal["paga"], deal["multa"]], 17, Kit.GOLD))
		var b := Kit.button("Contratado" if s.flags.get("contrato", -1) == i else "Assinar", func() -> void:
			if Studio.sign_contract(s, i): _refill()
			else: hud.notice("Saldo insuficiente para cobrir a multa.", Kit.GOLD), 18, Kit.PINK)
		b.disabled = s.flags.has("contrato")
		col.add_child(b)
		h.add_child(col)
		offers.add_child(h.get_parent())
	v.add_child(offers)
	var lights := Kit.hbox(12)
	lights.add_child(Kit.label("Iluminação da casa", 21, Kit.CYAN, Kit.HEAD))
	for i in config["cenarios"].size():
		var item: Dictionary = config["cenarios"][i]
		lights.add_child(Kit.button(item["nome"], func() -> void:
			s.flags["cenario"] = i
			g.house.set_palette(i)
			_refill(), 18, Color(item["cor"]) if i == s.flags.get("cenario", 0) else Kit.PANEL2))
	v.add_child(lights)
	v.add_child(Kit.label("Criar prova   /   Escolha a mecânica, o atributo em destaque e a dificuldade.", 21, Kit.CYAN, Kit.HEAD))
	var row := Kit.hbox(10)
	var purpose := OptionButton.new()
	purpose.add_item("Liderança")
	purpose.add_item("Imunidade")
	var base := OptionButton.new()
	base.custom_minimum_size.x = 280
	var input := LineEdit.new()
	input.placeholder_text = "Nome da prova"
	input.max_length = 38
	input.custom_minimum_size.x = 300
	var skill := OptionButton.new()
	var skills := ["Força", "Equilíbrio", "Coordenação", "Resistência", "Memória", "Concentração", "Raciocínio", "Agilidade", "Natação", "Cozinha"]
	for label: String in skills: skill.add_item(label)
	var level := OptionButton.new()
	for label: String in ["Leve", "Média", "Difícil"]: level.add_item(label)
	level.select(1)
	var fill := func(idx: int) -> void:
		base.clear()
		for proof: Dictionary in Defs.db().provas:
			if ["lider", "imunidade"][idx] in proof["uso"] and (s.inside.size() >= 6 or proof["tipo"] not in ["dupla", "equipe"]):
				base.add_item(proof["nome"])
				base.set_item_metadata(base.item_count - 1, proof)
	purpose.item_selected.connect(fill)
	fill.call(0)
	for ctrl: Control in [purpose, base, input, skill, level]: row.add_child(ctrl)
	row.add_child(Kit.button("Agendar   R$ 35 mil", func() -> void:
		var use: String = ["lider", "imunidade"][purpose.selected]
		if Studio.commission(s, base.get_item_metadata(base.selected), input.text, [0.25, 0.55, 0.9][level.selected], Defs.SKILLS[skill.selected], use):
			_refill()
		else: hud.notice("Confira o nome, o saldo e se há uma prova livre na agenda.", Kit.GOLD), 18, Kit.PINK))
	v.add_child(row)
	for use: String in ["lider", "imunidade"]:
		if s.flags.has("prova_" + use):
			var trial: Dictionary = s.flags["prova_" + use]
			v.add_child(Kit.label("Próxima disputa de %s   /   %s   ·   Base em %s" % ["liderança" if use == "lider" else "imunidade", trial["nome"], trial["origem"]], 18, Kit.GOLD))
	var num := Studio.eligible(s).size()
	if s.flags.has("repescagem"):
		v.add_child(Kit.label("%s voltou pela repescagem no dia %d." % [nm(s.flags["repescagem"]["id"]), s.flags["repescagem"]["dia"]], 18, Kit.GREEN))
	else:
		var b := Kit.button("Repescagem por voto popular   ·   %d elegíveis   ·   R$ 120 mil" % num, func() -> void:
			if Studio.return_vote(s) >= 0: close()
			else: hud.notice("Confira o saldo e a programação.", Kit.GOLD), 18)
		b.disabled = num < 2
		b.tooltip_text = "Exige duas eliminações por voto, sem paredão em curso e com vaga para uma saída extra."
		v.add_child(b)


func _scene_row(e: Dictionary) -> HBoxContainer:
	var h := _row()
	var hh := Kit.vbox(2)
	hh.custom_minimum_size.x = 120
	hh.add_child(Kit.label("DIA %02d" % e["dia"], 21, Kit.CYAN, Kit.TITLE))
	hh.add_child(Kit.label(Kit.clock(fmod(e["abs"], 1440.0)), 18, Kit.SOFT, Kit.MONO))
	h.add_child(hh)
	for id: int in e["quem"].slice(0, 2): h.add_child(hud.face(id, 62))
	var col := Kit.vbox(4)
	col.size_flags_horizontal = SIZE_EXPAND_FILL
	var names: Array = e["quem"].slice(0, 3).map(nm)
	var d: Dictionary = e["d"]
	var action: String = Defs.db().inter_by.get(d.get("inter", ""), {}).get("nome", str(e["tipo"]).replace("_", " ").capitalize())
	col.add_child(Kit.label("%s   /   %s    ·    %s" % [action, " e ".join(names), s.space.room_name(e["sala"])], 22, Kit.WHITE, Kit.HEAD, true))
	if not d.get("trecho", []).is_empty():
		var l: Dictionary = d["trecho"][0]
		col.add_child(Kit.label("%s  “%s”" % [nm(l["id"]), l["txt"]], 18, Kit.SOFT, Kit.BODY, true))
	elif d.has("pergunta"):
		col.add_child(Kit.label(d["pergunta"], 18, Kit.SOFT, Kit.BODY, true))
	h.add_child(col)
	if not d.get("trecho", []).is_empty() or (e["tipo"] == "confessionario" and not d.get("txt", []).is_empty()):
		h.add_child(Kit.button("Assistir", func() -> void: g.play_clip(e), 19, Kit.CYAN))
	return h


func _p_reprises() -> void:
	var row := Kit.hbox(16)
	row.add_child(Kit.button("Histórias", func() -> void: show_panel("historias"), 19))
	row.add_child(Kit.button("Episódios", func() -> void: show_panel("episodios"), 19, Kit.PINK))
	if Studio.allowed(s): row.add_child(Kit.button("Produção", func() -> void: show_panel("producao"), 19))
	row.add_child(Kit.label("Reencenações 3D dos diálogos que foram ao ar. A casa para durante a reprise.", 19, Kit.SOFT))
	_body.add_child(row)
	var v := Kit.vbox(8)
	if s.story.clips.is_empty(): v.add_child(Kit.label("O primeiro episódio fecha às 6h da manhã.", 24, Kit.GOLD))
	for clip: Dictionary in s.story.clips:
		v.add_child(_scene_row(clip).get_parent())
	_body.add_child(Kit.scroll(v))


func _p_edicao() -> void:
	var selected: Array = s.flags.get("destaques", [])
	var row := Kit.hbox(16)
	row.add_child(Kit.button("Produção", func() -> void: show_panel("producao"), 20))
	row.add_child(Kit.tag("%d / 3 DESTAQUES" % selected.size(), Kit.PINK, 20))
	row.add_child(Kit.label("A ordem de escolha define a abertura. Às 6h a produção completa o episódio.", 19, Kit.SOFT))
	row.add_child(Kit.button("Atualizar", _refill, 18))
	_body.add_child(row)
	if s.flags.has("contrato"):
		var deal: Dictionary = Studio.config()["contratos"][s.flags["contrato"]]
		_body.add_child(Kit.label("Contrato   /   %s    ·    %s" % [deal["nome"], deal["texto"]], 20, Kit.GOLD, Kit.HEAD))
	var scenes: Array = s._day_evs.filter(func(ev: Dictionary) -> bool: return not ev.d.get("reservado", false))
	scenes.reverse()
	scenes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var x := selected.find(a["id"])
		var y := selected.find(b["id"])
		if x >= 0 or y >= 0: return x >= 0 and (y < 0 or x < y)
		return s.audience.airtime(a) > s.audience.airtime(b))
	var v := Kit.vbox(8)
	for ev: Dictionary in scenes.slice(0, 72):
		var h := _scene_row(ev)
		var pos := selected.find(ev["id"])
		var button := Kit.button("Retirar  ·  %02d" % (pos + 1) if pos >= 0 else "Destacar", func() -> void:
			if not Studio.pin(s, ev["id"]): hud.notice("A edição mudou ou já tem três destaques.", Kit.GOLD)
			_refill(), 19, Kit.PINK if pos >= 0 else Kit.PANEL2)
		h.add_child(button)
		v.add_child(h.get_parent())
	_body.add_child(Kit.scroll(v))


func _p_episodios() -> void:
	var days: Array = s.story.days
	var nav := Kit.hbox(16)
	_body.add_child(nav)
	nav.add_child(Kit.button("Histórias", func() -> void: show_panel("historias"), 21))
	nav.add_child(Kit.button("Reprises", func() -> void: show_panel("reprises"), 21))
	nav.add_child(Kit.button("Trajetórias", func() -> void: show_panel("trajetorias"), 21, Kit.GOLD))
	if days.is_empty():
		_body.add_child(Kit.label("Às 6h a produção fecha o primeiro episódio. Volte depois para assistir.", 24, Kit.GOLD))
		return
	if _episode < 0: _episode = days.size() - 1
	var day: Dictionary = days[_episode]
	var scenes := []
	var facts := PackedStringArray()
	var start := Kit.button("Anterior", func() -> void: _change_episode(-1), 20)
	var end := Kit.button("Próximo", func() -> void: _change_episode(1), 20)
	start.disabled = _episode == 0
	end.disabled = _episode == days.size() - 1
	nav.add_child(start)
	nav.add_child(Kit.tag("EP. %02d   /   %02d" % [_episode + 1, days.size()], Kit.PINK, 22))
	nav.add_child(end)
	nav.add_child(Kit.label("Audiência   %s pontos" % str(day.audiencia).replace(".", ","), 23, Kit.GOLD, Kit.HEAD))
	var events: Array = day.evs.duplicate()
	events.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.abs < b.abs)
	var list := Kit.vbox(8)
	for ev: Dictionary in events:
		var data: Dictionary = ev.d
		var title: String = Defs.db().inter_by.get(data.get("inter", ""), {}).get("nome", str(ev.tipo).replace("_", " ").capitalize())
		var names := " e ".join(ev.quem.slice(0, 3).map(nm))
		facts.append("%s · %s · %s" % [title, names, s.space.room_name(ev.sala)])
		if (not data.get("trecho", []).is_empty() and data.has("palco")) or (ev.tipo == "confessionario" and not data.get("txt", []).is_empty()):
			scenes.append(ev)
		list.add_child(_scene_row(ev).get_parent())
	var bar := Kit.hbox(14)
	_body.add_child(bar)
	if not scenes.is_empty():
		bar.add_child(Kit.button("Assistir em sequência   /   %d cenas" % scenes.size(), func() -> void:
			g.play_clip(scenes[0], scenes.slice(1)), 22, Kit.CYAN))
	var first := " / ".join(facts.slice(0, 2))
	var text := str(day.get("chamada", first))
	if text != "":
		var summary := Kit.label(text, 22, Kit.WHITE, Kit.HEAD, true)
		summary.size_flags_horizontal = SIZE_EXPAND_FILL
		bar.add_child(summary)
	if g.refiner.enabled and not facts.is_empty() and not day.has("chamada"):
		var index := _episode
		var write := Kit.button("Escrevendo…" if _writing.has(index) else "Gerar chamada com IA", func() -> void:
			_synopsis(index, facts, first), 18, Kit.PINK)
		write.disabled = _writing.has(index)
		bar.add_child(write)
	elif day.has("chamada"):
		bar.add_child(Kit.tag("CHAMADA IA", Kit.PANEL, 17, Kit.SOFT))
	_body.add_child(Kit.scroll(list))


func _change_episode(delta: int) -> void:
	_episode = clampi(_episode + delta, 0, s.story.days.size() - 1)
	_refill()


func _synopsis(index: int, facts: PackedStringArray, fallback: String) -> void:
	if hud.secret() or _writing.has(index): return
	_writing[index] = true
	_refill()
	g.refiner.refine("chamada_tv", {"cenas": "\n".join(facts)}, fallback, func(result: String) -> void:
		if not is_inside_tree() or g.s != s: return
		_writing.erase(index)
		if result != fallback: s.story.days[index]["chamada"] = result
		else: hud.notice("Sem resposta utilizável. Mantivemos os destaques originais.", Kit.GOLD)
		if open_id == "episodios" and index == _episode: _refill())
