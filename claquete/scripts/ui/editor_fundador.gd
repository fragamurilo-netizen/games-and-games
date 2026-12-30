class_name EditorFundador
extends VBoxContainer
## A mesa onde a pessoa ganha rosto, passado e temperamento. Só altera o rascunho: nada aqui avança o relógio ou gasta dinheiro.
## O espelho fica de fora e escuta os sinais.

signal mudou                    ## aparência, roupa, idade ou expressão: o espelho pede outra imagem
signal olha(modo: String)       ## a aba pede o rosto, o corpo ou a foto
signal lembrou                  ## o histórico andou: desfazer e refazer mudam de estado

const MARFIM := Color("f3e5cc")
const AGUA := Color("92d7c9")
const ABAS := [["comeco", "Começo"], ["visuais", "Visuais"], ["pessoa", "Pessoa"], ["rosto", "Rosto"], ["cabelo", "Cabelo"], ["corpo", "Corpo"], ["roupa", "Roupa"], ["foto", "Foto"], ["historia", "História"], ["jeito", "Jeito"], ["talentos", "Talentos"]]
const DO_VISUAL := ["visuais", "rosto", "cabelo", "corpo", "roupa", "foto"]      ## o que dá para trocar no meio da carreira
const FORMAS := [["Contorno", {"cab_larg": "Largura do rosto", "testa_alt": "Testa", "zigoma": "Maçãs do rosto", "bochecha": "Bochechas", "mandibula": "Mandíbula", "queixo_larg": "Largura do queixo", "queixo_alt": "Altura do queixo", "furo": "Furo no queixo", "orelha": "Orelhas", "covinha": "Covinhas"}],
	["Olhos", {"olho_tam": "Tamanho", "olho_abre": "Abertura", "olho_dist": "Distância", "olho_giro": "Inclinação", "palpebra": "Pálpebra", "sob_esp": "Sobrancelha grossa", "sob_alt": "Sobrancelha alta", "sob_arco": "Arco da sobrancelha"}],
	["Nariz", {"nariz_larg": "Largura", "nariz_comp": "Comprimento", "nariz_ponte": "Ponte", "nariz_ponta": "Ponta", "nariz_arreb": "Arrebitado"}],
	["Boca", {"boca_larg": "Largura", "boca_alt": "Altura", "labio_sup": "Lábio de cima", "labio_inf": "Lábio de baixo", "labio_arco": "Arco do lábio"}]]
const DE_ZERO := ["furo", "covinha"]       ## medidas que começam em zero e só crescem
const DICAS := {"leitura": "Avalia melhor os textos.", "criatividade": "Inventa e interpreta melhor.", "direcao": "Mais visão e técnica no set.", "negociacao": "Reduz os cachês pedidos.",
	"financas": "Barateia a formação.", "lideranca": "Mais carisma e equipe pronta.", "descoberta": "Erra menos ao ver talentos.", "marketing": "Prevê o apelo popular."}
const NOMES_CABELO := {"raspado": "Raspado", "militar": "Militar", "social": "Social", "lado": "Risca ao lado", "lambido": "Brilhantina", "tras": "Para trás", "topete": "Topete", "pompadour": "Pompadour", "espetado": "Espetado",
	"cesar": "César", "franja_k": "Franja lisa", "cortina_k": "Cortina", "tigela": "Tigela", "moicano": "Moicano", "mullet": "Mullet", "cacheado_curto": "Cachos baixos", "crespo_curto": "Crespo curto", "black": "Black power",
	"black_medio": "Black médio", "nago": "Tranças nagô", "dreads": "Dreads", "medio_m": "Até o queixo", "longo_m": "Comprido solto", "coque_m": "Coque samurai", "calvo": "Calvície", "melindrosa": "Melindrosa",
	"ondas_20": "Ondas marcadas", "diva_40": "Diva dos 40", "ondas_50": "Curto ondulado", "repartido": "Repartido no meio", "rolinhos": "Rolinhos", "capacete_60": "Capacete", "longo_70": "Liso dos 70", "farrah": "Escovado", "permanente": "Permanente", "longo_liso": "Longo liso",
	"longo_lado": "Longo de lado", "longo_ondas": "Longo ondulado", "longo_cachos": "Longo cacheado", "hime": "Corte reto", "franja_veu": "Franja véu", "medio": "Médio", "chanel": "Chanel", "chanel_franja": "Chanel e franja",
	"pixie": "Pixie", "cachos_curtos": "Cachos curtos", "rabo": "Rabo de cavalo", "coque": "Coque", "coque_alto": "Coque alto", "trancas": "Tranças", "box": "Box braids", "crespo_medio": "Crespo médio"}
const REGIOES := {"": "Qualquer lugar", "norte_europa": "Norte da Europa", "sul_europa": "Sul da Europa", "leste_asia": "Leste da Ásia", "sudeste_asia": "Sudeste da Ásia", "sul_asia": "Sul da Ásia",
	"oriente_medio": "Oriente Médio", "africa": "África", "america_latina": "América Latina", "america_norte": "América do Norte"}
const PORTES := [["Miúdo", -12, 20.0, 0.1], ["Esguio", 4, 18.8, 0.1], ["Médio", 0, 23.0, 0.25], ["Atlético", 3, 23.6, 0.75], ["Forte", 5, 28.0, 0.9], ["Cheio", 0, 31.0, 0.15], ["Largo", -2, 36.0, 0.2], ["Alto", 16, 22.6, 0.3]]
const EXPRESSOES := {"charme": "Charme", "sorriso": "Sorriso", "riso": "Riso solto", "neutro": "Sereno", "serio": "Sério", "determinado": "Decidido", "surpresa": "Surpresa", "tristeza": "Melancolia", "furia": "Bravura", "sono": "Sono"}
const CENAS := {"retrato": "Clássica", "estudio": "Macia", "drama": "De lado", "noite": "Noite azul", "quente": "Fim de tarde", "terror": "De baixo"}
const POSES := {"uma_mao": "Mão na cintura", "parado": "De frente", "relaxado": "Natural", "cintura": "Mãos na cintura", "cruzados": "Braços cruzados", "heroi": "Imponente", "queixo": "Pensando", "aponta": "Dirigindo", "aceno": "Aceno",
	"trofeu": "Com o prêmio", "vitoria": "Vitória", "mostra": "Apresentando", "abraco": "Abraço", "danca": "Dançando", "guarda": "Em guarda"}
const CORES_CABELO := ["1c1716", "33231b", "50352a", "7d5839", "a07c4c", "cda766", "e7cf9c", "efe6d2", "6f2f1b", "9d4420", "c9713a", "8f8c89", "2f5fb3", "d9709a", "3b8a63", "6b4a9e", "b3202c"]
const CORES_OLHO := ["20130d", "3b2314", "633f20", "94652b", "5f7f4c", "4c7fa8", "86b1c9", "7f8f98", "6b4a9e", "3aa08a"]
const CORES_BOCA := ["a8323c", "b3202c", "7a1f33", "c96a6a", "b5655a", "d9709a", "6b2a4a", "3a2230", "8a4a32"]
const CORES_PANO := ["1d1d21", "f2efe8", "8a2f3a", "24405c", "2f6b55", "c9a44c", "7a5230", "d9bf8a", "6b4a72", "3aa0a0", "d2683a", "7d8894"]
const CORES_TRACO := ["15100f", "4a2c22", "24405c", "2f6b55", "6b4a72", "b3202c", "f2efe8", "c9a44c"]
const CORES_LENTE := ["c8742c", "3a6f9a", "7a4a8a", "3f8a5a", "c04a5a", "d9b84a"]
const CORES_PEDRA := ["2f7fa6", "a3243b", "2f8a5a", "7a4aa0", "e0a83c", "e8eef2"]
## Maquiagens prontas: [nome, medidas e cores]
const MAQUIAGENS := [["Rosto lavado", {}], ["Reunião", {"batom": 0.35, "batom_cor": "b5655a", "blush": 0.35, "iluminador": 0.3}], ["Vermelho", {"batom": 1.0, "batom_cor": "b3202c", "delineado": 0.35}],
	["Cinema mudo", {"batom": 0.95, "batom_cor": "3a2230", "sombra": 0.95, "sombra_cor": "15100f", "delineado": 0.7}], ["Dourado", {"batom": 0.6, "batom_cor": "8a4a32", "sombra": 0.8, "sombra_cor": "c9a44c", "delineado": 0.6, "blush": 0.4, "iluminador": 0.9}],
	["Discoteca", {"batom": 0.8, "batom_cor": "d9709a", "sombra": 1.0, "sombra_cor": "6b4a72", "blush": 0.8, "blush_cor": "d9709a", "iluminador": 0.7}], ["Azul elétrico", {"batom": 0.4, "batom_cor": "c96a6a", "sombra": 1.0, "sombra_cor": "24405c", "delineado": 0.9}],
	["Porão punk", {"batom": 0.9, "batom_cor": "6b2a4a", "sombra": 0.7, "sombra_cor": "b3202c", "delineado": 1.0}]]
const DA_MAQUIAGEM := {"batom": 0.0, "sombra": 0.0, "delineado": 0.0, "blush": 0.0, "iluminador": 0.0}
const CORES_CARTA := {"cineclube": "7a2438", "set": "8a5a1c", "palco": "6a2a78", "caderno": "2f5a4a", "contas": "33415e", "agenda": "8a3a22", "aposta": "9a2320", "mala": "1f5a78"}
var d := {}
var ano := 2027
var est := {}
var so := []                    ## abas à vista; vazio mostra todas
var fichas: Control             ## no celular, onde as abas ficam paradas enquanto o resto rola
var _na_aba := ""
var _rola: ScrollContainer
var _pedido := false


static func novo(dados: Dictionary, a: int, estado: Dictionary, abas := []) -> EditorFundador:
	var x := EditorFundador.new()
	x.d = dados
	x.ano = a
	x.est = estado
	if not estado.has("visto"): estado.merge({"visto": Visual.de(dados), "antes": [], "depois": [], "quando": 0}, true)
	x.so = abas if abas else ABAS.map(func(q): return q[0]).filter(func(k): return k != "visuais")
	return x


## Espelho e mesa lado a lado, para usar fora do camarim da criação.
static func com_espelho(dados: Dictionary, a: int, estado: Dictionary, abas := []) -> Control:
	var e := novo(dados, a, estado, abas)
	var q := Espelho.novo(dados, a)
	e.mudou.connect(q.mostra)
	e.olha.connect(func(x): q.modo = x; q.mostra())
	var moldura := PanelContainer.new()
	var s := Ui.caixa(Color("2a1016"), 10, 8, Color("c99a5c"))
	s.set_border_width_all(5)
	moldura.add_theme_stylebox_override("panel", s)
	moldura.add_child(q)
	return Ui.linha([Ui.enche(moldura, 0.72), Ui.enche(Ui.painel(e, 18), 1.2)], 18)


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	size_flags_vertical = SIZE_EXPAND_FILL
	size_flags_horizontal = SIZE_EXPAND_FILL
	_monta()


func _aba() -> String:
	var a: String = est.get("aba_pessoa", so[0])
	return a if a in so else so[0]


func _monta() -> void:
	if is_instance_valid(_rola): est["rolou_" + str(_rola.name)] = _rola.scroll_vertical
	Ui.limpar(self)
	var aba := _aba()
	var guias := Ui.guias(ABAS.filter(func(x): return x[0] in so), aba, func(k):
		est.aba_pessoa = k
		Sons.toque("passa")
		_monta())
	for b in guias.get_children(): b.add_theme_font_size_override("font_size", 15)
	if fichas:
		Ui.limpar(fichas)
		fichas.add_child(guias)
	else: add_child(guias)
	var c: Control = call("_" + aba)
	var fixo: Control = c.get_meta("fixo") if c.has_meta("fixo") else null
	if Ui.cel:
		if fixo: add_child(fixo)
		add_child(Ui.cresce(c))
		if c.has_meta("pe"): add_child(c.get_meta("pe"))
		var chave := aba + str(est.get("sub_" + aba, ""))
		if chave != _na_aba: Cel.ao_topo(self)
		_na_aba = chave
		olha.emit.call_deferred(_vista(aba))
		return
	if fixo: add_child(fixo)
	_rola = Ui.rola(c)
	_rola.name = aba + str(est.get("sub_" + aba, ""))
	_rola.follow_focus = true
	add_child(_rola)
	if c.has_meta("pe"): add_child(c.get_meta("pe"))
	_rola.set_deferred("scroll_vertical", int(est.get("rolou_" + str(_rola.name), 0)))
	olha.emit.call_deferred(_vista(aba))


## O que o espelho mostra em cada aba.
func _vista(aba: String) -> String:
	if aba == "corpo" or (aba == "roupa" and est.get("sub_roupa", "roupa") in ["roupa", "cores"]): return "corpo"
	return "foto" if aba in ["foto", "visuais"] or (aba == "comeco" and est.get("sub_comeco", "tipos") != "tipos") else "rosto"


## Muda a aparência sem refazer a página: o controle arrastado continua na mão.
func _mexeu() -> void:
	if _pedido: return
	_pedido = true
	(func():
		_pedido = false
		_lembra()
		mudou.emit()).call_deferred()


func _escolheu(fn: Callable) -> void:
	fn.call()
	Sons.toque("escolhe")
	_mexeu()
	_monta()


# ---------------------------------------------------------------- desfazer e refazer

## Cada parada de mão vira um passo: arrastar um controle conta como uma mudança só.
func _lembra() -> void:
	var agora := Visual.de(d)
	if hash(agora) == hash(est.visto): return
	var t := Time.get_ticks_msec()
	if t - int(est.quando) > 700: est.antes.append(est.visto)
	if est.antes.size() > 60: est.antes.pop_front()
	est.depois.clear()
	est.quando = t
	est.visto = agora
	lembrou.emit()


func pode(para: int) -> bool:
	return not (est.antes if para < 0 else est.depois).is_empty()


func volta(para: int) -> void:
	if not pode(para): return
	(est.depois if para < 0 else est.antes).append(est.visto)
	est.visto = (est.antes if para < 0 else est.depois).pop_back()
	est.quando = 0
	veste(est.visto)
	lembrou.emit()


func veste(v: Dictionary) -> void:
	_escolheu(func():
		d.ficha = v.ficha.duplicate(true)
		d.roupa = v.roupa)


func _subguias(aba: String, itens: Array, padrao: String) -> Control:
	var atual: String = est.get("sub_" + aba, padrao)
	var ks := itens.map(func(x): return x[0])
	return Ui.escolha(itens.map(func(x): return x[1]), ks.find(atual), func(i):
		est["sub_" + aba] = ks[i]
		Sons.toque("passa")
		_monta(), 14)


func _idade() -> int:
	return clampi(int(d.idade), 18, 95)


func _ficha(mais := {}) -> Dictionary:
	var f: Dictionary = d.ficha.duplicate(true)
	f.merge(mais, true)
	return f


# ---------------------------------------------------------------- peças

static func campo(dados: Dictionary, k: String, limite := 64, ao_mudar := Callable(), dica := "") -> LineEdit:
	var t := LineEdit.new()
	t.text = dados.get(k, "")
	t.placeholder_text = dica
	t.max_length = limite
	t.clear_button_enabled = true
	t.text_changed.connect(func(n):
		dados[k] = n
		if ao_mudar.is_valid(): ao_mudar.call())
	return t


static func item(nome: String, c: Control) -> VBoxContainer:
	return Ui.cresce(Ui.coluna([Ui.rot(nome, 14, Ui.CINZA, true), c], 5))


static func opcao(dados: Dictionary, k: String, codigos: Array, textos: Array, depois := Callable()) -> OptionButton:
	var o := Ui.opcoes(textos, codigos.find(dados[k]), func(i):
		dados[k] = codigos[i]
		if depois.is_valid(): depois.call())
	o.fit_to_longest_item = false
	o.clip_text = true
	o.custom_minimum_size.x = 112
	return Ui.cresce(o)


static func roupas_de(ano_: int) -> Array:
	var roupas := ["terno", "terno_cinza", "terno_risca", "colete", "camisa", "smoking", "vestido", "gala", "sobretudo", "hanbok", "sari", "quimono"]
	if ano_ < 1940: roupas += ["melindrosa", "epoca_m", "epoca_f"]
	if ano_ >= 1940: roupas += ["blazer", "xadrez", "vestido_flor", "couro"]
	if ano_ >= 1960: roupas += ["executiva", "polo", "camiseta", "moletom"]
	return Moda.disponiveis(ano_) + roupas


## Retrato e corpo da mesma ficha, para a pasta da carreira.
static func estudo(dados: Dictionary, idade: int) -> Control:
	var x: Dictionary = dados.duplicate()
	x.idade = idade
	var q := Espelho.novo(x, 0)
	q.modo = "foto"
	q.custom_minimum_size = Vector2(260, 245)
	return q


## Miniatura desenhada pelo motor com a cara de quem está sendo criado.
func _amostra(tex: Texture2D, tam: Vector2, txt: String, sim: bool, acao: Callable, fundo := Color("4a2430")) -> Control:
	if Ui.cel and tam.x > 106.0 and tam.x < 135.0: tam *= 106.0 / tam.x   # três por fileira
	var q := PanelContainer.new()
	q.add_theme_stylebox_override("panel", Ui.caixa(fundo, 4, 0))
	q.custom_minimum_size = tam
	q.clip_contents = true
	var t := TextureRect.new()
	t.texture = tex
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	q.add_child(t)
	var v := Ui.coluna([q], 3)
	if txt:
		var l := Ui.ao_lado(Ui.corta(Ui.rot(txt, 12, Ui.TINTA if sim else Ui.CINZA, sim)), HORIZONTAL_ALIGNMENT_CENTER)
		l.custom_minimum_size.x = tam.x
		v.add_child(l)
	var p := Ui.clicavel(v, acao, sim, 4)
	p.tooltip_text = txt
	return p


## Amostras redondas: [[valor, cor, dica], …]. Com "livre", a última abre todas as cores.
func _amostras(lista: Array, atual: Variant, acao: Callable, livre := Color.TRANSPARENT) -> HFlowContainer:
	var f := Ui.fluxo([], 6)
	for x in lista:
		var b := Button.new()
		b.flat = true
		b.custom_minimum_size = Vector2(32, 32)
		b.tooltip_text = x[2]
		b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		var cor: Color = x[1]
		var sim: bool = is_same(x[0], atual) or str(x[0]) == str(atual)
		b.draw.connect(func():
			var m := b.size * 0.5
			if sim: b.draw_arc(m, 15.0, 0, TAU, 40, Ui.AMARELO, 2.5, true)
			b.draw_circle(m, 11.5, Color(0, 0, 0, 0.4))
			if cor.a < 0.1:   # sem cor escolhida: a de fábrica
				b.draw_circle(m, 10.5, Color(1, 1, 1, 0.16))
				b.draw_line(m + Vector2(-6, 6), m + Vector2(6, -6), Ui.TINTA, 2.0, true)
			else:
				b.draw_circle(m, 10.5, cor)
				b.draw_circle(m + Vector2(-3, -4), 3.0, Color(1, 1, 1, 0.25))
			if b.is_hovered() and not sim: b.draw_arc(m, 14.0, 0, TAU, 40, Color(1, 1, 1, 0.55), 1.5, true))
		b.pressed.connect(func(): acao.call(x[0]))
		f.add_child(b)
	if livre.a > 0.0: f.add_child(_cor_livre(livre, acao))
	return f


## O arco-íris abre a roda de cores inteira.
func _cor_livre(cor: Color, acao: Callable) -> Button:
	var b := Button.new()
	b.flat = true
	b.custom_minimum_size = Vector2(32, 32)
	b.tooltip_text = "Qualquer outra cor"
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	b.draw.connect(func():
		var m := b.size * 0.5
		for i in 24: b.draw_arc(m, 10.0, TAU * i / 24.0, TAU * (i + 1.3) / 24.0, 4, Color.from_hsv(i / 24.0, 0.75, 0.95), 5.0, true)
		b.draw_circle(m, 6.0, cor)
		if b.is_hovered(): b.draw_arc(m, 14.5, 0, TAU, 40, Color(1, 1, 1, 0.55), 1.5, true))
	b.pressed.connect(func():
		var pop := PopupPanel.new()
		var roda := ColorPicker.new()
		roda.color = cor
		roda.edit_alpha = false
		roda.picker_shape = ColorPicker.SHAPE_HSV_WHEEL
		for k in ["sampler_visible", "color_modes_visible", "presets_visible"]: roda.set(k, false)
		roda.color_changed.connect(func(c):
			acao.call(c.to_html(false), false)
			_mexeu())
		pop.add_child(roda)
		pop.popup_hide.connect(func():
			pop.queue_free()
			_monta())
		add_child(pop)
		pop.popup(Rect2i(Vector2i(b.get_screen_position()) + Vector2i(-120, 40), Vector2i(300, 380))))
	return b


## Uma cor da ficha: amostras, cor livre e, quando faz sentido, a de fábrica.
func _cor(k: String, cores: Array, padrao: String, vazio := "") -> Control:
	var v: String = str(d.ficha.get(k, ""))
	var usa := Color(Fisico.CABELO.get(v, Fisico.OLHOS.get(v, v))) if v else Color(padrao)
	var atual := ""
	if v or not vazio:
		for c in cores: if usa.is_equal_approx(Color(c)): atual = c
		if not atual: atual = "livre"
	var lista := cores.map(func(c): return [c, Color(c), "#" + c])
	if vazio: lista.push_front(["", Color.TRANSPARENT, vazio])
	return _amostras(lista, atual, func(c, refaz := true):
		if refaz: _escolheu(func(): d.ficha[k] = c)
		else: d.ficha[k] = c, usa)


## Uma parede de miniaturas, cada uma com a pessoa já usando a peça.
func _galeria(k: String, itens: Dictionary, corte := "cara", colunas := 6, tam := Vector2(114, 130), expr := "") -> GridContainer:
	var g := Ui.grade(colunas, [], 6)
	for x in itens:
		var sim: bool = str(d.ficha.get(k, "")) == str(x) or (not d.ficha.has(k) and str(x) in ["", "0"])
		g.add_child(_amostra(Espelho.rosto(_ficha({k: x}), _idade(), d.roupa, expr, int(tam.x * 1.75), int(tam.y * 1.75), corte), tam, itens[x], sim, func(): _escolheu(func(): d.ficha[k] = x)))
	return g


func _regua(k: String, txt: String, minimo := -1.0, maximo := 1.0, passo := 0.05, unidade := "") -> Control:
	if not d.ficha.has(k): d.ficha[k] = 0.0
	if k in DE_ZERO: minimo = 0.0
	var escreve := func(x: float) -> String: return ("%d%s" % [int(x), unidade]) if passo >= 1 else "%d" % roundi(100.0 * (x - minimo) / (maximo - minimo))
	var valor := Ui.larg(Ui.ao_lado(Ui.rot(escreve.call(d.ficha[k]), 13, Ui.CINZA)), 46) as Label
	var s := Ui.desliza(d.ficha[k], minimo, maximo, passo, func(x):
		d.ficha[k] = x
		valor.text = escreve.call(x)
		_mexeu())
	return Ui.cresce(Ui.linha([Ui.larg(Ui.corta(Ui.rot(txt, 14, Ui.TINTA)), 128), s, valor], 8))


## Cartão grande de escolha: ilustração ou ícone, título, frase e o que muda no jogo em etiquetas.
func _cartao(icone: String, titulo: String, frase: String, lista: Array, sim: bool, acao: Callable, alto := 0.0, foto := "", alto_foto := 100.0) -> Control:
	var v := Ui.coluna([], 5)
	if foto: v.add_child(Gravura.nova(foto, alto_foto))
	var t := Ui.cresce(Ui.rot(titulo, 16, Ui.TINTA, true, true))
	v.add_child(t if foto else Ui.linha([Icone.no(icone, 20, Ui.sobre_painel(Ui.destaque) if sim else Ui.CINZA), t], 7))
	v.add_child(Ui.enche(Ui.rot(frase, 13, Ui.CINZA, false, true)))
	if lista: v.add_child(Ui.efeitos(lista))
	var p := Ui.clicavel(v, acao, sim, 8, Color(Ui.PAINEL2, 0.85))
	if lista: p.tooltip_text = "\n".join(lista.map(func(x): return x[2] if x.size() > 2 else x[0]))
	if alto > 0.0 and not Ui.cel: p.custom_minimum_size.y = alto
	return Ui.cresce(p)


# ---------------------------------------------------------------- começo: pontos de partida

func _comeco() -> Control:
	var sub := _subguias("comeco", [["tipos", "Quem é você?"], ["visuais", "Prontos" if Ui.cel else "Visuais prontos"], ["guardados", "Meus" if Ui.cel else "Meus visuais"]], "tipos")
	match est.get("sub_comeco", "tipos"):
		"visuais":
			var v := _prontos()
			v.set_meta("fixo", sub)
			return v
		"guardados":
			var v := _guardados()
			v.set_meta("fixo", sub)
			return v
	var g := Ui.grade(2 if Ui.cel else 4, [], 10)
	if Ui.cel: Ui.como_esta(g)
	for k in Vivencia.ARQUETIPOS:
		var A: Array = Vivencia.ARQUETIPOS[k]
		var sim: bool = d.get("arquetipo", "") == k
		var foto := PanelContainer.new()
		foto.add_theme_stylebox_override("panel", Ui.caixa(Color(CORES_CARTA[k]), 4, 0))
		foto.custom_minimum_size.y = 140
		foto.clip_contents = true
		var t := TextureRect.new()
		t.texture = Espelho.rosto(_ficha(), _idade(), Vivencia.roupa_de(A[9], ano), A[8], 330, 292, "peito")
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		foto.add_child(t)
		var tr := Ui.rot(" e ".join(A[3].map(func(x): return Vivencia.TRACOS[x][0].to_lower() if x != A[3][0] else Vivencia.TRACOS[x][0])), 12, Ui.sobre_painel(Ui.destaque), true, true)
		var v := Ui.coluna([foto, Ui.rot(A[0], 17, Ui.TINTA, true, true), Ui.enche(Ui.rot(A[1], 13, Ui.CINZA, false, true)), tr], 4)
		var p := Ui.clicavel(v, func(): _escolheu(func():
			est.manual = false
			Vivencia.veste(d, k, ano)), sim, 8, Color(Ui.PAINEL2, 0.85))
		p.custom_minimum_size.y = 262
		g.add_child(Ui.cresce(p))
	g.set_meta("fixo", Ui.coluna([sub, Ui.rot("Um clique muda a roupa, o passado, o temperamento e a ambição. O rosto e o nome continuam os seus.", 14, Ui.CINZA, false, true)], 8))
	return g


# ---------------------------------------------------------------- visuais prontos e guardados

func _visuais() -> Control:
	var sub := _subguias("visuais", [["prontos", "Visuais prontos"], ["guardados", "Meus visuais"]], "prontos")
	var v := _guardados() if est.get("sub_visuais", "prontos") == "guardados" else _prontos()
	v.set_meta("fixo", sub)
	return v


func _foto_de(visual: Dictionary, nome: String, sim: bool, acao: Callable) -> Control:
	return _amostra(Espelho.foto(visual.ficha, _idade(), visual.roupa, 260, 325), Vector2(166, 207), nome, sim, acao)


func _prontos() -> Control:
	var g := Ui.grade(4, [], 9)
	for x in Visual.modelos(ano):
		var v := Visual.modelo(d, x, ano)
		g.add_child(Ui.cresce(_foto_de(v, x[0], d.roupa == v.roupa and hash(d.ficha.get("retrato", {})) == hash(v.ficha.retrato), veste.bind(v))))
	return Ui.coluna([Ui.rot("Roupa, acessórios, luz e pose de uma vez. O rosto e o corpo continuam os seus, e o Desfazer volta atrás.", 14, Ui.CINZA, false, true), g], 10)


func _guardados() -> Control:
	var meus := Visual.guardados()
	var guarda := Ui.bot_ic("mais", func():
		var n := 1
		while meus.any(func(m): return m.nome == "Visual %d" % n): n += 1
		est.recado = Visual.guarda("Visual %d" % n, d)
		Sons.toque("nega" if est.recado else "escolhe")
		_monta(), "Fica guardado no computador e serve em qualquer carreira", 17, "Guardar o visual do espelho")
	guarda.disabled = meus.size() >= Visual.LUGARES
	var falha: String = est.get("recado", "")
	var v := Ui.coluna([Ui.linha([guarda, Ui.cresce(Ui.rot(falha if falha else "%d de %d lugares usados. Servem em todas as carreiras." % [meus.size(), Visual.LUGARES], 14, Ui.sobre_painel(Ui.RUIM) if falha else Ui.CINZA, false, true))], 12)], 12)
	est.recado = ""
	var g := Ui.grade(4, [], 9)
	for x in meus:
		var roupa: String = x.roupa if x.roupa in roupas_de(ano) else Visual.roupa_no_ano("camisa", ano)
		g.add_child(Ui.cresce(Ui.coluna([_foto_de({"ficha": x.ficha, "roupa": roupa}, x.nome, false, veste.bind({"ficha": x.ficha, "roupa": roupa})), Ui.bot("Apagar", func():
			est.recado = Visual.apaga(x.nome)
			_monta())], 4)))
	for i in maxi(0, 4 - meus.size()):
		var vaga := PanelContainer.new()
		vaga.add_theme_stylebox_override("panel", Ui.caixa(Color(Ui.PAINEL2, 0.5), 6, 10, Color(Ui.CINZA, 0.25)))
		vaga.custom_minimum_size = Vector2(166, 236)
		vaga.add_child(Ui.ao_lado(Ui.rot("Lugar vazio", 14, Ui.CINZA), HORIZONTAL_ALIGNMENT_CENTER))
		g.add_child(Ui.cresce(vaga))
	v.add_child(g)
	return v


# ---------------------------------------------------------------- pessoa

func _pessoa() -> Control:
	var idade := Ui.rot("%d anos" % d.idade, 26, Ui.TINTA, true)
	var regua := Ui.desliza(d.idade, 18, 90, 1, func(x):
		d.idade = int(x)
		idade.text = "%d anos" % x
		_mexeu())
	var dado := Ui.bot_ic("dado", func():
		var rng := Sorteio.novo_dado()
		d.civil = Nomes.pessoa(rng, d.nacionalidade, "F" if d.ficha.fem > 0.5 else "M", ano - int(d.idade))
		d.artistico = d.civil
		_escolheu(func(): pass), "Outro nome, do país e da época", 17)
	dado.size_flags_vertical = SIZE_SHRINK_END
	var pron := Ui.linha([], 6)
	for p in ["ela/dela", "ele/dele", "elu/delu"]:
		var b := Ui.bot(p, func(): _escolheu(func(): d.pronomes = p))
		Ui.marca(b, d.pronomes == p)
		pron.add_child(b)
	var origens_pais := Banco.paises.keys()
	origens_pais.sort_custom(func(a, b): return Banco.simples(Banco.pais(a)) < Banco.simples(Banco.pais(b)))
	var isos := Sedes.paises()
	var nomes := isos.map(func(iso): return Banco.pais(iso))
	var morar := opcao(d, "residencia", isos, nomes, func(): d.moradia = Sedes.inicial(d.residencia); _monta())
	var cidades := Sedes.opcoes(d.residencia)
	var locais := opcao(d, "moradia", cidades, cidades.map(Sedes.nome))
	var linguas := Banco.linguas.keys()
	linguas.sort_custom(func(a, b): return Banco.lingua(a) < Banco.lingua(b))
	var idiomas := Ui.fluxo([], 6)
	for l in d.linguas:
		var b := Ui.bot(Banco.lingua(l) + ("   ×" if d.linguas.size() > 1 else ""), func(): d.linguas.erase(l); _monta())
		b.disabled = d.linguas.size() == 1
		idiomas.add_child(b)
	idiomas.add_child(Ui.opcoes(["+ Idioma"] + linguas.map(func(l): return Banco.lingua(l)), 0, func(i):
		if i > 0 and linguas[i - 1] not in d.linguas: d.linguas.append(linguas[i - 1])
		_monta()))
	var nac := Ui.linha([Bandeira.no(d.nacionalidade, 26), opcao(d, "nacionalidade", origens_pais, origens_pais.map(func(i): return Banco.pais(i)), _monta)], 8)
	var assina := Ui.grade(3, [], 8)
	var nome: String = d.artistico.strip_edges() if d.artistico.strip_edges() else d.civil
	for k in Vivencia.ASSINATURAS:
		var sim: bool = d.get("assinatura", "fina") == k
		var papel := PanelContainer.new()
		papel.add_theme_stylebox_override("panel", Ui.caixa(Color("f5ead2"), 3, 6))
		papel.custom_minimum_size.y = 58
		papel.add_child(assinatura(nome, k, 26))
		var c := Ui.clicavel(papel, func(): _escolheu(func(): d.assinatura = k), sim, 4)
		c.tooltip_text = Vivencia.ASSINATURAS[k][1]
		assina.add_child(Ui.cresce(c))
	return Ui.coluna([
		Ui.linha([item("Nome artístico", campo(d, "artistico", 48, _mexeu, "Como sai nos créditos")), item("Nome civil", campo(d, "civil", 60, _mexeu)), dado]),
		Ui.linha([item("Idade", Ui.linha([Ui.larg(idade, 104), regua], 10)), item("Pronomes", pron)], 18),
		Ui.linha([item("Nacionalidade", nac), item("País de residência", morar), item("Onde moro", locais)]),
		item("Idiomas que falo", idiomas), Ui.separador(), item("Assinatura", assina)], 15)


## O nome escrito à mão. Vai no contrato, na pasta da carreira e nos cartões.
static func assinatura(nome: String, k: String, tam := 30, cor := Color("1d2a4a")) -> Label:
	var l := Ui.corta(Ui.ao_lado(Ui.rot(nome, tam, cor), HORIZONTAL_ALIGNMENT_CENTER))
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return Pecas.fonte(l, Vivencia.ASSINATURAS.get(k, Vivencia.ASSINATURAS.fina)[0])


# ---------------------------------------------------------------- rosto

func _novos_rostos(perto: bool) -> void:
	var rng := Sorteio.novo_dado()
	var v := [d.ficha.duplicate(true)]
	for i in 14:
		var f: Dictionary
		if perto:
			f = d.ficha.duplicate(true)
			for k in Fisico.FORMA: f[k] = clampf(float(f.get(k, 0.0)) + rng.randfn(0.0, 0.42), -1.0, 1.0)
			f.pele = clampf(f.pele + rng.randfn(0.0, 0.03), 0.0, 1.0)
		else:
			var reg: String = est.get("regiao", "")
			var op := {"ano": ano, "fem": 1.0 if d.ficha.fem > 0.5 else 0.0}
			if est.get("sexo_livre", false): op.fem = float(rng.randi() % 2)
			if reg: op.regiao = reg
			f = Fisico.sortear(rng, op)
			for k in Constituicao.MEDIDAS + ["altura", "peso", "musculo"]: f[k] = d.ficha.get(k, 0.0)
		v.append(f)
	est.rostos = v


func _rosto() -> Control:
	var modo: String = est.get("sub_rosto", "rostos")
	var sub := _subguias("rosto", [["rostos", "Escolher"], ["ajuste", "Traços"], ["pele", "Pele e olhos"], ["maquiagem", "Maquiagem"], ["marcas", "Marcas e tatuagens"]], "rostos")
	var v := Ui.coluna([], 14)
	v.set_meta("fixo", sub)
	match modo:
		"ajuste":
			for bloco in FORMAS:
				var g := Ui.grade(2, [], 8)
				g.add_theme_constant_override("h_separation", 22)
				for k in bloco[1]: g.add_child(_regua(k, bloco[1][k]))
				v.add_child(Ui.coluna([Ui.sobretitulo(bloco[0], Ui.destaque, 12), g], 6))
			return v
		"pele":
			var tons := Ui.grade(10, [], 4)
			for i in Fisico.PELE.size(): tons.add_child(Ui.cresce(_amostra(Espelho.rosto(_ficha({"pele": i / 9.0}), _idade(), d.roupa, "neutro", 140, 164, "cara"), Vector2(68, 80), "", roundi(d.ficha.pele * 9.0) == i, func(): _escolheu(func(): d.ficha.pele = i / 9.0))))
			v.add_child(item("Tom de pele", tons))
			v.add_child(_regua("pele", "Tom exato", 0.0, 1.0, 0.01))
			v.add_child(Ui.linha([_regua("subtom", "Subtom, frio a quente"), _regua("sardas", "Sardas", 0.0, 1.0)], 22))
			v.add_child(Ui.linha([_regua("pintas", "Pintas", 0, 8, 1), _regua("vitiligo", "Vitiligo", 0.0, 1.0)], 22))
			v.add_child(Ui.separador())
			v.add_child(item("Cor dos olhos", _cor("olhos", CORES_OLHO, "633f20")))
			v.add_child(item("Um olho de cada cor", _cor("olhos2", CORES_OLHO, "633f20", "Os dois iguais")))
			return v
		"maquiagem":
			var g := Ui.grade(8, [], 5)
			for x in MAQUIAGENS:
				var tudo: Dictionary = DA_MAQUIAGEM.merged(x[1], true)
				g.add_child(Ui.cresce(_amostra(Espelho.rosto(_ficha(tudo), _idade(), d.roupa, "neutro", 170, 196, "cara"), Vector2(84, 97), x[0], DA_MAQUIAGEM.keys().all(func(k): return is_equal_approx(float(d.ficha.get(k, 0.0)), float(tudo[k]))), func(): _escolheu(func(): d.ficha.merge(tudo, true)))))
			v.add_child(g)
			for x in [["batom", "Batom", "batom_cor", CORES_BOCA, "a8323c"], ["sombra", "Sombra", "sombra_cor", CORES_TRACO, "5a3a3a"], ["delineado", "Delineado", "delineado_cor", CORES_TRACO, "15100f"], ["blush", "Blush", "blush_cor", CORES_BOCA, "d4596a"]]:
				v.add_child(Ui.linha([_regua(x[0], x[1], 0.0, 1.0), Ui.larg(_cor(x[2], x[3], x[4]), 392)], 16))
			v.add_child(Ui.linha([_regua("iluminador", "Iluminador", 0.0, 1.0), Ui.larg(Control.new(), 392)], 16))
			return v
		"marcas":
			var tipos := [["cicatriz", "Cicatriz"], ["tatu_rosto", "Tatuagem no rosto"], ["tatu_pescoco", "Tatuagem no pescoço"], ["piercing", "Piercing"]]
			var qual: String = est.get("marca", "cicatriz")
			var ks := tipos.map(func(x): return x[0])
			var dentro := Ui.escolha(tipos.map(func(x): return x[1]), ks.find(qual), func(i):
				est.marca = ks[i]
				Sons.toque("passa")
				_monta(), 14)
			var topo := Ui.linha([dentro], 12)
			if qual.begins_with("tatu"): topo.add_child(Ui.linha([Ui.rot("Tinta", 14, Ui.CINZA, true), Ui.larg(_cor("tatu_cor", CORES_TRACO.slice(0, 5), "15100f"), 230)], 8))
			v.set_meta("fixo", Ui.coluna([sub, topo], 8))
			v.add_child(_galeria(qual, {"cicatriz": Marcas.CICATRIZES, "tatu_rosto": Marcas.TATU_ROSTO, "tatu_pescoco": Marcas.TATU_PESCOCO, "piercing": Marcas.PIERCINGS}[qual], "pescoco" if qual == "tatu_pescoco" else "cara", 5, Vector2(142, 158), "neutro"))
			return v
	if not est.has("rostos"): _novos_rostos(true)
	var g := Ui.grade(5, [], 7)
	for f in est.rostos:
		g.add_child(_amostra(Espelho.rosto(f, _idade(), d.roupa, "", 236, 264, "cara"), Vector2(142, 158), "", f == d.ficha, func(): _escolheu(func():
			var estilo := {}
			for k in ["retrato", "traje"] + Visual.ESTILO.keys(): if d.ficha.has(k): estilo[k] = d.ficha[k]
			d.ficha = f.duplicate(true)
			d.ficha.merge(estilo, true))))
	var regioes := REGIOES.keys()
	var lugar := Ui.opcoes(regioes.map(func(k): return REGIOES[k]), regioes.find(est.get("regiao", "")), func(i): est.regiao = regioes[i]; _novos_rostos(false); _monta())
	lugar.tooltip_text = "De onde vêm os rostos sorteados"
	g.set_meta("fixo", Ui.coluna([sub, Ui.linha([Ui.bot_ic("pessoas", func(): _novos_rostos(true); _monta(), "Pequenas mudanças a partir do rosto escolhido", 16, "Parecidos com este"),
		Ui.bot_ic("dado", func(): _novos_rostos(false); _monta(), "Quinze pessoas sem parentesco", 16, "Outras pessoas"), lugar], 8)], 8))
	return g


# ---------------------------------------------------------------- cabelo

func _cabelo() -> Control:
	var modo: String = est.get("sub_cabelo", "corte")
	var sub := _subguias("cabelo", [["corte", "Corte"], ["barba", "Barba e bigode"], ["tempo", "Com o tempo"]], "corte")
	if modo == "tempo":
		var v := Ui.coluna([Ui.rot("Quando a cabeça muda. Use +20 e +40 anos, embaixo do espelho, para ver o resultado.", 14, Ui.CINZA, false, true),
			_regua("gris_ini", "Primeiros fios brancos", 18, 80, 1, " anos"), _regua("gris_vel", "Velocidade", 0.2, 2.0, 0.1), Ui.separador(),
			_regua("calv_ini", "Início das entradas", 20, 99, 1, " anos"), _regua("calv_vel", "Avanço das entradas", 0.0, 2.0, 0.1)], 16)
		v.set_meta("fixo", sub)
		return v
	var cor := Ui.linha([Ui.larg(Ui.rot("Cor", 14, Ui.CINZA, true), 62), Ui.cresce(_cor("cor", CORES_CABELO, "33231b"))], 8)
	if modo == "barba":
		var g := _galeria("barba", Marcas.BARBAS, "cara", 6, Vector2(114, 130), "neutro")
		g.set_meta("fixo", Ui.coluna([sub, cor], 8))
		return g
	var cortes := {}
	for k in Cabelo.ESTILOS:
		var e: Array = Cabelo.ESTILOS[k].e
		if k == d.ficha.cabelo or (ano >= e[0] and ano <= e[1]): cortes[k] = NOMES_CABELO.get(k, String(k).capitalize())
	var g := _galeria("cabelo", cortes, "cara", 6, Vector2(114, 130), "neutro")
	var fios := Ui.linha([], 6)
	for i in 4:
		var b := Ui.bot(["Liso", "Ondulado", "Cacheado", "Crespo"][i], func(): _escolheu(func(): d.ficha.textura = i))
		b.add_theme_font_size_override("font_size", 14)
		Ui.marca(b, int(d.ficha.textura) == i)
		fios.add_child(b)
	var mecha := Ui.linha([Ui.larg(Ui.rot("Mechas", 14, Ui.CINZA, true), 62), Ui.cresce(_cor("mecha", CORES_CABELO, "e7cf9c", "Sem mechas"))], 8)
	g.set_meta("fixo", Ui.coluna([Ui.linha([sub, Ui.espaco(), fios], 8), cor, mecha], 7))
	return g


# ---------------------------------------------------------------- corpo

func _corpo() -> Control:
	var base := lerpf(176.0, 163.0, d.ficha.fem)
	var fila := Ui.linha([], 6)
	for p in PORTES:
		var alt := roundf(base + p[1])
		var medidas := {"altura": alt, "peso": roundf(p[2] * pow(alt / 100.0, 2.0)), "musculo": p[3]}
		var sim: bool = absf(d.ficha.altura - alt) < 1.0 and absf(d.ficha.peso - medidas.peso) < 1.0
		fila.add_child(_amostra(Espelho.corpo(_ficha(medidas), _idade(), d.roupa), Vector2(78, 150) if Ui.cel else Vector2(80, 300), p[0], sim, func(): _escolheu(func(): d.ficha.merge(medidas, true))))
	var g := Ui.grade(2, [], 13)
	g.add_theme_constant_override("h_separation", 22)
	for x in [["altura", "Altura", 140, 215, 1, " cm"], ["peso", "Peso", 42, 145, 1, " kg"], ["fem", "Silhueta", 0.0, 1.0], ["musculo", "Musculatura", 0.0, 1.0], ["dorso", "Ombros"], ["busto", "Busto e tórax"],
		["cintura", "Cintura"], ["quadril", "Quadril"], ["pernas", "Pernas"]]: g.add_child(_regua.callv(x))
	return Ui.coluna([Ui.rot("Um ponto de partida e o ajuste fino embaixo.", 14, Ui.CINZA), fila, Ui.separador(), g], 13)


# ---------------------------------------------------------------- roupa

func _roupa() -> Control:
	var modo: String = est.get("sub_roupa", "roupa")
	var sub := _subguias("roupa", [["roupa", "Guarda-roupa"], ["cores", "Cores e calçado"], ["oculos", "Óculos"], ["chapeu", "Chapéus"], ["joias", "Joias"], ["oficio", "Do ofício"]], "roupa")
	var base: String = d.roupa.get_slice("~", 0)
	match modo:
		"roupa":
			var g := Ui.grade(6, [], 6)
			var v := roupas_de(ano)
			if base not in v: v.push_front(base)
			for k in v:
				var f := _ficha()
				if f.get("traje", {}).get("de", "") != k: f.erase("traje")
				g.add_child(_amostra(Espelho.rosto(f, _idade(), k, "", 220, 304, "roupa"), Vector2(114, 157), Moda.nome(k), base == k, func(): _escolheu(func():
					d.roupa = k
					d.ficha.erase("traje"))))
			g.set_meta("fixo", Ui.coluna([sub, Ui.rot("%d peças à venda em %d." % [v.size(), ano], 14, Ui.CINZA)], 6))
			return g
		"cores": return _cores_da_roupa(sub, base)
		"oculos":
			var g := _galeria("oculos", Marcas.OCULOS, "cara")
			g.set_meta("fixo", Ui.coluna([sub, Ui.linha([Ui.larg(Ui.rot("Armação", 14, Ui.CINZA, true), 74), Ui.cresce(_cor("oculos_cor", CORES_PANO, "2a2420", "A cor do modelo"))], 8),
				Ui.linha([Ui.larg(Ui.rot("Lente", 14, Ui.CINZA, true), 74), Ui.cresce(_cor("lente", CORES_LENTE, "c8742c", "A lente do modelo"))], 8)], 7))
			return g
		"chapeu":
			var g := _galeria("chapeu", Marcas.CHAPEUS, "chapeu")
			g.set_meta("fixo", Ui.coluna([sub, Ui.linha([Ui.larg(Ui.rot("Cor", 14, Ui.CINZA, true), 74), Ui.cresce(_cor("chapeu_cor", CORES_PANO, "3a2a20"))], 8)], 7))
			return g
		"joias":
			var metais := Ui.linha([], 6)
			for k in Marcas.METAIS:
				var b := Ui.bot({"ouro": "Ouro", "prata": "Prata", "rose": "Ouro rosé", "preto": "Aço preto"}[k], func(): _escolheu(func(): d.ficha.metal = k))
				b.add_theme_font_size_override("font_size", 14)
				Ui.marca(b, d.ficha.get("metal", "ouro") == k)
				metais.add_child(b)
			var v := Ui.coluna([Ui.sobretitulo("Colar", Ui.destaque, 12), _galeria("colar", Marcas.COLARES, "colo", 4, Vector2(172, 152)), Ui.sobretitulo("Brincos", Ui.destaque, 12), _galeria("brinco", {0: "Sem", 1: "Pequenos", 2: "Longos"}, "cara", 8, Vector2(83, 96))], 8)
			v.set_meta("fixo", Ui.coluna([sub, Ui.linha([Ui.larg(Ui.rot("Metal", 14, Ui.CINZA, true), 60), metais, Ui.larg(Ui.rot("Pedra", 14, Ui.CINZA, true), 50), Ui.cresce(_cor("pedra", CORES_PEDRA, "2f7fa6"))], 8)], 7))
			return v
	var g := _galeria("adereco", Marcas.ADERECOS, "colo", 4, Vector2(172, 200))
	g.set_meta("fixo", Ui.coluna([sub, Ui.linha([Ui.larg(Ui.rot("Cor", 14, Ui.CINZA, true), 60), Ui.cresce(_cor("adereco_cor", CORES_PANO, "a83240"))], 8)], 7))
	return g


func _cores_da_roupa(sub: Control, base: String) -> Control:
	var original := Moda.modelo(base)
	var traje: Dictionary = d.ficha.get("traje", {})
	var muda := func(k: String, valor: String):
		if d.ficha.get("traje", {}).get("de", "") != base: d.ficha.traje = {"de": base}
		d.ficha.traje[k] = valor
	var v := Ui.coluna([Ui.linha([Ui.cresce(Ui.coluna([Ui.sobretitulo("No corpo", Ui.destaque, 12), Ui.tit(Moda.nome(base), 32)], 0))], 12)], 16)
	for x in [["c1", "Peça principal"], ["c2", "Segunda cor"], ["c3", "Camisa e detalhe"]]:
		var cor := Color(str(traje.get(x[0], original.get(x[0], "888888"))))
		var atual := "livre"
		for c in CORES_PANO: if cor.is_equal_approx(Color(c)): atual = c
		v.add_child(item(x[1], _amostras(CORES_PANO.map(func(c): return [c, Color(c), "#" + c]), atual, func(c, refaz := true):
			if refaz: _escolheu(func(): muda.call(x[0], c))
			else: muda.call(x[0], c), cor)))
	if original.has("moda"):
		var pes := Moda.PES.keys()
		var pe: String = traje.get("pe", "auto")
		var op := Ui.fluxo([], 6)
		for k in pes:
			var b := Ui.bot(Moda.PES[k], func(): _escolheu(func(): muda.call("pe", str(original.get("pe", "")) if k == "auto" else k)))
			b.add_theme_font_size_override("font_size", 14)
			Ui.marca(b, pe == k or (k == "auto" and pe == str(original.get("pe", ""))))
			op.add_child(b)
		v.add_child(item("Calçado", op))
	var tira := Ui.bot_ic("voltar", func(): _escolheu(func(): d.ficha.erase("traje")), "Desfaz só as cores e o calçado", 16, "Cores originais")
	tira.disabled = traje.is_empty()
	v.add_child(Ui.linha([tira, Ui.espaco()]))
	v.set_meta("fixo", sub)
	return v


# ---------------------------------------------------------------- foto oficial

func _foto() -> Control:
	var r: Dictionary = d.ficha.get_or_add("retrato", {})
	for k in Espelho.POSE: if not r.has(k): r[k] = Espelho.POSE[k]
	var sub := _subguias("foto", [["luz", "Luz e fundo"], ["pose", "Expressão e pose"]], "luz")
	var fala := Ui.rot("É a foto que sai nos jornais, nas capas de revista e nas telas do jogo.", 14, Ui.CINZA, false, true)
	var v := Ui.coluna([], 11)
	v.set_meta("fixo", Ui.coluna([sub, fala], 7))
	var troca := func(k: String, x: Variant): _escolheu(func(): d.ficha.retrato[k] = x)
	if est.get("sub_foto", "luz") == "pose":
		var g := Ui.grade(5, [], 6)
		for k in EXPRESSOES: g.add_child(_amostra(Espelho.rosto(_ficha(), _idade(), d.roupa, k, 236, 200, "cara"), Vector2(142, 118), EXPRESSOES[k], r.expr == k, troca.bind("expr", k)))
		var p := Ui.grade(8, [], 6)
		for k in POSES: p.add_child(_amostra(Espelho.corpo(_ficha(), _idade(), d.roupa, false, k), Vector2(82, 148), POSES[k], r.pose == k, troca.bind("pose", k)))
		for x in [Ui.sobretitulo("Expressão", Ui.destaque, 12), g, Ui.sobretitulo("De corpo inteiro", Ui.destaque, 12), p]: v.add_child(x)
		return v
	var luz := Ui.grade(6, [], 6)
	for k in CENAS:
		var f := _ficha()
		f.retrato.cena = k
		luz.add_child(_amostra(Espelho.foto(f, _idade(), d.roupa, 210, 262), Vector2(114, 142), CENAS[k], r.cena == k, troca.bind("cena", k)))
	var fundos := Ui.grade(7, [], 6)
	var pal: Array = Figurino.Identidade.FUNDOS + Figurino.Identidade.EXTRAS
	for i in pal.size():
		var q := Control.new()
		q.custom_minimum_size = Vector2(96, 54)
		q.draw.connect(func():
			var a := q.size
			var c: Array = pal[i]
			q.draw_rect(Rect2(Vector2.ZERO, a), Color(c[0]))
			for n in 9: q.draw_circle(Vector2(a.x * 0.3, a.y * 0.55), a.x * (0.52 - n * 0.055), Color(Color(c[1]).lerp(Color(c[2]), n * 0.06), 0.24))
			q.draw_rect(Rect2(Vector2.ZERO, a), Color(0, 0, 0, 0.35), false, 1.0))
		q.clip_contents = true
		var c := Ui.clicavel(Ui.coluna([q, Ui.corta(Ui.rot(Figurino.Identidade.NOMES[i], 12, Ui.TINTA if int(r.fundo) == i else Ui.CINZA, int(r.fundo) == i))], 3), troca.bind("fundo", i), int(r.fundo) == i, 4)
		c.tooltip_text = Figurino.Identidade.NOMES[i]
		fundos.add_child(Ui.cresce(c))
	var giro := Ui.coluna([], 9)
	for x in [["vira", "Giro do rosto", -34, 34], ["ergue", "Queixo", -8, 8], ["pende", "Cabeça de lado", -9, 9]]: giro.add_child(_regua_foto(r, x[0], x[1], x[2], x[3]))
	for x in [Ui.sobretitulo("Luz", Ui.destaque, 12), luz, Ui.sobretitulo("Fundo", Ui.destaque, 12), fundos, Ui.sobretitulo("Posição", Ui.destaque, 12), giro]: v.add_child(x)
	return v


func _regua_foto(r: Dictionary, k: String, txt: String, minimo: float, maximo: float) -> Control:
	var valor := Ui.larg(Ui.ao_lado(Ui.rot("%d°" % int(r[k]), 13, Ui.CINZA)), 46) as Label
	return Ui.cresce(Ui.linha([Ui.larg(Ui.corta(Ui.rot(txt, 14, Ui.TINTA)), 128), Ui.desliza(float(r[k]), minimo, maximo, 1.0, func(x):
		d.ficha.retrato[k] = int(x)
		valor.text = "%d°" % int(x)
		_mexeu()), valor], 8))


# ---------------------------------------------------------------- história

func _historia() -> Control:
	var itens := []
	for c in Vivencia.CAPITULOS: itens.append([c, {"infancia": "Infância", "trabalho": "Primeiro emprego", "virada": "A virada"}[c]])
	itens += [["ambicao", "Ambição"], ["palavras", "Com as suas palavras"]]
	var modo: String = est.get("sub_historia", "infancia")
	var sub := _subguias("historia", itens, "infancia")
	var v := Ui.coluna([], 10)
	v.set_meta("fixo", sub)
	if modo == "palavras":
		var texto := TextEdit.new()
		texto.placeholder_text = "Qual foi a primeira cena que você quis filmar?"
		texto.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
		texto.custom_minimum_size.y = 150
		texto.text = d.historia
		texto.text_changed.connect(func(): d.historia = texto.text)
		v.add_child(Ui.linha([item("Formação", campo(d, "formacao")), item("Profissão antes daqui", campo(d, "profissao"))]))
		v.add_child(item("Minha história", texto))
		v.add_child(_linha_da_vida())
		return v
	var g := Ui.grade(5 if modo == "ambicao" else 4, [], 9)
	if modo == "ambicao":
		v.add_child(Ui.tit("O que você quer da vida?", 30))
		v.add_child(Ui.rot("A ambição tem um alvo de verdade. O jogo acompanha, e chegar lá rende reputação e prestígio. Depois, dá para mirar em outra.", 14, Ui.CINZA, false, true))
		for k in Vivencia.AMBICOES:
			var A: Array = Vivencia.AMBICOES[k]
			g.add_child(_cartao(A[2], A[0], A[1], [], d.get("meta", "") == k, func(): _escolheu(func():
				d.meta = k
				d.ambicao = A[0]), 236, k, 84))
		v.add_child(g)
		return v
	var C: Array = Vivencia.CAPITULOS[modo]
	v.add_child(Ui.tit(C[0], 30))
	for k in C[2]:
		var x: Array = C[2][k]
		g.add_child(_cartao(C[1], x[0], x[1], Vivencia.heranca_curta(x), d.get("capitulos", {}).get(modo, "") == k, func(): _escolheu(func(): d.get_or_add("capitulos", {})[modo] = k), 250, k, 104))
	v.add_child(g)
	if modo == "virada" and d.capitulos.get("virada", "") == "dupla": v.add_child(_mesa_da_dupla())
	return v


func _mesa_da_dupla() -> Control:
	var x: Dictionary = d.get_or_add("dupla", {"nome": "", "oficio": "roteiro", "sexo": "F"})
	var of := Vivencia.OFICIOS_DA_DUPLA
	var dado := Ui.bot_ic("dado", func():
		var rng := Sorteio.novo_dado()
		x.sexo = "F" if rng.randf() < 0.5 else "M"
		x.nome = Nomes.pessoa(rng, d.nacionalidade, x.sexo, ano - int(d.idade))
		_monta(), "Outro nome", 17)
	dado.size_flags_vertical = SIZE_SHRINK_END
	return Ui.painel(Ui.linha([item("Quem é a sua dupla", campo(x, "nome", 48, Callable(), "O jogo inventa um nome")), dado, item("O que faz no cinema", opcao(x, "oficio", of.keys(), of.values()))], 12), 12, Ui.PAINEL2)


## Os três capítulos em ordem, com a idade que a pessoa tinha.
func _linha_da_vida() -> Control:
	var l := Ui.linha([], 12)
	var idades := {"infancia": 8, "trabalho": 17, "virada": maxi(18, int(d.idade) - 3)}
	for c in Vivencia.CAPITULOS:
		var x := Vivencia.capitulo(d, c)
		if x.is_empty(): continue
		l.add_child(Ui.cresce(Ui.painel(Ui.coluna([Gravura.nova(d.capitulos[c], 116), Ui.sobretitulo("%d anos" % idades[c], Ui.destaque, 12), Ui.rot(x[0], 16, Ui.TINTA, true, true), Ui.rot(x[1], 13, Ui.CINZA, false, true)], 3), 10, Ui.PAINEL2)))
	return l


# ---------------------------------------------------------------- jeito: o temperamento

func _jeito() -> Control:
	var tr: Array = d.get("tracos", [])
	var g := Ui.grade(4, [], 7)
	for k in Vivencia.TRACOS:
		var T: Array = Vivencia.TRACOS[k]
		var sim: bool = k in tr
		var p := _cartao(T[1], T[0], T[2], Vivencia.curtas(T[3]), sim, func():
			var nao := Vivencia.troca_traco(d, k)
			if nao:
				est.recado = nao
				Sons.toque("nega")
				_monta()
			else:
				est.recado = ""
				_escolheu(func(): pass), 118)
		if not sim and (tr.size() >= Vivencia.MAX_TRACOS or T[4] in tr): p.modulate.a = 0.6
		g.add_child(p)
	var falha: String = est.get("recado", "")
	var recado := Ui.cresce(Ui.rot(falha if falha else "Todo traço ajuda e atrapalha. Vale enquanto você dirige a casa.", 14, Ui.sobre_painel(Ui.RUIM) if falha else Ui.CINZA, false, true))
	var conta := Vivencia.curtas(Vivencia.soma(d))
	var total := Ui.painel(Ui.linha([Ui.larg(Ui.rot("Somando tudo", 14, Ui.TINTA, true), 106), Ui.cresce(Ui.efeitos(conta, 13, 5)) if conta else Ui.rot("Nenhum traço ainda.", 13, Ui.CINZA)], 10), 9, Ui.PAINEL2)
	g.set_meta("fixo", Ui.linha([Ui.sobretitulo("Temperamento", Ui.destaque, 12), Ui.rot("%d de %d traços" % [tr.size(), Vivencia.MAX_TRACOS], 14, Ui.TINTA, true), recado], 12))
	g.set_meta("pe", total)
	return g


# ---------------------------------------------------------------- talentos

func _talentos() -> Control:
	var restante := Fundador.PONTOS - Fundador.pontos(d.experiencia)
	var origens := Ui.grade(3, [], 8)
	for k in Fundador.ORIGENS:
		var o: Array = Fundador.ORIGENS[k]
		origens.add_child(_cartao({"cinefilo": "rolo", "interprete": "mascara", "roteirista": "lapis", "montador": "tesoura", "agente": "aperto", "empresario": "dinheiro"}[k], o[0], o[2], [], d.origem == k, func(): _escolheu(func():
			d.origem = k
			d.profissao = o[1]
			d.contato = o[3]
			if not est.get("manual", false): d.experiencia = Fundador.sugestao(k)), 96))
	var v := Ui.coluna([Ui.sobretitulo("De onde você vem", Ui.destaque, 12), origens,
		Ui.linha([Ui.sobretitulo("Competências", Ui.destaque, 12), Ui.rot("Restam %d de %d pontos" % [restante, Fundador.PONTOS] if restante else "Todos os pontos usados", 14, Ui.TINTA, true), Ui.espaco(),
			Ui.bot("Usar sugestão", func(): _escolheu(func(): est.manual = false; d.experiencia = Fundador.sugestao(d.origem)))], 12)], 8)
	var dons := Vivencia.dons(d)
	var g := Ui.grade(2, [], 7)
	g.add_theme_constant_override("h_separation", 20)
	for k in Fundador.COMPETENCIAS:
		var x: int = d.experiencia[k]
		var menos := Ui.bot_ic("menos", func(): _escolheu(func(): d.experiencia[k] -= 1; est.manual = true), "Retirar um ponto", 14)
		var mais := Ui.bot_ic("mais", func(): _escolheu(func(): d.experiencia[k] += 1; est.manual = true), "Distribuir um ponto", 14)
		menos.disabled = x <= 0
		mais.disabled = x >= 5 or restante == 0
		var l := Ui.linha([Ui.cresce(Ui.coluna([Ui.rot(Fundador.COMPETENCIAS[k], 15, Ui.TINTA, true), Ui.corta(Ui.rot(DICAS[k], 12, Ui.CINZA))], 0)), pontos(x, dons.get(k, 0)), menos, mais], 7)
		l.tooltip_text = DICAS[k]
		l.mouse_filter = MOUSE_FILTER_STOP
		g.add_child(Ui.cresce(l))
	v.add_child(g)
	if dons: v.add_child(Ui.rot("A bolinha dourada é o que a infância deixou. Ela não gasta ponto.", 13, Ui.CINZA))
	v.add_child(Ui.separador())
	if not d.has("ensina"): d.ensina = Vivencia.fraco(d)
	var comp := Fundador.COMPETENCIAS
	v.add_child(Ui.linha([item("Quem te ensinou", campo(d, "mentor", 48)), item("O que ainda vai ensinar", opcao(d, "ensina", comp.keys(), comp.values())), item("Sua rede de contatos", opcao(d, "contato", Fundador.CONTATOS, Fundador.CONTATOS))]))
	v.add_child(Ui.rot("A mentoria sobe um ponto nessa competência depois do primeiro ano e outro depois do terceiro. Agentes facilitam convites, Exibidores abrem uma parceria, Mostras já rendem algum nome.", 13, Ui.CINZA, false, true))
	return v


## Cinco bolinhas: cheias as compradas, douradas as que vieram da infância.
static func pontos(x: int, dom := 0) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(88, 18)
	c.size_flags_vertical = SIZE_SHRINK_CENTER
	c.mouse_filter = MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		for i in 5:
			var p := Vector2(9 + i * 17.5, c.size.y * 0.5)
			var cor := Ui.sobre_painel(Ui.destaque) if i < x else (Ui.AMARELO if i < x + dom else Color(Ui.CINZA, 0.28))
			c.draw_circle(p, 6.5, cor)
			if i >= x and i >= x + dom: c.draw_circle(p, 5.0, Color(Ui.FUNDO, 0.65)))
	return c
