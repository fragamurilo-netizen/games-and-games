extends RefCounted
## Estado da luta sem arma. O jogador e os moradores usam as mesmas janelas e a mesma defesa.
## A prática é permanente por estilo. O fôlego e o equilíbrio mudam durante a troca de golpes.

static var catalog: Dictionary = {}
var style := "rua"
var practice: Dictionary = {}
var stamina := 1.0
var condition := 0.35
var strength := 0.35
var weight := 74.0
var guard := ""
var block_time := 0.0
var counter := 0.0
var stagger := 0.0
var combo := 0
var follow := 0.0
var active := 0.0
var move := ""
var elapsed := 0.0
var length := 0.0
var struck := false
var finished := false
var focus := 1.0
var _queued := ""
var _rest := 0.0
var _motion := Vector3.ZERO
var _last_point := Vector3.INF
var _status := ""
var _status_time := 0.0
var _series := 0
var _exertion := 0.0


func _init() -> void:
	if catalog.is_empty():
		catalog = DB._read("lutas.json", {})


func set_profile(p: Person) -> void:
	var styles: Array = catalog.estilos.keys()
	var pro: bool = p.is_adult() and catalog.perfis.has(p.job)
	style = catalog.perfis[p.job] if pro else (styles[1 + absi(p.id) % 5] if p.id % 4 == 0 else "rua")
	weight = Anatomy.kg(p.looks)
	strength = clampf(float(p.looks.get("musculo", 0.35)), 0.0, 1.0)
	condition = clampf(strength * 0.63 + (0.3 if pro else 0.1), 0.05, 1.0)
	train(400.0 + (p.id % 11) * 30.0 if pro else (p.id % 8) * 20.0)


func style_name() -> String:
	return catalog.estilos[style].nome


func level() -> int:
	return 1 + mini(9, floori(sqrt(float(practice.get(style, 0.0)) / 15.0)))


func train(minutes: float) -> void:
	practice[style] = clampf(float(practice.get(style, 0.0)) + maxf(minutes, 0.0), 0.0, 1215.0)


func snapshot() -> Dictionary:
	return {"estilo": style, "pratica": practice.duplicate(), "folego": stamina}


func restore(data: Dictionary) -> void:
	cancel()
	var id := str(data.get("estilo", "rua"))
	style = id if catalog.estilos.has(id) else "rua"
	stamina = clampf(float(data.get("folego", 1.0)), 0.0, 1.0)
	practice.clear()
	var learned: Dictionary = data.get("pratica", {})
	for key: String in learned:
		if catalog.estilos.has(key):
			practice[key] = clampf(float(learned[key]), 0.0, 1215.0)


func next_style() -> bool:
	if move != "" or stagger > 0.0:
		return false
	var styles: Array = catalog.estilos.keys()
	style = styles[(styles.find(style) + 1) % styles.size()]
	_series = 0
	combo = 0
	counter = 0.0
	_status = ""
	active = 4.5
	return true


func info() -> Dictionary:
	if active <= 0.0:
		return {}
	var label := _status if _status_time > 0.0 else ""
	if move != "" and label == "":
		label = catalog.golpes[move].nome
	return {"estilo":style_name(), "golpe":label, "folego":stamina, "nivel":level(),
		"defesa":"Guarda " + guard if guard != "" else "", "combo":combo}


func _notice(message: String, duration := 0.52) -> void:
	active = 3.6
	_status = message
	_status_time = duration


func cancel() -> void:
	_motion = Vector3.ZERO
	_rest = 0.0
	guard = ""
	active = 0.0
	stagger = 0.0
	counter = 0.0
	follow = 0.0
	_series = 0
	combo = 0
	move = ""
	_status_time = 0.0
	_queued = ""
	_exertion = 0.0


func request(heavy: bool) -> bool:
	if stagger > 0.0:
		return false
	if move != "":
		# Aceita o comando no fim da recuperação sem saltar a parte final do golpe.
		if length - elapsed <= 0.15:
			_queued = "forte" if heavy else "normal"
		return false
	var spec: Dictionary = catalog.estilos[style]
	var id: String = spec.forte if heavy else spec.serie[_series % spec.serie.size()]
	var attack: Dictionary = catalog.golpes[id]
	var cost := float(attack.custo) * 0.01 * (1.09 - 0.18 * condition - 0.012 * level())
	if stamina < cost:
		_notice("Recupere o fôlego")
		return false
	focus = (1.0 if counter <= 0.0 else 1.25) * (0.8 + 0.2 * stamina)
	counter = 0.0
	guard = ""
	_status_time = 0.0
	move = id
	struck = false
	finished = false
	active = 3.6
	elapsed = 0.0
	length = float(attack.tempo) * float(spec.ritmo) * (1.03 - level() * 0.009 + 0.17 * (1.0 - stamina))
	stamina -= cost
	_exertion += cost * 1.8
	_rest = length + 0.22
	_last_point = Vector3.INF
	_series = 0 if heavy else _series + 1
	follow = length + 0.67
	return true


func spent() -> float:
	var kcal := _exertion
	_exertion = 0.0
	return kcal


func tick(dt: float, stance: String) -> void:
	active = maxf(0.0, active - dt)
	stagger = maxf(0.0, stagger - dt)
	counter = maxf(0.0, counter - dt)
	follow = maxf(0.0, follow - dt)
	_rest = maxf(0.0, _rest - dt)
	_status_time = maxf(0.0, _status_time - dt)
	if follow <= 0.0:
		_series = 0
		combo = 0
	if move != "":
		var before := elapsed
		elapsed += dt
		# Mesmo num quadro muito longo, passar uma vez pela pose de extensão.
		if before < 0.46 * length and elapsed > 0.56 * length:
			elapsed = 0.46 * length
		if elapsed >= length:
			move = ""
			if not struck:
				combo = 0
			if _queued != "":
				request(_queued == "forte")
				_queued = ""
	if move != "" or stagger > 0.0:
		stance = ""
	block_time = block_time + dt if stance == guard and guard != "" else 0.0
	guard = stance
	if guard != "":
		active = 2.0
	if _rest <= 0.0:
		stamina = minf(1.0, stamina + dt * (0.15 + condition * 0.13) * (0.44 if guard != "" else 1.0))


func pose(anim: HumanAnimator) -> void:
	if not anim:
		return
	anim.fight_style = style if active > 0.0 and stagger <= 0.0 else ""
	anim.fight_move = move
	anim.fight_guard = guard
	anim.fight_phase = elapsed / length if move != "" else 0.0


func interrupt(duration: float) -> void:
	active = maxf(2.0, active)
	stagger = duration
	guard = ""
	move = ""
	_queued = ""
	combo = 0
	_series = 0
	counter = 0.0


## O impulso desloca pela mesma colisão do personagem. A puxada só fecha
## o espaço disponível entre as duas cápsulas, sem trocar os lados.
func displace(technique: String, offset: Vector3, mass: float) -> void:
	offset.y = 0.0
	if technique == "empurrao":
		_motion = offset.normalized() * clampf(0.44 * mass / weight, 0.2, 0.65)
	elif technique == "puxada":
		_motion = -offset.normalized() * clampf(offset.length() - 0.61, 0.0, 0.42)


func take_step(dt: float) -> Vector3:
	var step := _motion.limit_length(2.1 * dt)
	_motion -= step
	return step


func defend(attack: Dictionary, frontal: bool) -> float:
	if not frontal or guard == "" or move != "" or stagger > 0.0:
		return 1.0
	var spec: Dictionary = catalog.estilos[style]
	var grapple := bool(attack.get("agarra", false))
	var covered: bool = attack.zona == guard or attack.zona == "media"
	if not covered:
		return 1.0
	var cost := float(attack.custo) * (0.009 if grapple else 0.005)
	if stamina < cost:
		interrupt(0.46)
		_notice("Guarda aberta")
		return 1.0
	stamina -= cost
	_rest = 0.31
	if block_time < float(spec.esquiva) + level() * 0.004:
		counter = 0.57
		_notice("Contra-ataque")
		return 0.0
	_notice("Bloqueio")
	return clampf(1.0 - float(spec.queda if grapple else spec.guarda) - level() * 0.009, 0.05, 0.9)


## Ponta do membro em coordenadas do mundo. Para cotovelo e joelho vale a junta.
func tip(anim: HumanAnimator) -> Vector3:
	var bone := Wounds.Bn.NAMES.find(catalog.golpes[move].membro)
	var segment := Wounds._seg_points(anim.sk, bone, anim.H)
	return segment[0] if bone in [Wounds.Bn.ANTEBRACO_D, Wounds.Bn.CANELA_D] else segment[1]


## Varre o trajeto entre duas poses contra as cápsulas dos ossos. Nem a projeção
## na tela nem a proximidade dos centros dos personagens garantem acerto.
func contact(source: Node3D, target: Node3D, start: Vector3, end: Vector3) -> Dictionary:
	var offset := target.global_position - source.global_position
	if absf(offset.y) > 0.67 or offset.length_squared() > 3.24 or offset.dot(source.global_basis.z) <= 0.0:
		return {}
	var anim: HumanAnimator = target.get("anim")
	if not anim or not is_instance_valid(anim.sk):
		return {}
	var radius := 0.115 if not catalog.golpes[move].get("agarra", false) else 0.155
	var nearest := INF
	var hit := {}
	var wounds: Wounds = target.get_meta("dano") if target.has_meta("dano") else null
	var skip := []
	if wounds:
		for part: int in wounds.severed:
			skip.append_array(Wounds.subtree(part))
	for bone: int in Wounds.SEGS:
		if bone in skip:
			continue
		var pts := Wounds._seg_points(anim.sk, bone, anim.H)
		var pair := Geometry3D.get_closest_points_between_segments(start, end, pts[0], pts[1])
		var distance := pair[0].distance_to(pair[1]) - float(Wounds.SEGS[bone][1]) * anim.H
		if distance < radius and distance < nearest:
			nearest = distance
			hit = {"regiao":Wounds.region_of(bone, 0.5, true), "ponto":pair[1]}
	if hit.is_empty():
		return {}
	var from := source.global_position + Vector3.UP * clampf(float(hit.ponto.y) - source.global_position.y, 0.35, 1.5)
	var ray := PhysicsRayQueryParameters3D.create(from, hit.ponto, 1 | 4 | 8 | 32 | PhysProp.LAYER_PROP)
	if not source.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
		return {}
	return hit


func sweep(source: Node3D, candidates: Array) -> Dictionary:
	if move == "" or struck:
		return {}
	var animator: HumanAnimator = source.get("anim")
	if animator.action != "" or animator.fight_move != move:
		return {}
	var end := tip(animator)
	var start := _last_point if _last_point.is_finite() else end
	_last_point = end
	var phase := elapsed / length
	if phase < 0.33 or phase > 0.59:
		return {}
	var best := {}
	var nearest := INF
	for target: Node3D in candidates:
		if not is_instance_valid(target):
			continue
		var distance := target.global_position.distance_squared_to(source.global_position)
		if distance >= nearest:
			continue
		var hit := contact(source, target, start, end)
		if not hit.is_empty():
			best = hit
			best.alvo = target
			nearest = distance
	if not best.is_empty():
		struck = true
		finished = true
	return best


func resolve(opponent, region: String, frontal: bool) -> Dictionary:
	var attack: Dictionary = catalog.golpes[move]
	var factor: float = opponent.defend(attack, frontal) if opponent else 1.0
	if factor == 0.0:
		interrupt(0.31)
		_notice("Aparado")
		return {"dano":0.0, "queda":false, "defendido":true}
	var mass: float = opponent.weight if opponent else 78.0
	var balance := clampf((weight - mass) / 100.0, -0.45, 0.45)
	var power := (0.75 + strength * 0.41 + level() * 0.017 + balance * 0.14) * focus
	var zone := 1.13 if region in ["cabeca", "pescoco"] else 1.0
	if region in ["mao", "braco", "antebraco", "pe", "perna", "coxa"]:
		zone = 0.84
	var damage := float(attack.dano) * power * zone * factor
	var control := float(catalog.estilos[style].queda) + level() * 0.035 + balance + combo * 0.12
	var resistance := 0.33
	if opponent:
		resistance += float(catalog.estilos[opponent.style].queda) * 0.27 + opponent.stamina * 0.13
	var fall := bool(attack.get("derruba", false)) and factor > 0.6 and control > resistance
	if factor > 0.6:
		combo += 1
		train(0.5)
		if opponent:
			opponent.interrupt(0.38 if attack.get("agarra", false) else 0.18)
			if attack.zona == "baixa":
				opponent.stamina = maxf(0.0, opponent.stamina - 0.14)
	_notice(str(attack.nome) + (" · Queda" if fall and move != "queda" else ""))
	return {"dano":damage, "queda":fall, "defendido":factor <= 0.6}


func will_reply(p: Person) -> bool:
	if not p.is_adult() or p.health < 22.0 or p.age > 72 or p.fear > 0.87:
		return false
	return catalog.perfis.has(p.job) or "corajoso" in p.traits or "malandro" in p.traits \
		or (p.id % 5 == 1 and p.fear < 0.45 and strength >= 0.28)


func reaction(region: String) -> String:
	match region:
		"cabeca", "pescoco": return "reacao_cabeca"
		"pe", "perna", "coxa": return "reacao_perna"
		"mao", "braco", "antebraco": return "reacao_braco"
		"abdomen", "pelve": return "reacao_barriga"
		_: return "reacao_peito"
