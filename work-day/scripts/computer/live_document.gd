extends Control
## Desenho de leitura dos monitores físicos. A projeção já vem sem campos
## privados. Nem o ponteiro nem a digitação avançam se o relógio parar.
const UI := preload("res://scripts/ui/office_theme.gd")
const View := preload("res://scripts/computer/workstation.gd").View
const SIZE := Vector2i(832, 468)
const INK := Color("193942")
const MUTED := Color("44636b")
const GREEN := Color("106351")
const PAPER := Color("fffdf6")
const NAVY := Color("172539")
const BLUE := Color("245991")
const PURPLE := Color("583e81")
const RUST := Color("983e22")
const LINE := Color("b2c5c3")
static var labels: Dictionary = DB._read("computer/live_screen.json", {})
var frame := {}
var portal := {}
var caption := ""
var visible_text := ""
var pointer := Vector2.ZERO
var work_clock := 0.0
var _lines := PackedStringArray()
var _cursor := Vector2.ZERO
var _phase := 0.0
var _stage := 0
var _accent := GREEN
var _visible_row := 0
var _web: RefCounted


func refresh(row: Dictionary, catalog: Dictionary, stamp: String) -> bool:
	if row.get("mode", View.OFF) == View.WEB:
		# O relógio da sessão basta: não vale comparar o tabuleiro inteiro do joguinho.
		if frame.get("layout", "") == row.layout and frame.get("seed", -1) == row.seed and frame.clock == row.clock:
			return false
		frame = row
		caption = stamp
		portal = catalog
		visible_text = row.app
		work_clock = row.clock
		queue_redraw()
		return true
	if frame == row and caption == stamp and portal == catalog:
		return false
	caption = stamp
	frame = row
	portal = catalog
	visible_text = ""
	work_clock = float(row.get("clock", 0.0))
	pointer = Vector2.ZERO
	queue_redraw()
	if row.get("mode", View.OFF) in [View.OFF, View.BREAK]:
		return true
	var cycle := work_clock + float(row.variant) * 3.71
	_phase = fposmod(cycle / 8.0, 1.0)
	_stage = floori(cycle / 8.0) % 3
	var from := Vector2(44, 69)
	var to := Vector2(673, 336)
	var text := ""
	var fraction := 1.0
	var width := 710
	var px := 25
	var start := Vector2(58, 242)
	var step := 31
	_accent = GREEN
	match str(row.layout):
		"edit", "review":
			_accent = BLUE if row.mode == View.EDIT else GREEN
			text = str(catalog.sample if row.version == 1 else catalog.revision)
			fraction = row.progress
			if row.mode == View.REVIEW:
				to = Vector2(710, 337)
		"legal", "brief":
			_accent = Color("60433d") if row.layout == "legal" else BLUE
			text = str(catalog.brief)
			fraction = 0.33 + 0.67 * smoothstep(0.0, 0.79, _phase)
			width = 444
			start = Vector2(38, 189)
			step = 30
			px = 24
			to = Vector2(698, 188 + 76 * _stage)
		"studio":
			_accent = NAVY
			from = Vector2(684, 161 + 48 * _stage)
			to = Vector2(172 + 95 * _stage, 211 + 46 * _stage)
			visible_text = row.client
		"code":
			_accent = NAVY
			from = Vector2(162, 122 + 43 * _stage)
			to = Vector2(516, 176 + 45 * _stage)
			visible_text = row.project
		"board":
			_accent = Color("305069")
			_visible_row = floori(cycle / 6.0) % maxi(1, row.rows.size())
			from = Vector2(270, 73)
			to = Vector2(327 + 412 * (_visible_row % 2), 244)
			visible_text = row.rows[_visible_row].project
		"sheet":
			_visible_row = floori(cycle / 4.0) % maxi(1, row.rows.size())
			var position := mini(_visible_row, 2)
			from = Vector2(324, 168 + 67 * position)
			to = Vector2(760, 168 + 67 * position)
			visible_text = row.get("project", "")
		"calls":
			_accent = Color("155e7b")
			from = Vector2(168, 190 + 73 * _stage)
			to = Vector2(669, 357)
			text = str(labels.dialogue[_stage])
			fraction = 0.48 + 0.52 * smoothstep(0.0, 0.74, _phase)
			width = 488
			start = Vector2(295, 247)
			px = 27
			step = 33
		"ticket":
			_accent = RUST
			_stage = mini(2, floori(3.0 * row.progress))
			from = Vector2(210, 228 + 60 * _stage)
			to = Vector2(643, 372)
			text = str(labels.support_notes[_stage])
			start = Vector2(350, 258)
			width = 439
		"mail":
			_accent = PURPLE
			text = row.reply
			fraction = row.progress
			start = Vector2(263, 251)
			width = 517
			step = 32
			to = Vector2(691, 364)
	if not text.is_empty():
		visible_text = text.left(floori(text.length() * fraction + 0.000001))
		_lines = _wrap(visible_text, width, px)
		var end := _width(_lines[-1], px) if not _lines.is_empty() else 0.0
		_cursor = start + Vector2(end + 3, maxi(0, _lines.size() - 1) * step)
		if row.mode == View.EDIT or (row.mode == View.MAIL and not row.sent):
			to = _cursor + Vector2(14, 8)
	# O ponteiro volta ao controle sem cobrir a linha em edição.
	var movement := fposmod(cycle / 5.5, 1.0)
	var hover := smoothstep(0.07, 0.42, movement) * (1.0 - smoothstep(0.73, 0.97, movement))
	pointer = from.lerp(to, hover)
	pointer.y -= 72 * hover * (1.0 - hover)
	pointer = pointer.clamp(Vector2(2, 2), Vector2(799, 417))
	return true


static func _width(text: String, px: int, font: Font = UI.FACE) -> float:
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x


static func _wrap(text: String, width: int, px: int) -> PackedStringArray:
	var lines := PackedStringArray()
	var line := ""
	for word: String in text.split(" ", false):
		var next := line + " " + word if line != "" else word
		if not line.is_empty() and _width(next, px) > width:
			lines.append(line)
			next = word
		line = next
	if not line.is_empty():
		lines.append(line)
	return lines


func _text(text: String, x: float, y: float, px: int, color: Color, width: int, font: Font = UI.FACE) -> void:
	draw_string(font, Vector2(x, y), text, HORIZONTAL_ALIGNMENT_LEFT, width, px, color)


func _rect(x: float, y: float, w: float, h: float, color: Color) -> void:
	draw_rect(Rect2(x, y, w, h), color)


func _paragraph(x: float, y: float, px: int, step: int, width: int, caret := false) -> void:
	for i in _lines.size():
		if y + i * step > 413:
			break
		_text(_lines[i], x, y + i * step, px, INK, width)
	if caret and int(work_clock * 3.0) % 2 == 0 and _cursor.y <= 413:
		_rect(_cursor.x, _cursor.y - px + 4, 3, px, _accent)


func _draw() -> void:
	_rect(0, 0, 832, 468, UI.WELL)
	if frame.get("mode", View.OFF) == View.OFF:
		return
	if frame.mode == View.WEB:
		if _web == null:
			_web = preload("res://scripts/computer/leisure_screens.gd").new()
		_web.draw(self, frame)
		return
	if frame.mode == View.BREAK:
		_pause()
		return
	_rect(0, 46, 832, 378, PAPER)
	_header()
	match str(frame.layout):
		"studio": _studio()
		"board": _board()
		"sheet": _sheet()
		"legal", "brief": _brief()
		"calls": _calls()
		"code": _code()
		"edit", "review": _document()
		"ticket": _ticket()
		"mail": _mail()
		_: _text(labels.empty, 45, 220, 46, MUTED, 735, UI.TITLE)
	_footer()
	# A tela auxiliar exibe a planilha da mesma estação, com um único mouse.
	if frame.get("auxiliary", false):
		return
	var arrow := PackedVector2Array([Vector2(0, 0), Vector2(1, 29), Vector2(8, 22),
		Vector2(15, 34), Vector2(22, 30), Vector2(15, 19), Vector2(26, 18)])
	for i in arrow.size():
		arrow[i] += pointer
	draw_colored_polygon(arrow, Color.WHITE)
	arrow.append(arrow[0])
	draw_polyline(arrow, UI.WELL, 2.5, true)


func _header() -> void:
	_rect(0, 0, 832, 46, _accent)
	for i in 3:
		draw_circle(Vector2(23 + i * 19, 23), 6, [UI.RED, UI.GOLD, UI.MINT][i])
	_text(frame.app, 88, 33, 28, Color.WHITE, 241, UI.TITLE)
	var brand_px := 18 if _width(portal.portal, 20) > 267 else 20
	_text(portal.portal, 329, 31, brand_px, Color("e0ede7"), 267)
	_text(frame.user, 608, 31, 22, Color.WHITE, 126)
	_text(caption, 737, 31, 23, Color.WHITE, 92, UI.NUMBERS)


func _footer() -> void:
	_rect(0, 424, 832, 44, _accent)
	_text(frame.job, 21, 454, 22, Color.WHITE, 314)
	if frame.has("project") or frame.mode == View.SUPPORT:
		var scope: String = labels.work
		if frame.mode in [View.EDIT, View.REVIEW]:
			scope = labels.review if frame.mode == View.REVIEW else labels.edit
		elif frame.mode == View.SUPPORT:
			scope = frame.state
		_text(scope, 347, 454, 21, Color.WHITE, 190)
		_rect(543, 442, 185, 10, Color("ffffff52"))
		_rect(543, 442, 185 * frame.progress, 10, UI.MINT)
		_text("%d%%" % floori(frame.progress * 100), 746, 455, 24, Color.WHITE, 84, UI.NUMBERS)
	else:
		_text(labels.minutes % floori(frame.clock), 585, 454, 21, Color.WHITE, 236)


func _document() -> void:
	var reviewing: bool = frame.mode == View.REVIEW
	_rect(0, 46, 832, 378, Color("cfdbe3"))
	_rect(0, 46, 832, 45, Color("e4ecf1"))
	if reviewing:
		_text(labels.proof, 40, 78, 26, GREEN, 374, UI.TITLE)
		_text(labels.reviewed, 495, 77, 23, GREEN, 310)
	else:
		for i in labels.tools.size():
			_text(labels.tools[i], [28, 146, 247, 389, 536, 734][i], 76, 22, INK, 126)
	_rect(34, 104, 770, 320, PAPER)
	_text(frame.project, 57, 152, 40, INK, 560, UI.TITLE)
	_text(labels.version % frame.version, 649, 151, 27, _accent, 142, UI.TITLE)
	_text(portal.document + "   /   " + frame.client, 58, 184, 23, MUTED, 579)
	_text(labels.due % frame.due, 649, 183, 22, MUTED, 139)
	_rect(58, 198, 716, 2, LINE)
	_paragraph(58, 242, 25, 31, 716, not reviewing)
	_rect(58, 378, 716, 2, LINE)
	var note: String = labels.revision if frame.version > 1 else labels.edit
	if not frame.get("started", false):
		note = labels.request
	if reviewing:
		note = labels.review + "    /    " + frame.time
	_text(note, 58, 407, 22, _accent, 515)
	_text("#" + frame.number + "     " + labels.page, 574, 407, 20, MUTED, 217, UI.NUMBERS)


func _board() -> void:
	_rect(0, 46, 832, 378, Color("e0e9ea"))
	_text(labels.today % frame.day, 27, 93, 30, _accent, 372, UI.TITLE)
	_text(labels.active % frame.rows.size(), 537, 90, 23, INK, 284)
	var first := _visible_row - (_visible_row % 2)
	for i in range(mini(2, frame.rows.size() - first)):
		var p: Dictionary = frame.rows[first + i]
		var x := 16 + 412 * i
		var accent := RUST if p.due <= frame.day else GREEN
		_rect(x, 110, 388, 249, PAPER)
		_rect(x, 110, 388, 7, accent if _visible_row == first + i else LINE)
		_text(p.project, x + 17, 158, 30, INK, 358, UI.TITLE)
		_text(p.client, x + 17, 192, 22, MUTED, 354)
		var center := Vector2(x + 89, 274)
		draw_circle(center, 54, LINE, false, 13, true)
		if p.progress > 0:
			draw_arc(center, 54, -PI / 2, -PI / 2 + TAU * p.progress, 56, accent, 13, true)
		var value := "%d%%" % floori(100 * p.progress)
		_text(value, center.x - _width(value, 27, UI.NUMBERS) * 0.5, 283, 27, INK, 94, UI.NUMBERS)
		_text(labels.due % p.due, x + 170, 268, 36, accent, 203, UI.TITLE)
		_text(labels.units % [p.done, p.goal], x + 170, 311, 21, MUTED, 212)
	_text(labels.tasks % frame.tasks, 27, 404, 24, INK, 775)


func _sheet() -> void:
	var first := maxi(0, _visible_row - 2)
	var coords := [50, 376, 472, 560, 649, 832]
	_rect(0, 46, 832, 40, Color("d7e6df"))
	_rect(8, 50, 84, 31, PAPER)
	_text("E%d" % (_visible_row + 2), 20, 74, 22, GREEN, 77, UI.NUMBERS)
	_text("ƒx", 110, 75, 25, GREEN, 48)
	var number := _visible_row + 2
	_text(labels.formula % [number, number], 158, 75, 22, INK, 273, UI.NUMBERS)
	_text(labels.queue, 600, 74, 21, MUTED, 222)
	_rect(0, 86, 832, 42, Color("b8d9ca"))
	_rect(0, 86, 50, 244, Color("dbe9de"))
	for col in 5:
		_text(labels.sheet[col], coords[col] + 9, 115, 22, INK, coords[col + 1] - coords[col] - 11)
		_rect(coords[col], 86, 1, 245, LINE)
	for i in 3:
		var top := 128 + 67 * i
		var idx := first + i
		_text(str(idx + 2), 15, top + 41, 22, MUTED, 35, UI.NUMBERS)
		_rect(0, top + 66, 832, 1, LINE)
		if idx >= frame.rows.size():
			continue
		var p: Dictionary = frame.rows[idx]
		if idx == _visible_row:
			_rect(50, top, 782, 66, Color("def2e6"))
			draw_rect(Rect2(650, top + 1, 180, 64), GREEN, false, 3)
			_rect(820, top + 57, 10, 10, GREEN)
		_text(p.project, 61, top + 27, 25, INK, 311, UI.TITLE)
		_text(p.client, 61, top + 53, 20, MUTED, 305)
		_text(labels.day % p.due, 384, top + 39, 22, RUST if p.due <= frame.day else INK, 86)
		_text("%.1f" % p.done, 482, top + 39, 21, INK, 76, UI.NUMBERS)
		_text("%d" % p.goal, 580, top + 39, 21, INK, 67, UI.NUMBERS)
		_rect(663, top + 27, 89, 10, Color("b8d9ca"))
		_rect(663, top + 27, 89 * p.progress, 10, GREEN)
		_text("%d%%" % floori(100 * p.progress), 761, top + 40, 23, GREEN, 67, UI.NUMBERS)
	_text(labels.tasks % frame.tasks, 25, 370, 24, INK, 775)
	_text(labels.points % frame.points + "    /    " + labels.minutes % floori(frame.clock), 25, 403, 23, GREEN, 776)


func _brief() -> void:
	var legal: bool = frame.layout == "legal"
	_rect(509, 46, 323, 378, Color("e8e9df"))
	_text(labels.order if legal else labels.draft, 38, 85, 24, _accent, 464)
	_text(frame.project, 38, 127, 35, INK, 456, UI.TITLE)
	_rect(38, 147, 432, 2, _accent)
	_paragraph(38, 189, 24, 30, 450, true)
	_text(frame.client, 38, 398, 25, _accent, 328)
	_text(labels.due % frame.due, 369, 398, 22, _accent, 124)
	_text(labels.track if legal else labels.check, 535, 107, 27, _accent, 279, UI.TITLE)
	for i in portal.checks.size():
		var y: float = 157 + 79 * i
		draw_circle(Vector2(550, y - 6), 16, _accent if i == _stage else MUTED)
		_text(str(i + 1), 544, y, 19, PAPER, 20)
		var lines := _wrap(portal.checks[i], 225, 21)
		for j in lines.size():
			_text(lines[j], 578, y + 23 * j, 21, INK, 237)


func _calls() -> void:
	_text(frame.project, 28, 94, 38, INK, 520, UI.TITLE)
	_text(frame.client, 561, 91, 23, MUTED, 246)
	_rect(0, 116, 832, 308, Color("e1eef1"))
	_rect(268, 133, 539, 268, PAPER)
	for i in 3:
		var y: float = 143 + i * 73
		_rect(22, y, 226, 57, _accent if _stage == i else Color("c8dde3"))
		_text("%02d   %s" % [i + 1, labels.stages[i]], 39, y + 38, 24, PAPER if i == _stage else INK, 207)
	_text(labels.guide, 295, 178, 28, _accent, 462, UI.TITLE)
	_rect(295, 196, 473, 2, LINE)
	_paragraph(295, 247, 27, 33, 493, true)
	_text(labels.due % frame.due, 295, 382, 21, MUTED, 464)


func _studio() -> void:
	var palettes := [
		[Color("ef633a"), Color("ffd89c"), Color("233745")],
		[Color("00736f"), Color("f9ecb8"), Color("e74932")],
		[Color("413172"), Color("fcb2bb"), Color("f88b46")],
		[Color("293750"), Color("fcd950"), Color("148b94")]
	]
	var colors: Array = palettes[(int(frame.variant) + int(frame.serial)) % palettes.size()]
	var main: Color = colors[0]
	var light: Color = colors[1]
	var contrast: Color = colors[2]
	_rect(0, 46, 832, 378, Color("29394b"))
	_rect(577, 46, 255, 378, Color("202e40"))
	_text(frame.project, 30, 87, 30, PAPER, 498, UI.TITLE)
	_rect(36, 115, 515, 268, Color("152432"))
	_rect(29, 109, 515, 268, main)
	var center := Vector2(436, 227)
	draw_circle(center, 90, contrast, true, -1, true)
	# Mesma identidade da peça nos três estágios de composição.
	if int(frame.variant) % 2 == 0:
		for j in 3:
			draw_arc(center, 30 + 17 * j, -2.1, 2.5, 56, light, 9, true)
		draw_circle(center, 14, light, true, -1, true)
	else:
		for j in 12:
			var axis := Vector2.RIGHT.rotated(j * TAU / 12.0)
			draw_line(center + 27 * axis, center + 69 * axis, light, 10, true)
		draw_circle(center, 18, light, true, -1, true)
	var client := str(frame.client).to_upper()
	var slogan := str(labels.slogans[frame.variant % 4])
	var client_px := mini(30, floori(30.0 * 275.0 / maxf(1.0, _width(client, 30, UI.TITLE))))
	var slogan_px := mini(54, floori(54.0 * 278.0 / maxf(1.0, _width(slogan, 54, UI.TITLE))))
	_text(client, 52, 160, client_px, light, 293, UI.TITLE)
	_text(slogan, 50, 266, slogan_px, light, 306, UI.TITLE)
	_rect(53, 316, 148, 7, light)
	var outline: Rect2 = [Rect2(45, 208, 301, 75), Rect2(46, 128, 286, 43), Rect2(344, 135, 184, 184)][_stage]
	draw_rect(outline, PAPER, false, 2)
	for corner: Vector2 in [outline.position, outline.end, Vector2(outline.end.x, outline.position.y), Vector2(outline.position.x, outline.end.y)]:
		_rect(corner.x - 4, corner.y - 4, 8, 8, PAPER)
	_text(labels.canvas, 28, 410, 21, UI.SOFT, 340)
	_text(labels.layers, 600, 91, 28, PAPER, 215, UI.TITLE)
	for i in 4:
		var y: float = 109 + i * 48
		if _stage == i:
			_rect(585, y, 236, 45, Color("346094"))
		draw_circle(Vector2(609, y + 21), 8, light if _stage == i else UI.SOFT)
		_text(labels.art[i], 633, y + 30, 22, Color.WHITE, 187)
	_text(labels.palette, 600, 345, 25, UI.SOFT, 220)
	for i in 3:
		_rect(600 + 69 * i, 357, 64, 45, colors[i])


func _code() -> void:
	_rect(0, 46, 832, 378, Color("0d192b"))
	_rect(0, 46, 229, 378, Color("22334b"))
	_text(labels.source, 16, 99, 26, UI.PAPER, 206, UI.TITLE)
	_rect(0, 121, 229, 51, Color("34516e"))
	_text(labels.code_file, 20, 154, 21, UI.MINT, 202, UI.NUMBERS)
	_text("#" + frame.serial, 19, 204, 22, UI.GOLD, 196, UI.NUMBERS)
	var values := [JSON.stringify(frame.project), JSON.stringify(frame.client),
		str(frame.due), str(int(frame.goal)), "%.2f" % frame.done]
	_text("{", 294, 91, 24, UI.PAPER, 45, UI.NUMBERS)
	for i in values.size():
		var y: float = 141 + i * 50
		if i == 2 + _stage:
			_rect(230, y - 34, 602, 48, Color("25445c"))
		_text(str(i + 2), 249, y, 21, UI.SOFT, 43, UI.NUMBERS)
		var key := '"%s": ' % labels.code[i]
		_text(key, 304, y, 21, UI.MINT, 189, UI.NUMBERS)
		var left := 304 + _width(key, 21, UI.NUMBERS)
		_text(values[i] + ("," if i < 4 else ""), left, y, 21, UI.GOLD, 824 - int(left), UI.NUMBERS)
	_text("}", 294, 390, 24, UI.PAPER, 45, UI.NUMBERS)


func _ticket() -> void:
	_rect(0, 46, 318, 378, Color("f0e1d3"))
	_text(labels.support % frame.number, 26, 103, 39, RUST, 282, UI.TITLE)
	_text(labels.pending % frame.waiting, 27, 138, 23, MUTED, 271)
	_text(labels.resolved % frame.resolved, 27, 170, 22, MUTED, 272)
	_rect(42, 214, 3, 129, RUST)
	for i in 3:
		var y: float = 216 + i * 62
		draw_circle(Vector2(43, y), 13, RUST if i <= _stage else LINE, true, -1, true)
		if i == _stage:
			draw_circle(Vector2(43, y), 6, UI.PAPER, true, -1, true)
		_text(labels.support_steps[i], 70, y + 8, 26, RUST if i == _stage else INK, 231)
	_text(frame.state, 350, 108, 39, INK, 442, UI.TITLE)
	_text(labels.support_steps[0] + "   /   " + frame.time, 350, 154, 24, MUTED, 442)
	_rect(350, 177, 437, 2, LINE)
	_text(labels.check.to_upper(), 350, 221, 22, RUST, 380, UI.TITLE)
	_paragraph(350, 258, 25, 31, 439)
	_rect(350, 360, 438, 12, LINE)
	_rect(350, 360, 438 * frame.progress, 12, RUST)


func _mail() -> void:
	_rect(0, 46, 226, 378, Color("e6e1f2"))
	_rect(17, 85, 193, 118, PURPLE)
	_rect(23, 91, 181, 106, Color("eee9fa"))
	draw_polyline(PackedVector2Array([Vector2(20, 90), Vector2(113, 153), Vector2(207, 90)]), PURPLE, 7, true)
	_rect(0, 231 if not frame.sent else 294, 226, 55, PURPLE)
	_text(labels.inbox, 27, 268, 25, PURPLE if frame.sent else PAPER, 180)
	_text(labels.dispatch, 27, 331, 25, PAPER if frame.sent else PURPLE, 180)
	_text(labels.subject, 263, 105, 39, INK, 451, UI.TITLE)
	_text(frame.time, 720, 102, 23, MUTED, 98, UI.NUMBERS)
	_text(labels.attachment if frame.attachment else labels.sender, 263, 149, 25, MUTED, 504)
	_rect(263, 172, 518, 2, LINE)
	_text(labels.sent if frame.sent else labels.reply, 263, 210, 24, PURPLE, 505, UI.TITLE)
	_paragraph(263, 251, 25, 32, 516, not frame.sent)
	if frame.sent:
		draw_polyline(PackedVector2Array([Vector2(729, 356), Vector2(742, 369), Vector2(776, 334)]), GREEN, 6, true)


func _pause() -> void:
	_rect(0, 0, 832, 468, NAVY)
	draw_arc(Vector2(625, 234), 171, 0, TAU, 70, Color("25475e"), 58, true)
	draw_arc(Vector2(625, 234), 117, 0, TAU, 70, Color("376076"), 20, true)
	_rect(576, 166, 30, 134, UI.MINT)
	_rect(642, 166, 30, 134, UI.MINT)
	_text(portal.portal, 53, 80, 30, UI.MINT, 434, UI.TITLE)
	_text(caption, 47, 236, 104, UI.PAPER, 427, UI.NUMBERS)
	_text(labels.pause, 57, 322, 50, UI.TEXT, 399, UI.TITLE)
	_text(frame.label, 58, 365, 26, UI.SOFT, 435)
