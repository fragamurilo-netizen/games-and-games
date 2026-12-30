extends SceneTree
## godot --headless -s res://tools/combate_media_probe.gd
## Para fotografar, execute com GL e passe -- --out=/tmp/album
var Media: GDScript
const Duel := preload("res://scripts/systems/distance_duel.gd")
const Night := preload("res://scripts/systems/fight_night.gd")
var errors := 0
var out := ""
var frames := ""
var holder: VBoxContainer


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	print("OK " if ok else "FALHA ", message)
	if not ok:
		errors += 1


func _shot(file: String) -> void:
	if out.is_empty():
		return
	for i in 12:
		await process_frame
	holder.queue_redraw()
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	_check(img.save_png(out.path_join(file+".png"))==OK,file)


func _mount(w: GameWorld, item: Control) -> Control:
	holder.add_child(item)
	var card := item
	var elapsed := Time.get_ticks_usec()
	for frame in 240:
		await process_frame
		if not card._pending:
			print("Até a foto (ms): ", (Time.get_ticks_usec() - elapsed) / 1000.0)
			break
	_check(not card._shots.is_empty() and not card._pending, "Álbum pronto com %d imagens" % card._shots.size())
	_check(card._picture.texture != null and not card.is_processing(), "Foto congelada sem processamento")
	_check(card._scene != null and card._scene.press_preview, "Sem vibração durante a leitura")
	_check(not card._page.text.is_empty() and card._next == card._selected + 1, "Legenda da ação sincronizada")
	_check(w.fighters.has(card._current.a) and w.fighters.has(card._current.b), "Identidade dos atletas")
	return card


func _settle(card: Control) -> void:
	for i in 240:
		if not card._pending:
			return
		await process_frame
	_check(false, "Foto em 240 quadros")


func _tap(control: Control) -> void:
	await process_frame
	for pressed in [true, false]:
		var event := InputEventScreenTouch.new()
		event.index = 0
		event.device = 0
		event.position = control.get_global_rect().get_center()
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame
	await process_frame


func _run() -> void:
	OS.low_processor_usage_mode = false
	Media = load("res://scripts/ui/components/combate_media.gd")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--frames="):
			frames = arg.trim_prefix("--frames=")
			DirAccess.make_dir_recursive_absolute(frames)
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
			DirAccess.make_dir_recursive_absolute(out)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(600,1072)
	var bg := ColorRect.new()
	bg.color = UIColors.BG
	root.add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var scroll := ScrollContainer.new()
	bg.add_child(scroll)
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder = UIKit.vbox()
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var margins := UIKit.margin(holder,20,20,20,20)
	margins.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(margins)
	var w := Duel.create()
	var b: Bout = w.bouts.values()[0]
	var state := w.rng.state
	var before := JSON.stringify(b.to_dict())
	var a := w.fighter(b.a)
	a.vida["real"] = true
	_check(Media.feature(w,-1,a.id) == null, "Treino só com personagens fictícios")
	a.vida.erase("real")
	var fields := a.to_dict().duplicate(true)
	var fighter := JSON.stringify(fields)
	_check(Media.feature(w,b.id) == null,"Sem fita não há vídeo desta luta")
	var drill := await _mount(w,Media.section(w))
	_check(drill._current.bout == -1,"Treino identificado")
	var snap: int = drill._selected
	await _shot("01-treino")
	await _tap(drill._forward)
	await _settle(drill)
	_check(drill._shots.size()==1 or drill._selected != snap, "Toque na seta da próxima foto")
	await _shot("02-tecnica")
	await _tap(drill._toggle)
	_check(drill._playing, "Toque em Assistir")
	for i in 8:
		drill._process(1.0/30.0)
	await _tap(drill._picture)
	_check(drill._paused and not drill._playing, "Pausa")
	drill._change_speed()
	drill._play()
	for i in 900:
		drill._process(1.0/30.0)
		if not drill._playing:
			break
	_check(not drill._playing and drill._scene.idle(),"Treino completo")
	drill.free()
	_check(state == w.rng.state,"Sorteio intacto")
	_check(before == JSON.stringify(b.to_dict()),"Cartel intacto")
	_check(fighter == JSON.stringify(a.to_dict()),"Ficha intacta")
	for field in fields:
		if fields[field] != a.to_dict()[field]:
			print("Alterou ", field)
	var engine := Night.engine(w,b)
	Duel.prepare(engine)
	var result := engine.run_all()
	Night.settle(w,b,engine,result)
	state = w.rng.state
	before = JSON.stringify(b.to_dict())
	var album := await _mount(w,Media.section(w))
	_check(album._current.bout == b.id, "Gravação em primeiro lugar")
	_check(album._pair[0] != a and album._pair[0].id == a.id,"Usa a ficha histórica")
	await _shot("03-arquivo")
	if not out.is_empty():
		var copy := ImageTexture.create_from_image(album._vp.get_texture().get_image())
		var export_image: Image = await (load("res://scripts/ui/components/moment.gd") as GDScript).render(album._poster.bind(copy))
		_check(export_image.get_size() == Vector2i(1080,1350) and export_image.save_png(out.path_join("06-Foto-do-lance.png")) == OK, "Foto exportada")
		root.size = Vector2i(935,620)
		await _shot("08-desktop")
		_check(album._picture.size.x < 550, "Colunas compactas no PC")
		root.size = Vector2i(600,1072)
		await process_frame
	for i in album._shots.size():
		var start := Time.get_ticks_usec()
		var index: int = posmod(album._selected+1,album._shots.size())
		album._step(1)
		await _settle(album)
		print("Foto ", index+1, " · ", album._line.text, " · ", (Time.get_ticks_usec() - start) / 1000.0," ms")
		_check(album._selected == index, "Contato da foto %d" % (index+1))
	album._step(-1)
	await _settle(album)
	await _shot("04-arquivo")
	album._choose(1)
	await _settle(album)
	_check(album._current.bout == -1 and not album._watch.visible, "Alterna entre arquivo e treino")
	album.free()
	var desk := preload("res://scripts/systems/combate_redacao.gd")
	var marker := desk.highlight(w,b)
	var cue: Array = JSON.parse_string(JSON.stringify(marker.cue))
	var feature := await _mount(w,Media.feature(w,b.id,-1,cue))
	var photo: Dictionary = feature._shots[feature._selected]
	_check(feature._current.clip == int(cue[0]) and int(photo.r) == int(cue[2]) and int(photo.t) == int(cue[3]) and photo.type == cue[4] and int(photo.side) == int(cue[5]), "Raio X abre na foto do lance citado")
	cue[2] = -1
	_check(Media.feature(w,b.id,-1,cue) == null, "Marca inválida não abre outra foto")
	_check(feature._watch.visible, "Atalho para o recorte da TV")
	await _shot("05-materia")
	if not out.is_empty():
		root.size = Vector2i(402,620)
		await _shot("09-coluna")
		_check(feature._toggle.icon != null and feature._toggle.accessibility_name != "" and feature._watch.get_global_rect().end.x <= root.size.x, "Ação compacta e acessível")
		root.size = Vector2i(600,1072)
		await process_frame
	feature._change_speed()
	feature._play()
	feature.set_process(false)
	for i in 900:
		feature._process(1.0/30.0)
		if not frames.is_empty():
			await RenderingServer.frame_post_draw
			var image := root.get_texture().get_image()
			image.save_png(frames.path_join("%03d.png" % i))
			await process_frame
		if not feature._playing:
			break
	_check(not feature._playing and feature._scene.idle(),"Clipe de arquivo completo")
	feature.free()
	_check(state == w.rng.state and before == JSON.stringify(b.to_dict()),"Recortes e resultado intactos")
	print("Mídia · %d falhas" % errors)
	quit(int(errors!=0))
