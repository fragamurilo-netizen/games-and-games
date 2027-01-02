extends Control
## O cartaz que sai do ensaio: a arte da noite, as duas fotos tiradas no mesmo estúdio e os nomes em tipo de cartaz. Sabe se montar
## em camadas (`t` de 0 a 1) e se guardar num arquivo só, que vale para a parede da academia e para o celular.
const NightArt := preload("res://scripts/ui/night_art/night_art.gd")
const NightPoster := preload("res://scripts/ui/night_art/night_poster.gd")
const Type := preload("res://scripts/ui/night_art/night_type.gd")
const GRADE := preload("res://scripts/ui/night_art/night_figure.gdshader")
const Editorial := preload("res://scripts/ui/event_type_kit.gd")
const FOLDER := "user://cartazes"
## Largura sobre altura.
const SHAPE := 0.667
const INK := Color("#0D0D0F")

var t := 1.0 ## quanto do cartaz já entrou
var _plan := {}
var _w: GameWorld
var _b: Bout
var _ev: FightEvent
var _mine: TextureRect
var _his: TextureRect
var _foot: Control
var _names: Array[Control] = []
var _lines: Array[Control] = []
var _title: Control
var _logo: TextureRect
var _hold: Control


## `mine` e `his`: {"tex", "span", "cx"}, como saem da máquina fotográfica.
func make(w: GameWorld, b: Bout, f: Fighter, mine: Dictionary, his: Dictionary) -> void:
	_w = w
	_b = b
	_ev = w.event(b.event_id)
	clip_contents = true
	mouse_filter = MOUSE_FILTER_IGNORE
	var back := ColorRect.new()
	back.color = INK
	back.mouse_filter = MOUSE_FILTER_IGNORE
	back.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(back)
	_hold = Control.new()
	_hold.mouse_filter = MOUSE_FILTER_IGNORE
	_hold.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_hold)
	_plan = NightArt.mount(_hold, w, _ev, b)
	_plan.number = ""
	var o := w.fighter(b.other(f.id))
	_his = _photo(his, _plan.right)
	_mine = _photo(mine, _plan.left)
	_foot = Control.new()
	_foot.mouse_filter = MOUSE_FILTER_IGNORE
	_foot.draw.connect(_draw_foot)
	add_child(_foot)
	var ident := Promotions.identity(w, _ev)
	var face: Font = Editorial.font("headline", ident)
	_title = _type(RealOrgs.title_of(w, _ev, false), face, Color(1, 1, 1, 0.97))
	_names = [_type(f.short_name(), face, Color.WHITE), _type(o.short_name(), face, Color.WHITE)]
	var when := GameWorld.fight_date_text(_ev.week, false)
	_lines = [_type(NightPoster.stake(b, _plan), Fonts.cut(850.0, 74.0), _plan.accent), _type("%s  ·  %s" % [when, _ev.city] if _ev.city != "" else when, Fonts.cut(850.0, 74.0), Color(1, 1, 1, 0.94))]
	var logo := OrgMarks.logo(ident, true)
	if logo == null:
		logo = OrgLook.mark(OrgLook.of(ident), 256)
	if logo != null:
		_logo = TextureRect.new()
		_logo.texture = logo
		_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_logo.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(_logo)
	resized.connect(place)
	place()


func _photo(shot: Dictionary, ink: Color) -> TextureRect:
	var r := TextureRect.new()
	r.texture = shot.get("tex")
	r.set_meta(&"span", float(shot.get("span", 1.3)))
	r.set_meta(&"cx", float(shot.get("cx", 0.0)))
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	r.mouse_filter = MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = GRADE
	m.set_shader_parameter(&"grade", 0)
	m.set_shader_parameter(&"ink", ink)
	r.material = m
	add_child(r)
	return r


func _type(text: String, face: Font, ink: Color) -> Control:
	var c: Control = Type.make(text, face, Rect2(0, 0, 10, 10), ink)
	add_child(c)
	return c


## Cada camada entra na sua vez: eu, ele, os nomes, o pé.
func _in(from: float, to: float) -> float:
	return 1.0 - pow(1.0 - clampf((t - from) / (to - from), 0.0, 1.0), 3.0)


func place() -> void:
	if _mine == null or size.x < 8.0:
		return
	var s := size
	# Os dois na mesma escala: quem é mais alto na vida é mais alto no cartaz.
	var scale_ := s.x / 1.20
	_figure(_mine, s.x * 0.315, scale_ * 1.05, s.y * 0.745, -s.x * (1.0 - _in(0.0, 0.34)))
	_figure(_his, s.x * 0.715, scale_, s.y * 0.735, s.x * (1.0 - _in(0.16, 0.50)))
	_foot.size = s
	_foot.queue_redraw()
	var pad := s.x * 0.055
	var wide := s.x - pad * 2.0
	_lay_out(_title, Rect2(pad + wide * 0.20, s.y * 0.026, wide * 0.80, s.y * 0.052), _in(0.0, 0.2))
	if _logo != null:
		_logo.position = Vector2(pad, s.y * 0.022)
		_logo.size = Vector2(wide * 0.17, s.y * 0.060)
	_lay_out(_names[0], Rect2(pad, s.y * 0.725, wide * 0.90, s.y * 0.085), _in(0.46, 0.66))
	_lay_out(_names[1], Rect2(pad + wide * 0.10, s.y * 0.822, wide * 0.90, s.y * 0.085), _in(0.58, 0.80))
	_lay_out(_lines[0], Rect2(pad, s.y * 0.925, wide * 0.43, s.y * 0.023), _in(0.80, 1.0))
	_lay_out(_lines[1], Rect2(pad + wide * 0.53, s.y * 0.925, wide * 0.47, s.y * 0.023), _in(0.80, 1.0))


func _figure(r: TextureRect, mid: float, per_m: float, foot: float, off: float) -> void:
	var high := float(r.get_meta(&"span")) * per_m
	r.size = Vector2(high * 0.889, high)
	r.position = Vector2(mid + float(r.get_meta(&"cx")) * per_m - r.size.x * 0.5 + off, foot - high)


func _lay_out(c: Control, box: Rect2, k: float) -> void:
	c.visible = k > 0.0
	c.position = box.position + Vector2(0, box.size.y * 0.7 * (1.0 - k))
	c.size = box.size
	c.modulate.a = k
	c.queue_redraw()


## Chapa do pé, cortada em diagonal, com um fio da cor de cada lado.
func _draw_foot() -> void:
	var s := _foot.size
	var k := _in(0.34, 0.56)
	if k <= 0.0:
		return
	var drop := s.y * 0.32 * (1.0 - k)
	var l := s.y * 0.715 + drop
	var r := s.y * 0.690 + drop
	if l >= s.y:
		return
	_foot.draw_colored_polygon(PackedVector2Array([Vector2(0, l), Vector2(s.x, r), Vector2(s.x, s.y + 2.0), Vector2(0, s.y + 2.0)]), INK)
	var thick := s.y * 0.007
	var mid := s.x * 0.5
	var cut := lerpf(l, r, 0.5)
	_foot.draw_colored_polygon(PackedVector2Array([Vector2(0, l - thick), Vector2(mid, cut - thick), Vector2(mid, cut), Vector2(0, l)]), (_plan.left as Color).lightened(0.15))
	_foot.draw_colored_polygon(PackedVector2Array([Vector2(mid, cut - thick), Vector2(s.x, r - thick), Vector2(s.x, r), Vector2(mid, cut)]), (_plan.right as Color).lightened(0.15))


## Guarda o cartaz pronto num arquivo. Devolve o caminho, ou "" quando não deu para desenhar.
static func bake(host: Node, w: GameWorld, b: Bout, f: Fighter, mine: Dictionary, his: Dictionary, tag: String, fine: bool) -> String:
	var tall := 960 if fine else 720
	var vp := SubViewport.new()
	vp.size = Vector2i(roundi(tall * SHAPE), tall)
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	host.add_child(vp)
	var art := (load("res://scripts/ui/fightweek/shoot_poster.gd") as GDScript).new() as Control
	vp.add_child(art)
	art.size = Vector2(vp.size)
	art.make(w, b, f, mine, his)
	# A arte de fundo também é pintada fora da tela: espera os quadros dela.
	for i in 5:
		await RenderingServer.frame_post_draw
		if not is_instance_valid(vp):
			return ""
	var img := vp.get_texture().get_image()
	vp.queue_free()
	if img == null or img.is_empty():
		return ""
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FOLDER))
	var path := "%s/%s.webp" % [FOLDER, tag]
	return path if img.save_webp(path, true, 0.86) == OK else ""


## O cartaz guardado, ou null quando o arquivo não veio junto (outro aparelho).
static func stored(row: Dictionary) -> Texture2D:
	var path := String(row.get("p", ""))
	if path == "" or not FileAccess.file_exists(path):
		return null
	var img := Image.load_from_file(path)
	return ImageTexture.create_from_image(img) if img != null and not img.is_empty() else null
