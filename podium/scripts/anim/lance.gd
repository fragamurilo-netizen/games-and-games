class_name Lance
extends RefCounted
## Gesto inteiro gravado de um atleta (assets/animacoes/lances.*, gerado por tools/content/gerar_jogo.py): arremesso, bandeja,
## giro, chute, passe. O gesto leva o corpo: o caminho no chão, o giro e a altura do salto vêm da captura, e o jogo só diz para
## onde olhar no instante que importa, onde o corpo precisa estar e quanto falta para ele. O que sobrar entre a captura e o
## pedido é espalhado pela passada, para nenhum pé escorregar de uma vez.

const FPS := 60.0
const COL := 14                    # quadril (3), caminho (2), giro, altura, bola (3), mãos (2), pés (2)

static var meta: Dictionary = {}
static var _q: Array[Quaternion] = []
static var _d := PackedFloat32Array()

var nome := ""
var tronco := false                # só do quadril para cima: as pernas seguem correndo
var mirror := false
var t := 0.0                       # instante do gesto (s da captura)
var de := 0.0
var ate := 0.0
var marco := 0.0                   # instante que importa: soltura, contato
var ritmo := 1.0                   # até o marco
var ritmo2 := 1.0                  # depois do marco
var salto := 1.0                   # altura do salto em relação à captura
var idade := 0.0                   # tempo de jogo desde o começo
var espera := false                # segura o gesto pouco antes do marco (botão ainda apertado)
var _p0 := Vector3.ZERO
var _ult := Vector3.ZERO
var _alvo := Vector3.ZERO          # quanto o caminho da captura precisa se deformar até o marco
var _tem_alvo := false
var _v0 := Vector3.ZERO            # embalo que o corpo trazia e ainda precisa gastar
var _ang := 0.0                    # giro do caminho da captura no mundo
var _yt := 0.0
var _ky := 1.0
var _e0 := 0.0
var _ym := 0.0
var _escala := 1.0


## Acervos de gestos: cada esporte pode trazer o seu, no mesmo formato e com nomes próprios.
const ACERVOS := ["lances", "lances_futebol", "lances_raquete", "lances_prancha"]


static func load_all() -> void:
	if not meta.is_empty():
		return
	Clips.load_all()
	var tudo := {}
	for f: String in ACERVOS:
		var base := "res://assets/animacoes/" + f
		if not FileAccess.file_exists(base + ".json"):
			continue
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(base + ".json"))
		var raw := FileAccess.get_file_as_bytes(base + ".bin")
		var n := int(d["quadros"])
		var q0 := _q.size()
		_q.resize(q0 + n * 21)
		for i in n * 21:
			var o := i * 8
			_q[q0 + i] = Quaternion(raw.decode_s16(o), raw.decode_s16(o + 2), raw.decode_s16(o + 4), raw.decode_s16(o + 6)).normalized()
		_d.append_array(raw.slice(n * 168).to_float32_array())
		for k: String in d["lances"]:
			var m: Dictionary = d["lances"][k]
			m["inicio"] = int(m["inicio"]) + q0 / 21
			tudo[k] = m
	meta = tudo


static func duracao(n: String) -> float:
	load_all()
	return float(meta[n]["duracao"])


static func instante(n: String, k: String) -> float:
	load_all()
	return float(meta[n]["marcos"].get(k, duracao(n)))


## Coluna c do gesto n no instante x.
static func dado(n: String, x: float, c: int) -> float:
	var m: Dictionary = meta[n]
	var f := clampf(x * FPS, 0.0, int(m["quadros"]) - 1.0)
	var i := int(f)
	var a := (int(m["inicio"]) + i) * COL + c
	var b := a + (COL if i < int(m["quadros"]) - 1 else 0)
	return lerpf(_d[a], _d[b], f - i)


static func ponto(n: String, x: float, c: int, espelho := false) -> Vector3:
	var p := Vector3(dado(n, x, c), dado(n, x, c + 1), dado(n, x, c + 2))
	return Vector3(-p.x, p.y, p.z) if espelho else p


static func sample(n: String, x: float, p: Pose, espelho := false) -> void:
	var m: Dictionary = meta[n]
	var f := clampf(x * FPS, 0.0, int(m["quadros"]) - 1.0)
	var i := int(f)
	var u := f - i
	var a := (int(m["inicio"]) + i) * 21
	var b := a + (21 if i < int(m["quadros"]) - 1 else 0)
	var bones := Clips.bones
	if not espelho:
		for k in 21:
			p.q[bones[k]] = _q[a + k].slerp(_q[b + k], u)
	else:
		for k in 21:
			var q := _q[a + k].slerp(_q[b + k], u)
			p.q[Pose.MIRROR[bones[k]]] = Quaternion(q.x, -q.y, -q.z, q.w)
	p.hip = ponto(n, x, 0, espelho)


## Prepara o gesto para o corpo que está em p, virado para yaw e com velocidade v.
## o: de, ate (s da captura) · marco (nome) · em (s de jogo até o marco) · mira (ponto do mundo encarado no marco) ·
## para (onde o corpo está no marco) · salto · mirror · livre (quanto do embalo ainda carrega, 0 a 1)
static func novo(n: String, p: Vector3, yaw: float, v: Vector3, hip: float, o := {}) -> Lance:
	load_all()
	var L := Lance.new()
	L.nome = n
	L.mirror = bool(o.get("mirror", false))
	L.de = float(o.get("de", 0.0))
	L.ate = float(o.get("ate", duracao(n)))
	L.marco = instante(n, str(o.get("marco", "toca" if (meta[n]["marcos"] as Dictionary).has("toca") else "solta")))
	L.ritmo = (L.marco - L.de) / maxf(float(o["em"]), 0.05) if o.has("em") else float(o.get("ritmo", 1.0))
	L.ritmo2 = float(o.get("ritmo2", clampf(L.ritmo, 0.9, 1.15)))
	L.salto = float(o.get("salto", 1.0))
	L.t = L.de
	L.tronco = bool(o.get("tronco", false))
	L._p0 = Vector3(p.x, p.y, p.z)
	L._ult = L._p0
	L._escala = hip
	var sg := -1.0 if L.mirror else 1.0
	var y0 := dado(n, L.de, 5) * sg
	var ym := dado(n, L.marco, 5) * sg
	L._ym = ym
	L._yt = yaw + (ym - y0)
	if o.has("mira"):
		var g: Vector3 = o["mira"]
		var c: Vector3 = o.get("para", p)
		if Vector2(g.x - c.x, g.z - c.z).length() > 0.1:
			# num chute a bola não sai para onde o peito aponta, e sim para onde o pé vai
			L._yt = atan2(g.x - c.x, g.z - c.z) - float(meta[n].get("rumo", 0.0)) * sg
	# quanto do giro da captura cabe no giro que falta; o resto se acerta nos primeiros passos
	var falta := wrapf(L._yt - yaw, -PI, PI)
	var gira := ym - y0
	L._ky = clampf(falta / gira, 0.0, 1.0) if absf(gira) > 0.15 else 1.0
	L._e0 = wrapf(yaw - (L._yt - L._ky * gira), -PI, PI)
	L._ang = L._yt - ym
	var c0 := L._caminho(L.de)
	var cm := L._caminho(L.marco) - c0
	if o.has("para"):
		var to: Vector3 = o["para"]
		var d := Vector3(to.x - p.x, 0, to.z - p.z)
		if cm.length() > 0.5 and d.length() > 0.3:
			# o caminho gravado aponta para o alvo antes de esticar ou encolher
			L._ang += wrapf(atan2(d.x, d.z) - atan2(cm.x, cm.z), -PI, PI)
			c0 = L._caminho(L.de)
			cm = L._caminho(L.marco) - c0
		L._alvo = d - cm
		L._tem_alvo = true
	if bool(o.get("inteiro", false)):
		# giro de corpo inteiro: a frente acompanha o caminho como na captura, sem encurtar a volta
		L._ky = 1.0
		L._yt = L._ang + ym
		L._e0 = wrapf(yaw - (L._ang + y0), -PI, PI)
	# o embalo que o corpo trazia além do que a captura já anda: com alvo entra na curva até ele, sem alvo se gasta sozinho
	var dv := (L._caminho(L.de + 0.05) - c0) / 0.05 * L.ritmo
	L._v0 = (Vector3(v.x, 0, v.z) - dv).limit_length(6.5) * float(o.get("livre", 1.0))
	return L


## Caminho da captura (m, no mundo) até o instante x.
func _caminho(x: float) -> Vector3:
	var r := Vector3(dado(nome, x, 3) * (-1.0 if mirror else 1.0), 0, dado(nome, x, 4)) * _escala
	return Basis(Vector3.UP, _ang) * r


func giro(x: float) -> float:
	var y := dado(nome, x, 5) * (-1.0 if mirror else 1.0)
	var u := smoothstep(0.0, minf(0.30, maxf(marco - de, 0.08)), x - de)
	return _yt + _ky * (y - _ym) + _e0 * (1.0 - u)


func lugar(x: float) -> Vector3:
	var c := _caminho(x) - _caminho(de)
	var u := clampf((x - de) / maxf(marco - de, 0.01), 0.0, 1.0)
	if _tem_alvo:
		var dur := (marco - de) / maxf(ritmo, 0.05)
		return _p0 + c + _alvo * (u * u * (3.0 - 2.0 * u)) + _v0 * dur * u * (1.0 - u) * (1.0 - u)
	var tau := 0.13
	return _p0 + c + _v0 * tau * (1.0 - exp(-idade / tau))


## Quanto o corpo andou desde a última pergunta: o passo se soma ao empurrão de quem encostou nele.
func passo() -> Vector3:
	var q := lugar(t)
	var d := q - _ult
	_ult = q
	return d


func altura(x: float) -> float:
	return dado(nome, x, 6) * _escala * salto


## Centro da bola no espaço do atleta (m).
func bola(x: float) -> Vector3:
	return ponto(nome, x, 7, mirror) * _escala


func maos(x: float) -> Vector2:
	var w := Vector2(dado(nome, x, 10), dado(nome, x, 11))
	return Vector2(w.y, w.x) if mirror else w


func pes(x: float) -> Vector2:
	var w := Vector2(dado(nome, x, 12), dado(nome, x, 13))
	return Vector2(w.y, w.x) if mirror else w


## Anda dt segundos de jogo. Falso quando o gesto terminou.
func anda(dt: float) -> bool:
	idade += dt
	var r := ritmo if t < marco else ritmo2
	if espera and t > marco - 0.10:
		r *= 0.22
	t += dt * r
	return t < ate


## Instante de onde começar para o caminho gravado até o marco medir d metros, entre a e b (s da captura).
static func entrada(n: String, d: float, hip: float, a: float, b: float) -> float:
	load_all()
	var tm := instante(n, "solta")
	var m := Vector2(dado(n, tm, 3), dado(n, tm, 4))
	var x := a
	while x < b and m.distance_to(Vector2(dado(n, x, 3), dado(n, x, 4))) * hip > d:
		x += 1.0 / 30.0
	return x
