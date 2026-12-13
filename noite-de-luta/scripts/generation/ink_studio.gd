class_name InkStudio
extends RefCounted
## Uma região por lado anatômico. Na foto de frente a esquerda do atleta está à direita.
## A ausência de escolha conserva a peça gerada. "none" remove só aquela região.

const ZONES := {"delt":"Braço", "forearm":"Antebraço", "neck":"Pescoço", "clav":"Clavícula",
	"pec":"Peitoral", "chest":"Peito inteiro", "sternum":"Esterno", "flank":"Costelas",
	"back":"Costas", "thigh":"Coxa", "calf":"Panturrilha"}
const CENTRAL := ["chest", "sternum", "back"]
const COVERED := ["pec", "chest", "sternum", "back"]
const NAMES := {
	"koi":"Carpa", "lotus":"Lótus", "wolf":"Lobo", "moth":"Mariposa", "palm":"Palmeira",
	"mountain":"Montanhas", "peony":"Peônia", "fern":"Samambaia", "scales":"Escamas",
	"meander":"Grega", "rose":"Rosa", "lion":"Leão", "skull":"Caveira", "clock":"Relógio",
	"tribal":"Tribal", "waves":"Ondas", "mandala":"Mandala", "compass":"Bússola",
	"geo":"Geometria", "swallow":"Andorinha", "sun":"Sol", "cross":"Cruz", "web":"Teia",
	"script":"Cursiva", "barbed":"Arame", "leaves":"Louro", "heart":"Coração", "star":"Estrela",
	"crown":"Coroa", "roman":"Romanos", "snake":"Serpente", "rosary":"Terço", "anchor":"Âncora",
	"dagger":"Adaga", "wings":"Asas", "eagle":"Águia", "blackletter":"Gótica"}
const WRAPS := ["scales", "meander", "tribal", "waves", "geo", "barbed"]
const WIDE := ["wings", "eagle", "script", "blackletter", "roman", "mountain", "meander", "leaves"]
const TONES := ["Original", "Preta", "Carmim", "Jade", "Ocre", "Índigo"]
const SIZES := [0.55, 0.78, 1.0]


static func available(zone: String) -> Array:
	if zone in ["chest", "clav"]:
		return WIDE
	var out := NAMES.keys()
	for wide: String in ["wings", "eagle", "blackletter"]:
		out.erase(wide)
	return out


static func slot(zone: String, side: float) -> String:
	return zone if zone in CENTRAL else zone + ("_l" if side > 0.0 else "_r")


static func _number(v: Variant, hi: int, fallback: int) -> int:
	return clampi(int(v), 0, hi) if typeof(v) in [TYPE_INT, TYPE_FLOAT] and is_finite(float(v)) else fallback


## Só chaves e valores conhecidos atravessam a importação do elenco.
static func clean(source: Variant) -> Dictionary:
	var out := {}
	if not source is Dictionary:
		return out
	for zone: String in ZONES:
		for side: float in ([1.0] if zone in CENTRAL else [-1.0, 1.0]):
			var key := slot(zone, side)
			var spec: Variant = source.get(key)
			if not spec is Dictionary:
				continue
			var motif: Variant = spec.get("m")
			if not motif is String or (motif != "none" and motif not in available(zone)):
				continue
			out[key] = {"m": motif, "tone": _number(spec.get("tone"), TONES.size() - 1, 0),
				"size": _number(spec.get("size"), SIZES.size() - 1, 2)}
	return out


static func piece(zone: String, sx: float, spec: Dictionary, seed_value: int, age: int) -> Dictionary:
	var m := String(spec.m)
	var z := "sleeve" if zone == "delt" and m in WRAPS else zone
	return {"z":z, "sx":sx, "m":m, "sd":hash([seed_value, zone, sx, m, 0]),
		"tone":int(spec.get("tone", 0)), "scale":SIZES[int(spec.get("size", 2))],
		"col":true, "fade":clampf((age - 24) * 0.018, 0.05, 0.6)}


static func compose(face: Dictionary, base: Array) -> Array:
	var seed_value := int(face.get("ink_seed", 0))
	var opts: Dictionary = face.get("ink_options", {})
	var age := int(face.get("age", 27))
	var fem := bool(face.get("fem", false))
	var worn := int(face.get("body_tat", 0))
	var out := []
	# Uma peça extra nas pernas ou nas costelas sem deslocar os sorteios antigos.
	if worn > 0:
		var r := RandomNumberGenerator.new()
		r.seed = hash([seed_value, "pernas e costelas"])
		if r.randf() < [0.0, 0.11, 0.38, 0.73][mini(worn, 3)]:
			var zones := ["calf", "thigh", "flank"]
			var names := ["koi", "fern", "peony", "wolf", "moth", "lotus", "scales", "meander", "palm", "mountain"]
			var zone: String = zones[r.randi() % zones.size()]
			base.append(piece(zone, InkArt.side(seed_value), {"m":names[r.randi() % names.size()]}, seed_value, age))
	# Um desenho de peito inteiro cobre as peças automáticas do mesmo espaço.
	var full: bool = opts.get("chest", {}).get("m", "none") != "none"
	var separate := false
	for key: String in ["pec_l", "pec_r", "sternum"]:
		if opts.get(key, {}).get("m", "none") != "none":
			separate = true
	for pc: Dictionary in base:
		var zone := String(pc.z)
		if (full and zone in ["pec", "sternum"]) or (separate and zone == "chest"):
			continue
		var key := slot("delt" if zone == "sleeve" else zone, float(pc.sx))
		if not opts.has(key):
			out.append(pc)
	for key: String in opts:
		var spec: Dictionary = opts[key]
		var zone := key.get_slice("_", 0)
		if spec.m == "none" or (fem and zone in COVERED):
			continue
		out.append(piece(zone, -1.0 if key.ends_with("_r") else 1.0, spec, seed_value, age))
	return out
