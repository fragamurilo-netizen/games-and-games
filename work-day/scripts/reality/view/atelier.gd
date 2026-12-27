extends RefCounted


const TOP := ["camiseta", "camiseta_longa", "moletom", "camisa_polo", "camisa_curta", "camisa", "baby_look", "cropped", "blusa_social"]
const Collection = preload("res://scripts/reality/view/atelier_collection.gd")
const SHORTS := ["bermuda", "bermuda_jeans", "short", "short_jeans", "short_treino"]
const BOTTOM := ["calca_jeans", "calca_social", "calca_moletom"] + SHORTS
const MATERIALS := [1, 2, 3, 7, 13]
## Recorte do catálogo -> detalhes de reality_pano_detalhe.gdshaderinc (raglã, zíper, desenho no peito, canelado, listra lateral, lavagem, vinco)
const PANELS := {1: 128, 2: 256, 3: 32, 4: 512, 5: 16, 6: 1, 7: 8}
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


## Ajustes do ateliê sobre o molde da peça: tecido, folga, comprimento, manga, boca da perna e recorte. A roupa é
## costurada depois com essas medidas, então o pano continua caindo e balançando como pano.
static func cut(fit: Dictionary, params: Dictionary, upper: String, lower: String, lk: Dictionary) -> void:
	if params.is_empty(): return
	size_shell(fit, params, lower)
	for slot: String in ["top", "bottom"]:
		var id := upper if slot == "top" else lower
		if (fit[slot] as Dictionary).is_empty() or id not in (TOP if slot == "top" else BOTTOM): continue
		var pc: Dictionary = (fit[slot] as Dictionary).duplicate(true)
		fit[slot] = pc
		var style: Dictionary = lk["top_style" if slot == "top" else "bottom_style"]
		var material := int(params.get("tecido" if slot == "top" else "sarja", 0))
		if material in MATERIALS:
			pc.tecido = {1: "malha", 2: "jeans", 3: "couro", 7: "tecido", 13: "moletom"}[material]
			style.mat = material
		var ease := clampf(float(params.get("volume" if slot == "top" else "largura", 0.0)), 0.0, 1.0)
		pc.folga = float(pc.get("folga", 0.006)) + 0.014 * ease
		var panel := int(params.get("pala" if slot == "top" else "lateral", 0))
		if panel > 0 and PANELS.has(panel) and (panel < 5) == (slot == "top"):
			pc.recorte = PANELS[panel]
			pc.vivo = str(params.get("vivo", "#eceada"))
		if slot == "top":
			pc.caimento = clampf(float(pc.get("caimento", 0.4)) + 0.5 * ease, 0.0, 1.0)
			if params.has("manga") and id in ["camisa", "camisa_curta", "blusa_social", "moletom"]:
				var arm := clampf(float(params.manga), 0.0, 1.0)
				pc.manga = lerpf(1.8, 4.08, arm) if id == "camisa_curta" else lerpf(3.1, float(pc.get("manga", 7.6)), arm)
			continue
		pc.reto = clampf(float(pc.get("reto", 0.3)) + 0.7 * clampf(float(params.get("barra", 0.0)), 0.0, 1.0) + 0.25 * ease, 0.0, 1.0)
		if panel == 7: pc.vinco = true
		if params.has("comprimento"):
			var length := clampf(float(params.comprimento), 0.0, 1.0)
			var leg := float(pc.get("perna", 7.8))
			if id.begins_with("bermuda"): pc.perna = lerpf(2.4, 4.2, length)
			elif id in SHORTS: pc.perna = lerpf(1.4, 2.6, length)
			else: pc.perna = minf(leg, lerpf(leg - 1.8, leg + 0.3, length))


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
