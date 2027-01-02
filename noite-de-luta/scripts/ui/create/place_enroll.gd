extends "res://scripts/ui/gym3d/place_gym.gd"
## O canto da matrícula: a parede de tijolo com a régua pintada, a balança velha, o banco com as luvas e o nome da cidade
## na parede. O nome e a bandeira mudam enquanto a ficha é preenchida.
const HERO := Vector2(0.62, -2.35)
const COACH := Vector2(-0.52, -2.18)
const WALL := -3.80
const SIGN := 0.27
const Medal := preload("res://scripts/ui/amateur/medal_art.gd")

var _town: Label3D
var _flag: MeshInstance3D


func build(place: Place, data: Dictionary) -> void:
	s = place
	info = data
	tier = 0
	c1 = data.get("c1", c1)
	c2 = data.get("c2", c2)
	rng.seed = 4127
	s.size = Vector3(9.4, 3.35, 7.6)
	s.ambience = Color(0.22, 0.22, 0.24)
	_strip(Vector3(-2.2, 3.12, -1.6), 1.5, true, Color(0.96, 0.98, 1.0), 0.80, 3.8)
	_strip(Vector3(2.5, 3.12, -1.3), 1.5, true, Color(0.96, 0.98, 1.0), 0.74, 3.8)
	_strip(Vector3(0.2, 3.12, 1.9), 1.5, true, Color(0.96, 0.98, 1.0), 0.62, 3.8)
	_pendant(Vector3(0.62, 2.72, -2.6), Color(1.0, 0.84, 0.62), 0.95, 3.0)
	_window(Vector3(-4.66, 2.10, -1.7), Vector2(2.1, 1.05), PI * 0.5, Color("#F4C58E"), 2, 3)
	s.shaft(Vector3(-4.6, 2.4, -1.7), Vector3(-1.2, 0.1, -1.1), Color("#FFC98A"), 0.5, 1.2, 0.30)
	_shell(Color("#8C5540"), Place.BRICK, Color("#8D8377"), Color("#5E5D5A"), Place.CONCRETE, Color("#4A4A48"), Color("#55534F"))
	_ruler()
	_mats(Vector2(-2.3, 1.4), Vector2(4.2, 3.6), _house(0.30))
	_seat(Vector2(-2.55, -3.42), 1.9)
	_clutter(Vector2(-2.9, -3.42), 0.465)
	_scale(Vector2(1.92, -3.28))
	_bags(Vector3(3.55, 2.85, -2.75), Vector3(0.0, 0, 1.45), 2, 1.2)
	_lockers(Vector3(-4.43, 0, 0.7), Vector3(0, 0, -0.45), 3)
	_door(Vector3(-0.4, 0, 3.78), PI, "SAÍDA")
	_cooler(Vector2(-4.35, -3.35))
	_clock(Vector3(2.55, 2.72, WALL + 0.06), 0.0)
	_medicine(Vector3(4.35, 0, -3.35), Vector3(0, 0, 0.34), 3)
	# O quadro de aulas da semana.
	s.box(Vector3(2.95, 1.62, WALL + 0.03), Vector3(0.92, 1.18, 0.03), Color("#1F2A26"), Place.PAINT)
	var rows := ["SEG  BOXE  19H", "TER  JIU-JITSU  20H", "QUA  MUAY THAI  19H", "QUI  WRESTLING  20H", "SEX  SPARRING  18H"]
	for i in rows.size():
		s.words(Vector3(2.95, 2.02 - 0.19 * i, WALL + 0.055), rows[i], 0.072, Color(0.92, 0.92, 0.88, 0.9), 0.0, true)
	_medals(data.get("medals", []))
	# A placa em cima da régua: bandeira e cidade.
	_town = s.words(Vector3(HERO.x, 2.60, WALL + 0.03), "", SIGN, WHITE, 0.0)
	_flag = s.slice(Vector3(HERO.x, 2.60, WALL + 0.03), Vector2(0.42, 0.28), FLAGS.FLAGS, Rect2(0, 0, 0.1, 0.1), 0.0, Color(0.88, 0.88, 0.88))
	place.flush()


## Medalhas penduradas na régua de madeira, ao lado de quem conversa. Cada uma é [lugar, cor da fita].
func _medals(rows: Array) -> void:
	if rows.is_empty():
		return
	var n := mini(rows.size(), 7)
	var step := 0.19
	var from := -0.62 - step * (n - 1) * 0.5
	s.box(Vector3(-0.62, 2.12, WALL + 0.03), Vector3(step * n + 0.14, 0.07, 0.035), Color("#6E4A2C"), Place.WOOD)
	for i in n:
		var x := from + step * i
		var row: Array = rows[i]
		var band: Color = row[1]
		s.tube(Vector3(x, 2.12, WALL + 0.045), Vector3(x, 2.13, WALL + 0.105), 0.008, CHROME, Place.METAL)
		for side: float in [-1.0, 1.0]:
			s.box(Vector3(x + side * 0.011, 1.965, WALL + (0.088 if side < 0.0 else 0.082)), Vector3(0.030, 0.33, 0.004), band if side < 0.0 else band.darkened(0.30), Place.CLOTH)
		var tone: Color = Medal.METAL[clampi(int(row[0]) - 1, 0, 2)]
		s.ball(Vector3(x, 1.752, WALL + 0.088), Vector3(0.092, 0.092, 0.018), tone.darkened(0.18), Place.METAL)
		s.ball(Vector3(x, 1.752, WALL + 0.092), Vector3(0.068, 0.068, 0.018), tone, Place.METAL)


## A régua de altura: uma faixa caiada com um risco a cada cinco centímetros.
func _ruler() -> void:
	var x := HERO.x
	s.box(Vector3(x, 1.70, WALL + 0.008), Vector3(1.50, 1.12, 0.012), Color("#CFCABB"), Place.PAINT)
	for k in 21:
		var y := 1.20 + 0.05 * k
		var ten := k % 2 == 0
		s.box(Vector3(x, y, WALL + 0.018), Vector3(1.50 if ten else 1.02, 0.009 if ten else 0.005, 0.006), BLACK, Place.PAINT)
		if ten:
			for side: float in [-1.0, 1.0]:
				s.words(Vector3(x + side * 0.60, y + 0.042, WALL + 0.03), str(roundi(y * 100.0)), 0.062, Color("#16171A"), 0.0, true)


## Nome da cidade na placa, com a bandeira do lado. Nome comprido encolhe até caber na largura da régua.
func put_home(city: String, nation: String) -> void:
	_town.text = city.to_upper()
	var wide := _town.font.get_string_size(_town.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 96).x / 96.0
	var tall := minf(SIGN, 1.35 / maxf(wide, 0.1))
	_town.pixel_size = tall * Place.M / 96.0
	var span := wide * tall
	var all := span + 0.50
	_flag.position.x = (HERO.x - all * 0.5 + 0.21) * Place.M
	_town.position.x = (HERO.x + all * 0.5 - span * 0.5) * Place.M
	var at := FLAGS._codes.find(nation)
	_flag.visible = at >= 0
	if at >= 0:
		var atlas := Vector2(FLAGS.FLAGS.get_size())
		var mat: StandardMaterial3D = _flag.material_override
		var part := Rect2(Vector2(104 * (at % 16) + 4, 72 * (at >> 4) + 4) / atlas, Vector2(96, 64) / atlas)
		mat.uv1_offset = Vector3(part.position.x, part.position.y, 0)
		mat.uv1_scale = Vector3(part.size.x, part.size.y, 1)
