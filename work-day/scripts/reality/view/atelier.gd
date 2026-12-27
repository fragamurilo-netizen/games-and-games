extends RefCounted


const MO = preload("res://scripts/actors/body/mesh_out.gd")
const Bn = preload("res://scripts/actors/body/bones.gd")
const TOP := ["camiseta", "camiseta_longa", "moletom", "camisa_polo", "camisa_curta", "camisa", "baby_look", "cropped", "blusa_social"]
const Collection = preload("res://scripts/reality/view/atelier_collection.gd")
const SHORTS := ["bermuda", "bermuda_jeans", "short", "short_jeans", "short_treino"]
const BOTTOM := ["calca_jeans", "calca_social", "calca_moletom"] + SHORTS
const MATERIALS := [1, 2, 3, 7, 13]
static var _data: Dictionary = {}


static func catalog() -> Dictionary:
	if _data.is_empty():
		var source: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/reality/atelie.json"))
		Collection.expand(source)
		_data = source
	return _data


static func collection(id: String) -> Dictionary:
	if catalog().modelos.has(id):
		return catalog().modelos[id].duplicate(true)
	var row: Array = catalog().linhas[id]
	return {"blusa": row[0], "calca": row[1], "calcado": row[2], "cor_blusa": row[3],
		"cor_calca": row[4], "cor_calcado": row[5], "estampa_blusa": "liso", "estampa_calca": "liso",
		"cinto": row[1] == "calca_social" and row[0] == "camisa",
		"atelie": {"vivo": row[6], "pala": row[7], "lateral": row[8], "tecido": row[9], "sarja": row[10],
			"volume": row[11], "largura": row[12], "barra": row[13]}}


static func dress(p: Dictionary, occasion: String, seed_v: int, variant: int) -> void:
	if occasion not in ["festa", "casual", "treino", "banho", "pijama"] or not p.get("colecao", false):
		return
	var options: Array = catalog().estilos.get(p.get("estilo", ""), [])
	var roll := absi(hash([seed_v, "colecao", occasion, variant]))
	var showcase: bool = p.get("proposta", "") in ["passarela", "autoral"] and occasion in ["casual", "festa"]
	if roll % 100 < (89 if showcase else 62 if occasion == "festa" else 52):
		var key := Collection.choose(catalog(), p, occasion, roll / 100)
		if not key.is_empty():
			p.merge(collection(key), true)
			return
	if occasion in ["casual", "festa"] and not options.is_empty() and roll % 100 < (78 if occasion == "festa" else 68):
		p.merge(collection(options[(roll / 100) % options.size()]), true)


static func adjust(piece: MO, params: Dictionary, j: Dictionary, joints: Array, top: bool) -> void:
	if params.is_empty(): return
	var material := int(params.get("tecido" if top else "sarja", 0))
	var ease := clampf(float(params.get("volume" if top else "largura", 0.0)), 0.0, 1.0)
	var flare := clampf(float(params.get("barra", 0.0)), 0.0, 1.0)
	var h := float(j.H)
	for i in piece.verts.size():
		if material in MATERIALS:
			piece.uvs[i].x = material
			if not top:
				piece.cols[i].a = 0.5 if material == 2 else 0.0
		var pt := piece.verts[i]
		if top:
			var b := piece.bones[i * 4]
			var shoulder := smoothstep(0.004, 0.09, (j.shoulder - pt.y) / h)
			var shift := Vector3(pt.x, 0, pt.z).normalized()
			var puff := 0.017 * ease * shoulder
			if b in [Bn.BRACO_E, Bn.ANTEBRACO_E, Bn.MAO_E, Bn.BRACO_D, Bn.ANTEBRACO_D, Bn.MAO_D]:
				var arm := Bn.BRACO_E if pt.x > 0 else Bn.BRACO_D
				if pt.y < joints[arm + 1].y: arm += 1
				shift = _radial(pt, joints[arm], joints[arm + 1])
				puff *= smoothstep(0.004, 0.06, (pt.y - joints[Bn.MAO_E if pt.x > 0 else Bn.MAO_D].y) / h)
			else:
				puff *= 0.6 + 0.4 * smoothstep(0.01, 0.09, absf(pt.x) / h)
				puff *= smoothstep(-0.08, 0.025, (pt.y - j.waist) / h)
			piece.verts[i] += shift * h * puff
		else:
			var leg := Bn.COXA_E if pt.x > 0 else Bn.COXA_D
			var knee: Vector3 = joints[leg + 1]
			var ankle: Vector3 = joints[leg + 2]
			var radius := _radial(pt, joints[leg], knee) if pt.y > knee.y else _radial(pt, knee, ankle)
			var length := smoothstep(0.0, 0.125, (j.crotch - pt.y) / h)
			var boot := smoothstep(0.0, 1.0, inverse_lerp(knee.y, ankle.y, pt.y))
			var crease := sin((pt.y - knee.y) * 74.0 + radius.x * 4.0) * exp(-absf(pt.y - knee.y) * 16.0)
			var delta := length * h * (ease * (0.011 + crease * 0.002) + boot * flare * 0.016)
			if radius.x * pt.x < 0.0:
				delta *= smoothstep(0.0, 0.033, absf(pt.x))
			piece.verts[i] += radius * delta
			piece.smooth[i] = 1
	if not top:
		piece.normals_from_tris()


static func _radial(pt: Vector3, a: Vector3, b: Vector3) -> Vector3:
	var axis := a.lerp(b, clampf(inverse_lerp(a.y, b.y, pt.y), 0.0, 1.0))
	return Vector3(pt.x - axis.x, 0, pt.z - axis.z).normalized()


static func finish(piece: MO, params: Dictionary, j: Dictionary, top: bool, patterned: bool) -> void:
	var panel := int(params.get("pala" if top else "lateral", 0))
	if panel <= 0 or panel > 7 or top != (panel < 5): return
	var contrast := Color.from_string(str(params.get("vivo", "#eceada")), Color.WHITE)
	var rgb := float((contrast.r8 << 16) | (contrast.g8 << 8) | contrast.b8)
	for i in piece.verts.size():
		if not top and not patterned:
			var pt := piece.verts[i]
			piece.set_custom(i, Color(pt.x / 0.18, (j.waist - pt.y) / 1.7, pt.z / 1.7, 0), Color(0, 0, rgb, 1))
		piece.lay_bot[4 * i] += float(panel << 8)
		if not patterned: piece.lay_bot[4 * i + 2] = rgb
		if params.get("renda", false) and piece.lay_bot[4 * i + 3] < 4.0:
			piece.lay_bot[4 * i + 3] += 4.0


static func measure(pieces: Dictionary, j: Dictionary) -> void:
	var ext := Vector2.ZERO
	for slot: String in ["top", "bottom"]:
		if not pieces.has(slot): continue
		var garment: MO = pieces[slot]
		for i in garment.verts.size():
			var p := garment.verts[i]
			if p.y < j.hip - j.H * 0.082 or p.y > j.waist + j.H * 0.033: continue
			if slot == "top" and garment.bones[i * 4] in [Bn.BRACO_E, Bn.ANTEBRACO_E, Bn.MAO_E, Bn.BRACO_D, Bn.ANTEBRACO_D, Bn.MAO_D]:
				continue
			ext.x = maxf(ext.x, absf(p.x))
			ext.y = maxf(ext.y, absf(p.z))
	if ext.x > 0.0 and ext.y > 0.0:
		j.envelope = ext.min(Vector2(0.16, 0.14) * float(j.H))


static func size_shell(fit: Dictionary, params: Dictionary, lower: String) -> void:
	if params.is_empty(): return
	var length := clampf(float(params.get("comprimento", 0.5)), 0.0, 1.0)
	for slot: String in ["top", "bottom"]:
		var template: Dictionary = fit[slot]
		if template.has("saia"):
			fit[slot] = template.duplicate(true)
			var skirt: Dictionary = fit[slot].saia
			var pleat := clampf(float(params.get("pregas", 0.0)), 0.0, 1.0)
			skirt.ate = clampf(float(skirt.ate) + 1.35 * (length - 0.5), 2.42, 7.86)
			skirt.roda = clampf(float(skirt.roda) + pleat * 0.17, 0.0, 1.05)
			skirt.pregas = pleat
	if lower in ["short_tactel", "short_lycra", "ciclista"] and fit.bottom.has("perna"):
		fit.bottom = fit.bottom.duplicate()
		fit.bottom.perna = clampf(float(fit.bottom.perna) + 1.3 * (length - 0.5), 1.64, 4.4)
	if params.has("altura_cos") and lower in ["biquini_alto", "biquini_retro", "biquini_baixo", "sunga", "sunga_boxer", "short_lycra", "short_tactel"] and fit.bottom.has("cos"):
		fit.bottom = fit.bottom.duplicate()
		var amount := clampf(float(params.altura_cos), 0.0, 1.0)
		var base := float(fit.bottom.cos)
		fit.bottom.cos = lerpf(maxf(1.27, base - 0.2), minf(2.56, base + 0.62), amount)
	if params.get("alca", "") in ["alca", "regata", "alta"] and fit.top.get("gola", "") in ["alca", "regata"] and fit.top.get("tecido", "") == "elastano":
		fit.top = fit.top.duplicate()
		fit.top.gola = params.alca
	if fit.shoe.get("forma", "") in ["chinelo", "sandalia"] and params.has("sola"):
		fit.shoe = fit.shoe.duplicate()
		fit.shoe.sola = 0.006 + 0.012 * clampf(float(params.sola), 0.0, 1.0)


static func cut_at(piece: Dictionary, p: Dictionary, j: Dictionary) -> void:
	if not p.get("atelie") is Dictionary: return
	var spec: Dictionary = p.atelie
	if piece.slot == "bottom" and spec.has("comprimento") and p.calca in BOTTOM:
		var length := clampf(float(spec.comprimento), 0.0, 1.0)
		if p.calca in SHORTS:
			var bermuda := str(p.calca).begins_with("bermuda")
			var fraction := lerpf(0.58, 1.05, length) if bermuda else lerpf(0.29, 0.59, length)
			piece.hem = lerpf(j.crotch, j.knee, fraction)
		else:
			piece.hem = lerpf(j.ankle, j.knee, lerpf(0.47, -0.05, length))
	if piece.slot == "top" and p.blusa == "cropped" and spec.has("volume"):
		piece.hem = minf(j.waist + 0.022 * j.H, j.shoulder - 0.176 * j.H)
	if piece.slot == "top" and spec.has("manga") and p.blusa in ["camisa", "camisa_curta", "blusa_social", "moletom"]:
		var length := clampf(float(spec.manga), 0.0, 1.0)
		var fraction := lerpf(0.45, 1.02, length) if p.blusa == "camisa_curta" else lerpf(0.76, 1.84, length)
		piece.sleeve = lerpf(j.shoulder, j.elbow, fraction)


static func outsole(piece: MO, params: Dictionary, joints: Array, sneaker: bool) -> void:
	if not params.has("sola"): return
	var size := clampf(float(params.sola), 0.0, 1.0)
	var contrast := Color.from_string(str(params.get("vivo", "#eceada")), Color.WHITE)
	var rgb := float((contrast.r8 << 16) | (contrast.g8 << 8) | contrast.b8)
	var thickness := 0.011 + size * 0.017 if sneaker else 0.01 + size * 0.009
	var mark := Color(float(2048 if sneaker else 4096), 0, rgb, 1)
	for i in piece.verts.size():
		var pt := piece.verts[i]
		var left := pt.x > 0.0
		var ankle: Vector3 = joints[Bn.PE_E if left else Bn.PE_D]
		var toe: Vector3 = joints[Bn.DEDOS_PE_E if left else Bn.DEDOS_PE_D]
		var axis := toe - ankle
		axis.y = 0.0
		var along := (pt - ankle).dot(axis) / maxf(0.003, axis.length_squared())
		var side := (pt - ankle).dot(axis.normalized().cross(Vector3.UP))
		var rim := 1.0 - smoothstep(thickness, thickness + 0.012, pt.y)
		var radial := pt - ankle - axis * clampf(along, 0.0, 1.0)
		radial.y = 0.0
		piece.verts[i] += radial.normalized() * rim * size * 0.005
		piece.set_custom(i, Color(side, pt.y, along, thickness), mark)
