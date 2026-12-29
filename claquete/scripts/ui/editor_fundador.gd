class_name EditorFundador
extends VBoxContainer
## A mesa onde a pessoa ganha rosto, passado e temperamento. Só altera o rascunho: nada aqui avança o relógio ou gasta dinheiro.
## O espelho fica de fora e escuta os sinais.

signal mudou                    ## aparência, roupa, idade ou expressão: o espelho pede outra imagem
signal olha(inteiro: bool)      ## a aba pede o corpo todo ou só o rosto

const MARFIM := Color("f3e5cc")
const AGUA := Color("92d7c9")
const ABAS := [["comeco", "Começo"], ["pessoa", "Pessoa"], ["rosto", "Rosto"], ["cabelo", "Cabelo"], ["corpo", "Corpo"], ["roupa", "Roupa"], ["historia", "História"], ["jeito", "Jeito"], ["talentos", "Talentos"]]
const FORMAS := [["Contorno", {"cab_larg": "Largura do rosto", "testa_alt": "Testa", "zigoma": "Maçãs do rosto", "bochecha": "Bochechas", "mandibula": "Mandíbula", "queixo_larg": "Largura do queixo", "queixo_alt": "Altura do queixo", "orelha": "Orelhas"}],
	["Olhos", {"olho_tam": "Tamanho", "olho_abre": "Abertura", "olho_dist": "Distância", "olho_giro": "Inclinação", "palpebra": "Pálpebra", "sob_esp": "Sobrancelha grossa", "sob_alt": "Sobrancelha alta", "sob_arco": "Arco da sobrancelha"}],
	["Nariz", {"nariz_larg": "Largura", "nariz_comp": "Comprimento", "nariz_ponte": "Ponte", "nariz_ponta": "Ponta", "nariz_arreb": "Arrebitado"}],
	["Boca", {"boca_larg": "Largura", "boca_alt": "Altura", "labio_sup": "Lábio de cima", "labio_inf": "Lábio de baixo", "labio_arco": "Arco do lábio"}]]
const DICAS := {"leitura": "Avalia melhor os textos.", "criatividade": "Inventa e interpreta melhor.", "direcao": "Mais visão e técnica no set.", "negociacao": "Reduz os cachês pedidos.",
	"financas": "Barateia a formação.", "lideranca": "Mais carisma e equipe pronta.", "descoberta": "Erra menos ao ver talentos.", "marketing": "Prevê o apelo popular."}
const NOMES_CABELO := {"raspado": "Raspado", "militar": "Militar", "social": "Social", "lado": "Risca ao lado", "lambido": "Brilhantina", "tras": "Para trás", "topete": "Topete", "pompadour": "Pompadour", "espetado": "Espetado",
	"cesar": "César", "franja_k": "Franja lisa", "cortina_k": "Cortina", "tigela": "Tigela", "moicano": "Moicano", "mullet": "Mullet", "cacheado_curto": "Cachos baixos", "crespo_curto": "Crespo curto", "black": "Black power",
	"black_medio": "Black médio", "nago": "Tranças nagô", "dreads": "Dreads", "medio_m": "Até o queixo", "longo_m": "Comprido solto", "coque_m": "Coque samurai", "calvo": "Calvície", "melindrosa": "Melindrosa",
	"ondas_20": "Ondas marcadas", "diva_40": "Diva dos 40", "rolinhos": "Rolinhos", "capacete_60": "Capacete", "longo_70": "Liso dos 70", "farrah": "Escovado", "permanente": "Permanente", "longo_liso": "Longo liso",
	"longo_lado": "Longo de lado", "longo_ondas": "Longo ondulado", "longo_cachos": "Longo cacheado", "hime": "Corte reto", "franja_veu": "Franja véu", "medio": "Médio", "chanel": "Chanel", "chanel_franja": "Chanel e franja",
	"pixie": "Pixie", "cachos_curtos": "Cachos curtos", "rabo": "Rabo de cavalo", "coque": "Coque", "coque_alto": "Coque alto", "trancas": "Tranças", "box": "Box braids", "crespo_medio": "Crespo médio"}
const REGIOES := {"": "Qualquer lugar", "norte_europa": "Norte da Europa", "sul_europa": "Sul da Europa", "leste_asia": "Leste da Ásia", "sudeste_asia": "Sudeste da Ásia", "sul_asia": "Sul da Ásia",
	"oriente_medio": "Oriente Médio", "africa": "África", "america_latina": "América Latina", "america_norte": "América do Norte"}
const PORTES := [["Miúdo", -12, 20.0, 0.1], ["Esguio", 4, 18.8, 0.1], ["Médio", 0, 23.0, 0.25], ["Atlético", 3, 23.6, 0.75], ["Forte", 5, 28.0, 0.9], ["Cheio", 0, 31.0, 0.15], ["Largo", -2, 36.0, 0.2], ["Alto", 16, 22.6, 0.3]]
const JEITOS := {"charme": "Charme", "sorriso": "Sorriso", "riso": "Riso solto", "neutro": "Sereno", "serio": "Sério", "determinado": "Decidido"}
const CORES_CARTA := {"cineclube": "7a2438", "set": "8a5a1c", "palco": "6a2a78", "caderno": "2f5a4a", "contas": "33415e", "agenda": "8a3a22", "aposta": "9a2320", "mala": "1f5a78"}
var d := {}
var ano := 2027
var est := {}
var so := []                    ## abas à vista; vazio mostra todas
var _rola: ScrollContainer
var _pedido := false


static func novo(dados: Dictionary, a: int, estado: Dictionary, abas := []) -> EditorFundador:
	var x := EditorFundador.new()
	x.d = dados
	x.ano = a
	x.est = estado
	x.so = abas
	return x


## Espelho e mesa lado a lado, para usar fora do camarim da criação.
static func com_espelho(dados: Dictionary, a: int, estado: Dictionary, abas := []) -> Control:
	var e := novo(dados, a, estado, abas)
	var q := Espelho.novo(dados, a)
	e.mudou.connect(q.mostra)
	e.olha.connect(func(x): q.inteiro = x; q.mostra())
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
	var a: String = est.get("aba_pessoa", so[0] if so else "comeco")
	return a if not so or a in so else so[0]


func _monta() -> void:
	if is_instance_valid(_rola): est["rolou_" + str(_rola.name)] = _rola.scroll_vertical
	Ui.limpar(self)
	var aba := _aba()
	var v := ABAS.filter(func(x): return not so or x[0] in so)
	var guias := Ui.guias(v, aba, func(k):
		est.aba_pessoa = k
		Sons.toque("passa")
		_monta())
	for b in guias.get_children(): b.add_theme_font_size_override("font_size", 15)
	add_child(guias)
	var c: Control = call("_" + aba)
	var fixo: Control = c.get_meta("fixo") if c.has_meta("fixo") else null
	if fixo: add_child(fixo)
	_rola = Ui.rola(c)
	_rola.name = aba + str(est.get("sub_" + aba, ""))
	_rola.follow_focus = true
	add_child(_rola)
	if c.has_meta("pe"): add_child(c.get_meta("pe"))
	_rola.set_deferred("scroll_vertical", int(est.get("rolou_" + str(_rola.name), 0)))
	olha.emit.call_deferred(aba == "corpo" or (aba == "roupa" and est.get("sub_roupa", "roupa") == "roupa"))


## Muda a aparência sem refazer a página: o controle arrastado continua na mão.
func _mexeu() -> void:
	if _pedido: return
	_pedido = true
	(func(): _pedido = false; mudou.emit()).call_deferred()


func _escolheu(fn: Callable) -> void:
	fn.call()
	Sons.toque("escolhe")
	_mexeu()
	_monta()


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
	f.semente = absi(hash(f))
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
	q.custom_minimum_size = Vector2(260, 245)
	return q


## Miniatura desenhada pelo motor com a cara de quem está sendo criado.
func _amostra(tex: Texture2D, tam: Vector2, txt: String, sim: bool, acao: Callable, fundo := Color("4a2430")) -> Control:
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


func _pastilhas(opcoes: Dictionary, atual: Variant, acao: Callable) -> Control:
	var f := Ui.fluxo([], 6)
	for k in opcoes:
		var b := Button.new()
		b.flat = true
		b.custom_minimum_size = Vector2(32, 32)
		b.tooltip_text = String(k).capitalize().to_lower() if k is String else str(k)
		b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		var cor := Color(opcoes[k])
		var sim: bool = k == atual
		b.draw.connect(func():
			var m := b.size * 0.5
			if sim: b.draw_arc(m, 15.0, 0, TAU, 40, Ui.AMARELO, 2.5, true)
			b.draw_circle(m, 11.5, Color(0, 0, 0, 0.4))
			b.draw_circle(m, 10.5, cor)
			b.draw_circle(m + Vector2(-3, -4), 3.0, Color(1, 1, 1, 0.25))
			if b.is_hovered() and not sim: b.draw_arc(m, 14.0, 0, TAU, 40, Color(1, 1, 1, 0.55), 1.5, true))
		b.pressed.connect(func(): acao.call(k))
		f.add_child(b)
	return f


func _regua(k: String, txt: String, minimo := -1.0, maximo := 1.0, passo := 0.05, unidade := "") -> Control:
	if not d.ficha.has(k): d.ficha[k] = 0.0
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
	if alto > 0.0: p.custom_minimum_size.y = alto
	return Ui.cresce(p)


# ---------------------------------------------------------------- começo: pontos de partida

func _comeco() -> Control:
	var g := Ui.grade(4, [], 10)
	for k in Vivencia.ARQUETIPOS:
		var A: Array = Vivencia.ARQUETIPOS[k]
		var sim: bool = d.get("arquetipo", "") == k
		var foto := PanelContainer.new()
		foto.add_theme_stylebox_override("panel", Ui.caixa(Color(CORES_CARTA[k]), 4, 0))
		foto.custom_minimum_size.y = 152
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
		p.custom_minimum_size.y = 274
		g.add_child(Ui.cresce(p))
	var fala := Ui.rot("Um clique muda a roupa, o passado, o temperamento e a ambição. O rosto e o nome continuam os seus. Depois, as outras abas ajustam cada detalhe.", 14, Ui.CINZA, false, true)
	return Ui.coluna([fala, g], 12)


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
	var sub := _subguias("rosto", [["rostos", "Escolher um rosto"], ["ajuste", "Ajustar os traços"]], "rostos")
	if est.get("sub_rosto", "rostos") == "ajuste":
		var v := Ui.coluna([], 14)
		var tons := {}
		for i in Fisico.PELE.size(): tons[i] = Fisico.PELE[i]
		v.add_child(Ui.linha([item("Tom de pele", _pastilhas(tons, roundi(d.ficha.pele * 9.0), func(i): _escolheu(func(): d.ficha.pele = i / 9.0))),
			item("Cor dos olhos", _pastilhas(Fisico.OLHOS, d.ficha.olhos, func(k): _escolheu(func(): d.ficha.olhos = k)))], 16))
		v.add_child(Ui.linha([_regua("subtom", "Subtom, frio a quente"), _regua("sardas", "Sardas", 0.0, 1.0)], 22))
		for bloco in FORMAS:
			var g := Ui.grade(2, [], 8)
			g.add_theme_constant_override("h_separation", 22)
			for k in bloco[1]: g.add_child(_regua(k, bloco[1][k]))
			v.add_child(Ui.coluna([Ui.sobretitulo(bloco[0], Ui.destaque, 12), g], 6))
		v.set_meta("fixo", sub)
		return v
	if not est.has("rostos"): _novos_rostos(true)
	var g := Ui.grade(5, [], 7)
	for f in est.rostos:
		var x: Dictionary = f.duplicate(true)
		x.semente = absi(hash(x))
		g.add_child(_amostra(Espelho.rosto(x, _idade(), d.roupa, d.get("jeito", ""), 236, 264, "cara"), Vector2(142, 158), "", f == d.ficha, func(): _escolheu(func(): d.ficha = f.duplicate(true))))
	var regioes := REGIOES.keys()
	var lugar := Ui.opcoes(regioes.map(func(k): return REGIOES[k]), regioes.find(est.get("regiao", "")), func(i): est.regiao = regioes[i]; _novos_rostos(false); _monta())
	lugar.tooltip_text = "De onde vêm os rostos sorteados"
	g.set_meta("fixo", Ui.coluna([sub, Ui.linha([Ui.bot_ic("pessoas", func(): _novos_rostos(true); _monta(), "Pequenas mudanças a partir do rosto escolhido", 16, "Parecidos com este"),
		Ui.bot_ic("dado", func(): _novos_rostos(false); _monta(), "Quinze pessoas sem parentesco", 16, "Outras pessoas"), lugar], 8)], 8))
	return g


# ---------------------------------------------------------------- cabelo

func _cabelo() -> Control:
	var modo: String = est.get("sub_cabelo", "corte")
	var sub := _subguias("cabelo", [["corte", "Corte"], ["barba", "Barba"], ["tempo", "Com o tempo"]], "corte")
	var cor := _pastilhas(Fisico.CABELO, d.ficha.cor, func(k): _escolheu(func(): d.ficha.cor = k))
	if modo == "tempo":
		var v := Ui.coluna([Ui.rot("Quando a cabeça muda. Use +20 e +40 anos, embaixo do espelho, para ver o resultado.", 14, Ui.CINZA, false, true),
			_regua("gris_ini", "Primeiros fios brancos", 18, 80, 1, " anos"), _regua("gris_vel", "Velocidade", 0.2, 2.0, 0.1), Ui.separador(),
			_regua("calv_ini", "Início das entradas", 20, 99, 1, " anos"), _regua("calv_vel", "Avanço das entradas", 0.0, 2.0, 0.1)], 16)
		v.set_meta("fixo", sub)
		return v
	var g := Ui.grade(6, [], 6)
	if modo == "barba":
		for k in ["", "rala", "curta", "cheia", "cavanhaque", "bigode"]:
			g.add_child(_amostra(Espelho.rosto(_ficha({"barba": k}), _idade(), d.roupa, "neutro", 200, 230, "cara"), Vector2(114, 130), {"": "Sem barba"}.get(k, String(k).capitalize()), d.ficha.barba == k, func(): _escolheu(func(): d.ficha.barba = k)))
	else:
		for k in Cabelo.ESTILOS:
			var e: Array = Cabelo.ESTILOS[k].e
			if k != d.ficha.cabelo and (ano < e[0] or ano > e[1]): continue
			g.add_child(_amostra(Espelho.rosto(_ficha({"cabelo": k}), _idade(), d.roupa, "neutro", 200, 230, "cara"), Vector2(114, 130), NOMES_CABELO.get(k, String(k).capitalize()), d.ficha.cabelo == k, func(): _escolheu(func(): d.ficha.cabelo = k)))
	var fios := Ui.linha([], 6)
	for i in 4:
		var b := Ui.bot(["Liso", "Ondulado", "Cacheado", "Crespo"][i], func(): _escolheu(func(): d.ficha.textura = i))
		b.add_theme_font_size_override("font_size", 14)
		Ui.marca(b, int(d.ficha.textura) == i)
		fios.add_child(b)
	g.set_meta("fixo", Ui.coluna([Ui.linha([sub, Ui.espaco(), fios], 8), cor], 8))
	return g


# ---------------------------------------------------------------- corpo

func _corpo() -> Control:
	var base := lerpf(176.0, 163.0, d.ficha.fem)
	var fila := Ui.linha([], 6)
	for p in PORTES:
		var alt := roundf(base + p[1])
		var medidas := {"altura": alt, "peso": roundf(p[2] * pow(alt / 100.0, 2.0)), "musculo": p[3]}
		var sim: bool = absf(d.ficha.altura - alt) < 1.0 and absf(d.ficha.peso - medidas.peso) < 1.0
		fila.add_child(_amostra(Espelho.corpo(_ficha(medidas), _idade(), d.roupa), Vector2(80, 300), p[0], sim, func(): _escolheu(func(): d.ficha.merge(medidas, true))))
	var g := Ui.grade(2, [], 13)
	g.add_theme_constant_override("h_separation", 22)
	for x in [["altura", "Altura", 140, 215, 1, " cm"], ["peso", "Peso", 42, 145, 1, " kg"], ["fem", "Silhueta", 0.0, 1.0], ["musculo", "Musculatura", 0.0, 1.0], ["dorso", "Ombros"], ["busto", "Busto e tórax"],
		["cintura", "Cintura"], ["quadril", "Quadril"], ["pernas", "Pernas"]]: g.add_child(_regua.callv(x))
	return Ui.coluna([Ui.rot("Um ponto de partida e o ajuste fino embaixo.", 14, Ui.CINZA), fila, Ui.separador(), g], 13)


# ---------------------------------------------------------------- roupa

func _roupa() -> Control:
	var modo: String = est.get("sub_roupa", "roupa")
	var sub := _subguias("roupa", [["roupa", "Guarda-roupa de %d" % ano], ["oculos", "Óculos"], ["chapeu", "Chapéus"], ["detalhes", "Detalhes"]], "roupa")
	var g := Ui.grade(6, [], 6)
	match modo:
		"roupa":
			var v := roupas_de(ano)
			if d.roupa not in v: v.push_front(d.roupa)
			for k in v: g.add_child(_amostra(Espelho.rosto(_ficha(), _idade(), k, d.get("jeito", ""), 220, 304, "roupa"), Vector2(114, 157), Moda.nome(k), d.roupa == k, func(): _escolheu(func(): d.roupa = k)))
		"oculos", "chapeu":
			var lista: Dictionary = {"": "Sem óculos", "redondo": "Redondo", "quadrado": "Quadrado", "aviador": "Aviador", "gatinho": "Gatinho", "escuro": "Escuro", "fino": "Fino", "tartaruga": "Tartaruga"} if modo == "oculos" else {"": "Sem chapéu", "fedora": "Fedora", "palha": "Palha", "coco": "Coco", "cowboy": "Cowboy", "cartola": "Cartola"}
			for k in lista: g.add_child(_amostra(Espelho.rosto(_ficha({modo: k}), _idade(), d.roupa, d.get("jeito", ""), 200, 230, "cara" if modo == "oculos" else "rosto"), Vector2(114, 130), lista[k], d.ficha.get(modo, "") == k, func(): _escolheu(func(): d.ficha[modo] = k)))
		"detalhes":
			for i in 3: g.add_child(_amostra(Espelho.rosto(_ficha({"brinco": i}), _idade(), d.roupa, d.get("jeito", ""), 200, 230, "cara"), Vector2(114, 130), ["Sem brinco", "Brinco pequeno", "Brinco longo"][i], int(d.ficha.get("brinco", 0)) == i, func(): _escolheu(func(): d.ficha.brinco = i)))
			var v := Ui.coluna([g, _regua("batom", "Batom", 0.0, 1.0), _regua("sombra", "Sombra", 0.0, 1.0)], 14)
			v.set_meta("fixo", sub)
			return v
	g.set_meta("fixo", sub)
	return g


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


# ---------------------------------------------------------------- jeito: temperamento e expressão

func _jeito() -> Control:
	var tr: Array = d.get("tracos", [])
	var expr := Ui.linha([], 5)
	for k in JEITOS:
		var x := _amostra(Espelho.rosto(_ficha(), _idade(), d.roupa, k, 200, 176, "cara"), Vector2(88, 78), "", d.get("jeito", "charme") == k, func(): _escolheu(func(): d.jeito = k))
		x.tooltip_text = JEITOS[k]
		expr.add_child(Ui.cresce(x))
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
	g.set_meta("fixo", Ui.coluna([Ui.linha([Ui.larg(Ui.coluna([Ui.sobretitulo("Expressão", Ui.destaque, 12), Ui.rot(JEITOS.get(d.get("jeito", "charme"), ""), 15, Ui.TINTA, true)], 2), 92), Ui.cresce(expr)], 8), Ui.separador(),
		Ui.linha([Ui.sobretitulo("Temperamento", Ui.destaque, 12), Ui.rot("%d de %d traços" % [tr.size(), Vivencia.MAX_TRACOS], 14, Ui.TINTA, true), recado], 12)], 9))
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
