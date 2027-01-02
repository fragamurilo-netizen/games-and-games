class_name InkCatalog
extends RefCounted
## Catálogo das tatuagens originais: o que cada desenho é, em que lugares do corpo cabe e o tamanho natural dele na pele.
## Os dados saem de `tools/tinta/monta.py` (`data/tinta/catalogo.json` e `data/tinta/desenhos.bin`).
##
## A tatuagem que o atleta usa fica em `look.tinta`, uma lista de até `LIMIT` peças:
##   z lugar, s lado (1 o esquerdo do atleta, -1 o direito), m desenho, x e y centímetros a partir do centro do lugar vistos
##   por quem olha a pele (x para a direita, y para baixo), cm o maior lado, g graus, tone e wear como em `InkStudio`, flip espelha.

const PATH := "res://data/tinta/catalogo.json"
const LIMIT := 40
const ZONES := {"rosto": "Rosto", "cabeca": "Cabeça", "nuca": "Nuca", "neck": "Pescoço", "delt": "Ombro", "sleeve": "Braço", "forearm": "Antebraço",
	"mao": "Mão", "clav": "Clavícula", "chest": "Peito inteiro", "pec": "Peitoral", "sternum": "Esterno", "belly": "Barriga", "flank": "Costelas",
	"back": "Costas", "thigh": "Coxa", "calf": "Panturrilha", "pe": "Pé"}
const CENTRAL := ["chest", "sternum", "belly", "back", "nuca"]
## Quanto a peça pode sair do centro do lugar e o tamanho que cabe nele, em centímetros.
const ROOM := {"rosto": Vector3(9.0, 9.0, 14.0), "cabeca": Vector3(20.0, 14.0, 24.0), "nuca": Vector3(7.0, 6.0, 16.0), "neck": Vector3(6.0, 5.0, 14.0),
	"delt": Vector3(9.0, 9.0, 24.0), "sleeve": Vector3(17.0, 12.0, 34.0), "forearm": Vector3(14.0, 11.0, 27.0), "mao": Vector3(5.0, 8.0, 26.0),
	"clav": Vector3(9.0, 4.0, 22.0), "chest": Vector3(10.0, 10.0, 46.0), "pec": Vector3(9.0, 9.0, 22.0), "sternum": Vector3(8.0, 12.0, 30.0),
	"belly": Vector3(16.0, 12.0, 38.0), "flank": Vector3(14.0, 16.0, 40.0), "back": Vector3(20.0, 24.0, 56.0), "thigh": Vector3(28.0, 18.0, 44.0),
	"calf": Vector3(19.0, 16.0, 38.0), "pe": Vector3(4.0, 7.0, 15.0)}

static var _lock := Mutex.new()
static var _list := []
static var _by_id := {}
static var _by_zone := {}


static func _open() -> void:
	_lock.lock()
	if _list.is_empty():
		var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH)) if FileAccess.file_exists(PATH) else []
		for d: Variant in (raw if raw is Array else []):
			_by_id[String(d.id)] = d
			for zone: String in d.partes:
				if not _by_zone.has(zone):
					_by_zone[zone] = []
				_by_zone[zone].append(d)
			_list.append(d)
	_lock.unlock()


## Todos os desenhos: {id, nome, tema, estilo, partes, cm, volta}. `par`: peça presa aos dedos, com chapa própria para a mão
## direita; `foco` é a parte da chapa onde está o desenho, para a miniatura.
static func all() -> Array:
	_open()
	return _list


static func find(id: String) -> Dictionary:
	_open()
	return _by_id.get(id, {})


## Os desenhos que cabem num lugar do corpo.
static func for_zone(zone: String) -> Array:
	_open()
	return _by_zone.get(zone, [])


static func _real(v: Variant, lo: float, hi: float, fallback: float) -> float:
	return clampf(float(v), lo, hi) if typeof(v) in [TYPE_INT, TYPE_FLOAT] and is_finite(float(v)) else fallback


## Só peça conhecida, no lugar e no tamanho que cabem, atravessa a importação do elenco.
static func clean(source: Variant) -> Array:
	var out := []
	if not source is Array:
		return out
	for spec: Variant in source:
		if out.size() >= LIMIT:
			break
		if not spec is Dictionary or not spec.get("z") is String or not spec.get("m") is String or not ROOM.has(spec.z):
			continue
		var card := find(spec.m)
		if card.is_empty():
			continue
		var room: Vector3 = ROOM[spec.z]
		var pc := {"z": spec.z, "s": -1 if _real(spec.get("s"), -1.0, 1.0, 1.0) < 0.0 and spec.z not in CENTRAL else 1, "m": spec.m,
			"x": snappedf(_real(spec.get("x"), -room.x, room.x, 0.0), 0.1), "y": snappedf(_real(spec.get("y"), -room.y, room.y, 0.0), 0.1),
			"cm": snappedf(_real(spec.get("cm"), 1.0, room.z, minf(float(card.cm), room.z)), 0.1)}
		for key: String in ["g", "tone", "wear"]:
			var v := _real(spec.get(key), -180.0 if key == "g" else 0.0, {"g": 180.0, "tone": InkStudio.TONES.size() - 1.0, "wear": 2.0}[key], 0.0)
			if roundi(v) != 0:
				pc[key] = roundi(v)
		if spec.get("flip") is bool and spec.flip:
			pc.flip = true
		out.append(pc)
	return out


## As peças de `look.tinta` no formato que o corpo desenha. No corpo feminino o top cobre o peito.
static func pieces(list: Array, age: int, fem: bool) -> Array:
	var out := []
	for spec: Dictionary in list:
		if fem and spec.z in ["pec", "chest", "sternum"]:
			continue
		var card := find(spec.m)
		if card.is_empty():
			continue
		var fade: float = [clampf((age - 24) * 0.018, 0.05, 0.6), 0.0, 0.78][int(spec.get("wear", 0))]
		out.append({"z": spec.z, "sx": float(spec.s), "m": spec.m + ("_d" if card.get("par", false) and spec.s < 0 else ""), "sd": 1, "x": float(spec.x), "y": float(spec.y), "cm": float(spec.cm),
			"angle": deg_to_rad(float(spec.get("g", 0))), "tone": int(spec.get("tone", 0)), "scale": 1.0, "col": true, "fade": fade,
			"flip": bool(spec.get("flip", false)), "finish": 0, "wrap": bool(card.get("volta", false)), "own": float(card.cm)})
	return out
