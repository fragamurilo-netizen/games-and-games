class_name RegionTraffic
extends Node
## Trânsito das ruas geradas do estado, em volta do jogador. Cada carro é um Vehicle de verdade
## (o jogador pode tomar), leva gente da simulação dentro (VehicleCrew) e tem um motorista com
## jeito próprio de dirigir (perfis de data/traffic/fluxo.json: calmo, apressado, agressivo,
## idoso, aprendiz...). Os carros:
##  - têm origem e destino e seguem uma rota (A* nas vias), não ficam vagando;
##  - andam na faixa certa (avenida e rodovia dupla com duas por sentido), trocam de faixa para
##    ultrapassar ou para virar, voltam para a direita e fazem a curva por dentro do cruzamento;
##  - seguem o da frente pelo modelo IDM (distância em segundos, freio suave) e freiam para o que
##    estiver no caminho deles: outro carro, destroço, o jogador, gente atravessando;
##  - respeitam semáforo (verde, amarelo, vermelho, com onda verde), PARE e preferencial, esperam
##    brecha para entrar e para virar à esquerda, não fecham o cruzamento; de madrugada parte
##    deles trata o vermelho como PARE, como acontece nas cidades brasileiras;
##  - contornam carro quebrado ou parado pela contramão quando ela está livre, buzinam conforme a
##    paciência, abrem passagem para sirene; moto anda no corredor quando a fila para;
##  - ficam mais lentos na chuva e nas curvas; a quantidade segue a hora do dia (pico de manhã e
##    no fim da tarde, quase nada de madrugada) e o tipo de veículo segue o tipo de via.

const FAR := 190.0            ## além disso o carro é simulado mais devagar (sem raio no chão)
const SCAN_DT := 0.07
const S0 := 1.8               ## distância parada até o da frente (m)
const K_CAR := 0
const K_STATIC := 1           ## destroço, carro largado, estacionado no caminho
const K_PLAYER_CAR := 2
const K_PED := 3
const K_CHILD := 4
const K_PLAYER := 5

class RCar:
	var id := 0
	var v: Vehicle
	var a := -1                  # nó de onde veio
	var b := -1                  # nó para onde vai
	var nxt := -1                # nó depois de b (rota)
	var s := 0.0                 # metros andados de a para b
	var spd := 0.0
	var v0 := 11.0               # velocidade desejada neste trecho
	var route := PackedInt64Array()
	var ri := 0
	var lane := 0
	var lat := 0.0               # deslocamento atual para a direita do eixo
	var shift := 0.0             # desvio extra (contorno, corredor, dar passagem)
	var shift_target := 0.0
	var prof: Dictionary = {}
	var prof_id := "normal"
	var k_vel := 1.0
	var k_acc := 1.0
	var moto := false
	var half_w := 0.9
	# curva em andamento
	var tu := -1.0               # metros andados na curva (-1 = em trecho reto)
	var tlen := 0.0
	var t0 := Vector3.ZERO
	var t1 := Vector3.ZERO
	var t2 := Vector3.ZERO
	var turn_v := 6.0
	var turn_shift := 0.0        # desvio com que a curva foi traçada (curva de rua, sem cruzamento)
	var r_out := 0.0
	var lane_out := 0
	var in_j := -1               # cruzamento ocupado agora
	var j_out := -1
	# o que o motorista está vendo
	var gap := 1e9
	var lead_v := 0.0
	var lead_kind := -1
	var lead_id := -1            # id do carro da frente (-1 = não é carro)
	var lead_hw := 0.9
	var stop_gap := 1e9          # até a linha de retenção, se não pode entrar
	var scan_t := 0.0
	var lc_t := 0.0
	var wait := 0.0              # parado esperando a vez (s)
	var blocked := 0.0           # parado atrás de algo que não anda (s)
	var honk_cd := 0.0
	var make_way_t := 0.0        # em chamado, parado atrás de gente na rua (s)
	var stopped_j := -1          # já parou no PARE deste cruzamento
	var bypass := false
	var filtering := false
	var yielding := false
	var run_red := false         # de madrugada passa o vermelho depois de parar e olhar
	var run_yellow := false
	var oi := -1                 # índice na lista de obstáculos do quadro
	var nj := -1                 # próximo cruzamento de verdade no caminho
	var nj_in := -1              # por qual braço chega nele
	var nj_out := -1             # por qual braço sai
	var nj_dist := 1e9           # metros até a linha de retenção dele
	var acc_t := 0.0
	var acc := 0.0
	var resident := -1           # morador dono do carro (viagem de casa para o trabalho), se houver
	var duty := ""               # "policia" ou "socorro": indo atender um chamado (Responders)
	var halt := false            # encostou e parou no local do chamado

var game: Node
var region: RegionSim
var cars: Array = []
var wrecks: Array = []              # [Vehicle, segundo em que bateu]
var rng := RandomNumberGenerator.new()
var net: LaneNet
var cfg: Dictionary = {}
var time := 0.0
var poles: SignalPoles
var stats := {"vermelho": 0, "madrugada": 0, "chamado": 0, "buzinas": 0, "trocas": 0, "contornos": 0, "batidas": 0, "max_espera": 0.0, "corredor": 0}
var _graph: StreetGraph
var _t := 0.0
var _slow_t := 0.0
var _next_id := 1
var _inside: Dictionary = {}        # nó -> Array[RCar] dentro do cruzamento
var _toward: Dictionary = {}        # nó -> Array[RCar] chegando (em trecho reto)
var _on_edge: Dictionary = {}       # a<<20|b -> Array[RCar]
var _ob_pos := PackedVector3Array()
var _ob_vel := PackedVector3Array()
var _ob_fwd := PackedVector3Array()
var _ob_hw := PackedFloat32Array()
var _ob_hl := PackedFloat32Array()
var _ob_kind := PackedInt32Array()
var _ob_id := PackedInt32Array()
var _ob_bucket: Dictionary = {}
var _sirens: Array = []
var responders: Responders          ## viatura e ambulância que atendem os chamados dos moradores
var parking: CurbParking            ## carros estacionados no meio-fio
var commuters: Commuters            ## moradores que vão de carro (o carro deles)
var _weights: Dictionary = {}       # classe da via -> [[id, peso], ...]
var _dawn := false
var _rain := 0.0
var _night := false
var cost_ms := 0.0


func setup(g: Node, r: RegionSim) -> void:
	game = g
	region = r
	name = "TransitoDoEstado"
	rng.seed = int(DB.cfg("semente", 2026)) + 404
	var f := FileAccess.open("res://data/traffic/fluxo.json", FileAccess.READ)
	if f:
		cfg = JSON.parse_string(f.get_as_text())
	poles = SignalPoles.new()
	poles.name = "Semaforos"
	add_child(poles)
	responders = Responders.new()
	add_child(responders)
	responders.setup(g, self)
	parking = CurbParking.new()
	add_child(parking)
	parking.setup(self)
	commuters = Commuters.new()
	add_child(commuters)
	commuters.setup(self)


func vehicles() -> Array:
	var out: Array = []
	for c: RCar in cars:
		if is_instance_valid(c.v):
			out.append(c.v)
	for w: Array in wrecks:
		if is_instance_valid(w[0]):
			out.append(w[0])
	if parking:
		out.append_array(parking.vehicles())
	if commuters:
		# carros dos moradores parados no destino (os que estão andando já estão em `cars`)
		for v: Variant in commuters.cars.values():
			if is_instance_valid(v) and not v in out:
				out.append(v)
	return out


func car_of(v: Vehicle) -> RCar:
	for c: RCar in cars:
		if c.v == v:
			return c
	return null


## Quanto do trânsito cheio roda agora (0..1), pela hora e pelo dia da semana.
func demand() -> float:
	var hours: Array = cfg.get("por_hora", [])
	if hours.size() < 24:
		return 1.0
	var h := Clock.hour_f()
	var i := int(floorf(h)) % 24
	var k := h - floorf(h)
	var d := lerpf(float(hours[i]), float(hours[(i + 1) % 24]), k)
	if Clock.is_weekend():
		d = lerpf(d, minf(d, 0.75), 0.6) * (1.0 if h > 10.0 and h < 20.0 else float(cfg.get("fim_de_semana", 0.7)))
	return clampf(d, 0.03, 1.0)


func _target() -> int:
	if _graph == null:
		return 0
	var per_km := float(region.cfg.get("carros_por_km", 7.0))
	# só a parte perto do jogador (o grafo cobre 5x5 células; carros ficam a ~400 m)
	var share := clampf(PI * 400.0 * 400.0 / maxf(_graph.bounds.get_area(), 1.0), 0.0, 1.0)
	var full := clampi(int(_graph.car_len / 1000.0 * per_km * share), 0, int(region.cfg.get("max_carros", 36)))
	return maxi(int(round(full * demand())), mini(full, 2))


func _physics_process(delta: float) -> void:
	if region == null or region.graph == null:
		return
	var t_us := Time.get_ticks_usec()
	if region.graph != _graph:
		if OS.has_environment("CV_DEBUG_TRANSITO"):
			print("  [grafo novo] foco %s, %d carros" % [region.focus, cars.size()])
		_graph = region.graph
		net = LaneNet.new()
		net.build(_graph, cfg)
		_rehome()
		poles.reset(net, region)
		parking.clear()
	time += delta
	var focus: Vector3 = region.focus
	# carro tomado pelo jogador ou batido sai do trânsito
	for c: RCar in cars.duplicate():
		if not is_instance_valid(c.v):
			_drop(c)
		elif c.v.mode != Vehicle.AI:
			_drop(c)
			if c.v.mode == Vehicle.PARKED:
				_crashed(c)
			if not c.v in game.loose_vehicles:
				game.loose_vehicles.append(c.v)
	_slow_t -= delta
	if _slow_t <= 0.0:
		_slow_t = 0.5
		_slow_tick(focus)
	_index()
	for c: RCar in cars:
		var d2 := Vector2(c.v.global_position.x - focus.x, c.v.global_position.z - focus.z).length_squared()
		if d2 < FAR * FAR:
			_drive(c, delta, true)
		else:
			c.acc_t += delta
			if (c.id + Engine.get_physics_frames()) % 3 == 0:
				_drive(c, c.acc_t, false)
				c.acc_t = 0.0
	poles.update(time, focus)
	parking.update(delta, focus)
	commuters.update(delta)
	cost_ms = lerpf(cost_ms, (Time.get_ticks_usec() - t_us) / 1000.0, 0.05)


func _slow_tick(focus: Vector3) -> void:
	var mad: Array = cfg.get("madrugada", [0.0, 5.0])
	_dawn = Clock.in_window(Clock.hour_f(), float(mad[0]), float(mad[1]))
	_rain = Weather.current.rain if Weather.current else 0.0
	var night: bool = game.is_night() if game.has_method("is_night") else false
	if night != _night:
		_night = night
		for c: RCar in cars:
			c.v.set_lights(night)
	var want := _target()
	var spawned := 0
	while cars.size() < want and spawned < 3:
		if not _spawn(focus, cars.size() < want / 2):
			break
		spawned += 1
	for c: RCar in cars.duplicate():
		var d := Vector2(c.v.global_position.x - focus.x, c.v.global_position.z - focus.z).length()
		if c.duty != "":
			continue                     # em chamado: só sai quando termina (Responders)
		if d > 470.0 or (d > 230.0 and cars.size() > want + 2 and rng.randf() < 0.15) or (c.wait > 45.0 and d > 130.0):
			_drop(c)
			c.v.queue_free()
	for w: Array in wrecks.duplicate():
		var v: Variant = w[0]
		if not is_instance_valid(v) or (v as Vehicle).mode == Vehicle.PLAYER:
			wrecks.erase(w)
			continue
		var wv := v as Vehicle
		if time - float(w[1]) > 90.0 and wv.global_position.distance_to(focus) > 260.0:
			wrecks.erase(w)
			game.loose_vehicles.erase(wv)
			wv.queue_free()
	_sirens.clear()
	for v: Variant in game.all_vehicles() if game.has_method("all_vehicles") else []:
		if is_instance_valid(v) and (v as Vehicle).siren_on:
			_sirens.append(v)


func _drop(c: RCar) -> void:
	_leave_junction(c)
	cars.erase(c)


func _crashed(c: RCar) -> void:
	## Levou uma batida (Vehicle.knock): vira destroço, o motorista desce (VehicleCrew), quem
	## está por perto reage (LifeSystem) e o resto do trânsito contorna.
	c.v.wrecked = true
	c.v.locked = false
	c.v.set_brake(false)
	c.v._coast += c.v.global_transform.basis.z * c.spd
	wrecks.append([c.v, time])
	stats["batidas"] += 1
	Bus.noise.emit(c.v.global_position, 45.0, "batida", c.v)


func _rehome() -> void:
	## Grafo novo: os carros são recolocados na via mais próxima e traçam rota de novo.
	_inside.clear()
	for c: RCar in cars.duplicate():
		var p := c.v.global_position
		var n := _graph.nearest(p, true, 25.0)
		var nb := _graph.car_neighbors(n) if n >= 0 else PackedInt64Array()
		if n < 0 or nb.is_empty():
			c.v.queue_free()
			cars.erase(c)
			continue
		# segue no rumo em que já ia
		var fwd := c.v.global_transform.basis.z
		var best := int(nb[0])
		var bd := -2.0
		for m: int in nb:
			var d := net.dir(n, m).dot(fwd)
			if d > bd:
				bd = d
				best = m
		c.a = n
		c.b = best
		c.s = 0.0
		c.tu = -1.0
		c.in_j = -1
		c.route = PackedInt64Array()
		c.lane = mini(c.lane, net.lanes(c.a, c.b) - 1)
		c.lat = net.lane_off(c.a, c.b, c.lane)
		c.shift = 0.0
		c.shift_target = 0.0
		_pick_next(c)


# ------------------------------------------------------------------ nascer

func _spawn(focus: Vector3, anywhere: bool) -> bool:
	var e := _graph.random_car_edge(rng, focus, 0.0 if anywhere else 160.0, 420.0)
	if e.x < 0:
		return false
	var s0 := rng.randf_range(0.0, net.length(e.x, e.y) * 0.4)      # nunca depois da linha de retenção
	var at := net.point(e.x, e.y, s0, 0.0)
	for o: RCar in cars:
		if is_instance_valid(o.v) and o.v.global_position.distance_to(at) < 18.0:
			return false
	for w: Array in wrecks:
		if is_instance_valid(w[0]) and (w[0] as Vehicle).global_position.distance_to(at) < 18.0:
			return false
	var c := add_car(_kind(_graph.cls_of(e.x, e.y)), e.x, e.y, s0)
	_find_junction(c)
	c.spd = c.v0 * 0.6 if c.nj_dist > 35.0 else 0.0      # nasceu colado num cruzamento: sai parado
	return true


## Põe um carro no trânsito no trecho a->b (usado pelo sorteio e pelas viagens dos moradores).
func add_car(kind: String, a: int, b: int, s: float, v: Vehicle = null, staff := true) -> RCar:
	if v == null:
		v = game.traffic.make_vehicle(kind)
	if v.get_parent() != self:
		if v.get_parent():
			v.get_parent().remove_child(v)
		add_child(v)
	v.set_mode(Vehicle.AI)
	v.driver_id = -1
	v.set_lights(_night)
	var c := RCar.new()
	c.id = _next_id
	_next_id += 1
	c.v = v
	c.a = a
	c.b = b
	c.s = s
	c.moto = v.two_wheels()
	c.half_w = v.width * 0.5
	c.lane = rng.randi() % net.lanes(a, b)
	c.lat = net.lane_off(a, b, c.lane)
	if staff and game.get("crew") != null and game.crew:
		game.crew._staff(v)
	_profile(c)
	_edge_speed(c)
	cars.append(c)
	_pick_next(c)
	_place(c, 1.0, true)
	return c


func _kind(cls: int) -> String:
	## Sorteio pelo peso de trânsito de cada modelo, ajustado pelo tipo de via (caminhão na
	## rodovia, moto na rua) e pela hora (caminhão roda mais de noite).
	if not _weights.has(cls):
		var mix: Dictionary = (cfg.get("mistura_por_via", {}) as Dictionary).get(str(cls), {})
		var arr: Array = []
		for id in DB.vehicles:
			var d: Dictionary = DB.vehicles[id]
			var w := float(d.get("transito", 0.0))
			var vc := String(d.get("classe", "carro"))
			if w <= 0.0 or not vc in ["carro", "moto", "caminhao"]:
				continue
			arr.append([id, w * float(mix.get(vc, 1.0)), vc])
		_weights[cls] = arr
	var arr2: Array = _weights[cls]
	if arr2.is_empty():
		return "sedan"
	var truck_k := float(cfg.get("caminhao_de_noite", 1.6)) if _night else 1.0
	var tot := 0.0
	for e: Array in arr2:
		tot += float(e[1]) * (truck_k if e[2] == "caminhao" else 1.0)
	var r := rng.randf() * tot
	for e: Array in arr2:
		r -= float(e[1]) * (truck_k if e[2] == "caminhao" else 1.0)
		if r <= 0.0:
			return e[0]
	return arr2[-1][0]


func _profile(c: RCar) -> void:
	var profs: Dictionary = cfg.get("perfis", {})
	var pick := "normal"
	var tot := 0.0
	for k in profs:
		tot += float(profs[k].get("peso", 0.0))
	var r := rng.randf() * tot
	for k in profs:
		r -= float(profs[k].get("peso", 0.0))
		if r <= 0.0:
			pick = k
			break
	# o jeito de quem dirige pesa: idade e traços da pessoa ao volante
	var drv: Person = null
	if c.v.driver_id >= RegionSim.ID0 and region:
		drv = region.by_id.get(c.v.driver_id)          # morador daqui no carro dele
	elif c.v.driver_id >= 0 and game.sim and c.v.driver_id < game.sim.people.size():
		drv = game.sim.people[c.v.driver_id]
	if drv:
		if drv.age >= 70 and rng.randf() < 0.7:
			pick = "idoso"
		else:
			var by_trait: Dictionary = cfg.get("perfil_por_traco", {})
			for t in drv.traits:
				if by_trait.has(t) and rng.randf() < 0.5:
					pick = by_trait[t]
					break
	if c.v.kind == "autoescola":
		pick = "aprendiz"
	c.prof_id = pick
	c.prof = profs.get(pick, {})
	var vc: Dictionary = (cfg.get("veiculo", {}) as Dictionary).get(String(c.v.def.get("classe", "carro")), {})
	c.k_vel = float(c.prof.get("vel", 1.0)) * float(vc.get("vel", 1.0)) * rng.randf_range(0.95, 1.05)
	c.k_acc = float(vc.get("acel", 1.0))
	c.run_red = rng.randf() < float(c.prof.get("fura_madrugada", 0.3))
	c.run_yellow = rng.randf() < float(c.prof.get("fura_amarelo", 0.2))


func _edge_speed(c: RCar) -> void:
	c.v0 = minf(net.speed_of(c.a, c.b) * c.k_vel, c.v.max_speed() * 0.9)
	if c.duty != "":
		# em chamado: acima do limite, mas no que o carro e a via aguentam
		c.v0 = minf(net.speed_of(c.a, c.b) * float(cfg.get("atendimento", {}).get("vel_chamado", 1.4)), c.v.max_speed() * 0.95)


# ------------------------------------------------------------------ rota

func _pick_next(c: RCar) -> void:
	## Escolhe o nó depois de `b` seguindo a rota; sem rota (ou fora dela), traça outra.
	if c.ri + 2 < c.route.size() and c.route[c.ri + 1] == c.b:
		c.ri += 1
		c.nxt = int(c.route[c.ri + 1])
		return
	var nb := _graph.car_neighbors(c.b)
	if nb.size() <= 1:
		c.nxt = c.a                       # rua sem saída: retorno
		c.route = PackedInt64Array()
		return
	var here := _graph.pos[c.b]
	for tries in 5:
		var dest: int = _graph.car_nodes[rng.randi() % _graph.car_nodes.size()]
		if _graph.pos[dest].distance_to(here) < 220.0:
			continue
		var path := _graph.astar.get_id_path(c.b, dest)
		if path.size() >= 3 and path[1] != c.a:
			c.route = path
			c.ri = 0
			c.nxt = int(path[1])
			return
	# sem rota boa: segue em frente
	var best := -1
	var bd := -2.0
	var d0 := net.dir(c.a, c.b)
	for m: int in nb:
		if m == c.a:
			continue
		var d := net.dir(c.b, m).dot(d0) + rng.randf() * 0.4
		if d > bd:
			bd = d
			best = m
	c.nxt = best if best >= 0 else c.a
	c.route = PackedInt64Array()


## Nó `k` passos à frente no caminho: 0 = b, 1 = o seguinte... (-1 se a rota não chega lá).
func _route_node(c: RCar, k: int) -> int:
	if k == 0:
		return c.b
	if k == 1:
		return c.nxt
	var i := c.ri + k
	if i < c.route.size() and c.ri < c.route.size() and c.route[c.ri] == c.b:
		return int(c.route[i])
	return -1


## Acha o próximo cruzamento de verdade no caminho (pode estar alguns trechos à frente) e a
## distância até a linha de retenção dele.
func _find_junction(c: RCar) -> void:
	c.nj = -1
	c.nj_dist = 1e9
	var a := c.a
	var b := c.b
	var k := 0
	var dist := net.length(a, b) - c.s
	if c.tu >= 0.0:
		a = c.b
		b = c.nxt
		k = 1
		dist = (c.tlen - c.tu) + net.length(a, b) - c.r_out
	if b < 0:
		return
	for guard in 14:
		var out := _route_node(c, k + 1)
		if net.junctions.has(b):
			if out < 0 or out == a:
				# a rota acaba aqui: conta como quem segue em frente (a rota nova sai na hora)
				out = _straight_arm(net.junctions[b], a)
			var L := net.length(a, b)
			c.nj = b
			c.nj_in = a
			c.nj_out = out
			c.nj_dist = dist - minf(net.radius(b), L * 0.45)
			return
		if out < 0 or dist > 120.0:
			return
		dist += net.length(b, out)
		a = b
		b = out
		k += 1


func _straight_arm(j: LaneNet.Junction, from: int) -> int:
	var d0 := net.dir(from, j.node)
	var best := -1
	var bd := -2.0
	for m: int in j.arms:
		if m == from:
			continue
		var d := net.dir(j.node, m).dot(d0)
		if d > bd:
			bd = d
			best = m
	return best


## Manda o carro para um nó de destino (viagem de morador). Devolve falso se não há caminho.
func route_to(c: RCar, dest: int) -> bool:
	var path := _graph.astar.get_id_path(c.b, dest)
	if path.size() < 2:
		return false
	c.route = path
	c.ri = 0
	c.nxt = int(path[1])
	return true


# ------------------------------------------------------------------ o que há em volta

func _index() -> void:
	_toward.clear()
	_on_edge.clear()
	_ob_pos.clear()
	_ob_vel.clear()
	_ob_fwd.clear()
	_ob_hw.clear()
	_ob_hl.clear()
	_ob_kind.clear()
	_ob_id.clear()
	_ob_bucket.clear()
	for c: RCar in cars:
		var fwd := c.v.global_transform.basis.z
		# parado no local do chamado conta como obstáculo fixo: os outros contornam
		c.oi = _add_ob(c.v.global_position, fwd * c.spd, fwd, c.half_w, c.v.length * 0.5, K_STATIC if c.halt else K_CAR, c.id)
		if c.nj >= 0:
			if not _toward.has(c.nj):
				_toward[c.nj] = []
			(_toward[c.nj] as Array).append(c)
		if c.tu < 0.0:
			var k := (c.a << 20) | c.b
			if not _on_edge.has(k):
				_on_edge[k] = []
			(_on_edge[k] as Array).append(c)
	for w: Array in wrecks:
		if is_instance_valid(w[0]):
			var wv: Vehicle = w[0]
			_add_ob(wv.global_position, Vector3.ZERO, wv.global_transform.basis.z, wv.width * 0.5, wv.length * 0.5, K_STATIC)
	for v: Variant in parking.spots.values():
		if is_instance_valid(v):
			var pk := v as Vehicle
			_add_ob(pk.global_position, Vector3.ZERO, pk.global_transform.basis.z, pk.width * 0.5, pk.length * 0.5, K_STATIC)
	var pv: Vehicle = null
	if game.player:
		pv = game.player.vehicle
		if pv:
			var f := pv.global_transform.basis.z
			_add_ob(pv.global_position, f * pv.speed, f, pv.width * 0.5, pv.length * 0.5, K_PLAYER_CAR)
		else:
			_add_ob(game.player.global_position, Vector3.ZERO, Vector3.FORWARD, 0.35, 0.35, K_PLAYER)
	for lv: Variant in game.loose_vehicles:
		if is_instance_valid(lv) and lv != pv and (lv as Vehicle).mode == Vehicle.PARKED and not (lv as Vehicle).wrecked:
			var l := lv as Vehicle
			_add_ob(l.global_position, Vector3.ZERO, l.global_transform.basis.z, l.width * 0.5, l.length * 0.5, K_STATIC)
	if game.npcs:
		for nb: Variant in game.npcs.bodies.values():
			if not is_instance_valid(nb):
				continue
			var body := nb as NpcBody
			if body.person == null or not body.person.ride.is_empty():
				continue
			_add_ob(body.global_position, Vector3.ZERO, Vector3.FORWARD, 0.3, 0.3, K_CHILD if body.person.age < 13 else K_PED)


func _add_ob(p: Vector3, vel: Vector3, fwd: Vector3, hw: float, hl: float, kind: int, id := 0) -> int:
	var i := _ob_pos.size()
	_ob_id.append(id)
	_ob_pos.append(p)
	_ob_vel.append(vel)
	_ob_fwd.append(fwd)
	_ob_hw.append(hw)
	_ob_hl.append(hl)
	_ob_kind.append(kind)
	var k := Vector2i(floori(p.x / 40.0), floori(p.z / 40.0))
	if not _ob_bucket.has(k):
		_ob_bucket[k] = []                 # Array comum: PackedInt32Array dentro de Dictionary é copiado no "as"
	(_ob_bucket[k] as Array).append(i)
	return i


## Caminho que o carro vai fazer nos próximos `look` metros (pontos no centro da faixa dele,
## deslocados `sh` metros para a direita).
func _path(c: RCar, sh: float, look: float) -> PackedVector3Array:
	var pts := PackedVector3Array()
	var a := c.a
	var b := c.b
	var s := c.s
	var lane := c.lane
	var ri := c.ri
	var rem := look
	if c.tu >= 0.0:
		# curva de rua sem cruzamento: o caminho pedido (sh) também vale na curva
		var street := not net.junctions.has(c.b) and c.nxt != c.a
		var extra := (sh - c.shift) if street else 0.0
		var d_out := net.dir(c.b, c.nxt)
		var here := c.v.global_position
		if absf(extra) > 0.001:
			here += LaneNet.right_of(Vector3(c.v.global_transform.basis.z.x, 0, c.v.global_transform.basis.z.z).normalized()) * extra
		pts.append(here)
		pts.append(c.t2 + LaneNet.right_of(d_out) * ((sh - c.turn_shift) if street else 0.0))
		rem -= maxf(c.tlen - c.tu, 0.0)
		a = c.b
		b = c.nxt
		s = c.r_out
		lane = c.lane_out
		ri += 1
		var L0 := net.length(a, b)
		pts.append(net.point(a, b, L0, net.lane_off(a, b, lane) + (sh if street else 0.0)))
		rem -= L0 - s
	else:
		pts.append(net.point(a, b, s, c.lat + sh))
		var L := net.length(a, b)
		pts.append(net.point(a, b, L, c.lat + sh))
		rem -= L - s
	var guard := 0
	var keep := sh if c.tu < 0.0 or (not net.junctions.has(c.b) and c.nxt != c.a) else 0.0     # o desvio vale até o próximo cruzamento de verdade
	while rem > 0.0 and guard < 10:
		guard += 1
		if net.junctions.has(b):
			keep = 0.0
		var n := -1
		if c.tu < 0.0 and guard == 1:
			n = c.nxt
		elif ri + 2 < c.route.size() and c.route[ri + 1] == b:
			ri += 1
			n = int(c.route[ri + 1])
		if n < 0 or n == a:
			break
		a = b
		b = n
		lane = mini(lane, net.lanes(a, b) - 1)
		var L2 := net.length(a, b)
		var off := net.lane_off(a, b, lane) + keep
		pts.append(net.point(a, b, minf(L2, 2.0), off))
		pts.append(net.point(a, b, L2, off))
		rem -= L2
	return pts


## O que está no caminho: [distância livre até ele, velocidade dele no meu rumo, tipo, meia
## largura]. Distância 1e9 = caminho livre.
func _scan(c: RCar, sh: float, look: float, narrow := false) -> Array:
	var pts := _path(c, sh, look)
	var best := 1e9
	var bv := 0.0
	var bk := -1
	var bw := 0.9
	var bi := -1
	var lo := pts[0]
	var hi := pts[0]
	for p: Vector3 in pts:
		lo = Vector3(minf(lo.x, p.x), 0, minf(lo.z, p.z))
		hi = Vector3(maxf(hi.x, p.x), 0, maxf(hi.z, p.z))
	var my_hw := 0.35 if narrow else c.half_w
	var my_hl := c.v.length * 0.5
	for bz in range(floori((lo.z - 5.0) / 40.0), floori((hi.z + 5.0) / 40.0) + 1):
		for bx in range(floori((lo.x - 5.0) / 40.0), floori((hi.x + 5.0) / 40.0) + 1):
			var arr: Variant = _ob_bucket.get(Vector2i(bx, bz))
			if arr == null:
				continue
			for i: int in arr:
				if i == c.oi:
					continue
				var q := _ob_pos[i]
				var kind := _ob_kind[i]
				var margin := 0.3
				if kind == K_PED or kind == K_PLAYER:
					margin = 0.65
				elif kind == K_CHILD:
					margin = 1.4
				elif narrow:
					margin = 0.0
				var lim := my_hw + _ob_hw[i] + margin
				var arc := 0.0
				for k in pts.size() - 1:
					var A := pts[k]
					var ab := Vector2(pts[k + 1].x - A.x, pts[k + 1].z - A.z)
					var len := ab.length()
					if len < 0.01:
						continue
					var rel := Vector2(q.x - A.x, q.z - A.z)
					var t := rel.dot(ab) / (len * len)
					if k == 0 and t <= 0.0:
						# ficou para trás; se está em cima de mim, o de número maior espera o outro sair
						if kind == K_CAR and rel.length() < 2.2 and c.id > _ob_id[i] and 0.0 < best:
							best = 0.0
							bv = 0.0
							bk = kind
							bw = _ob_hw[i]
							bi = _ob_id[i]
						break
					var tc := clampf(t, 0.0, 1.0)
					var d := (rel - ab * tc).length()
					if d < lim:
						var sd := Vector3(ab.x, 0, ab.y) / len
						var align := absf(_ob_fwd[i].dot(sd))
						var hl := lerpf(_ob_hw[i] + 0.2, _ob_hl[i], align) if kind <= K_PLAYER_CAR else 0.3
						var free := arc + tc * len - my_hl - hl
						if free < best:
							best = free
							bv = _ob_vel[i].dot(sd)
							bk = kind
							bw = _ob_hw[i]
							bi = _ob_id[i] if kind == K_CAR else -1
						break
					arc += len
	return [best, bv, bk, bw, bi]


# ------------------------------------------------------------------ dirigir

func _drive(c: RCar, dt: float, near: bool) -> void:
	if not is_instance_valid(c.v):
		return
	c.scan_t -= dt
	if c.scan_t <= 0.0:
		c.scan_t = SCAN_DT * (1.0 if near else 2.5) + float(c.id % 5) * 0.004
		_sense(c, near)
	else:
		c.gap -= (c.spd - c.lead_v) * dt
		c.stop_gap -= c.spd * dt
		c.nj_dist -= c.spd * dt
	if c.halt:
		# encostou no local do chamado: freia até parar e fica
		c.spd = maxf(c.spd - 4.5 * dt, 0.0)
		c.v.braking = true
		c.v.speed = c.spd
		c.v.spin_wheels(c.spd * dt)
		c.wait = 0.0
		_advance(c, c.spd * dt)
		_place(c, dt, near)
		return
	# velocidade desejada agora: via, perfil, chuva, curva à frente, manobra
	var v0 := c.v0 * (1.0 - _rain * float(cfg.get("chuva_vel", 0.22)))
	var bcomf := float(c.prof.get("freio", 2.4))
	if c.tu >= 0.0:
		v0 = minf(v0, c.turn_v)
	elif c.nxt >= 0:
		var L := net.length(c.a, c.b)
		var r_in := minf(net.radius(c.b), L * 0.45)
		var dist := maxf(L - r_in - c.s, 0.0)
		v0 = minf(v0, sqrt(pow(_curve_speed(c.a, c.b, c.nxt, r_in), 2.0) + 2.0 * bcomf * dist))
	if c.bypass:
		v0 = minf(v0, 5.0)
	if c.filtering:
		v0 = minf(v0, float(cfg.get("corredor_moto", {}).get("vel_max", 7.0)))
	if c.yielding:
		v0 = minf(v0, 1.5)
	v0 = maxf(v0, 0.5)
	# IDM: acelera até v0, guarda distância em segundos, freia suave para o que vier primeiro
	var amax := float(c.prof.get("acel", 2.0)) * c.k_acc
	var T := float(c.prof.get("tempo", 1.3))
	var acc := amax * (1.0 - pow(c.spd / v0, 4.0))
	var root := 2.0 * sqrt(amax * bcomf)
	if c.gap < 1e8:
		var s_star := S0 + maxf(c.spd * T + c.spd * (c.spd - c.lead_v) / root, 0.0)
		acc -= amax * pow(s_star / maxf(c.gap, 0.3), 2.0)
	if c.stop_gap < 1e8:
		var s_stop := 0.4 + maxf(c.spd * 0.4 + c.spd * c.spd / root, 0.0)
		acc = minf(acc, amax * (1.0 - pow(c.spd / v0, 4.0) - pow(s_stop / maxf(c.stop_gap, 0.3), 2.0)))
	acc = clampf(acc, -9.0, amax)
	c.acc = acc
	c.spd = clampf(c.spd + acc * dt, 0.0, v0 * 1.08 + 0.5)
	if c.gap < 0.2 or c.stop_gap < 0.1:
		c.spd = 0.0
	c.v.braking = acc < -0.9 or c.spd < 0.15
	c.v.speed = c.spd
	var step := c.spd * dt
	c.v.spin_wheels(step)
	if c.spd < 0.3:
		c.wait += dt
		stats["max_espera"] = maxf(float(stats["max_espera"]), c.wait)
	elif c.spd > 2.0:
		c.wait = 0.0
	_advance(c, step)
	_place(c, dt, near)


func _curve_speed(a: int, b: int, n: int, r_in: float) -> float:
	var ang := absf(net.turn_angle(a, b, n))
	if ang < 0.12:
		return 99.0
	var r := maxf(r_in, 2.0) / tan(minf(ang, 3.0) * 0.5)
	return sqrt(float(cfg.get("curva_acel_lateral", 2.3)) * clampf(r, 2.2, 400.0))


static func wants_bypass(static_lead: bool, blocked: float, dist_line: float, turning: bool, side_gap: float, side_speed: float, lead_gap: float, duty: bool) -> bool:
	## Contramão para passar de destroço ou fila parada. Quem vem no outro sentido
	## precisa estar a mais de 6 s. Um destroço que aparece dos dois lados na mesma
	## distância não conta como trânsito contrário.
	if not static_lead or turning or dist_line <= 8.0:
		return false
	if blocked <= (0.5 if duty else 1.2):
		return false
	var side_clear := side_gap > 16.0 and (side_speed > -0.5 or side_gap / maxf(-side_speed, 0.1) > 6.0)
	if not side_clear and side_gap > 0.0 and absf(side_gap - lead_gap) < 7.0:
		side_clear = true
	return side_clear


func _sense(c: RCar, near: bool) -> void:
	var look := clampf(c.spd * 3.5 + 14.0, 18.0, 75.0)
	var res := _scan(c, c.shift, look, c.filtering)
	c.gap = res[0]
	c.lead_v = res[1]
	c.lead_kind = res[2]
	c.lead_hw = res[3]
	c.lead_id = res[4]
	c.stop_gap = 1e9
	_find_junction(c)
	var dist_line := c.nj_dist
	if c.nj >= 0 and dist_line > -0.5 and dist_line < maxf(30.0, c.spd * c.spd / 3.0 + 14.0):
		var j: LaneNet.Junction = net.junctions[c.nj]
		if not _may_enter(c, j, dist_line):
			c.stop_gap = maxf(dist_line - c.v.length * 0.5 - 0.3, 0.0)
	if not near:
		return
	var sdt := SCAN_DT
	# parado atrás de algo que não vai andar
	var static_lead: bool = c.lead_kind == K_STATIC or (c.lead_kind == K_PLAYER_CAR and absf(c.lead_v) < 0.5)
	# em chamado, fila parada ou carro encostado na frente também se contorna pela contramão
	if c.duty != "" and c.lead_kind == K_CAR and c.lead_v < 2.0:
		static_lead = true
	# atrás de destroço ou de gente parada o tempo conta mesmo se o carro ainda rasteja;
	# só zera quando o caminho abre de verdade (senão a espera oscila e o contorno nunca sai)
	var behind := (static_lead or c.lead_kind == K_PLAYER) and c.gap < (16.0 if c.duty != "" else 12.0)
	if behind and c.spd < (4.0 if c.duty != "" else 2.8):
		c.blocked += sdt
	elif not behind and (c.spd > 3.2 or c.gap > 18.0):
		c.blocked = 0.0
	# buzina conforme a paciência
	c.honk_cd -= sdt
	if c.blocked > float(c.prof.get("buzina", 6.0)) and c.honk_cd <= 0.0:
		c.honk_cd = rng.randf_range(3.0, 7.0)
		stats["buzinas"] += 1
		Bus.noise.emit(c.v.global_position, 26.0, "buzina", c.v)
	# contorna pela esquerda (contramão, se preciso) o que está parado na faixa
	if c.bypass:
		if c.shift_target != 0.0 and absf(c.shift - c.shift_target) < 0.3 and _beside_clear(c):
			c.shift_target = 0.0
		elif c.shift_target == 0.0 and absf(c.shift) < 0.15:
			c.bypass = false
	elif static_lead and c.blocked > (0.5 if c.duty != "" else 1.2) and dist_line > 8.0 and (c.tu < 0.0 or not net.junctions.has(c.b)):
		# volta folgada e, se do outro lado tem carro parado, a justa; vale também na curva de rua
		for gap_side: float in [1.0, 0.4]:
			var ds := -(c.lead_hw + c.half_w + gap_side) - maxf(c.shift, 0.0)
			var side := _scan(c, ds, 60.0)
			if wants_bypass(true, c.blocked, dist_line, false, float(side[0]), float(side[1]), c.gap, c.duty != ""):
				c.shift_target = ds
				c.bypass = true
				c.blocked = 0.0
				stats["contornos"] += 1
				break
	# sirene atrás: encosta à direita e quase para
	var yield_now := false
	# A viatura pode sair do mapa entre duas atualizações da lista.
	for entry: Variant in _sirens:
		if not is_instance_valid(entry):
			continue
		var sv := entry as Vehicle
		var rel := sv.global_position - c.v.global_position
		var fwd := c.v.global_transform.basis.z
		if rel.length() < 70.0 and rel.dot(fwd) < 4.0 and sv.global_transform.basis.z.dot(fwd) > 0.3 and absf(sv.speed) > 2.0:
			yield_now = true
	if c.duty != "":
		yield_now = false
		# gente parada na frente da viatura ou da ambulância: depois de um instante ouve a sirene e
		# a buzina e sai para o lado (sem isso o chamado ficava parado atrás de quem estava na rua)
		if (c.lead_kind == K_PED or c.lead_kind == K_CHILD) and c.gap < 5.0 and c.spd < 1.0:
			c.make_way_t += sdt
			if c.make_way_t > 1.5:
				c.make_way_t = 0.0
				_make_way(c)
		else:
			c.make_way_t = 0.0
	if yield_now != c.yielding and not c.bypass:
		c.yielding = yield_now
		c.shift_target = 0.9 if yield_now else 0.0
	# moto no corredor: a fila parou e há duas faixas no mesmo sentido
	if c.moto and not c.bypass and not c.yielding and c.tu < 0.0:
		var filt: Dictionary = cfg.get("corredor_moto", {})
		var nl := net.lanes(c.a, c.b)
		if not c.filtering and nl >= 2 and c.lead_kind == K_CAR and c.gap < 12.0 and c.lead_v < float(filt.get("vel_fila", 4.0)) and dist_line > 14.0:
			var w := net.lane_w(c.a, c.b)
			c.shift_target = -w * 0.5 if c.lane == 0 else w * 0.5
			c.filtering = true
			stats["corredor"] += 1
		elif c.filtering and (nl < 2 or (c.gap > 30.0 and absf(c.shift - c.shift_target) < 0.2 and _beside_clear(c))):
			c.filtering = false
			c.shift_target = 0.0
	# troca de faixa
	c.lc_t -= sdt
	if c.lc_t <= 0.0 and c.tu < 0.0 and not c.bypass and not c.filtering:
		c.lc_t = 0.9 + float(c.id % 7) * 0.05
		_lane_change(c, dist_line)


func _lane_change(c: RCar, dist_line: float) -> void:
	var nl := net.lanes(c.a, c.b)
	if nl < 2:
		c.lane = 0
		return
	c.lane = mini(c.lane, nl - 1)
	var want := c.lane
	var mandatory := false
	if c.nj >= 0 and dist_line < 90.0:
		var ang := net.turn_angle(c.nj_in, c.nj, c.nj_out)
		if ang > 0.6:
			want = nl - 1
			mandatory = true
		elif ang < -0.6:
			want = 0
			mandatory = true
	if not mandatory:
		if c.lead_kind == K_CAR and c.gap < maxf(14.0, c.spd * 2.2) and c.lead_v < c.v0 * 0.72:
			want = c.lane + 1 if c.lane + 1 < nl else c.lane - 1     # ultrapassa
		elif c.lane > 0 and c.gap > 40.0 and rng.randf() < 0.4 + float(c.prof.get("cortesia", 0.3)):
			want = c.lane - 1                                           # volta para a direita
	if want == c.lane or dist_line < 9.0:
		return
	var ds := net.lane_off(c.a, c.b, want) - net.lane_off(c.a, c.b, c.lane)
	var need := 5.0 + c.spd * (0.5 if mandatory else 0.9)
	var side := _scan(c, ds, maxf(22.0, c.spd * 2.5))
	if float(side[0]) < need:
		return
	if not _rear_clear(c, ds, 0.6 if mandatory else 1.0 + float(c.prof.get("cortesia", 0.3))):
		return
	c.lane = want
	stats["trocas"] += 1


func _rear_clear(c: RCar, ds: float, k: float) -> bool:
	## Ninguém vindo por trás (ou ao lado) na faixa de destino.
	var p := c.v.global_position
	var f := c.v.global_transform.basis.z
	var r := Vector3(-f.z, 0, f.x)
	for o: RCar in cars:
		if o == c:
			continue
		var rel := o.v.global_position - p
		if absf(rel.x) > 40.0 or absf(rel.z) > 40.0:
			continue
		var along := rel.dot(f)
		if along > 4.0 or along < -(8.0 + o.spd * 1.3 * k):
			continue
		if absf(rel.dot(r) - ds) < 1.7 and o.v.global_transform.basis.z.dot(f) > 0.5:
			return false
	return true


func _make_way(c: RCar) -> void:
	## Quem está a pé na faixa, logo à frente de um carro em chamado, dá um passo para o lado
	## (o lado em que já estava); caído, em atendimento ou se levantando fica onde está.
	Bus.noise.emit(c.v.global_position, 26.0, "buzina", c.v)
	stats["buzinas"] += 1
	if game.npcs == null:
		return
	var fwd := c.v.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var side := fwd.cross(Vector3.UP).normalized()
	var front := c.v.global_position + fwd * c.v.length * 0.5
	for nb: Variant in game.npcs.bodies.values():
		if not is_instance_valid(nb):
			continue
		var body := nb as NpcBody
		var p := body.person
		if p == null or not p.alive() or not p.ride.is_empty() or p.pose == "caido" or p.state == Person.RIDE:
			continue
		if (body.ragdoll and body.ragdoll.active) or body.getting_up():
			continue
		var rel := body.global_position - front
		rel.y = 0.0
		var ahead := rel.dot(fwd)
		var lat := rel.dot(side)
		if ahead < -1.0 or ahead > 6.0 or absf(lat) > c.half_w + 1.0:
			continue
		var out := side if lat >= 0.0 else -side
		p.pos += out * (c.half_w + 1.4 - absf(lat))
		body.global_position = p.pos
		p.fear = maxf(p.fear, 0.4)


func _beside_clear(c: RCar) -> bool:
	## A faixa de origem está livre ao lado e logo à frente (pode voltar do contorno).
	var p := c.v.global_position
	var f := c.v.global_transform.basis.z
	var r := Vector3(-f.z, 0, f.x)
	var back := -c.shift          # para onde fica a faixa (metros para a direita)
	for i in _ob_pos.size():
		if i == c.oi or _ob_kind[i] > K_PLAYER_CAR:
			continue
		var rel := _ob_pos[i] - p
		if absf(rel.x) > 30.0 or absf(rel.z) > 30.0:
			continue
		var along := rel.dot(f)
		if along < -(c.v.length * 0.5 + _ob_hl[i] + 1.5) or along > 10.0:
			continue
		if absf(rel.dot(r) - back) < c.half_w + _ob_hw[i] + 0.4:
			return false
	return true


# ------------------------------------------------------------------ cruzamento

func _eta(o: RCar, _node: int) -> float:
	return maxf(o.nj_dist, 0.0) / maxf(o.spd, 2.0)


func _held_by(o: RCar, c: RCar) -> bool:
	## o está parado colado atrás de c: não chega ao cruzamento enquanto c não sair da frente,
	## então esperar por ele trava os dois (rua lateral que desemboca colada no outro cruzamento)
	return o.lead_id == c.id and o.spd < 1.0 and o.gap < 6.0


func _may_enter(c: RCar, j: LaneNet.Junction, dist_line: float) -> bool:
	var d_in := net.dir(c.nj_in, c.nj)
	var ang := net.turn_angle(c.nj_in, c.nj, c.nj_out)
	var gap_t := float(c.prof.get("brecha", 4.0))
	var coming: Array = _toward.get(j.node, [])
	var inside: Array = _inside.get(j.node, [])
	var patient := c.wait < 22.0
	# 1) quem manda no cruzamento
	if j.ctrl == "semaforo":
		var st := net.light(j, c.nj_in, time)
		if st == LaneNet.RED:
			# de madrugada, parte dos motoristas para, olha e passa; viatura e ambulância em
			# chamado diminuem, olham e passam a qualquer hora
			if c.duty != "":
				if c.spd > 3.0:
					return false
			elif not (_dawn and c.run_red and c.wait > 1.5):
				return false
			for o: RCar in coming:
				if o.nj_in != c.nj_in and _eta(o, j.node) < gap_t + 2.0 and not _held_by(o, c):
					return false
			if not inside.is_empty():
				return false
		elif st == LaneNet.YELLOW:
			var can_stop := dist_line > c.spd * c.spd / (2.0 * 3.2) + 1.5
			if can_stop and not c.run_yellow:
				return false
	elif j.ctrl == "preferencial":
		var my := int(j.rank.get(c.nj_in, 0))
		if my < j.top:
			if j.stop_sign and c.stopped_j != j.node:
				if c.spd < 0.4 and dist_line < c.v.length * 0.5 + 3.5:
					c.stopped_j = j.node
				else:
					return false
			if patient:
				for o: RCar in coming:
					if o.nj_in == c.nj_in or int(j.rank.get(o.nj_in, 0)) <= my or _held_by(o, c):
						continue
					if _eta(o, j.node) < gap_t or o.wait > 0.0 and o.spd > 0.3:
						return false
	else:
		# ruas iguais: preferência de quem vem pela direita
		if c.wait < 3.0 + float(c.id % 4):
			var right := LaneNet.right_of(d_in)
			for o: RCar in coming:
				if o.nj_in == c.nj_in or _held_by(o, c):
					continue
				var from := _graph.pos[o.nj_in] - _graph.pos[j.node]
				if from.normalized().dot(right) > 0.4 and _eta(o, j.node) < 3.0:
					return false
	# 2) conversão à esquerda: espera brecha de quem vem de frente
	if ang > 0.6 and patient:
		for o: RCar in coming:
			if o.nj_in == c.nj_in or net.dir(o.nj_in, o.nj).dot(d_in) > -0.6:
				continue
			if net.turn_angle(o.nj_in, o.nj, o.nj_out) > 0.6:
				continue
			if j.ctrl == "semaforo" and net.light(j, o.nj_in, time) == LaneNet.RED:
				continue
			if _held_by(o, c):
				continue
			if _eta(o, j.node) < gap_t:
				return false
	# 3) quem já está dentro
	for o: RCar in inside:
		if o == c or o.a == c.nj_in:
			continue
		if _conflict(j, c.nj_in, c.nj_out, o.a, o.j_out):
			return false
	# 4) não fecha o cruzamento: só entra se couber do outro lado
	var ex: Array = _on_edge.get((c.nj << 20) | c.nj_out, [])
	var r_out := minf(j.radius, net.length(c.nj, c.nj_out) * 0.45)
	for o: RCar in ex:
		if o.spd < 1.5 and o.s < r_out + c.v.length + o.v.length * 0.5 + 2.0:
			return false
	return true


func _conflict(j: LaneNet.Junction, in1: int, out1: int, in2: int, out2: int) -> bool:
	if out1 == out2:
		return true
	var p := _graph.pos[j.node]
	var r := j.radius
	var a1 := _arm_pt(p, j.node, in1, r, true)
	var b1 := _arm_pt(p, j.node, out1, r, false)
	var a2 := _arm_pt(p, j.node, in2, r, true)
	var b2 := _arm_pt(p, j.node, out2, r, false)
	return Geometry2D.segment_intersects_segment(a1, b1, a2, b2) != null


func _arm_pt(p: Vector3, node: int, arm: int, r: float, entering: bool) -> Vector2:
	## Ponto na boca do cruzamento, do lado direito de quem entra (ou de quem sai) por esse braço.
	var d := net.dir(node, arm)
	var travel := -d if entering else d
	var q := p + d * r + LaneNet.right_of(travel) * 1.7
	return Vector2(q.x, q.z)


func _leave_junction(c: RCar) -> void:
	if c.in_j >= 0:
		var arr: Array = _inside.get(c.in_j, [])
		arr.erase(c)
		if arr.is_empty():
			_inside.erase(c.in_j)
		c.in_j = -1


# ------------------------------------------------------------------ andar e posicionar

func _advance(c: RCar, dist: float) -> void:
	var guard := 0
	while dist > 0.0 and guard < 6:
		guard += 1
		if c.tu >= 0.0:
			c.tu += dist
			dist = 0.0
			if c.tu >= c.tlen:
				dist = c.tu - c.tlen
				_end_turn(c)
			continue
		var L := net.length(c.a, c.b)
		var edge_end := L - minf(net.radius(c.b), L * 0.45)
		if c.s + dist < edge_end:
			c.s += dist
			return
		dist -= maxf(edge_end - c.s, 0.0)
		c.s = edge_end
		_start_turn(c)


func _start_turn(c: RCar) -> void:
	if c.nxt < 0:
		_pick_next(c)
	var a := c.a
	var b := c.b
	var n := c.nxt
	var L := net.length(a, b)
	var r_in := minf(net.radius(b), L * 0.45)
	var Ln := net.length(b, n)
	c.r_out = minf(net.radius(b), Ln * 0.45)
	var ang := net.turn_angle(a, b, n)
	var nl := net.lanes(b, n)
	if ang > 0.6:
		c.lane_out = nl - 1
	elif ang < -0.6:
		c.lane_out = 0
	else:
		c.lane_out = mini(c.lane, nl - 1)
	var j: LaneNet.Junction = net.junctions.get(b)
	var keep := c.shift if j == null and n != a else 0.0     # curva de rua: o desvio continua
	c.t0 = net.point(a, b, L - r_in, c.lat + c.shift)
	c.t2 = net.point(b, n, c.r_out, net.lane_off(b, n, c.lane_out) + keep)
	c.turn_shift = keep
	var d1 := net.dir(a, b)
	var d2 := net.dir(b, n)
	if n == a:
		# retorno: faz a volta na ponta da rua
		c.t1 = (c.t0 + c.t2) * 0.5 + d1 * (r_in + _graph.hw_of(a, b) * 1.2)
	else:
		var den := d1.x * d2.z - d1.z * d2.x
		if absf(den) < 0.12:
			c.t1 = (c.t0 + c.t2) * 0.5
		else:
			var w := c.t2 - c.t0
			var t := (w.x * d2.z - w.z * d2.x) / den
			c.t1 = c.t0 + d1 * clampf(t, 0.0, r_in + c.r_out + 12.0)
	c.t1.y = (c.t0.y + c.t2.y) * 0.5
	# comprimento aproximado da curva
	var len := 0.0
	var prev := c.t0
	for i in range(1, 7):
		var q := _bez(c, float(i) / 6.0)
		len += prev.distance_to(q)
		prev = q
	c.tlen = maxf(len, 0.5)
	c.tu = 0.0
	c.turn_v = maxf(_curve_speed(a, b, n, r_in), 2.2)
	if j or n == a:
		c.shift = 0.0
		c.shift_target = 0.0
		c.bypass = false
		c.filtering = false
	if j:
		c.in_j = b
		c.j_out = n
		if not _inside.has(b):
			_inside[b] = []
		(_inside[b] as Array).append(c)
		if j.ctrl == "semaforo" and net.light(j, a, time) == LaneNet.RED and net.light(j, a, time - 1.5) == LaneNet.RED:
			stats["chamado" if c.duty != "" else ("madrugada" if _dawn and c.run_red else "vermelho")] += 1
			if OS.has_environment("CV_DEBUG_TRANSITO"):
				print("  [vermelho] #%d %s vel %.1f nj %d (este %d) nj_dist %.1f stop_gap %.1f perto %s rota %d/%d espera %.1f acc %.1f fase %.1f" % [c.id, c.prof_id, c.spd, c.nj, b, c.nj_dist, c.stop_gap, c.v.global_position.distance_to(region.focus) < FAR, c.ri, c.route.size(), c.wait, c.acc, fposmod(time + j.offset, net.cycle())])


func _end_turn(c: RCar) -> void:
	_leave_junction(c)
	c.a = c.b
	c.b = c.nxt
	c.s = c.r_out
	c.tu = -1.0
	c.lane = c.lane_out
	c.lat = net.lane_off(c.a, c.b, c.lane)
	c.stopped_j = -1
	_edge_speed(c)
	_pick_next(c)


func _bez(c: RCar, t: float) -> Vector3:
	var u := 1.0 - t
	return c.t0 * (u * u) + c.t1 * (2.0 * u * t) + c.t2 * (t * t)


func _place(c: RCar, delta: float, near: bool) -> void:
	var at: Vector3
	var d: Vector3
	if c.tu >= 0.0:
		var t := clampf(c.tu / c.tlen, 0.0, 1.0)
		at = _bez(c, t)
		d = (c.t1 - c.t0) * (1.0 - t) + (c.t2 - c.t1) * t
		if not net.junctions.has(c.b) and c.nxt != c.a:
			# curva de rua (sem cruzamento): o desvio pedido (contorno, sirene) vale aqui também
			c.shift = move_toward(c.shift, c.shift_target, 1.6 * delta)
			var dn := Vector3(d.x, 0.0, d.z)
			if dn.length_squared() > 1e-6 and absf(c.shift - c.turn_shift) > 0.001:
				at += LaneNet.right_of(dn.normalized()) * (c.shift - c.turn_shift)
	else:
		# desliza até o centro da faixa e até o desvio pedido
		var want := net.lane_off(c.a, c.b, c.lane)
		c.lat = move_toward(c.lat, want, 1.3 * delta)
		c.shift = move_toward(c.shift, c.shift_target, 1.6 * delta)
		at = net.point(c.a, c.b, c.s, c.lat + c.shift)
		d = net.dir(c.a, c.b)
		# enquanto muda de lado o carro aponta um pouco para onde vai
		var side := (want - c.lat) + (c.shift_target - c.shift)
		if absf(side) > 0.05 and c.spd > 0.5:
			d = (d + LaneNet.right_of(d) * clampf(side, -1.0, 1.0) * minf(1.4 / maxf(c.spd, 1.4), 0.5)).normalized()
	d.y = 0.0
	if d.length_squared() < 1e-6:
		d = c.v.global_transform.basis.z
	d = d.normalized()
	var y := region._ground(Vector3(at.x, at.y + 1.0, at.z), near)
	var yaw := atan2(d.x, d.z)
	var cur := c.v.rotation.y
	c.v.global_position = Vector3(at.x, y, at.z)
	c.v.rotation.y = lerp_angle(cur, yaw, clampf(delta * 9.0, 0.0, 1.0))
	c.v.steer = clampf(angle_difference(cur, yaw) * 4.0, -0.5, 0.5)
