extends RefCounted
## Sinais de uso visíveis do passeio. A semente vem da planta, inclusive depois
## de salvar e carregar a célula. Todos os vértices usam o caixilho desse andar.

static var palette: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/world/peitoris.json"))

var _seed: int
var _batch: MeshBatch
var _mat: Material
var _frame: Transform3D
var _used := 0
var _usage := ""
var _accent: Color
var _lining: Color
var _key: int
var count := 0
var panels := 0
var sides := 0


func configure(def: Dictionary, facade: Dictionary, mat: Material) -> void:
	var meta: Dictionary = def.get("gerado", {})
	_seed = int(meta.get("semente", hash(def.get("id", "")))) & 0x7fffffff
	_mat = mat
	var tags: Array = def.get("tags", [])
	_usage = meta.get("predio", meta.get("uso", tags[0] if not tags.is_empty() else def.get("tipo", "")))
	_accent = DB.col(facade.get("letreiro_fundo"), _color("barra", _seed))
	_lining = DB.col(facade.get("letreiro_cor"), Color("#f9efd1"))


func _color(group: String, key: int) -> Color:
	var colors: Array = palette[group]
	return Color(colors[key % colors.size()])


## Um vão por face, com mais um na frente para o andar de cima.
## O limite vale para o prédio inteiro. Vitrines recebem apenas a faixa
## no soco de alvenaria do térreo, abaixo do vidro quebrável.
func add(batch: MeshBatch, frame: Transform3D, floor_i: int, display: bool, home: bool, room: Dictionary, family: Dictionary, fins: bool) -> void:
	if room.get("externo", false) or "em_obra" in family.get("reformas", []):
		return
	_frame = frame
	_batch = batch
	if display:
		if floor_i == 0 and panels < 8:
			_tile()
			panels += 1
		return
	var side := roundi(frame.basis.z.x) + 1
	if frame.basis.z.z < -0.5:
		side = 3
	elif frame.basis.z.z > 0.5 and floor_i > 0:
		side = 4
	if (_used & (1 << side)) != 0:
		return
	_used |= 1 << side
	count += 1
	_key = hash(Vector3i(_seed, side, floor_i)) & 0x7fffffff
	var use := String(room.get("tipo", ""))
	var hobbies: Array = family.get("hobbies", [])
	# Brises verticais ocupam a faixa do peitoril. O pano corre pelo
	# lado de fora das lâminas, preso a dois braços na alvenaria.
	if home and (use == "lavanderia" or ("costura" in hobbies and use == "sala") or (use == "cozinha" and _key % 3 == 0)):
		_linen()
	elif fins:
		_apron()
	elif not home and (_usage in palette.persianas or _key % 3 != 1):
		_shade()
	elif (home and ("jardinagem" in hobbies or use in ["cozinha", "sala", "sala_jantar"])) or _key % 3 == 1:
		_planter(use == "cozinha")
	else:
		_shade()


func _face(a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3, color: Color) -> void:
	_batch.quad(_frame * a, _frame * b, _frame * c, _frame * d, _frame.basis * normal, _mat, color.srgb_to_linear())


func _strip(x: float, y: float, depth: float, width: float, height: float, color: Color) -> void:
	var a := Vector3(x - width * 0.5, y, depth)
	var end := a + Vector3.RIGHT * width
	_face(a, end, end + Vector3.UP * height, a + Vector3.UP * height, Vector3.BACK, color)


func _tile() -> void:
	_strip(0, 0.045, 0.017, 1, 0.266, _accent)
	_strip(0, 0.297, 0.026, 1, 0.032, _lining)
	if _usage in palette.azulejos:
		for i in 4:
			var p := Vector3((i - 1.5) * 0.25, 0.171, 0.029)
			var x := Vector3.RIGHT * 0.115
			var y := Vector3.UP * 0.105
			_face(p - x, p - y, p + x, p + y, Vector3.BACK, _lining)
	else:
		for i in 3:
			_strip(i * 0.105 - 0.10, 0.05, 0.029, 0.059, 0.226 - absf(i - 1.0) * 0.081, _lining)


func _planter(herbs: bool) -> void:
	# Floreira de barro com fundo estreito, borda esmaltada e terra.
	var clay := _color("vasos", _key >> 4)
	var root := Vector3(0, 1.068, 0.103)
	var p := Vector3(-0.349, 0.952, 0.009)
	var q := Vector3(0.349, 0.952, 0.009)
	var lift := Vector3.UP * 0.12
	var lip := Vector3.BACK * 0.197
	var base := Vector3.BACK * 0.156
	_face(p + base, q + base, q + lift + lip, p + lift + lip, Vector3(0, -0.041, 0.12).normalized(), clay)
	_face(p, p + base, p + lift + lip, p + lift, Vector3.LEFT, clay.darkened(0.17))
	_face(q, q + base, q + lift + lip, q + lift, Vector3.RIGHT, clay.darkened(0.12))
	_face(p + lift, q + lift, q + lift + lip, p + lift + lip, Vector3.UP, Color("#50392b"))
	_face(p, q, q + base, p + base, Vector3.DOWN, clay.darkened(0.36))
	_strip(0, 1.041, 0.212, 0.708, 0.04, clay.lightened(0.27))
	# Os leques têm alturas e inclinações distintas inclusive vistos de cima.
	for i in 7:
		var s := (_key >> (i * 3)) & 7
		var a := root + Vector3((i - 3) * 0.089, 0, 0.041 if i % 2 else -0.025)
		var top := a + Vector3((s - 3.5) * 0.021, 0.103 + 0.021 * s, 0.055 + (i % 3) * 0.026)
		var m := a.lerp(top, 0.55)
		var side := Vector3(0.076, 0.0, 0.03 if i % 2 else -0.03)
		_face(a, m + side, top, m - side, side.cross(top - a).normalized(), _color("folhas", s + i))
		if not herbs and i % 2 == 1:
			var dot := top + Vector3.BACK * 0.007
			var rx := Vector3.RIGHT * 0.047
			var ry := Vector3.UP * 0.044
			_face(dot - rx, dot - ry, dot + rx, dot + ry, Vector3.BACK, _color("flores", _key >> 8))


func _linen() -> void:
	var steel := Color("#a4abad")
	for side: float in [-1.0, 1.0]:
		var a := Vector3(0.437 * side, 0.904, 0.0)
		var b := a + Vector3.BACK * 0.322
		_face(a, b, b - Vector3.UP * 0.046, a - Vector3.UP * 0.046, Vector3.RIGHT * side, steel)
	_strip(0, 0.875, 0.321, 0.88, 0.03, steel)
	for i in 2:
		var tint := _color("tecidos", (_key >> 5) + 3 * i)
		var x := -0.215 if i == 0 else 0.207
		var y := 0.446 + float((_key >> (3 * i)) & 3) * 0.044
		var a := Vector3(x - 0.163, 0.911, 0.327)
		var b := Vector3(x - 0.16, y, 0.341)
		for j in 4:
			var p := a + Vector3.RIGHT * 0.082
			var q := b + Vector3(0.08, 0.012 if j % 2 else -0.012, 0.031 if j % 2 else -0.031)
			_face(a, p, q, b, (b - a).cross(p - a).normalized(), tint.darkened(0.12 if j % 2 else 0))
			a = p
			b = q
		for pin: float in [-0.121, 0.121]:
			_strip(x + pin, 0.862, 0.338, 0.02, 0.072, Color("#dfbf86"))


func _shade() -> void:
	var color := _color("venezianas", _key >> 7) if _usage not in palette.persianas else _accent.lightened(0.43)
	var n := Vector3(0, 0.135, 0.069).normalized()
	# Persianas com lâminas inclinadas e braços presos aos montantes.
	var blades := 3 + (_key % 3)
	for side: float in [-1.0, 1.0]:
		var a := Vector3(0.464 * side, 2.122, -0.054)
		var b := a + Vector3.BACK * 0.185
		var drop := Vector3.DOWN * (blades * 0.087)
		_face(a, b, b + drop, a + drop, Vector3.RIGHT * side, color.darkened(0.15))
	for i in blades:
		var a := Vector3(-0.463, 2.112 - i * 0.087, -0.004)
		var b := a + Vector3.RIGHT * 0.926
		var fall := Vector3(0, -0.069, 0.135)
		_face(a, b, b + fall, a + fall, n, color)
		_strip(0, a.y - 0.083, 0.131, 0.926, 0.014, color.darkened(0.25))


func _apron() -> void:
	# Painel cerâmico sob o brise.
	_strip(0, 0.562, 0.014, 0.965, 0.311, _accent)
	for i in 5:
		var p := Vector3((i - 2) * 0.185, 0.573, 0.024)
		var a := p - Vector3.RIGHT * 0.073
		var c := p + Vector3(0.073, 0.287, 0)
		_face(a, p, c, c - Vector3.RIGHT * 0.073, Vector3.BACK, _lining)


## Os galpões e quiosques abertos podem vir sem janela alguma.
## Fixe um respiro ou um painel pintado sobre uma parede inteira
## perto da frente, usando o mesmo acabamento da empena.
func side_panels(batch: MeshBatch, wall: Material, plan: Plan, half: float) -> void:
	if not batch._surfs.has(wall):
		return
	_batch = batch
	var previous := _mat
	_mat = wall
	for x: int in [0, plan.w - 1]:
		var outward := Vector3.LEFT if x == 0 else Vector3.RIGHT
		for z in range(plan.d - 2, maxi(0, plan.d - 6), -1):
			if plan.kind(0, x, z) != Plan.WALL or not plan.is_wallish(0, x, z - 1) or not plan.is_wallish(0, x, z + 1):
				continue
			if plan.kind(0, x - int(outward.x), z) != Plan.ROOM:
				continue
			var center := plan.cell_center(x, z) + outward * half + Vector3.UP * plan.floor_y(0)
			_frame = Transform3D(Basis(Vector3.UP.cross(outward), Vector3.UP, outward), center)
			if _usage == "galpao":
				_strip(0, 1.926, 0.018, 0.958, 0.626, Color("#292b32"))
				for i in 5:
					var a := Vector3(-0.464, 2.514 - 0.115 * i, 0.021)
					var b := a + Vector3.RIGHT * 0.928
					var drop := Vector3(0, -0.084, 0.104)
					_face(a, b, b + drop, a + drop, Vector3(0, 0.104, 0.084).normalized(), _lining)
			else:
				for i in 3:
					_apron()
					_frame.origin.y += 0.318
			sides += 1
			break
	_mat = previous
