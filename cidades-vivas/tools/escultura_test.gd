extends Node
## --tool=escultura_test [--out=/tmp/estudio]. Trabalha com modelos temporários
## isolados, sem tocar nas fichas ou partidas de quem executa a ferramenta.

const Creator := preload("res://scripts/ui/character_creator.gd")
const Hair := preload("res://scripts/actors/body/hair_mesh.gd")
var editor: Creator
var checks := 0
var failed := 0
var out := ""


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out=") and DisplayServer.get_name() != "headless":
			out = arg.substr(6)
			DirAccess.make_dir_recursive_absolute(out)
	_run.call_deferred()


func _check(valid: bool, msg: String) -> void:
	checks += 1
	if not valid:
		failed += 1
		printerr("FALHA · ", msg)


func _capture(id: String) -> void:
	var limit := Time.get_ticks_msec() + 120000
	while (editor._dirty or editor._job) and Time.get_ticks_msec() < limit:
		await get_tree().process_frame
	_check(not editor._job and not editor._dirty and editor._figure != null, "Prévia · " + id)
	for i in 3:
		await get_tree().process_frame
	_check(editor.get_global_rect().encloses(editor.get_child(0).get_global_rect()), "Painel sem corte · " + id)
	if out != "":
		await RenderingServer.frame_post_draw
		# A malha pode existir e mesmo assim ser encoberta pelo fundo 2D.
		# Verifica o desenho do personagem no centro, da cintura aos ombros.
		var image: Image = editor._preview.get_texture().get_image()
		var coverage := 0
		for i in range(30, 65):
			var y := roundi(i * 0.01 * image.get_height())
			var mid := image.get_pixel(image.get_width() >> 1, y)
			var side := image.get_pixel(3, y)
			var diff := mid - side
			if mid.a > 0.7 and maxf(absf(diff.a), maxf(absf(diff.r), absf(diff.g - diff.b))) > 0.20:
				coverage += 1
		_check(coverage >= 5, "Personagem desenhado sobre o fundo · " + id)
		get_viewport().get_texture().get_image().save_png(out.path_join(id + ".png"))


func _mesh() -> Dictionary:
	return HumanBuilder.build_arrays(editor.model.dressed(editor.looks))


func _shape() -> void:
	var initial := _mesh()
	var base: PackedVector3Array = initial.surfaces[0].arrays[Mesh.ARRAY_VERTEX]
	for key: String in ["desvio_nariz", "desvio_boca", "desvio_queixo"]:
		editor._update(key, 1.0)
		var verts: PackedVector3Array = _mesh().surfaces[0].arrays[Mesh.ARRAY_VERTEX]
		var moved := 0
		var peak := 0.0
		for i in mini(base.size(), verts.size()):
			var delta := base[i].distance_to(verts[i])
			if delta > 0.0001:
				moved += 1
				peak = maxf(peak, delta)
		_check(moved > 10 and peak > 0.001 and peak < 0.009, "Assimetria local em mm · " + key)
		editor._update(key, 0.0)
	editor._update("heterocromia", true)
	_check(_mesh().surfaces[0].arrays[Mesh.ARRAY_COLOR] != initial.surfaces[0].arrays[Mesh.ARRAY_COLOR], "Íris independente")
	editor._update("musculo", 0.44)
	var neutral: PackedVector3Array = _mesh().surfaces[0].arrays[Mesh.ARRAY_VERTEX]
	for gene: String in Anatomy.BODY_GENES:
		if gene.begins_with("m_"):
			editor._update(gene, 1.0)
			_check(_mesh().surfaces[0].arrays[Mesh.ARRAY_VERTEX] != neutral, "Musculatura regional visível · " + gene)
			editor._update(gene, editor._starting.corpo[gene])
	editor._restore()


func _run() -> void:
	editor = Creator.new()
	editor.model.path = "user://teste_escultura_%d_" % Time.get_ticks_usec()
	add_child(editor)
	_check(editor._widgets.size() == editor.model.fields.size(), "Um controle por parâmetro")
	for gene: String in Anatomy.FACE_GENES + Anatomy.BODY_GENES:
		_check(editor._widgets.has(gene), "Gene disponível · " + gene)
	for key: String in Hair.STYLES:
		_check(editor.model.options.cabelo.has(key), "Penteado disponível · " + key)
	for sex: String in ["m", "f"]:
		var sample: Dictionary = editor.looks.duplicate(true)
		sample.sexo = sex
		for occasion: String in editor.model.wardrobe.catalog.conjuntos:
			editor.model.outfit(sample, occasion)
			var dressed := editor.model.dressed(sample)
			_check(dressed.rosto == editor._starting.rosto and DB.clothes.pecas.has(dressed.blusa), "Conjunto · " + occasion)
	_shape()
	var base := editor.looks.duplicate(true)
	editor._update("peso_kg", 88.4)
	editor._update("peso_kg", 93.6)
	_check(editor.looks.rosto == base.rosto and editor.looks.corpo.gordura > base.peso, "O peso não troca o rosto")
	editor._history(false)
	_check(editor.looks == base, "Um gesto, uma alteração")
	editor._history(true)
	_check(editor.looks.peso_kg == 93.6 and editor.looks.peso == editor.looks.corpo.gordura, "Refazer e sincronizar o peso")
	editor._edit_mode(1)
	editor._update("idade", 63)
	editor._edit_mode(0)
	_check(editor.looks.idade == 38, "Idade da campanha")
	editor._history(false)
	_check(editor.looks.idade == 63 and editor._mode.selected == 1, "Recuperar idade livre")
	editor._switch(1)
	editor._select_page(1, 2)
	var body_before: Dictionary = editor.looks.corpo.duplicate(true)
	editor._shuffle(false)
	_check(editor.looks.corpo == body_before and editor.looks.peso_kg == 93.6, "Sorteio por grupo")
	_check(editor.looks.rosto.nariz_larg != base.rosto.nariz_larg, "Sorteio do nariz")
	editor._restore()
	editor._name.text = "André"
	editor._edit_name("André")
	editor._update("musculo", 0.78)
	editor._update("m_bracos", 0.77)
	editor._update("gordura", 0.53)
	_check(editor.looks.corpo.musculo == 0.78 and editor.looks.peso_kg > 74, "Volume ajusta massa")
	editor._update("barba", "cheia")
	editor._update("cabelo", "topete")
	editor._update("blusa", "regata")
	editor._update("cor_blusa", "#d8c699")
	editor._switch(0)
	editor._select_page(0, 3)
	await _capture("musculos")
	editor._switch(3)
	editor._store(0)
	var record := editor.model.read_slot(0)
	_check(not record.is_empty() and record.nome == "André" and record.modo == 1, "Leitura do modelo")
	_check(editor.model.save_slot(0, editor.looks, "André", 1), "Atualização do arquivo existente")
	for i in 40:
		editor._shuffle(true)
		_check(editor.looks.idade >= 18 and editor.looks.idade <= 80 and editor.looks.peso == editor.looks.corpo.gordura, "Sorteio adulto")
	editor._store(0)
	_check(editor._overwrite == 0 and editor.model.read_slot(0) == record, "Proteção de substituição")
	editor._load_slot(0)
	_check(editor.looks.corpo.m_bracos == 0.77 and editor.looks.cor_blusa == "#d8c699", "Conjunto e corpo recuperados")
	_check(editor.looks.altura == 1.75 and editor.looks.musculo == 0.78 and editor.looks.peso == 0.53, "Composição persistida")
	editor._update("sexo", "f")
	editor._update("cabelo", "cacheado")
	editor._update("textura", "cacheado")
	editor._update("marca", "covinhas")
	editor._update("sardas", 0.75)
	editor._update("desvio_nariz", -0.44)
	editor._update("maquiagem", 0.65)
	editor._update("heterocromia", true)
	editor._update("olho_direito", "#549662")
	editor._update("blusa", "vestido")
	editor._update("estampa_blusa", "floral")
	_check(editor.model.dressed(editor.looks).calca == "nenhuma" and editor.looks.calca != "nenhuma", "Vestido preserva a peça anterior")
	_check(editor.looks.barba == "nenhuma", "Sem barba residual")
	editor._name.text = "Ana"
	editor._edit_name("Ana")
	editor._store(1)
	await _capture("modelos")
	editor._switch(1)
	editor._select_page(1, 4)
	await _capture("detalhes")
	editor._switch(2)
	editor._select_page(2, 1)
	await _capture("vestido")
	var dest := editor.model.path + "1.json"
	var file := FileAccess.open(dest, FileAccess.WRITE)
	file.store_string('{"versao":1,"valores":{},"nome":"x","modo":1}')
	file.close()
	_check(editor.model.read_slot(1).is_empty(), "Rejeitar modelo incompleto")
	for i in 2:
		DirAccess.remove_absolute(editor.model.path + str(i) + ".json")
	print("Escultura · ", editor._widgets.size(), " controles · ", checks, " verificações · ", failed, " falhas")
	get_tree().quit(1 if failed else 0)
