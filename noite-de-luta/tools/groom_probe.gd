extends SceneTree
## Quais cortes e barbas aparecem num elenco masculino gerado (para comparar com o UFC de verdade).
func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var w := GameWorld.new()
	w.rng.seed = 91731
	var divisions := ["M57", "M61", "M66", "M70", "M77", "M84", "M93", "M120"]
	var hs := {}
	var bd := {}
	var n := 2000
	var looked := 0
	for i in n:
		var f := FighterGenerator.make(w, divisions[i % divisions.size()], 65, 21 + i % 17)
		if f.look.has("hs") or f.look.has("bd"):
			looked += 1
		var ft := FaceGen.features(f.face_seed, f.eth, w.age_of(f), f.look)
		var h: String = FaceGen.HAIR_STYLES[int(ft.style)]
		var b: String = FaceGen.BEARDS[int(ft.beard)]
		hs[h] = int(hs.get(h, 0)) + 1
		bd[b] = int(bd.get(b, 0)) + 1
	print("look fixo: ", looked)
	var cat := {}
	for k: String in hs.keys():
		var c := "outros"
		var l := k.to_lower()
		if k == "Careca":
			c = "careca"
		elif l.begins_with("raspado") or l.begins_with("máquina") or l.begins_with("buzz") or k in ["Militar", "Corte César", "Esponja"]:
			c = "máquina/militar"
		elif k in FaceGen.LONG_STYLE_NAMES:
			c = "longo/preso"
		elif k in FaceGen.FLASHY_STYLE_NAMES:
			c = "chamativo"
		elif l.find("degradê") >= 0 or l.find("curto") >= 0 or l.find("crop") >= 0 or l.find("social") >= 0 or l.find("navalhado") >= 0 or l.find("fade") >= 0:
			c = "curto com degradê"
		cat[c] = int(cat.get(c, 0)) + int(hs[k])
	for c in cat:
		print("CAT %-20s %5.1f%%" % [c, 100.0 * int(cat[c]) / n])
	var bcat := {}
	for k: String in bd.keys():
		var c := "outras"
		var l := k.to_lower()
		if k == "Sem barba":
			c = "sem barba"
		elif l.find("por fazer") >= 0 or l.find("três dias") >= 0 or k in ["Penugem", "Rala", "Rala desigual", "Falhada de jovem", "Queixo sombreado", "Sombra no queixo", "Buço", "Barba de uma semana", "Cerrada", "Barba de três dias"]:
			c = "por fazer"
		elif l.find("cavanhaque") >= 0 or l.find("bigode") >= 0 or l.find("mosca") >= 0 or l.find("desenhada") >= 0 or l.find("contorno") >= 0:
			c = "cavanhaque/bigode/contorno"
		elif l.find("curta") >= 0 or l.find("cheia") >= 0 or l.find("média") >= 0 or l.find("barba") >= 0 or l.find("quadrada") >= 0 or l.find("aparada") >= 0:
			c = "barba de verdade"
		bcat[c] = int(bcat.get(c, 0)) + int(bd[k])
	for c in bcat:
		print("BCAT %-28s %5.1f%%" % [c, 100.0 * int(bcat[c]) / n])
	for d: Dictionary in [hs, bd]:
		var keys := d.keys()
		keys.sort_custom(func(a, b): return int(d[a]) > int(d[b]))
		var acc := 0
		for k in keys.slice(0, 30):
			acc += int(d[k])
			print("%5.1f%%  %s" % [100.0 * int(d[k]) / n, k])
		print("top30 = %.1f%%, tipos = %d" % [100.0 * acc / n, keys.size()])
		print("----")
	quit()
