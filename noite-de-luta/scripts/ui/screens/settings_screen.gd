extends BaseScreen
## Opções do aparelho (som, vibração, luta ao vivo, movimento). Com uma carreira aberta, as
## dicas das telas; no menu, o que fazer com a carreira salva. No fim, a versão e os créditos.

const VideoMotion := preload("res://scripts/ui/fight2d/video_motion.gd")
const Profile := AppSettings.GraphicsProfile
const VOLUMES := [[30, "Baixo"], [60, "Médio"], [100, "Alto"]]


## As opções em cinco abas (Geral, Tela, Luta, Som, Dados): antes era um rolo só com quinze
## seções. `flat` devolve tudo num fluxo só, que a versão de PC reparte nas páginas dela.
var flat := false
var _tab := "geral"


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = "Opções"
	show_nav = false
	max_content_width = 820.0
	_tab = String(p.get("tab", "geral"))


func _on(tab: String) -> bool:
	return flat or _tab == tab


func _pick_world(mode: String) -> void:
	if AppSettings.world_real == (mode == "real"):
		return
	AppSettings.world_real = mode == "real"
	AppSettings.save_settings()
	WorldEditorBase.invalidate()
	GameManager.rev += 1
	refresh.call_deferred()


func refresh() -> void:
	var c := reset()
	if not flat:
		sections([["geral", "Geral"], ["tela", "Tela"], ["luta", "Luta"], ["som", "Som"], ["dados", "Dados"]], _tab, func(k: String):
			_tab = k
			params["tab"] = k
			set_meta(&"scroll_y", 0)
			refresh())
	if _on("geral"):
		if world() != null:
			c.add_child(UIKit.menu_group([UIKit.menu_row("tactics", I18n.t("Editor"), I18n.t("Atletas, equipes e valores"), func(): UIManager.push("career_editor"))]))
		else:
			c.add_child(UIKit.section_header("Mundo"))
			c.add_child(_world_cover())
			if not Edition.store:
				c.add_child(UIKit.segment([["real","Mundo real"],["ficticio","Mundo fictício"]], "real" if AppSettings.world_real else "ficticio", _pick_world))
				c.add_child(UIKit.label("Vale para o Editor e para novas carreiras. As carreiras salvas mantêm o próprio mundo.", "Meta", true))
			c.add_child(UIKit.menu_row("tactics", "Editor", "Atletas, organizações e academias", UIManager.push.bind("world_editor")))
	if _on("tela"):
		if not AppSettings.only_3d():
			c.add_child(UIKit.section_header(I18n.t("Retratos")))
			c.add_child(preload("res://scripts/ui/components/portrait_options.gd").new())
	var pc: Node = UIManager.main.get("desktop") if UIManager.main != null else null
	if _on("geral"):
		if pc != null:
			c.add_child(UIKit.section_header(I18n.t("Computador")))
			var computer := UIKit.card()
			pc.add_options(computer)
			c.add_child(UIKit.card_panel(computer))
	if _on("geral"):
		c.add_child(UIKit.section_header("Idioma"))
		var langs := GridContainer.new()
		langs.columns = 2
		langs.add_theme_constant_override(&"h_separation", 10)
		langs.add_theme_constant_override(&"v_separation", 10)
		var g := ButtonGroup.new()
		for code in I18n.LANGS:
			var b := UIKit.chip(I18n.lang_name(code), code == I18n.lang, g, func(): _set_lang(code))
			# Cada idioma aparece escrito nele mesmo, nunca traduzido.
			b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			langs.add_child(b)
		var lcard := UIKit.card()
		lcard.add_child(langs)
		c.add_child(UIKit.card_panel(lcard))

	if _on("som"):
		c.add_child(UIKit.section_header("Som"))
		var sound := UIKit.card()
		sound.add_child(_toggle("Efeitos sonoros", AppSettings.sound, func(on: bool):
			AppSettings.sound = on
			AppSettings.save_settings()
			Sfx.apply_volumes()
			refresh.call_deferred()))
		if AppSettings.sound:
			sound.add_child(UIKit.label("Volume", "Muted"))
			var items: Array = []
			for v: Array in VOLUMES:
				items.append([str(v[0]), I18n.ctx("nivel", String(v[1]))])
			sound.add_child(UIKit.segment(items, str(_volume_step()), func(k: String):
				AppSettings.sfx_volume = int(k)
				AppSettings.save_settings()
				Sfx.apply_volumes()
				Sfx.play("score")))
		sound.add_child(_toggle("Música", AppSettings.music, func(on: bool):
			AppSettings.music = on
			AppSettings.save_settings()
			Sfx.apply_volumes()
			refresh.call_deferred()))
		if AppSettings.music:
			sound.add_child(UIKit.label("Volume da música", "Muted"))
			var mitems: Array = []
			for v: Array in VOLUMES:
				mitems.append([str(v[0]), I18n.ctx("nivel", String(v[1]))])
			sound.add_child(UIKit.segment(mitems, str(_music_step()), func(k: String):
				AppSettings.music_volume = int(k)
				AppSettings.save_settings()
				Sfx.apply_volumes()))
			if not Edition.store:
				sound.add_child(_toggle("Música real nas entradas (internet)", AppSettings.real_music, func(on: bool):
					AppSettings.real_music = on))
		sound.add_child(UIKit.label("Narração da luta", "Muted"))
		sound.add_child(UIKit.segment(BroadcastBooth.modes(), str(AppSettings.booth), func(k: String):
			BroadcastBooth.pick(k)
			refresh.call_deferred()))
		if AppSettings.booth > 0:
			sound.add_child(UIKit.label("Volume da narração", "Muted"))
			var bitems: Array = []
			for v: Array in VOLUMES:
				bitems.append([str(v[0]), I18n.ctx("nivel", String(v[1]))])
			sound.add_child(UIKit.segment(bitems, str(_nearest_step(AppSettings.booth_volume)), func(k: String):
				AppSettings.booth_volume = int(k)
				AppSettings.save_settings()
				Sfx.apply_volumes()))
		sound.add_child(_toggle("Vibração", AppSettings.vibration, func(on: bool):
			AppSettings.vibration = on
			if on:
				Sfx.vibrate(30)
			for id in Input.get_connected_joypads():
				if on:
					Input.start_joy_vibration(id,.24,.34,.1)
				else:
					Input.stop_joy_vibration(id)))
		sound.add_child(UIKit.button(I18n.t("Controle"),"GhostButton",preload("res://scripts/ui/controller_nav.gd").guide))
		c.add_child(UIKit.card_panel(sound))

	if _on("tela"):
		c.add_child(UIKit.section_header(I18n.t("Gráficos")))
		c.add_child(_graphics(pc, OS.has_feature("mobile")))
		var posters := UIKit.card()
		posters.add_child(UIKit.label("Arte dos cartazes", "H3"))
		posters.add_child(UIKit.segment([["leve", "Leve"], ["3d", "Boneco 3D"], ["sem", "Sem arte"]], AppSettings.poster_art, func(k: String):
			AppSettings.poster_art = k
			AppSettings.save_settings()))
		posters.add_child(UIKit.label("Leve usa a foto ou o retrato do atleta. O boneco 3D pesa mais no celular.", "Meta", true))
		c.add_child(UIKit.card_panel(posters))
	if _on("luta"):
		c.add_child(UIKit.section_header("Luta ao vivo"))
		var fight := UIKit.card()
		fight.add_child(UIKit.label("Velocidade", "Muted"))
		var speeds: Array = []
		for i in AppSettings.FIGHT_SPEED_NAMES.size():
			speeds.append([str(i), AppSettings.FIGHT_SPEED_NAMES[i]])
		fight.add_child(UIKit.segment(speeds, str(AppSettings.fight_speed), func(k: String):
			AppSettings.fight_speed = int(k)
			AppSettings.save_settings()))
		if AppSettings.only_3d():
			fight.add_child(UIKit.label(I18n.t("Câmera de quem joga"), "Muted"))
			fight.add_child(preload("res://scripts/ui/components/view_choice.gd").segment("octagon3d", Callable()))
			fight.add_child(UIKit.label(I18n.t("A tecla V também troca a câmera durante a luta."), "Meta", true))
		else:
			fight.add_child(UIKit.label("Como assistir", "Muted"))
			var views: Array = []
			for i in AppSettings.FIGHT_VIEWS.size():
				views.append([AppSettings.FIGHT_VIEWS[i], AppSettings.FIGHT_VIEW_NAMES[i]])
			fight.add_child(UIKit.segment(views, AppSettings.fight_view, func(k: String):
				AppSettings.fight_view = k
				AppSettings.save_settings()))
			fight.add_child(UIKit.label("Você também pode trocar de vista durante a luta.", "Meta", true))
		fight.add_child(UIKit.label(I18n.t("Imagem da luta 3D"), "Muted"))
		fight.add_child(UIKit.segment([["0", I18n.t("Automática")], ["1", I18n.t("Limpa")], ["2", I18n.t("Transmissão")]], str(int(AppSettings.fight_image)), func(k: String):
			AppSettings.fight_image = int(k) as AppSettings.FightImage
			AppSettings.save_settings()))
		fight.add_child(UIKit.label(I18n.t("Atletas na tela de confronto"), "Muted"))
		fight.add_child(UIKit.segment(VersusCard.faces(), str(AppSettings.versus_face), VersusCard.pick))
		fight.add_child(UIKit.label(I18n.t("Ferimentos na transmissão"), "Muted"))
		fight.add_child(UIKit.segment([["0", I18n.t("Normal")], ["1", I18n.t("Reduzido")], ["2", I18n.t("Desligado")]], str(AppSettings.injuries), func(k: String):
			AppSettings.injuries = int(k)
			AppSettings.save_settings()))
		c.add_child(UIKit.card_panel(fight))
		_motion_settings(c)

	if _on("tela"):
		c.add_child(UIKit.section_header("Tela"))
		var screen := UIKit.card()
		# Aparência dos menus: claro, escuro ou como o celular estiver. Trocar remonta as telas.
		screen.add_child(UIKit.label("Aparência", "H3"))
		var looks: Array = [["claro", I18n.t("Claro")], ["escuro", I18n.t("Escuro")]]
		if DisplayServer.is_dark_mode_supported():
			looks.append(["auto", I18n.t("Do sistema") if pc != null else I18n.t("Do celular")])
		screen.add_child(UIKit.segment(looks, AppSettings.appearance, func(k: String):
			if k == AppSettings.appearance:
				return
			var was := AppSettings.dark_ui()
			AppSettings.appearance = k
			AppSettings.save_settings()
			if AppSettings.dark_ui() != was:
				UIManager.restyle.call_deferred()))
		if not MirrorWorld.is_mirror(world()) and (world() != null or AppSettings.world_real):
			screen.add_child(preload("res://scripts/ui/components/cover_library.gd").new())
		if not AppSettings.only_3d():
			screen.add_child(_toggle("Só texto nas lutas", AppSettings.no_rigs, func(on: bool): AppSettings.no_rigs = on))
			screen.add_child(UIKit.label("Menus ficam no retrato ou na foto. A luta corre só em texto, sem montar o palco.", "Meta", true))
		screen.add_child(_toggle("Menos animação", AppSettings.reduce_motion, func(on: bool): AppSettings.reduce_motion = on))
		screen.add_child(UIKit.label("Encurta as transições entre as telas e pula a abertura do jogo.", "Meta", true))
		screen.add_child(_toggle("Luz e câmera de cinema na luta", AppSettings.cinema, func(on: bool): AppSettings.cinema = on))
		screen.add_child(UIKit.label("Desligado, a luta fica mais leve em celulares mais simples.", "Meta", true))
		screen.add_child(_toggle("Sombras dos lutadores na lona", AppSettings.mat_shadows, func(on: bool): AppSettings.mat_shadows = on))
		screen.add_child(UIKit.label("Sombra do corpo no nível Desempenho e sombras cruzadas nos outros. Vale a partir da próxima luta.", "Meta", true))
		screen.add_child(_toggle("Painel de medição", AppSettings.perf_panel, func(on: bool):
			AppSettings.perf_panel = on
			PerfPanel.sync(self)))
		screen.add_child(UIKit.label("Mostra no alto da tela os quadros por segundo, a memória e quanto demoram a semana, o save e as telas. Toque no painel para copiar os números.", "Meta", true))
		c.add_child(UIKit.card_panel(screen))

	if _on("dados"):
		if FullCareer.enforced():
			c.add_child(UIKit.section_header("Carreira Completa"))
			c.add_child(UIKit.menu_group([UIKit.menu_row("star", "Carreira Completa", "Liberada" if FullCareer.unlocked() else "O primeiro ano de cada carreira é grátis.", UIManager.push.bind("full_career"))]))
		c.add_child(UIKit.section_header("Mods"))
		c.add_child(UIKit.menu_group([UIKit.menu_row("down", "Abrir Mods", "Baixar pacotes de nomes e imagens", UIManager.push.bind("mods"))]))
		if (world() == null and AppSettings.world_real) or (RealWorld.is_real(world()) and not MirrorWorld.is_mirror(world())):
			_real_world(c)

	if _on("dados"):
		var w := world()
		if w != null:
			_career_help(c, w)
		else:
			_saved_career(c)

	if _on("geral"):
		c.add_child(UIKit.section_header("Sobre"))
		c.add_child(UIKit.menu_group([
			UIKit.menu_row("book", "Créditos e licenças", "CagePulse MMA, versão %s" % GameManager.app_version(), func(): UIManager.push("credits")),
		]))


func _motion_settings(c: VBoxContainer) -> void:
	c.add_child(UIKit.section_header(I18n.t("Captura de movimento")))
	var card := UIKit.card()
	card.add_child(UIKit.label(I18n.t("Use um vídeo de treino autorizado no Captura.html para criar um arquivo .cpm.json. Os movimentos valem para adultos fictícios em 2D e 3D."), "Meta", true))
	if OS.has_feature("windows"):
		var html := OS.get_executable_path().get_base_dir().path_join("Captura.html")
		if FileAccess.file_exists(html):
			card.add_child(UIKit.button(I18n.t("Abrir estúdio de captura"), "GhostButton", func():
				if OS.shell_open(html) != OK:
					UIManager.toast(I18n.t("Abra Captura.html no seu navegador."), UIColors.RED)))
	card.add_child(UIKit.button(I18n.t("Importar captura"), "GhostButton", _import_motion))
	var clips := VideoMotion.library()
	if not clips.is_empty():
		card.add_child(_toggle(I18n.t("Usar movimentos importados"), VideoMotion.enabled(), func(on: bool):
			if not VideoMotion.toggle(on):
				UIManager.toast(I18n.t("Não foi possível salvar a escolha."), UIColors.RED)
				refresh.call_deferred()))
		if AppSettings.reduce_motion:
			card.add_child(UIKit.label(I18n.t("As capturas ficam pausadas com a redução de movimento."), "Meta", true))
		for key: String in VideoMotion.NAMES:
			if clips.has(key):
				var d: Dictionary = clips[key]
				card.add_child(UIKit.label("%s  ·  %.2f s  ·  %d/%d" % [I18n.t(VideoMotion.NAMES[key]), d.duration, d.measured, d.poses.size()], "Muted", true))
				card.add_child(UIKit.button(I18n.t("Remover captura"), "GhostButton", _remove_motion.bind(key)))
	c.add_child(UIKit.card_panel(card))


func _remove_motion(key: String) -> void:
	UIManager.confirm(I18n.t("Remover captura?"), I18n.t("O golpe %s voltará ao movimento original. O arquivo que você importou ficará intacto.") % I18n.t(VideoMotion.NAMES[key]), I18n.t("Remover"), func():
		if not VideoMotion.remove(key):
			UIManager.toast(I18n.t("Não foi possível remover a captura."), UIColors.RED)
		refresh())


func _import_motion() -> void:
	var title := I18n.t("Importar captura")
	var folder := OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS)
	if _native_dialog():
		var err := DisplayServer.file_dialog_show(title, folder, "", false, DisplayServer.FILE_DIALOG_MODE_OPEN_FILE,
			PackedStringArray(), func(ok: bool, paths: PackedStringArray, _filter: int):
				if ok and not paths.is_empty() and is_inside_tree():
					_check_motion.call_deferred(paths[0]))
		if err == OK:
			return
	var dialog := FileDialog.new()
	dialog.title = title
	dialog.access = FileDialog.ACCESS_FILESYSTEM
	dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	dialog.current_dir = folder
	dialog.add_filter("*.json", "CagePulse")
	dialog.file_selected.connect(_check_motion)
	dialog.visibility_changed.connect(func():
		if not dialog.visible:
			dialog.queue_free())
	add_child(dialog)
	dialog.popup_centered_ratio(0.9)


func _check_motion(path: String) -> void:
	var d := VideoMotion.read(path)
	if d.is_empty():
		UIManager.toast(I18n.t("Captura inválida. Selecione o .cpm.json salvo pelo estúdio."), UIColors.RED)
		return
	var title := I18n.t("Substituir captura?") if VideoMotion.library().has(d.technique) else I18n.t("Usar esta captura?")
	var body := "%s  ·  %.2f s\n" % [I18n.t(VideoMotion.NAMES[d.technique]), d.duration]
	body += I18n.t("%d de %d poses medidas. Contato em %.2f s.") % [d.measured, d.frames.size(), d.duration * d.contact]
	body += "\n" + I18n.t("Apenas os movimentos ficam no aparelho. A captura não altera o resultado das lutas.")
	UIManager.confirm(title, body, I18n.t("Importar"), _save_motion.bind(d))


func _save_motion(d: Dictionary) -> void:
	if not VideoMotion.install(d):
		UIManager.toast(I18n.t("Não foi possível gravar a captura."), UIColors.RED)
		return
	UIManager.toast(I18n.t("Captura importada."), UIColors.GREEN)
	refresh()


func _graphics(pc: Node, handheld: bool) -> Control:
	var card := UIKit.card()
	var manual := UIKit.vbox(12)
	var summary := UIKit.label("", "Meta", true)
	var options := [[str(Profile.AUTO), I18n.t("Automático")],
		[str(Profile.DETAIL), I18n.t("Equilibrado") if handheld else I18n.t("Qualidade")],
		[str(Profile.SPEED), I18n.t("Fluido") if handheld else I18n.t("Desempenho")],
		[str(Profile.MAXIMUM), I18n.t("Máximo")]]
	var sync := func():
		manual.visible = AppSettings.graphics_profile(handheld) == Profile.AUTO
		summary.visible = not manual.visible
		if AppSettings.graphics_profile(handheld) == Profile.MAXIMUM:
			summary.text = I18n.t("Ultra fixo. Renderização 3D de até %s com suavização 4×. Exige uma GPU potente.") % ("3840 × 2160" if handheld else "5120 × 2880")
		elif AppSettings.graphics_profile(handheld) == Profile.DETAIL:
			summary.text = I18n.t("Meta de 30 FPS para poupar bateria. Sombras e detalhes equilibrados.") if handheld else I18n.t("Meta de 60 FPS com nível de detalhe Ultra.")
		else:
			summary.text = I18n.t("Meta de 60 FPS com efeitos reduzidos e sem sombras em tempo real.") if handheld else I18n.t("Meta de 120 FPS com nível de detalhe Alto. Requer uma tela compatível.")
	card.add_child(UIKit.label(I18n.t("Perfil do celular") if handheld else I18n.t("Perfil do PC"), "H3"))
	var selector := UIKit.segment(options, str(AppSettings.graphics_profile(handheld)), func(key: String):
		if handheld:
			AppSettings.mobile_profile = int(key) as AppSettings.GraphicsProfile
		else:
			AppSettings.pc_profile = int(key) as AppSettings.GraphicsProfile
		if pc != null:
			pc.apply_frame_limit()
		else:
			Engine.max_fps = AppSettings.frame_limit(handheld)
		AppSettings.save_settings()
		sync.call())
	selector.name = "PerfilGrafico"
	for b: Node in selector.get_child(0).get_children():
		if b is Button:
			var fit := func():
				if not is_instance_valid(b) or b.size.x < 1.:
					return
				var font: Font = b.get_theme_font(&"font")
				var fs := 22
				while fs>14 and font.get_string_size(b.text,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x>b.size.x-12.:
					fs -= 1
				if b.get_theme_font_size(&"font_size")!=fs:
					b.add_theme_font_size_override(&"font_size",fs)
			b.resized.connect(fit)
	card.add_child(selector)
	card.add_child(summary)
	card.add_child(manual)
	if pc != null:
		pc.add_frame_options(manual)
	manual.add_child(UIKit.label("Qualidade da luta em 2D e 3D", "H3"))
	var quality := OptionButton.new()
	quality.custom_minimum_size.y = 68
	for value: String in ["Automática", "Desempenho", "Equilibrado", "Alto", "Ultra"]:
		quality.add_item(I18n.t(value))
	quality.select(AppSettings.fight_quality + 1)
	quality.item_selected.connect(func(index: int):
		AppSettings.fight_quality = index - 1
		AppSettings.save_settings())
	manual.add_child(quality)
	manual.add_child(UIKit.label("Vale a partir da próxima luta. Em caso de travamentos ou aquecimento, escolha Desempenho.", "Meta", true))
	card.add_child(UIKit.label(I18n.t("No Máximo e na qualidade manual, a resolução fica fixa. A taxa de quadros depende do aparelho."), "Meta", true))
	card.add_child(UIKit.button(I18n.t("Abrir o Laboratório"), "GhostButton", UIManager.push.bind("laboratorio")))
	sync.call()
	return UIKit.card_panel(card)


func _world_cover() -> Control:
	var scene := Control.new()
	scene.custom_minimum_size.y = clampf(UILayout.viewport.y * 0.32, 196, 328) if UILayout.viewport.x >= 1200 else 136
	scene.mouse_filter = Control.MOUSE_FILTER_IGNORE
	const Art := preload("res://scripts/ui/components/menu_art.gd")
	Art.photo(scene, Art.ARENA, Color(0.41,0.44,0.52), Vector2(0.5,0.36))
	var logos := UIKit.hbox(30)
	logos.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	logos.offset_left = 38
	logos.offset_right = -38
	var entries: Dictionary = RealOrgs.doc().get("orgs", {})
	for spec: Array in [["ufc","UFC"],["pfl","Professional Fighters League"],["one","ONE Championship"]]:
		var mark := TextureRect.new()
		mark.texture = RealOrgs.logo(entries.get(spec[1], {}), "branco") if AppSettings.world_real else MirrorMarks.texture(spec[0],"branco")
		mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		mark.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mark.custom_minimum_size.y = scene.custom_minimum_size.y * 0.33
		mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		logos.add_child(mark)
	scene.add_child(logos)
	return scene


func _set_lang(code: String) -> void:
	if code == I18n.lang:
		return
	AppSettings.lang = code
	AppSettings.save_settings()
	I18n.apply(code)
	# Telas guardadas têm datas e números montados no idioma antigo: o carimbo novo as remonta.
	GameManager.rev += 1
	UIManager.refresh_chrome()
	refresh.call_deferred()


## O degrau de volume mais perto do valor guardado (saves de opções antigos tinham 90).
static func _volume_step() -> int:
	return _nearest_step(AppSettings.sfx_volume)


static func _music_step() -> int:
	return _nearest_step(AppSettings.music_volume)


static func _nearest_step(value: int) -> int:
	var best := int(VOLUMES[0][0])
	for v: Array in VOLUMES:
		if absi(int(v[0]) - value) < absi(best - value):
			best = int(v[0])
	return best


## Da carreira aberta: as dicas de primeira vez das telas e a saída para o menu.
## As faixas de dica por tela estão desligadas desde a 1.2.0 (TutorialKit.force_tips): os dois
## controles que ficavam aqui não faziam mais nada e saíram.
func _career_help(c: VBoxContainer, _w: GameWorld) -> void:
	c.add_child(UIKit.section_header("Carreira"))
	c.add_child(UIKit.menu_group([
		UIKit.menu_row("archive", "Exportar carreira", "Guarda uma cópia da carreira num arquivo fora do jogo.", _export),
		UIKit.menu_row("home", "Sair para o menu", "O progresso é salvo sozinho.", func():
			SessionHook.open(world(), func(): UIManager.goto("menu"))),
	]))


## No menu: apagar a carreira salva e, se o jogo foi atualizado, voltar à cópia de antes.
func _saved_career(c: VBoxContainer) -> void:
	var rows: Array = []
	if GameManager.has_backup():
		var meta := GameManager.save_summary(GameManager.backup_path())
		var what := "%s, semana de %s" % [String(meta.get("team", "")), String(meta.get("date", ""))] if not meta.is_empty() else "Guardada quando o jogo foi atualizado"
		rows.append(UIKit.menu_row("archive", "Voltar à cópia de antes da atualização", what, func():
			UIManager.confirm("Voltar à cópia guardada?", "A carreira salva hoje será trocada pela cópia de quando o jogo foi atualizado (%s). O que foi jogado depois se perde." % what, "Voltar à cópia", func():
				if GameManager.restore_backup():
					UIManager.toast("Cópia restaurada. Use Continuar no menu.", UIColors.GREEN)
				else:
					UIManager.toast("Não foi possível restaurar a cópia.", UIColors.RED)
				refresh())))
	if GameManager.has_save():
		var meta := GameManager.save_summary()
		var what := "%s, semana de %s" % [String(meta.get("team", "")), String(meta.get("date", ""))] if not meta.is_empty() else "A carreira salva neste aparelho"
		rows.append(UIKit.menu_row("close", "Apagar a carreira salva", what, func():
			UIManager.confirm("Apagar a carreira?", "%s será apagada deste aparelho. Não dá para desfazer." % what, "Apagar", func():
				GameManager.delete_save()
				UIManager.toast("Carreira apagada.")
				refresh())))
	if GameManager.has_save():
		rows.append(UIKit.menu_row("archive", "Exportar carreira", "Guarda uma cópia da carreira num arquivo fora do jogo.", _export))
	rows.append(UIKit.menu_row("book", "Importar carreira", "Traz a carreira de um arquivo exportado para um espaço livre.", _import))
	c.add_child(UIKit.section_header("Carreira salva"))
	c.add_child(UIKit.menu_group(rows))


# --- Exportar e importar ---------------------------------------------------------------------

## Nome sugerido para o arquivo: noite-de-luta-<academia>-<data>.ndl
static func _export_name() -> String:
	var meta := GameManager.save_summary()
	var team := String(meta.get("team", "carreira")).to_lower().validate_filename().replace(" ", "-")
	var d := Time.get_date_dict_from_system()
	return "noite-de-luta-%s-%04d%02d%02d.ndl" % [team, int(d["year"]), int(d["month"]), int(d["day"])]


## Pasta usada quando o aparelho não tem seletor de arquivos nativo.
static func _fallback_dir() -> String:
	var dir := OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)
	if dir == "":
		dir = OS.get_user_data_dir()
	return dir.path_join("NoiteDeLuta")


static func _native_dialog() -> bool:
	return DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE)


func _export() -> void:
	var file := _export_name()
	if _native_dialog():
		DisplayServer.file_dialog_show(I18n.t("Exportar carreira"), _fallback_dir(), file, false, DisplayServer.FILE_DIALOG_MODE_SAVE_FILE,
			PackedStringArray(), func(ok: bool, paths: PackedStringArray, _filter: int):
				if ok and not paths.is_empty():
					_export_done(GameManager.export_to(paths[0])))
		return
	DirAccess.make_dir_recursive_absolute(_fallback_dir())
	var path := _fallback_dir().path_join(file)
	_export_done(GameManager.export_to(path), path)


func _export_done(ok: bool, where: String = "") -> void:
	if ok:
		UIManager.toast(I18n.t("Carreira exportada.") + ("" if where == "" else " " + where), UIColors.GREEN)
	else:
		UIManager.toast("Não foi possível exportar a carreira.", UIColors.RED)


func _import() -> void:
	if _native_dialog():
		# Sem filtro: no Android um filtro de extensão desconhecida deixa os arquivos apagados.
		DisplayServer.file_dialog_show(I18n.t("Importar carreira"), _fallback_dir(), "", false, DisplayServer.FILE_DIALOG_MODE_OPEN_FILE,
			PackedStringArray(), func(ok: bool, paths: PackedStringArray, _filter: int):
				if ok and not paths.is_empty():
					_import_confirm.call_deferred(paths[0]))
		return
	# Sem seletor: o arquivo exportado mais novo da pasta do jogo.
	var dir := _fallback_dir()
	var newest := ""
	for f: String in DirAccess.get_files_at(dir):
		if f.ends_with(".ndl") and (newest == "" or FileAccess.get_modified_time(dir.path_join(f)) > FileAccess.get_modified_time(dir.path_join(newest))):
			newest = f
	if newest == "":
		UIManager.toast("Nenhuma carreira exportada encontrada.", UIColors.RED)
		return
	_import_confirm(dir.path_join(newest))


func _import_confirm(path: String) -> void:
	# Com espaço livre, a importada entra nele e nada é trocado.
	var free := GameManager.free_slot()
	var body := ("A carreira do arquivo entra no espaço %d, que está livre." % free) if free > 0 else "A carreira salva neste aparelho vira a cópia de segurança e a do arquivo entra no lugar."
	UIManager.confirm("Importar esta carreira?", body, "Importar", func():
		if free > 0:
			GameManager.use_slot(free)
		var err := GameManager.import_from(path)
		if err == "":
			UIManager.toast("Carreira importada. Use Continuar no menu.", UIColors.GREEN)
		else:
			UIManager.toast(err, UIColors.RED)
		refresh())


# --- Mundo real (1.77) ------------------------------------------------------------------------

## O elenco do Mundo real: exportar para editar fora do jogo, importar o editado ou voltar ao do jogo.
func _real_world(c: VBoxContainer) -> void:
	var own := RealWorld.has_user_file()
	var what := I18n.t("%d lutadores, %s.") % [RealWorld.count(), I18n.t("arquivo importado") if own else I18n.t("o do jogo")]
	if RealWorld.is_real(world()):
		what += I18n.t(" Inclui os visuais editados nesta carreira.")
	var rows: Array = [
		UIKit.menu_row("archive", "Exportar elenco", what, _real_export),
		UIKit.menu_row("globe", "Buscar fotos online", "Nome ou elenco importado", func(): UIManager.push("photo_gallery")),
		UIKit.menu_row("book", "Importar elenco", "Vale para as próximas carreiras de mundo real.", _real_import),
	]
	if own:
		rows.append(UIKit.menu_row("close", "Voltar ao elenco do jogo", "Apaga o arquivo importado.", func():
			RealWorld.reset_file()
			WorldEditorBase.invalidate()
			GameManager.rev += 1
			UIManager.toast("Elenco do jogo de volta.")
			refresh()))
	rows.append(_photos_row())
	if RealPhotos.count() > 0 and not RealPhotoFetcher.running():
		rows.append(UIKit.menu_row("close", "Apagar as fotos", "Os retratos voltam a ser desenhados.", func():
			UIManager.confirm("Apagar as fotos?", "As fotos baixadas saem do aparelho.", "Apagar", func():
				RealPhotos.remove_all()
				UIManager.toast("Fotos apagadas.")
				refresh())))
	c.add_child(UIKit.section_header("Elenco e fotos"))
	c.add_child(UIKit.menu_group(rows))
	c.add_child(_toggle("Tirar o fundo das fotos", AppSettings.photo_cutout, func(on: bool): AppSettings.photo_cutout = on))


## Fotos de verdade (1.80): baixa no aparelho, do UFC, da PFL e da Wikipédia, e mostra o andamento.
func _photos_row() -> Control:
	var run := RealPhotoFetcher.running()
	var sub := I18n.t("%d fotos no aparelho. Busca só as que faltam.") % RealPhotos.count()
	if run:
		var f := RealPhotoFetcher.current
		sub = I18n.t("Baixando: %d de %d. Toque para parar.") % [f.done, f.total]
	var row := UIKit.menu_row("down", "Parar as fotos" if run else "Baixar fotos", sub, func():
		if RealPhotoFetcher.running():
			RealPhotoFetcher.current.cancel()
			UIManager.toast("Parando depois das fotos que já estão a caminho.")
			return
		var f := RealPhotoFetcher.start(get_tree())
		if f.total == 0:
			UIManager.toast("Todas as fotos já estão no aparelho.", UIColors.GREEN)
			return
		PhotoProgress.open(f)
		_watch_photos(f)
		refresh())
	if run:
		_watch_photos(RealPhotoFetcher.current)
	var labels := row.find_children("*", "Label", true, false)
	_photo_label = labels[labels.size() - 1] if labels.size() > 1 else null
	return row


var _photo_label: Label = null


func _watch_photos(f: RealPhotoFetcher) -> void:
	if not f.progress.is_connected(_on_photo_progress):
		f.progress.connect(_on_photo_progress)
		f.finished.connect(_on_photos_done)


func _on_photo_progress(done: int, total: int, _ok: int) -> void:
	if is_instance_valid(_photo_label):
		_photo_label.text = I18n.t("Baixando: %d de %d. Toque para parar.") % [done, total]


func _on_photos_done(ok: int, total: int, missing: Array) -> void:
	var msg := I18n.t("Fotos: %d de %d.") % [ok, total]
	if not missing.is_empty():
		msg += " " + I18n.t("Sem foto: %s.") % ", ".join(missing.slice(0, 6)) + ("…" if missing.size() > 6 else "")
	UIManager.toast(msg, UIColors.GREEN if ok > 0 else UIColors.RED)
	if is_inside_tree():
		refresh.call_deferred()


func _real_export() -> void:
	var file := "noite-de-luta-mundo-real.json"
	if _native_dialog():
		DisplayServer.file_dialog_show(I18n.t("Exportar elenco"), _fallback_dir(), file, false, DisplayServer.FILE_DIALOG_MODE_SAVE_FILE,
			PackedStringArray(), func(ok: bool, paths: PackedStringArray, _filter: int):
				if ok and not paths.is_empty():
					_real_export_done(RealWorld.export_file(paths[0], world())))
		return
	DirAccess.make_dir_recursive_absolute(_fallback_dir())
	var path := _fallback_dir().path_join(file)
	_real_export_done(RealWorld.export_file(path, world()), path)


func _real_export_done(ok: bool, where: String = "") -> void:
	if ok:
		UIManager.toast(I18n.t("Elenco exportado.") + ("" if where == "" else " " + where), UIColors.GREEN)
	else:
		UIManager.toast("Não foi possível exportar o elenco.", UIColors.RED)


func _real_import() -> void:
	if _native_dialog():
		DisplayServer.file_dialog_show(I18n.t("Importar elenco"), _fallback_dir(), "", false, DisplayServer.FILE_DIALOG_MODE_OPEN_FILE,
			PackedStringArray(), func(ok: bool, paths: PackedStringArray, _filter: int):
				if ok and not paths.is_empty():
					_real_import_done.call_deferred(paths[0]))
		return
	var path := _fallback_dir().path_join("noite-de-luta-mundo-real.json")
	if not FileAccess.file_exists(path):
		UIManager.toast("Nenhum elenco encontrado na pasta do jogo.", UIColors.RED)
		return
	_real_import_done(path)


func _real_import_done(path: String) -> void:
	var err := RealWorld.import_file(path)
	if err == "":
		WorldEditorBase.invalidate()
		GameManager.rev += 1
		UIManager.toast(I18n.t("Elenco importado: %d lutadores.") % RealWorld.count(), UIColors.GREEN)
	else:
		UIManager.toast(err, UIColors.RED)
	refresh()


func _toggle(text: String, on: bool, cb: Callable) -> Control:
	var b := CheckButton.new()
	b.text = text
	b.button_pressed = on
	b.custom_minimum_size.y = UITokens.H_BUTTON
	b.toggled.connect(func(v: bool):
		cb.call(v)
		AppSettings.save_settings())
	return b
