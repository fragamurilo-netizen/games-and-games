extends Node
## Percorre os menus com dados reais, fotografa cada tela e confere o cfg emitido.
##   godot --path . --resolution 1600x900 -- --tool=reality/ui_menu_shot [--so=inicio,modo,...] [--casa=0] [--out=PASTA]
## Usa user://vigiados_teste/ para não tocar nos salvamentos nem nas opções do jogador.

const K = preload("res://scripts/reality/ui/kit.gd")
const L = preload("res://scripts/reality/ui/logo.gd")
const Menu = preload("res://scripts/reality/ui/menu.gd")
const Portrait = preload("res://scripts/reality/view/portrait.gd")
const House = preload("res://scripts/reality/view/house.gd")
const Plan = preload("res://scripts/reality/sim/plan.gd")
const CastGen = preload("res://scripts/reality/sim/cast_gen.gd")
const Season = preload("res://scripts/reality/sim/season.gd")

var args := {"out": "user://fotos/menus", "so": "", "casa": "1", "modos": "0"}
var menu: Menu
var studio: Portrait
var got: Dictionary = {}
var fails := 0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and "=" in a:
			args[a.substr(2).get_slice("=", 0)] = a.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(args["out"])
	L.DIR = "user://vigiados_teste/"
	_wipe_dir(L.DIR + "elencos/")
	_wipe_dir(L.DIR)
	studio = Portrait.new()
	add_child(studio)
	if args["casa"] == "1":
		var h := House.new()
		add_child(h)
		h.build(Plan.load_layout())
		GraphicsQuality.apply(get_viewport(), h, GraphicsQuality.levels()["alta"])
		h.set_daylight(20.6)
		h.set_cutaway(true)
		var cam := Camera3D.new()
		add_child(cam)
		cam.far = 900
		cam.fov = 40
		cam.position = Vector3(h.layout.W * 0.5 + 8, 13, h.layout.D * 0.5 + 26)
		cam.look_at(Vector3(h.layout.W * 0.5, 1, h.layout.D * 0.5))
		cam.make_current()
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	menu = Menu.new()
	menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(menu)
	menu.setup({"portrait": studio, "audio": null})
	menu.start.connect(func(c: Dictionary) -> void: got = c)
	if args.so == "carreira" and args.has("from"):
		L.DIR = str(args["from"]).trim_suffix("/") + "/"
		await _career()
	else:
		await _run()
	print("falhas: ", fails)
	get_tree().quit(1 if fails else 0)


func _wipe_dir(d: String) -> void:
	if DirAccess.dir_exists_absolute(d):
		for f: String in DirAccess.get_files_at(d):
			DirAccess.remove_absolute(d + f)


func check(ok: bool, what: String) -> void:
	print("ok     " if ok else "FALHOU ", what)
	if not ok:
		fails += 1


func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func want(id: String) -> bool:
	return args["so"] == "" or id in str(args["so"]).split(",")


func snap(id: String, faces := false) -> void:
	if not want(id):
		return
	await wait(0.9)
	var t0 := Time.get_ticks_msec()
	while faces and studio.pending() > 0 and Time.get_ticks_msec() - t0 < 40000:
		await get_tree().process_frame
	await wait(0.4)
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [args["out"], id], 0.9)
	print("foto ", id, " (retratos ", Time.get_ticks_msec() - t0, " ms)")


func press(txt: String, root: Node = null) -> bool:
	## Clica num botão pelo texto visível, como o jogador faria.
	for b: Node in (root if root != null else menu).find_children("*", "Button", true, false):
		if b.is_queued_for_deletion() or not (b as Button).is_visible_in_tree():
			continue
		if b.text == txt or (b is Menu.Item and b.txt == txt):
			if b.disabled:
				return false
			b.pressed.emit()
			return true
	check(false, "botão ausente: " + txt)
	return false


func go(txt: String) -> void:
	press(txt)
	await wait(0.8)


func _run() -> void:
	await wait(1.2)
	await snap("inicio_vazio")
	await go("Carreira e Salão da Fama")
	await snap("salao_vazio")
	await go("Voltar")
	_fake_data()
	menu._swap("inicio")
	await snap("inicio", true)
	await go("Carregar")
	await snap("carregar")
	await go("Voltar")
	await go("Carreira e Salão da Fama")
	await snap("salao", true)
	await go("Voltar")
	await go("Opções")
	await snap("opcoes")
	await go("Voltar")
	await go("Nova temporada")
	check(menu.where == "nova", "abre nova temporada")
	await snap("modo")
	var s: Control = menu.screen
	press("Escolher as regras")
	await snap("regras")
	(s.find_child("participantes", true, false) as HSlider).value = 14
	(s.find_child("dias", true, false) as HSlider).value = 45
	(s.find_child("voto_aberto", true, false) as Button).button_pressed = true
	press("Conhecer o elenco")
	check(s.cards.size() == 14, "elenco com 14")
	check(s._next.disabled, "participante precisa se escolher")
	await snap("elenco", true)
	var cv: Control = s.cast_view
	cv.select(3)
	press("Este sou eu")
	check(s.player == 3 and not s._next.disabled, "marca jogador")
	press("Favoritar")
	check(cv.favorites().size() == 1, "favorito gravado")
	var old: String = cv.cards[5]["nome"]
	cv.select(5)
	press("Trocar")
	check(cv.cards[5]["nome"] != old and cv.cards.size() == 14, "troca uma pessoa")
	press("Ver tudo")
	await snap("ficha_completa")
	check(s.cast_view.close_overlay(), "fecha janela")
	press("Trazer favorito")
	await snap("favoritos", true)
	s.back()
	check(s.step == 2, "voltar fecha a janela antes do passo")
	var p: String = cv.export_to("teste")
	var names: Array = cv.cards.map(func(c: Dictionary) -> String: return c["nome"])
	check(cv.import_from(p) == 14 and cv.cards.map(func(c: Dictionary) -> String: return c["nome"]) == names, "exporta e importa igual")
	check(cv.import_from(L.DIR + "opcoes.json") == 0, "recusa arquivo errado")
	check(CastGen.new().from_card(cv.cards[0]).looks["pele"] == L.looks_of(cv.cards[0])["pele"], "ficha importada vira pessoa")
	cv.select(3)
	press("Este sou eu")
	press("Editar")
	var ed: Control = cv._over
	var t0 := Time.get_ticks_msec()
	while not ed._av.ready_body() and Time.get_ticks_msec() - t0 < 15000:
		await get_tree().process_frame
	print("corpo no editor: ", Time.get_ticks_msec() - t0, " ms")
	for t: Array in ed.TABS:
		ed.show_tab(t[0])
		if t[0] == "roupa":
			ed._wear("festa")
		await snap("editor_" + t[0])
	ed.show_tab("corpo")
	ed.looks["altura"] = 1.88
	ed.card["nome"] = "Teste da Silva"
	ed.card["traits"]["humor"] = 0.91
	ed.touch()
	await wait(1.5)
	check(is_equal_approx(ed._av.looks["altura"], 1.88), "prévia recebeu a altura")
	press("Salvar", ed)
	check(cv.cards[3]["nome"] == "Teste da Silva" and is_equal_approx(L.looks_of(cv.cards[3])["altura"], 1.88), "editor salva na ficha")
	press("Voltar")
	press("Escolher as regras" if s.step == 0 else "Conhecer o elenco")
	check(s.cards[3]["nome"] == "Teste da Silva" and s.player == 3, "elenco sobrevive à volta às regras")
	press("Abrir a casa")
	check(got.get("modo") == "participante" and got.get("jogador") == 3 and got["elenco"].size() == 14, "cfg: modo, jogador, elenco")
	check(got["regras"]["voto_aberto"] == true and got["regras"]["dias"] == 45 and got["regras"]["participantes"] == 14 and got["regras"]["tema"] == "anonimos", "cfg: regras")
	check(got["seed"] is int and got["programa"] == "VIGIADOS", "cfg: semente e programa")
	var se := Season.new()
	se.create(got["regras"], got["seed"], got["elenco"], got["jogador"])
	se.run_until(se.now + 600.0)
	check(se.cast.size() == 14 and se.cast[3].nome == "Teste da Silva" and se.cast[3].is_player and is_equal_approx(se.cast[3].t("humor"), 0.91), "Season aceita o cfg e roda 10 horas")
	for m: String in ["diretor", "espectador", "sandbox"]:
		s.cfg["modo"] = m
		s.cast_view.set_mode(m)
		check(s.config()["jogador"] == -1, "modo " + m + " sem jogador")


func _fake_data() -> void:
	## Arquivos no formato que archive.gd grava, com campeões sorteados pelo gerador real.
	var r := RandomNumberGenerator.new()
	r.seed = 77
	var cast: Array = CastGen.new().make(12, "anonimos", r)
	var h: Array = []
	for i in 3:
		var c := CastGen.card(cast[i * 3 + 1])
		L.dress(c)
		h.append({"programa": ["VIGIADOS 3", "VIGIADOS Litoral", "VIGIADOS"][i], "quando": "2026-12-%02d" % (24 - i), "dias": [90, 60, 45][i], "modo": "participante", "campeao": c, "vice": cast[i].nome,
			"finalistas": [c["apelido"], cast[i].apelido, cast[i + 6].apelido], "pct": [58.4, 49.1, 71.9][i],
			"momentos": ["Dia 4. %s e %s juraram votar juntos até o fim." % [c["apelido"], cast[i].apelido], "Dia 23. A aliança rachou depois que %s ouviu o próprio nome na cozinha." % cast[i].apelido, "Dia 51. %s voltou do paredão com o maior índice da edição e mudou o rumo da casa." % c["apelido"]],
			"stats": {"beijos": 7 + i, "conflitos": 31, "audiencia": 38.2}, "depois": ["%s abriu o próprio negócio com fila na porta. 3,1 mi seguidores." % c["apelido"], "%s lançou um podcast que vive entre os mais ouvidos. 640 mil seguidores." % cast[i].apelido]})
	L.write(L.DIR + "historico.json", h)
	for q: Array in [["auto", "VIGIADOS 4", 23, "participante", 14, false], ["domingo", "VIGIADOS Litoral", 41, "diretor", 9, false], ["final", "VIGIADOS 3", 90, "espectador", 3, true]]:
		L.write(L.DIR + q[0] + ".json", {"programa": q[1], "dia": q[2], "modo": q[3], "restam": q[4], "quando": "2026-12-25 21:40:00", "fim": q[5]})
		L.write(L.DIR + q[0] + ".sav", {})


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		print("a janela recebeu pedido para fechar aos ", Time.get_ticks_msec(), " ms")


func _career() -> void:
	await wait(1.0)
	await go("Carreira e Salão da Fama")
	await snap("carreira", true)
	var path := [""]
	menu.load_save.connect(func(f: String) -> void: path[0] = f)
	press("Rever temporada")
	check(FileAccess.file_exists(path[0]), "arquivo histórico disponível")
	press("Nova edição")
	check(got.get("modo") == "espectador" and got.get("elenco", []).size() == 12, "voltar como espectador")
	var opt := menu.screen.find_children("*", "OptionButton", true, false)
	if not opt.is_empty():
		opt[0].select(3)
		press("Nova edição")
	check(got.get("modo") == "participante" and got.get("jogador") == 2, "voltar como terceiro participante")
