class_name EditorFundador
extends HBoxContainer
## O editor só altera o rascunho. Nem a prévia de idade nem a troca de roupa avançam o relógio.

const MARFIM := Color("f3e5cc")
const AGUA := Color("92d7c9")
const TRACOS := {"cab_larg": "Largura do rosto", "testa_alt": "Testa", "zigoma": "Maçãs do rosto", "bochecha": "Bochechas",
	"mandibula": "Mandíbula", "queixo_alt": "Queixo", "olho_tam": "Olhos", "olho_dist": "Distância dos olhos", "sob_esp": "Sobrancelhas",
	"nariz_larg": "Largura do nariz", "nariz_comp": "Altura do nariz", "boca_larg": "Boca", "labio_sup": "Lábio superior", "labio_inf": "Lábio inferior"}
const PARTES := ["Modelos", "Corpo", "Rosto", "Cabelo", "Maquiagem", "Marcas", "Roupa", "Acessórios", "Retrato"]
const CORTES := {"franja_k": "Franja caída", "cortina_k": "Cortina curta", "medio_m": "Na altura do ombro", "longo_m": "Longo solto", "coque_m": "Coque no alto, curto dos lados", "lado": "Repartido de lado", "tras": "Para trás",
	"cesar": "Curto com franja reta", "nago": "Nagô", "diva_40": "Ondas de diva", "ondas_20": "Ondas marcadas", "capacete_60": "Armado dos anos 60", "longo_70": "Longo dos anos 70", "farrah": "Escovado para fora", "hime": "Reto com franja, bem longo",
	"franja_veu": "Longo com franja leve", "medio": "Médio de lado", "chanel_franja": "Chanel com franja", "coque": "Coque baixo", "box": "Tranças box", "trancas": "Duas tranças", "black": "Black power", "black_medio": "Black médio"}
const CORES_CABELO := ["1c1716", "33231b", "50352a", "7d5839", "a07c4c", "cda766", "e7cf9c", "efe6d2", "6f2f1b", "9d4420", "c9713a", "8f8c89", "2f5fb3", "d9709a", "3b8a63", "6b4a9e", "b3202c"]
const CORES_OLHO := ["20130d", "3b2314", "633f20", "94652b", "5f7f4c", "4c7fa8", "86b1c9", "7f8f98", "6b4a9e", "3aa08a"]
const CORES_BOCA := ["a8323c", "b3202c", "7a1f33", "c96a6a", "b5655a", "d9709a", "6b2a4a", "3a2230", "8a4a32"]
const CORES_PANO := ["1d1d21", "f2efe8", "8a2f3a", "24405c", "2f6b55", "c9a44c", "7a5230", "d9bf8a", "6b4a72", "3aa0a0", "d2683a", "7d8894"]
const CORES_TRACO := ["15100f", "4a2c22", "24405c", "2f6b55", "6b4a72", "b3202c", "f2efe8", "c9a44c"]
const CENAS := {"retrato": "Retrato clássico", "estudio": "Estúdio, macia", "drama": "De lado, dramática", "noite": "Noite azul", "quente": "Fim de tarde", "terror": "De baixo, terror"}
const EXPRESSOES := {"charme": "Charme", "neutro": "Neutra", "sorriso": "Sorriso", "riso": "Riso", "serio": "Séria", "determinado": "Determinada", "surpresa": "Surpresa", "tristeza": "Melancólica", "furia": "Brava", "sono": "Sonolenta"}
const POSES := {"uma_mao": "Mão na cintura", "parado": "De frente", "relaxado": "Natural", "cintura": "Mãos na cintura", "cruzados": "Braços cruzados", "heroi": "Imponente", "queixo": "Pensando", "aponta": "Apontando a cena", "aceno": "Aceno",
	"trofeu": "Braço erguido", "vitoria": "Vitória", "mostra": "Apresentando", "abraco": "De braços abertos", "danca": "Dançando", "guarda": "Em guarda"}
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
var desfaz: Button
var refaz: Button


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
	desfaz = Ui.bot_ic("voltar", _volta.bind(-1), "Desfazer a última mudança do visual", 17, "Desfazer")
	refaz = Ui.bot_ic("repetir", _volta.bind(1), "Refazer", 17)
	barra.add_child(desfaz)
	barra.add_child(refaz)
	var quadro := Ui.coluna([Ui.enche(foto), Ui.margem(Ui.coluna([legenda, prova], 0), 14, 0, 14, 8)], 5)
	var lateral := Ui.coluna([Ui.enche(Ui.painel(quadro, 8, MARFIM)), barra], 14)
	add_child(Ui.enche(lateral, 0.91))
	bloco = Ui.coluna([], 12)
	var lado := Ui.coluna([], 14)
	if est.get("so_visual", false): est.aba = 1   # no meio da carreira só o visual muda
	else:
		lado.add_child(Ui.escolha(["Biografia", "Aparência", "Experiência"], est.get("aba", 0), func(i): est.aba = i; _monta(), 16))
		lado.add_child(Ui.separador())
	lado.add_child(Ui.enche(bloco))
	add_child(Ui.enche(lado, 1.18))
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
			bloco.add_child(Ui.escolha(PARTES, est.get("tipo", 0), func(i): est.tipo = i; _monta(), 15, true))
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
	_lembra()
	var idade: int = mini(95, d.idade + est.get("passo", 0) * 20)
	prova.text = "%d anos   /   %d cm   /   %d kg   /   %d" % [idade, d.ficha.altura, d.ficha.peso, ano + idade - d.idade]
	Ui.limpar(foto)
	foto.add_child(estudo(d, idade))


## Cada parada de mão vira um passo do desfazer: arrastar um controle conta como uma mudança só.
func _lembra() -> void:
	var agora := Visual.de(d)
	if not est.has("visto"): est.merge({"visto": agora, "antes": [], "depois": [], "quando": 0}, true)
	if hash(agora) != hash(est.visto):
		var t := Time.get_ticks_msec()
		if t - int(est.quando) > 700: est.antes.append(est.visto)
		if est.antes.size() > 60: est.antes.pop_front()
		est.depois.clear()
		est.quando = t
		est.visto = agora
	desfaz.disabled = est.antes.is_empty()
	refaz.disabled = est.depois.is_empty()


func _volta(para: int) -> void:
	var de: Array = est.antes if para < 0 else est.depois
	if de.is_empty(): return
	(est.depois if para < 0 else est.antes).append(est.visto)
	est.visto = de.pop_back()
	est.quando = 0
	veste(est.visto)


func veste(v: Dictionary) -> void:
	d.ficha = v.ficha.duplicate(true)
	d.roupa = v.roupa
	_monta()
	_preview()


## O rosto e o corpo são renderizações independentes da mesma ficha congelada, inclusive durante o arrasto.
static func estudo(dados: Dictionary, idade: int) -> Control:
	var ficha: Dictionary = dados.ficha.duplicate(true)
	var pose: Dictionary = ficha.get_or_add("retrato", {})
	pose.merge({"expr": "charme", "pose": "uma_mao"})
	var dados_corpo := {"idade": idade, "roupa": dados.roupa, "expr": pose.expr}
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
		if busto.get_width() > 8:   # a foto cobre o quadro inteiro, abaixo da faixa do título
			var quadro := Rect2(0, 30, dir, a.y - 30)
			var t := busto.get_size()
			var k := maxf(quadro.size.x / t.x, quadro.size.y / t.y)
			var pega := quadro.size / k
			c.draw_texture_rect_region(busto, quadro, Rect2(Vector2((t.x - pega.x) * 0.5, (t.y - pega.y) * 0.3), pega))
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
	v.add_child(Ui.linha([Ui.tit("Meu jeito", 26, AGUA), Ui.espaco(), Ui.rot("Até dois. Cada um soma e tira um ponto.", 15, Ui.CINZA)]))
	var jeitos: Array = d.get_or_add("jeito", [])
	var lista := Ui.grade(2, [], 8)
	for k in Fundador.JEITOS:
		var j: Array = Fundador.JEITOS[k]
		var cartao := Ui.clicavel(Ui.coluna([Ui.rot(j[0], 16, Ui.TINTA, true), Ui.rot(j[3], 14, Ui.CINZA, false, true),
			Ui.rot("+1 %s   ·   −1 %s" % [Fundador.COMPETENCIAS[j[1]], Fundador.COMPETENCIAS[j[2]]], 13, AGUA, false, true)], 3), _troca_jeito.bind(k), k in jeitos, 10, Ui.BOTAO)
		lista.add_child(Ui.cresce(cartao))
	v.add_child(lista)
	v.add_child(Ui.separador())
	v.add_child(Ui.linha([item("Rede de contatos", opcao(d, "contato", Fundador.CONTATOS, Fundador.CONTATOS)), item("Mentoria fictícia", campo(d, "mentor", 48))]))
	v.add_child(Ui.rot("Agentes facilitam convites. Exibidores abrem uma parceria. Quem vem da montagem identifica trechos de ritmo fraco.", 15, AGUA, false, true))
	return v


func _traco(k: String, txt: String, minimo := -1.0, maximo := 1.0, passo := 0.05, alvo := {}) -> Control:
	var f: Dictionary = alvo if not alvo.is_empty() else d.ficha
	var valor := Ui.larg(Ui.ao_lado(Ui.rot(str(snappedf(f.get(k, 0.0), passo)), 14, AGUA)), 44) as Label
	var slider := Ui.desliza(f.get(k, 0.0), minimo, maximo, passo, func(x):
		f[k] = x
		valor.text = str(snappedf(x, passo))
		_preview())
	return Ui.linha([Ui.larg(Ui.rot(txt, 16, Ui.TINTA, true), 194), slider, valor])


## Escolha com setas: dá para passar um por um olhando a prévia.
func _lista(k: String, txt: String, nomes: Dictionary, alvo := {}, padrao: Variant = "") -> Control:
	var f: Dictionary = alvo if not alvo.is_empty() else d.ficha
	var ks := nomes.keys()
	var i := maxi(0, ks.find(f.get(k, padrao)))
	var por := func(n: int):
		f[k] = ks[posmod(n, ks.size())]
		_monta()
		_preview()
	var o := Ui.opcoes(nomes.values(), i, por)
	o.fit_to_longest_item = false
	o.clip_text = true
	o.custom_minimum_size.x = 150
	return item(txt, Ui.linha([Ui.bot("‹", func(): por.call(i - 1)), Ui.cresce(o), Ui.bot("›", func(): por.call(i + 1))], 5))


## Amostras e cor livre. Com vazio, a primeira amostra devolve a cor de fábrica.
func _cor(k: String, txt: String, amostras: Array, padrao: String, vazio := "") -> Control:
	var atual_: String = str(d.ficha.get(k, ""))
	var usa: Color = Color(Fisico.CABELO.get(atual_, Fisico.OLHOS.get(atual_, atual_))) if atual_ else Color(padrao)
	var h := Ui.fluxo([], 5)
	if vazio:
		var b := Ui.bot(vazio, func(): d.ficha[k] = ""; _monta(); _preview())
		Ui.marca(b, atual_ == "")
		h.add_child(b)
	for c in amostras:
		var b := Ui.bot("", func(): d.ficha[k] = c; _monta(); _preview())
		b.custom_minimum_size = Vector2(32, 32)
		b.tooltip_text = "#" + c
		for e in ["normal", "hover", "pressed"]:
			var s := Ui.caixa(Color(c), 4, 2, Ui.TINTA if atual_ and usa.is_equal_approx(Color(c)) else Ui.BORDA)
			if atual_ and usa.is_equal_approx(Color(c)): s.set_border_width_all(3)
			b.add_theme_stylebox_override(e, s)
		h.add_child(b)
	var livre := ColorPickerButton.new()
	livre.color = usa
	livre.edit_alpha = false
	livre.text = "Outra"
	livre.custom_minimum_size = Vector2(76, 32)
	livre.tooltip_text = "Escolher qualquer cor"
	livre.color_changed.connect(func(c): d.ficha[k] = c.to_html(false); _preview())
	h.add_child(livre)
	return item(txt, h)


func _troca_jeito(k: String) -> void:
	var v: Array = d.jeito
	if k in v: v.erase(k)
	else:
		if v.size() >= 2: v.pop_front()
		v.append(k)
	_monta()


static func roupas_de(ano: int) -> Array:
	var roupas := ["terno", "terno_cinza", "terno_risca", "colete", "camisa", "smoking", "vestido", "gala", "sobretudo", "hanbok", "sari", "quimono"]
	if ano < 1940: roupas += ["melindrosa", "epoca_m", "epoca_f"]
	if ano >= 1940: roupas += ["blazer", "xadrez", "vestido_flor", "couro"]
	if ano >= 1960: roupas += ["executiva", "polo", "camiseta", "moletom"]
	return Moda.disponiveis(ano) + roupas


func _aparencia() -> Control:
	var v := Ui.coluna([], 17)
	match int(est.get("tipo", 0)):
		0: _modelos(v)
		1:
			for args in [["altura", "Altura em cm", 140, 215, 1], ["peso", "Peso em kg", 42, 145, 1], ["fem", "Silhueta", 0, 1],
				["musculo", "Musculatura", 0, 1], ["dorso","Ombros"], ["busto","Busto e tórax"], ["cintura","Cintura"], ["quadril","Quadris e glúteos"], ["pernas","Coxas e panturrilhas"], ["pele", "Tom de pele", 0, 1], ["subtom", "Subtom de pele"],
				["gris_ini", "Primeiros fios brancos", 18, 80, 1], ["calv_ini", "Início das entradas", 20, 99, 1], ["calv_vel", "Avanço das entradas", 0, 2]]:
				v.add_child(_traco.callv(args))
		2:
			v.add_child(_cor("olhos", "Cor dos olhos", CORES_OLHO, "633f20"))
			v.add_child(_cor("olhos2", "Um olho de cada cor", CORES_OLHO, "633f20", "Iguais"))
			for k in TRACOS: v.add_child(_traco(k, TRACOS[k]))
			v.add_child(_traco("furo", "Furo no queixo", 0, 1))
			v.add_child(_traco("covinha", "Covinhas ao sorrir", 0, 1))
		3:
			var cortes := {}
			for k in Cabelo.ESTILOS:
				if k == d.ficha.cabelo or (ano >= Cabelo.ESTILOS[k].e[0] and ano <= Cabelo.ESTILOS[k].e[1]): cortes[k] = CORTES.get(k, String(k).capitalize())
			v.add_child(_lista("cabelo", "Penteados de %d · %d" % [ano, cortes.size()], cortes))
			v.add_child(_lista("textura", "Textura", {0: "Liso", 1: "Ondulado", 2: "Cacheado", 3: "Crespo"}, {}, 0))
			v.add_child(_cor("cor", "Cor do cabelo", CORES_CABELO, "33231b"))
			v.add_child(_cor("mecha", "Mechas", CORES_CABELO, "e7cf9c", "Sem"))
			v.add_child(_lista("barba", "Barba e bigode", Marcas.BARBAS))
		4:
			v.add_child(_traco("batom", "Batom", 0, 1))
			v.add_child(_cor("batom_cor", "Cor do batom", CORES_BOCA, "a8323c"))
			v.add_child(_traco("sombra", "Sombra", 0, 1))
			v.add_child(_cor("sombra_cor", "Cor da sombra", CORES_TRACO, "5a3a3a"))
			v.add_child(_traco("delineado", "Delineado", 0, 1))
			v.add_child(_cor("delineado_cor", "Cor do delineado", CORES_TRACO, "15100f"))
			v.add_child(_traco("blush", "Blush", 0, 1))
			v.add_child(_cor("blush_cor", "Cor do blush", CORES_BOCA, "d4596a"))
			v.add_child(_traco("iluminador", "Iluminador", 0, 1))
		5:
			v.add_child(_traco("sardas", "Sardas", 0, 1))
			v.add_child(_traco("pintas", "Pintas", 0, 8, 1))
			v.add_child(_traco("vitiligo", "Vitiligo", 0, 1))
			v.add_child(_lista("cicatriz", "Cicatriz", Marcas.CICATRIZES))
			v.add_child(_lista("tatu_rosto", "Tatuagem no rosto", Marcas.TATU_ROSTO))
			v.add_child(_lista("tatu_pescoco", "Tatuagem no pescoço", Marcas.TATU_PESCOCO))
			v.add_child(_cor("tatu_cor", "Tinta da tatuagem", CORES_TRACO, "20303c"))
			v.add_child(_lista("piercing", "Piercing", Marcas.PIERCINGS))
		6: _roupa(v)
		7:
			v.add_child(_lista("oculos", "Óculos", Marcas.OCULOS))
			v.add_child(_cor("oculos_cor", "Armação", CORES_PANO, "2a2420", "Do modelo"))
			v.add_child(_cor("lente", "Lente colorida", ["c8742c", "3a6f9a", "7a4a8a", "3f8a5a", "c04a5a", "d9b84a"], "c8742c", "Da armação"))
			v.add_child(_lista("chapeu", "Chapéu e cabeça", Marcas.CHAPEUS))
			v.add_child(_cor("chapeu_cor", "Cor do chapéu", CORES_PANO, "3a2a20"))
			v.add_child(_lista("colar", "Colar", Marcas.COLARES))
			v.add_child(_lista("metal", "Metal das joias", {"ouro": "Ouro", "prata": "Prata", "rose": "Ouro rosé", "preto": "Aço preto"}, {}, "ouro"))
			v.add_child(_cor("pedra", "Pedra do pingente", ["2f7fa6", "a3243b", "2f8a5a", "7a4aa0", "e0a83c", "e8eef2"], "2f7fa6"))
			v.add_child(_lista("brinco", "Brincos", {0: "Sem", 1: "Pequenos", 2: "Longos"}, {}, 0))
			v.add_child(_lista("adereco", "Do ofício e do inverno", Marcas.ADERECOS))
			v.add_child(_cor("adereco_cor", "Cor do adereço", CORES_PANO, "a83240"))
		8:
			var r: Dictionary = d.ficha.get_or_add("retrato", {})
			r.merge({"expr": "charme", "pose": "uma_mao"})
			v.add_child(_lista("expr", "Expressão", EXPRESSOES, r))
			v.add_child(_lista("pose", "Pose de corpo inteiro", POSES, r))
			v.add_child(_lista("cena", "Luz", CENAS, r, "retrato"))
			var fundos := {}
			for i in Figurino.Identidade.NOMES.size(): fundos[i] = Figurino.Identidade.NOMES[i]
			if r.has("fundo"): r.fundo = int(r.fundo)
			v.add_child(_lista("fundo", "Fundo da foto", fundos, r, 0))
			for x in [["vira", "Giro do rosto", -34, 34], ["ergue", "Queixo", -8, 8], ["pende", "Cabeça de lado", -9, 9]]: v.add_child(_traco(x[0], x[1], x[2], x[3], 1, r))
			v.add_child(Ui.rot("Esta é a foto que aparece nas suas telas, nas notícias e nas capas de revista do jogo.", 15, Ui.CINZA, false, true))
	var g := func(so: String):
		var gerador := RandomNumberGenerator.new()
		gerador.randomize()
		var novo := Fisico.sortear(gerador, {"ano": ano} if so != "estilo" else {"ano": ano, "fem": d.ficha.fem})
		if so == "estilo": _estilo_novo(gerador, novo)
		else:
			for k in ["retrato", "traje"] + Visual.ESTILO.keys():
				if d.ficha.has(k): novo[k] = d.ficha[k]
			d.ficha = novo
		_monta()
		_preview()
	v.add_child(Ui.linha([Ui.bot_ic("dado", g.bind("rosto"), "Rosto e corpo novos. Roupa, acessórios e pose continuam", 18, "Outro rosto e corpo"),
		Ui.bot_ic("dado", g.bind("estilo"), "Cabelo, roupa e acessórios novos. O rosto continua", 18, "Outro estilo"), Ui.espaco()], 10))
	return v


## Estilo sorteado sem mexer em rosto, corpo e pele.
func _estilo_novo(r: RandomNumberGenerator, novo: Dictionary) -> void:
	var de := func(v: Array) -> Variant: return v[r.randi() % v.size()]
	var f: Dictionary = d.ficha
	f.merge(Visual.ESTILO, true)
	f.erase("traje")
	f.cabelo = Cabelo.sortear(r, float(f.fem), int(f.get("textura", 0)), ano)
	f.cor = de.call(CORES_CABELO.slice(0, 11) if r.randf() < 0.8 else CORES_CABELO)
	if f.fem < 0.5: f.barba = novo.barba
	if r.randf() < 0.45: f.oculos = de.call(Marcas.OCULOS.keys().slice(1))
	if r.randf() < 0.25: f.merge({"chapeu": de.call(["fedora", "palha", "coco", "bone", "gorro", "cowboy"]), "chapeu_cor": de.call(CORES_PANO)}, true)
	if r.randf() < 0.35: f.colar = de.call(Marcas.COLARES.keys().slice(1))
	if r.randf() < 0.3: f.merge({"adereco": de.call(Marcas.ADERECOS.keys().slice(1)), "adereco_cor": de.call(CORES_PANO)}, true)
	if r.randf() < 0.2: f.mecha = de.call(CORES_CABELO)
	f.metal = de.call(Marcas.METAIS.keys())
	f.retrato = {"expr": de.call(["charme", "neutro", "sorriso", "serio", "determinado"]), "pose": de.call(["uma_mao", "parado", "relaxado", "cintura", "cruzados", "queixo"]), "cena": de.call(["retrato", "estudio", "drama", "quente"]),
		"fundo": r.randi() % Figurino.Identidade.NOMES.size(), "vira": r.randi_range(-22, 22)}
	d.roupa = de.call(roupas_de(ano))


func _modelos(v: VBoxContainer) -> void:
	v.add_child(Ui.rot("Um clique veste o estilo inteiro. O rosto e o corpo continuam os seus, e o Desfazer volta atrás.", 15, Ui.CINZA, false, true))
	var g := Ui.grade(4, [], 10)
	for x in Visual.modelos(ano): g.add_child(_cartao(x[0], Visual.modelo(d, x, ano)))
	v.add_child(g)
	v.add_child(Ui.separador())
	var meus := Visual.guardados()
	v.add_child(Ui.linha([Ui.tit("Meus visuais", 26, AGUA), Ui.espaco(), Ui.bot_ic("mais", func():
		var n := 1
		while meus.any(func(m): return m.nome == "Visual %d" % n): n += 1
		legenda_aviso(Visual.guarda("Visual %d" % n, d))
		_monta(), "Ficam guardados no computador e servem em qualquer carreira", 17, "Guardar este visual")]))
	if meus.is_empty(): v.add_child(Ui.rot("Nenhum guardado ainda. São %d lugares, disponíveis em todas as partidas." % Visual.LUGARES, 15, Ui.CINZA, false, true))
	else:
		var h := Ui.grade(4, [], 10)
		for x in meus:
			var roupa: String = x.roupa if x.roupa in roupas_de(ano) else Visual.roupa_no_ano("camisa", ano)
			h.add_child(Ui.coluna([_cartao(x.nome, {"ficha": x.ficha, "roupa": roupa}), Ui.bot("Apagar", func(): legenda_aviso(Visual.apaga(x.nome)); _monta())], 4))
		v.add_child(h)


func legenda_aviso(t: String) -> void:
	if t: prova.text = t


func _cartao(nome: String, visual: Dictionary) -> Control:
	var tex := Fabrica.busto(visual.ficha, {"idade": d.idade, "roupa": visual.roupa, "expr": visual.ficha.get("retrato", {}).get("expr", "charme")}, 180, 216, "retrato")
	var im := TextureRect.new()
	im.texture = tex
	im.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	im.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	im.custom_minimum_size = Vector2(126, 152)
	im.mouse_filter = MOUSE_FILTER_IGNORE
	return Ui.cresce(Ui.clicavel(Ui.coluna([im, Ui.corta(Ui.rot(nome, 14, Ui.TINTA, true))], 5), veste.bind(visual), false, 5, Ui.BOTAO))


func _roupa(v: VBoxContainer) -> void:
	var roupas := roupas_de(ano)
	var base: String = d.roupa.get_slice("~", 0)
	if base not in roupas: roupas.append(base)
	var nomes := {}
	for k in roupas: nomes[k] = Moda.nome(k)
	var i := roupas.find(base)
	var por := func(n: int):
		d.roupa = roupas[posmod(n, roupas.size())]
		d.ficha.erase("traje")
		_monta()
		_preview()
	var o := Ui.opcoes(nomes.values(), i, por)
	o.fit_to_longest_item = false
	o.clip_text = true
	v.add_child(item("Guarda-roupa de %d · %d peças" % [ano, roupas.size()], Ui.linha([Ui.bot("‹", func(): por.call(i - 1)), Ui.cresce(o), Ui.bot("›", func(): por.call(i + 1))], 5)))
	var original := Moda.modelo(base)
	var traje: Dictionary = d.ficha.get("traje", {})
	var muda := func(k: String, valor: String):
		var t: Dictionary = d.ficha.get("traje", {"de": base})
		t[k] = valor
		d.ficha.traje = t
		_preview()
	for x in [["c1", "Peça principal"], ["c2", "Segunda cor"], ["c3", "Camisa e detalhe"]]:
		var h := Ui.fluxo([], 5)
		var cor := Color(str(traje.get(x[0], original.get(x[0], "888888"))))
		for c in CORES_PANO:
			var b := Ui.bot("", func(): muda.call(x[0], c); _monta())
			b.custom_minimum_size = Vector2(32, 32)
			b.tooltip_text = "#" + c
			for e in ["normal", "hover", "pressed"]:
				var s := Ui.caixa(Color(c), 4, 2, Ui.TINTA if cor.is_equal_approx(Color(c)) else Ui.BORDA)
				if cor.is_equal_approx(Color(c)): s.set_border_width_all(3)
				b.add_theme_stylebox_override(e, s)
			h.add_child(b)
		var livre := ColorPickerButton.new()
		livre.color = cor
		livre.edit_alpha = false
		livre.custom_minimum_size = Vector2(76, 32)
		livre.tooltip_text = "Escolher qualquer cor"
		livre.color_changed.connect(func(c): muda.call(x[0], c.to_html(false)))
		h.add_child(livre)
		v.add_child(item(x[1], h))
	if original.has("moda"):
		var pes := Moda.PES.keys()
		var pe: String = traje.get("pe", "auto")
		var op := Ui.opcoes(Moda.PES.values(), maxi(0, pes.find(pe)), func(n):
			if n == 0: muda.call("pe", str(original.get("pe", "")))
			else: muda.call("pe", pes[n]))
		v.add_child(item("Calçado", op))
	var volta := Ui.bot("Cores originais", func(): d.ficha.erase("traje"); _monta(); _preview())
	volta.disabled = traje.is_empty()
	v.add_child(Ui.linha([volta, Ui.espaco()]))
