class_name Cabine
extends Control
## As opções na cabine de projeção: as latas escolhem o assunto, a ficha de papel tem as chaves, e o aparelho embaixo do
## projetor mostra na hora o que cada escolha muda. Vale para todas as partidas e também abre no menu inicial.

const ROLOS := [Rect2(1360, 46, 340, 340), Rect2(1490.6, 662.6, 279, 279)]       ## lugares na pintura de 1920 por 1080
const TINTA := Color("2a241c")
const CINZA := Color("6b5f4c")
const VERMELHO := Color("a5262e")

var jogo
var aba := "tela"
var sala: SalaPintada
var _latas: Array[Lata] = []
var _corpo: VBoxContainer
var _visor: VBoxContainer
var _titulo: Label
var _sub: Label
var _rola: ScrollContainer
var _giram: Array[TextureRect] = []
var _cabeca: Control
var _pilha: Control
var _ficha: Control
var _chapa: Control


static func abrir(j, aba_ := "tela") -> Cabine:
	var velha: Array = j.camada.find_children("*", "Cabine", true, false) if j.por_cima().visible else []
	if velha: # já aberta: só troca a ficha
		velha[0].vai(aba_)
		return velha[0]
	var s := SalaPintada.abrir(j, "cabine", true)
	var c := Cabine.new()
	c.jogo = j
	c.sala = s
	c.aba = aba_
	c.mouse_filter = MOUSE_FILTER_IGNORE
	s.pagina.add_child(c)
	c.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	c._monta()
	return c


## Celular: as latas viram abas, o aparelho fica em cima e a ficha embaixo dele.
var _abas_cel: Control
func _monta_cel() -> void:
	sala.pagina.remove_child(self)
	_titulo = Label.new()
	_sub = Ui.fixa(Ui.rot("", 14, CINZA, false, true), CINZA)
	_corpo = Ui.coluna([], 0)
	_corpo.size_flags_horizontal = SIZE_EXPAND_FILL
	_ficha = Pecas.folha(Ui.coluna([_sub, Dupla.new(), _corpo], 8), 16)
	_visor = Ui.coluna([], 6)
	_chapa = Chapa.new()
	_chapa.add_child(_visor)
	var tudo := Ui.coluna([_chapa, _ficha], 14)
	_abas_cel = Ui.coluna([], 0)
	var bs := [Ui.bot("Voltar ao padrão", _padrao), Ui.bot("Pronto", jogo._fecha_camada, true)]
	tudo.add_child(self)
	custom_minimum_size.y = 0
	sala.em_pe("Opções", "", tudo, bs, _abas_cel)
	vai("tela" if aba == "teclas" else aba)


func _monta() -> void:
	if Ui.cel:
		_monta_cel()
		return
	for i in 2:
		var r := TextureRect.new()
		r.texture = Telao.pintura("rolo")
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.mouse_filter = MOUSE_FILTER_IGNORE
		r.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		if i == 1: r.modulate = Color(0.86, 0.86, 0.9)
		sala.poe(r, ROLOS[i])
		_giram.append(r)
	sala.pagina.move_child(self, -1)   # os rolos giram atrás do aparelho
	var t := Ui.sombreia(Ui.fixa(Ui.tit("Opções", 50)))
	t.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	var s := Ui.fixa(Ui.rot("Valem para todas as partidas.", 15, Ui.TINTA, false, true), Color("e2d3bb"))
	_cabeca = Ui.coluna([t, s], 0)
	add_child(_cabeca)
	var pilha := Ui.coluna([], 7)
	for a in Opcoes.ABAS:
		var l := Lata.nova(a[1], a[2], vai.bind(a[0]))
		l.set_meta("aba", a[0])
		pilha.add_child(l)
		_latas.append(l)
	_pilha = pilha
	add_child(_pilha)
	_titulo = Pecas.fonte(Ui.fixa(Ui.rot("", 40, TINTA), TINTA), "LeagueGothic")
	_sub = Ui.fixa(Ui.rot("", 15, CINZA), CINZA)
	_corpo = Ui.coluna([], 0)
	_corpo.size_flags_horizontal = SIZE_EXPAND_FILL
	_rola = Ui.rola(_corpo)
	_rola.size_flags_vertical = SIZE_EXPAND_FILL
	var topo := Ui.linha([Ui.cresce(Ui.coluna([_titulo, _sub], 0)), _x()], 12)
	_ficha = Pecas.folha(Ui.coluna([topo, Dupla.new(), Ui.enche(_rola)], 8), 24)
	add_child(_ficha)
	_visor = Ui.coluna([], 6)
	_chapa = Chapa.new()
	_chapa.add_child(_visor)
	add_child(_chapa)
	var pe := [Ui.bot("Pronto", jogo._fecha_camada, true)]
	if jogo.m: pe.append(Ui.bot("Voltar à pausa", jogo.menu_pausa))
	pe.append(Ui.espaco())
	pe.append(Ui.bot("Voltar ao padrão", _padrao))
	sala.pe(pe)
	resized.connect(_arruma)
	_arruma()
	vai(aba)


## A largura segue a pintura, para o aparelho ficar embaixo do projetor; a altura segue a página, para nada sumir em tela larga.
func _arruma() -> void:
	if size.x < 10.0: return
	var pe := size.y - 62.0
	var k := size.x / 1600.0
	_cabeca.position = Vector2(43, 30)
	_cabeca.size.x = 246.0 * k
	_pilha.position = Vector2(40, 168)
	_pilha.size.x = minf(248.0 * k, 330.0)
	_ficha.position = Vector2(310.0 * k, 28)
	_ficha.size = Vector2(minf(733.0 * k, 900.0), pe - 28.0 - 25.0)
	_chapa.size = Vector2(minf(500.0 * k, 600.0), 280.0)
	_chapa.position = Vector2(1072.0 * k, pe - 25.0 - 280.0)
	_respira.call_deferred()


func _x() -> Button:
	var b := Pecas.bot_papel("", jogo._fecha_camada)
	b.icon = Icone.tex("fechar", 15, TINTA)
	b.tooltip_text = "Fechar (Esc)"
	b.size_flags_vertical = SIZE_SHRINK_BEGIN
	return b


func _padrao() -> void:
	for k in Opcoes.PADRAO: if k not in ["claro", "volume", "cheia"]: jogo.prefs.set_value("geral", k, Opcoes.PADRAO[k])
	jogo._preferencia("escala", 100)
	if jogo.m: jogo.remonta()
	vai(aba)


func _process(dt: float) -> void:
	for i in _giram.size():
		var r := _giram[i]
		r.pivot_offset = r.size * 0.5
		if not Ui.calmo: r.rotation += dt * (0.55 if i == 0 else 0.68)


func _exit_tree() -> void:
	Trilha.prova("")


func vai(k: String) -> void:
	var mesma := k == aba
	var y := _rola.scroll_vertical if _rola else 0
	aba = k
	for l in _latas: l.acende(l.get_meta("aba") == k)
	if Ui.cel:
		Ui.limpar(_abas_cel)
		_abas_cel.add_child(Ui.guias(Opcoes.ABAS.filter(func(x): return x[0] != "teclas").map(func(x): return [x[0], x[1]]), k, vai))
		_chapa.visible = k != "tela"
		if not mesma: sala.rolo.set_deferred("scroll_vertical", 0)
	Ui.limpar(_corpo)
	Ui.limpar(_visor)
	var a: Array = Opcoes.ABAS.filter(func(x): return x[0] == k)[0]
	_titulo.text = a[1].to_upper()
	_sub.text = a[3]
	match k:
		"tela": _tela()
		"som": _som()
		"tempo": _tempo()
		"ajuda": _ajuda()
		"salvar": _salvar()
		_: _teclas()
	if _rola: _rola.set_deferred("scroll_vertical", y if mesma else 0)
	_respira.call_deferred()


# ---------------------------------------------------------------- peças da ficha

func ler(k: String) -> Variant: return Opcoes.ler(jogo, k)


func grava(k: String, v: Variant) -> void:
	jogo._preferencia(k, v)
	_refaz_visor()


## Uma linha da ficha: nome e explicação à esquerda, chave à direita, pontilhado embaixo.
func _linha(nome: String, txt: String, controle: Control) -> void:
	if Ui.cel and not controle is Chave:
		controle.size_flags_horizontal = SIZE_EXPAND_FILL
		var n := Ui.fixa(Ui.rot(nome, 16, TINTA, true, true), TINTA)
		var cc := Ui.coluna([n] + ([Ui.fixa(Ui.rot(txt, 14, CINZA, false, true), CINZA)] if txt else []) + [Ui.espaco(3), controle], 1)
		_corpo.add_child(Ui.margem(cc, 0, 10, 0, 12))
		_corpo.add_child(Pontos.new())
		return
	controle.size_flags_horizontal = SIZE_SHRINK_END
	controle.size_flags_vertical = SIZE_SHRINK_CENTER
	var t := Ui.coluna([Ui.fixa(Ui.rot(nome, 17, TINTA, true), TINTA)], 0)
	t.size_flags_vertical = SIZE_SHRINK_CENTER
	if txt: t.add_child(Ui.fixa(Ui.rot(txt, 14, CINZA, false, true), CINZA))
	_corpo.add_child(Ui.margem(Ui.linha([Ui.cresce(t), controle], 18), 2, 9, 6, 9))
	_corpo.get_child(-1).set_meta("linha", true)
	_corpo.add_child(Pontos.new())


## Ficha curta respira: as linhas dividem um pouco do papel que sobra.
func _respira() -> void:
	if Ui.cel: return
	var v := _corpo.get_children().filter(func(x): return x.has_meta("linha"))
	var sobra := _rola.size.y - _corpo.get_combined_minimum_size().y
	if v.is_empty(): return
	var tem: int = v[0].get_theme_constant("margin_top") - 9
	var k := 9 + int(clampf(tem + sobra / v.size() * 0.5, 0.0, 13.0))
	for x in v: for l in ["top", "bottom"]: x.add_theme_constant_override("margin_" + l, k)


func _grupo(txt: String) -> void:
	_corpo.add_child(Ui.margem(Ui.fixa(Pecas.maquina_forte(txt.to_upper(), 15, VERMELHO), VERMELHO), 2, 16, 0, 2))


func _escolhe(nome: String, txt: String, k: String, itens: Array, depois := Callable()) -> void:
	_linha(nome, txt, tiras(itens, ler(k), func(v):
		grava(k, v)
		if depois.is_valid(): depois.call()))


func _liga(nome: String, txt: String, k: String, depois := Callable()) -> void:
	_linha(nome, txt, Chave.nova(ler(k), func(v):
		grava(k, v)
		if depois.is_valid(): depois.call()))


## Escolha entre poucas opções, carimbada no papel. itens: [[valor, texto], ...]
static func tiras(itens: Array, atual: Variant, acao: Callable) -> Container:
	var h: Container = Ui.fluxo([], 5) if Ui.cel else Ui.linha([], 3)
	var pinta := func(v):
		for b in h.get_children():
			var sim: bool = b.get_meta("valor") == v
			for e in ["normal", "hover", "pressed"]:
				var s := Ui.caixa(TINTA if sim else Color(TINTA, 0.0 if e == "normal" else 0.10), 3, 6, Color(TINTA, 1.0 if sim else 0.42))
				s.content_margin_left = 11
				s.content_margin_right = 11
				b.add_theme_stylebox_override(e, s)
			for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: b.add_theme_color_override(c, Pecas.PAPEL if sim else TINTA)
	for x in itens:
		var b := Ui.bot(x[1], func():
			pinta.call(x[0])
			acao.call(x[0]))
		b.set_meta("valor", x[0])
		b.add_theme_font_size_override("font_size", 14)
		b.add_theme_font_override("font", Ui.forte)
		h.add_child(b)
	pinta.call(atual)
	return h


func _refaz_visor() -> void:
	Ui.limpar(_visor)
	match aba:
		"tela": _visor_tela()
		"som": _visor_som()
		"tempo": _visor_tempo()
		"ajuda": _visor_ajuda()
		"salvar": _visor_salvar()


func _placa(txt: String) -> void:
	_visor.add_child(Ui.fixa(Ui.sobretitulo(txt, Ui.CINZA, 12), Color("e9c987")))


func _luz(txt: String, tam := 15, cor := Color("f4e6cc"), negrito := false) -> Label:
	return Ui.fixa(Ui.rot(txt, tam, Ui.TINTA, negrito, true), cor)


# ---------------------------------------------------------------- tela

func _tela() -> void:
	var ls := tiras(Fala.LINGUAS, Fala.atual, func(x):
		if x == Fala.atual: return
		jogo.troca_fala(x)
		abrir(jogo, "tela"))
	for b in ls.get_children(): b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_linha("Idioma", "", ls)
	_linha("Cores", "", tiras([[false, "Escuro"], [true, "Claro"]], Ui.claro, func(x):
		if x != Ui.claro:
			jogo.troca_modo()
			abrir(jogo, "tela")))
	_escolhe("Tamanho da interface", "Aumenta letras, botões e retratos.", "escala", [[90, "90%"], [100, "100%"], [110, "110%"], [125, "125%"]])
	if not Ui.cel: _escolhe("Menu do lado", "Os carretéis soltam a película com os lugares.", "menu", [["carretel", "Carretéis"], ["lista", "Lista"], ["icones", "Ícones"]], func(): if jogo.m: jogo.remonta())
	if not Ui.cel: _escolhe("Exibição", "F11 troca a qualquer hora.", "cheia", [[false, "Janela"], [true, "Tela cheia"]])
	_escolhe("Quadros por segundo", "Menos quadros gastam menos bateria.", "quadros", [[30, "30"], [60, "60"], [120, "120"], [0, "Livre"]])
	_liga("Película da época", "A cor dos cenários muda com a década: prateada nos anos 20, desbotada nos 70.", "epoca", func(): if jogo.m: jogo.atualizar())
	_liga("Menos movimento", "Corta transições e deixa os retratos parados.", "calmo")
	_visor_tela()


func _visor_tela() -> void:
	_placa("Prova")
	var q := Maquete.new()
	q.menu = ler("menu")
	q.escala = float(ler("escala")) / 100.0
	q.epoca = ler("epoca")
	q.size_flags_vertical = SIZE_EXPAND_FILL
	_visor.add_child(q)


# ---------------------------------------------------------------- som

func _som() -> void:
	_grupo("A banda")
	var g := Ui.grade(1 if Ui.cel else 2, [], 8)
	g.add_theme_constant_override("v_separation", 6)
	var discos: Array[Disco] = []
	for k in ["", "tema"] + Trilha.FAIXAS.keys().filter(func(x): return x != "tema"):
		var f: Array = Trilha.FAIXAS.get(k, [0, 0, "Acompanhar a época", "A banda muda com o ano da partida."])
		var d := Disco.novo(k, f, func():
			jogo._preferencia("banda", k)
			for x in discos: x.liga(x.id == k)
			Trilha.prova(k if k else (Trilha.da_epoca(jogo.m.ano()) if jogo.m else "tema")))
		d.liga(str(ler("banda")) == k)
		discos.append(d)
		g.add_child(Ui.cresce(d))
	_corpo.add_child(Ui.margem(g, 0, 4, 4, 10))
	_corpo.add_child(Pontos.new())
	_liga("Silenciar ao sair" if Ui.cel else "Silenciar fora da janela", "O som para quando você muda de aplicativo." if Ui.cel else "O som para quando você muda de programa.", "mudo_foco")
	_visor_som()


func _visor_som() -> void:
	_placa("Mesa de som")
	var h := Ui.linha([], 6)
	h.size_flags_vertical = SIZE_EXPAND_FILL
	for x in [["volume", "Geral", "Master"], ["musica", "Música", "Musica"], ["interface", "Botões", "Interface"], ["cena", "Cenas", "Cena"]]:
		h.add_child(Ui.cresce(Fader.novo(x[1], x[2], int(ler(x[0])), func(v): jogo._preferencia(x[0], v))))
	_visor.add_child(h)


# ---------------------------------------------------------------- tempo

func _tempo() -> void:
	_escolhe("Duração de cada semana", "Vale para as três velocidades.", "ritmo", [[160, "Longa"], [100, "Normal"], [60, "Curta"], [35, "Relâmpago"]])
	_escolhe("Avançar corre no máximo", "Para antes se algo importante acontecer.", "ate", [[4, "4 semanas"], [12, "12"], [26, "26"], [52, "Um ano"]])
	_escolhe("Noites de estreia e prêmio", "Quais cerimônias abrem em tela cheia. O resultado é o mesmo.", "noites", [["todas", "Todas"], ["minhas", "As que disputo"], ["nunca", "Nenhuma"]])
	_grupo("Parar o tempo quando")
	_liga("Um filme mudar de etapa", "Começo da filmagem, da montagem e filme pronto.", "pausa_fase")
	_liga("O caixa ficar negativo", "", "pausa_vermelho")
	_liga("Um convite estiver para vencer", "Avisa com uma semana de antecedência.", "pausar")
	_liga("Você sair do jogo" if Ui.cel else "A janela perder o foco", "Ninguém filma enquanto você responde uma mensagem.", "pausa_foco")
	_grupo("Depois de uma decisão")
	_liga("Continuar sozinho", "O tempo volta à velocidade em que estava.", "seguir")
	_visor_tempo()


func _visor_tempo() -> void:
	_placa("Um ano no estúdio passa em")
	var r := Relogio.new()
	r.ritmo = float(ler("ritmo")) / 100.0
	r.size_flags_vertical = SIZE_EXPAND_FILL
	_visor.add_child(r)


# ---------------------------------------------------------------- ajuda

func _ajuda() -> void:
	_liga("Confirmar gastos altos", "Botões que fazem tarefas por você pedem um segundo clique.", "confirmar")
	_escolhe("O que é um gasto alto", "Parte do caixa num clique só.", "limite", [[5, "5%"], [10, "10%"], [25, "25%"], [50, "50%"]])
	var es: Array = Atalhos.ESTILOS.keys()
	_corpo.add_child(Ui.margem(Ui.coluna([Ui.fixa(Ui.rot("Como o botão Contratar todo mundo escolhe", 17, TINTA, true), TINTA), tiras(es.map(func(e): return [e, Atalhos.ESTILOS[e][0]]), ler("estilo_elenco"), func(v): grava("estilo_elenco", v))], 6), 2, 9, 6, 9))
	_corpo.add_child(Pontos.new())
	if jogo.m:
		_grupo("O que a Lia faz sozinha nesta partida")
		for a in Assistente.AREAS: _linha(Assistente.AREAS[a][0], Assistente.AREAS[a][1], Chave.nova(Assistente.cuida(jogo.m, a), func(v):
			Assistente.entregar(jogo.m, a, v)
			jogo.m.salvar()
			_refaz_visor()))
	_visor_ajuda()


func _visor_ajuda() -> void:
	_placa("A Lia, sua assistente")
	var fala := "Quando uma partida estiver aberta, você escolhe aqui o que eu faço sem perguntar."
	if jogo.m:
		var meus: Array = Assistente.AREAS.keys().filter(func(a): return Assistente.cuida(jogo.m, a)).map(func(a): return Assistente.AREAS[a][0].to_lower())
		fala = "Por enquanto só dou conselhos. Ligue uma chave na ficha e eu cuido daquela parte." if meus.is_empty() else ("Deixa comigo: " + (meus[0] if meus.size() == 1 else ", ".join(meus.slice(0, -1)) + " e " + meus[-1]) + ".")
	var rosto := Hud.Medalha.nova(Fabrica.busto(Hud.lia(), {"idade": 38, "roupa": "blazer", "expr": "sorriso"}, 300, 300, "retrato"), 128.0, Ui.AMARELO)
	rosto.size_flags_vertical = SIZE_SHRINK_CENTER
	var balao := Pecas.folha(Ui.fixa(Ui.rot(fala, 17, TINTA, true, true), TINTA), 14)
	(balao.get_theme_stylebox("panel") as StyleBoxFlat).set_corner_radius_all(9)
	balao.size_flags_vertical = SIZE_SHRINK_CENTER
	var h := Ui.linha([rosto, Ui.cresce(balao)], 16)
	h.size_flags_vertical = SIZE_EXPAND_FILL
	_visor.add_child(h)


# ---------------------------------------------------------------- salvamento

func _salvar() -> void:
	_escolhe("Salvar sozinho", "Também salva a cada decisão, a cada contrato e ao fechar o jogo.", "salvar", [[1, "Toda semana"], [2, "A cada 2"], [4, "4"], [13, "13"]])
	_liga("Guardar cópias no tempo", "Uma da semana anterior e uma de cada começo de trimestre, com as quatro últimas.", "copias")
	if jogo.m:
		_grupo("Voltar no tempo")
		var v := Opcoes.copias(jogo.m)
		if v.is_empty(): _corpo.add_child(Ui.margem(Ui.fixa(Ui.rot("As cópias aparecem aqui conforme a partida anda.", 15, CINZA, false, true), CINZA), 2, 6, 6, 8))
		for x in v:
			var falta: int = jogo.m.semana - int(x.semana)
			_linha("%s, %s" % [x.nome, "agora mesmo" if falta <= 0 else Pulso._n(falta, "semana atrás", "semanas atrás")], x.txt, Pecas.bot_papel("Voltar para cá", func(): Opcoes.voltar(jogo, x.vaga)))
	if not Ui.cel: _grupo("Seus arquivos")
	if not Ui.cel: _linha("Pasta das partidas", "Para guardar uma cópia fora do jogo ou levar para outro computador.", Pecas.bot_papel("Abrir a pasta", func(): OS.shell_open(ProjectSettings.globalize_path(Mundo.PASTA))))
	if Mudanca.pendente():
		_linha("Partidas do Claquete", "As da versão anterior que ainda não vieram. As daqui não são trocadas.", Pecas.bot_papel("Trazer", func():
			var n := Mudanca.trazer()
			vai("salvar")
			_sub.text = "Nada novo para trazer." if n == 0 else ("Uma partida veio. Ela está na estante do menu inicial." if n == 1 else "%d partidas vieram. Elas estão na estante do menu inicial." % n)))
	_visor_salvar()


func _visor_salvar() -> void:
	_placa("Última gravação")
	var r := Mundo.resumo("auto") if Mundo.existe() else {}
	if r.is_empty():
		_visor.add_child(_luz("Nenhuma partida gravada ainda."))
		return
	_visor.add_child(_luz(r.estudio, 24, Color("ffdf9a"), true))
	_visor.add_child(_luz(r.txt, 15))
	var seg := int(Time.get_unix_time_from_system()) - int(FileAccess.get_modified_time("%s/auto.sav" % Mundo.PASTA))
	_visor.add_child(_luz("Gravada agora há pouco." if seg < 90 else "Gravada há %s." % (Pulso._n(seg / 60, "minuto", "minutos") if seg < 5400 else (Pulso._n(seg / 3600, "hora", "horas") if seg < 172800 else Pulso._n(seg / 86400, "dia", "dias"))), 15, Color("c3b49b")))
	if jogo.m == null: return
	var h := Ui.linha([], 8)
	h.size_flags_vertical = SIZE_EXPAND_FILL
	var cs := Opcoes.copias(jogo.m)
	for i in 5: h.add_child(Ui.cresce(LataCopia.nova(cs[i] if i < cs.size() else {}, jogo.m)))
	_visor.add_child(h)


# ---------------------------------------------------------------- teclas

func _teclas() -> void:
	var tec := Teclado.new()
	_corpo.add_child(Ui.margem(tec, 0, 6, 4, 8))
	var g := Ui.grade(2, [], 14)
	g.add_theme_constant_override("v_separation", 3)
	for t in Opcoes.TECLAS:
		var l := Atalho.novo(t[0], t[1])
		l.mouse_entered.connect(func():
			tec.mostra(l.nomes)
			_visor_tecla(t[0], t[1]))
		l.mouse_exited.connect(func(): tec.mostra([]))
		g.add_child(Ui.cresce(l))
	tec.tocou.connect(func(n): for t in Opcoes.TECLAS: if n in Atalho.partes(t[0]) and (n != "Ctrl" or t[0].begins_with("Ctrl + K")): _visor_tecla(t[0], t[1]))
	_corpo.add_child(g)
	_visor_tecla(Opcoes.TECLAS[0][0], Opcoes.TECLAS[0][1])


func _visor_tecla(k: String, txt: String) -> void:
	Ui.limpar(_visor)
	_placa("Aperte ou aponte uma tecla")
	var c := Ui.coluna([], 12)
	c.alignment = BoxContainer.ALIGNMENT_CENTER
	c.size_flags_vertical = SIZE_EXPAND_FILL
	var l := Ui.fixa(Ui.tit(k, 58), Color("ffdf9a"))
	var d := _luz(txt, 19, Color("f4e6cc"), true)
	for x in [l, d]:
		x.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		c.add_child(x)
	_visor.add_child(c)


# ================================================================ desenhos

class Pontos extends Control:
	func _init() -> void: custom_minimum_size.y = 2
	func _draw() -> void:
		var x := 2.0
		while x < size.x - 6:
			draw_rect(Rect2(x, 0, 2, 1.4), Color(TINTA, 0.34))
			x += 6.0


class Dupla extends Control:
	func _init() -> void: custom_minimum_size.y = 6
	func _draw() -> void:
		draw_rect(Rect2(0, 0, size.x, 2.4), TINTA)
		draw_rect(Rect2(0, 4.6, size.x, 1), Color(TINTA, 0.7))


## Lata de filme vista de lado, com o assunto na etiqueta.
class Lata extends Button:
	var nome := ""
	var icone := ""
	var _sim := false
	var _luz := 0.0

	static func nova(nome_: String, icone_: String, acao: Callable) -> Lata:
		var l := Lata.new()
		l.nome = nome_
		l.icone = icone_
		l.flat = true
		l.custom_minimum_size = Vector2(0, 56)
		l.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		for e in ["normal", "hover", "pressed", "focus", "disabled"]: l.add_theme_stylebox_override(e, StyleBoxEmpty.new())
		l.set_meta("valor", nome_)
		l.pressed.connect(acao)
		l.mouse_entered.connect(func(): Sons.toque("passa"))
		return l

	func acende(sim: bool) -> void:
		_sim = sim
		queue_redraw()

	func _process(dt: float) -> void:
		var alvo := 1.0 if is_hovered() or has_focus() else 0.0
		if _luz == alvo: return
		_luz = alvo if Ui.calmo else move_toward(_luz, alvo, dt * 7.0)
		queue_redraw()

	func _draw() -> void:
		var dx := 12.0 if _sim else 5.0 * _luz
		var r := Rect2(dx, 3, size.x - 14, size.y - 6)
		var m := Color("c9a25a") if _sim else Color("8e979c").lerp(Color("b9c2c7"), _luz * 0.6)
		draw_style_box(Ui.caixa(Color(0, 0, 0, 0.42), 7), Rect2(r.position + Vector2(2, 4), r.size))
		var n := 12
		for i in n: # metal curvo: claro no terço esquerdo, escuro nas pontas
			var a := i / float(n)
			var q := absf(a - 0.3) * 1.25
			draw_rect(Rect2(r.position.x + r.size.x * a, r.position.y, r.size.x / n + 1, r.size.y), m.lightened(0.30).lerp(m.darkened(0.62), clampf(q, 0, 1)))
		draw_rect(Rect2(r.position + Vector2(0, r.size.y * 0.5 - 1), Vector2(r.size.x, 2)), Color(0, 0, 0, 0.35))
		draw_rect(Rect2(r.position, Vector2(r.size.x, 2)), Color(1, 1, 1, 0.35))
		var e := Rect2(r.position + Vector2(14, 6), r.size - Vector2(28, 12))
		draw_rect(e, Color("f4e9cd") if _sim or _luz > 0.5 else Color("ddd0b2"))
		draw_rect(Rect2(e.position, Vector2(6, e.size.y)), VERMELHO if _sim else Color("7d7159"))
		draw_texture_rect(Icone.tex(icone, 21, TINTA), Rect2(e.position + Vector2(17, e.size.y * 0.5 - 10.5), Vector2(21, 21)), false)
		draw_string(Ui.forte, Vector2(e.position.x + 50, e.get_center().y + 6.5), Fala.t(nome), HORIZONTAL_ALIGNMENT_LEFT, e.size.x - 56, 19, TINTA)
		if has_focus(): draw_rect(r.grow(2), Ui.AMARELO, false, 2.0)


## Chapa de metal aparafusada, com o visor dentro.
class Chapa extends MarginContainer:
	func _init() -> void:
		for l in ["left", "right"]: add_theme_constant_override("margin_" + l, 26)
		add_theme_constant_override("margin_top", 16)
		add_theme_constant_override("margin_bottom", 18)
		mouse_filter = MOUSE_FILTER_STOP

	func _draw() -> void:
		draw_style_box(Ui.caixa(Color(0, 0, 0, 0.5), 12), Rect2(Vector2(3, 7), size))
		draw_style_box(Ui.caixa(Color("2b3331"), 10, 0, Color("8c7a55")), Rect2(Vector2.ZERO, size))
		draw_style_box(Ui.caixa(Color("1a201f"), 7), Rect2(Vector2(11, 9), size - Vector2(22, 18)))
		for p in [Vector2(6, 6), Vector2(size.x - 6, 6), Vector2(6, size.y - 6), Vector2(size.x - 6, size.y - 6)]:
			draw_circle(p, 3.6, Color("c9b27a"), true, -1.0, true)
			draw_line(p - Vector2(2, 1.4), p + Vector2(2, 1.4), Color("4a3a1c"), 1.2)


## Chave de duas posições, com lâmpada.
class Chave extends Button:
	var ligada := false
	var _p := 0.0

	static func nova(v: bool, acao: Callable) -> Chave:
		var c := Chave.new()
		c.ligada = v
		c._p = 1.0 if v else 0.0
		c.flat = true
		c.custom_minimum_size = Vector2(68 if Ui.cel else 142, 40 if Ui.cel else 34)
		c.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		for e in ["normal", "hover", "pressed", "focus", "disabled"]: c.add_theme_stylebox_override(e, StyleBoxEmpty.new())
		c.pressed.connect(c._vira.bind(acao))
		return c

	func _vira(acao: Callable) -> void:
		ligada = not ligada
		queue_redraw()
		acao.call(ligada)

	func _process(dt: float) -> void:
		var alvo := 1.0 if ligada else 0.0
		if _p == alvo: return
		_p = alvo if Ui.calmo else move_toward(_p, alvo, dt * 9.0)
		queue_redraw()

	func _draw() -> void:
		var r := Rect2(size.x - 62, size.y * 0.5 - 15, 58, 30)
		if not Ui.cel: draw_string(Ui.forte, Vector2(0, size.y * 0.5 + 5), Fala.t("Ligado" if ligada else "Desligado"), HORIZONTAL_ALIGNMENT_RIGHT, size.x - 74, 13, Color("2c6a3e") if ligada else CINZA)
		draw_style_box(Ui.caixa(Color("c9b27a"), 15), r.grow(2.5))
		draw_style_box(Ui.caixa(Color("5a4522").lerp(Color("2f7a48"), _p), 13), r)
		draw_style_box(Ui.caixa(Color(0, 0, 0, 0.28), 13), Rect2(r.position, Vector2(r.size.x, 8)))
		var x := lerpf(r.position.x + 15, r.end.x - 15, _p)
		draw_circle(Vector2(x, r.get_center().y + 2), 12.5, Color(0, 0, 0, 0.35), true, -1.0, true)
		draw_circle(Vector2(x, r.get_center().y), 12.5, Color("f1ead9") if is_hovered() else Color("ddd4bf"), true, -1.0, true)
		draw_arc(Vector2(x, r.get_center().y), 9.0, PI * 1.05, PI * 1.8, 14, Color(1, 1, 1, 0.9), 1.6, true)
		for i in 3: draw_line(Vector2(x - 3 + i * 3, r.get_center().y - 4), Vector2(x - 3 + i * 3, r.get_center().y + 4), Color(0, 0, 0, 0.28), 1.0)
		if has_focus(): draw_rect(Rect2(Vector2.ZERO, size).grow(1), Color(VERMELHO, 0.8), false, 1.6)


## Miniatura da moldura do jogo, com o menu, as cores e o tamanho escolhidos.
class Maquete extends Control:
	var menu := "carretel"
	var escala := 1.0
	var epoca := true

	func _init() -> void:
		custom_minimum_size.y = 150
		texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		Telao.mini("filmes").changed.connect(queue_redraw)

	func _draw() -> void:
		var h := size.y - 4
		var r := Rect2(0, 2, minf(size.x, h * 16.0 / 9.0), h)
		r.position.x = (size.x - r.size.x) * 0.5
		var tex := Telao.mini("filmes")
		draw_rect(r.grow(4), Color("0c0a0b"))
		if tex and tex.get_size().x > 20: draw_texture_rect(tex, r, false, Color("d9b98c") if epoca else Color.WHITE)
		var k := r.size.x / 420.0
		var e := escala * k
		var l: float = {"carretel": 25.0, "lista": 62.0, "icones": 17.0}[menu] * e
		draw_rect(Rect2(r.position, Vector2(r.size.x, 20 * e)), Ui.BARRA)
		draw_rect(Rect2(r.position + Vector2(0, 20 * e), Vector2(l, r.size.y - 20 * e)), Ui.BARRA)
		var y := r.position.y + 27 * e
		for i in {"carretel": 5, "lista": 14, "icones": 14}[menu]:
			if y > r.end.y - 9 * e: break
			var c: Color = Carreteis.ETAPAS[i % Carreteis.N][2]
			if menu == "carretel":
				draw_circle(Vector2(r.position.x + l * 0.5, y + 8 * e), 8.0 * e, Color("9c95a3"), true, -1.0, true)
				draw_circle(Vector2(r.position.x + l * 0.5, y + 8 * e), 3.6 * e, c, true, -1.0, true)
				y += 24 * e
			elif menu == "lista":
				draw_rect(Rect2(r.position.x + 6 * e, y, 6 * e, 6 * e), c)
				draw_rect(Rect2(r.position.x + 16 * e, y + 1.5 * e, (24 + (i * 7) % 16) * e, 3 * e), Color(Ui.TINTA, 0.75))
				y += 11 * e
			else:
				draw_rect(Rect2(r.position.x + l * 0.5 - 3.5 * e, y, 7 * e, 7 * e), c)
				y += 12 * e
		draw_rect(Rect2(r.position + Vector2(7, 7) * e, Vector2(16, 7) * e), Ui.AMARELO)
		draw_rect(Rect2(r.position.x + r.size.x * 0.44, r.position.y + 5 * e, 44 * e, 10 * e), Color(Ui.TINTA, 0.85))
		var p := Rect2(r.position.x + l + 12 * e, r.position.y + r.size.y * 0.40, minf(210 * e, r.size.x - l - 24 * e), r.size.y * 0.52)
		draw_style_box(Ui.caixa(Color(Ui.PAINEL, 0.94), 3), p)
		draw_string(Ui.titulo, p.position + Vector2(9, 21) * e, Fala.t("Hoje no estúdio"), HORIZONTAL_ALIGNMENT_LEFT, p.size.x - 12 * e, int(19 * e), Ui.TINTA)
		draw_string(Ui.texto, p.position + Vector2(9, 37) * e, Fala.t("Assim fica a letra do jogo."), HORIZONTAL_ALIGNMENT_LEFT, p.size.x - 12 * e, int(12 * e), Ui.CINZA)
		draw_style_box(Ui.caixa(Ui.AMARELO, 2), Rect2(p.position + Vector2(9, 47) * e, Vector2(52, 14) * e))
		draw_string(Ui.forte, p.position + Vector2(9, 57.5) * e, Fala.t("Filmar"), HORIZONTAL_ALIGNMENT_CENTER, 52 * e, int(10 * e), Ui.ESCURO)


## Um disco da estante: selo colorido, nome da banda e a época.
class Disco extends Button:
	const CORES := {"": "8a5a1c", "tema": "a5262e", "mudo": "4a4a4a", "swing": "2f5f8a", "ouro": "b0803a", "bossa": "2f7a5a", "funk": "c2602a", "neon": "8a3aa5", "balada": "3a5aa5", "vinil": "7a5a3a", "agora": "3a7a8a"}
	var id := ""
	var dados := []
	var ligado := false
	var _g := 0.0
	var _em := false

	static func novo(id_: String, dados_: Array, acao: Callable) -> Disco:
		var d := Disco.new()
		d.id = id_
		d.dados = dados_
		d.flat = true
		d.custom_minimum_size = Vector2(160 if Ui.cel else 200, 64)
		d.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		d.tooltip_text = dados_[3]
		for e in ["normal", "hover", "pressed", "focus", "disabled"]: d.add_theme_stylebox_override(e, StyleBoxEmpty.new())
		d.pressed.connect(acao)
		return d

	func liga(sim: bool) -> void:
		ligado = sim
		queue_redraw()

	func _process(dt: float) -> void:
		if ligado and not Ui.calmo: _g += dt * 3.4
		elif is_hovered() == _em: return
		_em = is_hovered()
		queue_redraw()

	func _draw() -> void:
		var r := Rect2(1, 1, size.x - 2, size.y - 2)
		draw_style_box(Ui.caixa(Color("fffaf0") if ligado else Color(TINTA, 0.09 if is_hovered() else 0.03), 4, 0, VERMELHO if ligado else Color(TINTA, 0.28)), r)
		var c := Vector2(35, size.y * 0.5)
		draw_circle(c, 26, Color("17120f"), true, -1.0, true)
		for i in 4: draw_arc(c, 23.5 - i * 3.0, 0, TAU, 40, Color(1, 1, 1, 0.10), 0.8, true)
		for a in [_g, _g + PI]: draw_arc(c, 19.0, a, a + 0.5, 8, Color(1, 1, 1, 0.24), 8.0, true)
		draw_circle(c, 10.5, Color(CORES[id]), true, -1.0, true)
		draw_arc(c, 7.4, _g, _g + 2.2, 10, Color(1, 1, 1, 0.65), 1.4, true)
		draw_circle(c, 1.8, Color("17120f"), true, -1.0, true)
		draw_string(Ui.forte, Vector2(70, size.y * 0.5 - 3), Fala.t(dados[2]), HORIZONTAL_ALIGNMENT_LEFT, size.x - 72, 14 if Ui.cel else 16, TINTA)
		draw_string(Ui.texto, Vector2(70, size.y * 0.5 + 16), Fala.t(epoca()), HORIZONTAL_ALIGNMENT_LEFT, size.x - 72, 12 if Ui.cel else 14, CINZA)
		if has_focus(): draw_rect(r.grow(1), Color(VERMELHO, 0.8), false, 2.0)

	func epoca() -> String:
		if id == "": return "Conforme o ano"
		if id == "tema": return "A do menu inicial"
		return "Até %d" % dados[1] if dados[0] == 0 else ("De %d em diante" % dados[0] if dados[1] > 2100 else "%d a %d" % [dados[0], dados[1]])


## Coluna da mesa: cursor que sobe e desce, régua e a fileira de luzes com o que está soando.
class Fader extends Control:
	var nome := ""
	var canal := ""
	var valor := 0
	var _acao: Callable
	var _luz := 0.0
	var _pega := false

	static func novo(nome_: String, canal_: String, v: int, acao: Callable) -> Fader:
		var f := Fader.new()
		f.nome = nome_
		f.canal = canal_
		f.valor = v
		f._acao = acao
		f.focus_mode = FOCUS_ALL
		f.custom_minimum_size = Vector2(70, 170)
		f.mouse_default_cursor_shape = CURSOR_VSIZE
		return f

	func _trilho() -> Rect2: return Rect2(size.x * 0.5 - 4, 34, 8, size.y - 72)

	func muda(v: float) -> void:
		var n := clampi(roundi(v / 5.0) * 5, 0, 100)
		if n == valor: return
		valor = n
		_acao.call(n)
		queue_redraw()

	func _gui_input(e: InputEvent) -> void:
		var t := _trilho()
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			_pega = e.pressed
			Dedo.preso = _pega
			grab_focus()
			if not e.pressed: Sons.toque("entra")
		if e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]: muda(valor + (5 if e.button_index == MOUSE_BUTTON_WHEEL_UP else -5))
		elif (e is InputEventMouseMotion or e is InputEventMouseButton) and _pega: muda((t.end.y - e.position.y) / t.size.y * 100.0)
		elif e.is_action_pressed("ui_up", true): muda(valor + 5)
		elif e.is_action_pressed("ui_down", true): muda(valor - 5)
		else: return
		accept_event()

	func _process(dt: float) -> void:
		var i := AudioServer.get_bus_index(canal)
		var p := 0.0
		if i >= 0 and valor > 0: p = clampf((AudioServer.get_bus_peak_volume_left_db(i, 0) + 48.0) / 46.0, 0.0, 1.0)
		var antes := _luz
		_luz = p if p > _luz else move_toward(_luz, p, dt * 0.9)
		if absf(antes - _luz) > 0.002: queue_redraw()

	func _draw() -> void:
		var t := _trilho()
		var meio := size.x * 0.5
		draw_string(Ui.forte, Vector2(0, 14), Fala.t(nome), HORIZONTAL_ALIGNMENT_CENTER, size.x, 15, Color("f4e6cc"))
		draw_style_box(Ui.caixa(Color("050606"), 4), t)
		for i in 11:
			var y := t.end.y - t.size.y * i / 10.0
			draw_line(Vector2(meio + 12, y), Vector2(meio + (24 if i % 5 == 0 else 19), y), Color(1, 1, 1, 0.45 if i % 5 == 0 else 0.22), 1.2)
		var n := 14
		for i in n: # luzes: verde, âmbar, vermelho
			var y := t.end.y - t.size.y * (i + 0.5) / n
			var c := Color("58c878") if i < 9 else (Color("f2b53a") if i < 12 else Color("e8503a"))
			draw_rect(Rect2(meio - 27, y - 3.2, 9, 6.4), c if _luz * n > i + 0.3 else Color(c.darkened(0.72), 0.85))
		var y0 := t.end.y - t.size.y * valor / 100.0
		var b := Rect2(meio - 17, y0 - 10, 34, 20)
		draw_style_box(Ui.caixa(Color(0, 0, 0, 0.55), 4), Rect2(b.position + Vector2(1, 4), b.size))
		draw_style_box(Ui.caixa(Color("e9dfc8") if _pega or has_focus() else Color("cfc5ae"), 4), b)
		for d in [-5, 0, 5]: draw_line(Vector2(b.position.x + 4, y0 + d), Vector2(b.end.x - 4, y0 + d), VERMELHO if d == 0 else Color(0, 0, 0, 0.25), 2.0 if d == 0 else 1.0)
		if has_focus(): draw_rect(b.grow(3), Ui.AMARELO, false, 1.6)
		draw_string(Ui.forte, Vector2(0, size.y - 6), Fala.t("Mudo" if valor == 0 else "%d%%" % valor), HORIZONTAL_ALIGNMENT_CENTER, size.x, 16, Color("ffdf9a"))


## Relógio com o tempo de um ano em cada velocidade.
class Relogio extends Control:
	var ritmo := 1.0
	var _t := 0.0

	func _init() -> void: custom_minimum_size.y = 170

	func _process(dt: float) -> void:
		if Ui.calmo: return
		_t += dt
		queue_redraw()

	func _draw() -> void:
		var q := minf(size.y * 0.5 - 6, 84.0)
		var c := Vector2(q + 10, size.y * 0.5)
		draw_circle(c, q, Color("c9b27a"), true, -1.0, true)
		draw_circle(c, q - 5, Color("f4ead2"), true, -1.0, true)
		for i in 12:
			var d := Vector2.from_angle(TAU * i / 12.0)
			draw_line(c + d * (q - 17 if i % 3 == 0 else q - 13), c + d * (q - 9), TINTA, 3.0 if i % 3 == 0 else 1.6, true)
		var x := 2.0 * q + 42.0
		var alt := (size.y - 12.0) / 3.0
		for i in 3:
			var seg: float = load("res://scripts/principal.gd").SEG_SEMANA[i + 1] * ritmo * 52.0
			var k: Color = [Color("6aa7e0"), Color("f2b53a"), Color("e8605a")][i]
			draw_line(c, c + Vector2.from_angle(_t / seg * TAU - PI * 0.5 + i * 0.9) * (q - 22 - i * 9), k.darkened(0.15), 6.0 - i * 1.2, true)
			var y := 6.0 + (i + 0.5) * alt
			for z in i + 1: draw_colored_polygon(PackedVector2Array([Vector2(x + z * 13, y - 9), Vector2(x + z * 13 + 13, y), Vector2(x + z * 13, y + 9)]), k)
			draw_string(Ui.titulo, Vector2(x + 54, y + 10), Fala.t(Relogio.txt(seg)), HORIZONTAL_ALIGNMENT_LEFT, size.x - x - 54, 30, Color("f4e6cc"))
		draw_circle(c, 6, TINTA, true, -1.0, true)

	static func txt(s: float) -> String:
		var m := int(s) / 60
		var r := int(s) % 60
		return "%d s" % r if m == 0 else ("%d min" % m if r < 5 or m > 9 else "%d min %02d s" % [m, r])


## Lata de uma cópia no tempo; vazia fica só o contorno.
class LataCopia extends Control:
	var dados := {}
	var m: Mundo

	static func nova(d: Dictionary, m_: Mundo) -> LataCopia:
		var l := LataCopia.new()
		l.dados = d
		l.m = m_
		l.custom_minimum_size = Vector2(54, 84)
		l.tooltip_text = "%s: %s" % [d.nome, d.txt] if d else "Ainda sem cópia"
		return l

	func _draw() -> void:
		var q := minf(size.x * 0.5 - 2, 36.0)
		var c := Vector2(size.x * 0.5, size.y * 0.5)
		if dados.is_empty():
			for i in 14: draw_arc(c, q - 2, TAU * i / 14.0, TAU * (i + 0.5) / 14.0, 4, Color(1, 1, 1, 0.25), 1.6, true)
			return
		draw_circle(c + Vector2(0, 3), q, Color(0, 0, 0, 0.5), true, -1.0, true)
		draw_circle(c, q, Color("b9c2c7"), true, -1.0, true)
		draw_arc(c, q - 5, 0, TAU, 40, Color(0, 0, 0, 0.25), 1.4, true)
		draw_arc(c, q - 3, PI * 1.05, PI * 1.7, 20, Color(1, 1, 1, 0.8), 2.0, true)
		draw_rect(Rect2(c.x - q * 0.76, c.y - 10, q * 1.52, 20), Color("f4e9cd"))
		var n := maxi(0, m.semana - int(dados.semana))
		draw_string(Ui.forte, Vector2(c.x - q * 0.76, c.y + 5), Fala.t("hoje" if n == 0 else "-%d sem." % n), HORIZONTAL_ALIGNMENT_CENTER, q * 1.52, 13, TINTA)


## Teclado desenhado; as teclas que o jogo usa são coloridas e afundam quando a pessoa aperta.
class Teclado extends Control:
	signal tocou(nome)
	const FILAS := [["Esc", "F1", "F2", "F3", "F4", "F5", "F6", "F7", "F8", "F9", "F10", "F11", "F12"], ["'", "1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "-", "="], ["Q", "W", "E", "R", "T", "Y", "U", "I", "O", "P", "´", "["],
		["A", "S", "D", "F", "G", "H", "J", "K", "L", "Ç", "~"], ["Z", "X", "C", "V", "B", "N", "M", ",", ".", ";"], ["Ctrl", "Alt", "Espaço", "Alt ", "Ctrl "]]
	const RECUO := [0.0, 0.0, 0.55, 0.85, 1.35, 0.4]
	const LARGAS := {"Espaço": 6.4, "Ctrl": 1.5, "Ctrl ": 1.5, "Alt": 1.3, "Alt ": 1.3}
	const CORES := {"Espaço": "e3a63a", "1": "e3a63a", "2": "e3a63a", "3": "e3a63a", "4": "e3a63a", "M": "35a394", "L": "35a394", "T": "35a394", "K": "35a394", "F1": "35a394", "F2": "35a394", "F3": "35a394", "Ctrl": "9a8aac", "S": "d2665c", "Z": "d2665c", "Esc": "d2665c", "F11": "6a9fd0"}
	var _mostra := []
	var _aperta := {}

	func _init() -> void: custom_minimum_size = Vector2(600, 218)

	func mostra(v: Array) -> void:
		_mostra = v
		queue_redraw()

	func _input(e: InputEvent) -> void:
		if not e is InputEventKey or e.is_echo() or not is_visible_in_tree(): return
		var n: String = {KEY_SPACE: "Espaço", KEY_ESCAPE: "Esc", KEY_CTRL: "Ctrl"}.get(e.keycode, OS.get_keycode_string(e.keycode))
		if e.pressed:
			_aperta[n] = true
			if CORES.has(n):
				Sons.toque("maquina")
				tocou.emit(n)
		else: _aperta.erase(n)
		queue_redraw()

	func _draw() -> void:
		var u := (size.x - 12.0) / 13.0
		var h := (size.y - 14.0) / 6.0
		draw_style_box(Ui.caixa(Color("2b2420"), 9), Rect2(Vector2.ZERO, size))
		for i in FILAS.size():
			var x: float = 6.0 + RECUO[i] * u
			for k in FILAS[i]:
				var w: float = LARGAS.get(k, 1.0) * u
				var usa: bool = CORES.has(k)
				var baixo: bool = _aperta.has(k)
				var r := Rect2(x + 2, 9.0 + i * h + (3 if baixo else 0), w - 4, h - 7)
				var c := Color(CORES[k]) if usa else Color("4a413b")
				if _mostra and not k in _mostra: c = c.darkened(0.45)
				if not baixo: draw_style_box(Ui.caixa(c.darkened(0.5), 5), Rect2(r.position + Vector2(0, 3.5), r.size))
				draw_style_box(Ui.caixa(c.lightened(0.22) if k in _mostra or baixo else c, 5), r)
				draw_string(Ui.forte, Vector2(r.position.x, r.get_center().y + 5.5), Fala.t(k.strip_edges()), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 14 if usa else 12, Color("1b1210") if usa else Color(1, 1, 1, 0.42))
				x += w


## Tecla e o que ela faz, em uma linha da lista.
class Atalho extends HBoxContainer:
	var nomes := []

	static func partes(k: String) -> Array: return Array(k.replace("+", " ").split(" ", false))

	static func novo(k: String, txt: String) -> Atalho:
		var a := Atalho.new()
		a.nomes = partes(k)
		a.mouse_filter = MOUSE_FILTER_STOP
		a.add_theme_constant_override("separation", 10)
		var t := Ui.fixa(Ui.rot(k, 14, TINTA, true), TINTA)
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", Ui.caixa(Color("e2d5b6"), 4, 5, Color("a8976f")))
		p.add_child(t)
		p.custom_minimum_size.x = 70
		p.mouse_filter = MOUSE_FILTER_IGNORE
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		p.size_flags_vertical = SIZE_SHRINK_CENTER
		a.add_child(p)
		var d := Ui.fixa(Ui.rot(txt, 14, TINTA, false, true), TINTA)
		d.size_flags_vertical = SIZE_SHRINK_CENTER
		a.add_child(Ui.cresce(d))
		a.custom_minimum_size.y = 40
		return a
