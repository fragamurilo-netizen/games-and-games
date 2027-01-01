extends SceneTree
## Mods do mod.io contra um mod.io de mentira em 127.0.0.1: chave, lista em páginas, busca, ordem, assunto,
## capa, download com link assinado, link vencido, versão nova, link colado, recusas e pasta de downloads.
## Nada vai à internet. Use um XDG_DATA_HOME vazio.
## XDG_DATA_HOME="$(mktemp -d)" godot --headless --path . --script res://tools/modio_test.gd

const PORT := 18731
const KEY := "0123456789abcdef0123456789abcdef"
var server := TCPServer.new()
var open: Array = []
var failures := 0
var base := "http://127.0.0.1:%d" % PORT
## O que o mod.io de mentira responde e o que ele viu.
var seen: Array = []
var limited := false
var broken := false
var version := 1
var expires := 0
var packs := {}
var conf := {}
var opened: Array = []


func _initialize() -> void:
	_run.call_deferred()


func _assert(ok: bool, what: String) -> void:
	print(("ok " if ok else "FALHA ") + what)
	if not ok:
		failures += 1


func _process(_dt: float) -> bool:
	while server.is_connection_available():
		open.append([server.take_connection(), ""])
	for slot: Array in open.duplicate():
		var p: StreamPeerTCP = slot[0]
		p.poll()
		if p.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			open.erase(slot)
			continue
		if p.get_available_bytes() > 0:
			slot[1] += p.get_utf8_string(p.get_available_bytes())
		if "\r\n\r\n" in slot[1]:
			_answer(p, slot[1])
			open.erase(slot)
	return false


func _send(p: StreamPeerTCP, code: int, body: PackedByteArray, extra := "") -> void:
	p.put_data(("HTTP/1.1 %d X\r\nContent-Length: %d\r\nConnection: close\r\n%s\r\n" % [code, body.size(), extra]).to_utf8_buffer() + body)


func _json(p: StreamPeerTCP, code: int, what: Variant) -> void:
	_send(p, code, JSON.stringify(what).to_utf8_buffer(), "Content-Type: application/json\r\n")


func _mod(id: int, title: String, file := 900, size := 500) -> Dictionary:
	return {"id": id, "name": title, "name_id": "mod-%d" % id, "summary": "Troca tudo.\nDe verdade", "description_plaintext": "Linha um\r\nLinha dois",
		"profile_url": "https://mod.io/g/cage-pulse/m/mod-%d" % id, "price": 0, "maturity_option": 0, "submitted_by": {"username": "Fulana"},
		"logo": {"thumb_320x180": base + "/capa/p.png", "thumb_640x360": base + "/capa/%d.png" % id}, "tags": [{"name": "Fighters", "name_localized": "Atletas"}],
		"stats": {"downloads_total": 1234, "ratings_total": 10, "ratings_percentage_positive": 90},
		"modfile": {"id": file, "filename": "farol.cagemod", "filesize": size, "version": "1.%d" % version, "changelog": "Novo", "virus_positive": 0,
			"filehash": {"md5": ""}, "download": {"binary_url": base + "/v1/games/15186/mods/%d/files/%d/download/abc" % [id, file], "date_expires": expires}}}


func _farol() -> Dictionary:
	var bytes: PackedByteArray = packs["farol.cagemod"]
	var m := _mod(11, "Liga do Farol", 900 + version, bytes.size())
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_MD5)
	hash.update(bytes)
	m.modfile.filehash.md5 = hash.finish().hex_encode() if not broken else "f".repeat(32)
	return m


func _all() -> Array:
	var out := [_farol(), _mod(12, "Escondido"), _mod(13, "Pago"), _mod(14, "Com vírus"), _mod(15, "Explícito"), _mod(16, "Sem arquivo"), null, "lixo", _mod(17, "")]
	out[2].price = 500
	out[3].modfile.virus_positive = 1
	out[4].maturity_option = 9
	out[5].modfile = {}
	while out.size() < 100:
		out.append(_mod(1000 + out.size(), "Mod %d" % out.size()))
	return out


func _answer(p: StreamPeerTCP, head: String) -> void:
	var path := head.get_slice("\r\n", 0).get_slice(" ", 1)
	seen.append(path)
	var q := {}
	for pair: String in path.get_slice("?", 1).split("&", false):
		q[pair.get_slice("=", 0)] = pair.substr(pair.find("=") + 1).uri_decode()
	var route := path.get_slice("?", 0)
	if route == "/modio.json":
		_json(p, 200, conf)
	elif route.begins_with("/capa/"):
		var img := Image.create(80, 45, false, Image.FORMAT_RGB8)
		img.fill(Color.RED)
		_send(p, 200, img.save_png_to_buffer(), "Content-Type: image/png\r\n")
	elif route.ends_with("/download/abc"):
		_send(p, 302, PackedByteArray(), "Location: %s/cdn/%s?assinatura=%d\r\n" % [base, "farol.cagemod", seen.size()])
	elif route.begins_with("/cdn/"):
		var bytes: PackedByteArray = packs[route.get_file()]
		if "bytes=0-0" in head:
			_send(p, 206, bytes.slice(0, 1), "Content-Range: bytes 0-0/%d\r\n" % bytes.size())
		else:
			_send(p, 200, bytes)
	elif q.get("api_key", "") != KEY:
		_json(p, 401, {"error": {"code": 401, "error_ref": 11002}})
	elif limited:
		_json(p, 429, {"error": {"code": 429, "error_ref": 11008}})
	elif route == "/v1/games/15186":
		_json(p, 200, {"id": 15186, "tag_options": [{"name": "Type", "hidden": false, "tags": ["Fighters", "Creator tools"], "tags_localized": {"Fighters": "Atletas"}}, {"hidden": true, "tags": ["x"]}]})
	elif route == "/v1/games/15186/mods/11":
		_json(p, 200, _farol())
	elif route == "/v1/games/15186/mods":
		var list := _all()
		if q.has("id-in"):
			list = list.filter(func(m: Variant) -> bool: return m is Dictionary and str(m.id) in String(q["id-in"]).split(","))
		elif q.has("name_id"):
			list = list.filter(func(m: Variant) -> bool: return m is Dictionary and m.get("name_id") == q.name_id)
		elif q.has("_q"):
			list = list.filter(func(m: Variant) -> bool: return m is Dictionary and String(q._q).to_lower() in String(m.name).to_lower())
		var from := int(q.get("_offset", "0"))
		var part := list.slice(from, from + int(q.get("_limit", "100")))
		_json(p, 200, {"data": part, "result_count": part.size(), "result_offset": from, "result_total": list.size()})
	else:
		_json(p, 404, {"error": {"code": 404}})


func _pack(rev: int) -> PackedByteArray:
	var path := "user://_montando.zip"
	var z := ZIPPacker.new()
	z.open(path)
	z.start_file("manifesto.json")
	z.write_file(JSON.stringify({"formato": ModPacks.FORMAT, "id": "farol", "revisao": 1, "nome": "Liga do Farol", "autor": "Fulana", "licenca": "Livre", "resumo": "r",
		"atletas": {"Alan Peres": {"nome": "Tadeu Farol %d" % rev}}}).to_utf8_buffer())
	z.close_file()
	z.close()
	return FileAccess.get_file_as_bytes(path)


func _run() -> void:
	if not ModPacks.library().is_empty():
		print("Use uma pasta de testes vazia.")
		quit(1)
		return
	_assert(server.listen(PORT, "127.0.0.1") == OK, "servidor local")
	# O primeiro quadro leva no relógio todo o tempo de abrir o jogo, e venceria o prazo das chamadas.
	for i in 3:
		await process_frame
	packs["farol.cagemod"] = _pack(1)
	await _without_key()
	await _list()
	await _install()
	await _new_version()
	await _refusals()
	await _downloads_folder()
	server.stop()
	ModioHub.reset()
	print("Mods do mod.io: ", "OK" if failures == 0 else "%d falhas" % failures)
	quit(mini(failures, 1))


func _without_key() -> void:
	_assert(ModioHub._config({"formato": ModioHub.FORMAT, "jogo": 7, "chave": "a b", "pagina": "https://mal.example/", "ocultar": "x"}) == {"jogo": 7, "chave": "", "pagina": "", "oficial": 0, "ocultar": [], "fora": []}, "configuração estranha vira vazia")
	_assert(ModioHub._config({"formato": "outro"}).is_empty() and ModioHub._built_in().jogo == 15186 and ModioHub.is_page(ModioHub._built_in().pagina), "configuração de fábrica")
	conf = {}
	ModioHub.reset(base, base + "/modio.json")
	ModioHub.config = {"jogo": 15186, "chave": "", "pagina": "https://mod.io/g/cage-pulse", "ocultar": [], "fora": []}
	await ModioHub.load_list(self)
	_assert(ModioHub.rows.is_empty() and not ModioHub.loading and not ModioHub.on() and not seen.any(func(s: String) -> bool: return s.begins_with("/v1")), "sem chave não pergunta nada")


func _list() -> void:
	conf = {"formato": ModioHub.FORMAT, "jogo": 15186, "chave": KEY, "ocultar": [12], "fora": ["Creator tools"]}
	ModioHub.reset(base, base + "/modio.json")
	seen = []
	await ModioHub.load_list(self)
	_assert(ModioHub.on() and ModioHub.page() == "https://mod.io/g/cage-pulse", "a chave pode vir da cópia do repositório")
	_assert(ModioHub.rows.size() == 32 and ModioHub.total == 100 and ModioHub.problem == "", "primeira página, sem os recusados: %d" % ModioHub.rows.size())
	var row: Dictionary = ModioHub.rows[0]
	_assert(row.nome == "Liga do Farol" and row.autor == "Fulana" and row.resumo == "Troca tudo. De verdade" and row.texto == "Linha um\nLinha dois" and row.baixados == 1234 and row.etiquetas == [I18n.t("Atletas")], "o que aparece de cada mod")
	_assert(ModioHub.kinds == [["Fighters", "Atletas"]], "assuntos da página do jogo")
	_assert("_sort=-downloads_total" in seen[1] and "tags-not-in=Creator%20tools" in seen[1] and "_limit=40" in seen[1], "pedido certo: " + seen[1])
	await ModioHub.more(self)
	await ModioHub.more(self)
	_assert(ModioHub.rows.size() == 92 and not ModioHub.has_more(), "até a última página: %d" % ModioHub.rows.size())
	ModioHub.word = "farol"
	ModioHub.order = "novos"
	ModioHub.kind = "Fighters"
	seen = []
	await ModioHub.load_list(self)
	_assert(ModioHub.rows.size() == 1 and "_q=farol" in seen[0] and "_sort=-date_live" in seen[0] and "tags=Fighters" in seen[0], "busca, ordem e assunto")
	ModioHub.word = "mod"
	ModioHub.load_list(self)
	ModioHub.word = "farol"
	await ModioHub.load_list(self)
	_assert(ModioHub.rows.size() == 1 and not ModioHub.loading, "a busca nova passa na frente da anterior")
	var tex: Texture2D = await ModioHub.cover(self, row.capa)
	_assert(tex != null and tex.get_width() == 80, "capa")
	ModioHub._covers = {}
	var before := seen.size()
	_assert(await ModioHub.cover(self, row.capa) != null and seen.size() == before, "a capa fica no aparelho")


func _install() -> void:
	var row: Dictionary = ModioHub.rows[0]
	_assert(ModioHub.state_of(row) == "", "ainda não está aqui")
	seen = []
	_assert(await ModioHub.install(self, row) == "", "baixa e instala: " + ModPacks.error)
	_assert(ModPacks.person("Alan Peres") == "Tadeu Farol 1" and ModioHub.state_of(row) == "instalado" and ModioHub.pack_of(row).id == "modio-11", "vale no jogo")
	_assert(seen.filter(func(s: String) -> bool: return s.ends_with("/download/abc")).size() == 1, "um download conta uma vez")
	_assert(not Array(DirAccess.get_files_at(ModPacks.ROOT)).any(func(f: String) -> bool: return f.ends_with(".part")), "não sobra arquivo pela metade")
	_assert(await ModioHub.update_all(self) == "" and ModPacks.installed("modio-11").edicao == 901, "sem novidade, nada muda")
	var mine := ModBuilder.create("Meu", "Eu")
	_assert(mine != "" and ModPacks.installed("modio-11").size() > 0 and ModioHub.mod_of(ModPacks.installed(mine)) == 0, "convive com pacote feito aqui")


func _new_version() -> void:
	version = 2
	packs["farol.cagemod"] = _pack(2)
	var sig := ModPacks.signature()
	var list := await ModioHub.news(self)
	_assert(list.size() == 1 and list[0].arquivo.id == 902, "avisa da versão nova")
	_assert(await ModioHub.update_all(self) == "" and ModPacks.person("Alan Peres") == "Tadeu Farol 2", "atualiza")
	_assert(ModPacks.signature() != sig, "a carreira aberta percebe a troca, mesmo com a mesma revisão")
	# O link assinado venceu: o jogo pede outro antes de baixar.
	expires = 100
	version = 3
	packs["farol.cagemod"] = _pack(3)
	var row := ModioHub._row(_farol())
	expires = 0
	seen = []
	_assert(await ModioHub.install(self, row) == "" and "/v1/games/15186/mods/11?" in seen[0] and ModPacks.person("Alan Peres") == "Tadeu Farol 3", "link vencido é trocado")
	ModPacks.remove("modio-11")
	_assert(ModioHub.state_of(row) == "", "removido aqui, volta a oferecer")
	_assert(await ModPacks.download(self, "https://mod.io/g/cage-pulse/m/mod-11?x=1") == "" and ModioHub.state_of(row) == "instalado", "link da página colado: " + ModPacks.error)
	_assert(await ModPacks.download(self, "https://mod.io/g/cage-pulse") != "" and await ModPacks.download(self, "https://mod.io/g/cage-pulse/m/nao-existe") != "", "link que não é de mod")


func _refusals() -> void:
	broken = true
	var row := ModioHub._row(_farol())
	_assert((await ModioHub.install(self, row)).begins_with("O pacote chegou com defeito"), "arquivo trocado no caminho não entra")
	broken = false
	limited = true
	await ModioHub.load_list(self)
	_assert(ModioHub.rows.is_empty() and ModioHub.problem == ModioHub.PAUSE and not ModioHub.loading, "pausa pedida pelo mod.io")
	limited = false
	ModioHub.config.chave = "x".repeat(32)
	await ModioHub.load_list(self)
	_assert("não aceitou" in ModioHub.problem, "chave trocada lá")
	ModioHub.config.chave = KEY
	await ModioHub.load_list(self)
	_assert(ModioHub.problem == "" and not ModioHub.rows.is_empty(), "volta quando o mod.io volta")


func _downloads_folder() -> void:
	var folder := ProjectSettings.globalize_path("user://baixados")
	DirAccess.make_dir_recursive_absolute(folder)
	var old := FileAccess.open(folder + "/outro.zip", FileAccess.WRITE)
	old.store_buffer(PackedByteArray([1, 2, 3]))
	old.close()
	ModioHub.browser = func(url: String) -> void: opened.append(url)
	_assert(ModioHub.landed(folder) == "", "sem página aberta não mexe na pasta")
	ModioHub.open_page("https://mod.io/g/cage-pulse")
	var half := FileAccess.open(folder + "/farol.cagemod", FileAccess.WRITE)
	half.store_buffer(packs["farol.cagemod"].slice(0, 100))
	half.close()
	_assert(ModioHub.landed(folder) == "" and ModioHub.landed(folder) == "", "arquivo pela metade não serve")
	half = FileAccess.open(folder + "/farol.cagemod", FileAccess.WRITE)
	half.store_buffer(packs["farol.cagemod"])
	half.close()
	_assert(ModioHub.landed(folder) == "", "espera o arquivo parar de crescer")
	_assert(ModioHub.landed(folder) == folder + "/farol.cagemod", "acha o que o navegador baixou")
	ModioHub.report({"id": 11})
	_assert(opened == ["https://mod.io/g/cage-pulse", "https://mod.io/report/mods/11/widget"], "página e denúncia")
	_assert(ModioHub.words_for(ModPacks.installed("modio-11")).begins_with("Liga do Farol"), "texto para publicar")
	server.stop()
	ModioHub.reset(base, base + "/modio.json")
	ModioHub.config = {"jogo": 15186, "chave": KEY, "pagina": "https://mod.io/g/cage-pulse", "ocultar": [], "fora": []}
	await ModioHub.load_list(self)
	_assert(ModioHub.rows.is_empty() and ModioHub.problem == ModioHub.OFFLINE and not ModioHub.loading, "sem internet não trava")
