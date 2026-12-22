class_name PhotoModel
extends RefCounted
## O rosto das fotos levado ao retrato e ao boneco (3.16). Tudo roda no aparelho, sem rede:
## o FaceFinder acha o rosto, o FacePoints marca 60 pontos e leva o rosto "de frente", e daí
## saem 22 proporções (largura, mandíbula, olhos, nariz, boca, sobrancelhas...). Depois o jogo
## procura os traços an_* que fazem o retrato DESENHADO ter as mesmas proporções.
##
## A calibração (data/modelagem/calibracao.json, tools/modelagem/calibrar.py) mediu 1.800
## retratos do próprio jogo com os mesmos pontos: cada proporção ≈ W · traços do FaceGen.
## A foto real entra pela escala: quanto o atleta foge da média de rostos reais (LFW), em
## desvios, vira o mesmo tanto de desvios na população de retratos do jogo.
##
## O resultado fica só no aparelho (`user://modelos_foto.json`) e entra no estudo do retrato
## (RealPhotos.profile). Edições do jogador continuam valendo por cima.

const DATA := "res://data/modelagem/calibracao.json"
const STORE := "user://modelos_foto.json"
const VERSION := 1
## Eixos que o solver ajusta (os mesmos do sorteio da calibração).
const SOLVE := ["width", "length", "jaw", "chin", "cheek", "eyes", "spacing", "lid", "nose", "bridge", "tip",
	"mouth", "lips", "brow", "brow_gap", "slant"]
const STEP := 0.12
## Puxa para o retrato de partida quando a foto não decide um eixo.
const PRIOR := 0.6
const MIN_QUALITY := 0.18
const MAX_PHOTOS := 8
## Ganho mínimo (no custo do ajuste) para trocar uma parte do desenho.
const PART_MARGIN := 1.0
const PART_MARGIN_STUDY := 3.0

static var _cal := {}
static var _keys := PackedStringArray()
static var _mu := PackedFloat64Array()
static var _sd := PackedFloat64Array()
static var _w: Array[PackedFloat64Array] = []
static var _b := PackedFloat64Array()
static var _store := {}
static var _store_loaded := false
## Ajuste fino (3.23): fatores sobre traços do FaceGen ("fxf" no visual) e quanto cada um
## mexe nas 22 proporções, medido renderizando (tools/modelagem/jacobiano_fx.py).
static var _fx_keys := PackedStringArray()
static var _fx_j: Array[PackedFloat64Array] = []
static var _fx_lim := Vector2(0.86, 1.16)
## Quanto o ajuste fino pode fugir de 1 sem a foto insistir (desvio do prior).
const FX_SPREAD := 0.08


static func ready() -> bool:
	if _cal.is_empty() and FileAccess.file_exists(DATA):
		var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA))
		if raw is Dictionary and raw.has("jogo") and raw.has("real"):
			_cal = raw
			_keys = PackedStringArray(raw.feat_keys)
			_mu = PackedFloat64Array(raw.feat_mean)
			_sd = PackedFloat64Array(raw.feat_std)
			_b = PackedFloat64Array(raw.jogo.b)
			_w.clear()
			for row: Array in raw.jogo.W:
				_w.append(PackedFloat64Array(row))
			_fx_keys = PackedStringArray()
			_fx_j.clear()
			if raw.has("fx"):
				_fx_keys = PackedStringArray(raw.fx["keys"])
				for row: Array in raw.fx.J:
					_fx_j.append(PackedFloat64Array(row))
				var lim: Array = raw.fx.get("lim", [0.86, 1.16])
				_fx_lim = Vector2(float(lim[0]), float(lim[1]))
	return not _cal.is_empty() and FaceFinder.ready() and FacePoints.ready()


static func ratio_names() -> Array:
	return _cal.get("ratios", []) if ready() else []


# --- Uma foto ------------------------------------------------------------------------------

## Mede o rosto principal de uma foto. Vazio quando não acha um rosto utilizável.
static func measure(img: Image) -> Dictionary:
	if img == null or img.is_empty() or not ready():
		return {}
	var faces := FaceFinder.find(img, 0.1)
	if faces.is_empty():
		return {}
	var face: Dictionary = faces[0]
	var rect: Rect2 = face.rect
	var pts := FacePoints.fit(img, rect)
	if pts.size() != FacePoints.COUNT:
		return {}
	var turn := FacePoints.turn(pts)
	var roll := absf(rad_to_deg((pts[FacePoints.I[473]] - pts[FacePoints.I[468]]).angle()))
	var values := FacePoints.ratios(FacePoints.frontal(pts))
	# Rosto pequeno, virado ou inclinado mede pior. De perfil, nada.
	var quality := clampf(1.0 - absf(turn) / 0.55, 0.0, 1.0)
	quality *= clampf((rect.size.x - 36.0) / 110.0, 0.15, 1.0)
	quality *= clampf(float(face.neighbors) / 10.0, 0.35, 1.0)
	quality *= clampf(1.0 - (roll - 12.0) / 25.0, 0.2, 1.0)
	var out := {"rect": rect, "points": pts, "turn": turn, "ratios": values, "quality": quality}
	out.merge(colors(img, pts))
	# 3.23: cabelo, barba e pele pela grade da foto (PhotoLayers).
	if absf(turn) < 0.45:
		var layers := PhotoLayers.analyze(img, pts)
		if not layers.is_empty():
			out["camadas"] = layers
	return out


static func _patch(img: Image, at: Vector2, radius: float, into: Array) -> void:
	var r := maxi(1, roundi(radius))
	var step := maxi(1, r / 3)
	for y in range(-r, r + 1, step):
		for x in range(-r, r + 1, step):
			var p := Vector2i(at) + Vector2i(x, y)
			if p.x >= 0 and p.y >= 0 and p.x < img.get_width() and p.y < img.get_height():
				into.append(img.get_pixelv(p))


static func _median_color(pixels: Array) -> Color:
	if pixels.is_empty():
		return Color.TRANSPARENT
	var sorted := pixels.duplicate()
	sorted.sort_custom(func(a: Color, b: Color) -> bool: return a.get_luminance() < b.get_luminance())
	# Meio da distribuição: tira brilho de suor e sombra de canto.
	var lo := sorted.size() / 4
	var hi := maxi(lo + 1, sorted.size() * 3 / 4)
	var sum := Color(0, 0, 0, 0)
	for i in range(lo, hi):
		sum += sorted[i]
	return sum / float(hi - lo)


## Pele (maçãs e testa), cabelo (acima da testa), barba (queixo e lados da boca) e olhos.
static func colors(img: Image, pts: PackedVector2Array) -> Dictionary:
	var at := func(i: int) -> Vector2: return pts[FacePoints.I[i]]
	var fw: float = (at.call(454) - at.call(234)).length()
	if fw < 12.0:
		return {}
	var axis: Vector2 = (at.call(473) - at.call(468)).normalized()
	var up := Vector2(axis.y, -axis.x)
	if up.y > 0:
		up = -up
	var skin := []
	for side: Array in [[33, 61], [263, 291]]:
		_patch(img, (at.call(side[0]) as Vector2).lerp(at.call(side[1]), 0.5), fw * 0.035, skin)
	_patch(img, (at.call(10) as Vector2).lerp((at.call(105) + at.call(334)) * 0.5, 0.45), fw * 0.03, skin)
	var hair := []
	for k: float in [-0.18, 0.0, 0.18]:
		_patch(img, at.call(10) + up * fw * 0.1 + axis * fw * k, fw * 0.03, hair)
	var chin := []
	_patch(img, (at.call(17) as Vector2).lerp(at.call(152), 0.55), fw * 0.035, chin)
	var jaw := []
	for side: Array in [[61, 172], [291, 397]]:
		_patch(img, (at.call(side[0]) as Vector2).lerp(at.call(side[1]), 0.5), fw * 0.03, jaw)
	var lip := []
	_patch(img, (at.call(0) as Vector2).lerp(at.call(2), 0.5), fw * 0.02, lip)
	var iris := []
	for i: int in [468, 473]:
		var eye_w: float = fw * 0.06
		for d: Vector2 in [Vector2(-0.45, 0.1), Vector2(0.45, 0.1), Vector2(0.0, 0.45)]:
			_patch(img, at.call(i) + (axis * d.x + Vector2(-up.x, -up.y) * d.y) * eye_w, 0.0, iris)
	var out := {"skin": _median_color(skin), "hair_tone": _median_color(hair), "chin_tone": _median_color(chin),
		"jaw_tone": _median_color(jaw), "lip_tone": _median_color(lip), "iris": _median_color(iris)}
	return out


# --- Várias fotos ----------------------------------------------------------------------------

## Consenso das fotos boas: mediana ponderada por proporção, com espalhamento para o peso.
## Corte e barba mudam com o tempo: foto de arquivo, do Sherdog ou da Wiki costuma ser antiga
## (3.27: Khamzat ganhava cabelo de uma foto velha). O retrato oficial manda.
const OLD_SOURCES := ["sherdog", "wiki"]


static func _current(m: Dictionary) -> float:
	var item: Dictionary = m.get("item", {})
	if String(item.get("kind", "")) == "archive" or String(item.get("source", "")) in OLD_SOURCES:
		return 0.3
	return 1.0


## `lead`: a foto que dá a pele do rosto escaneado (3.27). O corte e a barba saem só dela, para o
## cabelo desenhado não brigar com a cabeça da foto (careca na foto, cabelo no jogo).
static func combine(measures: Array, lead: Dictionary = {}) -> Dictionary:
	var good: Array = []
	for m: Dictionary in measures:
		if not m.is_empty() and float(m.quality) >= MIN_QUALITY:
			good.append(m)
	good.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.quality) > float(b.quality))
	good = good.slice(0, MAX_PHOTOS)
	if good.is_empty() or not ready():
		return {}
	var out := {"count": good.size(), "ratios": {}, "spread": {}}
	var mass := 0.0
	for m: Dictionary in good:
		mass += float(m.quality)
	out["mass"] = mass
	for name: String in _cal.ratios:
		var values := []
		var weights := []
		for m: Dictionary in good:
			values.append(float(m.ratios[name]))
			weights.append(float(m.quality))
		out.ratios[name] = _consensus(values, weights)
		var dev := 0.0
		for v: float in values:
			dev += absf(v - float(out.ratios[name]))
		out.spread[name] = dev / values.size()
	for key: String in ["skin", "hair_tone", "chin_tone", "jaw_tone", "lip_tone", "iris"]:
		var ch := [[], [], []]
		var wt := []
		for m: Dictionary in good:
			var c: Color = m.get(key, Color.TRANSPARENT)
			if c.a < 0.5:
				continue
			for i in 3:
				ch[i].append(c[i])
			wt.append(float(m.quality))
		if not wt.is_empty():
			out[key] = Color(_consensus(ch[0], wt), _consensus(ch[1], wt), _consensus(ch[2], wt))
	var layers: Array = []
	var lw: Array = []
	for m: Dictionary in good:
		if m.has("camadas"):
			layers.append(m.camadas)
			lw.append(float(m.quality) * _current(m))
	# A foto da pele manda sozinha no corte e na barba: a média com um retrato de outra época
	# (Khamzat careca na ESPN e de cabelo no UFC.com) desenhava cabelo sobre a cabeça raspada.
	if lead.has("camadas"):
		out["camadas"] = PhotoLayers.combine([lead.camadas], [1.0])
	elif not layers.is_empty():
		out["camadas"] = PhotoLayers.combine(layers, lw)
	return out


## Média com peso, que tira o efeito de valores isolados com três ou mais fotos
## (o mesmo critério do editor de referência).
static func _consensus(values: Array, weights: Array) -> float:
	var sorted := values.duplicate()
	sorted.sort()
	var n := sorted.size()
	var center := 0.5 * (float(sorted[(n - 1) / 2]) + float(sorted[n / 2]))
	var deviations := []
	for value: float in values:
		deviations.append(absf(value - center))
	var dev_sorted := deviations.duplicate()
	dev_sorted.sort()
	var fence := maxf(0.0001, 3.0 * 0.5 * (float(dev_sorted[(n - 1) / 2]) + float(dev_sorted[n / 2])))
	var total := 0.0
	var mass := 0.0
	for i in n:
		var wt := float(weights[i])
		if n >= 3:
			wt /= 1.0 + pow(float(deviations[i]) / fence, 3)
		total += wt * float(values[i])
		mass += wt
	return total / mass if mass > 0.0 else center


# --- Do rosto medido aos traços ----------------------------------------------------------------

static func _predict(feat: Dictionary) -> PackedFloat64Array:
	var z := PackedFloat64Array()
	z.resize(_keys.size())
	for i in _keys.size():
		z[i] = (float(feat.get(_keys[i], _mu[i])) - _mu[i]) / _sd[i]
	var out := PackedFloat64Array()
	out.resize(_w.size())
	for j in _w.size():
		var row := _w[j]
		var v := _b[j]
		for i in z.size():
			v += row[i] * z[i]
		out[j] = v
	return out


## Proporções que o retrato desenhado teria com este visual.
static func predict(seed_value: int, eth: int, age: int, look: Dictionary) -> Dictionary:
	if not ready():
		return {}
	var p := _predict(FaceGen.features(seed_value, eth, age, look))
	var out := {}
	for j in p.size():
		out[_cal.ratios[j]] = p[j]
	return out


## Alvo no espaço do retrato: a mesma distância da média, em desvios, que a foto tem dos
## rostos reais. O desvio de cada alvo junta o erro da medida e o do próprio desenho.
static func targets(combined: Dictionary) -> Dictionary:
	if combined.is_empty() or not ready():
		return {}
	var real: Dictionary = _cal.real
	var game: Dictionary = _cal.jogo
	var n_eff := clampf(float(combined.get("mass", 1.0)) * 1.4, 0.6, 6.0)
	var out := {}
	for j in _cal.ratios.size():
		var name: String = _cal.ratios[j]
		var rel := float(real.rel[j])
		var sd_real := maxf(0.0001, float(real.std[j]))
		var sd_game := maxf(0.0001, float(game.spread[j]))
		var z := clampf((float(combined.ratios[name]) - float(real.mean[j])) / sd_real, -2.6, 2.6)
		# Medida pouco confiável encolhe para a média (z · confiança). 3.23: menos encolhimento,
		# para o rosto não ficar "médio" demais; o que distingue a pessoa é o que foge da média.
		var gain := clampf(rel * 1.3, 0.75, 1.1)
		var value := float(game.mean[j]) + z * gain * sd_game
		var noise_meas := sd_game * sqrt(maxf(0.04, 1.0 - rel * rel)) / sqrt(n_eff)
		var spread := float(combined.spread.get(name, 0.0)) / sd_real * sd_game
		var sigma := sqrt(pow(float(game.noise[j]), 2) + pow(noise_meas, 2) + pow(spread * 0.5, 2))
		out[name] = Vector2(value, sigma)
	return out


static func _look_with(look: Dictionary, a: PackedFloat64Array) -> Dictionary:
	var trial := look.duplicate()
	for i in SOLVE.size():
		trial["an_" + SOLVE[i]] = a[i]
	return trial


static func _residual(seed_value: int, eth: int, age: int, look: Dictionary, a: PackedFloat64Array, goal: Array) -> PackedFloat64Array:
	var p := _predict(FaceGen.features(seed_value, eth, age, _look_with(look, a)))
	var r := PackedFloat64Array()
	for g: Array in goal:
		r.append((p[g[0]] - g[1]) / g[2])
	return r


static func _cost(r: PackedFloat64Array, a: PackedFloat64Array, a0: PackedFloat64Array) -> float:
	var c := 0.0
	for v in r:
		c += v * v
	for i in a.size():
		c += PRIOR * pow(a[i] - a0[i], 2)
	return c


## Eixos an_*, partes do desenho e, por fim, o ajuste fino "fxf" (3.23) no que ainda faltar.
static func solve(seed_value: int, eth: int, age: int, look: Dictionary, goal_by_name: Dictionary, parts: Dictionary = {}) -> Dictionary:
	var result := _solve_shape(seed_value, eth, age, look, goal_by_name, parts)
	if result.is_empty() or _fx_keys.is_empty():
		return result
	var trial := look.duplicate()
	trial.merge(result.axes, true)
	var fine := solve_fine(seed_value, eth, age, trial, goal_by_name)
	if not fine.is_empty():
		result.axes["fxf"] = fine.fxf
		result["cost"] = fine.cost
	return result


## Fatores "fxf" que levam as proporções previstas até o alvo, com um prior em 1.
## Linear (o efeito de cada fator foi medido em retratos); dois passes para respeitar os limites.
static func solve_fine(seed_value: int, eth: int, age: int, look: Dictionary, goal_by_name: Dictionary, measured: Dictionary = {}) -> Dictionary:
	if _fx_keys.is_empty():
		return {}
	var goal := _goal(goal_by_name)
	# Sem medida de um retrato já desenhado, parte do previsto sem ajuste fino (o W não conhece o fxf).
	var bare := look.duplicate()
	bare.erase("fxf")
	var p := _predict(FaceGen.features(seed_value, eth, age, bare)) if measured.is_empty() else PackedFloat64Array()
	var r := PackedFloat64Array()
	for g: Array in goal:
		var now := float(measured[_cal.ratios[int(g[0])]]) if not measured.is_empty() else p[int(g[0])]
		r.append((float(g[1]) - now) / float(g[2]))
	var before: Dictionary = look.get("fxf", {}) if not measured.is_empty() else {}
	var n := _fx_keys.size()
	var free: Array[bool] = []
	free.resize(n)
	free.fill(true)
	var m := PackedFloat64Array()
	m.resize(n)
	for k in n:
		m[k] = float(before.get(_fx_keys[k], 1.0))
	var start := m.duplicate()
	for pass_i in 3:
		var mat: Array[PackedFloat64Array] = []
		var rhs := PackedFloat64Array()
		for i in n:
			var row := PackedFloat64Array()
			row.resize(n)
			var g := 0.0
			for j in n:
				var s := 0.0
				for q in goal.size():
					var gi := int(goal[q][0])
					var sg := float(goal[q][2])
					s += _fx_j[gi][i] * _fx_j[gi][j] / (sg * sg)
				row[j] = s if free[i] and free[j] else 0.0
			row[i] += 1.0 / (FX_SPREAD * FX_SPREAD)
			for q in goal.size():
				var gi := int(goal[q][0])
				g += _fx_j[gi][i] * r[q] / float(goal[q][2])
			mat.append(row)
			# Prior em 1: o fator já guardado (start) conta como passo dado.
			rhs.append((g - (start[i] - 1.0) / (FX_SPREAD * FX_SPREAD)) if free[i] else 0.0)
		var d := _linear(mat, rhs)
		if d.is_empty():
			return {}
		var clipped := false
		for i in n:
			if not free[i]:
				continue
			var v := start[i] + d[i]
			if v < _fx_lim.x or v > _fx_lim.y:
				m[i] = clampf(v, _fx_lim.x, _fx_lim.y)
				free[i] = false
				clipped = true
			else:
				m[i] = v
		if not clipped:
			break
		# O que bateu no limite fica fixo; o resto recalcula com o que sobrou do erro.
		for q in goal.size():
			var gi := int(goal[q][0])
			for i in n:
				if not free[i]:
					r[q] -= _fx_j[gi][i] * (m[i] - start[i]) / float(goal[q][2])
		for i in n:
			if not free[i]:
				start[i] = m[i]
	var cost := 0.0
	for q in goal.size():
		var gi := int(goal[q][0])
		var e := r[q]
		for i in n:
			if free[i]:
				e -= _fx_j[gi][i] * (m[i] - start[i]) / float(goal[q][2])
		cost += e * e
	var out := {}
	for i in n:
		if absf(m[i] - 1.0) >= 0.01:
			out[_fx_keys[i]] = snappedf(m[i], 0.001)
	return {"fxf": out, "cost": cost}


## Gauss-Newton com amortecimento. Devolve os an_* (só os que a foto moveu de verdade).
static func _solve_shape(seed_value: int, eth: int, age: int, look: Dictionary, goal_by_name: Dictionary, parts: Dictionary = {}) -> Dictionary:
	if not ready() or goal_by_name.is_empty():
		return {}
	var result := _solve_axes(seed_value, eth, age, look, goal_by_name)
	if parts.is_empty() or result.is_empty():
		return result
	# Partes do desenho (formato do rosto, olhos, nariz, boca, sobrancelha, queixo): a opção
	# que mais aproxima as proporções, com os eixos já achados. Só troca com ganho claro.
	var goal := _goal(goal_by_name)
	var trial := look.duplicate()
	trial.merge(result.axes, true)
	var a := _axes_of(seed_value, trial)
	var chosen := {}
	for part: String in parts:
		var margin := float(parts[part])
		var base := _cost(_residual(seed_value, eth, age, trial, a, goal), a, a)
		var best := -1
		var best_cost := base - margin
		for option in RosterLook.OPTIONS[part].size():
			if option == int(trial.get(part, -1)):
				continue
			var t := trial.duplicate()
			t[part] = option
			var c := _cost(_residual(seed_value, eth, age, t, a, goal), a, a)
			if c < best_cost:
				best_cost = c
				best = option
		if best >= 0:
			trial[part] = best
			chosen[part] = best
	if chosen.is_empty():
		return result
	var look2 := look.duplicate()
	look2.merge(chosen, true)
	var again := _solve_axes(seed_value, eth, age, look2, goal_by_name)
	if again.is_empty():
		return result
	again.axes.merge(chosen, true)
	again["start"] = result.start
	return again


static func _goal(goal_by_name: Dictionary) -> Array:
	var goal: Array = []
	for j in _cal.ratios.size():
		var name: String = _cal.ratios[j]
		if goal_by_name.has(name):
			var t: Vector2 = goal_by_name[name]
			goal.append([j, t.x, maxf(0.0005, t.y)])
	return goal


static func _axes_of(seed_value: int, look: Dictionary) -> PackedFloat64Array:
	var base := VisualIdentity.resolve(seed_value, look)
	var a := PackedFloat64Array()
	for axis: String in SOLVE:
		a.append(clampf(float(base.get(axis, 0.0)), -1.0, 1.0))
	return a


static func _solve_axes(seed_value: int, eth: int, age: int, look: Dictionary, goal_by_name: Dictionary) -> Dictionary:
	var goal := _goal(goal_by_name)
	var a := _axes_of(seed_value, look)
	var a0 := a.duplicate()
	var r := _residual(seed_value, eth, age, look, a, goal)
	var cost := _cost(r, a, a0)
	var start_cost := cost
	var damping := 0.5
	var n := SOLVE.size()
	for it in 8:
		# Jacobiano numérico (um passo para dentro do intervalo).
		var cols: Array[PackedFloat64Array] = []
		for i in n:
			var h := STEP if a[i] + STEP <= 1.0 else -STEP
			var b := a.duplicate()
			b[i] += h
			var r2 := _residual(seed_value, eth, age, look, b, goal)
			var col := PackedFloat64Array()
			col.resize(r.size())
			for k in r.size():
				col[k] = (r2[k] - r[k]) / h
			cols.append(col)
		var accepted := false
		for tries in 4:
			var m: Array[PackedFloat64Array] = []
			var rhs := PackedFloat64Array()
			for i in n:
				var row := PackedFloat64Array()
				row.resize(n)
				for j in n:
					var s := 0.0
					for k in r.size():
						s += cols[i][k] * cols[j][k]
					row[j] = s
				row[i] += PRIOR + damping
				m.append(row)
				var g := PRIOR * (a[i] - a0[i])
				for k in r.size():
					g += cols[i][k] * r[k]
				rhs.append(-g)
			var delta := _linear(m, rhs)
			if delta.is_empty():
				break
			var b := a.duplicate()
			for i in n:
				b[i] = clampf(b[i] + delta[i], -1.0, 1.0)
			var rb := _residual(seed_value, eth, age, look, b, goal)
			var cb := _cost(rb, b, a0)
			if cb < cost:
				a = b
				r = rb
				var gain := cost - cb
				cost = cb
				damping = maxf(0.05, damping * 0.4)
				accepted = gain > 0.002 * cost
				break
			damping *= 4.0
		if not accepted:
			break
	var out := {}
	for i in n:
		if absf(a[i] - a0[i]) >= 0.03:
			out["an_" + SOLVE[i]] = snappedf(a[i], 0.01)
	return {"axes": out, "cost": cost, "start": start_cost, "count": goal.size()}


static func _linear(m: Array[PackedFloat64Array], v: PackedFloat64Array) -> PackedFloat64Array:
	var n := v.size()
	var a: Array[PackedFloat64Array] = []
	for i in n:
		var row := m[i].duplicate()
		row.append(v[i])
		a.append(row)
	for c in n:
		var p := c
		for r in range(c + 1, n):
			if absf(a[r][c]) > absf(a[p][c]):
				p = r
		if absf(a[p][c]) < 1e-12:
			return PackedFloat64Array()
		if p != c:
			var t := a[p]
			a[p] = a[c]
			a[c] = t
		for r in range(c + 1, n):
			var f := a[r][c] / a[c][c]
			if f == 0.0:
				continue
			for k in range(c, n + 1):
				a[r][k] -= f * a[c][k]
	var x := PackedFloat64Array()
	x.resize(n)
	for i in range(n - 1, -1, -1):
		var s := a[i][n]
		for k in range(i + 1, n):
			s -= a[i][k] * x[k]
		x[i] = s / a[i][i]
	return x


# --- Cores e pelos -------------------------------------------------------------------------------

## Índice contínuo de pele mais próximo da cor medida (a luz da foto pesa, então a medida
## só puxa até dois tons de distância da ficha).
static func skin_index(tone: Color, current: float) -> float:
	var best := current
	var dist := INF
	var v := FaceGen.SKIN_MIN
	while v <= FaceGen.SKIN_MAX + 0.001:
		var c := FaceGen.skin_at(v)
		# A luminância pesa mais: o matiz da foto depende do balanço de branco.
		var d := pow(c.get_luminance() - tone.get_luminance(), 2) * 3.0 + Vector3(c.r - tone.r, c.g - tone.g, c.b - tone.b).length_squared()
		if d < dist:
			dist = d
			best = v
		v += 0.1
	return clampf(best, current - 2.0, current + 2.0)


static func _nearest(tone: Color, palette: Array, allowed: Array = []) -> int:
	var best := 0
	var dist := INF
	for i in palette.size():
		if not allowed.is_empty() and i not in allowed:
			continue
		var c: Color = palette[i]
		var d := Vector3(c.r - tone.r, c.g - tone.g, c.b - tone.b).length_squared()
		if d < dist:
			dist = d
			best = i
	return best


static func _apart(a: Color, b: Color) -> float:
	return Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length()


## Cor do cabelo, barba e olhos. Só o que a foto mostra com clareza; o resto fica do estudo.
## `look`: o visual de partida (ficha + estudo). O que ele já define fica como está.
static func styling(combined: Dictionary, female: bool, study: Dictionary, current: Dictionary) -> Dictionary:
	var out := {}
	var skin: Color = combined.get("skin", Color.TRANSPARENT)
	if skin.a < 0.5:
		return out
	if not study.has("sk"):
		out["sk"] = snappedf(skin_index(skin, float(current.get("skin_i", 4.0))), 0.1)
	var hair: Color = combined.get("hair_tone", Color.TRANSPARENT)
	var has_hair := hair.a > 0.5 and _apart(hair, skin) > 0.12 and hair.get_luminance() < skin.get_luminance() * 1.05
	if has_hair and not study.has("hc"):
		out["hc"] = _nearest(hair, FaceGen.HAIR_COLORS, [0, 1, 2, 3, 4, 5, 6, 9, 10, 11, 14, 15, 16, 17])
	if not female and not study.has("bd"):
		var light := maxf(0.04, skin.get_luminance())
		var chin: Color = combined.get("chin_tone", skin)
		var jaw: Color = combined.get("jaw_tone", skin)
		var lip: Color = combined.get("lip_tone", skin)
		var dark_chin := chin.get_luminance() / light
		var dark_jaw := jaw.get_luminance() / light
		var dark_lip := lip.get_luminance() / light
		var beard := FaceGen.B_NONE
		if dark_chin < 0.62 and dark_jaw < 0.7:
			beard = FaceGen.B_FULL if dark_jaw < 0.55 else FaceGen.B_SHORT
		elif dark_chin < 0.66 and dark_lip < 0.75:
			beard = FaceGen.B_GOATEE if dark_jaw > 0.8 else FaceGen.B_VANDYKE
		elif dark_chin < 0.8 and dark_jaw < 0.86:
			beard = FaceGen.B_STUBBLE
		out["bd"] = beard
	var iris: Color = combined.get("iris", Color.TRANSPARENT)
	if iris.a > 0.5 and not study.has("ey") and iris.get_luminance() > 0.22:
		# Olho claro de verdade: azul ou verde bem visíveis. Escuro fica como está.
		if iris.b > iris.r * 1.08 or iris.g > iris.r * 1.12:
			out["ey"] = _nearest(iris, FaceGen.EYE_COLORS, [3, 4, 5, 9, 10, 11])
	return out


# --- Juntando tudo -------------------------------------------------------------------------------

## Do conjunto de fotos ao modelo do atleta: só as chaves que mudam (an_*, sk, hc, bd, ey).
static func model_for(f: Fighter, measures: Array, w: GameWorld = null, lead: Dictionary = {}) -> Dictionary:
	if f == null or not ready():
		return {}
	var combined := combine(measures, lead)
	if combined.is_empty():
		return {}
	var key := RealPhotos.slug(f.first, f.last)
	var look := base_look(f, w)
	var age := w.age_of(f) if w != null else 28
	var goal := targets(combined)
	# Parte só sorteada pelo estudo pode trocar com pouco ganho; a escolhida à mão, só o
	# formato do rosto e com ganho grande.
	var parts := {}
	var loose := RealPhotos.provisional(key)
	for part: String in PARTS:
		if part in loose or not look.has(part):
			parts[part] = PART_MARGIN
		elif part == "fs":
			parts[part] = PART_MARGIN_STUDY
	var result := solve(f.face_seed, f.eth, age, look, goal, parts)
	if result.is_empty():
		return {}
	var out: Dictionary = result.axes
	var feat := FaceGen.features(f.face_seed, f.eth, age, look)
	var old_style := styling(combined, f.is_female(), look, feat)
	if combined.has("camadas"):
		# 3.23: cabelo, barba, cor do cabelo e pele pelas camadas da foto. O olho segue o de antes.
		var hair := hair_from(combined.camadas, f.is_female(), look)
		if hair.keys.has("sk"):
			# A luz da foto engana o tom: fica dentro da faixa da origem do atleta, com folga.
			var rg: Array = FaceGen.ETH_SKIN_RANGE[clampi(f.eth, 0, FaceGen.ETH_SKIN_RANGE.size() - 1)]
			hair.keys["sk"] = snappedf(clampf(float(hair.keys.sk), float(rg[0]) - 0.8, float(rg[1]) + 0.8), 0.1)
		out.merge(hair.keys, true)
		if old_style.has("ey"):
			out["ey"] = old_style.ey
		result["cabelo"] = hair
	else:
		out.merge(old_style, true)
	out["fotos"] = int(combined.count)
	out["v"] = VERSION
	return {"model": out, "fit": result, "combined": combined}


## Corte e barba: PhotoLayers.pick só troca quando o nível muda. Cor e pele, com folga:
## nos atletas com tom conferido à mão, a pele lida nas fotos erra 2,3 tons (mediana).
const SKIN_SWITCH := 3.0
const SKIN_LIGHT_SPREAD := 8.0
const HAIR_COLOR_SWITCH := 20.0
const HAIR_LIGHT_SPREAD := 15.0


static func hair_from(layers: Dictionary, female: bool, look: Dictionary) -> Dictionary:
	var pick := PhotoLayers.pick(layers, female, look)
	var keys := {}
	if pick.has("hs"):
		keys["hs"] = int(pick.hs)
	if pick.has("bd"):
		keys["bd"] = int(pick.bd)
	# Cor do cabelo e pele dependem da luz de cada foto. Só trocar quando as fotos
	# concordam entre si e a diferença para o que o jogo já tem é grande.
	if pick.has("hc") and float(layers.get("cor_cabelo_spread", 0.0)) < HAIR_LIGHT_SPREAD:
		var far := PhotoLayers.hair_color_distance(layers, int(look.get("hc", -1))) if look.has("hc") else INF
		if far - float(pick.d_hc) > HAIR_COLOR_SWITCH:
			keys["hc"] = int(pick.hc)
	if pick.has("sk"):
		var agree := int(layers.get("fotos", 1)) >= 2 and float(layers.get("pele_spread", 99.0)) < SKIN_LIGHT_SPREAD
		if not look.has("sk") or (agree and absf(float(look.sk) - float(pick.sk)) > SKIN_SWITCH):
			keys["sk"] = float(pick.sk)
	return {"keys": keys, "pick": pick}


## O retrato sem o modelo guardado: medir de novo parte do estudo e não acumula.
static func base_look(f: Fighter, w: GameWorld = null) -> Dictionary:
	if RealPhotos.hand_made(f):
		return f.look.duplicate()
	var key := RealPhotos.slug(f.first, f.last)
	var look := RealPhotos.portrait_look(f, w).duplicate()
	var study := RealPhotos.study(key)
	for k: String in applicable_keys(stored(key)):
		if study.has(k):
			look[k] = study[k]
		else:
			look.erase(k)
	return look


## No visual feito à mão o escaneamento só traz a pele, o cabelo da foto (3.28), o corpo da foto
## (3.29), o formato e as tatuagens que faltam: corte, barba, cores e proporções conferidos à mão
## ficam (3.27).
const HAND_MADE_KEYS := ["scan", "scanh", "scanb", "geo", "ink", "fotos", "v"]


static func for_fighter(f: Fighter, model: Dictionary) -> Dictionary:
	if not RealPhotos.hand_made(f):
		return model
	var out := {}
	for k: String in HAND_MADE_KEYS:
		if model.has(k):
			out[k] = model[k]
	return out


## O retrato como ficaria com este modelo (prévia antes de aplicar).
static func look_with(f: Fighter, w: GameWorld, model: Dictionary) -> Dictionary:
	var look := base_look(f, w)
	look.merge(applicable_keys(model), true)
	return look


# --- Guardado no aparelho ------------------------------------------------------------------------

static func _load_store() -> void:
	if _store_loaded:
		return
	_store_loaded = true
	if FileAccess.file_exists(STORE):
		var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(STORE))
		if raw is Dictionary:
			_store = raw


static func stored(key: String) -> Dictionary:
	_load_store()
	var entry: Variant = _store.get(key, {})
	return entry if entry is Dictionary else {}


static func store(key: String, model: Dictionary) -> void:
	_load_store()
	if model.is_empty():
		_store.erase(key)
	else:
		var entry := model.duplicate()
		entry["quando"] = int(Time.get_unix_time_from_system())
		_store[key] = entry
	var file := FileAccess.open(STORE, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(_store))
		file.close()
	RealPhotos.forget_profile(key)


static func count() -> int:
	_load_store()
	return _store.size()


## Medidas por foto e modelo, prontos para a tela. Baixa as fotos pelo mesmo transporte da galeria.
## As partes do rosto que a medição escolhe junto com os eixos (3.64). Sem elas os eixos ficavam
## ajustados para um desenho que não era o mostrado e o erro das proporções quase dobrava.
const PARTS := ["fs", "cn", "ns", "es", "mt", "bw"]


static func applicable_keys(entry: Dictionary) -> Dictionary:
	var out := {}
	for k: String in entry:
		if k.begins_with("an_") or k in PARTS or k in ["sk", "hc", "bd", "ey", "ink", "hs", "fxf", "gr", "scan", "scanh", "scanb", "geo"]:
			out[k] = int(entry[k]) if k in PARTS else entry[k]
	return out


## Média e espalhamento das guias do editor quando elas vêm dos pontos (rostos reais).
static func guides() -> Dictionary:
	return _cal.get("guias", {}) if ready() else {}
