extends Node3D
## A academia em volta do octógono na hora do sparring. Usa as peças de `place_gym.gd`, na régua dos corpos, com o piso no pé
## da plataforma. Mora dentro do nó que gira com a lona (`FightView3D._venue`), e a parede que fica atrás da câmera some com
## tudo que está encostado nela.

const Place := preload("res://scripts/ui/gym3d/place_set.gd")
const Gym := preload("res://scripts/ui/gym3d/place_gym.gd")
const M := Place.M
## Do piso da academia à lona.
const RISE := 1.20
const WAYS := [Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(-1, 0, 0)]
## Quanto um aparelho encostado na parede avança para dentro.
const DEPTH := 3.1

var size := Vector3(19.0, 5.2, 17.0)
var _shell := Place.new()
## Vigas e luminárias: saem quando a câmera sobe acima delas para olhar o chão.
var _roof := Place.new()
var _sides: Array = []
var _coats: Array[ShaderMaterial] = []
var _was := Transform3D()
var _people: CrowdPeople


## `data` é a ficha da casa que `place_gym.gd` já usa: tier, name, short, c1, c2, seed, wins, logo, flags, posters, clock.
func build(view: FightView3D, data: Dictionary) -> void:
	position.y = -RISE * M
	var g := Gym.new()
	g.info = data
	g.tier = clampi(int(data.get("tier", 1)), 0, 2)
	g.c1 = data.get("c1", g.c1)
	g.c2 = data.get("c2", g.c2)
	g.rng.seed = hash([data.get("seed", 1), "sparring"])
	size = [Vector3(17.0, 4.6, 15.6), Vector3(19.0, 5.2, 17.0), Vector3(23.0, 6.6, 19.0)][g.tier]
	_shell.size = size
	_shell.ambience = [Color(0.22, 0.22, 0.24), Color(0.25, 0.26, 0.29), Color(0.23, 0.25, 0.29)][g.tier]
	_roof.size = size
	_roof.ambience = _shell.ambience
	g.s = _roof
	_lights(g)
	_shell.lamps = _roof.lamps
	g.s = _shell
	for k in 4:
		var side := Place.new()
		side.size = size
		side.ambience = _shell.ambience
		side.lamps = _shell.lamps
		_sides.append(side)
	_room(g)
	_north(g)
	_east(g)
	_south(g)
	_west(g)
	for place: Node3D in [_shell, _roof] + _sides:
		place.set(&"level", view._quality.level)
		place.call(&"flush")
		add_child(place)
	view._venue.add_child(self)
	_gather(self)
	_crew(view, g)


func _lights(g: RefCounted) -> void:
	var high := size.y - 0.35
	var rows: Array = [[-4.6, 0.0, 4.6], [-5.4, 0.0, 5.4], [-7.2, -2.4, 2.4, 7.2]][g.tier]
	for x: float in rows:
		for z: float in [-size.z * 0.27, size.z * 0.27]:
			g._strip(Vector3(x, high, z), 2.2, true, Color(1.0, 0.97, 0.92) if g.tier < 2 else Color(0.97, 0.98, 1.0), 0.82, 5.2)
	# A lâmpada do octógono: quem está dentro dele treina no claro.
	_roof.lamp(Vector3(0, high, 0), Color(1.0, 0.97, 0.93), 0.9, 5.6)


func _room(g: RefCounted) -> void:
	match g.tier:
		0:
			g._shell(Color("#8C5540"), Place.BRICK, Color("#8D8377"), Color("#5E5D5A"), Place.CONCRETE, Color("#4A4A48"), Color("#55534F"))
		1:
			g._shell(Color("#B7B4AD"), Place.WALL, Color("#B7B4AD"), Color("#3A3C40"), Place.RUBBER, Color("#8B8F96"), Color("#4C4F54"))
			g._band(1.30, 0.34, g._house())
			g._band(1.52, 0.06, g._accent())
		_:
			g._shell(Color("#55585E"), Place.WALL, Color("#55585E"), Color("#2C2E32"), Place.RUBBER, Color("#6F7681"), Color("#2E3238"))
			g._band(0.62, 1.24, Color("#25282D"))
			g._band(1.28, 0.05, g._house())
	for x: float in [-size.x * 0.36, 0.0, size.x * 0.36]:
		_roof.box(Vector3(x, size.y - 0.18, 0), Vector3(0.18, 0.30, size.z - 0.1), Color("#33373D"), Place.METAL)


## Parede do fundo: janelas, a fila de sacos e o nome da casa.
func _north(g: RefCounted) -> void:
	g.s = _sides[0]
	var z := -size.z * 0.5
	for x: float in [-size.x * 0.32, 0.0, size.x * 0.32]:
		g._window(Vector3(x, size.y - 1.15, z + 0.05), Vector2(3.1, 1.1), 0.0, Color("#CFE2F2") if g.tier > 0 else Color("#F4C58E"), 2, 5)
	g._bags(Vector3(-size.x * 0.34, size.y - 1.2, z + 1.5), Vector3(1.55, 0, 0), 4 if g.tier > 0 else 3, 1.4)
	g._pears(Vector2(size.x * 0.20, z + 0.04), Vector2(1.5, 0), 3 if g.tier > 0 else 1, Vector2(0, 1))
	g._logo_wall(Vector3(0.6, 2.35, z + 0.06), 0.66, 0.0, String(g.info.get("name", "Academia")))
	g._medicine(Vector3(size.x * 0.38, 0, z + 0.5), Vector3(0.36, 0, 0), 4)


func _east(g: RefCounted) -> void:
	g.s = _sides[1]
	var x := size.x * 0.5
	g._rack(Vector2(x - 1.5, -size.z * 0.27), 0.0)
	g._dumbbells(Vector3(x - 0.35, 0, -1.2), Vector3(0, 0, 0.36), 8)
	g._bench(Vector2(x - 1.9, 0.9), PI)
	g._kettles(Vector3(x - 0.4, 0.0, 2.2), Vector3(0, 0, 0.32), 5)
	g._posters([Vector3(x - 0.03, 2.35, 3.0), Vector3(x - 0.03, 2.35, 4.1), Vector3(x - 0.03, 2.35, 5.2)], -PI * 0.5, 1.12)
	g._tv(Vector3(x - 0.06, 2.6, -size.z * 0.05), Vector2(2.0, 1.13), -PI * 0.5, Vector2(x - 2.0, 0.0))


func _south(g: RefCounted) -> void:
	g.s = _sides[2]
	var z := size.z * 0.5
	g._door(Vector3(size.x * 0.20, 0, z - 0.03), PI, "SAÍDA")
	g._clock(Vector3(size.x * 0.20, 3.0, z - 0.03), PI)
	g._seat(Vector2(-1.2, z - 0.7), 2.2)
	g._seat(Vector2(-4.0, z - 0.7), 2.2)
	g._clutter(Vector2(-1.2, z - 0.7), 0.465)
	g._cooler(Vector2(1.0, z - 0.45))
	g._lockers(Vector3(size.x * 0.28, 0, z - 0.3), Vector3(0.45, 0, 0), 5)
	g._logo_wall(Vector3(-3.0, 2.6, z - 0.06), 0.62, PI, String(g.info.get("name", "Academia")))
	g._posters([Vector3(-size.x * 0.40, 2.3, z - 0.03)], PI, 1.12, 3)


func _west(g: RefCounted) -> void:
	g.s = _sides[3]
	var x := -size.x * 0.5
	g._wall_pads(Vector3(x + 0.06, 0.05, size.z * 0.40), Vector3(0, 0, -1.25), 8, g._house(0.1), Gym.BLACK)
	g._mats(Vector2(x + 1.5, 0.0), Vector2(2.8, size.z * 0.72), g._house(0.15))
	g._flags(Vector3(x + 0.03, size.y - 1.3, size.z * 0.32), Vector3(0, 0, -1.25), PI * 0.5, 0.74)
	g._trophies(Vector2(x + 0.35, -size.z * 0.42), PI * 0.5, int(g.info.get("wins", 0)))


## Quem treina na casa para e olha: encostados no pé da plataforma, espalhados, sem fechar a imagem.
func _crew(view: FightView3D, g: RefCounted) -> void:
	var spots: Array = []
	var far := view._bowl.apothem + view._bowl.walkway + 0.75 * M
	var n: int = [5, 8, 10][g.tier]
	for i in n:
		var a: float = TAU * (float(i) + g.rng.randf_range(-0.28, 0.28)) / n + 0.4
		spots.append([Vector3(sin(a) * far, 0.0, cos(a) * far), a + PI, g.rng.randf_range(0.94, 1.04), g.rng.randf_range(0.62, 0.78), CrowdPeople.Place.RAIL, 0])
	_people = CrowdPeople.make(self, spots, view._fans, view._adv, Color(1.0, 0.97, 0.92), g.rng, [g.c1, "#17191E", "#E4E5E6", "#5B626B", "#26282E"])


func _gather(at: Node) -> void:
	for n: Node in at.get_children():
		if n is GeometryInstance3D and (n as GeometryInstance3D).material_override is ShaderMaterial:
			var m := (n as GeometryInstance3D).material_override as ShaderMaterial
			if m.shader == Place.SURFACE and not _coats.has(m):
				_coats.append(m)
		_gather(n)


## `eye` é a câmera na cena. O desenho das paredes fica preso a elas, e a parede de trás da câmera sai da frente.
func follow(eye: Vector3) -> void:
	if _people != null:
		_people.follow()
	if global_transform != _was:
		_was = global_transform
		var undo := Projection(_was.affine_inverse())
		for m in _coats:
			m.set_shader_parameter(&"undo", undo)
	var from := to_local(eye) / M
	_roof.visible = from.y < size.y - 1.1
	for k in 4:
		var way: Vector3 = WAYS[k]
		var half := size.x * 0.5 if k % 2 == 1 else size.z * 0.5
		(_sides[k] as Node3D).visible = from.dot(way) < half - DEPTH
