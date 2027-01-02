extends RefCounted
## O minuto do canto com a mão de quem joga (4.63). É a conta do cutman, sem tela nem botão: recebe as feridas que o
## round deixou, o ponto da ferramenta no rosto e a força, e diz o que cada lesão ganhou.
##
## A técnica de verdade é a regra:
##   ferro      apertado e parado em cima do inchaço. Esfregar piora. Ele esquenta no rosto: levantar devolve ao gelo.
##   cotonete   dentro do corte, apertado sem parar. Tirar antes da hora solta o sangue de novo.
##   vaselina   passada leve onde a luva pega. Não gruda em corte que ainda corre.
##   água       na pausa da respiração. Com ele puxando o ar, engasga.
##
## As lesões seguem a ordem de `FightDamage`: supercílio, maçã e olho, nariz, boca. O ponto do rosto vai de -1 a 1 nos
## dois eixos, como em `FightView3D.corner_aim`.

const TOOLS: Array[String] = ["ferro", "cotonete", "vaselina", "agua"]
const SITES := 4
## Segundos de mão dentro do minuto de descanso. Na tela o relógio corre de 1:00 a 0:10, quando o juiz manda sair.
const WORK_S := 24.0
const CLOCK_IN := 60.0
const CLOCK_OUT := 10.0
## Ferro: contato bom que um inchaço pede, quanto o metal esquenta encostado e com que pressa gela de volta.
const ICE_S := 4.4
const WARM := 0.17
const CHILL := 0.95
## Cotonete: pressão que pede um corte raso e um corte fundo, a folga de um escorregão e o que fica de uma mão apressada.
const CLOT_S := Vector2(2.6, 5.4)
const SLIP_S := 0.30
const KEPT := 0.42
## Vaselina: caminho da mão em cima de cada ponto, e o quanto ela segura num corte aberto.
const RUB := 0.60
const WET_GEL := 0.25
## Água: um gole por pausa.
const SIPS := 3
const SIP_S := 0.40
## Fração de cada respiração: puxa, solta e espera.
const INHALE := 0.38
const EXHALE := 0.34
## Abaixo disso a ferramenta só passeia; acima disso dói.
const TOUCH := 0.14
const HARD := 0.92
## Mais rápido que isso o ferro esfrega em vez de apertar.
const STILL := 0.45
const RUBS := 0.95

## Quanto o trabalho perfeito rende: inchaço, sangue correndo, beirada do corte e fôlego.
const ICE_WORTH := 0.34
const CLOT_WORTH := 0.86
const GEL_WORTH := 0.30
const AIR_WORTH := 0.034
## O registro do cuidado: ferro no supercílio e na maçã, cotonete e vaselina nas quatro lesões, e o fôlego.
const SIZE := 11

## Onde cada lesão fica no rosto e onde o ferro aperta. Com as feridas ponto por ponto (`fight_wounds.gd`) é o lugar de
## verdade; sem elas a tela acerta só o lado, pelo corpo do atleta.
var spots: Array[Vector2] = [Vector2(-0.46, 0.38), Vector2(-0.50, -0.10), Vector2(0.0, -0.23), Vector2(-0.15, -0.66)]
var lumps: Array[Vector2] = [Vector2(-0.46, 0.38), Vector2(-0.50, -0.10)]
## O que o round deixou.
var lump: Array[float] = [0.0, 0.0]
var gash: Array[float] = [0.0, 0.0, 0.0, 0.0]
var flow: Array[float] = [0.0, 0.0, 0.0, 0.0]
var gas := 1.0
var ribs := 0.0
## O que a mão já fez, de 0 a 1.
var ice: Array[float] = [0.0, 0.0]
var clot: Array[float] = [0.0, 0.0, 0.0, 0.0]
var gel: Array[float] = [0.0, 0.0, 0.0, 0.0]
var air := 0.0

var tool := "ferro"
var left := WORK_S
## 1 recém-saído do gelo, 0 na temperatura do rosto.
var cold := 1.0
## Fase da respiração, 0 a 1.
var breath := 0.0
var speed := 0.0
## Lesão debaixo da ferramenta e o quanto ela está no ponto.
var on := -1
var fit := 0.0
## O que aconteceu neste quadro, para a tela tocar e mostrar: "fecha", "solta", "gela", "gole", "tosse", "dor", "esfrega".
var events: Array = []
## Já trabalhou neste intervalo.
var worked := false
var _last := Vector2.ZERO
var _touching := false
var _slip: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _sip := 0.0
var _choke := 0.0
var _sore := 0.0


## `body` é o boxeador do circuito ou o estado do motor: os dois usam os mesmos nomes de ferida. `w` são as feridas do rosto
## que está na tela: dizem o lugar. O mapa delas tem a direita do atleta no positivo e a mão aqui tem no negativo.
func setup(swell: float, marks: Array, sites: Array, flows: Array, stamina: float, body: float, w: RefCounted = null) -> void:
	var share := shares(marks)
	for i in 2:
		lump[i] = clampf(swell * share[i], 0.0, 1.5)
	for i in SITES:
		gash[i] = clampf(float(sites[i]), 0.0, 1.0)
		flow[i] = clampf(float(flows[i]), 0.0, 1.0)
	if w != null:
		for i in SITES:
			var at: Array = w.work_at(i)
			spots[i] = Vector2(-at[0].x, at[0].y)
			if i < 2:
				lumps[i] = Vector2(-at[1].x, at[1].y)
				lump[i] = w.lump_at(i)
	gas = clampf(stamina, 0.0, 1.0)
	ribs = clampf(body, 0.0, 1.0)
	tool = first()


## De que lado do olho está o inchaço: o roxo de cada ponto diz quanto dele mora ali.
static func shares(marks: Array) -> Vector2:
	var total := float(marks[0]) + float(marks[1])
	return Vector2(float(marks[0]), float(marks[1])) / total if total > 0.02 else Vector2(0.4, 0.6)


## Por onde o cutman começa: sangue primeiro, depois o olho, depois o ar.
func first() -> String:
	var wet := 0.0
	for i in SITES:
		wet = maxf(wet, flow[i])
	if wet > 0.05:
		return "cotonete"
	return "ferro" if maxf(lump[0], lump[1]) > 0.10 else "agua"


# --- O que há para fazer ------------------------------------------------------------------

func needs(what: String, site: int) -> bool:
	match what:
		"ferro": return site < 2 and lump[site] > 0.05
		"cotonete": return gash[site] > 0.02 or flow[site] > 0.02
		"vaselina": return site < 3 or gash[site] > 0.02
	return false


func done(what: String, site: int) -> float:
	match what:
		"ferro": return ice[site] if site < 2 else 0.0
		"cotonete": return clot[site]
		"vaselina": return gel[site]
	return 0.0


## Quanto pesa cada trabalho. Serve para a nota do intervalo e para o canto do rival escolher por onde começa.
func weight(what: String, site: int) -> float:
	if not needs(what, site):
		return 0.0
	match what:
		"ferro": return 0.10 + lump[site] * 1.25
		"cotonete": return 0.16 + flow[site] * 1.7 + gash[site] * 0.35
		"vaselina": return 0.05 + gash[site] * 0.35
	return 0.0


func job(what: String) -> float:
	if what == "agua":
		return air
	var total := 0.0
	var got := 0.0
	for i in SITES:
		var w := weight(what, i)
		total += w
		got += w * done(what, i)
	return got / total if total > 0.0 else 1.0


## De 0 a 1, o quanto do que o rosto pedia foi feito. Rosto quase limpo pede pouco, e pouco fica faltando.
func grade() -> float:
	var breathless := 0.10 + 0.45 * (1.0 - gas)
	var total := breathless
	var gap := breathless * (1.0 - air)
	for what: String in ["ferro", "cotonete", "vaselina"]:
		for i in SITES:
			var w := weight(what, i)
			total += w
			gap += w * (1.0 - done(what, i))
	return 1.0 - gap / maxf(0.60, total)


func clock() -> float:
	return lerpf(CLOCK_OUT, CLOCK_IN, clampf(left / WORK_S, 0.0, 1.0))


# --- O trabalho ---------------------------------------------------------------------------

func take(what: String) -> void:
	if what == tool or not what in TOOLS:
		return
	tool = what
	_sip = 0.0
	on = -1
	fit = 0.0


## Um instante do minuto: onde a ferramenta está e com que força.
func work(dt: float, at: Vector2, force: float) -> void:
	events.clear()
	left = maxf(0.0, left - dt)
	var pressed := force > TOUCH and left > 0.0
	# Só conta o caminho com a mão já encostada: pousar depressa não é esfregar.
	var moved := at.distance_to(_last) if pressed and _touching else 0.0
	_last = at
	_touching = pressed
	speed = lerpf(speed, moved / maxf(dt, 0.001), 1.0 - exp(-dt * 14.0)) if pressed else 0.0
	_choke = maxf(0.0, _choke - dt)
	_sore = maxf(0.0, _sore - dt)
	breath = fposmod(breath + dt / breath_s(), 1.0)
	worked = worked or pressed
	_seek(at)
	if pressed and force > HARD and on >= 0 and tool in ["ferro", "cotonete"]:
		_ouch("dor")
	match tool:
		"ferro": _iron(dt, pressed, force)
		"cotonete": _swab(dt, pressed, force)
		"vaselina": _grease(moved, at, pressed, force)
		"agua": _water(dt, pressed)
	if tool != "ferro":
		_chill(dt)
	if tool != "cotonete":
		_drip(dt, -1)


## Cansado ele respira curto, e a pausa encolhe junto.
func breath_s() -> float:
	return lerpf(1.95, 2.9, clampf(gas + air * 0.2, 0.0, 1.0))


## "puxa", "solta" ou "espera".
func breathing() -> String:
	return "puxa" if breath < INHALE else ("solta" if breath < INHALE + EXHALE else "espera")


## Tamanho do peito, 0 vazio a 1 cheio.
func chest() -> float:
	if breath < INHALE:
		return smoothstep(0.0, 1.0, breath / INHALE)
	return 1.0 - smoothstep(0.0, 1.0, (breath - INHALE) / EXHALE)


## Largura do ponto de cada ferramenta: o cotonete é fino, a mão com vaselina é larga.
func span(what: String) -> Vector2:
	match what:
		"ferro": return Vector2(0.15, 0.34)
		"cotonete": return Vector2(0.10, 0.23)
	return Vector2(0.20, 0.44)


## O lugar em que esta ferramenta trabalha em cada lesão.
func place(what: String, site: int) -> Vector2:
	return lumps[site] if what == "ferro" and site < 2 else spots[site]


func _near(at: Vector2, site: int) -> float:
	var r := span(tool)
	return 1.0 - smoothstep(r.x, r.y, at.distance_to(place(tool, site)))


func _seek(at: Vector2) -> void:
	on = -1
	fit = 0.0
	if tool == "agua":
		return
	for i in SITES:
		if not needs(tool, i):
			continue
		var k := _near(at, i)
		if k > fit:
			fit = k
			on = i


## Encostar de leve não faz o serviço; a partir do meio do curso a mão já pesa o bastante.
func _grip(force: float) -> float:
	return smoothstep(TOUCH, 0.42, force) * (1.0 if force <= HARD else 0.35)


func _ouch(why: String) -> void:
	if _sore > 0.0:
		return
	_sore = 0.55
	events.append([why, on])


func _iron(dt: float, pressed: bool, force: float) -> void:
	if not pressed:
		_chill(dt)
		return
	cold = maxf(0.0, cold - WARM * dt * (1.0 if on >= 0 else 0.4))
	if on < 0 or fit <= 0.0:
		return
	if speed > RUBS:
		# Esfregar espalha o inchaço em vez de empurrar.
		ice[on] = maxf(0.0, ice[on] - 0.30 * dt)
		_ouch("esfrega")
		return
	var steady := 1.0 - smoothstep(STILL, RUBS, speed)
	var before := ice[on]
	ice[on] = minf(1.0, before + dt / ICE_S * fit * steady * _grip(force) * smoothstep(0.0, 0.55, cold))
	if before < 1.0 and ice[on] >= 1.0:
		events.append(["fecha", on])


func _chill(dt: float) -> void:
	var before := cold
	cold = minf(1.0, cold + CHILL * dt)
	if before < 1.0 and cold >= 1.0 and tool == "ferro":
		events.append(["gela", -1])


func clot_s(site: int) -> float:
	return lerpf(CLOT_S.x, CLOT_S.y, clampf(gash[site] * 0.9 + flow[site] * 0.5, 0.0, 1.0))


func _swab(dt: float, pressed: bool, force: float) -> void:
	var held := on if pressed and fit > 0.25 else -1
	if held >= 0 and clot[held] < 1.0:
		_slip[held] = 0.0
		clot[held] = minf(1.0, clot[held] + dt / clot_s(held) * fit * _grip(force))
		if clot[held] >= 1.0:
			events.append(["fecha", held])
	_drip(dt, held)


## Corte largado antes de fechar: um escorregão passa, mas a mão que sai perde o que tinha segurado.
func _drip(dt: float, held: int) -> void:
	for i in SITES:
		if i == held or clot[i] <= 0.0 or clot[i] >= 1.0 or _slip[i] < 0.0:
			continue
		_slip[i] += dt
		if _slip[i] >= SLIP_S:
			clot[i] *= KEPT
			_slip[i] = -1.0
			events.append(["solta", i])


func _grease(moved: float, at: Vector2, pressed: bool, force: float) -> void:
	if not pressed or force > HARD and _sore > 0.0:
		return
	for i in SITES:
		if not needs("vaselina", i):
			continue
		var top := WET_GEL if bleeding(i) > 0.06 else 1.0
		if gel[i] >= top:
			continue
		var before := gel[i]
		gel[i] = minf(top, before + moved / RUB * _near(at, i) * smoothstep(TOUCH, 0.30, force))
		if before < 1.0 and gel[i] >= 1.0:
			events.append(["fecha", i])


## O que ainda corre naquele corte.
func bleeding(site: int) -> float:
	return flow[site] * (1.0 - CLOT_WORTH * clot[site])


func _water(dt: float, pressed: bool) -> void:
	if air >= 1.0:
		return
	if not pressed or _choke > 0.0:
		_sip = 0.0
		return
	match breathing():
		"puxa":
			# A garrafa esquecida na boca: engasga, e o ar que ele tinha ganho vai embora.
			if breath > 0.07:
				air = maxf(0.0, air - 0.25)
				_choke = 0.9
				_sip = 0.0
				events.append(["tosse", -1])
		"espera":
			_sip += dt
			if _sip >= SIP_S:
				_sip = -INF
				air = minf(1.0, air + 1.0 / SIPS)
				if air > 0.99:
					air = 1.0
				events.append(["gole", -1])
				if air >= 1.0:
					events.append(["fecha", -1])


# --- O registro ---------------------------------------------------------------------------

func care() -> Array:
	var out := []
	for list: Array[float] in [ice, clot, gel]:
		for value: float in list:
			out.append(snappedf(clampf(value, 0.0, 1.0), 0.01))
	out.append(snappedf(clampf(air, 0.0, 1.0), 0.01))
	return out


## O inchaço que sobra depois do ferro.
static func eased(swell: float, marks: Array, care_row: Array) -> float:
	var share := shares(marks)
	return swell * (1.0 - ICE_WORTH * (share.x * float(care_row[0]) + share.y * float(care_row[1])))


## O quanto do sangue daquela lesão continua correndo.
static func open(site: int, care_row: Array) -> float:
	return 1.0 - CLOT_WORTH * float(care_row[2 + site])


## A beirada com vaselina: a mesma luva reabre menos aquele corte.
static func edge(site: int, care_row: Array) -> float:
	return 1.0 - GEL_WORTH * float(care_row[6 + site])


static func wind(care_row: Array) -> float:
	return AIR_WORTH * float(care_row[10])


static func valid(care_row: Variant) -> bool:
	if not care_row is Array or care_row.size() != SIZE:
		return false
	for value: Variant in care_row:
		if not (value is float or value is int) or not is_finite(float(value)) or float(value) < 0.0 or float(value) > 1.0:
			return false
	return true
