extends RefCounted
## Captura de movimento de gente de verdade na luta 3D. O cérebro da luta continua dono dos pés, da
## distância, do instante do contato e do resultado; daqui saem o tronco, o balanço da guarda e o
## caminho dos braços, gravados com boxeadores e lutadores (Carnegie Mellon, ver tools/captura).
## Cada quadro guarda direções de osso no eixo do atleta (frente, cima, direita), sempre com a
## esquerda na frente: o canhoto recebe o espelho e cada corpo aplica o próprio comprimento.
const PATH := "res://data/corpo3d/captura.bin"

enum { HIP, HIP_F, HIP_U, CHEST_F, CHEST_U, HEAD_F, HEAD_U, NECK, R_UP, R_FORE, L_UP, L_FORE, R_THIGH, R_SHIN, R_FOOT, R_ANKLE, L_THIGH, L_SHIN, L_FOOT, L_ANKLE, ADVANCE }
const AT := [0, 3, 6, 9, 12, 15, 18, 21, 27, 30, 39, 42, 48, 51, 54, 57, 60, 63, 66, 69]
const UPPER := 12

## Guarda de cada escola: trechos gravados, inclinação do tronco, perfil do corpo e onde as mãos
## moram em relação às da gravação (frente, cima, fora), em alturas de cabeça.
const STYLES := {
	"mma": {"idle": ["solto_b", "boxe_b"], "lean": 0.0, "blade": 0.0, "lead": Vector3(0.10, -0.04, 0.0), "rear": Vector3(0.02, 0.0, 0.0), "speed": 1.0},
	"boxe": {"idle": ["boxe_a", "boxe_c"], "lean": 1.0, "blade": 5.0, "lead": Vector3(0.0, 0.0, 0.0), "rear": Vector3(0.0, 0.06, 0.0), "speed": 1.05},
	"thai": {"idle": ["firme_a", "firme_b"], "lean": -5.0, "blade": -16.0, "lead": Vector3(0.24, 0.30, 0.04), "rear": Vector3(0.16, 0.24, 0.08), "speed": 0.92},
	"kick": {"idle": ["solto_a", "boxe_c"], "lean": -1.0, "blade": 0.0, "lead": Vector3(0.05, 0.12, 0.0), "rear": Vector3(0.0, 0.08, 0.0), "speed": 1.05},
	"dutch": {"idle": ["boxe_c", "solto_a"], "lean": 3.0, "blade": -5.0, "lead": Vector3(-0.05, 0.18, -0.03), "rear": Vector3(-0.02, 0.14, -0.03), "speed": 1.0},
	"kyokushin": {"idle": ["firme_a"], "lean": 0.0, "blade": -18.0, "lead": Vector3(-0.05, 0.22, 0.12), "rear": Vector3(-0.05, 0.20, 0.14), "speed": 0.9},
	"karate": {"idle": ["solto_a", "firme_b"], "lean": -4.0, "blade": 18.0, "lead": Vector3(0.55, -0.62, 0.0), "rear": Vector3(0.18, -0.72, 0.0), "speed": 1.25},
	"tkd": {"idle": ["solto_a"], "lean": -4.0, "blade": 20.0, "lead": Vector3(0.10, -1.15, 0.10), "rear": Vector3(0.10, -0.52, 0.0), "speed": 1.3},
	"capoeira": {"idle": ["solto_a", "baixo_a"], "lean": 6.0, "blade": 4.0, "lead": Vector3(0.20, -0.55, 0.10), "rear": Vector3(0.15, -0.95, 0.20), "speed": 1.2},
	"wrestler": {"idle": ["baixo_a", "baixo_b"], "lean": 9.0, "blade": -10.0, "lead": Vector3(0.42, -0.42, 0.02), "rear": Vector3(0.36, -0.38, 0.04), "speed": 0.95},
	"greco": {"idle": ["baixo_a"], "lean": 5.0, "blade": -20.0, "lead": Vector3(0.40, -0.40, 0.08), "rear": Vector3(0.40, -0.40, 0.08), "speed": 0.85},
	"judo": {"idle": ["firme_b", "baixo_a"], "lean": 0.0, "blade": -10.0, "lead": Vector3(0.60, -0.16, 0.03), "rear": Vector3(0.42, -0.28, 0.05), "speed": 0.85},
	"sambo": {"idle": ["baixo_b", "boxe_b"], "lean": 4.0, "blade": -4.0, "lead": Vector3(0.32, -0.20, 0.0), "rear": Vector3(0.08, -0.06, 0.0), "speed": 0.95},
	"sumo": {"idle": ["baixo_a"], "lean": 14.0, "blade": -24.0, "lead": Vector3(0.42, -0.62, 0.10), "rear": Vector3(0.42, -0.62, 0.10), "speed": 0.75},
	"bjj": {"idle": ["firme_b", "solto_a"], "lean": 4.0, "blade": -5.0, "lead": Vector3(0.48, -0.10, 0.02), "rear": Vector3(0.32, -0.12, 0.05), "speed": 0.88},
}

## Guarda de quem todo mundo reconhece, por cima da escola dele: o que muda é só o que se vê na
## transmissão (altura das mãos, quanto mostra o peito, inclinação e ritmo).
const OWN := {
	"ilia-topuria": {"idle": ["boxe_a", "boxe_b"], "lean": 4.0, "blade": 2.0, "lead": Vector3(-0.04, 0.10, -0.04), "rear": Vector3(-0.02, 0.10, -0.04), "speed": 0.96},
	"max-holloway": {"idle": ["solto_b", "boxe_c"], "lean": -3.0, "blade": 6.0, "lead": Vector3(0.16, -0.26, 0.02), "rear": Vector3(0.05, -0.10, 0.04), "speed": 1.22},
	"alex-pereira": {"idle": ["firme_a"], "lean": -4.0, "blade": -8.0, "lead": Vector3(0.36, -0.22, 0.02), "rear": Vector3(0.02, 0.06, 0.02), "speed": 0.72},
	"israel-adesanya": {"idle": ["solto_a", "firme_b"], "lean": -6.0, "blade": 10.0, "lead": Vector3(0.28, -0.66, 0.05), "rear": Vector3(0.05, -0.24, 0.02), "speed": 1.05},
	"conor-mcgregor": {"idle": ["solto_a"], "lean": -5.0, "blade": 22.0, "lead": Vector3(0.62, -0.42, 0.0), "rear": Vector3(0.12, -0.46, 0.0), "speed": 1.12},
	"jon-jones": {"idle": ["firme_b", "solto_a"], "lean": 2.0, "blade": 4.0, "lead": Vector3(0.85, 0.02, 0.0), "rear": Vector3(0.22, -0.18, 0.06), "speed": 0.82},
	"islam-makhachev": {"idle": ["firme_a", "boxe_b"], "lean": 0.0, "blade": -2.0, "lead": Vector3(0.34, -0.04, 0.0), "rear": Vector3(0.04, 0.04, 0.0), "speed": 0.9},
	"sean-omalley": {"idle": ["solto_a", "solto_b"], "lean": -4.0, "blade": 18.0, "lead": Vector3(0.30, -0.72, 0.06), "rear": Vector3(0.08, -0.34, 0.0), "speed": 1.28},
	"charles-oliveira": {"idle": ["firme_b", "boxe_b"], "lean": -2.0, "blade": -14.0, "lead": Vector3(0.26, 0.20, 0.02), "rear": Vector3(0.14, 0.18, 0.05), "speed": 0.98},
	"dustin-poirier": {"idle": ["boxe_b", "boxe_a"], "lean": 3.0, "blade": 4.0, "lead": Vector3(-0.02, 0.14, -0.05), "rear": Vector3(-0.04, 0.12, -0.05), "speed": 0.98},
	"justin-gaethje": {"idle": ["boxe_c", "baixo_b"], "lean": 6.0, "blade": -14.0, "lead": Vector3(-0.06, 0.18, -0.06), "rear": Vector3(-0.06, 0.18, -0.06), "speed": 1.08},
	"merab-dvalishvili": {"idle": ["solto_b", "baixo_b"], "lean": 5.0, "blade": 0.0, "lead": Vector3(0.30, -0.52, 0.04), "rear": Vector3(0.20, -0.40, 0.04), "speed": 1.35},
	"khamzat-chimaev": {"idle": ["baixo_a", "boxe_b"], "lean": 7.0, "blade": -8.0, "lead": Vector3(0.36, -0.34, 0.02), "rear": Vector3(0.20, -0.22, 0.02), "speed": 1.05},
	"dricus-du-plessis": {"idle": ["firme_b", "solto_b"], "lean": 2.0, "blade": -12.0, "lead": Vector3(0.38, -0.36, 0.08), "rear": Vector3(0.20, -0.34, 0.12), "speed": 0.98},
	"sean-strickland": {"idle": ["firme_a"], "lean": -9.0, "blade": 14.0, "lead": Vector3(0.10, -0.66, -0.16), "rear": Vector3(0.18, 0.02, -0.08), "speed": 0.92},
	"tom-aspinall": {"idle": ["boxe_c", "solto_b"], "lean": 0.0, "blade": 4.0, "lead": Vector3(0.14, -0.20, 0.0), "rear": Vector3(0.02, 0.0, 0.0), "speed": 1.15},
	"ciryl-gane": {"idle": ["solto_a", "solto_b"], "lean": -4.0, "blade": 10.0, "lead": Vector3(0.32, -0.46, 0.04), "rear": Vector3(0.10, -0.22, 0.0), "speed": 1.15},
	"leon-edwards": {"idle": ["boxe_c", "firme_b"], "lean": -1.0, "blade": 8.0, "lead": Vector3(0.30, 0.02, 0.0), "rear": Vector3(0.02, 0.06, 0.0), "speed": 0.96},
	"kamaru-usman": {"idle": ["boxe_b", "firme_a"], "lean": 2.0, "blade": 0.0, "lead": Vector3(0.24, -0.02, 0.0), "rear": Vector3(0.04, 0.04, 0.0), "speed": 0.9},
	"alexander-volkanovski": {"idle": ["boxe_a", "boxe_c"], "lean": 4.0, "blade": 2.0, "lead": Vector3(0.10, -0.06, 0.0), "rear": Vector3(0.0, 0.04, -0.02), "speed": 1.22},
	"petr-yan": {"idle": ["boxe_c", "boxe_b"], "lean": 2.0, "blade": -8.0, "lead": Vector3(-0.06, 0.20, -0.06), "rear": Vector3(-0.06, 0.18, -0.06), "speed": 0.96},
	"cory-sandhagen": {"idle": ["solto_a", "solto_b"], "lean": -3.0, "blade": 6.0, "lead": Vector3(0.28, -0.40, 0.04), "rear": Vector3(0.12, -0.24, 0.04), "speed": 1.22},
	"robert-whittaker": {"idle": ["solto_a"], "lean": -1.0, "blade": 16.0, "lead": Vector3(0.38, -0.40, 0.0), "rear": Vector3(0.08, -0.24, 0.0), "speed": 1.25},
	"stephen-thompson": {"idle": ["solto_a"], "lean": -5.0, "blade": 26.0, "lead": Vector3(0.44, -0.86, 0.04), "rear": Vector3(0.14, -0.70, 0.0), "speed": 1.3},
	"valentina-shevchenko": {"idle": ["firme_b", "boxe_c"], "lean": -1.0, "blade": 8.0, "lead": Vector3(0.22, -0.12, 0.0), "rear": Vector3(0.04, -0.02, 0.0), "speed": 1.0},
	"weili-zhang": {"idle": ["boxe_c", "solto_b"], "lean": 2.0, "blade": 4.0, "lead": Vector3(0.12, -0.12, 0.0), "rear": Vector3(0.0, 0.0, 0.0), "speed": 1.25},
	"rose-namajunas": {"idle": ["solto_a", "solto_b"], "lean": 0.0, "blade": 10.0, "lead": Vector3(0.20, -0.34, 0.0), "rear": Vector3(0.05, -0.16, 0.0), "speed": 1.25},
	"carlos-prates": {"idle": ["firme_a", "firme_b"], "lean": -6.0, "blade": -2.0, "lead": Vector3(0.32, -0.30, 0.04), "rear": Vector3(0.10, -0.14, 0.04), "speed": 0.8},
	"diego-lopes": {"idle": ["boxe_b", "solto_b"], "lean": 1.0, "blade": -2.0, "lead": Vector3(0.14, -0.10, 0.02), "rear": Vector3(0.04, -0.02, 0.02), "speed": 1.05},
	"jiri-prochazka": {"idle": ["solto_a", "baixo_a"], "lean": 1.0, "blade": 6.0, "lead": Vector3(0.34, -0.92, 0.12), "rear": Vector3(0.22, -0.80, 0.14), "speed": 1.12},
	"magomed-ankalaev": {"idle": ["firme_a", "boxe_b"], "lean": 0.0, "blade": 4.0, "lead": Vector3(0.24, -0.06, 0.0), "rear": Vector3(0.02, 0.02, 0.0), "speed": 0.84},
	"alexandre-pantoja": {"idle": ["boxe_b", "solto_b"], "lean": 3.0, "blade": -4.0, "lead": Vector3(0.12, -0.10, 0.02), "rear": Vector3(0.04, -0.04, 0.02), "speed": 1.12},
	"paddy-pimblett": {"idle": ["firme_b", "solto_b"], "lean": -3.0, "blade": 4.0, "lead": Vector3(0.28, -0.30, 0.04), "rear": Vector3(0.10, -0.10, 0.06), "speed": 1.05},
}

static var _raw := PackedByteArray()
static var _from := 0
static var _wide := 73
static var _scale := 1.0 / 8192.0
static var _clips := {}

## Estado de cada lutador: última pose, resto da troca de trecho e peso.
var _out: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
var _rest: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
var _key := ["", ""]
var _w := [0.0, 0.0]
var _clock := [0.0, 0.0]


static func ready() -> bool:
	if not _clips.is_empty():
		return true
	if not FileAccess.file_exists(PATH):
		return false
	var data := FileAccess.get_file_as_bytes(PATH).decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
	if data.size() < 8 or data.slice(0, 4).get_string_from_ascii() != "NLM1":
		return false
	var size := data.decode_u32(4)
	var info: Dictionary = JSON.parse_string(data.slice(8, 8 + size).get_string_from_utf8())
	_from = 8 + size
	_from += (4 - _from % 4) % 4
	_wide = int(info.campos)
	_scale = 1.0 / float(info.escala)
	_raw = data
	_clips = info.clipes
	return true


static func clip(name: String, pick := 0) -> Dictionary:
	if not ready() or not _clips.has(name):
		return {}
	var list: Array = _clips[name]
	return list[posmod(pick, list.size())]


## Lê `count` campos no quadro `t` (com fração). O ciclo dá a volta; o golpe para na ponta.
static func read(c: Dictionary, t: float, loop: bool, count := UPPER) -> PackedVector3Array:
	var n := int(c.n)
	var a := 0
	var b := 0
	var k := 0.0
	if loop:
		t = fposmod(t, float(n))
		a = mini(int(t), n - 1)
		b = (a + 1) % n
		k = t - a
	else:
		t = clampf(t, 0.0, float(n - 1))
		a = int(t)
		b = mini(a + 1, n - 1)
		k = t - a
	var pa := _from + (int(c.at) + a) * _wide * 2
	var pb := _from + (int(c.at) + b) * _wide * 2
	var out := PackedVector3Array()
	out.resize(count)
	for i in count:
		var o: int = AT[i] * 2
		var va := Vector3(_raw.decode_s16(pa + o), _raw.decode_s16(pa + o + 2), _raw.decode_s16(pa + o + 4))
		var vb := Vector3(_raw.decode_s16(pb + o), _raw.decode_s16(pb + o + 2), _raw.decode_s16(pb + o + 4))
		out[i] = va.lerp(vb, k) * _scale
	return out


static func advance(c: Dictionary, t: float) -> float:
	var n := int(c.n)
	var a := mini(int(fposmod(t, float(n))), n - 1)
	return float(_raw.decode_s16(_from + (int(c.at) + a) * _wide * 2 + (_wide - 1) * 2)) * _scale


static func mix(a: PackedVector3Array, b: PackedVector3Array, w: float) -> PackedVector3Array:
	if w <= 0.0005:
		return a
	if w >= 0.9995:
		return b
	var out := PackedVector3Array()
	out.resize(a.size())
	out[0] = a[0].lerp(b[0], w)
	for i in range(1, a.size()):
		out[i] = _toward(a[i], b[i], w)
	return out


static func _toward(a: Vector3, b: Vector3, w: float) -> Vector3:
	var v := a.lerp(b, w)
	var l := v.length()
	return v / l if l > 0.05 else b


## Trecho gravado de cada golpe da luta. Vazio: o golpe continua só com o desenho próprio.
static func strike_of(k: String, code: String, zone: String) -> String:
	if not code.ends_with("a"):
		return ""
	var body := zone == "body" or k.contains("corpo") or k.contains("costela") or k.contains("plexo") or k.contains("figado") or k.contains("cintura")
	if k == "backfist" or k == "soco_giratorio" or k.begins_with("palmada"):
		return ""
	var front := code.begins_with("L")
	if k.begins_with("uppercut") or k == "jab_ascendente":
		if body and front:
			return "gancho_corpo"
		return "uppercut" if front else "uppercut_tras"
	if k.begins_with("gancho") or k.begins_with("cruzado") or k == "soco_cintura":
		if body:
			return "gancho_corpo" if front else "gancho_corpo_tras"
		return "gancho" if front else "gancho_tras"
	if k.begins_with("overhand"):
		return "gancho" if front else "overhand"
	if front:
		if body:
			return "jab_corpo"
		return "jab_longo" if k in ["jab_passo", "jab_encontro", "jab_angulo", "direto_troca"] else "jab"
	return "direto_corpo" if body else "direto"


func clear() -> void:
	for i in 2:
		_out[i] = PackedVector3Array()
		_rest[i] = PackedVector3Array()
		_key[i] = ""
		_w[i] = 0.0


## Pose gravada deste instante, já misturada (ciclo de guarda, golpe e troca de trecho), no eixo do
## atleta. `w` é quanto ela manda no corpo; `strike` quanto o golpe gravado manda nela.
func sample(i: int, r: Rig2D, j: Dictionary, cue: Dictionary, delta: float) -> Dictionary:
	if not ready():
		return {}
	var depth := (float(j.gy) - float(j.hip.y)) / float(j.U)
	var goal := smoothstep(1.55, 2.75, depth) * (1.0 - smoothstep(0.04, 0.35, float(r.pose.get("fall_mix", 0.0))))
	var kind := String(cue.get("type", ""))
	if cue.is_empty() or r.ko or cue.get("pos", "") != "solto" or kind not in ["", "golpe", "move", "estudo", "finta", "pausa"] or not r.plant:
		goal = 0.0
	var mine := int(cue.get("side", -1)) == i
	var p := clampf(float(cue.get("p", 0.0)), 0.0, 1.0)
	var at := clampf(float(cue.get("at", 0.4)), 0.05, 0.95)
	var name := ""
	if kind == "golpe" and mine:
		name = strike_of(String(cue.k), String(cue.code), String(cue.zone))
		if name == "":
			# Chute, joelho e cotovelo: o corpo inteiro é da coreografia do golpe.
			goal *= 1.0 - 0.82 * smoothstep(0.0, at * 0.5, p) * (1.0 - smoothstep(0.72, 1.0, p))
	var now := float((cue.rhythm as Vector2)[i]) if cue.has("rhythm") else 0.0
	var dt := delta
	if cue.has("rhythm"):
		dt = clampf(absf(now - float(_clock[i])) / maxf(0.4, float(r.manner.tempo)), 0.0, delta)
	_clock[i] = now
	_w[i] = goal if absf(goal - float(_w[i])) > 0.98 and _out[i].is_empty() else lerpf(float(_w[i]), goal, 1.0 - exp(-maxf(dt, delta * 0.2) * (9.0 if goal < float(_w[i]) else 5.0)))
	if float(_w[i]) < 0.004:
		_out[i] = PackedVector3Array()
		return {}
	var style: Dictionary = r.capture_style
	if style.is_empty():
		style = OWN.get(String(r.face.get("real_key", "")), STYLES.get(r.family(), STYLES.mma))
	var beat := now * 60.0 * float(style.speed)
	var idle: Array = style.idle
	var seed := float(r.manner.phase)
	var first := clip(String(idle[0]))
	var pose := read(first, beat + seed * 37.0, true)
	if idle.size() > 1:
		# A guarda alterna entre duas gravações, sem ciclo que o olho decore.
		var slow := now * 0.17 + seed
		var turn := smoothstep(0.42, 0.58, 0.5 + 0.32 * sin(slow * 2.1) + 0.24 * sin(slow * 3.7 + 1.3))
		if turn > 0.001:
			pose = mix(pose, read(clip(String(idle[1])), beat + seed * 53.0, true), turn)
	var strike := 0.0
	var key := "guarda"
	if name != "":
		var seconds := clampf(float(cue.get("seconds", 0.42)), 0.2, 1.2)
		var c := clip(name, hash([String(cue.k), roundi(seconds * 1000.0), i]))
		strike = smoothstep(0.0, at * 0.62, p) * (1.0 - smoothstep(lerpf(at, 1.0, 0.42), 1.0, p))
		pose = mix(pose, read(c, float(c.hit) + (p - at) * seconds * 60.0, false), strike)
		key = "%s%d" % [cue.k, i]
	# Quando o lance muda de repente, a diferença some aos poucos em vez de saltar.
	if key != _key[i] and not _out[i].is_empty():
		var rest := PackedVector3Array()
		rest.resize(UPPER)
		for v in UPPER:
			rest[v] = _out[i][v] - pose[v]
		_rest[i] = rest
	_key[i] = key
	if not _rest[i].is_empty():
		var rest := _rest[i]
		var fade := exp(-dt / 0.055)
		var size := 0.0
		for v in UPPER:
			rest[v] = rest[v] * fade
			size = maxf(size, rest[v].length_squared())
			var q: Vector3 = pose[v] + rest[v]
			pose[v] = q if v == 0 else q.normalized()
		_rest[i] = rest if size >= 0.00004 else PackedVector3Array()
	_out[i] = pose
	return {"w": float(_w[i]), "strike": strike, "arm": ("L" if String(cue.get("code", "")).begins_with("L") else "R") if name != "" else "",
		"low": name != "" and cue.zone != "head", "pose": pose, "style": style, "mean": _mean(String(idle[0]))}


static func _mean(name: String) -> Vector3:
	var m: Array = clip(name).mean
	return Vector3(m[0], m[1], m[2])


## Do eixo do atleta para o palco. `south`: canhoto, com o espelho da gravação.
static func world(v: Vector3, dir: float, south: bool) -> Vector3:
	return Vector3(dir * v.x, v.y, dir * (-v.z if south else v.z))


static func frame(f: Vector3, u: Vector3) -> Basis:
	var y := u.normalized()
	var x := (f - y * y.dot(f)).normalized()
	return Basis(x, y, x.cross(y))


## Aplica o tronco gravado nas juntas do desenho, antes das correções de contato. O que a luta pede
## fora da postura neutra (agachar, cambalear, dobrar com o golpe no corpo) continua por cima.
static func torso(r: Rig2D, j: Dictionary, cap: Dictionary) -> void:
	var u := float(j.U)
	var w := float(cap.w)
	var south := (r.lead() == "n") == (r.dir > 0.0)
	cap.south = south
	var pose: PackedVector3Array = cap.pose
	var style: Dictionary = cap.style
	var strike := float(cap.strike)
	var stance := r.stance()
	var extra := deg_to_rad(float(r.pose.get("torso", 0.0)) - float(stance.get("torso", 0.0))) * (1.0 - 0.8 * strike)
	extra += deg_to_rad(float(style.lean) + 5.0 * r.winded) * (1.0 - 0.6 * strike)
	extra = clampf(extra, -0.9, 1.2)
	var blade := deg_to_rad(float(style.blade)) * (1.0 - strike)
	# Inclinar para a frente é girar em torno da direita do atleta.
	var bow := Basis(Vector3(0, 0, -1), extra) * Basis(Vector3.UP, -blade)
	var legs := (r.thigh_length + r.shin_length) * u
	var shift: Vector3 = (pose[HIP] - (cap.mean as Vector3)) * legs * 0.8 * w
	shift.y = clampf(shift.y, -0.5 * u, 0.12 * u)
	var hip3 := world(shift, r.dir, south)
	var hip: Vector2 = j.hip + Vector2(hip3.x, -hip3.y)
	if strike > 0.0:
		# O desenho afunda o quadril para o braço chegar. O golpe gravado já traz a própria altura:
		# o joelho fica solto, sem virar afundo, até onde as pernas abertas permitem.
		var base := r.joints_for(stance)
		var tall := maxf((base.nl_an as Vector2).y, (base.fl_an as Vector2).y) - (0.42 * u if cap.low else 0.0)
		for foot: Vector2 in [j.nl_an, j.fl_an]:
			var apart := foot.x - hip.x
			tall = minf(tall, sqrt(maxf(0.01, legs * legs * 0.97 - apart * apart)))
		var floor_y := maxf((j.nl_an as Vector2).y, (j.fl_an as Vector2).y)
		hip.y = lerpf(hip.y, minf(hip.y, floor_y - tall - shift.y), strike * w * 0.85)
	# Parado na guarda o joelho só cede um pouco: quem luta agachado de verdade é o wrestler.
	var sunk := float(r.pose.get("crouch", 0.0)) - float(stance.get("crouch", 0.0))
	var ease := (1.0 - strike) * w * (1.0 - smoothstep(0.04, 0.30, sunk)) * (0.25 if r.family() in ["wrestler", "greco", "sumo"] else 0.72) * (1.0 - 0.35 * r.winded)
	if ease > 0.0:
		var goal := INF
		for foot: Vector2 in [j.nl_an, j.fl_an]:
			var apart := foot.x - hip.x
			goal = minf(goal, sqrt(maxf(0.01, legs * legs * 0.925 - apart * apart)) - ((j.gy as float) - foot.y))
		hip.y = lerpf(hip.y, minf(hip.y, float(j.gy) - goal), ease)
	var span := (j.neck as Vector2).distance_to(j.hip)
	var spine := world(bow * pose[NECK], r.dir, south)
	var neck := hip + Vector2(spine.x, -spine.y) * span
	var from := (j.neck as Vector2)
	neck = (from + hip - (j.hip as Vector2)).lerp(neck, w)
	var move := neck - from
	cap.hip_z = hip3.z
	cap.neck_z = hip3.z + spine.z * span * w
	var chest := frame(world(bow * pose[CHEST_F], r.dir, south), world(bow * pose[CHEST_U], r.dir, south))
	var half := Basis(Vector3(0, 0, -1), extra * 0.45) * Basis(Vector3.UP, -blade * 0.7)
	var pelvis := frame(world(half * pose[HIP_F], r.dir, south), world(half * pose[HIP_U], r.dir, south))
	cap.chest = chest
	cap.pelvis = pelvis
	# Pescoço do peito até a base do crânio, com o queixo guardado.
	var stem := ((bow * pose[CHEST_U]).lerp(pose[HEAD_U], 0.55) + Vector3(0.10, 0, 0)).normalized()
	var s3 := world(stem, r.dir, south)
	var reach := (j.head as Vector2).distance_to(from)
	var head := neck + Vector2(s3.x, -s3.y) * reach
	cap.head_z = float(cap.neck_z) + s3.z * reach * w
	j.head = (j.head as Vector2 + move).lerp(head, w * 0.85)
	j.waist += (hip - (j.hip as Vector2)).lerp(move, 0.47)
	j.hip = hip
	j.neck = neck
	j.sh += move
	for sd in ["na", "fa"]:
		j[sd + "_sh"] += move
		j[sd + "_el"] += move
		j[sd + "_wr"] += move


## Braço gravado, no comprimento deste atleta. `lead`: é a mão da frente.
static func arm(r: Rig2D, cap: Dictionary, lead: bool, shoulder: Vector3, u: float) -> Array:
	var pose: PackedVector3Array = cap.pose
	var south: bool = cap.south
	var style: Dictionary = cap.style
	var up := pose[L_UP if lead else R_UP]
	var fore := pose[L_FORE if lead else R_FORE]
	var a := r.upper_arm * r.reach_k * u
	var b := r.forearm * r.reach_k * u
	var upper := world(up, r.dir, south)
	var lower := world(fore, r.dir, south)
	var el := shoulder + upper * a
	var wr := el + lower * b
	var hitting: bool = cap.arm != "" and (cap.arm == "L") == lead
	var free := 1.0 - float(cap.strike) * (1.0 if hitting else 0.6)
	var off: Vector3 = style.lead if lead else style.rear
	off.y += deg_to_rad(float(r.manner.hands)) * 0.85 - 0.42 * r.winded * (0.6 if lead else 1.0) - 0.18 * r.guard_load
	off.z *= -1.0 if lead else 1.0
	if off.length_squared() * free > 0.0001:
		var goal := wr + world(off * u * free, r.dir, south)
		var line := goal - shoulder
		# Mão de guarda não estica até o fim nem passa da cabeça de quem está na frente.
		var span := minf((a + b) * lerpf(0.995, 0.80, free), maxf(1.15 * u, float(cap.get("gap", INF)) - 0.75 * u) if not hitting else INF)
		var dist := clampf(line.length(), absf(a - b) + 0.05 * u, span)
		var d := line.normalized()
		var k := (a * a - b * b + dist * dist) / (2.0 * dist)
		var pole := (el - shoulder) - d * d.dot(el - shoulder)
		if pole.length_squared() < 0.0001:
			pole = Vector3.DOWN - d * d.dot(Vector3.DOWN)
		el = shoulder + d * k + pole.normalized() * sqrt(maxf(0.0, a * a - k * k))
		wr = shoulder + d * dist
	return [el, wr]
