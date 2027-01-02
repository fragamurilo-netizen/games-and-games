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
## A página de jornal é alta: sai no tamanho de uma tela de celular em pé.
const TALL := Vector2i(1080, 1920)


# --- Cartazes ---------------------------------------------------------------------------------

## O cartaz da luta, o mesmo papel que aparece nas telas.
static func fight_poster(w: GameWorld, b: Bout) -> Control:
	var p := FightPoster.of_bout(w, b, w.event(b.event_id))
	p.custom_minimum_size = Vector2(560, 610)
	return p


## O cartaz da noite inteira: a luta principal e o card embaixo, na mesma folha.
static func night_poster(w: GameWorld, ev: FightEvent, main: Bout) -> Control:
	var v := UIKit.vbox(0)
	var p := FightPoster.of_bout(w, main, ev)
	p.cut_low()
	p.custom_minimum_size = Vector2(560, 560)
	v.add_child(p)
	var bill := CardBill.of_event(w, ev, main, Callable())
	if bill != null:
		v.add_child(bill)
	return v


## A vitória de quem venceu, no papel da liga: o que ele ganhou, o nome, como acabou e contra quem.
static func win_poster(w: GameWorld, b: Bout) -> Control:
	var wid := int(b.result.get("winner_id", -1))
	var f := w.fighter(wid)
	var o := w.fighter(b.other(wid))
	var ev := w.event(b.event_id)
	var won := I18n.t("Vitória")
	if b.interim:
		won = I18n.t("Cinturão interino")
	elif b.title:
		# Ranking de antes da luta (0 = campeão), guardado no resultado por Career.resolve.
		var before := int(b.result.get("ra" if wid == b.a else "rb", -1))
		won = I18n.t("Defendeu o cinturão") if before == 0 else (I18n.t("Nova campeã") if f.is_female() else I18n.t("Novo campeão"))
	var p := AthletePoster.of_prize(w, f, won, FightKit.result_text(b), false, OrgLook.of_event(w, ev) if ev != null else {})
	p.high = [won, ev.name if ev != null else ""]
	# "Nocaute técnico (socos no chão), 1º round, 3:13" não cabe ao lado do adversário: fica "Nocaute técnico, 1º round".
	var how := FightKit.result_text(b)
	if "(" in how:
		how = how.get_slice("(", 0).strip_edges() + ("" if Bout.full_time(b.result) else I18n.t(", %dº round") % int(b.result.get("round", 1)))
	p.foot = [how, "", I18n.t("contra %s") % o.short_name() if o != null else f.record_text()]
	p.custom_minimum_size = Vector2(560, 640)
	return p


## A capa do Combate da semana, como aparece na tela: o letreiro, a manchete e as duas chamadas. A largura é fixa: se
## a folha alargasse, as manchetes cresceriam junto e ela nunca caberia.
static func combate_cover(w: GameWorld) -> Control:
	var page := Newspaper.front(w, 560.0)
	page.custom_minimum_size = Vector2(560, 960)
	page.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return page


# --- Imagem -----------------------------------------------------------------------------------

## Monta o cartaz (`build` devolve o miolo) fora da tela e devolve a imagem pronta, em `px`.
static func render(build: Callable, px := SIZE) -> Image:
	var page := Vector2i(LOGICAL.x, roundi(LOGICAL.x * float(px.y) / px.x))
	var was_light := UIColors.light
	UIColors.set_dark(true)
	var root := PanelContainer.new()
	root.theme = UIManager.dark_theme()
	root.size = Vector2(page)
	var sb := StyleBoxFlat.new()
	sb.bg_color = UIColors.INK
	sb.set_content_margin_all(20)
	sb.content_margin_top = 22
	root.add_theme_stylebox_override(&"panel", sb)
	var col := UIKit.vbox(12)
	var body: Control = build.call()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(body)
	col.add_child(UIKit.separator())
	var foot := UIKit.hbox(8)
	var brand := UIKit.label("CAGEPULSE MMA", "Section")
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
	sv.size = px
	sv.size_2d_override = page
	sv.size_2d_override_stretch = true
	sv.transparent_bg = false
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sv.add_child(root)
	var tree := Engine.get_main_loop() as SceneTree
	tree.root.add_child(sv)
	# Miolo maior que o cartaz: aumenta o cartaz na mesma proporção (4:5) até caber. O tamanho é
	# reposto a cada volta porque um rótulo com quebra de linha mede alto nos primeiros quadros e o
	# painel não encolhe sozinho.
	var logical := Vector2(page)
	for i in 4:
		root.size = logical
		for settle in 3:
			await tree.process_frame
		root.size = logical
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
static func save(build: Callable, slug: String, px := SIZE) -> void:
	UIManager.toast("Preparando a imagem...")
	var img: Image = await render(build, px)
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
