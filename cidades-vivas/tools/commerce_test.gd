extends Node
## Comércio de bairro no mapa grande (CommercePlan + BusinessService). Confere que
##  - o plano é sempre o mesmo (duas rodadas iguais) e sai em tempo de abertura;
##  - toda cidade grande tem padaria, farmácia, mercadinho, bar e oficina;
##  - os nomes não se repetem no mesmo bairro;
##  - um prédio de cada tipo vira interior de verdade: o cômodo de venda marcado com o tipo,
##    letreiro na fachada, nome do plano e o móvel que atende;
##  - o móvel atende: compra vai para a sacola ou é consumida na hora, o serviço cobra e passa
##    o tempo, a agência paga a fatura, e fora do horário a loja avisa que está fechada.
## Uso: godot --headless --path . -- --tool=commerce_test [--v]

var fails: Array = []
var toasts: Array = []
var verbose := false


class FakeHud:
	extends RefCounted
	var log: Array
	func toast(t: String, _k := "") -> void:
		log.append(t)


class FakeHousehold:
	extends RefCounted
	var finance := {"reserva": 0, "contas": 180}
	var cfg := {"banco": {"aplicacao": 100}}
	func move(amount: int, _d: String) -> bool:
		if Game.money + amount < 0:
			return false
		Game.add_money(amount)
		return true
	func transaction(op: String) -> String:
		if op == "pagar":
			Game.add_money(-int(finance.contas))
			finance.contas = 0
		return "Operação: " + op


class FakeGame:
	extends RefCounted
	var hud: FakeHud
	var household: FakeHousehold
	var crime = null


class FakePlayer:
	extends Node
	var health := 55.0
	var bag: Array = ["celular_molhado"]
	var game: FakeGame
	var vehicle = null
	func _worker_at(_o: Dictionary) -> bool:
		return true


func _ready() -> void:
	verbose = "--v" in OS.get_cmdline_user_args()
	var cv := CostaVerde.new()
	if not cv.data.load_all():
		print("commerce_test: sem mapa (rode tools/world/bake_world.py); nada a conferir")
		cv.free()
		get_tree().quit(0)
		return
	var civic := CivicPlan.build(cv.data, InteriorStreamer.REGIONS)
	var plan := CommercePlan.build(cv.data, civic)
	print("plano: %d comércios em %d ms" % [plan.by_id.size(), plan.ms])
	print("  ", plan.count)
	if plan.ms > 6000:
		fails.append("plano lento: %d ms" % plan.ms)
	var again := CommercePlan.build(cv.data, civic)
	if JSON.stringify(again.by_id) != JSON.stringify(plan.by_id):
		fails.append("duas rodadas deram planos diferentes")
	for id in plan.by_id:
		if not civic.info(int(id)).is_empty():
			fails.append("prédio %d é serviço e comércio ao mesmo tempo" % int(id))
			break
	# por cidade e nomes por bairro
	var per_city := {}
	var names := {}
	for id in plan.by_id:
		var e: Dictionary = plan.by_id[id]
		var cn := String(e["cidade"])
		if not per_city.has(cn):
			per_city[cn] = {}
		per_city[cn][e["tipo"]] = int(per_city[cn].get(e["tipo"], 0)) + 1
		var nk := "%s|%s|%s" % [cn, e["bairro"], e["nome"]]
		if names.has(nk):
			fails.append("nome repetido em %s, %s: %s" % [e["bairro"], cn, e["nome"]])
		names[nk] = true
	for cn in per_city:
		if verbose:
			print("  %s: %s" % [cn, per_city[cn]])
		if cn in ["Porto Aurora", "Capim-Santo"]:
			for t in ["padaria", "farmacia", "mercadinho", "bar", "oficina_mecanica"]:
				if not per_city[cn].has(t):
					fails.append("%s sem %s" % [cn, t])
	# um interior de cada tipo, com o spec do streamer
	var st := InteriorStreamer.new()
	st.costa = cv
	st.civic = civic
	st.commerce = plan
	var defs := {}
	var t0 := Time.get_ticks_msec()
	var terreo := 0
	# primeiro um prédio inteiro de cada tipo; depois duas lojas no térreo de prédio de apartamentos
	var order: Array = plan.by_id.keys().filter(func(i: int) -> bool: return String(plan.by_id[i]["em"]) != "terreo")
	order += plan.by_id.keys().filter(func(i: int) -> bool: return String(plan.by_id[i]["em"]) == "terreo")
	for id in order:
		var e: Dictionary = plan.by_id[id]
		var t := String(e["tipo"])
		var em := String(e["em"])
		if em == "terreo" and terreo >= 2 or em != "terreo" and defs.has(t):
			continue
		var bd := cv.data.building(int(id))
		if not st.supported(bd):
			continue
		var spec := st.spec_for(bd)
		var def: Dictionary = InteriorGen.generate(spec)
		if def.is_empty() or (def.get("andares", []) as Array).is_empty():
			fails.append("%s (%s) não gerou planta" % [e["nome"], t])
			continue
		var rooms := (def["comodos"] as Dictionary).values().filter(func(r: Dictionary) -> bool: return String(r.get("loja", "")) == t)
		if rooms.is_empty():
			fails.append("%s (%s, %s): nenhum cômodo de venda com o tipo" % [e["nome"], t, em])
			continue
		if String(def.get("fachada", {}).get("letreiro", "")) == "":
			fails.append("%s: sem letreiro" % e["nome"])
		if em != "terreo" and String(def.get("nome", "")) != String(e["nome"]):
			fails.append("%s: o interior ficou com outro nome (%s)" % [e["nome"], def.get("nome", "")])
		if em == "terreo":
			terreo += 1
			if defs.has(t):
				continue
		defs[t] = [def, e]
		if verbose:
			print("  %s · %s (%s, %s) %dx%d: %d cômodos" % [e["nome"], e["bairro"], t, em, spec["w"], spec["d"], def["comodos"].size()])
	print("amostra: %d tipos montados em %d ms (%d sobre prédio de apartamentos)" % [defs.size(), Time.get_ticks_msec() - t0, terreo])
	for t in plan.count:
		if not defs.has(t):
			fails.append("nenhum %s montável no mapa" % t)
	_check_use(defs)
	st.free()
	cv.free()
	if fails.is_empty():
		print("commerce_test: tudo certo")
	else:
		for f in fails:
			print("FALHA: ", f)
		print("commerce_test: %d falhas" % fails.size())
	get_tree().quit(0 if fails.is_empty() else 1)


func _seller(b: Building, idx: WorldIndex, shop: String) -> Dictionary:
	## O primeiro móvel do cômodo de venda que aparece em "vendas" do tipo.
	var wanted := {}
	for r: Dictionary in BusinessService.cfg().get("vendas", {}).get(shop, []):
		wanted[String(r.get("objeto", ""))] = true
	for o: Dictionary in idx.objects:
		if int(o.get("building", -1)) != b.bid or BusinessService.shop_of(b, o) != shop:
			continue
		for tg in o.get("tags", []):
			if wanted.has(String(tg)):
				return o
	return {}


func _check_use(defs: Dictionary) -> void:
	var idx := WorldIndex.new()
	var hud := FakeHud.new()
	hud.log = toasts
	var g := FakeGame.new()
	g.hud = hud
	g.household = FakeHousehold.new()
	var pl := FakePlayer.new()
	pl.game = g
	add_child(pl)
	var vendas: Dictionary = BusinessService.cfg().get("vendas", {})
	var used := 0
	var closed_seen := false
	for t in defs:
		if (vendas.get(t, []) as Array).is_empty():
			continue          # igreja e serralheria: o uso é o banco do culto e o trabalho de quem está lá
		var def: Dictionary = defs[t][0]
		var bid := idx.buildings.size()
		idx.buildings.append(null)
		var b := BuildingBuilder.build(def, {"pos": [bid * 200.0, 0.0, 0.0], "rot": 0.0}, bid, idx)
		idx.buildings[bid] = b
		add_child(b)
		var o := _seller(b, idx, t)
		if o.is_empty():
			fails.append("%s: nenhum móvel que atende (%s)" % [t, ", ".join(vendas[t].map(func(r: Dictionary) -> String: return String(r.get("objeto", ""))))])
			b.free()
			continue
		# anda o relógio de hora em hora até a loja abrir e o móvel oferecer algo
		var pr: Array = []
		for _h in 24 * 8:
			pr = BusinessService.prompt(pl, o, idx)
			if not pr.is_empty() and String(pr[0]).begins_with("Fechado"):
				closed_seen = true
			elif not pr.is_empty():
				break
			Clock.advance(60.0)
		if pr.is_empty() or not String(pr[0]).begins_with("E  "):
			fails.append("%s: o móvel não oferece nada em uma semana (%s)" % [t, pr])
			b.free()
			continue
		Game.money = 5000
		g.household.finance.contas = 180
		pl.health = 55.0
		if not "celular_molhado" in pl.bag:
			pl.bag.append("celular_molhado")
		var bag0 := pl.bag.size()
		var m0 := Game.money
		var c0 := Clock.minutes
		var n0 := toasts.size()
		(pr[1] as Callable).call()
		var changed := Game.money != m0 or pl.bag.size() != bag0 or Clock.minutes != c0 or pl.health != 55.0
		var mentions_car := String(pr[0]).contains("carro")
		if not changed and not mentions_car:
			fails.append("%s: «%s» não teve efeito" % [t, pr[0]])
		if toasts.size() == n0:
			fails.append("%s: «%s» não avisou nada" % [t, pr[0]])
		used += 1
		if verbose:
			print("  %s: %s -> %s" % [t, pr[0], toasts.back() if toasts.size() > n0 else "-"])
		b.free()
	print("uso: %d tipos atenderam" % used)
	if not closed_seen:
		fails.append("nenhuma loja apareceu fechada fora do horário")
	pl.free()
