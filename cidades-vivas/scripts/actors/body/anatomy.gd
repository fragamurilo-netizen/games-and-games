class_name Anatomy
extends RefCounted
## Anatomia dos moradores: do "genótipo" ao corpo. Cada pessoa tem genes de corpo (proporções,
## ossatura, onde a gordura assenta, músculo por grupo) e de rosto (crânio, nariz, olhos, boca,
## orelhas), uma ancestralidade misturada e a composição do corpo (gordura e músculo) da idade e
## da vida dela. Filhos herdam a média dos pais com variação própria; o trabalho e a idade mudam o
## corpo (cap. 27). Tudo é número contínuo: dois moradores nunca saem iguais.
##
## `generate` cria os dados de uma pessoa nova (o SimWorld chama); `derive` completa qualquer
## aparência antiga ou escrita à mão (jogador, polícia, ferramentas) com genes estáveis tirados
## do próprio dicionário, então o mesmo dicionário sempre dá o mesmo corpo.

const BODY_GENES := ["perna", "braco", "pescoco", "ombros", "quadril", "caixa", "cintura", "busto", "gluteo",
	"barriga", "maos", "pes", "cabeca", "m_ombros", "m_peito", "m_costas", "m_bracos", "m_abdomen", "m_gluteos",
	"m_coxas", "m_panturrilhas"]
const FACE_GENES := ["cabeca_larg", "cabeca_comp", "rosto_comp", "testa", "sobrancelha_osso", "macas", "bochechas",
	"mandibula", "queixo", "queixo_proj", "nariz_larg", "nariz_comp", "nariz_ponte", "nariz_ponta", "olhos_tam",
	"olhos_dist", "olhos_incl", "palpebra", "olhos_fundo", "labios", "labio_sup", "boca_larg", "orelhas",
	"orelhas_abertas", "sobrancelha_grossa"]
const ORIGINS := ["eur", "afr", "ind", "asi"]
const GENE_SD := 0.35


# ------------------------------------------------------------------ completar uma aparência

## Corpo e rosto completos de uma aparência: {"corpo": {...}, "rosto": {...}}. Usa o que o
## dicionário já traz e sorteia o resto com uma semente tirada dele (sempre igual).
static func derive(p: Dictionary) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed_of(p)
	var sex: String = p.get("sexo", "m")
	var age := float(p.get("idade", 30))
	var c: Dictionary = p.get("corpo", {})
	var b := {}
	for k: String in BODY_GENES:
		var v := clampf(rng.randfn(0.0, GENE_SD), -1.0, 1.0)
		b[k] = float(c.get(k, v))
	b["gordura"] = clampf(float(c.get("gordura", p.get("peso", 0.4))), 0.0, 1.0)
	b["musculo"] = clampf(float(c.get("musculo", p.get("musculo", 0.35))), 0.0, 1.0)
	var andr_d: Array = DB.anatomy.get("androide", {}).get(sex, [0.66 if sex == "m" else 0.3, 0.12])
	var andr := clampf(rng.randfn(float(andr_d[0]), float(andr_d[1])), 0.0, 1.0)
	if sex == "f" and age > 50.0:
		andr += float(DB.anatomy.get("androide", {}).get("f_apos_50", 0.15)) * clampf((age - 50.0) / 10.0, 0.0, 1.0)
	b["androide"] = clampf(float(c.get("androide", andr)), 0.0, 1.0)
	b["postura"] = clampf(float(c.get("postura", clampf(rng.randfn(0.12, 0.1), 0.0, 0.5))), 0.0, 1.0)
	b["gravidez"] = clampf(float(c.get("gravidez", 0.0)), 0.0, 1.0)
	b["altura_z"] = float(c.get("altura_z", 0.0))
	var r: Dictionary = p.get("rosto", {})
	var f := {}
	for k: String in FACE_GENES:
		var v := clampf(rng.randfn(0.0, GENE_SD), -1.0, 1.0)
		f[k] = float(r.get(k, v))
	var eyes: Dictionary = DB.anatomy.get("olhos", {}).get("cores", {})
	var eye_default: String = eyes.get("castanho", "#5a3a22")
	if rng.randf() < 0.25:
		eye_default = eyes.get("castanho_escuro", "#3b2416")
	f["olhos_cor"] = str(r.get("olhos_cor", p.get("olhos_cor", eye_default)))
	f["olho_d_cor"] = str(r.get("olho_d_cor", f["olhos_cor"]))
	# Não consumir o RNG de famílias: recriar a malha ou vestir outro uniforme
	# conserva a identidade e não muda a sequência dos próximos moradores.
	var asym := rng.randf_range(-1.0, 1.0)
	f["assimetria"] = clampf(float(r.get("assimetria", asym)), -1.0, 1.0)
	f["covinhas"] = clampf(float(r.get("covinhas", (rng.randf() - 0.69) * 3.2)), 0.0, 1.0)
	f["queixo_fendido"] = clampf(float(r.get("queixo_fendido", (rng.randf() - 0.78) * 4.5)), 0.0, 1.0)
	f["sardas"] = clampf(float(r.get("sardas", (rng.randf() - 0.65) * 2.85)), 0.0, 1.0)
	f["oleosidade"] = clampf(float(r.get("oleosidade", rng.randf())), 0.0, 1.0)
	f["fase"] = rng.randf()
	# Pinta nas maçãs ou acima da boca, em fração da altura da cabeça.
	var x := rng.randf_range(0.13, 0.205) * (1 if rng.randf() < 0.5 else -1)
	var y := rng.randf_range(0.26, 0.397)
	var radius := clampf((rng.randf() - 0.72) * 0.03, 0.0, 0.008)
	f["pinta"] = Vector3(x, y, radius)
	return {"corpo": b, "rosto": f, "textura": texture_of(p)}


static func texture_of(p: Dictionary) -> String:
	if p.has("textura"):
		return str(p["textura"])
	match str(p.get("cabelo", "curto")):
		"black":
			return "crespo"
		"trancas":
			return "crespo"
		"cacheado", "cacheado_curto":
			return "cacheado"
	return "liso"


static func _seed_of(p: Dictionary) -> int:
	# O id não depende de aparência, emprego ou ordem de streaming. A parte alta
	# distingue mundos sem comprimir o endereço do morador num hash de string.
	if p.has("semente_visual"):
		return int(p["semente_visual"])
	if p.has("morador_id"):
		return ((int(DB.cfg("semente", 2026)) & 0x7fffffff) << 32) | (int(p["morador_id"]) & 0xffffffff)
	var s := "%s|%s|%.3f|%s|%s|%s|%.3f|%.3f|%s" % [p.get("sexo", "m"), p.get("idade", 30), float(p.get("altura", 1.7)),
		p.get("pele", ""), p.get("cabelo", ""), p.get("cabelo_cor", ""), float(p.get("peso", 0.4)),
		float(p.get("musculo", 0.3)), p.get("nome", "")]
	return s.hash()


# ------------------------------------------------------------------ gente nova

## Dados de corpo de uma pessoa nova. `pa`/`pb` são as aparências dos pais (ou vazias) e `city`
## escolhe o perfil de ancestralidade. Devolve as chaves da aparência: altura, pele, cabelo_cor,
## textura, olhos_cor, peso, musculo, corpo, rosto, ancestralidade.
static func generate(rng: RandomNumberGenerator, sex: String, age: int, pa: Dictionary = {}, pb: Dictionary = {}, city := "") -> Dictionary:
	var A: Dictionary = DB.anatomy
	var parents := not pa.is_empty() and not pb.is_empty()
	# ancestralidade
	var anc := {}
	if parents:
		var aa: Dictionary = pa.get("ancestralidade", {})
		var ab: Dictionary = pb.get("ancestralidade", {})
		for o: String in ORIGINS:
			anc[o] = (float(aa.get(o, 0.25)) + float(ab.get(o, 0.25))) * 0.5
	else:
		anc = _founder_ancestry(rng, city)
	# pele: melanina contínua
	var mel := 0.0
	var pele_d: Dictionary = A.get("pele", {})
	if parents and pa.has("melanina") and pb.has("melanina"):
		mel = (float(pa["melanina"]) + float(pb["melanina"])) * 0.5 + rng.randfn(0.0, float(pele_d.get("variacao_filho", 0.05)))
	else:
		var mw: Dictionary = pele_d.get("melanina", {})
		for o: String in ORIGINS:
			mel += float(anc[o]) * float(mw.get(o, 0.3))
		mel += rng.randfn(0.0, float(pele_d.get("variacao", 0.075)))
	mel = clampf(mel, 0.0, 1.0)
	var undertone := clampf(rng.randfn(0.0, 0.4), -1.0, 1.0)
	if parents:
		undertone = clampf((float(pa.get("subtom", 0.0)) + float(pb.get("subtom", 0.0))) * 0.5 + rng.randfn(0.0, 0.2), -1.0, 1.0)
	# cabelo: textura e cor
	var tex := _pick_texture(rng, anc, pa, pb)
	var hair := _pick_hair_color(rng, anc, mel, age, pa, pb)
	var eye := _pick_eye_color(rng, anc, pa, pb)
	# genes do corpo
	var corpo := {}
	var ca: Dictionary = pa.get("corpo", {})
	var cb: Dictionary = pb.get("corpo", {})
	for k: String in BODY_GENES:
		corpo[k] = _inherit(rng, ca, cb, k, 0.0, parents)
	# composição: idade e sexo (com um pouco de família)
	var g := _band(rng, A.get("gordura", {}), sex, age, 0.38)
	if parents:
		g = lerpf(g, (float(ca.get("gordura", g)) + float(cb.get("gordura", g))) * 0.5, 0.25)
	var mu := _band(rng, A.get("musculo", {}), sex, age, 0.3)
	corpo["gordura"] = clampf(g, 0.03, 1.0)
	corpo["musculo"] = clampf(mu, 0.0, 1.0)
	var ad: Dictionary = A.get("androide", {})
	var andr_d: Array = ad.get(sex, [0.66 if sex == "m" else 0.3, 0.12])
	var andr := rng.randfn(float(andr_d[0]), float(andr_d[1]))
	if sex == "f" and age > 50:
		andr += float(ad.get("f_apos_50", 0.15)) * clampf((age - 50.0) / 10.0, 0.0, 1.0)
	corpo["androide"] = clampf(andr, 0.0, 1.0)
	corpo["postura"] = clampf(rng.randfn(0.12, 0.1), 0.0, 0.5)
	corpo["gravidez"] = 0.0
	# altura: escore z da família, curva da idade, encolhe na velhice
	var z := rng.randfn(0.0, 1.0)
	if parents:
		z = (float(ca.get("altura_z", 0.0)) + float(cb.get("altura_z", 0.0))) * 0.5 * 0.8 + rng.randfn(0.0, 0.75)
	z = clampf(z, -2.6, 2.6)
	corpo["altura_z"] = z
	var h := height_for(sex, age, z)
	# rosto
	var rosto := {}
	var fa: Dictionary = pa.get("rosto", {})
	var fb: Dictionary = pb.get("rosto", {})
	var bias: Dictionary = A.get("rosto_por_origem", {})
	for k: String in FACE_GENES:
		var mean := 0.0
		var bk: Dictionary = bias.get(k, {})
		for o: String in ORIGINS:
			mean += float(anc[o]) * float(bk.get(o, 0.0))
		rosto[k] = _inherit(rng, fa, fb, k, mean, parents)
	rosto["olhos_cor"] = eye
	return {
		"altura": h, "pele": skin_color(mel, undertone), "melanina": mel, "subtom": undertone,
		"cabelo_cor": hair, "textura": tex, "olhos_cor": eye, "peso": corpo["gordura"], "musculo": corpo["musculo"],
		"corpo": corpo, "rosto": rosto, "ancestralidade": anc,
	}


static func _inherit(rng: RandomNumberGenerator, a: Dictionary, b: Dictionary, k: String, mean: float, parents: bool) -> float:
	if parents and a.has(k) and b.has(k):
		# metade de cada lado, mais o que é só da pessoa
		return clampf((float(a[k]) + float(b[k])) * 0.5 + rng.randfn(0.0, GENE_SD * 0.6), -1.0, 1.0)
	return clampf(rng.randfn(mean, GENE_SD), -1.0, 1.0)


static func _band(rng: RandomNumberGenerator, d: Dictionary, sex: String, age: int, fallback: float) -> float:
	var bands: Array = d.get("faixas", [])
	var vals: Array = d.get(sex, [])
	for i in bands.size():
		var bnd: Array = bands[i]
		if age >= int(bnd[0]) and age <= int(bnd[1]) and i < vals.size():
			var mv: Array = vals[i]
			return rng.randfn(float(mv[0]), float(mv[1]))
	return rng.randfn(fallback, 0.12)


static func _founder_ancestry(rng: RandomNumberGenerator, city: String) -> Dictionary:
	var A: Dictionary = DB.anatomy.get("ancestralidade", {})
	var key := city if A.has(city) else str(A.get("padrao", "porto_aurora"))
	var profiles: Array = A.get(key, [])
	var anc := {"eur": 0.5, "afr": 0.3, "ind": 0.2, "asi": 0.0}
	if profiles.is_empty():
		return anc
	var tot := 0.0
	for pr: Dictionary in profiles:
		tot += float(pr.get("peso", 1.0))
	var roll := rng.randf() * tot
	var chosen: Dictionary = profiles[0]
	for pr: Dictionary in profiles:
		roll -= float(pr.get("peso", 1.0))
		if roll <= 0.0:
			chosen = pr
			break
	var s := 0.0
	for o: String in ORIGINS:
		var v := maxf(float(chosen.get(o, 0.0)) + rng.randfn(0.0, 0.08), 0.0)
		anc[o] = v
		s += v
	for o: String in ORIGINS:
		anc[o] = float(anc[o]) / maxf(s, 0.001)
	return anc


static func _pick_texture(rng: RandomNumberGenerator, anc: Dictionary, pa: Dictionary, pb: Dictionary) -> String:
	if pa.has("textura") and pb.has("textura") and rng.randf() < 0.75:
		return str(pa["textura"] if rng.randf() < 0.5 else pb["textura"])
	var tw: Dictionary = DB.anatomy.get("cabelo", {}).get("textura", {})
	var tot := 0.0
	var ws := {}
	for t: String in tw:
		var w := 0.0
		for o: String in ORIGINS:
			w += float(anc.get(o, 0.0)) * float((tw[t] as Dictionary).get(o, 0.0))
		w = pow(maxf(w, 0.0), 1.4)
		ws[t] = w
		tot += w
	var roll := rng.randf() * tot
	for t: String in ws:
		roll -= float(ws[t])
		if roll <= 0.0:
			return t
	return "liso"


static func _pick_hair_color(rng: RandomNumberGenerator, anc: Dictionary, mel: float, age: int, pa: Dictionary, pb: Dictionary) -> String:
	var C: Dictionary = DB.anatomy.get("cabelo", {})
	var eur := float(anc.get("eur", 0.0))
	var col := ""
	if not pa.is_empty() and not pb.is_empty() and rng.randf() < 0.6:
		col = str((pa if rng.randf() < 0.5 else pb).get("cabelo_cor_natural", (pa if rng.randf() < 0.5 else pb).get("cabelo_cor", "")))
		if col in ["#b8b4ad", "#dcdad6"]:
			col = ""
	if col == "":
		var r := rng.randf()
		var blond := float(C.get("loiro_eur2", 0.24)) * eur * eur
		var red := float(C.get("ruivo_eur2", 0.04)) * eur * eur
		if age < 10:
			blond *= 1.8     # criança é mais loira e escurece crescendo
		if r < red:
			col = "#8a3b1f"
		elif r < red + blond:
			col = ["#a0703f", "#c49a5a", "#e2c27e"][rng.randi_range(0, 2)]
		else:
			# castanhos e pretos pela melanina
			var k := clampf(mel * 1.3 + rng.randfn(0.0, 0.18) + (1.0 - eur) * 0.25, 0.0, 1.0)
			var dark := ["#7a5232", "#5a3c26", "#3d2a1d", "#2b1d15", "#1b1410"]
			col = dark[clampi(int(k * 5.0), 0, 4)]
	return col


static func _pick_eye_color(rng: RandomNumberGenerator, anc: Dictionary, pa: Dictionary, pb: Dictionary) -> String:
	var E: Dictionary = DB.anatomy.get("olhos", {})
	var cores: Dictionary = E.get("cores", {})
	if not pa.is_empty() and not pb.is_empty() and rng.randf() < 0.7:
		return str((pa if rng.randf() < 0.5 else pb).get("olhos_cor", cores.get("castanho", "#5a3a22")))
	var eur := float(anc.get("eur", 0.0))
	var r := rng.randf()
	var light := float(E.get("claro_eur2", 0.32)) * eur * eur
	if r < light * 0.45:
		return cores.get("azul", "#5d84a8")
	if r < light * 0.75:
		return cores.get("verde", "#5b7a46")
	if r < light:
		return cores.get("cinza", "#7d8a92") if rng.randf() < 0.3 else cores.get("mel", "#80602e")
	if r < light + 0.12:
		return cores.get("mel", "#80602e")
	return cores.get("castanho_escuro", "#3b2416") if rng.randf() < 0.45 else cores.get("castanho", "#5a3a22")


## Cabelo compatível com a textura (black power só com crespo/cacheado etc.).
static func style_fits(style: String, texture: String) -> bool:
	var m: Dictionary = DB.anatomy.get("cabelo", {}).get("estilos_por_textura", {})
	if not m.has(style):
		return true
	return texture in (m[style] as Array)


# ------------------------------------------------------------------ medidas

## Altura (m) pela idade e sexo, com o escore z da pessoa (curva de crescimento + encolher na velhice).
static func height_for(sex: String, age: float, z: float) -> float:
	var G: Dictionary = DB.anatomy.get("crescimento", {})
	var ages: Array = G.get("idades", [])
	var cm: Array = G.get(sex, G.get("m", []))
	var adult: Array = (G.get("adulto", {}) as Dictionary).get(sex, [173.0, 7.0])
	var h := 0.0
	if ages.is_empty():
		h = float(adult[0])
	elif age >= float(ages[ages.size() - 1]):
		h = float(adult[0]) + z * float(adult[1])
	else:
		var med := float(cm[0])
		if age <= float(ages[0]):
			med = float(cm[0]) * clampf(0.68 + 0.32 * age / float(ages[0]), 0.68, 1.0)
		else:
			for i in ages.size() - 1:
				if age >= float(ages[i]) and age <= float(ages[i + 1]):
					var t := (age - float(ages[i])) / maxf(float(ages[i + 1]) - float(ages[i]), 0.001)
					med = lerpf(float(cm[i]), float(cm[i + 1]), t)
					break
		# o desvio cresce para o do adulto no fim da adolescência
		var sd_child := med * float(G.get("dp", 0.042))
		var sd := lerpf(sd_child, float(adult[1]), clampf((age - 12.0) / 7.0, 0.0, 1.0))
		h = med + z * sd
	var from := float(G.get("encolhe_desde", 45))
	if age > from:
		h -= (age - from) * float(G.get("encolhe_cm_ano", 0.1))
		if age > 70.0:
			h -= (age - 70.0) * float(G.get("encolhe_cm_ano_70", 0.25))
	return snappedf(h / 100.0, 0.001)


## Peso em kg (para o ragdoll, a balança e a física).
static func kg(p: Dictionary) -> float:
	var d := derive(p)
	var b: Dictionary = d["corpo"]
	var H := float(p.get("altura", 1.7))
	var age := float(p.get("idade", 30))
	var bmi := 18.2 + 17.0 * float(b["gordura"]) + 5.0 * float(b["musculo"])
	if age < 18.0:
		bmi = lerpf(15.5 + 6.0 * float(b["gordura"]), bmi, clampf((age - 8.0) / 10.0, 0.0, 1.0))
	bmi += 9.0 * float(b.get("gravidez", 0.0))
	return snappedf(bmi * H * H, 0.1)


## Cor da pele pela melanina (escala da paleta, da mais clara à mais escura) e pelo subtom
## (-1 rosado, 1 oliva/dourado).
static func skin_color(mel: float, undertone := 0.0) -> String:
	var pal: Array = DB.looks.get("pele", ["#f3d3be", "#4a2c1d"]).duplicate()
	pal.sort_custom(func(a: String, b: String) -> bool: return Color(a).get_luminance() > Color(b).get_luminance())
	var x := clampf(mel, 0.0, 1.0) * float(pal.size() - 1)
	var i := mini(int(x), pal.size() - 2)
	var c := Color(pal[i]).lerp(Color(pal[i + 1]), x - float(i))
	if undertone > 0.0:
		c = c.lerp(Color(c.r * 1.0, c.g * 0.98, c.b * 0.82), undertone * 0.35)
	else:
		c = c.lerp(Color(c.r * 1.02, c.g * 0.93, c.b * 0.95), -undertone * 0.3)
	return "#" + c.to_html(false)


## O trabalho muda o corpo (devagar na vida; aqui já aplicado no começo do jogo).
static func apply_job(p: Dictionary, job: String) -> void:
	var t: Dictionary = (DB.anatomy.get("trabalho", {}) as Dictionary).get(job, {})
	if t.is_empty():
		return
	var c: Dictionary = p.get("corpo", {})
	if c.is_empty():
		return
	c["gordura"] = clampf(float(c.get("gordura", 0.4)) + float(t.get("gordura", 0.0)), 0.03, 1.0)
	c["musculo"] = clampf(float(c.get("musculo", 0.3)) + float(t.get("musculo", 0.0)), 0.0, 1.0)
	for gk: String in t.get("grupos", []):
		c[gk] = clampf(float(c.get(gk, 0.0)) + 0.35, -1.0, 1.0)
	p["peso"] = c["gordura"]
	p["musculo"] = c["musculo"]
