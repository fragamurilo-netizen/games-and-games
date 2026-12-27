class_name Encontro
extends RefCounted
## Duas pessoas que se encontram: abraço com tapinhas nas costas, toque de mãos no alto, soquinho, aperto de mão com a outra mão no
## ombro, reverência, consolo e a mão que levanta quem está sentado. As mãos chegam ao corpo do outro como ele está neste quadro, então
## o contato vale para qualquer altura e largura. Só mexe na imagem.
## Uso: var e := Encontro.new(a, b, tipo); a cada quadro, e.passo(dt); quando passo devolve falso, os dois já estão soltos.

const DURA := {"abraco": 3.0, "toque": 1.5, "soquinho": 1.35, "aperto": 2.2, "reverencia": 2.3, "consolo": 3.4, "ombros": 2.8}
## Distância entre os dois eixos do corpo, em alturas de quadril (0,95 m = 1).
const VAO := {"abraco": 0.335, "toque": 0.88, "soquinho": 0.92, "aperto": 0.67, "reverencia": 1.35, "consolo": 0.60, "ombros": 0.52}
const CURVAM := ["JPN", "KOR", "PRK", "TPE", "HKG", "CHN", "VIE", "MGL"]
const PALMAS := ["IND", "NEP", "THA", "CAM", "LAO", "SRI", "MYA", "BHU", "INA"]

var a: Athlete
var b: Athlete
var tipo := "aperto"
var t := 0.0
var dur := 2.2
var bateu := false
var _lado := 1.0                   # para que lado as cabeças passam no abraço


func _init(p_a: Athlete, p_b: Athlete, p_tipo := "") -> void:
	a = p_a
	b = p_b
	tipo = p_tipo if p_tipo != "" else escolhe(a.info, b.info)
	dur = float(DURA.get(tipo, 2.2))
	_lado = 1.0 if int(a.info.get("semente", 0)) % 2 == 0 else -1.0
	for q: Athlete in [a, b]:
		q.emote("")
		if tipo == "reverencia":
			q.emote("namaste" if str(q.info.get("pais", "")) in PALMAS else "reverencia")
	a.glance_at(b, dur * 0.8)
	b.glance_at(a, dur * 0.8)


## O cumprimento sai do jeito dos dois: quem é efusivo abraça, quem é contido aperta a mão, e quem vem de onde se cumprimenta
## curvando o corpo faz isso.
static func escolhe(p: Dictionary, q: Dictionary, intimos := false) -> String:
	var paises := [str(p.get("pais", "")), str(q.get("pais", ""))]
	if not intimos and (paises[0] in CURVAM and paises[1] in CURVAM or paises[0] in PALMAS and paises[1] in PALMAS):
		return "reverencia"
	var calor := 0.0
	for r: Dictionary in [p, q]:
		calor += float({"emotivo": 1.0, "showman": 0.8, "brincalhao": 0.7, "explosivo": 0.5, "calmo": 0.2, "focado": -0.2, "timido": -0.3, "frio": -0.8}.get(str(r.get("traco", "")), 0.0))
	if intimos:
		calor += 0.8
	if calor > 0.75:
		return "abraco"
	if calor > 0.1:
		return ["toque", "abraco", "aperto"][posmod(int(p.get("semente", 0)) + int(q.get("semente", 0)), 3)]
	return ["aperto", "soquinho", "aperto"][posmod(int(p.get("semente", 0)) + int(q.get("semente", 0)), 3)]


## Onde o corpo de quem chega precisa parar para o contato dar certo.
static func vao(p_tipo: String, a: Athlete, b: Athlete) -> float:
	return float(VAO.get(p_tipo, 0.8)) * (a.hip_h + b.hip_h) * 0.5 / 0.95 + (_peito(a) + _peito(b) - 0.29 if p_tipo == "abraco" else 0.0)


static func _peito(q: Athlete) -> float:
	return float(q.body.get("L", {}).get("chest", 0.145 * q.hip_h / 0.95))


static func olha(q: Athlete, p: Vector3) -> void:
	var v := p - q.global_position
	if Vector2(v.x, v.z).length() > 0.05:
		q.global_rotation = Vector3(0, atan2(v.x, v.z), 0)


func passo(dt: float) -> bool:
	t += dt
	if not is_instance_valid(a) or not is_instance_valid(b):
		return false
	if t >= dur:
		solta()
		return false
	var w := smoothstep(0.0, 0.32, t) * (1.0 - smoothstep(dur - 0.38, dur, t))
	match tipo:
		"abraco":
			_abraco(w)
		"toque", "soquinho":
			_bate(w)
		"aperto":
			_aperto(w)
		"consolo":
			_consolo(w)
		"ombros":
			_ombros(w)
	return true


func solta() -> void:
	for q: Athlete in [a, b]:
		if not is_instance_valid(q):
			continue
		q.ik.erase("mao_e")
		q.ik.erase("mao_d")
		for o: int in [Athlete.Bn.COLUNA, Athlete.Bn.PEITO, Athlete.Bn.PESCOCO]:
			q.layers.erase(o)
		if tipo == "reverencia" or tipo == "consolo":
			q.emote("")


func _mao(q: Athlete, s: int, pos: Vector3, w: float, polo: Vector3, dedos: Vector3, palma: Vector3) -> void:
	if q.held[s]:
		return
	var inv := q.global_transform.affine_inverse()
	q.ik["mao_e" if s == 0 else "mao_d"] = {"pos": inv * pos, "w": w, "polo": polo, "dedos": inv.basis * dedos, "palma": inv.basis * palma}


## Um braço por cima do ombro, o outro por baixo, cabeças lado a lado, e a mão de cima dá tapinhas.
func _abraco(w: float) -> void:
	var aperta := smoothstep(0.25, 0.75, t) * (1.0 - smoothstep(dur - 0.6, dur - 0.1, t))
	var balanca := sin(t * 2.6) * aperta
	for i in 2:
		var q := a if i == 0 else b
		var o := b if i == 0 else a
		var u := q.hip_h / 0.95
		var fr := (q.global_basis.z).normalized()
		var esq := (q.global_basis.x).normalized()
		var costas := o.bone_pos(Athlete.Bn.PEITO) + fr * (_peito(o) * 0.60 + 0.012)
		# a mão direita passa por cima do ombro esquerdo do outro; a esquerda, por baixo do braço direito
		var tap := maxf(0.0, sin((t - 0.7) * 15.0)) * 0.035 * smoothstep(0.6, 0.75, t) * (1.0 - smoothstep(1.7, 1.9, t)) * (1.0 if i == 0 else 0.6)
		var alto := costas + Vector3.UP * 0.075 * u + esq * (0.035 * _lado) + fr * tap
		var baixo := costas - Vector3.UP * 0.135 * u - esq * (0.045 * _lado)
		var cima := 1 if _lado > 0.0 else 0
		_mao(q, cima, alto, w, Vector3(-_lado, 0.10, 0.25), esq * _lado * 0.9 - Vector3.UP * 0.16 + fr * 0.05, -fr)
		_mao(q, 1 - cima, baixo, w, Vector3(_lado, -0.35, 0.10), -esq * _lado * 0.9 + Vector3.UP * 0.25 + fr * 0.1, -fr)
		q.layers[Athlete.Bn.COLUNA] = Vector3(5.0, 0, _lado * 3.0 + 2.2 * balanca * (1.0 if i == 0 else -1.0)) * w
		q.layers[Athlete.Bn.PEITO] = Vector3(3.0, 0, 0) * w
		q.layers[Athlete.Bn.PESCOCO] = Vector3(9.0, -_lado * 17.0, -_lado * 8.0) * w
		if t > 0.45:
			q._glance_left = 0.0
	if t > 0.4 and not bateu:
		bateu = true
		a.feel("emocionado", 0.8, dur - 0.6)
		b.feel("emocionado" if str(b.info.get("traco", "")) in ["emotivo", "timido"] else "feliz", 0.9, dur - 0.6)
		Sfx.em("soco", a.global_position + Vector3.UP * 1.2, 0.10, 1.35)


## Mão espalmada no alto ou punhos fechados na altura do peito: prepara, bate e a mão recua com o choque.
func _bate(w: float) -> void:
	var alto := tipo == "toque"
	var u := (a.hip_h + b.hip_h) * 0.5 / 0.95
	var om := (a.bone_pos(Athlete.Bn.BRACO_D) + b.bone_pos(Athlete.Bn.BRACO_D)) * 0.5
	var meio := Vector3((a.global_position.x + b.global_position.x) * 0.5, om.y + (0.36 if alto else -0.13) * u, (a.global_position.z + b.global_position.z) * 0.5)
	var vai := smoothstep(0.36, 0.56, t)
	var volta := smoothstep(0.62, 0.95, t)
	for q: Athlete in [a, b]:
		var fr := q.global_basis.z.normalized()
		var dir := -q.global_basis.x.normalized()
		var prepara := meio - fr * (0.33 if alto else 0.30) * u + dir * 0.09 + Vector3.UP * (0.02 if alto else -0.07) * u
		var toca := meio - fr * (0.022 if alto else 0.024)
		var recua := meio - fr * 0.20 * u + Vector3.UP * (0.10 if alto else -0.03) * u
		var pos := prepara.lerp(toca, vai).lerp(recua, volta)
		if alto:
			_mao(q, 1, pos, w, Vector3(-0.8, -0.7, -0.25), Vector3.UP + fr * 0.12, fr)
		else:
			_mao(q, 1, pos, w, Vector3(-0.6, -1, -0.3), fr, -Vector3.UP)
			q.grip[1] = lerpf(0.3, 1.0, w)
		q.layers[Athlete.Bn.PEITO] = Vector3(2.0, 10.0 * vai * (1.0 - volta) - 9.0 * (1.0 - vai) * smoothstep(0.0, 0.3, t), 0) * w
	if vai >= 1.0 and not bateu:
		bateu = true
		Sfx.em("soco", meio, 0.32 if alto else 0.16, 1.95 if alto else 1.5)
		a.feel("feliz", 0.8, 1.1)
		b.feel("feliz", 0.8, 1.1)


## Aperto que sobe e desce duas vezes, com a outra mão no braço ou no ombro de quem recebe.
func _aperto(w: float) -> void:
	var u := (a.hip_h + b.hip_h) * 0.5 / 0.95
	var y := maxf(a.global_position.y, b.global_position.y) + 1.05 * u
	var meio := Vector3((a.global_position.x + b.global_position.x) * 0.5, y, (a.global_position.z + b.global_position.z) * 0.5)
	meio.y += 0.034 * sin(maxf(0.0, t - 0.5) * 11.0) * exp(-maxf(0.0, t - 0.5) * 1.3)
	for i in 2:
		var q := a if i == 0 else b
		var o := b if i == 0 else a
		var fr := q.global_basis.z.normalized()
		var esq := q.global_basis.x.normalized()
		_mao(q, 1, meio - fr * 0.018 - esq * 0.012, w, Vector3(-0.55, -1, -0.45), fr + Vector3.UP * 0.10, esq)
		if i == 0:
			var ombro := o.bone_pos(Athlete.Bn.BRACO_D) + Vector3.UP * 0.045 * u - fr * 0.02
			var bw := w * smoothstep(0.45, 0.80, t) * (1.0 - smoothstep(dur - 0.75, dur - 0.4, t))
			ombro += Vector3.UP * 0.018 * maxf(0.0, sin(t * 12.0))
			_mao(q, 0, ombro, bw, Vector3(1, -0.5, -0.1), fr - esq * 0.2, -Vector3.UP)
		q.layers[Athlete.Bn.COLUNA] = Vector3(5.0, 0, 0) * w
	if t > 0.5 and not bateu:
		bateu = true
		a.feel("feliz", 0.6, 1.3)
		b.feel("feliz", 0.6, 1.3)
		a.say(["parabéns grande prova", "você mereceu", "foi demais", "que prova linda"][posmod(int(a.info.get("semente", 0)), 4)])


## a chega ao lado de quem perdeu: mão nas costas, cabeça inclinada, uma palavra baixa.
func _consolo(w: float) -> void:
	var dela := b.global_basis.z.normalized()
	var ombro := b.bone_pos(Athlete.Bn.PEITO) - dela * (_peito(b) * 0.82) + Vector3.UP * 0.075
	var esfrega := Vector3.UP * 0.028 * sin(t * 3.4)
	var s := 0 if a.global_basis.x.dot(ombro - a.global_position) > 0.0 else 1
	var sg := 1.0 if s == 0 else -1.0
	_mao(a, s, ombro + esfrega, w, Vector3(sg, -0.35, 0.0), (ombro - a.bone_pos(Athlete.Bn.BRACO_E if s == 0 else Athlete.Bn.BRACO_D)).normalized(), dela)
	a.layers[Athlete.Bn.COLUNA] = Vector3(7.0, 0, 0) * w
	a.layers[Athlete.Bn.PESCOCO] = Vector3(7.0, 0, sg * 5.0) * w
	if not bateu and t > 0.6:
		bateu = true
		a.feel("sereno", 0.9, 2.0)
		a.say(["levanta a cabeça", "vai ter outra", "você foi gigante", "respira estou aqui"][posmod(int(a.info.get("semente", 0)), 4)])
		b.emote_seq([["nuca", 1.6], ["chora", 1.8]] if str(b.info.get("traco", "")) in ["emotivo", "timido", "explosivo"] else [["lamento", 1.5], ["", 1.5]])


## Lado a lado, de frente para a lente, cada um com o braço sobre os ombros do outro.
func _ombros(w: float) -> void:
	for i in 2:
		var q := a if i == 0 else b
		var o := b if i == 0 else a
		var s := 0 if q.global_basis.x.dot(o.global_position - q.global_position) > 0.0 else 1
		var sg := 1.0 if s == 0 else -1.0
		var longe := o.bone_pos(Athlete.Bn.BRACO_E if s == 0 else Athlete.Bn.BRACO_D)
		var alvo := longe.lerp(o.bone_pos(Athlete.Bn.PEITO), 0.12) + Vector3.UP * 0.055 - q.global_basis.z.normalized() * 0.02
		if i == 1:
			# quem é abraçado por cima passa o braço pela cintura
			alvo = o.bone_pos(Athlete.Bn.COLUNA) + q.global_basis.x.normalized() * sg * 0.10 - q.global_basis.z.normalized() * _peito(o) * 0.9
		_mao(q, s, alvo, w, Vector3(sg, 0.1, -0.6), q.global_basis.x.normalized() * sg, -Vector3.UP if i == 0 else q.global_basis.z)
		q.layers[Athlete.Bn.COLUNA] = Vector3(0, 0, -sg * 3.0) * w


## Foto dos três no degrau de cima: o ouro no meio, com os braços nos ombros dos dois; prata e bronze passam o braço pelas costas
## dele. gente = [ouro, prata, bronze], cada um já no lugar.
static func trio(gente: Array, w: float) -> void:
	var ouro: Athlete = gente[0]
	for i in range(1, mini(3, gente.size())):
		var q: Athlete = gente[i]
		var s := 0 if ouro.global_basis.x.dot(q.global_position - ouro.global_position) > 0.0 else 1
		var sg := 1.0 if s == 0 else -1.0
		var fr := ouro.global_basis.z.normalized()
		var fora := q.bone_pos(Athlete.Bn.BRACO_E if s == 0 else Athlete.Bn.BRACO_D)
		var para := (ouro.global_basis.x * sg).normalized()
		var inv := ouro.global_transform.affine_inverse()
		var alvo := fora.lerp(q.bone_pos(Athlete.Bn.PEITO), 0.10) + Vector3.UP * 0.060 - fr * 0.015
		ouro.ik["mao_e" if s == 0 else "mao_d"] = {"pos": inv * alvo, "w": w, "polo": Vector3(sg, 0.1, -0.7), "dedos": inv.basis * (para + fr * 0.25 - Vector3.UP * 0.25), "palma": Vector3(0, -1, 0.1)}
		var iq := q.global_transform.affine_inverse()
		var costas := ouro.bone_pos(Athlete.Bn.PEITO) - fr * (_peito(ouro) * 0.62) - Vector3.UP * 0.09 + para * 0.05
		q.ik["mao_d" if s == 0 else "mao_e"] = {"pos": iq * costas, "w": w, "polo": Vector3(-sg, -0.6, -0.7), "dedos": iq.basis * (-para + Vector3.UP * 0.15), "palma": iq.basis * fr}
		q.layers[Athlete.Bn.COLUNA] = Vector3(0, 0, sg * 2.5) * w
		q.layers[Athlete.Bn.PESCOCO] = Vector3(0, 0, sg * 4.0) * w
