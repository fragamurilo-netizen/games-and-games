extends RefCounted
## Uma régua para as duas câmeras. A bandeira, o cartel e o nome têm
## espaço próprio. O apelido nunca toma largura do sobrenome.
const Ink := preload("res://scripts/ui/fight2d/broadcast_score.gd")
const RED := Color("#EC2847")
const BLUE := Color("#3588FF")
const GOLD := Color("#F5CA80")


static func _line(ci: CanvasItem, area: Rect2, msg: String, px: float, col: Color, face: Font) -> void:
	var fit := Ink.fit_text(face, msg, roundi(px), area.size.x)
	var at := area.position + Vector2(0, area.size.y * 0.5 + fit.size * 0.32)
	ci.draw_string(face, at.round(), fit.text, HORIZONTAL_ALIGNMENT_LEFT, area.size.x, fit.size, col)


static func _band(ci: CanvasItem, box: Rect2, a: Color, b: Color) -> void:
	var p := box.position
	var q := box.end
	ci.draw_polygon(PackedVector2Array([p,Vector2(q.x,p.y),q,Vector2(p.x,q.y)]), PackedColorArray([a,b,b,a]))


static func _name(ci: CanvasItem, dim: Vector2, k: float, accent: Color, kicker: String, name: String,
		info: String, foot: String, painter: FlagView = null, country := "", record := "", foot_alpha := 1.0) -> void:
	if k < 0.01:
		return
	var landscape := dim.x > dim.y * 1.15
	var w := minf(dim.x * (0.404 if landscape else 0.92), minf(dim.y * 1.06, 680.0))
	w = maxf(w, minf(dim.x * 0.92, 244.0))
	var row := minf(w * 0.077, dim.y * (0.040 if landscape else 0.048))
	var pad := row * 0.52
	var left := dim.x * 0.04
	var base := dim.y * 0.952 + (1.0-k) * row * 1.35
	var box := Rect2(left, base - 4.55*row, w, row*4.55)
	var cap := Ink.part(box, 0, 0, 1, 0.23)
	var paper := Ink.part(box, 0, 0.23, 1, 0.48)
	var note := Ink.part(box, 0, 0.71, 1, 0.29)
	var white := Color(1,1,1,k)
	var gold := Color(accent.lerp(Color.WHITE,0.44),k)
	_band(ci, box, Color(0.012,0.02,0.038,0.97*k), Color(0.037,0.047,0.072,0.9*k))
	_band(ci, cap, Color(accent.darkened(0.37),k),Color(accent,0.06*k))
	_band(ci, Rect2(box.position, Vector2(w*k,1.6)), Color(accent,k), Color(1,1,1,0.22*k))
	_band(ci, note, Color(0.85,0.88,0.92,0.98*k),Color(0.98,0.98,0.99,0.94*k))
	var x := left + pad
	if painter != null and country != "":
		UfcTv.flag(ci,painter,country,Rect2(x,cap.position.y+row*0.19,row*1.03,row*0.69),k)
		x += row*1.41
	var r := 0.0
	if not record.is_empty():
		r = w*0.27
		var value := Rect2(cap.end.x-r,cap.position.y,r-pad,cap.size.y)
		Ink.text(ci, value, record, UfcTv.num(), 0.68, white, HORIZONTAL_ALIGNMENT_RIGHT)
	_line(ci, Rect2(x,cap.position.y,cap.end.x-x-pad-r,cap.size.y),kicker,row*0.67,white,UfcTv.mid())
	var area := paper.grow_individual(-pad,0,-pad,0)
	var split := not info.is_empty() and area.size.x >= 255.0
	if split:
		var tag := Ink.part(area,0,0.02,1,0.325)
		_line(ci,tag,info,row*0.62,gold,UfcTv.mid())
		area = Ink.part(area,0,0.284,1,0.694)
	_line(ci,area,name,row*(1.46 if split else 1.64),white,UfcTv.heavy())
	_line(ci,note.grow_individual(-pad,0,-pad,0),foot,row*0.75,Color(0.025,0.04,0.07,k * foot_alpha),UfcTv.mid())
	ci.draw_rect(Rect2(box.position, Vector2(maxf(2.0,row*0.116),box.size.y)),Color(accent,k))


static func corridor(stage: FightStage2D, dim: Vector2) -> void:
	var walk := stage._wk
	var i := walk.who()
	var data: Dictionary = walk.cast[i]
	var f: Fighter = data.f
	var t := walk.local_t()
	var k := smoothstep(0.45,0.86,t)*(1.0-smoothstep(8.12,8.42,t))
	var rank := stage._rank_tag(i)
	var top := I18n.t("CANTO VERMELHO" if i == 0 else "CANTO AZUL")
	if rank != "":
		top += "   /   " + rank
	var alias := String(stage._info[i].get("nick",""))
	var tag := stage.style_name(i).to_upper() if alias.is_empty() else "“%s”" % alias.to_upper()
	var foot := String(data.song)
	if not AppSettings.music or foot.is_empty():
		foot = f.city if not f.city.is_empty() else String(stage._info[i].get("land",""))
		foot = foot.to_upper() + ("    /    " if not foot.is_empty() else "") + str(f.height_cm) + " cm"
	if t >= 3.33:
		if alias.is_empty():
			tag = String(stage._info[i].get("land","")).to_upper()
		foot = "%s    /    %d cm    /    %s  %d cm" % [stage.style_name(i), f.height_cm, I18n.t("Envergadura"), f.reach_cm]
	if t >= 6.5:
		foot = String(data.profile)
	var fade := 1.0 if AppSettings.reduce_motion else smoothstep(0.0, .14, minf(absf(t-3.33), absf(t-6.5)))
	_name(stage._ci, dim, k, RED if i == 0 else BLUE, top, String(stage._info[i].name).to_upper(),
		tag, foot, stage._flagp, stage._nat(i), f.record_text(), fade)


static func host(stage: FightStage2D, dim: Vector2) -> void:
	var t := stage._loc_t
	var k := smoothstep(0.16,0.5,t)*(1.0-smoothstep(2.76,3.15,t))
	var rounds := int(stage.bout_info.get("rounds",stage.bug.get("rounds",3)))
	var line := I18n.t("%d rounds!") % rounds
	if bool(stage.bout_info.get("title",false)):
		line = I18n.t("Pelo cinturão!")
	var city := String(stage.bout_info.get("city",""))
	_name(stage._ci, dim, k, GOLD, I18n.t("APRESENTAÇÃO"),stage.program.host.to_upper(),
		"", (city + "   /   " if not city.is_empty() else "") + line.to_upper())
