extends SceneTree
## Aba Mods de ponta a ponta com um pacote fictício e um servidor local: catálogo, link direto,
## queda no meio, arquivo trocado, cancelamento, página no lugar do pacote, e a troca de nomes em
## carreira nova e em carreira já começada. Use um XDG_DATA_HOME vazio.

const PORT := 18473
const BASE := "http://127.0.0.1:18473/"
const Save := preload("res://scripts/autoload/game_manager.gd")
var failures := 0
var server := TCPServer.new()
var peers: Array = []
var files := {}
## Quantas respostas ainda saem inteiras antes de a conexão "cair" (-1: nunca cai).
var good := -1
var served := 0


func _initialize() -> void:
	_run.call_deferred()


func _assert(ok: bool, what: String) -> void:
	print(("ok " if ok else "FALHA ") + what)
	if not ok:
		failures += 1


func _process(_dt: float) -> bool:
	while server.is_connection_available():
		peers.append(server.take_connection())
	for p: StreamPeerTCP in peers.duplicate():
		p.poll()
		if p.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			peers.erase(p)
		elif p.get_available_bytes() > 0:
			_answer(p, p.get_utf8_string(p.get_available_bytes()))
	return false


func _answer(p: StreamPeerTCP, ask: String) -> void:
	if good == 0:
		p.disconnect_from_host()
		return
	good -= 1 if good > 0 else 0
	served += 1
	var data: Variant = files.get(ask.get_slice(" ", 1).trim_prefix("/"))
	if data == null:
		p.put_data("HTTP/1.1 404 Not Found\r\nContent-Length: 0\r\nConnection: close\r\n\r\n".to_utf8_buffer())
		return
	var body: PackedByteArray = data
	var from := int(ask.get_slice("bytes=", 1).get_slice("-", 0))
	var to := mini(int(ask.get_slice("bytes=", 1).get_slice("-", 1).get_slice("\r", 0)), body.size() - 1)
	if from >= body.size():
		p.put_data("HTTP/1.1 416 Range Not Satisfiable\r\nContent-Length: 0\r\nConnection: close\r\n\r\n".to_utf8_buffer())
		return
	p.put_data(("HTTP/1.1 206 Partial Content\r\nContent-Length: %d\r\nContent-Range: bytes %d-%d/%d\r\nConnection: close\r\n\r\n" % [to - from + 1, from, to, body.size()]).to_utf8_buffer())
	p.put_data(body.slice(from, to + 1))


func _pack(id: String, rev: int, book: Dictionary, images := {}) -> PackedByteArray:
	var path := "user://teste.zip"
	var zip := ZIPPacker.new()
	zip.open(path)
	var m := {"formato": ModPacks.FORMAT, "id": id, "revisao": rev, "nome": "Teste " + id, "autor": "Equipe de teste", "licenca": "Teste"}
	m.merge(book)
	images["manifesto.json"] = JSON.stringify(m).to_utf8_buffer()
	for name: String in images:
		zip.start_file(name)
		zip.write_file(images[name])
		zip.close_file()
	zip.close()
	return FileAccess.get_file_as_bytes(path)


func _list(rows: Array) -> PackedByteArray:
	return JSON.stringify({"formato": ModPacks.CATALOG_FORMAT, "pacotes": rows}).to_utf8_buffer()


func _row(id: String, rev: int, file: String) -> Dictionary:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(files[file])
	return {"id": id, "nome": id, "revisao": rev, "arquivo": file, "tamanho": files[file].size(), "sha256": h.finish().hex_encode()}


func _noise(px: int) -> PackedByteArray:
	var raw := PackedByteArray()
	raw.resize(px * px * 4)
	var r := RandomNumberGenerator.new()
	r.seed = px
	for i in raw.size() / 4:
		raw.encode_u32(i * 4, r.randi() | 0xFF000000)
	return Image.create_from_data(px, px, false, Image.FORMAT_RGBA8, raw).save_png_to_buffer()


func _run() -> void:
	if not ModPacks.library().is_empty():
		print("Use uma pasta de testes vazia.")
		quit(1)
		return
	server.listen(PORT, "127.0.0.1")
	await _network()
	_names()
	server.stop()
	print("Mods: ", "OK" if failures == 0 else "%d falhas" % failures)
	quit(mini(failures, 1))


func _network() -> void:
	var photo := _noise(900)
	files["grande.cagemod"] = _pack("grande", 1, {"atletas": {"Alan Peres": {"nome": "Tadeu Montanha", "apelido": "Bigorna", "foto": "a.png"}},
		"ligas": {"AFC": {"nome": "Liga Farol", "sigla": "LFA2", "logo": "l.png"}}, "academias": {}}, {"a.png": photo, "l.png": _noise(64)})
	files["leve.cagemod"] = _pack("leve", 1, {"atletas": {"Iuri Toriba": "Raul Quintela"}})
	files["mods/catalogo.json"] = _list([])
	files["catalogo.json"] = _list([_row("grande", 1, "grande.cagemod"), _row("leve", 1, "leve.cagemod")])
	files["pagina"] = "<html>Entre na sua conta</html>".to_utf8_buffer()
	files["lixo.cagemod"] = "PK isto não é um zip de verdade, só parece".to_utf8_buffer()
	var bytes: PackedByteArray = files["grande.cagemod"]
	_assert(bytes.size() > ModPacks.CHUNK * 2, "pacote de teste com %d partes" % ceili(float(bytes.size()) / ModPacks.CHUNK))

	_assert(await ModPacks.download(self, "ftp://exemplo") != "", "endereço sem https recusado")
	_assert(await ModPacks.download(self, "http://exemplo.com/a.cagemod") != "", "http de fora recusado")
	_assert(await ModPacks.download(self, BASE + "nada") == "O pacote não está neste endereço.", "endereço vazio")
	_assert((await ModPacks.download(self, BASE + "pagina")).begins_with("O link abre uma página"), "página no lugar do pacote")
	_assert(await ModPacks.download(self, BASE + "lixo.cagemod") != "", "arquivo inválido")
	_assert(await ModPacks.download(self, BASE + "mods/catalogo.json") != "", "catálogo vazio")
	_assert(ModPacks.library().is_empty(), "nada instalado depois das recusas")

	good = 2
	var fail := await ModPacks.download(self, BASE + "catalogo.json")
	_assert(fail.begins_with("A conexão caiu") and ModPacks.library().is_empty(), "queda no meio avisa e não instala pela metade")
	good = -1
	served = 0
	_assert(await ModPacks.download(self, BASE + "catalogo.json") == "" and ModPacks.library().size() == 2, "um toque instala tudo o que o catálogo lista")
	_assert(served == ceili(float(bytes.size()) / ModPacks.CHUNK) + 1, "continua de onde parou (%d pedidos)" % served)
	served = 0
	_assert(await ModPacks.download(self, BASE + "catalogo.json") == "" and served == 1, "segunda vez não baixa de novo")

	var changed := bytes.duplicate()
	changed[changed.size() / 2] ^= 0xFF
	files["grande.cagemod"] = _pack("grande", 2, {"atletas": {"Alan Peres": "Tadeu Montanha"}}, {"b.png": photo})
	files["catalogo.json"] = _list([_row("grande", 2, "grande.cagemod")])
	files["grande.cagemod"] = changed
	_assert(await ModPacks.download(self, BASE + "catalogo.json") != "", "arquivo diferente do catálogo recusado")
	_assert(int(ModPacks.library()[0].revisao) == 1 and ModPacks.photo(_fake("Alan Peres")) != "", "a versão instalada continua de pé")

	files["solto.cagemod"] = _pack("solto", 1, {"atletas": {"Alan Peres": "Jonas Trevo", "": "x", "Outro": 12}, "ligas": {"AFC": {"nome": "Liga Cais"}, "NADA": {"nome": "Z"}}},
		{"b.png": photo, "../../fora.txt": "x".to_utf8_buffer()})
	ModPacks.download(self, BASE + "solto.cagemod")
	await create_timer(0.02).timeout
	_assert(await ModPacks.download(self, BASE + "solto.cagemod") != "", "um download por vez")
	ModPacks.cancel()
	while ModPacks.busy:
		await process_frame
	_assert(ModPacks.error.begins_with("Download interrompido"), "botão Parar")
	_assert(await ModPacks.download(self, BASE + "solto.cagemod") == "" and ModPacks.person("Alan Peres") == "Jonas Trevo", "link direto, e o último pacote vence")
	_assert(not FileAccess.file_exists("user://fora.txt") and not FileAccess.file_exists("user://mods/fora.txt"), "nada escrito fora da pasta")
	_assert(ModPacks.sign("AFC 301 · Atlas Fighting Championship") == "LFA2 301 · Liga Cais", "nome da liga na tela: " + ModPacks.sign("AFC 301 · Atlas Fighting Championship"))
	ModPacks.remove("solto")
	_assert(ModPacks.person("Alan Peres") == "Tadeu Montanha" and ModPacks.league("ufc").sigla == "LFA2", "remover devolve o pacote de baixo")
	_assert(ModPacks.logo("ufc") != null and ModPacks.sign("AFC 301") == "LFA2 301", "escudo e sigla da liga")
	_assert(ModPacks.direct("github.com/a/b/blob/main/p.cagemod") == "https://raw.githubusercontent.com/a/b/main/p.cagemod"
		and ModPacks.direct("https://drive.google.com/file/d/XY/view?usp=sharing").ends_with("id=XY"), "links de compartilhamento")
	# O pacote que vai para o jogo.
	if FileAccess.file_exists("res://mods/catalogo.json"):
		for row: Dictionary in ModPacks._catalog(FileAccess.get_file_as_bytes("res://mods/catalogo.json"), "https://exemplo.com/catalogo.json"):
			var file := "res://mods/" + String(row.arquivo).get_file()
			_assert(FileAccess.get_sha256(file) == row.sha256 and ModPacks.install(file) == "", "pacote oficial " + row.nome)
		var own := ModPacks.library()[-1] as Dictionary
		_assert(own.ligas.values().all(func(r: Dictionary) -> bool: return r.has("logo")) and ModPacks.book().logos.size() >= own.ligas.size(), "escudos do pacote oficial")
		if Edition.store or MirrorWorld._book.is_empty():
			MirrorWorld._load()
		var strangers := (own.atletas as Dictionary).keys().filter(func(n: String) -> bool: return not MirrorWorld._reverse.has(n))
		_assert(strangers.is_empty(), "todo atleta do pacote oficial existe no jogo %s" % str(strangers.slice(0, 5)))
		ModPacks.remove(own.id)


func _fake(name: String) -> Fighter:
	var f := Fighter.new()
	f.first = name.get_slice(" ", 0)
	f.last = name.substr(f.first.length() + 1)
	f.vida["espelho"] = 1
	return f


func _find(w: GameWorld, name: String) -> Fighter:
	for f: Fighter in w.fighters.values():
		if f.display_name().strip_edges() == name:
			return f
	return null


func _reopen(d: Dictionary) -> GameWorld:
	var got: Dictionary = Save.decode(Save.encode({}, d))["data"]
	var start := Time.get_ticks_msec()
	ModPacks.fit(got)
	print("Troca no save: ", Time.get_ticks_msec() - start, " ms")
	var w := GameWorld.from_dict(got)
	RealWorld.sync(w)
	return w


func _names() -> void:
	ModPacks.enable("grande", false)
	ModPacks.enable("leve", false)
	var start := Time.get_ticks_msec()
	var w: GameWorld = load("res://scripts/ui/screens/new_career_screen.gd")._make_world({"real": false, "top": true, "role": "presidente", "funds": 1, "seed": 2027})
	print("Geração: ", Time.get_ticks_msec() - start, " ms")
	var alan := _find(w, "Alan Peres")
	_assert(alan != null and not alan.vida.has("mod"), "sem pacote, nomes do jogo")
	var team := w.team(alan.team_id)
	var gym := team.name if team != null else ""
	var nick := alan.nickname
	w.add_news("teste", "Alan Peres vence Iuri Toriba na AFC 400")
	var plain := w.to_dict()
	var before := JSON.stringify(plain)

	files["academia.cagemod"] = _pack("academia", 1, {"academias": {gym: "Casa do Vento"}})
	var f := FileAccess.open("user://academia.cagemod", FileAccess.WRITE)
	f.store_buffer(files["academia.cagemod"])
	f.close()
	_assert(ModPacks.install("user://academia.cagemod") == "", "arquivo do aparelho")
	ModPacks.enable("grande", true)
	ModPacks.enable("leve", true)
	var on := _reopen(plain)
	var f1 := on.fighter(alan.id)
	_assert(f1.display_name() == "Tadeu Montanha" and f1.nickname == "Bigorna", "carreira começada recebe nome e apelido")
	_assert(gym == "" or on.team(alan.team_id).name == "Casa do Vento", "academia de %s" % gym)
	_assert(String(on.news[-1].text) == "Tadeu Montanha vence Raul Quintela na AFC 400", "notícia: " + String(on.news[-1].text))
	_assert(I18n.in_world(String(on.news[-1].text)).ends_with("LFA2 400"), "liga trocada na tela")
	_assert(RealPhotos.has_photo(f1, on) and RealPhotos.show_photo(f1, on), "foto do pacote")
	_assert(RealBouts.has(f1) and RealBouts.raw(f1).size() == RealBouts.raw(alan).size() and not RealBouts.raw(f1).is_empty(), "histórico continua com o atleta")
	_assert(not JSON.stringify(on.to_dict()["news"]).contains("Alan Peres"), "nome antigo fora das notícias")

	ModPacks.enable("leve", false)
	var toriba := _find(on, "Raul Quintela")
	toriba.first = "Meu"
	toriba.last = "Nome"
	var half := _reopen(on.to_dict())
	_assert(half.fighter(toriba.id).display_name() == "Meu Nome", "nome escolhido pelo jogador fica")
	_assert(half.fighter(alan.id).display_name() == "Tadeu Montanha", "outro pacote continua ligado")
	ModPacks.enable("leve", true)
	for id: String in ["grande", "leve", "academia"]:
		ModPacks.enable(id, false)
	var off := _reopen(_reopen_dict(plain))
	var f0 := off.fighter(alan.id)
	_assert(f0.display_name() == "Alan Peres" and f0.nickname == nick and not RealPhotos.has_photo(f0, off), "desligar devolve nome, apelido e retrato")
	var back := off.to_dict()
	(back.lore as Dictionary).erase("mods")
	# Reabrir o mesmo número de vezes sem pacote: a leitura do save muda inteiros em decimais.
	var origin := plain
	for i in 2:
		origin = GameWorld.from_dict(Save.decode(Save.encode({}, origin))["data"]).to_dict()
	(origin.lore as Dictionary).erase("mods")
	for part: String in ["fighters", "news", "teams"]:
		var shown := 0
		for i in back[part].size():
			var a := JSON.stringify(back[part][i])
			var b := JSON.stringify(origin[part][i])
			if a != b and shown < 3:
				shown += 1
				var at := 0
				while at < mini(a.length(), b.length()) and a[at] == b[at]:
					at += 1
				print("  diferente em ", part, ": ", a.substr(maxi(0, at - 60), 140), " | ", b.substr(maxi(0, at - 60), 140))
	_assert(JSON.stringify(back["fighters"]) == JSON.stringify(origin["fighters"]) and JSON.stringify(back["news"]) == JSON.stringify(origin["news"])
		and JSON.stringify(back["teams"]) == JSON.stringify(origin["teams"]), "ida e volta sem sobras")
	_assert(before == JSON.stringify(plain), "o save original não é tocado")

	for id: String in ["grande", "leve", "academia"]:
		ModPacks.enable(id, true)
	var fresh: GameWorld = load("res://scripts/ui/screens/new_career_screen.gd")._make_world({"real": false, "top": true, "role": "presidente", "funds": 1, "seed": 2027})
	var born := _find(fresh, "Tadeu Montanha")
	_assert(born != null and born.vida.get("base", "") == "Alan Peres" and born.nickname == "Bigorna", "carreira nova já nasce com o pacote")
	_assert(_find(fresh, "Alan Peres") == null and _find(fresh, "Raul Quintela") != null, "sem o nome trocado")
	_assert(fresh.fighters.size() == w.fighters.size() and is_equal_approx(born.level(), alan.level()), "o pacote só muda nomes, não a força")
	for id: String in ["grande", "leve", "academia"]:
		ModPacks.remove(id)
	var gone := _reopen(fresh.to_dict())
	_assert(_find(gone, "Alan Peres") != null and _find(gone, "Iuri Toriba") != null, "pacote removido, nomes do jogo de volta")


## O save ligado aos pacotes, como ficaria no aparelho antes de desligar.
func _reopen_dict(plain: Dictionary) -> Dictionary:
	for id: String in ["grande", "leve", "academia"]:
		ModPacks.enable(id, true)
	var d := _reopen(plain).to_dict()
	for id: String in ["grande", "leve", "academia"]:
		ModPacks.enable(id, false)
	return d
