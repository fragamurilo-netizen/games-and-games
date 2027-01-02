extends BaseScreen
## A página do atleta. O cartaz dele abre a tela (com a tela deitada e no computador, fica parado à esquerda). A Ficha
## cabe numa olhada: os números, o que ele tem de melhor e de pior e uma linha por assunto, já com a resposta na ponta.
## Quem quer saber mais toca na linha e abre a folha. Carreira junta as lutas, a linha do tempo e a biografia;
## Números, as técnicas e as médias. O atleta da equipe tem ainda o Treino. Daqui saem o desafio e a contratação.

const StudioPose := preload("res://scripts/ui/components/studio_pose.gd")
const WhoSheet := preload("res://scripts/ui/workshop/who_sheet.gd")
const WeeklyReviewKit := preload("res://scripts/ui/components/weekly_review_kit.gd")
const Evidence := preload("res://scripts/generation/mma_evidence.gd")
const ArchiveRoutes := preload("res://scripts/ui/components/archive_routes.gd")
const Archive := preload("res://scripts/systems/fight_archive.gd")
const AttributeSheet := preload("res://scripts/ui/components/fighter_attribute_sheet.gd")
const AthleteBook := preload("res://scripts/systems/athlete_book.gd")
const PhotoCrop := preload("res://scripts/ui/components/photo_crop.gd")
const MarketKit := preload("res://scripts/ui/components/athlete_market_kit.gd")
const AthleteRoutes := preload("res://scripts/ui/components/athlete_routes_kit.gd")
const RealGyms := preload("res://scripts/systems/real_gyms.gd")
const ReadKit := preload("res://scripts/ui/components/athlete_read_kit.gd")
const TriviaKit := preload("res://scripts/ui/components/trivia_kit.gd")
const Watch := preload("res://scripts/systems/form_watch.gd")

## As três leituras da carreira moram numa aba só. As chaves são as de sempre: outras telas abrem por elas.
const CAREER := [["carreira", "Lutas"], ["linha", "Linha do tempo"], ["biografia", "Biografia"]]
## O cartaz e o resto, com a tela deitada.
const LOOK := 0.6

var _tab := "ficha"
var _f: Fighter
var _skill_group := 0
var _all_fights := false
## As seções da biografia abertas por inteiro.
var _bio_open := {}
## A linha do tempo: o filtro e a ordem.
var _line := {"filter": "destaques", "old": false}
## O que a primeira abertura ainda deve: levar as abas para o alto ou abrir a folha do contrato.
var _arriving := ""


func _init() -> void:
	super()
	strip_leads = true


func setup(p: Dictionary) -> void:
	super.setup(p)
	_tab = String(p.get("tab", "ficha"))
	_arriving = _tab
	if _tab == "contrato":
		_tab = "ficha"
	max_content_width = 1500


func on_show() -> void:
	super()
	var what := _arriving
	_arriving = ""
	if what == "contrato":
		_open_contract.call_deferred()
	elif what not in ["", "ficha"] and look == null:
		for i in 2:
			await get_tree().process_frame
		if is_inside_tree():
			lead_to_sections(false)


func refresh() -> void:
	var w := world()
	_f = w.fighter(int(params["id"]))
	var f := _f
	screen_title = f.short_name()
	screen_subtitle = Matchmaker.division_short(f.division) + " · " + w.rank_text(f)
	reset()
	var c := _frame(w, f)
	UIManager.refresh_chrome()
	var tabs := [["ficha", "Ficha"]]
	if w.is_user_fighter(f):
		tabs.append(["treino", "Treino"])
	tabs.append_array([["carreira", "Carreira"], ["tecnicas", "Números"]])
	if _strip_of(_tab) not in tabs.map(func(it: Array) -> String: return it[0]):
		_tab = "ficha"
	sections(tabs, _strip_of(_tab), func(k: String):
		_tab = k
		refresh(), c)
	if _strip_of(_tab) == "carreira":
		var pick := UIKit.segment(CAREER, _tab, func(k: String):
			_tab = k
			refresh())
		pick.name = "CareerPages"
		c.add_child(pick)
	var at := c.get_child_count()
	match _tab:
		"ficha":
			_ficha(w, f, c)
		"biografia":
			BiographyKit.build(w, f, c, _bio_open, refresh, _jump)
			columnize(c, at, 2, 1)
		"linha":
			CareerTimelineKit.build(w, f, c, _line, refresh)
			columnize(c, at, 2, 2)
		"tecnicas":
			_numbers(w, f, c)
			columnize(c, at, 2)
		"carreira":
			_carreira(w, f, c)
			columnize(c, at, 2)
		"treino":
			_treino(w, f, c)
	_actions(w, f)
	TutorialKit.tip(self, "fighter")


static func _strip_of(tab: String) -> String:
	return "carreira" if tab in ["linha", "biografia"] else tab


## Leva a rolagem até uma seção da biografia, deixando livre a faixa das abas presa no alto.
func _jump(node: Control) -> void:
	if not is_instance_valid(node) or not node.is_inside_tree():
		return
	var sc := scroll()
	sc.scroll_vertical += roundi(node.global_position.y - sc.global_position.y) - UITokens.H_TAB - UITokens.S2


# --- O alto da página ------------------------------------------------------------------------

## Em pé, o cartaz vem antes de tudo. Deitado e no computador, ele ganha a coluna da esquerda.
func _frame(w: GameWorld, f: Fighter) -> VBoxContainer:
	var head := UIKit.vbox(UITokens.S2)
	head.name = "AthleteProfileHeader"
	head.add_child(_poster(w, f))
	head.add_child(_tapes(w, f))
	return beside(head, LOOK)


func _poster(w: GameWorld, f: Fighter) -> Control:
	var p := AthletePoster.of_athlete(w, f)
	p.name = "AthleteHero"
	big_title = p
	var tall := UILayout.viewport.y
	p.custom_minimum_size.y = clampf(tall - 186.0, 300.0, 900.0) if HubKit.wide() else clampf(tall * 0.35, 400.0, 620.0)
	if not RealPhotos.needs_silhouette(f, w):
		p.open(StudioPose.open.bind(w, f, _pose(w, f)), I18n.t("3 poses"))
	return p


static func _pose(w: GameWorld, f: Fighter) -> int:
	return StudioPose.BELT if not f.retired and int(w.champions.get(f.division, -1)) == f.id else StudioPose.HALF


## Acompanhar, as poses e tudo o que se edita nele.
func _tapes(w: GameWorld, f: Fighter) -> Control:
	var on := w.is_followed(f)
	var list := [["Seguindo" if on else "Seguir", "InkButton" if on else "GhostButton", func():
		w.toggle_follow(f)
		GameManager.save_now()
		UIManager.toast(("Você segue %s." if w.is_followed(f) else "Você deixou de acompanhar %s.") % f.short_name())
		refresh()]]
	if not RealPhotos.needs_silhouette(f, w):
		list.append(["3 poses", "GhostButton", StudioPose.open.bind(w, f, _pose(w, f))])
	list.append(["Editar", "GhostButton", _edit_menu.bind(w, f)])
	var row := HubKit.tapes(list)
	row.name = "AthleteProfileActions"
	for b: Button in row.get_children():
		b.accessibility_name = I18n.t(b.text)
	(row.get_child(-1) as Button).name = "EditAthlete"
	if list.size() == 3:
		(row.get_child(1) as Button).name = "StudioPoses"
	return row


## Tudo o que se edita no atleta, numa folha: a ficha, os atributos, o visual e a foto.
func _edit_menu(w: GameWorld, f: Fighter) -> void:
	if UIManager.has_modal():
		return
	var go := func(then: Callable):
		UIManager.close_modal()
		then.call()
	var rows: Array = [["Editar atleta", "Nome, categoria, estilo e carreira", _open_career_editor.bind(w, f.id)]]
	if AttributeSheet.available(w, f):
		rows.append(["Editar atributos", "Golpes, chão e físico", _open_attributes.bind(w, f)])
	rows.append(["Visual", "Cabelo, corpo e tatuagens", func(): UIManager.push("look", {"id": f.id})])
	rows.append(["Foto", "Baixar, escolher na galeria ou voltar ao desenho", _photo_menu.bind(f)])
	if RealPhotos.has_photo(f, w):
		rows.append(["Recortar", "Enquadrar a foto no retrato", _adjust_crop.bind(f)])
	if MirrorWorld.is_mirror(w) and f.vida.has("espelho"):
		rows.append(["Levar ao meu pacote", "Nome, foto e visual que valem em todas as carreiras", func():
			var id := ModBuilder.current()
			if id == "":
				UIManager.toast("Remova um pacote antes de criar outro.", UIColors.RED)
				return
			UIManager.push("mod_editor", {"id": id, "part": "atletas", "name": String(f.vida.get("base", f.display_name().strip_edges())), "fighter": f.id})])
	for part: Array in [["rosto", "Rosto", "Foto ou montagem, cabelo, barba e marcas"], ["calcao", "Calção", "Desenho, cores e corte"], ["golpes", "Golpes", "Golpes preferidos, combinações e finalizações"],
		["movimento", "Guarda e passada", "Base, mãos, passos e manias"], ["noite", "Entrada e comemoração", "Música, roupa, gesto no canto e festa"]]:
		rows.append([part[1], part[2], WhoSheet.edit.bind(part[0], f, w)])
	var v := UIKit.vbox(0)
	v.custom_minimum_size.x = 540
	v.add_child(UIKit.label(f.display_name(), "Title", true))
	v.add_child(UIKit.gap(UITokens.S2))
	for it: Array in rows:
		v.add_child(UIKit.menu_row("", it[0], it[1], go.bind(it[2])))
	UIManager.show_modal(v, true)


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


# --- Ficha -----------------------------------------------------------------------------------

func _ficha(w: GameWorld, f: Fighter, c: VBoxContainer) -> void:
	# Com largura, duas colunas: o placar e o que está acontecendo de um lado, quem ele é do outro.
	var cols: Array[Container] = [c, c]
	if content_width() >= 760.0:
		var row := UIKit.hbox(UITokens.S6)
		for i in 2:
			cols[i] = UIKit.vbox(UITokens.S4)
			cols[i].size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(cols[i])
		c.add_child(row)
	cols[0].add_child(_board(w, f))
	cols[1].add_child(_strengths(w, f))
	if AthleteRoutes.LegendSheet.Return.candidate(w, f):
		cols[0].add_child(AthleteRoutes.LegendSheet.invitation(w, f, refresh))
	_put(cols[0], CareerMoment.ask(w, f, refresh))
	_put(cols[0], _block("Para resolver", _todo(w, f)))
	_put(cols[0], _block("Agora", _now(w, f)))
	_put(cols[1], _block("O lutador", _game(w, f)))
	_put(cols[1], _block("Fora do octógono", _life(w, f)))
	_put(cols[0], _clip(w, f))


static func _put(c: Container, x: Control) -> void:
	if x != null:
		c.add_child(x)


## Um bloco do programa: o título e as linhas que se aplicam a este atleta. Sem nenhuma, nem o título.
static func _block(title: String, lines: Array) -> Control:
	lines = lines.filter(func(x: Variant) -> bool: return x != null)
	if lines.is_empty():
		return null
	var v := UIKit.vbox(0)
	v.add_child(UIKit.section_header(I18n.t(title)))
	for l: Control in lines:
		v.add_child(l)
	return v


## Uma linha que abre uma folha com o bloco que `build` devolve.
func _topic(title: String, now: String, build: Callable, tint := Color(0, 0, 0, 0)) -> ProgrammeLine:
	return ProgrammeLine.make(I18n.t(title), now, UIManager.open_sheet.bind(build), tint)


const RATING_NAMES := ["Em pé", "Agarrada", "Físico"]


## O placar do atleta: o nível, as três médias e as últimas lutas.
func _board(w: GameWorld, f: Fighter) -> Control:
	var v := UIKit.vbox(UITokens.S2)
	var row := UIKit.hbox(UITokens.S4)
	row.name = "AthleteLiveRatings"
	var left := UIKit.vbox(2)
	left.custom_minimum_size.x = 124
	left.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	left.add_child(PosterLabel.make(str(f.level()), 124, UIColors.TEXT, 92.0))
	var move := Watch.movement(w, f)
	var moved := int(move.delta)
	if moved != 0 and int(move.weeks) > 0:
		left.add_child(UIKit.colored(I18n.t("%s em %d sem.") % [Fmt.signed(moved), int(move.weeks)], UIColors.GREEN if moved > 0 else UIColors.RED, "Small"))
	else:
		left.add_child(UIKit.label("Geral", "Small"))
	row.add_child(left)
	var bars := UIKit.vbox(12)
	bars.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bars.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for i in Fighter.GROUPS.size():
		var val := f.avg((Fighter.GROUPS[i] as Array)[1])
		var line := UIKit.hbox(12)
		var nm := UIKit.label(RATING_NAMES[i], "H3")
		nm.custom_minimum_size.x = 104
		line.add_child(nm)
		line.add_child(UIKit.meter(val))
		var num := UIKit.label(str(roundi(val)), "Value")
		num.custom_minimum_size.x = 34
		num.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		line.add_child(num)
		bars.add_child(line)
	row.add_child(bars)
	v.add_child(row)
	var last := AthleteKit.recent_results(w, f)
	if last != "":
		var form := UIKit.hbox(6)
		form.add_child(UIKit.label("Últimas lutas", "Muted"))
		form.add_child(UIKit.leader())
		for r in last:
			form.add_child(AthleteKit.result_square(r, 32))
		v.add_child(form)
	return v


## O que ele tem de melhor e de pior; a leitura inteira, área por área, numa folha.
func _strengths(w: GameWorld, f: Fighter) -> Control:
	var v := UIKit.vbox(UITokens.S1)
	var read := AthleteRead.full(w, f)
	v.add_child(ReadKit.columns(read))
	if read.pros.size() > AthleteRead.SHOW or read.cons.size() > AthleteRead.SHOW:
		var more := UIKit.button("Ver todos", "TextButton", UIManager.open_sheet.bind(ReadKit.areas.bind(read)))
		more.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		v.add_child(more)
	return v


## O que pede decisão nele, do mais urgente para o menos. A luta marcada já tem a linha dela.
func _todo(w: GameWorld, f: Fighter) -> Array:
	var out: Array = []
	for it: Dictionary in WeeklyReviewKit.Review.review(w, f).get("items", []):
		if String(it.route) in ["event", "org_event", "rivalidade"] and String(it.group) == "sport":
			continue
		var args: Dictionary = it.args
		var go := UIManager.push.bind(String(it.route), args)
		if String(it.route) == "fighter" and int(args.get("id", -1)) == f.id:
			go = _open_contract if String(args.get("tab", "")) == "contrato" else pick_section.bind(String(args.get("tab", "ficha")))
		out.append(ProgrammeLine.say(String(it.title), WeeklyReviewKit.verb(it), go, String(it.detail).replace("\n", " · "), UIColors.ORANGE if int(it.score) >= 85 else Color(0, 0, 0, 0)))
		if out.size() == 3:
			break
	return out


## Como ele está: a próxima luta, a última, a fase, a cabeça, o corpo e os cinturões.
func _now(w: GameWorld, f: Fighter) -> Array:
	var out: Array = []
	var b := w.bout(f.bout_id)
	var foe := w.fighter(b.other(f.id)) if b != null and b.status == "marcada" else null
	if foe != null:
		out.append(ProgrammeLine.make(I18n.t("Próxima luta"), "%s · %s" % [foe.short_name(), GameWorld.fight_date_text(b.week, false)], AthleteRoutes.open_agenda.bind(w, f, refresh)))
	elif not f.retired and DivisionDesk.return_card(w, f) != null:
		out.append(_topic("Volta a lutar", GameWorld.week_short(Matchmaker.free_from(w, f)), DivisionDesk.return_card.bind(w, f)))
	var past: Array = f.history if not f.history.is_empty() else PastFights.of(w, f)
	if not past.is_empty():
		var h: Dictionary = past.back()
		var say: String = {"V": "Venceu %s", "D": "Perdeu para %s", "E": "Empatou com %s"}.get(String(h.get("res", "")), "%s")
		out.append(ProgrammeLine.make(I18n.t("Última luta"), I18n.t(say) % String(h.get("opp_name", "")), _open_history))
	if f.streak >= 3 or f.streak <= -3:
		out.append(ProgrammeLine.make(I18n.t("Sequência"), Fmt.plural(absi(f.streak), "vitória", "vitórias") if f.streak > 0 else Fmt.plural(-f.streak, "derrota", "derrotas"), _open_history, UIColors.ORANGE if f.streak < 0 else Color(0, 0, 0, 0)))
	var rival := AthleteRead.rival(w, f)
	if not rival.is_empty():
		var o: Fighter = rival.f
		out.append(ProgrammeLine.make(I18n.t("Comparar"), I18n.t("com %s") % o.short_name(), DuelSheet.compare.bind(w, f, o, rival.get("bout"))))
	if not f.retired:
		out.append(CareerMoment.line(w, f))
		var health := CareerKit.health_word(w, f)
		if not health.is_empty():
			out.append(_topic("Saúde", String(health[0]), CareerKit.health_card.bind(w, f), health[1]))
		var tr := Morale.trend(w, f)
		out.append(_topic("Moral", Morale.label(f) + (", subindo" if tr > 0 else (", caindo" if tr < 0 else "")), _moral_card.bind(w, f), UIColors.ORANGE if Morale.tone(f) < 0 else Color(0, 0, 0, 0)))
		if w.is_user_fighter(f):
			var left := int(f.contract.get("fights", 0))
			out.append(ProgrammeLine.make(I18n.t("Contrato"), Fmt.plural(maxi(0, left), "luta", "lutas"), _open_contract, UIColors.RED if left <= 0 else (UIColors.ORANGE if left == 1 else Color(0, 0, 0, 0))))
			out.append(_plan_line(w, f))
		var road := _ufc_road(w, f)
		if not road.is_empty():
			out.append(_topic("Rumo ao UFC", String(road.label).replace("Pronto para o UFC", "Pronto").replace("Perto do UFC", "Perto").replace("Longe do UFC", "Longe"), _ufc_road_card.bind(w, f)))
		out.append(_rivals_line(w, f))
	out.append_array(_belts(w, f))
	return out


## Cada cinturão que ele tem ou teve, o lugar entre os melhores de todas as categorias e o Hall da Fama.
func _belts(w: GameWorld, f: Fighter) -> Array:
	var out: Array = []
	for it: Dictionary in BeltBook.summary(w, f):
		var text := String(it["text"])
		# Quem só disputou tem isso contado na Carreira.
		if text.begins_with("Disputou"):
			continue
		var bits := String(it["detail"]).split(" · ")
		var now := bits[1] if bits.size() > 1 and bits[0].begins_with("desde") else bits[0]
		var gold := bool(it["gold"])
		out.append(ProgrammeLine.make(text, now if now.length() <= 20 else "", UIManager.push.bind("history", {"tab": "campeoes", "div": f.division}), ChampBelt.GOLD if gold else Color(0, 0, 0, 0)))
	var pfp := Rankings.p4p_rank(w, f) if f.is_pro() and not f.retired else 0
	if pfp > 0:
		out.append(ProgrammeLine.make(I18n.t("Peso por peso"), "#%d" % pfp, UIManager.push.bind("rankings", {"div": "p4p", "sex": f.sex})))
	for award: Dictionary in w.hall:
		if int(award.get("id", -1)) == f.id:
			var honor := ProgrammeLine.make(I18n.t("Hall da Fama"), str(int(award.year)), UIManager.push.bind("legacy", {"tab": "hall"}), ChampBelt.GOLD)
			honor.name = "HallOfFame"
			out.append(honor)
			break
	return out


## Como ele luta, o corpo e até onde pode ir.
func _game(w: GameWorld, f: Fighter) -> Array:
	var out: Array = [
		_topic("Como luta", I18n.t(Archetype.name_of(Archetype.of(f))), _fight_card.bind(f)),
		_topic("Físico", "%s · %s" % [Fmt.height(f.height_cm), Fmt.kg(WeightPlan.walk_kg(f))], _athlete_card.bind(w, f))]
	if not f.retired:
		out.append(_topic("Potencial", _potential_word(w, f), _potential_card.bind(w, f)))
	if WeightPlan.can_talk(w, f):
		out.append(ProgrammeLine.make(I18n.t("Mudar de categoria"), Matchmaker.division_short(f.division), _talk_weight.bind(w, f)))
	if f.is_pro():
		var stats := ProgrammeLine.make("Fighter Stats", "", UIManager.push.bind("fighter_stats", {"id": f.id}))
		stats.name = "FighterStatsLink"
		out.append(stats)
	return out


## A pessoa: o jeito, a casa, a entrada na arena, a fama e os contratos.
func _life(w: GameWorld, f: Fighter) -> Array:
	var out: Array = []
	if _has_who(w, f):
		out.append(_topic("Quem é", Persona.label(f).get_slice(" · ", 0), _who_card.bind(w, f)))
	var team := w.team(f.team_id)
	out.append(_topic("Equipe", team.name if team != null else (I18n.t(Vida.path_name(f)) if f.retired else I18n.t("Sem equipe")), _bonds_card.bind(w, f)))
	out.append(_topic("Noite de luta", String(Signature.night(f).get("song", "")), _night_card.bind(f)))
	Repute.ensure(f)
	out.append(_topic("Reputação", Repute.image_label(f), CareerKit.repute_card.bind(w, f)))
	if f.is_pro():
		out.append(_topic("Redes e dinheiro", Social.followers_text(f), CareerKit.social_money_card.bind(w, f)))
	if not f.retired and not w.is_user_fighter(f):
		if w.is_president() and w.plays_ufc() and Promotions.expanded(w) and Promotions.on_roster(w, f):
			out.append(ProgrammeLine.make(I18n.t("Contrato"), CareerKit.deal_word(w, f), UIManager.push.bind("talentos", {"id": f.id})))
		else:
			out.append(_topic("Contrato", CareerKit.deal_word(w, f), _deal_card.bind(w, f)))
	return out


## A biografia como recorte de jornal; o toque abre a história inteira.
func _clip(w: GameWorld, f: Fighter) -> Control:
	var bio := Biography.of(w, f)
	var clip := NewsClip.of_words(w, f, String(bio.title), String(bio.lead), pick_section.bind("biografia"))
	clip.name = "BiographyTeaser"
	clip.find_child("Tap", true, false).name = "OpenBiography"
	return clip


# --- As folhas -------------------------------------------------------------------------------

func _deal_card(w: GameWorld, f: Fighter) -> Control:
	var v := UIKit.vbox(UITokens.S4)
	for x: Control in [CareerKit.promo_card(w, f), MarketKit.card(w, f, false, true)]:
		_put(v, x)
	return v


## 3.31: quem está fora do UFC vê o degrau em que está e o que falta para o contrato (UfcPath).
func _ufc_road(w: GameWorld, f: Fighter) -> Dictionary:
	if not Promotions.ready(w) or not f.is_pro() or Promotions.on_roster(w, f) or Rival.signed(f) or Leagues.signed(f) or not Promotions.has_division(w, f.division):
		return {}
	var st := UfcPath.status(w, f)
	return st if st.stage in ["pronto", "perto", "longe"] else {}


func _ufc_road_card(w: GameWorld, f: Fighter) -> Control:
	var st := _ufc_road(w, f)
	var card := UIKit.card("Card", UITokens.S1)
	card.add_child(UIKit.label("Rumo ao UFC", "Section"))
	card.add_child(UIKit.label(String(st.label), "H2", true))
	for m: String in st.missing:
		card.add_child(UIKit.label("Falta: " + m, "", true))
	for r: String in st.route:
		card.add_child(UIKit.label(r, "Small", true))
	return UIKit.card_panel(card)


## O atleta: de frente na balança e de lado na guarda da escola dele, vivo (balança, respira,
## pisca), e embaixo as medidas.
func _athlete_card(w: GameWorld, f: Fighter) -> Control:
	var body := UIKit.card("Card", UITokens.S1)
	body.add_child(UIKit.label("Físico", "Section"))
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
	facts.add_child(_fact("Forma física", "%d%%" % int(f.condition), Color(0, 0, 0, 0) if f.condition >= 90.0 else (UIColors.ORANGE if f.condition >= 70.0 else UIColors.RED)))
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


func _has_who(w: GameWorld, f: Fighter) -> bool:
	return not f.traits.is_empty() or not Bio.gift(f).is_empty() or Bio.heritage(f) != "" \
		or (not RealWorld.is_real_fighter(f) and not History.is_legend(w, f))


## Quem ele é, de relance: a formação, o dom raro, a família e o temperamento. A história está na Biografia.
func _who_card(w: GameWorld, f: Fighter) -> Control:
	var card := UIKit.card("Card", UITokens.S2)
	card.add_child(UIKit.label("Quem é", "Section"))
	if History.is_legend(w, f) and (f.retired or f.titles_won > 0):
		card.add_child(UIKit.label("Lenda da liga" if f.retired else ("Ex-campeã" if f.is_female() else "Ex-campeão"), "H2"))
	if not RealWorld.is_real_fighter(f) and not History.is_legend(w, f):
		card.add_child(_told("Formação", FighterGenerator.formation(f)))
	var her := Bio.heritage(f)
	if her != "":
		card.add_child(_told("Família", her))
	var g := Bio.gift(f)
	if not g.is_empty():
		card.add_child(_told(String(g.get("name", "")), String(g.get("desc", ""))))
	for t: String in f.traits:
		card.add_child(_told(Persona.name_of(t), Persona.desc_of(t)))
	return UIKit.card_panel(card)


## Uma característica contada: o nome e o que ela quer dizer.
static func _told(name_: String, text: String) -> Control:
	var v := UIKit.vbox(0)
	v.add_child(UIKit.label(name_, "H3"))
	if text != "":
		v.add_child(UIKit.label(text, "Small", true))
	return v


## Como ele luta: o jeito em pé e no chão, os golpes que são dele, a escola de onde veio e os atributos.
func _fight_card(f: Fighter) -> Control:
	var card := UIKit.card("Card", UITokens.S2)
	card.add_child(UIKit.label(Archetype.name_of(Archetype.of(f)), "Section", true))
	var tendency := Evidence.description(Evidence.summary(world(), f))
	if tendency != "":
		card.add_child(UIKit.label(tendency, "", true))
	# A frase escrita à mão só existe em português: nos outros idiomas vale a do jeito de lutar.
	var line := OwnStyle.stand_line(f)
	if not I18n.is_pt() and I18n.t(line) == line:
		line = OwnStyle.stand_line(f, true)
	card.add_child(_told(OwnStyle.stand_name(f), line))
	var mat: Array = []
	for part: String in OwnStyle.mat_name(f).split(" · ", false):
		mat.append(I18n.t(part))
	if not mat.is_empty():
		card.add_child(_told("Na luta agarrada", ", ".join(PackedStringArray(mat))))
	var sig := _signature_strikes(f)
	if not sig.is_empty():
		card.add_child(_told("Golpes marcantes", ", ".join(PackedStringArray(sig))))
	var series := PackedStringArray()
	for combo: Dictionary in (OwnStyle.card(f)["combos"] as Array).filter(func(c: Dictionary) -> bool: return (c["s"] as Array).size() > 1).slice(0, 2):
		var words := String(combo["name"])
		series.append(words.substr(0, 1).to_upper() + words.substr(1) + ".")
	if not series.is_empty():
		card.add_child(_told("Combinações", " ".join(series)))
	card.add_child(_told(Styles.describe(f), String(Styles.base(f.base).get("desc", ""))))
	for t: Array in Styles.trait_list(f):
		card.add_child(_told(String(t[0]), String(t[1])))
	var p := Archetype.profile(f)
	var fav := func(d: Dictionary, n: int, info: Callable) -> String:
		var ks := d.keys()
		ks.sort_custom(func(x: String, y: String) -> bool: return float(d[x]) > float(d[y]))
		var names: Array = []
		for k: String in ks.slice(0, n):
			names.append(String(info.call(k).get("name", k)))
		return ", ".join(names)
	card.add_child(_told("Quedas", fav.call(p["td"], 2, Styles.takedown)))
	card.add_child(_told("Finalizações", fav.call(p["subs"], 3, Styles.sub)))
	var box := UIKit.vbox(UITokens.S3)
	box.add_child(UIKit.as_sheet(UIKit.card_panel(card)))
	box.add_child(FightKit.attr_card(f))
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


func _rivals_line(w: GameWorld, f: Fighter) -> Control:
	var list := Rivalry.of(w, f)
	if list.is_empty() and _belt_notes(w, f).is_empty():
		return null
	if list.is_empty():
		return _topic("Fila do cinturão", "", _rivals_card.bind(w, f), UIColors.GOLD)
	var first: Fighter = list[0][0]
	return _topic("Rivais", first.short_name() if list.size() == 1 else I18n.t("%s e mais %d") % [first.short_name(), list.size() - 1], _rivals_card.bind(w, f))


## O que a liga sinalizou para quem está perto do cinturão: a vez na fila, o interino, a unificação.
func _belt_notes(w: GameWorld, f: Fighter) -> Array:
	if w.is_interim(f):
		return ["%s interin%s: a próxima luta é a unificação contra o campeão." % ["Campeã" if f.is_female() else "Campeão", "a" if f.is_female() else "o"]]
	if w.rank_of(f) == 0:
		var it := Titles.interim_of(w, f.division)
		if it != null:
			return ["Há campeão interino na categoria (%s): a próxima defesa é a unificação." % it.display_name()]
		if Titles.champion_out(w, f.division) != "":
			return ["Fora de combate: a liga pode criar um cinturão interino."]
	elif Matchmaker.shot_promised(w, f):
		var champ := w.fighter(int(w.champions.get(f.division, -1)))
		return ["A liga sinalizou a próxima disputa de cinturão para %s, contra %s. Vale esperar a proposta em vez de aceitar outra luta." % [f.short_name(), champ.display_name() if champ != null else "o campeão"]]
	return []


## Rivais: quem tem história com ele e por quê.
func _rivals_card(w: GameWorld, f: Fighter) -> Control:
	var rivals := Rivalry.of(w, f)
	var notes := _belt_notes(w, f)
	var card := UIKit.card("Card", UITokens.S1)
	card.add_child(UIKit.label("Rivais e cinturão" if not notes.is_empty() else "Rivais", "Section"))
	for n: String in notes:
		card.add_child(UIKit.label(n, "", true))
	for it2: Array in rivals.slice(0, 5):
		var o: Fighter = it2[0]
		var e: Dictionary = it2[1]
		var heat := float(e.get("heat", 0.0))
		var series := preload("res://scripts/systems/rival_series.gd").read(w, f, o)
		var h2h := "" if series.history.is_empty() else String(series.score)
		var line := "%s · %s" % [Rivalry.label(heat), String(e.get("why", "eles têm história"))]
		if series.history.size() >= 2:
			line = "%s · %s" % [series.title, series.line]
		card.add_child(FightKit.fighter_row(w, o, UIManager.push.bind("rivalidade", {"a": f.id, "b": o.id}), line, UIColors.ORANGE if heat >= Rivalry.NAMED else Color(0, 0, 0, 0), h2h))
	return UIKit.card_panel(card)


## Moral: o humor de hoje, o que pesa, o que mexeu nas últimas semanas e, na equipe do jogador,
## a conversa.
func _moral_card(w: GameWorld, f: Fighter) -> Control:
	var card := UIKit.card("Card", UITokens.S1)
	var mine := w.is_user_fighter(f)
	card.add_child(UIKit.label(Morale.label(f), "Section"))
	card.add_child(UIKit.meter(f.morale))
	if Morale.tone(f) != 0:
		card.add_child(UIKit.label(Morale.effect_text(f), "", true))
	if mine:
		if not f.promise.is_empty():
			card.add_child(UIKit.label("Promessa em aberto: luta marcada em até %s." % Fmt.plural(maxi(0, int(f.promise.get("until", w.week)) - w.week), "semana", "semanas"), "Small", true))
		if w.week < f.push_until:
			card.add_child(UIKit.label("Cobrança em curso: treina mais forte por %s." % Fmt.plural(f.push_until - w.week, "semana", "semanas"), "Small", true))
	var fs := Morale.factors(w, f)
	if not fs.is_empty():
		card.add_child(UIKit.gap(UITokens.S1))
		card.add_child(UIKit.label("O que pesa", "H2"))
		for it: Array in fs:
			var v := int(round(float(it[1])))
			if v != 0:
				card.add_child(UIKit.kv(String(it[0]), Fmt.signed(v), UIColors.GREEN if v > 0 else UIColors.RED))
	if not f.mood_log.is_empty():
		card.add_child(UIKit.gap(UITokens.S1))
		card.add_child(UIKit.label("Últimas semanas", "H2"))
		for i in range(f.mood_log.size() - 1, maxi(-1, f.mood_log.size() - 4), -1):
			var e: Array = f.mood_log[i]
			card.add_child(UIKit.kv("%s, %s" % [String(e[2]), w.weeks_from_now(int(e[0]))], Fmt.signed(int(e[1])), UIColors.GREEN if int(e[1]) > 0 else UIColors.RED))
	if mine:
		var wait := Morale.talk_wait(w, f)
		if wait > 0:
			card.add_child(UIKit.label("Nova conversa em %s" % Fmt.plural(wait, "semana", "semanas"), "Small"))
		else:
			card.add_child(UIKit.gap(UITokens.S1))
			card.add_child(UIKit.button("Conversar", "InkButton", _swap.bind(TalkSheet.open.bind(w, f, refresh))))
	return UIKit.card_panel(card)


## Fecha a folha aberta e abre a próxima no lugar dela.
func _swap(next: Callable) -> void:
	UIManager.close_modal()
	next.call()


## Plano de carreira (CareerPlan): a meta de doze meses, onde ele está e quanto falta. Sem plano, a linha já abre a
## escolha.
func _plan_line(w: GameWorld, f: Fighter) -> Control:
	if CareerPlan.active(f):
		var ok := CareerPlan.on_track(w, f)
		return _topic("Plano de carreira", "Em dia" if ok else "Atrasado", _plan_card.bind(w, f), Color(0, 0, 0, 0) if ok else UIColors.ORANGE)
	return ProgrammeLine.make(I18n.t("Plano de carreira"), I18n.t("Combinar"), PlanSheet.open.bind(w, f, refresh))


func _plan_card(w: GameWorld, f: Fighter) -> Control:
	var card := UIKit.card("Card", UITokens.S1)
	card.add_child(UIKit.label(CareerPlan.title(w, String(f.plan["g"])), "Section", true))
	card.add_child(UIKit.meter(CareerPlan.progress(w, f) * 100.0))
	card.add_child(UIKit.kv("Agora", CareerPlan.status_text(w, f)))
	card.add_child(UIKit.kv("Prazo", "%s (%s)" % [Fmt.plural(CareerPlan.weeks_left(w, f), "semana", "semanas"), GameWorld.week_short(int(f.plan["e"]))]))
	return UIKit.card_panel(card)


func _potential_word(w: GameWorld, f: Fighter) -> String:
	var est := Scouting.estimate(w, f)
	if bool(est.get("none", false)):
		return I18n.t("Desconhecido")
	var lo := StarsView.from_value(float(est["lo"]))
	var hi := StarsView.from_value(float(est["hi"]))
	var say := func(v: float) -> String: return str(int(v)) if is_equal_approx(v, roundf(v)) else Fmt.dec(v, 1)
	return I18n.t("%s estrelas") % say.call(hi) if is_equal_approx(lo, hi) else I18n.t("%s a %s estrelas") % [say.call(lo), say.call(hi)]


## Potencial: a faixa de estrelas que a equipe enxerga, o relatório em frases e o olheiro.
func _potential_card(w: GameWorld, f: Fighter) -> Control:
	var card := UIKit.card("Card", UITokens.S1)
	var mine := w.is_user_fighter(f)
	var est := Scouting.estimate(w, f)
	card.add_child(UIKit.label("Potencial", "Section"))
	if bool(est.get("none", false)):
		card.add_child(UIKit.label("Teto desconhecido", "", true))
		if not w.is_president():
			card.add_child(UIKit.button("Contratar um olheiro", "InkButton", func(): UIManager.switch_area("market")))
		return UIKit.card_panel(card)
	var stv := StarsView.new()
	stv.star_size = 40
	stv.stars = StarsView.from_value(float(est["lo"]))
	var up := StarsView.from_value(float(est["hi"]))
	stv.upper_stars = up if up > stv.stars else -1.0
	card.add_child(stv)
	card.add_child(UIKit.kv("O quanto %s conhece" % ("a casa" if mine else "o olheiro"), Fmt.percent(float(est["known"]))))
	for line: String in Scouting.report_lines(w, f):
		card.add_child(UIKit.label(line, "", true))
	if mine:
		return UIKit.card_panel(card)
	var job := Scouting.job_of(w, f)
	if not job.is_empty():
		card.add_child(UIKit.label("Olheiro observando: relatório em %s." % Fmt.plural(int(job["left"]), "semana", "semanas"), "", true))
		card.add_child(UIKit.meter(100.0 * float(int(job["total"]) - int(job["left"])) / float(job["total"])))
		return UIKit.card_panel(card)
	var why := Scouting.block_reason(w, f)
	if why == "":
		card.add_child(UIKit.label("A viagem do olheiro custa %s e o relatório chega em %s." % [Fmt.money(Scouting.cost_for(w, f)), Fmt.plural(Scouting.weeks_for(w, f), "semana", "semanas")], "Small", true))
		card.add_child(UIKit.button("Mandar observar", "InkButton", func():
			UIManager.close_modal()
			var err := Scouting.assign(w, f)
			if err != "":
				UIManager.toast(err, UIColors.RED)
			else:
				UIManager.toast("O olheiro viaja para ver %s. O relatório chega em %s." % [f.short_name(), Fmt.plural(Scouting.weeks_for(w, f), "semana", "semanas")], UIColors.GREEN)
				GameManager.save_now()
			UIManager.refresh_chrome()
			refresh()))
	elif not f.retired:
		card.add_child(UIKit.label(why, "Small", true))
	return UIKit.card_panel(card)


## Noite de luta (1.73): a música de entrada, o jeito na encarada, a comemoração e a frase de sempre
## (Signature.night, o mesmo que o palco faz na luta).
func _night_card(f: Fighter) -> Control:
	var n := Signature.night(f)
	var card := UIKit.card("Card", UITokens.S1)
	card.add_child(UIKit.label("Noite de luta", "Section"))
	card.add_child(CareerMoment.quote(String(n["phrase"])))
	card.add_child(UIKit.kv("Música de entrada", Walkout.song_line(n)))
	for r: Control in CareerKit.signature_rows(f):
		card.add_child(r)
	card.add_child(UIKit.gap(UITokens.S1))
	card.add_child(UIKit.button("Trocar música", "InkButton", _swap.bind(SongPicker.open.bind(f, refresh))))
	card.add_child(UIKit.button("Entrada e comemoração", "GhostButton", _swap.bind(WhoSheet.edit.bind("noite", f, world()))))
	return UIKit.card_panel(card)


## Os laços: equipe e treinador, família no MMA, companheiros, conterrâneos e as casas por onde passou.
func _bonds_card(w: GameWorld, f: Fighter) -> Control:
	var card := UIKit.card("Card", UITokens.S1)
	var t := w.team(f.team_id)
	card.add_child(UIKit.label(t.name if t != null else I18n.t("Sem equipe"), "Section", true))
	if t != null and not f.retired:
		var coach := Vida.head_coach(w, t)
		if coach != "":
			card.add_child(UIKit.kv("Treinador", coach))
		card.add_child(ProgrammeLine.make(I18n.t("Ver a academia"), "", UIManager.push.bind("academias", {"gym": t.name})))
	if f.retired and Vida.path_name(f) != "":
		card.add_child(UIKit.label("Hoje: %s" % Vida.path_name(f).to_lower() + ((" (%s)" % String(f.vida["gym"])) if String(f.vida.get("path", "")) == "academia" and f.vida.has("gym") else ""), "H3", true))
	if not MirrorWorld.is_mirror(w):
		for stint: Dictionary in RealGyms.links(w, f):
			if stint.kind == "base" and t == RealGyms.team_for(w, stint.gym):
				continue
			card.add_child(ProgrammeLine.make(String(stint.gym), String(stint.date), UIManager.push.bind("academias", {"gym": stint.gym})))
	var people: Array = []
	for s: Fighter in Vida.siblings(w, f):
		people.append([s, "Irmã" if s.is_female() else "Irmão"])
	for o: Fighter in Vida.teammates(w, f).slice(0, 3):
		if not Vida.are_siblings(f, o):
			people.append([o, "Equipe"])
	for o: Fighter in Vida.countrymen(w, f, 2):
		people.append([o, Bio.region(f) if Bio.region(f) != "" else "Conterrâneo"])
	for it: Array in people:
		var o: Fighter = it[0]
		card.add_child(FightKit.fighter_row(w, o, UIManager.push.bind("fighter", {"id": o.id}), "%s · %s" % [String(it[1]), o.record_text()]))
	var teams := CareerKit.teams_card(w, f)
	if teams != null:
		card.add_child(teams)
	return UIKit.card_panel(card)


# --- Carreira --------------------------------------------------------------------------------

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
		sc.scroll_vertical += roundi(list.global_position.y - sc.global_position.y) - UITokens.H_TAB - UITokens.S2


func _carreira(w: GameWorld, f: Fighter, c: VBoxContainer) -> void:
	c.add_child(_record_card(w, f))
	c.add_child(_fights_block(w, f))
	_put(c, TriviaKit.records(w, f))
	_put(c, CareerKit.past_rivals_card(w, f))
	if f.is_pro():
		c.add_child(_marks_card(w, f))


## O cartel numa tabela (como ele vence e como perde) e o que mais vale saber da carreira.
func _record_card(w: GameWorld, f: Fighter) -> Control:
	var v := UIKit.vbox(0)
	var r := f.record
	if f.is_pro():
		var grid := GridContainer.new()
		grid.columns = 5
		grid.add_theme_constant_override(&"h_separation", 8)
		grid.add_theme_constant_override(&"v_separation", 4)
		for head: String in ["", "Total", "KO/TKO", "Finaliz.", "Decisão"]:
			var hl := UIKit.label(head, "Caps")
			hl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			hl.size_flags_stretch_ratio = 1.5 if head == "" else 1.0
			hl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			grid.add_child(hl)
		for side: Array in [["Vitórias", "w"], ["Derrotas", "l"]]:
			grid.add_child(UIKit.label(String(side[0]), "H3"))
			for key: String in ["%s", "ko_%s", "sub_%s", "dec_%s"]:
				var n := UIKit.label(str(int(r.get(key % side[1], 0))), "Stat")
				n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
				if key != "%s":
					n.add_theme_color_override(&"font_color", UIColors.MUTED)
				grid.add_child(n)
		v.add_child(grid)
		v.add_child(UIKit.gap(UITokens.S2))
	var draws := int(r.get("d", 0))
	if draws > 0:
		v.add_child(UIKit.kv("Empates", str(draws)))
	if not RealWorld.is_real_fighter(f):
		if f.is_pro():
			v.add_child(UIKit.kv(I18n.t("Vitórias no 1º round"), str(AthleteKit.first_round_wins(w, f))))
		v.add_child(UIKit.kv("Cartel amador", "%d-%d" % [int(f.amateur.get("w", 0)), int(f.amateur.get("l", 0))]))
	# 3.31: cada cinturão com a categoria, o que ele tem hoje primeiro (ver BeltBook).
	for it: Dictionary in BeltBook.summary(w, f):
		var won := _told(String(it["text"]), String(it["detail"]))
		if bool(it["gold"]):
			(won.get_child(0) as Label).add_theme_color_override(&"font_color", ChampBelt.GOLD)
		v.add_child(won)
	for mv: String in WeightPlan.moves_lines(w, f):
		v.add_child(UIKit.label(mv, "Small", true))
	for hn: String in Legacy.honors(w, f):
		v.add_child(ProgrammeLine.say(hn, "", UIManager.push.bind("legacy", {"tab": "hall" if hn.begins_with("Hall") else "premios"})))
	var journey := Evidence.journey(Evidence.summary(w, f))
	if journey != "":
		v.add_child(UIKit.label(journey, "Small", true))
	var lately := FightJourney.recent(f, w.week + 1)
	if lately.count > 0:
		v.add_child(UIKit.kv(I18n.t("Últimas 26 semanas"), I18n.t("%s, %s min") % [Fmt.plural(lately.count, "luta", "lutas"), str(lately.minutes).replace(".", ",")]))
	# Quando ele quer lutar de novo, e por que parou se parou (Ritmo).
	var plan := Ritmo.frase(w, f) if Promotions.on_roster(w, f) and not w.is_user_fighter(f) else ""
	if plan != "":
		v.add_child(UIKit.label(plan, "Small", true))
	if f.last_fight_week > -900 and w.week - f.last_fight_week >= 35 and not f.retired:
		v.add_child(UIKit.colored(I18n.t("%d semanas sem lutar. Pode levar um round para recuperar o ritmo.") % (w.week - f.last_fight_week), UIColors.ORANGE, "Small", true))
	return v


## As lutas dele, da mais nova para a mais antiga: as do jogo e, depois, as de antes (PastFights).
func _fights_block(w: GameWorld, f: Fighter) -> Control:
	var box := UIKit.vbox(0)
	box.name = "FightHistory"
	var past := PastFights.of(w, f)
	var all: Array = []
	for i in range(f.history.size() - 1, -1, -1):
		all.append(f.history[i])
	for i in range(past.size() - 1, -1, -1):
		all.append(past[i])
	var taped: bool = f.history.any(func(item: Dictionary) -> bool:
		var b := w.bout(int(item.get("bout", -1)))
		return b != null and not b.reel.is_empty())
	box.add_child(UIKit.section_header("Lutas (%d)" % all.size() if not all.is_empty() else "Lutas", "CagePulse TV" if taped else "", UIManager.push.bind("highlights", {"athlete": f.id})))
	if all.is_empty():
		box.add_child(UIKit.label("Ainda não lutou como profissional.", "Muted", true))
		return box
	var shown := all.size() if _all_fights else mini(all.size(), 8)
	for i in shown:
		box.add_child(_fight_row(w, all[i]))
	if all.size() > shown:
		var more := UIKit.button("Ver as %d lutas" % all.size(), "TextButton", func():
			_all_fights = true
			refresh())
		more.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		box.add_child(more)
	return box


## Uma luta: a letra do resultado, o adversário em letra de cartaz, a data, o evento e como acabou.
func _fight_row(w: GameWorld, hst: Dictionary) -> Control:
	var h := UIKit.hbox(UITokens.S2)
	var mark := AthleteKit.result_square(String(hst["res"]), 40)
	h.add_child(mark)
	var v := UIKit.vbox(2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var top := UIKit.hbox(UITokens.S2)
	var who := NamePlate.of(String(hst["opp_name"]), 25 if AppSettings.only_3d() else 28, 92.0)
	who.accessibility_name = String(hst["opp_name"])
	top.add_child(who)
	var date := ArchiveRoutes.Directory.stamp(hst.event_date) if hst.has("event_date") else GameWorld.fight_date_text(int(hst.week), true).trim_prefix("sáb, ")
	var when := UIKit.label(date, "Small")
	top.add_child(when)
	v.add_child(top)
	# 3.31: a etiqueta diz qual cinturão (categoria, interino, BMF): a disputa numa categoria
	# vizinha não se confunde com as defesas na dele.
	var belt := BeltBook.tag(w, hst)
	var line := AthleteKit.rtm_line(hst)
	if hst.get("past", false) and not hst.get("real", false) and int(hst.get("tier", 0)) < 2 and RealWorld.is_real(w):
		line += " · " + I18n.t("Reconstituição")
	var how := UIKit.label(line, "Small", true)
	how.add_theme_color_override(&"font_color", UIColors.TEXT)
	v.add_child(how)
	var ev := RealOrgs.history_title(w, hst)
	if ev != "" or belt != "":
		var el := UIKit.label(" · ".join(PackedStringArray([ev, I18n.t(belt)].filter(func(x: String) -> bool: return x != ""))), "Small", true)
		el.name = "FightEventTitle"
		if belt != "":
			el.add_theme_color_override(&"font_color", ChampBelt.GOLD)
		v.add_child(el)
	var b := w.bout(int(hst.get("bout", -1)))
	if b != null and not b.reel.is_empty():
		v.add_child(UIKit.label("CagePulse TV", "Small"))
	h.add_child(v)
	var oid := int(hst["opp"])
	var open: Callable = ArchiveRoutes.from_history.bind(w, _f, hst) if oid < 0 or w.fighter(oid) == null else UIManager.push.bind("fighter", {"id": oid})
	if b != null and (b.result.has("damage") or not b.reel.is_empty()):
		open = _fight_sheet.bind(w, hst, b, open)
	var link := UIKit.tap_row(h, open)
	var tap := link.find_child("Tap", true, false) as Button
	tap.accessibility_name = String(hst.opp_name)
	who.watch(tap)
	return link


## Uma luta guardada no jogo: a gravação, o mapa de danos, os números dele na noite e o adversário.
func _fight_sheet(w: GameWorld, hst: Dictionary, b: Bout, foe: Callable) -> void:
	var v := UIKit.vbox(UITokens.S1)
	v.custom_minimum_size.x = 540
	v.add_child(UIKit.label(String(hst["opp_name"]), "Title", true))
	v.add_child(UIKit.label(AthleteKit.rtm_line(hst), "", true))
	var nums := CareerStats.bout_line(hst)
	if nums != "":
		v.add_child(UIKit.label(nums, "Small", true))
	v.add_child(UIKit.gap(UITokens.S1))
	if not b.reel.is_empty():
		v.add_child(ProgrammeLine.make("CagePulse TV", I18n.t("Rever a luta"), UIManager.push.bind("replay", {"bout": b.id})))
	if b.result.has("damage"):
		v.add_child(ProgrammeLine.make(I18n.t("Mapa de danos"), "", _swap.bind(DamageMap.show_report.bind(w, b, b.result["damage"]))))
	v.add_child(ProgrammeLine.make(I18n.t("Ver o adversário"), "", _swap.bind(foe)))
	UIManager.show_modal(v, true)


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


# --- Números ---------------------------------------------------------------------------------

## As técnicas, os atributos, as médias por luta, a evolução e as notas.
func _numbers(w: GameWorld, f: Fighter, c: VBoxContainer) -> void:
	c.add_child(_skills(w, f))
	c.add_child(FightKit.attr_card(f))
	_put(c, AthleteKit.stats_sheet(w, f))
	if f.is_pro():
		c.add_child(ProgrammeLine.make("Fighter Stats", I18n.t("Lugar entre todos"), UIManager.push.bind("fighter_stats", {"id": f.id})))
	c.add_child(_evolution_card(w, f))
	_put(c, CareerKit.scores_card(f))
	_put(c, CareerKit.attr_log_card(w, f))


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
		var keys := tr.keys()
		keys.sort_custom(func(x: String, y: String) -> bool: return int(tr[x]) > int(tr[y]))
		# Os que mais subiram e os que mais caíram (a lista inteira vira parede de texto).
		var ups: Array = keys.filter(func(k: String) -> bool: return int(tr[k]) > 0).slice(0, 4)
		var downs: Array = keys.filter(func(k: String) -> bool: return int(tr[k]) < 0)
		downs = downs.slice(maxi(0, downs.size() - 3))
		card.add_child(UIKit.label(I18n.t("Nos últimos %s") % Fmt.plural(months, "mês", "meses"), "H2"))
		var list: Array = []
		for k: String in ups + downs:
			var d := int(tr[k])
			list.append([String(Fighter.ATTR_NAMES.get(k, k)), Fmt.signed(d), UIColors.GREEN if d > 0 else UIColors.RED])
		card.add_child(DuelSheet.facts(list))
	elif w.is_user_fighter(f) or w.is_followed(f):
		card.add_child(UIKit.label("Sem mudança nos últimos três meses.", "Muted", true))
	return UIKit.card_panel(card)


## Nota em repouso e referência da categoria no momento da consulta.
func _skills(w: GameWorld, f: Fighter) -> Control:
	var card := UIKit.card("Card", UITokens.S2)
	card.add_child(UIKit.label(I18n.t("Técnicas de luta"), "Section"))
	card.add_child(UIKit.segment([["0", "Em pé"], ["1", "Clinch e quedas"], ["2", "Chão"]], str(_skill_group), func(k: String):
		_skill_group = int(k)
		refresh()))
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
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(title)
		if not rivals.is_empty():
			var delta := roundi(score) - roundi(average)
			line.add_child(UIKit.colored(Fmt.signed(delta), UIColors.GREEN if delta > 0 else (UIColors.RED if delta < 0 else UIColors.MUTED), "Small"))
		var value := UIKit.label(str(roundi(score)), "Value")
		value.custom_minimum_size.x = 40
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		line.add_child(value)
		var item := UIKit.vbox(4)
		item.add_child(line)
		var bar := UIKit.meter(score)
		if not rivals.is_empty():
			# O risco marca a média dos quinze do ranking.
			bar.draw.connect(func():
				var x := roundf(bar.size.x * average / 100.0)
				bar.draw_rect(Rect2(x - 2, -5, 4, bar.size.y + 10), UIColors.BG)
				bar.draw_rect(Rect2(x - 1, -5, 2, bar.size.y + 10), UIColors.TEXT))
		item.add_child(bar)
		card.add_child(item)
	if _skill_group == 0 and not _replies(f).is_empty():
		card.add_child(_topic("Contragolpes", ", ".join(_replies(f).map(func(it: Array) -> String: return I18n.t(String(it[0]))).slice(0, 2)), _replies_card.bind(f)))
	return UIKit.card_panel(card)


## O golpe que devolve em cada distância, por escola: [escola, [golpe de longe, de média, de perto]].
func _replies(f: Fighter) -> Array:
	var out: Array = []
	var names: Dictionary = Styles.profile(f).names
	for school: String in [f.base, f.base2]:
		if school == "":
			continue
		var codes: Array = Styles.base(school).get("answers", [])
		if codes.size() == 3:
			out.append([String(Styles.base(school).name), codes.map(func(code: String) -> String: return I18n.t(String(names.get(code, String(FightEngine.STRIKE_NAMES.get(code, "um golpe")).split(" ", true, 1)[1]))))])
	return out


func _replies_card(f: Fighter) -> Control:
	var v := UIKit.vbox(UITokens.S2)
	v.add_child(UIKit.label(I18n.t("Contragolpes"), "Title"))
	for it: Array in _replies(f):
		v.add_child(UIKit.label(I18n.t(String(it[0])), "H2"))
		v.add_child(DuelSheet.facts([["De longe", it[1][0]], ["Na média distância", it[1][1]], ["De perto", it[1][2]]]))
	return v


# --- Treino ----------------------------------------------------------------------------------

## O camp da próxima luta e o treino de todo dia. Cada escolha é uma linha com o que vale agora; tocar abre as opções,
## com o que cada uma faz.
func _treino(w: GameWorld, f: Fighter, c: VBoxContainer) -> void:
	if not Camp.contact_ok(f):
		var note := I18n.t("Treino leve, sem contato, durante a suspensão médica.") if f.injury.is_empty() else I18n.t("Treino interrompido durante a recuperação da lesão.")
		c.add_child(DuelSheet.warn(note + " " + I18n.t("As escolhas de intensidade e sparring valem após a liberação.")))
	var box: BoxContainer = UIKit.hbox(UITokens.S6) if content_width() >= 760.0 else UIKit.vbox(UITokens.S4)
	for part: Control in ([_camp(w, f), _routine(w, f)] if Camp.bout_of(w, f) != null else [_routine(w, f)]):
		part.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		part.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		box.add_child(part)
	c.add_child(box)


func _choice(title: String, now: String, items: Array, current: String, cb: Callable, tint := Color(0, 0, 0, 0)) -> ProgrammeLine:
	return ProgrammeLine.make(I18n.t(title), now, PickSheet.explain.bind(title, items, current, func(k: String):
		cb.call(k)
		GameManager.save_now()
		refresh()), tint)


## Camp: as semanas antes da luta marcada. Foco, onde treinar, sparring e o que isso rende na noite.
func _camp(w: GameWorld, f: Fighter) -> Control:
	var b := Camp.bout_of(w, f)
	var o := w.fighter(b.other(f.id))
	var ev := w.event(b.event_id)
	var cp := Camp.ensure(w, f)
	var team := w.user_team()
	var v := UIKit.vbox(0)
	v.add_child(UIKit.section_header(I18n.t("Camp contra %s") % o.short_name()))
	var pts := float(cp.get("pts", 0.0))
	var left := Camp.weeks_left(w, f)
	var proj := minf(100.0, pts + Camp.week_gain(w, f, team) * left)
	v.add_child(_camp_board(w, f, pts, proj, left))
	v.add_child(UIKit.gap(UITokens.S2))
	var focus := String(cp.get("focus", "plano"))
	var items: Array = []
	for k: String in Camp.FOCUS_ORDER:
		items.append([k, String(Camp.FOCUS[k]["name"]), String(Camp.FOCUS[k]["help"])])
	v.add_child(_choice("Foco", I18n.t(String(Camp.FOCUS[focus]["name"])), items, focus, func(k: String): cp["focus"] = k))
	var places: Array = []
	for k: String in Camp.PLACE_ORDER:
		var pd: Dictionary = Camp.PLACES[k]
		var sub := "Técnicos da casa, nível %d. De graça." % int(round(Morale.gym_quality(w, team)))
		if k != "casa":
			var teach: PackedStringArray = []
			for a: String in (pd["bonus"] as Dictionary):
				teach.append(String(Fighter.ATTR_NAMES.get(a, a)).to_lower().replace("qi de luta", "QI de luta"))
			sub = "%s, %s por semana. Técnicos %d, ensina %s." % [String(pd["where"]).get_slice(",", 1).strip_edges(), Fmt.money(Camp.away_cost(w, f, k)), int(pd["q"]), ", ".join(teach)]
		places.append([k, String(pd["name"]), sub])
	var here := Camp.place_of(cp)
	v.add_child(_choice("Onde", Camp.place_name(here), places, here, func(k: String): cp["place"] = k))
	var tip := Camp.suggest_place(f, o, focus)
	if here != tip and tip != "casa":
		v.add_child(UIKit.label("Para este foco e este adversário, o técnico indica: %s." % Camp.place_name(tip), "Small", true))
	var mates := Camp.partner_options(w, f, o)
	if not mates.is_empty():
		var now := Camp.partner(w, f)
		var list: Array = [["-1", "Ninguém", ""]]
		for m: Fighter in mates.slice(0, 4):
			var fit := Camp.partner_fit(m, o)
			list.append([str(m.id), m.short_name(), "Forma %+d%% por semana%s." % [int(round((fit - 1.0) * 100.0)), ". Luta parecido com %s" % o.short_name() if fit >= 1.12 else ""]])
		v.add_child(_choice("Parceiro da casa", now.short_name() if now != null else I18n.t("Ninguém"), list, str(now.id) if now != null else "-1", func(k: String): cp["partner"] = int(k)))
	if Camp.contact_ok(f):
		var hired := bool(cp.get("spar", false))
		v.add_child(_choice("Sparring", I18n.t("Contratado") if hired else I18n.t("Só os da casa"), [["0", "Só os da casa", "De graça."],
			["1", "Contratado", "%s por semana. Imitam %s: a forma vem 20%% mais rápido, com pequeno risco de lesão." % [Fmt.money(Camp.spar_cost(w, f)), o.short_name()]]], "1" if hired else "0", func(k: String): cp["spar"] = k == "1"))
	var light := bool(cp.get("taper", true))
	v.add_child(_choice("Fim do camp", I18n.t("Treino leve") if light else I18n.t("Manter o ritmo"), [["1", "Treino leve", "Nas duas últimas semanas ele descansa o corpo e chega inteiro."],
		["0", "Manter o ritmo", "Ganha mais forma até o fim, mas chega mais cansado."]], "1" if light else "0", func(k: String): cp["taper"] = k == "1"))
	if ev != null:
		var route := FightJourney.forecast(w, f, b)
		var details := FightJourney.summary(route)
		if route.can_adapt and left > 0:
			v.add_child(_choice(I18n.t("Viagem para %s") % ev.city, I18n.t("7 dias antes") if route.early else I18n.t("Na semana"), [["0", "Na semana", details],
				["1", "7 dias antes", I18n.t("Chegar antes reduz o desgaste. A hospedagem custa %s na última semana de camp.") % Fmt.money(FightJourney.price(w, f))]], "1" if route.early else "0", func(k: String): cp["early"] = k == "1"))
		elif details != "":
			v.add_child(_told(I18n.t("Viagem para %s") % ev.city, details))
	var remaining := Camp.remaining_cost(w, f)
	if remaining > 0.0:
		v.add_child(UIKit.kv(I18n.t("Custo até a luta"), Fmt.money(remaining), UIColors.ORANGE if remaining > team.balance else UIColors.TEXT))
	# O que isso rende na noite.
	var at_proj: Dictionary = (cp.get("at", {}) as Dictionary).duplicate()
	at_proj[here] = int(at_proj.get(here, 0)) + left
	var gains := Camp.gain_lines(Camp.mods_for(proj if left > 0 else pts, focus, f, o, b, Camp.has_sparring(f), Facilities.video_k(team), at_proj))
	if focus == "peso":
		gains.insert(0, "corte de peso %d%% mais leve" % int(round(clampf((proj if left > 0 else pts) / 100.0, 0.0, 1.0) * 80.0)))
	v.add_child(UIKit.gap(UITokens.S1))
	v.add_child(UIKit.label("Na noite: " + ", ".join(gains) + "." if not gains.is_empty() else "O camp está curto demais para render na noite.", "", true))
	var lg: Array = cp.get("log", [])
	if not lg.is_empty():
		v.add_child(ProgrammeLine.make(I18n.t("Diário do camp"), Fmt.money(float(cp.get("cost", 0.0))) if float(cp.get("cost", 0.0)) > 0.0 else "", UIManager.open_sheet.bind(_camp_diary.bind(lg))))
	return v


static func _camp_diary(lg: Array) -> Control:
	var v := UIKit.vbox(0)
	v.add_child(UIKit.label("Diário do camp", "Section"))
	for i in range(lg.size() - 1, -1, -1):
		var e: Array = lg[i]
		v.add_child(UIKit.kv("%s · %s" % [String(e[3]), Camp.place_name(String(e[2]))], "+%d de forma" % int(round(float(e[1])))))
	return v


## A forma de hoje em número de placar, as semanas riscadas e onde ela chega na noite.
func _camp_board(w: GameWorld, f: Fighter, pts: float, proj: float, left: int) -> Control:
	var row := UIKit.hbox(UITokens.S4)
	var big := PosterLabel.make("%d%%" % int(round(pts)), 104, UIColors.TEXT, 84.0)
	big.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	big.custom_minimum_size.x = 176
	row.add_child(big)
	var v := UIKit.vbox(8)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var weeks := UIKit.hbox(4)
	for i in Camp.WEEKS:
		var cell := ColorRect.new()
		cell.custom_minimum_size = Vector2(0, 14)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.color = UIColors.TEXT if i < Camp.WEEKS - left else UIColors.LINE
		weeks.add_child(cell)
	v.add_child(weeks)
	var wait := Camp.starts_in(w, f)
	var say := I18n.t("Semana da luta.")
	if wait > 0:
		say = "O camp começa em %s." % Fmt.plural(wait, "semana", "semanas")
	elif left > 0:
		say = I18n.t("Na noite da luta: %d%%, %s.") % [int(round(proj)), I18n.t(Camp.label(proj)).to_lower()]
	var l := UIKit.label(say, "", true)
	if left > 0 and wait <= 0 and proj < 45.0:
		l.add_theme_color_override(&"font_color", UIColors.ORANGE)
	v.add_child(l)
	row.add_child(v)
	return row


## O treino de toda semana: o foco, o ritmo, a dieta e quem ensina.
func _routine(w: GameWorld, f: Fighter) -> Control:
	var v := UIKit.vbox(0)
	v.add_child(UIKit.section_header(I18n.t("Treino de toda semana")))
	var items: Array = []
	for k: String in Development.FOCUS:
		items.append([k, String(Development.FOCUS[k]["name"]), String(Development.FOCUS[k]["help"])])
	var focus := String(f.training.get("focus", "equilibrado"))
	v.add_child(_choice("Foco do treino", I18n.t(String(Development.FOCUS[focus]["name"])), items, focus, func(k: String):
		f.training["focus"] = k
		Tutorial.mark(world(), "treino")))
	var pace := int(f.training.get("intensity", 1))
	var names := [I18n.tc("treino", "Leve"), I18n.t("Normal"), I18n.tc("treino", "Pesado")]
	var effects := ["Evolui devagar, quase sem risco de lesão. Bom na semana antes da luta.", "O ritmo de sempre.", "Evolui mais rápido, mas a condição física cai e o risco de lesão sobe."]
	var prep := WeeklyReviewKit.Review.training(w, f)
	var paces: Array = []
	for i in 3:
		var words := I18n.t(effects[i])
		if not prep.is_empty():
			words += " " + I18n.t("Risco de lesão: %s por semana.") % WeeklyReviewKit.Review.percent(float(prep.risks[i]))
		paces.append([str(i), names[i], words])
	v.add_child(_choice("Intensidade", names[pace], paces, str(pace), func(k: String):
		f.training["intensity"] = int(k)
		Tutorial.mark(world(), "treino"), UIColors.ORANGE if pace == 2 and f.condition < 85.0 else Color(0, 0, 0, 0)))
	var diets: Array = []
	for k: String in WeightPlan.ORDER:
		diets.append([k, WeightPlan.diet_name(k), String(WeightPlan.DIETS[k]["desc"])])
	v.add_child(_choice("Dieta", I18n.t(WeightPlan.diet_name(f.diet)), diets, f.diet, func(k: String): WeightPlan.set_diet(w, f, k)))
	var cut := WeightPlan.cut_for(f, f.division)
	var heavy := WeightPlan.cut_color(cut) in [UIColors.RED, UIColors.ORANGE]
	v.add_child(ProgrammeLine.make(I18n.t("Corte de peso"), "%d%%, %s" % [int(round(cut * 100.0)), I18n.t(WeightPlan.cut_label(cut)).to_lower()], func():
		var why := WeightPlan.block_reason(w, f)
		if why != "":
			UIManager.toast(why)
			return
		var msg := WeightPlan.request(w, f)
		GameManager.save_now()
		var d := Decisions.find(w, "div", f.id)
		if not d.is_empty():
			DecisionSheet.open(w, int(d["id"]), refresh)
		elif msg != "":
			UIManager.info("Categoria", msg)
		refresh(), WeightPlan.cut_color(cut) if heavy else Color(0, 0, 0, 0)))
	v.add_child(_topic("Quem treina", Fmt.plural(w.user_team().staff.size(), "técnico", "técnicos"), _staff_card.bind(w, f)))
	v.add_child(UIKit.kv("Condição física", "%d%%" % int(f.condition), UIColors.TEXT if f.condition >= 85.0 else UIColors.ORANGE))
	# O que a casa enxerga do futuro dele (pela faixa do potencial, não pelo número escondido).
	var gap := float(Scouting.estimate(w, f).get("mid", f.level())) - float(f.level())
	var age := w.age_of(f)
	var pk := Scouting.peak_guess(w, f)
	var outlook := "Ainda tem bastante para crescer." if gap > 8 and age < 28 else ("Perto do auge: treino mantém mais do que melhora." if age >= 29 else "Cresce aos poucos.")
	if pk > 0 and age > pk + 1:
		outlook = "Passou do auge: velocidade, fôlego e queixo começam a cair."
	v.add_child(UIKit.gap(UITokens.S1))
	v.add_child(UIKit.label(outlook, "", true))
	return v


func _staff_card(w: GameWorld, f: Fighter) -> Control:
	var v := UIKit.vbox(0)
	v.add_child(UIKit.label("Quem treina", "Section"))
	for role: String in ["striking", "wrestling", "jiujitsu", "fisico"]:
		var s := w.user_team().staff_of(role)
		v.add_child(UIKit.kv(StaffMarket.role_name(role), String(s["name"]) + " (%d)" % int(s["quality"]) if not s.is_empty() else "ninguém", UIColors.TEXT if not s.is_empty() else UIColors.ORANGE))
	var mk := Morale.train_k(w, f)
	v.add_child(UIKit.kv("Moral no treino", "%s (%s%d%%)" % [Morale.label(f).to_lower(), "+" if mk >= 1.0 else "", int(round((mk - 1.0) * 100.0))], UIColors.GREEN if mk >= 1.03 else (UIColors.RED if mk <= 0.97 else UIColors.TEXT)))
	return v


# --- Contrato --------------------------------------------------------------------------------

func _open_contract() -> void:
	if world().is_user_fighter(_f) and not UIManager.has_modal():
		UIManager.open_sheet(_contract_sheet.bind(world(), _f))


## O contrato com a equipe e com a organização; daqui saem a renovação e a rescisão.
func _contract_sheet(w: GameWorld, f: Fighter) -> Control:
	var left := int(f.contract.get("fights", 0))
	var v := UIKit.vbox(UITokens.S3)
	v.add_child(UIKit.label("Contrato", "Section"))
	v.add_child(DuelSheet.facts([["Fatia das bolsas para a equipe", "%d%%" % int(round(float(f.contract.get("cut", 0.2)) * 100.0))],
		["Lutas restantes", str(maxi(0, left)), UIColors.RED if left <= 0 else UIColors.TEXT]]))
	if left <= 1:
		v.add_child(DuelSheet.warn("Contrato no fim: pode sair a qualquer semana."))
		v.add_child(UIKit.button("Renovar por 5 lutas (20%)", "InkButton", func():
			UIManager.close_modal()
			var r := Signing.renew(w, f, 0.2, 5)
			UIManager.toast(String(r["text"]), UIColors.GREEN if bool(r["ok"]) else UIColors.RED)
			if not bool(r["ok"]):
				UIManager.back()
			else:
				refresh()))
	_put(v, CareerKit.promo_card(w, f))
	v.add_child(UIKit.button("Rescindir contrato", "GhostButton", func():
		UIManager.close_modal()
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
			refresh())))
	return v


## O que dá para fazer com ele agora: propor contrato, desafiar, responder a proposta. A luta marcada já tem a linha
## dela na ficha. Nenhuma é vermelha: a tecla do tempo já é.
func _actions(w: GameWorld, f: Fighter) -> void:
	hide_footer()
	var contract := AthleteRoutes.contract_button(w, f, refresh, "InkButton")
	var route := AthleteRoutes.agenda(w, f)
	var book: Button = null
	if String(route.get("label", "")) != "Abrir card":
		book = AthleteRoutes.agenda_button(w, f, route, refresh, "InkButton" if contract == null else "GhostButton")
	if contract == null and book == null:
		return
	var row := UIKit.hbox(UITokens.S2)
	for b: Button in [book, contract]:
		if b != null:
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.clip_text = true
			row.add_child(b)
	footer().add_child(row)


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
	var text := "Quero enfrentar %s pelo título dos %s sem deixar meu cinturão. %s · %s · 5 rounds." % [other.display_name(), Matchmaker.division_name(other.division, true), ev.name, GameWorld.fight_date_text(ev.week, true, ev.weekday())]
	UIManager.confirm(f.short_name(), text, "Marcar superluta", func():
		UIManager.toast(Superfight.accept(w, f, ev.id, other.id))
		GameManager.save_now()
		refresh())
