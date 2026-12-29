extends Control
## A porta do jogo: o estúdio à noite com o letreiro, a estante das carreiras guardadas e as cinco etapas de uma carreira nova,
## cada uma no seu cenário (camarim, mapa, sala de reunião, cinema e portão).

const FIM := 5
const TELA_CINEMA := Rect2(446, 98, 1028, 578)      ## a tela pintada na sala de cinema
const PLACA := Rect2(566, 204, 788, 128)            ## a placa vazia do portão
## [nome, cenário, pergunta da etapa]
const ESPELHO := Rect2(130, 150, 740, 620)          ## o vidro do espelho do camarim
const ETAPAS := [["Quem sou", "espelho", "Quem vai assinar os seus filmes?"], ["A sede", "mapa", "Em que cidade e em que ano a história começa?"], ["A empresa", "diretoria", "Com que dinheiro, com que tamanho e com que regras?"],
	["A marca", "projecao", "O que aparece na tela antes de todo filme seu?"], ["A estreia", "portao", "Confira tudo e abra as portas."]]
const VAGAS := [["auto", "Automática", "A carreira em andamento. O jogo grava aqui sozinho."], ["anterior", "Carreira anterior", "A que estava aberta antes desta."],
	["manual1", "Arquivo 1", "Cópia que você guardou na pausa."], ["manual2", "Arquivo 2", "Cópia que você guardou na pausa."], ["manual3", "Arquivo 3", "Cópia que você guardou na pausa."]]
const TEMPO := [["semana", "Semana anterior"], ["copia0", "Começo de trimestre"], ["copia1", "Começo de trimestre"], ["copia2", "Começo de trimestre"], ["copia3", "Começo de trimestre"]]

var jogo
var titulo: Titulo
var telao: Telao
var pagina: Control
var opt := {}
var onde := {"ano": 2027, "cidade": "la", "iso": "US", "pinos": []}
var criacao := {"estudio": "Alvorada Pictures", "porte": "medio", "bastidor": 2, "semente": ""}
var editor := {}
var anterior := {}
var sorteado := false
var atual := 0
var local: Label
var aviso: Label
var auxiliar := Mundo.new()
var recado := ""           ## o que dizer na primeira tela, como as partidas trazidas da versão anterior
var _presos := []          ## [nó, retângulo na pintura de 1920 por 1080]: andam junto com o cenário
var _apagar := ""          ## vaga que espera o segundo clique
var _dica: Label
var _tween: Tween


func com(j) -> Control:
	jogo = j
	return self


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	Banco.carregar()
	Ui.destaque = Ui.AMARELO
	var ult := Mundo.ficha_vaga("auto") if Mundo.existe() else {}
	titulo = Titulo.novo(ult.get("marca", {}))
	add_child(titulo)
	telao = Telao.novo()
	telao.inteiro = true
	telao.com_epoca = false
	telao.visible = false
	add_child(telao)
	pagina = Control.new()
	pagina.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	pagina.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(pagina)
	resized.connect(_encaixa)
	_encaixa()
	opt = Fundador.opcoes()
	Vivencia.veste(opt, "cineclube", onde.ano)
	Marca.vestir(opt)
	etapa(0)
	if not Ui.calmo and DisplayServer.get_name() != "headless": _abre_olho()


## A primeira imagem nasce do preto, como no começo de uma sessão.
func _abre_olho() -> void:
	var preto := ColorRect.new()
	preto.color = Color.BLACK
	preto.mouse_filter = MOUSE_FILTER_IGNORE
	preto.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(preto)
	var tw := preto.create_tween()
	tw.tween_property(preto, "color:a", 0.0, 1.1).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(preto.queue_free)


## Recado na primeira página, no lugar dos avisos.
func avisa(txt: String) -> void:
	recado = txt
	if atual == 0: etapa(0)


func _process(_dt: float) -> void:
	for x in _presos: if is_instance_valid(x[0]): _prende(x[0], x[1])


## As páginas são desenhadas para 1600 por 900. Com a interface ampliada, encolhem juntas em vez de se atropelar.
func _encaixa() -> void:
	var k := minf(1.0, minf(size.x / 1600.0, size.y / 900.0))
	if k <= 0.0: return
	pagina.set_anchors_preset(PRESET_TOP_LEFT)
	pagina.scale = Vector2(k, k)
	pagina.size = size / k


func _prende(no: Control, r: Rect2) -> void:
	var k := pagina.scale.x
	var a := telao.ponto(r.position / Vector2(1920, 1080)) / k
	var b := telao.ponto(r.end / Vector2(1920, 1080)) / k
	no.position = a
	if absf(no.size.x - (b.x - a.x)) > 0.5 or absf(no.size.y - (b.y - a.y)) > 0.5: no.size = b - a


## Um controle que mora dentro da pintura: a tela do cinema, a placa do portão, o espelho.
func _na_pintura(no: Control, r: Rect2) -> Control:
	pagina.add_child(no)
	_presos.append([no, r])
	_prende(no, r)
	return no


func _unhandled_key_input(e: InputEvent) -> void:
	if not e.is_pressed() or e.is_echo(): return
	var foco := get_viewport().gui_get_focus_owner()
	if e.is_action_pressed("ui_cancel") and atual != 0:
		etapa(atual - 1 if atual > 0 else 0)
	elif foco is LineEdit or foco is TextEdit or e.is_command_or_control_pressed() or e.alt_pressed:
		return
	elif atual == 0:
		match e.keycode:
			KEY_N: _criar()
			KEY_R: _exemplo()
			KEY_S: _sortear_tudo()
			KEY_L: _estante()
			KEY_O: jogo.opcoes()
			KEY_C:
				if not Mundo.existe(): return
				_continuar()
			_: return
	elif atual > 0 and e.keycode >= KEY_1 and e.keycode <= KEY_5: etapa(e.keycode - KEY_0)
	elif atual > 0 and e.keycode == KEY_PAGEUP: etapa(atual - 1)
	elif atual > 0 and e.keycode == KEY_PAGEDOWN and atual < FIM: etapa(atual + 1)
	else: return
	if is_inside_tree(): get_viewport().set_input_as_handled()


func etapa(n: int) -> void:
	_troca_pagina(n)
	if n == 0:
		_inicio()
		return
	var dados: Array = ETAPAS[n - 1]
	telao.mostra(dados[1], onde.ano)
	Ui.destaque = [Color("e0739b"), Color("62b8d9"), Color("d29f50"), Color("e0523f"), Color("f0a95a")][n - 1]
	match n:
		1: _quem()
		2: _sede()
		3: _empresa()
		4: _marca()
		_: _estreia()
	_moldura(n, dados)
	_local()


func _troca_pagina(n: int) -> void:
	var de := atual
	Ui.limpar(pagina)
	_presos.clear()
	_apagar = ""
	atual = n
	aviso = Ui.sombreia(Ui.rot("", 15, Ui.RUIM, true, true))
	titulo.visible = n == 0
	titulo.foco = 1.0
	if n == 0: telao.esconde()
	if Ui.calmo or DisplayServer.get_name() == "headless" or de == n: return
	if _tween and _tween.is_valid(): _tween.kill()
	pagina.modulate.a = 0.0
	pagina.position.x = 26.0 if n > de else -26.0
	_tween = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(pagina, "modulate:a", 1.0, 0.25)
	_tween.tween_property(pagina, "position:x", 0.0, 0.35)


# ---------------------------------------------------------------- primeira página

## Linha do menu: letra de cartaz que acende e avança quando o ponteiro ou o teclado chega nela.
class Comando extends Button:
	var nota := ""
	var tam := 46
	var _luz := 0.0

	static func novo(txt: String, nota_: String, acao: Callable, tam_ := 46) -> Comando:
		var c := Comando.new()
		c.text = txt
		c.nota = nota_
		c.tam = tam_
		c.flat = true
		c.pressed.connect(func(): Sons.toque("entra"); acao.call())
		c.custom_minimum_size = Vector2(500, tam_ + 9)
		c.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]: c.add_theme_color_override(k, Color.TRANSPARENT)
		for k in ["normal", "hover", "pressed", "focus"]: c.add_theme_stylebox_override(k, StyleBoxEmpty.new())
		c.mouse_entered.connect(c.grab_focus)
		c.focus_entered.connect(func(): Sons.toque("passa"); c.set_process(true))
		c.focus_exited.connect(func(): c.set_process(true))
		return c

	func _process(dt: float) -> void:
		var alvo := 1.0 if has_focus() else 0.0
		_luz = alvo if Ui.calmo else move_toward(_luz, alvo, dt * 6.5)
		queue_redraw()
		if _luz == alvo: set_process(false)

	func _draw() -> void:
		var u := smoothstep(0.0, 1.0, _luz)
		var h := size.y
		if u > 0.01:
			var a := Color(Ui.AMARELO, 0.34 * u)
			var z := Color(Ui.AMARELO, 0.0)
			draw_polygon(PackedVector2Array([Vector2(0, 2), Vector2(size.x, 2), Vector2(size.x, h - 2), Vector2(0, h - 2)]), PackedColorArray([a, z, z, a]))
			draw_rect(Rect2(0, h * 0.5 * (1.0 - u) + 2, 5, (h - 4) * u), Ui.AMARELO)
		var x := 20.0 + 14.0 * u
		var y := h * 0.5 + tam * 0.36
		var t := text.to_upper()
		draw_string_outline(Ui.titulo, Vector2(x, y + 2), t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, 8, Color(0.04, 0.01, 0.04, 0.5))
		draw_string(Ui.titulo, Vector2(x, y), t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, Color("f6e9d8").lerp(Color("ffd873"), u))


func _inicio() -> void:
	if anterior:
		onde = anterior.onde
		opt = anterior.opt
		criacao = anterior.criacao
		editor = anterior.editor
		anterior = {}
	Ui.destaque = Ui.AMARELO
	var tem := Mundo.existe()
	var logo := TextureRect.new()
	logo.texture = preload("res://assets/marca/logo.png")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.custom_minimum_size = Vector2(520, 176)
	logo.size_flags_horizontal = SIZE_SHRINK_BEGIN
	logo.mouse_filter = MOUSE_FILTER_IGNORE
	logo.material = _reflexo()
	var frase := Ui.sombreia(Ui.fixa(Ui.rot("O cinema do mundo inteiro, de 1920 até o futuro.", 19), Color("f1dfc9")))
	var guardadas := VAGAS.filter(func(v): return Mundo.existe(v[0])).size()
	var itens := []
	if tem: itens.append(["Continuar", "Volta para a carreira em andamento.   C", _continuar])
	itens.append(["Nova carreira", "Crie a pessoa, a cidade, a empresa e a marca, etapa por etapa.   N", _criar])
	itens.append(["Sortear um estúdio", "Fundador, cidade, época, nome e logotipo no dado. Dá para trocar tudo antes de assinar.   S", _sortear_tudo])
	if tem: itens.append(["O Último Rolo", "Los Angeles, 2012. Uma ideia no caderno e três finalistas para entrevistar.   R", _exemplo])
	if guardadas: itens.append(["Carregar partida", "%s na estante, com as cópias no tempo.   L" % ("Uma carreira" if guardadas == 1 else "%d carreiras" % guardadas), _estante])
	itens.append(["Opções", "Tela, som, tempo, salvamento e teclas.   O", func(): jogo.opcoes()])
	itens.append(["Sair", "Fecha o jogo. A carreira já está gravada.", func(): get_tree().quit()])
	_dica = Ui.sombreia(Ui.fixa(Ui.rot("", 16), Color("f3dcc2")))
	var lista := Ui.coluna([], 1)
	var tam := 46 if itens.size() <= 6 else 42
	for x in itens:
		var c := Comando.novo(x[0], x[1], x[2], tam)
		c.focus_entered.connect(func(): _dica.text = c.nota)
		lista.add_child(c)
	var esq := Ui.coluna([logo, Ui.margem(frase, 22, 0, 0, 14), lista], 0)
	esq.mouse_filter = MOUSE_FILTER_IGNORE
	var area := Ui.margem(esq, 64, 44, 0, 0)
	area.set_anchors_and_offsets_preset(PRESET_TOP_LEFT)
	area.mouse_filter = MOUSE_FILTER_IGNORE
	pagina.add_child(area)
	# pé: o que faz a linha acesa, a versão e o último aviso
	var pe := Ui.coluna([aviso, _dica, Ui.sombreia(Ui.fixa(Ui.rot("Versão %s   ·   F11 tela cheia" % ProjectSettings.get_setting("application/config/version"), 13), Color("bba7a4")))], 5)
	aviso.custom_minimum_size.x = 480
	pe.mouse_filter = MOUSE_FILTER_IGNORE
	pagina.add_child(pe)
	pe.set_anchors_and_offsets_preset(PRESET_BOTTOM_LEFT)
	pe.offset_left = 86; pe.offset_top = -80; pe.offset_bottom = -26
	pe.grow_vertical = GROW_DIRECTION_BEGIN
	var canto := Ui.linha([Ui.bot_ic("sol" if Ui.claro else "lua", func(): jogo.troca_modo(); theme = Ui.tema(); etapa(0), "Modo claro ou escuro dentro do jogo", 20),
		Ui.bot_ic("engrenagem", func(): jogo.opcoes(), "Opções", 20)], 8)
	pagina.add_child(canto)
	canto.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
	canto.offset_left = -112; canto.offset_top = 24; canto.offset_right = -24
	var faixa := _ultima_sessao() if tem else _convite()
	pagina.add_child(faixa)
	faixa.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT)
	faixa.grow_horizontal = GROW_DIRECTION_BEGIN
	faixa.grow_vertical = GROW_DIRECTION_BEGIN
	faixa.offset_right = -36; faixa.offset_bottom = -34
	faixa.offset_left = faixa.offset_right; faixa.offset_top = faixa.offset_bottom
	if recado != "": aviso.text = recado; aviso.add_theme_color_override("font_color", Color("9be8b8")); recado = ""
	_foca.call_deferred(weakref(lista.get_child(0)))


## Adiado, porque a página ainda está nascendo; a referência fraca aguenta a página sumir antes da hora.
func _foca(ref: WeakRef) -> void:
	var c := ref.get_ref() as Control
	if c and c.is_inside_tree(): c.grab_focus()


## Um brilho atravessa o letreiro de tempos em tempos.
static func _reflexo() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = "shader_type canvas_item; uniform float ligado = 1.0; void fragment() { vec4 c = texture(TEXTURE, UV); float p = fract(TIME / 7.0) * 3.2 - 0.6; float f = exp(-pow((UV.x + UV.y * 0.35 - p) * 7.0, 2.0)); c.rgb += vec3(1.0, 0.92, 0.72) * f * 0.55 * c.a * ligado; COLOR = c; }"
	m.set_shader_parameter("ligado", 0.0 if Ui.calmo else 1.0)
	return m


## Tira de película com furos em cima e embaixo.
static func pelicula(filho: Control, larg := 0.0) -> PanelContainer:
	var p := PanelContainer.new()
	var s := Ui.caixa(Color(0.055, 0.03, 0.05, 0.90), 6, 0, Color(1.0, 0.85, 0.6, 0.18))
	p.add_theme_stylebox_override("panel", s)
	p.custom_minimum_size.x = larg
	p.draw.connect(func():
		var x := 12.0
		while x < p.size.x - 20.0:
			for y in [6.0, p.size.y - 15.0]: p.draw_style_box(Hud._furo(), Rect2(x, y, 14, 9))
			x += 26.0)
	p.add_child(Ui.margem(filho, 18, 25, 18, 25))
	return p


## Telinha com a abertura do estúdio passando, de tempos em tempos.
static func telinha(marca_: Dictionary, w: float) -> Control:
	var a := Abertura.nova(marca_, false)
	a.fim_preto = false
	a.custom_minimum_size = Vector2(w, w * 9.0 / 16.0)
	a.size_flags_vertical = SIZE_SHRINK_CENTER
	if Ui.calmo:
		a.tocando = false
		a.t = 4.6
	else:
		a.acabou.connect(func():
			if a.is_inside_tree(): a.get_tree().create_timer(6.0).timeout.connect(func(): if is_instance_valid(a): a.repetir()))
	return a


static func faz_tempo(vaga: String) -> String:
	var s := int(Time.get_unix_time_from_system()) - int(FileAccess.get_modified_time("%s/%s.sav" % [Mundo.PASTA, vaga]))
	if s < 90: return "agora há pouco"
	if s < 3600: return "há %d minutos" % (s / 60)
	if s < 86400: return "há %d hora%s" % [s / 3600, "" if s < 7200 else "s"]
	var d := s / 86400
	return "ontem" if d == 1 else ("há %d dias" % d if d < 60 else "há %d meses" % (d / 30))


func _ultima_sessao() -> Control:
	return Ui.no_escuro(func():
		var f := Mundo.ficha_vaga("auto")
		var nums := Ui.linha([], 26)
		for x in [["Data", f.get("data", "")], ["Caixa", f.get("caixa", "")], ["Filmes", str(f.get("filmes", 0))], ["Prêmios", str(f.get("premios", 0))]]:
			nums.add_child(Ui.dado(x[0], x[1], Ui.RUIM if x[0] == "Caixa" and f.get("vermelho", false) else Ui.TINTA, 18))
		var quem: String = " · ".join(PackedStringArray([f.get("fundador", ""), f.get("cidade", "")]).slice(0 if f.get("fundador", "") != "" else 1))
		var tx := Ui.coluna([Ui.sobretitulo("Última sessão, " + faz_tempo("auto"), Ui.AMARELO, 12), Ui.corta(Ui.tit(f.estudio, 44)), Ui.rot(quem, 16, Ui.CINZA), Ui.espaco(6), nums], 1)
		tx.alignment = BoxContainer.ALIGNMENT_CENTER
		tx.custom_minimum_size.x = 330
		var l := Ui.linha([telinha(f.marca, 300), Ui.cresce(tx)], 20)
		for c in f.get("capas", []).slice(0, 3):
			var p := TextureRect.new()
			p.texture = Capa.textura(c, 160)
			p.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			p.custom_minimum_size = Vector2(112, 168)
			p.size_flags_vertical = SIZE_SHRINK_CENTER
			p.mouse_filter = MOUSE_FILTER_IGNORE
			l.add_child(p)
		return pelicula(l, 0.0))


## Quem abre o jogo pela primeira vez encontra uma história pronta para começar.
func _convite() -> Control:
	return Ui.no_escuro(func():
		var d := Marca.completa({"nome": "Echo Park Films", "lema": "Filmes que ficam", "simbolo": "projetor", "moldura": "anel", "letra": "limelight", "arranjo": "emblema", "material": "ouro", "abertura": "projecao", "cores": ["1a1018", "ffe3ae", "f0a030"]})
		var tx := Ui.coluna([Ui.sobretitulo("Primeira vez por aqui?", Ui.AMARELO, 12), Ui.tit("O Último Rolo", 44), Ui.larg(Ui.rot("Los Angeles, 2012. Um estúdio pequeno, uma ideia no caderno e três finalistas para a direção de produção. Bom começo para conhecer a casa.", 16, Ui.CINZA, false, true), 400), Ui.espaco(4), Ui.linha([Ui.bot("Jogar O Último Rolo", _exemplo, true), Ui.espaco()])], 4)
		tx.alignment = BoxContainer.ALIGNMENT_CENTER
		return pelicula(Ui.linha([telinha(d, 300), Ui.cresce(tx)], 22), 780.0))


# ---------------------------------------------------------------- estante das carreiras

func _estante() -> void:
	_troca_pagina(-1)
	telao.mostra("cinemateca", 2027)
	Ui.destaque = Color("59b8a6")
	var linha := Ui.linha([], 14)
	for v in VAGAS: linha.add_child(Ui.enche(_lata(v)))
	var tempo := Ui.fluxo([], 10)
	for v in TEMPO:
		var f := Mundo.ficha_vaga(v[0])
		if f.is_empty() or f.get("ruim", false): continue
		var b := Ui.clicavel(Ui.linha([Emblema.ficha(f.marca, 40), Ui.coluna([Ui.rot(f.estudio, 15, Ui.TINTA, true), Ui.rot("%s   ·   %s   ·   %s" % [v[1], f.data, f.caixa], 14, Ui.CINZA)], 0)], 10), _abrir_vaga.bind(v[0]), false, 9, Ui.PAINEL)
		b.tooltip_text = "Voltar a este ponto da carreira"
		tempo.add_child(b)
	var acoes := Ui.linha([Ui.bot_ic("voltar", etapa.bind(0), "Esc", 17, "Voltar"), Ui.cresce(aviso)], 14)
	if Mudanca.pendente(): acoes.add_child(Ui.bot_ic("rolo", func():
		var n := Mudanca.trazer()
		_estante()
		aviso.text = "Vieram %d partidas do Claquete." % n, "O jogo se chamava Claquete. Copia as partidas de lá, sem apagar as de origem.", 17, "Trazer partidas do Claquete"))
	acoes.add_child(Ui.bot_ic("salvar", func(): OS.shell_open(ProjectSettings.globalize_path(Mundo.PASTA)), "Para fazer uma cópia em outro lugar", 17, "Abrir a pasta"))
	var c := Ui.coluna([Ui.sombreia(Ui.sobretitulo("Carregar partida", Ui.destaque)), Ui.sombreia(Ui.tit("A estante das suas carreiras", 50)), Ui.espaco(2), Ui.enche(linha)], 2)
	if tempo.get_child_count():
		c.add_child(Ui.espaco(8))
		c.add_child(Ui.sombreia(Ui.rot("Cópias no tempo", 17, Ui.TINTA, true)))
		c.add_child(tempo)
	else: tempo.free()
	c.add_child(Ui.espaco(8))
	c.add_child(acoes)
	var m := Ui.margem(c, 56, 40, 56, 28)
	m.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	pagina.add_child(m)


## Uma vaga na estante: a tela de abertura do estúdio, os números da carreira e o que dá para fazer com ela.
func _lata(v: Array) -> Control:
	var f := Mundo.ficha_vaga(v[0])
	if f.is_empty():
		var vz := Ui.coluna([Ui.espaco(30), Icone.no("rolo", 74, Color(Ui.APAGADO, 0.5)), Ui.ao_lado(Ui.tit(v[1], 28, Ui.APAGADO), HORIZONTAL_ALIGNMENT_CENTER), Ui.ao_lado(Ui.rot("Vazio", 15, Ui.APAGADO), HORIZONTAL_ALIGNMENT_CENTER)], 8)
		return Ui.painel(vz, 16, Color(Ui.PAINEL, 0.6))
	var tela_ := Abertura.nova(f.marca, false)
	tela_.tocando = false
	tela_.t = 4.7
	tela_.custom_minimum_size.y = 154
	var capas := Ui.linha([], 6)
	for c in f.capas.slice(0, 4):
		var p := TextureRect.new()
		p.texture = Capa.textura(c, 96)
		p.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		p.custom_minimum_size = Vector2(56, 84)
		p.mouse_filter = MOUSE_FILTER_IGNORE
		capas.add_child(p)
	var dados := Ui.grade(2, [], 8)
	for x in [["Data", f.get("data", "")], ["Caixa", f.get("caixa", "")], ["Filmes", "%d   ·   %d em produção" % [f.get("filmes", 0), f.get("fazendo", 0)]], ["Prêmios", str(f.get("premios", 0))]]:
		dados.add_child(Ui.cresce(Ui.dado(x[0], x[1], Ui.RUIM if x[0] == "Caixa" and f.get("vermelho", false) else Ui.TINTA, 16)))
	var abrir := Ui.bot("Abrir", _abrir_vaga.bind(v[0]), true)
	abrir.set_meta("vaga", v[0])
	abrir.disabled = f.get("ruim", false)
	var sim: bool = _apagar == v[0]
	var tirar := Ui.bot("Apagar de vez?" if sim else "Apagar", func():
		if _apagar == v[0]: Mundo.apagar(v[0])
		var pede: bool = _apagar != v[0]
		_estante()
		if pede:
			_apagar = v[0]
			_refaz_lata.call_deferred(v))
	tirar.tooltip_text = "Pede um segundo clique antes de apagar"
	tirar.set_meta("apaga", v[0])
	if sim: tirar.add_theme_color_override("font_color", Ui.RUIM)
	var quem: String = f.get("fundador", "")
	return Ui.painel(Ui.coluna([Ui.linha([Ui.sobretitulo(v[1], Ui.destaque, 12), Ui.espaco(), Ui.rot(faz_tempo(v[0]), 13, Ui.CINZA)]), tela_, Ui.corta(Ui.tit(f.estudio, 32)),
		Ui.corta(Ui.rot("%s%s" % [quem + "  ·  " if quem else "", f.get("cidade", "")], 15, Ui.CINZA)), dados, Ui.enche(Ui.espaco()), capas, Ui.linha([Ui.cresce(abrir), tirar], 8)], 9), 14)


func _refaz_lata(v: Array) -> void:
	for b in pagina.find_children("*", "Button", true, false):
		if b.has_meta("apaga") and b.get_meta("apaga") == v[0]:
			b.text = "Apagar de vez?"
			b.add_theme_color_override("font_color", Ui.RUIM)


func _abrir_vaga(vaga: String) -> void:
	_cortina(func():
		var x := Mundo.abrir(vaga)
		if not x:
			aviso.text = "Não foi possível abrir a partida salva."
			return
		if vaga != "auto" and not x.assumir_vaga():
			aviso.text = "Falha ao preservar a partida atual. Confira o espaço livre."
			return
		jogo.iniciar(x))


func _continuar() -> void:
	_abrir_vaga("auto")


## Cobre a tela enquanto o mundo carrega, para o jogo nunca parecer travado.
func _cortina(fn: Callable, txt := "Preparando o estúdio") -> void:
	if DisplayServer.get_name() == "headless":
		fn.call()
		return
	var c := Cortina.nova(txt)
	add_child(c)
	for i in 3: await get_tree().process_frame
	fn.call()
	if is_inside_tree() and is_instance_valid(c): c.queue_free()


class Cortina extends ColorRect:
	static func nova(txt: String) -> Cortina:
		var c := Cortina.new()
		c.color = Color("0b0609")
		c.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		var centro := CenterContainer.new()
		centro.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		var l := TextureRect.new()
		l.texture = preload("res://assets/marca/icone.png")
		l.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		l.custom_minimum_size = Vector2(120, 120)
		l.size_flags_horizontal = SIZE_SHRINK_CENTER
		centro.add_child(Ui.coluna([l, Ui.ao_lado(Ui.fixa(Ui.tit(txt, 34), Color("f6e3c4")), HORIZONTAL_ALIGNMENT_CENTER)], 18))
		c.add_child(centro)
		return c


# ---------------------------------------------------------------- moldura das etapas

func _moldura(n: int, dados: Array) -> void:
	var cab := Ui.linha([], 8)
	var logo := TextureRect.new()
	logo.texture = preload("res://assets/marca/logo_curto.png")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.custom_minimum_size = Vector2(150, 48)
	cab.add_child(logo)
	cab.add_child(Ui.espaco())
	for i in ETAPAS.size():
		var b := Ui.bot("%d   %s" % [i + 1, ETAPAS[i][0]], etapa.bind(i + 1))
		b.add_theme_font_size_override("font_size", 16)
		Ui.marca(b, i + 1 == n)
		b.tooltip_text = ETAPAS[i][2]
		cab.add_child(b)
	cab.add_child(Ui.espaco())
	cab.add_child(Ui.bot_ic("fechar", etapa.bind(0), "Voltar ao menu", 18))
	var topo := PanelContainer.new()
	var s := Ui.caixa(Ui.BARRA, 0)
	s.border_width_bottom = 2
	s.border_color = Color("9a6a20") if not Ui.claro else Color("d9b36a")
	topo.add_theme_stylebox_override("panel", s)
	topo.material = Telao.vidro()
	topo.add_child(Ui.margem(cab, 20, 6, 16, 7))
	pagina.add_child(topo)
	topo.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
	local = Ui.rot("", 16, Ui.destaque, true)
	var dado: Control = Ui.espaco()
	match n:
		1: dado = Ui.bot_ic("dado", func():
			var novo := Sorteio.fundador(Sorteio.novo_dado(), onde.iso, onde.ano, onde.cidade)
			for k in Marca.CHAVES + ["editorial", "capital", "selo"]: novo[k] = opt.get(k, "")
			opt = novo
			etapa(1), "Outra pessoa, com outro rosto e outro passado", 18, "Sortear a pessoa")
		2: dado = Ui.bot_ic("dado", func():
			var s2 := Sorteio.estudio(Sorteio.novo_dado())
			onde = s2.onde
			etapa(2), "Outra cidade e outra época", 18, "Sortear cidade e ano")
		3: dado = Ui.bot_ic("dado", func():
			var rng := Sorteio.novo_dado()
			Sorteio.negocio(rng, opt)
			criacao.estudio = Nomes.estudio(rng, onde.iso).left(36)
			etapa(3), "Outro nome, outro lema e outra linha editorial", 18, "Sortear a empresa")
		4: dado = Ui.bot_ic("dado", func():
			Marca.vestir(opt, Marca.sortear(Sorteio.novo_dado(), criacao.estudio, opt.get("lema", "")))
			etapa(4), "Símbolo, letra, moldura, cores, material e abertura", 18, "Sortear o logotipo")
		_: if sorteado: dado = Ui.bot_ic("dado", _sortear_tudo, "Outro estúdio, do zero", 18, "Sortear tudo de novo")
	dado.size_flags_horizontal = SIZE_SHRINK_BEGIN
	aviso.size_flags_horizontal = SIZE_EXPAND_FILL
	var proximo := Ui.bot("Avançar   ›" if n < FIM else "Abrir o estúdio", etapa.bind(n + 1) if n < FIM else _abrir, true)
	proximo.add_theme_font_size_override("font_size", 19)
	var pe := Ui.linha([Ui.bot_ic("voltar", etapa.bind(n - 1), "Esc", 17, "Voltar"), dado, local, aviso, Ui.rot("1 a 5  etapas   ·   Esc  voltar", 14, Ui.CINZA), proximo], 16)
	var base := PanelContainer.new()
	var sb := Ui.caixa(Ui.BARRA, 0)
	sb.border_width_top = 1
	sb.border_color = Ui.LINHA
	base.add_theme_stylebox_override("panel", sb)
	base.material = Telao.vidro()
	base.add_child(Ui.margem(pe, 20, 9, 20, 10))
	pagina.add_child(base)
	base.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	base.grow_vertical = GROW_DIRECTION_BEGIN


## Painel de vidro num retângulo da tela, medido a partir das bordas. dir e baixo negativos contam da borda oposta.
func _painel_em(c: Control, esq: float, alto: float, dir: float, baixo: float, margem := 20) -> PanelContainer:
	return _poe_painel(Ui.painel(c, margem, Ui.PAINEL), esq, alto, dir, baixo)


func _poe_painel(p: PanelContainer, esq: float, alto: float, dir: float, baixo: float) -> PanelContainer:
	pagina.add_child(p)
	p.set_anchors_preset(PRESET_FULL_RECT)
	p.anchor_left = 0.0 if esq >= 0.0 else 1.0
	p.offset_left = esq
	p.anchor_top = 0.0 if alto >= 0.0 else 1.0
	p.offset_top = alto
	p.anchor_right = 1.0 if dir <= 0.0 else 0.0
	p.offset_right = dir
	p.anchor_bottom = 1.0 if baixo <= 0.0 else 0.0
	p.offset_bottom = baixo
	return p


func _pergunta(n: int) -> Control:
	return Ui.coluna([Ui.sobretitulo("Etapa %d de %d" % [n, FIM], Ui.destaque, 12), Ui.tit(ETAPAS[n - 1][2], 34)], -2)


func _local() -> void:
	opt.cidade = onde.cidade
	var corte: Array = Cabelo.ESTILOS.get(opt.ficha.cabelo, {}).get("e", [1920, 2100])
	if onde.ano < corte[0] or onde.ano > corte[1]: opt.ficha.cabelo = "coque"
	if opt.roupa not in EditorFundador.roupas_de(onde.ano): opt.roupa = "colete"
	if is_instance_valid(local): local.text = "%s   ·   %s   ·   %d" % [criacao.estudio, Sedes.nome(onde.cidade), onde.ano]


# ---------------------------------------------------------------- 1. quem sou

func _quem() -> void:
	var q := Espelho.novo(opt, onde.ano)
	q.passo = editor.get("passo", 0)
	_na_pintura(q, ESPELHO)
	# a plaquinha de latão na moldura
	var nome := Ui.corta(Ui.ao_lado(Ui.tit("", 33, Color("2b1708")), HORIZONTAL_ALIGNMENT_CENTER))
	var linha := Ui.corta(Ui.ao_lado(Ui.rot("", 14, Color("4a2c10"), true), HORIZONTAL_ALIGNMENT_CENTER))
	var placa := PanelContainer.new()
	var s := Ui.caixa(Color("e6bd68"), 5, 6, Color("7a4f16"))
	s.set_border_width_all(2)
	s.shadow_color = Color(0, 0, 0, 0.5)
	s.shadow_size = 9
	placa.add_theme_stylebox_override("panel", s)
	placa.add_child(Ui.margem(Ui.coluna([nome, linha], -3), 14, 0, 14, 2))
	placa.draw.connect(func():
		for x in [9.0, placa.size.x - 9.0]:
			placa.draw_circle(Vector2(x, placa.size.y * 0.5), 3.4, Color("8a5a1c"))
			placa.draw_line(Vector2(x - 2.2, placa.size.y * 0.5 - 2.2), Vector2(x + 2.2, placa.size.y * 0.5 + 2.2), Color("4a2c10"), 1.2))
	_na_pintura(placa, Rect2(265, 782, 470, 86))
	var escreve := func():
		nome.text = opt.artistico.strip_edges() if opt.artistico.strip_edges() else opt.civil
		linha.text = "%d anos em %d   ·   %s" % [q.idade(), onde.ano + q.passo * 20, Vivencia.ARQUETIPOS[opt.arquetipo][0] if Vivencia.ARQUETIPOS.has(opt.get("arquetipo", "")) else opt.profissao]
	escreve.call()
	var barra := HBoxContainer.new()
	barra.alignment = BoxContainer.ALIGNMENT_CENTER
	barra.add_theme_constant_override("separation", 14)
	barra.add_child(Ui.escolha(["Agora", "+20 anos", "+40 anos"], q.passo, func(i):
		editor.passo = i
		q.passo = i
		q.mostra()
		escreve.call(), 14))
	var vista := Ui.bot_ic("olho", func():
		q.inteiro = not q.inteiro
		q.mostra(), "Alterna o rosto e o corpo inteiro", 16, "Rosto ou corpo")
	vista.add_theme_font_size_override("font_size", 14)
	barra.add_child(vista)
	_na_pintura(barra, Rect2(180, 896, 640, 52))
	var ed := EditorFundador.novo(opt, onde.ano, editor)
	ed.mudou.connect(func():
		q.mostra()
		escreve.call())
	ed.olha.connect(func(tudo):
		if q.inteiro != tudo:
			q.inteiro = tudo
			q.mostra())
	_painel_em(ed, 748, 78, -20, -80, 18)


# ---------------------------------------------------------------- 2. a sede

func _sede() -> void:
	_painel_em(EscolheSede.nova(onde, _local), 40, 84, -40, -84)


# ---------------------------------------------------------------- 3. a empresa

var previa: VBoxContainer


func _empresa() -> void:
	var tipos := Fundador.CAPITAIS.keys()
	previa = Ui.coluna([], 9)
	var v := Ui.coluna([_pergunta(3), EditorFundador.item("Nome do estúdio", _editor_nome()),
		Ui.linha([EditorFundador.item("Espaço e estrutura", _porte()), EditorFundador.item("Origem do capital", EditorFundador.opcao(opt, "capital", tipos, Fundador.CAPITAIS.values(), _resumo))]),
		EditorFundador.item("Selo da casa · que filmes só ela faria", _selo()),
		EditorFundador.item("Linha editorial", EditorFundador.campo(opt, "editorial", 160)), Ui.separador(),
		EditorFundador.item("Clube Refletor · só personagens fictícios", _bastidores()),
		Ui.linha([EditorFundador.item("Agenda histórica", EditorFundador.opcao(opt, "historia_alternativa", [true, false], ["História alternativa", "Preservar marcos"])),
			EditorFundador.item("Semente da partida", EditorFundador.campo(criacao, "semente", 15, Callable(), "Automática"))]),
		Ui.rot("No modo alternativo, uma contratação pode mudar o elenco histórico. Em ambos os modos, a carreira continua depois de 2027.", 15, Ui.CINZA, false, true)], 12)
	_painel_em(Ui.rola(v), 40, 84, 800, -84)
	_painel_em(Ui.rola(previa), 820, 84, -40, -84)
	_resumo()


func _editor_nome() -> Control:
	var nome := EditorFundador.campo(criacao, "estudio", 36, _batiza, "Nome do estúdio")
	var dado := Ui.bot_ic("dado", func():
		var gerador := Mundo.new()
		gerador.rng.randomize()
		criacao.estudio = Nomes.estudio(gerador.rng, onde.iso).left(36)
		nome.text = criacao.estudio
		_batiza(), "Sortear nome")
	return Ui.linha([Ui.cresce(nome), dado], 6)


func _batiza() -> void:
	_local()


func _porte() -> Control:
	return EditorFundador.opcao(criacao, "porte", Fundador.ESPACOS.keys(), Fundador.ESPACOS.values(), _resumo)


## A cara da casa: pode nascer com a partida ou ser decidida depois, em Meu selo.
func _selo() -> Control:
	if not opt.has("selo"): opt.selo = ""
	var ids := [""] + Selo.MANIFESTOS.keys()
	return EditorFundador.opcao(opt, "selo", ids, ids.map(func(k): return "Selo · " + ("decidir depois" if k == "" else Selo.MANIFESTOS[k].nome)))


func _bastidores() -> Control:
	return EditorFundador.opcao(criacao, "bastidor", [0, 1, 2], Bastidores.NIVEIS.map(func(n): return "Bastidores · " + n[0]))


func _resumo() -> void:
	opt.sala = criacao.porte == "sala"
	if not is_instance_valid(previa): return
	Ui.limpar(previa)
	var porte: String = "independente" if opt.sala else criacao.porte
	var plano := Fundador.plano(porte, onde.ano, onde.iso, opt)
	var c: String = "Uma sala alugada. Sem pessoal fixo, sem filmes e com uma vaga no orçamento." if opt.sala else Banco.mercado.inicios[porte].desc
	if porte == "independente" and not opt.sala: c = "Produtora independente com um palco próprio e estrutura para o primeiro longa."
	previa.add_child(Ui.rot(c, 15, Ui.CINZA, false, true))
	var prazo := floori(plano.total / plano.base)
	previa.add_child(Ui.linha([Ui.dado("Caixa da empresa", auxiliar.dinheiro(plano.total), Ui.BOM),
		Ui.dado("Seu aporte", auxiliar.dinheiro(plano.aporte)), Ui.dado("Patrimônio restante", auxiliar.dinheiro(plano.saldo))], 25))
	previa.add_child(Ui.rot("%d%% das ações e dos votos  ·  %s de aluguel por semana" % [plano.votos, auxiliar.dinheiro(plano.aluguel)], 16, Ui.TINTA, true, true))
	if plano.credito:
		previa.add_child(Ui.rot("Crédito de %s em 104 amortizações semanais de %s, mais juros de 9%% ao ano sobre o saldo." % [auxiliar.dinheiro(plano.credito), auxiliar.dinheiro(plano.parcela)], 15, Ui.VINHO2, false, true))
	elif plano.socio:
		previa.add_child(Ui.rot("Sócio aporta %s. Veta orçamentos acima de 80%% do caixa livre após coprodução." % auxiliar.dinheiro(plano.socio), 15, Ui.VINHO2, false, true))
	else: previa.add_child(Ui.rot("Você assume o risco e decide os orçamentos sem veto.", 15, Ui.BOM, false, true))
	if plano.folha > 0: previa.add_child(Ui.rot("Seis contratos por 104 semanas. Folha estimada em %s por semana, incluída na previsão." % auxiliar.dinheiro(plano.folha), 15, Ui.BOM, false, true))
	previa.add_child(Ui.rot("Estimativa de %d semanas sem receitas, a %s por semana, antes de novas contratações e despesas variáveis." % [prazo, auxiliar.dinheiro(plano.base)], 15, Ui.CINZA, false, true))


# ---------------------------------------------------------------- 4. a marca

func _marca() -> void:
	var o := OficinaMarca.nova(opt, func(): return criacao.estudio, editor.get_or_add("oficina", {}))
	o.pais = onde.iso
	o.est.ano = onde.ano
	pagina.add_child(o)
	_na_pintura(o.tela, TELA_CINEMA)
	_poe_painel(o.esquerda, 20, 74, 344, 562)
	_poe_painel(o.direita, -344, 74, -20, 562)
	_poe_painel(o.mesa, 20, -322, -20, -72)


# ---------------------------------------------------------------- 5. a estreia

func _estreia() -> void:
	previa = Ui.coluna([], 13)
	var v := Ui.coluna([Ui.tit("O Último Rolo" if anterior else "Seu primeiro dia no estúdio", 42), Ui.rot(criacao.estudio, 24, Ui.destaque, true, true),
		Ui.rot("Ao abrir o estúdio você recebe a ideia no caderno e três finalistas para a direção de produção. Entrevistar é gratuito. A contratação e o início das filmagens ficam a seu critério." if anterior else opt.editorial, 16, Ui.TINTA, false, true), Ui.separador(), previa, Ui.separador(),
		Ui.rot("%s  /  %s" % [Bastidores.NIVEIS[criacao.bastidor][0], "História alternativa" if opt.historia_alternativa else "Marcos históricos preservados"], 15, Ui.CINZA, false, true),
		Ui.rot("A carreira não tem data para acabar. Os cálculos usam dólares do ano da partida.", 15, Ui.CINZA, false, true),
		Ui.bot("Ajustar escolhas", etapa.bind(3))], 12)
	_painel_em(Ui.rola(v), 820, 84, -40, -84)
	_resumo()


# ---------------------------------------------------------------- caminhos

## Uma partida nova inteira no dado. Cai na última etapa, onde dá para sortear de novo ou ajustar.
func _sortear_tudo() -> void:
	var s := Sorteio.estudio(Sorteio.novo_dado(), {"bastidor": criacao.bastidor})
	anterior = {}
	onde = s.onde
	opt = s.opt
	criacao = s.criacao
	editor = {"iniciado": true}
	sorteado = true
	etapa(FIM)


func _exemplo() -> void:
	anterior = {"onde": onde, "opt": opt, "editor": editor, "criacao": criacao}
	onde = {"ano": 2012, "cidade": "la", "iso": "US", "pinos": []}
	criacao = {"estudio": "Echo Park Films", "porte": "independente", "bastidor": 0, "semente": "713"}
	editor = {"iniciado": true}
	opt = Fundador.opcoes("US", 2012)
	Marca.vestir(opt, {"simbolo": "projetor", "moldura": "anel", "letra": "limelight", "arranjo": "emblema", "material": "ouro", "abertura": "projecao", "som": "piano", "efeito": "", "cores": ["1a1018", "ffe3ae", "f0a030"], "lema": "Filmes que ficam"})
	opt.sala = false
	opt.ambicao = "Levar O Último Rolo aos cinemas"
	etapa(FIM)


func _criar() -> void:
	if not editor.has("iniciado"):
		criacao.porte = "sala"
		editor.iniciado = true
	etapa(1)


func _abrir() -> void:
	var semente := String(criacao.semente).strip_edges()
	if not opt.civil.strip_edges() or not criacao.estudio.strip_edges():
		aviso.text = "Informe o nome civil e o nome do estúdio."
		return
	if semente and (not semente.is_valid_int() or int(semente) <= 0):
		aviso.text = "Use uma semente inteira positiva ou deixe o campo em branco."
		return
	_cortina(_comeca.bind(int(semente)), "Pendurando o letreiro")


func _comeca(semente: int) -> void:
	opt.sala = criacao.porte == "sala"
	var porte: String = "independente" if opt.sala else criacao.porte
	var partida := Mundo.novo(String(criacao.estudio).strip_edges(), porte, onde.ano, onde.iso, semente, criacao.bastidor, opt)
	var vaga := {}
	if anterior:
		Pauta.criar(partida, true)
		vaga = Diretoria.abrir_vaga(partida, "producao")
	if not partida.assumir_vaga():
		aviso.text = "Não foi possível guardar a carreira. Confira o espaço livre."
		return
	var historia := anterior
	jogo.iniciar(partida)
	if historia:
		jogo.estado("diretoria").merge({"aba": "selecao", "cargo": vaga.cargo, "fonte": vaga.fonte, "vaga": vaga.id, "candidato": 0}, true)
	jogo.ir("diretoria")
	jogo.sessao_de_abertura()
