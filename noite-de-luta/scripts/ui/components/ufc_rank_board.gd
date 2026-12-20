extends Control
## Quadro da transmissão. Recebe a publicação já ordenada do peso, inclusive
## atletas com duas posições na semana de abertura. Não altera o ranking.
const Art := preload("res://scripts/ui/components/featured_event_art.gd")
const Movement := preload("res://scripts/ui/components/ranking_movement_badge.gd")
const Pose := preload("res://scripts/ui/components/studio_pose.gd")
const GOLD := Color("f1c20f")
const INK := Color("101012")
const PAPER := Color("f4f3f1")

var _entries := []
var _feature := 0
var _hero: Control
var _hero_cut := false
var _hero_path := ""
var _title := ""
var _h := 32
var _header := 48
var _logo: Texture2D
var _left := 0
var _p4p := false
var _rows := 0
var _type := FontVariation.new()
var _digits := FontVariation.new()
const FLAGS := preload("res://assets/ui/ranking/bandeiras.png")
# Índice da prancha 3:2, independente da ordem no banco de nações.
const NATIONS := "AFG AIA ALB ALG AND ANG ARG ARM ARU ASA ATG AUS AUT AZE BAH BAN BDI BEL BEN BER BFA BHR BHU BIH BLR BLZ BOE BOL BOT BRA BRB BRU BUL CAM CAN CAY CGO CHA CHI CHN CIV CMR COD COK COL COM CPV CRC CRO CTA CUB CUW CYP CZE DEN DJI DMA DOM ECU EGY ENG EQG ERI ESP EST ETH FIJ FIN FRA FRO GAB GAM GEO GER GHA GIB GLP GNB GRE GRN GUA GUF GUI GUM GUY HAI HKG HON HUN IDN IND IRL IRN IRQ ISL ISR ITA JAM JOR JPN KAZ KEN KGZ KOR KOS KSA KUW LAO LBN LBR LBY LCA LES LIE LTU LUX LVA MAC MAD MAR MAS MDA MDV MEX MKD MLI MLT MNE MNG MOZ MRI MSR MTN MTQ MWI MYA NAM NCA NCL NED NEP NGA NIG NIR NMI NOR NZL OMA PAK PAN PAR PER PHI PLE PNG POL POR PRK PUR QAT ROU RSA RUS RWA SAM SCO SDN SEN SEY SGP SKN SLE SLV SMA SMN SMR SOL SOM SRB SRI SSD STP SUI SUR SVK SVN SWE SWZ SYR TAH TAN TCA TGA THA TJK TKM TLS TOG TPE TRI TUN TUR UAE UGA UKR URU USA UZB VAN VEN VGB VIE VIN VIR WAL YEM ZAM ZIM"
static var _codes := NATIONS.split(" ")


func setup(w: GameWorld, div: String, champion: Fighter, ids: Array, width: float, open: Callable) -> Control:
	name = "UFCRankingBoard"
	clip_contents = true
	mouse_filter = MOUSE_FILTER_IGNORE
	_logo = OrgMarks.ufc(true)
	_p4p = div == "p4p"
	_type.base_font = preload("res://assets/fonts/BarlowCondensed-ExtraBold.ttf")
	_type.variation_transform = Transform2D(Vector2(1, 0.14), Vector2.DOWN, Vector2.ZERO)
	_title = I18n.t("Peso por peso").to_upper() if _p4p else Matchmaker.division_title(div).to_upper()
	_digits.base_font = Art.headline()
	_digits.variation_transform = Transform2D(Vector2(1, 0.15), Vector2.DOWN, Vector2.ZERO)
	_title = I18n.t("Rankings").to_upper() + " " + _title
	_h = clampi(roundi(width * 0.087), 31, 46)
	if width >= 1280:
		_h = clampi(int((UILayout.viewport.y - 170) / 17.6), 34, 52)
	_header = roundi(_h * 1.60)
	if _p4p:
		_h = mini(roundi(_h * 1.35), roundi(width * 0.107))
		for i in mini(Rankings.P4P_N, ids.size()):
			var f := w.fighter(int(ids[i]))
			if f == null:
				continue
			var move := Combate.p4p_move(w, f.is_female(), f, i)
			var kind := "new" if move == 99 else ("up" if move > 0 else ("down" if move < 0 else "same"))
			_add(w, f, i + 1, {"kind":kind,"amount":absi(move)}, open)
		_rows = _entries.size() >> 1
		custom_minimum_size.y = _header + roundi(_h * (2.1 + 1.42 * _rows))
		resized.connect(_layout)
		return self
	_add(w, champion, 0, {}, open)
	var best := -1
	for i in mini(Rankings.RANKED, ids.size()):
		var f := w.fighter(int(ids[i]))
		if f == null or f.retired or f == champion:
			continue
		if Promotions.ready(w) and not Promotions.on_roster(w, f):
			continue
		if w.plays_ufc() and not Promotions.ready(w) and not Org.eligible(w, f):
			continue
		var motion := Movement.state(w, f) if div == f.division and w.rank_of(f) == i + 1 else {}
		_add(w, f, i + 1, motion, open)
		# Uma estreia tem precedência sobre a maior subida. Sem mudança,
		# destaque para quem está com o cinturão ou lidera a fila.
		var gain := 0
		if motion.get("kind") == "new":
			gain = 100
		elif motion.get("kind") == "up":
			gain = int(motion.amount)
		if gain > best and (gain > 0 or champion == null):
			best = gain
			_feature = _entries.size() - 1
	custom_minimum_size.y = _header + _h * maxi(6, _entries.size()) + 6
	var lead: Fighter = _entries[_feature].fighter
	if lead != null:
		_hero = _target(lead, open)
		_hero.name = "FeaturedFighter"
		_hero.clip_contents = true
		add_child(_hero)
		_hero_cut = RealPhotos.needs_silhouette(lead, w) or RealPhotos.has_photo(lead, w)
		var shot: Control
		if _hero_cut:
			var photo := FightKit.cutout(w, lead, 220)
			_hero_path = RealPhotos.path_of(lead)
			photo.ranking_pose = true
			photo.bust = true
			RealPhotos.updates.changed.connect(_photo_changed)
			_hero_cut = not FileAccess.file_exists(_hero_path + ".pose.webp")
			photo.belt = false
			photo.custom_minimum_size = Vector2.ZERO
			shot = photo
		else:
			shot = Pose.new().setup(w, lead, Pose.HALF, false, true)
		shot.mouse_filter = MOUSE_FILTER_IGNORE
		_hero.add_child(shot)
	resized.connect(_layout)
	return self


func _photo_changed(path: String) -> void:
	if path.is_empty() or path == _hero_path:
		_hero_cut = not FileAccess.file_exists(_hero_path + ".pose.webp")
		_layout()


func _target(f: Fighter, open: Callable) -> Button:
	var b := Button.new()
	b.accessibility_name = f.display_name()
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	b.focus_mode = FOCUS_ALL
	for state: String in ["normal", "hover", "pressed", "focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color(1,1,1,0.11) if state in ["hover","pressed"] else Color.TRANSPARENT
		if state == "focus":
			style.border_color = Color.WHITE
			style.set_border_width_all(2)
			style.draw_center = false
		b.add_theme_stylebox_override(state, style)
	b.pressed.connect(open.bind(f))
	return b


func _add(w: GameWorld, f: Fighter, pos: int, motion: Dictionary, open: Callable) -> void:
	var entry := {"fighter":f, "pos":pos, "motion":motion, "interim":w.is_interim(f)}
	if f != null:
		var tap := _target(f, open)
		tap.name = "Rank%d" % pos
		tap.set_meta("fighter_id", f.id)
		if w.is_interim(f):
			tap.tooltip_text = I18n.t("Campeão interino") + "\n"
		tap.set_meta("movement_kind", motion.get("kind","unknown"))
		tap.accessibility_name = ("C" if pos == 0 else str(pos)) + " · " + f.display_name()
		tap.tooltip_text += f.display_name() + "   " + f.record_text()
		if motion.has("hint"):
			tap.tooltip_text += "\n" + I18n.t(motion.hint)
		add_child(tap)
		var crop := Control.new()
		crop.clip_contents = true
		crop.mouse_filter = MOUSE_FILTER_IGNORE
		tap.add_child(crop)
		var face := FightKit.cutout(w, f, 112)
		face.custom_minimum_size = Vector2.ZERO
		face.belt = false
		crop.add_child(face)
		var flag := _flag_view(f.nation)
		tap.add_child(flag)
		entry.merge({"tap":tap, "face":face, "crop":crop, "flag":flag, "shadow":RealPhotos.needs_silhouette(f, w)})
	_entries.append(entry)


func _flag_view(code: String) -> Control:
	var index := _codes.find(code)
	if index == -1:
		return UIKit.flag(code, 1)
	var texture := AtlasTexture.new()
	texture.atlas = FLAGS
	texture.region = Rect2(104 * (index % 16) + 4, 72 * (index >> 4) + 4, 96, 64)
	texture.filter_clip = true
	var flag := TextureRect.new()
	flag.texture = texture
	flag.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	flag.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	flag.mouse_filter = MOUSE_FILTER_IGNORE
	return flag


func _bar(i: int) -> Rect2:
	if not _p4p:
		return Rect2(_left + 4, _header + i * _h + 4, size.x - _left - 10, _h - 8)
	if i == 0:
		return Rect2(roundf(size.x * 0.12), _header + roundf(_h * 0.46), roundf(size.x * 0.76), roundf(_h * 1.22))
	var width := floorf((size.x - 28) * 0.5)
	var x := 6.0 if i <= _rows else width + 22
	return Rect2(x, _header + roundf(_h * (2.28 + ((i - 1) % _rows) * 1.42)), width, _h)


func _layout() -> void:
	_left = roundi(size.x * (0.30 if size.x < 700 else 0.38))
	for i in _entries.size():
		var row: Dictionary = _entries[i]
		var bar := _bar(i)
		var h := bar.size.y
		var number := roundf(h * (0.65 if _p4p else 0.82))
		var photo := roundf(h * (1.0 if _p4p else 1.13))
		var flag := roundf(h * (0.83 if _p4p else 1.20))
		row.bar = bar
		row.number = number
		row.label_x = bar.position.x + number + photo + flag + 6
		if not row.has("tap"):
			continue
		row.tap.position = bar.position - Vector2(0,2)
		row.tap.size = bar.size + Vector2(0,4)
		var height := roundf(h * (1.05 if row.shadow else (1.38 if _p4p else 1.43)))
		row.crop.position = Vector2(number - 3, 2 + h - height)
		row.crop.size = Vector2(photo + 6, height)
		var edge := roundf(height * (1.17 if _p4p else 1.32))
		row.face.position = Vector2(roundf((photo + 6 - edge) * 0.5), 0)
		row.face.size = Vector2.ONE * edge
		var flag_h := roundf(flag * 2.0 / 3.0)
		row.flag.position = Vector2(number + photo, 2 + roundf((h - flag_h) * 0.5))
		row.flag.size = Vector2(flag, flag_h)
	if _hero != null:
		var tall := size.y - _header - (3.7 * _h if _hero_cut else 4.0)
		_hero.position = Vector2(0, _header)
		_hero.size = Vector2(_left, tall)
		var shot := _hero.get_child(0) as Control
		var narrow := _left < tall * 0.46
		var edge := minf(tall, _left * 2.10) if _hero_cut else tall * (0.89 if narrow else 0.95)
		shot.size = Vector2.ONE * edge
		var center := 0.5 if _hero_cut or not narrow else 0.31
		shot.position = Vector2(_left * center - edge * 0.5, tall - edge if _hero_cut else -0.018 * tall)
	queue_redraw()


func _text(value: String, rect: Rect2, px: int, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT, face: Font = null) -> void:
	var font: Font = face if face != null else Art.headline()
	while px > 12 and font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > rect.size.x:
		px -= 1
	var base := rect.position + Vector2(0, roundf((rect.size.y - font.get_height(px)) * 0.5 + font.get_ascent(px)))
	draw_string(font, base, value, align, rect.size.x, px, color)


func _draw() -> void:
	if _left <= 0:
		return
	_backdrop()
	var inset := 10.0
	var title := _title
	if not _p4p and not MirrorWorld.active():
		title = "UFC " + title
	elif _logo != null:
		var logo_w := _header * 1.22
		var logo_h := logo_w / _logo.get_size().aspect()
		draw_texture_rect(_logo, Rect2(inset, (_header - logo_h) * 0.5, logo_w, logo_h), false)
		inset += logo_w + 12
	_text(title, Rect2(inset, 0, size.x - inset - 12, _header - 14), int(_header * 0.62), PAPER, HORIZONTAL_ALIGNMENT_LEFT, OrgMarks.ufc_font() if _p4p else null)
	draw_rect(Rect2(size.x * 0.08, _header - 15, size.x * 0.68, 2), Color("d31b28"))
	if _hero != null and _hero_cut:
		_draw_lead()
	for i in _entries.size():
		_draw_rank(i, _entries[i])


func _draw_lead() -> void:
	var row: Dictionary = _entries[_feature]
	var f: Fighter = row.fighter
	var tag := "C" if _feature == 0 else "#%d" % row.pos
	var stage := _hero.get_rect()

	var centered := HORIZONTAL_ALIGNMENT_CENTER
	if _hero_cut and stage.size.y - _hero.get_child(0).size.y > _h * 1.5:
		_text(tag, Rect2(0, _header + 2, _left, _h * 3.1), mini(int(_left * 0.83), _h * 3), Color("5d5d60"), centered, _digits)
	var y := stage.end.y
	draw_rect(Rect2(6, y, _left - 12, 2), GOLD)
	var first := f.last if f.family_first else f.first
	var last := f.first if f.family_first else f.last
	if last.is_empty():
		last = first
		first = ""
	_text(first.to_upper(), Rect2(5,y + 4,_left - 10,_h * 0.93), int(_h * 0.60), PAPER, centered)
	_text(last.to_upper(), Rect2(5,y + _h,_left - 10,_h * 1.27), _h, PAPER, centered)
	_text(f.record_text(), Rect2(5,y + _h * 2.4,_left - 10,_h), int(_h * 0.65), GOLD, centered)


func _backdrop() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), INK)
	var c := Vector2(size.x * (0.5 if _p4p else 0.31), size.y * 0.49)
	var r := minf(size.x * 0.49, size.y * 0.39)
	draw_circle(c, r, Color("202125"), true, -1, true)
	draw_circle(c, r * 0.98, Color("323338"), false, 2, true)
	draw_circle(c, r * 0.76, Color("141518"), true, -1, true)
	for scale_factor: float in [0.72, 0.62]:
		var points := PackedVector2Array()
		for i in 9:
			points.append(c + Vector2.from_angle((i + 0.5) * TAU / 8) * r * scale_factor)
		draw_polyline(points, Color("292a2d"), 5 if scale_factor > 0.7 else 2, true)
	if _logo != null:
		var logo := Vector2(0.39 * r, 0.39 * r / _logo.get_size().aspect())
		draw_texture_rect(_logo, Rect2(c - Vector2(logo.x * 0.5, r * 0.93), logo), false, Color(1,1,1,0.13))
	draw_rect(Rect2(0,0,c.x,size.y), Color(1,1,1,0.025))


func _draw_rank(i: int, row: Dictionary) -> void:
	var bar: Rect2 = row.bar
	var h := bar.size.y
	var highlight := i == _feature and (i > 0 or _p4p)
	var ink := INK if i == 0 or highlight else PAPER
	var fill := GOLD if highlight else (PAPER if i == 0 else Color("4b494a"))
	draw_rect(bar, fill)
	draw_rect(Rect2(bar.position, Vector2(bar.size.x,h * 0.5)), Color(1,1,1,0.035))
	draw_line(bar.position, bar.position + Vector2(bar.size.x,0), Color(1,1,1,0.14))
	var place := Rect2(bar.position, Vector2(row.number, h))
	draw_rect(place, GOLD if i == 0 or row.interim else PAPER)
	var pos := "C" if not _p4p and i == 0 else str(row.pos)
	_text(pos, place, int(h * (0.85 if _p4p else 0.73)), INK, HORIZONTAL_ALIGNMENT_CENTER, _type if _p4p else _digits)
	var f: Fighter = row.fighter
	var start: float = row.label_x if f != null else place.end.x + 12
	var end := bar.end.x - 6
	var kind: String = row.motion.get("kind","unknown")
	var label := f.short_name() if f != null else I18n.t("Cinturão vago")
	var gap := h * (1.15 if kind == "new" else 1.06)
	if (not _p4p and i == 0) or kind == "unknown" or (_p4p and kind == "same"):
		gap = 0
	if _p4p and i > 0:
		gap = 0
		if kind in ["up","down","new"]:
			_motion(row.motion, Rect2(bar.end.x - h, bar.position.y - h * 0.41, h, h * 0.40), false)
	elif gap > 0:
		_motion(row.motion, Rect2(end - gap, bar.position.y, gap, h), highlight)
	var available := end - start - gap
	if f != null and (_p4p and i == 0 or bar.size.x > h * 12):
		var full := f.display_name()
		if _type.get_string_size(full, HORIZONTAL_ALIGNMENT_LEFT, -1, int(h * 0.64)).x <= available:
			label = full
	_text(label, Rect2(start, bar.position.y, available, h), int(h * (0.71 if _p4p else 0.81)), ink, HORIZONTAL_ALIGNMENT_LEFT, _type if _p4p else null)


func _motion(motion: Dictionary, box: Rect2, highlight: bool) -> void:
	var kind: String = motion.get("kind", "unknown")
	var h := minf(box.size.x, box.size.y * 1.8)
	if kind == "new":
		_text(I18n.t("NOVO"), box, int(h * 0.48), INK if highlight else GOLD, HORIZONTAL_ALIGNMENT_RIGHT, _type)
	elif kind in ["up", "down"]:
		var color := INK if highlight else (Color("95ed4a") if kind == "up" else Color("ff5559"))
		var delta := str(motion.amount)
		var px := int(h * 0.55)
		var center := Vector2(box.end.x - _type.get_string_size(delta, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x - h * 0.28, box.get_center().y)
		var dx := Vector2(h * 0.19, 0)
		var dy := Vector2(0, h * (0.094 if kind == "up" else -0.094))
		draw_polyline(PackedVector2Array([center + dy - dx, center - dy, center + dy + dx]), color, h * 0.105, true)
		_text(delta, box, px, color, HORIZONTAL_ALIGNMENT_RIGHT, _type)
	elif kind == "same":
		draw_rect(Rect2(box.end.x - 10, box.get_center().y, 9, 2), Color("bebec0"))
