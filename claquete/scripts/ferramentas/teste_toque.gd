extends RefCounted
## O dedo de verdade nas telas do celular. Precisa de --celular e de uma janela em pé: ver tools/toque.sh.
##   --tool=toque               rolar, tocar, segurar, listas em folha, teclado e botão Voltar
##   --tool=toque --macaco=7    toques e arrastos ao acaso por todos os lugares; o que importa é não sair erro no registro

var jogo: Node
var falhas := 0
var feitos := 0


func ok(cond: bool, nome: String) -> void:
	feitos += 1
	if not cond:
		falhas += 1
		print("FALHOU: ", nome)


func passa(n := 3) -> void:
	for i in n: await jogo.get_tree().process_frame


func _bot(p: Vector2, desce: bool) -> void:
	var b := InputEventMouseButton.new()
	b.button_index = MOUSE_BUTTON_LEFT
	b.pressed = desce
	b.button_mask = MOUSE_BUTTON_MASK_LEFT if desce else 0
	b.position = p
	b.global_position = p
	jogo.get_viewport().push_input(b, true)


func toca(p: Vector2) -> void:
	_bot(p, true)
	await passa(2)
	_bot(p, false)
	await passa(4)


func arrasta(de: Vector2, ate: Vector2, passos := 8) -> void:
	_bot(de, true)
	await passa(1)
	var ant := de
	for i in passos:
		var p := de.lerp(ate, (i + 1.0) / passos)
		var m := InputEventMouseMotion.new()
		m.position = p
		m.global_position = p
		m.relative = p - ant
		m.button_mask = MOUSE_BUTTON_MASK_LEFT
		jogo.get_viewport().push_input(m, true)
		ant = p
		await passa(1)
	_bot(ate, false)
	await passa(2)


func meio(c: Control) -> Vector2: return c.get_global_rect().get_center()


func rodar(j: Node, args: Dictionary) -> int:
	jogo = j
	Ui.calmo = true
	RenderingServer.render_loop_enabled = false   # ninguém guarda os quadros; o tempo do jogo segue igual
	seed(int(args.get("macaco", "1")))
	var tela: Vector2 = jogo.get_viewport_rect().size
	var m: Mundo = load("res://scripts/ferramentas/cena.gd").partida({"semanas": args.get("semanas", "20"), "vaga": "toque%s" % args.get("macaco", "")})
	while not m.pendencias.is_empty(): m.decidir(0)
	if args.has("macaco"):
		await _macaco(m, tela, int(args.macaco))
		print("macaco %s terminou" % args.macaco)
		return 0
	await _menu(tela)
	jogo.iniciar(m)
	await passa(6)
	await _lugares(m, tela)
	print("toque: %d verificações, %d falhas" % [feitos, falhas])
	return mini(falhas, 1)


func _rolo(raiz: Node) -> ScrollContainer:
	var v := raiz.find_children("*", "ScrollContainer", true, false).filter(func(s): return s.is_visible_in_tree() and s.get_v_scroll_bar().max_value > s.get_v_scroll_bar().page + 60.0)
	v.sort_custom(func(a, b): return a.size.y > b.size.y)
	return v[0] if v else null


func _menu(tela: Vector2) -> void:
	jogo.mostrar_menu()
	await passa(4)
	var menu := jogo.get_child(0)
	menu.etapa(1)
	await passa(6)
	var r := _rolo(menu)
	ok(r != null, "a etapa da pessoa tem o que rolar")
	var antes: String = menu.opt.get("arquetipo", "")
	await arrasta(Vector2(tela.x * 0.7, tela.y * 0.84), Vector2(tela.x * 0.7, tela.y * 0.60))
	ok(r.scroll_vertical > 80, "arrastar em cima de um cartão rola a página (%d)" % r.scroll_vertical)
	ok(menu.opt.get("arquetipo", "") == antes, "arrastar não escolhe o cartão")
	menu.recua()
	await passa(4)
	ok(menu.atual == 0, "Voltar sai da primeira etapa para o começo")
	menu.etapa(1)
	menu._mesa.est.aba_pessoa = "pessoa"
	menu._mesa._monta()
	await passa(4)
	var campos: Array = menu.find_children("*", "LineEdit", true, false).filter(func(c): return c.is_visible_in_tree())
	_rolo(menu).ensure_control_visible(campos[-1])
	await passa(3)
	campos[-1].grab_focus()
	Cel.teclado_falso = tela.y * 0.42
	await passa(3)
	ok(campos[-1].get_global_rect().end.y < tela.y * 0.58, "o campo sobe acima do teclado")
	Cel.teclado_falso = 0.0
	campos[-1].release_focus()
	await passa(3)
	ok(absf(jogo.position.y) < 1.0, "a tela volta ao lugar sem o teclado")
	var o: OptionButton = menu.find_children("*", "OptionButton", true, false).filter(func(c): return c.is_visible_in_tree())[0]
	_rolo(menu).ensure_control_visible(o)
	await passa(3)
	var era := o.selected
	await toca(meio(o))
	var f := jogo.find_children("*", "FolhaCel", true, false)
	ok(f.size() == 1, "a lista abre numa folha")
	if f:
		var bs: Array = f[0].find_children("*", "PanelContainer", true, false).filter(func(c): return c.has_meta("acao"))
		var alvo: Control = bs[(era + 2) % bs.size()]
		f[0]._rola.ensure_control_visible(alvo)
		await passa(3)
		await toca(meio(alvo))
		ok(not is_instance_valid(o) or o.selected != era, "tocar numa linha da folha escolhe")
	ok(jogo.find_children("*", "FolhaCel", true, false).is_empty(), "a folha fecha depois da escolha")


func _lugares(m: Mundo, tela: Vector2) -> void:
	for l in ["roteiros", "elenco", "dados", "jornal", "acervo"]:
		jogo.ir(l)
		await passa(6)
		var r := _rolo(jogo._caixa_tela)
		ok(r != null, l + ": tem o que rolar")
		if r == null: continue
		r.scroll_vertical = 0
		await passa(2)
		var local: String = jogo.local
		var c: Vector2 = r.get_global_rect().get_center()
		await arrasta(Vector2(c.x, r.get_global_rect().end.y - 60), Vector2(c.x + 4, r.get_global_position().y + 60))
		ok(is_instance_valid(r) and r.scroll_vertical > 60, l + ": o dedo rola a lista")
		ok(jogo.local == local and not jogo.camada.visible, l + ": rolar não abre nada")
	# segurar mostra a explicação e não vale como clique
	jogo.ir("escritorio")
	await passa(6)
	var com: Array = jogo.find_children("*", "Button", true, false).filter(func(b): return b.is_visible_in_tree() and b.tooltip_text != "" and b.tooltip_text != b.text and not b.disabled and Dedo.em(jogo.get_window(), meio(b)) == b)
	ok(not com.is_empty(), "há botão com explicação")
	if com:
		var foi := [false]
		com[0].pressed.connect(func(): foi[0] = true)
		_bot(meio(com[0]), true)
		await jogo.get_tree().create_timer(0.6).timeout
		var d: Dedo = jogo.get_window().get_node("Dedo")
		ok(is_instance_valid(d._balao) and d._balao.visible, "segurar mostra a explicação")
		_bot(meio(com[0]), false)
		await passa(3)
		ok(not foi[0], "segurar não aperta o botão")
		await toca(meio(com[0]))
		ok(foi[0], "tocar aperta o botão")
	for i in 6:
		if jogo.local == "" and not jogo.camada.visible: break
		jogo.recua()
		await passa(4)
	ok(jogo.local == "" and not jogo.camada.visible, "Voltar leva até o começo")
	jogo.recua()
	await passa(4)
	ok(jogo.camada.visible, "no começo, Voltar abre a pausa")
	jogo.recua()
	await passa(4)
	ok(not jogo.camada.visible, "Voltar fecha a pausa")


## Dedo sem juízo: toca, arrasta e volta, em todos os lugares.
func _macaco(m: Mundo, tela: Vector2, semente: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = semente
	if semente % 4 == 0:
		jogo.mostrar_menu()
		for i in 5:
			jogo.get_child(0).etapa(i + 1)
			await passa(3)
			for x in 14: if jogo.m == null and jogo.get_child(0).atual > 0: await _gesto(r, tela, 0.80)
		if jogo.m == null: jogo.iniciar(m)
	else: jogo.iniciar(m)
	await passa(4)
	var ls: Array = jogo.LUGARES.keys()
	var ate := Time.get_ticks_msec() + 45000
	var i := semente
	while Time.get_ticks_msec() < ate:
		if jogo.m == null: jogo.iniciar(m)
		var l: String = ls[(i * 5) % ls.size()]
		i += 1
		for k in 5: if jogo.camada.visible: jogo._fecha_camada()
		print("em ", l)
		jogo.ir(l)
		await passa(3)
		for x in 16:
			if jogo.m == null: break
			await _gesto(r, tela, 1.0)


func _gesto(r: RandomNumberGenerator, tela: Vector2, ate: float) -> void:
	var p := Vector2(r.randf_range(8, tela.x - 8), r.randf_range(50, tela.y * ate - 10))
	var q := r.randf()
	if q < 0.70: await toca(p)
	elif q < 0.93: await arrasta(p, p + Vector2(r.randf_range(-60, 60), r.randf_range(-320, 320)), 5)
	else:
		if jogo.m == null and jogo.get_child(0).atual <= 1: return
		jogo.recua()
		await passa(2)
