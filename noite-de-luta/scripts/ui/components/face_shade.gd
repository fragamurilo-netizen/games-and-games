class_name FaceShade
extends RefCounted
## Luz do rosto por malha, a mesma ideia da luz dos uniformes (KitShade). O rosto vira um relevo
## (uma altura em cada ponto: crânio, testa, arco das sobrancelhas, órbitas, globo ocular, nariz
## com dorso, ponta e asas, maçãs, sulco nasolabial, boca, lábios e queixo) em vez de manchas de
## luz pintadas. Do relevo saem:
## - a luz direta pela normal, com a pele "enrolando" a luz na passagem para a sombra;
## - a sombra projetada: o nariz na bochecha e no lábio, o arco da sobrancelha no olho, o lábio
##   de baixo no queixo;
## - a oclusão dos vincos (cantos dos olhos, asas do nariz, sulco nasolabial, cantos da boca);
## - o brilho da pele oleosa (testa, dorso e ponta do nariz, maçãs, queixo, lábio de baixo).
## Tudo é pintado numa grade uniforme recortada no contorno da cabeça. As camadas (sombra, luz e
## brilho) são desenhadas por cima da pele, dos olhos, da boca e da barba, e essas peças passam a
## fazer parte do mesmo volume. Por enquanto é um teste: liga com PortraitView.mesh_light.

const LIGHT := Vector3(-0.74, -0.46, 0.5)
## Luminância da pele chapada que fica embaixo da luz (a do rosto de frente no modelo antigo).
const BASE := 0.97
## Profundidade da cabeça (em meias larguras do rosto) e expoente do perfil: a frente do rosto é
## mais plana que uma esfera e vira rápido nas laterais.
const DEPTH := 1.1
const PROFILE := 1.75
## Largura da faixa da borda em que a cabeça vira para longe da câmera (1.64, `_round_dome`), em
## meias larguras do rosto, e o quanto a distância até o contorno é alisada antes. Com faixa estreita
## (0,6) o meio do rosto ficava um prato claro e chapado até a borda, que trocava de uma vez para a
## orelha e o pescoço (cara de máscara); com 1,1 a cabeça vai virando desde as maçãs, como uma cabeça
## de verdade. O alisamento maior apaga o vinco que a distância faz no meio da testa e do queixo.
const DOME_R := 1.1
const DOME_BLUR := 0.2
const SKULL_N := 2.35
## Quanto a luz "enrola" além do terminador (espalhamento sob a pele). 1.58: 0,26 (era 0,32), com a
## luz principal mais alta e mais de lado. 1.64: 0,3, com a luz mais de frente.
const WRAP := 0.3
## Painel alto à esquerda. A luz de recorte oposta e o rebatedor
## frontal separam os planos do rosto junto à têmpora e à mandíbula.
const KEY := Vector3(-0.55, -0.757, 0.543)
const KEY_K := 1.14
const CAST := 0.572
const AMB := 0.182
## Força dos volumes do rosto (nariz, olhos, boca) sobre a cabeça na grade de luz (1.58: era 1,0).
const FACE_RELIEF := 1.18
## Força dos volumes do rosto sobre o perfil da cabeça (nariz, órbitas, maçãs, boca, queixo).
const RELIEF := 1.22
## Penumbra da sombra projetada (fonte de luz grande, como um softbox).
const PENUMBRA := 0.5
## Modo de depuração das ferramentas: 0 normal, 1 só a luz em cinza.
static var debug := 0
const CRANIAL := preload("res://assets/anatomy/cranial.json")
static var _planes := _decode_planes()


# O cache é só de leitura. Miniaturas, perfis e a thread dos retratos
# reutilizam os mesmos campos, inclusive no primeiro elenco de uma carreira.
static func _decode_planes() -> Array[PackedFloat32Array]:
	var atlas: Array[PackedFloat32Array] = []
	for source in CRANIAL.data["forms"]:
		var raw := Marshalls.base64_to_raw(source)
		var field := PackedFloat32Array()
		field.resize(raw.size() >> 1)
		for i in field.size():
			field[i] = raw.decode_s16(i * 2) / 16384.0
		atlas.append(field)
	return atlas


var _surface := PackedFloat32Array()
var _surface_w := 0
var _surface_h := 0
var _asymmetry := 0.0
var _lean := 0.0

var _pv: PortraitView
var _a := 1.4
var _E := 0.0
var _X := 0.0
var _N := 0.0
var _M := 0.0
var _NW := 0.0
var _BW := 0.0
var _MW := 0.0
var _ND := 0.0
var _k := PackedFloat32Array()
var _lip_profile := PackedVector4Array()
var _ll := 0.0
var _mw := 0.0
var _malar := Vector2(0.57, 0.16)
var _cheek_pad := 1.0
var _masseter := 1.0
var _brace := 0.0
var _buccal := 1.0
var _chin_pad := 1.0
var _chin_span := 1.0
var _maxilla := Vector2(1.0, 0.051)
var _malar_angle := 0.19
var _malar_lift := Vector2.ZERO
var _brow_tension := 0.0
var _brow_height := 0.0
var _brow_left := PackedVector2Array()
var _brow_right := PackedVector2Array()
var _lid_left := PackedVector3Array()
var _lid_right := PackedVector3Array()
var _cornea := Vector2.ZERO
var _dimple := 0.0
var _cheek_drop := 0.0
var _alar_slope := 0.0
var _lip_peaks := 0.135
var _skin_gloss := 1.0
var _tipw := 1.0
var _chin_len := 0.0
var _alar_y := 0.0
var _alar_round := 1.0
var _tip_z := 1.0
var _split := 0.0
# Olho (1.56): meia largura, abertura de cima e de baixo (meias larguras do rosto) e o tipo de pálpebra
var _ew := 0.2
var _orbit_y := Vector2.ZERO
var _orbit_slope := Vector2.ZERO
var _socket_l := Vector2.ZERO
var _socket_r := Vector2.ZERO
var _portrait := false
var _arch := 0.0
var _jaw_plane := 0.0
var _lid_weight := 0.0
var _hurt_side := 0.0
var _swelling := Vector3.ZERO
var _eup := 0.085
var _elo := 0.055
var _mono := 0.0
var _hood := 0.0
var _epi := 0.0
## Luz de beleza (rostos femininos): refletor mais de frente e sombra projetada mais leve.
var _soft := 0.0
var _anat_k := 0.27
var _fem_k := 1.0
var _hw_tab := PackedFloat32Array()
var _rx_tab := PackedFloat32Array()
# Grade em unidades do rosto (x = u, y = v * fh / fw: a mesma escala nos dois eixos)
var _o := Vector2.ZERO
var _st := 0.03
var _nx := 0
var _ny := 0
var _h := PackedFloat32Array()
var _in := PackedByteArray()
## Perfil da cabeça em cada ponto da grade (1 na frente do rosto, 0 no contorno).
var _d := PackedFloat32Array()
# Luz final em cada ponto da grade e as cores das camadas (para `lit`)
var _val := PackedFloat32Array()
var _specular := PackedFloat32Array()
var _warm := Color.BLACK
var _deep := Color.BLACK
var _lift := Color.WHITE
var _lift_cap := 0.5


## Desenha a luz por malha no retrato `pv` (com _setup feito), por cima do que já está no rosto.
static func paint(pv: PortraitView) -> FaceShade:
	var fs := FaceShade.new()
	fs._setup(pv)
	fs._run()
	return fs


## Cor que a pele `base` ganha no ponto `q` (em meias larguras do rosto, a partir do centro da
## cabeça) depois das camadas de sombra e de luz (1.64). Serve para o granulado e os poros que vão
## por cima da luz: com a cor crua da pele eles clareavam as sombras em pontinhos (pele de lixa,
## parte da "cara de máscara").
func lit(base: Color, q: Vector2) -> Color:
	if _val.is_empty():
		return base
	var vv := _at(_val, q)
	var ad := clampf(-vv / (BASE - 0.12), 0.0, 0.95)
	var c := base.lerp(_warm.lerp(_deep, smoothstep(0.08, 0.45, ad)), ad)
	return c.lerp(_lift, clampf(vv / 0.4, 0.0, _lift_cap))


## O acabamento dos poros usa a mesma energia especular da superfície.
func gloss(q: Vector2) -> float:
	return 0.0 if _specular.is_empty() else smoothstep(0.027, 0.644, _at(_specular, q))


func _setup(pv: PortraitView) -> void:
	_pv = pv
	var f: Dictionary = pv._f
	_a = pv._fh / pv._fw
	_E = pv._E
	_X = pv._X
	_N = pv._N
	_M = pv._M
	_NW = pv._NW
	_BW = pv._BW
	_MW = pv._MW
	_ND = pv._ND
	_k = pv._k
	# O volume segue os quatro contornos que o retrato acabou de pintar.
	# Em meio sorriso a luz sobe de um lado só e acompanha o canto da boca.
	_ll = FaceGen.lip_heights(f).y
	_mw = pv._uv(pv._mouth_upper_edge[-1]).x
	_lip_profile.resize(pv._mouth_top.size())
	for i in _lip_profile.size():
		_lip_profile[i] = Vector4(pv._uv(pv._mouth_top[i]).y, pv._uv(pv._mouth_upper_edge[i]).y,
			pv._uv(pv._mouth_line[i]).y, pv._uv(pv._mouth_lo[i]).y)
	_cheek_pad = clampf(float(f.get("cheek_pad", 1.0)), 0.31, 1.65)
	_cheek_drop = float(f.get("cheek_drop", 0.0))
	_masseter = float(f.get("masseter", 1.0))
	_brace = float(f.get("jaw_clench", 0.0))
	_buccal = float(f.get("buccal", 1.0))
	_chin_pad = float(f.get("chin_pad", 1.0))
	_chin_span = float(f.get("chin_span", 1.0))
	_maxilla = Vector2(float(f.get("maxilla_span", 1.0)), float(f.get("maxilla_depth", 0.051)))
	_malar_angle = float(f.get("malar_angle", 0.19))
	_brow_tension = float(f.get("brow_in", 0.0))
	_brow_height = 0.053 * float(f.get("brow_raise", 0.0))
	_dimple = float(f.get("dimple", 0.0))
	var pull := float(f.get("malar_pull", 1.0))
	var offset := float(f.smirk) * 0.61
	_malar_lift = Vector2(clampf(f.smile - offset, -0.35, 1.08), clampf(f.smile + offset, -0.35, 1.08)) * pull
	_malar = Vector2(_X + pv._EW * 0.57 * float(f.get("malar_width", 1.0)), _E + float(f.get("malar_height", 0.16)))
	_alar_slope = float(f.get("alar_slope", 0.0))
	_lip_peaks = float(f.get("lip_bow_span", 0.135))
	_skin_gloss = float(f.get("skin_gloss", 1.0))
	_tipw = float(f.get("nose_tip_width", 1.0))
	_alar_y = float(f.get("alar_height", 0.0))
	_alar_round = float(f.get("alar_round", 1.0))
	_tip_z = clampf(float(f.get("nose_tip_projection", 1.0)), 0.70, 1.32)
	_split = float(f.get("nose_tip_split", 0.0))
	_chin_len = float(f.get("chin_len", 0.0))
	_ew = maxf(0.08, pv._EW)
	_orbit_y = (Vector2(pv._orbit_y(-1.0), pv._orbit_y(1.0)) - Vector2.ONE * pv._hc.y) / pv._fh
	_orbit_slope = Vector2.ONE * (-0.675 * pv._eye_tilt() / _ew)
	_portrait = pv.athlete_portrait
	_arch = pv._arch_relief
	_jaw_plane = pv._jaw_plane
	_lid_weight = 0.76 if int(f.expr) == 7 else 0.0
	if pv.recovery.x != PortraitView.Recovery.NONE:
		_hurt_side = float(pv.recovery.z)
		_swelling[pv.recovery.x - 1] = pv._recovery_strength()
	_eup = clampf(pv._eye_up_u, 0.03, 0.16)
	_elo = clampf(pv._eye_lo_u, 0.02, 0.1)
	# Quando a expressão ou a lesão afeta só um olho, a dobra da luz
	# precisa acompanhar a abertura de cada pálpebra separadamente.
	_socket_l = Vector2(_eup, _elo)
	_socket_r = _socket_l
	if pv._eye_fin.size() == 2:
		_socket_l = pv._eye_fin[0].aperture
		_socket_r = pv._eye_fin[1].aperture
		# Registra sobrancelha e margens no plano da malha. A direção
		# dos arcos é sempre do canto interno para a têmpora.
		for side in 2:
			var eye: Dictionary = pv._eye_fin[side]
			var brow := PackedVector2Array()
			for p: Vector2 in pv._brow_paths[side]:
				var q := pv._uv(p)
				brow.append(Vector2(absf(q.x), q.y))
			var lid := PackedVector3Array()
			_cornea[side] = (absf(eye.ic.x - pv._hc.x) / pv._fw - _X) / _ew
			for j in eye.upper.size():
				lid.append((Vector3(eye.upper[j].y, eye.lower[j].y, eye.arch[j].y) - Vector3.ONE * pv._hc.y) / pv._fw)
			# O eixo da órbita passa pelos dois cantos reais deste olho.
			# Isso inclui a pequena elevação do canto externo ao sorrir.
			_orbit_y[side] = (lid[0].x + lid[-1].x) * 0.5 / _a
			_orbit_slope[side] = (lid[-1].x - lid[0].x) * 0.5 / _ew
			if side == 0:
				_brow_left = brow
				_lid_left = lid
			else:
				_brow_right = brow
				_lid_right = lid
	_mono = 1.0 if bool(f.get("monolid", false)) else 0.0
	_hood = clampf((0.6 if bool(f.get("hooded", false)) else 0.0) + float(f.get("lid", 0.0)) + 0.6 * float(f.get("hood_outer", 0.0)), 0.0, 1.0)
	_epi = clampf(float(f.get("epicanthic", 0.0)) + 0.5 * _mono, 0.0, 1.0)
	_soft = pv._soft
	# O relevo medido (crânios reais) marca bem osso e músculo, mas forte demais vira dobras
	# atravessando as bochechas (rosto amassado), sobretudo nos rostos femininos
	_anat_k = 0.51 if f.get("fem", false) else 0.59
	# Atletas mulheres: sulcos e bochecha funda mais leves (no mesmo valor dos homens envelheciam o rosto)
	_fem_k = 0.6 if f.get("fem", false) else 1.0
	_build_surface(f)
	_hw_tab.resize(257)
	_rx_tab.resize(257)
	for i in 257:
		_hw_tab[i] = pv._hw(float(i) / 256.0)
		_rx_tab[i] = pv._skull_rx(float(i) / 256.0)


## Cada identidade combina três volumes registrados na altura dos olhos, nariz e boca.
## O campo guarda deslocamentos do osso e tecido. Cor, olhos e luz são calculados à parte.
func _build_surface(f: Dictionary) -> void:
	var data: Dictionary = CRANIAL.data
	_surface_w = data["half_width"]
	_surface_h = data["height"]
	var start := 6 if f.get("fem", false) else 0
	var rng := RandomNumberGenerator.new()
	rng.seed = int(f["cranial_seed"]) if f.has("cranial_seed") else int(f["texture_seed"]) ^ 0x5d41a9
	var wa := rng.randf()
	var wb := rng.randf()
	if wa + wb > 1.0:
		wa = 1.0 - wa
		wb = 1.0 - wb
	var wc := 1.0 - wa - wb
	# A semente define o mesmo crânio ao envelhecer. Todos os campos
	# têm olhos, base do nariz, lábios e queixo nas mesmas linhas.
	var mature := smoothstep(25.0, 66.0, float(f.get("age", 27)))
	_surface.resize(_surface_w * _surface_h)
	_surface.fill(0.0)
	var weights := Vector3(wa, wb, wc)
	for j in 6:
		var weight := weights[j % 3] * (1.0 - mature if j < 3 else mature)
		if weight <= 0.0:
			continue
		var plane := _planes[start+j]
		for i in _surface.size():
			_surface[i] += weight * plane[i]
	_asymmetry = rng.randf_range(-0.009, 0.009)
	_lean = clampf(1.15 - float(f.get("fat", 0.15)) * 0.8, 0.72, 1.12)


func _registered_row(v: float) -> float:
	if v < _E:
		return 0.48 * inverse_lerp(-1.02, _E, v)
	if v < _N:
		return lerpf(0.48, 0.67, inverse_lerp(_E, _N, v))
	if v < _M:
		return lerpf(0.67, 0.79, inverse_lerp(_N, _M, v))
	return lerpf(0.79, 1.0, inverse_lerp(_M, 1.0 + _chin_len, v))


func _anatomy(u: float, v: float, row: float, half_width: float) -> float:
	var x := u / maxf(0.06, half_width)
	# O interior acompanha a distância dos olhos e a largura do nariz e da boca.
	var eye_band := exp(-pow((v - _E) / 0.19, 2.0))
	var nose_band := exp(-pow((v - _N) / 0.14, 2.0))
	var lip_band := exp(-pow((v - _M) / 0.13, 2.0))
	var shift := (0.414 - _X / maxf(0.4, half_width)) * eye_band
	shift += (0.21 - _NW) * nose_band + (0.40 - _MW) * lip_band
	x += signf(x) * shift * smoothstep(0.0, 0.24, absf(x)) * (1.0 - smoothstep(0.64, 1.0, absf(x)))
	x -= _ND * nose_band
	var sx := clampf(absf(x) * (_surface_w - 1), 0, _surface_w - 1.001)
	var sy := clampf((row + _asymmetry * x * eye_band * 0.28) * (_surface_h - 1), 0, _surface_h - 1.001)
	var ix := int(sx)
	var iy := int(sy)
	var i := iy * _surface_w + ix
	var z := lerpf(lerpf(_surface[i], _surface[i+1], sx-ix), lerpf(_surface[i+_surface_w], _surface[i+_surface_w+1], sx-ix), sy-iy)
	# A rotação lateral da cabeça já entra em _round_dome. Retirar
	# a curvatura média do atlas antes de cruzar com a silhueta evita
	# um segundo rebordo luminoso entre a maçã e a orelha.
	return z + x * x * (0.455 + 0.114 * smoothstep(0.54, 0.78, row))


static func _g2(x: float, y: float, sx: float, sy: float) -> float:
	return exp(-(x * x) / (sx * sx) - (y * y) / (sy * sy))


static func _tab(t: PackedFloat32Array, x: float) -> float:
	var fx := clampf(x, 0.0, 1.0) * 256.0
	var i := mini(int(fx), 255)
	return lerpf(t[i], t[i + 1], fx - i)


# ---------------------------------------------------------------------------
# Relevo
# ---------------------------------------------------------------------------

## Perfil da cabeça: 1 na frente do rosto, 0 no contorno (a borda vira para longe da câmera).
## (1.64: só diz o que está dentro da cabeça; a altura de verdade sai de `_round_dome`.)
func _dome(u: float, v: float) -> float:
	var au := absf(u)
	var top := 0.0
	var low := 0.0
	if v < 0.06:
		var up := maxf(0.0, -v) / 1.02
		if up < 1.0:
			var rx := _tab(_rx_tab, up)
			var th := pow(pow(au / rx, SKULL_N) + pow(up, SKULL_N), 1.0 / SKULL_N)
			if th < 1.0:
				top = pow(1.0 - pow(th, PROFILE), 1.0 / PROFILE)
	if v > -0.12:
		var vv := maxf(v, 0.0) / (1.0 + _chin_len * smoothstep(0.7, 1.0, v))
		if vv < 1.0:
			var x := au / maxf(_tab(_hw_tab, vv), 0.001)
			if x < 1.0:
				# Na vertical o rosto é quase reto da testa à boca e o queixo vira para baixo
				low = pow(1.0 - pow(x, PROFILE), 1.0 / PROFILE) * pow(1.0 - pow(vv, 4.0), 0.25)
	if v <= -0.12:
		return top
	if v >= 0.06:
		return low
	return lerpf(top, low, smoothstep(-0.12, 0.06, v))


## Altura do rosto em (u, v), em meias larguras do rosto. 0 fora da cabeça.
func _height(u: float, v: float) -> float:
	var d := _dome(u, v)
	if d <= 0.0:
		return 0.0
	return DEPTH * d + RELIEF * _relief(u, v) * smoothstep(0.0, 0.4, d)


## A linha do osso orbital acompanha o supercílio ao franzir a testa
## e subir uma sobrancelha. A pele é móvel sobre o osso, portanto só
## uma parte do deslocamento chega à crista.
func _brow_contour(u: float, neutral: float) -> float:
	var path := _brow_left if u < 0.0 else _brow_right
	if path.size() < 2:
		return neutral
	var t := clampf(inverse_lerp(path[0].x, path[-1].x, absf(u)), 0.0, 1.0) * (path.size() - 1)
	var i := mini(int(t), path.size() - 2)
	return lerpf(neutral, lerpf(path[i].y, path[i + 1].y, t - i), 0.69)


## Mesma amostra para o relevo e para o recorte da córnea. Devolve
## a pálpebra superior, a inferior e a dobra do tarso em unidades de fw.
func _lid_section(u: float, ex: float) -> Vector3:
	var lid := _lid_left if u < 0.0 else _lid_right
	var t := clampf(0.5 + 0.5 * ex, 0.0, 1.0) * (lid.size() - 1)
	var i := mini(int(t), lid.size() - 2)
	return lid[i].lerp(lid[i + 1], t - i)


func _aperture(q: Vector2) -> float:
	var x := absf(q.x) - _X
	if absf(x) >= _ew or absf(q.y / _a - _E) > 0.23:
		return 0.0
	if _lid_left.is_empty():
		return 0.0
	var bounds := _lid_section(q.x, x / _ew)
	var inside := minf(q.y - bounds.x, bounds.y - q.y)
	return smoothstep(-_st, _st, inside)


## Volumes do rosto por cima do perfil da cabeça.
func _relief(u: float, v: float) -> float:
	var k := _k
	var au := absf(u)
	var E := _E
	var X := _X
	var N := _N
	var M := _M
	var h := 0.0
	# Testa: bossas frontais; têmporas fundas
	h += 0.032 * _g2(au - 0.3, v + 0.55, 0.27, 0.219)
	if _brow_tension > 0.18 and v > E - 0.41 and v < E and au < 0.31:
		# Corrugador e prócero convergem na raiz nasal. A contração
		# arredonda o volume antes de projetar a sombra da sobrancelha.
		var fold := 0.054 + 0.24 * (E - v)
		h += _brow_tension * 0.032 * _g2(au - fold, v - E + 0.171, 0.052, 0.113)
		h -= _brow_tension * 0.017 * _g2(au - fold + 0.053, v - E + 0.143, 0.036, 0.108)
	if _hurt_side != 0.0 and v > E - 0.43 and v < N + 0.05:
		# O edema é uma alteração da superfície, sob a mesma luz da
		# pele. Nenhuma medida da cabeça é gravada no lutador.
		if _swelling.y > 0.0:
			h += _swelling.y * 0.082 * _g2(u - _ND * 0.61 - 0.032 * _hurt_side, v - E - 0.189, 0.141, 0.148)
		elif u * _hurt_side > 0.0:
			if _swelling.x > 0.0:
				h += _swelling.x * 0.047 * _g2(au - X - 0.138, v - E + 0.165, 0.141, 0.086)
			else:
				h += _swelling.z * 0.119 * _g2(au - X - 0.036, v - E - 0.083, 0.245, 0.084)
				h += _swelling.z * 0.085 * _g2(au - X - 0.062, v - E + 0.087, 0.211, 0.072)
	h -= (0.04 + 0.07 * k[18] + 0.04 * k[15]) * _g2(au - 0.9, v + 0.28, 0.14, 0.22)
	# Arco das sobrancelhas e glabela (entre elas); logo acima, um leve afundamento
	var brow := E - 0.161 - _brow_height + _brow_tension * 0.089 * (0.47 - au)
	if v > E - 0.434 and v < E + 0.099:
		brow = _brow_contour(u, brow)
		h += (0.042 + 0.084 * k[1]) * _g2(au - X * 0.96, v - brow, 0.34, 0.089)
		# O arco se une à raiz do nariz e à borda externa da órbita.
		h += (0.018 + 0.021 * _brow_tension) * _g2(au - X + 0.158, v - brow - 0.021, 0.127, 0.081)
		h += 0.031 * _arch * _g2(au - X - 0.248, v - brow - 0.087, 0.133, 0.153)
	h += (0.033 + 0.018 * _brow_tension) * k[1] * _g2(u, v - (E - 0.13), 0.127, 0.077)
	h -= 0.015 * _g2(au - 0.3, v - (E - 0.3), 0.25, 0.06)
	# Órbitas: fundas no canto de dentro e embaixo do arco; o globo ocular estufa as pálpebras
	# 1.28.2: órbita mais funda (o olho boiava na pele lisa, cara de desenho); mais leve nelas
	# 1.56: órbita, globo e pálpebras esculpidos em volta da abertura de verdade do olho (_eye_relief)
	h += _eye_relief(u, v)
	# Olheira funda, bolsas
	if k[28] > 0.0:
		h -= 0.03 * k[28] * _g2(au - X * 0.8, v - (E + 0.16), 0.14, 0.03)
	if k[17] > 0.01:
		h += 0.025 * k[17] * _g2(au - X, v - (E + 0.12), 0.13, 0.03)
	# A crista do zigoma parte do canto externo da órbita. A gordura malar
	# fica mais próxima do nariz e acompanha a idade e o sorriso, enquanto
	# o osso continua no mesmo lugar. O feixe do masseter é mais posterior.
	var lateral := au - _malar.x
	var malar_y := _malar.y - _malar_angle * lateral
	var lift := _malar_lift.x if u < 0.0 else _malar_lift.y
	var pad_y := malar_y + 0.08 + _cheek_drop - 0.062 * lift
	h += (0.029 + 0.04 * k[6] + 0.057 * _arch) * _g2(lateral, v - malar_y, 0.32, 0.193)
	h += (0.057 + 0.079 * lift) * _cheek_pad * _g2(lateral + 0.154 - 0.067 * lift, v - pad_y, 0.305, 0.252)
	h -= (0.012 * _arch + 0.153 * k[7]) * _fem_k * _g2(lateral - 0.034, v - (pad_y + 0.192), 0.209, 0.257)
	if _portrait:
		# Relevo sob o arco orbital e transição entre a maçã e a mandíbula.
		h -= 0.029 * _fem_k * _g2(au - X, v - E + 0.047, 0.29, 0.116)
		h += (0.022 + 0.024 * _arch) * _g2(lateral, v - malar_y, 0.234, 0.121)
		h -= 0.042 * _lean * _fem_k * _g2(lateral + 0.032, v - pad_y - 0.167, 0.19, 0.187)
	# O ventre do masseter se projeta ao apertar a mandíbula e afina
	# na inserção. A almofada bucal preenche a depressão à sua frente.
	if v > -0.12:
		# O apoio do canino conecta a asa do nariz ao volume sobre o lábio.
		var canine := au - _maxilla.x * (0.208 + 0.43 * (v - N))
		h += _maxilla.y * _g2(canine, v - N + 0.041, 0.214, 0.221) * smoothstep(-0.12, 0.05, v)
		var jaw_axis := au - 0.764 + 0.154 * v - 0.026 * _brace - 0.046 * _jaw_plane
		h += (0.032 + 0.039 * _fem_k + 0.051 * _brace + 0.029 * _jaw_plane) * _masseter * _lean * _g2(jaw_axis, v - 0.487, 0.154, 0.223)
		h += 0.069 * (_buccal - 0.64) * _g2(lateral + 0.129, v - 0.354 + 0.072 * lift, 0.245, 0.208)
		if lift > 0.22 and v > N:
			h -= 0.027 * _dimple * lift * _g2(au - _mw - 0.073, v - M + 0.071 * lift, 0.055, 0.083)
	h -= 0.014 * _g2(au - X + 0.045, v - (E + 0.113), 0.204, 0.067)
	h += 0.015 * _g2(au - 0.19, v - (N - 0.058), 0.099, 0.071)
	if k[19] > 0.01:
		h += 0.035 * k[19] * _g2(au - 0.45, v - 0.2, 0.15, 0.09)
	if k[20] > 0.01:
		h += 0.05 * k[20] * _g2(au - 0.55, v - 0.45, 0.22, 0.16)
	if k[16] > 0.01:
		h += 0.035 * k[16] * _g2(au - _MW * 1.7, v - 0.8, 0.1, 0.08)
	# Arco dos dentes: a região da boca vem para a frente; queixo (mais leve que os outros volumes:
	# com o RELIEF forte o focinho saía com contorno)
	h += (0.031 + 0.47 * _maxilla.y) * _g2(u, v - (M - 0.04), 0.414 * _maxilla.x, 0.212)
	var menton := 0.857 + _chin_len * 0.45
	h += 0.073 * _chin_pad * _g2(u, v - menton, 0.319 * _chin_span, 0.152)
	# 1.58: almofada do queixo (o músculo mentual), uma bola baixa logo acima da ponta
	h += (0.013 + 0.018 * _brace) * _g2(au - 0.063 * _chin_span, v - menton + 0.017, 0.124, 0.084)
	# A face anterior do queixo se encaixa entre os depressores da
	# boca. O sulco oblíquo afina gradualmente em direção à mandíbula.
	if v > M - 0.13:
		var lower := v - M - 0.104
		h -= 0.019 * _lean * _g2(au - _mw - 0.4 * lower, lower, 0.083, 0.152)
		h += 0.026 * _fem_k * _g2(au - 0.51 + 0.55 * lower, lower, 0.144, 0.128)
	if k[9] > 0.0:
		h -= 0.022 * k[9] * _g2(u, v - 0.9, 0.03, 0.06)
	h += _nose(u, v)
	h += _lips(u, v)
	h += 0.93 * _fem_k * _nasolabial(au, v)
	return h


## Órbita, globo ocular e pálpebras (1.56), em unidades do olho: `ex` vai de -1 no canto de dentro a
## 1 no de fora e `ey` (mesma escala) cresce para baixo, 0 no meio do olho. Numa foto de frente com a
## luz de cima é isso que dá vida ao olhar: o arco da sobrancelha acende, logo abaixo dele a órbita
## cai na sombra (mais funda no canto de dentro, ao lado da raiz do nariz), a pálpebra de cima
## estufa sobre o globo até a dobra, a de baixo faz uma borda e embaixo dela vem o sulco da olheira.
## Pálpebra única: sem dobra, mais cheia e a órbita rasa. Encapuzada: a pele da dobra desce sobre
## a pálpebra. Antes era uma depressão larga e um calombo redondo (o olho boiava num buraco liso).
func _eye_relief(u: float, v: float) -> float:
	# Mapeia cada globo na posição desenhada, inclusive o eixo
	# entre os cantos do olho. Assim a sombra não cruza a íris.
	var ex := (absf(u) - _X) / _ew
	var ey := (v - (_orbit_y.x if u < 0.0 else _orbit_y.y)) * _a / _ew
	ey -= _orbit_slope[0 if u < 0.0 else 1] * ex
	if ey < -3.2 or ey > 2.6 or ex < -2.2 or ex > 2.4:
		return 0.0
	var k := _k
	var deep := clampf(k[0], 0.2, 1.8)
	var opening := _socket_l if u < 0.0 else _socket_r
	var up := opening.x / _ew
	var lo := opening.y / _ew
	var mono := _mono
	var fem := 1.0 - _fem_k
	var h := 0.0
	# Fossa da órbita (larga) e o bolso escuro no alto do canto de dentro
	var sock := (0.158 + 0.113 * deep) * (1.0 - 0.45 * mono) * (1.0 - 0.25 * fem)
	h -= sock * exp(-pow((ex + 0.12) / 1.45, 2.0) - pow((ey + 0.35) / 1.05, 2.0))
	h -= (0.028 + 0.032 * deep) * (1.0 - 0.5 * mono) * _g2(ex + 1.05, ey + 0.58, 0.54, 0.67)
	# Globo e pálpebra de cima: uma cúpula da linha dos cílios até a dobra. A borda de cima da cúpula
	# é a dobra; embaixo ela se perde na pálpebra de baixo
	var crease := up + lerpf(0.417, 0.309, _hood) + 0.13 * mono
	var ry_up := crease + 0.1
	var ry_lo := lo + 0.55
	var yy := ey + 0.04
	var r2 := pow(ex / 1.12, 2.0) + pow(yy / (ry_up if yy < 0.0 else ry_lo), 2.0)
	if r2 < 1.0:
		# A curvatura muda aos poucos. Uma emenda horizontal entre
		# hemisférios criava uma faixa de luz cortando ambos os cantos.
		var cap := pow(1.0 - r2, lerpf(0.77 + 0.21 * mono, 1.43, smoothstep(-0.32, 0.36, yy)))
		h += (0.117 + 0.034 * mono) * cap
	# Dobra da pálpebra: um vinco estreito ao longo da borda de cima da cúpula (some na pálpebra única)
	var arc := ey + crease * sqrt(maxf(0.0, 1.0 - pow((ex + 0.041) / 1.19, 2.0)))
	if absf(ex) < 1.18 and not _lid_left.is_empty():
		# A córnea se projeta levemente à frente do globo e desloca
		# o ponto mais alto da pálpebra na direção do olhar.
		var edge := 1.0 - smoothstep(0.7, 1.18, absf(ex))
		var lens := ex - (_cornea.x if u < 0.0 else _cornea.y)
		var section := (Vector3.ONE * (v * _a) - _lid_section(u, ex)) / _ew
		arc = lerpf(arc, section.z, edge)
		lo = lerpf(lo, ey - section.y, edge)
		h += 0.028 * edge * _g2(lens, ey, 0.519, 0.46)
		h += 0.018 * edge * _g2(lens * 0.64, section.x + 0.12, 0.73, 0.16)
		h -= 0.012 * edge * _g2(ex + 0.47, section.y - 0.343 - 0.13 * ex, 0.51, 0.18)
	if mono < 0.5:
		h -= (0.02 + 0.014 * deep) * (1.0 - 0.5 * _hood) * exp(-pow(arc / 0.154, 2.0)) * exp(-pow(ex / 1.05, 4.0))
		# Encapuzada: a pele acima da dobra desce como um rolo sobre ela
		if _hood > 0.0:
			h += 0.03 * _hood * exp(-pow((arc + 0.2) / 0.22, 2.0)) * exp(-pow((ex - 0.2) / 1.0, 4.0))
	# Prega do canto de dentro (epicanto): a pele cobre o canto e o vale ali fica raso
	if _epi > 0.0:
		h += 0.035 * _epi * exp(-pow((ex + 0.95) / 0.28, 2.0) - pow((ey + 0.05) / 0.45, 2.0))
	# Borda da pálpebra de baixo e, logo abaixo, o sulco da olheira (mais no canto de dentro)
	var rim := ey - lo
	h += (0.027 + 0.014 * _lid_weight) * _g2(ex - 0.06, rim - 0.107, 0.89, 0.223)
	if _lid_weight > 0.0:
		h += 0.028 * _lid_weight * exp(-pow(ex / 0.87, 2.0) - pow((ey - lo - 0.45) / 0.31, 2.0))
	# A olheira começa perto do nariz e se abre na direção da maçã
	# do rosto. Ao sorrir o orbicular empurra essa região para cima.
	var lift := maxf(0.0, _malar_lift[0 if u < 0.0 else 1])
	var trough := rim - 0.72 - 0.26 * ex + 0.178 * lift
	h -= (0.018 + 0.025 * float(k[14]) + 0.019 * float(k[10])) * _g2(ex + 0.32, trough, 0.77, 0.298)
	h += (0.017 + 0.033 * lift) * _g2(ex - 0.52, ey - 0.97 + 0.18 * lift, 0.89, 0.49)
	return h


func _nose(u: float, v: float) -> float:
	var E := _E
	var N := _N
	if v < E - 0.22 or v > N + 0.14:
		return 0.0
	var k := _k
	var nu := u - _ND * smoothstep(E - 0.05, N, v)
	var anu := absf(nu)
	# Dorso: a projeção cresce da raiz (entre os olhos) até a ponta e cai embaixo dela
	var t := clampf((v - (E - 0.08)) / ((N - 0.05) - (E - 0.08)), 0.0, 1.0)
	# (1.64: entre o da 1.56 e o da 1.58; com o relevo × 1,3 o nariz alto virava uma quilha comprida)
	var proj := (0.136 + 0.167 * k[3]) * pow(t, 0.93)
	proj *= 1.0 - 0.45 * k[25] * (1.0 - t)
	# 1.60: a raiz do nariz (násio) afunda entre os olhos; o dorso só ganha altura abaixo dela
	proj *= lerpf(0.5, 1.0, smoothstep(0.0, 0.4, t))
	proj += (0.03 * k[2] + 0.045 * k[26]) * exp(-pow((t - 0.5) / 0.17, 2.0))
	# Dorso, ponta e asas compartilham uma seção contínua. A largura abre gradualmente
	# na cartilagem; não somamos três esferas com sulcos entre elas.
	# (1.64: dorso de topo mais largo que o da 1.58: o perfil fino fazia um risco de luz descendo o nariz)
	var w := lerpf(_BW * 1.33, _NW * (0.687 + 0.09 * k[24] - 0.06 * k[23]) * _tipw, smoothstep(0.49, 1.0, t))
	# A ponta se projeta adiante das asas; a columela desce no centro.
	var base_y := N - 0.015 + 0.035 * _g2(nu, 0.0, _NW * 0.42, 1.0) - _alar_slope * smoothstep(0.0, _NW, anu)
	var under := 1.0 - smoothstep(base_y - 0.074, base_y + 0.057, v)
	var tip_shape := 1.0 + (0.11 * k[22] + 0.48 * (_tip_z - 1.0)) * _g2(nu, v - (N - 0.065), _NW, 0.09)
	# 1.28.2: flanco do nariz mais gradual (com 2,4 a sombra do lado virava uma dobra de papel)
	# 1.64: dorso de topo mais largo e lados mais firmes (o perfil em gota fazia um risco de luz fino
	# descendo o nariz, o "nariz de massinha")
	var h := proj*exp(-pow(absf(nu)/(w*1.18),2.1))*under*tip_shape
	# 1.64: a ponta é um volume próprio (as cartilagens da ponta), um pouco acima da base, com o leve
	# degrau logo acima dela: é ela que pega o ponto de luz e dá a "bolinha" de nariz de verdade
	var tip_c := N - 0.062
	var tip_rx := maxf(0.04, _NW * (0.44 + 0.14 * k[22] - 0.1 * k[23]) * _tipw)
	var tip_ry := 0.062 + 0.012 * k[22]
	var tq := pow(nu / tip_rx, 2.0) + pow((v - tip_c) / tip_ry, 2.0)
	if tq < 1.0:
		h += (0.026 + 0.026 * k[22]) * pow(1.0 - tq, 2.0) * under
	h -= 0.007 * _g2(nu, v - (tip_c - tip_ry * 1.15), tip_rx * 0.8, 0.03)
	var wing := _NW * (0.799 + 0.12 * k[24])
	var alar_dy := v - (N - 0.029 + _alar_y - _alar_slope)
	var alar := (0.097 + 0.026 * k[24]) * _g2(anu - wing, alar_dy, _NW * 0.488 * _alar_round, 0.081 * _alar_round)
	# União suave preserva a asa sem produzir uma bola destacada.
	h = sqrt(h * h + alar * alar + 0.62 * h * alar)
	# 1.64: o vinco em volta da asa (em cima e na frente, separando a asa da ponta) e a dobra onde a
	# asa encontra a bochecha
	var adx := (anu - wing) / (_NW * 0.5)
	var ady := alar_dy / (0.068 * _alar_round)
	var ar := sqrt(adx * adx + ady * ady)
	h -= (0.005 + 0.003 * k[23]) * exp(-pow((ar - 1.0) / 0.32, 2.0)) * smoothstep(0.55, -0.35, ady)
	h -= 0.011 * _g2(anu - wing * 1.40, v - (N - 0.01), _NW * 0.19, 0.054)
	h -= 0.014 * _g2(anu - _NW * 0.49, v - (N + _alar_y - _alar_slope + 0.007), _NW * 0.25, 0.029)
	# 1.58: ponta redonda (os dois domos da cartilagem formam uma bola que pega luz em cima e faz
	# sombra embaixo), a columela entre as narinas e o vinco em volta da asa, que separa a asa da
	# bochecha. Antes a ponta era o fim do dorso e o nariz parecia de massinha.
	var tw := _NW*0.36*_tipw*(1.0+0.15*k[22])
	h += (0.026+0.012*k[22])*_g2(nu,v-(N-0.052),tw,0.05)
	h += 0.011 * _g2(nu, v - (N + 0.004), _NW * 0.22, 0.04)
	h -= 0.017 * _split * _g2(nu, v - tip_c, _NW * 0.12, 0.034)
	# A fossa canina faz a transição do flanco para o lábio e a maçã.
	h -= 0.012 * _g2(anu - _NW * 1.22, v - (N + 0.016), _NW * 0.28, 0.053)
	h += 0.021 * _g2(nu, v - (N + 0.023), _NW * 0.21, 0.047)
	return h


func _lips(u: float, v: float) -> float:
	if v < _N or v > _M + 0.265:
		return 0.0
	var mw := _mw
	var au := absf(u)
	if au > mw * 1.78:
		return 0.0
	var taper := clampf(1.0 - pow(au / (mw * 1.05), 2.0), 0.0, 1.0)
	var tp := sqrt(taper)
	var h := 0.0
	var pout := float(_k[29])
	var last := _lip_profile.size() - 1
	var sample := clampf((u / mw + 1.0) * 0.5 * last, 0.0, last)
	var i := mini(int(sample), last - 1)
	var section := _lip_profile[i].lerp(_lip_profile[i + 1], sample - i)
	var top := section.x
	var join := 0.5 * (section.y + section.z)
	# O lábio de baixo é ligeiramente mais estreito.
	var lower := clampf((u / (0.90 * mw) + 1.0) * 0.5 * last, 0.0, last)
	var j := mini(int(lower), last - 1)
	var floor_y := lerpf(_lip_profile[j].w, _lip_profile[j + 1].w, lower - j)
	var s := (v - top) / maxf(section.y - top, 0.02)
	var peaks := _g2(au - mw * 2.0 * _lip_peaks, s - 0.32, mw * 0.25, 0.52)
	h += 0.031 * tp * exp(-pow((s - 0.28) / 0.63, 2.0)) + 0.009 * peaks
	h += 0.009 * _g2(u, s - 0.72, mw * 0.21, 0.33)
	var s2 := (v - section.z) / maxf(floor_y - section.z, 0.03)
	# O lábio inferior tem duas almofadas com um sulco raso no centro.
	h += (0.041 + 0.019 * pout) * pow(taper, 0.76) * exp(-pow((s2 - 0.42) / 0.55, 2.0))
	h += 0.007 * _g2(au - mw * 0.27, s2 - 0.44, mw * 0.26, 0.42)
	# Com a boca aberta o arco fica num plano contínuo atrás dos lábios.
	var seam := 1.0 - smoothstep(0.001, 0.026, section.z - section.y)
	h -= 0.011 * seam * tp * exp(-pow((v - join) / 0.015, 2.0))
	h -= 0.013 * _g2(au - mw * 1.02, v - join, 0.057, 0.038)
	h += 0.009 * _fem_k * _g2(au - mw * 1.22, v - (join + 0.015), 0.076, 0.064)
	h -= 0.022 * _g2(u, v - floor_y - 0.031, mw * 0.55, 0.044)
	# Filtro: duas colunas que vão da columela aos picos do arco e o sulco entre elas
	var pk := 0.4 + float(_k[27])
	if v > _N and v < top + 0.01:
		var sp := clampf((v - _N) / maxf(top - _N, 0.02), 0.0, 1.0)
		var colx := lerpf(_NW * 0.16, mw * 2.0 * _lip_peaks, sp)
		var wv := smoothstep(0.0, 0.3, sp) * (1.0 - smoothstep(0.85, 1.05, sp))
		h += 0.012 * pk * exp(-pow((au - colx) / 0.032, 2.0)) * wv
		h -= 0.011 * pk * exp(-pow(u / (colx * 0.75 + 0.01), 2.0)) * wv
	return h


## Sulco nasolabial: a gordura da bochecha faz uma crista do lado de fora e um vale do de dentro,
## sumindo nas pontas (a mesma dobra das camisas).
func _nasolabial(au: float, v: float) -> float:
	var k5 := _k[5]
	if k5 <= 0.0 or v < _N - 0.12 or v > _M + 0.16:
		return 0.0
	var a := Vector2(_NW * 1.25, _N - 0.02)
	var b := Vector2(_mw * 1.12, _M + 0.05)
	# Em unidades iguais nos dois eixos
	var p := Vector2(au, v * _a)
	var pa := Vector2(a.x, a.y * _a)
	var pb := Vector2(b.x, b.y * _a)
	var ab := pb - pa
	var t := clampf((p - pa).dot(ab) / ab.length_squared(), 0.0, 1.0)
	var q := pa + ab * t
	var d := p.distance_to(q)
	# Lado de fora (bochecha) positivo
	if ab.x * (p.y - pa.y) - ab.y * (p.x - pa.x) > 0.0:
		d = -d
	var w := 0.064
	var x := (d - 0.055 * sin(PI * t)) / w
	var fade := pow(sin(PI * t), 0.6)
	return (0.15 + 0.05 * _cheek_pad) * k5 * x * exp(0.5 - 0.5 * x * x) * fade


## Pele oleosa: onde o brilho aparece (zona T, maçãs, queixo, lábio de baixo).
## Distribuição GGX normalizada pelo pico. O quadrado da abertura do
## painel se soma à rugosidade da superfície para não produzir um ponto
## branco nas normais voltadas para a lente. Só a forma do reflexo muda.
static func _reflection(ndh: float, width2: float) -> float:
	var d := width2 / maxf(0.001, 1.0 - (1.0 - width2) * ndh * ndh)
	return d * d


func _oil(u: float, v: float) -> float:
	var nu := u - _ND * smoothstep(_E - 0.05, _N, v)
	var o := 0.0
	# (1.64: testa, dorso e maçãs mais secos: com o plano da frente largo, o brilho virava pele de
	# plástico; o ponto de luz da ponta do nariz fica)
	o += 0.6 * _g2(u + 0.12, v + 0.5, 0.36, 0.22)
	o += 0.55 * _g2(nu + 0.02, v - (_E + _N) * 0.55, _BW * 1.5, (_N - _E) * 0.45)
	o += 1.0 * _g2(nu + 0.01, v - (_N - 0.065), _NW * 0.45, 0.05)
	o += 0.55 * _g2(absf(u) - _malar.x + 0.04, v - _malar.y + _malar_angle * (absf(u) - _malar.x) + 0.013, 0.247, 0.121)
	o += 0.55 * _g2(u, v - 0.86, 0.16, 0.07)
	o += 0.4 * _g2(u, v - (_M + _ll * 0.45), _mw * 0.55, _ll * 0.4) # brilho forte no lábio deixava a boca cinzenta
	return minf(o * _skin_gloss, 1.16)


# ---------------------------------------------------------------------------
# Grade, luz e desenho
# ---------------------------------------------------------------------------

func _at(arr: PackedFloat32Array, q: Vector2) -> float:
	var x := (q.x - _o.x) / _st
	var y := (q.y - _o.y) / _st
	var i := clampi(int(floor(x)), 0, _nx - 2)
	var j := clampi(int(floor(y)), 0, _ny - 2)
	var fx := clampf(x - i, 0.0, 1.0)
	var fy := clampf(y - j, 0.0, 1.0)
	var b := j * _nx + i
	return lerpf(lerpf(arr[b], arr[b + 1], fx), lerpf(arr[b + _nx], arr[b + _nx + 1], fx), fy)


## Média móvel (duas passadas de caixa em cada eixo): a altura "em volta" de cada ponto.
func _blur(src: PackedFloat32Array, r: int, passes := 2) -> PackedFloat32Array:
	var cur := src
	var inv := 1.0 / float(2 * r + 1)
	for it in passes:
		var tmp := PackedFloat32Array()
		tmp.resize(cur.size())
		for j in _ny:
			var row := j * _nx
			var acc := 0.0
			for i in range(-r, r + 1):
				acc += cur[row + clampi(i, 0, _nx - 1)]
			for i in _nx:
				tmp[row + i] = acc * inv
				acc += cur[row + mini(i + r + 1, _nx - 1)] - cur[row + maxi(i - r, 0)]
		var out := PackedFloat32Array()
		out.resize(cur.size())
		for i in _nx:
			var acc := 0.0
			for j in range(-r, r + 1):
				acc += tmp[clampi(j, 0, _ny - 1) * _nx + i]
			for j in _ny:
				out[j * _nx + i] = acc * inv
				acc += tmp[mini(j + r + 1, _ny - 1) * _nx + i] - tmp[maxi(j - r, 0) * _nx + i]
		cur = out
	return cur


## Perfil da cabeça pela distância até o contorno (1.64). O perfil antigo virava cada linha a
## partir da largura dela: no queixo, que afina, as curvas de mesma altura desciam em V até a ponta
## e o rosto dobrava como papel (meia cara escura em cunha do nariz até a mandíbula, o "rosto de
## máscara"). Aqui a borda arredonda numa faixa de largura fixa em volta do contorno (como uma
## almofada: frente larga e lisa, laterais que viram para longe) e o meio fica sem vinco.
func _round_dome() -> void:
	var n := _nx * _ny
	var dist := PackedFloat32Array()
	dist.resize(n)
	for id in n:
		dist[id] = 1e6 if _in[id] == 1 else 0.0
	const D2 := 1.41421
	for j in range(1, _ny - 1):
		for i in range(1, _nx - 1):
			var id := j * _nx + i
			if dist[id] > 0.0:
				dist[id] = minf(dist[id], minf(minf(dist[id - 1] + 1.0, dist[id - _nx] + 1.0), minf(dist[id - _nx - 1] + D2, dist[id - _nx + 1] + D2)))
	for j in range(_ny - 2, 0, -1):
		for i in range(_nx - 2, 0, -1):
			var id := j * _nx + i
			if dist[id] > 0.0:
				dist[id] = minf(dist[id], minf(minf(dist[id + 1] + 1.0, dist[id + _nx] + 1.0), minf(dist[id + _nx + 1] + D2, dist[id + _nx - 1] + D2)))
	for id in n:
		dist[id] = maxf(0.0, dist[id] - 0.5) * _st if _in[id] == 1 else 0.0
	dist = _blur(dist, maxi(1, int(round(DOME_BLUR / _st))))
	var R := DOME_R
	for id in n:
		if _in[id] == 1:
			var s := clampf(dist[id] / R, 0.0, 1.0)
			_d[id] = maxf(0.004, sqrt(s * (2.0 - s)))


## A pose projeta primeiro a rotação lateral, depois a inclinação
## vertical e por último o giro no plano da foto. Converte os painéis
## e a câmera para o espaço da cabeça na ordem inversa.
static func studio_basis(pv: PortraitView) -> Basis:
	var pitch := 0.0 if pv.head_only else deg_to_rad(7.0 * float(pv._f.portrait_pitch))
	return Basis(Vector3.UP, -pv._turn) * Basis(Vector3.RIGHT, pitch) * Basis(Vector3.BACK, -pv._roll)


static func studio_key(soft: float, frontal := false, drawing := false) -> Vector3:
	if drawing:
		return Vector3(-0.386, -0.548, 0.744).lerp(Vector3(-0.294, -0.416, 0.89), soft).normalized()
	if frontal:
		# Pose de estúdio das fotos oficiais (3.35.0): painel grande quase de frente, pouco acima
		# da lente e só um pouco à esquerda. A sombra do nariz cai curta embaixo dele, os dois
		# lados do rosto recebem luz parecida e as barras de recorte desenham as bordas.
		return Vector3(-0.2, -0.47, 0.86).lerp(Vector3(-0.15, -0.38, 0.91), soft).normalized()
	return KEY.lerp(Vector3(-0.43, -0.51, 0.743), 0.176 + soft * 0.61).normalized()


func _run() -> void:
	var pv := _pv
	var pigment := pv._skin.get_luminance()
	var fill := 0.154 * (1.0 - smoothstep(0.087, 0.492, pigment))
	var grain := float(int(pv._f.texture_seed) % 871) / 13.0
	var head: PackedVector2Array = pv._head_contour(pv._contour_k())
	var poly := PackedVector2Array()
	for p in head:
		poly.append((p - pv._hc) / pv._fw)
	# Células de ~2,4 px no retrato grande; nas miniaturas a grade fica mais grossa
	_st = clampf(1.45 / pv._fw, 0.021, 0.08)
	var bb := KitGeom.bounds(poly)
	var m := 10
	_o = bb.position - Vector2(m, m) * _st
	_nx = ceili(bb.size.x / _st) + 2 * m + 2
	_ny = ceili(bb.size.y / _st) + 2 * m + 2
	var n := _nx * _ny
	_h.resize(n)
	_in.resize(n)
	_d.resize(n)
	var rel := PackedFloat32Array()
	rel.resize(n)
	for j in _ny:
		var v := (_o.y + j * _st) / _a
		var row := _registered_row(v)
		var width := _tab(_hw_tab, v) if v >= 0.0 else _tab(_rx_tab, -v) * pow(maxf(0, 1.0 - pow(absf(v / 1.02), SKULL_N)), 1.0 / SKULL_N)
		for i in _nx:
			var u := _o.x + i * _st
			var id := j * _nx + i
			var dm := _dome(u, v)
			_d[id] = dm
			if dm > 0.0:
				_in[id] = 1
				var sculpt := _anatomy(u, v, row, width)
				var blend := _anat_k * _lean * smoothstep(0.12, 0.36, row) * (1.0 - smoothstep(0.88, 0.989, row))
				blend *= 1.0 - smoothstep(0.512, 0.911, absf(u) / maxf(0.06, width))
				# O atlas informa a curvatura larga. Os traços editáveis
				# continuam responsáveis pela forma fina do nariz e da boca.
				var personalized := FACE_RELIEF if _fem_k >= 1.0 else 1.05
				rel[id] = personalized * (1.0 - 0.509 * blend) * _relief(u, v) + blend * sculpt
			else:
				_in[id] = 0
				rel[id] = 0.0
	_round_dome()
	for id in n:
		_h[id] = DEPTH * _d[id] + rel[id] * smoothstep(0.16, 0.55, _d[id]) if _in[id] == 1 else 0.0
	# Nos retratos grandes uma passada conserva a borda da pálpebra e
	# a separação entre nariz e filtro. O espalhamento fica na luz difusa.
	_h = _blur(_h, 1, 1 if pv._s >= 140.0 else 2)
	var hb := _blur(_h, maxi(1, int(round(0.07 / _st))))
	var bone := _blur(hb, maxi(1, roundi(0.143 / _st)))
	var val := PackedFloat32Array()
	var spc := PackedFloat32Array()
	val.resize(n)
	spc.resize(n)
	val.fill(0.0)
	spc.fill(0.0)
	# O painel é fixo no estúdio. Mesmo a luz suave mantém a direção
	# do reflexo nos olhos, nas maçãs, na implantação e nos ombros.
	var studio := studio_basis(pv)
	var camera := studio * Vector3.BACK
	var drawn := pv._drawn_card
	var L := studio * studio_key(_soft, bool(pv.look.get("studio_pose", false)), drawn)
	# Rebatedor amplo em frente e abaixo dos olhos. Usa o tom de pele
	# para preservar contraste na sombra sem estourar os tons claros.
	var fill_k := 1.0 - smoothstep(0.204, 0.624, pigment)
	# O rebatedor embaixo do painel só aparece nas faces voltadas à
	# lente. A potência cresce em pele escura. Nos tons muito claros,
	# resguarda os detalhes do lóbulo difuso antes do brilho especular.
	var key_scale := 1.019 + 0.071 * fill_k - 0.053 * smoothstep(0.571, 0.84, pigment)
	var return_light := studio * Vector3(0.34, -0.12, 0.942)
	# Um recorte frio ilumina a têmpora oposta à luz principal.
	var side_light := studio * Vector3(0.93, -0.27, -0.089).normalized()
	var cast_k := lerpf(CAST if _fem_k >= 1.0 else 0.53, 0.35, _soft) # 1.28.2: sombra do nariz menos chapada (era 0,74); 1.58: 0,5 com a luz mais alta
	var pen := lerpf(PENUMBRA, 0.56, _soft)
	var wrap := WRAP if _fem_k >= 1.0 else 0.36
	var Hv := (L + camera).normalized()
	var Hs := (side_light + camera).normalized()
	var Hr := (return_light + camera).normalized()
	var roughness := clampf(float(pv._f.get("skin_roughness", 0.51)), 0.39, 0.66)
	var transmission := clampf(float(pv._f.get("skin_transmission", 0.82)), 0.47, 1.25)
	var panel_width := 0.052 + pow(roughness, 4.0)
	var sheen := 1.0 + 1.08 * (0.52 - roughness)
	# O refletor menor concentra o brilho nos planos voltados à fonte.
	if _portrait:
		panel_width *= 0.71
		sheen *= 1.55
	if drawn:
		# Uma fonte maior preserva o volume mesmo onde a pele é oleosa.
		panel_width *= 1.39
		sheen *= 0.69
	var shine_k := 1.0 - 0.22 * clampf(float(pv._f.get("aging", 0.0)), 0.0, 1.0)
	var dir := Vector2(L.x, L.y).normalized()
	# A sombra projetada usa uma luz mais alta que a do volume: com a do volume, o nariz (mais alto
	# desde que o relevo ganhou força) jogava uma faixa escura comprida até a boca
	var rise := 1.574 * L.z / Vector2(L.x, L.y).length()
	# Os passos do raio de luz são iguais para toda a superfície.
	var steps := 12 if pv._s >= 140.0 else 8
	var rays := PackedFloat32Array()
	for s in steps:
		rays.append(0.015 + 0.5 * pow(float(s + 1) / steps, 1.6))
	var inv2 := 1.0 / (2.0 * _st)
	# Primeiro a sombra projetada em cada ponto; depois ela é suavizada (a grade de ~2,4 px deixava
	# a sombra do nariz em degraus) e só então entra na luz
	var shd := PackedFloat32Array()
	var nrms: Array[Vector3] = []
	shd.resize(n)
	shd.fill(0.0)
	nrms.resize(n)
	for j in range(1, _ny - 1):
		for i in range(1, _nx - 1):
			var id := j * _nx + i
			var hx := (_h[id + 1] - _h[id - 1]) * inv2
			var hy := (_h[id + _nx] - _h[id - _nx]) * inv2
			var nrm := Vector3(-hx, -hy, 1.0).normalized()
			nrms[id] = nrm
			var ndl := nrm.dot(L)
			if _in[id] == 1 and ndl > -WRAP:
				var h0 := _h[id]
				var p := Vector2(_o.x + i * _st, _o.y + j * _st)
				var lit := 1.0
				for t: float in rays:
					var hq := _at(_h, p + dir * t)
					lit = minf(lit, (h0 + rise * t + 0.004 - hq) / (pen * t) + 0.5)
					if lit <= 0.0:
						break
				shd[id] = 1.0 - clampf(lit, 0.0, 1.0)
	shd = _blur(shd, maxi(1, int(round(0.018 / _st))))
	for j in range(1, _ny - 1):
		for i in range(1, _nx - 1):
			var id := j * _nx + i
			var nrm: Vector3 = nrms[id]
			var ndl := nrm.dot(L)
			var diff := clampf((ndl + wrap) / (1.0 + wrap), 0.0, 1.0)
			var sh := shd[id] if _in[id] == 1 else 0.0
			var h0 := _h[id]
			var p := Vector2(_o.x + i * _st, _o.y + j * _st)
			var direct := diff * (1.0 - cast_k * sh)
			var bounce := 0.117 * maxf(0.0, nrm.dot(Vector3(0.72, 0.31, 0.52)))
			bounce += (0.039 + 0.085 * fill_k) * maxf(0.0, nrm.dot(Vector3(0.23, 0.65, 0.71))) * (1.0 - 0.68 * direct)
			# No contorno a cabeça só vira para longe: ali não há vinco para escurecer
			var front := smoothstep(0.1, 0.5, _d[id])
			# Luz de estúdio (1.24): a principal mais forte e a base mais baixa, para o rosto ter volume
			# de foto oficial; vincos (olhos, asas do nariz, boca) mais fundos.
			# O painel alcança a crista do osso, enquanto a órbita e o
			# sulco abaixo do lábio recebem menos luz indireta. O relevo
			# do osso não deve reforçar a sombra fina de uma dobra.
			var cavity := maxf(0.0, bone[id] - hb[id])
			var ao := clampf((hb[id] - h0) * 3.26 + cavity * 1.84, 0.0, 0.39) * front if _in[id] == 1 else 0.0
			var lum := (lerpf(AMB, 0.287, _soft) + lerpf(KEY_K, 0.971, _soft) * direct + bounce) * (1.0 - ao * (1.0 - 0.3 * _soft))
			# A borda do rosto não cai no preto (o pescoço atrás também é pele): sem isso o
			# contorno da mandíbula vira um traço escuro de máscara
			# (piso baixo: mais alto que a sombra de dentro, fazia uma faixa clara por dentro da borda)
			# Queda para as laterais: o rosto vira para longe da luz da frente
			lum *= 1.0 - 0.36 * pow(clampf(1.0 - nrm.z, 0.0, 1.0), 1.3) * (1.0 - 0.4 * _soft)
			# 1.64: a borda do rosto não fica mais escura que a orelha e o pescoço logo atrás dela (com o
			# piso de 0,32 o contorno escuro fazia a "cara de máscara")
			lum = maxf(lum, 0.34 + 0.08 * (1.0 - front))
			# Rebote frio na borda do lado da sombra, que separa o rosto do fundo
			lum += 0.07 * pow(1.0 - nrm.z, 2.0) * maxf(0.0, nrm.x)
			# Luzes de recorte do estúdio (duas barras atrás, uma de cada lado): uma linha clara
			# nas maçãs, na têmpora e na mandíbula, que separa o rosto do fundo
			# (some embaixo da mandíbula: ali virava um contorno claro de adesivo)
			# (1.37.0: as duas barras de recorte das fotos oficiais, bem mais fortes, dos dois lados)
			lum += (0.12 + 0.3 * pow(1.0 - nrm.z, 1.5)) * pow(1.0 - nrm.z, 3.0) * front * (1.0 - 0.4 * sh) * (1.0 - 0.75 * smoothstep(0.35, 0.85, p.y / _a))
			# Luz de recorte sobre o lado oposto da face e preenchimento das órbitas.
			var edge := pow(maxf(0.0, nrm.dot(Vector3(0.91, -0.38, -0.15))), 3.0)
			# O painel lateral está atrás da cabeça. O nariz e as concavidades
			# ficam protegidos. A luz de recorte cai antes da linha do queixo.
			var rim := smoothstep(0.43, 0.892, p.x) * (1.0 - smoothstep(0.57, 0.899, p.y / _a))
			lum += 0.19 * edge * rim + 0.073 * (1.0 - smoothstep(0.4, 0.94, lum))
			# A área na sombra mantém o tom da pele. O rebatedor acende os
			# volumes que viram para o lado, sem contornar o rosto inteiro.
			var cheek := smoothstep(-0.37, 0.61, p.x)
			var edge_lit := pow(maxf(0.0, side_light.dot(nrm)), 2.04) * rim
			# A luz de estúdio alcança a face pela esquerda. O rebatimento
			# de baixo preserva o subtom quente sob o nariz e o queixo.
			lum = (lum - 0.817) * (1.132 - 0.095 * _soft) + 0.808
			lum += 0.032 * front * maxf(0.0, nrm.y) * (1.0 - direct)
			# A passagem do painel para a sombra se estende sobre uma
			# bochecha inteira. Em cada plano a normal define a luz direta.
			lum *= 1.033 - 0.237 * cheek
			lum += (0.051 + 0.02 * fill_k) * maxf(0.0, nrm.z) * (1.0 - direct)
			# A luz rebatida abaixo da lente recupera o volume em pele
			# retinta na órbita e na face sem desbotar a testa iluminada.
			var returned := maxf(0.0, return_light.dot(nrm)) * (1.0 - direct) * (1.0 - ao)
			lum += (0.048 + fill_k * 0.124) * returned
			# A luz indireta suaviza a quebra abrupta no plano inferior
			# da maçã. Preserva a sombra projetada do nariz e dos lábios.
			var undersurface := smoothstep(0.025, 0.34, p.y / _a) * smoothstep(0.151, 0.416, absf(p.x))
			lum += 0.086 * undersurface * front * (1.0 - direct) * (1.0 - sh)
			# A arcada bloqueia parte da luz indireta junto à pálpebra.
			# Cada lado acompanha a altura do próprio olho e sua largura.
			var y := p.y / _a
			var lid_y := _orbit_y[0 if p.x < 0.0 else 1]
			var socket := _g2(absf(p.x) - _X, y - lid_y + 0.027, _ew * 1.52, 0.118)
			var columella := _g2(p.x - _ND - 0.042, y - _N - 0.031, _NW * 1.13, 0.064)
			lum *= 1.0 - (0.161 + 0.094 * _hood) * socket - 0.11 * columella
			if drawn:
				var malar_y := _malar.y + _cheek_drop - 0.046 * _malar_lift[0 if p.x < 0.0 else 1]
				var dx := absf(p.x) - _malar.x
				var arch := _g2(dx, y - malar_y + 0.24 * dx, 0.293, 0.105)
				var hollow := _g2(dx - 0.06, y - malar_y - 0.224 + 0.32 * dx, 0.225, 0.169)
				lum += front * (arch * (0.041 + 0.034 * _arch) * (0.3 + direct) - hollow * (0.163 - 0.067 * _buccal))
				lum -= 0.088 * socket * (0.51 + 0.68 * _hood + 0.43 * _brow_tension)
				lum += 0.215 * edge_lit + 0.022 * returned
			val[id] = lum * 0.923 * key_scale + fill * (1.0 - 0.58 * direct) - BASE + 0.301 * edge_lit
			if _in[id] == 1:
				var oil := _oil(p.x, p.y / _a)
				var half_dot := maxf(0.0, nrm.dot(Hv))
				# A superfície seca espalha a luz. O filme de suor concentra o
				# brilho no centro, sem clarear a testa inteira. O painel lateral
				# afeta a têmpora e a maçã da face pela sua própria normal.
				var pore := PortraitView._vnoise(p.x * 91.0 + grain, p.y * 91.0 - grain)
				var grain_k := PortraitView._vnoise(p.x * 28.0 + grain, p.y * 28.0)
				var wet := clampf(oil * (0.68 + 0.91 * grain_k) * shine_k, 0.0, 1.0)
				var width2 := panel_width * (1.06 - 0.32 * wet + 0.095 * pore)
				var skin_k := (0.103 + 0.263 * wet) * _reflection(half_dot, width2)
				var reflected := maxf(0.0, nrm.dot(Hr))
				skin_k += (0.051 + 0.133 * fill_k) * _reflection(reflected, width2 + 0.021) * (0.44 + wet)
				var sweat_k := wet * _reflection(half_dot, 0.018 + 0.068 * width2) * (0.151 + 1.49 * pore * pore)
				spc[id] = (skin_k * (0.76 + 0.61 * pore) + sweat_k) * sheen * (1.0 - sh) * (1.0 - ao)
				var panel := maxf(0.0, nrm.dot(Hs))
				# Reflexo frio seleto nos pontos convexos. O lobo amplo
				# modela a têmpora e o estreito quebra em pontos na pele.
				var fresnel := pow(1.0 - nrm.z, 2.0)
				var glow := (0.121 + 0.311 * wet) * _reflection(panel, width2) + (0.174 + 0.53 * fresnel) * _reflection(panel, 0.04)
				spc[id] += rim * glow * (0.64 + 0.78 * pore)
				spc[id] += 0.422 * edge_lit * (0.788 + 0.396 * pore)
				if drawn:
					spc[id] *= 0.952 - 0.41 * smoothstep(0.18, 0.66, -y)
				spc[id] /= 1.0 + 0.45 * spc[id]
				val[id] += (0.044 * (grain_k - 0.5) + 0.061 * (pore - 0.5)) * front
	# Espalhamento sob a pele: mistura entre pontos próximos da luz difusa,
	# preservando os reflexos da superfície. Faz o lado da sombra ganhar
	# volume sem apagar as texturas da pele nem iluminar o fundo.
	if pv._s >= 140.0:
		var diffuse := _blur(val, 1, 2)
		var transmitted := _blur(diffuse, maxi(2, roundi(0.073 / _st)))
		for id in n:
			if _d[id] > 0.21:
				# A penumbra se abre mais nas áreas côncavas. Luz especular
				# e poros continuam nítidos na camada separada.
				var scattered := maxf(0.0, diffuse[id] - val[id])
				var bounced := clampf(transmitted[id] - diffuse[id], -0.21, 0.27)
				val[id] = lerpf(val[id], diffuse[id], (0.29 + 0.099 * _soft) * transmission) + transmission * (0.137 * scattered + 0.181 * bounced)
	# 1.64: fora do contorno a luz copia a dos vizinhos de dentro. Lá fora a cabeça "acaba" (normal de
	# frente, luz cheia) e a borda, que interpola com esses pontos, ganhava um fio claro em volta do
	# rosto: o contorno da máscara.
	var ok := _in.duplicate()
	for it in 3:
		var nv := val.duplicate()
		var nok := ok.duplicate()
		for j in range(1, _ny - 1):
			for i in range(1, _nx - 1):
				var id := j * _nx + i
				if ok[id] == 1:
					continue
				var acc := 0.0
				var cnt := 0
				for nid in [id - 1, id + 1, id - _nx, id + _nx]:
					if ok[nid] == 1:
						acc += val[nid]
						cnt += 1
				if cnt > 0:
					nv[id] = acc / cnt
					nok[id] = 1
		val = nv
		ok = nok
	val = _studio_light(val)
	_draw(poly, val, spc)


## 3.82: o que faltava para a luz das fotos oficiais, em claridade (L de Lab), na média do elenco
## inteiro. Medido por tools/modelagem/luz_estudio.py e guardado numa grade baixa por sexo.
const STUDIO := preload("res://assets/anatomy/studio_light.json")
## Quanto a luz da malha muda por ponto de L.
const STUDIO_K := 0.013


func _studio_light(val: PackedFloat32Array) -> PackedFloat32Array:
	var nu := int(STUDIO.data["nu"])
	var nv := int(STUDIO.data["nv"])
	var field: Array = STUDIO.data["luz"][1 if _pv._f.get("fem", false) else 0]
	for j in _ny:
		var y := clampf(((_o.y + j * _st) / _a + 1.0) / 2.1, 0.0, 1.0) * (nv - 1)
		var y0 := mini(int(y), nv - 2)
		for i in _nx:
			var x := clampf((_o.x + i * _st + 1.0) * 0.5, 0.0, 1.0) * (nu - 1)
			var x0 := mini(int(x), nu - 2)
			var k := y0 * nu + x0
			var up := lerpf(field[k], field[k + 1], x - x0)
			var down := lerpf(field[k + nu], field[k + nu + 1], x - x0)
			val[j * _nx + i] += 0.1 * lerpf(up, down, y - y0) * STUDIO_K
	return val


## Malha da própria grade, com vértices compartilhados (1.56): cada ponto da grade vira um vértice
## só e leva a luz calculada nele. A malha de células soltas (`KitGeom.grid_mesh`) repetia cada
## ponto quatro vezes, interpolava a luz em cada cópia e refazia a cobertura da barba em todas:
## era mais de dois terços do custo do retrato. Só as células da borda são recortadas pelo
## contorno. Devolve [pontos, índices, ponto da grade de cada vértice (-1 nos da borda)].
func _shared_mesh(poly: PackedVector2Array) -> Array:
	var bb := KitGeom.bounds(poly)
	var i0 := clampi(floori((bb.position.x - _o.x) / _st), 0, _nx - 2)
	var i1 := clampi(ceili((bb.end.x - _o.x) / _st), i0 + 1, _nx - 1)
	var j0 := clampi(floori((bb.position.y - _o.y) / _st), 0, _ny - 2)
	var j1 := clampi(ceili((bb.end.y - _o.y) / _st), j0 + 1, _ny - 1)
	var inside := PackedByteArray()
	inside.resize(_nx * _ny)
	inside.fill(0)
	for j in range(j0, j1 + 1):
		var y := _o.y + j * _st
		for i in range(i0, i1 + 1):
			if Geometry2D.is_point_in_polygon(Vector2(_o.x + i * _st, y), poly):
				inside[j * _nx + i] = 1
	# Células com um vértice do contorno dentro: recortadas mesmo com os quatro cantos dentro
	# (o contorno pode entrar e sair dentro de uma célula)
	var edge := PackedByteArray()
	edge.resize(_nx * _ny)
	edge.fill(0)
	for p in poly:
		var ci := clampi(floori((p.x - _o.x) / _st), 0, _nx - 2)
		var cj := clampi(floori((p.y - _o.y) / _st), 0, _ny - 2)
		edge[cj * _nx + ci] = 1
	var vid := PackedInt32Array()
	vid.resize(_nx * _ny)
	vid.fill(-1)
	var pts := PackedVector2Array()
	var gid := PackedInt32Array()
	var idx := PackedInt32Array()
	for j in range(j0, j1):
		for i in range(i0, i1):
			var a := j * _nx + i
			var n_in := inside[a] + inside[a + 1] + inside[a + _nx] + inside[a + _nx + 1]
			if n_in == 0 and edge[a] == 0:
				continue
			if n_in == 4 and edge[a] == 0:
				var q := PackedInt32Array([a, a + 1, a + _nx + 1, a + _nx])
				for k in 4:
					var g := q[k]
					if vid[g] < 0:
						vid[g] = pts.size()
						pts.append(Vector2(_o.x + (g % _nx) * _st, _o.y + (g / _nx) * _st))
						gid.append(g)
					q[k] = vid[g]
				idx.append_array([q[0], q[1], q[2], q[0], q[2], q[3]])
				continue
			var x0 := _o.x + i * _st
			var y0 := _o.y + j * _st
			var cell := PackedVector2Array([Vector2(x0, y0), Vector2(x0 + _st, y0), Vector2(x0 + _st, y0 + _st), Vector2(x0, y0 + _st)])
			for piece: PackedVector2Array in Geometry2D.intersect_polygons(cell, poly):
				if piece.size() < 3:
					continue
				var tri := Geometry2D.triangulate_polygon(piece)
				var base := pts.size()
				pts.append_array(piece)
				for k in piece.size():
					gid.append(-1)
				for t in tri:
					idx.append(base + t)
	return [pts, idx, gid]


func _draw(poly: PackedVector2Array, val: PackedFloat32Array, spc: PackedFloat32Array) -> void:
	var pv := _pv
	var skin: Color = pv._skin
	var dark_k := clampf(float(pv._f["skin_i"]) / 9.0, 0.0, 1.0)
	# Sombra quente: perto do terminador puxa para o vermelho (sangue sob a pele), no fundo é um
	# marrom profundo do próprio tom
	# Pele escura: a sombra não vai ao preto (os traços sumiam no rosto todo escuro)
	var deep := PortraitView._shade(skin, lerpf(0.12, 0.32, dark_k))
	var warm := PortraitView._shade(skin, lerpf(0.42, 0.6, dark_k)).lerp(Color(0.55, 0.12, 0.08), 0.22 - 0.08 * dark_k)
	# 1.41.0: pele clara não estoura na luz (o rosto virava uma máscara branca sobre o pescoço rosado)
	var light_k := smoothstep(0.5, 0.82, skin.get_luminance())
	# 1.53: a luz clareia a pele mantendo o tom (o _shade acima de 1 puxava para o amarelo-acinzentado
	# e o rosto ficava pálido sobre o pescoço rosado: o "rosto de máscara")
	var lk := lerpf(1.32, 1.1, light_k)
	var lift := Color(minf(skin.r * lk, 1.0), minf(skin.g * lk * 0.985, 1.0), minf(skin.b * lk * 0.96, 1.0))
	var lift_cap := lerpf(0.71, 0.28, light_k)
	_val = val
	_specular = spc
	_warm = warm
	_deep = deep
	_lift = lift
	_lift_cap = lift_cap
	var spec_c := Color(1.0, 0.924, 0.843)
	var flush := float(pv._f.get("skin_flush", 0.7)) * (1.0 - dark_k * 0.43)
	var spec_k := 0.518 + 0.136 * dark_k
	# Sobre a barba a luz usa o tom do pelo (1.28.5): com o tom da pele, a barba escura clareava
	# em manchas no lado da luz e virava máscara marrom na sombra
	var has_beard := int(pv._f["beard"]) != FaceGen.B_NONE
	var b_dark: Color = pv._bcol.darkened(0.55)
	var b_lift: Color = pv._bcol.lightened(0.08)
	# 1.53: barba preta também pega luz (cinza-azulado de pelo brilhando); clarear o preto não
	# aparecia e a barba virava uma máscara chapada
	b_lift = b_lift.lerp(Color(0.5, 0.48, 0.47), 0.35 * (1.0 - clampf(pv._bcol.get_luminance() * 4.0, 0.0, 1.0)))
	var mesh := _shared_mesh(poly)
	var pts: PackedVector2Array = mesh[0]
	var idx: PackedInt32Array = mesh[1]
	var gid: PackedInt32Array = mesh[2]
	var px := PackedVector2Array()
	var c_dark := PackedColorArray()
	var c_lift := PackedColorArray()
	var c_spec := PackedColorArray()
	px.resize(pts.size())
	c_dark.resize(pts.size())
	c_lift.resize(pts.size())
	c_spec.resize(pts.size())
	# A barba só existe da costeleta para baixo: acima dela a cobertura nem é calculada
	var beard_top := -0.42 * _a
	for i in pts.size():
		var q := pts[i]
		px[i] = pv._cl(pv._hc + q * pv._fw)
		var g_i := gid[i]
		var vv := val[g_i] if g_i >= 0 else _at(val, q)
		var sp := spc[g_i] if g_i >= 0 else _at(spc, q)
		if debug == 1:
			var g := clampf(BASE + vv, 0.0, 1.2) * 0.8
			c_dark[i] = Color(g, g, g, 1.0)
			c_lift[i] = Color(0, 0, 0, 0)
			c_spec[i] = Color(1, 1, 1, clampf(sp * spec_k, 0.0, 0.6))
			continue
		# Pele e córnea refletem fontes diferentes. O próprio olho já tem
		# relevo e brilho, desenhados até a borda da pálpebra.
		var aperture := _aperture(q)
		if _portrait:
			# Mesma malha da sombra e do brilho, com transição suave
			# entre planos e sem estourar o lado iluminado.
			vv *= 1.17 if vv < 0.0 else 1.06
		sp *= 1.0 - aperture
		vv *= 1.0 - aperture * (0.48 if vv < 0.0 else 1.0)
		var ad := clampf(-vv / (BASE - 0.12), 0.0, 0.95)
		var bd := pv._beard_cover(px[i]) if has_beard and q.y > beard_top else 0.0
		# O componente vermelho atravessa melhor a derme, principalmente
		# nas asas do nariz e maçãs. A sombra absorve mais azul que vermelho.
		var scatter := flush * smoothstep(0.04, 0.31, ad) * (1.0 - smoothstep(0.39, 0.86, ad))
		var shade := warm.lerp(deep, smoothstep(0.11, 0.53, ad))
		shade.r += 0.22 * scatter * skin.r
		shade.b *= 1.0 - 0.068 * scatter
		# O reflexo de recorte frio não atravessa a bochecha.
		shade = shade.lerp(Color("#39364B"), 0.26 * smoothstep(0.07, 0.89, q.x) * (1.0 - 0.62 * bd))
		c_dark[i] = Color(shade.lerp(b_dark, bd), ad * (1.0 - 0.2 * bd))
		c_lift[i] = Color(lift.lerp(b_lift, bd), clampf(vv / 0.4, 0.0, lift_cap) * (1.0 - 0.75 * bd))
		var panel := spec_c.lerp(Color("#AECCEB"), smoothstep(0.45, 0.803, q.x))
		c_spec[i] = Color(panel, clampf(sp * spec_k, 0.0, 0.6) * (1.0 - 0.8 * bd))
	pv._r_tri(idx, px, c_dark)
	pv._r_tri(idx, px, c_lift)
	pv._r_tri(idx, px, c_spec)
	# 1.64: a borda antisserrilhada agora é a do próprio rosto, refeita na cor iluminada
	# (PortraitView._layer_front); a linha escura daqui desenhava o contorno da máscara
	if debug != 1:
		return
	# Borda antisserrilhada da camada de sombra (o GLES3 não faz MSAA em 2D)
	var line := PackedVector2Array()
	var lc := PackedColorArray()
	for i in poly.size() + 1:
		var q := poly[i % poly.size()]
		line.append(pv._cl(pv._hc + q * pv._fw))
		if debug == 1:
			var g := clampf(BASE + _at(val, q), 0.0, 1.2) * 0.8
			lc.append(Color(g, g, g, 1.0))
		else:
			var ad := clampf(-_at(val, q) / (BASE - 0.12), 0.0, 0.95)
			# Embaixo do queixo e na mandíbula o pescoço está atrás: a borda perde força em vez
			# de virar um traço escuro de contorno
			# (1.64: no todo mais leve: metade da linha cai fora do rosto, sobre a orelha e o pescoço,
			# e desenhava o contorno escuro da máscara)
			ad *= 0.6 * (1.0 - 0.35 * smoothstep(0.35, 0.8, q.y / _a))
			lc.append(Color(warm.lerp(deep, smoothstep(0.08, 0.45, ad)), ad))
	pv._r_polyline_colors(line, lc, maxf(1.2, pv._s * 0.0032), true)
