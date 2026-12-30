extends RefCounted
## Pacote gráfico de uma transmissão. A geometria é a mesma no palco e no visor 3D.
## Cada célula reserva sua largura antes da composição dos nomes, títulos e cronômetro.

enum { SHIELD, GOLD, TICKET, WINGS, STRIP, MEDALLION, FINE }
const FORMATS := {
	"pfl": SHIELD, "one": GOLD, "vfl": WINGS, "zen": MEDALLION, "boxe": TICKET,
	"lgc": STRIP, "dwcs": WINGS, "rival": MEDALLION, "reality": TICKET,
	"UEFA": WINGS, "CONMEBOL": STRIP, "CONCACAF": TICKET, "CAF": WINGS,
	"AFC": MEDALLION, "OFC": STRIP,
}

var style := STRIP
var panel := Color("#111521")
var stripe := Color("#B09B75")
var accent := Color.WHITE
var cut := "reta"
var title_font: Font
var small := BrandLogo.font(730, 87)
var number := BrandLogo.font(880, 88)
var signature := ""
var mirrored := false
const Package := preload("res://scripts/ui/brand/org_package.gd")
var package := {}
var family := "rail"
var channel := "CAGEPULSE TV"
var badge := ""
var motif := ""


func configure(look: Dictionary) -> void:
	package = Package.of(look)
	family = package.layout
	motif = package.motif
	channel = String(package.channel).get_slice(" · ", 0).to_upper()
	badge = String(package.badge).to_upper()
	var ident: Dictionary = look.get("ident", {})
	mirrored = bool(look.get("real",{}).get("mirror", false))
	signature = OrgMarks.league(ident)
	if signature == "":
		signature = String(ident.get("league", look.get("key", "")))
	# As casas menores herdam o recorte do emblema e o estilo da sua série.
	cut = String(look.get("cut", "reta"))
	var house := {"seal": MEDALLION, "ladder": SHIELD, "split": WINGS, "rail": STRIP, "ticket": TICKET, "mast": FINE, "slant": GOLD}
	style = int(FORMATS.get(signature, house.get(family, STRIP)))
	# Mundo real: a família que lembra a transmissão da casa (RealOrgs, ficha "tv").
	if look.has("tv"):
		style = int(RealOrgs.TV.get(String(look["tv"]), style))
	panel = look.get("panel", Color("#111521"))
	stripe = look.get("stripe", Color("#B09B75"))
	accent = package.highlight
	title_font = OrgLook.title_font(look)


## Coordenadas em frações da caixa. Os cantos das letras itálicas também têm folga.
static func _part(r: Rect2, x: float, y: float, w: float, h: float) -> Rect2:
	return Rect2(r.position + r.size * Vector2(x, y), r.size * Vector2(w, h))


static func _text(ci: CanvasItem, font: Font, r: Rect2, value: String, scale: float, ink: Color, align := HORIZONTAL_ALIGNMENT_CENTER) -> void:
	if value.is_empty() or r.size.x < 2.0 or r.size.y < 2.0:
		return
	var fs := maxi(1, roundi(r.size.y * scale))
	var limit := r.size.x - 1.0
	var tw := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	if tw > limit:
		fs = maxi(mini(9, fs), floori(fs * limit / tw))
		# Uma abreviação marcada é preferível a invadir a célula do ranking ou do relógio.
		if font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > limit:
			var lo := 0
			var hi := value.length()
			while lo < hi:
				var mid := (lo + hi + 1) / 2
				if font.get_string_size(value.left(mid) + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x <= limit:
					lo = mid
				else:
					hi = mid - 1
			value = value.left(lo).strip_edges() + "…"
	var base := r.position + Vector2(0, r.size.y * 0.5 + fs * 0.35)
	ci.draw_string(font, base, value, align, limit, fs, ink)


static func _logo(ci: CanvasItem, r: Rect2, mark: Texture2D, alpha := 1.0) -> void:
	if mark != null:
		var mh := minf(r.size.y, r.size.x / OrgMarks.aspect(mark))
		OrgMarks.draw_centered(ci, mark, r.get_center(), mh, Color(1, 1, 1, alpha))


## Somente retângulos disjuntos para texto e marca, mesmo com R12 e título no celular.
func layout(w: float, h: float, detail: bool) -> Dictionary:
	var unit := minf(w / 12.8, h / 9.6)
	var bar := minf(w * 0.96, unit * 13.9)
	var bh := unit * 0.8
	var base := Rect2((w - bar) * 0.5, h - bh - unit * 0.17, bar, bh)
	var d := {}
	var label := _part(base, 0.17, -0.51, 0.66, 0.51)
	match style:
		SHIELD:
			# Escudo central com a coroa da PFL. Round à esquerda, tempo à direita.
			d.a = _part(base, 0, 0, 0.328, 1)
			d.b = _part(base, 0.672, 0, 0.328, 1)
			d.rd = _part(base, 0.328, 0, 0.102, 1)
			d.clock = _part(base, 0.57, 0, 0.102, 1)
			d.logo = _part(base, 0.43, -0.12, 0.14, 1.22)
			label = _part(base, 0.22, -0.67, 0.56, 0.55)
		GOLD:
			# O relógio fica em uma lâmina de ouro. A marca e o round fecham as pontas.
			d.logo = _part(base, 0, 0, 0.114, 1)
			d.a = _part(base, 0.114, 0, 0.31, 1)
			d.clock = _part(base, 0.424, 0, 0.152, 1)
			d.b = _part(base, 0.576, 0, 0.31, 1)
			d.rd = _part(base, 0.886, 0, 0.114, 1)
		TICKET:
			# Dois andares no canto direito. O título fica sempre fora das linhas dos nomes.
			base = Rect2(w - unit * 7.65, h - unit * 1.28, unit * 7.42, unit * 1.13)
			d.logo = _part(base, 0, 0, 0.19, 1)
			d.a = _part(base, 0.19, 0, 0.56, 0.5)
			d.b = _part(base, 0.19, 0.5, 0.56, 0.5)
			d.rd = _part(base, 0.75, 0, 0.25, 0.4)
			d.clock = _part(base, 0.75, 0.4, 0.25, 0.6)
			label = _part(base, 0, -0.34, 1, 0.34)
		WINGS:
			d.rd = _part(base, 0, 0, 0.086, 1)
			d.a = _part(base, 0.086, 0, 0.35, 1)
			d.clock = _part(base, 0.44, 0, 0.12, 1)
			d.b = _part(base, 0.564, 0, 0.35, 1)
			d.logo = _part(base, 0.914, 0, 0.086, 1)
		FINE:
			# Barra fina no meio de baixo, como a do Cage Warriors: nome | marca e relógio | nome,
			# com o filete do córner nas pontas e os rounds em tracinhos ao lado do relógio.
			base = Rect2((w - bar * 0.84) * 0.5, h - bh * 0.72 - unit * 0.2, bar * 0.84, bh * 0.72)
			d.a = _part(base, 0, 0, 0.395, 1)
			d.logo = _part(base, 0.395, 0, 0.075, 1)
			d.clock = _part(base, 0.47, 0, 0.1, 1)
			d.rd = _part(base, 0.57, 0, 0.035, 1)
			d.b = _part(base, 0.605, 0, 0.395, 1)
			label = _part(base, 0.24, -0.62, 0.52, 0.56)
		MEDALLION:
			d.a = _part(base, 0, 0, 0.353, 1)
			d.logo = _part(base, 0.353, 0, 0.085, 1)
			d.clock = _part(base, 0.441, -0.19, 0.118, 1.36)
			d.rd = _part(base, 0.562, 0, 0.085, 1)
			d.b = _part(base, 0.647, 0, 0.353, 1)
			label = _part(base, 0.2, -0.7, 0.6, 0.51)
		_:
			d.logo = _part(base, 0, 0, 0.105, 1)
			d.a = _part(base, 0.105, 0, 0.331, 1)
			d.b = _part(base, 0.439, 0, 0.331, 1)
			d.rd = _part(base, 0.77, 0, 0.095, 1)
			d.clock = _part(base, 0.865, 0, 0.135, 1)
			label = _part(base, 0.105, -0.51, 0.665, 0.51)
	if detail:
		d.label = label
	return d


func _athlete(ci: CanvasItem, r: Rect2, side: int, name: String, rank: String, painter: FlagView, nation: String) -> void:
	var corner := UIColors.CORNER_RED if side == 0 else UIColors.CORNER_BLUE
	var ink := Color.WHITE
	var pad := 0.065
	var y := 0.0
	var back := panel.lerp(corner, 0.14)
	match style:
		SHIELD:
			ci.draw_colored_polygon(OrgLook.plate_points(r, "chanfro", side == 1), panel)
			for j in 3:
				var x := 0.04 + 0.026 * j
				ci.draw_colored_polygon(OrgLook.plate_points(_part(r, x if side == 0 else 0.984 - x, 0.25, 0.016, 0.5), "inclinada", side == 1, r.size.x * 0.035), corner)
			ci.draw_rect(_part(r, 0.09, 0, 0.82, 0.05), corner.lightened(0.22))
			pad = 0.125
		GOLD:
			ci.draw_rect(r, Color("#191919"))
			ci.draw_rect(_part(r, 0, 0.89, 1, 0.11), corner.lightened(0.12))
			y = -0.045
			pad = 0.095
		TICKET:
			ci.draw_rect(r, Color("#EDF0F4") if side == 0 else Color("#D3D9E2"))
			ci.draw_rect(_part(r, 0, 0, 0.036, 1), corner)
			ink = Color("#0D1520")
		WINGS:
			ci.draw_colored_polygon(OrgLook.plate_points(r, "ponta", side == 1), back)
			ci.draw_rect(_part(r, 0, 0, 1, 0.075), corner.lightened(0.22))
			pad = 0.09
		FINE:
			ci.draw_rect(r, Color("#2E2F35"))
			ci.draw_rect(_part(r, 0.0 if side == 0 else 0.984, 0, 0.016, 1), corner)
			pad = 0.05
		_:
			ci.draw_rect(r, back)
			ci.draw_rect(_part(r, 0, 0.9, 1, 0.10), corner.lightened(0.26))
			y = -0.045
	var room := _part(r, pad, y, 1.0 - 2 * pad, 1)
	if painter != null and nation != "" and room.size.x > room.size.y * 3.2:
		var width := minf(room.size.y * 0.63, room.size.x * 0.146)
		var right := side == 1 and style != TICKET
		var x := room.end.x - width if right else room.position.x
		painter.paint_on(ci, nation, Rect2(x, room.get_center().y - width / 3.0, width, width * 2.0 / 3.0))
		room.size.x -= width * 1.26
		if not right:
			room.position.x += width * 1.26
	if rank != "":
		var tag := _part(room, 0, 0.24, 0.17, 0.52)
		var champ := rank in ["C", "IC"]
		ci.draw_rect(tag, Color("#FAD47D") if champ else Color("#535F74"))
		_text(ci, small, tag, rank, 0.75, Color("#10131D") if champ else Color.WHITE)
		room = _part(room, 0.205, 0, 0.795, 1)
	var align := HORIZONTAL_ALIGNMENT_LEFT if style == TICKET else HORIZONTAL_ALIGNMENT_CENTER
	if style == FINE:
		align = HORIZONTAL_ALIGNMENT_RIGHT if side == 0 else HORIZONTAL_ALIGNMENT_LEFT
	_text(ci, title_font if title_font != null else small, room, name, 0.54 if style != TICKET else 0.65, ink, align)


## Gravação no cabeçalho. Desenho vetorial limitado à área do grafismo,
## independente da resolução das texturas e do recorte do logotipo.
func _signature(ci: CanvasItem, box: Rect2, ink: Color) -> void:
	var width := maxf(1.0, box.size.y * 0.065)
	match motif:
		"rings","contours","frame":
			for i in 3:
				var inset := 0.12 * i
				var r := _part(box,inset,inset,1-2*inset,1-2*inset)
				if motif == "frame":
					ci.draw_rect(r,ink,false,width)
				else:
					ci.draw_arc(r.get_center(),r.size.y*0.48,-PI*0.75,PI*0.75,24,ink,width,true)
		"bracket","steps","horizon","ropes":
			for i in 3:
				var span := (0.54 + i * 0.20) if motif == "steps" else (0.61 if i == 1 and motif == "bracket" else 1.0)
				ci.draw_rect(_part(box,0,0.10+0.33*i,span,0.135),ink)
		_:
			var lean := 0.22 if motif not in ["bars","ticks"] else 0.0
			for i in 4:
				var pos := box.position + box.size * Vector2(i*0.24,0.90)
				ci.draw_line(pos, pos+box.size*Vector2(lean,-0.82),ink,width*1.8,true)
				if motif in ["mesh","teeth","wings"]:
					ci.draw_line(pos+box.size*Vector2(0,-0.82),pos+box.size*Vector2(lean,0),ink,width,true)


## A emissora usa a mesma construção das abas no menu da casa. O recorte fica
## fora da área de texto. Replays recebem sinal próprio mesmo na tela pequena.
func station(ci: CanvasItem, w: float, u: float, mark: Texture2D, archive: bool) -> void:
	var h := minf(w * 0.052, maxf(12, u * 0.54))
	var at := Vector2(w - 0.32 * u, 0.32 * u)
	var field := Rect2(at.x - h * 5.7, at.y, h * 5.7, h)
	var live := I18n.t("REPLAY" if archive else "AO VIVO")
	var stub := _part(field, 0.54, 1, 0.46, 0.76)
	var tag := _part(field, 0.025, 0.06, 0.23, 0.88)
	var cap := _part(field, 0.29, 0, 0.68, 1)
	var backing := Color(panel, 0.94)
	match family:
		"seal":
			var center := field.position + Vector2(h * 0.84, h * 0.87)
			ci.draw_rect(_part(field, 0.14, 0, 0.86, 1), backing)
			ci.draw_circle(center, h * 0.84, panel, true, -1, true)
			ci.draw_arc(center, h * 0.81, 0, TAU, 44, stripe, h * 0.055, true)
			tag = Rect2(center - Vector2(0.69, 0.49) * h, Vector2(1.38, 0.98) * h)
			cap = _part(field, 0.32, 0, 0.65, 1)
		"ladder", "split":
			ci.draw_rect(_part(field, 0.31, 0, 0.69, 1), backing)
			ci.draw_rect(_part(field, 0, 0, 0.30, 1.76), panel)
			tag = _part(field, 0.034, 0.20, 0.231, 1.36)
			stub = _part(field, 0.31, 1.06, 0.69, 0.70)
			cap = _part(field, 0.33, 0, 0.65, 1)
			ci.draw_rect(_part(field, 0, 0, 0.30, 0.08), stripe)
		"ticket":
			ci.draw_rect(field, backing)
			ci.draw_rect(_part(field, 0.268, 0.12, 0.008, 0.76), accent)
			stub = _part(field, 0, 1, 0.51, 0.76)
		_:
			ci.draw_colored_polygon(OrgLook.plate_points(field, cut, true), backing)
			ci.draw_rect(_part(field, 0.29, 0.92, 0.71, 0.08), stripe)
			cap = _part(field, 0.29, 0, 0.66, 0.92)
	if mark == null:
		_text(ci, number, tag, badge, 0.62, accent)
	else:
		_logo(ci, tag, mark)
	_text(ci, number, cap, channel, 0.60, Color.WHITE)
	ci.draw_rect(stub, accent if archive else Color(panel, 0.90))
	if not archive:
		ci.draw_circle(stub.position + stub.size * Vector2(0.147, 0.50), h * 0.093, Color("#ff4840"), true, -1, true)
	var label := _part(stub, 0.047, 0, 0.906, 1) if archive else _part(stub, 0.21, 0, 0.745, 1)
	_text(ci, small, label, live, 0.65, panel if archive else Color.WHITE)


## O cronômetro da luta abre e fecha as janelas. Uma pausa ou uma troca de
## câmera não dispara uma segunda entrada nem avança o tempo das estatísticas.
func window_at(elapsed: int, remaining: int, archive: bool, boxing: bool) -> String:
	if archive or elapsed < 16:
		return "event"
	if remaining <= 15:
		return ""
	if elapsed >= 30 and elapsed < 40:
		return "reach"
	if elapsed >= 58 and elapsed < 68:
		return "record"
	if elapsed >= 115 and elapsed < 128:
		return "targets"
	if elapsed >= 194 and elapsed < 206 and not boxing:
		return "grappling"
	if elapsed >= 256 and elapsed < 266:
		return "targets"
	return ""


func inset(ci: CanvasItem, w: float, u: float, kind: String, meta: Dictionary, card: Array, rows: Array, bug: Dictionary, boxing: bool) -> void:
	if kind == "":
		return
	var h := minf(w * 0.049, maxf(13, u * 0.56))
	var box := Rect2(u * 0.32, u * 0.32, h * 6.6, h)
	var paper := Color(panel, 0.93)
	var line := _part(box, 0, 1, 1, 0.83)
	if kind == "event":
		var place := String(meta.get("city","")).to_upper()
		var event := String(meta.get("event","")).to_upper()
		var division := I18n.t(String(meta.get("div",""))).to_upper()
		if event.is_empty():
			event = String(package.get("name","")).to_upper()
		# No celular priorize a cidade a uma categoria truncada a meio caminho.
		if place == "":
			place = division
		elif division != "":
			var both := place + "   /   " + division
			if small.get_string_size(both, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x < line.size.x * 0.9 - 1.0:
				place = both
		ci.draw_colored_polygon(OrgLook.plate_points(box, cut), paper)
		ci.draw_rect(_part(box, 0, 0, 0.033, 1), stripe)
		_signature(ci, _part(box, 0.805, 0.18, 0.113, 0.64), Color(accent,0.43))
		_text(ci, number, _part(box, 0.075, 0, 0.70, 1), event, 0.67, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT)
		if place != "":
			ci.draw_rect(line, Color(panel, 0.80))
			_text(ci, small, _part(line, 0.075, 0, 0.90, 1), place, 0.63, accent, HORIZONTAL_ALIGNMENT_LEFT)
		return
	if rows.size() != 2 or card.size() != 2:
		return
	var captions: Array
	var data: Array
	var heading: String
	match kind:
		"targets":
			captions = ["CABEÇA","CORPO"] if boxing else ["CABEÇA","CORPO","PERNAS"]
			data = ["h","c","p"]
			heading = I18n.t("GOLPES CERTOS")
		"grappling":
			var attempts := int(rows[0].get("qa",0)) + int(rows[1].get("qa",0))
			if attempts + int(rows[0].get("sub",0)) + int(rows[1].get("sub",0)) == 0:
				return
			captions = ["QUEDAS","TENT. FINAL."]
			data = ["q","sub"]
			heading = I18n.t("GRAPPLING")
		_:
			captions = ["ENVERGADURA" if kind == "reach" else "CARTEL"]
			data = []
			heading = I18n.t("FICHA TÉCNICA")
	ci.draw_rect(box, paper)
	ci.draw_rect(_part(box, 0, 0, 0.06, 1), UIColors.CORNER_RED)
	ci.draw_rect(_part(box, 0.94, 0, 0.06, 1), UIColors.CORNER_BLUE)
	if not data.is_empty():
		heading += "   /   R%d" % int(bug.get("r",1))
	_text(ci, small, _part(box, 0.075, 0, 0.85, 1), heading, 0.57, accent)
	for i in captions.size():
		ci.draw_rect(line, Color(panel, 0.94 if i % 2 == 0 else 0.83))
		_text(ci, small, _part(line, 0.25, 0, 0.50, 1), I18n.t(captions[i]), 0.60, Color.WHITE)
		for side in 2:
			var value: String
			if data.is_empty():
				value = String(card[side][3 if kind == "reach" else 0])
			else:
				value = str(int(rows[side].get(data[i],0)))
				if data[i] == "q":
					value += "/%d" % int(rows[side].get("qa",0))
			_text(ci, number, _part(line, 0.02 if side == 0 else 0.75, 0, 0.23, 1), value, 0.72, Color.WHITE)
		if kind == "targets":
			var a := int(rows[0].get(data[i],0))
			var b := int(rows[1].get(data[i],0))
			if a+b > 0:
				var split := a / float(a+b)
				ci.draw_rect(_part(line,0,0.93,split,0.07),UIColors.CORNER_RED)
				ci.draw_rect(_part(line,split,0.93,1-split,0.07),UIColors.CORNER_BLUE)
		line.position.y += line.size.y


func score(ci: CanvasItem, w: float, h: float, mark: Texture2D, data: Dictionary, stat: Dictionary, painter: FlagView = null, nations: Array = []) -> void:
	var title := String(data.get("title", ""))
	var cells := layout(w, h, title != "" or not stat.is_empty())
	var clock: Rect2 = cells.clock
	var rd: Rect2 = cells.rd
	var crest: Rect2 = cells.logo
	var clock_ink := Color.WHITE
	var rd_ink := accent
	var round_no := maxi(int(data.get("r", 1)), 1)
	var rounds := clampi(int(data.get("rounds", 3)), 1, 12)
	var time := String(data.get("clock", ""))
	var secs := UfcTv._secs(time)
	var left := clampf(float(secs) / maxi(1,int(data.get("duration",300))),0.0,1.0)
	var late := secs > 0 and secs <= 10
	var unit := minf(w / 12.8, h / 9.6)
	var inset := 0.08
	if cells.has("label"):
		var ribbon: Rect2 = cells.label
		ci.draw_colored_polygon(OrgLook.plate_points(ribbon, cut), Color(panel, 0.98))
		if stat.is_empty():
			_text(ci, small, _part(ribbon, 0.045, 0, 0.91, 1), title, 0.74, accent)
		else:
			_text(ci, number, _part(ribbon, 0.045, 0, 0.21, 1), stat.va, 0.75, Color.WHITE)
			_text(ci, number, _part(ribbon, 0.745, 0, 0.21, 1), stat.vb, 0.75, Color.WHITE)
			_text(ci, small, _part(ribbon, 0.27, 0, 0.46, 1), stat.label, 0.70, accent)
	_athlete(ci, cells.a, 0, data.get("a", ""), data.get("ta", ""), painter, nations[0] if nations.size() == 2 else "")
	_athlete(ci, cells.b, 1, data.get("b", ""), data.get("tb", ""), painter, nations[1] if nations.size() == 2 else "")
	ci.draw_rect(rd, panel.darkened(0.13))
	match style:
		SHIELD:
			ci.draw_rect(clock, panel.darkened(0.13))
			var shape := PackedVector2Array()
			for p: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(0.92, 0.8), Vector2(0.5, 1), Vector2(0.08, 0.8), Vector2(0, 0)]:
				shape.append(crest.position + crest.size * p)
			ci.draw_colored_polygon(shape.slice(0, 5), panel.lightened(0.09))
			ci.draw_polyline(shape, Color("#A0B1CE"), 0.024 * unit, true)
			ci.draw_rect(_part(crest, 0, 0, 1, 0.066), stripe)
			crest = _part(crest, 0.02, 0, 0.96, 0.91)
		GOLD:
			ci.draw_rect(crest, panel)
			ci.draw_rect(clock, Color("#191919"))
			ci.draw_colored_polygon(OrgLook.plate_points(clock.grow_individual(0.09 * unit, 0, 0.09 * unit, 0), "inclinada"), accent)
			clock_ink = panel
			var end_cap := _part(rd, 0.90, 0, 0.10, 1)
			ci.draw_colored_polygon(OrgLook.plate_points(end_cap, "inclinada", false, 0.17 * unit), stripe)
			inset = 0.15
		TICKET:
			ci.draw_rect(crest, panel)
			ci.draw_rect(clock, panel)
			ci.draw_rect(rd, accent)
			rd_ink = OrgLook.ink_on(accent)
			ci.draw_rect(_part(crest, 0, 0, 0.08, 1), stripe)
		WINGS:
			ci.draw_rect(crest, panel)
			ci.draw_colored_polygon(OrgLook.plate_points(clock, "chanfro"), accent)
			clock_ink = panel if mirrored else OrgLook.ink_on(accent)
		FINE:
			ci.draw_rect(crest, Color("#0B0B0D"))
			ci.draw_rect(clock, Color("#0B0B0D"))
			ci.draw_rect(rd, Color("#0B0B0D"))
			inset = 0.06
		MEDALLION:
			ci.draw_rect(crest, panel)
			ci.draw_rect(clock, panel)
			var radius := clock.size.y * 0.5
			ci.draw_circle(clock.get_center(), radius, panel)
			ci.draw_arc(clock.get_center(), radius, -PI / 2, 3 * PI / 2, 48, Color(stripe, 0.35), unit * 0.043, true)
			if secs > 0:
				ci.draw_arc(clock.get_center(), radius, -PI / 2, -PI / 2 + TAU * left, 48, accent, unit * 0.05, true)
			inset = 0.18
		_:
			ci.draw_colored_polygon(OrgLook.plate_points(crest, cut, true), panel)
			ci.draw_rect(clock, accent)
			clock_ink = panel if mirrored else OrgLook.ink_on(accent)
			ci.draw_rect(_part(rd, 0, 0, 0.07, 1), stripe)
	_logo(ci, _part(crest, 0.09, 0.08, 0.82, 0.84), mark)
	if style != MEDALLION:
		var track := _part(clock, 0.09, 0.914, 0.82, 0.058)
		ci.draw_rect(track, Color(clock_ink, 0.23))
		ci.draw_rect(_part(track,0,0,left,1),Color(clock_ink,0.76))
	if late:
		clock_ink = Color("#FF6859") if clock_ink.get_luminance() > 0.5 else Color("#991C12")
	_text(ci, number, _part(clock, inset, 0, 1 - inset * 2, 1), time, 0.45 if style == MEDALLION else 0.68, clock_ink)
	if style == TICKET:
		_text(ci, small, _part(rd, 0.055, 0, 0.89, 1), "R%d / %d" % [round_no, rounds], 0.64, rd_ink)
	elif style == FINE:
		# Um tracinho por round, aceso até o round atual.
		var gap := rd.size.x / float(rounds + 1)
		for i in rounds:
			var x := rd.position.x + gap * (i + 0.6)
			ci.draw_rect(Rect2(x, rd.position.y + rd.size.y * 0.24, maxf(1.0, gap * 0.42), rd.size.y * 0.52), Color(accent, 1.0 if i < round_no else 0.3))
	else:
		_text(ci, small, _part(rd, 0.1, 0.015, 0.8, 0.73), "R%d" % round_no, 0.61, rd_ink)
		var track := _part(rd, 0.20, 0.76, 0.60, 0.061)
		for i in rounds:
			var bar := _part(track, float(i) / rounds, 0, 0.82 / rounds, 1)
			ci.draw_rect(bar, Color(rd_ink, 1.0 if i < round_no else 0.32))


## Placa de nome, resultado e entrevista. Reserva a parte central da imagem para o atleta.
## 3.29: onde fica o retrato em pé sobre a ponta da faixa de `lower`.
func lower_slot(w: float, h: float, progress: float, right: bool) -> Rect2:
	var u := minf(w / 12.8, h / 9.6)
	var pw := minf(w * 0.68, 9.1 * u)
	var ph := 2.04 * u
	var box := Rect2(w - pw - u * 0.28 if right else u * 0.28, h - ph - u * 0.28, pw, ph)
	if not AppSettings.reduce_motion:
		box.position.x += (pw + u * 0.31) * (1.0 - progress) * (1 if right else -1)
	var side := u * 2.9
	var x := box.position.x + u * 0.1 if right else box.end.x - side - u * 0.1
	return Rect2(x, box.position.y - side, side, side)


func lower(ci: CanvasItem, w: float, h: float, progress: float, mark: Texture2D, side: int,
		right: bool, tag: String, name: String, line: String) -> void:
	if progress <= 0:
		return
	var u := minf(w / 12.8, h / 9.6)
	var pw := minf(w * 0.68, 9.1 * u)
	var ph := 2.04 * u
	var box := Rect2(w - pw - u * 0.28 if right else u * 0.28, h - ph - u * 0.28, pw, ph)
	if not AppSettings.reduce_motion:
		box.position.x += (pw + u * 0.31) * (1.0 - progress) * (1 if right else -1)
	var cap := _part(box, 0.52 if right else 0.0,-0.237,0.48,0.237)
	ci.draw_rect(cap,panel)
	_signature(ci,_part(cap,0.045,0.19,0.085,0.62),accent)
	_text(ci,small,_part(cap,0.17,0,0.78,1),channel,0.64,Color.WHITE,HORIZONTAL_ALIGNMENT_LEFT)
	var cc := (UIColors.CORNER_RED if side == 0 else UIColors.CORNER_BLUE) if side >= 0 else stripe
	var pane := _part(box, 0.21, 0, 0.73, 1)
	var sig := _part(box, 0.035, 0.24, 0.15, 0.52)
	var title_ink := Color.WHITE
	var tag_ink := accent
	var line_ink := Color("#DBE1EF")
	ci.draw_colored_polygon(OrgLook.plate_points(box, cut, right, u), Color(panel, 0.97))
	match style:
		SHIELD:
			ci.draw_rect(_part(box, 0.034, 0, 0.935, 0.041), stripe)
			ci.draw_rect(_part(box, 0.188, 0.13, 0.007, 0.74), cc)
			ci.draw_rect(_part(box, 0.21, 0.69, 0.73, 0.012), Color(accent, 0.45))
		GOLD:
			sig = _part(box, 0.795, 0.18, 0.16, 0.64)
			pane = _part(box, 0.056, 0, 0.68, 1)
			ci.draw_colored_polygon(OrgLook.plate_points(_part(pane, 0, 0.018, 1.05, 0.27), "inclinada"), accent)
			ci.draw_colored_polygon(OrgLook.plate_points(_part(pane, 0, 0.934, 1.05, 0.066), "inclinada"), cc)
			tag_ink = panel
		TICKET:
			var paper := _part(box, 0.19, 0.05, 0.77, 0.90)
			ci.draw_rect(paper, Color("#EDF0F4"))
			ci.draw_rect(_part(paper, 0, 0, 0.012, 1), cc)
			tag_ink = cc.darkened(0.14)
			line_ink = panel.lightened(0.20)
			title_ink = panel
		WINGS:
			ci.draw_colored_polygon(OrgLook.plate_points(_part(box, 0.022, 0.09, 0.18, 0.82), "ponta"), cc)
		MEDALLION:
			ci.draw_circle(sig.get_center(), sig.size.y * 0.64, stripe)
			ci.draw_circle(sig.get_center(), sig.size.y * 0.59, cc.darkened(0.53))
		_:
			ci.draw_rect(_part(box, 0.035, 0.913, 0.93, 0.07), cc)
			ci.draw_rect(_part(box, 0.21, 0.0, 0.73, 0.038), stripe)
	_logo(ci, sig, mark)
	_text(ci, small, _part(pane, 0.02, 0.05, 0.96, 0.235), tag, 0.70, tag_ink, HORIZONTAL_ALIGNMENT_LEFT)
	_text(ci, title_font if title_font != null else number, _part(pane, 0, 0.29, 1, 0.385), name, 0.80, title_ink, HORIZONTAL_ALIGNMENT_LEFT)
	_text(ci, small, _part(pane, 0, 0.69, 1, 0.225), line, 0.71, line_ink, HORIZONTAL_ALIGNMENT_LEFT)


## A ficha reaproveita a tipografia e o recorte do placar. O título e os nomes têm
## colunas independentes para o logo não encostar nos sobrenomes em telas estreitas.
## 3.29: onde ficam os dois retratos (o rosto escaneado, quando há) em cima da ficha, sobre a
## coluna de cada um. Mesmas medidas do cartão de `tape`.
func tape_slots(w: float, h: float, progress: float, n_rows: int) -> Array:
	var u := minf(w / 12.8, h / 9.6)
	var width := minf(w * 0.94, u * 11.9)
	var height := u * (1.0 + 0.51 * n_rows)
	var card := Rect2((w - width) * 0.5, h - height - u * 0.2, width, height)
	if not AppSettings.reduce_motion:
		card.position.y += (1.0 - progress) * (height + u * 0.23)
	var side := u * 2.3
	var top := card.position.y - side
	return [Rect2(card.position.x + width * 0.17 - side * 0.5, top, side, side),
		Rect2(card.end.x - width * 0.17 - side * 0.5, top, side, side)]


func tape(ci: CanvasItem, w: float, h: float, progress: float, mark: Texture2D, names: Array, rows: Array, differences: Dictionary = {}) -> void:
	if rows.is_empty() or progress <= 0:
		return
	var u := minf(w / 12.8, h / 9.6)
	var width := minf(w * 0.94, u * 11.9)
	var height := u * (1.0 + 0.51 * rows.size())
	var card := Rect2((w - width) * 0.5, h - height - u * 0.2, width, height)
	if not AppSettings.reduce_motion:
		card.position.y += (1.0 - progress) * (height + u * 0.23)
	var head := _part(card, 0, 0, 1, u * 0.9 / height)
	var body := Rect2(Vector2(card.position.x, head.end.y), Vector2(width, height - head.size.y))
	var light := style == TICKET
	var paper := Color("#E9EDF1") if light else Color(panel, 0.96)
	var ink := panel if light else Color.WHITE
	var secondary := panel.lightened(0.24) if light else accent
	var title := I18n.t("FICHA TÉCNICA")
	ci.draw_rect(body, paper)
	ci.draw_colored_polygon(OrgLook.plate_points(head, cut), panel)
	ci.draw_rect(_part(head, 0.045, 0, 0.91, 0.055), stripe)
	if style == GOLD:
		ci.draw_colored_polygon(OrgLook.plate_points(_part(head, 0.31, 0.05, 0.38, 0.95), "inclinada"), accent)
		_text(ci, small, _part(head, 0.345, 0.03, 0.31, 0.97), title, 0.49, panel)
	else:
		_logo(ci, _part(head, 0.315, 0.1, 0.094, 0.80), mark)
		_text(ci, small, _part(head, 0.425, 0.04, 0.26, 0.96), title, 0.44, accent)
	for i in 2:
		var corner := UIColors.CORNER_RED if i == 0 else UIColors.CORNER_BLUE
		var x := 0.04 if i == 0 else 0.70
		ci.draw_rect(_part(head, x, 0.90, 0.26, 0.10), corner)
		_text(ci, title_font if title_font != null else number, _part(head, x, 0.07, 0.26, 0.83), names[i], 0.6, Color.WHITE)
	if style in [SHIELD, MEDALLION, STRIP]:
		ci.draw_rect(_part(body, 0.315, 0, 0.37, 1), Color(accent, 0.085))
	var rh := 0.97 / rows.size()
	for n in rows.size():
		var line := _part(body, 0, n * rh, 1, rh)
		var row: Array = rows[n]
		if n % 2 == 1:
			ci.draw_rect(line, Color(ink, 0.05))
		_text(ci, small, _part(line, 0.32, 0, 0.36, 1), I18n.t(row[0]).to_upper(), 0.56, secondary)
		var delta := int(differences.get(row[0],0))
		for side in 2:
			var slot := _part(line,0.04 if side == 0 else 0.70,0,0.26,1)
			if (delta > 0 and side == 0) or (delta < 0 and side == 1):
				var chip := _part(slot,0.70,0.12,0.30,0.76)
				ci.draw_rect(chip,panel if light else accent)
				_text(ci,small,chip,"+%d cm" % absi(delta),0.70,Color.WHITE if light else panel)
				slot = _part(slot,0,0,0.67,1)
			_text(ci,number,slot,row[side+1],0.70,ink)
