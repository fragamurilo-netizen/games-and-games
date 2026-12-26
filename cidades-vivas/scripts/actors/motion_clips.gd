class_name MotionClips
extends RefCounted
## Movimentos gravados (assets/animation/movimentos.tres), já nos 19 ossos do corpo do jogo. São
## clipes CC0 do Mesh2Motion convertidos por tools/content/movimentos.mjs; a lista e quem usa cada
## um ficam em data/movimentos.json. Ler um quadro custa menos que calcular a pose: os quatérnios
## ficam prontos na memória, uma vez só para todo mundo.

const Bn = preload("res://scripts/actors/body/bones.gd")
const BAKED := 24.0           # quadros por segundo no arquivo
## Na memória cada quadro vira três: quem está longe usa o mais próximo, sem interpolar.
const STEP := 3
const FPS := BAKED * STEP
const STRIDE := 82            # int16 por quadro: 19 quatérnios, quadril (3), sola, mãos (2)
## Osso do outro lado, para espelhar.
const MIRROR := [0, 1, 2, 3, 4, 9, 10, 11, 12, 5, 6, 7, 8, 16, 17, 18, 13, 14, 15]

static var spec: Dictionary = {}
static var _data: Resource
static var _cache: Dictionary = {}


class Clip:
	extends RefCounted
	var frames := 0
	var length := 0.0
	var loop := true
	var q: Array[Quaternion] = []         # 19 por quadro
	var root := PackedVector3Array()      # quadril, em comprimentos de perna
	var sole := PackedFloat32Array()      # sola mais baixa, em comprimentos de perna
	var grip := PackedVector2Array()      # mão esquerda e direita: 0 aberta, 1 punho

	var mean: Array[Quaternion] = []      # pose média (só nos passos)

	## Média do ciclo: para onde o corpo tende quando o passo quase para.
	func rest() -> Array[Quaternion]:
		if mean.is_empty():
			for b in Bn.MAIN:
				var s := Vector4.ZERO
				for f in frames:
					var v := q[f * Bn.MAIN + b]
					var k := Vector4(v.x, v.y, v.z, v.w)
					s += k if k.dot(s) >= 0.0 else -k
				s = s.normalized()
				mean.append(Quaternion(s.x, s.y, s.z, s.w))
		return mean

	## Quadro (fracionário) do instante `time`.
	func at(time: float) -> float:
		var f := time * FPS
		return fposmod(f, float(frames)) if loop else clampf(f, 0.0, float(frames - 1))


static func _load() -> void:
	if _data == null:
		_data = load("res://assets/animation/movimentos.tres")
		spec = JSON.parse_string(FileAccess.get_file_as_string("res://data/movimentos.json"))


## Regras das poses e das ações (data/movimentos.json).
static func rules(section: String) -> Dictionary:
	_load()
	return spec.get(section, {})


static func clip(name: String, mirrored := false) -> Clip:
	var key := name + "|m" if mirrored else name
	if _cache.has(key):
		return _cache[key]
	_load()
	var raw: PackedByteArray = _data.get_meta(name)
	var baked := raw.size() / (STRIDE * 2)
	var c := Clip.new()
	c.loop = bool((spec["clipes"][name] as Dictionary).get("laco", true))
	var n := baked * STEP if c.loop else (baked - 1) * STEP + 1
	c.frames = n
	c.length = (n if c.loop else n - 1) / FPS
	c.q.resize(n * Bn.MAIN)
	c.root.resize(n)
	c.sole.resize(n)
	c.grip.resize(n)
	var side := -1.0 if mirrored else 1.0
	for i in baked:
		var f := i * STEP
		var o := i * STRIDE * 2
		for b in Bn.MAIN:
			var q := Quaternion(raw.decode_s16(o), raw.decode_s16(o + 2), raw.decode_s16(o + 4), raw.decode_s16(o + 6)).normalized()
			if mirrored:
				c.q[f * Bn.MAIN + int(MIRROR[b])] = Quaternion(q.x, -q.y, -q.z, q.w)
			else:
				c.q[f * Bn.MAIN + b] = q
			o += 8
		c.root[f] = Vector3(raw.decode_s16(o) * side, raw.decode_s16(o + 2), raw.decode_s16(o + 4)) / 8192.0
		c.sole[f] = raw.decode_s16(o + 6) / 8192.0
		var g := Vector2(raw.decode_s16(o + 8), raw.decode_s16(o + 10)) / 32767.0
		c.grip[f] = Vector2(g.y, g.x) if mirrored else g
	for f in n:
		var k := float(f % STEP) / STEP
		if k == 0.0:
			continue
		var a := f - f % STEP
		var e := (a + STEP) % n
		for b in Bn.MAIN:
			c.q[f * Bn.MAIN + b] = c.q[a * Bn.MAIN + b].slerp(c.q[e * Bn.MAIN + b], k)
		c.root[f] = c.root[a].lerp(c.root[e], k)
		c.sole[f] = lerpf(c.sole[a], c.sole[e], k)
		c.grip[f] = c.grip[a].lerp(c.grip[e], k)
	_cache[key] = c
	return c


## Prepara todos os clipes de uma vez, no carregamento, para nenhum aparecer no meio do jogo.
static func warm() -> void:
	if not _cache.is_empty():
		return
	for section: String in ["poses", "passos", "acoes"]:
		for rule: Variant in rules(section).values():
			if rule is Array:
				for name: String in rule:
					clip(name)
				continue
			var d: Dictionary = rule
			if d.has("clipe"):
				clip(d["clipe"])
			for list: String in ["clipes", "criancas", "falando", "bravo", "parado"]:
				for name: String in d.get(list, []):
					if name != "":
						clip(name)
						if d.get("espelho", false):
							clip(name, true)
	clip("sentar")
	clip("levantar_assento")
