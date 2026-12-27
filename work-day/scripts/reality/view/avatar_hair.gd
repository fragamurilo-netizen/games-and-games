extends RefCounted
## Cabelos do criador: catálogo de penteados, ajustes (comprimento, volume, topo, raspado, cor em partes) e
## penteados feitos fio a fio (tranças, dreads, cachos, rabos, coques). O couro cabeludo e os cartões
## continuam em avatar_body.gd; aqui se decide como eles mudam e o que cresce por cima.
##
## Na aparência: cabelo = id do catálogo; cabelo_fx = {comp, volume, topo, lado, frizz: -1..1, raspa: "", tinta: "luzes"}.

const Bn = preload("res://scripts/actors/body/bones.gd")
const MO = preload("res://scripts/actors/body/mesh_out.gd")
const M_HAIR := 4
const M_CURLS := 15
const M_RUBBER := 11
const M_SHORT_HAIR := 9

## id: [nome, grupo, base (penteado do couro cabeludo), cartões ou null (usa os da base), ajustes, gerador]
const STYLES := {
	"careca": ["Careca", "Rente", "careca", null, {}, ""],
	"raspado": ["Raspado", "Rente", "raspado", null, {}, ""],
	"militar": ["Militar", "Rente", "militar", null, {}, ""],
	"degrade": ["Degradê", "Rente", "degrade", null, {}, ""],
	"black_baixo": ["Crespo rente", "Rente", "black", null, {"volume": -0.95}, ""],
	"curto": ["Curto", "Curto", "curto", null, {}, ""],
	"curto_fino": ["Curto penteado", "Curto", "curto", ["short02"], {}, ""],
	"curto_cheio": ["Curto cheio", "Curto", "curto", ["short01"], {"volume": 0.35}, ""],
	"curto_solto": ["Curto solto", "Curto", "curto", ["short04"], {}, ""],
	"social": ["Social", "Curto", "social", null, {}, ""],
	"risca_lateral": ["Risca lateral", "Curto", "risca_lateral", null, {}, ""],
	"topete": ["Topete", "Curto", "topete", null, {}, ""],
	"topete_alto": ["Topete alto", "Curto", "topete", ["short04"], {"topo": 0.85}, ""],
	"onda_moderna": ["Onda moderna", "Curto", "topete", ["hair_05"], {}, ""],
	"baguncado": ["Bagunçado", "Curto", "baguncado", null, {}, ""],
	"pixie": ["Pixie", "Curto", "pixie", null, {}, ""],
	"undercut": ["Undercut", "Curto", "topete", ["short04"], {"raspa": "lados", "topo": 0.35}, ""],
	"moicano": ["Moicano", "Curto", "topete", ["short01"], {"raspa": "moicano", "topo": 0.9}, ""],
	"moicano_crespo": ["Moicano crespo", "Crespo e cacheado", "black", ["afro01"], {"raspa": "moicano", "topo": 0.5}, ""],
	"mullet": ["Mullet", "Médio", "curto", ["short02", "@long01"], {"comp": -0.45}, ""],
	"chanel": ["Chanel com franja", "Médio", "chanel", null, {}, ""],
	"franja": ["Franja reta", "Médio", "franja", null, {}, ""],
	"medio": ["Médio", "Médio", "medio", null, {}, ""],
	"medio_curvo": ["Médio curvado", "Médio", "medio", ["bob_curvo"], {}, ""],
	"medio_bico": ["Médio de bico", "Médio", "medio", ["bob_invertido"], {}, ""],
	"medio_reto": ["Médio reto", "Médio", "medio", ["blunt_bob"], {}, ""],
	"repicado": ["Repicado", "Médio", "repicado", null, {}, ""],
	"long_bob": ["Long bob", "Médio", "longo", ["long01"], {"comp": -0.62}, ""],
	"lateral_raspada": ["Lateral raspada", "Longo", "longo", ["long01"], {"raspa": "esq", "comp": -0.2}, ""],
	"longo_medio": ["Longo até o ombro", "Longo", "longo", ["long01"], {"comp": -0.35}, ""],
	"longo": ["Longo", "Longo", "longo", null, {}, ""],
	"longo_muito": ["Longuíssimo", "Longo", "longo", ["long01"], {"comp": 0.7}, ""],
	"ondulado": ["Ondulado", "Longo", "ondulado", null, {}, ""],
	"ondulado_medio": ["Ondulado médio", "Médio", "ondulado", ["long01"], {"comp": -0.45, "volume": 0.3}, ""],
	"black": ["Black", "Crespo e cacheado", "black", null, {}, ""],
	"black_power": ["Black power", "Crespo e cacheado", "black", ["afro01"], {"volume": 1.0, "topo": 0.45}, ""],
	"black_quadrado": ["Black quadrado", "Crespo e cacheado", "black", ["afro01"], {"topo": 1.0, "raspa": "lados"}, ""],
	"cacheado": ["Cacheado", "Crespo e cacheado", "cacheado", null, {}, ""],
	"cacheado_curto": ["Cacheado curto", "Crespo e cacheado", "cacheado_curto", null, {}, ""],
	"cachos_definidos": ["Cachos definidos", "Crespo e cacheado", "puxado", null, {}, "cachos:0.13:0.0105:0.0052:150"],
	"cachos_longos": ["Cachos longos", "Crespo e cacheado", "puxado", null, {}, "cachos:0.30:0.0125:0.0058:135"],
	"crespo_definido": ["Crespo definido", "Crespo e cacheado", "puxado", null, {}, "mola:0.075:0.0065:0.0042:260"],
	"abacaxi": ["Abacaxi", "Crespo e cacheado", "puxado", null, {}, "abacaxi"],
	"puff_duplo": ["Dois puffs", "Crespo e cacheado", "puxado", null, {}, "puffs"],
	"twist": ["Twist curto", "Tranças e dreads", "puxado", null, {}, "trancinha:0.085:0.0058:120"],
	"box_braids": ["Box braids", "Tranças e dreads", "puxado", null, {}, "trancinha:0.32:0.0050:120"],
	"box_braids_longa": ["Box braids longas", "Tranças e dreads", "puxado", null, {}, "trancinha:0.52:0.0050:120"],
	"box_braids_chanel": ["Box braids no queixo", "Tranças e dreads", "puxado", null, {}, "trancinha:0.17:0.0050:125"],
	"box_braids_rabo": ["Box braids presas", "Tranças e dreads", "puxado", null, {}, "presas"],
	"dreads_curto": ["Dreads curtos", "Tranças e dreads", "puxado", null, {}, "dread:0.12:0.0075:74"],
	"dreads_longo": ["Dreads longos", "Tranças e dreads", "puxado", null, {}, "dread:0.36:0.0075:70"],
	"nago": ["Trança nagô", "Tranças e dreads", "raspado", null, {}, "nago:0.05"],
	"nago_longa": ["Nagô longa", "Tranças e dreads", "raspado", null, {}, "nago:0.30"],
	"boxeadora": ["Boxeadora", "Tranças e dreads", "puxado", null, {}, "boxeadora"],
	"trancas": ["Trança francesa", "Tranças e dreads", "trancas", null, {}, ""],
	"tranca_lateral": ["Trança lateral", "Tranças e dreads", "tranca_lateral", null, {}, ""],
	"tranca_unica": ["Trança nas costas", "Tranças e dreads", "puxado", null, {}, "tranca:baixo"],
	"tranca_alta": ["Trança alta", "Tranças e dreads", "puxado", null, {}, "tranca:alto"],
	"rabo": ["Rabo de cavalo", "Preso", "rabo", null, {}, ""],
	"rabo_alto": ["Rabo alto", "Preso", "puxado", null, {}, "rabo:alto:0.38"],
	"rabo_baixo": ["Rabo baixo", "Preso", "puxado", null, {}, "rabo:baixo:0.30"],
	"rabo_lateral": ["Rabo de lado", "Preso", "puxado", null, {}, "rabo:lado:0.30"],
	"rabo_cacheado": ["Rabo cacheado", "Preso", "puxado", null, {}, "rabo:alto:0.28:cacho"],
	"maria_chiquinha": ["Maria-chiquinha", "Preso", "puxado", null, {}, "chiquinha"],
	"maria_trancas": ["Chiquinhas trançadas", "Preso", "puxado", null, {}, "chiquinha:tranca"],
	"coque": ["Coque solto", "Preso", "puxado", [], {"soltura": 0.74}, "coque:solto"],
	"coque_alto": ["Coque alto", "Preso", "puxado", null, {}, "coque:alto"],
	"coque_baixo": ["Coque baixo", "Preso", "puxado", null, {}, "coque:baixo"],
	"dois_coques": ["Dois coques", "Preso", "puxado", null, {}, "coque:dois"],
	"camadas": ["Camadas longas", "Longo", "ondulado", ["long01"], {"comp": 0.18, "lado": 0.45, "onda": 0.72, "volume": 0.25}, ""],
	"ondas_praia": ["Ondas de praia", "Longo", "ondulado", ["long01"], {"comp": -0.24, "lado": -0.39, "onda": 0.95, "soltura": 0.88}, ""],
	"liso_repartido": ["Risca central", "Longo", "longo", ["long01"], {"comp": 0.36, "onda": 0.03, "soltura": 0.18, "densidade": 0.8}, ""],
	"chanel_lateral": ["Chanel lateral", "Médio", "medio", ["bob_invertido"], {"lado": -0.86, "onda": 0.25, "topo": 0.26}, ""],
	"clavicut": ["Na clavícula", "Médio", "medio", ["blunt_bob"], {"comp": 0.43, "lado": 0.37, "onda": 0.39}, ""],
	"bob_onda": ["Bob ondulado", "Médio", "medio", ["bob_curvo"], {"comp": -0.08, "onda": 0.96, "lado": -0.46, "soltura": 0.92}, ""],
	"topete_lateral": ["Topete lateral", "Curto", "risca_lateral", ["short02"], {"topo": 0.56, "lado": 0.68, "onda": 0.08}, ""],
	"corte_italiano": ["Italiano", "Curto", "social", ["short02"], {"comp": 0.17, "volume": 0.11, "lado": -0.46, "onda": 0.74}, ""],
	"curto_irregular": ["Curto texturizado", "Curto", "curto", ["short01"], {"topo": 0.26, "soltura": 0.85, "onda": 0.76, "frizz": 0.43}, ""],
	"cachos_degrade": ["Cachos em degradê", "Crespo e cacheado", "cacheado_curto", ["short02"], {"raspa": "lados", "volume": 0.16, "densidade": 0.91}, ""],
	"anelado": ["Anelado", "Crespo e cacheado", "cacheado", ["afro01"], {"topo": 0.24, "densidade": 0.81, "lado": -0.48}, ""],
	"crespo_medio": ["Crespo médio", "Crespo e cacheado", "black", ["afro01"], {"volume": -0.22, "topo": 0.22, "densidade": 1.0}, ""],
	"pixie_lateral": ["Pixie assimétrico", "Curto", "pixie", [], {"lado": 0.52, "topo": 0.18, "onda": 0.23}, ""],
	"slick_back": ["Penteado para trás", "Curto", "social", ["short02"], {"volume": -0.16, "topo": 0.29, "onda": 0.03, "soltura": 0.17, "brilho": 0.8}, ""],
	"crop_reto": ["French crop", "Curto", "militar", [], {"raspa": "lados", "volume": -0.3, "onda": 0.27}, ""],
	"bro_flow": ["Flow com ondas", "Médio", "curto", ["@bob01"], {"volume": 0.18, "topo": 0.48, "comp": -0.46, "onda": 0.72}, ""],
	"bob_frances": ["Bob francês", "Médio", "medio", ["blunt_bob"], {"comp": -0.26, "onda": 0.15, "volume": 0.09}, ""],
	"wolf_cut": ["Wolf cut", "Médio", "ondulado", ["long01"], {"comp": -0.48, "topo": 0.29, "onda": 0.72, "soltura": 0.84}, ""],
	"franja_cortina": ["Franja cortina", "Médio", "medio", ["bob_curvo"], {"comp": 0.42, "onda": 0.65, "volume": 0.22}, ""],
	"escova_longa": ["Escova longa", "Longo", "longo", ["long01"], {"comp": 0.45, "topo": 0.15, "brilho": 0.66, "onda": 0.23, "densidade": 0.86}, ""],
	"butterfly": ["Camadas borboleta", "Longo", "ondulado", ["long01"], {"comp": 0.14, "topo": 0.36, "onda": 0.82, "volume": 0.29, "lado": 0.17}, ""],
	"shag_cacheado": ["Shag cacheado", "Crespo e cacheado", "cacheado", ["afro01"], {"topo": 0.17, "onda": 0.96, "densidade": 0.75}, ""],
	"taper_cacheado": ["Taper cacheado", "Crespo e cacheado", "cacheado_curto", [], {"volume": 0.11, "topo": 0.45, "raspa": "lados", "onda": 0.89}, ""],
	"high_top": ["High top", "Crespo e cacheado", "black", ["afro01"], {"topo": 0.62, "raspa": "lados", "espessura": 0.68}, ""],
	"black_redondo": ["Black arredondado", "Crespo e cacheado", "black", ["afro01"], {"volume": 0.71, "topo": 0.49, "densidade": 0.91, "onda": 0.96}, ""],
	"burst_fade": ["Burst fade", "Crespo e cacheado", "cacheado_curto", [], {"volume": 0.14, "topo": 0.24, "densidade": 0.89, "onda": 0.95}, ""],
	"samurai": ["Samurai", "Preso", "puxado", null, {"raspa": "lados"}, "coque:samurai"],
}
const TINTS := {"luzes": "Luzes", "pontas": "Pontas", "raiz": "Raiz", "frente": "Mecha da frente", "metade": "Metade", "balayage": "Balayage", "contorno": "Moldura do rosto"}
const SHAVES := {"": "Nenhum", "lados": "Os dois lados", "esq": "Lado esquerdo", "dir": "Lado direito", "moicano": "Moicano"}
const HATS := {"": "Nada", "bone": "Boné", "bone_tras": "Boné para trás", "bucket": "Bucket", "gorro": "Gorro", "country": "Chapéu country", "palha": "Chapéu de palha", "bandana": "Bandana", "faixa": "Faixa", "turbante": "Turbante", "tiara": "Tiara", "flor": "Flor", "coroa": "Coroa de flores", "fone": "Fone de ouvido"}
const COVER := ["bone", "bone_tras", "bucket", "gorro", "country", "palha", "turbante"]


static func resolve(p: Dictionary) -> Dictionary:
	## Junta o catálogo com os ajustes da pessoa.
	var id := str(p.get("cabelo", "curto"))
	var st: Array = STYLES.get(id, [])
	var fx := {"id": id, "base": id, "cards": null, "gen": "", "comp": 0.0, "volume": 0.0, "topo": 0.0, "lado": 0.0, "frizz": 0.0, "raspa": "", "tinta": "luzes", "chapeu": str(p.get("cabeca", ""))}
	if not st.is_empty():
		fx["base"] = st[2]
		fx["cards"] = st[3]
		fx["gen"] = st[5]
		fx.merge(st[4], true)
	var own: Dictionary = p.get("cabelo_fx", {})
	for k: String in ["comp", "volume", "topo", "lado", "frizz"]:
		fx[k] = clampf(float(fx[k]) + float(own.get(k, 0.0)), -1.0, 1.4)
	var texture := str(p.get("textura", "liso"))
	var defaults := {"brilho": 0.46, "espessura": 0.48, "balanco": 0.58, "soltura": 0.49, "densidade": 0.6, "grisalho": 0.0,
		"onda": 0.83 if fx.base == "ondulado" else float({"liso": 0.06, "ondulado": 0.53, "cacheado": 0.84, "crespo": 0.96}.get(texture, 0.18))}
	for k: String in defaults:
		fx[k] = clampf(float(own.get(k, fx.get(k, defaults[k]))), 0.0, 1.0)
	for k: String in ["raspa", "tinta"]:
		if str(own.get(k, "")) != "":
			fx[k] = str(own[k])
	return fx


## Cor de um ponto do cabelo quando a tinta é por partes. y = altura em relação aos olhos.
static func tint(col: Color, streak: Color, fx: Dictionary, p: Vector3, J: Dictionary, along := -1.0) -> Color:
	var k := 0.0
	var d := p - (J.eye_center as Vector3)
	match str(fx.get("tinta", "luzes")):
		"pontas": k = along if along >= 0.0 else smoothstep(-0.03, -0.20, d.y)
		"raiz": k = 1.0 - (smoothstep(0.05, 0.35, along) if along >= 0.0 else smoothstep(0.09, 0.02, d.y))
		"frente": k = smoothstep(0.030, 0.046, d.x * float(J.part_side)) * smoothstep(-0.085, -0.045, d.z)
		"balayage":
			var shift := 0.063 * sin(138.0 * d.x + 43.0 * d.z) + 0.03 * sin(304.0 * d.x)
			var progress := clampf((0.066 - d.y) / 0.252, 0.0, 1.0)
			if along >= 0.0: progress = lerpf(progress, along, 0.37)
			k = smoothstep(0.27 + shift, 0.98 + shift, progress) * (0.77 + 0.18 * sin(308.0 * d.x + 51.0 * d.z))
		"contorno":
			var strand := smoothstep(-0.056, 0.0, d.z) * (1.0 - smoothstep(0.053, 0.094, d.y))
			k = strand * (0.73 + 0.21 * sin(211.0 * d.x)) * smoothstep(0.018, 0.044, absf(d.x))
		"metade": k = smoothstep(-0.003, 0.003, d.x)
		_: return col
	return Color(lerpf(col.r, streak.r, k), lerpf(col.g, streak.g, k), lerpf(col.b, streak.b, k), col.a)


## A região raspada: 1 dentro, 0 fora.
static func shaved(p: Vector3, J: Dictionary, fx: Dictionary) -> float:
	var r := str(fx.get("raspa", ""))
	var d := p - (J.eye_center as Vector3)
	if fx.id == "burst_fade" and r == "":
		var near_ear := Vector2(d.y + 0.013, (d.z + 0.065) * 0.81).length()
		return smoothstep(0.037, 0.06, absf(d.x)) * (1.0 - smoothstep(0.038, 0.056, near_ear))
	if r == "":
		return 0.0
	if r == "moicano":
		return smoothstep(0.026, 0.034, absf(d.x))
	var slope := smoothstep(0.019, 0.09, -d.z)
	var height := d.y + 0.006 * pow(slope - 0.5, 2) - 0.0022 * sin(114.0 * d.z)
	var side := smoothstep(0.048, 0.065, absf(d.x)) * (1.0 - smoothstep(0.039, 0.073, height))
	side = maxf(side, smoothstep(0.045, 0.055, -d.z - 0.10) * (1.0 - smoothstep(0.030, 0.045, d.y)))
	if r == "esq":
		return side if d.x > 0.0 else 0.0
	if r == "dir":
		return side if d.x < 0.0 else 0.0
	return side


## Um vértice de cartão fica? O cartão marcado com @ só vale atrás e abaixo da orelha (mullet).
static func keep(p: Vector3, J: Dictionary, fx: Dictionary, only_back: bool) -> bool:
	if only_back:
		var d := p - (J.eye_center as Vector3)
		return d.y < 0.004 and p.z < (J.head as Vector3).z - 0.012
	return shaved(p, J, fx) < 0.5


## Comprimento, volume, topo e lado aplicados num vértice de cartão.
static func shape(p: Vector3, J: Dictionary, fx: Dictionary) -> Vector3:
	var eye: Vector3 = J.eye_center
	var head: Vector3 = J.head
	var ear := eye.y - 0.012
	var comp := float(fx["comp"])
	if comp != 0.0 and p.y < ear:
		var k := 1.0 + comp * (0.95 if comp < 0.0 else 0.85)
		var fall := ear - p.y
		p.y = ear - fall * maxf(k, 0.12)
		if comp > 0.0:
			p.z -= 0.05 * comp * smoothstep(0.25, 0.6, fall * k)       # acompanha a curva das costas
	var vol := float(fx["volume"])
	var c := head + Vector3(0, 0.055, -0.01)
	if vol != 0.0:
		var out := Vector3(p.x - c.x, (p.y - c.y) * 0.8 if p.y > c.y else 0.0, p.z - c.z)
		var front := smoothstep(0.02, 0.10, p.z - head.z) * (1.0 - smoothstep(0.045, 0.085, p.y - eye.y))
		var r := out.length()
		if r > 0.02:
			var amt := (0.038 if vol > 0.0 else 0.030) * vol * smoothstep(-0.02, 0.03, r - 0.05) * (1.0 - front)
			p += out / r * maxf(amt, -(r - 0.098) if r > 0.098 else 0.0)
	var top := float(fx["topo"])
	if top != 0.0:
		var lift := smoothstep(0.055, 0.115, p.y - eye.y)
		p.y += 0.042 * top * lift
		if top > 0.0:
			p.z += 0.010 * top * lift * smoothstep(-0.06, 0.02, p.z - head.z)
	var sd := float(fx["lado"])
	if sd != 0.0:
		p.x += 0.016 * sd * smoothstep(0.03, 0.11, p.y - eye.y)
	var fz := float(fx["frizz"])
	if fz > 0.0:
		var n := sin(p.x * 311.0 + p.y * 97.0) * cos(p.z * 283.0 - p.y * 173.0)
		p += (p - c).normalized() * n * 0.006 * fz
	if str(fx["chapeu"]) in COVER:
		# debaixo do chapéu o cabelo achata contra a cabeça
		var band := eye.y + 0.040
		var out := p - (head + Vector3(0, 0.055, 0))
		var lim := 0.104
		var under := smoothstep(band - 0.012, band + 0.012, p.y)
		if out.length() > lim:
			p = p.lerp(p - out + out.normalized() * lim, under)
	return p


# ------------------------------------------------------------------ fio a fio

class Scalp:
	const AZ := 48
	const EL := 24
	var shell := PackedFloat32Array()
	func measure() -> void:
		shell.resize(AZ * (EL + 1))
		for sample: Array in roots:
			var v := (sample[0] as Vector3) - c
			var n := v.normalized()
			var az := atan2(n.x, n.z) * AZ / TAU
			var el := (asin(clampf(n.y, -1.0, 1.0)) / PI + 0.5) * EL
			for x in range(floori(az) - 1, floori(az) + 3):
				for y in range(maxi(0, floori(el) - 1), mini(EL + 1, floori(el) + 3)):
					var d := Vector2((az - x) * sqrt(maxf(0.0, 1.0 - n.y * n.y)), el - y)
					var index := posmod(x, AZ) + y * AZ
					shell[index] = maxf(shell[index], v.length() - 0.0019 * d.length_squared())
	func radius(dir: Vector3) -> float:
		var fallback := 1.0 / maxf(1.0, (dir / r).length())
		if shell.is_empty(): return fallback
		var x := atan2(dir.x, dir.z) * AZ / TAU
		var y := (asin(clampf(dir.y, -1.0, 1.0)) / PI + 0.5) * EL
		var i := posmod(floori(x), AZ)
		var j := (i + 1) % AZ
		var u := x - floorf(x)
		var row := clampi(floori(y), 0, EL - 1) * AZ
		var lo := lerpf(shell[row + i], shell[row + j], u)
		var hi := lerpf(shell[row + AZ + i], shell[row + AZ + j], u)
		var value := lerpf(lo, hi, y - floorf(y))
		return maxf(fallback - 0.004, value)
	func above(p: Vector3, gap: float) -> Vector3:
		var d := p - c
		if d.y < -0.047 or d.length_squared() < 0.001: return p
		var n := d.normalized()
		var missing := radius(n) + gap - d.length()
		return p + n * maxf(0.0, missing) * smoothstep(-0.047, -0.006, d.y)
	## O que a geração precisa saber da cabeça e do tronco desta pessoa.
	var roots: Array = []             # [ponto, normal]
	var c := Vector3.ZERO             # centro do crânio
	var r := Vector3(0.078, 0.10, 0.095)
	var eye := Vector3.ZERO
	var neck_y := 0.0
	var back: Dictionary = {}         # faixa de altura -> z das costas
	var front: Dictionary = {}
	var side: Dictionary = {}
	var rng := RandomNumberGenerator.new()

	func limits(y: float) -> Vector3:
		var k := int(floor(y / 0.03))
		return Vector3(back.get(k, -0.06), front.get(k, 0.09), side.get(k, 0.05))

	## Empurra um ponto para fora da cabeça, do pescoço e do tronco.
	func clear(p: Vector3, pad: float, behind: bool) -> Vector3:
		var q := (p - c) / (r + Vector3.ONE * pad)
		var l := q.length()
		if l < 1.0 and l > 0.001:
			p = c + q / l * (r + Vector3.ONE * pad)
		if p.y < neck_y + 0.05:
			var m := limits(p.y)
			if absf(p.x) < m.z:
				if behind:
					p.z = minf(p.z, m.x - pad)
				else:
					p.z = maxf(p.z, m.y + pad)
			elif absf(p.x) < m.z + pad and p.z > m.x and p.z < m.y:
				p.x = signf(p.x) * (m.z + pad)
		return p


static func scalp_of(P: PackedVector3Array, N: PackedVector3Array, verts: PackedInt32Array, dist: PackedFloat32Array, J: Dictionary, seed_v: int) -> Scalp:
	var s := Scalp.new()
	s.rng.seed = seed_v
	s.eye = J.eye_center
	s.neck_y = (J.neck as Vector3).y
	var lo := Vector3(INF, INF, INF)
	var hi := -lo
	for i in verts.size():
		var p := P[verts[i]]
		if dist[i] > 0.004:
			s.roots.append([p, N[verts[i]]])
			lo = lo.min(p)
			hi = hi.max(p)
		if p.y < s.neck_y + 0.06 and p.y > 0.6 and absf(p.x) < 0.22:
			var k := int(floor(p.y / 0.03))
			if absf(p.x) < 0.13:
				s.back[k] = minf(float(s.back.get(k, 9.0)), p.z)
				s.front[k] = maxf(float(s.front.get(k, -9.0)), p.z)
			s.side[k] = maxf(float(s.side.get(k, 0.0)), minf(absf(p.x), 0.19))
	if not s.roots.is_empty():
		s.c = Vector3(0, s.eye.y + 0.030, (lo.z + hi.z) * 0.5)
		s.r = Vector3((hi.x - lo.x) * 0.5, hi.y - s.c.y, (hi.z - lo.z) * 0.5)
		s.measure()
	return s


static func pick(s: Scalp, n: int, gap: float) -> Array:
	## Raízes espalhadas por igual: sorteia e recusa as que ficam perto demais.
	var out: Array = []
	var pool := s.roots.duplicate()
	for k in range(pool.size() - 1, 0, -1):
		var j := s.rng.randi_range(0, k)
		var t: Variant = pool[k]
		pool[k] = pool[j]
		pool[j] = t
	for q: Array in pool:
		var ok := true
		for o: Array in out:
			if (o[0] as Vector3).distance_squared_to(q[0]) < gap * gap:
				ok = false
				break
		if ok:
			out.append(q)
			if out.size() >= n:
				break
	return out


static func bones_at(y: float, s: Scalp) -> Array:
	## Perto da cabeça segue a cabeça; o que cai no ombro divide com o peito para não atravessar.
	var h := smoothstep(s.neck_y - 0.17, s.neck_y + 0.03, y)
	if h > 0.98:
		return [[Bn.CABECA, 1.0]]
	return [[Bn.CABECA, h * 0.75 + 0.05], [Bn.PEITO, 0.95 - h * 0.75]]


## Tubo ao longo de uma linha. form: 0 liso, 1 trança (gomos), 2 dread (irregular).
static func tube(o: MO, pts: PackedVector3Array, r0: float, r1: float, sides: int, col: Color, tip: Color, mat: int, s: Scalp, form := 0, u0 := 0.0) -> void:
	var n := pts.size()
	if n < 2:
		return
	if form == 1:
		sides = maxi(sides, 14 if r0 >= 0.004 else 10)
	if form == 1 and n > 2 and n < 33:
		var curve := PackedVector3Array([pts[0]])
		for i in n - 1:
			var count := clampi(ceili(pts[i].distance_to(pts[i + 1]) / maxf(0.0045, r0)), 1, 4)
			for j in range(1, count):
				curve.append(pts[i].cubic_interpolate(pts[i + 1], pts[maxi(i - 1, 0)], pts[mini(i + 2, n - 1)], float(j) / count))
			curve.append(pts[i + 1])
		pts = curve
		n = pts.size()
	var base := o.verts.size()
	var axis := Vector3.ZERO
	var run := 0.0
	for i in n:
		var d := (pts[mini(i + 1, n - 1)] - pts[maxi(i - 1, 0)]).normalized()
		if d.length_squared() < 0.5:
			d = Vector3.DOWN
		var x := axis.slide(d)
		if x.length_squared() < 0.01:
			x = d.cross(Vector3.BACK if absf(d.z) < 0.92 else Vector3.RIGHT)
		x = x.normalized()
		axis = x
		var y := x.cross(d).normalized()
		if i > 0:
			run += pts[i].distance_to(pts[i - 1])
		var t := float(i) / (n - 1)
		var rr := lerpf(r0, r1, t)
		if form == 1:
			rr *= 1.06 + 0.045 * sin(run / maxf(r0, 0.001) * 1.5 + u0)
		elif form == 2:
			rr *= 1.0 + 0.20 * sin(run * 190.0 + u0 * 37.0) * cos(run * 71.0 + u0)
		if form == 0 and mat in [M_HAIR, M_CURLS]:
			rr *= 1.0 - 0.64 * smoothstep(0.77, 1.0, t)
		elif form == 1:
			rr *= 1.0 - 0.34 * smoothstep(0.8, 0.99, t) - 0.125 * smoothstep(0.84, 0.87, t) * (1.0 - smoothstep(0.88, 0.91, t))
		if i == n - 1: rr *= 0.86 if form == 1 else 0.43
		var c := Color(lerpf(col.r, tip.r, t), lerpf(col.g, tip.g, t), lerpf(col.b, tip.b, t))
		var bw := bones_at(pts[i].y, s)
		for k in sides:
			var a := TAU * k / sides
			var nn := x * cos(a) + y * sin(a)
			var phase := run / maxf(r0, 0.001) * 1.64 + u0 * 1.25
			var crossing := phase + 1.95 * sin(a) * cos(a) * 2.0
			if form == 1:
				var groove := pow(0.5 + 0.5 * cos(crossing), 3.0)
				nn = (x * cos(a) * 1.12 + y * sin(a) * 0.87) * (1.03 - 0.21 * groove)
				nn += x * 0.15 * sin(phase * 0.5) + y * 0.08 * cos(phase)
			var shade := 1.0 if form == 0 else 0.86 + 0.14 * absf(sin(run / maxf(r0, 0.001) * 0.95 + a))
			shade *= (0.84 + 0.16 * smoothstep(0.0, 0.26, t)) * (0.93 + 0.07 * cos(a * 2.0 + u0 + 3.0 * t))
			var facing := nn.normalized()
			var weave := 0.0
			if form == 1:
				var ridge := sin(crossing)
				facing = (facing - d * 0.32 * ridge + (y * cos(a) - x * sin(a)) * 0.36 * ridge * cos(2.0 * a)).normalized()
				var band := smoothstep(0.84, 0.87, t) * (1.0 - smoothstep(0.89, 0.92, t))
				shade = (0.93 - 0.21 * cos(crossing) - 0.08 * cos(2.0 * crossing)) * (0.73 + 0.27 * smoothstep(0.0, 0.16, t)) * (1.0 - 0.66 * band)
				weave = 0.0035 * sin(phase + 2.0 * a)
			o.add(pts[i] + nn * rr, facing, Color(c.r * shade, c.g * shade, c.b * shade), mat, Vector2(u0 + a * r0 + weave, -run), bw)
	for i in n - 1:
		for k in sides:
			var a0 := base + i * sides + k
			var a1 := base + i * sides + (k + 1) % sides
			o.tri(a0, a1, a0 + sides, 3 if i % 2 == 0 or n < 8 else 1)
			o.tri(a1, a1 + sides, a0 + sides, 3 if i % 2 == 0 or n < 8 else 1)
	# ponta fechada
	var e := base + (n - 1) * sides
	for k in range(1, sides - 1):
		o.tri(e, e + k, e + k + 1, 1)
	var soft := 0.42 if form == 1 else (0.45 if r0 > 0.008 else 0.68)
	for i in range(base, o.verts.size()):
		var out := o.verts[i] - s.c
		out.y = maxf(out.y, -0.02)
		o.norms[i] = o.norms[i].lerp(out.normalized(), soft).normalized()


static func fall(s: Scalp, root: Vector3, n: Vector3, length: float, step: float, pad: float, spread: float, stiff: float, loft := 1.0) -> PackedVector3Array:
	## Queda de uma mecha: sai na direção da raiz, perde força e desce contornando cabeça e ombros.
	var pts := PackedVector3Array([root - n * 0.002, root + n * pad])
	var behind := root.z < s.c.z + 0.012
	var face := smoothstep(0.02, 0.06, root.z - s.c.z)
	var side := signf(root.x) if absf(root.x) > 0.004 else (1.0 if s.rng.randf() < 0.5 else -1.0)
	if loft < 1.0:
		# perto da raiz o fio deita no crânio e escorre para o lado e para trás, em vez de saltar para cima
		var hill := Vector3(side * 0.75, -0.55, -0.45 if behind or root.y > s.c.y + s.r.y * 0.55 else 0.15)
		hill = (hill - n * hill.dot(n)).normalized()
		n = (n * loft + hill * (1.0 - loft)).normalized()
	var dir := (n * 0.9 + Vector3(side * 0.35 * face, 0.12, -0.25 * (1.0 - face)) * 0.8).normalized()
	var jit := Vector3(s.rng.randf_range(-1, 1), 0, s.rng.randf_range(-1, 1)) * spread
	var run := 0.0
	while run < length:
		var k := clampf(run / maxf(stiff, 0.01), 0.0, 1.0)
		var want := Vector3(side * 0.55 * face * (1.0 - k * 0.6), -1.0, -0.10 if behind else 0.0) + jit
		dir = dir.lerp(want.normalized(), 0.18 + 0.42 * k).normalized()
		var p := s.clear(pts[-1] + dir * step, pad, behind)
		# nada cai na frente dos olhos: abre para o lado
		if p.z > s.c.z + 0.045 and p.y < s.eye.y + 0.055 and absf(p.x) < 0.064:
			p.x = side * lerpf(absf(p.x), 0.072, 0.55)
		pts.append(p)
		run += step
	return pts


static func grow(o: MO, s: Scalp, fx: Dictionary, lk: Dictionary, J: Dictionary) -> void:
	var gen := str(fx["gen"])
	if gen == "" or s.roots.is_empty():
		return
	var a := gen.split(":")
	var col: Color = lk["hair"]
	var streak: Color = lk["streaks"]
	var scale := 1.0 + float(fx["comp"]) * 0.6
	var fat := 1.0 + float(fx["volume"]) * 0.35
	var two := streak != col
	var covered: bool = str(fx["chapeu"]) in COVER
	var tone := func(p: Vector3, i: int) -> Array:
		## [cor na raiz, cor na ponta] desta mecha
		var base := col
		if two:
			match str(fx["tinta"]):
				"luzes":
					if i % 4 == 0:
						return [streak, streak]
				"pontas": return [col, streak]
				"balayage": return [col, col.lerp(streak, 0.56 + 0.32 * s.rng.randf())]
				"raiz": return [streak, col]
				_: base = tint(col, streak, fx, p, J)
		var v := 0.92 + 0.16 * s.rng.randf()
		return [Color(base.r * v, base.g * v, base.b * v), Color(base.r * v, base.g * v, base.b * v).lightened(0.04)]
	match a[0]:
		"trancinha", "dread":
			var len := float(a[1]) * scale
			var r := float(a[2]) * fat
			var ls := pick(s, int(a[3]), 0.0107 if a[0] == "trancinha" else 0.0165)
			for i in ls.size():
				var p: Vector3 = ls[i][0]
				if covered and p.y > s.eye.y + 0.055 or shaved(p, J, fx) > 0.5:
					continue
				var pts := fall(s, p, ls[i][1], len * s.rng.randf_range(0.91, 1.09), 0.019, r * 0.9, 0.05, 0.05, 0.12)
				for k in range(1, pts.size()):
					var u := float(k) / (pts.size() - 1)
					pts[k] += Vector3(sin(4.9 * u + i * 12.5), 0, cos(5.6 * u + i * 8.1)) * 0.006 * smoothstep(0.26, 1.0, u)
				var side := signf(p.x)
				var rear := p.z < s.c.z + 0.012
				for k in range(1, pts.size()):
					var q := pts[k]
					if q.y > s.neck_y + 0.054:
						if absf(q.x) > 0.02: side = signf(q.x)
						if q.z < s.c.z - 0.009: rear = true
					if q.y < s.eye.y + 0.02 and not rear:
						var w := 1.0 - smoothstep(s.eye.y - 0.066, s.eye.y + 0.02, q.y)
						q.x = side * maxf(absf(q.x), w * (s.r.x + 1.8 * r))
					pts[k] = s.clear(q, 1.32 * r, rear)
				for pass_i in 2:
					var old := pts.duplicate()
					for k in range(2, pts.size() - 1):
						pts[k] = old[k].lerp((old[k - 1] + old[k + 1]) * 0.5, 0.63)
				var c: Array = tone.call(p, i)
				tube(o, pts, r, r * (0.72 if a[0] == "trancinha" else 0.62), 6, c[0], c[1], M_HAIR if a[0] == "trancinha" else M_CURLS, s, 1 if a[0] == "trancinha" else 2, float(i))
		"cachos", "mola":
			var len := float(a[1]) * scale
			var amp := float(a[2]) * fat
			var r := float(a[3])
			var ls := pick(s, int(a[4]), 0.0112 if a[0] == "cachos" else 0.0086)
			for i in ls.size():
				var p: Vector3 = ls[i][0]
				if covered and p.y > s.eye.y + 0.055 or shaved(p, J, fx) > 0.5:
					continue
				var l := len * s.rng.randf_range(0.8, 1.12)
				var line: PackedVector3Array
				if a[0] == "mola":
					var n: Vector3 = (ls[i][1] as Vector3)
					var d := (n + Vector3(s.rng.randf_range(-0.3, 0.3), s.rng.randf_range(-0.35, 0.1), s.rng.randf_range(-0.3, 0.3))).normalized()
					line = PackedVector3Array()
					for k in 9:
						line.append(p + d * l * k / 8.0 + Vector3.DOWN * 0.012 * pow(k / 8.0, 2.0))
				else:
					line = fall(s, p + (ls[i][1] as Vector3) * 0.004, ls[i][1], l, 0.0095, amp * 0.8 + r, 0.10, 0.08, 0.38)
				var pts := PackedVector3Array()
				var ph := s.rng.randf() * TAU
				var sgn := 1.0 if s.rng.randf() < 0.5 else -1.0
				for k in line.size():
					var t := float(k) / maxi(line.size() - 1, 1)
					var g := amp * smoothstep(0.0, 0.25, t) * (1.0 - 0.25 * t)
					var ang := ph + sgn * k * (1.02 if a[0] == "cachos" else 1.35)
					pts.append(line[k] + Vector3(cos(ang), 0, sin(ang)) * g)
				var c: Array = tone.call(p, i)
				tube(o, pts, r * 1.1, r * 0.5, 5, c[0], c[1], M_CURLS, s, 0, float(i))
		"rabo":
			var at := _tie(s, a[1])
			_tail(o, s, at[0], at[1], float(a[2]) * scale, 0.026 * fat, tone, a.size() > 3, 46)
			_band(o, s, at[0], at[1], lk)
		"chiquinha":
			for sd: float in [1.0, -1.0]:
				var p := s.c + Vector3(sd * (s.r.x + 0.004), 0.018, -s.r.z * 0.38)
				var d := Vector3(sd * 0.9, 0.25, -0.35).normalized()
				if a.size() > 1:
					_plait(o, s, p, d, 0.27 * scale, 0.0125 * fat, tone)
				else:
					_tail(o, s, p, d, 0.25 * scale, 0.020 * fat, tone, false, 30)
				_band(o, s, p, d, lk)
		"tranca":
			var at := _tie(s, "alto" if a[1] == "alto" else "baixo")
			_plait(o, s, at[0], at[1], 0.42 * scale, 0.0165 * fat, tone)
			_band(o, s, at[0], at[1], lk)
		"boxeadora":
			for sd: float in [1.0, -1.0]:
				_cornrow(o, s, sd * 0.030, 0.0095 * fat, 0.27 * scale, tone, 0.012 * sd)
		"nago":
			for k in 9:
				var x := (k - 4) / 4.0
				_cornrow(o, s, x * s.r.x * 0.93, 0.0058 * fat, float(a[1]) * scale, tone, 0.0)
		"presas":
			var at := _tie(s, "alto")
			var ls := pick(s, 100, 0.0135)
			for i in ls.size():
				var p: Vector3 = ls[i][0]
				var pts := PackedVector3Array()
				for k in 7:
					var t := k / 6.0
					var q := p.lerp(at[0], t)
					var e := (q - s.c) / (s.r + Vector3.ONE * 0.005)
					if e.length() < 1.0:
						q = s.c + e.normalized() * (s.r + Vector3.ONE * 0.005)
					pts.append(q)
				var c: Array = tone.call(p, i)
				if s.rng.randf() < 0.55:
					var rest := fall(s, at[0] + (at[1] as Vector3) * 0.02 + Vector3(s.rng.randf_range(-1, 1), s.rng.randf_range(-1, 1), 0) * 0.015, at[1], 0.36 * scale * s.rng.randf_range(0.85, 1.05), 0.024, 0.008, 0.10, 0.06)
					pts.append_array(rest)
				tube(o, pts, 0.0048, 0.0036, 5, c[0], c[1], M_HAIR, s, 1, float(i))
			_band(o, s, at[0], at[1], lk)
		"coque":
			for q: Array in knot_sites(s, fx):
				_bun(o, s, q[0], ((q[0] as Vector3) - s.c).normalized(), float(q[1]) * 0.84, tone)
		"abacaxi":
			_puff(o, s, s.c + Vector3(0, s.r.y + 0.020, 0.012), 0.062 * fat, 170, tone, scale)
		"puffs":
			for sd: float in [1.0, -1.0]:
				_puff(o, s, s.c + Vector3(sd * (s.r.x * 0.80 + 0.012), s.r.y * 0.66 + 0.012, -0.012), 0.046 * fat, 105, tone, scale)


static func surface_strands(dst: MO, card: MO, j: Dictionary, seed_v: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_v, "fios", card.verts.size()])
	var eye: Vector3 = j.eye_center
	var curly: bool = j.hair_style in ["cacheado", "cacheado_curto", "black", "afro"]
	var step := maxi(1, card.verts.size() / 480)
	var num := 0
	for i in range(0, card.verts.size(), step):
		var start := card.verts[i]
		var n := card.norms[i]
		if n.z < -0.72 or n.y < -0.62 or start.distance_to(j.head) < 0.068: continue
		if start.z > eye.z - 0.066 and absf(start.x) < 0.087 and start.y < eye.y + 0.076: continue
		if start.z > eye.z and start.y < eye.y: continue
		if j.hair_style == "degrade" and start.y < eye.y + 0.054: continue
		var part := signf(start.x + 0.012 * float(j.part_side))
		var crown := smoothstep(0.025, 0.096, start.y - eye.y)
		var dir := Vector3(part * 0.65, 0.06, -0.88).lerp(Vector3.DOWN, 1.0 - crown).slide(n).normalized()
		if dir.length_squared() < 0.9: continue
		var width := dir.cross(n).normalized()
		for k in 2:
			var curve := rng.randf_range(-0.32, 0.32)
			var length := rng.randf_range(0.012, 0.032)
			var root := start + width * rng.randf_range(-0.002, 0.002) - n * 0.0012
			var height := rng.randf_range(0.0018, 0.0056)
			var radius := rng.randf_range(0.00006999999999999999, 0.00019)
			var col := card.cols[i].darkened(rng.randf_range(0.07, 0.39))
			if num % 6 == 0: col = col.lightened(0.085)
			var mask := 3 if num % 9 == 0 else 1 if num % 3 == 0 else 0
			var base := dst.verts.size()
			for q in 5:
				var t := q * 0.25
				var lift := height * sin(t * PI) - 0.003 * t
				var bend := t * t * curve + (0.17 * sin(t * TAU) if curly else 0.0)
				var c := root + (dir * t + width * bend) * length + n * lift
				var nor := (n + dir * (t - 0.5)).normalized()
				for sign_v in [-1, 1]:
					var pos: Vector3 = c + width * radius * sign_v * (1.0 - t * 0.93)
					var vi := dst.add(pos, nor, col, M_HAIR, Vector2(start.x + sign_v * radius, t * length), [[Bn.CABECA, 1.0]])
					dst.set_custom(vi, Color(sign_v, t, 1, curve), Color(j.hair_fx.brilho, j.hair_fx.espessura, 0.0, 0.0))
				if q == 0: continue
				var a := base + (q - 1) * 2
				dst.tri_n(a, a + 1, a + 2, n, mask)
				dst.tri_n(a + 1, a + 3, a + 2, n, mask)
			num += 1
		if num >= 880: break


static func _tie(s: Scalp, where: String) -> Array:
	match where:
		"alto": return [s.c + Vector3(0, s.r.y * 0.74, -s.r.z * 0.72 - 0.006), Vector3(0, 0.45, -0.9).normalized()]
		"lado": return [s.c + Vector3(s.r.x * 0.78, -0.028, -s.r.z * 0.55), Vector3(0.6, -0.1, -0.5).normalized()]
	return [s.c + Vector3(0, -0.040, -s.r.z - 0.004), Vector3(0, -0.25, -0.95).normalized()]


static func _tail(o: MO, s: Scalp, at: Vector3, dir: Vector3, len: float, r: float, tone: Callable, curly: bool, n: int) -> void:
	if not curly:
		# miolo do rabo: um corpo só, com a textura de fio correndo no comprimento, e fios soltos por cima
		var axis := fall(s, at, dir, len * 0.92, 0.016, r * 0.75, 0.0, 0.06)
		var c0: Array = tone.call(at, 1)
		_lock(o, s, axis, r, c0[0], c0[1])
		n = 26
	for i in n:
		var ang := s.rng.randf() * TAU
		var x := dir.cross(Vector3.UP).normalized()
		var y := x.cross(dir)
		var off := (x * cos(ang) + y * sin(ang)) * sqrt(s.rng.randf())
		var p := at + off * r * 0.45
		var line := fall(s, p, (dir + off * 0.35).normalized(), len * s.rng.randf_range(0.78, 1.04), 0.017 if not curly else 0.011, 0.007, 0.03, 0.055)
		if curly:
			var ph := s.rng.randf() * TAU
			for k in line.size():
				line[k] += Vector3(cos(ph + k * 0.95), 0, sin(ph + k * 0.95)) * 0.010 * smoothstep(0.0, 6.0, k)
		else:
			var bulge := off * r
			for k in line.size():
				line[k] += bulge * sin(PI * clampf(float(k) / maxi(line.size() - 1, 1) * 1.15, 0.0, 1.0)) * 0.55
		var c: Array = tone.call(p, i)
		tube(o, line, r * 0.15 if not curly else 0.0052, r * 0.03 if not curly else 0.0032, 5, c[0], c[1], M_CURLS if curly else M_HAIR, s, 0, float(i))


static func _lock(o: MO, s: Scalp, pts: PackedVector3Array, r: float, col: Color, tip: Color) -> void:
	## Mecha grossa e lisa: fina no elástico, cheia no meio, em pincel na ponta.
	var n := pts.size()
	if n < 3:
		return
	const SIDES := 16
	var base := o.verts.size()
	var run := 0.0
	for i in n:
		var d := (pts[mini(i + 1, n - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var x := d.cross(Vector3.BACK)
		x = (x if x.length() > 0.2 else d.cross(Vector3.RIGHT)).normalized()
		var y := x.cross(d).normalized()
		if i > 0:
			run += pts[i].distance_to(pts[i - 1])
		var t := float(i) / (n - 1)
		var rr := r * (0.42 + 0.58 * smoothstep(0.0, 0.22, t)) * (1.0 - 0.86 * smoothstep(0.55, 1.0, t))
		var bw := bones_at(pts[i].y, s)
		for k in SIDES:
			var a := TAU * k / SIDES
			var wob := 1.0 + 0.10 * sin(a * 3.0 + t * 5.0) + 0.05 * sin(a * 7.0 - t * 9.0)
			var nn := (x * cos(a) + y * sin(a)).normalized()
			o.add(pts[i] + nn * rr * wob, nn, col.lerp(tip, t), M_HAIR, Vector2(a * r * 1.4, -run), bw)
	for i in n - 1:
		for k in SIDES:
			var a0 := base + i * SIDES + k
			var a1 := base + i * SIDES + (k + 1) % SIDES
			o.tri(a0, a1, a0 + SIDES)
			o.tri(a1, a1 + SIDES, a0 + SIDES)


static func _plait(o: MO, s: Scalp, at: Vector3, dir: Vector3, len: float, r: float, tone: Callable) -> void:
	## Trança grossa de três pernas que se cruzam de verdade.
	var line := fall(s, at, dir, len, 0.0085, r * 1.7, 0.0, 0.05)
	var c: Array = tone.call(at, 1)
	for leg in 3:
		var pts := PackedVector3Array()
		for k in line.size():
			var t := float(k) / maxi(line.size() - 1, 1)
			var d := (line[mini(k + 1, line.size() - 1)] - line[maxi(k - 1, 0)]).normalized()
			var x := d.cross(Vector3.BACK).normalized()
			if x.length() < 0.5:
				x = Vector3.RIGHT
			var y := x.cross(d).normalized()
			var w := k * 0.62 + leg * TAU / 3.0
			var taper := 1.0 - 0.45 * t
			pts.append(line[k] + (x * sin(w) * 1.05 + y * sin(w * 2.0) * 0.42) * r * taper)
		tube(o, pts, r * 0.86, r * 0.46, 6, c[0], c[1], M_HAIR, s, 0, float(leg))
	# ponta solta abaixo do elástico
	var end := line[-1]
	for k in 9:
		var q := PackedVector3Array([end, end + Vector3(s.rng.randf_range(-0.006, 0.006), -0.022, s.rng.randf_range(-0.004, 0.004)), end + Vector3(s.rng.randf_range(-0.012, 0.012), -0.046, s.rng.randf_range(-0.006, 0.006))])
		tube(o, q, r * 0.30, r * 0.08, 4, c[1], c[1], M_HAIR, s, 0, float(k))


static func _cornrow(o: MO, s: Scalp, x0: float, r: float, tail: float, tone: Callable, drift: float) -> void:
	## Trança rente: da testa até a nuca, colada no crânio, e o resto solto.
	var pts := PackedVector3Array()
	var rx := clampf(x0 / s.r.x, -0.96, 0.96)
	var ring := sqrt(1.0 - rx * rx)
	for k in 26:
		var t := k / 25.0
		var a := lerpf(0.62, PI + 0.42, t)              # 0 = frente, PI/2 = topo, PI = trás
		var x := rx + drift * 6.0 * t
		pts.append(s.c + Vector3(x * s.r.x, sin(a) * ring * s.r.y, cos(a) * ring * s.r.z) * 1.012 + Vector3(0, 0, 0))
	var c: Array = tone.call(pts[4], absi(int(x0 * 1000.0)))
	if tail > 0.02:
		var out := (pts[-1] - pts[-2]).normalized()
		var rest := fall(s, pts[-1], (out + Vector3(0, -0.4, -0.3)).normalized(), tail, 0.020, r * 1.2, 0.02, 0.05)
		for k in range(1, rest.size()):
			pts.append(rest[k])
	tube(o, pts, r, r * 0.75, 6, c[0], c[1], M_HAIR, s, 1, x0 * 40.0)


static func knot_sites(s: Scalp, fx: Dictionary) -> Array:
	var out := []
	var kind := str(fx.gen).get_slice(":", 1)
	var axis := Vector3(0, 0.82, -0.64)
	var radius := 0.037
	match kind:
		"alto": axis = Vector3(0, 1, -0.26)
		"baixo": axis = Vector3(0, -0.39, -1)
		"samurai": radius = 0.026
		"dois": radius = 0.027
		"solto":
			axis = Vector3(0.075, 0.37, -1)
			radius = 0.041
	radius *= clampf(1.0 + 0.23 * fx.volume + 0.11 * fx.comp, 0.76, 1.36)
	for side: int in ([-1, 1] if kind == "dois" else [0]):
		var n := Vector3(side * 0.74, 0.86, -0.23).normalized() if side else axis.normalized()
		var center := s.c + n * (s.radius(n) + 0.36 * radius)
		out.append([center, radius])
	return out


static func _bun(o: MO, s: Scalp, at: Vector3, up: Vector3, r: float, tone: Callable) -> void:
	## Coque: mechas grossas enroladas numa bola achatada.
	var x := up.cross(Vector3.BACK if absf(up.z) < 0.9 else Vector3.UP).normalized()
	var y := up.cross(x).normalized()
	for i in 11:
		var pts := PackedVector3Array()
		var ph := TAU * i / 11.0
		for k in 22:
			var t := k / 21.0
			var a := ph + t * TAU * 1.15
			var lat := lerpf(-0.75, 1.05, t)
			var rr := cos(clampf(lat, -1.2, 1.2)) * r
			pts.append(at + (x * cos(a) + y * sin(a)) * rr + up * sin(lat) * r * 0.78)
		var c: Array = tone.call(at, i)
		tube(o, pts, r * 0.32, r * 0.21, 7, c[0], c[1], M_HAIR, s, 0, float(i))


static func _puff(o: MO, s: Scalp, at: Vector3, r: float, n: int, tone: Callable, scale: float) -> void:
	## Volume crespo preso: um miolo escuro com textura de cacho e molinhas finas saindo por toda a volta.
	var up := (at - s.c).normalized()
	var core: Array = tone.call(at, 1)
	_ballx(o, at, r * scale * 0.90, (core[0] as Color).darkened(0.18), M_CURLS)
	for i in n * 2:
		var d := Vector3(s.rng.randfn(), s.rng.randfn(), s.rng.randfn()).normalized()
		if d.dot(up) < -0.35:
			d = d.bounce(up)
		var ph := s.rng.randf() * TAU
		var side := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
		var up2 := side.cross(d)
		# cada molinha deita um pouco na superfície antes de sair
		var lean := (side * s.rng.randf_range(-1, 1) + up2 * s.rng.randf_range(-1, 1)) * 0.55
		var pts := PackedVector3Array()
		for k in 13:
			var t := k / 12.0
			pts.append(at + (d + lean * t).normalized() * r * scale * (0.74 + 0.42 * t) + (side * cos(ph + k * 0.95) + up2 * sin(ph + k * 0.95)) * 0.0042)
		var c: Array = tone.call(at + d * r, i)
		tube(o, pts, 0.0030, 0.0020, 4, c[0], c[1], M_CURLS, s, 0, float(i))


static func _ballx(o: MO, c: Vector3, r: float, col: Color, mat: int) -> void:
	_blobx(o, c, Vector3.ONE * r, col, mat)


static func _band(o: MO, s: Scalp, at: Vector3, dir: Vector3, lk: Dictionary) -> void:
	## Elástico na cor do acessório.
	var x := dir.cross(Vector3.UP).normalized()
	if x.length() < 0.5:
		x = Vector3.RIGHT
	var y := x.cross(dir)
	var pts := PackedVector3Array()
	for k in 11:
		var a := TAU * k / 10.0
		pts.append(at + dir * 0.006 + (x * cos(a) + y * sin(a)) * 0.0145)
	var c: Color = lk.get("band_col", Color(0.08, 0.08, 0.09))
	tube(o, pts, 0.0046, 0.0046, 6, c, c, M_RUBBER, s)


# ------------------------------------------------------------------ chapéus e enfeites

static func headwear(o: MO, s: Scalp, fx: Dictionary, col: Color, col2: Color, H: float) -> void:
	var id := str(fx["chapeu"])
	if id == "" or s.roots.is_empty():
		return
	var hb := [[Bn.CABECA, 1.0]]
	var pad := 0.012
	var c := s.c
	var R := s.r + Vector3.ONE * pad
	const CLOTH := 7
	const KNIT := 1
	match id:
		"bone", "bone_tras":
			var f := 1.0 if id == "bone" else -1.0
			_dome(o, c + Vector3(0, 0.018, 0), R * Vector3(1.0, 0.98, 1.0), 0.0, col, CLOTH, 0.0)
			_visor(o, c + Vector3(0, 0.024, f * (R.z - 0.006)), 0.074, 0.070, f, col2)
			_ball(o, c + Vector3(0, 0.018 + R.y * 0.98, 0), 0.006, col2, CLOTH)
		"bucket":
			_dome(o, c + Vector3(0, 0.014, 0.003), R * Vector3(1.07, 1.0, 1.10), 0.35, col, CLOTH, 0.0)
			_brim(o, c + Vector3(0, 0.016, 0.003), R * Vector3(1.07, 1.0, 1.10), 0.050, -0.030, col, CLOTH, 0.0)
		"gorro":
			_dome(o, c + Vector3(0, 0.010, -0.004), R * Vector3(1.02, 1.12, 1.03), 0.0, col, KNIT, 0.0)
			_ring(o, c + Vector3(0, 0.014, -0.004), Vector2(R.x + 0.005, R.z + 0.006), 0.017, 0.006, col2, KNIT)
		"country", "palha":
			var mat := 3 if id == "country" else CLOTH
			_dome(o, c + Vector3(0, 0.024, 0), R * Vector3(0.98, 1.10, 1.02), 0.45, col, mat, 0.016 if id == "country" else 0.006)
			_brim(o, c + Vector3(0, 0.026, 0), R, 0.085 if id == "country" else 0.095, 0.0, col, mat, 0.034 if id == "country" else 0.006)
			_ring(o, c + Vector3(0, 0.034, 0), Vector2(R.x + 0.002, R.z + 0.003), 0.0075, 0.003, col2, 3)
		"turbante":
			for k in 9:
				var pts := PackedVector3Array()
				var tilt := lerpf(-0.45, 0.45, k / 8.0)
				for q in 21:
					var a := TAU * q / 20.0
					var y := 0.024 + 0.0085 * k + sin(a + tilt * 3.0) * 0.016 + cos(a) * tilt * 0.03
					var g := sqrt(maxf(0.12, 1.0 - pow(maxf(y, 0.0) / (R.y * 1.18), 2.0)))
					pts.append(c + Vector3(sin(a) * (R.x + 0.010) * g, y, cos(a) * (R.z + 0.010) * g))
				tube(o, pts, 0.0155, 0.0155, 8, col if k % 3 != 1 else col2, col if k % 3 != 1 else col2, CLOTH, s)
			_dome(o, c + Vector3(0, 0.022, 0), R * Vector3(1.09, 1.16, 1.09), 0.0, col, CLOTH, 0.0)
			_ball(o, c + Vector3(0, 0.078, R.z * 0.80), 0.020, col2, CLOTH)
		"bandana":
			_ring(o, c + Vector3(0, 0.046, 0), Vector2(R.x - 0.003, R.z - 0.003), 0.024, 0.003, col, CLOTH, 0.012)
			for sd: float in [1.0, -1.0]:
				tube(o, PackedVector3Array([c + Vector3(0, 0.012, -R.z), c + Vector3(sd * 0.016, -0.018, -R.z - 0.014), c + Vector3(sd * 0.026, -0.062, -R.z - 0.010)]), 0.0085, 0.004, 5, col, col2, CLOTH, s)
			_ball(o, c + Vector3(0, 0.014, -R.z - 0.004), 0.011, col, CLOTH)
		"faixa":
			_ring(o, c + Vector3(0, 0.052, 0), Vector2(R.x - 0.004, R.z - 0.004), 0.0135, 0.003, col, KNIT, 0.010)
		"tiara":
			_arc(o, s, R, -0.004, 0.0042, col, 6)
		"flor":
			_flower(o, c + Vector3(R.x * 0.94, 0.030, 0.034), Vector3(0.9, 0.2, 0.4).normalized(), 0.022, col, col2)
		"coroa":
			_arc(o, s, R, 0.018, 0.0036, Color(0.16, 0.30, 0.13), 7)
			for k in 9:
				var a := lerpf(-1.32, 1.32, k / 8.0)
				var d := Vector3(sin(a) * R.x, cos(a) * R.y, 0.018)
				_flower(o, c + d * 1.02, d.normalized(), 0.0135 + 0.003 * (k % 3), col if k % 2 == 0 else col2, Color(0.95, 0.78, 0.25))
		"fone":
			_arc(o, s, R + Vector3.ONE * 0.008, -0.006, 0.0055, col, M_RUBBER)
			for sd: float in [1.0, -1.0]:
				var at := c + Vector3(sd * (R.x + 0.010), -0.024, -0.010)
				_blobx(o, at, Vector3(0.013, 0.033, 0.028), col, M_RUBBER)
				_blobx(o, at + Vector3(sd * 0.010, 0, 0), Vector3(0.005, 0.022, 0.019), col2, 6)
	var _unused := [hb, H]


static func _dome(o: MO, c: Vector3, R: Vector3, flat: float, col: Color, mat: int, dent: float) -> void:
	## Copa do chapéu: meia esfera, mais reta quando flat sobe; dent faz o vinco do chapéu country.
	var base := o.verts.size()
	const RINGS := 9
	const SEG := 28
	for i in RINGS + 1:
		var t := float(i) / RINGS
		var a := t * PI * 0.5
		var h := lerpf(sin(a), minf(1.0, t * 1.55), flat)
		var w := lerpf(cos(a), 1.0 - 0.16 * t if t < 0.75 else (1.0 - 0.12) * (1.0 - (t - 0.75) / 0.25), flat)
		for k in SEG:
			var b := TAU * k / SEG
			var p := Vector3(sin(b) * R.x * w, h * R.y, cos(b) * R.z * w)
			p.y -= dent * exp(-pow(p.x / 0.020, 2.0)) * smoothstep(0.55, 0.95, h)
			o.add(c + p, Vector3(p.x / R.x, h * 0.9 + 0.05, p.z / R.z), col, mat, Vector2(b * 0.09, -h * 0.12), [[Bn.CABECA, 1.0]], true)
	for i in RINGS:
		for k in SEG:
			var a0 := base + i * SEG + k
			var a1 := base + i * SEG + (k + 1) % SEG
			o.tri(a0, a1, a0 + SEG)
			o.tri(a1, a1 + SEG, a0 + SEG)


static func _sheet(o: MO, top: PackedVector3Array, cols: int, thick: float, col: Color, mat: int) -> void:
	## Lâmina com frente e verso a partir de uma grade de pontos.
	var rows := int(top.size() / float(cols))
	for face: int in [0, 1]:
		var base := o.verts.size()
		for i in top.size():
			o.add(top[i] - Vector3(0, thick * face, 0), Vector3.UP if face == 0 else Vector3.DOWN, col if face == 0 else col.darkened(0.25), mat, Vector2(top[i].x, top[i].z), [[Bn.CABECA, 1.0]], true)
		for i in rows - 1:
			for k in cols - 1:
				var a := base + i * cols + k
				o.tri(a, a + 1, a + cols)
				o.tri(a + 1, a + cols + 1, a + cols)


static func _visor(o: MO, at: Vector3, half: float, depth: float, f: float, col: Color) -> void:
	var g := PackedVector3Array()
	for i in 7:
		for k in 15:
			var u := (k / 14.0) * 2.0 - 1.0
			var v := i / 6.0
			var edge := sqrt(maxf(0.0, 1.0 - u * u * 0.92))
			g.append(at + Vector3(u * half, -0.016 * u * u - 0.012 * v, f * (v * depth * edge - 0.030 * u * u)))
	_sheet(o, g, 15, 0.003, col, 7)


static func _brim(o: MO, c: Vector3, R: Vector3, width: float, drop: float, col: Color, mat: int, curl: float) -> void:
	var g := PackedVector3Array()
	for i in 6:
		for k in 41:
			var a := TAU * k / 40.0
			var v := i / 5.0
			var y := drop * v + curl * pow(v, 1.6) * pow(absf(sin(a)), 2.0) - 0.006 * v * absf(cos(a))
			g.append(c + Vector3(sin(a) * (R.x + width * v), y, cos(a) * (R.z + width * v)))
	_sheet(o, g, 41, 0.0028, col, mat)


static func _ring(o: MO, c: Vector3, r: Vector2, half: float, thick: float, col: Color, mat: int, tilt := 0.0) -> void:
	var base := o.verts.size()
	const SEG := 32
	for i in 4:
		for k in SEG:
			var a := TAU * k / SEG
			var y: float = [-half, -half * 0.5, half * 0.5, half][i]
			var g: float = [0.0, thick, thick, 0.0][i]
			var n := Vector3(sin(a), y / half * 0.3, cos(a))
			o.add(c + Vector3(sin(a) * (r.x + g), y + tilt * cos(a), cos(a) * (r.y + g)), n, col, mat, Vector2(a * 0.09, y), [[Bn.CABECA, 1.0]], true)
	for i in 3:
		for k in SEG:
			var a0 := base + i * SEG + k
			var a1 := base + i * SEG + (k + 1) % SEG
			o.tri(a0, a1, a0 + SEG)
			o.tri(a1, a1 + SEG, a0 + SEG)


static func _arc(o: MO, s: Scalp, R: Vector3, z: float, r: float, col: Color, mat: int) -> void:
	var pts := PackedVector3Array()
	for k in 19:
		var a := lerpf(-1.65, 1.65, k / 18.0)
		pts.append(s.c + Vector3(sin(a) * R.x, cos(a) * R.y, z))
	tube(o, pts, r, r * 2.2, 7, col, col, mat, s)


static func _flower(o: MO, at: Vector3, n: Vector3, r: float, col: Color, mid: Color) -> void:
	var x := n.cross(Vector3.UP).normalized()
	var y := x.cross(n)
	for k in 6:
		var a := TAU * k / 6.0
		var d := x * cos(a) + y * sin(a)
		_blobx(o, at + d * r * 0.55 + n * 0.002, Vector3.ONE * r * 0.48, col.lightened(0.05 * (k % 2)), 7)
	_blobx(o, at + n * r * 0.30, Vector3.ONE * r * 0.30, mid, 7)


static func _ball(o: MO, c: Vector3, r: float, col: Color, mat: int) -> void:
	_blobx(o, c, Vector3.ONE * r, col, mat)


static func _blobx(o: MO, c: Vector3, r: Vector3, col: Color, mat: int) -> void:
	var base := o.verts.size()
	const RI := 6
	const SG := 12
	for i in RI + 1:
		var a := PI * i / RI
		for k in SG:
			var b := TAU * k / SG
			var n := Vector3(sin(a) * cos(b), cos(a), sin(a) * sin(b))
			o.add(c + n * r, n / r.max(Vector3.ONE * 0.0001), col, mat, Vector2(b * 0.02, a * 0.02), [[Bn.CABECA, 1.0]])
	for i in RI:
		for k in SG:
			var a0 := base + i * SG + k
			var a1 := base + i * SG + (k + 1) % SG
			o.tri(a0, a1, a0 + SG)
			o.tri(a1, a1 + SG, a0 + SG)


static func soften_crown(points: PackedVector3Array, pv: Array, tri: Array, weights: Array, eye_y: float, long_cut := false) -> void:
	var sums := PackedVector3Array()
	var count := PackedInt32Array()
	sums.resize(points.size())
	count.resize(points.size())
	for t in range(0, tri.size(), 3):
		var a := int(pv[int(tri[t])])
		var b := int(pv[int(tri[t + 1])])
		var c := int(pv[int(tri[t + 2])])
		if weights[a] == null or weights[b] == null or weights[c] == null: continue
		sums[a] += points[b] + points[c]
		sums[b] += points[c] + points[a]
		sums[c] += points[a] + points[b]
		count[a] += 2
		count[b] += 2
		count[c] += 2
	for i in points.size():
		if count[i] < 4: continue
		if points[i].y <= eye_y + 0.036:
			if long_cut:
				var move := (sums[i] / float(count[i]) - points[i]).limit_length(0.009)
				points[i] += move * Vector3(0.74, 0.24, 0.73)
			continue
		var strength := smoothstep(0.036, 0.089, points[i].y - eye_y)
		var shift := (sums[i] / float(count[i]) - points[i]) * 0.41
		points[i] += strength * shift.limit_length(0.004)


static func beard_fibers(o: MO, detail: Dictionary, mouth: Vector3, look: Dictionary, age: float) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([look.badge_code, "penugem"])
	var ids: PackedInt32Array = detail.triangles
	var tint: Color = look.beard_col
	var gray := maxf(smoothstep(36.0, 79.0, age) * 0.54, float(look.fx.grisalho) * 0.78)
	var coverage := lerpf(81000.0, 213000.0, look.beard_density)
	var count := 0
	for t in range(0, ids.size(), 3):
		var a := ids[t]
		var b := ids[t + 1]
		var c := ids[t + 2]
		var u := o.verts[b] - o.verts[a]
		var v := o.verts[c] - o.verts[a]
		var area := 0.5 * u.cross(v).length()
		var samples := mini(14, floori(area * coverage + rng.randf()))
		for i in samples:
			var x := rng.randf()
			var y := rng.randf()
			if x + y > 1.0:
				x = 1.0 - x
				y = 1.0 - y
			var w := 1.0 - x - y
			var dose := o.lay_top[a * 4] * w + o.lay_top[b * 4] * x + o.lay_top[c * 4] * y
			var lip := o.lay_top[a * 4 + 1] * w + o.lay_top[b * 4 + 1] * x + o.lay_top[c * 4 + 1] * y
			if lip > 0.06 or dose < 0.03 or rng.randf() > sqrt(dose): continue
			var n := (o.norms[a] * w + o.norms[b] * x + o.norms[c] * y).normalized()
			var root := o.verts[a] + u * x + v * y + n * 0.00006999999999999999
			var p := root - mouth
			var upper := p.y > -0.003 and absf(p.x) < 0.03
			var sweep := 0.86 if upper else -0.34
			var line := Vector3(signf(p.x) * sweep + rng.randf_range(-0.24, 0.24), -1.0, -0.14).slide(n).normalized()
			var across := n.cross(line)
			if across.length_squared() < 0.4: continue
			var length := minf(0.0036, 0.00095 + 0.33 * float(detail.growth))
			length *= rng.randf_range(0.54, 1.21) * (0.48 + 0.52 * dose) * (0.72 if upper else 1.0)
			var width := rng.randf_range(0.000077, 0.000162)
			var strand := tint.darkened(rng.randf_range(0.0, 0.19))
			var patch := sin(108.0 * p.x + float(look.badge_code)) * cos(127.0 * p.y)
			if rng.randf() < gray * (0.67 + 0.35 * patch):
				strand = strand.lerp(Color("c0bab0"), rng.randf_range(0.33, 0.78))
			var anchor := a if w >= maxf(x, y) else b if x > y else c
			var bw := []
			for k in range(4 * anchor, 4 * anchor + 4):
				if o.weights[k] > 0: bw.append([o.bones[k], o.weights[k]])
			var tip := root + length * (line + n * rng.randf_range(0.24, 0.64))
			var uv := Vector2(root.x, -root.y)
			var start := o.add(root - across * width, n, strand, M_SHORT_HAIR, uv, bw)
			o.add(root + across * width, n, strand, M_SHORT_HAIR, uv + Vector2(2.0 * width, 0), bw)
			o.add(tip, n, strand.lightened(0.034), M_SHORT_HAIR, uv + Vector2(width, length), bw)
			o.tri(start, start + 1, start + 2, 0)
			count += 1
	return count
