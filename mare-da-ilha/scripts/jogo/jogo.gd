class_name Jogo
extends Node
## Amarra tudo: cena viva do menu, carregamento, sessões, resultado, loja na ilha e progresso.

var menu: Menu
var telas: Telas
var se: Sessao = null
var vit: Vitrine = null
var som: Som
var _cl: CanvasLayer
var pico_menu := ""
var em_jogo := false
var circ := false                 # a sessão atual vale pelo circuito
var seq := 0                      # ondas seguidas sem cair
var _ondas_livres: Array = []
var _ultimo_cfg := {}
var _med := PackedFloat32Array()  # tempos de quadro da medida em curso, em ms
var _med_ini := 0
var _med_ant := 0
var medidor: Medidor
const DICAS := ["Reme com força quando a onda levantar a rabeta e só então fique em pé.", "No tubo, segure a linha alta: descer demais tira a prancha da parede.", "Manobra repetida vale menos. Varie para agradar aos juízes.",
	"Desça até o pé da onda antes de pedir a manobra: ela sai mais forte e vale mais.", "Sentado na prancha dá para largar tudo e mergulhar. Olhe no fundo: tem coisa lá.", "Quem pega a onda perde a prioridade. Espere a melhor da série.", "Prancha com mais volume rema melhor; com menos, vira mais rápido.",
	"Corte na pele chama atenção de tubarão. Trate no quiosque.", "Quilha grande segura no tubo; quilha pequena solta a rabeta.", "Aperte R depois da onda para ver o replay."]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Controle.registrar()
	get_tree().auto_accept_quit = false
	som = Som.new()
	add_child(som)
	_cl = CanvasLayer.new()
	_cl.layer = 20
	add_child(_cl)
	menu = Menu.new()
	_cl.add_child(menu)
	medidor = Medidor.new()
	_cl.add_child(medidor)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	menu.som.connect(som.interface)
	telas = Telas.new()
	telas.j = self
	telas.m = menu
	if not Perfil.salvar_ligado:
		return                      # os testes chamam o que precisam
	await abrir_menu(true)


## Mede os quadros por segundo e baixa a qualidade enquanto a placa não dá conta: quanto mais longe, mais degraus.
func _process(_dt: float) -> void:
	var t := Time.get_ticks_usec()
	if not Perfil.salvar_ligado or not Perfil.d["auto"] or se == null or not menu.carregando.is_empty() or not get_window().has_focus():
		_med_ini = t + 1500000           # espera assentar (sombreadores, troca de cena)
		_med.clear()
		return
	if t < _med_ini:
		_med_ant = t
		return
	_med.append((t - _med_ant) / 1000.0)
	_med_ant = t
	if _med.size() < 120 and (_med.size() < 8 or t - _med_ini < 2500000):
		return
	_med.sort()
	var fps := 1000.0 / maxf(_med[int(_med.size() * 0.6)], 0.01)      # um engasgo solto não conta
	_med.clear()
	_med_ini = t + 1500000
	var placa := RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())
	if fps < 42.0 and not (placa > 0.0 and placa < 9.0):      # com a placa folgada, quem segura é o processador
		for i in Perfil.degraus_a_descer(fps):
			Perfil.descer_qualidade()


func _notification(q: int) -> void:
	if q == NOTIFICATION_WM_CLOSE_REQUEST:
		Perfil.salvar()
		get_tree().quit()


# ------------------------------------------------------------------ cenas

func _carregando(titulo: String, sub: String, foto: String) -> void:
	menu.carregando = {"titulo": titulo, "sub": sub, "foto": menu.foto(foto), "f": 0.04, "dica": DICAS[randi() % DICAS.size()]}
	await get_tree().process_frame
	await get_tree().process_frame


func _tirar_sessao() -> void:
	if vit != null:
		vit.queue_free()
		vit = null
	if se != null:
		se.queue_free()
		se = null
	Engine.time_scale = 1.0
	await get_tree().process_frame


func _por_sessao(cfg: Dictionary) -> void:
	await _tirar_sessao()
	se = Sessao.new()
	se.som = som
	add_child(se)
	move_child(se, 0)
	await se.montar(cfg, func(f: float) -> void: menu.carregando["f"] = f)
	som.ligar(se)
	# a primeira imagem compila os sombreadores: deixa correr atrás da tela de carregar
	for i in 4:
		menu.carregando["f"] = 0.94 + i * 0.015
		await get_tree().process_frame


## Menu principal com um pico rolando atrás.
func abrir_menu(primeiro := false) -> void:
	em_jogo = false
	circ = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var p := pico_menu
	if p == "":
		p = ["pipeline", "teahupoo", "noronha", "cloudbreak"][randi() % 4]
	pico_menu = p
	var pc := Dados.pico(p)
	await _carregando("Swellborn" if primeiro else str(pc["nome"]), "Carregando as ondas" if primeiro else str(pc["lugar"]), "pico_" + p)
	menu.fechar()
	var ids := []
	var todos := Dados.surfistas.duplicate()
	todos.shuffle()
	for f: Dictionary in todos.slice(0, 4):
		ids.append(f["id"])
	await _por_sessao({"modo": "demo", "pico": p, "rivais": ids, "cond": {"hora": [7.2, 9.0, 16.6][randi() % 3], "festa": true}})
	se.set_process(false)
	await se.adiantar(70.0, func(f: float) -> void: menu.carregando["f"] = 0.90 + 0.09 * f)
	se.set_process(true)
	vit = Vitrine.new()
	se.add_child(vit)
	vit.montar(se)
	menu.trocar(telas.inicio())
	menu.carregando = {}
	menu.preto = 1.0
	create_tween().tween_property(menu, "preto", 0.0, 0.7)
	som.musica("menu")
	if primeiro and not bool(Perfil.d["tutorial"]) and int(Perfil.d["ondas"]) == 0 and Perfil.salvar_ligado:
		menu.perguntar("Primeira vez no mar?", "Entre num mar fácil e o jogo mostra, um passo por vez, o que apertar: pegar a onda, manobrar, entubar e voar. Completar a aula paga R$ %s." % Menu.milhar(Aula.PREMIO), "Entrar no mar", estreia, "Agora não")
		menu._pergunta["i"] = 0


func vitrine(sim: bool) -> void:
	if se == null or vit == null:
		return
	if sim:
		se.cam_externa = func(d: float) -> void: vit.passo(d, se.cam)
		se.hud.oculta = true
	else:
		vit.limpar()
		se.cam_externa = Callable()
		se.cam.h_offset = 0.0
		se.cam.cortar()


## Entra na água (ou na areia) com esta configuração.
func jogar(cfg: Dictionary, vale_circuito := false) -> void:
	circ = vale_circuito
	_ultimo_cfg = cfg
	_ondas_livres = []
	seq = 0
	var p: Dictionary = cfg["pico"] if cfg["pico"] is Dictionary else Dados.pico(cfg["pico"])
	menu.fundo(null)
	await _carregando(str(p["nome"]), str(p["lugar"]), "pico_" + str(p["id"]))
	menu.fechar()
	cfg["jogador"] = Perfil.ficha(str(cfg.get("surfista", "")))
	cfg["prancha"] = Perfil.prancha() if str(cfg.get("surfista", "")) in ["", str(Perfil.d["surfista"])] else cfg["jogador"]["prancha"]
	await _por_sessao(cfg)
	em_jogo = true
	pico_menu = str(p["id"])
	Perfil.d["pico"] = pico_menu
	se.pediu.connect(_pedido)
	se.terminou.connect(_acabou)
	se.onda_feita.connect(_onda)
	if se.escola != null:
		se.escola.passou.connect(_licao)
	menu.carregando = {}
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	som.musica("jogo")


## Primeira vez no mar: free surf no mar da escola, com a primeira aula do controle escolhido.
func estreia() -> void:
	var c: Dictionary = Escola.CFG.duplicate(true)
	c.erase("escola")
	c["titulo"] = "Primeira aula"
	await jogar(c)


## Escola de surf, com a prancha que mais ajuda a aprender e o surfista escolhido.
func escola() -> void:
	var c: Dictionary = Escola.CFG.duplicate(true)
	c["titulo"] = "Escola de surf"
	await jogar(c)


func _licao(i: int) -> void:
	som.interface("conquista")
	if i < Escola.LICOES.size():
		se.hud.avisar("Boa! Próxima: %s" % str(Escola.LICOES[i][0]).to_lower())
		return
	var primeira := not bool(Perfil.d["escola"])
	Perfil.d["escola"] = true
	if primeira:
		Perfil.ganhar(Escola.PREMIO)
	Perfil.salvar()
	se.hud.avisar("Você se formou!" + ("  +R$ %s" % Menu.milhar(Escola.PREMIO) if primeira else ""))
	se.hud.legenda("O mar é seu. Pause para voltar ao menu quando quiser.")


func _pedido(q: String) -> void:
	match q:
		"pausa":
			pausar()
		"foto":
			_foto()
		"usa":
			_usar()
		"soco":
			Perfil.d["socos"] = int(Perfil.d.get("socos", 0)) + 1
			Perfil.ganhar(1500)
			som.interface("conquista")


func pausar() -> void:
	if not em_jogo or not menu.pilha.is_empty():
		return
	se.pausar(true)
	som.pausa(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	menu.trocar(telas.pausa())


func continuar() -> void:
	menu.fechar()
	menu.fundo(null)
	som.pausa(false)
	if se != null:
		se.pausar(false)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func reiniciar() -> void:
	jogar(_ultimo_cfg, circ)


func _foto() -> void:
	var im := get_viewport().get_texture().get_image()
	var d := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
	if d == "":
		d = OS.get_user_data_dir()
	d += "/Swellborn"
	DirAccess.make_dir_recursive_absolute(d)
	var c := "%s/%s.png" % [d, Time.get_datetime_string_from_system().replace(":", "-")]
	if im.save_png(c) == OK:
		se.hud.legenda("Foto salva em %s" % c)


# ------------------------------------------------------------------ ondas, desafios, dinheiro

func _onda(r: Dictionary, valeu: bool) -> void:
	var p := str(se.mundo.pico["id"])
	Perfil.d["ondas"] = int(Perfil.d["ondas"]) + 1
	seq = 0 if r["queda"] else seq + 1
	if valeu:
		_ondas_livres.append(float(r["nota"]))
	var o := _ondas_livres.duplicate()
	o.sort()
	o.reverse()
	var tot: float = (o[0] if o.size() > 0 else 0.0) + (o[1] if o.size() > 1 else 0.0)
	var novo := Perfil.recorde(p, "nota", r["nota"])
	# toda onda completa paga um pouco; emendar manobras paga mais
	if not r["queda"] and float(r["nota"]) >= 2.0:
		var pago := int(round(float(r["nota"]) * 8.0 + maxi(se.melhor_combo - 1, 0) * 15.0) / 5.0) * 5
		Perfil.ganhar(pago)
		se.hud.legenda("+R$ %d%s" % [pago, "  combo de %d" % se.melhor_combo if se.melhor_combo > 1 else ""])
	se.melhor_combo = 0
	Perfil.recorde(p, "total", tot)
	var tubo := 0.0
	for m: Dictionary in r["manobras"]:
		if str(m["nome"]).begins_with("tubo"):
			tubo = maxf(tubo, float(m.get("tempo", 0.0)))
	if not r["queda"]:
		Perfil.recorde(p, "tubo", tubo)
	for q: Array in Desafios.conferir(p, r, tot, seq):
		se.hud.avisar("Desafio cumprido: %s  +R$ %s" % [q[0], Menu.milhar(q[4])])
		som.interface("conquista")
	if novo and float(r["nota"]) >= 5.0:
		se.hud.legenda("Novo recorde seu em %s: %.2f" % [se.mundo.pico["nome"], r["nota"]])
	Perfil.salvar()


func _acabou(r: Dictionary) -> void:
	var b: Bateria = r["bateria"]
	var ord := b.classificacao()
	var saida := {}
	if circ:
		var ids := []
		var tot := []
		var minha: Array = [("eu")] + se.cfg["ids_rivais"]
		for i: int in ord:
			ids.append(minha[i])
			tot.append(b.total_de(i))
		saida = Circuito.fechar(ids, tot)
	else:
		var lug := ord.find(se.meu_i)
		saida = {"premio": [1200, 600, 300, 100][mini(lug, 3)], "livre": true}
		Perfil.ganhar(saida["premio"])
	se.pausar(true)
	em_jogo = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	som.musica("menu")
	menu.trocar(telas.resultado(b, ord, saida, r["melhores"]))


## Melhores momentos: toca um recorte e volta à tela de onde saiu.
func ver_replay(m: Dictionary, volta: Callable) -> void:
	menu.fechar()
	menu.fundo(null)
	se.pausar(false)
	se.tocar_replay(m["g"], func() -> void:
		se.pausar(true)
		volta.call(), int(m.get("i", -1)))


# ------------------------------------------------------------------ ilha

func _usar() -> void:
	var l := se.perto_de()
	match l:
		"loja":
			_na_ilha(telas.loja())
		"quiosque":
			_na_ilha(telas.quiosque())
		"jipe":
			se.entrar_no_jipe()
		"salva_vidas":
			se.hud.legenda(telas.boletim())


func _na_ilha(t: Dictionary) -> void:
	se.pausar(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	t["voltar"] = func() -> void:
		continuar()
	menu.trocar(t)


## Prancha trocada na loja já sai na mão.
func trocar_prancha() -> void:
	if se != null and se.meu != null:
		se.eu.montar_prancha(Perfil.prancha())
		se.meu.trocar_prancha(Perfil.prancha())
