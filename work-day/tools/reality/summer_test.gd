extends Node


const Editor = preload("res://scripts/reality/ui/editor.gd")
const Surface = preload("res://scripts/reality/view/avatar_surface.gd")
const Wardrobe = preload("res://scripts/reality/view/avatar_wardrobe.gd")
const Cast = preload("res://scripts/reality/sim/cast_gen.gd")
const HM = preload("res://scripts/reality/sim/housemate.gd")
var checks := 0
var errors := 0
var folder := ""
var ed: Editor


func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error(message)


func _settle() -> void:
	var deadline := Time.get_ticks_msec() + 45000
	while (ed._dirty >= 0 or ed._av._job != null or not ed._av.ready_body()) and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	check(ed._av._job == null and ed._av.ready_body(), "Prazo de montagem do avatar")


func _snap(id: String) -> void:
	if folder == "": return
	await _settle()
	for i in 3: await RenderingServer.frame_post_draw
	check(get_viewport().get_texture().get_image().save_jpg(folder.path_join(id + ".jpg"), 0.96) == OK, "Foto " + id)


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): folder = a.trim_prefix("--out=")
	if folder != "": DirAccess.make_dir_recursive_absolute(folder)
	var gen := Cast.new()
	gen.rng = RandomNumberGenerator.new()
	gen.rng.seed = 583
	var card := Cast.card(gen._person("f", "anonimos", 1))
	ed = Editor.new()
	ed.open(card)
	ed.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(ed)
	await _settle()
	ed.looks.cabelo = "butterfly"
	ed.looks.textura = "ondulado"
	ed.looks.cabeca = ""
	ed.looks.cabelo_fx.balanco = 0.78
	ed.looks.pele_det.celulite = 0.62
	ed.looks.corpo.elasticidade = 0.82
	ed._hair_group = "Novos"
	ed._light("sol")
	ed.show_tab("cabelo")
	ed.touch()
	await _settle()
	await _snap("Cortes")
	ed._hair_page = "ajuste"
	ed.show_tab("cabelo")
	await _snap("Fios")
	ed._wear("banho")
	ed._focus = 0
	ed._apply_line("Maré")
	ed._current().cava = 0.88
	ed._preview = {"wet": 0.82, "sweat": 0.44, "flush": 0.48}
	ed.show_tab("roupa")
	ed.touch()
	await _settle()
	check(ed._av.outfit_id == "banho", "Roupa de banho na prévia")
	check(is_equal_approx(ed._av._wet, 0.82), "Umidade da prévia")
	await _snap("Mare")
	var result: Dictionary = HM.dec(JSON.parse_string(JSON.stringify(HM._enc(ed.result()))))
	var dressed := Wardrobe.outfit(result.looks, 73, "banho")
	check(dressed.get("calca") == "biquini_alto" and is_equal_approx(dressed.get("cava", 0.0), 0.88), "Cava do traje persistida")
	check(is_equal_approx(dressed.pele_det.celulite, 0.62) and is_equal_approx(dressed.cabelo_fx.balanco, 0.78), "Traços persistidos")
	check(not dressed.has("wet") and not dressed.has("flush"), "A luz e a umidade são só uma prévia")
	check(not Wardrobe.outfit(dressed, 73, "casual").has("cava"), "A cava não afeta o jeans")
	for id: String in Wardrobe.data().banho.linhas:
		var set_ := Wardrobe.seaside(id)
		check(Wardrobe.data().pecas.has(set_.calca) and (set_.blusa == "nenhuma" or Wardrobe.data().pecas.has(set_.blusa)), id)
	var old: Dictionary = result.looks.duplicate(true)
	old.armario.banho[0].calca = "biquini_baixo"
	old.armario.banho[0].erase("cava")
	check(Wardrobe.outfit(old, 73, "banho").calca == "biquini_baixo", "Respeita armário antigo")
	_physics(dressed)
	ed.show_tab("pele")
	ed._focus = 1.0
	await _snap("Pele")
	if folder != "" and "--filme=1" in OS.get_cmdline_user_args():
		ed.show_tab("roupa")
		for set_: Array in [["Maré", "corpo", "andar", "butterfly"], ["Brisa", "rosto", "conversar", "shag_cacheado"], ["Pitanga", "corpo", "andar", "bob_frances"]]:
			ed.looks.cabelo = set_[3]
			ed._wear("banho")
			ed._apply_line(set_[0])
			ed._frame_mode = set_[1]
			ed._pick_pose(set_[2])
			ed._poses_menu.select(Editor.POSES.keys().find(set_[2]))
			ed._keep_scroll.call_deferred(0)
			await _settle()
			ed._focus = 1.0 if set_[1] == "rosto" else 0.0
			for i in 12: await get_tree().process_frame
			for i in 72:
				ed._yaw = 0.2 + 0.86 * sin((i / 72.0 - 0.5) * PI)
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_jpg(folder.path_join("%s-%03d.jpg" % [set_[0], i]), 0.96)
	ed.queue_free()
	await get_tree().process_frame
	print("Coleção Sol e mar • ", checks, " verificações • ", errors, " erros")
	get_tree().quit(0 if errors == 0 else 1)


func _physics(dressed: Dictionary) -> void:
	var s := Surface.new()
	var anim := ed._av.anim
	var high := 0.0
	var diff := 0.0
	var state := {"exertion": 0.82, "sunlight": Vector4(0.63, 0.73, 0.0, 0.84)}
	for i in 240:
		anim._phase = fposmod(i * 0.032, 1.0)
		anim.speed = 2.6 if i < 120 else 0.0
		var packed := s.step(anim, state, dressed, 1.0 / 60.0, false, 0.61)
		if i < 120:
			high = maxf(high, absf(s.pelvis))
			diff = maxf(diff, absf(s.lag.x - s.pelvis))
		check(packed.is_finite() and packed.w <= 16777215 and packed.y <= 16777215, "Precisão dos canais")
		check(int(packed.z / 65536.0) == 214 and int((packed.x - 3) / 4) % 64 == 38, "Sol e cabelo")
	check(high > 0.1 and high < 1.3 and diff > 0.1, "Resposta distinta do tronco e do quadril")
	check(s.lag.length() < 0.001 and absf(s.pelvis) < 0.001, "Repouso após parar")
	s.step(anim, state, dressed, 0.0, true, 0.0)
	check(s.lag == Vector2.ZERO and s.pelvis == 0.0, "Sem salto na entrada")
	anim.dressing = 1.0
	anim._seal = 0.4
	anim._tongue = 0.8
	state.burn = 0.5
	var value := 0.0
	for i in 40: value = s.step(anim, state, dressed, 0.025, false, 1.0).x - 3.0
	check(int(value / 65536) == 15 and int(value / 4096) % 16 == 12 and int(value / 256) % 16 == 6, "Barra e boca")
	check(int(value / 4) % 64 == 63 and fmod(value, 4) == 0.5, "Cabelo e rubor")
	anim.dressing = 0.0
	anim._seal = 0.0
	anim._tongue = 0.0
	for i in 40: value = s.step(anim, state, dressed, 0.025, false, 0.0).x - 3.0
	check(value == 0.5 and absf(s.hem) < 0.001, "A barra volta ao repouso")
	print("Pico da resposta normalizada do quadril ", high, ", diferença máxima para o tronco ", diff)
	var peaks := []
	for wet: float in [0.0, 1.0]:
		state.wet = wet
		var cloth := Surface.new()
		var peak := 0.0
		for i in 240:
			anim.yaw_rate = 3.0 if i < 16 else 0.0
			cloth.step(anim, state, dressed, 1.0 / 60.0, false, wet)
			peak = maxf(peak, absf(cloth.fabric.x))
			var bits := cloth.fabric_code() + 20.0 + 0.75
			check(fposmod(bits, 32.0) == 20.75 and bits < 32768, "canais de lavagem")
		peaks.append(peak)
		check(cloth.fabric.length() < 0.001, "acomodação")
		cloth.step(anim, state, dressed, 0.0, true, wet)
		check(cloth.fabric_code() == 0.0, "sem energia no salto")
	check(peaks[0] > peaks[1] and peaks[0] < 1.5, "giro amortecido com água")
	print("Giro, deslocamento relativo seco e molhado ", peaks)
