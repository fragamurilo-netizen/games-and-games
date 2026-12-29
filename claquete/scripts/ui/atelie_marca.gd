class_name AtelieMarca
extends VBoxContainer
## Ateliê do logotipo: a marca inteira num rascunho, com a abertura rodando ao lado. Só o Usar esta marca muda a casa.

const ABAS := ["Modelos", "Símbolo", "Letras", "Cores e material", "Fundo", "Abertura"]
const CADEADOS := {"simbolo": "símbolo e moldura", "fonte": "letras", "cores": "cores", "material": "material", "fundo": "fundo", "entrada": "abertura"}
const JUNTO := {"simbolo": ["simbolo", "moldura", "giro"], "fonte": ["fonte", "espaco", "caixa", "arranjo", "tam"], "cores": ["cores"], "material": ["material"], "fundo": ["fundo"], "entrada": ["entrada", "efeitos", "toque"]}
var jogo
var d := {}
var pronto := Callable()
var est := {"aba": 0}
var tela: Vinheta
var bloco: VBoxContainer
var atual: ScrollContainer
var presos := {}
var antes := []
var depois := []
var usos: HBoxContainer
var b_desfaz: Button
var b_refaz: Button
var busca := ""


static func abre(j, marca: Dictionary, fim: Callable) -> AtelieMarca:
	var x := AtelieMarca.new()
	x.jogo = j
	x.d = marca.duplicate(true)
	x.d.merge({"cores": ["142736", "f1ddbf"], "lema": ""})
	if x.d.get("logo", {}).is_empty():   # marca do tempo antigo entra no ateliê com o desenho mais próximo
		x.d.logo = Logotipo.completo({"simbolo": ["sol_nascente", "bobina", "norte", "serra"][int(x.d.get("simbolo", 0))], "entrada": ["nasce", "projecao", "giro"][int(x.d.get("vinheta", 0))], "destaque": x.d.cores[1]})
	x.d.logo = Logotipo.completo(x.d.logo)
	x.pronto = fim
	j.janela(x, 1420, true)
	return x


func _ready() -> void:
	add_theme_constant_override("separation", 12)
	custom_minimum_size = Vector2(1360, 700)
	b_desfaz = Ui.bot_ic("voltar", _volta.bind(-1), "Desfazer", 17, "Desfazer")
	b_refaz = Ui.bot_ic("repetir", _volta.bind(1), "Refazer", 17)
	add_child(Ui.linha([Ui.tit("Ateliê do logotipo", 40), Ui.espaco(), b_desfaz, b_refaz]))
	tela = Vinheta.nova(d)
	tela.som = false
	var quadro := AspectRatioContainer.new()
	quadro.ratio = 16.0 / 9.0
	quadro.add_child(tela)
	quadro.custom_minimum_size = Vector2(690, 388)
	usos = Ui.linha([], 12)
	usos.custom_minimum_size.y = 128
	var travas := Ui.fluxo([], 6)
	for k in CADEADOS:
		var b := Ui.bot_ic("cadeado", Callable(), "Prender %s: o sorteio não mexe" % CADEADOS[k], 16, CADEADOS[k].capitalize() if k != "simbolo" else "Símbolo")
		b.toggle_mode = true
		b.toggled.connect(func(sim): presos[k] = sim; Ui.marca(b, sim))
		travas.add_child(b)
	var esq := Ui.coluna([quadro, Ui.linha([Ui.bot_ic("play", func(): tela.som = true; tela.repetir(), "Toca a abertura com som", 18, "Ver com som"), Ui.bot_ic("dado", _sorteia, "Sorteia o que não estiver preso", 18, "Sortear"), Ui.espaco()], 8),
		Ui.linha([Ui.rot("Prender no sorteio", 14, Ui.CINZA), Ui.cresce(travas)], 10), Ui.separador(), Ui.rot("Onde aparece", 14, Ui.CINZA, true), usos], 10)
	bloco = Ui.coluna([], 10)
	var dir := Ui.coluna([Ui.escolha(ABAS, est.aba, func(i): est.aba = i; _monta()), Ui.separador(), Ui.enche(bloco)], 10)
	add_child(Ui.enche(Ui.linha([esq, Ui.enche(dir)], 24)))
	add_child(Ui.separador())
	add_child(Ui.linha([Ui.rot("Filme já lançado guarda a marca que tinha na época.", 15, Ui.CINZA), Ui.espaco(), Ui.bot("Deixar como está", jogo._fecha_camada),
		Ui.bot("Usar esta marca", func():
			jogo._fecha_camada()
			pronto.call(d), true)], 10))
	_monta()
	_usos()
	_bot()


func _bot() -> void:
	b_desfaz.disabled = antes.is_empty()
	b_refaz.disabled = depois.is_empty()


func _foto() -> Dictionary:
	return {"cores": d.cores.duplicate(), "logo": d.logo.duplicate(true), "lema": d.lema}


## Toda mudança passa por aqui: guarda o passo, muda e mostra.
func _muda(nova: Dictionary, refaz := true, repete := true) -> void:
	antes.append(_foto())
	if antes.size() > 80: antes.pop_front()
	depois.clear()
	d.merge(nova.duplicate(true), true)
	_mostra(refaz, repete)


func _l(k: String, v: Variant, refaz := true, repete := true) -> void:
	_muda({"logo": d.logo.merged({k: v}, true)}, refaz, repete)


func _mostra(refaz := true, repete := true) -> void:
	tela.marca = d.duplicate(true)
	if repete: tela.repetir()
	else:
		tela.tempo = tela.fica
		tela.set_process(true)
	if refaz: _monta()
	_usos()
	_bot()


func _volta(para: int) -> void:
	var de := antes if para < 0 else depois
	if de.is_empty(): return
	(depois if para < 0 else antes).append(_foto())
	d.merge(de.pop_back(), true)
	_mostra()


func _sorteia() -> void:
	var travas := []
	for k in presos: if presos[k]: travas += JUNTO[k]
	_muda(Logotipo.sortear(Sorteio.novo_dado(), _foto(), travas))


## Cartaz, tela de celular e fachada, para ver a marca pequena.
func _usos() -> void:
	Ui.limpar(usos)
	var fixo := d.duplicate(true)
	for q in [[Vector2(200, 113), "Trailer"], [Vector2(84, 84), "Redes"], [Vector2(60, 34), "Notícia"]]:
		var v := Vinheta.nova(fixo, false)
		v.custom_minimum_size = q[0]
		v.size_flags_vertical = SIZE_SHRINK_END
		var c := Ui.coluna([Ui.espaco(0), v, Ui.rot(q[1], 13, Ui.CINZA)], 3)
		c.alignment = BoxContainer.ALIGNMENT_END
		usos.add_child(c)
	var poster := Control.new()
	poster.custom_minimum_size = Vector2(230, 113)
	poster.clip_contents = true
	poster.size_flags_vertical = SIZE_SHRINK_END
	var l: Dictionary = Logotipo.completo(d.logo)
	var tx: Texture2D = Logotipo.camada(d, "simbolo", 256) if l.simbolo != "nenhum" else null
	var nome := Logotipo.camada(d, "nome", 256)
	var prop := Logotipo.proporcao(d, l)
	for t in [tx, nome]: if t: t.changed.connect(poster.queue_redraw)
	poster.draw.connect(func():
		poster.draw_rect(Rect2(Vector2.ZERO, poster.size), Color(d.cores[0]))
		poster.draw_rect(Rect2(0, 0, poster.size.x, 3), Color(l.destaque))
		var x := 12.0
		if tx and tx.get_width() > 8:
			poster.draw_texture_rect(tx, Rect2(8, 16, 60, 60), false)
			x = 74.0
		if nome.get_width() > 8:
			var w := minf(poster.size.x - x - 10, 40 * prop)
			poster.draw_texture_rect(nome, Rect2(x, 46 - w / prop * 0.5, w, w / prop), false)
		for i in 3: poster.draw_rect(Rect2(14, 84 + i * 8, [150, 118, 134][i], 3), Color(Color(d.cores[1]), 0.35)))
	var c := Ui.coluna([Ui.espaco(0), poster, Ui.rot("Papel timbrado", 13, Ui.CINZA)], 3)
	c.alignment = BoxContainer.ALIGNMENT_END
	usos.add_child(c)


func _monta() -> void:
	if is_instance_valid(atual): est[atual.name] = atual.scroll_vertical
	Ui.limpar(bloco)
	var v := Ui.coluna([], 14)
	match int(est.aba):
		0: _modelos(v)
		1: _simbolo(v)
		2: _letras(v)
		3: _cores(v)
		4: v.add_child(_vitrine("fundo", Logotipo.FUNDOS))
		5: _abertura(v)
	atual = Ui.rola(v)
	atual.name = "aba%d" % est.aba
	bloco.add_child(atual)
	atual.set_deferred("scroll_vertical", est.get(String(atual.name), 0))


## Grade de miniaturas da própria marca, cada uma com uma escolha trocada.
func _vitrine(k: String, nomes: Dictionary) -> Control:
	var g := Ui.grade(3, [], 8)
	for x in nomes:
		var prova := d.duplicate(true)
		prova.logo[k] = x
		g.add_child(_cartao(nomes[x], prova, _l.bind(k, x), d.logo[k] == x))
	return g


func _cartao(nome: String, prova: Dictionary, acao: Callable, marcado: bool) -> Control:
	var v := Vinheta.nova(prova, false)
	v.custom_minimum_size = Vector2(178, 100)
	return Ui.cresce(Ui.clicavel(Ui.coluna([v, Ui.corta(Ui.rot(nome, 14, Ui.TINTA, true))], 4), acao, marcado, 5, Ui.BOTAO))


func _modelos(v: VBoxContainer) -> void:
	v.add_child(Ui.rot("Um clique veste a marca inteira. Depois é só trocar o que quiser nas outras abas.", 15, Ui.CINZA, false, true))
	var g := Ui.grade(3, [], 8)
	for x in Logotipo.MODELOS:
		var q := Logotipo.modelo(x[0])
		g.add_child(_cartao(x[0], d.merged(q, true), _muda.bind(q), hash(q.logo) == hash(d.logo)))
	v.add_child(g)


func _pilulas(k: String, nomes: Dictionary, titulo: String) -> Control:
	return EditorFundador.item(titulo, Ui.escolha(nomes.keys().map(func(x): return [x, nomes[x]]), d.logo[k], func(x): _l(k, x, false), 14, true))


func _passo(k: String, titulo: String, de: float, ate: float, passo: float) -> Control:
	var s := Ui.desliza(d.logo[k], de, ate, passo, func(x): _l(k, x, false, false))
	return Ui.linha([Ui.larg(Ui.rot(titulo, 15, Ui.TINTA, true), 170), s])


func _simbolo(v: VBoxContainer) -> void:
	v.add_child(_pilulas("moldura", Logotipo.MOLDURAS, "Moldura"))
	v.add_child(Ui.linha([Ui.cresce(_passo("giro", "Inclinação", -45, 45, 1)), Ui.cresce(_passo("tam", "Tamanho", 0.7, 1.25, 0.05))], 20))
	var todos := Logotipo.simbolos()
	var campo := LineEdit.new()
	campo.placeholder_text = "Procurar entre %d símbolos" % todos.size()
	campo.text = busca
	campo.clear_button_enabled = true
	v.add_child(campo)
	var g := Ui.fluxo([], 6)
	var enche := func():
		Ui.limpar(g)
		for x in todos:
			if busca and not Banco.simples(todos[x]).contains(Banco.simples(busca)): continue
			g.add_child(_selo(x, todos[x]))
	campo.text_changed.connect(func(t): busca = t; enche.call())
	enche.call()
	v.add_child(g)


func _selo(x: String, nome: String) -> Control:
	var prova := {"nome": d.nome, "cores": [Ui.PAINEL.to_html(false), Ui.TINTA.to_html(false)], "logo": Logotipo.completo({"simbolo": x, "fonte": d.logo.fonte if x == "iniciais" else "LeagueGothic", "destaque": Ui.destaque.to_html(false)})}
	var im := TextureRect.new()
	im.custom_minimum_size = Vector2(58, 58)
	im.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	im.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	im.mouse_filter = MOUSE_FILTER_IGNORE
	if x != "nenhum": im.texture = Logotipo.camada(prova, "simbolo", 96)
	var c := Ui.clicavel(im, _l.bind("simbolo", x), d.logo.simbolo == x, 4, Ui.BOTAO)
	c.tooltip_text = nome
	c.set_meta("simbolo", x)
	return c


func _letras(v: VBoxContainer) -> void:
	v.add_child(_pilulas("arranjo", Logotipo.ARRANJOS, "Arranjo"))
	v.add_child(EditorFundador.item("Lema", EditorFundador.campo(d, "lema", 56, func(): _mostra(false, false))))
	var caixa := CheckButton.new()
	caixa.text = "Tudo em maiúsculas"
	caixa.button_pressed = d.logo.caixa
	caixa.toggled.connect(func(sim): _l("caixa", sim, false, false))
	v.add_child(Ui.linha([Ui.cresce(_passo("espaco", "Espaço entre letras", -0.03, 0.3, 0.01)), caixa], 20))
	var g := Ui.grade(2, [], 6)
	for f in Logotipo.FONTES:
		var t := Ui.rot(d.nome.to_upper() if d.logo.caixa else d.nome, 24, Ui.TINTA)
		t.add_theme_font_override("font", Letras.fonte(f))
		Ui.corta(t)
		t.custom_minimum_size = Vector2(200, 36)
		g.add_child(Ui.cresce(Ui.clicavel(Ui.coluna([t, Ui.rot(Logotipo.FONTES[f], 13, Ui.CINZA)], 1), _l.bind("fonte", f), d.logo.fonte == f, 7, Ui.BOTAO)))
	v.add_child(EditorFundador.item("Letra · %d estilos" % Logotipo.FONTES.size(), g))


func _cores(v: VBoxContainer) -> void:
	var tres := Ui.linha([], 14)
	for q in [["Fundo", 0], ["Principal", 1], ["Destaque", 2]]:
		var b := ColorPickerButton.new()
		b.color = Color(d.logo.destaque if q[1] == 2 else d.cores[q[1]])
		b.edit_alpha = false
		b.custom_minimum_size = Vector2(150, 40)
		b.color_changed.connect(func(c):
			if q[1] == 2: d.logo.destaque = c.to_html(false)
			else: d.cores[q[1]] = c.to_html(false)
			_mostra(false, false))
		b.pressed.connect(func(): antes.append(_foto()); depois.clear())   # uma visita ao seletor é um passo só
		tres.add_child(Ui.cresce(EditorFundador.item(q[0], b)))
	v.add_child(tres)
	var fl := Ui.fluxo([], 7)
	for p in Logotipo.PALETAS + Vinheta.PALETAS.map(func(x): return [x[0], x[1], x[1]]):
		var b := Ui.bot("Aa", func(): _muda({"cores": [p[0], p[1]], "logo": d.logo.merged({"destaque": p[2]}, true)}, true, false))
		b.custom_minimum_size = Vector2(56, 38)
		for e in ["normal", "hover", "pressed"]:
			var s := Ui.caixa(Color(p[0]), 4, 4, Color(p[2]))
			s.set_border_width_all(2 if e == "normal" else 4)
			b.add_theme_stylebox_override(e, s)
		for e in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: b.add_theme_color_override(e, Color(p[1]))
		fl.add_child(b)
	v.add_child(EditorFundador.item("Combinações prontas", fl))
	v.add_child(EditorFundador.item("Material", _vitrine("material", Logotipo.MATERIAIS)))


func _abertura(v: VBoxContainer) -> void:
	v.add_child(_pilulas("entrada", Logotipo.ENTRADAS, "Como a marca entra"))
	var fl := Ui.fluxo([], 6)
	for e in Logotipo.EFEITOS:
		var b := Ui.bot(Logotipo.EFEITOS[e], Callable())
		b.add_theme_font_size_override("font_size", 14)
		Ui.marca(b, e in d.logo.efeitos)
		b.pressed.connect(func():
			var x: Array = d.logo.efeitos.duplicate()
			if e in x: x.erase(e)
			else:
				if x.size() >= 4: x.pop_front()
				x.append(e)
			_l("efeitos", x))
		fl.add_child(b)
	v.add_child(EditorFundador.item("Efeitos · até quatro juntos", fl))
	v.add_child(EditorFundador.item("Som da abertura", Ui.escolha(Logotipo.TOQUES.keys().map(func(x): return [x, Logotipo.TOQUES[x][0]]), d.logo.toque, func(x):
		tela.som = true
		_l("toque", x, false), 14, true)))
