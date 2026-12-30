class_name Madeixas
extends RefCounted
## Cabelo feito de mechas. Cada mecha nasce no couro, segue o penteado por cima do crânio, cai até o comprimento do corte e
## recebe luz própria: funda na raiz e por baixo, com o brilho onde o fio fica de través para a luz. Tudo em 3D e projetado
## no ângulo do rosto, então o mesmo corte serve de frente, de lado e com a cabeça erguida.

const PASSO := 0.075       ## comprimento de cada trecho de mecha
const VIDRO := 0.1         ## escala do texto do desenho: os pontos saem inteiros, dez vezes maiores

var r: Rosto
var s: Svg
var e: Dictionary
var tex := 0               ## 0 liso, 1 ondulado, 2 cacheado, 3 crespo
var calv := 0.0
var chapeu := false
var cor: Color
var claro: Color
var fundo: Color
var gris := 0.0
var rng := RandomNumberGenerator.new()

# Uma posição por mecha, na ordem em que nasceram.
var pts := []              ## PackedVector3Array no espaço da cabeça
var nor := []              ## para onde a mecha está virada em cada ponto
var larg := PackedFloat32Array()
var ordem := PackedFloat32Array()
var tom := PackedFloat32Array()
var raiz := PackedFloat32Array()     ## quanto a raiz some na pele
var ponta := PackedFloat32Array()    ## quanto a ponta afina
var fios := PackedInt32Array()

var _topo := 0.1           ## volume em cima e dos lados
var _lado := 0.05
var _longo := false
var _risca := 0.0
var _np := Vector3.RIGHT   ## normal do plano da risca
var _p0 := Vector3.UP
var _coroa := Vector3(0.0, -0.9, -0.42).normalized()
var _no := Vector3.ZERO    ## onde o cabelo preso se junta
var _jeito := "redemoinho"
var _abre := 1.0
var _ergue := 0.0          ## topete: o volume já começa na testa
var _marca := true         ## a risca aparece
var _fino := 1.0           ## grossura dos fios curtos
var _rente_todo := false   ## corte tão baixo que é só fio curto, sem mecha
var _vira := 0.0
var _vista := []           ## mechas já projetadas e iluminadas
var _chao := []            ## pontos cobertos do couro: [posição, normal, raio, força]
var _molas := []           ## molinhas do crespo: [ponto, normal, camada, tamanho]
var _corda := PackedFloat32Array()
var _reto := []            ## a direção de cada ponto sem a onda: é ela que diz o que fica na frente da cabeça
var _atras := PackedFloat32Array()    ## fica inteira atrás da cabeça
var _pelos := []           ## fios curtos dos lados: [pontos, normal, força]
var _luz: Vector3
var _meio: Vector3
var _luz_cor: Color
var _amb: Color
var _forca := 1.0
var _brilho := 1.0
var _doura := 1.0


func _init(rosto: Rosto, estilo: Dictionary, textura: int, calvicie: float, com_chapeu: bool) -> void:
	r = rosto
	s = r.s
	e = estilo
	tex = textura
	calv = calvicie
	chapeu = com_chapeu
	gris = float(r.p.get("gris", 0.0))
	cor = Fisico.cor_cabelo(r.p)
	var lu := cor.get_luminance()
	if cor.r > cor.b * 1.15: _doura = lerpf(1.0, 0.86, smoothstep(0.08, 0.16, lu) * (1.0 - smoothstep(0.35, 0.6, lu)))
	if String(r.p.cor).begins_with("ruivo"): _doura = 1.0      # o ruivo de verdade é cobre, não laranja
	if r.p.cor in ["platinado", "loiro_claro"] and gris < 0.5: _doura = 0.9      # o platinado esquenta na sombra: sem isso parece cabelo grisalho
	claro = cor.lerp(Color(1.0, 0.86, 0.66), 0.3 + 0.12 * lu)
	fundo = cor * lerpf(0.34, 0.56, smoothstep(0.15, 0.8, lu))
	fundo.a = 1.0
	rng.seed = int(r.p.semente) + 77
	_topo = float(e.t) * (1.0 - 0.75 * calv) * (0.12 if chapeu else 1.0)
	_lado = float(e.l) * (0.6 if chapeu else 1.0)
	_longo = float(e.c) > 0.3
	_abre = e.get("w", 1.0)
	_vira = e.get("vira", 0.0)
	_brilho = e.get("bri", 1.0)
	var f: String = e.get("f", "")
	var preso: String = e.get("p", "")
	if absf(float(e.r)) < 90.0:
		_jeito = "partido"
		_risca = float(e.r)
		if r.sy > 0.05: _risca = absf(_risca) * (1.0 if e.get("inv", false) else -1.0)
	elif f in ["tras", "topete", "espeto", "nago"]: _jeito = "tras"
	elif _longo and preso == "" or preso == "dreads":      # sem risca marcada o comprido também se abre no alto e desce pelos lados
		_jeito = "partido"
		_marca = false
	if preso in ["coque_alto", "rabo", "coque_baixo", "coque_m"]:
		_no = {"coque_alto": Vector3(0.0, -0.92, -0.4), "rabo": Vector3(0.0, -0.25, -1.0)}.get(preso, Vector3(0.0, 0.12, -1.0)).normalized()
	if f == "topete": _ergue = 1.2
	_rente_todo = _topo < 0.07 and not _longo and _no == Vector3.ZERO and preso == "" and f != "nago" and _brilho <= 1.2
	_p0 = linha(_risca)
	var fim := Vector3(_p0.x * 0.55, -0.82, -0.52).normalized()
	_np = fim.cross(_p0).normalized()
	if _np.x < 0.0: _np = -_np
	var c: Array = Relevo.CENAS.get(r.cena, Relevo.CENAS.estudio)
	_luz = Vector3(c[0].x * r.luz, c[0].y, c[0].z).normalized()
	_meio = (_luz + Vector3(0, 0, 1)).normalized()
	_forca = c[1]
	_luz_cor = Color(c[2])
	_amb = Color(c[4]) * float(c[3])


# ---------------------------------------------------------------- couro cabeludo

## Ponto do couro na direção dada, a partir do centro do crânio.
func couro(d: Vector3) -> Vector3:
	var y := -0.2 + d.y * (0.8 if d.y < 0.0 else 0.75)
	var h := sqrt(d.x * d.x + d.z * d.z)
	if h < 0.001: return Vector3(0, y, 0)
	return Vector3(d.x / h * r.meia(y), y, d.z / h * (Rosto.frente(y) if d.z > 0.0 else Rosto.nuca(y)))


static func normal(p: Vector3) -> Vector3:
	return Vector3(p.x * 2.25, (p.y + 0.2) * 1.5, p.z * 1.5).normalized()


## Direção no couro de quem está no giro e na altura dados.
static func rumo(graus: float, y: float) -> Vector3:
	var v := clampf((y + 0.2) / (0.8 if y < -0.2 else 0.75), -1.0, 1.0)
	var h := sqrt(1.0 - v * v)
	var a := deg_to_rad(graus)
	return Vector3(sin(a) * h, v, cos(a) * h)


## Altura onde o cabelo nasce em cada giro: 0 no meio da testa, 90 na orelha, 180 na nuca.
func altura(fi: float) -> float:
	var q := absf(fi)
	var y: float = -0.615 - 0.05 * r.p.testa_alt
	if q < 38.0: y += 0.045 * float(r.p.get("bico", 0.0)) * exp(-pow(q / 9.0, 2.0)) - 0.05 * sin(q / 38.0 * PI) * (1.0 - r.fem * 0.6)
	elif q < 62.0: y = lerpf(y, -0.38, smoothstep(38.0, 62.0, q))
	elif q < 76.0: y = lerpf(-0.38, -0.14, smoothstep(62.0, 76.0, q))
	elif q < 92.0: y = lerpf(-0.14, 0.03, smoothstep(76.0, 90.0, q))
	else: y = lerpf(0.03, 0.4, smoothstep(96.0, 150.0, q))
	if calv > 0.0:
		var rec := calv * (1.0 - smoothstep(52.0, 74.0, q)) * (0.75 + 0.55 * exp(-pow((q - 34.0) / 14.0, 2.0)))
		y = lerpf(y, -1.0, clampf(rec, 0.0, 0.97))
	return y


func linha(fi: float) -> Vector3:
	return rumo(fi, altura(fi))


## Quanto o penteado se afasta do couro naquele lugar.
func casca(d: Vector3) -> float:
	var alto := clampf(-d.y, 0.0, 1.0)
	var v := lerpf(_lado, _topo, pow(alto, 1.3))
	if _ergue > 0.0: v = lerpf(v, _topo * _ergue, smoothstep(0.05, 0.5, d.z) * smoothstep(0.3, 0.5, alto))
	if _jeito == "partido" and absf(_risca) > 8.0:
		var q := d.dot(_np) * -signf(_risca)
		v *= lerpf(0.72, 1.14, smoothstep(-0.25, 0.35, q))
	return v


## Para onde o pente leva o fio em cada ponto do couro.
func campo(d: Vector3) -> Vector3:
	var v: Vector3
	var alto := clampf(-d.y, 0.0, 1.0)
	if _no != Vector3.ZERO:
		v = _no - d
		if _jeito == "partido" and d.z > -0.1:      # antes de ir para trás, o fio se afasta da risca
			var q := d.dot(_np)
			v = v.normalized() + Vector3(signf(q), 0.25, 0.0) * (1.0 - smoothstep(0.0, 0.5, absf(q))) * 1.4
	elif _jeito == "partido":
		var q := d.dot(_np)
		var l := 1.0 if q > 0.0 else -1.0
		var k := clampf(absf(q) * 1.25, 0.0, 1.0)
		if _longo: v = Vector3(l, k * 0.9, lerpf(0.12, -0.1, k))
		else: v = Vector3(l * lerpf(1.0, 0.35, k), k * 0.55, lerpf(-0.42, -0.85, k))
	elif _jeito == "tras":
		v = Vector3(d.x * 0.5, 0.45 * (1.0 - alto) * smoothstep(0.35, 0.8, absf(d.x)), -1.0)
	else:
		v = d - _coroa
		v = v.rotated(d, 0.35)
		if d.z > 0.0: v.z += 0.4 * alto
		v.y += 0.4 * (1.0 - alto)
	var tras := smoothstep(-0.35, -0.75, d.z) * float(_no == Vector3.ZERO)
	if tras > 0.0: v = v.normalized().lerp(Vector3(d.x * 0.5, 1.0, -0.15), tras)
	v -= d * d.dot(v)
	return v.normalized() if v.length() > 0.001 else Vector3(0, 0, -1).slide(d).normalized()


# ---------------------------------------------------------------- crescer

func _guarda(p: PackedVector3Array, n: PackedVector3Array, w: float, ord: float, op := {}) -> void:
	if p.size() < 3: return
	pts.append(p)
	nor.append(n)
	larg.append(w)
	ordem.append(ord)
	tom.append(op.get("tom", rng.randfn(1.0, 0.1)))
	raiz.append(op.get("raiz", 0.0))
	ponta.append(op.get("ponta", 1.0))
	fios.append(op.get("fios", 9))
	_corda.append(op.get("corda", 0.0))
	_atras.append(op.get("atras", 0.0))
	_reto.append(op.get("lado", n))


## Uma mecha a partir da raiz. comp: comprimento; camada: 0 rente ao couro, 1 na superfície do penteado.
func _cresce(d0: Vector3, comp: float, camada: float, w: float, op := {}) -> void:
	var p := PackedVector3Array()
	var n := PackedVector3Array()
	var d := d0
	var ant := Vector3.ZERO
	var anda := 0.0
	var fim: float = float(e.c) * op.get("corte", 1.0) - (1.0 - camada) * 0.06
	var solta := false
	var az := 0.0
	var y0 := 0.0
	var q := Vector3.ZERO
	var lim: float = op.get("lim", -0.33)
	var inerc: float = op.get("inercia", 0.7)
	var alca: float = op.get("alca", 0.13)
	for k in 48:
		if not solta:
			if anda > comp: break
			var base := couro(d)
			var nn := normal(base)
			q = base + nn * (0.01 + casca(d) * camada * (1.0 - exp(-anda / alca)))
			p.append(q)
			n.append(nn)
			if _longo and _no == Vector3.ZERO and base.y > lim:
				solta = true
				az = atan2(q.x, q.z)
				var ga := rad_to_deg(absf(az))
				if ga < 96.0: az = signf(az) * deg_to_rad(lerpf(float(op.get("frente", 66.0)), 96.0, smoothstep(30.0, 96.0, ga)))
				y0 = q.y
				continue
			var v := campo(d)
			if ant != Vector3.ZERO: v = (v + ant * inerc).normalized()
			ant = v
			d = (d + v * PASSO * 1.28).normalized()
			anda += PASSO
		else:
			var y := q.y + PASSO
			if y > fim: break
			var t := clampf((y - y0) / maxf(fim - y0, 0.1), 0.0, 1.0)
			var diante := smoothstep(-0.35, 0.05, cos(az))
			var rx := lerpf(lerpf(0.48, 0.66, diante), 0.69 + _lado, camada) * lerpf(1.0, _abre, t * t) + _vira * pow(t, 4.0) * (0.6 + 0.4 * camada)
			var rz := lerpf(0.42, 0.62 + _lado, camada) if cos(az) > 0.0 else lerpf(0.3, 0.78 + _lado, camada) * lerpf(1.0, 0.72, t)
			q = Vector3(lerpf(q.x, sin(az) * rx, 0.36), y, lerpf(q.z, cos(az) * rz, 0.36))
			p.append(q)
			n.append(Vector3(sin(az), lerpf(-0.25, 0.22, t), cos(az)).normalized())
	var n0 := n.duplicate()
	_ondula(p, n, d0)
	var ord: float = camada * 0.9 - d0.y * 0.45 + (cos(az) * 0.25 if solta else 0.0) + float(op.get("sobe", 0.0))
	op.lado = n0
	_guarda(p, n, w, ord, op)


## Onda e cacho: a mecha oscila de lado e para fora, mais solta quanto mais longe da raiz. Vizinhas ondulam quase juntas.
func _ondula(p: PackedVector3Array, n: PackedVector3Array, d0: Vector3) -> void:
	if tex <= 0 or p.size() < 4: return
	var ond: float = e.get("ond", 1.0)
	var amp: float = [0.0, 0.036, 0.055, 0.03][tex] * ond
	var volta: float = [1.0, 0.62, 0.36, 0.2][tex]
	var fase: float = atan2(d0.x, d0.z) * 1.6 + rng.randfn(0.0, 0.5 if tex == 1 else 1.6)
	var m := p.size()
	var orig := p.duplicate()
	for k in m:
		var a := orig[maxi(k - 1, 0)]
		var b := orig[mini(k + 1, m - 1)]
		var tg := (b - a).normalized()
		var bi := tg.cross(n[k]).normalized()
		var anda := k * PASSO
		var g := amp * smoothstep(0.1, 0.75 if tex == 1 else 0.35, anda)
		var t := anda / volta * TAU + fase
		p[k] = orig[k] + bi * (sin(t) * g) + n[k] * (cos(t) * g * 0.7)
		n[k] = (n[k] - tg * (cos(t) * clampf(g * 9.0, 0.0, 0.55))).normalized()


## Espalha raízes por todo o couro coberto, em distância igual, e põe a beirada fina da testa e da risca.
func semeia() -> void:
	var deg: float = e.get("d", 0.0)
	_forra_pele(deg)
	var f: String = e.get("f", "")
	var preso: String = e.get("p", "")
	if calv > 0.97 and e.has("careca"):
		_rente(deg)
		_tapa()
		return
	if tex >= 3 and f != "nago" and preso == "":
		_crespo(deg)
		_tapa()
		return
	if f == "nago":
		_nago()
		_tapa()
		return
	if preso == "dreads":
		_cordas()
		_tapa()
		return
	if not _longo and _no == Vector3.ZERO: _rente(deg)
	if not _rente_todo:
		_espalha(deg)
		_beirada()
		if _jeito == "partido": _na_risca()
		_franja(f)
	if preso != "": _prende(preso)
	_tapa()


func _espalha(deg: float) -> void:
	var w := 0.07 if not _longo else 0.105
	if tex == 2: w *= 0.72
	var total := 560 if not _longo else 330
	if tex == 2: total = 560
	var ouro := PI * (3.0 - sqrt(5.0))
	for i in total:
		var y := 1.0 - 2.0 * (i + 0.5) / total
		var h := sqrt(1.0 - y * y)
		var d := Vector3(cos(ouro * i) * h, y, sin(ouro * i) * h)
		d = (d + Vector3(rng.randf_range(-0.05, 0.05), rng.randf_range(-0.05, 0.05), rng.randf_range(-0.05, 0.05))).normalized()
		var base := couro(d)
		var fi := rad_to_deg(atan2(d.x, d.z))
		var sobra := altura(fi) - base.y            # distância acima da linha do cabelo
		if sobra < 0.03: continue
		if calv > 0.3 and rng.randf() < (calv - 0.3) * smoothstep(-0.5, -0.8, base.y): continue
		var alto := clampf(-d.y, 0.0, 1.0)
		var comp := _comprimento(alto)
		var nn := normal(base)
		if casca(d) > 0.05 and sobra > 0.14 and not _some(nn, 0.0): _chao.append([base + nn * (0.4 * casca(d)), nn, 0.085, 1.0 - calv])
		if not _longo and _some(nn, comp): continue
		if not _longo and _no == Vector3.ZERO and alto < lerpf(0.3, 0.5, deg): continue
		var camada := rng.randf_range(0.45, 1.0) if not _longo else pow(alto, 0.7) * rng.randf_range(0.75, 1.0)
		_cresce(d, comp * rng.randf_range(0.8, 1.15), clampf(camada, 0.15, 1.0), w * rng.randf_range(0.75, 1.25), {"corte": rng.randf_range(0.93, 1.0)})


## A cor do cabelo no próprio couro: é o fundo entre as mechas, o raspado e o degradê. Quem pinta é a escultura da pele.
func _forra_pele(deg: float) -> void:
	if r.escultura == null: return
	var v := PackedFloat32Array(); v.resize(Relevo.NX * Relevo.NY)
	var forca := 1.0
	if e.t < 0.03 and e.get("f", "") != "nago": forca = 0.62
	elif _rente_todo: forca = 0.8
	elif e.get("f", "") == "nago": forca = 0.55
	var some := 1.0 - smoothstep(0.35, 1.0, calv) * 0.85
	for j in Relevo.NY:
		var y := -1.0 + 2.0 * j / (Relevo.NY - 1.0)
		if y > 0.42: break
		for i in Relevo.NX:
			var fi := rad_to_deg(asin(clampf(Relevo._xs[i], 0.0, 1.0)))
			var sobra := altura(fi) - y
			if sobra < -0.02: continue
			var alto := clampf((-0.2 - y) / 0.8, 0.0, 1.0)
			var falha := 0.0 if _longo else deg * (1.0 - smoothstep(0.08, 0.55, alto))
			v[j * Relevo.NX + i] = smoothstep(-0.015, 0.075 if not _rente_todo else 0.05, sobra) * forca * (1.0 - 0.72 * falha) * some
	r.escultura.pelo = v
	r.escultura.pelo_cor = Color(cor.r * 0.62, cor.g * 0.6, cor.b * 0.6)


## Leva o cabelo da frente para a grade da pintura da pele, para ele fazer sombra na testa, nas orelhas e no rosto.
func _tapa() -> void:
	if r.escultura == null: return
	var ar := Relevo.AREA
	var w := roundi(ar.size.x * r.malha)
	var h := roundi(ar.size.y * r.malha)
	var passo := ar.size.x / w
	var t := PackedFloat32Array(); t.resize(w * h); t.fill(-9.0)
	for i in pts.size():
		var p: PackedVector3Array = pts[i]
		var n: PackedVector3Array = nor[i]
		var rr := maxi(int(larg[i] * 0.42 / passo), 1)
		for k in range(1, p.size() - 1):
			var v := p[k]
			if v.y > 1.0: break
			if -n[k].x * r.sy + n[k].z * r.cy < 0.0: continue
			var z := -v.x * r.sy + v.z * r.cy
			var q := (_ponto(v) - ar.position) / passo
			var cx := int(q.x)
			var cy := int(q.y)
			for b in range(maxi(cy - rr, 0), mini(cy + rr, h - 1) + 1):
				for a in range(maxi(cx - rr, 0), mini(cx + rr, w - 1) + 1):
					if t[b * w + a] < z: t[b * w + a] = z
	r.tampa = t


## Cabelo curto dos lados e da nuca: fio por fio, deitado para baixo e para trás, mais ralo e mais rente perto da orelha.
## No corte bem baixo, cobre também o alto da cabeça.
func _rente(deg: float) -> void:
	var total := 2600 if not _rente_todo else 3400
	if r.malha < 50.0: total /= 2
	var ouro := PI * (3.0 - sqrt(5.0))
	for i in total:
		var y := 1.0 - 2.0 * (i + 0.5) / total
		if y < -0.62 and not _rente_todo: continue
		var h := sqrt(1.0 - y * y)
		var d := Vector3(cos(ouro * i) * h, y, sin(ouro * i) * h)
		var base := couro(d)
		var fi := rad_to_deg(atan2(d.x, d.z))
		var sobra := altura(fi) - base.y
		if sobra < rng.randf_range(-0.012, 0.03): continue
		if absf(fi) > 93.0 and base.y > -0.06: continue
		if calv > 0.25 and base.y < -0.3 and rng.randf() < calv * 1.05: continue
		var nn := normal(base)
		if -nn.x * r.sy + nn.z * r.cy < -0.2: continue
		var alto := clampf(-d.y, 0.0, 1.0)
		if not _rente_todo and alto > rng.randf_range(0.42, 0.62): continue
		var falha := deg * (1.0 - smoothstep(0.05, 0.5, alto))
		var comp := lerpf(0.05, 0.1 + 0.8 * _lado, smoothstep(0.0, 0.45, alto + 0.12 * (1.0 - deg))) * lerpf(1.0, 0.4, falha) * rng.randf_range(0.7, 1.2)
		if e.t < 0.03: comp = 0.022
		for j in 2:
			var de := (d + Vector3(rng.randf_range(-0.035, 0.035), rng.randf_range(-0.035, 0.035), rng.randf_range(-0.035, 0.035))).normalized()
			var v := Vector3(signf(d.x) * 0.1, 0.75, -0.7 * smoothstep(0.1, 0.5, absf(d.x)))
			if alto > 0.4: v = v.lerp(campo(d), smoothstep(0.4, 0.65, alto))
			v = (v - de * de.dot(v)).normalized()
			v = (v + Vector3(rng.randf_range(-0.2, 0.2), rng.randf_range(-0.2, 0.2), 0.0)).normalized()
			var alt := casca(de) * rng.randf_range(0.3, 1.0)
			var a := couro(de) + nn * (alt * 0.05 - 0.008)
			var b := couro((de + v * comp * 0.7).normalized()) + nn * (0.004 + alt * 0.5)
			var c := couro((de + v * comp * 1.35).normalized()) + nn * (0.004 + alt * 0.85)
			_pelos.append([a, b, c, nn, 1.0 - 0.55 * falha])


## A mecha inteira fica do lado de lá da cabeça?
func _some(n: Vector3, comp: float) -> bool:
	return -n.x * r.sy + n.z * r.cy < -0.35 - comp


func _comprimento(alto: float) -> float:
	if _longo: return 9.0
	if _no != Vector3.ZERO: return 0.95
	var cima := (0.34 if _jeito != "tras" else 0.62) + 1.4 * float(e.t)
	var lados := 0.2 + 1.2 * float(e.l)
	return lerpf(lados, cima, smoothstep(0.3, 0.75, alto))


## Fios finos na linha da testa, das têmporas e da costeleta: é onde se vê o cabelo sair da pele.
func _beirada() -> void:
	var n := 46
	for i in n:
		var fi := lerpf(-94.0, 94.0, (i + rng.randf()) / n)
		var d := rumo(fi, altura(fi) - rng.randf_range(0.0, 0.05))
		if _some(normal(couro(d)), 0.3): continue
		var alto := clampf(-d.y, 0.0, 1.0)
		if not _longo and _no == Vector3.ZERO and alto < 0.24: continue
		if calv > 0.25 and rng.randf() < calv: continue
		_cresce(d, _comprimento(alto) * rng.randf_range(0.7, 1.0), rng.randf_range(0.35, 0.75), rng.randf_range(0.04, 0.07), {"raiz": 1.0, "fios": 7, "sobe": 0.12, "tom": rng.randfn(0.96, 0.08), "corte": rng.randf_range(0.9, 1.0)})


## Os dois lados da risca, onde o cabelo se abre e aparece um fio de pele.
func _na_risca() -> void:
	var fim := Vector3(_p0.x * 0.55, -0.82, -0.52).normalized()
	var n := 17
	for l in [-1.0, 1.0]:
		for i in n:
			var u: float = (i + rng.randf_range(0.2, 0.8)) / n
			var d: Vector3 = (_p0.slerp(fim, u) + _np * (0.018 * float(l))).normalized()
			_cresce(d, _comprimento(clampf(-d.y, 0.0, 1.0)) * rng.randf_range(0.95, 1.2), rng.randf_range(0.85, 1.0), rng.randf_range(0.085, 0.125) if _longo else rng.randf_range(0.06, 0.09), {"raiz": 0.8 if _marca else 0.0, "fios": 10, "sobe": 0.3 + 0.12 * (1.0 - u), "corte": rng.randf_range(0.96, 1.02)})


# ---------------------------------------------------------------- franja, topete e presos

## Ponto na pele do rosto, no espaço da cabeça, afastado dz para fora.
func _testa(x: float, y: float, dz: float) -> Vector3:
	var m := maxf(r.meia(y), 0.05)
	var q := minf(absf(x) / m, 1.0)
	return Vector3(x, y, Rosto.frente(y) * sqrt(maxf(1.0 - pow(q, 2.3), 0.0)) + dz)


## Mecha por um caminho escolhido: curva macia pelos pontos dados, reamostrada em trechos iguais.
func _caminho(v: Array, w: float, ord: float, op := {}) -> void:
	var c := PackedVector3Array()
	for x in v: c.append(x)
	var total := 0.0
	for k in c.size() - 1: total += c[k].distance_to(c[k + 1])
	var n := clampi(int(total / PASSO) + 1, 4, 40)
	var p := PackedVector3Array()
	var nn := PackedVector3Array()
	for k in n + 1:
		var t := float(k) / n * (c.size() - 1)
		var j := mini(int(t), c.size() - 2)
		var q := c[j].cubic_interpolate(c[j + 1], c[maxi(j - 1, 0)], c[mini(j + 2, c.size() - 1)], t - j)
		p.append(q)
		nn.append(Vector3(q.x * 1.9, (q.y + 0.2) * 0.9, q.z * 1.4).normalized())
	if not op.get("liso", false): _ondula(p, nn, c[0].normalized())
	_guarda(p, nn, w, ord, op)


func _franja(f: String) -> void:
	var cima := _topo
	match f:
		"reta":
			for fila in 2:
				var n := 27 - fila * 3
				for i in n:
					var x := lerpf(-0.6, 0.6, (i + rng.randf_range(0.25, 0.75)) / n)
					var fim := -0.215 - 0.05 * absf(x) + 0.1 * smoothstep(0.42, 0.6, absf(x)) + rng.randf_range(-0.014, 0.014) - 0.02 * (1 - fila)
					var o := rumo(x / 0.62 * 58.0, -0.93 + 0.03 * fila)
					_caminho([couro(o) + normal(couro(o)) * cima * 0.4, _testa(x * 0.9, -0.76, 0.03 + cima * 0.6), _testa(x * 0.98, -0.5, 0.085), _testa(x, fim, 0.05)], rng.randf_range(0.06, 0.08), 1.25 + 0.2 * fila + rng.randf() * 0.1, {"ponta": 0.35, "fios": 10, "liso": tex < 2, "raiz": 0.8})
		"curta":
			for i in 34:
				var x := lerpf(-0.52, 0.52, (i + rng.randf()) / 34.0)
				var o := rumo(x / 0.6 * 56.0, rng.randf_range(-0.92, -0.8))
				_caminho([couro(o) + normal(couro(o)) * cima * 0.6, _testa(x * 0.96, -0.68, 0.05 + cima * 0.5), _testa(x + rng.randf_range(-0.04, 0.04), -0.48 + rng.randf_range(-0.05, 0.04), 0.03)], rng.randf_range(0.045, 0.075), 1.2 + rng.randf() * 0.3, {"fios": 8})
		"veu":
			for i in 15:
				var x := lerpf(-0.44, 0.44, (i + rng.randf_range(0.2, 0.8)) / 15.0)
				var o := rumo(x * 60.0, -0.9)
				_caminho([couro(o) + normal(couro(o)) * cima * 0.4, _testa(x * 0.8, -0.7, 0.06 + cima * 0.5), _testa(x * 1.0, -0.42, 0.09), _testa(x * 1.12 + rng.randf_range(-0.03, 0.03), -0.16 + 0.06 * absf(x) + rng.randf_range(-0.03, 0.03), 0.05)], rng.randf_range(0.03, 0.05), 1.3 + rng.randf() * 0.2, {"fios": 6, "ponta": 1.0, "liso": true, "raiz": 0.8})
		"caida":
			var v := -1.0 if rng.randf() < 0.5 else 1.0
			for i in 26:
				var x := lerpf(-0.54, 0.54, (i + rng.randf()) / 26.0)
				var alvo := -0.27 + rng.randf_range(-0.14, 0.05) + 0.1 * absf(x)
				var o := rumo(x / 0.6 * 52.0 - v * 10.0, rng.randf_range(-0.95, -0.84))
				_caminho([couro(o) + normal(couro(o)) * cima * rng.randf_range(0.4, 0.7), _testa(x * 0.9, -0.74, 0.03 + cima * 0.7), _testa(x + v * 0.05, -0.48, 0.1), _testa(x + v * rng.randf_range(0.06, 0.18), alvo, 0.045)], rng.randf_range(0.06, 0.1), 1.2 + rng.randf() * 0.35, {"fios": 9, "raiz": 0.7})
		"lado_curto":
			var l := -signf(_risca)
			for i in 20:
				var u := (i + rng.randf()) / 20.0
				var o := _p0.slerp(Vector3(_p0.x * 0.55, -0.82, -0.52).normalized(), u * 0.35)
				var t := lerpf(0.0, 0.16, u)
				_caminho([couro(o) + normal(couro(o)) * 0.03, _testa(_p0.x * 0.4 + l * 0.12, -0.72 - t * 0.6, 0.05 + cima * 0.75), _testa(l * 0.34, -0.58 - t, 0.06 + cima * 0.5), _testa(l * 0.55, -0.4 - t + rng.randf_range(-0.03, 0.03), 0.05)], rng.randf_range(0.06, 0.09), 1.35 - u * 0.2, {"raiz": 0.7})
		"cortina_curta":
			for l in [-1.0, 1.0]:
				for i in 15:
					var u := (i + rng.randf()) / 15.0
					var o := _p0.slerp(_coroa, u * 0.4)
					var x: float = l * lerpf(0.36, 0.56, 1.0 - u) + rng.randf_range(-0.03, 0.03)
					_caminho([couro(o) + normal(couro(o)) * 0.03, _testa(_p0.x * 0.4 + l * 0.12, -0.74 - 0.08 * u, 0.06 + cima * 0.8), _testa(x * 0.86, -0.46 - 0.1 * u, 0.12), _testa(x * 1.05, -0.12 - 0.16 * u + rng.randf_range(-0.04, 0.04), 0.05)], rng.randf_range(0.06, 0.09), 1.4 - u * 0.2, {"raiz": 0.7})
		"topete":
			var larg_: float = 32.0 if float(e.get("d", 0.0)) > 0.8 else 56.0
			var v := -1.0 if rng.randf() < 0.5 else 1.0
			for fila in 3:
				for i in 16:
					var fi := lerpf(-larg_, larg_, (i + rng.randf()) / 16.0)
					var o := rumo(fi, altura(fi) - 0.02 - 0.09 * fila)
					var b := couro(o)
					var alto := cima * rng.randf_range(0.95, 1.25) * (1.0 - 0.35 * pow(absf(fi) / 60.0, 2.0)) * (1.0 - 0.1 * fila)
					var x := b.x * 1.04
					_caminho([b, b + Vector3(v * 0.02, -0.55 * alto, 0.08), Vector3(x + v * 0.07, minf(b.y, -0.7) - alto * 0.98, b.z * 0.82), Vector3(x * 0.9 + v * 0.14, minf(b.y, -0.8) - alto * 1.02, b.z * 0.4)], rng.randf_range(0.07, 0.105), 1.45 - fila * 0.12 + rng.randf() * 0.05, {"raiz": 0.8 if fila == 0 else 0.0, "fios": 11, "ponta": 0.6})
		"espeto":
			for fila in 4:
				var n := 22
				for i in n:
					var fi := lerpf(-80.0, 80.0, (i + rng.randf()) / n)
					var o := rumo(fi, lerpf(altura(fi) - 0.01, -0.97, fila / 4.0))
					var b := couro(o)
					var nn := (normal(b) + Vector3(rng.randf_range(-0.3, 0.3), -0.25, rng.randf_range(-0.2, 0.3))).normalized()
					var c := (0.13 + cima * 0.9) * rng.randf_range(0.8, 1.25)
					_caminho([b, b + nn * c * 0.5 + Vector3(0, 0.0, 0.02), b + nn * c + Vector3(rng.randf_range(-0.05, 0.05), 0.02, 0.0)], rng.randf_range(0.06, 0.09), 1.0 + (3 - fila) * 0.12 + rng.randf() * 0.1, {"raiz": 0.7 if fila == 0 else 0.0, "fios": 7, "ponta": 1.0})
		"rolos":
			for l in [-1.0, 1.0]: _bolo(Vector3(l * 0.3, -0.84, 0.42), 0.215, Vector3(l * 0.55, -0.1, 0.8), 1.6)


## Cabelo enrolado em volta de um eixo: coque, rolo dos anos 40.
func _bolo(c: Vector3, q: float, eixo: Vector3, ord: float, atras := false) -> void:
	eixo = eixo.normalized()
	var a := eixo.cross(Vector3(0.3, 1.0, 0.1)).normalized()
	var b := eixo.cross(a).normalized()
	for i in 30:
		var u := lerpf(-0.96, 0.96, (i * 7 % 30 + rng.randf()) / 30.0)      # do fundo para a frente ao longo do eixo
		var rr := q * sqrt(maxf(1.0 - u * u, 0.03))
		var ini := rng.randf() * TAU
		var p := PackedVector3Array()
		var n := PackedVector3Array()
		var tor := rng.randf_range(0.1, 0.35)
		for k in 9:
			var t := ini + k * 0.42
			var uu := clampf(u + tor * (k / 8.0 - 0.5), -0.98, 0.98)
			var d := (a * cos(t) + b * sin(t)) * sqrt(maxf(1.0 - uu * uu, 0.03)) + eixo * uu
			p.append(c + d * q * rng.randf_range(0.985, 1.015))
			n.append(d.normalized())
		_guarda(p, n, rr * 0.34 + 0.02, ord + 0.1 * u + rng.randf() * 0.02, {"ponta": 0.8, "raiz": 0.5, "fios": 10, "atras": 1.0 if atras else 0.0})


func _prende(como: String) -> void:
	match como:
		"coque_alto": _bolo(Vector3(0.0, -1.13, -0.3), 0.27, Vector3(0.2, 0.75, 0.6), -2.0)
		"coque_m": _bolo(Vector3(0.0, -1.02, -0.34), 0.2, Vector3(0.2, 0.75, 0.6), -2.0)
		"coque_baixo": _bolo(Vector3(-0.22 * signf(r.sy + 0.01), 0.24, -0.82), 0.27, Vector3(0.2, 0.2, -1.0), -2.0, true)
		"rabo":
			var l := -signf(r.sy + 0.01)
			for i in 26:
				var g := Vector3(rng.randfn(0.0, 0.09), rng.randfn(0.0, 0.09), 0.0)
				var f := rng.randf_range(1.75, 2.0)
				_caminho([Vector3(0.0, -0.28, -0.92) + g * 0.4, Vector3(l * 0.2, -0.42, -1.2) + g, Vector3(l * 0.62, -0.05, -1.12) + g * 1.6, Vector3(l * 0.78, 0.7, -0.8) + g * 2.0, Vector3(l * 0.7, 1.4, -0.6) + g * 1.8, Vector3(l * 0.6, f, -0.5) + g * 0.8], rng.randf_range(0.09, 0.14), 0.4 + rng.randf() * 0.4, {"fios": 11})
		"trancas":
			for l in [-1.0, 1.0]:
				_tranca([Vector3(l * 0.62, 0.12, -0.1), Vector3(l * 0.7, 0.5, 0.05), Vector3(l * 0.72, 1.0, 0.28), Vector3(l * 0.66, 1.6, 0.42), Vector3(l * 0.62, 2.25, 0.45)], 0.21, 15, l * r.sy > 0.16)


## Trança: três mechas que se revezam por cima. Cada gomo é uma mecha curta, da beira para o meio.
func _tranca(v: Array, w: float, gomos := 15, atras := false) -> void:
	var c := PackedVector3Array()
	for x in v: c.append(x)
	for g in gomos * 2:
		var l := -1.0 if g % 2 else 1.0
		var t0 := float(g) / (gomos * 2) * (c.size() - 1)
		var t1 := minf(t0 + 2.6 / (gomos * 2) * (c.size() - 1), c.size() - 1.0)
		var a := _na_curva(c, t0)
		var b := _na_curva(c, t1)
		var eixo := (b - a).normalized()
		var fora := eixo.cross(Vector3(0, 0, 1)).normalized() * l
		var q := w * lerpf(1.0, 0.5, float(g) / (gomos * 2))
		var p := PackedVector3Array()
		var n := PackedVector3Array()
		for k in 6:
			var u := k / 5.0
			var x := lerpf(0.36, -0.24, u) + 0.16 * sin(u * PI)
			p.append(a.lerp(b, u) + fora * (x * q) + Vector3(0, 0, 0.09 * sin(u * PI)))
			n.append((Vector3(0, -0.1, 1.0) + fora * lerpf(0.95, -0.5, u) + eixo * lerpf(-0.5, 0.5, u)).normalized())
		_guarda(p, n, q * 0.5, 2.0 + g * 0.01, {"fios": 9, "ponta": 0.5, "raiz": 0.3, "tom": rng.randf_range(0.9, 1.08), "atras": 1.0 if atras else 0.0})


static func _na_curva(c: PackedVector3Array, t: float) -> Vector3:
	var j := mini(int(t), c.size() - 2)
	return c[j].cubic_interpolate(c[j + 1], c[maxi(j - 1, 0)], c[mini(j + 2, c.size() - 1)], t - j)


## Tranças rentes ao couro, da testa para trás, com a pele aparecendo entre as fileiras.
func _nago() -> void:
	for i in 17:
		var fi := lerpf(-84.0, 84.0, i / 16.0)
		var d := linha(fi)
		var p: Array = []
		for k in 13:
			var b := couro(d)
			if _some(normal(b), -0.1) and k > 2: break
			p.append(b + normal(b) * 0.025)
			var v := Vector3(-d.x * 0.16, -0.12 if absf(fi) > 50.0 else 0.0, -1.0)
			v = (v - d * d.dot(v)).normalized()
			d = (d + v * 0.1).normalized()
		if p.size() < 3: continue
		var c := PackedVector3Array()
		for x in p: c.append(x)
		var gomos := int(c.size() * 3.2)
		for g in gomos:
			var l := -1.0 if g % 2 else 1.0
			var t := float(g) / gomos * (c.size() - 1.2)
			var a := _na_curva(c, t)
			var b2 := _na_curva(c, minf(t + 0.75, c.size() - 1.0))
			var nn := normal(a)
			var fora := (b2 - a).normalized().cross(nn).normalized() * l
			var q := PackedVector3Array()
			var n2 := PackedVector3Array()
			for k in 4:
				var u := k / 3.0
				q.append(a.lerp(b2, u) + fora * lerpf(0.042, -0.016, u) + nn * (0.02 * sin(u * PI)))
				n2.append((nn + fora * lerpf(0.8, -0.5, u)).normalized())
			_guarda(q, n2, 0.052, 0.2 - fi * fi * 0.00001 + g * 0.001, {"fios": 4, "ponta": 0.5, "raiz": 0.4})


## Dreads e tranças soltas: cordas que nascem do couro e caem, cada uma torcida.
func _cordas() -> void:
	var n := 150
	var ouro := PI * (3.0 - sqrt(5.0))
	var fina: bool = e.g == "f"
	for i in n:
		var y := 1.0 - 2.0 * (i + 0.5) / n
		var h := sqrt(1.0 - y * y)
		var d := Vector3(cos(ouro * i) * h, y, sin(ouro * i) * h)
		var sobra := altura(rad_to_deg(atan2(d.x, d.z))) - couro(d).y
		if sobra < 0.02: continue
		var w := rng.randf_range(0.062, 0.078) if fina else rng.randf_range(0.085, 0.115)
		_cresce(d, 9.0, clampf(pow(-minf(d.y, 0.0), 0.7) * rng.randf_range(0.8, 1.0), 0.2, 1.0), w, {"corte": rng.randf_range(0.8, 1.03), "ponta": 0.35, "fios": 0, "corda": 1.0})
	for l in [-1.0, 1.0]:
		for i in 9:
			var d: Vector3 = (_p0.slerp(_coroa, i / 9.0) + _np * (0.05 * float(l))).normalized()
			_cresce(d, 9.0, 0.95, 0.07 if fina else 0.1, {"corte": rng.randf_range(0.85, 1.03), "ponta": 0.35, "fios": 0, "corda": 1.0, "sobe": 0.3})


## Cabelo crespo: uma massa de molinhas. O volume vem do penteado; a luz, da forma redonda.
func _crespo(deg: float) -> void:
	if _topo < 0.05:
		_rente(deg)
		return
	var ouro := PI * (3.0 - sqrt(5.0))
	var desce: float = maxf(float(e.c), 0.0) if _longo or _lado > 0.12 else -9.0
	var grao := 0.029 if _topo > 0.15 else 0.021
	var total := int(4200.0 * (1.0 + 2.2 * (_topo + _lado))) if _topo > 0.15 else 5600
	if r.malha < 50.0: total /= 2
	for i in total:
		var y := 1.0 - 2.0 * (i + 0.5) / total
		var h := sqrt(1.0 - y * y)
		var d := Vector3(cos(ouro * i) * h, y, sin(ouro * i) * h)
		var base := couro(d)
		var fi := rad_to_deg(atan2(d.x, d.z))
		var lim := altura(fi)
		if desce > -5.0 and absf(fi) > 60.0: lim = maxf(lim, desce * smoothstep(60.0, 82.0, absf(fi)))
		var sobra := lim - base.y
		if sobra < rng.randf_range(-0.01, 0.025): continue
		if calv > 0.25 and rng.randf() < calv * smoothstep(-0.35, -0.6, base.y): continue
		var nn := normal(base)
		if base.y > -0.1: nn = Vector3(sin(deg_to_rad(fi)), 0.15 * (base.y + 0.1), cos(deg_to_rad(fi))).normalized()
		var vz := -nn.x * r.sy + nn.z * r.cy
		if vz < -0.25: continue
		var falha := 0.0 if _longo else deg * (1.0 - smoothstep(0.08, 0.5, clampf(-d.y, 0.0, 1.0)))
		if falha > 0.0 and rng.randf() < falha * 0.7: continue
		var alt := casca(d) * smoothstep(0.0, 0.22, sobra + 0.04)
		if desce > -5.0 and base.y > -0.25: alt *= sqrt(maxf(1.0 - pow((base.y + 0.25) / (desce + 0.33), 2.0), 0.02))      # a massa fecha redonda embaixo
		if desce > -5.0 and base.y > 0.0: base = Vector3(sin(deg_to_rad(fi)) * 0.66, base.y, cos(deg_to_rad(fi)) * 0.6)
		var camada := pow(rng.randf(), 0.6) if alt > 0.06 else rng.randf()
		if alt > 0.05 and i % 9 == 0 and sobra > 0.12: _chao.append([base + nn * (alt * rng.randf_range(0.1, 0.8)), nn, minf(0.08, sobra * 0.5), 1.0])
		_molas.append([base + nn * (alt * camada * rng.randf_range(0.96, 1.05)), nn, camada, grao * rng.randf_range(0.7, 1.25) * (1.0 - 0.45 * falha)])


# ---------------------------------------------------------------- luz

func _gira(v: Vector3) -> Vector3:
	var z := -v.x * r.sy + v.z * r.cy
	return Vector3(v.x * r.cy + v.z * r.sy, v.y * r.cp - z * r.sp, z * r.cp + v.y * r.sp)


func _ponto(p: Vector3) -> Vector2:
	var q := r.proj(p.x, minf(p.y, 1.0), p.z)
	if p.y > 0.7:      # o que passa do queixo pende reto, mesmo com a cabeça inclinada
		var reto := Vector2(p.x * r.cy + p.z * r.sy, p.y)
		q = q.lerp(reto, smoothstep(0.7, 1.1, p.y))
	return q


## Projeta e ilumina todas as mechas de uma vez.
func prepara() -> void:
	if _vista.size(): return
	var idx := range(pts.size())
	idx.sort_custom(func(a, b): return ordem[a] < ordem[b])
	var base := Color(cor.r, cor.g, cor.b)
	var bri := _brilho * (1.0 - 0.5 * calv)
	var lu := cor.get_luminance()
	var branco := _luz_cor * Color(0.94, 0.96, 1.0).lerp(Color(1.0, 0.86, 0.62), smoothstep(0.08, 0.2, lu)) * (lerpf(0.34, 0.22, smoothstep(0.1, 0.7, lu)) * bri)
	var quente := claro * (0.42 * bri)
	for i in idx:
		var p: PackedVector3Array = pts[i]
		var n: PackedVector3Array = nor[i]
		var n0: PackedVector3Array = _reto[i]
		var m := p.size()
		var q := PackedVector2Array(); q.resize(m)
		var c := PackedColorArray(); c.resize(m)
		var fr := PackedByteArray(); fr.resize(m)
		var tem := 0
		for k in m: q[k] = _ponto(p[k])
		var tm: float = tom[i]
		var camada := clampf(ordem[i], 0.0, 1.0)
		for k in m:
			var nn := _gira(n[k])
			var tg := _gira((p[mini(k + 1, m - 1)] - p[maxi(k - 1, 0)]).normalized())
			var frente := -n0[k].x * r.sy + n0[k].z * r.cy > -0.16 and _atras[i] == 0.0
			fr[k] = 1 if frente else 0
			if frente: tem |= 1
			else: tem |= 2
			var tl := tg.dot(_luz)
			var dif := sqrt(maxf(1.0 - tl * tl, 0.0))
			var som := smoothstep(-0.55, 0.75, nn.dot(_luz))
			var t1 := (tg - nn * 0.16).normalized().dot(_meio)
			var t2 := (tg + nn * 0.2).normalized().dot(_meio)
			var e1 := pow(maxf(1.0 - t1 * t1, 0.0), 34.0) * som
			var e2 := pow(maxf(1.0 - t2 * t2, 0.0), 7.0) * som
			var u := float(k) / (m - 1)
			var oc := lerpf(0.62, 1.0, camada) * lerpf(0.9 if not _marca else (0.66 if _longo else 0.8), 1.0, smoothstep(0.0, 0.22, u))
			var v := base * (_amb * 1.5 + _luz_cor * (_forca * 1.02 * dif * (0.16 + 0.84 * som))) * (oc * tm)
			v += quente * (e2 * oc * tm) + branco * (e1 * oc)
			# Fundo nunca vira cinza: a sombra do cabelo guarda a cor dele.
			v = v.lerp(fundo, 0.16 * (1.0 - som))
			c[k] = _tonal(v)
		_vista.append([q, c, fr, tem, larg[i], raiz[i], ponta[i], fios[i], _corda[i]])


# ---------------------------------------------------------------- traço

func _n(x: float) -> String:
	return str(int(x * 1000.0))


## Curva macia pelos meios dos trechos. Continua um caminho já aberto quando pedido.
func _curva(q: PackedVector2Array, segue := false) -> String:
	var t := PackedStringArray()
	var m := q.size()
	t.append(("L" if segue else "M") + _n(q[0].x) + " " + _n(q[0].y))
	for k in range(1, m - 1):
		var a := q[k]
		var b := (a + q[k + 1]) * 0.5 if k < m - 2 else q[k + 1]
		t.append("Q" + _n(a.x) + " " + _n(a.y) + " " + _n(b.x) + " " + _n(b.y))
	if m == 2: t.append("L" + _n(q[1].x) + " " + _n(q[1].y))
	return "".join(t)


## Degradê ao longo da mecha, com as cores que a luz deu a cada ponto.
func _degrade(q: PackedVector2Array, c: PackedColorArray, vezes: float, soma: float, rz: float, pn: float) -> String:
	var a := q[0]
	var eixo := q[-1] - a
	var comp := maxf(eixo.length_squared(), 0.0001)
	var t := PackedStringArray()
	var ant := -1.0
	var m := q.size()
	for k in m:
		var o := clampf((q[k] - a).dot(eixo) / comp, 0.0, 1.0)
		if o <= ant + 0.004 and k > 0 and k < m - 1: continue
		o = maxf(o, ant)
		ant = o
		var v := c[k]
		var al := 1.0
		if rz > 0.0 and k == 0: al = 1.0 - rz
		elif rz > 0.0 and k == 1: al = 1.0 - rz * 0.35
		if pn > 0.0 and k == m - 1: al = minf(al, 1.0 - pn)
		v = Color(minf(v.r * vezes + soma, 1.0), minf(v.g * vezes + soma, 1.0), minf(v.b * vezes + soma, 1.0))
		t.append('<stop offset="%.3f" stop-color="#%s" stop-opacity="%.2f"/>' % [o, v.to_html(false), al])
	s.n += 1
	s.defs.append('<linearGradient id="g%d" gradientUnits="userSpaceOnUse" x1="%s" y1="%s" x2="%s" y2="%s">%s</linearGradient>' % [s.n, _n(a.x), _n(a.y), _n(q[-1].x), _n(q[-1].y), "".join(t)])
	return "url(#g%d)" % s.n


## Luz de um ponto solto do penteado, de 0 (sombra) a 1.
func _claridade(n: Vector3) -> float:
	return smoothstep(-0.5, 0.95, _gira(n).dot(_luz))


func _cor_em(k: float) -> Color:
	var v := Color(cor.r, cor.g, cor.b) * (_amb * 1.5 + _luz_cor * (_forca * (0.12 + 0.8 * k)))
	v += claro * (0.16 * k * k)
	return _tonal(v)


## O claro comprime no canal mais alto e guarda a cor; o castanho puxa para o dourado, não para o rosa.
func _tonal(v: Color) -> Color:
	v.b *= _doura
	var mx := maxf(v.r, maxf(v.g, v.b))
	if mx > 0.7:
		var k := (0.7 + 0.27 * tanh((mx - 0.7) / 0.42)) / mx
		v = Color(v.r * k, v.g * k, v.b * k).lerp(Color(1.0, 0.97, 0.9), 0.35 * smoothstep(0.8, 1.7, mx))
	return Color(clampf(v.r, 0.0, 1.0), clampf(v.g, 0.0, 1.0), clampf(v.b, 0.0, 1.0), 1.0)


## O escuro por baixo das mechas, para a pele não aparecer entre elas.
func _forra() -> void:
	var por := {}
	for v in _chao:
		var nn := _gira(v[1])
		if nn.z < 0.12: continue
		var k := Vector2i(int(_claridade(v[1]) * 3.99), int(float(v[3]) * 4.0))
		if not por.has(k): por[k] = PackedStringArray()
		var q: float = float(v[2]) * clampf(nn.z * 1.7, 0.3, 1.0)
		var c := _ponto(v[0]) - Vector2(nn.x, nn.y).normalized() * (q * (1.0 - nn.z) * 0.9)      # na beira da cabeça o fundo recua: quem faz a silhueta é o fio
		por[k].append("M%s %sa%s %s 0 1 0 %s 0a%s %s 0 1 0 %s 0Z" % [_n(c.x - q), _n(c.y), _n(q), _n(q), _n(q * 2.0), _n(q), _n(q), _n(-q * 2.0)])
	var ks := por.keys()
	ks.sort()
	for k in ks:
		var c := _cor_em(k.x / 4.0) * 0.55
		s.corpo.append('<path d="%s" fill="#%s" fill-opacity="%.2f"/>' % ["".join(por[k]), Color(c.r, c.g, c.b).to_html(false), clampf(0.25 + 0.22 * k.y, 0.0, 1.0) * (1.0 - 0.8 * calv)])


## A linha de pele onde o cabelo se abre.
func _pele_da_risca() -> void:
	if _jeito != "partido" or not _marca or calv > 0.5 or tex >= 3 or chapeu: return
	var fim := Vector3(_p0.x * 0.55, -0.82, -0.52).normalized()
	var q := PackedVector2Array()
	for k in 9:
		var d := _p0.slerp(fim, k / 8.0)
		var b := couro(d)
		if _gira(normal(b)).z < 0.08: break
		q.append(_ponto(b + normal(b) * 0.3 * casca(d)))
	if q.size() < 3: return
	var d2 := _curva(q)
	var c := r.sombra(0.3)
	for v in [[0.05, 0.25], [0.028, 0.5], [0.014, 0.6]]:
		s.corpo.append('<path d="%s" fill="none" stroke="#%s" stroke-width="%s" stroke-opacity="%s"/>' % [d2, c.to_html(false), _n(v[0]), v[1]])


## As molinhas do crespo, das fundas e escuras às de fora, que pegam a luz.
func _molinhas() -> void:
	if _molas.is_empty(): return
	var por := {}
	for v in _molas:
		var nn := _gira(v[1])
		var cam: float = v[2]
		var k := _claridade(v[1]) * lerpf(0.35, 1.0, cam) + rng.randf_range(-0.1, 0.08)
		var b := Vector2i(int(cam * 2.99), int(clampf(k, 0.0, 1.0) * 6.99))
		if not por.has(b): por[b] = PackedStringArray()
		var c := _ponto(v[0])
		var q: float = v[3]
		var g := rng.randf() * TAU
		var ach := rng.randf_range(0.55, 1.0)
		var eixo := rng.randf() * PI
		var gx := Vector2(cos(eixo), sin(eixo))
		var gy := gx.orthogonal() * ach
		var volta := 0.9 if rng.randf() < 0.5 else -0.9
		var pt := PackedVector2Array()
		for j in 8:
			var t := g + j * volta
			pt.append(c + (gx * cos(t) + gy * sin(t)) * q * (1.0 - 0.075 * j) + Vector2(0.0, 0.004 * j))
		por[b].append(_curva(pt))
	var ks := por.keys()
	ks.sort()
	var brilho := claro * 0.2
	for k in ks:
		var c := _cor_em(k.y / 6.0) * lerpf(0.62, 1.05, k.x / 2.0)
		if k.y >= 5: c += brilho * (k.y - 4)
		s.corpo.append('<path d="%s" fill="none" stroke="#%s" stroke-width="%s" stroke-linecap="round" stroke-opacity="0.92"/>' % ["".join(por[k]), Color(clampf(c.r, 0, 1), clampf(c.g, 0, 1), clampf(c.b, 0, 1)).to_html(false), _n(0.0125 if _topo > 0.15 else 0.0095)])


func _pelinhos() -> void:
	var por := {}
	for v in _pelos:
		var kk := clampf(_claridade(v[3]) + rng.randf_range(-0.22, 0.22), 0.0, 1.0)
		var k := Vector2i(int(kk * 5.99), int(float(v[4]) * 2.99))
		if not por.has(k): por[k] = PackedStringArray()
		var a := _ponto(v[0])
		var b := _ponto(v[1])
		var c := _ponto(v[2])
		por[k].append("M%s %sQ%s %s %s %s" % [_n(a.x), _n(a.y), _n(b.x), _n(b.y), _n(c.x), _n(c.y)])
	var ks := por.keys()
	ks.sort()
	for k in ks:
		var g := "%s" % _cor_em(k.x / 5.0).to_html(false)
		s.corpo.append('<path d="%s" fill="none" stroke="#%s" stroke-width="%s" stroke-opacity="%.2f" stroke-linecap="round"/>' % ["".join(por[k]), g, _n((0.0075 + 0.002 * k.y) * _fino), 0.42 + 0.2 * k.y])


## Desenha as mechas da parte pedida: 1 na frente do rosto, 0 atrás da cabeça.
func desenha(parte: int) -> void:
	prepara()
	s.corpo.append('<g transform="scale(%s)">' % VIDRO)
	if parte == 1:
		_forra()
		_pele_da_risca()
		_pelinhos()
		_molinhas()
	for v in _vista:
		if not (int(v[3]) & (1 if parte == 1 else 2)): continue
		var fr: PackedByteArray = v[2]
		var m := fr.size()
		var k := 0
		while k < m:
			if fr[k] != parte:
				k += 1
				continue
			var ini := k
			while k < m and fr[k] == parte: k += 1
			_mecha(v, maxi(ini - 1, 0), mini(k, m - 1))
	if parte == 1 and r.malha >= 42.0: _soltos()
	s.corpo.append("</g>")


## Fios que escapam do penteado: finos, quase transparentes, um pouco afastados do volume. Tiram o recorte duro da silhueta.
func _soltos() -> void:
	if _brilho > 1.2 or chapeu or pts.size() < 40 or _rente_todo or tex >= 3: return
	var por := [PackedStringArray(), PackedStringArray()]
	for n in 90:
		var i := rng.randi() % pts.size()
		if ordem[i] < 0.55 or _corda[i] > 0.0: continue
		var p: PackedVector3Array = pts[i]
		var no: PackedVector3Array = nor[i]
		var m := p.size()
		if m < 5: continue
		var a := rng.randi_range(0, m / 3)
		var b := mini(m, a + rng.randi_range(4, 14))
		var fora := rng.randf_range(0.015, 0.05)
		var vai := Vector3(rng.randf_range(-0.05, 0.05), rng.randf_range(-0.03, 0.03), 0.0)
		var q := PackedVector2Array()
		for k in range(a, b):
			if _gira((_reto[i] as PackedVector3Array)[k]).z < -0.1: break
			var t := float(k - a) / maxf(b - a - 1, 1.0)
			q.append(_ponto(p[k] + no[k] * fora * sin(t * 2.4) + vai * t * t))
		if q.size() < 4: continue
		por[1 if _claridade(no[a]) > 0.55 else 0].append(_curva(q))
	for k in 2:
		if por[k].is_empty(): continue
		s.corpo.append('<path d="%s" fill="none" stroke="#%s" stroke-width="%s" stroke-opacity="0.6" stroke-linecap="round"/>' % ["".join(por[k]), _cor_em(0.35 + 0.6 * k).to_html(false), _n(0.0055)])


func _mecha(v: Array, a: int, b: int) -> void:
	if b - a < 2: return
	# Mecha que dá a volta é partida onde se afasta mais da reta entre as pontas: o degradê é reto.
	var tudo: PackedVector2Array = v[0]
	var ini := tudo[a]
	var fim := tudo[b]
	var corda := maxf(ini.distance_to(fim), 0.001)
	var pior := 0.0
	var onde := -1
	var nrm := (fim - ini).orthogonal() / corda
	for k in range(a + 1, b):
		var dd := absf((tudo[k] - ini).dot(nrm))
		if dd > pior:
			pior = dd
			onde = k
	if pior > corda * 0.42 and b - a > 5:
		onde = clampi(onde, a + 2, b - 2)
		_mecha(v, a, mini(onde + 1, b))
		_mecha(v, onde, b)
		return
	var q := tudo.slice(a, b + 1)
	var c := (v[1] as PackedColorArray).slice(a, b + 1)
	var m := q.size()
	var total := tudo.size() - 1
	var w: float = v[4]
	var rz: float = v[5] if a == 0 else 0.0
	var pn: float = v[6] if b == total else 0.0
	var lados := PackedVector2Array(); lados.resize(m)
	for k in m:
		var g := (q[mini(k + 1, m - 1)] - q[maxi(k - 1, 0)]).normalized().orthogonal()
		var u := float(a + k) / total
		var af := lerpf(0.55 if v[5] > 0.0 or _longo else 0.25, 1.0, smoothstep(0.0, 0.25, u)) * lerpf(1.0, 0.16, float(v[6]) * smoothstep(0.55, 1.0, u))
		lados[k] = g * (w * 0.5 * af)
	var esq := PackedVector2Array(); esq.resize(m)
	var dir := PackedVector2Array(); dir.resize(m)
	for k in m:
		esq[k] = q[k] + lados[k]
		dir[m - 1 - k] = q[k] - lados[k]
	s.corpo.append('<path d="%s%sZ" fill="%s"/>' % [_curva(esq), _curva(dir, true), _degrade(q, c, 0.8, 0.0, rz, pn * 0.5)])
	if v[8] > 0.0:      # corda: riscos tortos de um lado e a luz do outro
		var escuro := PackedStringArray()
		var luz_ := PackedStringArray()
		for k in range(0, m - 1):
			for z in 2:
				var u := z * 0.5
				var a1 := q[k].lerp(q[k + 1], u) + lados[k] * 0.78
				var b1 := q[k].lerp(q[mini(k + 1, m - 1)], minf(u + 0.55, 1.0)) - lados[k] * 0.78
				escuro.append("M%s %sL%s %s" % [_n(a1.x), _n(a1.y), _n(b1.x), _n(b1.y)])
				var a2 := a1.lerp(b1, 0.2) + (q[k + 1] - q[k]) * 0.16
				var b2 := a1.lerp(b1, 0.75) + (q[k + 1] - q[k]) * 0.16
				luz_.append("M%s %sL%s %s" % [_n(a2.x), _n(a2.y), _n(b2.x), _n(b2.y)])
		s.corpo.append('<path d="%s" fill="none" stroke="%s" stroke-width="%s" stroke-opacity="0.5" stroke-linecap="round"/>' % ["".join(escuro), _degrade(q, c, 0.45, 0.0, 0.0, 0.0), _n(w * 0.16)])
		s.corpo.append('<path d="%s" fill="none" stroke="%s" stroke-width="%s" stroke-opacity="0.4" stroke-linecap="round"/>' % ["".join(luz_), _degrade(q, c, 1.35, 0.02, 0.0, 0.0), _n(w * 0.12)])
		return
	# Fios: uns fundos, uns médios, uns claros, cada qual com o mesmo degradê da mecha um pouco mais escuro ou claro.
	var fina := r.malha >= 60.0
	var nf: int = (int(v[7]) * 8 / 5 if fina else int(v[7])) if r.malha >= 42.0 else maxi(int(v[7]) * 2 / 3, 2)      # miniatura: menos fios, que nem apareceriam
	var tons := [PackedStringArray(), PackedStringArray(), PackedStringArray()]
	for j in nf:
		var x := (j + rng.randf()) / nf * 2.2 - 1.1
		var tor := rng.randf_range(-0.25, 0.25)
		var fio := PackedVector2Array()
		var i0 := rng.randi_range(0, mini(2, m - 3)) if rng.randf() < 0.5 else 0
		var i1 := m - 1 - (rng.randi_range(0, mini(3, m - i0 - 3)) if rng.randf() < 0.5 else 0)
		for k in range(i0, i1 + 1): fio.append(q[k] + lados[k] * (x + tor * sin(k * 0.55 + j)))
		if fio.size() < 3: continue
		var qual := 0 if rng.randf() < 0.36 else (1 if rng.randf() < 0.5 else 2)
		tons[qual].append(_curva(fio))
	var prata := gris > 0.05 and gris < 0.9
	for t in 3:
		if tons[t].is_empty(): continue
		var g: String
		match t:
			0: g = _degrade(q, c, 0.52, 0.0, rz, pn)
			1: g = _degrade(q, c, 1.0, 0.0, rz, pn)
			_: g = _degrade(q, c, 1.16, 0.03 + (0.16 * minf(gris * 2.0, 1.0) if prata else 0.0), rz, pn)
		s.corpo.append('<path d="%s" fill="none" stroke="%s" stroke-width="%s" stroke-opacity="%s" stroke-linecap="round"/>' % ["".join(tons[t]), g, _n([0.011, 0.012, 0.0085][t] * (0.72 if fina else 1.0)), [0.55, 0.8, 0.8][t]])
