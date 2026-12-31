class_name PrimeiraPagina
extends PanelContainer
## O jornal do dia em que o estúdio abre: tudo o que foi decidido na criação, contado em manchete, foto, números e classificados.

const TINTA := Color("241d17")
const APAGADA := Color("5d5142")
const MANCHETE := {"sala": "Numa sala alugada, nasce %s", "independente": "%s abre com um palco e muita vontade", "medio": "%s abre as portas com dois palcos", "gigante": "Nasce uma gigante: %s"}

var opt := {}
var criacao := {}
var onde := {}
var ideia := false          ## "O Último Rolo": a casa já abre com uma ideia no caderno
var _aux := Mundo.new()


static func nova(opt_: Dictionary, criacao_: Dictionary, onde_: Dictionary, ideia_ := false) -> PrimeiraPagina:
	var p := PrimeiraPagina.new()
	p.opt = opt_
	p.criacao = criacao_
	p.onde = onde_
	p.ideia = ideia_
	return p


func _txt(t: String, tam: int, cor := TINTA, fonte := "PlayfairDisplay", quebra := true) -> Label:
	var l := Ui.rot(t, tam, cor, false, quebra)
	l.add_theme_font_override("font", Ui.fonte_peso(700) if fonte == "forte" else load("res://assets/fontes/%s.ttf" % fonte))
	l.add_theme_constant_override("line_spacing", -4)   # a letra de jornal já traz entrelinha de sobra
	return Ui.fixa(l, cor)


func _fio(alt := 1.0, a := 1.0) -> ColorRect:
	var c := ColorRect.new()
	c.color = Color(TINTA, a)
	c.custom_minimum_size.y = alt
	c.mouse_filter = MOUSE_FILTER_IGNORE
	return c


func _secao(t: String) -> Control:
	var l := _txt(t.to_upper(), 12, Color("f1e8d3"), "forte", false)
	var p := PanelContainer.new()
	var s := Ui.caixa(TINTA, 0)
	s.content_margin_left = 6; s.content_margin_right = 6; s.content_margin_top = 0; s.content_margin_bottom = 1
	p.add_theme_stylebox_override("panel", s)
	p.add_child(l)
	p.size_flags_horizontal = SIZE_SHRINK_BEGIN
	return p


static func _baixa(t: String) -> String:
	return t.left(1).to_lower() + t.substr(1)


func _ready() -> void:
	var s := Ui.caixa(Color("eee4cc"), 1, 0)
	s.shadow_color = Color(0, 0, 0, 0.5)
	s.shadow_size = 12
	s.shadow_offset = Vector2(3, 7)
	s.content_margin_left = 18; s.content_margin_right = 18; s.content_margin_top = 12; s.content_margin_bottom = 12
	add_theme_stylebox_override("panel", s)
	mouse_filter = MOUSE_FILTER_IGNORE
	var ano := int(onde.ano)
	var t := Jornal.titulo(ano)
	var impresso: bool = t.modo in ["papel", "cor"]
	var fonte: String = t.fonte if impresso else "DMSerifDisplay"
	var nome: String = t.nome if impresso else "Correio das Salas"
	var quem: String = opt.artistico.strip_edges() if opt.artistico.strip_edges() else opt.civil
	var o: Dictionary = opt.duplicate()
	o.sala = criacao.porte == "sala"
	var p := Fundador.plano("independente" if o.sala else criacao.porte, ano, onde.iso, o)
	var c := Ui.coluna([], 6)
	c.add_child(Ui.linha([_txt("Ano %d" % maxi(1, ano - 1918), 12, APAGADA, "PlayfairDisplay", false), Ui.espaco(), _txt(t.preco if impresso and t.preco else "Edição impressa", 12, APAGADA, "PlayfairDisplay", false)]))
	var tam := 50
	var f: Font = load("res://assets/fontes/%s.ttf" % fonte)
	while tam > 24 and f.get_string_size(Fala.t(nome), HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x > (330.0 if Ui.cel else 364.0): tam -= 1
	var cab := _txt(nome, tam, TINTA, fonte, false)
	cab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c.add_child(cab)
	c.add_child(_fio(2.0))
	c.add_child(Ui.linha([_txt(MesaViagem._nome(onde.cidade), 12, TINTA, "PlayfairDisplay", false), Ui.espaco(), _txt("1 de janeiro de %d" % ano, 12, TINTA, "PlayfairDisplay", false)]))
	c.add_child(_fio(1.0, 0.7))
	var m: String = "O Último Rolo ganha uma casa: %s" % criacao.estudio if ideia else MANCHETE[criacao.porte] % criacao.estudio
	var man := _txt(m, 29 if m.length() < 44 else (25 if m.length() < 58 else 21), TINTA, "AbrilFatface")
	man.add_theme_constant_override("line_spacing", -8)
	c.add_child(man)
	var fina := "%s promete decidir tudo sem pedir licença a ninguém." % quem
	if p.credito: fina = "O banco pôs %s no caixa e já marcou 104 vencimentos." % _aux.dinheiro(p.credito)
	elif p.socio: fina = "Um sócio pôs %s no caixa e quer opinar nos orçamentos altos." % _aux.dinheiro(p.socio)
	c.add_child(_txt(fina, 15, APAGADA))
	c.add_child(Ui.linha([_foto(quem), Ui.cresce(_ficha())], 12))
	c.add_child(_fio(1.0, 0.7))
	var numeros := Ui.coluna([_secao("Os números")], 3)
	var regras: Dictionary = opt.get("regras", {})
	for x in [["Caixa", _aux.dinheiro(p.total * float(regras.get("caixa", 100)) / 100.0 * (1.12 if "antena" in regras.get("herancas", []) else 1.0))], ["Aluguel, semana", _aux.dinheiro(p.aluguel)], ["Votos da casa", "%d%%" % p.votos], ["Fôlego", "%d semanas" % floori(p.total / p.base)]]:
		numeros.add_child(Ui.linha([Ui.cresce(_txt(x[0], 13, APAGADA, "PlayfairDisplay", false)), _txt(x[1], 13, TINTA, "forte", false)], 3))
	var selo: Dictionary = Selo.MANIFESTOS.get(opt.get("selo", ""), {})
	var promessa := Ui.coluna([_secao("A promessa"), _txt("“%s”" % opt.editorial.strip_edges() if opt.editorial.strip_edges() else "A casa ainda não disse que filmes pretende fazer.", 14 if opt.editorial.length() < 90 else 13)], 3)
	if selo: promessa.add_child(_txt("%s. %s" % [selo.nome, selo.lema] if opt.editorial.length() < 90 else "Selo: %s." % selo.nome, 13, APAGADA))
	var v := _fio(0.0, 0.4)
	v.custom_minimum_size.x = 1
	c.add_child(Ui.linha([Ui.cresce(numeros), v, Ui.cresce(promessa)], 11))
	c.add_child(_fio(1.0, 0.7))
	c.add_child(_secao("Classificados"))
	c.add_child(_txt("Precisa-se de direção de produção. %s Entrevistar não custa nada." % ("Três finalistas e uma ideia no caderno já esperam na recepção." if ideia else "Três finalistas já esperam na recepção."), 13))
	c.add_child(Ui.enche(Control.new()))
	c.add_child(_fio(1.0, 0.4))
	var pe := _txt("Bastidores: %s.  Agenda: %s.  A carreira não tem data para acabar." % [Bastidores.NIVEIS[mini(criacao.bastidor, Bastidores.niveis().size() - 1)][0].to_lower(), "a história do cinema pode mudar" if opt.historia_alternativa else "a história do cinema segue os marcos"], 11, APAGADA)
	c.add_child(pe)
	if regras: c.add_child(_txt("Regras da casa: %s." % Regras.resumo(regras), 11, APAGADA))
	add_child(c)


## Foto de quem fundou: retícula em preto e branco até os anos 60, em cor depois.
func _foto(quem: String) -> Control:
	var t := TextureRect.new()
	t.texture = Espelho.foto(opt.ficha, int(opt.idade), opt.roupa, 300, 375)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	t.custom_minimum_size = Vector2(150, 176)
	t.mouse_filter = MOUSE_FILTER_IGNORE
	if onde.ano < 1965:
		var mt := ShaderMaterial.new()
		mt.shader = Shader.new()
		mt.shader.code = load("res://scripts/ui/tela_jornal.gd").RETICULA
		mt.set_shader_parameter("passo", 2.5)
		t.material = mt
	var leg := _txt("%s, %d anos" % [quem, int(opt.idade)], 12, APAGADA)
	leg.custom_minimum_size.x = 150
	return Ui.coluna([t, leg], 2)


## O que o repórter apurou da vida de quem assina os cheques.
func _ficha() -> Control:
	var c := Ui.coluna([], 4)
	var linhas := []
	for x in [["infancia", "Começo"], ["trabalho", "Primeiro emprego"], ["virada", "Virada"]]:
		var cap := Vivencia.capitulo(opt, x[0])
		if cap: linhas.append([x[1], _baixa(cap[0])])
	var tr: Array = opt.get("tracos", []).filter(func(k): return Vivencia.TRACOS.has(k)).map(func(k): return _baixa(Vivencia.TRACOS[k][0]))
	if tr: linhas.append(["Fama de", tr[0] if tr.size() == 1 else ", ".join(tr.slice(0, -1)) + " e " + tr[-1]])
	var meta: String = opt.get("meta", "")
	linhas.append(["Sonho", _baixa(Vivencia.AMBICOES[meta][0] if Vivencia.AMBICOES.has(meta) else opt.ambicao)])
	if linhas.size() < 3:
		linhas.push_front(["Ofício", _baixa(opt.profissao)])
		linhas.push_front(["Formação", _baixa(opt.formacao)])
	for l in linhas:
		var r := RichTextLabel.new()
		r.bbcode_enabled = true
		r.fit_content = true
		r.scroll_active = false
		r.mouse_filter = MOUSE_FILTER_IGNORE
		r.add_theme_font_override("normal_font", load("res://assets/fontes/PlayfairDisplay.ttf"))
		r.add_theme_font_override("bold_font", Ui.fonte_peso(700))
		r.add_theme_font_size_override("normal_font_size", 14)
		r.add_theme_font_size_override("bold_font_size", 12)
		r.add_theme_color_override("default_color", TINTA)
		r.add_theme_constant_override("line_separation", 0)
		r.text = "[b]%s:[/b] %s." % [l[0], l[1]]
		c.add_child(r)
	return c
