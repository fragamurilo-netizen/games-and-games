extends Node3D
## Os bastidores (4.63): a área de espera atrás da cortina, como a TV mostra antes do túnel. Quase tudo é preto: pano em
## dobras dos lados, treliça no alto, a mesa da produção com as telas acesas de um lado, caixas e a torre de LED do outro.
## Só quem está entrando recebe luz. Fica embaixo da arena e só existe enquanto a câmera está lá.
##
## Medidas em unidades do palco (3,85 por metro). O lugar vai de -FAR a +NEAR no eixo X; quem entra anda para +X, com a
## mesa à esquerda de quem o vê de frente (+Z).

const FAR := 58.0
const NEAR := 15.0
const LEFT := 11.5
const RIGHT := 11.0
const TALL := 23.0
## Onde fica no mundo: fora do alcance de qualquer câmera da arena.
const PLACE := Vector3(-30.0, -96.0, 0.0)
## A mesa: começo, fim e a beira do lado dele; a altura do tampo.
const TABLE := [-37.0, -3.0, 5.7, 3.0]

var view: FightView3D
var _shines: Array[ShaderMaterial] = []
var _accent: Array[StandardMaterial3D] = []
var _card: ShaderMaterial
var _names: Array[Label3D] = []
var _lamps: Array[OmniLight3D] = []
var _glows: Array = []
var _who := -1


func setup(host: FightView3D) -> void:
	view = host
	position = PLACE
	_shell(0, Vector3(NEAR, 0, LEFT), Vector3(-FAR - NEAR, 0, 0), Vector3(0, TALL, 0))
	_shell(0, Vector3(-FAR, 0, -RIGHT), Vector3(FAR + NEAR, 0, 0), Vector3(0, TALL, 0))
	_shell(0, Vector3(-FAR, 0, LEFT), Vector3(0, 0, -LEFT - RIGHT), Vector3(0, TALL, 0))
	_shell(0, Vector3(NEAR, 0, -RIGHT), Vector3(0, 0, LEFT + RIGHT), Vector3(0, TALL, 0))
	# Uma perna de cortina no meio do caminho: dá fundura ao escuro.
	_shell(0, Vector3(-33.0, 0, -4.4), Vector3(0, 0, -6.6), Vector3(0, TALL, 0))
	_shell(0, Vector3(-44.0, 0, 11.4), Vector3(0, 0, -6.2), Vector3(0, TALL, 0))
	_shell(1, Vector3(-FAR, 0, LEFT), Vector3(FAR + NEAR, 0, 0), Vector3(0, 0, -LEFT - RIGHT))
	_roof()
	_table()
	_right()
	for m in _shines:
		_reflect(m)
	_lights()


# --- Peças ----------------------------------------------------------------------------------

func _paint(part: int, kind := 0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://scripts/ui/fight2d/tv_backstage_3d.gdshader")
	m.set_shader_parameter("part", part)
	m.set_shader_parameter("kind", kind)
	m.set_shader_parameter("tint", view._org)
	if part in [1, 2]:
		_shines.append(m)
	return m


## As luzes pequenas viram reflexo no piso e no tampo.
func _reflect(m: ShaderMaterial) -> void:
	var spots := PackedVector4Array()
	var inks := PackedVector3Array()
	for g: Array in _glows.slice(0, 10):
		var at: Vector3 = g[0]
		var ink: Color = g[2]
		spots.append(Vector4(at.x, at.y, at.z, float(g[1])))
		inks.append(Vector3(ink.r, ink.g, ink.b))
	while spots.size() < 10:
		spots.append(Vector4(0, -90, 0, 0.1))
		inks.append(Vector3.ZERO)
	m.set_shader_parameter("glow_at", spots)
	m.set_shader_parameter("glow_ink", inks)
	m.set_shader_parameter("glows", mini(10, _glows.size()))


## Um plano com o UV em unidades: `a` é o canto, `u` o comprimento, `h` a outra medida.
func _shell(part: int, a: Vector3, u: Vector3, h: Vector3) -> void:
	var t := SurfaceTool.new()
	t.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := u.cross(h).normalized()
	var long := u.length()
	var tall := h.length()
	# Fatias: a luz de ponto precisa de vértices quando o renderizador é o simples.
	var cells := maxi(1, int(long / 6.0))
	for i in cells:
		var p := a + u * (float(i) / cells)
		var q := a + u * (float(i + 1) / cells)
		var x0 := long * i / cells
		var x1 := long * (i + 1) / cells
		for corner: Array in [[p, x0, 0.0], [q + h, x1, tall], [q, x1, 0.0], [p, x0, 0.0], [p + h, x0, tall], [q + h, x1, tall]]:
			t.set_normal(n)
			t.set_tangent(Plane(u.normalized(), 1.0))
			t.set_uv(Vector2(corner[1], corner[2]))
			t.add_vertex(corner[0])
	_put(t.commit(), _paint(part), Vector3.ZERO)


func _put(mesh: Mesh, mat: Material, at: Vector3, turn := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	mi.rotation.y = turn
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


## Uma barra reta de um ponto a outro.
func _bar(a: Vector3, b: Vector3, thick: float, mat: Material) -> void:
	var mi := _put(ArenaSet._box(thick, a.distance_to(b), thick), mat, (a + b) * 0.5)
	var y := (b - a).normalized()
	var x := y.cross(Vector3.BACK if absf(y.z) < 0.9 else Vector3.UP).normalized()
	mi.basis = Basis(x, y, x.cross(y))


## Cor que não depende de luz nenhuma. No escuro, é o que se vê de um tubo de metal ou de um LED.
func _ink(c: Color) -> StandardMaterial3D:
	var m := view._lit(Color.WHITE)
	m.vertex_color_use_as_albedo = false
	m.disable_fog = true
	m.albedo_color = c
	return m


## Um LED: a fita acesa e a mancha dela no piso.
func _led(a: Vector3, b: Vector3, c: Color, thick := 0.09, shine := 1.0) -> StandardMaterial3D:
	var m := _ink(c)
	_bar(a, b, thick, m)
	_glows.append([(a + b) * 0.5, maxf(0.35, a.distance_to(b) * 0.22), c * shine])
	return m


# --- O lugar --------------------------------------------------------------------------------

func _roof() -> void:
	_put(ArenaSet._box(FAR + NEAR, 0.2, LEFT + RIGHT), _ink(Color("#050507")), Vector3((NEAR - FAR) * 0.5, TALL, 0))
	# Duas treliças ao longo do caminho, de canto, com a pouca luz que pega nos tubos.
	var steel := _ink(Color("#14161A"))
	var bright := _ink(Color("#2C3038"))
	for z: float in [-7.4, 7.9]:
		for y: float in [16.4, 18.0]:
			_bar(Vector3(-FAR, y, z), Vector3(NEAR, y, z), 0.16, bright if y < 17.0 and z < 0.0 else steel)
			_bar(Vector3(-FAR, y, z + 1.5), Vector3(NEAR, y, z + 1.5), 0.16, steel)
		var x := -FAR
		while x < NEAR - 1.0:
			_bar(Vector3(x, 16.4, z), Vector3(x + 1.8, 18.0, z), 0.09, steel)
			_bar(Vector3(x + 1.8, 18.0, z), Vector3(x + 3.6, 16.4, z), 0.09, steel)
			x += 3.6
	# Refletores apagados pendurados e o cabo da lateral.
	var black := FightView3D._mat(Color("#0A0A0C"), 0.5)
	for spot: Vector3 in [Vector3(-12, 15.3, -7.0), Vector3(-21, 15.3, -7.0), Vector3(-17, 15.3, 8.4), Vector3(-28, 15.3, 8.4)]:
		var can := CylinderMesh.new()
		can.top_radius = 0.42
		can.bottom_radius = 0.55
		can.height = 1.5
		can.radial_segments = 14
		_put(can, black, spot).rotation.x = 0.5 * signf(spot.z)
	# Um tubo de alumínio que pega luz, cruzando o alto do quadro.
	_bar(Vector3(-27.0, 10.2, -10.2), Vector3(-15.0, 20.0, -6.2), 0.13, _ink(Color("#8C929B")))
	_led(Vector3(-34.0, 18.6, 7.0), Vector3(-26.0, 18.6, 7.0), Color("#9CC6F2"), 0.10, 0.35)
	_led(Vector3(-41.0, 18.2, 4.6), Vector3(-36.0, 18.2, 4.6), Color("#6FA9E6"), 0.09, 0.25)
	_led(Vector3(-38.5, 3.4, 9.2), Vector3(-38.5, 9.4, 9.2), Color("#3FA8D8"), 0.08, 0.5)


## A mesa da produção: tampo que brilha, saia preta, telas, teclado, garrafas e fios.
func _table() -> void:
	var from: float = TABLE[0]
	var to: float = TABLE[1]
	var near_z: float = TABLE[2]
	var high: float = TABLE[3]
	var deep := 3.3
	var mid := Vector3((from + to) * 0.5, high, near_z + deep * 0.5)
	_put(ArenaSet._box(to - from, 0.16, deep), _paint(2), mid)
	_put(ArenaSet._box(to - from - 0.1, high - 0.1, deep - 0.12), FightView3D._mat(Color("#08080A"), 0.95), Vector3(mid.x, high * 0.5 - 0.05, mid.z))
	var plastic := FightView3D._mat(Color("#101114"), 0.45)
	var n := 0
	for item: Array in [[-6.4, 2, 0.5], [-10.6, 0, 0.72], [-13.6, 1, 0.55], [-19.0, 3, 0.62], [-22.2, 0, 0.45], [-28.0, 1, 0.66], [-33.0, 2, 0.5]]:
		_monitor(Vector3(item[0], high + 0.08, near_z + 2.25), float(item[2]), int(item[1]), plastic, n)
		n += 1
	var clear := FightView3D._mat(Color("#A9C2CE"), 0.15)
	var white := FightView3D._mat(Color("#D8D6CF"), 0.85)
	for spot: Array in [[-8.2, 0.7], [-16.0, 0.8], [-16.5, 1.1], [-25.2, 0.6], [-30.4, 0.9]]:
		var bottle := CylinderMesh.new()
		bottle.top_radius = 0.11
		bottle.bottom_radius = 0.14
		bottle.height = 0.95
		bottle.radial_segments = 12
		_put(bottle, clear, Vector3(spot[0], high + 0.55, near_z + float(spot[1])))
	# Teclados, pranchetas, toalhas dobradas e um fone.
	for spot: Array in [[-6.2, 0.9, 1.7, 0.10, 0.62, -0.2], [-10.4, 0.8, 1.8, 0.10, 0.60, 0.1], [-21.6, 0.9, 1.7, 0.10, 0.60, 0.0], [-13.2, 0.7, 1.1, 0.05, 1.4, 0.5]]:
		_put(ArenaSet._box(spot[2], spot[3], spot[4]), plastic, Vector3(spot[0], high + 0.13, near_z + float(spot[1])), float(spot[5]))
	_put(ArenaSet._box(1.5, 0.34, 1.1), white, Vector3(-26.8, high + 0.25, near_z + 0.9), 0.2)
	_put(ArenaSet._box(0.9, 0.03, 1.2), white, Vector3(-17.8, high + 0.10, near_z + 1.0), -0.35)
	# Luminária de haste com a cúpula virada para o papel.
	var warm := _led(Vector3(-18.2, high + 1.52, near_z + 1.3), Vector3(-17.6, high + 1.52, near_z + 1.3), Color("#FFD9A0"), 0.14, 0.8)
	warm.albedo_color = Color(1.1, 0.92, 0.66)
	_bar(Vector3(-18.7, high, near_z + 2.0), Vector3(-17.9, high + 1.6, near_z + 1.3), 0.05, _ink(Color("#3A3D44")))


func _monitor(at: Vector3, turn: float, kind: int, frame: Material, n: int) -> void:
	var hang := Node3D.new()
	hang.position = at
	# De frente para quem trabalha ali, torta para o corredor: a câmera vê a tela de lado.
	hang.rotation.y = PI * 0.5 + turn
	add_child(hang)
	var wide := 2.35 if kind != 3 else 2.9
	var tall := wide * 0.58
	var mat := _paint(3, kind)
	if kind == 3:
		_card = mat
	for piece: Array in [[ArenaSet._box(wide + 0.14, tall + 0.14, 0.12), frame, Vector3(0, 0.55 + tall * 0.5, -0.08)],
		[ArenaSet._box(0.16, 0.6, 0.10), frame, Vector3(0, 0.3, -0.12)], [ArenaSet._box(0.9, 0.06, 0.6), frame, Vector3(0, 0.03, -0.08)]]:
		var mi := MeshInstance3D.new()
		mi.mesh = piece[0]
		mi.material_override = piece[1]
		mi.position = piece[2]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hang.add_child(mi)
	var pane := QuadMesh.new()
	pane.size = Vector2(wide, tall)
	var face := MeshInstance3D.new()
	face.mesh = pane
	face.material_override = mat
	face.position = Vector3(0, 0.55 + tall * 0.5, 0.0)
	face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hang.add_child(face)
	if n < 4:
		_glows.append([at + Vector3.UP * (0.55 + tall * 0.5), 0.75, [Color(0.34, 0.46, 0.62), Color(0.20, 0.52, 0.36), Color(0.26, 0.60, 0.38), Color(0.42, 0.44, 0.50)][kind]])


## Do outro lado: caixas de equipamento, a torre de LED da casa com a marca da noite, o tripé e a saída lá no fundo.
func _right() -> void:
	var box := FightView3D._mat(Color("#1B1D22"), 0.5)
	box.emission_enabled = true
	box.emission = Color("#0A0B0E")
	var edge := FightView3D._mat(Color("#6A6F77"), 0.34)
	edge.metallic = 0.6
	var put_case := func(at: Vector3, size: Vector3) -> void:
		_put(ArenaSet._box(size.x, size.y, size.z), box, at + Vector3.UP * size.y * 0.5)
		for y: float in [0.06, size.y * 0.66, size.y - 0.06]:
			_put(ArenaSet._box(size.x + 0.08, 0.12, size.z + 0.08), edge, at + Vector3.UP * y)
		for sx: float in [-0.5, 0.5]:
			for sz: float in [-0.5, 0.5]:
				_put(ArenaSet._box(0.14, size.y, 0.14), edge, at + Vector3(sx * size.x, size.y * 0.5, sz * size.z))
	put_case.call(Vector3(-17.5, 0.2, -9.0), Vector3(4.6, 3.1, 2.3))
	put_case.call(Vector3(-22.8, 0.2, -9.1), Vector3(4.0, 5.0, 2.3))
	put_case.call(Vector3(-17.9, 3.4, -9.0), Vector3(3.2, 1.7, 2.0))
	put_case.call(Vector3(-5.5, 0.2, -9.0), Vector3(4.4, 2.9, 2.2))
	put_case.call(Vector3(-41.0, 0.2, -6.6), Vector3(4.4, 3.4, 2.4))
	# A torre: pilar preto com o filete na cor do canto e a marca acesa.
	_put(ArenaSet._box(2.5, 13.0, 1.2), FightView3D._mat(Color("#0B0B0E"), 0.35), Vector3(-28.0, 6.5, -8.4))
	for z: float in [-7.78]:
		for side: float in [-1.27, 1.27]:
			_accent.append(_led(Vector3(-28.0 + side, 0.3, z), Vector3(-28.0 + side, 12.9, z), Color("#E02A22"), 0.07, 0.55))
		_accent.append(_led(Vector3(-29.27, 12.9, z), Vector3(-26.73, 12.9, z), Color("#E02A22"), 0.07, 0.2))
	var mark := view._print(view._logo.to_upper(), Vector3(-26.70, 9.4, -8.4), Color(0.92, 0.93, 0.95), 1.05, 0.42, self)
	mark.rotation.y = PI * 0.5
	for i in 2:
		var word := view._print("", Vector3(-26.70, 8.2 - i * 0.8, -8.4), Color(0.78, 0.80, 0.84), 1.05, 0.6, self)
		word.rotation.y = PI * 0.5
		_names.append(word)
	# Tripé com a luz de serviço virada para a parede.
	var steel := _ink(Color("#24272D"))
	for a: float in [0.3, 2.4, 4.5]:
		_bar(Vector3(-34.5, 2.6, -6.2), Vector3(-34.5 + cos(a) * 1.5, 0.05, -6.2 + sin(a) * 1.5), 0.08, steel)
	_bar(Vector3(-34.5, 2.4, -6.2), Vector3(-34.5, 10.8, -6.2), 0.08, _ink(Color("#4A4F58")))
	_led(Vector3(-34.8, 10.8, -6.5), Vector3(-34.2, 11.3, -6.5), Color("#E8F0FF"), 0.16, 0.6)
	# Uma mesa pequena com a água e o sinal de saída, verde, no fim do escuro.
	_put(ArenaSet._box(3.6, 0.12, 1.9), _paint(2), Vector3(-46.0, 3.0, -7.6))
	_led(Vector3(-52.0, 11.6, -4.6), Vector3(-52.0, 11.6, -3.4), Color("#178A4D"), 0.34, 0.5)
	# Passa-cabos atravessado, com a tampa amarela gasta.
	_put(ArenaSet._box(1.2, 0.16, 8.0), FightView3D._mat(Color("#16171A"), 0.6), Vector3(-23.5, 0.08, 0.6))
	_put(ArenaSet._box(0.5, 0.05, 8.0), FightView3D._mat(Color("#8A6E1B"), 0.55), Vector3(-23.5, 0.18, 0.6))


func _lights() -> void:
	var list := [[Vector3(-12.0, 5.4, 7.0), Color("#9FC4E8"), 0.55], [Vector3(-27.0, 8.0, -6.4), Color("#FF6A58"), 0.35]]
	if view._quality.level > 0:
		list.append([Vector3(-20.0, 5.2, 7.2), Color("#FFE0B4"), 0.45])
	for e: Array in list:
		var lamp := OmniLight3D.new()
		lamp.omni_range = 11.0
		lamp.omni_attenuation = 1.3
		lamp.light_energy = e[2]
		lamp.light_color = e[1]
		lamp.light_specular = 0.2
		lamp.position = e[0]
		add_child(lamp)
		_lamps.append(lamp)


## Troca de atleta: a torre ganha a cor do canto e o nome dele.
func dress(who: int) -> void:
	if who == _who:
		return
	_who = who
	var tint := UIColors.CORNER_RED if who == 0 else UIColors.CORNER_BLUE
	for m in _accent:
		m.albedo_color = tint
	_lamps[1].light_color = tint.lightened(0.25)
	if _card != null:
		_card.set_shader_parameter("tint", tint)
	var cast: Array = view.brain._wk.cast
	_fit(_names[0], String(cast[who].screen_name).to_upper(), 1.05, 0.6)
	_fit(_names[1], I18n.t("CANTO VERMELHO") if who == 0 else I18n.t("CANTO AZUL"), 1.05, 0.3)


static func _fit(word: Label3D, text: String, wide: float, tall: float) -> void:
	word.text = text
	word.pixel_size = minf(tall / 100.0, wide / maxf(1.0, word.font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 100).x))
