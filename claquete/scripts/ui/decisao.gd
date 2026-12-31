class_name Decisao
extends Control
## Uma decisão como cena de filme: o quadro do que aconteceu, o recado no papel, os rostos de quem está nele e um ingresso por
## saída, com preço, prazo e risco à vista. Dá para guardar a decisão um instante e olhar o estúdio antes de responder.

const CORES := {"producao": "c8651b", "janela": "23708a", "campanha": "a97a16", "serie": "6a4ab0", "talento": "2c7a4c", "vida": "b8493a", "memoria": "b8493a", "rival": "b8391f", "censura": "4a5f7a", "fim": "8c1f2c",
	"favor": "9a6a14", "casal": "c0306c", "crise": "c2461a", "denuncia": "5a48b8", "cobranca": "7a4a1c"}
const NOMES := {"producao": "NO SET", "janela": "DEPOIS DAS SALAS", "campanha": "TEMPORADA DE PRÊMIOS", "serie": "TELEVISÃO", "talento": "TALENTOS DA CASA", "vida": "SUA HISTÓRIA", "memoria": "ÁLBUM", "rival": "CASA RIVAL",
	"censura": "CENSURA", "fim": "ÚLTIMA SESSÃO", "favor": "TROCA DE FAVOR", "casal": "COLUNA SOCIAL", "crise": "CRISE", "denuncia": "DENÚNCIA", "cobranca": "COBRANÇA"}
## Em que papel o recado chega: página de diário, recorte de jornal, convite, ordem do dia ou correspondência (carta, fax, e-mail).
const MEIO := {"vida": "diario", "memoria": "diario", "crise": "jornal", "casal": "jornal", "fim": "jornal", "campanha": "convite", "producao": "ordem"}
const PAPEIS := {"diario": "f6eedb", "jornal": "e9e4d6", "convite": "fbf5e6", "ordem": "f3ead6", "carta": "f3ead6"}
const AVISOS := {"custo": "a02f1e", "ganho": "23683a", "tempo": "24567a", "risco": "6a3a94"}
const ESPERA := 0.55   ## segundos sem aceitar tecla: quem estava mudando a velocidade não responde sem querer
var jogo
var p := {}
var _bilhetes: Array[Bilhete] = []
var _quadro: Fotograma
var _caixa: VBoxContainer
var _grade: GridContainer
var _meio: Control
var _k := 1.0              ## encolhe a cena inteira quando os ingressos não cabem na altura
var _olhar := 0            ## quadros até conferir se tudo coube
var _vista := 0.0     ## tempo de tela já desenhada; quadro lento conta pouco, para a tecla da fila não responder sozinha


static func abrir(j, p_: Dictionary) -> Decisao:
	var d := Decisao.new()
	d.jogo = j
	d.p = p_
	Ui.limpar(j.camada)
	j.camada.visible = true
	if j.camada.has_meta("fecha"): j.camada.remove_meta("fecha")
	j.camada.add_child(d)
	d.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	d._monta()
	return d


## O estúdio quebrou: conta o que ficou e oferece uma cópia no tempo, se houver.
static func fim(j) -> Decisao:
	var m: Mundo = j.m
	var feitos := m.meus().filter(func(f): return f.lancado >= 0)
	var txt := "Foram %d semanas no vermelho e o banco encerrou o crédito. " % Regras.banco(m)
	if feitos:
		var melhor: Dictionary = feitos.reduce(func(a, b): return a if a.bilheteria >= b.bilheteria else b)
		txt += "%s lançou %d filme%s. O mais visto foi %s, com %s no mundo." % [m.estudio.nome, feitos.size(), "s" if feitos.size() > 1 else "", melhor.titulo, m.dinheiro(melhor.bilheteria)]
	else: txt += "%s fechou antes da primeira estreia." % m.estudio.nome
	var ops := [{"t": "Voltar ao menu", "det": "A partida fica guardada como está", "custo": 0.0, "faz": j.mostrar_menu}]
	for x in Opcoes.copias(m).slice(0, 2): ops.append({"t": "Voltar no tempo", "det": x.nome, "custo": 0.0, "faz": Opcoes.voltar.bind(j, x.vaga)})
	return abrir(j, {"tipo": "fim", "titulo": "O estúdio fechou", "texto": txt, "opcoes": ops, "filme": ""})


static func assunto(q: Dictionary) -> String:
	return q.sub if q.tipo == "bastidor" else q.tipo


## Nome da ilustração em assets/vida para uma decisão.
static func arte(q: Dictionary) -> String:
	if q.get("arte", "") != "": return q.arte
	match assunto(q):
		"producao": return "e_" + q.evento
		"vida": return "m_" + q.id
		"favor": return "f_" + q.get("fav", "envelope")
		"casal": return "k_flagra"
		"crise": return "c_entrevista"
		"denuncia": return "d_teste"
		"cobranca": return "g_cobranca"
		"censura": return "g_censura"
		"rival": return "r_" + q.sub
		"janela": return "g_janela"
		"campanha": return "g_campanha"
		"serie": return "g_vender" if q.acao == "vender" else "g_renovar"
		"talento":
			for o in q.opcoes:
				if o.acao == "emprestar": return "g_emprestimo"
				if o.acao == "rever": return "g_agente"
			return "g_contrato"
		"fim": return "r_leilao"
	return "g_contrato"


# ---------------------------------------------------------------- o que cada saída põe em jogo

static func _custo(txt: String) -> Array:
	return ["dinheiro", txt, "custo"]


## Efeitos de um filme na mesa: o valor exato fica por conta do jogo, a direção não é segredo.
static func _efeitos(x: Dictionary) -> Array:
	var v := []
	if int(x.get("semanas", 0)) > 0: v.append(["calendario", "+%d semana%s" % [int(x.semanas), "s" if int(x.semanas) > 1 else ""], "tempo"])
	for k in [["q", "para o filme"], ["critica", "com a crítica"], ["publico", "com o público"], ["hype", "na expectativa"]]:
		var e: Variant = x.get(k[0], 0)
		if e is Array: v.append(["dado", "aposta " + k[1], "risco"])
		elif k[0] == "hype" and absf(float(e)) >= 2.0: v.append(["fogo", "mais expectativa" if e > 0 else "menos expectativa", "ganho" if e > 0 else "custo"])
		elif float(e) >= 1.0: v.append(["sobe", "bom " + k[1], "ganho"])
		elif float(e) <= -1.0: v.append(["desce", "pesa " + k[1], "custo"])
	return v


## Fichas e nota de uma opção: [[[ícone, texto, tom], ...], nota]
static func em_jogo(m: Mundo, q: Dictionary, o: Dictionary) -> Array:
	var v := []
	var nota := ""
	var det := String(o.get("det", ""))
	var custo: float = o.get("custo", 0.0)
	if custo > 0.0: v.append(_custo(m.dinheiro(custo) + (" a mais de cachê" if q.get("sub", "") == "assedio" else "")))
	match assunto(q):
		"producao":
			v += _efeitos(o.o)
			for k in [["rel", "a direção"], ["rel_ator", "o elenco"]]:
				if float(o.o.get(k[0], 0)) > 0.0: v.append(["aperto", k[1] + " agradece", "ganho"])
				elif float(o.o.get(k[0], 0)) < 0.0: v.append(["aperto", k[1] + " se aborrece", "custo"])
			if v.is_empty(): nota = "Sem custo e sem atraso"
		"vida":
			for t in det.split("  ·  "):
				if t.begins_with("Custa"): v.append(_custo(t.trim_prefix("Custa ")))
				elif t.begins_with("Economiza") or t.begins_with("Rende"): v.append(["dinheiro", t.to_lower().replace("us$", "US$"), "ganho"])
				elif t.begins_with("Vale"): v.append(["dado", t.to_lower().replace("us$", "US$"), "risco"])
				elif "semana" in t: v.append(["calendario", t, "tempo"])
				elif t.begins_with("+") or t.begins_with("Mais") or t.begins_with("Um nome"): v.append(["", t, "ganho"])
				elif t.begins_with("−"): v.append(["", t, "custo"])
				else: nota = t
		"janela":
			if float(o.v) > 0.0: v.append(["dinheiro", m.dinheiro(o.v), "ganho"])
			if o.has("svc"):
				v.append(["calendario", "%d meses" % roundi(o.semanas / 4.33), "tempo"])
				if o.has("bonus"):
					v.append(["dado", "bônus de " + m.dinheiro(o.bonus), "risco"])
					nota = "Bônus acima de %s em 4 semanas" % Plataformas.views(o.meta)
			elif int(o.sem) > 0: v.append(["calendario", "em %d semanas" % int(o.sem) if int(o.sem) < 100 else "em quatro anos", "tempo"])
			elif int(o.sem) == 0: nota = "Entra tudo agora"
			else: nota = det
		"campanha":
			if o.forca > 0.0: v.append(["trofeu", "pesa na votação" if o.forca > 4.0 else "ajuda na votação", "ganho"])
			nota = o.r
		"serie":
			if o.has("saldo"):
				v.append(["rolo", "%d episódios" % int(o.eps), ""])
				v.append(["dinheiro", ("sobram " if o.saldo >= 0.0 else "faltam ") + m.dinheiro(absf(o.saldo)), "ganho" if o.saldo >= 0.0 else "custo"])
				if o.has("canal"): nota = "Vai para %s, com meta de %s" % [o.canal, o.meta]
				elif o.final: nota = "Dois episódios para fechar a história"
			elif o.get("lic", 0.0) > 0.0:
				var s: Dictionary = m.series[q.serie]
				var sobra: float = o.lic * s.eps - Series.orcamento(s).total
				v.append(["dinheiro", ("sobram " if sobra >= 0.0 else "faltam ") + m.dinheiro(absf(sobra)), "ganho" if sobra >= 0.0 else "custo"])
				nota = "Paga %s por episódio. A meta é %s." % [m.dinheiro(o.lic), o.meta]
			else: nota = det.left(1).to_upper() + det.substr(1)
		"favor":
			var d := Bastidores._modelo("favores", q.fav)
			match o.faz:
				"aceitar":
					v.append(["dinheiro" if "$" in det else "sobe", det, "ganho"])
					if float(d.get("risco", 0.0)) >= 0.25: v.append(["olho", "pode vazar" if d.risco < 0.5 else "risco alto de vazar", "risco"])
					nota = "Em troca, %s" % String(q.resumo).get_slice("; em troca, ", 1)
				"limpo":
					var g: float = float(d.get("limpo_ganha", 0.0)) * m.filmes[q.filme].orcamento
					if g > 0.0: v.append(["dinheiro", m.dinheiro(g) + " para o filme", "ganho"])
					if float(d.get("limpo_hype", 0.0)) > 0.0: v.append(["fogo", "mais expectativa", "ganho"])
					nota = "Às claras, sem segredo"
				"recusar": nota = "Nada muda no filme. A relação esfria."
				"denunciar":
					v.append(["sobe", "prestígio e ética", "ganho"])
					nota = "Quem foi denunciado ainda tem amigos"
		"casal":
			v += _efeitos(o.e)
			if float(o.e.get("rel", 0)) > 0.0: v.append(["coracao", "o casal agradece", "ganho"])
			elif float(o.e.get("rel", 0)) < -1.0: v.append(["coracao", "o casal se aborrece", "custo"])
			if o.e.get("fingido", false): v.append(["olho", "pode vazar", "risco"])
			if o.e.get("promessa", false): nota = "Os dois esperam um filme juntos em até dois anos"
			elif v.is_empty(): nota = "Nada muda por enquanto"
		"crise": nota = Banco.bastidores.acoes[o.faz].desc
		"rival":
			if "%" in det: v.append(["dado", det, "risco"])
			elif o.k == "sim" and det.begins_with("Recebe"): v.append(["dinheiro", det.to_lower().replace("us$", "US$"), "ganho"])
			elif custo <= 0.0 or q.sub == "roteiro": nota = det if custo <= 0.0 else "O roteiro entra em Meus filmes"
		_:
			if float(o.get("v", 0.0)) > 0.0 and m.dinheiro(o.v) in det:
				v.append(["dinheiro", m.dinheiro(o.v), "ganho"])
				det = det.replace(m.dinheiro(o.v), "")
			elif custo > 0.0: det = det.replace(m.dinheiro(custo), "")
			det = det.strip_edges().trim_prefix(",").strip_edges()
			nota = det.left(1).to_upper() + det.substr(1)
	if custo > maxf(0.0, m.estudio.caixa) and q.tipo != "rival": v.append(["alerta", "deixa o caixa no vermelho", "custo"])
	return [v, nota]


# ---------------------------------------------------------------- a cena

func _monta() -> void:
	var m: Mundo = jogo.m
	var a := arte(p)
	var c := Color(CORES.get(assunto(p), "8c1f2c"))
	mouse_filter = MOUSE_FILTER_STOP
	_vista = 0.0
	var longe := Gravura.nova(a, 0.0, 0.0)
	longe.material = _embaca()
	add_child(longe)
	longe.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var veu := ColorRect.new()
	veu.color = Color(0.035, 0.02, 0.035, 0.66)
	veu.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(veu)
	veu.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	if Ui.cel:
		_monta_cel(m, a, c)
		return
	var meio := Control.new()
	meio.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(meio)
	_meio = meio
	_quadro = Fotograma.novo(a)
	_grade = Ui.grade(_colunas(), [], 14)
	_grade.add_theme_constant_override("v_separation", 12)
	_ingressos(m, c)
	_caixa = Ui.coluna([Ui.linha([_quadro, Ui.cresce(_recado(m, c))], 0), _grade, _pe(m)], 16)
	meio.add_child(_caixa)
	_caixa.set_anchors_preset(PRESET_CENTER)
	for l in ["left", "top", "right", "bottom"]: _caixa.set("offset_" + l, 0.0)   # do tamanho do conteúdo, nem mais nem menos
	_caixa.grow_horizontal = GROW_DIRECTION_BOTH
	_caixa.grow_vertical = GROW_DIRECTION_BOTH
	resized.connect(_encaixa)
	_grade.resized.connect(func():
		_altura()
		_olhar = 2)
	_encaixa()
	_aparece(meio)


## Celular: a cena em cima, o recado no papel por baixo dela, um ingresso por saída e o pé sempre à vista. Tudo rola junto.
func _monta_cel(m: Mundo, a: String, c: Color) -> void:
	_quadro = Fotograma.novo(a)
	_quadro.set_meta("cel_fixo", true)
	_grade = Ui.grade(1, [], 10)
	_ingressos(m, c)
	_caixa = Ui.coluna([_quadro, _recado(m, c), _grade], 12)
	_meio = Control.new()
	_meio.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_meio)
	_meio.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var r := ScrollContainer.new()
	r.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	r.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	r.size_flags_vertical = SIZE_EXPAND_FILL
	r.add_child(Ui.margem(_caixa, 0, 12, 0, 14))
	r.get_child(0).size_flags_horizontal = SIZE_EXPAND_FILL
	r.get_child(0).size_flags_vertical = SIZE_EXPAND | SIZE_SHRINK_CENTER
	var tudo := Ui.margem(Ui.coluna([r, _pe(m)], 8), Cel.MARGEM, int(Cel.topo), Cel.MARGEM, int(Cel.pe) + 10)
	_meio.add_child(tudo)
	tudo.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var ajusta := func():
		var w := minf(size.x, 560.0) - Cel.MARGEM * 2.0
		_quadro.custom_minimum_size = Vector2(0, minf(w * 0.5833 + 38.0, size.y * 0.235))
		_caixa.custom_minimum_size.x = w
		_caixa.get_parent().get_parent().scroll_horizontal = 0
		Cel.cabe(_caixa, w)
	resized.connect(ajusta)
	ajusta.call()
	_aparece(_meio)


func _ingressos(m: Mundo, c: Color) -> void:
	for i in p.opcoes.size():
		var o: Dictionary = p.opcoes[i]
		var j := em_jogo(m, p, o)
		var pode: bool = p.tipo != "rival" or o.custo <= m.estudio.caixa
		var b := Bilhete.novo(str(i + 1), o.t, j[0], j[1] if pode else "Falta dinheiro", c, _responde.bind(i), pode)
		_bilhetes.append(b)
		_grade.add_child(Ui.cresce(b))


func _aparece(meio: Control) -> void:
	Sons.toque("entra")
	if Ui.calmo or not is_inside_tree(): return
	modulate.a = 0.0
	var tw := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "modulate:a", 1.0, 0.22)
	tw.tween_method(func(v: float): meio.position.y = v, 26.0, 0.0, 0.34)


func _colunas() -> int:
	var n: int = p.opcoes.size()
	return n if n <= 4 else (3 if n <= 6 else 4)


func _encaixa() -> void:
	_k = 1.0
	_arruma()


func _arruma() -> void:
	_meio.scale = Vector2(_k, _k)
	_meio.size = size / _k
	_olhar = 2
	var w := minf(1400.0, _meio.size.x - 64.0)
	var c := _colunas()
	_caixa.custom_minimum_size.x = w
	for b in _bilhetes: b.custom_minimum_size = Vector2((w - 14.0 * (c - 1)) / c, 104.0)
	_altura()


## O quadro ocupa o que sobra depois dos ingressos, que crescem com o texto.
func _altura() -> void:
	var alto := clampf(_meio.size.y - 122.0 - maxf(104.0, _grade.size.y), 230.0, minf(520.0, _caixa.custom_minimum_size.x * 0.56 * 0.5833 + 44.0))
	_quadro.custom_minimum_size = Vector2((alto - 44.0) / 0.5833 + 20.0, alto)


## Oito ingressos com a interface grande não cabem na tela: a cena encolhe até o último aparecer inteiro.
func _process(dt: float) -> void:
	_vista += minf(dt, 0.05)
	if _olhar <= 0: return
	_olhar -= 1
	if _olhar > 0: return
	var quer := _caixa.get_combined_minimum_size().y + 20.0
	if quer <= _meio.size.y + 1.0 or _k <= 0.6: return
	_k = maxf(0.6, _k * maxf(0.8, _meio.size.y / quer))
	_arruma()


## A folha ao lado do quadro: por onde o recado chegou, título, texto e, no pé, de quem e do que se fala.
func _recado(m: Mundo, c: Color) -> Control:
	var q := assunto(p)
	var meio: String = MEIO.get(q, "carta")
	var tinta := Pecas.TINTA_PAPEL
	var curto := size.y < 780.0
	var via := _via(m, q, meio)
	if Ui.cel: via = ""
	var sobre := Ui.linha([Ui.etiqueta(NOMES.get(q, ""), c, Color("fff8e8"), 13), Ui.espaco(), Ui.fixa(Ui.rot("%s%s" % [via + ", " if via else "", p.get("quando", m.data_txt())], 13, Color("6a5f4c")), Color("6a5f4c"))], 8)
	var grande := (40 if Ui.cel else 58) if String(p.titulo).length() < 24 else (34 if Ui.cel else 48)
	var t := Ui.fixa(Ui.tit(p.titulo, grande - (10 if curto and not Ui.cel else 0), tinta), tinta)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.add_theme_constant_override("line_spacing", -8)
	var texto: Label
	match meio:
		"diario": texto = Pecas.fonte(Ui.rot(p.texto, 23 if Ui.cel else 27, Color("2c3a63"), false, true), "Caveat")
		"carta" when m.ano() < 1999: texto = Pecas.maquina(p.texto, 16 if Ui.cel else 19)
		_: texto = Ui.rot(p.texto, 17 if Ui.cel else 20, tinta, false, true)
	if meio == "jornal": Pecas.fonte(t, "DMSerifDisplay").add_theme_font_size_override("font_size", grande - 14)
	Ui.fixa(texto, Color("2c3a63") if meio == "diario" else Color("3a3126"))
	texto.add_theme_constant_override("line_spacing", 2 if meio == "diario" else 4)
	var vao := Ui.espaco()
	vao.size_flags_vertical = SIZE_EXPAND_FILL
	var v := Ui.coluna([sobre, t, texto, vao], 9)
	if meio == "jornal": v.add_child(Ui.espaco(3)); v.move_child(v.get_child(-1), 1)   # lugar dos fios do cabeçalho
	var pe := Ui.linha([], 16)
	for x in _rostos(m, 74.0 if Ui.cel else (78.0 if curto else 92.0)): pe.add_child(x)
	var caso := _caso(m)
	if caso: pe.add_child(Ui.cresce(caso))
	if pe.get_child_count(): v.add_child(pe)
	var folha := Pecas.folha(v, 0, Color(PAPEIS[meio]))
	var s: StyleBoxFlat = folha.get_theme_stylebox("panel")
	s.content_margin_left = 52 if meio == "diario" else 32
	s.content_margin_right = 30; s.content_margin_top = 34 if meio == "ordem" else 24; s.content_margin_bottom = 24
	if Ui.cel:
		s.content_margin_left = 48 if meio == "diario" else 18
		s.content_margin_right = 18; s.content_margin_top = 26 if meio == "ordem" else 16; s.content_margin_bottom = 16
	folha.size_flags_vertical = SIZE_FILL
	folha.draw.connect(_risca.bind(folha, meio, sobre, texto, pe, c))
	return folha


## Pauta do diário, fios do jornal, moldura do convite e prendedor da ordem do dia.
func _risca(f: PanelContainer, meio: String, sobre: Control, texto: Control, pe: Control, c: Color) -> void:
	var w := f.size.x
	var h := f.size.y
	match meio:
		"diario":
			var passo: float = texto.get_line_height() + 2.0
			var y: float = texto.position.y + 24.0 + passo * 0.80
			while y < h - 12.0:
				f.draw_line(Vector2(10, y), Vector2(w - 12, y), Color("5b7fb0", 0.26), 1.0)
				y += passo
			f.draw_line(Vector2(38, 0), Vector2(38, h), Color("c04a4a", 0.45), 1.5)
		"jornal":
			var y := sobre.position.y + sobre.size.y + 24.0 + 4.0
			f.draw_line(Vector2(24, y), Vector2(w - 24, y), Color("2a241c"), 2.0)
			f.draw_line(Vector2(24, y + 4.0), Vector2(w - 24, y + 4.0), Color("2a241c", 0.7), 1.0)
		"convite":
			for x in [[9.0, 2.0], [14.0, 1.0]]: f.draw_rect(Rect2(x[0], x[0], w - x[0] * 2.0, h - x[0] * 2.0), Color("a97a16", 0.85), false, x[1])
		"ordem":
			f.draw_style_box(Ui.caixa(Color("3b3a42"), 5, 0), Rect2(w * 0.5 - 70.0, -9, 140, 24))
			f.draw_style_box(Ui.caixa(Color("7d7b88"), 3, 0), Rect2(w * 0.5 - 64.0, -5, 128, 8))
			f.draw_circle(Vector2(w * 0.5, 4), 5.0, Color("1d1c22"))
	if pe.get_child_count() and meio != "convite":
		var y := pe.position.y + s_topo(f) - 9.0
		f.draw_line(Vector2(30 if meio != "diario" else 52, y), Vector2(w - 30, y), Color(c, 0.35), 1.0)


static func s_topo(f: PanelContainer) -> float:
	return f.get_theme_stylebox("panel").content_margin_top


## Carta, fax ou e-mail: cada época manda recado do seu jeito.
static func _via(m: Mundo, q: String, meio: String) -> String:
	if q == "denuncia": return "Confidencial"
	if meio != "carta": return ""
	var a := m.ano()
	return "Por telegrama" if a < 1955 else ("Por carta" if a < 1986 else ("Por fax" if a < 1999 else ("Por e-mail" if a < 2014 else "Por mensagem")))


func _rostos(m: Mundo, w: float) -> Array:
	var gente := []
	match p.tipo:
		"rival":
			var k := Concorrentes.casa(m, p.casa)
			gente.append([k.chefe, k.nome])
			if p.ctx.has("quem"): gente.append([m.pessoa(p.ctx.quem), ""])
		"talento": gente.append([m.pessoa(p.quem), ""])
		_:
			if p.get("quem") is Array: for id in p.quem: gente.append([m.pessoa(id), ""])
	var v := []
	for i in mini(3, gente.size()):
		var g: Dictionary = gente[i][0]
		if g.is_empty(): continue
		var nome := Ui.larg(Ui.fixa(Ui.rot(String(g.nome), 13, Pecas.TINTA_PAPEL, true, true), Pecas.TINTA_PAPEL), w)
		nome.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nome.add_theme_constant_override("line_spacing", -3)
		var foto := Pecas.folha(Ui.coluna([Retrato.novo(m, g, w, w * 1.16, {"roupa": g.roupa} if g.has("roupa") else {}), nome], 3), 6, Color("fffdf6"))
		var sub: String = gente[i][1] if gente[i][1] else String(g.get("empresa", ""))
		foto.tooltip_text = "%s%s" % [g.nome, ", " + sub if sub else ""]
		foto.size_flags_vertical = SIZE_SHRINK_END
		v.append(foto)
	return v


# ---------------------------------------------------------------- de que se fala: capa, marca e números do caso

func _caso(m: Mundo) -> Control:
	var q := assunto(p)
	var id: String = p.get("filme", "")
	var f: Dictionary = m.filmes.get(id, {})
	var capa: Control
	var nome := ""
	var fatos := []   # [rótulo, valor, 0..1 da barra ou -1, tom]
	match q:
		"rival":
			var k := Concorrentes.casa(m, p.casa)
			if not p.ctx.has("quem"): capa = Emblema.placa(k.marca, Vector2(132, 84), 5)   # com dois retratos na folha, a marca não cabe
			nome = Concorrentes.laco(k)
			fatos = [["Rixa", str(int(k.rixa)), k.rixa / 100.0, "custo"], ["Respeito", str(int(k.respeito)), k.respeito / 100.0, "ganho"]]
			if f: fatos.append(["Seu filme", f.titulo, -1, ""])
		"serie":
			var s: Dictionary = m.series[p.serie]
			var t: Dictionary = s.temporadas[-1] if s.temporadas else {}
			capa = Poster.novo(m, Series.obra(m, s), 84.0)
			nome = "Temporada %d, %d episódios" % [int(s.temporada), int(s.eps)]
			if p.acao == "vender": fatos = [["Nota do piloto", str(int(s.piloto)), s.piloto / 100.0, "ganho"], ["Um episódio custa", m.dinheiro(s.custo_ep), -1, ""]]
			elif t:
				fatos = [["Crítica", str(int(t.critica)), t.critica / 100.0, "ganho"], ["Público", str(int(t.publico)), t.publico / 100.0, "ganho"]]
				if t.media > 0.0: fatos.append(["Audiência média", Mundo.gente_txt(t.media), -1, ""])
		"talento":
			var c := Olheiros.da_casa(m, p.quem)
			if c: fatos = [["Relação com a casa", "", clampf((float(m.vivo(p.quem).get("rel", 0.0)) + 100.0) / 200.0, 0.0, 1.0), "ganho"], ["Na casa desde", str(m.ano0 + int(c.desde) / 52), -1, ""], ["Cachê travado", m.dinheiro(c.cache), -1, ""], ["Salário por semana", m.dinheiro(c.salario), -1, ""]]
		"campanha": return _indicados(m)
		"fim": return _legado(m)
		"vida":
			var k: String = m.fundador.get("meta", "")
			var n: int = m.fundador.vida.album.size()
			fatos = [["Página do seu diário", str(n + 1), -1, ""]]
			if Vivencia.AMBICOES.has(k):
				var x := Vivencia.andamento(m, k)
				fatos.append(["Sua ambição: " + Vivencia.AMBICOES[k][0].to_lower(), "%s de %s" % [_num(x[0]), _num(x[1])], x[0] / x[1], "ganho"])
		"favor", "cobranca":
			var g: Dictionary = m.bastidores.gente[p.ctx.fig]
			nome = g.empresa
			fatos = [["Relação", "", clampf((float(g.rel) + 100.0) / 200.0, 0.0, 1.0), "ganho"]]
			var seg: int = m.bastidores.favores.filter(func(x): return x.estado == "segredo").size()
			if seg: fatos.append(["Segredos guardados", str(seg), -1, "risco"])
		"crise":
			for c in m.bastidores.crises:
				if c.id == p.crise: fatos.append(["Calor do assunto", str(int(c.calor)), c.calor / 100.0, "custo"])
			fatos.append(["Boa vontade da imprensa", str(int(m.bastidores.imprensa)), m.bastidores.imprensa / 100.0, "ganho"])
	if f and q != "rival":
		# Em polêmica, o cartaz só entra se ninguém real estiver no filme.
		if p.tipo not in ["bastidor", "censura"] or Producao.gente(f).all(func(x): return m.pessoa(x).get("ficticio", false)): capa = Poster.novo(m, f, 84.0)
		if q in ["favor", "cobranca", "crise", "vida"]: fatos.append(["Filme", f.titulo, -1, ""])
		else: nome = f.titulo
		if f.fase in Producao.FASES:
			var pr: int = maxi(1, int(f.prazo[f.fase]))
			var sem: int = mini(int(f.semana_fase) + 1, pr)
			fatos.append([Producao.NOME_FASE[f.fase], "semana %d de %d" % [sem, pr], sem / float(pr), "tempo"])
		if f.fase in ["cartaz", "encerrado", "catalogo"]:
			fatos += [["Bilheteria no mundo", m.dinheiro(f.bilheteria), -1, ""], ["Crítica", str(int(f.critica)), f.critica / 100.0, "ganho"], ["Público", str(int(f.publico_nota)), f.publico_nota / 100.0, "ganho"]]
		elif f.gasto > 0.0 and q in ["producao", "vida", "censura"]: fatos.append(["Gasto até aqui", "%s de %s" % [m.dinheiro(f.gasto), m.dinheiro(f.orcamento)], minf(1.0, f.gasto / maxf(0.000001, f.orcamento)), "custo"])
	if q == "censura": fatos.append(["Corte pedido", "%d minuto%s" % [int(p.min), "s" if int(p.min) > 1 else ""], -1, "custo"])
	if fatos.is_empty() and nome == "": return null
	var v := Ui.coluna([], 7)
	if nome != "": v.add_child(Ui.fixa(Ui.rot(nome, 17, Pecas.TINTA_PAPEL, true, true), Pecas.TINTA_PAPEL))
	for x in fatos.slice(0, 4): v.add_child(_fato(x))
	v.size_flags_vertical = SIZE_SHRINK_END
	Ui.cresce(v)
	if capa == null: return v
	capa.size_flags_vertical = SIZE_SHRINK_END
	capa.size_flags_horizontal = SIZE_SHRINK_BEGIN
	return Ui.linha([capa, v], 14)


static func _num(v: float) -> String:
	return str(int(v))


## Uma linha do caso: rótulo, valor e, quando há escala, uma barra fina de tinta.
static func _fato(x: Array) -> Control:
	var rotulo := Ui.fixa(Ui.corta(Ui.rot(x[0], 14, Color("6a5f4c"))), Color("6a5f4c"))
	var l := Ui.linha([Ui.cresce(rotulo)], 8)
	if x[1] != "":
		var valor := Ui.fixa(Ui.rot(x[1], 14, Pecas.TINTA_PAPEL, true), Pecas.TINTA_PAPEL)
		if String(x[1]).length() > 26:   # título comprido: o valor corta, não o rótulo
			rotulo.size_flags_horizontal = SIZE_FILL
			rotulo.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
			Ui.cresce(Ui.corta(valor))
			valor.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		l.add_child(valor)
	if float(x[2]) < 0.0: return l
	var b := Control.new()
	b.custom_minimum_size.y = 5
	b.mouse_filter = MOUSE_FILTER_IGNORE
	b.draw.connect(func():
		b.draw_style_box(Ui.caixa(Color("3a3126", 0.16), 2, 0), Rect2(Vector2.ZERO, b.size))
		b.draw_style_box(Ui.caixa(Color(AVISOS.get(x[3], "5d4d38")), 2, 0), Rect2(0, 0, maxf(4.0, b.size.x * clampf(x[2], 0.0, 1.0)), b.size.y)))
	return Ui.coluna([l, b], 3)


## Indicações da casa nesta cerimônia, com as capas de quem concorre.
func _indicados(m: Mundo) -> Control:
	var cats: Dictionary = m.temporada.get(p.cerimonia, {}).get("cats", {})
	var obras := []
	var linhas := []
	for k in cats:
		for x in cats[k]:
			if not x.meu: continue
			if x.obra not in obras: obras.append(x.obra)
			linhas.append([Banco.categorias.get(k, k), m.pessoa(x.pessoa).nome if x.get("pessoa", "") else x.titulo, -1, ""])
	var capas := Ui.linha([], 10)
	for id in obras.slice(0, 3): capas.add_child(Poster.novo(m, id, 84.0))
	var v := Ui.coluna([], 6)
	for x in linhas.slice(0, 6): v.add_child(_fato(x))
	if linhas.size() > 6: v.add_child(_fato(["E mais %d indicações" % (linhas.size() - 6), "", -1, ""]))
	v.size_flags_vertical = SIZE_SHRINK_END
	return Ui.linha([capas, Ui.cresce(v)], 16)


## O que fica do estúdio quando a porta fecha.
func _legado(m: Mundo) -> Control:
	var fs := m.lancados()
	fs.sort_custom(func(a, b): return a.critica > b.critica)
	var capas := Ui.linha([], 9)
	for f in fs.slice(0, 3): capas.add_child(Poster.novo(m, f, 84.0))
	var premios := 0
	var soma := 0.0
	for f in fs:
		premios += f.premios.size()
		soma += f.bilheteria
	var v := Ui.coluna([], 7)
	for x in [["Anos de porta aberta", str(maxi(1, ceili(m.semana / 52.0))), -1, ""], ["Filmes", str(fs.size()), -1, ""], ["Prêmios", str(premios), -1, ""], ["Bilheteria", m.dinheiro(soma), -1, ""]]: v.add_child(_fato(x))
	v.size_flags_vertical = SIZE_SHRINK_END
	return Ui.linha([capas, Ui.cresce(v)] if fs else [Ui.cresce(v)], 16)


## Rodapé: caixa de hoje, teclas, quantas decisões ainda esperam e o convite para olhar antes de responder.
func _pe(m: Mundo) -> Control:
	var claro := func(t: String, forte := false) -> Label: return Ui.fixa(Ui.rot(t, 15, Color("efe6d6"), forte), Color("efe6d6"))
	var l := Ui.linha([], 10)
	var solta: bool = p.tipo in ["fim", "memoria"]   # nada disso está esperando na fila do estúdio
	if not solta:
		l.add_child(claro.call("%s em caixa" % m.dinheiro(m.estudio.caixa), true))
		var faltam: int = m.pendencias.size() - 1
		if faltam > 0: l.add_child(claro.call("·  mais %d decis%s" if Ui.cel else "·   mais %d decis%s depois desta" % [faltam, "ões" if faltam > 1 else "ão"]))
	l.add_child(Ui.espaco())
	if not Ui.cel: l.add_child(claro.call("Teclas 1 a %d respondem" % p.opcoes.size() if p.opcoes.size() > 1 else "Tecla 1 responde"))
	if not solta: l.add_child(Ui.bot_ic("olho", func(): jogo.espiar(), "O tempo fica parado e a decisão espera por você. Tecla O.", 17, "Olhar o estúdio" if Ui.cel else "Olhar o estúdio antes"))
	return l


# ---------------------------------------------------------------- responder

func _responde(i: int) -> void:
	var o: Dictionary = p.opcoes[i]
	if o.has("faz") and o.faz is Callable:
		o.faz.call()
		return
	var a := arte(p)
	jogo.avisar(jogo.m.decidir(i), a)
	jogo.m.salvar()
	jogo.atualizar()


func _unhandled_key_input(e: InputEvent) -> void:
	if not e.is_pressed() or e.is_echo() or not is_visible_in_tree(): return
	var tela := get_viewport()   # responder tira a carta da árvore
	var n: int = e.keycode - KEY_0 if e.keycode >= KEY_1 and e.keycode <= KEY_9 else (e.keycode - KEY_KP_0 if e.keycode >= KEY_KP_1 and e.keycode <= KEY_KP_9 else 0)
	if n > 0 and n <= _bilhetes.size():
		if _vista > ESPERA: _bilhetes[n - 1].usa()
	elif e.keycode == KEY_O and p.tipo not in ["fim", "memoria"]: jogo.espiar()
	elif e.keycode in [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN] and _bilhetes.all(func(b): return not b.has_focus()): _bilhetes[0].grab_focus()
	else: return
	tela.set_input_as_handled()


static var _mat: ShaderMaterial
static func _embaca() -> ShaderMaterial:
	if _mat == null:
		var s := Shader.new()
		s.code = "shader_type canvas_item;\nvoid fragment(){ vec4 c=vec4(0.0); for(int i=0;i<9;i++){ vec2 d=vec2(float(i%3)-1.0,float(i/3)-1.0)*0.018; c+=textureLod(TEXTURE,UV+d,4.0); } COLOR=vec4(c.rgb/9.0*0.8,1.0); }"
		_mat = ShaderMaterial.new()
		_mat.shader = s
	return _mat


## O fotograma: película preta com furos, marca de borda e a ilustração no meio.
class Fotograma extends Control:
	static func novo(nome: String) -> Fotograma:
		var q := Fotograma.new()
		q.mouse_filter = MOUSE_FILTER_IGNORE
		var g := Gravura.nova(nome, 0.0, 3.0)
		q.add_child(g)
		g.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		g.offset_left = 10; g.offset_right = -10; g.offset_top = 22; g.offset_bottom = -22
		q.resized.connect(q.queue_redraw)
		return q

	func _draw() -> void:
		draw_style_box(Ui.caixa(Color("0c080c"), 3, 0), Rect2(Vector2.ZERO, size))
		var furo := Ui.caixa(Color("f3e6c8", 0.9), 2, 0)
		var n := int((size.x - 12.0) / 25.0)
		var l := (size.x - 12.0) / n
		for i in n:
			for y in [6.0, size.y - 17.0]: draw_style_box(furo, Rect2(6.0 + i * l + (l - 14.0) * 0.5, y, 14.0, 10.0))
