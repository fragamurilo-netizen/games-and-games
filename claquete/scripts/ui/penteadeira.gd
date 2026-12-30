class_name Penteadeira
extends RefCounted
## O camarim pintado: o espelho, a plaquinha de latão, os comandos embaixo do vidro e a mesa com as abas.
## Na criação mora dentro do menu; no meio da carreira abre em tela cheia para trocar de visual.
## A prova acontece num rascunho: só "Usar este visual" muda a carreira.

const VIDRO := Rect2(130, 150, 740, 620)
const PLACA := Rect2(265, 782, 470, 86)
const COMANDOS := Rect2(130, 896, 740, 52)



## Monta espelho, placa, comandos e mesa. "poe" recebe (nó, retângulo na pintura de 1920 por 1080) e prende ao cenário.
static func arruma(poe: Callable, dados: Dictionary, ano: int, est: Dictionary, abas := []) -> EditorFundador:
	var q := Espelho.novo(dados, ano)
	q.passo = est.get("passo", 0)
	poe.call(q, VIDRO)
	var nome := Ui.corta(Ui.ao_lado(Ui.tit("", 33, Color("2b1708")), HORIZONTAL_ALIGNMENT_CENTER))
	var linha := Ui.corta(Ui.ao_lado(Ui.rot("", 14, Color("4a2c10"), true), HORIZONTAL_ALIGNMENT_CENTER))
	poe.call(latao(Ui.coluna([nome, linha], -3)), PLACA)
	var ed := EditorFundador.novo(dados, ano, est, abas)
	var barra := HBoxContainer.new()
	barra.alignment = BoxContainer.ALIGNMENT_CENTER
	barra.add_theme_constant_override("separation", 12)
	poe.call(barra, COMANDOS)
	var escreve := func():
		var tipo: String = dados.get("arquetipo", "")
		nome.text = dados.artistico.strip_edges() if dados.artistico.strip_edges() else dados.civil
		linha.text = "%d anos em %d   ·   %s" % [q.idade(), ano + q.passo * 20, Vivencia.ARQUETIPOS[tipo][0] if Vivencia.ARQUETIPOS.has(tipo) else dados.profissao]
	var monta := func(): _comandos(barra, ed, q, est, escreve)
	ed.mudou.connect(func():
		q.mostra()
		escreve.call())
	ed.olha.connect(func(modo):
		if q.modo == modo: return
		q.modo = modo
		q.mostra()
		monta.call())
	ed.lembrou.connect(monta)
	escreve.call()
	monta.call()
	return ed


## No celular: espelho e comandos lado a lado, parados em cima, e a mesa para rolar embaixo. Devolve [alto, mesa].
static func em_pe(dados: Dictionary, ano: int, est: Dictionary, abas := []) -> Array:
	var q := Espelho.novo(dados, ano)
	q.passo = est.get("passo", 0)
	var moldura := PanelContainer.new()
	var s := Ui.caixa(Color("2a1016"), 10, 4, Color("c99a5c"))
	s.set_border_width_all(3)
	moldura.add_theme_stylebox_override("panel", s)
	moldura.custom_minimum_size = Vector2(176, 204)
	moldura.add_child(q)
	var nome := Ui.tit("", 23, Color("fff3df"))
	nome.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nome.max_lines_visible = 2
	nome.add_theme_constant_override("line_spacing", -5)
	var linha := Ui.rot("", 14, Color("e8cfae"), false, true)
	linha.max_lines_visible = 2
	var ed := EditorFundador.novo(dados, ano, est, abas)
	ed.fichas = MarginContainer.new()
	ed.fichas.set_meta("largo", true)
	var barra := Ui.coluna([], 6)
	var escreve := func():
		var tipo: String = dados.get("arquetipo", "")
		nome.text = dados.artistico.strip_edges() if dados.artistico.strip_edges() else dados.civil
		linha.text = "%d anos em %d, %s" % [q.idade(), ano + q.passo * 20, String(Vivencia.ARQUETIPOS[tipo][0] if Vivencia.ARQUETIPOS.has(tipo) else dados.profissao).to_lower()]
	var monta := func():
		Ui.limpar(barra)
		var l := Ui.linha([], 0)
		_comandos(l, ed, q, est, escreve)
		var fs := l.get_children()
		for f in fs: l.remove_child(f)
		barra.add_child(fs[1])
		barra.add_child(fs[0])
		barra.add_child(Ui.linha([fs[2], fs[3]], 8))
		l.free()
	ed.mudou.connect(func():
		q.mostra()
		escreve.call())
	ed.olha.connect(func(modo):
		if q.modo == modo: return
		q.modo = modo
		q.mostra()
		monta.call())
	ed.lembrou.connect(monta)
	escreve.call()
	monta.call()
	return [Ui.como_esta(Ui.linha([moldura, Ui.cresce(Ui.coluna([nome, linha, barra], 5))], 12)), ed]


static func _comandos(barra: BoxContainer, ed: EditorFundador, q: Espelho, est: Dictionary, escreve: Callable) -> void:
	Ui.limpar(barra)
	barra.add_child(Ui.escolha(["Agora", "+20", "+40"] if Ui.cel else ["Agora", "+20 anos", "+40 anos"], q.passo, func(i):
		est.passo = i
		q.passo = i
		q.mostra()
		escreve.call(), 14))
	barra.add_child(Ui.escolha([["rosto", "Rosto"], ["corpo", "Corpo"], ["foto", "Foto"]], q.modo, func(k):
		q.modo = k
		q.mostra(), 14))
	for x in [["desfaz", -1, "Desfazer a última mudança do visual (Ctrl Z)"], ["refaz", 1, "Refazer (Ctrl Y)"]]:
		var b := Ui.bot_ic(x[0], ed.volta.bind(x[1]), x[2], 18)
		b.disabled = not ed.pode(x[1])
		b.name = "Desfazer" if x[1] < 0 else "Refazer"
		barra.add_child(b)


## Plaquinha de latão com dois parafusos.
static func latao(dentro: Control) -> PanelContainer:
	var placa := PanelContainer.new()
	var s := Ui.caixa(Color("e6bd68"), 5, 6, Color("7a4f16"))
	s.set_border_width_all(2)
	s.shadow_color = Color(0, 0, 0, 0.5)
	s.shadow_size = 9
	placa.add_theme_stylebox_override("panel", s)
	placa.add_child(Ui.margem(dentro, 14, 0, 14, 2))
	placa.draw.connect(func():
		for x in [9.0, placa.size.x - 9.0]:
			var c := Vector2(x, placa.size.y * 0.5)
			placa.draw_circle(c, 3.4, Color("8a5a1c"))
			placa.draw_line(c - Vector2(2.2, 2.2), c + Vector2(2.2, 2.2), Color("4a2c10"), 1.2))
	return placa


## Desfazer e refazer pelo teclado. Devolve se a tecla era para isso.
static func tecla(ed: EditorFundador, e: InputEvent) -> bool:
	if not (e is InputEventKey and e.pressed and e.is_command_or_control_pressed()) or not is_instance_valid(ed): return false
	var foco := ed.get_viewport().gui_get_focus_owner()
	if foco is LineEdit or foco is TextEdit: return false
	if e.keycode == KEY_Z: ed.volta(1 if e.shift_pressed else -1)
	elif e.keycode == KEY_Y: ed.volta(1)
	else: return false
	return true


# ---------------------------------------------------------------- no meio da carreira

## Abre o camarim em tela cheia por cima da partida.
static func abrir(j) -> SalaPintada:
	var m: Mundo = j.m
	var d: Dictionary = m.fundador.duplicate(true)
	d.idade = m.ano() - int(d.nasc)
	var sala := SalaPintada.abrir(j, "espelho")
	var usa := func():
		Fundador.mudar_visual(m, Visual.de(d))
		Sons.toque("entra")
		m.salvar()
		j._fecha_camada()
		j.atualizar()
		j.avisar("Visual novo. As próximas fotos já saem assim.")
	if Ui.cel:
		var x := em_pe(d, m.ano(), {"aba_pessoa": "visuais"}, EditorFundador.DO_VISUAL)
		sala.em_pe("Seu visual", "Mudar é de graça e vale a partir da próxima foto.", Ui.painel(x[1], 12), [Ui.bot("Usar este visual", usa, true)], Ui.coluna([Ui.margem(x[0], Cel.MARGEM, 0, Cel.MARGEM, 0), x[1].fichas], 8))
		return sala
	var ed := arruma(sala.poe, d, m.ano(), {"aba_pessoa": "visuais"}, EditorFundador.DO_VISUAL)
	sala.painel(Ui.painel(ed, 18, Ui.PAINEL), 748, 22, -20, -84)
	sala.tecla = func(e): return tecla(ed, e)
	sala.pe([Ui.bot("Deixar como está", j._fecha_camada), Ui.rot("Mudar é de graça e vale a partir da próxima foto. Atores e críticos vão notar.", 14, Ui.CINZA), Ui.espaco(), Ui.bot("Usar este visual", usa, true)])
	return sala


## Carreiras começadas antes de existir temperamento e história: conta uma vez só.
static func historia(j) -> SalaPintada:
	var m: Mundo = j.m
	var d: Dictionary = m.fundador.duplicate(true)
	d.idade = m.ano() - int(d.nasc)
	d.merge({"tracos": [], "capitulos": {}, "dupla": {"nome": "", "oficio": "direcao", "sexo": "F"}})
	var sala := SalaPintada.abrir(j, "espelho")
	var conta := func():
		if d.tracos.is_empty() and d.capitulos.values().all(func(x): return str(x) == ""):
			j.avisar("Escolha pelo menos um traço ou um capítulo.")
			return
		Vivencia.conta(m, d)
		Sons.toque("entra")
		m.salvar()
		j._fecha_camada()
		j.atualizar()
		j.avisar("Sua história está no álbum.")
	if Ui.cel:
		var x := em_pe(d, m.ano(), {"aba_pessoa": "historia"}, ["historia", "jeito"])
		sala.em_pe("Sua história", "Dá para contar uma vez. Cada escolha pesa na carreira.", Ui.painel(x[1], 12), [Ui.bot("É a minha história", conta, true)], Ui.coluna([Ui.margem(x[0], Cel.MARGEM, 0, Cel.MARGEM, 0), x[1].fichas], 8))
		return sala
	var ed := arruma(sala.poe, d, m.ano(), {"aba_pessoa": "historia"}, ["historia", "jeito"])
	sala.painel(Ui.painel(ed, 18, Ui.PAINEL), 748, 22, -20, -84)
	sala.tecla = func(e): return tecla(ed, e)
	sala.pe([Ui.bot("Agora não", j._fecha_camada), Ui.rot("Dá para contar uma vez. Daqui em diante, cada escolha pesa na carreira.", 14, Ui.CINZA), Ui.espaco(), Ui.bot("É a minha história", conta, true)])
	return sala
