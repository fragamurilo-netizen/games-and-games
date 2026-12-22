class_name FaceScan
extends RefCounted
## Rosto escaneado (3.27): a pele do rosto do atleta, tirada da melhor foto de frente e levada
## para o espaço do rosto do jogo (u, v do PortraitView). Os 60 pontos da foto (FacePoints) e os
## 60 pontos do retrato do próprio jogo dão a deformação (placa fina, TPS); a luz larga e o tom
## vêm do retrato do jogo, o desenho fino (olhos, sobrancelhas, nariz, boca, marcas) vem da foto.
## O PortraitView desenha esta pele por cima dos traços e por baixo da barba e do cabelo.
## Tudo no aparelho. A foto não é guardada: só a pele já deformada, em user://escaneados.

const DIR := "user://escaneados"
const TW := 256
const TH := 320
## Janela do rosto no espaço do retrato: u em meias larguras, v de 0 (linha dos olhos) a 1 (queixo).
const U0 := -1.2
const U1 := 1.2
const V0 := -1.3
const V1 := 1.7
## Grade grossa: deformação, luz larga e máscara são contas suaves.
const GW := 33
const GH := 41
const LW := 48
const LH := 60
const RENDER := 512
const SMOOTH := 0.004
## Quanto da luz da foto sai (em casas da grade grossa): menor tira mais sombra e brilho de estúdio.
const LIGHT_SIGMA := 2.6
## Cabelo escaneado (3.28): janela maior que a do rosto (topete, volume dos lados e cabelo comprido
## até os ombros), na mesma medida u, v. A textura tem o cabelo da foto com transparência fio a fio.
const HU0 := -2.1
const HU1 := 2.1
const HV0 := -2.1
const HV1 := 2.3
const HTW := 288
const HTH := 384
const HGW := 29
const HGH := 35
## Abaixo desta linha (em v) o cabelo vai para trás do corpo; acima, na frente do rosto.
const HAIR_BACK_V := Vector2(0.7, 1.05)
## Menos que isto de cabelo na janela (fração da área) é careca: fica o desenho do jogo.
const MIN_HAIR := 0.03
## Faixa do alto do crânio do jogo (o topo fica em v = -1,02), de v = x a v = y, |u| até 0,7.
const SCALP_V := Vector2(-1.0, -0.8)
## Parte mínima dessa faixa coberta pelo recorte para trocar o penteado desenhado pelo da foto
## (medido em 3.28: Amanda 0,21, Islam 0,64, Pereira 1,0; Valentina 0).
const MIN_SCALP := 0.1

static var _tex: Dictionary = {}
static var _lock := Mutex.new()
## Sondas: pasta onde gravar o retrato de referência.
static var debug_dir := ""
## Cobertura do couro cabeludo do último build_hair (para as sondas).
static var last_hair_cover := 0.0


# --- O retrato do jogo como referência -----------------------------------------------------------

## O visual de referência: cabeça reta, sem cabelo e sem barba (só pele e traços).
static func neutral_look(look: Dictionary) -> Dictionary:
	var out := look.duplicate()
	out.erase("scan")
	out.erase("scanh")
	out["portrait_turn"] = 0.0
	out["portrait_roll"] = 0.0
	out["portrait_pitch"] = 0.0
	out["hs"] = FaceGen.H_BALD
	out["bd"] = 0
	out["ex"] = 0
	return out


## Desenha o retrato de referência e acha nele os mesmos 60 pontos. Devolve
## {uv: pontos no espaço do rosto, base: retrato em LW × LH no mesmo espaço, borda: contorno em uv}.
## Precisa da árvore (um SubViewport, alguns quadros). Vazio quando os pontos não saem.
static func game_reference(host: Node, seed_value: int, eth: int, age: int, look: Dictionary) -> Dictionary:
	var tree := Engine.get_main_loop() as SceneTree
	if host == null or tree == null or not PhotoModel.ready():
		return {}
	var vp := SubViewport.new()
	vp.size = Vector2i(RENDER, RENDER)
	vp.transparent_bg = false
	vp.disable_3d = true
	vp.gui_disable_input = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var pv := PortraitView.new()
	pv.stage = false
	pv.size = Vector2(220, 220)
	var k := float(RENDER) / 220.0
	pv.scale = Vector2(k, k)
	pv.set_face(seed_value, eth, age, neutral_look(look))
	vp.add_child(pv)
	vp.add_child(load("res://scripts/autoload/portraits.gd").photo_grade(RENDER))
	host.add_child(vp)
	for i in 4:
		await tree.process_frame
	if not is_instance_valid(vp):
		return {}
	var img := vp.get_texture().get_image()
	var out := {}
	if img != null and not img.is_empty():
		out = _reference_of(pv, img, k)
	vp.queue_free()
	return out


static func _reference_of(pv: PortraitView, img: Image, k: float) -> Dictionary:
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	if debug_dir != "":
		img.save_png(debug_dir.path_join("referencia_%d.png" % pv.face_seed))
	var faces := FaceFinder.find(img, 0.2)
	if faces.is_empty():
		return {}
	var pts := FacePoints.fit(img, faces[0].rect)
	if pts.size() != FacePoints.COUNT:
		return {}
	var uv := PackedVector2Array()
	uv.resize(pts.size())
	for i in pts.size():
		uv[i] = pv._uv(_unproject(pv, pts[i] / k))
	# O retrato na grade grossa do espaço do rosto: dá o tom e a luz larga do jogo.
	var data := img.get_data()
	var w := img.get_width()
	var h := img.get_height()
	var base := PackedFloat32Array()
	base.resize(LW * LH * 3)
	for j in LH:
		var v := lerpf(V0, V1, (j + 0.5) / LH)
		for i in LW:
			var u := lerpf(U0, U1, (i + 0.5) / LW)
			var p := pv._project_head(pv._px(u, v)) * k
			var c := _bilinear(data, w, h, p.x, p.y)
			var at := (j * LW + i) * 3
			base[at] = c.x
			base[at + 1] = c.y
			base[at + 2] = c.z
	var edge := PackedVector2Array()
	for p in pv._head_contour(24):
		edge.append(pv._uv(p))
	return {"uv": uv, "base": base, "borda": edge, "aspecto": pv._fh / maxf(pv._fw, 1e-3), "sobrancelha": minf(uv[FacePoints.I[105]].y, uv[FacePoints.I[334]].y),
		"queixo": uv[FacePoints.I[152]].y}


## O ponto do rosto que, depois da projeção da cabeça, cai em `p`.
static func _unproject(pv: PortraitView, p: Vector2) -> Vector2:
	var q := p
	for i in 5:
		q -= pv._project_head(q) - p
	return q


static func _bilinear(data: PackedByteArray, w: int, h: int, x: float, y: float) -> Vector3:
	x = clampf(x, 0.0, w - 1.001)
	y = clampf(y, 0.0, h - 1.001)
	var ix := int(x)
	var iy := int(y)
	var fx := x - ix
	var fy := y - iy
	var a := (iy * w + ix) * 4
	var b := a + w * 4
	var w00 := (1.0 - fx) * (1.0 - fy)
	var w10 := fx * (1.0 - fy)
	var w01 := (1.0 - fx) * fy
	var w11 := fx * fy
	return Vector3(
		data[a] * w00 + data[a + 4] * w10 + data[b] * w01 + data[b + 4] * w11,
		data[a + 1] * w00 + data[a + 5] * w10 + data[b + 1] * w01 + data[b + 5] * w11,
		data[a + 2] * w00 + data[a + 6] * w10 + data[b + 2] * w01 + data[b + 6] * w11) / 255.0


## Pupilas a pelo menos esta distância (pixels da foto): menos que isso a pele sai pixelada.
const MIN_EYES_PX := 44.0


static func sharp_enough(pts: PackedVector2Array) -> bool:
	return pts.size() == FacePoints.COUNT and pts[FacePoints.I[468]].distance_to(pts[FacePoints.I[473]]) >= MIN_EYES_PX


## Peso de cada fonte para a pele: o retrato oficial (fundo liso, luz de estúdio, de frente) vale
## mais; o Sherdog amplia fotos pequenas e a Wiki traz foto de evento, de óculos ou de lado.
const SOURCE_WEIGHT := {"local": 1.0, "ufc": 1.0, "espn": 1.0, "pfl": 0.95, "one": 0.95, "sherdog": 0.45, "fighthub": 0.9, "wiki": 0.4}
## Foto ampliada de uma menor: degraus de mesma largura na grade. Acima disso, fica pixelada.
const MAX_BLOCKS := 1.75
## Rosto mais virado que isso estica o lado de trás na pele.
const MAX_TURN := 0.22


## Quão boa a foto é para tirar a pele: de frente, grande, nítida, sem degraus e de fonte boa.
## Zero quando não serve (o escaneamento fica só no formato).
static func photo_score(m: Dictionary) -> float:
	if m.is_empty():
		return 0.0
	var r: Rect2 = m.rect
	if not sharp_enough(m.get("points", PackedVector2Array())) or absf(float(m.turn)) > MAX_TURN:
		return 0.0
	if float(m.get("degraus", 1.0)) > MAX_BLOCKS:
		return 0.0
	var item: Dictionary = m.get("item", {})
	var weight: float = SOURCE_WEIGHT.get(String(item.get("source", "")), 0.6)
	if String(item.get("kind", "")) == "archive":
		weight *= 0.6
	return weight * float(m.quality) * clampf(r.size.x / 160.0, 0.3, 1.5) * (1.0 - clampf(absf(float(m.turn)) * 2.0, 0.0, 0.7))


## Degraus de ampliação no rosto: a maior concentração da diferença entre vizinhos numa mesma
## fase de 2 a 8 pixels (1,0 numa foto nativa; 2 ou mais numa foto pequena ampliada).
static func blockiness(img: Image, rect: Rect2) -> float:
	var r := Rect2i(rect.grow(rect.size.x * 0.1)).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	if r.size.x < 24 or r.size.y < 24:
		return 1.0
	var crop := img.get_region(r)
	crop.convert(Image.FORMAT_L8)
	var w := crop.get_width()
	var h := crop.get_height()
	var data := crop.get_data()
	var gx := PackedFloat32Array()
	gx.resize(w - 1)
	var gy := PackedFloat32Array()
	gy.resize(h - 1)
	for y in h:
		for x in w:
			var v := data[y * w + x]
			if x > 0:
				gx[x - 1] += absf(v - data[y * w + x - 1])
			if y > 0:
				gy[y - 1] += absf(v - data[(y - 1) * w + x])
	var best := 1.0
	for g: PackedFloat32Array in [gx, gy]:
		for k in range(2, 9):
			var n := g.size() / k * k
			if n < k * 3:
				continue
			var phase := PackedFloat32Array()
			phase.resize(k)
			var total := 0.0
			for i in n:
				phase[i % k] += g[i]
				total += g[i]
			if total <= 0.0:
				continue
			var top := 0.0
			for v in phase:
				top = maxf(top, v)
			best = maxf(best, top / (total / k))
	return best


# --- Formato direto da foto ------------------------------------------------------------------------

## Pares do contorno do rosto (esquerda, direita), da têmpora ao queixo.
const OVAL_PAIRS := [[162, 389], [234, 454], [132, 361], [172, 397], [150, 379], [176, 400]]
const GEO_GAIN := 0.9


## Os pontos da foto levados ao espaço do rosto do jogo só com giro, escala e deslocamento
## (mínimos quadrados sobre os 60 pontos, em medidas iguais nos dois eixos).
static func aligned(pts: PackedVector2Array, ref: Dictionary) -> PackedVector2Array:
	var g: PackedVector2Array = ref.uv
	var asp := float(ref.get("aspecto", 1.0))
	var n := pts.size()
	var cp := Vector2.ZERO
	var cg := Vector2.ZERO
	for i in n:
		cp += pts[i]
		cg += Vector2(g[i].x, g[i].y * asp)
	cp /= float(n)
	cg /= float(n)
	var a := 0.0
	var b := 0.0
	var d := 0.0
	for i in n:
		var p := pts[i] - cp
		var q := Vector2(g[i].x, g[i].y * asp) - cg
		a += p.x * q.x + p.y * q.y
		b += p.x * q.y - p.y * q.x
		d += p.length_squared()
	a /= maxf(d, 1e-9)
	b /= maxf(d, 1e-9)
	var out := PackedVector2Array()
	out.resize(n)
	for i in n:
		var p := pts[i] - cp
		var q := Vector2(a * p.x - b * p.y, b * p.x + a * p.y) + cg
		out[i] = Vector2(q.x, q.y / asp)
	return out


## O que falta no rosto do jogo para ficar com as medidas da foto: posição de olhos, nariz e
## boca, larguras e o contorno da têmpora ao queixo. Soma ao `geo` que a referência já tinha.
static func fit_geo(pts: PackedVector2Array, ref: Dictionary, previous: Dictionary = {}, beard := 0.0) -> Dictionary:
	if pts.size() != FacePoints.COUNT or ref.is_empty():
		return previous
	var g: PackedVector2Array = ref.uv
	var p := aligned(pts, ref)
	var I := FacePoints.I
	var half := func(set: PackedVector2Array, l: int, r: int) -> float: return absf(set[I[r]].x - set[I[l]].x) * 0.5
	var ratio := func(l: int, r: int) -> float: return lerpf(1.0, float(half.call(p, l, r)) / maxf(float(half.call(g, l, r)), 0.02), GEO_GAIN)
	var mid_y := func(set: PackedVector2Array, l: int, r: int) -> float: return (set[I[l]].y + set[I[r]].y) * 0.5
	var out := {}
	out["e"] = float(previous.get("e", 0.0)) + GEO_GAIN * (float(mid_y.call(p, 468, 473)) - float(mid_y.call(g, 468, 473)))
	out["x"] = float(previous.get("x", 1.0)) * float(ratio.call(468, 473))
	var eye_p: float = (float(half.call(p, 33, 133)) + float(half.call(p, 362, 263))) * 0.5
	var eye_g: float = (float(half.call(g, 33, 133)) + float(half.call(g, 362, 263))) * 0.5
	out["ew"] = float(previous.get("ew", 1.0)) * lerpf(1.0, eye_p / maxf(eye_g, 0.02), GEO_GAIN)
	out["n"] = float(previous.get("n", 0.0)) + GEO_GAIN * (p[I[2]].y - g[I[2]].y)
	# Sorriso alarga a boca e as asas do nariz: essas duas medidas entram pela metade.
	out["nw"] = float(previous.get("nw", 1.0)) * lerpf(1.0, float(ratio.call(64, 294)), 0.5)
	out["m"] = float(previous.get("m", 0.0)) + GEO_GAIN * (float(mid_y.call(p, 61, 291)) - float(mid_y.call(g, 61, 291)))
	out["mw"] = float(previous.get("mw", 1.0)) * lerpf(1.0, float(ratio.call(61, 291)), 0.5)
	# Barba cheia esconde o queixo e a mandíbula: quanto mais barba, menos a foto manda ali.
	var low := 1.0 - 0.85 * clampf(beard, 0.0, 1.0)
	out["ch"] = float(previous.get("ch", 0.0)) + GEO_GAIN * low * (p[I[152]].y - g[I[152]].y)
	var hv: Array = []
	var hk: Array = []
	var old_v := PackedFloat32Array(previous.get("hv", []))
	var old_k := PackedFloat32Array(previous.get("hk", []))
	for pair: Array in OVAL_PAIRS:
		var v: float = mid_y.call(g, pair[0], pair[1])
		var k: float = ratio.call(pair[0], pair[1])
		if hk.size() >= 3:
			k = lerpf(1.0, k, low)
		if old_k.size() == OVAL_PAIRS.size():
			k *= old_k[hk.size()]
			v = lerpf(v, old_v[hv.size()], 0.5)
		hv.append(snappedf(v, 0.001))
		hk.append(snappedf(clampf(k, 0.78, 1.3), 0.001))
	# Alturas em ordem crescente (a têmpora primeiro).
	for i in range(1, hv.size()):
		hv[i] = maxf(float(hv[i]), float(hv[i - 1]) + 0.02)
	out["hv"] = hv
	out["hk"] = hk
	for k: String in ["e", "n", "m", "ch"]:
		out[k] = snappedf(clampf(float(out[k]), -0.15, 0.2), 0.001)
	for k: String in ["x", "ew", "nw", "mw"]:
		out[k] = snappedf(clampf(float(out[k]), 0.8, 1.25), 0.001)
	return out


## Quanto o rosto do jogo ainda difere da foto (média, em meias larguras do rosto).
static func misfit(pts: PackedVector2Array, ref: Dictionary) -> float:
	var g: PackedVector2Array = ref.uv
	var p := aligned(pts, ref)
	var asp := float(ref.get("aspecto", 1.0))
	var sum := 0.0
	for i in p.size():
		sum += Vector2(p[i].x - g[i].x, (p[i].y - g[i].y) * asp).length()
	return sum / float(p.size())


## Do começo ao fim, para um atleta: acerta o formato pelo ponto da foto (duas passadas, só
## fica a que aproxima), desenha a referência e monta a pele. `beard` de 0 a 1 é quanta barba a
## foto tem. Devolve {geo, pele: Image, antes, depois} ou vazio.
static func scan(host: Node, seed_value: int, eth: int, age: int, look: Dictionary, photo: Image, pts: PackedVector2Array, beard := 0.0) -> Dictionary:
	if not sharp_enough(pts):
		return {}
	var shaped := look.duplicate()
	shaped.erase("geo")
	shaped.erase("scan")
	shaped.erase("scanh")
	var ref: Dictionary = await game_reference(host, seed_value, eth, age, shaped)
	if ref.is_empty():
		return {}
	var first := misfit(pts, ref)
	var best := first
	var geo := {}
	for pass_i in 2:
		var next := fit_geo(pts, ref, geo, beard)
		shaped["geo"] = next
		var again: Dictionary = await game_reference(host, seed_value, eth, age, shaped)
		if again.is_empty():
			break
		var miss := misfit(pts, again)
		if miss > best - 0.001:
			break
		best = miss
		geo = next
		ref = again
	var skin := build(photo, pts, ref, beard)
	if skin == null:
		return {}
	var out := {"geo": geo, "pele": skin, "antes": first, "depois": best}
	var hair := build_hair(photo, pts, ref)
	if hair != null:
		out["cabelo"] = hair
	return out


# --- Deformação (placa fina) ---------------------------------------------------------------------

static func _kernel(d2: float) -> float:
	return 0.0 if d2 < 1e-12 else d2 * log(d2) * 0.5


## Mapa suave de `from` (uv do jogo) para `to` (pixels da foto), amostrado na grade GW × GH.
## `win`: [u0, u1, v0, v1, colunas, linhas] da grade (padrão: a janela do rosto).
static func warp_grid(from: PackedVector2Array, to: PackedVector2Array, weights: PackedFloat32Array = PackedFloat32Array(), win: Array = []) -> PackedVector2Array:
	var wu0: float = win[0] if win.size() == 6 else U0
	var wu1: float = win[1] if win.size() == 6 else U1
	var wv0: float = win[2] if win.size() == 6 else V0
	var wv1: float = win[3] if win.size() == 6 else V1
	var gw: int = win[4] if win.size() == 6 else GW
	var gh: int = win[5] if win.size() == 6 else GH
	var n := from.size()
	var size := n + 3
	var m: Array[PackedFloat64Array] = []
	for i in size:
		var row := PackedFloat64Array()
		row.resize(size)
		m.append(row)
	var bx := PackedFloat64Array()
	var by := PackedFloat64Array()
	bx.resize(size)
	by.resize(size)
	for i in n:
		for j in n:
			m[i][j] = _kernel(from[i].distance_squared_to(from[j]))
		var wt := weights[i] if weights.size() == n else 1.0
		m[i][i] += SMOOTH / maxf(wt, 0.05)
		m[i][n] = 1.0
		m[i][n + 1] = from[i].x
		m[i][n + 2] = from[i].y
		m[n][i] = 1.0
		m[n + 1][i] = from[i].x
		m[n + 2][i] = from[i].y
		bx[i] = to[i].x
		by[i] = to[i].y
	var sol := _solve2(m, bx, by)
	var out := PackedVector2Array()
	out.resize(gw * gh)
	if sol.is_empty():
		return PackedVector2Array()
	var sx: PackedFloat64Array = sol[0]
	var sy: PackedFloat64Array = sol[1]
	for gj in gh:
		var v := lerpf(wv0, wv1, float(gj) / (gh - 1))
		for gi in gw:
			var u := lerpf(wu0, wu1, float(gi) / (gw - 1))
			var x := sx[n] + sx[n + 1] * u + sx[n + 2] * v
			var y := sy[n] + sy[n + 1] * u + sy[n + 2] * v
			for i in n:
				var kk := _kernel(Vector2(u, v).distance_squared_to(from[i]))
				x += sx[i] * kk
				y += sy[i] * kk
			out[gj * gw + gi] = Vector2(x, y)
	return out


## Eliminação de Gauss com pivô, dois lados direitos de uma vez.
static func _solve2(m: Array[PackedFloat64Array], bx: PackedFloat64Array, by: PackedFloat64Array) -> Array:
	var n := bx.size()
	for c in n:
		var best := c
		for r in range(c + 1, n):
			if absf(m[r][c]) > absf(m[best][c]):
				best = r
		if absf(m[best][c]) < 1e-12:
			return []
		if best != c:
			var t := m[c]
			m[c] = m[best]
			m[best] = t
			var tx := bx[c]
			bx[c] = bx[best]
			bx[best] = tx
			var ty := by[c]
			by[c] = by[best]
			by[best] = ty
		var piv := m[c][c]
		var rowc := m[c]
		for r in range(c + 1, n):
			var f := m[r][c] / piv
			if f == 0.0:
				continue
			var row := m[r]
			for j in range(c, n):
				row[j] -= f * rowc[j]
			bx[r] -= f * bx[c]
			by[r] -= f * by[c]
	for c in range(n - 1, -1, -1):
		var sx := bx[c]
		var sy := by[c]
		var row := m[c]
		for j in range(c + 1, n):
			sx -= row[j] * bx[j]
			sy -= row[j] * by[j]
		bx[c] = sx / row[c]
		by[c] = sy / row[c]
	return [bx, by]


# --- A pele ----------------------------------------------------------------------------------------

## Peso de cada um dos 60 pontos na deformação: o contorno do rosto é o que os pontos erram mais.
static func point_weights() -> PackedFloat32Array:
	var w := PackedFloat32Array()
	w.resize(FacePoints.COUNT)
	w.fill(1.0)
	for i in 18:
		w[i] = 0.25
	w[FacePoints.I[152]] = 0.6
	return w


static func _inside_poly(p: Vector2, poly: PackedVector2Array) -> float:
	# Distância com sinal até o contorno: positiva dentro.
	var best := INF
	var inside := false
	var n := poly.size()
	var j := n - 1
	for i in n:
		var a := poly[i]
		var b := poly[j]
		if (a.y > p.y) != (b.y > p.y) and p.x < (b.x - a.x) * (p.y - a.y) / (b.y - a.y) + a.x:
			inside = not inside
		var ab := b - a
		var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 1e-9), 0.0, 1.0)
		best = minf(best, p.distance_squared_to(a + ab * t))
		j = i
	return sqrt(best) * (1.0 if inside else -1.0)


## Monta a pele: `photo` e os 60 pontos dela, mais a referência do jogo (`game_reference`).
## Devolve uma imagem RGBA de TW × TH no espaço do rosto, ou null.
## `beard`: 0 a 1. Com barba cheia, a boca e o queixo da foto saem e ficam os do jogo, que a barba
## desenhada cobre por cima (3.27: sorriso e lábio da foto vazavam vermelhos no meio da barba).
static func build(photo: Image, pts: PackedVector2Array, ref: Dictionary, beard := 0.0) -> Image:
	if photo == null or photo.is_empty() or pts.size() != FacePoints.COUNT or ref.is_empty():
		return null
	var src := photo
	if src.get_format() != Image.FORMAT_RGBA8:
		src = photo.duplicate()
		src.convert(Image.FORMAT_RGBA8)
	var grid := warp_grid(ref.uv, pts, point_weights())
	if grid.is_empty():
		return null
	var data := src.get_data()
	var w := src.get_width()
	var h := src.get_height()
	# 1. A foto no espaço do rosto, em cheio.
	var rgb := PackedFloat32Array()
	rgb.resize(TW * TH * 3)
	var cover := PackedFloat32Array()
	cover.resize(TW * TH)
	for y in TH:
		var gy := float(y) / (TH - 1) * (GH - 1)
		var j := mini(int(gy), GH - 2)
		var fy := gy - j
		for x in TW:
			var gx := float(x) / (TW - 1) * (GW - 1)
			var i := mini(int(gx), GW - 2)
			var fx := gx - i
			var g := j * GW + i
			var p := grid[g].lerp(grid[g + 1], fx).lerp(grid[g + GW].lerp(grid[g + GW + 1], fx), fy)
			var at := y * TW + x
			if p.x < 0.0 or p.y < 0.0 or p.x > w - 1.0 or p.y > h - 1.0:
				cover[at] = 0.0
				continue
			var c := _bilinear(data, w, h, p.x, p.y)
			var a := float(data[(int(p.y) * w + int(p.x)) * 4 + 3]) / 255.0
			rgb[at * 3] = c.x
			rgb[at * 3 + 1] = c.y
			rgb[at * 3 + 2] = c.z
			cover[at] = a
	# 2. Tom da pele da foto: maçãs e meio da testa.
	var uv: PackedVector2Array = ref.uv
	var I := FacePoints.I
	var eye_l := uv[I[468]]
	var eye_r := uv[I[473]]
	var nose := uv[I[4]]
	var spots := [Vector2(eye_l.x, lerpf(eye_l.y, nose.y, 0.9)), Vector2(eye_r.x, lerpf(eye_r.y, nose.y, 0.9)),
		Vector2(eye_l.x * 1.25, nose.y), Vector2(eye_r.x * 1.25, nose.y),
		Vector2(0.0, float(ref.sobrancelha) - 0.22), Vector2(eye_l.x * 0.6, float(ref.sobrancelha) - 0.2), Vector2(eye_r.x * 0.6, float(ref.sobrancelha) - 0.2)]
	var tones: Array[Vector3] = []
	for s: Vector2 in spots:
		var cx := int((s.x - U0) / (U1 - U0) * TW)
		var cy := int((s.y - V0) / (V1 - V0) * TH)
		for dy in range(-6, 7, 3):
			for dx in range(-6, 7, 3):
				var x := clampi(cx + dx, 0, TW - 1)
				var y := clampi(cy + dy, 0, TH - 1)
				if cover[y * TW + x] > 0.9:
					tones.append(Vector3(rgb[(y * TW + x) * 3], rgb[(y * TW + x) * 3 + 1], rgb[(y * TW + x) * 3 + 2]))
	if tones.size() < 12:
		return null
	tones.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.x + a.y + a.z < b.x + b.y + b.z)
	var tone := Vector3.ZERO
	var lo := tones.size() / 4
	var hi := tones.size() * 3 / 4
	for i in range(lo, hi):
		tone += tones[i]
	tone /= float(hi - lo)
	# 3. Luz larga: razão entre o retrato do jogo e a foto, só onde a foto é pele, bem borrada.
	var base: PackedFloat32Array = ref.base
	var num := PackedFloat32Array()
	var den := PackedFloat32Array()
	var wsum := PackedFloat32Array()
	num.resize(LW * LH * 3)
	den.resize(LW * LH * 3)
	wsum.resize(LW * LH)
	var wsum_photo := PackedFloat32Array()
	wsum_photo.resize(LW * LH)
	var sx := TW / LW
	var sy := TH / LH
	for j in LH:
		for i in LW:
			var acc := Vector3.ZERO
			var cnt := 0.0
			for dy in range(0, sy, 2):
				for dx in range(0, sx, 2):
					var at := (j * sy + dy) * TW + i * sx + dx
					if cover[at] > 0.9:
						acc += Vector3(rgb[at * 3], rgb[at * 3 + 1], rgb[at * 3 + 2])
						cnt += 1.0
			var l := j * LW + i
			if cnt < 1.0:
				continue
			acc /= cnt
			wsum_photo[l] = _skin_like(acc, tone)
			# Para a luz, brilho e sombra na pele também contam (são eles que saem); pelo escuro não.
			var wgt := _skin_like(acc, tone, true)
			var b := Vector3(base[l * 3], base[l * 3 + 1], base[l * 3 + 2])
			# A referência tem olhos, boca e sobrancelha desenhados: só conta onde ela também é pele.
			wgt *= _skin_like(b, Vector3(base[_base_at(spots[2]) * 3], base[_base_at(spots[2]) * 3 + 1], base[_base_at(spots[2]) * 3 + 2]))
			wsum[l] = wgt
			for ch in 3:
				num[l * 3 + ch] = b[ch] * wgt
				den[l * 3 + ch] = acc[ch] * wgt
	var den_raw := den.duplicate()
	_blur(num, 3, LIGHT_SIGMA)
	_blur(den, 3, LIGHT_SIGMA)
	var ratio := PackedFloat32Array()
	ratio.resize(LW * LH * 3)
	var base_tone := Vector3(base[_base_at(spots[2]) * 3], base[_base_at(spots[2]) * 3 + 1], base[_base_at(spots[2]) * 3 + 2]) + Vector3(base[_base_at(spots[3]) * 3], base[_base_at(spots[3]) * 3 + 1], base[_base_at(spots[3]) * 3 + 2])
	base_tone *= 0.5
	for l in LW * LH:
		for ch in 3:
			var d := den[l * 3 + ch]
			var global := base_tone[ch] / maxf(tone[ch], 0.02)
			ratio[l * 3 + ch] = clampf(num[l * 3 + ch] / d, global * 0.5, global * 1.7) if d > 1e-4 else global
	# 4. Máscara: dentro do contorno do rosto, some antes da borda. Perto da borda e na testa só
	# entra o que é pele na foto (cabelo solto, franja, faixa e barba cheia ficam de fora).
	var edge: PackedVector2Array = ref.borda
	var mask := PackedFloat32Array()
	mask.resize(LW * LH)
	var skin_lo := PackedFloat32Array()
	skin_lo.resize(LW * LH)
	for l in LW * LH:
		skin_lo[l] = wsum_photo[l]
	_blur(skin_lo, 1, 0.8)
	var brow := float(ref.sobrancelha)
	var asp := float(ref.get("aspecto", 1.0))
	var shave := clampf((beard - 0.3) / 0.4, 0.0, 1.0) * 0.85
	for j in LH:
		var v := lerpf(V0, V1, (j + 0.5) / LH)
		for i in LW:
			var u := lerpf(U0, U1, (i + 0.5) / LW)
			var d := _inside_poly(Vector2(u, v), edge)
			var a := smoothstep(0.03, 0.2, d)
			var ring := 1.0 - smoothstep(0.22, 0.42, d)
			ring = maxf(ring, 1.0 - smoothstep(brow - 0.3, brow - 0.12, v))
			if v < nose.y:
				# Da ponta do nariz para cima, fora de olhos, sobrancelhas e nariz, mecha solta não entra.
				var near := INF
				for q in range(18, 50):
					near = minf(near, Vector2(u - uv[q].x, (v - uv[q].y) * asp).length_squared())
				ring = maxf(ring, smoothstep(0.13, 0.2, sqrt(near)))
			a *= lerpf(1.0, smoothstep(0.25, 0.6, skin_lo[j * LW + i]), ring)
			a *= 1.0 - shave * smoothstep(nose.y + 0.04, nose.y + 0.16, v)
			mask[j * LW + i] = a
	_blur(mask, 1, 0.7)
	# O tom médio do rosto escaneado fica igual ao do rosto do jogo (o corpo e o pescoço são dele).
	var got := Vector3.ZERO
	var want := Vector3.ZERO
	for l in LW * LH:
		var wt := mask[l] * wsum[l]
		if wt <= 0.0:
			continue
		for ch in 3:
			if wsum[l] > 1e-4:
				got[ch] += wt * (den_raw[l * 3 + ch] / wsum[l]) * ratio[l * 3 + ch]
				want[ch] += wt * base[l * 3 + ch]
	for ch in 3:
		var fix := clampf(want[ch] / got[ch], 0.75, 1.35) if got[ch] > 1e-4 else 1.0
		for l in LW * LH:
			ratio[l * 3 + ch] *= fix
	# 5. Junta tudo.
	var out := PackedByteArray()
	out.resize(TW * TH * 4)
	for y in TH:
		var ly := clampf((y + 0.5) / TH * LH - 0.5, 0.0, LH - 1.001)
		var j := int(ly)
		var fy := ly - j
		var v := lerpf(V0, V1, (y + 0.5) / TH)
		for x in TW:
			var lx := clampf((x + 0.5) / TW * LW - 0.5, 0.0, LW - 1.001)
			var i := int(lx)
			var fx := lx - i
			var l := j * LW + i
			var w00 := (1.0 - fx) * (1.0 - fy)
			var w10 := fx * (1.0 - fy)
			var w01 := (1.0 - fx) * fy
			var w11 := fx * fy
			var at := y * TW + x
			var a := (mask[l] * w00 + mask[l + 1] * w10 + mask[l + LW] * w01 + mask[l + LW + 1] * w11) * cover[at]
			var px := Vector3(rgb[at * 3], rgb[at * 3 + 1], rgb[at * 3 + 2])
			for ch in 3:
				var r := ratio[l * 3 + ch] * w00 + ratio[(l + 1) * 3 + ch] * w10 + ratio[(l + LW) * 3 + ch] * w01 + ratio[(l + LW + 1) * 3 + ch] * w11
				out[at * 4 + ch] = clampi(roundi(px[ch] * r * 255.0), 0, 255)
			out[at * 4 + 3] = clampi(roundi(a * 255.0), 0, 255)
	return Image.create_from_data(TW, TH, false, Image.FORMAT_RGBA8, out)


static func _base_at(s: Vector2) -> int:
	return clampi(int((s.y - V0) / (V1 - V0) * LH), 0, LH - 1) * LW + clampi(int((s.x - U0) / (U1 - U0) * LW), 0, LW - 1)


## 1 quando a cor parece a pele `tone` (mesma cor, mais clara ou mais escura), 0 quando é pelo, olho ou fundo.
static func _skin_like(c: Vector3, tone: Vector3, any_light := false) -> float:
	var lc := maxf(c.x + c.y + c.z, 0.03)
	var lt := maxf(tone.x + tone.y + tone.z, 0.03)
	var chroma := (c / lc).distance_to(tone / lt)
	var light := lc / lt
	if any_light:
		return (1.0 - smoothstep(0.05, 0.12, chroma)) * smoothstep(0.3, 0.5, light)
	return (1.0 - smoothstep(0.035, 0.09, chroma)) * smoothstep(0.45, 0.7, light) * (1.0 - smoothstep(2.2, 2.8, light))


## Borrão gaussiano separável numa grade LW × LH com `ch` canais.
static func _blur(a: PackedFloat32Array, ch: int, sigma: float) -> void:
	var r := int(ceil(sigma * 2.5))
	var k := PackedFloat32Array()
	for i in range(-r, r + 1):
		k.append(exp(-float(i * i) / (2.0 * sigma * sigma)))
	var tmp := PackedFloat32Array()
	tmp.resize(a.size())
	for j in LH:
		for i in LW:
			for c in ch:
				var s := 0.0
				for d in range(-r, r + 1):
					s += a[(j * LW + clampi(i + d, 0, LW - 1)) * ch + c] * k[d + r]
				tmp[(j * LW + i) * ch + c] = s
	for j in LH:
		for i in LW:
			for c in ch:
				var s := 0.0
				for d in range(-r, r + 1):
					s += tmp[(clampi(j + d, 0, LH - 1) * LW + i) * ch + c] * k[d + r]
				a[(j * LW + i) * ch + c] = s


# --- O cabelo -------------------------------------------------------------------------------------

## O cabelo da foto no espaço do rosto (3.28): a mesma deformação da pele, numa janela maior, com a
## transparência ponto a ponto. A chance de cabelo vem da rede das camadas (`PhotoLayers`, grade
## presa às pupilas) e a borda fica mais fina pela cor: o que é mais parecido com o fundo ou com a
## pele do que com o cabelo some. Dentro do rosto, abaixo das sobrancelhas, não entra (sobrancelha,
## barba e sombra ficam com a pele e o desenho). Null quando não há cabelo (careca).
static func build_hair(photo: Image, pts: PackedVector2Array, ref: Dictionary) -> Image:
	if photo == null or photo.is_empty() or pts.size() != FacePoints.COUNT or ref.is_empty():
		return null
	var field := PhotoLayers.hair_field(photo, pts)
	if field.is_empty() or not field.has("hair"):
		return null
	var src := photo
	if src.get_format() != Image.FORMAT_RGBA8:
		src = photo.duplicate()
		src.convert(Image.FORMAT_RGBA8)
	var grid := warp_grid(ref.uv, pts, point_weights(), [HU0, HU1, HV0, HV1, HGW, HGH])
	if grid.is_empty():
		return null
	var data := src.get_data()
	var w := src.get_width()
	var h := src.get_height()
	var prob: PackedFloat32Array = field.p
	var o: Vector2 = field.o
	var iod: float = field.iod
	var cs := cos(float(field.ang))
	var sn := sin(float(field.ang))
	var hair_c := PhotoLayers.color_of(field.hair)
	var bg_c := PhotoLayers.color_of(field.bg)
	var skin_c := PhotoLayers.color_of(field.skin)
	var hv := Vector3(hair_c.r, hair_c.g, hair_c.b)
	var bv := Vector3(bg_c.r, bg_c.g, bg_c.b)
	var sv := Vector3(skin_c.r, skin_c.g, skin_c.b)
	# A cor só afina a borda quando o cabelo se separa dela (cabelo preto em fundo escuro não).
	var hb := hv.distance_to(bv)
	var hs := hv.distance_to(sv)
	var wb := smoothstep(0.08, 0.2, hb)
	var ws := smoothstep(0.08, 0.2, hs)
	# Exposição: o mesmo ganho que leva a pele da foto ao tom do jogo, pela metade.
	var game := Vector3.ZERO
	var n_game := 0
	var base: PackedFloat32Array = ref.base
	var uv: PackedVector2Array = ref.uv
	for q: int in [FacePoints.I[468], FacePoints.I[473]]:
		var spot := Vector2(uv[q].x, lerpf(uv[q].y, uv[FacePoints.I[4]].y, 0.9))
		var at := _base_at(spot)
		game += Vector3(base[at * 3], base[at * 3 + 1], base[at * 3 + 2])
		n_game += 1
	game /= maxf(1.0, n_game)
	var gain := Vector3.ONE
	for ch in 3:
		gain[ch] = lerpf(1.0, clampf(game[ch] / maxf(sv[ch], 0.03), 0.75, 1.35), 0.5)
	var edge: PackedVector2Array = ref.borda
	var brow := float(ref.sobrancelha)
	var img := Image.create(HTW, HTH, false, Image.FORMAT_RGBA8)
	var out := PackedByteArray()
	out.resize(HTW * HTH * 4)
	var alpha := PackedFloat32Array()
	alpha.resize(HTW * HTH)
	for y in HTH:
		var gy := float(y) / (HTH - 1) * (HGH - 1)
		var j := mini(int(gy), HGH - 2)
		var fy := gy - j
		var v := lerpf(HV0, HV1, float(y) / (HTH - 1))
		for x in HTW:
			var gx := float(x) / (HTW - 1) * (HGW - 1)
			var i := mini(int(gx), HGW - 2)
			var fx := gx - i
			var g := j * HGW + i
			var p := grid[g].lerp(grid[g + 1], fx).lerp(grid[g + HGW].lerp(grid[g + HGW + 1], fx), fy)
			if p.x < 0.0 or p.y < 0.0 or p.x > w - 1.0 or p.y > h - 1.0:
				continue
			if data[(int(p.y) * w + int(p.x)) * 4 + 3] < 128:
				continue
			# Chance de cabelo na grade das camadas (bilinear).
			var rel := p - o
			var lu := (rel.x * cs + rel.y * sn) / iod
			var lv := (-rel.x * sn + rel.y * cs) / iod
			var cu := (lu - PhotoLayers.U0) / PhotoLayers.STEP
			var cv := (lv - PhotoLayers.V0) / PhotoLayers.STEP
			if cu < 0.0 or cv < 0.0 or cu > PhotoLayers.NU - 1.001 or cv > PhotoLayers.NV - 1.001:
				continue
			var ci := int(cu)
			var cj := int(cv)
			var tu := cu - ci
			var tv := cv - cj
			var k0 := cj * PhotoLayers.NU + ci
			var ph := lerpf(lerpf(prob[k0], prob[k0 + 1], tu), lerpf(prob[k0 + PhotoLayers.NU], prob[k0 + PhotoLayers.NU + 1], tu), tv)
			var a := smoothstep(0.3, 0.7, ph)
			if a <= 0.0:
				continue
			var c := _bilinear(data, w, h, p.x, p.y)
			# Borda pela cor: mais perto do fundo (ou da pele) que do cabelo, sai.
			var dh := c.distance_to(hv)
			if wb > 0.0:
				a *= lerpf(1.0, clampf((c.distance_to(bv) - dh) / maxf(hb * 0.5, 0.02) + 0.5, 0.0, 1.0), wb)
			if ws > 0.0 and ph < 0.85:
				a *= lerpf(1.0, clampf((c.distance_to(sv) - dh) / maxf(hs * 0.5, 0.02) + 0.5, 0.0, 1.0), ws)
			# Dentro do rosto, da sobrancelha para baixo, fica a pele.
			var u := lerpf(HU0, HU1, float(x) / (HTW - 1))
			var inside := _inside_poly(Vector2(u, v), edge)
			a *= 1.0 - smoothstep(0.02, 0.12, inside) * smoothstep(brow - 0.08, brow + 0.08, v)
			if a <= 0.004:
				continue
			alpha[y * HTW + x] = a
			var at := (y * HTW + x) * 4
			out[at] = clampi(roundi(c.x * gain.x * 255.0), 0, 255)
			out[at + 1] = clampi(roundi(c.y * gain.y * 255.0), 0, 255)
			out[at + 2] = clampi(roundi(c.z * gain.z * 255.0), 0, 255)
	# Só o cabelo ligado ao alto da cabeça: cinturão, luva ou sombra escura no ombro, soltos lá
	# embaixo, ficam de fora (3.28: o cinturão do Islam virava um tufo no ombro).
	var reach := PackedByteArray()
	reach.resize(HTW * HTH)
	var stack := PackedInt32Array()
	var top_row := int((0.0 - HV0) / (HV1 - HV0) * HTH)
	for i in top_row * HTW:
		if alpha[i] > 0.25:
			reach[i] = 1
			stack.append(i)
	while not stack.is_empty():
		var i := stack[stack.size() - 1]
		stack.resize(stack.size() - 1)
		var x := i % HTW
		for jn: int in [i - 1 if x > 0 else -1, i + 1 if x < HTW - 1 else -1, i - HTW, i + HTW]:
			if jn >= 0 and jn < HTW * HTH and reach[jn] == 0 and alpha[jn] > 0.1:
				reach[jn] = 1
				stack.append(jn)
	# A borda fina (abaixo de 0,1) fica se encostar no que foi alcançado.
	var total := 0.0
	for i in HTW * HTH:
		var a := alpha[i]
		if a <= 0.0:
			continue
		if reach[i] == 0:
			var x := i % HTW
			var near := (x > 0 and reach[i - 1] == 1) or (x < HTW - 1 and reach[i + 1] == 1) or (i >= HTW and reach[i - HTW] == 1) or (i + HTW < HTW * HTH and reach[i + HTW] == 1)
			if not near or a > 0.1:
				continue
		total += a
		out[i * 4 + 3] = clampi(roundi(a * 255.0), 0, 255)
	if total < MIN_HAIR * HTW * HTH:
		last_hair_cover = 0.0
		return null
	# Quanto do alto do crânio do jogo o recorte cobre. Cabelo preso, loiro claro ou rente sai pela
	# metade, só um tufo solto lá em cima: aí fica o penteado desenhado (3.28: a Valentina ficava
	# careca com um coque flutuando). Testa alta e risca no meio (Amanda) ainda passam.
	var cover := 0.0
	var n_cover := 0
	for y in HTH:
		var v := lerpf(HV0, HV1, float(y) / (HTH - 1))
		if v < SCALP_V.x or v > SCALP_V.y:
			continue
		for x in HTW:
			var u := lerpf(HU0, HU1, float(x) / (HTW - 1))
			if absf(u) > 0.7 or _inside_poly(Vector2(u, v), edge) < 0.04:
				continue
			cover += float(out[(y * HTW + x) * 4 + 3]) / 255.0
			n_cover += 1
	cover /= maxf(1.0, n_cover)
	last_hair_cover = cover
	if cover < MIN_SCALP:
		return null
	img.set_data(HTW, HTH, false, Image.FORMAT_RGBA8, out)
	# Sem franja preta: a cor de quem é quase transparente vem do vizinho opaco.
	img.fix_alpha_edges()
	return img


# --- Guardado no aparelho ------------------------------------------------------------------------

static func path_of(key: String) -> String:
	return DIR.path_join(key.validate_filename() + ".webp")


## Grava a pele e devolve a etiqueta que vai no visual (`look.scan`): muda a cada escaneamento,
## para o cache dos retratos refazer o desenho.
static func store(key: String, img: Image) -> String:
	if img == null or key == "":
		return ""
	DirAccess.make_dir_recursive_absolute(DIR)
	if img.save_webp(path_of(key), false, 0.9) != OK:
		return ""
	var tag := "%s:%d" % [key, int(Time.get_unix_time_from_system())]
	_lock.lock()
	_tex.clear()
	_lock.unlock()
	return tag


static func erase(key: String) -> void:
	if FileAccess.file_exists(path_of(key)):
		DirAccess.remove_absolute(path_of(key))
	_lock.lock()
	_tex.clear()
	_lock.unlock()


static func has(key: String) -> bool:
	return FileAccess.file_exists(path_of(key))


## A textura da etiqueta `tag` ("chave:quando"), ou null. Pode ser chamada de outra thread.
static func texture(tag: String) -> CanvasTexture:
	var key := tag.get_slice(":", 0)
	if key == "":
		return null
	_lock.lock()
	if not _tex.has(tag):
		var ct: CanvasTexture = null
		var path := path_of(key)
		if FileAccess.file_exists(path):
			var img := Image.load_from_file(path)
			if img != null and not img.is_empty():
				img.generate_mipmaps()
				ct = CanvasTexture.new()
				ct.diffuse_texture = ImageTexture.create_from_image(img)
				ct.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
				ct.texture_repeat = CanvasItem.TEXTURE_REPEAT_DISABLED
		_tex[tag] = ct
	var out: CanvasTexture = _tex[tag]
	_lock.unlock()
	return out
