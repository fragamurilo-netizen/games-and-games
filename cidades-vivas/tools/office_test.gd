extends Node
## Prédios de escritórios do mapa (OfficePlan + InteriorGen._offices + OfficeService). Confere que
##  - o plano é sempre o mesmo e dá nome ao prédio e uma empresa a cada andar acima do térreo;
##  - os nomes de prédio e de empresa não se repetem na cidade;
##  - uma amostra vira interior: portaria no térreo, a empresa certa em cada andar, o móvel-chave
##    do salão de cada setor e a porta do elevador em todo andar de prédio alto;
##  - o elevador leva ao andar escolhido, a recepção atende (seguro do carro baixa o conserto para
##    a franquia, consulta cura, licenciamento cobra) e fora do horário avisa que está fechada.
## Uso: godot --headless --path . -- --tool=office_test [--v] [--amostra=4]

var fails: Array = []
var toasts: Array = []
var verbose := false

# móvel que todo andar do setor precisa ter
const KEY_OBJ := {"call_center": "baia_call_center", "advocacia": "estante_processos", "tecnologia": "mesa_coworking",
	"engenharia": "mesa_projeto", "clinica": "maca_exame", "seguradora": "mesa_atendimento", "contabilidade": "baia_escritorio",
	"imobiliaria": "mesa_atendimento", "coworking": "mesa_coworking"}


class FakeHud:
	extends RefCounted
	var log: Array
	func toast(t: String, _k := "") -> void:
		log.append(t)


class FakeHousehold:
	extends RefCounted
	var finance := {"reserva": 0, "contas": 0}
	func move(amount: int, _d: String) -> bool:
		if Game.money + amount < 0:
			return false
		Game.add_money(amount)
		return true


class FakeGame:
	extends RefCounted
	var hud: FakeHud
	var household: FakeHousehold
	var crime = null


class FakePlayer:
	extends Node3D
	var health := 55.0
	var bag: Array = []
	var game: FakeGame
	var vehicle = null
	var velocity := Vector3.ZERO


func _ready() -> void:
	verbose = "--v" in OS.get_cmdline_user_args()
	var amostra := 4
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--amostra="):
			amostra = int(a.substr(10))
	var cv := CostaVerde.new()
	if not cv.data.load_all():
		print("office_test: sem mapa (rode tools/world/bake_world.py); nada a conferir")
		cv.free()
		get_tree().quit(0)
		return
	var civic := CivicPlan.build(cv.data, InteriorStreamer.REGIONS)
	var plan := OfficePlan.build(cv.data, civic)
	print("plano: %d prédios de escritórios, %d andares, em %d ms" % [plan.by_id.size(), plan.floors_total, plan.ms])
	print("  ", plan.count)
	if plan.by_id.is_empty():
		print("office_test: o mapa não tem prédio de escritórios; nada a conferir")
		cv.free()
		get_tree().quit(0)
		return
	var again := OfficePlan.build(cv.data, civic)
	if JSON.stringify(again.by_id) != JSON.stringify(plan.by_id):
		fails.append("duas rodadas deram planos diferentes")
	var names := {}
	for id: int in plan.by_id:
		var e: Dictionary = plan.by_id[id]
		var all: Array = [e["nome"]]
		var covered := 0
		for c: Dictionary in e["empresas"]:
			covered += int(c["ate"]) - int(c["de"]) + 1
			if String(c["setor"]) != "vago":
				all.append(c["nome"])
		if covered != int(e["andares"]) - 1:
			fails.append("%s: %d andares com empresa, esperava %d" % [e["nome"], covered, int(e["andares"]) - 1])
		for nm in all:
			var k := "%s|%s" % [e["cidade"], nm]
			if names.has(k):
				fails.append("nome repetido em %s: %s" % [e["cidade"], nm])
			names[k] = true
	# amostra: os mais altos primeiro, depois os médios
	var st := InteriorStreamer.new()
	st.costa = cv
	st.civic = civic
	st.commerce = CommercePlan.build(cv.data, civic)
	st.offices = plan
	var ids: Array = plan.by_id.keys().filter(func(i: int) -> bool: return st.supported(cv.data.building(i)))
	ids.sort_custom(func(a: int, b: int) -> bool: return int(plan.by_id[a]["andares"]) > int(plan.by_id[b]["andares"]) or int(plan.by_id[a]["andares"]) == int(plan.by_id[b]["andares"]) and a < b)
	var pick: Array = ids.slice(0, mini(2, ids.size())) + ids.slice(ids.size() / 2, mini(ids.size() / 2 + amostra - 2, ids.size()))
	var defs: Array = []
	var t0 := Time.get_ticks_msec()
	var sectors_seen := {}
	for id: int in pick:
		var e: Dictionary = plan.by_id[id]
		var spec := st.spec_for(cv.data.building(id))
		var t1 := Time.get_ticks_msec()
		var def: Dictionary = InteriorGen.generate(spec)
		var ms := Time.get_ticks_msec() - t1
		if def.is_empty():
			fails.append("%s não gerou planta" % e["nome"])
			continue
		if String(def.get("nome", "")) != String(e["nome"]):
			fails.append("%s: o interior ficou com outro nome (%s)" % [e["nome"], def.get("nome", "")])
		var nfl: int = (def["andares"] as Array).size()
		var objs_by_floor := {}
		for x: Dictionary in def.get("mobilia_extra", []):
			var fi := int(x.get("andar", 0))
			if not objs_by_floor.has(fi):
				objs_by_floor[fi] = {}
			objs_by_floor[fi][String(x["obj"])] = true
		if not (objs_by_floor.get(0, {}) as Dictionary).has("balcao_portaria"):
			fails.append("%s: térreo sem portaria" % e["nome"])
		var tall := nfl >= int(OfficeService.cfg().get("elevador", {}).get("min_andares", 5))
		for fi in nfl:
			if tall and not (objs_by_floor.get(fi, {}) as Dictionary).has("porta_elevador"):
				fails.append("%s: %s sem elevador" % [e["nome"], OfficeService._floor_label(fi)])
			if fi == 0:
				continue
			var want := plan.company(id, fi)
			var found := false
			for ch: String in def["comodos"]:
				var rd: Dictionary = def["comodos"][ch]
				if String(rd.get("empresa", "")) == String(want.get("nome", "?")) and OfficeService._floor_of_unit(String(rd.get("unidade", ""))) == fi:
					found = true
					break
			if not found:
				fails.append("%s: %dº andar sem a empresa %s" % [e["nome"], fi, want.get("nome", "?")])
			var s := String(want.get("setor", ""))
			if KEY_OBJ.has(s) and not (objs_by_floor.get(fi, {}) as Dictionary).has(KEY_OBJ[s]):
				fails.append("%s, %dº andar (%s): sem %s" % [e["nome"], fi, s, KEY_OBJ[s]])
			sectors_seen[s] = true
		defs.append([def, e, id])
		if verbose:
			print("  %s · %s, %s: %d andares %dx%d, %d ms" % [e["nome"], e["bairro"], e["cidade"], nfl, spec["w"], spec["d"], ms])
			for c: Dictionary in e["empresas"]:
				print("      %d-%dº %s (%s)" % [int(c["de"]), int(c["ate"]), c["nome"], c["setor"]])
	print("amostra: %d prédios em %d ms; setores: %s" % [defs.size(), Time.get_ticks_msec() - t0, sectors_seen.keys()])
	_check_use(defs, plan)
	st.free()
	cv.free()
	if fails.is_empty():
		print("office_test: tudo certo")
	else:
		for f in fails:
			print("FALHA: ", f)
		print("office_test: %d falhas" % fails.size())
	get_tree().quit(0 if fails.is_empty() else 1)


func _find(b: Building, idx: WorldIndex, tag: String, fi := -1) -> Dictionary:
	for o: Dictionary in idx.objects:
		if int(o.get("building", -1)) == b.bid and tag in (o.get("tags", []) as Array) and (fi < 0 or int(o.get("floor", 0)) == fi):
			return o
	return {}


func _check_use(defs: Array, plan: OfficePlan) -> void:
	if defs.is_empty():
		return
	var idx := WorldIndex.new()
	var hud := FakeHud.new()
	hud.log = toasts
	var g := FakeGame.new()
	g.hud = hud
	g.household = FakeHousehold.new()
	var pl := FakePlayer.new()
	pl.game = g
	add_child(pl)
	Game.money = 20000
	var built: Array = []
	for d: Array in defs:
		var bid := idx.buildings.size()
		idx.buildings.append(null)
		var b := BuildingBuilder.build(d[0], {"pos": [bid * 300.0, 0.0, 0.0], "rot": 0.0}, bid, idx)
		idx.buildings[bid] = b
		add_child(b)
		built.append([b, d[1]])
	# elevador: do térreo ao último andar e de volta
	var b0: Building = built[0][0]
	var nfl: int = (b0.def["andares"] as Array).size()
	var el := _find(b0, idx, "elevador", 0)
	if nfl >= 5:
		if el.is_empty():
			fails.append("%s: sem elevador no térreo" % b0.display_name)
		else:
			var pr := OfficeService.prompt(pl, el, idx)
			if pr.is_empty() or not String(pr[0]).contains("Elevador"):
				fails.append("elevador sem opção (%s)" % [pr])
			pl.global_position = (el["pos"] as Vector3) + (el["xf"] as Transform3D).basis.z * 0.8 + Vector3.UP * 0.05
			var y0 := pl.global_position.y
			OfficeService.ride(pl, b0, 0, nfl - 1)
			var here := b0.locate(pl.global_position)
			if int(here.get("floor", -1)) != nfl - 1 or absf(pl.global_position.y - y0 - (nfl - 1) * Plan.FLOOR_H) > 0.01:
				fails.append("elevador não chegou ao %dº andar (andar %s, y %.2f)" % [nfl - 1, here.get("floor", "?"), pl.global_position.y])
			var top := _find(b0, idx, "elevador", nfl - 1)
			if top.is_empty():
				fails.append("sem porta de elevador no último andar")
	# recepção das empresas: abre no horário, atende e cobra
	var done := {}
	for pair: Array in built:
		var b: Building = pair[0]
		for o: Dictionary in idx.objects:
			if int(o.get("building", -1)) != b.bid or not "recepcao_empresa" in (o.get("tags", []) as Array):
				continue
			var rd: Dictionary = b.def["comodos"].get(String(o["room"]), {})
			var s := String(rd.get("setor", ""))
			if s == "" or done.has(s) or not OfficeService.cfg().get("servicos", {}).has(s):
				continue
			done[s] = true
			var pr: Array = []
			var closed := false
			for _h in 24 * 8:
				pr = OfficeService.prompt(pl, o, idx)
				if not pr.is_empty() and String(pr[0]).begins_with("Fechado"):
					closed = true
				elif not pr.is_empty():
					break
				Clock.advance(60.0)
			if pr.is_empty() or not String(pr[0]).begins_with("E  "):
				fails.append("%s: a recepção não atende em uma semana (%s)" % [s, pr])
				continue
			if not closed and s != "coworking":
				for _h in 24:
					Clock.advance(60.0)
					var p2 := OfficeService.prompt(pl, o, idx)
					if not p2.is_empty() and String(p2[0]).begins_with("Fechado"):
						closed = true
						break
				if not closed:
					fails.append("%s: nunca fecha" % s)
				for _h in 24 * 8:
					pr = OfficeService.prompt(pl, o, idx)
					if not pr.is_empty() and String(pr[0]).begins_with("E  "):
						break
					Clock.advance(60.0)
			pl.health = 55.0
			var m0 := Game.money
			var c0 := Clock.minutes
			var n0 := toasts.size()
			(pr[1] as Callable).call()
			if Clock.minutes == c0 and Game.money == m0:
				fails.append("%s: «%s» não teve efeito" % [s, pr[0]])
			if toasts.size() == n0:
				fails.append("%s: «%s» não avisou nada" % [s, pr[0]])
			if s == "clinica" and pl.health < 99.0:
				fails.append("clínica: a consulta não curou")
			if s == "seguradora":
				if OfficeService.insured_until(pl) < Clock.day():
					fails.append("seguradora: o seguro não ficou valendo")
				elif BusinessService._insured_price(pl, 2000) > int(OfficeService.cfg()["seguro"]["franquia"]):
					fails.append("seguradora: o conserto não caiu para a franquia")
			if verbose:
				print("  %s: %s -> %s" % [s, pr[0], toasts.back() if toasts.size() > n0 else "-"])
	print("uso: elevador e %d recepções (%s)" % [done.size(), ", ".join(done.keys())])
	if plan.companies_of(["call_center"]).is_empty() and plan.count.has("call_center"):
		fails.append("companies_of não acha as centrais de atendimento")
	for pair: Array in built:
		(pair[0] as Building).free()
	pl.free()
