class_name Rastro
extends Node3D
## O caminho da bola desenhado no replay, como na transmissão de verdade: a fita nasce no pé, na mão ou na raquete e cresce
## com a imagem, com a sombra do caminho no piso. Também mede o lance (velocidade, distância, altura, ângulo) para o cartão.
##
## Só lê o que o gravador guardou: velocidade e distância são as que aconteceram na prova.

const BAQUE := 4.0                 # m/s: mudança de velocidade, entre duas amostras, que conta como toque na bola
## Esportes em que a fita ajuda a ler o lance. No golfe a prova já tem a sua.
const USA := ["team", "basket", "volley", "racket", "baseball", "cricket"]

var ok := false
var ta := 0.0                      # toque
var tb := 0.0                      # chegada
var de := Vector3.ZERO
var ate := Vector3.ZERO
var kmh := 0.0
var alto := 0.0
var dados: Array = []              # [[título, valor], ...]
var titulo := ""
var _fita: MeshInstance3D
var _som: MeshInstance3D
var _anel: MeshInstance3D


## c: trecho gravado; tm: instante do lance. Devolve um rastro sem nada (ok = false) quando não houve bola em voo.
static func make(s: Sport, c: Dictionary, tm: float) -> Rastro:
	var r := Rastro.new()
	r.name = "Rastro"
	r._monta(s, c, tm)
	return r


func _monta(s: Sport, c: Dictionary, tm: float) -> void:
	if not str(s.ev.get("script", "")) in USA:
		return
	var P := PackedVector3Array()
	var T := PackedFloat32Array()
	for f: Dictionary in c["f"]:
		if f.has("ball") and (T.is_empty() or float(f["t"]) > T[-1] + 1e-4):
			P.append(f["ball"])
			T.append(float(f["t"]))
	if P.size() < 8:
		return
	var V := PackedVector3Array()
	for i in P.size() - 1:
		V.append((P[i + 1] - P[i]) / (T[i + 1] - T[i]))
	# trechos entre toques
	var cortes: Array[int] = [0]
	for i in range(1, V.size()):
		if (V[i] - V[i - 1]).length() > BAQUE and i - cortes[-1] >= 3:
			cortes.append(i)
	cortes.append(V.size())
	var melhor := -1.0
	var ia := 0
	var ib := 0
	for k in cortes.size() - 1:
		var a := cortes[k]
		var b := cortes[k + 1]
		if T[a] > tm + 0.15 or T[b] < tm - 1.6:
			continue
		var v := V[mini(a + 1, b - 1)].length()
		var d := P[a].distance_to(P[b])
		if v < 5.0 or v > 90.0 or d < 2.2:
			continue
		# o voo que decide o lance: rápido, comprido e perto do instante marcado
		var w := v * minf(d, 12.0) / (1.0 + 1.6 * absf(T[b] - tm))
		if w > melhor:
			melhor = w
			ia = a
			ib = b
	if melhor < 0.0:
		return
	ok = true
	ta = T[ia]
	tb = T[ib]
	de = P[ia]
	ate = P[ib]
	for i in range(ia, mini(ia + 4, ib)):
		kmh = maxf(kmh, V[i].length() * 3.6)
	for i in range(ia, ib + 1):
		alto = maxf(alto, P[i].y)
	_mede(s, P.slice(ia, ib + 1), V[mini(ia + 1, ib - 1)])
	var piso := 0.035
	if s.get("kind") == "polo":
		piso = 0.06
	_fita = _tira(P.slice(ia, ib + 1), T.slice(ia, ib + 1), -1.0)
	_som = _tira(P.slice(ia, ib + 1), T.slice(ia, ib + 1), piso)
	_som.material_override.set_shader_parameter("chao", 1.0)
	_som.material_override.set_shader_parameter("largura", 0.055)
	add_child(_som)
	add_child(_fita)
	# anel no piso, sob o toque
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 48:
		for q: Array in [[i, 0.46], [i + 1, 0.46], [i, 0.54], [i, 0.54], [i + 1, 0.46], [i + 1, 0.54]]:
			var an := TAU * int(q[0]) / 48.0
			st.add_vertex(Vector3(cos(an), 0, sin(an)) * float(q[1]))
	_anel = MeshInstance3D.new()
	_anel.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(Hud.GOLD, 0.85)
	_anel.material_override = m
	_anel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_anel.position = Vector3(de.x, piso, de.z)
	_anel.visible = false
	add_child(_anel)


## y < 0: o próprio caminho; senão, a sombra dele nesta altura do piso.
func _tira(P: PackedVector3Array, T: PackedFloat32Array, y: float) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in P.size():
		var d := P[mini(i + 1, P.size() - 1)] - P[maxi(i - 1, 0)]
		var p := P[i]
		if y >= 0.0:
			p.y = y
			d.y = 0.0
		d = d.normalized() if d.length() > 1e-4 else Vector3(0, 0, 1)
		for l in 2:
			st.set_normal(d)
			st.set_uv(Vector2(T[i], float(l)))
			st.add_vertex(p)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 2.0
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/rastro.gdshader")
	m.set_shader_parameter("cor", Hud.GOLD)
	m.set_shader_parameter("cor2", Hud.CORAL)
	m.set_shader_parameter("inicio", T[0])
	m.set_shader_parameter("fim", T[-1])
	mi.material_override = m
	return mi


func _mede(s: Sport, P: PackedVector3Array, v0: Vector3) -> void:
	var plano := func(a: Vector3, b: Vector3) -> float: return Vector2(a.x - b.x, a.z - b.z).length()
	var vel := ["VELOCIDADE", "%d km/h" % roundi(kmh)]
	if s is Basket:
		var g := _alvo(s)
		var ang := rad_to_deg(atan2(v0.y, Vector2(v0.x, v0.z).length()))
		if alto > 3.1 and ang > 20.0:
			titulo = "ARREMESSO"
			dados = [["DISTÂNCIA", "%s m" % Sport.num(plano.call(de, g), 1)], ["ÂNGULO", "%d°" % roundi(ang)], ["ALTURA DA BOLA", "%s m" % Sport.num(alto, 1)]]
		else:
			titulo = "PASSE"
			dados = [vel, ["DISTÂNCIA", "%s m" % Sport.num(plano.call(de, ate), 1)]]
	elif s is TeamSport:
		var g := _alvo(s)
		var perto: bool = plano.call(ate, g) < 5.0 and plano.call(de, g) < 45.0
		if str(s.get("kind")) in ["rugby", "flag"]:
			titulo = "PASSE"
			dados = [vel, ["DISTÂNCIA", "%s m" % Sport.num(plano.call(de, ate), 1)]]
		elif perto:
			titulo = "CABECEIO" if de.y > 1.45 and s.get("kind") == "futebol" else "FINALIZAÇÃO"
			dados = [vel, ["DISTÂNCIA DO GOL", "%s m" % Sport.num(plano.call(de, g), 1)]]
		else:
			titulo = "PASSE"
			dados = [vel, ["DISTÂNCIA", "%s m" % Sport.num(plano.call(de, ate), 1)]]
	elif s is Volley:
		var saque := absf(de.z) > 7.0
		titulo = "SAQUE" if saque else ("ATAQUE" if de.y > 2.1 and v0.y < 2.5 else "TOQUE")
		dados = [vel, ["ALTURA DO CONTATO", "%s m" % Sport.num(de.y, 2)]]
	else:
		titulo = {"racket": "GOLPE", "baseball": "BOLA", "cricket": "BOLA"}.get(str(s.ev.get("script", "")), "BOLA")
		dados = [vel]


## Meta para onde a bola foi.
func _alvo(s: Sport) -> Vector3:
	var a: Vector3 = s.call("goal_of", 0)
	var b: Vector3 = s.call("goal_of", 1)
	return a if ate.distance_squared_to(a) < ate.distance_squared_to(b) else b


## Mostra o caminho até o instante t do trecho.
func mostra(t: float, ligado: bool) -> void:
	visible = ok and ligado
	if not visible:
		return
	var k := 1.0 - smoothstep(tb + 0.55, tb + 0.95, t)
	for m: MeshInstance3D in [_fita, _som]:
		m.material_override.set_shader_parameter("agora", t)
		m.material_override.set_shader_parameter("some", k)
	_anel.visible = t >= ta - 0.02 and k > 0.0
	(_anel.material_override as StandardMaterial3D).albedo_color.a = 0.85 * k
	var c := smoothstep(ta - 0.02, ta + 0.12, t)
	_anel.scale = Vector3.ONE * lerpf(1.6, 1.0, c)
