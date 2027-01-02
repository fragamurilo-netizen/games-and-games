extends Control
## O atleta no estúdio de foto, girando até o lugar do corpo que está à venda. A marca da proposta aparece costurada nele
## antes de assinar: é a mesma prancha que ele veste na luta.
const View := preload("res://scripts/ui/gym3d/place_view.gd")
const Place := preload("res://scripts/ui/gym3d/place_set.gd")
const Base := preload("res://scripts/ui/gym3d/place_gym.gd")
const Body := preload("res://scripts/ui/gym3d/walk_body.gd")
const Lens := preload("res://scripts/ui/gym3d/place_lens.gd")
const KitBrands := preload("res://scripts/ui/fight2d/kit_brands.gd")
const Brands := preload("res://scripts/systems/athlete_brands.gd")
const Day := preload("res://scripts/systems/gym_day.gd")
const M := ArenaBowl.METER
## Lugar: [giro do corpo a partir da frente, altura da mira, quanto cabe no quadro, roupa, pose].
const LOOKS := {
	"lateral": [-1.16, 0.86, 1.18, "balanca", "cruza"],
	"frente": [0.80, 0.86, 1.18, "balanca", "cruza"],
	"tras": [PI - 0.30, 0.90, 1.18, "balanca", "calmo"],
	"camisa": [0.20, 1.24, 1.28, "entrada", "cintura"],
	"treino": [-0.22, 1.24, 1.28, "treino", "cruza"],
	"redes": [0.16, 1.24, 1.34, "treino", "muque"],
	"todo": [0.22, 0.93, 2.12, "balanca", "cruza"],
}
const FRONT := PI * 0.5


class Studio extends Base:
	func build(place: Place, _d: Dictionary) -> void:
		s = place
		tier = 1
		s.size = Vector3(9.0, 4.0, 8.0)
		s.ambience = Color(0.20, 0.20, 0.215)
		s.lamp(Vector3(-2.6, 2.9, 1.0), Color(1.0, 0.97, 0.92), 1.10, 5.0)
		s.lamp(Vector3(2.9, 2.4, 0.4), Color(0.86, 0.92, 1.0), 0.70, 4.6)
		s.lamp(Vector3(0.0, 1.4, -2.2), Color(1.0, 0.96, 0.90), 0.55, 3.6)
		var paper := Color("#2B2D32")
		s.plane(Vector3(-4.5, 0, -3.2), Vector3(9.0, 0, 0), Vector3(0, 0, 8.0), Color("#26282C"), Place.CONCRETE, Color("#1B1C20"), 0.5)
		s.plane(Vector3(-4.5, 0, -3.2), Vector3(0, 4.0, 0), Vector3(9.0, 0, 0), Color("#15161A"), Place.PAINT)
		# O rolo de papel: desce da barra e escorre pelo chão até debaixo dele.
		var line := PackedVector3Array()
		for i in 15:
			var t := i / 14.0
			line.append(Vector3(0, lerpf(3.1, 0.55, t / 0.5), -2.0) if t <= 0.5 else Vector3(0, 0.006 + 0.544 * pow(1.0 - (t - 0.5) / 0.5, 2.6), lerpf(-2.0, 1.25, pow((t - 0.5) / 0.5, 1.25))))
		for i in line.size():
			line[i].x = -1.75
		s.sweep(line, Vector3(3.5, 0, 0), paper, Place.PAINT)
		s.tube(Vector3(-2.0, 3.1, -2.03), Vector3(2.0, 3.1, -2.03), 0.045, STEEL)
		for k: float in [-1.0, 1.0]:
			s.tube(Vector3(2.0 * k, 0, -2.05), Vector3(2.0 * k, 3.2, -2.05), 0.028, STEEL)
			# As caixas de luz de cada lado.
			s.tube(Vector3(2.55 * k, 0, -0.5), Vector3(2.55 * k, 2.2, -0.5), 0.022, BLACK)
			s.box(Vector3(2.45 * k, 2.15, -0.45), Vector3(0.10, 1.10, 0.74), BLACK, Place.CLOTH, -0.55 * k)
			s.box(Vector3(2.39 * k, 2.15, -0.42), Vector3(0.02, 1.02, 0.66), Color(1.0, 0.98, 0.94), Place.GLOW, -0.55 * k)
		place.flush()


var area := Rect2(0, 0, 1, 1) ## parte da cena que a tela deixa livre
var torn := Vector4.ZERO
var _w: GameWorld
var _f: Fighter
var _view: View
var _set: Studio
var _bodies := {} ## roupa -> corpo
var _place := "todo"
var _try := {} ## lugar -> nome em prova
var _face := 0.0
var _flash := 0.0


func _init() -> void:
	clip_contents = true
	mouse_filter = MOUSE_FILTER_IGNORE
	resized.connect(_frame.bind(true))


func cast(w: GameWorld, f: Fighter) -> void:
	_w = w
	_f = f
	_view = View.new()
	add_child(_view)
	_set = Studio.new()
	_view.build(func(room: Node3D) -> void: _set.build(room, {}))
	_view.busy = true
	_view.mood("estudio", Color("#FFE9CF"), Color("#CFE0FF"))
	_wear("balanca")
	_face = FRONT + float(LOOKS.todo[0])
	_view.hero.yaw = _face
	_pose()
	_frame(true)


func _wear(garb: String) -> Body:
	if not _bodies.has(garb):
		var t := Day.home(_w)
		var c1 := t.color1 if t != null else Color("#3B4A5C")
		var b := Body.new()
		b.athlete(_view.room, _f, garb, _f_shirt(garb, c1), c1, t.short if t != null else "")
		b.wait = Body.CALM
		_bodies[garb] = b
		_view.put_hero(b, Vector2(0, -0.35), _face)
	for k: String in _bodies:
		var b: Body = _bodies[k]
		b.root.visible = k == garb
	var me: Body = _bodies[garb]
	_view.hero = me
	return me


func _f_shirt(garb: String, c1: Color) -> Color:
	return Color("#15171B") if garb == "entrada" else (Color("#DAD8D2") if c1.get_luminance() < 0.35 else Color("#1D1F25"))


func show_place(place: String, brand := "") -> void:
	_try = {place: brand} if brand != "" else {}
	var now: Array = LOOKS.get(place, LOOKS.todo)
	var was := String(LOOKS[_place][3]) if LOOKS.has(_place) else ""
	_place = place if LOOKS.has(place) else "todo"
	if was != String(now[3]) or _view.hero == null:
		_wear(String(now[3]))
	_pose()
	_sew()
	_frame(was != String(now[3]))


func _pose() -> void:
	if _view != null and _view.hero != null:
		_view.hero.perform(String(LOOKS[_place][4]), {"blind": _place != "redes"})


## Assinou: o flash do fotógrafo e a marca fica.
func stitch(place: String) -> void:
	_try = {}
	show_place(place)
	_flash = 1.0
	_view.pop(1.0)
	_view.kick_camera(0.25)
	AudioManager.play("win", -10.0)


## Costura o que está vendido e o que está em prova, sem refazer o corpo.
func _sew() -> void:
	var b := _view.hero
	if b == null or b.body == null:
		return
	var names := ["", "", ""]
	var slots := 0
	for row: Array in [["lateral", 0, 1], ["tras", 1, 8], ["frente", 2, 4]]:
		var word := _name_at(String(row[0]))
		if word != "":
			names[row[1]] = word
			slots |= int(row[2])
	var shirt := _name_at("camisa" if String(LOOKS[_place][3]) == "entrada" else "treino")
	for mat: ShaderMaterial in _cloths(b.body.skel):
		var kind := mat.shader.resource_path.get_file()
		if kind == "human_cloth.gdshader":
			var sheet := KitBrands.sheet(names)
			mat.set_shader_parameter("brands", sheet.map)
			mat.set_shader_parameter("brand_size", sheet.size)
			mat.set_shader_parameter("brand_ink", Wardrobe.badge_ink(b.rig.shorts, false))
			mat.set_shader_parameter("side_ink", Wardrobe.badge_ink(b.rig.trim if b.rig.kit_stripe else b.rig.shorts, false))
			mat.set_shader_parameter("brand_slots", slots)
		elif kind == "shirt.gdshader":
			var sheet := KitBrands.sheet([shirt, shirt])
			mat.set_shader_parameter("marks", sheet.map)
			mat.set_shader_parameter("mark_size", sheet.size)


func _name_at(place: String) -> String:
	if Brands.league_owns(_w, _f, place):
		return ""
	return String(_try.get(place, String(Brands.at(_w, place).get("s", ""))))


static func _cloths(from: Node) -> Array:
	var out: Array = []
	for n: Node in from.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for m: Variant in [mi.material_override] + range(mi.mesh.get_surface_count() if mi.mesh != null else 0).map(func(i: int) -> Variant: return mi.get_active_material(i)):
			if m is ShaderMaterial and (m as ShaderMaterial).shader != null and not out.has(m):
				out.append(m)
	return out


func _frame(cut := false) -> void:
	if _view == null or _view.hero == null or size.x < 50.0:
		return
	var l: Array = LOOKS[_place]
	var span := float(l[2])
	var shot := Lens.eye(size, Vector3(0, float(l[1]) * _f.height_cm / 179.0, -0.35), Vector2(0.72, span), Vector3(0.0, 0.10, 1.0), 30.0, area, 5.6)
	_view.shot(shot[0], shot[1], shot[2], cut)


func _process(delta: float) -> void:
	if _view == null or _view.hero == null or not is_visible_in_tree():
		return
	var goal := FRONT + float(LOOKS[_place][0])
	_face = lerp_angle(_face, goal, 1.0 if AppSettings.reduce_motion else 1.0 - exp(-minf(delta, 0.1) * 7.0))
	_view.hero.yaw = _face
	_view.hero.root.rotation.y = -_face
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta * 2.4)
		queue_redraw()


## O símbolo da marca em branco, recortado, para a tela desenhar ao lado do nome.
static func logo(word: String) -> Texture2D:
	var sheet := KitBrands.sheet([word])
	var wide := KitBrands.TALL
	var src: Image = (sheet.map as Texture2D).get_image()
	src.clear_mipmaps()
	src = src.get_region(Rect2i(0, 0, wide, KitBrands.TALL))
	src.convert(Image.FORMAT_L8)
	var l := src.get_data()
	var la := PackedByteArray()
	la.resize(l.size() * 2)
	la.fill(255)
	for i in l.size():
		la[i * 2 + 1] = l[i]
	return ImageTexture.create_from_image(Image.create_from_data(wide, KitBrands.TALL, false, Image.FORMAT_LA8, la))
