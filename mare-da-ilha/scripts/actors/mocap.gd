class_name MocapClips
extends RefCounted
## Animações de captura de movimento (Universal Animation Library do Quaternius, CC0) aplicadas ao
## nosso esqueleto de 60 ossos. Os dados vêm de tools/content/gerar_mocap.py: por quadro, o giro de
## cada osso de origem no mundo em relação ao descanso dele, e a direção de descanso de cada osso.
## Cada personagem calcula uma vez o giro que leva a direção de origem para a direção do seu osso
## (serve para qualquer altura e proporção) e daí cada quadro vira o giro local do nosso osso.

const Bn = preload("res://scripts/actors/body/bones.gd")
const DIR := "res://assets/animacoes/"

static var _ok := -1
static var _meta: Dictionary = {}
static var _q: PackedFloat32Array      # 4 por osso por quadro
static var _root: PackedVector3Array   # 1 por quadro
static var _bones: PackedInt32Array
static var _src_dir: PackedVector3Array
static var _frame0: Dictionary = {}    # clipe -> índice do primeiro quadro

var _inv_c: Array = []                 # por osso mapeado: C^-1
var _hip_scale := 1.0


static func available() -> bool:
	if _ok < 0:
		_ok = 1 if _load() else 0
	return _ok == 1


static func _load() -> bool:
	if not FileAccess.file_exists(DIR + "ual.json") or not FileAccess.file_exists(DIR + "ual.bin"):
		return false
	_meta = JSON.parse_string(FileAccess.get_file_as_string(DIR + "ual.json"))
	if _meta == null or _meta.is_empty():
		return false
	var raw := FileAccess.get_file_as_bytes(DIR + "ual.bin")
	_bones = PackedInt32Array(_meta["ossos"])
	for d: Array in _meta["direcoes"]:
		_src_dir.append(Vector3(d[0], d[1], d[2]).normalized())
	var nb := _bones.size()
	var bpf := int(_meta["bytes_por_quadro"])
	var total := raw.size() / bpf
	_q.resize(total * nb * 4)
	_root.resize(total)
	var k := 0
	for f in total:
		var off := f * bpf
		for b in nb:
			for c in 4:
				_q[k] = float(raw.decode_s16(off + (b * 4 + c) * 2)) / 32767.0
				k += 1
		var ro := off + nb * 8
		_root[f] = Vector3(raw.decode_float(ro), raw.decode_float(ro + 4), raw.decode_float(ro + 8))
	for name: String in _meta["clipes"]:
		var c: Dictionary = _meta["clipes"][name]
		_frame0[name] = int(c["inicio"]) / bpf
	return true


static func has(clip: String) -> bool:
	return available() and (_meta["clipes"] as Dictionary).has(clip)


static func length(clip: String) -> float:
	return float(_meta["clipes"][clip]["duracao"]) if has(clip) else 1.0


## Distância (m) que o clipe de andar cobre num ciclo, na escala do corpo de origem.
static func cycle(clip: String) -> float:
	return float((_meta["clipes"][clip] as Dictionary).get("ciclo", 1.3)) if has(clip) else 1.3


## Prepara o encaixe no esqueleto deste personagem (direções de descanso dos nossos ossos).
func setup(sk: Skeleton3D, hip_h: float) -> void:
	_inv_c.clear()
	if not available():
		return
	_hip_scale = hip_h / maxf(float(_meta.get("quadril_origem", 0.9)), 0.1)
	for i in _bones.size():
		var b := _bones[i]
		var d := _our_dir(sk, b)
		var c := Quaternion(_src_dir[i], d) if _src_dir[i].dot(d) > -0.999 else Quaternion(Vector3.UP, PI)
		_inv_c.append(c.inverse())


static func _gpos(sk: Skeleton3D, b: int) -> Vector3:
	return sk.get_bone_global_rest(b).origin


static func _our_dir(sk: Skeleton3D, b: int) -> Vector3:
	var to := -1
	match b:
		Bn.RAIZ: to = Bn.COLUNA
		Bn.COLUNA: to = Bn.PEITO
		Bn.PEITO: to = Bn.PESCOCO
		Bn.PESCOCO: to = Bn.CABECA
		Bn.CABECA: return Vector3.UP
		Bn.OMBRO_E, Bn.BRACO_E, Bn.ANTEBRACO_E, Bn.OMBRO_D, Bn.BRACO_D, Bn.ANTEBRACO_D: to = b + 1
		Bn.MAO_E: to = Bn.finger(1, 2, 0)
		Bn.MAO_D: to = Bn.finger(-1, 2, 0)
		Bn.COXA_E, Bn.CANELA_E, Bn.COXA_D, Bn.CANELA_D: to = b + 1
		Bn.PE_E: to = Bn.DEDOS_PE_E
		Bn.PE_D: to = Bn.DEDOS_PE_D
		Bn.DEDOS_PE_E, Bn.DEDOS_PE_D: return Vector3(0, -0.15, 1).normalized()
	if to < 0 and b >= Bn.DEDOS_E:
		var seg := (b - (Bn.DEDOS_E if b < Bn.DEDOS_D else Bn.DEDOS_D)) % 3
		if seg < 2:
			to = b + 1
		else:
			var d2 := _gpos(sk, b) - _gpos(sk, b - 1)
			return d2.normalized() if d2.length() > 1e-5 else Vector3.DOWN
	if to < 0 or to >= sk.get_bone_count():
		return Vector3.UP
	var d := _gpos(sk, to) - _gpos(sk, b)
	return d.normalized() if d.length() > 1e-5 else Vector3.UP


## Escreve em r (giros locais por osso) o quadro do clipe no tempo tt e devolve o deslocamento do
## quadril (já na escala do personagem). w < 1 mistura com o que já está em r. only: se não vazio,
## só esses ossos.
func sample(clip: String, tt: float, r: Array, w := 1.0, only: Array = []) -> Vector3:
	if _inv_c.is_empty() or not has(clip):
		return Vector3.ZERO
	var c: Dictionary = _meta["clipes"][clip]
	var n := int(c["quadros"])
	var fps := float(_meta["fps"])
	var ft := tt * fps
	var f0: int
	var f1: int
	var u: float
	if bool(c["laco"]):
		ft = fposmod(ft, float(n))
		f0 = int(ft)
		f1 = (f0 + 1) % n
		u = ft - f0
	else:
		ft = clampf(ft, 0.0, float(n - 1))
		f0 = int(ft)
		f1 = mini(f0 + 1, n - 1)
		u = ft - f0
	var base: int = _frame0[clip]
	var nb := _bones.size()
	var glob := {}
	for i in nb:
		var b := _bones[i]
		var k0 := ((base + f0) * nb + i) * 4
		var k1 := ((base + f1) * nb + i) * 4
		var q0 := Quaternion(_q[k0], _q[k0 + 1], _q[k0 + 2], _q[k0 + 3])
		var q1 := Quaternion(_q[k1], _q[k1 + 1], _q[k1 + 2], _q[k1 + 3])
		glob[b] = (q0.slerp(q1, u) * (_inv_c[i] as Quaternion)).normalized()
	for b: int in glob:
		if not only.is_empty() and not b in only:
			continue
		var p: int = Bn.PARENTS[b]
		var local: Quaternion = glob[b]
		if p >= 0:
			local = _global_of(p, glob, r).inverse() * local
		r[b] = (r[b] as Quaternion).slerp(local.normalized(), w) if w < 0.999 else local.normalized()
	var rt := _root[base + f0].lerp(_root[base + f1], u)
	return rt * _hip_scale


## Giro no mundo do osso p: do clipe se ele está no clipe, senão o do pai composto com o local atual.
func _global_of(p: int, glob: Dictionary, r: Array) -> Quaternion:
	if glob.has(p):
		return glob[p]
	var pp: int = Bn.PARENTS[p]
	var lq: Quaternion = r[p]
	return lq if pp < 0 else _global_of(pp, glob, r) * lq
