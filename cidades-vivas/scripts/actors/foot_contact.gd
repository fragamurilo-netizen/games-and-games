class_name FootContact
extends RefCounted
## Como quem anda a pé encosta nas coisas (GDD cap. 1.6 e 20):
##   · encostar, raspar ou andar contra um objeto solto não mexe nele; o corpo para, como
##     numa parede;
##   · empurrar é de propósito: andando reto contra a face do objeto por um instante, ele
##     desliza devagar, mais lento quanto mais pesado, sem tombar (e as vagas de sentar e
##     usar vão junto); acima de 120 kg não sai do lugar;
##   · correndo, trombar em coisa alta e leve (luminária, planta) derruba;
##   · parado perto de um apoio, o corpo usa o lugar: debruça no parapeito, guarda-corpo ou
##     balcão; encosta as costas na parede; olha para baixo na beirada de um desnível.

const PUSH_DELAY := 0.35          # segundos andando contra o objeto antes de ele ceder
const PUSH_MAX_KG := 120.0
const LEAN_DELAY := 1.2           # parado por este tempo procura onde se apoiar
const MASK_WORLD := 1

var pushing := false
var _push_t := 0.0
var _prop: PhysProp
var _touched := false
var _idle_t := 0.0
var lean: Dictionary = {}         # {"pose", "yaw", "h", "off"} ou vazio


## Um contato do corpo (que tentava andar com velocidade `hv`) com um objeto solto.
func touch_prop(p: PhysProp, normal: Vector3, at: Vector3, hv: Vector3, dt: float) -> void:
	var spd := hv.length()
	if spd < 0.3:
		return
	var dir := hv / spd
	var n := Vector3(normal.x, 0.0, normal.z)
	n = n.normalized() if n.length() > 0.01 else -dir
	var into := dir.dot(-n)
	# trombada correndo em coisa alta e leve: tomba (é o único caso em que só encostar mexe)
	if spd > 3.5 and p.kind == "leve" and p.size.y > maxf(p.size.x, p.size.z) * 1.8 and into > 0.5:
		p.knock(dir * p.mass * 1.4, Vector3(at.x, p.global_position.y + p.size.y * 0.8, at.z))
		return
	if into < 0.7 or p.mass > PUSH_MAX_KG:
		return   # raspão, ou pesado demais: o corpo só para
	if p != _prop:
		_prop = p
		_push_t = 0.0
	_touched = true
	_push_t += dt
	if _push_t < PUSH_DELAY:
		return
	var v := push_speed(p) * minf(spd / 1.5, 1.0)
	p.push(-n * v)
	pushing = true


## Velocidade com que uma pessoa adulta consegue arrastar o objeto.
static func push_speed(p: PhysProp) -> float:
	var v := 1.25 * sqrt(15.0 / maxf(p.mass, 1.0))
	if p.kind == "medio":
		v *= 0.75
	return clampf(v, 0.12, 1.25)


## Fim do quadro: sem contato, o empurrão acaba.
func end_frame() -> void:
	if not _touched:
		_push_t = 0.0
		_prop = null
		pushing = false
	_touched = false


## Parado: depois de um tempo procura um apoio em volta. Devolve a pose a usar ("" = nenhuma).
func idle(body: CharacterBody3D, still: bool, dt: float) -> String:
	if not still:
		_idle_t = 0.0
		if not lean.is_empty():
			lean.clear()
		return ""
	var previous := _idle_t
	_idle_t += dt
	if _idle_t < LEAN_DELAY:
		return ""
	if previous < LEAN_DELAY:
		lean = find_lean(body)
	return String(lean.get("pose", ""))


## Procura em 8 direções: parapeito ou balcão na altura do peito (debruçar), desnível
## logo à frente (beirada) e parede alta encostada (encostar). Prefere o lado para onde a
## pessoa já está olhando.
static func find_lean(body: CharacterBody3D) -> Dictionary:
	var space := body.get_world_3d().direct_space_state
	var pos := body.global_position
	var face := body.global_transform.basis.z
	var best := {}
	var best_score := -INF
	for k in 8:
		var a := k * TAU / 8.0
		var d := Vector3(sin(a), 0.0, cos(a))
		var facing := d.dot(face)
		var low := _ray(space, body, pos + Vector3(0, 0.95, 0), d, 0.8)
		var high := _ray(space, body, pos + Vector3(0, 1.6, 0), d, 0.9)
		if low and not high:
			var hp: Vector3 = low["position"]
			var top := _ray(space, body, hp + d * 0.12 + Vector3(0, 0.6, 0), Vector3.DOWN, 0.9)
			if top:
				var h := (top["position"] as Vector3).y - pos.y
				if h > 0.8 and h < 1.35:
					var dist := Vector2(hp.x - pos.x, hp.z - pos.z).length()
					var sc := 3.0 + facing
					if sc > best_score:
						var n: Vector3 = low["normal"]
						best_score = sc
						best = {"pose": "debrucado", "yaw": atan2(-n.x, -n.z), "h": h, "off": clampf(dist - 0.36, -0.1, 0.35)}
			continue
		# beirada: o chão some logo à frente (cais, mureta baixa, laje)
		if not low:
			var ahead := pos + d * 0.6 + Vector3(0, 0.4, 0)
			var g := _ray(space, body, ahead, Vector3.DOWN, 3.0)
			var drop := 99.0 if not g else pos.y - (g["position"] as Vector3).y
			if drop > 0.9:
				var sc2 := 2.0 + facing
				if sc2 > best_score:
					best_score = sc2
					best = {"pose": "beirada", "yaw": atan2(d.x, d.z), "h": 0.0, "off": 0.0}
				continue
		# parede alta encostada: vira de costas para ela
		if low and high:
			var dist2 := Vector2((low["position"] as Vector3).x - pos.x, (low["position"] as Vector3).z - pos.z).length()
			if dist2 < 0.62:
				var sc3 := 1.0 - facing
				if sc3 > best_score:
					var n2: Vector3 = low["normal"]
					best_score = sc3
					best = {"pose": "encostado", "yaw": atan2(n2.x, n2.z), "h": 0.0, "off": -clampf(dist2 - 0.16, 0.0, 0.4)}
	return best


static func _ray(space: PhysicsDirectSpaceState3D, body: CollisionObject3D, from: Vector3, dir: Vector3, length: float) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * length, MASK_WORLD)
	q.exclude = [body.get_rid()]
	return space.intersect_ray(q)
