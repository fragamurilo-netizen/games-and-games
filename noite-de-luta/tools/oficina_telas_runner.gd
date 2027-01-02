extends "res://tools/mods_shots_runner.gd"
## Telas da Oficina e da lista do mod.io, uma cena por vez para ser rápido.
## xvfb-run -a -s "-screen 0 600x1300x24" godot --audio-driver Dummy --fixed-fps 60 --path . --resolution 600x1300
##   --script res://tools/design_shots.gd -- --runner=oficina_telas_runner --out=DIR --cena=comunidade

const FAKE := [["Liga do Farol", "fulana", "Fighters"], ["Calções dos anos 90", "ze_do_ringue", "Shorts"], ["Circuito Asiático completo, com juízes e cinturões", "kimura77", "Leagues"],
	["Academias do Sul", "gaucho", "Gyms"], ["Rostos 4K", "pixelpunch", "Photos"], ["Pacote Total", "octaman", "Full pack"], ["Cinema Noir", "lenteazul", "Filters"]]


func _arg(key: String, other := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % key):
			return a.substr(key.length() + 3)
	return other


func _run() -> void:
	RenderingServer.render_loop_enabled = false
	AppSettings.appearance = "claro" if "--claro" in OS.get_cmdline_user_args() else "escuro"
	AppSettings.world_real = false
	get_tree().root.add_child(load("res://scenes/main.tscn").instantiate())
	await _frames(10)
	await UIManager.screens_ready()
	if _arg("lingua") != "":
		I18n.apply(_arg("lingua"))
	for scene: String in _arg("cena", "comunidade").split(","):
		await call("_cena_" + scene)
	print("Oficina na tela · %d falhas" % fails)
	get_tree().quit(int(fails > 0))


## A lista de verdade, lida agora do mod.io, e uma cheia, de mentira, para ver a grade.
func _cena_comunidade() -> void:
	UIManager.goto("mods", {"tab": "explorar"})
	for i in 1200:
		await get_tree().process_frame
		if not ModioHub.loading and i > 30:
			break
	await get_tree().create_timer(1.5).timeout
	await _shot("comunidade_real")
	print("mod.io: %d de %d · %s" % [ModioHub.rows.size(), ModioHub.total, ModioHub.problem])
	var shots := MenuShots.KEYS
	for i in FAKE.size():
		var url := "https://exemplo/%d.png" % i
		ModioHub._covers[url] = MenuShots.photo(shots[i % shots.size()]) if i != 3 else null
		ModioHub.rows.append({"id": 100 + i, "nome": FAKE[i][0], "autor": FAKE[i][1], "resumo": "Um pacote de exemplo para ver a folha do mod por inteiro.", "texto": "", "pagina": ModioHub.page(), "capa": url,
			"baixados": 1234 * (i + 1), "votos": 40, "gostaram": 93, "etiquetas": [FAKE[i][2]], "arquivo": {"id": 1, "nome": "x.cagemod", "tamanho": 2400000 * (i + 1), "versao": "1.0", "novidades": "", "md5": "", "link": "https://x", "vence": 0, "quando": 0}})
	await _frames(6)
	await _shot("comunidade_cheia")
	UIManager.current()._mod(ModioHub.rows[-5])
	await _shot("comunidade_folha")
	UIManager.close_all_modals()
	ModioHub.problem = ModioHub.OFFLINE
	ModioHub.rows = []
	UIManager.current().refresh()
	await _shot("comunidade_sem_rede")


## Quadros com a luta do palco desenhando: o palco entra alguns quadros depois da tela.
## Espera sem desenhar: só os últimos quadros contam para a foto (precisa de --fixed-fps).
func _still(n := 40) -> void:
	RenderingServer.render_loop_enabled = false
	for i in n:
		if i == n - 6:
			RenderingServer.render_loop_enabled = true
		await get_tree().process_frame
	RenderingServer.render_loop_enabled = true


func _live(n := 40) -> void:
	for i in n:
		await get_tree().process_frame


func _cena_entrada() -> void:
	UIManager.goto("menu")
	UIManager.push("workshop")
	await _live(30)
	await _shot("oficina_entrada")


func _cena_filtro() -> void:
	await _kind("filtro")


func _cena_camera() -> void:
	await _kind("camera")


## A lista, uma pronta escolhida, o editor numa aba do meio e a página de um campo.
func _kind(kind: String) -> void:
	UIManager.goto("menu")
	UIManager.push("workshop", {"kind": kind})
	await _live(60)
	await _shot("oficina_%s_lista" % kind)
	var s: BaseScreen = UIManager.current()
	var preset: Dictionary = Workshop.presets(kind)[mini(2, Workshop.presets(kind).size() - 1)]
	s._choose(preset.id)
	s._list.current = null
	s.refresh()
	await _live(40)
	await _shot("oficina_%s_escolha" % kind)
	s._open_editor(preset)
	await _live(30)
	await _shot("oficina_%s_editor" % kind)
	var groups := DesignSpec.groups(Workshop.fields(kind))
	if groups.size() > 1:
		s._turn_to(groups[1])
		await _live(30)
		await _shot("oficina_%s_editor2" % kind)
	for f: Dictionary in Workshop.fields(kind):
		if f.tipo in ["cor", "varios"]:
			s._turn_to(f.grupo)
			s._open_page(f)
			await _live(20)
			await _shot("oficina_%s_campo" % kind)
			break


## O pacote de transmissão: a lista com a amostra inteira, cada grupo na cena dele, as grades e a tela toda.
func _cena_transmissao() -> void:
	UIManager.goto("menu")
	UIManager.push("workshop", {"kind": "transmissao"})
	await _live(150)
	await _shot("oficina_tv_lista")
	var s: BaseScreen = UIManager.current()
	var row: Dictionary = Workshop.find("transmissao", "jogo:" + _arg("pacote", "sabado"))
	s._choose(row.id)
	s._open_editor(row)
	var only := _arg("grupos", "")
	for group: String in DesignSpec.groups(Workshop.fields("transmissao"), s._draft):
		if only != "" and group not in only.split("/"):
			continue
		s._turn_to(group)
		await _live(100 if group != "Confronto" else 130)
		await _shot("oficina_tv_%s" % group.to_lower().validate_filename())
	for k: String in ["placar", "letra"]:
		if only != "" and k not in only.split("/"):
			continue
		var f := DesignSpec.field(Workshop.fields("transmissao"), k)
		s._turn_to(f.grupo)
		s._open_page(f)
		await _live(60)
		await _shot("oficina_tv_grade_%s" % k)
		s.editor_back()
	s._turn_to("Placar")
	s._spread(true)
	await _live(100)
	await _shot("oficina_tv_toda")
	_check(s._holder.size == s.get_viewport_rect().size, "o palco cobre a tela")
	s.editor_back()
	await _live(4)
	_check(not s._full and s._holder.size.x < s.get_viewport_rect().size.x + 1.0, "voltar devolve o palco ao lugar")


## A lista com miniaturas, o editor em cada grupo, a camada aberta e as grades dela.
func _cena_calcao() -> void:
	UIManager.goto("menu")
	UIManager.push("workshop", {"kind": "calcao"})
	await _live(50)
	await _shot("oficina_calcao_lista")
	var s: BaseScreen = UIManager.current()
	var row: Dictionary = Workshop.presets("calcao")[2]
	s._choose(row.id)
	s._open_editor(row)
	await _live(30)
	await _shot("oficina_calcao_cores")
	s._turn_to("Desenho")
	await _live(30)
	await _shot("oficina_calcao_desenho")
	s._enter_item(DesignSpec.field(Workshop.fields("calcao"), "camadas"), 1)
	await _live(40)
	await _shot("oficina_calcao_camada")
	for k: String in ["motivo", "perna"]:
		var f := DesignSpec.field(s._target_fields(), k)
		if SpecList.wide(f):
			s._open_page(f)
			await _live(40)
			await _shot("oficina_calcao_grade")
			s.editor_back()
	s.editor_back()
	s._go_to(DesignSpec.field(Workshop.fields("calcao"), "camadas"))
	await _live(10)
	await _shot("oficina_calcao_nova")
	s._add_item(DesignSpec.field(Workshop.fields("calcao"), "camadas"), {"tipo": "bandeira"})
	s._open_page(DesignSpec.field(s._target_fields(), "pais"))
	await _live(40)
	await _shot("oficina_calcao_paises")
	s.editor_back()
	s.editor_back()
	for i in 3:
		s._shuffle()
	await _live(30)
	await _shot("oficina_calcao_sorteado")
	s._turn_to("Corte")
	await _live(20)
	await _shot("oficina_calcao_corte")


## O treino repetindo golpe, combinação e queda, e as grades de golpes.
func _cena_golpes() -> void:
	UIManager.goto("menu")
	UIManager.push("workshop", {"kind": "golpes"})
	await _live(70)
	await _shot("oficina_golpes_lista")
	var s: BaseScreen = UIManager.current()
	var row: Dictionary = Workshop.presets("golpes")[2]
	s._choose(row.id)
	s._open_editor(row)
	await _live(50)
	await _shot("oficina_golpes_jeito")
	s._turn_to("Combinações")
	await _live(50)
	await _shot("oficina_golpes_combos")
	s._add_item(DesignSpec.field(Workshop.fields("golpes"), "combos"), {"g1": "jab", "g2": "direto", "g3": "gancho_figado", "b3": false})
	await _live(44)
	await _shot("oficina_golpes_combo")
	s._open_page(DesignSpec.field(s._target_fields(), "g4"))
	await _live(30)
	await _shot("oficina_golpes_grade")
	s._change("g4", "chute_alto")
	await _live(70)
	await _shot("oficina_golpes_grade2")
	s.editor_back()
	s.editor_back()
	s._turn_to("Agarrado")
	await _live(70)
	await _shot("oficina_golpes_agarrado")


func _cena_movimento() -> void:
	UIManager.goto("menu")
	UIManager.push("workshop", {"kind": "movimento"})
	await _live(70)
	await _shot("oficina_movimento_lista")
	var s: BaseScreen = UIManager.current()
	for n in [0, 9]:
		var row: Dictionary = Workshop.presets("movimento")[n]
		s._choose(row.id)
		s._open_editor(row)
		await _live(60)
		await _shot("oficina_movimento_%s" % row.id)
		s._turn_to("Pés")
		await _live(20)
		await _shot("oficina_movimento_%s_pes" % row.id)
		s._leave()
		await _live(4)


func _cena_noite() -> void:
	UIManager.goto("menu")
	UIManager.push("workshop", {"kind": "noite"})
	await _live(90)
	await _shot("oficina_noite_lista")
	var s: BaseScreen = UIManager.current()
	var row: Dictionary = Workshop.presets("noite")[int(_arg("noite", "8"))]
	s._choose(row.id)
	s._open_editor(row)
	await _live(150)
	await _shot("oficina_noite_entrada")
	s._turn_to("Antes da luta")
	await _live(60)
	await _shot("oficina_noite_canto")
	s._turn_to("Vitória")
	await _live(70)
	await _shot("oficina_noite_vitoria")
	await _live(50)
	await _shot("oficina_noite_vitoria2")


const Sample := preload("res://tools/career_editor_probe.gd")
const WhoSheet := preload("res://scripts/ui/workshop/who_sheet.gd")


func _career() -> Fighter:
	var w: GameWorld = Sample.scene_world()
	w.tut = {"on": false, "tips_on": false, "skipped": true}
	GameManager.world = w
	return w.fighter((w.bouts.values()[0] as Bout).a)


## O editor de competições aberto pela página de uma liga: um estilo pronto, um nome novo e a liga trocada na carreira.
## `--casa=ksw`, `--real`, `--grupos=Marca/Regras`.
func _cena_competicao() -> void:
	RealWorld.pending = true
	MirrorWorld.pending = not ("--real" in OS.get_cmdline_user_args())
	GameManager.world = Career.new_career("Teste", "TST", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 250000.0, 2027)
	GameManager.world.tut = {"on": false, "tips_on": false, "skipped": true}
	RealWorld.activate(true, not ("--real" in OS.get_cmdline_user_args()))
	var id := _arg("casa", "ksw")
	var fict := LeagueSheet.mirror()
	var route := ""
	for it: Array in LeagueSheet.houses(fict):
		if it[0] == id:
			route = it[1]
	UIManager.goto("menu")
	UIManager.push("competicao", {"series": route, "tab": "casa"})
	await _frames(20)
	await _shot("liga_antes")
	var line := UIManager.current().find_child("EditarLiga", true, false)
	_check(line != null, "a página da liga tem Editar a liga")
	if line == null:
		return
	load("res://scripts/ui/workshop/who_sheet.gd").edit_league(id)
	await _still(20)
	var s: BaseScreen = UIManager.current()
	_check(s.screen_name == "workshop" and s._stage is StudioLeague, "abre a Oficina com a liga")
	await _shot("liga_marca_0")
	var towns: int = s._draft.cidades.size()
	s._borrow()
	await _still(10)
	await _shot("liga_estilos")
	s._choose("jogo:" + _arg("estilo", "neon"))
	s._bring_in("")
	_check(s._draft.nome != "" and s._draft.cidades.size() == towns, "o estilo pronto não apaga o nome nem as cidades")
	s._change("nome", "Furacão FC")
	s._change("sigla", "FFC")
	s._change("lema", "Ninguém dorme")
	s._change("palco", "hexagono")
	s._change("rounds", 2)
	s._change("evento", "Furacão {n}: {cidade}")
	var only := _arg("grupos", "")
	for group: String in DesignSpec.groups(Workshop.fields("competicao"), s._draft):
		if only != "" and group not in only.split("/"):
			continue
		s._turn_to(group)
		await _still(90 if group in ["Regras", "Transmissão"] else 40)
		await _shot("liga_%s" % group.to_lower().validate_filename())
	s._stage.show_scene("regras")
	await _still(6)
	await _shot("liga_quadro_regras")
	s._save()
	await _frames(20)
	_check(String(I18n.in_world(route)) in ["Furacão FC", "FFC"], "a liga troca de nome na carreira: " + I18n.in_world(route))
	await _shot("liga_depois")


## Um pacote montado com criações, capa e fotos: a prévia antes de instalar, as chaves das partes, a cópia editável,
## o editor com a aba de criações, a conferência e o caminho até o mod.io.
func _cena_pacotes() -> void:
	_career()
	var dir := OS.get_user_data_dir() + "/prova_telas/"
	DirAccess.make_dir_recursive_absolute(dir)
	var id := ModBuilder.create("Liga do Farol", "fulana")
	ModBuilder.describe(id, {"nome": "Liga do Farol", "autor": "fulana", "resumo": "Nomes, fotos, calções e a transmissão da Liga do Farol.", "licenca": "Livre para usar"})
	var people := ModTable.roster("atletas", null)
	for i in 5:
		ModBuilder.edit(id, "atletas", people[i].nome, {"nome": ["Tadeu Montanha", "Raul Quintela", "Ivo Barreto", "Lino Prado", "Caio Serra"][i], "apelido": "Farol"})
		var photo := MenuShots.photo(MenuShots.KEYS[i % MenuShots.KEYS.size()]).get_image()
		photo.decompress()
		ModBuilder.set_image(id, "atletas", people[i].nome, photo.get_region(Rect2i(photo.get_width() / 3, 0, photo.get_height() * 3 / 4, photo.get_height())))
	ModBuilder.edit(id, "ligas", "VANTA", {"nome": "Liga Farol", "sigla": "LF"})
	for it: Array in [["calcao", 2, "Calção do Farol"], ["filtro", 3, "Neblina"], ["transmissao", 2, "Farol TV"]]:
		ModBuilder.add_creation(id, it[0], it[2], Workshop.presets(it[0])[it[1]].dados)
	UIManager.goto("menu")
	UIManager.push("mod_editor", {"id": id})
	await _frames(6)
	var page := UIManager.current()
	page._ship()
	await _shot("pacote_falta_capa")
	_check(UIManager._modals.back().find_children("*", "Button", true, false).any(func(b: Button) -> bool: return b.text.to_lower() == "arrumar capa e dados"), "sem capa, o botão leva à capa")
	UIManager.close_all_modals()
	var cover := MenuShots.photo(MenuShots.KEYS[1]).get_image()
	cover.decompress()
	page._use_cover(cover)
	await _shot("pacote_dados")
	UIManager.close_all_modals()
	page._ship()
	await _shot("pacote_conferir")
	UIManager.close_all_modals()
	page._part = "criacoes"
	page.refresh()
	await _shot("pacote_criacoes")
	page._creation("calcao", ModBuilder.get_pack(id).criacoes.calcao.keys()[0])
	await _shot("pacote_criacao")
	UIManager.close_all_modals()
	page._bring()
	await _shot("pacote_trazer")
	UIManager.close_all_modals()
	page._part = "ligas"
	page.refresh()
	page._card("VANTA")
	await _shot("pacote_liga")
	UIManager.close_all_modals()
	_check(ModBuilder.export(id, dir + "farol.cagemod") == "", "exporta")
	page._publish(dir + "farol.zip")
	await _shot("pacote_modio")
	UIManager.close_all_modals()
	ModPacks.remove(id)
	UIManager.goto("menu")

	# Agora do lado de quem recebe.
	UIManager.push("mods", {"file": dir + "farol.cagemod"})
	await _frames(10)
	_check(not UIManager._modals.is_empty() and ModPacks.library().is_empty(), "abrir o arquivo mostra a prévia sem instalar")
	await _shot("chegada")
	var keys := UIManager._modals.back().find_child("Parte_fotos", true, false) as OptionRow
	keys.nudge(1)
	await _frames(4)
	await _tap("Instalar")
	await _frames(10)
	var got := ModPacks.installed(id)
	_check(not got.is_empty() and got.fora == ["fotos"], "instala sem as fotos %s" % [got.get("fora")])
	await _shot("instalados")
	UIManager.current()._details(got)
	await _shot("instalado_folha")
	UIManager.close_all_modals()
	UIManager.current()._changes(got)
	await _shot("instalado_muda")
	UIManager.close_all_modals()
	var loose := []
	for it: Array in [["camera", 2], ["rosto", 1]]:
		var row: Dictionary = Workshop.presets(it[0])[it[1]]
		Workshop._write(dir + it[0] + ".json", Workshop.parcel(it[0], {"nome": row.nome, "autor": "", "dados": row.dados}))
		loose.append(dir + it[0] + ".json")
	UIManager.current()._dropped(PackedStringArray(loose + [dir + "farol.cagemod", dir + "nada.pdf"]))
	await _shot("chegada_varios")
	await _tap("Trazer para o jogo")
	await _frames(6)
	_check(Workshop.mine("camera").size() == 1 and Workshop.mine("rosto").size() == 1, "as criações soltas ficaram na Oficina")


## A edição rápida: escrever o nome, trocar a foto, mexer nas abas, passar para o próximo e desfazer.
func _cena_editar() -> void:
	var f := _career()
	UIManager.goto("menu")
	UIManager.push("fighter", {"id": f.id})
	await _frames(20)
	(UIManager.current().find_child("EditAthlete", true, false) as Button).pressed.emit()
	await _frames(20)
	var s: BaseScreen = UIManager.current()
	_check(s.screen_name == "athlete_edit", "Editar abre a edição rápida")
	await _shot("editar_ficha")
	var was := f.display_name()
	s._name.text = "Zeca Trovoada"
	s._name.text_submitted.emit(s._name.text)
	await _frames(4)
	_check(f.display_name() == "Zeca Trovoada" and UIManager.get_viewport().gui_get_focus_owner() == s._nick, "Enter no nome vale e passa ao apelido: " + f.display_name())
	s._nick.text = "Martelo"
	var img := Image.create(800, 1000, false, Image.FORMAT_RGB8)
	img.fill(Color("#6d7f93"))
	img.fill_rect(Rect2i(280, 200, 240, 320), Color("#b98662"))
	_check(s._use_photo(img) and s._edit.has_photo(), "foto trocada")
	await _frames(20)
	_check(s._commit() and f.nickname == "Martelo", "apelido escrito")
	await _shot("editar_foto")
	# O teclado do celular sobe: o campo continua à vista, e volta ao lugar quando ele fecha.
	var page: Control = UIManager.main
	page.keyboard_px = int(DisplayServer.window_get_size().y * 0.5)
	s._nick.grab_focus()
	await _frames(4)
	var low: float = s._nick.get_global_rect().end.y
	_check(low < UILayout.viewport.y * 0.5 and s._nick.get_global_rect().position.y > 0.0, "o campo fica acima do teclado (%d)" % low)
	page.keyboard_px = -1
	await _frames(4)
	_check(is_zero_approx(page.position.y), "a tela desce quando o teclado fecha")
	for tab: String in ["atributos", "visual"]:
		s.pick_section(tab)
		await _frames(6)
		await _shot("editar_" + tab)
	s.pick_section("ficha")
	s._rows.get_node("Row_height_cm").nudge(1)
	s._choose("nation")
	await _frames(8)
	await _shot("editar_pais")
	UIManager.close_all_modals()
	if s._list.size() > 1:
		s._step(1)
		await _frames(8)
		_check(s._f != f, "a seta passa para o próximo")
		await _shot("editar_proximo")
	var left := 12
	while not s._trail.is_empty() and left > 0:
		s._step_back()
		left -= 1
		await _frames(2)
	_check(f.display_name() == was and not s._edit.has_photo() and s._f == f, "Desfazer volta tudo e ao mesmo atleta: " + f.display_name())
	UIManager.handle_back()
	await _frames(10)
	_check(UIManager.current().screen_name == "fighter", "Pronto volta para a página do atleta")


## Os editores abertos num atleta da carreira, a volta para a ficha e para onde vai uma criação.
func _cena_atleta() -> void:
	var f := _career()
	var w := GameManager.world
	UIManager.goto("menu")
	UIManager.push("fighter", {"id": f.id})
	await _frames(20)
	for kind: String in ["calcao", "golpes", "noite", "rosto"]:
		WhoSheet.edit(kind, f, w)
		await _live(70)
		await _shot("atleta_%s" % kind)
		var s: BaseScreen = UIManager.current()
		_check(s._lent() and not Workshop.has_own(kind, f), "%s abre com o que o atleta já usa" % kind)
		s._lent_more()
		if kind == "calcao":
			await _shot("atleta_mais")
		UIManager.close_all_modals()
		s._borrow()
		if kind == "calcao":
			await _live(30)
			await _shot("atleta_trazer")
		s._choose(Workshop.presets(kind).filter(s._fits)[2].id)
		s._main_action()
		s._save()
		await _frames(20)
		_check(Workshop.has_own(kind, f), "%s aplicado no atleta" % kind)
	_check(UIManager.current().screen_name == "fighter", "Aplicar volta para a página do atleta")
	UIManager.push("wardrobe", {"id": f.id, "tab": "calcao"})
	await _frames(20)
	await _shot("visual_calcao_da_oficina")
	var look := UIManager.current()
	look._randomize()
	look._undo_last()
	look._put("calcao", {})
	await _frames(10)
	_check(not Workshop.has_own("calcao", f), "voltar ao conjunto do jogo")
	await _shot("visual_calcao_do_jogo")
	look._undo_last()
	_check(Workshop.has_own("calcao", f), "desfazer traz o desenho de volta")
	look._tab = "rosto"
	look.refresh()
	await _live(40)
	await _shot("visual_rosto_da_oficina")
	look._wear_face({})
	_check(not Workshop.has_own("rosto", f), "voltar ao rosto de antes")
	await _live(40)
	await _shot("visual_rosto_de_antes")
	look._undo_last()
	_check(Workshop.has_own("rosto", f), "desfazer traz o rosto de volta")
	UIManager.push("career_editor", {"fighter": f.id})
	await _frames(20)
	await _shot("ficha_linhas")


## Trazer de outro atleta para o editor aberto: a escolha, a lista com ele no topo, só uma parte e o resultado.
func _cena_trazer() -> void:
	var f := _career()
	var w := GameManager.world
	var other: Fighter = null
	for it: Fighter in w.fighters.values():
		if it.sex == f.sex and it.id != f.id and not it.retired and it.popularity > 20.0:
			other = it
			break
	UIManager.goto("menu")
	for kind: String in ["rosto", "golpes"]:
		WhoSheet.edit(kind, f, w)
		await _live(50)
		var s: BaseScreen = UIManager.current()
		s._borrow()
		WhoSheet.choose(kind, s._only_sex(), s._copy_from)
		await _shot("trazer_%s_quem" % kind)
		UIManager.close_all_modals()
		s._copy_from(other, w)
		await _live(70)
		await _shot("trazer_%s_lista" % kind)
		s._bring_part()
		await _shot("trazer_%s_parte" % kind)
		UIManager.close_all_modals()
		var before: Dictionary = s._draft.duplicate(true)
		var group: String = {"rosto": "Pessoa", "golpes": "Armas"}[kind]
		s._bring_in(group)
		await _live(50)
		await _shot("trazer_%s_pronto" % kind)
		_check(s._draft != before, "%s: a parte trazida muda o editor" % kind)
		_check(not Workshop.has_own(kind, f), "%s: o atleta só muda em Aplicar" % kind)
		UIManager.goto("menu")


## "Usar em…": carreira, próximas carreiras e pacote.
func _cena_destino() -> void:
	var f := _career()
	UIManager.goto("menu")
	UIManager.push("workshop", {"kind": "calcao"})
	await _live(30)
	var row: Dictionary = Workshop.presets("calcao")[1]
	WhoSheet.open("calcao", row)
	await _shot("destino_carreira")
	WhoSheet._to_career(GameManager.world, "calcao", row, f.id)
	_check(Workshop.has_own("calcao", f), "a criação chega ao atleta da carreira")
	WhoSheet.open("calcao", row)
	await _tap("Novas carreiras")
	await _shot("destino_novas")
	await _tap("Pacote")
	await _shot("destino_pacote")


## O rosto: a lista com retratos, a pessoa da foto, a montagem com cada opção no próprio rosto e a cabeça da luta.
func _cena_rosto() -> void:
	UIManager.goto("menu")
	UIManager.push("workshop", {"kind": "rosto"})
	for i in 600:
		await get_tree().process_frame
		if i > 120 and Portraits.pending() == 0:
			break
	await _shot("rosto_lista")
	var s: BaseScreen = UIManager.current()
	if "--so-lista" in OS.get_cmdline_user_args():
		for box: ScrollContainer in s.find_children("*", "ScrollContainer", true, false):
			if box.get_v_scroll_bar().max_value > box.size.y + 200.0:
				box.scroll_vertical = int(box.size.y * 0.9)
		for i in 400:
			await get_tree().process_frame
			if i > 60 and Portraits.pending() == 0:
				break
		await _shot("rosto_lista_2")
		return
	s._open_editor({"id": "", "nome": "Rosto", "origem": "", "dados": {"tipo": "foto", "sexo": "m", "pessoa": 42}})
	await _live(60)
	s._open_page(DesignSpec.field(FaceDesign.fields(), "pessoa"))
	await _live(60)
	await _shot("rosto_pessoas")
	s._change("pessoa", 310)
	s.editor_back()
	s._change("tipo", "montagem")
	await _live(60)
	if s._rail_items().size() != 10:
		fails += 1
		print("  FALHOU: a montagem abre os outros grupos ", s._rail_items())
	await _shot("rosto_montagem")
	for k: String in ["corte_de", "barba_de"]:
		s._turn_to({"corte_de": "Cabelo", "barba_de": "Barba"}[k])
		s._open_page(DesignSpec.field(FaceDesign.fields(), k))
		await _live(70)
		await _shot("rosto_" + k)
		s._change(k, {"corte_de": 30, "barba_de": 12}[k])
		s.editor_back()
	await _live(80)
	await _shot("rosto_cabelo")
	for it: Array in [["Cabelo", "hs"], ["Barba", "bd"], ["Nariz", "ns"], ["Boca", "mt"], ["Olhos", "es"], ["Formato", "fs"]]:
		s._turn_to(it[0])
		s._open_page(DesignSpec.field(FaceDesign.fields(), it[1]))
		for i in 200:
			await get_tree().process_frame
			if i > 30 and Portraits.pending() == 0:
				break
		await _shot("rosto_grade_" + it[1])
		s.editor_back()
	s._stage.show_scene("luta")
	s._sync_scenes()
	# A leitura da cabeça espera um quadro desenhado (`frame_post_draw`).
	RenderingServer.render_loop_enabled = true
	for i in 900:
		await get_tree().process_frame
		if i > 20 and HumanPortrait._queue.is_empty():
			break
	RenderingServer.render_loop_enabled = false
	if HumanPortrait.pack(HumanPortrait.key_of(s._stage._draft(), s._stage._world)).is_empty():
		fails += 1
		print("  FALHOU: a cabeça da luta não saiu do retrato montado")
	await _live(50)
	await _shot("rosto_luta")


## O criador de personagem: cada aba, uma régua andando, a volta pelo Desfazer e o que fica no atleta ao sair.
## --sexo=m|f  --abas=rosto,corpo
func _cena_criador() -> void:
	AppSettings.portrait_style = "realista"
	var seed_ := _career()
	var w := GameManager.world
	var fem := _arg("sexo", "m") == "f"
	var f := seed_
	if fem:
		f = Workshop.sample("f")
		f.id = 90001
		w.fighters[f.id] = f
	var was := f.to_dict().duplicate(true)
	UIManager.goto("menu")
	UIManager.push("look", {"id": f.id})
	var s := UIManager.current()
	await _stage_up(s)
	await _shot("criador_abrindo")
	if "--so-abrir" in OS.get_cmdline_user_args():
		var k := HumanPortrait.key_of(s._actor, w)
		print("leitura: pode %s · guardada %s · fila %d · bd %s · sementes %s" % [HumanPortrait.usable(s._actor, w), not HumanPortrait.pack(k).is_empty(), HumanPortrait._queue.size(), s._sheet("rosto").bd, HumanPortrait.pack(k).keys()])
		return
	var tabs := _arg("abas", "")
	for it: Array in s._tabs():
		if tabs != "" and not it[0] in tabs.split(","):
			continue
		s._open_tab(it[0])
		for part: Array in s._parts(it[0]):
			s._turn_to(s._part_key(part))
			await _stage_rest(s)
			await _shot("criador_%s_%s" % [it[0], String(part[1]).to_lower().replace(" ", "_")])
	s._open_tab("corpo")
	s._turn_to("corpo/Ombros e peito")
	for i in 12:
		s._change("c_ombros", i / 12.0)
		await get_tree().process_frame
	await _stage_rest(s)
	await _shot("criador_ombros")
	s._open_tab("rosto")
	s._turn_to("rosto/Queixo")
	s._change("r_maxilar", 0.9)
	await _stage_rest(s)
	await _shot("criador_maxilar")
	_check(s._dirty() and f.to_dict().hash() == was.hash(), "nada vai ao atleta antes de Pronto")
	s._compare(true)
	await _stage_rest(s)
	await _shot("criador_antes")
	s._compare(false)
	var steps: int = s._past.size()
	while not s._past.is_empty():
		s._undo()
	_check(not s._dirty() and steps >= 2, "desfazer volta ao começo (%d passos)" % steps)
	_check(Workshop.double_of(s._actor).look == Workshop.double_of(f).look, "o atleta do palco volta a ser o da carreira")
	s._open_tab("corpo")
	s._borrow()
	await _stage_rest(s)
	await _shot("criador_trazer_corpo")
	s._bring_in("")
	await _stage_rest(s)
	_check(s._dirty() and int(s._draft.altura) == f.height_cm, "corpo trazido, altura dele")
	await _shot("criador_corpo_trazido")
	s._save()
	await _frames(6)
	_check(UIManager.current() != s and BodyDesign.has_own(f) and not FaceDesign.touched(f), "Pronto leva o corpo ao atleta e deixa o rosto")
	print("criador: ", f.display_name(), " ", f.look.get("regua_corpo", {}).size(), " réguas de corpo")


## Tatuagens: a escolha com filtros, cada lugar da pele de perto, o toque no corpo e o arrasto.
## --sexo=m|f  --lugares=back,forearm
func _cena_tinta() -> void:
	AppSettings.portrait_style = "realista"
	var f := _career()
	var w := GameManager.world
	var fem := _arg("sexo", "m") == "f"
	if fem:
		f = Workshop.sample("f")
		f.id = 90001
		w.fighters[f.id] = f
	UIManager.goto("menu")
	UIManager.push("look", {"id": f.id, "tab": "tinta"})
	var s := UIManager.current()
	await _stage_up(s)
	await _shot("tinta_aba")
	var field := DesignSpec.field(Workshop.fields("tinta"), "pecas")
	s._go_to(field)
	await _stage_rest(s)
	await _shot("tinta_escolher")
	var pad: InkPad = s.content().find_children("*", "InkPad", true, false)[0]
	pad._zone = "neck"
	pad._span = "p"
	pad._sync_bar()
	pad._sift()
	await _frames(20)
	await _shot("tinta_escolher_pescoco")
	s.editor_back()
	var zones := ["back", "chest", "belly", "flank", "delt", "sleeve", "forearm", "mao", "neck", "nuca", "rosto", "cabeca", "clav", "thigh", "calf", "pe"]
	if _arg("lugares", "") != "":
		zones = _arg("lugares", "").split(",")
	for z: String in zones:
		if fem and z in InkDesign.COVERED:
			continue
		var some := InkCatalog.for_zone(z)
		s._add_item(field, InkDesign.fresh(some[3 % some.size()].id, z, -1 if z in ["forearm", "calf", "mao"] else 1))
		await _stage_rest(s)
		await _shot("tinta_" + z)
		var it: Dictionary = s._target()
		var st: StudioAthlete = s._stage
		var at := st._skin.find(it)
		_check(not at.is_empty(), z + ": a peça tem lugar na pele")
		if at.is_empty():
			continue
		var body: Human3D = st._model.get_meta("body")
		var on := st._cam.unproject_position(body.skel.global_transform * (at[0] as Vector3)) * st._box.size / Vector2(st._view.size)
		# Um ponto a 1 cm dali, que o toque tem de ler igual.
		var own := Vector2(it.x, it.y)
		for p: Array in at[2]:
			if (p[0] as Vector3).is_equal_approx(at[0]):
				own = p[1]
		var side: Array = at[2].duplicate()
		side.sort_custom(func(p: Array, q: Array) -> bool: return absf((p[1] as Vector2).distance_to(own) - 1.1) < absf((q[1] as Vector2).distance_to(own) - 1.1))
		var want: Vector2 = side[0][1]
		var spot := st._cam.unproject_position(body.skel.global_transform * (side[0][0] as Vector3)) * st._box.size / Vector2(st._view.size)
		# Uma vizinha pode cair num vinco da malha: vale o erro do meio entre elas.
		var misses := []
		for p: Array in at[2]:
			var step: Vector2 = (p[1] as Vector2) - own
			if step.length() > 0.8 and step.length() < 2.5:
				var there := st._cam.unproject_position(body.skel.global_transform * (p[0] as Vector3)) * st._box.size / Vector2(st._view.size)
				st._grip = []
				misses.append(st._along(there - on).distance_to(step))
		st._grip = []
		var along := st._along(spot - on)
		misses.sort()
		var miss: float = misses[misses.size() / 2] if not misses.is_empty() else along.distance_to(want - own)
		var tick := Time.get_ticks_usec()
		for n in 10:
			st._along(Vector2(1, 1))
		print(z, ": o dedo leva a peça em ", (Time.get_ticks_usec() - tick) / 10000.0, " ms")
		_check(miss < 0.55, "%s: o arrasto segue a pele (erro de %.2f cm em %d vizinhos)" % [z, miss, misses.size()])
		var got := []
		var hear := func(place: Dictionary) -> void: got.append(place)
		st.skin_touched.disconnect(s._touch_skin)
		st.skin_touched.connect(hear)
		# Um tico para dentro: a vizinha pode estar bem na beira do contorno.
		spot = on.lerp(spot, 0.9)
		want = own.lerp(want, 0.9)
		st._tap(spot)
		st.skin_touched.disconnect(hear)
		st.skin_touched.connect(s._touch_skin)
		var near: bool = got.size() == 1 and (got[0].z != z or got[0].s == it.s and Vector2(got[0].x, got[0].y).distance_to(want) < 0.6)
		_check(near, "%s: o toque acha o lugar (%s, pediu %s)" % [z, got, want])
	# O dedo leva a peça.
	var t: Dictionary = s._target()
	var from := Vector2(t.x, t.y)
	s._drag_layer(Vector2(0.1, 0.2))
	s._pinch_ink(1.2, 20.0)
	_check(is_equal_approx(s._target().y, from.y + 2.0) and int(s._target().g) == 20, "arrastar e girar com os dedos")
	await _stage_rest(s)
	await _shot("tinta_arrastada")
	s._item = []
	s.refresh()
	await _stage_rest(s)
	await _shot("tinta_lista")
	s._borrow()
	await _stage_rest(s)
	await _shot("tinta_prontas")
	s._bring_in("")
	await _stage_rest(s)
	await _shot("tinta_trazida")
	s._save()
	await _frames(6)
	_check(UIManager.current() != s and not (f.look.tinta as Array).is_empty() and InkDesign.has_own(f) and not FaceDesign.touched(f), "Pronto leva as tatuagens ao atleta")


## Modelar arrastando o corpo e o rosto, aberto pelo criador.
func _cena_modelar() -> void:
	var f := _career()
	UIManager.goto("menu")
	UIManager.push("look", {"id": f.id, "tab": "corpo"})
	var s := UIManager.current()
	await _stage_up(s)
	for part: Array in s.BY_HAND:
		s._open_tab(s._tab_of(part[0], part[1]))
		s._turn_to(s._part_key(part))
		await _stage_rest(s)
		await _shot("modelar_" + part[0])
		var row: Node = s.content().find_child("Modelarem3D", true, false)
		_check(row != null, "a linha de modelar está na parte " + part[1])
		s._sculpt()
		await _frames(40)
		var pad: Control = get_tree().root.find_child("SculptPad", true, false)
		_check(pad != null, "abre o corpo para arrastar")
		if pad == null:
			continue
		pad._set_axis(0, 0.9)
		pad._set_axis(1, 0.7)
		await _frames(160)
		await _shot("modelar_" + part[0] + "_arrasta")
		pad._commit()
		await _stage_rest(s)
		_check([s._kind, s._group] == part and s._past.size() > 0, "volta para a mesma parte, com Desfazer")
		await _shot("modelar_" + part[0] + "_depois")


## A grade de cabelos e a de barbas no rosto do atleta. --sexo=m|f  --real: um atleta com rosto medido.
func _cena_cortes() -> void:
	AppSettings.portrait_style = "realista"
	var f := _career()
	var w := GameManager.world
	var fem := _arg("sexo", "m") == "f"
	if fem:
		f = Workshop.sample("f")
		f.id = 90001
		w.fighters[f.id] = f
	var desk: GameWorld = w
	if "--real" in OS.get_cmdline_user_args():
		desk = WorldEditorBase.build_now()
		for other: Fighter in desk.fighters.values():
			if other.is_female() == fem and PortraitLikeness.key_for(other, desk) != "":
				f = other
				break
	UIManager.goto("menu")
	UIManager.push("look", {"sample": f, "desk": desk, "tab": "cabelo", "accept": func(_f: Fighter): pass})
	var s := UIManager.current()
	await _stage_up(s)
	for k: String in ["hs"] if fem else ["hs", "bd"]:
		s._open_tab("cabelo" if k == "hs" else "barba")
		var t := Time.get_ticks_msec()
		s._go_to(DesignSpec.field(Workshop.fields("rosto"), k))
		print("grade ", k, ": ", Time.get_ticks_msec() - t, " ms")
		var pad: CutPad = s.content().find_children("*", "CutPad", true, false)[0]
		await _faces(pad)
		await _shot("cortes_" + k)
		pad._today = true
		pad._size = "longo" if fem else ("medio" if k == "hs" else "longa")
		pad._sync_bar()
		pad._sift()
		await _faces(pad)
		await _shot("cortes_%s_filtro" % k)
		var id: int = pad._shown[2].id
		pad._choose(null, id)
		await _stage_rest(s)
		_check(int(s._draft[k]) == id and int(RealPhotos.portrait_look(s._actor, desk).get(k, -1)) == id, "o corte escolhido vai ao atleta (%s)" % k)
		await _shot("cortes_%s_escolhido" % k)
		pad._today = false
		pad._size = ""
		pad._want = "zzz"
		pad._sift()
		_check(pad._none.visible and pad._tiles.is_empty(), "busca sem resultado avisa")


## Até os retratos à vista da grade chegarem.
func _faces(pad: CutPad) -> void:
	RenderingServer.render_loop_enabled = true
	for i in 900:
		await get_tree().process_frame
		var made := pad.find_children("*", "Portrait", true, false)
		if i > 10 and not pad._stale and not made.is_empty() and made.all(func(p: Portrait) -> bool: return p._real):
			return
	_check(false, "os retratos da grade chegaram")


func _stage_up(s: BaseScreen) -> void:
	# A leitura do rosto espera quadros desenhados (`frame_post_draw`).
	RenderingServer.render_loop_enabled = true
	for i in 900:
		await get_tree().process_frame
		if is_instance_valid(s._stage) and is_instance_valid(s._stage._model):
			break
	_check(is_instance_valid(s._stage) and is_instance_valid(s._stage._model), "o corpo chegou ao palco")
	await _stage_rest(s)


## Até o palco parar de montar e a câmera chegar.
func _stage_rest(s: BaseScreen) -> void:
	var calm := 0
	for i in 600:
		RenderingServer.render_loop_enabled = not HumanPortrait._queue.is_empty() or HumanPortrait._running
		await get_tree().process_frame
		var st: Variant = s._stage
		calm = calm + 1 if is_instance_valid(st) and st._task < 0 and st._next.is_empty() and st._rest < 0.0 else 0
		if calm > 40 and not RenderingServer.render_loop_enabled:
			return


## O logo: a lista, o editor em cada grupo, as grades, as três cenas, a criação da carreira e a tela da academia.
## O logo de uma liga, feito de dentro da ficha dela, e o escudo de uma academia num pacote.
func _logo_alheio() -> void:
	RealWorld.activate(true, true)
	UIManager.goto("menu")
	load("res://scripts/ui/workshop/who_sheet.gd").edit_league("ksw")
	await _still(20)
	var s: BaseScreen = UIManager.current()
	s._turn_to("Marca")
	await _still(20)
	await _shot("logo_liga_antes")
	s._make_inside(DesignSpec.field(Workshop.fields("competicao"), "logo"))
	await _still(20)
	var inside: BaseScreen = UIManager.current()
	_check(inside != s and inside.params.get("kind") == "logo", "a liga abre o editor de logo")
	await _shot("logo_liga_editor")
	inside._change("simbolo", "touro")
	inside._save()
	await _still(40)
	_check(UIManager.current() == s and String(s._draft.logo.get("simbolo", "")) == "touro", "o logo volta para a ficha da liga")
	await _shot("logo_liga_depois")
	s._save()
	await _still(20)
	_check(LeagueSheet.crest(LeagueSheet.now("ksw", true)) != null, "a liga usa o logo montado")
	LeagueSheet.put_on("ksw", {}, true, null)
	var id := ModBuilder.create("Liga do Farol", "fulana")
	var gym: String = ModTable.names("academias")[0]
	UIManager.goto("menu")
	UIManager.push("mod_editor", {"id": id, "part": "academias"})
	await _still(20)
	s = UIManager.current()
	s._card(gym)
	await _still(20)
	await _shot("logo_pacote_antes")
	s._make_logo("academias", gym, -1, ModBuilder.house_of("academias", gym, {"cor1": "#123456", "cor2": "#ffcc00"}), {})
	await _still(20)
	UIManager.current()._save()
	await _still(40)
	var row: Dictionary = ModBuilder.get_pack(id).academias.get(gym, {})
	_check(UIManager.current() == s and row.has("logo") and row.has("desenho"), "o pacote guarda o escudo e o desenho")
	await _shot("logo_pacote_depois")
	UIManager.close_all_modals()
	ModPacks.remove(id)


func _cena_logo() -> void:
	UIManager.goto("menu")
	UIManager.push("workshop", {"kind": "logo"})
	await _still(60)
	await _shot("logo_lista")
	var s: BaseScreen = UIManager.current()
	s._open_editor(Workshop.presets("logo")[6])
	await _still(20)
	for group: String in DesignSpec.groups(Workshop.fields("logo"), s._draft):
		s._turn_to(group)
		await _still(20)
		await _shot("logo_%s" % group.to_lower().validate_filename())
	for k: String in ["moldura", "simbolo", "montagem"]:
		var f := DesignSpec.field(Workshop.fields("logo"), k)
		s._turn_to(f.grupo)
		s._open_page(f)
		await _still(60)
		await _shot("logo_grade_%s" % k)
	for scene: String in ["tamanhos", "uso"]:
		s._stage.show_scene(scene)
		await _still(10)
		await _shot("logo_%s" % scene)
	UIManager.back()
	await _logo_alheio()
	UIManager.goto("menu")
	UIManager.push("new_career")
	await _still(20)
	s = UIManager.current()
	for role: String in ["empresario", "presidente"]:
		s._change_role(role)
		s._ufc = false
		s._setup_team = true
		s.refresh()
		await _still(20)
		await _shot("logo_casa_%s" % role)
		s._page = "marca"
		s.refresh()
		await _still(20)
		await _shot("logo_marca_%s" % role)
	var studio: Node = s.find_children("*", "VBoxContainer", true, false).filter(func(n: Node) -> bool: return n.has_method(&"_suggest"))[0]
	for tab: String in ["symbol", "frame", "color"]:
		studio.tab = tab
		studio.update_identity()
		await _still(10)
		await _shot("logo_aba_%s" % tab)
	studio._workshop()
	await _still(30)
	s = UIManager.current()
	_check(s.screen_name == "workshop" and s._kind == "logo" and LogoDesign.house.nome == studio.draft.name, "a Oficina abre com o logo da casa")
	s._change("moldura", "chama")
	s._save()
	await _still(20)
	_check(UIManager.current().screen_name == "new_career" and UIManager.current()._art.get("moldura") == "chama", "Aplicar volta para a criação com o logo")
	await _shot("logo_depois")
