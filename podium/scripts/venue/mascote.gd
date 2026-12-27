class_name Mascote
extends Node3D
## Os mascotes dos Jogos: Pê, a onça-parda de coleira com GPS, e Régis, o jacaré do lago. A malha vem de assets/mascotes
## (tools/mascotes.py), com esqueleto próprio de treze ossos. Todo gesto é calculado aqui: respira, acompanha a bola, dança, acena, puxa a
## torcida, salta e abraça o parceiro. `humor` diz o gesto; `vibra()` responde ao lance.

const OSSOS := [["quadril", -1, Vector3(0, 0.60, 0)], ["tronco", 0, Vector3(0, 0.80, 0)], ["cabeca", 1, Vector3(0, 1.18, 0.02)], ["queixo", 2, Vector3(0, 1.30, 0.20)],
	["braco_e", 1, Vector3(0.27, 1.04, 0.02)], ["mao_e", 4, Vector3(0.47, 0.80, 0.05)], ["braco_d", 1, Vector3(-0.27, 1.04, 0.02)], ["mao_d", 6, Vector3(-0.47, 0.80, 0.05)],
	["perna_e", 0, Vector3(0.15, 0.50, 0)], ["pe_e", 8, Vector3(0.165, 0.13, 0)], ["perna_d", 0, Vector3(-0.15, 0.50, 0)], ["pe_d", 10, Vector3(-0.165, 0.13, 0)],
	["cauda", 0, Vector3(0, 0.56, -0.24)]]
enum B { QUADRIL, TRONCO, CABECA, QUEIXO, BRACO_E, MAO_E, BRACO_D, MAO_D, PERNA_E, PE_E, PERNA_D, PE_D, CAUDA }
const NOMES := {"pe": "Pê", "regis": "Régis"}
## Danças da pausa: cada uma dura alguns compassos.
const DANCAS := ["balanco", "passinho", "onda", "giro"]

static var _malhas := {}
static var _peles := {}

var nome := "pe"
var humor := "assiste"
var alvo: Variant = null              # ponto do mundo que ele acompanha com a cabeça
var par: Mascote = null
var sk: Skeleton3D
var _t := 0.0
var _fase := 0.0
var _ate := 0.0                       # fim do gesto em curso
var _danca := 0
var _q: Array[Quaternion] = []
var _y := 0.0
var _gira := 0.0
var _yaw0 := 0.0
var _rv := RandomNumberGenerator.new()


static func cria(quem: String, semente := 1) -> Mascote:
	var m := Mascote.new()
	m.nome = quem
	m.name = "Mascote" + quem.capitalize()
	m._rv.seed = semente * 31 + hash(quem)
	m._fase = m._rv.randf() * TAU
	return m


## Põe a dupla à beira do campo, de frente para o jogo. Devolve os dois.
static func dupla(w: Node3D, p: Vector3, olha: Vector3, semente := 1, abre := 0.95) -> Array[Mascote]:
	var out: Array[Mascote] = []
	var frente := olha - p
	frente.y = 0.0
	frente = frente.normalized()
	var lado := Vector3(frente.z, 0, -frente.x)
	for i in 2:
		var m := cria(["pe", "regis"][i], semente)
		w.add_child(m)
		m.position = p + lado * abre * (0.5 if i == 0 else -0.5)
		m.rotation.y = atan2(frente.x, frente.z)
		m._yaw0 = m.rotation.y
		out.append(m)
	out[0].par = out[1]
	out[1].par = out[0]
	return out


func _ready() -> void:
	_yaw0 = rotation.y
	sk = Skeleton3D.new()
	add_child(sk)
	for o: Array in OSSOS:
		var i := sk.add_bone(o[0])
		sk.set_bone_parent(i, o[1])
		var pai: Vector3 = OSSOS[o[1]][2] if int(o[1]) >= 0 else Vector3.ZERO
		# a boca comprida do jacaré abre lá atrás, na articulação
		var aqui: Vector3 = Vector3(0, 1.32, 0.05) if i == B.QUEIXO and nome == "regis" else o[2]
		sk.set_bone_rest(i, Transform3D(Basis.IDENTITY, aqui - pai))
		_q.append(Quaternion.IDENTITY)
	sk.reset_bone_poses()
	var mi := MeshInstance3D.new()
	mi.name = "Corpo"
	mi.mesh = _malha(nome)
	mi.material_override = _pele()
	sk.add_child(mi)
	mi.skeleton = NodePath("..")
	mi.skin = sk.create_skin_from_rest_transforms()
	mi.extra_cull_margin = 0.6
	_passo(0.0)


static func _pele() -> ShaderMaterial:
	var n: int = Gfx.pick([0, 4, 9, 14, 20])
	if not _peles.has(n):
		var sh: Shader = load("res://assets/shaders/pelucia.gdshader")
		var topo: ShaderMaterial = null
		for i in range(n, -1, -1):
			var m := ShaderMaterial.new()
			m.shader = sh
			m.set_shader_parameter("camada", float(i) / maxf(1.0, n))
			m.next_pass = topo
			topo = m
		_peles[n] = topo
	return _peles[n]


static func _malha(quem: String) -> ArrayMesh:
	if _malhas.has(quem):
		return _malhas[quem]
	var f := FileAccess.open("res://assets/mascotes/%s.bin" % quem, FileAccess.READ)
	if f == null:
		push_error("Falta assets/mascotes/%s.bin: rode python3 tools/mascotes.py" % quem)
		return ArrayMesh.new()
	f.get_32()
	var n := f.get_32()
	var ni := f.get_32()
	var pos := f.get_buffer(n * 12).to_vector3_array()
	var nb := f.get_buffer(n * 3)
	var cb := f.get_buffer(n * 4)
	var ob := f.get_buffer(n * 4)
	var wb := f.get_buffer(n * 4)
	var idx := f.get_buffer(ni * 4).to_int32_array()
	var nor := PackedVector3Array()
	var cor := PackedColorArray()
	var os := PackedInt32Array()
	var pe := PackedFloat32Array()
	nor.resize(n)
	cor.resize(n)
	os.resize(n * 4)
	pe.resize(n * 4)
	for i in n:
		nor[i] = Vector3(nb.decode_s8(i * 3), nb.decode_s8(i * 3 + 1), nb.decode_s8(i * 3 + 2)).normalized()
		cor[i] = Color8(cb[i * 4], cb[i * 4 + 1], cb[i * 4 + 2], cb[i * 4 + 3])
		var soma := maxf(1.0, wb[i * 4] + wb[i * 4 + 1] + wb[i * 4 + 2] + wb[i * 4 + 3])
		for k in 4:
			os[i * 4 + k] = ob[i * 4 + k]
			pe[i * 4 + k] = wb[i * 4 + k] / soma
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = pos
	a[Mesh.ARRAY_NORMAL] = nor
	a[Mesh.ARRAY_COLOR] = cor
	a[Mesh.ARRAY_BONES] = os
	a[Mesh.ARRAY_WEIGHTS] = pe
	a[Mesh.ARRAY_INDEX] = idx
	# O molde em repouso acompanha o vértice: o fio do pelo nasce sempre no mesmo lugar da pele.
	a[Mesh.ARRAY_CUSTOM0] = pos.to_byte_array().to_float32_array()
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, null, "", Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	im.generate_lods(60.0, 0.0, [])
	_malhas[quem] = im.get_mesh()
	return _malhas[quem]


# ------------------------------------------------------------------ gestos

## Responde ao lance: 1 festa grande, 0,5 aplauso, negativo é "ah, quase".
func vibra(k: float) -> void:
	if k >= 0.75:
		faz("festa", _rv.randf_range(2.6, 4.2))
	elif k >= 0.3:
		faz("palmas", _rv.randf_range(1.6, 2.6))
	elif k < 0.0:
		faz("quase", 1.7)


func faz(h: String, dur: float) -> void:
	if humor != h:
		humor = h
		if h == "danca":
			_danca = _rv.randi() % DANCAS.size()
	_ate = _t + dur


func _process(dt: float) -> void:
	if not is_visible_in_tree():
		return
	_passo(minf(dt, 0.05))


func _passo(dt: float) -> void:
	_t += dt
	if _ate > 0.0 and _t > _ate:
		_ate = 0.0
		humor = "assiste"
	elif _ate == 0.0 and humor == "assiste" and dt > 0.0 and _rv.randf() < dt * 0.10:
		# parado muito tempo ele inventa moda: acena, chama a torcida ou bate palma com o parceiro
		faz(["aceno", "chama", "palmas", "danca"][_rv.randi() % 4], _rv.randf_range(2.0, 4.5))
	var r := {}
	for i in OSSOS.size():
		r[i] = Vector3.ZERO
	var y := 0.0
	var gira := 0.0
	var t := _t + _fase
	var bat := t * TAU * 1.9                    # compasso da arena, 114 batidas por minuto
	# respiração e peso que passa de um pé para o outro
	var ar := sin(t * 1.9)
	r[B.TRONCO] = Vector3(1.4 * ar, 0, 2.2 * sin(t * 0.9))
	r[B.CABECA] = Vector3(-1.2 * ar, 0, -2.6 * sin(t * 0.9 + 0.4))
	r[B.BRACO_E] = Vector3(4.0 * sin(t * 1.3), 0, -10.0 + 2.5 * ar)
	r[B.BRACO_D] = Vector3(4.0 * sin(t * 1.3 + 1.2), 0, 10.0 - 2.5 * ar)
	r[B.CAUDA] = Vector3(0, 13.0 * sin(t * 3.1), 0)
	var lado := 1.0 if nome == "pe" else -1.0
	match humor:
		"festa":
			var s := absf(sin(bat * 0.5))
			y = 0.23 * s
			var joelho := 26.0 * (1.0 - s)
			r[B.QUADRIL] = Vector3(-4.0 * s, 0, 5.0 * sin(bat * 0.5))
			r[B.BRACO_E] = Vector3(-14, 0, 88.0 + 22.0 * s)
			r[B.BRACO_D] = Vector3(-14, 0, -88.0 - 22.0 * s)
			r[B.MAO_E] = Vector3(0, 0, 18.0 * sin(bat))
			r[B.MAO_D] = Vector3(0, 0, -18.0 * sin(bat))
			r[B.PERNA_E] = Vector3(-joelho * 0.5 - 16.0 * s, 0, 5.0 * s)
			r[B.PERNA_D] = Vector3(-joelho * 0.5 + 10.0 * s, 0, -5.0 * s)
			r[B.CABECA] = Vector3(-13.0 * s, 0, 7.0 * sin(bat * 0.5))
			r[B.QUEIXO] = Vector3(20, 0, 0)
		"palmas":
			var c := 0.5 + 0.5 * sin(bat)
			r[B.BRACO_E] = Vector3(-58, -26.0 - 20.0 * c, 20)
			r[B.BRACO_D] = Vector3(-58, 26.0 + 20.0 * c, -20)
			r[B.MAO_E] = Vector3(-10, -34.0 - 14.0 * c, 0)
			r[B.MAO_D] = Vector3(-10, 34.0 + 14.0 * c, 0)
			r[B.TRONCO] += Vector3(3.0 * c, 0, 3.0 * sin(bat * 0.5))
			r[B.CABECA] += Vector3(5.0 * c, 0, 4.0 * sin(bat * 0.5))
			r[B.QUEIXO] = Vector3(9.0 * c, 0, 0)
			y = 0.018 * c
		"aceno":
			r[B.BRACO_E if lado > 0 else B.BRACO_D] = Vector3(-10, 0, (104.0 + 15.0 * sin(bat * 0.75)) * lado)
			r[B.MAO_E if lado > 0 else B.MAO_D] = Vector3(0, 0, 22.0 * sin(bat * 0.75 - 0.7) * lado)
			r[B.TRONCO] += Vector3(0, 0, -6.0 * lado)
			r[B.CABECA] += Vector3(0, 0, 8.0 * lado)
			r[B.QUEIXO] = Vector3(8.0 + 5.0 * sin(bat), 0, 0)
		"chama":
			# mão no ouvido e braço que levanta a arquibancada
			var u := 0.5 + 0.5 * sin(t * 4.4)
			r[B.BRACO_D if lado > 0 else B.BRACO_E] = Vector3(-24, 0, -128.0 * lado)
			r[B.MAO_D if lado > 0 else B.MAO_E] = Vector3(0, 0, -62.0 * lado)
			r[B.BRACO_E if lado > 0 else B.BRACO_D] = Vector3(-38.0, 0, (18.0 + 86.0 * u) * lado)
			r[B.TRONCO] += Vector3(4, 0, 9.0 * lado)
			r[B.CABECA] += Vector3(0, 0, -14.0 * lado)
			y = 0.02 * u
		"quase":
			r[B.BRACO_E] = Vector3(-42, -26, 112)
			r[B.BRACO_D] = Vector3(-42, 26, -112)
			r[B.MAO_E] = Vector3(-16, -46, 24)
			r[B.MAO_D] = Vector3(-16, 46, -24)
			r[B.TRONCO] += Vector3(11, 0, 0)
			r[B.CABECA] = Vector3(12, 9.0 * sin(t * 7.0), 0)
			r[B.QUEIXO] = Vector3(15, 0, 0)
			r[B.PERNA_E] = Vector3(-9, 0, 0)
			r[B.PERNA_D] = Vector3(-9, 0, 0)
		"danca":
			_dancar(r, bat, lado)
			var s2 := absf(sin(bat * 0.5))
			y = 0.055 * s2
			if DANCAS[_danca] == "giro":
				gira = fposmod(t * 0.55, 1.0)
				gira = smoothstep(0.0, 0.55, gira) * TAU
	# a cabeça segue a bola, sem torcer mais que um pescoço de pelúcia permite
	if alvo != null and humor in ["assiste", "palmas", "quase"]:
		var d := to_local(alvo as Vector3) - Vector3(0, 1.4, 0)
		var guina := clampf(rad_to_deg(atan2(d.x, maxf(d.z, 0.2))), -52, 52)
		var sobe := clampf(-rad_to_deg(atan2(d.y, Vector2(d.x, d.z).length())), -26, 18)
		r[B.CABECA] += Vector3(sobe, guina * 0.66, 0)
		r[B.TRONCO] += Vector3(0, guina * 0.34, 0)
	var k := 1.0 if dt <= 0.0 else 1.0 - exp(-dt * 13.0)
	for i in OSSOS.size():
		var e: Vector3 = r[i]
		var q := Quaternion.from_euler(Vector3(deg_to_rad(e.x), deg_to_rad(e.y), deg_to_rad(e.z)))
		_q[i] = _q[i].slerp(q, k)
		sk.set_bone_pose_rotation(i, _q[i])
	_y = lerpf(_y, y, k)
	_gira = lerp_angle(_gira, gira, k)
	sk.position.y = _y
	sk.rotation.y = _gira
	# o pé que não saltou continua no chão quando o quadril inclina
	var base: Vector3 = (OSSOS[0][2] as Vector3)
	var baixa := 0.0
	for p: Array in [[B.PERNA_E, 1.0], [B.PERNA_D, -1.0]]:
		baixa = maxf(baixa, (1.0 - cos(_q[p[0]].get_angle())) * 0.40)
	sk.set_bone_pose_position(0, base - Vector3(0, baixa * (0.0 if _y > 0.04 else 1.0), 0))


func _dancar(r: Dictionary, bat: float, lado: float) -> void:
	var s := sin(bat * 0.5)
	match DANCAS[_danca]:
		"balanco":
			r[B.QUADRIL] = Vector3(0, 9.0 * s, 7.0 * s)
			r[B.TRONCO] = Vector3(4, -14.0 * s, -9.0 * s)
			r[B.CABECA] = Vector3(-4, 10.0 * s, 9.0 * s)
			r[B.BRACO_E] = Vector3(-46.0 + 26.0 * s, 0, 34)
			r[B.BRACO_D] = Vector3(-46.0 - 26.0 * s, 0, -34)
			r[B.MAO_E] = Vector3(-34, 0, 0)
			r[B.MAO_D] = Vector3(-34, 0, 0)
			r[B.PERNA_E] = Vector3(-14.0 * maxf(s, 0.0), 0, -7.0 * s)
			r[B.PERNA_D] = Vector3(-14.0 * maxf(-s, 0.0), 0, -7.0 * s)
		"passinho":
			r[B.QUADRIL] = Vector3(0, 0, 5.0 * s)
			r[B.PERNA_E] = Vector3(-38.0 * maxf(s, 0.0), 0, 6)
			r[B.PERNA_D] = Vector3(-38.0 * maxf(-s, 0.0), 0, -6)
			r[B.PE_E] = Vector3(24.0 * maxf(s, 0.0), 0, 0)
			r[B.PE_D] = Vector3(24.0 * maxf(-s, 0.0), 0, 0)
			r[B.BRACO_E] = Vector3(52.0 * s - 24.0, 0, 16)
			r[B.BRACO_D] = Vector3(-52.0 * s - 24.0, 0, -16)
			r[B.TRONCO] = Vector3(7, -9.0 * s, 0)
			r[B.CABECA] = Vector3(-6.0 + 5.0 * absf(s), 0, 0)
		"onda":
			# a onda sai de uma mão, passa pelos ombros e chega na outra
			for q: Array in [[B.MAO_E, 0.0, 1.0], [B.BRACO_E, 0.5, 1.0], [B.TRONCO, 1.0, 1.0], [B.BRACO_D, 1.5, -1.0], [B.MAO_D, 2.0, -1.0]]:
				var v := sin(bat * 0.5 - float(q[1]) * lado)
				if int(q[0]) == B.TRONCO:
					r[B.TRONCO] = Vector3(0, 0, 9.0 * v)
				else:
					r[q[0]] = Vector3(0, 0, (38.0 if int(q[0]) in [B.BRACO_E, B.BRACO_D] else 0.0) * float(q[2]) + 25.0 * v)
			r[B.CABECA] = Vector3(0, 0, -11.0 * sin(bat * 0.5 - 1.0))
		_:
			r[B.BRACO_E] = Vector3(0, 0, 66)
			r[B.BRACO_D] = Vector3(0, 0, -66)
			r[B.PERNA_E] = Vector3(-16.0 * absf(s), 0, 5)
			r[B.PERNA_D] = Vector3(12.0 * absf(s), 0, -5)
			r[B.QUEIXO] = Vector3(12, 0, 0)
