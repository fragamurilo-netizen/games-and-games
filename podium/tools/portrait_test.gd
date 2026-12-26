extends Node
## Listas locais, diversidade e edição das fichas sem montar malhas nem gravar o jogo.
## bash tools/run.sh portrait_test
var failures := 0


func check(ok: bool, message: String) -> void:
	if not ok:
		print("FALHOU ", message)
		failures += 1


func _ready() -> void:
	Save.dry = true
	Save.d["atletas"] = {}
	seed(421)
	var expected := randi()
	seed(421)
	var sets := {}
	for c: Dictionary in DB.countries:
		var code: String = c["cod"]
		var key: String = c["nomes"]
		check(not sets.has(key), "repertório próprio de " + code)
		sets[key] = true
		var pool: Dictionary = DB.names[key]
		for part: String in ["m","f","s"]:
			var unique := {}
			for name_part: String in pool[part]:
				unique[name_part.strip_edges()] = true
			check(unique.size() == pool[part].size() and not unique.has("") and unique.size() >= 20, "lista %s de %s" % [part,code])
		if pool.has("sf"):
			check(pool["sf"].size() == pool["s"].size(), "flexões de " + code)
		for id: String in ["100m", "100m_f"]:
			var ev := Roster.event(id)
			var cuts := {}
			var tones := {}
			var faces := {}
			for sd in 32:
				var a := Roster.person(ev, code, sd)
				var sp: Dictionary = a["spec"]
				var surnames: Array = pool.get("sf",pool["s"]) if a["sexo"] == "f" else pool["s"]
				check(a["sobrenome"] in surnames and a["nome"] in pool[a["sexo"]], "nome de " + code)
				check(a == Roster.person(ev, code, sd), "identidade de " + code)
				var weights := 0.0
				for w: float in sp["etnia"].values():
					weights += w
				check(is_equal_approx(weights,1.0), "pesos do rosto de " + code)
				cuts[sp["cabelo"]] = true
				tones[sp["pele"]] = true
				faces[hash(sp["etnia"])] = true
			check(cuts.size() >= 5 and tones.size() >= 18 and faces.size() >= 10, "variedade em %s, %s" % [code,id])
	_editor()
	check(randi() == expected, "o editor ou a ficha alterou o sorteio da prova")
	print("%d delegações, %d abas, %d falhas" % [sets.size(), AthleteEditor.PANELS.size(), failures])
	get_tree().quit(0 if failures == 0 else 1)


func _editor() -> void:
	var ed := AthleteEditor.new()
	ed.open("BRA")
	ed._roll.seed = 291
	for i in 2:
		ed.choose(i)
		if i == 1:
			ed.draft["spec"].erase("retrato")
		else:
			ed.draft["spec"]["retrato"].erase("tempora")
		PlayerLooks.store(ed.slot(), ed.draft)
		Save.d["atletas"] = JSON.parse_string(JSON.stringify(Save.d["atletas"]))
		ed.choose(i)
		var sp: Dictionary = ed.draft["spec"]
		check(sp["retrato"]["tempora"] == 0.0, "perfil antigo")
		for tab in AthleteEditor.PANELS.size():
			ed.step_tab(tab)
			for field: Array in ed.rows():
				var path: String = field[1]
				if ed.options(field) != null and path != "kit":
					check(ed.group(path).has(path.get_slice(".",path.count("."))), "campo " + path)
		ed.step_tab(AthleteEditor.PANELS.keys().find("Variações"))
		var before := ed.draft.duplicate(true)
		for row in ed.rows().size():
			ed.row = row
			ed.adjust(1)
			for prop: String in ["semente","forca","mao","traco","pais"]:
				check(ed.draft[prop] == before[prop], "preservar " + prop)
			if row < 3:
				check(ed.draft["spec"] == before["spec"], "nome sem alterar visual")
			elif row < 8:
				check(ed.draft["visual"] == before["visual"] and ed.draft["spec"]["porte"] == before["spec"]["porte"], "variação local")
			ed.draft = ed.history.pop_back()
			check(ed.draft == before, "desfazer")
