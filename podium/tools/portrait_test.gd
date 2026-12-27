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
	var bancos := {}
	for c: Dictionary in DB.countries:
		var code: String = c["cod"]
		var key: String = c["nomes"]
		sets[code] = true
		bancos[key] = true
		var pool: Dictionary = DB.names[key]
		for part: String in ["m","f","s"]:
			var unique := {}
			for name_part: String in pool[part]:
				unique[name_part.strip_edges()] = true
			check(unique.size() == pool[part].size() and not unique.has("") and unique.size() >= 12, "lista %s de %s" % [part,code])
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
				check(AthleteEditor.CUTS.has(sp["cabelo"]), "corte no editor " + str(sp["cabelo"]))
				check(AthleteEditor.BEARDS.has(sp["barba_tipo"]), "barba no editor " + str(sp["barba_tipo"]))
				cuts[sp["cabelo"]] = true
				tones[sp["pele"]] = true
				faces[hash(sp["etnia"])] = true
			check(cuts.size() >= 5 and tones.size() >= 18 and faces.size() >= 10, "variedade em %s, %s" % [code,id])
	check(bancos.size() >= 105, "%d repertórios de nomes" % bancos.size())
	_editor()
	_groom()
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
				if ed.options(field) != null and path not in ["kit", "modelo"]:
					check(ed.group(path).has(path.get_slice(".",path.count("."))), "campo " + path)
		ed.step_tab(AthleteEditor.PANELS.keys().find("Corpo"))
		ed.row = ed.rows().size()-1
		var initial := ed.draft.duplicate(true)
		var choices := ed.body_choices()
		var used := {}
		for id: String in choices:
			ed.apply_body(id)
			var card := ed.draft
			check(card.spec.origem_corpo == id, "aplicar porte " + id)
			check(card.spec.retrato == initial.spec.retrato and card.spec.pele == initial.spec.pele and card.spec.cabelo == initial.spec.cabelo,"identidade " + id)
			check(card.spec.altura >= 1.50 and card.spec.altura <= 2.10 and card.spec.porte.contornos.size() == 6, "medidas " + id)
			check(card.traco == initial.traco and card.spec.idade == initial.spec.idade and card.spec.caimento == initial.spec.caimento,"preservar edição " + id)
			used[card.spec.altura] = true
			ed.draft = ed.history.pop_back()
		check(used.size() > 12 and ed.draft == initial, "variedade e desfazer")
		ed.adjust(1)
		var id_first: String = ed.draft.spec.origem_corpo
		ed.adjust(1)
		ed.adjust(-1)
		check(ed.draft.spec.origem_corpo == id_first and ed.draft.spec == ed.history[1].spec, "perfil repetível")
		print("Porte por prova ", ed.draft.sexo, " · ", choices.size()," bases")
		ed.draft = initial.duplicate(true)
		ed.history.clear()
		ed.step_tab(AthleteEditor.PANELS.keys().find("Variações"))
		var before := ed.draft.duplicate(true)
		for row in ed.rows().size():
			ed.row = row
			ed.adjust(1)
			var whole: bool = ed.rows()[row][1] == "modelo"
			for prop: String in (["semente","forca","pais","nome","sobrenome"] if whole else ["semente","forca","mao","traco","pais"]):
				check(ed.draft[prop] == before[prop], "preservar " + prop)
			if row < 3:
				check(ed.draft["spec"] == before["spec"], "nome sem alterar visual")
			elif row < 8:
				check(ed.draft["visual"] == before["visual"] and ed.draft["spec"]["porte"] == before["spec"]["porte"], "variação local")
			ed.draft = ed.history.pop_back()
			check(ed.draft == before, "desfazer")
		_choices(ed)


## Grade de escolha, refazer, cópia da ficha, tatuagens e acessórios.
func _choices(ed: AthleteEditor) -> void:
	var keep := ed.draft.duplicate(true)
	ed.history.clear()
	ed.future.clear()
	for tab in AthleteEditor.PANELS.size():
		ed.step_tab(tab)
		for i in ed.rows().size():
			ed.row = i
			var path: String = ed.rows()[i][1]
			var cfg: Variant = ed.options(ed.rows()[i])
			if not cfg is Dictionary:
				continue
			var kit := ed.kind
			ed.open_picker()
			check(ed.picking, "abrir a grade de " + path)
			ed.pick((cfg as Dictionary).size() - 1)
			ed.close_picker(false)
			check(ed.draft == keep and ed.kind == kit and ed.history.is_empty(), "cancelar a grade de " + path)
			if path == "kit":
				continue
			ed.open_picker()
			ed.pick(0)
			ed.pick((cfg as Dictionary).size() - 1)
			var chosen := ed.draft.duplicate(true)
			ed.close_picker(true)
			if chosen != keep:
				check(ed.history.size() == 1, "uma etapa de desfazer em " + path)
				ed.undo(true)
				check(ed.draft == keep, "desfazer a grade de " + path)
				ed.undo(false)
				check(ed.draft == chosen, "refazer a grade de " + path)
				ed.undo(true)
			ed.future.clear()
	check(ed.draft == keep, "ficha intacta depois das grades")
	# ordem das abas: todas aparecem uma vez só
	var seen: Array = AthleteEditor.FIELD_ORDER.duplicate()
	seen.sort()
	check(seen == range(AthleteEditor.PANELS.size()), "todas as abas têm assunto")
	# peça escolhida vale onde a modalidade usa
	var sp: Dictionary = ed.draft["spec"]
	sp["ac_manga"] = 3
	sp["ac_munheq"] = 1
	sp["tat_perna"] = 3
	sp["tat_pescoco"] = 2
	var k := Extras.pick("basquete", ed.draft)
	check((k["sleeve"] as Vector4).x == 1.0 and (k["sleeve"] as Vector4).y == 1.0, "manga nos dois braços")
	check((k["wrist"] as Vector2).x > 0.0 and (k["wrist"] as Vector2).y == 0.0, "munhequeira no braço esquerdo")
	check((k["tattoo"] as Vector4i).z == 3 and (k["tattoo"] as Vector4i).w == 2, "tatuagem de perna e pescoço")
	sp["ac_manga"] = 0
	check((Extras.pick("basquete", ed.draft)["sleeve"] as Vector4).x == 0.0, "sem manga")
	ed.draft = keep


## Todo corte selecionável possui malha ou comprimento de máquina.
## O desenho da barba é medido em torno da boca, em metros.
func _groom() -> void:
	var ed := AthleteEditor.new()
	ed.open("BRA")
	ed.choose(0)
	ed.step_tab(AthleteEditor.PANELS.keys().find("Cabelo"))
	ed.row = 0
	var cuts := {}
	for i in AthleteEditor.CUTS.size():
		ed.adjust(1)
		var style := str(ed.draft["spec"]["cabelo"])
		check(AthleteBody.FIOS.has(style) or AthleteBody.CUTS.has(style) or style == "careca", "malha de " + style)
		cuts[style] = true
	check(cuts.size() == AthleteEditor.CUTS.size(), "ciclo dos cortes")
	ed.step_tab(AthleteEditor.PANELS.keys().find("Barba"))
	ed.row = 0
	var beards := {}
	var masks := {}
	for i in AthleteEditor.BEARDS.size():
		ed.adjust(1)
		var sp: Dictionary = ed.draft["spec"]
		var style := str(sp["barba_tipo"])
		beards[style] = true
		if style.is_empty():
			check(AthleteBody._beard_len(sp) == 0.0, "rosto sem barba")
			continue
		if style == "por_fazer":
			check(sp["barba_comp"] > 0.0 and AthleteBody._beard_len(sp) == 0.0, "sombra de barba")
			ed.row = 2
			ed.adjust(0, 0.0)
			var light := AthleteBody._stubble(sp)
			ed.adjust(0, 1.0)
			check(AthleteBody._stubble(sp) > light, "comprimento da barba por fazer")
			ed.row = 0
			continue
		check(AthleteBody._beard_len(sp) > 0.0, "comprimento de " + style)
		var samples := PackedByteArray()
		for ix in 32:
			for iy in range(-30, 35):
				var coverage := AthleteBody._beard_mask(style, 0.002 * ix, 0.002 * iy, 0.054 * ix, 0.0, 0.0)
				check(coverage >= 0.0 and coverage <= 1.0, "cobertura de " + style)
				samples.append(roundi(coverage * 255.0))
		check(samples.has(255) or samples.has(254), "densidade de " + style)
		if style in ["chevron","balbo","ancora","caixa","italiana","bigode","cavanhaque","cheia"]:
			check(not masks.has(hash(samples)), "silhueta repetida de " + style)
			masks[hash(samples)] = style
	check(beards.size() == AthleteEditor.BEARDS.size(), "ciclo das barbas")
	ed.draft["spec"]["cabelo"] = "burst"
	ed.draft["spec"]["barba_tipo"] = "italiana"
	ed.draft["spec"]["barba_comp"] = 0.014
	PlayerLooks.store(ed.slot(), ed.draft)
	var old: Dictionary = ed.draft["spec"]
	Save.d["atletas"] = JSON.parse_string(JSON.stringify(Save.d["atletas"]))
	ed.choose(0)
	for field in ["barba_tipo", "cabelo"]:
		check(ed.draft["spec"][field] == old[field], "restaurar " + field)
