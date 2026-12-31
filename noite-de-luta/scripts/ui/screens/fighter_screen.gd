extends BaseScreen
const StudioPose := preload("res://scripts/ui/components/studio_pose.gd")
const WeeklyReviewKit := preload("res://scripts/ui/components/weekly_review_kit.gd")
const Evidence := preload("res://scripts/generation/mma_evidence.gd")
const ArchiveRoutes := preload("res://scripts/ui/components/archive_routes.gd")
const Archive := preload("res://scripts/systems/fight_archive.gd")
## Perfil do lutador: retrato sob a luz do octógono, ficha (atributos em três blocos e físico),
## carreira e, se for da equipe, treino e contrato. Daqui sai o desafio e a contratação.

const AttributeSheet := preload("res://scripts/ui/components/fighter_attribute_sheet.gd")
const Raster := preload("res://scripts/ui/components/cage_raster_backdrop.gd")
const RatingsArt := preload("res://scripts/ui/components/attribute_art.gd")
const AthleteBook := preload("res://scripts/systems/athlete_book.gd")
const PhotoCrop := preload("res://scripts/ui/components/photo_crop.gd")
const MarketKit := preload("res://scripts/ui/components/athlete_market_kit.gd")
const AthleteRoutes := preload("res://scripts/ui/components/athlete_routes_kit.gd")
const RealCatalog := preload("res://scripts/systems/real_catalog.gd")
const ReignArt := preload("res://scripts/ui/title_art_kit.gd")
const ReadKit := preload("res://scripts/ui/components/athlete_read_kit.gd")
const TriviaKit := preload("res://scripts/ui/components/trivia_kit.gd")
var _tab := "ficha"
var _f: Fighter
## A lista do que pesa na moral está aberta.
var _moral_open := false
var _attrs_open := false
var _skill_group := 0
## A história de vida inteira (fechada mostra só as duas primeiras frases).
var _story_open := false
## Os pontos fortes e fracos: abertos por inteiro, e a leitura contra um adversário.
var _read_open := false
var _read_rival := false
var _trivia_open := false


func setup(p: Dictionary) -> void:
	super.setup(p)
	_tab = String(p.get("tab", "ficha"))


func refresh() -> void:
	var w := world()
	_f = w.fighter(int(params["id"]))
	var f := _f
	# O cartaz logo abaixo traz o nome inteiro; na barra, o que cabe em letra grande.
	screen_title = f.short_name()
	screen_subtitle = Matchmaker.division_short(f.division) + " · " + w.rank_text(f)
	UIManager.refresh_chrome()
	var c := reset()
	c.add_child(_header(w, f))
	var tabs := [["ficha", "Ficha"], ["tecnicas", I18n.t("Técnicas")], ["carreira", "Carreira"]]
	var mine := w.is_user_fighter(f)
	if mine:
		tabs.append(["treino", "Treino"])
		tabs.append(["contrato", "Contrato"])
	if _tab not in tabs.map(func(it: Array) -> String: return it[0]):
		_tab = "ficha"
	sections(tabs, _tab, func(k: String):
		_tab = k
		refresh())
	match _tab:
		"ficha":
			_ficha(w, f, c)
		"tecnicas":
			c.add_child(_skills(w, f))
			c.add_child(FightKit.attr_card(f, null, content_width()))
			columnize(c, 2, 2)
		"carreira":
			_carreira(w, f, c)
		"treino":
			_treino(w, f, c)
		"contrato":
			_contrato(w, f, c)
	_actions(w, f)
	TutorialKit.tip(self, "fighter")


func _open_attributes(w: GameWorld, f: Fighter) -> void:
	if UIManager.has_modal():
		return
	var sheet := AttributeSheet.new()
	if not sheet.setup(self, w, f):
		sheet.free()
		UIManager.toast(I18n.t("A carreira mudou. Abra a ficha novamente."))
		return
	UIManager.show_modal(sheet, true)


func _open_career_editor(w: GameWorld, id: int) -> void:
	if GameManager.turning:
		UIManager.toast(I18n.t("Aguarde o fim da semana."))
		return
	if world() != w or w.fighter(id) == null:
		UIManager.toast(I18n.t("Ficha indisponível."))
		return
	# Empilha o editor de carreira existente; Voltar mantém a aba e a posição da ficha.
	UIManager.push("career_editor", {"fighter": id})


func _belts(w: GameWorld, f: Fighter, data: Container) -> void:
	# Contar separadamente os reinados lineares, interinos e as defesas.
	var divs := w.title_history.keys()
	for div: String in w.champions:
		if not divs.has(div) and int(w.champions[div]) == f.id:
			divs.append(div)
	for div: String in divs:
		var count := 0
		var temporary := 0
		for h: Dictionary in w.title_history.get(div,[]):
			if int(h.get("id",-1)) != f.id:
				continue
			if String(h.get("how","")).begins_with("interino,"):
				temporary += 1
			else:
				count += 1
		var current := int(w.champions.get(div,-1)) == f.id
		if current:
			count = maxi(1,count)
		if count + temporary == 0:
			continue
		var status := "Campeã" if f.is_female() else "Campeão"
		if not current:
			status = "Ex-campeã" if f.is_female() else "Ex-campeão"
		if count == 0:
			status = "Interino" if int(w.interim.get(div,-1)) == f.id else "Ex-interino"
		var desc := Fmt.plural(count,"reinado","reinados") if count else ""
		if temporary > 0:
			desc += (" · " if count else "") + Fmt.plural(temporary,"interino","interinos")
		if current and div == f.division:
			desc += " · " + Fmt.plural(f.title_defenses,"defesa","defesas")
		var periods := PackedStringArray()
		for reign: Dictionary in History.reigns(w, div):
			if int(reign.id) != f.id:
				continue
			var duration := History.reign_duration(w, reign)
			if duration.is_empty():
				continue
			var prefix := "Interino" if reign.interim else GameWorld.week_short(int(reign.start))
			if int(reign.end) == History.END_NOW:
				prefix = "Atual" if not reign.interim else "Interino atual"
			periods.insert(0, prefix + " · " + duration)
		if not periods.is_empty():
			desc += "\n" + "\n".join(periods)
		var badge := ReignArt.band("current" if current else "past", status + " · " + Matchmaker.division_short(div),desc + "  ›",true,true)
		data.add_child(UIKit.tap_row(badge,UIManager.push.bind("history",{"tab":"campeoes","div":div})))


func _header(w: GameWorld, f: Fighter) -> Control:
	var root := UIKit.vbox(UITokens.S2)
	root.name = "AthleteProfileHeader"
	root.add_child(_profile_hero(w, f))
	_profile_buttons(w, f, root)
	return root


## Os números de agora: médias, cinturões, forma, situação e última luta. Abre a Ficha.
func _data_card(w: GameWorld, f: Fighter) -> Control:
	var data := UIKit.card("Card", UITokens.S2)
	# A arte termina no retrato. Dados e ações seguem a aparência do resto da ficha.
	var panel := UIKit.card_panel(data)
	panel.name = "AthleteProfileData"
	var paper := StyleBoxFlat.new()
	paper.bg_color = UIColors.SURFACE
	paper.border_color = UIColors.LINE
	paper.border_width_bottom = 1
	paper.content_margin_left = 14
	paper.content_margin_right = 14
	paper.content_margin_top = 14
	paper.content_margin_bottom = 14
	panel.add_theme_stylebox_override(&"panel", paper)
	for award: Dictionary in w.hall:
		if int(award.get("id",-1)) == f.id:
			var honor := UIKit.menu_row("trophy", "Hall da Fama · %d" % int(award.year),
				String(award.get("text","")), UIManager.push.bind("legacy", {"tab":"hall"}))
			honor.name = "HallOfFame"
			data.add_child(honor)
			break
	data.add_child(_ratings(f))
	# 4.22: os pontos fortes e fracos de todo atleta, na primeira tela da ficha.
	data.add_child(UIKit.separator())
	_reading(w, f, data)
	_belts(w,f,data)
	if f.is_pro() and int(f.record["w"]) > 0:
		data.add_child(AthleteKit.counters(w, f))
	var form := _form(w, f)
	if form != null:
		data.add_child(form)
	if f.is_pro():
		var numbers := UIKit.menu_row("chart", "Fighter Stats", "", UIManager.push.bind("fighter_stats", {"id": f.id}))
		numbers.name = "FighterStatsLink"
		data.add_child(numbers)
	preload("res://scripts/ui/components/spotlight.gd").profile(w,f,data)
	var st := FightKit.status_text(w, f)
	data.add_child(UIKit.colored(String(st[0]), st[1], "Small", true))
	var past := f.history if not f.history.is_empty() else PastFights.of(w, f)
	if not past.is_empty():
		data.add_child(UIKit.separator())
		data.add_child(UIKit.section_header(I18n.t("Última luta"), I18n.t("Histórico completo"), _open_history))
		data.add_child(_fight_row(w, past.back()))
	if AthleteRoutes.LegendSheet.Return.candidate(w, f):
		data.add_child(UIKit.separator())
		data.add_child(AthleteRoutes.LegendSheet.invitation(w, f, refresh))
	return panel


## Os pontos fortes e fracos: no geral ou contra o adversário que interessa agora.
func _reading(w: GameWorld, f: Fighter, box: VBoxContainer) -> void:
	var rival := AthleteRead.rival(w, f)
	if rival.is_empty():
		_read_rival = false
	else:
		var foe: Fighter = rival.f
		box.add_child(UIKit.segment([["geral", I18n.t("Geral")], ["rival", I18n.t("Contra %s") % foe.short_name()]], "rival" if _read_rival else "geral", func(k: String):
			_read_rival = k == "rival"
			refresh()))
	if _read_rival:
		var foe: Fighter = rival.f
		box.add_child(FightKit.fighter_row(w, foe, UIManager.push.bind("fighter", {"id": foe.id}), String(rival.why)))
		box.add_child(ReadKit.against(w, f, foe, rival.get("bout")))
		return
	var read := AthleteRead.full(w, f)
	box.add_child(ReadKit.areas(read) if _read_open else ReadKit.columns(read))
	if read.pros.size() > AthleteRead.SHOW or read.cons.size() > AthleteRead.SHOW:
		var more := UIKit.button("Menos" if _read_open else "Ver todos", "TextButton", func():
			_read_open = not _read_open
			refresh())
		more.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		box.add_child(more)


## Com o celular deitado o cartaz encolhe para as abas aparecerem sem rolar.
func _hero_height() -> float:
	return 246.0 if UILayout.is_short() else clampf(content_width() * 0.74, 280.0, 350.0)


func _profile_hero(w: GameWorld, f: Fighter) -> Control:
	var stage := Control.new()
	stage.name = "AthleteHero"
	stage.custom_minimum_size.y = _hero_height()
	stage.clip_contents = true
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var champ := not f.retired and int(w.champions.get(f.division, -1)) == f.id
	stage.set_meta(&"champion_art", champ)
	var solid := ColorRect.new()
	solid.color = Color("#121316")
	solid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(solid)
	solid.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var scene := ArenaArt.profile(w, f)
	var background := Control.new()
	background.name = "AthleteHeroRaster"
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ArenaArt.mount(background, scene)
	ArenaArt.shade(background, 0.48, 0.02)
	var legend := LegendArt.Status.of(w, f)
	stage.set_meta(&"legend_art", legend)
	if legend:
		var glory := LegendArt.make(LegendArt.Kind.SCENE, LegendArt.Status.word())
		background.add_child(glory)
		glory.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var edge := Color("#EFC67A") if legend or scene == ArenaArt.Scene.BELT else (Color("#3F96F3") if scene == ArenaArt.Scene.BLUE else Color("#E31D32"))
	ArenaArt.rail(background, edge, edge.darkened(0.47))
	var portrait_size := clampi(roundi(content_width() * 0.53), 180, mini(410, roundi(_hero_height() * 1.17)))
	# A ficha usa o mesmo busto recortado das listas. Os corpos de meio
	# quadro e o ensaio com o cinturão ficam no seletor de poses.
	var cut := FightKit.cutout(w, f, portrait_size)
	cut.bust = true
	cut.belt = champ
	cut.set_profile_belt()
	cut.name = "AthleteHeroPortrait"
	cut.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(cut)
	cut.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	# A imagem salva já tem recorte próprio. Para o avatar, abrir a área
	# do busto nos dois lados preserva o eixo do nariz no cartaz.
	var saved := AppSettings.portrait_style != "2d" and RealPhotos.has_photo(f, w)
	var inset := 0.0 if saved else portrait_size * 0.064
	cut.offset_left = -portrait_size - inset
	cut.offset_top = -minf(portrait_size * (1.28 if saved else 1.128), stage.custom_minimum_size.y - 4.0)
	cut.offset_right = inset
	cut.offset_bottom = 0

	# Scrim só sob a coluna de leitura; substitui o antigo contorno nos glifos.
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.35, 0.57, 0.76, 1.0])
	g.colors = PackedColorArray([Color(0.02,0.024,0.035,0.64), Color(0.02,0.024,0.035,0.49),
		Color(0.02,0.024,0.035,0.26), Color(0.02,0.024,0.035,0.0), Color(0.02,0.024,0.035,0.0)])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill_to = Vector2(1,0)
	var scrim := TextureRect.new()
	scrim.texture = tex
	scrim.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(scrim)
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# A sombra cobre o fim do busto e da placa com a mesma transição.
	var foot := TextureRect.new()
	var shade := GradientTexture2D.new()
	shade.gradient = Gradient.new()
	shade.gradient.colors = PackedColorArray([Color(0,0,0,0), Color(0,0,0,0.92)])
	shade.fill_to = Vector2.DOWN
	foot.texture = shade
	foot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(foot)
	foot.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	foot.anchor_top = 0.82

	if legend:
		var inducted := LegendArt.Status.hall_year(w, f)
		var plate := LegendArt.make(LegendArt.Kind.PLATE, LegendArt.Status.word(), I18n.t("Hall da Fama") + " · %d" % inducted if inducted > 0 else "")
		stage.add_child(plate)
		plate.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
		plate.offset_left = -plate.custom_minimum_size.x - 14
		plate.offset_top = -plate.custom_minimum_size.y - 12
		plate.offset_right = -14
		plate.offset_bottom = -12

	var v := UIKit.vbox(3)
	v.name = "AthleteHeroCopy"
	v.anchor_right = 0.62
	v.offset_left = 16
	v.offset_right = -4
	v.offset_top = 13
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tag := _poster_text((I18n.t("Aposentada" if f.is_female() else "Aposentado") if f.retired else w.rank_text(f)) + " · " + Matchmaker.division_short(f.division), "Small",
		ChampBelt.GOLD if champ else Color("#eee8e4"))
	v.add_child(tag)
	var pfp := Rankings.p4p_rank(w, f) if f.is_pro() and not f.retired else 0
	if Bmf.holder(w) == f:
		v.add_child(_poster_text("Cinturão BMF", "Small", ChampBelt.GOLD))
	if pfp > 0:
		v.add_child(_poster_text("#%d peso por peso" % pfp, "Small", Color("#e2d8d3")))
	if f.nickname != "":
		var nick := _poster_text("“%s”" % f.nickname, "Small", Color("#eee2dc"))
		nick.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		v.add_child(nick)
	v.add_child(UIKit.gap(6))
	var f1 := f.last if f.family_first else f.first
	var f2 := f.first if f.family_first else f.last
	if f2.strip_edges().is_empty():
		f2 = f1
		f1 = ""
	var given := _poster_name(f1, "AthleteHeroGiven", 19)
	var title := _poster_name(f2, "AthleteHeroName", 30)
	given.visible = not f1.strip_edges().is_empty()
	v.add_child(given)
	v.add_child(title)
	v.add_child(UIKit.gap(6))
	v.add_child(_poster_text(f.record_text() if f.is_pro() else FightKit.record_detail(f), "H3"))
	var nat := UIKit.hbox(6)
	nat.add_child(UIKit.flag(f.nation, 23))
	var home := _poster_text(I18n.t("%s  ·  %d anos") % [f.nation, w.age_of(f)], "Small")
	home.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nat.add_child(home)
	v.add_child(nat)
	var team := w.team(f.team_id)
	var where := _poster_text(team.name if team != null else I18n.t("Sem equipe"), "Small", Color("#ddd5d2"))
	where.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	if team == null:
		v.add_child(where)
	else:
		where.free()
		var jump := UIKit.button(team.name + "  ›", "TextButton", UIManager.push.bind("academias", {"gym":team.name}))
		jump.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		jump.alignment = HORIZONTAL_ALIGNMENT_LEFT
		jump.accessibility_name = team.name
		jump.clip_text = true
		jump.custom_minimum_size.y = 48
		jump.add_theme_color_override("font_color", Color.WHITE)
		jump.add_theme_font_size_override("font_size", 21)
		v.add_child(jump)
	stage.add_child(v)
	var resize_title := func():
		if not is_instance_valid(v):
			return
		var wide := maxi(100, floori(v.size.x) - 1)
		if is_instance_valid(given):
			_fit_headline(given, wide, clampi(roundi(stage.size.x * 0.071), 19, 32), 16)
		_fit_headline(title, wide, clampi(roundi(stage.size.x * 0.113), 29, 56), 23)
		stage.custom_minimum_size.y = maxf(_hero_height(),
			v.get_combined_minimum_size().y + 27.0)
	v.resized.connect(resize_title)
	v.minimum_size_changed.connect(resize_title)
	stage.resized.connect(resize_title)
	resize_title.call_deferred()
	return stage


static func _poster_text(value: String, style: String, tint: Color = Color.WHITE) -> Label:
	var label := UIKit.label(value, style, true)
	label.add_theme_color_override(&"font_color", tint)
	label.add_theme_constant_override(&"outline_size", 0)
	label.add_theme_color_override(&"font_shadow_color", Color.TRANSPARENT)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


static func _poster_name(value: String, id: String, size_px: int) -> Label:
	var label := _poster_text(value.to_upper(), "H2")
	label.name = id
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.add_theme_font_override(&"font", Raster.headline())
	label.add_theme_font_size_override(&"font_size", size_px)
	label.add_theme_constant_override(&"line_spacing", -2)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


static func _fit_headline(label: Label, width: int, desired: int, minimum: int) -> void:
	var font := label.get_theme_font(&"font")
	var biggest := 0.0
	for word: String in label.text.split(" ", false):
		biggest = maxf(biggest, font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, desired).x)
	var px := maxi(minimum, floori(float(desired) * float(width) / biggest)) if biggest > width else desired
	if label.get_theme_font_size(&"font_size") != px:
		label.add_theme_font_size_override(&"font_size", px)


## Uma linha só debaixo do cartaz: editar (tudo num lugar), acompanhar e as poses.
func _profile_buttons(w: GameWorld, f: Fighter, card: VBoxContainer) -> void:
	var actions := UIKit.hbox(UITokens.S1)
	actions.name = "AthleteProfileActions"
	var following := w.is_followed(f)
	var follow := UIKit.button("Seguindo" if following else "Seguir", "GhostButton", func():
		w.toggle_follow(f)
		GameManager.save_now()
		UIManager.toast(("Você segue %s." if w.is_followed(f) else "Você deixou de acompanhar %s.") % f.short_name())
		refresh(), "star")
	if following:
		follow.add_theme_color_override(&"icon_normal_color", UIColors.ORANGE)
	var edit := UIKit.button("Editar", "InkButton", _edit_menu.bind(w, f), "gear")
	edit.name = "EditAthlete"
	edit.tooltip_text = I18n.t("Perfil, estilo, atributos e aparência nesta carreira")
	var buttons: Array[Button] = [edit, follow]
	if not RealPhotos.needs_silhouette(f, w):
		var champ := not f.retired and int(w.champions.get(f.division, -1)) == f.id
		var mode := StudioPose.BELT if champ else StudioPose.HALF
		var poses := UIKit.button(I18n.t("3 poses"), "GhostButton", StudioPose.open.bind(w, f, mode), "swap")
		poses.name = "StudioPoses"
		buttons.append(poses)
	for button: Button in buttons:
		button.add_theme_font_size_override(&"font_size", 20)
		button.custom_minimum_size.y = UIKit.segment_height()
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.accessibility_name = I18n.t(button.text)
		actions.add_child(button)
	card.add_child(actions)


## Tudo o que se edita no atleta, numa folha: a ficha, os atributos, o visual e a foto.
func _edit_menu(w: GameWorld, f: Fighter) -> void:
	if UIManager.has_modal():
		return
	var go := func(then: Callable):
		UIManager.close_modal()
		then.call()
	var rows: Array = [
		UIKit.menu_row("user", "Editar atleta", "Nome, categoria, estilo e carreira", go.bind(_open_career_editor.bind(w, f.id)))]
	if AttributeSheet.available(w, f):
		rows.append(UIKit.menu_row("tactics", "Editar atributos", "Golpes, chão e físico", go.bind(_open_attributes.bind(w, f))))
	rows.append(UIKit.menu_row("palette", "Visual", "Rosto, cabelo, corpo e tatuagens", go.bind(func(): UIManager.push("look", {"id": f.id}))))
	rows.append(UIKit.menu_row("camera", "Foto", "Baixar, escolher na galeria ou voltar ao desenho", go.bind(_photo_menu.bind(f))))
	if RealPhotos.has_photo(f, w):
		rows.append(UIKit.menu_row("tela_cheia", "Recortar", "Enquadrar a foto no retrato", go.bind(_adjust_crop.bind(f))))
	var v := UIKit.vbox(UITokens.S1)
	v.add_child(UIKit.section_header(f.display_name()))
	v.add_child(UIKit.menu_group(rows))
	UIManager.show_modal(v, true)


# Médias reais: ícone de referência sem substituir texto ou número.
const RATING_NAMES := ["Em pé", "Agarrada", "Físico"]


func _ratings(f: Fighter) -> Control:
	var row := UIKit.hbox(UITokens.S3)
	row.name = "AthleteLiveRatings"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lvl := f.level()
	var ovr := UIKit.vbox(0)
	ovr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ovr.custom_minimum_size.x = 70
	ovr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var big := UIKit.label(str(lvl), "Big")
	big.add_theme_font_override(&"font", Fonts.ui(700, 75))
	big.add_theme_font_size_override(&"font_size", 68)
	big.add_theme_color_override(&"font_color", UIColors.TEXT)
	big.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	big.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ovr.add_child(big)
	var cap := UIKit.label("Geral", "Caps")
	cap.uppercase = true
	cap.add_theme_color_override(&"font_color", UIColors.MUTED)
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ovr.add_child(cap)
	row.add_child(ovr)
	var rule := ColorRect.new()
	rule.color = UIColors.LINE
	rule.custom_minimum_size = Vector2(1, 0)
	rule.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(rule)
	var bars := UIKit.vbox(8)
	bars.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bars.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in Fighter.GROUPS.size():
		var val := f.avg((Fighter.GROUPS[i] as Array)[1])
		var line := UIKit.hbox(8)
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var symbol := RatingsArt.icon(["maos", "queda", "cardio"][i], 24)
		if symbol != null:
			symbol.name = "ProfileRatingGlyph_%d" % i
			line.add_child(symbol)
		var nm := UIKit.label(RATING_NAMES[i], "Caps", true)
		nm.uppercase = true
		nm.add_theme_color_override(&"font_color", UIColors.MUTED)
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.add_child(nm)
		var num := UIKit.label(str(roundi(val)), "H3")
		num.add_theme_font_override(&"font", DataTable.tabular_font())
		num.add_theme_color_override(&"font_color", UIColors.TEXT)
		num.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.add_child(num)
		bars.add_child(line)
		bars.add_child(_rating_bar(val))
	row.add_child(bars)
	return row


## Barra lisa de 0 a 100: trilho cinza e o preenchimento branco.
static func _rating_bar(v: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, 4)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var frac := clampf(v / 100.0, 0.0, 1.0)
	var track := UIColors.LINE
	var fill := UIColors.TEXT
	c.draw.connect(func():
		c.draw_rect(Rect2(Vector2.ZERO, c.size), track)
		c.draw_rect(Rect2(0, 0, c.size.x * frac, c.size.y), fill))
	return c


## As últimas cinco lutas em quadradinhos (V verde, D vermelho, E cinza), da mais nova à esquerda.
func _form(w: GameWorld, f: Fighter) -> Control:
	var res := AthleteKit.recent_results(w, f)
	if res.is_empty():
		return null
	var row := UIKit.hbox(6)
	var cap := UIKit.label("Forma", "Caps")
	cap.uppercase = true
	cap.add_theme_color_override(&"font_color", UIColors.MUTED)
	cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cap.custom_minimum_size.x = 74
	row.add_child(cap)
	for r in res:
		row.add_child(AthleteKit.result_square(r, 34))
	return row


## Foto de verdade do lutador do Mundo real (1.80): do site do UFC, da galeria ou o desenho de volta.
func _use_drawing(f: Fighter, drawing: bool) -> void:
	if drawing:
		f.look["drawn_portrait"] = 1
	else:
		f.look.erase("drawn_portrait")
	GameManager.save_now()
	if is_inside_tree():
		refresh()


func _photo_menu(f: Fighter) -> void:
	var has := RealPhotos.has_photo(f, world())
	var caption := I18n.t("Atualizar foto") if has else I18n.t("Baixar foto")
	var opts: Array = [
		{"text": caption, "style": "PrimaryButton", "cb": func(): Portrait.request_photos(get_tree(), f)},
		{"text": "Buscar fotos online", "style": "GhostButton", "cb": func(): UIManager.push("photo_gallery", {"id": f.id})},
		{"text": "Escolher na galeria", "style": "GhostButton", "cb": func(): _photo_pick(f)},
		{"text": I18n.t("Ajustar desenho por foto"), "style": "GhostButton", "cb": func():
			UIManager.push("look", {"id": f.id, "reference": true})},
	]
	if not RealPhotos.eligible(f, world()):
		opts = opts.slice(2)
	if not Edition.store:
		opts.push_front({"text":"Retrato com Gemini", "style":"GhostButton", "cb":preload("res://scripts/ui/components/portrait_export.gd").menu.bind(world(), f)})
	if has:
		opts.append({"text": I18n.t("Ajustar recorte"), "style": "GhostButton", "cb": func(): _adjust_crop(f)})
		var drawn := int(f.look.get("drawn_portrait", 0)) == 1
		opts.append({"text": "Usar foto salva" if drawn else "Usar retrato desenhado", "style": "GhostButton", "cb": func():
			_use_drawing(f, not drawn)})
		opts.append({"text": "Apagar foto do aparelho", "style": "GhostButton", "cb": func():
			RealPhotos.remove(f)
			_use_drawing(f, false)})
	opts.append({"text": "Cancelar", "style": "GhostButton"})
	UIManager.dialog(I18n.t("Foto de %s") % f.short_name(), "", opts)


func _photo_pick(f: Fighter) -> void:
	if DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE):
		var err := DisplayServer.file_dialog_show(I18n.t("Foto de %s") % f.short_name(), "", "", false, DisplayServer.FILE_DIALOG_MODE_OPEN_FILE,
			PackedStringArray(), func(ok: bool, paths: PackedStringArray, _filter: int):
				if ok and not paths.is_empty() and is_inside_tree():
					_photo_done.call_deferred(f, paths[0]))
		if err == OK:
			return
	var picker := FileDialog.new()
	picker.access = FileDialog.ACCESS_FILESYSTEM
	picker.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	picker.filters = PackedStringArray(["*.png,*.jpg,*.jpeg,*.webp ; Fotos"])
	picker.file_selected.connect(func(path: String): _photo_done(f, path))
	picker.visibility_changed.connect(func():
		if not picker.visible:
			picker.queue_free())
	add_child(picker)
	picker.popup_centered_ratio(0.9)


func _saved_image(f: Fighter) -> Image:
	var path := RealPhotos.path_of(f)
	if not FileAccess.file_exists(path):
		return null
	return RealPhotos.image_from_buffer(FileAccess.get_file_as_bytes(path))


func _adjust_crop(f: Fighter) -> void:
	var img := _saved_image(f)
	if img == null:
		UIManager.toast(I18n.t("Não há foto salva para recortar."), UIColors.RED)
		return
	PhotoCrop.present(img, I18n.t("Recortar retrato de %s") % f.short_name(), func(frame: Rect2i):
		var err := RealPhotos.save_portrait(world(), f, img, frame)
		if err != "":
			UIManager.toast(err, UIColors.RED)
			return
		UIManager.close_modal()
		_use_drawing(f, false)
	, func():
		RealPhotos._mark_manual(RealPhotos.path_of(f), false)
		var fresh := _saved_image(f)
		if fresh != null:
			var fit := RealPhotos.normalize_square(fresh)
			RealPhotos.save_portrait(world(), f, fit, Rect2i())
		UIManager.close_modal()
		_use_drawing(f, false))


func _photo_done(f: Fighter, path: String) -> void:
	if not is_inside_tree():
		return
	var img := RealPhotos.gallery_image(path)
	if img == null:
		UIManager.toast(I18n.t("Escolha uma imagem JPG, PNG ou WebP."), UIColors.RED)
		return
	PhotoCrop.present(img, I18n.t("Foto de %s") % f.short_name(), func(frame: Rect2i):
		var err := RealPhotos.save_portrait(world(), f, img, frame)
		if err != "":
			UIManager.toast(err, UIColors.RED)
			return
		UIManager.close_modal()
		_use_drawing(f, false))


func _ficha(w: GameWorld, f: Fighter, c: VBoxContainer) -> void:
	var data := _data_card(w, f)
	var wide := UILayout.columns_for(content_width(), 2) > 1
	# Em duas colunas a leitura do atleta também abre a ficha (4.22): antes ficava embaixo dos avisos.
	var start := c.get_child_count()
	c.add_child(data)
	# 1.75: a ficha na ordem em que se procura, sem repetir nada. Primeiro como ele luta (os três
	# blocos de atributos e o estilo no mesmo cartão: o estilo aparecia em três lugares, um deles no
	# pé da página) e o atleta (o corpo e os dados do site numa grade). Depois como ele está agora
	# (saúde, moral, plano, potencial, rivais e cinturão) e, por último, quem ele é (história,
	# noite de luta com as marcas dele, reputação, redes e dinheiro).
	if not AthleteRoutes.LegendSheet.Return.candidate(w, f):
		c.add_child(AthleteRoutes.card(w,f,refresh))
	var priorities := WeeklyReviewKit.profile(w, f)
	if priorities != null:
		c.add_child(priorities)
	if not wide:
		start = c.get_child_count()
	var cards: Array = [MarketKit.card(w, f, false, false), _fight_card(f), _athlete_card(w, f)]
	var facts := TriviaKit.card(w, f, _trivia_open, func():
		_trivia_open = not _trivia_open
		refresh())
	if facts != null:
		cards.insert(2, facts)
	if WeightPlan.can_talk(w, f):
		cards.insert(1, UIKit.button("Conversar sobre categoria e título", "GhostButton", _talk_weight.bind(w, f), "users"))
	if w.is_president() and w.plays_ufc() and Promotions.expanded(w) and not f.retired and Promotions.on_roster(w,f):
		cards.push_front(UIKit.menu_row("users", I18n.t("Contrato com o UFC"), I18n.t("Ver situação e decisões"), UIManager.push.bind("talentos", {"id":f.id})))
	var moment := CareerMoment.card(w, f, refresh)
	if moment != null:
		cards.insert(1, moment)
	if not f.retired:
		var comeback := DivisionDesk.return_card(w, f)
		if comeback != null:
			cards.push_front(comeback)
		var hc := CareerKit.health_card(w, f)
		if hc != null:
			cards.append(hc)
		cards.append(_moral_card(w, f))
		if w.is_user_fighter(f):
			cards.append(_plan_card(w, f))
		cards.append(_potential_card(w, f))
		var road := _ufc_road_card(w, f)
		if road != null:
			cards.append(road)
		var rv := _rivals_card(w, f)
		if rv != null:
			cards.append(rv)
		var pc := CareerKit.promo_card(w, f)
		if pc != null:
			cards.append(pc)
	cards.append(_story_card(w, f))
	cards.append(_night_card(f))
	cards.append(CareerKit.repute_card(w, f))
	var sm := CareerKit.social_money_card(w, f)
	if sm != null:
		cards.append(sm)
	for x: Control in cards:
		c.add_child(x)
	columnize(c, start, 2)


## 3.31: quem está fora do UFC vê o degrau em que está e o que falta para o contrato (UfcPath).
func _ufc_road_card(w: GameWorld, f: Fighter) -> Control:
	if not Promotions.ready(w) or not f.is_pro() or Promotions.on_roster(w, f) or Rival.signed(f) or Leagues.signed(f) or not Promotions.has_division(w, f.division):
		return null
	var st := UfcPath.status(w, f)
	if st.stage == "dentro":
		return null
	var card := UIKit.card("Card", UITokens.S1)
	card.add_child(UIKit.label("Rumo ao UFC", "Section"))
	card.add_child(UIKit.colored(String(st.label), UfcPath.stage_color(String(st.stage)), "H3", true))
	for m: String in st.missing:
		card.add_child(UIKit.label("Falta: " + m, "Small", true))
	for r: String in st.route:
		card.add_child(UIKit.label(r, "Small", true))
	return UIKit.card_panel(card)


## O atleta: de frente na balança e de lado na guarda da escola dele, vivo (balança, respira,
## pisca), e embaixo os dados da ficha do site em grade (rótulo pequeno em cima, valor embaixo).
func _athlete_card(w: GameWorld, f: Fighter) -> Control:
	var body := UIKit.card("Card", UITokens.S1)
	body.add_child(UIKit.label("Físico", "Section"))
	var captions := UIKit.hbox(0)
	for text: String in [I18n.t("Pesagem"), I18n.t("Guarda")]:
		var caption := UIKit.colored(text, UIColors.MUTED, "Caps")
		caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		caption.size_flags_stretch_ratio = 0.84 if captions.get_child_count() == 0 else 1.16
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		captions.add_child(caption)
	body.add_child(captions)
	var fig := UIKit.hbox(0)
	var front := FightKit.body(w, f, 374)
	front.size_flags_stretch_ratio = 0.84
	front.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	front.custom_minimum_size.x = 0
	fig.add_child(front)
	var guard := FighterStage.profile(w, f)
	guard.custom_minimum_size = Vector2(0, 374)
	guard.size_flags_stretch_ratio = 1.16
	guard.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fig.add_child(guard)
	body.add_child(fig)
	var limit := float(DataDB.division(f.division).get("limit_kg", 70.0))
	var cut := WeightPlan.cut(f, limit)
	# As medidas em três colunas de número grande, como a ficha de pesagem dos jogos de luta.
	var facts := GridContainer.new()
	facts.columns = 3
	facts.add_theme_constant_override(&"h_separation", UITokens.S2)
	facts.add_theme_constant_override(&"v_separation", UITokens.S2)
	facts.add_child(_fact("Altura", Fmt.height(f.height_cm)))
	facts.add_child(_fact("Envergadura", "%d cm" % f.reach_cm))
	facts.add_child(_fact("Peso", Fmt.kg(WeightPlan.walk_kg(f))))
	facts.add_child(_fact("Base", f.stance_name()))
	facts.add_child(_fact("Corte", "%d%%" % int(round(cut * 100.0)), UIColors.ORANGE if cut > 0.11 else Color(0, 0, 0, 0)))
	facts.add_child(_fact("Forma física", "%d%%" % int(f.condition), UIColors.GREEN if f.condition >= 90.0 else (UIColors.ORANGE if f.condition >= 70.0 else UIColors.RED)))
	body.add_child(facts)
	return UIKit.card_panel(body)


## Um dado da ficha como no site de atleta: o rótulo pequeno em cima e o valor embaixo. Em grade
## de duas colunas: no lugar das linhas "chave · valor", que quebravam valores compridos à direita.
func _fact(key: String, value: String, color: Color = Color(0, 0, 0, 0)) -> Control:
	var b := UIKit.vbox(0)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_child(UIKit.label(key, "Caps"))
	var v := UIKit.label(value, "H3", true)
	if color.a > 0.0:
		v.add_theme_color_override(&"font_color", UIColors.ink(color))
	b.add_child(v)
	return b


## Quem ele é: a terra, a escola, o dom raro, o temperamento e a história de vida em poucas frases.
func _story_card(w: GameWorld, f: Fighter) -> Control:
	var card := UIKit.card("Card", UITokens.S2)
	card.add_child(UIKit.label("Quem é", "Section"))
	if not RealWorld.is_real_fighter(f) and not History.is_legend(w,f):
		card.add_child(UIKit.kv(I18n.t("Formação"), FighterGenerator.formation(f)))
	var chips := UIKit.flow(6)
	# Nome da história feita à mão: lenda aposentada ou ex-campeão que ainda luta.
	if History.is_legend(w, f) and (f.retired or f.titles_won > 0):
		chips.add_child(UIKit.status_pill("Lenda da liga" if f.retired else ("Ex-campeã" if f.is_female() else "Ex-campeão"), f.retired, 16))
	var g := Bio.gift(f)
	if not g.is_empty():
		chips.add_child(UIKit.status_pill("★ " + I18n.t(String(g.get("name", ""))), true, 16))
	var her := Bio.heritage(f)
	if her != "":
		chips.add_child(UIKit.state_pill("Família %s" % her, UIColors.MUTED, 16))
	for t: String in f.traits:
		chips.add_child(UIKit.trait_pill(t, 16))
	card.add_child(chips)
	var lines: Array = Bio.lines(w, f).duplicate()
	if not MirrorWorld.is_mirror(w):
		var bio := RealCatalog.athlete(RealCatalog.key_of(w, f))
		if bio.get("verified", false):
			for text: String in bio.get("bio", []):
				if text not in lines and not ArchiveRoutes.editorial_note(text):
					lines.append(text)
	for i in lines.size():
		if i >= 2 and not _story_open:
			break
		card.add_child(UIKit.label(String(lines[i]), "", true))
	if lines.size() > 2:
		var more := UIKit.button("Menos" if _story_open else "Mais", "TextButton", func():
			_story_open = not _story_open
			refresh())
		more.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		card.add_child(more)
	return UIKit.card_panel(card)


## Como ele luta (1.75, um cartão só): o estilo de jogo em uma frase e a escola de onde veio. O que
## tem de melhor e de pior fica em Pontos fortes e Pontos fracos (4.22). Os dezoito atributos e os detalhes da
## escola (marcas, quedas, finalizações) ficam a um toque.
func _fight_card(f: Fighter) -> Control:
	var box := UIKit.vbox(UITokens.S2)
	var card := UIKit.card("Card", UITokens.S2)
	card.add_child(UIKit.label("Como luta", "Section"))
	var arch := Archetype.of(f)
	card.add_child(UIKit.label(Archetype.name_of(arch), "H2"))
	var tendency := Evidence.description(Evidence.summary(world(), f))
	if tendency != "":
		card.add_child(UIKit.label(tendency, "Small", true))
	card.add_child(_fact("Arte de base", Styles.describe(f)))
	# 4.38: o que é só dele. Em pé, na agarrada e, com os detalhes abertos, a frase e as combinações.
	card.add_child(_fact("Em pé", OwnStyle.stand_name(f)))
	var mat_parts: Array = []
	for part: String in OwnStyle.mat_name(f).split(" · ", false):
		mat_parts.append(I18n.t(part))
	if not mat_parts.is_empty():
		card.add_child(_fact("Na agarrada", " · ".join(PackedStringArray(mat_parts))))
	var sig := _signature_strikes(f)
	if not sig.is_empty():
		var cap := UIKit.label("Golpes marcantes", "Caps")
		card.add_child(cap)
		var chips := UIKit.flow(6)
		for name: String in sig:
			chips.add_child(UIKit.pill(name, UIColors.TEXT, 16))
		card.add_child(chips)
	if _attrs_open:
		# A frase escrita à mão só existe em português: nos outros idiomas vale a do jeito de lutar.
		var line := OwnStyle.stand_line(f)
		if not I18n.is_pt() and I18n.t(line) == line:
			line = OwnStyle.stand_line(f, true)
		card.add_child(UIKit.label(I18n.t(line), "Small", true))
		for combo: Dictionary in (OwnStyle.card(f)["combos"] as Array).filter(func(c: Dictionary) -> bool: return (c["s"] as Array).size() > 1).slice(0, 2):
			var series := String(combo["name"])
			card.add_child(UIKit.kv(I18n.t("Combinação"), series.substr(0, 1).to_upper() + series.substr(1)))
		# A escola por dentro: de onde vem, as marcas, as quedas e finalizações que ele mais usa.
		card.add_child(UIKit.label(String(Styles.base(f.base).get("desc", "")), "Small", true))
		for t: Array in Styles.trait_list(f):
			card.add_child(UIKit.kv(String(t[0]), String(t[1])))
		var p := Archetype.profile(f)
		var fav := func(d: Dictionary, n: int, info: Callable) -> String:
			var ks := d.keys()
			ks.sort_custom(func(x: String, y: String) -> bool: return float(d[x]) > float(d[y]))
			var names: Array = []
			for k: String in ks.slice(0, n):
				names.append(String(info.call(k).get("name", k)))
			return ", ".join(names)
		card.add_child(UIKit.kv("Quedas", fav.call(p["td"], 2, Styles.takedown)))
		card.add_child(UIKit.kv("Finalizações", fav.call(p["subs"], 3, Styles.sub)))
	var more := UIKit.button("Fechar" if _attrs_open else "Todos os atributos", "TextButton", func():
		_attrs_open = not _attrs_open
		refresh())
	more.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	card.add_child(more)
	box.add_child(UIKit.card_panel(card))
	if _attrs_open:
		box.add_child(FightKit.attr_card(f, null, content_width()))
	return box


## Os golpes que são a cara dele: os do repertório real (até três) ou o golpe da casa.
func _signature_strikes(f: Fighter) -> Array:
	var own := OwnStyle.weapon_names(f, 4)
	if not own.is_empty():
		return own.map(func(name: String) -> String: return I18n.t(name))
	var gol: Array = RealRep.of(f).get("gol", [])
	if gol.is_empty():
		gol = [Signature.ensure(f)]
	return gol.slice(0, 3).map(func(k: String) -> String: return I18n.t(String(Signature.NAMES.get(k, k))))


## Rivais (quem tem história com ele e por quê) e, para quem está perto do cinturão, o que a
## liga sinalizou: a vez na fila, o interino, a unificação.
func _rivals_card(w: GameWorld, f: Fighter) -> Control:
	var rivals := Rivalry.of(w, f)
	var notes: Array = []
	if w.is_interim(f):
		notes.append("%s interin%s: a próxima luta é a unificação contra o campeão." % ["Campeã" if f.is_female() else "Campeão", "a" if f.is_female() else "o"])
	elif w.rank_of(f) == 0:
		var out := Titles.champion_out(w, f.division)
		var it := Titles.interim_of(w, f.division)
		if it != null:
			notes.append("Há campeão interino na categoria (%s): a próxima defesa é a unificação." % it.display_name())
		elif out != "":
			notes.append("Fora de combate: a liga pode criar um cinturão interino.")
	elif Matchmaker.shot_promised(w, f):
		var champ := w.fighter(int(w.champions.get(f.division, -1)))
		notes.append("A liga sinalizou a próxima disputa de cinturão para %s, contra %s. Vale esperar a proposta em vez de aceitar outra luta." % [f.short_name(), champ.display_name() if champ != null else "o campeão"])
	if rivals.is_empty() and notes.is_empty():
		return null
	var card := UIKit.card("Card", UITokens.S1)
	card.add_child(UIKit.label("Rivais e cinturão" if not notes.is_empty() else "Rivais", "Section"))
	for n: String in notes:
		card.add_child(UIKit.colored(n, UIColors.GOLD, "Small", true))
	for it2: Array in rivals.slice(0, 3):
		var o: Fighter = it2[0]
		var e: Dictionary = it2[1]
		var heat := float(e.get("heat", 0.0))
		var oid := o.id
		var series := preload("res://scripts/systems/rival_series.gd").read(w, f, o)
		var h2h := "" if series.history.is_empty() else String(series.score)
		var line := "%s · %s" % [Rivalry.label(heat), String(e.get("why", "eles têm história"))]
		if series.history.size() >= 2:
			line = "%s · %s" % [series.title, series.line]
		var fid := f.id
		card.add_child(FightKit.fighter_row(w, o, func(): UIManager.push("rivalidade", {"a": fid, "b": oid}), line, UIColors.ORANGE if heat >= Rivalry.NAMED else Color(0, 0, 0, 0), h2h))
	return UIKit.card_panel(card)


## Moral: o humor de hoje, o que pesa, o que mexeu nas últimas semanas e, na equipe do jogador,
## a conversa.
func _moral_card(w: GameWorld, f: Fighter) -> Control:
	var card := UIKit.card("Card", UITokens.S1)
	var mine := w.is_user_fighter(f)
	var col: Color = [UIColors.RED, UIColors.ORANGE, UIColors.MUTED, UIColors.GREEN, UIColors.GREEN][Morale.tone(f) + 2]
	var head := UIKit.hbox(8)
	var t := UIKit.label("Moral", "Section")
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	var tr := Morale.trend(w, f)
	# A tendência vai numa seta ao lado do humor; a frase do efeito só quando ele pesa na luta.
	head.add_child(UIKit.state_pill(Morale.label(f) + (" ▲" if tr > 0 else (" ▼" if tr < 0 else "")), col, 20))
	card.add_child(head)
	card.add_child(UIKit.bar(f.morale, 100.0, col, 10))
	if Morale.tone(f) != 0:
		card.add_child(UIKit.label(Morale.effect_text(f), "Small", true))
	if mine:
		if not f.promise.is_empty():
			card.add_child(UIKit.label("Promessa em aberto: luta marcada em até %s." % Fmt.plural(maxi(0, int(f.promise.get("until", w.week)) - w.week), "semana", "semanas"), "Small", true))
		if w.week < f.push_until:
			card.add_child(UIKit.label("Cobrança em curso: treina mais forte por %s." % Fmt.plural(f.push_until - w.week, "semana", "semanas"), "Small", true))
	# O porquê fica a um toque: a lista inteira aberta empurrava o resto da ficha para baixo.
	var fs := Morale.factors(w, f)
	var has_detail := not fs.is_empty() or not f.mood_log.is_empty()
	var foot := UIKit.hbox(8)
	if has_detail:
		var more := UIKit.button("Fechar" if _moral_open else "O que pesa", "TextButton", func():
			_moral_open = not _moral_open
			refresh())
		more.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		foot.add_child(more)
	foot.add_child(UIKit.spacer())
	if mine:
		var wait := Morale.talk_wait(w, f)
		if wait > 0:
			var wl := UIKit.label("Nova conversa em %s" % Fmt.plural(wait, "semana", "semanas"), "Muted")
			wl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			foot.add_child(wl)
		else:
			var talk := UIKit.button("Conversar", "GhostButton", func(): TalkSheet.open(w, f, func(): refresh()), "chat")
			talk.size_flags_horizontal = Control.SIZE_SHRINK_END
			foot.add_child(talk)
	if foot.get_child_count() > 1:
		card.add_child(foot)
	else:
		foot.free()
	if _moral_open and has_detail:
		if not fs.is_empty():
			card.add_child(UIKit.label("O que pesa", "Caps"))
			for it: Array in fs:
				var v := int(round(float(it[1])))
				if v != 0:
					card.add_child(UIKit.kv(String(it[0]), Fmt.signed(v), UIColors.GREEN if v > 0 else UIColors.RED))
		if not f.mood_log.is_empty():
			card.add_child(UIKit.label("Últimas semanas", "Caps"))
			for i in range(f.mood_log.size() - 1, maxi(-1, f.mood_log.size() - 4), -1):
				var e: Array = f.mood_log[i]
				card.add_child(UIKit.kv("%s, %s" % [String(e[2]), w.weeks_from_now(int(e[0]))], Fmt.signed(int(e[1])), UIColors.GREEN if int(e[1]) > 0 else UIColors.RED))
	return UIKit.card_panel(card)


## Plano de carreira (CareerPlan): a meta de doze meses, onde ele está e quanto falta; sem plano
## (ou com o último terminado), o botão para combinar.
func _plan_card(w: GameWorld, f: Fighter) -> Control:
	var card := UIKit.card("Card", UITokens.S1)
	var head := UIKit.hbox(8)
	var t := UIKit.label("Plano de carreira", "Section")
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	var p := f.plan
	if CareerPlan.active(f):
		var ok := CareerPlan.on_track(w, f)
		head.add_child(UIKit.status_pill("Em dia" if ok else "Atrasado", ok, 20))
		card.add_child(head)
		card.add_child(UIKit.label(CareerPlan.title(w, String(p["g"])), "H3", true))
		card.add_child(UIKit.bar(CareerPlan.progress(w, f), 1.0, UIColors.GREEN if ok else UIColors.ORANGE, 8))
		card.add_child(UIKit.kv("Agora", CareerPlan.status_text(w, f)))
		card.add_child(UIKit.kv("Prazo", "%s (%s)" % [Fmt.plural(CareerPlan.weeks_left(w, f), "semana", "semanas"), GameWorld.week_short(int(p["e"]))]))
		return UIKit.card_panel(card)
	if p.has("res"):
		var won := String(p["res"]) == "ok"
		head.add_child(UIKit.status_pill("Cumpriu" if won else "Não saiu", won, 20))
		card.add_child(head)
		card.add_child(UIKit.label(CareerPlan.title(w, String(p["g"])), "Small", true))
	else:
		card.add_child(head)
		card.add_child(UIKit.label("Uma meta para os próximos doze meses.", "Small", true))
	var b := UIKit.button("Combinar o próximo plano" if p.has("res") else "Combinar um plano", "GhostButton", func(): PlanSheet.open(w, f, func(): refresh()), "star")
	card.add_child(b)
	return UIKit.card_panel(card)


## Potencial: a faixa de estrelas que a equipe enxerga, o relatório em frases e o olheiro.
func _potential_card(w: GameWorld, f: Fighter) -> Control:
	var card := UIKit.card("Card", UITokens.S1)
	var mine := w.is_user_fighter(f)
	var est := Scouting.estimate(w, f)
	var head := UIKit.hbox(8)
	var t := UIKit.label("Potencial", "Section")
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	if not bool(est.get("none", false)):
		var stv := StarsView.new()
		stv.star_size = 22
		stv.stars = StarsView.from_value(float(est["lo"]))
		var up := StarsView.from_value(float(est["hi"]))
		stv.upper_stars = up if up > stv.stars else -1.0
		stv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		head.add_child(stv)
	card.add_child(head)
	if bool(est.get("none", false)):
		card.add_child(UIKit.label("Teto desconhecido", "Muted"))
		if not w.is_president():
			card.add_child(UIKit.button("Contratar um olheiro", "GhostButton", func(): UIManager.switch_area("market"), "search"))
		return UIKit.card_panel(card)
	var k := float(est["known"])
	var kr := UIKit.hbox(8)
	var kl := UIKit.label("O quanto %s conhece" % ("a casa" if mine else "o olheiro"), "Muted")
	kl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kr.add_child(kl)
	kr.add_child(UIKit.label(Fmt.percent(k)))
	card.add_child(kr)
	card.add_child(UIKit.bar(k * 100.0, 100.0, UIColors.GOLD, 6))
	for line: String in Scouting.report_lines(w, f):
		card.add_child(UIKit.label(line, "Small", true))
	if mine:
		return UIKit.card_panel(card)
	var job := Scouting.job_of(w, f)
	if not job.is_empty():
		card.add_child(UIKit.colored("Olheiro observando: relatório em %s." % Fmt.plural(int(job["left"]), "semana", "semanas"), UIColors.GOLD, "Small", true))
		card.add_child(UIKit.bar(float(int(job["total"]) - int(job["left"])), float(job["total"]), UIColors.GOLD, 6))
		return UIKit.card_panel(card)
	var why := Scouting.block_reason(w, f)
	if why == "":
		card.add_child(UIKit.label("A viagem do olheiro custa %s e o relatório chega em %s." % [Fmt.money(Scouting.cost_for(w, f)), Fmt.plural(Scouting.weeks_for(w, f), "semana", "semanas")], "Muted", true))
		card.add_child(UIKit.button("Mandar observar", "GhostButton", func():
			var err := Scouting.assign(w, f)
			if err != "":
				UIManager.toast(err, UIColors.RED)
			else:
				UIManager.toast("O olheiro viaja para ver %s. O relatório chega em %s." % [f.short_name(), Fmt.plural(Scouting.weeks_for(w, f), "semana", "semanas")], UIColors.GREEN)
				GameManager.save_now()
			UIManager.refresh_chrome()
			refresh(), "search"))
	elif not f.retired:
		card.add_child(UIKit.label(why, "Muted", true))
	return UIKit.card_panel(card)


## Noite de luta (1.73): a música de entrada, o jeito de atravessar a arena, o gesto no canto, o
## jeito no microfone e a frase de sempre (Signature.night, o mesmo que o palco faz na luta).
func _night_card(f: Fighter) -> Control:
	var n := Signature.night(f)
	var card := UIKit.card("Card", UITokens.S1)
	card.add_child(UIKit.label("Noite de luta", "Section"))
	card.add_child(UIKit.kv("Música de entrada", Walkout.song_line(n)))
	card.add_child(UIKit.button("Trocar música", "", func(): SongPicker.open(f, refresh)))
	var ph := UIKit.label("“%s”" % String(n["phrase"]), "H3", true)
	ph.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	card.add_child(ph)
	# As marcas dele no octógono: o jeito na encarada e a comemoração (o golpe da casa está nos
	# golpes marcantes do cartão "Como luta", 3.18).
	for r: Control in CareerKit.signature_rows(f):
		card.add_child(r)
	return UIKit.card_panel(card)


## Um número grande centrado com a legenda em versalete embaixo.
static func _big_stat(value: String, caption: String, color: Color) -> Control:
	var v := UIKit.vbox(-4)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var l := UIKit.label(value, "Big")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if color.a > 0.0:
		l.add_theme_color_override(&"font_color", UIColors.ink(color))
	v.add_child(l)
	var c := UIKit.label(caption.to_upper(), "Caps")
	c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(c)
	return v


func _open_history() -> void:
	_tab = "carreira"
	_all_fights = true
	refresh()
	# Aguarda o novo tamanho do cabeçalho e das colunas no PC.
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_inside_tree() or _tab != "carreira":
		return
	var list := content().find_child("FightHistory", true, false) as Control
	if list != null:
		var sc := scroll()
		sc.scroll_vertical += roundi(list.global_position.y - sc.global_position.y)


func _carreira(w: GameWorld, f: Fighter, c: VBoxContainer) -> void:
	c.add_child(_fights_block(w, f))
	var r := f.record
	var sum := UIKit.card("Card", UITokens.S1)
	sum.add_child(UIKit.label("Cartel profissional", "Section"))
	# 3.36: o cartel em número de placar, como o topo da ficha.
	var g := UIKit.hbox(0)
	g.add_child(_big_stat(str(int(r["w"])), "Vitórias", UIColors.GREEN))
	g.add_child(VSeparator.new())
	g.add_child(_big_stat(str(int(r["l"])), "Derrotas", UIColors.RED))
	g.add_child(VSeparator.new())
	g.add_child(_big_stat(str(int(r["d"])), "Empates", Color(0, 0, 0, 0)))
	sum.add_child(g)
	var journey := Evidence.journey(Evidence.summary(w, f))
	if journey != "":
		sum.add_child(UIKit.label(journey, "Small", true))
	var activity := FightJourney.recent(f, w.week + 1)
	if activity.count > 0:
		var duration := I18n.t("%s min") % str(activity.minutes).replace(".", ",")
		sum.add_child(UIKit.kv(I18n.t("Últimas 26 semanas"), Fmt.plural(activity.count, "luta", "lutas") + " · " + duration))
	if f.last_fight_week > -900 and w.week - f.last_fight_week >= 35 and not f.retired:
		sum.add_child(UIKit.colored(I18n.t("%d semanas sem lutar. Pode levar um round para recuperar o ritmo.") % (w.week - f.last_fight_week), UIColors.ORANGE, "Small", true))
	if not RealWorld.is_real_fighter(f):
		sum.add_child(UIKit.kv(I18n.t("Vitórias no 1º round"), str(AthleteKit.first_round_wins(w, f))))
		sum.add_child(UIKit.kv("Cartel amador", "%d-%d" % [int(f.amateur.get("w", 0)), int(f.amateur.get("l", 0))]))
	# 3.31: cada cinturão com a categoria, o que ele tem hoje primeiro (ver BeltBook).
	for it: Dictionary in BeltBook.summary(w, f):
		var bl := UIKit.vbox(0)
		bl.add_child(UIKit.colored(String(it["text"]), ChampBelt.GOLD if bool(it["gold"]) else UIColors.TEXT, "H3", true))
		bl.add_child(UIKit.label(String(it["detail"]), "Small", true))
		sum.add_child(bl)
	for mv: String in WeightPlan.moves_lines(w, f):
		sum.add_child(UIKit.label(mv, "Small", true))
	for hn: String in Legacy.honors(w, f):
		var hl := UIKit.colored(hn, UIColors.GOLD, "Small", true)
		sum.add_child(UIKit.tap_row(hl, func(): UIManager.push("legacy", {"tab": "hall" if hn.begins_with("Hall") else "premios"})))
	c.add_child(UIKit.card_panel(sum))
	if not MirrorWorld.is_mirror(w):
		var v := UIKit.vbox(UITokens.S1)
		ArchiveRoutes.milestones(v, RealCatalog.athlete(RealCatalog.key_of(w, f)))
		var gyms := preload("res://scripts/systems/real_gyms.gd")
		for stint: Dictionary in gyms.links(w, f):
			if stint.kind == "base" and w.team(f.team_id) == gyms.team_for(w,stint.gym):
				continue
			var label := I18n.t("Camp") if stint.kind == "camp" else I18n.t("Equipe")
			v.add_child(UIKit.menu_row("team", stint.gym, label + " · " + String(stint.date), UIManager.push.bind("academias", {"gym":stint.gym})))
		if v.get_child_count() > 0:
			c.add_child(v)
		else:
			v.free()
	# A história e as lutas primeiro; as curvas e as médias ficam depois, para quem quiser.
	var tl := _timeline_card(w, f)
	if tl != null:
		c.add_child(tl)
	var best := TriviaKit.records(w, f)
	if best != null:
		c.add_child(best)
	var bonds := _bonds_card(w, f)
	if bonds != null:
		c.add_child(bonds)
	if f.is_pro():
		c.add_child(AthleteKit.stats_card(w, f))
	c.add_child(_evolution_card(w, f))
	for x: Control in [CareerKit.scores_card(f), CareerKit.attr_log_card(w, f), CareerKit.past_rivals_card(w, f), CareerKit.teams_card(w, f)]:
		if x != null:
			c.add_child(x)
	if f.is_pro():
		c.add_child(_marks_card(w, f))
	# Tablet e celular deitado: os cartões da carreira em duas colunas, como na ficha.
	columnize(c, 2, 2)


## Os laços: equipe e treinador, família no MMA, companheiros e conterrâneos. Cada nome abre a ficha.
func _bonds_card(w: GameWorld, f: Fighter) -> Control:
	var rows: Array = []
	var t := w.team(f.team_id)
	if t != null and not f.retired:
		var coach := Vida.head_coach(w, t)
		var th := UIKit.hbox(UITokens.S2)
		var tb := TeamBadge.new()
		tb.team = t
		tb.custom_minimum_size = Vector2(56, 56)
		th.add_child(tb)
		var tv := UIKit.vbox(0)
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tv.add_child(UIKit.label(t.name, "H3", true))
		if coach != "":
			tv.add_child(UIKit.label("Treinador: %s" % coach, "Small", true))
		th.add_child(tv)
		rows.append(UIKit.tap_row(th, UIManager.push.bind("academias", {"gym":t.name})))
	if f.retired and Vida.path_name(f) != "":
		rows.append(UIKit.label("Hoje: %s" % Vida.path_name(f).to_lower() + ((" (%s)" % String(f.vida["gym"])) if String(f.vida.get("path", "")) == "academia" and f.vida.has("gym") else ""), "H3", true))
	var people: Array = []
	for s: Fighter in Vida.siblings(w, f):
		people.append([s, "Irmã" if s.is_female() else "Irmão"])
	for o: Fighter in Vida.teammates(w, f).slice(0, 3):
		if not Vida.are_siblings(f, o):
			people.append([o, "Equipe"])
	for o: Fighter in Vida.countrymen(w, f, 2):
		people.append([o, Bio.region(f) if Bio.region(f) != "" else "Conterrâneo"])
	if rows.is_empty() and people.is_empty():
		return null
	var card := UIKit.card("Card", UITokens.S2)
	card.add_child(UIKit.label("Laços na simulação" if RealWorld.is_real(w) else "Laços", "Section"))
	for r: Control in rows:
		card.add_child(r)
	c_people(w, card, people)
	return UIKit.card_panel(card)


func c_people(w: GameWorld, card: Control, people: Array) -> void:
	for it: Array in people:
		var o: Fighter = it[0]
		var oid := o.id
		card.add_child(FightKit.fighter_row(w, o, func(): UIManager.push("fighter", {"id": oid}), "%s · %s" % [String(it[1]), o.record_text()]))


## A carreira em marcos: a estreia, a primeira derrota, o cinturão, a maior vitória.
func _timeline_card(w: GameWorld, f: Fighter) -> Control:
	var items := Bio.timeline(w, f)
	if items.is_empty():
		return null
	var card := UIKit.card("Card", UITokens.S2)
	card.add_child(UIKit.label("A história até aqui", "Section"))
	for it: Dictionary in items:
		var row := UIKit.hbox(10)
		var yr := UIKit.label(str(int(it["year"])), "Caps")
		yr.custom_minimum_size.x = 48
		row.add_child(yr)
		var mark := ColorRect.new()
		mark.custom_minimum_size = Vector2(3, 0)
		var tone := String(it.get("tone", ""))
		mark.color = UIColors.GOLD if tone == "gold" else (UIColors.RED if tone == "bad" else (UIColors.GREEN if tone == "good" else UIColors.MUTED))
		row.add_child(mark)
		var tv := UIKit.vbox(0)
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.add_child(UIKit.label(String(it["title"]), "H3", true))
		tv.add_child(UIKit.label(String(it["text"]), "Small", true))
		row.add_child(tv)
		card.add_child(row)
	return UIKit.card_panel(card)


var _all_fights := false


## As lutas dele, da mais nova para a mais antiga: as do jogo e, depois, as de antes (PastFights).
func _fights_block(w: GameWorld, f: Fighter) -> Control:
	var box := UIKit.vbox(0)
	box.name = "FightHistory"
	var archive := Archive.documented(w, f)
	var past := PastFights.of(w, f)
	var all: Array = []
	for i in range(f.history.size() - 1, -1, -1):
		all.append(f.history[i])
	for i in range(past.size() - 1, -1, -1):
		all.append(past[i])
	box.add_child(UIKit.section_header("Lutas (%d)" % all.size() if not all.is_empty() else "Lutas"))
	if not archive.is_empty():
		var source := I18n.t("Histórico profissional")
		box.add_child(UIKit.label(source, "Small", true))
	if all.is_empty():
		box.add_child(UIKit.label("Ainda não lutou como profissional.", "Muted", true))
		return box
	if not f.history.is_empty():
		for item: Dictionary in f.history:
			var recorded := w.bout(int(item.get("bout", -1)))
			if recorded != null and not recorded.reel.is_empty():
				var channel := UIKit.button("CagePulse TV  ·  " + f.short_name(), "InkButton", func():
					UIManager.push("highlights", {"athlete": f.id}))
				UIKit.shrink_button(channel)
				box.add_child(channel)
				box.add_child(UIKit.gap(UITokens.S2))
				break
		var last := RosterKit.last_fight_card(w, f, f.history.back())
		if last != null:
			box.add_child(last)
			box.add_child(UIKit.gap(UITokens.S2))
	var shown := all.size() if _all_fights else mini(all.size(), 8)
	for i in shown:
		box.add_child(_fight_row(w, all[i]))
		var b := w.bout(int(all[i].get("bout", -1)))
		if b != null and (b.result.has("damage") or not b.reel.is_empty()):
			var actions := HFlowContainer.new()
			if not b.reel.is_empty():
				actions.add_child(UIKit.button("CagePulse TV", "TextButton", func(): UIManager.push("replay", {"bout": b.id}), "play"))
			if b.result.has("damage"):
				actions.add_child(UIKit.button(I18n.t("Mapa de danos"), "TextButton", func(): DamageMap.show_report(w, b, b.result["damage"])))
			box.add_child(actions)
	if all.size() > shown:
		box.add_child(UIKit.button("Ver as %d lutas" % all.size(), "TextButton", func():
			_all_fights = true
			refresh()))
	return box


func _fight_row(w: GameWorld, hst: Dictionary) -> Control:
	# Linha do histórico: a etiqueta do resultado e a data, o adversário, o evento e, numa linha
	# só, round · tempo · método (3.18: a faixa de três colunas dobrava a altura da lista).
	var v := UIKit.vbox(6)
	var res := String(hst["res"])
	var top := UIKit.hbox(UITokens.S2)
	# 3.35: o resultado num quadradinho chapado com a letra (V, D, E), como na forma da ficha.
	top.add_child(AthleteKit.result_square(res, 32))
	# 3.31: a etiqueta diz qual cinturão (categoria, interino, BMF): a disputa numa categoria
	# vizinha não se confunde com as defesas na dele.
	var belt := BeltBook.tag(w, hst)
	if belt != "":
		top.add_child(UIKit.kicker(belt, UIColors.ACCENT))
	var date := ArchiveRoutes.Directory.stamp(hst.event_date) if hst.has("event_date") else GameWorld.fight_date_text(int(hst.week), true).trim_prefix("sáb, ")
	var when := UIKit.label(date, "Small")
	when.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	when.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	top.add_child(when)
	v.add_child(top)
	var who := String(hst["opp_name"])
	if hst.has("opp_rec"):
		who += " (%s)" % String(hst["opp_rec"])
	var t := UIKit.label(who, "H3")
	t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(t)
	var ev := RealOrgs.history_title(w, hst)
	if ev != "":
		# O evento com a marca da organização na frente (UFC, circuito ou promoção do país).
		var eh := UIKit.hbox(UITokens.S1)
		var ident := Promotions.ident_of_name(w, ev)
		if not ident.is_empty():
			eh.add_child(OrgBadge.make(ident, 22.0))
		var el := UIKit.label(ev, "Small", true)
		el.name = "FightEventTitle"
		eh.add_child(el)
		v.add_child(eh)
	var line := AthleteKit.rtm_line(hst)
	if hst.get("past", false) and not hst.get("real", false) and int(hst.get("tier", 0)) < 2 and RealWorld.is_real(w):
		line += " · " + I18n.t("Reconstituição")
	var how := UIKit.label(line, "Small", true)
	how.add_theme_color_override(&"font_color", UIColors.TEXT)
	v.add_child(how)
	# Os números dele naquela luta.
	var nums := CareerStats.bout_line(hst)
	if nums != "":
		v.add_child(UIKit.label(nums, "Caps", true))
	var oid := int(hst["opp"])
	var open := ArchiveRoutes.from_history.bind(w, _f, hst) if oid < 0 or w.fighter(oid) == null else UIManager.push.bind("fighter", {"id":oid})
	var link := UIKit.tap_row(v, open)
	link.find_child("Tap", true, false).accessibility_name = String(hst.opp_name)
	return link


## Evolução: o nível pela idade, com as lutas do jogo, o auge e o teto que o olheiro enxerga, e
## o que subiu e caiu nos últimos meses.
func _evolution_card(w: GameWorld, f: Fighter) -> Control:
	var card := UIKit.card("Card", UITokens.S1)
	card.add_child(UIKit.label("Evolução", "Section"))
	var pts := CareerStats.curve_points(w, f)
	var est := Scouting.estimate(w, f)
	var pk := Scouting.peak_guess(w, f)
	var age := w.age_of(f)
	var band := Vector2(-1.0, -1.0)
	if not f.retired and not bool(est.get("none", false)) and age <= (pk if pk > 0 else 29):
		band = Vector2(float(est["lo"]), float(est["hi"]))
	var chart := EvolutionChart.new()
	chart.setup(pts, CareerStats.fight_points(w, f), band, float(pk) if pk > 0 else 0.0)
	card.add_child(chart)
	if not f.history.is_empty():
		card.add_child(EvolutionChart.legend())
	# O melhor momento e o de hoje.
	var best := 0.0
	var best_age := 0.0
	for p: Array in pts:
		if float(p[1]) > best:
			best = float(p[1])
			best_age = float(p[0])
	if best > float(f.level()) + 0.5:
		card.add_child(UIKit.kv("Melhor fase", "nível %d, aos %d anos" % [int(best), int(best_age)]))
	var tr := CareerStats.trend(f)
	if not tr.is_empty():
		var months := maxi(1, int(round(float(CareerStats.trend_weeks(w, f)) / 4.35)))
		card.add_child(UIKit.label("Nos últimos %s" % Fmt.plural(months, "mês", "meses"), "Caps"))
		var keys := tr.keys()
		keys.sort_custom(func(a: String, b: String) -> bool: return int(tr[a]) > int(tr[b]))
		# Os que mais subiram e os que mais caíram (a lista inteira vira parede de texto).
		var ups: Array = keys.filter(func(k: String) -> bool: return int(tr[k]) > 0).slice(0, 5)
		var downs: Array = keys.filter(func(k: String) -> bool: return int(tr[k]) < 0)
		downs = downs.slice(maxi(0, downs.size() - 4))
		var fl := UIKit.flow(8)
		for k: String in ups + downs:
			var d := int(tr[k])
			fl.add_child(UIKit.status_pill("%s %s" % [String(Fighter.ATTR_NAMES.get(k, k)), Fmt.signed(d)], d > 0, 19))
		card.add_child(fl)
		var rest := keys.size() - ups.size() - downs.size()
		if rest > 0:
			card.add_child(UIKit.label("e mais %s com mudança menor." % Fmt.plural(rest, "atributo", "atributos"), "Muted"))
	elif w.is_user_fighter(f) or w.is_followed(f):
		card.add_child(UIKit.label("Sem mudança nos últimos três meses.", "Muted", true))
	return UIKit.card_panel(card)


## Números da carreira, no padrão das estatísticas do MMA, ao lado da média da categoria.
## Marcos: os que chegaram no jogo (com data), o que ele já trazia e os próximos ao alcance.
func _marks_card(w: GameWorld, f: Fighter) -> Control:
	CareerStats.ensure_marks(w, f)
	var card := UIKit.card("Card", UITokens.S1)
	card.add_child(UIKit.label("Marcos da carreira", "Section"))
	var dated: Array = f.marks.filter(func(m: Array) -> bool: return int(m[1]) >= 0)
	dated.sort_custom(func(a: Array, b: Array) -> bool: return int(a[1]) > int(b[1]))
	for m: Array in dated.slice(0, 8):
		var row := UIKit.hbox(8)
		row.custom_minimum_size.y = 44
		row.add_child(UIKit.icon_rect("medal", 22, UIColors.GOLD))
		var nm := UIKit.label(CareerStats.mark_name(String(m[0])), "", true)
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(nm)
		var d := GameWorld.date_of(int(m[1]), 5)
		row.add_child(UIKit.label(Fmt.month_year(int(d["month"]), int(d["year"])), "Caps"))
		card.add_child(row)
	if dated.size() > 8:
		card.add_child(UIKit.label("e mais %d." % (dated.size() - 8), "Muted"))
	var past := CareerStats.past_summary(f)
	if not past.is_empty():
		card.add_child(UIKit.label("Antes do jogo", "Caps"))
		card.add_child(UIKit.label(" · ".join(past), "Small", true))
	if dated.is_empty() and past.is_empty():
		card.add_child(UIKit.label("Os marcos aparecem aqui conforme a carreira anda.", "Muted", true))
	if f.retired:
		return UIKit.card_panel(card)
	var nxt := CareerStats.next_marks(f)
	if not nxt.is_empty():
		card.add_child(UIKit.label("A seguir", "Caps"))
		for it: Array in nxt:
			card.add_child(UIKit.kv(String(it[0]), "%d de %d" % [int(it[1]), int(it[2])]))
			card.add_child(UIKit.bar(float(it[1]), float(it[2]), UIColors.GOLD, 6))
	return UIKit.card_panel(card)


func _treino(w: GameWorld, f: Fighter, c: VBoxContainer) -> void:
	if not Camp.contact_ok(f):
		var note := I18n.t("Treino leve, sem contato, durante a suspensão médica.") if f.injury.is_empty() else I18n.t("Treino interrompido durante a recuperação da lesão.")
		c.add_child(UIKit.colored(note + " " + I18n.t("As escolhas de intensidade e sparring valem após a liberação."), UIColors.ORANGE, "Small", true))
	if Camp.bout_of(w, f) != null:
		c.add_child(_camp_card(w, f))
	else:
		c.add_child(UIKit.label("Sem luta marcada.", "Small", true))
	c.add_child(UIKit.section_header("Foco do treino"))
	var items: Array = []
	for k: String in Development.FOCUS:
		var fo: Dictionary = Development.FOCUS[k]
		items.append([k, String(fo["name"]), String(fo["help"])])
	c.add_child(UIKit.option_grid(items, String(f.training.get("focus", "equilibrado")), func(k: String):
		f.training["focus"] = k
		Tutorial.mark(world(), "treino")
		refresh(), 2, true, true))
	c.add_child(UIKit.section_header("Intensidade"))
	c.add_child(UIKit.segment([["0", I18n.tc("treino", "Leve")], ["1", "Normal"], ["2", I18n.tc("treino", "Pesado")]], str(int(f.training.get("intensity", 1))), func(k: String):
		f.training["intensity"] = int(k)
		Tutorial.mark(world(), "treino")
		refresh()))
	var txt: String = ["Evolui devagar, quase sem risco de lesão. Bom na semana antes da luta.", "O ritmo de sempre.", "Evolui mais rápido, mas a condição física cai e o risco de lesão sobe."][int(f.training.get("intensity", 1))]
	if Camp.contact_ok(f):
		c.add_child(UIKit.label(txt, "Small", true))
	# Peso, dieta e a categoria: quanto ele corta e o que isso cobra.
	var risk := WeeklyReviewKit.training(w, f)
	if risk != null:
		c.add_child(risk)
	c.add_child(CareerKit.diet_card(w, f, refresh))
	var t := w.user_team()
	var staff := UIKit.card("Card", UITokens.S1)
	staff.add_child(UIKit.label("Quem treina", "Section"))
	for role: String in ["striking", "wrestling", "jiujitsu", "fisico"]:
		var s := t.staff_of(role)
		staff.add_child(UIKit.kv(StaffMarket.role_name(role), String(s["name"]) + " (%d)" % int(s["quality"]) if not s.is_empty() else "ninguém", UIColors.TEXT if not s.is_empty() else UIColors.ORANGE))
	var mk := Morale.train_k(w, f)
	staff.add_child(UIKit.kv("Moral no treino", "%s (%s%d%%)" % [Morale.label(f).to_lower(), "+" if mk >= 1.0 else "", int(round((mk - 1.0) * 100.0))], UIColors.GREEN if mk >= 1.03 else (UIColors.RED if mk <= 0.97 else UIColors.TEXT)))
	c.add_child(UIKit.card_panel(staff))
	# O que a casa enxerga do futuro dele (pela faixa do potencial, não pelo número escondido).
	var est := Scouting.estimate(w, f)
	var gap := float(est.get("mid", f.level())) - float(f.level())
	var age := w.age_of(f)
	var pk := Scouting.peak_guess(w, f)
	var outlook := "Ainda tem bastante para crescer." if gap > 8 and age < 28 else ("Perto do auge: treino mantém mais do que melhora." if age >= 29 else "Cresce aos poucos.")
	if pk > 0 and age > pk + 1:
		outlook = "Passou do auge: velocidade, fôlego e queixo começam a cair."
	c.add_child(UIKit.label(outlook, "Muted", true))


## Camp: as semanas antes da luta marcada. Foco, onde treinar, sparring e o que isso rende na noite.
func _camp_card(w: GameWorld, f: Fighter) -> Control:
	var b := Camp.bout_of(w, f)
	var o := w.fighter(b.other(f.id))
	var ev := w.event(b.event_id)
	var cp := Camp.ensure(w, f)
	var team := w.user_team()
	var card := UIKit.card("CardHighlight", UITokens.S2)
	card.add_child(UIKit.label("Camp para a luta", "Section"))
	card.add_child(UIKit.label("Contra %s · %s · %s" % [o.display_name(), ev.name if ev != null else "", w.weeks_from_now(b.week)], "Small", true))
	var pts := float(cp.get("pts", 0.0))
	var left := Camp.weeks_left(w, f)
	var gain := Camp.week_gain(w, f, team)
	var proj := minf(100.0, pts + gain * left)
	var wait := Camp.starts_in(w, f)
	if wait > 0:
		card.add_child(UIKit.label("O camp começa em %s." % Fmt.plural(wait, "semana", "semanas"), "Small", true))
	card.add_child(_camp_timeline(left))
	card.add_child(UIKit.kv("Forma até aqui", "%d%%" % int(round(pts))))
	card.add_child(UIKit.bar(pts, 100.0, UIColors.GOLD, 10))
	if left > 0:
		card.add_child(UIKit.kv("Na noite da luta", "%d%% · %s" % [int(round(proj)), Camp.label(proj)], UIColors.GREEN if proj >= 65.0 else (UIColors.ORANGE if proj < 45.0 else UIColors.TEXT)))
	else:
		card.add_child(UIKit.label("Semana da luta.", "Small", true))
	card.add_child(UIKit.label("Foco", "Caps"))
	var items: Array = []
	for k: String in Camp.FOCUS_ORDER:
		items.append([k, String(Camp.FOCUS[k]["name"]), String(Camp.FOCUS[k]["help"])])
	card.add_child(UIKit.option_grid(items, String(cp.get("focus", "plano")), func(k: String):
		cp["focus"] = k
		refresh(), 1, true, true))
	card.add_child(UIKit.label("Onde", "Caps"))
	var pitems: Array = []
	for k: String in Camp.PLACE_ORDER:
		var pd: Dictionary = Camp.PLACES[k]
		var sub := String(pd["help"])
		if k != "casa":
			var teach: PackedStringArray = []
			for a: String in (pd["bonus"] as Dictionary):
				teach.append(String(Fighter.ATTR_NAMES.get(a, a)).to_lower().replace("qi de luta", "QI de luta"))
			sub = "%s · %s/sem · técnicos %d · ensina %s" % [String(pd["where"]).get_slice(",", 1).strip_edges(), Fmt.money(Camp.away_cost(w, f, k)), int(pd["q"]), ", ".join(teach)]
		else:
			sub = "Técnicos da casa, nível %d. De graça." % int(round(Morale.gym_quality(w, team)))
		pitems.append([k, String(pd["name"]), sub])
	card.add_child(UIKit.option_grid(pitems, Camp.place_of(cp), func(k: String):
		cp["place"] = k
		refresh(), 1))
	var sug := Camp.suggest_place(f, o, String(cp.get("focus", "plano")))
	if Camp.place_of(cp) != sug and sug != "casa":
		card.add_child(UIKit.colored("Para este foco e este adversário, o técnico indica: %s." % Camp.place_name(sug), UIColors.ACCENT, "Small", true))
	if ev != null:
		var route := FightJourney.forecast(w, f, b)
		var details := FightJourney.summary(route)
		if details != "" or route.can_adapt:
			card.add_child(UIKit.label(I18n.t("Viagem para %s") % ev.city, "Caps"))
			if details != "":
				card.add_child(UIKit.label(details, "Small", true))
			if route.can_adapt and left > 0:
				card.add_child(UIKit.segment([["0", I18n.t("Na semana")], ["1", I18n.t("7 dias antes")]], "1" if route.early else "0", func(k: String):
					cp["early"] = k == "1"
					refresh()))
				card.add_child(UIKit.label(I18n.t("Chegar antes reduz o desgaste. A hospedagem custa %s na última semana de camp.") % Fmt.money(FightJourney.price(w, f)), "Meta", true))
	# Parceiro de sparring da casa (de graça).
	var opts := Camp.partner_options(w, f, o)
	if not opts.is_empty():
		card.add_child(UIKit.label("Parceiro da casa", "Caps"))
		var pseg: Array = [["-1", "Ninguém"]]
		for m: Fighter in opts.slice(0, 3):
			pseg.append([str(m.id), m.short_name()])
		var cur_p := Camp.partner(w, f)
		card.add_child(UIKit.segment(pseg, str(cur_p.id) if cur_p != null else "-1", func(k: String):
			cp["partner"] = int(k)
			refresh()))
		if cur_p != null:
			var fit := Camp.partner_fit(cur_p, o)
			card.add_child(UIKit.label("%s: forma %+d%% por semana%s." % [cur_p.short_name(), int(round((fit - 1.0) * 100.0)), ", luta parecido com %s" % o.short_name() if fit >= 1.12 else ""], "Small", true))
	card.add_child(UIKit.label("Sparring", "Caps"))
	if not Camp.contact_ok(f):
		card.add_child(UIKit.label(I18n.t("Pausado sem cobrança até a liberação."), "Small", true))
	else:
		card.add_child(UIKit.segment([["0", "Só os da casa"], ["1", "Contratado · %s/sem" % Fmt.money(Camp.spar_cost(w, f))]], "1" if bool(cp.get("spar", false)) else "0", func(k: String):
			cp["spar"] = k == "1"
			refresh()))
		card.add_child(UIKit.label("Imitam %s: forma 20%% mais rápida, pequeno risco de lesão." % o.short_name(), "Small", true))
	card.add_child(UIKit.label("Polimento", "Caps"))
	card.add_child(UIKit.segment([["1", "Treino leve no fim"], ["0", "Manter o ritmo"]], "1" if bool(cp.get("taper", true)) else "0", func(k: String):
		cp["taper"] = k == "1"
		refresh()))
	# O que isso rende na noite.
	var focus := String(cp.get("focus", "plano"))
	var at_proj: Dictionary = (cp.get("at", {}) as Dictionary).duplicate()
	var pl_now := Camp.place_of(cp)
	at_proj[pl_now] = int(at_proj.get(pl_now, 0)) + left
	var lines := Camp.gain_lines(Camp.mods_for(proj if left > 0 else pts, focus, f, o, b, Camp.has_sparring(f), Facilities.video_k(team), at_proj))
	if focus == "peso":
		lines.insert(0, "corte de peso %d%% mais leve" % int(round(clampf((proj if left > 0 else pts) / 100.0, 0.0, 1.0) * 80.0)))
	card.add_child(UIKit.label("O que rende na noite", "Caps"))
	card.add_child(UIKit.label(", ".join(lines) + "." if not lines.is_empty() else "Quase nada: o camp está curto demais.", "", true))
	var remaining := Camp.remaining_cost(w, f)
	if remaining > 0.0:
		card.add_child(UIKit.kv(I18n.t("Previsão até a luta"), Fmt.money(remaining), UIColors.ORANGE if remaining > team.balance else UIColors.TEXT))
	if float(cp.get("cost", 0.0)) > 0.0:
		card.add_child(UIKit.kv("Gasto até aqui", Fmt.money(float(cp["cost"]))))
	var lg: Array = cp.get("log", [])
	if not lg.is_empty():
		card.add_child(UIKit.label("Diário do camp", "Caps"))
		var recent := lg.slice(maxi(0, lg.size() - 3))
		recent.reverse()
		for e: Array in recent:
			card.add_child(UIKit.kv("%s · %s" % [String(e[3]), Camp.place_name(String(e[2]))], "+%d de forma" % int(round(float(e[1])))))
	card.add_child(UIKit.label("Condição física hoje: %d%%." % int(f.condition), "Small", true))
	return UIKit.card_panel(card)


## As oito semanas do camp em três fases (base, específico, polimento), com a semana de hoje.
func _camp_timeline(left: int) -> Control:
	var h := UIKit.hbox(3)
	var now := Camp.WEEKS - left
	for i in Camp.WEEKS:
		var wl := Camp.WEEKS - i
		var ph := Camp.phase(wl)
		var col: Color = {"Base": UIColors.BLUE, "Específico": UIColors.ACCENT, "Polimento": UIColors.GREEN}.get(ph, UIColors.LINE)
		var r := ColorRect.new()
		r.custom_minimum_size = Vector2(0, 10)
		r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r.color = col if i < now else Color(col, 0.25)
		r.tooltip_text = I18n.t(ph)
		h.add_child(r)
	var v := UIKit.vbox(2)
	v.add_child(h)
	v.add_child(UIKit.label("Fase: %s · base, específico e polimento" % Camp.phase(left).to_lower(), "Small", true))
	return v


func _contrato(w: GameWorld, f: Fighter, c: VBoxContainer) -> void:
	var card := UIKit.card("Card", UITokens.S1)
	card.add_child(UIKit.label("Contrato", "Section"))
	var cut := float(f.contract.get("cut", 0.2))
	card.add_child(UIKit.kv("Fatia das bolsas para a equipe", "%d%%" % int(round(cut * 100.0))))
	var left := int(f.contract.get("fights", 0))
	card.add_child(UIKit.kv("Lutas restantes", str(maxi(0, left)), UIColors.RED if left <= 0 else UIColors.TEXT))
	c.add_child(UIKit.card_panel(card))
	if left <= 1:
		c.add_child(UIKit.label("Contrato no fim: pode sair a qualquer semana.", "Small", true))
		c.add_child(UIKit.button("Renovar por 5 lutas (20%)", "GhostButton", func():
			var r := Signing.renew(w, f, 0.2, 5)
			UIManager.toast(String(r["text"]), UIColors.GREEN if bool(r["ok"]) else UIColors.RED)
			if not bool(r["ok"]):
				UIManager.back()
			else:
				refresh()))
	c.add_child(UIKit.button("Rescindir contrato", "DangerButton", func():
		var snapshot := Signing.exit_snapshot(w, f)
		if snapshot.is_empty():
			refresh()
			return
		UIManager.confirm("Rescindir com %s?" % f.display_name(), Signing.exit_text(snapshot), "Rescindir agora", func():
			var result := Signing.terminate_user(w, f, snapshot)
			UIManager.toast(String(result.text), UIColors.GREEN if bool(result.ok) else UIColors.RED)
			if bool(result.ok):
				Inbox.scan(w)
				GameManager.save_now()
				# A ficha continua acessível, mas o atleta já não é da equipe.
				_tab = "ficha"
			refresh())))


func _actions(w: GameWorld, f: Fighter) -> void:
	# A ficha já mostra as duas rotas com contexto. Nas demais abas, mantenha
	# o atalho de rodapé sob os mesmos guardas, sem duplicar controles na ficha.
	if _tab == "ficha":
		hide_footer()
		return
	var contract := AthleteRoutes.contract_button(w,f,refresh)
	var book := AthleteRoutes.agenda_button(w,f,AthleteRoutes.agenda(w,f),refresh,"PrimaryButton")
	if contract == null and book == null:
		hide_footer()
		return
	var foot := footer()
	if contract != null:
		foot.add_child(contract)
	if book != null:
		foot.add_child(book)


## Nota em repouso e referência da categoria no momento da consulta.
func _skills(w: GameWorld, f: Fighter) -> Control:
	var card := UIKit.card("Card", UITokens.S2)
	card.add_child(UIKit.label(I18n.t("Técnicas de luta"), "Section"))
	card.add_child(UIKit.segment([["0", "Em pé"], ["1", "Clinch e quedas"], ["2", "Chão"]], str(_skill_group), func(k: String):
		_skill_group = int(k)
		refresh()))
	if _skill_group == 0:
		var names: Dictionary = Styles.profile(f).names
		for school in [f.base, f.base2]:
			if school == "":
				continue
			var replies: Array = Styles.base(school).get("answers", [])
			if replies.size() != 3:
				continue
			var sequence: Array[String] = []
			for i in 3:
				var code: String = replies[i]
				var move: String = names.get(code, String(FightEngine.STRIKE_NAMES.get(code, "um golpe")).split(" ", true, 1)[1])
				sequence.append(I18n.t(["Longa", "Média", "Curta"][i]) + " · " + I18n.t(move))
			card.add_child(_fact(I18n.t("Contragolpes") + " · " + I18n.t(Styles.base(school).name), "\n".join(sequence)))
	var rivals: Array[Fighter] = []
	for id: int in (w.rankings.get(f.division, []) as Array).slice(0, 15):
		var rival := w.fighter(id)
		if rival != null and rival != f:
			rivals.append(rival)
	for id: String in FightSkills.GROUPS[_skill_group][1]:
		var score := FightSkills.rating(f, id)
		var average := 0.0
		for other: Fighter in rivals:
			average += FightSkills.rating(other, id) / rivals.size()
		var line := UIKit.hbox(10)
		var title := UIKit.label(I18n.t(FightSkills.NAMES[id]), "H3", true)
		line.add_child(title)
		if not rivals.is_empty():
			var delta := roundi(score) - roundi(average)
			line.add_child(UIKit.colored(Fmt.signed(delta), UIColors.GREEN if delta > 0 else (UIColors.RED if delta < 0 else UIColors.MUTED), "Caps"))
		var value := UIKit.label(str(roundi(score)), "Section")
		value.custom_minimum_size.x = 46
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		line.add_child(value)
		var item := UIKit.vbox(3)
		item.add_child(line)
		var bar := UIKit.bar(score, 100.0, UIColors.TEXT, 9)
		if not rivals.is_empty():
			var mark := ColorRect.new()
			mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
			mark.color = UIColors.ACCENT
			mark.anchor_left = average / 100.0
			mark.anchor_right = mark.anchor_left
			mark.anchor_bottom = 1.0
			mark.offset_left = -2
			mark.offset_right = 2
			mark.offset_top = -3
			mark.offset_bottom = 3
			bar.add_child(mark)
		item.add_child(bar)
		var sources: PackedStringArray = []
		for key: String in FightSkills.KEYS[id]:
			sources.append("%s %d" % [I18n.t(Fighter.ATTR_NAMES[key]), roundi(f.a(key))])
		item.add_child(UIKit.colored("  ·  ".join(sources), UIColors.MUTED, "Small", true))
		card.add_child(item)
	return UIKit.card_panel(card)


func _talk_weight(w: GameWorld, f: Fighter) -> void:
	var opts := []
	for step: int in [1, -1]:
		var target := WeightPlan.neighbor(f, step)
		if target == "" or (w.plays_ufc() and not Promotions.has_division(w, target)):
			continue
		var label := ("Subir para os %s" if step > 0 else "Descer para os %s") % Matchmaker.division_name(target, true)
		if f.division == "F66" and target == "F61" and w.plays_ufc():
			label = "Descer ao galo para tentar entrar no UFC"
		opts.append({"text":label, "style":"GhostButton", "cb":_weight_offer.bind(w, f, target)})
	if int(w.champions.get(f.division, -1)) == f.id and WeightPlan.neighbor(f, 1) != "":
		opts.push_front({"text":"Disputar o cinturão de cima", "style":"PrimaryButton", "cb":_title_offer.bind(w, f)})
	opts.append({"text":"Cancelar", "style":"GhostButton"})
	UIManager.dialog(f.short_name(), "Que mudança você tem em mente?", opts)


func _weight_offer(w: GameWorld, f: Fighter, target: String) -> void:
	var why := WeightPlan.talk_block(w, f, target)
	var cut := WeightPlan.cut_for(f, target)
	var text := "Corte previsto de %.1f%% · %s. " % [cut * 100, WeightPlan.cut_label(cut)]
	if why != "":
		UIManager.dialog(f.short_name(), text + why, [{"text":"Voltar", "style":"GhostButton"}])
		return
	if not WeightPlan.size_mods(f, WeightPlan.limit_of(target)).is_empty():
		text += "Vou enfrentar gente maior e perder força. Mesmo assim, aceito testar os %s." % Matchmaker.division_name(target, true)
	elif target == WeightPlan.neighbor(f, 1):
		text += "Com menos peso para cortar, aceito subir para os %s." % Matchmaker.division_name(target, true)
	else:
		text += "Vou precisar ajustar a preparação. Aceito descer para os %s." % Matchmaker.division_name(target, true)
	if int(w.champions.get(f.division, -1)) == f.id:
		text += " Com a troca definitiva, meu cinturão fica vago."
	if w.plays_ufc() and not Promotions.on_roster(w, f):
		text += " A troca não garante contrato. Confira os requisitos na ficha depois da mudança."
	UIManager.confirm(f.short_name(), text, "Confirmar mudança", func():
		UIManager.toast(WeightPlan.talk(w, f, target))
		GameManager.save_now()
		refresh())


func _title_offer(w: GameWorld, f: Fighter) -> void:
	var plan := Superfight.proposal(w, f)
	if plan.reason != "":
		UIManager.dialog(f.short_name(), plan.reason, [{"text":"Voltar", "style":"GhostButton"}])
		return
	var ev: FightEvent = plan.event
	var other: Fighter = plan.opponent
	var text := "Quero enfrentar %s pelo título dos %s sem deixar meu cinturão. %s · %s · 5 rounds." % [other.display_name(), Matchmaker.division_name(other.division, true), ev.name, GameWorld.fight_date_text(ev.week)]
	UIManager.confirm(f.short_name(), text, "Marcar superluta", func():
		UIManager.toast(Superfight.accept(w, f, ev.id, other.id))
		GameManager.save_now()
		refresh())
