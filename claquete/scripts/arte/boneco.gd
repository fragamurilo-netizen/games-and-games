class_name Boneco
extends RefCounted
## Personagem isométrico: esqueleto em 3D (metros) projetado na vista do jogo e desenhado com volumes 2D.
## Um código só serve para as 8 direções e todas as poses. Quadros saem numa folha única.

const LADO := 0.7071
const POSES := ["parado", "anda", "senta", "aplaude", "fala", "acena", "camera", "vara", "claquete", "flash", "celebra", "trofeu", "escreve", "corre", "luta", "danca", "deita", "prancheta", "carrega", "microfone", "reza"]

var s: Svg
var p: Dictionary
var esc := 40.0      ## pixels por metro na vertical
var h := 1.75
var larg := 1.0
var pele: Color
var cabelo: Color
var ro: Dictionary
var fr := Vector2(1, 0)   ## frente no chão (x leste, y sul do mapa)
var dir_ := Vector2(0, 1)
var partes := []
var fiel := false         ## rosto do motor completo, para quem precisa ser reconhecido


func _init(folha: Svg, ficha: Dictionary, op := {}) -> void:
	s = folha
	p = ficha if ficha.has("idade") else Fisico.em(ficha, op.get("idade", 32.0))
	esc = op.get("esc", 40.0)
	h = float(p.altura) / 100.0
	fiel = op.get("fiel", false)
	larg = 1.0 + 0.22 * Fisico.gordura(p) + 0.08 * float(p.musculo)
	pele = Fisico.cor_pele(p)
	cabelo = Fisico.cor_cabelo(p)
	var rp = op.get("roupa", "camisa")
	ro = Moda.modelo(rp, "camisa") if rp is String else rp.duplicate()
	if rp is String and str(p.get("traje", {}).get("de", "")) == rp.get_slice("~", 0): ro.merge(p.traje, true)   # cores e calçado escolhidos por quem fundou o estúdio
	ro.merge(op.get("cores", {}), true)


## Projeção: x e y no chão do mapa, z para cima.
func iso(v: Vector3) -> Vector2:
	return Vector2((v.x - v.y) * 0.8165, (v.x + v.y) * 0.4082 - v.z) * esc


## Ponto do corpo: a para a frente, l para a direita da pessoa, z para cima.
func _c(a: float, l: float, z: float) -> Vector3:
	return Vector3(fr.x * a + dir_.x * l, fr.y * a + dir_.y * l, z)


func _fundo(v: Vector3) -> float:
	return v.x + v.y + v.z * 0.02


## Um gomo de braço ou de perna: wa na junta de cima, wb na de baixo, barriga do músculo em t. pano liga as pregas.
func _tubo(a: Vector3, b: Vector3, wa: float, cor: Color, prof := 0.0, wb := -1.0, barriga := 1.0, pano := false) -> void:
	partes.append([(_fundo(a) + _fundo(b)) * 0.5 + prof, "tubo", a, b, wa, cor, wa if wb < 0.0 else wb, barriga, pano])


## Pose pedida, fase de 0 a 1. Devolve juntas em metros no espaço do corpo.
func _juntas(pose: String, f: float) -> Dictionary:
	var q := 0.52 * h
	var on := sin(f * TAU)
	var j := {"quadril": q, "cab": 0.0, "inc": 0.0}
	var om := 0.815 * h
	var lo := 0.115 * h * (1.0 + (larg - 1.0) * 0.6) * lerpf(1.0, 0.88, p.fem)
	var lq := 0.05 * h * larg
	var sent: bool = pose in ["senta", "aplaude_s", "escreve"]
	if sent:
		q = 0.27 * h; om = q + 0.295 * h; j.quadril = q
	j.om = om
	for l in [-1.0, 1.0]:
		var k := "e" if l < 0 else "d"
		var fase: float = on * l
		var pe := Vector3(0.0, l * lq * 1.15, 0.03)
		var jo := Vector3(0.03, l * lq * 1.1, q * 0.52)
		var mao := Vector3(0.05, l * (lo + 0.05), om - 0.335 * h)
		var co := Vector3(-0.03, l * (lo + 0.045), om - 0.18 * h)
		match pose:
			"anda", "carrega", "corre":
				var amp := 0.26 if pose != "corre" else 0.42
				pe = Vector3(fase * amp, l * lq, 0.03 + maxf(0.0, cos(f * TAU) * l) * (0.09 if pose != "corre" else 0.24))
				jo = Vector3(fase * amp * 0.5 + 0.06, l * lq, q * 0.53 + maxf(0.0, cos(f * TAU) * l) * 0.05)
				mao = Vector3(-fase * amp * 0.85 + 0.05, l * (lo + 0.04), om - 0.32 * h)
				co = Vector3(-fase * amp * 0.4 - 0.03, l * (lo + 0.05), om - 0.175 * h)
				if pose == "corre":
					mao = Vector3(-fase * 0.3 + 0.12, l * lo, om - 0.17 * h)
				if pose == "carrega":
					mao = Vector3(0.36, l * 0.16, om - 0.18 * h); co = Vector3(0.1, l * (lo + 0.05), om - 0.19 * h)
			"senta", "aplaude_s", "escreve":
				jo = Vector3(0.42 * h * 0.62, l * lq * 1.3, q + 0.01); pe = Vector3(0.27 * h, l * lq * 1.3, 0.03)
				mao = Vector3(0.22, l * lo * 0.7, q + 0.09); co = Vector3(0.02, l * (lo + 0.05), om - 0.19 * h)
				if pose == "aplaude_s":
					mao = Vector3(0.24, l * (0.03 + 0.07 * absf(on)), om - 0.12 * h)
				elif pose == "escreve":
					mao = Vector3(0.36, l * 0.12 + 0.03 * on * float(l > 0), om - 0.2 * h)
			"aplaude":
				mao = Vector3(0.26, l * (0.03 + 0.08 * absf(on)), om - 0.08 * h); co = Vector3(0.05, l * (lo + 0.06), om - 0.18 * h)
			"fala", "microfone":
				if l > 0:
					mao = Vector3(0.28, 0.12 + 0.06 * on, om - 0.12 * h + 0.05 * on); co = Vector3(0.04, lo + 0.06, om - 0.18 * h)
				if pose == "microfone" and l < 0:
					mao = Vector3(0.16, -0.04, om + 0.01 * h); co = Vector3(0.05, -lo - 0.05, om - 0.17 * h)
			"acena":
				if l > 0:
					mao = Vector3(0.05, lo + 0.12 + 0.09 * on, om + 0.24 * h); co = Vector3(0.02, lo + 0.13, om + 0.02 * h)
			"trofeu":
				if l > 0:
					mao = Vector3(0.12, lo + 0.03, om + 0.29 * h + 0.03 * on); co = Vector3(0.08, lo + 0.08, om + 0.07 * h)
			"celebra":
				mao = Vector3(0.05, l * (lo + 0.16), om + 0.3 * h + 0.05 * on); co = Vector3(0.0, l * (lo + 0.14), om + 0.06 * h)
				pe.z += 0.05 * absf(on); j.quadril = q + 0.05 * absf(on)
			"camera":
				mao = Vector3(0.24, l * 0.1, om + 0.03 * h); co = Vector3(0.1, l * (lo + 0.05), om - 0.12 * h)
			"vara":
				mao = Vector3(0.1 + 0.14 * l, l * 0.05, om + 0.22 * h); co = Vector3(0.04, l * (lo + 0.06), om + 0.05 * h)
			"claquete", "prancheta":
				mao = Vector3(0.3, l * 0.13, om - 0.1 * h); co = Vector3(0.05, l * (lo + 0.05), om - 0.18 * h)
			"flash":
				mao = Vector3(0.18, l * 0.07, om + 0.09 * h); co = Vector3(0.1, l * (lo + 0.07), om - 0.08 * h)
			"luta":
				mao = Vector3(0.3 + 0.24 * maxf(0.0, on * l), l * 0.12, om - 0.04 * h); co = Vector3(0.12, l * (lo + 0.05), om - 0.14 * h)
				pe = Vector3(0.2 * l, l * lq * 1.6, 0.03); jo = Vector3(0.16 * l + 0.05, l * lq * 1.5, q * 0.5)
			"danca":
				mao = Vector3(0.12 * on, l * (lo + 0.26), om + 0.16 * h * on * l); co = Vector3(0.03, l * (lo + 0.16), om - 0.05 * h + 0.08 * on * l)
				pe = Vector3(0.08 * on * l, l * lq * 1.7, 0.03 + 0.09 * maxf(0.0, on * l)); jo = Vector3(0.12, l * lq * 1.7, q * 0.53)
				j.inc = 0.05 * on
			"reza":
				mao = Vector3(0.24, l * 0.025, om - 0.05 * h); co = Vector3(0.05, l * (lo + 0.03), om - 0.18 * h)
		j["pe_" + k] = pe; j["jo_" + k] = jo; j["mao_" + k] = mao; j["co_" + k] = co
		j["om_" + k] = Vector3(0, l * lo, om); j["qu_" + k] = Vector3(0, l * lq, j.quadril)
	if pose in ["anda", "carrega"]:
		j.om += 0.012 * absf(cos(f * TAU)); j.quadril += 0.012 * absf(cos(f * TAU))
	return j


## Desenha o boneco em pé na origem. graus: para onde olha no mapa (0 leste, 90 sul, 45 de frente para a câmera).
func desenha(pose := "parado", fase := 0.0, graus := 45.0, sombra := true) -> void:
	fr = Vector2.from_angle(deg_to_rad(graus))
	dir_ = Vector2(-fr.y, fr.x)
	partes.clear()
	var j := _juntas(pose, fase)
	if pose == "deita":
		return
	var c1 := Color(ro.get("c1", "888888"))
	var c2 := Color(ro.get("c2", "333333"))
	var perna: String = ro.perna
	var saia := perna in ["longa", "media", "franja", "lapis", "armada"]
	var sent := pose in ["senta", "aplaude_s", "escreve"]
	var w_perna := 0.15 * larg
	var w_br := lerpf(0.112, 0.092, p.fem) * larg
	var sem: bool = ro.t in ["gala", "vestido", "regata"]
	var curta: bool = ro.t in ["camiseta", "polo", "esporte", "sari"]
	var manga: Color = pele if sem else (Color(ro.c3) if ro.t == "colete" else c1)
	var sapato := Color(ro.get("sapato", "1b1817" if not saia else c1.darkened(0.3).to_html(false)))
	if sombra:
		s.pinta(Svg.oval(Vector2(0, 0) if not sent else Vector2(fr.x - fr.y, (fr.x + fr.y) * 0.5) * 0.12 * esc, 0.3 * esc * larg, 0.15 * esc * larg), Color(0.05, 0.07, 0.12, 0.3))
	var frente_ := Vector3(fr.x, fr.y, 0)
	for k in ["e", "d"]:
		var qu: Vector3 = _v(j["qu_" + k]); var jo: Vector3 = _v(j["jo_" + k]); var pe: Vector3 = _v(j["pe_" + k])
		var cor_p := pele if saia or perna == "short" else c2
		var nua := cor_p == pele
		if not (perna in ["longa", "armada"] and not sent):
			var pf := 0.0 if sent else -0.14
			var larga: float = 1.34 if perna in ["boca", "sino", "larga"] else 1.0
			_tubo(jo, pe + Vector3(0, 0, 0.07 if nua else 0.035), w_perna * (0.78 if nua else 1.0), cor_p, pf, w_perna * (0.5 if nua else 0.86) * larga, 1.12 if nua else 1.0, not nua)
			var cx: Color = c2 if perna == "short" else (c1 if sent and saia else cor_p)
			_tubo(qu, jo, w_perna * (1.24 if not (sent and saia) else 1.6), cx, pf + 0.02, w_perna * (0.84 if cx == pele else (1.05 if not (sent and saia) else 1.5)), 1.03, cx != pele)
		partes.append([_fundo(pe) - 0.16, "sapato", pe - frente_ * 0.045, pe + frente_ * 0.15, sapato])
		var om: Vector3 = _v(j["om_" + k]); var co: Vector3 = _v(j["co_" + k]); var mao: Vector3 = _v(j["mao_" + k])
		var cm: Color = manga if not curta else c1
		_tubo(om, co, w_br * 1.22, cm, 0.03, w_br * (1.0 if cm != pele else 0.84), 1.06, cm != pele)
		partes[-1].append(true)
		var ca: Color = pele if curta else manga
		_tubo(co, mao, w_br * (1.0 if ca != pele else 0.86), ca, 0.05, w_br * (0.84 if ca != pele else 0.56), 1.06, ca != pele)
		partes.append([_fundo(mao) + 0.08, "mao", co, mao, ca != pele])
	partes.append([0.12 if saia and not sent else 0.0, "tronco", j, c1, c2, saia, sent])
	partes.append([0.06 if fr.x + fr.y > -0.2 else 0.12, "cabeca", _v(Vector3(0.02 + j.inc, 0, j.om + 0.235))])
	if ro.has("capa"):
		partes.append([-0.25 * (fr.x + fr.y) - 0.05, "capa", j])
	_adereco(pose, j, fase)
	partes.sort_custom(func(a, b): return a[0] < b[0])
	for q in partes:
		match q[1]:
			"tubo": _p_tubo(q)
			"mao": _p_mao(iso(q[2]), iso(q[3]), q[4])
			"sapato": _p_sapato(iso(q[2]), iso(q[3]), q[4])
			"tronco": _p_tronco(q)
			"cabeca": _p_cabeca(q[2])
			"capa": _p_capa(q[2])
			"feito": q[2].call()
	# Os desenhos dos adereços capturam o próprio Boneco. Solte os Callables depois do último traço.
	partes.clear()


func _v(v: Vector3) -> Vector3:
	return _c(v.x, v.y, v.z)


## Luz que atravessa um volume, do lado aceso (alto, à esquerda) para o da sombra, com um rebatido no fim.
func _roda(centro: Vector2, normal: Vector2, raio: float, cor: Color) -> String:
	var n := normal if normal.dot(Vector2(-0.86, -0.5)) > 0.0 else -normal
	var forca := clampf(0.55 + 0.45 * absf(n.dot(Vector2(-0.86, -0.5))), 0.0, 1.0)
	return s.linear(centro + n * raio, centro - n * raio, [[0.0, cor.lightened(0.06 * forca)], [0.2, cor.lightened(0.19 * forca)], [0.48, cor], [0.8, cor.darkened(0.33 * forca)], [1.0, cor.darkened(0.22 * forca)]])


func _p_tubo(q: Array) -> void:
	var a := iso(q[2]); var b := iso(q[3])
	var ra: float = q[4] * esc * 0.5
	var rb: float = q[6] * esc * 0.5
	var cor: Color = q[5]
	var eixo := b - a
	var comp := eixo.length()
	if comp < 0.5:
		s.forma(Svg.oval(a, ra, ra), _roda(a, Vector2(-1, 0), ra, cor))
		return
	var u := eixo / comp
	var n := Vector2(-u.y, u.x)
	var m := lerpf(ra, rb, 0.36) * float(q[7])
	if q.size() > 9 and q[9]:   # ombro: some sob a gola em vez de terminar em tampa
		a += u * ra * 0.3
	var pts := PackedVector2Array([a + n * ra, a.lerp(b, 0.36) + n * m, b + n * rb, b + (n * 0.62 + u * 0.78) * rb, b + (-n * 0.62 + u * 0.78) * rb, b - n * rb, a.lerp(b, 0.36) - n * m, a - n * ra * 0.96, a + (-n * 0.56 - u * 0.78) * ra, a + (n * 0.56 - u * 0.78) * ra])
	s.forma(Svg.curva(pts, true, 0.15), _roda(a.lerp(b, 0.45), n, maxf(ra, m), cor))
	if q[8] and esc >= 26.0:   # pregas do tecido perto da junta de baixo
		var t := Color(cor.darkened(0.6), 0.34)
		for i in 2:
			var o := a.lerp(b, 0.8 + 0.13 * i)
			var r := lerpf(ra, rb, 0.85)
			s.traco(Svg.curva(PackedVector2Array([o + n * r * 0.9, o + n * r * 0.1 + u * r * 0.26, o - n * r * (0.25 + 0.4 * i)]), false), t, esc * 0.011)


## Mão com o dorso, os dedos juntos e o polegar, na direção do antebraço.
func _p_mao(co: Vector2, m: Vector2, vestida: bool) -> void:
	var u := (m - co).normalized() if m.distance_to(co) > 0.5 else Vector2.DOWN
	var n := Vector2(-u.y, u.x)
	var t := esc * lerpf(1.06, 0.92, p.fem)
	if vestida:
		s.traco(Svg.reta([m - u * 0.012 * t + n * 0.036 * t, m - u * 0.012 * t - n * 0.036 * t], false), Color("e9e6de") if ro.t in ["terno", "smoking", "blazer", "farda"] else pele.darkened(0.25), 0.03 * t)
	var lado := -1.0 if n.x * (1.0 if fr.x + fr.y > 0 else -1.0) > 0.0 else 1.0
	s.traco(Svg.reta([m + u * 0.02 * t + n * lado * 0.03 * t, m + u * 0.066 * t + n * lado * 0.047 * t], false), pele.darkened(0.08), 0.03 * t)
	var pts := PackedVector2Array([m + n * 0.03 * t, m + u * 0.045 * t + n * 0.045 * t, m + u * 0.1 * t + n * 0.032 * t, m + u * 0.118 * t, m + u * 0.1 * t - n * 0.032 * t, m + u * 0.045 * t - n * 0.045 * t, m - n * 0.03 * t])
	s.forma(Svg.curva(pts, true, 0.15), _roda(m + u * 0.05 * t, n, 0.048 * t, pele))
	if esc >= 40.0:
		for i in 2:
			s.traco(Svg.reta([m + u * 0.07 * t + n * (0.013 - 0.026 * i) * t, m + u * 0.108 * t + n * (0.011 - 0.022 * i) * t], false), Color(Fisico.sombra(pele, 0.9), 0.5), 0.007 * t)


## Calçado: sola escura no chão, cabedal com brilho e a ponta arredondada.
func _p_sapato(a: Vector2, b: Vector2, cor: Color) -> void:
	var r := 0.055 * esc
	var u := (b - a).normalized()
	var n := Vector2(-u.y, u.x)
	var sola := Vector2(0, 0.022 * esc)
	var pts := PackedVector2Array([a + n * r * 0.8, a.lerp(b, 0.62) + n * r * 1.02, b + n * r * 0.62, b + u * r * 0.55, b - n * r * 0.62, a.lerp(b, 0.62) - n * r * 1.02, a - n * r * 0.8, a - u * r * 0.7])
	var baixo := PackedVector2Array()
	for v in pts: baixo.append(v + sola)
	s.pinta(Svg.curva(baixo, true, 0.15), cor.darkened(0.55) if cor.get_luminance() < 0.6 else Color("6b5a48"))
	var alto := PackedVector2Array()
	for v in pts: alto.append(v - Vector2(0, 0.012 * esc))
	s.forma(Svg.curva(alto, true, 0.15), _roda(a.lerp(b, 0.5), Vector2(-0.6, -0.8), r * 1.3, cor))
	s.traco(Svg.reta([a.lerp(b, 0.62) + Vector2(-0.018, -0.032) * esc, a.lerp(b, 0.92) + Vector2(-0.018, -0.022) * esc], false), Color(cor.lightened(0.5), 0.4), 0.014 * esc)


func _p_tronco(q: Array) -> void:
	var j: Dictionary = q[2]
	var c1: Color = q[3]
	var lado := absf(dir_.x - dir_.y) / 1.4142
	var wo := lerpf(0.13, 0.205, lado) * h / 1.75 * lerpf(1.06, 0.9, p.fem) * (1.0 + (larg - 1.0) * 0.7)
	var wc := lerpf(0.115, 0.15, lado) * larg * lerpf(1.0, 0.84, p.fem)
	var wq := lerpf(0.13, 0.16, lado) * larg * lerpf(0.95, 1.06, p.fem)
	var to := iso(_c(j.inc, 0, j.om + 0.015)); var me := iso(_c(j.inc * 0.5, 0, (j.om + j.quadril) * 0.5)); var ba := iso(_c(0, 0, j.quadril - 0.03))
	var saia: bool = q[5]
	var pts := PackedVector2Array([to + Vector2(-wo * 0.55, -0.045) * esc, to + Vector2(-wo * 1.02, 0.045) * esc, me + Vector2(-wc, 0) * esc, ba + Vector2(-wq, 0) * esc])
	var fim := PackedVector2Array([ba + Vector2(wq, 0) * esc, me + Vector2(wc, 0) * esc, to + Vector2(wo * 1.02, 0.045) * esc, to + Vector2(wo * 0.55, -0.045) * esc])
	var longo: float = {"sobretudo": 0.42, "jaleco": 0.36, "tunica": 0.3, "terno": 0.09, "smoking": 0.09, "blazer": 0.08, "farda": 0.08, "quimono": 0.05, "espacial": 0.05}.get(ro.t, 0.02)
	var meio := PackedVector2Array()
	var sent: bool = q[6]
	if saia and not sent:
		var fz: float = {"longa": 0.03, "media": 0.27, "franja": 0.31, "lapis": 0.28, "armada": 0.03}[ro.perna] * h
		var fw: float = {"longa": 0.24, "media": 0.27, "franja": 0.2, "lapis": 0.16, "armada": 0.52}[ro.perna]
		var fb := iso(_c(0, 0, fz))
		meio = PackedVector2Array([ba + Vector2(-lerpf(wq, fw, 0.45), (fb.y - ba.y) / esc * 0.4) * esc, fb + Vector2(-fw, 0) * esc, fb + Vector2(-fw * 0.4, fw * 0.28) * esc, fb + Vector2(fw * 0.4, fw * 0.28) * esc, fb + Vector2(fw, 0) * esc, ba + Vector2(lerpf(wq, fw, 0.45), (fb.y - ba.y) / esc * 0.4) * esc])
	elif not sent:
		var fb := iso(_c(0, 0, j.quadril - longo))
		meio = PackedVector2Array([fb + Vector2(-wq * 1.06, 0) * esc, fb + Vector2(0, 0.045) * esc, fb + Vector2(wq * 1.06, 0) * esc])
	var d := Svg.curva(pts + meio + fim, true, 0.13)
	# pescoço por trás da gola, com a sombra do queixo
	var pe_ := to + Vector2((fr.x - fr.y) * 0.02, -0.02) * esc
	var lp := lerpf(0.062, 0.048, p.fem) * esc
	s.forma(Svg.curva(PackedVector2Array([pe_ + Vector2(-lp, -0.035 * esc), pe_ + Vector2(-lp * 0.95, 0.0), pe_ + Vector2(-lp * 1.7, 0.06 * esc), pe_ + Vector2(lp * 1.7, 0.06 * esc), pe_ + Vector2(lp * 0.95, 0.0), pe_ + Vector2(lp, -0.035 * esc)]), true, 0.12), s.linear(pe_ - Vector2(lp, 0), pe_ + Vector2(lp, 0), [[0.0, pele], [0.35, Fisico.sombra(pele, 0.25)], [1.0, Fisico.sombra(pele, 0.9)]]))
	s.forma(d, s.linear(to - Vector2(wo * esc, 0), to + Vector2(wo * esc, 0), [[0.0, c1.lightened(0.05)], [0.24, c1.lightened(0.17)], [0.52, c1], [0.85, c1.darkened(0.32)], [1.0, c1.darkened(0.24)]]))
	var escuro := Color(c1.darkened(0.62), 0.36)
	if esc >= 26.0:
		if saia and not sent:   # gomos da saia caindo do quadril
			var fz2: float = {"longa": 0.05, "media": 0.29, "franja": 0.33, "lapis": 0.3, "armada": 0.05}[ro.perna] * h
			var fw2: float = {"longa": 0.24, "media": 0.27, "franja": 0.2, "lapis": 0.16, "armada": 0.52}[ro.perna]
			var chao := iso(_c(0, 0, fz2))
			for i in 4:
				var x := -0.62 + 0.42 * i
				s.traco(Svg.curva(PackedVector2Array([ba + Vector2(x * wq * 0.8, 0.07) * esc, ba.lerp(chao, 0.55) + Vector2(x * lerpf(wq, fw2, 0.55), 0.03) * esc, chao + Vector2(x * fw2, fw2 * 0.24) * esc]), false), escuro if i % 2 == 0 else Color(c1.lightened(0.35), 0.25), esc * (0.016 if i % 2 == 0 else 0.022))
		else:   # pregas da cintura
			for i in 2:
				var o := me.lerp(ba, 0.35 + 0.42 * i)
				s.traco(Svg.curva(PackedVector2Array([o + Vector2(wc * 0.92, -0.02) * esc, o + Vector2(wc * 0.45, 0.022) * esc, o + Vector2(wc * 0.05, 0.018) * esc]), false), escuro, esc * 0.012)
				s.traco(Svg.curva(PackedVector2Array([o + Vector2(-wc * 0.92, 0.0) * esc, o + Vector2(-wc * 0.55, 0.03) * esc, o + Vector2(-wc * 0.3, 0.026) * esc]), false), escuro, esc * 0.01)
		for l in [-1.0, 1.0]:   # costura da cava
			s.traco(Svg.curva(PackedVector2Array([to + Vector2(l * wo * 0.86, 0.0) * esc, to + Vector2(l * wo * 0.8, 0.09) * esc, to + Vector2(l * wo * 0.86, 0.17) * esc]), false), escuro, esc * 0.012)
	var frente := (fr.x + fr.y) / 1.4142
	if frente > 0.15:
		var ce := to + Vector2((fr.x - fr.y) * 0.05, 0.0) * esc
		match ro.t:
			"terno", "smoking", "blazer", "colete", "sobretudo", "couro", "jaleco":
				s.pinta(Svg.reta([ce + Vector2(-0.05, -0.03) * esc, ce + Vector2(0.05, -0.03) * esc, ce + Vector2(0.0, 0.17) * esc]), Color("f1efe9") if ro.t != "colete" else Color(ro.c3))
				if ro.t in ["terno", "smoking"]:
					s.traco(Svg.reta([ce + Vector2(0, 0.0) * esc, ce + Vector2(0, 0.13 if ro.t == "terno" else 0.012) * esc], false), Color(ro.get("c3", "101114")), 0.028 * esc)
				if ro.t != "colete":
					var la: Color = c1.lightened(0.13) if ro.t != "smoking" else c1.darkened(0.35)
					for l in [-1.0, 1.0]:   # lapelas dobradas sobre o peito
						s.pinta(Svg.reta([ce + Vector2(l * 0.045, -0.045) * esc, ce + Vector2(l * 0.092, 0.03) * esc, ce + Vector2(l * 0.066, 0.055) * esc, ce + Vector2(l * 0.074, 0.075) * esc, ce + Vector2(0.0, 0.185) * esc]), la if l < 0 else la.darkened(0.2))
				s.traco(Svg.reta([ce + Vector2(0, 0.18) * esc, Vector2(lerpf(ce.x, ba.x, 0.7), ba.y + 0.02 * esc)], false), Color(c1.darkened(0.6), 0.6), 0.013 * esc)
				for i in 2: s.pinta(Svg.oval(ce + Vector2(0.018, 0.215 + 0.075 * i) * esc, 0.011 * esc, 0.011 * esc), c1.darkened(0.6))
			"gala", "vestido", "regata":
				s.pinta(Svg.oval(ce + Vector2(0, -0.005) * esc, wo * 0.6 * esc, 0.05 * esc), pele)
			"camisa", "xadrez", "polo", "farda", "havaiana":
				for l in [-1.0, 1.0]: s.pinta(Svg.reta([ce + Vector2(0, -0.005) * esc, ce + Vector2(l * 0.05, -0.05) * esc, ce + Vector2(l * 0.075, 0.03) * esc, ce + Vector2(l * 0.03, 0.045) * esc]), c1.lightened(0.24 if l < 0 else 0.08))
				if ro.t != "polo":
					s.traco(Svg.reta([ce + Vector2(0, 0.02) * esc, Vector2(lerpf(ce.x, ba.x, 0.8), ba.y)], false), Color(c1.darkened(0.55), 0.55), 0.012 * esc)
					for i in 4: s.pinta(Svg.oval(ce + Vector2(0.0, 0.07 + 0.085 * i) * esc, 0.009 * esc, 0.009 * esc), c1.darkened(0.5))
			"camiseta", "su\u00e9ter", "moletom", "tricot":
				s.traco(Svg.curva(PackedVector2Array([ce + Vector2(-0.065, -0.03) * esc, ce + Vector2(0, 0.018) * esc, ce + Vector2(0.065, -0.03) * esc]), false), c1.darkened(0.3), 0.018 * esc)
			"heroi":
				s.pinta(Svg.oval(ce + Vector2(0, 0.12) * esc, 0.055 * esc, 0.045 * esc), Color(ro.c3))
			"quimono":
				s.pinta(Svg.ret(me.x - wc * esc, me.y - 0.02 * esc, wc * 2 * esc, 0.09 * esc), Color(ro.c2))
			"espacial":
				s.pinta(Svg.ret(ce.x - 0.07 * esc, ce.y + 0.09 * esc, 0.14 * esc, 0.1 * esc), Color("7c868e"))
			"esporte":
				s.pinta(Svg.oval(ce + Vector2(0.05, 0.1) * esc, 0.03 * esc, 0.035 * esc), Color(ro.c3))
	if ro.has("cinto"):
		s.traco(Svg.reta([ba + Vector2(-wq, -0.05) * esc, ba + Vector2(wq, -0.05) * esc], false), Color("2b1d14"), 0.045 * esc)


func _p_capa(j: Dictionary) -> void:
	var c := Color(ro.capa)
	var a := iso(_c(-0.08, -0.17, j.om)); var b := iso(_c(-0.08, 0.17, j.om))
	var d := iso(_c(-0.24, 0.27, 0.22)); var e := iso(_c(-0.24, -0.27, 0.22))
	s.forma(Svg.curva(PackedVector2Array([a, b, d, e]), true, 0.1), s.linear(a, d, [[0.0, c.lightened(0.08)], [1.0, c.darkened(0.35)]]))


## Cabeça com o cabelo simplificado do penteado de verdade e o rosto conforme a direção.
func _p_cabeca(c3d: Vector3) -> void:
	var c := iso(c3d)
	var q := 0.152 * esc
	var frente := (fr.x + fr.y) / 1.4142      # 1 de frente para a câmera, -1 de costas
	var lado := (fr.x - fr.y) / 1.4142
	var es: Dictionary = Cabelo.ESTILOS.get(p.cabelo, Cabelo.ESTILOS.social)
	var calv: float = 1.0 if es.has("careca") else float(p.get("calv", 0.0))
	var comp: float = es.c if calv < 0.8 else -0.1
	var vol: float = 1.0 + 0.55 * es.t * (1.0 - calv)
	var esc_ := cabelo.darkened(0.28)
	var cha: String = p.get("chapeu", "")
	if fiel and frente > 0.2:
		_rosto_fiel(c, q, lado)
		return
	s.forma(Svg.ret(c.x - q * 0.4, c.y + q * 0.6, q * 0.8, q * 1.0, q * 0.2), s.linear(c - Vector2(q * 0.4, 0), c + Vector2(q * 0.4, 0), [[0.0, Fisico.sombra(pele, 0.3)], [1.0, Fisico.sombra(pele, 1.0)]]))
	if comp > 0.3:   # cabelo comprido atrás
		var ate := q * (0.6 + comp * 0.95)
		s.forma(Svg.curva(PackedVector2Array([c + Vector2(-q * 1.02 * vol, -q * 0.2), c + Vector2(-q * (1.0 + 0.1 * comp) - lado * q * 0.35, ate * 0.7), c + Vector2(-q * 0.7 - lado * q * 0.45, ate), c + Vector2(q * 0.7 - lado * q * 0.45, ate), c + Vector2(q * (1.0 + 0.1 * comp) - lado * q * 0.35, ate * 0.7), c + Vector2(q * 1.02 * vol, -q * 0.2)]), true, 0.13), Svg.hexa(esc_))
	if es.get("p", "") == "rabo":
		s.traco(Svg.curva(PackedVector2Array([c + Vector2(-lado * q * 0.9, -q * 0.5), c + Vector2(-lado * q * 1.7 - q * 0.1, q * 0.2), c + Vector2(-lado * q * 1.6 - q * 0.1, q * 1.3)])), esc_, q * 0.6)
	if es.get("p", "") in ["coque_alto", "coque_baixo"]:
		s.pinta(Svg.oval(c + (Vector2(-lado * q * 0.4, -q * 1.25) if es.p == "coque_alto" else Vector2(-lado * q * 1.05, q * 0.1)), q * 0.45, q * 0.42), cabelo)
	# crânio e pele
	s.forma(Svg.oval(c, q * 0.93, q * 1.12), s.linear(c - Vector2(q, 0), c + Vector2(q, 0), [[0.0, pele.lightened(0.07)], [0.55, pele], [1.0, Fisico.sombra(pele, 0.45)]]))
	if frente > -0.35:
		var o := c + Vector2(lado * q * 0.42, q * 0.14)
		var ab := q * 0.36 * maxf(frente, 0.25)
		for l in [-1.0, 1.0]:
			if lado * l > 0.75:
				continue
			s.pinta(Svg.oval(o + Vector2(l * ab, 0), q * 0.105, q * 0.14), Color("1a1311"))
			s.traco(Svg.reta([o + Vector2(l * ab - q * 0.16, -q * 0.27), o + Vector2(l * ab + q * 0.16, -q * 0.28)], false), Color(cabelo.darkened(0.3), 0.85), q * 0.085)
		s.traco(Svg.reta([o + Vector2(lado * q * 0.1 - q * 0.14, q * 0.52), o + Vector2(lado * q * 0.1 + q * 0.14, q * 0.52)], false), Fisico.sombra(pele, 1.0) if p.batom < 0.4 else Color("a8323c"), q * 0.1)
		s.pinta(Svg.oval(o + Vector2(lado * q * 0.2, q * 0.24), q * 0.08, q * 0.07), Fisico.sombra(pele, 0.45))
		if p.barba in ["curta", "cheia", "longa", "cavanhaque"]:
			var lb: float = 1.0 if p.barba != "longa" else 1.5
			s.pinta(Svg.curva(PackedVector2Array([c + Vector2(-q * 0.88 + lado * q * 0.1, q * 0.2), c + Vector2(-q * 0.5 + lado * q * 0.3, q * 0.42), o + Vector2(0, q * 0.36), c + Vector2(q * 0.5 + lado * q * 0.3, q * 0.42), c + Vector2(q * 0.88 + lado * q * 0.1, q * 0.2), c + Vector2(q * 0.55 + lado * q * 0.2, q * 1.02 * lb), c + Vector2(lado * q * 0.3, q * 1.22 * lb), c + Vector2(-q * 0.55 + lado * q * 0.2, q * 1.02 * lb)]), true), Color(cabelo, 0.92))
			s.traco(Svg.reta([o + Vector2(-q * 0.13, q * 0.55), o + Vector2(q * 0.13, q * 0.55)], false), Fisico.sombra(pele, 0.8), q * 0.08)
		elif p.barba in ["bigode", "morsa", "guidao", "bigodinho"]:
			s.traco(Svg.reta([o + Vector2(-q * 0.2, q * 0.4), o + Vector2(q * 0.2, q * 0.4)], false), cabelo, q * 0.14)
		if p.oculos != "":
			for l in [-1.0, 1.0]:
				s.traco(Svg.oval(o + Vector2(l * ab, 0), q * 0.24, q * 0.2), Color("17181b"), q * 0.07)
	# cabelo de cima
	if calv < 0.8:
		var tr := maxf(-frente, 0.0)
		var linha := -q * 0.38 + tr * q * 1.1
		var pts := PackedVector2Array([c + Vector2(-q * 0.98 * vol, q * (0.12 + 0.5 * tr)), c + Vector2(-q * 1.0 * vol, -q * 0.42), c + Vector2(-q * 0.62 * vol, -q * 1.06 * vol), c + Vector2(0, -q * 1.24 * vol), c + Vector2(q * 0.62 * vol, -q * 1.06 * vol), c + Vector2(q * 1.0 * vol, -q * 0.42), c + Vector2(q * 0.98 * vol, q * (0.12 + 0.5 * tr)),
			c + Vector2(q * 0.72 + lado * q * 0.25, linha + q * 0.15), c + Vector2(lado * q * 0.5, linha - q * 0.12 + (0.2 * q if es.get("f", "") in ["reta", "caida", "veu"] else 0.0)), c + Vector2(-q * 0.72 + lado * q * 0.25, linha + q * 0.15)])
		s.forma(Svg.curva(pts, true, 0.14), s.linear(c + Vector2(-q, -q), c + Vector2(q, q * 0.4), [[0.0, cabelo.lightened(0.14)], [0.5, cabelo], [1.0, esc_]]))
		if comp > 0.3 and frente > -0.5:   # mechas ao lado do rosto
			for l in [-1.0, 1.0]:
				s.traco(Svg.curva(PackedVector2Array([c + Vector2(l * q * 0.92 * vol + lado * q * 0.05, -q * 0.4), c + Vector2(l * q * 1.0 * vol, q * 0.4), c + Vector2(l * q * (0.92 + 0.08 * comp), q * minf(0.5 + comp * 0.75, 2.2))])), cabelo if l < 0 else esc_, q * 0.42)
	elif not es.has("careca"):
		for l in [-1.0, 1.0]:
			s.pinta(Svg.oval(c + Vector2(l * q * 0.86 - lado * q * 0.1, q * 0.02), q * 0.22, q * 0.4), cabelo)
	if cha != "":
		var cc := Color(p.get("chapeu_cor", "3a2a20"))
		match cha:
			"hijab", "capuz":
				s.pinta(Svg.oval(c + Vector2(-lado * q * 0.12, q * 0.12), q * 1.16, q * 1.4), cc)
				if frente > -0.3:
					s.pinta(Svg.oval(c + Vector2(lado * q * 0.35, q * 0.16), q * 0.7 * maxf(frente, 0.4), q * 0.82), pele)
			"capacete_esp":
				s.traco(Svg.oval(c, q * 1.5, q * 1.55), Color("e4e8ec"), q * 0.22)
				s.pinta(Svg.oval(c, q * 1.45, q * 1.5), Color(0.6, 0.8, 1.0, 0.25))
			"coroa", "tiara":
				s.pinta(Svg.reta([c + Vector2(-q * 0.85, -q * 0.55), c + Vector2(-q * 0.9, -q * 1.5), c + Vector2(-q * 0.4, -q * 1.05), c + Vector2(0, -q * 1.65), c + Vector2(q * 0.4, -q * 1.05), c + Vector2(q * 0.9, -q * 1.5), c + Vector2(q * 0.85, -q * 0.55)]), Color("e8c04f"))
			_:
				var al: float = {"cartola": 1.5, "bone": 0.75, "gorro": 0.8, "elmo": 0.9, "quepe": 0.8, "capitao": 0.8}.get(cha, 1.0)
				if cha in ["fedora", "cowboy", "palha", "cartola", "coco"]:
					s.pinta(Svg.oval(c + Vector2(0, -q * 0.52), q * (1.75 if cha == "cowboy" else 1.45), q * 0.52), cc.darkened(0.2))
				s.pinta(Svg.curva(PackedVector2Array([c + Vector2(-q * 1.0, -q * 0.5), c + Vector2(-q * 0.88, -q * (0.6 + al)), c + Vector2(q * 0.88, -q * (0.6 + al)), c + Vector2(q * 1.0, -q * 0.5), c + Vector2(0, -q * 0.24)]), true), cc)
				if cha in ["bone", "quepe", "capitao"] and frente > -0.4:
					s.pinta(Svg.oval(c + Vector2(lado * q * 0.8, -q * 0.42), q * 0.8, q * 0.26), cc.darkened(0.3))


## O mesmo rosto do retrato, em miniatura, virado para onde a pessoa anda. De costas vale o simplificado.
func _rosto_fiel(c: Vector2, q: float, lado: float) -> void:
	var r := Rosto.new(s, p, {"vira": lado * 42.0, "ergue": 0.0, "expr": "sorriso", "fino": false})
	var cb := Cabelo.new(r)
	var e := q * 1.16
	s.em(c + Vector2(0, -q * 0.06), e)
	cb.tras()
	s.fecha()
	s.traco(Svg.reta([c + Vector2(0, q * 0.8), c + Vector2(0, q * 1.5)], false), pele.darkened(0.25), q * 0.8)
	s.em(c + Vector2(0, -q * 0.06), e)
	r.desenha()
	cb.sombra(); cb.frente(); cb.oculos(); cb.chapeu()
	s.fecha()


func _adereco(pose: String, j: Dictionary, f: float) -> void:
	var m := _v((j.mao_e + j.mao_d) * 0.5)
	var md := _v(j.mao_d)
	var fm := _fundo(m)
	match pose:
		"camera":
			partes.append([fm + 0.2, "feito", func():
				var a := iso(m); var b := iso(m + Vector3(fr.x, fr.y, 0) * 0.42)
				s.traco(Svg.reta([a - (b - a) * 0.4, a + (b - a) * 0.35], false), Color("23262b"), 0.2 * esc)
				s.traco(Svg.reta([a + (b - a) * 0.3, b], false), Color("3b4048"), 0.12 * esc)
				s.pinta(Svg.oval(b, 0.05 * esc, 0.065 * esc), Color("8fb4c9"))
				s.traco(Svg.reta([a + Vector2(0, -0.12 * esc), a + Vector2(0, -0.19 * esc)], false), Color("17191c"), 0.16 * esc)])
		"vara":
			partes.append([fm + 0.3, "feito", func():
				var a := iso(m - Vector3(fr.x, fr.y, 0) * 0.5); var b := iso(m + Vector3(fr.x, fr.y, 0.12) * 1.5)
				s.traco(Svg.reta([a, b], false), Color("3a3f45"), 0.03 * esc)
				s.traco(Svg.reta([b, b + Vector2(0, 0.2 * esc)], false), Color("6d7278"), 0.12 * esc)])
		"claquete":
			partes.append([fm + 0.3, "feito", func():
				var a := iso(m + Vector3(fr.x, fr.y, 0) * 0.08)
				s.pinta(Svg.ret(a.x - 0.17 * esc, a.y - 0.12 * esc, 0.34 * esc, 0.23 * esc, 0.02 * esc), Color("1b1d21"))
				s.traco(Svg.reta([a + Vector2(-0.17, -0.14) * esc, a + Vector2(0.17, -0.14 - 0.12 * absf(sin(f * TAU))) * esc], false), Color("f1efe9"), 0.05 * esc)])
		"prancheta":
			partes.append([fm + 0.3, "feito", func():
				var a := iso(m)
				s.pinta(Svg.ret(a.x - 0.1 * esc, a.y - 0.15 * esc, 0.2 * esc, 0.26 * esc, 0.02 * esc), Color("8a5f38"))
				s.pinta(Svg.ret(a.x - 0.08 * esc, a.y - 0.12 * esc, 0.16 * esc, 0.21 * esc), Color("f6f4ee"))])
		"flash":
			partes.append([fm + 0.3, "feito", func():
				var a := iso(m + Vector3(fr.x, fr.y, 0) * 0.05)
				s.pinta(Svg.ret(a.x - 0.09 * esc, a.y - 0.06 * esc, 0.18 * esc, 0.12 * esc, 0.02 * esc), Color("202327"))
				s.pinta(Svg.oval(a, 0.045 * esc, 0.045 * esc), Color("55606a"))
				s.pinta(Svg.ret(a.x - 0.04 * esc, a.y - 0.12 * esc, 0.08 * esc, 0.06 * esc), Color("e8edf0"))])
		"trofeu":
			partes.append([_fundo(md) + 0.3, "feito", func():
				var a := iso(md)
				s.traco(Svg.reta([a + Vector2(0, 0.03 * esc), a + Vector2(0, -0.16 * esc)], false), Color("e8bd45"), 0.055 * esc)
				s.pinta(Svg.oval(a + Vector2(0, -0.2 * esc), 0.035 * esc, 0.04 * esc), Color("f3d47a"))
				s.traco(Svg.reta([a + Vector2(-0.04 * esc, 0.05 * esc), a + Vector2(0.04 * esc, 0.05 * esc)], false), Color("1b1d21"), 0.05 * esc)])
		"microfone":
			partes.append([_fundo(_v(j.mao_e)) + 0.2, "feito", func():
				var a := iso(_v(j.mao_e))
				s.traco(Svg.reta([a + Vector2(0, 0.05 * esc), a + Vector2(0, -0.07 * esc)], false), Color("1b1d21"), 0.035 * esc)
				s.pinta(Svg.oval(a + Vector2(0, -0.09 * esc), 0.035 * esc, 0.035 * esc), Color("6d7278"))])
		"carrega":
			partes.append([fm + 0.15, "feito", func():
				var a := iso(m)
				s.pinta(Svg.reta([a + Vector2(-0.2, -0.12) * esc, a + Vector2(0, -0.22) * esc, a + Vector2(0.2, -0.12) * esc, a + Vector2(0.2, 0.09) * esc, a + Vector2(0, 0.19) * esc, a + Vector2(-0.2, 0.09) * esc]), Color("a57b48"))
				s.pinta(Svg.reta([a + Vector2(-0.2, -0.12) * esc, a + Vector2(0, -0.22) * esc, a + Vector2(0.2, -0.12) * esc, a + Vector2(0, -0.02) * esc]), Color("c79a62"))])
		"escreve":
			partes.append([fm + 0.2, "feito", func():
				var a := iso(m)
				s.pinta(Svg.ret(a.x - 0.12 * esc, a.y - 0.02 * esc, 0.24 * esc, 0.05 * esc), Color("f6f4ee"))])


## Folha de quadros: uma linha por direção, uma coluna por fase. Cada quadro tem w x h pixels e os pés em (w/2, h*0.9).
static func folha(ficha: Dictionary, op: Dictionary, pose: String, fases: int, direcoes: Array, w: int, h_: int) -> Image:
	var s := Svg.new()
	for d in direcoes.size():
		for f in fases:
			s.em(Vector2((f + 0.5) * w, (d + 0.9) * h_))
			Boneco.new(s, ficha, op).desenha(pose, float(f) / fases, direcoes[d], op.get("sombra", true))
			s.fecha()
	return s.imagem(w * fases, h_ * direcoes.size(), Rect2(0, 0, w * fases, h_ * direcoes.size()))
