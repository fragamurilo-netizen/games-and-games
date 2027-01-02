extends RefCounted
## Boxe profissional. A partida usa só o seu sorteio e uma cópia das características
## relevantes. O jogo pode simular a liga sem produzir imagens e refazer uma luta
## com a mesma semente e os dois planos usados em cada round.

const CALLS := {"sair":"Jab e saída", "cortar":"Feche as saídas", "pare":"Quebre o ritmo", "baixo":"Mude para o corpo", "agora":"Hora de acelerar"}
## Ordens que só um momento decisivo dá (4.23, `BoxingMoments`): a arrancada dura meio minuto, bate
## mais forte e deixa a guarda aberta.
const MOMENTS := {"acabar":"Ir para acabar", "trocar":"Trocar no meio", "aposta":"Tudo no nocaute"}
const Ring := preload("res://scripts/systems/boxing_ring.gd")
const Bout := preload("res://scripts/systems/boxing_bout.gd")
const Cutman := preload("res://scripts/systems/cutman.gd")
const Wounds := preload("res://scripts/systems/fight_wounds.gd")
const LEADS := ["livre", "duplo", "isca", "tronco"]
const EXITS := ["livre", "pivo", "cerco", "amarrar"]
const TRIGGERS := ["livre", "salvar", "ferir", "roubar"]
const FORCES := ["livre", "toque", "peso"]
const PLANS := ["equilibrado", "pressao", "distancia", "contra", "corpo", "clinch"]
const GUARDS := ["movel", "alta", "fechada"]
const PACES := ["regular", "medido", "forte"]
const CARE := ["folego", "gelo", "corte"]


static func call_name(key: String) -> String:
	return String(CALLS.get(key, MOMENTS.get(key, "")))


## O arquivo continua guardando um par de strings por round. Planos sem
## ajustes permanecem válidos, inclusive os gravados antes do novo canto.
static func call_info(order: String) -> Dictionary:
	var suffix := order.split("@")
	if suffix.size() != 2:
		return {}
	var parts := suffix[1].split(".")
	if parts.size() != 2 or call_name(parts[1]) == "" or not parts[0].is_valid_int():
		return {}
	var at := int(parts[0])
	if at < 1 or at >= 180 or str(at) != parts[0]:
		return {}
	return {"at":at,"key":parts[1],"label":call_name(parts[1])}


static func valid_plan(value: Variant, modern: bool) -> bool:
	if not value is String:
		return false
	if value in PLANS:
		return true
	if not modern or value.length() > 86:
		return false
	if "@" in value:
		if call_info(value).is_empty():
			return false
		value = String(value).get_slice("@",0)
		if value in PLANS:
			return true
	var f := String(value).split("|")
	if not f.size() in [4,8] or not (f[0] in PLANS and f[1] in GUARDS and f[2] in PACES and f[3] in CARE):
		return false
	return f.size() == 4 or (f[4] in LEADS and f[5] in EXITS and f[6] in TRIGGERS and f[7] in FORCES)


static func instructions(value: String) -> Array:
	if not valid_plan(value, true):
		return ["equilibrado", "movel", "regular", "folego"]
	value = value.get_slice("@",0)
	if value in PLANS:
		return [value, "movel", "regular", "folego"]
	return Array(value.split("|")).slice(0, 4)


static func orders(value: String) -> Array:
	var fields := Array(value.get_slice("@",0).split("|"))
	if fields.size() == 8 and valid_plan(value, true):
		return fields
	return instructions(value) + ["livre", "livre", "livre", "livre"]


static func command(plan: String, guard: String, pace: String, care: String, lead := "livre",
		exit_move := "livre", trigger := "livre", force := "livre") -> String:
	var parts := [plan, guard, pace, care]
	if lead != "livre" or exit_move != "livre" or trigger != "livre" or force != "livre":
		parts.append_array([lead, exit_move, trigger, force])
	var key := "|".join(parts)
	return key if valid_plan(key, true) else "equilibrado"


# Iniciativa, volume extra na combinação, preferência pelo tronco, pressão nas cordas.
const TACTIC := {
	"equilibrado":Vector4.ZERO, "pressao":Vector4(0.024,0.116,0.017,0.61),
	"distancia":Vector4(0.011,-0.022,-0.054,-0.43), "contra":Vector4(-0.078,-0.06,-0.02,-0.32),
	"corpo":Vector4(0.008,0.02,0.315,0.22), "clinch":Vector4(-0.041,-0.13,0.085,0.06),
}
# Cada combinação respeita a mão livre, o passo de entrada e a distância.
# A zona e a potência de cada técnica são as mesmas da biblioteca do palco.
const OUTSIDE := [
	["jab", "direto", "gancho", "direto"],
	["jab_passo", "jab", "direto_corpo", "gancho"],
	["jab_angulo", "direto_cruzado", "gancho_pivo"],
	["jab_vertical", "direto_alto", "gancho_figado"],
	["jab_finta", "jab", "overhand", "gancho"],
	["jab_corpo_passo", "direto_passo", "gancho_longo"],
	["jab", "jab_ascendente", "direto", "cruzado_saida"],
]
const POCKET := [
	["gancho", "uppercut_curto", "gancho_pivo"],
	["direto", "gancho_retorno", "direto_cruzado", "gancho"],
	["jab", "uppercut", "gancho_figado", "direto_alto"],
	["jab", "direto_corpo", "gancho", "overhand_curto"],
	["gancho_costela", "uppercut", "gancho"],
	["uppercut_frente", "direto", "gancho_pivo"],
	["jab_ascendente", "direto", "cruzado_saida"],
]
const RIBS := [
	["jab_plexo", "direto", "gancho_figado", "uppercut"],
	["direto_corpo", "gancho", "uppercut_costela", "cruzado_saida"],
	["gancho_pa", "direto_alto", "gancho_interno"],
	["jab", "direto_plexo", "gancho_figado"],
	["jab_peito", "direto_corpo", "uppercut_frente"],
	["gancho_figado", "uppercut_corpo", "gancho_pivo"],
]
const RETURN := [
	["direto_desvio", "gancho_pivo", "direto"],
	["gancho_retorno", "direto", "gancho_costela"],
	["direto_esquiva", "uppercut_frente"],
	["uppercut_intercepta", "gancho", "direto_recuo"],
	["jab_encontro", "direto_corpo", "cruzado_saida"],
	["gancho_pivo", "direto_recuo"],
]
# Peso de volume, potência e controle. Os três jurados pontuam independentemente.
const JUDGES := [Vector3(0.42, 0.47, 0.11), Vector3(0.59, 0.33, 0.08), Vector3(0.32, 0.53, 0.15)]

## O que sobra do sangue depois do minuto sentado e o que a equipe tira do sangue e do inchaço quando cuida deles.
const REST_DRY := 0.24
const TEAM_DRY := 0.19
const TEAM_ICE := 0.72
## Com as feridas ponto por ponto: a equipe sempre encosta no rosto, e no que o canto mandou cuidar ela faz o serviço inteiro.
const TEAM_HAND := 0.45
const TEAM_TOUCH := 0.35
## O quanto a torcida da casa pesa em cada round na conta de um jurado. Só decide round parelho.
const HOME := 0.40
## Luva de 8 onças chega mais dura e corta mais que a de 10; a de 12, menos.
const PAD_FORCE := 0.35
const PAD_CUT := 0.80

class Boxer:
	var style: String
	var reach: float
	var southpaw: bool
	var attack: float
	var defense: float
	var power: float
	var footwork: float
	var speed: float
	var cardio: float
	var recovery: float
	var chin: float
	var craft: float
	var clinch: float
	var stamina := 1.0
	var effort := 0.0
	var shock := 0.0
	var head := 0.0
	var body := 0.0
	var cut := 0.0
	var bleed := 0.0
	var swell := 0.0
	var load := 0.0
	var guard_low := 0.21
	# As reprises de boxe reconstroem a luta por semente. O juiz e o
	# médico continuam lendo os índices globais de 3.6. Esta camada
	# resolve os efeitos locais para o palco sem alterar o sorteio.
	var marked := [0.0, 0.0, 0.0, 0.0]
	var sites := [0.0, 0.0, 0.0, 0.0]
	var flows := [0.0, 0.0, 0.0, 0.0]
	var source := 0
	var active := 0.0
	var winded := 0.0
	var tactic := Vector4.ZERO
	var plan := "equilibrado"
	var guard := "movel"
	var pace := "regular"
	var warning := false
	var chain := 0
	var stats := {}
	var total := {}
	## As feridas ponto por ponto, desde o primeiro round jogado na mão. Nulo na luta só simulada, que segue com os índices.
	var wounds: Wounds = null
	## Quem ele é, para a pele dele ser sempre a mesma.
	var who := 0
	var miles := 0.0
	var _job := ""

	func _init(f: Fighter) -> void:
		who = f.id
		miles = f.wear / 12.0
		style = String(f.look.get("bx_style", "equilibrado"))
		if not style in TACTIC:
			style = "equilibrado"
		reach = f.reach_cm
		southpaw = f.southpaw
		attack = 0.6 * f.a("maos") + 0.25 * f.a("velocidade") + 0.15 * f.a("qi")
		defense = 0.5 * f.a("defesa") + 0.31 * f.a("movimentacao") + 0.19 * f.a("qi")
		power = (f.a("potencia") * 0.8 + f.a("forca") * 0.2 - 65.0) / 50.0
		footwork = f.a("movimentacao") * 0.72 + f.a("qi") * 0.28
		speed = f.a("velocidade")
		cardio = (f.a("cardio") - 65.0) / 50.0
		recovery = (f.a("coracao") - 65.0) / 50.0
		chin = (f.a("queixo") - 65.0) / 50.0
		craft = f.a("qi") * 0.01
		clinch = f.a("clinch") * 0.006 + f.a("forca") * 0.004
		total = new_stats()

	func new_stats() -> Dictionary:
		return {"thrown":0, "landed":0, "body":0, "kd":0, "jabs":0, "jab_landed":0,
			"counters":0, "clean":0, "blocked":0, "body_thrown":0, "clinches":0,
			"pressure":0, "power":0.0}

	func damage() -> float:
		return clampf(head + body * 0.38 + cut * 0.15, 0.0, 1.0)

	func start(plan_id: String, n: int, duration: float) -> void:
		stats = new_stats()
		chain = 0
		plan = plan_id if plan_id in TACTIC else "equilibrado"
		var home: Vector4 = TACTIC[style]
		tactic = home.lerp(TACTIC[plan], 0.29 if plan == "equilibrado" else 0.52 + 0.31 * craft)
		if n > 1:
			# Um minuto de intervalo para recuperar o fôlego e reduzir o sangramento.
			stamina = minf(1.0, stamina + maxf(0.03, 0.102 * duration / 180.0 + cardio * 0.033 - body * 0.052))
			if wounds != null:
				_minute(wounds, _job)
				mirror()
			else:
				bleed *= REST_DRY
				active *= REST_DRY
				for site in 4:
					flows[site] *= REST_DRY
			winded = 0.0
			shock *= 0.19
			effort *= 0.12
			load *= 0.45

	func advance(dt: float) -> void:
		effort = maxf(0.0, effort - dt * (0.026 + 0.008 * cardio))
		shock = maxf(0.0, shock - dt * (0.032 + 0.009 * recovery))
		load = maxf(0.0, load - dt * 0.021)
		if bleed > 0.0:
			bleed = FightDamage.clot(bleed, cut, 0, dt)

		if winded > 0.0:
			winded *= exp(-dt / 9.0)
		if active > 0.0:
			active = FightDamage.dry(sites, flows, dt)
			if active > 0.0:
				source = flows.find(flows.max())

	## O minuto no banco com as feridas: descanso, toalha, a mão de sempre da equipe e o serviço que o canto pediu.
	static func _minute(w: Wounds, job: String) -> void:
		w.rest(60.0)
		w.treat(TEAM_HAND, TEAM_TOUCH)
		match job:
			"gelo":
				for eye in 2:
					w.ice_eye(eye, 0.80)
			"corte":
				for n in Wounds.CUTS:
					w.press(n, 0.85)
				w.cotton(0.85)

	## Passa para os índices de sempre o que as feridas dizem. A simulação, o painel e o juiz continuam lendo dali.
	func mirror() -> void:
		var st := {"sites":sites, "flows":flows, "marks":marked, "peak":0.0, "source":source}
		wounds.fill(st)
		cut = st.cut
		active = st.bleed
		bleed = st.bleed
		swell = float(st.swell) + float(st.edema)
		source = st.source

	## O round simulado depois de um jogado: o tempo passa nas feridas e elas assumem os golpes que a conta somou.
	func catch_up(seconds: float, side: int) -> void:
		if wounds == null or seconds <= 0.0:
			return
		var left := seconds
		while left > 0.0:
			wounds.step(minf(5.0, left), 0.5)
			left -= 5.0
		wounds.adopt({"sites":sites, "flows":flows, "marks":marked, "swell":swell}, side)

	func corner(fields: Array, n: int, duration: float) -> void:
		_job = fields[3]
		start(fields[0], n, duration)
		_job = ""
		guard = fields[1]
		pace = fields[2]
		stats["deductions"] = 0
		stats["warnings"] = 0
		if n == 1:
			total["deductions"] = 0
			total["warnings"] = 0
		else:
			# A equipe trabalha um problema por intervalo. O corte continua
			# aberto e a contusão permanece mesmo quando o fluxo diminui.
			match fields[3]:
				"folego":
					stamina = minf(1.0, stamina + 0.042 * (1.0 - 0.46 * body))
					effort *= 0.52
				"gelo" when wounds == null:
					swell *= TEAM_ICE
				"corte" when wounds == null:
					bleed *= TEAM_DRY
					active *= TEAM_DRY
					for site in 4:
						flows[site] *= TEAM_DRY
		if pace == "forte":
			tactic += Vector4(0.041, 0.125, 0, 0.16)
		elif pace == "medido":
			tactic += Vector4(-0.024, -0.146, 0, -0.09)

	## O minuto trabalhado com a mão (`cutman.gd`). Entra por cima do cuidado da equipe, então um intervalo bem feito vale
	## mais que a ordem automática e nunca menos.
	func tend(care: Array) -> void:
		stamina = minf(1.0, stamina + Cutman.wind(care) * (1.0 - 0.46 * body))
		if wounds != null:
			wounds.tend(care)
			mirror()
			return
		swell = Cutman.eased(swell, marked, care)
		var before := 0.0
		var after := 0.0
		for site in 4:
			before += flows[site]
			flows[site] *= Cutman.open(site, care)
			after += flows[site]
			sites[site] *= Cutman.edge(site, care)
		# Sem lesão localizada, o sangue segue a mão que mais segurou.
		var dry := after / before if before > 0.0 else 1.0
		bleed *= dry
		active *= dry

	## O rosto que ele leva de volta para o meio do ringue, sem mexer nele: o médico olha depois do descanso e do cuidado.
	## `job` é o da equipe, `work` o da mão (vazio se ninguém encostou).
	func mended(job: String, work: Array) -> Dictionary:
		if wounds != null:
			var w: Wounds = wounds.twin()
			_minute(w, job)
			if not work.is_empty():
				w.tend(work)
			var st := {"sites":[0.0, 0.0, 0.0, 0.0], "flows":[0.0, 0.0, 0.0, 0.0], "marks":[0.0, 0.0, 0.0, 0.0], "peak":0.0, "source":0}
			w.fill(st)
			return {"sites":st.sites, "flows":st.flows, "swell":float(st.swell) + float(st.edema), "marked":st.marks, "head":head, "wounds":w}
		var dry := REST_DRY * (TEAM_DRY if job == "corte" else 1.0)
		var puffed := swell * (TEAM_ICE if job == "gelo" else 1.0)
		var face := {"sites":sites.duplicate(), "flows":[], "swell":puffed, "marked":marked, "head":head}
		for site in 4:
			face.flows.append(flows[site] * dry)
		if not work.is_empty():
			face.swell = Cutman.eased(puffed, marked, work)
			for site in 4:
				face.flows[site] *= Cutman.open(site, work)
				face.sites[site] *= Cutman.edge(site, work)
		return face

	func face_hit(site: int, impulse: float, quality: float, new_cut: float) -> void:
		# Mais contatos com luvas acolchoadas. A marca cresce aos poucos
		# sem saturar o rosto numa luta de doze rounds.
		marked[site] = FightDamage.bruise(marked[site], site, impulse * 0.35, quality)
		if new_cut > 0.0 or sites[site] > 0.0:
			active = FightDamage.reopen(sites, flows, site, impulse * 0.64, new_cut)
			source = flows.find(flows.max())

	func favors(id: String) -> bool:
		return plan == id or (plan == "equilibrado" and style == id)


var round_no := 0
var rounds := 0
var limit := 180.0
var result := {}
var cards := []
var _rng := RandomNumberGenerator.new()
var _pair: Array[Boxer] = []
var _record := true
var _beats := []
var _time := 0.0
var _space := 0.0
var _lane := 0.0
var _pivot := 1.0
var _angle := 0.0
var _dist := 1
var _mover := 0
var _move := "circular"
var _mass := 1.0
var _stop := {}
## A folha do último round fechado.
var _sheet := {}
var modern := false
var pro := false
var _ring := Ring.new()
var _trend := 0
var seed_value := 0
## Um registro por round jogado no controle ou tratado com a mão no canto (`BoxingBout`). Vazio quando o round é simulado.
var played: Array = []
## Os lances dos rounds jogados nesta sessão, para a reprise mostrar o que aconteceu. Não vão para o arquivo.
var reels := {}
## Onças da luva (0 é a de sempre, 10), de que lado é a casa (1 o atleta 0, -1 o 1) e quanto a simulação arrisca queda e parada.
var gloves := 0.0
var home := 0
var risk := 1.0
var _pad := 1.0
var _edge := 1.0
## Até onde o round anda. Só é menor que `limit` quando a toalha caiu no meio dele.
var _bell := 180.0
var _origin := []
var _orders := []


## Opções que a carreira pode mandar, além das de sempre (`played`, `record`, `corner`, `pro`): `gloves` (8, 10 ou 12), `home`
## (1, 0 ou -1) e `risk` (1.0 é o circuito). Sem elas a luta é exatamente a mesma.
func setup(fa: Fighter, fb: Fighter, n_rounds: int, seed_at: int, opts: Dictionary = {}) -> void:
	seed_value = seed_at
	_origin = [fa, fb, n_rounds, seed_at, opts]
	_orders = []
	gloves = clampf(float(opts.get("gloves", 0.0)), 0.0, 16.0)
	_pad = pow(10.0 / gloves, PAD_FORCE) if gloves > 0.0 else 1.0
	_edge = pow(10.0 / gloves, PAD_CUT) if gloves > 0.0 else 1.0
	home = signi(int(opts.get("home", 0)))
	risk = clampf(float(opts.get("risk", 1.0)), 0.0, 4.0)
	played = opts.get("played", [])
	reels = {}
	_rng.seed = seed_value
	_pair = [Boxer.new(fa), Boxer.new(fb)]
	rounds = clampi(n_rounds, 1, 12)
	round_no = 0
	limit = 120.0 if fa.is_female() else 180.0
	_mass = clampf(1.0 + 0.0043 * (0.5 * (fa.natural_kg + fb.natural_kg) - 73.0), 0.9, 1.15)
	cards = [[0, 0], [0, 0], [0, 0]]
	_record = bool(opts.get("record", true))
	modern = bool(opts.get("corner", false))
	pro = modern and bool(opts.get("pro", false))
	_ring = Ring.new()
	if pro:
		_ring.setup(seed_value, _pair)
	_trend = 0
	result = {}
	_stop = {}


## Lutas do circuito sem o jogador não guardam planos. Depois de o
## jogador pular o restante do duelo, os rounds faltantes seguem o mesmo
## padrão usado por run_all. Cada lado mantém o próprio estilo.
func replay(plans: Array) -> Array:
	var logbook := []
	_record = true
	while result.is_empty():
		var pair: Variant = plans[round_no] if round_no < plans.size() else null
		if pair is Array and pair.size() == 2:
			logbook.append(run_round(String(pair[0]), String(pair[1])))
		else:
			logbook.append(run_round())
	return logbook


func run_all() -> Dictionary:
	_record = false
	while result.is_empty():
		run_round()
	return result


## Leitura do canto sem acesso às papeletas nem às ordens do rival.
func read_corner(side: int) -> Dictionary:
	var a := _pair[side]
	var d := _pair[1 - side]
	var choice := a.style
	var guard := "movel"
	var pace := "regular"
	var care := "folego"
	var reason := "estilo"
	var lead := _trend if side == 0 else -_trend
	var last := round_no + 1 == rounds
	if a.cut >= 0.15 and (a.bleed > 0.025 or a.cut > 0.54):
		care = "corte"
	elif a.swell > 0.39 and (a.swell > 0.86 or a.stamina > 0.45):
		care = "gelo"
	if round_no == 0:
		if d.reach > a.reach + 5.0:
			choice = "pressao" if a.style != "corpo" else "corpo"
			reason = "curto"
		elif a.reach > d.reach + 5.0 and a.style != "contra":
			choice = "distancia"
			reason = "longo"
	else:
		var own := a.stats
		var other := d.stats
		var body_rate := float(other.body) / maxf(1, other.landed)
		var accuracy := float(own.landed) / maxf(1, own.thrown)
		if body_rate > 0.33 and other.body >= 3:
			guard = "fechada"
		elif other.kd > 0 or a.swell > 0.47 or other.landed - other.body >= 10:
			guard = "alta"
		if last and lead < 0:
			choice = "pressao"
			pace = "forte"
			reason = "atras"
		elif other.kd > 0 or a.damage() > 0.73 or a.stamina < 0.29:
			choice = "clinch" if not a.warning and other.pressure >= 4 else "distancia"
			pace = "medido"
			reason = "recuperar"
		elif last and lead > 1:
			choice = "distancia"
			pace = "medido"
			reason = "frente"
		elif own.kd > 0 and a.stamina > 0.40:
			choice = "pressao"
			pace = "forte"
			reason = "queda"
		elif other.counters >= 3 and other.counters * 4 >= other.landed:
			choice = "distancia"
			pace = "medido"
			reason = "resposta"
		elif body_rate > 0.33 and other.body >= 3:
			choice = "contra"
			reason = "costelas"
		elif other.jab_landed >= 4 and other.jab_landed * 3 >= other.landed:
			choice = "pressao"
			reason = "jab"
		elif other.pressure > own.pressure + 4 or other.thrown > own.thrown * 1.35:
			choice = "contra"
			reason = "volume"
		elif accuracy < 0.22 and own.blocked >= 8:
			choice = "corpo" if own.body_thrown * 3 < own.thrown else "distancia"
			reason = "bloqueio"
		elif own.body >= 4 and own.body * 3 >= own.landed:
			choice = "corpo"
			reason = "abertura"
		elif lead < -1 and round_no * 2 >= rounds:
			choice = "pressao"
			pace = "forte"
			reason = "atras"
	return {"order":command(choice, guard, pace, care), "reason":reason, "trend":lead,
		"warning":a.warning, "swell":a.swell, "cut":a.cut, "bleed":a.bleed}


func judge_names() -> Array[String]:
	return _ring.judges if pro else ["Volume e potência", "Volume", "Potência"] as Array[String]


func referee_name() -> String:
	return _ring.referee if pro else "Regular"


func suggest(side: int) -> Dictionary:
	var reading := read_corner(side)
	if not pro:
		return {"order":reading.order, "note":""}
	var f := instructions(reading.order)
	var tip := _ring.read(side, _pair, round_no, rounds, int(reading.trend))
	return {"order":command(f[0],f[1],f[2],f[3],tip[0],tip[1],tip[2],tip[3]), "note":tip[4]}


func run_round(plan_a: String = "", plan_b: String = "") -> Dictionary:
	if not result.is_empty():
		return {}
	var pair := open_round(plan_a, plan_b)
	var rec := record(round_no)
	if rec.has("b"):
		return play_round(pair, rec, reels.get(round_no, []))
	_bell = clampf(float(rec.get("at", limit)), 0.0, limit)
	while _time < _bell and _stop.is_empty():
		_exchange()
	return close_round(pair)


## O registro do round `n` (de 1 em diante), vazio se ele foi só simulado.
func record(n: int) -> Dictionary:
	return played[n - 1] if n >= 1 and n <= played.size() and played[n - 1] is Dictionary else {}


## Guarda o que aconteceu no round `n`, ou o cuidado recebido antes dele, sem apagar o que já estava lá.
func write(n: int, rec: Dictionary) -> void:
	while played.size() < n:
		played.append({})
	var row: Dictionary = (played[n - 1] as Dictionary).duplicate()
	row.merge(rec, true)
	played[n - 1] = row


func boxer(i: int) -> Boxer:
	return _pair[i]


func strictness() -> int:
	return _ring.strict if pro else 1


## Descanso, cuidado do canto e ordens novas. Devolve o par de ordens que vale neste round.
func open_round(plan_a: String, plan_b: String) -> Array:
	if modern:
		# Decidem ao mesmo tempo. Nenhum canto conhece a ordem nova do outro.
		if not valid_plan(plan_a, true):
			plan_a = suggest(0).order if pro else read_corner(0).order
		if not valid_plan(plan_b, true):
			plan_b = suggest(1).order if pro else read_corner(1).order
	round_no += 1
	_time = 0.0
	_bell = limit
	_beats = []
	_space = 0.0
	_lane = 0.0
	_angle = 0.0
	_pivot = -1.0 if _rng.randf() < 0.5 else 1.0
	_dist = 0
	_mover = 0
	_move = "circular"
	var a := _pair[0]
	var b := _pair[1]
	if modern:
		a.corner(instructions(plan_a), round_no, limit)
		b.corner(instructions(plan_b), round_no, limit)
		if pro:
			_ring.start(_pair, orders(plan_a), orders(plan_b))
			_ring.voices = [call_info(plan_a),call_info(plan_b)]
	else:
		a.start(plan_a, round_no, limit)
		b.start(plan_b, round_no, limit)
	var care: Array = record(round_no).get("care", [])
	if not care.is_empty() and round_no > 1:
		a.tend(care)
	_event("round", -1, {"n":round_no})
	_orders.append([plan_a, plan_b])
	return [plan_a, plan_b]


## Um round jogado entra no lugar do simulado. O sorteio recomeça a partir do que aconteceu nele, e por isso a luta
## refeita do arquivo dá as mesmas papeletas e a mesma sequência.
func play_round(pair: Array, rec: Dictionary, reel: Array = []) -> Dictionary:
	_stop = Bout.restore(self, rec)
	_time = clampf(float(rec.t), 0.0, limit)
	_rng.seed = hash([seed_value, round_no, rec.t, rec.b, [int(rec.s[0].landed), int(rec.s[1].landed)]])
	_beats.append_array(reel)
	# Quem entregou o round no meio deixa o resto com o atleta, do ponto em que os dois estavam.
	var from := _time
	while _time < limit and _stop.is_empty():
		_exchange()
	return close_round(pair, from)


## `from` é até onde o round foi jogado na mão: daí em diante quem bateu foi a simulação.
func close_round(pair: Array, from := 0.0) -> Dictionary:
	var a := _pair[0]
	var b := _pair[1]
	for i in 2:
		_pair[i].catch_up(_time - from, i)
	var scores := [[0,0], [0,0], [0,0]]
	var towel := _bell < limit and _stop.is_empty()
	# Só rounds completos entram no placar.
	if _stop.is_empty() and not towel:
		_time = limit
		scores = _score()
		if modern:
			var balance := int(a.stats.landed - b.stats.landed) + int(a.stats.clean - b.stats.clean)
			_trend += signi(balance) if absi(balance) >= 3 else 0
			_trend += int(a.stats.kd - b.stats.kd) + int(b.stats.deductions - a.stats.deductions)
	for boxer in _pair:
		for field in boxer.stats:
			boxer.total[field] += boxer.stats[field]
	if towel:
		var out := record(round_no)
		_keep_out(int(out.get("out", 0)), String(out.get("why", "toalha")))
	elif round_no == rounds or not _stop.is_empty():
		if _stop.is_empty():
			_stop = _verdict()
		_conclude()
	else:
		if _record:
			_event("fim_round", -1, {"n":round_no, "rs":[_summary(a.stats), _summary(b.stats)]})
		var rec := record(round_no)
		if rec.has("out"):
			_keep_out(int(rec.out), String(rec.get("why", "corte")))
	_sheet = {"beats":_beats, "round":round_no, "time":_time, "limit":limit,
		"stats":[a.stats, b.stats], "cards":scores, "damage":[a.damage(), b.damage()],
		"stamina":[a.stamina, b.stamina], "plans":pair if modern else [a.plan, b.plan],
		"end":not result.is_empty()}
	return _sheet


## Como a luta acabou, na papeleta e no último lance.
func _conclude() -> void:
	var a := _pair[0]
	var b := _pair[1]
	result = {"winner":_stop.winner, "method":_stop.method, "round":round_no,
		"time":_time, "cards":cards.duplicate(true), "stats":[a.total.duplicate(), b.total.duplicate()],
		"damage":[a.damage(), b.damage()], "stamina":[a.stamina, b.stamina],
		"medical":_stop.get("medical",false), "count":_stop.get("count",0)}
	if _stop.get("towel", false):
		result["towel"] = true
	var ending := _stop.duplicate()
	ending["m"] = _stop.method
	ending["follow"] = 0
	ending["walk"] = _stop.method == "KO"
	_event("fim", int(_stop.winner), ending)


## O boxeador `side` não volta para o round seguinte. O round que passou já está nos cartões e a luta acaba nele. `why` é o que o
## médico viu (corte, olho ou cabeca, só depois de round jogado) ou "toalha", o canto dele desistindo, que não é parada médica.
## Com `at`, a toalha cai no segundo `at` do round que está passando na tela, que não entra na papeleta. Devolve a folha do round
## com os lances do fim. Fica gravado em `played`, como o resto.
func halt(side: int, why: String, at := -1.0) -> Dictionary:
	if round_no < 1 or not side in [0, 1] or why != "toalha" and not record(round_no).has("b"):
		return {}
	if at >= 0.0:
		return _throw_in(side, at)
	if not result.is_empty():
		return {}
	write(round_no, {"out":side, "why":why})
	_keep_out(side, why)
	_sheet.end = true
	return _sheet


## A folha do round já tinha o round inteiro. A luta volta ao começo, com as mesmas ordens e o mesmo sorteio, e para em `at`.
func _throw_in(side: int, at: float) -> Dictionary:
	var n := round_no
	if at >= limit or record(n).has("b"):
		return {}
	write(n, {"out":side, "why":"toalha", "at":snappedf(at, 0.01)})
	var orders := _orders.duplicate(true)
	var opts: Dictionary = (_origin[4] as Dictionary).duplicate()
	opts["played"] = played
	var seen := reels
	setup(_origin[0], _origin[1], _origin[2], _origin[3], opts)
	reels = seen
	var last := {}
	for pair: Array in orders:
		last = run_round(pair[0], pair[1])
		if not result.is_empty():
			break
	return last


func _keep_out(side: int, why: String) -> void:
	var towel := why == "toalha"
	_stop = {"winner":1 - side, "method":"TKO", "medical":not towel, "ko":"em_pe"}
	if towel:
		_stop["towel"] = true
	else:
		_event("medico", side, {"stop":true, "eye":why == "olho", "kind":why})
	_conclude()


## O que cada um leva para casa (`Wounds.report`): cortes com lado, tamanho e pontos, nariz, mão, olhos, pancada na cabeça e
## semanas sem contato. Sai da luta que aconteceu, jogada, assistida ou simulada, sem sortear nada.
func health() -> Array:
	var out := []
	for i in 2:
		var b := _pair[i]
		var w := b.wounds
		if w == null:
			w = Wounds.new("boxe", hash([seed_value, i, "saude"]), gloves)
			w.skin_of(b.who, b.miles)
			# Sem a folha de lances a simulação só guarda o total: o corte vai para o supercílio e o roxo para o olho.
			var marks := b.marked.duplicate()
			var sites := b.sites.duplicate()
			if sites.max() <= 0.0 and b.cut > 0.0:
				sites[0] = b.cut
			if marks.max() <= 0.0:
				marks[1] = clampf(b.swell * 0.8, 0.0, 1.0)
			w.adopt({"sites":sites, "flows":b.flows, "marks":marks, "swell":b.swell}, i)
		out.append(w.report(b.head, int(_pair[1 - i].total.get("kd", 0)), _hand(i)))
	return out


## Mão quebrada no osso duro da testa: rara, e mais de quem acertou muita pancada forte. 1 direita, -1 esquerda, 0 nenhuma.
func _hand(i: int) -> int:
	var hard := int(_pair[i].total.landed) - int(_pair[i].total.jab_landed) - int(_pair[i].total.body)
	var roll := absi(hash([seed_value, i, "mao"])) % 10000
	if roll >= 90 + 3 * maxi(0, hard):
		return 0
	# A de trás leva a maior parte do trabalho pesado.
	var rear := -1 if _pair[i].southpaw else 1
	return rear if roll % 3 != 0 else -rear


func _summary(stats: Dictionary) -> Dictionary:
	var summary := stats.duplicate()
	summary["sig_att"] = stats.thrown
	summary["sig_land"] = stats.landed
	summary["head"] = int(stats.landed) - int(stats.body)
	return summary


func _event(kind: String, side: int, data: Dictionary = {}) -> void:
	if not _record:
		return
	var a := _pair[0]
	var b := _pair[1]
	var ev := {"r":round_no, "t":_time, "type":kind, "side":side, "boxing":true,
		"pos":"clinch" if kind == "clinch" else "solto", "g":"", "top":-1,
		"dist":_dist, "space":_space, "cage":absf(_space) >= 0.79, "lane":_lane,
		"angle":_angle, "move":_move, "mover":_mover, "stamina":[a.stamina,b.stamina],
		"effort":[a.effort,b.effort], "residual":[a.shock,b.shock], "rock":[a.shock,b.shock],
		"load":[a.load,b.load], "head":[a.head * 2.5,b.head * 2.5], "body":[a.body,b.body],
		"marks":[FightDamage.pack_marks(a.marked),FightDamage.pack_marks(b.marked)],
		"winded":[a.winded,b.winded], "sting":[0.0,0.0],
		"sites":[a.sites.duplicate(),b.sites.duplicate()], "flows":[a.flows.duplicate(),b.flows.duplicate()],
		"source":[a.source,b.source], "bleed":[a.active,b.active],
		"swell":[a.swell,b.swell], "cut":[a.cut,b.cut],
		"damage":[a.damage(),b.damage()], "stats":[a.stats.duplicate(),b.stats.duplicate()]}
	if pro and not _ring.heard.is_empty():
		ev["calls"] = _ring.heard.duplicate()
		_ring.heard.clear()
	ev.merge(data)
	_beats.append(ev)


func _advance(seconds: float) -> bool:
	var dt := minf(seconds, _bell - _time)
	if pro:
		_ring.track(dt, _space, _pair)
	_time = minf(_bell, _time + dt)
	_pair[0].advance(dt)
	_pair[1].advance(dt)
	return _time < _bell


func _initiative(boxer: Boxer) -> float:
	return boxer.tactic.x + (boxer.speed + boxer.footwork) * 0.00135 + boxer.stamina * 0.078 - boxer.shock * 0.23 - boxer.effort * 0.103


func _exchange() -> void:
	var pace := 1.04 - 0.45 * (_pair[0].tactic.y + _pair[1].tactic.y)
	pace += 0.17 * (2.0 - _pair[0].stamina - _pair[1].stamina)
	if pro:
		pace *= _ring.tempo()
	if not _advance(_rng.randf_range(1.18, 4.68) * pace):
		return
	var chance := 0.5 + _initiative(_pair[0]) - _initiative(_pair[1])
	if pro:
		_ring.listen(_time)
		_ring.situation(_pair,limit - _time)
		chance += _ring.initiative(0) - _ring.initiative(1)
		chance = clampf(chance,0.10,0.90)
	var i := 0 if _rng.randf() < chance else 1
	var a := _pair[i]
	var d := _pair[1-i]
	var dir := 1.0 if i == 0 else -1.0
	var edge := (a.footwork - d.footwork) / 75.0 + 0.37 * (a.tactic.w - d.tactic.w)
	var trapped := _space * dir > 0.68
	if _rng.randf() < 0.16 or absf(_lane) > 0.73:
		_pivot *= -1.0
	_lane = clampf(_lane + _pivot * _rng.randf_range(0.091,0.26), -0.9, 0.9)
	var open := a.southpaw != d.southpaw
	if open:
		edge += 0.117 if (_pivot * dir > 0.0) == a.southpaw else -0.117
	var turn := 0.42
	if pro:
		edge += _ring.shift(i, _pair, trapped)
		turn += 0.17 * _ring.legs(d,1-i) if _ring.pivot(1-i) else 0.0
	var pivot_out := trapped and _rng.randf() < turn - 0.29 * edge
	_angle = lerpf(_angle, dir * clampf(edge + (0.09 if open else 0.0), -0.72, 0.72), 0.44)
	_space = clampf(_space + dir * (-0.51 if pivot_out else 0.11 + edge * 0.13), -1.0, 1.0)
	if pro:
		_ring.corner_work(_pair,i,pivot_out,_space * dir,edge)
	_mover = 1-i if pivot_out else i
	_move = "circular" if pivot_out else ("cortar" if edge > -0.1 else "recuar")
	if edge > 0.06 and not pivot_out:
		a.stats.pressure += 1
	var close := 0.33 + 0.19 * edge + (0.34 if trapped and not pivot_out else 0.0)
	if pro:
		close += (0.11 if _ring.cut_off(i) else 0.0) - (0.14 if _ring.pivot(1-i) else 0.0)
		close -= 0.11 if _ring.pivot(i) else 0.0
		close = clampf(close,0.06,0.89)
	_dist = 2 if _rng.randf() < close else (0 if _rng.randf() < 0.28 else 1)
	var tie := 0.049 + 0.28 * maxf(a.shock, d.shock)
	if a.favors("clinch") or d.favors("clinch"):
		tie += 0.25
	if pro and (_ring.smother(i) or _ring.smother(1-i)):
		tie += 0.29
	if _dist == 2 and _rng.randf() < tie and _time < limit - 3.5:
		var take := a.clinch + a.shock + float(a.favors("clinch"))
		var avoid := d.clinch + d.shock + float(d.favors("clinch"))
		if pro:
			take += 0.90 if _ring.smother(i) else 0.0
			avoid += 0.90 if _ring.smother(1-i) else 0.0
		_hold(i if take + _rng.randf_range(-0.29,0.29) > avoid else 1 - i)
		return
	var fooled := false
	var action := _rng.randf()
	var feint := _ring.feint_chance(i) if pro else 0.15
	if action < feint:
		var believable := 0.28 + 0.005 * (a.attack - d.defense)
		if pro:
			believable += _ring.feint_edge(i,a,d)
		fooled = _rng.randf() < believable
		if pro:
			_ring.feint(a,i,fooled)
		_event("finta", i, {"ok":fooled, "z":"body" if a.favors("corpo") else "head"})
		if not _advance(0.44):
			return
	elif action < feint + 0.10:
		_event("estudo", i)
		if not _advance(0.64):
			return
	var reply := _sequence(i, false, fooled)
	if not reply.is_empty() and _stop.is_empty() and _advance(_rng.randf_range(0.29, 0.61)):
		_sequence(1 - i, true, false, reply)
	if pro and _stop.is_empty() and _time < limit and _ring.pivot(i) and a.shock < 0.28:
		# A saída lateral exige espaço e tira a base por um instante.
		var freedom := 0.38 * _ring.legs(a,i) - (0.14 if _ring.cut_off(1-i) else 0.0)
		if _rng.randf() < freedom:
			a.stats.pivots += 1
			_ring.spend(a,0.0014)
			_mover = i
			_move = "circular"
			_space *= 0.70
			_lane = clampf(_lane + _pivot * 0.22,-0.90,0.90)
			_dist = maxi(0, _dist - 1)
			if _advance(0.32):
				_event("estudo",i,{"pivot":true})


func _hold(i: int) -> void:
	var a := _pair[i]
	a.stats.clinches += 1
	_event("clinch", i, {"control":i, "grip":"bracos", "tie":0.21})
	var hold_time := _rng.randf_range(1.41, 3.11)
	if pro:
		hold_time *= 0.73 + 0.26 * _ring.strict
	_advance(hold_time)
	_dist = 1
	_space *= 0.81
	var release := {"exit":"giro" if _rng.randf() < 0.39 else "quadro"}
	if modern:
		var action := _ring.referee_action(a,i) if pro else _referee(a)
		if action != "":
			release["sanction"] = action
			release["offender"] = i
	_event("solta", 1-i, release)


## Critério do árbitro do circuito. A advertência vale para a luta
## inteira. Só a reincidência na amarração gera desconto no cartão.
static func _referee(a: Boxer) -> String:
	if a.plan != "clinch" or int(a.stats.clinches) < 3 or a.stats.deductions > 0:
		return ""
	if not a.warning:
		a.warning = true
		a.stats.warnings += 1
		return "warning"
	if a.stats.warnings == 0 or a.stats.clinches >= 5:
		a.stats.deductions += 1
		return "point"
	return ""


func _sequence(i: int, counter: bool, fooled: bool, reply: String = "") -> String:
	var a := _pair[i]
	var d := _pair[1-i]
	var ribs := 0.11 + a.tactic.z * 1.62 + (0.05 if _dist == 2 else 0.0)
	var menu := RIBS if _rng.randf() < ribs else (RETURN if counter else POCKET if _dist == 2 else OUTSIDE)
	var seq: Array = menu[_rng.randi_range(0, menu.size()-1)]
	var volume := 0.62 + a.tactic.y - a.effort * 0.24 - a.shock * 0.31
	if pro:
		seq = _ring.sequence(i,_dist,counter,fooled,_rng.randf(),seq)
		volume += _ring.volume(i) if not counter else _ring.volume(i) * 0.4
	if modern:
		if d.stats.counters >= 3:
			volume -= 0.095 * a.craft
		if _time >= limit - 28.0 and a.stamina > 0.42 and a.stats.landed + 2 < d.stats.landed:
			volume += 0.11 * a.craft
		if a.guard == "alta":
			volume -= 0.035
	var answer := ""
	for j in seq.size():
		if j > 0:
			var link := volume - (j - 1) * 0.116 - (0.18 if counter else 0.0)
			if pro:
				if j == 1 and seq[0].begins_with("jab") and seq[1].begins_with("jab"):
					link += 0.30
				if answer in ["parry","slip","roll","back"]:
					link -= 0.11
			if _rng.randf() > link:
				break
			var interval := _rng.randf_range(0.25,0.4)
			if pro:
				interval *= _ring.rhythm(i,a)
			if not _advance(interval):
				break
			_dist = maxi(1, _dist)
		answer = _punch(i, seq[j], j, counter, fooled and j == 0, reply if j == 0 else "")
		if not _stop.is_empty() or answer == "count":
			return ""
		if not answer.is_empty() and not counter:
			var opening := 0.37 + 0.26 * float(d.favors("contra")) + (d.speed - a.speed) * 0.0029
			opening += 0.087 if answer in ["slip", "roll", "parry"] else -0.041
			if pro:
				opening += _ring.opening(i)
				# Entre dois jabs curtos sobra menos tempo para interceptar.
				if j == 0 and seq.size() > 1 and seq[1].begins_with("jab") and seq[0].begins_with("jab"):
					opening -= 0.13
			if _rng.randf() < opening - 0.27 * d.shock - 0.18 * d.effort:
				return answer
	return ""


func _defend(kind: String, body: bool, d: Boxer) -> String:
	var roll := _rng.randf()
	if body:
		return "cover" if roll < 0.76 else "back"
	if roll < 0.45 + 0.17 * d.shock:
		return "block"
	if roll > 0.83:
		return "lean" if d.favors("distancia") else "back"
	if kind.begins_with("gancho") or kind.begins_with("cruzado") or kind.begins_with("overhand"):
		return "roll" if roll < 0.72 else "duck"
	if kind.begins_with("uppercut"):
		return "lean"
	return "slip" if roll < 0.68 else "parry"


func _punch(i: int, kind: String, step: int, counter: bool, fooled: bool, reacted: String) -> String:
	var a := _pair[i]
	var d := _pair[1-i]
	var tech: Dictionary = FightEngine.STRIKES[kind]
	var jab := kind.begins_with("jab")
	var body: bool = tech.zone == "body"
	var power := float(tech.pow)
	var chance := (0.213 if jab else 0.309) + (a.attack - d.defense) * 0.00345
	chance += (a.stamina - d.stamina) * 0.092 - a.effort * 0.091 - a.shock * 0.13
	chance += d.shock * 0.102 + d.load * 0.068 + minf(0.05, d.swell * 0.055)
	chance += (0.115 if fooled else 0.0) + (0.028 if body else 0.0)
	chance += _angle * (0.051 if i == 0 else -0.051)
	if _dist < 2:
		chance += clampf((a.reach - d.reach) * 0.0023, -0.055, 0.055)
		if jab and a.favors("distancia"):
			chance += 0.049
	elif not jab:
		chance += 0.023
	# A guarda aprende a altura visada nas últimas trocas. Mudar
	# o alvo na sequência aproveita o ajuste que já começou.
	var read := d.guard_low - 0.21
	chance += read * d.craft * (-0.52 if body else 0.082)
	d.guard_low = lerpf(d.guard_low, float(body), 0.069)
	if d.favors("distancia") and _dist != 2:
		chance -= 0.046
	if counter and step == 0:
		chance += 0.038 if d.favors("pressao") else 0.0
		chance += 0.068 if a.favors("contra") else 0.035
	if step > 0:
		chance += (0.041 if a.chain > 0 else -0.02) - 0.015 * (step - 1)
	if modern:
		if d.guard == "alta":
			chance += 0.061 if body else -0.041
		elif d.guard == "fechada":
			chance += -0.096 if body else 0.033
		if d.pace == "forte" and counter:
			chance += 0.048
		if a.pace == "medido" and step == 0:
			chance += 0.025
		elif a.pace == "forte" and step > 0:
			chance -= 0.018
	if pro:
		chance += _ring.precision(i,a,d,kind,body,step,_dist,counter)
	chance = clampf(chance, 0.07, 0.72)
	# Fadiga duradoura e débito transitório de uma sequência são separados.
	var spend := (0.00113 + 0.00291 * power) * (1.0 - a.cardio * 0.26)
	if a.favors("pressao"):
		spend *= 1.09
	if modern:
		spend *= 1.16 if a.pace == "forte" else (0.82 if a.pace == "medido" else 1.0)
	if pro:
		var cost := _ring.expense(i)
		_ring.spend(a,spend * cost)
		a.effort = minf(1.0, a.effort + (0.037 + power * 0.044) * cost)
	else:
		a.stamina = maxf(0.065, a.stamina - spend)
		a.effort = minf(1.0, a.effort + 0.037 + power * 0.044)
	a.stats.thrown += 1
	a.stats.jabs += int(jab)
	a.stats.body_thrown += int(body)
	var roll := _rng.randf()
	var landed := roll < chance
	var defense := "" if landed else _defend(kind, body, d)
	var guard := defense in ["block", "parry", "cover"]
	var quality := clampf(1.13 - roll / chance, 0.0, 1.0) if landed else 0.0
	var impulse := power * (0.52 + 0.47 * quality) * (1.0 + 0.16 * a.power) * (0.75 + 0.25 * a.stamina)
	if pro:
		impulse *= _ring.strength(i,a,jab,_dist)
	if counter and step == 0:
		impulse *= 1.1
	impulse *= _pad
	if guard:
		d.load = minf(1.0, d.load + impulse * 0.25)
		a.stats.blocked += 1
	a.chain = a.chain + 1 if landed else 0
	var site := 0
	if landed:
		a.stats.landed += 1
		a.stats.body += int(body)
		a.stats.jab_landed += int(jab)
		a.stats.clean += int(quality > 0.74)
		a.stats.counters += int(counter)
		a.stats.power += impulse
		d.chain = 0
		if body:
			if _record or pro:
				d.winded = minf(1.0, d.winded + FightDamage.breath_loss(kind, impulse, quality))
			d.body = minf(1.0, d.body + 0.021 * impulse)
			d.stamina = maxf(0.065, d.stamina - 0.0078 * impulse)
			d.effort = minf(1.0, d.effort + 0.17 * impulse)
		else:
			site = FightDamage.location(kind, int(a.stats.landed) + int(a.total.landed))
			d.head = minf(1.0, d.head + impulse * 0.0117 * _mass * (1.0 - 0.17 * d.chin))
			var before := d.cut
			if site < 2:
				d.swell += impulse * 0.024
			if quality > 0.52 and _rng.randf() < (0.015 * impulse + d.cut * 0.033) * _edge:
				d.cut = minf(1.0, d.cut + 0.27 * impulse + 0.09)
				d.bleed = minf(1.0, d.bleed + d.cut)
			if _record:
				d.face_hit(site, impulse, quality, d.cut - before)
		d.shock = minf(1.0, d.shock + impulse * (0.13 if body else 0.22))
	if pro:
		_ring.count(a,d,step,counter,landed,defense)
	if _record:
		# Um desvio redireciona parte do movimento sem o mesmo tranco
		# do bloqueio. A esquiva completa deixa o defensor sem recuo.
		var transfer := impulse if landed else 0.0
		match defense:
			"block":
				transfer = impulse * 0.66
			"cover":
				transfer = impulse * 0.52
			"parry":
				transfer = impulse * 0.29
		var beat := {"k":kind, "z":tech.zone, "ci":step, "ctr":counter, "hit":landed,
			"dmg":impulse if landed else 0.0, "quality":quality, "impulse":minf(1.0,transfer),
			"imbalance":minf(1.0,transfer * (0.74 + d.shock * 0.34) * (0.53 if guard else 1.0)),
			"recoil":transfer * (0.5 if guard else 0.23),
			"cadence":clampi(roundi(100.0 + (67.0 - a.speed) * 0.28 + a.effort * 18.0 + 9.0 * (1.0-a.stamina)),88,137)}
		if pro:
			beat["cadence"] = clampi(roundi(beat.cadence * _ring.rhythm(i,a)),82,148)
		if not reacted.is_empty():
			beat["intercept"] = reacted
		if not landed:
			beat["def"] = defense
			beat["impact_kind"] = "guard" if guard else "miss"
		else:
			beat["impact_kind"] = "clean" if quality > 0.74 else ("glance" if quality < 0.23 else "damped")
			if not body:
				beat["contact_site"] = site
		_event("golpe", i, beat)
	if landed and _check_stop(i, kind, body, impulse):
		return "count"
	return defense


func _check_stop(i: int, kind: String, body: bool, impulse: float) -> bool:
	var a := _pair[i]
	var d := _pair[1-i]
	# O árbitro interrompe por falta de defesa. O médico é chamado por
	# corte ou inchaço que impeça a visão, sem acrescentar knockdown.
	var medical := (d.cut > 0.67 and d.bleed > 0.44) or d.swell > 1.30
	var unanswered := a.chain >= 4 and d.shock > 0.52 and d.damage() > 0.28
	var threshold := 0.39
	if pro:
		threshold += 0.068 * (1 - _ring.strict)
	if medical or (unanswered and _rng.randf() < d.shock * threshold * risk):
		_stop = {"winner":i,"method":"TKO","medical":medical,"ko":"em_pe"}
		if medical:
			_event("medico", 1-i, {"stop":true, "eye":d.swell > 1.30})
		return true
	var count_kd := int(a.stats.kd) + int(a.total.kd)
	var force := maxf(0.0, impulse - 0.37)
	var fall_p := force * force * 0.048 * _mass * (1.0 - 0.35*d.chin)
	fall_p *= 0.67 + d.damage() * 1.28 + d.shock * 0.59 + (1.0 - d.stamina) * 0.38
	if body:
		fall_p *= 0.48 + d.body
	if force <= 0.0 or _rng.randf() >= fall_p * risk:
		return false
	a.stats.kd += 1
	d.shock = 1.0
	var out := 0.128 + force * 0.18 + d.damage() * 0.215 + count_kd * 0.092
	out += (1.0 - d.stamina) * 0.17 - d.recovery * 0.13 - d.chin * 0.08
	if _rng.randf() < out:
		var fall := "corpo" if body else ("desaba" if d.stamina < 0.55 else "cara" if a.favors("contra") else "costas")
		_stop = {"winner":i,"method":"KO","count":10,"ko":fall,"k":kind,"z":"body" if body else "head"}
		return true
	var count := 8 if _rng.randf() < 0.83 - d.damage() * 0.45 else 9
	_event("kd", i, {"count":count, "next_guard":"", "k":kind, "z":"body" if body else "head"})
	a.chain = 0
	# O adversário aguarda no canto neutro. A contagem continua depois do
	# gongo se preciso. O tempo oficial, porém, nunca excede o round.
	_advance(float(count))
	_space *= 0.54
	_dist = 1
	return true


func _score() -> Array:
	var points := []
	var a := _pair[0].stats
	var b := _pair[1].stats
	var volume := float(a.landed - b.landed)
	var power := float(a.power - b.power) * 1.95 + float(a.clean - b.clean) * 0.24
	var control := float(a.pressure - b.pressure) * 0.24 + float(a.counters - b.counters) * 0.43
	var kd := int(a.kd - b.kd)
	for j in 3:
		var margin := Vector3(volume, power, control).dot(JUDGES[j])
		if pro:
			margin = _ring.margin(j, a, b, margin)
		margin += _rng.randf_range(-2.06, 2.06)
		margin += HOME * home
		# Uma queda em um round muito desfavorável ainda pode valer 10–9.
		# Duas derrubadas na mesma parcial geralmente rendem 10–7.
		var winner := 0 if kd > 0 or (kd == 0 and margin > 0.0) else 1
		var gap := 1 + mini(2, absi(kd))
		if kd != 0 and margin * signi(kd) < -6.5:
			gap -= 1
		elif kd == 0 and absf(margin) > 16.0:
			gap = 2
		var row := [10, 10]
		row[1 - winner] -= gap
		if modern:
			row[0] -= int(a.deductions)
			row[1] -= int(b.deductions)
		points.append(row)
		for i in 2:
			cards[j][i] += row[i]
	return points


func _verdict() -> Dictionary:
	var votes := [0, 0]
	for row: Array in cards:
		if int(row[0]) != int(row[1]):
			votes[0 if int(row[0]) > int(row[1]) else 1] += 1
	var winner := 0 if votes[0] >= 2 else (1 if votes[1] >= 2 else -1)
	if winner < 0:
		return {"winner":-1, "method":"EMP"}
	var method := "DU" if votes[winner] == 3 else ("DD" if votes[1 - winner] else "DM")
	return {"winner":winner, "method":method}
