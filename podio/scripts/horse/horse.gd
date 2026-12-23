class_name Horse
extends Node3D
## Cavalo de esporte: malha de assets/cavalo/cavalo.bin (tools/content/gerar_cavalo.py), andamentos com a ordem
## real das patas, cascos presos ao chão por cinemática inversa, salto e cavaleiro montado.
## Frente +Z, esquerda +X. Use step(dt, velocidade) a cada quadro, depois seat(atleta).

const COATS := {
	"castanho": {"coat": "#4a2413", "belly": "#6a3a1f", "points": "#0c0908", "hair": "#0b0807"},
	"castanho escuro": {"coat": "#23130c", "belly": "#3a2114", "points": "#090706", "hair": "#070505"},
	"alazão": {"coat": "#6b2f12", "belly": "#8a4a22", "points": "#5a260e", "hair": "#6e3516"},
	"tordilho": {"coat": "#8d9095", "belly": "#d2d2ce", "points": "#4b4d52", "hair": "#b9b9b6", "dapple": 0.8},
	"tordilho claro": {"coat": "#cfcdc8", "belly": "#e6e3dc", "points": "#8a8784", "hair": "#dcd9d2", "dapple": 0.3},
	"preto": {"coat": "#100d0d", "belly": "#1a1412", "points": "#080707", "hair": "#060505"},
	"baio": {"coat": "#8f5f2c", "belly": "#b58a52", "points": "#120d0a", "hair": "#0e0a08"},
}
const NAMES := ["Trovador", "Quarto Crescente", "Relâmpago", "Dama da Noite", "Valente", "Corsário", "Aurora", "Centauro", "Sereno", "Vendaval", "Estrela Alta", "Bandoleiro",
	"Castelo", "Imperador", "Pérola", "Cometa", "Zéfiro", "Violino", "Mistral", "Açucena"]

## off: começo do apoio de cada pata [mão E, mão D, pé E, pé D] em fração da passada.
const GAITS := {
	"parado": {"off": [0.25, 0.75, 0.0, 0.5], "duty": 1.0, "len": 1.0, "lift": 0.0, "hlift": 0.0, "bob": 0.0, "pit": 0.0},
	"passo": {"off": [0.22, 0.72, 0.0, 0.5], "duty": 0.62, "len": 1.80, "lift": 0.13, "hlift": 0.09, "bob": 0.012, "pit": 0.6, "nod": 5.0},
	"trote": {"off": [0.0, 0.5, 0.5, 0.0], "duty": 0.40, "len": 2.70, "lift": 0.24, "hlift": 0.17, "bob": 0.045, "pit": 0.4, "nod": 0.8},
	"piaffe": {"off": [0.0, 0.5, 0.5, 0.0], "duty": 0.54, "len": 0.22, "lift": 0.36, "hlift": 0.20, "bob": 0.022, "pit": 0.3, "nod": 0.6},
	"passage": {"off": [0.0, 0.5, 0.5, 0.0], "duty": 0.44, "len": 1.45, "lift": 0.38, "hlift": 0.25, "bob": 0.055, "pit": 0.4, "nod": 0.8},
	"galope": {"off": [0.62, 0.36, 0.30, 0.0], "duty": 0.36, "len": 3.45, "lift": 0.30, "hlift": 0.22, "bob": 0.055, "pit": 5.0, "nod": 5.0},
	"corrida": {"off": [0.62, 0.46, 0.13, 0.0], "duty": 0.24, "len": 5.60, "lift": 0.38, "hlift": 0.30, "bob": 0.05, "pit": 4.0, "nod": 7.0},
}
const FR := 0                      # índices das cadeias
static var _data: Dictionary = {}
static var _sh: Array = []

var sk: Skeleton3D
var B: Dictionary = {}             # nome -> índice
var rest: PackedVector3Array = []
var par: PackedInt32Array = []
var gait := "parado"
var g: Dictionary = {}             # andamento misturado
var lead := 1.0                    # 1 mão esquerda, -1 mão direita
var phase := 0.0
var speed := 0.0
var bend := 0.0                    # curva: -1 direita .. 1 esquerda
var side := 0.0                    # passo lateral (m/s, + esquerda)
var collect := 0.0                 # 0 solto .. 1 reunido (pescoço arqueado)
var jump := -1.0                   # 0..1 durante o salto
var jump_pitch := 0.0              # graus, + sobe a frente
var refuse := 0.0                  # freada: garupa baixa, mãos à frente
var bow := 0.0                     # abaixa a cabeça (susto, cumprimento)
var rot: Array[Quaternion] = []
var root_off := Vector3.ZERO
var glob: Array[Transform3D] = []
var rider_style := "adestramento"
var reins: MeshInstance3D
var _im := ImmediateMesh.new()
var _tail := Vector2.ZERO
var _tail_v := Vector2.ZERO
var _last_v := 0.0
var _t := 0.0
var _ear := [0.0, 0.0]
var _ear_t := 1.0
var _hand := [Vector3.ZERO, Vector3.ZERO]
var _mats: Array = []
var step_hit: Callable             # chamado quando um casco pousa (índice)
var _down := [true, true, true, true]


static func load_data() -> Dictionary:
	if not _data.is_empty():
		return _data
	var f := FileAccess.open("res://assets/cavalo/cavalo.bin", FileAccess.READ)
	var n := f.get_32()
	var raw := f.get_buffer(f.get_length() - 4).decompress(n, FileAccess.COMPRESSION_DEFLATE)
	var s := StreamPeerBuffer.new()
	s.data_array = raw
	var bones: Array = []
	for i in s.get_u32():
		var nm := s.get_data(s.get_u8())[1].get_string_from_utf8() as String
		var p := s.get_8()
		bones.append([nm, p, Vector3(s.get_float(), s.get_float(), s.get_float())])
	var surfs: Dictionary = {}
	for i in s.get_u32():
		var nm := s.get_data(s.get_u8())[1].get_string_from_utf8() as String
		var nv := s.get_u32()
		var ni := s.get_u32()
		var arr: Array = []
		arr.resize(Mesh.ARRAY_MAX)
		var P := _v3(s.get_data(nv * 12)[1], nv)
		arr[Mesh.ARRAY_VERTEX] = P
		arr[Mesh.ARRAY_NORMAL] = _v3(s.get_data(nv * 12)[1], nv)
		var cb: PackedByteArray = s.get_data(nv * 4)[1]
		var C := PackedColorArray()
		C.resize(nv)
		var cu := PackedFloat32Array()
		cu.resize(nv * 3)
		for v in nv:
			C[v] = Color(cb[v * 4] / 255.0, cb[v * 4 + 1] / 255.0, cb[v * 4 + 2] / 255.0, cb[v * 4 + 3] / 255.0)
			cu[v * 3] = P[v].x
			cu[v * 3 + 1] = P[v].y
			cu[v * 3 + 2] = P[v].z
		arr[Mesh.ARRAY_COLOR] = C
		arr[Mesh.ARRAY_CUSTOM0] = cu
		arr[Mesh.ARRAY_BONES] = (s.get_data(nv * 16)[1] as PackedByteArray).to_int32_array()
		arr[Mesh.ARRAY_WEIGHTS] = (s.get_data(nv * 16)[1] as PackedByteArray).to_float32_array()
		arr[Mesh.ARRAY_INDEX] = (s.get_data(ni * 4)[1] as PackedByteArray).to_int32_array()
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		surfs[nm] = m
	_data = {"ossos": bones, "malhas": surfs}
	return _data


static func _v3(b: PackedByteArray, n: int) -> PackedVector3Array:
	var f := b.to_float32_array()
	var o := PackedVector3Array()
	o.resize(n)
	for i in n:
		o[i] = Vector3(f[i * 3], f[i * 3 + 1], f[i * 3 + 2])
	return o


## o: pelagem, manta, vivo, bota (cores), estilo ("salto", "adestramento", "cross"), sela (false = solto), marcas (semente)
static func create(o: Dictionary = {}) -> Horse:
	var h := Horse.new()
	h._build(o)
	return h


func _build(o: Dictionary) -> void:
	var d := load_data()
	sk = Skeleton3D.new()
	add_child(sk)
	var bones: Array = d["ossos"]
	for b: Array in bones:
		var i := sk.add_bone(b[0])
		B[b[0]] = i
		rest.append(b[2])
		par.append(b[1])
		if int(b[1]) >= 0:
			sk.set_bone_parent(i, b[1])
		sk.set_bone_rest(i, Transform3D(Basis.IDENTITY, (b[2] as Vector3) - (rest[b[1]] if int(b[1]) >= 0 else Vector3.ZERO)))
		rot.append(Quaternion.IDENTITY)
		glob.append(Transform3D(Basis.IDENTITY, b[2]))
	sk.reset_bone_poses()
	var c: Dictionary = COATS[o.get("pelagem", "castanho")]
	rider_style = str(o.get("estilo", "adestramento"))
	var skin := sk.create_skin_from_rest_transforms()
	var rng := RandomNumberGenerator.new()
	rng.seed = int(o.get("marcas", 1))
	var pelo := ShaderMaterial.new()
	pelo.shader = load("res://assets/shaders/horse.gdshader")
	for k: String in ["coat", "belly", "points"]:
		pelo.set_shader_parameter(k, Color(c[k]))
	pelo.set_shader_parameter("dapple", float(c.get("dapple", 0.0)))
	pelo.set_shader_parameter("blaze", 1.0 if rng.randf() < 0.6 else 0.0)
	pelo.set_shader_parameter("socks", 1.0 if rng.randf() < 0.45 else 0.0)
	for nm: String in d["malhas"]:
		if not bool(o.get("sela", true)) and nm in ["manta", "couro", "bota"]:
			continue
		if nm == "bota" and rider_style == "adestramento":
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = d["malhas"][nm]
		mi.skin = skin
		var m := pelo
		if nm != "pelo":
			m = ShaderMaterial.new()
			m.shader = load("res://assets/shaders/horse_tack.gdshader")
			m.set_shader_parameter("pad", o.get("manta", Color.WHITE))
			m.set_shader_parameter("trim", o.get("vivo", Color("#1c2850")))
			m.set_shader_parameter("leather", Color("#1a1210") if rider_style == "adestramento" else Color("#4a2816"))
			m.set_shader_parameter("boot", o.get("bota", Color("#26262c")))
			m.set_shader_parameter("hair", Color(c["hair"]))
			m.set_shader_parameter("kind", {"crina": 1, "cauda": 1, "olho": 2}.get(nm, 0))
		mi.material_override = m
		_mats.append(m)
		sk.add_child(mi)
		mi.skeleton = NodePath("..")
	if bool(o.get("sela", true)):
		reins = MeshInstance3D.new()
		reins.mesh = _im
		var rm := StandardMaterial3D.new()
		rm.albedo_color = Color("#1a1210") if rider_style == "adestramento" else Color("#3a2114")
		rm.roughness = 0.5
		rm.cull_mode = BaseMaterial3D.CULL_DISABLED
		reins.material_override = rm
		add_child(reins)
	g = (GAITS["parado"] as Dictionary).duplicate(true)
	phase = rng.randf()
	step(0.0, 0.0)


static func rx(deg: float) -> Quaternion:
	return Quaternion(Vector3(1, 0, 0), deg_to_rad(deg))


static func ry(deg: float) -> Quaternion:
	return Quaternion(Vector3(0, 1, 0), deg_to_rad(deg))


static func rz(deg: float) -> Quaternion:
	return Quaternion(Vector3(0, 0, 1), deg_to_rad(deg))


## Passada e frequência atuais (passadas por segundo).
func stride_hz() -> float:
	var L := stride_len()
	return clampf(absf(speed) / L, 0.0, 2.6) if gait != "piaffe" else 0.92


func stride_len() -> float:
	var L := float(g["len"])
	if gait == "galope":
		L = clampf(1.5 + absf(speed) * 0.33, 2.2, 4.4)
	elif gait == "corrida":
		L = clampf(1.8 + absf(speed) * 0.28, 3.6, 6.6)
	elif gait == "trote":
		L = clampf(1.0 + absf(speed) * 0.45, 1.6, 3.6)
	return L


func set_gait(n: String) -> void:
	gait = n


func step(dt: float, v: float) -> void:
	_t += dt
	speed = v
	var G: Dictionary = GAITS[gait]
	var w := 1.0 - exp(-dt * 6.0)
	for k: String in ["duty", "len", "lift", "hlift", "bob", "pit"]:
		g[k] = lerpf(float(g[k]), float(G[k]), w)
	g["nod"] = lerpf(float(g.get("nod", 0.0)), float(G.get("nod", 0.0)), w)
	var off: Array = G["off"]
	if lead < 0.0 and gait in ["galope", "corrida"]:
		off = [off[1], off[0], off[3], off[2]]
	for i in 4:
		var d := fposmod(float(off[i]) - float(g["off"][i]) + 0.5, 1.0) - 0.5
		g["off"][i] = float(g["off"][i]) + d * (1.0 - exp(-dt * 9.0))
	phase = fposmod(phase + stride_hz() * dt, 1.0)
	_pose(dt)
	_flush()


func _r(b: String, q: Quaternion) -> void:
	rot[B[b]] = q


func _global(b: int) -> void:
	var p := par[b]
	if p < 0:
		glob[b] = Transform3D(Basis(rot[b]), rest[b] + root_off)
	else:
		glob[b] = glob[p] * Transform3D(Basis(rot[b]), rest[b] - rest[p])


func _pose(dt: float) -> void:
	var ph := phase * TAU
	var gal := gait in ["galope", "corrida"]
	var amt := clampf(absf(speed) / 1.2, 0.0, 1.0) if gait != "piaffe" else 1.0
	var bob := 0.0
	var pit := 0.0
	var nod := 0.0
	if gal:
		# frente sobe quando os pés empurram e desce sobre a mão guia
		pit = -float(g["pit"]) * sin(ph + 0.35)
		bob = float(g["bob"]) * cos(ph - 5.3)
		nod = float(g["nod"]) * sin(ph + 0.9)
	else:
		bob = float(g["bob"]) * cos(ph * 2.0 - (4.9 if gait != "passo" else 1.2)) * amt
		pit = float(g["pit"]) * sin(ph * 2.0) * amt
		nod = float(g["nod"]) * sin(ph * 2.0 + 0.6) * amt
	var acc := 0.0 if dt <= 0.0 else clampf((speed - _last_v) / dt, -9, 9)
	_last_v = speed
	var breath := sin(_t * 1.7) * 0.4
	var lean := -bend * clampf(absf(speed) * 1.6, 0.0, 13.0)
	var jp := 0.0
	var ja := 0.0                      # quanto da pose é de salto
	if jump >= 0.0:
		ja = smoothstep(0.0, 0.10, jump) * (1.0 - smoothstep(0.90, 1.0, jump))
		jp = -jump_pitch
	root_off = Vector3(0, bob * (1.0 - ja) - 0.030 * smoothstep(3.0, 14.0, absf(speed)) - 0.02 * collect - 0.14 * refuse, 0)
	_r("raiz", ry(bend * 2.0) * rx(pit * (1.0 - ja) + jp - collect * 2.0 * amt - refuse * 9.0) * rz(lean))
	var flex := 0.0
	if gal:
		flex = (9.0 if gait == "corrida" else 5.0) * sin(ph - 1.0) * (1.0 - ja)
	var bas := sin(clampf(jump, 0, 1) * PI) * ja          # arco do lombo sobre o obstáculo
	_r("frente", rx(flex * 0.35 + bas * 8.0) * ry(bend * 5.0))
	_r("garupa", rx(-flex + collect * 5.0 * amt - bas * 8.0 - refuse * 12.0) * ry(-bend * 5.0 + side * 1.0))
	# pescoço e cabeça: solto ou reunido, contrabalança o corpo
	var n1 := (16.0 * smoothstep(4.0, 14.0, absf(speed)) - 11.0 * collect) + nod * 0.5 - (pit * (1.0 - ja)) * 0.55 + 14.0 * bas - 0.55 * jp - acc * 0.4 - 9.0 * refuse + bow * 38.0
	var n2 := (4.0 * smoothstep(4.0, 14.0, absf(speed)) + 17.0 * collect) + nod * 0.3 + 8.0 * bas + breath * 0.3 - 6.0 * refuse + bow * 12.0
	var hd := (-10.0 * smoothstep(3.0, 14.0, absf(speed)) + 17.0 * collect) - nod * 0.5 - 14.0 * bas - 6.0 * refuse - bow * 24.0
	var look := sin(_t * 0.43) * 5.0 * (1.0 - amt) * (1.0 - collect)
	_r("pescoco1", rx(n1) * ry(bend * 9.0 + look))
	_r("pescoco2", rx(n2) * ry(bend * 9.0 + look))
	_r("cabeca", rx(hd) * ry(bend * 6.0))
	# orelhas
	_ear_t -= dt
	if _ear_t < 0.0:
		_ear_t = 0.6 + fposmod(sin(_t * 91.7) * 43.0, 1.0) * 2.2
		_ear[int(_t * 7.0) % 2] = [0.0, -26.0, 12.0][int(_t * 13.0) % 3]
	for i in 2:
		var n: String = ["orelha_e", "orelha_d"][i]
		var want := rx(float(_ear[i]) * (1.0 - bas) + 14.0 * bas) * ry(float(_ear[i]) * (-1.0 if i == 0 else 1.0))
		_r(n, rot[B[n]].slerp(want, 1.0 - exp(-dt * 9.0)))
	# cauda: mola
	var goal := Vector2(clampf(absf(speed) * 3.4, 0, 34) + 22.0 * bas + collect * 5.0, bend * -10.0 + sin(_t * 1.1) * 5.0 + sin(ph) * 4.0 * amt)
	goal.x += -bob * 160.0
	_tail_v += ((goal - _tail) * 42.0 - _tail_v * 7.0) * minf(dt, 0.033)
	_tail += _tail_v * minf(dt, 0.033)
	_r("cauda1", rx(_tail.x * 0.9) * rz(_tail.y * 0.4))
	_r("cauda2", rx(_tail.x * 0.35 - _tail_v.x * 0.03) * rz(_tail.y * 0.6))
	_r("cauda3", rx(-_tail.x * 0.35 - _tail_v.x * 0.05) * rz(_tail.y * 0.7 - _tail_v.y * 0.04))
	_r("cauda4", rx(-_tail.x * 0.30 - _tail_v.x * 0.06) * rz(_tail.y * 0.6 - _tail_v.y * 0.05))
	for b: String in ["raiz", "frente", "garupa", "pescoco1", "pescoco2", "cabeca", "orelha_e", "orelha_d", "cauda1", "cauda2", "cauda3", "cauda4"]:
		_global(B[b])
	for i in 4:
		_leg(i, ja)


## Alvo do casco (altura do coroamento) no espaço do cavalo: [z, y, giro da quartela, giro do casco, apoio]
func _foot(i: int) -> Array:
	var front := i < 2
	var duty := float(g["duty"])
	var L := stride_len()
	if gait == "piaffe":
		L = 0.05
	var reach := duty * L
	var cap_ := 1.18 if front else 1.22
	if reach > cap_ and duty < 0.99:
		duty = cap_ / L
		reach = cap_
	var mv := clampf(absf(speed) / 0.8, 0.0, 1.0) if gait != "piaffe" else 1.0
	if gait == "parado":
		mv = 0.0
		duty = 1.0
	reach *= mv
	var u := fposmod(phase - float(g["off"][i]), 1.0)
	var mid := 0.02 if front else 0.04       # o apoio fica um pouco à frente da garupa e atrás da espádua
	if not front:
		mid += 0.10 * collect * mv
	var sg := 1.0 if speed >= -0.01 else -1.0
	if u <= duty:
		var q := u / duty
		var z := (0.5 - q) * reach * sg + mid
		var heel := smoothstep(0.80, 1.0, q) * mv
		var load_ := sin(PI * clampf(q * 1.1, 0, 1)) * mv
		return [z, heel * 0.045, load_ * -11.0 * clampf(absf(speed) / 6.0, 0.5, 1.3) + heel * 32.0, heel * 34.0, 1.0]
	var s := (u - duty) / (1.0 - duty)
	var e := s * s * (3.0 - 2.0 * s)
	e = lerpf(s, e, 0.75)
	var z2 := (e - 0.5) * reach * sg + mid
	var lift := (float(g["lift"]) if front else float(g["hlift"])) * mv
	var arc := pow(sin(PI * pow(s, 0.80)), 1.15)
	var fold := sin(PI * pow(s, 0.62)) * mv
	if front:
		z2 += 0.05 * sin(PI * s) * mv
	return [z2, 0.045 * (1.0 - s) * mv + lift * arc, (32.0 * (1.0 - s) * mv + 62.0 * fold), 34.0 * (1.0 - s) * mv + 78.0 * fold, 0.0]


func _leg(i: int, ja: float) -> void:
	var front := i < 2
	var s := "_e" if i % 2 == 0 else "_d"
	var names: Array = ["umero" + s, "antebraco" + s, "canela" + s, "quartela" + s, "casco" + s] if front else ["femur" + s, "tibia" + s, "jarrete" + s, "quartelat" + s, "cascot" + s]
	var ib: Array = names.map(func(n: String) -> int: return B[n])
	var f := _foot(i)
	var down := float(f[4]) > 0.5
	if down != _down[i]:
		_down[i] = down
		if down and jump < 0.0 and absf(speed) > 0.4 and step_hit.is_valid():
			step_hit.call(i)
	var hoof: Vector3 = rest[ib[4]]
	var tgt := Vector3(hoof.x, hoof.y + float(f[1]), hoof.z + float(f[0]))
	var pa := float(f[2])
	var ha := float(f[3])
	if side != 0.0:
		var u := (float(f[0])) / 0.6
		tgt.x += clampf(side, -1.5, 1.5) * 0.20 * u
	if refuse > 0.0:
		tgt.z += refuse * (0.34 if front else 0.42)
		tgt.y = lerpf(tgt.y, hoof.y, refuse)
		pa *= 1.0 - refuse
		ha *= 1.0 - refuse
	if ja > 0.0:
		# salto: alvos no espaço do tronco
		var j := clampf(jump, 0, 1)
		var T := glob[0] * Transform3D(Basis.IDENTITY, -rest[0])
		var z := 0.0
		var y := 0.0
		var a := 0.0
		if front:
			var fold := smoothstep(0.02, 0.24, j) * (1.0 - smoothstep(0.60, 0.92, j))
			z = lerpf(0.34 * smoothstep(0.5, 0.95, j), -0.13, fold)
			y = lerpf(0.10, 0.66, fold)
			a = lerpf(10.0, 118.0, fold)
		else:
			var push := 1.0 - smoothstep(0.06, 0.34, j)
			var fold2 := smoothstep(0.30, 0.60, j) * (1.0 - smoothstep(0.88, 1.0, j))
			z = -0.62 * push - 0.30 * fold2
			y = 0.02 * push + 0.52 * fold2 + 0.08
			a = 30.0 * push + 96.0 * fold2
		var off := 0.02 if i % 2 == 0 else -0.02
		var p := T * Vector3(hoof.x, hoof.y + y + off, hoof.z + z + off * 2.0)
		tgt = tgt.lerp(p, ja)
		pa = lerpf(pa, a - jump_pitch, ja)
		ha = lerpf(ha, a * 1.1 - jump_pitch, ja)
	# escápula acompanha a mão
	var bidx: int
	if front:
		bidx = B["escapula" + s]
		rot[bidx] = rx(clampf(-(tgt.z - hoof.z) * 17.0 - (tgt.y - hoof.y) * 12.0, -17, 15))
		_global(bidx)
	else:
		bidx = B["garupa"]
	# quartela e casco têm direção certa no espaço do cavalo; o resto da perna alcança o boleto
	var qv := rx(pa) * (rest[ib[4]] - rest[ib[3]])
	var fet := tgt - qv
	var inv := (glob[bidx] * Transform3D(Basis.IDENTITY, rest[ib[0]] - rest[bidx])).affine_inverse()
	var l := inv * fet
	var goal := Vector2(l.z, l.y)
	var a1 := Vector2(rest[ib[1]].z - rest[ib[0]].z, rest[ib[1]].y - rest[ib[0]].y)
	var a2 := Vector2(rest[ib[2]].z - rest[ib[1]].z, rest[ib[2]].y - rest[ib[1]].y)
	var a3 := Vector2(rest[ib[3]].z - rest[ib[2]].z, rest[ib[3]].y - rest[ib[2]].y)
	# flexão acoplada: cotovelo e joelho (mão), soldra e jarrete (pé)
	var want := goal.length()
	var lo := -22.0 if front else -30.0
	var hi := 128.0 if front else 92.0
	for k in 13:
		var m := (lo + hi) * 0.5
		if _chain(a1, a2, a3, m, front).length() > want:
			lo = m
		else:
			hi = m
	var fx := (lo + hi) * 0.5
	var e := _chain(a1, a2, a3, fx, front)
	var d := rad_to_deg(angle_difference(goal.angle(), e.angle()))
	var bnd := _flex(fx, front)
	var lat := rad_to_deg(atan2(l.x, -l.y))
	rot[ib[0]] = rz(lat) * rx(d)
	rot[ib[1]] = rx(bnd.x)
	rot[ib[2]] = rx(bnd.y)
	for k in 3:
		_global(ib[k])
	rot[ib[3]] = Quaternion(glob[ib[2]].basis.orthonormalized()).inverse() * rx(pa)
	_global(ib[3])
	rot[ib[4]] = Quaternion(glob[ib[3]].basis.orthonormalized()).inverse() * rx(ha)
	_global(ib[4])


## Dobra das duas articulações do meio em graus (giro local em X) para uma flexão f.
static func _flex(f: float, front: bool) -> Vector2:
	if front:
		# cotovelo fecha (antebraço vai para a frente), joelho dobra para trás
		return Vector2(-f * 0.62 if f > 0.0 else -f * 0.9, f if f > 0.0 else 0.0)
	return Vector2(f * 0.95, -f)


static func _rot2(v: Vector2, deg: float) -> Vector2:
	# giro em X visto em (z, y): z' = z cos + y sin, y' = y cos - z sin
	var a := deg_to_rad(deg)
	return Vector2(v.x * cos(a) + v.y * sin(a), v.y * cos(a) - v.x * sin(a))


static func _chain(a1: Vector2, a2: Vector2, a3: Vector2, f: float, front: bool) -> Vector2:
	var b := _flex(f, front)
	return a1 + _rot2(a2, b.x) + _rot2(a3, b.x + b.y)


func _flush() -> void:
	for i in rot.size():
		sk.set_bone_pose_rotation(i, rot[i])
	sk.set_bone_pose_position(0, rest[0] + root_off)


## Espaço do tronco: coordenadas iguais às do cavalo em repouso.
func trunk() -> Transform3D:
	return glob[0] * Transform3D(Basis.IDENTITY, -rest[0])


func at(b: String, p: Vector3) -> Vector3:
	var i: int = B[b]
	return global_transform * (glob[i] * (p - rest[i]))


# ------------------------------------------------------------------ cavaleiro

## Põe o atleta na sela. lift 0 sentado .. 1 em pé nos estribos; fold inclina o tronco; hands avança as mãos.
func seat(a: Athlete, lift := 0.0, fold := 0.0, hands := 0.0, side_lean := 0.0) -> void:
	var T := trunk()
	a.global_transform = global_transform * T
	var k := a.hip_h / 0.95
	var pitch := rad_to_deg(T.basis.get_euler().x)         # + frente baixa
	var dress := rider_style == "adestramento"
	var sit := Vector3(0, 1.750 + 0.01 * k, -0.06)
	var hip := sit + Vector3(0, 0.15 * lift, 0.05 * lift - 0.10 * fold * lift)
	hip.y += (1.0 - lift) * 0.012 * sin(phase * TAU * (1.0 if gait == "galope" else 2.0))
	var up := -pitch * 0.85
	var fx := 0.315 if dress else 0.325
	var foot := Vector3(fx, 0.945 if dress else 1.04, 0.02 if dress else 0.10)
	if k < 0.97:
		foot.y += 0.05
	var lean := 2.0 + 62.0 * fold + 3.0 * lift
	var hz := 0.30 + 0.20 * hands
	var hy := 1.80 - 0.02 * hands - 0.03 * fold
	var give := (glob[B["pescoco2"]].origin - rest[B["pescoco2"]])
	var hh := Vector3(0.060, hy + give.y * 0.10, hz + clampf(give.z, -0.1, 0.2) * 0.35)
	var r := {"hip": hip, "rot": Vector3(up + lean * 0.45 - 6.0 * (1.0 - fold), 0, side_lean * 0.5), "spine": Vector3(lean * 0.55 + 4.0, 0, side_lean * 0.5), "head": Vector3(-lean * 0.75 + 2.0, -bend * 14.0, 0),
		"hl": hh, "hr": Vector3(-hh.x, hh.y, hh.z), "hlf": Vector3(-0.25, -0.35, 1), "hrf": Vector3(0.25, -0.35, 1), "hln": Vector3(-1, 0, 0), "hrn": Vector3(1, 0, 0),
		"hlp": Vector3(0.35, -0.6, -1), "hrp": Vector3(-0.35, -0.6, -1),
		"fl": foot + Vector3(0, 0.075, -0.06), "fr": Vector3(-foot.x, foot.y + 0.075, foot.z - 0.06), "flp": Vector3(0.55, 0.15, 1), "frp": Vector3(-0.55, 0.15, 1),
		"flf": Vector3(0.12, 0.16, 1), "frf": Vector3(-0.12, 0.16, 1)}
	a.grip = [0.9, 0.9]
	a.set_rig(r, 0.0)
	_hand = [hh, Vector3(-hh.x, hh.y, hh.z)]
	_reins(T, foot)


func _reins(T: Transform3D, foot: Vector3) -> void:
	if reins == null:
		return
	_im.clear_surfaces()
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for s in 2:
		var sg := 1.0 if s == 0 else -1.0
		var i: int = B["cabeca"]
		var bit := glob[i] * (Vector3(sg * 0.060, 1.565, 1.395) - rest[i])
		var hd := T * (_hand[s] as Vector3)
		var loops: Array = [[bit, hd, 0.008 + 0.05 * (1.0 - collect) * clampf(1.0 - absf(speed) / 6.0, 0, 1), 0.016]]
		var sad := T * Vector3(sg * 0.215, 1.505, 0.10)
		var iron := T * Vector3(sg * foot.x, foot.y + 0.13, foot.z)
		loops.append([sad, iron, 0.0, 0.013])
		for q: Array in loops:
			var A: Vector3 = q[0]
			var D: Vector3 = q[1]
			var pv := A
			for k in range(1, 9):
				var u := k / 8.0
				var p := A.lerp(D, u) + Vector3(0, -float(q[2]) * sin(PI * u), 0)
				_strip(pv, p, float(q[3]))
				pv = p
		# estribo
		var c := T * foot
		var ax := (T.basis * Vector3(1, 0, 0)).normalized() * 0.058
		var uy := (T.basis * Vector3.UP).normalized()
		var top := c + uy * 0.13
		_strip(c - ax, c + ax, 0.022)
		_strip(c - ax, top - ax * 0.45, 0.010)
		_strip(c + ax, top + ax * 0.45, 0.010)
		_strip(top - ax * 0.45, top + ax * 0.45, 0.010)
	_im.surface_end()


func _strip(a: Vector3, b: Vector3, w: float) -> void:
	var d := (b - a).normalized()
	for ax: Vector3 in [Vector3.UP, Vector3.RIGHT]:
		var n := d.cross(ax)
		if n.length() < 0.3:
			continue
		n = n.normalized()
		var s := n.cross(d) * w * 0.5
		for p: Vector3 in [a - s, a + s, b + s, a - s, b + s, b - s]:
			_im.surface_set_normal(n)
			_im.surface_add_vertex(p)


func set_visible_reins(v: bool) -> void:
	if reins != null:
		reins.visible = v
