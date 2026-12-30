extends RefCounted
## Read-only broadcast package. Layout is independent of simulation rules and time.
## UFC/PFL: observed broadcast references. ONE/RIZIN: the owner's supplied visual sheets.
## The frame is a snapshot, never a second clock, result, ranking, or RNG source.
const TITLE := preload("res://assets/fonts/BarlowCondensed-Bold.ttf")
const NUM := preload("res://assets/fonts/BarlowSemiCondensed-Bold.ttf")
const SMALL := preload("res://assets/fonts/BarlowCondensed-SemiBold.ttf")
const GOLD := Color("#D1B36A")
const WHITE := Color("#F7F8FA")
const SILVER := Color("#C7CDD4")
const PANEL := Color("#171B22F5")
const COAL := Color("#080B0EF8")
const PROFILES := ["ufc", "pfl", "one", "rizin"]

static func profile(look: Dictionary, official_ufc: bool) -> String:
	if official_ufc:
		return "ufc"
	var real: Dictionary = look.get("real", {})
	# As ligas espelhadas usam o placar da sua ficha em CompetitionTV.
	if real.get("mirror", false):
		return "neutral"
	var id := String(real.get("id", ""))
	if id in ["pfl", "one", "rizin"]:
		return id
	var ident: Dictionary = look.get("ident", {})
	id = OrgMarks.league(ident)
	return id if id in ["pfl", "one"] else "neutral"

static func snapshot(bug: Dictionary, info: Dictionary, stats: Array, nations: Array, phase: String) -> Dictionary:
	var frame := bug.duplicate(true)
	frame["phase"] = phase
	frame["event"] = String(info.get("event", ""))
	frame["category"] = String(info.get("div", "")).to_upper()
	frame["title_bout"] = bool(info.get("title", false))
	frame["slot"] = String(info.get("slot", "")).to_upper()
	frame["na"] = String(nations[0]) if nations.size() > 0 else ""
	frame["nb"] = String(nations[1]) if nations.size() > 1 else ""
	# Never invent a default 5-minute clock or rounds for other rulesets.
	frame["clock"] = String(bug.get("clock", "—"))
	frame["r"] = maxi(1, int(bug.get("r", 1)))
	frame["rounds"] = maxi(int(frame.r), int(bug.get("rounds", frame.r)))
	frame["stats"] = stats.duplicate(true)
	return frame

static func part(r: Rect2, x: float, y: float, w: float, h: float) -> Rect2:
	return Rect2(r.position + r.size * Vector2(x, y), r.size * Vector2(w, h))

## Every text cell is disjoint. The 320px version is composed, not a scaled desktop overlay.
static func layout(w: float, h: float, profile_id: String) -> Dictionary:
	var bh := clampf(w * 0.073, 22.0, 42.0)
	var bar := Rect2(w * 0.025, h - bh * 1.70 - maxf(6.0, h * 0.025), w * 0.95, bh)
	var center := 0.34 if profile_id == "ufc" else 0.22
	var wing := (1.0 - center) * 0.5
	var out := {"bar":bar, "left":part(bar,0,0,wing,1), "right":part(bar,1-wing,0,wing,1),
		"center":part(bar,wing,0,center,1), "strap":part(bar,0.14,1.10,0.72,0.52)}
	if profile_id == "ufc":
		out.logo = part(out.center,0.025,0.22,0.26,0.56)
		out.clock = part(out.center,0.31,0.02,0.35,0.91)
		out.round = part(out.center,0.70,0.19,0.15,0.62)
		out.track = part(out.center,0.88,0.22,0.10,0.56)
	else:
		out.logo = part(out.center,0.25,-0.50,0.5,0.43)
		out.clock = part(out.center,0.06,0.0,0.88,0.74)
		out.round = part(out.center,0.15,0.77,0.28,0.30)
		out.track = part(out.center,0.48,0.88,0.39,0.07)
	return out

static func fit_text(font: Font, value: String, desired: int, limit: float) -> Dictionary:
	var fs := desired
	while fs > 9 and font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x > limit:
		fs -= 1
	if font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x > limit:
		while value.length() > 1 and font.get_string_size(value + "…",HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x > limit:
			value = value.left(value.length() - 1)
		value += "…"
	return {"text":value,"size":fs}

static func text(ci: CanvasItem, box: Rect2, value: String, font: Font, fraction: float, ink := WHITE, align := HORIZONTAL_ALIGNMENT_CENTER) -> void:
	if box.size.x < 2 or value.is_empty():
		return
	var run := fit_text(font,value,maxi(8,roundi(box.size.y * fraction)),box.size.x - 2)
	ci.draw_string(font, box.position + Vector2(1,box.size.y * 0.5 + float(run.size) * 0.34),run.text,align,box.size.x - 2,run.size,ink)

static func plate(ci: CanvasItem, r: Rect2, cut: float, color: Color, metal := false) -> void:
	var shape := PackedVector2Array([r.position+Vector2(cut,0),Vector2(r.end.x,r.position.y),r.end-Vector2(cut,0),Vector2(r.position.x,r.end.y)])
	ci.draw_colored_polygon(shape,color)
	if metal:
		ci.draw_polyline(PackedVector2Array([shape[0],shape[1],shape[2],shape[3],shape[0]]),SILVER,1.0,true)
		ci.draw_line(shape[0]+Vector2(1,1),shape[1]+Vector2(-1,1),WHITE,0.6,true)

static func mark(ci: CanvasItem, r: Rect2, logo: Texture2D) -> void:
	if logo != null:
		OrgMarks.draw_centered(ci,logo,r.get_center(),minf(r.size.y,r.size.x / OrgMarks.aspect(logo)))

static func athlete(ci: CanvasItem, r: Rect2, frame: Dictionary, side: int, id: String, painter: FlagView) -> void:
	var cc := UIColors.CORNER_RED if side == 0 else UIColors.CORNER_BLUE
	var key := "a" if side == 0 else "b"
	var tag := String(frame.get("t"+key,""))
	var name := String(frame.get(key,"")).to_upper()
	var champ := tag in ["C","IC"]
	var pad := r.size.y * 0.20
	var content := Rect2(r.position+Vector2(pad,0),r.size-Vector2(pad*2,0))
	if id != "ufc":
		plate(ci,r,r.size.y*0.22,PANEL,true)
		ci.draw_rect(part(r,0.05,0.90,0.90,0.08),cc)
		var flagbox := Rect2(content.position + Vector2(0,r.size.y*0.28), Vector2(r.size.y*0.60,r.size.y*0.40))
		if side == 1:
			flagbox.position.x = content.end.x-flagbox.size.x
		var nation := String(frame.get("n"+key,""))
		if painter != null and nation != "":
			painter.paint_on(ci,nation,flagbox)
		var fw := r.size.y*0.72
		if side == 0:
			content.position.x += fw
		content.size.x -= fw
	else:
		ci.draw_rect(r,Color("#292D35EE"))
		ci.draw_rect(part(r,0.97 if side == 0 else 0,0.18,0.03,0.64),cc)
	if tag != "":
		var ch := r.size.y * 0.49
		var chip := Rect2(content.position + Vector2(0,(r.size.y-ch)*0.5),Vector2(ch*(1.35 if tag.length()>1 else 1),ch))
		ci.draw_rect(chip,GOLD if champ else Color("#4A515B"))
		text(ci,chip,tag,NUM,0.85,COAL if champ else WHITE)
		content.position.x += chip.size.x + pad*0.65
		content.size.x -= chip.size.x + pad*0.65
	text(ci,content,name,TITLE,0.69,WHITE,HORIZONTAL_ALIGNMENT_LEFT)

static func draw(ci: CanvasItem, w: float, h: float, id: String, frame: Dictionary, logo: Texture2D, painter: FlagView, stat: Dictionary) -> void:
	if frame.get("phase", "live") != "live" or not id in PROFILES:
		return
	var g := layout(w,h,id)
	var central: Rect2 = g.center
	athlete(ci,g.left,frame,0,id,painter)
	athlete(ci,g.right,frame,1,id,painter)
	if id == "ufc":
		ci.draw_rect(central,COAL)
	elif id == "pfl":
		plate(ci,central.grow(1),central.size.y*0.12,Color("#0B1016"),true)
		plate(ci,g.logo.grow(3),2,COAL,true)
	elif id == "one":
		plate(ci,central.grow(2),central.size.y*0.18,Color("#D8DDE0"),true)
		plate(ci,g.logo.grow(3),2,COAL,false)
	else:
		# Owner's silver half-disc, not the PFL shield or ONE plate.
		var points := PackedVector2Array()
		for n in 33:
			var angle := PI + PI * float(n)/32.0
			points.append(Vector2(central.get_center().x + cos(angle)*central.size.x*0.56,central.end.y + sin(angle)*central.size.y*1.24))
		ci.draw_colored_polygon(points,Color("#D3DAE1"))
		ci.draw_polyline(points,WHITE,1,true)
		plate(ci,g.logo.grow(2),2,COAL,false)
	mark(ci,g.logo,logo)
	var clk := String(frame.get("clock","—"))
	var clock_parts := clk.split(":")
	var sec := int(clock_parts[0]) * 60 + int(clock_parts[1]) if clock_parts.size() == 2 else -1
	var clock_ink := COAL if id in ["one","rizin"] else WHITE
	if sec > 0 and sec <= 10:
		clock_ink = Color("#A91020") if id in ["one","rizin"] else Color("#FF7680")
	text(ci,g.clock,clk,NUM,0.88,clock_ink)
	var nround := int(frame.r)
	if id == "ufc":
		ci.draw_rect(g.round,GOLD)
	text(ci,g.round,"R%d" % nround,NUM,0.80,COAL if id in ["ufc","one","rizin"] else WHITE)
	var track: Rect2 = g.track
	var total := int(frame.rounds)
	var gap := track.size.x / maxi(total,1)
	for i in total:
		ci.draw_rect(Rect2(track.position+Vector2(i*gap,0),Vector2(maxf(1,gap*0.62),track.size.y)),GOLD if i < nround else Color("#606773"))
	var strap: Rect2 = g.strap
	plate(ci,strap,3,Color("#1D222BF5"))
	var current: Dictionary = stat
	if id == "pfl" and current.is_empty() and frame.get("stats",[]).size() == 2:
		var stats: Array = frame.stats
		current = {"label":I18n.t("GOLPES CERTOS")+" · R%d" % nround,
			"va":"%d/%d" % [stats[0].get("g",0),stats[0].get("a",0)],
			"vb":"%d/%d" % [stats[1].get("g",0),stats[1].get("a",0)]}
	if not current.is_empty() and float(current.get("k",1)) > 0.25:
		text(ci,part(strap,0.01,0,0.20,1),String(current.get("va","—")),NUM,0.83)
		text(ci,part(strap,0.22,0,0.56,1),String(current.get("label","")),SMALL,0.79,SILVER)
		text(ci,part(strap,0.79,0,0.20,1),String(current.get("vb","—")),NUM,0.83)
	else:
		var title := String(frame.get("category",""))
		if bool(frame.get("title_bout",false)):
			title += " · " + I18n.t("DISPUTA DE CINTURÃO")
		elif title == "":
			title = String(frame.get("title",""))
		text(ci,part(strap,0.02,0,0.96,1),title,SMALL,0.79,SILVER)
