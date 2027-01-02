extends SceneTree
## Prova das tatuagens originais: todo desenho abre, todo lugar do corpo tem peça grande e pequena, a importação recusa lixo,
## o ponto da pele anda para o lado certo e o sorteio dos atletas gerados sai variado, estável e editável.

var checks := 0
var fails := 0


func verify(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		if fails < 30:
			print("FALHA ", text)


func _init() -> void:
	var all := InkCatalog.all()
	verify(all.size() > 300, "Menos de 300 desenhos: %d" % all.size())
	var ids := {}
	for card: Dictionary in all:
		verify(not ids.has(card.id), "Repetido " + String(card.id))
		ids[card.id] = true
		for name: String in ([card.id, card.id + "_d"] if card.has("par") else [card.id]):
			verify(InkPlate.plate_of({"m": name, "cm": 9.0}) == name, "Sem chapa " + name)
			var art := InkPlate.image(name, 1)
			verify(art != null and art.get_width() > 20 and art.detect_alpha() != Image.ALPHA_NONE, "Chapa vazia " + name)
		verify(not String(card.nome).is_empty() and not String(card.estilo).is_empty() and float(card.cm) >= 1.0, "Ficha " + String(card.id))
		for zone: String in card.partes:
			verify(InkCatalog.ROOM.has(zone), "Lugar desconhecido %s em %s" % [zone, card.id])
	for zone: String in InkCatalog.ZONES:
		var list := InkCatalog.for_zone(zone)
		verify(list.size() >= 14, "Poucos desenhos em " + zone)
		var cms := list.map(func(c: Dictionary) -> float: return float(c.cm))
		verify(float(cms.max()) >= 2.0 * float(cms.min()), "Só um tamanho em " + zone)
	# O que vem de fora não traz chave estranha nem peça fora do lugar.
	var junk := InkCatalog.clean([{"z": "pec", "m": "ancora", "cm": 9999, "x": INF, "s": -3, "g": "a", "extra": 1}, {"z": "lua", "m": "ancora"}, {"z": "pec", "m": "nada"}, 7, "x", {"z": "back", "s": -1, "m": "fenix"}])
	verify(junk.size() == 2 and junk[0].cm <= 22.0 and junk[0].x == 0.0 and not junk[0].has("extra") and junk[1].s == 1, "Limpeza " + str(junk))
	verify(InkCatalog.clean({"a": 1}).is_empty() and InkCatalog.clean(null).is_empty(), "Limpeza de lixo")
	# x vai para a direita de quem olha e y para baixo.
	for zone: String in InkSkin.ZONES:
		for s: float in [1.0, -1.0]:
			var a := InkSkin.anchor(zone, s, 0.0, 0.0)
			verify(not a.is_empty(), "Sem ponto em " + zone)
			if a.is_empty():
				continue
			var out: Vector3 = a[1]
			var up: Vector3 = a[2]
			var right := up.cross(out)
			var bx := InkSkin.anchor(zone, s, 1.5, 0.0)
			var by := InkSkin.anchor(zone, s, 0.0, 1.5)
			verify(not bx.is_empty() and ((bx[0] as Vector3) - (a[0] as Vector3)).dot(right) > 0.05, "x trocado em %s %d" % [zone, int(s)])
			verify(not by.is_empty() and ((by[0] as Vector3) - (a[0] as Vector3)).dot(up) < -0.05, "y trocado em %s %d" % [zone, int(s)])
	_people()
	print("Tatuagens • %d desenhos, %d verificações, %d falhas" % [all.size(), checks, fails])
	quit(int(fails > 0))


func _people() -> void:
	var seen := {}
	var outfits := {}
	var zones := {}
	var count := {1: 0, 2: 0, 3: 0}
	var face := 0
	var lands := InkWear.TASTE.keys()
	var total := 1500
	for i in total:
		var n := 1 + i % 3
		var fem := i % 4 == 0
		var land: String = lands[i % lands.size()]
		var list := InkWear.outfit(731 + 1297 * i, n, land, fem, 19 + i % 20)
		count[n] += list.size()
		verify(not list.is_empty() and list.size() <= InkCatalog.LIMIT, "Quantidade %d em %s" % [list.size(), land])
		verify(InkCatalog.clean(JSON.parse_string(JSON.stringify(list))) == list, "Salvar e abrir muda a peça")
		if i < 60:
			verify(InkWear.outfit(731 + 1297 * i, n, land, fem, 19 + i % 20) == list, "Sorteio instável")
		outfits[hash(list)] = true
		var has_face := false
		for pc: Dictionary in list:
			seen[pc.m] = int(seen.get(pc.m, 0)) + 1
			zones[pc.z] = int(zones.get(pc.z, 0)) + 1
			has_face = has_face or pc.z in ["rosto", "cabeca"]
			verify(pc.z in InkCatalog.find(pc.m).partes, "%s não é de %s" % [pc.m, pc.z])
			verify(not fem or pc.z not in ["pec", "chest", "sternum"], "Peça coberta pelo top")
			if InkCatalog.find(pc.m).tema == "polinésio" and land not in ["pacifico"]:
				seen["fora"] = int(seen.get("fora", 0)) + 1
		face += int(has_face)
	verify(outfits.size() > total * 0.985, "Pessoas iguais: %d" % outfits.size())
	verify(seen.size() > InkCatalog.all().size() * 0.9, "Desenhos que ninguém usa: %d de %d" % [seen.size(), InkCatalog.all().size()])
	verify(face < total * 0.07 and face > 0, "Rosto e cabeça: %d" % face)
	var unused := InkCatalog.all().filter(func(c: Dictionary) -> bool: return not seen.has(c.id)).map(func(c: Dictionary) -> String: return c.id)
	print("Peças por pessoa: poucas %.1f, várias %.1f, muitas %.1f; rosto ou cabeça em %.1f%%; %d desenhos usados" % [count[1] * 3.0 / total, count[2] * 3.0 / total, count[3] * 3.0 / total, 100.0 * face / total, seen.size()])
	print("Lugares ", zones, "\nSem uso ", unused)
	# No nascimento: troca a quantidade pelas peças e não mexe em quem já tem tinta.
	var f := Fighter.new()
	f.sex = "m"
	f.nation = "BRA"
	f.face_seed = 99
	f.look = {"tt": 3}
	f.vida = {"rep": {"treino": true}}
	InkWear.design(f, 25)
	verify(int(f.look.tt) == 0 and (f.look.tinta as Array).size() > 5, "Nascimento " + str(f.look))
	var copy := f.look.duplicate(true)
	InkWear.design(f, 30)
	verify(copy == f.look, "Refez a tinta de quem já tem")
	var back := Fighter.from_dict(JSON.parse_string(JSON.stringify(f.to_dict())))
	verify(InkCatalog.clean(back.look.tinta) == f.look.tinta, "Recarga")
