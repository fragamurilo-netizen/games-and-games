class_name InteriorStreamer
extends Node3D
## Costa Verde por dentro: o mapa grande desenha cada prédio como uma caixa de fachada. Quando
## alguém chega perto, este nó gera (em outra thread, pela semente do próprio prédio) a planta,
## os acabamentos e a mobília únicos daquele prédio, monta o prédio de verdade no lugar da caixa,
## esconde a caixa no shader das fachadas e desliga a colisão dela. Ao se afastar, desmonta.
## O mesmo prédio volta sempre igual (mesma semente) e nunca igual a outro (cap. 14.7 e 45).

const R_PREP := 32.0        ## começa a gerar a planta
const R_BUILD := 12.0       ## monta o prédio
const R_DROP := 26.0        ## desmonta
const SLOTS := 8            ## caixas escondidas ao mesmo tempo (uniformes cv_hide_* do shader)
const MAX_FLOORS := 40
const MAX_SIDE := 48.0
const MAX_SIDE_CIVIC := 70.0     ## escola, mercado, quartel: prédios maiores que uma casa
const MAX_JOBS := 2
const TICK := 0.2
const BUDGET_US := 5000     ## tempo de montagem por quadro (o prédio sai em fatias)

## tipo do mapa (WorldCell.K_*) -> uso do gerador de interiores
const USES := {
	0: "casa", 1: "sobrado", 2: "apartamentos", 3: "apartamentos", 4: "loja", 5: "barraco", 6: "apartamentos",
	7: "galpao", 9: "mansao", 10: "chale", 11: "chale", 12: "igreja", 13: "escola", 14: "apartamentos",
	17: "rodoviaria", 20: "sitio", 23: "palafita",
}
const MAX_SIDE_TERMINAL := 330.0   ## terminal do aeroporto: o saguão passa de 300 m
## letreiro dos prédios de serviço: fundo e cor do texto
const SIGNS := {
	"posto_saude": ["#1f5fa8", "#ffffff"], "upa": ["#1f5fa8", "#ffffff"], "hospital": ["#f4f6f8", "#1f5fa8"],
	"bombeiros": ["#b3261e", "#ffffff"], "delegacia": ["#1d2a3a", "#f2f2f2"], "base_policia": ["#1d2a3a", "#f2f2f2"],
	"batalhao": ["#1d2a3a", "#f2d27a"], "escola": ["#f4f6f8", "#1d3b6a"], "faculdade": ["#1d3b6a", "#ffffff"],
	"creche": ["#f4f6f8", "#2f6b3a"], "hotel": ["#1d2a3a", "#f2d27a"], "pousada": ["#5a3a24", "#f6e6c8"],
	"supermercado": ["#b3261e", "#ffffff"], "atacarejo": ["#f2c230", "#1d2a3a"],
	"rodoviaria": ["#1d3b6a", "#ffffff"], "aeroporto": ["#f4f6f8", "#1d3b6a"],
	"autodromo": ["#111418", "#f2c230"], "zoologico": ["#2f5a2a", "#f6efd8"],
}
## cidade -> região e clima (para mobília, time do coração, fogão a lenha...)
const REGIONS := {
	"porto_aurora": ["litoral", "quente"], "nova_paulania": ["paulania", "quente"],
	"serra_azul": ["serra", "frio"], "ribeira_do_norte": ["norte", "quente"],
	"planalto_central": ["capital", "quente"],
}

signal built(b: Building)
signal dropped(b: Building)

var costa: CostaVerde
var civic: CivicPlan
var commerce: CommercePlan
var offices: OfficePlan
var venues: VenuePlan       ## autódromo, zoológico e aeroporto marcados pelo mapa
var index: WorldIndex
var focus := Vector3.ZERO
var night := false
var live: Dictionary = {}           # id do mapa -> {b, slot, owner, xf}
var stats := {"montados": 0, "gerados": 0, "ms_gerar": 0.0, "ms_montar": 0.0, "ms_pico": 0.0}
var _jobs: Dictionary = {}          # id -> tarefa
var _defs: Dictionary = {}          # id -> def pronto
var _specs: Dictionary = {}         # id -> spec
var _mutex := Mutex.new()
var _slots: Array = []
var _t := 0.0
var _job: Dictionary = {}           # montagem em andamento: {id, bd, c, t, us}
var _night_set := false


func setup(c: CostaVerde, idx: WorldIndex) -> void:
	costa = c
	index = idx
	name = "interiores_do_mapa"
	_slots.resize(SLOTS)
	_slots.fill(-1)
	for i in SLOTS:
		_set_hide(i, Vector4.ZERO, Vector4.ZERO)
	if Furnisher._ints.is_empty():
		Furnisher.prepare()
	civic = CivicPlan.of(c.data, REGIONS)
	commerce = CommercePlan.of(c.data, civic)
	offices = OfficePlan.of(c.data, civic)
	venues = VenuePlan.of(c.data)


func _exit_tree() -> void:
	for id in _jobs:
		WorkerThreadPool.wait_for_task_completion(_jobs[id])
	_jobs.clear()
	for i in SLOTS:
		_set_hide(i, Vector4.ZERO, Vector4.ZERO)


func _process(delta: float) -> void:
	if costa == null or not costa.ready_ok:
		return
	if not _job.is_empty():
		_continue_build()
	_t -= delta
	if _t > 0.0:
		return
	_t = TICK
	_finish_jobs()
	var near := _candidates()
	var built := false
	for e: Array in near:
		var bd: Dictionary = e[1]
		var id: int = bd["id"]
		var dist: float = e[0]
		if live.has(id):
			_retry_collision(id)
			continue
		if dist <= R_BUILD and _defs.has(id) and not built and _job.is_empty():
			if _free_slot() < 0:
				_evict_farther_than(dist + 3.0)
			if _free_slot() >= 0:
				_begin_build(bd, _defs[id])
				built = true
		elif not _defs.has(id) and not _jobs.has(id) and _jobs.size() < MAX_JOBS:
			_start(bd)
	# desmonta e esquece o que ficou longe
	for id: int in live.keys():
		if _dist_to(costa.data.building(id)) > R_DROP:
			_drop(id)
	if not _job.is_empty() and _dist_to(_job["bd"]) > R_DROP:
		_cancel_build()
	for id: int in _defs.keys():
		if not live.has(id) and _dist_to(costa.data.building(id)) > R_DROP + 20.0:
			_defs.erase(id)
			_specs.erase(id)
	if night != _night_set:
		_night_set = night
		for id in live:
			_lights(live[id]["b"], night)


# ------------------------------------------------------------------ escolha

func supported(bd: Dictionary) -> bool:
	var venue := venues != null and venues.by_id.has(int(bd["id"]))
	if not venue and not USES.has(int(bd["kind"])):
		return false
	var big := (civic != null and civic.by_id.has(int(bd["id"]))) or (commerce != null and commerce.by_id.has(int(bd["id"])))
	var side := MAX_SIDE_CIVIC if big else MAX_SIDE
	if int(bd["kind"]) == WorldCell.K_TERMINAL or venue:
		side = MAX_SIDE_TERMINAL
	if int(bd["floors"]) > MAX_FLOORS or float(bd["w"]) > side or float(bd["d"]) > side:
		return false
	if float(bd["w"]) < 3.5 or float(bd["d"]) < 3.5:
		return false
	return not costa.in_handmade_slice(Vector3(bd["x"], 0, bd["z"]))


func _candidates() -> Array:
	var out: Array = []
	var c0 := CostaVerde.cell_of(focus)
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			for bd: Dictionary in costa.data.buildings_in_cell(c0.x + dx, c0.y + dz):
				if not supported(bd):
					continue
				var d := _dist_to(bd)
				if d <= R_PREP:
					out.append([d, bd])
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	return out


func _dist_to(bd: Dictionary) -> float:
	## Distância do foco até a caixa do prédio (0 dentro).
	var v := Vector2(focus.x - float(bd["x"]), focus.z - float(bd["z"]))
	var r: float = bd["rot"]
	var lx := v.x * cos(r) - v.y * sin(r)
	var lz := v.x * sin(r) + v.y * cos(r)
	var ox := maxf(absf(lx) - float(bd["w"]) * 0.5, 0.0)
	var oz := maxf(absf(lz) - float(bd["d"]) * 0.5, 0.0)
	return Vector2(ox, oz).length()


# ------------------------------------------------------------------ geração (thread)

func spec_for(bd: Dictionary) -> Dictionary:
	## Mesma entrada sempre para o mesmo prédio: o interior volta igual toda vez.
	var id: int = bd["id"]
	var kind: int = bd["kind"]
	var pal: int = bd["pal"]
	var uso: String = USES.get(kind, "galpao")
	var floors := maxi(1, int(bd["floors"]))
	if kind == WorldCell.K_PREDIO and (int(bd["flags"]) & WorldCell.FL_GLASS) != 0:
		uso = "escritorio"
	elif kind == WorldCell.K_PREDIO and pal % 3 == 0:
		uso = "apartamentos"
	var di: Dictionary = costa.data.district_info(float(bd["x"]), float(bd["z"]))
	var cls := _class_of(String(di.get("classe", "C")), id)
	var reg: Array = REGIONS.get(_city_id(di), ["litoral", "quente"])
	# a planta tem uma célula de folga em volta: as paredes passam no meio das células
	var spec := {
		"semente": id + 1, "id": "mapa_%d" % id,
		"w": maxi(5, int(round(float(bd["w"]) + 2.84))), "d": maxi(5, int(round(float(bd["d"]) + 2.84))),
		"andares": floors, "uso": uso, "classe": cls, "regiao": reg[0], "clima": reg[1],
		"quintal": false, "fachada": _facade(kind, pal),
	}
	if kind == WorldCell.K_COMERCIO or (kind == WorldCell.K_PREDIO and pal % 3 == 0):
		spec["loja_terreo"] = true
	if kind == WorldCell.K_SOBRADO and pal % 3 == 0:
		spec["loja_terreo"] = true
	_civic_spec(bd, spec, di, cls)
	return spec


func _civic_spec(bd: Dictionary, spec: Dictionary, di: Dictionary, cls: String) -> void:
	## Prédios de serviço (CivicPlan) e o padrão dos prédios de morar pelo bairro.
	var id: int = bd["id"]
	var kind: int = bd["kind"]
	var vi: Dictionary = venues.info(id) if venues != null else {}
	if not vi.is_empty():
		_venue_spec(bd, spec, di, vi)
		return
	var ci: Dictionary = civic.info(id) if civic != null else {}
	if not ci.is_empty():
		spec["uso"] = ci["uso"]
		spec["nome"] = ci["nome"]
		spec["rede"] = ci["rede"]
		spec.erase("loja_terreo")
		var fac: Dictionary = spec["fachada"]
		fac["letreiro"] = ci["nome"]
		var sg: Array = SIGNS.get(String(ci["uso"]), ["#1d2a3a", "#ffe9c2"])
		fac["letreiro_fundo"] = sg[0]
		fac["letreiro_cor"] = sg[1]
		return
	if kind == WorldCell.K_TERMINAL:
		_terminal_spec(bd, spec, di)
		return
	var co: Dictionary = commerce.info(id) if commerce != null else {}
	if not co.is_empty():
		# negócio do CommercePlan: o salão de vendas usa o programa do tipo e a fachada leva o nome
		spec["loja"] = co["tipo"]
		var fac2: Dictionary = spec["fachada"]
		fac2["letreiro"] = co["nome"]
		var lt: Array = commerce.cfg.get("letreiros", {}).get(String(co["tipo"]), ["#1d2a3a", "#ffe9c2"])
		fac2["letreiro_fundo"] = lt[0]
		fac2["letreiro_cor"] = lt[1]
		if String(co["em"]) != "terreo":
			spec["uso"] = "loja"
			spec["nome"] = co["nome"]
			spec.erase("loja_terreo")
			return
	if kind == WorldCell.K_TORRE:
		spec["uso"] = "escritorio" if (int(bd["flags"]) & WorldCell.FL_GLASS) != 0 else "apartamentos"
	var oi: Dictionary = offices.info(id) if offices != null else {}
	if not oi.is_empty():
		spec["uso"] = "escritorio"
		# prédio de escritórios do OfficePlan: nome na fachada e a empresa de cada andar
		spec["nome"] = oi["nome"]
		spec["empresas"] = oi["empresas"]
		spec.erase("loja_terreo")
		var fac3: Dictionary = spec["fachada"]
		fac3["letreiro"] = oi["nome"]
		fac3["letreiro_fundo"] = "#1b2330"
		fac3["letreiro_cor"] = "#e8eef5"
		return
	elif kind == WorldCell.K_LAMINA and String(di.get("estilo", "")) in ["eixo", "centro_alto"] and id % 3 == 0:
		spec["uso"] = "salas_comerciais"
		spec.erase("loja_terreo")
	# a loja do plano no térreo fica: prédio de apartamentos comum, sem trocar para quitinetes
	if spec["uso"] == "apartamentos" and int(bd["floors"]) >= 3 and not spec.has("loja"):
		# quitinete nos bairros pobres e no centro velho; alto padrão nos bairros ricos
		var r := CivicPlan._h(id * 31 + 7) % 100
		if cls in ["D", "E"] and r < 35 or String(di.get("estilo", "")) == "centro_historico" and r < 25:
			spec["padrao"] = "kitnets"
			spec.erase("loja_terreo")
		elif cls == "A" and r < 60:
			spec["padrao"] = "alto"
			spec.erase("loja_terreo")


func _venue_spec(bd: Dictionary, spec: Dictionary, di: Dictionary, vi: Dictionary) -> void:
	## Prédio de um lugar marcado pelo mapa: o uso vem da lista da área; terminal de área de
	## aeroporto é sempre aeroporto.
	var uso := String(vi["uso"])
	if uso == "terminal":
		_terminal_spec(bd, spec, di, String(vi["lugar"]) == "aeroporto")
		spec["nome"] = vi["nome"]
		(spec["fachada"] as Dictionary)["letreiro"] = vi["nome"]
		return
	spec["uso"] = uso
	if not CivicGen.handles(uso) and commerce != null and commerce.cfg.get("tipos", {}).has(uso):
		# lanchonete, restaurante, loja do lugar: o salão de vendas do comércio de bairro
		spec["uso"] = "loja"
		spec["loja"] = uso
	spec["nome"] = vi["nome"]
	spec["lugar"] = vi["lugar"]
	spec["lugar_nome"] = vi["lugar_nome"]
	spec["classe"] = "B"
	spec.erase("loja_terreo")
	var fac: Dictionary = spec["fachada"]
	fac["letreiro"] = vi["lugar_nome"]
	var sg: Array = SIGNS.get(String(vi["lugar"]), ["#1d2a3a", "#ffffff"])
	fac["letreiro_fundo"] = sg[0]
	fac["letreiro_cor"] = sg[1]


func _terminal_spec(bd: Dictionary, spec: Dictionary, di: Dictionary, force_air := false) -> void:
	## Terminal comprido (mais de 150 m) é aeroporto; o resto é rodoviária. O nome vem da cidade.
	var air := force_air or maxf(float(bd["w"]), float(bd["d"])) >= 150.0
	var uso := "aeroporto" if air else "rodoviaria"
	var city := String(di.get("cidade", ""))
	if city == "":
		city = String(di.get("bairro", "Costa Verde"))
	var nome := ("Aeroporto de %s" if air else "Terminal Rodoviário de %s") % city
	spec["uso"] = uso
	spec["nome"] = nome
	spec["classe"] = "B"
	spec.erase("loja_terreo")
	var fac: Dictionary = spec["fachada"]
	fac["letreiro"] = nome
	var sg: Array = SIGNS[uso]
	fac["letreiro_fundo"] = sg[0]
	fac["letreiro_cor"] = sg[1]


func _class_of(c: String, id: int) -> String:
	if c == "" or c == "—":
		return "C"
	if c == "A+":
		return "A"
	var parts := c.split("/")
	return parts[id % parts.size()]


func _city_id(di: Dictionary) -> String:
	var nm := String(di.get("cidade", ""))
	match nm:
		"Nova Paulânia":
			return "nova_paulania"
		"Serra Azul":
			return "serra_azul"
		"Ribeira do Norte":
			return "ribeira_do_norte"
		"Planalto Central":
			return "planalto_central"
	return "porto_aurora"


func _facade(kind: int, pal: int) -> Dictionary:
	## A cor e o telhado que o mapa já mostra de longe, para o prédio não mudar ao chegar perto.
	var wall: String
	var roof := ""
	var flat := true
	match kind:
		WorldCell.K_CASA:
			wall = _pick(WorldCell.PASTEL, pal)
			flat = pal % 5 < 2
			roof = _pick(WorldCell.ROOF, pal / 3)
		WorldCell.K_SITIO:
			wall = _pick(["#f3efe6", "#efe2c2", "#e9d6b6", "#dfe7da"], pal)
			flat = false
			roof = _pick(WorldCell.ROOF, pal / 3)
		WorldCell.K_SOBRADO:
			wall = _pick(WorldCell.VIVID, pal) if pal % 2 == 0 else _pick(WorldCell.PASTEL, pal)
			flat = false
			roof = _pick(WorldCell.ROOF, pal)
		WorldCell.K_COMERCIO:
			wall = _pick(WorldCell.VIVID if pal % 2 == 0 else WorldCell.PASTEL, pal)
		WorldCell.K_BARRACO, WorldCell.K_PALAFITA:
			var brick := kind == WorldCell.K_BARRACO and pal % 10 < 6
			if brick:
				return {"parede": "tijolo_aparente", "tipo_telhado": "laje"}
			wall = _pick(WorldCell.VIVID, pal) if pal % 3 else _pick(WorldCell.PASTEL, pal)
			if kind == WorldCell.K_PALAFITA:
				wall = _pick(["#8a6a4a", "#a07a52", "#6f8a9a", "#b0705a", "#7a9a6a", "#c9b48a"], pal)
			flat = kind != WorldCell.K_PALAFITA and pal % 4 != 0
			roof = _pick(["#9aa0a3", "#8a8f91", "#a65233"], pal)
		WorldCell.K_MANSAO:
			wall = _pick(["#f4f2ee", "#e8e2d4", "#d9d6cf", "#f0e6d2", "#c9c3b8"], pal)
		WorldCell.K_CHALE:
			wall = _pick(["#7a5638", "#8f6a46", "#5f4532", "#a07c58"], pal)
			flat = false
			roof = _pick(["#3f3a36", "#6a2f24", "#4a3a2c", "#8a3d2b"], pal)
		WorldCell.K_ENXAIMEL:
			wall = _pick(["#f3eee2", "#efe6d0", "#f6f1e6"], pal)
			flat = false
			roof = _pick(["#3f3a36", "#6a2f24", "#4a3a2c", "#8a3d2b"], pal)
		WorldCell.K_IGREJA:
			wall = _pick(["#f4f0e6", "#efe3c8", "#e9eef0"], pal)
			flat = false
			roof = _pick(WorldCell.ROOF, pal)
		WorldCell.K_GALPAO:
			wall = _pick(["#c9c5bb", "#b7bcc0", "#d1c2a3", "#9fb0b8", "#c4b8a8"], pal)
			flat = false
			roof = "#9ea3a6"
		_:
			wall = _pick(WorldCell.PASTEL, pal)
	var base := "madeira_ripada" if kind in [WorldCell.K_CHALE, WorldCell.K_PALAFITA] else "reboco_creme"
	var fac := {"parede": {"base": base, "a": wall}, "tipo_telhado": "laje" if flat else "telha"}
	if roof != "":
		fac["telhado"] = {"base": "telha_ceramica", "a": roof}
	return fac


func _pick(arr: Array, k: int) -> String:
	return String(arr[k % arr.size()])


func _start(bd: Dictionary) -> void:
	var id: int = bd["id"]
	var spec := spec_for(bd)
	_specs[id] = spec
	var hit := InteriorGen.cached(spec)
	if not hit.is_empty():
		_defs[id] = hit
		return
	_jobs[id] = WorkerThreadPool.add_task(_gen_task.bind(id, spec), false, "interior")


func _gen_task(id: int, spec: Dictionary) -> void:
	var t := Time.get_ticks_usec()
	var def := InteriorGen.generate(spec)
	InteriorGen.store(spec, def)
	_mutex.lock()
	_defs[id] = def
	stats["gerados"] += 1
	stats["ms_gerar"] += (Time.get_ticks_usec() - t) / 1000.0
	_mutex.unlock()


func _finish_jobs() -> void:
	for id: int in _jobs.keys():
		_mutex.lock()
		var ok := _defs.has(id)
		_mutex.unlock()
		if ok:
			WorkerThreadPool.wait_for_task_completion(_jobs[id])
			_jobs.erase(id)


func wait_all() -> void:
	## Para testes: espera as gerações em andamento.
	for id in _jobs:
		WorkerThreadPool.wait_for_task_completion(_jobs[id])
	_jobs.clear()


# ------------------------------------------------------------------ montar / desmontar

func floor_y_of(bd: Dictionary) -> float:
	## Mesmo nível que o mapa usa para o prédio (ponto mais alto do terreno + 12 cm).
	var x: float = bd["x"]
	var z: float = bd["z"]
	var w: float = bd["w"]
	var d: float = bd["d"]
	var basis := Basis(Vector3.UP, float(bd["rot"]))
	var gmax := -1e9
	for c: Vector3 in [Vector3(-w, 0, -d), Vector3(w, 0, -d), Vector3(w, 0, d), Vector3(-w, 0, d), Vector3.ZERO]:
		var wp := basis * (c * 0.5)
		gmax = maxf(gmax, costa.data.height(x + wp.x, z + wp.z))
	var fy := gmax + 0.12
	if (int(bd["flags"]) & WorldCell.FL_STILTS) != 0 and float(bd["base"]) > -9000.0:
		fy = maxf(float(bd["base"]), gmax + 0.3)
	return fy


func _free_slot() -> int:
	return _slots.find(-1)


func _evict_farther_than(d: float) -> void:
	## Rua cheia (favela, vila): mais prédios perto que caixas para esconder. Solta o montado
	## mais longe, se ele estiver mais longe que o novo.
	var worst := -1
	var wd := d
	for id: int in live:
		var dd := _dist_to(costa.data.building(id))
		if dd > wd:
			wd = dd
			worst = id
	if worst >= 0:
		_drop(worst)


func _begin_build(bd: Dictionary, def: Dictionary) -> void:
	var t := Time.get_ticks_usec()
	var fy := floor_y_of(bd)
	var lot := {"pos": [float(bd["x"]), fy - Plan.GROUND_Y, float(bd["z"])], "rot": rad_to_deg(float(bd["rot"]))}
	var bid := index.buildings.size()
	index.buildings.append(null)        # reserva o número; entra no índice quando ficar pronto
	index.sim_off[bid] = true
	var c := BuildingBuilder.build_begin(def, lot, bid, index)
	_job = {"id": int(bd["id"]), "bd": bd, "c": c, "fy": fy, "us": Time.get_ticks_usec() - t}


func _continue_build() -> void:
	var t := Time.get_ticks_usec()
	var c: BuildingBuilder.Ctx = _job["c"]
	var more := true
	while more and Time.get_ticks_usec() - t < BUDGET_US:
		more = BuildingBuilder.build_step(c, 12)
	_job["us"] += Time.get_ticks_usec() - t
	stats["ms_pico"] = maxf(float(stats.get("ms_pico", 0.0)), (Time.get_ticks_usec() - t) / 1000.0)
	if not more:
		_finish_build()


func build_now(bd: Dictionary) -> Building:
	## Monta de uma vez (testes e teletransporte).
	var id: int = bd["id"]
	if live.has(id):
		return live[id]["b"]
	if not _defs.has(id):
		var spec := spec_for(bd)
		_specs[id] = spec
		var hit := InteriorGen.cached(spec)
		_defs[id] = hit if not hit.is_empty() else InteriorGen.generate(spec)
	if not _job.is_empty():
		while BuildingBuilder.build_step(_job["c"]):
			pass
		_finish_build()
	_begin_build(bd, _defs[id])
	while BuildingBuilder.build_step(_job["c"]):
		pass
	return _finish_build()


func _cancel_build() -> void:
	var c: BuildingBuilder.Ctx = _job["c"]
	index.remove_building(c.b.bid)
	c.b.free()
	_job = {}


func _finish_build() -> Building:
	var t := Time.get_ticks_usec()
	var bd: Dictionary = _job["bd"]
	var id: int = _job["id"]
	var c: BuildingBuilder.Ctx = _job["c"]
	var b := c.b
	index.buildings[b.bid] = b
	add_child(b)
	var slot := _free_slot()
	_slots[slot] = id
	var hw := float(bd["w"]) * 0.5 + 0.75
	var hd := float(bd["d"]) * 0.5 + 0.75
	if int(bd["kind"]) == WorldCell.K_MANSAO:
		hw = float(bd["w"]) * 0.66 + 0.75
	if int(bd["kind"]) == WorldCell.K_COMERCIO:
		hd += 1.0          # toldo
	var r: float = bd["rot"]
	_set_hide(slot, Vector4(bd["x"], bd["z"], cos(r), sin(r)), Vector4(hw, hd, float(_job["fy"]) - 0.03, 0.0))
	live[id] = {"b": b, "slot": slot, "owner": [], "bid": b.bid}
	_retry_collision(id)
	_lights(b, night)
	stats["montados"] += 1
	stats["ms_montar"] += (int(_job["us"]) + Time.get_ticks_usec() - t) / 1000.0
	stats["ms_pico"] = maxf(float(stats.get("ms_pico", 0.0)), (Time.get_ticks_usec() - t) / 1000.0)
	_job = {}
	built.emit(b)
	return b


func _drop(id: int) -> void:
	var e: Dictionary = live[id]
	var b: Building = e["b"]
	index.remove_building(int(e["bid"]))
	if is_instance_valid(b):
		dropped.emit(b)
		b.queue_free()
	_set_hide(int(e["slot"]), Vector4.ZERO, Vector4.ZERO)
	_slots[int(e["slot"])] = -1
	var ow: Array = e["owner"]
	if not ow.is_empty() and is_instance_valid(ow[0]):
		(ow[0] as StaticBody3D).shape_owner_set_disabled(int(ow[1]), false)
	live.erase(id)


func _retry_collision(id: int) -> void:
	## Desliga a caixa de colisão do mapa (a célula pode ter sido montada depois do prédio).
	var e: Dictionary = live[id]
	var ow: Array = e["owner"]
	if not ow.is_empty() and is_instance_valid(ow[0]):
		return
	var bd := costa.data.building(id)
	var p := Vector2(bd["x"], bd["z"])
	var c0 := CostaVerde.cell_of(Vector3(p.x, 0, p.y))
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var cell: Variant = costa.cells.get(c0 + Vector2i(dx, dz))
			if cell == null or cell.body == null:
				continue
			# as caixas da célula ficam em vários corpos de até 48 formas (irmãos do cell.body);
			# procurar só no primeiro deixava a caixa de prédio dos outros corpos ligada
			var bodies: Array = [cell.body]
			if cell.root:
				for nd in cell.root.get_children():
					if nd is StaticBody3D and nd != cell.body:
						bodies.append(nd)
			for body: StaticBody3D in bodies:
				for oid in body.get_shape_owners():
					if body.shape_owner_get_shape_count(oid) != 1 or not (body.shape_owner_get_shape(oid, 0) is BoxShape3D):
						continue
					var o := body.shape_owner_get_transform(oid).origin
					if absf(o.x - p.x) < 0.02 and absf(o.z - p.y) < 0.02:
						body.shape_owner_set_disabled(oid, true)
						e["owner"] = [body, oid]
						return


func _lights(b: Building, on: bool) -> void:
	b.set_lights(on)


func _set_hide(slot: int, a: Vector4, b: Vector4) -> void:
	RenderingServer.global_shader_parameter_set("cv_hide_a%d" % slot, a)
	RenderingServer.global_shader_parameter_set("cv_hide_b%d" % slot, b)


func building_for(id: int) -> Building:
	return live[id]["b"] if live.has(id) else null
