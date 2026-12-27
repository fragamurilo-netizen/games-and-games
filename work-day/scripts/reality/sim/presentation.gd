extends RefCounted


const D := preload("res://scripts/reality/sim/defs.gd")
static var _catalog: Dictionary = {}


static func catalog() -> Dictionary:
	if _catalog.is_empty(): _catalog = D.read("apresentacao.json")
	return _catalog


static func review(s: RefCounted, p: RefCounted, force := false) -> void:
	var h: Dictionary = p.habits
	var hair := str(p.looks.get("cabelo", ""))
	var old: Dictionary = h.get("visual", {})
	var day := floori((s.now - 360.0) / 1440.0)
	var shift := day * 3 + int(s.minute() >= 720 or s.minute() < 360) + int(s.minute() >= 1020 or s.minute() < 360)
	var manual: bool = h.get("manual_ate", -1) > s.now and h.get("manual", "") == p.outfit
	var occasion: String = p.outfit.get_slice(":", 0)
	if not force and old.get("turno", -1) == shift and old.base == hair and old.roupa == p.outfit and old.manual == manual: return
	var air: float = s.climate.air()
	var temp: float = air + clampf((p.thermal.heat - 0.28) * 4, -1.0, 2.5) + (p.thermal.heat_gain - 1.0) * 7.0
	var weather := "quente" if temp >= 28.5 else "fresco" if temp < 22.0 else "normal"
	var activity := occasion in ["treino", "prova", "banho"]
	var custom: bool = not p.looks.get("armario", {}).get(occasion, []).is_empty()
	var outfit := "manual" if manual else "atelie" if custom else "atividade" if occasion != "casual" else weather
	var data := catalog()
	var seed_v := int(p.looks.get("semente", p.id))
	var rotation := posmod(seed_v + day + int(h.mala) + int(shift % 3 == 2), 12)
	var pieces := []
	if outfit in ["quente", "fresco"]:
		var options: Array = data[outfit][p.looks.get("sexo", "f")]
		pieces = options[rotation % options.size()].duplicate()
	var fixed: bool = h.get("penteado_fixo", false) or hair in ["", "careca", "raspado"]
	var mirror: bool = h.get("penteado_dia", -1) == day
	var style := hair
	var detail := ""
	var changes := {}
	if not fixed:
		var tie := activity or (weather == "quente" and occasion == "casual") or (mirror and rotation % 2 == 1 and occasion != "pijama")
		if tie:
			if hair in data.soltos: style = data.presos[rotation % data.presos.size()]
			elif hair in ["cachos_longos", "cacheado"]: style = "rabo_cacheado"
			elif hair in ["box_braids_longa", "box_braids"]: style = "box_braids_rabo"
		var sleepy := day > 0 and shift % 3 == 0 and not mirror and not activity
		detail = "preso" if style != hair else "arrumado" if mirror else "despertar" if sleepy else "solto" if hair in data.soltos else "natural"
		if day > 0 or activity or mirror or style != hair:
			changes = {"frizz": -0.26 if mirror or activity else 0.27 if sleepy else 0.07,
				"volume": -0.17 if activity else 0.14 if sleepy else 0.045 * (rotation % 5 - 2),
				"lado": 0.075 * (rotation % 7 - 3)}
	elif hair not in ["", "careca", "raspado"]:
		detail = "fixo"
	var cap: String = data.legenda[outfit]
	if detail != "": cap += "   ·   " + data.legenda[detail]
	h.visual = {"base": hair, "cabelo": style, "ajuste": changes, "pecas": pieces, "roupa": p.outfit,
		"manual": manual, "motivo": outfit, "turno": shift, "ar": roundi(air), "legenda": cap,
		"chave": hash([style, changes, pieces]), "tecido": hash(pieces)}


static func apply_style(look: Dictionary, state: Dictionary, outfit: String) -> void:
	if state.is_empty() or state.base != look.get("cabelo", ""): return
	if not state.ajuste.is_empty():
		look.cabelo = state.cabelo
		var fx: Dictionary = look.get("cabelo_fx", {}).duplicate()
		for key: String in state.ajuste:
			fx[key] = clampf(float(fx.get(key, 0.0)) + state.ajuste[key], -1.0, 1.0)
		look.cabelo_fx = fx
	if outfit == state.roupa and outfit.get_slice(":", 0) == "casual" and state.pecas.size() == 3:
		if not look.get("armario", {}).get("casual", []).is_empty(): return
		if look.has("atelie"):
			look.erase("atelie")
			look.erase("cava")
			look.erase("estampa_calca")
			look.estampa_blusa = "liso"
		look.blusa = state.pecas[0]
		look.calca = state.pecas[1]
		look.calcado = state.pecas[2]
		look.cinto = false
