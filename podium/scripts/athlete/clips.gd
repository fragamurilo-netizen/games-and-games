class_name Clips
extends RefCounted
## Banco de movimentos capturados (assets/animacoes/clipes.*, gerado por tools/content/gerar_clipes.py).
## Cada quadro: giro local de 21 ossos e posição do quadril em alturas de quadril.

const BPF := 21 * 8 + 12
## Acerto da passada medido com tools/slide_test.gd: com estes fatores o pé de apoio fica parado no chão.
const CAL := {"corrida": 0.91, "corrida_leve": 0.94, "andar": 1.04}

static var meta: Dictionary = {}
static var bones: PackedInt32Array
static var _q: Array[Quaternion] = []
static var _pos := PackedVector3Array()


static func load_all() -> void:
	if not meta.is_empty():
		return
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/animacoes/clipes.json"))
	bones = PackedInt32Array(d["ossos"])
	var raw := FileAccess.get_file_as_bytes("res://assets/animacoes/clipes.bin")
	var n := raw.size() / BPF
	_q.resize(n * 21)
	_pos.resize(n)
	for f in n:
		var o := f * BPF
		for b in 21:
			_q[f * 21 + b] = Quaternion(raw.decode_s16(o + b * 8) / 32767.0, raw.decode_s16(o + b * 8 + 2) / 32767.0,
				raw.decode_s16(o + b * 8 + 4) / 32767.0, raw.decode_s16(o + b * 8 + 6) / 32767.0).normalized()
		_pos[f] = Vector3(raw.decode_float(o + 168), raw.decode_float(o + 172), raw.decode_float(o + 176))
	meta = d["clipes"]


static func has(c: String) -> bool:
	return meta.has(c)


static func length(c: String) -> float:
	return float(meta[c]["duracao"])


## Quanto o corpo avança num ciclo, em alturas de quadril (corridas e caminhadas).
static func stride(c: String) -> float:
	# os ciclos gravados no lugar trazem "avanco" zero e a passada medida pelos pés em "passada"
	var m: Dictionary = meta[c]
	var adv := float(m.get("avanco", 0.0))
	return (adv if adv > 0.05 else float(m.get("passada", 0.0))) * float(CAL.get(c, 1.0))


## Instante (s) de maior velocidade de uma extremidade: mao_e, mao_d, pe_e, pe_d.
static func peak(c: String, limb: String) -> float:
	return float((meta[c].get("pico", {}) as Dictionary).get(limb, length(c) * 0.5))


## Escreve o quadro do tempo t em p (Pose). mirror troca esquerda e direita.
static func sample(c: String, t: float, p: Pose, mirror := false) -> void:
	var m: Dictionary = meta[c]
	var n := int(m["quadros"])
	var base := int(m["inicio"])
	var f := t * 60.0
	var f0: int
	var f1: int
	if bool(m["laco"]):
		f = fposmod(f, float(n))
		f0 = mini(int(f), n - 1)
		f1 = (f0 + 1) % n
	else:
		f = clampf(f, 0.0, n - 1.0)
		f0 = int(f)
		f1 = mini(f0 + 1, n - 1)
	var u := f - floorf(f)
	var a := (base + f0) * 21
	var b := (base + f1) * 21
	if not mirror:
		for k in 21:
			p.q[bones[k]] = _q[a + k].slerp(_q[b + k], u)
		p.hip = _pos[base + f0].lerp(_pos[base + f1], u)
	else:
		for k in 21:
			var q := _q[a + k].slerp(_q[b + k], u)
			p.q[Pose.MIRROR[bones[k]]] = Quaternion(q.x, -q.y, -q.z, q.w)
		var h := _pos[base + f0].lerp(_pos[base + f1], u)
		p.hip = Vector3(-h.x, h.y, h.z)
