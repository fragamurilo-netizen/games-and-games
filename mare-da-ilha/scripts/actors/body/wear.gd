extends RefCounted
## Roupas: peças separadas por cima do corpo nu. O corpo é montado sem roupa (`Cage.surface` com
## folga zero); cada peça de cima ou de baixo é uma casca própria tirada da "superfície vestida"
## (a mesma gaiola com a folga e o caimento da peça), cortada na gola, na cava, na manga e na
## barra por pixel (distância com sinal em CUSTOM0.a). O que fica inteiro embaixo de uma peça não
## é desenhado. As peças justas (roupa de baixo, banho) são pintadas coladas na pele.
## O catálogo mora em `data/clothes.json`.

const Cage = preload("res://scripts/actors/body/body_cage.gd")
const MO = preload("res://scripts/actors/body/mesh_out.gd")
const Bn = preload("res://scripts/actors/body/bones.gd")

const M_SKIN := 0
const M_KNIT := 1
const M_DENIM := 2
const M_LEATHER := 3
const M_METAL := 6
const M_CLOTH := 7
const M_RUBBER := 11
const M_FLEECE := 13
const M_LYCRA := 14

const CUT := 512          # UV.y: a peça é cortada por CUSTOM0.a
const FINISH := 2048      # CUSTOM1.gba: acabamento, x e direção frontal
const MARGIN := 0.014     # quanto da casca passa da borda (o corte por pixel acontece aí)
const HIDE := 0.022       # o que está mais fundo que isso embaixo de uma peça some

const FABRIC := {"malha": M_KNIT, "jeans": M_DENIM, "couro": M_LEATHER, "tecido": M_CLOTH, "moletom": M_FLEECE,
	"elastano": M_LYCRA, "borracha": M_RUBBER}
const PATTERN := {"liso": 0, "listras": 1, "listras_finas": 2, "risca": 3, "xadrez": 4, "poa": 5, "floral": 6, "faixa_peito": 7}


static func piece(id: String) -> Dictionary:
	return (DB.clothes.get("pecas", {}) as Dictionary).get(id, {})


static func tight(id: String) -> Dictionary:
	return (DB.clothes.get("justas", {}) as Dictionary).get(id, {})


static func shoe(id: String) -> Dictionary:
	return (DB.clothes.get("calcados", {}) as Dictionary).get(id, {})


static func fabric(spec: Dictionary) -> int:
	return int(FABRIC.get(str(spec.get("tecido", "tecido")), M_CLOTH))


## Folgas para a gaiola (ver `Cage._targets`): por onde passa a roupa desta pessoa.
static func fit_of(top: Dictionary, bottom: Dictionary, bra: bool) -> Dictionary:
	var fit := {"sutia": bra}
	if not bottom.is_empty():
		fit["leg"] = float(bottom.get("perna", 8.0))
		fit["ease_leg"] = float(bottom.get("folga", 0.005))
		fit["straight"] = float(bottom.get("reto", 0.0))
	if not top.is_empty():
		fit["ease_top"] = float(top.get("folga", 0.007))
		fit["drape"] = float(top.get("caimento", 0.4))
		fit["ease_arm"] = float(top.get("folga_manga", top.get("folga", 0.006)))
		fit["top_lo"] = ceilf(float(top.get("barra", 1.25)))
		fit["top_hi"] = 10.0
		fit["sleeve"] = float(top.get("manga", -1.0))
	return fit


# ------------------------------------------------------------------ onde cada peça cobre

## Distância com sinal (m) de cada vértice do corpo até a borda de uma peça de cima (positivo =
## coberto). É contínua no corpo: mistura das famílias tronco/braço/perna pelo peso de cada uma.
static func cover_top(spec: Dictionary, j: Dictionary, V: PackedVector3Array) -> PackedFloat32Array:
	var T := Cage.topo()
	var fam: PackedFloat32Array = T["fam"]
	var out := PackedFloat32Array()
	out.resize(int(T["nv2"]))
	out.fill(-1.0)
	var H: float = j["H"]
	var ut := 0.03 * H
	var ua := 0.04 * H
	var kr := 0.085 * H
	var neck: String = spec.get("gola", "redonda")
	var sleeve: float = float(spec.get("manga", -1.0))
	var lo_s: float = float(spec.get("barra", 1.25))
	var shape: String = spec.get("forma", "")
	var fdev: float = j["fdev"]
	for i: int in (T["v_top"] as PackedInt32Array):
		var wsum := 0.0
		var st := 0.0
		var m := fam[i * 9]
		if m > 0.001:
			var s := fam[i * 9 + 1]
			var a := absf(fam[i * 9 + 2])
			var t := -0.2
			if shape != "":
				match shape:
					"sutia":
						# faixa embaixo do busto, bojos e alças finas
						var band := minf((s - 5.35) * ut, (5.75 - s) * ut)
						var cup := minf(minf((s - 5.5) * ut, (7.0 - 0.9 * a - s) * ut), minf((a - 0.08) * kr, (1.25 - a) * kr))
						var ax := absf(V[i].x)
						var strap := minf(minf(ax - 0.05 * H, 0.062 * H - ax), minf((10.3 - s) * ut, (s - 6.2) * ut))
						t = maxf(maxf(band, cup), strap)
					"top":
						t = minf((s - 5.2) * ut, (lerpf(7.3, 7.9, smoothstep(0.3, 0.9, a)) - s) * ut)
						var ax2 := absf(V[i].x)
						var strap2 := minf(minf(ax2 - 0.04 * H, 0.068 * H - ax2), minf((10.3 - s) * ut, (s - 6.5) * ut))
						t = maxf(t, strap2)
					"regata_curta":
						var body := minf((s - 4.2) * ut, (lerpf(7.2, 7.7, smoothstep(0.4, 0.9, a)) - s) * ut)
						var ax3 := absf(V[i].x)
						var strap3 := minf(minf(ax3 - 0.036 * H, 0.07 * H - ax3), minf((10.3 - s) * ut, (s - 6.2) * ut))
						t = maxf(body, strap3)
			else:
				var lo := (s - lo_s) * ut
				match neck:
					"redonda":
						t = minf(lo, (9.62 + 0.225 * (1.0 - cos(a)) - s) * ut)
					"canoa":
						t = minf(lo, (9.15 + 0.5 * smoothstep(0.2, 1.1, a) - s) * ut)
					"v":
						t = minf(lo, (lerpf(8.5, 9.9, clampf(a / 0.9, 0.0, 1.0)) - s) * ut)
					"polo":
						# abertura curta na frente (a gola e os botões entram por cima)
						t = minf(minf(lo, (10.45 - s) * ut), maxf((9.0 - s) * ut, (a - 0.16) * kr))
					"camisa":
						t = minf(minf(lo, (10.5 - s) * ut), maxf((9.35 - s) * ut, (a - 0.2) * kr))
					"alta":
						t = minf(lo, (11.6 - s) * ut)
					"regata":
						var body2 := minf(lo, (lerpf(6.6, 7.15, smoothstep(0.4, 0.9, a)) - s) * ut)
						var ax4 := absf(V[i].x)
						var strap4 := minf(minf(ax4 - 0.04 * H, 0.074 * H - ax4), minf((10.25 - s) * ut, (s - 6.0) * ut))
						t = maxf(body2, strap4)
					"alca":
						var body3 := minf(lo, (lerpf(7.25, 7.0, smoothstep(0.2, 1.2, a)) + 0.25 * fdev * exp(-pow((a - 0.44) / 0.3, 2.0)) - s) * ut)
						var ax5 := absf(V[i].x)
						var strap5 := minf(minf(ax5 - 0.052 * H, 0.062 * H - ax5), minf((10.3 - s) * ut, (s - 6.6) * ut))
						t = maxf(body3, strap5)
					_:
						t = minf(lo, (9.6 - s) * ut)
			st += m * t
			wsum += m
		m = fam[i * 9 + 3]
		if m > 0.001:
			var s2 := fam[i * 9 + 4]
			st += m * ((sleeve - s2) * ua if sleeve > 0.0 else -(s2 + 0.5) * ua)
			wsum += m
		m = fam[i * 9 + 6]
		if m > 0.001:
			st += m * (-fam[i * 9 + 7] - lo_s) * ut
			wsum += m
		if wsum > 0.0:
			out[i] = st / wsum
	return out


## O mesmo para uma peça de baixo (do cós até a barra da perna). `cavada` levanta a perna da peça
## no lado de fora do quadril (calcinha, sunga).
static func cover_bottom(spec: Dictionary, j: Dictionary) -> PackedFloat32Array:
	var T := Cage.topo()
	var fam: PackedFloat32Array = T["fam"]
	var out := PackedFloat32Array()
	out.resize(int(T["nv2"]))
	out.fill(-1.0)
	var H: float = j["H"]
	var ut := 0.03 * H
	var ul := 0.058 * H
	var waist: float = float(spec.get("cos", 1.85))
	var leg: float = float(spec.get("perna", 8.0))
	var high: float = float(spec.get("cavada", 0.0))
	for i: int in (T["v_bot"] as PackedInt32Array):
		var wsum := 0.0
		var sb := 0.0
		var m := fam[i * 9]
		if m > 0.001:
			var s := fam[i * 9 + 1]
			var t := (waist - s) * ut
			if high > 0.0:
				# o recorte sobe pelo lado do quadril
				var a := absf(fam[i * 9 + 2])
				var side := exp(-pow((a - 1.45) / 0.55, 2.0))
				t = minf(t, (s - 1.3 * high * side) * ut + 0.012 * H)
			sb += m * t
			wsum += m
		m = fam[i * 9 + 3]
		if m > 0.001:
			sb -= m * 0.1
			wsum += m
		m = fam[i * 9 + 6]
		if m > 0.001:
			var s3 := fam[i * 9 + 7]
			var end := leg
			if high > 0.0:
				# de fora a perna da peça quase não desce; por dentro (gancho) desce
				var ph := fam[i * 9 + 8]
				end = leg * lerpf(1.0 - 0.9 * high, 1.0, 0.5 - 0.5 * sin(ph))
			sb += m * (end - s3) * ul
			wsum += m
		if wsum > 0.0:
			out[i] = sb / wsum
	return out


# ------------------------------------------------------------------ cascas

## Escreve uma peça como casca própria em `o`. `dist` = cobertura por vértice do corpo; `Vc`/`Nc` =
## superfície vestida; `lift` = quanto a casca sobe além dela (m), por vértice ou vazio.
## `style` = {col, col2, mat, pattern, scale}; `piece_spec` é a peça original do catálogo.
## Devolve {map: índice do corpo -> índice em `o`}.
static func shell(o: MO, j: Dictionary, Vc: PackedVector3Array, Nc: PackedVector3Array, dist: PackedFloat32Array,
		lift: PackedFloat32Array, style: Dictionary, piece_spec: Dictionary) -> Dictionary:
	var T := Cage.topo()
	var nv2: int = T["nv2"]
	var keep := PackedByteArray()
	keep.resize(nv2)
	for i in nv2:
		keep[i] = 1 if dist[i] > -MARGIN else 0
	# Uma face grossa na borda usa cantos que sua versão detalhada pode
	# não referenciar. Inclui os cantos remapeados em todos os níveis.
	var need := PackedByteArray()
	need.resize(nv2)
	for level: String in ["quads", "quads1", "quads0"]:
		var quad: PackedInt32Array = T[level]
		for f in range(0, quad.size(), 4):
			var a := quad[f]
			var b := quad[f + 1]
			var c := quad[f + 2]
			var d := quad[f + 3]
			if keep[a] + keep[b] + keep[c] + keep[d] > 0:
				need[a] = 1
				need[b] = 1
				need[c] = 1
				need[d] = 1
	var H: float = j["H"]
	var uvk: PackedFloat32Array = T["uvk"]
	var tb: PackedInt32Array = T["bones"]
	var tw: PackedFloat32Array = T["weights"]
	var col: Color = style["col"]
	var col2: Color = style.get("col2", col)
	var mat: int = style["mat"]
	var fam: PackedFloat32Array = T["fam"]
	var upper := str(piece_spec.get("camada", "")) == "cima"
	var tailored := bool(piece_spec.get("vinco", false))
	var shirt_front := int(piece_spec.get("botoes", 0)) > 0
	var packed_material := 1.0 if tailored else (2.0 if shirt_front and mat == M_CLOTH else 0.0)
	# Relevo acompanha a folga; o limite é 0,32% da altura mesmo no moletom.
	var relief := clampf(float(piece_spec.get("folga", 0.0)) * 0.31, 0.0, 0.0032) * H
	if mat == M_LYCRA:
		relief *= 0.25
	var code := float(CUT + int(style.get("pattern", 0)) + (FINISH if packed_material > 0.0 else 0))
	var has_lift := lift.size() == nv2
	var base := o.verts.size()
	var map := PackedInt32Array()
	map.resize(nv2)
	map.fill(-1)
	var pv := PackedVector3Array()
	var pn := PackedVector3Array()
	var pu := PackedVector2Array()
	var pu2 := PackedVector2Array()
	var pb := PackedInt32Array()
	var pw := PackedFloat32Array()
	var pl := PackedFloat32Array()
	var lb := PackedFloat32Array()
	var smooth := PackedByteArray()
	var scale := float(style.get("scale", 1.0))
	var n := 0
	for i in nv2:
		if need[i] == 0:
			continue
		map[i] = base + n
		n += 1
		var p := Vc[i]
		if has_lift:
			p += Nc[i] * lift[i]
		var coverage := dist[i]
		var fold := 0.0
		if coverage > 0.002 and relief > 0.0:
			fold = _tailoring(fam, i * 9, upper, tailored, p.x / H, Nc[i].z)
			# Gola/barra e cruzamento com a outra peça conservam o encaixe.
			var clear := 1.0 - smoothstep(0.0, 0.0045 * H, lift[i]) if has_lift else 1.0
			fold *= relief * clear * smoothstep(0.002, 0.022, coverage)
			if shirt_front:
				# Não cobrir o volume existente de botões.
				fold *= lerpf(1.0, smoothstep(0.006, 0.025, absf(p.x) / H), smoothstep(0.2, 0.75, Nc[i].z))
		pv.append(p + Nc[i] * fold)
		pn.append(Nc[i])
		pu.append(Vector2(mat, code))
		pu2.append(Vector2(uvk[i] * H, -p.y))
		lb.append(scale)
		lb.append(packed_material)
		lb.append(p.x)
		lb.append(Nc[i].z)
		smooth.append(1 if fold > 0.00007 else 0)
		var k := i * 4
		pb.append(tb[k])
		pb.append(tb[k + 1])
		pb.append(tb[k + 2])
		pb.append(tb[k + 3])
		pw.append(tw[k])
		pw.append(tw[k + 1])
		pw.append(tw[k + 2])
		pw.append(tw[k + 3])
		pl.append(col2.r)
		pl.append(col2.g)
		pl.append(col2.b)
		pl.append(dist[i])
	o.verts.append_array(pv)
	o.norms.append_array(pn)
	o.uvs.append_array(pu)
	o.uv2s.append_array(pu2)
	o.bones.append_array(pb)
	o.weights.append_array(pw)
	o.lay_top.append_array(pl)
	var pc := PackedColorArray()
	pc.resize(n)
	pc.fill(col)
	o.cols.append_array(pc)
	o.smooth.append_array(smooth)
	o.lay_bot.append_array(lb)
	o.add_tris(Cage.tris(0, keep, 0, map), Cage.tris(1, keep, 0, map), Cage.tris(2, keep, 0, map))
	return {"map": map}


## Dobras largas da peça em repouso. Pesos das famílias suavizam ombro/virilha;
## só desloca para fora, sem alterar pesos, índices, UV ou contagem de triângulos.
static func _tailoring(fam: PackedFloat32Array, k: int, upper: bool, tailored: bool, nx: float, front: float) -> float:
	var front_w := smoothstep(-0.08, 0.68, front)
	var result := 0.0
	if upper:
		var torso := fam[k]
		if torso > 0.0:
			var h := fam[k + 1]
			var side := smoothstep(0.022, 0.083, absf(nx))
			var gather := smoothstep(2.0, 3.45, h) * (1.0 - smoothstep(5.6, 7.2, h))
			var ridge := 0.5 + 0.5 * cos(h * 2.48 + absf(fam[k + 2]) * 3.2 + nx * 9.0)
			result += torso * gather * side * (0.15 + 0.52 * ridge * ridge)
		var arm := fam[k + 3]
		if arm > 0.0:
			var s := fam[k + 4]
			var phase := fam[k + 5]
			var elbow := smoothstep(2.8, 4.0, s) * (1.0 - smoothstep(5.7, 7.0, s))
			var ridge := 0.5 + 0.5 * cos(s * 3.4 + 1.3 * sin(phase))
			result += arm * elbow * (0.14 + 0.61 * ridge * ridge) * (0.42 + 0.58 * front_w)
	else:
		var leg := fam[k + 6]
		if leg > 0.0:
			var s := fam[k + 7]
			var phase := fam[k + 8]
			var knee := smoothstep(2.15, 3.55, s) * (1.0 - smoothstep(4.7, 6.0, s))
			if tailored:
				# Vinco acompanha a frente de cada perna, não o centro do corpo.
				var crease := smoothstep(0.82, 1.0, front) * smoothstep(0.6, 1.8, s) * (1.0 - smoothstep(6.4, 7.7, s))
				result += leg * (0.55 * crease + 0.23 * knee * (1.0 - front_w))
			else:
				var ridge := 0.5 + 0.5 * cos(s * 3.08 + sin(phase) * 1.8)
				result += leg * knee * (0.16 + 0.69 * ridge * ridge) * (0.63 + 0.37 * front_w)
	return clampf(result, 0.0, 1.0)


## Marca (1) os vértices do corpo que estão bem embaixo de uma peça opaca.
static func mark_hidden(hidden: PackedByteArray, dist: PackedFloat32Array) -> void:
	for i in dist.size():
		if dist[i] > HIDE:
			hidden[i] = 1


# ------------------------------------------------------------------ saia

## Saia (ou a parte de baixo de um vestido): um tubo que desce do cós por fora do quadril e das
## coxas até a fileira `ate` da perna, com `roda` de abertura. Pesos: quadril em cima, coxas (e
## canelas nas compridas) embaixo. `Vc` = superfície vestida.
static func skirt(o: MO, j: Dictionary, g: Array, Vc: PackedVector3Array, waist_s: float, to_s: float, flare: float,
		style: Dictionary) -> void:
	var T := Cage.topo()
	var H: float = j["H"]
	var ring: PackedInt32Array = Cage.row(Cage.FAM_T, 0, roundf(waist_s * 4.0) / 4.0)
	if ring.size() < 8:
		ring = Cage.row(Cage.FAM_T, 0, 2.0)
	var NS := ring.size()
	var y0 := 0.0
	var zc := 0.0
	for id in ring:
		y0 += Vc[id].y
		zc += Vc[id].z
	y0 /= NS
	zc /= NS
	# altura da barra: pela fileira da perna (4 = joelho, 8 = tornozelo)
	var hip: Vector3 = g[Bn.COXA_E]
	var knee: Vector3 = g[Bn.CANELA_E]
	var ank: Vector3 = g[Bn.PE_E]
	var y_end := lerpf(hip.y, knee.y, clampf(to_s / 4.0, 0.0, 1.0)) if to_s <= 4.0 else lerpf(knee.y, ank.y, clampf((to_s - 4.0) / 4.0, 0.0, 1.0))
	var NR := clampi(int((y0 - y_end) / (0.03 * H)) + 2, 5, 22)
	# envelope do corpo vestido por (altura, ângulo): o pano fica por fora
	var NA := 32
	var env := PackedFloat32Array()
	env.resize((NR + 1) * NA)
	env.fill(0.0)
	var dy := (y0 - y_end) / NR
	for i: int in (T["v_bot"] as PackedInt32Array):
		var p := Vc[i]
		if p.y > y0 + dy or p.y < y_end - dy:
			continue
		var r := Vector2(p.x, p.z - zc).length()
		var ai := int(floorf(fposmod(atan2(p.x, p.z - zc), TAU) / TAU * NA)) % NA
		var ri := clampi(roundi((y0 - p.y) / dy), 0, NR)
		for da: int in [-1, 0, 1]:
			var k := ri * NA + (ai + da + NA) % NA
			if r > env[k]:
				env[k] = r
	var col: Color = style["col"]
	var col2: Color = style.get("col2", col)
	var mat: int = style["mat"]
	var code := float(int(style.get("pattern", 0)))
	var rows: Array = []
	var prev := PackedFloat32Array()
	prev.resize(NS)
	var crotch: float = j["crotch"]
	for ri in NR + 1:
		var fr := float(ri) / NR
		var y := lerpf(y0, y_end, fr)
		var row := PackedInt32Array()
		for k in NS:
			var p0 := Vc[ring[k]]
			var th := atan2(p0.x, p0.z - zc)
			var r := Vector2(p0.x, p0.z - zc).length()
			var ai := int(floorf(fposmod(th, TAU) / TAU * NA)) % NA
			if ri > 0:
				var e := maxf(env[ri * NA + ai], env[mini(ri + 1, NR) * NA + ai] * 0.97)
				# o pano cai: nunca volta para dentro mais que um pouco, e abre com a roda
				r = maxf(e + 0.006 * H, prev[k] - 0.003 * H) + flare * dy * 0.55
				# na frente, entre as coxas, o pano não entra
				r = maxf(r, prev[k] * (1.0 - 0.02 * (1.0 - flare)))
			prev[k] = r
			var p := Vector3(sin(th) * r, y, zc + cos(th) * r)
			var nrm := Vector3(sin(th), 0.15 * flare, cos(th)).normalized()
			# pesos
			var w := smoothstep(crotch + 0.03 * H, crotch - 0.16 * H, y) * 0.8
			var side := clampf(0.5 + p.x / (0.09 * H), 0.0, 1.0)
			var wk := smoothstep(knee.y + 0.03 * H, knee.y - 0.12 * H, y) * 0.7
			var bw := [[Bn.RAIZ, 1.0 - w], [Bn.COXA_E, w * side * (1.0 - wk)], [Bn.COXA_D, w * (1.0 - side) * (1.0 - wk)]]
			if wk > 0.01:
				bw.append([Bn.CANELA_E if side > 0.5 else Bn.CANELA_D, w * wk])
			var vi := o.add(p, nrm, col, mat, Vector2(th * 0.09 * H, -y), bw, true)
			o.uvs[vi] = Vector2(mat, code)
			o.set_custom(vi, Color(col2.r, col2.g, col2.b, 1.0), Color(float(style.get("scale", 1.0)), 0, 0, 0))
			row.append(vi)
		rows.append(row)
	o.grid(rows, true, true)


# ------------------------------------------------------------------ acabamentos

## Colarinho (camisa, polo): uma tira em volta do pescoço, dobrada para fora, aberta na frente.
static func collar(o: MO, j: Dictionary, Vc: PackedVector3Array, Nc: PackedVector3Array, col: Color, mat: int, polo: bool) -> void:
	var H: float = j["H"]
	var ring: PackedInt32Array = Cage.row(Cage.FAM_T, 0, 10.5)
	if ring.size() < 8:
		return
	var T := Cage.topo()
	var fam: PackedFloat32Array = T["fam"]
	var gap := 0.17 if polo else 0.2
	var rows: Array = [PackedInt32Array(), PackedInt32Array(), PackedInt32Array()]
	var bw := [[Bn.PESCOCO, 0.6], [Bn.PEITO, 0.4]]
	var wid := (0.022 if polo else 0.026) * H
	for id in ring:
		var a := fam[id * 9 + 2]
		if absf(a) < gap:
			continue
		var p := Vc[id]
		var n := Nc[id]
		var out := Vector3(n.x, 0.0, n.z).normalized()
		# a ponta da gola desce e abre na frente; atrás fica mais baixa e colada
		var front := 1.0 - smoothstep(0.3, 1.6, absf(a))
		var w := wid * lerpf(0.75, 1.0 + (0.0 if polo else 0.35), front)
		var top := p + Vector3(0, 0.012 * H, 0) + out * 0.004 * H
		var fold := top + out * 0.007 * H + Vector3(0, 0.004 * H, 0)
		var tip := top + out * (0.012 + 0.006 * front) * H - Vector3(0, w, 0)
		(rows[0] as PackedInt32Array).append(o.add(top - out * 0.002 * H - Vector3(0, 0.012 * H, 0), out, col, mat, Vector2(a * 0.05 * H, 0.0), bw, true))
		(rows[1] as PackedInt32Array).append(o.add(fold, (out + Vector3.UP).normalized(), col, mat, Vector2(a * 0.05 * H, 0.012), bw, true))
		(rows[2] as PackedInt32Array).append(o.add(tip, out, col, mat, Vector2(a * 0.05 * H, 0.012 + w), bw, true))
	# o anel vem ordenado pelo ângulo (-PI..PI): a abertura da frente fica no meio da lista, então
	# gira a lista para começar logo depois da abertura
	var cnt := (rows[0] as PackedInt32Array).size()
	if cnt < 6:
		return
	var split := 0
	var kept := 0
	for id in ring:
		var a := fam[id * 9 + 2]
		if absf(a) < gap:
			continue
		if a < 0.0:
			split = kept + 1
		kept += 1
	for r in 3:
		var src: PackedInt32Array = rows[r]
		var rot := PackedInt32Array()
		for k in cnt:
			rot.append(src[(split + k) % cnt])
		rows[r] = rot
	o.grid(rows, false, true)


## Botões na frente (camisa, polo): discos pequenos do colarinho para baixo.
static func buttons(o: MO, j: Dictionary, Vc: PackedVector3Array, Nc: PackedVector3Array, count: int, lo_s: float, col: Color) -> void:
	var H: float = j["H"]
	var T := Cage.topo()
	var s_hi := 9.2
	var s_lo := maxf(lo_s + 0.4, 8.2 if count <= 3 else 2.0)
	for b in count:
		var s := lerpf(s_hi, s_lo, float(b) / maxf(float(count - 1), 1.0))
		var ring: PackedInt32Array = Cage.row(Cage.FAM_T, 0, roundf(s * 4.0) / 4.0)
		if ring.is_empty():
			continue
		# o vértice da frente (ângulo 0) fica no meio do anel ordenado
		var fam: PackedFloat32Array = T["fam"]
		var best := ring[0]
		for id in ring:
			if absf(fam[id * 9 + 2]) < absf(fam[best * 9 + 2]):
				best = id
		var c := Vc[best] + Nc[best] * 0.0025 * H
		var n := Nc[best]
		var bx := Vector3.UP.cross(n).normalized()
		var by := n.cross(bx).normalized()
		var bwt: Array = []
		for k in 4:
			if T["weights"][best * 4 + k] > 0.0:
				bwt.append([T["bones"][best * 4 + k], T["weights"][best * 4 + k]])
		var r := 0.0034 * H
		var center := o.add(c + n * 0.0012 * H, n, col, M_RUBBER, Vector2.ZERO, bwt)
		var rim := PackedInt32Array()
		for k in 8:
			var ph := TAU * float(k) / 8.0
			rim.append(o.add(c + (bx * cos(ph) + by * sin(ph)) * r, (n + (bx * cos(ph) + by * sin(ph)) * 0.6).normalized(), col.darkened(0.12), M_RUBBER, Vector2.ZERO, bwt))
		o.fan(rim, center)


## Cinto: uma tira por fora do cós, com fivela.
static func belt(o: MO, j: Dictionary, Vc: PackedVector3Array, Nc: PackedVector3Array, waist_s: float, col: Color, holster: bool) -> void:
	var H: float = j["H"]
	var s := roundf((waist_s - 0.25) * 4.0) / 4.0
	var ring: PackedInt32Array = Cage.row(Cage.FAM_T, 0, s)
	if ring.size() < 8:
		return
	var T := Cage.topo()
	var fam: PackedFloat32Array = T["fam"]
	var bw := [[Bn.RAIZ, 0.7], [Bn.COLUNA, 0.3]]
	var rows: Array = [PackedInt32Array(), PackedInt32Array(), PackedInt32Array(), PackedInt32Array()]
	var hh := 0.011 * H
	for id in ring:
		var p := Vc[id]
		var n := Vector3(Nc[id].x, 0, Nc[id].z).normalized()
		var a := fam[id * 9 + 2]
		var u := a * 0.09 * H
		(rows[0] as PackedInt32Array).append(o.add(p + n * 0.003 * H - Vector3(0, hh, 0), (n - Vector3.UP * 0.5).normalized(), col, M_LEATHER, Vector2(u, 0), bw))
		(rows[1] as PackedInt32Array).append(o.add(p + n * 0.0065 * H - Vector3(0, hh * 0.8, 0), n, col, M_LEATHER, Vector2(u, 0.004), bw))
		(rows[2] as PackedInt32Array).append(o.add(p + n * 0.0065 * H + Vector3(0, hh * 0.8, 0), n, col, M_LEATHER, Vector2(u, 0.02), bw))
		(rows[3] as PackedInt32Array).append(o.add(p + n * 0.003 * H + Vector3(0, hh, 0), (n + Vector3.UP * 0.5).normalized(), col, M_LEATHER, Vector2(u, 0.024), bw))
	o.grid(rows, true, true)
	# fivela na frente
	var best := ring[0]
	for id in ring:
		if absf(fam[id * 9 + 2]) < absf(fam[best * 9 + 2]):
			best = id
	var c := Vc[best] + Nc[best] * 0.009 * H
	_box(o, c, Vector3(0.013, 0.011, 0.002) * H, Color(0.75, 0.73, 0.68), M_METAL, bw)
	if holster:
		# coldre no lado direito
		var right := ring[0]
		for id in ring:
			if absf(fam[id * 9 + 2] + 1.6) < absf(fam[right * 9 + 2] + 1.6):
				right = id
		_box(o, Vc[right] + Nc[right] * 0.016 * H - Vector3(0, 0.04 * H, 0), Vector3(0.012, 0.045, 0.026) * H, col, M_LEATHER, [[Bn.RAIZ, 0.8], [Bn.COXA_D, 0.2]])


static func _box(o: MO, c: Vector3, e: Vector3, col: Color, mat: int, bw: Array) -> void:
	var dirs := [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]
	for d: Vector3 in dirs:
		var u := Vector3.UP if absf(d.y) < 0.5 else Vector3.RIGHT
		var v := d.cross(u)
		var ids := PackedInt32Array()
		for sgn: Array in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
			var p := c + d * e.dot(d.abs()) + u * e.dot(u.abs()) * float(sgn[0]) + v * e.dot(v.abs()) * float(sgn[1])
			ids.append(o.add(p, d, col, mat, Vector2.ZERO, bw))
		o.tri(ids[0], ids[1], ids[2])
		o.tri(ids[0], ids[2], ids[3])
