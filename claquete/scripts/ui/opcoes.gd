class_name Opcoes
extends RefCounted
## Preferências de quem joga. Valem para todas as partidas e ficam em user://preferencias.cfg.

## chave: valor de fábrica
const PADRAO := {"volume": 100, "cheia": false, "escala": 100, "claro": false, "pausar": true, "quadros": 60, "calmo": false, "menu": "carretel", "epoca": true,
	"ritmo": 100, "pausa_fase": false, "pausa_vermelho": true, "pausa_foco": false, "seguir": false, "noites": "todas", "ate": 12,
	"confirmar": true, "limite": 10, "estilo_elenco": "equilibrio", "salvar": 2, "copias": true, "mudo_foco": false}
const ABAS := [["tela", "Tela e som"], ["tempo", "Tempo"], ["ajuda", "Ajuda"], ["salvar", "Salvamento"], ["teclas", "Teclas"]]
const TECLAS := [["Espaço", "Pausar ou soltar o tempo"], ["1  2  3", "Velocidade do tempo"], ["4", "Avançar até algo importante"], ["M", "Central: todos os lugares do estúdio"], ["L", "Abrir a Lia"], ["T", "Contratar todo mundo do filme em preparação"],
	["Ctrl + K", "Procurar pessoa, filme, lugar ou comando"], ["Ctrl + S", "Salvar agora"], ["Ctrl + Z", "Voltar à cópia da semana anterior"], ["Esc", "Voltar, fechar ou abrir a pausa"],
	["F1", "Guia da semana"], ["F2", "Cinemateca"], ["F3", "Camarim"], ["F11", "Tela cheia"]]


static func ler(j, k: String) -> Variant:
	if k == "menu" and not j.prefs.has_section_key("geral", "menu") and j.prefs.get_value("geral", "menu_curto", false): return "icones"   # escolha de antes da 1.5
	return j.prefs.get_value("geral", k, PADRAO[k])


static func abre(j, aba := "tela") -> void:
	var c := Ui.coluna([Ui.linha([Ui.cresce(Ui.tit("Opções", 42)), Ui.bot_ic("fechar", j._fecha_camada, "Fechar (Esc)", 18)]),
		Ui.guias(ABAS, aba, func(v): abre(j, v))], 12)
	var corpo := Ui.coluna([], 15)
	match aba:
		"tela": _tela(j, corpo)
		"tempo": _tempo(j, corpo)
		"ajuda": _ajuda(j, corpo)
		"salvar": _salvar(j, corpo)
		_: _teclas(corpo)
	var r := Ui.rola(corpo)
	r.custom_minimum_size.y = 540
	c.add_child(r)
	var pe := Ui.linha([Ui.bot("Voltar ao padrão", func():
		for k in PADRAO: if k not in ["claro", "volume", "cheia"]: j.prefs.set_value("geral", k, PADRAO[k])
		j._preferencia("escala", 100)
		abre(j, aba)), Ui.espaco()], 10)
	if j.m: pe.add_child(Ui.bot("Voltar à pausa", j.menu_pausa))
	pe.add_child(Ui.bot("Pronto", j._fecha_camada, true))
	c.add_child(pe)
	j.janela(c, 800, true)


## Uma linha: nome e explicação à esquerda, controle à direita.
static func _linha(c: Control, nome: String, txt: String, controle: Control) -> void:
	controle.size_flags_horizontal = Control.SIZE_SHRINK_END
	controle.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var t := Ui.coluna([Ui.rot(nome, 17, Ui.TINTA, true)], 0)
	if txt: t.add_child(Ui.rot(txt, 14, Ui.CINZA, false, true))
	c.add_child(Ui.linha([Ui.cresce(t), controle], 20))


static func _escolhe(j, c: Control, nome: String, txt: String, k: String, itens: Array) -> void:
	_linha(c, nome, txt, Ui.escolha(itens, ler(j, k), func(v): j._preferencia(k, v), 14))


static func _liga(j, c: Control, nome: String, txt: String, k: String) -> void:
	_linha(c, nome, txt, _chave(j, k))


static func _chave(j, k: String, depois := Callable()) -> CheckButton:
	var b := CheckButton.new()
	b.button_pressed = ler(j, k)
	b.toggled.connect(func(v):
		j._preferencia(k, v)
		if depois.is_valid(): depois.call())
	return b


static func _tela(j, c: Control) -> void:
	_linha(c, "Cores", "", Ui.escolha([[false, "Escuro"], [true, "Claro"]], Ui.claro, func(x):
		if x != Ui.claro:
			j.troca_modo()
			abre(j, "tela"), 14))
	_escolhe(j, c, "Tamanho da interface", "Aumenta letras, botões e retratos.", "escala", [[90, "90%"], [100, "100%"], [110, "110%"], [125, "125%"]])
	_escolhe(j, c, "Exibição", "F11 troca a qualquer hora.", "cheia", [[false, "Janela"], [true, "Tela cheia"]])
	_escolhe(j, c, "Quadros por segundo", "Menos quadros gastam menos bateria.", "quadros", [[30, "30"], [60, "60"], [120, "120"], [0, "Sem limite"]])
	_liga(j, c, "Menos movimento", "Corta transições e deixa os retratos parados.", "calmo")
	_linha(c, "Película da época", "A cor dos cenários muda com a década: prateada nos anos 20, desbotada nos 70.", _chave(j, "epoca", func(): if j.m: j.atualizar()))
	_linha(c, "Menu do lado", "Carretéis soltam a película com os lugares. A lista mostra todos os nomes.", Ui.escolha([["carretel", "Carretéis"], ["lista", "Lista"], ["icones", "Só ícones"]], ler(j, "menu"), func(v):
		if v == ler(j, "menu"): return
		j._preferencia("menu", v)
		if j.m: j.remonta()
		abre(j, "tela"), 14))
	c.add_child(Ui.separador())
	var v := int(ler(j, "volume"))
	var num := Ui.larg(Ui.rot("%d%%" % v, 15, Ui.CINZA, true), 48)
	var des := Ui.desliza(v, 0, 100, 5, func(n):
		num.text = "%d%%" % n
		j._preferencia("volume", int(n)))
	des.custom_minimum_size.x = 260
	_linha(c, "Volume", "", Ui.linha([des, num], 10))
	_liga(j, c, "Silenciar fora da janela", "O som para quando você muda de programa.", "mudo_foco")


static func _tempo(j, c: Control) -> void:
	_escolhe(j, c, "Duração de cada semana", "Vale para as três velocidades.", "ritmo", [[160, "Longa"], [100, "Normal"], [60, "Curta"], [35, "Relâmpago"]])
	_escolhe(j, c, "Avançar corre no máximo", "Para antes se algo importante acontecer.", "ate", [[4, "4 semanas"], [12, "12"], [26, "26"], [52, "Um ano"]])
	_escolhe(j, c, "Noites de estreia e de prêmio", "Quais cerimônias abrem em tela cheia. O resultado é o mesmo.", "noites", [["todas", "Todas"], ["minhas", "Só as que disputo"], ["nunca", "Nenhuma"]])
	c.add_child(Ui.separador())
	c.add_child(Ui.rot("Parar o tempo quando", 15, Ui.CINZA, true))
	_liga(j, c, "um filme mudar de etapa", "Começo da filmagem, da montagem e filme pronto.", "pausa_fase")
	_liga(j, c, "o caixa ficar negativo", "", "pausa_vermelho")
	_liga(j, c, "um convite estiver para vencer", "Avisa com uma semana de antecedência.", "pausar")
	_liga(j, c, "a janela perder o foco", "Ninguém filma enquanto você responde uma mensagem.", "pausa_foco")
	_liga(j, c, "Continuar sozinho depois de uma decisão", "O tempo volta à velocidade em que estava.", "seguir")


static func _ajuda(j, c: Control) -> void:
	_liga(j, c, "Confirmar gastos altos", "Botões que fazem tarefas por você pedem um segundo clique.", "confirmar")
	_escolhe(j, c, "O que é um gasto alto", "Parte do caixa num clique só.", "limite", [[5, "5%"], [10, "10%"], [25, "25%"], [50, "50%"]])
	_linha(c, "Estilo de elenco", "Como o botão Contratar todo mundo começa.", Ui.larg(Ui.opcoes(Atalhos.ESTILOS.values().map(func(x): return x[0]), Atalhos.ESTILOS.keys().find(ler(j, "estilo_elenco")), func(i): j._preferencia("estilo_elenco", Atalhos.ESTILOS.keys()[i])), 200))
	if j.m == null: return
	c.add_child(Ui.separador())
	c.add_child(Ui.rot("O que a Lia faz sozinha nesta partida", 15, Ui.CINZA, true))
	for a in Assistente.AREAS:
		var b := CheckButton.new()
		b.button_pressed = Assistente.cuida(j.m, a)
		b.toggled.connect(func(v): Assistente.entregar(j.m, a, v); j.m.salvar())
		_linha(c, Assistente.AREAS[a][0], Assistente.AREAS[a][1], b)


static func _salvar(j, c: Control) -> void:
	_escolhe(j, c, "Salvar sozinho", "Também salva a cada decisão, contrato e ao fechar o jogo.", "salvar", [[1, "Toda semana"], [2, "A cada 2"], [4, "A cada 4"], [13, "A cada 13"]])
	_liga(j, c, "Guardar cópias no tempo", "Uma da semana anterior e uma de cada começo de trimestre, com as quatro últimas.", "copias")
	if j.m == null: return
	c.add_child(Ui.separador())
	c.add_child(Ui.rot("Voltar no tempo", 15, Ui.CINZA, true))
	var v := copias(j.m)
	if v.is_empty(): c.add_child(Ui.rot("As cópias aparecem aqui conforme a partida anda.", 15, Ui.CINZA, false, true))
	for x in v:
		_linha(c, x.nome, x.txt, Ui.bot("Voltar para cá", func(): voltar(j, x.vaga)))


static func _teclas(c: Control) -> void:
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 26)
	g.add_theme_constant_override("v_separation", 11)
	for t in TECLAS:
		g.add_child(Ui.painel(Ui.rot(t[0], 15, Ui.TINTA, true), 7, Ui.PAINEL2))
		var r := Ui.rot(t[1], 16)
		r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		g.add_child(r)
	c.add_child(g)


# ---------------------------------------------------------------- cópias no tempo

## Antes de cada semana guarda a anterior; no começo do trimestre, uma cópia que fica por um ano.
static func guarda(j) -> void:
	if not ler(j, "copias"): return
	var m: Mundo = j.m
	m.salvar("semana")
	if m.semana % 13 == 0: m.salvar("copia%d" % (m.semana / 13 % 4))


## Só as cópias desta partida: outra carreira não aparece na lista.
static func copias(m: Mundo) -> Array:
	var v := []
	for k in ["semana", "copia0", "copia1", "copia2", "copia3"]:
		if not Mundo.existe(k): continue
		var r := Mundo.resumo(k)
		if r.is_empty() or r.semente != m.rng.seed or r.estudio != m.estudio.nome: continue
		r.vaga = k
		r.nome = "Semana anterior" if k == "semana" else "Começo do trimestre"
		v.append(r)
	v.sort_custom(func(a, b): return a.semana > b.semana)
	return v


static func voltar(j, vaga: String) -> void:
	var m := Mundo.abrir(vaga)
	if m == null:
		j.avisar("Essa cópia não abriu. A partida continua como estava.")
		return
	j.iniciar(m)
	m.salvar()
	j.avisar("De volta a %s." % m.data_txt(m.semana))

