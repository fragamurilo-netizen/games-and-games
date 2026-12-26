class_name InkStudio
extends RefCounted
## Uma região por lado anatômico. Na foto de frente a esquerda do atleta está à direita.
## A ausência de escolha conserva a peça gerada. "none" remove só aquela região.

const ZONES := {"delt":"Braço", "forearm":"Antebraço", "neck":"Pescoço", "clav":"Clavícula",
	"pec":"Peitoral", "chest":"Peito inteiro", "sternum":"Esterno", "belly":"Barriga", "flank":"Costelas",
	"back":"Costas", "thigh":"Coxa", "calf":"Panturrilha"}
const CENTRAL := ["chest", "sternum", "belly", "back"]
const COVERED := ["pec", "chest", "sternum", "back"]
const FLASH := ["fox","scarab","sunflower","orca","hourglass","ginkgo","lighthouse","balloon","cards","crescent","pulse","orbit"]
const NAMES := {
	"fox":"Raposa", "scarab":"Escaravelho", "sunflower":"Girassol", "orca":"Orca",
	"hourglass":"Ampulheta", "ginkgo":"Ginkgo", "lighthouse":"Farol", "balloon":"Balão",
	"cards":"Ases", "crescent":"Lua crescente", "pulse":"Pulso", "orbit":"Órbitas",
	"tiger":"Tigre", "iris":"Olhar", "botan":"Peônia dupla", "raven":"Corvo",
	"sierra":"Serra", "prism":"Diamante", "kraken":"Polvo", "nautilus":"Náutilo",
	"owl":"Coruja", "panther":"Pantera", "crane":"Tsuru", "sakura":"Cerejeira",
	"eclipse":"Eclipse", "moons":"Fases da lua", "plume":"Pena", "tide":"Maré",
	"honeycomb":"Colmeia", "bamboo":"Bambu", "pine":"Pinheiros", "sunburst":"Aurora",
	"koi":"Carpa", "lotus":"Lótus", "wolf":"Lobo", "moth":"Mariposa", "palm":"Palmeira",
	"mountain":"Montanhas", "peony":"Peônia", "fern":"Samambaia", "scales":"Escamas",
	"meander":"Grega", "rose":"Rosa", "lion":"Leão", "skull":"Caveira", "clock":"Relógio",
	"tribal":"Tribal", "waves":"Ondas", "mandala":"Mandala", "compass":"Bússola",
	"geo":"Geometria", "swallow":"Andorinha", "sun":"Sol", "cross":"Cruz", "web":"Teia",
	"script":"Cursiva", "barbed":"Arame", "leaves":"Louro", "heart":"Coração", "star":"Estrela",
	"crown":"Coroa", "roman":"Romanos", "snake":"Serpente", "rosary":"Terço", "anchor":"Âncora",
	"dagger":"Adaga", "wings":"Asas", "eagle":"Águia", "blackletter":"Gótica",
	"crowned_t":"T coroado", "pine_wings":"Asas e pinheiros", "red_bolt":"Raio carmim",
	"storm_dragon":"Dragão oriental", "warrior_crest":"Brasão", "neck_rosary":"Rosário e arabescos",
	"mural":"Fechada", "polinesio":"Polinésia", "muralc":"Fechada colorida", "portrait":"Rosto", "virgin":"Santa", "band":"Faixa preta"}
const WRAPS := ["scales", "meander", "tribal", "waves", "geo", "barbed", "honeycomb", "tide", "mural", "muralc", "polinesio", "band"]
const WIDE := ["pulse","orbit","sierra","moons", "pine", "sunburst", "wings", "eagle", "script", "blackletter", "roman", "mountain", "meander", "leaves", "pine_wings",
	"mural", "muralc", "polinesio", "tribal"]
## No peito inteiro, estas ocupam a altura do peitoral. As outras são uma linha.
const TALL := ["wings", "eagle", "pine_wings", "mural", "muralc", "polinesio", "tribal"]
const TONES := ["Original", "Preta", "Carmim", "Jade", "Ocre", "Índigo", "Violeta", "Aço"]
const SIZES := [0.55, 0.78, 1.0]


static func available(zone: String) -> Array:
	if zone in ["chest", "clav"]:
		return WIDE
	var out := NAMES.keys()
	if zone == "belly":
		return out
	for wide: String in ["wings", "eagle", "blackletter", "pine_wings"]:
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
			# Ausência conserva o desenho e o desbotamento dos saves antigos.
			if spec.get("flip") is bool and spec.flip:
				out[key]["flip"] = true
			if spec.has("finish"):
				out[key]["finish"] = _number(spec.finish, 3, 0)
			if spec.has("turn"):
				out[key]["turn"] = _number(spec.turn, 2, 1)
			if spec.has("wear"):
				out[key]["wear"] = _number(spec.wear, 2, 0)
	return out


static func piece(zone: String, sx: float, spec: Dictionary, seed_value: int, age: int) -> Dictionary:
	var m := String(spec.m)
	var z := "sleeve" if zone == "delt" and m in WRAPS else zone
	var fade := clampf((age - 24) * 0.018, 0.05, 0.6)
	if spec.get("wear", 0) == 1:
		fade = 0.0
	elif spec.get("wear", 0) == 2:
		fade = 0.78
	return {"z":z, "sx":sx, "m":m, "sd":hash([seed_value, zone, sx, m, 0]),
		"tone":int(spec.get("tone", 0)), "scale":SIZES[int(spec.get("size", 2))],
		"col":true, "fade":fade, "flip":bool(spec.get("flip", false)), "finish":int(spec.get("finish",0)), "angle":deg_to_rad(15.0 * (float(spec.get("turn", 1)) - 1.0))}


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
			var names := ["koi", "fern", "peony", "wolf", "moth", "lotus", "scales", "meander", "palm", "mountain",
				"crane", "sakura", "owl", "panther", "eclipse", "bamboo", "plume", "honeycomb", "tide"]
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


## Conjuntos de motivos compatíveis. A peça longa usa a curvatura
## do braço, a larga acompanha a clavícula. Os vetores guardam, na
## ordem, os motivos focais, as faixas, as escritas e o tom de acento.
const COLLECTIONS := [
	[["koi","lotus","crane","botan","sakura"], ["waves","scales","tide"], ["moons","mountain"], 2],
	[["panther","fern","peony","sunflower","ginkgo","palm"], ["bamboo","plume","fern"], ["leaves","pine"], 3],
	[["eclipse","crescent","iris","mandala","moth"], ["geo","honeycomb"], ["moons","orbit","sunburst"], 6],
	[["skull","swallow","rose","clock","dagger","heart"], ["barbed","rose"], ["script","blackletter"], 2],
	[["raven","tiger","snake","lion","wolf","owl"], ["scales","tribal"], ["eagle","wings","roman"], 7],
	[["anchor","lighthouse","compass","orca","kraken","nautilus"], ["waves","tide"], ["sierra","script"], 5],
	[["prism","scarab","sun","hourglass","snake","cross"], ["meander","geo","honeycomb"], ["pulse","roman"], 4],
	[["fox","owl","wolf","eclipse","plume","raven"], ["fern","plume","bamboo"], ["sierra","pine","mountain"], 7],
]


## Só no nascimento dos atletas gerados. Mantém o número inicial de
## tatuagens e as regiões escolhidas. O resultado usa o formato editável
## da ficha e permanece o mesmo se o catálogo mudar após o primeiro save.
static func design(f: Fighter, age: int) -> void:
	var n := int(f.look.get("tt",0))
	if n == 0 or f.look.has("ink") or f.look.has("ed") or not f.vida.get("rep",{}).get("treino",false):
		return
	var seed_value := f.face_seed
	var r := RandomNumberGenerator.new()
	r.seed = hash([seed_value,"coleção de estúdio"])
	if r.randf() < 0.21:
		return
	var collection: Array = COLLECTIONS[r.randi() % COLLECTIONS.size()]
	var finish := r.randi_range(0,3)
	var accent := r.randf() < 0.32
	var old := RigInk.pieces(seed_value,n,0,f.is_female(),age,f.eth in [FaceGen.E_PAC,FaceGen.E_MEL])
	var overrides := {}
	var used := []
	for pc: Dictionary in old:
		var zone := String(pc.z)
		if f.is_female() and zone in COVERED:
			continue
		var group := 2 if zone in ["clav","chest"] else (1 if zone in ["sleeve","forearm"] else 0)
		var pool: Array = collection[group]
		var start := r.randi() % pool.size()
		var m := String(pool[start])
		for i in pool.size():
			m = pool[(start+i) % pool.size()]
			if m not in used:
				break
		used.append(m)
		var slot_name := slot("delt" if zone=="sleeve" else zone,pc.sx)
		var written := m in ["script","roman","blackletter"]
		var tilt := 1 if group==2 or written else r.randi_range(0,2)
		var size := 2 if group == 1 or r.randf() < 0.61 else r.randi_range(0,1)
		var tone := int(collection[3]) if group == 0 and accent and r.randf() < 0.43 else 1
		overrides[slot_name] = {"m":m, "size":size, "finish":finish, "tone":tone, "turn":tilt,
			"flip":not written and group!=2 and pc.sx<0.0}
	if not overrides.is_empty():
		f.look.ink = clean(overrides)
