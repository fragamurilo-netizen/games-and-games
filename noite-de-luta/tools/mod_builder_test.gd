extends SceneTree
## O editor de pacotes sem tela: criar, editar, lista colada, planilha, imagens em lote, exportar e
## instalar de volta, zip sem manifesto, ordem, e o efeito na carreira (academia com escudo e cor,
## liga com cor e lema, visual do atleta) com a volta ao original. Use um XDG_DATA_HOME vazio.

const Save := preload("res://scripts/autoload/game_manager.gd")
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _assert(ok: bool, what: String) -> void:
	print(("ok " if ok else "FALHA ") + what)
	if not ok:
		failures += 1


func _run() -> void:
	if not ModPacks.library().is_empty():
		print("Use uma pasta de testes vazia.")
		quit(1)
		return
	_table()
	_builder()
	_career()
	_new_career()
	print("Editor de pacotes: ", "OK" if failures == 0 else "%d falhas" % failures)
	quit(mini(failures, 1))


func _picture(color: Color, side := 300) -> Image:
	var img := Image.create(side, side, false, Image.FORMAT_RGBA8)
	img.fill(color)
	return img


func _table() -> void:
	_assert(ModTable.find("atletas", "alan PERES") == "Alan Peres" and ModTable.find("atletas", "Ninguém Assim") == "", "acha o nome sem ligar para maiúscula")
	var got := ModTable.parse("atletas", "Alan Peres = Tadeu Montanha (Bigorna)\nIuri Toriba = Raul Quintela\nFulano Sumido = Outro")
	_assert(got.linhas.get("Alan Peres", {}) == {"nome": "Tadeu Montanha", "apelido": "Bigorna"} and got.linhas.size() == 2 and got.sobras == ["Fulano Sumido"], "lista colada %s" % got)
	got = ModTable.parse("atletas", "\ufeffjogo;nome;apelido\r\nAlan Peres;\"Tadeu; o Bom\";\r\nIuri Toriba;;Falcão\r\n")
	_assert(got.linhas == {"Alan Peres": {"nome": "Tadeu; o Bom"}, "Iuri Toriba": {"apelido": "Falcão"}} and got.sobras.is_empty(), "planilha com aspas e vazios %s" % got)
	got = ModTable.parse("atletas", "apelido,jogo\nx,y") if false else ModTable.parse("ligas", "VANTA\tLiga Farol\tLF\t#ff8800\t102030\tLuz acesa\tFarol TV")
	_assert(got.linhas.get("VANTA", {}) == {"nome": "Liga Farol", "sigla": "LF", "lema": "Luz acesa", "canal": "Farol TV", "cor": "#ff8800", "painel": "#102030"}, "liga colada do Excel %s" % got)
	_assert(ModTable.text_of(PackedByteArray([0x4A, 0x6F, 0xE3, 0x6F])) == "João" and ModTable.text_of("João".to_utf8_buffer()) == "João", "acentos do Excel antigo")
	_assert(ModTable.owner("atletas", "/a/alan_peres (2).jpg") == "Alan Peres" and ModTable.owner("atletas", "content://x/primary%3ADownload%2FIuri%20Toriba.png") == "Iuri Toriba", "dono da imagem pelo nome do arquivo")
	var sheet := ModTable.sheet("atletas", ["Alan Peres", "Iuri Toriba"], {"Alan Peres": {"nome": "A \"B\" C"}})
	_assert(ModTable.parse("atletas", sheet).linhas == {"Alan Peres": {"nome": "A \"B\" C"}}, "planilha salva volta igual")
	for part: String in ModTable.PARTS:
		var t := Time.get_ticks_msec()
		var rows := ModTable.roster(part, null)
		var bad := rows.filter(func(r: Dictionary) -> bool: return ModTable.find(part, r.nome) == "")
		_assert(rows.size() > 30 and bad.is_empty(), "%s sem carreira: %d nomes, %d ms, %s" % [part, rows.size(), Time.get_ticks_msec() - t, bad.slice(0, 3)])


func _builder() -> void:
	var id := ModBuilder.create("Meu Pacote", "Eu")
	_assert(id.begins_with("meu-meu-pacote-") and ModBuilder.mine().size() == 1 and ModBuilder.create("", "x") == "", "criar " + id)
	_assert(ModBuilder.edit(id, "atletas", "Alan Peres", {"nome": "Tadeu Montanha", "apelido": "Bigorna"}) == "", "editar atleta")
	_assert(ModBuilder.edit(id, "atletas", "Iuri Toriba", {"nome": "Alan Peres"}) == "", "o nome que ficou livre pode ser usado")
	_assert(ModBuilder.edit(id, "atletas", "Iuri Toriba", {"nome": "Carlos Oliva"}) != "", "nome de outro atleta recusado")
	_assert(ModBuilder.edit(id, "atletas", "Iuri Toriba", {"nome": "tadeu montanha"}) != "", "nome repetido no pacote recusado")
	_assert(ModBuilder.edit(id, "atletas", "Iuri Toriba", {"nome": "x".repeat(60)}) != "", "nome comprido recusado")
	_assert(ModBuilder.edit(id, "atletas", "Iuri Toriba", {}) == "" and not ModBuilder.get_pack(id).atletas.has("Iuri Toriba"), "linha vazia some")
	_assert(ModBuilder.set_image(id, "atletas", "Alan Peres", _picture(Color.RED, 900)) == "", "foto")
	var path := ModBuilder.image_path(ModBuilder.get_pack(id), "atletas", "Alan Peres")
	_assert(FileAccess.file_exists(path) and Image.load_from_file(path).get_width() == 640, "foto reduzida")
	ModBuilder.set_image(id, "atletas", "Alan Peres", _picture(Color.BLUE))
	_assert(not FileAccess.file_exists(path), "a foto trocada sai do aparelho")
	_picture(Color.GREEN).save_png("user://Iuri Toriba.png")
	_picture(Color.GREEN).save_png("user://zzz.png")
	var got := ModBuilder.paste_images(id, "atletas", PackedStringArray(["user://Iuri Toriba.png", "user://zzz.png"]))
	_assert(got.feitos == 1 and got.sobras == ["zzz.png"], "imagens em lote %s" % got)
	ModBuilder.edit(id, "ligas", "VANTA", {"nome": "Liga Farol", "sigla": "LF", "cor": "#ff8800", "painel": "#102030", "lema": "Luz acesa"})
	ModBuilder.set_image(id, "ligas", "VANTA", _picture(Color.ORANGE))
	_assert(ModBuilder.apply() and not ModBuilder.apply(), "só relê quando algo mudou")
	_assert(ModPacks.person("Alan Peres") == "Tadeu Montanha" and ModPacks.sign("VANTA 301") == "LF 301", "vale no jogo")
	_assert(MirrorMarks.mark("ufc").c2 == "#ff8800" and MirrorBrands.sheet({"id": "ufc"}).lema == "Luz acesa" and MirrorBrands.sheet({"id": "ufc"}).cores.painel == "#102030", "cores e lema da liga")

	_assert(ModBuilder.export(id, "user://saida.cagemod") == "", "exportar")
	var rev := int(ModBuilder.get_pack(id).revisao)
	ModBuilder.export(id, "user://saida.cagemod")
	_assert(rev == 2 and int(ModBuilder.get_pack(id).revisao) == 2, "a revisão só sobe quando algo mudou")
	_assert(ModPacks.install("user://saida.cagemod") != "", "não instala por cima do que está em edição")
	var before := JSON.stringify([ModBuilder.get_pack(id).atletas, ModBuilder.get_pack(id).ligas], "", true)
	ModPacks.remove(id)
	_assert(ModPacks.library().is_empty() and ModPacks.person("Alan Peres") == "Alan Peres", "remover")
	_assert(ModPacks.install("user://saida.cagemod") == "", "outra pessoa instala o arquivo")
	var p := ModPacks.installed(id)
	_assert(JSON.stringify([p.atletas, p.ligas], "", true) == before and not p.meu, "chega igual do outro lado")
	_assert(FileAccess.file_exists(ModBuilder.image_path(p, "atletas", "Alan Peres")) and ModPacks.logo("ufc") != null, "imagens chegam junto")
	ModPacks.remove(id)

	# Zip feito à mão, sem manifesto, dentro de uma pasta.
	var zip := ZIPPacker.new()
	zip.open("user://Fotos do Zé.zip")
	for item: Array in [["Fotos do Zé/atletas/Alan Peres.png", _picture(Color.RED).save_png_to_buffer()], ["Fotos do Zé/ninguem.png", _picture(Color.RED).save_png_to_buffer()],
			["Fotos do Zé/leia-me.txt", "oi, este é um texto qualquer".to_utf8_buffer()], ["Fotos do Zé/ligas/kai.png", _picture(Color.RED).save_png_to_buffer()],
			["Fotos do Zé/atletas.csv", "jogo;nome;apelido\nIuri Toriba;Raul Quintela;".to_utf8_buffer()]]:
		zip.start_file(item[0])
		zip.write_file(item[1])
		zip.close_file()
	zip.close()
	_assert(ModPacks.install("user://Fotos do Zé.zip") == "" and ModPacks.leftovers == ["ninguem.png"], "zip sem manifesto, sobras %s" % [ModPacks.leftovers])
	p = ModPacks.library()[0]
	_assert(p.nome == "Fotos do Zé" and p.atletas.has("Alan Peres") and p.atletas["Iuri Toriba"].nome == "Raul Quintela" and ModPacks.logo("one") != null, "nomes e imagens achados: %s" % p.id)
	_assert(ModBuilder.blank("user://branco.zip") and ModPacks.install("user://branco.zip") != "", "planilhas em branco")

	# Ordem e conflito.
	var other := ModBuilder.create("Segundo", "Eu")
	ModBuilder.edit(other, "atletas", "Iuri Toriba", {"nome": "Beto Farol"})
	ModBuilder.apply()
	_assert(ModPacks.person("Iuri Toriba") == "Beto Farol" and ModPacks.clashes(other) == {p.id: 1}, "o de cima vence, e o conflito aparece")
	ModPacks.move(other, -1)
	_assert(ModPacks.person("Iuri Toriba") == "Raul Quintela", "descer muda quem vence")
	ModPacks.install("user://Fotos do Zé.zip")
	_assert(ModPacks.library()[-1].id == p.id, "atualizar não muda a ordem")
	for q: Dictionary in ModPacks.library().duplicate():
		ModPacks.remove(q.id)


## O visual como o save guarda: arredondado e com a mesma forma dos números.
func _same(a: Dictionary, b: Dictionary) -> bool:
	var x: Dictionary = JSON.parse_string(JSON.stringify(Fighter._round_map(a, 0.001)))
	var y: Dictionary = JSON.parse_string(JSON.stringify(Fighter._round_map(b, 0.001)))
	for key: String in x.merged(y):
		if JSON.stringify(x.get(key), "", true) != JSON.stringify(y.get(key), "", true):
			print("  diferente em %s: %s | %s" % [key, x.get(key), y.get(key)])
	return JSON.stringify(x, "", true) == JSON.stringify(y, "", true)


func _make() -> GameWorld:
	return load("res://scripts/ui/screens/new_career_screen.gd")._make_world({"real": false, "top": true, "role": "presidente", "funds": 1, "seed": 2027})


func _reopen(d: Dictionary) -> GameWorld:
	var got: Dictionary = Save.decode(Save.encode({}, d))["data"]
	ModPacks.fit(got)
	var w := GameWorld.from_dict(got)
	RealWorld.sync(w)
	# Como o jogo faz ao abrir: quem ficou sem pessoa no retrato ganha uma.
	preload("res://scripts/generation/portrait_cast.gd").index_of(w)
	return w


var _gym := ""
var _pack := ""
var _seed_world: GameWorld


func _career() -> void:
	var w := _make()
	_seed_world = w
	var list := ModTable.roster("atletas", w)
	_assert(list.size() > 500 and list.all(func(r: Dictionary) -> bool: return w.fighters.has(r.id)), "lista da carreira: %d atletas" % list.size())
	var alan: Fighter
	for f: Fighter in w.fighters.values():
		if f.display_name().strip_edges() == "Alan Peres":
			alan = f
	var team: Team
	for t: Team in w.teams.values():
		if t.kind == "academia" and not t.is_user and team == null:
			team = t
	_gym = team.name
	# O visual editado na carreira vai para o pacote.
	var model := Fighter.from_dict(alan.to_dict().duplicate(true))
	model.look["semente"] = 4242
	model.look["hs"] = 5
	_pack = ModBuilder.create("Carreira", "Eu")
	_assert(ModBuilder.take_model(_pack, "Alan Peres", w, model), "visual da carreira no pacote")
	ModBuilder.edit(_pack, "academias", _gym, {"nome": "Casa do Vento", "cor1": "#112233"})
	var house := ModBuilder.house_of("academias", _gym, {"nome": "Casa Nova", "cor1": "#123456"})
	_assert(house.nome == "Casa Nova" and (house.c1 as Color).is_equal_approx(Color("#123456")), "casa do escudo")
	_assert(ModBuilder.set_logo(_pack, "academias", _gym, {"simbolo": "touro"}, house) == "", "escudo da Oficina")
	var drawn: Dictionary = ModPacks.installed(_pack).academias[_gym]
	_assert(drawn.has("logo") and drawn.desenho.simbolo == "touro", "escudo guarda a imagem e o desenho")
	ModBuilder.set_image(_pack, "academias", _gym, _picture(Color.YELLOW))
	_assert(not (ModPacks.installed(_pack).academias[_gym] as Dictionary).has("desenho"), "imagem nova tira o desenho")
	ModBuilder.apply()
	var plain: Dictionary = Save.decode(Save.encode({}, w.to_dict()))["data"]
	var on := _reopen(plain)
	var t1 := on.team(team.id)
	_assert(t1.name == "Casa do Vento" and t1.color1.to_html(false) == "112233" and t1.color2 == team.color2, "academia com nome e cor")
	_assert(ModPacks.gym_logo(t1) != null and ModPacks.gym_logo(on.user_team()) == null, "escudo da academia, não o da casa do jogador")
	var f1 := on.fighter(alan.id)
	_assert(f1.vida.has("mod_look") and int(f1.look.get("semente", 0)) == 4242, "visual do pacote no atleta")
	var preset: Dictionary = ModPacks.Collections.Preset.capture(on, f1)
	_assert(JSON.stringify(preset.visual.get("hs")) == JSON.stringify(ModBuilder.get_pack(_pack).atletas["Alan Peres"].modelo.visual.get("hs")), "o mesmo cabelo")
	# Salvar e abrir sem mudar nada.
	var again := _reopen(on.to_dict())
	_assert(_same(again.fighter(alan.id).look, f1.look), "reabrir não mexe")
	# Editado depois pelo jogador: fica.
	var mine := _reopen(on.to_dict())
	mine.fighter(alan.id).look["hs"] = 9
	ModPacks.enable(_pack, false)
	_assert(int(_reopen(mine.to_dict()).fighter(alan.id).look.hs) == 9, "o que o jogador redesenhou fica")
	var off := _reopen(on.to_dict())
	var f0 := off.fighter(alan.id)
	var base := _reopen(plain)
	_assert(_same(f0.look, base.fighter(alan.id).look) and not f0.vida.has("mod_look"), "desligar devolve o visual")
	_assert(off.team(team.id).name == _gym and off.team(team.id).color1 == team.color1, "desligar devolve a academia")
	ModPacks.enable(_pack, true)


func _new_career() -> void:
	var w := _make()
	var team: Team
	for t: Team in w.teams.values():
		if t.name == "Casa do Vento":
			team = t
	_assert(team != null and team.color1.to_html(false) == "112233", "carreira nova nasce com a academia do pacote")
	var alan: Fighter
	for f: Fighter in w.fighters.values():
		if f.display_name().strip_edges() == "Alan Peres":
			alan = f
	_assert(alan != null and alan.vida.has("mod_look"), "e com o visual do atleta")
	ModPacks.remove(_pack)
	var off := _reopen(w.to_dict())
	var plain := _reopen(_seed_world.to_dict())
	# Quem nasceu já com o pacote nunca teve pessoa sorteada: recebe a sua aqui, com o mesmo corpo e semente
	# (a cor do cabelo acompanha a pessoa).
	var bare := off.fighter(alan.id).look
	var born := plain.fighter(alan.id).look
	_assert(not off.fighter(alan.id).vida.has("mod_look") and not bare.has("ed") and bare.has("gente")
		and bare.get("semente") == born.get("semente") and bare.keys().filter(func(k: String) -> bool: return not born.has(k) and k != "hc").is_empty(), "remover devolve o visual de nascença")
	_assert(off.team(team.id).name == _gym and off.team(team.id).color1.is_equal_approx(plain.team(team.id).color1), "e a academia")
