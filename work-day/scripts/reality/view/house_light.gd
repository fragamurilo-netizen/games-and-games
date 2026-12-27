extends RefCounted
## Luz calculada da casa: carrega data/reality/luz (feita por tools/reality/luz_assar.py) e entrega aos
## shaders, por parâmetros globais, a luz do céu, do sol na hora certa e das luminárias acesas.

const PASTA := "res://data/reality/luz/"
## Branco de cada sala: a câmera se acerta com a tinta das paredes, então o rebote das luminárias volta corrigido.
const BRANCO := {"A": Color(0.92, 1.02, 1.30), "S": Color(1.0, 1.02, 1.08), "J": Color(0.96, 1.02, 1.12), "K": Color(0.98, 1.0, 1.10),
	"H": Color(1.0, 1.0, 1.04), "X": Color(0.94, 1.02, 1.08), "L": Color(1.0, 1.02, 1.0), "B": Color(1.05, 0.98, 1.03)}
const REBOTE := 1.3           # a luz que rebate no forro e no alto das paredes, frente à luz direta

var ok := false
var _tex: Array[ImageTexture3D] = []      # duas por camada: cor e direção
var _piso: ImageTexture
var _salas: ImageTexture
var _img: Image
var _sol: PackedFloat32Array = []
var _k := -1
var _letras: PackedStringArray = []
var _ultimo := {}


func load_all(planta: PackedStringArray) -> bool:
	_letras = planta
	var info: Variant = JSON.parse_string(FileAccess.get_file_as_string(PASTA + "volume.json")) if FileAccess.file_exists(PASTA + "volume.json") else null
	if not info is Dictionary or not FileAccess.file_exists(PASTA + "volume.bin"):
		return false
	var dims: Array = info["dims"]
	var nx := int(dims[0])
	var ny := int(dims[1])
	var nz := int(dims[2])
	var raw := FileAccess.get_file_as_bytes(PASTA + "volume.bin").decompress(int(info["bytes"]), FileAccess.COMPRESSION_DEFLATE)
	var fatia := nx * ny * 4
	if raw.size() != fatia * nz * int(info["camadas"]) * 2:
		push_error("luz da casa: volume.bin com tamanho errado")
		return false
	for c in int(info["camadas"]) * 2:
		var l: Array[Image] = []
		for z in nz:
			l.append(Image.create_from_data(nx, ny, false, Image.FORMAT_RGBE9995 if c % 2 == 0 else Image.FORMAT_RGBA8, raw.slice((c * nz + z) * fatia, (c * nz + z + 1) * fatia)))
		var t := ImageTexture3D.new()
		t.create(l[0].get_format(), nx, ny, nz, false, l)
		_tex.append(t)
	for f: float in info["sol"]:
		_sol.append(f)
	var p: Array = info["piso"]
	var chao := FileAccess.get_file_as_bytes(PASTA + "piso.bin").decompress(int(p[0]) * int(p[1]) * 2, FileAccess.COMPRESSION_DEFLATE)
	_piso = ImageTexture.create_from_image(Image.create_from_data(int(p[0]), int(p[1]), false, Image.FORMAT_RG8, chao))
	_img = Image.create_empty(nx / 4, nz / 4, false, Image.FORMAT_RGBAH)
	_img.fill(Color(1, 1, 1, 1))
	_salas = ImageTexture.create_from_image(_img)
	var o: Array = info["origem"]
	_global("cv_luz_origem", Vector4(o[0], o[1], o[2], 1.0 / float(info["celula"])))
	_global("cv_luz_dims", Vector3(nx, ny, nz))
	_global("cv_luz_ceu_c", _tex[0].get_rid())
	_global("cv_luz_ceu_d", _tex[1].get_rid())
	_global("cv_luz_lamp_c", _tex[2].get_rid())
	_global("cv_luz_lamp_d", _tex[3].get_rid())
	_global("cv_luz_piso", _piso.get_rid())
	_global("cv_luz_salas", _salas.get_rid())
	ok = true
	return true


func _global(nome: StringName, v: Variant) -> void:
	RenderingServer.global_shader_parameter_set(nome, v)


func turn(on: bool) -> void:
	_global("cv_luz_liga", 1.0 if on and ok else 0.0)


## f = fração do dia (0 nascer, 1 pôr); sol e ceu em cor linear já com a força.
func daylight(f: float, sol: Color, ceu: Color) -> void:
	if not ok:
		return
	var k := 0
	while k < _sol.size() - 2 and f > _sol[k + 1]:
		k += 1
	if k != _k:
		_k = k
		_global("cv_luz_sol_a_c", _tex[4 + k * 2].get_rid())
		_global("cv_luz_sol_a_d", _tex[5 + k * 2].get_rid())
		_global("cv_luz_sol_b_c", _tex[6 + k * 2].get_rid())
		_global("cv_luz_sol_b_d", _tex[7 + k * 2].get_rid())
	_global("cv_luz_hora", clampf(inverse_lerp(_sol[k], _sol[k + 1], f), 0.0, 1.0))
	_global("cv_luz_sol", Vector3(sol.r, sol.g, sol.b))
	_global("cv_luz_ceu", Vector3(ceu.r, ceu.g, ceu.b))


static func balance(sala: String, forca: float, manda: float, tom := Color.WHITE) -> Color:
	var c: Color = BRANCO.get(sala, Color.WHITE) * tom.srgb_to_linear() * (forca * REBOTE)
	c.a = manda
	return c


## cor: letra da sala -> Color linear que multiplica a luz das luminárias; a = quanto elas mandam na luz direta.
func rooms(cor: Dictionary) -> void:
	if not ok or cor == _ultimo:
		return
	_ultimo = cor.duplicate()
	for z in _img.get_height():
		for x in _img.get_width():
			var lx := clampi(x - 1, 0, _letras[0].length() - 1)
			var lz := clampi(z - 1, 0, _letras.size() - 1)
			_img.set_pixel(x, z, cor.get(_letras[lz][lx], Color(1, 1, 1, 1)))
	_salas.update(_img)


func free_all() -> void:
	turn(false)
