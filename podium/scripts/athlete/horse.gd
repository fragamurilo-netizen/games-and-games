class_name Horse
extends Node3D
const Bn = preload("res://scripts/athlete/bones.gd")
## Cavalo de esporte: malha esculpida por tools/content/gerar_cavalo.py e andaduras calculadas.
## Olha para +Z, com o chão em y = 0. Quem usa move o nó e chama gait_to(), jump_pose() e step().
##
## Cada casco segue a própria batida: apoio (preso ao chão, andando para trás com a velocidade) e balanço (dobra e volta).
## As pernas são resolvidas por alcance, com o boleto cedendo no apoio, como no cavalo de verdade.

enum { GARUPA, LOMBO, PEITO, PESCOCO1, PESCOCO2, CABECA, BRACO_E, ANTE_E, CAN_FE, CASCO_FE, BRACO_D, ANTE_D, CAN_FD, CASCO_FD,
	COXA_E, PERNA_E, CAN_TE, CASCO_TE, COXA_D, PERNA_D, CAN_TD, CASCO_TD, CAUDA1, CAUDA2, CAUDA3, TOTAL }

## Andaduras: T passada (s), duty fração no chão, off começo do apoio (frente e/d, trás e/d), lift altura da frente e de trás,
## bob subida do corpo, hb quantas subidas por passada, bp fase da subida, pitch balanço do corpo, neck pescoço.
const GAITS := {
	"parado": {"T": 1.0, "duty": 1.0, "off": [0.0, 0.0, 0.0, 0.0], "lf": 0.0, "lt": 0.0, "bob": 0.0, "hb": 1.0, "bp": 0.0, "pitch": 0.0, "pp": 0.0, "neck": 0.0},
	"passo": {"T": 1.08, "duty": 0.62, "off": [0.25, 0.75, 0.0, 0.5], "lf": 0.12, "lt": 0.09, "bob": 0.014, "hb": 2.0, "bp": 0.1, "pitch": 0.8, "pp": 0.0, "neck": -8.0},
	"trote": {"T": 0.74, "duty": 0.42, "off": [0.0, 0.5, 0.5, 0.0], "lf": 0.24, "lt": 0.18, "bob": 0.048, "hb": 2.0, "bp": 0.21, "pitch": 0.6, "pp": 0.0, "neck": 0.0},
	"passage": {"T": 1.02, "duty": 0.46, "off": [0.0, 0.5, 0.5, 0.0], "lf": 0.44, "lt": 0.26, "bob": 0.066, "hb": 2.0, "bp": 0.22, "pitch": 0.4, "pp": 0.0, "neck": 8.0},
	"piaffe": {"T": 1.06, "duty": 0.54, "off": [0.0, 0.5, 0.5, 0.0], "lf": 0.40, "lt": 0.22, "bob": 0.030, "hb": 2.0, "bp": 0.26, "pitch": 0.4, "pp": 0.0, "neck": 10.0},
	"galope_e": {"T": 0.60, "duty": 0.34, "off": [0.52, 0.27, 0.27, 0.0], "lf": 0.30, "lt": 0.22, "bob": 0.055, "hb": 1.0, "bp": 0.42, "pitch": 5.0, "pp": 0.20, "neck": -2.0},
	"galope_d": {"T": 0.60, "duty": 0.34, "off": [0.27, 0.52, 0.0, 0.27], "lf": 0.30, "lt": 0.22, "bob": 0.055, "hb": 1.0, "bp": 0.42, "pitch": 5.0, "pp": 0.20, "neck": -2.0},
	"corrida": {"T": 0.47, "duty": 0.25, "off": [0.62, 0.45, 0.13, 0.0], "lf": 0.36, "lt": 0.26, "bob": 0.045, "hb": 1.0, "bp": 0.42, "pitch": 5.5, "pp": 0.20, "neck": -16.0},
}
const COATS := {
	"castanho": {"pelo": "#5e301a", "pontas": "#0c0908", "escuro": 1.0, "crina": "#0d0a09"},
	"alazao": {"pelo": "#8a4622", "pontas": "#6c3419", "escuro": 0.3, "crina": "#8c4c28"},
	"tordilho": {"pelo": "#8d8f93", "pontas": "#3c3e43", "escuro": 0.8, "crina": "#b9bbbd", "rodado": 1.0},
	"zaino": {"pelo": "#33190f", "pontas": "#0a0707", "escuro": 1.0, "crina": "#0a0807"},
	"preto": {"pelo": "#16120f", "pontas": "#080606", "escuro": 1.0, "crina": "#080707"},
	"branco": {"pelo": "#d2cfc8", "pontas": "#8d8a86", "escuro": 0.35, "crina": "#dedbd4"},
}

static var _mesh: ArrayMesh
static var _bones: Array = []

var sk: Skeleton3D
var gp := PackedVector3Array()     # descanso
var gait := "parado"
var g: Dictionary = {}             # andadura do momento, já misturada
var ph := 0.0                      # fase da passada
var v := 0.0                       # velocidade para a frente (m/s)
var vs := 0.0                      # para o lado (m/s, + esquerda do cavalo)
var turn := 0.0                    # giro no lugar (rad/s)
var ju := -1.0                     # salto: 0 saída do chão, 1 chegada; -1 fora do salto
var jh := 0.0                      # altura extra do corpo no salto
var tuck_f := 1.0                  # quanto encolhe a frente e a traseira no salto (derrubar = encolher menos)
var tuck_t := 1.0
var bend := 0.0                    # encurvatura do corpo (graus, + esquerda)
var coll := 0.0                    # reunião 0..1: garupa baixa, pescoço alto
var look := 0.0                    # cabeça mais alta ou baixa (graus)
var ears := 0.0
var t := 0.0
var P := PackedVector3Array()      # articulações no espaço do cavalo
var Q: Array[Quaternion] = []
var steps := 0                     # batidas de casco no quadro (para som e poeira)
var hoofs := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var _on := [true, true, true, true]
var _k := 0.0
var _rein: MeshInstance3D
var _im: ImmediateMesh


static func _load() -> void:
	if _mesh != null:
		return
	var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/animais/cavalo.json"))
	var raw := FileAccess.get_file_as_bytes("res://assets/animais/cavalo.bin")
	_bones = j["ossos"]
	_mesh = ArrayMesh.new()
	for nm: String in ["corpo", "pelo", "arreio"]:
		var d: Dictionary = j["partes"][nm]
		var n := int(d["v"])
		var cur := int(d["ini"])
		var f := {}
		for q: Array in [["v", 3], ["n", 3], ["uv", 2], ["uv2", 2], ["w", 4]]:
			var c: int = n * int(q[1]) * 4
			f[q[0]] = raw.slice(cur, cur + c).to_float32_array()
			cur += c
		var bo := raw.slice(cur, cur + n * 16).to_int32_array()
		cur += n * 16
		var tri := raw.slice(cur, cur + int(d["t"]) * 12).to_int32_array()
		var vv := PackedVector3Array()
		var nn := PackedVector3Array()
		var u1 := PackedVector2Array()
		var u2 := PackedVector2Array()
		var fv: PackedFloat32Array = f["v"]
		var fn: PackedFloat32Array = f["n"]
		var fu: PackedFloat32Array = f["uv"]
		var fu2: PackedFloat32Array = f["uv2"]
		for i in n:
			vv.append(Vector3(fv[i * 3], fv[i * 3 + 1], fv[i * 3 + 2]))
			nn.append(Vector3(fn[i * 3], fn[i * 3 + 1], fn[i * 3 + 2]))
			u1.append(Vector2(fu[i * 2], fu[i * 2 + 1]))
			u2.append(Vector2(fu2[i * 2], fu2[i * 2 + 1]))
		var a: Array = []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = vv
		a[Mesh.ARRAY_NORMAL] = nn
		a[Mesh.ARRAY_TEX_UV] = u1
		a[Mesh.ARRAY_TEX_UV2] = u2
		a[Mesh.ARRAY_BONES] = bo
		a[Mesh.ARRAY_WEIGHTS] = f["w"]
		a[Mesh.ARRAY_INDEX] = tri
		_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)


## coat: chave de COATS; sd sorteia as marcas brancas; cloth: cor da manta.
static func create(coat := "castanho", sd := 1, cloth := Color.WHITE, trim := Color("#c9a24a")) -> Horse:
	var h := Horse.new()
	if Cast.stub:
		h.g = (GAITS["parado"] as Dictionary).duplicate(true)
		return h
	_load()
	h.sk = Skeleton3D.new()
	for b: Dictionary in _bones:
		var i := h.sk.add_bone(b["n"])
		var p := Vector3(b["p"][0], b["p"][1], b["p"][2])
		h.gp.append(p)
		var par := int(b["pai"])
		if par >= 0:
			h.sk.set_bone_parent(i, par)
		h.sk.set_bone_rest(i, Transform3D(Basis.IDENTITY, p - (h.gp[par] if par >= 0 else Vector3.ZERO)))
	h.add_child(h.sk)
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh
	h.sk.add_child(mi)
	mi.skin = h.sk.create_skin_from_rest_transforms()
	mi.skeleton = NodePath("..")
	var c: Dictionary = COATS[coat]
	var rg := RandomNumberGenerator.new()
	rg.seed = hash(coat) + sd * 77
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/cavalo.gdshader")
	m.set_shader_parameter("pelo", Color.html(c["pelo"]))
	m.set_shader_parameter("pontas", Color.html(c["pontas"]))
	m.set_shader_parameter("escuro", c["escuro"])
	m.set_shader_parameter("rodado", float(c.get("rodado", 0.0)))
	m.set_shader_parameter("estrela", [0.0, 0.4, 0.75, 1.0][rg.randi() % 4])
	var s := Vector4.ZERO
	for i in 4:
		if rg.randf() < 0.35:
			s[i] = rg.randf_range(0.16, 0.36)
	m.set_shader_parameter("meias", s)
	mi.set_surface_override_material(0, m)
	var m2 := ShaderMaterial.new()
	m2.shader = load("res://assets/shaders/crina.gdshader")
	m2.set_shader_parameter("cor", Color.html(c["crina"]))
	mi.set_surface_override_material(1, m2)
	var m3 := ShaderMaterial.new()
	m3.shader = load("res://assets/shaders/arreio.gdshader")
	m3.set_shader_parameter("manta", cloth)
	m3.set_shader_parameter("vivo", trim)
	mi.set_surface_override_material(2, m3)
	h._im = ImmediateMesh.new()
	h._rein = MeshInstance3D.new()
	h._rein.mesh = h._im
	var m4 := StandardMaterial3D.new()
	m4.albedo_color = Color("#1a100b")
	m4.roughness = 0.5
	m4.cull_mode = BaseMaterial3D.CULL_DISABLED
	h._rein.material_override = m4
	h.add_child(h._rein)
	h.P = h.gp.duplicate()
	for i in TOTAL:
		h.Q.append(Quaternion.IDENTITY)
	h.g = (GAITS["parado"] as Dictionary).duplicate(true)
	h.step(0.0)
	return h


## Troca de andadura; k: segundos de passagem.
func gait_to(n: String, k := 0.35) -> void:
	if gait == n:
		return
	if gait == "parado" and n != "parado":
		ph = 0.0
	gait = n
	_k = k


func _mix(dt: float) -> void:
	var d: Dictionary = GAITS[gait]
	_k = maxf(_k - dt, 0.0)
	var w := 1.0 if _k <= 0.0 else clampf(dt / (_k + dt), 0.0, 1.0)
	for k: String in d:
		if k == "off":
			var o: Array = g["off"]
			for i in 4:
				var df := wrapf(float(d["off"][i]) - float(o[i]), -0.5, 0.5)
				o[i] = fposmod(float(o[i]) + df * w, 1.0)
		else:
			g[k] = lerpf(float(g[k]), float(d[k]), w)


func step(dt: float) -> void:
	t += dt
	_mix(dt)
	ph = fposmod(ph + dt / float(g["T"]), 1.0)
	steps = 0
	for i in 4:
		var f := fposmod(ph - float(g["off"][i]), 1.0)
		var on := f < float(g["duty"])
		if on and not _on[i] and ju < 0.0:
			steps += 1
		_on[i] = on
	if sk == null or not Sport.draw_anim:
		return
	_pose()


# ------------------------------------------------------------------ pose

static func _px(deg: float) -> Quaternion:
	return Quaternion(Vector3.RIGHT, deg_to_rad(deg))


## Ângulo de um segmento no plano do corpo: 0 para baixo, positivo para a frente.
static func _an(d: Vector3) -> float:
	return atan2(d.z, -d.y)


func _bn(i: int, q: Quaternion, off := Vector3.ZERO) -> void:
	var par := int(_bones[i]["pai"])
	if par < 0:
		Q[i] = q
		P[i] = gp[i] + off
		sk.set_bone_pose_position(i, P[i])
		sk.set_bone_pose_rotation(i, q)
		return
	Q[i] = q
	var lp := gp[i] - gp[par] + off
	P[i] = P[par] + Q[par] * lp
	sk.set_bone_pose_position(i, lp)
	sk.set_bone_pose_rotation(i, Q[par].inverse() * q)


func _pose() -> void:
	var bob := float(g["bob"]) * sin(TAU * (ph * float(g["hb"]) - float(g["bp"])))
	var pit := float(g["pitch"]) * sin(TAU * (ph - float(g["pp"])))       # + frente sobe
	var breath := sin(t * 1.9) * 0.003 if gait == "parado" else 0.0
	var air := 0.0
	var basc := 0.0
	if ju >= -0.25 and ju < 1.25 and ju != -1.0:
		air = smoothstep(-0.16, 0.06, ju) * (1.0 - smoothstep(0.96, 1.14, ju))
		pit = lerpf(pit, 0.0, air)
		pit += 21.0 * smoothstep(-0.22, 0.02, ju) * (1.0 - smoothstep(0.10, 0.62, ju)) - 21.0 * smoothstep(0.42, 0.90, ju) * (1.0 - smoothstep(0.98, 1.22, ju))
		basc = sin(PI * clampf(ju, 0.0, 1.0))
		bob = lerpf(bob, 0.0, air)
	var low := 0.030 * coll + 0.02 * clampf((v - 3.0) / 6.0, 0.0, 1.0)
	var yb := bend * 0.33
	var q0 := Quaternion(Vector3.UP, deg_to_rad(-yb)) * _px(-pit - coll * 4.0 - basc * 5.0)
	# gira em volta do meio do corpo, não da garupa
	var piv := Vector3(0, 1.30, -0.05)
	var off := piv + q0 * (gp[GARUPA] - piv) - gp[GARUPA] + Vector3(0, bob - low + jh + breath, 0)
	_bn(GARUPA, q0, off)
	var gallop := float(g["pitch"]) / 5.0
	var flex := (sin(TAU * (ph - 0.72)) * 4.0 * gallop) * (1.0 - air) + basc * 5.0
	_bn(LOMBO, Quaternion(Vector3.UP, deg_to_rad(0.0)) * _px(-pit + flex * 0.5))
	_bn(PEITO, Quaternion(Vector3.UP, deg_to_rad(yb)) * _px(-pit + flex + coll * 1.5))
	# pescoço compensa o balanço e estica no salto; reunido, arqueia com a nuca no alto
	var nod := sin(TAU * (ph * (2.0 if g["hb"] > 1.5 else 1.0) - 0.35)) * (3.4 if gait == "passo" else 1.5 + 3.0 * gallop)
	var nk := float(g["neck"]) + look - basc * 20.0 + pit * 0.55 * (1.0 - air) + nod - air * 4.0
	var hb := bend * 0.5
	_bn(PESCOCO1, Quaternion(Vector3.UP, deg_to_rad(yb + hb * 0.4)) * _px(-nk * 0.75 - coll * 7.0))
	_bn(PESCOCO2, Quaternion(Vector3.UP, deg_to_rad(yb + hb * 0.8)) * _px(-nk * 0.95 + coll * 9.0))
	_bn(CABECA, Quaternion(Vector3.UP, deg_to_rad(yb + hb)) * _px(-nk * 0.35 + coll * 21.0 - nod * 0.5 - basc * 6.0))
	for i in 4:
		_leg(i, air)
	var sw := sin(TAU * ph) * (5.0 if gait != "parado" else 0.0) + sin(t * 0.9) * 3.0
	var fly := clampf(v / 9.0, 0.0, 1.0) * 26.0 + air * 16.0 - bob * 90.0
	_bn(CAUDA1, Q[GARUPA] * _px(fly * 0.8 + 4.0) * Quaternion(Vector3.BACK, deg_to_rad(sw)))
	_bn(CAUDA2, Q[GARUPA] * _px(fly * 1.1) * Quaternion(Vector3.BACK, deg_to_rad(sw * 1.8)))
	_bn(CAUDA3, Q[GARUPA] * _px(fly * 0.9 - bob * 120.0) * Quaternion(Vector3.BACK, deg_to_rad(sw * 2.4)))


## i: 0 frente esquerda, 1 frente direita, 2 trás esquerda, 3 trás direita.
func _leg(i: int, air: float) -> void:
	var front := i < 2
	var b0: int = [BRACO_E, BRACO_D, COXA_E, COXA_D][i]
	var duty := float(g["duty"])
	var f := fposmod(ph - float(g["off"][i]), 1.0)
	var T := float(g["T"])
	var a := clampf(v * T * duty * 0.5, -0.62, 0.62)
	var as_ := clampf(vs * T * duty * 0.5, -0.24, 0.24)
	var ar := clampf(turn * T * duty * 0.5, -0.5, 0.5)
	var home := Vector3(0.155 * (1.0 if i % 2 == 0 else -1.0), 0, 0.60 if front else -0.70)
	home.z += (0.02 if front else 0.05) * clampf(v / 6.0, 0.0, 1.0) + (0.10 * coll if not front else 0.0)
	home.x *= 1.0 - 0.35 * clampf(v / 9.0, 0.0, 1.0)
	var lift := float(g["lf"] if front else g["lt"])
	var tg := home
	var fold := 0.0                    # quanto a perna está recolhida
	var pas := 22.0                    # ângulo da quartela
	if f < duty or duty >= 0.999:
		var u := f / duty if duty < 0.999 else 0.5
		tg.z += lerpf(a, -a, u)
		tg.x += lerpf(as_, -as_, u)
		tg = tg.rotated(Vector3.UP, lerpf(ar, -ar, u))
		var load_ := sin(PI * u) * clampf(0.3 + v * 0.10, 0.0, 1.0) if duty < 0.999 else 0.0
		var heel := smoothstep(0.74, 1.0, u) if duty < 0.999 else 0.0
		pas = 22.0 + 20.0 * load_ - 34.0 * heel * clampf(absf(a) * 3.0, 0.0, 1.0)
		tg.y = 0.05 * heel * clampf(absf(a) * 3.0, 0.0, 1.0)
	else:
		var u := (f - duty) / (1.0 - duty)
		var e := u * u * (3.0 - 2.0 * u)
		e = lerpf(e, u, 0.25)
		tg.z += lerpf(-a, a, e)
		# no fim do balanço o casco passa do ponto e volta para pousar
		tg.z += sin(PI * smoothstep(0.55, 1.0, u)) * 0.10 * clampf(v / 5.0, 0.0, 1.0)
		tg.x += lerpf(-as_, as_, e)
		tg = tg.rotated(Vector3.UP, lerpf(-ar, ar, e))
		var arc := pow(sin(PI * pow(u, 0.80)), 1.15)
		fold = arc * clampf(lift / 0.34, 0.0, 1.3)
		tg.y = lift * arc + 0.05 * (1.0 - smoothstep(0.0, 0.25, u)) * clampf(absf(a) * 3.0, 0.0, 1.0)
		pas = lerpf(lerpf(-12.0, 24.0, smoothstep(0.45, 0.95, u)), -58.0, clampf(arc * (1.0 - smoothstep(0.45, 0.95, u)) * (0.5 + lift * 2.0), 0.0, 1.0))
	# ponto de cima da perna depois do corpo posado; a espádua desliza com o passo
	var par := int(_bones[b0]["pai"])
	var off := Vector3.ZERO
	var reach := tg.z - home.z
	if front:
		off = Vector3(0, 0.05 * fold * (1.0 - air), clampf(reach, -0.4, 0.5) * 0.22)
	var S := P[par] + Q[par] * (gp[b0] - gp[par] + off)
	var l0 := gp[b0 + 1].distance_to(gp[b0])
	var l1 := gp[b0 + 2].distance_to(gp[b0 + 1])
	var l2 := gp[b0 + 3].distance_to(gp[b0 + 2])
	var hoof := Vector3(gp[b0 + 3].x, 0.0, 0.62 if front else -0.69) - gp[b0 + 3]
	var l3 := hoof.length()
	var r0 := _an(gp[b0 + 1] - gp[b0])
	var r1 := _an(gp[b0 + 2] - gp[b0 + 1])
	var r2 := _an(gp[b0 + 3] - gp[b0 + 2])
	var r3 := _an(hoof)
	# inclinação lateral: leva o plano da perna até o casco
	var roll := atan2(tg.x - (S.x + (gp[b0 + 3].x - gp[b0].x)), maxf(S.y - tg.y, 0.4))
	roll *= 1.0 - air
	var p3 := deg_to_rad(pas)
	var sag := func(an: float) -> Vector2: return Vector2(sin(an), -cos(an))      # (z, y)
	var s2 := Vector2(S.z, S.y)
	var fet := Vector2(tg.z, tg.y) - (sag.call(p3) as Vector2) * l3
	var swing := atan2(tg.z - S.z - (0.10 if front else -0.11), S.y - tg.y)
	var a0 := r0 + (swing * 0.42 + fold * 0.42 if front else swing * 0.50 + fold * 0.46)
	var a1 := 0.0
	var a2 := 0.0
	for it in 4:
		var e2: Vector2 = s2 + (sag.call(a0) as Vector2) * l0
		var d := fet - e2
		var D := d.length()
		var mx := (l1 + l2) * 0.998
		if D > mx and it < 3:
			# não alcança: o osso de cima gira na direção do casco
			var want := atan2(fet.x - s2.x, s2.y - fet.y)
			a0 = lerp_angle(a0, want, 0.35)
			continue
		D = clampf(D, absf(l1 - l2) + 0.02, mx)
		var base := atan2(d.x, -d.y)
		var c1 := acos(clampf((l1 * l1 + D * D - l2 * l2) / (2.0 * l1 * D), -1.0, 1.0))
		var c2 := acos(clampf((l2 * l2 + D * D - l1 * l1) / (2.0 * l2 * D), -1.0, 1.0))
		# joelho dobra para a frente, jarrete para trás
		if front:
			a1 = base + c1
			a2 = base - c2
		else:
			a1 = base - c1
			a2 = base + c2
		break
	if air > 0.0:
		var u := clampf(ju, -0.2, 1.2)
		var pit := -rad_to_deg((Q[par] as Quaternion).get_euler().x)
		var j: Array
		if front:
			var w := smoothstep(-0.14, 0.16, u) * (1.0 - smoothstep(0.60, 0.94, u)) * tuck_f
			# encolhida: antebraço na horizontal, canela dobrada; chegada: estendida para a frente
			var up_ := [38.0 + pit * 0.3, 88.0 + pit * 0.4, -62.0, -92.0]
			var dn := [16.0, 20.0, 18.0, 34.0]
			if u < 0.3:
				dn = [6.0, 24.0, -20.0, -30.0]
			j = []
			for k in 4:
				j.append(lerpf(dn[k], up_[k], w))
		else:
			var w := smoothstep(0.22, 0.58, u) * (1.0 - smoothstep(0.90, 1.16, u)) * tuck_t
			var back := [2.0, -40.0, -26.0, -48.0]
			var up_ := [58.0, -66.0, -8.0 , -60.0]
			if u > 0.75:
				back = [36.0, -30.0, 14.0, 20.0]
			j = []
			for k in 4:
				j.append(lerpf(back[k], up_[k], w))
		a0 = lerp_angle(a0, deg_to_rad(j[0]), air)
		a1 = lerp_angle(a1, deg_to_rad(j[1]), air)
		a2 = lerp_angle(a2, deg_to_rad(j[2]), air)
		p3 = lerp_angle(p3, deg_to_rad(j[3]), air)
	var yaw := Quaternion(Vector3.UP, (Q[par] as Quaternion).get_euler().y)
	var R := yaw * Quaternion(Vector3.BACK, roll)
	_bn(b0, R * Quaternion(Vector3.RIGHT, r0 - a0), off)
	_bn(b0 + 1, R * Quaternion(Vector3.RIGHT, r1 - a1))
	_bn(b0 + 2, R * Quaternion(Vector3.RIGHT, r2 - a2))
	_bn(b0 + 3, R * Quaternion(Vector3.RIGHT, r3 - p3))
	hoofs[i] = P[b0 + 3] + Q[b0 + 3] * hoof


# ------------------------------------------------------------------ cavaleiro

## Assento da sela no espaço do cavalo (origem no fundo do assento, com a inclinação do dorso).
func seat() -> Transform3D:
	if sk == null:
		return Transform3D(Basis.IDENTITY, Vector3(0, 1.67 + jh, 0.0))
	var q := Q[LOMBO].slerp(Q[PEITO], 0.55)
	return Transform3D(Basis(q), P[PEITO] + Q[PEITO] * (Vector3(0, 1.672, 0.02) - gp[PEITO]))


func at_chest(p: Vector3) -> Vector3:
	return P[PEITO] + Q[PEITO] * (p - gp[PEITO])


## Põe o cavaleiro na sela. mode: 0 sentado, 1 suspenso (galope de salto); fold dobra o tronco sobre o pescoço.
## Reação do cavaleiro ao fim da prova: {t, nota}. A mão direita larga a rédea para o punho no ar e para afagar o pescoço do cavalo.
var gesto: Dictionary = {}


func _afaga(a: Athlete, r: Dictionary, inv: Transform3D) -> bool:
	var t := float(gesto["t"])
	var nota := float(gesto["nota"])
	var ini := 0.4
	if nota >= 0.7:
		Reage.punho_no_ar(a, r, 1, t, 0.2, 1.5)
		ini = 2.2
	elif nota <= -0.3:
		Reage.desanimo(r, t, 0.2)
		ini = 1.0
	var w := smoothstep(ini, ini + 0.6, t)
	if w > 0.0:
		var bate := 0.5 + 0.5 * sin((t - ini) * 11.0) * (1.0 - smoothstep(ini + 3.0, ini + 3.6, t))
		var onde := inv * (P[PESCOCO1] + Q[PESCOCO1] * (Vector3(-0.135 - 0.05 * bate, 1.66, 0.74) - gp[PESCOCO1]))
		r["rot"] = (r["rot"] as Vector3) + Vector3(13.0 * w, 0, 0)
		r["spine"] = (r["spine"] as Vector3) + Vector3(9.0 * w, 0, 0)
		r["hr"] = (r["hr"] as Vector3).lerp(onde, w)
		r["hrf"] = (r["hrf"] as Vector3).lerp(Vector3(0.1, -0.35, 1), w)
		r["hrn"] = (r["hrn"] as Vector3).lerp(Vector3(1, -0.15, 0), w)
		a.grip[1] = lerpf(a.grip[1], 0.08, w)
	return t > 0.45 if nota >= 0.7 else w > 0.4


func ride(a: Athlete, mode := 0.0, fold := 0.0, give := 0.0, post := 0.0) -> void:
	if sk == null or not Sport.draw_anim:
		return
	var s := seat()
	# o cavaleiro fica quase a prumo: absorve parte da inclinação do cavalo
	var pit := s.basis.get_euler().x
	var up := Basis(Vector3.UP, s.basis.get_euler().y) * Basis(Vector3.RIGHT, pit * 0.35)
	var k := a.hip_h / 0.95
	# No salto o loro é curto: joelho dobrado perto de 115°, quadril atrás do estribo e pouco acima da sela.
	var seat_h := lerpf(0.085, 0.185 + 0.05 * fold, mode) + post
	var hip := Vector3(0, seat_h, lerpf(-0.06, -0.15 - fold * 0.13, mode))
	var o := s.origin
	a.transform = Transform3D(up, o + up * (hip - Vector3(0, 0.95 * k, 0)))
	var inv := a.transform.affine_inverse()
	var r := {"hip": Vector3(0, 0.95 * k, 0), "rot": Vector3(lerpf(-4.0, 16.0, mode) + fold * 22.0, 0, 0), "spine": Vector3(lerpf(3.0, 20.0, mode) + fold * 26.0, 0, 0),
		"head": Vector3(lerpf(0.0, -30.0, mode) - fold * 34.0, 0, 0)}
	for i in 2:
		var x := 1.0 if i == 0 else -1.0
		var n := "l" if i == 0 else "r"
		# estribo: tornozelo junto da cilha, calcanhar baixo
		var ft := inv * at_chest(Vector3(0.345 * x, lerpf(0.98, 1.17, mode), lerpf(0.10, 0.13, mode)))
		r["f" + n] = ft
		r["f" + n + "p"] = Vector3(x * 0.75, 0.25, 1.0)
		r["f" + n + "f"] = (Vector3(x * 0.22, 0.12, 1.0)).normalized()
		var hd := inv * (at_chest(Vector3(0.09 * x, lerpf(1.83, 1.80, mode), lerpf(0.36, 0.43, mode))).lerp(P[PESCOCO1] + Q[PESCOCO1] * (Vector3(0.10 * x, 1.76, 0.86) - gp[PESCOCO1]), maxf(give, fold)))
		r["h" + n] = hd
		r["h" + n + "p"] = Vector3(x * 0.55, -0.7, -0.6)
		r["h" + n + "f"] = Vector3(-x * 0.25, -0.1, 1.0)
		r["h" + n + "n"] = Vector3(-x, 0, 0)
	a.grip = [0.9, 0.9]
	var livre := _afaga(a, r, inv) if not gesto.is_empty() else false
	a.set_rig(r, 0.0)
	_reins(a, livre)


## solta: a mão direita está livre e a esquerda segura as duas rédeas.
func _reins(a: Athlete, solta := false) -> void:
	_im.clear_surfaces()
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for s in 2:
		var x := 1.0 if s == 0 else -1.0
		var bit := P[CABECA] + Q[CABECA] * (Vector3(0.070 * x, 1.545, 1.475) - gp[CABECA])
		var m := 0 if solta else s
		var h := a.transform * (a.sk.get_bone_global_pose(Bn.MAO_E if m == 0 else Bn.MAO_D) * a.palm_local(m))
		var prev := bit
		for i in range(1, 9):
			var u := i / 8.0
			var p := bit.lerp(h, u) + Vector3(x * 0.05 * sin(PI * u), -0.035 * sin(PI * u), 0)
			var w := Vector3(0, 0.008, 0)
			for q: Vector3 in [prev - w, prev + w, p + w, prev - w, p + w, p - w]:
				_im.surface_set_normal(Vector3(x, 0.3, 0).normalized())
				_im.surface_add_vertex(q)
			prev = p
		# loro: da barra da sela, por baixo da coxa, até o olhal do estribo
		var alto := at_chest(Vector3(0.262 * x, 1.555, 0.055))
		var olho := a.transform * (a.sk.get_bone_global_pose(Bn.PE_E if s == 0 else Bn.PE_D) * _olhal(a, s))
		var larg := P[PEITO].direction_to(P[PEITO] + Q[PEITO] * Vector3.BACK) * 0.0135
		var ant := alto
		for i in range(1, 7):
			var u := i / 6.0
			var p := alto.lerp(olho, u) + Q[PEITO] * Vector3(x * 0.030 * sin(PI * u), 0, 0)
			for q: Vector3 in [ant - larg, ant + larg, p + larg, ant - larg, p + larg, p - larg]:
				_im.surface_set_normal(Vector3(x, 0.15, 0).normalized())
				_im.surface_add_vertex(q)
			ant = p
	_im.surface_end()


## Olhal do estribo no espaço do osso do pé.
static func _olhal(a: Athlete, s: int) -> Vector3:
	var pe: Vector3 = a.gp[Bn.PE_E if s == 0 else Bn.PE_D]
	return Vector3(0, 0.150 - pe.y, 0.083)


## Estribo de aço no pé: arco sobre a gáspea, piso de borracha sob o metatarso e olhal do loro.
static func estribos(a: Athlete) -> void:
	for s in 2:
		var pe: Vector3 = a.gp[Bn.PE_E if s == 0 else Bn.PE_D]
		var b := Build.new()
		b.color(Color("#c4c8ce"), 0.22).mat("polido")
		var o := Vector3(0, -pe.y - 0.004, 0.083)
		var arco: Array = []
		for i in 13:
			var g := lerpf(-0.42, PI + 0.42, i / 12.0)
			arco.append(o + Vector3(cos(g) * 0.063, 0.063 + sin(g) * (0.072 if sin(g) > 0.0 else 0.13), 0))
		b.tube(arco, 0.0062, 8)
		b.box(o + Vector3(0, 0.150, 0), Vector3(0.038, 0.022, 0.012))
		b.box(o + Vector3(0, 0.003, 0), Vector3(0.126, 0.007, 0.046))
		b.color(Color("#17181a"), 0.85).mat("borracha")
		b.box(o + Vector3(0, 0.0085, 0), Vector3(0.104, 0.005, 0.036))
		a.attach(Bn.PE_E if s == 0 else Bn.PE_D, b.node())
