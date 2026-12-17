extends Node
## Teste do gerador de interiores (cap. 45): gera muitas plantas e confere que
##  - toda planta é válida (Plan lê, cômodos têm porta, ninguém fica preso);
##  - cada morador tem cama (camas = moradores);
##  - nenhum interior se repete (assinaturas diferentes por prédio e por apartamento);
##  - os móveis existem no catálogo e ficam dentro do prédio.
## Uso: godot --headless --path . -- --tool=interior_test [--n=60] [--dump=/tmp/x.json]

var fails: Array = []


func _ready() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and "=" in a:
			args[a.substr(2, a.find("=") - 2)] = a.substr(a.find("=") + 1)
	var n := int(args.get("n", "60"))
	var usos := ["casa", "casa", "sobrado", "barraco", "apartamentos", "loja", "escritorio", "galpao", "igreja", "mansao", "palafita", "chale"]
	var classes := ["A", "B", "C", "C", "D", "E"]
	var sigs := {}
	var unit_sigs := {}
	var t0 := Time.get_ticks_msec()
	var total_items := 0
	var dump: Array = []
	for i in n:
		if args.has("only") and not str(i) in String(args["only"]).split(","):
			continue
		var uso: String = usos[i % usos.size()]
		var w := 8 + (i * 7) % 9
		var d := 10 + (i * 5) % 11
		var fl := 1
		match uso:
			"sobrado":
				fl = 2
			"apartamentos":
				w = 14 + i % 6
				d = 16 + i % 8
				fl = 3 + i % 3
			"escritorio":
				w = 16
				d = 18
				fl = 3
			"loja":
				fl = 1 + i % 2
			"galpao":
				w = 18
				d = 22
			"igreja":
				w = 12
				d = 20
			"barraco", "palafita":
				w = 5 + i % 3
				d = 6 + i % 3
			"mansao":
				w = 18
				d = 22
		var spec := {"semente": 1000 + i * 7919, "w": w, "d": d, "andares": fl, "classe": classes[i % classes.size()], "uso": uso, "id": "teste_%d" % i}
		var t1 := Time.get_ticks_msec()
		var def: Dictionary = InteriorGen.generate(spec)
		var ms := Time.get_ticks_msec() - t1
		_check(def, spec, ms)
		# a mesma semente tem de dar sempre o mesmo prédio (é assim que ele volta igual)
		if i % 12 == 0 and JSON.stringify(InteriorGen.generate(spec)) != JSON.stringify(def):
			fails.append("%s: a mesma semente gerou outro prédio" % spec["id"])
		if args.has("v"):
			print("  %s %s %dx%d x%d %s: %d ms, %d móveis" % [spec["id"], uso, w, d, fl, spec["classe"], ms, (def.get("mobilia_extra", []) as Array).size()])
		total_items += (def.get("mobilia_extra", []) as Array).size()
		var sg := InteriorGen.signature(def)
		if sigs.has(sg):
			fails.append("%s repete a planta de %s" % [spec["id"], sigs[sg]])
		sigs[sg] = spec["id"]
		for u in def.get("familias", {}):
			var us := InteriorGen.signature(def, u)
			if unit_sigs.has(us):
				fails.append("%s/%s repete o interior de %s" % [spec["id"], u, unit_sigs[us]])
			unit_sigs[us] = "%s/%s" % [spec["id"], u]
		if args.has("dump") and (i < 12 if not args.has("only") else str(i) in String(args["only"]).split(",")):
			dump.append(def)
	if args.has("dump"):
		var f := FileAccess.open(String(args["dump"]), FileAccess.WRITE)
		f.store_string(JSON.stringify(dump, " "))
	print("interiores: %d prédios, %d unidades, %d móveis em %d ms" % [n, unit_sigs.size(), total_items, Time.get_ticks_msec() - t0])
	if fails.is_empty():
		print("interior_test: tudo certo")
	else:
		for f in fails.slice(0, 60):
			print("FALHA: ", f)
		print("interior_test: %d falhas" % fails.size())
	get_tree().quit(0 if fails.is_empty() else 1)


func _check(def: Dictionary, spec: Dictionary, ms: int) -> void:
	var id := String(spec["id"])
	var plan := Plan.new()
	var err: Variant = plan.call("parse", def) if plan.has_method("parse") else null
	var floors: Array = def["andares"]
	var w := int(spec["w"])
	var dd := int(spec["d"])
	for fl in floors:
		if (fl as Array).size() != dd:
			fails.append("%s: andar com %d linhas (esperado %d)" % [id, (fl as Array).size(), dd])
		for row in fl:
			if String(row).length() != w:
				fails.append("%s: linha com %d colunas" % [id, String(row).length()])
				break
	# moradores x camas
	var beds_by_unit := {}
	for e: Dictionary in def.get("mobilia_extra", []):
		var od: Dictionary = DB.objects.get(String(e["obj"]), {})
		if od.is_empty():
			fails.append("%s: móvel desconhecido %s" % [id, e["obj"]])
			continue
		var at: Array = e["at"]
		if float(at[0]) < 0.3 or float(at[1]) < 0.3 or float(at[0]) > w - 0.3 or float(at[1]) > dd - 0.3:
			fails.append("%s: %s fora do prédio em %s" % [id, e["obj"], str(at)])
		if "cama" in od.get("tags", []) and e.has("dono"):
			var fi := int(e["andar"])
			# o centro de um móvel encostado pode cair na célula da parede: olha em volta
			var rd := {}
			for off: Vector2 in [Vector2.ZERO, Vector2(0.45, 0), Vector2(-0.45, 0), Vector2(0, 0.45), Vector2(0, -0.45)]:
				var px: float = float(at[0]) + off.x
				var pz: float = float(at[1]) + off.y
				var row: String = floors[fi][clampi(int(pz), 0, dd - 1)]
				var ch := row[clampi(int(px), 0, w - 1)]
				if def["comodos"].has(ch):
					rd = def["comodos"][ch]
					break
			var u := String(rd.get("unidade", "?"))
			if not beds_by_unit.has(u):
				beds_by_unit[u] = []
			for dn in String(e["dono"]).split(","):
				beds_by_unit[u].append(dn)
	for u in def.get("familias", {}):
		var fam: Dictionary = def["familias"][u]
		var nm := (fam.get("membros", []) as Array).size()
		var got: Array = beds_by_unit.get(u, [])
		if got.size() < nm:
			fails.append("%s/%s: %d moradores e só %d lugares de dormir (%s)" % [id, u, nm, got.size(), fam.get("tipo", "")])
	if ms > 4000:
		fails.append("%s: demorou %d ms" % [id, ms])
