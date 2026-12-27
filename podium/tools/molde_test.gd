extends Node
## Ateliê de uniformes: toda opção em toda peça monta, fica dentro das medidas e aparece no uniforme; a escolha da
## seleção chega aos colegas, a individual não; limpar volta ao desenho do esporte. bash tools/run.sh molde_test
var checks := 0
var failures := 0


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures < 25:
			print("FALHA ", what)


func _kinds() -> Dictionary:
	var o := {}
	for ev: Dictionary in DB.sports:
		var sexo := "f" if str(ev["sexo"]) == "f" else "m"
		if not o.has(ev["kit"] + sexo):
			o[ev["kit"] + sexo] = ev
	return o


func _pessoa(ev: Dictionary, uni: Dictionary, cod := "BRA") -> Dictionary:
	var p: Dictionary = Roster.person(ev, cod, 7).duplicate(true)
	p["spec"]["uni"] = {str(ev["kit"]): uni}
	return p


func _limites(k: Dictionary, sp: Dictionary, o: String) -> void:
	check(float(k["top_sleeve"]) <= 0.995 and float(k["bot_leg"]) >= 0.08 and float(k["bot_leg"]) <= 0.98, o + " mangas e pernas %.2f %.2f" % [k["top_sleeve"], k["bot_leg"]])
	check(float(k["top_hem"]) >= -0.36 and float(k["top_hem"]) <= 0.75, o + " barra %.2f" % k["top_hem"])
	check(float(sp.get("folga_cima", 0.0)) <= 1.76 and float(sp.get("folga_baixo", 0.0)) <= 1.66, o + " folga")
	check(float(k.get("sock", 0.0)) <= 0.95, o + " meia")
	for c: String in Molde.CORES.values():
		check(k.get(c, Color.RED) is Color, o + " cor " + c)


## As peças da pessoa saem com vértices finitos e perto do corpo.
func _malha(p: Dictionary, feito: Array, o: String) -> void:
	var spec := Cast.spec_of(p, feito[0])
	var shape := AthleteBody._shape(spec)
	var pts: PackedVector3Array = shape[0]
	pts = Garment.encosta(pts, AthleteBody._normals(pts, "pele"), AthleteBody._normals(pts, "justa"))
	var n := AthleteBody._normals(pts, "justa")
	for parte: String in ["cima", "baixo"]:
		if not spec.get("tem_" + parte, true):
			continue
		var sobra := float(spec.get("folga_" + parte, 0.0))
		spec["folga"] = sobra
		var part := Garment.build(parte + ("_s" if sobra > 0.0 else "_j"), pts, n, shape[3], spec)
		var v: PackedVector3Array = part.arrays[Mesh.ARRAY_VERTEX]
		var bom := v.size() > 64
		for q in v:
			if not q.is_finite() or q.length() > 3.2:
				bom = false
				break
		check(bom, o + " malha " + parte)


## Os modelos de corpo do editor: cada um é outro corpo, o peso faz sentido e a roupa colada fica encostada na pele.
func _corpos() -> void:
	for sexo: String in ["m", "f"]:
		var pesos := {}
		for id: String in Person.Physique.CORPOS:
			var p: Dictionary = Roster.person(Roster.event("100m_f" if sexo == "f" else "100m"), "BRA", 7).duplicate(true)
			var sp: Dictionary = p["spec"]
			var altura := float(sp["altura"])
			Person.Physique.corpo_modelo(sp, id)
			check(sp["altura"] == altura and sp["corpo_modelo"] == id, "%s %s mantém a altura" % [sexo, id])
			var kg := Person.Physique.weight_kg(sp, sexo == "f")
			pesos[id] = kg
			var imc := kg / altura / altura
			check(imc > 16.5 and imc < 34.0, "%s %s índice de massa %.1f" % [sexo, id, imc])
			var spec := Cast.spec_of(p, Kits.make("atletismo", p)[0])
			var P: PackedVector3Array = AthleteBody._shape(spec)[0]
			var N := AthleteBody._normals(P, "pele")
			var antes := _distancia(P, P, N)
			var depois := _distancia(Garment.encosta(P, N, AthleteBody._normals(P, "justa")), P, N)
			check(depois < 0.0022 and depois < antes * 0.45, "%s %s roupa a %.1f mm da pele (era %.1f)" % [sexo, id, depois * 1000.0, antes * 1000.0])
		check(pesos["fundo"] < pesos["equilibrado"] and pesos["equilibrado"] < pesos["potente"], sexo + " pesos em ordem %s" % pesos)


## Vão médio entre o molde e a pele, em metros.
func _distancia(molde: PackedVector3Array, pele: PackedVector3Array, N: PackedVector3Array) -> float:
	var jv: PackedInt32Array = MhBase._parts["justa"]["v"]
	var soma := 0.0
	for k in jv.size():
		var d := 0.0
		for e in 3:
			var j := Garment._perto[k * 3 + e]
			if j >= 0:
				d += (molde[jv[k]] - pele[j]).dot(N[j]) * Garment._peso[k * 3 + e]
		soma += absf(d)
	return soma / jv.size()


func _ready() -> void:
	Save.dry = true
	Cast.stub = true
	AthleteBody.warm_up()
	_corpos()
	var evs := _kinds()
	var rg := RandomNumberGenerator.new()
	rg.seed = 28
	for chave: String in evs:
		var ev: Dictionary = evs[chave]
		var kind: String = ev["kit"]
		for aba: String in Molde.ABAS:
			for f: Array in Molde.campos(aba, kind):
				var c := str(f[1]).trim_prefix("uni.")
				if not str(f[1]).begins_with("uni.") or c == "alcance":
					continue
				var valores: Array = (f[2] as Dictionary).keys() if f[2] is Dictionary else [f[2][0], f[2][1]]
				if c.begins_with("cor"):
					valores = ["#e8112d"]
				for v: Variant in valores:
					var feito := Kits.make(kind, _pessoa(ev, {c: v}))
					_limites(feito[1], feito[0], "%s %s=%s" % [kind, c, v])
		for i in 3:
			var p := _pessoa(ev, Molde.sorteia(kind, "BRA", rg))
			var feito := Kits.make(kind, p)
			_limites(feito[1], feito[0], kind + " sorteado")
			if i == 0:
				_malha(p, feito, kind + " sorteado")
	_medidas()
	_malhas_do_futebol()
	_selecao()
	_editor()
	print("Ateliê de uniformes · %d peças · %d verificações · %d falhas" % [evs.size(), checks, failures])
	get_tree().quit(int(failures > 0))


## Cada controle muda a medida que o nome dele promete.
func _medidas() -> void:
	var ev := Roster.event("fut_m")
	var de := func(u: Dictionary) -> Array: return Kits.make("futebol", _pessoa(ev, u))
	var base: Array = de.call({})
	check(float(de.call({"folga": 1.0})[0]["folga_cima"]) > float(base[0]["folga_cima"]) * 1.3, "folga da camisa")
	check(float(de.call({"folga2": -1.0})[0]["folga_baixo"]) < float(base[0]["folga_baixo"]) * 0.7, "calção justo")
	check(float(de.call({"barra": 1.0})[1]["top_hem"]) < float(base[1]["top_hem"]) - 0.05, "camisa comprida")
	check(float(de.call({"manga": "longa"})[1]["top_sleeve"]) > 0.9, "manga longa")
	check(float(de.call({"gola": "nadador"})[1]["top_sleeve"]) < 0.0, "nadador sem manga")
	check(int(de.call({"gola": "polo"})[1]["gola"]) == 1, "gola polo")
	check(int(de.call({"estampa": 21})[1]["top_pattern"]) == 21, "xadrez")
	check((de.call({"cor1": "#e8112d"})[1]["top_col"] as Color).is_equal_approx(Color("#e8112d")), "cor da camisa")
	check(int(de.call({"numero": 3})[1]["num_estilo"]) == 3, "número vazado")
	var judo := Roster.event("judo_f")
	check(Kits.make("judogi", _pessoa(judo, {"cor1": "#e8112d"}))[1]["top_col"] == Kits.make("judogi", _pessoa(judo, {}))[1]["top_col"], "o judogi continua branco")
	# com o adversário de vermelho, a camisa vermelha escolhida não entra
	var p := _pessoa(ev, {"cor1": "#e8112d"})
	p["spec"]["evita"] = "e8112d"
	check(not (Kits.make("futebol", p)[1]["top_col"] as Color).is_equal_approx(Color("#e8112d")), "não repete a cor do adversário")


func _malhas_do_futebol() -> void:
	for id: String in ["fut_m", "volei_f", "tenis_f"]:
		var ev := Roster.event(id)
		for c: String in ["modelo", "gola", "manga"]:
			var ops: Dictionary = {"modelo": Molde.MODELOS, "gola": Molde.GOLAS, "manga": Molde.MANGAS}[c]
			for v: String in ops:
				var p := _pessoa(ev, {c: v})
				_malha(p, Kits.make(ev["kit"], p), "%s %s=%s" % [id, c, v])
		for c: String in ["folga", "folga2", "barra", "perna", "cos", "decote", "manga_aj"]:
			for v: float in [-1.0, 1.0]:
				var p := _pessoa(ev, {c: v})
				_malha(p, Kits.make(ev["kit"], p), "%s %s=%+.0f" % [id, c, v])


func _selecao() -> void:
	var ev := Roster.event("fut_m")
	Molde.guarda("BRA", "futebol", {"cor1": "#5a2ca0", "estampa": 14, "folga": 0.0, "alcance": 1})
	var colega := Roster.person(ev, "BRA", 99)
	check(int(Kits.make("futebol", colega)[1]["top_pattern"]) == 14, "a seleção inteira recebe o desenho")
	check(int(Kits.make("futebol", Roster.person(ev, "ARG", 99))[1]["top_pattern"]) != 14, "o outro país não")
	check(not (Save.d["uniformes"]["BRA"]["futebol"] as Dictionary).has("folga"), "campo igual ao padrão não é gravado")
	check(int(Kits.make("futebol", _pessoa(ev, {"estampa": 21}))[1]["top_pattern"]) == 21, "a escolha da pessoa vem por cima")
	Molde.guarda("BRA", "futebol", {})
	check(int(Kits.make("futebol", colega)[1]["top_pattern"]) != 14, "limpar devolve o desenho do esporte")


func _editor() -> void:
	var ed := AthleteEditor.new()
	ed.open("BRA")
	ed.choose(0)
	ed.editing = true
	ed.kind = "futebol"
	var antes: Dictionary = Kits.make("futebol", ed.draft)[1]
	for tab in range(AthleteEditor.UNIFORME, AthleteEditor.UNIFORME + Molde.ABAS.size()):
		ed.step_tab(tab)
		for i in ed.rows().size():
			ed.row = i
			var campo := str(ed.rows()[i][1])
			if campo in ["kit", "sortear_uniforme", "limpar_uniforme"]:
				continue
			var de_antes: Variant = ed.uniforme()[campo.trim_prefix("uni.")]
			ed.adjust(1)
			var depois: Variant = ed.uniforme()[campo.trim_prefix("uni.")]
			if de_antes == depois:
				ed.adjust(-1)
				depois = ed.uniforme()[campo.trim_prefix("uni.")]
			check(de_antes != depois, "o controle %s responde" % campo)
	check(Kits.make("futebol", ed.draft)[1] != antes, "o editor muda o uniforme")
	for i in ed.rows().size():
		if ed.rows()[i][1] == "limpar_uniforme":
			ed.row = i
			ed.adjust(1)
	ed.uniforme()["alcance"] = 0
	check(Kits.make("futebol", ed.draft)[1] == antes, "limpar volta ao começo")
	for i in ed.rows().size():
		if ed.rows()[i][1] == "sortear_uniforme":
			ed.row = i
			for v in 6:
				ed.adjust(1)
				check(str(ed.uniforme()["cor1"]) != "", "o sorteio escolhe cor")
	ed.uniforme()["alcance"] = 1
	ed._guarda_uniformes()
	check((Save.d["uniformes"]["BRA"] as Dictionary).has("futebol"), "salvar para a seleção")
	check(not (ed.draft["spec"]["uni"] as Dictionary).has("futebol"), "e a ficha fica limpa")
	(Save.d["uniformes"] as Dictionary).erase("BRA")
