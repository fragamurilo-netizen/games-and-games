class_name HairShape
extends RefCounted
## Silhueta do cabelo e da barba na luta (2D e 3D). O retrato desenha cada um dos mais de 200
## penteados; na luta o boneco é pequeno, então o penteado vira um volume: quanto cabelo tem no
## alto, nos lados e na nuca, se é crista, coque, rabo, tranças ou black power. A leitura sai do
## contorno do corte e das partes do catálogo de retratos, com o nome como referência de volume.
##
## Chaves: bald, top (altura no alto, em raios da cabeça), side (grossura nos lados e atrás),
## back (comprimento caindo da nuca), front (franja na testa, 0–1), lift (topete: sobe na frente),
## bun (0 nada, 1 coque no alto, 2 coque baixo, 3 rabo, 4 dois puffs), strands (dreads/tranças),
## ridge (moicano: só uma crista no meio), curly (contorno ondulado).

const BUN_NONE := 0
const BUN_TOP := 1
const BUN_LOW := 2
const BUN_TAIL := 3
const BUN_PUFFS := 4

## Barba: sem, por fazer (sombra), só bigode, cavanhaque, curta, média e longa.
const BD_NONE := 0
const BD_STUBBLE := 1
const BD_MUSTACHE := 2
const BD_GOATEE := 3
const BD_SHORT := 4
const BD_MEDIUM := 5
const BD_LONG := 6

# Cada traço tem coordenadas locais na têmpora e acompanha a escala do
# crânio. O perfil e a fotografia usam os mesmos pontos de referência.
const RAZOR := {
	"onda": [[Vector2(0.0,0.21), Vector2(0.19,0.35), Vector2(0.32,0.58), Vector2(0.49,0.68), Vector2(0.65,0.65), Vector2(0.89,0.4), Vector2(1,0.33)]],
	"folha": [[Vector2(0.05,0.49), Vector2(0.26,0.23), Vector2(0.53,0.14), Vector2(0.83,0.31), Vector2(1,0.57)],
		[Vector2(0.0,0.52), Vector2(0.29,0.67), Vector2(0.49,0.69), Vector2(0.72,0.58)]],
	"swell": [[Vector2(0,0.58), Vector2(0.28,0.65), Vector2(0.57,0.58), Vector2(0.8,0.4), Vector2(1,0.12)],
		[Vector2(0.22,0.92), Vector2(0.45,0.9), Vector2(0.7,0.79), Vector2(0.92,0.54)]],
	"dash": [[Vector2(0,0.76), Vector2(0.17,0.48), Vector2(0.38,0.3)], [Vector2(0.55,0.24), Vector2(0.76,0.28), Vector2(1,0.47)]],
	"spear": [[Vector2(0,0.78), Vector2(0.38,0.49), Vector2(1,0.24), Vector2(0.62,0.62)]],
	"raio": [[Vector2(0.0,0.18), Vector2(0.55,0.54), Vector2(0.42,0.16), Vector2(1.0,0.84)]],
	"cruz": [[Vector2(0.1,0.0), Vector2(0.9,0.9)], [Vector2(0.0,0.8), Vector2(0.87,0.0)]],
	"par": [[Vector2(0.0,0.04), Vector2(0.79,0.29)], [Vector2(0.05,0.4), Vector2(1.0,0.76)]],
	"arcos": [[Vector2(0.0,0.5), Vector2(0.17,0.26), Vector2(0.4,0.15), Vector2(0.71,0.21), Vector2(1.0,0.51)],
		[Vector2(0.08,0.81), Vector2(0.26,0.61), Vector2(0.45,0.53), Vector2(0.69,0.58), Vector2(0.95,0.81)]],
}

static var _cache := {}
static var _bcache := {}


static func _has(s: String, words: Array) -> bool:
	for w: String in words:
		if s.contains(w):
			return true
	return false


## Direção da raiz, corpo da mecha, ondulação e relevo da linha frontal.
## A semente já faz parte do rosto. O atleta mantém o mesmo caimento ao
## mudar de penteado e o perfil lê os mesmos parâmetros que a ficha.
static func growth(seed_value: int) -> Vector4:
	var bits := hash([seed_value, "implantação"])
	return Vector4((bits & 255) / 127.5 - 1.0, ((bits >> 8) & 255) / 127.5 - 1.0,
		((bits >> 16) & 255) / 255.0, ((bits >> 24) & 255) / 255.0)


## O perfil e o retrato consultam o mesmo acabamento. O cache indexado
## por penteado guarda só o desenho original, nunca escolhas individuais.
static func cut_for(face: Dictionary) -> Dictionary:
	var id := clampi(int(face.get("style", 1)), 0, PortraitView.STYLE_P.size() - 1)
	var base: Dictionary = PortraitView.STYLE_P[id]
	var taper := int(face.get("hair_taper", 0))
	var tint := int(face.get("hair_tint", 0))
	if id == FaceGen.H_BALD or (taper == 0 and tint == 0 and not face.has("hair_seed")):
		return base
	var p := base.duplicate()
	if face.has("hair_seed"):
		var g := growth(int(face.hair_seed))
		p.growth = g
		var close: bool = p.get("tx","") in ["dots", "waves", "braid", "braid_zig"] or p.has("bn")
		var pulled: bool = p.get("bk","") in ["bun", "bun_low", "pony", "dread_bun", "braids"]
		p.slack = 0.0 if close else (0.33 if pulled else 1.0)
		if not close:
			p.part_at = clampf(float(p.get("part_at", 0.18)) + 0.061 * g.x, 0.068, 0.28)
		# A divisão da trança serpenteia discretamente à volta do
		# crânio. Os extremos ficam fixos junto ao couro e à amarra.
		if p.get("tx", "") == "braid" and not p.has("sweep") and not p.has("hook"):
			p.sweep = g.x * 0.049
			p.wave = 1 if g.w > 0.43 else 2
	if taper > 0:
		p.fd = taper
		p.sa = 0.09
		if taper >= 2:
			p.sd = minf(float(p.get("sd", 0.03)), 0.03)
	if tint > 0:
		p.dz = 0
		p.streak = 0.0 if tint == 1 else 0.92
		p.twine = 0
		p.ribbon = 0.0
		if tint > 1:
			var pigment: Color = FaceGen.HAIR_COLORS[[12, 18, 19, 20, 21][tint - 2]]
			p.tone = "#" + pigment.to_html(false)
			if p.has("bn") or p.get("tx", "") in ["braid", "braid_zig"]:
				p.twine = 2
			else:
				p.ribbon = float(base.get("ribbon", 0.31))
	return p


static func shape_for(style: int, cut: Dictionary) -> Dictionary:
	var shape := of(style)
	if is_same(cut, PortraitView.STYLE_P[style]):
		return shape
	var edited := shape.duplicate()
	if cut.has("growth"):
		var g: Vector4 = cut.growth
		var slack := float(cut.slack)
		edited.top = float(shape.top) * (1.0 + (0.24 * g.y + 0.087 * g.z) * slack)
		if float(shape.side) > 0.035:
			edited.side = float(shape.side) * (1.0 + (0.19 * g.y + 0.084 * absf(g.x)) * slack)
		edited.front = clampf(float(shape.front) * (1.0 + (g.w - 0.5) * 0.46 * slack), 0.0, 0.89)
		if cut.has("sweep"):
			edited.sweep = cut.sweep
			edited.wave = cut.get("wave",1)
	if cut.has("fd"):
		edited.fd = cut.fd
		edited.sa = float(cut.get("sa", 0.16))
		if int(cut.fd) >= 2:
			edited.side = minf(float(shape.side), 0.03)
	for field: String in ["dz", "streak", "twine"]:
		if cut.has(field):
			edited[field] = cut[field]
	return edited


## O retrato soma ao corte o tipo de fio e o volume da pessoa. O boneco 2D e o 3D usam a mesma conta,
## para a altura e o cacho serem iguais nas três vistas.
static func like_portrait(shape: Dictionary, cut: Dictionary, face: Dictionary) -> Dictionary:
	if bool(shape.bald) or bool(shape.buzz) or bool(shape.ridge) or bool(shape.strands) or int(shape.get("rows", 0)) > 0 \
			or int(shape.bun) != BUN_NONE or cut.get("bk", "") in ["afro", "afro_curl"] or not face.has("texture"):
		return shape
	var own: String = ["str", "wavy", "curl", "coil"][clampi(int(face.texture), 0, 3)]
	var tx := String(cut.get("tx", own))
	if not tx in ["str", "wavy", "curl", "coil"]:
		return shape
	var out := shape.duplicate()
	var vol := float(face.get("vol", 0.5)) * float(face.get("hair_volume", 1.0))
	var bounce: float = {"str": 0.06, "wavy": 0.091, "curl": 0.112, "coil": 0.093}[tx]
	var tp := (float(cut.get("tp", 0.08)) + 0.07) * (0.85 + vol * 0.3)
	tp += 0.72 * bounce * (1.0 - smoothstep(0.18, 0.355, tp)) * (0.48 + vol * 0.74)
	# O desenho do boneco ainda aumenta o alto em cerca de 15%. Quem tem medida de barbeiro já traz a altura certa.
	out.top = float(shape.top) * (0.88 + vol * 0.24) if cut.has("real") else maxf(float(shape.top), tp * 0.86)
	out.fiber = {"str": 0, "wavy": 1, "curl": 2, "coil": 3}[tx]
	if tx in ["curl", "coil"]:
		out.curly = true
	return out


## Duas mechas que se separam da risca e se abrem em direção à testa.
## A irregularidade acompanha o fio mesmo ao girar a cabeça.
static func ribbon_mask(x: float, depth: float, span: float) -> float:
	var axis := absf(x) - span * (1.29 - 0.65 * depth)
	var arc := axis + 0.052 * sin(6.2 * depth + 1.5 * x) + 0.019 * sin(12.0 * depth - x * 3.3)
	var striae := 0.71 + 0.18 * sin(arc * 153.0) + 0.11 * cos(arc * 229.0)
	var taper := smoothstep(0.05, 0.49, depth) * (1.0 - 0.84 * smoothstep(0.61, 1.02, depth))
	var core := 1.0 - smoothstep(0.015, 0.167, absf(arc))
	var fine := 1.0 - smoothstep(0.003, 0.091, absf(arc - 0.154))
	return striae * (core + fine * 0.36) * taper


static func of(style: int) -> Dictionary:
	if _cache.has(style):
		return _cache[style]
	var n := ""
	if style >= 0 and style < FaceGen.HAIR_STYLES.size():
		n = FaceGen.HAIR_STYLES[style].to_lower()
	var s := {"bald": false, "top": 0.1, "side": 0.07, "back": 0.0, "front": 0.12, "lift": 0.0, "bun": BUN_NONE, "strands": false, "ridge": false, "curly": false}
	if style == FaceGen.H_BALD or n.contains("careca"):
		s["bald"] = true
		s["top"] = 0.0
		s["side"] = 0.0
		s["front"] = 0.0
	elif _has(n, ["moicano", "hawk", "crista"]):
		s["ridge"] = true
		s["top"] = 0.42 if _has(n, ["alta", "espetado", "dreads"]) else 0.3
		s["side"] = 0.0
		s["back"] = 0.12
		s["curly"] = _has(n, ["cachead", "fro"])
	elif _has(n, ["puff"]):
		s["top"] = 0.05
		s["side"] = 0.04
		s["bun"] = BUN_PUFFS if n.contains("dois") else BUN_TOP
		s["curly"] = true
	elif _has(n, ["black power", "afro", "blowout", "armados", "esponja"]):
		s["curly"] = true
		if _has(n, ["gigante"]):
			s["top"] = 0.62
			s["side"] = 0.5
		elif _has(n, ["alto", "redondo"]) and not n.contains("degradê alto"):
			s["top"] = 0.46
			s["side"] = 0.34
		elif _has(n, ["curto", "baixo", "esponja"]):
			s["top"] = 0.16
			s["side"] = 0.11
		else:
			s["top"] = 0.32
			s["side"] = 0.26
		s["front"] = 0.3
	elif _has(n, ["nagô"]):
		s["top"] = 0.045
		s["side"] = 0.04
		s["front"] = 0.0
		if n.contains("coque baixo"):
			s["bun"] = BUN_LOW
		elif _has(n, ["rabo"]):
			s["bun"] = BUN_TAIL
	elif _has(n, ["boxeadoras", "trança única", "trança no meio", "duas tranças com"]):
		# Tranças embutidas: rente à cabeça, com o rabo da trança atrás (ou coque baixo)
		s["top"] = 0.06
		s["side"] = 0.04
		s["front"] = 0.0
		s["back"] = 0.0
		s["bun"] = BUN_LOW if n.contains("coque") else (BUN_NONE if n.contains("degradê") else BUN_TAIL)
	elif _has(n, ["dreads", "locs", "tranças", "braids", "twist", "freeform", "tufinhos"]):
		s["strands"] = true
		s["top"] = 0.13
		s["side"] = 0.11
		s["front"] = 0.25
		if _has(n, ["presos", "presas", "rabo", "coque"]):
			s["bun"] = BUN_TAIL if _has(n, ["rabo", "presos"]) else BUN_TOP
			s["back"] = 0.1
		elif _has(n, ["curto", "curtos", "freeform", "twist out", "tufinhos", "médios"]):
			s["back"] = 0.22
		elif n == "twists":
			s["back"] = 0.3
		else:
			s["back"] = 0.95
	elif _has(n, ["coque", "samurai"]):
		s["top"] = 0.05
		s["side"] = 0.05
		s["front"] = 0.0
		s["bun"] = BUN_LOW if n.contains("baixo") else BUN_TOP
		s["curly"] = n.contains("cachead")
	elif _has(n, ["rabo", "rabinho", "meio preso", "preso para trás"]):
		s["top"] = 0.06
		s["side"] = 0.06
		s["front"] = 0.0
		s["bun"] = BUN_TAIL
	elif _has(n, ["mullet"]):
		s["top"] = 0.13
		s["side"] = 0.06
		s["back"] = 0.6
		s["curly"] = _has(n, ["cachead", "cachos"])
	elif _has(n, ["longo", "longa", "ombro", "chanel"]):
		s["top"] = 0.12
		s["side"] = 0.13
		s["back"] = 0.6 if n.contains("chanel") else 1.0
		s["front"] = 0.5 if _has(n, ["franja"]) else 0.15
		s["curly"] = _has(n, ["cachead", "ondulado"])
	elif _has(n, ["surfista", "flow", "nuca", "wolf", "orelhas"]):
		s["top"] = 0.14
		s["side"] = 0.13
		s["back"] = 0.55
		s["front"] = 0.2
	elif _has(n, ["raspado", "máquina", "buzz", "militar", "waves", "rente", "crespo baixo", "crespo curto"]):
		s["top"] = 0.03
		s["side"] = 0.026
		s["front"] = 0.0
	elif _has(n, ["topete", "pompadour", "high top", "flat top", "arrepiado", "espetado", "blowout"]):
		s["top"] = 0.4 if _has(n, ["alto", "high top", "flat top", "volume"]) else 0.26
		s["side"] = 0.06
		s["lift"] = 0.0 if _has(n, ["high top", "flat top"]) else 1.0
		s["front"] = 0.0
		s["curly"] = n.contains("cachead")
	elif _has(n, ["cachead", "cachos", "cachinhos", "ondulado", "permanente", "crespo"]):
		s["curly"] = true
		s["top"] = 0.22
		s["side"] = 0.15
		s["front"] = 0.35
		if _has(n, ["curto"]):
			s["top"] = 0.14
			s["side"] = 0.09
		elif _has(n, ["médio", "médios", "soltos", "volumoso"]):
			s["back"] = 0.3
	elif _has(n, ["franja", "tigela", "cortina", "edgar", "césar", "crop", "meia-lua"]):
		s["top"] = 0.13
		s["side"] = 0.09
		s["front"] = 0.7
	elif _has(n, ["médio", "desarrumado", "bagunçado", "volumoso"]):
		s["top"] = 0.17
		s["side"] = 0.12
		s["back"] = 0.25
		s["front"] = 0.3
	elif _has(n, ["para trás", "molhado", "gel"]):
		s["top"] = 0.1
		s["side"] = 0.07
		s["front"] = 0.0
		s["back"] = 0.1
	_from_portrait(style, s)
	# Corte com medida de barbeiro: a altura é a do pente, em raios da cabeça (11,5 cm).
	var ruler: Dictionary = PortraitView.STYLE_P[style].get("real", {}) if style >= 0 and style < PortraitView.STYLE_P.size() else {}
	if not ruler.is_empty() and not bool(s.bald) and int(s.bun) == BUN_NONE and float(s.top) > 0.07:
		s.top = clampf(float(ruler.get("volume", 1.5)) / 11.5, 0.03, 0.56)
		s.side = minf(float(s.side), clampf(float(ruler.get("volume_lado", minf(1.2, float(ruler.get("lado", 1.0))))) / 11.5, 0.015, 0.34)) if not String(PortraitView.STYLE_P[style].get("bk", "")).begins_with("afro") else float(s.side)
	# Laterais raspadas ou em degradê: o cabelo fica só no alto.
	if _has(n, ["degradê", "fade", "undercut", "navalhad", "sidecut", "edgar"]) and float(s["side"]) > 0.0:
		s["side"] = maxf(0.015, float(s["side"]) * 0.28)
	elif _has(n, ["taper", "laterais curtas", "two block"]) and float(s["side"]) > 0.0:
		# Low taper: só a costeleta e a nuca vão rente; a lateral de cima continua
		s["side"] = maxf(0.02, float(s["side"]) * 0.55)
	_cut_of(style, n, s)
	_cache[style] = s
	return s


## Reflexo longitudinal de um feixe cilíndrico nas duas vistas. Tangente e luz
## usam a mesma orientação em cada vista. A cutícula desloca o segundo brilho.
static func strand_gloss(tangent: Vector2, key: Vector2, twist: float) -> float:
	var u := tangent.dot(key) + twist
	var band := maxf(0.0, 1.0 - u * u)
	var glint := maxf(0.0, 1.0 - 4.1 * (u + 0.18) * (u + 0.18))
	return 0.68 * pow(band, 4) + 0.32 * pow(glint, 6)


## 1.74: o corte como o barbeiro faz, para o boneco da luta desenhar degradê, máquina e raspado de
## verdade (antes todo cabelo curto era a mesma calota de borda dura, cara de capacete). Lê o mesmo
## penteado do retrato (`PortraitView.STYLE_P`):
## `fd` degradê (0 nenhum, 1 leve/taper, 2 médio-alto, 3 lateral raspada, 4 burst, 5 navalhado),
## `sa` o que sobra na lateral raspada, `op` cobertura do pelo curto, `buzz` máquina por igual (sem
## calota de fios), `lu` contorno marcado, `part` risca (1 penteada, 2 raspada), `flat` alto reto
## (flat top), `dz` parte tingida (1 o alto, 2 listra) na cor `dc`.
static func _cut_of(style: int, n: String, s: Dictionary) -> void:
	var p: Dictionary = {}
	if style >= 0 and style < PortraitView.STYLE_P.size():
		p = PortraitView.STYLE_P[style]
	var fd := int(p.get("fd", 0))
	if fd == 0 and _has(n, ["navalhad", "skin fade"]):
		fd = 5
	elif fd == 0 and _has(n, ["degradê", "fade"]):
		fd = 2
	s["fd"] = fd
	s["sa"] = float(p.get("sa", 0.16))
	s["op"] = float(p.get("op", 1.0))
	var tx := String(p.get("tx", ""))
	s["buzz"] = not bool(s["bald"]) and not bool(s["ridge"]) and int(s["bun"]) == BUN_NONE and not bool(s["strands"]) \
		and (tx == "dots" or _has(n, ["raspado", "máquina", "buzz"])) and float(s["top"]) <= 0.06
	s["lu"] = int(p.get("lu", 0)) == 1 or _has(n, ["contorno", "navalhad"])
	var fr := String(p.get("fr", ""))
	s["part"] = 2 if fr == "shaved_part" or n.contains("risco") or p.has("arc") else (1 if fr == "part" or n.contains("repartido") else 0)
	s["slashes"] = int(p.get("slashes", 0))
	s["razor"] = String(p.get("razor", ""))
	s["streak"] = float(p.get("streak", 0.0))
	s["twine"] = int(p.get("twine", 0))
	# A mesma receita do retrato vale inclusive para os primeiros cortes do catálogo.
	s["fiber"] = {"str": 0, "wavy": 1, "waves": 1, "curl": 2, "coil": 3, "locs": 3, "braid": 0, "braid_zig": 0}.get(tx, -1)
	s["rows"] = int(p.get("bn", 4 if tx == "braid_zig" else (8 if tx == "braid" else 0)))
	s["weave"] = tx == "braid_zig"
	s["crescent"] = fr == "halfmoon"
	s["sweep"] = float(p.get("sweep", 0.0))
	s["wave"] = int(p.get("wave", 1))
	s["fan"] = float(p.get("fan", 0.0))
	s["gap"] = float(p.get("gap", 0.0))
	s["hook"] = float(p.get("hook", 0.0))
	s["loop"] = float(p.get("loop", 0.0))
	s["waves"] = tx == "waves"
	# As ondas são vincos no cabelo curto escovado rente ao couro.
	# A lateral já faz o volume neste corte, inclusive no degradê.
	if tx == "waves":
		s.buzz = true
	s["flow"] = int(p.get("fl", -1))
	s["locks"] = int(p.get("locks", 0))
	var bk := String(p.get("bk", ""))
	s["puff"] = bk in ["puff", "puffs2"]
	if style >= FaceGen.SHAPED_HAIR:
		s.strands = false
		s.bun = BUN_NONE
		s.back = 0.0
	if tx != "":
		s.curly = tx in ["coil", "curl", "locs"]
	match bk:
		"bun_low":
			s.bun = BUN_LOW
		"bun", "knot", "dread_bun", "puff":
			s.bun = BUN_TOP
		"puffs2":
			s.bun = BUN_PUFFS
		"pony":
			s.bun = BUN_TAIL
		"mullet":
			s.back = 0.67
		"long", "curly_long":
			s.back = 1.3
		"long_short":
			s.back = 0.64
		"braids", "dreads":
			s.back = maxf(s.back, float(p.get("lk", 1.0)))
	if fr == "braid_locks" or bk in ["braids", "dreads"]:
		s.strands = true
		s.rows = 0
	elif int(s.rows) > 0:
		s.strands = false
		s.curly = false
		s.fiber = 0
		s.front = 0.0
		if bk == "":
			s.bun = BUN_NONE
			s.back = 1.0 if int(s.rows) <= 2 and float(p.get("tl", 1.0)) > 0.0 else 0.0
	elif int(s.bun) != BUN_NONE:
		s.strands = false
	# Corte em medida de barbeiro: o comprimento que cai atrás vem dos centímetros, não do nome.
	var fall := barber(style)
	if not fall.is_empty() and int(s.bun) == BUN_NONE and not bool(s.strands) and int(s.rows) == 0:
		s.back = clampf(maxf(float(fall.nuca), float(fall.lado) * 0.9) / 26.0, 0.2, 1.3)
	s["flat"] = _has(n, ["flat top", "high top"])
	s["dz"] = int(p.get("dz", 0))
	s["dc"] = Color(String(p.get("dc", "#E4D6AE")))


## Cabelo que cai: quantos centímetros na lateral, na nuca e na frente, onde a mecha solta começa em volta da cabeça
## (`de`, em radianos a partir do nariz: 0 a cabeça toda, 1,2 atrás da orelha, 2 só a nuca) e quanto ele arma.
## Vale o que o catálogo diz em `real`; o corte antigo entra pela família dele. {} para cabelo curto, preso ou trançado.
static func barber(style: int) -> Dictionary:
	if style < 0 or style >= PortraitView.STYLE_P.size():
		return {}
	var p: Dictionary = PortraitView.STYLE_P[style]
	var bk := String(p.get("bk", ""))
	if p.is_empty() or p.has("bn") or p.get("tx", "") in ["dots", "braid", "braid_zig", "locs", "waves"] or String(p.get("fr", "")) in ["braid_locks", "dutch"] \
			or bk in ["bun", "bun_low", "knot", "pony", "puff", "puffs2", "braids", "dreads", "dread_bun", "afro", "afro_curl"]:
		return {}
	var m: Dictionary = p.get("real", {})
	var out := {"lado": 0.0, "nuca": 0.0, "frente": 0.0, "de": 0.0, "volume": 1.8, "volume_lado": 1.2, "risca": 0.0, "franja": "", "camadas": 0.0, "onda": 0.0, "solta": 0.3, "orelha": false}
	if m.is_empty():
		var wavy: float = {"wavy": 42.0, "curl": 18.0, "coil": 10.0}.get(String(p.get("tx", "")), 0.0)
		out.onda = wavy
		out.volume = 1.0 + 8.0 * float(p.get("tp", 0.1))
		match bk:
			"long", "curly_long":
				out.merge({"lado": 28.0, "nuca": 30.0, "frente": 24.0}, true)
			"long_short":
				out.merge({"lado": 16.0, "nuca": 13.0, "frente": 15.0}, true)
			"mullet":
				out.merge({"lado": 2.0, "nuca": 13.0, "de": 1.9}, true)
			"rattail":
				out.merge({"lado": 1.0, "nuca": 12.0, "de": 2.86}, true)
			_:
				var sb := float(p.get("sb", 0.0))
				if sb < 0.12:
					return {}
				out.merge({"lado": 5.0 + 20.0 * sb, "nuca": 4.0 + 22.0 * sb, "frente": 8.0 + 14.0 * sb, "de": 1.2 if int(p.get("fl", -1)) == 0 else 0.0}, true)
		if String(p.get("fr", "")) in ["fringe", "crop", "edgar", "curl_fringe"]:
			out.franja = "cheia"
			out.frente = 7.5
		elif String(p.get("fr", "")) in ["part", "side_fringe", "side_fringe_long"]:
			out.risca = 0.16
		return out
	var top: Array = m.get("alto", [6.0, 6.0, 6.0])
	out.lado = float(m.get("lado", 1.0))
	out.nuca = float(m.get("nuca", 1.0))
	out.frente = float((m.get("franja", {}) as Dictionary).get("cm", top[0]))
	out.volume = float(m.get("volume", 1.8))
	out.volume_lado = float(m.get("volume_lado", 1.0))
	out.onda = float(m.get("cacho", 0.0))
	out.solta = float(m.get("desalinho", 0.3))
	out.orelha = m.get("orelha", "") == "atras"
	var steps: Array = m.get("camadas", [])
	out.camadas = float(steps[-1]) - float(steps[0]) if steps.size() > 1 else 0.0
	var bangs := String((m.get("franja", {}) as Dictionary).get("tipo", ""))
	out.franja = "" if bangs in ["", "cortina"] else ("lateral" if bangs == "lateral" else "cheia")
	out.risca = {"esquerda": 0.16, "direita": -0.16}.get(String((m.get("risca", {}) as Dictionary).get("lado", "")), 0.0)
	if bool(m.get("mullet", false)):
		out.de = 2.86 if bk == "rattail" else (2.45 if bool(m.get("crista", false)) else 1.9)
		return out if out.nuca >= 5.0 else {}
	if out.lado < 7.0 and bangs == "cortina" and float(top[0]) >= 9.0:
		# Cortina com a lateral rente: a mecha é a do alto, que se abre no meio e cai por cima do degradê.
		out.lado = float(top[1])
		out.nuca = (0.095 * float(top[2]) - 1.05) / 0.098
		return out
	if out.lado < 7.0:
		return {}
	if String(m.get("sentido", "")) == "tras":
		if out.lado >= 14.0:
			# Comprido para trás: a cabeça inteira coberta, com a mecha da frente passando por trás da orelha.
			out.orelha = true
		else:
			# Penteado para trás: o alto é o fio curto de sempre, e a mecha comprida sai de trás da orelha.
			out.de = 1.2
	return out


## Trança solta, twist e dread: comprimento (cm), grossura (mm) e se nasce só no alto (lateral raspada). {} para os outros.
static func cords(style: int) -> Dictionary:
	if style < 0 or style >= PortraitView.STYLE_P.size():
		return {}
	var p: Dictionary = PortraitView.STYLE_P[style]
	var bk := String(p.get("bk", ""))
	if p.is_empty() or bk in ["bun", "bun_low", "knot", "pony", "puff", "puffs2", "dread_bun"] or int(p.get("sp", 0)) == 4:
		return {}
	var top_only := int(p.get("fd", 0)) >= 2
	var m: Dictionary = p.get("real", {})
	if not m.is_empty():
		var b: Dictionary = m.get("tranca", {})
		if b.is_empty():
			if not bool(m.get("locs", false)):
				return {}
			var tall: Array = m.get("alto", [10.0])
			return {"cm": maxf(float(tall[0]), float(m.get("nuca", 0.0))), "mm": maxf(8.0, float(m.get("mecha", 9.0))), "alto": top_only, "tras": m.get("sentido", "") == "tras", "em_pe": m.get("sentido", "") == "cima"}
		if int(b.get("fileiras", 0)) > 0 or String(b.get("presa", "")) != "solta":
			return {}
		return {"cm": float(b.cm), "mm": float(b.mm), "alto": top_only, "tras": m.get("sentido", "") == "tras", "em_pe": m.get("sentido", "") == "cima"}
	var fr := String(p.get("fr", ""))
	var tp := float(p.get("tp", 0.15))
	if bk == "dreads":
		return {"cm": 34.0 * float(p.get("lk", 1.0)), "mm": 11.0, "alto": top_only, "tras": false, "em_pe": false}
	if bk == "braids":
		return {"cm": 30.0 * float(p.get("lk", 1.0)), "mm": 7.0, "alto": top_only, "tras": false, "em_pe": false}
	if fr == "braid_locks":
		return {"cm": 20.0 * float(p.get("lk", 1.0)) + 4.0, "mm": 10.0, "alto": top_only, "tras": false, "em_pe": false}
	if fr in ["locs_top", "twists"]:
		return {"cm": 30.0 * tp + (4.0 if fr == "locs_top" else 2.0), "mm": 11.0 if fr == "locs_top" else 8.0, "alto": top_only, "tras": false, "em_pe": tp < 0.18}
	return {}


## 1.48.0: o boneco usa as mesmas medidas do penteado do retrato (`PortraitView.STYLE_P`): volume
## no alto e nos lados, franja, topete e penteado para trás. O nome continua dizendo o que o
## retrato desenha à parte (coque, rabo, tranças, crista, black power).
static func _from_portrait(style: int, s: Dictionary) -> void:
	if bool(s["bald"]) or style < 0 or style >= PortraitView.STYLE_P.size():
		return
	var p: Dictionary = PortraitView.STYLE_P[style]
	if p.is_empty():
		return
	var tp := float(p.get("tp", 0.08))
	var sd := float(p.get("sd", 0.04))
	var thin: bool = String(p.get("tx", "")) in ["dots", "braid", "braid_zig", "waves"]
	var fr := String(p.get("fr", ""))
	var ridge := bool(s["ridge"])
	var big_afro := String(p.get("bk", "")) in ["afro", "afro_curl"]
	if not ridge and not big_afro and int(s["bun"]) == BUN_NONE:
		# Mesma conta da calota do retrato, em raios da cabeça (um pouco menor: o boneco é pequeno)
		var top := tp * 0.85 + (0.012 if thin else 0.03)
		var side := sd * 0.8 + (0.01 if thin else 0.025)
		s["top"] = lerpf(float(s["top"]), top, 0.75)
		s["side"] = lerpf(float(s["side"]), side, 0.75)
	if fr in ["quiff", "pomp"]:
		s["lift"] = 1.0
		s["top"] = maxf(float(s["top"]), tp * 0.85 + 0.1 * float(p.get("ph", 1.0)) + (0.06 if fr == "pomp" else 0.0))
		s["front"] = 0.0
	var hl := float(p.get("hl", 0.0))
	if hl >= 0.1 or fr in ["fringe", "crop", "curl_fringe", "side_fringe", "side_fringe_long", "curtain", "edgar"]:
		s["front"] = maxf(float(s["front"]), clampf(0.3 + hl * 2.0, 0.35, 0.85))
	elif int(p.get("fl", -1)) == 0 and fr == "":
		s["front"] = minf(float(s["front"]), 0.05) # penteado para trás: testa livre
	match int(p.get("fd", 0)):
		2, 4, 5:
			s["side"] = minf(float(s["side"]), 0.03)
		3:
			s["side"] = minf(float(s["side"]), 0.015)
		1:
			s["side"] = float(s["side"]) * 0.75
	if int(p.get("sp", 0)) == 3:
		s["curly"] = true


## Caminho lateral do trançado, em raios da cabeça. A crista do zigue-zague
## é arredondada para os fios não quebrarem na mudança de direção.
static func lane_shift(hs: Dictionary, t: float, across: float = 0.0) -> float:
	# O trançado em arco abre nas têmporas e converge na nuca.
	# A curva perde amplitude perto da risca para as fileiras não cruzarem.
	var loop := float(hs.get("loop", 0.0))
	if loop != 0.0:
		# A trança curva abre no parietal e afunila na nuca. As duas
		# metades permanecem separadas mesmo nas fileiras centrais.
		var arc := sin(PI * t) * (0.93 + 0.36 * cos(PI * t))
		var tip := float(hs.get("sweep", 0.0)) * sin(t * PI * int(hs.get("wave", 1)))
		return loop * arc * sin(across * 3.2) + tip
	var hook := float(hs.get("hook", 0.0))
	if hook != 0.0:
		return hook * sin(PI * t) * sin(2.9 * across) * (1.2 - 0.4 * t)
	if bool(hs.get("weave", false)) or hs.get("tx", "") == "braid_zig":
		return 0.062 * asin(0.94 * sin(t * TAU * 2.0))
	return float(hs.get("sweep", 0.0)) * sin(PI * t * int(hs.get("wave", 1)))


## O nome podia ocultar uma costeleta, bigode ou cavanhaque. A cobertura
## e o comprimento do próprio retrato determinam o recorte no perfil.
static func beard(i: int) -> int:
	if i <= 0 or i >= FaceGen.BEARD_PARTS.size():
		return BD_NONE
	if _bcache.has(i):
		return _bcache[i]
	var result := beard_profile(i)
	_bcache[i] = result
	return result


## Versão sem escrita no cache, também usada pela fila de retratos em threads.
static func beard_profile(i: int) -> int:
	if i <= 0 or i >= FaceGen.BEARD_PARTS.size():
		return BD_NONE
	var p: Dictionary = FaceGen.BEARD_PARTS[i]
	var k := BD_SHORT
	if p.has("kind"):
		k = int(p.kind)
	elif float(p.ch) <= 0.0 and float(p.sd) <= 0.0 and float(p.jw) < 0.5:
		k = BD_GOATEE if float(p.cn) > 0.0 or float(p.so) > 0.0 else BD_MUSTACHE
	elif int(p.tx) == 0:
		k = BD_STUBBLE
	elif float(p.ln) >= 0.28:
		k = BD_LONG
	elif float(p.ln) >= 0.1:
		k = BD_MEDIUM
	return k
