class_name StaffGen
extends RefCounted
## Completa o elenco de uma empresa: gente com nome, cargo, salário, personalidade, história em
## capítulos, segredos, aparência e relações. Matéria-prima em data/geracao.json; cargos e
## faixas em data/empresas.json. Só gera adultos (22 anos ou mais).

var rng := RandomNumberGenerator.new()
var _used_names: Dictionary = {}


func _pick(arr: Array) -> Variant:
	return arr[rng.randi() % arr.size()] if not arr.is_empty() else null


func _cargo(company: Dictionary) -> Dictionary:
	var cs: Array = company.get("cargos", [])
	var total := 0.0
	for c: Dictionary in cs:
		total += float(c.get("peso", 1))
	var x := rng.randf() * total
	for c: Dictionary in cs:
		x -= float(c.get("peso", 1))
		if x <= 0.0:
			return c
	return cs[-1]


func _gender(text: String, sexo: String) -> String:
	## "(a)" e "ele(a)" viram a forma certa para a pessoa.
	var f := sexo == "f"
	text = text.replace("ele(a)", "ela" if f else "ele").replace("dele(a)", "dela" if f else "dele")
	text = text.replace("Filho(a)", "Filha" if f else "Filho").replace("namorado(a)", "namorado" if f else "namorada")
	return text.replace("(a)", "a" if f else "o") if f else text.replace("(a)", "")


func generate(company: Dictionary, n: int, desks: Array, existing: Array) -> Array:
	var g: Dictionary = DB.generation
	for e: Variant in existing:
		_used_names[e.nome] = true
	var out: Array = []
	var themes: Array = (g.get("capitulos", {}) as Dictionary).keys()
	for i in n:
		var c := _cargo(company)
		var sexo := "f" if rng.randf() < 0.5 else "m"
		var nome := ""
		for tries in 30:
			nome = "%s %s" % [_pick(g.get("nomes_" + sexo, ["Alex"])), _pick(g.get("sobrenomes", ["Silva"]))]
			if not _used_names.has(nome):
				break
		_used_names[nome] = true
		var first := nome.split(" ")[0]
		var age_r: Array = c.get("idade", [24, 58])
		var idade := maxi(22, rng.randi_range(int(age_r[0]), int(age_r[1])))
		var hab_r: Array = c.get("habilidade", [40, 80])
		var hab := rng.randf_range(float(hab_r[0]), float(hab_r[1])) / 100.0
		hab = clampf(hab + clampf((idade - 30) * 0.004, -0.05, 0.1), 0.05, 0.95)
		var sal_r: Array = c.get("salario", [3000, 6000])
		var sal := lerpf(float(sal_r[0]), float(sal_r[1]), clampf(hab * 0.7 + rng.randf() * 0.3, 0.0, 1.0))
		sal = roundf(sal / 50.0) * 50.0
		var tr: Dictionary = {}
		for t: String in DB.traits:
			var base := clampf(rng.randfn(0.5, 0.18), 0.04, 0.96)
			base += float((c.get("tracos", {}) as Dictionary).get(t, 0)) / 100.0
			tr[t] = snappedf(clampf(base, 0.02, 0.98), 0.01)
		var hist := "%s %s %s" % [
			str(_pick(g.get("origem", [""]))).replace("{cidade}", str(_pick(g.get("cidades", ["Campinas"])))),
			_pick(g.get("vida", [""])), _pick(g.get("quer", [""]))]
		hist = _gender(hist, sexo)
		var theme: String = _pick(themes)
		if theme == "vicio" and float(tr["excessos"]) < 0.55:
			theme = _pick(["dinheiro", "familia", "carreira", "sonho"])
		if theme == "amor" and float(tr["romantismo"]) < 0.4:
			theme = "carreira"
		var caps: Array = []
		var lv := [30, 50, 70]
		var texts: Array = g["capitulos"][theme]
		for k in texts.size():
			caps.append({"simpatia": lv[mini(k, 2)], "texto": _gender(str(texts[k]), sexo)})
		var segs: Array = []
		var pool: Array = g.get("segredos", []).duplicate()
		pool.shuffle()
		var vars := {}
		for t: String in tr:
			vars["t_" + t] = tr[t]
		for s: Dictionary in pool:
			if segs.size() >= 1 and rng.randf() < 0.7:
				break
			if _cond(str(s.get("quando", "")), vars):
				segs.append({"id": "%s_%s" % [s["id"], i], "texto": _gender(str(s["texto"]).replace("{nome}", first), sexo)})
				if segs.size() >= 2:
					break
		var id := ("%s_%d" % [first.to_lower().replace("í", "i").replace("é", "e").replace("á", "a").replace("ó", "o").replace("â", "a").replace("ô", "o").replace("ú", "u").replace("ç", "c").replace("ã", "a").replace("ê", "e"), i])
		var cargo_nome := str(c.get("nome", ""))
		if sexo == "f":
			cargo_nome = _fem_cargo(cargo_nome)
		out.append({
			"id": id, "nome": nome, "apelido": first, "idade": idade, "sexo": sexo, "cargo": cargo_nome,
			"salario": sal, "habilidade": snappedf(hab, 0.01), "mesa": desks[i] if i < desks.size() else "",
			"tracos": tr, "historia": hist, "capitulos": caps, "segredos": segs, "relacoes": {},
			"aparencia": _look(sexo, idade, str(c.get("estilo", "casual"))), "gerado": true,
		})
	return out


func _fem_cargo(c: String) -> String:
	var map := {"Advogado associado": "Advogada associada", "Advogado júnior": "Advogada júnior", "Desenvolvedor": "Desenvolvedora",
		"Redator": "Redatora", "Estagiário": "Estagiária", "Estagiário de direito": "Estagiária de direito",
		"Operador de atendimento": "Operadora de atendimento", "Operador sênior": "Operadora sênior", "Monitor de qualidade": "Monitora de qualidade",
		"Secretário": "Secretária", "Analista de mídia": "Analista de mídia"}
	return map.get(c, c)


func _cond(src: String, vars: Dictionary) -> bool:
	if src == "":
		return true
	var ex := Expression.new()
	if ex.parse(src, PackedStringArray(vars.keys())) != OK:
		return false
	return bool(ex.execute(vars.values()))


func _look(sexo: String, idade: int, estilo: String) -> Dictionary:
	var g: Dictionary = DB.generation
	var st: Dictionary = (g.get("estilos", {}) as Dictionary).get(estilo, {}).get(sexo, {})
	var tops: Array = st.get("blusa", ["camiseta"])
	var bots: Array = st.get("calca", ["calca_jeans"])
	var shoes: Array = st.get("calcado", ["tenis"])
	var cols: Array = (g.get("cores_roupa", {}) as Dictionary).get(estilo, ["#2c3e50"])
	var hair_list: Array = (DB.looks.get("cabelo_" + sexo, {}) as Dictionary).keys() if DB.looks.get("cabelo_" + sexo) is Dictionary else DB.looks.get("cabelo_" + sexo, [])
	if hair_list.is_empty():
		hair_list = ["curto"] if sexo == "m" else ["longo"]
	var hair_col: String = _pick(g.get("cabelo_cores", ["#1b1410"]))
	if idade > 48 and rng.randf() < 0.6:
		hair_col = _pick(g.get("grisalho", ["#b8b4ad"]))
	var hair: String = _pick(hair_list)
	if sexo == "m" and idade > 45 and rng.randf() < 0.3:
		hair = "careca" if "careca" in hair_list else hair
	var top: String = _pick(tops)
	var bottom: String = _pick(bots)
	if top.begins_with("vestido"):
		bottom = ""
	var look := {
		"altura": snappedf(rng.randfn(1.76 if sexo == "m" else 1.63, 0.065), 0.01),
		"peso": snappedf(clampf(rng.randfn(0.45 + (idade - 30) * 0.004, 0.14), 0.15, 0.9), 0.01),
		"musculo": snappedf(clampf(rng.randfn(0.35 if sexo == "m" else 0.25, 0.12), 0.05, 0.8), 0.01),
		"pele": _pick(g.get("peles", ["#d9a582"])), "cabelo": hair, "cabelo_cor": hair_col,
		"blusa": top, "cor_blusa": st.get("cor_fixa", _pick(cols)),
		"calca": bottom, "cor_calca": _pick(g.get("cores_calca", ["#1c2833"])),
		"calcado": _pick(shoes), "cor_calcado": _pick(["#1c1c1c", "#17202a", "#4a2c1d", "#ecf0f1", "#7f8c8d"]),
	}
	if sexo == "m":
		var beards: Array = (DB.looks.get("barba", {}) as Dictionary).keys() if DB.looks.get("barba") is Dictionary else DB.looks.get("barba", ["nenhuma"])
		look["barba"] = "nenhuma" if rng.randf() < 0.45 else _pick(beards)
	if st.get("cinto", false):
		look["cinto"] = true
	if rng.randf() < 0.18 + maxf(0.0, idade - 40) * 0.02:
		look["oculos"] = "grau"
	if bottom == "":
		look.erase("calca")
	return look


func link_relations(staff: Array) -> void:
	## Amizades, rixas e paixões entre quem ainda não tem relação escrita. Pares de mesas vizinhas
	## e de mesmo cargo tendem a ser mais próximos.
	for i in staff.size():
		var a: Employee = staff[i]
		for j in range(i + 1, staff.size()):
			var b: Employee = staff[j]
			if a.relacoes.has(b.id) or b.relacoes.has(a.id):
				# relação escrita à mão de um lado só: espelha com menos força
				if a.relacoes.has(b.id) and not b.relacoes.has(a.id):
					b.relacoes[a.id] = {"amizade": float(a.relacoes[b.id]["amizade"]) * 0.8, "atracao": 0.0}
				elif b.relacoes.has(a.id) and not a.relacoes.has(b.id):
					a.relacoes[b.id] = {"amizade": float(b.relacoes[a.id]["amizade"]) * 0.8, "atracao": 0.0}
				continue
			var base := rng.randfn(0.0, 18.0)
			if a.cargo.get_slice(" ", 0) == b.cargo.get_slice(" ", 0):
				base += 10.0
			base += (a.t("sociabilidade") + b.t("sociabilidade") - 1.0) * 14.0
			base -= absf(a.t("temperamento") - b.t("temperamento")) * 8.0
			if rng.randf() < 0.06:
				base -= 45.0   # rixa
			var am := clampf(base, -80.0, 80.0)
			a.relacoes[b.id] = {"amizade": snappedf(am, 1.0), "atracao": 0.0}
			b.relacoes[a.id] = {"amizade": snappedf(am * rng.randf_range(0.7, 1.1), 1.0), "atracao": 0.0}
			# paixões: raras, às vezes de um lado só
			if absi(a.idade - b.idade) < 14 and rng.randf() < 0.035 * (a.t("romantismo") + b.t("romantismo")):
				var who: Employee = a if rng.randf() < 0.5 else b
				var other: Employee = b if who == a else a
				who.relacoes[other.id]["atracao"] = snappedf(rng.randf_range(40, 80), 1.0)
				if rng.randf() < 0.45:
					other.relacoes[who.id]["atracao"] = snappedf(rng.randf_range(30, 70), 1.0)
