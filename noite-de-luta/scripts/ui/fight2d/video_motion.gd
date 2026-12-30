extends RefCounted
## Biblioteca local de movimento. CPM1 guarda somente doze direções unitárias por amostra.
## A luta determina o instante do contato e continua dona do apoio, da distância e do dano.

const NAMES := {"jab":"Jab", "direto":"Direto", "gancho":"Gancho da frente", "gancho_tras":"Gancho de trás",
	"uppercut":"Uppercut da frente", "uppercut_tras":"Uppercut de trás", "frontal":"Chute frontal",
	"circular":"Chute circular", "lateral":"Chute lateral"}
const MAX_BYTES := 98304
const DIR := "user://capturas/"
const MIRROR := [0, 1, 4, 5, 2, 3, 9, 10, 11, 6, 7, 8]
const FRONT := ["jab", "gancho", "uppercut"]
const KICKS := ["frontal", "circular", "lateral"]

static var _loaded := false
static var _clips := {}
static var _enabled := true
static var _folder := DIR


static func _number(v: Variant) -> bool:
	return typeof(v) in [TYPE_FLOAT, TYPE_INT] and is_finite(float(v))


static func valid(d: Variant) -> bool:
	if not d is Dictionary or d.size() != 7 or not d.get("format") is String or d.format != "CPM1":
		return false
	if not d.get("technique") is String or not NAMES.has(d.technique) or not d.get("side") is String or not d.side in ["L", "R"]:
		return false
	for key: String in ["duration", "contact", "measured"]:
		if not _number(d.get(key)):
			return false
	var sec := float(d.duration)
	if sec < 0.3 or sec > 3.0 or minf(d.contact, 1.0 - d.contact) * sec < 0.0599:
		return false
	if not d.get("frames") is Array:
		return false
	var n: int = d.frames.size()
	if n < 10 or n > 91 or absf(sec * 30.0 + 1.0 - n) > 0.502 or d.measured < n * 0.8 or d.measured > n or floorf(d.measured) != d.measured:
		return false
	for row: Variant in d.frames:
		if not row is Array or row.size() != 36:
			return false
		for x: Variant in row:
			if not _number(x) or absf(x) > 1.001:
				return false
		for j in range(0, 36, 3):
			if absf(Vector3(row[j], row[j+1], row[j+2]).length_squared() - 1.0) > 0.005:
				return false
		if row[1] < 0.265:
			return false
	return true


static func read(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() > MAX_BYTES:
		return {}
	var json := JSON.new()
	if json.parse(f.get_as_text()) != OK or not valid(json.data):
		return {}
	return json.data


static func _decode(d: Dictionary) -> Dictionary:
	# Na biblioteca a mão da frente é a esquerda e a perna que chuta é a direita.
	var flip: bool = (d.side == "L") != (d.technique in FRONT)
	var poses: Array[PackedVector3Array] = []
	for row: Array in d.frames:
		var pose := PackedVector3Array()
		for i in 12:
			var j: int = 3 * (MIRROR[i] if flip else i)
			var v := Vector3(row[j], row[j + 1], row[j + 2]).normalized()
			if flip:
				v.z = -v.z
				if i == 1:
					v = -v
			pose.append(v)
		poses.append(pose)
	return {"poses":poses, "contact":d.contact, "duration":d.duration, "measured":int(d.measured)}


static func library() -> Dictionary:
	if not _loaded:
		_loaded = true
		_clips = {}
		_enabled = not FileAccess.file_exists(_folder + "pausa")
		for key: String in NAMES:
			var path := _folder + key + ".cpm.json"
			if FileAccess.file_exists(path):
				var d := read(path)
				if not d.is_empty() and d.technique == key:
					_clips[key] = _decode(d)
	return _clips


static func enabled() -> bool:
	library()
	return _enabled


static func toggle(on: bool) -> bool:
	if enabled() == on:
		return true
	var path := _folder + "pausa"
	if on:
		if DirAccess.remove_absolute(path) != OK:
			return false
	else:
		var flag := FileAccess.open(path, FileAccess.WRITE)
		if flag == null:
			return false
		flag.close()
	_enabled = on
	return true


static func install(d: Dictionary) -> bool:
	if not valid(d) or DirAccess.make_dir_recursive_absolute(_folder) != OK:
		return false
	library()
	var path := _folder + String(d.technique) + ".cpm.json"
	var temp := path + ".novo"
	var f := FileAccess.open(temp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(d))
	f.close()
	var verified := read(temp)
	if verified.is_empty() or DirAccess.rename_absolute(temp, path) != OK:
		DirAccess.remove_absolute(temp)
		return false
	_clips[d.technique] = _decode(verified)
	return true


static func remove(key: String) -> bool:
	if not library().has(key) or DirAccess.remove_absolute(_folder + key + ".cpm.json") != OK:
		return false
	_clips.erase(key)
	return true


## Remapeia as duas metades separadamente. O contato marcado coincide com o do motor
## mesmo se o lutador estiver cansado ou se o vídeo tiver sido gravado em câmera lenta.
static func sample(key: String, p: float, at: float) -> PackedVector3Array:
	if not _enabled or not _clips.has(key):
		return PackedVector3Array()
	var clip: Dictionary = _clips[key]
	var poses: Array = clip.poses
	var hit := float(clip.contact)
	var t := remap(p, 0.0, at, 0.0, hit) if p <= at else remap(p, at, 1.0, hit, 1.0)
	var u := clampf(t, 0.0, 1.0) * (poses.size() - 1)
	var i := mini(floori(u), poses.size() - 2)
	var a: PackedVector3Array = poses[i]
	var b: PackedVector3Array = poses[i + 1]
	var out := PackedVector3Array()
	for j in 12:
		var v := a[j].lerp(b[j], u - i)
		out.append(v.normalized() if v.length_squared() > 0.01 else a[j])
	return out


## A trajetória do vídeo pesa mais na armação e no recolhimento. A cinemática
## do contato e os apoios preservam o alvo e o tamanho dos segmentos do atleta.
static func _amount(p: float, at: float) -> float:
	var t := p / at if p < at else (1.0 - p) / (1.0 - at)
	return 0.55 * smoothstep(0.0, 0.36, t) * (1.0 - smoothstep(0.72, 1.0, t))


static func spatial(pose: PackedVector3Array, key: String, p: float, at: float) -> PackedVector3Array:
	var w := _amount(p, at)
	if w <= 0.0 or not _clips.has(key):
		return pose
	var v := sample(key, p, at)
	if v.is_empty():
		return pose
	# Índices da captura interna (CaptureLayer). Mantém bacia, cabeça e perna de apoio.
	var forward := v[0].cross(v[1]).normalized()
	if forward.x > 0.1:
		pose[3] = pose[3].lerp(forward, w * 0.6).normalized()
	for i: int in [4, 7]:
		pose[i] = pose[i].lerp(v[0], w * 0.7).normalized()
	for i in range(2, 9 if key in KICKS else 6):
		var weight := w if (i >= 6 or (i < 4) != (key in FRONT)) else w * 0.45
		var old := pose[i + 6]
		pose[i + 6] = (old + (v[i] - old).limit_length(1.08) * weight).normalized()
	return pose


static func planar(pose: Dictionary, key: String, side: String, p: float, at: float) -> void:
	var w := _amount(p, at)
	if w <= 0.0 or not _clips.has(key):
		return
	var v := sample(key, p, at)
	if v.is_empty():
		return
	var leg := key in KICKS
	var i := 6 if leg else (4 if key in FRONT else 2)
	var a := side + ("l_h" if leg else "a_s")
	var b := side + ("l_k" if leg else "a_e")
	_adjust(pose, a, rad_to_deg(atan2(v[i].x, -v[i].y)), w, 26.0)
	_adjust(pose, b, rad_to_deg(v[i].angle_to(v[i + 1])), w, 34.0)
	_adjust(pose, "torso", rad_to_deg(atan2(v[0].x, v[0].y)), w, 10.0)


static func _adjust(pose: Dictionary, k: String, angle: float, w: float, limit: float) -> void:
	if pose.has(k):
		var start := float(pose[k])
		pose[k] = start + clampf(wrapf(angle - start, -180.0, 180.0), -limit, limit) * w
