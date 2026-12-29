class_name EditorFundador
extends HBoxContainer
## O editor só altera o rascunho. Nem a prévia de idade nem a troca de roupa avançam o relógio.

const MARFIM := Color("f3e5cc")
const AGUA := Color("92d7c9")
const TRACOS := {"cab_larg": "Largura do rosto", "testa_alt": "Testa", "zigoma": "Maçãs do rosto", "bochecha": "Bochechas",
	"mandibula": "Mandíbula", "queixo_alt": "Queixo", "olho_tam": "Olhos", "olho_dist": "Distância dos olhos", "sob_esp": "Sobrancelhas",
	"nariz_larg": "Largura do nariz", "nariz_comp": "Altura do nariz", "boca_larg": "Boca", "labio_sup": "Lábio superior", "labio_inf": "Lábio inferior"}
const DICAS := {"leitura": "Ajuda a avaliar a estrutura do texto e escrever.", "criatividade": "Ajuda a inventar histórias e interpretar.",
	"direcao": "Melhora visão e técnica no set.", "negociacao": "Reduz os cachês pedidos.", "financas": "Afeta o custo da formação de sucessores.",
	"lideranca": "Melhora o carisma e acelera a formação de sucessores.", "descoberta": "Diminui a margem de erro ao avaliar talentos.",
	"marketing": "Ajuda a prever o apelo popular da direção."}
var d := {}
var ano := 2027
var est := {}
var foto: PanelContainer
var bloco: VBoxContainer
var legenda: Label
var prova: Label
var atual: ScrollContainer
var pedido := false


static func novo(dados: Dictionary, a: int, estado: Dictionary) -> EditorFundador:
	var x := EditorFundador.new()
	x.d = dados
	x.ano = a
	x.est = estado
	return x


func _ready() -> void:
	add_theme_constant_override("separation", 24)
	foto = Ui.painel(Control.new(), 0, Color("17272d"))
	foto.clip_contents = true
	legenda = Ui.corta(Ui.tit("", 36, Ui.ESCURO))
	prova = Ui.rot("", 15, Color("705746"))
	var barra := Ui.escolha(["Agora", "+20 anos", "+40 anos"], est.get("passo", 0), func(i): est.passo = i; _preview())
	barra.alignment = BoxContainer.ALIGNMENT_CENTER
	var quadro := Ui.coluna([Ui.enche(foto), Ui.margem(Ui.coluna([legenda, prova], 0), 14, 0, 14, 8)], 5)
	var lateral := Ui.coluna([Ui.enche(Ui.painel(quadro, 8, MARFIM)), barra], 14)
	add_child(Ui.enche(lateral, 0.91))
	bloco = Ui.coluna([], 12)
	var abas := Ui.escolha(["Biografia", "Aparência", "Experiência"], est.get("aba", 0), func(i): est.aba = i; _monta(), 16)
	add_child(Ui.enche(Ui.coluna([abas, Ui.separador(), Ui.enche(bloco)], 14), 1.18))
	_monta()
	_preview()


func _monta() -> void:
	if is_instance_valid(atual): est[atual.name] = atual.scroll_vertical
	Ui.limpar(bloco)
	var k: int = est.get("aba", 0)
	var conteudo: Control
	var chave := "ficha%d" % k
	match k:
		1:
			bloco.add_child(Ui.escolha(["Corpo", "Rosto", "Cabelo", "Figurino"], est.get("tipo", 0), func(i): est.tipo = i; _monta()))
			conteudo = _aparencia()
			chave += "_" + str(est.get("tipo", 0))
		2: conteudo = _experiencia()
		_: conteudo = _biografia()
	atual = Ui.rola(conteudo)
	atual.name = chave
	atual.follow_focus = true
	bloco.add_child(atual)
	atual.set_deferred("scroll_vertical", est.get(chave, 0))


func _nome() -> void:
	legenda.text = d.artistico.strip_edges() if d.artistico.strip_edges() else d.civil
	legenda.tooltip_text = legenda.text


func _preview() -> void:
	if pedido: return
	pedido = true
	_fotografar.call_deferred()


func _fotografar() -> void:
	pedido = false
	if not is_inside_tree(): return
	_nome()
	var idade: int = mini(95, d.idade + est.get("passo", 0) * 20)
	prova.text = "%d anos   /   %d cm   /   %d kg   /   %d" % [idade, d.ficha.altura, d.ficha.peso, ano + idade - d.idade]
	Ui.limpar(foto)
	foto.add_child(estudo(d, idade))


## O rosto e o corpo são renderizações independentes da mesma ficha congelada, inclusive durante o arrasto.
static func estudo(dados: Dictionary, idade: int) -> Control:
	var ficha: Dictionary = dados.ficha.duplicate(true)
	ficha.semente = absi(hash(ficha))
	var dados_corpo := {"idade": idade, "roupa": dados.roupa, "expr": "charme", "pose": "uma_mao"}
	var busto := Fabrica.busto(ficha, dados_corpo, 452, 565, "retrato")
	var figura := Regua.corpo(ficha, {"nasc": 0, "morte": 0, "sexo": "X", "altura": ficha.altura, "roupa": dados.roupa, "id": Fundador.ID}, idade)
	var c := Control.new()
	c.custom_minimum_size = Vector2(260, 245)
	c.clip_contents = true
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		var a := c.size
		var dir := a.x * 0.58
		c.draw_rect(Rect2(0, 0, a.x, a.y), Color("184345"))
		c.draw_rect(Rect2(dir, 0, a.x - dir, a.y), Color("183337"))
		for i in 10:
			c.draw_circle(Vector2(dir * 0.5, 0.44 * a.y), dir * (0.71 - i * 0.044), Color(0.92, 0.81, 0.59, 0.038))
		var altura := minf(a.y, a.x * 0.89)
		var base := (a.y + altura) * 0.5
		for cm in range(10, 220, 10):
			var y := base - altura * cm / 230.0
			var forte := cm % 50 == 0
			c.draw_line(Vector2(dir, y), Vector2(a.x, y), Color(1, 1, 1, 0.18 if forte else 0.056))
			if forte: c.draw_string(Ui.texto, Vector2(dir + 5, y - 3), str(cm), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, AGUA)
		var w := minf(dir, a.y * 0.70)
		c.draw_texture_rect(busto, Rect2((dir - w) * 0.5, (a.y - w * 1.25) * 0.5, w, w * 1.25), false)
		var centro := (dir + a.x) * 0.5
		c.draw_texture_rect(figura, Rect2(centro - altura * 60.0 / 230, base - altura, altura * 120.0 / 230, altura), false)
		c.draw_line(Vector2(0, base), Vector2(a.x, base), AGUA, 1.0)
		for x in [0.0, dir]:
			c.draw_rect(Rect2(x, 0, dir if x == 0 else a.x - x, 30), Color("13242a"))
			c.draw_string(Ui.forte, Vector2(x + 10, 20), "01   RETRATO" if x == 0 else "02   ESCALA", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, AGUA))
	busto.changed.connect(c.queue_redraw)
	figura.changed.connect(c.queue_redraw)
	return c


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


func _biografia() -> Control:
	var idade := SpinBox.new()
	idade.min_value = 18
	idade.max_value = 90
	idade.value = d.idade
	idade.value_changed.connect(func(v): d.idade = int(v); _preview())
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
	var adicionar := Ui.opcoes(["+ Idioma"] + linguas.map(func(l): return Banco.lingua(l)), 0, func(i):
		if i > 0 and linguas[i - 1] not in d.linguas: d.linguas.append(linguas[i - 1])
		_monta())
	idiomas.add_child(adicionar)
	var historia := TextEdit.new()
	historia.placeholder_text = "Qual foi a primeira cena que você quis filmar?"
	historia.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	historia.custom_minimum_size.y = 98
	historia.text = d.historia
	historia.text_changed.connect(func(): d.historia = historia.text)
	var origens := Fundador.ORIGENS.keys()
	var origem := opcao(d, "origem", origens, origens.map(func(k): return Fundador.ORIGENS[k][0]), func():
		if d.origem == "interprete" and d.ambicao == "Dirigir meu primeiro longa": d.ambicao = "Produzir e atuar no meu primeiro longa"
		d.profissao = Fundador.ORIGENS[d.origem][1]
		d.contato = Fundador.ORIGENS[d.origem][3]
		if not est.get("manual", false): d.experiencia = Fundador.sugestao(d.origem)
		_monta())
	return Ui.coluna([
		Ui.linha([item("Nome civil", campo(d, "civil", 60, _nome)), item("Nome artístico", campo(d, "artistico", 48, _nome, "Usar nome civil"))]),
		Ui.linha([item("Idade", idade), item("Pronomes", campo(d, "pronomes", 32)), item("Nacionalidade", opcao(d, "nacionalidade", origens_pais, origens_pais.map(func(i): return Banco.pais(i))))]),
		Ui.linha([item("País de residência", morar), item("Onde moro", locais)]),
		item("Idiomas que falo", idiomas),
		Ui.linha([item("Minha origem no cinema", origem), item("Profissão anterior", campo(d, "profissao"))]),
		Ui.rot(Fundador.ORIGENS[d.origem][2], 15, AGUA, false, true),
		Ui.rot("Todas as origens permitem produzir e atuar no mesmo filme. A origem Intérprete dá experiência de palco e mais visibilidade.", 14, Ui.CINZA, false, true),
		Ui.linha([item("Formação", campo(d, "formacao")), item("Minha ambição", campo(d, "ambicao", 240))]), item("Minha história", historia)
	], 13)


func _experiencia() -> Control:
	var restante := Fundador.PONTOS - Fundador.pontos(d.experiencia)
	var b := Ui.bot("Usar sugestão", func(): est.manual = false; d.experiencia = Fundador.sugestao(d.origem); _monta())
	var v := Ui.coluna([Ui.linha([Ui.tit("Restam %d de %d pontos" % [restante, Fundador.PONTOS], 29, AGUA), Ui.espaco(), b]),
		Ui.rot("Retire pontos com − e distribua com +. Passe o mouse para ver como cada habilidade entra no jogo.", 15, Ui.CINZA, false, true)], 10)
	for k in Fundador.COMPETENCIAS:
		var x: int = d.experiencia[k]
		var menos := Ui.bot_ic("menos", func(): d.experiencia[k] -= 1; est.manual = true; _monta(), "Retirar um ponto", 15)
		var mais := Ui.bot_ic("mais", func(): d.experiencia[k] += 1; est.manual = true; _monta(), "Distribuir um ponto", 15)
		menos.disabled = x <= 0
		mais.disabled = x >= 5 or restante == 0
		var barra := Ui.linha([], 5)
		for i in 5: barra.add_child(Ui.cresce(Ui.painel(Ui.espaco(8), 1, AGUA if i < x else Ui.LINHA)))
		var linha := Ui.linha([Ui.larg(Ui.rot(Fundador.COMPETENCIAS[k], 16, Ui.TINTA, true), 214), Ui.cresce(barra), menos, Ui.rot(str(x), 17, AGUA, true), mais])
		linha.tooltip_text = DICAS[k]
		linha.mouse_filter = MOUSE_FILTER_STOP
		v.add_child(linha)
	v.add_child(Ui.separador())
	v.add_child(Ui.linha([item("Rede de contatos", opcao(d, "contato", Fundador.CONTATOS, Fundador.CONTATOS)), item("Mentoria fictícia", campo(d, "mentor", 48))]))
	v.add_child(Ui.rot("Agentes facilitam convites. Exibidores abrem uma parceria. Quem vem da montagem identifica trechos de ritmo fraco.", 15, AGUA, false, true))
	return v


func _traco(k: String, txt: String, minimo := -1.0, maximo := 1.0, passo := 0.05) -> Control:
	if not d.ficha.has(k): d.ficha[k]=0.0
	var valor := Ui.larg(Ui.ao_lado(Ui.rot(str(snappedf(d.ficha[k], passo)), 14, AGUA)), 44) as Label
	var slider := Ui.desliza(d.ficha[k], minimo, maximo, passo, func(x):
		d.ficha[k] = x
		valor.text = str(snappedf(x, passo))
		_preview())
	return Ui.linha([Ui.larg(Ui.rot(txt, 16, Ui.TINTA, true), 194), slider, valor])


func _lista(k: String, txt: String, op: Array) -> Control:
	return item(txt, opcao(d.ficha, k, op, op.map(func(x): return String(x).capitalize() if x else "Sem"), _preview))


static func roupas_de(ano: int) -> Array:
	var roupas := ["terno", "terno_cinza", "terno_risca", "colete", "camisa", "smoking", "vestido", "gala", "sobretudo", "hanbok", "sari", "quimono"]
	if ano < 1940: roupas += ["melindrosa", "epoca_m", "epoca_f"]
	if ano >= 1940: roupas += ["blazer", "xadrez", "vestido_flor", "couro"]
	if ano >= 1960: roupas += ["executiva", "polo", "camiseta", "moletom"]
	return Moda.disponiveis(ano) + roupas


func _aparencia() -> Control:
	var v := Ui.coluna([], 17)
	match est.get("tipo", 0):
		0:
			for args in [["altura", "Altura em cm", 140, 215, 1], ["peso", "Peso em kg", 42, 145, 1], ["fem", "Silhueta", 0, 1],
				["musculo", "Musculatura", 0, 1], ["dorso","Ombros"], ["busto","Busto e tórax"], ["cintura","Cintura"], ["quadril","Quadris e glúteos"], ["pernas","Coxas e panturrilhas"], ["pele", "Tom de pele", 0, 1], ["subtom", "Subtom de pele"], ["sardas", "Sardas", 0, 1],
				["gris_ini", "Primeiros fios brancos", 18, 80, 1], ["calv_ini", "Início das entradas", 20, 99, 1], ["calv_vel", "Avanço das entradas", 0, 2]]:
				v.add_child(_traco.callv(args))
		1:
			v.add_child(_lista("olhos", "Olhos", Fisico.OLHOS.keys()))
			for k in TRACOS: v.add_child(_traco(k, TRACOS[k]))
		2:
			var cortes := Cabelo.ESTILOS.keys().filter(func(k): return k == d.ficha.cabelo or (ano >= Cabelo.ESTILOS[k].e[0] and ano <= Cabelo.ESTILOS[k].e[1]))
			v.add_child(_lista("cabelo", "Penteados de %d" % ano, cortes))
			v.add_child(_lista("cor", "Cor", Fisico.CABELO.keys()))
			v.add_child(item("Textura", opcao(d.ficha, "textura", [0, 1, 2, 3], ["Liso", "Ondulado", "Cacheado", "Crespo"], _preview)))
			v.add_child(_lista("barba", "Barba", ["", "rala", "curta", "cheia", "cavanhaque", "bigode"]))
		3:
			var roupas := roupas_de(ano)
			if d.roupa not in roupas: roupas.append(d.roupa)
			v.add_child(item("Guarda-roupa de %d" % ano, opcao(d, "roupa", roupas, roupas.map(func(k): return Moda.nome(k)), _preview)))
			v.add_child(_lista("oculos", "Óculos", ["", "redondo", "quadrado", "aviador", "gatinho", "escuro", "fino", "tartaruga"]))
			v.add_child(_lista("chapeu", "Chapéu", ["", "fedora", "palha", "coco", "cowboy", "cartola"]))
			v.add_child(item("Brincos", opcao(d.ficha, "brinco", [0, 1, 2], ["Sem", "Pequenos", "Longos"], _preview)))
			v.add_child(_traco("batom", "Batom", 0, 1))
			v.add_child(_traco("sombra", "Sombra", 0, 1))
	v.add_child(Ui.bot_ic("dado", func():
		var gerador := Mundo.new()
		gerador.rng.seed = hash(d.ficha)
		d.ficha = Fisico.sortear(gerador.rng, {"ano": ano})
		_monta()
		_preview(), "O sorteio altera só o retrato", 18, "Outro rosto e corpo"))
	return v
