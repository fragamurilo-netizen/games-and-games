class_name FightTicket
extends Control
## Uma luta em papel de ingresso: o canhoto na cor da liga com os dois rostos, e no corpo quem, quando e quanto (na
## proposta) ou o que está em jogo (na luta marcada). Irmão pequeno do FightPoster, com as mesmas tintas.

const STUB := 0.36

var _inks := {}
var _type: Control
var _paper: ShaderMaterial
var _faces: Array[Portrait] = []
var _head := ""
var _when := ""
var _pay := ""
var _tag := ""


static func of_offer(w: GameWorld, offer: Dictionary) -> FightTicket:
	var me := w.fighter(int(offer.fighter))
	var opp := w.fighter(int(offer.opp))
	var ev := w.event(int(offer.event))
	if me == null or opp == null or ev == null:
		return null
	var t := FightTicket.new()
	t._inks = FightPoster.inks(OrgLook.of_event(w, ev))
	t._head = "%s VS %s" % [me.short_name(), opp.short_name()]
	t._when = " · ".join([RealOrgs.title_of(w, ev, false).get_slice(" · ", 0), GameWorld.fight_date_text(ev.week, false, ev.weekday())])
	t._pay = I18n.t("%s + %s por vitória") % [Fmt.money(float(offer.show)), Fmt.money(float(offer.win))]
	t._tag = I18n.t("Cinturão") if bool(offer.get("title", false)) else (I18n.t("Cinturão interino") if bool(offer.get("interim", false)) else Matchmaker.division_short(me.division))
	t._make(w, me, opp)
	return t


## Uma luta marcada: os dois nomes, o evento com a data e `stake`, o que ela vale.
static func of_bout(w: GameWorld, b: Bout, stake: String) -> FightTicket:
	var ev := w.event(b.event_id)
	var left := w.fighter(b.a)
	var right := w.fighter(b.b)
	if ev == null or left == null or right == null:
		return null
	var t := FightTicket.new()
	t._inks = FightPoster.inks(OrgLook.of_event(w, ev))
	t._head = "%s VS %s" % [left.short_name(), right.short_name()]
	t._when = " · ".join([RealOrgs.title_of(w, ev, false).get_slice(" · ", 0), GameWorld.fight_date_text(ev.week, false, ev.weekday())])
	t._pay = stake
	t._make(w, left, right)
	return t


## O ingresso inteiro vira botão.
func open(go: Callable) -> FightTicket:
	var tap := Button.new()
	tap.name = "Tap"
	tap.theme_type_variation = "CoverOverlay"
	tap.accessibility_name = accessibility_name
	tap.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tap.pressed.connect(func():
		Sfx.click()
		go.call())
	add_child(tap)
	return self


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	custom_minimum_size.y = 138
	resized.connect(_place)
	ready.connect(_place)


func _make(w: GameWorld, me: Fighter, opp: Fighter) -> void:
	_paper = ShaderMaterial.new()
	_paper.shader = FightPoster.SHEET
	_paper.set_shader_parameter(&"paper", FightPoster.PAPER)
	_paper.set_shader_parameter(&"block", _inks["block"])
	_paper.set_shader_parameter(&"torn", Vector4(6, 0, 7, 0))
	material = _paper
	var clip := Control.new()
	clip.clip_contents = true
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip.name = "Canhoto"
	add_child(clip)
	for i in 2:
		var face := Portrait.new()
		face.cutout = true
		face.inked = true
		face.flip = i == 1
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		face.setup(Portraits.spec_of(w, me if i == 0 else opp), 128)
		face.custom_minimum_size = Vector2.ZERO
		_faces.append(face)
		clip.add_child(face)
	_type = Control.new()
	_type.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_type.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_type.draw.connect(_print)
	add_child(_type)
	accessibility_name = _head


func _place() -> void:
	if _type == null or size.x < 40.0:
		return
	var stub := roundf(size.x * STUB)
	_paper.set_shader_parameter(&"extent", size)
	_paper.set_shader_parameter(&"side", stub)
	var clip := _faces[0].get_parent() as Control
	clip.position = Vector2(8, 0)
	clip.size = Vector2(stub - 8.0, size.y)
	var px := size.y * 1.02
	for i in 2:
		_faces[i].size = Vector2(px, px).round()
		_faces[i].position = Vector2(clip.size.x * (0.27 if i == 0 else 0.73) - px * 0.5, size.y - px * 0.90).round()
	queue_redraw()
	_type.queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color.WHITE)


func _print() -> void:
	var stub := roundf(size.x * STUB)
	var x := stub + 16.0
	var room := size.x - x - 20.0
	# O picote entre o canhoto e o corpo.
	var y := 6.0
	while y < size.y - 4.0:
		_type.draw_rect(Rect2(stub - 1.0, y, 2.0, 6.0), FightPoster.PAPER)
		y += 12.0
	var h := size.y
	PosterLabel.print_line(_type, Rect2(x, h * 0.08, room, h * 0.34), _head.to_upper(), roundi(h * 0.33), FightPoster.INK, 108.0)
	PosterLabel.print_line(_type, Rect2(x, h * 0.45, room, h * 0.20), _when.to_upper(), roundi(h * 0.175), FightPoster.INK, 76.0)
	PosterLabel.print_line(_type, Rect2(x, h * 0.68, room, h * 0.20), _pay, roundi(h * 0.185), (_inks["second"] as Color).darkened(0.15) if (_inks["second"] as Color).get_luminance() < 0.35 else FightPoster.INK, 80.0)
