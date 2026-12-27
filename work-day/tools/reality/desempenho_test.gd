extends Node
## Confere o medidor (F3), os cinco níveis na tela de opções, a troca na hora e o arquivo de opções antigo.
##   godot --headless --path . -- --tool=reality/desempenho_test          com --out=PASTA e tela, guarda duas fotos
const Leave = preload("res://scripts/reality/leave.gd")
const Options = preload("res://scripts/reality/ui/options.gd")
const Desempenho = preload("res://scripts/reality/ui/desempenho.gd")
var falhas := 0


func confere(ok: bool, o_que: String) -> void:
	print(("ok     " if ok else "FALHA  ") + o_que)
	falhas += 0 if ok else 1


func tecla(k: Key) -> void:
	for baixo: bool in [true, false]:
		var e := InputEventKey.new()
		e.keycode = k
		e.physical_keycode = k
		e.pressed = baixo
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await get_tree().process_frame


func foto(nome: String) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out=") and DisplayServer.get_name() != "headless":
			for i in 6:
				await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg(a.get_slice("=", 1) + "/" + nome + ".jpg", 0.9)


func _ready() -> void:
	var antes := GraphicsQuality.current_id()
	# opções gravadas por uma versão antiga: sem a parte de vídeo e com uma chave que não existe mais
	var d: Dictionary = Options.DEFAULTS.duplicate(true)
	Options._merge(d, {"volumes": {"musica": 0.25}, "tts": true, "sumiu": 3})
	confere(is_equal_approx(d.volumes.musica, 0.25) and d.tts and d.video.limite == 0.0 and not d.has("sumiu"), "opções antigas continuam valendo")
	confere(GraphicsQuality.ORDER.map(func(x: String) -> String: return GraphicsQuality.label(x)) == ["Baixo", "Médio", "Alto", "Ultra", "Cinematográfico"], "cinco níveis com nome certo")
	confere(Desempenho.sugerir({"baixa": {"fps": 140.0, "pior": 90.0}, "media": {"fps": 80.0, "pior": 60.0}, "alta": {"fps": 41.0, "pior": 30.0}}) == "media", "teste sugere o nível mais alto que roda liso")
	GraphicsQuality.set_level("baixa")
	var g: Node = load("res://scripts/reality/game.gd").new()
	add_child(g)
	g.begin({"modo": "espectador", "seed": 7, "regras": {"participantes": 8, "dias": 60}, "jogador": -1})
	for i in 5:
		await get_tree().process_frame
	var perf: Control = g.hud.get_node("Desempenho")
	confere(not perf._painel.visible, "medidor começa fechado")
	await tecla(KEY_F3)
	confere(perf._painel.visible and "quadros/s" in perf._txt.text and "0.15.0" in perf._txt.text, "F3 abre o medidor")
	await foto("medidor")
	await tecla(KEY_F3)
	confere(not perf._painel.visible, "F3 fecha o medidor")
	var tela := Options.new()
	tela.ctx = {"house": g.house}
	var camada := CanvasLayer.new()
	camada.layer = 90
	add_child(camada)
	camada.add_child(tela)
	tela.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await get_tree().process_frame
	for id: String in GraphicsQuality.ORDER:
		var alvo: BaseButton = null
		for b: Node in tela.find_children("*", "BaseButton", true, false):
			if b is Button and (b as Button).text == GraphicsQuality.label(id):
				alvo = b
		confere(alvo != null, "botão %s existe" % GraphicsQuality.label(id))
		if alvo == null:
			continue
		if alvo.toggle_mode:
			alvo.button_pressed = true
		alvo.pressed.emit()
		for i in 2:
			await get_tree().process_frame
		var q: Dictionary = GraphicsQuality.levels()[id]
		confere(GraphicsQuality.current_id() == id and is_equal_approx(get_viewport().scaling_3d_scale, float(q.escala)) and preload("res://scripts/reality/view/avatar.gd").face_m == float(q.npc_rosto_m), "%s vale na hora" % q.nome)
		if id == "baixa":
			await foto("opcoes")
			if DisplayServer.get_name() != "headless":
				break      # sem placa de vídeo cada nível pede centenas de programas de desenho; os outros se conferem sem tela
	GraphicsQuality.set_level(antes)
	print("desempenho: %s" % ("TUDO CERTO" if falhas == 0 else "FALHA em %d" % falhas))
	await Leave.close(get_tree())
