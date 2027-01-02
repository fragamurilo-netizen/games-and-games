class_name ModArrival
extends RefCounted
## A prévia do que chegou: capa, quem fez, as primeiras imagens e o que o pacote mexe, com uma chave para cada
## parte. Só depois do sim alguma coisa entra no jogo. Quem chama recebe {pacotes, criacoes, sobras, erro, tipo, id}.


static func open(paths: PackedStringArray, done: Callable) -> void:
	var found := ModGate.look(paths)
	if ModGate.is_empty(found):
		UIManager.toast(I18n.t("Este arquivo não é do Cage Pulse ou veio incompleto."), UIColors.RED)
		return
	var v := UIKit.vbox(UITokens.S2)
	v.name = "Chegada"
	if found.pacotes.size() == 1 and found.criacoes.is_empty() and found.colecoes.is_empty():
		_one(v, found.pacotes[0], done)
	else:
		_many(v, found, done)
	if not found.recusados.is_empty():
		v.add_child(UIKit.label(Fmt.plural(found.recusados.size(), "arquivo não serviu", "arquivos não serviram"), "Small", true))
	v.add_child(UIKit.button("Cancelar", "GhostButton", func():
		UIManager.close_modal()
		ModGate.sweep()))
	UIManager.show_modal(v, true)


static func _one(v: VBoxContainer, seen: Dictionary, done: Callable) -> void:
	var p: Dictionary = seen.dados
	# Deitado a folha é baixa: a capa fica ao lado do nome e o botão continua à vista.
	var root := (Engine.get_main_loop() as SceneTree).root.get_visible_rect().size
	var head := UIKit.vbox(UITokens.S1)
	if seen.capa != null:
		var cover := front(seen.capa)
		if root.x > root.y:
			cover.custom_minimum_size = Vector2(272, 153)
			var side := UIKit.hbox(UITokens.S3)
			side.add_child(cover)
			head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			side.add_child(head)
			v.add_child(side)
		else:
			v.add_child(cover)
	if head.get_parent() == null:
		v.add_child(head)
	head.add_child(_wrap(p.nome, "H2"))
	head.add_child(ModRow._plain(I18n.t("Por %s  ·  Revisão %d") % [p.autor, int(p.revisao)] + "  ·  " + mb(seen.tamanho), "Meta"))
	for words: String in [p.resumo, p.licenca]:
		if words != "":
			head.add_child(_wrap(words, "Body" if words == p.resumo else "Small"))
	var shots := ModGate.shots(seen)
	if not shots.is_empty():
		v.add_child(_strip(shots))
	else:
		for line in _sample(p):
			v.add_child(ModRow._plain(line, "Body"))
	var out_of := []
	var list := OptionList.new()
	for it: Array in ModPacks.parts_of(p):
		var part: String = it[0]
		list.add(OptionRow.toggle("%s (%d)" % [I18n.t(ModPacks.PARTS[part]), it[1]], true, func(on: bool):
			out_of.erase(part)
			if not on:
				out_of.append(part))).name = "Parte_" + part
	v.add_child(list)
	if not (seen.sobras as Array).is_empty():
		v.add_child(UIKit.button(Fmt.plural(seen.sobras.size(), "nome não reconhecido", "nomes não reconhecidos"), "GhostButton", ModRow.report.bind(seen.sobras)))
	var state := ModGate.against(p)
	if state != "":
		v.add_child(UIKit.label({"novo": "Troca a revisão que está instalada.", "igual": "Esta revisão já está instalada.",
			"antigo": "A revisão instalada é mais nova do que esta.", "meu": "Você tem este pacote em Criar. Este entra ao lado dele."}[state], "Small", true))
	var go := UIKit.button("Atualizar" if state == "novo" else ("Instalar de novo" if state in ["igual", "antigo"] else "Instalar"), "PrimaryButton", func():
		UIManager.close_modal()
		done.call(_finish([[seen, out_of]], [], [])), "down")
	go.name = "Instalar"
	v.add_child(go)


static func _many(v: VBoxContainer, found: Dictionary, done: Callable) -> void:
	v.add_child(UIKit.label("O que chegou", "H2"))
	var off := {}
	var list := OptionList.new()
	for it: Array in [["pacotes", "Pacote"], ["criacoes", ""], ["colecoes", "Coleção"]]:
		for i: int in found[it[0]].size():
			var what: Dictionary = found[it[0]][i]
			var title: String = what.dados.nome if it[0] == "pacotes" else what.nome
			var kind: String = Workshop.one(what.tipo) if it[0] == "criacoes" else I18n.t(it[1])
			var key := "%s_%d" % [it[0], i]
			list.add(OptionRow.toggle("%s: %s" % [kind, title], true, func(on: bool): off[key] = not on)).name = key
	v.add_child(list)
	var go := UIKit.button("Trazer para o jogo", "PrimaryButton", func():
		var left := func(part: String) -> Array:
			var out := []
			for i: int in found[part].size():
				if not off.get("%s_%d" % [part, i], false):
					out.append(found[part][i])
			return out
		UIManager.close_modal()
		done.call(_finish(left.call("pacotes").map(func(seen: Dictionary) -> Array: return [seen, []]), left.call("criacoes"), left.call("colecoes"))), "down")
	go.name = "Instalar"
	v.add_child(go)


static func _finish(packs: Array, pieces: Array, people: Array) -> Dictionary:
	var out := {"pacotes": 0, "criacoes": 0, "colecoes": 0, "sobras": [], "erro": "", "tipo": "", "id": ""}
	for it: Array in packs:
		var fail := ModGate.bring(it[0], it[1])
		if fail == "":
			out.pacotes += 1
			out.sobras.append_array(ModPacks.leftovers)
		else:
			out.erro = fail
	var kept := ModGate.store(pieces)
	out.criacoes = kept.n
	out.tipo = kept.tipo
	out.id = kept.id
	if kept.n < pieces.size():
		out.erro = "Não foi possível guardar a criação."
	for group: Dictionary in people:
		var fail := ModGate.Collections.install(group)
		if fail == "":
			out.colecoes += 1
		else:
			out.erro = fail
	ModGate.sweep()
	return out


# --- Peças --------------------------------------------------------------------------------------

static func mb(bytes: int) -> String:
	return "%.1f MB" % (bytes / 1048576.0) if bytes >= 104858 else "%d KB" % maxi(1, roundi(bytes / 1024.0))


static func _wrap(words: String, style: String) -> Label:
	var l := ModRow._plain(words, style)
	l.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


## A capa inteira, sem passar de um terço da altura da tela.
static func front(img: Image) -> Control:
	var r := TextureRect.new()
	r.name = "Capa"
	r.texture = ImageTexture.create_from_image(img)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var root := (Engine.get_main_loop() as SceneTree).root.get_visible_rect().size
	r.custom_minimum_size.y = roundf(minf(minf(root.x, 760.0) * 9.0 / 16.0, root.y * 0.34))
	r.clip_contents = true
	return r


static func _strip(shots: Array) -> Control:
	var h := UIKit.hbox(UITokens.S1)
	for it: Array in shots:
		var v := UIKit.vbox(2)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.custom_minimum_size.x = 60
		var r := TextureRect.new()
		r.texture = ImageTexture.create_from_image(it[1])
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		r.custom_minimum_size.y = 112
		v.add_child(r)
		var l := ModRow._plain(it[0], "Meta")
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
		h.add_child(v)
	return h


## Sem imagem, os primeiros nomes: o do jogo e o do pacote.
static func _sample(p: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	for part: String in ModPacks.IMAGES:
		for name: String in p[part]:
			var row: Dictionary = p[part][name]
			if out.size() < 4 and (row.has("nome") or row.has("apelido")):
				out.append("%s: %s" % [name, row.get("nome", "\"%s\"" % row.get("apelido", ""))])
	return out
