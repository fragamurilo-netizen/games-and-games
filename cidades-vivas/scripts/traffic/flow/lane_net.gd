class_name LaneNet
extends RefCounted
## Leitura de trânsito por cima do StreetGraph (as vias geradas do estado): quantas faixas cada
## trecho tem por sentido e onde fica o centro de cada uma, quais nós são cruzamento de verdade,
## o raio de cada cruzamento (onde fica a linha de retenção) e quem manda nele: semáforo (fases
## por eixo, com onda verde ao longo da avenida), preferencial (a via menor para e espera
## brecha) ou livre (ruas iguais: preferência de quem vem pela direita). Mão brasileira.

const GREEN := 0
const YELLOW := 1
const RED := 2

class Junction:
	var node := -1
	var ctrl := "livre"              # "semaforo", "preferencial" ou "livre"
	var radius := 5.0
	var arms: PackedInt32Array       # vizinhos (de onde se chega e para onde se sai)
	var rank: Dictionary = {}        # vizinho -> hierarquia da via
	var axis: Dictionary = {}        # vizinho -> 0 (eixo principal) ou 1
	var top := 0                     # maior hierarquia que chega aqui
	var offset := 0.0                # defasagem do ciclo (onda verde)
	var stop_sign := false           # a via menor tem PARE (cruza avenida ou rodovia)

var graph: StreetGraph
var cfg: Dictionary = {}
var junctions: Dictionary = {}       # nó -> Junction (só nós com 3 ou mais ligações de carro)
var signals: Array = []              # Junction com semáforo
var g_main := 24.0
var g_side := 15.0
var t_yellow := 3.0
var t_allred := 2.0
var _lane_min := 2.6
var _park_cls: Dictionary = {}       # classe da via -> true se pode ter estacionamento de um lado


func build(g: StreetGraph, c: Dictionary) -> void:
	graph = g
	junctions.clear()
	signals.clear()
	cfg = c
	var sg: Dictionary = c.get("semaforo", {})
	g_main = float(sg.get("verde_principal", 24.0))
	g_side = float(sg.get("verde_secundaria", 15.0))
	t_yellow = float(sg.get("amarelo", 3.0))
	t_allred = float(sg.get("vermelho_geral", 2.0))
	_lane_min = float(c.get("faixa_min", 2.6))
	_park_cls.clear()
	for k in (c.get("estacionados", {}) as Dictionary).get("lotacao", {}):
		_park_cls[int(k)] = true
	var cand: Array = []
	for n: int in g.car_nodes:
		var nb := g.car_neighbors(n)
		if nb.size() < 3:
			continue
		var j := Junction.new()
		j.node = n
		j.arms = PackedInt32Array(Array(nb))
		var hw_max := 0.0
		var ranks: Array = []
		for m: int in nb:
			var r := rank_of(n, m)
			j.rank[m] = r
			ranks.append(r)
			j.top = maxi(j.top, r)
			hw_max = maxf(hw_max, g.hw_of(n, m))
		j.radius = clampf(hw_max + 1.6, 4.0, 13.0)
		ranks.sort()
		var equal: bool = ranks[0] == ranks[-1]
		j.ctrl = "livre" if equal else "preferencial"
		j.stop_sign = j.top >= 3 and int(ranks[0]) < j.top
		_axes(j)
		junctions[n] = j
		# Prioriza encontro de avenidas e cruzamentos completos. Uma rua
		# chegando em T também merece sinal quando cruza uma avenida larga.
		var av := 0
		var urban := 0
		for m: int in nb:
			var cls := g.cls_of(n, m)
			av += int(cls == WorldData.AVENIDA)
			urban += int(cls == WorldData.AVENIDA or cls == WorldData.RUA)
		if av >= 2 and urban >= 3 and _two_phases(j):
			cand.append([av * 10 + nb.size(), n])
	# A numeração muda ao carregar outro grupo de células. A posição
	# desempata de modo estável para evitar a alternância entre esquinas.
	cand.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0] or (a[0] == b[0] and g.pos[a[1]] < g.pos[b[1]]))
	var min_d := float(sg.get("distancia_min", 70.0))
	var wave := float(sg.get("onda_verde", 13.0))
	for e: Array in cand:
		var p := g.pos[int(e[1])]
		var ok := true
		for o: Junction in signals:
			if g.pos[o.node].distance_to(p) < min_d:
				ok = false
				break
		if not ok:
			continue
		var j: Junction = junctions[int(e[1])]
		j.ctrl = "semaforo"
		j.offset = fposmod((p.x + p.z) / maxf(wave, 1.0), cycle())
		signals.append(j)


## Duas fases só são seguras se as entradas simultâneas forem opostas.
## Bifurcações oblíquas mantêm a regra de preferência do cruzamento.
func _two_phases(j: Junction) -> bool:
	var first := {}
	for m: int in j.arms:
		var axis: int = j.axis[m]
		var d := dir(j.node, m)
		if first.has(axis):
			if d.dot(first[axis]) > -0.70:
				return false
			first[axis] = Vector3.ZERO  # uma terceira entrada exigiria outra fase
		else:
			first[axis] = d
	return first.size() == 2


func _axes(j: Junction) -> void:
	## Eixo 0 = a via de maior hierarquia (e quem segue na mesma direção); eixo 1 = o resto.
	var best := -1
	for m: int in j.arms:
		if best < 0 or int(j.rank[m]) > int(j.rank[best]):
			best = m
		elif j.rank[m] == j.rank[best]:
			var width := graph.hw_of(j.node, m)
			var previous := graph.hw_of(j.node, best)
			if width > previous or (width == previous and absf(dir(j.node, m).x) > absf(dir(j.node, best).x)):
				best = m
	var d0 := dir(j.node, best)
	for m: int in j.arms:
		j.axis[m] = 0 if absf(dir(j.node, m).dot(d0)) > 0.72 else 1


func cycle() -> float:
	return g_main + g_side + 2.0 * (t_yellow + t_allred)


## Luz para quem chega ao cruzamento `j` vindo do vizinho `from`, no tempo `t` (segundos).
func light(j: Junction, from: int, t: float) -> int:
	var ph := fposmod(t + j.offset, cycle())
	var ax := int(j.axis.get(from, 1))
	var a_end := g_main
	var b_start := g_main + t_yellow + t_allred
	var b_end := b_start + g_side
	if ax == 0:
		if ph < a_end:
			return GREEN
		return YELLOW if ph < a_end + t_yellow else RED
	if ph < b_start:
		return RED
	if ph < b_end:
		return GREEN
	return YELLOW if ph < b_end + t_yellow else RED


## Para atravessar uma pista, é necessário o verde da via paralela ao pedestre.
## O amarelo e os dois segundos de limpeza não iniciam outra travessia.
func pedestrian_green(j: Junction, arm: int, t: float, margin: float) -> bool:
	if j.ctrl != "semaforo":
		return true
	for m: int in j.arms:
		if j.axis[m] != j.axis[arm]:
			return light(j, m, t) == GREEN and light(j, m, t + margin) == GREEN
	return false


func cls_cfg(cls: int) -> Dictionary:
	return (cfg.get("classes", {}) as Dictionary).get(str(cls), {})


func rank_of(a: int, b: int) -> int:
	return int(cls_cfg(graph.cls_of(a, b)).get("hierarquia", 1))


func speed_of(a: int, b: int) -> float:
	var cls := graph.cls_of(a, b)
	return float(cls_cfg(cls).get("vel", StreetGraph.SPEED.get(cls, 11.0)))


func lanes(a: int, b: int) -> int:
	var cc := cls_cfg(graph.cls_of(a, b))
	var want := int(cc.get("faixas", 1))
	if want <= 1:
		return 1
	var hw := graph.hw_of(a, b)
	var usable := hw * (0.96 - float(cc.get("canteiro", 0.0)))
	return clampi(int(floor(usable / _lane_min)), 1, want)


func lane_w(a: int, b: int) -> float:
	var cc := cls_cfg(graph.cls_of(a, b))
	var hw := graph.hw_of(a, b)
	return hw * (0.96 - float(cc.get("canteiro", 0.0))) / float(lanes(a, b))


## Distância do eixo da via até o centro da faixa `lane` (0 = a da direita), para a direita.
func lane_off(a: int, b: int, lane: int) -> float:
	var n := lanes(a, b)
	if n == 1:
		if parks(a, b):
			if both_sides(a, b):
				# rua larga: faixa de 3 m de cada lado do eixo, vaga entre a faixa e o meio-fio
				return float(cfg.get("estacionados", {}).get("faixa_m", 3.0)) * 0.5
			# rua com carro parado do lado direito desta mão: a faixa anda para perto do eixo
			return graph.hw_of(a, b) * float(cfg.get("estacionados", {}).get("faixa_com_vaga", 0.22))
		return graph.lane_offset(a, b)
	var w := lane_w(a, b)
	return graph.hw_of(a, b) * 0.96 - w * (float(clampi(lane, 0, n - 1)) + 0.5)


## Esta mão (a->b) tem vagas no meio-fio da direita? Ruas de mão dupla estreitas têm
## estacionamento de um lado só, o mesmo ao longo da rua toda (escolhido pela direção dela), e
## a mão do lado das vagas anda mais perto do eixo.
func parks(a: int, b: int) -> bool:
	if not _park_cls.has(graph.cls_of(a, b)) or lanes(a, b) > 1:
		return false
	if both_sides(a, b):
		return true
	var d := dir(a, b)
	return d.x + d.z * 0.37 > 0.0


## Rua larga o bastante para vaga dos dois lados (as duas mãos têm vaga no meio-fio da direita).
func both_sides(a: int, b: int) -> bool:
	return graph.hw_of(a, b) >= float(cfg.get("estacionados", {}).get("dois_lados_meia_largura", 5.0))


## Distância do eixo ao centro do carro estacionado nesta mão (0 se não tem vaga).
func curb_off(a: int, b: int, half_w: float) -> float:
	if not parks(a, b):
		return 0.0
	return graph.hw_of(a, b) * 0.98 - half_w - 0.08


func length(a: int, b: int) -> float:
	var p := graph.pos[a]
	var q := graph.pos[b]
	return Vector2(q.x - p.x, q.z - p.z).length()


func dir(a: int, b: int) -> Vector3:
	var d := graph.pos[b] - graph.pos[a]
	d.y = 0.0
	return d.normalized() if d.length_squared() > 1e-6 else Vector3.FORWARD


static func right_of(d: Vector3) -> Vector3:
	return Vector3(-d.z, 0.0, d.x)


## Ponto no trecho a->b, a `s` metros de a, deslocado `lat` metros para a direita do eixo.
func point(a: int, b: int, s: float, lat: float) -> Vector3:
	var p := graph.pos[a]
	var q := graph.pos[b]
	var L := maxf(length(a, b), 0.01)
	var at := p.lerp(q, clampf(s / L, 0.0, 1.0))
	return at + right_of(dir(a, b)) * lat


func is_junction(n: int) -> bool:
	return junctions.has(n)


## Quanto antes do nó a curva começa (linha de retenção nos cruzamentos; curva suave nos demais).
func radius(n: int) -> float:
	var j: Junction = junctions.get(n)
	return j.radius if j else 2.5


## Ângulo da conversão a->b->c em radianos: positivo = esquerda, negativo = direita.
func turn_angle(a: int, b: int, c: int) -> float:
	var d1 := dir(a, b)
	var d2 := dir(b, c)
	return atan2(d1.z * d2.x - d1.x * d2.z, d1.dot(d2))


## Localiza o braço que o pedestre vai cortar. Nem todo caminho perto
## de um semáforo exige espera: quem dobra pela calçada continua livre.
func crossing_arm(at: Vector3, target: Vector3) -> Vector2i:
	var step := target - at
	step.y = 0.0
	var meters := step.length()
	if meters < 2.0:
		return Vector2i(-1, -1)
	var fwd := step / meters
	var best := Vector2i(-1, -1)
	var nearest := INF
	for node in graph.nodes_near(at, 21.0):
		var j: Junction = junctions.get(node)
		if not j or absf(graph.pos[node].y - at.y) > 2.5:
			continue
		var rel := at - graph.pos[node]
		for arm in j.arms:
			var d := dir(node, arm)
			var normal := right_of(d)
			var alignment := fwd.dot(normal)
			if absf(alignment) < 0.70:
				continue
			var dist := -rel.dot(normal) / alignment
			if dist < graph.hw_of(node, arm) - 0.3 or dist > meters or dist >= nearest:
				continue
			var along := (rel + fwd * dist).dot(d)
			if along > 0.1 and along < minf(j.radius + 3.5, length(node, arm)):
				nearest = dist
				best = Vector2i(node, arm)
	return best
