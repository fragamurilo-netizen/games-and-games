extends SceneTree
## Sem fotos externas. Contorno conhecido, zoom, ajuste de pontos, cores e ida e volta pelo save.
const Study := preload("res://scripts/generation/photo_reference.gd")
const Guides := preload("res://scripts/ui/components/photo_guides.gd")
var failures := 0


func _check(ok: bool, why: String) -> void:
	if not ok:
		push_error(why)
		failures += 1


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var actor := Fighter.new()
	actor.face_seed = 555
	var skin: Color = FaceGen.SKIN_COLORS[2]
	var source := Image.create(500, 500, false, Image.FORMAT_RGBA8)
	source.fill(skin)
	for x in [200, 300]:
		source.fill_rect(Rect2i(x - 4, 196, 9, 9), Color.BLACK)
	var head := Study.new(source, false)
	_check(head.points.size() == 27 and not head.outline, "Guias manuais")
	var shadow: Image = source.duplicate()
	shadow.fill_rect(Rect2i(250, 214, 220, 260), skin.darkened(0.5))
	_check(Study.new(shadow, false).styling(false).bd == FaceGen.B_NONE, "Sombra lateral sem barba")
	_check(absf(head.points[6].y - 200) <= 5, "Sugestão por contraste")
	var controls := head.propose(actor, 1.0)
	_check(controls.size() == 8 and not controls.has("sk"), "Rosto sem cor automática")
	var half := head.propose(actor, 0.5)
	_check(absf(half.an_width - (controls.an_width + VisualIdentity.resolve(actor.face_seed, {}).width) * 0.5) < 0.01, "Influência")
	head.sampled = {0: true, 1: true, 2: true}
	var tinted := head.propose(actor, 1.0)
	_check(tinted.size() == 11 and tinted.sk == 2 and head.sample(0).a > 0.99, "Amostra de pele")
	actor.sex = "f"
	_check(not head.propose(actor, 1.0).has("stubble_tone"), "Barba inativa")
	var guide := Guides.new()
	guide.size = Vector2(410, 360)
	guide.setup(head, ImageTexture.create_from_image(source), 3, 1.0, Vector2(250, 250))
	for zoom in [1.0, 2.0, 4.0]:
		guide.magnify(zoom)
		var pos := guide._origin() + head.points[6] * guide._scale_px()
		guide._press(pos)
		guide._move(pos + Vector2(guide._scale_px() * 5.0, 0))
		_check(absf(head.points[6].x - head.original[6].x - 5) < 0.01, "Movimento com zoom")
		_check(head.propose(actor, 1.0).an_spacing < controls.an_spacing, "Distância ocular")
		head.reset()
	guide.free()
	head.points[1] = head.points[0]
	_check(head.propose(actor, 1.0).is_empty(), "Medida inválida")
	head.reset()
	_check(head.propose(actor, 1.0) == controls and actor.look.is_empty(), "Reiniciar sem alterar atleta")
	var body_img := Image.create(320, 500, false, Image.FORMAT_RGBA8)
	body_img.fill(Color.TRANSPARENT)
	body_img.fill_rect(Rect2i(139, 10, 42, 480), skin)
	body_img.fill_rect(Rect2i(88, 104, 144, 42), skin)
	body_img.fill_rect(Rect2i(117, 146, 86, 84), skin)
	body_img.fill_rect(Rect2i(111, 230, 98, 55), skin)
	var body := Study.new(body_img, true)
	var build := body.propose(actor, 1.0)
	_check(body.outline and body.points.size() == 20 and absf(body._length(0) - 144) < 1.0, "Largura em fundo transparente")
	_check(build.size() >= 7 and build.an_shoulders > 0.5, "Proporções de base")
	var studio := Image.create(320, 500, false, Image.FORMAT_RGBA8)
	studio.fill(Color("#374256"))
	studio.blend_rect(body_img, Rect2i(0, 0, 320, 500), Vector2i.ZERO)
	studio.convert(Image.FORMAT_RGB8)
	var copy_bytes := studio.get_data()
	var opaque := Study.new(studio, true)
	_check(opaque.outline and opaque.plain_background, "Fundo opaco uniforme")
	_check(opaque.propose(actor, 1.0) == build and copy_bytes == studio.get_data(), "Mesma medida sem alterar foto")
	for i in 10:
		studio.fill_rect(Rect2i(0, i * 50, 320, 50), Color.from_hsv(i * 0.1, 1.0, 1.0))
	_check(not Study.new(studio, true).outline, "Fundo complexo mantém guias manuais")
	var bigger: Image = body_img.duplicate()
	bigger.resize(640, 1000)
	var scaled := Study.new(bigger, true).propose(actor, 1.0)
	for key: String in build:
		_check(absf(build[key] - scaled[key]) < 0.14, "Mudança de escala em " + key)
	# Uma inclinação no plano não muda as proporções anatômicas.
	for model in [head, body]:
		var start: Dictionary = model.targets()
		var pivot: Vector2 = model._mid(0)
		for i in model.points.size():
			model.points[i] = pivot + (model.points[i] - pivot).rotated(deg_to_rad(-11.0))
		var aligned: Dictionary = model.targets()
		for axis: String in start:
			_check(aligned.has(axis) and absf(start[axis] - aligned[axis]) < 0.001, "Alinhamento de " + axis)
		model.reset()
		for i in (Study.BODY.size() if model.body else Study.HEAD.size()):
			model.confirmed[i] = true
		var extended: Dictionary = model.targets()
		_check(extended.size() == (12 if model.body else 14), "Número de eixos opcionais")
		for axis: String in extended:
			_check(axis in VisualIdentity.AXES or axis in VisualIdentity.DETAILS, "Eixo suportado " + axis)
		model.reset()
	var refs := [head]
	for i in 2:
		var sample: Image = source.duplicate()
		sample.set_pixel(0, i, Color.BLUE)
		var next := Study.new(sample, false)
		next.points[10].x -= 31.0 if i == 1 else 0.2
		refs.append(next)
	var blended := Study.combine(refs, actor, 1.0)
	_check(blended.count == 3 and "mouth" in blended.disagree, "Divergência localizada entre três fotos")
	_check(absf(blended.changes.an_mouth - controls.an_mouth) < 0.04, "Robustez contra uma medida isolada")
	_check(blended.changes == Study.combine([refs[2], refs[1], head, head, body], actor, 1.0).changes, "Ordem, foto repetida e corpo no rosto")
	_check(not blended.changes.has("hs") and not blended.styles.has("bd"), "Estilo opcional")
	var requested := Study.combine(refs, actor, 1.0, null, {"hs": true, "fs": true, "bd": true})
	_check(requested.changes.has("hs") and requested.changes.has("fs") and not requested.changes.has("bd"), "Sugestões femininas")
	refs[2].points[1] = refs[2].points[0]
	_check(Study.combine(refs, actor, 1.0).count == 2, "Medida inválida excluída")
	_check(Study.consensus([0.0, 1.0], [1.0, 0.25]) < 0.25, "Peso de qualidade")
	_check(actor.look.is_empty(), "Comparações não alteram a ficha")
	actor.look = controls.merged(build)
	var copy := Fighter.from_dict(actor.to_dict().duplicate(true))
	var dna := VisualIdentity.resolve(copy.face_seed, copy.look)
	for key: String in actor.look:
		_check(key.begins_with("an_") and absf(float(dna[key.substr(3)]) - float(actor.look[key])) < 0.001, "Save de " + key)
	body.points[7] = body.points[6]
	_check(body.propose(actor, 1.0).is_empty(), "Altura inválida")
	var side := Study.new(studio, false, true)
	_check(side.problem() == "" and side.targets().size() == 6, "seis controles no perfil")
	var measures := side.targets()
	for i in side.points.size():
		side.points[i] = Vector2(-side.points[i].x, side.points[i].y).rotated(.28) * 1.4
	for k: String in measures:
		_check(absf(side.targets()[k] - measures[k]) < .0001, "perfil independente de escala, rotação e espelho " + k)
	side.points[5] = side.points[4]
	_check(not side.problem().is_empty() and side.targets().is_empty(), "nariz inconsistente não altera o rosto")
	print("[foto] 14 eixos faciais, 12 corporais, alinhamento, consenso, cores, zoom e save. Falhas ", failures)
	quit(1 if failures else 0)
