extends RefCounted
## Gera o elenco: personalidade por fatores latentes correlacionados, profissão, história, corpo e voz.

const Defs = preload("res://scripts/reality/sim/defs.gd")
const HM = preload("res://scripts/reality/sim/housemate.gd")
const WARDROBE := "res://scripts/reality/view/avatar_wardrobe.gd"

var rng: RandomNumberGenerator
var used: Dictionary = {}
var ages: Array = []
const Routine = preload("res://scripts/reality/sim/routine.gd")
static var _wd: Script = null


func make(n: int, tema: String, r: RandomNumberGenerator, fixed: Array = []) -> Array:
	rng = r
	used.clear()
	ages = _distribution(n, tema)
	var out: Array = []
	for i in n:
		var p: RefCounted
		if i < fixed.size():
			p = from_card(fixed[i])
			used[p.apelido] = true
			used["prof_" + p.profissao] = true
			used[p.sexo + "_" + str(p.looks.get("biotipo", ""))] = true
		else:
			p = _person("f" if i % 2 == 0 else "m", tema, i)
		p.id = i
		out.append(p)
	if _wd != null: preload("res://scripts/reality/view/cast_style.gd").cast(out, fixed.size())
	# ordem dos ids embaralhada dá quartos e lugares variados
	for p: RefCounted in out:
		p.init_state(n)
	_relations(out, tema)
	return out


static func card(p: RefCounted) -> Dictionary:
	## Ficha exportável (elencos, favoritos, mods).
	return {"nome": p.nome, "apelido": p.apelido, "sexo": p.sexo, "idade": p.idade, "cidade": p.cidade, "uf": p.uf, "regiao": p.regiao, "profissao": p.profissao,
		"orientacao": p.orientacao, "smoker": p.smoker, "toler": p.toler, "taken": p.taken, "bio": p.bio.duplicate(true), "traits": p.traits.duplicate(), "skills": p.skills.duplicate(), "voz": p.voz.duplicate(), "looks": HM._enc(p.looks)}


func from_card(c: Dictionary) -> RefCounted:
	var p := HM.new()
	for k: String in c:
		if k in p:
			p.set(k, HM.dec(c[k]) if c[k] is Dictionary else c[k])
	p.idade = maxi(22, int(p.idade))
	return p


func pick(a: Array) -> Variant:
	return a[rng.randi() % a.size()]


func g(s: String, sexo: String) -> String:
	if "|" in s:
		s = s.get_slice("|", 0 if sexo == "f" else 1)
	return s.replace("{o}", "a" if sexo == "f" else "o").replace("{ele}", "ela" if sexo == "f" else "ele").replace("{del}", "dela" if sexo == "f" else "dele")


func _distribution(n: int, theme: String) -> Array:
	var bands := [[22, 27], [22, 29], [26, 35], [27, 39], [31, 41], [35, 44], [42, 51], [46, 58], [60, 69], [70, 82]]
	match theme:
		"veteranos": bands = [[46, 54], [50, 59], [58, 67], [66, 76], [71, 82]]
		"sessenta": bands = [[60, 65], [62, 69], [66, 71], [69, 77], [74, 82]]
		"geracoes": bands = [[22, 33], [34, 46], [47, 59], [60, 69], [70, 82]]
	var shuffled := []
	for i in n:
		shuffled.insert(rng.randi_range(0, i), bands[i % bands.size()])
	return shuffled


func _profession(catalog: Array, age: Array) -> Dictionary:
	var candidates := []
	var available := []
	for pr: Dictionary in catalog:
		if pr.idade[1] < age[0] or pr.idade[0] > age[1]: continue
		candidates.append(pr)
		if not used.has("prof_" + pr.f) and not used.has("prof_" + pr.m):
			available.append(pr)
	var choice: Dictionary = pick(candidates if available.is_empty() else available)
	used["prof_" + choice.f] = true
	return choice


func _person(sexo: String, tema: String, i: int) -> RefCounted:
	var db: RefCounted = Defs.db()
	var el: Dictionary = db.elenco
	var p := HM.new()
	p.sexo = sexo
	for k in 60:
		p.apelido = str(pick(el["nomes_" + sexo]))
		if not used.has(p.apelido):
			break
	used[p.apelido] = true
	p.nome = p.apelido + " " + str(pick(el["sobrenomes"]))
	var range_age: Array = ages[i] if i < ages.size() else pick(_distribution(10, tema))
	var pr := _profession(el.profissoes, range_age)
	p.profissao = pr[sexo]
	p.idade = rng.randi_range(maxi(int(pr.idade[0]), range_age[0]), mini(int(pr.idade[1]), range_age[1]))
	var cd: Array = pick(el["cidades"])
	p.cidade = cd[0]
	p.uf = cd[1]
	for rg: String in el["regioes"]:
		if p.uf in el["regioes"][rg]:
			p.regiao = rg
	# fatores latentes: extroversão, amabilidade, consciência, instabilidade, abertura, honestidade
	var lat: Array = []
	for k in 6:
		lat.append(rng.randfn(0.0, 1.0))
	lat[0] = lat[0] + 0.25          # quem se inscreve num reality é um pouco mais extrovertido
	lat[2] += (p.idade - 32) * 0.014
	lat[3] -= (p.idade - 32) * 0.01
	var fat: Dictionary = db.tracos["fatores"]
	for tn: String in fat:
		var f: Array = fat[tn]
		var x := 0.0
		var tot := 0.0
		for k in 6:
			x += float(f[k]) * lat[k]
			tot += float(f[k]) * float(f[k])
		x += rng.randfn(0.0, sqrt(maxf(0.25, 1.0 - tot)))
		p.traits[tn] = clampf(0.5 + x * 0.185, 0.03, 0.97)
	for sk: String in Defs.SKILLS:
		p.skills[sk] = clampf(rng.randfn(0.46, 0.15), 0.05, 0.95)
	# hábitos: quem fuma e quanto aguenta de bebida
	p.smoker = rng.randf() < 0.13 + p.traits.get("impulsividade", 0.5) * 0.16
	p.toler = clampf(rng.randfn(0.5, 0.18), 0.08, 0.95)
	var motivo: Dictionary = pick(el["motivos"])
	var fams: Array = (el["familias"] as Array).filter(func(x: Dictionary) -> bool: return x["cl"] == "" or x["cl"] == pr["classe"])
	var fam: Dictionary = pick(fams)
	for src: Dictionary in [pr["tr"], motivo["tr"], fam["tr"]]:
		for k: String in src:
			if p.traits.has(k):
				p.traits[k] = clampf(p.traits[k] + float(src[k]), 0.03, 0.97)
	for k: String in pr["sk"]:
		p.skills[k] = clampf(p.skills[k] + float(pr["sk"][k]), 0.05, 0.98)
	var hob: Array = []
	while hob.size() < 3:
		var h: Variant = pick(el["hobbies"])
		if not h in hob:
			hob.append(h)
	var fa := g(str(pick(el["familia_atual"])), sexo)
	if p.idade < 34 and "crescidos" in fa:
		fa = g("solteir{o}", sexo)
	p.taken = "namorando" in fa or "casad" in fa
	var ori := rng.randf()
	p.orientacao = "h" if ori < 0.82 else ("g" if ori < 0.91 else "b")
	p.bio = {"origem": "%s, %s" % [p.cidade, p.uf], "familia": g(str(fam["t"]), sexo), "situacao": fa, "escolaridade": pr["form"], "classe": pr["classe"],
		"sonho": pick(el["sonhos"]), "medo": g(str(pick(el["medos"])), sexo), "inseguranca": g(str(pick(el["insegurancas"])), sexo), "conquista": g(str(pick(el["conquistas"])), sexo),
		"frustracao": g(str(pick(el["frustracoes"])), sexo), "hobbies": hob, "musica": pick(el["musicas"]), "comida": pick(el["comidas"]), "time": pick(el["times"]),
		"motivo": g(str(motivo["t"]), sexo), "motivo_id": motivo["id"], "segredo": g(str(pick(el["segredos"])), sexo), "redes": pick(el["redes"]), "reputacao": "desconhecid" + ("a" if sexo == "f" else "o") + " do público"}
	if tema == "celebridades" or (tema == "misto" and i % 3 == 0):
		p.bio["reputacao"] = pick(["conhecid{o} por uma novela antiga", "ex-participante de um concurso musical", "influencer com milhões de seguidores", "ex-atleta com medalha", "humorista de vídeos curtos"])
		p.bio["reputacao"] = g(p.bio["reputacao"], sexo)
		p.bio["famoso"] = true
	p.voz = {"regiao": p.regiao, "formal": clampf(0.25 + (0.3 if pr["classe"] == "alta" else 0.0) + (p.idade - 30) * 0.008 + rng.randfn(0, 0.12), 0.0, 1.0),
		"giria": clampf(0.75 - (p.idade - 21) * 0.015 + rng.randfn(0, 0.15), 0.0, 1.0), "verboso": clampf(p.t("extroversao") + rng.randfn(0, 0.12), 0.0, 1.0),
		"humor": p.t("humor"), "palavrao": clampf(0.2 + p.t("agressividade") * 0.5 - p.t("autocontrole") * 0.3 + rng.randfn(0, 0.1), 0.0, 0.8),
		"bordao": pick(el["bordoes"]), "vicio": pick(el["vicios"]), "tom": clampf(rng.randfn(0.66 if sexo == "f" else 0.32, 0.1), 0.05, 0.95), "ritmo": clampf(0.5 + (p.t("extroversao") - 0.5) * 0.5 + rng.randfn(0, 0.1), 0.1, 0.95)}
	var stories: Dictionary = preload("res://scripts/reality/sim/production.gd").config()
	p.bio["financeiro"] = stories["destino"].get(motivo["id"], p.bio["sonho"])
	for dimension: String in stories["trajetorias"]:
		var choice: Array = pick(stories["trajetorias"][dimension])
		p.bio[dimension] = choice[0]
		p.traits[choice[1]] = clampf(float(p.traits[choice[1]]) + float(choice[2]), 0.03, 0.97)
	p.bio["bordao"] = p.voz["bordao"]
	p.looks = _looks(p, str(pr["f"]), str(pr["classe"]))
	# o sobrenome acompanha a origem que o corpo mostra
	if _wd != null and p.looks.has("ancestralidade"):
		var sn := str(_wd.Persona.surname(p.looks["ancestralidade"], p.uf, p.nome.trim_prefix(p.apelido + " "), rng))
		if sn != "":
			p.nome = p.apelido + " " + sn
	Routine.identity(p, rng)
	return p


func _looks(p: RefCounted, prof := "", classe := "") -> Dictionary:
	if _wd == null and ResourceLoader.exists(WARDROBE):
		_wd = load(WARDROBE)
	if _wd != null:
		var build := ""
		if not ages.is_empty():
			var pool := []
			for option: Array in _wd.data().aparencia.corpos[p.sexo]:
				if not used.has(p.sexo + "_" + option[0]): pool.append(option[0])
			if not pool.is_empty():
				build = pick(pool)
				used[p.sexo + "_" + build] = true
		var d: Dictionary = _wd.random_looks(p.sexo, p.idade, rng, {"uf": p.uf, "regiao": p.regiao, "profissao": prof, "classe": classe, "traits": p.traits, "corpo": build})
		d["musculo"] = clampf(lerpf(float(d.get("musculo", 0.3)), p.skills["forca"], 0.45), 0.05, 0.9)
		if d.get("corpo") is Dictionary: d["corpo"]["musculo"] = d["musculo"]
		return d
	return {"altura": 1.7, "peso": 0.45, "musculo": 0.3, "pele": "#c68a63", "cabelo": "curto", "cabelo_cor": "#1b1410", "blusa": "camiseta", "cor_blusa": "#2c3e50", "calca": "calca_jeans", "cor_calca": "#1c2833", "calcado": "tenis"}


func compat(a: RefCounted, b: RefCounted) -> float:
	## Compatibilidade por valores, temperamento e gostos (0..1).
	var x := 0.5
	x -= absf(a.t("honestidade") - b.t("honestidade")) * 0.35 + absf(a.t("consistencia_moral") - b.t("consistencia_moral")) * 0.2
	x -= absf(a.t("extroversao") - b.t("extroversao")) * 0.15 + absf(a.t("organizacao") - b.t("organizacao")) * 0.2
	x += (a.t("empatia") + b.t("empatia") - 1.0) * 0.12 + (a.t("humor") + b.t("humor") - 1.0) * 0.1
	x -= maxf(0.0, a.t("orgulho") + b.t("orgulho") - 1.1) * 0.3
	x -= absf(a.idade - b.idade) * 0.003
	for h: String in a.bio.get("hobbies", []):
		if h in b.bio.get("hobbies", []):
			x += 0.1
	if a.bio.has("treino") and a.bio.treino == b.bio.get("treino"): x += 0.065
	if a.bio.get("comida", "") != "" and a.bio.comida == b.bio.get("comida"): x += 0.045
	if a.regiao == b.regiao:
		x += 0.05
	if a.bio.get("musica") == b.bio.get("musica"):
		x += 0.05
	return clampf(x + rng.randfn(0.12, 0.13), 0.0, 1.0)


static func can_attract(a: RefCounted, b: RefCounted) -> bool:
	return a.orientacao == "b" or (a.orientacao == "h") == (a.sexo != b.sexo)


func _relations(cast: Array, tema: String) -> void:
	for a: RefCounted in cast:
		a.rel.clear()
		for b: RefCounted in cast:
			var r := PackedFloat32Array()
			r.resize(Defs.REL.size())
			a.rel.append(r)
	for a: RefCounted in cast:
		for b: RefCounted in cast:
			if a.id == b.id:
				continue
			var r: PackedFloat32Array = a.rel[b.id]
			var c := compat(a, b)
			r[Defs.COMP] = c
			r[Defs.AFIN] = clampf((c - 0.5) * 0.45 + (b.t("carisma") - 0.5) * 0.3 + rng.randfn(0, 0.06), -0.4, 0.5)
			r[Defs.CONF] = clampf(0.22 + (1.0 - a.t("int_estrategica")) * 0.08 + r[Defs.AFIN] * 0.2, 0.05, 0.5)
			r[Defs.RESP] = clampf(0.35 + (b.t("autoconfianca") - 0.5) * 0.15 + rng.randfn(0, 0.05), 0.1, 0.7)
			r[Defs.ADMI] = clampf((b.t("carisma") - 0.4) * 0.4, 0.0, 0.4)
			r[Defs.CRED] = 0.55
			r[Defs.RECI] = 0.35
			r[Defs.INTI] = 0.02
			if can_attract(a, b):
				var ag := minf(0.23, maxf(0.0, absf(a.idade - b.idade) - 6.0) * (0.018 - 0.012 * a.t("flexibilidade")))
				r[Defs.ATRA] = clampf(rng.randfn(0.07, 0.165) + (b.t("carisma") - 0.5) * 0.3 + (c - 0.5) * 0.3 - ag, 0.0, 0.75)
			a.rel[b.id] = r
	# temas com laços anteriores ao programa
	var n := cast.size()
	if tema == "duplas" or tema == "rivais":
		for i in range(0, n - 1, 2):
			for pr: Array in [[i, i + 1], [i + 1, i]]:
				var a: RefCounted = cast[pr[0]]
				var r: PackedFloat32Array = a.rel[pr[1]]
				if tema == "duplas":
					r[Defs.AFIN] = 0.7; r[Defs.CONF] = 0.75; r[Defs.INTI] = 0.6; r[Defs.LEAL] = 0.7; r[Defs.ATRA] = 0.0
					a.bio["laco"] = "entrou com " + str(cast[pr[1]].apelido)
				else:
					r[Defs.AFIN] = -0.35; r[Defs.RIVA] = 0.45; r[Defs.RESS] = 0.35; r[Defs.CONFL] = 0.3
					a.bio["laco"] = "tem uma história mal resolvida com " + str(cast[pr[1]].apelido)
				a.rel[pr[1]] = r
