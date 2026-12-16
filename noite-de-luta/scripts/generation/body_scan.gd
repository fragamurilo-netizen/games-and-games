class_name BodyScan
extends RefCounted
## Corpo escaneado pela foto de corpo inteiro (3.29, pedido do Murilo: "tem como o corpo ser tbm?").
## A foto da ESPN sem fundo vira um atlas no espaço das peças do corpo do jogo:
## - tronco: x de -1 a 1 entre as bordas, v de 0 na clavícula a 1 no cós;
## - braços e pernas: x de -1 a 1 de uma borda à outra (esquerda e direita da tela), t de 0 no
##   alto do deltoide (ou 0,3 cabeça acima da virilha) a 1 no punho (ou logo abaixo do tornozelo).
## `BodyView` desenha o atlas por cima das malhas: pele, músculo, pelo, veia e tatuagem de verdade.
## Só entra pele (`InkScan.ink_map`: a área cercada de pele, com a tinta dentro): calção, luva,
## cinturão e fundo ficam transparentes e o corpo desenhado aparece. Peça que a pose esconde
## (braço cruzado, punho na guarda, cinturão no ombro) fica de fora e segue desenhada.
## A foto nunca vai para o save nem para o APK: o atlas fica em `user://escaneados/`.

const AW := 512
const AH := 320
## Peças no atlas. "_d" é o lado direito do atleta, à esquerda da tela (sx -1 no `BodyView`).
const PARTS := {
	"tronco": Rect2i(0, 0, 192, 256),
	"braco_d": Rect2i(192, 0, 56, 256),
	"braco_e": Rect2i(248, 0, 56, 256),
	"perna_d": Rect2i(304, 0, 96, 320),
	"perna_e": Rect2i(400, 0, 96, 320),
}
const BITS := {"tronco": 1, "braco_d": 2, "braco_e": 4, "perna_d": 8, "perna_e": 16}
## Janela de cada peça no seu espaço: x0, x1, t0, t1.
const WIN_TORSO := [-1.0, 1.0, -0.08, 1.1]
const WIN_LIMB := [-1.0, 1.0, -0.03, 1.03]
## Pele mínima dentro da peça para ela valer (o resto fica desenhado).
const MIN_TORSO_SKIN := 0.8
const MIN_ARM_SKIN := 0.8
const MIN_LEG_SKIN := 0.7
## Pele do tronco que algo na frente (luva, cinturão) pode tirar antes de o tronco sair.
const MAX_FRONT := 0.12
## Expoente das sombras em volta da pele média (1 deixa como na foto).
const SHADOW := 0.85
## O atlas guarda a pele em relação à média de cada peça: 0,5 é igual a ela (até o dobro de luz).
const NEUTRAL := 0.5
## Expoente na tinta: a tatuagem ganha contraste (a luz do corpo desenhado por baixo a apagava).
const INK_POW := 1.35


## Parte da tela (bit) que a etiqueta `tag` ("chave~corpo:hora:bits") cobre.
static func bits_of(tag: String) -> int:
	return tag.get_slice(":", 2).to_int() if tag.get_slice_count(":") >= 3 else 0


static func bit_of(part: String) -> int:
	return int(BITS.get(part, 0))


## Peso das peças em `bits` (o tronco vale duas: é onde ficam músculo e tatuagem).
static func count_parts(bits: int) -> int:
	var n := 0
	for part: String in BITS:
		if bits & int(BITS[part]):
			n += 2 if part == "tronco" else 1
	return n


## UV no atlas de um ponto (x, t) da peça.
static func uv(part: String, x: float, t: float) -> Vector2:
	var r: Rect2i = PARTS[part]
	var win: Array = WIN_TORSO if part == "tronco" else WIN_LIMB
	var fx := clampf(inverse_lerp(float(win[0]), float(win[1]), x), 0.0, 1.0)
	var ft := clampf(inverse_lerp(float(win[2]), float(win[3]), t), 0.0, 1.0)
	return Vector2((r.position.x + 0.5 + fx * (r.size.x - 1.0)) / AW, (r.position.y + 0.5 + ft * (r.size.y - 1.0)) / AH)


## Lê a silhueta da foto e acha as peças. Devolve {} sem silhueta de pé.
## Medidas em linhas do mapa de tinta (`InkScan.MAP_ROWS`).
static func analyze(photo: Image) -> Dictionary:
	var map := InkScan.ink_map(photo)
	if map.is_empty():
		return {}
	var w: int = map.w
	var h: int = map.h
	var area: PackedByteArray = map.area
	var small := photo.duplicate() as Image
	small.resize(w, h, Image.INTERPOLATE_BILINEAR)
	small.convert(Image.FORMAT_RGBA8)
	var data := small.get_data()
	var spans: Array = []
	var top := -1
	var bottom := -1
	for y in h:
		var row: Array = []
		var start := -1
		for x in w + 1:
			var on := x < w and data[(y * w + x) * 4 + 3] > 127
			if on and start < 0:
				start = x
			elif not on and start >= 0:
				if x - start >= 2:
					row.append(Vector2i(start, x))
				start = -1
		spans.append(row)
		if not row.is_empty():
			if top < 0:
				top = y
			bottom = y
	if top < 0 or bottom - top < h * 0.6:
		return {}
	var height := float(bottom - top)
	var unit := height / 7.6
	var widest := func(y: int) -> Vector2i:
		var best := Vector2i.ZERO
		for s: Vector2i in spans[clampi(y, 0, h - 1)]:
			if s.y - s.x > best.y - best.x:
				best = s
		return best
	var at := func(f: float) -> int: return clampi(top + roundi(height * f), 0, h - 1)
	# Ombros: a linha mais larga entre 15% e 24% da altura (como em InkScan.zones).
	var sh := Vector2i.ZERO
	var sh_y: int = at.call(0.2)
	for y in range(at.call(0.15), at.call(0.24)):
		var s: Vector2i = widest.call(y)
		if s.y - s.x > sh.y - sh.x:
			sh = s
			sh_y = y
	var sw := float(sh.y - sh.x)
	if sw < w * 0.2 or sw > height * 0.55:
		return {}
	var cx := (sh.x + sh.y) * 0.5
	# Pescoço: a linha mais estreita entre o queixo e os ombros; a clavícula, onde o corpo abre.
	var neck_y: int = at.call(0.12)
	var neck_w := INF
	for y in range(at.call(0.09), sh_y):
		var s: Vector2i = widest.call(y)
		if s.y - s.x > 0 and s.y - s.x < neck_w:
			neck_w = s.y - s.x
			neck_y = y
	var clav := float(sh_y)
	for y in range(neck_y, sh_y + 1):
		var s: Vector2i = widest.call(y)
		if s.y - s.x >= sw * 0.62:
			clav = float(y)
			break
	var central := func(y: int) -> Vector2i:
		var best := Vector2i.ZERO
		var best_d := INF
		for s: Vector2i in spans[clampi(y, 0, h - 1)]:
			var d := 0.0 if (s.x <= cx and cx <= s.y) else minf(absf(s.x - cx), absf(s.y - cx))
			if d < best_d:
				best_d = d
				best = s
		return best
	var skin_at := func(x: float, y: float) -> bool:
		var xi := clampi(int(x), 0, w - 1)
		var yi := clampi(int(y), 0, h - 1)
		return area[yi * w + xi] == 1
	var skin_frac := func(x0: float, x1: float, y: int) -> float:
		var n := 0
		var k := 0
		for x in range(int(x0), int(x1) + 1):
			if x < 0 or x >= w:
				continue
			n += 1
			if area[clampi(y, 0, h - 1) * w + x] == 1:
				k += 1
		return float(k) / maxf(1.0, n)
	# Braço solto do lado `s` (-1 à esquerda da tela) na linha y: o trecho fora do tronco.
	var arm_span := func(y: int, s: int) -> Vector2i:
		var c: Vector2i = central.call(y)
		var row: Array = spans[clampi(y, 0, h - 1)]
		var best := Vector2i.ZERO
		for sp: Vector2i in row:
			if sp == c:
				continue
			var mid := (sp.x + sp.y) * 0.5
			if (s < 0 and sp.y <= c.x and mid > cx - sw * 0.75) or (s > 0 and sp.x >= c.y and mid < cx + sw * 0.75):
				if sp.y - sp.x <= sw * 0.34 and sp.y - sp.x > best.y - best.x:
					best = sp
		return best
	# Cós: no meio do corpo, a pele acaba e começa o calção.
	var band := -1.0
	for y in range(int(sh_y + unit * 1.0), mini(h - 3, int(sh_y + unit * 3.4))):
		var c0 := cx - sw * 0.12
		var c1 := cx + sw * 0.12
		if skin_frac.call(c0, c1, y) < 0.4 and skin_frac.call(c0, c1, y + 1) < 0.4 and skin_frac.call(c0, c1, y + 2) < 0.4:
			band = float(y)
			break
	var on_mask := PackedByteArray()
	on_mask.resize(w * h)
	for i in w * h:
		on_mask[i] = 1 if data[i * 4 + 3] > 127 else 0
	var out := {"w": w, "h": h, "area": area, "on": on_mask, "unit": unit, "top": top, "bottom": bottom, "cx": cx, "sw": sw,
		"ombro": sh_y, "clavicula": clav, "cos": band, "partes": {}}
	var parts: Dictionary = out.partes
	# --- Braços soltos e tronco ---------------------------------------------------------------
	var hanging := {}
	for s: int in [-1, 1]:
		var n := 0
		var k := 0
		for y in range(int(sh_y + unit * 1.0), int(sh_y + unit * 1.9)):
			n += 1
			var sp: Vector2i = arm_span.call(y, s)
			if sp != Vector2i.ZERO:
				k += 1
		hanging[s] = float(k) / maxf(1.0, n)
	# Bordas do tronco: onde o braço está solto daquele lado, a borda do trecho do meio.
	var edges := {}
	if band > clav + unit:
		for s: int in [-1, 1]:
			var known := PackedFloat32Array()
			var have := PackedByteArray()
			var rows := int(band) - int(clav) + 1
			known.resize(rows)
			have.resize(rows)
			for i in rows:
				var y := int(clav) + i
				var c: Vector2i = central.call(y)
				var sp: Vector2i = arm_span.call(y, s)
				if sp != Vector2i.ZERO and float(c.y - c.x) < sw * 0.95:
					known[i] = float(c.x if s < 0 else c.y)
					have[i] = 1
			# A clavícula fica a um terço do ombro do centro; entre ela e a axila, linha reta.
			if have[0] == 0:
				known[0] = cx + s * sw * 0.33
				have[0] = 1
			edges[s] = _fill(known, have)
	if edges.size() == 2:
		parts["tronco"] = {"y0": clav, "y1": band, "l": edges[-1], "r": edges[1]}
	# Braços: do alto do deltoide ao punho (onde a luva começa).
	for s: int in [-1, 1]:
		if float(hanging[s]) < 0.25:
			continue
		var y_sep := -1
		for y in range(sh_y, int(sh_y + unit * 1.9)):
			if arm_span.call(y, s) != Vector2i.ZERO:
				y_sep = y
				break
		if y_sep < 0:
			continue
		# Largura do braço onde ele está solto, para seguir o trecho encostado no tronco.
		var half := 0.0
		var n_half := 0
		for y in range(y_sep, int(sh_y + unit * 2.0)):
			var sp: Vector2i = arm_span.call(y, s)
			if sp != Vector2i.ZERO:
				half += (sp.y - sp.x) * 0.5
				n_half += 1
		half /= maxf(1.0, n_half)
		var y_wrist := -1
		var y_end := y_sep
		for y in range(y_sep, mini(h, int(sh_y + unit * 3.8))):
			var sp: Vector2i = arm_span.call(y, s)
			var mid := 0.0
			var wd := 0.0
			if sp != Vector2i.ZERO:
				mid = (sp.x + sp.y) * 0.5
				wd = sp.y - sp.x
			else:
				# Encostado: o contorno de fora continua o braço.
				var whole: Vector2i = widest.call(y)
				var outer := float(whole.x if s < 0 else whole.y)
				if whole == Vector2i.ZERO or absf(outer - cx) < sw * 0.3:
					break
				mid = outer - s * half
				wd = half * 2.0
			y_end = y
			if y_wrist < 0 and y > sh_y + unit * 1.4 and skin_frac.call(mid - wd * 0.25, mid + wd * 0.25, y) < 0.35:
				y_wrist = y
		if y_wrist < 0:
			y_wrist = int(y_end - unit * 0.45)
		var y_top := clav - unit * 0.05
		if y_wrist - y_top < unit * 1.8 or y_wrist - y_top > unit * 3.6:
			continue
		var rows := y_wrist - int(y_top) + 1
		var ctr := PackedFloat32Array()
		var hw := PackedFloat32Array()
		var have := PackedByteArray()
		ctr.resize(rows)
		hw.resize(rows)
		have.resize(rows)
		var typical := 0.0
		var n_typ := 0
		for y in range(y_sep, y_wrist):
			var sp: Vector2i = arm_span.call(y, s)
			if sp != Vector2i.ZERO:
				typical += (sp.y - sp.x) * 0.5
				n_typ += 1
		typical /= maxf(1.0, n_typ)
		for i in rows:
			var y := int(y_top) + i
			var sp: Vector2i = arm_span.call(y, s)
			if sp != Vector2i.ZERO:
				ctr[i] = (sp.x + sp.y) * 0.5
				hw[i] = (sp.y - sp.x) * 0.5
				have[i] = 1
			elif y > y_sep and n_typ > 0:
				# Braço encostado no tronco: o contorno de fora e a largura de onde ele está solto.
				var wd: Vector2i = widest.call(y)
				var outer := float(wd.x if s < 0 else wd.y)
				ctr[i] = outer - s * typical
				hw[i] = typical
				have[i] = 1
			elif y < y_sep:
				# Deltoide: do contorno de fora até a borda do tronco.
				var wd: Vector2i = widest.call(y)
				var outer := float(wd.x if s < 0 else wd.y)
				var inner := cx + s * sw * 0.3
				if parts.has("tronco"):
					inner = _at(parts.tronco.l if s < 0 else parts.tronco.r, y - clav)
				if (inner - outer) * s > 2.0:
					ctr[i] = (outer + inner) * 0.5
					hw[i] = absf(inner - outer) * 0.5
					have[i] = 1
		# "ts": onde o braço desgruda do tronco. Acima dele a borda de dentro é chute (a axila e o
		# lado do peito entravam no braço), então a foto só entra dali para baixo.
		parts["braco_d" if s < 0 else "braco_e"] = {"y0": y_top, "y1": float(y_wrist), "c": _fill(ctr, have), "hw": _fill(hw, have),
			"ts": clampf((y_sep - y_top) / float(y_wrist - y_top), 0.0, 0.7)}
	# --- Pernas -------------------------------------------------------------------------------
	# Pernas: os dois trechos mais largos da linha (mão ao lado da coxa é estreita e fica de fora).
	var leg_span := func(y: int, s: int) -> Vector2i:
		var row: Array = spans[clampi(y, 0, h - 1)]
		var big: Array = []
		for sp: Vector2i in row:
			if sp.y - sp.x >= sw * 0.12:
				big.append(sp)
		big.sort_custom(func(p1: Vector2i, p2: Vector2i) -> bool: return (p1.y - p1.x) > (p2.y - p2.x))
		if big.size() < 2:
			return Vector2i.ZERO
		var a1: Vector2i = big[0]
		var a2: Vector2i = big[1]
		var left := a1 if a1.x < a2.x else a2
		var right := a2 if a1.x < a2.x else a1
		# Os dois perto do meio do corpo, um de cada lado.
		var gap := (left.y + right.x) * 0.5
		if absf(gap - cx) > sw * 0.45 or right.x - left.y > sw * 0.9:
			return Vector2i.ZERO
		return left if s < 0 else right
	# Virilha de verdade fica perto da metade da altura; o vão entre as pernas pode começar bem
	# mais baixo (calção largo encosta uma perna na outra).
	var crotch := -1
	var from: int = int(band) if band > 0 else int(at.call(0.42))
	for y in range(from, at.call(0.75)):
		if leg_span.call(y, -1) != Vector2i.ZERO:
			crotch = y
			break
	if crotch > 0:
		crotch = clampi(crotch, int(band + unit * 0.5) if band > 0 else 0, int(at.call(0.49)))
	out["virilha"] = crotch
	if crotch > 0:
		for s: int in [-1, 1]:
			var ankle := -1
			var narrow := INF
			for y in range(at.call(0.86), at.call(0.97)):
				var sp: Vector2i = leg_span.call(y, s)
				if sp != Vector2i.ZERO and sp.y - sp.x < narrow:
					narrow = sp.y - sp.x
					ankle = y
			if ankle < 0:
				continue
			var y0 := crotch - unit * 0.3
			var y1 := ankle + unit * 0.08
			var rows := int(y1) - int(y0) + 1
			var ctr := PackedFloat32Array()
			var hw := PackedFloat32Array()
			var have := PackedByteArray()
			ctr.resize(rows)
			hw.resize(rows)
			have.resize(rows)
			var typical := -1.0
			var n_ok := 0
			for i in rows:
				var y := int(y0) + i
				if y < crotch:
					continue
				var sp: Vector2i = leg_span.call(y, s)
				if sp == Vector2i.ZERO:
					continue
				var half := (sp.y - sp.x) * 0.5
				# Mão encostada na coxa alarga o trecho: fica de fora.
				if typical > 0.0 and half > typical * 1.3:
					continue
				ctr[i] = (sp.x + sp.y) * 0.5
				hw[i] = half
				have[i] = 1
				n_ok += 1
				typical = half if typical < 0.0 else lerpf(typical, half, 0.2)
			out["perna%d" % s] = [ankle, n_ok]
			if n_ok < (ankle - crotch) * 0.6:
				continue
			parts["perna_d" if s < 0 else "perna_e"] = {"y0": y0, "y1": y1, "c": _fill(ctr, have), "hw": _fill(hw, have)}
	out["soltos"] = hanging
	return out


## Completa uma fileira com buracos: interpola entre os conhecidos e repete nas pontas.
static func _fill(values: PackedFloat32Array, have: PackedByteArray) -> PackedFloat32Array:
	var out := values.duplicate()
	var n := out.size()
	var prev := -1
	for i in n:
		if have[i] == 0:
			continue
		if prev < 0:
			for j in i:
				out[j] = values[i]
		elif i - prev > 1:
			for j in range(prev + 1, i):
				out[j] = lerpf(values[prev], values[i], float(j - prev) / (i - prev))
		prev = i
	if prev < 0:
		return PackedFloat32Array()
	for j in range(prev + 1, n):
		out[j] = values[prev]
	# Suaviza degraus de um pixel do contorno.
	var smooth := out.duplicate()
	for i in range(1, n - 1):
		smooth[i] = (out[i - 1] + out[i] * 2.0 + out[i + 1]) * 0.25
	return smooth


static func _at(arr: PackedFloat32Array, i: float) -> float:
	if arr.is_empty():
		return 0.0
	var k := clampf(i, 0.0, arr.size() - 1.0)
	var j := mini(int(k), arr.size() - 2) if arr.size() > 1 else 0
	if arr.size() == 1:
		return arr[0]
	return lerpf(arr[j], arr[j + 1], k - j)


## Onde o ponto (x, t) da peça cai na foto, em coordenadas do mapa.
static func _map_point(info: Dictionary, part: String, x: float, t: float) -> Vector2:
	var p: Dictionary = info.partes[part]
	var y := lerpf(float(p.y0), float(p.y1), t)
	var i := y - float(p.y0)
	if part == "tronco":
		var l := _at(p.l, i)
		var r := _at(p.r, i)
		return Vector2(lerpf(l, r, (x + 1.0) * 0.5), y)
	return Vector2(_at(p.c, i) + x * _at(p.hw, i), y)


## Pele dentro da peça (mapa), para decidir se ela vale.
static func _skin_cover(info: Dictionary, part: String) -> float:
	var area: PackedByteArray = info.area
	var w: int = info.w
	var h: int = info.h
	var n := 0
	var k := 0
	var t0 := 0.12 if part == "tronco" else 0.06
	var t1 := 0.96 if part == "tronco" else 0.94
	var started := not part.begins_with("perna")
	for j in 24:
		var t := lerpf(t0, t1, (j + 0.5) / 24.0)
		var row := 0
		for i in 9:
			var x := lerpf(-0.75, 0.75, (i + 0.5) / 9.0)
			var p := _map_point(info, part, x, t)
			var xi := clampi(int(p.x), 0, w - 1)
			var yi := clampi(int(p.y), 0, h - 1)
			row += int(area[yi * w + xi] == 1)
		# Perna: só conta abaixo da barra do calção (a primeira linha quase toda de pele; a mão
		# solta ao lado da coxa não conta como começo).
		if not started:
			if row < 6:
				continue
			started = true
		n += 9
		k += row
	return float(k) / maxf(1.0, n)


## Parte do tronco (entre as bordas, da clavícula ao cós) tomada por coisa que não é pele.
static func _in_front(info: Dictionary) -> float:
	var area: PackedByteArray = info.area
	var w: int = info.w
	var n := 0
	var k := 0
	for j in 30:
		var t := lerpf(0.25, 0.9, (j + 0.5) / 30.0)
		for i in 15:
			var p := _map_point(info, "tronco", lerpf(-0.85, 0.85, (i + 0.5) / 15.0), t)
			var at := clampi(int(p.y), 0, int(info.h) - 1) * w + clampi(int(p.x), 0, w - 1)
			n += 1
			if area[at] == 0 and float(info.on[at]) > 0:
				k += 1
	return float(k) / maxf(1.0, n)


## Monta o atlas. `target`: a cor da pele do jogo (a do corpo desenhado). Devolve
## {"atlas": Image RGBA AW × AH, "bits": peças que valem} ou {}.
static func build(photo: Image, info: Dictionary = {}) -> Dictionary:
	if photo == null or photo.is_empty():
		return {}
	if info.is_empty():
		info = analyze(photo)
	if info.is_empty() or (info.partes as Dictionary).is_empty():
		return {}
	var src := photo
	if src.get_format() != Image.FORMAT_RGBA8:
		src = photo.duplicate()
		src.convert(Image.FORMAT_RGBA8)
	var pw := src.get_width()
	var ph := src.get_height()
	var data := src.get_data()
	var w: int = info.w
	var h: int = info.h
	var area: PackedByteArray = info.area
	var kx := float(pw) / w
	var ky := float(ph) / h
	var bits := 0
	var report := {}
	for part: String in info.partes:
		var cover := _skin_cover(info, part)
		report[part] = snappedf(cover, 0.01)
		var need := MIN_TORSO_SKIN if part == "tronco" else (MIN_ARM_SKIN if part.begins_with("braco") else MIN_LEG_SKIN)
		# Tronco só com os braços para baixo (punho na guarda ou braço cruzado põem o antebraço
		# na frente do peito) e sem luva ou cinturão na frente.
		if part == "tronco" and (float(info.soltos[-1]) < 0.25 or float(info.soltos[1]) < 0.25 or _in_front(info) > MAX_FRONT):
			continue
		if cover >= need:
			bits |= int(BITS[part])
	info["cobertura"] = report
	if (info.partes as Dictionary).has("tronco"):
		info["frente"] = snappedf(_in_front(info), 0.001)
	if bits == 0:
		return {"atlas": null, "bits": 0}
	# Detalhe, não cor: cada pixel é guardado em relação à pele média da peça (sem a tinta). O tom e
	# a luz larga vêm do corpo desenhado embaixo (o mesmo do resto do corpo e do retrato, sem
	# emenda); da foto ficam músculo, pelo, veia e tatuagem com a cor dela.
	var ink: PackedByteArray = InkScan.ink_map(photo).get("ink", PackedByteArray())
	var lum_map := PackedFloat32Array()
	var wt := PackedFloat32Array()
	lum_map.resize(w * h)
	wt.resize(w * h)
	var n_skin := 0
	for y in h:
		for x in w:
			var i := y * w + x
			if area[i] == 0 or (not ink.is_empty() and ink[i] == 1):
				continue
			var c := _sample(data, pw, ph, (x + 0.5) * kx, (y + 0.5) * ky)
			lum_map[i] = (c.x + c.y + c.z) / 3.0
			wt[i] = 1.0
			n_skin += 1
	if n_skin < 200:
		return {"atlas": null, "bits": 0}
	# Luz em duas escalas: a larga (a luz do estúdio de um lado do corpo, a perna mais clara que o
	# tronco) sai inteira; a média (o volume do músculo) sai pela metade.
	var unit := float(info.unit)
	var blur_l := _box_blur(lum_map, w, h, maxi(2, roundi(unit * 0.35)))
	var blur_w := _box_blur(wt, w, h, maxi(2, roundi(unit * 0.35)))
	var wide_l := _box_blur(lum_map, w, h, maxi(3, roundi(unit * 0.9)))
	var wide_w := _box_blur(wt, w, h, maxi(3, roundi(unit * 0.9)))
	var img := Image.create(AW, AH, false, Image.FORMAT_RGBA8)
	var out := PackedByteArray()
	out.resize(AW * AH * 4)
	var tones := {}
	for part: String in info.partes:
		if bits & int(BITS[part]) == 0:
			continue
		var r: Rect2i = PARTS[part]
		var win: Array = WIN_TORSO if part == "tronco" else WIN_LIMB
		# Cada peça vai ao tom do jogo pela sua própria pele (sem a tinta): assim braço, perna e
		# tronco saem do mesmo tom entre si e com o que segue desenhado.
		var pm := Vector3.ZERO
		var pn := 0
		for j in range(0, r.size.y, 4):
			var t := lerpf(float(win[2]), float(win[3]), float(j) / (r.size.y - 1))
			for i in range(0, r.size.x, 3):
				var p := _map_point(info, part, lerpf(float(win[0]), float(win[1]), float(i) / (r.size.x - 1)), t)
				if p.x < 0.0 or p.y < 0.0 or p.x > w - 1.0 or p.y > h - 1.0:
					continue
				var at := int(p.y) * w + int(p.x)
				if area[at] == 0 or (not ink.is_empty() and ink[at] == 1):
					continue
				pm += _sample(data, pw, ph, p.x * kx, p.y * ky)
				pn += 1
		if pn < 30:
			bits &= ~int(BITS[part])
			continue
		pm /= pn
		var l_pm := maxf((pm.x + pm.y + pm.z) / 3.0, 0.02)
		tones[part] = snappedf(l_pm, 0.01)
		var ts := float((info.partes[part] as Dictionary).get("ts", -1.0))
		for j in r.size.y:
			var t := lerpf(float(win[2]), float(win[3]), float(j) / (r.size.y - 1))
			for i in r.size.x:
				var x := lerpf(float(win[0]), float(win[1]), float(i) / (r.size.x - 1))
				var p := _map_point(info, part, x, t)
				if p.x < 0.0 or p.y < 0.0 or p.x > w - 1.0 or p.y > h - 1.0:
					continue
				var a := _bilinear_mask(area, w, h, p.x - 0.5, p.y - 0.5)
				a = smoothstep(0.35, 0.9, a) * smoothstep(ts - 0.04, ts + 0.08, t)
				if a <= 0.004:
					continue
				var c := _sample(data, pw, ph, p.x * kx, p.y * ky)
				var at := clampi(int(p.y), 0, h - 1) * w + clampi(int(p.x), 0, w - 1)
				var flat := 1.0
				if wide_w[at] > 0.05:
					var lw := maxf(wide_l[at] / wide_w[at], 0.02)
					flat = clampf(l_pm / lw, 0.6, 1.6)
					if blur_w[at] > 0.05:
						flat *= sqrt(clampf(lw / maxf(blur_l[at] / blur_w[at], 0.02), 0.7, 1.45))
				var o := ((r.position.y + j) * AW + r.position.x + i) * 4
				var k := SHADOW
				if not ink.is_empty():
					k = lerpf(SHADOW, INK_POW, _bilinear_mask(ink, w, h, p.x - 0.5, p.y - 0.5))
				for ch in 3:
					# Sombra funda encolhe (expoente < 1 em volta da pele média); a tinta realça.
					var v := NEUTRAL * pow(maxf(c[ch] / maxf(pm[ch], 0.02), 0.0), k) * flat
					out[o + ch] = clampi(roundi(v * 255.0), 0, 255)
				out[o + 3] = clampi(roundi(a * 255.0), 0, 255)
	info["tons"] = tones
	img.set_data(AW, AH, false, Image.FORMAT_RGBA8, out)
	img.fix_alpha_edges()
	return {"atlas": img, "bits": bits, "tom": "pele média por peça %s" % str(tones)}


static func _sample(data: PackedByteArray, w: int, h: int, x: float, y: float) -> Vector3:
	x = clampf(x - 0.5, 0.0, w - 1.001)
	y = clampf(y - 0.5, 0.0, h - 1.001)
	var x0 := int(x)
	var y0 := int(y)
	var fx := x - x0
	var fy := y - y0
	var i00 := (y0 * w + x0) * 4
	var i10 := i00 + 4
	var i01 := i00 + w * 4
	var i11 := i01 + 4
	var out := Vector3.ZERO
	for ch in 3:
		var top := lerpf(data[i00 + ch], data[i10 + ch], fx)
		var bot := lerpf(data[i01 + ch], data[i11 + ch], fx)
		out[ch] = lerpf(top, bot, fy) / 255.0
	return out


static func _bilinear_mask(m: PackedByteArray, w: int, h: int, x: float, y: float) -> float:
	x = clampf(x, 0.0, w - 1.001)
	y = clampf(y, 0.0, h - 1.001)
	var x0 := int(x)
	var y0 := int(y)
	var fx := x - x0
	var fy := y - y0
	var i := y0 * w + x0
	return lerpf(lerpf(m[i], m[i + 1], fx), lerpf(m[i + w], m[i + w + 1], fx), fy)


static func _box_blur(src: PackedFloat32Array, w: int, h: int, r: int) -> PackedFloat32Array:
	var tmp := PackedFloat32Array()
	tmp.resize(w * h)
	for y in h:
		var acc := 0.0
		for x in range(-r, w + r):
			var xa := x + r
			if xa < w:
				acc += src[y * w + xa]
			var xb := x - r - 1
			if xb >= 0:
				acc -= src[y * w + xb]
			if x >= 0 and x < w:
				tmp[y * w + x] = acc
	var out := PackedFloat32Array()
	out.resize(w * h)
	for x in w:
		var acc := 0.0
		for y in range(-r, h + r):
			var ya := y + r
			if ya < h:
				acc += tmp[ya * w + x]
			var yb := y - r - 1
			if yb >= 0:
				acc -= tmp[yb * w + x]
			if y >= 0 and y < h:
				out[y * w + x] = acc
	return out
