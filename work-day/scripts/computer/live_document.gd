extends Control
## Só o monitor autorizado mais próximo recebe esta janela. O texto é o
## parágrafo do modelo que vai para o arquivo ao fim da produção.
const UI = preload("res://scripts/ui/office_theme.gd")
const View = preload("res://scripts/computer/workstation.gd").View
const INK := Color("183841")
const MUTED := Color("476368")
const GREEN := Color("147461")
const SIZE := Vector2i(832,468)
var labels: Dictionary = DB._read("computer/live_screen.json", {})
var frame := {}
var portal := {}
var caption := ""
var visible_text := ""
var pointer := Vector2.ZERO
var work_clock := 0.0
var _lines := PackedStringArray()


func refresh(row: Dictionary, catalog: Dictionary, stamp: String) -> bool:
	if frame == row and caption == stamp and portal == catalog:
		return false
	caption = stamp
	frame = row
	portal = catalog
	work_clock = row.clock
	var mode := int(row.mode)
	var text := str(catalog.brief)
	var fraction := fposmod(work_clock / 16.0, 1.0)
	if mode in [View.EDIT,View.REVIEW]:
		text = str(catalog.sample if row.version == 1 else catalog.revision)
		fraction = row.progress
	elif mode == View.MAIL:
		text = labels.receipt
		fraction = 1.0
	elif mode == View.SUPPORT:
		text = labels.private
		fraction = 1.0
	visible_text = text.left(floori(text.length()*fraction + 0.000001))
	_lines = _wrap(visible_text,526)
	var movement := fposmod(work_clock / 5.76, 1.0)
	var menu := Vector2(151, 119 + 51*mini(mode-1,3))
	var line := Vector2(237,212)
	if not _lines.is_empty():
		line += Vector2(UI.FACE.get_string_size(_lines[-1],HORIZONTAL_ALIGNMENT_LEFT,-1,20).x,25*(_lines.size()-1))
	var hover := smoothstep(0.05,0.37,movement)*(1-smoothstep(0.78,0.98,movement))
	pointer = menu.lerp(line+Vector2(8,4),hover)
	pointer.y -= 44 * hover * (1.0-hover)
	queue_redraw()
	return true


static func _wrap(s: String, width: int) -> PackedStringArray:
	var lines := PackedStringArray()
	var line := ""
	for word: String in s.split(" ", false):
		var next := line + " " + word if line != "" else word
		if UI.FACE.get_string_size(next, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x > width:
			lines.append(line)
			next = word
		line = next
	if line != "":
		lines.append(line)
	return lines


func _text(text: String, x: float, y: float, size_px: int, color: Color, width: int, font: Font = UI.FACE) -> void:
	draw_string(font,Vector2(x,y),text,HORIZONTAL_ALIGNMENT_LEFT,width,size_px,color)


func _rect(x: float, y: float, w: float, h: float, color: Color) -> void:
	draw_rect(Rect2(x,y,w,h),color)


func _draw() -> void:
	if frame.is_empty():
		return
	var mode := int(frame.mode)
	var is_file := mode == View.EDIT or mode == View.REVIEW
	var app_index := mini(mode-1,3)
	var title := str(frame.get("project", portal.category))
	var detail := str(portal.category)
	if is_file:
		detail = str(portal.document) + "    /    " + str(labels.label).format({"n":frame.version})
	elif mode == View.MAIL:
		title = labels.mail
		detail = labels.send
	elif mode == View.SUPPORT:
		title = labels.ticket
		detail = labels.record
	_rect(0,0,832,468,UI.WELL)
	_rect(0,40,832,428,Color("1a5457"))
	_rect(84,55,707,363,Color("80baab"))
	_rect(84,55,707,21,Color("296d70"))
	_rect(34,76,779,373,Color("113137"))
	_rect(193,76,620,373,Color("f5f3e9"))
	_rect(193,76,620,43,Color("e1e8df"))
	_rect(0,0,11,40,UI.GOLD)
	_text(str(portal.portal).to_upper(),27,28,22,UI.TEXT,650,UI.TITLE)
	_text(caption,718,28,20,UI.MINT,105,UI.NUMBERS)
	for i in 3:
		draw_circle(Vector2(57+19*i,99),5,[UI.RED,UI.GOLD,UI.MINT][i])
	for i in 4:
		var top := 128+i*51
		if app_index == i:
			_rect(34,top-5,159,44,Color("26545a"))
			_rect(34,top-5,5,44,UI.MINT)
		_text(labels.menu[i],51,top+23,21,UI.MINT if app_index==i else UI.SOFT,139)
	_text(str(frame.app).to_upper(),223,105,20,INK,304,UI.TITLE)
	draw_circle(Vector2(595,98),5,GREEN)
	_text(labels.status[mode],609,105,17,GREEN,198)
	_text(title,225,159,34,INK,565,UI.TITLE)
	_text(detail,226,186,18,MUTED,567)
	for i in mini(_lines.size(),6):
		_text(_lines[i],226,220+i*25,20,INK,545)
	if mode in [View.PROJECT, View.EDIT] and int(work_clock*2.6)%2 == 0:
		var x := UI.FACE.get_string_size(_lines[-1], HORIZONTAL_ALIGNMENT_LEFT,-1,20).x if not _lines.is_empty() else 0.0
		_rect(228+x,203+25*maxi(0,_lines.size()-1),2,20,GREEN)
	var footer := str(labels.progress if mode == View.PROJECT else labels.status[mode])
	if mode == View.REVIEW:
		footer = str(labels.review)
	if mode == View.MAIL:
		footer = str(labels.private)
	_text(footer,226,386,21,GREEN,453)
	_rect(226,406,545,10,Color("d3dfd6"))
	_rect(226,406,545.0*frame.progress,10,GREEN)
	if mode != View.MAIL:
		_text("%d%%" % floori(100*frame.progress),707,386,21,INK,100,UI.NUMBERS)
	var cursor := PackedVector2Array([Vector2(0,0),Vector2(2,29),Vector2(9,22),Vector2(16,32),Vector2(21,29),Vector2(15,19),Vector2(25,18)])
	for i in cursor.size():
		cursor[i] += pointer
	draw_colored_polygon(cursor,UI.GOLD)
	cursor.append(cursor[0])
	draw_polyline(cursor,UI.WELL,2.0,true)
