class_name Moment
extends RefCounted
## Momentos para mostrar: o cartaz da luta, a vitória (ou o novo campeão) e a capa do Combate viram
## uma imagem de 1080x1350 para guardar na galeria ou mandar para alguém. A imagem é montada fora da
## tela (SubViewport), no tema escuro da noite, com o nome do jogo no rodapé, e o jogador escolhe
## onde guardar (seletor do sistema; sem ele, a pasta Imagens/NoiteDeLuta).

const SIZE := Vector2i(1080, 1350)
## Tamanho lógico do cartaz: a largura da tela do jogo (600), para as letras e os retratos terem o
## tamanho de sempre; a imagem sai 1,8 vez maior, nítida. Se o miolo não couber (nome longo, manchete
## de três linhas), o cartaz cresce na mesma proporção e tudo sai um pouco menor na imagem.
const LOGICAL := Vector2i(600, 750)


# --- Cartazes ---------------------------------------------------------------------------------

## O cartaz da luta: a noite, a cidade e a data, os dois frente a frente e o que vale.
static func fight_poster(w: GameWorld, b: Bout) -> Control:
	var ev := w.event(b.event_id)
	var v := UIKit.vbox(10)
	var head := UIKit.hbox(8)
	var k := UIKit.kicker("%s · %s" % [ev.city, GameWorld.fight_date_text(ev.week)] if ev != null else "", UIColors.L_RED)
	k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(k)
	if b.title or b.interim:
		head.add_child(UIKit.pill("Cinturão" if b.title else "Interino", UIColors.GOLD))
	v.add_child(head)
	var en := UIKit.label(ev.name if ev != null else "", "Big", true)
	en.uppercase = true
	v.add_child(en)
	v.add_child(UIKit.label("%s · %d rounds" % [Matchmaker.division_name(b.division), b.rounds], "Small"))
	v.add_child(FightKit.faceoff(w, w.fighter(b.a), w.fighter(b.b), 330))
	return v


## A vitória de quem venceu: o rosto, o nome grande, como acabou e, no cinturão, "novo campeão" ou
## "defendeu o cinturão".
static func win_poster(w: GameWorld, b: Bout) -> Control:
	var wid := int(b.result.get("winner_id", -1))
	var f := w.fighter(wid)
	var o := w.fighter(b.other(wid))
	var ev := w.event(b.event_id)
	var v := UIKit.vbox(10)
	var kick := "Vitória"
	if b.title or b.interim:
		# Ranking de antes da luta (0 = campeão), guardado no resultado por Career.resolve.
		var before := int(b.result.get("ra" if wid == b.a else "rb", -1))
		kick = ("Defendeu o cinturão" if before == 0 else ("Nova campeã" if f.is_female() else "Novo campeão")) if b.title else "Cinturão interino"
	v.add_child(UIKit.kicker(kick, UIColors.L_RED))
	v.add_child(_fill())
	var pr := FightKit.portrait(w, f, 300, FightKit.tone_of(w, f))
	pr.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(pr)
	var n := UIKit.label(f.display_name(), "Big", true)
	n.uppercase = true
	n.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(n)
	var how := UIKit.label(FightKit.result_text(b), "H3", true)
	how.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(how)
	var line := UIKit.label("contra %s · %s" % [o.display_name() if o != null else "", ev.name if ev != null else ""], "Small", true)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(line)
	var rec := UIKit.label("%s · %s" % [f.record_text(), Matchmaker.division_name(b.division)], "Small", true)
	rec.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(rec)
	v.add_child(_fill())
	return v


## Espaço que estica: centra a vitória entre o título e o rodapé.
static func _fill() -> Control:
	var c := Control.new()
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return c


## A capa do Combate da semana: o logotipo, a manchete com o encontro (ou o rosto) e as outras três.
static func combate_cover(w: GameWorld) -> Control:
	var v := UIKit.vbox(10)
	var logo := UIKit.hbox(8)
	var tick := ColorRect.new()
	tick.color = UIColors.L_RED
	tick.custom_minimum_size = Vector2(12, 38)
	tick.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	logo.add_child(tick)
	var name := UIKit.label("COMBATE", "Display")
	name.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	logo.add_child(name)
	var ed_l := UIKit.label("Edição de %s" % GameWorld.week_short(w.week), "Caps")
	ed_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	logo.add_child(ed_l)
	v.add_child(logo)
	var arts: Array = Combate.latest(w).get("a", [])
	if arts.is_empty():
		v.add_child(UIKit.label("Semana calma no mundo do MMA.", "Title", true))
		return v
	var a: Dictionary = arts[0]
	var ids: Array = a.get("f", [])
	if ids.size() >= 2 and w.fighter(int(ids[0])) != null and w.fighter(int(ids[1])) != null:
		v.add_child(FightKit.faceoff(w, w.fighter(int(ids[0])), w.fighter(int(ids[1])), 240, false))
	elif not ids.is_empty() and w.fighter(int(ids[0])) != null:
		var pr := FightKit.portrait(w, w.fighter(int(ids[0])), 260, FightKit.tone_of(w, w.fighter(int(ids[0]))))
		pr.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(pr)
	v.add_child(UIKit.colored(Combate.kind_name(String(a["k"])).to_upper(), Color("#FF4A4A"), "Kicker"))
	var t := UIKit.label(String(a["t"]), "Title", true)
	t.uppercase = true
	v.add_child(t)
	v.add_child(UIKit.label(String(a["l"]), "Muted", true))
	for i in range(1, mini(arts.size(), 3)):
		var row := UIKit.hbox(8)
		var num := UIKit.label(str(i + 1), "H3")
		num.add_theme_color_override(&"font_color", UIColors.L_RED)
		row.add_child(num)
		var at := UIKit.label(String((arts[i] as Dictionary)["t"]), "Small", true)
		at.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(at)
		v.add_child(row)
	return v


# --- Imagem -----------------------------------------------------------------------------------

## Monta o cartaz (`build` devolve o miolo) fora da tela e devolve a imagem pronta.
static func render(build: Callable) -> Image:
	var was_light := UIColors.light
	UIColors.set_dark(true)
	var root := PanelContainer.new()
	root.theme = UIManager.dark_theme()
	root.size = Vector2(LOGICAL)
	var sb := StyleBoxFlat.new()
	sb.bg_color = UIColors.INK
	sb.border_color = UIColors.L_RED
	sb.border_width_top = 8
	sb.set_content_margin_all(20)
	sb.content_margin_top = 22
	root.add_theme_stylebox_override(&"panel", sb)
	var col := UIKit.vbox(12)
	var body: Control = build.call()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(body)
	col.add_child(UIKit.separator())
	var foot := UIKit.hbox(8)
	var brand := UIKit.label("NOITE DE LUTA", "Section")
	brand.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	brand.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(brand)
	var team := ""
	var gw := GameManager.world
	if gw != null and gw.user_team() != null:
		team = gw.user_team().name
	foot.add_child(UIKit.label(team, "Caps"))
	col.add_child(foot)
	root.add_child(col)
	if was_light:
		UIColors.set_dark(false)
	var sv := SubViewport.new()
	sv.size = SIZE
	sv.size_2d_override = LOGICAL
	sv.size_2d_override_stretch = true
	sv.transparent_bg = false
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sv.add_child(root)
	var tree := Engine.get_main_loop() as SceneTree
	tree.root.add_child(sv)
	# Miolo maior que o cartaz: aumenta o cartaz na mesma proporção (4:5) até caber. O tamanho é
	# reposto a cada volta porque um rótulo com quebra de linha mede alto no primeiro quadro e o
	# painel não encolhe sozinho.
	var logical := Vector2(LOGICAL)
	for i in 4:
		root.size = logical
		await tree.process_frame
		var need := root.get_combined_minimum_size()
		if need.x <= logical.x + 0.5 and need.y <= logical.y + 0.5:
			break
		logical = (logical * maxf(need.x / logical.x, need.y / logical.y)).ceil()
		sv.size_2d_override = Vector2i(logical)
	# Os retratos chegam depois (Portraits) e o VS do cartaz entra com animação.
	for i in 30:
		await tree.process_frame
	var wait := 0
	while Portraits.pending() > 0 and wait < 600:
		await tree.process_frame
		wait += 1
	root.size = logical
	await tree.process_frame
	await RenderingServer.frame_post_draw
	var img := sv.get_texture().get_image()
	sv.queue_free()
	return img


## Pasta das imagens quando o aparelho não tem seletor de arquivos.
static func fallback_dir() -> String:
	var dir := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
	if dir == "":
		dir = OS.get_user_data_dir()
	return dir.path_join("NoiteDeLuta")


## Monta e oferece para guardar: o seletor do sistema pergunta onde (no Android, a galeria ou os
## downloads); sem seletor, vai para Imagens/NoiteDeLuta.
static func save(build: Callable, slug: String) -> void:
	UIManager.toast("Preparando a imagem...")
	var img: Image = await render(build)
	var buf := img.save_png_to_buffer()
	var d := Time.get_date_dict_from_system()
	var file := "noite-de-luta-%s-%04d%02d%02d.png" % [slug.to_lower().validate_filename().replace(" ", "-"), int(d["year"]), int(d["month"]), int(d["day"])]
	if DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE):
		DisplayServer.file_dialog_show(I18n.t("Salvar imagem"), fallback_dir(), file, false, DisplayServer.FILE_DIALOG_MODE_SAVE_FILE,
			PackedStringArray(), func(ok: bool, paths: PackedStringArray, _filter: int):
				if ok and not paths.is_empty():
					_done(_write(paths[0], buf), ""))
		return
	DirAccess.make_dir_recursive_absolute(fallback_dir())
	var path := fallback_dir().path_join(file)
	_done(_write(path, buf), path)


static func _write(path: String, buf: PackedByteArray) -> bool:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_buffer(buf)
	f.close()
	return true


static func _done(ok: bool, where: String) -> void:
	if ok:
		UIManager.toast(I18n.t("Imagem salva.") + ("" if where == "" else " " + where), UIColors.GREEN)
	else:
		UIManager.toast("Não foi possível salvar a imagem.", UIColors.RED)
