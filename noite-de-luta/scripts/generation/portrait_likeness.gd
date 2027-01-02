class_name PortraitLikeness
extends RefCounted
## Semelhança com o lutador real (3.86). `data/world/scan_rostos.json` guarda
## só números, medidas tiradas de fotos oficiais usadas como referência: as
## pessoas do banco que emprestam pele, olhos, nariz e boca, o quanto cada
## medida da malha se desloca, e o cabelo e a barba mais próximos. Nenhuma foto
## entra no jogo, no save ou no APK. Gerado por tools/retratos_hd/11_scan.py.

const PATH := "res://data/world/scan_rostos.json"
## Uma medida vale 1/STEP por unidade gravada.
const STEP := 48.0
## Chaves do editor que mudam o rosto: mexer em qualquer uma delas é pedir o
## rosto do editor, e o ajuste do atleta sai da frente.
const FACE_KEYS := ["fs", "es", "ns", "mt", "cn", "ex", "bw", "lp", "er", "sk", "ey", "fm", "deviation", "semente", "studio_cast",
	"base_visual", "geo", "fxf", "an_bridge", "an_brow", "an_brow_gap", "an_cheek", "an_chin", "an_ears", "an_eyes", "an_jaw", "an_length", "an_lid",
	"an_lips", "an_mouth", "an_nose", "an_slant", "an_spacing", "an_tip", "an_width"]

static var _lock := Mutex.new()
static var _loaded := false
static var _measures: PackedStringArray = []
static var _rows: Dictionary = {}


static func _open() -> void:
	_lock.lock()
	if not _loaded:
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if data is Dictionary:
			_measures = PackedStringArray(data.get("medidas", []))
			_rows = data.get("atletas", {})
		_loaded = true
	_lock.unlock()


static func has(key: String) -> bool:
	_open()
	return _rows.has(key)


static func keys() -> Array:
	_open()
	return _rows.keys()


## Chave do ajuste que vale para este atleta, ou vazio quando é fictício, não
## tem ajuste ou o jogador mexeu no rosto dele.
static func key_for(f: Fighter, w: GameWorld = null) -> String:
	var key := RealPhotos.likeness_key(f, w)
	if key == "" or not has(key):
		return ""
	if not f.look.has("ed"):
		return key
	if f.look0.is_empty():
		# Os atletas revisados à mão já saem de fábrica com a marca de edição.
		return key if _rows[key].has("ed") else ""
	var selected: Array = f.look0.get("portrait_keys", [])
	for k: String in FACE_KEYS:
		if k in selected or f.look.get(k) != f.look0.get(k):
			return ""
	return key


## {parts, values: {medida: valor}, hs, cap, bd, beard, tone, hair, fuzz}.
## `parts` com -1 e `cap`/`beard` com -2 deixam a escolha para a ficha, e -1 em
## `cap`/`beard` é cabeça ou rosto raspado. `hs` e `bd` são o corte e a barba
## da ficha em que `cap` e `beard` valem.
static func recipe(key: String) -> Dictionary:
	if not has(key):
		return {}
	var row: Dictionary = _rows[key]
	var raw := Marshalls.base64_to_raw(String(row.v))
	var values := {}
	for i in mini(raw.size(), _measures.size()):
		values[_measures[i]] = raw.decode_s8(i) / STEP
	var out := {"parts": Vector4i(-1, -1, -1, -1), "values": values,
		"hs": int(row.get("hs", -1)), "cap": int(row.get("c", -2)), "bd": int(row.get("bd", -1)), "beard": int(row.get("b", -2))}
	# Leitura conferida foto por foto (4.63): couro raspado, sombra da barba feita, cheiura da barba e íris.
	if row.has("n"):
		out["novo"] = true
		out["couro"] = float(row.n[0]) / 100.0
		out["sombra"] = float(row.n[1]) / 100.0
		out["fio"] = float(row.n[2]) / 100.0
	if row.has("p"):
		out.parts = Vector4i(row.p[0], row.p[1], row.p[2], row.p[3])
	for pair: Array in [["t", "tone"], ["h", "hair"], ["f", "fuzz"], ["e", "iris"]]:
		if row.has(pair[0]):
			var c := Color.html(String(row[pair[0]]))
			out[pair[1]] = Vector3(c.r, c.g, c.b)
	return out
