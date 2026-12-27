extends Control
## Seleção do elenco: grade de retratos reais, ficha de quem está escolhido, troca, sorteio,
## favoritos, importação e exportação, e "este sou eu". `cards` são fichas de CastGen.card.

signal changed

const K = preload("res://scripts/reality/ui/kit.gd")
const L = preload("res://scripts/reality/ui/logo.gd")
const Editor = preload("res://scripts/reality/ui/editor.gd")
const CastGen = preload("res://scripts/reality/sim/cast_gen.gd")
const Defs = preload("res://scripts/reality/sim/defs.gd")
const FACE := Vector2i(320, 400)
## Frases por traço: [quando é alto, quando é baixo]. {o} concorda com a pessoa.
const SAY := {
	"extroversao": ["Puxa assunto até com a parede", "Prefere um canto quieto a uma roda cheia"], "empatia": ["Sente a dor dos outros", "Demora a notar quando alguém está mal"],
	"ambicao": ["Quer o prêmio e não esconde", "Não faz questão de ganhar"], "competitividade": ["Odeia perder até no par ou ímpar", "Joga pela diversão"],
	"autoconfianca": ["Tem certeza de que vai longe", "Duvida de si o tempo todo"], "inseguranca": ["Precisa ouvir que está tudo bem", "Quase nada abala sua segurança"],
	"impulsividade": ["Fala antes de pensar", "Pensa três vezes antes de agir"], "paciencia": ["Aguenta muita coisa calad{o}", "Tem pavio curto"],
	"int_social": ["Sabe exatamente o que dizer", "Tropeça nas conversas"], "int_estrategica": ["Está sempre duas votações à frente", "Não pensa no jogo"],
	"persuasao": ["Convence qualquer um", "Tem dificuldade para convencer"], "carisma": ["Difícil não gostar logo de cara", "Demora a conquistar as pessoas"],
	"sensibilidade": ["Chora fácil e se magoa fácil", "Tem casca grossa"], "orgulho": ["Não dá o braço a torcer", "Não liga de ceder"],
	"honestidade": ["Não consegue mentir", "Mente sem piscar quando convém"], "lealdade": ["Vai até o fim por um amigo", "Muda de lado se for preciso"],
	"vaidade": ["Não aparece sem se arrumar", "Nem lembra que existe espelho"], "humor": ["Faz graça de tudo", "Raramente faz piada"],
	"tol_frustracao": ["Perde e segue em frente", "Desaba quando algo dá errado"], "nec_aprovacao": ["Quer agradar todo mundo", "Não depende da opinião de ninguém"],
	"nec_atencao": ["Precisa ser o centro da sala", "Foge dos holofotes"], "ciume": ["Tem ciúme até de amizade", "Não sente ciúme"],
	"apego": ["Se apega rápido demais", "Mantém distância emocional"], "flexibilidade": ["Topa mudar de ideia", "Não muda de opinião"],
	"adaptacao": ["Se vira em qualquer lugar", "Sofre com mudança"], "autocontrole": ["Segura a língua na hora certa", "Explode sem aviso"],
	"sinceridade": ["Diz na cara", "Disfarça o que pensa"], "fofoca": ["Notícia não para na sua mão", "Não passa conversa adiante"],
	"guarda_segredo": ["Segredo contado morre ali", "Não guarda segredo"], "perdao": ["Perdoa de verdade", "Guarda rancor"],
	"reconhece_erro": ["Pede desculpa quando erra", "Nunca acha que errou"], "evita_conflito": ["Faz de tudo para não brigar", "Não foge de uma briga"],
	"agressividade": ["Sobe o tom rápido", "Quase nunca levanta a voz"], "lideranca": ["Assume o comando sem pedir", "Prefere seguir alguém"],
	"vulnerabilidade": ["Mostra as próprias fraquezas", "Esconde o que sente"], "trabalho_grupo": ["Rende melhor em equipe", "Trabalha melhor sozinh{o}"],
	"res_pressao": ["Cresce sob pressão", "Trava sob pressão"], "consistencia_moral": ["Tem princípios que não negocia", "Adapta os princípios ao momento"],
	"leitura_social": ["Lê a sala em segundos", "Não percebe o clima ao redor"], "medo_rejeicao": ["Morre de medo de ficar de fora", "Não teme ser rejeitad{o}"],
	"risco": ["Aposta alto", "Joga no seguro"], "romantismo": ["Se apaixona em uma semana", "Não veio atrás de romance"],
	"organizacao": ["Não suporta louça na pia", "Deixa rastro por onde passa"], "preguica": ["Some na hora da faxina", "Não para quiet{o}"],
	"matinal": ["Acorda antes do sol", "Só existe depois do meio-dia"]}
const GROUPS := [
	["Convivência", ["extroversao", "empatia", "carisma", "humor", "int_social", "leitura_social", "trabalho_grupo", "flexibilidade"]],
	["Jogo", ["ambicao", "competitividade", "int_estrategica", "persuasao", "lideranca", "risco", "adaptacao", "res_pressao"]],
	["Temperamento", ["impulsividade", "paciencia", "autocontrole", "agressividade", "evita_conflito", "tol_frustracao", "orgulho"]],
	["Coração", ["sensibilidade", "apego", "ciume", "romantismo", "vulnerabilidade", "perdao", "lealdade"]],
	["Caráter", ["honestidade", "sinceridade", "consistencia_moral", "reconhece_erro", "guarda_segredo", "fofoca"]],
	["Autoimagem e rotina", ["autoconfianca", "inseguranca", "vaidade", "nec_aprovacao", "nec_atencao", "medo_rejeicao", "organizacao", "preguica", "matinal"]],
]
const SKILL := {"forca": "Força", "equilibrio": "Equilíbrio", "coordenacao": "Coordenação", "resistencia": "Resistência", "memoria": "Memória", "concentracao": "Concentração",
	"raciocinio": "Raciocínio", "agilidade": "Agilidade", "natacao": "Natação", "cozinha": "Cozinha"}

var ctx: Dictionary = {}
var cards: Array = []
var tema := "anonimos"
var modo := "participante"
var player := -1
var sel := 0
var _rng := RandomNumberGenerator.new()
var _grid: GridContainer
var _side: VBoxContainer
var _note: Label
var _over: Control                     # janela ou editor aberto por cima


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	var h := K.hbox(30)
	h.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(h)
	var l := K.vbox(14)
	l.size_flags_horizontal = SIZE_EXPAND_FILL
	h.add_child(l)
	var bar := K.hbox(12)
	bar.name = "barra"
	for b: Array in [["Embaralhar tudo", shuffle], ["Trazer favorito", open_favorites], ["Importar", open_import], ["Exportar", open_export]]:
		bar.add_child(L.btn(b[0], b[1], 24))
	_note = K.label("", 22, K.GOLD)
	_note.size_flags_horizontal = SIZE_EXPAND_FILL
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_note.size_flags_vertical = SIZE_SHRINK_CENTER
	_note.clip_text = true
	bar.add_child(_note)
	l.add_child(bar)
	_grid = GridContainer.new()
	_grid.columns = 5
	_grid.add_theme_constant_override("h_separation", 14)
	_grid.add_theme_constant_override("v_separation", 14)
	var m := MarginContainer.new()
	for s: String in ["left", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + s, 5)
	m.add_theme_constant_override("margin_right", 12)
	m.add_child(_grid)
	_grid.size_flags_horizontal = SIZE_EXPAND_FILL
	l.add_child(K.scroll(m))
	var p := PanelContainer.new()
	p.custom_minimum_size.x = 590
	p.add_theme_stylebox_override("panel", K.box(Color(K.PANEL, 0.95), 16, 0, K.LINE, 24))
	h.add_child(p)
	_side = K.vbox(12)
	p.add_child(_side)


# ------------------------------------------------------------------ elenco

func set_mode(m: String) -> void:
	modo = m
	if m != "participante":
		player = -1
	if not cards.is_empty():
		_build()
		changed.emit()


## Garante `n` pessoas. `anew` sorteia de novo, mas mantém quem o jogador editou, importou ou favoritou.
func fill(n: int, seed_v: int, anew: bool) -> void:
	_rng.seed = hash([seed_v, tema, "elenco"])
	var keep: Array = cards
	var me: Variant = cards[player] if player >= 0 and player < cards.size() else null
	if anew:
		keep = cards.filter(func(c: Dictionary) -> bool: return c.get("_meu", false) or is_same(c, me))
	elif keep.size() == n:
		return
	keep = keep.slice(0, n)
	cards = _make(n, keep)
	player = -1
	for i in cards.size():
		if me != null and is_same(cards[i], me):
			player = i
	sel = clampi(maxi(player, sel), 0, n - 1)
	_build()
	changed.emit()


func _make(n: int, keep: Array) -> Array:
	var plain: Array = keep.map(func(c: Dictionary) -> Dictionary: return c.duplicate(true))
	var out: Array = keep.duplicate()
	var made: Array = CastGen.new().make(n, tema, _rng, plain)
	for i in range(keep.size(), n):
		var c := CastGen.card(made[i])
		L.dress(c)
		out.append(c)
	return out


func _one(sexo: String, i: int) -> Dictionary:
	var g := CastGen.new()
	g.rng = _rng
	for c: Dictionary in cards:
		g.used[c["apelido"]] = true
	var c := CastGen.card(g._person(sexo, tema, i))
	L.dress(c)
	return c


func shuffle() -> void:
	_rng.randomize()
	cards = _make(cards.size(), [])
	player = -1
	sel = 0
	_say("Elenco novo na porta.")
	_build()
	changed.emit()


func swap(i: int) -> void:
	_rng.randomize()
	put(i, _one(cards[i]["sexo"], i))


func put(i: int, c: Dictionary) -> void:
	cards[i] = c
	(_grid.get_child(i) as Face).put(c, ctx)
	(_grid.get_child(i) as Face).pop()
	_badges()
	_show_side()
	changed.emit()


func laco(i: int) -> String:
	## Nos temas de dupla e de rivais, a simulação liga as pessoas de duas em duas.
	var j := i + 1 if i % 2 == 0 else i - 1
	if j >= cards.size() or not tema in ["duplas", "rivais"]:
		return ""
	return ("Entra com %s" if tema == "duplas" else "Tem história mal resolvida com %s") % cards[j]["apelido"]


func _say(t: String) -> void:
	_note.text = t
	_note.modulate.a = 1.0
	var tw := _note.create_tween() if _note.is_inside_tree() else null
	if tw != null:
		tw.tween_interval(3.0)
		tw.tween_property(_note, "modulate:a", 0.0, 0.6)


# ------------------------------------------------------------------ grade e ficha

func _build() -> void:
	K.clear(_grid)
	for i in cards.size():
		var f := Face.new()
		f.size_flags_horizontal = SIZE_EXPAND_FILL
		_grid.add_child(f)
		f.put(cards[i], ctx)
		f.pressed.connect(select.bind(i))
		f.focus_entered.connect(select.bind(i))
	_badges()
	_show_side()


func select(i: int) -> void:
	if i != sel:
		sel = i
		_badges()
		_show_side()


func _badges() -> void:
	var favs := favorites()
	for i in _grid.get_child_count():
		var f: Face = _grid.get_child(i)
		f.on = i == sel
		f.me = i == player
		f.fav = favs.any(func(c: Dictionary) -> bool: return c.get("nome") == cards[i]["nome"])
		f.queue_redraw()


static func gen(s: String, sexo: String) -> String:
	return s.replace("{o}", "a" if sexo == "f" else "o")


## As frases que melhor definem a pessoa: os traços mais longe do meio.
static func persona(c: Dictionary, n := 5) -> Array:
	var t: Dictionary = c["traits"]
	var ks: Array = SAY.keys().filter(func(k: String) -> bool: return t.has(k))
	ks.sort_custom(func(a: String, b: String) -> bool: return absf(float(t[a]) - 0.5) > absf(float(t[b]) - 0.5))
	var out: Array = []
	for k: String in ks.slice(0, n):
		out.append(gen(SAY[k][0 if float(t[k]) >= 0.5 else 1], c["sexo"]))
	return out


static func voice(c: Dictionary) -> String:
	var v: Dictionary = c["voz"]
	var a: Array = []
	a.append("voz grave" if float(v["tom"]) < 0.3 else ("voz aguda" if float(v["tom"]) > 0.7 else "voz média"))
	a.append("fala devagar" if float(v["ritmo"]) < 0.4 else ("fala rápido" if float(v["ritmo"]) > 0.62 else "ritmo tranquilo"))
	if float(v["giria"]) > 0.6:
		a.append("muita gíria")
	elif float(v["formal"]) > 0.5:
		a.append("fala formal")
	if float(v["palavrao"]) > 0.4:
		a.append("solta palavrão")
	if float(v["humor"]) > 0.65:
		a.append("vive de piada")
	return cap(", ".join(a))


static func cap(s: String) -> String:
	return s.left(1).to_upper() + s.substr(1)


func _line(v: VBoxContainer, title: String, txt: String) -> void:
	if txt.strip_edges() == "":
		return
	v.add_child(K.label(title, 20, K.CYAN, K.HEAD))
	v.add_child(K.label(cap(txt), 22, K.WHITE, K.BODY, true))
	v.add_child(L.gap(0, 5))


func _show_side() -> void:
	K.clear(_side)
	if cards.is_empty():
		return
	var c: Dictionary = cards[sel]
	var b: Dictionary = c["bio"]
	var top := K.hbox(20)
	_side.add_child(top)
	var ph := L.Photo.new(Vector2(208, 260))
	ph.tex = (_grid.get_child(sel) as Face).photo.tex
	ph.k = 1.0 if ph.tex != null else 0.0
	top.add_child(ph)
	ph.ask(ctx, c, FACE, true)
	var t := K.vbox(4)
	t.size_flags_horizontal = SIZE_EXPAND_FILL
	t.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_child(t)
	var nm := K.label(c["nome"], 46, K.WHITE, K.TITLE, true)
	nm.add_theme_constant_override("line_spacing", -8)
	t.add_child(nm)
	t.add_child(K.label(cap(c["profissao"]), 24, K.CYAN, K.HEAD, true))
	t.add_child(K.label("%d anos, %s (%s)" % [int(c["idade"]), c["cidade"], c["uf"]], 21, K.SOFT, K.BODY, true))
	if b.get("famoso", false):
		t.add_child(K.label(cap(str(b["reputacao"])), 21, K.GOLD, K.BODY, true))
	var fav := favorites().any(func(x: Dictionary) -> bool: return x.get("nome") == c["nome"])
	t.add_child(L.gap(0, 4))
	t.add_child(L.btn("Nos favoritos" if fav else "Favoritar", toggle_favorite, 22, K.GOLD if fav else Color(0, 0, 0, 0)))
	var v := K.vbox(5)
	for s: String in persona(c):
		var r := K.hbox(12)
		var dot := ColorRect.new()
		dot.color = K.PINK
		dot.custom_minimum_size = Vector2(10, 10)
		dot.size_flags_vertical = SIZE_SHRINK_CENTER
		dot.rotation = 0.0
		r.add_child(dot)
		r.add_child(K.label(s, 24, K.WHITE, K.BODY, true))
		v.add_child(r)
	v.add_child(L.gap(0, 8))
	_line(v, "Por que veio", str(b.get("motivo", "")))
	_line(v, "Laço na casa", laco(sel))
	_line(v, "De onde vem", str(b.get("familia", "")))
	_line(v, "Lá fora", str(b.get("situacao", "")))
	_line(v, "Sonho", str(b.get("sonho", "")))
	_line(v, "Medo", str(b.get("medo", "")))
	_line(v, "Jeito de falar", "%s. Vive dizendo “%s”" % [voice(c), c["voz"].get("bordao", "")])
	_line(v, "Gosta de", ", ".join(b.get("hobbies", [])))
	var sc := K.scroll(v)
	_side.add_child(sc)
	var row := K.hbox(12)
	_side.add_child(row)
	for q: Array in [["Editar", open_editor], ["Trocar", func() -> void: swap(sel)], ["Ver tudo", open_full]]:
		var x := L.btn(q[0], q[1], 24)
		x.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(x)
	if modo == "participante":
		var me := L.btn("Este sou eu" if player != sel else "Você é %s" % c["apelido"], func() -> void:
			player = sel
			_badges()
			_show_side()
			changed.emit(), 30, K.PINK if player != sel else K.GREEN)
		me.custom_minimum_size.y = 62
		_side.add_child(me)
	if is_inside_tree():
		sc.modulate.a = 0.0
		sc.create_tween().tween_property(sc, "modulate:a", 1.0, 0.22)


class Face extends Button:
	## Cartão de uma pessoa na grade.
	var photo: Control
	var card: Dictionary
	var on := false
	var me := false
	var fav := false

	func _init() -> void:
		custom_minimum_size = Vector2(190, 274)
		for s: String in ["normal", "hover", "pressed", "focus"]:
			add_theme_stylebox_override(s, StyleBoxEmpty.new())
		L.wire(self)
		photo = L.Photo.new(Vector2.ZERO)
		photo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		photo.show_behind_parent = true
		add_child(photo)

	func put(c: Dictionary, ctx: Dictionary) -> void:
		card = c
		photo.ask(ctx, c, Vector2i(320, 400))
		queue_redraw()

	func pop() -> void:
		pivot_offset = size * 0.5
		create_tween().tween_property(self, "scale", Vector2.ONE, 0.25).from(Vector2(0.9, 0.9)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	func _draw() -> void:
		var h := 104.0
		var a := Color(K.DEEP, 0.0)
		var b := Color(K.DEEP, 0.96)
		var y := size.y - h
		draw_polygon(PackedVector2Array([Vector2(0, y - 34), Vector2(size.x, y - 34), Vector2(size.x, size.y - 40), Vector2(0, size.y - 40)]), PackedColorArray([a, a, b, b]))
		draw_rect(Rect2(0, size.y - 40, size.x, 40), b)
		draw_string(K.TITLE, Vector2(13, size.y - 40), str(card.get("apelido", "")), HORIZONTAL_ALIGNMENT_LEFT, size.x - 20, 34, K.WHITE)
		draw_string(K.BODY, Vector2(13, size.y - 14), "%d, %s" % [int(card.get("idade", 0)), card.get("profissao", "")], HORIZONTAL_ALIGNMENT_LEFT, size.x - 24, 19, Color("c5cdee"), TextServer.JUSTIFICATION_NONE)
		if fav:
			var c := Vector2(size.x - 26, 26)
			var pts := PackedVector2Array()
			for i in 10:
				pts.append(c + Vector2.from_angle(-PI / 2 + i * PI / 5) * (15.0 if i % 2 == 0 else 6.5))
			draw_colored_polygon(pts, K.GOLD)
		if me:
			draw_colored_polygon(PackedVector2Array([Vector2(8, 10), Vector2(84, 10), Vector2(78, 42), Vector2(2, 42)]), K.GREEN)
			draw_string(K.TITLE, Vector2(14, 34), "VOCÊ", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, K.NIGHT)
		var line := K.PINK if on else (K.CYAN if is_hovered() or has_focus() else Color(K.LINE, 0.8))
		draw_rect(Rect2(Vector2.ZERO, size), line, false, 6.0 if on else 3.0)


# ------------------------------------------------------------------ janelas

func close_overlay() -> bool:
	if _over == null or not is_instance_valid(_over):
		return false
	_over.queue_free()
	_over = null
	L.sfx("fechar")
	(func() -> void:
		if is_inside_tree() and _over == null and _grid.is_inside_tree() and sel >= 0 and sel < _grid.get_child_count():
			(_grid.get_child(sel) as Control).grab_focus()).call_deferred()
	return true


func _top() -> Control:
	## A janela cobre a tela toda, não só a área do elenco.
	var n: Node = self
	while n.get_parent() is Control:
		n = n.get_parent()
	return n as Control


func _modal(title: String, size_: Vector2) -> VBoxContainer:
	close_overlay()
	var m := L.modal(_top(), title, size_, close_overlay)
	_over = m["root"]
	return m["box"]


func _exit_tree() -> void:
	if _over != null and is_instance_valid(_over):
		_over.queue_free()
		_over = null


func open_editor() -> void:
	close_overlay()
	var e := Editor.new()
	e.ctx = ctx
	e.rng_tema = tema
	e.open(cards[sel])
	e.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_over = e
	var i := sel
	e.canceled.connect(close_overlay)
	e.saved.connect(func(c: Dictionary) -> void:
		c["_meu"] = true
		close_overlay()
		put(i, c)
		_say("%s foi atualizad%s." % [c["apelido"], "a" if c["sexo"] == "f" else "o"]))
	_top().add_child(e)


func open_full() -> void:
	var c: Dictionary = cards[sel]
	var v := _modal(c["nome"], Vector2(1640, 900))
	var h := K.hbox(34)
	h.size_flags_vertical = SIZE_EXPAND_FILL
	v.add_child(h)
	var l := K.vbox(4)
	var b: Dictionary = c["bio"]
	for q: Array in [["Nasceu em", "origem"], ["Família", "familia"], ["Escolaridade", "escolaridade"], ["Conquista", "conquista"], ["Frustração", "frustracao"], ["Insegurança", "inseguranca"],
			["Segredo", "segredo"], ["Redes", "redes"], ["Música", "musica"], ["Comida", "comida"], ["Time", "time"]]:
		_line(l, q[0], str(b.get(q[1], "")))
	var sc := K.scroll(l)
	sc.size_flags_horizontal = SIZE_FILL
	sc.custom_minimum_size.x = 420
	h.add_child(sc)
	var names: Dictionary = Defs.db().tracos["nomes"]
	var cols: Array = [K.vbox(5), K.vbox(5), K.vbox(5)]
	var body := K.hbox(34)
	for x: VBoxContainer in cols:
		x.size_flags_horizontal = SIZE_EXPAND_FILL
		body.add_child(x)
	h.add_child(body)
	body.size_flags_horizontal = SIZE_EXPAND_FILL
	var groups: Array = GROUPS.duplicate()
	groups.append(["Habilidades", Defs.SKILLS])
	var place := [0, 0, 1, 1, 2, 2, 2]
	place = [0, 1, 2, 0, 1, 2, 0]
	for i in groups.size():
		var col: VBoxContainer = cols[place[i]]
		var skills: bool = i == groups.size() - 1
		if col.get_child_count() > 0:
			col.add_child(L.gap(0, 6))
		col.add_child(K.label(groups[i][0], 26, K.GOLD if skills else K.PINK, K.HEAD))
		for k: String in groups[i][1]:
			var r := K.hbox(10)
			var n := K.label(SKILL[k] if skills else names[k], 19, K.WHITE)
			n.size_flags_horizontal = SIZE_EXPAND_FILL
			r.add_child(n)
			r.add_child(K.bar(float((c["skills"] if skills else c["traits"]).get(k, 0.5)), K.GOLD if skills else K.CYAN, 130, 10))
			col.add_child(r)


# ------------------------------------------------------------------ favoritos

static func favorites() -> Array:
	return L.read(L.DIR + "favoritos.json", [])


func toggle_favorite() -> void:
	var f := favorites()
	var c: Dictionary = cards[sel]
	var n := f.size()
	f = f.filter(func(x: Dictionary) -> bool: return x.get("nome") != c["nome"])
	if f.size() == n:
		f.append(c)
	L.write(L.DIR + "favoritos.json", f)
	_badges()
	_show_side()


func open_favorites() -> void:
	var v := _modal("Trazer favorito", Vector2(1180, 760))
	var f := favorites()
	if f.is_empty():
		_empty(v, "Nenhum favorito ainda", "Abra uma ficha e toque em “Favoritar” para usar a pessoa em outras edições.")
		return
	v.add_child(K.label("Quem você escolher entra no lugar de %s." % cards[sel]["apelido"], 24, K.SOFT))
	var g := GridContainer.new()
	g.columns = 5
	g.add_theme_constant_override("h_separation", 14)
	g.add_theme_constant_override("v_separation", 14)
	for raw: Variant in f:
		var c := clean(raw)
		if c.is_empty():
			continue
		var b := Face.new()
		b.fav = true
		g.add_child(b)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.put(c, ctx)
		b.pressed.connect(func() -> void:
			for i in cards.size():
				if i != sel and cards[i]["nome"] == c["nome"]:
					close_overlay()
					select(i)
					_say("%s já está no elenco." % c["apelido"])
					return
			c["_meu"] = true
			close_overlay()
			put(sel, c))
	v.add_child(K.scroll(g))


func _empty(v: VBoxContainer, a: String, b: String) -> void:
	var x := K.vbox(10)
	x.alignment = BoxContainer.ALIGNMENT_CENTER
	x.size_flags_vertical = SIZE_EXPAND_FILL
	for l: Label in [K.label(a, 40, K.WHITE, K.TITLE), K.label(b, 24, K.SOFT)]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		x.add_child(l)
	v.add_child(x)


# ------------------------------------------------------------------ importar e exportar

func open_export() -> void:
	var v := _modal("Exportar elenco", Vector2(820, 330))
	v.add_child(K.label("O arquivo guarda as %d fichas completas e pode ser enviado a outra pessoa." % cards.size(), 24, K.SOFT, K.BODY, true))
	var h := K.hbox(14)
	v.add_child(h)
	var e := L.edit("meu elenco", func(_t: String) -> void: pass, 28)
	h.add_child(e)
	var ok := func(_t := "") -> void:
		var p := export_to(e.text)
		close_overlay()
		_say("Elenco salvo em elencos/%s" % p.get_file() if p != "" else "Não deu para gravar o arquivo.")
	h.add_child(L.btn("Salvar", ok, 28, K.PINK))
	e.text_submitted.connect(ok)
	e.select_all()
	e.grab_focus()


func export_to(name_: String) -> String:
	var n := name_.strip_edges().validate_filename()
	if n == "":
		n = "elenco"
	var p := L.DIR + "elencos/" + n + ".json"
	return p if L.write(p, {"vigiados": 1, "tema": tema, "elenco": cards}) else ""


func open_import() -> void:
	var v := _modal("Importar elenco", Vector2(900, 700))
	var dir := L.DIR + "elencos/"
	DirAccess.make_dir_recursive_absolute(dir)
	var list := K.vbox(10)
	for f: String in DirAccess.get_files_at(dir):
		if f.get_extension() == "json":
			var b := L.btn(f.get_basename(), func() -> void:
				close_overlay()
				var n := import_from(dir + f)
				_say("%d pessoas vieram do arquivo." % n if n > 0 else "Esse arquivo não tem um elenco válido."), 28)
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			list.add_child(b)
	if list.get_child_count() == 0:
		list.free()
		_empty(v, "Nenhum elenco guardado", "Coloque arquivos .json na pasta de elencos ou exporte o atual.")
	else:
		v.add_child(K.scroll(list))
	v.add_child(L.btn("Abrir a pasta de elencos", func() -> void: OS.shell_open(ProjectSettings.globalize_path(dir)), 24))


func import_from(path: String) -> int:
	var j := JSON.new()
	if not FileAccess.file_exists(path) or j.parse(FileAccess.get_file_as_string(path)) != OK:
		return 0
	var raw: Variant = j.data.get("elenco") if j.data is Dictionary else j.data
	if not raw is Array:
		return 0
	var got: Array = []
	for x: Variant in raw:
		var c := clean(x)
		if not c.is_empty() and got.size() < 30:
			c["_meu"] = true
			got.append(c)
	if got.is_empty():
		return 0
	_rng.randomize()
	cards = _make(maxi(12, got.size()), got)
	player = -1
	sel = 0
	_build()
	changed.emit()
	return got.size()


## Ficha vinda de fora: parte de uma pessoa válida e só aceita campos conhecidos, do tipo certo e na faixa.
static func clean(raw: Variant) -> Dictionary:
	if not raw is Dictionary or str(raw.get("nome", "")).strip_edges() == "" or not raw.get("sexo") in ["f", "m"]:
		return {}
	var g := CastGen.new()
	g.rng = RandomNumberGenerator.new()
	g.rng.seed = hash(str(raw["nome"]))
	var base := CastGen.card(g._person(raw["sexo"], "anonimos", 0))
	var out := _merge(base, raw)
	out["nome"] = str(out["nome"]).left(40)
	out["apelido"] = str(raw["apelido"] if raw.get("apelido") is String and raw["apelido"] != "" else out["nome"].get_slice(" ", 0)).left(18)
	out["idade"] = clampi(int(out["idade"]), 22, 90)
	if not out["orientacao"] in ["h", "g", "b"]:
		out["orientacao"] = "h"
	for part: String in ["traits", "skills"]:
		for k: String in out[part]:
			out[part][k] = clampf(float(out[part][k]), 0.0, 1.0)
	out["looks"]["sexo"] = out["sexo"]
	out["looks"]["idade"] = out["idade"]
	return out


static func _merge(base: Dictionary, raw: Dictionary) -> Dictionary:
	var out := base.duplicate(true)
	for k: Variant in base:
		if not raw.has(k):
			continue
		var a: Variant = base[k]
		var b: Variant = raw[k]
		if a is Dictionary and b is Dictionary:
			out[k] = _merge(a, b)
		elif (a is float or a is int) and (b is float or b is int):
			out[k] = int(b) if a is int else float(b)
		elif typeof(a) == typeof(b):
			out[k] = b.duplicate(true) if b is Array else b
	if raw.has("mechas_cor") and raw["mechas_cor"] is String:
		out["mechas_cor"] = raw["mechas_cor"]
	return out
