class_name Impacto
extends Node3D
## Corpo e pé contra o chão, em qualquer prova: quem cai levanta pedaços do piso, o tombo tem som no lugar dele e a
## câmera sente a pancada. O chute no chão da freada e do salto solta grama, terra ou borracha.
## Só imagem e som: lê a pose pronta, tem sorteio próprio e não muda resultado.
## O vôlei de praia tem a areia dele (Sand) e as lutas de tatame têm a almofada (MatContact).

const LIMITE := 420                # pedaços no ar ao mesmo tempo
const NUVENS := 40
# Piso de cada modalidade. O que não está aqui não solta nada (skate, pista de terra e ginástica têm a poeira deles).
const PISOS := {
	"futebol": "grama", "rugby": "grama", "flag": "grama", "lacrosse": "grama", "hoquei": "sintetico", "cricket": "grama",
	"beisebol": "terra", "softbol": "terra", "basquete": "quadra", "handebol": "quadra", "volei": "quadra", "badminton": "quadra",
	"squash": "quadra", "atletismo": "borracha", "tenis": "quadra",
}
const MUDOS := ["atletismo", "rugby"]      # já tocam a própria queda
# Cores dos pedaços, quantos saem numa pancada cheia, tamanho em metros, e cor e opacidade da nuvem.
const TIPOS := {
	"grama": [["#4c6b2c", "#6d8a3c", "#5a4326", "#3d5524"], 46, 0.016, Color("#8f8a63"), 0.10],
	"sintetico": [["#dfeef4", "#c8e2ec"], 34, 0.010, Color("#d8ebf2"), 0.10],
	"terra": [["#8a5a36", "#a06c42", "#6f4629"], 60, 0.013, Color("#b48a60"), 0.34],
	"areia": [["#dcc28e", "#c9ab74", "#efdcb0"], 90, 0.008, Color("#e2cfa4"), 0.16],
	"quadra": [["#e8f1f6"], 9, 0.007, Color("#d8d8d8"), 0.0],
	"borracha": [["#5c2a22", "#2b2b2e"], 10, 0.007, Color("#b9a59c"), 0.05],
}

var piso := ""
var _r := RandomNumberGenerator.new()
var _mm: MultiMesh
var _p: Array[Vector3] = []
var _v: Array[Vector3] = []
var _s: Array[float] = []
var _g: Array[float] = []            # giro de cada pedaço
var _nv: MultiMesh
var _n: Array = []                   # nuvens: [lugar, velocidade, idade, duração, tamanho, opacidade]
var _t := {}                         # atleta: estado do contato
var _chuva := 0.0
var _wet: Array[float] = []


static func piso_de(ev: Dictionary) -> String:
	var tipo := str((ev.get("p", {}) as Dictionary).get("modalidade", ""))
	if tipo in ["areia", "futsal"]:
		return "areia" if tipo == "areia" else "quadra"
	return str(PISOS.get(str(ev.get("forte", "")), ""))


func _init() -> void:
	name = "Impacto"
	_r.seed = 90217
	set_meta("sem_replay", true)


func monta(tipo: String) -> void:
	piso = tipo
	var d: Array = TIPOS[tipo]
	var folha := BoxMesh.new()
	folha.size = Vector3(0.34, 1.0, 0.14) if tipo == "grama" else Vector3(0.8, 0.8, 0.8)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.25 if tipo in ["quadra", "sintetico"] else 0.92
	folha.material = mat
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_colors = true
	_mm.mesh = folha
	_mm.instance_count = LIMITE
	_mm.visible_instance_count = 0
	for i in LIMITE:
		var c := Color(str(d[0][i % (d[0] as Array).size()]))
		_mm.set_instance_color(i, c.darkened(_r.randf() * 0.22).srgb_to_linear())
	_no(_mm)
	if float(d[4]) <= 0.0:
		return
	var q := QuadMesh.new()
	var fumo := ShaderMaterial.new()
	fumo.shader = preload("res://assets/shaders/nuvem_chao.gdshader")
	fumo.set_shader_parameter("cor", d[3])
	q.material = fumo
	_nv = MultiMesh.new()
	_nv.transform_format = MultiMesh.TRANSFORM_3D
	_nv.use_custom_data = true
	_nv.mesh = q
	_nv.instance_count = NUVENS
	_nv.visible_instance_count = 0
	_no(_nv)


func _no(m: MultiMesh) -> void:
	var n := MultiMeshInstance3D.new()
	n.multimesh = m
	n.top_level = true
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.set_meta("sem_replay", true)
	add_child(n)


## Depois da pose de todos: mede quadril, peito e pés e solta o que a pancada pedir.
func passo(s: Sport, dt: float) -> void:
	if dt <= 0.0:
		return
	_chuva = s.rain
	_voa(dt)
	for a: Athlete in s.ath:
		if not is_instance_valid(a) or a.sk == null or not a.is_visible_in_tree():
			continue
		_mede(s, a, dt)


## Apoio real da pose final. Na ponta do pé o tornozelo continua alto.
static func support(a: Athlete, side: int) -> Vector3:
	var toe := a.sole_point(side, true)
	var heel := a.sole_point(side, false)
	return toe if toe.y < heel.y else heel


func _mede(s: Sport, a: Athlete, dt: float) -> void:
	var y0 := 0.0                       # todos estes pisos ficam na altura zero
	var quadril := a.bone_pos(Athlete.Bn.RAIZ)
	var peito := a.bone_pos(Athlete.Bn.PEITO)
	var id := a.get_instance_id()
	if not _t.has(id):
		_t[id] = {"q": quadril, "p": peito, "vq": Vector3.ZERO, "deitado": false, "ar": 0.0, "alto": 0.0, "pausa": 0.0, "v": Vector3.ZERO, "freia": 0.0}
		return
	var t: Dictionary = _t[id]
	var dq: Vector3 = (quadril - (t["q"] as Vector3)) / dt
	var dp: Vector3 = (peito - (t["p"] as Vector3)) / dt
	t["q"] = quadril
	t["p"] = peito
	t["pausa"] = maxf(0.0, float(t["pausa"]) - dt)
	if dq.length() > 24.0 or dp.length() > 26.0:
		t["vq"] = Vector3.ZERO          # mudou de lugar, não caiu
		t["ar"] = 0.0
		t["alto"] = 0.0
		t["v"] = Vector3.ZERO
		return
	var baixo := minf(quadril.y, peito.y) - y0 < 0.30
	var desce := maxf(-(t["vq"] as Vector3).y, -dp.y)
	t["vq"] = dq
	if baixo and not t["deitado"] and float(t["pausa"]) <= 0.0:
		var k := smoothstep(0.9, 4.6, desce) + 0.10 * smoothstep(3.0, 8.0, Vector2(dq.x, dq.z).length())
		if k > 0.06:
			var onde := quadril if quadril.y < peito.y else peito
			solta(Vector3(onde.x, y0, onde.z), Vector3(dq.x, 0, dq.z), k)
			_som(s, a, onde, k)
			t["pausa"] = 0.45
	elif baixo and piso in ["grama", "terra", "areia"]:
		# escorregando deitado: o corpo raspa o chão
		var arrasta := Vector2(dq.x, dq.z).length()
		if arrasta > 2.2 and _r.randf() < dt * 26.0:
			solta(Vector3(quadril.x, y0, quadril.z), Vector3(dq.x, 0, dq.z), 0.05 + 0.02 * arrasta)
	t["deitado"] = baixo
	# pés: aterrissagem e freada
	var left := support(a, 0)
	var right := support(a, 1)
	var perto := left if left.y < right.y else right
	var sola := perto.y - y0
	if sola > 0.12:
		t["ar"] = float(t["ar"]) + dt
		t["alto"] = maxf(float(t["alto"]), sola)
	elif sola < 0.036:
		if float(t["ar"]) > 0.20 and float(t["alto"]) > 0.24 and not baixo:
			# Aterrissagens amortecidas soltam menos material que quedas duras.
			var mass := Person.Physique.weight_kg(a.spec, a.spec.get("sexo") == "f")
			var landing := float(t["alto"]) * (0.17 + 0.16 * smoothstep(0.7, 4.4, desce)) * sqrt(mass / 75.0)
			solta(Vector3(perto.x, y0, perto.z), Vector3(dq.x, 0, dq.z), clampf(landing, 0.05, 0.30))
			if piso == "quadra":
				Sfx.em("passo_madeira", perto, clampf(landing * 2.7, 0.2, 0.7), 0.82)
		t["ar"] = 0.0
		t["alto"] = 0.0
		var plano := Vector3(dq.x, 0, dq.z)
		var antes: Vector3 = t["v"]
		t["freia"] = maxf(0.0, float(t["freia"]) - dt)
		# a velocidade do quadril muda de rumo mais que o normal: o pé de apoio arranca o chão
		var troca := (plano - antes).length() / dt
		if troca > 26.0 and antes.length() > 3.6 and float(t["freia"]) <= 0.0 and not baixo and piso in ["grama", "terra", "areia", "sintetico"]:
			solta(Vector3(perto.x, y0, perto.z), antes, 0.07 + 0.012 * antes.length())
			t["freia"] = 0.35
	t["v"] = (t["v"] as Vector3).lerp(Vector3(dq.x, 0, dq.z), minf(1.0, dt * 9.0))


func _som(s: Sport, a: Athlete, onde: Vector3, k: float) -> void:
	if str(s.ev.get("forte", "")) in MUDOS:
		return
	var peso := clampf(Person.Physique.weight_kg(a.spec, a.spec.get("sexo") == "f") / 80.0, 0.7, 1.4)
	Sfx.em("queda", onde, clampf(k, 0.12, 0.9) * 0.75, {"quadra": 1.12, "areia": 0.72, "grama": 0.86}.get(piso, 0.95) / sqrt(peso))
	if s.cam != null and k > 0.45:
		var perto := 1.0 - smoothstep(6.0, 26.0, s.cam.global_position.distance_to(onde))
		s.cam.shake = maxf(s.cam.shake, 0.30 * k * perto)


## Pedaços do piso e nuvem baixa em `onde`, levados no rumo `v`. k vai de 0 a 1.
func solta(onde: Vector3, v: Vector3, k: float) -> void:
	if Gfx.level < Gfx.MEDIA or Hud.calm or _mm == null:
		return
	var d: Array = TIPOS[piso]
	var n := mini(LIMITE - _p.size(), roundi(float(d[1]) * clampf(k, 0.0, 1.15) * (0.6 if Gfx.level == Gfx.MEDIA else 1.0)))
	var leva := v.limit_length(7.0)
	for i in n:
		var raio := Vector3.FORWARD.rotated(Vector3.UP, _r.randf() * TAU)
		_p.append(onde + raio * _r.randf_range(0.03, 0.26) + Vector3.UP * 0.02)
		_v.append(raio * _r.randf_range(0.3, 1.9) * (0.5 + k) + leva * _r.randf_range(0.10, 0.42) + Vector3.UP * _r.randf_range(0.6, 1.4 + 2.2 * k))
		# No piso molhado, parte dos grãos dá lugar a respingos.
		# A drenagem é maior na areia. O lote e o limite são os mesmos.
		var wet := _chuva * (0.42 if piso in ["areia","terra"] else 1.0)
		var drop := 1.0 if wet > 0.03 and _r.randf() < wet*0.76 else 0.0
		var color := Color("#baccdb") if drop > 0.0 else Color(str(d[0][i % d[0].size()])).darkened(0.18*wet)
		_mm.set_instance_color(_p.size()-1,color.srgb_to_linear())
		_wet.append(drop)
		_s.append(float(d[2]) * _r.randf_range(0.5, 1.5)*(0.54 if drop > 0.0 else 1.0))
		_g.append(_r.randf() * TAU)
	# no molhado não há poeira
	if _nv != null and _n.size() < NUVENS and k > (0.34 if piso in ["grama", "sintetico"] else 0.09) and _chuva < 0.3:
		for i in mini(NUVENS-_n.size(),1 + int(k > 0.4)):
			_n.append([onde + Vector3(_r.randf_range(-0.15, 0.15), 0.10, _r.randf_range(-0.15, 0.15)), leva * 0.16 + Vector3(0, 0.22, 0), 0.0,
				_r.randf_range(0.7, 1.2), 0.42 + 0.75 * k, float(d[4]) * clampf(0.35 + k, 0.0, 1.0)])


func _voa(dt: float) -> void:
	if _mm == null:
		return
	for i in range(_p.size() - 1, -1, -1):
		var v := _v[i]
		_p[i] += v * dt + Vector3.DOWN * (4.905 * dt * dt)
		var drag := (1.12 if _wet[i] > 0.0 else (1.93 if piso=="grama" else 1.45))
		_v[i] = (v + Vector3.DOWN * (9.81 * dt)) * exp(-dt * drag)
		_g[i] += dt * 9.0
		if _p[i].y <= 0.004 and _v[i].y < 0.0:
			for l: Array in [_p, _v, _s, _g, _wet]:
				l[i] = l.back()
				l.pop_back()
	for i in _p.size():
		var b := Basis(Vector3(0.36, 0.8, 0.48), _g[i]) * Basis(Vector3.RIGHT, _g[i] * 0.7)
		if _wet[i] > 0.0:
			var flight := _v[i]
			var axis := Vector3.UP.cross(flight)
			if axis.length_squared() > 0.000001:
				b = Basis(axis.normalized(),Vector3.UP.angle_to(flight))
			b = b * Basis.from_scale(Vector3(0.84,1.0+minf(1.8,flight.length()*0.42),0.84))
		_mm.set_instance_transform(i, Transform3D(b.scaled(Vector3.ONE * _s[i]), _p[i]))
	_mm.visible_instance_count = _p.size()
	if _nv == null:
		return
	for i in range(_n.size() - 1, -1, -1):
		var c: Array = _n[i]
		c[2] = float(c[2]) + dt
		c[0] = (c[0] as Vector3) + (c[1] as Vector3) * dt
		c[1] = (c[1] as Vector3) * exp(-dt * 1.8)
		if float(c[2]) >= float(c[3]):
			_n.remove_at(i)
	for i in _n.size():
		var c: Array = _n[i]
		var u := float(c[2]) / float(c[3])
		var lado := float(c[4]) * lerpf(0.45, 1.35, sqrt(u))
		_nv.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3(lado, lado * 0.62, lado)), c[0]))
		_nv.set_instance_custom_data(i, Color(u, float(c[5]), float(i % 7) / 7.0, 0))
	_nv.visible_instance_count = _n.size()
