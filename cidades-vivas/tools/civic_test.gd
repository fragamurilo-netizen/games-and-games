extends Node
## Teste dos prédios de serviço (escolas, saúde, bombeiros, polícia, hotéis, mercados, salas,
## kitnets e prédios altos). Para cada uso gera vários portes e classes e confere que:
##  - a planta é válida (linhas e colunas do tamanho certo, móveis do catálogo dentro do prédio);
##  - todo cômodo é alcançável a pé a partir da porta da rua (escadas ligam os andares);
##  - os cômodos e móveis que definem o uso estão lá (sala de aula com carteiras, leito, cela...);
##  - nenhum prédio e nenhuma unidade se repetem; a mesma semente dá o mesmo prédio.
## Uso: godot --headless --path . -- --tool=civic_test [--v] [--dump=/tmp/x.json]

var fails: Array = []

const DIRS := {"N": Vector2i(0, -1), "S": Vector2i(0, 1), "E": Vector2i(1, 0), "W": Vector2i(-1, 0)}

## uso: [[w, d, andares, classe], ...]
const CASES := {
	"escola": [[50, 24, 2, "C"], [36, 20, 1, "D"], [60, 26, 3, "B"], [44, 22, 2, "A"], [30, 18, 1, "E"]],
	"creche": [[18, 16, 1, "C"], [24, 18, 1, "B"], [16, 14, 1, "D"]],
	"faculdade": [[56, 24, 4, "B"], [44, 22, 3, "A"]],
	"posto_saude": [[18, 14, 1, "C"], [22, 16, 1, "D"], [16, 14, 1, "B"]],
	"upa": [[30, 22, 1, "C"], [34, 24, 1, "B"]],
	"hospital": [[40, 24, 4, "C"], [36, 22, 5, "A"], [44, 26, 3, "D"], [30, 22, 6, "B"], [42, 30, 1, "D"], [34, 26, 2, "C"]],
	"bombeiros": [[26, 22, 2, "C"], [30, 24, 2, "B"]],
	"delegacia": [[24, 18, 2, "C"], [22, 16, 1, "D"]],
	"base_policia": [[10, 8, 1, "D"], [12, 9, 1, "E"]],
	"batalhao": [[40, 26, 2, "C"]],
	"hotel": [[22, 20, 5, "B"], [26, 22, 8, "A"], [16, 18, 4, "C"], [14, 14, 3, "D"]],
	"pousada": [[16, 14, 2, "B"], [20, 16, 2, "C"], [14, 12, 1, "A"]],
	"supermercado": [[30, 36, 1, "C"], [24, 28, 1, "D"], [36, 40, 1, "A"], [20, 24, 1, "B"]],
	"atacarejo": [[48, 44, 1, "C"]],
	"salas_comerciais": [[18, 20, 6, "B"], [16, 18, 4, "C"], [22, 22, 8, "A"]],
	"kitnets": [[14, 18, 4, "D"], [12, 16, 3, "E"], [16, 20, 5, "C"]],
	"apartamentos_alto": [[22, 22, 6, "A"], [24, 20, 8, "A"]],
}

## o que não pode faltar em cada uso: tipos de cômodo e objetos
const MUST := {
	"escola": {"comodos": ["sala_aula", "refeitorio", "cozinha_industrial"], "obj": ["lousa|lousa_branca"]},
	"faculdade": {"comodos": ["sala_aula_faculdade", "biblioteca"], "obj": ["carteira_universitaria"]},
	"creche": {"comodos": ["bercario"], "obj": ["mesinha_infantil"]},
	"posto_saude": {"comodos": ["consultorio"], "obj": ["balcao_recepcao_hospital"]},
	"upa": {"comodos": ["sala_emergencia", "consultorio"], "obj": ["balcao_recepcao_hospital"]},
	"hospital": {"comodos": ["centro_cirurgico"], "obj": ["leito_hospitalar", "mesa_cirurgica"]},
	"bombeiros": {"comodos": ["garagem_viaturas", "alojamento"], "obj": ["armario_epi"]},
	"delegacia": {"comodos": ["cela", "cartorio"], "obj": ["balcao_atendimento_policia", "cama_concreto"]},
	"base_policia": {"comodos": [], "obj": ["balcao_atendimento_policia"]},
	"batalhao": {"comodos": ["alojamento", "armaria"], "obj": ["armario_armas"]},
	"hotel": {"comodos": ["quarto_hotel", "lobby_hotel"], "obj": ["balcao_recepcao_hotel", "quadro_chaves"]},
	"pousada": {"comodos": ["quarto_hotel"], "obj": ["balcao_recepcao_hotel"]},
	"supermercado": {"comodos": ["loja", "estoque"], "obj": ["checkout_mercado", "gondola_alta"]},
	"atacarejo": {"comodos": ["loja"], "obj": ["porta_palete", "checkout_mercado"]},
	"salas_comerciais": {"comodos": ["sala_comercial"], "obj": []},
	"kitnets": {"comodos": [], "obj": []},
	"apartamentos_alto": {"comodos": ["salao_festas"], "obj": []},
}


func _ready() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and "=" in a:
			args[a.substr(2, a.find("=") - 2)] = a.substr(a.find("=") + 1)
		elif a.begins_with("--"):
			args[a.substr(2)] = "1"
	var sigs := {}
	var unit_sigs := {}
	var dump: Array = []
	var t0 := Time.get_ticks_msec()
	var n := 0
	var items := 0
	var seed_i := 0
	for uso: String in CASES:
		if args.has("uso") and not uso in String(args["uso"]).split(","):
			continue
		for cs: Array in CASES[uso]:
			seed_i += 1
			var spec := {"semente": 7000 + seed_i * 104729, "w": cs[0], "d": cs[1], "andares": cs[2], "classe": cs[3],
				"uso": uso, "id": "%s_%d" % [uso, seed_i]}
			var t1 := Time.get_ticks_msec()
			var def: Dictionary = InteriorGen.generate(spec)
			var ms := Time.get_ticks_msec() - t1
			n += 1
			items += (def.get("mobilia_extra", []) as Array).size()
			_check(def, spec, ms)
			if seed_i % 5 == 0 and JSON.stringify(InteriorGen.generate(spec)) != JSON.stringify(def):
				fails.append("%s: a mesma semente gerou outro prédio" % spec["id"])
			var sg := InteriorGen.signature(def)
			if sigs.has(sg):
				fails.append("%s repete a planta de %s" % [spec["id"], sigs[sg]])
			sigs[sg] = spec["id"]
			for u in def.get("familias", {}):
				var us := InteriorGen.signature(def, u)
				if unit_sigs.has(us):
					fails.append("%s/%s repete o interior de %s" % [spec["id"], u, unit_sigs[us]])
				unit_sigs[us] = "%s/%s" % [spec["id"], u]
			if args.has("v"):
				var tipos := {}
				for ch in def["comodos"]:
					var t := String(def["comodos"][ch]["tipo"])
					tipos[t] = int(tipos.get(t, 0)) + 1
				print("  %s %dx%d x%d %s: %d ms, %d cômodos, %d móveis, %d empregos — %s" % [spec["id"], cs[0], cs[1], cs[2], cs[3], ms,
					def["comodos"].size(), (def.get("mobilia_extra", []) as Array).size(), (def.get("empregos", []) as Array).size(), str(tipos)])
			if args.has("dump"):
				dump.append(def)
	if args.has("dump"):
		var f := FileAccess.open(String(args["dump"]), FileAccess.WRITE)
		f.store_string(JSON.stringify(dump, " "))
	print("serviços: %d prédios, %d unidades, %d móveis em %d ms" % [n, unit_sigs.size(), items, Time.get_ticks_msec() - t0])
	if fails.is_empty():
		print("civic_test: tudo certo")
	else:
		for f in fails:
			print("FALHA: ", f)
		print("civic_test: %d falhas" % fails.size())
	get_tree().quit(0 if fails.is_empty() else 1)


func _walk(ch: String, comodos: Dictionary) -> bool:
	return ch == "D" or ch == "P" or ch == "G" or comodos.has(ch)


func _check(def: Dictionary, spec: Dictionary, ms: int) -> void:
	var id := String(spec["id"])
	var uso := String(spec["uso"])
	var floors: Array = def["andares"]
	var w := int(spec["w"])
	var dd := int(spec["d"])
	var comodos: Dictionary = def["comodos"]
	if floors.size() != int(spec["andares"]):
		fails.append("%s: %d andares (esperado %d)" % [id, floors.size(), spec["andares"]])
	for fl in floors:
		if (fl as Array).size() != dd:
			fails.append("%s: andar com %d linhas" % [id, (fl as Array).size()])
			return
		for row in fl:
			if String(row).length() != w:
				fails.append("%s: linha com %d colunas" % [id, String(row).length()])
				return
	# alcance: parte das portas da rua no térreo
	var seen := {}
	var q: Array = []
	for z in dd:
		for x in w:
			if String(floors[0][z])[x] == "P":
				q.append(Vector3i(x, z, 0))
				seen[Vector3i(x, z, 0)] = true
	if q.is_empty():
		fails.append("%s: sem porta da rua" % id)
		return
	var up := {}
	for st: Dictionary in def.get("escadas", []):
		var fi := int(st.get("andar", 0))
		var dv: Vector2i = DIRS.get(String(st.get("dir", "N")), Vector2i(0, -1))
		var de: Array = st["de"]
		var a := Vector3i(int(de[0]) - dv.x, int(de[1]) - dv.y, fi)  # pé da escada (como no nav.gd)
		var cmp := int(st.get("comp", 5))
		var b := Vector3i(int(de[0]) + dv.x * cmp, int(de[1]) + dv.y * cmp, fi + 1)
		up[a] = b
		up[b] = a
	while not q.is_empty():
		var p: Vector3i = q.pop_back()
		var nb: Array = [p + Vector3i(1, 0, 0), p + Vector3i(-1, 0, 0), p + Vector3i(0, 1, 0), p + Vector3i(0, -1, 0)]
		if up.has(p):
			nb.append(up[p])
		for v: Vector3i in nb:
			if v.x < 0 or v.y < 0 or v.x >= w or v.y >= dd or v.z < 0 or v.z >= floors.size() or seen.has(v):
				continue
			if not _walk(String(floors[v.z][v.y])[v.x], comodos):
				continue
			seen[v] = true
			q.append(v)
	var reached := {}
	var present := {}
	for fi in floors.size():
		for z in dd:
			for x in w:
				var ch := String(floors[fi][z])[x]
				if comodos.has(ch):
					present[ch] = true
					if seen.has(Vector3i(x, z, fi)):
						reached[ch] = true
	for ch in present:
		if not reached.has(ch) and not comodos[ch].get("externo", false):
			fails.append("%s: cômodo %s (%s) sem acesso" % [id, comodos[ch]["tipo"], comodos[ch].get("unidade", "")])
	# móveis
	var objs := {}
	for e: Dictionary in def.get("mobilia_extra", []):
		var o := String(e["obj"])
		objs[o] = int(objs.get(o, 0)) + 1
		if DB.objects.get(o, {}).is_empty():
			fails.append("%s: móvel desconhecido %s" % [id, o])
			continue
		var at: Array = e["at"]
		if float(at[0]) < 0.2 or float(at[1]) < 0.2 or float(at[0]) > w - 0.2 or float(at[1]) > dd - 0.2:
			if not e.get("fora", false):
				fails.append("%s: %s fora do prédio em %s" % [id, o, str(at)])
	var tipos := {}
	for ch in comodos:
		tipos[String(comodos[ch]["tipo"])] = true
	var must: Dictionary = MUST.get(uso, {})
	for t in must.get("comodos", []):
		if not tipos.has(t):
			fails.append("%s: falta cômodo %s" % [id, t])
	for o in must.get("obj", []):
		var any := false
		for alt in String(o).split("|"):
			any = any or objs.has(alt)
		if not any:
			fails.append("%s: falta %s" % [id, o])
	# cômodo de trabalho sem nenhum móvel é sinal de arranjo faltando
	var furnished := {}
	for e: Dictionary in def.get("mobilia_extra", []):
		var at: Array = e["at"]
		var fi := int(e.get("andar", 0))
		# o centro de um móvel encostado pode cair na célula da parede: olha em volta
		for off: Vector2 in [Vector2.ZERO, Vector2(0.45, 0), Vector2(-0.45, 0), Vector2(0, 0.45), Vector2(0, -0.45)]:
			var ch := String(floors[fi][clampi(int(float(at[1]) + off.y), 0, dd - 1)])[clampi(int(float(at[0]) + off.x), 0, w - 1)]
			furnished[ch] = true
	for ch in present:
		var t := String(comodos[ch]["tipo"])
		if not furnished.has(ch) and not t in ["circulacao", "circulacao_saude", "circulacao_hotel", "hall", "corredor", "entrada", "escada", "elevador", "area_servico", "varanda", "lavabo", "deposito", "quintal", "patio", "garagem", "elevador", "hall_elevador", "corredor_comum", "lavanderia"]:
			fails.append("%s: cômodo vazio %s" % [id, t])
	if (def.get("empregos", []) as Array).is_empty() and not uso in ["kitnets", "apartamentos_alto", "salas_comerciais"]:
		fails.append("%s: sem empregos" % id)
	if ms > 6000:
		fails.append("%s: demorou %d ms" % [id, ms])
